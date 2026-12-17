package api

import (
	"bytes"
	"crypto/subtle"
	"encoding/base64"
	"encoding/json"
	"errors"
	"io"
	"mime"
	"net/http"
	"strings"
	"time"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/buzon"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/ia"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
)

const (
	maxCorreoEntrante  = 30 << 20 // webhook del proveedor de correo
	maxCuerpoDoc       = 15 << 20 // JSON con el documento en Base64
	maxDocumento       = 10 << 20 // documento decodificado
	maxEntrega         = 12 << 20 // bytes de archivos por cada vez que Business Central recoge
	maxArchivosEntrega = 25
)

func (s *Servidor) rutasBuzon() {
	s.mux.HandleFunc("POST /v1/correo/entrante/{secreto}", s.correoEntrante)
	s.mux.HandleFunc("POST /v1/buzon/direccion", s.conLicencia("cxp", s.direccionBuzon))
	s.mux.HandleFunc("POST /v1/buzon/pendientes", s.conLicencia("cxp", s.pendientesBuzon))
	s.mux.HandleFunc("POST /v1/buzon/confirmar", s.conLicencia("cxp", s.confirmarBuzon))
	s.mux.HandleFunc("POST /v1/documentos/leer", s.conLicencia("cxp", s.leerDocumento))
}

func (s *Servidor) sinBuzon(w http.ResponseWriter) bool {
	if s.Buzon == nil {
		s.error(w, 503, "BUZON_NO_DISPONIBLE", "El buzón por correo no está activo en este servicio. Mientras tanto, sube los archivos en Buzón único.", nil)
		return true
	}
	return false
}

type solicitudEmpresa struct {
	Empresa string   `json:"empresa"`
	Max     int      `json:"max"`
	IDs     []string `json:"ids"`
}

func (s *Servidor) leerEmpresa(w http.ResponseWriter, r *http.Request) (solicitudEmpresa, bool) {
	var sol solicitudEmpresa
	if !s.leerJSON(w, r, &sol) {
		return sol, false
	}
	sol.Empresa = strings.TrimSpace(sol.Empresa)
	if sol.Empresa == "" || len([]rune(sol.Empresa)) > 100 {
		s.error(w, 400, "EMPRESA_INVALIDA", "Falta el nombre de la empresa de Business Central.", nil)
		return sol, false
	}
	return sol, true
}

// direccionBuzon devuelve la dirección a la que la empresa reenvía su facturas@ (la crea la primera vez).
func (s *Servidor) direccionBuzon(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	if s.sinBuzon(w) {
		return
	}
	sol, ok := s.leerEmpresa(w, r)
	if !ok {
		return
	}
	d, err := s.Buzon.DireccionDe(lic.Tenant, sol.Empresa, s.Ahora())
	if err != nil {
		s.Log.Error("buzón", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 500, "BUZON_ERROR", "No se pudo crear la dirección. Intenta de nuevo en unos minutos.", nil)
		return
	}
	s.json(w, 200, map[string]any{"direccion": d, "diasDeGuarda": int(buzon.Vigencia / (24 * time.Hour))})
}

type archivoEntrega struct {
	ID              string `json:"id"`
	Recibido        string `json:"recibido"`
	De              string `json:"de"`
	Asunto          string `json:"asunto"`
	IDMensaje       string `json:"idMensaje"`
	Nombre          string `json:"nombre"`
	TipoMedio       string `json:"tipoMedio"`
	ContenidoBase64 string `json:"contenidoBase64"`
}

// pendientesBuzon entrega a Business Central lo que llegó. No se borra hasta que confirme.
func (s *Servidor) pendientesBuzon(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	if s.sinBuzon(w) {
		return
	}
	sol, ok := s.leerEmpresa(w, r)
	if !ok {
		return
	}
	if sol.Max <= 0 || sol.Max > maxArchivosEntrega {
		sol.Max = maxArchivosEntrega
	}
	archivos, quedan, err := s.Buzon.Pendientes(lic.Tenant, sol.Empresa, sol.Max, maxEntrega)
	if errors.Is(err, buzon.ErrSinDireccion) {
		s.json(w, 200, map[string]any{"archivos": []archivoEntrega{}, "quedan": false})
		return
	}
	if err != nil {
		s.Log.Error("buzón", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 500, "BUZON_ERROR", "No se pudieron leer los correos recibidos. Intenta de nuevo en unos minutos.", nil)
		return
	}
	out := make([]archivoEntrega, 0, len(archivos))
	for _, a := range archivos {
		out = append(out, archivoEntrega{ID: a.ID, Recibido: a.Recibido.Format(time.RFC3339), De: a.De, Asunto: a.Asunto, IDMensaje: a.IDMensaje,
			Nombre: a.Nombre, TipoMedio: a.TipoMedio, ContenidoBase64: base64.StdEncoding.EncodeToString(a.Contenido)})
	}
	s.json(w, 200, map[string]any{"archivos": out, "quedan": quedan})
}

func (s *Servidor) confirmarBuzon(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	if s.sinBuzon(w) {
		return
	}
	sol, ok := s.leerEmpresa(w, r)
	if !ok {
		return
	}
	n, err := s.Buzon.Confirmar(lic.Tenant, sol.Empresa, sol.IDs)
	if err != nil && !errors.Is(err, buzon.ErrSinDireccion) {
		s.Log.Error("buzón", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 500, "BUZON_ERROR", "No se pudo confirmar. Business Central lo intentará de nuevo.", nil)
		return
	}
	s.json(w, 200, map[string]any{"borrados": n})
}

// correoEntrante recibe el webhook del proveedor de correo entrante. Acepta JSON de Postmark (To, Cc,
// OriginalRecipient, From, Subject, MessageID, Attachments[{Name, Content}]) o multipart de Mailgun («recipient»,
// «sender», «subject», «Message-Id» y archivos) o SendGrid Inbound Parse («to», «from», «subject», «envelope» y archivos).
// El secreto va en la ruta y se compara en tiempo constante. Responde 200 aunque el destinatario no exista, para que el
// proveedor no reintente; nunca registra el contenido.
func (s *Servidor) correoEntrante(w http.ResponseWriter, r *http.Request) {
	if s.Buzon == nil || s.SecretoBuzon == "" || subtle.ConstantTimeCompare([]byte(r.PathValue("secreto")), []byte(s.SecretoBuzon)) != 1 {
		http.NotFound(w, r)
		return
	}
	var c buzon.Correo
	ct, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
	switch ct {
	case "application/json":
		var in struct {
			From, To, Cc, OriginalRecipient, Subject, MessageID string
			Attachments                                         []struct{ Name, Content string }
		}
		dec := json.NewDecoder(r.Body)
		if err := dec.Decode(&in); err != nil {
			s.error(w, 400, "CORREO_INVALIDO", "El correo no se pudo leer.", nil)
			return
		}
		c.De, c.Asunto, c.IDMensaje = in.From, in.Subject, in.MessageID
		c.Para = append(separar(in.OriginalRecipient), append(separar(in.To), separar(in.Cc)...)...)
		for _, a := range in.Attachments {
			if d, err := base64.StdEncoding.DecodeString(a.Content); err == nil {
				c.Adjuntos = append(c.Adjuntos, buzon.Adjunto{Nombre: a.Name, Contenido: d})
			}
		}
	case "multipart/form-data":
		if err := r.ParseMultipartForm(8 << 20); err != nil {
			s.error(w, 400, "CORREO_INVALIDO", "El correo no se pudo leer.", nil)
			return
		}
		defer r.MultipartForm.RemoveAll()
		f := r.MultipartForm
		val := func(ks ...string) string {
			for _, k := range ks {
				if v := f.Value[k]; len(v) > 0 && v[0] != "" {
					return v[0]
				}
			}
			return ""
		}
		c.De, c.Asunto, c.IDMensaje = val("sender", "from"), val("subject"), val("Message-Id", "message-id")
		c.Para = append(separar(val("recipient")), separar(val("to"))...)
		if env := val("envelope"); env != "" { // SendGrid: {"to":[...],"from":"..."}
			var e struct{ To []string }
			if json.Unmarshal([]byte(env), &e) == nil {
				c.Para = append(e.To, c.Para...)
			}
		}
		for _, fhs := range f.File {
			for _, fh := range fhs {
				fd, err := fh.Open()
				if err != nil {
					continue
				}
				d, _ := io.ReadAll(io.LimitReader(fd, buzon.MaxArchivo+1))
				fd.Close()
				c.Adjuntos = append(c.Adjuntos, buzon.Adjunto{Nombre: fh.Filename, Contenido: d})
			}
		}
	default:
		s.error(w, 415, "TIPO_NO_SOPORTADO", "Se espera JSON (Postmark) o multipart (Mailgun, SendGrid).", nil)
		return
	}
	n, err := s.Buzon.Recibir(c, s.Ahora())
	if err != nil {
		s.Log.Error("correo entrante", "err", err.Error())
		s.error(w, 500, "BUZON_ERROR", "No se pudo guardar el correo.", nil) // el proveedor reintenta
		return
	}
	s.json(w, 200, map[string]any{"guardados": n})
}

func separar(v string) []string {
	var out []string
	for _, p := range strings.Split(v, ",") {
		if p = strings.TrimSpace(p); p != "" {
			out = append(out, p)
		}
	}
	return out
}

type solicitudDocumento struct {
	Nombre          string `json:"nombre"`
	ContenidoBase64 string `json:"contenidoBase64"`
}

// leerDocumento lee con IA un PDF o una foto que llegó al buzón sin XML (factura o comprobante de pago). Como la
// lectura de estados de cuenta, el archivo sólo vive en memoria durante la solicitud.
func (s *Servidor) leerDocumento(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	var sol solicitudDocumento
	if !s.leerJSON(w, r, &sol) {
		return
	}
	archivo, err := base64.StdEncoding.DecodeString(sol.ContenidoBase64)
	tipo := buzon.TipoMedio(sol.Nombre, archivo)
	if err != nil || tipo == "" || tipo == "application/xml" {
		s.error(w, 400, "ARCHIVO_INVALIDO", "Sólo se leen PDF, JPEG o PNG. Si es un XML, súbelo directo al Buzón único.", nil)
		return
	}
	if len(archivo) > maxDocumento {
		s.error(w, 413, "ARCHIVO_GRANDE", "El archivo pesa más de 10 MB. Pide al remitente una versión más ligera.", nil)
		return
	}
	if tipo == "application/pdf" && bytes.Contains(archivo, []byte("/Encrypt")) {
		s.error(w, 422, "PDF_PROTEGIDO", "El PDF tiene contraseña. Pide al remitente uno sin contraseña.", nil)
		return
	}
	paginas := 1
	if tipo == "application/pdf" {
		paginas = Paginas(archivo)
	}
	ahora := s.Ahora()
	if lic.PaginasMes > 0 && !lic.PermiteExceso && s.Medidor.Del(lic.Tenant, ahora).Paginas+paginas > lic.PaginasMes {
		s.error(w, 402, "LIMITE_DEL_PLAN", "Llegaste a las páginas incluidas en tu plan este mes. Pide a KOSMOS TEK activar el excedente o subir de plan.", map[string]any{"incluidas": lic.PaginasMes})
		return
	}
	if !s.ocupar(lic.Tenant) {
		s.error(w, 429, "LECTURAS_EN_CURSO", "Hay otras lecturas en curso para tu empresa. Se intentará de nuevo en la siguiente revisión.", nil)
		return
	}
	defer s.liberar(lic.Tenant)
	doc, consumo, err := s.Motor.LeerDocumento(r.Context(), archivo, tipo)
	s.Medidor.Registrar(lic.Tenant, ahora, "documento", paginas, consumo.Modelo, consumo.TokensEntrada, consumo.TokensSalida)
	if err != nil {
		var nl ia.ErrNoLegible
		if errors.As(err, &nl) {
			s.error(w, 422, "NO_LEGIBLE", "No se pudo leer el documento: "+nl.Motivo+".", nil)
			return
		}
		s.Log.Error("documento", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 502, "IA_NO_DISPONIBLE", "El servicio de IA no respondió. Intenta de nuevo en unos minutos; tu archivo no se guardó.", nil)
		return
	}
	s.json(w, 200, map[string]any{"documento": doc, "consumo": map[string]any{"paginas": paginas, "modelo": consumo.Modelo}})
}

// Package api expone el servicio de IA de KOSMOS Fiscal AI (edición Lite).
//
// Privacidad por diseño: el PDF y los datos del renglón viven sólo en memoria durante la solicitud. No se escriben en
// disco, no se registran en logs y no se reenvían a nadie más que al modelo. Lo único que se guarda es el conteo de
// páginas y tokens por cliente para cobrar el plan.
//
// Las dos excepciones son relevos que el cliente activa: el de aprobaciones (sólo metadatos) y el buzón por correo,
// que guarda cifrados los adjuntos reenviados hasta que Business Central los recoge (máximo 7 días; ver paquete buzon).
package api

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"
	"unicode/utf8"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/aprobaciones"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/buzon"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/ia"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/medidor"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/terminos"
)

const (
	maxPDF          = 20 << 20 // bytes del PDF ya decodificado
	maxCuerpoLeer   = 28 << 20 // JSON con el PDF en Base64
	maxCuerpoOtro   = 1 << 20
	maxCandidatos   = 25
	maxPregunta     = 1000 // caracteres de una pregunta del asistente
	maxContexto     = 6000 // caracteres de temas y cifras agregadas que manda BC
	lecturasEnCurso = 2    // por cliente, para que nadie acapare el servicio
)

// Servidor HTTP.
type Servidor struct {
	Motor     ia.Motor
	Licencias *licencias.Registro
	Medidor   *medidor.Medidor
	Log       *slog.Logger
	Ahora     func() time.Time

	// Relevo de aprobaciones (opcional: sin almacén, las rutas responden 503).
	Aprobaciones *aprobaciones.Almacen
	Canales      *aprobaciones.Despachador
	URLPublica   string // https://fiscal-ai.kosmostek.com: base de los enlaces /a/{token}

	// Buzón por correo (opcional: sin almacén, las rutas responden 503 y el webhook 404).
	Buzon        *buzon.Almacen
	SecretoBuzon string // va en la ruta del webhook del proveedor de correo

	// Términos y condiciones: sin una aceptación de TerminosMinima (AAAA-MM) o posterior, los módulos no responden.
	Terminos       *terminos.Almacen
	TerminosMinima string

	mu      sync.Mutex
	enCurso map[string]int
	mux     *http.ServeMux
}

func Nuevo(m ia.Motor, l *licencias.Registro, med *medidor.Medidor, log *slog.Logger) *Servidor {
	s := &Servidor{Motor: m, Licencias: l, Medidor: med, Log: log, Ahora: time.Now, enCurso: map[string]int{}, mux: http.NewServeMux()}
	s.mux.HandleFunc("GET /salud", func(w http.ResponseWriter, r *http.Request) { s.json(w, 200, map[string]string{"estado": "ok"}) })
	s.mux.HandleFunc("POST /v1/estados-cuenta/leer", s.conLicencia("bancos", s.leer))
	s.mux.HandleFunc("POST /v1/conciliacion/sugerir", s.conLicencia("bancos", s.sugerir))
	s.mux.HandleFunc("POST /v1/asistente/preguntar", s.conLicencia("", s.preguntar))
	s.mux.HandleFunc("GET /v1/uso", s.conLicencia("", s.uso))
	s.mux.HandleFunc("GET /v1/licencia", s.conLicencia("", s.licencia))
	s.mux.HandleFunc("GET /v1/terminos", s.conLicencia("", s.estadoTerminos))
	s.mux.HandleFunc("POST /v1/terminos/aceptar", s.conLicencia("", s.aceptarTerminos))
	s.mux.HandleFunc("POST /v1/aprobaciones", s.conLicencia("aprobaciones", s.crearAprobacion))
	s.mux.HandleFunc("GET /v1/aprobaciones/decisiones", s.conLicencia("aprobaciones", s.decisiones))
	s.mux.HandleFunc("POST /v1/aprobaciones/confirmar", s.conLicencia("aprobaciones", s.confirmarDecisiones))
	s.mux.HandleFunc("POST /v1/aprobaciones/cancelar", s.conLicencia("aprobaciones", s.cancelarAprobacion))
	pagina := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if s.Aprobaciones == nil {
			http.NotFound(w, r)
			return
		}
		(&aprobaciones.Pagina{Almacen: s.Aprobaciones, Ahora: s.Ahora}).ServeHTTP(w, r)
	})
	s.mux.Handle("GET /a/{token}", pagina)
	s.mux.Handle("POST /a/{token}", pagina)
	s.rutasBuzon()
	return s
}

func (s *Servidor) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	inicio := s.Ahora()
	h := w.Header()
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("Strict-Transport-Security", "max-age=63072000; includeSubDomains")
	h.Set("Cache-Control", "no-store")
	h.Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
	limite := int64(maxCuerpoOtro)
	ruta := r.URL.Path
	switch {
	case ruta == "/v1/estados-cuenta/leer":
		limite = maxCuerpoLeer
	case ruta == "/v1/documentos/leer":
		limite = maxCuerpoDoc
	case strings.HasPrefix(ruta, "/v1/correo/entrante/"):
		limite, ruta = maxCorreoEntrante, "/v1/correo/entrante/…" // el secreto no va a los logs
	}
	r.Body = http.MaxBytesReader(w, r.Body, limite)
	rw := &grabador{ResponseWriter: w, status: 200}
	s.mux.ServeHTTP(rw, r)
	// Sólo metadatos: nunca el cuerpo.
	s.Log.Info("solicitud", "metodo", r.Method, "ruta", ruta, "status", rw.status, "ms", s.Ahora().Sub(inicio).Milliseconds(), "tenant", r.Header.Get("X-Kosmos-Tenant"))
}

type grabador struct {
	http.ResponseWriter
	status int
}

func (g *grabador) WriteHeader(c int) { g.status = c; g.ResponseWriter.WriteHeader(c) }

type manejador func(w http.ResponseWriter, r *http.Request, lic licencias.Licencia)

// conLicencia valida la licencia y que el módulo esté contratado. Si KOSMOS suspendió el servicio, todas las rutas
// responden SERVICIO_SUSPENDIDO y la extensión deja de procesar.
func (s *Servidor) conLicencia(modulo string, h manejador) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		llave, ok := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
		tenant := r.Header.Get("X-Kosmos-Tenant")
		if !ok || llave == "" || tenant == "" {
			s.error(w, 401, "SIN_LICENCIA", "Falta la licencia de KOSMOS Fiscal AI. Captúrala en Configuración KOSMOS Fiscal AI › Licencia.", nil)
			return
		}
		lic, err := s.Licencias.Validar(llave, tenant, s.Ahora())
		if errors.Is(err, licencias.ErrSuspendida) {
			s.error(w, 403, "SERVICIO_SUSPENDIDO", mayuscula(err.Error())+".", nil)
			return
		}
		if err != nil {
			s.error(w, 403, "LICENCIA_RECHAZADA", mayuscula(err.Error())+".", nil)
			return
		}
		if modulo != "" && !lic.Permite(modulo) {
			s.error(w, 403, "MODULO_NO_CONTRATADO", "Tu plan no incluye este módulo ("+modulo+"). Pide a KOSMOS TEK activarlo.", map[string]any{"modulo": modulo})
			return
		}
		if modulo != "" && s.Terminos != nil && !s.Terminos.Vigente(lic.Tenant, s.TerminosMinima) {
			s.error(w, 403, "TERMINOS_PENDIENTES", "Antes de usar KOSMOS Fiscal AI MX hay que aceptar los términos y condiciones vigentes. Abre KOSMOS Fiscal AI en Business Central y acéptalos.", map[string]any{"versionMinima": s.TerminosMinima})
			return
		}
		h(w, r, lic)
	}
}

type solicitudLectura struct {
	PDFBase64 string `json:"pdfBase64"`
	Pista     string `json:"pista"`
}

var rePagina = regexp.MustCompile(`/Type\s*/Page[^s]`)
var reCount = regexp.MustCompile(`/Type\s*/Pages[^>]*?/Count\s+(\d+)|/Count\s+(\d+)[^>]*?/Type\s*/Pages`)

// Paginas estima las páginas de un PDF (para medir el plan; no necesita ser exacto en PDFs comprimidos).
func Paginas(pdf []byte) int {
	n := len(rePagina.FindAll(pdf, -1))
	for _, m := range reCount.FindAllSubmatch(pdf, -1) {
		for _, g := range m[1:] {
			if v, err := strconv.Atoi(string(g)); err == nil && v > n {
				n = v
			}
		}
	}
	if n == 0 {
		n = 1
	}
	return n
}

func (s *Servidor) leer(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	var sol solicitudLectura
	if !s.leerJSON(w, r, &sol) {
		return
	}
	pdf, err := base64.StdEncoding.DecodeString(sol.PDFBase64)
	if err != nil || !bytes.HasPrefix(pdf, []byte("%PDF-")) {
		s.error(w, 400, "PDF_INVALIDO", "El archivo no es un PDF. Descarga de nuevo el estado de cuenta desde la banca en línea (no una foto ni un escaneo protegido).", nil)
		return
	}
	if len(pdf) > maxPDF {
		s.error(w, 413, "PDF_GRANDE", "El PDF pesa más de 20 MB. Descárgalo por mes o divide el archivo.", nil)
		return
	}
	if bytes.Contains(pdf, []byte("/Encrypt")) {
		s.error(w, 422, "PDF_PROTEGIDO", "El PDF tiene contraseña. Ábrelo y guárdalo sin contraseña, o descárgalo de nuevo sin protección.", nil)
		return
	}
	paginas := Paginas(pdf)
	ahora := s.Ahora()
	if lic.PaginasMes > 0 && !lic.PermiteExceso && s.Medidor.Del(lic.Tenant, ahora).Paginas+paginas > lic.PaginasMes {
		s.error(w, 402, "LIMITE_DEL_PLAN", "Llegaste a las páginas incluidas en tu plan este mes. Pide a KOSMOS TEK activar el excedente o subir de plan.", map[string]any{"incluidas": lic.PaginasMes})
		return
	}
	if !s.ocupar(lic.Tenant) {
		s.error(w, 429, "LECTURAS_EN_CURSO", "Ya hay dos estados de cuenta leyéndose para tu empresa. Espera a que terminen.", nil)
		return
	}
	defer s.liberar(lic.Tenant)
	ec, consumo, err := s.Motor.LeerEstadoCuenta(r.Context(), pdf, sol.Pista)
	s.Medidor.Registrar(lic.Tenant, ahora, "lectura", paginas, consumo.Modelo, consumo.TokensEntrada, consumo.TokensSalida)
	if err != nil {
		var nl ia.ErrNoLegible
		if errors.As(err, &nl) {
			s.error(w, 422, "NO_LEGIBLE", "No se pudo leer el estado de cuenta: "+nl.Motivo+".", nil)
			return
		}
		s.Log.Error("lectura", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 502, "IA_NO_DISPONIBLE", "El servicio de IA no respondió. Intenta de nuevo en unos minutos; tu archivo no se guardó.", nil)
		return
	}
	uso := s.Medidor.Del(lic.Tenant, ahora)
	s.json(w, 200, map[string]any{
		"estadoCuenta": ec,
		"consumo":      map[string]any{"paginas": paginas, "modelo": consumo.Modelo},
		"uso":          map[string]any{"paginasMes": uso.Paginas, "incluidas": lic.PaginasMes},
	})
}

type solicitudSugerencia struct {
	Renglon    json.RawMessage   `json:"renglon"`
	Candidatos []json.RawMessage `json:"candidatos"`
}

func (s *Servidor) sugerir(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	var sol solicitudSugerencia
	if !s.leerJSON(w, r, &sol) {
		return
	}
	if len(sol.Renglon) == 0 || len(sol.Candidatos) == 0 {
		s.json(w, 200, ia.Sugerencia{Razon: "No hay candidatos con importe parecido; revisa si falta registrar el pago o el cobro."})
		return
	}
	if len(sol.Candidatos) > maxCandidatos {
		sol.Candidatos = sol.Candidatos[:maxCandidatos]
	}
	cand, _ := json.Marshal(sol.Candidatos)
	sug, consumo, err := s.Motor.SugerirConciliacion(r.Context(), sol.Renglon, cand)
	s.Medidor.Registrar(lic.Tenant, s.Ahora(), "sugerencia", 0, consumo.Modelo, consumo.TokensEntrada, consumo.TokensSalida)
	if err != nil {
		s.Log.Error("sugerencia", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 502, "IA_NO_DISPONIBLE", "El servicio de IA no respondió. Concilia este renglón a mano o intenta más tarde.", nil)
		return
	}
	if sug.Confianza < 0 || sug.Confianza > 100 {
		sug.Confianza = 0
	}
	s.json(w, 200, sug)
}

type solicitudPregunta struct {
	Pregunta string `json:"pregunta"`
	Contexto string `json:"contexto"`
}

// preguntar contesta en el chat de Business Central lo que los temas del asistente no contestan. Ni la pregunta ni el
// contexto se guardan ni se registran: sólo se miden los tokens.
func (s *Servidor) preguntar(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	var sol solicitudPregunta
	if !s.leerJSON(w, r, &sol) {
		return
	}
	sol.Pregunta = strings.TrimSpace(sol.Pregunta)
	if sol.Pregunta == "" {
		s.error(w, 400, "PREGUNTA_VACIA", "Escribe tu pregunta.", nil)
		return
	}
	if utf8.RuneCountInString(sol.Pregunta) > maxPregunta {
		s.error(w, 400, "PREGUNTA_LARGA", "La pregunta es muy larga: resúmela en menos de 1,000 caracteres.", nil)
		return
	}
	if c := []rune(sol.Contexto); len(c) > maxContexto {
		sol.Contexto = string(c[:maxContexto])
	}
	respuesta, consumo, err := s.Motor.Responder(r.Context(), sol.Pregunta, sol.Contexto)
	s.Medidor.Registrar(lic.Tenant, s.Ahora(), "asistente", 0, consumo.Modelo, consumo.TokensEntrada, consumo.TokensSalida)
	if err != nil {
		s.Log.Error("asistente", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 502, "IA_NO_DISPONIBLE", "La IA no respondió. Usa los temas del asistente o intenta en unos minutos.", nil)
		return
	}
	s.json(w, 200, map[string]any{"respuesta": respuesta, "consumo": consumo})
}

func (s *Servidor) uso(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	u := s.Medidor.Del(lic.Tenant, s.Ahora())
	s.json(w, 200, map[string]any{"plan": lic.Plan, "incluidas": lic.PaginasMes, "vence": lic.Vence, "mes": s.Ahora().Format("2006-01"), "uso": u})
}

func (s *Servidor) ocupar(t string) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.enCurso[t] >= lecturasEnCurso {
		return false
	}
	s.enCurso[t]++
	return true
}

func (s *Servidor) liberar(t string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.enCurso[t]--
}

func (s *Servidor) leerJSON(w http.ResponseWriter, r *http.Request, v any) bool {
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	if err := dec.Decode(v); err != nil {
		var mbe *http.MaxBytesError
		if errors.As(err, &mbe) {
			s.error(w, 413, "CUERPO_GRANDE", "La solicitud es demasiado grande.", nil)
		} else {
			s.error(w, 400, "JSON_INVALIDO", "La solicitud no es JSON válido.", nil)
		}
		return false
	}
	return true
}

func (s *Servidor) json(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func (s *Servidor) error(w http.ResponseWriter, status int, codigo, mensaje string, detalles any) {
	s.json(w, status, map[string]any{"error": map[string]any{"codigo": codigo, "mensaje": mensaje, "detalles": detalles}})
}

package api

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/buzon"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
)

func conBuzon(t *testing.T) (*Servidor, *motorFalso, *bytes.Buffer) {
	t.Helper()
	s, m, logs := preparar(t, licencias.Licencia{})
	alm, err := buzon.Abrir("", bytes.Repeat([]byte{3}, 32), "buzon.kosmostek.mx")
	if err != nil {
		t.Fatal(err)
	}
	s.Buzon, s.SecretoBuzon = alm, "secreto-del-webhook"
	return s, m, logs
}

func TestBuzonDeExtremoAExtremo(t *testing.T) {
	s, _, logs := conBuzon(t)
	w := pedir(s, "/v1/buzon/direccion", "llave-prueba", `{"empresa":"CRONUS México"}`)
	var dir struct{ Direccion string }
	if w.Code != 200 || json.Unmarshal(w.Body.Bytes(), &dir) != nil || !strings.HasSuffix(dir.Direccion, "@buzon.kosmostek.mx") {
		t.Fatalf("dirección: %d %s", w.Code, w.Body)
	}
	if w := pedir(s, "/v1/buzon/direccion", "", `{"empresa":"CRONUS México"}`); w.Code != 401 {
		t.Fatalf("sin licencia: %d", w.Code)
	}

	// Postmark: JSON con adjuntos en Base64.
	xml := base64.StdEncoding.EncodeToString([]byte(`<cfdi:Comprobante TipoDeComprobante="I"/>`))
	pdf := base64.StdEncoding.EncodeToString([]byte("%PDF-1.7 SECRETO"))
	cuerpo := `{"From":"facturas@proveedor.mx","To":"` + dir.Direccion + `","Subject":"Factura A-15","MessageID":"m-1",
		"Attachments":[{"Name":"A-15.pdf","Content":"` + pdf + `"},{"Name":"A-15.xml","Content":"` + xml + `"},{"Name":"firma.p7s","Content":"AAAA"}]}`
	r := httptest.NewRequest(http.MethodPost, "/v1/correo/entrante/secreto-del-webhook", strings.NewReader(cuerpo))
	r.Header.Set("Content-Type", "application/json")
	w = httptest.NewRecorder()
	s.ServeHTTP(w, r)
	if w.Code != 200 || !strings.Contains(w.Body.String(), `"guardados":2`) {
		t.Fatalf("webhook: %d %s", w.Code, w.Body)
	}
	// Secreto incorrecto: como si la ruta no existiera.
	r = httptest.NewRequest(http.MethodPost, "/v1/correo/entrante/otro", strings.NewReader(cuerpo))
	r.Header.Set("Content-Type", "application/json")
	w = httptest.NewRecorder()
	s.ServeHTTP(w, r)
	if w.Code != 404 {
		t.Fatalf("secreto incorrecto: %d", w.Code)
	}

	// Mailgun: multipart con archivos.
	var b bytes.Buffer
	mw := multipart.NewWriter(&b)
	_ = mw.WriteField("recipient", dir.Direccion)
	_ = mw.WriteField("sender", "cliente@pagador.mx")
	_ = mw.WriteField("subject", "Te pagué")
	fw, _ := mw.CreateFormFile("attachment-1", "comprobante.png")
	_, _ = fw.Write([]byte("\x89PNG\r\n\x1a\nimagen"))
	_ = mw.Close()
	r = httptest.NewRequest(http.MethodPost, "/v1/correo/entrante/secreto-del-webhook", &b)
	r.Header.Set("Content-Type", mw.FormDataContentType())
	w = httptest.NewRecorder()
	s.ServeHTTP(w, r)
	if w.Code != 200 || !strings.Contains(w.Body.String(), `"guardados":1`) {
		t.Fatalf("multipart: %d %s", w.Code, w.Body)
	}
	if strings.Contains(logs.String(), "secreto-del-webhook") || strings.Contains(logs.String(), "SECRETO") {
		t.Fatal("ni el secreto de la ruta ni el contenido van a los logs")
	}

	w = pedir(s, "/v1/buzon/pendientes", "llave-prueba", `{"empresa":"CRONUS México","max":10}`)
	var pend struct {
		Archivos []archivoEntrega
		Quedan   bool
	}
	if w.Code != 200 || json.Unmarshal(w.Body.Bytes(), &pend) != nil || len(pend.Archivos) != 3 || pend.Quedan {
		t.Fatalf("pendientes: %d %s", w.Code, w.Body)
	}
	posicion := map[string]int{}
	for i, a := range pend.Archivos {
		posicion[a.Nombre] = i
	}
	if posicion["A-15.xml"] > posicion["A-15.pdf"] || pend.Archivos[posicion["A-15.xml"]].IDMensaje != "m-1" {
		t.Fatalf("el XML va antes que su PDF: %+v", pend.Archivos)
	}
	// Otra empresa del mismo tenant no ve nada.
	if w := pedir(s, "/v1/buzon/pendientes", "llave-prueba", `{"empresa":"Otra"}`); w.Code != 200 || !strings.Contains(w.Body.String(), `"archivos":[]`) {
		t.Fatalf("otra empresa: %d %s", w.Code, w.Body)
	}
	ids, _ := json.Marshal([]string{pend.Archivos[0].ID, pend.Archivos[1].ID, pend.Archivos[2].ID})
	if w := pedir(s, "/v1/buzon/confirmar", "llave-prueba", `{"empresa":"CRONUS México","ids":`+string(ids)+`}`); w.Code != 200 || !strings.Contains(w.Body.String(), `"borrados":3`) {
		t.Fatalf("confirmar: %d %s", w.Code, w.Body)
	}
	if w := pedir(s, "/v1/buzon/pendientes", "llave-prueba", `{"empresa":"CRONUS México"}`); !strings.Contains(w.Body.String(), `"archivos":[]`) {
		t.Fatalf("tras confirmar: %s", w.Body)
	}
}

func TestBuzonApagado(t *testing.T) {
	s, _, _ := preparar(t, licencias.Licencia{})
	if w := pedir(s, "/v1/buzon/direccion", "llave-prueba", `{"empresa":"CRONUS"}`); w.Code != 503 || !strings.Contains(w.Body.String(), "Buzón único") {
		t.Fatalf("%d %s", w.Code, w.Body)
	}
	r := httptest.NewRequest(http.MethodPost, "/v1/correo/entrante/x", strings.NewReader("{}"))
	r.Header.Set("Content-Type", "application/json")
	w := httptest.NewRecorder()
	s.ServeHTTP(w, r)
	if w.Code != 404 {
		t.Fatalf("webhook apagado: %d", w.Code)
	}
}

func TestLeerDocumento(t *testing.T) {
	s, m, logs := preparar(t, licencias.Licencia{PaginasMes: 10})
	w := pedir(s, "/v1/documentos/leer", "llave-prueba", `{"nombre":"comprobante.pdf","contenidoBase64":"`+pdfDe(1, "CLABE 012180001234567891")+`"}`)
	if w.Code != 200 || m.llamadas != 1 || !strings.Contains(w.Body.String(), `"tipo":"comprobante_pago"`) || !strings.Contains(w.Body.String(), "MBAN01002612170001") {
		t.Fatalf("%d %s", w.Code, w.Body)
	}
	if strings.Contains(logs.String(), "012180001234567891") {
		t.Fatal("el contenido no va a los logs")
	}
	foto := base64.StdEncoding.EncodeToString([]byte{0xFF, 0xD8, 0xFF, 0xE0, 1, 2})
	if w := pedir(s, "/v1/documentos/leer", "llave-prueba", `{"nombre":"foto.jpg","contenidoBase64":"`+foto+`"}`); w.Code != 200 {
		t.Fatalf("foto: %d %s", w.Code, w.Body)
	}
	xml := base64.StdEncoding.EncodeToString([]byte("<x/>"))
	if w := pedir(s, "/v1/documentos/leer", "llave-prueba", `{"nombre":"a.xml","contenidoBase64":"`+xml+`"}`); w.Code != 400 || !strings.Contains(w.Body.String(), "ARCHIVO_INVALIDO") {
		t.Fatalf("xml: %d %s", w.Code, w.Body)
	}
	if w := pedir(s, "/v1/documentos/leer", "llave-prueba", `{"nombre":"p.pdf","contenidoBase64":"`+pdfDe(1, "/Encrypt")+`"}`); w.Code != 422 {
		t.Fatalf("protegido: %d", w.Code)
	}
	s2, _, _ := preparar(t, licencias.Licencia{Modulos: []string{"bancos"}})
	if w := pedir(s2, "/v1/documentos/leer", "llave-prueba", `{"nombre":"comprobante.pdf","contenidoBase64":"`+pdfDe(1, "")+`"}`); w.Code != 403 || !strings.Contains(w.Body.String(), "MODULO_NO_CONTRATADO") {
		t.Fatalf("sin módulo: %d %s", w.Code, w.Body)
	}
}

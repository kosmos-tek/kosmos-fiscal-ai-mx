package api

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/aprobaciones"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/ia"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/medidor"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/terminos"
)

type motorFalso struct{ llamadas int }

func (m *motorFalso) LeerEstadoCuenta(_ context.Context, pdf []byte, _ string) (ia.EstadoCuenta, ia.Consumo, error) {
	m.llamadas++
	return ia.EstadoCuenta{EsEstadoDeCuenta: true, Banco: "BBVA", SaldoInicial: 1000, SaldoFinal: 1500,
			Movimientos: []ia.Movimiento{{Fecha: "2026-11-03", Descripcion: "SPEI RECIBIDO CLIENTE SECRETO", Abono: 500, Confianza: 98}}},
		ia.Consumo{Modelo: "claude-sonnet-5-5", TokensEntrada: 3000, TokensSalida: 800}, nil
}

func (m *motorFalso) SugerirConciliacion(_ context.Context, _, _ json.RawMessage) (ia.Sugerencia, ia.Consumo, error) {
	return ia.Sugerencia{Candidato: "BLE-7", Confianza: 88, Razon: "Mismo importe y referencia."}, ia.Consumo{Modelo: "claude-sonnet-5-5"}, nil
}

func (m *motorFalso) Responder(_ context.Context, pregunta, _ string) (string, ia.Consumo, error) {
	return "Abre Estados de cuenta con IA.", ia.Consumo{Modelo: "claude-haiku-5-5", TokensEntrada: 400, TokensSalida: 30}, nil
}

func (m *motorFalso) LeerDocumento(_ context.Context, _ []byte, tipo string) (ia.Documento, ia.Consumo, error) {
	m.llamadas++
	return ia.Documento{Tipo: "comprobante_pago", Confianza: 92, Pago: ia.Pago{Importe: 2320, ClaveRastreo: "MBAN01002612170001", Facturas: []string{"A-15"}}},
		ia.Consumo{Modelo: "claude-sonnet-5-5", TokensEntrada: 1500, TokensSalida: 300}, nil
}

func TestAsistente(t *testing.T) {
	s, _, logs := preparar(t, licencias.Licencia{})
	w := pedir(s, "/v1/asistente/preguntar", "llave-prueba", `{"pregunta":"¿Cómo importo un estado de cuenta de RFC XAXX010101000?","contexto":"temas"}`)
	if w.Code != 200 || !strings.Contains(w.Body.String(), "Estados de cuenta con IA") || !strings.Contains(w.Body.String(), "tokensEntrada") {
		t.Fatalf("%d %s", w.Code, w.Body)
	}
	if strings.Contains(logs.String(), "XAXX010101000") {
		t.Fatal("la pregunta no debe quedar en los logs")
	}
	if w := pedir(s, "/v1/asistente/preguntar", "llave-prueba", `{"pregunta":"  "}`); w.Code != 400 || !strings.Contains(w.Body.String(), "PREGUNTA_VACIA") {
		t.Fatalf("vacía: %d %s", w.Code, w.Body)
	}
	larga := strings.Repeat("á", 1001)
	if w := pedir(s, "/v1/asistente/preguntar", "llave-prueba", `{"pregunta":"`+larga+`"}`); w.Code != 400 || !strings.Contains(w.Body.String(), "PREGUNTA_LARGA") {
		t.Fatalf("larga: %d %s", w.Code, w.Body)
	}
	if w := pedir(s, "/v1/asistente/preguntar", "", `{"pregunta":"hola"}`); w.Code != 401 {
		t.Fatalf("sin llave: %d", w.Code)
	}
}

const tenant = "11111111-2222-3333-4444-555555555555"

func preparar(t *testing.T, lic licencias.Licencia) (*Servidor, *motorFalso, *bytes.Buffer) {
	t.Helper()
	var logs bytes.Buffer
	lic.Tenant, lic.HashLlave = tenant, licencias.Hash("llave-prueba")
	m := &motorFalso{}
	s := Nuevo(m, licencias.Nuevo(lic), medidor.Nuevo(""), slog.New(slog.NewJSONHandler(&logs, nil)))
	s.Ahora = func() time.Time { return time.Date(2026, 12, 13, 10, 0, 0, 0, time.UTC) }
	return s, m, &logs
}

func pdfDe(paginas int, extra string) string {
	var b strings.Builder
	b.WriteString("%PDF-1.7\n")
	for i := 0; i < paginas; i++ {
		b.WriteString("1 0 obj << /Type /Page /Parent 2 0 R >> endobj\n")
	}
	b.WriteString(extra)
	return base64.StdEncoding.EncodeToString([]byte(b.String()))
}

func pedir(s *Servidor, ruta, llave, cuerpo string) *httptest.ResponseRecorder {
	r := httptest.NewRequest(http.MethodPost, ruta, strings.NewReader(cuerpo))
	if llave != "" {
		r.Header.Set("Authorization", "Bearer "+llave)
		r.Header.Set("X-Kosmos-Tenant", tenant)
	}
	w := httptest.NewRecorder()
	s.ServeHTTP(w, r)
	return w
}

func TestLecturaYPrivacidad(t *testing.T) {
	s, m, logs := preparar(t, licencias.Licencia{Plan: "esencial", PaginasMes: 10})
	w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(3, "CUENTA 0123456789 SECRETO")+`"}`)
	if w.Code != 200 || m.llamadas != 1 {
		t.Fatalf("status %d: %s", w.Code, w.Body)
	}
	var r struct {
		EstadoCuenta ia.EstadoCuenta
		Consumo      struct{ Paginas int }
	}
	_ = json.Unmarshal(w.Body.Bytes(), &r)
	if r.EstadoCuenta.Banco != "BBVA" || r.Consumo.Paginas != 3 {
		t.Fatalf("respuesta inesperada: %s", w.Body)
	}
	if strings.Contains(logs.String(), "SECRETO") || strings.Contains(logs.String(), "0123456789") {
		t.Fatal("los logs contienen datos del documento")
	}
}

func TestLicencia(t *testing.T) {
	s, m, _ := preparar(t, licencias.Licencia{Vence: "2026-12-31"})
	if w := pedir(s, "/v1/estados-cuenta/leer", "", `{}`); w.Code != 401 {
		t.Fatalf("sin licencia: %d", w.Code)
	}
	if w := pedir(s, "/v1/estados-cuenta/leer", "otra", `{"pdfBase64":"`+pdfDe(1, "")+`"}`); w.Code != 403 {
		t.Fatalf("llave ajena: %d", w.Code)
	}
	s.Ahora = func() time.Time { return time.Date(2027, 1, 2, 0, 0, 0, 0, time.UTC) }
	if w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(1, "")+`"}`); w.Code != 403 || !strings.Contains(w.Body.String(), "venció") {
		t.Fatalf("vencida: %d %s", w.Code, w.Body)
	}
	if m.llamadas != 0 {
		t.Fatal("se llamó a la IA sin licencia válida")
	}
}

func TestLimiteDelPlan(t *testing.T) {
	s, m, _ := preparar(t, licencias.Licencia{PaginasMes: 5})
	if w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(4, "")+`"}`); w.Code != 200 {
		t.Fatal(w.Body)
	}
	w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(2, "")+`"}`)
	if w.Code != 402 || m.llamadas != 1 {
		t.Fatalf("debió detenerse en el límite: %d", w.Code)
	}
}

func TestPDFInvalidoYProtegido(t *testing.T) {
	s, m, _ := preparar(t, licencias.Licencia{})
	if w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+base64.StdEncoding.EncodeToString([]byte("hola"))+`"}`); w.Code != 400 {
		t.Fatalf("no PDF: %d", w.Code)
	}
	if w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(1, "/Encrypt 5 0 R")+`"}`); w.Code != 422 {
		t.Fatalf("protegido: %d", w.Code)
	}
	if w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"x","otro":1}`); w.Code != 400 {
		t.Fatalf("campo desconocido: %d", w.Code)
	}
	if m.llamadas != 0 {
		t.Fatal("se llamó a la IA con un archivo inválido")
	}
}

func TestSugerencia(t *testing.T) {
	s, _, _ := preparar(t, licencias.Licencia{})
	w := pedir(s, "/v1/conciliacion/sugerir", "llave-prueba", `{"renglon":{"importe":500},"candidatos":[{"id":"BLE-7"}]}`)
	if w.Code != 200 || !strings.Contains(w.Body.String(), "BLE-7") {
		t.Fatalf("%d %s", w.Code, w.Body)
	}
}

func TestSuspensionYModulos(t *testing.T) {
	s, m, _ := preparar(t, licencias.Licencia{Modulos: []string{"aprobaciones"}})
	w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(1, "")+`"}`)
	if w.Code != 403 || !strings.Contains(w.Body.String(), "MODULO_NO_CONTRATADO") {
		t.Fatalf("módulo no contratado: %d %s", w.Code, w.Body)
	}
	lic := licencias.Licencia{Tenant: tenant, HashLlave: licencias.Hash("llave-prueba"), Suspendida: true}
	s.Licencias.Reemplazar(lic)
	for _, ruta := range []string{"/v1/estados-cuenta/leer", "/v1/aprobaciones", "/v1/conciliacion/sugerir"} {
		w := pedir(s, ruta, "llave-prueba", `{}`)
		if w.Code != 403 || !strings.Contains(w.Body.String(), "SERVICIO_SUSPENDIDO") {
			t.Fatalf("%s suspendido: %d %s", ruta, w.Code, w.Body)
		}
	}
	if m.llamadas != 0 {
		t.Fatal("con el servicio suspendido no se llama a la IA")
	}
}

func TestAprobacionDeExtremoAExtremo(t *testing.T) {
	s, _, _ := preparar(t, licencias.Licencia{})
	if w := pedir(s, "/v1/aprobaciones", "llave-prueba", `{}`); w.Code != 503 {
		t.Fatalf("sin relevo: %d", w.Code)
	}
	s.Aprobaciones, _ = aprobaciones.Abrir("")
	s.URLPublica = "https://fiscal-ai.kosmostek.com"
	w := pedir(s, "/v1/aprobaciones", "llave-prueba", `{"referencia":"AP-1-N1","titulo":"Conciliar depósito","empresa":"Relojes Finos","importeCentavos":5432184,
		"aprobadores":[{"usuario":"ANA","canal":"correo","destino":"ana@relojes.mx"},{"usuario":"LUIS","canal":"telegram","destino":"123456"}]}`)
	if w.Code != 201 {
		t.Fatalf("crear: %d %s", w.Code, w.Body)
	}
	var r struct {
		Enlaces []struct {
			URL, Canal, Error string
			Enviado           bool
		}
	}
	_ = json.Unmarshal(w.Body.Bytes(), &r)
	if len(r.Enlaces) != 2 || r.Enlaces[1].Error == "" || r.Enlaces[1].Enviado {
		t.Fatalf("Telegram sin configurar debe reportar el error y seguir: %s", w.Body)
	}
	ruta := strings.TrimPrefix(r.Enlaces[0].URL, s.URLPublica)
	req := httptest.NewRequest("POST", ruta, strings.NewReader("decision=aprobar"))
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	rec := httptest.NewRecorder()
	s.ServeHTTP(rec, req)
	if rec.Code != 200 || !strings.Contains(rec.Header().Get("Content-Security-Policy"), "form-action 'self'") {
		t.Fatalf("decidir: %d", rec.Code)
	}
	r2 := httptest.NewRequest("GET", "/v1/aprobaciones/decisiones", nil)
	r2.Header.Set("Authorization", "Bearer llave-prueba")
	r2.Header.Set("X-Kosmos-Tenant", tenant)
	rec = httptest.NewRecorder()
	s.ServeHTTP(rec, r2)
	var d struct {
		Decisiones []struct{ ID, Usuario, Estado string }
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &d)
	if len(d.Decisiones) != 1 || d.Decisiones[0].Usuario != "ANA" || d.Decisiones[0].Estado != "aprobada" {
		t.Fatalf("decisiones: %s", rec.Body)
	}
	if w := pedir(s, "/v1/aprobaciones/confirmar", "llave-prueba", `{"ids":["`+d.Decisiones[0].ID+`"]}`); !strings.Contains(w.Body.String(), `"confirmadas":1`) {
		t.Fatalf("confirmar: %s", w.Body)
	}
}

func TestTerminosObligatorios(t *testing.T) {
	s, m, _ := preparar(t, licencias.Licencia{})
	s.Terminos, _ = terminos.Abrir("")
	s.TerminosMinima = "2026-12"
	w := pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(1, "")+`"}`)
	if w.Code != 403 || !strings.Contains(w.Body.String(), "TERMINOS_PENDIENTES") || m.llamadas != 0 {
		t.Fatalf("sin términos aceptados no se usa la IA: %d %s", w.Code, w.Body)
	}
	if w := pedir(s, "/v1/terminos/aceptar", "llave-prueba", `{"version":"2026-12","usuario":"ANA"}`); w.Code != 400 {
		t.Fatalf("aceptación sin huella: %d %s", w.Code, w.Body)
	}
	w = pedir(s, "/v1/terminos/aceptar", "llave-prueba", `{"version":"2026-12","usuario":"ANA","nombre":"Ana López","empresa":"Relojes Finos","huella":"`+strings.Repeat("b", 64)+`","edicion":"Suscripción"}`)
	if w.Code != 201 {
		t.Fatalf("aceptar: %d %s", w.Code, w.Body)
	}
	if ev := s.Terminos.Del(tenant); len(ev) != 1 || ev[0].IP == "" {
		t.Fatalf("la evidencia guarda la IP: %+v", ev)
	}
	w = pedir(s, "/v1/estados-cuenta/leer", "llave-prueba", `{"pdfBase64":"`+pdfDe(1, "")+`"}`)
	if strings.Contains(w.Body.String(), "TERMINOS_PENDIENTES") {
		t.Fatalf("con términos aceptados ya se puede usar: %d %s", w.Code, w.Body)
	}
}

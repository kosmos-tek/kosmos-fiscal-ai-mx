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

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/ia"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/medidor"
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

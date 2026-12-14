package aprobaciones

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

var t0 = time.Date(2026, 12, 14, 16, 0, 0, 0, time.UTC)

func nueva(aprobadores ...Aprobador) Nueva {
	return Nueva{Referencia: "AP-7-N1", Titulo: "Pago a proveedor", Descripcion: "Factura A-123", Empresa: "Relojes Finos",
		ImporteCentavos: 5432184, Aprobadores: aprobadores}
}

func TestCrearGuardaSoloElHashYEnlacesPorAprobador(t *testing.T) {
	ruta := filepath.Join(t.TempDir(), "a.json")
	a, _ := Abrir(ruta)
	en, err := a.Crear("t1", nueva(Aprobador{Usuario: "ANA", Canal: "correo", Destino: "ana@empresa.mx"}, Aprobador{Usuario: "LUIS", Canal: "portal"}), "https://x.kosmostek.com/", t0)
	if err != nil || len(en) != 2 {
		t.Fatalf("crear: %v %d", err, len(en))
	}
	if !strings.HasPrefix(en[0].URL, "https://x.kosmostek.com/a/") || en[0].Token == en[1].Token || len(en[0].Token) < 40 {
		t.Fatalf("enlace mal formado: %+v", en[0])
	}
	b, _ := os.ReadFile(ruta)
	if strings.Contains(string(b), en[0].Token) {
		t.Fatal("el token en claro no debe guardarse")
	}
	// Reabrir conserva todo.
	a2, err := Abrir(ruta)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := a2.PorToken(en[0].Token); err != nil {
		t.Fatal("no se recuperó la solicitud tras reabrir")
	}
}

func TestDecidirUnaSolaVezAnulaHermanosYExigeMotivo(t *testing.T) {
	a, _ := Abrir("")
	en, _ := a.Crear("t1", nueva(Aprobador{Usuario: "ANA", Canal: "portal"}, Aprobador{Usuario: "LUIS", Canal: "portal"}), "https://x", t0)
	if _, err := a.Decidir(en[0].Token, false, "  ", t0); err != ErrComentario {
		t.Fatalf("rechazar sin motivo debe fallar: %v", err)
	}
	s, err := a.Decidir(en[0].Token, true, "ok", t0.Add(time.Hour))
	if err != nil || s.Estado != Aprobada {
		t.Fatalf("aprobar: %v %s", err, s.Estado)
	}
	if _, err := a.Decidir(en[0].Token, false, "otra vez", t0.Add(2*time.Hour)); err != ErrYaDecidida {
		t.Fatalf("el token debe servir una vez: %v", err)
	}
	if s2, _ := a.PorToken(en[1].Token); s2.Estado != Anulada {
		t.Fatalf("el otro aprobador del nivel debe quedar anulado: %s", s2.Estado)
	}
	d := a.Decisiones("t1")
	if len(d) != 1 || d[0].Usuario != "ANA" {
		t.Fatalf("decisiones: %+v", d)
	}
	if len(a.Decisiones("otro-tenant")) != 0 {
		t.Fatal("un tenant no ve decisiones de otro")
	}
	if n, _ := a.Confirmar("otro-tenant", []string{d[0].ID}); n != 0 {
		t.Fatal("otro tenant no puede confirmar")
	}
	if n, _ := a.Confirmar("t1", []string{d[0].ID}); n != 1 || len(a.Decisiones("t1")) != 0 {
		t.Fatal("confirmar debe sacarla de la lista")
	}
}

func TestVencida(t *testing.T) {
	a, _ := Abrir("")
	n := nueva(Aprobador{Usuario: "ANA", Canal: "portal"})
	n.VenceHoras = 1
	en, _ := a.Crear("t1", n, "https://x", t0)
	if _, err := a.Decidir(en[0].Token, true, "", t0.Add(2*time.Hour)); err != ErrVencida {
		t.Fatalf("debe vencer: %v", err)
	}
	if n, _ := a.Purgar(t0.Add(40*24*time.Hour), 30*24*time.Hour); n != 1 {
		t.Fatalf("purga: %d", n)
	}
}

func TestValidarDestinoEvitaSSRF(t *testing.T) {
	malos := map[string]string{
		"slack":      "https://169.254.169.254/latest",
		"teams":      "https://evil.com/x.logic.azure.com",
		"googlechat": "http://chat.googleapis.com/v1/spaces/x",
		"whatsapp":   "5512345678",
		"telegram":   "@usuario",
		"correo":     "no-es-correo",
	}
	for c, d := range malos {
		if ValidarDestino(c, d) == nil {
			t.Errorf("%s debió rechazar %q", c, d)
		}
	}
	buenos := map[string]string{
		"slack":      "https://hooks.slack.com/services/T/B/X",
		"teams":      "https://prod-12.westus.logic.azure.com:443/workflows/abc",
		"googlechat": "https://chat.googleapis.com/v1/spaces/AAA/messages?key=k",
		"whatsapp":   "+5215512345678",
		"telegram":   "-1001234567",
		"correo":     "ana@empresa.mx",
	}
	for c, d := range buenos {
		if err := ValidarDestino(c, d); err != nil {
			t.Errorf("%s debió aceptar %q: %v", c, d, err)
		}
	}
}

func TestTelegramYWhatsApp(t *testing.T) {
	var cuerpos []map[string]any
	var rutas []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		b, _ := io.ReadAll(r.Body)
		var m map[string]any
		_ = json.Unmarshal(b, &m)
		cuerpos = append(cuerpos, m)
		rutas = append(rutas, r.URL.Path+" "+r.Header.Get("Authorization"))
	}))
	defer srv.Close()
	d := &Despachador{TelegramToken: "TKN", TelegramAPI: srv.URL, WhatsAppToken: "WA", WhatsAppTelefonoID: "123", WhatsAppPlantilla: "kosmos_aprobacion", WhatsAppAPI: srv.URL}
	m := Mensaje{Titulo: "Pago", Empresa: "Relojes", Importe: "$1.00 MXN", URL: "https://x/a/tok", Token: "tok"}
	if err := d.Enviar(context.Background(), "telegram", "123456", m); err != nil {
		t.Fatal(err)
	}
	if err := d.Enviar(context.Background(), "whatsapp", "+5215512345678", m); err != nil {
		t.Fatal(err)
	}
	if rutas[0] != "/botTKN/sendMessage " || rutas[1] != "/123/messages Bearer WA" {
		t.Fatalf("rutas: %v", rutas)
	}
	if cuerpos[1]["type"] != "template" || cuerpos[1]["to"] != "5215512345678" {
		t.Fatalf("WhatsApp debe usar plantilla: %v", cuerpos[1])
	}
	if err := (&Despachador{}).Enviar(context.Background(), "telegram", "123456", m); err != ErrCanalSinConfigurar {
		t.Fatalf("sin token: %v", err)
	}
}

func TestErrorDeEnvioNoFiltraElToken(t *testing.T) {
	d := &Despachador{TelegramToken: "SECRETO-BOT", TelegramAPI: "https://127.0.0.1:1"}
	err := d.Enviar(context.Background(), "telegram", "123456", Mensaje{URL: "https://x"})
	if err == nil || strings.Contains(err.Error(), "SECRETO-BOT") {
		t.Fatalf("el error no debe incluir el token: %v", err)
	}
}

func TestPaginaGETNoDecideYPOSTSi(t *testing.T) {
	a, _ := Abrir("")
	en, _ := a.Crear("t1", nueva(Aprobador{Usuario: "ANA", Nombre: "Ana <b>", Canal: "portal"}), "https://x", t0)
	p := &Pagina{Almacen: a, Ahora: func() time.Time { return t0 }}
	mux := http.NewServeMux()
	mux.Handle("GET /a/{token}", p)
	mux.Handle("POST /a/{token}", p)

	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, httptest.NewRequest("GET", "/a/"+en[0].Token, nil))
	html := rec.Body.String()
	if rec.Code != 200 || !strings.Contains(html, "$54,321.84") || !strings.Contains(html, "Parte de KOSMOS TEK Software Grupo") {
		t.Fatalf("GET: %d %s", rec.Code, html)
	}
	if strings.Contains(html, "Ana <b>") {
		t.Fatal("el nombre debe escaparse")
	}
	if s, _ := a.PorToken(en[0].Token); s.Estado != Pendiente {
		t.Fatal("GET nunca debe decidir")
	}
	rec = httptest.NewRecorder()
	req := httptest.NewRequest("POST", "/a/"+en[0].Token, strings.NewReader(url.Values{"decision": {"rechazar"}, "comentario": {"Falta la OC"}}.Encode()))
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	mux.ServeHTTP(rec, req)
	if rec.Code != 200 || !strings.Contains(rec.Body.String(), "Rechazada") {
		t.Fatalf("POST: %d %s", rec.Code, rec.Body.String())
	}
	rec = httptest.NewRecorder()
	mux.ServeHTTP(rec, httptest.NewRequest("GET", "/a/no-existe", nil))
	if rec.Code != 404 {
		t.Fatalf("token inválido: %d", rec.Code)
	}
}

func TestPesosYFecha(t *testing.T) {
	if Pesos(5432184) != "$54,321.84" || Pesos(5) != "$0.05" || Pesos(-123456789) != "-$1,234,567.89" {
		t.Fatalf("pesos: %s %s %s", Pesos(5432184), Pesos(5), Pesos(-123456789))
	}
	if f := Fecha(time.Date(2026, 11, 17, 20, 5, 0, 0, time.UTC)); f != "17 nov 2026, 14:05" {
		t.Fatalf("fecha: %s", f)
	}
}

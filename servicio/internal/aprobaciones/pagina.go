package aprobaciones

import (
	"errors"
	"html/template"
	"net/http"
	"strings"
	"time"
)

var meses = [...]string{"ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"}

// Fecha da formato «17 nov 2026, 14:05» en hora del centro de México.
func Fecha(t time.Time) string {
	if loc, err := time.LoadLocation("America/Mexico_City"); err == nil {
		t = t.In(loc)
	}
	return strings.TrimSpace(t.Format("2") + " " + meses[t.Month()-1] + " " + t.Format("2006, 15:04"))
}

// Pagina atiende /a/{token}: GET muestra, POST decide.
type Pagina struct {
	Almacen *Almacen
	Ahora   func() time.Time
}

type vista struct {
	S        Solicitud
	Importe  string
	Vence    string
	Mensaje  string
	Error    string
	Decidir  bool
	Decidida bool
}

func (p *Pagina) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	h := w.Header()
	h.Set("Content-Type", "text/html; charset=utf-8")
	h.Set("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'")
	h.Set("Referrer-Policy", "no-referrer")
	h.Set("X-Robots-Tag", "noindex, nofollow")
	token := r.PathValue("token")
	ahora := p.Ahora()
	s, err := p.Almacen.PorToken(token)
	if err != nil {
		w.WriteHeader(http.StatusNotFound)
		_ = plantilla.Execute(w, vista{Error: "El enlace no existe o ya no es válido. Pide que te envíen la solicitud de nuevo desde Business Central."})
		return
	}
	v := vista{S: s, Importe: Pesos(s.ImporteCentavos) + " " + s.Moneda, Vence: Fecha(s.Vence)}
	if r.Method == http.MethodPost {
		if err := r.ParseForm(); err != nil {
			w.WriteHeader(http.StatusBadRequest)
			v.Error = "No se pudo leer tu respuesta. Intenta de nuevo."
			_ = plantilla.Execute(w, v)
			return
		}
		aprobar := r.PostFormValue("decision") == "aprobar"
		if !aprobar && r.PostFormValue("decision") != "rechazar" {
			w.WriteHeader(http.StatusBadRequest)
			v.Error = "Elige aprobar o rechazar."
			v.Decidir = true
			_ = plantilla.Execute(w, v)
			return
		}
		s2, err := p.Almacen.Decidir(token, aprobar, r.PostFormValue("comentario"), ahora)
		switch {
		case err == nil:
			v.S = s2
			v.Decidida = true
			v.Mensaje = "Listo. Tu decisión se aplicará en Business Central en los próximos minutos."
		case errors.Is(err, ErrComentario):
			w.WriteHeader(http.StatusUnprocessableEntity)
			v.Error = ErrComentario.Error() + "."
			v.Decidir = true
		default:
			w.WriteHeader(http.StatusConflict)
			v.S = s2
			v.Decidida = s2.Estado != Pendiente
			v.Error = mayuscula(err.Error()) + "."
		}
		_ = plantilla.Execute(w, v)
		return
	}
	switch {
	case s.Estado != Pendiente:
		v.Decidida = true
	case ahora.After(s.Vence):
		v.Error = mayuscula(ErrVencida.Error()) + "."
	default:
		v.Decidir = true
	}
	_ = plantilla.Execute(w, v)
}

func mayuscula(s string) string {
	if s == "" {
		return s
	}
	r := []rune(s)
	return strings.ToUpper(string(r[0])) + string(r[1:])
}

var plantilla = template.Must(template.New("a").Funcs(template.FuncMap{
	"estado": func(e string) string {
		switch e {
		case Aprobada:
			return "Aprobada"
		case Rechazada:
			return "Rechazada"
		case Anulada:
			return "Ya la decidió otra persona"
		}
		return "Pendiente"
	},
}).Parse(`<!doctype html>
<html lang="es-MX"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex"><title>Aprobación · KOSMOS Fiscal AI MX</title>
<style>
:root{--bg:#0B1020;--panel:#121A30;--line:#24304F;--text:#E8EEF9;--muted:#93A1BD;--ok:#34D399;--bad:#F87171;--cyan:#22D3EE;--gold:#F5B942}
@media (prefers-color-scheme: light){:root{--bg:#F4F7FB;--panel:#FFFFFF;--line:#D9E1EE;--text:#0B1530;--muted:#55627D;--ok:#0F9F6E;--bad:#D23F3F;--cyan:#0E7490;--gold:#B7791F}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:16px/1.5 Inter,system-ui,-apple-system,"Segoe UI",sans-serif}
main{max-width:560px;margin:0 auto;padding:24px 16px}
.marca{font-weight:800;letter-spacing:.08em;color:var(--cyan);font-size:13px}
.card{background:var(--panel);border:1px solid var(--line);border-radius:16px;padding:20px;margin-top:12px}
h1{font-size:20px;margin:4px 0 8px}.muted{color:var(--muted);font-size:14px}.num{font-variant-numeric:tabular-nums;font-size:28px;font-weight:700}
.desc{white-space:pre-wrap;margin:12px 0}
textarea{width:100%;min-height:80px;border-radius:10px;border:1px solid var(--line);background:var(--bg);color:var(--text);padding:10px;font:inherit}
.botones{display:flex;gap:12px;margin-top:12px;flex-wrap:wrap}
button{flex:1;min-width:140px;border:0;border-radius:12px;padding:14px;font:inherit;font-weight:700;cursor:pointer}
.si{background:var(--ok);color:#04130C}.no{background:transparent;color:var(--bad);border:1px solid var(--bad)}
.aviso{border-left:4px solid var(--gold);padding:8px 12px;margin-top:12px}.error{border-left-color:var(--bad)}.bien{border-left-color:var(--ok)}
footer{margin-top:24px;text-align:center;color:var(--muted);font-size:12px}
</style></head><body><main>
<div class="marca">KOSMOS FISCAL AI MX · APROBACIÓN</div>
{{if .S.ID}}<div class="card">
<div class="muted">{{.S.Empresa}}</div>
<h1>{{.S.Titulo}}</h1>
<div class="num">{{.Importe}}</div>
{{if .S.Descripcion}}<div class="desc">{{.S.Descripcion}}</div>{{end}}
<div class="muted">Para {{if .S.Nombre}}{{.S.Nombre}}{{else}}{{.S.Usuario}}{{end}} · vence el {{.Vence}}</div>
{{if .Decidir}}
<form method="post" autocomplete="off">
<label class="muted" for="c">Comentario (obligatorio si rechazas)</label>
<textarea id="c" name="comentario" maxlength="250"></textarea>
<div class="botones">
<button class="si" name="decision" value="aprobar" type="submit">Aprobar</button>
<button class="no" name="decision" value="rechazar" type="submit">Rechazar</button>
</div></form>
{{end}}
{{if .Decidida}}<div class="aviso bien">Estado: <strong>{{estado .S.Estado}}</strong>{{if .S.Comentario}} · «{{.S.Comentario}}»{{end}}</div>{{end}}
</div>{{end}}
{{if .Mensaje}}<div class="aviso bien">{{.Mensaje}}</div>{{end}}
{{if .Error}}<div class="aviso error">{{.Error}}</div>{{end}}
<footer>Este enlace es personal y sirve una sola vez. Business Central vuelve a validar tu permiso antes de aplicar la decisión.<br>Parte de KOSMOS TEK Software Grupo</footer>
</main></body></html>`))

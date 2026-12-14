package api

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/aprobaciones"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
)

func mayuscula(s string) string {
	if s == "" {
		return s
	}
	r := []rune(s)
	return strings.ToUpper(string(r[0])) + string(r[1:])
}

func (s *Servidor) licencia(w http.ResponseWriter, _ *http.Request, lic licencias.Licencia) {
	mods := lic.Modulos
	if len(mods) == 0 {
		mods = licencias.ModulosConocidos
	}
	s.json(w, 200, map[string]any{"plan": lic.Plan, "vence": lic.Vence, "modulos": mods, "paginasMes": lic.PaginasMes, "permiteExceso": lic.PermiteExceso})
}

func (s *Servidor) sinRelevo(w http.ResponseWriter) bool {
	if s.Aprobaciones == nil || s.URLPublica == "" {
		s.error(w, 503, "APROBACIONES_NO_DISPONIBLES", "Las aprobaciones fuera de Business Central no están activadas en este servicio. Aprueba desde Business Central.", nil)
		return true
	}
	return false
}

type resultadoEnvio struct {
	ID      string `json:"id"`
	Usuario string `json:"usuario"`
	Canal   string `json:"canal"`
	URL     string `json:"url"`
	Enviado bool   `json:"enviado"`
	Error   string `json:"error,omitempty"`
}

// crearAprobacion registra la solicitud y la envía por el canal de cada aprobador. El correo lo envía Business
// Central (con la cuenta de la empresa); por eso la URL se devuelve siempre.
func (s *Servidor) crearAprobacion(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	if s.sinRelevo(w) {
		return
	}
	var n aprobaciones.Nueva
	if !s.leerJSON(w, r, &n) {
		return
	}
	enlaces, err := s.Aprobaciones.Crear(lic.Tenant, n, s.URLPublica, s.Ahora())
	if err != nil {
		s.error(w, 422, "SOLICITUD_INVALIDA", mayuscula(err.Error())+".", nil)
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 30*time.Second)
	defer cancel()
	res := make([]resultadoEnvio, 0, len(enlaces))
	for _, e := range enlaces {
		re := resultadoEnvio{ID: e.ID, Usuario: e.Usuario, Canal: e.Canal, URL: e.URL}
		if e.Canal == "correo" || e.Canal == "portal" {
			res = append(res, re)
			continue
		}
		if s.Canales == nil {
			re.Error = aprobaciones.ErrCanalSinConfigurar.Error()
		} else if err := s.Canales.Enviar(ctx, e.Canal, e.Destino, aprobaciones.Mensaje{
			Titulo: n.Titulo, Texto: n.Descripcion, Empresa: n.Empresa, Importe: aprobaciones.Pesos(n.ImporteCentavos) + " " + monedaO(n.Moneda),
			URL: e.URL, Token: e.Token,
		}); err != nil {
			re.Error = err.Error()
			s.Log.Warn("aprobacion_envio", "canal", e.Canal, "tenant", lic.Tenant, "err", err.Error())
		} else {
			re.Enviado = true
		}
		res = append(res, re)
	}
	s.json(w, 201, map[string]any{"enlaces": res})
}

func monedaO(m string) string {
	if m == "" {
		return "MXN"
	}
	return m
}

type decision struct {
	ID         string `json:"id"`
	Referencia string `json:"referencia"`
	Usuario    string `json:"usuario"`
	Canal      string `json:"canal"`
	Estado     string `json:"estado"`
	Comentario string `json:"comentario"`
	DecididaEn string `json:"decididaEn"`
}

func (s *Servidor) decisiones(w http.ResponseWriter, _ *http.Request, lic licencias.Licencia) {
	if s.sinRelevo(w) {
		return
	}
	lista := s.Aprobaciones.Decisiones(lic.Tenant)
	out := make([]decision, 0, len(lista))
	for _, d := range lista {
		out = append(out, decision{ID: d.ID, Referencia: d.Referencia, Usuario: d.Usuario, Canal: d.Canal, Estado: d.Estado,
			Comentario: d.Comentario, DecididaEn: d.DecididaEn.UTC().Format(time.RFC3339)})
	}
	s.json(w, 200, map[string]any{"decisiones": out})
}

func (s *Servidor) confirmarDecisiones(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	if s.sinRelevo(w) {
		return
	}
	var c struct {
		IDs []string `json:"ids"`
	}
	if !s.leerJSON(w, r, &c) {
		return
	}
	n, err := s.Aprobaciones.Confirmar(lic.Tenant, c.IDs)
	if err != nil {
		s.error(w, 500, "NO_GUARDADO", "No se pudo guardar la confirmación; se reintentará.", nil)
		return
	}
	s.json(w, 200, map[string]any{"confirmadas": n})
}

func (s *Servidor) cancelarAprobacion(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	if s.sinRelevo(w) {
		return
	}
	var c struct {
		Referencia string `json:"referencia"`
	}
	if !s.leerJSON(w, r, &c) {
		return
	}
	if c.Referencia == "" {
		s.error(w, 422, "SIN_REFERENCIA", "Falta la referencia de la solicitud a cancelar.", nil)
		return
	}
	n, err := s.Aprobaciones.Cancelar(lic.Tenant, c.Referencia, s.Ahora())
	if err != nil && !errors.Is(err, aprobaciones.ErrNoExiste) {
		s.error(w, 500, "NO_GUARDADO", "No se pudo cancelar; se reintentará.", nil)
		return
	}
	s.json(w, 200, map[string]any{"canceladas": n})
}

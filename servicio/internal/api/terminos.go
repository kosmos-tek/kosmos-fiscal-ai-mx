package api

import (
	"errors"
	"net"
	"net/http"
	"strings"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/terminos"
)

type solicitudTerminos struct {
	Version string `json:"version"`
	Usuario string `json:"usuario"`
	Nombre  string `json:"nombre"`
	Empresa string `json:"empresa"`
	Huella  string `json:"huella"`
	Edicion string `json:"edicion"`
}

func (s *Servidor) estadoTerminos(w http.ResponseWriter, _ *http.Request, lic licencias.Licencia) {
	aceptados := s.Terminos == nil || s.Terminos.Vigente(lic.Tenant, s.TerminosMinima)
	s.json(w, 200, map[string]any{"versionMinima": s.TerminosMinima, "aceptados": aceptados})
}

func (s *Servidor) aceptarTerminos(w http.ResponseWriter, r *http.Request, lic licencias.Licencia) {
	if s.Terminos == nil {
		s.error(w, 503, "TERMINOS_NO_DISPONIBLES", "Este servicio no guarda aceptaciones de términos. La aceptación quedó registrada en Business Central.", nil)
		return
	}
	var sol solicitudTerminos
	if !s.leerJSON(w, r, &sol) {
		return
	}
	err := s.Terminos.Registrar(terminos.Aceptacion{
		Tenant: lic.Tenant, Version: sol.Version, Usuario: corta(sol.Usuario, 80), Nombre: corta(sol.Nombre, 120),
		Empresa: corta(sol.Empresa, 120), Huella: sol.Huella, Edicion: corta(sol.Edicion, 30), IP: ipCliente(r), Fecha: s.Ahora().UTC(),
	})
	if errors.Is(err, terminos.ErrIncompleta) {
		s.error(w, 400, "ACEPTACION_INCOMPLETA", mayuscula(err.Error())+".", nil)
		return
	}
	if err != nil {
		s.Log.Error("terminos", "err", err.Error(), "tenant", lic.Tenant)
		s.error(w, 500, "TERMINOS_NO_GUARDADOS", "No se pudo guardar la aceptación. Intenta de nuevo en unos minutos.", nil)
		return
	}
	s.json(w, 201, map[string]any{"aceptados": s.Terminos.Vigente(lic.Tenant, s.TerminosMinima)})
}

// ipCliente toma la IP que agrega Caddy (primer salto) o la de la conexión.
func ipCliente(r *http.Request) string {
	if f := r.Header.Get("X-Forwarded-For"); f != "" {
		return corta(strings.TrimSpace(strings.Split(f, ",")[0]), 45)
	}
	if h, _, err := net.SplitHostPort(r.RemoteAddr); err == nil {
		return h
	}
	return ""
}

func corta(s string, n int) string {
	s = strings.TrimSpace(s)
	if r := []rune(s); len(r) > n {
		return string(r[:n])
	}
	return s
}

// Package terminos guarda la evidencia de que cada usuario del cliente aceptó los términos y condiciones de
// KOSMOS Fiscal AI MX. Es de sólo inserción: una aceptación nunca se modifica ni se borra.
package terminos

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"strings"
	"sync"
	"time"
)

// Aceptacion es la evidencia de una aceptación.
type Aceptacion struct {
	Tenant  string    `json:"tenant"`
	Version string    `json:"version"` // AAAA-MM; se comparan como texto
	Usuario string    `json:"usuario"`
	Nombre  string    `json:"nombre,omitempty"`
	Empresa string    `json:"empresa,omitempty"`
	Huella  string    `json:"huella"` // SHA-256 del texto que vio el usuario
	Edicion string    `json:"edicion,omitempty"`
	IP      string    `json:"ip,omitempty"`
	Fecha   time.Time `json:"fecha"`
}

// Almacen de aceptaciones en un archivo JSON (modo 0600, escritura atómica). Ruta vacía = sólo memoria.
type Almacen struct {
	mu    sync.RWMutex
	ruta  string
	lista []Aceptacion
}

// Abrir carga el archivo si existe.
func Abrir(ruta string) (*Almacen, error) {
	a := &Almacen{ruta: ruta}
	if ruta == "" {
		return a, nil
	}
	b, err := os.ReadFile(ruta)
	if errors.Is(err, os.ErrNotExist) {
		return a, nil
	}
	if err != nil {
		return nil, err
	}
	if err := json.Unmarshal(b, &a.lista); err != nil {
		return nil, fmt.Errorf("terminos: %w", err)
	}
	return a, nil
}

// ErrIncompleta indica que a la aceptación le falta un dato obligatorio.
var ErrIncompleta = errors.New("la aceptación necesita versión (AAAA-MM), usuario y huella del texto")

// Registrar agrega una aceptación.
func (a *Almacen) Registrar(ac Aceptacion) error {
	ac.Version, ac.Usuario, ac.Huella = strings.TrimSpace(ac.Version), strings.TrimSpace(ac.Usuario), strings.ToLower(strings.TrimSpace(ac.Huella))
	if ac.Tenant == "" || !versionValida(ac.Version) || ac.Usuario == "" || len(ac.Huella) != 64 {
		return ErrIncompleta
	}
	a.mu.Lock()
	defer a.mu.Unlock()
	a.lista = append(a.lista, ac)
	if err := a.guardar(); err != nil {
		a.lista = a.lista[:len(a.lista)-1]
		return err
	}
	return nil
}

// Vigente dice si alguien del tenant aceptó la versión mínima o una posterior.
func (a *Almacen) Vigente(tenant, minima string) bool {
	if minima == "" {
		return true
	}
	a.mu.RLock()
	defer a.mu.RUnlock()
	for _, ac := range a.lista {
		if ac.Tenant == tenant && ac.Version >= minima {
			return true
		}
	}
	return false
}

// Del devuelve las aceptaciones de un tenant (evidencia para soporte o un juicio).
func (a *Almacen) Del(tenant string) []Aceptacion {
	a.mu.RLock()
	defer a.mu.RUnlock()
	var r []Aceptacion
	for _, ac := range a.lista {
		if ac.Tenant == tenant {
			r = append(r, ac)
		}
	}
	return r
}

func versionValida(v string) bool {
	_, err := time.Parse("2006-01", v)
	return err == nil
}

func (a *Almacen) guardar() error {
	if a.ruta == "" {
		return nil
	}
	b, err := json.Marshal(a.lista)
	if err != nil {
		return err
	}
	tmp := a.ruta + ".tmp"
	if err := os.WriteFile(tmp, b, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, a.ruta)
}

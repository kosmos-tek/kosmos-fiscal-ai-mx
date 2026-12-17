// Package licencias valida las llaves de licencia de la edición Lite. KOSMOS sólo guarda el hash SHA-256 de cada
// llave; la llave completa se entrega una vez al cliente y vive en el almacenamiento aislado de su Business Central.
package licencias

import (
	"crypto/sha256"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"sync"
	"time"
)

// Licencia de un cliente (un tenant de Business Central).
type Licencia struct {
	Cliente       string `json:"cliente"`       // nombre comercial (para la factura de KOSMOS)
	Tenant        string `json:"tenant"`        // ID del tenant de Microsoft Entra; la llave sólo sirve desde ese tenant
	HashLlave     string `json:"hashLlave"`     // SHA-256 en hex de la llave
	Plan          string `json:"plan"`          // esencial | profesional | corporativo
	PaginasMes    int    `json:"paginasMes"`    // páginas incluidas al mes; 0 = sin límite
	PermiteExceso bool   `json:"permiteExceso"` // true: se cobra el excedente; false: se detiene al llegar al límite
	Vence         string `json:"vence"`         // AAAA-MM-DD
	// Suspendida corta todas las funciones del cliente (descarga masiva, cruces, complementos, cobranza, lectura,
	// aprobaciones). La extensión deja de procesar y muestra el mensaje; los datos del cliente en Business Central
	// no se tocan. Es interno de KOSMOS: el mensaje al cliente es neutro.
	Suspendida bool `json:"suspendida,omitempty"`
	// Modulos habilitados (vacío = todos los del plan). Ver ModulosConocidos.
	Modulos []string `json:"modulos,omitempty"`
}

// ModulosConocidos son los módulos que el servicio puede habilitar o cortar por cliente.
var ModulosConocidos = []string{"bancos", "cfdi", "descarga-masiva", "cxp", "cobranza", "complementos", "gastos",
	"compras", "cfo", "cierre", "impuestos", "aprobaciones"}

// Permite indica si el módulo está habilitado para el cliente.
func (l Licencia) Permite(modulo string) bool {
	if len(l.Modulos) == 0 {
		return true
	}
	for _, m := range l.Modulos {
		if strings.EqualFold(m, modulo) {
			return true
		}
	}
	return false
}

// ErrSuspendida se devuelve cuando KOSMOS suspendió el servicio del cliente.
var ErrSuspendida = fmt.Errorf("el servicio de KOSMOS Fiscal AI MX está suspendido para tu empresa; comunícate con KOSMOS TEK para reactivarlo")

// Registro de licencias. Se recarga del archivo sin reiniciar (suspender o reactivar toma efecto en un minuto).
type Registro struct {
	mu   sync.RWMutex
	ruta string
	lic  []Licencia
}

// Cargar lee el archivo JSON de licencias.
func Cargar(ruta string) (*Registro, error) {
	b, err := os.ReadFile(ruta)
	if err != nil {
		return nil, err
	}
	var l []Licencia
	if err := json.Unmarshal(b, &l); err != nil {
		return nil, fmt.Errorf("licencias: %w", err)
	}
	return &Registro{ruta: ruta, lic: l}, nil
}

// Recargar vuelve a leer el archivo. Si el archivo nuevo está dañado, se conserva el anterior.
func (r *Registro) Recargar() error {
	if r.ruta == "" {
		return nil
	}
	n, err := Cargar(r.ruta)
	if err != nil {
		return err
	}
	r.mu.Lock()
	r.lic = n.lic
	r.mu.Unlock()
	return nil
}

// Nuevo crea un registro en memoria (pruebas).
func Nuevo(l ...Licencia) *Registro { return &Registro{lic: l} }

// Reemplazar cambia las licencias en memoria (pruebas).
func (r *Registro) Reemplazar(l ...Licencia) { r.mu.Lock(); r.lic = l; r.mu.Unlock() }

// Hash devuelve el hash que se guarda de una llave.
func Hash(llave string) string {
	h := sha256.Sum256([]byte(llave))
	return hex.EncodeToString(h[:])
}

// Validar busca la licencia de la llave y comprueba tenant y vigencia.
func (r *Registro) Validar(llave, tenant string, hoy time.Time) (Licencia, error) {
	h := Hash(llave)
	r.mu.RLock()
	defer r.mu.RUnlock()
	for _, l := range r.lic {
		if subtle.ConstantTimeCompare([]byte(h), []byte(strings.ToLower(l.HashLlave))) != 1 {
			continue
		}
		if !strings.EqualFold(l.Tenant, tenant) {
			return Licencia{}, fmt.Errorf("la licencia no corresponde a este tenant de Business Central")
		}
		if l.Vence != "" && hoy.Format("2006-01-02") > l.Vence {
			return Licencia{}, fmt.Errorf("la licencia venció el %s; renueva tu suscripción con KOSMOS TEK", l.Vence)
		}
		if l.Suspendida {
			return Licencia{}, ErrSuspendida
		}
		return l, nil
	}
	return Licencia{}, fmt.Errorf("licencia no válida")
}

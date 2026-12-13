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
}

// Registro de licencias cargado al arrancar.
type Registro struct{ lic []Licencia }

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
	return &Registro{lic: l}, nil
}

// Nuevo crea un registro en memoria (pruebas).
func Nuevo(l ...Licencia) *Registro { return &Registro{lic: l} }

// Hash devuelve el hash que se guarda de una llave.
func Hash(llave string) string {
	h := sha256.Sum256([]byte(llave))
	return hex.EncodeToString(h[:])
}

// Validar busca la licencia de la llave y comprueba tenant y vigencia.
func (r *Registro) Validar(llave, tenant string, hoy time.Time) (Licencia, error) {
	h := Hash(llave)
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
		return l, nil
	}
	return Licencia{}, fmt.Errorf("licencia no válida")
}

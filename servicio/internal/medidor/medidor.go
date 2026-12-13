// Package medidor cuenta páginas y tokens por cliente y mes para cobrar el plan y vigilar el costo de IA.
// Sólo guarda metadatos (cliente, fecha, páginas, tokens, modelo): nunca el PDF, montos, nombres ni cuentas.
package medidor

import (
	"bytes"
	"encoding/json"
	"os"
	"sync"
	"time"
)

// Uso acumulado de un cliente en un mes.
type Uso struct {
	Paginas       int   `json:"paginas"`
	Lecturas      int   `json:"lecturas"`
	Sugerencias   int   `json:"sugerencias"`
	TokensEntrada int64 `json:"tokensEntrada"`
	TokensSalida  int64 `json:"tokensSalida"`
}

// Medidor guarda el uso en memoria y lo agrega a un archivo JSONL (si se configuró) para facturación.
type Medidor struct {
	mu   sync.Mutex
	uso  map[string]*Uso // tenant|AAAA-MM
	ruta string
}

func Nuevo(ruta string) *Medidor { return &Medidor{uso: map[string]*Uso{}, ruta: ruta} }

func clave(tenant string, t time.Time) string { return tenant + "|" + t.Format("2006-01") }

// Del mes devuelve el uso del cliente en el mes de t.
func (m *Medidor) Del(tenant string, t time.Time) Uso {
	m.mu.Lock()
	defer m.mu.Unlock()
	if u := m.uso[clave(tenant, t)]; u != nil {
		return *u
	}
	return Uso{}
}

// Registrar suma un evento.
func (m *Medidor) Registrar(tenant string, t time.Time, tipo string, paginas int, modelo string, entrada, salida int64) {
	m.mu.Lock()
	defer m.mu.Unlock()
	k := clave(tenant, t)
	u := m.uso[k]
	if u == nil {
		u = &Uso{}
		m.uso[k] = u
	}
	u.Paginas += paginas
	u.TokensEntrada += entrada
	u.TokensSalida += salida
	if tipo == "lectura" {
		u.Lecturas++
	} else {
		u.Sugerencias++
	}
	if m.ruta == "" {
		return
	}
	var b bytes.Buffer
	_ = json.NewEncoder(&b).Encode(map[string]any{"ts": t.UTC().Format(time.RFC3339), "tenant": tenant, "tipo": tipo, "paginas": paginas, "modelo": modelo, "tokensEntrada": entrada, "tokensSalida": salida})
	if f, err := os.OpenFile(m.ruta, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o600); err == nil {
		_, _ = f.Write(b.Bytes())
		_ = f.Close()
	}
}

// Package ia contiene la lógica de IA de KOSMOS Fiscal AI: qué modelo atiende cada tarea, el prompt y el esquema
// con que se leen los estados de cuenta, y el cliente de Claude. Nada de lo que entra se guarda.
package ia

import (
	"context"
	_ "embed"
	"encoding/json"
	"fmt"
	"os"
)

//go:embed recursos/estado-cuenta.schema.json
var EsquemaEstadoCuenta []byte

//go:embed recursos/prompt-estado-cuenta.md
var PromptEstadoCuenta string

// Tarea define qué tan difícil y crítico es un trabajo; el enrutador elige el modelo con eso.
type Tarea string

const (
	TareaTriaje     Tarea = "triaje"     // clasificar o extraer datos simples
	TareaLectura    Tarea = "lectura"    // leer un estado de cuenta completo
	TareaSugerencia Tarea = "sugerencia" // proponer con qué movimiento conciliar un renglón
	TareaExcepcion  Tarea = "excepcion"  // explicar diferencias complejas (cierre, auditoría)
	TareaAsistente  Tarea = "asistente"  // contestar una pregunta libre en el chat de Business Central
)

// Modelo devuelve el modelo de Claude para la tarea. Se puede cambiar por variable de entorno
// (KOSMOS_MODELO_LECTURA, etc.) sin recompilar.
func Modelo(t Tarea) string {
	porDefecto := map[Tarea]string{
		TareaTriaje:     "claude-haiku-5-5",
		TareaLectura:    "claude-sonnet-5-5",
		TareaSugerencia: "claude-sonnet-5-5",
		TareaExcepcion:  "claude-opus-5-5",
		TareaAsistente:  "claude-haiku-5-5",
	}
	if v := os.Getenv("KOSMOS_MODELO_" + upper(string(t))); v != "" {
		return v
	}
	return porDefecto[t]
}

func upper(s string) string {
	b := []byte(s)
	for i, c := range b {
		if c >= 'a' && c <= 'z' {
			b[i] = c - 32
		}
	}
	return string(b)
}

// Movimiento y EstadoCuenta siguen exactamente recursos/estado-cuenta.schema.json.
type Movimiento struct {
	Fecha       string  `json:"fecha"`
	Descripcion string  `json:"descripcion"`
	Referencia  string  `json:"referencia"`
	Cargo       float64 `json:"cargo"`
	Abono       float64 `json:"abono"`
	Saldo       float64 `json:"saldo"`
	TieneSaldo  bool    `json:"tiene_saldo"`
	Pagina      int     `json:"pagina"`
	Confianza   int     `json:"confianza"`
}

type EstadoCuenta struct {
	EsEstadoDeCuenta bool         `json:"es_estado_de_cuenta"`
	Banco            string       `json:"banco"`
	NumeroCuenta     string       `json:"numero_cuenta"`
	CLABE            string       `json:"clabe"`
	Moneda           string       `json:"moneda"`
	PeriodoInicio    string       `json:"periodo_inicio"`
	PeriodoFin       string       `json:"periodo_fin"`
	SaldoInicial     float64      `json:"saldo_inicial"`
	SaldoFinal       float64      `json:"saldo_final"`
	TotalCargos      float64      `json:"total_cargos"`
	TotalAbonos      float64      `json:"total_abonos"`
	Movimientos      []Movimiento `json:"movimientos"`
	Advertencias     []string     `json:"advertencias"`
}

// Consumo de tokens de una llamada (para medir el costo por cliente; no contiene datos del cliente).
type Consumo struct {
	Modelo        string `json:"modelo"`
	TokensEntrada int64  `json:"tokensEntrada"`
	TokensSalida  int64  `json:"tokensSalida"`
}

// Sugerencia de conciliación para un renglón que las reglas no resolvieron. Nunca se aplica sola.
type Sugerencia struct {
	Candidato string `json:"candidato"` // id del candidato elegido o "" si ninguno
	Confianza int    `json:"confianza"` // 0-100
	Razon     string `json:"razon"`     // explicación en español para quien revisa
}

// Motor es lo que usa la API; en pruebas se reemplaza por uno falso.
type Motor interface {
	LeerEstadoCuenta(ctx context.Context, pdf []byte, pista string) (EstadoCuenta, Consumo, error)
	SugerirConciliacion(ctx context.Context, renglon json.RawMessage, candidatos json.RawMessage) (Sugerencia, Consumo, error)
	// Responder contesta una pregunta libre del asistente Kosmo (lo que sus temas no contestan) con el contexto que da BC.
	Responder(ctx context.Context, pregunta, contexto string) (string, Consumo, error)
}

// ErrNoLegible se devuelve cuando el modelo declina o no termina la lectura; la API lo traduce a 422.
type ErrNoLegible struct{ Motivo string }

func (e ErrNoLegible) Error() string { return fmt.Sprintf("no se pudo leer: %s", e.Motivo) }

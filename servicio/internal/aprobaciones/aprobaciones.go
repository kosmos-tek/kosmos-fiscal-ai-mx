// Package aprobaciones es el relevo de aprobaciones de KOSMOS Fiscal AI MX: permite aprobar o rechazar desde el
// correo, WhatsApp, Telegram, Slack, Google Chat, Teams o el portal KOSMOS sin depender de ninguna tecnología en
// particular y sin que Business Central tenga que estar expuesto a internet (funciona igual en línea y on-premises).
//
// Flujo:
//  1. Business Central crea la solicitud (una por aprobador) y recibe un enlace por aprobador.
//  2. El enlace lleva un token aleatorio de 256 bits. KOSMOS sólo guarda su hash SHA-256.
//  3. Abrir el enlace (GET) nunca decide nada: muestra la solicitud. Así los antivirus de correo que abren enlaces no
//     aprueban por error. La decisión es un POST desde la página, y el token sirve una sola vez.
//  4. Business Central jala las decisiones con su licencia y las aplica con sus propias reglas (segregación de
//     funciones, niveles en orden). Lo que decide el relevo es sólo la intención del aprobador.
//
// El relevo no guarda documentos: sólo la descripción, el importe y el estado de cada solicitud.
package aprobaciones

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"sort"
	"strings"
	"sync"
	"time"
)

// Estados de una solicitud.
const (
	Pendiente = "pendiente"
	Aprobada  = "aprobada"
	Rechazada = "rechazada"
	Anulada   = "anulada" // otro aprobador del mismo grupo ya decidió
)

// Canales soportados.
var Canales = []string{"correo", "whatsapp", "telegram", "slack", "googlechat", "teams", "portal"}

// Errores de negocio (se traducen a mensajes para la persona).
var (
	ErrNoExiste     = errors.New("el enlace no existe o ya no es válido")
	ErrVencida      = errors.New("la solicitud venció; pide que te la envíen de nuevo desde Business Central")
	ErrYaDecidida   = errors.New("esta solicitud ya se decidió")
	ErrComentario   = errors.New("para rechazar escribe el motivo; quien lo solicitó lo necesita para corregir")
	ErrSinAprobador = errors.New("la solicitud no trae aprobadores")
)

// Aprobador al que se envía la solicitud.
type Aprobador struct {
	Usuario string `json:"usuario"` // ID de usuario de Business Central
	Nombre  string `json:"nombre"`
	Canal   string `json:"canal"`
	Destino string `json:"destino"` // correo, teléfono E.164, chat_id o URL del webhook (según el canal)
}

// Nueva es lo que manda Business Central.
type Nueva struct {
	Referencia      string      `json:"referencia"` // agrupa a los aprobadores de un mismo nivel (p. ej. "AP-123-N1")
	Titulo          string      `json:"titulo"`
	Descripcion     string      `json:"descripcion"`
	Empresa         string      `json:"empresa"`
	ImporteCentavos int64       `json:"importeCentavos"`
	Moneda          string      `json:"moneda"`
	VenceHoras      int         `json:"venceHoras"`
	Aprobadores     []Aprobador `json:"aprobadores"`
}

// Solicitud guardada (una por aprobador).
type Solicitud struct {
	ID              string    `json:"id"`
	Tenant          string    `json:"tenant"`
	Referencia      string    `json:"referencia"`
	Titulo          string    `json:"titulo"`
	Descripcion     string    `json:"descripcion"`
	Empresa         string    `json:"empresa"`
	ImporteCentavos int64     `json:"importeCentavos"`
	Moneda          string    `json:"moneda"`
	Usuario         string    `json:"usuario"`
	Nombre          string    `json:"nombre"`
	Canal           string    `json:"canal"`
	HashToken       string    `json:"hashToken"`
	Creada          time.Time `json:"creada"`
	Vence           time.Time `json:"vence"`
	Estado          string    `json:"estado"`
	Comentario      string    `json:"comentario,omitempty"`
	DecididaEn      time.Time `json:"decididaEn,omitempty"`
	Entregada       bool      `json:"entregada"` // Business Central ya la recogió
}

// Enlace que se entrega por aprobador.
type Enlace struct {
	ID      string `json:"id"`
	Usuario string `json:"usuario"`
	Canal   string `json:"canal"`
	Destino string `json:"-"`
	Token   string `json:"-"`
	URL     string `json:"url"`
}

// Almacen guarda las solicitudes en un archivo JSON (sólo metadatos, sin documentos).
type Almacen struct {
	mu   sync.Mutex
	ruta string
	sol  map[string]*Solicitud // por ID
	hash map[string]string     // hash del token → ID
}

// Abrir carga el archivo (o empieza vacío). ruta vacía = sólo memoria (pruebas).
func Abrir(ruta string) (*Almacen, error) {
	a := &Almacen{ruta: ruta, sol: map[string]*Solicitud{}, hash: map[string]string{}}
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
	var lista []*Solicitud
	if err := json.Unmarshal(b, &lista); err != nil {
		return nil, fmt.Errorf("aprobaciones: %w", err)
	}
	for _, s := range lista {
		a.sol[s.ID] = s
		a.hash[s.HashToken] = s.ID
	}
	return a, nil
}

// HashToken devuelve lo único que se guarda de un token.
func HashToken(token string) string {
	h := sha256.Sum256([]byte(token))
	return hex.EncodeToString(h[:])
}

func aleatorio(n int) string {
	b := make([]byte, n)
	if _, err := rand.Read(b); err != nil {
		panic(err)
	}
	return base64.RawURLEncoding.EncodeToString(b)
}

// Validar revisa lo que manda Business Central.
func (n Nueva) Validar() error {
	if strings.TrimSpace(n.Referencia) == "" || strings.TrimSpace(n.Titulo) == "" {
		return errors.New("faltan la referencia o el título de la solicitud")
	}
	if len(n.Aprobadores) == 0 {
		return ErrSinAprobador
	}
	if len(n.Aprobadores) > 20 {
		return errors.New("una solicitud admite hasta 20 aprobadores")
	}
	for _, ap := range n.Aprobadores {
		if strings.TrimSpace(ap.Usuario) == "" {
			return errors.New("cada aprobador necesita su usuario de Business Central")
		}
		if !CanalValido(ap.Canal) {
			return fmt.Errorf("el canal %q no existe; usa uno de: %s", ap.Canal, strings.Join(Canales, ", "))
		}
		if err := ValidarDestino(ap.Canal, ap.Destino); err != nil {
			return err
		}
	}
	return nil
}

// CanalValido indica si el canal está soportado.
func CanalValido(c string) bool {
	for _, x := range Canales {
		if x == c {
			return true
		}
	}
	return false
}

// Crear registra una solicitud por aprobador y devuelve sus enlaces (con el token en claro, que no se guarda).
func (a *Almacen) Crear(tenant string, n Nueva, urlBase string, ahora time.Time) ([]Enlace, error) {
	if err := n.Validar(); err != nil {
		return nil, err
	}
	horas := n.VenceHoras
	if horas <= 0 || horas > 24*14 {
		horas = 72
	}
	if n.Moneda == "" {
		n.Moneda = "MXN"
	}
	a.mu.Lock()
	defer a.mu.Unlock()
	var enlaces []Enlace
	for _, ap := range n.Aprobadores {
		token := aleatorio(32)
		s := &Solicitud{
			ID: aleatorio(12), Tenant: tenant, Referencia: n.Referencia, Titulo: corta(n.Titulo, 120),
			Descripcion: corta(n.Descripcion, 1000), Empresa: corta(n.Empresa, 120), ImporteCentavos: n.ImporteCentavos,
			Moneda: n.Moneda, Usuario: ap.Usuario, Nombre: corta(ap.Nombre, 100), Canal: ap.Canal,
			HashToken: HashToken(token), Creada: ahora, Vence: ahora.Add(time.Duration(horas) * time.Hour), Estado: Pendiente,
		}
		a.sol[s.ID] = s
		a.hash[s.HashToken] = s.ID
		enlaces = append(enlaces, Enlace{ID: s.ID, Usuario: ap.Usuario, Canal: ap.Canal, Destino: ap.Destino, Token: token,
			URL: strings.TrimRight(urlBase, "/") + "/a/" + token})
	}
	return enlaces, a.guardar()
}

// PorToken devuelve una copia de la solicitud del token.
func (a *Almacen) PorToken(token string) (Solicitud, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	id, ok := a.hash[HashToken(token)]
	if !ok {
		return Solicitud{}, ErrNoExiste
	}
	return *a.sol[id], nil
}

// Decidir registra la decisión del aprobador. El token sirve una sola vez. Al decidir, se anulan las solicitudes
// pendientes del mismo grupo (otros aprobadores del mismo nivel).
func (a *Almacen) Decidir(token string, aprobar bool, comentario string, ahora time.Time) (Solicitud, error) {
	comentario = corta(strings.TrimSpace(comentario), 250)
	if !aprobar && comentario == "" {
		return Solicitud{}, ErrComentario
	}
	a.mu.Lock()
	defer a.mu.Unlock()
	id, ok := a.hash[HashToken(token)]
	if !ok {
		return Solicitud{}, ErrNoExiste
	}
	s := a.sol[id]
	if s.Estado != Pendiente {
		return *s, ErrYaDecidida
	}
	if ahora.After(s.Vence) {
		return *s, ErrVencida
	}
	s.Estado = Rechazada
	if aprobar {
		s.Estado = Aprobada
	}
	s.Comentario = comentario
	s.DecididaEn = ahora
	for _, o := range a.sol {
		if o.ID != s.ID && o.Tenant == s.Tenant && o.Referencia == s.Referencia && o.Estado == Pendiente {
			o.Estado = Anulada
			o.DecididaEn = ahora
			o.Entregada = true // no hay nada que aplicar en Business Central
		}
	}
	return *s, a.guardar()
}

// Decisiones devuelve lo decidido que Business Central aún no recoge, del más antiguo al más nuevo.
func (a *Almacen) Decisiones(tenant string) []Solicitud {
	a.mu.Lock()
	defer a.mu.Unlock()
	var r []Solicitud
	for _, s := range a.sol {
		if s.Tenant == tenant && !s.Entregada && (s.Estado == Aprobada || s.Estado == Rechazada) {
			r = append(r, *s)
		}
	}
	sort.Slice(r, func(i, j int) bool { return r[i].DecididaEn.Before(r[j].DecididaEn) })
	return r
}

// Confirmar marca como entregadas las decisiones que Business Central ya aplicó. Ignora IDs de otro tenant.
func (a *Almacen) Confirmar(tenant string, ids []string) (int, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	n := 0
	for _, id := range ids {
		if s, ok := a.sol[id]; ok && s.Tenant == tenant && !s.Entregada && s.Estado != Pendiente {
			s.Entregada = true
			n++
		}
	}
	return n, a.guardar()
}

// Cancelar anula las pendientes de una referencia (p. ej. si se decidió dentro de Business Central).
func (a *Almacen) Cancelar(tenant, referencia string, ahora time.Time) (int, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	n := 0
	for _, s := range a.sol {
		if s.Tenant == tenant && s.Referencia == referencia && s.Estado == Pendiente {
			s.Estado = Anulada
			s.DecididaEn = ahora
			s.Entregada = true
			n++
		}
	}
	return n, a.guardar()
}

// Purgar borra lo entregado o vencido hace más de `retencion` (la bitácora definitiva vive en Business Central).
func (a *Almacen) Purgar(ahora time.Time, retencion time.Duration) (int, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	n := 0
	for id, s := range a.sol {
		viejo := ahora.Sub(s.Creada) > retencion
		if viejo && (s.Entregada || ahora.After(s.Vence)) {
			delete(a.hash, s.HashToken)
			delete(a.sol, id)
			n++
		}
	}
	return n, a.guardar()
}

func (a *Almacen) guardar() error {
	if a.ruta == "" {
		return nil
	}
	lista := make([]*Solicitud, 0, len(a.sol))
	for _, s := range a.sol {
		lista = append(lista, s)
	}
	b, err := json.Marshal(lista)
	if err != nil {
		return err
	}
	tmp := a.ruta + ".tmp"
	if err := os.WriteFile(tmp, b, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, a.ruta)
}

func corta(s string, n int) string {
	r := []rune(s)
	if len(r) <= n {
		return s
	}
	return string(r[:n])
}

// Pesos da formato es-MX a un importe en centavos: $1,234.56.
func Pesos(centavos int64) string {
	neg := centavos < 0
	if neg {
		centavos = -centavos
	}
	ent := fmt.Sprintf("%d", centavos/100)
	var b strings.Builder
	for i, c := range ent {
		if i > 0 && (len(ent)-i)%3 == 0 {
			b.WriteByte(',')
		}
		b.WriteRune(c)
	}
	s := fmt.Sprintf("$%s.%02d", b.String(), centavos%100)
	if neg {
		return "-" + s
	}
	return s
}

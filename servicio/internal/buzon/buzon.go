// Package buzon es el relevo de correo de KOSMOS Fiscal AI MX: la empresa reenvía su facturas@ a una dirección de
// KOSMOS y Business Central recoge los adjuntos con su licencia. Funciona igual en línea y on-premises, desde BC 21, sin
// exponer Business Central a internet y sin darle a KOSMOS la contraseña del correo de la empresa.
//
// Privacidad:
//   - Sólo se guardan los adjuntos que sirven (XML, PDF, JPEG y PNG, también dentro de un ZIP); el cuerpo del correo
//     se descarta.
//   - Cada archivo se guarda cifrado con AES-256-GCM (llave del servidor, fuera del disco de datos). El remitente y el
//     asunto también van cifrados.
//   - Se borra en cuanto Business Central confirma que lo recibió y, si nunca lo recoge, a los 7 días.
package buzon

import (
	"archive/zip"
	"bytes"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"encoding/base32"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/mail"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"
)

const (
	MaxArchivo     = 10 << 20 // bytes por adjunto
	maxZip         = 25 << 20 // bytes descomprimidos por ZIP
	maxEntradasZip = 50
	Vigencia       = 7 * 24 * time.Hour
)

// ErrSinDireccion: la empresa todavía no pidió su dirección.
var ErrSinDireccion = errors.New("la empresa todavía no tiene dirección de buzón")

// Adjunto tal como llega del proveedor de correo.
type Adjunto struct {
	Nombre    string
	Contenido []byte
}

// Correo entrante ya separado por el webhook.
type Correo struct {
	Para      []string
	De        string
	Asunto    string
	IDMensaje string
	Adjuntos  []Adjunto
}

// Archivo guardado para una empresa.
type Archivo struct {
	ID        string    `json:"id"`
	Recibido  time.Time `json:"recibido"`
	De        string    `json:"de"`
	Asunto    string    `json:"asunto"`
	IDMensaje string    `json:"idMensaje"`
	Nombre    string    `json:"nombre"`
	TipoMedio string    `json:"tipoMedio"`
	Contenido []byte    `json:"contenido"`
}

// Direccion de una empresa: el token es la parte local de token@dominio.
type Direccion struct {
	Token   string    `json:"token"`
	Tenant  string    `json:"tenant"`
	Empresa string    `json:"empresa"`
	Creada  time.Time `json:"creada"`
}

// Almacen guarda direcciones (en claro: no tienen datos del cliente) y archivos (cifrados), uno por archivo en disco.
type Almacen struct {
	mu      sync.Mutex
	dir     string // vacío = sólo memoria (pruebas)
	dominio string
	aead    cipher.AEAD
	dirs    map[string]Direccion // por token
	mem     map[string][]byte    // token/id → cifrado (sólo memoria)
}

// Abrir prepara el almacén. llave son 32 bytes (AES-256).
func Abrir(dir string, llave []byte, dominio string) (*Almacen, error) {
	if len(llave) != 32 {
		return nil, fmt.Errorf("buzón: la llave debe ser de 32 bytes (AES-256)")
	}
	bloque, err := aes.NewCipher(llave)
	if err != nil {
		return nil, err
	}
	aead, err := cipher.NewGCM(bloque)
	if err != nil {
		return nil, err
	}
	a := &Almacen{dir: dir, dominio: strings.ToLower(dominio), aead: aead, dirs: map[string]Direccion{}, mem: map[string][]byte{}}
	if dir == "" {
		return a, nil
	}
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return nil, err
	}
	b, err := os.ReadFile(filepath.Join(dir, "direcciones.json"))
	if errors.Is(err, os.ErrNotExist) {
		return a, nil
	}
	if err != nil {
		return nil, err
	}
	var l []Direccion
	if err := json.Unmarshal(b, &l); err != nil {
		return nil, fmt.Errorf("buzón: direcciones dañadas: %w", err)
	}
	for _, d := range l {
		a.dirs[d.Token] = d
	}
	return a, nil
}

// Dominio de las direcciones.
func (a *Almacen) Dominio() string { return a.dominio }

// DireccionDe devuelve (y crea la primera vez) la dirección de la empresa.
func (a *Almacen) DireccionDe(tenant, empresa string, ahora time.Time) (string, error) {
	tenant, empresa = strings.ToLower(strings.TrimSpace(tenant)), strings.TrimSpace(empresa)
	if tenant == "" || empresa == "" {
		return "", fmt.Errorf("buzón: falta el tenant o la empresa")
	}
	a.mu.Lock()
	defer a.mu.Unlock()
	for _, d := range a.dirs {
		if d.Tenant == tenant && d.Empresa == empresa {
			return d.Token + "@" + a.dominio, nil
		}
	}
	d := Direccion{Token: nuevoToken(), Tenant: tenant, Empresa: empresa, Creada: ahora.UTC()}
	for a.dirs[d.Token].Token != "" {
		d.Token = nuevoToken()
	}
	a.dirs[d.Token] = d
	if err := a.guardarDirecciones(); err != nil {
		delete(a.dirs, d.Token)
		return "", err
	}
	return d.Token + "@" + a.dominio, nil
}

func nuevoToken() string {
	b := make([]byte, 10)
	_, _ = rand.Read(b)
	return "f" + strings.ToLower(base32.StdEncoding.WithPadding(base32.NoPadding).EncodeToString(b))
}

func (a *Almacen) guardarDirecciones() error {
	if a.dir == "" {
		return nil
	}
	l := make([]Direccion, 0, len(a.dirs))
	for _, d := range a.dirs {
		l = append(l, d)
	}
	sort.Slice(l, func(i, j int) bool { return l[i].Token < l[j].Token })
	b, err := json.MarshalIndent(l, "", " ")
	if err != nil {
		return err
	}
	tmp := filepath.Join(a.dir, "direcciones.json.tmp")
	if err := os.WriteFile(tmp, b, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, filepath.Join(a.dir, "direcciones.json"))
}

// tokenDe busca, entre los destinatarios, el de una empresa registrada.
func (a *Almacen) tokenDe(para []string) string {
	for _, p := range para {
		if dir, err := mail.ParseAddress(p); err == nil {
			p = dir.Address
		}
		local, dominio, ok := strings.Cut(strings.ToLower(strings.TrimSpace(p)), "@")
		if !ok || dominio != a.dominio {
			continue
		}
		local, _, _ = strings.Cut(local, "+") // facturas+algo@ también llega
		if _, ok := a.dirs[local]; ok {
			return local
		}
	}
	return ""
}

// TipoMedio devuelve el tipo de los archivos que se guardan, o "" si el archivo no sirve.
func TipoMedio(nombre string, contenido []byte) string {
	n := strings.ToLower(nombre)
	switch {
	case strings.HasSuffix(n, ".xml"):
		return "application/xml"
	case strings.HasSuffix(n, ".pdf") && bytes.HasPrefix(contenido, []byte("%PDF-")):
		return "application/pdf"
	case (strings.HasSuffix(n, ".jpg") || strings.HasSuffix(n, ".jpeg")) && bytes.HasPrefix(contenido, []byte{0xFF, 0xD8, 0xFF}):
		return "image/jpeg"
	case strings.HasSuffix(n, ".png") && bytes.HasPrefix(contenido, []byte("\x89PNG\r\n\x1a\n")):
		return "image/png"
	}
	return ""
}

// Utiles separa los adjuntos que sirven; abre los ZIP (sin carpetas ni archivos ocultos).
func Utiles(adjuntos []Adjunto) []Adjunto {
	var out []Adjunto
	for _, ad := range adjuntos {
		if len(ad.Contenido) == 0 || len(ad.Contenido) > MaxArchivo {
			continue
		}
		if strings.HasSuffix(strings.ToLower(ad.Nombre), ".zip") {
			out = append(out, deZip(ad.Contenido)...)
			continue
		}
		if TipoMedio(ad.Nombre, ad.Contenido) != "" {
			out = append(out, Adjunto{Nombre: filepath.Base(ad.Nombre), Contenido: ad.Contenido})
		}
	}
	return out
}

func deZip(b []byte) []Adjunto {
	zr, err := zip.NewReader(bytes.NewReader(b), int64(len(b)))
	if err != nil {
		return nil
	}
	var out []Adjunto
	var total int64
	for i, f := range zr.File {
		if i >= maxEntradasZip {
			break
		}
		nombre := filepath.Base(f.Name)
		if f.FileInfo().IsDir() || strings.HasPrefix(nombre, ".") || strings.HasPrefix(f.Name, "__MACOSX") {
			continue
		}
		rc, err := f.Open()
		if err != nil {
			continue
		}
		d, err := io.ReadAll(io.LimitReader(rc, MaxArchivo+1))
		rc.Close()
		total += int64(len(d))
		if err != nil || len(d) > MaxArchivo || total > maxZip {
			break
		}
		if TipoMedio(nombre, d) != "" {
			out = append(out, Adjunto{Nombre: nombre, Contenido: d})
		}
	}
	return out
}

// Recibir guarda los adjuntos útiles de un correo dirigido a una empresa. Devuelve cuántos guardó; 0 y nil si el
// destinatario no es de nadie (el webhook responde 200 para que el proveedor no reintente).
func (a *Almacen) Recibir(c Correo, ahora time.Time) (int, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	token := a.tokenDe(c.Para)
	if token == "" {
		return 0, nil
	}
	if c.IDMensaje == "" {
		c.IDMensaje = "kosmos-" + nuevoID()
	}
	n := 0
	for _, ad := range Utiles(c.Adjuntos) {
		ar := Archivo{ID: nuevoID(), Recibido: ahora.UTC(), De: recorta(c.De, 250), Asunto: recorta(c.Asunto, 250),
			IDMensaje: recorta(c.IDMensaje, 250), Nombre: recorta(ad.Nombre, 250), TipoMedio: TipoMedio(ad.Nombre, ad.Contenido), Contenido: ad.Contenido}
		if err := a.guardar(token, ar); err != nil {
			return n, err
		}
		n++
	}
	return n, nil
}

func nuevoID() string {
	b := make([]byte, 12)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

func recorta(s string, n int) string {
	r := []rune(strings.TrimSpace(s))
	if len(r) > n {
		r = r[:n]
	}
	return string(r)
}

func (a *Almacen) guardar(token string, ar Archivo) error {
	claro, err := json.Marshal(ar)
	if err != nil {
		return err
	}
	nonce := make([]byte, a.aead.NonceSize())
	if _, err := rand.Read(nonce); err != nil {
		return err
	}
	cifrado := a.aead.Seal(nonce, nonce, claro, []byte(token+"|"+ar.ID))
	if a.dir == "" {
		a.mem[token+"/"+ar.ID] = cifrado
		return nil
	}
	carpeta := filepath.Join(a.dir, token)
	if err := os.MkdirAll(carpeta, 0o700); err != nil {
		return err
	}
	tmp := filepath.Join(carpeta, ar.ID+".tmp")
	if err := os.WriteFile(tmp, cifrado, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, filepath.Join(carpeta, ar.ID+".bin"))
}

func (a *Almacen) abrir(token, id string, cifrado []byte) (Archivo, error) {
	ns := a.aead.NonceSize()
	if len(cifrado) < ns {
		return Archivo{}, fmt.Errorf("buzón: archivo dañado")
	}
	claro, err := a.aead.Open(nil, cifrado[:ns], cifrado[ns:], []byte(token+"|"+id))
	if err != nil {
		return Archivo{}, fmt.Errorf("buzón: no se pudo descifrar: %w", err)
	}
	var ar Archivo
	err = json.Unmarshal(claro, &ar)
	return ar, err
}

// ids de una empresa, con su contenido cifrado.
func (a *Almacen) cifrados(token string) (map[string][]byte, error) {
	out := map[string][]byte{}
	if a.dir == "" {
		for k, v := range a.mem {
			if t, id, _ := strings.Cut(k, "/"); t == token {
				out[id] = v
			}
		}
		return out, nil
	}
	ents, err := os.ReadDir(filepath.Join(a.dir, token))
	if errors.Is(err, os.ErrNotExist) {
		return out, nil
	}
	if err != nil {
		return nil, err
	}
	for _, e := range ents {
		id, ok := strings.CutSuffix(e.Name(), ".bin")
		if !ok {
			continue
		}
		b, err := os.ReadFile(filepath.Join(a.dir, token, e.Name()))
		if err != nil {
			return nil, err
		}
		out[id] = b
	}
	return out, nil
}

func (a *Almacen) tokenEmpresa(tenant, empresa string) (string, error) {
	tenant, empresa = strings.ToLower(strings.TrimSpace(tenant)), strings.TrimSpace(empresa)
	for _, d := range a.dirs {
		if d.Tenant == tenant && d.Empresa == empresa {
			return d.Token, nil
		}
	}
	return "", ErrSinDireccion
}

// Pendientes devuelve lo que la empresa no ha recogido, del más antiguo al más nuevo y, dentro de un correo, los XML
// primero (así el PDF que llega junto ya encuentra su XML). Corta en maxArchivos o maxBytes; quedan = true si faltan.
func (a *Almacen) Pendientes(tenant, empresa string, maxArchivos, maxBytes int) (archivos []Archivo, quedan bool, err error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	token, err := a.tokenEmpresa(tenant, empresa)
	if err != nil {
		return nil, false, err
	}
	cif, err := a.cifrados(token)
	if err != nil {
		return nil, false, err
	}
	todos := make([]Archivo, 0, len(cif))
	for id, c := range cif {
		ar, err := a.abrir(token, id, c)
		if err != nil {
			return nil, false, err
		}
		todos = append(todos, ar)
	}
	// Los archivos de un mismo correo comparten la hora de llegada: orden por llegada, correo, XML primero y nombre.
	sort.Slice(todos, func(i, j int) bool {
		x, y := todos[i], todos[j]
		if !x.Recibido.Equal(y.Recibido) {
			return x.Recibido.Before(y.Recibido)
		}
		if x.IDMensaje != y.IDMensaje {
			return x.IDMensaje < y.IDMensaje
		}
		if xx, yx := x.TipoMedio == "application/xml", y.TipoMedio == "application/xml"; xx != yx {
			return xx
		}
		return x.Nombre < y.Nombre
	})
	bytesUsados := 0
	for i, ar := range todos {
		if len(archivos) >= maxArchivos || (len(archivos) > 0 && bytesUsados+len(ar.Contenido) > maxBytes) {
			return archivos, len(todos) > i, nil
		}
		archivos = append(archivos, ar)
		bytesUsados += len(ar.Contenido)
	}
	return archivos, false, nil
}

// Confirmar borra lo que Business Central ya guardó. Ids desconocidos se ignoran (confirmar dos veces no falla).
func (a *Almacen) Confirmar(tenant, empresa string, ids []string) (int, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	token, err := a.tokenEmpresa(tenant, empresa)
	if err != nil {
		return 0, err
	}
	n := 0
	for _, id := range ids {
		if len(id) != 24 || strings.Trim(id, "0123456789abcdef") != "" {
			continue
		}
		if a.dir == "" {
			if _, ok := a.mem[token+"/"+id]; ok {
				delete(a.mem, token+"/"+id)
				n++
			}
			continue
		}
		if err := os.Remove(filepath.Join(a.dir, token, id+".bin")); err == nil {
			n++
		} else if !errors.Is(err, os.ErrNotExist) {
			return n, err
		}
	}
	return n, nil
}

// Purgar borra lo que nadie recogió en el plazo. Devuelve cuántos archivos borró.
func (a *Almacen) Purgar(ahora time.Time, plazo time.Duration) (int, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	n := 0
	for token := range a.dirs {
		cif, err := a.cifrados(token)
		if err != nil {
			return n, err
		}
		for id, c := range cif {
			ar, err := a.abrir(token, id, c)
			if err == nil && ahora.Sub(ar.Recibido) <= plazo {
				continue
			}
			if a.dir == "" {
				delete(a.mem, token+"/"+id)
			} else if err := os.Remove(filepath.Join(a.dir, token, id+".bin")); err != nil && !errors.Is(err, os.ErrNotExist) {
				return n, err
			}
			n++
		}
	}
	return n, nil
}

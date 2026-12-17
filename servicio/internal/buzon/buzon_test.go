package buzon

import (
	"archive/zip"
	"bytes"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

var llave = bytes.Repeat([]byte{7}, 32)
var hoy = time.Date(2026, 12, 17, 10, 0, 0, 0, time.UTC)

const tenant = "11111111-2222-3333-4444-555555555555"

func zipCon(t *testing.T, archivos map[string]string) []byte {
	t.Helper()
	var b bytes.Buffer
	zw := zip.NewWriter(&b)
	for n, c := range archivos {
		w, err := zw.Create(n)
		if err != nil {
			t.Fatal(err)
		}
		_, _ = w.Write([]byte(c))
	}
	_ = zw.Close()
	return b.Bytes()
}

func TestDireccionEsEstablePorEmpresaYSobreviveAlReinicio(t *testing.T) {
	dir := t.TempDir()
	a, err := Abrir(dir, llave, "buzon.kosmostek.mx")
	if err != nil {
		t.Fatal(err)
	}
	d1, err := a.DireccionDe(tenant, "CRONUS México", hoy)
	if err != nil {
		t.Fatal(err)
	}
	d2, _ := a.DireccionDe(strings.ToUpper(tenant), "CRONUS México", hoy)
	otra, _ := a.DireccionDe(tenant, "Otra empresa", hoy)
	if d1 != d2 || d1 == otra || !strings.HasSuffix(d1, "@buzon.kosmostek.mx") {
		t.Fatalf("direcciones: %s %s %s", d1, d2, otra)
	}
	b, _ := Abrir(dir, llave, "buzon.kosmostek.mx")
	if d3, _ := b.DireccionDe(tenant, "CRONUS México", hoy); d3 != d1 {
		t.Fatalf("tras reiniciar cambió: %s %s", d1, d3)
	}
	if _, err := Abrir(dir, []byte("corta"), "x"); err == nil {
		t.Fatal("la llave debe ser de 32 bytes")
	}
}

func TestRecibeSoloLoUtilCifradoYXmlPrimero(t *testing.T) {
	dir := t.TempDir()
	a, _ := Abrir(dir, llave, "buzon.kosmostek.mx")
	direccion, _ := a.DireccionDe(tenant, "CRONUS", hoy)
	local, _, _ := strings.Cut(direccion, "@")
	c := Correo{
		Para: []string{"otra@ejemplo.com", "Facturas <" + strings.ToUpper(local) + "+proveedores@buzon.kosmostek.mx>"},
		De:   "Proveedor SA <facturas@proveedor.mx>", Asunto: "Factura A-15 de RFC PAP050505XY1",
		Adjuntos: []Adjunto{
			{Nombre: "A-15.pdf", Contenido: []byte("%PDF-1.7 secreto-del-cliente")},
			{Nombre: "paquete.zip", Contenido: zipCon(t, map[string]string{"A-15.xml": "<cfdi:Comprobante/>", "leeme.txt": "x", "__MACOSX/._A-15.xml": "x"})},
			{Nombre: "logo.gif", Contenido: []byte("GIF89a")},
			{Nombre: "falso.pdf", Contenido: []byte("no es pdf")},
			{Nombre: "foto.jpg", Contenido: []byte{0xFF, 0xD8, 0xFF, 0xE0, 1}},
		},
	}
	n, err := a.Recibir(c, hoy)
	if err != nil || n != 3 {
		t.Fatalf("guardados %d, %v", n, err)
	}
	// En disco no hay nada legible.
	_ = filepath.Walk(dir, func(p string, info os.FileInfo, err error) error {
		if err == nil && !info.IsDir() {
			b, _ := os.ReadFile(p)
			for _, s := range []string{"secreto-del-cliente", "PAP050505XY1", "proveedor.mx", "cfdi:Comprobante"} {
				if bytes.Contains(b, []byte(s)) {
					t.Errorf("%s quedó en claro en %s", s, p)
				}
			}
		}
		return nil
	})
	if n, _ := a.Recibir(Correo{Para: []string{"nadie@buzon.kosmostek.mx"}, Adjuntos: c.Adjuntos}, hoy); n != 0 {
		t.Fatal("un destinatario desconocido no guarda nada")
	}

	pend, quedan, err := a.Pendientes(tenant, "CRONUS", 10, 1<<20)
	if err != nil || quedan || len(pend) != 3 {
		t.Fatalf("%d %v %v", len(pend), quedan, err)
	}
	if pend[0].Nombre != "A-15.xml" || pend[0].IDMensaje == "" || pend[0].IDMensaje != pend[1].IDMensaje {
		t.Fatalf("el XML va primero y todos comparten el id del correo: %+v", pend[0])
	}
	if pend[0].De != "Proveedor SA <facturas@proveedor.mx>" {
		t.Fatalf("remitente: %q", pend[0].De)
	}
	uno, quedan, _ := a.Pendientes(tenant, "CRONUS", 1, 1<<20)
	if len(uno) != 1 || !quedan {
		t.Fatal("se corta en el máximo de archivos y avisa que quedan")
	}
	if _, _, err := a.Pendientes(tenant, "Sin dirección", 10, 1<<20); err != ErrSinDireccion {
		t.Fatalf("empresa sin dirección: %v", err)
	}
	borrados, err := a.Confirmar(tenant, "CRONUS", []string{pend[0].ID, pend[1].ID, "../../etc/passwd", pend[0].ID})
	if err != nil || borrados != 2 {
		t.Fatalf("confirmar: %d %v", borrados, err)
	}
	quedaron, _, _ := a.Pendientes(tenant, "CRONUS", 10, 1<<20)
	if len(quedaron) != 1 || quedaron[0].ID != pend[2].ID {
		t.Fatalf("quedaron %d", len(quedaron))
	}
	if n, _ := a.Purgar(hoy.Add(Vigencia-time.Hour), Vigencia); n != 0 {
		t.Fatal("dentro del plazo no se purga")
	}
	if n, _ := a.Purgar(hoy.Add(Vigencia+time.Hour), Vigencia); n != 1 {
		t.Fatal("pasado el plazo se purga")
	}
}

func TestOtraLlaveNoLee(t *testing.T) {
	dir := t.TempDir()
	a, _ := Abrir(dir, llave, "buzon.kosmostek.mx")
	direccion, _ := a.DireccionDe(tenant, "CRONUS", hoy)
	_, _ = a.Recibir(Correo{Para: []string{direccion}, Adjuntos: []Adjunto{{Nombre: "a.xml", Contenido: []byte("<x/>")}}}, hoy)
	b, _ := Abrir(dir, bytes.Repeat([]byte{8}, 32), "buzon.kosmostek.mx")
	if _, _, err := b.Pendientes(tenant, "CRONUS", 10, 1<<20); err == nil {
		t.Fatal("con otra llave no se puede leer")
	}
}

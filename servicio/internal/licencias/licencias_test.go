package licencias

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestValidar(t *testing.T) {
	hoy := time.Date(2026, 12, 16, 10, 0, 0, 0, time.UTC)
	r := Nuevo(
		Licencia{Cliente: "Uno", Tenant: "TENANT-A", HashLlave: strings.ToUpper(Hash("llave-a")), Vence: "2026-12-31"},
		Licencia{Cliente: "Dos", Tenant: "tenant-b", HashLlave: Hash("llave-b"), Vence: "2026-11-30"},
		Licencia{Cliente: "Tres", Tenant: "tenant-c", HashLlave: Hash("llave-c"), Suspendida: true},
	)
	if l, err := r.Validar("llave-a", "tenant-a", hoy); err != nil || l.Cliente != "Uno" {
		t.Fatalf("la llave vigente del tenant correcto debe pasar (sin importar mayúsculas): %v", err)
	}
	if _, err := r.Validar("llave-a", "otro", hoy); err == nil || !strings.Contains(err.Error(), "tenant") {
		t.Fatalf("la llave sólo sirve desde su tenant: %v", err)
	}
	if _, err := r.Validar("llave-b", "tenant-b", hoy); err == nil || !strings.Contains(err.Error(), "venció el 2026-11-30") {
		t.Fatalf("una licencia vencida se rechaza con la fecha: %v", err)
	}
	if _, err := r.Validar("llave-c", "tenant-c", hoy); err != ErrSuspendida {
		t.Fatalf("una licencia suspendida devuelve ErrSuspendida: %v", err)
	}
	if _, err := r.Validar("no-existe", "tenant-a", hoy); err == nil {
		t.Fatal("una llave desconocida se rechaza")
	}
}

func TestPermite(t *testing.T) {
	if !(Licencia{}).Permite("cfdi") {
		t.Fatal("sin lista de módulos, se permiten todos los del plan")
	}
	l := Licencia{Modulos: []string{"bancos", "Aprobaciones"}}
	if !l.Permite("aprobaciones") || l.Permite("cfdi") {
		t.Fatal("con lista, sólo los módulos listados")
	}
}

func TestRecargarConservaLoAnteriorSiElArchivoEstaDanado(t *testing.T) {
	ruta := filepath.Join(t.TempDir(), "licencias.json")
	if err := os.WriteFile(ruta, []byte(`[{"cliente":"Uno","tenant":"t","hashLlave":"`+Hash("k")+`"}]`), 0o600); err != nil {
		t.Fatal(err)
	}
	r, err := Cargar(ruta)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(ruta, []byte(`{dañado`), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := r.Recargar(); err == nil {
		t.Fatal("un archivo dañado debe reportar error")
	}
	if _, err := r.Validar("k", "t", time.Now()); err != nil {
		t.Fatalf("se conserva el registro anterior: %v", err)
	}
}

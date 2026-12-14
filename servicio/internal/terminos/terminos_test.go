package terminos

import (
	"path/filepath"
	"strings"
	"testing"
	"time"
)

var huella = strings.Repeat("a", 64)

func TestRegistrarYVigente(t *testing.T) {
	ruta := filepath.Join(t.TempDir(), "terminos.json")
	a, err := Abrir(ruta)
	if err != nil {
		t.Fatal(err)
	}
	if a.Vigente("t1", "2026-12") {
		t.Fatal("sin aceptaciones no hay términos vigentes")
	}
	if !a.Vigente("t1", "") {
		t.Fatal("sin versión mínima no se exige nada")
	}
	for _, mala := range []Aceptacion{
		{Tenant: "t1", Version: "dic-2026", Usuario: "ANA", Huella: huella},
		{Tenant: "t1", Version: "2026-12", Huella: huella},
		{Tenant: "t1", Version: "2026-12", Usuario: "ANA", Huella: "corta"},
		{Version: "2026-12", Usuario: "ANA", Huella: huella},
	} {
		if a.Registrar(mala) != ErrIncompleta {
			t.Fatalf("debió rechazar %+v", mala)
		}
	}
	if err := a.Registrar(Aceptacion{Tenant: "t1", Version: "2026-12", Usuario: "ANA", Huella: strings.ToUpper(huella), Fecha: time.Now()}); err != nil {
		t.Fatal(err)
	}
	if !a.Vigente("t1", "2026-12") || a.Vigente("t1", "2027-03") || a.Vigente("t2", "2026-12") {
		t.Fatal("vigencia por tenant y versión")
	}
	b, _ := Abrir(ruta)
	if got := b.Del("t1"); len(got) != 1 || got[0].Huella != huella {
		t.Fatalf("debe persistir: %+v", got)
	}
}

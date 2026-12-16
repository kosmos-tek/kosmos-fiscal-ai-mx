package medidor

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestRegistrarAcumulaPorClienteYMes(t *testing.T) {
	ruta := filepath.Join(t.TempDir(), "uso.jsonl")
	m := Nuevo(ruta)
	dic := time.Date(2026, 12, 3, 9, 0, 0, 0, time.UTC)
	m.Registrar("t1", dic, "lectura", 4, "modelo-x", 1000, 200)
	m.Registrar("t1", dic.AddDate(0, 0, 10), "sugerencia", 0, "modelo-x", 300, 50)
	m.Registrar("t1", dic.AddDate(0, 1, 0), "lectura", 2, "modelo-x", 10, 1)
	m.Registrar("t2", dic, "lectura", 9, "modelo-x", 1, 1)

	u := m.Del("t1", dic)
	if u.Paginas != 4 || u.Lecturas != 1 || u.Sugerencias != 1 || u.TokensEntrada != 1300 || u.TokensSalida != 250 {
		t.Fatalf("uso de diciembre de t1 inesperado: %+v", u)
	}
	if m.Del("t1", dic.AddDate(0, 1, 0)).Paginas != 2 {
		t.Fatal("cada mes se cuenta aparte")
	}
	if m.Del("nadie", dic) != (Uso{}) {
		t.Fatal("un cliente sin uso da cero")
	}

	b, err := os.ReadFile(ruta)
	if err != nil {
		t.Fatal(err)
	}
	if n := strings.Count(string(b), "\n"); n != 4 {
		t.Fatalf("una línea JSONL por evento, hay %d", n)
	}
	if fi, _ := os.Stat(ruta); fi.Mode().Perm() != 0o600 {
		t.Fatalf("el archivo de uso sólo lo lee el servicio: %v", fi.Mode().Perm())
	}
}

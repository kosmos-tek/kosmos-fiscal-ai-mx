// Demo local de la página de aprobación (para capturas y pruebas visuales). No envía nada a ningún canal.
// Uso: go run ./cmd/kosmos-demo-aprobacion  → imprime dos enlaces (uno pendiente y uno ya aprobado).
package main

import (
	"fmt"
	"log"
	"net/http"
	"time"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/aprobaciones"
)

func main() {
	const base = "http://127.0.0.1:8091"
	ahora := time.Date(2026, 11, 17, 14, 5, 0, 0, time.UTC)
	alm, _ := aprobaciones.Abrir("")
	nueva := func(ref, titulo, desc string, centavos int64) string {
		e, err := alm.Crear("demo", aprobaciones.Nueva{Referencia: ref, Titulo: titulo, Descripcion: desc, Empresa: "Relojes Finos de México",
			ImporteCentavos: centavos, Moneda: "MXN", Aprobadores: []aprobaciones.Aprobador{{Usuario: "ANA", Nombre: "Ana López", Canal: "correo", Destino: "ana@ejemplo.mx"}}}, base, ahora)
		if err != nil {
			log.Fatal(err)
		}
		return e[0].URL
	}
	pendiente := nueva("KFA-APR-101", "Pago a proveedor Aceros del Norte", "Factura A-5521 · vence el 20 nov 2026 · lote de pagos semanal", 18743250)
	aprobada := nueva("KFA-APR-102", "Conciliar depósito sin identificar", "Depósito BBVA del 15 nov 2026 con referencia 88123", 5432184)
	if _, err := alm.Decidir(aprobada[len(base)+3:], true, "", ahora.Add(time.Hour)); err != nil {
		log.Fatal(err)
	}
	fmt.Println(pendiente)
	fmt.Println(aprobada)
	p := &aprobaciones.Pagina{Almacen: alm, Ahora: func() time.Time { return ahora.Add(2 * time.Hour) }}
	mux := http.NewServeMux()
	mux.Handle("/a/{token}", p)
	log.Fatal(http.ListenAndServe("127.0.0.1:8091", mux))
}

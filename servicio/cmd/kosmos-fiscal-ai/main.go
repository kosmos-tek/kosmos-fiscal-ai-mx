// Servicio de IA de KOSMOS Fiscal AI MX (edición Lite).
//
// Variables de entorno:
//
//	ANTHROPIC_API_KEY          llave de la cuenta de KOSMOS TEK en Anthropic (nunca se entrega al cliente)
//	KOSMOS_LICENCIAS           archivo JSON con las licencias (ver docs/OPERACION-SERVICIO.md)
//	KOSMOS_USO                 archivo JSONL donde se agrega el consumo (sólo metadatos) para facturar
//	KOSMOS_ADDR                dirección de escucha (por defecto 127.0.0.1:8090, detrás de Caddy o Front Door)
//	KOSMOS_MODELO_LECTURA, KOSMOS_MODELO_SUGERENCIA, KOSMOS_MODELO_TRIAJE, KOSMOS_MODELO_EXCEPCION  (opcionales)
package main

import (
	"log/slog"
	"net/http"
	"os"
	"time"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/api"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/ia"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/medidor"
)

func main() {
	log := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	if os.Getenv("ANTHROPIC_API_KEY") == "" {
		log.Error("falta ANTHROPIC_API_KEY")
		os.Exit(1)
	}
	lic, err := licencias.Cargar(env("KOSMOS_LICENCIAS", "/etc/kosmos-fiscal/licencias.json"))
	if err != nil {
		log.Error("no se pudieron cargar las licencias", "err", err)
		os.Exit(1)
	}
	srv := api.Nuevo(ia.NuevoClaude(), lic, medidor.Nuevo(os.Getenv("KOSMOS_USO")), log)
	addr := env("KOSMOS_ADDR", "127.0.0.1:8090")
	log.Info("KOSMOS Fiscal AI escuchando", "addr", addr)
	hs := &http.Server{Addr: addr, Handler: srv, ReadHeaderTimeout: 10 * time.Second, ReadTimeout: 60 * time.Second, WriteTimeout: 11 * time.Minute, IdleTimeout: 120 * time.Second}
	if err := hs.ListenAndServe(); err != nil {
		log.Error("servidor detenido", "err", err)
		os.Exit(1)
	}
}

func env(k, d string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return d
}

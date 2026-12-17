// Servicio de IA de KOSMOS Fiscal AI MX (edición Lite).
//
// Variables de entorno:
//
//	ANTHROPIC_API_KEY          llave de la cuenta de KOSMOS TEK en Anthropic (nunca se entrega al cliente)
//	KOSMOS_LICENCIAS           archivo JSON con las licencias (ver docs/OPERACION-SERVICIO.md)
//	KOSMOS_USO                 archivo JSONL donde se agrega el consumo (sólo metadatos) para facturar
//	KOSMOS_ADDR                dirección de escucha (por defecto 127.0.0.1:8090, detrás de Caddy o Front Door)
//	KOSMOS_URL_PUBLICA         base pública de los enlaces de aprobación (https://fiscal-ai.kosmostek.com); vacío = sin relevo
//	KOSMOS_APROBACIONES        archivo JSON del relevo de aprobaciones (sólo metadatos)
//	KOSMOS_TELEGRAM_TOKEN      token del bot de Telegram (opcional)
//	KOSMOS_WHATSAPP_TOKEN, KOSMOS_WHATSAPP_TELEFONO_ID, KOSMOS_WHATSAPP_PLANTILLA  WhatsApp Business (opcional)
//	KOSMOS_TERMINOS            archivo JSON con la evidencia de aceptación de términos (sólo inserción)
//	KOSMOS_TERMINOS_MINIMA     versión mínima de términos aceptada (AAAA-MM); sin aceptación los módulos responden 403
//	KOSMOS_MODELO_LECTURA, KOSMOS_MODELO_SUGERENCIA, KOSMOS_MODELO_TRIAJE, KOSMOS_MODELO_EXCEPCION  (opcionales)
package main

import (
	"encoding/base64"
	"log/slog"
	"net/http"
	"os"
	"time"

	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/api"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/aprobaciones"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/buzon"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/ia"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/licencias"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/medidor"
	"github.com/kosmos-tek/kosmos-fiscal-ai-mx/servicio/internal/terminos"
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
	ter, err := terminos.Abrir(env("KOSMOS_TERMINOS", "/var/lib/kosmos-fiscal/terminos.json"))
	if err != nil {
		log.Error("no se pudo abrir el registro de términos", "err", err)
		os.Exit(1)
	}
	srv.Terminos, srv.TerminosMinima = ter, env("KOSMOS_TERMINOS_MINIMA", "2026-12")
	// Suspender o reactivar a un cliente toma efecto en un minuto, sin reiniciar.
	go func() {
		for range time.Tick(time.Minute) {
			if err := lic.Recargar(); err != nil {
				log.Error("no se pudieron recargar las licencias; sigo con las anteriores", "err", err)
			}
		}
	}()
	if base := os.Getenv("KOSMOS_URL_PUBLICA"); base != "" {
		alm, err := aprobaciones.Abrir(env("KOSMOS_APROBACIONES", "/var/lib/kosmos-fiscal/aprobaciones.json"))
		if err != nil {
			log.Error("no se pudo abrir el relevo de aprobaciones", "err", err)
			os.Exit(1)
		}
		srv.Aprobaciones, srv.URLPublica = alm, base
		srv.Canales = &aprobaciones.Despachador{
			TelegramToken:      os.Getenv("KOSMOS_TELEGRAM_TOKEN"),
			WhatsAppToken:      os.Getenv("KOSMOS_WHATSAPP_TOKEN"),
			WhatsAppTelefonoID: os.Getenv("KOSMOS_WHATSAPP_TELEFONO_ID"),
			WhatsAppPlantilla:  os.Getenv("KOSMOS_WHATSAPP_PLANTILLA"),
		}
		go func() {
			for range time.Tick(6 * time.Hour) {
				if _, err := alm.Purgar(time.Now(), 30*24*time.Hour); err != nil {
					log.Error("purga de aprobaciones", "err", err)
				}
			}
		}()
	}
	// Buzón por correo: sin llave no se activa (las rutas responden 503).
	if llave := os.Getenv("KOSMOS_BUZON_LLAVE"); llave != "" {
		b, err := base64.StdEncoding.DecodeString(llave)
		if err != nil {
			log.Error("KOSMOS_BUZON_LLAVE debe ser Base64 de 32 bytes", "err", err)
			os.Exit(1)
		}
		alm, err := buzon.Abrir(env("KOSMOS_BUZON_DIR", "/var/lib/kosmos-fiscal/buzon"), b, env("KOSMOS_BUZON_DOMINIO", "buzon.kosmostek.mx"))
		if err != nil {
			log.Error("no se pudo abrir el buzón", "err", err)
			os.Exit(1)
		}
		srv.Buzon, srv.SecretoBuzon = alm, os.Getenv("KOSMOS_BUZON_SECRETO")
		go func() {
			for range time.Tick(time.Hour) {
				if n, err := alm.Purgar(time.Now(), buzon.Vigencia); err != nil {
					log.Error("purga del buzón", "err", err)
				} else if n > 0 {
					log.Info("purga del buzón", "archivos", n)
				}
			}
		}()
	}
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

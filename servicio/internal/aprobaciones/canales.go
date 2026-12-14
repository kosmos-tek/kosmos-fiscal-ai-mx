package aprobaciones

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"time"
)

var (
	reTelefono = regexp.MustCompile(`^\+[1-9][0-9]{9,14}$`)
	reChatID   = regexp.MustCompile(`^-?[0-9]{3,20}$`)
	reCorreo   = regexp.MustCompile(`^[^@\s]+@[^@\s]+\.[^@\s]+$`)
)

// ValidarDestino evita enviar a cualquier lado: cada canal sólo acepta su forma de destino y, en los webhooks,
// sólo los dominios oficiales de cada plataforma (así nadie puede usar el relevo para llamar servidores internos).
func ValidarDestino(canal, destino string) error {
	destino = strings.TrimSpace(destino)
	switch canal {
	case "portal":
		return nil
	case "correo":
		if !reCorreo.MatchString(destino) {
			return fmt.Errorf("el correo del aprobador %q no es válido", destino)
		}
	case "whatsapp":
		if !reTelefono.MatchString(destino) {
			return errors.New("el WhatsApp del aprobador debe ir con lada internacional, por ejemplo +5215512345678")
		}
	case "telegram":
		if !reChatID.MatchString(destino) {
			return errors.New("para Telegram captura el chat_id numérico del aprobador (el bot de KOSMOS te lo dice con /start)")
		}
	case "slack", "googlechat", "teams":
		u, err := url.Parse(destino)
		if err != nil || u.Scheme != "https" || u.User != nil {
			return fmt.Errorf("la dirección del webhook de %s debe ser https://", canal)
		}
		if !hostPermitido(canal, strings.ToLower(u.Hostname())) {
			return fmt.Errorf("el webhook de %s debe ser de su dominio oficial (%s)", canal, strings.Join(hostsWebhook[canal], ", "))
		}
	default:
		return fmt.Errorf("canal desconocido %q", canal)
	}
	return nil
}

var hostsWebhook = map[string][]string{
	"slack":      {"hooks.slack.com"},
	"googlechat": {"chat.googleapis.com"},
	// Flujos de trabajo de Teams (Power Automate) y los webhooks heredados de Office 365.
	"teams": {".logic.azure.com", ".powerplatform.com", ".webhook.office.com"},
}

func hostPermitido(canal, host string) bool {
	for _, h := range hostsWebhook[canal] {
		if strings.HasPrefix(h, ".") {
			if strings.HasSuffix(host, h) {
				return true
			}
		} else if host == h {
			return true
		}
	}
	return false
}

// Mensaje que se envía al aprobador.
type Mensaje struct {
	Titulo  string
	Texto   string
	Empresa string
	Importe string
	URL     string
	Token   string
}

// Despachador envía la solicitud por el canal del aprobador. El correo lo envía Business Central con la cuenta de
// la empresa, y el portal muestra la solicitud al entrar; aquí sólo se envían los canales de mensajería.
type Despachador struct {
	HTTP *http.Client

	TelegramToken string // token del bot de Telegram de KOSMOS
	TelegramAPI   string // https://api.telegram.org (se cambia en pruebas)

	WhatsAppToken      string // token de la API de WhatsApp Business (Meta Cloud API)
	WhatsAppTelefonoID string // ID del número emisor
	WhatsAppPlantilla  string // plantilla aprobada por Meta: {{1}} título, {{2}} importe, {{3}} empresa; botón URL …/a/{{1}}
	WhatsAppIdioma     string // es_MX
	WhatsAppAPI        string // https://graph.facebook.com/v21.0 (se cambia en pruebas)
}

// ErrCanalSinConfigurar indica que KOSMOS no ha activado ese canal en el servicio.
var ErrCanalSinConfigurar = errors.New("ese canal no está activado en el servicio de KOSMOS; usa correo o pide a KOSMOS TEK activarlo")

// Enviar manda el mensaje. Devuelve nil para correo y portal (no hay nada que enviar desde aquí).
func (d *Despachador) Enviar(ctx context.Context, canal, destino string, m Mensaje) error {
	if err := ValidarDestino(canal, destino); err != nil {
		return err
	}
	texto := fmt.Sprintf("%s\n%s · %s\n%s", m.Titulo, m.Empresa, m.Importe, m.Texto)
	switch canal {
	case "correo", "portal":
		return nil
	case "telegram":
		if d.TelegramToken == "" {
			return ErrCanalSinConfigurar
		}
		return d.post(ctx, strings.TrimRight(d.base(d.TelegramAPI, "https://api.telegram.org"), "/")+"/bot"+d.TelegramToken+"/sendMessage", "", map[string]any{
			"chat_id": destino, "text": texto, "disable_web_page_preview": true,
			"reply_markup": map[string]any{"inline_keyboard": [][]map[string]string{{{"text": "Revisar y decidir", "url": m.URL}}}},
		})
	case "whatsapp":
		if d.WhatsAppToken == "" || d.WhatsAppTelefonoID == "" || d.WhatsAppPlantilla == "" {
			return ErrCanalSinConfigurar
		}
		idioma := d.WhatsAppIdioma
		if idioma == "" {
			idioma = "es_MX"
		}
		// Fuera de la ventana de 24 horas WhatsApp sólo permite plantillas aprobadas; por eso siempre usamos una.
		return d.post(ctx, strings.TrimRight(d.base(d.WhatsAppAPI, "https://graph.facebook.com/v21.0"), "/")+"/"+d.WhatsAppTelefonoID+"/messages", d.WhatsAppToken, map[string]any{
			"messaging_product": "whatsapp", "to": strings.TrimPrefix(destino, "+"), "type": "template",
			"template": map[string]any{
				"name": d.WhatsAppPlantilla, "language": map[string]string{"code": idioma},
				"components": []map[string]any{
					{"type": "body", "parameters": []map[string]string{
						{"type": "text", "text": corta(m.Titulo, 60)}, {"type": "text", "text": m.Importe}, {"type": "text", "text": corta(m.Empresa, 60)},
					}},
					{"type": "button", "sub_type": "url", "index": "0", "parameters": []map[string]string{{"type": "text", "text": m.Token}}},
				},
			},
		})
	case "slack":
		return d.post(ctx, destino, "", map[string]any{"text": fmt.Sprintf("%s\n<%s|Revisar y decidir>", texto, m.URL)})
	case "googlechat":
		return d.post(ctx, destino, "", map[string]any{"text": fmt.Sprintf("%s\n%s", texto, m.URL)})
	case "teams":
		return d.post(ctx, destino, "", map[string]any{
			"type": "message",
			"attachments": []map[string]any{{
				"contentType": "application/vnd.microsoft.card.adaptive",
				"content": map[string]any{
					"$schema": "http://adaptivecards.io/schemas/adaptive-card.json", "type": "AdaptiveCard", "version": "1.4",
					"body": []map[string]any{
						{"type": "TextBlock", "text": m.Titulo, "weight": "Bolder", "size": "Medium", "wrap": true},
						{"type": "TextBlock", "text": m.Empresa + " · " + m.Importe, "wrap": true},
						{"type": "TextBlock", "text": m.Texto, "wrap": true},
					},
					"actions": []map[string]any{{"type": "Action.OpenUrl", "title": "Revisar y decidir", "url": m.URL}},
				},
			}},
		})
	}
	return fmt.Errorf("canal desconocido %q", canal)
}

func (d *Despachador) base(v, def string) string {
	if v != "" {
		return v
	}
	return def
}

func (d *Despachador) post(ctx context.Context, destino, bearer string, cuerpo any) error {
	b, err := json.Marshal(cuerpo)
	if err != nil {
		return err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, destino, bytes.NewReader(b))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	if bearer != "" {
		req.Header.Set("Authorization", "Bearer "+bearer)
	}
	cli := d.HTTP
	if cli == nil {
		cli = &http.Client{Timeout: 15 * time.Second}
	}
	res, err := cli.Do(req)
	if err != nil {
		// Sin la URL: en Telegram lleva el token del bot y en los webhooks su firma.
		var ue *url.Error
		if errors.As(err, &ue) {
			err = ue.Err
		}
		return fmt.Errorf("no se pudo enviar el mensaje: %v", err)
	}
	defer res.Body.Close()
	_, _ = io.Copy(io.Discard, io.LimitReader(res.Body, 64<<10))
	if res.StatusCode >= 300 {
		return fmt.Errorf("el canal respondió %d", res.StatusCode)
	}
	return nil
}

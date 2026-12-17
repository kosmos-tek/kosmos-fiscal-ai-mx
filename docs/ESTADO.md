# KOSMOS Fiscal AI MX · Estado en breve

> Interno. 17 dic 2026. Parte de KOSMOS TEK Software Grupo.
> **Producto aparte de KOSMOS Gastos.** Aquí no se programa nada de gastos, tickets ni reembolsos: KOSMOS Gastos,
> KOSMOS Nómina y KOSMOS Impuestos sólo envían por API los pagos que van a salir del banco (movimientos esperados).

## Hecho y probado

Las pruebas corren dentro de Business Central, en un contenedor de GitHub Actions: **43 de 43 en BC 21.5 y en la
última versión**. El servicio Go tiene sus propias pruebas en verde.

| Pieza | Qué hace |
|---|---|
| Núcleo del asistente | Bandeja KOSMOS AI (Confirmar, Corregir, Rechazar, confirmar en bloque), autonomía ganada por proceso, muestreo con reversión, candado contable sin IA, bitácora SHA-256 |
| Estados de cuenta | Lee el PDF de cualquier banco, valida saldos, concilia y manda las dudas a la bandeja; las comisiones pasan por el candado |
| Aprobaciones | Business Central, correo, WhatsApp, Telegram, Slack, Google Chat, Teams y portal; enlace de un solo uso |
| IA | Suscripción: Claude administrado por KOSMOS. Licencia empresarial: Claude, OpenAI, Azure OpenAI, Gemini, Grok, Mistral, DeepSeek (no recomendado), IA local u otra compatible |
| Kosmo (asistente en BC) | Temas, respuestas con datos reales, preguntas a la IA con cifras agregadas y 17 temas «Próximamente» |
| Términos y licencias | Aceptación obligatoria por versión; corte por falta de pago, total o por módulo |
| API de movimientos esperados | Recibe pagos de KOSMOS Gastos, Nómina e Impuestos para reconocerlos en el estado de cuenta |

## Falta programar (en orden)

1. **Depósitos sin capturar y diferencias** del estado de cuenta, como asientos con candado y autonomía.
2. **Auditoría de CFDI con descarga masiva del SAT** (e.Firma): cruce contra Business Central, 69-B y complementos
   faltantes. **La descarga masiva todavía no existe.**
3. **Cobranza y complementos de pago** (clientes y proveedores).
4. **Cuentas por pagar sin captura y buzón único** (facturas@).
5. **Conector con KOSMOS Impuestos** y **reglas en español**.
6. Después: flujo de efectivo, antifraude, cierre mensual, pedidos por correo o WhatsApp, Asistente de Dirección
   Financiera (MCP), compras, alta de proveedores y Administración.

## Diagramas

En `docs/diagramas/` (PNG y SVG), y también en el Word, en el anexo C. Las fuentes están en `tools/diagramas/fuentes/`.

| Archivo | Tipo |
|---|---|
| `s1-sistema` | Sistema: qué vive en BC, en el servicio Go y con qué se conecta |
| `s2-modulos` | Módulos y estado (hecho, siguiente, después) |
| `i1-conciliacion` | Interacción: conciliación con la Bandeja KOSMOS AI |
| `i2-aprobacion` | Interacción: aprobación fuera de Business Central |
| `i3-asistente` | Interacción: Kosmo y la IA |

## Pendientes tuyos

- Aprobar los precios.
- Revisión de los términos por un abogado.
- Sandbox de Business Central con Microsoft Entra.
- Publicar el servicio Go (Ubuntu en Azure) y activar WhatsApp y Telegram.

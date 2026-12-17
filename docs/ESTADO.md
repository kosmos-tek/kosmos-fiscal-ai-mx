# KOSMOS Fiscal AI MX · Estado en breve

> Interno. 17 dic 2026. Parte de KOSMOS TEK Software Grupo.
> Relación con KOSMOS Gastos-Reembolso: el módulo 6 («Gastos y reembolsos») está planeado para reutilizar su lectura
> de tickets y su autofactura. Además, Gastos, Nómina e Impuestos pueden avisar por API qué pagos van a salir del banco.
> **Decisión pendiente tuya:** reutilizar Gastos dentro de Fiscal AI MX, venderlo aparte conectado por API, o ambas.

## Hecho y probado

Las pruebas corren dentro de Business Central, en un contenedor de GitHub Actions: **50 de 50 en BC 21.5 y en la
última versión**. El servicio Go tiene sus propias pruebas en verde.

| Pieza | Qué hace |
|---|---|
| Núcleo del asistente | Bandeja KOSMOS AI (Confirmar, Corregir, Rechazar, confirmar en bloque), autonomía ganada por proceso, muestreo con reversión, candado contable sin IA, bitácora SHA-256 |
| Estados de cuenta | Lee el PDF de cualquier banco, valida saldos, concilia y manda las dudas a la bandeja; las comisiones pasan por el candado |
| Depósitos y cargos sin capturar, y diferencias | Lo que el banco tiene y Business Central no: identifica al cliente o proveedor por su factura abierta y propone el cobro o el pago; si BC lo tiene con una diferencia pequeña, propone el ajuste y concilia los dos movimientos juntos. Sólo llega al diario (nunca registra); si no sabe de quién es, pregunta en la bandeja y aprende de la respuesta. **Con esto queda completa la parte de bancos.** |
| Aprobaciones | Business Central, correo, WhatsApp, Telegram, Slack, Google Chat, Teams y portal; enlace de un solo uso |
| IA | Suscripción: Claude administrado por KOSMOS. Licencia empresarial: Claude, OpenAI, Azure OpenAI, Gemini, Grok, Mistral, DeepSeek (no recomendado), IA local u otra compatible |
| Kosmo (asistente en BC) | Temas, respuestas con datos reales, preguntas a la IA con cifras agregadas y 18 temas «Próximamente» |
| Términos y licencias | Aceptación obligatoria por versión; corte por falta de pago, total o por módulo |
| API de movimientos esperados | Recibe pagos de KOSMOS Gastos, Nómina e Impuestos para reconocerlos en el estado de cuenta |

## Falta programar (en orden)

1. **Cobranza y complementos de pago** (clientes y proveedores).
2. **Cuentas por pagar sin captura y buzón único** (facturas@).
3. **Auditoría de CFDI con descarga masiva del SAT** (e.Firma): cruce contra Business Central, 69-B y complementos
   faltantes. **La descarga masiva todavía no existe.**
4. **Gastos y reembolsos** (módulo 6): hojas con varios tickets, reutilizando la lectura y la autofactura de
   KOSMOS Gastos-Reembolso.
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

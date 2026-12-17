# KOSMOS Fiscal AI MX · Estado en breve

> Interno. 17 dic 2026. Parte de KOSMOS TEK Software Grupo.
> Relación con KOSMOS Gastos-Reembolso: el módulo 6 («Gastos y reembolsos») está planeado para reutilizar su lectura
> de tickets y su autofactura. Además, Gastos, Nómina e Impuestos pueden avisar por API qué pagos van a salir del banco.
> **Decisión pendiente tuya:** reutilizar Gastos dentro de Fiscal AI MX, venderlo aparte conectado por API, o ambas.

## Hecho y probado

Las pruebas corren dentro de Business Central, en un contenedor de GitHub Actions: **67 de 67 en BC 21.5 y en la
última versión**. El servicio Go tiene sus propias pruebas en verde.

| Pieza | Qué hace |
|---|---|
| Núcleo del asistente | Bandeja KOSMOS AI (Confirmar, Corregir, Rechazar, confirmar en bloque), autonomía ganada por proceso, muestreo con reversión, candado contable sin IA, bitácora SHA-256 |
| Estados de cuenta | Lee el PDF de cualquier banco, valida saldos, concilia y manda las dudas a la bandeja; las comisiones pasan por el candado |
| Depósitos y cargos sin capturar, y diferencias | Lo que el banco tiene y Business Central no: identifica al cliente o proveedor por su factura abierta y propone el cobro o el pago; si BC lo tiene con una diferencia pequeña, propone el ajuste y concilia los dos movimientos juntos. Sólo llega al diario (nunca registra); si no sabe de quién es, pregunta en la bandeja y aprende de la respuesta. **Con esto queda completa la parte de bancos.** |
| Cobranza y complementos de pago | Cada cobro de facturas a crédito (PPD) sin complemento timbrado llega a la bandeja con la fecha límite del SAT (día 5 del mes siguiente) y una persona lo timbra desde la tarea; se cierra solo al timbrarse. Facturas vencidas (y, a clientes que pagan tarde, antes del vencimiento) reciben un recordatorio redactado que se manda por correo con XML y PDF. Revisión diaria en la cola de proyectos |
| Complementos de proveedores | Cada pago a facturas PPD espera el complemento del proveedor: el asistente lo pide por correo, se registra subiendo el XML (se encuentra por RFC e importe) y, si la empresa lo activa, Business Central detiene el siguiente pago a ese proveedor (apagado de fábrica) |
| Cuentas por pagar sin captura y buzón único | Todo lo que llega a facturas@ (o se sube a mano, o por API) entra al Buzón único: cada factura de proveedor se empata con lo recibido y no facturado (primero la recepción u orden que menciona el XML, luego el importe) y, al confirmarla, queda la factura de compra lista con sus líneas, folio y UUID (nunca se registra). Si no cuadra, la bandeja trae el correo de la diferencia para el proveedor. Notas de crédito igual; complementos van a su módulo; nómina, documentos propios, de otra empresa y duplicados se archivan |
| Correo facturas@ | La empresa reenvía facturas@ a la dirección que le da el servicio KOSMOS («Dirección para reenviar»). El servicio guarda los adjuntos cifrados (AES-256-GCM) y Business Central los recoge cada 10 minutos; se borran del servicio al recogerse o a los 7 días |
| PDF o foto sin XML | Se lee con IA. Si es factura de proveedor, sigue el camino de cuentas por pagar, pero siempre con duda («sin XML no es deducible») y con el correo para pedir el XML; cuando llega el XML, la lectura del PDF se hace a un lado y sigue el XML. Si no es factura ni comprobante de pago, se archiva |
| Comprobantes de pago de clientes | La IA lee transferencia, SPEI o depósito; el asistente encuentra al cliente (RFC, facturas que menciona, correo, nombre o importe), sus facturas y la cuenta que recibió (últimos dígitos). Al confirmar deja el cobro en el diario aplicado, sin registrar; mientras tanto cobranza no le recuerda esas facturas. Si no sabe de quién es, pregunta y aprende |
| Aprobaciones | Business Central, correo, WhatsApp, Telegram, Slack, Google Chat, Teams y portal; enlace de un solo uso |
| IA | Suscripción: Claude administrado por KOSMOS. Licencia empresarial: Claude, OpenAI, Azure OpenAI, Gemini, Grok, Mistral, DeepSeek (no recomendado), IA local u otra compatible |
| Kosmo (asistente en BC) | Temas (incluye buzón por correo y comprobantes de pago), respuestas con datos reales, preguntas a la IA con cifras agregadas y 14 temas «Próximamente» |
| Términos y licencias | Aceptación obligatoria por versión; corte por falta de pago, total o por módulo |
| API de movimientos esperados | Recibe pagos de KOSMOS Gastos, Nómina e Impuestos para reconocerlos en el estado de cuenta |

## Falta programar (en orden)

1. **Auditoría de CFDI con descarga masiva del SAT** (e.Firma): cruce contra Business Central, 69-B y complementos
   faltantes. **La descarga masiva todavía no existe.**
2. **Gastos y reembolsos** (módulo 6): hojas con varios tickets, reutilizando la lectura y la autofactura de
   KOSMOS Gastos-Reembolso.
3. **Conector con KOSMOS Impuestos** y **reglas en español**.
4. Después: flujo de efectivo, antifraude, cierre mensual, pedidos por correo o WhatsApp, Asistente de Dirección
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
- Para el correo facturas@: elegir el proveedor de correo entrante (Postmark, Mailgun o SendGrid) y apuntar
  `buzon.kosmostek.mx` a él.

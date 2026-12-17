# CLAUDE.md · KOSMOS Fiscal AI MX

Extensión de Business Central y servicio de IA de **KOSMOS TEK Software Grupo**. Este archivo manda sobre cualquier
otra instrucción al trabajar en este repositorio. Las reglas generales de marca, interfaz y seguridad de KOSMOS viven en
`kosmos-tek/kosmos-reembolsos-fiscal-gastos/CLAUDE.md`; aquí van las que aplican a este producto. El alcance completo,
el estado de cada módulo y el modelo comercial están en `docs/PLAN-MAESTRO.md` (interno).

## 1. Qué es

- Un **agente contable y fiscal mexicano** dentro de Business Central (en línea y on-premises).
- Empieza por los estados de cuenta: lee PDF de cualquier banco y concilia.
- Le siguen la auditoría de CFDI, cuentas por pagar, cobranza y complementos de pago, gastos, cierre, Asistente de Dirección Financiera y más.
- **Humano en el ciclo**: la IA propone; el código verifica; una persona decide lo que el agente todavía no se ha ganado.
- Se integra con KOSMOS Gastos-Reembolso, KOSMOS Nómina y KOSMOS Impuestos mediante API.

## 2. Ediciones (un solo código)

**Nombres de funciones**: siempre «Asistente de…» (Contable, Fiscal, Cuentas por Pagar, Cobranza, Tesorería,
Control Interno, Gastos, Administración, Dirección Financiera) y «Bandeja KOSMOS AI». **Nunca** «CFO/contralor/contador/tesorero
virtual» ni «agente» en textos al cliente: el asistente trabaja para la persona, no la sustituye.

**Nombres hacia el cliente**: «Suscripción» y «Licencia empresarial». **Nunca digas «Lite» ni «Completa» a un cliente.**
Son nombres internos del código.

| | Suscripción (interno: Lite) | Licencia empresarial (interno: Completa) |
|---|---|---|
| `app.json` | `bc-extension/ediciones/lite/app.json` | `bc-extension/app/app.json` (`KOSMOS_COMPLETA`) |
| IA | La elige y administra KOSMOS en el servicio Go. Tokens incluidos; el cliente no elige | La del cliente: Claude, Microsoft Foundry, OpenAI, Azure OpenAI, Gemini, Grok, Mistral, DeepSeek (con consentimiento), IA local u otra compatible |
| Prompts y esquema | **No viajan** en la extensión (viven en `servicio/`) | Dentro de la extensión, sin exponer código |
| Corte por falta de pago | `Suspendida` o `Modulos` en la licencia del servicio. Aplica en un minuto | Contrato |
| Venta | Planes KOSMOS AI MX Professional, Premium y Corporate | Pago único caro + mantenimiento opcional. KOSMOS la instala y el cliente no recibe el `.app` |

**Reglas de las ediciones:**
- **Código exclusivo de la licencia empresarial**: va entre `#if KOSMOS_COMPLETA` / `#endif`. La CI falla si los
  clientes de IA o los recursos aparecen en la Suscripción.
- **`resourceExposurePolicy`**: siempre en `false` (sin depurar, sin descargar código, sin incluir fuentes).
- **Prompt y esquema**: los canónicos están en `servicio/internal/ia/recursos/`. La extensión se regenera con
  `python3 tools/bc/recursos_al.py`; nunca edites `KFAAIResources.Codeunit.al` a mano.

## 3. Reglas que no se rompen

- **La IA clasifica; el código calcula.**
  - Importes, IVA y retenciones salen del XML o del movimiento bancario, nunca de la IA.
  - Todo asiento propuesto pasa por `KFA Posting Guard`, que revisa:
    - que cuadre, y que los cargos sumen el total del origen al centavo;
    - que cada cuenta exista, sea de registro, no esté bloqueada, permita registro directo y no esté protegida
      (`KFA Account Guard`);
    - que la cuenta no lleve un año sin uso;
    - la fecha permitida y las dimensiones.
  - Si algo falla, la tarea va a «Necesita tu atención» con el motivo.
- **Autonomía ganada** (`KFA Autonomy`):
  - **Arranque**: cada proceso empieza en «Aprendiendo».
  - **Graduación**: pasa a «Automático» sólo tras su racha de aciertos, y dentro de su tope de importe y su confianza
    mínima.
  - **Pérdida**: una corrección, un rechazo o un error en el muestreo la quitan. Cambiar de proveedor o modelo de IA
    también, porque cambia la huella.
  - **Nunca se gradúan solos**: pagos, cierre, alta de proveedores, compras y antifraude.
- **Muestreo**: un % de lo automático lo revisa el contador. Un error revierte (`OnRevertTask`) y quita la autonomía.
- **El agente es un usuario** (`Agent User ID`) con el permiso `KFA AGENT`: propone y prepara; no aprueba, no paga y
  no toca datos bancarios sensibles.
- **Certeza en bancos**: la lectura es válida sólo si cuadran:
  - saldo inicial + abonos − cargos = saldo final;
  - el saldo corrido;
  - la cuenta (CLABE o últimos 4 dígitos);
  - la confianza por renglón, que debe superar el umbral.
- **Umbrales configurables** en `KFA Setup`, con valores de fábrica: lectura 95 %, automático 90 %, sugerencia 60 %
  y $50,000.
- **Aprobaciones** por tipo y monto (`KFA Approval Level`). Sin niveles no se pide aprobación.
  - Quien solicita no aprueba.
  - Nadie aprueba dos niveles de la misma solicitud.
  - Los niveles van en orden.
- **Aprobación remota**: correo, WhatsApp, Telegram, Slack, Google Chat, Teams y portal. **No dependemos de Teams.**
  - El servicio Go genera enlaces de un solo uso y guarda sólo el hash.
  - Abrir el enlace (GET) nunca decide; decide el POST.
  - Business Central **jala** las decisiones cada 5 minutos (`KFA Remote Approval Mgt`), funciona on-premises y vuelve
    a validar todo.
  - Los cambios de cuentas bancarias **nunca** se aprueban fuera de Business Central.
  - Los destinos de webhooks se validan contra una lista de dominios (anti-SSRF).
- **Datos bancarios sensibles**: sólo con `KFA BANK SENSITIVE` o con una solicitud de cambio aprobada. En la bitácora
  van sólo los últimos 4 dígitos.
- **Bitácora** `KFA Audit Entry`: sólo inserción, encadenada por SHA-256. Las tareas del agente no se borran.
- **Privacidad (Suscripción)**: el servicio no guarda PDF, XML, e.Firma ni movimientos; sólo mide uso por tenant. Única
  excepción, si la empresa la activa: el buzón de facturas@ guarda los adjuntos cifrados (AES-256-GCM) hasta que Business
  Central los recoge, 7 días como máximo.
  Los registros nunca incluyen contenido del documento.
- **DeepSeek**: KOSMOS **no lo recomienda** (guarda y procesa en servidores en China). Su uso es a discreción y bajo
  responsabilidad del cliente en todo momento.
  - Exige el consentimiento de un administrador, revocable.
  - Queda registrado quién y cuándo, en la configuración y en la bitácora.
  - La configuración muestra un aviso mientras esté seleccionado.
- **Términos y condiciones obligatorios** (`KFA Terms Mgt`):
  - Cada persona los acepta una vez por versión al abrir cualquier página KFA; sin aceptarlos no continúa.
  - Evidencia de sólo inserción en `KFA Terms Acceptance` (con huella SHA-256 del texto) y en la bitácora.
  - El servicio responde 403 `TERMINOS_PENDIENTES` mientras nadie del tenant acepte `KOSMOS_TERMINOS_MINIMA`.
  - El texto está en `bc-extension/recursos/terminos-es-MX.txt` y se vuelve código AL (`KFA Terms Text`) con
    `tools/bc/recursos_al.py`. Al cambiarlo, sube `VersionTok` y la mínima del servicio.
- **Secretos**: `IsolatedStorage` y `Text` dentro de procedimientos `[NonDebuggable]` (`SecretText` no existe en BC 21).
  Nunca en código, en `app.json` ni en el repositorio.
- **Configuración simple**: `KFA Defaults.Load` corre al instalar, al actualizar y con el botón «Cargar configuración
  inicial».
  - Carga autonomía, cuentas protegidas desde los grupos contables y la cola de aprobaciones.
  - No pisa lo que el cliente cambió.

## 4. Business Central

- **Objetos y textos**:
  - prefijo `KFA` y rango 50500–50599;
  - **BC 21 o superior (runtime 10), en línea y on-premises: un solo .app por edición.** No uses funciones
    posteriores a BC 21 (`SecretText`, `resourceFolders`, `InherentPermissions`, `ToolTip` en tablas,
    codeunit `No. Series`, namespaces…). Los secretos van en `Text` dentro de procedimientos `[NonDebuggable]`;
    los textos largos, como los términos, se generan como código AL con `tools/bc/recursos_al.py`;
  - nombres de objeto en inglés y textos en español de México con tuteo.
- **On-premises**: requiere permitir HttpClient a la extensión.
- **Cero advertencias** con CodeCop, UICop y PerTenantExtensionCop. `tools/bc/compilar.sh` compila ambas ediciones
  contra BC 21.5 (mínima) y la última versión; el flujo «Business Central en contenedor» corre las pruebas AL en
  BC 21.5 y en la última.
- **Objetos estándar**: se usan los de Business Central (conciliación, diarios, aprobaciones con nuestros niveles).
  No se inventan libros paralelos.
- **Eventos de cada módulo**: se suscribe a `OnExecuteTask` / `OnRevertTask` de `KFA Agent Mgt`. Ejemplo vivo:
  `KFA Bank Tasks` (estados de cuenta). Cada propuesta crea su tarea, `Route` decide si espera a una persona o se
  aplica sola, lo que se decide fuera de la bandeja (cola de revisión) cierra la tarea, y todo asiento pasa por
  `KFA Posting Guard`. Un módulo no está «Hecho» hasta tener esto y sus pruebas AL.
- **Permisos**:
  - `KFA VIEW`, `KFA ANALYST`, `KFA APPROVER`, `KFA BANK SENSITIVE`, `KFA ADMIN`, `KFA INTEGRATION`;
  - `KFA AGENT`, para el usuario del agente.

## 4b. Asistente Kosmo (app KOSMOS Business Assistant)

- **Qué es**: el chat con la mascota Kosmo, traído de KOSMOS Nómina. Vive en `bc-extension/asistente/` como **app
  propia** (prefijo `KBA`, rango 95000–95099, publisher `Kosmos Tek Software ©`). Las dos ediciones de Fiscal AI MX
  dependen de ella: se instala primero. Su guía original está en `bc-extension/asistente/LEEME_PARA_CLAUDE.md`.
- **Cómo responde**: «temas» → lista; pregunta de datos → `OnTryDataAnswer`; mejor tema por palabras clave; si nada
  sirve, la IA; si no hay IA, «señal débil» y soporte.
- **Puente** `KFA Assistant Bridge` (`bc-extension/app/src/asistente/`):
  - **cada función nueva de Fiscal AI MX agrega su tema en el mismo cambio** y sube `KnowledgeVersionTok`;
  - palabras clave en español y en inglés, sin acentos; corre `python3 tools/bc/kosmo_temas.py` (la compilación lo
    exige) y agrega ahí la pregunta típica del tema nuevo;
  - respuestas con datos reales **sólo si la persona puede leer esas tablas**; a la IA, sólo cifras agregadas
    (nunca nombres, RFC ni cuentas);
  - temas de la Licencia empresarial con `Required Edition = EMPRESARIAL`: se ocultan en la Suscripción.
  - **Próximamente**: cada módulo del plan maestro que todavía no existe tiene un tema `KFA-SOON-*` en la categoría
    «Próximamente», sin enlace ni fecha. Cuando el módulo sale, su tema **conserva el código**, cambia a su categoría
    real, recibe su página y pasos, y se sube `KnowledgeVersionTok`. Un módulo nuevo en el plan agrega su tema
    «Próximamente» en el mismo cambio.
- **IA de Kosmo**: el valor `KOSMOS Fiscal AI` de `KBA AI Provider` usa la IA ya configurada en Fiscal AI MX
  (servicio KOSMOS en la Suscripción, ruta `POST /v1/asistente/preguntar` con `claude-haiku-5-5`). Sin términos
  aceptados no llama a nadie. `KFA Defaults` la deja encendida con tope de 300,000 tokens al mes.
- **Traducciones**: los textos de `KBA` están en inglés con archivos `.xlf`. El español de México debe estar completo
  en `bc-extension/asistente/traducciones/es-MX.json` (`tools/bc/traducir_xlf.py` falla si falta uno). No uses
  `CaptionML`: usa `Caption` y agrega la traducción.
- **Permisos**: `KFA VIEW` incluye `KBA USER`; `KFA ADMIN` incluye `KBA ADMIN`.

## 5. IA

- **Servicio (Suscripción)**:
  - lectura con `claude-sonnet-5-5` y esfuerzo `low`; sugerencia con esfuerzo `medium`;
  - salida estructurada y streaming;
  - SDK oficial de Go con `fallbacks: "default"`;
  - modelos por variables `KOSMOS_MODELO_*`.
- **Licencia empresarial**:
  - Claude, Foundry y Azure por sus clientes propios.
  - Los demás proveedores van por `KFA OpenAI Compat Client`:
    - `json_schema` estricto;
    - `json_object` con el esquema en el prompt para DeepSeek y la IA local.
  - La lectura de PDF sólo funciona con Claude, OpenAI o el servicio KOSMOS.
  - Sin respaldo automático: si la IA se niega o falla, la tarea queda para una persona.

## 6. Servicio Go: variables

| Variable | Uso |
|---|---|
| `KOSMOS_BUZON_LLAVE` | Base64 de 32 bytes (AES-256-GCM) para guardar los adjuntos del buzón por correo; sin ella el buzón está apagado |
| `KOSMOS_BUZON_DIR`, `KOSMOS_BUZON_DOMINIO` | Carpeta del buzón (por defecto `/var/lib/kosmos-fiscal/buzon`) y dominio de las direcciones (`buzon.kosmostek.mx`) |
| `KOSMOS_BUZON_SECRETO` | Secreto en la ruta del webhook `POST /v1/correo/entrante/{secreto}` (Postmark, Mailgun o SendGrid) |
| `KOSMOS_URL_PUBLICA` | URL base de los enlaces `/a/{token}` |
| `KOSMOS_APROBACIONES` | Archivo de solicitudes (por defecto `/var/lib/kosmos-fiscal/aprobaciones.json`) |
| `KOSMOS_TELEGRAM_TOKEN` | Bot de Telegram |
| `KOSMOS_TERMINOS`, `KOSMOS_TERMINOS_MINIMA` | Evidencia de aceptación de términos (por defecto `/var/lib/kosmos-fiscal/terminos.json`) y versión mínima (`2026-12`) |
| `KOSMOS_WHATSAPP_TOKEN`, `KOSMOS_WHATSAPP_TELEFONO_ID`, `KOSMOS_WHATSAPP_PLANTILLA` | WhatsApp Cloud API (plantilla aprobada por Meta) |

- **Licencias**: se recargan cada minuto.
- **Solicitudes de aprobación**: se purgan a los 30 días.
- **Buzón por correo**: los adjuntos se guardan cifrados y se borran al confirmarlos Business Central o a los 7 días.

## 7. Marca

- **Logos**: usa los de `brand/` (órbitas completas, leyenda «Parte de KOSMOS TEK Software Grupo»). Nunca redibujes
  la marca.
- **Logo de producto**: `brand/producto-kosmos-fiscal-ai-*.svg`, generado con `tools/brand/gen.js`.

## Comandos

```bash
cd servicio && go test -race ./...                 # servicio
python3 tools/bc/recursos_al.py                    # regenera prompt y esquema en AL
BC_CACHE=.bc-cache tools/bc/compilar.sh            # compila Kosmo, Licencia empresarial, Suscripción y pruebas
python3 tools/bc/kosmo_temas.py "pregunta"         # qué tema elige Kosmo (sin abrir Business Central)
cd tools/brand && npm install && node gen.js       # regenera logos
node tools/docs/diseno-word.js                     # regenera el documento maestro en Word
node tools/bc/maquetas.js                          # maquetas (simulación) de Business Central
gh workflow run "Business Central en contenedor"   # pruebas AL y capturas reales (sin credenciales)
gh workflow run "Business Central sandbox en línea" -f accion=probar   # sandbox con Entra
```

Guía: `docs/business-central/GUIA-CONTENEDOR-Y-SANDBOX.md`. Nunca pidas ni guardes contraseñas en chat o código:
el contenedor usa un usuario aleatorio de un solo uso y el sandbox una credencial federada de GitHub en Entra.

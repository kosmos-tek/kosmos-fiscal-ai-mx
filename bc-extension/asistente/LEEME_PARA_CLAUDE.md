# KOSMOS Business Assistant: guía para integrarlo y entrenarlo

Paquete para otra sesión de Claude que trabaja una app de **finanzas y contabilidad** en Business Central. Es el chat con la mascota
**Kosmo** que ya funciona en Kosmos Nómina, sacado de la nómina y renombrado **Business Assistant**. Sin nada de nómina.

- **Compila** con 0 errores y 0 avisos contra Business Central 21.5 (runtime 10.0, AL Compiler 18.1), como app sola, sin dependencias.
- **No se probó** dentro de un Business Central encendido después de separarlo. El original sí está en uso en Kosmos Nómina.

## Qué trae

| Pieza | Objeto |
|---|---|
| Ventana del chat con Kosmo (SVG animado, burbujas, voz opcional, sugerencias, caja de soporte) | control add-in `KBA Chat` (`src/ControlAddIns/js/chat.js`, logo `img/kba_logo.png`) |
| Página completa del chat | page 95000 `KBA Business Assistant` |
| El chat como FactBox, para ponerlo junto a cualquier página | page 95001 `KBA Assistant FactBox` (la página anfitriona llama `SetContext(pantalla, registro)`) |
| Cerebro: busca el tema por palabras clave y responde con pasos y enlaces que abren páginas, reportes o procesos | codeunit 95000 `KBA Assistant Mgt` |
| Conocimiento: los temas que trae la app | codeunit 95001 `KBA Assistant Knowledge` (8 temas contables de **ejemplo**) |
| Temas (tabla y página) | table 95000 `KBA Assistant Topic`, page 95002 `KBA Assistant Topics` |
| Categorías de tema | enum 95000 `KBA Assistant Category` (Cómo hacer, Dónde está, Explicar, Reporte, Proceso, Configuración, Seguridad, Inteligencia, Error frecuente, Pregunta de soporte) |
| Plantilla de Excel para exportar e importar temas | codeunit 95002 `KBA Topic Transfer` (botones en Temas del asistente) |
| IA opcional | codeunit 95003 `KBA AI Mgt`, interfaz `KBA IAI Provider`, enum 95001 `KBA AI Provider` (Ninguno, Azure OpenAI, Anthropic), codeunits 95004-95006, llave en IsolatedStorage (95007 `KBA AI Secret`, page 95006), table/page 95001/95003 `KBA AI Setup`, bitácora y costo 95002/95004 `KBA AI Usage Log` |
| Soporte desde el chat (pantalla, registro, última pregunta y error) | table 95003, page 95005, codeunit 95008, enum 95002 |
| Configuración propia (voz de Kosmo y URL de soporte) | table 95004 / page 95007 `KBA Assistant Setup` |
| Permisos | `KBA ADMIN` y `KBA USER` |

Prefijo **KBA** y rango **95000-95099**. Si chocan con tu app, renómbralos (buscar y reemplazar `KBA ` y los números); los nombres
de objeto deben quedar de 30 caracteres o menos.

## Cómo responde (en este orden)

1. «temas» o «ayuda» → lista de todos los temas por categoría.
2. Pregunta de datos («cuánto», «quién», «saldo», «este mes») → evento **`OnTryDataAnswer`**: tu app responde con datos reales.
3. El mejor tema por palabras clave (puntaje ≥ 2) → título, respuesta, pasos numerados y enlaces.
4. Si nada sirve y la empresa conectó una IA → la IA, con los temas más cercanos y el contexto de **`OnBuildAiContext`**.
5. Si no → «señal débil» de Kosmo, temas parecidos y la caja de soporte.

## Cómo entrenarlo (agregar temas)

**A. Desde código (temas del producto).** En `KBA Assistant Knowledge.EnsureTopics`, o desde OTRA app con el evento `OnRegisterTopics`:

```al
[EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA Assistant Knowledge", 'OnRegisterTopics', '', false, false)]
local procedure AddMyTopics()
var
    Knowledge: Codeunit "KBA Assistant Knowledge";
begin
    Knowledge.AddTopic('AP-PAY', Enum::"KBA Assistant Category"::"How To", 'Pagar a un proveedor',
        'pagar proveedor,diario de pagos,pago a proveedor,vendor payment,pay vendor',   // palabras clave, separadas por comas
        'Los pagos se registran en el diario de pagos y se aplican a las facturas pendientes.',  // respuesta
        'Abre Diarios de pagos|Sugerir pagos a proveedores|Revisa y registra',  // pasos separados por |
        256, 0, '', '', 'GL-JOURNAL');  // página, reporte, acción, edición, temas relacionados
end;
```

Reglas:
- Cada función nueva de tu app agrega su tema en el mismo cambio.
- Al cambiar temas, sube `VersionTxt` de `KBA Assistant Knowledge`: así se actualizan al abrir el chat.
- Un tema de la empresa (Custom) nunca se toca.
- Palabras clave en español **y** en inglés. Una palabra de 3 letras o menos («iva», «ia») cuenta solo como palabra completa.
- Los textos de los pasos van como el usuario ve la pantalla. No inventes nombres de páginas: usa el número real de la página.

**B. Sin programar (temas de la empresa).** Temas del asistente > Descargar plantilla > una fila por tema (CODIGO, TITULO, CATEGORIA,
PALABRAS_CLAVE, RESPUESTA, PASOS, PAGINA_ID, REPORTE_ID, EDICION, TEMAS_RELACIONADOS, ACTIVO) > Importar temas. Quedan como Custom.

**C. Categorías nuevas.** Agrega un valor al enum `KBA Assistant Category`, o desde otra app con una `enumextension`. La lista «temas» lo
muestra solo.

## Puntos de conexión para tu app (eventos)

| Evento | Para qué |
|---|---|
| `KBA Assistant Mgt.OnTryDataAnswer(Question, var AnswerHtml, var Handled)` | Responder preguntas de datos con funciones fijas (sin IA, sin costo). Escapa cada valor con `Html()`. |
| `KBA Assistant Mgt.OnIsTopicAvailable(Topic, var Available)` | Ocultar temas de ediciones o módulos que la empresa no compró (campo «Required Edition»). |
| `KBA Assistant Mgt.OnRunAction(ActionCode, var Handled)` | Botón «Ejecutar ahora» de un tema con «Action Code» (por ejemplo un asistente de cierre). |
| `KBA Assistant Mgt.OnBeforeSuggestions(Spanish, var Json, var Handled)` | Tus propias sugerencias: `[{"g":"Grupo","q":["pregunta 1","pregunta 2"]}]`. |
| `KBA Assistant Knowledge.OnRegisterTopics()` | Agregar temas desde otra app. |
| `KBA AI Mgt.OnBuildAiContext(Question, var Context)` | Cifras **agregadas** para la IA (nunca nombres, RFC, cuentas bancarias ni datos personales). |
| `KBA AI Secret.OnCheckCanSetKey()` | Limitar quién guarda la llave de la IA. |

## Conectar más IA

1. Agrega un valor al enum `KBA AI Provider`, con `Implementation = "KBA IAI Provider" = "<tu codeunit>"`.
2. En tu codeunit implementa `Ask(SystemPrompt, UserPrompt, var Answer, var PromptTokens, var CompletionTokens, var ErrorText): Boolean`.
   Toma como modelo `KBA AI Anthropic` o `KBA AI Azure OpenAI`, que usan HttpClient y la llave de `KBA AI Secret.GetKey`.
3. Listo: aparece en Configuración de IA, con su límite mensual de tokens, su costo por 1K tokens y su bitácora.

La IA es **opcional** y solo contesta lo que los temas no contestan. Cada empresa conecta y paga su propio recurso.

## Poner el chat en tu app

- **Página completa:** la página 95000 tiene búsqueda (UsageCategory Tasks). Agrégala a tu Role Center.
- **FactBox:** en tu página, `part(Kosmo; "KBA Assistant FactBox")` en `area(FactBoxes)` y, en `OnAfterGetCurrRecord`:
  `CurrPage.Kosmo.Page.SetContext(CurrPage.Caption(), Format(Rec."No."));`
- **Logo:** reemplaza `src/ControlAddIns/img/kba_logo.png` (800×240, fondo transparente).
- **Pie y títulos:** el pie de `chat.js` dice «Business Assistant · Powered by Kosmos Tek Software ©»; el título sale de
  `AssistantTitleTxt` de cada página.

## Lo que se quitó de la versión de nómina

- Las preguntas de datos de nómina (`MXN Ask Payroll Mgt`); ahora van por `OnTryDataAnswer`.
- La revisión de licencia y edición de Kosmos Nómina; ahora va por `OnIsTopicAvailable`.
- Las acciones de nómina (auditor, riesgos, cierre de corrida); ahora van por `OnRunAction`.
- Los custodios de secretos y la protección de descargas de Kosmos Nómina.
- Los 120 temas de nómina.

## Cambios al integrarlo en KOSMOS Fiscal AI MX (versión 1.1.0.0)

- **Cero advertencias** con CodeCop, UICop y PerTenantExtensionCop, contra BC 21.5 y la última versión.
- **Claude**: la respuesta se arma con los bloques de tipo `text` (los modelos actuales pueden mandar antes un bloque
  de razonamiento) y un `stop_reason` de rechazo se informa como error claro.
- **Versión de los temas**: `KnowledgeVersion()` suma la de las apps anfitrionas (evento `OnGetKnowledgeVersion`). Una app
  que cambia sus temas sube sólo su versión y los temas se actualizan al abrir el chat. El campo `Version` creció a 50.
- **Traducciones**: `CaptionML` pasó a `Caption` + archivos `.xlf` (función `TranslationFile`). El español de México
  está completo en `traducciones/es-MX.json`; francés, alemán y holandés conservan los títulos que traía `CaptionML`.
  `tools/bc/traducir_xlf.py` genera los `.xlf` y falla si falta un texto en español.
- **Marca**: pie «Business Assistant · Parte de KOSMOS TEK Software Grupo» y «KOSMOS TEK» en mayúsculas.
- **Fiscal AI MX** se conecta con `KFA Assistant Bridge` (temas, datos reales, contexto para la IA, sugerencias) y agrega el
  proveedor de IA `KOSMOS Fiscal AI`.

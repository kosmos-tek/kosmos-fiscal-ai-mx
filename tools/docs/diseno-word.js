// Genera docs/KOSMOS-Fiscal-AI-MX-Diseno-de-la-solucion.docx: el documento maestro (interno) de la solución.
// Uso: node tools/docs/diseno-word.js
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, ImageRun, Table, TableRow, TableCell, WidthType, ShadingType,
  AlignmentType, HeadingLevel, LevelFormat, Header, Footer, PageNumber, PageBreak, BorderStyle,
  TableOfContents, VerticalAlign,
} = require("docx");

const RAIZ = path.join(__dirname, "..", "..");
const SALIDA = path.join(RAIZ, "docs", "KOSMOS-Fiscal-AI-MX-Diseno-de-la-solucion.docx");
const AZUL = "0A62C8", NOCHE = "0B1E3A", ORO = "B8860B", GRIS = "5B6B7F", ZEBRA = "F2F6FB", LINEA = "C9D4E3";
const ANCHO = 9360; // carta con márgenes de 1"
const FUENTE = "Arial";

// ---------- ayudas ----------
const t = (text, o = {}) => new TextRun({ text, font: FUENTE, ...o });
const rich = (s, base = {}) => {
  // **negritas** dentro del texto
  const partes = s.split(/(\*\*[^*]+\*\*|`[^`]+`)/g).filter(Boolean);
  return partes.map((p) => p.startsWith("**") ? t(p.slice(2, -2), { ...base, bold: true })
    : p.startsWith("`") ? t(p.slice(1, -1), { ...base, font: "Consolas", color: base.color || NOCHE }) : t(p, base));
};
const P = (s, o = {}) => new Paragraph({ children: rich(s, o.run || {}), spacing: { after: 120 }, ...o.par });
const H1 = (s) => new Paragraph({ heading: HeadingLevel.HEADING_1, children: [t(s)], pageBreakBefore: true });
const H1b = (s) => new Paragraph({ heading: HeadingLevel.HEADING_1, children: [t(s)] });
const H2 = (s) => new Paragraph({ heading: HeadingLevel.HEADING_2, children: [t(s)] });
const H3 = (s) => new Paragraph({ heading: HeadingLevel.HEADING_3, children: [t(s)] });
const B = (s, nivel = 0) => new Paragraph({ numbering: { reference: "vinetas", level: nivel }, children: rich(s), spacing: { after: 60 } });
const N = (s, ref = "num") => new Paragraph({ numbering: { reference: ref, level: 0 }, children: rich(s), spacing: { after: 60 } });
const Nota = (s) => new Paragraph({
  children: rich(s, { color: NOCHE }), spacing: { before: 120, after: 160 }, indent: { left: 240 },
  border: { left: { style: BorderStyle.SINGLE, size: 18, color: ORO, space: 8 } },
  shading: { type: ShadingType.CLEAR, color: "auto", fill: "FFF8E6" },
});
let listas = 0;
const numeradas = [];
const NL = (items) => { const ref = "n" + ++listas; numeradas.push(ref); return items.map((s) => N(s, ref)); };

function tabla(encabezados, filas, anchos) {
  const suma = anchos.reduce((a, b) => a + b, 0);
  if (suma !== ANCHO) throw new Error("anchos suman " + suma);
  const borde = { style: BorderStyle.SINGLE, size: 4, color: LINEA };
  const bordes = { top: borde, bottom: borde, left: borde, right: borde };
  const celda = (txt, i, cab, z) => new TableCell({
    width: { size: anchos[i], type: WidthType.DXA }, borders: bordes, verticalAlign: VerticalAlign.CENTER,
    shading: { type: ShadingType.CLEAR, color: "auto", fill: cab ? NOCHE : z ? ZEBRA : "FFFFFF" },
    margins: { top: 60, bottom: 60, left: 100, right: 100 },
    children: String(txt).split("\n").map((linea) => new Paragraph({
      children: rich(linea, cab ? { bold: true, color: "FFFFFF", size: 18 } : { size: 18 }), spacing: { after: 20 },
    })),
  });
  return new Table({
    width: { size: ANCHO, type: WidthType.DXA }, columnWidths: anchos,
    rows: [
      new TableRow({ tableHeader: true, children: encabezados.map((h, i) => celda(h, i, true)) }),
      ...filas.map((f, r) => new TableRow({ children: f.map((c, i) => celda(c, i, false, r % 2 === 1)) })),
    ],
  });
}
const esp = () => new Paragraph({ children: [], spacing: { after: 80 } });

// ---------- contenido ----------
const hoy = "14 dic 2026";
const c = [];

// Portada
const logo = fs.readFileSync(path.join(RAIZ, "brand", "producto-kosmos-fiscal-ai-claro.png"));
c.push(
  new Paragraph({ spacing: { before: 1800, after: 600 }, alignment: AlignmentType.CENTER,
    children: [new ImageRun({ type: "png", data: logo, transformation: { width: 520, height: 94 } })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 200 }, children: [t("Diseño de la solución", { size: 52, bold: true, color: NOCHE })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 600 }, children: [t("Documento maestro · alcance, arquitectura, reglas, modelo comercial y hoja de ruta", { size: 24, color: GRIS })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, children: [t("Versión 1.0 · " + hoy, { size: 22 })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 1400 }, children: [t("Uso interno de KOSMOS TEK · confidencial", { size: 22, bold: true, color: "B42318" })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, children: [t("KOSMOS TEK SOFTWARE", { size: 22, bold: true, color: NOCHE })] }),
  new Paragraph({ alignment: AlignmentType.CENTER, children: [t("Parte de KOSMOS TEK Software Grupo", { size: 20, color: ORO })] }),
);

// Índice
c.push(H1("Contenido"), new TableOfContents("Contenido", { hyperlink: true, headingStyleRange: "1-2" }),
  P("Si el índice aparece vacío, en Word usa clic derecho → «Actualizar campo».", { run: { color: GRIS, size: 18 } }));

// 1
c.push(H1("1. Cómo usar este documento"),
  P("Este es el documento maestro de **KOSMOS Fiscal AI MX**. Reúne en un solo lugar todo lo acordado para que no se olvide ni se confunda después: qué hace la solución, cómo está construida, qué reglas no se rompen, cómo se vende y qué sigue."),
  B("Cada decisión lleva su estado: **Decidido**, **Recomendado** (propuesta técnica, falta tu visto bueno) o **Por decidir**."),
  B("Cuando algo cambie, se actualiza aquí y en el repositorio (`docs/PLAN-MAESTRO.md` y `CLAUDE.md`). El generador es `tools/docs/diseno-word.js`."),
  B("Es un documento interno: incluye costos, márgenes y proveedores que el cliente no debe ver (por ejemplo, que TicketFactura vive dentro)."),
  tabla(["Versión", "Fecha", "Cambios"], [
    ["1.0", hoy, "Primera versión completa: alcance, motor de propuestas, aprobaciones multicanal, multi-IA, términos obligatorios, DeepSeek, agentes de Microsoft y MCP, precios."],
  ], [1200, 1600, 6560]),
);

// 2
c.push(H1("2. Resumen ejecutivo"),
  P("KOSMOS Fiscal AI MX es un **asistente contable y fiscal mexicano dentro de Microsoft Dynamics 365 Business Central**, en línea **y on-premises**. Hace el trabajo repetitivo (leer estados de cuenta, auditar CFDI, capturar facturas de proveedor, cobrar, timbrar complementos, comprobar gastos, preparar el cierre) y deja a las personas sólo las excepciones."),
  P("Lo que nos diferencia:"),
  B("**Funciona on-premises.** Ahí Microsoft no tiene Copilot ni agentes. Es el mercado de quienes migran de NAV, Dynamics GP o versiones viejas."),
  B("**Cualquier IA.** En línea, a quien no le gusta Copilot le damos Claude, OpenAI, Gemini, Grok, Mistral, una IA local o la que traiga."),
  B("**México de fondo.** CFDI 4.0, complementos de pago, 69-B, DIOT, contabilidad electrónica, descarga masiva con e.Firma, bancos mexicanos y conexión con KOSMOS Impuestos (Hoja de Ayuda)."),
  B("**Nunca hace un asiento mal.** La IA sólo clasifica; el código calcula y un candado contable revisa todo antes de prepararlo. La automatización se gana con aciertos medidos y se pierde con un error."),
  B("**Aprobaciones donde está la gente.** Correo, WhatsApp, Telegram, Slack, Google Chat, Teams, portal o Business Central. No dependemos de Teams ni de Microsoft 365."),
  P("Se vende de dos formas: **Suscripción** (renta mensual; KOSMOS administra la IA y los tokens) y **Licencia empresarial** (pago único; el cliente pone y paga su IA; KOSMOS instala y actualiza, sin entregar la aplicación)."),
);

// 3
c.push(H1("3. Principios de diseño"),
  ...NL([
    "**La IA propone; el código verifica; una persona decide** lo que el sistema todavía no se ha ganado.",
    "**La IA clasifica, no calcula.** Importes, IVA, IEPS y retenciones salen del XML o del movimiento bancario.",
    "**Configuración simple y por defecto.** Todo se carga al instalar. El cliente no configura cuentas una por una: usamos los grupos contables estándar y aprendemos de las confirmaciones.",
    "**Flujos deterministas con llamadas puntuales a la IA**, no agentes que deciden solos qué hacer. Son más baratos, se pueden auditar, se repiten igual y funcionan on-premises.",
    "**Sin dependencia de un solo fabricante**: ni de Teams, ni de Copilot, ni de un proveedor de IA.",
    "**Segregación de funciones también para la IA**: quien solicita no aprueba, quien aprueba no paga, y la IA no aprueba ni paga.",
    "**Evidencia de todo**: bitácora de sólo inserción encadenada por SHA-256, tareas que no se borran y aceptación de términos guardada.",
    "**Español de México con tuteo.** Los errores dicen la causa y qué hacer. Fechas «17 nov 2026» y montos «$1,234.56».",
  ]),
);

// 4
c.push(H1("4. Decisiones clave"),
  tabla(["Decisión", "Estado"], [
    ["Nombre de la suite: **KOSMOS Fiscal AI MX**", "Decidido"],
    ["Planes de Suscripción: KOSMOS AI MX Professional $12,900, Premium $26,900 y Corporate $52,900 al mes + IVA", "Decidido"],
    ["Al cliente se le dice «Suscripción» y «Licencia empresarial». **Nunca «Lite» ni «Completa»** (sólo nombres internos del código)", "Decidido"],
    ["TicketFactura va dentro, pero el cliente nunca lo sabe; los planes de TicketFactura no se renombran", "Decidido"],
    ["Aprobaciones por varios canales, sin depender de Teams", "Decidido"],
    ["En Suscripción, KOSMOS elige y administra la IA y los tokens; en Licencia empresarial, el cliente elige y paga su IA", "Decidido"],
    ["**DeepSeek: KOSMOS no lo recomienda**; se usa a discreción y bajo responsabilidad del cliente en todo momento, con consentimiento registrado y revocable", "Decidido"],
    ["Términos y condiciones obligatorios: sin aceptarlos no se puede continuar", "Decidido"],
    ["No construir sobre los agentes de Microsoft: motor propio de propuestas en AL que funciona on-premises (sección 8)", "Recomendado"],
    ["**Asistentes, no puestos virtuales**: nada de «CFO, contralor, contador o tesorero virtual». Se llaman «Asistente de…» y la bandeja «Bandeja KOSMOS AI» (sección 7.6)", "Decidido"],
    ["MCP sólo de lectura para el Asistente de Dirección Financiera, en fase 3 (sección 8)", "Recomendado"],
    ["Precios de la Licencia empresarial (sección 5.3)", "Por decidir"],
    ["Compatibilidad: **BC 21 o superior**, en línea y on-premises, un solo .app por edición", "Decidido"],
  ], [7360, 2000]),
);

// 5
c.push(H1("5. Ediciones y modelo comercial"),
  H2("5.1 Las dos ediciones"),
  tabla(["", "Suscripción", "Licencia empresarial"], [
    ["Cómo se paga", "Renta mensual (o anual con 2 meses gratis)", "Pago único + implementación + mantenimiento opcional"],
    ["IA", "La elige y administra KOSMOS. **Tokens incluidos** con nuestra ganancia", "La elige, contrata y **paga el cliente**. KOSMOS no paga ni administra sus tokens"],
    ["Cuotas de uso", "Sí, por plan, con excedentes", "No: el uso de IA lo paga el cliente a su proveedor"],
    ["Prompts y lógica clave", "En el servicio Go de KOSMOS (no viajan en la extensión)", "Dentro de la extensión"],
    ["Instalación", "KOSMOS o el cliente", "Sólo KOSMOS. El cliente no recibe el archivo .app"],
    ["Corte por falta de pago", "Inmediato desde el servicio (todo o por módulo)", "Por contrato"],
    ["Código interno", "`ediciones/lite/app.json`", "`app/app.json` con `KOSMOS_COMPLETA`"],
  ], [2160, 3600, 3600]),
  H2("5.2 Suscripción: planes"),
  tabla(["", "Professional", "Premium", "Corporate"], [
    ["RFC", "1", "3", "hasta 10"],
    ["Tickets de gastos al mes", "400", "1,000", "2,000"],
    ["Páginas de estados de cuenta", "300", "900", "2,500"],
    ["Facturas de proveedor", "200", "600", "2,000"],
    ["CFDI auditados (con descarga masiva)", "1,500", "5,000", "15,000"],
    ["Consultas al Asistente de Dirección Financiera", "100", "300", "1,000"],
    ["KOSMOS Impuestos por RFC", "Incluido", "Incluido", "Incluido"],
    ["**Precio al mes + IVA**", "**$12,900**", "**$26,900**", "**$52,900**"],
  ], [3360, 2000, 2000, 2000]),
  esp(),
  B("Las cuotas son del mes y **no se acumulan**."),
  B("Excedentes: ticket $3.50 · página $4 · factura de proveedor $4 · CFDI $0.40 · consulta $6."),
  B("Paquete de evento: 1,000 tickets por $2,990, válido 12 meses. RFC adicional: $3,490 al mes."),
  B("No se publican cantidades de usuarios ni «timbres de complemento de pago incluidos»."),
  B("Margen estimado con todo consumido: 85 %, 81 % y 74 %. En un mes normal, alrededor de 90 %."),
  H2("5.3 Licencia empresarial: precios (por decidir)"),
  P("Lo que incluye: la extensión instalada por KOSMOS, todos los módulos, **uso ilimitado** (porque la IA la paga el cliente), los 12 meses de KOSMOS Impuestos y la capacitación de arranque."),
  P("Lo que **no** incluye: los tokens de IA (los paga el cliente a su proveedor), el archivo .app ni el código, y las versiones nuevas sin mantenimiento."),
  tabla(["", "hasta 1 RFC", "hasta 3 RFC", "hasta 10 RFC"], [
    ["Propuesta anterior (licencia)", "$390,000", "$690,000", "$1,290,000"],
    ["**Propuesta recomendada (licencia)**", "**$290,000**", "**$490,000**", "**$890,000**"],
    ["Implementación (desde)", "$90,000", "$150,000", "$250,000"],
    ["Mantenimiento opcional al año (20 %)", "$58,000", "$98,000", "$178,000"],
  ], [3360, 2000, 2000, 2000]),
  esp(),
  H3("¿Por qué estaba alta la primera propuesta?"),
  P("No era por los tickets ni por los tokens: **ya estaban fuera**. La primera propuesta equivalía a unos 3 años de la parte de software de la suscripción. Por ejemplo, Professional cuesta $12,900, de los que la IA es entre $1,300 y $1,900, así que queda cerca de $11,000 de software × 36 meses ≈ $390,000."),
  P("Recomiendo bajarla a unos **2 años de software** porque:"),
  B("el cliente además paga su propia IA y la implementación;"),
  B("asume el riesgo de las actualizaciones si no compra mantenimiento;"),
  B("los clientes on-premises comparan contra licencias perpetuas de Business Central;"),
  B("con el mantenimiento del 20 % recuperamos el valor en el tiempo."),
  Nota("**Recomendación comercial**: vender el primer año de mantenimiento junto con la licencia. En Business Central en línea, Microsoft actualiza dos veces al año. Sin mantenimiento, la extensión puede dejar de funcionar y el cliente lo culpará al producto."),
  H3("Servicios KOSMOS conectados en la Licencia empresarial"),
  P("Algunos servicios viven en el servicio Go de KOSMOS aunque la IA sea del cliente. Se incluyen **mientras haya mantenimiento**:"),
  B("relevo de aprobaciones por WhatsApp, Telegram, Slack, Google Chat, Teams, portal o correo con enlace;"),
  B("actualización de reglas, catálogos y lista 69-B;"),
  B("registro de aceptación de términos."),
  P("Sin mantenimiento se sigue aprobando dentro de Business Central."),
  H2("5.4 Corte por falta de pago (Suscripción)"),
  P("La licencia en el servicio tiene `Suspendida` y `Modulos`. KOSMOS puede cortar todo o sólo un módulo, por ejemplo después de dos meses sin pago o por consumir de más sin pagar."),
  B("El corte se aplica en un minuto."),
  B("La extensión muestra un mensaje neutro."),
  B("**Los datos del cliente en Business Central no se tocan.** Al pagar, todo vuelve a funcionar."),
);

// 6
c.push(H1("6. Arquitectura"),
  H2("6.1 Componentes"),
  tabla(["Componente", "Qué es", "Dónde corre"], [
    ["Extensión AL", "Tablas, páginas, reglas, candado contable, bandeja de propuestas, aprobaciones, bitácora", "Business Central del cliente (en línea u on-premises)"],
    ["Servicio KOSMOS (Go)", "IA administrada, licencias y corte, relevo de aprobaciones, términos y buzón de facturas@. **No guarda documentos**, salvo los adjuntos del buzón (cifrados, hasta que BC los recoge, 7 días como máximo)", "Ubuntu + Caddy en Azure (región México Central recomendada)"],
    ["Proveedores de IA", "Claude (servicio y licencia empresarial). En la licencia empresarial también OpenAI, Azure OpenAI, Gemini, Grok, Mistral, DeepSeek, IA local u otra", "Nube del proveedor o servidor del cliente"],
    ["Canales de aprobación", "Correo (cuenta del cliente), WhatsApp Cloud API, Telegram, Slack, Google Chat, Teams y portal", "Servicios de cada canal"],
    ["KOSMOS Impuestos", "Hoja de Ayuda ISR/IVA, DIOT, contabilidad electrónica, NIF, 69-B", "Portal SaaS de KOSMOS"],
    ["KOSMOS Gastos y Nómina", "Movimientos esperados (API) para conciliar dispersiones y reembolsos", "Portales KOSMOS"],
    ["TicketFactura (interno)", "Autofactura de tickets de gastos. El cliente no ve la marca", "Servicio de KOSMOS"],
    ["SAT y Banxico", "Descarga masiva y validación de CFDI, lista 69-B, tipo de cambio", "Servicios públicos"],
  ], [2000, 4360, 3000]),
  H2("6.2 Recorrido típico de una propuesta"),
  ...NL([
    "Llega un documento: PDF del banco, XML/PDF de un proveedor, ticket, correo o un CFDI descargado del SAT.",
    "La IA **extrae y clasifica** (qué es, de quién, a qué cuenta o documento corresponde) y dice qué tan segura está.",
    "El código **calcula** importes e impuestos desde el origen y arma la propuesta.",
    "El **candado contable** la revisa. Si algo falla, va a «Necesita tu atención» con el motivo.",
    "Si el proceso ya **se ganó la autonomía** y la propuesta está dentro de sus límites, se ejecuta sola. Si no, la confirma una persona o pasa por el flujo de aprobación.",
    "Se registra con los objetos estándar de Business Central y todo queda en la bitácora.",
    "Una muestra de lo automático la revisa el contador. Si hay un error, se revierte y el proceso vuelve a aprender.",
  ]),
  H2("6.3 On-premises"),
  B("Todo el motor es AL normal más la cola de proyectos: **no usa** agentes ni Copilot de Microsoft, así que funciona igual que en línea."),
  B("Business Central **jala** las decisiones de aprobación y las respuestas de la IA, así que no hay que abrir puertos de entrada."),
  B("Hay que permitir que la extensión haga llamadas HTTP (HttpClient)."),
  B("Con IA local (Ollama, LM Studio o vLLM), la información no sale de la red del cliente."),
  B("**BC 21 o superior, en línea y on-premises, con un solo .app por edición.** Se compila sin advertencias contra BC 21.5 y la última versión, y las pruebas AL corren en contenedores de ambas."),
);

// 7
c.push(H1("7. Motor de propuestas (el «agente» de KOSMOS)"),
  H2("7.1 Qué es y qué no es"),
  P("Es una **bandeja de propuestas** con reglas, hecha en AL y la cola de proyectos de Business Central. **No es** la plataforma de agentes de Microsoft: no usa créditos de Copilot, funciona on-premises y con cualquier IA."),
  P("Para el cliente recomiendo llamarla **«Bandeja KOSMOS AI»** y no «agente», para no confundirla con los agentes de Microsoft."),
  H2("7.2 Estados de una tarea"),
  tabla(["Estado", "Significado"], [
    ["Nueva / Trabajando", "La propuesta se está armando"],
    ["Necesita tu atención", "El candado o la IA encontraron una duda. Se muestra el motivo exacto"],
    ["Esperando aprobación", "Está en el flujo de aprobación por monto o tipo"],
    ["Hecha / Hecha por el agente", "La confirmó una persona, o se ejecutó sola con autonomía ganada"],
    ["Rechazada / Falló / Detenida", "No se aplicó. Queda el motivo"],
  ], [2800, 6560]),
  esp(),
  P("Acciones disponibles: **Confirmar**, **Corregir** (con explicación), **Rechazar** (con motivo), **Dar instrucción** y **revisar la muestra** (correcta o incorrecta). Las tareas no se pueden borrar."),
  H2("7.3 Candado contable"),
  B("El asiento cuadra y los cargos suman exactamente el total del documento de origen, al centavo."),
  B("Cada cuenta existe, es de registro, no está bloqueada, permite registro directo y no está protegida. Las cuentas protegidas se cargan solas de los grupos contables: bancos, clientes, proveedores, empleados e IVA."),
  B("Una cuenta que no se usó en el último año nunca se usa sola."),
  B("Clientes, proveedores y bancos existen y no están bloqueados."),
  B("La fecha está dentro del periodo permitido del usuario y las dimensiones cumplen sus reglas."),
  H2("7.4 Autonomía ganada (valores de fábrica)"),
  tabla(["Proceso", "Racha para ganarla", "Tope por operación", "Muestreo", "Se gradúa solo"], [
    ["Estados de cuenta", "100", "$50,000", "5 %", "Sí"],
    ["Auditoría CFDI", "200", "Sin tope", "5 %", "Sí"],
    ["Cuentas por pagar", "200", "$20,000", "10 %", "Sí"],
    ["Cobranza", "100", "Sin tope", "5 %", "Sí"],
    ["Complementos de pago", "200", "$50,000", "5 %", "Sí"],
    ["Gastos", "200", "$5,000", "10 %", "Sí"],
    ["Pedidos de venta", "200", "$50,000", "10 %", "Sí"],
    ["Compras, cierre, alta de proveedores, flujo de efectivo, antifraude", "200", "Sin tope", "10–20 %", "**No**"],
  ], [3160, 1600, 1600, 1300, 1700]),
  esp(),
  B("La autonomía se pierde con una corrección, un rechazo, un error en la muestra o un cambio de proveedor o modelo de IA."),
  B("Además de la racha, cada propuesta debe cumplir su tope de importe y la confianza mínima configurada."),
  H2("7.5 Trabajo fluido: sin pedir permiso a cada rato"),
  P("El asistente **no pide permiso para trabajar**: corre en segundo plano con la cola de proyectos. Sólo busca a una persona cuando hay una duda real, el candado encuentra un problema, o el proceso todavía está aprendiendo."),
  B("**Confirmar en bloque**: las tareas «listas para confirmar» (pasaron el candado y la IA no duda) se confirman con un clic, seleccionando varias. Cada una cuenta como acierto, así que la autonomía se gana más rápido."),
  B("**Aprobaciones sólo por monto o tipo** configurados. En 0 o apagado no se piden."),
  B("**Al ganar la autonomía**, lo rutinario ya no llega a la bandeja; sólo la muestra del contador y las excepciones."),
  B("**Siguiente (propuesto)**: aprender del historial (medir con los últimos meses ya registrados para arrancar con la racha avanzada) y un resumen diario en lugar de avisos sueltos."),
  H2("7.6 Nombres: asistentes, no puestos virtuales"),
  P("Para que nadie sienta que va a perder su empleo, no hay «CFO, contralor, contador ni tesorero virtual». Cada función es un **asistente** que trabaja para la persona responsable:"),
  tabla(["Asistente", "Trabaja para"], [
    ["Asistente Contable", "Contador: conciliaciones, asientos propuestos, cierre"],
    ["Asistente Fiscal", "Contador o fiscalista: auditoría de CFDI, 69-B, DIOT, KOSMOS Impuestos"],
    ["Asistente de Cuentas por Pagar", "CxP: facturas de proveedor sin captura, complementos de proveedores"],
    ["Asistente de Cobranza", "CxC: recordatorios, aplicación de cobros, complementos de pago"],
    ["Asistente de Tesorería", "Tesorero: flujo de efectivo, propuesta de pagos, layouts"],
    ["Asistente de Control Interno", "Contralor: antifraude, muestreo, bitácora"],
    ["Asistente de Gastos", "Empleados y CxP: tickets, facturas y reembolsos"],
    ["Asistente de Administración", "Gerente administrativo (en muchas empresas reporta al director de finanzas): alta y expediente de proveedores, contratos y vencimientos, seguros, activos fijos, compras de servicios, expediente de materialidad y control de gastos"],
    ["Asistente de Dirección Financiera", "Director de finanzas: preguntas en lenguaje natural sobre todo lo anterior"],
  ], [3600, 5760]),
  P("El **Asistente de Administración** agrupa los módulos 16, 17 y 18 (materialidad, alta de proveedores, contratos y activos fijos) más los vencimientos (contratos, pólizas de seguro, licencias, arrendamientos) con avisos a tiempo. Igual que los demás: propone y prepara, una persona aprueba, y gana autonomía proceso por proceso."),
  P("Mensaje comercial: **«Tu equipo deja de capturar y se dedica a decidir.»**"),
  H2("7.7 El asistente como usuario"),
  P("El motor trabaja con el permiso `KFA AGENT`: propone y prepara, pero **no aprueba, no paga y no toca datos bancarios sensibles**."),
  B("**No consume una licencia de Business Central.** Corre en la cola de proyectos con el usuario que la programó. En línea se puede usar una aplicación de Microsoft Entra (usuario de aplicación, servicio a servicio), que no consume licencia. En on-premises, un usuario de sistema existente."),
  B("**El «usuario del asistente» de la configuración es opcional e informativo**: sirve para que la bitácora diga quién hizo qué. `CreateTask` sólo crea un registro en la Bandeja KOSMOS AI; no crea usuarios."),
  B("**Los agentes de Microsoft son otra cosa**: usuarios de agente que consumen créditos de Copilot. No los necesitamos."),
);

// 8
c.push(H1("8. Agentes de Microsoft y MCP: recomendación"),
  P("Lo que pediste fue tomar en cuenta cómo lo resolvió Microsoft, no hacer todo con agentes. Esta es mi recomendación."),
  H2("8.1 Comparación"),
  tabla(["", "Agentes de Microsoft (ventas, cuentas por pagar)", "Motor de propuestas KOSMOS"], [
    ["On-premises", "**No existen**", "Sí"],
    ["IA", "Sólo la de Microsoft", "Cualquiera, incluida una local"],
    ["Costo para el cliente", "Créditos de Copilot por tarea", "Incluido en el plan o en su propia IA"],
    ["México (CFDI, complementos, 69-B, DIOT)", "No", "Sí"],
    ["Control", "Genérico", "Candado contable, autonomía medida, muestreo y bitácora"],
    ["Qué tomamos de ellos", "Usuario propio con permisos, bandeja con línea de tiempo, «necesita tu atención», instrucciones en lenguaje natural, filtro de relevancia y proveedor nuevo bloqueado hasta revisión", "Ya está incorporado"],
  ], [2400, 3480, 3480]),
  H2("8.2 Recomendación"),
  ...NL([
    "**No construir sobre los agentes de Microsoft.** Seguimos con nuestro motor: flujos deterministas en AL con llamadas puntuales a la IA para extraer y clasificar. Funciona igual en línea y on-premises, cuesta menos y se puede auditar.",
    "**Convivir, no competir.** Si un cliente en línea ya usa el agente de cuentas por pagar de Microsoft, nuestra auditoría de CFDI revisa los borradores que deja (UUID, 69-B, impuestos, complemento) antes de registrarlos.",
    "**MCP sólo para consultar (fase 3).** Un servidor MCP de KOSMOS en el servicio Go, sólo de lectura y filtrado por rol, para que la IA que el cliente ya usa consulte saldos, cuentas por cobrar y por pagar, flujo de efectivo y hallazgos. Sirve para Claude, ChatGPT, Copilot Studio o Gemini. Ése es el Asistente de Dirección Financiera. **Nunca registra ni paga por MCP.**",
    "**On-premises con MCP:** el mismo servicio Go se instala en un servidor del cliente (Licencia empresarial) y lee de las API de Business Central dentro de su red.",
    "**Si Microsoft libera su propio servidor MCP de Business Central en línea**, lo podemos usar como fuente adicional, sin depender de él.",
  ]),
);

// 9
c.push(H1("9. Aprobaciones multicanal"),
  tabla(["Canal", "Cómo llega", "Qué necesita"], [
    ["Business Central", "Bandeja de aprobaciones", "Nada (siempre disponible)"],
    ["Correo", "Desde la cuenta de la empresa: Microsoft 365, Gmail o SMTP", "Módulo de correo de Business Central"],
    ["WhatsApp", "Plantilla con botón «Revisar»", "WhatsApp Cloud API de KOSMOS y plantilla aprobada por Meta"],
    ["Telegram", "Mensaje del bot con botón", "Bot de KOSMOS; el aprobador inicia el chat"],
    ["Slack / Google Chat / Teams", "Mensaje por webhook del canal", "Webhook del cliente (con lista de dominios permitidos)"],
    ["Portal KOSMOS", "Página de aprobación", "Navegador"],
  ], [2200, 3880, 3280]),
  esp(),
  B("**Enlace personal**: sirve una sola vez y vence (72 horas por defecto, 14 días como máximo). KOSMOS sólo guarda el hash del token."),
  B("**Abrir el enlace no decide nada**: la decisión es un botón dentro de la página. Rechazar exige un comentario."),
  B("**Business Central jala las decisiones** cada 5 minutos y las vuelve a validar con sus reglas: quien solicita no aprueba y los niveles van en orden."),
  B("**Lo que nunca se aprueba fuera de Business Central**: los cambios de cuentas bancarias y lo que pase del tope configurado."),
  B("**Configuración mínima**: se registra el canal de cada aprobador. Si no hay canal, se aprueba en Business Central."),
);

// 10
c.push(H1("10. Inteligencia artificial"),
  H2("10.1 Suscripción: la IA la elige KOSMOS"),
  tabla(["Tarea", "Modelo (configurable en el servicio)"], [
    ["Leer estados de cuenta y documentos", "Claude Sonnet, esfuerzo bajo, salida estructurada"],
    ["Sugerir conciliación o clasificación", "Claude Sonnet, esfuerzo medio"],
    ["Clasificar correos y documentos (triaje)", "Claude Haiku"],
    ["Casos difíciles", "Claude Opus"],
  ], [4680, 4680]),
  esp(),
  P("El servicio usa respaldo automático del lado del servidor. El cliente no elige el modelo ni ve los tokens."),
  H2("10.2 Licencia empresarial: la IA la elige y la paga el cliente"),
  tabla(["Proveedor", "Lee PDF", "Dónde procesa", "Nota"], [
    ["Claude (directo o Microsoft Foundry)", "Sí", "EE. UU. o la región de Foundry", "Recomendado"],
    ["OpenAI", "Sí", "EE. UU.", ""],
    ["Azure OpenAI", "No (sólo sugerencias)", "Región de Azure del cliente", ""],
    ["Gemini, Grok, Mistral", "No (sólo sugerencias)", "Nube del proveedor", ""],
    ["**DeepSeek**", "No", "**China**", "**No recomendado.** A discreción del cliente, con consentimiento"],
    ["IA local (Ollama, LM Studio, vLLM)", "No", "Servidor del cliente", "La información no sale de su red"],
    ["Otra compatible con OpenAI", "No", "Según el proveedor", ""],
  ], [2700, 1700, 2200, 2760]),
  esp(),
  P("Para leer PDF con un proveedor que no los lee, el cliente puede usar Claude, OpenAI o el servicio KOSMOS sólo para esa parte."),
  H2("10.3 Política de DeepSeek"),
  B("**KOSMOS TEK no lo recomienda.** Según su propia política de privacidad, guarda y procesa la información en servidores en China."),
  B("Su uso es **a discreción y bajo responsabilidad exclusiva del cliente en todo momento** (términos, cláusula 4)."),
  B("Sólo funciona con el **consentimiento expreso de un administrador**. Queda registrado quién y cuándo en la configuración y en la bitácora, y puede retirarse en cualquier momento con efecto inmediato."),
  B("La configuración muestra un aviso permanente mientras esté seleccionado."),
  H2("10.4 Si la IA se equivoca, se niega o falla"),
  P("La tarea se queda para una persona con el motivo. Nada se registra sin pasar el candado contable. Cambiar de proveedor o de modelo regresa los procesos a «Aprendiendo»."),
);

// 11
c.push(H1("11. Catálogo de módulos"),
  P("**Estados**: Hecho (compila y tiene pruebas) · Fase 2 (siguiente) · Fase 3 (después)."),
  tabla(["#", "Módulo", "Qué hace por el usuario", "Estado"], [
    ["0", "Núcleo", "Bandeja de propuestas, candado contable, autonomía, muestreo, bitácora, permisos, términos obligatorios", "Hecho"],
    ["0", "Aprobaciones multicanal", "Correo, WhatsApp, Telegram, Slack, Google Chat, Teams, portal y Business Central", "Hecho"],
    ["0", "Multi-IA y corte por falta de pago", "Proveedores de la sección 10. Suspensión total o por módulo", "Hecho"],
    ["1", "Estados de cuenta", "Lee PDF de cualquier banco y cuenta, valida saldos y concilia. Lo que el banco tiene y Business Central no: identifica al cliente o proveedor por su factura abierta y propone el cobro o el pago; las diferencias pequeñas, como ajuste. Sólo llega al diario: nunca registra", "Hecho"],
    ["2", "Auditoría de CFDI contra Business Central", "Descarga masiva con e.Firma. Cruza ingresos, egresos, pagos y nómina contra lo registrado: IVA, IEPS, retenciones, duplicados, cancelados, 69-B, complementos faltantes, discrepancia fiscal", "Fase 2"],
    ["3", "Cuentas por pagar sin captura", "Lee XML y PDF del correo, cruza con la orden de compra y la recepción, deja la factura lista y redacta el correo al proveedor si hay diferencias. Bloquea pagos de proveedores en 69-B o sin complemento", "Hecho (empata con la recepción y deja la factura de compra lista; correo de diferencias; PDF o foto sin XML leído con IA, siempre con duda). Falta el bloqueo por 69-B, que va con la auditoría de CFDI"],
    ["4", "Cobranza y complementos de pago", "Predice quién se va a atrasar y manda recordatorios con PDF, XML y estado de cuenta. Lee comprobantes de pago, aplica el cobro y timbra el complemento. Cartera vencida", "Hecho (complementos con fecha límite del SAT; recordatorios con XML y PDF; comprobantes de pago del cliente leídos con IA y cobro en el diario). Falta adjuntar el estado de cuenta del cliente"],
    ["5", "Complementos de proveedores", "Exige el complemento al proveedor y bloquea su siguiente pago hasta que lo envíe", "Hecho"],
    ["6", "Gastos y reembolsos", "Separa una foto con varios tickets, los lee, los factura (TicketFactura por dentro), arma la hoja, aplica presupuestos y topes, hace el asiento y paga con la quincena", "Fase 2"],
    ["7", "Conexión con KOSMOS Impuestos", "Envía pólizas y CFDI. Hoja de Ayuda ISR/IVA, DIOT, contabilidad electrónica, NIF y 69-B", "Fase 2"],
    ["8", "Buzón único", "Una dirección (facturas@) que clasifica todo y lo manda a su módulo, con filtro de relevancia", "Hecho (reenvío de facturas@ al servicio KOSMOS, recogido cada 10 minutos; API y subida a mano)"],
    ["9", "Reglas en español", "El contador escribe la regla en español y se convierte en una regla fija que corre sin IA", "Fase 2"],
    ["10", "Flujo de efectivo a 13 semanas y propuesta de pagos", "Cobros probables, pagos, nómina e impuestos. Propone qué pagar y genera el layout bancario (con contraseña)", "Fase 3"],
    ["11", "Antifraude", "Cambio de CLABE por correo, pagos duplicados, proveedor fantasma, compras partidas, prueba de Benford", "Fase 3"],
    ["12", "Cierre mensual", "Tipo de cambio de Banxico, revaluación, provisiones, depreciación, balanza previa y lista de pendientes", "Fase 3"],
    ["13", "Pedidos de venta desde correo o WhatsApp", "La orden de compra en PDF del cliente se convierte en pedido", "Fase 3"],
    ["14", "Asistente de Dirección Financiera (MCP)", "Preguntas en lenguaje natural desde Business Central, WhatsApp, Slack, Google Chat, Teams o la IA del cliente. Sólo lectura", "Fase 3"],
    ["15", "Compras e inventario predictivo", "Rotación, temporada (Buen Fin, diciembre) y tiempos reales de cada proveedor. Sugiere órdenes de compra", "Fase 3"],
    ["16", "Simulador de revisión del SAT y expediente de materialidad", "Discrepancia fiscal, deducciones sin pago y defensa ante el 69-B", "Fase 3"],
    ["17", "Alta de proveedores", "Constancia de situación fiscal, opinión 32-D y titularidad de la CLABE. El proveedor queda bloqueado hasta revisión", "Fase 3"],
    ["18", "Más módulos", "Comercio exterior y pedimentos, activos fijos desde CFDI, intercompañías, contratos, reporte para el consejo, vigilancia del DOF y la reforma 2027", "Fase 3"],
  ], [500, 2400, 5060, 1400]),
);

// 12
c.push(H1("12. Términos y condiciones obligatorios"),
  H2("12.1 Cómo funciona (ya construido)"),
  B("La **primera vez** que una persona abre cualquier página de KOSMOS Fiscal AI MX, ve los términos completos. Sin marcar «Leí y acepto» no se activa «Aceptar y continuar». Con «No acepto» **no puede continuar**: la página se cierra con un mensaje claro."),
  B("**Aceptación por persona y versión.** Si cambian los términos (versión nueva), todos los vuelven a aceptar."),
  B("**Evidencia** en `KFA Terms Acceptance` (sólo inserción): usuario, nombre, fecha y hora, empresa, edición y huella SHA-256 del texto exacto que leyó. También va a la bitácora."),
  B("En la Suscripción, la aceptación también se registra en el servicio con la IP. El servicio **bloquea todos los módulos del cliente** (403 `TERMINOS_PENDIENTES`) hasta que alguien acepte la versión mínima vigente (`KOSMOS_TERMINOS_MINIMA`)."),
  B("Los procesos sin pantalla (cola de proyectos, API) no corren si nadie del cliente ha aceptado."),
  B("El texto está en `bc-extension/app/recursos/terminos-es-MX.txt` (versión 2026-12)."),
  H2("12.2 Contenido"),
  tabla(["Cláusula", "Resumen"], [
    ["1. Qué es", "Extensión de Business Central con IA que propone; definiciones"],
    ["2. La IA propone; tu equipo decide", "La IA puede equivocarse. No sustituye al contador, contralor, tesorero ni abogado. La autonomía la activa el cliente bajo su responsabilidad"],
    ["3. Proveedor de IA", "En la Suscripción, KOSMOS la administra. En la Licencia empresarial, el cliente la elige y la paga, y aplican los términos de ese proveedor"],
    ["4. DeepSeek", "No recomendado. A discreción y bajo responsabilidad del cliente en todo momento. Consentimiento revocable"],
    ["5. Datos y privacidad", "No guardamos documentos (salvo el buzón de facturas@, si la empresa lo activa: cifrado y 7 días como máximo). Transferencia a proveedores de IA fuera de México. KOSMOS es encargado. Custodia de la e.Firma"],
    ["6. Aprobaciones fuera de Business Central", "Enlaces personales. Las cuentas bancarias nunca se aprueban fuera"],
    ["7. Licencia y propiedad intelectual", "No se entrega el código ni el .app. Prohibida la ingeniería inversa"],
    ["8. Pago y suspensión", "Las cuotas no se acumulan. La suspensión no borra datos"],
    ["9. Mantenimiento", "Sin mantenimiento no se garantiza compatibilidad"],
    ["10. Responsabilidad", "Tope: lo pagado en 12 meses. No cubre multas ni recargos de decisiones del cliente"],
    ["11. Cambios", "Aviso con 30 días. Cada versión nueva se acepta de nuevo"],
    ["12. Ley aplicable", "Leyes de México y tribunales de la Ciudad de México"],
  ], [3000, 6360]),
  Nota("**Pendiente**: que un abogado revise el texto antes de vender, en especial la transferencia internacional de datos, la ley de protección de datos personales vigente y el contrato de la Licencia empresarial. El aviso de privacidad debe enlazarse desde el texto."),
);

// 13
c.push(H1("13. Seguridad y cumplimiento"),
  B("**Secretos** (llaves de IA, licencia, e.Firma, contraseñas): en IsolatedStorage cifrado, `[NonDebuggable]` y `SecretText`. Nunca en el código ni en el repositorio."),
  B("**Bitácora** de sólo inserción encadenada por SHA-256. Las tareas del agente y las aceptaciones de términos no se borran."),
  B("**Datos bancarios sensibles**: sólo con `KFA BANK SENSITIVE` o con una solicitud de cambio aprobada. En la bitácora van sólo los últimos 4 dígitos."),
  B("**Privacidad en la Suscripción**: el servicio procesa en memoria y no guarda PDF, XML, e.Firma ni movimientos. Los registros nunca incluyen contenido (hay una prueba que lo verifica). Única excepción, si la empresa la activa: el buzón de facturas@ guarda los adjuntos cifrados con AES-256-GCM hasta que Business Central los recoge y los borra a los 7 días aunque nadie los recoja."),
  B("**HTTP del servicio**: CSP estricta, HSTS, `nosniff`, cuerpo de 1 MB como máximo (28 MB en lectura de PDF), JSON estricto y errores con la forma `{\"error\":{codigo,mensaje,detalles}}`."),
  B("**Webhooks**: sólo dominios permitidos (anti-SSRF). Los errores nunca muestran tokens de los bots."),
  H2("Protección del código, siendo honestos"),
  P("El archivo .app de Business Central **siempre trae las fuentes dentro**, y eso lo verificamos al compilar. `resourceExposurePolicy` impide depurarlo y descargarlo **desde Business Central**, pero quien tenga el .app en la mano lo puede abrir."),
  P("Por eso:"),
  B("**El cliente nunca recibe el .app.** Lo instala KOSMOS."),
  B("**En la Suscripción**, lo más valioso (prompts, esquemas, IA y relevo) vive en el servicio Go."),
  B("**En la Licencia empresarial on-premises** no hay protección técnica perfecta. La defensa es el contrato, una llave de licencia firmada por cliente (pendiente) y que el valor mejora con el mantenimiento."),
);

// 14
c.push(H1("14. Roles y permisos"),
  tabla(["Permiso", "Para quién", "Qué puede"], [
    ["KFA VIEW", "Consulta y auditoría", "Ver todo; no cambia nada. Incluye los términos"],
    ["KFA ANALYST", "Contador o analista", "Subir documentos, revisar, confirmar y corregir propuestas"],
    ["KFA APPROVER", "Contralor o gerente", "Aprobar por nivel y monto"],
    ["KFA BANK SENSITIVE", "Tesorería (muy pocos)", "Cambiar cuentas y CLABE propias y de proveedores"],
    ["KFA ADMIN", "Administrador", "Configuración, autonomía, cuentas protegidas y canales"],
    ["KFA AGENT", "Usuario del agente", "Proponer y preparar. No aprueba, no paga y no toca datos sensibles"],
    ["KFA INTEGRATION", "KOSMOS Gastos, Nómina e Impuestos", "Publicar movimientos esperados por API"],
  ], [2200, 2600, 4560]),
  esp(),
  P("Segregación de funciones: quien solicita no aprueba; nadie aprueba dos niveles de la misma solicitud; quien aprueba no paga; quien arma un lote no lo autoriza."),
);

// 15
c.push(H1("15. Configuración simple por defecto"),
  P("Todo se carga al instalar, al actualizar y con el botón «Cargar configuración inicial». Nunca pisa lo que el cliente cambió."),
  tabla(["Qué", "Valor de fábrica"], [
    ["Bancos de México y reglas de conceptos", "Catálogo completo"],
    ["Umbrales", "Lectura 95 %, automático 90 %, sugerencia 60 %, importe máximo $50,000"],
    ["Niveles de aprobación", "Por tipo y monto. En 0 o apagado no se exigen"],
    ["Autonomía por proceso", "Todo en «Aprendiendo», con las rachas y topes de la sección 7.4"],
    ["Cuentas protegidas", "Desde los grupos contables: bancos, clientes, proveedores, empleados e IVA"],
    ["Cola de aprobaciones", "Cada 5 minutos"],
    ["Aprobación remota", "Encendida, enlaces de 72 horas, sin tope de importe salvo que se configure"],
    ["Diario", "`KFA-BANCOS`"],
  ], [3600, 5760]),
);

// 16
c.push(H1("16. Hoja de ruta"),
  tabla(["Fase", "Contenido", "Estado"], [
    ["1", "Estados de cuenta, núcleo de propuestas, aprobaciones multicanal, multi-IA, corte por falta de pago, términos obligatorios", "Hecho (falta prueba en Business Central real)"],
    ["2a", "Estados de cuenta conectados al motor: depósitos sin capturar, diferencias y asientos", "Hecho"],
    ["2b", "Auditoría de CFDI y descarga masiva con e.Firma", "Siguiente"],
    ["2c", "Cobranza y complementos (clientes y proveedores)", "Hecho"],
    ["2d", "Cuentas por pagar sin captura y buzón único", "Hecho"],
    ["2e", "Gastos y reembolsos con hojas de varios tickets", "Siguiente"],
    ["2f", "Conexión con KOSMOS Impuestos. Reglas en español", "Siguiente"],
    ["3", "Flujo de efectivo, antifraude, cierre, pedidos, Asistente de Dirección Financiera con MCP, compras, simulador del SAT, alta de proveedores y demás", "Después"],
  ], [900, 6060, 2400]),
  esp(),
  P("Antes de vender autonomía: **piloto de 60 días con 2 o 3 clientes en modo «Aprendiendo»** para medir la exactitud real de cada proceso."),
);

// 17
c.push(H1("17. Riesgos y cómo los cubrimos"),
  tabla(["Riesgo", "Mitigación"], [
    ["La IA propone un asiento incorrecto", "La IA no calcula. Candado contable, autonomía ganada, muestreo con reversión, cuentas protegidas"],
    ["El cliente culpa al sistema por una multa", "Términos aceptados por persona, bitácora, revisión humana y tope de responsabilidad"],
    ["Copia del código on-premises", "No entregar el .app, contrato, llave de licencia firmada, valor en el mantenimiento"],
    ["Microsoft cambia Business Central", "Compilamos contra la versión mínima y la última en cada cambio. Mantenimiento"],
    ["Un proveedor de IA sube precios o cambia de modelo", "Multi-IA. En la Suscripción, rutas por tarea con modelos configurables. Margen holgado"],
    ["Datos en jurisdicciones de riesgo", "DeepSeek no recomendado, con consentimiento. IA local disponible"],
    ["Falta de pago", "Corte por módulo o total desde el servicio, sin tocar datos"],
    ["Enlaces de aprobación reenviados", "Un solo uso, vencimiento, decisión con botón y validación de nuevo en Business Central"],
  ], [3400, 5960]),
);

// 18
c.push(H1("18. Sugerencias"),
  ...NL([
    "Llamar al motor **«Bandeja KOSMOS AI»** frente al cliente, no «agente», para no confundirlo con los agentes de Microsoft y sus créditos.",
    "**Tablero de exactitud** por proceso y por mes (aciertos, correcciones, ahorro en horas). Es el mejor argumento de venta y la base para ampliar la autonomía.",
    "**Validación con un despacho contable** reconocido («reglas revisadas por contadores»).",
    "**Servicio en Azure México Central** para decir «el servicio está en México» (la IA puede procesar fuera; está en los términos).",
    "**Llave de licencia firmada** por tenant y empresa también en la Licencia empresarial, con vencimiento ligado al mantenimiento (sólo avisa; no apaga la contabilidad).",
    "Evaluar **AppSource** para la Suscripción cuando el producto esté estable. Requiere rango de IDs propio y validación de Microsoft.",
    "Un **plan de entrada** sólo con estados de cuenta y CFDI para que los despachos lo revendan.",
    "Pasar el servicio de archivos JSON a **PostgreSQL con RLS** por tenant cuando haya más de 20 clientes.",
  ]),
);

// 19
c.push(H1("19. Pendientes de decisión"),
  ...NL([
    "Precios de la Licencia empresarial: ¿propuesta recomendada ($290,000 / $490,000 / $890,000) o la anterior?",
    "¿El primer año de mantenimiento se vende junto con la licencia?",
    "Revisión de los términos y del contrato por un abogado.",
    "Configurar la aplicación de Microsoft Entra del sandbox en línea (guía en docs/business-central/GUIA-CONTENEDOR-Y-SANDBOX.md). Las pruebas AL y las capturas reales ya corren en el contenedor.",
  ]),
);

// 20
c.push(H1("20. Glosario"),
  tabla(["Término", "Significado"], [
    ["Candado contable", "Revisiones fijas (sin IA) que todo asiento propuesto debe pasar"],
    ["Autonomía ganada", "Permiso de un proceso para ejecutar solo, obtenido con una racha de aciertos medidos"],
    ["Muestreo", "Porcentaje de lo automático que revisa una persona"],
    ["Huella de IA", "Proveedor y modelo. Si cambia, los procesos vuelven a aprender"],
    ["Relevo de aprobaciones", "Servicio de KOSMOS que manda enlaces de un solo uso y guarda las decisiones para que Business Central las recoja"],
    ["MCP", "Model Context Protocol: estándar para que una IA consulte herramientas o datos"],
    ["Suscripción / Licencia empresarial", "Nombres comerciales. En el código: Lite / Completa"],
  ], [2800, 6560]),
);

// Anexo
c.push(H1("Anexo A. Datos técnicos"),
  H2("Rutas del servicio"),
  tabla(["Ruta", "Uso"], [
    ["POST /v1/estados-cuenta/leer", "Leer un PDF (módulo bancos)"],
    ["POST /v1/conciliacion/sugerir", "Sugerir candidato (módulo bancos)"],
    ["POST /v1/asistente/preguntar", "Respuesta de Kosmo con IA (sólo conteos agregados, nunca datos de la empresa)"],
    ["GET /salud", "Salud del servicio"],
    ["GET /v1/uso · GET /v1/licencia", "Consumo y licencia"],
    ["GET /v1/terminos · POST /v1/terminos/aceptar", "Estado y evidencia de aceptación de términos"],
    ["POST /v1/aprobaciones (+ decisiones, confirmar, cancelar)", "Relevo de aprobaciones"],
    ["GET/POST /a/{token}", "Página de aprobación (GET no decide)"],
    ["POST /v1/correo/entrante/{secreto}", "Webhook del proveedor de correo entrante (Postmark, Mailgun, SendGrid)"],
    ["POST /v1/buzon/direccion · pendientes · confirmar", "Dirección de reenvío de la empresa; Business Central recoge y confirma los adjuntos"],
    ["POST /v1/documentos/leer", "Lee con IA un PDF o foto sin XML: factura o comprobante de pago"],
  ], [4600, 4760]),
  H2("Variables del servicio"),
  tabla(["Variable", "Uso"], [
    ["ANTHROPIC_API_KEY", "Llave de KOSMOS en Anthropic (nunca se entrega)"],
    ["KOSMOS_LICENCIAS / KOSMOS_USO", "Licencias (se recargan cada minuto) y consumo"],
    ["KOSMOS_URL_PUBLICA / KOSMOS_APROBACIONES", "Base de los enlaces y archivo del relevo (se purga a los 30 días)"],
    ["KOSMOS_BUZON_LLAVE / _DIR / _DOMINIO / _SECRETO", "Buzón por correo: llave AES-256, carpeta, dominio de las direcciones y secreto del webhook (los adjuntos se borran al recogerlos o a los 7 días)"],
    ["KOSMOS_TELEGRAM_TOKEN · KOSMOS_WHATSAPP_*", "Canales"],
    ["KOSMOS_TERMINOS / KOSMOS_TERMINOS_MINIMA", "Evidencia de términos y versión mínima (2026-12)"],
    ["KOSMOS_MODELO_LECTURA, _SUGERENCIA, _TRIAJE, _EXCEPCION", "Modelos por tarea"],
  ], [4600, 4760]),
  H2("Objetos de Business Central"),
  P("Prefijo KFA, rango 50500–50599, BC 21 o superior (runtime 10), en línea y on-premises. Versión actual de la extensión: 1.1.0.0. Archivos: `KOSMOS TEK_KOSMOS Fiscal AI MX_Empresarial_<versión>.app` y `…_Suscripcion_<versión>.app`."),

  H2("Pruebas AL (app de pruebas)"),
  P("`bc-extension/test/`: 11 codeunits y 67 pruebas (candado contable, autonomía, Bandeja KOSMOS AI y confirmación en bloque, conciliación conectada a la bandeja, depósitos y cargos sin capturar y diferencias, cobranza y complementos de pago, cuentas por pagar y buzón único, buzón por correo con lectura con IA y comprobantes de pago, términos y Kosmo). Compilan sin advertencias; se ejecutan en un contenedor de Business Central (CI) o en un sandbox."),
);

// Anexo B: maquetas
{
  const dir = path.join(__dirname, "..", "..", "docs", "business-central", "maquetas");
  const pantallas = [
    ["fai-09-proceso", "Recorrido de una propuesta"],
    ["fai-01-bandeja", "Bandeja KOSMOS AI con «Confirmar las listas seleccionadas»"],
    ["fai-02-linea-de-tiempo", "Línea de tiempo de una tarea"],
    ["fai-03-terminos", "Términos y condiciones al primer uso"],
    ["fai-04-autonomia", "Autonomía del asistente"],
    ["fai-05-configuracion", "Configuración"],
    ["fai-06-deepseek", "Aviso y consentimiento de DeepSeek"],
    ["fai-07-estado-de-cuenta", "Estado de cuenta leído con IA"],
    ["fai-08-canales", "Canales de los aprobadores"],
  ].filter(([n]) => fs.existsSync(path.join(dir, n + ".png")));
  if (pantallas.length) {
    c.push(H1("Anexo B. Maquetas de Business Central"),
      P("**Simulaciones**, no capturas reales: se generan con `node tools/bc/maquetas.js` a partir de los captions y acciones del código AL, con datos de ejemplo. Se reemplazan por capturas reales cuando haya sandbox o contenedor."));
    for (const [n, titulo] of pantallas) {
      const png = fs.readFileSync(path.join(dir, n + ".png"));
      const w = png.readUInt32BE(16), h = png.readUInt32BE(20);
      const ancho = 620, alto = Math.round((h / w) * ancho);
      c.push(H3(titulo), new Paragraph({ children: [new ImageRun({ type: "png", data: png, transformation: { width: ancho, height: Math.min(alto, 820) } })], spacing: { after: 200 } }));
    }
  }
}

// Anexo C: diagramas (fuentes en tools/diagramas/fuentes, se generan con tools/diagramas/render.js)
{
  const dir = path.join(__dirname, "..", "..", "docs", "diagramas");
  const diagramas = [
    ["s1-sistema", "Diagrama del sistema"],
    ["s2-modulos", "Módulos y estado"],
    ["i1-conciliacion", "Interacción: conciliación bancaria con la Bandeja KOSMOS AI"],
    ["i2-aprobacion", "Interacción: aprobación fuera de Business Central"],
    ["i3-asistente", "Interacción: Kosmo, el asistente dentro de Business Central"],
  ].filter(([n]) => fs.existsSync(path.join(dir, n + ".png")));
  if (diagramas.length) {
    c.push(H1("Anexo C. Diagramas del sistema y de interacción"));
    for (const [n, titulo] of diagramas) {
      const png = fs.readFileSync(path.join(dir, n + ".png"));
      const w = png.readUInt32BE(16), h = png.readUInt32BE(20);
      const ancho = 620, alto = Math.round((h / w) * ancho);
      const escala = alto > 820 ? 820 / alto : 1;
      c.push(H3(titulo), new Paragraph({ children: [new ImageRun({ type: "png", data: png, transformation: { width: Math.round(ancho * escala), height: Math.round(alto * escala) } })], spacing: { after: 200 } }));
    }
  }
}

// ---------- documento ----------
const doc = new Document({
  creator: "KOSMOS TEK", features: { updateFields: true }, title: "KOSMOS Fiscal AI MX · Diseño de la solución",
  styles: {
    default: { document: { run: { font: FUENTE, size: 21 } } },
    paragraphStyles: [
      { id: "Heading1", name: "Heading 1", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FUENTE, size: 32, bold: true, color: AZUL },
        paragraph: { spacing: { before: 240, after: 160 }, keepNext: true, outlineLevel: 0 } },
      { id: "Heading2", name: "Heading 2", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FUENTE, size: 25, bold: true, color: NOCHE },
        paragraph: { spacing: { before: 240, after: 100 }, keepNext: true, outlineLevel: 1 } },
      { id: "Heading3", name: "Heading 3", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FUENTE, size: 22, bold: true, color: ORO },
        paragraph: { spacing: { before: 180, after: 80 }, keepNext: true, outlineLevel: 2 } },
    ],
  },
  numbering: {
    config: [
      { reference: "vinetas", levels: [
        { level: 0, format: LevelFormat.BULLET, text: "•", alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 360, hanging: 240 } } } },
        { level: 1, format: LevelFormat.BULLET, text: "–", alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 720, hanging: 240 } } } },
      ] },
      ...["num", ...numeradas].map((reference) => ({ reference, levels: [
        { level: 0, format: LevelFormat.DECIMAL, text: "%1.", alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 360, hanging: 300 } } } },
      ] })),
    ],
  },
  sections: [{
    properties: { page: { size: { width: 12240, height: 15840 }, margin: { top: 1440, bottom: 1440, left: 1440, right: 1440 } }, titlePage: true },
    headers: { default: new Header({ children: [new Paragraph({ alignment: AlignmentType.RIGHT,
      children: [t("KOSMOS Fiscal AI MX · Diseño de la solución · Interno", { size: 16, color: GRIS })] })] }) },
    footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER,
      border: { top: { style: BorderStyle.SINGLE, size: 4, color: LINEA, space: 4 } },
      children: [t("Parte de KOSMOS TEK Software Grupo · página ", { size: 16, color: GRIS }), new TextRun({ children: [PageNumber.CURRENT], font: FUENTE, size: 16, color: GRIS })] })] }) },
    children: c,
  }],
});

Packer.toBuffer(doc).then((buf) => { fs.writeFileSync(SALIDA, buf); console.log("✓ " + SALIDA); });

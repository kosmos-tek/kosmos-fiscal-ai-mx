// Maquetas (simulación) de KOSMOS Fiscal AI MX dentro de Business Central.
// Usan los mismos captions, campos, acciones y vistas que el código AL (bc-extension/app/src) con datos de ejemplo.
// Cada imagen lleva la marca «MAQUETA»: no son capturas de Business Central.
// Uso: node tools/bc/maquetas.js docs/business-central/maquetas
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");
const RAIZ = path.join(__dirname, "..", "..");
const OUT = process.argv[2] || path.join(RAIZ, "docs", "business-central", "maquetas");
const isotipo = fs.readFileSync(path.join(RAIZ, "brand", "kosmos-isotipo.svg"), "utf8");
const terminos = fs.readFileSync(path.join(RAIZ, "bc-extension", "recursos", "terminos-es-MX.txt"), "utf8");
const esc = (s) => String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;");

const css = `
*{box-sizing:border-box} body{margin:0;font:13px/1.35 "Segoe UI","Inter",system-ui,sans-serif;color:#201f1e;background:#f3f2f1}
.maq{background:#fff4ce;color:#5c4400;border-bottom:1px solid #e8d28a;padding:6px 16px;font-size:12px;display:flex;gap:10px;align-items:center}
.maq b{letter-spacing:.08em}
.bar{height:44px;background:#00203f;color:#fff;display:flex;align-items:center;gap:14px;padding:0 16px;font-size:14px}
.bar .app{font-weight:600}.bar .co{opacity:.85}.bar .sp{flex:1}.bar .ico{width:26px;height:26px;border-radius:50%;background:#3c6e9f;display:grid;place-items:center;font-size:11px}
.nav{background:#fff;border-bottom:1px solid #e1dfdd;padding:0 16px;height:38px;display:flex;align-items:center;gap:20px;color:#605e5c}
.nav b{color:#201f1e}
.page{margin:14px 18px;background:#fff;border:1px solid #e1dfdd;border-radius:6px;min-height:calc(100vh - 160px);display:flex;flex-direction:column}
.ph{padding:14px 18px 6px;display:flex;align-items:baseline;gap:12px}.ph h1{font-size:20px;font-weight:600;margin:0}.ph .sub{color:#605e5c}
.acts{display:flex;gap:2px;padding:4px 12px 8px;border-bottom:1px solid #edebe9;flex-wrap:wrap;align-items:center}
.acts .tab{padding:6px 10px;color:#323130;border-bottom:2px solid transparent;font-weight:600}
.acts .tab.on{border-color:#0f6cbd}
.acts .a{display:inline-flex;align-items:center;gap:6px;padding:6px 10px;border-radius:4px;color:#323130}
.acts .a i{width:16px;height:16px;border-radius:3px;background:#0f6cbd;opacity:.85;display:inline-block}
.acts .a.k i{background:#8a6d00}
.acts .sep{width:1px;height:20px;background:#e1dfdd;margin:0 6px}
.body{display:flex;flex:1;min-height:0}
.main{flex:1;min-width:0;padding:8px 18px 18px;overflow:hidden}
.fact{width:290px;border-left:1px solid #edebe9;padding:12px 16px;background:#faf9f8}
.fact h4{margin:4px 0 10px;font-size:13px}
.fact .r{display:flex;justify-content:space-between;padding:4px 0;border-bottom:1px dashed #e1dfdd}
table{width:100%;border-collapse:collapse}
th{font-weight:600;text-align:left;color:#605e5c;font-size:12px;padding:7px 8px;border-bottom:1px solid #e1dfdd;white-space:nowrap}
td{padding:7px 8px;border-bottom:1px solid #f3f2f1;white-space:nowrap;max-width:300px;overflow:hidden;text-overflow:ellipsis}
tr.sel td{background:#eff6fc}
td.n,th.n{text-align:right;font-variant-numeric:tabular-nums}
.mono{font-family:"JetBrains Mono",Consolas,monospace;font-size:12px}
.fav{color:#107c10;font-weight:600}.unf{color:#a4262c;font-weight:600}.strong{color:#0f6cbd;font-weight:600}.amb{color:#8a6d00;font-weight:600}.att{color:#a4262c;font-style:italic}
.fasttab{margin:10px 0 0;border-top:1px solid #edebe9;padding-top:8px}
.fasttab h3{font-size:14px;margin:0 0 8px;font-weight:600}
.grid{display:grid;grid-template-columns:1fr 1fr;gap:4px 40px}
.f{display:flex;align-items:center;gap:10px;min-height:30px;border-bottom:1px solid #f3f2f1}
.f label{width:46%;color:#323130}.f span{flex:1}.f .in{border:1px solid #c8c6c4;border-radius:2px;padding:4px 8px;background:#fff;min-height:26px;flex:1}
.f .mand label::after{content:" *";color:#a4262c}
.chk{display:inline-block;width:16px;height:16px;border:1px solid #605e5c;border-radius:2px;text-align:center;line-height:14px;font-size:12px}
.chk.on{background:#0f6cbd;border-color:#0f6cbd;color:#fff}
.cues{display:flex;gap:12px;flex-wrap:wrap}
.cue{width:150px;height:110px;background:#0f6cbd;color:#fff;border-radius:4px;padding:10px 12px;display:flex;flex-direction:column;justify-content:space-between}
.cue .v{font-size:34px;font-weight:300}.cue.unf{background:#a4262c}.cue.fav{background:#107c10}.cue.neu{background:#605e5c}
.cue .t{font-size:12px;line-height:1.2}
.part{border:1px solid #edebe9;border-radius:6px;padding:12px 14px;margin-bottom:14px;background:#fff}
.part h2{font-size:15px;margin:0 0 10px;font-weight:600}
.ok-msg{background:#dff6dd;border:1px solid #9fd89f;padding:8px 12px;border-radius:4px;margin:8px 0}
.err-msg{background:#fde7e9;border:1px solid #f1bbbc;padding:8px 12px;border-radius:4px;margin:8px 0;color:#a4262c}
.wiz{width:720px;margin:30px auto;background:#fff;border:1px solid #e1dfdd;border-radius:8px;box-shadow:0 8px 30px rgba(0,0,0,.12)}
.wiz .hd{padding:18px 22px;border-bottom:1px solid #edebe9;display:flex;gap:12px;align-items:center}
.wiz .hd svg{width:42px;height:42px}
.wiz .bd{padding:16px 22px}.wiz .ft{display:flex;justify-content:flex-end;gap:8px;padding:12px 22px;border-top:1px solid #edebe9}
.btn{padding:6px 18px;border:1px solid #8a8886;border-radius:2px;background:#fff}.btn.pri{background:#0f6cbd;border-color:#0f6cbd;color:#fff}
.steps{display:flex;gap:6px;margin:0 0 12px}.steps span{flex:1;height:4px;background:#e1dfdd;border-radius:2px}.steps span.on{background:#0f6cbd}
.pie{color:#8a8886;font-size:11px;text-align:center;padding:6px}
.pie svg{width:12px;height:12px;vertical-align:-2px}
.dim{color:#605e5c}
.tl{list-style:none;margin:0;padding:0 0 0 8px;border-left:2px solid #e1dfdd}.tl li{position:relative;padding:6px 0 10px 18px}.tl li::before{content:"";position:absolute;left:-7px;top:10px;width:12px;height:12px;border-radius:50%;background:#0f6cbd}.tl li.h::before{background:#107c10}.tl li.a::before{background:#a4262c}.tl li.c::before{background:#8a6d00}.tl .when{color:#8a8886;font-size:11px}
.warn{background:#fde7e9;border:1px solid #f1bbbc;color:#a4262c;padding:8px 12px;border-radius:4px;margin:6px 0}
.terms{height:330px;overflow:hidden;border:1px solid #e1dfdd;border-radius:4px;padding:10px 14px;background:#faf9f8;white-space:pre-wrap;font-size:12px}
.bar2{height:8px;background:#edebe9;border-radius:4px;overflow:hidden;width:120px;display:inline-block;vertical-align:middle}.bar2 span{display:block;height:100%;background:#0f6cbd}
.flow{display:flex;gap:10px;align-items:stretch;padding:20px 18px;flex-wrap:wrap}.flow .s{flex:1;min-width:150px;border:1px solid #e1dfdd;border-radius:8px;padding:12px;background:#fff}.flow .s b{display:block;margin-bottom:6px;color:#0f6cbd}.flow .ar{align-self:center;color:#8a8886;font-size:20px}.flow .s.p{border-color:#107c10}.flow .s.p b{color:#107c10}.flow .s.g{border-color:#8a6d00}.flow .s.g b{color:#8a6d00}
`;

const marco = (nav, contenido, { co = "CRONUS · Orbital Logística, S.A. de C.V." } = {}) => `<!doctype html><html lang="es"><head><meta charset="utf-8"><style>${css}</style></head><body>
<div class="maq"><b>MAQUETA</b> Simulación generada a partir del código AL de «KOSMOS Fiscal AI MX» con datos de ejemplo. No es una captura de Business Central.</div>
<div class="bar"><span class="app">Dynamics 365 Business Central</span><span class="co">${esc(co)}</span><span class="sp"></span><span class="ico">🔍</span><span class="ico">⚙</span><span class="ico">AL</span></div>
<div class="nav">${nav}</div>
${contenido}
<div class="pie">${isotipo.replace("<svg", '<svg width="12" height="12"')} KOSMOS Fiscal AI MX · Parte de KOSMOS TEK Software Grupo</div>
</body></html>`;
const acciones = (tabs, items) => `<div class="acts">${tabs.map((t, i) => `<span class="tab ${i === 0 ? "on" : ""}">${t}</span>`).join("")}<span class="sep"></span>${items.map((a) => a === "|" ? '<span class="sep"></span>' : `<span class="a"><i></i>${a}</span>`).join("")}</div>`;
const campo = (l, v, o = {}) => `<div class="f ${o.mand ? "mand" : ""}"><label>${l}</label>${o.input ? `<span class="in">${v}</span>` : `<span>${v}</span>`}</div>`;
const chk = (on) => `<span class="chk ${on ? "on" : ""}">${on ? "✓" : ""}</span>`;
const p = {};

// ---------- datos de ejemplo ----------
const tareas = [
  [1052, "Estados de cuenta", "Necesita tu atención", "unf", "Conciliar depósito BBVA $54,321.84 con factura A-5521", "54,321.84", 97, true, "El asistente está aprendiendo este proceso (86 de 100 aciertos seguidos).", "Claude Sonnet"],
  [1051, "Estados de cuenta", "Necesita tu atención", "unf", "Comisión bancaria Santander a 6010-03 Comisiones", "348.00", 98, true, "El asistente está aprendiendo este proceso (85 de 100 aciertos seguidos).", "Claude Sonnet"],
  [1050, "Cuentas por pagar", "Necesita tu atención", "unf", "Factura Aceros del Norte F-2291 contra OC-1043", "187,432.50", 74, false, "La cantidad recibida (180 pzas.) no coincide con la factura (200 pzas.).", "Claude Sonnet"],
  [1049, "Auditoría CFDI", "Necesita tu atención", "unf", "CFDI de Servicios Grafitec en lista 69-B (presunto)", "23,200.00", 99, false, "El RFC del proveedor aparece en la lista 69-B del SAT. Revisa con tu contador.", "Claude Haiku"],
  [1048, "Estados de cuenta", "Hecha por el asistente", "fav", "Cobro Distribuidora Lumen aplicado a FV-10422", "12,760.00", 99, false, "", "Claude Sonnet"],
  [1047, "Cobranza", "Esperando aprobación", "amb", "Recordatorio con estado de cuenta a Comercial Tauro (45 días)", "96,580.00", 93, false, "Requiere aprobación de CxC por monto.", "Claude Haiku"],
  [1046, "Complementos de pago", "Hecha", "strong", "Complemento de pago de Comercial Tauro aplicado a FV-10398", "58,000.00", 96, false, "", "Claude Sonnet"],
];

// 01 Bandeja KOSMOS AI
p["fai-01-bandeja"] = marco("Inicio › <b>Bandeja KOSMOS AI</b>", `<div class="page">
<div class="ph"><h1>Bandeja KOSMOS AI</h1><span class="sub">Sólo excepciones: confirma, corrige, rechaza o dale una instrucción</span></div>
${acciones(["Todas", "Necesitan tu atención", "Listas para confirmar", "Muestreo pendiente", "Hechas por el asistente"], ["Confirmar", "Confirmar las listas seleccionadas", "Corregir", "Rechazar", "Dar instrucción", "|", "Muestreo: correcta", "Muestreo: incorrecta", "Línea de tiempo"])}
<div class="body"><div class="main"><table><thead><tr><th>N.º</th><th>Proceso</th><th>Estado</th><th>Qué propone el asistente</th><th class="n">Importe</th><th class="n">Certeza %</th><th>Lista para confirmar</th><th>Por qué necesita a una persona</th><th>Modelo</th></tr></thead><tbody>
${tareas.map((t, i) => `<tr class="${i < 2 ? "sel" : ""}"><td>${t[0]}</td><td>${t[1]}</td><td class="${t[3]}">${t[2]}</td><td>${t[4]}</td><td class="n">${t[5]}</td><td class="n">${t[6]}</td><td>${chk(t[7])}</td><td class="att">${t[8]}</td><td>${t[9]}</td></tr>`).join("")}
</tbody></table>
<div class="ok-msg">Confirmadas: 2. Se quedaron para revisar una por una: 0.</div></div>
<div class="fact"><h4>Autonomía de este mes</h4>
<div class="r"><span>Estados de cuenta</span><span class="amb">Aprendiendo 86/100</span></div>
<div class="r"><span>Cobranza</span><span class="fav">Automático</span></div>
<div class="r"><span>Auditoría CFDI</span><span class="amb">Aprendiendo 140/200</span></div>
<div class="r"><span>Cuentas por pagar</span><span class="amb">Aprendiendo 37/200</span></div>
<div class="r"><span>Complementos de pago</span><span class="fav">Automático</span></div>
<h4 style="margin-top:16px">Hoy</h4>
<div class="r"><span>Hechas solas</span><span class="num">214</span></div>
<div class="r"><span>Te necesitan</span><span class="num unf">4</span></div>
<div class="r"><span>Horas ahorradas (estimado)</span><span class="num fav">11.6</span></div></div></div></div>`);

// 02 Línea de tiempo
p["fai-02-linea-de-tiempo"] = marco("Bandeja KOSMOS AI › <b>Línea de tiempo · tarea 1050</b>", `<div class="page">
<div class="ph"><h1>Factura Aceros del Norte F-2291 contra OC-1043</h1><span class="sub">Cuentas por pagar · $187,432.50 · certeza 74 %</span></div>
${acciones(["Tarea"], ["Corregir", "Rechazar", "Dar instrucción"])}
<div class="body"><div class="main"><ul class="tl">
<li><b>El asistente creó la tarea (certeza 74 %).</b><div class="when">17 nov 2026, 09:12 · Acción del asistente</div>Leyó el XML (UUID <span class="mono">5F2A…C91E</span>) y el PDF del correo facturas@.</li>
<li><b>Validó el CFDI con el SAT: vigente.</b><div class="when">09:12 · Revisión</div></li>
<li><b>Proveedor fuera de la lista 69-B.</b><div class="when">09:12 · Revisión</div></li>
<li class="c"><b>El candado contable no encontró problemas.</b><div class="when">09:12 · Revisión</div>Cuadra al centavo contra el XML; cuenta 6010-07 de registro, sin bloqueo.</li>
<li class="a"><b>La cantidad recibida (180 pzas.) no coincide con la factura (200 pzas.).</b><div class="when">09:12 · Necesita tu atención</div>Borrador de correo al proveedor listo para enviar.</li>
<li class="h"><b>Instrucción: «Acepta 180 piezas y pide nota de crédito por 20».</b><div class="when">10:03 · María Ruiz (CxP)</div></li>
</ul></div>
<div class="fact"><h4>Propuesta</h4><div class="r"><span>Proveedor</span><span>PROV-0031</span></div><div class="r"><span>OC</span><span>OC-1043</span></div><div class="r"><span>Recepción</span><span>REC-0877</span></div><div class="r"><span>Subtotal</span><span class="num">161,579.74</span></div><div class="r"><span>IVA 16 %</span><span class="num">25,852.76</span></div><div class="r"><span>Total</span><span class="num"><b>187,432.50</b></span></div><div class="r"><span>Modelo</span><span>Claude Sonnet</span></div></div></div></div>`);

// 03 Términos y condiciones
p["fai-03-terminos"] = marco("Bandeja KOSMOS AI", `<div class="wiz" style="width:760px"><div class="hd">${isotipo}<div><div style="font-size:18px;font-weight:600">Términos y condiciones de KOSMOS Fiscal AI MX</div><div class="dim">Para usar KOSMOS Fiscal AI MX necesitas leer y aceptar estos términos. Si no los aceptas, no podrás continuar.</div></div></div>
<div class="bd"><div class="terms">${esc(terminos.slice(0, 2600))}…</div>
<div class="f" style="margin-top:10px"><label>Leí y acepto los términos y condiciones</label><span>${chk(true)}</span></div></div>
<div class="ft"><span class="btn pri">Aceptar y continuar</span><span class="btn">No acepto</span></div></div>`);

// 04 Autonomía
const aut = [["Estados de cuenta", "Aprendiendo", "amb", 86, 100, "50,000.00", 5, "Sí", 98.9], ["Auditoría CFDI", "Aprendiendo", "amb", 140, 200, "0.00", 5, "Sí", 99.4], ["Cuentas por pagar", "Aprendiendo", "amb", 37, 200, "20,000.00", 10, "Sí", 95.2], ["Cobranza", "Automático", "fav", 312, 100, "0.00", 5, "Sí", 99.7], ["Complementos de pago", "Automático", "fav", 260, 200, "50,000.00", 5, "Sí", 99.1], ["Compras", "Aprendiendo", "amb", 12, 200, "0.00", 10, "No", 91.7], ["Cierre de mes", "Aprendiendo", "amb", 4, 200, "0.00", 20, "No", 100], ["Antifraude", "Apagado", "neu", 0, 200, "0.00", 0, "No", 0]];
p["fai-04-autonomia"] = marco("Configuración de KOSMOS Fiscal AI › <b>Autonomía del asistente</b>", `<div class="page">
<div class="ph"><h1>Autonomía del asistente</h1><span class="sub">Se gana con aciertos seguidos y se pierde con un error o un cambio de IA</span></div>
${acciones(["Procesos"], ["Regresar a aprendizaje", "|", "Bitácora"])}
<div class="main"><table><thead><tr><th>Proceso</th><th>Modo</th><th class="n">Aciertos seguidos</th><th></th><th class="n">Requeridos</th><th class="n">Tope por operación</th><th class="n">Muestreo %</th><th>Se gradúa solo</th><th class="n">Aciertos %</th></tr></thead><tbody>
${aut.map((a) => `<tr><td>${a[0]}</td><td class="${a[2]}">${a[1]}</td><td class="n">${a[3]}</td><td><span class="bar2"><span style="width:${Math.min(100, (a[3] / a[4]) * 100)}%"></span></span></td><td class="n">${a[4]}</td><td class="n">${a[5]}</td><td class="n">${a[6]}</td><td>${a[7]}</td><td class="n">${a[8] ? a[8].toFixed(1) : "—"}</td></tr>`).join("")}
</tbody></table><p class="dim">Tope 0.00 = sin tope. Pagos, cierre, alta de proveedores, compras y antifraude nunca se gradúan solos.</p></div></div>`);

// 05 Configuración
p["fai-05-configuracion"] = marco("Configuración › <b>Configuración de KOSMOS Fiscal AI</b>", `<div class="page">
<div class="ph"><h1>Configuración de KOSMOS Fiscal AI</h1><span class="sub">Licencia empresarial</span></div>
${acciones(["Procesar", "Configurar"], ["Cargar configuración inicial", "Probar conexión", "|", "Bandeja KOSMOS AI", "Autonomía del asistente", "Cuentas protegidas", "Canales de los aprobadores", "Aceptaciones de términos"])}
<div class="main"><div class="fasttab"><h3>Inteligencia artificial</h3><div class="grid">
${campo("Proveedor de IA", "Claude (Anthropic)", { input: 1 })}${campo("Modelo de lectura", "claude-sonnet-5-5", { input: 1 })}
${campo("Llave de la IA", "••••••••••••••••", { input: 1 })}${campo("Certeza para conciliar solo (%)", "90", { input: 1 })}
</div></div>
<div class="fasttab"><h3>Asistente y aprobaciones</h3><div class="grid">
${campo("Usuario del asistente (opcional)", "KOSMOS-ASISTENTE (aplicación Entra, sin licencia)", { input: 1 })}${campo("Aprobaciones fuera de Business Central", chk(true))}
${campo("Horas de vigencia del enlace", "72", { input: 1 })}${campo("Importe máximo para aprobar fuera", "0.00 (sin tope)", { input: 1 })}
</div></div>
<div class="fasttab"><h3>Para empezar</h3><table><tbody>
<tr><td>Términos y condiciones</td><td class="fav">Aceptados (versión 2026-12)</td></tr>
<tr><td>Configuración inicial</td><td class="fav">Cargada: bancos, reglas, niveles, autonomía, cuentas protegidas</td></tr>
<tr><td>Conexión con la IA</td><td class="fav">Correcta</td></tr>
<tr><td>CLABE en las cuentas bancarias</td><td class="amb">Falta en 1 de 4 cuentas</td></tr>
</tbody></table></div></div></div>`);

// 06 DeepSeek
p["fai-06-deepseek"] = marco("Configuración › <b>Configuración de KOSMOS Fiscal AI</b>", `<div class="page">
<div class="ph"><h1>Configuración de KOSMOS Fiscal AI</h1></div>
<div class="main"><div class="fasttab"><h3>Inteligencia artificial</h3><div class="grid">
${campo("Proveedor de IA", "DeepSeek (no recomendado por KOSMOS · servidores en China)", { input: 1 })}${campo("Modelo", "deepseek-chat", { input: 1 })}
</div>
<div class="warn"><b>Aviso.</b> KOSMOS TEK no recomienda DeepSeek. Guarda y procesa tu información en servidores en China y su uso es decisión y responsabilidad exclusiva de tu empresa en todo momento (términos y condiciones, cláusula 4).</div>
<div class="grid">${campo("Acepto que DeepSeek procese mis datos en China", chk(false))}${campo("Consentimiento de", "")}</div>
<div class="err-msg">KOSMOS TEK no recomienda DeepSeek: guarda y procesa la información en servidores en China. Su uso es decisión y responsabilidad de tu empresa; para usarlo, un administrador debe dar el consentimiento en la configuración. Si no, elige otro proveedor.</div>
</div></div></div>`);

// 07 Estado de cuenta
const renglones = [["01/11/2026", "SPEI RECIBIDO DISTRIBUIDORA LUMEN REF 77120", "", "12,760.00", "Conciliado", "fav", "FV-10422", 99], ["03/11/2026", "COMISION MANEJO DE CUENTA", "348.00", "", "Propuesto", "strong", "6010-03 Comisiones", 98], ["05/11/2026", "PAGO PROVEEDOR ACEROS DEL NORTE", "120,000.00", "", "Conciliado", "fav", "PAGO-3391", 99], ["15/11/2026", "DEPOSITO REF 88123", "", "54,321.84", "Por aprobar", "amb", "FV-10398", 97], ["16/11/2026", "SPEI ENVIADO 0042 NOMINA QNA 21", "412,880.10", "", "Conciliado", "fav", "Nómina KOSMOS QNA-21", 100], ["18/11/2026", "DEPOSITO EFECTIVO SUC 4410", "", "8,900.00", "Por revisar", "unf", "Sin candidato: depósito sin capturar", 0]];
p["fai-07-estado-de-cuenta"] = marco("Bancos › BBVA operativa › <b>Estado de cuenta noviembre 2026</b>", `<div class="page">
<div class="ph"><h1>EDO-2026-11 · BBVA operativa</h1><span class="sub">Leído con IA · 4 páginas · cuadra</span></div>
${acciones(["Estado de cuenta"], ["Aplicar conciliaciones", "Pedir aprobación", "Crear diario", "|", "Volver a leer", "Ver PDF"])}
<div class="body"><div class="main"><div class="grid" style="margin-bottom:8px">
${campo("Saldo inicial", '<span class="num">1,250,400.00</span>')}${campo("Saldo final", '<span class="num">793,253.74</span>')}
${campo("Abonos − cargos", '<span class="num fav">cuadra al centavo</span>')}${campo("Cuenta (CLABE)", '<span class="mono">012180001234567891</span> ✓')}
</div><table><thead><tr><th>Fecha</th><th>Concepto</th><th class="n">Cargo</th><th class="n">Abono</th><th>Estado</th><th>Con qué va</th><th class="n">Certeza %</th></tr></thead><tbody>
${renglones.map((r) => `<tr><td>${r[0]}</td><td>${r[1]}</td><td class="n">${r[2]}</td><td class="n">${r[3]}</td><td class="${r[5]}">${r[4]}</td><td>${r[6]}</td><td class="n">${r[7] || ""}</td></tr>`).join("")}
</tbody></table></div>
<div class="fact"><h4>Resumen</h4><div class="r"><span>Renglones</span><span>48</span></div><div class="r"><span>Conciliados</span><span class="fav">44</span></div><div class="r"><span>Propuestos</span><span>2</span></div><div class="r"><span>Por aprobar</span><span class="amb">1</span></div><div class="r"><span>Por revisar</span><span class="unf">1</span></div></div></div></div>`);

// 08 Canales
p["fai-08-canales"] = marco("Configuración de KOSMOS Fiscal AI › <b>Canales de los aprobadores</b>", `<div class="page">
<div class="ph"><h1>Canales de los aprobadores</h1><span class="sub">Cómo le llega a cada quien la solicitud. Si no tiene canal, aprueba en Business Central</span></div>
${acciones(["Canales"], ["Nuevo", "Eliminar"])}
<div class="main"><table><thead><tr><th>Usuario</th><th>Nombre</th><th>Canal</th><th>Dirección</th></tr></thead><tbody>
<tr><td>ANA</td><td>Ana López (contralora)</td><td>Correo</td><td>ana.lopez@orbital.mx</td></tr>
<tr><td>ANA</td><td>Ana López (contralora)</td><td>WhatsApp</td><td class="mono">+5218112345678</td></tr>
<tr><td>LUIS</td><td>Luis Garza (tesorero)</td><td>Telegram</td><td class="mono">551203987</td></tr>
<tr><td>MARIA</td><td>María Ruiz (CxP)</td><td>Google Chat</td><td>https://chat.googleapis.com/v1/spaces/…</td></tr>
<tr><td>DIRFIN</td><td>Director de finanzas</td><td>Slack</td><td>https://hooks.slack.com/services/…</td></tr>
</tbody></table><p class="dim">Los cambios de cuentas bancarias nunca se aprueban fuera de Business Central.</p></div></div>`);

// 09 Proceso
p["fai-09-proceso"] = marco("<b>Cómo trabaja el asistente</b>", `<div class="page"><div class="ph"><h1>Recorrido de una propuesta</h1><span class="sub">El asistente no pide permiso para trabajar; sólo busca a una persona cuando hace falta</span></div>
<div class="flow">
<div class="s"><b>1 · Llega</b>PDF del banco, XML del proveedor, ticket, correo o CFDI del SAT</div><div class="ar">→</div>
<div class="s"><b>2 · La IA extrae y clasifica</b>Qué es, de quién, con qué va y qué tan segura está</div><div class="ar">→</div>
<div class="s"><b>3 · El código calcula</b>Importes, IVA y retenciones desde el origen</div><div class="ar">→</div>
<div class="s g"><b>4 · Candado contable</b>Cuadra al centavo, cuentas válidas y no protegidas, fecha y dimensiones</div><div class="ar">→</div>
<div class="s"><b>5 · ¿Autonomía ganada?</b>Sí y dentro de tope: lo hace solo. No: «Lista para confirmar» (en bloque) o «Necesita tu atención»</div><div class="ar">→</div>
<div class="s p"><b>6 · Registro y bitácora</b>Objetos estándar de Business Central; muestreo del contador</div>
</div>
<div class="flow"><div class="s"><b>Aprobaciones</b>Sólo por monto o tipo configurados. Business Central, correo, WhatsApp, Telegram, Slack, Google Chat, Teams o portal</div>
<div class="s"><b>Sin licencia extra</b>Corre en la cola de proyectos. En línea, opcionalmente como aplicación de Microsoft Entra (no consume licencia)</div>
<div class="s"><b>Se pierde la autonomía</b>Con una corrección, un rechazo, un error en el muestreo o un cambio de IA</div></div></div>`);

(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1600, height: 900 }, deviceScaleFactor: 1 });
  fs.mkdirSync(OUT, { recursive: true });
  for (const [n, html] of Object.entries(p)) {
    const f = path.join(OUT, n + ".html");
    fs.writeFileSync(f, html);
    await page.goto("file://" + f);
    const h = await page.evaluate(() => document.documentElement.scrollHeight);
    await page.setViewportSize({ width: 1600, height: Math.max(600, Math.min(h, 1600)) });
    await page.screenshot({ path: path.join(OUT, n + ".png") });
    fs.unlinkSync(f);
    console.log("ok", n);
  }
  await b.close();
})();

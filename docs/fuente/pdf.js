// Genera docs/KOSMOS-Fiscal-AI-MX-Documentacion.pdf (carta, tema claro): encabezado azul noche con el logo neón y
// franja de color; pie con la leyenda del grupo y número de página. Uso: node docs/fuente/pdf.js
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const AQUI = __dirname;
const RAIZ = path.resolve(AQUI, "../..");
const logo = "data:image/png;base64," + fs.readFileSync(path.join(RAIZ, "brand/kosmos-tek-software-horizontal-neon-transparente.png")).toString("base64");
const salida = path.join(RAIZ, "docs/KOSMOS-Fiscal-AI-MX-Documentacion.pdf");

const encabezado = `<div style="width:100%;margin:0;-webkit-print-color-adjust:exact;font-family:sans-serif">
  <div style="background:#070a22;height:15mm;display:flex;align-items:center;justify-content:space-between;padding:0 14mm">
    <img src="${logo}" style="height:8.5mm">
    <span style="color:#a9b4e8;font-size:8px;letter-spacing:.18em;text-transform:uppercase">KOSMOS Fiscal AI MX · Documentación</span>
  </div>
  <div style="background:#22D3EE;height:1.2mm"></div>
</div>`;
const pie = `<div style="width:100%;font-size:7.5px;color:#5a6385;padding:0 14mm;display:flex;justify-content:space-between;font-family:sans-serif">
  <span>Parte de KOSMOS TEK Software Grupo · www.kosmostek.com</span>
  <span>Página <span class="pageNumber"></span> de <span class="totalPages"></span></span>
</div>`;

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto("file://" + path.join(AQUI, "documentacion.html"), { waitUntil: "networkidle" });
  await page.evaluate(() => document.fonts.ready);
  await page.pdf({
    path: salida, format: "Letter", printBackground: true, displayHeaderFooter: true,
    headerTemplate: encabezado, footerTemplate: pie,
    margin: { top: "24mm", bottom: "15mm", left: "16mm", right: "16mm" },
  });
  await browser.close();
  console.log("✓", path.relative(RAIZ, salida));
})();

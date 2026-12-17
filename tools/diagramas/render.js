// Renderiza fuentes/*.mmd con el tema KOSMOS (neón) → docs/diagramas/*.png (tarjeta con marca) y *.svg (diagrama).
// Uso: NODE_PATH=<carpeta con mermaid 11.4.1> node tools/diagramas/render.js (playwright ya viene en el entorno)
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");
const RAIZ = path.resolve(__dirname, "../..");
const OUT = path.join(RAIZ, "docs/diagramas");
const FUENTES = path.join(RAIZ, "docs/fuente/fuentes");
const BRAND = path.join(RAIZ, "brand");
const mermaidJs = fs.readFileSync(require.resolve("mermaid/dist/mermaid.min.js"), "utf8");

const tema = {
  theme: "base", fontFamily: "Inter Variable, Inter, sans-serif",
  themeVariables: {
    darkMode: true, background: "#070a22", fontSize: "15px",
    primaryColor: "#10163a", primaryTextColor: "#e9edff", primaryBorderColor: "#22d3ee",
    secondaryColor: "#1c2452", tertiaryColor: "#0b1030", lineColor: "#5be7f5", textColor: "#cbd3f5",
    mainBkg: "#10163a", clusterBkg: "rgba(28,36,82,.45)", clusterBorder: "#2b3670", titleColor: "#f5b942",
    edgeLabelBackground: "#0b1030", nodeTextColor: "#e9edff",
    actorBkg: "#10163a", actorBorder: "#22d3ee", actorTextColor: "#e9edff", signalColor: "#5be7f5", signalTextColor: "#e9edff",
    labelBoxBkgColor: "#10163a", labelBoxBorderColor: "#22d3ee", labelTextColor: "#e9edff", loopTextColor: "#e9edff", noteBkgColor: "#2a2410", noteTextColor: "#ffe9b8",
    sequenceNumberColor: "#04101a",
    gridColor: "#2b3670", sectionBkgColor: "#10163a", altSectionBkgColor: "#0b1030", sectionBkgColor2: "#1c2452",
    taskBkgColor: "#22d3ee", taskBorderColor: "#a5f3fc", taskTextColor: "#04101a", taskTextLightColor: "#e9edff", doneTaskBkgColor: "#34d399", doneTaskBorderColor: "#a7f3d0", activeTaskBkgColor: "#a78bfa", activeTaskBorderColor: "#ddd6fe", todayLineColor: "#f5b942",
    cScale0: "#22d3ee", cScale1: "#a78bfa", cScale2: "#f5b942", cScale3: "#34d399", cScale4: "#f472b6", cScale5: "#60a5fa",
    attributeBackgroundColorOdd: "#10163a", attributeBackgroundColorEven: "#0b1030",
  },
  flowchart: { curve: "basis", padding: 14, nodeSpacing: 36, rankSpacing: 52, htmlLabels: true },
  sequence: { actorMargin: 60, messageFontSize: 14, showSequenceNumbers: true },
  gantt: { barHeight: 26, fontSize: 13, sectionFontSize: 14, leftPadding: 200 },
};

const pagina = (titulo, sub, codigo) => `<!doctype html><html><head><meta charset="utf-8"><style>
@font-face { font-family: "Inter Variable"; src: url("file://${FUENTES}/Inter-Variable.woff2"); font-weight: 100 900; }
body { margin: 0; background: transparent; font-family: "Inter Variable", sans-serif; }
.card { display: block; width: 1600px; box-sizing: border-box; padding: 30px 38px 22px; border-radius: 26px; color: #e9edff;
  background: radial-gradient(900px 380px at 85% -10%, rgba(34,211,238,.18), transparent 70%), radial-gradient(700px 400px at -10% 110%, rgba(167,139,250,.14), transparent 70%), linear-gradient(180deg, #070a22, #0b1030); }
header { display: flex; align-items: center; justify-content: space-between; gap: 30px; margin-bottom: 18px; }
header img { height: 58px; }
.t small { display: block; font-size: 11px; letter-spacing: .26em; text-transform: uppercase; color: #22d3ee; font-weight: 700; }
.t h1 { margin: 4px 0 0; font-size: 26px; letter-spacing: -.02em; }
.t p { margin: 4px 0 0; color: #9aa5cc; font-size: 14px; }
.aura { height: 3px; background: linear-gradient(90deg, transparent, #22d3ee, transparent); box-shadow: 0 0 14px #22d3ee; margin-bottom: 18px; }
.dg { width: 100%; } .dg pre { width: 100%; margin: 0; display: flex; justify-content: center; } .dg svg { height: auto; }
footer { margin-top: 16px; display: flex; justify-content: space-between; color: #66719b; font-size: 11.5px; }
.mindmap-node text, .nodeLabel { font-weight: 600; }
</style></head><body><div class="card"><header><div class="t"><small>KOSMOS TEK · KOSMOS Fiscal AI MX</small><h1>${titulo}</h1><p>${sub}</p></div>
<img src="file://${BRAND}/kosmos-tek-software-horizontal-neon-transparente.svg"></header><div class="aura"></div>
<div class="dg"><pre class="mermaid">${codigo.replace(/</g, "&lt;")}</pre></div>
<footer><span>KOSMOS TEK SOFTWARE · Parte de KOSMOS TEK Software Grupo · confidencial</span><span>Versión 1.1 · diciembre 2026</span></footer></div>
<script>${mermaidJs}</script><script>mermaid.initialize(Object.assign({ startOnLoad: false, securityLevel: "loose" }, ${JSON.stringify(tema)}));
mermaid.run({ querySelector: ".mermaid" }).then(() => { document.body.dataset.listo = "1"; }).catch((e) => { document.body.dataset.error = String(e); });</script></body></html>`;

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const b = await chromium.launch();
  const p = await b.newPage({ deviceScaleFactor: 2, viewport: { width: 1700, height: 1400 } });
  for (const f of fs.readdirSync(path.join(__dirname, "fuentes")).filter((x) => x.endsWith(".mmd")).sort()) {
    const src = fs.readFileSync(path.join(__dirname, "fuentes", f), "utf8");
    const titulo = (src.match(/%% titulo: (.*)/) || [])[1] || f;
    const sub = (src.match(/%% sub: (.*)/) || [])[1] || "";
    const tmp = path.join(OUT, ".tmp.html");
    fs.writeFileSync(tmp, pagina(titulo, sub, src));
    await p.goto("file://" + tmp);
    await p.waitForFunction(() => document.body.dataset.listo || document.body.dataset.error, null, { timeout: 30000 });
    const err = await p.evaluate(() => document.body.dataset.error);
    if (err) { console.error(f, err); continue; }
    await p.evaluate(() => document.fonts.ready);
    const base = f.replace(".mmd", "");
    await p.locator(".card").screenshot({ path: path.join(OUT, base + ".png"), omitBackground: true });
    fs.writeFileSync(path.join(OUT, base + ".svg"), await p.locator(".mermaid svg").evaluate((s) => s.outerHTML));
    console.log("✓", base);
  }
  fs.rmSync(path.join(OUT, ".tmp.html"), { force: true });
  await b.close();
})();

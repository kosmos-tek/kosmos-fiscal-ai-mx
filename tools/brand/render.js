// Convierte los SVG de ../../brand a PNG (2x) con el Chromium de Playwright.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");
const OUT = path.resolve(__dirname, "../../brand");
(async () => {
  const browser = await chromium.launch();
  const escala = Number(process.env.ESCALA || 2);
  const page = await browser.newPage({ deviceScaleFactor: escala });
  for (const f of fs.readdirSync(OUT).filter(f => f.endsWith(".svg"))) {
    const svg = fs.readFileSync(path.join(OUT, f), "utf8");
    const [, w, h] = svg.match(/width="(\d+)" height="(\d+)"/);
    await page.setViewportSize({ width: +w, height: +h });
    await page.setContent(`<html><body style="margin:0;background:transparent">${svg}</body></html>`);
    await page.locator("svg").screenshot({ path: path.join(OUT, f.replace(".svg", escala === 2 ? ".png" : `@${escala}x.png`)), omitBackground: true });
  }
  await browser.close();
})();

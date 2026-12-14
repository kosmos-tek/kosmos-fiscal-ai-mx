// Capturas REALES del cliente web de Business Central (contenedor del flujo «Business Central en contenedor»).
// Uso: node tools/bc/capturas-reales.js <url-base> <usuario> <contraseña> <carpeta>
// La contraseña llega por argumento desde el flujo (aleatoria, de un solo uso); este script no la imprime.
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");
const [base, usuario, clave, salida] = process.argv.slice(2);
if (!base || !usuario || !clave || !salida) { console.error("Uso: capturas-reales.js <url-base> <usuario> <contraseña> <carpeta>"); process.exit(2); }

const pantallas = [
  [50512, "real-01-bandeja"], // primero: muestra los términos al primer uso
  [50512, "real-02-bandeja-aceptada"],
  [50514, "real-03-autonomia"],
  [50500, "real-04-configuracion"],
  [50505, "real-05-estados-de-cuenta"],
  [50516, "real-06-canales"],
  [50519, "real-07-aceptaciones"],
];

// Busca un texto en la página y en todos sus iframes (el cliente web usa marcos).
async function clicTexto(page, texto) {
  for (const f of page.frames()) {
    const l = f.getByText(texto, { exact: false }).first();
    if (await l.count().catch(() => 0)) { await l.click({ timeout: 5000 }).catch(() => {}); return true; }
  }
  return false;
}

(async () => {
  fs.mkdirSync(salida, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1600, height: 900 }, locale: "es-MX" });
  await page.goto(base, { waitUntil: "domcontentloaded" });
  await page.fill("#UserName", usuario);
  await page.fill("#Password", clave);
  // Espera a que termine el inicio de sesión (redirección fuera de SignIn) antes de navegar; si no, se pierde la sesión.
  await page.press("#Password", "Enter");
  try {
    await page.waitForURL((u) => !/signin/i.test(u.toString()), { timeout: 120000 });
  } catch (e) {
    await page.screenshot({ path: path.join(salida, "error-inicio.png") });
    const aviso = (await page.locator("body").innerText().catch(() => "")).replace(/\s+/g, " ").slice(0, 400);
    throw new Error(`No se pudo iniciar sesión. URL: ${page.url()} · Texto: ${aviso}`);
  }
  await page.waitForLoadState("networkidle", { timeout: 120000 }).catch(() => {});
  await page.waitForTimeout(8000);
  await page.screenshot({ path: path.join(salida, "real-00-inicio.png") });
  if (/signin/i.test(page.url())) throw new Error("No se pudo iniciar sesión en el cliente web (sigue en la página de acceso).");
  for (const [id, nombre] of pantallas) {
    await page.goto(`${base}?page=${id}`, { waitUntil: "domcontentloaded" });
    await page.waitForLoadState("networkidle", { timeout: 90000 }).catch(() => {});
    await page.waitForTimeout(6000);
    if (/signin/i.test(page.url())) throw new Error(`Se perdió la sesión al abrir la página ${id}.`);
    await page.screenshot({ path: path.join(salida, nombre + ".png") });
    console.log("captura", nombre);
    if (nombre === "real-01-bandeja") { // acepta los términos para poder ver lo demás
      await clicTexto(page, "Leí y acepto");
      await clicTexto(page, "Aceptar y continuar");
      await page.waitForTimeout(4000);
    }
  }
  await browser.close();
})().catch((e) => { console.error("No se pudieron tomar las capturas:", e.message); process.exit(1); });

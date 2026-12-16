// Capturas REALES del cliente web de Business Central (contenedor del flujo «Business Central en contenedor»).
// Uso: node tools/bc/capturas-reales.js <url-base> <usuario> <contraseña> <carpeta>
// La contraseña llega por argumento desde el flujo (aleatoria, de un solo uso); este script no la imprime.
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");
const [base, usuario, clave, salida] = process.argv.slice(2);
// Los artefactos «sandbox» corren en modo multiinquilino: sin ?tenant=default el inicio de sesión falla con
// «You cannot sign in due to a technical issue» (NavTenantNotFoundException en el registro de eventos).
// Tras entrar, la URL conserva «signInRedirected=1»: hay que revisar la ruta, no la URL completa.
const enAcceso = (u) => /\/signin$/i.test(new URL(u.toString()).pathname);
const url = (pagina) => `${base}?tenant=default${pagina ? `&page=${pagina}` : ""}`;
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

async function iniciarSesion(browser, locale) {
  const page = await browser.newPage({ viewport: { width: 1600, height: 900 }, ...(locale ? { locale } : {}) });
  await page.goto(url(), { waitUntil: "domcontentloaded" });
  await page.fill("#UserName", usuario);
  await page.fill("#Password", clave);
  await page.press("#Password", "Enter");
  try {
    await page.waitForURL((u) => !enAcceso(u), { timeout: 90000 });
    return page;
  } catch (e) {
    await page.screenshot({ path: path.join(salida, `error-inicio-${locale || "sin-idioma"}.png`) });
    const aviso = (await page.locator("body").innerText().catch(() => "")).replace(/\s+/g, " ").slice(0, 200);
    console.error(`Inicio de sesión fallido (idioma ${locale || "del sistema"}): ${aviso}`);
    await page.close();
    return null;
  }
}

// Marca la casilla «Leí y acepto…» y pulsa «Aceptar y continuar». Prueba varias formas y comprueba que el botón se habilite.
async function aceptarTerminos(page) {
  const nombre = /Leí y acepto/i;
  for (const f of page.frames()) {
    const boton = f.getByRole("button", { name: "Aceptar y continuar" }).first();
    if (!(await boton.count().catch(() => 0))) continue;
    const intentos = [
      () => f.getByRole("checkbox", { name: nombre }).first().click({ timeout: 4000 }),
      () => f.getByRole("switch", { name: nombre }).first().click({ timeout: 4000 }),
      () => f.getByLabel(nombre).first().check({ timeout: 4000, force: true }),
      async () => { await f.getByText(nombre).first().click({ timeout: 4000 }); await page.keyboard.press("Escape"); await page.keyboard.press("Tab"); await page.keyboard.press("Space"); },
    ];
    for (const intento of intentos) {
      await intento().catch(() => {});
      await page.waitForTimeout(1500);
      if (await boton.isEnabled().catch(() => false)) {
        await page.screenshot({ path: path.join(salida, "real-01b-terminos-marcados.png") });
        await boton.click({ timeout: 5000 });
        return true;
      }
    }
    const html = await f.locator("body").evaluate((b) => {
      const el = [...b.querySelectorAll("*")].find((x) => /Leí y acepto/.test(x.textContent || "") && x.children.length < 3);
      return el ? (el.closest("[class]")?.parentElement?.parentElement?.outerHTML || el.outerHTML).slice(0, 2500) : "(no se encontró la casilla)";
    }).catch((e) => "error: " + e.message);
    console.log("HTML de la casilla:", html);
  }
  return false;
}

// Chat de Kosmo (página 95000): el chat vive en el iframe del control add-in; escribe en #kcI y espera la respuesta.
async function capturarKosmo(page) {
  await page.goto(url(95000), { waitUntil: "domcontentloaded" });
  await page.waitForLoadState("networkidle", { timeout: 90000 }).catch(() => {});
  await page.waitForTimeout(8000);
  const marco = await buscarMarco(page);
  if (!marco) { console.log("no se encontró el chat de Kosmo"); await page.screenshot({ path: path.join(salida, "real-08-kosmo.png") }); return; }
  await page.screenshot({ path: path.join(salida, "real-08-kosmo.png") });
  console.log("captura real-08-kosmo");
  const preguntas = [["¿Cómo importo un estado de cuenta en PDF?", "real-09-kosmo-tema"], ["¿Cuántas tareas tengo pendientes en la bandeja?", "real-10-kosmo-datos"]];
  for (const [pregunta, nombre] of preguntas) {
    const antes = await marco.locator(".kc-bot").count();
    await marco.fill("#kcI", pregunta);
    await marco.press("#kcI", "Enter");
    await marco.waitForFunction((n) => document.querySelectorAll(".kc-bot").length > n, antes, { timeout: 30000 }).catch(() => {});
    await page.waitForTimeout(2500);
    await page.screenshot({ path: path.join(salida, nombre + ".png") });
    console.log("captura", nombre);
  }
}

async function buscarMarco(page) {
  for (let i = 0; i < 10; i++) {
    for (const f of page.frames()) if (await f.locator("#kcI").count().catch(() => 0)) return f;
    await page.waitForTimeout(2000);
  }
  return null;
}

(async () => {
  fs.mkdirSync(salida, { recursive: true });
  const browser = await chromium.launch();
  const page = (await iniciarSesion(browser, "es-MX")) || (await iniciarSesion(browser, null));
  if (!page) throw new Error("No se pudo iniciar sesión en el cliente web. Revisa el registro de eventos del contenedor (paso siguiente).");
  await page.waitForLoadState("networkidle", { timeout: 120000 }).catch(() => {});
  await page.waitForTimeout(8000);
  await page.screenshot({ path: path.join(salida, "real-00-inicio.png") });
  for (const [id, nombre] of pantallas) {
    await page.goto(url(id), { waitUntil: "domcontentloaded" });
    await page.waitForLoadState("networkidle", { timeout: 90000 }).catch(() => {});
    await page.waitForTimeout(6000);
    if (enAcceso(page.url())) throw new Error(`Se perdió la sesión al abrir la página ${id}.`);
    await page.screenshot({ path: path.join(salida, nombre + ".png") });
    console.log("captura", nombre);
    if (nombre === "real-01-bandeja") { // acepta los términos para poder ver lo demás
      const ok = await aceptarTerminos(page);
      console.log(ok ? "términos aceptados" : "no se pudieron aceptar los términos");
      await page.waitForTimeout(4000);
    }
  }
  await capturarKosmo(page);
  await browser.close();
})().catch((e) => { console.error("No se pudieron tomar las capturas:", e.message); process.exit(1); });

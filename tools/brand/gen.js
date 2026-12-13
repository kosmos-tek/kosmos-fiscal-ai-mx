// Genera el logotipo KOSMOS TEK SOFTWARE en SVG (texto convertido a trazos) a partir de Orbitron (OFL).
// Uso: node gen.js   → escribe en ../../brand/
const fs = require("fs");
const path = require("path");
const opentype = require("opentype.js");

const OUT = path.resolve(__dirname, "../../brand");
const black = opentype.loadSync(path.join(OUT, "Orbitron-900.ttf"));
const medium = opentype.loadSync(path.join(OUT, "Orbitron-700.ttf"));

// Devuelve {d, width} de un texto con tracking (em) en coordenadas locales (línea base y=0)
function textPath(font, text, size, tracking) {
  let x = 0;
  const parts = [];
  const scale = size / font.unitsPerEm;
  for (const ch of text) {
    const g = font.charToGlyph(ch);
    if (ch !== " ") parts.push(g.getPath(x, 0, size).toPathData(2));
    x += g.advanceWidth * scale + tracking * size;
  }
  return { d: parts.join(""), width: x - tracking * size };
}

// Isotipo KOSMOS TEK: globo azul con DOS órbitas doradas COMPLETAS que pasan por delante del globo.
// Geometría medida sobre el logotipo original (ajuste de elipses, IoU 0.90), en unidades del radio r del globo:
//   órbita 1: elipse ancha horizontal  · centro (+0.007r, +0.068r) · rx 1.769r · ry 0.680r · 0°
//   órbita 2: elipse inclinada         · centro (+0.020r, +0.095r) · rx 1.769r · ry 0.673r · −45.5°
//   trazo 0.082r · color #FFCC66 · sombra a 1.7r bajo el centro (rx 0.86r).
// Ninguna órbita se recorta ni se oculta: son la insignia de la marca.
const ORBITAS = [
  { dx: 0.007, dy: 0.068, rx: 1.769, ry: 0.68, rot: 0 },
  { dx: 0.02, dy: 0.095, rx: 1.769, ry: 0.673, rot: -45.5 },
];
function globe(cx, cy, r, id) {
  const orb = ORBITAS.map((o) => `<ellipse cx="${cx + o.dx * r}" cy="${cy + o.dy * r}" rx="${o.rx * r}" ry="${o.ry * r}" transform="rotate(${o.rot} ${cx + o.dx * r} ${cy + o.dy * r})" fill="none" stroke="#FFCC66" stroke-width="${0.082 * r}"/>`).join("");
  return `
  <g>
    <ellipse cx="${cx}" cy="${cy + r * 1.7}" rx="${r * 0.86}" ry="${r * 0.17}" fill="url(#${id}sh)"/>
    <circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#${id}sp)"/>
    ${orb}
  </g>`;
}
function globeDefs(id) {
  return `
    <radialGradient id="${id}sp" cx="60%" cy="34%" r="78%">
      <stop offset="0" stop-color="#F4F9FF"/><stop offset=".2" stop-color="#A9D0F4"/><stop offset=".55" stop-color="#3388DD"/><stop offset="1" stop-color="#0A62C8"/>
    </radialGradient>
    <radialGradient id="${id}sh"><stop offset="0" stop-color="#000" stop-opacity=".7"/><stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient>`;
}

function neonDefs(top, bottom) {
  return `
    <linearGradient id="fill" x1="0" y1="${top}" x2="0" y2="${bottom}" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#C9FAFF"/><stop offset=".45" stop-color="#5BE7F5"/><stop offset="1" stop-color="#1A9EC4"/>
    </linearGradient>
    <linearGradient id="gloss" x1="0" y1="${top}" x2="0" y2="${bottom}" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset=".48" stop-color="#fff" stop-opacity=".12"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/>
    </linearGradient>
    <filter id="glow" x="-20%" y="-60%" width="140%" height="220%">
      <feGaussianBlur stdDeviation="9" result="b1"/><feGaussianBlur in="SourceGraphic" stdDeviation="3" result="b2"/>
      <feMerge><feMergeNode in="b1"/><feMergeNode in="b2"/><feMergeNode in="SourceGraphic"/></feMerge>
    </filter>
    <filter id="glowS" x="-10%" y="-80%" width="120%" height="260%"><feGaussianBlur stdDeviation="4" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
    <radialGradient id="bg" cx="50%" cy="45%" r="75%"><stop offset="0" stop-color="#121A4A"/><stop offset="1" stop-color="#070A22"/></radialGradient>`;
}

function logo({ variant, layout, transparente = false, leyenda = false, nombre = "" }) {
  const dark = variant === "neon";
  const main = textPath(black, "KOSMOS TEK", 120, 0.08);
  const sub = textPath(medium, "SOFTWARE", 34, 0.6);
  const id = "g";
  let W, H, body;
  if (layout === "horizontal") {
    const gr = 62, gx = 50 + gr * 1.85, gy = 150;
    const tx = gx + gr * 1.85 + 34;
    W = Math.round(tx + main.width + 60); H = 300;
    const subX = tx + (main.width - sub.width) / 2;
    body = `${globe(gx, gy - 10, gr, id)}
    <g transform="translate(${tx} 165)">${mainText(main.d, dark)}</g>
    ${firma(tx, main.width, subX, sub.width, 232, dark)}`;
  } else if (layout === "stacked") {
    W = Math.round(main.width + 120); H = 520;
    const gr = 74;
    body = `${globe(W / 2, 138, gr, id)}
    <g transform="translate(60 385)">${mainText(main.d, dark)}</g>
    ${firma(60, main.width, (W - sub.width) / 2, sub.width, 452, dark)}`;
  } else if (layout === "producto") { // isotipo + nombre de producto + leyenda de grupo
    const prod = textPath(black, nombre, 104, 0.08);
    const gr = 58, gx = 46 + gr * 1.85, gy = 132;
    const tx = gx + gr * 1.85 + 34;
    W = Math.round(tx + prod.width + 56); H = 290;
    const ley = textPath(medium, "PARTE DE KOSMOS TEK SOFTWARE GRUPO", 24, 0.32);
    body = `${globe(gx, gy - 6, gr, id)}
    <g transform="translate(${tx} 160)">${mainText(prod.d, dark)}</g>
    <g transform="translate(${tx + 4} 222)"><path d="${ley.d}" fill="${dark ? "#F5B942" : "#1F5FBF"}" ${dark ? 'filter="url(#glowS)"' : ""}/></g>`;
  } else if (layout === "app") { // ícono de app 1024×1024 (las tiendas aplican su propia máscara redondeada)
    W = 1024; H = 1024;
    body = `<rect width="1024" height="1024" fill="url(#bg)"/><circle cx="512" cy="470" r="420" fill="url(#halo)"/>${globe(512, 470, 205, id)}`;
  } else { // isotipo
    W = 320; H = 320;
    body = globe(160, 145, 78, id);
  }
  if (leyenda) { // franja inferior con la leyenda oficial del grupo
    const ley = textPath(medium, "PARTE DE KOSMOS TEK SOFTWARE GRUPO", 22, 0.34);
    const y0 = H + 8;
    H += 64;
    body += `<line x1="${(W - ley.width) / 2 - 60}" y1="${y0 + 8}" x2="${(W + ley.width) / 2 + 60}" y2="${y0 + 8}" stroke="${dark ? "#2B3670" : "#C9D3E3"}" stroke-width="1.5"/>
    <g transform="translate(${(W - ley.width) / 2} ${y0 + 44})"><path d="${ley.d}" fill="${dark ? "#9AA5CC" : "#4F5A82"}"/></g>`;
  }
  const bg = dark && !transparente ? `<rect width="${W}" height="${H}" rx="28" fill="url(#bg)"/>` : "";
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" role="img" aria-label="KOSMOS TEK SOFTWARE">
  <title>KOSMOS TEK SOFTWARE</title>
  <defs>${neonDefs(-90, 0)}${globeDefs(id)}
    <radialGradient id="halo"><stop offset="0" stop-color="#22D3EE" stop-opacity=".22"/><stop offset="1" stop-color="#22D3EE" stop-opacity="0"/></radialGradient>
    <linearGradient id="ink" x1="0" y1="-90" x2="0" y2="0" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#1B2A6B"/><stop offset="1" stop-color="#0B0F2E"/></linearGradient>
  </defs>
  ${bg}${body}
</svg>`;
}

function mainText(d, dark) {
  if (!dark) return `<path d="${d}" fill="url(#ink)"/><path d="${d}" fill="url(#gloss)" opacity=".35"/>`;
  return `<g filter="url(#glow)"><path d="${d}" fill="url(#fill)" stroke="#9FF6FF" stroke-width="2.5" stroke-linejoin="round"/></g>
    <path d="${d}" fill="url(#gloss)"/>`;
}
// Firma "SOFTWARE": metálica, espaciada, entre dos líneas que miden lo mismo que "KOSMOS TEK" (alineación perfecta).
function firma(x0, ancho, sx, sw, y, dark) {
  const sub = textPath(medium, "SOFTWARE", 34, 0.6);
  const gap = 26, ly = y - 11;
  const a = dark ? "#22D3EE" : "#1F5FBF", b = dark ? "#F7C35C" : "#22A7D0";
  const linea = (x1, x2, dir) => `<line x1="${x1}" y1="${ly}" x2="${x2}" y2="${ly}" stroke="url(#ln${dir})" stroke-width="3" stroke-linecap="round"/>
    <rect x="${dir === "i" ? x2 - 5 : x1 - 5}" y="${ly - 5}" width="10" height="10" transform="rotate(45 ${dir === "i" ? x2 : x1} ${ly})" fill="${b}"/>`;
  return `<defs>
      <linearGradient id="lni" x1="${x0}" x2="${sx - gap}" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="${a}" stop-opacity="0"/><stop offset="1" stop-color="${a}"/></linearGradient>
      <linearGradient id="lnd" x1="${sx + sw + gap}" x2="${x0 + ancho}" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${a}" stop-opacity="0"/></linearGradient>
      <linearGradient id="oro" x1="0" y1="-24" x2="0" y2="0" gradientUnits="userSpaceOnUse">${dark
        ? '<stop offset="0" stop-color="#FFF1C9"/><stop offset=".5" stop-color="#F7C35C"/><stop offset="1" stop-color="#D9932A"/>'
        : '<stop offset="0" stop-color="#2B7BD6"/><stop offset="1" stop-color="#16408F"/>'}</linearGradient>
    </defs>
    ${linea(x0, sx - gap, "i")}${linea(sx + sw + gap, x0 + ancho, "d")}
    <g transform="translate(${sx} ${y})"><path d="${sub.d}" fill="url(#oro)" ${dark ? 'filter="url(#glowS)"' : ""}/></g>`;
}
function subText(d, dark) {
  return dark
    ? `<path d="${d}" fill="#F7C35C" filter="url(#glow)" opacity=".95"/>`
    : `<path d="${d}" fill="#1F5FBF"/>`;
}

const files = {
  "kosmos-tek-software-horizontal-neon.svg": logo({ variant: "neon", layout: "horizontal" }),
  "kosmos-tek-software-horizontal-claro.svg": logo({ variant: "claro", layout: "horizontal" }),
  "kosmos-tek-software-apilado-neon.svg": logo({ variant: "neon", layout: "stacked" }),
  "kosmos-tek-software-apilado-claro.svg": logo({ variant: "claro", layout: "stacked" }),
  "kosmos-tek-software-horizontal-neon-transparente.svg": logo({ variant: "neon", layout: "horizontal", transparente: true }),
  "kosmos-isotipo.svg": logo({ variant: "claro", layout: "isotipo" }),
  "kosmos-tek-software-horizontal-neon-leyenda.svg": logo({ variant: "neon", layout: "horizontal", leyenda: true }),
  "kosmos-tek-software-horizontal-claro-leyenda.svg": logo({ variant: "claro", layout: "horizontal", leyenda: true }),
  "kosmos-tek-software-apilado-neon-leyenda.svg": logo({ variant: "neon", layout: "stacked", leyenda: true }),
  "kosmos-tek-software-apilado-claro-leyenda.svg": logo({ variant: "claro", layout: "stacked", leyenda: true }),
  "producto-kosmos-fiscal-ai-neon.svg": logo({ variant: "neon", layout: "producto", nombre: "KOSMOS FISCAL AI" }),
  "producto-kosmos-fiscal-ai-claro.svg": logo({ variant: "claro", layout: "producto", nombre: "KOSMOS FISCAL AI" }),
  "kosmos-app-icono.svg": logo({ variant: "neon", layout: "app", transparente: true }),
};
for (const [n, s] of Object.entries(files)) fs.writeFileSync(path.join(OUT, n), s);
console.log(Object.keys(files).join("\n"));

#!/usr/bin/env python3
"""Genera los .xlf de un proyecto AL desde Translations/*.g.xlf (lo escribe el compilador) y los diccionarios de
<proyecto>/traducciones: captionml.json {ENU: {lengua: texto}} y <lengua>.json {ENU: texto}.
El español de México debe quedar completo: si falta un texto, falla y lo lista. Uso: traducir_xlf.py <proyecto>"""
import html, json, pathlib, re, sys

def main(proyecto):
    p = pathlib.Path(proyecto)
    g = next((p / "Translations").glob("*.g.xlf"))
    base = g.read_text(encoding="utf-8")
    trad = p / "traducciones"
    caption = json.loads((trad / "captionml.json").read_text(encoding="utf-8"))
    lenguas = {l for v in caption.values() for l in v} | {f.stem for f in trad.glob("*-*.json")}
    completas = {f.stem: json.loads(f.read_text(encoding="utf-8")) for f in trad.glob("*-*.json")}
    completas.setdefault("es-ES", completas.get("es-MX", {}))  # España usa el español de México si no tiene el suyo
    faltan = []
    for lengua in sorted(lenguas):
        dic = completas.get(lengua, {})
        def unidad(m):
            fuente = html.unescape(m.group(2))
            texto = caption.get(fuente, {}).get(lengua) or dic.get(fuente)
            if texto is None:
                if lengua == "es-MX":
                    faltan.append(fuente)
                return m.group(0)
            return f'{m.group(1)}<source>{m.group(2)}</source>{m.group(1)}<target>{html.escape(texto, quote=False)}</target>'
        cuerpo = re.sub(r'(\n\s*)<source>(.*?)</source>', unidad, base, flags=re.S)
        cuerpo = cuerpo.replace('target-language="en-US"', f'target-language="{lengua}"')
        (p / "Translations" / g.name.replace(".g.xlf", f".{lengua}.xlf")).write_text(cuerpo, encoding="utf-8")
    if faltan:
        print("Faltan traducciones al español de México en traducciones/es-MX.json:", *sorted(set(faltan)), sep="\n  ")
        sys.exit(1)
    print(f"✓ Traducciones de {p.name}: {', '.join(sorted(lenguas))}")

if __name__ == "__main__":
    main(sys.argv[1])

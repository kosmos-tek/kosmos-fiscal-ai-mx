#!/usr/bin/env python3
"""Convierte CaptionML de un proyecto AL a Caption = '<ENU>' y guarda las demás lenguas en un JSON
{texto_ENU: {lengua_xlf: traducción}} para generar los archivos .xlf. Uso: captionml_a_xlf.py <carpeta src> <salida.json>"""
import json, pathlib, re, sys

LENGUAS = {"ESM": "es-MX", "ESP": "es-ES", "FRC": "fr-CA", "FRA": "fr-FR", "NLD": "nl-NL", "NLB": "nl-BE",
           "DEU": "de-DE", "DES": "de-CH", "DEA": "de-AT"}
BLOQUE = re.compile(r"CaptionML\s*=\s*((?:[A-Z]{3}\s*=\s*'(?:[^']|'')*'\s*,?\s*)+);", re.S)
PAR = re.compile(r"([A-Z]{3})\s*=\s*'((?:[^']|'')*)'")

def main(src, salida):
    mapa = json.loads(pathlib.Path(salida).read_text()) if pathlib.Path(salida).exists() else {}
    for f in pathlib.Path(src).rglob("*.al"):
        t = f.read_text(encoding="utf-8-sig")
        def cambiar(m):
            pares = dict(PAR.findall(m.group(1)))
            enu = pares["ENU"]
            destino = mapa.setdefault(enu.replace("''", "'"), {})
            for k, lengua in LENGUAS.items():
                if k in pares:
                    destino.setdefault(lengua, pares[k].replace("''", "'"))
            return f"Caption = '{enu}';"
        nuevo = BLOQUE.sub(cambiar, t)
        if nuevo != t:
            f.write_text(nuevo, encoding="utf-8")
    pathlib.Path(salida).write_text(json.dumps(mapa, ensure_ascii=False, indent=1, sort_keys=True) + "\n")

if __name__ == "__main__":
    main(*sys.argv[1:3])

#!/usr/bin/env python3
"""Genera bc-extension/app/src/ia/KFAAIResources.Codeunit.al a partir del prompt y del esquema que usa el servicio
(servicio/internal/ia/recursos). Así la edición Completa y el servicio Lite leen exactamente igual.
El codeunit queda dentro de #if KOSMOS_COMPLETA: la edición Lite no lleva el prompt.
Uso: recursos_al.py            → regenera
     recursos_al.py --verificar → falla si el archivo no está al día (CI)"""
import pathlib, sys

RAIZ = pathlib.Path(__file__).resolve().parents[2]
REC = RAIZ / "servicio/internal/ia/recursos"
SALIDA = RAIZ / "bc-extension/app/src/ia/KFAAIResources.Codeunit.al"

def procedimiento(nombre, texto, doc):
    lineas = [f"    /// <summary>{doc}</summary>", f"    procedure {nombre}(): Text", "    var", "        Builder: TextBuilder;", "    begin"]
    for l in texto.rstrip("\n").split("\n"):
        lineas.append("        Builder.AppendLine('" + l.replace("'", "''") + "');")
    lineas += ["        exit(Builder.ToText());", "    end;"]
    return "\n".join(lineas)

def generar():
    esquema = (REC / "estado-cuenta.schema.json").read_text(encoding="utf-8")
    prompt = (REC / "prompt-estado-cuenta.md").read_text(encoding="utf-8")
    esquema_doc = (REC / "documento.schema.json").read_text(encoding="utf-8")
    prompt_doc = (REC / "prompt-documento.md").read_text(encoding="utf-8")
    return "\n".join([
        "#if KOSMOS_COMPLETA",
        "// ARCHIVO GENERADO por tools/bc/recursos_al.py desde servicio/internal/ia/recursos. No lo edites a mano.",
        "/// <summary>Prompts y esquemas JSON con que la IA lee estados de cuenta y documentos sin XML (sólo edición Completa).</summary>",
        "codeunit 50515 \"KFA AI Resources\"",
        "{",
        "    Access = Internal;",
        "",
        procedimiento("StatementSchema", esquema, "Esquema JSON de la salida estructurada."),
        "",
        procedimiento("StatementPrompt", prompt, "Instrucciones de sistema para transcribir el estado de cuenta."),
        "",
        procedimiento("DocumentSchema", esquema_doc, "Esquema JSON de un PDF o foto sin XML (factura o comprobante de pago)."),
        "",
        procedimiento("DocumentPrompt", prompt_doc, "Instrucciones de sistema para leer un PDF o foto sin XML."),
        "}",
        "#endif",
        "",
    ])

TERMINOS = RAIZ / "bc-extension/recursos/terminos-es-MX.txt"
SALIDA_TERMINOS = RAIZ / "bc-extension/app/src/terminos/KFATermsText.Codeunit.al"

def generar_terminos():
    """Los términos van como código AL (no como recurso) para que la extensión funcione desde BC 21:
    los recursos de la app (resourceFolders) sólo existen desde BC 26. Las líneas se unen con LF para que la
    huella SHA-256 sea la misma en cualquier servidor."""
    texto = TERMINOS.read_text(encoding="utf-8").replace("\r\n", "\n").rstrip("\n")
    lineas = [
        "// ARCHIVO GENERADO por tools/bc/recursos_al.py desde bc-extension/recursos/terminos-es-MX.txt. No lo edites a mano.",
        "/// <summary>Texto vigente de los términos y condiciones (ambas ediciones).</summary>",
        "codeunit 50504 \"KFA Terms Text\"",
        "{",
        "    Access = Internal;",
        "",
        "    procedure Text(): Text",
        "    var",
        "        Builder: TextBuilder;",
        "        Lf: Text[1];",
        "    begin",
        "        Lf[1] := 10;",
    ]
    partes = texto.split("\n")
    for i, l in enumerate(partes):
        lineas.append("        Builder.Append('" + l.replace("'", "''") + "');")
        if i < len(partes) - 1:
            lineas.append("        Builder.Append(Lf);")
    lineas += ["        exit(Builder.ToText());", "    end;", "}", ""]
    return "\n".join(lineas)

if __name__ == "__main__":
    salidas = [(SALIDA, generar()), (SALIDA_TERMINOS, generar_terminos())]
    if "--verificar" in sys.argv:
        for ruta, nuevo in salidas:
            if not ruta.exists() or ruta.read_text(encoding="utf-8") != nuevo:
                sys.exit(f"{ruta.name} no está al día: ejecuta tools/bc/recursos_al.py")
        sys.exit(0)
    for ruta, nuevo in salidas:
        ruta.write_text(nuevo, encoding="utf-8")
        print("generado", ruta.relative_to(RAIZ))

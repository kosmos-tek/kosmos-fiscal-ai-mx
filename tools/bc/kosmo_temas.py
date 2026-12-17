#!/usr/bin/env python3
"""Simula cómo Kosmo (KBA Assistant Mgt.BestTopic) elige el tema de una pregunta, con los temas escritos en AL
(asistente y Fiscal AI MX). Sirve para revisar palabras clave sin abrir Business Central.
Uso: kosmo_temas.py            -> corre las preguntas de ejemplo y falla si alguna cae en otro tema
     kosmo_temas.py "pregunta" -> muestra los 5 temas con más puntos"""
import pathlib, re, sys

RAIZ = pathlib.Path(__file__).resolve().parents[2]
ARCHIVOS = [RAIZ / "bc-extension/asistente/src/Codeunits/KBAAssistantKnowledge.Codeunit.al",
            RAIZ / "bc-extension/app/src/asistente/KFAAssistantBridge.Codeunit.al"]
TEMA = re.compile(r"(?:AddTopic\('([^']+)',\s*[^,]+,|Soon\('([^']+)',)\s*'((?:[^']|'')*)',\s*'((?:[^']|'')*)'", re.S)

def normalizar(v):
    v = v.translate(str.maketrans("áéíóúÁÉÍÓÚüÜñÑ", "aeiouAEIOUuUnN")).lower()
    return "".join(c for c in v if c not in "¿?¡!.,;:()\"")

def coincide(q, w):
    if not w:
        return False
    if len(w) <= 3:
        return f" {w} " in f" {q} "
    if w in q:
        return True
    return len(w) > 5 and w.endswith("s") and w[:-1] in q

def puntos(q, titulo, claves):
    s = 0
    for w in claves.split(","):
        w = normalizar(w).strip()
        if coincide(q, w):
            s += 2 + w.count(" ")
    for w in normalizar(titulo).split(" "):
        if len(w) > 4 and w in q:
            s += 1
    return s

def temas():
    t = []
    for f in ARCHIVOS:
        for codigo, pronto, titulo, claves in TEMA.findall(f.read_text(encoding="utf-8")):
            if (codigo or pronto) != "TopicCode":
                t.append((codigo or pronto, titulo.replace("''", "'"), claves))
    return sorted(t)  # BC recorre la tabla por código y se queda con el primero de más puntos

def mejor(pregunta):
    q = normalizar(pregunta)
    return sorted(((puntos(q, ti, cl), c, ti) for c, ti, cl in temas()), key=lambda x: -x[0])

EJEMPLOS = {
    "¿Cómo importo un estado de cuenta en PDF?": "KFA-IMPORT",
    "subir el estado de cuenta del banco": "KFA-IMPORT",
    "el estado de cuenta no cuadra": "KFA-ERR-NOTTIE",
    "quiero confirmar varias tareas en bloque": "KFA-BULK",
    "¿qué tengo pendiente en la bandeja?": "KFA-INBOX",
    "¿cómo hago que el asistente lo haga solo?": "KFA-AUTONOMY",
    "aprobar desde whatsapp": "KFA-CHANNELS",
    "cambiar la clabe de un proveedor": "KFA-SENSITIVE",
    "¿puedo usar deepseek?": "KFA-AI-CHOICE",
    "probar la conexión con la IA": "KFA-TEST-AI",
    "conciliación bancaria": "BANK-REC",
    "¿cómo registro un diario general?": "GL-JOURNAL",
    "tipos de cambio": "FX-RATES",
    "balanza de comprobación": "TRIAL-BALANCE",
    "términos y condiciones": "KFA-TERMS",
    "bitácora de auditoría": "KFA-AUDIT",
    "reglas de comisiones bancarias": "KFA-BANKS",
    "hay un depósito que no está registrado en Business Central": "KFA-UNRECORDED",
    "diferencia de centavos en la conciliación": "KFA-UNRECORDED",
    "niveles de aprobación por monto": "KFA-APPROVALS",
    "¿pueden auditar mis CFDI del SAT?": "KFA-SOON-CFDI",
    "¿cómo hago un reembolso de gastos de viaje?": "KFA-SOON-EXPENSES",
    "flujo de efectivo a 13 semanas": "KFA-SOON-CASH",
    "¿cómo cierro el mes?": "PERIOD-CLOSE",
    "cierre mensual con revaluación": "KFA-SOON-CLOSE",
    "cobranza a clientes atrasados": "KFA-SOON-AR",
    "¿cuándo vence el complemento de pago?": "KFA-SOON-AR",
    "el proveedor no manda su complemento": "KFA-SOON-VENDOR-REP",
    "llegó una factura de proveedor por correo": "KFA-SOON-MAILBOX",
    "¿cómo reenvío facturas@ al buzón?": "KFA-SOON-MAILBOX",
    "el proveedor mandó el PDF sin XML": "KFA-SOON-MAILBOX",
    "el cliente me mandó su comprobante de pago": "KFA-RECEIPTS",
    "ya me pagó por SPEI, ¿cómo aplico el pago del cliente?": "KFA-RECEIPTS",
    "capturar facturas de proveedores con la recepción": "KFA-SOON-AP",
    "pedido de venta por whatsapp": "KFA-SOON-ORDERS",
    "alta de proveedores con constancia de situación fiscal": "KFA-SOON-VENDOR-ONBOARD",
    "vencimientos de contratos y seguros": "KFA-SOON-ADMIN",
    "pagos duplicados y proveedor fantasma": "KFA-SOON-FRAUD",
    "declaración de ISR y DIOT": "KFA-SOON-TAX",
}

if __name__ == "__main__":
    if len(sys.argv) > 1:
        for p, c, t in mejor(sys.argv[1])[:5]:
            print(f"{p:3} {c:16} {t}")
        sys.exit(0)
    fallas = 0
    for pregunta, esperado in EJEMPLOS.items():
        r = mejor(pregunta)
        ok = r[0][1] == esperado and r[0][0] >= 2 and (len(r) < 2 or r[1][0] < r[0][0] or r[1][1] > r[0][1])
        fallas += not ok
        print(("✓" if ok else "✗"), f"{pregunta!r:52} → {r[0][1]} ({r[0][0]})" + ("" if ok else f"; esperado {esperado}; luego {r[1][1]} ({r[1][0]})"))
    sys.exit(1 if fallas else 0)

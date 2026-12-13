# KOSMOS Fiscal AI MX

<p align="center"><img src="brand/producto-kosmos-fiscal-ai-claro.png" alt="KOSMOS Fiscal AI" width="420"></p>

Conciliación bancaria con inteligencia artificial para **Microsoft Dynamics 365 Business Central** en México.
Sube el estado de cuenta en PDF de cualquier banco; la IA lo transcribe, Business Central valida que los saldos cuadren
y propone con qué movimiento va cada renglón. Lo seguro se concilia solo; lo dudoso lo decide una persona.

*Parte de KOSMOS TEK Software Grupo.*

## Qué incluye

| Carpeta | Contenido |
|---|---|
| `bc-extension/` | Extensión AL (ediciones Completa y Lite) |
| `servicio/` | Servicio KOSMOS Fiscal AI en Go para la edición Lite: lee el PDF con Claude y no guarda nada |
| `brand/` | Logos oficiales KOSMOS TEK SOFTWARE y del producto |
| `docs/` | Documentación en PDF (`docs/KOSMOS-Fiscal-AI-MX-Documentacion.pdf`, fuente en `docs/fuente/`) y blog para kosmostek.com |
| `tools/` | Compilación AL, generación de recursos y de logos |

## Arranque rápido (Business Central)

1. Instala la extensión. La configuración inicial se carga sola (bancos de México, reglas de conceptos, niveles de
   aprobación, diario `KFA-BANCOS`) y quien instala recibe `KFA ADMIN`.
2. Abre **Configuración de KOSMOS Fiscal AI** y sigue la lista «Para empezar»: captura la llave (licencia en Lite, tu
   llave de IA en Completa) y usa **Probar conexión**.
3. En cada **cuenta bancaria**, captura la CLABE en el campo IBAN.
4. Asigna permisos: `KFA ANALYST` a quien concilia, `KFA APPROVER` a quien aprueba montos altos y `KFA BANK SENSITIVE`
   sólo a quien puede cambiar cuentas bancarias.
5. Desde la cuenta bancaria: **KOSMOS Fiscal AI → Subir estado de cuenta (PDF)**.

## Desarrollo

Ver `CLAUDE.md` para las reglas del proyecto y los comandos.

# KOSMOS Fiscal AI MX

<p align="center"><img src="brand/producto-kosmos-fiscal-ai-claro.png" alt="KOSMOS Fiscal AI" width="420"></p>

Agente contable y fiscal con inteligencia artificial para **Microsoft Dynamics 365 Business Central** en México,
en línea y on-premises. Empieza por los estados de cuenta en PDF de cualquier banco: la IA los transcribe, Business
Central valida que los saldos cuadren y propone con qué movimiento va cada renglón. Ninguna propuesta se registra sin
pasar el candado contable; lo que el agente no se ha ganado lo decide una persona, que puede aprobar desde Business
Central, correo, WhatsApp, Telegram, Slack, Google Chat, Teams o el portal.

*Parte de KOSMOS TEK Software Grupo.*

> **Producto aparte de KOSMOS Gastos.** Los gastos y reembolsos de empleados viven en KOSMOS Gastos; aquí sólo llegan
> sus pagos por API para conciliarlos, igual que los de KOSMOS Nómina y KOSMOS Impuestos.
>
> Estado en breve: [`docs/ESTADO.md`](docs/ESTADO.md) · Diagramas de sistema e interacción: [`docs/diagramas/`](docs/diagramas/)

## Qué incluye

| Carpeta | Contenido |
|---|---|
| `bc-extension/` | Extensión AL (Suscripción y Licencia empresarial, un solo código) |
| `servicio/` | Servicio KOSMOS Fiscal AI en Go: IA administrada, licencias y relevo de aprobaciones multicanal |
| `brand/` | Logos oficiales KOSMOS TEK SOFTWARE y del producto |
| `docs/` | Documentación en PDF (`docs/KOSMOS-Fiscal-AI-MX-Documentacion.pdf`, fuente en `docs/fuente/`) y blog para kosmostek.com |
| `tools/` | Compilación AL, generación de recursos, logos, maquetas, diagramas y el Word |

## Arranque rápido (Business Central)

1. Instala la extensión. La configuración inicial se carga sola (bancos de México, reglas de conceptos, niveles de
   aprobación, diario `KFA-BANCOS`) y quien instala recibe `KFA ADMIN`.
2. Abre **Configuración de KOSMOS Fiscal AI** y sigue la lista «Para empezar»: captura la llave (tu licencia KOSMOS o la
   llave de tu IA) y usa **Probar conexión**.
3. En cada **cuenta bancaria**, captura la CLABE en el campo IBAN.
4. Asigna permisos: `KFA ANALYST` a quien concilia, `KFA APPROVER` a quien aprueba montos altos y `KFA BANK SENSITIVE`
   sólo a quien puede cambiar cuentas bancarias.
5. Desde la cuenta bancaria: **KOSMOS Fiscal AI → Subir estado de cuenta (PDF)**.
6. Opcional: en **Canales de los aprobadores** registra el correo, WhatsApp o Telegram de cada aprobador, y revisa la
   **Bandeja KOSMOS AI** para confirmar o corregir lo que propone.

## Desarrollo

Ver `CLAUDE.md` para las reglas del proyecto y los comandos.

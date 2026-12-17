# KOSMOS Fiscal AI MX · Plan maestro

> Documento interno de KOSMOS TEK (socios). Parte de KOSMOS TEK Software Grupo.
> Fecha: 14 dic 2026. Aprobado para construir. El documento completo (Word) es
> `docs/KOSMOS-Fiscal-AI-MX-Diseno-de-la-solucion.docx`, generado con `node tools/docs/diseno-word.js`.

## 1. Idea en una frase

Un **agente contable y fiscal mexicano** dentro de Business Central, en línea **y on-premises**, que hace el trabajo y
deja a las personas (contador, contralor, tesorero, CxC, CxP, abogado) sólo las excepciones, **sin hacer un asiento mal**.

- **On-premises no tiene Copilot ni agentes de Microsoft.** Ahí entramos nosotros con la IA que el cliente quiera,
  incluida una IA local que no sale de su red.
- **En línea, a quien no le gusta Copilot**, le damos Claude, OpenAI, Gemini, Grok, Mistral, DeepSeek o la suya.
- **Los agentes de Microsoft** (pedidos de venta y cuentas por pagar) son una ayuda genérica. No traen CFDI,
  complementos de pago, 69-B, DIOT ni contabilidad electrónica, no funcionan on-premises y sólo usan su propia IA.

## 2. Configuración simple; lo demás lo hace la IA

- **Un botón: «Cargar configuración inicial».** Corre también al instalar y al actualizar, y carga:
  - umbrales;
  - bancos y reglas;
  - niveles de aprobación;
  - autonomía por proceso;
  - cuentas protegidas tomadas de los grupos contables estándar;
  - la cola de aprobaciones.
- **El cliente no configura cuentas una por una.** El agente usa los grupos contables estándar de Business Central y
  aprende de las confirmaciones.
- **Las reglas se escriben en español** («la gasolina va a 6110-02 con la dimensión del vehículo»). La IA las
  convierte en reglas fijas que luego corren sin IA: son más baratas y no se equivocan.

## 3. Cómo trabaja el agente (técnicas)

Del diseño de los agentes de Business Central tomamos lo que funciona. Todo lo que sigue ya está construido:

| Técnica | Microsoft | KOSMOS Fiscal AI MX |
|---|---|---|
| El agente es un usuario con permisos propios | Sí | Permiso `KFA AGENT`: propone y prepara, nunca aprueba, paga ni toca bancos |
| Tareas con línea de tiempo | Sí | `KFA Agent Task` y `KFA Agent Task Step` (como la guía de una paquetería) |
| «Necesita tu atención» y confirmar | Sí | Bandeja KOSMOS AI: Confirmar, Corregir, Rechazar, Dar instrucción |
| Instrucciones en lenguaje natural | Sí | «Dar instrucción» y reglas en español |
| Filtro de relevancia de correos y adjuntos | Sí | Buzón único: sólo procesa lo que es de su módulo y archiva el resto con el motivo |
| No registra: deja documentos sin registrar | Sí (CxP) | Igual, y además el **candado contable** |
| Proveedor nuevo bloqueado hasta revisión | Sí | Igual en «Alta de proveedores» |
| **Autonomía ganada y medida** | No | Racha de aciertos por proceso; se pierde con un error |
| **Muestreo del contador** | No | Un % de lo automático se revisa; un error lo revierte y quita la autonomía |
| **Cambio de IA = vuelve a aprender** | No | La huella proveedor\|modelo se guarda con la autonomía |
| On-premises e IA a elección | No | Sí |

## 4. El candado: la IA nunca hace un asiento mal

Está en `KFA Posting Guard`. Se ejecuta antes de crear cualquier diario y es determinista, sin IA:

1. **La IA sólo clasifica.** Los importes, el IVA y las retenciones los calcula el código desde el XML o el movimiento
   bancario.
2. **El asiento cuadra** y los cargos suman exactamente el total del documento de origen, al centavo.
3. **Cada cuenta se revisa:**
   - que exista;
   - que sea de registro;
   - que no esté bloqueada;
   - que permita registro directo;
   - que no esté protegida. Las cuentas de bancos, clientes, proveedores, empleados e IVA se cargan solas de los
     grupos contables.
4. **La fecha** está dentro del periodo permitido.
5. **Las dimensiones** cumplen las reglas de registro.
6. **Una cuenta que no se usó en un año** nunca va sola.
7. **Autonomía ganada.** Todo empieza en «Aprendiendo» y pasa a «Automático» tras N aciertos seguidos: 100 en bancos y
   200 en lo demás.
   - Pagos, cierre, alta de proveedores, compras y antifraude **nunca se gradúan solos**.
   - Tienen tope de importe y muestreo.
8. **Segregación de funciones también para la IA:**
   - quien solicita no aprueba;
   - nadie aprueba dos niveles;
   - la IA no aprueba ni paga.

## 5. Aprobaciones sin depender de Teams

- **Canales por aprobador:**
  - correo, con la cuenta de la empresa (Microsoft 365, Gmail o SMTP);
  - WhatsApp;
  - Telegram;
  - Slack;
  - Google Chat;
  - Teams;
  - portal KOSMOS;
  - siempre también dentro de Business Central.
- **Cómo se decide fuera:**
  - el enlace es personal, sirve una sola vez y vence (72 h por defecto);
  - abrirlo no decide nada; la decisión es un botón dentro de la página;
  - KOSMOS sólo guarda el hash del token.
- **Business Central jala las decisiones** cada 5 minutos con la cola de proyectos y las vuelve a validar con sus
  reglas. No necesita estar expuesto a internet, así que funciona on-premises.
- **Lo que nunca se aprueba fuera:**
  - los cambios de cuentas bancarias;
  - lo que pase del tope de importe configurado.

## 6. Alcance completo

**Estado:**
- **Hecho:** compila y tiene pruebas.
- **Siguiente:** en construcción.
- **Después:** fases 2 y 3.

| # | Módulo | Qué hace la IA por el usuario | Estado |
|---|---|---|---|
| 0 | Núcleo del agente | Tareas, candado contable, autonomía, muestreo, bitácora, permisos | Hecho |
| 0 | Aprobaciones multicanal | Correo, WhatsApp, Telegram, Slack, Google Chat, Teams y portal | Hecho |
| 0 | Multi-IA | Servicio KOSMOS; licencia empresarial con Claude, OpenAI, Azure, Gemini, Grok, Mistral, DeepSeek (**no recomendado**, a discreción del cliente y con consentimiento), local u otra | Hecho |
| 0 | Términos y condiciones obligatorios | Cada persona los acepta por versión; sin aceptarlos no se continúa; evidencia en BC y en el servicio | Hecho |
| 1 | Bancos | Lee PDF de todas las cuentas; detecta depósitos sin capturar; propone qué hacer con las diferencias; hace asientos; concilia | Hecho (lectura, conciliación conectada a la bandeja, depósitos y cargos sin capturar, diferencias con ajuste, autonomía, muestreo y candado) |
| 2 | Auditoría de CFDI contra Business Central | Descarga masiva con e.Firma; cruce de ingresos, egresos, pagos y nómina; IVA, IEPS y retenciones; duplicados; 69-B; complementos faltantes | Siguiente |
| 3 | Cuentas por pagar sin captura | Lee XML y PDF del correo; empata OC y recepción; deja la factura lista; redacta el correo de diferencias | Hecho (empata por la recepción u orden que menciona el XML o por importe con tolerancia; factura o nota de crédito de compra lista con líneas, folio y UUID; correo de diferencias; aprende del proveedor y la recepción con «Dar instrucción»; el PDF o la foto sin XML se lee con IA, siempre con duda y el correo para pedir el XML) |
| 4 | Cobranza y complementos de pago | Predice atrasos; envía recordatorios con PDF, XML y estado de cuenta; lee comprobantes; prepara el cobro; timbra el complemento | Hecho (complementos con fecha límite del SAT y timbrado desde la tarea; recordatorios de vencidas y preventivos por cliente tardado, con XML y PDF; comprobantes de pago del cliente leídos con IA y cobro en el diario aplicado a sus facturas). Pendiente: estado de cuenta del cliente adjunto al recordatorio |
| 5 | Complementos de proveedores | Exige el complemento del proveedor y bloquea su siguiente pago | Hecho (lo pide por correo, registro del XML tipo P por RFC e importe, candado de pagos configurable, apagado de fábrica) |
| 6 | Gastos y reembolsos | Separa hojas con varios tickets; lee; factura; arma la hoja del empleado; aplica presupuesto y topes; hace el asiento; paga con la quincena | Siguiente (reusa la lógica de lectura y autofactura) |
| 7 | KOSMOS Impuestos (Hoja de Ayuda) | Envía pólizas y CFDI; prepara ISR, IVA, DIOT, contabilidad electrónica, NIF y 69-B | Siguiente (conector) |
| 8 | Buzón único | facturas@ clasifica todo y lo manda a su módulo, con filtro de relevancia | Hecho (entrada por API para el lector de correo, subida a mano; clasifica facturas, notas de crédito, complementos, nómina, propios, de otra empresa, duplicados y PDF con o sin XML; facturas@ por reenvío al servicio KOSMOS, que guarda los adjuntos cifrados y BC recoge cada 10 minutos) |
| 9 | Reglas en español | El contador escribe y la IA compila la regla | Siguiente |
| 10 | Flujo de efectivo a 13 semanas y propuesta de pagos | Cobros probables, pagos, nómina e impuestos; layout bancario | Después |
| 11 | Antifraude | Cambio de CLABE por correo, pagos duplicados, proveedor fantasma, compras partidas, prueba de Benford | Después |
| 12 | Cierre mensual autónomo | Tipo de cambio de Banxico, revaluación, provisiones, depreciación, balanza previa | Después |
| 13 | Pedidos de venta desde correo o WhatsApp | La OC en PDF del cliente se convierte en pedido | Después |
| 14 | Asistente de Dirección Financiera | Preguntas en lenguaje natural desde Business Central, WhatsApp, Slack, Google Chat o Teams (MCP / API) | Después |
| 15 | Compras e inventario predictivo | Rotación, temporada (Buen Fin, diciembre) y tiempos reales de cada proveedor; sugiere OC | Después |
| 16 | Simulador del SAT y expediente de materialidad | Discrepancia fiscal, deducciones sin pago y defensa ante el 69-B | Después |
| 17 | Alta de proveedores con IA | Constancia de situación fiscal, opinión 32-D y titularidad de la CLABE | Después |
| 18 | Comercio exterior, activos fijos, intercompañías, contratos y reporte para el consejo | — | Después |

**Asistente de Administración** (en muchas empresas reporta al director de finanzas): agrupa 16, 17 y 18 más vencimientos de contratos, seguros, licencias y arrendamientos, compras de servicios y control de gastos. Propone y prepara; una persona aprueba.

## 7. Modelo comercial (interno, entre socios)

### 7.1 Suscripción (renta + servicio Go)

- **La IA la elige y administra KOSMOS.** Los tokens van incluidos con nuestra ganancia y el cliente no elige el modelo.
- **La seguridad y la lógica clave viven en el servicio Go.** Si el cliente no paga (por ejemplo, dos meses) o consume de
  más sin pagar, la licencia se marca `suspendida` y en un minuto se detiene todo: lectura, cruces, complementos,
  cobranza y aprobaciones.
  - La extensión muestra un mensaje neutro.
  - Los datos del cliente no se tocan.
  - También se puede cortar un solo módulo.
- **Nombres al cliente.** Nunca decimos «Lite»: el `app.json`, la configuración y los archivos ya dicen
  «Suscripción» y «Licencia empresarial».

| | KOSMOS AI MX Professional | KOSMOS AI MX Premium | KOSMOS AI MX Corporate |
|---|---|---|---|
| RFC | 1 | 3 | hasta 10 |
| Tickets de gastos al mes | 400 | 1,000 | 2,000 |
| Páginas de estados de cuenta | 300 | 900 | 2,500 |
| Facturas de proveedor | 200 | 600 | 2,000 |
| CFDI auditados (descarga masiva incluida) | 1,500 | 5,000 | 15,000 |
| Consultas al Asistente de Dirección Financiera | 100 | 300 | 1,000 |
| KOSMOS Impuestos por RFC (Hoja de Ayuda, DIOT, contabilidad electrónica, NIF, 69-B) | ✓ | ✓ | ✓ |
| **Precio al mes + IVA** | **$12,900** | **$26,900** | **$52,900** |

- **Cuotas del mes:** no se acumulan.
- **Excedentes:**
  - ticket: $3.50;
  - página: $4;
  - factura de proveedor: $4;
  - CFDI auditado: $0.40;
  - consulta al Asistente de Dirección Financiera: $6.
- **Paquete de evento:** 1,000 tickets por $2,990, válido 12 meses.
- **RFC adicional:** $3,490.
- **Pago anual:** 2 meses gratis.

**Margen estimado en el mes pico** (todo consumido): 85 %, 81 % y 74 %. En un mes normal, alrededor de 90 %.

### 7.2 Licencia empresarial (el cliente pone su IA)

- **Pago único caro.** Instalamos la extensión y el cliente **nunca recibe el código ni el `.app`**.
- **La IA la contrata y la paga el cliente** con su proveedor.

| | hasta 1 RFC | hasta 3 RFC | hasta 10 RFC |
|---|---|---|---|
| Propuesta anterior (licencia) | $390,000 | $690,000 | $1,290,000 |
| **Propuesta recomendada (licencia), por decidir** | **$290,000** | **$490,000** | **$890,000** |
| Implementación (desde) | $90,000 | $150,000 | $250,000 |
| Mantenimiento opcional al año (20 %) | $58,000 | $98,000 | $178,000 |

- **Los tokens nunca estuvieron en el precio.** La propuesta anterior equivalía a ~3 años de la parte de software de la
  suscripción; la recomendada, a ~2 años, porque el cliente también paga su IA y la implementación.
- **Uso ilimitado**: en la licencia empresarial no hay cuotas, porque la IA la paga el cliente.

- **El mantenimiento incluye:**
  - versiones nuevas de Business Central;
  - cambios del SAT y la reforma 2027;
  - módulos nuevos;
  - soporte.
- **Sin mantenimiento, en línea:** Microsoft actualiza Business Central dos veces al año. Una extensión sin mantenimiento
  puede dejar de funcionar en una actualización mayor. Esto se pone por escrito en el contrato.
- **KOSMOS Impuestos (Hoja de Ayuda) es un portal SaaS.** En la licencia empresarial va incluido 12 meses y después se
  cobra a precio de lista.
- **Protección del código, siendo honestos:**
  - En línea la protegemos con `resourceExposurePolicy` y la instalación por nosotros.
  - En on-premises el cliente controla el servidor y no hay protección técnica perfecta. La defensa es el contrato, la
    llave de licencia por tenant y empresa, y que lo que más valor tiene (reglas aprendidas, prompts actualizados,
    relevo de aprobaciones y descarga masiva) mejora con el mantenimiento.

## 8. Agentes de Microsoft y MCP (recomendación)

- **No construimos sobre los agentes de Microsoft.** Sólo existen en línea, usan sólo su IA y cobran créditos de
  Copilot. Nuestro motor es AL más la cola de proyectos: flujos deterministas con llamadas puntuales a la IA, que
  funcionan on-premises.
- **Convivimos con ellos.** Si el cliente usa el agente de cuentas por pagar de Microsoft, nuestra auditoría de CFDI
  revisa sus borradores.
- **MCP sólo de lectura (fase 3)** para el Asistente de Dirección Financiera, desde el servicio Go. En on-premises se instala en el servidor
  del cliente. Nunca registra ni paga.
- **Nombre frente al cliente**: «Bandeja KOSMOS AI», no «agente» (por decidir).

## 9. Próximo paso de construcción

1. ~~Depósitos sin capturar y diferencias.~~ **Hecho** (dic 2026): `KFA Unrecorded Mgt` identifica al cliente o
   proveedor por su factura abierta y propone el cobro o el pago; las diferencias pequeñas se ajustan a la cuenta para
   diferencias y, ya registradas, se concilian junto con el movimiento original. Cobros y pagos aprenden su propia
   autonomía (procesos Cobranza y Cuentas por pagar). Pruebas en `KFA Unrecorded Tests`.
2. **Auditoría de CFDI y descarga masiva.** La e.Firma va cifrada en la extensión y cada solicitud se autoriza con el
   servicio Go.
3. ~~Cobranza y complementos de pago.~~ **Hecho** (dic 2026): `KFA Collections Mgt` revisa una vez al día los cobros
   de facturas PPD sin complemento (fecha límite del SAT; una persona timbra desde la tarea), prepara recordatorios de
   cobranza con XML y PDF y lleva la tabla de complementos de proveedores con su candado de pagos opcional. Pruebas en
   `KFA Collections Tests`.
4. ~~Cuentas por pagar sin captura y buzón único.~~ **Hecho** (dic 2026): `KFA Payables Mgt` recibe cada archivo en
   el Buzón único (página, API `mailboxItems` o subida a mano), lo clasifica y empata las facturas de proveedores con
   lo recibido y no facturado; al confirmar deja la factura o nota de crédito de compra lista (nunca registra). Pruebas
   en `KFA Payables Tests`.
   Después (dic 2026): `KFA Mailbox Pull` recoge facturas@ del servicio KOSMOS cada 10 minutos; un PDF o foto sin XML
   se lee con IA (`/v1/documentos/leer` o la IA de la empresa) y `KFA Customer Receipt Mgt` convierte el comprobante de
   pago de un cliente en el cobro del diario aplicado a sus facturas. Pruebas en `KFA Mailbox AI Tests`.
5. **Gastos y reembolsos con lectura de hojas con varios tickets.**
6. **Conector a KOSMOS Impuestos.**

Cada módulo se suscribe a `OnExecuteTask` y `OnRevertTask` del agente, usa el candado contable y respeta la autonomía
de su proceso.

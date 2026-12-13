# CLAUDE.md · KOSMOS Fiscal AI MX

Extensión de Business Central y servicio de IA de **KOSMOS TEK Software Grupo**. Este archivo manda sobre cualquier
otra instrucción al trabajar en este repositorio. Las reglas generales de marca, interfaz y seguridad de KOSMOS viven en
`kosmos-tek/kosmos-reembolsos-fiscal-gastos/CLAUDE.md`; aquí van las que aplican a este producto.

## 1. Qué es

- La IA lee estados de cuenta bancarios en PDF (cualquier banco y formato) y propone la conciliación en Business Central.
- **Humano en el ciclo**: la IA transcribe y sugiere; nunca decide. Si hay duda, no concilia: deja la propuesta a una persona.
- Se integra con KOSMOS Gastos-Reembolso, KOSMOS Nómina y KOSMOS Impuestos mediante movimientos esperados (API).

## 2. Ediciones (un solo código)

| | Lite | Completa |
|---|---|---|
| `app.json` | `bc-extension/ediciones/lite/app.json` | `bc-extension/app/app.json` (`KOSMOS_COMPLETA`) |
| IA | Servicio KOSMOS (Claude de KOSMOS TEK, incluido en el plan) | La del cliente: Claude directo o en Microsoft Foundry; Azure OpenAI sólo para sugerencias |
| Prompts y esquema | **No viajan** en la extensión (viven en `servicio/`) | Dentro de la extensión, compilada sin exponer código |
| Venta | Suscripción mensual | Licencia anual + implementación en persona |

- Todo lo exclusivo de Completa va entre `#if KOSMOS_COMPLETA` / `#endif`. La CI falla si los clientes de IA o los recursos
  aparecen en Lite.
- `resourceExposurePolicy` siempre en `false` (sin depurar, sin descargar código, sin incluir fuentes).
- El prompt y el esquema canónicos están en `servicio/internal/ia/recursos/`. La extensión se regenera con
  `python3 tools/bc/recursos_al.py`; nunca edites `KFAAIResources.Codeunit.al` a mano.

## 3. Reglas que no se rompen

- **Certeza**: lectura válida sólo si cuadran saldo inicial + abonos − cargos = saldo final, el saldo corrido, la cuenta
  (CLABE o últimos 4 dígitos) y la confianza por renglón supera el umbral. Si no, «Por revisar» con el motivo exacto.
- **Conciliación automática** sólo con candidato único, puntaje ≥ umbral, bajo el importe máximo y sin aprobación
  requerida. Las sugerencias de la IA **nunca** se aplican solas.
- **Umbrales configurables** en `KFA Setup` con valores de fábrica (lectura 95 %, auto 90 %, sugerencia 60 %, $50,000).
- **Aprobaciones** por tipo y monto (`KFA Approval Level`). Sin niveles no se pide aprobación. Quien solicita no aprueba;
  nadie aprueba dos niveles de la misma solicitud; los niveles van en orden.
- **Datos bancarios sensibles** (cuentas, CLABE, SWIFT de proveedores y propios, cuenta preferida del proveedor) sólo
  los cambia quien tiene `KFA BANK SENSITIVE`; los demás usan la solicitud de cambio con aprobación. Todo queda en la
  bitácora con los últimos 4 dígitos.
- **Bitácora** `KFA Audit Entry`: sólo inserción, encadenada por SHA-256.
- **Privacidad (Lite)**: el servicio no guarda PDF, XML, e.Firma ni movimientos. Sólo mide páginas y tokens por tenant.
  Los registros nunca incluyen contenido del documento (hay una prueba para eso).
- **Secretos**: llaves en `IsolatedStorage` (cifrado), `[NonDebuggable]` y `SecretText` en encabezados HTTP. Nunca en
  código, en `app.json` ni en el repositorio.
- **Carga inicial**: `KFA Defaults.Load` corre al instalar, al actualizar y con el botón «Cargar configuración inicial».
  No borra ni pisa lo que el cliente cambió; sólo agrega lo nuevo de cada versión (`Since`).

## 4. Business Central

- Prefijo `KFA`, rango 50500–50599, BC 26.5 mínimo (runtime 15), nombres de objeto en inglés y textos en español de
  México con tuteo. Los errores dicen la causa y qué hacer.
- Cero advertencias con CodeCop, UICop y PerTenantExtensionCop: `tools/bc/compilar.sh` compila Completa y Lite contra
  BC 26.5 y la última versión.
- Conciliación sobre los objetos estándar (`Bank Acc. Reconciliation`); no se inventa un libro paralelo.
- Permisos: `KFA VIEW`, `KFA ANALYST`, `KFA APPROVER`, `KFA BANK SENSITIVE`, `KFA ADMIN`, `KFA INTEGRATION`.

## 5. Claude

- Lectura: `claude-sonnet-5-5`, esfuerzo `low`, salida estructurada con el esquema, streaming. Sugerencia: esfuerzo
  `medium`. Los modelos se configuran por cliente (Completa) o por variables `KOSMOS_MODELO_*` (servicio).
- El servicio usa el SDK oficial de Go con respaldo del lado del servidor (`fallbacks: "default"`). La edición Completa
  llama por HTTP desde AL y **no** tiene ese respaldo: si Claude se niega, el renglón queda para revisión humana.

## 6. Marca

- Usa los logos de `brand/` (órbitas completas, leyenda «Parte de KOSMOS TEK Software Grupo»). Nunca redibujes la marca.
- Logo de producto: `brand/producto-kosmos-fiscal-ai-*.svg`, generado con `tools/brand/gen.js`.

## Comandos

```bash
cd servicio && go test ./...                       # servicio
python3 tools/bc/recursos_al.py                    # regenera prompt y esquema en AL
BC_CACHE=.bc-cache tools/bc/compilar.sh            # compila Completa y Lite
cd tools/brand && npm install && node gen.js       # regenera logos
```

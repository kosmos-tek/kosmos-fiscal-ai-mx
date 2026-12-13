#if KOSMOS_COMPLETA
// ARCHIVO GENERADO por tools/bc/recursos_al.py desde servicio/internal/ia/recursos. No lo edites a mano.
/// <summary>Prompt y esquema JSON con que la IA lee los estados de cuenta (sólo edición Completa).</summary>
codeunit 50515 "KFA AI Resources"
{
    Access = Internal;

    /// <summary>Esquema JSON de la salida estructurada.</summary>
    procedure StatementSchema(): Text
    var
        Builder: TextBuilder;
    begin
        Builder.AppendLine('{');
        Builder.AppendLine('  "type": "object",');
        Builder.AppendLine('  "additionalProperties": false,');
        Builder.AppendLine('  "required": ["es_estado_de_cuenta", "banco", "numero_cuenta", "clabe", "moneda", "periodo_inicio", "periodo_fin", "saldo_inicial", "saldo_final", "total_cargos", "total_abonos", "movimientos", "advertencias"],');
        Builder.AppendLine('  "properties": {');
        Builder.AppendLine('    "es_estado_de_cuenta": { "type": "boolean", "description": "false si el documento no es un estado de cuenta bancario" },');
        Builder.AppendLine('    "banco": { "type": "string", "description": "Nombre corto del banco, por ejemplo BBVA, Banorte, Santander" },');
        Builder.AppendLine('    "numero_cuenta": { "type": "string", "description": "Número de cuenta tal como aparece (puede venir enmascarado)" },');
        Builder.AppendLine('    "clabe": { "type": "string", "description": "CLABE de 18 dígitos o cadena vacía" },');
        Builder.AppendLine('    "moneda": { "type": "string", "description": "MXN, USD o EUR" },');
        Builder.AppendLine('    "periodo_inicio": { "type": "string", "description": "AAAA-MM-DD" },');
        Builder.AppendLine('    "periodo_fin": { "type": "string", "description": "AAAA-MM-DD" },');
        Builder.AppendLine('    "saldo_inicial": { "type": "number" },');
        Builder.AppendLine('    "saldo_final": { "type": "number" },');
        Builder.AppendLine('    "total_cargos": { "type": "number", "description": "Total de cargos que declara el banco en el resumen; 0 si no lo declara" },');
        Builder.AppendLine('    "total_abonos": { "type": "number", "description": "Total de abonos que declara el banco en el resumen; 0 si no lo declara" },');
        Builder.AppendLine('    "movimientos": {');
        Builder.AppendLine('      "type": "array",');
        Builder.AppendLine('      "items": {');
        Builder.AppendLine('        "type": "object",');
        Builder.AppendLine('        "additionalProperties": false,');
        Builder.AppendLine('        "required": ["fecha", "descripcion", "referencia", "cargo", "abono", "saldo", "tiene_saldo", "pagina", "confianza"],');
        Builder.AppendLine('        "properties": {');
        Builder.AppendLine('          "fecha": { "type": "string", "description": "AAAA-MM-DD" },');
        Builder.AppendLine('          "descripcion": { "type": "string" },');
        Builder.AppendLine('          "referencia": { "type": "string", "description": "Referencia, folio, clave de rastreo SPEI o cadena vacía" },');
        Builder.AppendLine('          "cargo": { "type": "number", "description": "Retiro, positivo; 0 si es abono" },');
        Builder.AppendLine('          "abono": { "type": "number", "description": "Depósito, positivo; 0 si es cargo" },');
        Builder.AppendLine('          "saldo": { "type": "number", "description": "Saldo después del movimiento; 0 si el renglón no lo muestra" },');
        Builder.AppendLine('          "tiene_saldo": { "type": "boolean" },');
        Builder.AppendLine('          "pagina": { "type": "integer" },');
        Builder.AppendLine('          "confianza": { "type": "integer", "description": "0 a 100: qué tan seguro estás de haber leído bien este renglón" }');
        Builder.AppendLine('        }');
        Builder.AppendLine('      }');
        Builder.AppendLine('    },');
        Builder.AppendLine('    "advertencias": { "type": "array", "items": { "type": "string" }, "description": "Dudas de lectura en español: renglones ilegibles, páginas faltantes, montos dudosos" }');
        Builder.AppendLine('  }');
        Builder.AppendLine('}');
        exit(Builder.ToText());
    end;

    /// <summary>Instrucciones de sistema para transcribir el estado de cuenta.</summary>
    procedure StatementPrompt(): Text
    var
        Builder: TextBuilder;
    begin
        Builder.AppendLine('Eres el lector de estados de cuenta bancarios de KOSMOS Fiscal AI para empresas en México.');
        Builder.AppendLine('');
        Builder.AppendLine('Tu trabajo es transcribir, no interpretar. Lee el PDF completo y devuelve cada movimiento exactamente como lo muestra el banco, en el orden en que aparece.');
        Builder.AppendLine('');
        Builder.AppendLine('Reglas:');
        Builder.AppendLine('- Un renglón del estado de cuenta es un movimiento. Si la descripción ocupa varias líneas, júntalas en una sola descripción.');
        Builder.AppendLine('- Cargos son retiros y pagos (salen de la cuenta). Abonos son depósitos (entran). Escribe ambos como números positivos sin signo, sin comas y con punto decimal.');
        Builder.AppendLine('- No inventes movimientos ni saldos. Si un monto no se lee, transcribe lo que veas, baja la confianza de ese renglón y explica la duda en advertencias.');
        Builder.AppendLine('- No incluyas como movimientos los renglones de resumen, saldos promedio, totales, publicidad ni avisos legales.');
        Builder.AppendLine('- La confianza (0 a 100) mide qué tan seguro estás de la fecha y del monto de ese renglón; 100 sólo si los leíste sin ninguna duda.');
        Builder.AppendLine('- Las fechas van en formato AAAA-MM-DD; si el banco omite el año, tómalo del periodo del estado de cuenta.');
        Builder.AppendLine('- La referencia es el folio, número de cheque, referencia numérica o clave de rastreo SPEI; cadena vacía si no hay.');
        Builder.AppendLine('- Si el documento no es un estado de cuenta bancario, responde es_estado_de_cuenta = false y deja movimientos vacío.');
        Builder.AppendLine('- Las advertencias se escriben en español de México, breves y concretas (por ejemplo: «Página 3: el monto del renglón del 14 de marzo está cortado»).');
        exit(Builder.ToText());
    end;
}
#endif

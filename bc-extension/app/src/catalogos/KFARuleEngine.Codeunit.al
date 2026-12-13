/// <summary>Clasifica cada movimiento con las reglas de concepto (texto sin acentos y en mayúsculas).</summary>
codeunit 50516 "KFA Rule Engine"
{
    Access = Internal;

    procedure Classify(var StatementLine: Record "KFA Statement Line"; BankCode: Code[10])
    var
        ConceptRule: Record "KFA Concept Rule";
        Normalized: Text;
    begin
        Normalized := Normalize(StatementLine.Description + ' ' + StatementLine.Reference);
        ConceptRule.SetCurrentKey(Priority);
        ConceptRule.SetRange(Enabled, true);
        if ConceptRule.FindSet() then
            repeat
                if (ConceptRule."Bank Code" = '') or (ConceptRule."Bank Code" = BankCode) then
                    if (ConceptRule."Text Contains" <> '') and Normalized.Contains(Normalize(ConceptRule."Text Contains")) then begin
                        StatementLine."Concept Type" := ConceptRule."Concept Type";
                        StatementLine."Suggested G/L Account" := ConceptRule."G/L Account No.";
                        exit;
                    end;
            until ConceptRule.Next() = 0;
    end;

    /// <summary>Mayúsculas, sin acentos y con espacios simples.</summary>
    procedure Normalize(Value: Text): Text
    begin
        Value := UpperCase(Value);
        Value := ConvertStr(Value, 'ÁÉÍÓÚÜÑ', 'AEIOUUN');
        while Value.Contains('  ') do
            Value := Value.Replace('  ', ' ');
        exit(Value.Trim());
    end;

    /// <summary>¿El concepto se contabiliza directo a una cuenta (comisión, IVA, intereses, ISR) en vez de conciliarse?</summary>
    procedure IsDirectPosting(ConceptType: Enum "KFA Concept Type"): Boolean
    begin
        exit(ConceptType in [ConceptType::"Bank Fee", ConceptType::"VAT on Fee", ConceptType::Interest, ConceptType::"Withheld ISR"]);
    end;
}

/// <summary>Reglas deterministas para clasificar los movimientos del banco.</summary>
page 50502 "KFA Concept Rules"
{
    Caption = 'Reglas de conceptos';
    PageType = List;
    SourceTable = "KFA Concept Rule";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(Code; Rec."Code")
                {
                    ToolTip = 'Identificador de la regla.';
                }
                field(Priority; Rec.Priority)
                {
                    ToolTip = 'Las reglas se aplican de menor a mayor prioridad; gana la primera que coincide.';
                }
                field(Enabled; Rec.Enabled)
                {
                    ToolTip = 'Sólo se aplican las reglas activas.';
                }
                field(BankCode; Rec."Bank Code")
                {
                    ToolTip = 'Déjalo vacío para todos los bancos, o elige un banco si el texto sólo aplica a ese banco.';
                }
                field(TextContains; Rec."Text Contains")
                {
                    ToolTip = 'Texto que debe aparecer en el concepto o la referencia del banco (sin importar acentos ni mayúsculas).';
                }
                field(ConceptType; Rec."Concept Type")
                {
                    ToolTip = 'Tipo de movimiento. Comisiones, IVA de comisiones, intereses e ISR retenido se proponen en el diario.';
                }
                field(GLAccountNo; Rec."G/L Account No.")
                {
                    ToolTip = 'Cuenta contable de tu catálogo a la que va este concepto.';
                }
                field(SATAccountHint; Rec."SAT Account Hint")
                {
                    ToolTip = 'Código agrupador del SAT sugerido. Valídalo con tu contador.';
                }
            }
        }
    }

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
    end;
}

/// <summary>Niveles de aprobación por tipo y monto. Sin niveles, no se pide aprobación.</summary>
page 50503 "KFA Approval Levels"
{
    Caption = 'Niveles de aprobación';
    PageType = List;
    SourceTable = "KFA Approval Level";
    ApplicationArea = All;
    UsageCategory = Administration;
    AdditionalSearchTerms = 'aprobaciones, autorización, montos, flujos';

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(ApprovalType; Rec."Approval Type")
                {
                    ToolTip = 'Qué se aprueba: conciliaciones, lecturas o cambios de cuenta bancaria.';
                }
                field(LevelNo; Rec."Level No.")
                {
                    ToolTip = 'Los niveles se deciden en orden: primero el 1, luego el 2.';
                }
                field(MinAmount; Rec."Min. Amount")
                {
                    ToolTip = 'A partir de qué monto se exige este nivel. 0 = siempre.';
                }
                field(ApproverUserID; Rec."Approver User ID")
                {
                    ToolTip = 'Quién aprueba. Vacío = cualquiera con el permiso KFA APPROVER (nunca quien solicitó).';
                }
                field(SubstituteUserID; Rec."Substitute User ID")
                {
                    ToolTip = 'Suplente para vacaciones o ausencias.';
                }
                field(Description; Rec."Description")
                {
                    ToolTip = 'Para qué sirve este nivel.';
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

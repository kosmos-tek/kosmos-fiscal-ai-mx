/// <summary>Cuentas que el agente nunca mueve directo.</summary>
page 50515 "KFA Account Guards"
{
    Caption = 'Cuentas protegidas del asistente';
    PageType = List;
    SourceTable = "KFA Account Guard";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Accounts)
            {
                field(GLAccountNo; Rec."G/L Account No.") { ToolTip = 'Cuenta contable protegida.'; }
                field(Reason; Rec.Reason) { ToolTip = 'Por qué se protege.'; }
                field(LoadedByDefault; Rec."Loaded By Default") { ToolTip = 'Se cargó con la configuración inicial.'; }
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

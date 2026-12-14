/// <summary>Línea de tiempo de una tarea (como el rastreo de una paquetería).</summary>
page 50513 "KFA Agent Task Steps"
{
    Caption = 'Línea de tiempo de la tarea';
    PageType = List;
    SourceTable = "KFA Agent Task Step";
    ApplicationArea = All;
    UsageCategory = None;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Steps)
            {
                field(CreatedAt; Rec."Created At") { ToolTip = 'Cuándo.'; }
                field(Kind; Rec.Kind) { ToolTip = 'Tipo de paso.'; }
                field(Description; Rec.Description) { ToolTip = 'Qué pasó.'; }
                field(UserID; Rec."User ID") { ToolTip = 'Usuario.'; }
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

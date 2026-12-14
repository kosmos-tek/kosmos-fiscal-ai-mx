/// <summary>Catálogo de bancos por código de CLABE.</summary>
page 50501 "KFA Mexican Banks"
{
    Caption = 'Bancos de México';
    PageType = List;
    SourceTable = "KFA Mexican Bank";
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
                    ToolTip = 'Código del banco ante Banxico: los 3 primeros dígitos de la CLABE.';
                }
                field(ShortName; Rec."Short Name")
                {
                    ToolTip = 'Nombre corto del banco.';
                }
                field(Name; Rec.Name)
                {
                    ToolTip = 'Razón social del banco.';
                }
                field(ReadingHint; Rec."Reading Hint")
                {
                    ToolTip = 'Pista para que la IA lea el formato de este banco (columnas, saldos, conceptos frecuentes).';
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

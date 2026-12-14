/// <summary>Evidencia de quién aceptó los términos y condiciones, y cuándo.</summary>
page 50519 "KFA Terms Acceptances"
{
    Caption = 'Aceptaciones de términos';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "KFA Terms Acceptance";
    SourceTableView = sorting("Entry No.") order(descending);
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(UserID; Rec."User ID")
                {
                    ToolTip = 'Quién aceptó.';
                }
                field(FullName; Rec."Full Name")
                {
                    ToolTip = 'Nombre de la persona.';
                }
                field(TermsVersion; Rec."Terms Version")
                {
                    ToolTip = 'Versión de los términos que aceptó.';
                }
                field(AcceptedAt; Rec."Accepted At")
                {
                    ToolTip = 'Fecha y hora de la aceptación.';
                }
                field(CompanyName; Rec."Company Name")
                {
                    ToolTip = 'Empresa abierta cuando aceptó.';
                }
                field(Edition; Rec.Edition)
                {
                    ToolTip = 'Edición contratada.';
                }
                field(TextHash; Rec."Text Hash")
                {
                    ToolTip = 'Huella SHA-256 del texto exacto que leyó. Sirve para demostrar qué versión aceptó.';
                }
                field(ServiceRegistered; Rec."Service Registered")
                {
                    ToolTip = 'Indica si la aceptación también quedó registrada en el servicio de KOSMOS TEK.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ReadTerms)
            {
                Caption = 'Leer los términos';
                ToolTip = 'Abre el texto de los términos y condiciones vigentes.';
                Image = Document;

                trigger OnAction()
                var
                    TermsMgt: Codeunit "KFA Terms Mgt";
                begin
                    TermsMgt.ShowTerms();
                end;
            }
        }
        area(Promoted)
        {
            actionref(ReadTerms_Promoted; ReadTerms)
            {
            }
        }
    }
}

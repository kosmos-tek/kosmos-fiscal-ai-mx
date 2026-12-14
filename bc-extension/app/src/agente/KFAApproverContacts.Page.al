/// <summary>Canal de cada aprobador. Sin registro, decide dentro de Business Central.</summary>
page 50516 "KFA Approver Contacts"
{
    Caption = 'Canales de los aprobadores';
    PageType = List;
    SourceTable = "KFA Approver Contact";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Contacts)
            {
                field(UserID; Rec."User ID") { ToolTip = 'Usuario de Business Central que aprueba.'; }
                field(DisplayName; Rec."Display Name") { ToolTip = 'Nombre que verá en el mensaje.'; }
                field(Channel; Rec.Channel) { ToolTip = 'Por dónde le llega la solicitud.'; }
                field(Address; Rec.Address)
                {
                    ToolTip = 'Correo; WhatsApp con lada (+52…); chat_id de Telegram; o la dirección del webhook de Slack, Google Chat o Teams.';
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

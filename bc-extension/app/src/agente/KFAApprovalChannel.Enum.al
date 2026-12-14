/// <summary>
/// Por dónde le llega la solicitud de aprobación a cada persona. No dependemos de Teams ni de Microsoft: correo (con la
/// cuenta de la empresa), WhatsApp, Telegram, Slack, Google Chat, Teams o el portal KOSMOS. Siempre se puede decidir
/// también dentro de Business Central.
/// </summary>
enum 50512 "KFA Approval Channel"
{
    Extensible = false;
    Caption = 'Canal de aprobación';

    value(0; "Business Central") { Caption = 'Sólo en Business Central'; }
    value(1; Email) { Caption = 'Correo'; }
    value(2; WhatsApp) { Caption = 'WhatsApp'; }
    value(3; Telegram) { Caption = 'Telegram'; }
    value(4; Slack) { Caption = 'Slack'; }
    value(5; "Google Chat") { Caption = 'Google Chat'; }
    value(6; Teams) { Caption = 'Microsoft Teams'; }
    value(7; "KOSMOS Portal") { Caption = 'Portal KOSMOS'; }
}

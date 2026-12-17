/// <summary>
/// Para la app de Entra (servicio KOSMOS o Power Automate) que entrega lo que llega a facturas@ por la API del buzón
/// único. Trabaja como el asistente: clasifica, prepara y deja listo, nunca registra ni paga.
/// </summary>
permissionset 50507 "KFA MAILBOX"
{
    Caption = 'KOSMOS Fiscal AI - buzón único por API';
    Assignable = true;
    IncludedPermissionSets = "KFA AGENT";
    Permissions =
        page "KFA Mailbox API" = X;
}

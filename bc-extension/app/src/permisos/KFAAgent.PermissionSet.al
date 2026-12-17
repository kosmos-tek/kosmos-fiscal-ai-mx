/// <summary>
/// Permiso del usuario con el que trabaja el agente. Propone y prepara (diarios y documentos sin registrar), crea sus
/// tareas y aplica lo que ya tiene autonomía. Nunca aprueba, nunca paga, nunca registra con fecha fuera de periodo y
/// nunca toca datos bancarios sensibles: la segregación de funciones también aplica a la IA.
/// </summary>
permissionset 50506 "KFA AGENT"
{
    Caption = 'KOSMOS Fiscal AI - asistente (IA)';
    Assignable = true;
    IncludedPermissionSets = "KFA VIEW";
    Permissions =
        tabledata "KFA Agent Task" = RIM,
        tabledata "KFA Agent Task Step" = RI,
        tabledata "KFA Autonomy" = RIM,
        tabledata "KFA Audit Entry" = Ri,
        tabledata "KFA Statement Import" = RIM,
        tabledata "KFA Statement Line" = RIM,
        tabledata "KFA Expected Movement" = RIM,
        tabledata "KFA Remote Approval" = RIM,
        tabledata "KFA Approval Entry" = RI,
        tabledata "Gen. Journal Line" = RIM,
        tabledata "Bank Acc. Reconciliation" = RIM,
        tabledata "Bank Acc. Reconciliation Line" = RIM,
        codeunit "KFA Agent Mgt" = X,
        codeunit "KFA Autonomy Mgt" = X,
        codeunit "KFA Posting Guard" = X,
        codeunit "KFA AI Reader" = X,
        codeunit "KFA Service Client" = X,
#if KOSMOS_COMPLETA
        codeunit "KFA Claude Client" = X,
        codeunit "KFA OpenAI Compat Client" = X,
        codeunit "KFA Azure OpenAI Client" = X,
#endif
        codeunit "KFA Quality Gate" = X,
        codeunit "KFA Matcher" = X,
        codeunit "KFA Bank Tasks" = X,
        codeunit "KFA Unrecorded Mgt" = X,
        codeunit "KFA Collections Mgt" = X,
        codeunit "KFA Payables Mgt" = X,
        codeunit "KFA Customer Receipt Mgt" = X,
        codeunit "KFA Mailbox Pull" = X,
        codeunit "KFA Mailbox Process" = X,
        codeunit "KFA Collections Send" = X,
        tabledata "KFA Mailbox Item" = RIM,
        tabledata "KFA Vendor Complement" = RIM,
        codeunit "KFA Journal Builder" = X,
        codeunit "KFA Rule Engine" = X,
        codeunit "KFA Remote Approval Mgt" = X,
        codeunit "KFA Apply Remote Decision" = X,
        codeunit "KFA Approval Mgt" = X;
}

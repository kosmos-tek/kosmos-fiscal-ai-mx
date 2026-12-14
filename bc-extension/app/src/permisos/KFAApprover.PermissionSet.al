/// <summary>Aprueba conciliaciones por monto. No sube ni concilia (segregación de funciones).</summary>
permissionset 50502 "KFA APPROVER"
{
    Caption = 'KOSMOS Fiscal AI - aprobador';
    Assignable = true;
    IncludedPermissionSets = "KFA VIEW";
    Permissions =
        tabledata "KFA Approval Entry" = RM,
        tabledata "KFA Audit Entry" = Ri,
        tabledata "KFA Statement Import" = Rm,
        tabledata "KFA Statement Line" = Rm,
        tabledata "KFA Expected Movement" = Rm,
        tabledata "KFA Bank Change Request" = Rm,
        tabledata "KFA Remote Approval" = RIM,
        codeunit "KFA Remote Approval Mgt" = X,
        codeunit "KFA Apply Remote Decision" = X,
        tabledata "Bank Acc. Reconciliation" = Rimd,
        tabledata "Bank Acc. Reconciliation Line" = Rimd,
        tabledata "Bank Account Ledger Entry" = Rm,
        codeunit "KFA Approval Mgt" = X,
        codeunit "KFA Matcher" = X,
        codeunit "KFA Bank Change Mgt" = X;
}

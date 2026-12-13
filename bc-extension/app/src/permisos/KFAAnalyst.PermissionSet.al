/// <summary>Tesorería operativa: sube estados de cuenta, revisa, concilia y solicita cambios de cuenta. No aprueba.</summary>
permissionset 50501 "KFA ANALYST"
{
    Caption = 'KOSMOS Fiscal AI - tesorería (concilia)';
    Assignable = true;
    IncludedPermissionSets = "KFA VIEW";
    Permissions =
        tabledata "KFA Statement Import" = RIMD,
        tabledata "KFA Statement Line" = RIMD,
        tabledata "KFA Approval Entry" = Ri,
        tabledata "KFA Audit Entry" = Ri,
        tabledata "KFA Expected Movement" = RIM,
        tabledata "KFA Bank Change Request" = RIMD,
        tabledata "Bank Acc. Reconciliation" = RIMD,
        tabledata "Bank Acc. Reconciliation Line" = RIMD,
        tabledata "Bank Account Ledger Entry" = RM,
        tabledata "Gen. Journal Line" = RIMD,
        codeunit "KFA AI Reader" = X,
        codeunit "KFA Service Client" = X,
#if KOSMOS_COMPLETA
        codeunit "KFA Claude Client" = X,
        codeunit "KFA Azure OpenAI Client" = X,
#endif
        codeunit "KFA Quality Gate" = X,
        codeunit "KFA Matcher" = X,
        codeunit "KFA Approval Mgt" = X,
        codeunit "KFA Journal Builder" = X,
        codeunit "KFA Rule Engine" = X,
        codeunit "KFA Bank Change Mgt" = X;
}

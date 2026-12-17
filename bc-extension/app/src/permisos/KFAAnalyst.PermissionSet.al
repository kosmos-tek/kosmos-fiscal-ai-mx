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
        tabledata "KFA Agent Task" = RIM,
        tabledata "KFA Agent Task Step" = RI,
        tabledata "KFA Autonomy" = RIM,
        codeunit "KFA Agent Mgt" = X,
        codeunit "KFA Autonomy Mgt" = X,
        codeunit "KFA Posting Guard" = X,
        codeunit "KFA Remote Approval Mgt" = X,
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
        codeunit "KFA Approval Mgt" = X,
        codeunit "KFA Journal Builder" = X,
        codeunit "KFA Rule Engine" = X,
        codeunit "KFA Bank Change Mgt" = X;
}

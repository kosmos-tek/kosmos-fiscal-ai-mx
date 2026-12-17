/// <summary>Administra la configuración, catálogos, reglas y niveles de aprobación. No incluye datos bancarios sensibles.</summary>
permissionset 50504 "KFA ADMIN"
{
    Caption = 'KOSMOS Fiscal AI - administrador';
    Assignable = true;
    IncludedPermissionSets = "KFA VIEW", "KBA ADMIN";
    Permissions =
        tabledata "KFA Setup" = RIMD,
        tabledata "KFA Mexican Bank" = RIMD,
        tabledata "KFA Concept Rule" = RIMD,
        tabledata "KFA Approval Level" = RIMD,
        tabledata "KFA Audit Entry" = Ri,
        tabledata "KFA Sensitive Access" = Ri,
        tabledata "KFA Expected Movement" = RIMD,
        tabledata "KFA Autonomy" = RIMD,
        tabledata "KFA Account Guard" = RIMD,
        tabledata "KFA Approver Contact" = RIMD,
        tabledata "KFA Remote Approval" = RIM,
        tabledata "KFA Vendor Complement" = RIMD,
        codeunit "KFA Collections Mgt" = X,
        codeunit "KFA Collections Send" = X,
        codeunit "KFA Payables Mgt" = X,
        codeunit "KFA Customer Receipt Mgt" = X,
        codeunit "KFA Mailbox Pull" = X,
        codeunit "KFA Mailbox Process" = X,
        tabledata "KFA Mailbox Item" = RIMD,
        tabledata "Job Queue Entry" = RIM,
        codeunit "KFA Autonomy Mgt" = X,
        codeunit "KFA Remote Approval Mgt" = X,
        tabledata "Gen. Journal Batch" = RI,
        codeunit "KFA Defaults" = X,
        codeunit "KFA AI Reader" = X,
        codeunit "KFA Service Client" = X,
#if KOSMOS_COMPLETA
        codeunit "KFA Claude Client" = X,
        codeunit "KFA OpenAI Compat Client" = X,
#endif
        codeunit "KFA Install" = X,
        codeunit "KFA Upgrade" = X;
}

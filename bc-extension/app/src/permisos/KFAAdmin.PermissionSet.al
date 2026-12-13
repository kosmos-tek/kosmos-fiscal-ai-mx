/// <summary>Administra la configuración, catálogos, reglas y niveles de aprobación. No incluye datos bancarios sensibles.</summary>
permissionset 50504 "KFA ADMIN"
{
    Caption = 'KOSMOS Fiscal AI - administrador';
    Assignable = true;
    IncludedPermissionSets = "KFA VIEW";
    Permissions =
        tabledata "KFA Setup" = RIMD,
        tabledata "KFA Mexican Bank" = RIMD,
        tabledata "KFA Concept Rule" = RIMD,
        tabledata "KFA Approval Level" = RIMD,
        tabledata "KFA Audit Entry" = Ri,
        tabledata "KFA Sensitive Access" = Ri,
        tabledata "KFA Expected Movement" = RIMD,
        tabledata "Gen. Journal Batch" = RI,
        codeunit "KFA Defaults" = X,
        codeunit "KFA AI Reader" = X,
        codeunit "KFA Service Client" = X,
#if KOSMOS_COMPLETA
        codeunit "KFA Claude Client" = X,
#endif
        codeunit "KFA Install" = X,
        codeunit "KFA Upgrade" = X;
}

/// <summary>
/// Datos bancarios sensibles: cambia cuentas, CLABE y SWIFT de proveedores y de bancos propios, y aprueba solicitudes
/// de cambio. Asígnalo a muy pocas personas.
/// </summary>
permissionset 50503 "KFA BANK SENSITIVE"
{
    Caption = 'KOSMOS Fiscal AI - datos bancarios sensibles';
    Assignable = true;
    IncludedPermissionSets = "KFA APPROVER";
    Permissions =
        tabledata "KFA Sensitive Access" = RIMD,
        tabledata "KFA Bank Change Request" = RIMD,
        tabledata "Vendor Bank Account" = RIMD,
        tabledata Vendor = RM,
        tabledata "Bank Account" = RIMD;
}

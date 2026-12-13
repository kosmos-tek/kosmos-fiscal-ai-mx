/// <summary>
/// Tabla testigo: quien puede escribir en ella tiene el nivel de tesorería sensible (permiso KFA BANK SENSITIVE).
/// No guarda datos; sólo sirve para preguntar «¿este usuario tiene el permiso?» sin depender de nombres de roles.
/// </summary>
table 50510 "KFA Sensitive Access"
{
    InherentEntitlements = R;
    InherentPermissions = R;
    Caption = 'Acceso a tesorería sensible';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Clave primaria';
        }
    }

    keys
    {
        key(PK; "Primary Key") { Clustered = true; }
    }
}

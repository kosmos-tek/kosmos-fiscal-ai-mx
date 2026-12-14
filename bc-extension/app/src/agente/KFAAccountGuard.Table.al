/// <summary>
/// Cuentas que el agente nunca mueve directo. Por defecto se cargan las cuentas de control (bancos, clientes,
/// proveedores, IVA y retenciones), que sólo se mueven a través de sus documentos y su configuración contable estándar.
/// </summary>
table 50514 "KFA Account Guard"
{
    Caption = 'Cuenta protegida del asistente';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Account Guards";
    LookupPageId = "KFA Account Guards";

    fields
    {
        field(1; "G/L Account No."; Code[20])
        {
            Caption = 'Cuenta';
            TableRelation = "G/L Account";
            NotBlank = true;
        }
        field(2; Reason; Text[100])
        {
            Caption = 'Por qué se protege';
        }
        field(3; "Loaded By Default"; Boolean)
        {
            Caption = 'De la configuración inicial';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "G/L Account No.") { Clustered = true; }
    }
}

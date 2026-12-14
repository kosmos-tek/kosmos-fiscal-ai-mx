/// <summary>
/// Evidencia de aceptación de los términos y condiciones: una fila por persona y versión. Es de sólo inserción y
/// vale para todas las empresas del entorno.
/// </summary>
table 50517 "KFA Terms Acceptance"
{
    Caption = 'Aceptación de términos de KOSMOS Fiscal AI';
    DataClassification = CustomerContent;
    DataPerCompany = false;
    DrillDownPageId = "KFA Terms Acceptances";
    LookupPageId = "KFA Terms Acceptances";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Movimiento';
            AutoIncrement = true;
        }
        field(2; "User Security ID"; Guid)
        {
            Caption = 'Id. de seguridad del usuario';
            DataClassification = EndUserPseudonymousIdentifiers;
        }
        field(3; "User ID"; Code[50])
        {
            Caption = 'Usuario';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(4; "Full Name"; Text[80])
        {
            Caption = 'Nombre';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(5; "Terms Version"; Code[10])
        {
            Caption = 'Versión de los términos';
        }
        field(6; "Accepted At"; DateTime)
        {
            Caption = 'Aceptados el';
        }
        field(7; "Text Hash"; Text[64])
        {
            Caption = 'Huella SHA-256 del texto';
        }
        field(8; "Company Name"; Text[30])
        {
            Caption = 'Empresa desde la que aceptó';
        }
        field(9; Edition; Text[30])
        {
            Caption = 'Edición';
        }
        field(10; "Service Registered"; Boolean)
        {
            Caption = 'Registrada en KOSMOS';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(UserVersion; "User Security ID", "Terms Version")
        {
        }
    }

    var
        NoChangeErr: Label 'La aceptación de los términos es evidencia y no se puede modificar ni borrar.';

    trigger OnModify()
    begin
        // Lo único que cambia después de insertar es la marca de registro en el servicio.
        if not "Service Registered" or xRec."Service Registered" or ("Text Hash" <> xRec."Text Hash") or
           ("User Security ID" <> xRec."User Security ID") or ("Terms Version" <> xRec."Terms Version") or
           ("Accepted At" <> xRec."Accepted At")
        then
            Error(NoChangeErr);
    end;

    trigger OnDelete()
    begin
        Error(NoChangeErr);
    end;

    trigger OnRename()
    begin
        Error(NoChangeErr);
    end;
}

/// <summary>Bancos que operan en México (clave de 3 dígitos de la CLABE), con una pista de formato para la IA.</summary>
table 50501 "KFA Mexican Bank"
{
    Caption = 'Banco mexicano';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Mexican Banks";
    LookupPageId = "KFA Mexican Banks";

    fields
    {
        field(1; "Code"; Code[10])
        {
            Caption = 'Clave (CLABE)';
        }
        field(2; "Short Name"; Text[30])
        {
            Caption = 'Nombre corto';
        }
        field(3; Name; Text[100])
        {
            Caption = 'Razón social';
        }
        field(4; "Reading Hint"; Text[250])
        {
            Caption = 'Pista de lectura';
        }
    }

    keys
    {
        key(PK; "Code") { Clustered = true; }
        key(ShortName; "Short Name") { }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "Code", "Short Name", Name) { }
    }
}

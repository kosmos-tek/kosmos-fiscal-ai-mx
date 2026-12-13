/// <summary>
/// Bitácora de sólo inserción, encadenada por hash SHA-256: cada registro incluye la huella del anterior, así que
/// cualquier alteración rompe la cadena. Nadie puede modificar ni borrar registros (ni siquiera el administrador).
/// </summary>
table 50507 "KFA Audit Entry"
{
    Caption = 'Bitácora de KOSMOS Fiscal AI';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Audit Log";
    LookupPageId = "KFA Audit Log";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Movimiento';
        }
        field(2; "Created At"; DateTime)
        {
            Caption = 'Fecha y hora';
        }
        field(3; "User ID"; Code[50])
        {
            Caption = 'Usuario';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(4; "Action"; Text[50])
        {
            Caption = 'Acción';
        }
        field(5; "Table Caption"; Text[80])
        {
            Caption = 'Tabla';
        }
        field(6; "Record Key"; Text[100])
        {
            Caption = 'Registro';
        }
        field(7; Details; Text[2048])
        {
            Caption = 'Detalle';
        }
        field(8; "Previous Hash"; Text[64])
        {
            Caption = 'Huella anterior';
        }
        field(9; Hash; Text[64])
        {
            Caption = 'Huella';
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }

    trigger OnModify()
    begin
        Error(ImmutableErr);
    end;

    trigger OnDelete()
    begin
        Error(ImmutableErr);
    end;

    trigger OnRename()
    begin
        Error(ImmutableErr);
    end;

    var
        ImmutableErr: Label 'La bitácora de KOSMOS Fiscal AI es de sólo inserción: no se puede modificar ni borrar.';
}

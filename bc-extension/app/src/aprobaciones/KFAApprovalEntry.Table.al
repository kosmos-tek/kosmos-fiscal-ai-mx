/// <summary>Solicitudes de aprobación (una por nivel). Sólo se insertan y se deciden; nunca se borran.</summary>
table 50504 "KFA Approval Entry"
{
    Caption = 'Solicitud de aprobación';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Approval Entries";
    LookupPageId = "KFA Approval Entries";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Movimiento';
            AutoIncrement = true;
        }
        field(2; "Approval Type"; Enum "KFA Approval Type")
        {
            Caption = 'Tipo';
        }
        field(3; "Source Entry No."; Integer)
        {
            Caption = 'Origen';
        }
        field(4; "Source Line No."; Integer)
        {
            Caption = 'Renglón de origen';
        }
        field(5; Description; Text[250])
        {
            Caption = 'Descripción';
        }
        field(6; Amount; Decimal)
        {
            Caption = 'Importe';
            AutoFormatType = 1;
        }
        field(7; "Level No."; Integer)
        {
            Caption = 'Nivel';
        }
        field(8; Status; Enum "KFA Approval Status")
        {
            Caption = 'Estado';
        }
        field(9; "Requested By"; Code[50])
        {
            Caption = 'Solicitó';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(10; "Requested At"; DateTime)
        {
            Caption = 'Solicitada el';
        }
        field(11; "Decided By"; Code[50])
        {
            Caption = 'Decidió';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(12; "Decided At"; DateTime)
        {
            Caption = 'Decidida el';
        }
        field(13; Comment; Text[250])
        {
            Caption = 'Comentario';
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(Source; "Approval Type", "Source Entry No.", "Source Line No.", Status) { }
    }

    trigger OnDelete()
    begin
        Error(NoDeleteErr);
    end;

    var
        NoDeleteErr: Label 'Las solicitudes de aprobación forman parte de la bitácora y no se pueden borrar.';
}

/// <summary>Línea de tiempo de una tarea: qué hizo el agente, qué validó y qué decidió cada persona.</summary>
table 50512 "KFA Agent Task Step"
{
    Caption = 'Paso de la tarea';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Agent Task Steps";
    LookupPageId = "KFA Agent Task Steps";

    fields
    {
        field(1; "Task Entry No."; Integer)
        {
            Caption = 'Tarea';
            TableRelation = "KFA Agent Task";
        }
        field(2; "Step No."; Integer)
        {
            Caption = 'Paso';
        }
        field(3; Kind; Enum "KFA Step Kind")
        {
            Caption = 'Tipo';
        }
        field(4; Description; Text[250])
        {
            Caption = 'Qué pasó';
        }
        field(5; "Created At"; DateTime)
        {
            Caption = 'Cuándo';
        }
        field(6; "User ID"; Code[50])
        {
            Caption = 'Usuario';
            DataClassification = EndUserIdentifiableInformation;
        }
    }

    keys
    {
        key(PK; "Task Entry No.", "Step No.") { Clustered = true; }
    }

    trigger OnDelete()
    begin
        Error(NoDeleteErr);
    end;

    var
        NoDeleteErr: Label 'Los pasos de una tarea no se pueden borrar.';
}

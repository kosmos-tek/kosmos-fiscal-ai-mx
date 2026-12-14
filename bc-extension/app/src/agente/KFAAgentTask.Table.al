/// <summary>
/// Tarea del agente: lo que la IA propone, con su certeza, su razonamiento en español, el motivo de la duda y quién la
/// decidió. Es la «bandeja» donde las personas sólo atienden excepciones. Nunca se borra.
/// </summary>
table 50511 "KFA Agent Task"
{
    Caption = 'Tarea del asistente';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Agent Tasks";
    LookupPageId = "KFA Agent Tasks";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Tarea';
            AutoIncrement = true;
        }
        field(2; Process; Enum "KFA Agent Process")
        {
            Caption = 'Proceso';
        }
        field(3; Status; Enum "KFA Agent Task Status")
        {
            Caption = 'Estado';
        }
        field(4; Title; Text[250])
        {
            Caption = 'Qué propone';
        }
        field(5; "Source Reference"; Text[100])
        {
            Caption = 'Documento de origen';
        }
        field(6; Amount; Decimal)
        {
            Caption = 'Importe';
            AutoFormatType = 1;
        }
        field(7; "Confidence %"; Decimal)
        {
            Caption = 'Certeza (%)';
            DecimalPlaces = 0 : 1;
            MinValue = 0;
            MaxValue = 100;
        }
        field(8; Reasoning; Text[2048])
        {
            Caption = 'Por qué lo propone';
        }
        field(9; "Doubt Reason"; Text[500])
        {
            Caption = 'Por qué necesita a una persona';
        }
        field(10; Proposal; Blob)
        {
            Caption = 'Propuesta (JSON)';
        }
        field(11; Provider; Text[50])
        {
            Caption = 'Proveedor de IA';
        }
        field(12; Model; Text[80])
        {
            Caption = 'Modelo';
        }
        field(13; "Created At"; DateTime)
        {
            Caption = 'Creada el';
        }
        field(14; "Created By"; Code[50])
        {
            Caption = 'Creada por';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(15; "Assigned To"; Code[50])
        {
            Caption = 'Asignada a';
            DataClassification = EndUserIdentifiableInformation;
            TableRelation = User."User Name";
            ValidateTableRelation = false;
        }
        field(16; Outcome; Enum "KFA Task Outcome")
        {
            Caption = 'Resultado';
        }
        field(17; "Decided By"; Code[50])
        {
            Caption = 'Decidió';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(18; "Decided At"; DateTime)
        {
            Caption = 'Decidida el';
        }
        field(19; Feedback; Text[500])
        {
            Caption = 'Corrección o instrucción para el asistente';
        }
        field(20; "Executed Automatically"; Boolean)
        {
            Caption = 'La hizo el asistente solo';
        }
        field(21; "In Sample"; Boolean)
        {
            Caption = 'En el muestreo del contador';
        }
        field(22; "Sample Reviewed"; Boolean)
        {
            Caption = 'Muestreo revisado';
        }
        field(23; "Result Reference"; Text[100])
        {
            Caption = 'Documento resultante';
        }
        field(24; "Due Date"; Date)
        {
            Caption = 'Fecha límite';
        }
        field(25; "Ready To Confirm"; Boolean)
        {
            Caption = 'Lista para confirmar';
            ToolTip = 'Pasó el candado contable y la IA no tiene dudas. Sólo espera porque el proceso todavía está aprendiendo; se puede confirmar en bloque.';
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(Queue; Status, Process, "Due Date") { }
        key(Sample; "In Sample", "Sample Reviewed") { }
    }

    trigger OnDelete()
    begin
        Error(NoDeleteErr);
    end;

    var
        NoDeleteErr: Label 'Las tareas del asistente son parte de la bitácora y no se pueden borrar. Si ya no aplica, recházala con el motivo.';

    procedure SetProposal(ProposalJson: JsonObject)
    var
        OutStr: OutStream;
        JsonText: Text;
    begin
        ProposalJson.WriteTo(JsonText);
        Rec.Proposal.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(JsonText);
    end;

    procedure GetProposal(var ProposalJson: JsonObject): Boolean
    var
        InStr: InStream;
        JsonText: Text;
    begin
        Rec.CalcFields(Proposal);
        if not Rec.Proposal.HasValue() then
            exit(false);
        Rec.Proposal.CreateInStream(InStr, TextEncoding::UTF8);
        InStr.ReadText(JsonText);
        exit(ProposalJson.ReadFrom(JsonText));
    end;

    procedure StatusStyle(): Text
    begin
        case Rec.Status of
            Rec.Status::"Needs Attention", Rec.Status::Failed:
                exit('Unfavorable');
            Rec.Status::"Waiting Approval":
                exit('Ambiguous');
            Rec.Status::Done, Rec.Status::"Done Automatically":
                exit('Favorable');
        end;
        exit('Standard');
    end;
}

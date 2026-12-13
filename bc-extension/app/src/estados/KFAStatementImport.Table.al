/// <summary>
/// Un estado de cuenta PDF leído con IA. Guarda el PDF (en la base de datos del cliente, nunca en KOSMOS), lo que la IA
/// leyó, el resultado de la compuerta de calidad y el trayecto hasta quedar conciliado.
/// </summary>
table 50505 "KFA Statement Import"
{
    Caption = 'Estado de cuenta leído';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Statement Imports";
    LookupPageId = "KFA Statement Imports";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Folio';
            AutoIncrement = true;
        }
        field(2; "Bank Account No."; Code[20])
        {
            Caption = 'Cuenta bancaria';
            TableRelation = "Bank Account";
        }
        field(3; "File Name"; Text[250])
        {
            Caption = 'Archivo';
        }
        field(4; "File Hash"; Text[64])
        {
            Caption = 'Huella SHA-256';
        }
        field(5; "PDF"; Blob)
        {
            Caption = 'PDF';
        }
        field(6; "Detected Bank"; Text[50])
        {
            Caption = 'Banco leído';
        }
        field(7; "Detected Account"; Text[50])
        {
            Caption = 'Cuenta leída';
        }
        field(8; "Detected CLABE"; Text[20])
        {
            Caption = 'CLABE leída';
        }
        field(9; "Currency Code"; Code[10])
        {
            Caption = 'Moneda';
        }
        field(10; "Period Start"; Date)
        {
            Caption = 'Periodo del';
        }
        field(11; "Period End"; Date)
        {
            Caption = 'Periodo al';
        }
        field(12; "Opening Balance"; Decimal)
        {
            Caption = 'Saldo inicial';
            AutoFormatType = 1;
        }
        field(13; "Closing Balance"; Decimal)
        {
            Caption = 'Saldo final';
            AutoFormatType = 1;
        }
        field(14; "Declared Debits"; Decimal)
        {
            Caption = 'Cargos declarados por el banco';
            AutoFormatType = 1;
        }
        field(15; "Declared Credits"; Decimal)
        {
            Caption = 'Abonos declarados por el banco';
            AutoFormatType = 1;
        }
        field(16; "Total Debits"; Decimal)
        {
            Caption = 'Suma de cargos leídos';
            AutoFormatType = 1;
            FieldClass = FlowField;
            CalcFormula = sum("KFA Statement Line".Debit where("Import Entry No." = field("Entry No.")));
            Editable = false;
        }
        field(17; "Total Credits"; Decimal)
        {
            Caption = 'Suma de abonos leídos';
            AutoFormatType = 1;
            FieldClass = FlowField;
            CalcFormula = sum("KFA Statement Line".Credit where("Import Entry No." = field("Entry No.")));
            Editable = false;
        }
        field(18; "Balances Tie"; Boolean)
        {
            Caption = 'Cuadra';
        }
        field(19; "Quality Score %"; Decimal)
        {
            Caption = 'Calidad de lectura (%)';
            DecimalPlaces = 0 : 0;
        }
        field(20; Status; Enum "KFA Import Status")
        {
            Caption = 'Estado';
        }
        field(21; "Review Reason"; Text[2048])
        {
            Caption = 'Motivo de revisión';
        }
        field(22; "AI Warnings"; Text[2048])
        {
            Caption = 'Dudas de la IA';
        }
        field(23; "AI Model"; Text[80])
        {
            Caption = 'Modelo de IA';
        }
        field(24; "AI Provider"; Enum "KFA AI Provider")
        {
            Caption = 'Proveedor de IA';
        }
        field(25; Pages; Integer)
        {
            Caption = 'Páginas';
        }
        field(26; "Created By"; Code[50])
        {
            Caption = 'Subió';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(27; "Created At"; DateTime)
        {
            Caption = 'Subido el';
        }
        field(28; "Validated By"; Code[50])
        {
            Caption = 'Validó';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(29; "Validated At"; DateTime)
        {
            Caption = 'Validado el';
        }
        field(30; "Statement No."; Code[20])
        {
            Caption = 'Conciliación bancaria';
        }
        field(31; "Line Count"; Integer)
        {
            Caption = 'Movimientos';
            FieldClass = FlowField;
            CalcFormula = count("KFA Statement Line" where("Import Entry No." = field("Entry No.")));
            Editable = false;
        }
        field(32; "Matched Lines"; Integer)
        {
            Caption = 'Conciliados';
            FieldClass = FlowField;
            CalcFormula = count("KFA Statement Line" where("Import Entry No." = field("Entry No."), Status = filter("Auto Applied" | Applied | Ignored)));
            Editable = false;
        }
        field(33; "Lines To Review"; Integer)
        {
            Caption = 'Por revisar';
            FieldClass = FlowField;
            CalcFormula = count("KFA Statement Line" where("Import Entry No." = field("Entry No."), Status = filter(Proposed | "Pending Approval")));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(Hash; "File Hash") { }
        key(Account; "Bank Account No.", "Period End") { }
    }

    trigger OnDelete()
    var
        StatementLine: Record "KFA Statement Line";
        Audit: Codeunit "KFA Audit";
    begin
        if not (Rec.Status in [Rec.Status::Read, Rec.Status::"Needs Review", Rec.Status::Rejected]) then
            Error(CannotDeleteErr, Rec.Status);
        StatementLine.SetRange("Import Entry No.", Rec."Entry No.");
        StatementLine.DeleteAll();
        Audit.Log('BORRAR_ESTADO', Rec.TableCaption(), Format(Rec."Entry No."), Rec."File Name");
    end;

    var
        CannotDeleteErr: Label 'No puedes borrar un estado de cuenta en estado «%1». Sólo se borran los leídos, por revisar o rechazados.', Comment = '%1 = estado';
}

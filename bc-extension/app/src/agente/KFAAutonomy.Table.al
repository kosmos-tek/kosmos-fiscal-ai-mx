/// <summary>
/// Autonomía ganada por proceso y empresa. Empieza en «Aprendiendo»: el agente propone y una persona confirma. Con N
/// propuestas seguidas confirmadas sin cambios pasa a «Automático» (si se permite graduarse solo). Una corrección,
/// un rechazo o un error en el muestreo lo regresan a «Aprendiendo». Cambiar de proveedor o de modelo de IA también.
/// </summary>
table 50513 "KFA Autonomy"
{
    Caption = 'Autonomía del asistente';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Autonomy";
    LookupPageId = "KFA Autonomy";

    fields
    {
        field(1; Process; Enum "KFA Agent Process")
        {
            Caption = 'Proceso';
        }
        field(2; Mode; Enum "KFA Autonomy Mode")
        {
            Caption = 'Autonomía';
            InitValue = Learning;
        }
        field(3; "Required Streak"; Integer)
        {
            Caption = 'Aciertos seguidos para automatizar';
            InitValue = 200;
            MinValue = 20;
        }
        field(4; "Current Streak"; Integer)
        {
            Caption = 'Aciertos seguidos';
            Editable = false;
        }
        field(5; "Total Proposals"; Integer)
        {
            Caption = 'Propuestas';
            Editable = false;
        }
        field(6; "Total Corrected"; Integer)
        {
            Caption = 'Corregidas o rechazadas';
            Editable = false;
        }
        field(7; "Max Auto Amount"; Decimal)
        {
            Caption = 'Importe máximo para hacerlo solo';
            AutoFormatType = 1;
            MinValue = 0;
            InitValue = 50000;
        }
        field(8; "Sample %"; Decimal)
        {
            Caption = 'Muestreo semanal del contador (%)';
            InitValue = 5;
            MinValue = 0;
            MaxValue = 100;
            DecimalPlaces = 0 : 1;
        }
        field(9; "Allow Auto Graduation"; Boolean)
        {
            Caption = 'Automatizar solo al llegar a la racha';
            InitValue = true;
        }
        field(10; "AI Fingerprint"; Text[150])
        {
            Caption = 'IA con la que se ganó';
            Editable = false;
        }
        field(11; "Last Change At"; DateTime)
        {
            Caption = 'Último cambio';
            Editable = false;
        }
        field(12; "Last Change Reason"; Text[250])
        {
            Caption = 'Motivo del último cambio';
            Editable = false;
        }
    }

    keys
    {
        key(PK; Process) { Clustered = true; }
    }

    procedure AccuracyPct(): Decimal
    begin
        if Rec."Total Proposals" = 0 then
            exit(0);
        exit(Round(100 * (Rec."Total Proposals" - Rec."Total Corrected") / Rec."Total Proposals", 0.1));
    end;
}

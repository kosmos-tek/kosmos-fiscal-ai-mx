/// <summary>
/// Niveles de aprobación por tipo y monto. Un asunto exige cada nivel cuyo «desde» sea menor o igual a su importe.
/// Sin niveles para un tipo, ese tipo no pide aprobación (no estorba). Aprobador vacío = cualquier usuario con el
/// permiso KFA APPROVER, siempre distinto de quien lo solicitó.
/// </summary>
table 50503 "KFA Approval Level"
{
    Caption = 'Nivel de aprobación';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Approval Levels";
    LookupPageId = "KFA Approval Levels";

    fields
    {
        field(1; "Approval Type"; Enum "KFA Approval Type")
        {
            Caption = 'Tipo';
        }
        field(2; "Level No."; Integer)
        {
            Caption = 'Nivel';
            MinValue = 1;
        }
        field(3; "Min. Amount"; Decimal)
        {
            Caption = 'Desde un importe de';
            AutoFormatType = 1;
            MinValue = 0;
        }
        field(4; "Approver User ID"; Code[50])
        {
            Caption = 'Aprobador';
            TableRelation = User."User Name";
            ValidateTableRelation = false;
            DataClassification = EndUserIdentifiableInformation;
        }
        field(5; "Substitute User ID"; Code[50])
        {
            Caption = 'Suplente';
            TableRelation = User."User Name";
            ValidateTableRelation = false;
            DataClassification = EndUserIdentifiableInformation;
        }
        field(6; Description; Text[100])
        {
            Caption = 'Descripción';
        }
    }

    keys
    {
        key(PK; "Approval Type", "Level No.") { Clustered = true; }
    }

    procedure CanDecide(UserName: Code[50]): Boolean
    begin
        if (Rec."Approver User ID" = '') and (Rec."Substitute User ID" = '') then
            exit(true);
        exit((UserName = Rec."Approver User ID") or (UserName = Rec."Substitute User ID"));
    end;
}

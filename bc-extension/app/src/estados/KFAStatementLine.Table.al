/// <summary>
/// Un movimiento leído del estado de cuenta. Importe = abono − cargo (positivo entra, negativo sale).
/// Fecha e importes sólo se corrigen mientras la lectura está por revisar; cada corrección queda en la bitácora.
/// </summary>
table 50506 "KFA Statement Line"
{
    Caption = 'Movimiento leído';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Review Queue";
    LookupPageId = "KFA Review Queue";

    fields
    {
        field(1; "Import Entry No."; Integer)
        {
            Caption = 'Estado de cuenta';
            TableRelation = "KFA Statement Import";
        }
        field(2; "Line No."; Integer)
        {
            Caption = 'Renglón';
        }
        field(3; "Transaction Date"; Date)
        {
            Caption = 'Fecha';

            trigger OnValidate()
            begin
                CheckEditable(Rec.FieldCaption("Transaction Date"));
            end;
        }
        field(4; Description; Text[250])
        {
            Caption = 'Concepto';
        }
        field(5; Reference; Text[100])
        {
            Caption = 'Referencia';
        }
        field(6; Debit; Decimal)
        {
            Caption = 'Cargo';
            AutoFormatType = 1;
            MinValue = 0;

            trigger OnValidate()
            begin
                CheckEditable(Rec.FieldCaption(Debit));
                Rec.Amount := Rec.Credit - Rec.Debit;
            end;
        }
        field(7; Credit; Decimal)
        {
            Caption = 'Abono';
            AutoFormatType = 1;
            MinValue = 0;

            trigger OnValidate()
            begin
                CheckEditable(Rec.FieldCaption(Credit));
                Rec.Amount := Rec.Credit - Rec.Debit;
            end;
        }
        field(8; Amount; Decimal)
        {
            Caption = 'Importe';
            AutoFormatType = 1;
            Editable = false;
        }
        field(9; Balance; Decimal)
        {
            Caption = 'Saldo';
            AutoFormatType = 1;
        }
        field(10; "Has Balance"; Boolean)
        {
            Caption = 'Trae saldo';
        }
        field(11; "Page No."; Integer)
        {
            Caption = 'Página';
        }
        field(12; "AI Confidence %"; Integer)
        {
            Caption = 'Certeza de lectura (%)';
            MinValue = 0;
            MaxValue = 100;
        }
        field(13; "Concept Type"; Enum "KFA Concept Type")
        {
            Caption = 'Tipo de concepto';
        }
        field(14; "Suggested G/L Account"; Code[20])
        {
            Caption = 'Cuenta contable sugerida';
            TableRelation = "G/L Account" where("Account Type" = const(Posting), Blocked = const(false));
        }
        field(15; Status; Enum "KFA Line Status")
        {
            Caption = 'Estado';
            Editable = false;
        }
        field(16; "Match Score %"; Decimal)
        {
            Caption = 'Certeza de conciliación (%)';
            DecimalPlaces = 0 : 0;
            Editable = false;
        }
        field(17; "Match Reason"; Text[250])
        {
            Caption = 'Evidencia';
            Editable = false;
        }
        field(18; "Bank Ledger Entry No."; Integer)
        {
            Caption = 'Movimiento de banco en BC';
            TableRelation = "Bank Account Ledger Entry";
            Editable = false;
        }
        field(19; "Expected Entry No."; Integer)
        {
            Caption = 'Movimiento esperado';
            TableRelation = "KFA Expected Movement";
            Editable = false;
        }
        field(20; "AI Suggestion"; Text[250])
        {
            Caption = 'Sugerencia de la IA';
            Editable = false;
        }
        field(21; "Bank Account No."; Code[20])
        {
            Caption = 'Cuenta bancaria';
            TableRelation = "Bank Account";
            Editable = false;
        }
        field(22; "Edited By User"; Boolean)
        {
            Caption = 'Corregido a mano';
            Editable = false;
        }
        field(23; "Reconciled By"; Code[50])
        {
            Caption = 'Concilió';
            Editable = false;
            DataClassification = EndUserIdentifiableInformation;
        }
        field(24; "Proposal Kind"; Enum "KFA Proposal Kind")
        {
            Caption = 'Propuesta de captura';
            Editable = false;
        }
        field(25; "Proposed Account No."; Code[20])
        {
            Caption = 'Cliente, proveedor o cuenta propuesta';
            Editable = false;
        }
        field(26; "Applies-to Doc. No."; Code[20])
        {
            Caption = 'Factura que liquida';
            Editable = false;
        }
        field(27; "Difference Amount"; Decimal)
        {
            Caption = 'Diferencia';
            AutoFormatType = 1;
            Editable = false;
        }
        field(28; "Related Entry No."; Integer)
        {
            Caption = 'Movimiento de banco con diferencia';
            Editable = false;
        }
        field(29; "Difference Entry No."; Integer)
        {
            Caption = 'Movimiento del ajuste';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Import Entry No.", "Line No.") { Clustered = true; }
        key(Status; Status, "Bank Account No.") { }
        key(Ledger; "Bank Ledger Entry No.") { }
    }

    trigger OnModify()
    var
        Audit: Codeunit "KFA Audit";
    begin
        if (Rec."Transaction Date" <> xRec."Transaction Date") or (Rec.Debit <> xRec.Debit) or (Rec.Credit <> xRec.Credit) then begin
            Rec."Edited By User" := true;
            Audit.Log('CORREGIR_MOVIMIENTO', Rec.TableCaption(), StrSubstNo(KeyTok, Rec."Import Entry No.", Rec."Line No."),
                StrSubstNo(EditTok, xRec."Transaction Date", xRec.Debit, xRec.Credit, Rec."Transaction Date", Rec.Debit, Rec.Credit));
        end;
    end;

    var
        NotEditableErr: Label 'No puedes cambiar %1: la lectura ya se validó. Si el banco cometió un error, recházala y vuelve a subir el estado de cuenta.', Comment = '%1 = campo';
        KeyTok: Label '%1/%2', Locked = true;
        EditTok: Label 'Antes: %1 cargo %2 abono %3. Después: %4 cargo %5 abono %6.', Comment = '%1 = fecha anterior, %2 = cargo anterior, %3 = abono anterior, %4 = fecha nueva, %5 = cargo nuevo, %6 = abono nuevo';

    local procedure CheckEditable(FieldName: Text)
    var
        StatementImport: Record "KFA Statement Import";
    begin
        if not StatementImport.Get(Rec."Import Entry No.") then
            exit;
        if not (StatementImport.Status in [StatementImport.Status::Read, StatementImport.Status::"Needs Review"]) then
            Error(NotEditableErr, FieldName);
    end;
}

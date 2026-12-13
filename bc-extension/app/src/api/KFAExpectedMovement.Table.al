/// <summary>
/// Movimientos que otro sistema avisa que van a aparecer en el banco: dispersiones de KOSMOS Nómina, reembolsos de
/// KOSMOS Gastos, pagos de impuestos de KOSMOS Impuestos. Ayudan a conciliar cuando el concepto del banco no dice nada.
/// Origen + ID externo es único: reenviar el mismo aviso no lo duplica.
/// </summary>
table 50508 "KFA Expected Movement"
{
    Caption = 'Movimiento bancario esperado';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Expected Movements";
    LookupPageId = "KFA Expected Movements";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Movimiento';
            AutoIncrement = true;
        }
        field(2; Source; Enum "KFA Expected Source")
        {
            Caption = 'Origen';
        }
        field(3; "External ID"; Text[100])
        {
            Caption = 'ID en el sistema de origen';
        }
        field(4; "Bank Account No."; Code[20])
        {
            Caption = 'Cuenta bancaria';
            TableRelation = "Bank Account";
        }
        field(5; "Expected Date"; Date)
        {
            Caption = 'Fecha esperada';
        }
        field(6; Amount; Decimal)
        {
            Caption = 'Importe (negativo = sale)';
            AutoFormatType = 1;
        }
        field(7; Reference; Text[100])
        {
            Caption = 'Referencia';
        }
        field(8; "Counterparty Name"; Text[100])
        {
            Caption = 'Tercero';
        }
        field(9; "Counterparty RFC"; Code[13])
        {
            Caption = 'RFC del tercero';
        }
        field(10; Description; Text[250])
        {
            Caption = 'Descripción';
        }
        field(11; Matched; Boolean)
        {
            Caption = 'Ya apareció en el banco';
            Editable = false;
        }
        field(12; "Matched Import No."; Integer)
        {
            Caption = 'Estado de cuenta';
            Editable = false;
        }
        field(13; "Matched Line No."; Integer)
        {
            Caption = 'Renglón';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(External; Source, "External ID") { Unique = true; }
        key(Pending; "Bank Account No.", Matched, Amount) { }
    }
}

/// <summary>
/// Reglas de texto para reconocer conceptos bancarios (comisiones, IVA, intereses, SPEI…). La regla con menor
/// prioridad gana. Banco vacío = aplica a todos los bancos.
/// </summary>
table 50502 "KFA Concept Rule"
{
    Caption = 'Regla de concepto bancario';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Concept Rules";
    LookupPageId = "KFA Concept Rules";

    fields
    {
        field(1; "Code"; Code[20])
        {
            Caption = 'Código';
        }
        field(2; "Bank Code"; Code[10])
        {
            Caption = 'Banco';
            TableRelation = "KFA Mexican Bank";
        }
        field(3; "Text Contains"; Text[100])
        {
            Caption = 'El concepto contiene';
        }
        field(4; "Concept Type"; Enum "KFA Concept Type")
        {
            Caption = 'Tipo de concepto';
        }
        field(5; "G/L Account No."; Code[20])
        {
            Caption = 'Cuenta contable';
            TableRelation = "G/L Account" where("Account Type" = const(Posting), Blocked = const(false));
        }
        field(6; Priority; Integer)
        {
            Caption = 'Prioridad';
            InitValue = 100;
        }
        field(7; Enabled; Boolean)
        {
            Caption = 'Activa';
            InitValue = true;
        }
        field(8; "SAT Account Hint"; Text[30])
        {
            Caption = 'Cuenta SAT de referencia';
        }
    }

    keys
    {
        key(PK; "Code") { Clustered = true; }
        key(Priority; Priority) { }
    }
}

/// <summary>
/// Pagos a proveedores de facturas a crédito (PPD): el proveedor debe mandar su complemento de pago (CFDI tipo P).
/// Mientras falte, el asistente lo pide y, si la empresa lo configura, detiene el siguiente pago a ese proveedor.
/// </summary>
table 50518 "KFA Vendor Complement"
{
    Caption = 'Complemento de pago de proveedor';
    DataClassification = CustomerContent;
    LookupPageId = "KFA Vendor Complements";
    DrillDownPageId = "KFA Vendor Complements";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Folio';
            AutoIncrement = true;
        }
        field(2; "Vendor No."; Code[20])
        {
            Caption = 'Proveedor';
            TableRelation = Vendor;
        }
        field(3; "Vendor Name"; Text[100])
        {
            Caption = 'Nombre';
        }
        field(4; "Payment Entry No."; Integer)
        {
            Caption = 'Movimiento del pago';
            TableRelation = "Vendor Ledger Entry";
        }
        field(5; "Payment Document No."; Code[20])
        {
            Caption = 'Documento del pago';
        }
        field(6; "Payment Date"; Date)
        {
            Caption = 'Fecha del pago';
        }
        field(7; Amount; Decimal)
        {
            Caption = 'Importe pagado';
            AutoFormatType = 1;
        }
        field(8; "Currency Code"; Code[10])
        {
            Caption = 'Moneda';
        }
        field(9; Invoices; Text[250])
        {
            Caption = 'Facturas que pagó';
        }
        field(10; Status; Enum "KFA Complement Status")
        {
            Caption = 'Estado';
        }
        field(11; "Requested Count"; Integer)
        {
            Caption = 'Veces que se pidió';
        }
        field(12; "Last Requested At"; DateTime)
        {
            Caption = 'Último pedido';
        }
        field(13; "Received UUID"; Text[36])
        {
            Caption = 'UUID del complemento';
        }
        field(14; "Received At"; DateTime)
        {
            Caption = 'Recibido el';
        }
        field(15; "Received By"; Code[50])
        {
            Caption = 'Registró';
            DataClassification = EndUserIdentifiableInformation;
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(Payment; "Payment Entry No.") { }
        key(VendorStatus; "Vendor No.", Status, "Payment Date") { }
    }
}

/// <summary>
/// Cada archivo que llega al buzón único (facturas@): por correo a través del servicio KOSMOS o Power Automate, por la
/// API o subido a mano. El asistente lo clasifica y lo manda a su módulo; lo que no es de cuentas por pagar se archiva.
/// Un PDF o una foto sin XML se lee con IA: factura de proveedor o comprobante de pago de un cliente.
/// </summary>
table 50519 "KFA Mailbox Item"
{
    Caption = 'Documento del buzón único';
    DataClassification = CustomerContent;
    LookupPageId = "KFA Mailbox";
    DrillDownPageId = "KFA Mailbox";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Folio';
            AutoIncrement = true;
        }
        field(2; "Received At"; DateTime)
        {
            Caption = 'Recibido el';
        }
        field(3; Source; Text[30])
        {
            Caption = 'Origen';
        }
        field(4; Sender; Text[250])
        {
            Caption = 'Remitente';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(5; Subject; Text[250])
        {
            Caption = 'Asunto';
        }
        field(6; "Message ID"; Text[250])
        {
            Caption = 'Id. del mensaje';
        }
        field(7; "File Name"; Text[250])
        {
            Caption = 'Archivo';
        }
        field(8; Content; Blob)
        {
            Caption = 'Contenido';
        }
        field(9; Kind; Enum "KFA Mailbox Kind")
        {
            Caption = 'Tipo';
        }
        field(10; Status; Enum "KFA Mailbox Status")
        {
            Caption = 'Estado';
        }
        field(11; Note; Text[500])
        {
            Caption = 'Qué pasó';
        }
        field(12; UUID; Text[36])
        {
            Caption = 'UUID';
        }
        field(13; "Issuer RFC"; Code[13])
        {
            Caption = 'RFC del emisor';
        }
        field(14; "Issuer Name"; Text[250])
        {
            Caption = 'Emisor';
        }
        field(15; "Receiver RFC"; Code[13])
        {
            Caption = 'RFC del receptor';
        }
        field(16; "Document Type"; Code[1])
        {
            Caption = 'Tipo de comprobante';
        }
        field(17; "Vendor Invoice No."; Code[35])
        {
            Caption = 'Serie y folio';
        }
        field(18; "Document Date"; Date)
        {
            Caption = 'Fecha del CFDI';
        }
        field(19; Subtotal; Decimal)
        {
            Caption = 'Subtotal';
            AutoFormatType = 1;
        }
        field(20; Discount; Decimal)
        {
            Caption = 'Descuento';
            AutoFormatType = 1;
        }
        field(21; Total; Decimal)
        {
            Caption = 'Total';
            AutoFormatType = 1;
        }
        field(22; "Currency Code"; Code[10])
        {
            Caption = 'Moneda';
        }
        field(23; "Vendor No."; Code[20])
        {
            Caption = 'Proveedor';
            TableRelation = Vendor;
        }
        field(24; "Receipt Nos."; Text[250])
        {
            Caption = 'Recepciones';
        }
        field(25; "Purchase Document No."; Code[20])
        {
            Caption = 'Documento de compra';
        }
        field(26; "Related Entry No."; Integer)
        {
            Caption = 'Complemento registrado';
        }
        field(27; "Read By AI"; Boolean)
        {
            Caption = 'Leído con IA';
        }
        field(28; "Customer No."; Code[20])
        {
            Caption = 'Cliente';
            TableRelation = Customer;
        }
        field(29; "Mentioned References"; Text[250])
        {
            Caption = 'Referencias que menciona';
        }
        field(30; "Applies-to Invoices"; Text[250])
        {
            Caption = 'Facturas que liquida';
        }
        field(31; "Bank Account No."; Code[20])
        {
            Caption = 'Cuenta bancaria';
            TableRelation = "Bank Account";
        }
        field(32; "Payment Reference"; Text[100])
        {
            Caption = 'Referencia del pago';
        }
        field(33; "Journal Document No."; Code[20])
        {
            Caption = 'Documento del diario';
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(Uuid; UUID) { }
        key(Message; "Message ID") { }
        key(Queue; Status, "Received At") { }
    }
}

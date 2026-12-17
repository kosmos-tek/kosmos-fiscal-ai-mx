/// <summary>Qué es cada archivo que llega al buzón único.</summary>
enum 50515 "KFA Mailbox Kind"
{
    Extensible = false;
    Caption = 'Tipo de documento del buzón';

    value(0; " ") { Caption = ' '; }
    value(1; "Vendor Invoice") { Caption = 'Factura de proveedor'; }
    value(2; "Vendor Credit Memo") { Caption = 'Nota de crédito de proveedor'; }
    value(3; "Vendor Payment Complement") { Caption = 'Complemento de pago de proveedor'; }
    value(4; Payroll) { Caption = 'Recibo de nómina'; }
    value(5; "Own Document") { Caption = 'Emitido por esta empresa'; }
    value(6; "Not For Us") { Caption = 'A nombre de otra empresa'; }
    value(7; "PDF Companion") { Caption = 'PDF de un XML recibido'; }
    value(8; "PDF Without XML") { Caption = 'PDF o foto sin XML'; }
    value(9; Other) { Caption = 'Otro'; }
    value(10; "Customer Payment Receipt") { Caption = 'Comprobante de pago de cliente'; }
}

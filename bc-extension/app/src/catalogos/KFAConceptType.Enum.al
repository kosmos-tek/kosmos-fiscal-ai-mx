/// <summary>Tipo de concepto bancario, detectado con las reglas de texto de cada banco.</summary>
enum 50503 "KFA Concept Type"
{
    Extensible = true;
    Caption = 'Tipo de concepto';

    value(0; Other) { Caption = 'Otro'; }
    value(1; "Bank Fee") { Caption = 'Comisión bancaria'; }
    value(2; "VAT on Fee") { Caption = 'IVA de comisión'; }
    value(3; Interest) { Caption = 'Intereses ganados'; }
    value(4; "Withheld ISR") { Caption = 'ISR retenido por el banco'; }
    value(5; "SPEI In") { Caption = 'SPEI recibido'; }
    value(6; "SPEI Out") { Caption = 'SPEI enviado'; }
    value(7; Check) { Caption = 'Cheque'; }
    value(8; "Card Deposit") { Caption = 'Depósito con tarjeta (TPV)'; }
    value(9; "Own Transfer") { Caption = 'Traspaso entre cuentas propias'; }
    value(10; Payroll) { Caption = 'Dispersión de nómina'; }
    value(11; Tax) { Caption = 'Pago de impuestos (SAT)'; }
}

/// <summary>Qué propone el asistente para un movimiento del banco que no está capturado en Business Central.</summary>
enum 50513 "KFA Proposal Kind"
{
    Extensible = false;
    Caption = 'Propuesta de captura';

    value(0; " ") { Caption = ' '; }
    value(1; "Customer Payment") { Caption = 'Cobro de cliente'; }
    value(2; "Vendor Payment") { Caption = 'Pago a proveedor'; }
    value(3; Difference) { Caption = 'Ajuste por diferencia'; }
    value(4; Unidentified) { Caption = 'Sin identificar'; }
}

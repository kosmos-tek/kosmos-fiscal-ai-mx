/// <summary>Qué se aprueba. Cada tipo tiene sus propios niveles por monto; sin niveles, no se pide aprobación.</summary>
enum 50504 "KFA Approval Type"
{
    Extensible = false;
    Caption = 'Tipo de aprobación';

    value(0; Reconciliation) { Caption = 'Conciliación de un movimiento'; }
    value(1; Reading) { Caption = 'Validar una lectura con dudas'; }
    value(2; "Bank Account Change") { Caption = 'Cambio de cuenta bancaria de proveedor'; }
}

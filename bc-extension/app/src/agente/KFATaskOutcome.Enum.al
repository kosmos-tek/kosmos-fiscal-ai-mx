/// <summary>Cómo terminó la propuesta del agente. Es lo que alimenta la autonomía y la memoria del cliente.</summary>
enum 50510 "KFA Task Outcome"
{
    Extensible = false;
    Caption = 'Resultado';

    value(0; " ") { Caption = ' '; }
    value(1; Confirmed) { Caption = 'Confirmada sin cambios'; }
    value(2; Corrected) { Caption = 'Corregida por una persona'; }
    value(3; Rejected) { Caption = 'Rechazada'; }
    value(4; Reverted) { Caption = 'Revertida en el muestreo'; }
    value(5; "Sample OK") { Caption = 'Revisada en el muestreo: correcta'; }
}

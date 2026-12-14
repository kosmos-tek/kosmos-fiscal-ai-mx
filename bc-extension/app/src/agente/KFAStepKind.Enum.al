/// <summary>Tipo de paso en la línea de tiempo de una tarea.</summary>
enum 50511 "KFA Step Kind"
{
    Extensible = false;
    Caption = 'Tipo de paso';

    value(0; Info) { Caption = 'Información'; }
    value(1; Action) { Caption = 'Acción del asistente'; }
    value(2; Check) { Caption = 'Validación'; }
    value(3; Attention) { Caption = 'Necesita a una persona'; }
    value(4; Human) { Caption = 'Decisión de una persona'; }
    value(5; Instruction) { Caption = 'Instrucción al asistente'; }
}

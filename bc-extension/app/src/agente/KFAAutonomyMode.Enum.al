/// <summary>
/// Cuánto puede hacer el agente solo en un proceso. La autonomía se gana con propuestas aprobadas sin corrección y se
/// pierde sola con un error: no se configura «a ojo».
/// </summary>
enum 50508 "KFA Autonomy Mode"
{
    Extensible = false;
    Caption = 'Autonomía';

    value(0; Off) { Caption = 'Apagado'; }
    value(1; Learning) { Caption = 'Aprendiendo (una persona confirma todo)'; }
    value(2; Autonomous) { Caption = 'Automático dentro de los límites'; }
}

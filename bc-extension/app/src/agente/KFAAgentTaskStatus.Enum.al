/// <summary>Estado de una tarea del agente (como la guía de una paquetería).</summary>
enum 50509 "KFA Agent Task Status"
{
    Extensible = false;
    Caption = 'Estado de la tarea';

    value(0; New) { Caption = 'Nueva'; }
    value(1; Working) { Caption = 'Trabajando'; }
    value(2; "Needs Attention") { Caption = 'Necesita tu atención'; }
    value(3; "Waiting Approval") { Caption = 'Esperando aprobación'; }
    value(4; Done) { Caption = 'Terminada'; }
    value(5; "Done Automatically") { Caption = 'Terminada sola'; }
    value(6; Rejected) { Caption = 'Rechazada'; }
    value(7; Failed) { Caption = 'Falló'; }
    value(8; Stopped) { Caption = 'Detenida'; }
}

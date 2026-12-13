enum 50505 "KFA Approval Status"
{
    Extensible = false;
    Caption = 'Estado de la aprobación';

    value(0; Pending) { Caption = 'Pendiente'; }
    value(1; Approved) { Caption = 'Aprobada'; }
    value(2; Rejected) { Caption = 'Rechazada'; }
}

/// <summary>Estado de conciliación de cada movimiento leído.</summary>
enum 50502 "KFA Line Status"
{
    Extensible = false;
    Caption = 'Estado del movimiento';

    value(0; Open) { Caption = 'Sin conciliar'; }
    value(1; Proposed) { Caption = 'Propuesto: revisar'; }
    value(2; "Pending Approval") { Caption = 'Pendiente de aprobación'; }
    value(3; "Auto Applied") { Caption = 'Conciliado automático'; }
    value(4; Applied) { Caption = 'Conciliado'; }
    value(5; Journal) { Caption = 'En diario'; }
    value(6; Ignored) { Caption = 'Ignorado'; }
}

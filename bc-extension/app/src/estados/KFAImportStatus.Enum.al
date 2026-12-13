/// <summary>Trayecto de un estado de cuenta: leído → (por revisar) → validado → en conciliación → conciliado.</summary>
enum 50501 "KFA Import Status"
{
    Extensible = false;
    Caption = 'Estado de la importación';

    value(0; Read) { Caption = 'Leído'; }
    value(1; "Needs Review") { Caption = 'Por revisar'; }
    value(2; Validated) { Caption = 'Validado'; }
    value(3; Reconciling) { Caption = 'En conciliación'; }
    value(4; Completed) { Caption = 'Conciliado'; }
    value(5; Rejected) { Caption = 'Rechazado'; }
}

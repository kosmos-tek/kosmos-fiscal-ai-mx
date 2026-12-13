/// <summary>Sistema que avisa de un movimiento bancario esperado (por ejemplo, una dispersión de nómina).</summary>
enum 50506 "KFA Expected Source"
{
    Extensible = true;
    Caption = 'Origen';

    value(0; Other) { Caption = 'Otro'; }
    value(1; "KOSMOS Gastos") { Caption = 'KOSMOS Gastos'; }
    value(2; "KOSMOS Nomina") { Caption = 'KOSMOS Nómina'; }
    value(3; "KOSMOS Impuestos") { Caption = 'KOSMOS Impuestos'; }
    value(4; Manual) { Caption = 'Captura manual'; }
}

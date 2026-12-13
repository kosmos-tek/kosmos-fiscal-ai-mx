/// <summary>Para la app de Entra de KOSMOS Gastos, Nómina e Impuestos: sólo publica movimientos esperados por API.</summary>
permissionset 50505 "KFA INTEGRATION"
{
    Caption = 'KOSMOS Fiscal AI - integración API';
    Assignable = true;
    Permissions =
        tabledata "KFA Expected Movement" = RIMD,
        table "KFA Expected Movement" = X,
        page "KFA Expected Movement API" = X;
}

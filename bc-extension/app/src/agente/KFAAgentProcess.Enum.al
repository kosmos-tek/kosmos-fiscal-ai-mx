/// <summary>Procesos que atiende el agente de KOSMOS Fiscal AI MX. Cada uno gana su autonomía por separado.</summary>
enum 50507 "KFA Agent Process"
{
    Extensible = false;
    Caption = 'Proceso del asistente';

    value(0; "Bank Statement") { Caption = 'Estados de cuenta y conciliación'; }
    value(1; "CFDI Audit") { Caption = 'Auditoría de CFDI contra la contabilidad'; }
    value(2; Payables) { Caption = 'Cuentas por pagar sin captura'; }
    value(3; Collections) { Caption = 'Cobranza'; }
    value(4; "Payment Complement") { Caption = 'Complementos de pago'; }
    value(5; Expenses) { Caption = 'Gastos y reembolsos'; }
    value(6; Purchasing) { Caption = 'Compras e inventario'; }
    value(7; "Month Close") { Caption = 'Cierre mensual'; }
    value(8; "Vendor Onboarding") { Caption = 'Alta de proveedores'; }
    value(9; "Sales Orders") { Caption = 'Pedidos de venta desde correo'; }
    value(10; "Cash Flow") { Caption = 'Flujo de efectivo y pagos'; }
    value(11; "Fraud Watch") { Caption = 'Antifraude'; }
}

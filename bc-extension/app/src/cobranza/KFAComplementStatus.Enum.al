/// <summary>Dónde va el complemento de pago que un proveedor nos debe.</summary>
enum 50514 "KFA Complement Status"
{
    Extensible = false;
    Caption = 'Estado del complemento';

    value(0; Pending) { Caption = 'Pendiente'; }
    value(1; Requested) { Caption = 'Pedido al proveedor'; }
    value(2; Received) { Caption = 'Recibido'; }
}

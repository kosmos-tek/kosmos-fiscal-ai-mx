/// <summary>
/// Manda un correo de cobranza o de complemento por su cuenta, para que un error de correo sólo deshaga ese envío.
/// Lo usa la revisión diaria cuando el proceso ya ganó su autonomía.
/// </summary>
codeunit 50532 "KFA Collections Send"
{
    TableNo = "KFA Agent Task";

    trigger OnRun()
    var
        CollectionsMgt: Codeunit "KFA Collections Mgt";
    begin
        CollectionsMgt.Execute(Rec);
    end;
}

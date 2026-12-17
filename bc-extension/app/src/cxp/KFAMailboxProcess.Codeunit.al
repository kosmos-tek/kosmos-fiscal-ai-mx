/// <summary>Procesa un archivo del buzón único en su propia transacción, para que un error no detenga a los demás.</summary>
codeunit 50535 "KFA Mailbox Process"
{
    TableNo = "KFA Mailbox Item";

    trigger OnRun()
    var
        PayablesMgt: Codeunit "KFA Payables Mgt";
    begin
        PayablesMgt.Process(Rec);
    end;
}

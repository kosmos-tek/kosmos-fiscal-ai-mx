/// <summary>Aplica una decisión remota en su propia transacción: si una regla la rechaza, no deja nada a medias.</summary>
codeunit 50523 "KFA Apply Remote Decision"
{
    TableNo = "KFA Remote Approval";
    Permissions = tabledata "KFA Approval Entry" = rm;

    trigger OnRun()
    var
        ApprovalEntry: Record "KFA Approval Entry";
        ApprovalMgt: Codeunit "KFA Approval Mgt";
    begin
        ApprovalEntry.Get(Rec."Approval Entry No.");
        ApprovalMgt.DecideRemote(ApprovalEntry, Rec."Decision Approve", Rec."Decision Comment", Rec."User ID", Format(Rec.Channel));
    end;
}

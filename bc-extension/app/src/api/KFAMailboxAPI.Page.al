/// <summary>
/// API del buzón único: el servicio KOSMOS o Power Automate entregan aquí cada adjunto que llega a facturas@.
/// POST /api/kosmostek/fiscalAI/v1.0/companies({id})/mailboxItems con fileName, contentBase64 y, si se tienen, sender,
/// subject y messageId (el mismo para el XML y el PDF de un correo). La respuesta trae en qué quedó.
/// </summary>
page 50551 "KFA Mailbox API"
{
    PageType = API;
    Caption = 'mailboxItem', Locked = true;
    APIPublisher = 'kosmostek';
    APIGroup = 'fiscalAI';
    APIVersion = 'v1.0';
    EntityName = 'mailboxItem';
    EntitySetName = 'mailboxItems';
    SourceTable = "KFA Mailbox Item";
    DelayedInsert = true;
    ODataKeyFields = SystemId;
    Extensible = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Records)
            {
                field(id; Rec.SystemId)
                {
                    Caption = 'id', Locked = true;
                    Editable = false;
                }
                field(entryNo; Rec."Entry No.")
                {
                    Caption = 'entryNo', Locked = true;
                    Editable = false;
                }
                field(fileName; Rec."File Name")
                {
                    Caption = 'fileName', Locked = true;
                }
                field(sender; Rec.Sender)
                {
                    Caption = 'sender', Locked = true;
                }
                field(subject; Rec.Subject)
                {
                    Caption = 'subject', Locked = true;
                }
                field(messageId; Rec."Message ID")
                {
                    Caption = 'messageId', Locked = true;
                }
                field(source; Rec.Source)
                {
                    Caption = 'source', Locked = true;
                }
                field(contentBase64; ContentBase64)
                {
                    Caption = 'contentBase64', Locked = true;
                }
                field(kind; Rec.Kind)
                {
                    Caption = 'kind', Locked = true;
                    Editable = false;
                }
                field(status; Rec.Status)
                {
                    Caption = 'status', Locked = true;
                    Editable = false;
                }
                field(note; Rec.Note)
                {
                    Caption = 'note', Locked = true;
                    Editable = false;
                }
                field(uuid; Rec.UUID)
                {
                    Caption = 'uuid', Locked = true;
                    Editable = false;
                }
                field(purchaseDocumentNo; Rec."Purchase Document No.")
                {
                    Caption = 'purchaseDocumentNo', Locked = true;
                    Editable = false;
                }
                field(receivedAt; Rec."Received At")
                {
                    Caption = 'receivedAt', Locked = true;
                    Editable = false;
                }
            }
        }
    }

    var
        ContentBase64: Text;
        MissingContentErr: Label 'Falta el archivo: manda fileName y contentBase64 (el XML o PDF en Base64).';

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        Received: Record "KFA Mailbox Item";
        PayablesMgt: Codeunit "KFA Payables Mgt";
        Base64: Codeunit "Base64 Convert";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        if (ContentBase64 = '') or (Rec."File Name" = '') then
            Error(MissingContentErr);
        TempBlob.CreateOutStream(OutStr);
        Base64.FromBase64(ContentBase64, OutStr);
        TempBlob.CreateInStream(InStr);
        Received.Get(PayablesMgt.Receive(Rec."File Name", Rec.Sender, Rec.Subject, Rec."Message ID", InStr, Rec.Source));
        Rec := Received;
        exit(false);
    end;
}

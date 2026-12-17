/// <summary>Hace las veces de la IA en las pruebas: entrega la lectura que se le dio, sin llamar a ningún servicio.</summary>
codeunit 50610 "KFA Test AI Document"
{
    EventSubscriberInstance = Manual;

    var
        DocumentText: Text;

    procedure SetDocument(NewDocumentText: Text)
    begin
        DocumentText := NewDocumentText;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Payables Mgt", 'OnBeforeReadWithAI', '', false, false)]
    local procedure ReadWithAI(FileName: Text; ContentBase64: Text; var Document: JsonObject; var Handled: Boolean)
    begin
        if DocumentText = '' then
            exit;
        Document.ReadFrom(DocumentText);
        Handled := true;
    end;
}

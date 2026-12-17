#if KOSMOS_COMPLETA
/// <summary>
/// Edición Completa: llama a la API de Claude con la llave del cliente (o a su despliegue en Microsoft Foundry).
/// Pide la respuesta en streaming para que una lectura larga no se corte por tiempo, y obliga a que la salida cumpla
/// el esquema JSON (salidas estructuradas). Si el modelo se niega o se queda sin espacio, no inventa: marca el error.
/// </summary>
codeunit 50507 "KFA Claude Client"
{
    Access = Internal;

    var
        AnthropicVersionTok: Label '2026-10-21', Locked = true;
        NoKeyErr: Label 'Falta la llave de la API de Claude. Captúrala en Configuración de KOSMOS Fiscal AI.';
        NoEndpointErr: Label 'Falta la dirección de la API de Claude en la configuración.';
        CallFailedErr: Label 'No se pudo conectar con Claude (%1). Revisa tu conexión e intenta de nuevo.', Comment = '%1 = detalle técnico';
        ApiErr: Label 'Claude respondió %1: %2', Comment = '%1 = código HTTP, %2 = mensaje';
        RefusalErr: Label 'Claude no quiso procesar este documento. Revisa que sea un estado de cuenta y concílialo a mano.';
        TruncatedErr: Label 'El documento es demasiado largo para leerse de una vez. Divide el PDF por quincena o por página e intenta de nuevo.';
        BadJsonErr: Label 'Claude devolvió una respuesta incompleta. Intenta de nuevo; si persiste, concilia este estado de cuenta a mano.';
        PromptHintLbl: Label 'Pista sobre el formato de este banco: %1', Comment = '%1 = pista';
        TranscribeLbl: Label 'Transcribe el estado de cuenta adjunto siguiendo el esquema.';
        ReadDocumentLbl: Label 'Lee este documento siguiendo el esquema.';

    procedure ReadStatement(PdfBase64: Text; Hint: Text; var Statement: JsonObject; var ModelUsed: Text)
    var
        Setup: Record "KFA Setup";
        AIResources: Codeunit "KFA AI Resources";
        Content: JsonArray;
        Document: JsonObject;
        Source: JsonObject;
        TextBlock: JsonObject;
        UserText: Text;
    begin
        Setup.GetRecordOnce();
        Source.Add('type', 'base64');
        Source.Add('media_type', 'application/pdf');
        Source.Add('data', PdfBase64);
        Document.Add('type', 'document');
        Document.Add('source', Source);
        Content.Add(Document);
        UserText := TranscribeLbl;
        if Hint <> '' then
            UserText += ' ' + StrSubstNo(PromptHintLbl, Hint);
        TextBlock.Add('type', 'text');
        TextBlock.Add('text', UserText);
        Content.Add(TextBlock);
        ModelUsed := Setup."Reading Model";
        Statement := Ask(Setup."Reading Model", AIResources.StatementPrompt(), AIResources.StatementSchema(), 'low', 64000, Content);
    end;

    /// <summary>Lee un PDF o una foto (JPEG o PNG) sin XML: factura o comprobante de pago.</summary>
    procedure ReadDocument(MediaType: Text; ContentBase64: Text; var Document: JsonObject)
    var
        Setup: Record "KFA Setup";
        AIResources: Codeunit "KFA AI Resources";
        Content: JsonArray;
        Block: JsonObject;
        Source: JsonObject;
        TextBlock: JsonObject;
    begin
        Setup.GetRecordOnce();
        Source.Add('type', 'base64');
        Source.Add('media_type', MediaType);
        Source.Add('data', ContentBase64);
        if MediaType = 'application/pdf' then
            Block.Add('type', 'document')
        else
            Block.Add('type', 'image');
        Block.Add('source', Source);
        Content.Add(Block);
        TextBlock.Add('type', 'text');
        TextBlock.Add('text', ReadDocumentLbl);
        Content.Add(TextBlock);
        Document := Ask(Setup."Reading Model", AIResources.DocumentPrompt(), AIResources.DocumentSchema(), 'low', 8000, Content);
    end;

    procedure Suggest(SystemPrompt: Text; Schema: Text; UserText: Text; var Suggestion: JsonObject)
    var
        Setup: Record "KFA Setup";
        Content: JsonArray;
        TextBlock: JsonObject;
    begin
        Setup.GetRecordOnce();
        TextBlock.Add('type', 'text');
        TextBlock.Add('text', UserText);
        Content.Add(TextBlock);
        Suggestion := Ask(Setup."Suggestion Model", SystemPrompt, Schema, 'medium', 4000, Content);
    end;

    /// <summary>Prueba mínima de conexión: pide una respuesta de una palabra.</summary>
    procedure Ping(): Boolean
    var
        Setup: Record "KFA Setup";
        Content: JsonArray;
        TextBlock: JsonObject;
        Result: JsonObject;
    begin
        Setup.GetRecordOnce();
        TextBlock.Add('type', 'text');
        TextBlock.Add('text', 'Responde {"ok":true}');
        Content.Add(TextBlock);
        Result := Ask(Setup."Reading Model", 'Responde sólo con el JSON pedido.',
            '{"type":"object","additionalProperties":false,"required":["ok"],"properties":{"ok":{"type":"boolean"}}}', 'low', 200, Content);
        exit(Result.Contains('ok'));
    end;

    [NonDebuggable]
    local procedure Ask(Model: Text; SystemPrompt: Text; Schema: Text; Effort: Text; MaxTokens: Integer; Content: JsonArray): JsonObject
    var
        Setup: Record "KFA Setup";
        Json: Codeunit "KFA Json";
        Client: HttpClient;
        Request: HttpRequestMessage;
        Response: HttpResponseMessage;
        HttpBody: HttpContent;
        ContentHeaders: HttpHeaders;
        RequestHeaders: HttpHeaders;
        Body: JsonObject;
        SystemBlock: JsonObject;
        CacheControl: JsonObject;
        SystemArray: JsonArray;
        Message: JsonObject;
        Messages: JsonArray;
        OutputConfig: JsonObject;
        Format: JsonObject;
        SchemaObject: JsonObject;
        Result: JsonObject;
        ApiKey: Text;
        BodyText: Text;
        ResponseText: Text;
        OutputText: Text;
        StopReason: Text;
    begin
        Setup.GetRecordOnce();
        if Setup."Claude Endpoint" = '' then
            Error(NoEndpointErr);
        if not Setup.HasClaudeKey() then
            Error(NoKeyErr);
        ApiKey := Setup.GetClaudeKey();

        Body.Add('model', Model);
        Body.Add('max_tokens', MaxTokens);
        Body.Add('stream', true);
        CacheControl.Add('type', 'ephemeral');
        SystemBlock.Add('type', 'text');
        SystemBlock.Add('text', SystemPrompt);
        SystemBlock.Add('cache_control', CacheControl);
        SystemArray.Add(SystemBlock);
        Body.Add('system', SystemArray);
        SchemaObject.ReadFrom(Schema);
        Format.Add('type', 'json_schema');
        Format.Add('schema', SchemaObject);
        OutputConfig.Add('effort', Effort);
        OutputConfig.Add('format', Format);
        Body.Add('output_config', OutputConfig);
        Message.Add('role', 'user');
        Message.Add('content', Content);
        Messages.Add(Message);
        Body.Add('messages', Messages);
        Body.WriteTo(BodyText);

        Request.Method := 'POST';
        Request.SetRequestUri(Setup."Claude Endpoint");
        Request.GetHeaders(RequestHeaders);
        RequestHeaders.Add(Setup."Claude Key Header", ApiKey);
        RequestHeaders.Add('anthropic-version', AnthropicVersionTok);
        HttpBody.WriteFrom(BodyText);
        HttpBody.GetHeaders(ContentHeaders);
        ContentHeaders.Remove('Content-Type');
        ContentHeaders.Add('Content-Type', 'application/json');
        Request.Content := HttpBody;
        if Setup."Request Timeout (ms)" > 0 then
            Client.Timeout := Setup."Request Timeout (ms)";

        if not Client.Send(Request, Response) then
            Error(CallFailedErr, GetLastErrorText());
        Response.Content.ReadAs(ResponseText);
        if not Response.IsSuccessStatusCode() then
            Error(ApiErr, Response.HttpStatusCode(), Json.ErrorMessage(ResponseText));

        ParseStream(ResponseText, OutputText, StopReason);
        case StopReason of
            'refusal':
                Error(RefusalErr);
            'max_tokens':
                Error(TruncatedErr);
        end;
        if not Result.ReadFrom(OutputText) then
            Error(BadJsonErr);
        exit(Result);
    end;

    /// <summary>Junta los fragmentos text_delta del stream SSE y toma el stop_reason de message_delta.</summary>
    local procedure ParseStream(StreamText: Text; var OutputText: Text; var StopReason: Text)
    var
        Json: Codeunit "KFA Json";
        Builder: TextBuilder;
        StreamEvent: JsonObject;
        Delta: JsonObject;
        ErrorObject: JsonObject;
        Lines: List of [Text];
        Line: Text;
        EventType: Text;
        Lf: Text[1];
    begin
        Lf[1] := 10;
        Lines := StreamText.Split(Lf);
        foreach Line in Lines do begin
            Line := Line.TrimEnd();
            if Line.StartsWith('data:') then
                if StreamEvent.ReadFrom(Line.Substring(6).Trim()) then begin
                    EventType := Json.GetText(StreamEvent, 'type');
                    case EventType of
                        'content_block_delta':
                            if Json.GetObject(StreamEvent, 'delta', Delta) then
                                if Json.GetText(Delta, 'type') = 'text_delta' then
                                    Builder.Append(Json.GetText(Delta, 'text'));
                        'message_delta':
                            if Json.GetObject(StreamEvent, 'delta', Delta) then
                                if Json.GetText(Delta, 'stop_reason') <> '' then
                                    StopReason := Json.GetText(Delta, 'stop_reason');
                        'error':
                            if Json.GetObject(StreamEvent, 'error', ErrorObject) then
                                Error(ApiErr, Json.GetText(ErrorObject, 'type'), Json.GetText(ErrorObject, 'message'));
                    end;
                    Clear(StreamEvent);
                end;
        end;
        OutputText := Builder.ToText();
    end;
}
#endif

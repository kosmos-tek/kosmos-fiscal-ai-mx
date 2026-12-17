#if KOSMOS_COMPLETA
/// <summary>
/// Edición Completa: cualquier IA que hable la API de chat completions de OpenAI (OpenAI, Gemini, Grok, Mistral,
/// DeepSeek, una IA local en el servidor del cliente u otra). Sirve para sugerencias y clasificación. Leer PDF sólo
/// se permite con OpenAI (acepta el PDF completo); con los demás, lee el PDF con Claude o con el servicio KOSMOS.
/// La respuesta siempre se valida contra el esquema y, como con cualquier IA, el candado contable y la autonomía
/// ganada deciden si algo se aplica.
/// </summary>
codeunit 50524 "KFA OpenAI Compat Client"
{
    Access = Internal;

    var
        BearerTok: Label 'Bearer %1', Locked = true;
        DataUrlTok: Label 'data:application/pdf;base64,%1', Locked = true;
        ImageDataUrlTok: Label 'data:%1;base64,%2', Locked = true;
        SchemaInPromptTok: Label '%1\n\nResponde sólo con un objeto JSON que cumpla este esquema: %2', Locked = true;
        NoConfigErr: Label 'Faltan la dirección o el modelo de tu IA en Configuración de KOSMOS Fiscal AI.';
        NoKeyErr: Label 'Falta la llave de tu IA en Configuración de KOSMOS Fiscal AI.';
        NoConsentErr: Label 'KOSMOS TEK no recomienda DeepSeek: guarda y procesa la información en servidores en China. Su uso es decisión y responsabilidad de tu empresa; para usarlo, un administrador debe dar el consentimiento en la configuración. Si no, elige otro proveedor.';
        CannotReadErr: Label 'Este proveedor no lee PDF completos de forma confiable. Para leer estados de cuenta usa Claude, OpenAI o el servicio KOSMOS; este proveedor se queda para sugerencias.';
        CallFailedErr: Label 'No se pudo conectar con tu IA (%1). Revisa la dirección y tu conexión.', Comment = '%1 = detalle técnico';
        ApiErr: Label 'Tu IA respondió %1: %2', Comment = '%1 = código HTTP, %2 = mensaje';
        BadJsonErr: Label 'Tu IA devolvió una respuesta que no cumple el formato. Revisa este caso a mano.';
        RefusalErr: Label 'Tu IA no quiso responder. Revisa este caso a mano.';
        TruncatedErr: Label 'La respuesta de tu IA se cortó (límite de tokens). Revisa este caso a mano o usa un modelo con más salida.';

    procedure Suggest(SystemPrompt: Text; Schema: Text; UserText: Text; var Suggestion: JsonObject)
    var
        UserContent: JsonArray;
    begin
        UserContent.Add(TextPart(UserText));
        Suggestion := Ask(SystemPrompt, Schema, UserContent, 4000);
    end;

    procedure ReadStatement(SystemPrompt: Text; Schema: Text; PdfBase64: Text; Hint: Text; var Statement: JsonObject; var ModelUsed: Text)
    var
        Setup: Record "KFA Setup";
        UserContent: JsonArray;
        FilePart: JsonObject;
        FileObject: JsonObject;
    begin
        Setup.GetRecordOnce();
        if Setup."AI Provider" <> Setup."AI Provider"::OpenAI then
            Error(CannotReadErr);
        FileObject.Add('filename', 'estado-de-cuenta.pdf');
        FileObject.Add('file_data', StrSubstNo(DataUrlTok, PdfBase64));
        FilePart.Add('type', 'file');
        FilePart.Add('file', FileObject);
        UserContent.Add(FilePart);
        UserContent.Add(TextPart(Hint));
        Statement := Ask(SystemPrompt, Schema, UserContent, 32000);
        ModelUsed := Setup."Compatible Model";
    end;

    /// <summary>Lee un PDF o una foto sin XML. Sólo con OpenAI, que acepta el archivo completo.</summary>
    procedure ReadDocument(SystemPrompt: Text; Schema: Text; FileName: Text; MediaType: Text; ContentBase64: Text; var Document: JsonObject)
    var
        Setup: Record "KFA Setup";
        UserContent: JsonArray;
        FilePart: JsonObject;
        FileObject: JsonObject;
        ImageObject: JsonObject;
    begin
        Setup.GetRecordOnce();
        if Setup."AI Provider" <> Setup."AI Provider"::OpenAI then
            Error(CannotReadErr);
        if MediaType = 'application/pdf' then begin
            FileObject.Add('filename', FileName);
            FileObject.Add('file_data', StrSubstNo(DataUrlTok, ContentBase64));
            FilePart.Add('type', 'file');
            FilePart.Add('file', FileObject);
        end else begin
            ImageObject.Add('url', StrSubstNo(ImageDataUrlTok, MediaType, ContentBase64));
            FilePart.Add('type', 'image_url');
            FilePart.Add('image_url', ImageObject);
        end;
        UserContent.Add(FilePart);
        UserContent.Add(TextPart('Lee este documento siguiendo el esquema.'));
        Document := Ask(SystemPrompt, Schema, UserContent, 8000);
    end;

    procedure Ping()
    var
        Pong: JsonObject;
        UserContent: JsonArray;
    begin
        UserContent.Add(TextPart('ping'));
        Pong := Ask('Responde {"ok": true}.', '{"type":"object","additionalProperties":false,"required":["ok"],"properties":{"ok":{"type":"boolean"}}}', UserContent, 50);
    end;

    local procedure TextPart(Value: Text): JsonObject
    var
        Part: JsonObject;
    begin
        Part.Add('type', 'text');
        Part.Add('text', Value);
        exit(Part);
    end;

    [NonDebuggable]
    local procedure Ask(SystemPrompt: Text; Schema: Text; UserContent: JsonArray; MaxTokens: Integer): JsonObject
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
        Messages: JsonArray;
        SystemMessage: JsonObject;
        UserMessage: JsonObject;
        ResponseFormat: JsonObject;
        JsonSchema: JsonObject;
        SchemaObject: JsonObject;
        Result: JsonObject;
        Answer: JsonObject;
        Choices: JsonArray;
        ChoiceToken: JsonToken;
        AnswerMessage: JsonObject;
        ApiKey: Text;
        BodyText: Text;
        ResponseText: Text;
        StrictSchema: Boolean;
    begin
        Setup.GetRecordOnce();
        if (Setup."Compatible Endpoint" = '') or (Setup."Compatible Model" = '') then
            Error(NoConfigErr);
        if (Setup."AI Provider" = Setup."AI Provider"::DeepSeek) and not Setup."Data Outside MX Consent" then
            Error(NoConsentErr);
        if not Setup.IsLocalProvider() and not Setup.HasCompatibleKey() then
            Error(NoKeyErr);
        // DeepSeek y algunos modelos locales sólo garantizan JSON, no el esquema: se lo damos en el prompt y lo
        // validamos al recibirlo.
        StrictSchema := not (Setup."AI Provider" in [Setup."AI Provider"::DeepSeek, Setup."AI Provider"::"Local Model"]);

        SystemMessage.Add('role', 'system');
        if StrictSchema then
            SystemMessage.Add('content', SystemPrompt)
        else
            SystemMessage.Add('content', StrSubstNo(SchemaInPromptTok, SystemPrompt, Schema));
        Messages.Add(SystemMessage);
        UserMessage.Add('role', 'user');
        UserMessage.Add('content', UserContent);
        Messages.Add(UserMessage);
        Body.Add('model', Setup."Compatible Model");
        Body.Add('messages', Messages);
        Body.Add('max_tokens', MaxTokens);
        if StrictSchema then begin
            SchemaObject.ReadFrom(Schema);
            JsonSchema.Add('name', 'kosmos');
            JsonSchema.Add('strict', true);
            JsonSchema.Add('schema', SchemaObject);
            ResponseFormat.Add('type', 'json_schema');
            ResponseFormat.Add('json_schema', JsonSchema);
        end else
            ResponseFormat.Add('type', 'json_object');
        Body.Add('response_format', ResponseFormat);
        Body.WriteTo(BodyText);

        Request.Method := 'POST';
        Request.SetRequestUri(Setup."Compatible Endpoint");
        Request.GetHeaders(RequestHeaders);
        if Setup.HasCompatibleKey() then begin
            ApiKey := Setup.GetCompatibleKey();
            RequestHeaders.Add('Authorization', StrSubstNo(BearerTok, ApiKey));
        end;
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
        if not Result.ReadFrom(ResponseText) then
            Error(BadJsonErr);
        if not Json.GetArray(Result, 'choices', Choices) then
            Error(BadJsonErr);
        if not Choices.Get(0, ChoiceToken) then
            Error(BadJsonErr);
        if Json.GetText(ChoiceToken.AsObject(), 'finish_reason') = 'length' then
            Error(TruncatedErr);
        if not Json.GetObject(ChoiceToken.AsObject(), 'message', AnswerMessage) then
            Error(BadJsonErr);
        if Json.GetText(AnswerMessage, 'refusal') <> '' then
            Error(RefusalErr);
        if not Answer.ReadFrom(StripFences(Json.GetText(AnswerMessage, 'content'))) then
            Error(BadJsonErr);
        exit(Answer);
    end;

    /// <summary>Algunos modelos envuelven el JSON en ```json … ```.</summary>
    local procedure StripFences(Value: Text): Text
    var
        StartPos: Integer;
        EndPos: Integer;
    begin
        StartPos := StrPos(Value, '{');
        EndPos := Value.LastIndexOf('}');
        if (StartPos = 0) or (EndPos < StartPos) then
            exit(Value);
        exit(CopyStr(Value, StartPos, EndPos - StartPos + 1));
    end;
}
#endif

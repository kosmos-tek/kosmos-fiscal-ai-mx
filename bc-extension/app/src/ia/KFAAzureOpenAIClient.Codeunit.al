#if KOSMOS_COMPLETA
/// <summary>
/// Edición Completa: sugerencias de conciliación con el Azure OpenAI del cliente. La lectura de PDF siempre usa Claude
/// (directo o en Microsoft Foundry), porque lee el PDF completo con tablas y texto en una sola llamada.
/// </summary>
codeunit 50508 "KFA Azure OpenAI Client"
{
    Access = Internal;

    var
        UrlTok: Label '%1/openai/deployments/%2/chat/completions?api-version=%3', Locked = true;
        NoConfigErr: Label 'Faltan datos de Azure OpenAI (dirección, despliegue o llave) en Configuración de KOSMOS Fiscal AI.';
        CallFailedErr: Label 'No se pudo conectar con Azure OpenAI (%1). Revisa tu conexión e intenta de nuevo.', Comment = '%1 = detalle técnico';
        ApiErr: Label 'Azure OpenAI respondió %1: %2', Comment = '%1 = código HTTP, %2 = mensaje';
        BadJsonErr: Label 'Azure OpenAI devolvió una respuesta que no se entiende. Concilia este renglón a mano.';
        RefusalErr: Label 'Azure OpenAI no quiso responder. Concilia este renglón a mano.';

    [NonDebuggable]
    procedure Suggest(SystemPrompt: Text; Schema: Text; UserText: Text; var Suggestion: JsonObject)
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
        Choices: JsonArray;
        ChoiceToken: JsonToken;
        AnswerMessage: JsonObject;
        ApiKey: SecretText;
        BodyText: Text;
        ResponseText: Text;
    begin
        Setup.GetRecordOnce();
        if (Setup."Azure OpenAI Endpoint" = '') or (Setup."Azure OpenAI Deployment" = '') or not Setup.HasAzureKey() then
            Error(NoConfigErr);
        ApiKey := Setup.GetAzureKey();

        SystemMessage.Add('role', 'system');
        SystemMessage.Add('content', SystemPrompt);
        Messages.Add(SystemMessage);
        UserMessage.Add('role', 'user');
        UserMessage.Add('content', UserText);
        Messages.Add(UserMessage);
        Body.Add('messages', Messages);
        SchemaObject.ReadFrom(Schema);
        JsonSchema.Add('name', 'sugerencia');
        JsonSchema.Add('strict', true);
        JsonSchema.Add('schema', SchemaObject);
        ResponseFormat.Add('type', 'json_schema');
        ResponseFormat.Add('json_schema', JsonSchema);
        Body.Add('response_format', ResponseFormat);
        Body.WriteTo(BodyText);

        Request.Method := 'POST';
        Request.SetRequestUri(StrSubstNo(UrlTok, Setup."Azure OpenAI Endpoint".TrimEnd('/'), Setup."Azure OpenAI Deployment", Setup."Azure OpenAI API Version"));
        Request.GetHeaders(RequestHeaders);
        RequestHeaders.Add('api-key', ApiKey);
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
        if not Json.GetObject(ChoiceToken.AsObject(), 'message', AnswerMessage) then
            Error(BadJsonErr);
        if Json.GetText(AnswerMessage, 'refusal') <> '' then
            Error(RefusalErr);
        if not Suggestion.ReadFrom(Json.GetText(AnswerMessage, 'content')) then
            Error(BadJsonErr);
    end;
}
#endif

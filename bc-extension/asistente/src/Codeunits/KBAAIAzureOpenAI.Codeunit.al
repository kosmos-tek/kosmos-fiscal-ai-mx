codeunit 95004 "KBA AI Azure OpenAI" implements "KBA IAI Provider"
{
    // v5.41: Azure OpenAI, the service behind Copilot. The customer creates (or reuses) HIS Azure OpenAI resource and a deployment (for
    // example gpt-4o-mini), and stores in AI Setup the endpoint (https://<resource>.openai.azure.com), the deployment and the key (in
    // the isolated storage). Microsoft bills the tokens to the customer's Azure subscription; KBA AI Usage Log keeps them.
    // REST: POST {endpoint}/openai/deployments/{deployment}/chat/completions?api-version={version}, header api-key.

    var
        AISecret: Codeunit "KBA AI Secret";
        NoSetupErr: Label 'Fill the endpoint and the deployment in AI Setup.';
        NoKeyErr: Label 'Store the key of the Azure OpenAI resource in AI Setup (Set Key).';
        HttpsErr: Label 'The endpoint must start with https://.';
        HttpErr: Label 'Azure OpenAI answered %1: %2', Comment = '%1 = status, %2 = body';

    [NonDebuggable]
    procedure Ask(SystemPrompt: Text; UserPrompt: Text; var Answer: Text; var PromptTokens: Integer; var CompletionTokens: Integer; var ErrorText: Text): Boolean
    var
        AISetup: Record "KBA AI Setup";
        Client: HttpClient;
        Content: HttpContent;
        Headers: HttpHeaders;
        Response: HttpResponseMessage;
        Body: JsonObject;
        Messages: JsonArray;
        Message: JsonObject;
        Result: JsonObject;
        Token: JsonToken;
        ResponseText: Text;
        ApiKey: Text;
        Url: Text;
    begin
        AISetup.Get();
        if (AISetup.Endpoint = '') or (AISetup."Deployment or Model" = '') then begin
            ErrorText := NoSetupErr;
            exit(false);
        end;
        if LowerCase(CopyStr(AISetup.Endpoint, 1, 8)) <> 'https://' then begin
            ErrorText := HttpsErr;
            exit(false);
        end;
        if not AISecret.GetKey(ApiKey) then begin
            ErrorText := NoKeyErr;
            exit(false);
        end;
        Url := DelChr(AISetup.Endpoint, '>', '/') + '/openai/deployments/' + AISetup."Deployment or Model" + '/chat/completions?api-version=' + AISetup."API Version";
        Message.Add('role', 'system');
        Message.Add('content', SystemPrompt);
        Messages.Add(Message);
        Clear(Message);
        Message.Add('role', 'user');
        Message.Add('content', UserPrompt);
        Messages.Add(Message);
        Body.Add('messages', Messages);
        Body.Add('max_tokens', AISetup."Max Answer Tokens");
        Body.Add('temperature', 0.2);
        Content.WriteFrom(Format(Body));
        Content.GetHeaders(Headers);
        if Headers.Contains('Content-Type') then
            Headers.Remove('Content-Type');
        Headers.Add('Content-Type', 'application/json');
        Client.DefaultRequestHeaders.Add('api-key', ApiKey);
        Client.Timeout(60000);
        if not Client.Post(Url, Content, Response) then begin
            ErrorText := GetLastErrorText();
            exit(false);
        end;
        Response.Content.ReadAs(ResponseText);
        if not Response.IsSuccessStatusCode() then begin
            ErrorText := CopyStr(StrSubstNo(HttpErr, Response.HttpStatusCode(), ResponseText), 1, 250);
            exit(false);
        end;
        Result.ReadFrom(ResponseText);
        if Result.SelectToken('choices[0].message.content', Token) then
            Answer := Token.AsValue().AsText();
        if Result.SelectToken('usage.prompt_tokens', Token) then
            PromptTokens := Token.AsValue().AsInteger();
        if Result.SelectToken('usage.completion_tokens', Token) then
            CompletionTokens := Token.AsValue().AsInteger();
        exit(true);
    end;
}

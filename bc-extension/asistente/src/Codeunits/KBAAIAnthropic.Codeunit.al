codeunit 95005 "KBA AI Anthropic" implements "KBA IAI Provider"
{
    // v5.41: Anthropic Claude. Endpoint empty = https://api.anthropic.com/v1/messages;
    // "Deployment or Model" = the model name; the key in the isolated storage (AI Setup, Set Key). Header x-api-key and
    // anthropic-version 2023-06-01. The tokens go to KBA AI Usage Log like Azure OpenAI.

    var
        AISecret: Codeunit "KBA AI Secret";
        NoModelErr: Label 'Fill the model in AI Setup (Deployment or Model).';
        NoKeyErr: Label 'Store the key of Anthropic in AI Setup (Set Key).';
        HttpErr: Label 'Anthropic answered %1: %2', Comment = '%1 = status, %2 = body';
        RefusalErr: Label 'The AI declined to answer this question. Rephrase it or open the topic that applies.';
        DefaultUrlTxt: Label 'https://api.anthropic.com/v1/messages', Locked = true;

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
        Block: JsonToken;
        Kind: JsonToken;
        Piece: JsonToken;
        ResponseText: Text;
        ApiKey: Text;
        Url: Text;
    begin
        AISetup.Get();
        if AISetup."Deployment or Model" = '' then begin
            ErrorText := NoModelErr;
            exit(false);
        end;
        if not AISecret.GetKey(ApiKey) then begin
            ErrorText := NoKeyErr;
            exit(false);
        end;
        Url := AISetup.Endpoint;
        if Url = '' then
            Url := DefaultUrlTxt;
        Message.Add('role', 'user');
        Message.Add('content', UserPrompt);
        Messages.Add(Message);
        Body.Add('model', AISetup."Deployment or Model");
        Body.Add('max_tokens', AISetup."Max Answer Tokens");
        Body.Add('system', SystemPrompt);
        Body.Add('messages', Messages);
        Content.WriteFrom(Format(Body));
        Content.GetHeaders(Headers);
        if Headers.Contains('Content-Type') then
            Headers.Remove('Content-Type');
        Headers.Add('Content-Type', 'application/json');
        Client.DefaultRequestHeaders.Add('x-api-key', ApiKey);
        Client.DefaultRequestHeaders.Add('anthropic-version', '2023-06-01');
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
        // Current models can return thinking blocks before the text: join only the blocks of type "text".
        if Result.Get('content', Token) then
            foreach Block in Token.AsArray() do
                if Block.AsObject().Get('type', Kind) then
                    if Kind.AsValue().AsText() = 'text' then
                        if Block.AsObject().Get('text', Piece) then
                            Answer += Piece.AsValue().AsText();
        if Result.Get('stop_reason', Token) then
            if Token.AsValue().AsText() = 'refusal' then begin
                ErrorText := RefusalErr;
                exit(false);
            end;
        if Result.SelectToken('usage.input_tokens', Token) then
            PromptTokens := Token.AsValue().AsInteger();
        if Result.SelectToken('usage.output_tokens', Token) then
            CompletionTokens := Token.AsValue().AsInteger();
        exit(true);
    end;
}

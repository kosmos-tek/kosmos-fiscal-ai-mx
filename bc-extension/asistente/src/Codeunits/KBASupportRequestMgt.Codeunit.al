codeunit 95008 "KBA Support Request Mgt"
{
    // v5.43: support requests from the Business Assistant (page and FactBox). Create saves the request with the screen, the record, the last
    // question and answer of the chat, the last error of the session and the version; when Assistant Setup has a "Support Service URL"
    // (https) it is sent as JSON to the support web service, otherwise it stays Pending in Support Requests. A TryFunction cannot
    // write to the database, so the HTTP call only returns the result and the status is written afterwards.
    Permissions = tabledata "KBA Support Request" = rim;

    var
        SavedTxt: Label 'Support request #%1 saved with the screen "%2". The support team will see exactly where you were.', Comment = '%1 = number, %2 = screen';
        SentTxt: Label 'Support request #%1 sent to the support team with the screen "%2".', Comment = '%1 = number, %2 = screen';
        FailedTxt: Label 'Support request #%1 saved; it could not be sent now (%2). It stays in Support Requests to send it later.', Comment = '%1 = number, %2 = reason';
        EmptyTxt: Label 'Describe what you were doing and what happened.';
        HttpsTxt: Label 'The support service URL must start with https://.';
        NoUrlTxt: Label 'There is no Support Service URL in Business Assistant Setup.';
        StatusTxt: Label 'HTTP %1', Comment = '%1 = status code', Locked = true;

    procedure CreateAndSend(PageCaption: Text; ContextText: Text; Description: Text; LastQuestion: Text; LastAnswer: Text; var ResultMessage: Text): Boolean
    var
        Request: Record "KBA Support Request";
        User: Record User;
        EnvironmentInfo: Codeunit "Environment Information";
        Info: ModuleInfo;
    begin
        if DelChr(Description, '<>', ' ') = '' then begin
            ResultMessage := EmptyTxt;
            exit(false);
        end;
        Request.Init();
        Request."Created At" := CurrentDateTime();
        Request."User ID" := CopyStr(UserId(), 1, MaxStrLen(Request."User ID"));
        User.SetRange("User Security ID", UserSecurityId());
        if User.FindFirst() then
            Request."Contact E-Mail" := CopyStr(User."Contact Email", 1, MaxStrLen(Request."Contact E-Mail"));
        Request.Company := CopyStr(CompanyName(), 1, MaxStrLen(Request.Company));
        Request."Page Caption" := CopyStr(PageCaption, 1, MaxStrLen(Request."Page Caption"));
        Request.Context := CopyStr(ContextText, 1, MaxStrLen(Request.Context));
        Request.Description := CopyStr(Description, 1, MaxStrLen(Request.Description));
        Request."Last Question" := CopyStr(LastQuestion, 1, MaxStrLen(Request."Last Question"));
        Request."Last Answer" := CopyStr(StripTags(LastAnswer), 1, MaxStrLen(Request."Last Answer"));
        Request."Last Error" := CopyStr(GetLastErrorText(), 1, MaxStrLen(Request."Last Error"));
        NavApp.GetCurrentModuleInfo(Info);
        Request."App Version" := CopyStr(Info.Name() + ' ' + Format(Info.AppVersion()), 1, MaxStrLen(Request."App Version"));
        if EnvironmentInfo.IsSandbox() then
            Request.Environment := 'Sandbox'
        else
            Request.Environment := 'Production';
        Request.Status := Request.Status::Pending;
        Request.Insert(true);
        Commit();
        exit(Send(Request, ResultMessage));
    end;

    procedure Send(var Request: Record "KBA Support Request"; var ResultMessage: Text): Boolean
    var
        Url: Text;
        Reason: Text;
    begin
        Url := ServiceUrl();
        if Url = '' then begin
            ResultMessage := StrSubstNo(SavedTxt, Request."Entry No.", Request."Page Caption");
            exit(true);
        end;
        if TryPost(Url, BuildJson(Request), Reason) then begin
            Request.Status := Request.Status::Sent;
            Request."Sent At" := CurrentDateTime();
            Request.Response := CopyStr(Reason, 1, MaxStrLen(Request.Response));
            Request.Modify();
            ResultMessage := StrSubstNo(SentTxt, Request."Entry No.", Request."Page Caption");
            exit(true);
        end;
        if Reason = '' then
            Reason := GetLastErrorText();
        Request.Status := Request.Status::Failed;
        Request.Response := CopyStr(Reason, 1, MaxStrLen(Request.Response));
        Request.Modify();
        ResultMessage := StrSubstNo(FailedTxt, Request."Entry No.", Reason);
        exit(false);
    end;

    // Support Requests > Send Pending.
    procedure SendPending()
    var
        Request: Record "KBA Support Request";
        ResultMessage: Text;
    begin
        if ServiceUrl() = '' then
            Error(NoUrlTxt);
        Request.SetFilter(Status, '%1|%2', Request.Status::Pending, Request.Status::Failed);
        if Request.FindSet(true) then
            repeat
                Send(Request, ResultMessage);
                Commit();
            until Request.Next() = 0;
    end;

    procedure CheckServiceUrl(Url: Text)
    begin
        if Url = '' then
            exit;
        if not Url.ToLower().StartsWith('https://') then
            Error(HttpsTxt);
    end;

    procedure ServiceUrl(): Text
    var
        AssistantSetup: Record "KBA Assistant Setup";
    begin
        if not AssistantSetup.Get() then
            exit('');
        exit(AssistantSetup."Support Service URL");
    end;

    local procedure BuildJson(Request: Record "KBA Support Request"): Text
    var
        Json: JsonObject;
        Body: Text;
    begin
        Json.Add('requestNo', Request."Entry No.");
        Json.Add('createdAt', Format(Request."Created At", 0, 9));
        Json.Add('userId', Request."User ID");
        Json.Add('contactEmail', Request."Contact E-Mail");
        Json.Add('company', Request.Company);
        Json.Add('tenantId', TenantId());
        Json.Add('environment', Request.Environment);
        Json.Add('appVersion', Request."App Version");
        Json.Add('screen', Request."Page Caption");
        Json.Add('context', Request.Context);
        Json.Add('description', Request.Description);
        Json.Add('lastQuestion', Request."Last Question");
        Json.Add('lastAnswer', Request."Last Answer");
        Json.Add('lastError', Request."Last Error");
        Json.WriteTo(Body);
        exit(Body);
    end;

    [TryFunction]
    local procedure TryPost(Url: Text; Body: Text; var Reason: Text)
    var
        Client: HttpClient;
        Content: HttpContent;
        Headers: HttpHeaders;
        Response: HttpResponseMessage;
    begin
        Reason := '';
        Content.WriteFrom(Body);
        Content.GetHeaders(Headers);
        Headers.Remove('Content-Type');
        Headers.Add('Content-Type', 'application/json');
        Client.Timeout := 15000;
        Client.Post(Url, Content, Response);
        Reason := StrSubstNo(StatusTxt, Response.HttpStatusCode());
        if not Response.IsSuccessStatusCode() then
            Error(Reason);
    end;

    local procedure StripTags(Html: Text): Text
    var
        Result: Text;
        i: Integer;
        InTag: Boolean;
        C: Text[1];
    begin
        for i := 1 to StrLen(Html) do begin
            C := CopyStr(Html, i, 1);
            case C of
                '<':
                    InTag := true;
                '>':
                    begin
                        InTag := false;
                        Result += ' ';
                    end;
                else
                    if not InTag then
                        Result += C;
            end;
        end;
        exit(DelChr(Result, '<>', ' '));
    end;
}

codeunit 95003 "KBA AI Mgt"
{
    // OPTIONAL AI of the Business Assistant. Only when no topic and no data function answers, and the company linked an AI in KBA AI
    // Setup (Azure OpenAI, Anthropic Claude, or a new provider: add a value to enum "KBA AI Provider" with a codeunit that implements
    // "KBA IAI Provider"). The AI receives the question, the closest topics and the context that the host app gives in OnBuildAiContext
    // (AGGREGATED numbers only: never names, RFC, accounts or personal data). Tokens and estimated cost go to KBA AI Usage Log and a
    // monthly limit stops the calls.
    Permissions = tabledata "KBA AI Usage Log" = ri;

    var
        AiOffTxt: Label 'Link an AI in AI Setup to answer free questions.';
        LimitTxt: Label 'The monthly token limit of the AI (%1) was reached; ask the administrator.', Comment = '%1 = limit';
        AiErrorTxt: Label 'The AI did not answer: %1', Comment = '%1 = error';
        AssistantTxt: Label 'Business Assistant (topics)', Locked = true;
        SystemPromptTxt: Label 'You are the finance and accounting assistant of KOSMOS TEK inside Microsoft Dynamics 365 Business Central. Answer in the language of the question, briefly, using ONLY the data and topics given. If they are not enough, say which page or report of Business Central to use. Never invent figures. Data: %1', Comment = '%1 = data', Locked = true;

    procedure AiEnabled(): Boolean
    var
        AISetup: Record "KBA AI Setup";
    begin
        if not AISetup.Get() then
            exit(false);
        exit(AISetup.Enabled and (AISetup.Provider <> AISetup.Provider::"None"));
    end;

    procedure AskAi(Question: Text; ExtraContext: Text): Text
    var
        AISetup: Record "KBA AI Setup";
        Provider: Interface "KBA IAI Provider";
        Answer: Text;
        ErrorText: Text;
        HostContext: Text;
        PromptTokens: Integer;
        CompletionTokens: Integer;
        Cost: Decimal;
    begin
        if not AISetup.Get() then
            AISetup.Init();
        if (not AISetup.Enabled) or (AISetup.Provider = AISetup.Provider::"None") then begin
            LogUsage(Question, AssistantTxt, 0, 0, 0, false, AiOffTxt);
            exit(AiOffTxt);
        end;
        if (AISetup."Monthly Token Limit" > 0) and (TokensThisMonth() >= AISetup."Monthly Token Limit") then
            exit(StrSubstNo(LimitTxt, AISetup."Monthly Token Limit"));
        OnBuildAiContext(Question, HostContext);
        Provider := AISetup.Provider;
        if not Provider.Ask(StrSubstNo(SystemPromptTxt, HostContext + ' ' + ExtraContext), Question, Answer, PromptTokens, CompletionTokens, ErrorText) then begin
            LogUsage(Question, Format(AISetup.Provider), PromptTokens, CompletionTokens, 0, false, ErrorText);
            exit(StrSubstNo(AiErrorTxt, ErrorText));
        end;
        Cost := PromptTokens / 1000 * AISetup."Cost per 1K Prompt Tokens" + CompletionTokens / 1000 * AISetup."Cost per 1K Completion Tokens";
        LogUsage(Question, Format(AISetup.Provider), PromptTokens, CompletionTokens, Cost, true, '');
        exit(Answer);
    end;

    local procedure TokensThisMonth(): Integer
    var
        UsageLog: Record "KBA AI Usage Log";
    begin
        UsageLog.SetCurrentKey("Date-Time");
        UsageLog.SetFilter("Date-Time", '>=%1', CreateDateTime(CalcDate('<-CM>', Today()), 0T));
        UsageLog.CalcSums("Prompt Tokens", "Completion Tokens");
        exit(UsageLog."Prompt Tokens" + UsageLog."Completion Tokens");
    end;

    procedure LogUsage(Question: Text; AnsweredBy: Text; PromptTokens: Integer; CompletionTokens: Integer; Cost: Decimal; Success: Boolean; ErrorText: Text)
    var
        UsageLog: Record "KBA AI Usage Log";
    begin
        UsageLog.Init();
        UsageLog."Entry No." := 0;
        UsageLog."User ID" := CopyStr(UserId(), 1, MaxStrLen(UsageLog."User ID"));
        UsageLog."Date-Time" := CurrentDateTime();
        UsageLog.Question := CopyStr(Question, 1, MaxStrLen(UsageLog.Question));
        UsageLog."Answered By" := CopyStr(AnsweredBy, 1, MaxStrLen(UsageLog."Answered By"));
        UsageLog."Prompt Tokens" := PromptTokens;
        UsageLog."Completion Tokens" := CompletionTokens;
        UsageLog."Estimated Cost" := Cost;
        UsageLog.Success := Success;
        UsageLog."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(UsageLog."Error Text"));
        UsageLog.Insert();
    end;

    // The host app adds AGGREGATED figures for the AI (for example: «Sales this month 1,250,000 MXN; open payables 340,000 MXN»).
    [IntegrationEvent(false, false)]
    local procedure OnBuildAiContext(Question: Text; var Context: Text)
    begin
    end;
}

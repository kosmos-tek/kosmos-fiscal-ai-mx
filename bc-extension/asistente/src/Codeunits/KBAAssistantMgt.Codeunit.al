codeunit 95000 "KBA Assistant Mgt"
{
    // THE BRAIN OF THE BUSINESS ASSISTANT (taken from Kosmos Nomina Assistant v5.52), all inside Business Central:
    //   1. a question about DATA ("how much", "who", "this month") goes to OnTryDataAnswer: the host app answers with its own fixed
    //      functions over real data (no AI, no cost). Nothing subscribed = skipped;
    //   2. a question about HOW TO (how to, where is, what is, which report, which process) finds the best topic of the knowledge
    //      (KBA Assistant Topic) by its keywords and answers with the steps and links that open the page, the report or the process;
    //   3. only when nothing matches and the company linked an AI (KBA AI Setup), the question goes to the AI with the closest topics
    //      as context (KBA AI Mgt).
    // A topic is offered only if its page exists and OnIsTopicAvailable does not reject it (licenses or editions of the host app).
    Permissions = tabledata "KBA Assistant Topic" = rm;

    var
        WelcomeTxt: Label 'Hello, I am <b>Business Assistant</b>, the finance and accounting assistant of <b>KOSMOS TEK</b>. Ask me how to do something, where a screen is, what a figure means or which report to use. Write <b>topics</b> to see everything I know, or choose a suggestion.';
        SubtitleTxt: Label 'by KOSMOS TEK - %1', Comment = '%1 = company';
        AllTopicsTxt: Label 'This is everything I know in this company (%1 topics). Choose one:', Comment = '%1 = count';
        NearTxt: Label 'Maybe you mean:';
        HelpWordsTxt: Label 'temas,tema,ayuda,menu,todo,que sabes,que puedes hacer,topics,help,what can you do', Locked = true;
        OpenTxt: Label 'Open %1', Comment = '%1 = what';
        RunTxt: Label 'Run it now';
        ReportTxt: Label 'Open the report';
        RelatedTxt: Label 'Related:';
        NotFoundTxt: Label 'I did not find that in what I know yet. Try with other words, or choose one of these topics:';
        NotLicensedTxt: Label '%1 is part of %2, which is not active in this company.', Comment = '%1 = topic, %2 = edition';
        DataTagTxt: Label 'real data of your company';
        AiTagTxt: Label 'answered by the AI of the company';
        ModuleTagTxt: Label 'Business Assistant';
        ThePageTxt: Label 'the page';
        AiPromptTxt: Label 'Topics that may help (title: steps): %1', Comment = '%1 = topics', Locked = true;

    // Opening the chat brings the topics up to date (new version, or topics of an app installed later through OnRegisterTopics).
    procedure Welcome(): Text
    var
        Knowledge: Codeunit "KBA Assistant Knowledge";
    begin
        Knowledge.EnsureTopics();
        exit(WelcomeTxt);
    end;

    procedure Subtitle(): Text
    begin
        exit(StrSubstNo(SubtitleTxt, CompanyName()));
    end;

    // Suggestion chips by group. The host app can replace them with OnBeforeSuggestions (same JSON: [{"g":"Group","q":["..."]}]).
    procedure Suggestions(): Text
    var
        Json: Text;
        Handled: Boolean;
    begin
        OnBeforeSuggestions(GlobalLanguage() in [2058, 1034], Json, Handled);
        if Handled then
            exit(Json);
        exit(SuggestionsFor(GlobalLanguage() in [2058, 1034]));
    end;

    procedure SuggestionsFor(Spanish: Boolean): Text
    var
        Json: Text;
    begin
        if Spanish then begin
            Json := '[' + Group('Lo más usado', '"¿Cómo registro un diario general?","Conciliación bancaria","Tipos de cambio","Cerrar un periodo contable","Balanza de comprobación"');
            Json += ',' + Group('Configuración', '"Catálogo de cuentas","Conectar la IA"');
            exit(Json + ',' + Group('Más', '"temas"') + ']');
        end;
        Json := '[' + Group('Most used', '"How do I post a general journal?","Bank reconciliation","Exchange rates","Close an accounting period","Trial balance"');
        Json += ',' + Group('Setup', '"Chart of accounts","Connect the AI"');
        exit(Json + ',' + Group('More', '"topics"') + ']');
    end;

    local procedure Group(Title: Text; Questions: Text): Text
    begin
        exit('{"g":"' + Title + '","q":[' + Questions + ']}');
    end;

    // Answers with HTML; Links receives the targets of the links (PAGE:id, REPORT:id, ACTION:code, TOPIC:code) numbered from 1.
    procedure Answer(Question: Text; var Links: List of [Text]): Text
    var
        Topic: Record "KBA Assistant Topic";
        AIMgt: Codeunit "KBA AI Mgt";
        Q: Text;
        DataAnswer: Text;
        Score: Integer;
    begin
        EnsureKnowledge();
        Q := Normalize(Question);
        if IsHelpQuestion(Q) then
            exit(AllTopicsHtml(Links));
        if IsDataQuestion(Q) then begin
            DataAnswer := TryData(Question);
            if DataAnswer <> '' then
                exit(DataAnswer + Tag(DataTagTxt));
        end;
        Score := BestTopic(Q, Topic);
        if Score >= 2 then
            exit(TopicHtml(Topic, Links));
        DataAnswer := TryData(Question);
        if DataAnswer <> '' then
            exit(DataAnswer + Tag(DataTagTxt));
        if AIMgt.AiEnabled() then
            exit(Html(AIMgt.AskAi(Question, StrSubstNo(AiPromptTxt, NearTopics(Q)))) + Tag(AiTagTxt));
        exit(NotFoundHtml(Q, Links));
    end;

    local procedure TryData(Question: Text): Text
    var
        AnswerHtml: Text;
        Handled: Boolean;
    begin
        OnTryDataAnswer(Question, AnswerHtml, Handled);
        if Handled then
            exit(AnswerHtml);
        exit('');
    end;

    // ---------------- Topics ----------------
    procedure BestTopic(Q: Text; var BestRec: Record "KBA Assistant Topic"): Integer
    var
        Topic: Record "KBA Assistant Topic";
        Score: Integer;
        BestScore: Integer;
    begin
        BestScore := 0;
        Topic.SetRange(Active, true);
        if Topic.FindSet() then
            repeat
                Score := TopicScore(Q, Topic);
                if Score > BestScore then begin
                    BestScore := Score;
                    BestRec := Topic;
                end;
            until Topic.Next() = 0;
        exit(BestScore);
    end;

    // The keywords are split BEFORE normalizing (Normalize removes the commas); a short keyword (3 letters or less, like "ia" or "iva")
    // must be a whole word; a plural keyword also matches the singular.
    local procedure TopicScore(Q: Text; Topic: Record "KBA Assistant Topic"): Integer
    var
        Words: List of [Text];
        Word: Text;
        WordText: Text;
        Score: Integer;
    begin
        WordText := Topic.Keywords;
        Words := WordText.Split(',');
        foreach Word in Words do begin
            Word := DelChr(Normalize(Word), '<>', ' ');
            if KeywordMatches(Q, Word) then
                Score += 2 + StrLen(DelChr(Word, '=', DelChr(Word, '=', ' ')));
        end;
        WordText := Normalize(Topic.Title);
        Words := WordText.Split(' ');
        foreach Word in Words do
            if (StrLen(Word) > 4) and (StrPos(Q, Word) > 0) then
                Score += 1;
        exit(Score);
    end;

    local procedure KeywordMatches(Q: Text; Word: Text): Boolean
    begin
        if Word = '' then
            exit(false);
        if StrLen(Word) <= 3 then
            exit(StrPos(' ' + Q + ' ', ' ' + Word + ' ') > 0);
        if StrPos(Q, Word) > 0 then
            exit(true);
        if (StrLen(Word) > 5) and (CopyStr(Word, StrLen(Word), 1) = 's') then
            exit(StrPos(Q, CopyStr(Word, 1, StrLen(Word) - 1)) > 0);
        exit(false);
    end;

    local procedure IsHelpQuestion(Q: Text): Boolean
    var
        Words: List of [Text];
        Word: Text;
        WordText: Text;
    begin
        WordText := HelpWordsTxt;
        Words := WordText.Split(',');
        foreach Word in Words do
            if DelChr(Q, '<>', ' ') = Word then
                exit(true);
        exit(false);
    end;

    // Every topic available in the company, by category, with a link each.
    procedure AllTopicsHtml(var Links: List of [Text]): Text
    var
        Topic: Record "KBA Assistant Topic";
        Category: Enum "KBA Assistant Category";
        Ordinal: Integer;
        Result: Text;
        Section: Text;
        Edition: Text;
        Shown: Integer;
    begin
        foreach Ordinal in Enum::"KBA Assistant Category".Ordinals() do begin
            Category := Enum::"KBA Assistant Category".FromInteger(Ordinal);
            Section := '';
            Topic.Reset();
            Topic.SetRange(Active, true);
            Topic.SetRange(Category, Category);
            if Topic.FindSet() then
                repeat
                    if IsAvailable(Topic, Edition) then begin
                        Section += LinkHtml(Links, 'TOPIC:' + Topic."Code", Topic.Title) + ' · ';
                        Shown += 1;
                    end;
                until Topic.Next() = 0;
            if Section <> '' then
                Result += '<span class="kc-cat">' + Html(Format(Category)) + '</span>' + DelChr(Section, '>', ' · ');
        end;
        exit(Html(StrSubstNo(AllTopicsTxt, Shown)) + Result + Tag(ModuleTagTxt));
    end;

    local procedure TopicHtml(var Topic: Record "KBA Assistant Topic"; var Links: List of [Text]): Text
    var
        Related: Record "KBA Assistant Topic";
        Steps: List of [Text];
        Codes: List of [Text];
        Step: Text;
        RelatedCode: Text;
        Result: Text;
        Edition: Text;
        StepsText: Text;
    begin
        Topic."Times Asked" += 1;
        Topic."Last Asked" := CurrentDateTime();
        Topic.Modify();
        if not IsAvailable(Topic, Edition) then
            exit(Html(StrSubstNo(NotLicensedTxt, Topic.Title, Edition)) + Tag(ModuleTagTxt));
        Result := '<b>' + Html(Topic.Title) + '</b><br>' + Html(Topic.Answer);
        if Topic.Steps <> '' then begin
            Result += '<ol>';
            StepsText := Topic.Steps;
            Steps := StepsText.Split('|');
            foreach Step in Steps do
                if DelChr(Step, '<>', ' ') <> '' then
                    Result += '<li>' + Html(Step) + '</li>';
            Result += '</ol>';
        end;
        if Topic."Page ID" <> 0 then
            Result += LinkHtml(Links, 'PAGE:' + Format(Topic."Page ID"), StrSubstNo(OpenTxt, PageName(Topic."Page ID"))) + ' ';
        if Topic."Report ID" <> 0 then
            Result += LinkHtml(Links, 'REPORT:' + Format(Topic."Report ID"), ReportTxt) + ' ';
        if Topic."Action Code" <> '' then
            Result += LinkHtml(Links, 'ACTION:' + Topic."Action Code", RunTxt);
        if Topic."Related Topics" <> '' then begin
            Result += '<br>' + Html(RelatedTxt) + ' ';
            StepsText := Topic."Related Topics";
            Codes := StepsText.Split(',');
            foreach RelatedCode in Codes do
                if Related.Get(CopyStr(DelChr(RelatedCode, '<>', ' '), 1, MaxStrLen(Related."Code"))) then
                    if IsAvailable(Related, Edition) then
                        Result += LinkHtml(Links, 'TOPIC:' + Related."Code", Related.Title) + ' · ';
            Result := DelChr(Result, '>', ' · ');
        end;
        exit(Result + Tag(ModuleTagTxt));
    end;

    procedure TopicAnswerByCode(TopicCode: Code[30]; var Links: List of [Text]): Text
    var
        Topic: Record "KBA Assistant Topic";
    begin
        if not Topic.Get(TopicCode) then
            exit('');
        exit(TopicHtml(Topic, Links));
    end;

    // The page of the topic exists (its app is installed) and the host app does not reject it (license, edition, permissions).
    procedure IsAvailable(Topic: Record "KBA Assistant Topic"; var Edition: Text): Boolean
    var
        AllObj: Record AllObj;
        Available: Boolean;
    begin
        Edition := Topic."Required Edition";
        if Topic."Page ID" <> 0 then
            if not AllObj.Get(AllObj."Object Type"::Page, Topic."Page ID") then
                exit(false);
        Available := true;
        OnIsTopicAvailable(Topic, Available);
        exit(Available);
    end;

    local procedure NotFoundHtml(Q: Text; var Links: List of [Text]): Text
    var
        Topic: Record "KBA Assistant Topic";
        Result: Text;
        Shown: Integer;
        Edition: Text;
    begin
        // first the topics that share some word with the question, then the most asked how-to topics
        Shown := 0;
        Topic.SetRange(Active, true);
        if Topic.FindSet() then
            repeat
                if TopicScore(Q, Topic) > 0 then
                    if IsAvailable(Topic, Edition) then begin
                        if Shown = 0 then
                            Result := Html(NearTxt) + '<br>';
                        Result += LinkHtml(Links, 'TOPIC:' + Topic."Code", Topic.Title) + '<br>';
                        Shown += 1;
                    end;
            until (Topic.Next() = 0) or (Shown >= 5);
        if Shown > 0 then
            exit(Result + Tag(ModuleTagTxt));
        // data-mood="weak" gives Kosmo the "lost signal" face and points to the support box
        Result := '<span data-mood="weak"></span>' + Html(NotFoundTxt) + '<br>';
        Topic.Reset();
        Topic.SetCurrentKey("Times Asked");
        Topic.Ascending(false);
        Topic.SetRange(Active, true);
        Topic.SetRange(Category, Topic.Category::"How To");
        if Topic.FindSet() then
            repeat
                if IsAvailable(Topic, Edition) then begin
                    Result += LinkHtml(Links, 'TOPIC:' + Topic."Code", Topic.Title) + '<br>';
                    Shown += 1;
                end;
            until (Topic.Next() = 0) or (Shown >= 6);
        exit(Result);
    end;

    local procedure NearTopics(Q: Text): Text
    var
        Topic: Record "KBA Assistant Topic";
        Result: Text;
    begin
        Topic.SetRange(Active, true);
        if Topic.FindSet() then
            repeat
                if TopicScore(Q, Topic) > 0 then
                    Result += Topic.Title + ': ' + ConvertStr(Topic.Steps, '|', ';') + ' || ';
            until (Topic.Next() = 0) or (StrLen(Result) > 3000);
        exit(Result);
    end;

    local procedure IsDataQuestion(Q: Text): Boolean
    var
        Words: List of [Text];
        Word: Text;
        WordText: Text;
    begin
        WordText := 'cuanto,cuantos,cuanta,quien,quienes,total,saldo,este mes,how much,how many,who ,balance';
        Words := WordText.Split(',');
        foreach Word in Words do
            if StrPos(Q, Word) > 0 then
                exit(true);
        exit(false);
    end;

    // ---------------- Links ----------------
    procedure LinkHtml(var Links: List of [Text]; Target: Text; Caption: Text): Text
    begin
        Links.Add(Target);
        exit('<a data-link="' + Format(Links.Count()) + '">' + Html(Caption) + '</a>');
    end;

    // Opens what a link points to. Returns the HTML to show when the link is a topic ('' otherwise).
    procedure RunLink(Target: Text; var Links: List of [Text]): Text
    var
        Kind: Text;
        Value: Text;
        Id: Integer;
        Handled: Boolean;
    begin
        Kind := CopyStr(Target, 1, StrPos(Target, ':') - 1);
        Value := CopyStr(Target, StrPos(Target, ':') + 1);
        case Kind of
            'PAGE':
                begin
                    Evaluate(Id, Value);
                    Page.Run(Id);
                end;
            'REPORT':
                begin
                    Evaluate(Id, Value);
                    Report.Run(Id);
                end;
            'ACTION':
                OnRunAction(CopyStr(Value, 1, 30), Handled);
            'TOPIC':
                exit(TopicAnswerByCode(CopyStr(Value, 1, 30), Links));
        end;
        exit('');
    end;

    // ---------------- Helpers ----------------
    local procedure EnsureKnowledge()
    var
        Topic: Record "KBA Assistant Topic";
        Knowledge: Codeunit "KBA Assistant Knowledge";
    begin
        Topic.SetRange(Custom, false);
        Topic.SetRange(Version, Knowledge.KnowledgeVersion());
        if Topic.IsEmpty() then
            Knowledge.EnsureTopics();
    end;

    local procedure PageName(PageId: Integer): Text
    var
        AllObjWithCaption: Record AllObjWithCaption;
    begin
        if AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Page, PageId) then
            exit(AllObjWithCaption."Object Caption");
        exit(ThePageTxt);
    end;

    procedure Normalize(Value: Text): Text
    begin
        Value := LowerCase(ConvertStr(Value, 'áéíóúÁÉÍÓÚüÜñÑ', 'aeiouAEIOUuUnN'));
        exit(DelChr(Value, '=', '¿?¡!.,;:()"'));
    end;

    procedure Html(Value: Text): Text
    begin
        exit(Value.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;'));
    end;

    local procedure Tag(Value: Text): Text
    begin
        exit('<br><span class="kc-tag">' + Html(Value) + '</span>');
    end;

    // ---------------- Extension points for the host app ----------------
    // A question about data: answer with HTML built from real data (use Html() for every value) and set Handled.
    [IntegrationEvent(false, false)]
    local procedure OnTryDataAnswer(Question: Text; var AnswerHtml: Text; var Handled: Boolean)
    begin
    end;

    // A topic with "Required Edition": set Available := false when the company did not buy that edition or module.
    [IntegrationEvent(false, false)]
    local procedure OnIsTopicAvailable(Topic: Record "KBA Assistant Topic"; var Available: Boolean)
    begin
    end;

    // A topic with "Action Code": run the process of the host app (for example a closing checklist) and set Handled.
    [IntegrationEvent(false, false)]
    local procedure OnRunAction(ActionCode: Code[30]; var Handled: Boolean)
    begin
    end;

    // Replace the suggestion chips of the welcome message.
    [IntegrationEvent(false, false)]
    local procedure OnBeforeSuggestions(Spanish: Boolean; var Json: Text; var Handled: Boolean)
    begin
    end;
}

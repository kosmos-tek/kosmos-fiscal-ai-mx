page 95001 "KBA Assistant FactBox"
{
    // The Business Assistant (Kosmo) as a FactBox: add it to any page of the host app (General Journal, Customer Card...); it
    // answers there and, below the chat, takes a support request with the exact screen and record (the host page calls SetContext).
    // The user hides it like any FactBox. Same brain as the full page (KBA Assistant Mgt) and same control add-in, compact.
    Caption = 'Kosmo · Business Assistant';
    PageType = CardPart;
    ApplicationArea = All;
    Editable = false;

    layout
    {
        area(Content)
        {
            usercontrol(Chat; "KBA Chat")
            {
                ApplicationArea = All;

                trigger ControlReady()
                var
                    AssistantSetup: Record "KBA Assistant Setup";
                begin
                    Ready := true;
                    CurrPage.Chat.SetCompact(true);
                    CurrPage.Chat.SetVoice(AssistantSetup.VoiceEnabled());
                    CurrPage.Chat.SetTitle(AssistantTitleTxt, AssistantMgt.Subtitle());
                    AssistantMgt.Welcome();
                    CurrPage.Chat.AddMessage('bot', StrSubstNo(HereTxt, ScreenName()));
                    CurrPage.Chat.SetSuggestions(AssistantMgt.Suggestions());
                    CurrPage.Chat.SetContext(ScreenName(), ContextText);
                end;

                trigger Ask(Question: Text)
                begin
                    CurrPage.Chat.AddMessage('user', Question);
                    CurrPage.Chat.SetBusy(true);
                    LastQuestion := Question;
                    LastAnswer := AssistantMgt.Answer(Question, Links);
                    CurrPage.Chat.AddMessage('bot', LastAnswer);
                    CurrPage.Chat.SetBusy(false);
                end;

                trigger LinkClicked(LinkId: Integer)
                var
                    Answer: Text;
                begin
                    if (LinkId < 1) or (LinkId > Links.Count()) then
                        exit;
                    Answer := AssistantMgt.RunLink(Links.Get(LinkId), Links);
                    if Answer <> '' then
                        CurrPage.Chat.AddMessage('bot', Answer);
                end;

                trigger SupportRequested(Description: Text)
                var
                    SupportMgt: Codeunit "KBA Support Request Mgt";
                    ResultMessage: Text;
                    Ok: Boolean;
                begin
                    Ok := SupportMgt.CreateAndSend(ScreenName(), ContextText, Description, LastQuestion, LastAnswer, ResultMessage);
                    CurrPage.Chat.SupportResult(Ok, ResultMessage);
                end;
            }
        }
    }

    var
        AssistantMgt: Codeunit "KBA Assistant Mgt";
        Links: List of [Text];
        Screen: Text;
        ContextText: Text;
        LastQuestion: Text;
        LastAnswer: Text;
        Ready: Boolean;
        AssistantTitleTxt: Label 'Kosmo · Business Assistant';
        HereTxt: Label 'I am here with you in <b>%1</b>. Ask me about this screen; if something fails, ask for support below and I send it with this screen.', Comment = '%1 = screen';
        DefaultScreenTxt: Label 'Business Central';

    // Called by the host page (OnOpenPage / OnAfterGetCurrRecord) with its caption and the record the user is on.
    procedure SetContext(NewScreen: Text; NewContext: Text)
    begin
        Screen := NewScreen;
        ContextText := NewContext;
        if Ready then
            CurrPage.Chat.SetContext(ScreenName(), ContextText);
    end;

    local procedure ScreenName(): Text
    begin
        if Screen = '' then
            exit(DefaultScreenTxt);
        exit(Screen);
    end;
}

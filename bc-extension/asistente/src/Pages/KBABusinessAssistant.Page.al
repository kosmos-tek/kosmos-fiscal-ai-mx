page 95000 "KBA Business Assistant"
{
    // BUSINESS ASSISTANT, a chat inside Business Central (control add-in KBA Chat, brain KBA Assistant Mgt). It answers how
    // to do things in the module, where each screen is, what a figure means, which report or process to use, and questions about the
    // data of the company (host app, OnTryDataAnswer); the links open the page, the report or the process. From Kosmos Nomina v5.52.
    Caption = 'Business Assistant';
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Tasks;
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
                    CurrPage.Chat.SetVoice(AssistantSetup.VoiceEnabled());
                    CurrPage.Chat.SetTitle(AssistantTitleTxt, AssistantMgt.Subtitle());
                    CurrPage.Chat.AddMessage('bot', AssistantMgt.Welcome());
                    CurrPage.Chat.SetSuggestions(AssistantMgt.Suggestions());
                    CurrPage.Chat.SetContext(AssistantTitleTxt, '');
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

                trigger SupportRequested(Description: Text)
                var
                    SupportMgt: Codeunit "KBA Support Request Mgt";
                    ResultMessage: Text;
                    Ok: Boolean;
                begin
                    Ok := SupportMgt.CreateAndSend(AssistantTitleTxt, '', Description, LastQuestion, LastAnswer, ResultMessage);
                    CurrPage.Chat.SupportResult(Ok, ResultMessage);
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
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Topics)
            {
                ApplicationArea = All;
                Caption = 'Assistant Topics';
                ToolTip = 'What the assistant knows: topics of the module and the ones of your company. You can add your own.';
                Image = List;
                RunObject = page "KBA Assistant Topics";
            }
            action(AssistantSetup)
            {
                ApplicationArea = All;
                Caption = 'Assistant Setup';
                ToolTip = 'Voice of Kosmo and the web address where support requests are sent.';
                Image = Setup;
                RunObject = page "KBA Assistant Setup";
            }
            action(AISetup)
            {
                ApplicationArea = All;
                Caption = 'AI Setup';
                ToolTip = 'Optional: link the AI of the company (Azure OpenAI, Anthropic Claude...) for free questions.';
                Image = Setup;
                RunObject = page "KBA AI Setup";
            }
            action(SupportRequests)
            {
                ApplicationArea = All;
                Caption = 'Support Requests';
                ToolTip = 'Support requests written from the assistant, with the screen and record where the user was.';
                Image = Help;
                RunObject = page "KBA Support Requests";
            }
        }
    }

    var
        AssistantMgt: Codeunit "KBA Assistant Mgt";
        Links: List of [Text];
        LastQuestion: Text;
        LastAnswer: Text;
        AssistantTitleTxt: Label 'Business Assistant';
}

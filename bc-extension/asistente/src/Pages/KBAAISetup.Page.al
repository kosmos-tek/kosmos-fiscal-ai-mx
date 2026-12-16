page 95003 "KBA AI Setup"
{
    // Link the AI of the company for the Business Assistant. Azure OpenAI = the service behind Copilot: the company uses HIS Azure
    // resource and Microsoft bills him the tokens; the monthly limit and the usage log keep the cost under control.
    Caption = 'AI Setup';
    PageType = Card;
    SourceTable = "KBA AI Setup";
    ApplicationArea = All;
    UsageCategory = Administration;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field(Provider; Rec.Provider)
                {
                    ApplicationArea = All;
                    ToolTip = 'Azure OpenAI or Anthropic Claude (or a provider added by an extension). None = only the topics and data functions.';
                }
                field(Enabled; Rec.Enabled)
                {
                    ApplicationArea = All;
                    ToolTip = 'Send to the AI the questions that the fixed functions do not understand.';
                }
                field(Endpoint; Rec.Endpoint)
                {
                    ApplicationArea = All;
                    ToolTip = 'Azure OpenAI: https://<your-resource>.openai.azure.com. Anthropic: empty.';
                }
                field("Deployment or Model"; Rec."Deployment or Model")
                {
                    ApplicationArea = All;
                    ToolTip = 'Azure OpenAI: name of the deployment (for example gpt-4o-mini). Anthropic: name of the model.';
                }
                field("API Version"; Rec."API Version")
                {
                    ApplicationArea = All;
                    ToolTip = 'API version of Azure OpenAI.';
                }
                field("Key Stored"; Rec."Key Stored")
                {
                    ApplicationArea = All;
                    ToolTip = 'The key is stored encrypted (never shown).';
                }
            }
            group(Cost)
            {
                Caption = 'Tokens and Cost';

                field("Monthly Token Limit"; Rec."Monthly Token Limit")
                {
                    ApplicationArea = All;
                    ToolTip = 'No more calls to the AI this month after this many tokens. 0 = no limit.';
                }
                field("Max Answer Tokens"; Rec."Max Answer Tokens")
                {
                    ApplicationArea = All;
                    ToolTip = 'Maximum length of each answer.';
                }
                field("Cost per 1K Prompt Tokens"; Rec."Cost per 1K Prompt Tokens")
                {
                    ApplicationArea = All;
                    ToolTip = 'Price of your Azure contract, to estimate the cost in the usage log.';
                }
                field("Cost per 1K Completion Tokens"; Rec."Cost per 1K Completion Tokens")
                {
                    ApplicationArea = All;
                    ToolTip = 'Price of your Azure contract, to estimate the cost in the usage log.';
                }
                field(TokensMonthCtrl; TokensMonth)
                {
                    ApplicationArea = All;
                    Caption = 'Tokens This Month';
                    Editable = false;
                    ToolTip = 'Tokens used this month.';
                }
                field(CostMonthCtrl; CostMonth)
                {
                    ApplicationArea = All;
                    Caption = 'Estimated Cost This Month';
                    Editable = false;
                    ToolTip = 'Estimated cost this month with your prices.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(SetKey)
            {
                ApplicationArea = All;
                Caption = 'Set Key';
                ToolTip = 'Stores the key of the AI resource in the encrypted storage (custodians only).';
                Image = EncryptionKeys;
                Promoted = true;
                PromotedCategory = Process;
                PromotedOnly = true;

                trigger OnAction()
                var
                    AISecret: Codeunit "KBA AI Secret";
                begin
                    AISecret.SetKeyWithPrompt();
                    CurrPage.Update(false);
                end;
            }
            action(DeleteKey)
            {
                ApplicationArea = All;
                Caption = 'Delete Key';
                ToolTip = 'Deletes the stored key (custodians only).';
                Image = Delete;

                trigger OnAction()
                var
                    AISecret: Codeunit "KBA AI Secret";
                begin
                    AISecret.DeleteKey();
                    CurrPage.Update(false);
                end;
            }
            action(UsageLog)
            {
                ApplicationArea = All;
                Caption = 'AI Usage Log';
                ToolTip = 'Every question with its tokens and estimated cost.';
                Image = Log;
                RunObject = page "KBA AI Usage Log";
            }
        }
    }

    var
        TokensMonth: Integer;
        CostMonth: Decimal;

    trigger OnOpenPage()
    begin
        if not Rec.Get() then begin
            Rec.Init();
            Rec.Insert();
        end;
    end;

    trigger OnAfterGetRecord()
    var
        AIUsageLog: Record "KBA AI Usage Log";
    begin
        AIUsageLog.SetCurrentKey("Date-Time");
        AIUsageLog.SetFilter("Date-Time", '>=%1', CreateDateTime(CalcDate('<-CM>', Today()), 0T));
        AIUsageLog.CalcSums("Prompt Tokens", "Completion Tokens", "Estimated Cost");
        TokensMonth := AIUsageLog."Prompt Tokens" + AIUsageLog."Completion Tokens";
        CostMonth := AIUsageLog."Estimated Cost";
    end;
}

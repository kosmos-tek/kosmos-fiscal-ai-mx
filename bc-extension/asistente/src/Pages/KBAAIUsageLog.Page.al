page 95004 "KBA AI Usage Log"
{
    // Questions of the Business Assistant: answered by the topics (no cost) or by the AI (tokens and estimated cost).
    Caption = 'AI Usage Log';
    PageType = List;
    SourceTable = "KBA AI Usage Log";
    SourceTableView = sorting("Entry No.") order(descending);
    ApplicationArea = All;
    UsageCategory = History;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Entries)
            {
                field("Date-Time"; Rec."Date-Time")
                {
                    ApplicationArea = All;
                    ToolTip = 'When.';
                }
                field("User ID"; Rec."User ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'Who asked.';
                }
                field(Question; Rec.Question)
                {
                    ApplicationArea = All;
                    ToolTip = 'The question.';
                }
                field("Answered By"; Rec."Answered By")
                {
                    ApplicationArea = All;
                    ToolTip = 'Kosmos (fixed functions, no cost) or the AI provider.';
                }
                field("Prompt Tokens"; Rec."Prompt Tokens")
                {
                    ApplicationArea = All;
                    ToolTip = 'Tokens sent.';
                }
                field("Completion Tokens"; Rec."Completion Tokens")
                {
                    ApplicationArea = All;
                    ToolTip = 'Tokens of the answer.';
                }
                field("Estimated Cost"; Rec."Estimated Cost")
                {
                    ApplicationArea = All;
                    ToolTip = 'With the prices of AI Setup.';
                }
                field(Success; Rec.Success)
                {
                    ApplicationArea = All;
                    ToolTip = 'The question was answered.';
                }
                field("Error Text"; Rec."Error Text")
                {
                    ApplicationArea = All;
                    ToolTip = 'Why it was not answered.';
                }
            }
        }
    }
}

page 95007 "KBA Assistant Setup"
{
    Caption = 'Business Assistant Setup';
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Administration;
    SourceTable = "KBA Assistant Setup";
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
                field("Assistant Voice Enabled"; Rec."Assistant Voice Enabled")
                {
                    ApplicationArea = All;
                    ToolTip = 'Kosmo may read its short phrases aloud with the voice of the browser, only after the user asks something. Each user can mute it.';
                }
                field("Support Service URL"; Rec."Support Service URL")
                {
                    ApplicationArea = All;
                    ToolTip = 'https address that receives the support requests as JSON. Empty = they stay Pending in Support Requests.';
                }
            }
        }
    }

    actions
    {
        area(Navigation)
        {
            action(Topics)
            {
                ApplicationArea = All;
                Caption = 'Assistant Topics';
                ToolTip = 'What the assistant knows.';
                Image = List;
                RunObject = page "KBA Assistant Topics";
            }
            action(AISetup)
            {
                ApplicationArea = All;
                Caption = 'AI Setup';
                ToolTip = 'Optional: link the AI of the company.';
                Image = Setup;
                RunObject = page "KBA AI Setup";
            }
        }
    }

    trigger OnOpenPage()
    begin
        if not Rec.Get() then begin
            Rec.Init();
            Rec.Insert();
        end;
    end;
}

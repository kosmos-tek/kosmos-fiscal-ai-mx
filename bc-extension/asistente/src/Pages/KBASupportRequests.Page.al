page 95005 "KBA Support Requests"
{
    // v5.43: support requests written from the Business Assistant, with the screen and record where the user was. Pending ones are sent
    // when Business Assistant Setup has a Support Service URL (Send Pending).
    Caption = 'Support Requests';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "KBA Support Request";
    SourceTableView = sorting("Entry No.") order(descending);
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Entry No."; Rec."Entry No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Number of the support request.';
                }
                field("Created At"; Rec."Created At")
                {
                    ApplicationArea = All;
                    ToolTip = 'When the user asked for support.';
                }
                field("User ID"; Rec."User ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'User who asked for support.';
                }
                field("Page Caption"; Rec."Page Caption")
                {
                    ApplicationArea = All;
                    ToolTip = 'Screen where the user was when asking for support.';
                }
                field(Context; Rec.Context)
                {
                    ApplicationArea = All;
                    ToolTip = 'Record of that screen (document, customer, vendor).';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    ToolTip = 'What the user was doing and what happened, in their words.';
                }
                field("Last Question"; Rec."Last Question")
                {
                    ApplicationArea = All;
                    ToolTip = 'Last question asked to the assistant before asking for support.';
                }
                field("Last Error"; Rec."Last Error")
                {
                    ApplicationArea = All;
                    ToolTip = 'Last error of the session of the user, if there was one.';
                }
                field("App Version"; Rec."App Version")
                {
                    ApplicationArea = All;
                    ToolTip = 'Version of the app.';
                }
                field(Environment; Rec.Environment)
                {
                    ApplicationArea = All;
                    ToolTip = 'Sandbox or production.';
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    ToolTip = 'Pending until there is a Support Service URL in Business Assistant Setup; Sent or Failed after sending.';
                }
                field("Sent At"; Rec."Sent At")
                {
                    ApplicationArea = All;
                    ToolTip = 'When it was sent to KOSMOS TEK.';
                }
                field(Response; Rec.Response)
                {
                    ApplicationArea = All;
                    ToolTip = 'Answer of the support service or reason it failed.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(SendPending)
            {
                ApplicationArea = All;
                Caption = 'Send Pending';
                ToolTip = 'Send the pending and failed requests to the Support Service URL of Business Assistant Setup.';
                Image = SendTo;

                trigger OnAction()
                var
                    SupportMgt: Codeunit "KBA Support Request Mgt";
                begin
                    SupportMgt.SendPending();
                    CurrPage.Update(false);
                end;
            }
        }
    }
}

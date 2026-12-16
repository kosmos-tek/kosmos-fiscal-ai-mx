page 95002 "KBA Assistant Topics"
{
    // Knowledge of the Business Assistant. The topics of the module are updated with each build; the company adds its own (Custom)
    // with its steps and page, and they are never overwritten. Times Asked shows what the users ask most.
    Caption = 'Assistant Topics';
    PageType = List;
    SourceTable = "KBA Assistant Topic";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(TopicList)
            {
                field("Code"; Rec."Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Code of the topic.';
                }
                field(Title; Rec.Title)
                {
                    ApplicationArea = All;
                    ToolTip = 'What the topic answers.';
                }
                field(Category; Rec.Category)
                {
                    ApplicationArea = All;
                    ToolTip = 'How to, where is, explain, report, process, setup, security or intelligence.';
                }
                field(Keywords; Rec.Keywords)
                {
                    ApplicationArea = All;
                    ToolTip = 'Words of the questions that find this topic, separated by commas (without accents).';
                }
                field(Answer; Rec.Answer)
                {
                    ApplicationArea = All;
                    ToolTip = 'Short explanation.';
                }
                field(Steps; Rec.Steps)
                {
                    ApplicationArea = All;
                    ToolTip = 'Steps separated by |.';
                }
                field("Page ID"; Rec."Page ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'Page that the Open link opens.';
                }
                field("Report ID"; Rec."Report ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'Report that the link opens.';
                }
                field("Action Code"; Rec."Action Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Code of a process of the host app that Run it now runs (event OnRunAction of KBA Assistant Mgt).';
                }
                field("Required Edition"; Rec."Required Edition")
                {
                    ApplicationArea = All;
                    ToolTip = 'Edition or module that the topic needs (the host app decides with OnIsTopicAvailable). Empty = everyone.';
                }
                field("Related Topics"; Rec."Related Topics")
                {
                    ApplicationArea = All;
                    ToolTip = 'Codes of related topics, separated by commas.';
                }
                field(Custom; Rec.Custom)
                {
                    ApplicationArea = All;
                    ToolTip = 'A topic of your company: the updates of the product never change it.';
                }
                field(Active; Rec.Active)
                {
                    ApplicationArea = All;
                    ToolTip = 'Only active topics are used.';
                }
                field("Times Asked"; Rec."Times Asked")
                {
                    ApplicationArea = All;
                    ToolTip = 'How many times it answered.';
                }
                field(Version; Rec.Version)
                {
                    ApplicationArea = All;
                    ToolTip = 'Build that wrote the topic.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Reload)
            {
                ApplicationArea = All;
                Caption = 'Update Topics of the Module';
                ToolTip = 'Writes again the topics of the module of this build (your own topics are not touched).';
                Image = Refresh;

                trigger OnAction()
                var
                    Knowledge: Codeunit "KBA Assistant Knowledge";
                begin
                    Knowledge.EnsureTopics();
                    CurrPage.Update(false);
                end;
            }
            action(ExportTopics)
            {
                ApplicationArea = All;
                Caption = 'Export Topics to Excel';
                ToolTip = 'Downloads the topics in the template of Kosmo (Excel): the topics of the module and your own ones. Edit it and import it again.';
                Image = ExportToExcel;

                trigger OnAction()
                var
                    TopicTransfer: Codeunit "KBA Topic Transfer";
                begin
                    TopicTransfer.ExportTopics(false);
                end;
            }
            action(DownloadTemplate)
            {
                ApplicationArea = All;
                Caption = 'Download Topic Template';
                ToolTip = 'Downloads the empty template of Kosmo topics (Excel) with an example of a frequent error and of a support question, and the instructions.';
                Image = ExportFile;

                trigger OnAction()
                var
                    TopicTransfer: Codeunit "KBA Topic Transfer";
                begin
                    TopicTransfer.ExportTopics(true);
                end;
            }
            action(ImportTopics)
            {
                ApplicationArea = All;
                Caption = 'Import Topics from Excel';
                ToolTip = 'Reads the template of Kosmo topics (Excel) and adds or updates the topics. Imported topics are your own: the updates of the module never overwrite them.';
                Image = ImportExcel;

                trigger OnAction()
                var
                    TopicTransfer: Codeunit "KBA Topic Transfer";
                begin
                    TopicTransfer.ImportWithPrompt();
                    CurrPage.Update(false);
                end;
            }
            action(OpenAssistant)
            {
                ApplicationArea = All;
                Caption = 'Business Assistant';
                ToolTip = 'Opens the chat.';
                Image = Answers;
                RunObject = page "KBA Business Assistant";
            }
        }
    }

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec.Custom := true;
        Rec.Active := true;
    end;
}

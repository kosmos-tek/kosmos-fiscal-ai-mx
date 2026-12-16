table 95000 "KBA Assistant Topic"
{
    // v5.41: KNOWLEDGE OF THE BUSINESS ASSISTANT. One row per thing a user may ask about the module: how to do it (numbered steps), where
    // it is (the page to open), what it means, which report, which process to run. A topic is offered only when its page exists (the
    // app is installed) and its edition is licensed. Seeded by KBA Assistant Knowledge (every new function of the product adds its
    // topics there, rule in CLAUDE.md); other apps add theirs with OnRegisterTopics; the company can add its own (Custom).
    Caption = 'Assistant Topic';
    DataClassification = CustomerContent;
    DrillDownPageId = "KBA Assistant Topics";
    LookupPageId = "KBA Assistant Topics";

    fields
    {
        field(1; "Code"; Code[30])
        {
            Caption = 'Code';
        }
        field(2; Title; Text[100])
        {
            Caption = 'Title';
        }
        field(3; Category; Enum "KBA Assistant Category")
        {
            Caption = 'Category';
        }
        field(4; Keywords; Text[250])
        {
            Caption = 'Keywords';
        }
        field(5; Answer; Text[1024])
        {
            Caption = 'Answer';
        }
        field(6; Steps; Text[2048])
        {
            Caption = 'Steps';
        }
        field(7; "Page ID"; Integer)
        {
            Caption = 'Page ID';
        }
        field(8; "Report ID"; Integer)
        {
            Caption = 'Report ID';
        }
        field(9; "Action Code"; Code[30])
        {
            Caption = 'Action Code';
        }
        field(10; "Required Edition"; Code[20])
        {
            Caption = 'Required Edition';
        }
        field(11; "Related Topics"; Text[250])
        {
            Caption = 'Related Topics';
        }
        field(12; Custom; Boolean)
        {
            Caption = 'Custom';
        }
        field(13; Active; Boolean)
        {
            Caption = 'Active';
            InitValue = true;
        }
        field(14; "Times Asked"; Integer)
        {
            Caption = 'Times Asked';
            Editable = false;
        }
        field(15; "Last Asked"; DateTime)
        {
            Caption = 'Last Asked';
            Editable = false;
        }
        field(16; Version; Code[50])
        {
            Caption = 'Version';
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
        key(Asked; "Times Asked")
        {
        }
    }
}

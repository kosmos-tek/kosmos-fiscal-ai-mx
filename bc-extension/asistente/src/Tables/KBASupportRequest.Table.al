table 95003 "KBA Support Request"
{
    // v5.43: a support request written from the Business Assistant, with the exact screen and record where the user was, the last question,
    // the last error and the versions, so the support team can help without asking again. It stays here (Pending) until Business Assistant Setup has a
    // "Support Service URL"; then it is sent as JSON. It never carries RFC, CURP, bank accounts or salaries unless the user typed them.
    Caption = 'Support Request';
    DataClassification = CustomerContent;
    DrillDownPageId = "KBA Support Requests";
    LookupPageId = "KBA Support Requests";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
        }
        field(2; "Created At"; DateTime)
        {
            Caption = 'Created At';
        }
        field(3; "User ID"; Code[50])
        {
            Caption = 'User ID';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(4; "Contact E-Mail"; Text[80])
        {
            Caption = 'Contact E-Mail';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(5; "Company"; Text[30])
        {
            Caption = 'Company';
        }
        field(6; "Page Caption"; Text[100])
        {
            Caption = 'Screen';
        }
        field(7; "Context"; Text[250])
        {
            Caption = 'Context';
        }
        field(8; "Description"; Text[2048])
        {
            Caption = 'Description';
        }
        field(9; "Last Question"; Text[250])
        {
            Caption = 'Last Question';
        }
        field(10; "Last Answer"; Text[2048])
        {
            Caption = 'Last Answer';
        }
        field(11; "Last Error"; Text[2048])
        {
            Caption = 'Last Error';
        }
        field(12; "App Version"; Text[100])
        {
            Caption = 'App Version';
        }
        field(13; "Environment"; Text[30])
        {
            Caption = 'Environment';
        }
        field(14; "Status"; Enum "KBA Support Status")
        {
            Caption = 'Status';
        }
        field(15; "Sent At"; DateTime)
        {
            Caption = 'Sent At';
        }
        field(16; "Response"; Text[250])
        {
            Caption = 'Response';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(Status; "Status", "Created At")
        {
        }
    }
}

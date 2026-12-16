table 95002 "KBA AI Usage Log"
{
    // v5.41: every question sent to the AI of the Business Assistant: answered by a fixed function (no tokens, no cost) or by the AI provider (tokens and
    // estimated cost, so the customer controls what Microsoft or the provider bills him).
    Caption = 'AI Usage Log';
    DataClassification = CustomerContent;
    DrillDownPageId = "KBA AI Usage Log";
    LookupPageId = "KBA AI Usage Log";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
        }
        field(2; "User ID"; Code[50])
        {
            Caption = 'User ID';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(3; "Date-Time"; DateTime)
        {
            Caption = 'Date-Time';
        }
        field(4; Question; Text[250])
        {
            Caption = 'Question';
        }
        field(5; "Answered By"; Text[50])
        {
            Caption = 'Answered By';
        }
        field(6; "Prompt Tokens"; Integer)
        {
            Caption = 'Prompt Tokens';
        }
        field(7; "Completion Tokens"; Integer)
        {
            Caption = 'Completion Tokens';
        }
        field(8; "Estimated Cost"; Decimal)
        {
            Caption = 'Estimated Cost';
            DecimalPlaces = 2 : 6;
        }
        field(9; Success; Boolean)
        {
            Caption = 'Success';
        }
        field(10; "Error Text"; Text[250])
        {
            Caption = 'Error Text';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(Date; "Date-Time")
        {
            SumIndexFields = "Prompt Tokens", "Completion Tokens", "Estimated Cost";
        }
    }
}

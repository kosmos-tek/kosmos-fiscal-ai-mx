table 95001 "KBA AI Setup"
{
    // AI of the Business Assistant when no topic or data function answers. The customer links HIS Azure OpenAI resource (what Copilot uses);
    // the key lives in the isolated storage (never in this table); every call goes to KBA AI Usage Log with its tokens and an estimated
    // cost, and a monthly token limit stops the calls. Only aggregated numbers are sent; names, RFC, CURP, NSS and accounts never.
    Caption = 'AI Setup';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
        }
        field(2; Provider; Enum "KBA AI Provider")
        {
            Caption = 'Provider';
        }
        field(3; Endpoint; Text[250])
        {
            Caption = 'Endpoint';
        }
        field(4; "Deployment or Model"; Text[100])
        {
            Caption = 'Deployment or Model';
        }
        field(5; "API Version"; Text[30])
        {
            Caption = 'API Version';
            InitValue = '2024-06-01';
        }
        field(6; "Monthly Token Limit"; Integer)
        {
            Caption = 'Monthly Token Limit';
            InitValue = 200000;
            MinValue = 0;
        }
        field(7; "Cost per 1K Prompt Tokens"; Decimal)
        {
            Caption = 'Cost per 1K Prompt Tokens';
            DecimalPlaces = 0 : 6;
        }
        field(8; "Cost per 1K Completion Tokens"; Decimal)
        {
            Caption = 'Cost per 1K Completion Tokens';
            DecimalPlaces = 0 : 6;
        }
        field(9; "Key Stored"; Boolean)
        {
            Caption = 'Key Stored';
            Editable = false;
        }
        field(10; Enabled; Boolean)
        {
            Caption = 'Enabled';
        }
        field(11; "Max Answer Tokens"; Integer)
        {
            Caption = 'Max Answer Tokens';
            InitValue = 800;
            MinValue = 50;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }
}

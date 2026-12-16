table 95004 "KBA Assistant Setup"
{
    // Setup of the Business Assistant (one row). In Kosmos Nomina these fields lived in Payroll Setup (51 Assistant Voice Enabled, 50
    // Support Service URL); here they have their own table so the assistant does not depend on any module.
    Caption = 'Business Assistant Setup';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
            DataClassification = SystemMetadata;
        }
        field(2; "Assistant Voice Enabled"; Boolean)
        {
            Caption = 'Assistant Voice Enabled';
            InitValue = true;
        }
        field(3; "Support Service URL"; Text[250])
        {
            Caption = 'Support Service URL';
            ExtendedDatatype = URL;

            trigger OnValidate()
            var
                SupportMgt: Codeunit "KBA Support Request Mgt";
            begin
                SupportMgt.CheckServiceUrl("Support Service URL");
            end;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }

    procedure VoiceEnabled(): Boolean
    begin
        if not Get() then
            exit(true);
        exit("Assistant Voice Enabled");
    end;
}

/// <summary>Por dónde avisarle a cada aprobador. Sin registro, la persona decide dentro de Business Central.</summary>
table 50515 "KFA Approver Contact"
{
    Caption = 'Contacto de aprobador';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Approver Contacts";
    LookupPageId = "KFA Approver Contacts";

    fields
    {
        field(1; "User ID"; Code[50])
        {
            Caption = 'Usuario';
            DataClassification = EndUserIdentifiableInformation;
            TableRelation = User."User Name";
            ValidateTableRelation = false;
            NotBlank = true;
        }
        field(2; Channel; Enum "KFA Approval Channel")
        {
            Caption = 'Canal';
            InitValue = Email;
        }
        field(3; Address; Text[250])
        {
            Caption = 'Correo, WhatsApp, chat o webhook';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(4; "Display Name"; Text[100])
        {
            Caption = 'Nombre';
            DataClassification = EndUserIdentifiableInformation;
        }
    }

    keys
    {
        key(PK; "User ID", Channel) { Clustered = true; }
    }
}

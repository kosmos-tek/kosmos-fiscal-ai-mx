/// <summary>
/// Enlace entre una solicitud de aprobación y el relevo de KOSMOS. Sólo guarda el ID del relevo; el enlace con el token
/// nunca se guarda (es una llave de un solo uso del aprobador).
/// </summary>
table 50516 "KFA Remote Approval"
{
    Caption = 'Aprobación fuera de Business Central';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Relay ID"; Text[50])
        {
            Caption = 'ID del relevo';
        }
        field(2; "Approval Entry No."; Integer)
        {
            Caption = 'Solicitud';
            TableRelation = "KFA Approval Entry";
        }
        field(3; "User ID"; Code[50])
        {
            Caption = 'Aprobador';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(4; Channel; Enum "KFA Approval Channel")
        {
            Caption = 'Canal';
        }
        field(5; "Sent At"; DateTime)
        {
            Caption = 'Enviada el';
        }
        field(6; Delivered; Boolean)
        {
            Caption = 'Entregada';
        }
        field(7; "Delivery Error"; Text[250])
        {
            Caption = 'Error de envío';
        }
        field(8; "Decision Applied"; Boolean)
        {
            Caption = 'Decisión aplicada';
        }
        field(9; "Applied Result"; Text[250])
        {
            Caption = 'Resultado';
        }
        field(10; "Decision Approve"; Boolean)
        {
            Caption = 'Aprobó';
        }
        field(11; "Decision Comment"; Text[250])
        {
            Caption = 'Comentario';
        }
    }

    keys
    {
        key(PK; "Relay ID") { Clustered = true; }
        key(Entry; "Approval Entry No.") { }
    }
}

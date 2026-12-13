/// <summary>
/// Solicitud para cambiar la cuenta bancaria de un proveedor. Es el fraude más común en tesorería («cambiamos de
/// banco, págame aquí»): quien solicita no puede aprobar, y aprobar exige el permiso KFA BANK SENSITIVE.
/// </summary>
table 50509 "KFA Bank Change Request"
{
    Caption = 'Solicitud de cambio de cuenta bancaria';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Bank Change Requests";
    LookupPageId = "KFA Bank Change Requests";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Folio';
            AutoIncrement = true;
        }
        field(2; "Vendor No."; Code[20])
        {
            Caption = 'Proveedor';
            TableRelation = Vendor;
        }
        field(3; "Bank Account Code"; Code[20])
        {
            Caption = 'Código de la cuenta';
            TableRelation = "Vendor Bank Account".Code where("Vendor No." = field("Vendor No."));
            ValidateTableRelation = false;

            trigger OnValidate()
            var
                VendorBankAccount: Record "Vendor Bank Account";
            begin
                CheckNotSubmitted();
                Rec."Old Bank Account No." := '';
                Rec."Old IBAN" := '';
                if VendorBankAccount.Get(Rec."Vendor No.", Rec."Bank Account Code") then begin
                    Rec."Old Bank Account No." := VendorBankAccount."Bank Account No.";
                    Rec."Old IBAN" := VendorBankAccount.IBAN;
                end;
            end;
        }
        field(4; "Old Bank Account No."; Text[30])
        {
            Caption = 'Cuenta anterior';
            Editable = false;
        }
        field(5; "New Bank Account No."; Text[30])
        {
            Caption = 'Cuenta nueva';

            trigger OnValidate()
            begin
                CheckNotSubmitted();
            end;
        }
        field(6; "Old IBAN"; Code[50])
        {
            Caption = 'CLABE/IBAN anterior';
            Editable = false;
        }
        field(7; "New IBAN"; Code[50])
        {
            Caption = 'CLABE/IBAN nueva';

            trigger OnValidate()
            begin
                CheckNotSubmitted();
            end;
        }
        field(8; Reason; Text[250])
        {
            Caption = 'Motivo y evidencia';

            trigger OnValidate()
            begin
                CheckNotSubmitted();
            end;
        }
        field(9; Status; Enum "KFA Approval Status")
        {
            Caption = 'Estado';
            Editable = false;
        }
        field(10; "Requested By"; Code[50])
        {
            Caption = 'Solicitó';
            Editable = false;
            DataClassification = EndUserIdentifiableInformation;
        }
        field(11; "Requested At"; DateTime)
        {
            Caption = 'Solicitada el';
            Editable = false;
        }
        field(12; "Decided By"; Code[50])
        {
            Caption = 'Decidió';
            Editable = false;
            DataClassification = EndUserIdentifiableInformation;
        }
        field(13; "Decided At"; DateTime)
        {
            Caption = 'Decidida el';
            Editable = false;
        }
        field(14; "New Bank Name"; Text[100])
        {
            Caption = 'Banco nuevo';

            trigger OnValidate()
            begin
                CheckNotSubmitted();
            end;
        }
        field(15; Submitted; Boolean)
        {
            Caption = 'Enviada a aprobación';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }

    trigger OnDelete()
    begin
        if (Rec.Status <> Rec.Status::Pending) or Rec.Submitted then
            Error(NoDeleteErr);
    end;

    local procedure CheckNotSubmitted()
    begin
        if Rec.Submitted then
            Error(SubmittedErr);
    end;

    var
        SubmittedErr: Label 'La solicitud ya se envió a aprobación y no se puede cambiar. Si hay un error, que la rechacen y crea otra.';
        NoDeleteErr: Label 'Una solicitud ya decidida forma parte de la bitácora y no se puede borrar.';
}

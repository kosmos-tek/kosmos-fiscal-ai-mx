pageextension 50501 "KFA Vendor Bank Account Card" extends "Vendor Bank Account Card"
{
    actions
    {
        addlast(Processing)
        {
            action(KFARequestChange)
            {
                ApplicationArea = All;
                Caption = 'Solicitar cambio de cuenta bancaria';
                ToolTip = 'Pide el cambio de cuenta o CLABE de este proveedor. Lo aprueba alguien con el permiso KFA BANK SENSITIVE.';
                Image = ChangeTo;

                trigger OnAction()
                var
                    BankChangeMgt: Codeunit "KFA Bank Change Mgt";
                begin
                    BankChangeMgt.NewFromVendorBankAccount(Rec);
                end;
            }
        }
    }
}

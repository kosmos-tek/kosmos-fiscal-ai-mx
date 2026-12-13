/// <summary>
/// Solicitudes de cambio de cuenta bancaria de proveedores. Quien solicita captura la cuenta nueva y la evidencia; la
/// aprueba otra persona con KFA BANK SENSITIVE. Al aprobarse, el cambio se aplica una sola vez y queda en la bitácora.
/// </summary>
codeunit 50518 "KFA Bank Change Mgt"
{
    Access = Internal;
    Permissions = tabledata "KFA Bank Change Request" = rim;

    var
        KeyTok: Label '%1/%2', Locked = true;
        DescriptionTok: Label 'Cambio de cuenta del proveedor %1 (%2)', Comment = '%1 = proveedor, %2 = código';
        MissingDataErr: Label 'Captura la cuenta o CLABE nueva y el motivo con la evidencia (por ejemplo, carta del banco).';
        NotPendingErr: Label 'La solicitud %1 ya fue %2.', Comment = '%1 = folio, %2 = estado';
        NoLevelsErr: Label 'No hay nivel de aprobación para cambios de cuenta bancaria y no tienes el permiso KFA BANK SENSITIVE. Pide a tu administrador que configure un aprobador.';
        AlreadySubmittedErr: Label 'La solicitud %1 ya se envió a aprobación.', Comment = '%1 = folio';
        ClabeLengthErr: Label 'La CLABE debe tener 18 dígitos. Revisa la captura.';

    procedure NewFromVendorBankAccount(VendorBankAccount: Record "Vendor Bank Account")
    var
        BankChangeRequest: Record "KFA Bank Change Request";
    begin
        BankChangeRequest.Init();
        BankChangeRequest."Vendor No." := VendorBankAccount."Vendor No.";
        BankChangeRequest."Bank Account Code" := VendorBankAccount.Code;
        BankChangeRequest."Old Bank Account No." := VendorBankAccount."Bank Account No.";
        BankChangeRequest."Old IBAN" := VendorBankAccount.IBAN;
        BankChangeRequest."New Bank Name" := VendorBankAccount.Name;
        BankChangeRequest.Status := BankChangeRequest.Status::Pending;
        BankChangeRequest."Requested By" := CopyStr(UserId(), 1, MaxStrLen(BankChangeRequest."Requested By"));
        BankChangeRequest."Requested At" := CurrentDateTime();
        BankChangeRequest.Insert(true);
        Page.Run(Page::"KFA Bank Change Requests", BankChangeRequest);
    end;

    procedure Submit(var BankChangeRequest: Record "KFA Bank Change Request")
    var
        SensitiveAccess: Record "KFA Sensitive Access";
        ApprovalMgt: Codeunit "KFA Approval Mgt";
        StatementMgt: Codeunit "KFA Statement Mgt";
        Audit: Codeunit "KFA Audit";
    begin
        if BankChangeRequest.Status <> BankChangeRequest.Status::Pending then
            Error(NotPendingErr, BankChangeRequest."Entry No.", BankChangeRequest.Status);
        if ((BankChangeRequest."New Bank Account No." = '') and (BankChangeRequest."New IBAN" = '')) or (BankChangeRequest.Reason = '') then
            Error(MissingDataErr);
        if (BankChangeRequest."New IBAN" <> '') and (StrLen(StatementMgt.DigitsOnly(BankChangeRequest."New IBAN")) <> 18) and (StrLen(BankChangeRequest."New IBAN") = StrLen(StatementMgt.DigitsOnly(BankChangeRequest."New IBAN"))) then
            Error(ClabeLengthErr);
        if BankChangeRequest.Submitted then
            Error(AlreadySubmittedErr, BankChangeRequest."Entry No.");

        Audit.Log('SOLICITAR_CAMBIO_CUENTA', BankChangeRequest.TableCaption(), Format(BankChangeRequest."Entry No."),
            StrSubstNo(KeyTok, BankChangeRequest."Vendor No.", BankChangeRequest."Bank Account Code"));
        BankChangeRequest.Submitted := true;
        BankChangeRequest.Modify();
        if ApprovalMgt.RequiresApproval(Enum::"KFA Approval Type"::"Bank Account Change", 0) then begin
            ApprovalMgt.Request(Enum::"KFA Approval Type"::"Bank Account Change", BankChangeRequest."Entry No.", 0,
                StrSubstNo(DescriptionTok, BankChangeRequest."Vendor No.", BankChangeRequest."Bank Account Code"), 0);
            exit;
        end;
        if not SensitiveAccess.WritePermission() then
            Error(NoLevelsErr);
        ApplyApproved(BankChangeRequest."Entry No.");
    end;

    procedure ApplyApproved(EntryNo: Integer)
    var
        BankChangeRequest: Record "KFA Bank Change Request";
        VendorBankAccount: Record "Vendor Bank Account";
        SensitiveGuard: Codeunit "KFA Sensitive Guard";
        Audit: Codeunit "KFA Audit";
        NewSystemId: Guid;
    begin
        BankChangeRequest.Get(EntryNo);
        if BankChangeRequest.Status <> BankChangeRequest.Status::Pending then
            Error(NotPendingErr, BankChangeRequest."Entry No.", BankChangeRequest.Status);
        if VendorBankAccount.Get(BankChangeRequest."Vendor No.", BankChangeRequest."Bank Account Code") then begin
            if BankChangeRequest."New Bank Account No." <> '' then
                VendorBankAccount."Bank Account No." := BankChangeRequest."New Bank Account No.";
            if BankChangeRequest."New IBAN" <> '' then
                VendorBankAccount.IBAN := BankChangeRequest."New IBAN";
            if BankChangeRequest."New Bank Name" <> '' then
                VendorBankAccount.Name := BankChangeRequest."New Bank Name";
            SensitiveGuard.AllowOnce(VendorBankAccount.SystemId);
            VendorBankAccount.Modify(true);
        end else begin
            VendorBankAccount.Init();
            VendorBankAccount."Vendor No." := BankChangeRequest."Vendor No.";
            VendorBankAccount.Code := BankChangeRequest."Bank Account Code";
            VendorBankAccount.Name := BankChangeRequest."New Bank Name";
            VendorBankAccount."Bank Account No." := BankChangeRequest."New Bank Account No.";
            VendorBankAccount.IBAN := BankChangeRequest."New IBAN";
            NewSystemId := CreateGuid();
            VendorBankAccount.SystemId := NewSystemId;
            SensitiveGuard.AllowOnce(NewSystemId);
            VendorBankAccount.Insert(true, true);
        end;
        BankChangeRequest.Status := BankChangeRequest.Status::Approved;
        BankChangeRequest."Decided By" := CopyStr(UserId(), 1, MaxStrLen(BankChangeRequest."Decided By"));
        BankChangeRequest."Decided At" := CurrentDateTime();
        BankChangeRequest.Modify();
        Audit.Log('APLICAR_CAMBIO_CUENTA', BankChangeRequest.TableCaption(), Format(BankChangeRequest."Entry No."),
            StrSubstNo(KeyTok, BankChangeRequest."Vendor No.", BankChangeRequest."Bank Account Code"));
    end;

    procedure MarkRejected(EntryNo: Integer)
    var
        BankChangeRequest: Record "KFA Bank Change Request";
    begin
        if not BankChangeRequest.Get(EntryNo) then
            exit;
        BankChangeRequest.Status := BankChangeRequest.Status::Rejected;
        BankChangeRequest."Decided By" := CopyStr(UserId(), 1, MaxStrLen(BankChangeRequest."Decided By"));
        BankChangeRequest."Decided At" := CurrentDateTime();
        BankChangeRequest.Modify();
    end;
}

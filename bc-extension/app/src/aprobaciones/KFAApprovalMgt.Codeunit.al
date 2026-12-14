/// <summary>
/// Aprobaciones por tipo y monto. Si no hay niveles configurados, no se pide aprobación (no estorba).
/// Reglas: quien solicita no aprueba; una persona no aprueba dos niveles de la misma solicitud; los niveles se deciden
/// en orden; cambiar cuentas bancarias exige además el permiso KFA BANK SENSITIVE.
/// </summary>
codeunit 50512 "KFA Approval Mgt"
{
    Access = Internal;
    Permissions = tabledata "KFA Approval Entry" = rim;

    var
        NotPendingErr: Label 'La solicitud %1 ya está %2.', Comment = '%1 = folio, %2 = estado';
        SelfApprovalErr: Label 'No puedes aprobar ni rechazar lo que tú solicitaste. Pide a otra persona con permiso de aprobación.';
        NotApproverErr: Label 'El nivel %1 sólo lo decide %2 o su suplente %3.', Comment = '%1 = nivel, %2 = aprobador, %3 = suplente';
        NoApproverPermissionErr: Label 'No tienes el permiso KFA APPROVER. Pide a tu administrador que te lo asigne.';
        PreviousLevelErr: Label 'Primero debe decidirse el nivel %1.', Comment = '%1 = nivel';
        TwoLevelsErr: Label 'Ya decidiste otro nivel de esta solicitud. Otro aprobador debe decidir el nivel %1.', Comment = '%1 = nivel';
        SensitiveErr: Label 'Aprobar cambios de cuentas bancarias exige el permiso KFA BANK SENSITIVE.';
        CommentRequiredErr: Label 'Escribe el motivo del rechazo para quien lo solicitó.';
        RejectedAtTok: Label 'Rechazado en el nivel %1', Comment = '%1 = nivel';
        DecisionTok: Label '%1 nivel %2: %3', Comment = '%1 = decisión, %2 = nivel, %3 = comentario';
        ApprovedTok: Label 'Aprobado';
        RejectedTok: Label 'Rechazado';
        AnyoneTok: Label '(cualquiera con permiso)';
        RemoteSensitiveErr: Label 'Los cambios de cuentas bancarias sólo se aprueban dentro de Business Central.';
        RemoteNotNamedErr: Label 'El nivel %1 no tiene aprobador con nombre; decídelo dentro de Business Central.', Comment = '%1 = nivel';
        ChannelTok: Label ' (desde %1)', Comment = '%1 = canal';

    procedure RequiresApproval(ApprovalType: Enum "KFA Approval Type"; Amount: Decimal): Boolean
    var
        ApprovalLevel: Record "KFA Approval Level";
    begin
        ApprovalLevel.SetRange("Approval Type", ApprovalType);
        ApprovalLevel.SetFilter("Min. Amount", '<=%1', Amount);
        exit(not ApprovalLevel.IsEmpty());
    end;

    procedure Request(ApprovalType: Enum "KFA Approval Type"; SourceEntryNo: Integer; SourceLineNo: Integer; RequestDescription: Text; Amount: Decimal)
    var
        ApprovalLevel: Record "KFA Approval Level";
        ApprovalEntry: Record "KFA Approval Entry";
        Audit: Codeunit "KFA Audit";
        RemoteApprovalMgt: Codeunit "KFA Remote Approval Mgt";
        RequestedAt: DateTime;
    begin
        RequestedAt := CurrentDateTime();
        ApprovalLevel.SetRange("Approval Type", ApprovalType);
        ApprovalLevel.SetFilter("Min. Amount", '<=%1', Amount);
        if ApprovalLevel.FindSet() then
            repeat
                ApprovalEntry.Init();
                ApprovalEntry."Entry No." := 0;
                ApprovalEntry."Approval Type" := ApprovalType;
                ApprovalEntry."Source Entry No." := SourceEntryNo;
                ApprovalEntry."Source Line No." := SourceLineNo;
                ApprovalEntry.Description := CopyStr(RequestDescription, 1, MaxStrLen(ApprovalEntry.Description));
                ApprovalEntry.Amount := Amount;
                ApprovalEntry."Level No." := ApprovalLevel."Level No.";
                ApprovalEntry.Status := ApprovalEntry.Status::Pending;
                ApprovalEntry."Requested By" := CopyStr(UserId(), 1, MaxStrLen(ApprovalEntry."Requested By"));
                ApprovalEntry."Requested At" := RequestedAt;
                ApprovalEntry.Insert(true);
            until ApprovalLevel.Next() = 0;
        Audit.Log('SOLICITAR_APROBACION', ApprovalEntry.TableCaption(), Format(SourceEntryNo), RequestDescription);
        RemoteApprovalMgt.NotifyPendingLevel(ApprovalType, SourceEntryNo, SourceLineNo, RequestedAt);
    end;

    procedure Decide(var ApprovalEntry: Record "KFA Approval Entry"; Approve: Boolean; DecisionComment: Text)
    var
        RemoteApprovalMgt: Codeunit "KFA Remote Approval Mgt";
    begin
        if not ApprovalEntry.WritePermission() then
            Error(NoApproverPermissionErr);
        DecideAs(ApprovalEntry, Approve, DecisionComment, CopyStr(UserId(), 1, 50), '');
        RemoteApprovalMgt.CancelFor(ApprovalEntry);
    end;

    /// <summary>
    /// Aplica una decisión que llegó por el relevo (correo, WhatsApp, Telegram, Slack, Google Chat, Teams o portal).
    /// Se validan las mismas reglas con el usuario que decidió; además, sólo aprobadores con nombre y nunca cambios
    /// de cuentas bancarias.
    /// </summary>
    procedure DecideRemote(var ApprovalEntry: Record "KFA Approval Entry"; Approve: Boolean; DecisionComment: Text; ApproverUserId: Code[50]; ChannelName: Text)
    var
        ApprovalLevel: Record "KFA Approval Level";
    begin
        if ApprovalEntry."Approval Type" = ApprovalEntry."Approval Type"::"Bank Account Change" then
            Error(RemoteSensitiveErr);
        if not ApprovalLevel.Get(ApprovalEntry."Approval Type", ApprovalEntry."Level No.") or
           ((ApprovalLevel."Approver User ID" = '') and (ApprovalLevel."Substitute User ID" = ''))
        then
            Error(RemoteNotNamedErr, ApprovalEntry."Level No.");
        DecideAs(ApprovalEntry, Approve, DecisionComment, ApproverUserId, ChannelName);
    end;

    local procedure DecideAs(var ApprovalEntry: Record "KFA Approval Entry"; Approve: Boolean; DecisionComment: Text; Me: Code[50]; ChannelName: Text)
    var
        ApprovalLevel: Record "KFA Approval Level";
        Sibling: Record "KFA Approval Entry";
        SensitiveAccess: Record "KFA Sensitive Access";
        Audit: Codeunit "KFA Audit";
        RemoteApprovalMgt: Codeunit "KFA Remote Approval Mgt";
        Approver: Text;
        Substitute: Text;
        Suffix: Text;
    begin
        if ChannelName <> '' then
            Suffix := StrSubstNo(ChannelTok, ChannelName);
        if ApprovalEntry.Status <> ApprovalEntry.Status::Pending then
            Error(NotPendingErr, ApprovalEntry."Entry No.", ApprovalEntry.Status);
        if ApprovalEntry."Requested By" = Me then
            Error(SelfApprovalErr);
        if ApprovalLevel.Get(ApprovalEntry."Approval Type", ApprovalEntry."Level No.") then
            if not ApprovalLevel.CanDecide(Me) then begin
                Approver := ApprovalLevel."Approver User ID";
                Substitute := ApprovalLevel."Substitute User ID";
                if Approver = '' then
                    Approver := AnyoneTok;
                if Substitute = '' then
                    Substitute := AnyoneTok;
                Error(NotApproverErr, ApprovalEntry."Level No.", Approver, Substitute);
            end;
        if ApprovalEntry."Approval Type" = ApprovalEntry."Approval Type"::"Bank Account Change" then
            if not SensitiveAccess.WritePermission() then
                Error(SensitiveErr);
        if not Approve and (DecisionComment = '') then
            Error(CommentRequiredErr);

        FilterSiblings(ApprovalEntry, Sibling);
        if Sibling.FindSet() then
            repeat
                if (Sibling."Level No." < ApprovalEntry."Level No.") and (Sibling.Status = Sibling.Status::Pending) then
                    Error(PreviousLevelErr, Sibling."Level No.");
                if (Sibling."Entry No." <> ApprovalEntry."Entry No.") and (Sibling."Decided By" = Me) then
                    Error(TwoLevelsErr, ApprovalEntry."Level No.");
            until Sibling.Next() = 0;

        if Approve then
            ApprovalEntry.Status := ApprovalEntry.Status::Approved
        else
            ApprovalEntry.Status := ApprovalEntry.Status::Rejected;
        ApprovalEntry."Decided By" := Me;
        ApprovalEntry."Decided At" := CurrentDateTime();
        ApprovalEntry.Comment := CopyStr(DecisionComment, 1, MaxStrLen(ApprovalEntry.Comment));
        ApprovalEntry.Modify();
        if Approve then
            Audit.Log('APROBAR', ApprovalEntry.TableCaption(), Format(ApprovalEntry."Entry No."), StrSubstNo(DecisionTok, ApprovedTok, ApprovalEntry."Level No.", DecisionComment) + Suffix)
        else
            Audit.Log('RECHAZAR', ApprovalEntry.TableCaption(), Format(ApprovalEntry."Entry No."), StrSubstNo(DecisionTok, RejectedTok, ApprovalEntry."Level No.", DecisionComment) + Suffix);

        if not Approve then begin
            FilterSiblings(ApprovalEntry, Sibling);
            Sibling.SetRange(Status, Sibling.Status::Pending);
            if Sibling.FindSet(true) then
                repeat
                    Sibling.Status := Sibling.Status::Rejected;
                    Sibling.Comment := CopyStr(StrSubstNo(RejectedAtTok, ApprovalEntry."Level No."), 1, MaxStrLen(Sibling.Comment));
                    Sibling.Modify();
                until Sibling.Next() = 0;
            OnRejected(ApprovalEntry);
            exit;
        end;

        FilterSiblings(ApprovalEntry, Sibling);
        Sibling.SetRange(Status, Sibling.Status::Pending);
        if Sibling.IsEmpty() then
            OnFullyApproved(ApprovalEntry)
        else
            RemoteApprovalMgt.NotifyPendingLevel(ApprovalEntry."Approval Type", ApprovalEntry."Source Entry No.", ApprovalEntry."Source Line No.", ApprovalEntry."Requested At");
    end;

    local procedure FilterSiblings(ApprovalEntry: Record "KFA Approval Entry"; var Sibling: Record "KFA Approval Entry")
    begin
        Sibling.Reset();
        Sibling.SetRange("Approval Type", ApprovalEntry."Approval Type");
        Sibling.SetRange("Source Entry No.", ApprovalEntry."Source Entry No.");
        Sibling.SetRange("Source Line No.", ApprovalEntry."Source Line No.");
        Sibling.SetFilter(Status, '<>%1', Sibling.Status::Rejected);
        Sibling.SetRange("Requested At", ApprovalEntry."Requested At");
    end;

    local procedure OnFullyApproved(ApprovalEntry: Record "KFA Approval Entry")
    var
        Matcher: Codeunit "KFA Matcher";
        BankChangeMgt: Codeunit "KFA Bank Change Mgt";
    begin
        case ApprovalEntry."Approval Type" of
            ApprovalEntry."Approval Type"::Reconciliation:
                Matcher.ApplyApproved(ApprovalEntry."Source Entry No.", ApprovalEntry."Source Line No.");
            ApprovalEntry."Approval Type"::"Bank Account Change":
                BankChangeMgt.ApplyApproved(ApprovalEntry."Source Entry No.");
        end;
    end;

    local procedure OnRejected(ApprovalEntry: Record "KFA Approval Entry")
    var
        Matcher: Codeunit "KFA Matcher";
        BankChangeMgt: Codeunit "KFA Bank Change Mgt";
    begin
        case ApprovalEntry."Approval Type" of
            ApprovalEntry."Approval Type"::Reconciliation:
                Matcher.ReturnRejected(ApprovalEntry."Source Entry No.", ApprovalEntry."Source Line No.");
            ApprovalEntry."Approval Type"::"Bank Account Change":
                BankChangeMgt.MarkRejected(ApprovalEntry."Source Entry No.");
        end;
    end;
}

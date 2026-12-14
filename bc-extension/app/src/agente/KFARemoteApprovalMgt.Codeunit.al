/// <summary>
/// Aprobaciones fuera de Business Central, sin depender de Teams: el relevo de KOSMOS envía la solicitud por el canal de
/// cada aprobador (correo con la cuenta de la empresa, WhatsApp, Telegram, Slack, Google Chat, Teams o portal) y este
/// codeunit jala las decisiones cada pocos minutos desde la cola de proyectos. Business Central no se expone a
/// internet, así que funciona igual en línea y on-premises. Cada decisión se vuelve a validar aquí con las mismas
/// reglas que dentro de Business Central. Los cambios de cuentas bancarias nunca se aprueban fuera.
/// </summary>
codeunit 50522 "KFA Remote Approval Mgt"
{
    Permissions = tabledata "KFA Remote Approval" = rim,
                  tabledata "KFA Approval Entry" = r;

    trigger OnRun()
    begin
        PullDecisions();
    end;

    var
        ReferenceTok: Label 'KFA-APR-%1', Locked = true;
        TitleTok: Label 'Aprobar: %1', Comment = '%1 = descripción';
        LevelTok: Label 'Nivel %1 de aprobación. Solicitó %2.', Comment = '%1 = nivel, %2 = usuario';
        EmailSubjectTok: Label '%1 · %2 por aprobar', Comment = '%1 = empresa, %2 = importe';
        EmailFooterLbl: Label 'El enlace es personal y sirve una sola vez. También puedes decidir dentro de Business Central.';
        ReviewLbl: Label 'Revisar y decidir';
        GroupLegendTok: Label 'KOSMOS Fiscal AI MX · Parte de KOSMOS TEK Software Grupo', Locked = true;
        EmailFailedTok: Label 'No se pudo enviar el correo: revisa la cuenta de correo de Business Central.';
        AppliedTok: Label 'Aplicada desde %1.', Comment = '%1 = canal';
        AlreadyDecidedTok: Label 'Ya estaba decidida en Business Central (%1).', Comment = '%1 = estado';
        RuleFailedTok: Label 'No se aplicó: %1', Comment = '%1 = motivo';

    /// <summary>Envía la solicitud al nivel pendiente más bajo (si sus aprobadores tienen canal configurado).</summary>
    procedure NotifyPendingLevel(ApprovalType: Enum "KFA Approval Type"; SourceEntryNo: Integer; SourceLineNo: Integer; RequestedAt: DateTime)
    var
        ApprovalEntry: Record "KFA Approval Entry";
        Lowest: Record "KFA Approval Entry";
    begin
        ApprovalEntry.SetCurrentKey("Approval Type", "Source Entry No.", "Source Line No.", Status);
        ApprovalEntry.SetRange("Approval Type", ApprovalType);
        ApprovalEntry.SetRange("Source Entry No.", SourceEntryNo);
        ApprovalEntry.SetRange("Source Line No.", SourceLineNo);
        ApprovalEntry.SetRange(Status, ApprovalEntry.Status::Pending);
        ApprovalEntry.SetRange("Requested At", RequestedAt);
        if not ApprovalEntry.FindSet() then
            exit;
        Lowest := ApprovalEntry;
        repeat
            if ApprovalEntry."Level No." < Lowest."Level No." then
                Lowest := ApprovalEntry;
        until ApprovalEntry.Next() = 0;
        SendFor(Lowest);
    end;

    procedure SendFor(ApprovalEntry: Record "KFA Approval Entry")
    var
        Setup: Record "KFA Setup";
        ApprovalLevel: Record "KFA Approval Level";
        RemoteApproval: Record "KFA Remote Approval";
        GLSetup: Record "General Ledger Setup";
        Approvers: JsonArray;
        Body: JsonObject;
        Response: JsonObject;
        Links: JsonArray;
        Link: JsonToken;
        Currency: Text;
    begin
        if ApprovalEntry."Approval Type" = ApprovalEntry."Approval Type"::"Bank Account Change" then
            exit; // datos sensibles: sólo dentro de Business Central
        Setup.GetRecordOnce();
        if not Setup."Remote Approvals Enabled" then
            exit;
        if (Setup."Remote Approval Max Amount" > 0) and (Abs(ApprovalEntry.Amount) > Setup."Remote Approval Max Amount") then
            exit;
        if not ApprovalLevel.Get(ApprovalEntry."Approval Type", ApprovalEntry."Level No.") then
            exit;
        RemoteApproval.SetRange("Approval Entry No.", ApprovalEntry."Entry No.");
        if not RemoteApproval.IsEmpty() then
            exit;
        AddApprovers(ApprovalLevel."Approver User ID", ApprovalEntry."Requested By", Approvers);
        AddApprovers(ApprovalLevel."Substitute User ID", ApprovalEntry."Requested By", Approvers);
        if Approvers.Count() = 0 then
            exit;

        GLSetup.Get();
        Currency := GLSetup."LCY Code";
        if Currency = '' then
            Currency := 'MXN';
        Body.Add('referencia', StrSubstNo(ReferenceTok, ApprovalEntry."Entry No."));
        Body.Add('titulo', StrSubstNo(TitleTok, ApprovalEntry.Description));
        Body.Add('descripcion', StrSubstNo(LevelTok, ApprovalEntry."Level No.", ApprovalEntry."Requested By"));
        Body.Add('empresa', CompanyName());
        Body.Add('importeCentavos', Round(Abs(ApprovalEntry.Amount) * 100, 1));
        Body.Add('moneda', Currency);
        Body.Add('venceHoras', Setup."Approval Link Hours");
        Body.Add('aprobadores', Approvers);
        if not TryCreate(Body, Response) then
            exit; // sin servicio, se decide dentro de Business Central como siempre
        if not GetArray(Response, 'enlaces', Links) then
            exit;
        foreach Link in Links do
            RegisterLink(ApprovalEntry, Link.AsObject());
    end;

    local procedure AddApprovers(UserName: Code[50]; RequestedBy: Code[50]; var Approvers: JsonArray)
    var
        Contact: Record "KFA Approver Contact";
        Approver: JsonObject;
    begin
        if (UserName = '') or (UserName = RequestedBy) then
            exit;
        Contact.SetRange("User ID", UserName);
        Contact.SetFilter(Channel, '<>%1', Contact.Channel::"Business Central");
        if Contact.FindSet() then
            repeat
                Clear(Approver);
                Approver.Add('usuario', Contact."User ID");
                Approver.Add('nombre', Contact."Display Name");
                Approver.Add('canal', ChannelCode(Contact.Channel));
                Approver.Add('destino', Contact.Address);
                Approvers.Add(Approver);
            until Contact.Next() = 0;
    end;

    local procedure RegisterLink(ApprovalEntry: Record "KFA Approval Entry"; Link: JsonObject)
    var
        Contact: Record "KFA Approver Contact";
        RemoteApproval: Record "KFA Remote Approval";
        Json: Codeunit "KFA Json";
        LinkUrl: Text;
    begin
        RemoteApproval.Init();
        RemoteApproval."Relay ID" := CopyStr(Json.GetText(Link, 'id'), 1, MaxStrLen(RemoteApproval."Relay ID"));
        if RemoteApproval."Relay ID" = '' then
            exit;
        RemoteApproval."Approval Entry No." := ApprovalEntry."Entry No.";
        RemoteApproval."User ID" := CopyStr(Json.GetText(Link, 'usuario'), 1, MaxStrLen(RemoteApproval."User ID"));
        RemoteApproval.Channel := ChannelFromCode(Json.GetText(Link, 'canal'));
        RemoteApproval."Sent At" := CurrentDateTime();
        RemoteApproval.Delivered := Json.GetBoolean(Link, 'enviado');
        RemoteApproval."Delivery Error" := CopyStr(Json.GetText(Link, 'error'), 1, MaxStrLen(RemoteApproval."Delivery Error"));
        if RemoteApproval.Channel = RemoteApproval.Channel::Email then begin
            LinkUrl := Json.GetText(Link, 'url'); // no se guarda: es la llave de un solo uso del aprobador
            if Contact.Get(RemoteApproval."User ID", Contact.Channel::Email) then
                if SendEmail(Contact.Address, ApprovalEntry, LinkUrl) then
                    RemoteApproval.Delivered := true
                else
                    RemoteApproval."Delivery Error" := EmailFailedTok;
        end;
        if RemoteApproval.Channel = RemoteApproval.Channel::"KOSMOS Portal" then
            RemoteApproval.Delivered := true;
        RemoteApproval.Insert();
    end;

    local procedure SendEmail(Address: Text; ApprovalEntry: Record "KFA Approval Entry"; LinkUrl: Text): Boolean
    var
        EmailMessage: Codeunit "Email Message";
        Email: Codeunit Email;
        Body: TextBuilder;
        AmountText: Text;
    begin
        if (Address = '') or (LinkUrl = '') then
            exit(false);
        AmountText := Format(Abs(ApprovalEntry.Amount), 0, '<Precision,2:2><Standard Format,0>');
        Body.Append('<p>' + HtmlEncode(ApprovalEntry.Description) + '</p>');
        Body.Append('<p><strong>' + HtmlEncode(AmountText) + '</strong> · ' + HtmlEncode(CompanyName()) + '</p>');
        Body.Append('<p>' + HtmlEncode(StrSubstNo(LevelTok, ApprovalEntry."Level No.", ApprovalEntry."Requested By")) + '</p>');
        Body.Append('<p><a href="' + HtmlEncode(LinkUrl) + '">' + HtmlEncode(ReviewLbl) + '</a></p>');
        Body.Append('<p style="color:#6b7280;font-size:12px">' + HtmlEncode(EmailFooterLbl) + '<br>' + HtmlEncode(GroupLegendTok) + '</p>');
        EmailMessage.Create(Address, StrSubstNo(EmailSubjectTok, CompanyName(), AmountText), Body.ToText(), true);
        exit(Email.Send(EmailMessage));
    end;

    /// <summary>Jala las decisiones del relevo y las aplica con las reglas de Business Central.</summary>
    procedure PullDecisions()
    var
        RemoteApproval: Record "KFA Remote Approval";
        ApprovalEntry: Record "KFA Approval Entry";
        Json: Codeunit "KFA Json";
        TermsMgt: Codeunit "KFA Terms Mgt";
        Response: JsonObject;
        Decisions: JsonArray;
        Decision: JsonToken;
        DecisionObj: JsonObject;
        Applied: JsonArray;
        RelayId: Text;
    begin
        // Sin términos aceptados no se procesa nada (la cola de proyectos lo vuelve a intentar en 5 minutos).
        if not TermsMgt.IsAcceptedByAnyone() then
            exit;
        if not TryGetDecisions(Response) then
            exit;
        if not GetArray(Response, 'decisiones', Decisions) then
            exit;
        foreach Decision in Decisions do begin
            DecisionObj := Decision.AsObject();
            RelayId := Json.GetText(DecisionObj, 'id');
            if not RemoteApproval.Get(CopyStr(RelayId, 1, MaxStrLen(RemoteApproval."Relay ID"))) then
                Applied.Add(RelayId) // no es de esta empresa o ya no existe: sólo se confirma
            else
                if not RemoteApproval."Decision Applied" then begin
                    RemoteApproval."Decision Approve" := Json.GetText(DecisionObj, 'estado') = 'aprobada';
                    RemoteApproval."Decision Comment" := CopyStr(Json.GetText(DecisionObj, 'comentario'), 1, MaxStrLen(RemoteApproval."Decision Comment"));
                    RemoteApproval.Modify();
                    Commit();
                    if ApprovalEntry.Get(RemoteApproval."Approval Entry No.") and (ApprovalEntry.Status <> ApprovalEntry.Status::Pending) then
                        SetResult(RemoteApproval, StrSubstNo(AlreadyDecidedTok, ApprovalEntry.Status))
                    else
                        if Codeunit.Run(Codeunit::"KFA Apply Remote Decision", RemoteApproval) then
                            SetResult(RemoteApproval, StrSubstNo(AppliedTok, RemoteApproval.Channel))
                        else
                            SetResult(RemoteApproval, StrSubstNo(RuleFailedTok, GetLastErrorText()));
                    Commit();
                    Applied.Add(RelayId);
                end else
                    Applied.Add(RelayId);
        end;
        if Applied.Count() > 0 then
            if TryConfirm(Applied) then;
    end;

    local procedure SetResult(var RemoteApproval: Record "KFA Remote Approval"; Result: Text)
    begin
        RemoteApproval.Get(RemoteApproval."Relay ID");
        RemoteApproval."Decision Applied" := true;
        RemoteApproval."Applied Result" := CopyStr(Result, 1, MaxStrLen(RemoteApproval."Applied Result"));
        RemoteApproval.Modify();
    end;

    /// <summary>Si se decidió dentro de Business Central, anula los enlaces pendientes de esa solicitud.</summary>
    procedure CancelFor(ApprovalEntry: Record "KFA Approval Entry")
    var
        RemoteApproval: Record "KFA Remote Approval";
    begin
        RemoteApproval.SetRange("Approval Entry No.", ApprovalEntry."Entry No.");
        RemoteApproval.SetRange("Decision Applied", false);
        if RemoteApproval.IsEmpty() then
            exit;
        if TryCancel(StrSubstNo(ReferenceTok, ApprovalEntry."Entry No.")) then;
    end;

    [TryFunction]
    local procedure TryCreate(Body: JsonObject; var Response: JsonObject)
    var
        ServiceClient: Codeunit "KFA Service Client";
    begin
        Response := ServiceClient.CreateApproval(Body);
    end;

    [TryFunction]
    local procedure TryGetDecisions(var Response: JsonObject)
    var
        ServiceClient: Codeunit "KFA Service Client";
    begin
        Response := ServiceClient.GetDecisions();
    end;

    [TryFunction]
    local procedure TryConfirm(Ids: JsonArray)
    var
        ServiceClient: Codeunit "KFA Service Client";
    begin
        ServiceClient.ConfirmDecisions(Ids);
    end;

    [TryFunction]
    local procedure TryCancel(Reference: Text)
    var
        ServiceClient: Codeunit "KFA Service Client";
    begin
        ServiceClient.CancelApproval(Reference);
    end;

    local procedure GetArray(Obj: JsonObject; KeyName: Text; var Result: JsonArray): Boolean
    var
        Token: JsonToken;
    begin
        if not Obj.Get(KeyName, Token) then
            exit(false);
        if not Token.IsArray() then
            exit(false);
        Result := Token.AsArray();
        exit(true);
    end;

    local procedure HtmlEncode(Value: Text): Text
    begin
        exit(Value.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;'));
    end;

    procedure ChannelCode(Channel: Enum "KFA Approval Channel"): Text
    begin
        case Channel of
            Channel::Email:
                exit('correo');
            Channel::WhatsApp:
                exit('whatsapp');
            Channel::Telegram:
                exit('telegram');
            Channel::Slack:
                exit('slack');
            Channel::"Google Chat":
                exit('googlechat');
            Channel::Teams:
                exit('teams');
            Channel::"KOSMOS Portal":
                exit('portal');
        end;
        exit('');
    end;

    local procedure ChannelFromCode(Code: Text): Enum "KFA Approval Channel"
    begin
        case Code of
            'correo':
                exit(Enum::"KFA Approval Channel"::Email);
            'whatsapp':
                exit(Enum::"KFA Approval Channel"::WhatsApp);
            'telegram':
                exit(Enum::"KFA Approval Channel"::Telegram);
            'slack':
                exit(Enum::"KFA Approval Channel"::Slack);
            'googlechat':
                exit(Enum::"KFA Approval Channel"::"Google Chat");
            'teams':
                exit(Enum::"KFA Approval Channel"::Teams);
            'portal':
                exit(Enum::"KFA Approval Channel"::"KOSMOS Portal");
        end;
        exit(Enum::"KFA Approval Channel"::"Business Central");
    end;
}

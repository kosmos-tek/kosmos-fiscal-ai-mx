/// <summary>
/// Comprobantes de pago que mandan los clientes (transferencia, SPEI, depósito) y llegan al buzón único como PDF o foto.
/// La IA lee importe, fecha, quién paga, la cuenta que recibe, la referencia y las facturas que dice pagar. El asistente
/// encuentra al cliente (RFC, facturas que menciona, correo de quien lo mandó, nombre o un importe que sólo tiene una
/// factura), elige las facturas y la cuenta bancaria (por los últimos dígitos). Al confirmar (o solo, con autonomía ganada)
/// deja el cobro en el diario aplicado a las facturas, sin registrar. Mientras tanto, cobranza no le recuerda esas facturas.
/// El dinero se confirma después con el estado de cuenta.
/// </summary>
codeunit 50533 "KFA Customer Receipt Mgt"
{
    Permissions = tabledata "KFA Mailbox Item" = rimd,
                  tabledata "KFA Agent Task" = rm,
                  tabledata "Cust. Ledger Entry" = r,
                  tabledata "Sales Invoice Header" = r;

    var
        ReceiptKindTok: Label 'CPC', Locked = true;
        SourceTok: Label '%1 %2', Locked = true;
        RulesProviderTok: Label 'Reglas KOSMOS';
        TitleTok: Label 'Cobro de %1 · %2 · %3', Comment = '%1 = cliente, %2 = importe, %3 = fecha';
        ReasonTok: Label '%1 mandó un comprobante de pago por %2 del %3 (referencia %4). %5 %6', Comment = '%1 = quien paga, %2 = importe, %3 = fecha, %4 = referencia, %5 = aplicación, %6 = cuenta bancaria';
        AppliesTok: Label 'Se aplica a %1 del cliente %2 %3 (%4).', Comment = '%1 = facturas, %2 = cliente, %3 = nombre, %4 = evidencia';
        LeftoverTok: Label 'Quedan %1 a cuenta.', Comment = '%1 = importe';
        OnAccountTok: Label 'Queda a cuenta del cliente %1 %2: no encontré facturas que cuadren.', Comment = '%1 = cliente, %2 = nombre';
        UnknownPayerTok: Label 'No sé de qué cliente es (RFC %1).', Comment = '%1 = RFC';
        BankTok: Label 'Llegó a la cuenta bancaria %1.', Comment = '%1 = cuenta';
        NoBankTok: Label 'No sé a qué cuenta bancaria llegó.';
        MentionedEvidenceTok: Label 'el comprobante las menciona';
        AmountEvidenceTok: Label 'mismo importe';
        AllEvidenceTok: Label 'junta todas sus facturas abiertas';
        InstructionEvidenceTok: Label 'por tu instrucción';
        AIDoubtTok: Label 'Se leyó con IA: revisa importe, fecha y facturas contra el comprobante. El dinero se confirma con el estado de cuenta.';
        WarningsTok: Label 'Dudas de lectura: %1', Comment = '%1 = advertencias';
        AmountOnlyDoubtTok: Label 'El comprobante no dice qué paga: se eligió la factura %1 porque coincide el importe.', Comment = '%1 = factura';
        SeveralDoubtTok: Label 'El comprobante no dice qué paga: el importe cuadra juntando las %1 facturas abiertas del cliente.', Comment = '%1 = cuántas';
        DifferenceDoubtTok: Label 'Las facturas que menciona deben %1 y el pago es de %2: revisa la diferencia antes de confirmar.', Comment = '%1 = saldo, %2 = pago';
        OnAccountDoubtTok: Label 'Ninguna factura cuadra con el pago: al confirmar queda a cuenta del cliente. Si sabes cuál paga, díselo al asistente con «Dar instrucción» (número de factura).';
        UnknownCustomerDoubtTok: Label 'Dile al asistente de qué cliente es con «Dar instrucción»: número o RFC del cliente, o número de una de sus facturas.';
        NoBankDoubtTok: Label 'Dile al asistente a qué cuenta bancaria llegó con «Dar instrucción» (código de la cuenta bancaria).';
        InstructionDoubtTok: Label 'Propuesta con tu instrucción: confírmala para dejar el cobro en el diario.';
        NotUnderstoodTok: Label 'No encontré a qué se refiere «%1». Escribe el número o RFC del cliente, el número de una factura abierta o el código de la cuenta bancaria.', Comment = '%1 = instrucción';
        CustomerBlockedTok: Label 'El cliente %1 está bloqueado.', Comment = '%1 = cliente';
        BankBlockedTok: Label 'La cuenta bancaria %1 está bloqueada.', Comment = '%1 = cuenta';
        NoAmountTok: Label 'Se leyó como comprobante de pago pero no trae importe: revísalo y, si es un cobro, captúralo a mano.';
        DuplicateTok: Label 'Ya había llegado este comprobante (folio %1 del buzón).', Comment = '%1 = folio';
        CapturedTok: Label 'El cobro con referencia %1 ya está en Business Central (%2).', Comment = '%1 = referencia, %2 = documento';
        WaitingTok: Label 'En la Bandeja KOSMOS AI: %1', Comment = '%1 = motivo';
        ReadyTok: Label 'Cobro en el diario %1 / %2, documento %3, sin registrar: revísalo, regístralo y concilia con el estado de cuenta.', Comment = '%1 = libro, %2 = sección, %3 = documento';
        RevertedTok: Label 'Revertido en el muestreo: se quitó del diario el documento %1. %2', Comment = '%1 = documento, %2 = nota';
        PostedCannotRevertTok: Label 'El cobro %1 ya no está en el diario (¿ya se registró?): revisa en Business Central.', Comment = '%1 = documento';
        DescriptionTok: Label 'Cobro %1 · buzón %2', Comment = '%1 = quien paga, %2 = folio';
        DocumentHintTok: Label 'KFAC%1', Locked = true;
        JournalTok: Label 'diario %1', Comment = '%1 = documento';
        ItemMissingErr: Label 'Ya no existe el documento %1 del buzón único.', Comment = '%1 = folio';
        NoCustomerErr: Label 'Todavía no sé de qué cliente es el comprobante %1 del buzón. Dímelo con «Dar instrucción» (número o RFC del cliente).', Comment = '%1 = folio';
        NoBankErr: Label 'Todavía no sé a qué cuenta bancaria llegó el pago del comprobante %1 del buzón. Dímelo con «Dar instrucción» (código de la cuenta bancaria).', Comment = '%1 = folio';
        NoAmountErr: Label 'El comprobante %1 del buzón no trae importe. Revísalo y captura el cobro a mano.', Comment = '%1 = folio';
        LettersTok: Label 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789', Locked = true;
        DigitsTok: Label '0123456789', Locked = true;
        SeparatorTok: Label ', ', Locked = true;
        ReadConfidence: Decimal;
        ReadWarnings: Text;

    /// <summary>Recibe lo que leyó la IA de un comprobante de pago y prepara el cobro.</summary>
    procedure Process(var MailboxItem: Record "KFA Mailbox Item"; Payment: JsonObject; Confidence: Decimal; Warnings: Text)
    var
        Json: Codeunit "KFA Json";
        Reference: Text;
        Currency: Text;
    begin
        MailboxItem.Kind := MailboxItem.Kind::"Customer Payment Receipt";
        MailboxItem."Read By AI" := true;
        MailboxItem."Document Type" := '';
        MailboxItem."Document Date" := Json.GetDate(Payment, 'fecha');
        MailboxItem.Total := Json.GetDecimal(Payment, 'importe');
        Currency := UpperCase(Json.GetText(Payment, 'moneda'));
        if not (Currency in ['', 'MXN']) then
            MailboxItem."Currency Code" := CopyStr(Currency, 1, MaxStrLen(MailboxItem."Currency Code"));
        MailboxItem."Issuer Name" := CopyStr(Json.GetText(Payment, 'nombre_ordenante'), 1, MaxStrLen(MailboxItem."Issuer Name"));
        MailboxItem."Issuer RFC" := CopyStr(UpperCase(DelChr(Json.GetText(Payment, 'rfc_ordenante'), '=', ' -.')), 1, MaxStrLen(MailboxItem."Issuer RFC"));
        Reference := Json.GetText(Payment, 'clave_rastreo').Trim();
        if Reference = '' then
            Reference := Json.GetText(Payment, 'referencia').Trim();
        MailboxItem."Payment Reference" := CopyStr(Reference, 1, MaxStrLen(MailboxItem."Payment Reference"));
        MailboxItem."Mentioned References" := CopyStr(AddItem(JoinTexts(Payment, 'facturas'), Json.GetText(Payment, 'concepto').Trim()), 1, MaxStrLen(MailboxItem."Mentioned References"));
        MailboxItem."Bank Account No." := FindBankAccount(Json.GetText(Payment, 'cuenta_beneficiario'));
        MailboxItem."Customer No." := '';
        MailboxItem."Applies-to Invoices" := '';
        MailboxItem.Modify();
        ReadConfidence := Confidence;
        ReadWarnings := Warnings;
        Match(MailboxItem);
    end;

    /// <summary>«Procesar de nuevo»: se vuelve a buscar al cliente y las facturas sin leer otra vez el archivo.</summary>
    procedure Rematch(var MailboxItem: Record "KFA Mailbox Item"; Note: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if FindOpenTask(MailboxItem, AgentTask) then
            AgentMgt.Stop(AgentTask, Note);
        MailboxItem."Customer No." := '';
        MailboxItem."Applies-to Invoices" := '';
        MailboxItem.Modify();
        ReadConfidence := 70;
        ReadWarnings := '';
        Match(MailboxItem);
    end;

    /// <summary>¿El cliente ya mandó el comprobante de pago de esta factura? Entonces no se le recuerda.</summary>
    procedure PaymentAnnounced(CustomerNo: Code[20]; InvoiceNo: Code[20]): Boolean
    var
        MailboxItem: Record "KFA Mailbox Item";
    begin
        if (CustomerNo = '') or (InvoiceNo = '') then
            exit(false);
        MailboxItem.SetRange(Kind, MailboxItem.Kind::"Customer Payment Receipt");
        MailboxItem.SetRange("Customer No.", CustomerNo);
        MailboxItem.SetFilter(Status, '%1|%2', MailboxItem.Status::Processed, MailboxItem.Status::"Needs Attention");
        // «Recibido el» es la hora real de llegada: se compara con la fecha de hoy, no con la fecha de trabajo.
        MailboxItem.SetFilter("Received At", '>=%1', CreateDateTime(Today() - 30, 0T));
        MailboxItem.SetLoadFields("Applies-to Invoices");
        if MailboxItem.FindSet() then
            repeat
                if StrPos(SeparatorTok + MailboxItem."Applies-to Invoices" + SeparatorTok, SeparatorTok + InvoiceNo + SeparatorTok) > 0 then
                    exit(true);
            until MailboxItem.Next() = 0;
        exit(false);
    end;

    local procedure Match(var MailboxItem: Record "KFA Mailbox Item")
    var
        Customer: Record Customer;
        Collections: Codeunit "KFA Collections Mgt";
        CapturedAs: Text;
        Evidence: Text;
        Reason: Text;
        Doubt: Text;
        Confidence: Decimal;
    begin
        if IsDuplicate(MailboxItem) then
            exit;
        if MailboxItem.Total <= 0 then begin
            SetResult(MailboxItem, MailboxItem.Status::"Needs Attention", NoAmountTok);
            exit;
        end;
        if MailboxItem."Customer No." = '' then
            FindCustomer(MailboxItem);
        if MailboxItem."Customer No." <> '' then
            if AlreadyCaptured(MailboxItem, CapturedAs) then begin
                SetResult(MailboxItem, MailboxItem.Status::Duplicate, StrSubstNo(CapturedTok, MailboxItem."Payment Reference", CapturedAs));
                exit;
            end;

        if MailboxItem."Customer No." = '' then begin
            Reason := StrSubstNo(ReasonTok, Payer(MailboxItem), Collections.Money(MailboxItem.Total), Collections.MxDate(MailboxItem."Document Date"),
                MailboxItem."Payment Reference", StrSubstNo(UnknownPayerTok, MailboxItem."Issuer RFC"), BankText(MailboxItem));
            CreateTask(MailboxItem, Reason, 0, UnknownCustomerDoubtTok);
            exit;
        end;

        ChooseInvoices(MailboxItem, Confidence, Doubt, Evidence);
        Customer.Get(MailboxItem."Customer No.");
        Reason := StrSubstNo(ReasonTok, Payer(MailboxItem), Collections.Money(MailboxItem.Total), Collections.MxDate(MailboxItem."Document Date"),
            MailboxItem."Payment Reference", ApplicationText(MailboxItem, Customer, Evidence), BankText(MailboxItem));
        CreateTask(MailboxItem, Reason, Confidence, Doubt);
    end;

    /// <summary>Quién es el cliente: RFC, facturas que menciona, correo de quien lo mandó, nombre o un importe que sólo tiene una factura.</summary>
    local procedure FindCustomer(var MailboxItem: Record "KFA Mailbox Item")
    var
        Customer: Record Customer;
        Invoice: Record "Cust. Ledger Entry";
        Collections: Codeunit "KFA Collections Mgt";
        Email: Text;
        Found: Code[20];
    begin
        if Collections.FindCustomerByRfc(MailboxItem."Issuer RFC", Customer) then begin
            MailboxItem."Customer No." := Customer."No.";
            exit;
        end;
        if MentionedCustomer(MailboxItem, Found) then begin
            MailboxItem."Customer No." := Found;
            exit;
        end;
        Email := SenderAddress(MailboxItem.Sender);
        if Email <> '' then begin
            Customer.Reset();
            Customer.SetFilter("E-Mail", '@*%1*', CopyStr(Email, 1, MaxStrLen(Customer."E-Mail")));
            if Customer.Count() = 1 then begin
                Customer.FindFirst();
                MailboxItem."Customer No." := Customer."No.";
                exit;
            end;
        end;
        if MailboxItem."Issuer Name" <> '' then begin
            Customer.Reset();
            Customer.SetFilter(Name, '@%1', CopyStr(MailboxItem."Issuer Name", 1, MaxStrLen(Customer.Name)));
            if Customer.Count() = 1 then begin
                Customer.FindFirst();
                MailboxItem."Customer No." := Customer."No.";
                exit;
            end;
        end;
        OpenInvoices('', Invoice);
        if Invoice.FindSet() then
            repeat
                if SameAmount(Invoice."Remaining Amount", MailboxItem.Total) then begin
                    if (Found <> '') and (Found <> Invoice."Customer No.") then
                        exit;
                    Found := Invoice."Customer No.";
                end;
            until Invoice.Next() = 0;
        MailboxItem."Customer No." := Found;
    end;

    local procedure MentionedCustomer(MailboxItem: Record "KFA Mailbox Item"; var CustomerNo: Code[20]): Boolean
    var
        Invoice: Record "Cust. Ledger Entry";
        Mentioned: Text;
    begin
        Mentioned := Compact(MailboxItem."Mentioned References");
        if Mentioned = '' then
            exit(false);
        OpenInvoices('', Invoice);
        if Invoice.FindSet() then
            repeat
                if MentionsInvoice(Mentioned, Invoice."Document No.") then begin
                    if (CustomerNo <> '') and (CustomerNo <> Invoice."Customer No.") then begin
                        CustomerNo := '';
                        exit(false);
                    end;
                    CustomerNo := Invoice."Customer No.";
                end;
            until Invoice.Next() = 0;
        exit(CustomerNo <> '');
    end;

    /// <summary>
    /// Qué facturas paga: las que menciona; si no menciona ninguna, la única con el mismo importe; si no, todas las
    /// abiertas cuando suman el pago. Si nada cuadra, queda a cuenta.
    /// </summary>
    local procedure ChooseInvoices(var MailboxItem: Record "KFA Mailbox Item"; var Confidence: Decimal; var Doubt: Text; var Evidence: Text)
    var
        Invoice: Record "Cust. Ledger Entry";
        Collections: Codeunit "KFA Collections Mgt";
        Mentioned: Text;
        MentionedList: Text;
        AllList: Text;
        SameList: Text;
        MentionedAmount: Decimal;
        AllAmount: Decimal;
        SameCount: Integer;
        AllCount: Integer;
    begin
        if MailboxItem."Applies-to Invoices" <> '' then begin
            Confidence := 90;
            Evidence := InstructionEvidenceTok;
            Doubt := InstructionDoubtTok;
            exit;
        end;
        Mentioned := Compact(MailboxItem."Mentioned References");
        OpenInvoices(MailboxItem."Customer No.", Invoice);
        if Invoice.FindSet() then
            repeat
                AllList := AddItem(AllList, Invoice."Document No.");
                AllAmount += Invoice."Remaining Amount";
                AllCount += 1;
                if MentionsInvoice(Mentioned, Invoice."Document No.") then begin
                    MentionedList := AddItem(MentionedList, Invoice."Document No.");
                    MentionedAmount += Invoice."Remaining Amount";
                end;
                if SameAmount(Invoice."Remaining Amount", MailboxItem.Total) then begin
                    SameList := Invoice."Document No.";
                    SameCount += 1;
                end;
            until Invoice.Next() = 0;

        case true of
            (MentionedList <> '') and SameAmount(MentionedAmount, MailboxItem.Total):
                begin
                    SetApplies(MailboxItem, MentionedList);
                    Confidence := 95;
                    Evidence := MentionedEvidenceTok;
                end;
            MentionedList <> '':
                begin
                    SetApplies(MailboxItem, MentionedList);
                    Confidence := 60;
                    Evidence := MentionedEvidenceTok;
                    Doubt := StrSubstNo(DifferenceDoubtTok, Collections.Money(MentionedAmount), Collections.Money(MailboxItem.Total));
                end;
            SameCount = 1:
                begin
                    SetApplies(MailboxItem, SameList);
                    Confidence := 85;
                    Evidence := AmountEvidenceTok;
                    Doubt := StrSubstNo(AmountOnlyDoubtTok, SameList);
                end;
            (AllCount > 1) and SameAmount(AllAmount, MailboxItem.Total):
                begin
                    SetApplies(MailboxItem, AllList);
                    Confidence := 75;
                    Evidence := AllEvidenceTok;
                    Doubt := StrSubstNo(SeveralDoubtTok, AllCount);
                end;
            else begin
                SetApplies(MailboxItem, '');
                Confidence := 50;
                Doubt := OnAccountDoubtTok;
            end;
        end;
    end;

    local procedure SetApplies(var MailboxItem: Record "KFA Mailbox Item"; Invoices: Text)
    begin
        MailboxItem."Applies-to Invoices" := CopyStr(Invoices, 1, MaxStrLen(MailboxItem."Applies-to Invoices"));
        MailboxItem.Modify();
    end;

    /// <summary>Cuánto va a cada factura (en orden, hasta su saldo) y cuánto sobra a cuenta, con los saldos de hoy.</summary>
    local procedure BuildApplications(MailboxItem: Record "KFA Mailbox Item"; var Applications: Dictionary of [Code[20], Decimal]; var OnAccount: Decimal)
    var
        Invoice: Record "Cust. Ledger Entry";
        InvoiceNo: Text;
        Left: Decimal;
        Applied: Decimal;
    begin
        Clear(Applications);
        Left := MailboxItem.Total;
        if MailboxItem."Applies-to Invoices" <> '' then
            foreach InvoiceNo in MailboxItem."Applies-to Invoices".Split(SeparatorTok) do
                if Left > 0 then begin
                    OpenInvoices(MailboxItem."Customer No.", Invoice);
                    Invoice.SetRange("Document No.", CopyStr(InvoiceNo, 1, MaxStrLen(Invoice."Document No.")));
                    if Invoice.FindFirst() then
                        if not Applications.ContainsKey(Invoice."Document No.") then begin
                            Applied := Invoice."Remaining Amount";
                            if Applied > Left then
                                Applied := Left;
                            Applications.Add(Invoice."Document No.", Applied);
                            Left -= Applied;
                        end;
                end;
        OnAccount := Left;
    end;

    local procedure ApplicationText(MailboxItem: Record "KFA Mailbox Item"; Customer: Record Customer; Evidence: Text): Text
    var
        Collections: Codeunit "KFA Collections Mgt";
        Applications: Dictionary of [Code[20], Decimal];
        OnAccount: Decimal;
        Result: Text;
    begin
        BuildApplications(MailboxItem, Applications, OnAccount);
        if Applications.Count() = 0 then
            exit(StrSubstNo(OnAccountTok, Customer."No.", Customer.Name));
        Result := StrSubstNo(AppliesTok, MailboxItem."Applies-to Invoices", Customer."No.", Customer.Name, Evidence);
        if OnAccount > 0 then
            Result += ' ' + StrSubstNo(LeftoverTok, Collections.Money(OnAccount));
        exit(Result);
    end;

    local procedure CreateTask(var MailboxItem: Record "KFA Mailbox Item"; Reason: Text; Confidence: Decimal; Doubt: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Problems: List of [Text];
    begin
        // Lo leído con IA lleva duda salvo que todo cuadre: el comprobante menciona las facturas, la IA está segura y no tuvo dudas.
        if not ((Confidence >= 95) and (ReadConfidence >= 90) and (ReadWarnings = '')) then
            Doubt := AddSentence(AIDoubtTok, Doubt);
        if ReadWarnings <> '' then
            Doubt := AddSentence(Doubt, StrSubstNo(WarningsTok, ReadWarnings));
        if (ReadConfidence > 0) and (Confidence > ReadConfidence) then
            Confidence := ReadConfidence;
        if MailboxItem."Bank Account No." = '' then
            Doubt := AddSentence(Doubt, NoBankDoubtTok);

        AgentTask.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::Collections, Title(MailboxItem), Source(MailboxItem), MailboxItem.Total,
            Confidence, Reason, RulesProviderTok, ''));
        AgentTask."Due Date" := WorkDate();
        AgentTask.Modify();
        SetResult(MailboxItem, MailboxItem.Status::"Needs Attention", StrSubstNo(WaitingTok, Reason));
        if (MailboxItem."Customer No." = '') or (MailboxItem."Bank Account No." = '') then begin
            AgentMgt.SendToPerson(AgentTask, Doubt);
            exit;
        end;
        CheckBlocked(MailboxItem, Problems);
        if AgentMgt.Route(AgentTask, Problems, Doubt) then
            AgentMgt.MarkDoneAutomatically(AgentTask, CreateReceipt(MailboxItem));
    end;

    local procedure CheckBlocked(MailboxItem: Record "KFA Mailbox Item"; var Problems: List of [Text])
    var
        Customer: Record Customer;
        BankAccount: Record "Bank Account";
    begin
        if Customer.Get(MailboxItem."Customer No.") then
            if Customer.Blocked = Customer.Blocked::All then
                Problems.Add(StrSubstNo(CustomerBlockedTok, Customer."No."));
        if BankAccount.Get(MailboxItem."Bank Account No.") then
            if BankAccount.Blocked then
                Problems.Add(StrSubstNo(BankBlockedTok, BankAccount."No."));
    end;

    /// <summary>Deja el cobro en el diario aplicado a las facturas (nunca lo registra). Devuelve el documento.</summary>
    procedure CreateReceipt(var MailboxItem: Record "KFA Mailbox Item"): Code[20]
    var
        Setup: Record "KFA Setup";
        JournalBuilder: Codeunit "KFA Journal Builder";
        Applications: Dictionary of [Code[20], Decimal];
        OnAccount: Decimal;
        DocumentNo: Code[20];
    begin
        if MailboxItem."Customer No." = '' then
            Error(NoCustomerErr, MailboxItem."Entry No.");
        if MailboxItem."Bank Account No." = '' then
            Error(NoBankErr, MailboxItem."Entry No.");
        if MailboxItem.Total <= 0 then
            Error(NoAmountErr, MailboxItem."Entry No.");
        BuildApplications(MailboxItem, Applications, OnAccount);
        DocumentNo := JournalBuilder.CreateCustomerReceipt(MailboxItem."Customer No.", MailboxItem."Bank Account No.", MailboxItem."Document Date",
            MailboxItem."Currency Code", Applications, OnAccount, MailboxItem."Payment Reference",
            StrSubstNo(DescriptionTok, Payer(MailboxItem), MailboxItem."Entry No."),
            CopyStr(StrSubstNo(DocumentHintTok, Format(MailboxItem."Entry No.", 0, 9)), 1, 20));
        Setup.GetRecordOnce();
        MailboxItem."Journal Document No." := DocumentNo;
        SetResult(MailboxItem, MailboxItem.Status::Processed, StrSubstNo(ReadyTok, Setup."Journal Template Name", Setup."Journal Batch Name", DocumentNo));
        exit(DocumentNo);
    end;

    /// <summary>La persona confirmó: el cobro queda en el diario.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnExecuteTask', '', false, false)]
    local procedure ExecuteTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        MailboxItem: Record "KFA Mailbox Item";
    begin
        if not FindItem(AgentTask, MailboxItem) then
            exit;
        Handled := true;
        if MailboxItem."Journal Document No." <> '' then
            exit;
        AgentTask."Result Reference" := CreateReceipt(MailboxItem);
        AgentTask.Modify();
    end;

    /// <summary>El muestreo marcó como incorrecto un cobro que el asistente capturó solo: se quita del diario si no se registró.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnRevertTask', '', false, false)]
    local procedure RevertTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        MailboxItem: Record "KFA Mailbox Item";
        JournalBuilder: Codeunit "KFA Journal Builder";
    begin
        if not FindItem(AgentTask, MailboxItem) then
            exit;
        if MailboxItem."Journal Document No." = '' then
            exit;
        if not JournalBuilder.RemoveCustomerReceipt(MailboxItem."Customer No.", MailboxItem."Journal Document No.") then begin
            SetResult(MailboxItem, MailboxItem.Status::"Needs Attention", StrSubstNo(PostedCannotRevertTok, MailboxItem."Journal Document No."));
            exit;
        end;
        SetResult(MailboxItem, MailboxItem.Status::"Needs Attention", StrSubstNo(RevertedTok, MailboxItem."Journal Document No.", AgentTask.Feedback));
        MailboxItem."Journal Document No." := '';
        MailboxItem.Modify();
        Handled := true;
    end;

    /// <summary>La persona dice de qué cliente es, qué factura paga o a qué cuenta bancaria llegó.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnInstructionGiven', '', false, false)]
    local procedure InstructionGiven(var AgentTask: Record "KFA Agent Task"; Instruction: Text)
    var
        MailboxItem: Record "KFA Mailbox Item";
        Customer: Record Customer;
        AgentMgt: Codeunit "KFA Agent Mgt";
        Collections: Codeunit "KFA Collections Mgt";
        Problems: List of [Text];
        Evidence: Text;
        Reason: Text;
        Doubt: Text;
        Confidence: Decimal;
    begin
        if not FindItem(AgentTask, MailboxItem) then
            exit;
        if MailboxItem."Journal Document No." <> '' then
            exit;
        if not ApplyInstruction(MailboxItem, Instruction) then begin
            AgentMgt.SendToPerson(AgentTask, StrSubstNo(NotUnderstoodTok, Instruction));
            exit;
        end;
        if MailboxItem."Customer No." = '' then begin
            AgentMgt.SendToPerson(AgentTask, UnknownCustomerDoubtTok);
            exit;
        end;
        ChooseInvoices(MailboxItem, Confidence, Doubt, Evidence);
        Customer.Get(MailboxItem."Customer No.");
        Reason := StrSubstNo(ReasonTok, Payer(MailboxItem), Collections.Money(MailboxItem.Total), Collections.MxDate(MailboxItem."Document Date"),
            MailboxItem."Payment Reference", ApplicationText(MailboxItem, Customer, Evidence), BankText(MailboxItem));
        SetResult(MailboxItem, MailboxItem.Status::"Needs Attention", StrSubstNo(WaitingTok, Reason));
        AgentTask.Reasoning := CopyStr(Reason, 1, MaxStrLen(AgentTask.Reasoning));
        AgentTask.Title := CopyStr(Title(MailboxItem), 1, MaxStrLen(AgentTask.Title));
        AgentTask.Modify();
        if MailboxItem."Bank Account No." = '' then begin
            AgentMgt.SendToPerson(AgentTask, NoBankDoubtTok);
            exit;
        end;
        CheckBlocked(MailboxItem, Problems);
        AgentMgt.Route(AgentTask, Problems, InstructionDoubtTok);
    end;

    local procedure ApplyInstruction(var MailboxItem: Record "KFA Mailbox Item"; Instruction: Text): Boolean
    var
        Customer: Record Customer;
        BankAccount: Record "Bank Account";
        Invoice: Record "Cust. Ledger Entry";
        Collections: Codeunit "KFA Collections Mgt";
        Words: List of [Text];
        Word: Text;
        Token: Text;
        Found: Boolean;
    begin
        Words := UpperCase(ConvertStr(Instruction, ',;:()«»"', '        ')).Split(' ');
        foreach Word in Words do begin
            Token := DelChr(Word.Trim(), '>', '.');
            if (StrLen(Token) >= 2) and (StrLen(Token) <= 20) then begin
                if Customer.Get(CopyStr(Token, 1, MaxStrLen(Customer."No."))) or Collections.FindCustomerByRfc(Token, Customer) then begin
                    if MailboxItem."Customer No." <> Customer."No." then
                        MailboxItem."Applies-to Invoices" := '';
                    MailboxItem."Customer No." := Customer."No.";
                    Found := true;
                end else
                    if BankAccount.Get(CopyStr(Token, 1, MaxStrLen(BankAccount."No."))) then begin
                        MailboxItem."Bank Account No." := BankAccount."No.";
                        Found := true;
                    end else begin
                        OpenInvoices(MailboxItem."Customer No.", Invoice);
                        Invoice.SetRange("Document No.", CopyStr(Token, 1, MaxStrLen(Invoice."Document No.")));
                        if Invoice.FindFirst() then begin
                            MailboxItem."Customer No." := Invoice."Customer No.";
                            MailboxItem."Applies-to Invoices" := CopyStr(AddItem(MailboxItem."Applies-to Invoices", Invoice."Document No."), 1, MaxStrLen(MailboxItem."Applies-to Invoices"));
                            Found := true;
                        end;
                    end;
                Customer.Reset();
            end;
        end;
        if Found then
            MailboxItem.Modify();
        exit(Found);
    end;

    // ───────────── Utilerías ─────────────

    local procedure IsDuplicate(var MailboxItem: Record "KFA Mailbox Item"): Boolean
    var
        Earlier: Record "KFA Mailbox Item";
    begin
        Earlier.SetRange(Kind, Earlier.Kind::"Customer Payment Receipt");
        Earlier.SetFilter("Entry No.", '<>%1', MailboxItem."Entry No.");
        Earlier.SetFilter(Status, '%1|%2', Earlier.Status::Processed, Earlier.Status::"Needs Attention");
        Earlier.SetRange(Total, MailboxItem.Total);
        if MailboxItem."Payment Reference" <> '' then
            Earlier.SetRange("Payment Reference", MailboxItem."Payment Reference")
        else begin
            if (MailboxItem."Document Date" = 0D) or (MailboxItem."Issuer Name" = '') then
                exit(false);
            Earlier.SetRange("Document Date", MailboxItem."Document Date");
            Earlier.SetRange("Issuer Name", MailboxItem."Issuer Name");
        end;
        if not Earlier.FindFirst() then
            exit(false);
        MailboxItem."Customer No." := Earlier."Customer No.";
        SetResult(MailboxItem, MailboxItem.Status::Duplicate, StrSubstNo(DuplicateTok, Earlier."Entry No."));
        exit(true);
    end;

    /// <summary>Ya está capturado: un cobro registrado o un renglón de diario del cliente con la misma referencia.</summary>
    local procedure AlreadyCaptured(MailboxItem: Record "KFA Mailbox Item"; var CapturedAs: Text): Boolean
    var
        Payment: Record "Cust. Ledger Entry";
        GenJournalLine: Record "Gen. Journal Line";
    begin
        if MailboxItem."Payment Reference" = '' then
            exit(false);
        Payment.SetRange("Customer No.", MailboxItem."Customer No.");
        Payment.SetRange("Document Type", Payment."Document Type"::Payment);
        Payment.SetRange("External Document No.", CopyStr(MailboxItem."Payment Reference", 1, MaxStrLen(Payment."External Document No.")));
        if Payment.FindFirst() then begin
            CapturedAs := Payment."Document No.";
            exit(true);
        end;
        GenJournalLine.SetRange("Account Type", GenJournalLine."Account Type"::Customer);
        GenJournalLine.SetRange("Account No.", MailboxItem."Customer No.");
        GenJournalLine.SetRange("External Document No.", CopyStr(MailboxItem."Payment Reference", 1, MaxStrLen(GenJournalLine."External Document No.")));
        if GenJournalLine.FindFirst() then begin
            CapturedAs := StrSubstNo(JournalTok, GenJournalLine."Document No.");
            exit(true);
        end;
        exit(false);
    end;

    /// <summary>
    /// La cuenta que recibió el pago por sus últimos cuatro dígitos (número de cuenta, CLABE o IBAN). Si la empresa tiene
    /// una sola cuenta bancaria activa y el comprobante no dice cuál, es ésa.
    /// </summary>
    local procedure FindBankAccount(AccountText: Text): Code[20]
    var
        BankAccount: Record "Bank Account";
        Digits: Text;
        Found: Code[20];
        Matches: Integer;
    begin
        BankAccount.SetRange(Blocked, false);
        Digits := DelChr(AccountText, '=', DelChr(AccountText, '=', DigitsTok));
        if StrLen(Digits) < 4 then begin
            if BankAccount.Count() = 1 then begin
                BankAccount.FindFirst();
                exit(BankAccount."No.");
            end;
            exit('');
        end;
        Digits := CopyStr(Digits, StrLen(Digits) - 3);
        if BankAccount.FindSet() then
            repeat
                if OnlyDigits(BankAccount."Bank Account No.").EndsWith(Digits) or OnlyDigits(BankAccount.IBAN).EndsWith(Digits) then begin
                    Found := BankAccount."No.";
                    Matches += 1;
                end;
            until BankAccount.Next() = 0;
        if Matches = 1 then
            exit(Found);
        exit('');
    end;

    local procedure OnlyDigits(Value: Text): Text
    begin
        exit(DelChr(Value, '=', DelChr(Value, '=', DigitsTok)));
    end;

    local procedure OpenInvoices(CustomerNo: Code[20]; var Invoice: Record "Cust. Ledger Entry")
    begin
        Invoice.Reset();
        Invoice.SetCurrentKey("Customer No.", Open, Positive, "Due Date");
        if CustomerNo <> '' then
            Invoice.SetRange("Customer No.", CustomerNo);
        Invoice.SetRange(Open, true);
        Invoice.SetRange("Document Type", Invoice."Document Type"::Invoice);
        Invoice.SetAutoCalcFields("Remaining Amount");
    end;

    /// <summary>El comprobante menciona la factura por su número o por su UUID (sólo se busca el UUID si cabe uno).</summary>
    local procedure MentionsInvoice(CompactText: Text; DocumentNo: Code[20]): Boolean
    begin
        if Mentions(CompactText, DocumentNo) then
            exit(true);
        if StrLen(CompactText) < 32 then
            exit(false);
        exit(Mentions(CompactText, InvoiceUuid(DocumentNo)));
    end;

    local procedure InvoiceUuid(DocumentNo: Code[20]): Text
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
    begin
        SalesInvoiceHeader.SetLoadFields("Fiscal Invoice Number PAC");
        if SalesInvoiceHeader.Get(DocumentNo) then
            exit(SalesInvoiceHeader."Fiscal Invoice Number PAC");
        exit('');
    end;

    local procedure SameAmount(Amount: Decimal; Paid: Decimal): Boolean
    var
        Setup: Record "KFA Setup";
    begin
        Setup.GetRecordOnce();
        exit(Abs(Amount - Paid) <= Setup."AP Amount Tolerance");
    end;

    local procedure SenderAddress(Sender: Text): Text
    var
        Start: Integer;
        Finish: Integer;
    begin
        Start := StrPos(Sender, '<');
        Finish := StrPos(Sender, '>');
        if (Start > 0) and (Finish > Start) then
            Sender := CopyStr(Sender, Start + 1, Finish - Start - 1);
        Sender := LowerCase(Sender.Trim());
        if StrPos(Sender, '@') < 2 then
            exit('');
        exit(Sender);
    end;

    local procedure Payer(MailboxItem: Record "KFA Mailbox Item"): Text
    var
        Customer: Record Customer;
    begin
        if MailboxItem."Issuer Name" <> '' then
            exit(MailboxItem."Issuer Name");
        if Customer.Get(MailboxItem."Customer No.") then
            exit(Customer.Name);
        exit(MailboxItem.Sender);
    end;

    local procedure Title(MailboxItem: Record "KFA Mailbox Item"): Text
    var
        Customer: Record Customer;
        Collections: Codeunit "KFA Collections Mgt";
        Name: Text;
    begin
        Name := Payer(MailboxItem);
        if Customer.Get(MailboxItem."Customer No.") then
            Name := Customer.Name;
        exit(StrSubstNo(TitleTok, Name, Collections.Money(MailboxItem.Total), Collections.MxDate(MailboxItem."Document Date")));
    end;

    local procedure BankText(MailboxItem: Record "KFA Mailbox Item"): Text
    begin
        if MailboxItem."Bank Account No." = '' then
            exit(NoBankTok);
        exit(StrSubstNo(BankTok, MailboxItem."Bank Account No."));
    end;

    local procedure SetResult(var MailboxItem: Record "KFA Mailbox Item"; NewStatus: Enum "KFA Mailbox Status"; Note: Text)
    begin
        MailboxItem.Kind := MailboxItem.Kind::"Customer Payment Receipt";
        MailboxItem.Status := NewStatus;
        MailboxItem.Note := CopyStr(Note, 1, MaxStrLen(MailboxItem.Note));
        MailboxItem.Modify();
    end;

    local procedure FindOpenTask(MailboxItem: Record "KFA Mailbox Item"; var AgentTask: Record "KFA Agent Task"): Boolean
    begin
        AgentTask.Reset();
        AgentTask.SetRange("Source Reference", CopyStr(Source(MailboxItem), 1, MaxStrLen(AgentTask."Source Reference")));
        AgentTask.SetFilter(Status, '%1|%2', AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval");
        exit(AgentTask.FindLast());
    end;

    /// <summary>Lee «CPC 12». Devuelve false si la tarea no es de un comprobante de pago.</summary>
    local procedure FindItem(AgentTask: Record "KFA Agent Task"; var MailboxItem: Record "KFA Mailbox Item"): Boolean
    var
        Reference: Text;
        EntryNo: Integer;
    begin
        Reference := AgentTask."Source Reference";
        if not Reference.StartsWith(ReceiptKindTok + ' ') then
            exit(false);
        if not Evaluate(EntryNo, CopyStr(Reference, StrLen(ReceiptKindTok) + 2)) then
            exit(false);
        if not MailboxItem.Get(EntryNo) then
            Error(ItemMissingErr, EntryNo);
        exit(true);
    end;

    local procedure Source(MailboxItem: Record "KFA Mailbox Item"): Text
    begin
        exit(StrSubstNo(SourceTok, ReceiptKindTok, Format(MailboxItem."Entry No.", 0, 9)));
    end;

    local procedure JoinTexts(JObject: JsonObject; KeyName: Text): Text
    var
        Json: Codeunit "KFA Json";
        Values: JsonArray;
        Value: JsonToken;
        Result: Text;
    begin
        if not Json.GetArray(JObject, KeyName, Values) then
            exit('');
        foreach Value in Values do
            if Value.IsValue() then
                if not Value.AsValue().IsNull() then
                    Result := AddItem(Result, Value.AsValue().AsText().Trim());
        exit(Result);
    end;

    local procedure Mentions(CompactText: Text; Value: Text): Boolean
    var
        Compacted: Text;
    begin
        Compacted := Compact(Value);
        if StrLen(Compacted) < 4 then
            exit(false);
        exit(StrPos(CompactText, Compacted) > 0);
    end;

    local procedure Compact(Value: Text): Text
    begin
        Value := UpperCase(Value);
        exit(DelChr(Value, '=', DelChr(Value, '=', LettersTok)));
    end;

    local procedure AddItem(List: Text; Item: Text): Text
    begin
        if Item = '' then
            exit(List);
        if List = '' then
            exit(Item);
        if StrPos(SeparatorTok + List + SeparatorTok, SeparatorTok + Item + SeparatorTok) > 0 then
            exit(List);
        exit(List + SeparatorTok + Item);
    end;

    local procedure AddSentence(First: Text; Second: Text): Text
    begin
        if First = '' then
            exit(Second);
        if Second = '' then
            exit(First);
        exit(First + ' ' + Second);
    end;
}

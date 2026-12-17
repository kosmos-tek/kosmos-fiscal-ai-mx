/// <summary>
/// Depósitos y cargos sin capturar, y diferencias. Cierra la parte de bancos: lo que el banco tiene y Business Central no.
/// - Depósito sin capturar: busca la factura abierta de clientes por ese importe (prefiere la que el concepto o la referencia
///   mencionan por folio o nombre) y propone el cobro aplicado a esa factura.
/// - Cargo sin capturar: lo mismo con las facturas abiertas de proveedores.
/// - Diferencia: si Business Central tiene el movimiento con una diferencia pequeña (hasta «Diferencia máxima a ajustar»),
///   propone el ajuste a la «Cuenta para diferencias» y, ya registrado, concilia los dos movimientos contra el renglón.
/// - Si no sabe de quién es, la tarea llega a la Bandeja KOSMOS AI con el motivo y la persona le dice el cliente, proveedor
///   o folio con «Dar instrucción».
/// Todo pasa por el candado contable y por la autonomía ganada, y sólo llega al diario: nunca registra, nunca paga.
/// </summary>
codeunit 50529 "KFA Unrecorded Mgt"
{
    Permissions = tabledata "KFA Agent Task" = rm,
                  tabledata "KFA Statement Line" = rm,
                  tabledata "Bank Account Ledger Entry" = r,
                  tabledata "Cust. Ledger Entry" = r,
                  tabledata "Vendor Ledger Entry" = r;

    var
        CaptureKindTok: Label 'CAP', Locked = true;
        SourceTok: Label '%1 %2/%3', Locked = true;
        CustomerTitleTok: Label 'Registrar cobro %1 · %2 · %3', Comment = '%1 = fecha, %2 = concepto, %3 = importe';
        VendorTitleTok: Label 'Registrar pago %1 · %2 · %3', Comment = '%1 = fecha, %2 = concepto, %3 = importe';
        DifferenceTitleTok: Label 'Ajustar diferencia %1 · %2 · %3', Comment = '%1 = fecha, %2 = concepto, %3 = importe';
        UnidentifiedTitleTok: Label 'Identificar movimiento %1 · %2 · %3', Comment = '%1 = fecha, %2 = concepto, %3 = importe';
        RulesProviderTok: Label 'Reglas KOSMOS';
        CustomerInvoiceTok: Label 'Depósito sin capturar: cobro de %1 %2 que liquida la factura %3 (%4).', Comment = '%1 = cliente, %2 = nombre, %3 = factura, %4 = evidencia';
        CustomerOnAccountTok: Label 'Depósito sin capturar: cobro de %1 %2 a cuenta, sin factura abierta por ese importe (%3).', Comment = '%1 = cliente, %2 = nombre, %3 = evidencia';
        VendorInvoiceTok: Label 'Cargo sin capturar: pago a %1 %2 que liquida la factura %3 (%4).', Comment = '%1 = proveedor, %2 = nombre, %3 = factura, %4 = evidencia';
        VendorOnAccountTok: Label 'Cargo sin capturar: pago a %1 %2 a cuenta, sin factura abierta por ese importe (%3).', Comment = '%1 = proveedor, %2 = nombre, %3 = evidencia';
        DifferenceTok: Label 'Diferencia de %1 contra el movimiento %2 registrado por %3 (%4). Propone ajustarla a la cuenta %5.', Comment = '%1 = diferencia, %2 = movimiento, %3 = importe registrado, %4 = evidencia, %5 = cuenta';
        UnidentifiedDepositTok: Label 'Depósito sin capturar y sin cliente identificado: no hay una factura abierta de clientes por %1. Dile al asistente de quién es (número o RFC del cliente, o folio de la factura) con «Dar instrucción».', Comment = '%1 = importe';
        UnidentifiedChargeTok: Label 'Cargo sin capturar y sin proveedor identificado: no hay una factura abierta de proveedores por %1. Dile al asistente a quién se pagó (número o RFC del proveedor, o folio de la factura) con «Dar instrucción».', Comment = '%1 = importe';
        ManyInvoicesTok: Label 'Hay %1 facturas abiertas por %2 y el concepto no dice cuál es. Dile al asistente cuál con «Dar instrucción» (folio, número o RFC).', Comment = '%1 = cuántas, %2 = importe';
        ManyDifferencesTok: Label 'Hay %1 movimientos parecidos en Business Central: revisa que el ajuste sea contra el correcto.', Comment = '%1 = cuántos';
        AmountOnlyTok: Label 'Sólo coincide el importe: confirma que es el cliente o el proveedor correcto.';
        InstructionDoubtTok: Label 'Propuesta con tu instrucción: confírmala para llevarla al diario.';
        NotUnderstoodTok: Label 'No encontré a quién se refiere «%1». Escribe el número o el RFC del cliente o proveedor, o el folio de la factura.', Comment = '%1 = instrucción';
        DocumentEvidenceTok: Label 'el concepto trae el folio %1', Comment = '%1 = folio';
        NameEvidenceTok: Label 'el concepto trae el nombre';
        AmountEvidenceTok: Label 'mismo importe que la factura';
        InstructionEvidenceTok: Label 'lo indicó %1', Comment = '%1 = usuario';
        NoEvidenceTok: Label 'sin más evidencia';
        InJournalTok: Label 'En el diario como %1: regístralo en Business Central y vuelve a conciliar.', Comment = '%1 = tipo de propuesta';
        PostedDifferenceTok: Label 'cuadra con el ajuste %1', Comment = '%1 = movimiento del ajuste';
        AlreadySolvedTok: Label 'Ya se resolvió en Business Central: la conciliación encontró el movimiento %1.', Comment = '%1 = movimiento';
        RevertedTok: Label 'Revertido en el muestreo: se quitó del diario. %1', Comment = '%1 = nota';
        VendorBlockedTok: Label 'El proveedor %1 está bloqueado para pagos.', Comment = '%1 = proveedor';
        NeedsWhoErr: Label 'Todavía no sé de quién es el movimiento del renglón %1. Dime el cliente o proveedor (número, RFC o folio de la factura) con «Dar instrucción».', Comment = '%1 = renglón';
        LineChangedErr: Label 'El renglón %1 del estado de cuenta %2 ya no está como lo propuso el asistente (está «%3»). Revísalo en la Cola de revisión de conciliación.', Comment = '%1 = renglón, %2 = estado de cuenta, %3 = estado';
        LineMissingErr: Label 'Ya no existe el renglón %1 del estado de cuenta %2.', Comment = '%1 = renglón, %2 = estado de cuenta';
        NotCapturableErr: Label 'El renglón %1 no tiene un cobro, pago o ajuste pendiente de llevar al diario.', Comment = '%1 = renglón';
        AmountFormatTok: Label '<Precision,2:2><Standard Format,0>', Locked = true;
        SeparatorTok: Label ', ', Locked = true;
        LettersTok: Label 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789', Locked = true;

    /// <summary>
    /// Revisa un renglón abierto que no tiene movimiento en Business Central, ni movimiento esperado, ni es comisión o
    /// interés. Deja la propuesta en el renglón y su tarea en la bandeja. Devuelve false si no aplica.
    /// </summary>
    procedure Analyze(var StatementLine: Record "KFA Statement Line"): Boolean
    var
        Setup: Record "KFA Setup";
        AgentTask: Record "KFA Agent Task";
        Confidence: Decimal;
        Doubt: Text;
    begin
        if (StatementLine.Status <> StatementLine.Status::Open) or (StatementLine.Amount = 0) then
            exit(false);
        if FindOpenTask(StatementLine, AgentTask) then begin
            // Ya está en la bandeja (quizá con una instrucción de la persona): no se repite ni se pisa.
            StatementLine."Match Reason" := CopyStr(AgentTask.Reasoning, 1, MaxStrLen(StatementLine."Match Reason"));
            exit(true);
        end;
        Setup.GetRecordOnce();
        ClearProposal(StatementLine);
        if not ProposeDifference(StatementLine, Setup, Confidence, Doubt) then
            if StatementLine.Amount > 0 then
                ProposeCustomer(StatementLine, Confidence, Doubt)
            else
                ProposeVendor(StatementLine, Confidence, Doubt);
        CreateTask(StatementLine, Confidence, Doubt);
        exit(true);
    end;

    /// <summary>Qué dice el renglón mientras su cobro, pago o ajuste espera en el diario. Vacío si no es de este módulo.</summary>
    procedure JournalReason(StatementLine: Record "KFA Statement Line"): Text
    begin
        if StatementLine.Status <> StatementLine.Status::Journal then
            exit('');
        if not (StatementLine."Proposal Kind" in [StatementLine."Proposal Kind"::"Customer Payment", StatementLine."Proposal Kind"::"Vendor Payment",
                                                 StatementLine."Proposal Kind"::Difference])
        then
            exit('');
        exit(StrSubstNo(InJournalTok, StatementLine."Proposal Kind"));
    end;

    /// <summary>
    /// Para un ajuste ya registrado: el movimiento original más el del ajuste cuadran con el renglón. Devuelve el movimiento
    /// del ajuste, el puntaje y la evidencia para que el conciliador los aplique juntos.
    /// </summary>
    procedure FindPostedDifference(StatementLine: Record "KFA Statement Line"; Tolerance: Integer; var DifferenceEntryNo: Integer; var Score: Decimal; var Evidence: Text): Boolean
    var
        MainEntry: Record "Bank Account Ledger Entry";
        AdjustmentEntry: Record "Bank Account Ledger Entry";
        Matcher: Codeunit "KFA Matcher";
    begin
        DifferenceEntryNo := 0;
        if (StatementLine."Proposal Kind" <> StatementLine."Proposal Kind"::Difference) or (StatementLine."Related Entry No." = 0) then
            exit(false);
        if not MainEntry.Get(StatementLine."Related Entry No.") then
            exit(false);
        if not MainEntry.Open or (MainEntry."Statement Status" <> MainEntry."Statement Status"::Open) then
            exit(false);
        if MainEntry."Remaining Amount" + StatementLine."Difference Amount" <> StatementLine.Amount then
            exit(false);
        if EntryTaken(StatementLine, MainEntry."Entry No.") then
            exit(false);

        AdjustmentEntry.SetRange("Bank Account No.", StatementLine."Bank Account No.");
        AdjustmentEntry.SetRange(Open, true);
        AdjustmentEntry.SetRange(Reversed, false);
        AdjustmentEntry.SetRange("Statement Status", AdjustmentEntry."Statement Status"::Open);
        AdjustmentEntry.SetRange("Remaining Amount", StatementLine."Difference Amount");
        AdjustmentEntry.SetFilter("Entry No.", '<>%1', MainEntry."Entry No.");
        if StatementLine."Transaction Date" <> 0D then
            AdjustmentEntry.SetRange("Posting Date", StatementLine."Transaction Date" - Tolerance, StatementLine."Transaction Date" + Tolerance);
        if AdjustmentEntry.FindSet() then
            repeat
                if not EntryTaken(StatementLine, AdjustmentEntry."Entry No.") then begin
                    DifferenceEntryNo := AdjustmentEntry."Entry No.";
                    Score := Matcher.ScoreCandidate(StatementLine, MainEntry, Tolerance, Evidence) + 40;
                    if Score > 100 then
                        Score := 100;
                    Evidence := AddEvidence(StrSubstNo(PostedDifferenceTok, DifferenceEntryNo), Evidence);
                    exit(true);
                end;
            until AdjustmentEntry.Next() = 0;
        exit(false);
    end;

    /// <summary>¿Otro renglón ya usa este movimiento de banco (propuesto, aplicado o como parte de un ajuste)?</summary>
    procedure EntryTaken(StatementLine: Record "KFA Statement Line"; EntryNo: Integer): Boolean
    var
        OtherLine: Record "KFA Statement Line";
    begin
        OtherLine.SetCurrentKey("Bank Ledger Entry No.");
        OtherLine.SetRange("Bank Ledger Entry No.", EntryNo);
        OtherLine.SetFilter(Status, '%1|%2|%3|%4', OtherLine.Status::Proposed, OtherLine.Status::"Pending Approval", OtherLine.Status::Applied, OtherLine.Status::"Auto Applied");
        if IsOtherLine(StatementLine, OtherLine) then
            exit(true);
        OtherLine.Reset();
        OtherLine.SetRange("Difference Entry No.", EntryNo);
        OtherLine.SetFilter(Status, '%1|%2|%3|%4', OtherLine.Status::Proposed, OtherLine.Status::"Pending Approval", OtherLine.Status::Applied, OtherLine.Status::"Auto Applied");
        if IsOtherLine(StatementLine, OtherLine) then
            exit(true);
        OtherLine.Reset();
        OtherLine.SetRange("Related Entry No.", EntryNo);
        OtherLine.SetRange("Proposal Kind", OtherLine."Proposal Kind"::Difference);
        OtherLine.SetFilter(Status, '%1|%2', OtherLine.Status::Open, OtherLine.Status::Journal);
        exit(IsOtherLine(StatementLine, OtherLine));
    end;

    /// <summary>Alguien resolvió el renglón por otro camino (lo registró a mano): su tarea de captura ya no aplica.</summary>
    procedure CloseObsoleteTask(StatementLine: Record "KFA Statement Line")
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if FindOpenTask(StatementLine, AgentTask) then
            AgentMgt.Stop(AgentTask, StrSubstNo(AlreadySolvedTok, StatementLine."Bank Ledger Entry No."));
    end;

    procedure PersonIgnored(StatementLine: Record "KFA Statement Line"; Reason: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if not FindOpenTask(StatementLine, AgentTask) then
            exit;
        // Si el asistente no propuso nada, omitir no es un error suyo.
        if StatementLine."Proposal Kind" = StatementLine."Proposal Kind"::Unidentified then
            AgentMgt.Stop(AgentTask, Reason)
        else
            AgentMgt.Reject(AgentTask, Reason);
    end;

    /// <summary>
    /// Desde la cola de revisión: lleva al diario el cobro, pago o ajuste propuesto. Si hay tarea, se confirma (cuenta como
    /// acierto del asistente).
    /// </summary>
    procedure PersonCaptured(var StatementLine: Record "KFA Statement Line")
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        JournalBuilder: Codeunit "KFA Journal Builder";
    begin
        if (StatementLine.Status <> StatementLine.Status::Open) or
           not (StatementLine."Proposal Kind" in [StatementLine."Proposal Kind"::"Customer Payment", StatementLine."Proposal Kind"::"Vendor Payment",
                                                 StatementLine."Proposal Kind"::Difference])
        then
            Error(NotCapturableErr, StatementLine."Line No." div 10000);
        if FindOpenTask(StatementLine, AgentTask) then begin
            AgentMgt.Confirm(AgentTask);
            StatementLine.Get(StatementLine."Import Entry No.", StatementLine."Line No.");
            exit;
        end;
        JournalBuilder.CreateCaptureLine(StatementLine);
        StatementLine."Match Reason" := CopyStr(JournalReason(StatementLine), 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine.Modify();
    end;

    local procedure ProposeDifference(var StatementLine: Record "KFA Statement Line"; Setup: Record "KFA Setup"; var Confidence: Decimal; var Doubt: Text): Boolean
    var
        BankLedgerEntry: Record "Bank Account Ledger Entry";
        BestEntry: Record "Bank Account Ledger Entry";
        Matcher: Codeunit "KFA Matcher";
        Evidence: Text;
        BestEvidence: Text;
        Score: Decimal;
        BestScore: Decimal;
        Candidates: Integer;
    begin
        if (Setup."Max Difference Amount" <= 0) or (Setup."Difference G/L Account" = '') then
            exit(false);
        BankLedgerEntry.SetRange("Bank Account No.", StatementLine."Bank Account No.");
        BankLedgerEntry.SetRange(Open, true);
        BankLedgerEntry.SetRange(Reversed, false);
        BankLedgerEntry.SetRange("Statement Status", BankLedgerEntry."Statement Status"::Open);
        BankLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount - Setup."Max Difference Amount", StatementLine.Amount + Setup."Max Difference Amount");
        if StatementLine."Transaction Date" <> 0D then
            BankLedgerEntry.SetRange("Posting Date", StatementLine."Transaction Date" - Setup."Date Tolerance (Days)", StatementLine."Transaction Date" + Setup."Date Tolerance (Days)");
        BestScore := -1;
        if BankLedgerEntry.FindSet() then
            repeat
                if (BankLedgerEntry."Remaining Amount" <> StatementLine.Amount) and (BankLedgerEntry."Remaining Amount" * StatementLine.Amount > 0) and
                   not EntryTaken(StatementLine, BankLedgerEntry."Entry No.")
                then begin
                    Candidates += 1;
                    Score := Matcher.ScoreCandidate(StatementLine, BankLedgerEntry, Setup."Date Tolerance (Days)", Evidence);
                    if Score > BestScore then begin
                        BestScore := Score;
                        BestEntry := BankLedgerEntry;
                        BestEvidence := Evidence;
                    end;
                end;
            until BankLedgerEntry.Next() = 0;
        if Candidates = 0 then
            exit(false);

        if BestEvidence = '' then
            BestEvidence := NoEvidenceTok;
        StatementLine."Proposal Kind" := StatementLine."Proposal Kind"::Difference;
        StatementLine."Proposed Account No." := Setup."Difference G/L Account";
        StatementLine."Related Entry No." := BestEntry."Entry No.";
        StatementLine."Difference Amount" := StatementLine.Amount - BestEntry."Remaining Amount";
        StatementLine."Match Reason" := CopyStr(StrSubstNo(DifferenceTok, Format(StatementLine."Difference Amount", 0, AmountFormatTok), BestEntry."Entry No.",
            Format(BestEntry."Remaining Amount", 0, AmountFormatTok), BestEvidence, Setup."Difference G/L Account"), 1, MaxStrLen(StatementLine."Match Reason"));
        Confidence := 50 + BestScore;
        if Confidence > 95 then
            Confidence := 95;
        if Candidates > 1 then
            Doubt := StrSubstNo(ManyDifferencesTok, Candidates);
        exit(true);
    end;

    local procedure ProposeCustomer(var StatementLine: Record "KFA Statement Line"; var Confidence: Decimal; var Doubt: Text)
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        Customer: Record Customer;
        LineText: Text;
        Evidence: Text;
        ChosenEvidence: Text;
        ChosenCustomer: Code[20];
        ChosenInvoice: Code[20];
        FirstCustomer: Code[20];
        FirstInvoice: Code[20];
        Found: Integer;
        TextHits: Integer;
    begin
        LineText := LineTextOf(StatementLine);
        CustLedgerEntry.SetRange(Open, true);
        CustLedgerEntry.SetRange("Document Type", CustLedgerEntry."Document Type"::Invoice);
        CustLedgerEntry.SetRange("Currency Code", BankCurrency(StatementLine));
        if StatementLine."Transaction Date" <> 0D then
            CustLedgerEntry.SetFilter("Posting Date", '..%1', StatementLine."Transaction Date");
        CustLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount);
        if CustLedgerEntry.FindSet() then
            repeat
                Found += 1;
                if Found = 1 then begin
                    FirstCustomer := CustLedgerEntry."Customer No.";
                    FirstInvoice := CustLedgerEntry."Document No.";
                end;
                if not Customer.Get(CustLedgerEntry."Customer No.") then
                    Clear(Customer);
                if TextEvidence(LineText, CustLedgerEntry."Document No.", CustLedgerEntry."External Document No.", Customer.Name, Evidence) then begin
                    TextHits += 1;
                    ChosenCustomer := CustLedgerEntry."Customer No.";
                    ChosenInvoice := CustLedgerEntry."Document No.";
                    ChosenEvidence := Evidence;
                end;
            until (CustLedgerEntry.Next() = 0) or (Found >= 50);

        case true of
            Found = 0:
                SetUnidentified(StatementLine, StrSubstNo(UnidentifiedDepositTok, Format(StatementLine.Amount, 0, AmountFormatTok)), Doubt);
            TextHits = 1:
                begin
                    SetCustomerProposal(StatementLine, ChosenCustomer, ChosenInvoice, ChosenEvidence);
                    Confidence := 90;
                end;
            (TextHits = 0) and (Found = 1):
                begin
                    SetCustomerProposal(StatementLine, FirstCustomer, FirstInvoice, AmountEvidenceTok);
                    Confidence := 70;
                    Doubt := AmountOnlyTok;
                end;
            else
                SetUnidentified(StatementLine, StrSubstNo(ManyInvoicesTok, Found, Format(StatementLine.Amount, 0, AmountFormatTok)), Doubt);
        end;
    end;

    local procedure ProposeVendor(var StatementLine: Record "KFA Statement Line"; var Confidence: Decimal; var Doubt: Text)
    var
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        Vendor: Record Vendor;
        LineText: Text;
        Evidence: Text;
        ChosenEvidence: Text;
        ChosenVendor: Code[20];
        ChosenInvoice: Code[20];
        FirstVendor: Code[20];
        FirstInvoice: Code[20];
        Found: Integer;
        TextHits: Integer;
    begin
        LineText := LineTextOf(StatementLine);
        VendorLedgerEntry.SetRange(Open, true);
        VendorLedgerEntry.SetRange("Document Type", VendorLedgerEntry."Document Type"::Invoice);
        VendorLedgerEntry.SetRange("Currency Code", BankCurrency(StatementLine));
        if StatementLine."Transaction Date" <> 0D then
            VendorLedgerEntry.SetFilter("Posting Date", '..%1', StatementLine."Transaction Date");
        VendorLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount);
        if VendorLedgerEntry.FindSet() then
            repeat
                Found += 1;
                if Found = 1 then begin
                    FirstVendor := VendorLedgerEntry."Vendor No.";
                    FirstInvoice := VendorLedgerEntry."Document No.";
                end;
                if not Vendor.Get(VendorLedgerEntry."Vendor No.") then
                    Clear(Vendor);
                if TextEvidence(LineText, VendorLedgerEntry."Document No.", VendorLedgerEntry."External Document No.", Vendor.Name, Evidence) then begin
                    TextHits += 1;
                    ChosenVendor := VendorLedgerEntry."Vendor No.";
                    ChosenInvoice := VendorLedgerEntry."Document No.";
                    ChosenEvidence := Evidence;
                end;
            until (VendorLedgerEntry.Next() = 0) or (Found >= 50);

        case true of
            Found = 0:
                SetUnidentified(StatementLine, StrSubstNo(UnidentifiedChargeTok, Format(-StatementLine.Amount, 0, AmountFormatTok)), Doubt);
            TextHits = 1:
                begin
                    SetVendorProposal(StatementLine, ChosenVendor, ChosenInvoice, ChosenEvidence);
                    Confidence := 90;
                end;
            (TextHits = 0) and (Found = 1):
                begin
                    SetVendorProposal(StatementLine, FirstVendor, FirstInvoice, AmountEvidenceTok);
                    Confidence := 70;
                    Doubt := AmountOnlyTok;
                end;
            else
                SetUnidentified(StatementLine, StrSubstNo(ManyInvoicesTok, Found, Format(-StatementLine.Amount, 0, AmountFormatTok)), Doubt);
        end;
    end;

    /// <summary>La persona dijo de quién es: número o RFC del cliente o proveedor, o folio de la factura.</summary>
    local procedure ProposeFromInstruction(var StatementLine: Record "KFA Statement Line"; Instruction: Text): Boolean
    var
        Words: List of [Text];
        Word: Text;
        Token: Text;
        AccountNo: Code[20];
        InvoiceNo: Code[20];
        Evidence: Text;
    begin
        Words := UpperCase(ConvertStr(Instruction, ',;:()«»"', '         ')).Split(' ');
        foreach Word in Words do begin
            Token := DelChr(Word.Trim(), '>', '.');
            if (StrLen(Token) >= 2) and (StrLen(Token) <= 20) then
                if StatementLine.Amount > 0 then begin
                    if FindCustomerByToken(Token, AccountNo, InvoiceNo) then begin
                        if InvoiceNo = '' then
                            InvoiceNo := OpenCustomerInvoice(StatementLine, AccountNo);
                        Evidence := StrSubstNo(InstructionEvidenceTok, UserId());
                        SetCustomerProposal(StatementLine, AccountNo, InvoiceNo, Evidence);
                        exit(true);
                    end;
                end else
                    if FindVendorByToken(Token, AccountNo, InvoiceNo) then begin
                        if InvoiceNo = '' then
                            InvoiceNo := OpenVendorInvoice(StatementLine, AccountNo);
                        Evidence := StrSubstNo(InstructionEvidenceTok, UserId());
                        SetVendorProposal(StatementLine, AccountNo, InvoiceNo, Evidence);
                        exit(true);
                    end;
        end;
        exit(false);
    end;

    local procedure FindCustomerByToken(Token: Text; var CustomerNo: Code[20]; var InvoiceNo: Code[20]): Boolean
    var
        Customer: Record Customer;
        CustLedgerEntry: Record "Cust. Ledger Entry";
    begin
        InvoiceNo := '';
        if Customer.Get(CopyStr(Token, 1, MaxStrLen(Customer."No."))) then begin
            CustomerNo := Customer."No.";
            exit(true);
        end;
        Customer.SetRange("VAT Registration No.", CopyStr(Token, 1, MaxStrLen(Customer."VAT Registration No.")));
        if Customer.Count() = 1 then begin
            Customer.FindFirst();
            CustomerNo := Customer."No.";
            exit(true);
        end;
        CustLedgerEntry.SetRange(Open, true);
        CustLedgerEntry.SetRange("Document Type", CustLedgerEntry."Document Type"::Invoice);
        CustLedgerEntry.SetRange("Document No.", CopyStr(Token, 1, MaxStrLen(CustLedgerEntry."Document No.")));
        if CustLedgerEntry.FindFirst() then begin
            CustomerNo := CustLedgerEntry."Customer No.";
            InvoiceNo := CustLedgerEntry."Document No.";
            exit(true);
        end;
        exit(false);
    end;

    local procedure FindVendorByToken(Token: Text; var VendorNo: Code[20]; var InvoiceNo: Code[20]): Boolean
    var
        Vendor: Record Vendor;
        VendorLedgerEntry: Record "Vendor Ledger Entry";
    begin
        InvoiceNo := '';
        if Vendor.Get(CopyStr(Token, 1, MaxStrLen(Vendor."No."))) then begin
            VendorNo := Vendor."No.";
            exit(true);
        end;
        Vendor.SetRange("VAT Registration No.", CopyStr(Token, 1, MaxStrLen(Vendor."VAT Registration No.")));
        if Vendor.Count() = 1 then begin
            Vendor.FindFirst();
            VendorNo := Vendor."No.";
            exit(true);
        end;
        VendorLedgerEntry.SetRange(Open, true);
        VendorLedgerEntry.SetRange("Document Type", VendorLedgerEntry."Document Type"::Invoice);
        VendorLedgerEntry.SetRange("Document No.", CopyStr(Token, 1, MaxStrLen(VendorLedgerEntry."Document No.")));
        if not VendorLedgerEntry.FindFirst() then begin
            VendorLedgerEntry.SetRange("Document No.");
            VendorLedgerEntry.SetRange("External Document No.", CopyStr(Token, 1, MaxStrLen(VendorLedgerEntry."External Document No.")));
            if not VendorLedgerEntry.FindFirst() then
                exit(false);
        end;
        VendorNo := VendorLedgerEntry."Vendor No.";
        InvoiceNo := VendorLedgerEntry."Document No.";
        exit(true);
    end;

    local procedure OpenCustomerInvoice(StatementLine: Record "KFA Statement Line"; CustomerNo: Code[20]): Code[20]
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
    begin
        CustLedgerEntry.SetRange("Customer No.", CustomerNo);
        CustLedgerEntry.SetRange(Open, true);
        CustLedgerEntry.SetRange("Document Type", CustLedgerEntry."Document Type"::Invoice);
        CustLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount);
        if CustLedgerEntry.Count() <> 1 then
            exit('');
        CustLedgerEntry.FindFirst();
        exit(CustLedgerEntry."Document No.");
    end;

    local procedure OpenVendorInvoice(StatementLine: Record "KFA Statement Line"; VendorNo: Code[20]): Code[20]
    var
        VendorLedgerEntry: Record "Vendor Ledger Entry";
    begin
        VendorLedgerEntry.SetRange("Vendor No.", VendorNo);
        VendorLedgerEntry.SetRange(Open, true);
        VendorLedgerEntry.SetRange("Document Type", VendorLedgerEntry."Document Type"::Invoice);
        VendorLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount);
        if VendorLedgerEntry.Count() <> 1 then
            exit('');
        VendorLedgerEntry.FindFirst();
        exit(VendorLedgerEntry."Document No.");
    end;

    local procedure SetCustomerProposal(var StatementLine: Record "KFA Statement Line"; CustomerNo: Code[20]; InvoiceNo: Code[20]; Evidence: Text)
    var
        Customer: Record Customer;
    begin
        if not Customer.Get(CustomerNo) then
            Clear(Customer);
        StatementLine."Proposal Kind" := StatementLine."Proposal Kind"::"Customer Payment";
        StatementLine."Proposed Account No." := CustomerNo;
        StatementLine."Applies-to Doc. No." := InvoiceNo;
        if InvoiceNo <> '' then
            StatementLine."Match Reason" := CopyStr(StrSubstNo(CustomerInvoiceTok, CustomerNo, Customer.Name, InvoiceNo, Evidence), 1, MaxStrLen(StatementLine."Match Reason"))
        else
            StatementLine."Match Reason" := CopyStr(StrSubstNo(CustomerOnAccountTok, CustomerNo, Customer.Name, Evidence), 1, MaxStrLen(StatementLine."Match Reason"));
    end;

    local procedure SetVendorProposal(var StatementLine: Record "KFA Statement Line"; VendorNo: Code[20]; InvoiceNo: Code[20]; Evidence: Text)
    var
        Vendor: Record Vendor;
    begin
        if not Vendor.Get(VendorNo) then
            Clear(Vendor);
        StatementLine."Proposal Kind" := StatementLine."Proposal Kind"::"Vendor Payment";
        StatementLine."Proposed Account No." := VendorNo;
        StatementLine."Applies-to Doc. No." := InvoiceNo;
        if InvoiceNo <> '' then
            StatementLine."Match Reason" := CopyStr(StrSubstNo(VendorInvoiceTok, VendorNo, Vendor.Name, InvoiceNo, Evidence), 1, MaxStrLen(StatementLine."Match Reason"))
        else
            StatementLine."Match Reason" := CopyStr(StrSubstNo(VendorOnAccountTok, VendorNo, Vendor.Name, Evidence), 1, MaxStrLen(StatementLine."Match Reason"));
    end;

    local procedure SetUnidentified(var StatementLine: Record "KFA Statement Line"; Reason: Text; var Doubt: Text)
    begin
        StatementLine."Proposal Kind" := StatementLine."Proposal Kind"::Unidentified;
        StatementLine."Match Reason" := CopyStr(Reason, 1, MaxStrLen(StatementLine."Match Reason"));
        Doubt := Reason;
    end;

    local procedure ClearProposal(var StatementLine: Record "KFA Statement Line")
    begin
        StatementLine."Proposal Kind" := StatementLine."Proposal Kind"::" ";
        StatementLine."Proposed Account No." := '';
        StatementLine."Applies-to Doc. No." := '';
        StatementLine."Difference Amount" := 0;
        StatementLine."Related Entry No." := 0;
        StatementLine."Difference Entry No." := 0;
    end;

    /// <summary>El folio de la factura (del sistema o del proveedor) o una palabra del nombre aparecen en el concepto o la referencia.</summary>
    local procedure TextEvidence(LineText: Text; DocumentNo: Code[20]; ExternalDocumentNo: Code[35]; PartyName: Text; var Evidence: Text): Boolean
    var
        RuleEngine: Codeunit "KFA Rule Engine";
        Word: Text;
        Words: List of [Text];
    begin
        Evidence := '';
        if ContainsCode(LineText, DocumentNo) then begin
            Evidence := StrSubstNo(DocumentEvidenceTok, DocumentNo);
            exit(true);
        end;
        if ContainsCode(LineText, ExternalDocumentNo) then begin
            Evidence := StrSubstNo(DocumentEvidenceTok, ExternalDocumentNo);
            exit(true);
        end;
        Words := RuleEngine.Normalize(PartyName).Split(' ');
        foreach Word in Words do
            if StrLen(Word) >= 5 then
                if LineText.Contains(' ' + Word + ' ') then begin
                    Evidence := NameEvidenceTok;
                    exit(true);
                end;
        exit(false);
    end;

    local procedure ContainsCode(LineText: Text; Value: Text): Boolean
    var
        RuleEngine: Codeunit "KFA Rule Engine";
        Compact: Text;
    begin
        Compact := AlphaNumeric(RuleEngine.Normalize(Value));
        if StrLen(Compact) < 4 then
            exit(false);
        exit(AlphaNumeric(LineText).Contains(Compact));
    end;

    local procedure LineTextOf(StatementLine: Record "KFA Statement Line"): Text
    var
        RuleEngine: Codeunit "KFA Rule Engine";
    begin
        exit(' ' + RuleEngine.Normalize(StatementLine.Description + ' ' + StatementLine.Reference) + ' ');
    end;

    local procedure AlphaNumeric(Value: Text): Text
    begin
        exit(DelChr(Value, '=', DelChr(Value, '=', LettersTok)));
    end;

    local procedure AddEvidence(First: Text; Rest: Text): Text
    begin
        if Rest = '' then
            exit(First);
        exit(First + SeparatorTok + Rest);
    end;

    local procedure BankCurrency(StatementLine: Record "KFA Statement Line"): Code[10]
    var
        BankAccount: Record "Bank Account";
    begin
        if BankAccount.Get(StatementLine."Bank Account No.") then
            exit(BankAccount."Currency Code");
        exit('');
    end;

    local procedure CreateTask(var StatementLine: Record "KFA Statement Line"; Confidence: Decimal; Doubt: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Problems: List of [Text];
        Process: Enum "KFA Agent Process";
        TitleTemplate: Text;
        TaskAmount: Decimal;
    begin
        TaskAmount := StatementLine.Amount;
        case StatementLine."Proposal Kind" of
            StatementLine."Proposal Kind"::"Customer Payment":
                begin
                    Process := Process::Collections;
                    TitleTemplate := CustomerTitleTok;
                end;
            StatementLine."Proposal Kind"::"Vendor Payment":
                begin
                    Process := Process::Payables;
                    TitleTemplate := VendorTitleTok;
                end;
            StatementLine."Proposal Kind"::Difference:
                begin
                    Process := Process::"Bank Statement";
                    TitleTemplate := DifferenceTitleTok;
                    TaskAmount := StatementLine."Difference Amount";
                end;
            else begin
                Process := Process::"Bank Statement";
                TitleTemplate := UnidentifiedTitleTok;
            end;
        end;
        AgentTask.Get(AgentMgt.CreateTask(Process, StrSubstNo(TitleTemplate, StatementLine."Transaction Date", StatementLine.Description,
            Format(StatementLine.Amount, 0, AmountFormatTok)), Source(StatementLine), TaskAmount, Confidence, StatementLine."Match Reason", RulesProviderTok, ''));
        AgentTask."Result Reference" := StatementLine."Proposed Account No.";
        AgentTask.Modify();

        if StatementLine."Proposal Kind" = StatementLine."Proposal Kind"::Unidentified then begin
            AgentMgt.SendToPerson(AgentTask, Doubt);
            exit;
        end;
        CheckProposal(StatementLine, Problems);
        if AgentMgt.Route(AgentTask, Problems, Doubt) then
            ExecuteAutomatically(AgentTask, StatementLine);
    end;

    /// <summary>Con autonomía ganada y sin dudas: queda en el diario (nunca se registra) y la tarea dice que lo hizo solo.</summary>
    local procedure ExecuteAutomatically(var AgentTask: Record "KFA Agent Task"; var StatementLine: Record "KFA Statement Line")
    var
        AgentMgt: Codeunit "KFA Agent Mgt";
        JournalBuilder: Codeunit "KFA Journal Builder";
        DocumentNo: Code[20];
    begin
        DocumentNo := JournalBuilder.CreateCaptureLine(StatementLine);
        StatementLine."Match Reason" := CopyStr(JournalReason(StatementLine), 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine.Modify();
        AgentMgt.MarkDoneAutomatically(AgentTask, DocumentNo);
    end;

    /// <summary>El renglón de diario propuesto pasa por el candado contable antes de llegar al diario.</summary>
    local procedure CheckProposal(StatementLine: Record "KFA Statement Line"; var Problems: List of [Text])
    var
        TempProposedLine: Record "Gen. Journal Line" temporary;
        Vendor: Record Vendor;
        PostingGuard: Codeunit "KFA Posting Guard";
        ExpectedTotal: Decimal;
    begin
        TempProposedLine.Init();
        TempProposedLine."Line No." := 10000;
        TempProposedLine."Posting Date" := StatementLine."Transaction Date";
        TempProposedLine."Account No." := StatementLine."Proposed Account No.";
        TempProposedLine."Bal. Account Type" := TempProposedLine."Bal. Account Type"::"Bank Account";
        TempProposedLine."Bal. Account No." := StatementLine."Bank Account No.";
        case StatementLine."Proposal Kind" of
            StatementLine."Proposal Kind"::"Customer Payment":
                TempProposedLine."Account Type" := TempProposedLine."Account Type"::Customer;
            StatementLine."Proposal Kind"::"Vendor Payment":
                TempProposedLine."Account Type" := TempProposedLine."Account Type"::Vendor;
            else
                TempProposedLine."Account Type" := TempProposedLine."Account Type"::"G/L Account";
        end;
        if StatementLine."Proposal Kind" = StatementLine."Proposal Kind"::Difference then
            ExpectedTotal := StatementLine."Difference Amount"
        else
            ExpectedTotal := StatementLine.Amount;
        TempProposedLine.Amount := -ExpectedTotal;
        TempProposedLine.Insert();
        PostingGuard.Check(TempProposedLine, ExpectedTotal, Problems);
        if StatementLine."Proposal Kind" = StatementLine."Proposal Kind"::"Vendor Payment" then
            if Vendor.Get(StatementLine."Proposed Account No.") and (Vendor.Blocked = Vendor.Blocked::Payment) then
                Problems.Add(StrSubstNo(VendorBlockedTok, Vendor."No."));
    end;

    /// <summary>Una persona confirmó la tarea en la bandeja: el cobro, pago o ajuste llega al diario.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnExecuteTask', '', false, false)]
    local procedure ExecuteTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        StatementLine: Record "KFA Statement Line";
        JournalBuilder: Codeunit "KFA Journal Builder";
    begin
        if not FindLine(AgentTask, StatementLine) then
            exit;
        Handled := true;
        case StatementLine.Status of
            StatementLine.Status::Journal:
                exit;
            StatementLine.Status::Open:
                begin
                    if StatementLine."Proposal Kind" in [StatementLine."Proposal Kind"::" ", StatementLine."Proposal Kind"::Unidentified] then
                        Error(NeedsWhoErr, StatementLine."Line No." div 10000);
                    // Así la cola de revisión no vuelve a cerrar la tarea que la bandeja está confirmando.
                    AgentTask.Status := AgentTask.Status::Working;
                    AgentTask."Result Reference" := JournalBuilder.CreateCaptureLine(StatementLine);
                    AgentTask.Modify();
                    StatementLine."Match Reason" := CopyStr(JournalReason(StatementLine), 1, MaxStrLen(StatementLine."Match Reason"));
                    StatementLine.Modify();
                    exit;
                end;
        end;
        Error(LineChangedErr, StatementLine."Line No." div 10000, StatementLine."Import Entry No.", StatementLine.Status);
    end;

    /// <summary>El muestreo marcó como incorrecto lo que el asistente llevó solo al diario: se quita si aún no se registró.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnRevertTask', '', false, false)]
    local procedure RevertTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        StatementLine: Record "KFA Statement Line";
        JournalBuilder: Codeunit "KFA Journal Builder";
    begin
        if not FindLine(AgentTask, StatementLine) then
            exit;
        if StatementLine.Status <> StatementLine.Status::Journal then
            exit;
        if not JournalBuilder.RemoveCaptureLine(StatementLine, CopyStr(AgentTask."Result Reference", 1, 20)) then
            exit;
        StatementLine.Status := StatementLine.Status::Open;
        StatementLine."Match Reason" := CopyStr(StrSubstNo(RevertedTok, AgentTask.Feedback), 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine.Modify();
        Handled := true;
    end;

    /// <summary>La persona le dice al asistente de quién es el movimiento: se rehace la propuesta y vuelve a la bandeja.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnInstructionGiven', '', false, false)]
    local procedure InstructionGiven(var AgentTask: Record "KFA Agent Task"; Instruction: Text)
    var
        StatementLine: Record "KFA Statement Line";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Problems: List of [Text];
    begin
        if not FindLine(AgentTask, StatementLine) then
            exit;
        if StatementLine.Status <> StatementLine.Status::Open then
            exit;
        if not ProposeFromInstruction(StatementLine, Instruction) then begin
            AgentMgt.SendToPerson(AgentTask, StrSubstNo(NotUnderstoodTok, Instruction));
            exit;
        end;
        StatementLine."Difference Amount" := 0;
        StatementLine."Related Entry No." := 0;
        StatementLine.Modify();
        AgentTask.Reasoning := StatementLine."Match Reason";
        AgentTask."Result Reference" := StatementLine."Proposed Account No.";
        AgentTask.Amount := StatementLine.Amount;
        AgentTask.Modify();
        CheckProposal(StatementLine, Problems);
        AgentMgt.Route(AgentTask, Problems, InstructionDoubtTok);
    end;

    local procedure FindOpenTask(StatementLine: Record "KFA Statement Line"; var AgentTask: Record "KFA Agent Task"): Boolean
    begin
        AgentTask.Reset();
        AgentTask.SetRange("Source Reference", CopyStr(Source(StatementLine), 1, MaxStrLen(AgentTask."Source Reference")));
        AgentTask.SetFilter(Status, '%1|%2', AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval");
        exit(AgentTask.FindLast());
    end;

    /// <summary>Lee «CAP 12/10000». Devuelve false si la tarea no es de captura.</summary>
    local procedure FindLine(AgentTask: Record "KFA Agent Task"; var StatementLine: Record "KFA Statement Line"): Boolean
    var
        Parts: List of [Text];
        Reference: Text;
        ImportEntryNo: Integer;
        LineNo: Integer;
    begin
        Reference := AgentTask."Source Reference";
        if not Reference.StartsWith(CaptureKindTok + ' ') then
            exit(false);
        Parts := CopyStr(Reference, 5).Split('/');
        if Parts.Count() <> 2 then
            exit(false);
        if not Evaluate(ImportEntryNo, Parts.Get(1)) or not Evaluate(LineNo, Parts.Get(2)) then
            exit(false);
        if not StatementLine.Get(ImportEntryNo, LineNo) then
            Error(LineMissingErr, LineNo div 10000, ImportEntryNo);
        exit(true);
    end;

    local procedure IsOtherLine(StatementLine: Record "KFA Statement Line"; var OtherLine: Record "KFA Statement Line"): Boolean
    begin
        if OtherLine.FindSet() then
            repeat
                if (OtherLine."Import Entry No." <> StatementLine."Import Entry No.") or (OtherLine."Line No." <> StatementLine."Line No.") then
                    exit(true);
            until OtherLine.Next() = 0;
        exit(false);
    end;

    local procedure Source(StatementLine: Record "KFA Statement Line"): Text
    begin
        exit(StrSubstNo(SourceTok, CaptureKindTok, StatementLine."Import Entry No.", StatementLine."Line No."));
    end;
}

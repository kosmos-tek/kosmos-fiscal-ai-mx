/// <summary>
/// Depósitos y cargos sin capturar, y diferencias: el asistente identifica al cliente o proveedor por la factura abierta,
/// propone el cobro, el pago o el ajuste, lo lleva al diario sólo cuando una persona confirma o cuando ya ganó su autonomía
/// (nunca registra), aprende de la instrucción de la persona y, ya registrado el ajuste, concilia los dos movimientos juntos.
/// </summary>
codeunit 50606 "KFA Unrecorded Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    Permissions = tabledata "Bank Account Ledger Entry" = rim,
                  tabledata "Cust. Ledger Entry" = rim,
                  tabledata "Detailed Cust. Ledg. Entry" = ri,
                  tabledata "Vendor Ledger Entry" = rim,
                  tabledata "Detailed Vendor Ledg. Entry" = ri,
                  tabledata "G/L Entry" = ri;

    var
        Assert: Codeunit "Library Assert";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Matcher: Codeunit "KFA Matcher";
        BankTok: Label 'KFAT-BCO2', Locked = true;
        BatchTok: Label 'KFAT-CAPT', Locked = true;
        CustomerTok: Label 'KFAT-CLI1', Locked = true;
        OtherCustomerTok: Label 'KFAT-CLI2', Locked = true;
        VendorTok: Label 'KFAT-PRV1', Locked = true;
        DifferenceAccountTok: Label 'KFAT-DIFER', Locked = true;

    [Test]
    procedure DepositWithoutCaptureProposesTheCustomerPayment()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        JournalLine: Record "Gen. Journal Line";
    begin
        Initialize(false);
        NewCustomerInvoice(CustomerTok, 'KFATF-001', 7654.32);
        NewStatementLine(Line, 7654.32, 'SPEI RECIBIDO COMERCIAL NORTE', 'KFATF-001');
        MatchAll(Line);

        Assert.AreEqual(Line."Proposal Kind"::"Customer Payment", Line."Proposal Kind", 'El depósito sin capturar es un cobro de cliente.');
        Assert.AreEqual(CustomerTok, Line."Proposed Account No.", 'Identifica al cliente por la factura abierta.');
        Assert.AreEqual('KFATF-001', Line."Applies-to Doc. No.", 'Propone liquidar la factura que trae la referencia.');
        Assert.AreEqual(Line.Status::Open, Line.Status, 'Mientras el proceso aprende, nada llega solo al diario.');
        Assert.IsTrue(FindTask(Line, Task), 'La propuesta llega a la Bandeja KOSMOS AI.');
        Assert.AreEqual(Task.Process::Collections, Task.Process, 'Los cobros aprenden su propia autonomía.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Espera a una persona.');
        Assert.IsTrue(Task."Ready To Confirm", 'El candado pasó y no hay dudas: se puede confirmar en bloque.');

        AgentMgt.Confirm(Task);
        Line.Get(Line."Import Entry No.", Line."Line No.");
        Assert.AreEqual(Line.Status::Journal, Line.Status, 'Confirmar lleva el cobro al diario.');
        Assert.IsTrue(FindJournalLine(JournalLine, CustomerTok), 'El cobro está en el diario del asistente.');
        Assert.AreEqual(JournalLine."Account Type"::Customer, JournalLine."Account Type", 'Cuenta del cliente.');
        Assert.AreEqual(JournalLine."Document Type"::Payment, JournalLine."Document Type", 'Es un pago del cliente.');
        Assert.AreEqual('KFATF-001', JournalLine."Applies-to Doc. No.", 'Liquida la factura.');
        Assert.AreEqual(-7654.32, JournalLine.Amount, 'Abona al cliente lo que entró al banco.');
        Assert.AreEqual(BankTok, JournalLine."Bal. Account No.", 'Contra la cuenta bancaria del estado de cuenta.');
    end;

    [Test]
    procedure ChargeWithoutCaptureProposesTheVendorPayment()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        JournalLine: Record "Gen. Journal Line";
    begin
        Initialize(false);
        NewVendorInvoice(VendorTok, 'KFATP-001', 'PRV-7788', -2345.67);
        NewStatementLine(Line, -2345.67, 'SPEI ENVIADO PAGO FACTURA PRV-7788', '');
        MatchAll(Line);

        Assert.AreEqual(Line."Proposal Kind"::"Vendor Payment", Line."Proposal Kind", 'El cargo sin capturar es un pago a proveedor.');
        Assert.AreEqual(VendorTok, Line."Proposed Account No.", 'Identifica al proveedor por el folio de su factura.');
        Assert.AreEqual('KFATP-001', Line."Applies-to Doc. No.", 'Propone liquidar esa factura.');
        Assert.IsTrue(FindTask(Line, Task), 'Hay tarea.');
        Assert.AreEqual(Task.Process::Payables, Task.Process, 'Los pagos aprenden su propia autonomía.');

        AgentMgt.Confirm(Task);
        Assert.IsTrue(FindJournalLine(JournalLine, VendorTok), 'El pago está en el diario.');
        Assert.AreEqual(2345.67, JournalLine.Amount, 'Carga al proveedor lo que salió del banco.');
        Assert.AreEqual(JournalLine."Document Type"::Payment, JournalLine."Document Type", 'Es un pago.');
    end;

    [Test]
    procedure EarnedAutonomyLeavesThePaymentInTheJournalButNeverPosts()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        JournalLine: Record "Gen. Journal Line";
        CustLedgerEntry: Record "Cust. Ledger Entry";
        EntryNo: Integer;
    begin
        Initialize(true);
        EntryNo := NewCustomerInvoice(CustomerTok, 'KFATF-002', 6543.21);
        NewStatementLine(Line, 6543.21, 'DEPOSITO FACTURA KFATF-002', '');
        MatchAll(Line);

        Assert.AreEqual(Line.Status::Journal, Line.Status, 'Con autonomía ganada, el cobro llega solo al diario.');
        Assert.IsTrue(FindTask(Line, Task), 'Queda la tarea como evidencia.');
        Assert.AreEqual(Task.Status::"Done Automatically", Task.Status, 'La tarea dice que lo hizo solo.');
        Assert.IsTrue(FindJournalLine(JournalLine, CustomerTok), 'Está en el diario.');
        CustLedgerEntry.Get(EntryNo);
        Assert.IsTrue(CustLedgerEntry.Open, 'Nunca registra: la factura sigue abierta hasta que tesorería registre.');

        Task."In Sample" := true;
        Task.Modify();
        AgentMgt.ReviewSample(Task, false, 'Era un anticipo de otro cliente');
        Line.Get(Line."Import Entry No.", Line."Line No.");
        Assert.AreEqual(Line.Status::Open, Line.Status, 'El muestreo incorrecto lo saca del diario.');
        Assert.IsFalse(FindJournalLineFor(JournalLine, CustomerTok, -6543.21), 'Se quitó el renglón del diario.');
    end;

    [Test]
    procedure SmallDifferenceIsAdjustedAndBothMovementsAreReconciled()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        MatchTask: Record "KFA Agent Task";
        JournalLine: Record "Gen. Journal Line";
        LedgerEntry: Record "Bank Account Ledger Entry";
        MainEntryNo: Integer;
        AdjustmentEntryNo: Integer;
    begin
        Initialize(false);
        MainEntryNo := NewLedgerEntry(1000, 'SPEIDIF001', 'COBRO CLIENTE DIFERENCIA');
        NewStatementLine(Line, 1003.5, 'SPEI COBRO CLIENTE DIFERENCIA', 'DIF001');
        MatchAll(Line);

        Assert.AreEqual(Line."Proposal Kind"::Difference, Line."Proposal Kind", 'Business Central tiene el movimiento con una diferencia pequeña.');
        Assert.AreEqual(3.5, Line."Difference Amount", 'La diferencia es lo que falta registrar.');
        Assert.AreEqual(MainEntryNo, Line."Related Entry No.", 'Contra el movimiento correcto.');
        Assert.IsTrue(FindTask(Line, Task), 'El ajuste llega a la bandeja.');
        Assert.IsTrue(Task."Ready To Confirm", 'La cuenta de diferencias pasa el candado.');

        AgentMgt.Confirm(Task);
        Assert.IsTrue(FindJournalLine(JournalLine, DifferenceAccountTok), 'El ajuste está en el diario.');
        Assert.AreEqual(-3.5, JournalLine.Amount, 'Sólo por la diferencia.');

        // Tesorería registra el ajuste: el banco ya tiene los dos movimientos.
        AdjustmentEntryNo := NewLedgerEntry(3.5, 'KFAAJUSTE', 'DIFERENCIA DE CONCILIACION');
        MatchAll(Line);
        Assert.AreEqual(Line.Status::Proposed, Line.Status, 'Ya registrado, se propone conciliar.');
        Assert.AreEqual(MainEntryNo, Line."Bank Ledger Entry No.", 'Con el movimiento original.');
        Assert.AreEqual(AdjustmentEntryNo, Line."Difference Entry No.", 'Y con el del ajuste.');

        Assert.IsTrue(FindTaskOfKind(Line, 'EDO', MatchTask), 'La conciliación es una tarea más.');
        AgentMgt.Confirm(MatchTask);
        Line.Get(Line."Import Entry No.", Line."Line No.");
        Assert.AreEqual(Line.Status::Applied, Line.Status, 'Conciliado.');
        LedgerEntry.Get(MainEntryNo);
        Assert.AreEqual(LedgerEntry."Statement Status"::"Bank Acc. Entry Applied", LedgerEntry."Statement Status", 'El movimiento original quedó aplicado.');
        LedgerEntry.Get(AdjustmentEntryNo);
        Assert.AreEqual(LedgerEntry."Statement Status"::"Bank Acc. Entry Applied", LedgerEntry."Statement Status", 'El ajuste también.');
    end;

    [Test]
    procedure AmbiguousDepositAsksWhoAndLearnsFromTheInstruction()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        JournalLine: Record "Gen. Journal Line";
    begin
        Initialize(false);
        NewCustomerInvoice(CustomerTok, 'KFATF-003', 5432.1);
        NewCustomerInvoice(OtherCustomerTok, 'KFATF-004', 5432.1);
        NewStatementLine(Line, 5432.1, 'DEPOSITO EN EFECTIVO', '');
        MatchAll(Line);

        Assert.AreEqual(Line."Proposal Kind"::Unidentified, Line."Proposal Kind", 'Con dos facturas iguales y sin pistas, no adivina.');
        Assert.IsTrue(FindTask(Line, Task), 'Llega a la bandeja.');
        Assert.IsFalse(Task."Ready To Confirm", 'No se confirma en bloque.');
        Assert.IsTrue(Task."Doubt Reason".Contains('2 facturas'), Task."Doubt Reason");
        Commit(); // asserterror deshace lo que no está guardado
        asserterror AgentMgt.Confirm(Task);
        Assert.ExpectedError('Todavía no sé de quién es');

        Task.Get(Task."Entry No.");
        AgentMgt.GiveInstruction(Task, 'Es del cliente ' + OtherCustomerTok);
        Line.Get(Line."Import Entry No.", Line."Line No.");
        Assert.AreEqual(Line."Proposal Kind"::"Customer Payment", Line."Proposal Kind", 'Aprende de la instrucción.');
        Assert.AreEqual(OtherCustomerTok, Line."Proposed Account No.", 'Es el cliente que dijo la persona.');
        Assert.AreEqual('KFATF-004', Line."Applies-to Doc. No.", 'Y encuentra su factura por ese importe.');
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Regresa a la bandeja para confirmar.');

        AgentMgt.Confirm(Task);
        Assert.IsTrue(FindJournalLine(JournalLine, OtherCustomerTok), 'El cobro llega al diario con el cliente correcto.');
    end;

    [Test]
    procedure UnknownMovementGoesToTheInboxWithTheReason()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
    begin
        Initialize(false);
        NewStatementLine(Line, 31.17, 'ABONO SIN REFERENCIA', '');
        MatchAll(Line);

        Assert.AreEqual(Line."Proposal Kind"::Unidentified, Line."Proposal Kind", 'Nada coincide.');
        Assert.IsTrue(FindTask(Line, Task), 'Llega a la bandeja.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Necesita a una persona.');
        Assert.IsTrue(Task."Doubt Reason".Contains('Dar instrucción'), 'Dice qué hacer: ' + Task."Doubt Reason");

        AgentMgt.GiveInstruction(Task, 'no sé, revisen');
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Si no entiende la instrucción, lo dice y espera.');
        Assert.IsTrue(Task."Doubt Reason".Contains('No encontré'), Task."Doubt Reason");

        Matcher.Ignore(Line, 'Movimiento duplicado del banco');
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::Stopped, Task.Status, 'Omitir lo que no identificó cierra la tarea sin contarlo como error.');
    end;

    [Test]
    procedure BlockedVendorForPaymentsIsStoppedByTheGuard()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        Vendor: Record Vendor;
    begin
        Initialize(true);
        NewVendorInvoice(VendorTok, 'KFATP-002', 'PRV-9911', -1234.56);
        Vendor.Get(VendorTok);
        Vendor.Blocked := Vendor.Blocked::Payment;
        Vendor.Modify();
        NewStatementLine(Line, -1234.56, 'PAGO FACTURA PRV-9911', '');
        MatchAll(Line);

        Assert.AreEqual(Line.Status::Open, Line.Status, 'Aunque tenga autonomía, no lleva al diario un pago a un proveedor bloqueado.');
        Assert.IsTrue(FindTask(Line, Task), 'Hay tarea.');
        Assert.IsTrue(Task."Doubt Reason".Contains('bloqueado para pagos'), Task."Doubt Reason");
        Assert.IsFalse(Task."Ready To Confirm", 'Lo que detiene el candado no se confirma en bloque.');
        Vendor.Blocked := Vendor.Blocked::" ";
        Vendor.Modify();
    end;

    local procedure Initialize(Autonomous: Boolean)
    var
        Setup: Record "KFA Setup";
        BankAccount: Record "Bank Account";
        GLAccount: Record "G/L Account";
        GLEntry: Record "G/L Entry";
        Customer: Record Customer;
        Vendor: Record Vendor;
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
        ApprovalLevel: Record "KFA Approval Level";
        EntryNo: Integer;
    begin
        ApprovalLevel.SetRange("Approval Type", ApprovalLevel."Approval Type"::Reconciliation);
        ApprovalLevel.DeleteAll();

        Setup.GetRecordOnce();
        Setup."Auto Match Enabled" := true;
        Setup."Auto Match Threshold %" := 90;
        Setup."Suggest Threshold %" := 60;
        Setup."Max Auto Amount" := 50000;
        Setup."Date Tolerance (Days)" := 3;
        Setup."Max Difference Amount" := 5;
        Setup."Difference G/L Account" := DifferenceAccountTok;

        GenJournalTemplate.SetRange(Type, GenJournalTemplate.Type::General);
        GenJournalTemplate.SetRange(Recurring, false);
        GenJournalTemplate.FindFirst();
        if not GenJournalBatch.Get(GenJournalTemplate.Name, BatchTok) then begin
            GenJournalBatch.Init();
            GenJournalBatch."Journal Template Name" := GenJournalTemplate.Name;
            GenJournalBatch.Name := BatchTok;
            GenJournalBatch.Insert();
        end;
        Setup."Journal Template Name" := GenJournalTemplate.Name;
        Setup."Journal Batch Name" := BatchTok;
        Setup.Modify();

        if not BankAccount.Get(BankTok) then begin
            BankAccount.Init();
            BankAccount."No." := BankTok;
            BankAccount.Name := 'Banco de prueba KOSMOS 2';
            BankAccount.Insert();
        end;
        if not GLAccount.Get(DifferenceAccountTok) then begin
            GLAccount.Init();
            GLAccount."No." := DifferenceAccountTok;
            GLAccount.Name := 'Diferencias de conciliación de prueba';
            GLAccount."Account Type" := GLAccount."Account Type"::Posting;
            GLAccount."Direct Posting" := true;
            GLAccount.Insert();
            // Una cuenta que se usó en el último año (el candado detiene las cuentas nuevas para el asistente).
            if GLEntry.FindLast() then
                EntryNo := GLEntry."Entry No.";
            GLEntry.Init();
            GLEntry."Entry No." := EntryNo + 1;
            GLEntry."G/L Account No." := DifferenceAccountTok;
            GLEntry."Posting Date" := WorkDate() - 30;
            GLEntry."Document No." := 'KFATDIF';
            GLEntry.Amount := 1;
            GLEntry.Insert();
        end;
        NewCustomer(Customer, CustomerTok, 'COMERCIAL NORTE KOSMOS', 'CNK010101AB1');
        NewCustomer(Customer, OtherCustomerTok, 'DISTRIBUIDORA SUR KOSMOS', 'DSK020202CD2');
        if not Vendor.Get(VendorTok) then begin
            Vendor.Init();
            Vendor."No." := VendorTok;
            Vendor.Name := 'PROVEEDORA KOSMOS';
            Vendor."VAT Registration No." := 'PKO030303EF3';
            Vendor.Insert();
        end;

        SetAutonomy(Enum::"KFA Agent Process"::"Bank Statement", false);
        SetAutonomy(Enum::"KFA Agent Process"::Collections, Autonomous);
        SetAutonomy(Enum::"KFA Agent Process"::Payables, Autonomous);
    end;

    local procedure SetAutonomy(Process: Enum "KFA Agent Process"; Autonomous: Boolean)
    var
        Autonomy: Record "KFA Autonomy";
        AutonomyMgt: Codeunit "KFA Autonomy Mgt";
    begin
        AutonomyMgt.GetOrCreate(Process, Autonomy);
        Autonomy."Current Streak" := 0;
        Autonomy."Max Auto Amount" := 50000;
        Autonomy."Sample %" := 0;
        Autonomy."AI Fingerprint" := AutonomyMgt.CurrentFingerprint();
        if Autonomous then
            Autonomy.Mode := Autonomy.Mode::Autonomous
        else
            Autonomy.Mode := Autonomy.Mode::Learning;
        Autonomy.Modify();
    end;

    local procedure NewCustomer(var Customer: Record Customer; CustomerNo: Code[20]; CustomerName: Text[100]; Rfc: Text[20])
    begin
        if Customer.Get(CustomerNo) then
            exit;
        Customer.Init();
        Customer."No." := CustomerNo;
        Customer.Name := CustomerName;
        Customer."VAT Registration No." := Rfc;
        Customer.Insert();
    end;

    local procedure NewCustomerInvoice(CustomerNo: Code[20]; DocumentNo: Code[20]; Amount: Decimal): Integer
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        DetailedEntry: Record "Detailed Cust. Ledg. Entry";
        EntryNo: Integer;
        DetailNo: Integer;
    begin
        if CustLedgerEntry.FindLast() then
            EntryNo := CustLedgerEntry."Entry No.";
        CustLedgerEntry.Init();
        CustLedgerEntry."Entry No." := EntryNo + 1;
        CustLedgerEntry."Customer No." := CustomerNo;
        CustLedgerEntry."Posting Date" := WorkDate() - 10;
        CustLedgerEntry."Document Type" := CustLedgerEntry."Document Type"::Invoice;
        CustLedgerEntry."Document No." := DocumentNo;
        CustLedgerEntry.Open := true;
        CustLedgerEntry.Positive := true;
        CustLedgerEntry.Insert();
        if DetailedEntry.FindLast() then
            DetailNo := DetailedEntry."Entry No.";
        DetailedEntry.Init();
        DetailedEntry."Entry No." := DetailNo + 1;
        DetailedEntry."Cust. Ledger Entry No." := CustLedgerEntry."Entry No.";
        DetailedEntry."Entry Type" := DetailedEntry."Entry Type"::"Initial Entry";
        DetailedEntry."Customer No." := CustomerNo;
        DetailedEntry."Posting Date" := CustLedgerEntry."Posting Date";
        DetailedEntry."Document Type" := DetailedEntry."Document Type"::Invoice;
        DetailedEntry."Document No." := DocumentNo;
        DetailedEntry.Amount := Amount;
        DetailedEntry."Amount (LCY)" := Amount;
        DetailedEntry.Insert();
        exit(CustLedgerEntry."Entry No.");
    end;

    local procedure NewVendorInvoice(VendorNo: Code[20]; DocumentNo: Code[20]; ExternalDocumentNo: Code[35]; Amount: Decimal): Integer
    var
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        DetailedEntry: Record "Detailed Vendor Ledg. Entry";
        EntryNo: Integer;
        DetailNo: Integer;
    begin
        if VendorLedgerEntry.FindLast() then
            EntryNo := VendorLedgerEntry."Entry No.";
        VendorLedgerEntry.Init();
        VendorLedgerEntry."Entry No." := EntryNo + 1;
        VendorLedgerEntry."Vendor No." := VendorNo;
        VendorLedgerEntry."Posting Date" := WorkDate() - 10;
        VendorLedgerEntry."Document Type" := VendorLedgerEntry."Document Type"::Invoice;
        VendorLedgerEntry."Document No." := DocumentNo;
        VendorLedgerEntry."External Document No." := ExternalDocumentNo;
        VendorLedgerEntry.Open := true;
        VendorLedgerEntry.Insert();
        if DetailedEntry.FindLast() then
            DetailNo := DetailedEntry."Entry No.";
        DetailedEntry.Init();
        DetailedEntry."Entry No." := DetailNo + 1;
        DetailedEntry."Vendor Ledger Entry No." := VendorLedgerEntry."Entry No.";
        DetailedEntry."Entry Type" := DetailedEntry."Entry Type"::"Initial Entry";
        DetailedEntry."Vendor No." := VendorNo;
        DetailedEntry."Posting Date" := VendorLedgerEntry."Posting Date";
        DetailedEntry."Document Type" := DetailedEntry."Document Type"::Invoice;
        DetailedEntry."Document No." := DocumentNo;
        DetailedEntry.Amount := Amount;
        DetailedEntry."Amount (LCY)" := Amount;
        DetailedEntry.Insert();
        exit(VendorLedgerEntry."Entry No.");
    end;

    local procedure NewLedgerEntry(Amount: Decimal; DocumentNo: Code[20]; Description: Text[100]): Integer
    var
        LedgerEntry: Record "Bank Account Ledger Entry";
        EntryNo: Integer;
    begin
        if LedgerEntry.FindLast() then
            EntryNo := LedgerEntry."Entry No.";
        LedgerEntry.Init();
        LedgerEntry."Entry No." := EntryNo + 1;
        LedgerEntry."Bank Account No." := BankTok;
        LedgerEntry."Posting Date" := WorkDate();
        LedgerEntry."Document No." := DocumentNo;
        LedgerEntry.Description := Description;
        LedgerEntry.Amount := Amount;
        LedgerEntry."Amount (LCY)" := Amount;
        LedgerEntry."Remaining Amount" := Amount;
        LedgerEntry.Open := true;
        LedgerEntry."Statement Status" := LedgerEntry."Statement Status"::Open;
        LedgerEntry.Insert();
        exit(LedgerEntry."Entry No.");
    end;

    local procedure NewStatementLine(var Line: Record "KFA Statement Line"; Amount: Decimal; Description: Text[250]; Reference: Text[100])
    var
        StatementImport: Record "KFA Statement Import";
    begin
        StatementImport.Init();
        StatementImport."Entry No." := 0;
        StatementImport."Bank Account No." := BankTok;
        StatementImport."Period Start" := WorkDate();
        StatementImport."Period End" := WorkDate();
        StatementImport.Status := StatementImport.Status::Validated;
        StatementImport.Insert();

        Line.Init();
        Line."Import Entry No." := StatementImport."Entry No.";
        Line."Line No." := 10000;
        Line."Bank Account No." := BankTok;
        Line."Transaction Date" := WorkDate();
        Line.Description := Description;
        Line.Reference := Reference;
        Line.Amount := Amount;
        if Amount > 0 then
            Line.Credit := Amount
        else
            Line.Debit := -Amount;
        Line.Status := Line.Status::Open;
        Line.Insert();
    end;

    local procedure MatchAll(var Line: Record "KFA Statement Line")
    var
        StatementImport: Record "KFA Statement Import";
        AutoCount: Integer;
        ProposedCount: Integer;
        OpenCount: Integer;
    begin
        StatementImport.Get(Line."Import Entry No.");
        Matcher.MatchAll(StatementImport, AutoCount, ProposedCount, OpenCount);
        Line.Get(Line."Import Entry No.", Line."Line No.");
    end;

    local procedure FindTask(Line: Record "KFA Statement Line"; var Task: Record "KFA Agent Task"): Boolean
    begin
        exit(FindTaskOfKind(Line, 'CAP', Task));
    end;

    local procedure FindTaskOfKind(Line: Record "KFA Statement Line"; Kind: Text; var Task: Record "KFA Agent Task"): Boolean
    begin
        Task.Reset();
        Task.SetRange("Source Reference", StrSubstNo('%1 %2/%3', Kind, Line."Import Entry No.", Line."Line No."));
        exit(Task.FindLast());
    end;

    local procedure FindJournalLine(var JournalLine: Record "Gen. Journal Line"; AccountNo: Code[20]): Boolean
    var
        Setup: Record "KFA Setup";
    begin
        Setup.Get();
        JournalLine.Reset();
        JournalLine.SetRange("Journal Template Name", Setup."Journal Template Name");
        JournalLine.SetRange("Journal Batch Name", Setup."Journal Batch Name");
        JournalLine.SetRange("Account No.", AccountNo);
        exit(JournalLine.FindLast());
    end;

    local procedure FindJournalLineFor(var JournalLine: Record "Gen. Journal Line"; AccountNo: Code[20]; Amount: Decimal): Boolean
    begin
        if not FindJournalLine(JournalLine, AccountNo) then
            exit(false);
        JournalLine.SetRange(Amount, Amount);
        exit(not JournalLine.IsEmpty());
    end;
}

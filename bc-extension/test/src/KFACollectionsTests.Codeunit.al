/// <summary>
/// Cobranza y complementos de pago: el cobro de facturas PPD llega a la bandeja con la fecha límite del SAT y se cierra
/// al timbrarse; las facturas vencidas y las de clientes que pagan tarde reciben un recordatorio redactado, sin repetirse;
/// el pago a un proveedor PPD espera su complemento, se pide, puede detener el siguiente pago y se libera al subir el XML.
/// </summary>
codeunit 50607 "KFA Collections Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    Permissions = tabledata "Cust. Ledger Entry" = rim,
                  tabledata "Detailed Cust. Ledg. Entry" = rim,
                  tabledata "Vendor Ledger Entry" = rim,
                  tabledata "Detailed Vendor Ledg. Entry" = rim,
                  tabledata "Sales Invoice Header" = ri,
                  tabledata "KFA Vendor Complement" = rimd;

    var
        Assert: Codeunit "Library Assert";
        Collections: Codeunit "KFA Collections Mgt";
        CustomerTok: Label 'KFAT-CCO1', Locked = true;
        NoEmailCustomerTok: Label 'KFAT-CCO2', Locked = true;
        LateCustomerTok: Label 'KFAT-CCO3', Locked = true;
        PunctualCustomerTok: Label 'KFAT-CCO4', Locked = true;
        VendorTok: Label 'KFAT-PCO1', Locked = true;
        VendorRfcTok: Label 'PKC040404GH4', Locked = true;
        PpdTermsTok: Label 'KFAT-PPD', Locked = true;
        PueTermsTok: Label 'KFAT-PUE', Locked = true;
        UuidTok: Label '3F2504E0-4F89-11D3-9A0C-0305E82C3301', Locked = true;

    [Test]
    procedure PpdCollectionGoesToTheInboxWithTheSatDeadlineAndClosesWhenStamped()
    var
        Payment: Record "Cust. Ledger Entry";
        Task: Record "KFA Agent Task";
        PaymentNo: Integer;
    begin
        Initialize();
        PaymentNo := NewCollection(CustomerTok, 'KFATR-001', PpdTermsTok, 2320);

        Collections.ScanCustomerComplements();
        Assert.IsTrue(FindTask('REP', PaymentNo, Task), 'El cobro de una factura PPD sin complemento llega a la bandeja.');
        Assert.AreEqual(Task.Process::"Payment Complement", Task.Process, 'Es una tarea de complemento de pago.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Timbrar lo decide una persona.');
        Assert.AreEqual(CalcDate('<CM+5D>', WorkDate()), Task."Due Date", 'La fecha límite es el día 5 del mes siguiente al pago.');
        Assert.IsTrue(StrPos(Task.Reasoning, 'KFATR-001') > 0, 'La razón dice qué factura liquidó.');
        Assert.AreEqual(2320, Task.Amount, 'El importe es el del cobro.');

        Collections.ScanCustomerComplements();
        Assert.AreEqual(1, CountTasks('REP', PaymentNo), 'Volver a revisar no repite la tarea.');

        Payment.Get(PaymentNo);
        Payment."Date/Time Stamped" := '2026-11-17T10:00:00';
        Payment."Fiscal Invoice Number PAC" := UuidTok;
        Payment.Modify();
        Collections.ScanCustomerComplements();
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::Stopped, Task.Status, 'Ya timbrado, la tarea se cierra sola.');
    end;

    [Test]
    procedure PueCollectionNeedsNoComplement()
    var
        Task: Record "KFA Agent Task";
        PaymentNo: Integer;
    begin
        Initialize();
        PaymentNo := NewCollection(CustomerTok, 'KFATR-002', PueTermsTok, 1160);
        Collections.ScanCustomerComplements();
        Assert.IsFalse(FindTask('REP', PaymentNo, Task), 'Una factura de contado (PUE) no lleva complemento de pago.');
    end;

    [Test]
    procedure OverdueInvoiceGetsOneReminderWithTheDraftAndClosesWhenPaid()
    var
        Invoice: Record "Cust. Ledger Entry";
        Task: Record "KFA Agent Task";
        InvoiceNo: Integer;
    begin
        Initialize();
        InvoiceNo := NewCustomerInvoice(CustomerTok, 'KFATC-010', 1500, WorkDate() - 40, WorkDate() - 10);

        Collections.ScanReminders();
        Assert.IsTrue(FindTask('COB', InvoiceNo, Task), 'La factura vencida recibe un recordatorio.');
        Assert.AreEqual(Task.Process::Collections, Task.Process, 'Es una tarea de cobranza.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Mientras el proceso aprende, una persona revisa el correo antes de mandarlo.');
        Assert.IsTrue(Task."Ready To Confirm", 'El cliente tiene correo: se puede confirmar en bloque.');
        Assert.IsTrue(StrPos(Task.Reasoning, 'cobranza@comercial-kosmos.mx') > 0, 'El borrador dice a quién se manda.');
        Assert.IsTrue(StrPos(Task.Reasoning, 'hace 10 días') > 0, 'Dice cuántos días lleva vencida.');
        Assert.IsTrue(StrPos(Task.Reasoning, Collections.MxDate(WorkDate() - 10)) > 0, 'La fecha va en formato «17 nov 2026».');
        Assert.IsTrue(StrPos(Task.Reasoning, Collections.Money(1500)) > 0, 'El importe va con signo de pesos.');

        Collections.ScanReminders();
        Assert.AreEqual(1, CountTasks('COB', InvoiceNo), 'No se repite mientras el recordatorio espera.');

        Invoice.Get(InvoiceNo);
        Invoice.Open := false;
        Invoice.Modify();
        Collections.ScanReminders();
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::Stopped, Task.Status, 'Pagada la factura, el recordatorio ya no hace falta.');
    end;

    [Test]
    procedure LateCustomerIsRemindedBeforeTheDueDate()
    var
        Invoice: Record "Cust. Ledger Entry";
        Task: Record "KFA Agent Task";
        LateInvoiceNo: Integer;
        PunctualInvoiceNo: Integer;
        ClosedNo: Integer;
    begin
        Initialize();
        // Pagó su última factura 15 días tarde.
        ClosedNo := NewCustomerInvoice(LateCustomerTok, 'KFATC-020', 800, WorkDate() - 90, WorkDate() - 60);
        Invoice.Get(ClosedNo);
        Invoice.Open := false;
        Invoice."Closed at Date" := WorkDate() - 45;
        Invoice.Modify();
        LateInvoiceNo := NewCustomerInvoice(LateCustomerTok, 'KFATC-021', 900, WorkDate() - 28, WorkDate() + 2);
        // Otro cliente puntual con una factura que vence igual.
        ClosedNo := NewCustomerInvoice(PunctualCustomerTok, 'KFATC-030', 800, WorkDate() - 90, WorkDate() - 60);
        Invoice.Get(ClosedNo);
        Invoice.Open := false;
        Invoice."Closed at Date" := WorkDate() - 61;
        Invoice.Modify();
        PunctualInvoiceNo := NewCustomerInvoice(PunctualCustomerTok, 'KFATC-031', 900, WorkDate() - 28, WorkDate() + 2);

        Assert.AreEqual(15, Collections.AverageDaysLate(LateCustomerTok), 'Promedio de días de atraso del último año.');
        Collections.ScanReminders();
        Assert.IsTrue(FindTask('COBP', LateInvoiceNo, Task), 'Al cliente que paga tarde se le recuerda antes del vencimiento.');
        Assert.IsTrue(StrPos(Task.Reasoning, 'paga en promedio') > 0, 'La razón explica por qué se le recuerda antes.');
        Assert.IsFalse(FindTask('COBP', PunctualInvoiceNo, Task), 'Al cliente puntual no se le molesta antes de tiempo.');
    end;

    [Test]
    procedure CustomerWithoutEmailIsAskedInTheInbox()
    var
        Task: Record "KFA Agent Task";
        InvoiceNo: Integer;
    begin
        Initialize();
        InvoiceNo := NewCustomerInvoice(NoEmailCustomerTok, 'KFATC-040', 700, WorkDate() - 30, WorkDate() - 5);
        Collections.ScanReminders();
        Assert.IsTrue(FindTask('COB', InvoiceNo, Task), 'La factura vencida recibe su tarea.');
        Assert.IsFalse(Task."Ready To Confirm", 'Sin correo no se puede confirmar en bloque.');
        Assert.IsTrue(StrPos(Task."Doubt Reason", 'no tiene correo') > 0, 'La duda dice que falta el correo y qué hacer.');
    end;

    [Test]
    procedure VendorPpdPaymentWaitsForItsComplementAndCanStopTheNextPayment()
    var
        Setup: Record "KFA Setup";
        Complement: Record "KFA Vendor Complement";
        Task: Record "KFA Agent Task";
        TempPayment: Record "Gen. Journal Line" temporary;
        PaymentNo: Integer;
    begin
        Initialize();
        PaymentNo := NewVendorPayment('KFATP-001', 'A-7781', 3480, WorkDate() - 12);

        Collections.ScanVendorComplements();
        Complement.SetRange("Payment Entry No.", PaymentNo);
        Assert.IsTrue(Complement.FindFirst(), 'El pago a una factura PPD espera el complemento del proveedor.');
        Assert.AreEqual(Complement.Status::Pending, Complement.Status, 'Empieza pendiente.');
        Assert.AreEqual(3480, Complement.Amount, 'Guarda el importe que debe traer el complemento.');
        Assert.IsTrue(StrPos(Complement.Invoices, 'A-7781') > 0, 'Dice qué factura del proveedor liquidó.');
        Assert.IsTrue(FindTask('REPP', Complement."Entry No.", Task), 'Pasados los días configurados, el asistente prepara el correo para pedirlo.');
        Assert.AreEqual(Task.Process::Payables, Task.Process, 'Es una tarea de cuentas por pagar.');

        Collections.ScanVendorComplements();
        Complement.SetRange("Payment Entry No.", PaymentNo);
        Assert.AreEqual(1, Complement.Count(), 'Volver a revisar no duplica el pago.');

        NewJournalPayment(TempPayment);
        Collections.CheckVendorPayment(TempPayment); // apagado de fábrica: no detiene nada

        Setup.GetRecordOnce();
        Setup."Vendor Complement Block Days" := 5;
        Setup.Modify();
        Commit();
        asserterror Collections.CheckVendorPayment(TempPayment);
        Assert.ExpectedError('complemento');
        Assert.IsTrue(StrPos(GetLastErrorText(), 'KFATP-PAY1') > 0, 'El error dice cuál pago espera su complemento.');
    end;

    [Test]
    procedure ComplementXmlMarksItReceivedAndReleasesTheVendor()
    var
        Setup: Record "KFA Setup";
        Complement: Record "KFA Vendor Complement";
        Task: Record "KFA Agent Task";
        TempPayment: Record "Gen. Journal Line" temporary;
        PaymentNo: Integer;
        EntryNo: Integer;
    begin
        Initialize();
        PaymentNo := NewVendorPayment('KFATP-002', 'B-1200', 4640, WorkDate() - 12);
        Collections.ScanVendorComplements();
        Complement.SetRange("Payment Entry No.", PaymentNo);
        Complement.FindFirst();
        Assert.IsTrue(FindTask('REPP', Complement."Entry No.", Task), 'El asistente ya iba a pedirlo.');

        EntryNo := Collections.RegisterVendorComplementXml(ComplementXml('P', 4640));
        Assert.AreEqual(Complement."Entry No.", EntryNo, 'Encuentra el pago por el RFC del proveedor y el importe.');
        Complement.Get(EntryNo);
        Assert.AreEqual(Complement.Status::Received, Complement.Status, 'Queda recibido.');
        Assert.AreEqual(UuidTok, Complement."Received UUID", 'Guarda el folio fiscal del complemento.');
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::Stopped, Task.Status, 'Ya no hay que pedirlo.');

        Setup.GetRecordOnce();
        Setup."Vendor Complement Block Days" := 5;
        Setup.Modify();
        NewJournalPayment(TempPayment);
        // La prueba anterior confirmó (Commit) su propio pago al mismo proveedor: aquí sólo cuenta el de esta prueba.
        Complement.Reset();
        Complement.SetRange("Vendor No.", VendorTok);
        Complement.SetFilter("Entry No.", '<>%1', EntryNo);
        Complement.DeleteAll();
        Collections.CheckVendorPayment(TempPayment); // con el complemento recibido, el pago pasa

        Commit();
        asserterror Collections.RegisterVendorComplementXml(ComplementXml('P', 4640));
        Assert.ExpectedError('ya se registró');
        asserterror Collections.RegisterVendorComplementXml(ComplementXml('I', 4640));
        Assert.ExpectedError('no un complemento de pago');
    end;

    local procedure Initialize()
    var
        Setup: Record "KFA Setup";
        Customer: Record Customer;
        Vendor: Record Vendor;
        Complement: Record "KFA Vendor Complement";
    begin
        // Cada prueba empieza sin pagos pendientes de complemento del proveedor de prueba.
        Complement.SetRange("Vendor No.", VendorTok);
        Complement.DeleteAll();
        Setup.GetRecordOnce();
        Setup."Reminder Days Before Due" := 3;
        Setup."Late Customer Days" := 5;
        Setup."Overdue Reminder Every (Days)" := 7;
        Setup."Vendor Complement Ask Days" := 10;
        Setup."Vendor Complement Block Days" := 0;
        Setup.Modify();

        NewPaymentTerms(PpdTermsTok, 'PPD');
        NewPaymentTerms(PueTermsTok, 'PUE');
        NewCustomer(Customer, CustomerTok, 'COMERCIAL KOSMOS COBRANZA', 'cobranza@comercial-kosmos.mx');
        NewCustomer(Customer, NoEmailCustomerTok, 'CLIENTE SIN CORREO KOSMOS', '');
        NewCustomer(Customer, LateCustomerTok, 'CLIENTE TARDADO KOSMOS', 'pagos@tardado-kosmos.mx');
        NewCustomer(Customer, PunctualCustomerTok, 'CLIENTE PUNTUAL KOSMOS', 'pagos@puntual-kosmos.mx');
        if not Vendor.Get(VendorTok) then begin
            Vendor.Init();
            Vendor."No." := VendorTok;
            Vendor.Name := 'PROVEEDORA COMPLEMENTOS KOSMOS';
            Vendor."RFC No." := VendorRfcTok;
            Vendor."E-Mail" := 'facturas@proveedora-kosmos.mx';
            Vendor.Insert();
        end;

        SetLearning(Enum::"KFA Agent Process"::Collections);
        SetLearning(Enum::"KFA Agent Process"::Payables);
        SetLearning(Enum::"KFA Agent Process"::"Payment Complement");
    end;

    local procedure SetLearning(Process: Enum "KFA Agent Process")
    var
        Autonomy: Record "KFA Autonomy";
        AutonomyMgt: Codeunit "KFA Autonomy Mgt";
    begin
        AutonomyMgt.GetOrCreate(Process, Autonomy);
        Autonomy."Current Streak" := 0;
        Autonomy."Sample %" := 0;
        Autonomy."AI Fingerprint" := AutonomyMgt.CurrentFingerprint();
        Autonomy.Mode := Autonomy.Mode::Learning;
        Autonomy.Modify();
    end;

    local procedure NewPaymentTerms(TermsCode: Code[10]; SatTerm: Code[10])
    var
        PaymentTerms: Record "Payment Terms";
    begin
        if PaymentTerms.Get(TermsCode) then
            exit;
        PaymentTerms.Init();
        PaymentTerms.Code := TermsCode;
        PaymentTerms."SAT Payment Term" := SatTerm;
        PaymentTerms.Insert();
    end;

    local procedure NewCustomer(var Customer: Record Customer; CustomerNo: Code[20]; CustomerName: Text[100]; Email: Text[80])
    begin
        if Customer.Get(CustomerNo) then
            exit;
        Customer.Init();
        Customer."No." := CustomerNo;
        Customer.Name := CustomerName;
        Customer."E-Mail" := Email;
        Customer.Insert();
    end;

    /// <summary>Factura PPD o PUE ya liquidada por un cobro sin complemento timbrado. Devuelve el movimiento del cobro.</summary>
    local procedure NewCollection(CustomerNo: Code[20]; InvoiceNo: Code[20]; TermsCode: Code[10]; Amount: Decimal): Integer
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        Invoice: Record "Cust. Ledger Entry";
        Payment: Record "Cust. Ledger Entry";
        InvoiceEntryNo: Integer;
        PaymentEntryNo: Integer;
    begin
        SalesInvoiceHeader.Init();
        SalesInvoiceHeader."No." := InvoiceNo;
        SalesInvoiceHeader."Sell-to Customer No." := CustomerNo;
        SalesInvoiceHeader."Bill-to Customer No." := CustomerNo;
        SalesInvoiceHeader."Payment Terms Code" := TermsCode;
        SalesInvoiceHeader.Insert();

        InvoiceEntryNo := NewCustomerInvoice(CustomerNo, InvoiceNo, Amount, WorkDate() - 30, WorkDate());
        Invoice.Get(InvoiceEntryNo);
        Invoice.Open := false;
        Invoice."Closed at Date" := WorkDate();
        Invoice.Modify();

        PaymentEntryNo := NewCustomerEntry(CustomerNo, 'KFATR-PAY', Payment."Document Type"::Payment, -Amount, WorkDate(), WorkDate());
        Payment.Get(PaymentEntryNo);
        Payment.Open := false;
        Payment.Modify();
        NewCustomerApplication(InvoiceEntryNo, PaymentEntryNo, CustomerNo, -Amount);
        exit(PaymentEntryNo);
    end;

    local procedure NewCustomerInvoice(CustomerNo: Code[20]; DocumentNo: Code[20]; Amount: Decimal; PostingDate: Date; DueDate: Date): Integer
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
    begin
        exit(NewCustomerEntry(CustomerNo, DocumentNo, CustLedgerEntry."Document Type"::Invoice, Amount, PostingDate, DueDate));
    end;

    local procedure NewCustomerEntry(CustomerNo: Code[20]; DocumentNo: Code[20]; DocumentType: Enum "Gen. Journal Document Type"; Amount: Decimal; PostingDate: Date; DueDate: Date): Integer
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        DetailedEntry: Record "Detailed Cust. Ledg. Entry";
        EntryNo: Integer;
    begin
        if CustLedgerEntry.FindLast() then
            EntryNo := CustLedgerEntry."Entry No.";
        CustLedgerEntry.Init();
        CustLedgerEntry."Entry No." := EntryNo + 1;
        CustLedgerEntry."Customer No." := CustomerNo;
        CustLedgerEntry."Posting Date" := PostingDate;
        CustLedgerEntry."Due Date" := DueDate;
        CustLedgerEntry."Document Type" := DocumentType;
        CustLedgerEntry."Document No." := DocumentNo;
        CustLedgerEntry.Open := true;
        CustLedgerEntry.Positive := Amount > 0;
        CustLedgerEntry.Insert();
        NewCustomerDetail(CustLedgerEntry."Entry No.", 0, CustomerNo, DetailedEntry."Entry Type"::"Initial Entry", DocumentType, DocumentNo, PostingDate, Amount);
        exit(CustLedgerEntry."Entry No.");
    end;

    local procedure NewCustomerApplication(InvoiceEntryNo: Integer; PaymentEntryNo: Integer; CustomerNo: Code[20]; Amount: Decimal)
    var
        DetailedEntry: Record "Detailed Cust. Ledg. Entry";
    begin
        // El cobro se aplicó a la factura: los dos renglones de aplicación apuntan al cobro.
        NewCustomerDetail(InvoiceEntryNo, PaymentEntryNo, CustomerNo, DetailedEntry."Entry Type"::Application, DetailedEntry."Document Type"::Payment, 'KFATR-PAY', WorkDate(), Amount);
        NewCustomerDetail(PaymentEntryNo, PaymentEntryNo, CustomerNo, DetailedEntry."Entry Type"::Application, DetailedEntry."Document Type"::Payment, 'KFATR-PAY', WorkDate(), -Amount);
    end;

    local procedure NewCustomerDetail(LedgerEntryNo: Integer; AppliedEntryNo: Integer; CustomerNo: Code[20]; EntryType: Enum "Detailed CV Ledger Entry Type"; DocumentType: Enum "Gen. Journal Document Type"; DocumentNo: Code[20]; PostingDate: Date; Amount: Decimal)
    var
        LedgerEntry: Record "Cust. Ledger Entry";
        DetailedEntry: Record "Detailed Cust. Ledg. Entry";
        DetailNo: Integer;
    begin
        LedgerEntry.Get(LedgerEntryNo);
        if DetailedEntry.FindLast() then
            DetailNo := DetailedEntry."Entry No.";
        DetailedEntry.Init();
        DetailedEntry."Entry No." := DetailNo + 1;
        DetailedEntry."Cust. Ledger Entry No." := LedgerEntryNo;
        DetailedEntry."Applied Cust. Ledger Entry No." := AppliedEntryNo;
        DetailedEntry."Entry Type" := EntryType;
        DetailedEntry."Initial Document Type" := LedgerEntry."Document Type";
        DetailedEntry."Customer No." := CustomerNo;
        DetailedEntry."Posting Date" := PostingDate;
        DetailedEntry."Document Type" := DocumentType;
        DetailedEntry."Document No." := DocumentNo;
        DetailedEntry.Amount := Amount;
        DetailedEntry."Amount (LCY)" := Amount;
        DetailedEntry.Insert();
        MarkLedgerEntryAmount(DetailedEntry);
    end;

    /// <summary>Factura a crédito (vence después de registrarse) liquidada por un pago. Devuelve el movimiento del pago.</summary>
    local procedure NewVendorPayment(InvoiceNo: Code[20]; ExternalNo: Code[35]; Amount: Decimal; PaymentDate: Date): Integer
    var
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        DetailedEntry: Record "Detailed Vendor Ledg. Entry";
        InvoiceEntryNo: Integer;
        PaymentEntryNo: Integer;
    begin
        InvoiceEntryNo := NewVendorEntry(InvoiceNo, ExternalNo, VendorLedgerEntry."Document Type"::Invoice, -Amount, PaymentDate - 30, PaymentDate);
        PaymentEntryNo := NewVendorEntry('KFATP-PAY1', '', VendorLedgerEntry."Document Type"::Payment, Amount, PaymentDate, PaymentDate);
        NewVendorDetail(InvoiceEntryNo, PaymentEntryNo, DetailedEntry."Entry Type"::Application, 'KFATP-PAY1', PaymentDate, Amount);
        NewVendorDetail(PaymentEntryNo, PaymentEntryNo, DetailedEntry."Entry Type"::Application, 'KFATP-PAY1', PaymentDate, -Amount);
        exit(PaymentEntryNo);
    end;

    local procedure NewVendorEntry(DocumentNo: Code[20]; ExternalNo: Code[35]; DocumentType: Enum "Gen. Journal Document Type"; Amount: Decimal; PostingDate: Date; DueDate: Date): Integer
    var
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        DetailedEntry: Record "Detailed Vendor Ledg. Entry";
        EntryNo: Integer;
    begin
        if VendorLedgerEntry.FindLast() then
            EntryNo := VendorLedgerEntry."Entry No.";
        VendorLedgerEntry.Init();
        VendorLedgerEntry."Entry No." := EntryNo + 1;
        VendorLedgerEntry."Vendor No." := VendorTok;
        VendorLedgerEntry."Posting Date" := PostingDate;
        VendorLedgerEntry."Due Date" := DueDate;
        VendorLedgerEntry."Document Type" := DocumentType;
        VendorLedgerEntry."Document No." := DocumentNo;
        VendorLedgerEntry."External Document No." := ExternalNo;
        VendorLedgerEntry.Open := false;
        VendorLedgerEntry.Insert();
        NewVendorDetail(VendorLedgerEntry."Entry No.", 0, DetailedEntry."Entry Type"::"Initial Entry", DocumentNo, PostingDate, Amount);
        exit(VendorLedgerEntry."Entry No.");
    end;

    local procedure NewVendorDetail(LedgerEntryNo: Integer; AppliedEntryNo: Integer; EntryType: Enum "Detailed CV Ledger Entry Type"; DocumentNo: Code[20]; PostingDate: Date; Amount: Decimal)
    var
        LedgerEntry: Record "Vendor Ledger Entry";
        DetailedEntry: Record "Detailed Vendor Ledg. Entry";
        DetailNo: Integer;
    begin
        LedgerEntry.Get(LedgerEntryNo);
        if DetailedEntry.FindLast() then
            DetailNo := DetailedEntry."Entry No.";
        DetailedEntry.Init();
        DetailedEntry."Entry No." := DetailNo + 1;
        DetailedEntry."Vendor Ledger Entry No." := LedgerEntryNo;
        DetailedEntry."Applied Vend. Ledger Entry No." := AppliedEntryNo;
        DetailedEntry."Entry Type" := EntryType;
        DetailedEntry."Initial Document Type" := LedgerEntry."Document Type";
        DetailedEntry."Vendor No." := VendorTok;
        DetailedEntry."Posting Date" := PostingDate;
        DetailedEntry."Document Type" := LedgerEntry."Document Type";
        DetailedEntry."Document No." := DocumentNo;
        DetailedEntry.Amount := Amount;
        DetailedEntry."Amount (LCY)" := Amount;
        DetailedEntry.Insert();
        MarkLedgerEntryAmount(DetailedEntry);
    end;

    local procedure NewJournalPayment(var TempPayment: Record "Gen. Journal Line" temporary)
    begin
        TempPayment.Init();
        TempPayment."Line No." := 10000;
        TempPayment."Posting Date" := WorkDate();
        TempPayment."Document Type" := TempPayment."Document Type"::Payment;
        TempPayment."Account Type" := TempPayment."Account Type"::Vendor;
        TempPayment."Account No." := VendorTok;
        TempPayment.Amount := 1000;
        TempPayment.Insert();
    end;

    local procedure ComplementXml(DocumentType: Text; Amount: Decimal): Text
    begin
        exit('<?xml version="1.0" encoding="UTF-8"?>' +
            '<cfdi:Comprobante xmlns:cfdi="http://www.sat.gob.mx/cfd/4" xmlns:pago20="http://www.sat.gob.mx/Pagos20" ' +
            'xmlns:tfd="http://www.sat.gob.mx/TimbreFiscalDigital" Version="4.0" TipoDeComprobante="' + DocumentType + '" Total="0" Moneda="XXX">' +
            '<cfdi:Emisor Rfc="' + VendorRfcTok + '" Nombre="PROVEEDORA COMPLEMENTOS KOSMOS"/>' +
            '<cfdi:Receptor Rfc="' + Collections.CompanyRfc() + '"/>' +
            '<cfdi:Complemento><pago20:Pagos Version="2.0"><pago20:Totales MontoTotalPagos="' + Format(Amount, 0, 9) + '"/>' +
            '<pago20:Pago FechaPago="2026-11-17T12:00:00" MonedaP="MXN" Monto="' + Format(Amount, 0, 9) + '"/></pago20:Pagos>' +
            '<tfd:TimbreFiscalDigital Version="1.1" UUID="' + LowerCase(UuidTok) + '"/></cfdi:Complemento></cfdi:Comprobante>');
    end;

    local procedure FindTask(Kind: Text; EntryNo: Integer; var Task: Record "KFA Agent Task"): Boolean
    begin
        Task.Reset();
        Task.SetRange("Source Reference", Kind + ' ' + Format(EntryNo, 0, 9));
        exit(Task.FindLast());
    end;

    local procedure CountTasks(Kind: Text; EntryNo: Integer): Integer
    var
        Task: Record "KFA Agent Task";
    begin
        Task.SetRange("Source Reference", Kind + ' ' + Format(EntryNo, 0, 9));
        exit(Task.Count());
    end;

    /// <summary>
    /// Desde BC 22 el importe del movimiento sólo suma los detalles marcados como «Ledger Entry Amount» (lo pone el
    /// registro). El campo no existe en BC 21, así que se pone por nombre.
    /// </summary>
    local procedure MarkLedgerEntryAmount(DetailedEntry: Variant)
    var
        DetailRef: RecordRef;
        EntryTypeRef: FieldRef;
        FieldIndex: Integer;
    begin
        DetailRef.GetTable(DetailedEntry);
        DetailRef.Find();
        for FieldIndex := 1 to DetailRef.FieldCount() do
            if DetailRef.FieldIndex(FieldIndex).Name() = 'Entry Type' then
                EntryTypeRef := DetailRef.FieldIndex(FieldIndex);
        if Format(EntryTypeRef.Value()) = Format(Enum::"Detailed CV Ledger Entry Type"::Application) then
            exit;
        for FieldIndex := 1 to DetailRef.FieldCount() do
            if DetailRef.FieldIndex(FieldIndex).Name() = 'Ledger Entry Amount' then begin
                DetailRef.FieldIndex(FieldIndex).Value := true;
                DetailRef.Modify();
            end;
    end;
}

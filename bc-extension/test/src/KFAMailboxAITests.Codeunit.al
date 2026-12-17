/// <summary>
/// Buzón único con IA y correo: el PDF o la foto de una factura sin XML se lee con IA y siempre pide el XML; cuando llega
/// el XML, la lectura del PDF se hace a un lado. El comprobante de pago de un cliente deja el cobro en el diario aplicado
/// a su factura; si no se sabe de quién es, pregunta y aprende de la instrucción. Lo que no es factura ni pago se archiva.
/// Lo que llega por correo se guarda una sola vez, el XML antes que su PDF.
/// </summary>
codeunit 50609 "KFA Mailbox AI Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    Permissions = tabledata "Cust. Ledger Entry" = rim,
                  tabledata "Detailed Cust. Ledg. Entry" = rim;

    var
        Assert: Codeunit "Library Assert";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Payables: Codeunit "KFA Payables Mgt";
        Collections: Codeunit "KFA Collections Mgt";
        ReceiptMgt: Codeunit "KFA Customer Receipt Mgt";
        TestAIDocument: Codeunit "KFA Test AI Document";
        VendorTok: Label 'KFAT-PAI1', Locked = true;
        VendorRfcTok: Label 'PAI080808QW2', Locked = true;
        CustomerTok: Label 'KFAT-CRC1', Locked = true;
        CustomerRfcTok: Label 'CRC070707AB1', Locked = true;
        InvoiceTok: Label 'KFATR-F701', Locked = true;
        BankTok: Label 'KFAT-BRC', Locked = true;
        BatchTok: Label 'KFAT-CPC', Locked = true;
        CompanyRfcTok: Label 'KTS010101AA1', Locked = true;

    [Test]
    procedure PdfInvoiceIsReadWithAIAndTheXmlReplacesIt()
    var
        MailboxItem: Record "KFA Mailbox Item";
        XmlItem: Record "KFA Mailbox Item";
        Task: Record "KFA Agent Task";
        PdfEntryNo: Integer;
        XmlEntryNo: Integer;
    begin
        Initialize();
        BindSubscription(TestAIDocument);
        TestAIDocument.SetDocument(InvoiceJson('B', '55', Uuid(21), 1000, 1160));
        PdfEntryNo := Payables.ReceiveText('B55.pdf', 'KFAT-MAI-1', '%PDF-1.4 prueba');
        UnbindSubscription(TestAIDocument);

        MailboxItem.Get(PdfEntryNo);
        Assert.IsTrue(MailboxItem."Read By AI", 'El PDF sin XML se lee con IA.');
        Assert.AreEqual(MailboxItem.Kind::"Vendor Invoice", MailboxItem.Kind, 'La IA reconoce la factura del proveedor.');
        Assert.AreEqual(VendorTok, MailboxItem."Vendor No.", 'Encuentra al proveedor por el RFC que leyó la IA.');
        Assert.AreEqual('B55', MailboxItem."Vendor Invoice No.", 'Toma la serie y el folio.');
        Assert.AreEqual(1160, MailboxItem.Total, 'Toma el total.');
        Assert.AreEqual(MailboxItem.Status::"Needs Attention", MailboxItem.Status, 'Sin XML nunca va solo.');
        Assert.IsTrue(FindTask('CXP', PdfEntryNo, Task), 'Crea la tarea de cuentas por pagar.');
        Assert.IsTrue(StrPos(Task."Doubt Reason", 'sin XML no es deducible') > 0, 'La duda dice que falta el XML.');
        Assert.IsTrue(StrPos(Task.Reasoning, 'Asunto: XML de la factura B55') > 0, 'Redacta el correo para pedir el XML.');
        Assert.IsFalse(Task."Ready To Confirm", 'No se confirma en bloque.');

        XmlEntryNo := Payables.ReceiveText('B55.xml', 'KFAT-MAI-2', CfdiXml('B', '55', 1000, 1160, Uuid(21)));
        MailboxItem.Get(PdfEntryNo);
        Assert.AreEqual(MailboxItem.Kind::"PDF Companion", MailboxItem.Kind, 'Cuando llega el XML, la lectura del PDF se hace a un lado.');
        Assert.AreEqual(MailboxItem.Status::Processed, MailboxItem.Status, 'El PDF ya no necesita atención.');
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::Stopped, Task.Status, 'La tarea del PDF se detiene.');
        XmlItem.Get(XmlEntryNo);
        Assert.AreEqual(XmlItem.Kind::"Vendor Invoice", XmlItem.Kind, 'El XML sigue como factura del proveedor.');
        Assert.IsFalse(XmlItem."Read By AI", 'El XML no se lee con IA.');
        Assert.AreNotEqual(XmlItem.Status::Duplicate, XmlItem.Status, 'El XML no es duplicado de la lectura de su PDF.');
        Assert.IsTrue(FindTask('CXP', XmlEntryNo, Task), 'El XML tiene su propia tarea.');
        Assert.IsFalse(StrPos(Task."Doubt Reason", 'sin XML') > 0, 'Con el XML ya no se pide el XML.');
    end;

    [Test]
    procedure WhatIsNotAnInvoiceOrAPaymentIsArchived()
    var
        MailboxItem: Record "KFA Mailbox Item";
        EntryNo: Integer;
    begin
        Initialize();
        BindSubscription(TestAIDocument);
        TestAIDocument.SetDocument('{"tipo":"otro","confianza":90,"factura":{},"pago":{},"advertencias":["Es una cotización"]}');
        EntryNo := Payables.ReceiveText('cotizacion.png', 'KFAT-MAI-3', 'imagen de prueba');
        UnbindSubscription(TestAIDocument);

        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::Other, MailboxItem.Kind, 'No es factura ni comprobante de pago.');
        Assert.AreEqual(MailboxItem.Status::Ignored, MailboxItem.Status, 'Se archiva sin ruido.');
        Assert.IsTrue(StrPos(MailboxItem.Note, 'Es una cotización') > 0, 'Dice qué leyó la IA.');

        // Sin lectura (IA sin configurar o que falla) se queda como PDF o foto sin XML y dice por qué.
        TestAIDocument.SetDocument('');
        EntryNo := Payables.ReceiveText('foto.jpg', 'KFAT-MAI-4', 'imagen de prueba');
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::"PDF Without XML", MailboxItem.Kind, 'Sin lectura sólo se señala.');
        Assert.AreEqual(MailboxItem.Status::"Needs Attention", MailboxItem.Status, 'Hay que pedir el XML.');
        Assert.IsTrue(StrPos(MailboxItem.Note, 'No se pudo leer con IA') > 0, 'Dice por qué no se leyó.');
    end;

    [Test]
    procedure CustomerReceiptLeavesThePaymentInTheJournalAppliedToTheInvoice()
    var
        MailboxItem: Record "KFA Mailbox Item";
        Task: Record "KFA Agent Task";
        GenJournalLine: Record "Gen. Journal Line";
        EntryNo: Integer;
    begin
        Initialize();
        NewOpenInvoice(InvoiceTok, 2320);
        BindSubscription(TestAIDocument);
        TestAIDocument.SetDocument(PaymentJson('CLIENTE RECIBO KOSMOS', CustomerRfcTok, 2320, '**** **** 1357', 'KFATRASTREO01', '["' + InvoiceTok + '"]', 96));
        EntryNo := Payables.ReceiveText('spei.pdf', 'KFAT-MAI-5', '%PDF-1.4 prueba');
        UnbindSubscription(TestAIDocument);

        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::"Customer Payment Receipt", MailboxItem.Kind, 'Es el comprobante de pago de un cliente.');
        Assert.AreEqual(CustomerTok, MailboxItem."Customer No.", 'Encuentra al cliente por su RFC.');
        Assert.AreEqual(InvoiceTok, MailboxItem."Applies-to Invoices", 'Elige la factura que menciona.');
        Assert.AreEqual(BankTok, MailboxItem."Bank Account No.", 'Encuentra la cuenta por los últimos dígitos.');
        Assert.IsTrue(ReceiptMgt.PaymentAnnounced(CustomerTok, InvoiceTok), 'Cobranza ya no le recuerda esa factura.');
        Assert.IsTrue(FindTask('CPC', EntryNo, Task), 'Crea la tarea del cobro.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Mientras aprende, espera a una persona.');

        AgentMgt.Confirm(Task);
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Status::Processed, MailboxItem.Status, 'Al confirmar queda procesado.');
        Assert.AreNotEqual('', MailboxItem."Journal Document No.", 'Deja el cobro en el diario.');
        GenJournalLine.SetRange("Journal Batch Name", BatchTok);
        GenJournalLine.SetRange("Document No.", MailboxItem."Journal Document No.");
        Assert.IsTrue(GenJournalLine.FindFirst(), 'El renglón está en el diario.');
        Assert.AreEqual(1, GenJournalLine.Count(), 'Un solo renglón: la factura cubre todo el pago.');
        Assert.AreEqual(GenJournalLine."Account Type"::Customer, GenJournalLine."Account Type", 'Es un cobro del cliente.');
        Assert.AreEqual(CustomerTok, GenJournalLine."Account No.", 'Del cliente correcto.');
        Assert.AreEqual(-2320, GenJournalLine.Amount, 'Por el importe del comprobante.');
        Assert.AreEqual(InvoiceTok, GenJournalLine."Applies-to Doc. No.", 'Aplicado a la factura.');
        Assert.AreEqual(BankTok, GenJournalLine."Bal. Account No.", 'Contra la cuenta bancaria que recibió.');
        Assert.AreEqual('KFATRASTREO01', GenJournalLine."External Document No.", 'Con la clave de rastreo.');

        // El mismo comprobante otra vez es duplicado.
        BindSubscription(TestAIDocument);
        EntryNo := Payables.ReceiveText('spei-reenviado.pdf', 'KFAT-MAI-6', '%PDF-1.4 prueba');
        UnbindSubscription(TestAIDocument);
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Status::Duplicate, MailboxItem.Status, 'El mismo comprobante no se captura dos veces.');
        GenJournalLine.DeleteAll();
    end;

    [Test]
    procedure UnknownPayerIsAskedAndLearnsFromTheInstruction()
    var
        MailboxItem: Record "KFA Mailbox Item";
        Task: Record "KFA Agent Task";
        EntryNo: Integer;
    begin
        Initialize();
        BindSubscription(TestAIDocument);
        TestAIDocument.SetDocument(PaymentJson('PAGADOR DESCONOCIDO KOSMOS', '', 777.77, '', 'KFATRASTREO02', '[]', 92));
        EntryNo := Payables.ReceiveText('deposito.jpg', 'KFAT-MAI-7', 'imagen de prueba');
        UnbindSubscription(TestAIDocument);

        MailboxItem.Get(EntryNo);
        Assert.AreEqual('', MailboxItem."Customer No.", 'No sabe de qué cliente es.');
        Assert.IsTrue(FindTask('CPC', EntryNo, Task), 'Crea la tarea del cobro.');
        Assert.IsTrue(StrPos(Task."Doubt Reason", 'de qué cliente es') > 0, 'Pregunta de quién es.');

        AgentMgt.GiveInstruction(Task, 'es del cliente ' + CustomerTok + ' y llegó a ' + BankTok);
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(CustomerTok, MailboxItem."Customer No.", 'Aprende el cliente de la instrucción.');
        Assert.AreEqual(BankTok, MailboxItem."Bank Account No.", 'Aprende la cuenta bancaria de la instrucción.');
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Vuelve a esperar la confirmación.');
        Assert.IsTrue(StrPos(Task.Reasoning, 'a cuenta') > 0, 'Sin factura que cuadre, queda a cuenta del cliente.');
    end;

    [Test]
    procedure MailFromTheServiceIsStoredOnceWithTheXmlFirst()
    var
        MailboxItem: Record "KFA Mailbox Item";
        XmlItem: Record "KFA Mailbox Item";
        MailboxPull: Codeunit "KFA Mailbox Pull";
        Base64Convert: Codeunit "Base64 Convert";
        Files: JsonArray;
        Ids: JsonArray;
    begin
        Initialize();
        Files.Add(MailFile('0123456789abcdef01234567', 'C88.xml', Base64Convert.ToBase64(CfdiXml('C', '88', 500, 580, Uuid(25)))));
        Files.Add(MailFile('0123456789abcdef01234568', 'C88.pdf', Base64Convert.ToBase64('%PDF-1.4 prueba')));

        Assert.AreEqual(2, MailboxPull.StoreFiles(Files, Ids), 'Guarda los dos archivos del correo.');
        Assert.AreEqual(2, Ids.Count(), 'Los dos se confirman al servicio.');
        XmlItem.SetRange("Message ID", 'KFAT-MAI-8');
        XmlItem.SetRange("File Name", 'C88.xml');
        XmlItem.FindFirst();
        Assert.AreEqual(XmlItem.Kind::"Vendor Invoice", XmlItem.Kind, 'El XML se procesa como factura del proveedor.');
        Assert.AreEqual('Correo (servicio KOSMOS)', XmlItem.Source, 'Dice que llegó por correo.');
        Assert.AreEqual('facturas@proveedora-ia.mx', XmlItem.Sender, 'Guarda quién lo mandó.');
        MailboxItem.SetRange("Message ID", 'KFAT-MAI-8');
        MailboxItem.SetRange("File Name", 'C88.pdf');
        MailboxItem.FindFirst();
        Assert.AreEqual(MailboxItem.Kind::"PDF Companion", MailboxItem.Kind, 'El PDF llega después de su XML: no se lee con IA.');

        Clear(Ids);
        Assert.AreEqual(0, MailboxPull.StoreFiles(Files, Ids), 'Lo que ya se guardó no se repite.');
        Assert.AreEqual(2, Ids.Count(), 'Pero se vuelve a confirmar para que el servicio lo borre.');
    end;

    local procedure Initialize()
    var
        Setup: Record "KFA Setup";
        Vendor: Record Vendor;
        Customer: Record Customer;
        SourceCustomer: Record Customer;
        BankAccount: Record "Bank Account";
        SourceBank: Record "Bank Account";
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
    begin
        TestAIDocument.SetDocument('');
        if Collections.CompanyRfc() = '' then
            SetCompanyRfc(CompanyRfcTok);

        GenJournalTemplate.SetRange(Type, GenJournalTemplate.Type::General);
        GenJournalTemplate.SetRange(Recurring, false);
        GenJournalTemplate.FindFirst();
        if not GenJournalBatch.Get(GenJournalTemplate.Name, BatchTok) then begin
            GenJournalBatch.Init();
            GenJournalBatch."Journal Template Name" := GenJournalTemplate.Name;
            GenJournalBatch.Name := BatchTok;
            GenJournalBatch.Insert();
        end;
        Setup.GetRecordOnce();
        Setup."AP Amount Tolerance" := 1;
        Setup."Journal Template Name" := GenJournalTemplate.Name;
        Setup."Journal Batch Name" := BatchTok;
        Setup.Modify();

        if not Vendor.Get(VendorTok) then begin
            Vendor.Init();
            Vendor."No." := VendorTok;
            Vendor.Name := 'PROVEEDORA IA KOSMOS';
            Vendor."RFC No." := VendorRfcTok;
            Vendor."E-Mail" := 'facturas@proveedora-ia.mx';
            Vendor.Insert();
        end;
        if not Customer.Get(CustomerTok) then begin
            SourceCustomer.SetFilter("Customer Posting Group", '<>%1', '');
            SourceCustomer.SetFilter("Gen. Bus. Posting Group", '<>%1', '');
            SourceCustomer.SetRange(Blocked, SourceCustomer.Blocked::" ");
            SourceCustomer.SetRange("Currency Code", '');
            SourceCustomer.FindFirst();
            Customer := SourceCustomer;
            Customer."No." := CustomerTok;
            Customer.Name := 'CLIENTE RECIBO KOSMOS';
            Customer."RFC No." := CustomerRfcTok;
            Customer."VAT Registration No." := '';
            Customer."E-Mail" := 'pagos@cliente-recibo.mx';
            Customer."Bill-to Customer No." := '';
            Customer.Insert();
        end;
        if not BankAccount.Get(BankTok) then begin
            SourceBank.SetFilter("Bank Acc. Posting Group", '<>%1', '');
            SourceBank.SetRange("Currency Code", '');
            if not SourceBank.FindFirst() then
                Clear(SourceBank);
            BankAccount.Init();
            BankAccount."No." := BankTok;
            BankAccount.Name := 'Banco de cobros KOSMOS';
            BankAccount."Bank Acc. Posting Group" := SourceBank."Bank Acc. Posting Group";
            BankAccount."Bank Account No." := '012180009876531357';
            BankAccount.Insert();
        end;

        SetLearning(Enum::"KFA Agent Process"::Payables);
        SetLearning(Enum::"KFA Agent Process"::Collections);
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

    local procedure SetCompanyRfc(Rfc: Text)
    var
        CompanyInformation: Record "Company Information";
        CompanyRef: RecordRef;
        FieldIndex: Integer;
    begin
        CompanyInformation.Get();
        CompanyRef.GetTable(CompanyInformation);
        for FieldIndex := 1 to CompanyRef.FieldCount() do
            if CompanyRef.FieldIndex(FieldIndex).Name() in ['RFC Number', 'RFC No.'] then
                CompanyRef.FieldIndex(FieldIndex).Value := Rfc;
        CompanyRef.Modify();
    end;

    /// <summary>Factura abierta del cliente de prueba (sin registrar ventas: el movimiento y su detalle inicial).</summary>
    local procedure NewOpenInvoice(DocumentNo: Code[20]; Amount: Decimal)
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        DetailedEntry: Record "Detailed Cust. Ledg. Entry";
        EntryNo: Integer;
        DetailNo: Integer;
    begin
        CustLedgerEntry.SetRange("Customer No.", CustomerTok);
        CustLedgerEntry.SetRange("Document No.", DocumentNo);
        if not CustLedgerEntry.IsEmpty() then
            exit;
        CustLedgerEntry.Reset();
        if CustLedgerEntry.FindLast() then
            EntryNo := CustLedgerEntry."Entry No.";
        CustLedgerEntry.Init();
        CustLedgerEntry."Entry No." := EntryNo + 1;
        CustLedgerEntry."Customer No." := CustomerTok;
        CustLedgerEntry."Posting Date" := WorkDate() - 20;
        CustLedgerEntry."Due Date" := WorkDate() + 10;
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
        DetailedEntry."Initial Document Type" := CustLedgerEntry."Document Type";
        DetailedEntry."Customer No." := CustomerTok;
        DetailedEntry."Posting Date" := CustLedgerEntry."Posting Date";
        DetailedEntry."Document Type" := CustLedgerEntry."Document Type";
        DetailedEntry."Document No." := DocumentNo;
        DetailedEntry.Amount := Amount;
        DetailedEntry."Amount (LCY)" := Amount;
        DetailedEntry.Insert();
        MarkLedgerEntryAmount(DetailedEntry);
    end;

    /// <summary>Desde BC 22 el importe del movimiento sólo suma los detalles marcados como «Ledger Entry Amount».</summary>
    local procedure MarkLedgerEntryAmount(DetailedEntry: Record "Detailed Cust. Ledg. Entry")
    var
        DetailRef: RecordRef;
        FieldIndex: Integer;
    begin
        DetailRef.GetTable(DetailedEntry);
        DetailRef.Find();
        for FieldIndex := 1 to DetailRef.FieldCount() do
            if DetailRef.FieldIndex(FieldIndex).Name() = 'Ledger Entry Amount' then begin
                DetailRef.FieldIndex(FieldIndex).Value := true;
                DetailRef.Modify();
            end;
    end;

    local procedure InvoiceJson(Series: Text; Folio: Text; FiscalUuid: Text; Subtotal: Decimal; Total: Decimal): Text
    begin
        exit('{"tipo":"factura","confianza":93,"advertencias":[],"pago":{},"factura":{"tipo_comprobante":"I","rfc_emisor":"' + VendorRfcTok +
            '","nombre_emisor":"PROVEEDORA IA KOSMOS","rfc_receptor":"' + Collections.CompanyRfc() + '","serie":"' + Series + '","folio":"' + Folio +
            '","uuid":"' + FiscalUuid + '","fecha":"2026-12-12","subtotal":' + Format(Subtotal, 0, 9) + ',"descuento":0,"total":' + Format(Total, 0, 9) +
            ',"moneda":"MXN","referencias":[]}}');
    end;

    local procedure PaymentJson(PayerName: Text; PayerRfc: Text; Amount: Decimal; Account: Text; Tracking: Text; Invoices: Text; Confidence: Integer): Text
    begin
        exit('{"tipo":"comprobante_pago","confianza":' + Format(Confidence, 0, 9) + ',"advertencias":[],"factura":{},"pago":{"fecha":"2026-12-15","importe":' +
            Format(Amount, 0, 9) + ',"moneda":"MXN","banco_ordenante":"BANCO ORDENANTE","nombre_ordenante":"' + PayerName + '","rfc_ordenante":"' + PayerRfc +
            '","cuenta_ordenante":"","banco_beneficiario":"BANCO DE PRUEBA","nombre_beneficiario":"EMPRESA DE PRUEBA","cuenta_beneficiario":"' + Account +
            '","clave_rastreo":"' + Tracking + '","referencia":"","concepto":"Pago","facturas":' + Invoices + '}}');
    end;

    local procedure MailFile(Id: Text; FileName: Text; ContentBase64: Text): JsonObject
    var
        FileObject: JsonObject;
    begin
        FileObject.Add('id', Id);
        FileObject.Add('recibido', '2026-12-16T15:30:00Z');
        FileObject.Add('de', 'facturas@proveedora-ia.mx');
        FileObject.Add('asunto', 'Factura C88');
        FileObject.Add('idMensaje', 'KFAT-MAI-8');
        FileObject.Add('nombre', FileName);
        FileObject.Add('tipoMedio', '');
        FileObject.Add('contenidoBase64', ContentBase64);
        exit(FileObject);
    end;

    local procedure CfdiXml(Series: Text; Folio: Text; Subtotal: Decimal; Total: Decimal; FiscalUuid: Text): Text
    begin
        exit('<?xml version="1.0" encoding="UTF-8"?>' +
            '<cfdi:Comprobante xmlns:cfdi="http://www.sat.gob.mx/cfd/4" xmlns:tfd="http://www.sat.gob.mx/TimbreFiscalDigital" Version="4.0" ' +
            'Serie="' + Series + '" Folio="' + Folio + '" Fecha="2026-12-12T10:00:00" SubTotal="' + Format(Subtotal, 0, 9) + '" Moneda="MXN" ' +
            'Total="' + Format(Total, 0, 9) + '" TipoDeComprobante="I" MetodoPago="PUE">' +
            '<cfdi:Emisor Rfc="' + VendorRfcTok + '" Nombre="PROVEEDORA IA KOSMOS"/>' +
            '<cfdi:Receptor Rfc="' + Collections.CompanyRfc() + '"/>' +
            '<cfdi:Conceptos><cfdi:Concepto Cantidad="1" Descripcion="Servicio" ValorUnitario="' + Format(Subtotal, 0, 9) + '" Importe="' + Format(Subtotal, 0, 9) + '"/></cfdi:Conceptos>' +
            '<cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="' + LowerCase(FiscalUuid) + '"/></cfdi:Complemento></cfdi:Comprobante>');
    end;

    local procedure Uuid(Number: Integer): Text
    begin
        exit('7C2D3E4F-5061-4B72-9C83-' + PadStr('', 12 - StrLen(Format(Number, 0, 9)), '0') + Format(Number, 0, 9));
    end;

    local procedure FindTask(Kind: Text; EntryNo: Integer; var Task: Record "KFA Agent Task"): Boolean
    begin
        Task.Reset();
        Task.SetRange("Source Reference", Kind + ' ' + Format(EntryNo, 0, 9));
        exit(Task.FindLast());
    end;
}

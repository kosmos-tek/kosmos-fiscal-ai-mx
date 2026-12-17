/// <summary>
/// Cuentas por pagar sin captura y buzón único: la factura del proveedor se empata con lo recibido y, al confirmar, queda
/// la factura de compra lista (nunca registrada); si no cuadra, se redacta el correo de la diferencia; el buzón archiva lo
/// que no es de cuentas por pagar, manda los complementos a su módulo, marca duplicados y pregunta lo que no sabe.
/// </summary>
codeunit 50608 "KFA Payables Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Payables: Codeunit "KFA Payables Mgt";
        Collections: Codeunit "KFA Collections Mgt";
        VendorTok: Label 'KFAT-PAP1', Locked = true;
        VendorRfcTok: Label 'PAP050505XY1', Locked = true;
        UnknownRfcTok: Label 'NUE060606AB1', Locked = true;
        CompanyRfcTok: Label 'KTS010101AA1', Locked = true;
        NoItemErr: Label 'No hay un artículo de inventario con configuración de registro completa para el proveedor de prueba.';

    [Test]
    procedure VendorInvoiceMatchesTheReceiptAndLeavesThePurchaseInvoiceReady()
    var
        MailboxItem: Record "KFA Mailbox Item";
        Task: Record "KFA Agent Task";
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        OrderNo: Code[20];
        ReceiptNo: Code[20];
        EntryNo: Integer;
    begin
        Initialize();
        ReceiptNo := PostReceipt(2, 1500, OrderNo);

        EntryNo := Payables.ReceiveText('F901.xml', 'KFAT-MSG-1', CfdiXml('I', 'F', '901', 3000, 3480, Uuid(1), VendorRfcTok, Collections.CompanyRfc(), 'Pedido ' + OrderNo));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::"Vendor Invoice", MailboxItem.Kind, 'Es una factura de proveedor.');
        Assert.AreEqual(VendorTok, MailboxItem."Vendor No.", 'Encuentra al proveedor por su RFC.');
        Assert.AreEqual(ReceiptNo, MailboxItem."Receipt Nos.", 'Empata con la recepción de la orden que menciona el XML.');
        Assert.AreEqual(MailboxItem.Status::"Needs Attention", MailboxItem.Status, 'Mientras el proceso aprende, espera a una persona.');
        Assert.IsTrue(FindTask(EntryNo, Task), 'La factura llega a la Bandeja KOSMOS AI.');
        Assert.AreEqual(Task.Process::Payables, Task.Process, 'Es una tarea de cuentas por pagar.');
        Assert.IsTrue(Task."Ready To Confirm", 'Cuadra con lo recibido y no hay dudas: se puede confirmar en bloque.');

        AgentMgt.Confirm(Task);
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Status::Processed, MailboxItem.Status, 'Confirmada, queda procesada.');
        Assert.IsTrue(PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, MailboxItem."Purchase Document No."), 'La factura de compra quedó lista.');
        Assert.AreEqual('F901', PurchaseHeader."Vendor Invoice No.", 'Con la serie y el folio del proveedor.');
        Assert.AreEqual(Uuid(1), PurchaseHeader."Fiscal Invoice Number PAC", 'Con el UUID del CFDI.');
        PurchaseLine.SetRange("Document Type", PurchaseHeader."Document Type");
        PurchaseLine.SetRange("Document No.", PurchaseHeader."No.");
        PurchaseLine.SetRange("Receipt No.", ReceiptNo);
        Assert.IsFalse(PurchaseLine.IsEmpty(), 'Trae las líneas de la recepción.');
        PurchaseHeader.CalcFields(Amount);
        Assert.AreEqual(3000, PurchaseHeader.Amount, 'El importe sin IVA es el de lo recibido.');

        EntryNo := Payables.ReceiveText('F901-otra-vez.xml', 'KFAT-MSG-2', CfdiXml('I', 'F', '901', 3000, 3480, Uuid(1), VendorRfcTok, Collections.CompanyRfc(), ''));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Status::Duplicate, MailboxItem.Status, 'La misma factura por segunda vez se marca duplicada.');
    end;

    [Test]
    procedure DifferenceWithTheReceiptDraftsTheEmailToTheVendor()
    var
        MailboxItem: Record "KFA Mailbox Item";
        Task: Record "KFA Agent Task";
        OrderNo: Code[20];
        ReceiptNo: Code[20];
        EntryNo: Integer;
    begin
        Initialize();
        ReceiptNo := PostReceipt(2, 1000, OrderNo);

        EntryNo := Payables.ReceiveText('G77.xml', 'KFAT-MSG-3', CfdiXml('I', 'G', '77', 2100, 2436, Uuid(2), VendorRfcTok, Collections.CompanyRfc(), 'OC ' + OrderNo));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(ReceiptNo, MailboxItem."Receipt Nos.", 'Propone la recepción que menciona el XML.');
        Assert.IsTrue(FindTask(EntryNo, Task), 'La factura llega a la bandeja.');
        Assert.IsFalse(Task."Ready To Confirm", 'Con diferencia no se confirma en bloque.');
        Assert.IsTrue(StrPos(Task.Reasoning, Collections.Money(100)) > 0, 'Dice de cuánto es la diferencia.');
        Assert.IsTrue(StrPos(Task.Reasoning, 'Asunto: Diferencia en la factura G77') > 0, 'Redacta el correo para el proveedor.');
        Assert.IsTrue(StrPos(Task."Doubt Reason", 'No cuadra') > 0, 'La duda explica qué revisar.');
    end;

    [Test]
    procedure SingleMailboxRoutesEachDocumentAndArchivesTheNoise()
    var
        MailboxItem: Record "KFA Mailbox Item";
        PdfEntryNo: Integer;
        EntryNo: Integer;
    begin
        Initialize();

        EntryNo := Payables.ReceiveText('nomina.xml', '', CfdiXml('N', 'N', '1', 1000, 1000, Uuid(3), VendorRfcTok, Collections.CompanyRfc(), ''));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::Payroll, MailboxItem.Kind, 'Reconoce el recibo de nómina.');
        Assert.AreEqual(MailboxItem.Status::Ignored, MailboxItem.Status, 'La nómina no es de cuentas por pagar: se archiva.');

        EntryNo := Payables.ReceiveText('otra-empresa.xml', '', CfdiXml('I', 'X', '1', 500, 580, Uuid(4), VendorRfcTok, 'OTR990909ZZ9', ''));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::"Not For Us", MailboxItem.Kind, 'Está a nombre de otra empresa.');
        Assert.AreEqual(MailboxItem.Status::Ignored, MailboxItem.Status, 'Se archiva sin ruido.');

        EntryNo := Payables.ReceiveText('nuestra.xml', '', CfdiXml('I', 'A', '1', 500, 580, Uuid(5), Collections.CompanyRfc(), 'CLI010101AB1', ''));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::"Own Document", MailboxItem.Kind, 'La emitió esta empresa.');
        Assert.AreEqual(MailboxItem.Status::Ignored, MailboxItem.Status, 'Se archiva.');

        EntryNo := Payables.ReceiveText('complemento.xml', '', ComplementXml(777.77, Uuid(6)));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::"Vendor Payment Complement", MailboxItem.Kind, 'El complemento va a Complementos de pago de proveedores.');
        Assert.AreEqual(MailboxItem.Status::"Needs Attention", MailboxItem.Status, 'No hay un pago por ese importe: necesita atención.');
        Assert.IsTrue(StrPos(MailboxItem.Note, 'pago pendiente de complemento') > 0, 'Dice por qué no se registró.');

        PdfEntryNo := Payables.ReceiveText('factura.pdf', 'KFAT-MSG-9', '%PDF-1.4 prueba');
        MailboxItem.Get(PdfEntryNo);
        Assert.AreEqual(MailboxItem.Kind::"PDF Without XML", MailboxItem.Kind, 'Un PDF solo se señala.');
        Assert.AreEqual(MailboxItem.Status::"Needs Attention", MailboxItem.Status, 'Hay que pedir el XML.');
        Payables.ReceiveText('factura.xml', 'KFAT-MSG-9', CfdiXml('N', 'N', '2', 900, 900, Uuid(7), VendorRfcTok, Collections.CompanyRfc(), ''));
        MailboxItem.Get(PdfEntryNo);
        Assert.AreEqual(MailboxItem.Kind::"PDF Companion", MailboxItem.Kind, 'Cuando llega su XML en el mismo correo, el PDF ya tiene pareja.');
        Assert.AreEqual(MailboxItem.Status::Processed, MailboxItem.Status, 'Ya no necesita atención.');

        EntryNo := Payables.ReceiveText('leeme.txt', '', 'hola');
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Status::Ignored, MailboxItem.Status, 'Lo que no es XML ni PDF se archiva.');
    end;

    [Test]
    procedure UnknownVendorIsAskedAndLearnsFromTheInstruction()
    var
        MailboxItem: Record "KFA Mailbox Item";
        Task: Record "KFA Agent Task";
        EntryNo: Integer;
    begin
        Initialize();
        EntryNo := Payables.ReceiveText('H5.xml', '', CfdiXml('I', 'H', '5', 1200, 1392, Uuid(8), UnknownRfcTok, Collections.CompanyRfc(), ''));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual('', MailboxItem."Vendor No.", 'El RFC no está dado de alta.');
        Assert.IsTrue(FindTask(EntryNo, Task), 'Pregunta en la bandeja.');
        Assert.IsTrue(StrPos(Task."Doubt Reason", UnknownRfcTok) > 0, 'La duda dice qué RFC dar de alta.');

        AgentMgt.GiveInstruction(Task, 'es del proveedor ' + VendorTok);
        MailboxItem.Get(EntryNo);
        Task.Get(Task."Entry No.");
        Assert.AreEqual(VendorTok, MailboxItem."Vendor No.", 'Aprende de la instrucción.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Vuelve a la bandeja con la propuesta corregida.');
        Assert.IsTrue(StrPos(Task.Reasoning, VendorTok) > 0, 'La razón ya trae al proveedor.');
    end;

    [Test]
    procedure VendorCreditMemoLeavesTheCreditMemoReady()
    var
        MailboxItem: Record "KFA Mailbox Item";
        Task: Record "KFA Agent Task";
        PurchaseHeader: Record "Purchase Header";
        EntryNo: Integer;
    begin
        Initialize();
        EntryNo := Payables.ReceiveText('NC12.xml', '', CfdiXml('E', 'NC', '12', 300, 348, Uuid(9), VendorRfcTok, Collections.CompanyRfc(), ''));
        MailboxItem.Get(EntryNo);
        Assert.AreEqual(MailboxItem.Kind::"Vendor Credit Memo", MailboxItem.Kind, 'Es una nota de crédito del proveedor.');
        Assert.IsTrue(FindTask(EntryNo, Task), 'Llega a la bandeja.');

        AgentMgt.Confirm(Task);
        MailboxItem.Get(EntryNo);
        Assert.IsTrue(PurchaseHeader.Get(PurchaseHeader."Document Type"::"Credit Memo", MailboxItem."Purchase Document No."), 'La nota de crédito de compra quedó lista.');
        Assert.AreEqual('NC12', PurchaseHeader."Vendor Cr. Memo No.", 'Con la serie y el folio del proveedor.');
        Assert.AreEqual(Uuid(9), PurchaseHeader."Fiscal Invoice Number PAC", 'Con el UUID.');
    end;

    local procedure Initialize()
    var
        Setup: Record "KFA Setup";
        Vendor: Record Vendor;
        SourceVendor: Record Vendor;
        Autonomy: Record "KFA Autonomy";
        AutonomyMgt: Codeunit "KFA Autonomy Mgt";
    begin
        Setup.GetRecordOnce();
        Setup."AP Amount Tolerance" := 1;
        Setup.Modify();
        if Collections.CompanyRfc() = '' then
            SetCompanyRfc(CompanyRfcTok);

        if not Vendor.Get(VendorTok) then begin
            SourceVendor.SetFilter("Gen. Bus. Posting Group", '<>%1', '');
            SourceVendor.SetFilter("Vendor Posting Group", '<>%1', '');
            SourceVendor.SetFilter("VAT Bus. Posting Group", '<>%1', '');
            SourceVendor.SetRange(Blocked, SourceVendor.Blocked::" ");
            SourceVendor.SetRange("Currency Code", '');
            SourceVendor.FindFirst();
            Vendor := SourceVendor;
            Vendor."No." := VendorTok;
            Vendor.Name := 'PROVEEDORA CUENTAS POR PAGAR KOSMOS';
            Vendor."RFC No." := VendorRfcTok;
            Vendor."VAT Registration No." := '';
            Vendor."E-Mail" := 'facturas@proveedora-cxp.mx';
            Vendor."Pay-to Vendor No." := '';
            Vendor."Location Code" := '';
            Vendor."Prepayment %" := 0;
            Vendor."Prices Including VAT" := false;
            Vendor."Invoice Disc. Code" := '';
            Vendor.Insert();
        end;

        AutonomyMgt.GetOrCreate(Enum::"KFA Agent Process"::Payables, Autonomy);
        Autonomy."Current Streak" := 0;
        Autonomy."Sample %" := 0;
        Autonomy."AI Fingerprint" := AutonomyMgt.CurrentFingerprint();
        Autonomy.Mode := Autonomy.Mode::Learning;
        Autonomy.Modify();
    end;

    /// <summary>El campo del RFC de la empresa cambió de nombre en BC 25: se pone por nombre para servir en las dos.</summary>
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

    /// <summary>Orden de compra recibida y sin facturar del proveedor de prueba. Devuelve la recepción.</summary>
    local procedure PostReceipt(Quantity: Decimal; UnitCost: Decimal; var OrderNo: Code[20]): Code[20]
    var
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        PurchRcptHeader: Record "Purch. Rcpt. Header";
        Item: Record Item;
        LocationCode: Code[10];
    begin
        FindItem(Item, LocationCode);
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Order;
        PurchaseHeader.Insert(true);
        PurchaseHeader.Validate("Buy-from Vendor No.", VendorTok);
        PurchaseHeader.Validate("Posting Date", WorkDate());
        PurchaseHeader.Validate("Location Code", LocationCode);
        PurchaseHeader.Modify(true);

        PurchaseLine.Init();
        PurchaseLine."Document Type" := PurchaseHeader."Document Type";
        PurchaseLine."Document No." := PurchaseHeader."No.";
        PurchaseLine."Line No." := 10000;
        PurchaseLine.Validate(Type, PurchaseLine.Type::Item);
        PurchaseLine.Validate("No.", Item."No.");
        PurchaseLine.Validate(Quantity, Quantity);
        PurchaseLine.Validate("Direct Unit Cost", UnitCost);
        PurchaseLine.Insert(true);

        PurchaseHeader.Get(PurchaseHeader."Document Type", PurchaseHeader."No.");
        PurchaseHeader.Receive := true;
        PurchaseHeader.Invoice := false;
        Codeunit.Run(Codeunit::"Purch.-Post", PurchaseHeader);

        OrderNo := PurchaseHeader."No.";
        PurchRcptHeader.SetRange("Order No.", OrderNo);
        PurchRcptHeader.FindFirst();
        exit(PurchRcptHeader."No.");
    end;

    /// <summary>Un artículo de inventario que se puede comprar y recibir con el proveedor de prueba, sin lotes ni ubicaciones.</summary>
    local procedure FindItem(var Item: Record Item; var LocationCode: Code[10])
    var
        Vendor: Record Vendor;
        InventorySetup: Record "Inventory Setup";
        Location: Record Location;
        GeneralPostingSetup: Record "General Posting Setup";
        VATPostingSetup: Record "VAT Posting Setup";
        InventoryPostingSetup: Record "Inventory Posting Setup";
        ItemVariant: Record "Item Variant";
    begin
        Vendor.Get(VendorTok);
        LocationCode := '';
        if InventorySetup.Get() and InventorySetup."Location Mandatory" then begin
            Location.SetRange("Require Receive", false);
            Location.SetRange("Require Put-away", false);
            Location.SetRange("Bin Mandatory", false);
            Location.SetRange("Use As In-Transit", false);
            Location.SetRange("Directed Put-away and Pick", false);
            Location.FindFirst();
            LocationCode := Location.Code;
        end;
        Item.SetRange(Type, Item.Type::Inventory);
        Item.SetRange(Blocked, false);
        Item.SetRange("Purchasing Blocked", false);
        Item.SetFilter("Costing Method", '<>%1', Item."Costing Method"::Specific);
        Item.SetRange("Item Tracking Code", '');
        Item.SetFilter("Gen. Prod. Posting Group", '<>%1', '');
        Item.SetFilter("VAT Prod. Posting Group", '<>%1', '');
        Item.SetFilter("Inventory Posting Group", '<>%1', '');
        Item.SetFilter("Base Unit of Measure", '<>%1', '');
        Item.FindSet();
        repeat
            ItemVariant.SetRange("Item No.", Item."No.");
            if ItemVariant.IsEmpty() and
               GeneralPostingSetup.Get(Vendor."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group") and
               VATPostingSetup.Get(Vendor."VAT Bus. Posting Group", Item."VAT Prod. Posting Group") and
               InventoryPostingSetup.Get(LocationCode, Item."Inventory Posting Group")
            then
                if (GeneralPostingSetup."Purch. Account" <> '') and (InventoryPostingSetup."Inventory Account" <> '') then
                    exit;
        until Item.Next() = 0;
        Error(NoItemErr);
    end;

    local procedure CfdiXml(DocumentType: Text; Series: Text; Folio: Text; Subtotal: Decimal; Total: Decimal; FiscalUuid: Text; IssuerRfc: Text; ReceiverRfc: Text; Description: Text): Text
    begin
        exit('<?xml version="1.0" encoding="UTF-8"?>' +
            '<cfdi:Comprobante xmlns:cfdi="http://www.sat.gob.mx/cfd/4" xmlns:tfd="http://www.sat.gob.mx/TimbreFiscalDigital" Version="4.0" ' +
            'Serie="' + Series + '" Folio="' + Folio + '" Fecha="2026-12-10T10:00:00" SubTotal="' + Format(Subtotal, 0, 9) + '" Moneda="MXN" ' +
            'Total="' + Format(Total, 0, 9) + '" TipoDeComprobante="' + DocumentType + '" MetodoPago="PPD">' +
            '<cfdi:Emisor Rfc="' + IssuerRfc + '" Nombre="EMISOR DE PRUEBA"/>' +
            '<cfdi:Receptor Rfc="' + ReceiverRfc + '"/>' +
            '<cfdi:Conceptos><cfdi:Concepto Cantidad="1" Descripcion="' + Description + ' material" ValorUnitario="' + Format(Subtotal, 0, 9) + '" Importe="' + Format(Subtotal, 0, 9) + '"/></cfdi:Conceptos>' +
            '<cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="' + LowerCase(FiscalUuid) + '"/></cfdi:Complemento></cfdi:Comprobante>');
    end;

    local procedure ComplementXml(Amount: Decimal; FiscalUuid: Text): Text
    begin
        exit('<?xml version="1.0" encoding="UTF-8"?>' +
            '<cfdi:Comprobante xmlns:cfdi="http://www.sat.gob.mx/cfd/4" xmlns:pago20="http://www.sat.gob.mx/Pagos20" ' +
            'xmlns:tfd="http://www.sat.gob.mx/TimbreFiscalDigital" Version="4.0" TipoDeComprobante="P" SubTotal="0" Total="0" Moneda="XXX">' +
            '<cfdi:Emisor Rfc="' + VendorRfcTok + '" Nombre="PROVEEDORA CUENTAS POR PAGAR KOSMOS"/>' +
            '<cfdi:Receptor Rfc="' + Collections.CompanyRfc() + '"/>' +
            '<cfdi:Complemento><pago20:Pagos Version="2.0"><pago20:Pago FechaPago="2026-12-01T12:00:00" MonedaP="MXN" Monto="' + Format(Amount, 0, 9) + '"/></pago20:Pagos>' +
            '<tfd:TimbreFiscalDigital Version="1.1" UUID="' + LowerCase(FiscalUuid) + '"/></cfdi:Complemento></cfdi:Comprobante>');
    end;

    local procedure Uuid(Number: Integer): Text
    begin
        exit('6B1C2D3E-4F50-4A61-8B72-' + PadStr('', 12 - StrLen(Format(Number, 0, 9)), '0') + Format(Number, 0, 9));
    end;

    local procedure FindTask(EntryNo: Integer; var Task: Record "KFA Agent Task"): Boolean
    begin
        Task.Reset();
        Task.SetRange("Source Reference", 'CXP ' + Format(EntryNo, 0, 9));
        exit(Task.FindLast());
    end;
}

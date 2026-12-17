/// <summary>
/// Cobranza y complementos de pago.
/// - Complementos de clientes: cada cobro que liquida facturas a crédito (PPD) y no tiene complemento timbrado llega a la
///   Bandeja KOSMOS AI con la fecha límite del SAT (día 5 del mes siguiente al pago). Timbrar lo decide una persona.
/// - Cobranza: facturas vencidas y, para clientes que suelen pagar tarde, facturas por vencer. El asistente redacta el
///   recordatorio y lo manda por correo con el XML y el PDF de la factura al confirmar (o solo, si ya ganó autonomía).
/// - Complementos de proveedores: cada pago a facturas PPD de un proveedor espera su complemento. El asistente lo pide
///   y, si la empresa lo configura, detiene el siguiente pago a ese proveedor hasta recibirlo.
/// La cola de proyectos corre la revisión una vez al día (OnRun).
/// </summary>
codeunit 50530 "KFA Collections Mgt"
{
    Permissions = tabledata "KFA Agent Task" = rm,
                  tabledata "KFA Vendor Complement" = rimd,
                  tabledata "Cust. Ledger Entry" = r,
                  tabledata "Detailed Cust. Ledg. Entry" = r,
                  tabledata "Vendor Ledger Entry" = r,
                  tabledata "Detailed Vendor Ledg. Entry" = r,
                  tabledata "Sales Invoice Header" = r,
                  tabledata "Purch. Inv. Header" = r;

    trigger OnRun()
    begin
        Scan();
    end;

    var
        CustomerComplementTok: Label 'REP', Locked = true;
        ReminderTok: Label 'COB', Locked = true;
        PreventiveTok: Label 'COBP', Locked = true;
        VendorComplementTok: Label 'REPP', Locked = true;
        SourceTok: Label '%1 %2', Locked = true;
        PpdTok: Label 'PPD', Locked = true;
        RulesProviderTok: Label 'Reglas KOSMOS';
        ComplementTitleTok: Label 'Timbrar complemento de pago %1 · %2 · %3', Comment = '%1 = pago, %2 = cliente, %3 = importe';
        ComplementReasonTok: Label 'El cobro %1 de %2 %3 por %4 liquida facturas a crédito (PPD): %5. El SAT pide el complemento de pago a más tardar el %6.', Comment = '%1 = pago, %2 = cliente, %3 = nombre, %4 = importe, %5 = facturas, %6 = fecha límite';
        StampByPersonTok: Label 'Timbrar el complemento lo decide una persona: confirma la tarea para abrir el timbrado de Business Central.';
        ReminderTitleTok: Label 'Recordar pago a %1 · factura %2 · %3', Comment = '%1 = cliente, %2 = factura, %3 = importe';
        OverdueWhyTok: Label 'La factura %1 venció el %2 (hace %3 días) y debe %4.', Comment = '%1 = factura, %2 = fecha, %3 = días, %4 = importe';
        PreventiveWhyTok: Label '%1 paga en promedio %2 días tarde y la factura %3 vence el %4: conviene recordarle antes.', Comment = '%1 = cliente, %2 = días, %3 = factura, %4 = fecha';
        DraftTok: Label 'Para: %1\Asunto: %2\\%3', Comment = '%1 = correo, %2 = asunto, %3 = cuerpo';
        OverdueSubjectTok: Label 'Factura %1 vencida: %2', Comment = '%1 = factura, %2 = importe';
        PreventiveSubjectTok: Label 'Recordatorio: la factura %1 vence el %2', Comment = '%1 = factura, %2 = fecha';
        OverdueBodyTok: Label 'Hola, %1:\\Te escribimos porque la factura %2 por %3 venció el %4 y sigue pendiente un saldo de %5.\\Si ya la pagaste, mándanos el comprobante y la aplicamos. Si tienes alguna duda, responde este correo.\\Te adjuntamos el XML y el PDF de la factura.\\Gracias,\%6', Comment = '%1 = cliente, %2 = factura, %3 = total, %4 = vencimiento, %5 = saldo, %6 = empresa';
        PreventiveBodyTok: Label 'Hola, %1:\\Te recordamos que la factura %2 por %3 vence el %4.\\Si ya la programaste, gracias. Si tienes alguna duda, responde este correo.\\Te adjuntamos el XML y el PDF de la factura.\\Gracias,\%5', Comment = '%1 = cliente, %2 = factura, %3 = saldo, %4 = vencimiento, %5 = empresa';
        NoCustomerEmailTok: Label 'El cliente %1 no tiene correo: captúralo en su ficha y confirma la tarea para mandar el recordatorio.', Comment = '%1 = cliente';
        SentTok: Label 'Correo a %1', Comment = '%1 = correo';
        VendorAskTitleTok: Label 'Pedir complemento a %1 · pago %2 · %3', Comment = '%1 = proveedor, %2 = pago, %3 = importe';
        VendorAskWhyTok: Label 'El pago %1 del %2 por %3 liquidó facturas a crédito (PPD) de %4: %5. Han pasado %6 días y no ha llegado su complemento de pago.', Comment = '%1 = pago, %2 = fecha, %3 = importe, %4 = proveedor, %5 = facturas, %6 = días';
        VendorSubjectTok: Label 'Complemento de pago pendiente: pago %1 por %2', Comment = '%1 = pago, %2 = importe';
        VendorBodyTok: Label 'Hola, %1:\\El %2 te pagamos %3 de las facturas %4 y todavía no recibimos el complemento de pago (CFDI tipo P).\\Por favor timbra el complemento y mándanos el XML respondiendo este correo.\\Gracias,\%5', Comment = '%1 = proveedor, %2 = fecha, %3 = importe, %4 = facturas, %5 = empresa';
        NoVendorEmailTok: Label 'El proveedor %1 no tiene correo: captúralo en su ficha y confirma la tarea para pedir el complemento.', Comment = '%1 = proveedor';
        NoEmailAccountTok: Label 'No hay una cuenta de correo configurada en Business Central para mandar el correo.';
        SendFailedTok: Label 'No se pudo mandar el correo: %1', Comment = '%1 = error';
        StampedTok: Label 'El cobro ya tiene su complemento timbrado (%1).', Comment = '%1 = folio fiscal';
        ComplementNotNeededTok: Label 'El cobro ya no liquida facturas a crédito (se desaplicó o se reversó).';
        PaidTok: Label 'La factura ya se pagó.';
        ReceivedTok: Label 'El proveedor ya mandó el complemento (%1).', Comment = '%1 = UUID';
        ReminderNotNeededTok: Label 'Ya no hace falta: la factura ya no está por vencer o el cliente ya no paga tarde.';
        StampNeedsScreenErr: Label 'El complemento de pago del cobro %1 se timbra desde Business Central: abre Movimientos de clientes, elige el cobro y pulsa Solicitar timbre.', Comment = '%1 = pago';
        NotStampedErr: Label 'El cobro %1 todavía no tiene complemento timbrado. Elige «Solicitar timbre» en la ventana del timbrado o revisa el error del PAC en Movimientos de clientes.', Comment = '%1 = pago';
        NoEmailAccountErr: Label 'No hay una cuenta de correo configurada en Business Central. Configúrala en Cuentas de correo electrónico y vuelve a confirmar la tarea.';
        NoCustomerEmailErr: Label 'El cliente %1 no tiene correo. Captúralo en su ficha y vuelve a confirmar la tarea.', Comment = '%1 = cliente';
        NoVendorEmailErr: Label 'El proveedor %1 no tiene correo. Captúralo en su ficha y vuelve a confirmar la tarea.', Comment = '%1 = proveedor';
        SendFailedErr: Label 'No se pudo mandar el correo: %1. Revisa la cuenta de correo y vuelve a confirmar la tarea.', Comment = '%1 = error';
        EntryMissingErr: Label 'Ya no existe el movimiento %1.', Comment = '%1 = movimiento';
        BlockedPaymentErr: Label 'No se puede pagar al proveedor %1: tiene %2 complemento(s) de pago pendiente(s) desde hace más de %3 días (el más antiguo es del pago %4 del %5). Sube el XML del complemento en Complementos de pago de proveedores o márcalo como recibido.', Comment = '%1 = proveedor, %2 = cuántos, %3 = días, %4 = pago, %5 = fecha';
        InvalidXmlErr: Label 'El archivo no es un XML válido de CFDI. Sube el XML del complemento de pago que timbró el proveedor.';
        NotComplementErr: Label 'El CFDI es de tipo %1, no un complemento de pago (tipo P). Sube el XML del complemento de pago.', Comment = '%1 = tipo';
        OtherCompanyErr: Label 'El complemento está a nombre del RFC %1 y esta empresa es %2. Revisa que sea el archivo correcto.', Comment = '%1 = receptor, %2 = RFC de la empresa';
        UnknownVendorErr: Label 'No hay un proveedor con el RFC %1. Captura el RFC en la ficha del proveedor y vuelve a subir el XML.', Comment = '%1 = RFC';
        AlreadyRegisteredErr: Label 'El complemento %1 ya se registró para el pago %2.', Comment = '%1 = UUID, %2 = pago';
        NoPendingPaymentErr: Label 'El proveedor %1 no tiene un pago pendiente de complemento por %2. Revisa el importe o pulsa Revisar ahora para traer sus pagos recientes.', Comment = '%1 = proveedor, %2 = importe';
        MissingUuidErr: Label 'El XML no trae el timbre fiscal (UUID). Sube el XML timbrado, no el borrador.';
        UuidRequiredErr: Label 'Escribe el UUID del complemento (36 caracteres) para dejar constancia.';
        ComplementLoggedTok: Label 'COMPLEMENTO_PROVEEDOR', Locked = true;
        ComplementLogTok: Label 'Pago %1 · UUID %2', Locked = true;
        AmountFormatTok: Label '<Precision,2:2><Standard Format,0>', Locked = true;
        MoneyTok: Label '$%1', Locked = true;
        MonthsTok: Label 'ene,feb,mar,abr,may,jun,jul,ago,sep,oct,nov,dic', Locked = true;
        DateTok: Label '%1 %2 %3', Locked = true;
        SeparatorTok: Label ', ', Locked = true;
        PaymentLookBackTok: Label '<-CM-1M>', Locked = true;
        VendorLookBackTok: Label '<-90D>', Locked = true;
        DeadlineTok: Label '<CM+5D>', Locked = true;
        LateWindowTok: Label '<-1Y>', Locked = true;

    /// <summary>Revisión completa: complementos de clientes, recordatorios y complementos de proveedores.</summary>
    procedure Scan()
    begin
        ScanCustomerComplements();
        ScanReminders();
        ScanVendorComplements();
    end;

    // ───────────── Complementos de clientes ─────────────

    procedure ScanCustomerComplements()
    var
        Payment: Record "Cust. Ledger Entry";
        AgentTask: Record "KFA Agent Task";
        Invoices: Text;
    begin
        CloseCustomerComplementTasks();
        Payment.SetRange("Document Type", Payment."Document Type"::Payment);
        Payment.SetRange(Reversed, false);
        Payment.SetFilter("Posting Date", '%1..', CalcDate(PaymentLookBackTok, WorkDate()));
        Payment.SetRange("Date/Time Stamped", '');
        if Payment.FindSet() then
            repeat
                if not TaskExists(Source(CustomerComplementTok, Payment."Entry No."), AgentTask) then begin
                    Invoices := CustomerPpdInvoices(Payment."Entry No.");
                    if Invoices <> '' then
                        CreateCustomerComplementTask(Payment, Invoices);
                end;
            until Payment.Next() = 0;
    end;

    /// <summary>Fecha límite del SAT para el complemento: día 5 del mes siguiente al pago.</summary>
    procedure ComplementDeadline(PaymentDate: Date): Date
    begin
        exit(CalcDate(DeadlineTok, PaymentDate));
    end;

    /// <summary>Facturas PPD que liquidó el cobro, separadas por coma. Vacío si no liquidó ninguna.</summary>
    procedure CustomerPpdInvoices(PaymentEntryNo: Integer): Text
    var
        Detailed: Record "Detailed Cust. Ledg. Entry";
        Invoice: Record "Cust. Ledger Entry";
        Invoices: Text;
    begin
        // El cobro se aplicó a las facturas…
        Detailed.SetRange("Applied Cust. Ledger Entry No.", PaymentEntryNo);
        Detailed.SetRange("Entry Type", Detailed."Entry Type"::Application);
        Detailed.SetRange(Unapplied, false);
        Detailed.SetRange("Initial Document Type", Detailed."Initial Document Type"::Invoice);
        if Detailed.FindSet() then
            repeat
                if Invoice.Get(Detailed."Cust. Ledger Entry No.") then
                    if IsCustomerPpd(Invoice) then
                        Invoices := AddItem(Invoices, Invoice."Document No.");
            until Detailed.Next() = 0;
        // …o las facturas se aplicaron al cobro.
        Detailed.Reset();
        Detailed.SetRange("Cust. Ledger Entry No.", PaymentEntryNo);
        Detailed.SetRange("Entry Type", Detailed."Entry Type"::Application);
        Detailed.SetRange(Unapplied, false);
        if Detailed.FindSet() then
            repeat
                if Detailed."Applied Cust. Ledger Entry No." <> PaymentEntryNo then
                    if Invoice.Get(Detailed."Applied Cust. Ledger Entry No.") then
                        if (Invoice."Document Type" = Invoice."Document Type"::Invoice) and IsCustomerPpd(Invoice) then
                            Invoices := AddItem(Invoices, Invoice."Document No.");
            until Detailed.Next() = 0;
        exit(Invoices);
    end;

    local procedure IsCustomerPpd(Invoice: Record "Cust. Ledger Entry"): Boolean
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SatTerm: Code[10];
    begin
        if SalesInvoiceHeader.Get(Invoice."Document No.") then
            SatTerm := SatPaymentTerm(SalesInvoiceHeader."Payment Terms Code");
        if SatTerm <> '' then
            exit(SatTerm = PpdTok);
        exit(Invoice."Due Date" > Invoice."Posting Date");
    end;

    local procedure CreateCustomerComplementTask(Payment: Record "Cust. Ledger Entry"; Invoices: Text)
    var
        AgentTask: Record "KFA Agent Task";
        Customer: Record Customer;
        AgentMgt: Codeunit "KFA Agent Mgt";
        Deadline: Date;
        PaidAmount: Decimal;
    begin
        if not Customer.Get(Payment."Customer No.") then
            Clear(Customer);
        Payment.CalcFields(Amount);
        PaidAmount := Abs(Payment.Amount);
        Deadline := ComplementDeadline(Payment."Posting Date");
        AgentTask.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::"Payment Complement",
            StrSubstNo(ComplementTitleTok, Payment."Document No.", Customer.Name, Money(PaidAmount)),
            Source(CustomerComplementTok, Payment."Entry No."), PaidAmount, 100,
            StrSubstNo(ComplementReasonTok, Payment."Document No.", Payment."Customer No.", Customer.Name, Money(PaidAmount), Invoices, MxDate(Deadline)),
            RulesProviderTok, ''));
        AgentTask."Due Date" := Deadline;
        AgentTask."Result Reference" := Payment."Document No.";
        AgentTask.Modify();
        AgentMgt.SendToPerson(AgentTask, StampByPersonTok);
    end;

    local procedure CloseCustomerComplementTasks()
    var
        AgentTask: Record "KFA Agent Task";
        Payment: Record "Cust. Ledger Entry";
        AgentMgt: Codeunit "KFA Agent Mgt";
        EntryNo: Integer;
    begin
        OpenTasks(CustomerComplementTok, AgentTask);
        if AgentTask.FindSet() then
            repeat
                if EntryOf(AgentTask, CustomerComplementTok, EntryNo) then
                    if not Payment.Get(EntryNo) then
                        AgentMgt.Stop(AgentTask, ComplementNotNeededTok)
                    else
                        if Payment."Date/Time Stamped" <> '' then
                            AgentMgt.Stop(AgentTask, StrSubstNo(StampedTok, Payment."Fiscal Invoice Number PAC"))
                        else
                            if Payment.Reversed or (CustomerPpdInvoices(EntryNo) = '') then
                                AgentMgt.Stop(AgentTask, ComplementNotNeededTok);
            until AgentTask.Next() = 0;
    end;

    // ───────────── Cobranza ─────────────

    /// <summary>Recordatorios de facturas vencidas y por vencer. No se le recuerda a quien ya mandó su comprobante de pago.</summary>
    procedure ScanReminders()
    var
        Setup: Record "KFA Setup";
        Invoice: Record "Cust. Ledger Entry";
        ReceiptMgt: Codeunit "KFA Customer Receipt Mgt";
    begin
        Setup.GetRecordOnce();
        CloseReminderTasks(Setup);
        Invoice.SetRange(Open, true);
        Invoice.SetRange("Document Type", Invoice."Document Type"::Invoice);
        Invoice.SetAutoCalcFields("Remaining Amount");
        if Setup."Overdue Reminder Every (Days)" > 0 then begin
            Invoice.SetFilter("Due Date", '<%1', WorkDate());
            if Invoice.FindSet() then
                repeat
                    if (Invoice."Remaining Amount" > 0) and ReminderDue(Source(ReminderTok, Invoice."Entry No."), Setup."Overdue Reminder Every (Days)") then
                        if not ReceiptMgt.PaymentAnnounced(Invoice."Customer No.", Invoice."Document No.") then
                            CreateReminderTask(Invoice, false, 0);
                until Invoice.Next() = 0;
        end;
        if Setup."Reminder Days Before Due" > 0 then begin
            Invoice.SetRange("Due Date", WorkDate(), WorkDate() + Setup."Reminder Days Before Due");
            if Invoice.FindSet() then
                repeat
                    if Invoice."Remaining Amount" > 0 then
                        if IsLateCustomer(Invoice."Customer No.", Setup."Late Customer Days") then
                            if ReminderDue(Source(PreventiveTok, Invoice."Entry No."), 0) then
                                if not ReceiptMgt.PaymentAnnounced(Invoice."Customer No.", Invoice."Document No.") then
                                    CreateReminderTask(Invoice, true, AverageDaysLate(Invoice."Customer No."));
                until Invoice.Next() = 0;
        end;
    end;

    /// <summary>Promedio de días de atraso de las facturas que el cliente pagó en los últimos 12 meses.</summary>
    procedure AverageDaysLate(CustomerNo: Code[20]): Decimal
    var
        Closed: Record "Cust. Ledger Entry";
        TotalDays: Integer;
        Invoices: Integer;
    begin
        Closed.SetRange("Customer No.", CustomerNo);
        Closed.SetRange("Document Type", Closed."Document Type"::Invoice);
        Closed.SetRange(Open, false);
        Closed.SetFilter("Closed at Date", '%1..', CalcDate(LateWindowTok, WorkDate()));
        if Closed.FindSet() then
            repeat
                if Closed."Due Date" <> 0D then begin
                    Invoices += 1;
                    if Closed."Closed at Date" > Closed."Due Date" then
                        TotalDays += Closed."Closed at Date" - Closed."Due Date";
                end;
            until Closed.Next() = 0;
        if Invoices = 0 then
            exit(0);
        exit(Round(TotalDays / Invoices, 0.1));
    end;

    local procedure IsLateCustomer(CustomerNo: Code[20]; LateDays: Integer): Boolean
    var
        Closed: Record "Cust. Ledger Entry";
    begin
        Closed.SetRange("Customer No.", CustomerNo);
        Closed.SetRange("Document Type", Closed."Document Type"::Invoice);
        Closed.SetRange(Open, false);
        if Closed.IsEmpty() then
            exit(false);
        exit(AverageDaysLate(CustomerNo) >= LateDays);
    end;

    /// <summary>No hay un recordatorio abierto y el último se preparó hace al menos «cada cuántos días» (0 = sólo una vez).</summary>
    local procedure ReminderDue(SourceReference: Text; EveryDays: Integer): Boolean
    var
        AgentTask: Record "KFA Agent Task";
    begin
        AgentTask.SetRange("Source Reference", CopyStr(SourceReference, 1, MaxStrLen(AgentTask."Source Reference")));
        if not AgentTask.FindLast() then
            exit(true);
        if AgentTask.Status in [AgentTask.Status::New, AgentTask.Status::Working, AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval"] then
            exit(false);
        if EveryDays <= 0 then
            exit(false);
        exit(AgentTask."Due Date" + EveryDays <= WorkDate());
    end;

    local procedure CreateReminderTask(Invoice: Record "Cust. Ledger Entry"; Preventive: Boolean; DaysLate: Decimal)
    var
        AgentTask: Record "KFA Agent Task";
        Customer: Record Customer;
        AgentMgt: Codeunit "KFA Agent Mgt";
        Problems: List of [Text];
        Why: Text;
        Subject: Text;
        Body: Text;
        Kind: Text;
        Doubt: Text;
    begin
        if not Customer.Get(Invoice."Customer No.") then
            Clear(Customer);
        ReminderText(Invoice, Preventive, Subject, Body);
        if Preventive then begin
            Kind := PreventiveTok;
            Why := StrSubstNo(PreventiveWhyTok, Customer.Name, DaysLate, Invoice."Document No.", MxDate(Invoice."Due Date"));
        end else begin
            Kind := ReminderTok;
            Why := StrSubstNo(OverdueWhyTok, Invoice."Document No.", MxDate(Invoice."Due Date"), WorkDate() - Invoice."Due Date", Money(Invoice."Remaining Amount"));
        end;
        AgentTask.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::Collections,
            StrSubstNo(ReminderTitleTok, Customer.Name, Invoice."Document No.", Money(Invoice."Remaining Amount")),
            Source(Kind, Invoice."Entry No."), Invoice."Remaining Amount", 90,
            Why + NewLine() + NewLine() + Lines(StrSubstNo(DraftTok, Customer."E-Mail", Subject, Body)), RulesProviderTok, ''));
        AgentTask."Due Date" := WorkDate();
        AgentTask."Result Reference" := Invoice."Document No.";
        AgentTask.Modify();

        if Customer."E-Mail" = '' then
            Doubt := StrSubstNo(NoCustomerEmailTok, Invoice."Customer No.");
        if AgentMgt.Route(AgentTask, Problems, Doubt) then
            SendAutomatically(AgentTask);
    end;

    local procedure ReminderText(Invoice: Record "Cust. Ledger Entry"; Preventive: Boolean; var Subject: Text; var Body: Text)
    var
        Customer: Record Customer;
        CompanyInformation: Record "Company Information";
    begin
        if not Customer.Get(Invoice."Customer No.") then
            Clear(Customer);
        if not CompanyInformation.Get() then
            Clear(CompanyInformation);
        Invoice.CalcFields(Amount, "Remaining Amount");
        if Preventive then begin
            Subject := StrSubstNo(PreventiveSubjectTok, Invoice."Document No.", MxDate(Invoice."Due Date"));
            Body := StrSubstNo(PreventiveBodyTok, Customer.Name, Invoice."Document No.", Money(Invoice."Remaining Amount"), MxDate(Invoice."Due Date"), CompanyInformation.Name);
        end else begin
            Subject := StrSubstNo(OverdueSubjectTok, Invoice."Document No.", Money(Invoice."Remaining Amount"));
            Body := StrSubstNo(OverdueBodyTok, Customer.Name, Invoice."Document No.", Money(Invoice.Amount), MxDate(Invoice."Due Date"),
                Money(Invoice."Remaining Amount"), CompanyInformation.Name);
        end;
    end;

    local procedure CloseReminderTasks(Setup: Record "KFA Setup")
    var
        AgentTask: Record "KFA Agent Task";
        Invoice: Record "Cust. Ledger Entry";
        AgentMgt: Codeunit "KFA Agent Mgt";
        EntryNo: Integer;
    begin
        OpenTasks(ReminderTok, AgentTask);
        if AgentTask.FindSet() then
            repeat
                if EntryOf(AgentTask, ReminderTok, EntryNo) then
                    if not InvoiceStillOpen(EntryNo, Invoice) then
                        AgentMgt.Stop(AgentTask, PaidTok);
            until AgentTask.Next() = 0;
        OpenTasks(PreventiveTok, AgentTask);
        if AgentTask.FindSet() then
            repeat
                if EntryOf(AgentTask, PreventiveTok, EntryNo) then
                    if not InvoiceStillOpen(EntryNo, Invoice) then
                        AgentMgt.Stop(AgentTask, PaidTok)
                    else
                        if (Invoice."Due Date" < WorkDate()) or (Setup."Reminder Days Before Due" <= 0) then
                            AgentMgt.Stop(AgentTask, ReminderNotNeededTok);
            until AgentTask.Next() = 0;
    end;

    local procedure InvoiceStillOpen(EntryNo: Integer; var Invoice: Record "Cust. Ledger Entry"): Boolean
    begin
        if not Invoice.Get(EntryNo) then
            exit(false);
        Invoice.CalcFields("Remaining Amount");
        exit(Invoice.Open and (Invoice."Remaining Amount" > 0));
    end;

    local procedure SendReminder(var AgentTask: Record "KFA Agent Task"; EntryNo: Integer; Preventive: Boolean)
    var
        Invoice: Record "Cust. Ledger Entry";
        Customer: Record Customer;
        EmailMessage: Codeunit "Email Message";
        Subject: Text;
        Body: Text;
    begin
        if not Invoice.Get(EntryNo) then
            Error(EntryMissingErr, EntryNo);
        Customer.Get(Invoice."Customer No.");
        if Customer."E-Mail" = '' then
            Error(NoCustomerEmailErr, Customer."No.");
        ReminderText(Invoice, Preventive, Subject, Body);
        EmailMessage.Create(Customer."E-Mail", Subject, Lines(Body), false);
        AttachInvoiceFiles(EmailMessage, Invoice);
        SendEmail(EmailMessage);
        AgentTask."Result Reference" := CopyStr(StrSubstNo(SentTok, Customer."E-Mail"), 1, MaxStrLen(AgentTask."Result Reference"));
        AgentTask.Modify();
    end;

    local procedure AttachInvoiceFiles(var EmailMessage: Codeunit "Email Message"; Invoice: Record "Cust. Ledger Entry")
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        InStr: InStream;
    begin
        if not SalesInvoiceHeader.Get(Invoice."Document No.") then
            exit;
        SalesInvoiceHeader.CalcFields("Signed Document XML");
        if SalesInvoiceHeader."Signed Document XML".HasValue() then begin
            SalesInvoiceHeader."Signed Document XML".CreateInStream(InStr);
            EmailMessage.AddAttachment(CopyStr(SalesInvoiceHeader."No." + '.xml', 1, 250), 'application/xml', InStr);
        end;
        AttachPdf(EmailMessage, SalesInvoiceHeader);
    end;

    local procedure AttachPdf(var EmailMessage: Codeunit "Email Message"; SalesInvoiceHeader: Record "Sales Invoice Header")
    var
        ReportSelections: Record "Report Selections";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ReportSelections.SetRange(Usage, ReportSelections.Usage::"S.Invoice");
        if ReportSelections.IsEmpty() then
            exit;
        SalesInvoiceHeader.SetRecFilter();
        ReportSelections.GetPdfReportForCust(TempBlob, Enum::"Report Selection Usage"::"S.Invoice", SalesInvoiceHeader, SalesInvoiceHeader."Bill-to Customer No.");
        if not TempBlob.HasValue() then
            exit;
        TempBlob.CreateInStream(InStr);
        EmailMessage.AddAttachment(CopyStr(SalesInvoiceHeader."No." + '.pdf', 1, 250), 'application/pdf', InStr);
    end;

    // ───────────── Complementos de proveedores ─────────────

    procedure ScanVendorComplements()
    var
        Setup: Record "KFA Setup";
        Payment: Record "Vendor Ledger Entry";
        VendorComplement: Record "KFA Vendor Complement";
        Invoices: Text;
    begin
        Setup.GetRecordOnce();
        Payment.SetRange("Document Type", Payment."Document Type"::Payment);
        Payment.SetRange(Reversed, false);
        Payment.SetFilter("Posting Date", '%1..', CalcDate(VendorLookBackTok, WorkDate()));
        if Payment.FindSet() then
            repeat
                VendorComplement.SetCurrentKey("Payment Entry No.");
                VendorComplement.SetRange("Payment Entry No.", Payment."Entry No.");
                if VendorComplement.IsEmpty() then begin
                    Invoices := VendorPpdInvoices(Payment."Entry No.");
                    if Invoices <> '' then
                        AddVendorComplement(Payment, Invoices);
                end;
            until Payment.Next() = 0;
        if Setup."Vendor Complement Ask Days" > 0 then
            AskVendors(Setup."Vendor Complement Ask Days");
    end;

    /// <summary>Facturas PPD que liquidó el pago al proveedor, separadas por coma (con el folio del proveedor si lo hay).</summary>
    procedure VendorPpdInvoices(PaymentEntryNo: Integer): Text
    var
        Detailed: Record "Detailed Vendor Ledg. Entry";
        Invoice: Record "Vendor Ledger Entry";
        Invoices: Text;
    begin
        Detailed.SetRange("Applied Vend. Ledger Entry No.", PaymentEntryNo);
        Detailed.SetRange("Entry Type", Detailed."Entry Type"::Application);
        Detailed.SetRange(Unapplied, false);
        Detailed.SetRange("Initial Document Type", Detailed."Initial Document Type"::Invoice);
        if Detailed.FindSet() then
            repeat
                if Invoice.Get(Detailed."Vendor Ledger Entry No.") then
                    if IsVendorPpd(Invoice) then
                        Invoices := AddItem(Invoices, VendorInvoiceName(Invoice));
            until Detailed.Next() = 0;
        Detailed.Reset();
        Detailed.SetRange("Vendor Ledger Entry No.", PaymentEntryNo);
        Detailed.SetRange("Entry Type", Detailed."Entry Type"::Application);
        Detailed.SetRange(Unapplied, false);
        if Detailed.FindSet() then
            repeat
                if Detailed."Applied Vend. Ledger Entry No." <> PaymentEntryNo then
                    if Invoice.Get(Detailed."Applied Vend. Ledger Entry No.") then
                        if (Invoice."Document Type" = Invoice."Document Type"::Invoice) and IsVendorPpd(Invoice) then
                            Invoices := AddItem(Invoices, VendorInvoiceName(Invoice));
            until Detailed.Next() = 0;
        exit(Invoices);
    end;

    local procedure IsVendorPpd(Invoice: Record "Vendor Ledger Entry"): Boolean
    var
        PurchInvHeader: Record "Purch. Inv. Header";
        SatTerm: Code[10];
    begin
        if PurchInvHeader.Get(Invoice."Document No.") then
            SatTerm := SatPaymentTerm(PurchInvHeader."Payment Terms Code");
        if SatTerm <> '' then
            exit(SatTerm = PpdTok);
        exit(Invoice."Due Date" > Invoice."Posting Date");
    end;

    local procedure VendorInvoiceName(Invoice: Record "Vendor Ledger Entry"): Text
    begin
        if Invoice."External Document No." <> '' then
            exit(Invoice."External Document No.");
        exit(Invoice."Document No.");
    end;

    local procedure AddVendorComplement(Payment: Record "Vendor Ledger Entry"; Invoices: Text)
    var
        VendorComplement: Record "KFA Vendor Complement";
        Vendor: Record Vendor;
    begin
        if not Vendor.Get(Payment."Vendor No.") then
            Clear(Vendor);
        Payment.CalcFields(Amount);
        VendorComplement.Init();
        VendorComplement."Vendor No." := Payment."Vendor No.";
        VendorComplement."Vendor Name" := Vendor.Name;
        VendorComplement."Payment Entry No." := Payment."Entry No.";
        VendorComplement."Payment Document No." := Payment."Document No.";
        VendorComplement."Payment Date" := Payment."Posting Date";
        VendorComplement.Amount := Abs(Payment.Amount);
        VendorComplement."Currency Code" := Payment."Currency Code";
        VendorComplement.Invoices := CopyStr(Invoices, 1, MaxStrLen(VendorComplement.Invoices));
        VendorComplement.Status := VendorComplement.Status::Pending;
        VendorComplement.Insert(true);
    end;

    /// <summary>Nunca se le ha pedido, o ya pasaron los días desde la última vez. AL evalúa los dos lados de un «or».</summary>
    local procedure AskAgain(VendorComplement: Record "KFA Vendor Complement"; AskDays: Integer): Boolean
    begin
        if VendorComplement."Last Requested At" = 0DT then
            exit(true);
        exit(DT2Date(VendorComplement."Last Requested At") + AskDays <= WorkDate());
    end;

    local procedure AskVendors(AskDays: Integer)
    var
        VendorComplement: Record "KFA Vendor Complement";
        AgentTask: Record "KFA Agent Task";
    begin
        VendorComplement.SetFilter(Status, '%1|%2', VendorComplement.Status::Pending, VendorComplement.Status::Requested);
        VendorComplement.SetFilter("Payment Date", '..%1', WorkDate() - AskDays);
        if VendorComplement.FindSet() then
            repeat
                if not OpenTaskExists(Source(VendorComplementTok, VendorComplement."Entry No."), AgentTask) then
                    if AskAgain(VendorComplement, AskDays) then
                        CreateVendorAskTask(VendorComplement);
            until VendorComplement.Next() = 0;
    end;

    local procedure CreateVendorAskTask(VendorComplement: Record "KFA Vendor Complement")
    var
        AgentTask: Record "KFA Agent Task";
        Vendor: Record Vendor;
        AgentMgt: Codeunit "KFA Agent Mgt";
        Problems: List of [Text];
        Subject: Text;
        Body: Text;
        Doubt: Text;
    begin
        if not Vendor.Get(VendorComplement."Vendor No.") then
            Clear(Vendor);
        VendorRequestText(VendorComplement, Subject, Body);
        AgentTask.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::Payables,
            StrSubstNo(VendorAskTitleTok, VendorComplement."Vendor Name", VendorComplement."Payment Document No.", Money(VendorComplement.Amount)),
            Source(VendorComplementTok, VendorComplement."Entry No."), VendorComplement.Amount, 95,
            StrSubstNo(VendorAskWhyTok, VendorComplement."Payment Document No.", MxDate(VendorComplement."Payment Date"), Money(VendorComplement.Amount),
                VendorComplement."Vendor Name", VendorComplement.Invoices, WorkDate() - VendorComplement."Payment Date") +
            NewLine() + NewLine() + Lines(StrSubstNo(DraftTok, Vendor."E-Mail", Subject, Body)), RulesProviderTok, ''));
        AgentTask."Due Date" := WorkDate();
        AgentTask."Result Reference" := VendorComplement."Payment Document No.";
        AgentTask.Modify();
        if Vendor."E-Mail" = '' then
            Doubt := StrSubstNo(NoVendorEmailTok, VendorComplement."Vendor No.");
        if AgentMgt.Route(AgentTask, Problems, Doubt) then
            SendAutomatically(AgentTask);
    end;

    local procedure VendorRequestText(VendorComplement: Record "KFA Vendor Complement"; var Subject: Text; var Body: Text)
    var
        CompanyInformation: Record "Company Information";
    begin
        if not CompanyInformation.Get() then
            Clear(CompanyInformation);
        Subject := StrSubstNo(VendorSubjectTok, VendorComplement."Payment Document No.", Money(VendorComplement.Amount));
        Body := StrSubstNo(VendorBodyTok, VendorComplement."Vendor Name", MxDate(VendorComplement."Payment Date"), Money(VendorComplement.Amount),
            VendorComplement.Invoices, CompanyInformation.Name);
    end;

    local procedure SendVendorRequest(var AgentTask: Record "KFA Agent Task"; EntryNo: Integer)
    var
        VendorComplement: Record "KFA Vendor Complement";
        Vendor: Record Vendor;
        EmailMessage: Codeunit "Email Message";
        Subject: Text;
        Body: Text;
    begin
        if not VendorComplement.Get(EntryNo) then
            Error(EntryMissingErr, EntryNo);
        if VendorComplement.Status = VendorComplement.Status::Received then
            exit;
        Vendor.Get(VendorComplement."Vendor No.");
        if Vendor."E-Mail" = '' then
            Error(NoVendorEmailErr, Vendor."No.");
        VendorRequestText(VendorComplement, Subject, Body);
        EmailMessage.Create(Vendor."E-Mail", Subject, Lines(Body), false);
        SendEmail(EmailMessage);
        VendorComplement.Status := VendorComplement.Status::Requested;
        VendorComplement."Requested Count" += 1;
        VendorComplement."Last Requested At" := CurrentDateTime();
        VendorComplement.Modify();
        AgentTask."Result Reference" := CopyStr(StrSubstNo(SentTok, Vendor."E-Mail"), 1, MaxStrLen(AgentTask."Result Reference"));
        AgentTask.Modify();
    end;

    /// <summary>
    /// Candado de pagos: si la empresa configuró «Bloquear pagos con complemento pendiente (días)», un pago al proveedor
    /// no pasa mientras tenga complementos pendientes más antiguos que esos días. En 0 no se revisa.
    /// </summary>
    procedure CheckVendorPayment(GenJournalLine: Record "Gen. Journal Line")
    var
        Setup: Record "KFA Setup";
        VendorComplement: Record "KFA Vendor Complement";
        VendorNo: Code[20];
        CheckDate: Date;
    begin
        if GenJournalLine."Document Type" <> GenJournalLine."Document Type"::Payment then
            exit;
        case true of
            GenJournalLine."Account Type" = GenJournalLine."Account Type"::Vendor:
                VendorNo := GenJournalLine."Account No.";
            GenJournalLine."Bal. Account Type" = GenJournalLine."Bal. Account Type"::Vendor:
                VendorNo := GenJournalLine."Bal. Account No.";
            else
                exit;
        end;
        if VendorNo = '' then
            exit;
        // Quien no tiene ningún permiso de KOSMOS Fiscal AI registra como siempre: el candado nunca rompe el registro.
        if not Setup.ReadPermission() or not VendorComplement.ReadPermission() then
            exit;
        if not Setup.Get() then
            exit;
        if Setup."Vendor Complement Block Days" <= 0 then
            exit;
        CheckDate := GenJournalLine."Posting Date";
        if CheckDate = 0D then
            CheckDate := WorkDate();
        VendorComplement.SetCurrentKey("Vendor No.", Status, "Payment Date");
        VendorComplement.SetRange("Vendor No.", VendorNo);
        VendorComplement.SetFilter(Status, '%1|%2', VendorComplement.Status::Pending, VendorComplement.Status::Requested);
        VendorComplement.SetFilter("Payment Date", '..%1', CheckDate - Setup."Vendor Complement Block Days");
        if VendorComplement.FindFirst() then
            Error(BlockedPaymentErr, VendorNo, VendorComplement.Count(), Setup."Vendor Complement Block Days",
                VendorComplement."Payment Document No.", MxDate(VendorComplement."Payment Date"));
    end;

    /// <summary>
    /// Registra el XML del complemento de pago (CFDI tipo P) que mandó el proveedor: lo encuentra por el RFC del emisor
    /// y el importe pagado, y lo marca recibido. Devuelve el folio del renglón.
    /// </summary>
    procedure RegisterVendorComplementXml(XmlText: Text): Integer
    var
        Document: XmlDocument;
    begin
        if not XmlDocument.ReadFrom(XmlText, Document) then
            Error(InvalidXmlErr);
        exit(RegisterVendorComplement(Document));
    end;

    procedure RegisterVendorComplementStream(XmlStream: InStream): Integer
    var
        Document: XmlDocument;
    begin
        if not XmlDocument.ReadFrom(XmlStream, Document) then
            Error(InvalidXmlErr);
        exit(RegisterVendorComplement(Document));
    end;

    local procedure RegisterVendorComplement(Document: XmlDocument): Integer
    var
        VendorComplement: Record "KFA Vendor Complement";
        Uuid: Text;
        ErrorText: Text;
    begin
        if not MatchVendorComplement(Document, VendorComplement, Uuid, ErrorText) then
            Error(ErrorText);
        MarkReceived(VendorComplement, Uuid);
        exit(VendorComplement."Entry No.");
    end;

    /// <summary>
    /// Para el buzón único: busca a qué pago corresponde el complemento sin escribir nada. Si no se puede, devuelve false
    /// con el motivo. Con el renglón y el UUID se llama a MarkReceived.
    /// </summary>
    procedure MatchVendorComplementStream(XmlStream: InStream; var VendorComplement: Record "KFA Vendor Complement"; var Uuid: Text; var ErrorText: Text): Boolean
    var
        Document: XmlDocument;
    begin
        if not XmlDocument.ReadFrom(XmlStream, Document) then begin
            ErrorText := InvalidXmlErr;
            exit(false);
        end;
        exit(MatchVendorComplement(Document, VendorComplement, Uuid, ErrorText));
    end;

    local procedure MatchVendorComplement(Document: XmlDocument; var VendorComplement: Record "KFA Vendor Complement"; var Uuid: Text; var ErrorText: Text): Boolean
    var
        Vendor: Record Vendor;
        Payments: XmlNodeList;
        PaymentNode: XmlNode;
        DocumentType: Text;
        IssuerRfc: Text;
        ReceiverRfc: Text;
        CompanyRfcValue: Text;
        AmountText: Text;
        PaymentAmount: Decimal;
        Total: Decimal;
    begin
        ErrorText := '';
        DocumentType := AttributeOf(Document, 'Comprobante', 'TipoDeComprobante');
        if DocumentType = '' then
            ErrorText := InvalidXmlErr
        else
            if UpperCase(DocumentType) <> 'P' then
                ErrorText := StrSubstNo(NotComplementErr, DocumentType);
        if ErrorText <> '' then
            exit(false);
        IssuerRfc := UpperCase(AttributeOf(Document, 'Emisor', 'Rfc'));
        ReceiverRfc := UpperCase(AttributeOf(Document, 'Receptor', 'Rfc'));
        Uuid := UpperCase(AttributeOf(Document, 'TimbreFiscalDigital', 'UUID'));
        if Uuid = '' then begin
            ErrorText := MissingUuidErr;
            exit(false);
        end;
        CompanyRfcValue := CompanyRfc();
        if (CompanyRfcValue <> '') and (ReceiverRfc <> '') and (ReceiverRfc <> CompanyRfcValue) then begin
            ErrorText := StrSubstNo(OtherCompanyErr, ReceiverRfc, CompanyRfcValue);
            exit(false);
        end;

        VendorComplement.Reset();
        VendorComplement.SetRange("Received UUID", CopyStr(Uuid, 1, MaxStrLen(VendorComplement."Received UUID")));
        if VendorComplement.FindFirst() then begin
            ErrorText := StrSubstNo(AlreadyRegisteredErr, Uuid, VendorComplement."Payment Document No.");
            exit(false);
        end;
        VendorComplement.Reset();

        if not FindVendorByRfc(IssuerRfc, Vendor) then begin
            ErrorText := StrSubstNo(UnknownVendorErr, IssuerRfc);
            exit(false);
        end;
        if Document.SelectNodes('//*[local-name()=''Pago'']', Payments) then
            foreach PaymentNode in Payments do begin
                AmountText := NodeAttribute(PaymentNode, 'Monto');
                if Evaluate(PaymentAmount, AmountText, 9) then
                    Total += PaymentAmount;
            end;

        VendorComplement.SetCurrentKey("Vendor No.", Status, "Payment Date");
        VendorComplement.SetRange("Vendor No.", Vendor."No.");
        VendorComplement.SetFilter(Status, '%1|%2', VendorComplement.Status::Pending, VendorComplement.Status::Requested);
        VendorComplement.SetRange(Amount, Total - 0.01, Total + 0.01);
        if not VendorComplement.FindFirst() then begin
            ErrorText := StrSubstNo(NoPendingPaymentErr, Vendor."No.", Money(Total));
            exit(false);
        end;
        exit(true);
    end;

    /// <summary>Una persona deja constancia de que el complemento llegó (por ejemplo, lo recibió por otro medio).</summary>
    procedure MarkReceived(var VendorComplement: Record "KFA Vendor Complement"; Uuid: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Audit: Codeunit "KFA Audit";
    begin
        Uuid := UpperCase(DelChr(Uuid, '<>', ' '));
        if StrLen(Uuid) <> 36 then
            Error(UuidRequiredErr);
        VendorComplement.Status := VendorComplement.Status::Received;
        VendorComplement."Received UUID" := CopyStr(Uuid, 1, MaxStrLen(VendorComplement."Received UUID"));
        VendorComplement."Received At" := CurrentDateTime();
        VendorComplement."Received By" := CopyStr(UserId(), 1, MaxStrLen(VendorComplement."Received By"));
        VendorComplement.Modify();
        if OpenTaskExists(Source(VendorComplementTok, VendorComplement."Entry No."), AgentTask) then
            AgentMgt.Stop(AgentTask, StrSubstNo(ReceivedTok, Uuid));
        Audit.Log(ComplementLoggedTok, VendorComplement.TableCaption(), Format(VendorComplement."Entry No."),
            StrSubstNo(ComplementLogTok, VendorComplement."Payment Document No.", Uuid));
    end;

    /// <summary>
    /// RFC de la empresa. La localización de México lo llama «RFC No.» hasta BC 24 y «RFC Number» desde BC 25: se busca por
    /// nombre para funcionar en las dos.
    /// </summary>
    procedure CompanyRfc(): Text
    var
        CompanyInformation: Record "Company Information";
        CompanyRef: RecordRef;
        FieldIndex: Integer;
    begin
        if not CompanyInformation.Get() then
            exit('');
        CompanyRef.GetTable(CompanyInformation);
        for FieldIndex := 1 to CompanyRef.FieldCount() do
            if CompanyRef.FieldIndex(FieldIndex).Name() in ['RFC Number', 'RFC No.'] then
                if Format(CompanyRef.FieldIndex(FieldIndex).Value()) <> '' then
                    exit(UpperCase(Format(CompanyRef.FieldIndex(FieldIndex).Value())));
        exit('');
    end;

    /// <summary>Proveedor por su RFC (campo RFC de México y, si no, el RFC/NIF).</summary>
    procedure FindVendorByRfc(Rfc: Text; var Vendor: Record Vendor): Boolean
    begin
        if Rfc = '' then
            exit(false);
        Vendor.SetRange("RFC No.", CopyStr(Rfc, 1, MaxStrLen(Vendor."RFC No.")));
        if Vendor.FindFirst() then
            exit(true);
        Vendor.Reset();
        Vendor.SetRange("VAT Registration No.", CopyStr(Rfc, 1, MaxStrLen(Vendor."VAT Registration No.")));
        exit(Vendor.FindFirst());
    end;

    /// <summary>Cliente por su RFC (campo RFC de México y, si no, el RFC/NIF). El RFC genérico no identifica a nadie.</summary>
    procedure FindCustomerByRfc(Rfc: Text; var Customer: Record Customer): Boolean
    begin
        if (Rfc = '') or (Rfc in ['XAXX010101000', 'XEXX010101000']) then
            exit(false);
        Customer.SetRange("RFC No.", CopyStr(Rfc, 1, MaxStrLen(Customer."RFC No.")));
        if Customer.FindFirst() then
            exit(true);
        Customer.Reset();
        Customer.SetRange("VAT Registration No.", CopyStr(Rfc, 1, MaxStrLen(Customer."VAT Registration No.")));
        exit(Customer.FindFirst());
    end;

    local procedure AttributeOf(Document: XmlDocument; ElementName: Text; AttributeName: Text): Text
    var
        Node: XmlNode;
    begin
        if not Document.SelectSingleNode('//*[local-name()=''' + ElementName + ''']', Node) then
            exit('');
        exit(NodeAttribute(Node, AttributeName));
    end;

    local procedure NodeAttribute(Node: XmlNode; AttributeName: Text): Text
    var
        Attribute: XmlAttribute;
    begin
        if not Node.IsXmlElement() then
            exit('');
        if not Node.AsXmlElement().Attributes().Get(AttributeName, Attribute) then
            exit('');
        exit(Attribute.Value());
    end;

    // ───────────── Bandeja ─────────────

    /// <summary>Con autonomía ganada: manda el correo. Si no se puede, la tarea regresa a una persona con el motivo.</summary>
    local procedure SendAutomatically(var AgentTask: Record "KFA Agent Task")
    var
        EmailAccount: Codeunit "Email Account";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if not EmailAccount.IsAnyAccountRegistered() then begin
            AgentMgt.SendToPerson(AgentTask, NoEmailAccountTok);
            exit;
        end;
        // El envío corre aparte: si falla, sólo se deshace ese envío y la tarea regresa a una persona con el motivo.
        Commit();
        if not Codeunit.Run(Codeunit::"KFA Collections Send", AgentTask) then begin
            AgentTask.Get(AgentTask."Entry No.");
            AgentMgt.SendToPerson(AgentTask, StrSubstNo(SendFailedTok, GetLastErrorText()));
            exit;
        end;
        AgentTask.Get(AgentTask."Entry No.");
        AgentMgt.MarkDoneAutomatically(AgentTask, AgentTask."Result Reference");
    end;

    /// <summary>Ejecuta lo que propone la tarea (timbrar, mandar el recordatorio o pedir el complemento). False si no es de cobranza.</summary>
    procedure Execute(var AgentTask: Record "KFA Agent Task"): Boolean
    var
        EntryNo: Integer;
    begin
        case true of
            EntryOf(AgentTask, CustomerComplementTok, EntryNo):
                StampComplement(AgentTask, EntryNo);
            EntryOf(AgentTask, ReminderTok, EntryNo):
                SendReminder(AgentTask, EntryNo, false);
            EntryOf(AgentTask, PreventiveTok, EntryNo):
                SendReminder(AgentTask, EntryNo, true);
            EntryOf(AgentTask, VendorComplementTok, EntryNo):
                SendVendorRequest(AgentTask, EntryNo);
            else
                exit(false);
        end;
        exit(true);
    end;

    local procedure StampComplement(var AgentTask: Record "KFA Agent Task"; EntryNo: Integer)
    var
        Payment: Record "Cust. Ledger Entry";
        EInvoiceMgt: Codeunit "E-Invoice Mgt.";
    begin
        if not Payment.Get(EntryNo) then
            Error(EntryMissingErr, EntryNo);
        if Payment."Date/Time Stamped" = '' then begin
            if not GuiAllowed() then
                Error(StampNeedsScreenErr, Payment."Document No.");
            EInvoiceMgt.RequestPaymentStampDocument(Payment);
            Payment.Get(EntryNo);
            if Payment."Date/Time Stamped" = '' then
                Error(NotStampedErr, Payment."Document No.");
        end;
        AgentTask."Result Reference" := CopyStr(Payment."Fiscal Invoice Number PAC", 1, MaxStrLen(AgentTask."Result Reference"));
        AgentTask.Modify();
    end;

    local procedure SendEmail(var EmailMessage: Codeunit "Email Message")
    var
        Email: Codeunit Email;
        EmailAccount: Codeunit "Email Account";
    begin
        if not EmailAccount.IsAnyAccountRegistered() then
            Error(NoEmailAccountErr);
        if not Email.Send(EmailMessage, Enum::"Email Scenario"::Default) then
            Error(SendFailedErr, GetLastErrorText());
    end;

    /// <summary>Una persona confirmó la tarea en la bandeja: timbrar el complemento, mandar el recordatorio o pedir el complemento.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnExecuteTask', '', false, false)]
    local procedure ExecuteTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    begin
        if Execute(AgentTask) then
            Handled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Gen. Jnl.-Check Line", 'OnAfterCheckGenJnlLine', '', false, false)]
    local procedure CheckPaymentOnPost(var GenJournalLine: Record "Gen. Journal Line")
    begin
        CheckVendorPayment(GenJournalLine);
    end;

    // ───────────── Utilerías ─────────────

    local procedure SatPaymentTerm(PaymentTermsCode: Code[10]): Code[10]
    var
        PaymentTerms: Record "Payment Terms";
    begin
        if PaymentTermsCode = '' then
            exit('');
        if not PaymentTerms.Get(PaymentTermsCode) then
            exit('');
        exit(UpperCase(PaymentTerms."SAT Payment Term"));
    end;

    local procedure TaskExists(SourceReference: Text; var AgentTask: Record "KFA Agent Task"): Boolean
    begin
        AgentTask.Reset();
        AgentTask.SetRange("Source Reference", CopyStr(SourceReference, 1, MaxStrLen(AgentTask."Source Reference")));
        exit(not AgentTask.IsEmpty());
    end;

    local procedure OpenTaskExists(SourceReference: Text; var AgentTask: Record "KFA Agent Task"): Boolean
    begin
        AgentTask.Reset();
        AgentTask.SetRange("Source Reference", CopyStr(SourceReference, 1, MaxStrLen(AgentTask."Source Reference")));
        AgentTask.SetFilter(Status, '%1|%2|%3|%4', AgentTask.Status::New, AgentTask.Status::Working, AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval");
        exit(AgentTask.FindLast());
    end;

    local procedure OpenTasks(Kind: Text; var AgentTask: Record "KFA Agent Task")
    begin
        AgentTask.Reset();
        AgentTask.SetFilter("Source Reference", Kind + ' *');
        AgentTask.SetFilter(Status, '%1|%2', AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval");
    end;

    /// <summary>Lee «REP 123». Devuelve false si la tarea no es de ese tipo.</summary>
    local procedure EntryOf(AgentTask: Record "KFA Agent Task"; Kind: Text; var EntryNo: Integer): Boolean
    var
        Reference: Text;
    begin
        Reference := AgentTask."Source Reference";
        if not Reference.StartsWith(Kind + ' ') then
            exit(false);
        exit(Evaluate(EntryNo, CopyStr(Reference, StrLen(Kind) + 2)));
    end;

    local procedure Source(Kind: Text; EntryNo: Integer): Text
    begin
        exit(StrSubstNo(SourceTok, Kind, Format(EntryNo, 0, 9)));
    end;

    procedure Money(Amount: Decimal): Text
    begin
        exit(StrSubstNo(MoneyTok, Format(Amount, 0, AmountFormatTok)));
    end;

    /// <summary>«17 nov 2026».</summary>
    procedure MxDate(Value: Date): Text
    var
        Months: Text;
    begin
        if Value = 0D then
            exit('');
        Months := MonthsTok;
        exit(StrSubstNo(DateTok, Date2DMY(Value, 1), Months.Split(',').Get(Date2DMY(Value, 2)), Date2DMY(Value, 3)));
    end;

    /// <summary>Los textos usan «\» como salto de línea; el correo necesita saltos reales.</summary>
    local procedure Lines(Value: Text): Text
    begin
        exit(Value.Replace('\', NewLine()));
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

    local procedure NewLine(): Text
    var
        Lf: Text[1];
    begin
        Lf[1] := 10;
        exit(Lf);
    end;
}

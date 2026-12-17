/// <summary>
/// Buzón único y cuentas por pagar sin captura.
/// - Buzón único: cada archivo que llega (correo, API o subido a mano) se clasifica. Las facturas de proveedores van a
///   cuentas por pagar; los complementos de pago, a Complementos de pago de proveedores; lo que no es de la empresa, los
///   recibos de nómina y lo que emitió la propia empresa se archivan sin ruido; los duplicados se marcan.
/// - Cuentas por pagar: lee el XML, encuentra al proveedor por RFC y empata el subtotal con lo recibido y no facturado
///   (prefiere la recepción u orden que el XML menciona). Al confirmar (o solo, con autonomía ganada) deja la factura de
///   compra lista con sus líneas de la recepción, el folio y el UUID. Nunca registra. Si hay diferencia, redacta el
///   correo para el proveedor.
/// - PDF o foto sin XML: se lee con IA. Si es una factura de proveedor, sigue el mismo camino pero siempre con duda (sin XML
///   no es deducible) y con el correo para pedir el XML; cuando el XML llega, la lectura del PDF se hace a un lado. Si es
///   un comprobante de pago de un cliente, va a «KFA Customer Receipt Mgt».
/// </summary>
codeunit 50531 "KFA Payables Mgt"
{
    Permissions = tabledata "KFA Mailbox Item" = rimd,
                  tabledata "KFA Agent Task" = rm,
                  tabledata "Purch. Rcpt. Line" = r,
                  tabledata "Purch. Inv. Header" = r;

    var
        InvoiceKindTok: Label 'CXP', Locked = true;
        SourceTok: Label '%1 %2', Locked = true;
        RulesProviderTok: Label 'Reglas KOSMOS';
        UploadSourceTok: Label 'Subido a mano';
        InvoiceTitleTok: Label 'Factura de compra %1 · %2 · %3', Comment = '%1 = folio, %2 = proveedor, %3 = total';
        CreditTitleTok: Label 'Nota de crédito %1 · %2 · %3', Comment = '%1 = folio, %2 = proveedor, %3 = total';
        MatchedTok: Label 'Factura %1 de %2 %3 por %4 (subtotal %5): coincide con lo recibido y no facturado en %6 (%7).', Comment = '%1 = folio, %2 = proveedor, %3 = nombre, %4 = total, %5 = subtotal, %6 = recepciones, %7 = evidencia';
        DifferenceTok: Label 'Factura %1 de %2 %3 por %4: el subtotal es %5 y lo recibido y no facturado en %6 suma %7 (diferencia de %8).', Comment = '%1 = folio, %2 = proveedor, %3 = nombre, %4 = total, %5 = subtotal, %6 = recepciones, %7 = recibido, %8 = diferencia';
        NotReceivedTok: Label 'Factura %1 de %2 %3 por %4: la orden %5 coincide pero todavía no se recibe.', Comment = '%1 = folio, %2 = proveedor, %3 = nombre, %4 = total, %5 = orden';
        NoOrderTok: Label 'Factura %1 de %2 %3 por %4 sin orden de compra ni recepción pendiente de facturar.', Comment = '%1 = folio, %2 = proveedor, %3 = nombre, %4 = total';
        UnknownVendorTok: Label 'Factura %1 de %2 (RFC %3) por %4: el proveedor no está dado de alta en Business Central.', Comment = '%1 = folio, %2 = nombre, %3 = RFC, %4 = total';
        CreditTok: Label 'Nota de crédito %1 de %2 %3 por %4 (UUID %5).', Comment = '%1 = folio, %2 = proveedor, %3 = nombre, %4 = total, %5 = UUID';
        ReferenceEvidenceTok: Label 'el XML menciona %1', Comment = '%1 = recepción u orden';
        AmountEvidenceTok: Label 'mismo importe';
        SeveralEvidenceTok: Label 'junta %1 recepciones', Comment = '%1 = cuántas';
        DraftTok: Label 'Correo para el proveedor:\Para: %1\Asunto: %2\\%3', Comment = '%1 = correo, %2 = asunto, %3 = cuerpo';
        DifferenceSubjectTok: Label 'Diferencia en la factura %1', Comment = '%1 = folio';
        DifferenceBodyTok: Label 'Hola, %1:\\Recibimos la factura %2 (UUID %3) por un subtotal de %4, pero lo que nos entregaron y está pendiente de facturar suma %5 (recepciones %6).\\Por favor revísala y, si corresponde, cancélala y mándanos una nueva por el importe correcto, o dinos qué falta por entregar.\\Gracias,\%7', Comment = '%1 = proveedor, %2 = folio, %3 = UUID, %4 = subtotal, %5 = recibido, %6 = recepciones, %7 = empresa';
        SeveralDoubtTok: Label 'El importe cuadra juntando %1 recepciones: confirma que la factura las cubre todas.', Comment = '%1 = cuántas';
        AmountOnlyDoubtTok: Label 'Sólo coincide el importe: confirma que es la recepción correcta.';
        AmbiguousDoubtTok: Label 'Hay %1 recepciones por ese importe y el XML no dice cuál. Dile al asistente cuál con «Dar instrucción» (número de recepción u orden).', Comment = '%1 = cuántas';
        DifferenceDoubtTok: Label 'No cuadra con lo recibido: revisa la diferencia y, si es del proveedor, mándale el correo que está en la razón. Al confirmar se crea la factura con esas recepciones para que la ajustes.';
        NotReceivedDoubtTok: Label 'Registra la recepción de la orden %1 y pulsa «Procesar de nuevo» en el Buzón único.', Comment = '%1 = orden';
        NoOrderDoubtTok: Label 'Sin orden de compra: al confirmar se crea la factura con el proveedor, el folio y el UUID para que captures las líneas.';
        UnknownVendorDoubtTok: Label 'Da de alta al proveedor con el RFC %1 y dile al asistente su número con «Dar instrucción», o pulsa «Procesar de nuevo» en el Buzón único.', Comment = '%1 = RFC';
        CreditDoubtTok: Label 'Al confirmar se crea la nota de crédito de compra con el folio y el UUID para que captures las líneas.';
        InstructionDoubtTok: Label 'Propuesta con tu instrucción: confírmala para dejar la factura lista.';
        NotUnderstoodTok: Label 'No encontré a qué se refiere «%1». Escribe el número o RFC del proveedor, o el número de la recepción u orden de compra.', Comment = '%1 = instrucción';
        VendorBlockedTok: Label 'El proveedor %1 está bloqueado.', Comment = '%1 = proveedor';
        OwnDocumentTok: Label 'Lo emitió esta empresa: se archivó.';
        NotForUsTok: Label 'Está a nombre del RFC %1, no de esta empresa: se archivó.', Comment = '%1 = RFC';
        PayrollTok: Label 'Recibo de nómina: no es de cuentas por pagar. Se audita con los CFDI.';
        TransferTok: Label 'CFDI de traslado: no lleva pago. Se archivó.';
        NotCfdiTok: Label 'No es un CFDI: se archivó sin procesar.';
        NotReadableTok: Label 'El XML no se pudo leer: se archivó. Si es una factura, pídele al proveedor el XML de nuevo.';
        OtherFileTok: Label 'No es XML, PDF ni foto: se archivó sin procesar.';
        NotReadByAITok: Label 'No se pudo leer con IA: %1', Comment = '%1 = error';
        EmptyFileTok: Label 'el archivo llegó vacío.';
        AIOtherTok: Label 'Se leyó con IA y no es una factura ni un comprobante de pago: se archivó. %1', Comment = '%1 = dudas de lectura';
        AIDoubtTok: Label 'Se leyó con IA de %1 y no llegó el XML: revisa los datos y pídele el XML al proveedor (sin XML no es deducible).', Comment = '%1 = archivo';
        AIWarningsTok: Label 'Dudas de lectura: %1', Comment = '%1 = advertencias';
        XmlSubjectTok: Label 'XML de la factura %1', Comment = '%1 = folio';
        XmlBodyTok: Label 'Hola, %1:\\Recibimos el PDF de la factura %2 por %3, pero no su XML. Por favor mándanoslo respondiendo este correo; sin el XML no podemos registrarla.\\Gracias,\%4', Comment = '%1 = proveedor, %2 = folio, %3 = total, %4 = empresa';
        ComplementPdfTok: Label 'Llegó el PDF de un complemento de pago sin su XML: pídele el XML al proveedor y súbelo al buzón.';
        XmlArrivedTok: Label 'Llegó el XML (folio %1 del buzón): se procesa con el XML y esta lectura del PDF ya no se usa.', Comment = '%1 = folio';
        XmlCompletesTok: Label 'Es el XML de la factura que se leyó del PDF (folio %1 del buzón); el UUID quedó en el documento de compra %2.', Comment = '%1 = folio, %2 = documento';
        XmlCompletesPostedTok: Label 'Es el XML de la factura que se leyó del PDF (folio %1 del buzón); el documento %2 ya se registró: guarda este XML con la factura registrada.', Comment = '%1 = folio, %2 = documento';
        DuplicateTok: Label 'Ya había llegado (folio %1 del buzón).', Comment = '%1 = folio';
        AlreadyCapturedTok: Label 'Ya está capturada en Business Central como %1.', Comment = '%1 = documento';
        PdfCompanionTok: Label 'PDF del XML %1 que llegó en el mismo correo.', Comment = '%1 = archivo';
        PdfAloneTok: Label 'Llegó el PDF sin su XML: pídeselo al proveedor (sin XML no es deducible).';
        ComplementTok: Label 'Complemento de pago registrado para el pago %1.', Comment = '%1 = pago';
        ComplementErrorTok: Label 'Complemento de pago que no se pudo registrar: %1', Comment = '%1 = error';
        InvoiceReadyTok: Label 'Factura de compra %1 lista para revisar y registrar.', Comment = '%1 = documento';
        CreditReadyTok: Label 'Nota de crédito de compra %1 lista para capturar las líneas.', Comment = '%1 = documento';
        WaitingTok: Label 'En la Bandeja KOSMOS AI: %1', Comment = '%1 = motivo';
        ReprocessedTok: Label 'Se volvió a procesar desde el Buzón único.';
        RevertedTok: Label 'Revertido en el muestreo: se borró la factura de compra %1 sin registrar. %2', Comment = '%1 = documento, %2 = nota';
        PostedCannotRevertTok: Label 'La factura %1 ya no existe o ya se registró: revisa en Business Central.', Comment = '%1 = documento';
        ItemMissingErr: Label 'Ya no existe el documento %1 del buzón único.', Comment = '%1 = folio';
        NoVendorErr: Label 'Todavía no sé de qué proveedor es el documento %1 del buzón (RFC %2). Da de alta al proveedor o dime su número con «Dar instrucción».', Comment = '%1 = folio, %2 = RFC';
        AuditCreatedTok: Label 'FACTURA_COMPRA_LISTA', Locked = true;
        AuditLogTok: Label '%1 · UUID %2 · buzón %3', Locked = true;
        LettersTok: Label 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789', Locked = true;
        SeparatorTok: Label ', ', Locked = true;
        FilterSeparatorTok: Label '|', Locked = true;
        AIConfidence: Decimal;
        AIWarnings: Text;

    /// <summary>Recibe un archivo en el buzón único y lo procesa. Devuelve el folio del buzón.</summary>
    procedure Receive(FileName: Text; Sender: Text; Subject: Text; MessageId: Text; Content: InStream; SourceName: Text): Integer
    var
        MailboxItem: Record "KFA Mailbox Item";
        OutStr: OutStream;
    begin
        MailboxItem.Init();
        MailboxItem."Received At" := CurrentDateTime();
        if SourceName = '' then
            SourceName := UploadSourceTok;
        MailboxItem.Source := CopyStr(SourceName, 1, MaxStrLen(MailboxItem.Source));
        MailboxItem.Sender := CopyStr(Sender, 1, MaxStrLen(MailboxItem.Sender));
        MailboxItem.Subject := CopyStr(Subject, 1, MaxStrLen(MailboxItem.Subject));
        MailboxItem."Message ID" := CopyStr(MessageId, 1, MaxStrLen(MailboxItem."Message ID"));
        MailboxItem."File Name" := CopyStr(FileName, 1, MaxStrLen(MailboxItem."File Name"));
        MailboxItem.Content.CreateOutStream(OutStr);
        CopyStream(OutStr, Content);
        MailboxItem.Insert(true);
        Process(MailboxItem);
        exit(MailboxItem."Entry No.");
    end;

    procedure ReceiveText(FileName: Text; MessageId: Text; FileText: Text): Integer
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        OutStr: OutStream;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(FileText);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        exit(Receive(FileName, '', '', MessageId, InStr, ''));
    end;

    /// <summary>Clasifica el archivo y lo manda a su módulo. Se puede repetir con «Procesar de nuevo».</summary>
    procedure Process(var MailboxItem: Record "KFA Mailbox Item")
    var
        AIReader: Codeunit "KFA AI Reader";
        Extension: Text;
    begin
        if MailboxItem.Status in [MailboxItem.Status::Processed, MailboxItem.Status::Ignored, MailboxItem.Status::Duplicate] then
            exit;
        Extension := LowerCase(MailboxItem."File Name");
        if Extension.EndsWith('.xml') then
            ProcessXml(MailboxItem)
        else
            if AIReader.DocumentMediaType(Extension) <> '' then
                ProcessPdf(MailboxItem)
            else
                SetResult(MailboxItem, MailboxItem.Kind::Other, MailboxItem.Status::Ignored, OtherFileTok);
    end;

    /// <summary>Vuelve a procesar un documento que necesitaba atención (por ejemplo, ya se dio de alta al proveedor).</summary>
    procedure Reprocess(var MailboxItem: Record "KFA Mailbox Item")
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        ReceiptMgt: Codeunit "KFA Customer Receipt Mgt";
    begin
        if MailboxItem.Status <> MailboxItem.Status::"Needs Attention" then
            exit;
        if FindOpenTask(MailboxItem, AgentTask) then
            AgentMgt.Stop(AgentTask, ReprocessedTok);
        MailboxItem.Status := MailboxItem.Status::New;
        MailboxItem.Modify();
        // Lo que ya se leyó con IA no se vuelve a leer: se vuelve a empatar con lo que hay hoy en Business Central.
        case true of
            MailboxItem.Kind = MailboxItem.Kind::"Customer Payment Receipt":
                ReceiptMgt.Rematch(MailboxItem, ReprocessedTok);
            MailboxItem."Read By AI" and (MailboxItem.Kind in [MailboxItem.Kind::"Vendor Invoice", MailboxItem.Kind::"Vendor Credit Memo"]):
                begin
                    AIConfidence := 70;
                    AIWarnings := '';
                    ProcessAIFields(MailboxItem);
                end;
            else
                Process(MailboxItem);
        end;
    end;

    local procedure ProcessXml(var MailboxItem: Record "KFA Mailbox Item")
    var
        Document: XmlDocument;
    begin
        if not ReadXml(MailboxItem, Document) then begin
            SetResult(MailboxItem, MailboxItem.Kind::Other, MailboxItem.Status::Ignored, NotReadableTok);
            exit;
        end;
        ReadHeader(MailboxItem, Document);
        if MailboxItem."Document Type" = '' then begin
            SetResult(MailboxItem, MailboxItem.Kind::Other, MailboxItem.Status::Ignored, NotCfdiTok);
            exit;
        end;
        if not IsForUs(MailboxItem) then
            exit;
        if SupersedeAIRead(MailboxItem) then
            exit;
        if IsDuplicate(MailboxItem) then
            exit;
        RouteByType(MailboxItem);
        MarkPdfCompanions(MailboxItem);
    end;

    /// <summary>Lo que emitió la propia empresa o está a nombre de otro RFC se archiva. Devuelve false si se archivó.</summary>
    local procedure IsForUs(var MailboxItem: Record "KFA Mailbox Item"): Boolean
    var
        Collections: Codeunit "KFA Collections Mgt";
        CompanyRfc: Text;
    begin
        CompanyRfc := Collections.CompanyRfc();
        if (CompanyRfc <> '') and (MailboxItem."Issuer RFC" = CompanyRfc) then begin
            SetResult(MailboxItem, MailboxItem.Kind::"Own Document", MailboxItem.Status::Ignored, OwnDocumentTok);
            exit(false);
        end;
        if (CompanyRfc <> '') and (MailboxItem."Receiver RFC" <> '') and (MailboxItem."Receiver RFC" <> CompanyRfc) then begin
            SetResult(MailboxItem, MailboxItem.Kind::"Not For Us", MailboxItem.Status::Ignored, StrSubstNo(NotForUsTok, MailboxItem."Receiver RFC"));
            exit(false);
        end;
        exit(true);
    end;

    local procedure RouteByType(var MailboxItem: Record "KFA Mailbox Item")
    begin
        case MailboxItem."Document Type" of
            'I':
                ProcessVendorInvoice(MailboxItem);
            'E':
                ProcessVendorCredit(MailboxItem);
            'P':
                if MailboxItem."Read By AI" then
                    SetResult(MailboxItem, MailboxItem.Kind::"Vendor Payment Complement", MailboxItem.Status::"Needs Attention", ComplementPdfTok)
                else
                    ProcessComplement(MailboxItem);
            'N':
                SetResult(MailboxItem, MailboxItem.Kind::Payroll, MailboxItem.Status::Ignored, PayrollTok);
            else
                SetResult(MailboxItem, MailboxItem.Kind::Other, MailboxItem.Status::Ignored, TransferTok);
        end;
    end;

    /// <summary>
    /// PDF o foto. Si su XML llegó en el mismo correo, es sólo la representación impresa. Si no, se lee con IA: factura de
    /// proveedor, comprobante de pago de un cliente u otra cosa. Si la IA no está configurada o falla, se pide el XML.
    /// </summary>
    local procedure ProcessPdf(var MailboxItem: Record "KFA Mailbox Item")
    var
        XmlItem: Record "KFA Mailbox Item";
        ReceiptMgt: Codeunit "KFA Customer Receipt Mgt";
        Json: Codeunit "KFA Json";
        Document: JsonObject;
        Payment: JsonObject;
        ErrorText: Text;
    begin
        if FindXmlOfMessage(MailboxItem, XmlItem) then begin
            SetResult(MailboxItem, MailboxItem.Kind::"PDF Companion", MailboxItem.Status::Processed, StrSubstNo(PdfCompanionTok, XmlItem."File Name"));
            exit;
        end;
        if not ReadWithAI(MailboxItem, Document, ErrorText) then begin
            SetResult(MailboxItem, MailboxItem.Kind::"PDF Without XML", MailboxItem.Status::"Needs Attention", PdfAloneTok + ' ' + StrSubstNo(NotReadByAITok, ErrorText));
            exit;
        end;
        MailboxItem."Read By AI" := true;
        AIConfidence := Json.GetInteger(Document, 'confianza');
        AIWarnings := JoinTexts(Document, 'advertencias');
        case Json.GetText(Document, 'tipo') of
            'factura':
                ProcessAIInvoice(MailboxItem, Document);
            'comprobante_pago':
                begin
                    if not Json.GetObject(Document, 'pago', Payment) then
                        Clear(Payment);
                    ReceiptMgt.Process(MailboxItem, Payment, AIConfidence, AIWarnings);
                end;
            else
                SetResult(MailboxItem, MailboxItem.Kind::Other, MailboxItem.Status::Ignored, StrSubstNo(AIOtherTok, AIWarnings));
        end;
    end;

    local procedure ReadWithAI(var MailboxItem: Record "KFA Mailbox Item"; var Document: JsonObject; var ErrorText: Text): Boolean
    var
        Setup: Record "KFA Setup";
        Base64Convert: Codeunit "Base64 Convert";
        InStr: InStream;
        ContentBase64: Text;
        Handled: Boolean;
    begin
        MailboxItem.CalcFields(Content);
        if not MailboxItem.Content.HasValue() then begin
            ErrorText := EmptyFileTok;
            exit(false);
        end;
        MailboxItem.Content.CreateInStream(InStr);
        ContentBase64 := Base64Convert.ToBase64(InStr);
        OnBeforeReadWithAI(MailboxItem."File Name", ContentBase64, Document, Handled);
        if Handled then
            exit(true);
        Setup.GetRecordOnce();
        ClearLastError();
        if TryReadDocument(MailboxItem."File Name", ContentBase64, Document) then
            exit(true);
        ErrorText := GetLastErrorText();
        exit(false);
    end;

    [TryFunction]
    local procedure TryReadDocument(FileName: Text; ContentBase64: Text; var Document: JsonObject)
    var
        AIReader: Codeunit "KFA AI Reader";
    begin
        AIReader.ReadDocument(FileName, ContentBase64, Document);
    end;

    /// <summary>Factura impresa o en foto: se toman los datos que leyó la IA y sigue el camino de un XML.</summary>
    local procedure ProcessAIInvoice(var MailboxItem: Record "KFA Mailbox Item"; Document: JsonObject)
    var
        Json: Codeunit "KFA Json";
        Invoice: JsonObject;
        DocumentType: Text;
        Uuid: Text;
        Currency: Text;
    begin
        if not Json.GetObject(Document, 'factura', Invoice) then
            Clear(Invoice);
        DocumentType := UpperCase(CopyStr(Json.GetText(Invoice, 'tipo_comprobante'), 1, 1));
        if DocumentType = '' then
            DocumentType := 'I';
        MailboxItem."Document Type" := CopyStr(DocumentType, 1, MaxStrLen(MailboxItem."Document Type"));
        Uuid := UpperCase(Json.GetText(Invoice, 'uuid').Trim());
        if StrLen(Uuid) <> 36 then
            Uuid := '';
        MailboxItem.UUID := CopyStr(Uuid, 1, MaxStrLen(MailboxItem.UUID));
        MailboxItem."Issuer RFC" := CopyStr(CleanRfc(Json.GetText(Invoice, 'rfc_emisor')), 1, MaxStrLen(MailboxItem."Issuer RFC"));
        MailboxItem."Issuer Name" := CopyStr(Json.GetText(Invoice, 'nombre_emisor'), 1, MaxStrLen(MailboxItem."Issuer Name"));
        MailboxItem."Receiver RFC" := CopyStr(CleanRfc(Json.GetText(Invoice, 'rfc_receptor')), 1, MaxStrLen(MailboxItem."Receiver RFC"));
        MailboxItem."Vendor Invoice No." := CopyStr(UpperCase(DelChr(Json.GetText(Invoice, 'serie') + Json.GetText(Invoice, 'folio'), '=', ' ')), 1, MaxStrLen(MailboxItem."Vendor Invoice No."));
        if MailboxItem."Vendor Invoice No." = '' then
            MailboxItem."Vendor Invoice No." := CopyStr(MailboxItem.UUID, 1, MaxStrLen(MailboxItem."Vendor Invoice No."));
        MailboxItem."Document Date" := Json.GetDate(Invoice, 'fecha');
        MailboxItem.Subtotal := Json.GetDecimal(Invoice, 'subtotal');
        MailboxItem.Discount := Json.GetDecimal(Invoice, 'descuento');
        MailboxItem.Total := Json.GetDecimal(Invoice, 'total');
        Currency := UpperCase(Json.GetText(Invoice, 'moneda'));
        if not (Currency in ['', 'MXN', 'XXX']) then
            MailboxItem."Currency Code" := CopyStr(Currency, 1, MaxStrLen(MailboxItem."Currency Code"));
        MailboxItem."Mentioned References" := CopyStr(JoinTexts(Invoice, 'referencias'), 1, MaxStrLen(MailboxItem."Mentioned References"));
        MailboxItem.Modify();
        ProcessAIFields(MailboxItem);
    end;

    local procedure ProcessAIFields(var MailboxItem: Record "KFA Mailbox Item")
    begin
        if not IsForUs(MailboxItem) then
            exit;
        if IsDuplicate(MailboxItem) then
            exit;
        RouteByType(MailboxItem);
    end;

    /// <summary>
    /// Llegó el XML de una factura que antes se leyó del PDF. Si todavía no había documento de compra, la lectura del PDF
    /// se hace a un lado y sigue el XML. Si ya lo había, el XML sólo completa el UUID. Devuelve true si ya no hay más que hacer.
    /// </summary>
    local procedure SupersedeAIRead(var MailboxItem: Record "KFA Mailbox Item"): Boolean
    var
        Earlier: Record "KFA Mailbox Item";
        AgentTask: Record "KFA Agent Task";
        PurchaseHeader: Record "Purchase Header";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if not (MailboxItem."Document Type" in ['I', 'E']) then
            exit(false);
        if not FindAIReadTwin(MailboxItem, Earlier) then
            exit(false);
        if Earlier."Purchase Document No." = '' then begin
            if FindOpenTask(Earlier, AgentTask) then
                AgentMgt.Stop(AgentTask, StrSubstNo(XmlArrivedTok, MailboxItem."Entry No."));
            SetResult(Earlier, Earlier.Kind::"PDF Companion", Earlier.Status::Processed, StrSubstNo(XmlArrivedTok, MailboxItem."Entry No."));
            exit(false);
        end;
        MailboxItem.Kind := Earlier.Kind;
        MailboxItem."Vendor No." := Earlier."Vendor No.";
        MailboxItem."Purchase Document No." := Earlier."Purchase Document No.";
        PurchaseHeader.SetFilter("Document Type", '%1|%2', PurchaseHeader."Document Type"::Invoice, PurchaseHeader."Document Type"::"Credit Memo");
        PurchaseHeader.SetRange("No.", Earlier."Purchase Document No.");
        if not PurchaseHeader.FindFirst() then begin
            SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::Processed, StrSubstNo(XmlCompletesPostedTok, Earlier."Entry No.", Earlier."Purchase Document No."));
            exit(true);
        end;
        if PurchaseHeader."Fiscal Invoice Number PAC" = '' then begin
            PurchaseHeader."Fiscal Invoice Number PAC" := MailboxItem.UUID;
            PurchaseHeader.Modify();
        end;
        SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::Processed, StrSubstNo(XmlCompletesTok, Earlier."Entry No.", Earlier."Purchase Document No."));
        exit(true);
    end;

    /// <summary>La lectura con IA de la misma factura: por UUID, por RFC y folio, o porque llegó en el mismo correo.</summary>
    local procedure FindAIReadTwin(MailboxItem: Record "KFA Mailbox Item"; var Earlier: Record "KFA Mailbox Item"): Boolean
    begin
        Earlier.SetRange("Read By AI", true);
        Earlier.SetFilter(Kind, '%1|%2', Earlier.Kind::"Vendor Invoice", Earlier.Kind::"Vendor Credit Memo");
        Earlier.SetFilter(Status, '%1|%2', Earlier.Status::Processed, Earlier.Status::"Needs Attention");
        Earlier.SetFilter("Entry No.", '<>%1', MailboxItem."Entry No.");
        if MailboxItem.UUID <> '' then begin
            Earlier.SetRange(UUID, MailboxItem.UUID);
            if Earlier.FindFirst() then
                exit(true);
            Earlier.SetRange(UUID);
        end;
        if (MailboxItem."Issuer RFC" <> '') and (MailboxItem."Vendor Invoice No." <> '') then begin
            Earlier.SetRange("Issuer RFC", MailboxItem."Issuer RFC");
            Earlier.SetRange("Vendor Invoice No.", MailboxItem."Vendor Invoice No.");
            if Earlier.FindFirst() then
                exit(true);
            Earlier.SetRange("Issuer RFC");
            Earlier.SetRange("Vendor Invoice No.");
        end;
        if MailboxItem."Message ID" = '' then
            exit(false);
        Earlier.SetRange("Message ID", MailboxItem."Message ID");
        exit(Earlier.FindFirst());
    end;

    /// <summary>Para pruebas e integraciones: entrega la lectura del documento sin llamar a la IA.</summary>
    [IntegrationEvent(false, false)]
    procedure OnBeforeReadWithAI(FileName: Text; ContentBase64: Text; var Document: JsonObject; var Handled: Boolean)
    begin
    end;

    /// <summary>Si el PDF llegó antes que su XML en el mismo correo, ahora ya tiene pareja.</summary>
    local procedure MarkPdfCompanions(MailboxItem: Record "KFA Mailbox Item")
    var
        PdfItem: Record "KFA Mailbox Item";
    begin
        if MailboxItem."Message ID" = '' then
            exit;
        PdfItem.SetCurrentKey("Message ID");
        PdfItem.SetRange("Message ID", MailboxItem."Message ID");
        PdfItem.SetRange(Kind, PdfItem.Kind::"PDF Without XML");
        if PdfItem.FindSet() then
            repeat
                SetResult(PdfItem, PdfItem.Kind::"PDF Companion", PdfItem.Status::Processed, StrSubstNo(PdfCompanionTok, MailboxItem."File Name"));
            until PdfItem.Next() = 0;
    end;

    local procedure FindXmlOfMessage(MailboxItem: Record "KFA Mailbox Item"; var XmlItem: Record "KFA Mailbox Item"): Boolean
    begin
        if MailboxItem."Message ID" = '' then
            exit(false);
        XmlItem.SetCurrentKey("Message ID");
        XmlItem.SetRange("Message ID", MailboxItem."Message ID");
        XmlItem.SetFilter("Entry No.", '<>%1', MailboxItem."Entry No.");
        XmlItem.SetFilter("File Name", '@*.xml');
        exit(XmlItem.FindFirst());
    end;

    local procedure IsDuplicate(var MailboxItem: Record "KFA Mailbox Item"): Boolean
    var
        Earlier: Record "KFA Mailbox Item";
    begin
        case true of
            MailboxItem.UUID <> '':
                begin
                    Earlier.SetCurrentKey(UUID);
                    Earlier.SetRange(UUID, MailboxItem.UUID);
                end;
            MailboxItem."Read By AI" and (MailboxItem."Issuer RFC" <> '') and (MailboxItem."Vendor Invoice No." <> ''):
                begin
                    Earlier.SetRange("Issuer RFC", MailboxItem."Issuer RFC");
                    Earlier.SetRange("Vendor Invoice No.", MailboxItem."Vendor Invoice No.");
                end;
            else
                exit(false);
        end;
        // Un XML no es duplicado de la lectura con IA de su PDF: la reemplaza (SupersedeAIRead).
        if not MailboxItem."Read By AI" then
            Earlier.SetRange("Read By AI", false);
        Earlier.SetFilter("Entry No.", '<>%1', MailboxItem."Entry No.");
        Earlier.SetFilter(Status, '%1|%2', Earlier.Status::Processed, Earlier.Status::"Needs Attention");
        if not Earlier.FindFirst() then
            exit(false);
        SetResult(MailboxItem, Earlier.Kind, MailboxItem.Status::Duplicate, StrSubstNo(DuplicateTok, Earlier."Entry No."));
        exit(true);
    end;

    /// <summary>El complemento de pago del proveedor va a Complementos de pago de proveedores.</summary>
    local procedure ProcessComplement(var MailboxItem: Record "KFA Mailbox Item")
    var
        VendorComplement: Record "KFA Vendor Complement";
        Collections: Codeunit "KFA Collections Mgt";
        InStr: InStream;
        Uuid: Text;
        ErrorText: Text;
    begin
        MailboxItem.Kind := MailboxItem.Kind::"Vendor Payment Complement";
        MailboxItem.CalcFields(Content);
        MailboxItem.Content.CreateInStream(InStr);
        if not Collections.MatchVendorComplementStream(InStr, VendorComplement, Uuid, ErrorText) then begin
            SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::"Needs Attention", StrSubstNo(ComplementErrorTok, ErrorText));
            exit;
        end;
        Collections.MarkReceived(VendorComplement, Uuid);
        MailboxItem."Related Entry No." := VendorComplement."Entry No.";
        MailboxItem."Vendor No." := VendorComplement."Vendor No.";
        SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::Processed, StrSubstNo(ComplementTok, VendorComplement."Payment Document No."));
    end;

    // ───────────── Cuentas por pagar ─────────────

    local procedure ProcessVendorInvoice(var MailboxItem: Record "KFA Mailbox Item")
    var
        Vendor: Record Vendor;
        Collections: Codeunit "KFA Collections Mgt";
        CapturedAs: Code[20];
        Reason: Text;
        Doubt: Text;
        Confidence: Decimal;
    begin
        MailboxItem.Kind := MailboxItem.Kind::"Vendor Invoice";
        if not Collections.FindVendorByRfc(MailboxItem."Issuer RFC", Vendor) then begin
            Reason := StrSubstNo(UnknownVendorTok, MailboxItem."Vendor Invoice No.", MailboxItem."Issuer Name", MailboxItem."Issuer RFC", Collections.Money(MailboxItem.Total));
            CreateTask(MailboxItem, Reason, 0, StrSubstNo(UnknownVendorDoubtTok, MailboxItem."Issuer RFC"));
            exit;
        end;
        MailboxItem."Vendor No." := Vendor."No.";
        if AlreadyCaptured(MailboxItem, CapturedAs) then begin
            SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::Duplicate, StrSubstNo(AlreadyCapturedTok, CapturedAs));
            exit;
        end;
        ProposeReceipts(MailboxItem, Reason, Confidence, Doubt);
        CreateTask(MailboxItem, Reason, Confidence, Doubt);
    end;

    /// <summary>
    /// Empata el subtotal (menos descuento) con lo recibido y no facturado del proveedor: primero lo que el XML menciona,
    /// luego una sola recepción por el mismo importe y al final todas juntas. Deja las recepciones en el documento.
    /// </summary>
    local procedure ProposeReceipts(var MailboxItem: Record "KFA Mailbox Item"; var Reason: Text; var Confidence: Decimal; var Doubt: Text)
    var
        Vendor: Record Vendor;
        Collections: Codeunit "KFA Collections Mgt";
        Pending: Dictionary of [Code[20], Decimal];
        Orders: Dictionary of [Code[20], Code[20]];
        Receipt: Code[20];
        Referenced: Text;
        SameAmount: Code[20];
        AllReceipts: Text;
        XmlText: Text;
        Net: Decimal;
        ReferencedAmount: Decimal;
        AllAmount: Decimal;
        Tolerance: Decimal;
        SameCount: Integer;
        OrderNo: Code[20];
    begin
        if not Vendor.Get(MailboxItem."Vendor No.") then
            Clear(Vendor);
        Net := MailboxItem.Subtotal - MailboxItem.Discount;
        Tolerance := AmountTolerance();
        if MailboxItem."Read By AI" then
            XmlText := Compact(MailboxItem."Mentioned References")
        else
            XmlText := Compact(ContentText(MailboxItem));
        CollectPending(MailboxItem."Vendor No.", Pending, Orders);
        foreach Receipt in Pending.Keys() do begin
            AllReceipts := AddItem(AllReceipts, Receipt);
            AllAmount += Pending.Get(Receipt);
            if Mentions(XmlText, Receipt) or Mentions(XmlText, Orders.Get(Receipt)) then begin
                Referenced := AddItem(Referenced, Receipt);
                ReferencedAmount += Pending.Get(Receipt);
            end;
            if Abs(Pending.Get(Receipt) - Net) <= Tolerance then begin
                SameCount += 1;
                SameAmount := Receipt;
            end;
        end;

        case true of
            (Referenced <> '') and (Abs(ReferencedAmount - Net) <= Tolerance):
                begin
                    SetMatch(MailboxItem, Referenced, ReferencedAmount, StrSubstNo(ReferenceEvidenceTok, Referenced), Reason);
                    Confidence := 95;
                end;
            Referenced <> '':
                SetDifference(MailboxItem, Vendor, Referenced, ReferencedAmount, Net, Reason, Doubt);
            SameCount = 1:
                begin
                    SetMatch(MailboxItem, SameAmount, Pending.Get(SameAmount), AmountEvidenceTok, Reason);
                    Confidence := 85;
                    Doubt := AmountOnlyDoubtTok;
                end;
            SameCount > 1:
                begin
                    Reason := StrSubstNo(NoOrderTok, MailboxItem."Vendor Invoice No.", Vendor."No.", Vendor.Name, Collections.Money(MailboxItem.Total));
                    Doubt := StrSubstNo(AmbiguousDoubtTok, SameCount);
                end;
            (Pending.Count() > 1) and (Abs(AllAmount - Net) <= Tolerance):
                begin
                    SetMatch(MailboxItem, AllReceipts, AllAmount, StrSubstNo(SeveralEvidenceTok, Pending.Count()), Reason);
                    Confidence := 75;
                    Doubt := StrSubstNo(SeveralDoubtTok, Pending.Count());
                end;
            Pending.Count() = 1:
                SetDifference(MailboxItem, Vendor, AllReceipts, AllAmount, Net, Reason, Doubt);
            Pending.Count() > 1:
                begin
                    Reason := StrSubstNo(DifferenceTok, MailboxItem."Vendor Invoice No.", Vendor."No.", Vendor.Name, Collections.Money(MailboxItem.Total),
                        Collections.Money(Net), AllReceipts, Collections.Money(AllAmount), Collections.Money(Net - AllAmount));
                    Doubt := StrSubstNo(AmbiguousDoubtTok, Pending.Count());
                end;
            else
                if FindOpenOrder(MailboxItem."Vendor No.", Net, Tolerance, OrderNo) then begin
                    Reason := StrSubstNo(NotReceivedTok, MailboxItem."Vendor Invoice No.", Vendor."No.", Vendor.Name, Collections.Money(MailboxItem.Total), OrderNo);
                    Doubt := StrSubstNo(NotReceivedDoubtTok, OrderNo);
                end else begin
                    Reason := StrSubstNo(NoOrderTok, MailboxItem."Vendor Invoice No.", Vendor."No.", Vendor.Name, Collections.Money(MailboxItem.Total));
                    Doubt := NoOrderDoubtTok;
                end;
        end;
    end;

    local procedure SetMatch(var MailboxItem: Record "KFA Mailbox Item"; Receipts: Text; ReceivedAmount: Decimal; Evidence: Text; var Reason: Text)
    var
        Vendor: Record Vendor;
        Collections: Codeunit "KFA Collections Mgt";
    begin
        if not Vendor.Get(MailboxItem."Vendor No.") then
            Clear(Vendor);
        MailboxItem."Receipt Nos." := CopyStr(Receipts, 1, MaxStrLen(MailboxItem."Receipt Nos."));
        Reason := StrSubstNo(MatchedTok, MailboxItem."Vendor Invoice No.", Vendor."No.", Vendor.Name, Collections.Money(MailboxItem.Total),
            Collections.Money(ReceivedAmount), Receipts, Evidence);
    end;

    local procedure SetDifference(var MailboxItem: Record "KFA Mailbox Item"; Vendor: Record Vendor; Receipts: Text; ReceivedAmount: Decimal; Net: Decimal; var Reason: Text; var Doubt: Text)
    var
        CompanyInformation: Record "Company Information";
        Collections: Codeunit "KFA Collections Mgt";
        Body: Text;
    begin
        if not CompanyInformation.Get() then
            Clear(CompanyInformation);
        MailboxItem."Receipt Nos." := CopyStr(Receipts, 1, MaxStrLen(MailboxItem."Receipt Nos."));
        Body := StrSubstNo(DifferenceBodyTok, Vendor.Name, MailboxItem."Vendor Invoice No.", MailboxItem.UUID, Collections.Money(Net),
            Collections.Money(ReceivedAmount), Receipts, CompanyInformation.Name);
        Reason := StrSubstNo(DifferenceTok, MailboxItem."Vendor Invoice No.", Vendor."No.", Vendor.Name, Collections.Money(MailboxItem.Total),
            Collections.Money(Net), Receipts, Collections.Money(ReceivedAmount), Collections.Money(Net - ReceivedAmount)) +
            NewLine() + NewLine() + Lines(StrSubstNo(DraftTok, Vendor."E-Mail", StrSubstNo(DifferenceSubjectTok, MailboxItem."Vendor Invoice No."), Body));
        Doubt := DifferenceDoubtTok;
    end;

    /// <summary>Lo recibido y no facturado del proveedor, por recepción (importe sin IVA) y la orden de cada una.</summary>
    local procedure CollectPending(VendorNo: Code[20]; var Pending: Dictionary of [Code[20], Decimal]; var Orders: Dictionary of [Code[20], Code[20]])
    var
        PurchRcptLine: Record "Purch. Rcpt. Line";
        LineAmount: Decimal;
    begin
        PurchRcptLine.SetRange("Buy-from Vendor No.", VendorNo);
        PurchRcptLine.SetFilter("Qty. Rcd. Not Invoiced", '<>0');
        if PurchRcptLine.FindSet() then
            repeat
                LineAmount := Round(PurchRcptLine."Qty. Rcd. Not Invoiced" * PurchRcptLine."Direct Unit Cost" * (1 - PurchRcptLine."Line Discount %" / 100), 0.01);
                if Pending.ContainsKey(PurchRcptLine."Document No.") then
                    Pending.Set(PurchRcptLine."Document No.", Pending.Get(PurchRcptLine."Document No.") + LineAmount)
                else begin
                    Pending.Add(PurchRcptLine."Document No.", LineAmount);
                    Orders.Add(PurchRcptLine."Document No.", PurchRcptLine."Order No.");
                end;
            until PurchRcptLine.Next() = 0;
    end;

    local procedure FindOpenOrder(VendorNo: Code[20]; Net: Decimal; Tolerance: Decimal; var OrderNo: Code[20]): Boolean
    var
        PurchaseHeader: Record "Purchase Header";
    begin
        PurchaseHeader.SetRange("Document Type", PurchaseHeader."Document Type"::Order);
        PurchaseHeader.SetRange("Buy-from Vendor No.", VendorNo);
        PurchaseHeader.SetAutoCalcFields(Amount);
        if PurchaseHeader.FindSet() then
            repeat
                if Abs(PurchaseHeader.Amount - Net) <= Tolerance then begin
                    OrderNo := PurchaseHeader."No.";
                    exit(true);
                end;
            until PurchaseHeader.Next() = 0;
        exit(false);
    end;

    local procedure AlreadyCaptured(MailboxItem: Record "KFA Mailbox Item"; var CapturedAs: Code[20]): Boolean
    var
        PurchInvHeader: Record "Purch. Inv. Header";
        PurchaseHeader: Record "Purchase Header";
    begin
        if MailboxItem."Vendor Invoice No." <> '' then begin
            PurchInvHeader.SetRange("Buy-from Vendor No.", MailboxItem."Vendor No.");
            PurchInvHeader.SetRange("Vendor Invoice No.", MailboxItem."Vendor Invoice No.");
            if PurchInvHeader.FindFirst() then begin
                CapturedAs := PurchInvHeader."No.";
                exit(true);
            end;
            PurchaseHeader.SetRange("Document Type", PurchaseHeader."Document Type"::Invoice);
            PurchaseHeader.SetRange("Buy-from Vendor No.", MailboxItem."Vendor No.");
            PurchaseHeader.SetRange("Vendor Invoice No.", MailboxItem."Vendor Invoice No.");
            if PurchaseHeader.FindFirst() then begin
                CapturedAs := PurchaseHeader."No.";
                exit(true);
            end;
        end;
        PurchInvHeader.Reset();
        PurchInvHeader.SetRange("Fiscal Invoice Number PAC", MailboxItem.UUID);
        if (MailboxItem.UUID <> '') and PurchInvHeader.FindFirst() then begin
            CapturedAs := PurchInvHeader."No.";
            exit(true);
        end;
        exit(false);
    end;

    local procedure ProcessVendorCredit(var MailboxItem: Record "KFA Mailbox Item")
    var
        Vendor: Record Vendor;
        Collections: Codeunit "KFA Collections Mgt";
    begin
        MailboxItem.Kind := MailboxItem.Kind::"Vendor Credit Memo";
        if not Collections.FindVendorByRfc(MailboxItem."Issuer RFC", Vendor) then begin
            CreateTask(MailboxItem, StrSubstNo(UnknownVendorTok, MailboxItem."Vendor Invoice No.", MailboxItem."Issuer Name", MailboxItem."Issuer RFC",
                Collections.Money(MailboxItem.Total)), 0, StrSubstNo(UnknownVendorDoubtTok, MailboxItem."Issuer RFC"));
            exit;
        end;
        MailboxItem."Vendor No." := Vendor."No.";
        CreateTask(MailboxItem, StrSubstNo(CreditTok, MailboxItem."Vendor Invoice No.", Vendor."No.", Vendor.Name, Collections.Money(MailboxItem.Total), MailboxItem.UUID),
            90, CreditDoubtTok);
    end;

    local procedure CreateTask(var MailboxItem: Record "KFA Mailbox Item"; Reason: Text; Confidence: Decimal; Doubt: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Collections: Codeunit "KFA Collections Mgt";
        Problems: List of [Text];
        Title: Text;
        Name: Text;
    begin
        if MailboxItem."Read By AI" then
            AddAIReading(MailboxItem, Reason, Confidence, Doubt);
        Name := MailboxItem."Issuer Name";
        if MailboxItem."Vendor No." <> '' then
            Name := VendorName(MailboxItem."Vendor No.");
        if MailboxItem.Kind = MailboxItem.Kind::"Vendor Credit Memo" then
            Title := StrSubstNo(CreditTitleTok, MailboxItem."Vendor Invoice No.", Name, Collections.Money(MailboxItem.Total))
        else
            Title := StrSubstNo(InvoiceTitleTok, MailboxItem."Vendor Invoice No.", Name, Collections.Money(MailboxItem.Total));
        AgentTask.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::Payables, Title, Source(MailboxItem), MailboxItem.Total, Confidence, Reason, RulesProviderTok, ''));
        AgentTask."Due Date" := WorkDate();
        AgentTask."Result Reference" := MailboxItem.UUID;
        AgentTask.Modify();
        SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::"Needs Attention", StrSubstNo(WaitingTok, Reason));

        if MailboxItem."Vendor No." = '' then begin
            AgentMgt.SendToPerson(AgentTask, Doubt);
            exit;
        end;
        CheckVendor(MailboxItem, Problems);
        if AgentMgt.Route(AgentTask, Problems, Doubt) then
            ExecuteAutomatically(AgentTask, MailboxItem);
    end;

    /// <summary>Sin XML nunca va solo: la duda dice que se leyó con IA y la razón trae el correo para pedir el XML.</summary>
    local procedure AddAIReading(MailboxItem: Record "KFA Mailbox Item"; var Reason: Text; var Confidence: Decimal; var Doubt: Text)
    var
        Vendor: Record Vendor;
        CompanyInformation: Record "Company Information";
        Collections: Codeunit "KFA Collections Mgt";
        AIDoubt: Text;
        Recipient: Text;
        Body: Text;
    begin
        if not CompanyInformation.Get() then
            Clear(CompanyInformation);
        if not Vendor.Get(MailboxItem."Vendor No.") then begin
            Clear(Vendor);
            Vendor.Name := CopyStr(MailboxItem."Issuer Name", 1, MaxStrLen(Vendor.Name));
        end;
        Recipient := Vendor."E-Mail";
        if Recipient = '' then
            Recipient := MailboxItem.Sender;
        AIDoubt := StrSubstNo(AIDoubtTok, MailboxItem."File Name");
        if AIWarnings <> '' then
            AIDoubt += ' ' + StrSubstNo(AIWarningsTok, AIWarnings);
        if Doubt <> '' then
            AIDoubt += ' ' + Doubt;
        Doubt := AIDoubt;
        if (AIConfidence > 0) and (Confidence > AIConfidence) then
            Confidence := AIConfidence;
        Body := StrSubstNo(XmlBodyTok, Vendor.Name, MailboxItem."Vendor Invoice No.", Collections.Money(MailboxItem.Total), CompanyInformation.Name);
        Reason += NewLine() + NewLine() + Lines(StrSubstNo(DraftTok, Recipient, StrSubstNo(XmlSubjectTok, MailboxItem."Vendor Invoice No."), Body));
    end;

    local procedure CheckVendor(MailboxItem: Record "KFA Mailbox Item"; var Problems: List of [Text])
    var
        Vendor: Record Vendor;
    begin
        if Vendor.Get(MailboxItem."Vendor No.") then
            if Vendor.Blocked = Vendor.Blocked::All then
                Problems.Add(StrSubstNo(VendorBlockedTok, Vendor."No."));
    end;

    /// <summary>Con autonomía ganada y sin dudas: la factura queda lista (nunca se registra) y la tarea dice que lo hizo solo.</summary>
    local procedure ExecuteAutomatically(var AgentTask: Record "KFA Agent Task"; var MailboxItem: Record "KFA Mailbox Item")
    var
        AgentMgt: Codeunit "KFA Agent Mgt";
        DocumentNo: Code[20];
    begin
        DocumentNo := CreatePurchaseDocument(MailboxItem);
        AgentMgt.MarkDoneAutomatically(AgentTask, DocumentNo);
    end;

    /// <summary>
    /// Crea la factura (o nota de crédito) de compra con el proveedor, el folio, la fecha y el UUID, y trae las líneas de
    /// las recepciones propuestas. Nunca registra.
    /// </summary>
    procedure CreatePurchaseDocument(var MailboxItem: Record "KFA Mailbox Item"): Code[20]
    var
        PurchaseHeader: Record "Purchase Header";
        PurchRcptLine: Record "Purch. Rcpt. Line";
        PurchGetReceipt: Codeunit "Purch.-Get Receipt";
        Audit: Codeunit "KFA Audit";
        Credit: Boolean;
    begin
        if MailboxItem."Vendor No." = '' then
            Error(NoVendorErr, MailboxItem."Entry No.", MailboxItem."Issuer RFC");
        Credit := MailboxItem.Kind = MailboxItem.Kind::"Vendor Credit Memo";
        PurchaseHeader.Init();
        if Credit then
            PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::"Credit Memo"
        else
            PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Invoice;
        PurchaseHeader.Insert(true);
        PurchaseHeader.Validate("Buy-from Vendor No.", MailboxItem."Vendor No.");
        if MailboxItem."Document Date" <> 0D then
            PurchaseHeader.Validate("Document Date", MailboxItem."Document Date");
        if Credit then
            PurchaseHeader.Validate("Vendor Cr. Memo No.", MailboxItem."Vendor Invoice No.")
        else
            PurchaseHeader.Validate("Vendor Invoice No.", MailboxItem."Vendor Invoice No.");
        PurchaseHeader."Fiscal Invoice Number PAC" := MailboxItem.UUID;
        PurchaseHeader.Modify(true);

        if (not Credit) and (MailboxItem."Receipt Nos." <> '') then begin
            PurchRcptLine.SetFilter("Document No.", MailboxItem."Receipt Nos.".Replace(SeparatorTok, FilterSeparatorTok));
            PurchRcptLine.SetRange("Buy-from Vendor No.", MailboxItem."Vendor No.");
            PurchRcptLine.SetFilter("Qty. Rcd. Not Invoiced", '<>0');
            PurchGetReceipt.SetPurchHeader(PurchaseHeader);
            PurchGetReceipt.CreateInvLines(PurchRcptLine);
        end;

        MailboxItem."Purchase Document No." := PurchaseHeader."No.";
        if Credit then
            SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::Processed, StrSubstNo(CreditReadyTok, PurchaseHeader."No."))
        else
            SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::Processed, StrSubstNo(InvoiceReadyTok, PurchaseHeader."No."));
        Audit.Log(AuditCreatedTok, PurchaseHeader.TableCaption(), PurchaseHeader."No.",
            StrSubstNo(AuditLogTok, MailboxItem."Vendor Invoice No.", MailboxItem.UUID, MailboxItem."Entry No."));
        exit(PurchaseHeader."No.");
    end;

    /// <summary>La persona confirmó: la factura o nota de crédito queda lista para revisar y registrar.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnExecuteTask', '', false, false)]
    local procedure ExecuteTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        MailboxItem: Record "KFA Mailbox Item";
    begin
        if not FindItem(AgentTask, MailboxItem) then
            exit;
        Handled := true;
        if MailboxItem."Purchase Document No." <> '' then
            exit;
        AgentTask."Result Reference" := CreatePurchaseDocument(MailboxItem);
        AgentTask.Modify();
    end;

    /// <summary>El muestreo marcó como incorrecta una factura que el asistente dejó lista solo: se borra si no se registró.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnRevertTask', '', false, false)]
    local procedure RevertTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        MailboxItem: Record "KFA Mailbox Item";
        PurchaseHeader: Record "Purchase Header";
    begin
        if not FindItem(AgentTask, MailboxItem) then
            exit;
        if MailboxItem."Purchase Document No." = '' then
            exit;
        PurchaseHeader.SetFilter("Document Type", '%1|%2', PurchaseHeader."Document Type"::Invoice, PurchaseHeader."Document Type"::"Credit Memo");
        PurchaseHeader.SetRange("No.", MailboxItem."Purchase Document No.");
        if not PurchaseHeader.FindFirst() then begin
            SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::"Needs Attention", StrSubstNo(PostedCannotRevertTok, MailboxItem."Purchase Document No."));
            exit;
        end;
        PurchaseHeader.Delete(true);
        SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::"Needs Attention", StrSubstNo(RevertedTok, MailboxItem."Purchase Document No.", AgentTask.Feedback));
        MailboxItem."Purchase Document No." := '';
        MailboxItem.Modify();
        Handled := true;
    end;

    /// <summary>La persona dice de qué proveedor es, o qué recepción u orden cubre la factura.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnInstructionGiven', '', false, false)]
    local procedure InstructionGiven(var AgentTask: Record "KFA Agent Task"; Instruction: Text)
    var
        MailboxItem: Record "KFA Mailbox Item";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Collections: Codeunit "KFA Collections Mgt";
        Problems: List of [Text];
        Reason: Text;
        Doubt: Text;
        Confidence: Decimal;
    begin
        if not FindItem(AgentTask, MailboxItem) then
            exit;
        if MailboxItem."Purchase Document No." <> '' then
            exit;
        if not ApplyInstruction(MailboxItem, Instruction) then begin
            AgentMgt.SendToPerson(AgentTask, StrSubstNo(NotUnderstoodTok, Instruction));
            exit;
        end;
        if MailboxItem."Receipt Nos." = '' then
            ProposeReceipts(MailboxItem, Reason, Confidence, Doubt)
        else
            SetMatch(MailboxItem, MailboxItem."Receipt Nos.", ReceiptAmount(MailboxItem), StrSubstNo(ReferenceEvidenceTok, MailboxItem."Receipt Nos."), Reason);
        SetResult(MailboxItem, MailboxItem.Kind, MailboxItem.Status::"Needs Attention", StrSubstNo(WaitingTok, Reason));
        AgentTask.Reasoning := CopyStr(Reason, 1, MaxStrLen(AgentTask.Reasoning));
        AgentTask.Title := CopyStr(StrSubstNo(InvoiceTitleTok, MailboxItem."Vendor Invoice No.", VendorName(MailboxItem."Vendor No."), Collections.Money(MailboxItem.Total)), 1, MaxStrLen(AgentTask.Title));
        AgentTask.Modify();
        CheckVendor(MailboxItem, Problems);
        AgentMgt.Route(AgentTask, Problems, InstructionDoubtTok);
    end;

    local procedure ApplyInstruction(var MailboxItem: Record "KFA Mailbox Item"; Instruction: Text): Boolean
    var
        Vendor: Record Vendor;
        Collections: Codeunit "KFA Collections Mgt";
        Pending: Dictionary of [Code[20], Decimal];
        Orders: Dictionary of [Code[20], Code[20]];
        Receipt: Code[20];
        Words: List of [Text];
        Word: Text;
        Token: Text;
        Found: Boolean;
    begin
        Words := UpperCase(ConvertStr(Instruction, ',;:()«»"', '        ')).Split(' ');
        foreach Word in Words do begin
            Token := DelChr(Word.Trim(), '>', '.');
            if (StrLen(Token) >= 2) and (StrLen(Token) <= 20) then begin
                if MailboxItem."Vendor No." = '' then
                    if Vendor.Get(CopyStr(Token, 1, MaxStrLen(Vendor."No."))) or Collections.FindVendorByRfc(Token, Vendor) then begin
                        MailboxItem."Vendor No." := Vendor."No.";
                        Found := true;
                    end;
                if MailboxItem."Vendor No." <> '' then begin
                    Clear(Pending);
                    Clear(Orders);
                    CollectPending(MailboxItem."Vendor No.", Pending, Orders);
                    foreach Receipt in Pending.Keys() do
                        if (Receipt = Token) or (Orders.Get(Receipt) = Token) then begin
                            MailboxItem."Receipt Nos." := CopyStr(AddItem(MailboxItem."Receipt Nos.", Receipt), 1, MaxStrLen(MailboxItem."Receipt Nos."));
                            Found := true;
                        end;
                end;
            end;
        end;
        if Found then
            MailboxItem.Modify();
        exit(Found);
    end;

    local procedure ReceiptAmount(MailboxItem: Record "KFA Mailbox Item"): Decimal
    var
        Pending: Dictionary of [Code[20], Decimal];
        Orders: Dictionary of [Code[20], Code[20]];
        Receipt: Code[20];
        Total: Decimal;
    begin
        CollectPending(MailboxItem."Vendor No.", Pending, Orders);
        foreach Receipt in Pending.Keys() do
            if StrPos(SeparatorTok + MailboxItem."Receipt Nos." + SeparatorTok, SeparatorTok + Receipt + SeparatorTok) > 0 then
                Total += Pending.Get(Receipt);
        exit(Total);
    end;

    // ───────────── Lectura del XML ─────────────

    local procedure ReadXml(var MailboxItem: Record "KFA Mailbox Item"; var Document: XmlDocument): Boolean
    var
        InStr: InStream;
    begin
        MailboxItem.CalcFields(Content);
        if not MailboxItem.Content.HasValue() then
            exit(false);
        MailboxItem.Content.CreateInStream(InStr);
        exit(XmlDocument.ReadFrom(InStr, Document));
    end;

    local procedure ContentText(var MailboxItem: Record "KFA Mailbox Item"): Text
    var
        Document: XmlDocument;
        XmlText: Text;
    begin
        if not ReadXml(MailboxItem, Document) then
            exit('');
        Document.WriteTo(XmlText);
        exit(XmlText);
    end;

    local procedure ReadHeader(var MailboxItem: Record "KFA Mailbox Item"; Document: XmlDocument)
    var
        Series: Text;
        Folio: Text;
        DateText: Text;
        Currency: Text;
    begin
        MailboxItem."Document Type" := CopyStr(UpperCase(AttributeOf(Document, 'Comprobante', 'TipoDeComprobante')), 1, MaxStrLen(MailboxItem."Document Type"));
        MailboxItem.UUID := CopyStr(UpperCase(AttributeOf(Document, 'TimbreFiscalDigital', 'UUID')), 1, MaxStrLen(MailboxItem.UUID));
        MailboxItem."Issuer RFC" := CopyStr(UpperCase(AttributeOf(Document, 'Emisor', 'Rfc')), 1, MaxStrLen(MailboxItem."Issuer RFC"));
        MailboxItem."Issuer Name" := CopyStr(AttributeOf(Document, 'Emisor', 'Nombre'), 1, MaxStrLen(MailboxItem."Issuer Name"));
        MailboxItem."Receiver RFC" := CopyStr(UpperCase(AttributeOf(Document, 'Receptor', 'Rfc')), 1, MaxStrLen(MailboxItem."Receiver RFC"));
        Series := AttributeOf(Document, 'Comprobante', 'Serie');
        Folio := AttributeOf(Document, 'Comprobante', 'Folio');
        if Series + Folio <> '' then
            MailboxItem."Vendor Invoice No." := CopyStr(UpperCase(Series + Folio), 1, MaxStrLen(MailboxItem."Vendor Invoice No."))
        else
            MailboxItem."Vendor Invoice No." := CopyStr(MailboxItem.UUID, 1, MaxStrLen(MailboxItem."Vendor Invoice No."));
        DateText := AttributeOf(Document, 'Comprobante', 'Fecha');
        if StrLen(DateText) >= 10 then
            if not Evaluate(MailboxItem."Document Date", CopyStr(DateText, 1, 10), 9) then
                MailboxItem."Document Date" := 0D;
        MailboxItem.Subtotal := DecimalOf(AttributeOf(Document, 'Comprobante', 'SubTotal'));
        MailboxItem.Discount := DecimalOf(AttributeOf(Document, 'Comprobante', 'Descuento'));
        MailboxItem.Total := DecimalOf(AttributeOf(Document, 'Comprobante', 'Total'));
        Currency := UpperCase(AttributeOf(Document, 'Comprobante', 'Moneda'));
        if not (Currency in ['', 'MXN', 'XXX']) then
            MailboxItem."Currency Code" := CopyStr(Currency, 1, MaxStrLen(MailboxItem."Currency Code"));
    end;

    local procedure AttributeOf(Document: XmlDocument; ElementName: Text; AttributeName: Text): Text
    var
        Node: XmlNode;
        Attribute: XmlAttribute;
    begin
        if not Document.SelectSingleNode('//*[local-name()=''' + ElementName + ''']', Node) then
            exit('');
        if not Node.IsXmlElement() then
            exit('');
        if not Node.AsXmlElement().Attributes().Get(AttributeName, Attribute) then
            exit('');
        exit(Attribute.Value());
    end;

    local procedure DecimalOf(Value: Text): Decimal
    var
        Result: Decimal;
    begin
        if Evaluate(Result, Value, 9) then
            exit(Result);
        exit(0);
    end;

    // ───────────── Utilerías ─────────────

    local procedure SetResult(var MailboxItem: Record "KFA Mailbox Item"; Kind: Enum "KFA Mailbox Kind"; NewStatus: Enum "KFA Mailbox Status"; Note: Text)
    begin
        MailboxItem.Kind := Kind;
        MailboxItem.Status := NewStatus;
        MailboxItem.Note := CopyStr(Note, 1, MaxStrLen(MailboxItem.Note));
        MailboxItem.Modify();
    end;

    local procedure AmountTolerance(): Decimal
    var
        Setup: Record "KFA Setup";
    begin
        Setup.GetRecordOnce();
        exit(Setup."AP Amount Tolerance");
    end;

    local procedure VendorName(VendorNo: Code[20]): Text
    var
        Vendor: Record Vendor;
    begin
        if Vendor.Get(VendorNo) then
            exit(Vendor.Name);
        exit('');
    end;

    local procedure Mentions(XmlText: Text; Value: Code[20]): Boolean
    var
        Compacted: Text;
    begin
        Compacted := Compact(Value);
        if StrLen(Compacted) < 4 then
            exit(false);
        exit(XmlText.Contains(Compacted));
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

    local procedure FindOpenTask(MailboxItem: Record "KFA Mailbox Item"; var AgentTask: Record "KFA Agent Task"): Boolean
    begin
        AgentTask.Reset();
        AgentTask.SetRange("Source Reference", CopyStr(Source(MailboxItem), 1, MaxStrLen(AgentTask."Source Reference")));
        AgentTask.SetFilter(Status, '%1|%2', AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval");
        exit(AgentTask.FindLast());
    end;

    /// <summary>Lee «CXP 12». Devuelve false si la tarea no es del buzón.</summary>
    local procedure FindItem(AgentTask: Record "KFA Agent Task"; var MailboxItem: Record "KFA Mailbox Item"): Boolean
    var
        Reference: Text;
        EntryNo: Integer;
    begin
        Reference := AgentTask."Source Reference";
        if not Reference.StartsWith(InvoiceKindTok + ' ') then
            exit(false);
        if not Evaluate(EntryNo, CopyStr(Reference, StrLen(InvoiceKindTok) + 2)) then
            exit(false);
        if not MailboxItem.Get(EntryNo) then
            Error(ItemMissingErr, EntryNo);
        exit(true);
    end;

    local procedure Source(MailboxItem: Record "KFA Mailbox Item"): Text
    begin
        exit(StrSubstNo(SourceTok, InvoiceKindTok, Format(MailboxItem."Entry No.", 0, 9)));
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

    local procedure CleanRfc(Value: Text): Text
    begin
        exit(UpperCase(DelChr(Value, '=', ' -.')));
    end;

    local procedure Lines(Value: Text): Text
    begin
        exit(Value.Replace('\', NewLine()));
    end;

    local procedure NewLine(): Text
    var
        Lf: Text[1];
    begin
        Lf[1] := 10;
        exit(Lf);
    end;
}

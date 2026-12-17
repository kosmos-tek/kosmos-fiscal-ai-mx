/// <summary>Buzón único: todo lo que llega a facturas@ (facturas, PDF, fotos y comprobantes de pago) y en qué quedó.</summary>
page 50521 "KFA Mailbox"
{
    Caption = 'Buzón único';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "KFA Mailbox Item";
    SourceTableView = sorting("Entry No.") order(descending);
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(EntryNo; Rec."Entry No.")
                {
                    ToolTip = 'Folio en el buzón.';
                }
                field(ReceivedAt; Rec."Received At")
                {
                    ToolTip = 'Cuándo llegó.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Procesado, necesita tu atención, archivado sin procesar o duplicado.';
                    StyleExpr = StatusStyle;
                }
                field(Kind; Rec.Kind)
                {
                    ToolTip = 'Qué es: factura, nota de crédito o complemento de proveedor, comprobante de pago de un cliente, recibo de nómina, PDF, o algo que no es de esta empresa.';
                }
                field(ReadByAI; Rec."Read By AI")
                {
                    ToolTip = 'Llegó en PDF o foto sin XML y los datos se leyeron con IA: revísalos antes de confirmar.';
                }
                field(Note; Rec.Note)
                {
                    ToolTip = 'Qué hizo el asistente y, si hace falta, qué hacer.';
                }
                field(IssuerName; Rec."Issuer Name")
                {
                    ToolTip = 'Quién emitió el CFDI.';
                }
                field(IssuerRFC; Rec."Issuer RFC")
                {
                    ToolTip = 'RFC de quien emitió el CFDI.';
                }
                field(VendorNo; Rec."Vendor No.")
                {
                    ToolTip = 'Proveedor en Business Central.';
                }
                field(VendorInvoiceNo; Rec."Vendor Invoice No.")
                {
                    ToolTip = 'Serie y folio del CFDI.';
                }
                field(DocumentDate; Rec."Document Date")
                {
                    ToolTip = 'Fecha del CFDI.';
                }
                field(Subtotal; Rec.Subtotal)
                {
                    ToolTip = 'Subtotal del CFDI, sin impuestos.';
                }
                field(Total; Rec.Total)
                {
                    ToolTip = 'Total del CFDI.';
                }
                field(ReceiptNos; Rec."Receipt Nos.")
                {
                    ToolTip = 'Recepciones con las que se empató la factura.';
                }
                field(PurchaseDocumentNo; Rec."Purchase Document No.")
                {
                    ToolTip = 'Factura o nota de crédito de compra que quedó lista.';
                }
                field(CustomerNo; Rec."Customer No.")
                {
                    ToolTip = 'Cliente que mandó el comprobante de pago.';
                }
                field(AppliesToInvoices; Rec."Applies-to Invoices")
                {
                    ToolTip = 'Facturas del cliente a las que se aplica el cobro.';
                }
                field(BankAccountNo; Rec."Bank Account No.")
                {
                    ToolTip = 'Cuenta bancaria a la que llegó el pago.';
                }
                field(PaymentReference; Rec."Payment Reference")
                {
                    ToolTip = 'Clave de rastreo SPEI o referencia del comprobante de pago.';
                }
                field(JournalDocumentNo; Rec."Journal Document No.")
                {
                    ToolTip = 'Documento del cobro en el diario, sin registrar.';
                }
                field(MentionedReferences; Rec."Mentioned References")
                {
                    ToolTip = 'Órdenes, recepciones o facturas que menciona el documento leído con IA.';
                    Visible = false;
                }
                field(UUID; Rec.UUID)
                {
                    ToolTip = 'Folio fiscal del CFDI.';
                }
                field(FileName; Rec."File Name")
                {
                    ToolTip = 'Nombre del archivo.';
                }
                field(Sender; Rec.Sender)
                {
                    ToolTip = 'Quién lo mandó.';
                }
                field(Subject; Rec.Subject)
                {
                    ToolTip = 'Asunto del correo.';
                }
                field(Source; Rec.Source)
                {
                    ToolTip = 'Por dónde llegó: correo, API o subido a mano.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Upload)
            {
                Caption = 'Subir XML, PDF o foto';
                ToolTip = 'Sube un XML, PDF o foto como si hubiera llegado a facturas@. El asistente lo clasifica y lo manda a su módulo; un PDF o foto sin XML se lee con IA.';
                Image = Import;

                trigger OnAction()
                var
                    PayablesMgt: Codeunit "KFA Payables Mgt";
                    FileStream: InStream;
                    FileName: Text;
                    EntryNo: Integer;
                begin
                    if not UploadIntoStream(UploadTitleTxt, '', FileFilterTxt, FileName, FileStream) then
                        exit;
                    EntryNo := PayablesMgt.Receive(FileName, '', '', '', FileStream, '');
                    if Rec.Get(EntryNo) then;
                    CurrPage.Update(false);
                end;
            }
            action(PullMail)
            {
                Caption = 'Revisar el correo ahora';
                ToolTip = 'Recoge ya lo que llegó a facturas@ sin esperar la revisión automática de cada 10 minutos.';
                Image = Refresh;

                trigger OnAction()
                var
                    MailboxPull: Codeunit "KFA Mailbox Pull";
                begin
                    MailboxPull.PullNow();
                    CurrPage.Update(false);
                end;
            }
            action(MailboxAddress)
            {
                Caption = 'Dirección para reenviar';
                ToolTip = 'Te da la dirección a la que reenvías facturas@ y programa la revisión del correo cada 10 minutos.';
                Image = MailSetup;

                trigger OnAction()
                var
                    MailboxPull: Codeunit "KFA Mailbox Pull";
                begin
                    MailboxPull.ShowAddress();
                end;
            }
            action(ProcessAgain)
            {
                Caption = 'Procesar de nuevo';
                ToolTip = 'Vuelve a procesar el documento, por ejemplo después de dar de alta al proveedor o al cliente, o de registrar la recepción. Lo leído con IA no se vuelve a leer.';
                Image = Refresh;

                trigger OnAction()
                var
                    PayablesMgt: Codeunit "KFA Payables Mgt";
                begin
                    if Rec.Status <> Rec.Status::"Needs Attention" then
                        Error(OnlyAttentionErr);
                    PayablesMgt.Reprocess(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(Download)
            {
                Caption = 'Descargar archivo';
                ToolTip = 'Descarga el XML, PDF o foto tal como llegó.';
                Image = Export;

                trigger OnAction()
                var
                    FileStream: InStream;
                    FileName: Text;
                begin
                    Rec.CalcFields(Content);
                    if not Rec.Content.HasValue() then
                        exit;
                    Rec.Content.CreateInStream(FileStream);
                    FileName := Rec."File Name";
                    DownloadFromStream(FileStream, '', '', '', FileName);
                end;
            }
        }
        area(Navigation)
        {
            action(OpenPurchaseDocument)
            {
                Caption = 'Abrir documento de compra';
                ToolTip = 'Abre la factura o nota de crédito de compra que dejó lista el asistente.';
                Image = Document;

                trigger OnAction()
                var
                    PurchaseHeader: Record "Purchase Header";
                begin
                    PurchaseHeader.SetFilter("Document Type", '%1|%2', PurchaseHeader."Document Type"::Invoice, PurchaseHeader."Document Type"::"Credit Memo");
                    PurchaseHeader.SetRange("No.", Rec."Purchase Document No.");
                    if not PurchaseHeader.FindFirst() then
                        Error(NoDocumentErr, Rec."Purchase Document No.");
                    if PurchaseHeader."Document Type" = PurchaseHeader."Document Type"::Invoice then
                        Page.Run(Page::"Purchase Invoice", PurchaseHeader)
                    else
                        Page.Run(Page::"Purchase Credit Memo", PurchaseHeader);
                end;
            }
            action(OpenJournal)
            {
                Caption = 'Abrir el diario del cobro';
                ToolTip = 'Abre el diario donde quedó el cobro del cliente, sin registrar.';
                Image = Journal;

                trigger OnAction()
                var
                    Setup: Record "KFA Setup";
                    GenJournalLine: Record "Gen. Journal Line";
                begin
                    if Rec."Journal Document No." = '' then
                        Error(NoJournalErr);
                    Setup.GetRecordOnce();
                    GenJournalLine.SetRange("Journal Template Name", Setup."Journal Template Name");
                    GenJournalLine.SetRange("Journal Batch Name", Setup."Journal Batch Name");
                    GenJournalLine.SetRange("Document No.", Rec."Journal Document No.");
                    if GenJournalLine.IsEmpty() then
                        Error(JournalPostedErr, Rec."Journal Document No.");
                    Page.Run(Page::"General Journal", GenJournalLine);
                end;
            }
            action(Inbox)
            {
                Caption = 'Bandeja KOSMOS AI';
                ToolTip = 'Facturas de proveedores y cobros de clientes que esperan tu decisión.';
                Image = TaskList;
                RunObject = page "KFA Agent Tasks";
            }
            action(VendorComplements)
            {
                Caption = 'Complementos de pago de proveedores';
                ToolTip = 'Pagos que esperan el complemento del proveedor.';
                Image = Documents;
                RunObject = page "KFA Vendor Complements";
            }
        }
        area(Promoted)
        {
            actionref(Upload_Promoted; Upload) { }
            actionref(PullMail_Promoted; PullMail) { }
            actionref(ProcessAgain_Promoted; ProcessAgain) { }
            actionref(OpenPurchaseDocument_Promoted; OpenPurchaseDocument) { }
        }
    }

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            Rec.Status::Processed:
                StatusStyle := 'Favorable';
            Rec.Status::"Needs Attention":
                StatusStyle := 'Attention';
            else
                StatusStyle := 'Subordinate';
        end;
    end;

    var
        StatusStyle: Text;
        UploadTitleTxt: Label 'Subir XML, PDF o foto al buzón único';
        FileFilterTxt: Label 'XML, PDF o foto (*.xml;*.pdf;*.jpg;*.jpeg;*.png)|*.xml;*.pdf;*.jpg;*.jpeg;*.png', Locked = true;
        NoJournalErr: Label 'Este documento no dejó un cobro en el diario.';
        JournalPostedErr: Label 'El cobro %1 ya no está en el diario: probablemente ya se registró. Búscalo en Movimientos de clientes.', Comment = '%1 = documento';
        OnlyAttentionErr: Label 'Sólo se vuelve a procesar lo que necesita tu atención.';
        NoDocumentErr: Label 'El documento de compra %1 ya no existe o ya se registró. Búscalo en Facturas de compra registradas.', Comment = '%1 = documento';
}

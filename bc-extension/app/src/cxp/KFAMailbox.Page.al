/// <summary>Buzón único: todo lo que llega a facturas@ y en qué quedó.</summary>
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
                    ToolTip = 'Qué es: factura, nota de crédito o complemento de proveedor, recibo de nómina, PDF, o algo que no es de esta empresa.';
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
                Caption = 'Subir XML o PDF';
                ToolTip = 'Sube un XML o PDF como si hubiera llegado a facturas@. El asistente lo clasifica y lo manda a su módulo.';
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
            action(ProcessAgain)
            {
                Caption = 'Procesar de nuevo';
                ToolTip = 'Vuelve a procesar el documento, por ejemplo después de dar de alta al proveedor o registrar la recepción.';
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
                ToolTip = 'Descarga el XML o PDF tal como llegó.';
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
            action(Inbox)
            {
                Caption = 'Bandeja KOSMOS AI';
                ToolTip = 'Facturas de proveedores que esperan tu decisión.';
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
        UploadTitleTxt: Label 'Subir XML o PDF al buzón único';
        FileFilterTxt: Label 'XML o PDF (*.xml;*.pdf)|*.xml;*.pdf', Locked = true;
        OnlyAttentionErr: Label 'Sólo se vuelve a procesar lo que necesita tu atención.';
        NoDocumentErr: Label 'El documento de compra %1 ya no existe o ya se registró. Búscalo en Facturas de compra registradas.', Comment = '%1 = documento';
}

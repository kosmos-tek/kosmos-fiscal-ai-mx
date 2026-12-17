/// <summary>Pagos a proveedores de facturas a crédito (PPD) y el complemento de pago que cada uno debe mandar.</summary>
page 50520 "KFA Vendor Complements"
{
    Caption = 'Complementos de pago de proveedores';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "KFA Vendor Complement";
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
                field(Status; Rec.Status)
                {
                    ToolTip = 'Pendiente: el proveedor no lo ha mandado. Pedido: el asistente ya se lo pidió. Recibido: ya llegó.';
                    StyleExpr = StatusStyle;
                }
                field(VendorNo; Rec."Vendor No.")
                {
                    ToolTip = 'Proveedor al que se le pagó.';
                }
                field(VendorName; Rec."Vendor Name")
                {
                    ToolTip = 'Nombre del proveedor.';
                }
                field(PaymentDate; Rec."Payment Date")
                {
                    ToolTip = 'Fecha del pago.';
                }
                field(PaymentDocumentNo; Rec."Payment Document No.")
                {
                    ToolTip = 'Documento del pago en Business Central.';
                }
                field(Amount; Rec.Amount)
                {
                    ToolTip = 'Importe pagado: es el que debe traer el complemento.';
                }
                field(CurrencyCode; Rec."Currency Code")
                {
                    ToolTip = 'Moneda del pago. Vacío = pesos.';
                }
                field(Invoices; Rec.Invoices)
                {
                    ToolTip = 'Facturas a crédito (PPD) que liquidó el pago.';
                }
                field(RequestedCount; Rec."Requested Count")
                {
                    ToolTip = 'Cuántas veces se le pidió el complemento al proveedor.';
                }
                field(LastRequestedAt; Rec."Last Requested At")
                {
                    ToolTip = 'Cuándo se le pidió por última vez.';
                }
                field(ReceivedUUID; Rec."Received UUID")
                {
                    ToolTip = 'Folio fiscal (UUID) del complemento recibido.';
                }
                field(ReceivedAt; Rec."Received At")
                {
                    ToolTip = 'Cuándo se registró el complemento.';
                }
                field(ReceivedBy; Rec."Received By")
                {
                    ToolTip = 'Quién registró el complemento.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ScanNow)
            {
                Caption = 'Revisar ahora';
                ToolTip = 'Busca pagos recientes a facturas PPD, prepara los recordatorios de cobranza y los complementos por timbrar. La cola de proyectos lo hace una vez al día.';
                Image = Refresh;

                trigger OnAction()
                var
                    CollectionsMgt: Codeunit "KFA Collections Mgt";
                begin
                    CollectionsMgt.Scan();
                    CurrPage.Update(false);
                end;
            }
            action(UploadXml)
            {
                Caption = 'Subir XML del complemento';
                ToolTip = 'Sube el XML del complemento de pago (CFDI tipo P) que mandó el proveedor: se encuentra el pago por el RFC y el importe.';
                Image = Import;

                trigger OnAction()
                var
                    CollectionsMgt: Codeunit "KFA Collections Mgt";
                    XmlStream: InStream;
                    FileName: Text;
                    EntryNo: Integer;
                begin
                    if not UploadIntoStream(UploadTitleTxt, '', XmlFilterTxt, FileName, XmlStream) then
                        exit;
                    EntryNo := CollectionsMgt.RegisterVendorComplementStream(XmlStream);
                    if Rec.Get(EntryNo) then;
                    CurrPage.Update(false);
                    Message(RegisteredMsg, Rec."Payment Document No.", Rec."Vendor Name");
                end;
            }
            action(MarkReceived)
            {
                Caption = 'Marcar como recibido';
                ToolTip = 'Deja constancia de que el complemento llegó por otro medio. Pide el UUID del complemento.';
                Image = Approve;

                trigger OnAction()
                var
                    CollectionsMgt: Codeunit "KFA Collections Mgt";
                    TextDialog: Page "KFA Text Dialog";
                begin
                    if Rec.Status = Rec.Status::Received then
                        Error(AlreadyReceivedErr, Rec."Payment Document No.");
                    TextDialog.SetQuestion(UuidQuestionTxt);
                    if TextDialog.RunModal() <> Action::OK then
                        exit;
                    CollectionsMgt.MarkReceived(Rec, TextDialog.GetAnswer());
                    CurrPage.Update(false);
                end;
            }
        }
        area(Navigation)
        {
            action(Inbox)
            {
                Caption = 'Bandeja KOSMOS AI';
                ToolTip = 'Complementos por timbrar, recordatorios de cobranza y complementos por pedir.';
                Image = TaskList;
                RunObject = page "KFA Agent Tasks";
            }
        }
        area(Promoted)
        {
            actionref(ScanNow_Promoted; ScanNow) { }
            actionref(UploadXml_Promoted; UploadXml) { }
            actionref(MarkReceived_Promoted; MarkReceived) { }
        }
    }

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            Rec.Status::Received:
                StatusStyle := 'Favorable';
            Rec.Status::Requested:
                StatusStyle := 'Ambiguous';
            else
                StatusStyle := 'Attention';
        end;
    end;

    var
        StatusStyle: Text;
        UploadTitleTxt: Label 'Subir XML del complemento de pago';
        XmlFilterTxt: Label 'XML (*.xml)|*.xml', Locked = true;
        RegisteredMsg: Label 'Complemento registrado para el pago %1 de %2.', Comment = '%1 = pago, %2 = proveedor';
        UuidQuestionTxt: Label 'UUID del complemento de pago';
        AlreadyReceivedErr: Label 'El complemento del pago %1 ya se registró.', Comment = '%1 = pago';
}

/// <summary>Cambios de cuentas bancarias de proveedores con aprobación (el fraude más común en tesorería).</summary>
page 50511 "KFA Bank Change Requests"
{
    Caption = 'Solicitudes de cambio de cuenta bancaria';
    PageType = List;
    SourceTable = "KFA Bank Change Request";
    ApplicationArea = All;
    UsageCategory = Tasks;
    AdditionalSearchTerms = 'cambio de CLABE, cuenta proveedor, fraude, tesorería';
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(EntryNo; Rec."Entry No.")
                {
                    ToolTip = 'Folio de la solicitud.';
                    Editable = false;
                }
                field(VendorNo; Rec."Vendor No.")
                {
                    ToolTip = 'Proveedor.';
                    Editable = IsDraft;
                }
                field(BankAccountCode; Rec."Bank Account Code")
                {
                    ToolTip = 'Código de la cuenta del proveedor. Si no existe, se crea al aprobarse.';
                    Editable = IsDraft;
                }
                field(OldBankAccountNo; Rec."Old Bank Account No.")
                {
                    ToolTip = 'Cuenta actual.';
                }
                field(OldIBAN; Rec."Old IBAN")
                {
                    ToolTip = 'CLABE o IBAN actual.';
                }
                field(NewBankAccountNo; Rec."New Bank Account No.")
                {
                    ToolTip = 'Cuenta nueva.';
                    Editable = IsDraft;
                }
                field(NewIBAN; Rec."New IBAN")
                {
                    ToolTip = 'CLABE nueva (18 dígitos) o IBAN.';
                    Editable = IsDraft;
                }
                field(NewBankName; Rec."New Bank Name")
                {
                    ToolTip = 'Banco de la cuenta nueva.';
                    Editable = IsDraft;
                }
                field(Reason; Rec.Reason)
                {
                    ToolTip = 'Motivo y evidencia: carta del banco, confirmación por teléfono a un número que ya tenías, etc.';
                    Editable = IsDraft;
                }
                field(Submitted; Rec.Submitted)
                {
                    ToolTip = 'Ya se envió a aprobación.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Pendiente, aprobada o rechazada.';
                }
                field(RequestedBy; Rec."Requested By")
                {
                    ToolTip = 'Quién solicitó.';
                }
                field(RequestedAt; Rec."Requested At")
                {
                    ToolTip = 'Cuándo.';
                }
                field(DecidedBy; Rec."Decided By")
                {
                    ToolTip = 'Quién decidió.';
                }
                field(DecidedAt; Rec."Decided At")
                {
                    ToolTip = 'Cuándo se decidió.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Submit)
            {
                Caption = 'Enviar a aprobación';
                ToolTip = 'Manda la solicitud a quien tiene el permiso KFA BANK SENSITIVE. Después ya no se puede editar.';
                Image = SendApprovalRequest;

                trigger OnAction()
                var
                    BankChangeMgt: Codeunit "KFA Bank Change Mgt";
                    SentMsg: Label 'Solicitud enviada. Se aplicará cuando la aprueben.';
                begin
                    CurrPage.SaveRecord();
                    BankChangeMgt.Submit(Rec);
                    CurrPage.Update(false);
                    Message(SentMsg);
                end;
            }
            action(Approvals)
            {
                Caption = 'Ver aprobaciones';
                ToolTip = 'Muestra quién debe aprobar y qué decidió.';
                Image = Approvals;

                trigger OnAction()
                var
                    ApprovalEntry: Record "KFA Approval Entry";
                begin
                    ApprovalEntry.SetRange("Approval Type", ApprovalEntry."Approval Type"::"Bank Account Change");
                    ApprovalEntry.SetRange("Source Entry No.", Rec."Entry No.");
                    Page.Run(Page::"KFA Approval Entries", ApprovalEntry);
                end;
            }
        }
        area(Promoted)
        {
            actionref(Submit_Promoted; Submit) { }
            actionref(Approvals_Promoted; Approvals) { }
        }
    }

    var
        IsDraft: Boolean;

    trigger OnAfterGetRecord()
    begin
        IsDraft := (Rec.Status = Rec.Status::Pending) and not Rec.Submitted;
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        IsDraft := true;
        Rec.Status := Rec.Status::Pending;
        Rec."Requested By" := CopyStr(UserId(), 1, MaxStrLen(Rec."Requested By"));
        Rec."Requested At" := CurrentDateTime();
    end;

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
    end;
}

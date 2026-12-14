/// <summary>Aprobaciones pendientes y decididas. Quien solicitó no puede decidir.</summary>
page 50504 "KFA Approval Entries"
{
    Caption = 'Aprobaciones';
    PageType = List;
    SourceTable = "KFA Approval Entry";
    ApplicationArea = All;
    UsageCategory = Tasks;
    InsertAllowed = false;
    DeleteAllowed = false;
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(EntryNo; Rec."Entry No.")
                {
                    ToolTip = 'Folio de la aprobación.';
                    Editable = false;
                }
                field(ApprovalType; Rec."Approval Type")
                {
                    ToolTip = 'Qué se aprueba.';
                    Editable = false;
                }
                field(Description; Rec."Description")
                {
                    ToolTip = 'Detalle de la solicitud.';
                    Editable = false;
                }
                field(Amount; Rec.Amount)
                {
                    ToolTip = 'Monto que se aprueba.';
                    Editable = false;
                }
                field(LevelNo; Rec."Level No.")
                {
                    ToolTip = 'Nivel de aprobación.';
                    Editable = false;
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Pendiente, aprobada o rechazada.';
                    Editable = false;
                    StyleExpr = StatusStyle;
                }
                field(RequestedBy; Rec."Requested By")
                {
                    ToolTip = 'Quién lo solicitó (no puede aprobarlo).';
                    Editable = false;
                }
                field(RequestedAt; Rec."Requested At")
                {
                    ToolTip = 'Cuándo se solicitó.';
                    Editable = false;
                }
                field(Comment; Rec.Comment)
                {
                    ToolTip = 'Escribe aquí el motivo antes de rechazar, o una nota al aprobar.';
                    Editable = IsPending;
                }
                field(DecidedBy; Rec."Decided By")
                {
                    ToolTip = 'Quién decidió.';
                    Editable = false;
                }
                field(DecidedAt; Rec."Decided At")
                {
                    ToolTip = 'Cuándo se decidió.';
                    Editable = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Approve)
            {
                Caption = 'Aprobar';
                ToolTip = 'Aprueba esta solicitud. Si era el último nivel, se aplica.';
                Image = Approve;

                trigger OnAction()
                var
                    ApprovalMgt: Codeunit "KFA Approval Mgt";
                begin
                    CurrPage.SaveRecord();
                    ApprovalMgt.Decide(Rec, true, Rec.Comment);
                    CurrPage.Update(false);
                end;
            }
            action(Reject)
            {
                Caption = 'Rechazar';
                ToolTip = 'Rechaza esta solicitud. Escribe antes el motivo en Comentario.';
                Image = Reject;

                trigger OnAction()
                var
                    ApprovalMgt: Codeunit "KFA Approval Mgt";
                begin
                    CurrPage.SaveRecord();
                    ApprovalMgt.Decide(Rec, false, Rec.Comment);
                    CurrPage.Update(false);
                end;
            }
            action(OnlyPending)
            {
                Caption = 'Sólo pendientes';
                ToolTip = 'Muestra sólo lo que falta decidir.';
                Image = FilterLines;

                trigger OnAction()
                begin
                    Rec.SetRange(Status, Rec.Status::Pending);
                    CurrPage.Update(false);
                end;
            }
            action(ShowAll)
            {
                Caption = 'Todas';
                ToolTip = 'Muestra también las aprobaciones decididas.';
                Image = ClearFilter;

                trigger OnAction()
                begin
                    Rec.SetRange(Status);
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(Approve_Promoted; Approve) { }
            actionref(Reject_Promoted; Reject) { }
            actionref(OnlyPending_Promoted; OnlyPending) { }
        }
    }

    var
        StatusStyle: Text;
        IsPending: Boolean;

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
        Rec.SetRange(Status, Rec.Status::Pending);
    end;

    trigger OnAfterGetRecord()
    begin
        IsPending := Rec.Status = Rec.Status::Pending;
        case Rec.Status of
            Rec.Status::Pending:
                StatusStyle := 'Ambiguous';
            Rec.Status::Approved:
                StatusStyle := 'Favorable';
            Rec.Status::Rejected:
                StatusStyle := 'Unfavorable';
        end;
    end;
}

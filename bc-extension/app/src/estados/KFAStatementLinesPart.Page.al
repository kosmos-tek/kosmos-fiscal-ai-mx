/// <summary>Renglones leídos de un estado de cuenta, con las acciones de revisión.</summary>
page 50507 "KFA Statement Lines Part"
{
    Caption = 'Movimientos';
    PageType = ListPart;
    SourceTable = "KFA Statement Line";
    ApplicationArea = All;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(TransactionDate; Rec."Transaction Date")
                {
                    ToolTip = 'Fecha del movimiento según el banco. Corrígela si la IA la leyó mal (sólo antes de validar).';
                    StyleExpr = LineStyle;
                }
                field(Description; Rec."Description")
                {
                    ToolTip = 'Concepto tal como aparece en el estado de cuenta.';
                }
                field(Reference; Rec.Reference)
                {
                    ToolTip = 'Referencia, clave de rastreo o folio.';
                }
                field(Debit; Rec.Debit)
                {
                    ToolTip = 'Cargo (sale dinero).';
                }
                field(Credit; Rec.Credit)
                {
                    ToolTip = 'Abono (entra dinero).';
                }
                field(Balance; Rec.Balance)
                {
                    ToolTip = 'Saldo que muestra el banco después del movimiento.';
                }
                field(AIConfidencePct; Rec."AI Confidence %")
                {
                    ToolTip = 'Qué tan segura está la IA de haber leído bien este renglón.';
                    Editable = false;
                    StyleExpr = ConfidenceStyle;
                }
                field(ConceptType; Rec."Concept Type")
                {
                    ToolTip = 'Tipo de movimiento según las reglas de conceptos.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Abierto, propuesto, en aprobación, conciliado, en diario u omitido.';
                    Editable = false;
                    StyleExpr = LineStyle;
                }
                field(MatchScorePct; Rec."Match Score %")
                {
                    ToolTip = 'Puntaje del candidato: importe 40 + fecha 25 + referencia 25 + concepto 10.';
                    Editable = false;
                }
                field(MatchReason; Rec."Match Reason")
                {
                    ToolTip = 'Por qué se propuso o qué falta.';
                    Editable = false;
                }
                field(BankLedgerEntryNo; Rec."Bank Ledger Entry No.")
                {
                    ToolTip = 'Movimiento de banco de Business Central propuesto o conciliado.';
                    Editable = false;
                }
                field(ProposalKind; Rec."Proposal Kind")
                {
                    ToolTip = 'Si el banco tiene el movimiento y Business Central no: cobro de cliente, pago a proveedor, ajuste por diferencia o sin identificar.';
                    Editable = false;
                }
                field(ProposedAccountNo; Rec."Proposed Account No.")
                {
                    ToolTip = 'Cliente, proveedor o cuenta contable que propone el asistente.';
                    Editable = false;
                }
                field(AppliesToDocNo; Rec."Applies-to Doc. No.")
                {
                    ToolTip = 'Factura abierta que liquidaría el cobro o el pago.';
                    Editable = false;
                }
                field(DifferenceAmount; Rec."Difference Amount")
                {
                    ToolTip = 'Diferencia entre el banco y el movimiento registrado en Business Central.';
                    Editable = false;
                }
                field(AISuggestion; Rec."AI Suggestion")
                {
                    ToolTip = 'Lo que sugirió la IA y por qué. Nunca se aplica solo.';
                    Editable = false;
                }
                field(PageNo; Rec."Page No.")
                {
                    ToolTip = 'Página del PDF donde está el renglón.';
                    Editable = false;
                }
                field(EditedByUser; Rec."Edited By User")
                {
                    ToolTip = 'Alguien corrigió fecha o importes de este renglón.';
                    Editable = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Accept)
            {
                Caption = 'Aceptar propuesta';
                ToolTip = 'Concilia el renglón con el movimiento propuesto. Si el monto exige aprobación, la solicita.';
                Image = Approve;

                trigger OnAction()
                var
                    StatementLine: Record "KFA Statement Line";
                    Matcher: Codeunit "KFA Matcher";
                begin
                    CurrPage.SetSelectionFilter(StatementLine);
                    StatementLine.SetRange(Status, StatementLine.Status::Proposed);
                    if StatementLine.FindSet() then
                        repeat
                            Matcher.AcceptProposal(StatementLine);
                        until StatementLine.Next() = 0;
                    CurrPage.Update(false);
                end;
            }
            action(PickEntry)
            {
                Caption = 'Elegir movimiento de banco';
                ToolTip = 'Elige a mano el movimiento de Business Central que corresponde a este renglón. Queda propuesto para aceptarlo.';
                Image = SelectEntries;

                trigger OnAction()
                var
                    BankLedgerEntry: Record "Bank Account Ledger Entry";
                    Matcher: Codeunit "KFA Matcher";
                    BankLedgerEntries: Page "Bank Account Ledger Entries";
                begin
                    BankLedgerEntry.SetRange("Bank Account No.", Rec."Bank Account No.");
                    BankLedgerEntry.SetRange(Open, true);
                    BankLedgerEntry.SetRange("Remaining Amount", Rec.Amount);
                    BankLedgerEntries.SetTableView(BankLedgerEntry);
                    BankLedgerEntries.LookupMode(true);
                    if BankLedgerEntries.RunModal() <> Action::LookupOK then
                        exit;
                    BankLedgerEntries.GetRecord(BankLedgerEntry);
                    Matcher.SetManualMatch(Rec, BankLedgerEntry."Entry No.");
                    CurrPage.Update(false);
                end;
            }
            action(CaptureToJournal)
            {
                Caption = 'Llevar cobro, pago o ajuste al diario';
                ToolTip = 'El banco tiene el movimiento y Business Central no: lleva al diario el cobro, pago o ajuste que propone el asistente (sin registrarlo). Regístralo y vuelve a conciliar.';
                Image = CashReceiptJournal;

                trigger OnAction()
                var
                    StatementLine: Record "KFA Statement Line";
                    LineToCapture: Record "KFA Statement Line";
                    Unrecorded: Codeunit "KFA Unrecorded Mgt";
                begin
                    CurrPage.SetSelectionFilter(StatementLine);
                    StatementLine.SetRange(Status, StatementLine.Status::Open);
                    StatementLine.SetFilter("Proposal Kind", '%1|%2|%3', StatementLine."Proposal Kind"::"Customer Payment",
                        StatementLine."Proposal Kind"::"Vendor Payment", StatementLine."Proposal Kind"::Difference);
                    if StatementLine.FindSet() then
                        repeat
                            LineToCapture := StatementLine;
                            Unrecorded.PersonCaptured(LineToCapture);
                        until StatementLine.Next() = 0;
                    CurrPage.Update(false);
                end;
            }
            action(AskAI)
            {
                Caption = 'Pedir sugerencia a la IA';
                ToolTip = 'La IA revisa candidatos parecidos y explica cuál sería. Sólo propone: tú decides.';
                Image = Sparkle;

                trigger OnAction()
                var
                    Matcher: Codeunit "KFA Matcher";
                begin
                    Matcher.SuggestWithAI(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(IgnoreLine)
            {
                Caption = 'Omitir renglón';
                ToolTip = 'Marca el renglón como revisado sin conciliar (por ejemplo, un movimiento duplicado del banco). Queda en la bitácora.';
                Image = Cancel;

                trigger OnAction()
                var
                    Matcher: Codeunit "KFA Matcher";
                    Choice: Integer;
                    ReasonsLbl: Label 'Transferencia entre cuentas propias ya registrada,Movimiento duplicado del banco,Cargo y abono que se anulan,Otro (revisado con tesorería)';
                    PickReasonLbl: Label '¿Por qué omites este renglón?';
                begin
                    Choice := StrMenu(ReasonsLbl, 0, PickReasonLbl);
                    if Choice = 0 then
                        exit;
                    Matcher.Ignore(Rec, SelectStr(Choice, ReasonsLbl));
                    CurrPage.Update(false);
                end;
            }
        }
    }

    var
        LineStyle: Text;
        ConfidenceStyle: Text;

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            Rec.Status::"Auto Applied", Rec.Status::Applied, Rec.Status::Ignored:
                LineStyle := 'Favorable';
            Rec.Status::Proposed, Rec.Status::Journal:
                LineStyle := 'Ambiguous';
            Rec.Status::"Pending Approval":
                LineStyle := 'Attention';
            else
                LineStyle := 'Standard';
        end;
        if Rec."AI Confidence %" < 80 then
            ConfidenceStyle := 'Unfavorable'
        else
            ConfidenceStyle := 'Standard';
    end;
}

/// <summary>Un estado de cuenta: lo que leyó la IA, si cuadra, y sus movimientos.</summary>
page 50506 "KFA Statement Import"
{
    Caption = 'Estado de cuenta con IA';
    PageType = Document;
    SourceTable = "KFA Statement Import";
    ApplicationArea = All;
    InsertAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
                Editable = false;
                field(EntryNo; Rec."Entry No.")
                {
                    ToolTip = 'Folio.';
                }
                field(BankAccountNo; Rec."Bank Account No.")
                {
                    ToolTip = 'Cuenta bancaria de Business Central.';
                }
                field(FileName; Rec."File Name")
                {
                    ToolTip = 'Archivo PDF.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Estado del proceso.';
                    StyleExpr = StatusStyle;
                }
                field(ReviewReason; Rec."Review Reason")
                {
                    ToolTip = 'Qué revisar antes de validar. Si está vacío, la lectura cuadra.';
                    MultiLine = true;
                    Style = Attention;
                }
                field(AIWarnings; Rec."AI Warnings")
                {
                    ToolTip = 'Advertencias de la IA: páginas ilegibles, columnas dudosas, etc.';
                    MultiLine = true;
                }
                field(QualityScorePct; Rec."Quality Score %")
                {
                    ToolTip = 'Calidad de la lectura (0-100).';
                }
                field(BalancesTie; Rec."Balances Tie")
                {
                    ToolTip = 'Saldo inicial + abonos − cargos = saldo final.';
                    Style = Favorable;
                    StyleExpr = Rec."Balances Tie";
                }
            }
            group(Read)
            {
                Caption = 'Lo que leyó la IA';
                Editable = false;
                field(DetectedBank; Rec."Detected Bank")
                {
                    ToolTip = 'Banco.';
                }
                field(DetectedAccount; Rec."Detected Account")
                {
                    ToolTip = 'Número de cuenta (puede venir enmascarado).';
                }
                field(DetectedCLABE; Rec."Detected CLABE")
                {
                    ToolTip = 'CLABE.';
                }
                field(CurrencyCode; Rec."Currency Code")
                {
                    ToolTip = 'Moneda.';
                }
                field(PeriodStart; Rec."Period Start")
                {
                    ToolTip = 'Inicio del periodo.';
                }
                field(PeriodEnd; Rec."Period End")
                {
                    ToolTip = 'Fin del periodo.';
                }
                field(OpeningBalance; Rec."Opening Balance")
                {
                    ToolTip = 'Saldo inicial.';
                }
                field(TotalCredits; Rec."Total Credits")
                {
                    ToolTip = 'Suma de abonos leídos.';
                }
                field(TotalDebits; Rec."Total Debits")
                {
                    ToolTip = 'Suma de cargos leídos.';
                }
                field(ClosingBalance; Rec."Closing Balance")
                {
                    ToolTip = 'Saldo final.';
                }
                field(DeclaredCredits; Rec."Declared Credits")
                {
                    ToolTip = 'Total de abonos que declara el banco.';
                }
                field(DeclaredDebits; Rec."Declared Debits")
                {
                    ToolTip = 'Total de cargos que declara el banco.';
                }
                field(Pages; Rec.Pages)
                {
                    ToolTip = 'Páginas del PDF.';
                }
                field(AIModel; Rec."AI Model")
                {
                    ToolTip = 'Modelo que leyó el documento.';
                }
            }
            part(Lines; "KFA Statement Lines Part")
            {
                Caption = 'Movimientos';
                SubPageLink = "Import Entry No." = field("Entry No.");
                UpdatePropagation = Both;
            }
            group(Trace)
            {
                Caption = 'Trazabilidad';
                Editable = false;
                field(CreatedBy; Rec."Created By")
                {
                    ToolTip = 'Quién subió el PDF.';
                }
                field(CreatedAt; Rec."Created At")
                {
                    ToolTip = 'Cuándo.';
                }
                field(ValidatedBy; Rec."Validated By")
                {
                    ToolTip = 'Quién validó la lectura (vacío si cuadró sola).';
                }
                field(ValidatedAt; Rec."Validated At")
                {
                    ToolTip = 'Cuándo se validó.';
                }
                field(StatementNo; Rec."Statement No.")
                {
                    ToolTip = 'Conciliación bancaria de Business Central.';
                }
                field(FileHash; Rec."File Hash")
                {
                    ToolTip = 'Huella SHA-256 del PDF (evita subirlo dos veces).';
                }
            }
        }
        area(FactBoxes)
        {
            part(Kosmo; "KBA Assistant FactBox") { ApplicationArea = All; }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ValidateReading)
            {
                Caption = 'Validar lectura';
                ToolTip = 'Confirma que la lectura es correcta después de revisar. Si los saldos no cuadran, te pide confirmación expresa.';
                Image = Approve;

                trigger OnAction()
                var
                    StatementMgt: Codeunit "KFA Statement Mgt";
                begin
                    StatementMgt.Validate(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(Reconcile)
            {
                Caption = 'Conciliar';
                ToolTip = 'Crea la conciliación bancaria de Business Central y busca el movimiento de cada renglón. Lo dudoso queda propuesto para ti.';
                Image = Reconcile;

                trigger OnAction()
                var
                    Matcher: Codeunit "KFA Matcher";
                begin
                    Matcher.Run(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(CreateJournal)
            {
                Caption = 'Diario de comisiones e intereses';
                ToolTip = 'Propone en el diario KFA-BANCOS las comisiones, IVA de comisiones, intereses e ISR retenido. Regístralo y vuelve a conciliar.';
                Image = Journal;

                trigger OnAction()
                var
                    JournalBuilder: Codeunit "KFA Journal Builder";
                begin
                    JournalBuilder.CreateJournal(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(Reject)
            {
                Caption = 'Rechazar lectura';
                ToolTip = 'Descarta la lectura (por ejemplo, PDF equivocado). Podrás subir el PDF otra vez.';
                Image = Reject;

                trigger OnAction()
                var
                    StatementMgt: Codeunit "KFA Statement Mgt";
                    RejectQst: Label '¿Rechazar esta lectura?';
                begin
                    if not Confirm(RejectQst, false) then
                        exit;
                    StatementMgt.Reject(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(Reevaluate)
            {
                Caption = 'Volver a revisar calidad';
                ToolTip = 'Vuelve a comprobar saldos y confianza después de corregir renglones.';
                Image = Refresh;

                trigger OnAction()
                var
                    QualityGate: Codeunit "KFA Quality Gate";
                    NotEditableErr: Label 'Sólo se revisa la calidad de lecturas sin validar.';
                begin
                    if not (Rec.Status in [Rec.Status::Read, Rec.Status::"Needs Review"]) then
                        Error(NotEditableErr);
                    QualityGate.Evaluate(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
        area(Navigation)
        {
            action(OpenReconciliation)
            {
                Caption = 'Abrir conciliación bancaria';
                ToolTip = 'Abre la conciliación estándar de Business Central para revisarla y registrarla.';
                Image = BankAccountRec;

                trigger OnAction()
                var
                    Matcher: Codeunit "KFA Matcher";
                begin
                    Matcher.OpenReconciliation(Rec);
                end;
            }
            action(DownloadPdf)
            {
                Caption = 'Descargar PDF';
                ToolTip = 'Descarga el estado de cuenta original.';
                Image = Download;

                trigger OnAction()
                var
                    InStr: InStream;
                    FileName: Text;
                begin
                    Rec.CalcFields(PDF);
                    if not Rec.PDF.HasValue() then
                        exit;
                    Rec.PDF.CreateInStream(InStr);
                    FileName := Rec."File Name";
                    DownloadFromStream(InStr, '', '', '', FileName);
                end;
            }
        }
        area(Promoted)
        {
            actionref(ValidateReading_Promoted; ValidateReading) { }
            actionref(Reconcile_Promoted; Reconcile) { }
            actionref(CreateJournal_Promoted; CreateJournal) { }
            actionref(OpenReconciliation_Promoted; OpenReconciliation) { }
        }
    }

    var
        StatusStyle: Text;
        ImportContextTok: Label 'Estado de cuenta %1', Comment = '%1 = número';

    trigger OnAfterGetCurrRecord()
    begin
        CurrPage.Kosmo.Page.SetContext(CurrPage.Caption(), StrSubstNo(ImportContextTok, Rec."Entry No."));
    end;

    trigger OnAfterGetRecord()
    var
        StatementMgt: Codeunit "KFA Statement Mgt";
    begin
        StatusStyle := StatementMgt.StatusStyle(Rec.Status);
    end;

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
    end;
}

/// <summary>Estados de cuenta leídos con IA.</summary>
page 50505 "KFA Statement Imports"
{
    Caption = 'Estados de cuenta con IA';
    PageType = List;
    SourceTable = "KFA Statement Import";
    ApplicationArea = All;
    UsageCategory = Lists;
    CardPageId = "KFA Statement Import";
    Editable = false;
    SourceTableView = sorting("Entry No.") order(descending);
    AdditionalSearchTerms = 'estado de cuenta, PDF banco, conciliación bancaria, tesorería, KOSMOS';

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(EntryNo; Rec."Entry No.")
                {
                    ToolTip = 'Folio.';
                }
                field(BankAccountNo; Rec."Bank Account No.")
                {
                    ToolTip = 'Cuenta bancaria.';
                }
                field(DetectedBank; Rec."Detected Bank")
                {
                    ToolTip = 'Banco que detectó la IA.';
                }
                field(PeriodStart; Rec."Period Start")
                {
                    ToolTip = 'Inicio del periodo.';
                }
                field(PeriodEnd; Rec."Period End")
                {
                    ToolTip = 'Fin del periodo.';
                }
                field(ClosingBalance; Rec."Closing Balance")
                {
                    ToolTip = 'Saldo final del estado de cuenta.';
                }
                field(LineCount; Rec."Line Count")
                {
                    ToolTip = 'Movimientos leídos.';
                }
                field(MatchedLines; Rec."Matched Lines")
                {
                    ToolTip = 'Movimientos conciliados u omitidos.';
                }
                field(LinesToReview; Rec."Lines To Review")
                {
                    ToolTip = 'Movimientos propuestos o en aprobación.';
                }
                field(QualityScorePct; Rec."Quality Score %")
                {
                    ToolTip = 'Calidad de la lectura (0-100).';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Estado del proceso.';
                    StyleExpr = StatusStyle;
                }
                field(FileName; Rec."File Name")
                {
                    ToolTip = 'Archivo.';
                }
                field(CreatedBy; Rec."Created By")
                {
                    ToolTip = 'Quién lo subió.';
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
                Caption = 'Subir estado de cuenta (PDF)';
                ToolTip = 'Elige la cuenta bancaria y el PDF. La IA lo lee y se valida que los saldos cuadren.';
                Image = Import;

                trigger OnAction()
                var
                    BankAccount: Record "Bank Account";
                    StatementImport: Record "KFA Statement Import";
                    StatementMgt: Codeunit "KFA Statement Mgt";
                    BankAccountList: Page "Bank Account List";
                    EntryNo: Integer;
                begin
                    BankAccountList.LookupMode(true);
                    if BankAccountList.RunModal() <> Action::LookupOK then
                        exit;
                    BankAccountList.GetRecord(BankAccount);
                    EntryNo := StatementMgt.UploadAndRead(BankAccount."No.");
                    if EntryNo = 0 then
                        exit;
                    Commit();
                    StatementImport.Get(EntryNo);
                    Page.Run(Page::"KFA Statement Import", StatementImport);
                end;
            }
        }
        area(Navigation)
        {
            action(Queue)
            {
                Caption = 'Cola de revisión';
                ToolTip = 'Todo lo que falta revisar, de todas las cuentas.';
                Image = TaskList;
                RunObject = page "KFA Review Queue";
            }
            action(Approvals)
            {
                Caption = 'Aprobaciones';
                ToolTip = 'Conciliaciones y cambios de cuenta que esperan aprobación.';
                Image = Approvals;
                RunObject = page "KFA Approval Entries";
            }
            action(Setup)
            {
                Caption = 'Configuración';
                ToolTip = 'Configuración de KOSMOS Fiscal AI.';
                Image = Setup;
                RunObject = page "KFA Setup";
            }
        }
        area(Promoted)
        {
            actionref(Upload_Promoted; Upload) { }
            actionref(Queue_Promoted; Queue) { }
            actionref(Approvals_Promoted; Approvals) { }
        }
    }

    var
        StatusStyle: Text;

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

pageextension 50500 "KFA Bank Account Card" extends "Bank Account Card"
{
    actions
    {
        addlast(Processing)
        {
            group(KFAFiscalAI)
            {
                Caption = 'KOSMOS Fiscal AI';
                Image = Sparkle;

                action(KFAUploadStatement)
                {
                    ApplicationArea = All;
                    Caption = 'Subir estado de cuenta (PDF)';
                    ToolTip = 'La IA lee el PDF de esta cuenta, valida que los saldos cuadren y propone la conciliación.';
                    Image = Import;

                    trigger OnAction()
                    var
                        StatementImport: Record "KFA Statement Import";
                        StatementMgt: Codeunit "KFA Statement Mgt";
                        EntryNo: Integer;
                    begin
                        EntryNo := StatementMgt.UploadAndRead(Rec."No.");
                        if EntryNo = 0 then
                            exit;
                        Commit();
                        StatementImport.Get(EntryNo);
                        Page.Run(Page::"KFA Statement Import", StatementImport);
                    end;
                }
                action(KFAStatements)
                {
                    ApplicationArea = All;
                    Caption = 'Estados de cuenta con IA';
                    ToolTip = 'Estados de cuenta leídos de esta cuenta.';
                    Image = List;
                    RunObject = page "KFA Statement Imports";
                    RunPageLink = "Bank Account No." = field("No.");
                }
            }
        }
    }
}

/// <summary>
/// Comisiones, IVA de comisiones, intereses e ISR retenido no tienen contraparte en Business Central: se proponen como
/// renglones del diario KFA-BANCOS para que tesorería los revise y registre. Después se vuelve a conciliar.
/// </summary>
codeunit 50514 "KFA Journal Builder"
{
    Access = Internal;

    var
        NoBatchErr: Label 'Falta el libro y la sección del diario en Configuración de KOSMOS Fiscal AI. Usa «Cargar configuración inicial».';
        NothingMsg: Label 'No hay comisiones, intereses ni retenciones pendientes con cuenta contable sugerida en este estado de cuenta.';
        CreatedMsg: Label 'Se crearon %1 renglones en el diario %2 / %3. Revísalos, regístralos y vuelve a conciliar.', Comment = '%1 = cuántos, %2 = libro, %3 = sección';
        DocumentNoTok: Label 'KFA%1', Locked = true;
        LineKeyTok: Label '%1/%2', Locked = true;

    procedure CreateJournal(StatementImport: Record "KFA Statement Import")
    var
        Setup: Record "KFA Setup";
        GenJournalBatch: Record "Gen. Journal Batch";
        GenJournalLine: Record "Gen. Journal Line";
        StatementLine: Record "KFA Statement Line";
        RuleEngine: Codeunit "KFA Rule Engine";
        Audit: Codeunit "KFA Audit";
        DocumentNo: Code[20];
        NextLineNo: Integer;
        Created: Integer;
    begin
        DocumentNo := '';
        Setup.GetRecordOnce();
        if (Setup."Journal Template Name" = '') or (Setup."Journal Batch Name" = '') then
            Error(NoBatchErr);
        GenJournalBatch.Get(Setup."Journal Template Name", Setup."Journal Batch Name");

        GenJournalLine.SetRange("Journal Template Name", GenJournalBatch."Journal Template Name");
        GenJournalLine.SetRange("Journal Batch Name", GenJournalBatch.Name);
        if GenJournalLine.FindLast() then
            NextLineNo := GenJournalLine."Line No.";

        StatementLine.SetRange("Import Entry No.", StatementImport."Entry No.");
        StatementLine.SetRange(Status, StatementLine.Status::Open);
        StatementLine.SetFilter("Suggested G/L Account", '<>%1', '');
        if StatementLine.FindSet(true) then
            repeat
                if RuleEngine.IsDirectPosting(StatementLine."Concept Type") then begin
                    if DocumentNo = '' then
                        if GenJournalBatch."No. Series" <> '' then
                            DocumentNo := PeekNextNo(GenJournalBatch."No. Series", StatementLine."Transaction Date")
                        else
                            DocumentNo := CopyStr(StrSubstNo(DocumentNoTok, StatementImport."Entry No."), 1, MaxStrLen(DocumentNo));
                    NextLineNo += 10000;
                    GenJournalLine.Init();
                    GenJournalLine."Journal Template Name" := GenJournalBatch."Journal Template Name";
                    GenJournalLine."Journal Batch Name" := GenJournalBatch.Name;
                    GenJournalLine."Line No." := NextLineNo;
                    GenJournalLine.Validate("Posting Date", StatementLine."Transaction Date");
                    GenJournalLine."Document No." := DocumentNo;
                    GenJournalLine.Validate("Account Type", GenJournalLine."Account Type"::"G/L Account");
                    GenJournalLine.Validate("Account No.", StatementLine."Suggested G/L Account");
                    GenJournalLine.Validate("Bal. Account Type", GenJournalLine."Bal. Account Type"::"Bank Account");
                    GenJournalLine.Validate("Bal. Account No.", StatementLine."Bank Account No.");
                    GenJournalLine.Validate(Amount, -StatementLine.Amount);
                    GenJournalLine.Description := CopyStr(StatementLine.Description, 1, MaxStrLen(GenJournalLine.Description));
                    GenJournalLine."External Document No." := CopyStr(StatementLine.Reference, 1, MaxStrLen(GenJournalLine."External Document No."));
                    GenJournalLine.Insert(true);
                    StatementLine.Status := StatementLine.Status::Journal;
                    StatementLine.Modify();
                    Audit.Log('DIARIO_COMISION', StatementLine.TableCaption(), StrSubstNo(LineKeyTok, StatementLine."Import Entry No.", StatementLine."Line No."),
                        StatementLine."Suggested G/L Account");
                    Created += 1;
                end;
            until StatementLine.Next() = 0;

        if Created = 0 then
            Message(NothingMsg)
        else
            Message(CreatedMsg, Created, GenJournalBatch."Journal Template Name", GenJournalBatch.Name);
    end;

    /// <summary>
    /// Siguiente número de la serie sin consumirlo. Se lee la tabla directamente porque el codeunit de series
    /// cambió en BC 24 («No. Series» reemplazó a «NoSeriesManagement») y la extensión corre desde BC 21.
    /// </summary>
    local procedure PeekNextNo(SeriesCode: Code[20]; PostingDate: Date): Code[20]
    var
        NoSeriesLine: Record "No. Series Line";
        NextNo: Code[20];
        Step: Integer;
    begin
        NoSeriesLine.SetRange("Series Code", SeriesCode);
        NoSeriesLine.SetRange(Open, true);
        NoSeriesLine.SetFilter("Starting Date", '%1|..%2', 0D, PostingDate);
        if not NoSeriesLine.FindLast() then
            exit('');
        if NoSeriesLine."Last No. Used" = '' then
            exit(NoSeriesLine."Starting No.");
        NextNo := NoSeriesLine."Last No. Used";
        for Step := 1 to NoSeriesLine."Increment-by No." do
            NextNo := IncStr(NextNo);
        exit(NextNo);
    end;
}

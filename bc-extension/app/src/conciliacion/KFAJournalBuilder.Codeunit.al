/// <summary>
/// Comisiones, IVA de comisiones, intereses e ISR retenido no tienen contraparte en Business Central: se proponen como
/// renglones del diario KFA-BANCOS para que tesorería los revise y registre. Después se vuelve a conciliar.
/// Antes de crear cada renglón, el candado contable lo revisa (cuenta protegida, bloqueada, sin registro directo, sin
/// uso en el último año, fecha fuera de periodo, dimensiones). Lo que el candado detiene va a la Bandeja KOSMOS AI con
/// el motivo y sólo llega al diario si una persona lo confirma.
/// </summary>
codeunit 50514 "KFA Journal Builder"
{

    var
        NoBatchErr: Label 'Falta el libro y la sección del diario en Configuración de KOSMOS Fiscal AI. Usa «Cargar configuración inicial».';
        NothingMsg: Label 'No hay comisiones, intereses ni retenciones pendientes con cuenta contable sugerida en este estado de cuenta.';
        CreatedMsg: Label 'Se crearon %1 renglones en el diario %2 / %3. Revísalos, regístralos y vuelve a conciliar.', Comment = '%1 = cuántos, %2 = libro, %3 = sección';
        StoppedMsg: Label 'El candado contable detuvo %1 renglones. Están en la Bandeja KOSMOS AI con el motivo; si los confirmas, llegan al diario.', Comment = '%1 = cuántos';
        GuardStoppedTok: Label 'Detenido por el candado contable: %1', Comment = '%1 = problemas';
        DocumentNoTok: Label 'KFA%1', Locked = true;
        LineKeyTok: Label '%1/%2', Locked = true;
        LineBreakTok: Label '\', Locked = true;

    procedure CreateJournal(StatementImport: Record "KFA Statement Import")
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        Created: Integer;
        Stopped: Integer;
        Result: Text;
    begin
        BuildJournal(StatementImport, Created, Stopped);
        if (Created = 0) and (Stopped = 0) then begin
            Message(NothingMsg);
            exit;
        end;
        GetBatch(GenJournalBatch);
        if Created > 0 then
            Result := StrSubstNo(CreatedMsg, Created, GenJournalBatch."Journal Template Name", GenJournalBatch.Name);
        if Stopped > 0 then begin
            if Result <> '' then
                Result += LineBreakTok;
            Result += StrSubstNo(StoppedMsg, Stopped);
        end;
        Message(Result);
    end;

    /// <summary>Crea los renglones del diario sin mensajes. Created = renglones en el diario; Stopped = detenidos por el candado.</summary>
    procedure BuildJournal(StatementImport: Record "KFA Statement Import"; var Created: Integer; var Stopped: Integer)
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        StatementLine: Record "KFA Statement Line";
        RuleEngine: Codeunit "KFA Rule Engine";
        DocumentNo: Code[20];
        NextLineNo: Integer;
    begin
        DocumentNo := '';
        GetBatch(GenJournalBatch);
        NextLineNo := LastLineNo(GenJournalBatch);

        StatementLine.SetRange("Import Entry No.", StatementImport."Entry No.");
        StatementLine.SetRange(Status, StatementLine.Status::Open);
        StatementLine.SetFilter("Suggested G/L Account", '<>%1', '');
        if StatementLine.FindSet(true) then
            repeat
                if RuleEngine.IsDirectPosting(StatementLine."Concept Type") then
                    if PassesGuard(StatementLine) then begin
                        InsertLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo);
                        Created += 1;
                    end else
                        Stopped += 1;
            until StatementLine.Next() = 0;
    end;

    /// <summary>Una persona confirmó en la bandeja un renglón que el candado había detenido: va al diario.</summary>
    procedure CreateConfirmedLine(var StatementLine: Record "KFA Statement Line")
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        DocumentNo: Code[20];
        NextLineNo: Integer;
    begin
        DocumentNo := '';
        GetBatch(GenJournalBatch);
        NextLineNo := LastLineNo(GenJournalBatch);
        InsertLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo);
    end;

    local procedure PassesGuard(var StatementLine: Record "KFA Statement Line"): Boolean
    var
        TempProposedLine: Record "Gen. Journal Line" temporary;
        BankTasks: Codeunit "KFA Bank Tasks";
        ProblemsText: Text;
    begin
        TempProposedLine.Init();
        TempProposedLine."Line No." := 10000;
        TempProposedLine."Posting Date" := StatementLine."Transaction Date";
        TempProposedLine."Account Type" := TempProposedLine."Account Type"::"G/L Account";
        TempProposedLine."Account No." := StatementLine."Suggested G/L Account";
        TempProposedLine."Bal. Account Type" := TempProposedLine."Bal. Account Type"::"Bank Account";
        TempProposedLine."Bal. Account No." := StatementLine."Bank Account No.";
        TempProposedLine.Amount := -StatementLine.Amount;
        TempProposedLine.Insert();
        if BankTasks.GuardJournal(StatementLine, TempProposedLine, ProblemsText) then
            exit(true);
        StatementLine."Match Reason" := CopyStr(StrSubstNo(GuardStoppedTok, ProblemsText), 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine.Modify();
        exit(false);
    end;

    local procedure InsertLine(var StatementLine: Record "KFA Statement Line"; GenJournalBatch: Record "Gen. Journal Batch"; var DocumentNo: Code[20]; var NextLineNo: Integer)
    var
        GenJournalLine: Record "Gen. Journal Line";
        Audit: Codeunit "KFA Audit";
    begin
        if DocumentNo = '' then
            if GenJournalBatch."No. Series" <> '' then
                DocumentNo := PeekNextNo(GenJournalBatch."No. Series", StatementLine."Transaction Date")
            else
                DocumentNo := CopyStr(StrSubstNo(DocumentNoTok, StatementLine."Import Entry No."), 1, MaxStrLen(DocumentNo));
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
    end;

    local procedure GetBatch(var GenJournalBatch: Record "Gen. Journal Batch")
    var
        Setup: Record "KFA Setup";
    begin
        Setup.GetRecordOnce();
        if (Setup."Journal Template Name" = '') or (Setup."Journal Batch Name" = '') then
            Error(NoBatchErr);
        GenJournalBatch.Get(Setup."Journal Template Name", Setup."Journal Batch Name");
    end;

    local procedure LastLineNo(GenJournalBatch: Record "Gen. Journal Batch"): Integer
    var
        GenJournalLine: Record "Gen. Journal Line";
    begin
        GenJournalLine.SetRange("Journal Template Name", GenJournalBatch."Journal Template Name");
        GenJournalLine.SetRange("Journal Batch Name", GenJournalBatch.Name);
        if GenJournalLine.FindLast() then
            exit(GenJournalLine."Line No.");
        exit(0);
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

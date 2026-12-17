/// <summary>
/// Conciliación con humano en el ciclo. Usa la conciliación bancaria estándar de Business Central y propone, para cada
/// renglón, el movimiento de banco con mejor puntaje (importe 40 + fecha hasta 25 + referencia 25 + texto hasta 10).
/// Cada propuesta es una tarea de la Bandeja KOSMOS AI (KFA Bank Tasks). Sólo se aplica sola cuando el proceso ya ganó su
/// autonomía, el candidato es único, supera el umbral, está bajo el importe máximo y no requiere aprobación. Todo lo demás
/// lo decide una persona. Las sugerencias de la IA nunca se aplican solas.
/// </summary>
codeunit 50511 "KFA Matcher"
{
    Permissions = tabledata "KFA Statement Import" = rm,
                  tabledata "KFA Statement Line" = rm,
                  tabledata "KFA Expected Movement" = rm,
                  tabledata "Bank Acc. Reconciliation" = rimd,
                  tabledata "Bank Acc. Reconciliation Line" = rimd,
                  tabledata "Bank Account Ledger Entry" = rm;

    var
        NotValidatedErr: Label 'Valida primero la lectura del estado de cuenta %1 (estado actual: %2).', Comment = '%1 = folio, %2 = estado';
        ReconPostedErr: Label 'La conciliación %1 ya no existe en Business Central (¿ya se registró?). El estado de cuenta se marcó como terminado.', Comment = '%1 = número de estado';
        ApplyFailedTok: Label 'Business Central no permitió aplicar el movimiento %1; revísalo en la conciliación bancaria.', Comment = '%1 = movimiento';
        AutoReasonTok: Label 'Automática: %1', Comment = '%1 = evidencia';
        ProposedReasonTok: Label 'Propuesta: %1', Comment = '%1 = evidencia';
        AmountTok: Label 'importe exacto', Locked = false;
        DateTok: Label 'fecha a %1 días', Comment = '%1 = días';
        SameDateTok: Label 'misma fecha';
        ReferenceTok: Label 'referencia %1', Comment = '%1 = referencia';
        TextTok: Label 'concepto parecido';
        ManyTok: Label '; hay %1 candidatos parecidos, elige uno', Comment = '%1 = cuántos';
        OverMaxTok: Label '; supera el importe máximo para conciliar solo';
        NeedsApprovalTok: Label '; requiere aprobación por monto';
        ExpectedTok: Label 'Esperado de %1: %2. Aún no está registrado en Business Central.', Comment = '%1 = origen, %2 = descripción';
        DirectTok: Label 'Concepto %1: genera el diario de comisiones e intereses.', Comment = '%1 = tipo';
        NoCandidateTok: Label 'Sin candidato. Revisa si falta registrar el pago o el cobro.';
        ManualTok: Label 'Elegido a mano por %1', Comment = '%1 = usuario';
        AmountMismatchErr: Label 'El movimiento %1 tiene importe pendiente %2 y el renglón %3. Sólo se concilian importes iguales; para partidas parciales usa la conciliación estándar.', Comment = '%1 = movimiento, %2 = importe, %3 = importe';
        AlreadyUsedErr: Label 'El movimiento %1 ya está propuesto o aplicado en otro renglón (%2).', Comment = '%1 = movimiento, %2 = renglón';
        NotProposedErr: Label 'El renglón %1 no tiene una propuesta para aceptar. Elige un movimiento de banco primero.', Comment = '%1 = renglón';
        AiReasonTok: Label 'IA (confianza %1 %): %2', Comment = '%1 = confianza, %2 = razón';
        SummaryMsg: Label 'Conciliación %1: %2 aplicados solos, %3 propuestos para revisión, %4 sin candidato.', Comment = '%1 = estado, %2 = automáticos, %3 = propuestos, %4 = sin candidato';
        LineKeyTok: Label '%1/%2', Locked = true;
        StatementNoTok: Label 'KFA%1', Locked = true;
        SeparatorTok: Label ', ', Locked = true;
        ManyDoubtTok: Label 'Hay %1 movimientos parecidos: una persona elige.', Comment = '%1 = cuántos';
        BelowAutoTok: Label 'La certeza (%1 %) no alcanza la requerida para conciliar solo (%2 %).', Comment = '%1 = certeza, %2 = umbral';
        AutoOffTok: Label '«Conciliar automáticamente» está apagado en la configuración.';
        AiDoubtTok: Label 'Es una sugerencia de la IA: una persona la revisa antes de aplicarla.';
        RevertedTok: Label 'Revertida en el muestreo: %1', Comment = '%1 = nota del contador';

    procedure Run(var StatementImport: Record "KFA Statement Import")
    var
        AutoCount: Integer;
        ProposedCount: Integer;
        OpenCount: Integer;
    begin
        MatchAll(StatementImport, AutoCount, ProposedCount, OpenCount);
        if GuiAllowed() then
            Message(SummaryMsg, StatementImport."Statement No.", AutoCount, ProposedCount, OpenCount);
    end;

    /// <summary>Concilia lo abierto del estado de cuenta, sin mensajes. Devuelve cuántos se aplicaron solos, cuántos se propusieron y cuántos siguen sin candidato.</summary>
    procedure MatchAll(var StatementImport: Record "KFA Statement Import"; var AutoCount: Integer; var ProposedCount: Integer; var OpenCount: Integer)
    var
        StatementLine: Record "KFA Statement Line";
    begin
        if not (StatementImport.Status in [StatementImport.Status::Validated, StatementImport.Status::Reconciling, StatementImport.Status::Completed]) then
            Error(NotValidatedErr, StatementImport."Entry No.", StatementImport.Status);
        EnsureReconciliation(StatementImport);

        StatementLine.SetRange("Import Entry No.", StatementImport."Entry No.");
        StatementLine.SetFilter(Status, '%1|%2', StatementLine.Status::Open, StatementLine.Status::Journal);
        if StatementLine.FindSet(true) then
            repeat
                case MatchLine(StatementImport, StatementLine) of
                    StatementLine.Status::"Auto Applied":
                        AutoCount += 1;
                    StatementLine.Status::Proposed:
                        ProposedCount += 1;
                    else
                        OpenCount += 1;
                end;
            until StatementLine.Next() = 0;
        UpdateImportStatus(StatementImport);
    end;

    local procedure MatchLine(StatementImport: Record "KFA Statement Import"; var StatementLine: Record "KFA Statement Line"): Enum "KFA Line Status"
    var
        Setup: Record "KFA Setup";
        BankLedgerEntry: Record "Bank Account Ledger Entry";
        ExpectedMovement: Record "KFA Expected Movement";
        ApprovalMgt: Codeunit "KFA Approval Mgt";
        RuleEngine: Codeunit "KFA Rule Engine";
        BankTasks: Codeunit "KFA Bank Tasks";
        Unrecorded: Codeunit "KFA Unrecorded Mgt";
        Evidence: Text;
        BestEvidence: Text;
        Doubt: Text;
        JournalText: Text;
        TaskEntryNo: Integer;
        DifferenceEntryNo: Integer;
        Score: Decimal;
        BestScore: Decimal;
        BestEntryNo: Integer;
        AboveAuto: Integer;
        AboveSuggest: Integer;
        Blocker: Text;
    begin
        Setup.GetRecordOnce();
        BestScore := 0;
        BestEntryNo := 0;
        StatementLine."Bank Ledger Entry No." := 0;
        StatementLine."Difference Entry No." := 0;
        StatementLine."Match Score %" := 0;
        StatementLine."Match Reason" := '';
        FilterCandidates(StatementLine, Setup."Date Tolerance (Days)", BankLedgerEntry);
        if BankLedgerEntry.FindSet() then
            repeat
                if not UsedElsewhere(StatementLine, BankLedgerEntry."Entry No.") then begin
                    Score := ScoreCandidate(StatementLine, BankLedgerEntry, Setup."Date Tolerance (Days)", Evidence);
                    if Score >= Setup."Auto Match Threshold %" then
                        AboveAuto += 1;
                    if Score >= Setup."Suggest Threshold %" then
                        AboveSuggest += 1;
                    if Score > BestScore then begin
                        BestScore := Score;
                        BestEntryNo := BankLedgerEntry."Entry No.";
                        BestEvidence := Evidence;
                    end;
                end;
            until BankLedgerEntry.Next() = 0;

        // Diferencia ya ajustada: el movimiento original más el del ajuste cuadran con el renglón y se concilian juntos.
        if (BestEntryNo = 0) and (StatementLine.Status = StatementLine.Status::Journal) then
            if Unrecorded.FindPostedDifference(StatementLine, Setup."Date Tolerance (Days)", DifferenceEntryNo, Score, Evidence) then begin
                BestEntryNo := StatementLine."Related Entry No.";
                BestScore := Score;
                BestEvidence := Evidence;
                AboveSuggest := 1;
                if Score >= Setup."Auto Match Threshold %" then
                    AboveAuto := 1;
                StatementLine."Difference Entry No." := DifferenceEntryNo;
            end;

        if (BestEntryNo <> 0) and (BestScore >= Setup."Suggest Threshold %") then begin
            StatementLine."Bank Ledger Entry No." := BestEntryNo;
            StatementLine."Match Score %" := BestScore;
            if AboveSuggest > 1 then begin
                BestEvidence += StrSubstNo(ManyTok, AboveSuggest);
                Doubt := StrSubstNo(ManyDoubtTok, AboveSuggest);
            end;
            if (Setup."Max Auto Amount" > 0) and (Abs(StatementLine.Amount) > Setup."Max Auto Amount") then
                Blocker := OverMaxTok;
            if ApprovalMgt.RequiresApproval(Enum::"KFA Approval Type"::Reconciliation, Abs(StatementLine.Amount)) then
                Blocker += NeedsApprovalTok;
            if (Doubt = '') and (Blocker <> '') then
                Doubt := CopyStr(Blocker, 3);
            if (Doubt = '') and (AboveAuto <> 1) then
                Doubt := StrSubstNo(BelowAutoTok, BestScore, Setup."Auto Match Threshold %");
            if (Doubt = '') and not Setup."Auto Match Enabled" then
                Doubt := AutoOffTok;
            StatementLine.Status := StatementLine.Status::Proposed;
            StatementLine."Match Reason" := CopyStr(StrSubstNo(ProposedReasonTok, BestEvidence + Blocker), 1, MaxStrLen(StatementLine."Match Reason"));
            StatementLine.Modify();
            // Si alguien lo registró a mano mientras la captura esperaba en la bandeja, esa tarea ya no aplica.
            Unrecorded.CloseObsoleteTask(StatementLine);
            // La tarea decide: mientras el proceso aprende (o hay dudas) espera a una persona; con autonomía ganada se aplica sola.
            if BankTasks.ProposeMatch(StatementLine, Doubt, '', TaskEntryNo) then begin
                StatementLine."Match Reason" := CopyStr(StrSubstNo(AutoReasonTok, BestEvidence), 1, MaxStrLen(StatementLine."Match Reason"));
                if Apply(StatementImport, StatementLine, Enum::"KFA Line Status"::"Auto Applied") then
                    BankTasks.AutoApplied(TaskEntryNo, StatementLine)
                else
                    BankTasks.AutoApplyFailed(TaskEntryNo, StatementLine."Match Reason");
            end;
            exit(StatementLine.Status);
        end;

        if FindExpected(StatementLine, Setup."Date Tolerance (Days)", ExpectedMovement) then begin
            StatementLine."Expected Entry No." := ExpectedMovement."Entry No.";
            StatementLine."Match Reason" := CopyStr(StrSubstNo(ExpectedTok, ExpectedMovement.Source, ExpectedMovement.Description), 1, MaxStrLen(StatementLine."Match Reason"));
        end else begin
            JournalText := Unrecorded.JournalReason(StatementLine);
            if JournalText <> '' then
                StatementLine."Match Reason" := CopyStr(JournalText, 1, MaxStrLen(StatementLine."Match Reason"))
            else
                if RuleEngine.IsDirectPosting(StatementLine."Concept Type") and (StatementLine.Status = StatementLine.Status::Open) then
                    StatementLine."Match Reason" := CopyStr(StrSubstNo(DirectTok, StatementLine."Concept Type"), 1, MaxStrLen(StatementLine."Match Reason"))
                else
                    // Depósito o cargo sin capturar, o diferencia: propone el cobro, el pago o el ajuste (KFA Unrecorded Mgt).
                    if not Unrecorded.Analyze(StatementLine) then
                        StatementLine."Match Reason" := NoCandidateTok;
        end;
        StatementLine.Modify();
        exit(StatementLine.Status);
    end;

    local procedure FilterCandidates(StatementLine: Record "KFA Statement Line"; Tolerance: Integer; var BankLedgerEntry: Record "Bank Account Ledger Entry")
    begin
        BankLedgerEntry.Reset();
        BankLedgerEntry.SetRange("Bank Account No.", StatementLine."Bank Account No.");
        BankLedgerEntry.SetRange(Open, true);
        BankLedgerEntry.SetRange(Reversed, false);
        BankLedgerEntry.SetRange("Statement Status", BankLedgerEntry."Statement Status"::Open);
        BankLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount);
        if StatementLine."Transaction Date" <> 0D then
            BankLedgerEntry.SetRange("Posting Date", StatementLine."Transaction Date" - Tolerance, StatementLine."Transaction Date" + Tolerance);
    end;

    /// <summary>Puntaje 0-100. El importe ya viene filtrado como exacto (40 puntos).</summary>
    procedure ScoreCandidate(StatementLine: Record "KFA Statement Line"; BankLedgerEntry: Record "Bank Account Ledger Entry"; Tolerance: Integer; var Evidence: Text): Decimal
    var
        RuleEngine: Codeunit "KFA Rule Engine";
        Score: Decimal;
        Days: Integer;
        Reference: Text;
        LedgerText: Text;
        Word: Text;
        Words: List of [Text];
        Hits: Integer;
        Total: Integer;
    begin
        Evidence := '';
        if BankLedgerEntry."Remaining Amount" = StatementLine.Amount then begin
            Score := 40;
            Evidence := AmountTok;
        end;
        if StatementLine."Transaction Date" <> 0D then begin
            Days := Abs(BankLedgerEntry."Posting Date" - StatementLine."Transaction Date");
            if Days <= Tolerance then begin
                Score += Round(25 * (Tolerance + 1 - Days) / (Tolerance + 1), 1);
                if Days = 0 then
                    AddEvidence(Evidence, SameDateTok)
                else
                    AddEvidence(Evidence, StrSubstNo(DateTok, Days));
            end;
        end;
        LedgerText := RuleEngine.Normalize(BankLedgerEntry."Document No." + ' ' + BankLedgerEntry."External Document No." + ' ' + BankLedgerEntry.Description);
        Reference := AlphaNumeric(RuleEngine.Normalize(StatementLine.Reference));
        if (StrLen(Reference) >= 4) and AlphaNumeric(LedgerText).Contains(Reference) then begin
            Score += 25;
            AddEvidence(Evidence, StrSubstNo(ReferenceTok, StatementLine.Reference));
        end;
        Words := RuleEngine.Normalize(StatementLine.Description).Split(' ');
        foreach Word in Words do
            if StrLen(Word) >= 4 then begin
                Total += 1;
                if LedgerText.Contains(Word) then
                    Hits += 1;
            end;
        if (Total > 0) and (Hits > 0) then begin
            Score += Round(10 * Hits / Total, 1);
            AddEvidence(Evidence, TextTok);
        end;
        if Score > 100 then
            Score := 100;
        exit(Score);
    end;

    local procedure AddEvidence(var Evidence: Text; Item: Text)
    begin
        if Evidence <> '' then
            Evidence += SeparatorTok;
        Evidence += Item;
    end;

    local procedure AlphaNumeric(Value: Text): Text
    begin
        exit(DelChr(Value, '=', DelChr(Value, '=', 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789')));
    end;

    local procedure UsedElsewhere(StatementLine: Record "KFA Statement Line"; EntryNo: Integer): Boolean
    var
        Unrecorded: Codeunit "KFA Unrecorded Mgt";
    begin
        exit(Unrecorded.EntryTaken(StatementLine, EntryNo));
    end;

    local procedure FindExpected(StatementLine: Record "KFA Statement Line"; Tolerance: Integer; var ExpectedMovement: Record "KFA Expected Movement"): Boolean
    begin
        ExpectedMovement.SetRange(Matched, false);
        ExpectedMovement.SetFilter("Bank Account No.", '%1|%2', '', StatementLine."Bank Account No.");
        ExpectedMovement.SetRange(Amount, StatementLine.Amount);
        if StatementLine."Transaction Date" <> 0D then
            ExpectedMovement.SetRange("Expected Date", StatementLine."Transaction Date" - Tolerance, StatementLine."Transaction Date" + Tolerance);
        if ExpectedMovement.Count() <> 1 then
            exit(false);
        exit(ExpectedMovement.FindFirst());
    end;

    /// <summary>Quien revisa elige un movimiento de banco para el renglón. Queda propuesto; aún no se aplica.</summary>
    procedure SetManualMatch(var StatementLine: Record "KFA Statement Line"; EntryNo: Integer)
    var
        BankLedgerEntry: Record "Bank Account Ledger Entry";
        Setup: Record "KFA Setup";
        BankTasks: Codeunit "KFA Bank Tasks";
        Evidence: Text;
    begin
        Setup.GetRecordOnce();
        BankLedgerEntry.Get(EntryNo);
        BankLedgerEntry.TestField("Bank Account No.", StatementLine."Bank Account No.");
        BankLedgerEntry.TestField(Open, true);
        if BankLedgerEntry."Remaining Amount" <> StatementLine.Amount then
            Error(AmountMismatchErr, EntryNo, BankLedgerEntry."Remaining Amount", StatementLine.Amount);
        if UsedElsewhere(StatementLine, EntryNo) then
            Error(AlreadyUsedErr, EntryNo, StatementLine."Line No." div 10000);
        StatementLine."Bank Ledger Entry No." := EntryNo;
        StatementLine."Match Score %" := ScoreCandidate(StatementLine, BankLedgerEntry, Setup."Date Tolerance (Days)", Evidence);
        StatementLine."Match Reason" := CopyStr(StrSubstNo(ManualTok, UserId()), 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine.Status := StatementLine.Status::Proposed;
        StatementLine.Modify();
        BankTasks.PersonChose(StatementLine);
    end;

    /// <summary>Acepta la propuesta: la aplica, o la manda a aprobación si el monto lo exige.</summary>
    procedure AcceptProposal(var StatementLine: Record "KFA Statement Line")
    var
        StatementImport: Record "KFA Statement Import";
        ApprovalMgt: Codeunit "KFA Approval Mgt";
        BankTasks: Codeunit "KFA Bank Tasks";
        DescriptionTok: Label 'Conciliar %1 %2 con movimiento %3', Comment = '%1 = fecha, %2 = concepto, %3 = movimiento';
    begin
        if (StatementLine.Status <> StatementLine.Status::Proposed) or (StatementLine."Bank Ledger Entry No." = 0) then
            Error(NotProposedErr, StatementLine."Line No." div 10000);
        StatementImport.Get(StatementLine."Import Entry No.");
        if ApprovalMgt.RequiresApproval(Enum::"KFA Approval Type"::Reconciliation, Abs(StatementLine.Amount)) then begin
            ApprovalMgt.Request(Enum::"KFA Approval Type"::Reconciliation, StatementLine."Import Entry No.", StatementLine."Line No.",
                StrSubstNo(DescriptionTok, StatementLine."Transaction Date", StatementLine.Description, StatementLine."Bank Ledger Entry No."), Abs(StatementLine.Amount));
            StatementLine.Status := StatementLine.Status::"Pending Approval";
            StatementLine.Modify();
            BankTasks.PersonAccepted(StatementLine);
            exit;
        end;
        if Apply(StatementImport, StatementLine, Enum::"KFA Line Status"::Applied) then
            BankTasks.PersonAccepted(StatementLine);
        UpdateImportStatus(StatementImport);
    end;

    /// <summary>Lo llama la gestión de aprobaciones cuando todos los niveles aprobaron.</summary>
    procedure ApplyApproved(ImportEntryNo: Integer; LineNo: Integer)
    var
        StatementImport: Record "KFA Statement Import";
        StatementLine: Record "KFA Statement Line";
    begin
        StatementImport.Get(ImportEntryNo);
        StatementLine.Get(ImportEntryNo, LineNo);
        Apply(StatementImport, StatementLine, Enum::"KFA Line Status"::Applied);
        UpdateImportStatus(StatementImport);
    end;

    procedure ReturnRejected(ImportEntryNo: Integer; LineNo: Integer)
    var
        StatementLine: Record "KFA Statement Line";
        RejectedTok: Label 'Aprobación rechazada. Elige otro movimiento o revisa con tesorería.';
    begin
        if not StatementLine.Get(ImportEntryNo, LineNo) then
            exit;
        StatementLine.Status := StatementLine.Status::Proposed;
        StatementLine."Match Reason" := RejectedTok;
        StatementLine.Modify();
    end;

    procedure Ignore(var StatementLine: Record "KFA Statement Line"; Reason: Text)
    var
        Audit: Codeunit "KFA Audit";
        BankTasks: Codeunit "KFA Bank Tasks";
        Unrecorded: Codeunit "KFA Unrecorded Mgt";
        CannotIgnoreErr: Label 'Sólo se omiten renglones abiertos o propuestos.';
    begin
        if not (StatementLine.Status in [StatementLine.Status::Open, StatementLine.Status::Proposed]) then
            Error(CannotIgnoreErr);
        StatementLine.Status := StatementLine.Status::Ignored;
        StatementLine."Bank Ledger Entry No." := 0;
        StatementLine."Match Reason" := CopyStr(Reason, 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine."Reconciled By" := CopyStr(UserId(), 1, MaxStrLen(StatementLine."Reconciled By"));
        StatementLine.Modify();
        Audit.Log('OMITIR_RENGLON', StatementLine.TableCaption(), StrSubstNo(LineKeyTok, StatementLine."Import Entry No.", StatementLine."Line No."), Reason);
        BankTasks.PersonIgnored(StatementLine, Reason);
        Unrecorded.PersonIgnored(StatementLine, Reason);
    end;

    /// <summary>Deshace una conciliación que el asistente hizo solo y que el muestreo marcó como incorrecta.</summary>
    procedure RevertAutomatic(var StatementLine: Record "KFA Statement Line"; Note: Text)
    var
        StatementImport: Record "KFA Statement Import";
        BankLedgerEntry: Record "Bank Account Ledger Entry";
        ExpectedMovement: Record "KFA Expected Movement";
        BankAccEntrySetReconNo: Codeunit "Bank Acc. Entry Set Recon.-No.";
        Audit: Codeunit "KFA Audit";
    begin
        if BankLedgerEntry.Get(StatementLine."Bank Ledger Entry No.") then
            BankAccEntrySetReconNo.RemoveApplication(BankLedgerEntry);
        if StatementLine."Difference Entry No." <> 0 then
            if BankLedgerEntry.Get(StatementLine."Difference Entry No.") then
                BankAccEntrySetReconNo.RemoveApplication(BankLedgerEntry);
        StatementLine."Difference Entry No." := 0;
        if StatementLine."Expected Entry No." <> 0 then
            if ExpectedMovement.Get(StatementLine."Expected Entry No.") then begin
                ExpectedMovement.Matched := false;
                ExpectedMovement."Matched Import No." := 0;
                ExpectedMovement."Matched Line No." := 0;
                ExpectedMovement.Modify();
            end;
        StatementLine.Status := StatementLine.Status::Open;
        StatementLine."Bank Ledger Entry No." := 0;
        StatementLine."Match Score %" := 0;
        StatementLine."Reconciled By" := '';
        StatementLine."Match Reason" := CopyStr(StrSubstNo(RevertedTok, Note), 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine.Modify();
        Audit.Log('REVERTIR_CONCILIACION', StatementLine.TableCaption(), StrSubstNo(LineKeyTok, StatementLine."Import Entry No.", StatementLine."Line No."), Note);
        if StatementImport.Get(StatementLine."Import Entry No.") then
            UpdateImportStatus(StatementImport);
    end;

    /// <summary>Pide a la IA una sugerencia. Sólo propone: nunca aplica.</summary>
    procedure SuggestWithAI(var StatementLine: Record "KFA Statement Line")
    var
        BankLedgerEntry: Record "Bank Account Ledger Entry";
        ExpectedMovement: Record "KFA Expected Movement";
        Setup: Record "KFA Setup";
        AIReader: Codeunit "KFA AI Reader";
        BankTasks: Codeunit "KFA Bank Tasks";
        LineJson: JsonObject;
        Candidate: JsonObject;
        Candidates: JsonArray;
        CandidateId: Text;
        Reason: Text;
        Confidence: Integer;
        EntryNo: Integer;
        Window: Integer;
        TaskEntryNo: Integer;
        WasOpen: Boolean;
    begin
        Window := 15;
        WasOpen := StatementLine.Status = StatementLine.Status::Open;
        LineJson.Add('fecha', Format(StatementLine."Transaction Date", 0, 9));
        LineJson.Add('descripcion', StatementLine.Description);
        LineJson.Add('referencia', StatementLine.Reference);
        LineJson.Add('importe', StatementLine.Amount);

        BankLedgerEntry.SetRange("Bank Account No.", StatementLine."Bank Account No.");
        BankLedgerEntry.SetRange(Open, true);
        BankLedgerEntry.SetRange(Reversed, false);
        BankLedgerEntry.SetRange("Statement Status", BankLedgerEntry."Statement Status"::Open);
        BankLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount * 0.99, StatementLine.Amount * 1.01);
        if StatementLine.Amount < 0 then
            BankLedgerEntry.SetRange("Remaining Amount", StatementLine.Amount * 1.01, StatementLine.Amount * 0.99);
        if StatementLine."Transaction Date" <> 0D then
            BankLedgerEntry.SetRange("Posting Date", StatementLine."Transaction Date" - Window, StatementLine."Transaction Date" + Window);
        if BankLedgerEntry.FindSet() then
            repeat
                if not UsedElsewhere(StatementLine, BankLedgerEntry."Entry No.") then begin
                    Clear(Candidate);
                    Candidate.Add('id', 'L' + Format(BankLedgerEntry."Entry No."));
                    Candidate.Add('fecha', Format(BankLedgerEntry."Posting Date", 0, 9));
                    Candidate.Add('importe', BankLedgerEntry."Remaining Amount");
                    Candidate.Add('documento', BankLedgerEntry."Document No.");
                    Candidate.Add('documentoExterno', BankLedgerEntry."External Document No.");
                    Candidate.Add('descripcion', BankLedgerEntry.Description);
                    Candidates.Add(Candidate);
                end;
            until (BankLedgerEntry.Next() = 0) or (Candidates.Count() >= 10);

        ExpectedMovement.SetRange(Matched, false);
        ExpectedMovement.SetRange(Amount, StatementLine.Amount);
        if ExpectedMovement.FindSet() then
            repeat
                Clear(Candidate);
                Candidate.Add('id', 'E' + Format(ExpectedMovement."Entry No."));
                Candidate.Add('fecha', Format(ExpectedMovement."Expected Date", 0, 9));
                Candidate.Add('importe', ExpectedMovement.Amount);
                Candidate.Add('origen', Format(ExpectedMovement.Source));
                Candidate.Add('referencia', ExpectedMovement.Reference);
                Candidate.Add('tercero', ExpectedMovement."Counterparty Name");
                Candidate.Add('rfc', ExpectedMovement."Counterparty RFC");
                Candidate.Add('descripcion', ExpectedMovement.Description);
                Candidates.Add(Candidate);
            until (ExpectedMovement.Next() = 0) or (Candidates.Count() >= 15);

        if Candidates.Count() = 0 then begin
            StatementLine."AI Suggestion" := NoCandidateTok;
            StatementLine.Modify();
            exit;
        end;

        AIReader.Suggest(LineJson, Candidates, CandidateId, Confidence, Reason);
        StatementLine."AI Suggestion" := CopyStr(StrSubstNo(AiReasonTok, Confidence, Reason), 1, MaxStrLen(StatementLine."AI Suggestion"));
        if CandidateId.StartsWith('L') and Evaluate(EntryNo, CandidateId.Substring(2)) then
            if BankLedgerEntry.Get(EntryNo) and (BankLedgerEntry."Remaining Amount" = StatementLine.Amount) and (StatementLine.Status = StatementLine.Status::Open) then begin
                StatementLine."Bank Ledger Entry No." := EntryNo;
                StatementLine.Status := StatementLine.Status::Proposed;
                StatementLine."Match Score %" := Confidence;
                StatementLine."Match Reason" := StatementLine."AI Suggestion";
            end;
        if CandidateId.StartsWith('E') and Evaluate(EntryNo, CandidateId.Substring(2)) then
            if ExpectedMovement.Get(EntryNo) then
                StatementLine."Expected Entry No." := EntryNo;
        StatementLine.Modify();
        if WasOpen and (StatementLine.Status = StatementLine.Status::Proposed) then begin
            Setup.GetRecordOnce();
            BankTasks.ProposeMatch(StatementLine, AiDoubtTok, Format(Setup."AI Provider"), TaskEntryNo);
        end;
    end;

    local procedure Apply(StatementImport: Record "KFA Statement Import"; var StatementLine: Record "KFA Statement Line"; NewStatus: Enum "KFA Line Status"): Boolean
    var
        BankAccReconciliationLine: Record "Bank Acc. Reconciliation Line";
        BankLedgerEntry: Record "Bank Account Ledger Entry";
        ExpectedMovement: Record "KFA Expected Movement";
        BankAccEntrySetReconNo: Codeunit "Bank Acc. Entry Set Recon.-No.";
        Audit: Codeunit "KFA Audit";
        Relation: Option "One-to-One","One-to-Many","Many-to-One";
        Applied: Boolean;
    begin
        EnsureReconciliation(StatementImport);
        BankAccReconciliationLine.Get(BankAccReconciliationLine."Statement Type"::"Bank Reconciliation", StatementImport."Bank Account No.", StatementImport."Statement No.", StatementLine."Line No.");
        BankLedgerEntry.Get(StatementLine."Bank Ledger Entry No.");
        if StatementLine."Difference Entry No." = 0 then
            Applied := BankAccEntrySetReconNo.ApplyEntries(BankAccReconciliationLine, BankLedgerEntry, Relation::"One-to-One")
        else
            Applied := ApplyWithDifference(BankAccReconciliationLine, BankLedgerEntry, StatementLine."Difference Entry No.");
        if not Applied then begin
            StatementLine.Status := StatementLine.Status::Proposed;
            StatementLine."Match Reason" := CopyStr(StrSubstNo(ApplyFailedTok, StatementLine."Bank Ledger Entry No."), 1, MaxStrLen(StatementLine."Match Reason"));
            StatementLine.Modify();
            exit(false);
        end;
        StatementLine.Status := NewStatus;
        StatementLine."Reconciled By" := CopyStr(UserId(), 1, MaxStrLen(StatementLine."Reconciled By"));
        StatementLine.Modify();
        if StatementLine."Expected Entry No." <> 0 then
            if ExpectedMovement.Get(StatementLine."Expected Entry No.") then begin
                ExpectedMovement.Matched := true;
                ExpectedMovement."Matched Import No." := StatementLine."Import Entry No.";
                ExpectedMovement."Matched Line No." := StatementLine."Line No.";
                ExpectedMovement.Modify();
            end;
        Audit.Log('CONCILIAR', StatementLine.TableCaption(), StrSubstNo(LineKeyTok, StatementLine."Import Entry No.", StatementLine."Line No."),
            StatementLine."Match Reason");
        exit(true);
    end;

    /// <summary>Un renglón del banco contra dos movimientos de Business Central: el original y el ajuste por la diferencia.</summary>
    local procedure ApplyWithDifference(var BankAccReconciliationLine: Record "Bank Acc. Reconciliation Line"; var MainEntry: Record "Bank Account Ledger Entry"; DifferenceEntryNo: Integer): Boolean
    var
        DifferenceEntry: Record "Bank Account Ledger Entry";
        BankAccEntrySetReconNo: Codeunit "Bank Acc. Entry Set Recon.-No.";
        Relation: Option "One-to-One","One-to-Many","Many-to-One";
    begin
        if not DifferenceEntry.Get(DifferenceEntryNo) then
            exit(false);
        if not BankAccEntrySetReconNo.ApplyEntries(BankAccReconciliationLine, MainEntry, Relation::"One-to-Many") then
            exit(false);
        if BankAccEntrySetReconNo.ApplyEntries(BankAccReconciliationLine, DifferenceEntry, Relation::"One-to-Many") then
            exit(true);
        MainEntry.Get(MainEntry."Entry No.");
        BankAccEntrySetReconNo.RemoveApplication(MainEntry);
        exit(false);
    end;

    /// <summary>Crea la conciliación bancaria estándar (si no existe) con un renglón por movimiento leído.</summary>
    local procedure EnsureReconciliation(var StatementImport: Record "KFA Statement Import")
    var
        BankAccReconciliation: Record "Bank Acc. Reconciliation";
        BankAccReconciliationLine: Record "Bank Acc. Reconciliation Line";
        BankAccountStatement: Record "Bank Account Statement";
        StatementLine: Record "KFA Statement Line";
    begin
        if StatementImport."Statement No." <> '' then begin
            if BankAccReconciliation.Get(BankAccReconciliation."Statement Type"::"Bank Reconciliation", StatementImport."Bank Account No.", StatementImport."Statement No.") then
                exit;
            if BankAccountStatement.Get(StatementImport."Bank Account No.", StatementImport."Statement No.") then begin
                StatementImport.Status := StatementImport.Status::Completed;
                StatementImport.Modify();
                Commit();
                Error(ReconPostedErr, StatementImport."Statement No.");
            end;
        end;

        BankAccReconciliation.Init();
        BankAccReconciliation."Statement Type" := BankAccReconciliation."Statement Type"::"Bank Reconciliation";
        BankAccReconciliation.Validate("Bank Account No.", StatementImport."Bank Account No.");
        if StatementImport."Statement No." <> '' then
            BankAccReconciliation."Statement No." := StatementImport."Statement No.";
        if BankAccReconciliation."Statement No." = '' then
            BankAccReconciliation."Statement No." := CopyStr(StrSubstNo(StatementNoTok, StatementImport."Entry No."), 1, MaxStrLen(BankAccReconciliation."Statement No."));
        BankAccReconciliation.Insert(true);
        BankAccReconciliation."Statement Date" := StatementImport."Period End";
        BankAccReconciliation."Statement Ending Balance" := StatementImport."Closing Balance";
        BankAccReconciliation.Modify(true);

        StatementLine.SetRange("Import Entry No.", StatementImport."Entry No.");
        if StatementLine.FindSet() then
            repeat
                BankAccReconciliationLine.Init();
                BankAccReconciliationLine."Statement Type" := BankAccReconciliation."Statement Type";
                BankAccReconciliationLine."Bank Account No." := BankAccReconciliation."Bank Account No.";
                BankAccReconciliationLine."Statement No." := BankAccReconciliation."Statement No.";
                BankAccReconciliationLine."Statement Line No." := StatementLine."Line No.";
                BankAccReconciliationLine."Transaction Date" := StatementLine."Transaction Date";
                BankAccReconciliationLine.Description := CopyStr(StatementLine.Description, 1, MaxStrLen(BankAccReconciliationLine.Description));
                BankAccReconciliationLine."Transaction Text" := CopyStr(StatementLine.Description, 1, MaxStrLen(BankAccReconciliationLine."Transaction Text"));
                BankAccReconciliationLine."Document No." := CopyStr(StatementLine.Reference, 1, MaxStrLen(BankAccReconciliationLine."Document No."));
                BankAccReconciliationLine.Validate("Statement Amount", StatementLine.Amount);
                BankAccReconciliationLine.Insert(true);
            until StatementLine.Next() = 0;

        StatementImport."Statement No." := BankAccReconciliation."Statement No.";
        StatementImport.Status := StatementImport.Status::Reconciling;
        StatementImport.Modify();
    end;

    local procedure UpdateImportStatus(var StatementImport: Record "KFA Statement Import")
    begin
        StatementImport.CalcFields("Line Count", "Matched Lines");
        if (StatementImport."Line Count" > 0) and (StatementImport."Matched Lines" = StatementImport."Line Count") then
            StatementImport.Status := StatementImport.Status::Completed
        else
            StatementImport.Status := StatementImport.Status::Reconciling;
        StatementImport.Modify();
    end;

    procedure OpenReconciliation(StatementImport: Record "KFA Statement Import")
    var
        BankAccReconciliation: Record "Bank Acc. Reconciliation";
    begin
        if BankAccReconciliation.Get(BankAccReconciliation."Statement Type"::"Bank Reconciliation", StatementImport."Bank Account No.", StatementImport."Statement No.") then
            Page.Run(Page::"Bank Acc. Reconciliation", BankAccReconciliation);
    end;
}

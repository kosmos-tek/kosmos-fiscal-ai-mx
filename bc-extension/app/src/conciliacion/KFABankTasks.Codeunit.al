/// <summary>
/// Conecta los estados de cuenta con el núcleo del asistente (Bandeja KOSMOS AI):
/// - Cada renglón que se propone conciliar es una tarea y pasa por la autonomía ganada. Mientras el proceso aprende, una
///   persona confirma (en la bandeja o en la cola de revisión). Cuando ya la ganó, se aplica solo y una muestra llega al
///   contador; un error en el muestreo deshace la conciliación y quita la autonomía.
/// - Cada comisión, interés o retención pasa por el candado contable antes de ir al diario. Si el candado la detiene, la
///   tarea llega a la bandeja con el motivo y sólo una persona puede mandarla al diario.
/// - Lo que una persona decide en la cola de revisión también cierra la tarea, para que la racha de aciertos sea real.
/// </summary>
codeunit 50528 "KFA Bank Tasks"
{
    Access = Internal;
    Permissions = tabledata "KFA Agent Task" = rm,
                  tabledata "KFA Statement Line" = r;

    var
        MatchKindTok: Label 'EDO', Locked = true;
        JournalKindTok: Label 'COM', Locked = true;
        SourceTok: Label '%1 %2/%3', Locked = true;
        MatchTitleTok: Label 'Conciliar %1 · %2 · %3', Comment = '%1 = fecha, %2 = concepto, %3 = importe';
        JournalTitleTok: Label 'Llevar al diario %1 · %2 · %3', Comment = '%1 = fecha, %2 = concepto, %3 = importe';
        RulesProviderTok: Label 'Reglas KOSMOS';
        ChosenByHandTok: Label 'Se eligió a mano el movimiento %1 en lugar del %2.', Comment = '%1 = movimiento elegido, %2 = movimiento propuesto';
        IgnoredTok: Label 'Se omitió el renglón.';
        LineChangedErr: Label 'El renglón %1 del estado de cuenta %2 ya no está como lo propuso el asistente (está «%3»). Revísalo en la Cola de revisión de conciliación.', Comment = '%1 = renglón, %2 = estado de cuenta, %3 = estado';
        LineMissingErr: Label 'Ya no existe el renglón %1 del estado de cuenta %2.', Comment = '%1 = renglón, %2 = estado de cuenta';
        AmountFormatTok: Label '<Precision,2:2><Standard Format,0>', Locked = true;

    /// <summary>
    /// Crea la tarea de conciliación del renglón (si no tiene una abierta) y decide su camino. Devuelve true sólo si el
    /// proceso ya ganó su autonomía y no hay dudas: entonces quien llama aplica la conciliación y llama a AutoApplied.
    /// </summary>
    procedure ProposeMatch(StatementLine: Record "KFA Statement Line"; Doubt: Text; ProviderName: Text; var TaskEntryNo: Integer): Boolean
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        NoProblems: List of [Text];
    begin
        TaskEntryNo := 0;
        if FindOpenTask(Source(MatchKindTok, StatementLine), AgentTask) then
            exit(false);
        if ProviderName = '' then
            ProviderName := RulesProviderTok;
        AgentTask.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::"Bank Statement", Title(MatchTitleTok, StatementLine),
            Source(MatchKindTok, StatementLine), StatementLine.Amount, StatementLine."Match Score %", StatementLine."Match Reason", ProviderName, ''));
        AgentTask."Result Reference" := Format(StatementLine."Bank Ledger Entry No.");
        AgentTask.Modify();
        TaskEntryNo := AgentTask."Entry No.";
        exit(AgentMgt.Route(AgentTask, NoProblems, Doubt));
    end;

    procedure AutoApplied(TaskEntryNo: Integer; StatementLine: Record "KFA Statement Line")
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if AgentTask.Get(TaskEntryNo) then
            AgentMgt.MarkDoneAutomatically(AgentTask, Format(StatementLine."Bank Ledger Entry No."));
    end;

    procedure AutoApplyFailed(TaskEntryNo: Integer; Reason: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if AgentTask.Get(TaskEntryNo) then
            AgentMgt.SendToPerson(AgentTask, Reason);
    end;

    /// <summary>Una persona aceptó el renglón en la cola de revisión: cierra su tarea como acierto o como corrección.</summary>
    procedure PersonAccepted(StatementLine: Record "KFA Statement Line")
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if not FindOpenTask(Source(MatchKindTok, StatementLine), AgentTask) then
            exit;
        if AgentTask."Result Reference" = Format(StatementLine."Bank Ledger Entry No.") then
            AgentMgt.Confirm(AgentTask)
        else
            AgentMgt.Correct(AgentTask, StrSubstNo(ChosenByHandTok, StatementLine."Bank Ledger Entry No.", AgentTask."Result Reference"));
    end;

    /// <summary>Una persona eligió a mano otro movimiento: la propuesta del asistente estaba mal.</summary>
    procedure PersonChose(StatementLine: Record "KFA Statement Line")
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if not FindOpenTask(Source(MatchKindTok, StatementLine), AgentTask) then
            exit;
        if AgentTask."Result Reference" <> Format(StatementLine."Bank Ledger Entry No.") then
            AgentMgt.Correct(AgentTask, StrSubstNo(ChosenByHandTok, StatementLine."Bank Ledger Entry No.", AgentTask."Result Reference"));
    end;

    procedure PersonIgnored(StatementLine: Record "KFA Statement Line"; Reason: Text)
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
    begin
        if Reason.Trim() = '' then
            Reason := IgnoredTok;
        if FindOpenTask(Source(MatchKindTok, StatementLine), AgentTask) then
            AgentMgt.Reject(AgentTask, Reason);
        if FindOpenTask(Source(JournalKindTok, StatementLine), AgentTask) then
            AgentMgt.Reject(AgentTask, Reason);
    end;

    /// <summary>
    /// Pasa por el candado contable el renglón de diario propuesto para una comisión, interés o retención. Si falla, la
    /// tarea va a la bandeja con los problemas y devuelve false con el motivo.
    /// </summary>
    procedure GuardJournal(StatementLine: Record "KFA Statement Line"; var TempProposedLine: Record "Gen. Journal Line" temporary; var ProblemsText: Text): Boolean
    var
        AgentTask: Record "KFA Agent Task";
        AgentMgt: Codeunit "KFA Agent Mgt";
        PostingGuard: Codeunit "KFA Posting Guard";
        Problems: List of [Text];
    begin
        ProblemsText := '';
        if PostingGuard.Check(TempProposedLine, StatementLine.Amount, Problems) then
            exit(true);
        ProblemsText := PostingGuard.JoinProblems(Problems);
        if not FindOpenTask(Source(JournalKindTok, StatementLine), AgentTask) then begin
            AgentTask.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::"Bank Statement", Title(JournalTitleTok, StatementLine),
                Source(JournalKindTok, StatementLine), StatementLine.Amount, StatementLine."AI Confidence %", StatementLine."Match Reason", RulesProviderTok, ''));
            AgentTask."Result Reference" := StatementLine."Suggested G/L Account";
            AgentTask.Modify();
            AgentMgt.Route(AgentTask, Problems, '');
        end;
        exit(false);
    end;

    /// <summary>Una persona confirmó la tarea en la bandeja: concilia el renglón o lo lleva al diario.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnExecuteTask', '', false, false)]
    local procedure ExecuteTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        StatementLine: Record "KFA Statement Line";
        Matcher: Codeunit "KFA Matcher";
        JournalBuilder: Codeunit "KFA Journal Builder";
        Kind: Text;
    begin
        if not FindLine(AgentTask, Kind, StatementLine) then
            exit;
        Handled := true;
        case Kind of
            MatchKindTok:
                case StatementLine.Status of
                    StatementLine.Status::Applied, StatementLine.Status::"Auto Applied", StatementLine.Status::"Pending Approval":
                        exit; // ya lo aplicó una persona en la cola de revisión
                    StatementLine.Status::Proposed:
                        if Format(StatementLine."Bank Ledger Entry No.") = AgentTask."Result Reference" then begin
                            MarkWorking(AgentTask);
                            Matcher.AcceptProposal(StatementLine);
                            exit;
                        end;
                end;
            JournalKindTok:
                case StatementLine.Status of
                    StatementLine.Status::Journal:
                        exit;
                    StatementLine.Status::Open:
                        begin
                            MarkWorking(AgentTask);
                            JournalBuilder.CreateConfirmedLine(StatementLine);
                            exit;
                        end;
                end;
        end;
        Error(LineChangedErr, StatementLine."Line No." div 10000, StatementLine."Import Entry No.", StatementLine.Status);
    end;

    /// <summary>El muestreo marcó como incorrecta una conciliación que el asistente hizo solo: se deshace.</summary>
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KFA Agent Mgt", 'OnRevertTask', '', false, false)]
    local procedure RevertTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    var
        StatementLine: Record "KFA Statement Line";
        Matcher: Codeunit "KFA Matcher";
        Kind: Text;
    begin
        if not FindLine(AgentTask, Kind, StatementLine) then
            exit;
        if (Kind <> MatchKindTok) or (StatementLine.Status <> StatementLine.Status::"Auto Applied") then
            exit;
        Matcher.RevertAutomatic(StatementLine, AgentTask.Feedback);
        Handled := true;
    end;

    local procedure MarkWorking(var AgentTask: Record "KFA Agent Task")
    begin
        // Así la cola de revisión no vuelve a cerrar la tarea que la bandeja está confirmando.
        AgentTask.Status := AgentTask.Status::Working;
        AgentTask.Modify();
    end;

    local procedure FindOpenTask(SourceReference: Text; var AgentTask: Record "KFA Agent Task"): Boolean
    begin
        AgentTask.Reset();
        AgentTask.SetRange(Process, AgentTask.Process::"Bank Statement");
        AgentTask.SetRange("Source Reference", CopyStr(SourceReference, 1, MaxStrLen(AgentTask."Source Reference")));
        AgentTask.SetFilter(Status, '%1|%2', AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval");
        exit(AgentTask.FindLast());
    end;

    /// <summary>Lee «EDO 12/10000» o «COM 12/10000». Devuelve false si la tarea no es de estados de cuenta.</summary>
    local procedure FindLine(AgentTask: Record "KFA Agent Task"; var Kind: Text; var StatementLine: Record "KFA Statement Line"): Boolean
    var
        Parts: List of [Text];
        Reference: Text;
        ImportEntryNo: Integer;
        LineNo: Integer;
    begin
        if AgentTask.Process <> AgentTask.Process::"Bank Statement" then
            exit(false);
        Reference := AgentTask."Source Reference";
        if StrLen(Reference) < 7 then
            exit(false);
        Kind := CopyStr(Reference, 1, 3);
        if not (Kind in [MatchKindTok, JournalKindTok]) then
            exit(false);
        Parts := CopyStr(Reference, 5).Split('/');
        if Parts.Count() <> 2 then
            exit(false);
        if not Evaluate(ImportEntryNo, Parts.Get(1)) or not Evaluate(LineNo, Parts.Get(2)) then
            exit(false);
        if not StatementLine.Get(ImportEntryNo, LineNo) then
            Error(LineMissingErr, LineNo div 10000, ImportEntryNo);
        exit(true);
    end;

    local procedure Source(Kind: Text; StatementLine: Record "KFA Statement Line"): Text
    begin
        exit(StrSubstNo(SourceTok, Kind, StatementLine."Import Entry No.", StatementLine."Line No."));
    end;

    local procedure Title(TitleTemplate: Text; StatementLine: Record "KFA Statement Line"): Text
    begin
        exit(StrSubstNo(TitleTemplate, StatementLine."Transaction Date", StatementLine.Description, Format(StatementLine.Amount, 0, AmountFormatTok)));
    end;
}

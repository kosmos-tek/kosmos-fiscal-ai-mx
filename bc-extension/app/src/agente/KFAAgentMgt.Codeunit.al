/// <summary>
/// Ciclo de vida de las tareas del agente (técnica parecida a los agentes de Business Central: línea de tiempo,
/// «necesita tu atención», confirmar y dar instrucciones), pero con candado contable, autonomía ganada y muestreo.
/// Cada módulo (bancos, CFDI, cuentas por pagar, cobranza…) se suscribe a OnExecuteTask y OnRevertTask.
/// </summary>
codeunit 50521 "KFA Agent Mgt"
{
    Permissions = tabledata "KFA Agent Task" = rim,
                  tabledata "KFA Agent Task Step" = ri;

    var
        NotWaitingErr: Label 'La tarea %1 no está esperando una decisión (está «%2»).', Comment = '%1 = tarea, %2 = estado';
        FeedbackRequiredErr: Label 'Escribe qué estaba mal. El asistente lo usa para no repetir el error.';
        NotSampleErr: Label 'La tarea %1 no está en el muestreo o ya se revisó.', Comment = '%1 = tarea';
        CreatedTok: Label 'El asistente creó la tarea (certeza %1 %).', Comment = '%1 = certeza';
        GuardOkTok: Label 'El candado contable no encontró problemas.';
        AutoTok: Label 'El asistente lo hizo solo dentro de sus límites.';
        SampleTok: Label 'Entró al muestreo semanal del contador.';
        ConfirmedTok: Label 'Confirmada sin cambios.';
        ManualTok: Label 'Confirmada. Este proceso todavía no aplica solo: aplícalo en Business Central.';
        CorrectedTok: Label 'Corregida: %1', Comment = '%1 = corrección';
        RejectedTok: Label 'Rechazada: %1', Comment = '%1 = motivo';
        InstructionTok: Label 'Instrucción: %1', Comment = '%1 = instrucción';
        SampleOkTok: Label 'Muestreo: correcta.';
        RevertedTok: Label 'Muestreo: incorrecta, se revierte. %1', Comment = '%1 = nota';
        RevertManualTok: Label 'Revierte el movimiento %1 en Business Central; este proceso todavía no lo revierte solo.', Comment = '%1 = documento';

    /// <summary>Crea la tarea con lo que propone la IA. Devuelve el número de tarea.</summary>
    procedure CreateTask(Process: Enum "KFA Agent Process"; Title: Text; SourceReference: Text; Amount: Decimal; Confidence: Decimal; Reasoning: Text; ProviderName: Text; ModelUsed: Text): Integer
    var
        AgentTask: Record "KFA Agent Task";
    begin
        AgentTask.Init();
        AgentTask."Entry No." := 0;
        AgentTask.Process := Process;
        AgentTask.Status := AgentTask.Status::New;
        AgentTask.Title := CopyStr(Title, 1, MaxStrLen(AgentTask.Title));
        AgentTask."Source Reference" := CopyStr(SourceReference, 1, MaxStrLen(AgentTask."Source Reference"));
        AgentTask.Amount := Amount;
        AgentTask."Confidence %" := Confidence;
        AgentTask.Reasoning := CopyStr(Reasoning, 1, MaxStrLen(AgentTask.Reasoning));
        AgentTask.Provider := CopyStr(ProviderName, 1, MaxStrLen(AgentTask.Provider));
        AgentTask.Model := CopyStr(ModelUsed, 1, MaxStrLen(AgentTask.Model));
        AgentTask."Created At" := CurrentDateTime();
        AgentTask."Created By" := CopyStr(UserId(), 1, MaxStrLen(AgentTask."Created By"));
        AgentTask.Insert(true);
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Action, StrSubstNo(CreatedTok, Confidence));
        exit(AgentTask."Entry No.");
    end;

    procedure AddStep(TaskEntryNo: Integer; Kind: Enum "KFA Step Kind"; Description: Text)
    var
        Step: Record "KFA Agent Task Step";
        LastStep: Record "KFA Agent Task Step";
    begin
        LastStep.SetRange("Task Entry No.", TaskEntryNo);
        Step.Init();
        Step."Task Entry No." := TaskEntryNo;
        Step."Step No." := 1;
        if LastStep.FindLast() then
            Step."Step No." := LastStep."Step No." + 1;
        Step.Kind := Kind;
        Step.Description := CopyStr(Description, 1, MaxStrLen(Step.Description));
        Step."Created At" := CurrentDateTime();
        Step."User ID" := CopyStr(UserId(), 1, MaxStrLen(Step."User ID"));
        Step.Insert();
    end;

    /// <summary>
    /// Decide el camino de la tarea: si el candado contable pasó, no hay duda y el proceso ya ganó su autonomía,
    /// devuelve true (el módulo la ejecuta y llama a MarkDoneAutomatically). Si no, queda «Necesita tu atención» con el
    /// motivo exacto.
    /// </summary>
    procedure Route(var AgentTask: Record "KFA Agent Task"; Problems: List of [Text]; DoubtReason: Text): Boolean
    var
        Autonomy: Codeunit "KFA Autonomy Mgt";
        PostingGuard: Codeunit "KFA Posting Guard";
        Problem: Text;
        Reason: Text;
    begin
        foreach Problem in Problems do
            AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Check, Problem);
        if Problems.Count() > 0 then
            exit(NeedsAttention(AgentTask, PostingGuard.JoinProblems(Problems)));
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Check, GuardOkTok);
        if DoubtReason <> '' then
            exit(NeedsAttention(AgentTask, DoubtReason));
        if not Autonomy.CanAutoExecute(AgentTask.Process, AgentTask.Amount, AgentTask."Confidence %", Reason) then begin
            // Todo está bien; sólo falta que el proceso se gane la autonomía: se puede confirmar en bloque.
            AgentTask."Ready To Confirm" := true;
            exit(NeedsAttention(AgentTask, Reason));
        end;
        AgentTask.Status := AgentTask.Status::Working;
        AgentTask.Modify();
        exit(true);
    end;

    /// <summary>El módulo no pudo terminar lo que el asistente iba a hacer solo: la tarea regresa a una persona con el motivo.</summary>
    procedure SendToPerson(var AgentTask: Record "KFA Agent Task"; Reason: Text)
    begin
        AgentTask."Ready To Confirm" := false;
        NeedsAttention(AgentTask, Reason);
    end;

    local procedure NeedsAttention(var AgentTask: Record "KFA Agent Task"; Reason: Text): Boolean
    begin
        AgentTask.Status := AgentTask.Status::"Needs Attention";
        AgentTask."Doubt Reason" := CopyStr(Reason, 1, MaxStrLen(AgentTask."Doubt Reason"));
        AgentTask.Modify();
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Attention, Reason);
        OnNeedsAttention(AgentTask);
        exit(false);
    end;

    procedure MarkDoneAutomatically(var AgentTask: Record "KFA Agent Task"; ResultReference: Text)
    var
        Autonomy: Codeunit "KFA Autonomy Mgt";
    begin
        AgentTask.Status := AgentTask.Status::"Done Automatically";
        AgentTask."Executed Automatically" := true;
        AgentTask."Result Reference" := CopyStr(ResultReference, 1, MaxStrLen(AgentTask."Result Reference"));
        AgentTask."In Sample" := Autonomy.ShouldSample(AgentTask.Process);
        AgentTask.Modify();
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Action, AutoTok);
        if AgentTask."In Sample" then
            AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Info, SampleTok);
    end;

    /// <summary>La persona confirma la propuesta tal cual. Cuenta como acierto del agente.</summary>
    procedure Confirm(var AgentTask: Record "KFA Agent Task")
    var
        Autonomy: Codeunit "KFA Autonomy Mgt";
        Audit: Codeunit "KFA Audit";
        Handled: Boolean;
    begin
        CheckWaiting(AgentTask);
        OnExecuteTask(AgentTask, Handled);
        Decide(AgentTask, AgentTask.Status::Done, Enum::"KFA Task Outcome"::Confirmed, '');
        if Handled then
            AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Human, ConfirmedTok)
        else
            AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Human, ManualTok);
        Autonomy.RecordOutcome(AgentTask.Process, Enum::"KFA Task Outcome"::Confirmed);
        Audit.Log('TAREA_CONFIRMADA', AgentTask.TableCaption(), Format(AgentTask."Entry No."), AgentTask.Title);
    end;

    /// <summary>
    /// Confirma de una vez las tareas seleccionadas que están listas (pasaron el candado y la IA no duda). Las demás se
    /// saltan para revisarlas una por una. Cada confirmación se guarda por separado: si una falla, las anteriores quedan.
    /// </summary>
    procedure ConfirmReady(var AgentTask: Record "KFA Agent Task"; var Confirmed: Integer; var Skipped: Integer)
    var
        Task: Record "KFA Agent Task";
    begin
        if AgentTask.FindSet() then
            repeat
                Task.Get(AgentTask."Entry No.");
                if Task."Ready To Confirm" and (Task.Status = Task.Status::"Needs Attention") then begin
                    Confirm(Task);
                    Commit();
                    Confirmed += 1;
                end else
                    Skipped += 1;
            until AgentTask.Next() = 0;
    end;

    /// <summary>La persona corrige (y aplica a mano o con la propuesta corregida). Reinicia la racha.</summary>
    procedure Correct(var AgentTask: Record "KFA Agent Task"; Correction: Text)
    var
        Autonomy: Codeunit "KFA Autonomy Mgt";
        Audit: Codeunit "KFA Audit";
    begin
        CheckWaiting(AgentTask);
        if Correction.Trim() = '' then
            Error(FeedbackRequiredErr);
        Decide(AgentTask, AgentTask.Status::Done, Enum::"KFA Task Outcome"::Corrected, Correction);
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Human, StrSubstNo(CorrectedTok, Correction));
        Autonomy.RecordOutcome(AgentTask.Process, Enum::"KFA Task Outcome"::Corrected);
        Audit.Log('TAREA_CORREGIDA', AgentTask.TableCaption(), Format(AgentTask."Entry No."), Correction);
    end;

    procedure Reject(var AgentTask: Record "KFA Agent Task"; RejectReason: Text)
    var
        Autonomy: Codeunit "KFA Autonomy Mgt";
        Audit: Codeunit "KFA Audit";
    begin
        CheckWaiting(AgentTask);
        if RejectReason.Trim() = '' then
            Error(FeedbackRequiredErr);
        Decide(AgentTask, AgentTask.Status::Rejected, Enum::"KFA Task Outcome"::Rejected, RejectReason);
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Human, StrSubstNo(RejectedTok, RejectReason));
        Autonomy.RecordOutcome(AgentTask.Process, Enum::"KFA Task Outcome"::Rejected);
        Audit.Log('TAREA_RECHAZADA', AgentTask.TableCaption(), Format(AgentTask."Entry No."), RejectReason);
    end;

    /// <summary>
    /// Cierra una tarea que ya no aplica porque alguien resolvió el asunto por otro camino (por ejemplo, registró el cobro a
    /// mano). No cuenta como acierto ni como error del asistente.
    /// </summary>
    procedure Stop(var AgentTask: Record "KFA Agent Task"; Reason: Text)
    var
        Audit: Codeunit "KFA Audit";
    begin
        CheckWaiting(AgentTask);
        AgentTask."Ready To Confirm" := false;
        AgentTask.Status := AgentTask.Status::Stopped;
        AgentTask.Feedback := CopyStr(Reason, 1, MaxStrLen(AgentTask.Feedback));
        AgentTask.Modify();
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Info, Reason);
        Audit.Log('TAREA_DETENIDA', AgentTask.TableCaption(), Format(AgentTask."Entry No."), Reason);
    end;

    /// <summary>La persona le da una instrucción al agente para que siga (p. ej. «el proveedor es el 30012»).</summary>
    procedure GiveInstruction(var AgentTask: Record "KFA Agent Task"; Instruction: Text)
    begin
        CheckWaiting(AgentTask);
        if Instruction.Trim() = '' then
            Error(FeedbackRequiredErr);
        AgentTask.Feedback := CopyStr(Instruction, 1, MaxStrLen(AgentTask.Feedback));
        AgentTask.Status := AgentTask.Status::Working;
        AgentTask.Modify();
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Instruction, StrSubstNo(InstructionTok, Instruction));
        OnInstructionGiven(AgentTask, Instruction);
    end;

    /// <summary>Muestreo del contador sobre lo que el agente hizo solo. Un error revierte y quita la autonomía.</summary>
    procedure ReviewSample(var AgentTask: Record "KFA Agent Task"; IsCorrect: Boolean; Note: Text)
    var
        Autonomy: Codeunit "KFA Autonomy Mgt";
        Audit: Codeunit "KFA Audit";
        Handled: Boolean;
    begin
        if not AgentTask."In Sample" or AgentTask."Sample Reviewed" then
            Error(NotSampleErr, AgentTask."Entry No.");
        if not IsCorrect and (Note.Trim() = '') then
            Error(FeedbackRequiredErr);
        AgentTask."Sample Reviewed" := true;
        AgentTask."Decided By" := CopyStr(UserId(), 1, MaxStrLen(AgentTask."Decided By"));
        AgentTask."Decided At" := CurrentDateTime();
        if IsCorrect then begin
            AgentTask.Outcome := AgentTask.Outcome::"Sample OK";
            AgentTask.Modify();
            AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Human, SampleOkTok);
            exit;
        end;
        AgentTask.Outcome := AgentTask.Outcome::Reverted;
        AgentTask.Feedback := CopyStr(Note, 1, MaxStrLen(AgentTask.Feedback));
        AgentTask.Modify();
        AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Human, StrSubstNo(RevertedTok, Note));
        OnRevertTask(AgentTask, Handled);
        if not Handled then
            AddStep(AgentTask."Entry No.", Enum::"KFA Step Kind"::Attention, StrSubstNo(RevertManualTok, AgentTask."Result Reference"));
        Autonomy.RecordOutcome(AgentTask.Process, Enum::"KFA Task Outcome"::Reverted);
        Audit.Log('TAREA_REVERTIDA', AgentTask.TableCaption(), Format(AgentTask."Entry No."), Note);
    end;

    local procedure CheckWaiting(AgentTask: Record "KFA Agent Task")
    begin
        if not (AgentTask.Status in [AgentTask.Status::"Needs Attention", AgentTask.Status::"Waiting Approval"]) then
            Error(NotWaitingErr, AgentTask."Entry No.", AgentTask.Status);
    end;

    local procedure Decide(var AgentTask: Record "KFA Agent Task"; NewStatus: Enum "KFA Agent Task Status"; Outcome: Enum "KFA Task Outcome"; Feedback: Text)
    begin
        AgentTask."Ready To Confirm" := false;
        AgentTask.Status := NewStatus;
        AgentTask.Outcome := Outcome;
        AgentTask.Feedback := CopyStr(Feedback, 1, MaxStrLen(AgentTask.Feedback));
        AgentTask."Decided By" := CopyStr(UserId(), 1, MaxStrLen(AgentTask."Decided By"));
        AgentTask."Decided At" := CurrentDateTime();
        AgentTask.Modify();
    end;

    /// <summary>El módulo dueño del proceso aplica la propuesta confirmada.</summary>
    [IntegrationEvent(false, false)]
    local procedure OnExecuteTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    begin
    end;

    /// <summary>El módulo dueño del proceso revierte lo que el agente hizo solo.</summary>
    [IntegrationEvent(false, false)]
    local procedure OnRevertTask(var AgentTask: Record "KFA Agent Task"; var Handled: Boolean)
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnInstructionGiven(var AgentTask: Record "KFA Agent Task"; Instruction: Text)
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnNeedsAttention(var AgentTask: Record "KFA Agent Task")
    begin
    end;
}

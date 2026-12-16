/// <summary>Bandeja KOSMOS AI (motor del asistente): sólo excepciones. Confirma, corrige, rechaza o dale una instrucción para que siga.</summary>
page 50512 "KFA Agent Tasks"
{
    Caption = 'Bandeja KOSMOS AI';
    PageType = List;
    SourceTable = "KFA Agent Task";
    SourceTableView = sorting("Entry No.") order(descending);
    ApplicationArea = All;
    UsageCategory = Tasks;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Tasks)
            {
                field(EntryNo; Rec."Entry No.") { ToolTip = 'Número de tarea.'; }
                field(Process; Rec.Process) { ToolTip = 'Proceso del asistente.'; }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Estado de la tarea.';
                    StyleExpr = StatusStyle;
                }
                field(Title; Rec.Title) { ToolTip = 'Qué propone el asistente.'; }
                field(Amount; Rec.Amount) { ToolTip = 'Importe involucrado.'; }
                field(Confidence; Rec."Confidence %") { ToolTip = 'Qué tan seguro está el asistente.'; }
                field(ReadyToConfirm; Rec."Ready To Confirm") { ToolTip = 'Pasó el candado contable y la IA no tiene dudas. Sólo espera porque el proceso todavía está aprendiendo; se puede confirmar en bloque.'; }
                field(DoubtReason; Rec."Doubt Reason") { ToolTip = 'Por qué necesita a una persona.'; }
                field(Reasoning; Rec.Reasoning) { ToolTip = 'Por qué lo propone, en español.'; }
                field(SourceReference; Rec."Source Reference") { ToolTip = 'Documento de origen.'; }
                field(ResultReference; Rec."Result Reference") { ToolTip = 'Documento que resultó.'; }
                field(Outcome; Rec.Outcome) { ToolTip = 'Cómo terminó.'; }
                field(InSample; Rec."In Sample") { ToolTip = 'Lo hizo solo y entró al muestreo del contador.'; }
                field(Model; Rec.Model) { ToolTip = 'Modelo de IA que lo propuso.'; }
                field(CreatedAt; Rec."Created At") { ToolTip = 'Cuándo se creó.'; }
                field(DecidedBy; Rec."Decided By") { ToolTip = 'Quién decidió.'; }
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
            action(ConfirmTask)
            {
                Caption = 'Confirmar';
                ToolTip = 'La propuesta es correcta tal cual. Cuenta como acierto del asistente.';
                Image = Approve;
                Enabled = IsWaiting;

                trigger OnAction()
                var
                    AgentMgt: Codeunit "KFA Agent Mgt";
                begin
                    AgentMgt.Confirm(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(ConfirmSelected)
            {
                Caption = 'Confirmar las listas seleccionadas';
                ToolTip = 'Confirma de una vez las tareas seleccionadas que pasaron el candado contable y en las que la IA no duda. Las demás se quedan para revisarlas una por una. Cada una cuenta como acierto.';
                Image = ApprovalSetup;

                trigger OnAction()
                var
                    Task: Record "KFA Agent Task";
                    AgentMgt: Codeunit "KFA Agent Mgt";
                    Confirmed: Integer;
                    Skipped: Integer;
                begin
                    CurrPage.SetSelectionFilter(Task);
                    AgentMgt.ConfirmReady(Task, Confirmed, Skipped);
                    Message(BulkDoneMsg, Confirmed, Skipped);
                    CurrPage.Update(false);
                end;
            }
            action(CorrectTask)
            {
                Caption = 'Corregir';
                ToolTip = 'Escribe qué estaba mal. El asistente regresa a aprender en este proceso.';
                Image = EditLines;
                Enabled = IsWaiting;

                trigger OnAction()
                var
                    AgentMgt: Codeunit "KFA Agent Mgt";
                begin
                    AgentMgt.Correct(Rec, AskText(CorrectionLbl));
                    CurrPage.Update(false);
                end;
            }
            action(RejectTask)
            {
                Caption = 'Rechazar';
                ToolTip = 'No aplica. Escribe el motivo.';
                Image = Reject;
                Enabled = IsWaiting;

                trigger OnAction()
                var
                    AgentMgt: Codeunit "KFA Agent Mgt";
                begin
                    AgentMgt.Reject(Rec, AskText(RejectLbl));
                    CurrPage.Update(false);
                end;
            }
            action(Instruct)
            {
                Caption = 'Dar instrucción';
                ToolTip = 'Dile al asistente qué hacer para que siga, por ejemplo «el proveedor correcto es el 30012».';
                Image = Comment;
                Enabled = IsWaiting;

                trigger OnAction()
                var
                    AgentMgt: Codeunit "KFA Agent Mgt";
                begin
                    AgentMgt.GiveInstruction(Rec, AskText(InstructionLbl));
                    CurrPage.Update(false);
                end;
            }
            action(SampleOk)
            {
                Caption = 'Muestreo: correcta';
                ToolTip = 'Revisaste lo que el asistente hizo solo y está bien.';
                Image = Completed;
                Enabled = IsSample;

                trigger OnAction()
                var
                    AgentMgt: Codeunit "KFA Agent Mgt";
                begin
                    AgentMgt.ReviewSample(Rec, true, '');
                    CurrPage.Update(false);
                end;
            }
            action(SampleWrong)
            {
                Caption = 'Muestreo: incorrecta';
                ToolTip = 'Lo que el asistente hizo solo está mal: se revierte y el proceso regresa a aprendizaje.';
                Image = Undo;
                Enabled = IsSample;

                trigger OnAction()
                var
                    AgentMgt: Codeunit "KFA Agent Mgt";
                begin
                    AgentMgt.ReviewSample(Rec, false, AskText(CorrectionLbl));
                    CurrPage.Update(false);
                end;
            }
        }
        area(Navigation)
        {
            action(Steps)
            {
                Caption = 'Línea de tiempo';
                ToolTip = 'Qué hizo el asistente paso a paso, qué validó y quién decidió.';
                Image = History;
                RunObject = page "KFA Agent Task Steps";
                RunPageLink = "Task Entry No." = field("Entry No.");
            }
        }
        area(Promoted)
        {
            actionref(Confirm_Promoted; ConfirmTask) { }
            actionref(ConfirmSelected_Promoted; ConfirmSelected) { }
            actionref(Correct_Promoted; CorrectTask) { }
            actionref(Reject_Promoted; RejectTask) { }
            actionref(Instruct_Promoted; Instruct) { }
            actionref(Steps_Promoted; Steps) { }
        }
    }

    views
    {
        view(NeedsAttention)
        {
            Caption = 'Necesitan tu atención';
            Filters = where(Status = filter("Needs Attention" | "Waiting Approval"));
        }
        view(Ready)
        {
            Caption = 'Listas para confirmar';
            Filters = where(Status = const("Needs Attention"), "Ready To Confirm" = const(true));
        }
        view(Sample)
        {
            Caption = 'Muestreo pendiente';
            Filters = where("In Sample" = const(true), "Sample Reviewed" = const(false));
        }
        view(Automatic)
        {
            Caption = 'Hechas por el asistente';
            Filters = where("Executed Automatically" = const(true));
        }
    }

    trigger OnAfterGetRecord()
    begin
        StatusStyle := Rec.StatusStyle();
        IsWaiting := Rec.Status in [Rec.Status::"Needs Attention", Rec.Status::"Waiting Approval"];
        IsSample := Rec."In Sample" and not Rec."Sample Reviewed";
    end;

    var
        StatusStyle: Text;
        IsWaiting: Boolean;
        IsSample: Boolean;
        CorrectionLbl: Label '¿Qué estaba mal?';
        RejectLbl: Label '¿Por qué la rechazas?';
        BulkDoneMsg: Label 'Confirmadas: %1. Se quedaron para revisar una por una: %2.', Comment = '%1 = confirmadas, %2 = saltadas';
        InstructionLbl: Label '¿Qué debe hacer el asistente?';
        TaskContextTok: Label 'Tarea %1', Comment = '%1 = número';

    local procedure AskText(Question: Text): Text
    var
        TextDialog: Page "KFA Text Dialog";
    begin
        TextDialog.SetQuestion(Question);
        if TextDialog.RunModal() <> Action::OK then
            Error('');
        exit(TextDialog.GetAnswer());
    end;

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
    end;

    trigger OnAfterGetCurrRecord()
    begin
        CurrPage.Kosmo.Page.SetContext(CurrPage.Caption(), StrSubstNo(TaskContextTok, Rec."Entry No."));
    end;

}

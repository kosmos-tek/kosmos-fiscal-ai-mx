/// <summary>Bandeja del agente: sólo excepciones. Confirma, corrige, rechaza o dale una instrucción para que siga.</summary>
page 50512 "KFA Agent Tasks"
{
    Caption = 'Bandeja del agente';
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
                field(Process; Rec.Process) { ToolTip = 'Proceso del agente.'; }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Estado de la tarea.';
                    StyleExpr = StatusStyle;
                }
                field(Title; Rec.Title) { ToolTip = 'Qué propone el agente.'; }
                field(Amount; Rec.Amount) { ToolTip = 'Importe involucrado.'; }
                field(Confidence; Rec."Confidence %") { ToolTip = 'Qué tan seguro está el agente.'; }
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
    }

    actions
    {
        area(Processing)
        {
            action(ConfirmTask)
            {
                Caption = 'Confirmar';
                ToolTip = 'La propuesta es correcta tal cual. Cuenta como acierto del agente.';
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
            action(CorrectTask)
            {
                Caption = 'Corregir';
                ToolTip = 'Escribe qué estaba mal. El agente regresa a aprender en este proceso.';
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
                ToolTip = 'Dile al agente qué hacer para que siga, por ejemplo «el proveedor correcto es el 30012».';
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
                ToolTip = 'Revisaste lo que el agente hizo solo y está bien.';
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
                ToolTip = 'Lo que el agente hizo solo está mal: se revierte y el proceso regresa a aprendizaje.';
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
                ToolTip = 'Qué hizo el agente paso a paso, qué validó y quién decidió.';
                Image = History;
                RunObject = page "KFA Agent Task Steps";
                RunPageLink = "Task Entry No." = field("Entry No.");
            }
        }
        area(Promoted)
        {
            actionref(Confirm_Promoted; ConfirmTask) { }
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
        view(Sample)
        {
            Caption = 'Muestreo pendiente';
            Filters = where("In Sample" = const(true), "Sample Reviewed" = const(false));
        }
        view(Automatic)
        {
            Caption = 'Hechas por el agente';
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
        InstructionLbl: Label '¿Qué debe hacer el agente?';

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
}

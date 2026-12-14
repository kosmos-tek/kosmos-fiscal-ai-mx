/// <summary>Autonomía ganada por proceso. El administrador fija límites; la autonomía la gana el agente con aciertos.</summary>
page 50514 "KFA Autonomy"
{
    Caption = 'Autonomía del asistente';
    PageType = List;
    SourceTable = "KFA Autonomy";
    ApplicationArea = All;
    UsageCategory = Administration;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Processes)
            {
                field(Process; Rec.Process)
                {
                    ToolTip = 'Proceso.';
                    Editable = false;
                }
                field(Mode; Rec.Mode)
                {
                    ToolTip = 'Apagado, aprendiendo o automático. Sólo puedes apagarlo o regresarlo a aprendizaje; el automático se gana con aciertos.';

                    trigger OnValidate()
                    begin
                        if (Rec.Mode = Rec.Mode::Autonomous) and (xRec.Mode <> Rec.Mode::Autonomous) and
                           (Rec."Current Streak" < Rec."Required Streak")
                        then
                            Error(EarnItErr, Rec."Current Streak", Rec."Required Streak");
                    end;
                }
                field(CurrentStreak; Rec."Current Streak") { ToolTip = 'Aciertos seguidos sin corrección.'; }
                field(RequiredStreak; Rec."Required Streak") { ToolTip = 'Aciertos seguidos para que lo haga solo.'; }
                field(Accuracy; Rec.AccuracyPct())
                {
                    Caption = 'Aciertos (%)';
                    ToolTip = 'Porcentaje de propuestas confirmadas sin cambios.';
                }
                field(TotalProposals; Rec."Total Proposals") { ToolTip = 'Propuestas decididas por personas.'; }
                field(MaxAutoAmount; Rec."Max Auto Amount") { ToolTip = 'Arriba de este importe siempre decide una persona. 0 = sin límite.'; }
                field(SamplePct; Rec."Sample %") { ToolTip = 'Porcentaje de lo automático que revisa el contador.'; }
                field(AllowAutoGraduation; Rec."Allow Auto Graduation") { ToolTip = 'Si está apagado, el asistente nunca pasa solo a automático.'; }
                field(AIFingerprint; Rec."AI Fingerprint") { ToolTip = 'IA con la que se ganó la autonomía. Si cambias de IA, vuelve a aprender.'; }
                field(LastChangeReason; Rec."Last Change Reason") { ToolTip = 'Motivo del último cambio.'; }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(BackToLearning)
            {
                Caption = 'Regresar a aprendizaje';
                ToolTip = 'El asistente vuelve a pedir confirmación de todo en este proceso.';
                Image = Undo;

                trigger OnAction()
                var
                    AutonomyMgt: Codeunit "KFA Autonomy Mgt";
                begin
                    AutonomyMgt.Demote(Rec.Process, ManualLbl);
                    CurrPage.Update(false);
                end;
            }
        }
    }

    var
        EarnItErr: Label 'La autonomía se gana: lleva %1 de %2 aciertos seguidos. Baja el número requerido si confías en el proceso.', Comment = '%1 = racha, %2 = requerida';
        ManualLbl: Label 'decisión del administrador';

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
    end;
}

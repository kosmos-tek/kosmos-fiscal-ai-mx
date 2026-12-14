/// <summary>
/// Autonomía ganada. El agente nunca empieza en automático: aprende de las confirmaciones de las personas y se
/// regresa solo a «Aprendiendo» con cualquier error, corrección o cambio de IA.
/// </summary>
codeunit 50520 "KFA Autonomy Mgt"
{
    Permissions = tabledata "KFA Autonomy" = rim;

    var
        OffTok: Label 'El proceso está apagado.';
        LearningTok: Label 'El asistente está aprendiendo este proceso (%1 de %2 aciertos seguidos). Confirma o corrige para que aprenda.', Comment = '%1 = racha, %2 = requerida';
        AmountTok: Label 'El importe %1 supera el máximo para hacerlo solo (%2).', Comment = '%1 = importe, %2 = máximo';
        ConfidenceTok: Label 'La certeza (%1 %) es menor a la requerida (%2 %).', Comment = '%1 = certeza, %2 = umbral';
        AIChangedTok: Label 'Cambió la IA (%1 → %2): el asistente vuelve a aprender con la nueva.', Comment = '%1 = anterior, %2 = nueva';
        GraduatedTok: Label '%1 aciertos seguidos: el asistente ya lo hace solo dentro de los límites.', Comment = '%1 = racha';
        DemotedTok: Label 'Regresa a aprendizaje: %1', Comment = '%1 = motivo';
        FingerprintTok: Label '%1|%2', Locked = true;

    procedure GetOrCreate(Process: Enum "KFA Agent Process"; var Autonomy: Record "KFA Autonomy")
    begin
        if Autonomy.Get(Process) then
            exit;
        Autonomy.Init();
        Autonomy.Process := Process;
        Autonomy."AI Fingerprint" := CurrentFingerprint();
        Autonomy.Insert();
    end;

    /// <summary>¿Puede el agente ejecutar solo? Si no, Reason dice por qué (para mostrarlo a la persona).</summary>
    procedure CanAutoExecute(Process: Enum "KFA Agent Process"; Amount: Decimal; Confidence: Decimal; var Reason: Text): Boolean
    var
        Autonomy: Record "KFA Autonomy";
        Setup: Record "KFA Setup";
    begin
        GetOrCreate(Process, Autonomy);
        CheckFingerprint(Autonomy);
        case Autonomy.Mode of
            Autonomy.Mode::Off:
                begin
                    Reason := OffTok;
                    exit(false);
                end;
            Autonomy.Mode::Learning:
                begin
                    Reason := StrSubstNo(LearningTok, Autonomy."Current Streak", Autonomy."Required Streak");
                    exit(false);
                end;
        end;
        if (Autonomy."Max Auto Amount" > 0) and (Abs(Amount) > Autonomy."Max Auto Amount") then begin
            Reason := StrSubstNo(AmountTok, Format(Abs(Amount), 0, '<Precision,2:2><Standard Format,0>'), Format(Autonomy."Max Auto Amount", 0, '<Precision,2:2><Standard Format,0>'));
            exit(false);
        end;
        Setup.GetRecordOnce();
        if Confidence < Setup."Auto Match Threshold %" then begin
            Reason := StrSubstNo(ConfidenceTok, Confidence, Setup."Auto Match Threshold %");
            exit(false);
        end;
        exit(true);
    end;

    procedure IsEnabled(Process: Enum "KFA Agent Process"): Boolean
    var
        Autonomy: Record "KFA Autonomy";
    begin
        GetOrCreate(Process, Autonomy);
        exit(Autonomy.Mode <> Autonomy.Mode::Off);
    end;

    /// <summary>Registra el resultado de una propuesta decidida por una persona.</summary>
    procedure RecordOutcome(Process: Enum "KFA Agent Process"; Outcome: Enum "KFA Task Outcome")
    var
        Autonomy: Record "KFA Autonomy";
        Audit: Codeunit "KFA Audit";
    begin
        GetOrCreate(Process, Autonomy);
        case Outcome of
            Outcome::Confirmed:
                begin
                    Autonomy."Total Proposals" += 1;
                    Autonomy."Current Streak" += 1;
                    if (Autonomy.Mode = Autonomy.Mode::Learning) and Autonomy."Allow Auto Graduation" and
                       (Autonomy."Current Streak" >= Autonomy."Required Streak")
                    then begin
                        Autonomy.Mode := Autonomy.Mode::Autonomous;
                        Autonomy."AI Fingerprint" := CurrentFingerprint();
                        SetChange(Autonomy, StrSubstNo(GraduatedTok, Autonomy."Current Streak"));
                        Audit.Log('AUTONOMIA_GANADA', Autonomy.TableCaption(), Format(Process), Autonomy."Last Change Reason");
                    end;
                    Autonomy.Modify();
                end;
            Outcome::Corrected, Outcome::Rejected:
                begin
                    Autonomy."Total Proposals" += 1;
                    Autonomy."Total Corrected" += 1;
                    Autonomy.Modify();
                    Demote(Process, Format(Outcome));
                end;
            Outcome::Reverted:
                begin
                    Autonomy."Total Corrected" += 1;
                    Autonomy.Modify();
                    Demote(Process, Format(Outcome));
                end;
        end;
    end;

    /// <summary>Regresa el proceso a «Aprendiendo» y reinicia la racha.</summary>
    procedure Demote(Process: Enum "KFA Agent Process"; Reason: Text)
    var
        Autonomy: Record "KFA Autonomy";
        Audit: Codeunit "KFA Audit";
        WasAutonomous: Boolean;
    begin
        GetOrCreate(Process, Autonomy);
        WasAutonomous := Autonomy.Mode = Autonomy.Mode::Autonomous;
        Autonomy."Current Streak" := 0;
        if WasAutonomous then
            Autonomy.Mode := Autonomy.Mode::Learning;
        SetChange(Autonomy, StrSubstNo(DemotedTok, Reason));
        Autonomy.Modify();
        if WasAutonomous then
            Audit.Log('AUTONOMIA_PERDIDA', Autonomy.TableCaption(), Format(Process), Autonomy."Last Change Reason");
    end;

    /// <summary>¿Esta tarea automática entra al muestreo del contador?</summary>
    procedure ShouldSample(Process: Enum "KFA Agent Process"): Boolean
    var
        Autonomy: Record "KFA Autonomy";
    begin
        GetOrCreate(Process, Autonomy);
        if Autonomy."Sample %" <= 0 then
            exit(false);
        exit(Random(1000) <= Round(Autonomy."Sample %" * 10, 1));
    end;

    procedure CurrentFingerprint(): Text[150]
    var
        Setup: Record "KFA Setup";
    begin
        Setup.GetRecordOnce();
        exit(CopyStr(StrSubstNo(FingerprintTok, Format(Setup."AI Provider"), Setup."Suggestion Model"), 1, 150));
    end;

    local procedure CheckFingerprint(var Autonomy: Record "KFA Autonomy")
    var
        Audit: Codeunit "KFA Audit";
        Current: Text[150];
    begin
        Current := CurrentFingerprint();
        if Autonomy."AI Fingerprint" = Current then
            exit;
        if Autonomy.Mode = Autonomy.Mode::Autonomous then begin
            Autonomy.Mode := Autonomy.Mode::Learning;
            Autonomy."Current Streak" := 0;
            SetChange(Autonomy, StrSubstNo(AIChangedTok, Autonomy."AI Fingerprint", Current));
            Audit.Log('AUTONOMIA_PERDIDA', Autonomy.TableCaption(), Format(Autonomy.Process), Autonomy."Last Change Reason");
        end;
        Autonomy."AI Fingerprint" := Current;
        Autonomy.Modify();
    end;

    local procedure SetChange(var Autonomy: Record "KFA Autonomy"; Reason: Text)
    begin
        Autonomy."Last Change At" := CurrentDateTime();
        Autonomy."Last Change Reason" := CopyStr(Reason, 1, MaxStrLen(Autonomy."Last Change Reason"));
    end;
}

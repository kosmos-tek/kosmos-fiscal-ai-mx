/// <summary>Autonomía ganada: empieza aprendiendo, se gana con aciertos y se pierde con un error o un cambio de IA.</summary>
codeunit 50601 "KFA Autonomy Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        AutonomyMgt: Codeunit "KFA Autonomy Mgt";

    [Test]
    procedure EveryProcessStartsLearning()
    var
        Reason: Text;
    begin
        Initialize();
        Assert.IsFalse(AutonomyMgt.CanAutoExecute(Enum::"KFA Agent Process"::"Bank Statement", 100, 99, Reason), 'Nada empieza en automático.');
        Assert.IsTrue(Reason.Contains('aprendiendo'), Reason);
    end;

    [Test]
    procedure StreakEarnsAutonomy()
    var
        Autonomy: Record "KFA Autonomy";
        Reason: Text;
        i: Integer;
    begin
        Initialize();
        PrepareProcess(Autonomy, 20, true);
        for i := 1 to 19 do
            AutonomyMgt.RecordOutcome(Autonomy.Process, Enum::"KFA Task Outcome"::Confirmed);
        Autonomy.Get(Autonomy.Process);
        Assert.AreEqual(Autonomy.Mode::Learning, Autonomy.Mode, 'Con 19 de 20 aciertos sigue aprendiendo.');
        AutonomyMgt.RecordOutcome(Autonomy.Process, Enum::"KFA Task Outcome"::Confirmed);
        Autonomy.Get(Autonomy.Process);
        Assert.AreEqual(Autonomy.Mode::Autonomous, Autonomy.Mode, 'Con 20 aciertos seguidos se gana la autonomía.');
        Assert.IsTrue(AutonomyMgt.CanAutoExecute(Autonomy.Process, 100, 99, Reason), Reason);
    end;

    [Test]
    procedure CorrectionTakesAutonomyAway()
    var
        Autonomy: Record "KFA Autonomy";
    begin
        Initialize();
        PrepareProcess(Autonomy, 20, true);
        Autonomy.Mode := Autonomy.Mode::Autonomous;
        Autonomy."Current Streak" := 50;
        Autonomy.Modify();
        AutonomyMgt.RecordOutcome(Autonomy.Process, Enum::"KFA Task Outcome"::Corrected);
        Autonomy.Get(Autonomy.Process);
        Assert.AreEqual(Autonomy.Mode::Learning, Autonomy.Mode, 'Una corrección regresa a aprendizaje.');
        Assert.AreEqual(0, Autonomy."Current Streak", 'La racha se reinicia.');
    end;

    [Test]
    procedure SensitiveProcessesNeverGraduateAlone()
    var
        Autonomy: Record "KFA Autonomy";
        i: Integer;
    begin
        Initialize();
        PrepareProcess(Autonomy, 20, false);
        for i := 1 to 40 do
            AutonomyMgt.RecordOutcome(Autonomy.Process, Enum::"KFA Task Outcome"::Confirmed);
        Autonomy.Get(Autonomy.Process);
        Assert.AreEqual(Autonomy.Mode::Learning, Autonomy.Mode, 'Sin graduación automática nunca pasa solo a automático.');
    end;

    [Test]
    procedure AmountAboveLimitNeedsAPerson()
    var
        Autonomy: Record "KFA Autonomy";
        Reason: Text;
    begin
        Initialize();
        PrepareProcess(Autonomy, 20, true);
        Autonomy.Mode := Autonomy.Mode::Autonomous;
        Autonomy."Max Auto Amount" := 5000;
        Autonomy.Modify();
        Assert.IsFalse(AutonomyMgt.CanAutoExecute(Autonomy.Process, 5000.01, 99, Reason), 'Arriba del tope lo decide una persona.');
        Assert.IsTrue(AutonomyMgt.CanAutoExecute(Autonomy.Process, 5000, 99, Reason), Reason);
    end;

    [Test]
    procedure LowConfidenceNeedsAPerson()
    var
        Autonomy: Record "KFA Autonomy";
        Reason: Text;
    begin
        Initialize();
        PrepareProcess(Autonomy, 20, true);
        Autonomy.Mode := Autonomy.Mode::Autonomous;
        Autonomy.Modify();
        Assert.IsFalse(AutonomyMgt.CanAutoExecute(Autonomy.Process, 10, 60, Reason), 'Con poca certeza no lo hace solo.');
    end;

    [Test]
    procedure ChangingTheAIStartsLearningAgain()
    var
        Autonomy: Record "KFA Autonomy";
        Reason: Text;
    begin
        Initialize();
        PrepareProcess(Autonomy, 20, true);
        Autonomy.Mode := Autonomy.Mode::Autonomous;
        Autonomy."AI Fingerprint" := 'Otra IA|otro-modelo';
        Autonomy.Modify();
        Assert.IsFalse(AutonomyMgt.CanAutoExecute(Autonomy.Process, 10, 99, Reason), 'Con otra IA vuelve a aprender.');
        Autonomy.Get(Autonomy.Process);
        Assert.AreEqual(Autonomy.Mode::Learning, Autonomy.Mode, 'El cambio de IA quita la autonomía.');
    end;

    local procedure Initialize()
    var
        Autonomy: Record "KFA Autonomy";
    begin
        Autonomy.DeleteAll();
    end;

    local procedure PrepareProcess(var Autonomy: Record "KFA Autonomy"; RequiredStreak: Integer; AutoGraduation: Boolean)
    begin
        AutonomyMgt.GetOrCreate(Enum::"KFA Agent Process"::Purchasing, Autonomy);
        Autonomy."Required Streak" := RequiredStreak;
        Autonomy."Allow Auto Graduation" := AutoGraduation;
        Autonomy."Max Auto Amount" := 0;
        Autonomy.Modify();
    end;
}

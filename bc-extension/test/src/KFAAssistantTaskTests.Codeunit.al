/// <summary>Bandeja KOSMOS AI: a dónde va cada propuesta, confirmación en bloque, muestreo y evidencia.</summary>
codeunit 50602 "KFA Assistant Task Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        AgentMgt: Codeunit "KFA Agent Mgt";

    [Test]
    procedure GuardProblemsGoToAPersonAndAreNotReady()
    var
        Task: Record "KFA Agent Task";
        Problems: List of [Text];
    begin
        Initialize();
        NewTask(Task);
        Problems.Add('El asiento no cuadra.');
        Assert.IsFalse(AgentMgt.Route(Task, Problems, ''), 'Con problemas no se ejecuta.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Va a «Necesita tu atención».');
        Assert.IsFalse(Task."Ready To Confirm", 'Con problemas no se confirma en bloque.');
        Assert.IsTrue(Task."Doubt Reason".Contains('no cuadra'), Task."Doubt Reason");
    end;

    [Test]
    procedure LearningTasksAreReadyToConfirm()
    var
        Task: Record "KFA Agent Task";
        Problems: List of [Text];
    begin
        Initialize();
        NewTask(Task);
        Assert.IsFalse(AgentMgt.Route(Task, Problems, ''), 'Mientras aprende, una persona confirma.');
        Assert.IsTrue(Task."Ready To Confirm", 'Sin problemas ni dudas queda lista para confirmar en bloque.');
    end;

    [Test]
    procedure AIDoubtIsNotReadyToConfirm()
    var
        Task: Record "KFA Agent Task";
        Problems: List of [Text];
    begin
        Initialize();
        NewTask(Task);
        AgentMgt.Route(Task, Problems, 'Hay dos facturas con el mismo importe.');
        Assert.IsFalse(Task."Ready To Confirm", 'Si la IA duda, se revisa una por una.');
    end;

    [Test]
    [CommitBehavior(CommitBehavior::Ignore)]
    procedure BulkConfirmOnlyConfirmsReadyTasks()
    var
        Task: Record "KFA Agent Task";
        Doubtful: Record "KFA Agent Task";
        Selection: Record "KFA Agent Task";
        Autonomy: Record "KFA Autonomy";
        Problems: List of [Text];
        Confirmed: Integer;
        Skipped: Integer;
    begin
        Initialize();
        NewTask(Task);
        AgentMgt.Route(Task, Problems, '');
        NewTask(Doubtful);
        AgentMgt.Route(Doubtful, Problems, 'Falta el RFC.');
        AgentMgt.ConfirmReady(Selection, Confirmed, Skipped);
        Assert.AreEqual(1, Confirmed, 'Sólo la lista se confirma.');
        Assert.AreEqual(1, Skipped, 'La dudosa se salta.');
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Status::Done, Task.Status, 'La lista queda hecha.');
        Assert.AreEqual(Task.Outcome::Confirmed, Task.Outcome, 'Cuenta como confirmada.');
        Doubtful.Get(Doubtful."Entry No.");
        Assert.AreEqual(Doubtful.Status::"Needs Attention", Doubtful.Status, 'La dudosa sigue esperando.');
        Autonomy.Get(Enum::"KFA Agent Process"::"Bank Statement");
        Assert.AreEqual(1, Autonomy."Current Streak", 'Cada confirmación cuenta como acierto.');
    end;

    [Test]
    procedure CorrectingOrRejectingRequiresAReason()
    var
        Task: Record "KFA Agent Task";
        Problems: List of [Text];
    begin
        Initialize();
        NewTask(Task);
        AgentMgt.Route(Task, Problems, '');
        asserterror AgentMgt.Correct(Task, ' ');
        Assert.ExpectedError('Escribe qué estaba mal');
        asserterror AgentMgt.Reject(Task, '');
        Assert.ExpectedError('Escribe qué estaba mal');
    end;

    [Test]
    procedure TasksCannotBeDeleted()
    var
        Task: Record "KFA Agent Task";
    begin
        Initialize();
        NewTask(Task);
        asserterror Task.Delete(true);
        Assert.ExpectedError('no se pueden borrar');
    end;

    [Test]
    procedure WrongSampleRevertsAndDemotes()
    var
        Task: Record "KFA Agent Task";
        Autonomy: Record "KFA Autonomy";
        AutonomyMgt: Codeunit "KFA Autonomy Mgt";
    begin
        Initialize();
        AutonomyMgt.GetOrCreate(Enum::"KFA Agent Process"::"Bank Statement", Autonomy);
        Autonomy.Mode := Autonomy.Mode::Autonomous;
        Autonomy."Current Streak" := 120;
        Autonomy.Modify();
        NewTask(Task);
        Task.Status := Task.Status::"Done Automatically";
        Task."Executed Automatically" := true;
        Task."In Sample" := true;
        Task.Modify();
        Commit(); // asserterror revierte lo que no se ha confirmado, incluida la tarea de esta prueba
        asserterror AgentMgt.ReviewSample(Task, false, '');
        Assert.ExpectedError('Escribe qué estaba mal');
        AgentMgt.ReviewSample(Task, false, 'Era otro proveedor.');
        Assert.AreEqual(Task.Outcome::Reverted, Task.Outcome, 'Queda revertida.');
        Autonomy.Get(Autonomy.Process);
        Assert.AreEqual(Autonomy.Mode::Learning, Autonomy.Mode, 'Un error en el muestreo quita la autonomía.');
    end;

    [Test]
    procedure AuditChainStaysIntact()
    var
        Audit: Codeunit "KFA Audit";
    begin
        Audit.Log('PRUEBA', 'Pruebas', '1', 'Primer movimiento');
        Audit.Log('PRUEBA', 'Pruebas', '2', 'Segundo movimiento');
        Assert.AreEqual(0, Audit.VerifyChain(), 'La bitácora encadenada debe estar íntegra.');
    end;

    local procedure Initialize()
    var
        Task: Record "KFA Agent Task";
        Step: Record "KFA Agent Task Step";
        Autonomy: Record "KFA Autonomy";
    begin
        Task.DeleteAll(false);
        Step.DeleteAll();
        Autonomy.DeleteAll();
    end;

    local procedure NewTask(var Task: Record "KFA Agent Task")
    begin
        Task.Get(AgentMgt.CreateTask(Enum::"KFA Agent Process"::"Bank Statement", 'Conciliar depósito BBVA', 'EDO-2026-11 renglón 14',
            54321.84, 97, 'Mismo importe y referencia 88123 que la factura A-5521.', 'Prueba', 'modelo-prueba'));
    end;
}

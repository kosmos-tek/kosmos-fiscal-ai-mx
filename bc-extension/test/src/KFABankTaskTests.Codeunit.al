/// <summary>
/// Estados de cuenta conectados al núcleo del asistente: cada propuesta llega a la Bandeja KOSMOS AI, sólo se concilia
/// sola con autonomía ganada, el muestreo deshace lo incorrecto, la cola de revisión cierra la tarea y el candado contable
/// detiene las comisiones que tocan cuentas protegidas.
/// </summary>
codeunit 50605 "KFA Bank Task Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    Permissions = tabledata "Bank Account Ledger Entry" = rim;

    var
        Assert: Codeunit "Library Assert";
        AgentMgt: Codeunit "KFA Agent Mgt";
        Matcher: Codeunit "KFA Matcher";
        BankTok: Label 'KFAT-BCO', Locked = true;
        BatchTok: Label 'KFAT-BCOS', Locked = true;
        FeeAccountTok: Label 'KFAT-COMIS', Locked = true;

    [Test]
    procedure LearningProcessSendsTheMatchToTheInbox()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
    begin
        Initialize(false, 0);
        NewLedgerEntry(4321.09, 'SPEI778899', 'PAGO CLIENTE NORTE');
        NewStatementLine(Line, 4321.09, 'SPEI PAGO CLIENTE NORTE', '778899');
        MatchAll(Line);

        Assert.AreEqual(Line.Status::Proposed, Line.Status, 'Mientras el proceso aprende, el renglón queda propuesto.');
        Assert.IsTrue(FindTask(Line, 'EDO', Task), 'La propuesta llega a la Bandeja KOSMOS AI.');
        Assert.AreEqual(Task.Status::"Needs Attention", Task.Status, 'Espera a una persona.');
        Assert.IsTrue(Task."Ready To Confirm", 'Sólo espera porque el proceso aprende: se puede confirmar en bloque.');

        AgentMgt.Confirm(Task);
        Line.Get(Line."Import Entry No.", Line."Line No.");
        Assert.AreEqual(Line.Status::Applied, Line.Status, 'Confirmar en la bandeja concilia el renglón en Business Central.');
        Assert.AreEqual(1, Streak(), 'Cuenta como acierto para ganar la autonomía.');
    end;

    [Test]
    procedure EarnedAutonomyAppliesAloneAndLeavesEvidence()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
    begin
        Initialize(true, 0);
        NewLedgerEntry(3210.98, 'SPEI445566', 'PAGO CLIENTE SUR');
        NewStatementLine(Line, 3210.98, 'SPEI PAGO CLIENTE SUR', '445566');
        MatchAll(Line);

        Assert.AreEqual(Line.Status::"Auto Applied", Line.Status, 'Con autonomía ganada y sin dudas se concilia solo.');
        Assert.IsTrue(FindTask(Line, 'EDO', Task), 'Aunque lo haga solo, queda la tarea como evidencia.');
        Assert.AreEqual(Task.Status::"Done Automatically", Task.Status, 'La tarea dice que lo hizo solo.');
    end;

    [Test]
    procedure WrongSampleUndoesTheAutomaticMatch()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        LedgerEntry: Record "Bank Account Ledger Entry";
        EntryNo: Integer;
    begin
        Initialize(true, 100);
        EntryNo := NewLedgerEntry(2109.87, 'SPEI112233', 'PAGO CLIENTE ESTE');
        NewStatementLine(Line, 2109.87, 'SPEI PAGO CLIENTE ESTE', '112233');
        MatchAll(Line);
        Assert.IsTrue(FindTask(Line, 'EDO', Task), 'Hay tarea.');
        Assert.IsTrue(Task."In Sample", 'Con muestreo de 100 % entra a la muestra del contador.');

        AgentMgt.ReviewSample(Task, false, 'Era el pago de otro cliente');
        Line.Get(Line."Import Entry No.", Line."Line No.");
        Assert.AreEqual(Line.Status::Open, Line.Status, 'El muestreo incorrecto deshace la conciliación.');
        LedgerEntry.Get(EntryNo);
        Assert.AreEqual(LedgerEntry."Statement Status"::Open, LedgerEntry."Statement Status", 'El movimiento de banco vuelve a quedar libre.');
        Assert.AreEqual(0, Streak(), 'Un error quita la autonomía.');
    end;

    [Test]
    procedure AcceptingInTheReviewQueueClosesTheTask()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
    begin
        Initialize(false, 0);
        NewLedgerEntry(1098.76, 'SPEI990011', 'PAGO CLIENTE OESTE');
        NewStatementLine(Line, 1098.76, 'SPEI PAGO CLIENTE OESTE', '990011');
        MatchAll(Line);

        Matcher.AcceptProposal(Line);
        Assert.IsTrue(FindTask(Line, 'EDO', Task), 'Hay tarea.');
        Assert.AreEqual(Task.Status::Done, Task.Status, 'Aceptar en la cola de revisión cierra la tarea.');
        Assert.AreEqual(Task.Outcome::Confirmed, Task.Outcome, 'Y cuenta como acierto.');
    end;

    [Test]
    procedure ChoosingAnotherMovementCountsAsACorrection()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        OtherEntryNo: Integer;
    begin
        Initialize(false, 0);
        NewLedgerEntry(987.65, 'SPEI550011', 'PAGO PROVEEDOR UNO');
        OtherEntryNo := NewLedgerEntry(987.65, 'SPEI550022', 'PAGO PROVEEDOR DOS');
        NewStatementLine(Line, 987.65, 'SPEI PAGO PROVEEDOR', '');
        MatchAll(Line);
        Assert.IsTrue(FindTask(Line, 'EDO', Task), 'Hay tarea.');
        Assert.IsFalse(Task."Ready To Confirm", 'Con dos movimientos parecidos no se confirma en bloque.');

        if Line."Bank Ledger Entry No." = OtherEntryNo then
            OtherEntryNo -= 1;
        Matcher.SetManualMatch(Line, OtherEntryNo);
        Task.Get(Task."Entry No.");
        Assert.AreEqual(Task.Outcome::Corrected, Task.Outcome, 'Elegir otro movimiento corrige al asistente.');
    end;

    [Test]
    procedure IgnoringTheLineRejectsTheProposal()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
    begin
        Initialize(false, 0);
        NewLedgerEntry(876.54, 'SPEI660011', 'PAGO CLIENTE CENTRO');
        NewStatementLine(Line, 876.54, 'SPEI PAGO CLIENTE CENTRO', '660011');
        MatchAll(Line);

        Matcher.Ignore(Line, 'Movimiento duplicado del banco');
        Assert.IsTrue(FindTask(Line, 'EDO', Task), 'Hay tarea.');
        Assert.AreEqual(Task.Status::Rejected, Task.Status, 'Omitir el renglón rechaza la propuesta.');
    end;

    [Test]
    procedure GuardStopsFeesOnProtectedAccountsUntilAPersonConfirms()
    var
        Line: Record "KFA Statement Line";
        Task: Record "KFA Agent Task";
        StatementImport: Record "KFA Statement Import";
        AccountGuard: Record "KFA Account Guard";
        JournalBuilder: Codeunit "KFA Journal Builder";
        Created: Integer;
        Stopped: Integer;
    begin
        Initialize(false, 0);
        AccountGuard.Init();
        AccountGuard."G/L Account No." := FeeAccountTok;
        AccountGuard.Reason := 'Prueba';
        AccountGuard.Insert();
        NewStatementLine(Line, -58, 'COMISION SPEI', '');
        Line."Concept Type" := Line."Concept Type"::"Bank Fee";
        Line."Suggested G/L Account" := FeeAccountTok;
        Line.Modify();
        StatementImport.Get(Line."Import Entry No.");

        JournalBuilder.BuildJournal(StatementImport, Created, Stopped);
        Assert.AreEqual(0, Created, 'Una cuenta protegida no llega sola al diario.');
        Assert.AreEqual(1, Stopped, 'El candado la detiene.');
        Assert.IsTrue(FindTask(Line, 'COM', Task), 'Va a la Bandeja KOSMOS AI.');
        Assert.IsTrue(Task."Doubt Reason".Contains('protegida'), Task."Doubt Reason");
        Assert.IsFalse(Task."Ready To Confirm", 'Lo que detiene el candado no se confirma en bloque.');

        AgentMgt.Confirm(Task);
        Line.Get(Line."Import Entry No.", Line."Line No.");
        Assert.AreEqual(Line.Status::Journal, Line.Status, 'Si una persona lo confirma, llega al diario.');
    end;

    local procedure Initialize(Autonomous: Boolean; SamplePct: Decimal)
    var
        Setup: Record "KFA Setup";
        Autonomy: Record "KFA Autonomy";
        BankAccount: Record "Bank Account";
        GLAccount: Record "G/L Account";
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
        ApprovalLevel: Record "KFA Approval Level";
        AutonomyMgt: Codeunit "KFA Autonomy Mgt";
    begin
        ApprovalLevel.SetRange("Approval Type", ApprovalLevel."Approval Type"::Reconciliation);
        ApprovalLevel.DeleteAll();

        Setup.GetRecordOnce();
        Setup."Auto Match Enabled" := true;
        Setup."Auto Match Threshold %" := 90;
        Setup."Suggest Threshold %" := 60;
        Setup."Max Auto Amount" := 50000;
        Setup."Date Tolerance (Days)" := 3;

        GenJournalTemplate.SetRange(Type, GenJournalTemplate.Type::General);
        GenJournalTemplate.SetRange(Recurring, false);
        GenJournalTemplate.FindFirst();
        if not GenJournalBatch.Get(GenJournalTemplate.Name, BatchTok) then begin
            GenJournalBatch.Init();
            GenJournalBatch."Journal Template Name" := GenJournalTemplate.Name;
            GenJournalBatch.Name := BatchTok;
            GenJournalBatch.Insert();
        end;
        Setup."Journal Template Name" := GenJournalTemplate.Name;
        Setup."Journal Batch Name" := BatchTok;
        Setup.Modify();

        if not BankAccount.Get(BankTok) then begin
            BankAccount.Init();
            BankAccount."No." := BankTok;
            BankAccount.Name := 'Banco de prueba KOSMOS';
            BankAccount.Insert();
        end;
        if not GLAccount.Get(FeeAccountTok) then begin
            GLAccount.Init();
            GLAccount."No." := FeeAccountTok;
            GLAccount.Name := 'Comisiones bancarias de prueba';
            GLAccount."Account Type" := GLAccount."Account Type"::Posting;
            GLAccount."Direct Posting" := true;
            GLAccount.Insert();
        end;

        AutonomyMgt.GetOrCreate(Enum::"KFA Agent Process"::"Bank Statement", Autonomy);
        Autonomy."Current Streak" := 0;
        Autonomy."Max Auto Amount" := 50000;
        Autonomy."Sample %" := SamplePct;
        Autonomy."AI Fingerprint" := AutonomyMgt.CurrentFingerprint();
        if Autonomous then
            Autonomy.Mode := Autonomy.Mode::Autonomous
        else
            Autonomy.Mode := Autonomy.Mode::Learning;
        Autonomy.Modify();
    end;

    local procedure NewLedgerEntry(Amount: Decimal; DocumentNo: Code[20]; Description: Text[100]): Integer
    var
        LedgerEntry: Record "Bank Account Ledger Entry";
        EntryNo: Integer;
    begin
        if LedgerEntry.FindLast() then
            EntryNo := LedgerEntry."Entry No.";
        LedgerEntry.Init();
        LedgerEntry."Entry No." := EntryNo + 1;
        LedgerEntry."Bank Account No." := BankTok;
        LedgerEntry."Posting Date" := WorkDate();
        LedgerEntry."Document No." := DocumentNo;
        LedgerEntry.Description := Description;
        LedgerEntry.Amount := Amount;
        LedgerEntry."Amount (LCY)" := Amount;
        LedgerEntry."Remaining Amount" := Amount;
        LedgerEntry.Open := true;
        LedgerEntry."Statement Status" := LedgerEntry."Statement Status"::Open;
        LedgerEntry.Insert();
        exit(LedgerEntry."Entry No.");
    end;

    local procedure NewStatementLine(var Line: Record "KFA Statement Line"; Amount: Decimal; Description: Text[250]; Reference: Text[100])
    var
        StatementImport: Record "KFA Statement Import";
    begin
        StatementImport.Init();
        StatementImport."Entry No." := 0;
        StatementImport."Bank Account No." := BankTok;
        StatementImport."Period Start" := WorkDate();
        StatementImport."Period End" := WorkDate();
        StatementImport.Status := StatementImport.Status::Validated;
        StatementImport.Insert();

        Line.Init();
        Line."Import Entry No." := StatementImport."Entry No.";
        Line."Line No." := 10000;
        Line."Bank Account No." := BankTok;
        Line."Transaction Date" := WorkDate();
        Line.Description := Description;
        Line.Reference := Reference;
        Line.Amount := Amount;
        if Amount > 0 then
            Line.Credit := Amount
        else
            Line.Debit := -Amount;
        Line.Status := Line.Status::Open;
        Line.Insert();
    end;

    local procedure MatchAll(var Line: Record "KFA Statement Line")
    var
        StatementImport: Record "KFA Statement Import";
        AutoCount: Integer;
        ProposedCount: Integer;
        OpenCount: Integer;
    begin
        StatementImport.Get(Line."Import Entry No.");
        Matcher.MatchAll(StatementImport, AutoCount, ProposedCount, OpenCount);
        Line.Get(Line."Import Entry No.", Line."Line No.");
    end;

    local procedure FindTask(Line: Record "KFA Statement Line"; Kind: Text; var Task: Record "KFA Agent Task"): Boolean
    begin
        Task.Reset();
        Task.SetRange(Process, Task.Process::"Bank Statement");
        Task.SetRange("Source Reference", StrSubstNo('%1 %2/%3', Kind, Line."Import Entry No.", Line."Line No."));
        exit(Task.FindLast());
    end;

    local procedure Streak(): Integer
    var
        Autonomy: Record "KFA Autonomy";
    begin
        Autonomy.Get(Enum::"KFA Agent Process"::"Bank Statement");
        exit(Autonomy."Current Streak");
    end;
}

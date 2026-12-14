/// <summary>Candado contable: nada que no cuadre, que no coincida con el origen o que toque cuentas protegidas pasa.</summary>
codeunit 50600 "KFA Posting Guard Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    Permissions = tabledata "G/L Entry" = i;

    var
        Assert: Codeunit "Library Assert";
        Guard: Codeunit "KFA Posting Guard";
        ExpenseTok: Label 'KFAT-GASTO', Locked = true;
        BankGLTok: Label 'KFAT-BANCO', Locked = true;
        UnusedTok: Label 'KFAT-NUEVA', Locked = true;
        HeadingTok: Label 'KFAT-MAYOR', Locked = true;

    [Test]
    procedure BalancedEntryMatchingSourcePasses()
    var
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        Initialize();
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", ExpenseTok, 1160);
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", BankGLTok, -1160);
        Assert.IsTrue(Guard.Check(TempLine, 1160, Problems), Guard.JoinProblems(Problems));
    end;

    [Test]
    procedure UnbalancedEntryIsRejected()
    var
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        Initialize();
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", ExpenseTok, 1160);
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", BankGLTok, -1000);
        Assert.IsFalse(Guard.Check(TempLine, 0, Problems), 'Un asiento que no cuadra no debe pasar.');
        Assert.IsTrue(Guard.JoinProblems(Problems).Contains('no cuadra'), Guard.JoinProblems(Problems));
    end;

    [Test]
    procedure TotalDifferentFromSourceIsRejected()
    var
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        // La IA no calcula importes: si los cargos no suman el total del XML o del banco, se detiene.
        Initialize();
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", ExpenseTok, 1160);
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", BankGLTok, -1160);
        Assert.IsFalse(Guard.Check(TempLine, 1160.01, Problems), 'Un centavo de diferencia contra el origen debe detenerlo.');
        Assert.IsTrue(Guard.JoinProblems(Problems).Contains('documento de origen'), Guard.JoinProblems(Problems));
    end;

    [Test]
    procedure ProtectedAccountIsRejected()
    var
        AccountGuard: Record "KFA Account Guard";
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        Initialize();
        AccountGuard."G/L Account No." := BankGLTok;
        AccountGuard.Reason := 'Bancos';
        AccountGuard.Insert();
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", ExpenseTok, 500);
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", BankGLTok, -500);
        Assert.IsFalse(Guard.Check(TempLine, 500, Problems), 'Las cuentas protegidas nunca se mueven directo.');
        Assert.IsTrue(Guard.JoinProblems(Problems).Contains('protegida'), Guard.JoinProblems(Problems));
    end;

    [Test]
    procedure BlockedAndHeadingAccountsAreRejected()
    var
        GLAccount: Record "G/L Account";
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        Initialize();
        GLAccount.Get(ExpenseTok);
        GLAccount.Blocked := true;
        GLAccount.Modify();
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", ExpenseTok, 100);
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", HeadingTok, -100);
        Assert.IsFalse(Guard.Check(TempLine, 0, Problems), 'Cuentas bloqueadas o de mayor no pasan.');
        Assert.IsTrue(Guard.JoinProblems(Problems).Contains('bloqueada'), Guard.JoinProblems(Problems));
        Assert.IsTrue(Guard.JoinProblems(Problems).Contains('de mayor'), Guard.JoinProblems(Problems));
    end;

    [Test]
    procedure AccountUnusedForAYearNeedsAPerson()
    var
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        Initialize();
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", UnusedTok, 300);
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", BankGLTok, -300);
        Assert.IsFalse(Guard.Check(TempLine, 300, Problems), 'Una cuenta sin uso en un año nunca va sola.');
        Assert.IsTrue(Guard.JoinProblems(Problems).Contains('último año'), Guard.JoinProblems(Problems));
    end;

    [Test]
    procedure OtherAccountTypesAreRejected()
    var
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        Initialize();
        AddLine(TempLine, TempLine."Account Type"::"Fixed Asset", 'AF-001', 100);
        AddLine(TempLine, TempLine."Account Type"::"G/L Account", BankGLTok, -100);
        Assert.IsFalse(Guard.Check(TempLine, 0, Problems), 'El asistente sólo propone cuentas, clientes, proveedores y bancos.');
    end;

    [Test]
    procedure EmptyProposalIsRejected()
    var
        TempLine: Record "Gen. Journal Line" temporary;
        Problems: List of [Text];
    begin
        Initialize();
        Assert.IsFalse(Guard.Check(TempLine, 0, Problems), 'Una propuesta vacía no pasa.');
    end;

    local procedure Initialize()
    var
        AccountGuard: Record "KFA Account Guard";
    begin
        AccountGuard.DeleteAll();
        CreateAccount(ExpenseTok, true, true);
        CreateAccount(BankGLTok, true, true);
        CreateAccount(UnusedTok, true, false);
        CreateAccount(HeadingTok, false, true);
    end;

    local procedure CreateAccount(No: Code[20]; Posting: Boolean; WithHistory: Boolean)
    var
        GLAccount: Record "G/L Account";
        GLEntry: Record "G/L Entry";
        LastEntry: Record "G/L Entry";
    begin
        if GLAccount.Get(No) then
            GLAccount.Delete();
        GLAccount.Init();
        GLAccount."No." := No;
        GLAccount.Name := No;
        if Posting then
            GLAccount."Account Type" := GLAccount."Account Type"::Posting
        else
            GLAccount."Account Type" := GLAccount."Account Type"::Heading;
        GLAccount."Direct Posting" := true;
        GLAccount.Insert();
        if not WithHistory then
            exit;
        if LastEntry.FindLast() then;
        GLEntry.Init();
        GLEntry."Entry No." := LastEntry."Entry No." + 1;
        GLEntry."G/L Account No." := No;
        GLEntry."Posting Date" := CalcDate('<-1M>', WorkDate());
        GLEntry.Amount := 1;
        GLEntry.Insert();
    end;

    local procedure AddLine(var TempLine: Record "Gen. Journal Line" temporary; AccountType: Enum "Gen. Journal Account Type"; AccountNo: Code[20]; Amount: Decimal)
    begin
        TempLine.Init();
        TempLine."Line No." += 10000;
        TempLine."Posting Date" := WorkDate();
        TempLine."Account Type" := AccountType;
        TempLine."Account No." := AccountNo;
        TempLine.Amount := Amount;
        TempLine.Insert();
    end;
}

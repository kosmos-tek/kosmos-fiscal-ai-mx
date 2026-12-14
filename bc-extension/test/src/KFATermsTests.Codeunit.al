/// <summary>Términos y condiciones: obligatorios, con evidencia que no se puede alterar.</summary>
codeunit 50603 "KFA Terms Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TermsMgt: Codeunit "KFA Terms Mgt";

    [Test]
    procedure TermsTextIsCompleteAndWarnsAboutDeepSeek()
    var
        TermsText: Text;
    begin
        TermsText := TermsMgt.TermsText();
        Assert.IsTrue(TermsText.Contains('KOSMOS TEK NO RECOMIENDA usar DeepSeek'), 'Los términos deben advertir sobre DeepSeek.');
        Assert.IsTrue(TermsText.Contains('no podrás continuar'), 'Los términos deben decir que sin aceptarlos no se continúa.');
        Assert.IsTrue(TermsText.Contains('Parte de KOSMOS TEK Software Grupo'), 'Leyenda del grupo.');
        Assert.AreEqual(64, StrLen(TermsMgt.TextHash()), 'Huella SHA-256 del texto.');
    end;

    [Test]
    procedure BackgroundProcessesStopWithoutAcceptance()
    begin
        Initialize();
        Assert.IsFalse(TermsMgt.IsAccepted(), 'Nadie ha aceptado.');
        asserterror TermsMgt.EnsureAccepted();
        Assert.ExpectedError('Nadie ha aceptado todavía los términos');
    end;

    [Test]
    [CommitBehavior(CommitBehavior::Ignore)]
    procedure AcceptanceIsRecordedAsEvidence()
    var
        Acceptance: Record "KFA Terms Acceptance";
    begin
        Initialize();
        TermsMgt.RegisterAcceptance();
        Assert.IsTrue(TermsMgt.IsAccepted(), 'La persona ya aceptó.');
        Assert.IsTrue(TermsMgt.IsAcceptedByAnyone(), 'Los procesos en segundo plano ya pueden correr.');
        TermsMgt.EnsureAccepted();
        Acceptance.FindLast();
        Assert.AreEqual(TermsMgt.CurrentVersion(), Acceptance."Terms Version", 'Versión aceptada.');
        Assert.AreEqual(TermsMgt.TextHash(), Acceptance."Text Hash", 'Huella del texto que leyó.');
        TermsMgt.RegisterAcceptance();
        Assert.AreEqual(1, Acceptance.Count(), 'Una sola aceptación por persona y versión.');
    end;

    [Test]
    [CommitBehavior(CommitBehavior::Ignore)]
    procedure EvidenceCannotBeChangedOrDeleted()
    var
        Acceptance: Record "KFA Terms Acceptance";
    begin
        Initialize();
        TermsMgt.RegisterAcceptance();
        Acceptance.FindLast();
        Acceptance."Terms Version" := '2020-01';
        asserterror Acceptance.Modify(true);
        Assert.ExpectedError('no se puede modificar ni borrar');
        Acceptance.Get(Acceptance."Entry No.");
        asserterror Acceptance.Delete(true);
        Assert.ExpectedError('no se puede modificar ni borrar');
    end;

    local procedure Initialize()
    var
        Acceptance: Record "KFA Terms Acceptance";
    begin
        Acceptance.DeleteAll(false);
    end;
}

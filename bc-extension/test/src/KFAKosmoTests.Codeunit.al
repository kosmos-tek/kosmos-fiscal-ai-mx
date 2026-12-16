/// <summary>Asistente Kosmo con KOSMOS Fiscal AI MX: temas, respuestas con datos reales, sugerencias y la IA por omisión.</summary>
codeunit 50604 "KFA Kosmo Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        AssistantMgt: Codeunit "KBA Assistant Mgt";

    [Test]
    procedure FiscalAITopicsAreRegisteredWithTheirVersion()
    var
        Topic: Record "KBA Assistant Topic";
        Knowledge: Codeunit "KBA Assistant Knowledge";
    begin
        Knowledge.EnsureTopics();
        Assert.IsTrue(Topic.Get('KFA-IMPORT'), 'Fiscal AI MX enseña a importar un estado de cuenta.');
        Assert.AreEqual(Page::"KFA Statement Imports", Topic."Page ID", 'El tema abre la página real.');
        Assert.IsTrue(StrPos(Topic.Version, '+KFA-') > 0, 'La versión incluye la de Fiscal AI MX: ' + Topic.Version);
        Assert.IsTrue(Topic.Get('GL-JOURNAL'), 'Los temas contables del asistente siguen ahí.');
    end;

    [Test]
    procedure HowToQuestionFindsTheFiscalAITopic()
    var
        Links: List of [Text];
        Answer: Text;
    begin
        Answer := AssistantMgt.Answer('¿Cómo importo un estado de cuenta en PDF?', Links);
        Assert.IsTrue(Answer.Contains('Importar un estado de cuenta PDF con IA'), Answer);
        Assert.IsTrue(Links.Contains('PAGE:' + Format(Page::"KFA Statement Imports")), 'Trae el enlace que abre la página.');
    end;

    [Test]
    procedure BulkConfirmQuestionFindsItsTopic()
    var
        Links: List of [Text];
        Answer: Text;
    begin
        Answer := AssistantMgt.Answer('quiero confirmar varias tareas en bloque', Links);
        Assert.IsTrue(Answer.Contains('Confirmar las listas seleccionadas'), Answer);
    end;

    [Test]
    procedure DataQuestionAnswersWithRealCounts()
    var
        Task: Record "KFA Agent Task";
        Links: List of [Text];
        Answer: Text;
    begin
        Task.DeleteAll(false);
        NewTask(Task, Task.Status::"Needs Attention", true);
        NewTask(Task, Task.Status::"Needs Attention", false);
        NewTask(Task, Task.Status::"Waiting Approval", false);
        Answer := AssistantMgt.Answer('¿Cuántas tareas tengo pendientes en la bandeja?', Links);
        Assert.IsTrue(Answer.Contains('Bandeja KOSMOS AI'), Answer);
        Assert.IsTrue(Answer.Contains('Necesitan tu atención: <b>2</b>'), Answer);
        Assert.IsTrue(Answer.Contains('listas para confirmar en bloque: <b>1</b>'), Answer);
        Assert.IsTrue(Answer.Contains('Esperan aprobación: <b>1</b>'), Answer);
    end;

    [Test]
    procedure TopicsListIncludesFiscalAI()
    var
        Links: List of [Text];
        Answer: Text;
    begin
        Answer := AssistantMgt.Answer('temas', Links);
        Assert.IsTrue(Answer.Contains('Bandeja KOSMOS AI'), Answer);
        Assert.IsTrue(Answer.Contains('Elegir la IA de tu empresa'), 'En la Licencia empresarial se ve el tema de elegir la IA.');
    end;

    [Test]
    procedure ComingSoonModulesSayTheyAreNotAvailable()
    var
        Links: List of [Text];
        Answer: Text;
    begin
        Answer := AssistantMgt.Answer('¿pueden auditar mis CFDI del SAT?', Links);
        Assert.IsTrue(Answer.Contains('Auditoría de CFDI contra Business Central'), Answer);
        Assert.IsTrue(Answer.Contains('todavía no está disponible'), 'Dice que todavía no existe: ' + Answer);
        Assert.AreEqual(0, CountPageLinks(Links), 'Un módulo que no existe no abre ninguna página.');
        Answer := AssistantMgt.Answer('temas', Links);
        Assert.IsTrue(Answer.Contains('Próximamente'), 'La lista agrupa lo que viene: ' + Answer);
    end;

    [Test]
    procedure SuggestionsAreTheOnesOfFiscalAI()
    begin
        Assert.IsTrue(AssistantMgt.Suggestions().Contains('KOSMOS Fiscal AI'), AssistantMgt.Suggestions());
    end;

    [Test]
    procedure AssistantUsesTheFiscalAIByDefault()
    var
        AISetup: Record "KBA AI Setup";
    begin
        Assert.IsTrue(AISetup.Get(), 'La instalación deja configurada la IA del asistente.');
        Assert.AreEqual(AISetup.Provider::"KOSMOS Fiscal AI", AISetup.Provider, 'Usa la IA que la empresa ya configuró.');
        Assert.IsTrue(AISetup.Enabled, 'Encendida.');
        Assert.IsTrue(AISetup."Monthly Token Limit" > 0, 'Con un tope mensual.');
    end;

    local procedure CountPageLinks(Links: List of [Text]): Integer
    var
        Target: Text;
        Pages: Integer;
    begin
        foreach Target in Links do
            if Target.StartsWith('PAGE:') then
                Pages += 1;
        exit(Pages);
    end;

    local procedure NewTask(var Task: Record "KFA Agent Task"; Status: Enum "KFA Agent Task Status"; Ready: Boolean)
    begin
        Task.Init();
        Task."Entry No." := 0;
        Task.Title := 'Prueba de Kosmo';
        Task.Status := Status;
        Task."Ready To Confirm" := Ready;
        Task.Insert();
    end;
}

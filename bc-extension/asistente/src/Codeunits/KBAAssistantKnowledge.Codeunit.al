codeunit 95001 "KBA Assistant Knowledge"
{
    // KNOWLEDGE OF THE BUSINESS ASSISTANT. Every topic that the assistant knows: steps, page, report or process, keywords to find it, the
    // edition it needs. RULE: every new function of the host app adds (or updates) its topics here and raises VersionTxt; a topic of the
    // product is updated when the build brings a newer version, a topic of the company (Custom) is never touched.
    // Other apps add their topics with OnRegisterTopics (AddTopic is public). Steps are separated by |. Write the texts in the language of
    // the users and put keywords in both languages (an English question finds a Spanish topic through its English keywords).
    // The topics below are EXAMPLES of finance and accounting with standard pages of Business Central: replace and expand them.
    Permissions = tabledata "KBA Assistant Topic" = rimd;

    var
        VersionTxt: Label 'BA-1.1.0', Locked = true;
        CurrentVersion: Code[50];

    // The version of the topics: this app's plus the ones of the host apps (OnGetKnowledgeVersion), so a host app that changes
    // its topics only raises its own version and the topics are refreshed when the chat opens.
    procedure KnowledgeVersion(): Code[50]
    var
        HostVersion: Text;
    begin
        OnGetKnowledgeVersion(HostVersion);
        exit(CopyStr(VersionTxt + HostVersion, 1, 50));
    end;

    // A host app adds its own version, for example: HostVersion += '+KFA-1'.
    [IntegrationEvent(false, false)]
    local procedure OnGetKnowledgeVersion(var HostVersion: Text)
    begin
    end;

    procedure EnsureTopics()
    begin
        CurrentVersion := KnowledgeVersion();
        AddTopic('GL-JOURNAL', Enum::"KBA Assistant Category"::"How To", 'Registrar un diario general',
            'diario general,poliza,asiento,registrar poliza,general journal,post journal,journal entry',
            'El diario general registra asientos contables directos: cada línea lleva fecha, cuenta, importe y cuenta de contrapartida, y el documento debe cuadrar.',
            'Abre Diarios generales|Elige el lote|Captura fecha de registro, número de documento, cuenta, importe y cuenta de contrapartida|Revisa con Vista previa del registro|Pulsa Registrar', 39, 0, '', '', 'COA,PERIOD-CLOSE');
        AddTopic('COA', Enum::"KBA Assistant Category"::Setup, 'Catálogo de cuentas',
            'catalogo de cuentas,cuenta contable,nueva cuenta,chart of accounts,gl account',
            'El catálogo tiene las cuentas de mayor con su tipo (registro, encabezado, total), su naturaleza y si es de balance o de resultados.',
            'Abre Catálogo de cuentas|Nuevo|Captura número, nombre, tipo de cuenta e ingreso/balance|Si usas totales, pulsa Sangrar catálogo', 16, 0, '', '', 'GL-JOURNAL,TRIAL-BALANCE');
        AddTopic('BANK-REC', Enum::"KBA Assistant Category"::Process, 'Conciliación bancaria',
            'conciliacion bancaria,conciliar banco,estado de cuenta,bank reconciliation,bank statement',
            'La conciliación compara el estado de cuenta del banco con los movimientos registrados; las diferencias se explican o se registran.',
            'Abre Conciliaciones bancarias|Nuevo y elige la cuenta bancaria|Importa o captura el estado de cuenta|Pulsa Conciliar automáticamente|Revisa las partidas sin conciliar|Registrar', 388, 0, '', '', 'GL-JOURNAL');
        AddTopic('FX-RATES', Enum::"KBA Assistant Category"::Setup, 'Tipos de cambio',
            'tipo de cambio,tipos de cambio,moneda extranjera,dolares,exchange rate,currency,fx',
            'Cada moneda tiene sus tipos de cambio por fecha. Un documento usa el tipo vigente en su fecha; el ajuste de tipos de cambio revalúa los saldos.',
            'Abre Monedas|Elige la moneda > Tipos de cambio|Captura fecha e importe del tipo|Para revaluar saldos: Ajustar tipos de cambio', 5, 0, '', '', 'GL-JOURNAL');
        AddTopic('PERIOD-CLOSE', Enum::"KBA Assistant Category"::Process, 'Cerrar un periodo contable',
            'cerrar periodo,cierre de mes,cierro el mes,cerrar el mes,cierre del mes,cierre contable,periodo contable,close period,month end,fecha de registro permitida',
            'Para cerrar el mes se limita el rango de fechas en que se puede registrar; el cierre del ejercicio usa Periodos contables y Cerrar ejercicio.',
            'Abre Configuración de contabilidad|Cambia Permitir registro desde y hasta|Para el año: Periodos contables > Cerrar ejercicio', 118, 0, '', '', 'TRIAL-BALANCE');
        AddTopic('TRIAL-BALANCE', Enum::"KBA Assistant Category"::Report, 'Balanza de comprobación',
            'balanza,balanza de comprobacion,saldos,trial balance',
            'La balanza muestra el saldo inicial, los movimientos y el saldo final de cada cuenta en el periodo.',
            'Abre el reporte Balanza de comprobación|Filtra por fechas|Imprime o envía a Excel', 0, 6, '', '', 'COA,PERIOD-CLOSE');
        AddTopic('CONNECT-AI', Enum::"KBA Assistant Category"::Setup, 'Conectar la IA',
            'conectar la ia,inteligencia artificial,azure openai,anthropic,claude,ia,ai,connect ai',
            'La IA es opcional: solo responde lo que los temas no responden. La empresa conecta su propio recurso (Azure OpenAI o Anthropic) y paga sus tokens; hay un límite mensual.',
            'Abre Configuración de IA|Elige el proveedor, la dirección y el modelo|Guarda la llave|Activa y fija el límite mensual de tokens', Page::"KBA AI Setup", 0, '', '', 'OWN-TOPICS');
        AddTopic('OWN-TOPICS', Enum::"KBA Assistant Category"::Setup, 'Agregar temas propios',
            'temas propios,agregar tema,plantilla de temas,entrenar,ensenar,own topics,add topic',
            'Los temas de la empresa (Custom) se capturan a mano o con la plantilla de Excel y nunca se borran al actualizar.',
            'Abre Temas del asistente|Descargar plantilla|Llena una fila por tema|Importar temas', Page::"KBA Assistant Topics", 0, '', '', 'CONNECT-AI');
        OnRegisterTopics();
    end;

    // Other apps add their topics here (KBA Assistant Knowledge.AddTopic).
    [IntegrationEvent(false, false)]
    procedure OnRegisterTopics()
    begin
    end;

    procedure AddTopic(TopicCode: Code[30]; Category: Enum "KBA Assistant Category"; Title: Text[100]; Keywords: Text[250]; Answer: Text[1024]; Steps: Text[2048]; PageId: Integer; ReportId: Integer; ActionCode: Code[30]; RequiredEdition: Code[20]; RelatedTopics: Text[250])
    var
        Topic: Record "KBA Assistant Topic";
    begin
        if Topic.Get(TopicCode) then begin
            if Topic.Custom or (Topic.Version = CurrentVersion) then
                exit;
        end else begin
            Topic.Init();
            Topic."Code" := TopicCode;
            Topic.Active := true;
            Topic.Insert();
        end;
        Topic.Category := Category;
        Topic.Title := Title;
        Topic.Keywords := Keywords;
        Topic.Answer := Answer;
        Topic.Steps := Steps;
        Topic."Page ID" := PageId;
        Topic."Report ID" := ReportId;
        Topic."Action Code" := ActionCode;
        Topic."Required Edition" := RequiredEdition;
        Topic."Related Topics" := RelatedTopics;
        if CurrentVersion = '' then
            CurrentVersion := KnowledgeVersion();
        Topic.Version := CurrentVersion;
        Topic.Modify();
    end;
}

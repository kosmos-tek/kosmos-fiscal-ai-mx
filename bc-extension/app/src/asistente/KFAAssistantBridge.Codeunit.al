/// <summary>
/// Conecta KOSMOS Fiscal AI MX con el asistente Kosmo (app KOSMOS Business Assistant):
///   - le enseña los temas de Fiscal AI MX (OnRegisterTopics); al cambiarlos, sube KnowledgeVersionTok;
///   - contesta con datos reales y sin IA cuántas tareas, renglones o aprobaciones esperan (OnTryDataAnswer), sólo si la
///     persona puede leer esas tablas;
///   - le da a la IA cifras agregadas, nunca nombres, RFC ni cuentas (OnBuildAiContext);
///   - oculta los temas de la Licencia empresarial en la Suscripción (OnIsTopicAvailable).
/// Regla: cada función nueva de Fiscal AI MX agrega aquí su tema en el mismo cambio.
/// </summary>
codeunit 50527 "KFA Assistant Bridge"
{
    Access = Internal;
    SingleInstance = false;

    var
        KnowledgeVersionTok: Label '+KFA-1', Locked = true;
        EnterpriseTok: Label 'EMPRESARIAL', Locked = true;
        TermsActionTok: Label 'KFA-TERMS', Locked = true;
        TestAIActionTok: Label 'KFA-TEST-AI', Locked = true;
        InboxAnswerTxt: Label '<b>Bandeja KOSMOS AI</b><br>Necesitan tu atención: <b>%1</b> (listas para confirmar en bloque: <b>%2</b>).<br>Esperan aprobación: <b>%3</b>.<br>Muestreo pendiente: <b>%4</b>.', Comment = '%1 = atención, %2 = listas, %3 = aprobación, %4 = muestreo';
        LinesAnswerTxt: Label '<b>Conciliación</b><br>Renglones por revisar: <b>%1</b>.<br>Pendientes de aprobación: <b>%2</b>.<br>Sin conciliar: <b>%3</b>.', Comment = '%1 = propuestos, %2 = aprobación, %3 = abiertos';
        ImportsAnswerTxt: Label '<b>Estados de cuenta con IA</b><br>Importados este mes: <b>%1</b>.<br>Por revisar porque no cuadran o la lectura es dudosa: <b>%2</b>.', Comment = '%1 = este mes, %2 = por revisar';
        ApprovalsAnswerTxt: Label '<b>Aprobaciones</b><br>Pendientes: <b>%1</b>.', Comment = '%1 = pendientes';
        AiContextTxt: Label 'Cifras de KOSMOS Fiscal AI MX en la empresa: tareas que necesitan atención %1; listas para confirmar %2; esperando aprobación %3; renglones de estado de cuenta por revisar %4; sin conciliar %5; estados de cuenta importados este mes %6; aprobaciones pendientes %7.', Comment = '%1..%7 = conteos', Locked = true;

    // ---------------- Temas ----------------
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA Assistant Knowledge", 'OnGetKnowledgeVersion', '', false, false)]
    local procedure AddVersion(var HostVersion: Text)
    begin
        HostVersion += KnowledgeVersionTok;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA Assistant Knowledge", 'OnRegisterTopics', '', false, false)]
    local procedure RegisterTopics()
    var
        Knowledge: Codeunit "KBA Assistant Knowledge";
        Cat: Enum "KBA Assistant Category";
    begin
        Knowledge.AddTopic('KFA-IMPORT', Cat::"How To", 'Importar un estado de cuenta PDF con IA',
            'estado de cuenta,importar,importo,subir,subo,cargar,pdf,importar estado de cuenta,leer estado de cuenta,estado de cuenta pdf,pdf del banco,cargar estado,import bank statement,upload statement,read statement',
            'KOSMOS Fiscal AI lee el PDF de cualquier banco mexicano, revisa que saldo inicial + abonos - cargos = saldo final y propone con qué movimiento conciliar cada renglón. Si algo no cuadra o la lectura es dudosa, queda para que una persona lo revise.',
            'Abre Estados de cuenta con IA|Pulsa Nuevo y elige la cuenta bancaria|Sube el PDF que te dio el banco|Revisa los saldos y la calificación de la lectura|Pulsa Conciliar y revisa las propuestas',
            Page::"KFA Statement Imports", 0, '', '', 'KFA-ERR-NOTTIE,KFA-REVIEW,KFA-INBOX');
        Knowledge.AddTopic('KFA-INBOX', Cat::Process, 'Bandeja KOSMOS AI: lo que espera tu decisión',
            'bandeja,bandeja kosmos,tareas,pendientes,que tengo que revisar,propuestas del asistente,excepciones,inbox,tasks,pending',
            'La bandeja sólo muestra excepciones: lo que el asistente no puede o no debe hacer solo. Cada tarea explica qué propone, por qué y qué tan seguro está. Tú confirmas, corriges o rechazas; corregir o rechazar pide un motivo.',
            'Abre Bandeja KOSMOS AI|Elige la vista «Necesitan tu atención»|Abre la tarea y lee la razón y la línea de tiempo|Confirma, corrige o rechaza con un motivo',
            Page::"KFA Agent Tasks", 0, '', '', 'KFA-BULK,KFA-AUTONOMY,KFA-GUARD');
        Knowledge.AddTopic('KFA-BULK', Cat::"How To", 'Confirmar las listas seleccionadas',
            'confirmar en bloque,confirmar varias,confirmar todas,listas para confirmar,confirmar las listas,bulk confirm,confirm all',
            'Una tarea «Lista para confirmar» ya pasó el candado contable y la IA no tiene dudas: sólo espera porque el proceso todavía está aprendiendo. Puedes confirmar varias de una vez; las que no están listas se quedan para revisarlas una por una.',
            'Abre Bandeja KOSMOS AI|Elige la vista «Listas para confirmar»|Selecciona las tareas|Pulsa «Confirmar las listas seleccionadas»',
            Page::"KFA Agent Tasks", 0, '', '', 'KFA-INBOX,KFA-AUTONOMY');
        Knowledge.AddTopic('KFA-AUTONOMY', Cat::Explain, 'Autonomía ganada del asistente',
            'autonomia,aprendiendo,lo haga solo,haga solo,hacerlo solo,que lo haga solo,automatico,automatica,racha,graduar,autonomy,learning',
            'Cada proceso empieza aprendiendo: todo pasa por una persona. Con una racha de aciertos confirmados puede hacerlo solo, dentro de un límite de importe y de confianza, y una muestra sigue llegando al contador. Una corrección le quita la autonomía, cambiar de IA lo regresa a aprender y los procesos sensibles nunca se gradúan solos.',
            'Abre Autonomía del asistente|Revisa la racha y el límite de cada proceso|Ajusta el importe máximo o el modo',
            Page::"KFA Autonomy", 0, '', '', 'KFA-INBOX,KFA-GUARD');
        Knowledge.AddTopic('KFA-GUARD', Cat::Security, 'Candado contable y cuentas protegidas',
            'candado,candado contable,cuenta protegida,cuentas protegidas,cuenta bloqueada,no cuadra el asiento,posting guard,account guard',
            'Antes de proponer un asiento, el candado revisa que cuadre, que el total coincida con el documento de origen y que no use cuentas protegidas, bloqueadas o de encabezado. Una cuenta sin movimientos en un año pide a una persona. Si falla, la tarea va a la bandeja con el motivo.',
            'Abre Cuentas protegidas del asistente|Agrega las cuentas que el asistente nunca debe tocar|Revisa en la bandeja las tareas que el candado detuvo',
            Page::"KFA Account Guards", 0, '', '', 'KFA-INBOX,KFA-AUTONOMY');
        Knowledge.AddTopic('KFA-REVIEW', Cat::Process, 'Revisar la conciliación propuesta',
            'revisar conciliacion,por conciliar,sin conciliar,partidas abiertas,cola de revision,propuesto,review queue,unmatched,reconcile',
            'La cola junta los renglones que la IA propuso conciliar y los que quedaron sin pareja. Revisa la evidencia (importe, fecha, referencia, RFC o nombre) antes de aplicar; nada se registra sin tu confirmación mientras el proceso está aprendiendo.',
            'Abre Cola de revisión de conciliación|Filtra por cuenta bancaria|Abre cada renglón y revisa la propuesta|Aplica, cambia la pareja o ignóralo con un motivo',
            Page::"KFA Review Queue", 0, '', '', 'KFA-IMPORT,KFA-INBOX');
        Knowledge.AddTopic('KFA-ERR-NOTTIE', Cat::"Common Error", 'El estado de cuenta no cuadra',
            'estado de cuenta no cuadra,no cuadra,saldos no cuadran,diferencia de saldos,lectura dudosa,calificacion baja,quality,balances do not tie',
            'Si saldo inicial + abonos - cargos no da el saldo final, o la calificación de la lectura es baja, el estado queda «Por revisar» y no se concilia. Compara contra el PDF: suele faltar una página, un renglón partido o un cargo de comisión.',
            'Abre el estado de cuenta en Estados de cuenta con IA|Compara totales de cargos y abonos contra el PDF|Corrige el renglón o vuelve a leer el PDF completo|Valida la lectura cuando cuadre',
            Page::"KFA Statement Imports", 0, '', '', 'KFA-IMPORT');
        Knowledge.AddTopic('KFA-APPROVALS', Cat::Setup, 'Niveles de aprobación',
            'aprobacion,aprobaciones,niveles de aprobacion,segundo nivel,quien aprueba,aprobar por monto,approval levels',
            'Los niveles se configuran por importe. En 0 o apagado ese nivel no se exige, para que no estorbe. Quien solicita no aprueba y quien aprueba no paga.',
            'Abre Niveles de aprobación|Captura el importe desde el que aplica cada nivel y quién aprueba|Revisa lo pendiente en Aprobaciones',
            Page::"KFA Approval Levels", 0, '', '', 'KFA-CHANNELS');
        Knowledge.AddTopic('KFA-CHANNELS', Cat::Setup, 'Aprobar desde WhatsApp, Telegram, correo o Teams',
            'whatsapp,telegram,correo,teams,slack,google chat,canal,aprobar desde el celular,aprobar fuera de business central,channels',
            'Cada aprobador elige por dónde recibe las solicitudes. La decisión regresa a Business Central y queda en la bitácora; nada se aplica hasta que BC la recibe.',
            'Abre Canales de los aprobadores|Agrega al aprobador y su canal|Haz una prueba con una aprobación pequeña',
            Page::"KFA Approver Contacts", 0, '', '', 'KFA-APPROVALS');
        Knowledge.AddTopic('KFA-SETUP', Cat::Setup, 'Configurar KOSMOS Fiscal AI',
            'configuracion,configurar,llave de licencia,servicio kosmos,configuracion inicial,setup fiscal ai,license key',
            'La configuración tiene la IA que se usa, la llave de licencia del servicio KOSMOS y los valores de fábrica. «Cargar configuración inicial» pone todo lo necesario para empezar.',
            'Abre Configuración de KOSMOS Fiscal AI|Pulsa Cargar configuración inicial|Revisa la IA y prueba la conexión',
            Page::"KFA Setup", 0, TestAIActionTok, '', 'KFA-AI-CHOICE,KFA-TERMS');
        Knowledge.AddTopic('KFA-AI-CHOICE', Cat::Intelligence, 'Elegir la IA de tu empresa',
            'elegir ia,cambiar ia,proveedor de ia,openai,gemini,grok,mistral,deepseek,modelo local,ollama,foundry,choose ai',
            'Con la Licencia empresarial tu empresa elige y paga su IA: Claude (directo o en Microsoft Foundry), Azure OpenAI, OpenAI, Gemini, Grok, Mistral, una IA local u otra compatible. DeepSeek no se recomienda: sus servidores están en China. Cambiar de IA regresa los procesos a modo aprendizaje.',
            'Abre Configuración de KOSMOS Fiscal AI|Elige el proveedor y el modelo|Guarda la llave|Pulsa Probar conexión',
            Page::"KFA Setup", 0, TestAIActionTok, EnterpriseTok, 'KFA-SETUP,KFA-AUTONOMY');
        Knowledge.AddTopic('KFA-TEST-AI', Cat::Setup, 'Probar la conexión con la IA',
            'probar la conexion,probar conexion,conexion,probar la ia,no funciona la ia,no responde la ia,test connection,ai not working',
            'La prueba llama al proveedor configurado con una pregunta mínima y te dice si contestó y con qué modelo.',
            'Pulsa Ejecutar ahora|Si falla, revisa la llave y la dirección en Configuración de KOSMOS Fiscal AI',
            Page::"KFA Setup", 0, TestAIActionTok, '', 'KFA-SETUP');
        Knowledge.AddTopic('KFA-TERMS', Cat::Security, 'Términos y condiciones',
            'terminos,condiciones,terminos y condiciones,aceptar terminos,aviso,responsabilidad,terms',
            'Para usar la IA cada persona acepta los términos vigentes una vez. La aceptación queda como evidencia con fecha, versión y huella SHA-256 del texto, y no se puede cambiar ni borrar.',
            'Pulsa Ejecutar ahora para leerlos|Revisa quién los aceptó en Aceptaciones de términos',
            Page::"KFA Terms Acceptances", 0, TermsActionTok, '', 'KFA-SETUP');
        Knowledge.AddTopic('KFA-BANKS', Cat::Setup, 'Bancos de México y reglas de conceptos',
            'bancos,banco,reglas de conceptos,conceptos bancarios,comisiones,spei,iva de comisiones,concept rules,banks',
            'Las reglas reconocen conceptos frecuentes (comisiones, IVA de comisiones, intereses, SPEI) y los mandan a su cuenta sin usar IA. Así la IA sólo ve lo que de verdad necesita criterio.',
            'Abre Reglas de conceptos|Agrega el texto que aparece en el estado de cuenta y la cuenta contable|Prueba con el siguiente estado de cuenta',
            Page::"KFA Concept Rules", 0, '', '', 'KFA-IMPORT');
        Knowledge.AddTopic('KFA-SENSITIVE', Cat::Security, 'Cambio de cuenta bancaria de un proveedor',
            'cambiar cuenta bancaria,cambio de clabe,clabe,cuenta del proveedor,datos bancarios,bank account change',
            'Un cambio de cuenta bancaria de proveedor es la puerta favorita de los fraudes: se pide, otra persona lo aprueba y queda en la bitácora. Sólo quien tiene el permiso de datos bancarios sensibles ve las cuentas completas.',
            'Abre Solicitudes de cambio de cuenta bancaria|Revisa quién lo pidió y el soporte|Aprueba o rechaza: no puede ser la misma persona',
            Page::"KFA Bank Change Requests", 0, '', '', 'KFA-AUDIT');
        Knowledge.AddTopic('KFA-AUDIT', Cat::Security, 'Bitácora de KOSMOS Fiscal AI',
            'bitacora,auditoria,quien hizo,historial,rastro,audit log,history',
            'Cada lectura, propuesta, decisión y cambio queda en una bitácora de sólo inserción encadenada con hash: si alguien altera un renglón, la cadena lo delata.',
            'Abre Bitácora de KOSMOS Fiscal AI|Filtra por fecha, usuario o documento',
            Page::"KFA Audit Log", 0, '', '', 'KFA-SENSITIVE');
        Knowledge.AddTopic('KFA-EXPECTED', Cat::Explain, 'Movimientos esperados de nómina y gastos',
            'movimientos esperados,nomina,dispersion,reembolsos,kosmos gastos,pagos esperados,expected movements,payroll',
            'Otras apps de KOSMOS (nómina, gastos) avisan qué pagos van a salir del banco. Así la conciliación los reconoce aunque todavía no estén registrados en contabilidad.',
            'Abre Movimientos esperados|Revisa los que siguen abiertos|Concílialos al llegar el estado de cuenta',
            Page::"KFA Expected Movements", 0, '', '', 'KFA-IMPORT,KFA-REVIEW');
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA Assistant Mgt", 'OnIsTopicAvailable', '', false, false)]
    local procedure HideEnterpriseTopics(Topic: Record "KBA Assistant Topic"; var Available: Boolean)
    begin
#if not KOSMOS_COMPLETA
        if Topic."Required Edition" = EnterpriseTok then
            Available := false;
#endif
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA Assistant Mgt", 'OnRunAction', '', false, false)]
    local procedure RunAction(ActionCode: Code[30]; var Handled: Boolean)
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
        AIReader: Codeunit "KFA AI Reader";
    begin
        case ActionCode of
            TermsActionTok:
                TermsMgt.ShowTerms();
            TestAIActionTok:
                Message(AIReader.TestConnection());
            else
                exit;
        end;
        Handled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA Assistant Mgt", 'OnBeforeSuggestions', '', false, false)]
    local procedure Suggestions(Spanish: Boolean; var Json: Text; var Handled: Boolean)
    begin
        if Handled then
            exit;
        if Spanish then
            Json := '[{"g":"KOSMOS Fiscal AI","q":["¿Cuántas tareas tengo pendientes?","¿Cómo importo un estado de cuenta?","El estado de cuenta no cuadra","Confirmar las listas seleccionadas"]},' +
                '{"g":"Control","q":["¿Cómo gana autonomía el asistente?","Candado contable","Aprobar desde WhatsApp"]},' +
                '{"g":"Contabilidad","q":["Conciliación bancaria","Cerrar un periodo contable","Balanza de comprobación"]},{"g":"Más","q":["temas"]}]'
        else
            Json := '[{"g":"KOSMOS Fiscal AI","q":["How many tasks are pending?","Import bank statement","Bulk confirm"]},' +
                '{"g":"Accounting","q":["Bank reconciliation","Close an accounting period","Trial balance"]},{"g":"More","q":["topics"]}]';
        Handled := true;
    end;

    // ---------------- Datos reales, sin IA ----------------
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA Assistant Mgt", 'OnTryDataAnswer', '', false, false)]
    local procedure DataAnswer(Question: Text; var AnswerHtml: Text; var Handled: Boolean)
    var
        AssistantMgt: Codeunit "KBA Assistant Mgt";
        Q: Text;
    begin
        if Handled then
            exit;
        Q := AssistantMgt.Normalize(Question);
        case true of
            HasAny(Q, 'bandeja,tarea,inbox,task'):
                Handled := InboxAnswer(AnswerHtml);
            HasAny(Q, 'aprobacion,approval'):
                Handled := ApprovalsAnswer(AnswerHtml);
            HasAny(Q, 'estados de cuenta,estado de cuenta,statement'):
                Handled := ImportsAnswer(AnswerHtml);
            HasAny(Q, 'renglon,conciliar,conciliacion,revisar,reconcil'):
                Handled := LinesAnswer(AnswerHtml);
        end;
    end;

    local procedure InboxAnswer(var AnswerHtml: Text): Boolean
    var
        AgentTask: Record "KFA Agent Task";
    begin
        if not AgentTask.ReadPermission() then
            exit(false);
        AnswerHtml := StrSubstNo(InboxAnswerTxt, CountTasks(AgentTask.Status::"Needs Attention", false), CountTasks(AgentTask.Status::"Needs Attention", true),
            CountTasks(AgentTask.Status::"Waiting Approval", false), CountSample()) + Link(Page::"KFA Agent Tasks");
        exit(true);
    end;

    local procedure LinesAnswer(var AnswerHtml: Text): Boolean
    var
        StatementLine: Record "KFA Statement Line";
    begin
        if not StatementLine.ReadPermission() then
            exit(false);
        AnswerHtml := StrSubstNo(LinesAnswerTxt, CountLines(StatementLine.Status::Proposed), CountLines(StatementLine.Status::"Pending Approval"),
            CountLines(StatementLine.Status::Open)) + Link(Page::"KFA Review Queue");
        exit(true);
    end;

    local procedure ImportsAnswer(var AnswerHtml: Text): Boolean
    var
        StatementImport: Record "KFA Statement Import";
    begin
        if not StatementImport.ReadPermission() then
            exit(false);
        AnswerHtml := StrSubstNo(ImportsAnswerTxt, ImportsThisMonth(), ImportsToReview()) + Link(Page::"KFA Statement Imports");
        exit(true);
    end;

    local procedure ApprovalsAnswer(var AnswerHtml: Text): Boolean
    var
        ApprovalEntry: Record "KFA Approval Entry";
    begin
        if not ApprovalEntry.ReadPermission() then
            exit(false);
        AnswerHtml := StrSubstNo(ApprovalsAnswerTxt, PendingApprovals()) + Link(Page::"KFA Approval Entries");
        exit(true);
    end;

    // El chat abre la página con el tema que la tiene; aquí sólo se nombra para no inventar enlaces que el chat no conoce.
    local procedure Link(PageId: Integer): Text
    var
        AllObjWithCaption: Record AllObjWithCaption;
        AssistantMgt: Codeunit "KBA Assistant Mgt";
        WhereTxt: Label '<br>Lo ves en <b>%1</b>.', Comment = '%1 = página';
    begin
        if AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Page, PageId) then
            exit(StrSubstNo(WhereTxt, AssistantMgt.Html(AllObjWithCaption."Object Caption")));
        exit('');
    end;

    // ---------------- Contexto agregado para la IA ----------------
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"KBA AI Mgt", 'OnBuildAiContext', '', false, false)]
    local procedure AiContext(Question: Text; var Context: Text)
    var
        AgentTask: Record "KFA Agent Task";
        StatementLine: Record "KFA Statement Line";
        StatementImport: Record "KFA Statement Import";
        ApprovalEntry: Record "KFA Approval Entry";
    begin
        if not (AgentTask.ReadPermission() and StatementLine.ReadPermission() and StatementImport.ReadPermission() and ApprovalEntry.ReadPermission()) then
            exit;
        Context += StrSubstNo(AiContextTxt, CountTasks(AgentTask.Status::"Needs Attention", false), CountTasks(AgentTask.Status::"Needs Attention", true),
            CountTasks(AgentTask.Status::"Waiting Approval", false), CountLines(StatementLine.Status::Proposed), CountLines(StatementLine.Status::Open),
            ImportsThisMonth(), PendingApprovals());
    end;

    // ---------------- Conteos ----------------
    procedure CountTasks(Status: Enum "KFA Agent Task Status"; OnlyReady: Boolean): Integer
    var
        AgentTask: Record "KFA Agent Task";
    begin
        AgentTask.SetRange(Status, Status);
        if OnlyReady then
            AgentTask.SetRange("Ready To Confirm", true);
        exit(AgentTask.Count());
    end;

    local procedure CountSample(): Integer
    var
        AgentTask: Record "KFA Agent Task";
    begin
        AgentTask.SetRange("In Sample", true);
        AgentTask.SetRange("Sample Reviewed", false);
        exit(AgentTask.Count());
    end;

    local procedure CountLines(Status: Enum "KFA Line Status"): Integer
    var
        StatementLine: Record "KFA Statement Line";
    begin
        StatementLine.SetRange(Status, Status);
        exit(StatementLine.Count());
    end;

    local procedure ImportsThisMonth(): Integer
    var
        StatementImport: Record "KFA Statement Import";
    begin
        StatementImport.SetFilter("Created At", '>=%1', CreateDateTime(CalcDate('<-CM>', Today()), 0T));
        exit(StatementImport.Count());
    end;

    local procedure ImportsToReview(): Integer
    var
        StatementImport: Record "KFA Statement Import";
    begin
        StatementImport.SetRange(Status, StatementImport.Status::"Needs Review");
        exit(StatementImport.Count());
    end;

    local procedure PendingApprovals(): Integer
    var
        ApprovalEntry: Record "KFA Approval Entry";
    begin
        ApprovalEntry.SetRange(Status, ApprovalEntry.Status::Pending);
        exit(ApprovalEntry.Count());
    end;

    local procedure HasAny(Q: Text; Words: Text): Boolean
    var
        Word: Text;
    begin
        foreach Word in Words.Split(',') do
            if StrPos(Q, Word) > 0 then
                exit(true);
        exit(false);
    end;
}

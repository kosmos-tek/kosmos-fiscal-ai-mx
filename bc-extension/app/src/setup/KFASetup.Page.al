/// <summary>
/// Configuración de KOSMOS Fiscal AI. Arriba, la lista de verificación para arrancar; el botón «Cargar configuración
/// inicial» deja todo listo (bancos, reglas, niveles de aprobación, diario y permiso de administrador).
/// </summary>
page 50500 "KFA Setup"
{
    Caption = 'Configuración de KOSMOS Fiscal AI';
    PageType = Card;
    SourceTable = "KFA Setup";
    ApplicationArea = All;
    UsageCategory = Administration;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(Checklist)
            {
                Caption = 'Para empezar';
                InstructionalText = 'Sigue los pasos en orden. Todo lo que esté en «No» se resuelve con las acciones de arriba.';
                field(EditionText; EditionText)
                {
                    Caption = 'Edición';
                    ToolTip = 'Suscripción: la IA de KOSMOS TEK va incluida en tu plan. Licencia empresarial: tu empresa elige y administra su propia IA.';
                    Editable = false;
                }
                field(DefaultsLoaded; DefaultsLoaded)
                {
                    Caption = '1. Configuración inicial cargada';
                    ToolTip = 'Bancos de México, reglas de conceptos, niveles de aprobación y diario KFA-BANCOS. Usa «Cargar configuración inicial».';
                    Editable = false;
                    Style = Favorable;
                    StyleExpr = DefaultsLoaded;
                }
                field(AIReady; AIReady)
                {
                    Caption = '2. Conexión con la IA lista';
                    ToolTip = 'Con la suscripción captura la llave de licencia; con la licencia empresarial, la llave de tu proveedor de IA. Luego usa «Probar conexión».';
                    Editable = false;
                    Style = Favorable;
                    StyleExpr = AIReady;
                }
                field(ApproversReady; ApproversReady)
                {
                    Caption = '3. Aprobadores asignados';
                    ToolTip = 'Opcional. Si no asignas aprobador a un nivel, puede aprobar cualquier persona con el permiso KFA APPROVER (nunca quien solicitó).';
                    Editable = false;
                    Style = Favorable;
                    StyleExpr = ApproversReady;
                }
                field(BankAccountsReady; BankAccountsReady)
                {
                    Caption = '4. Cuentas bancarias con CLABE';
                    ToolTip = 'Captura la CLABE (18 dígitos) en el campo IBAN de cada cuenta bancaria. Así se valida que el PDF sea de la cuenta correcta.';
                    Editable = false;
                    Style = Favorable;
                    StyleExpr = BankAccountsReady;
                }
            }
            group(AI)
            {
                Caption = 'Inteligencia artificial';
                field(AIProvider; Rec."AI Provider")
                {
                    ToolTip = 'Servicio KOSMOS: la IA de KOSMOS TEK incluida en tu plan. Licencia empresarial: tu propia IA (Claude, OpenAI, Azure OpenAI, Gemini, Grok, Mistral, DeepSeek, una IA local en tu servidor u otra compatible). Cambiar de IA regresa al asistente a aprendizaje.';
                    Visible = IsComplete;

                    trigger OnValidate()
                    begin
                        UpdateState();
                    end;
                }
                field(ServiceURL; Rec."Service URL")
                {
                    ToolTip = 'Dirección del servicio KOSMOS Fiscal AI. No la cambies salvo indicación de KOSMOS TEK.';
                    Visible = UsesService;
                }
                field(LicenseKeyText; LicenseKeyText)
                {
                    Caption = 'Llave de licencia';
                    ToolTip = 'La llave que te dio KOSMOS TEK. Se guarda cifrada y nunca se vuelve a mostrar.';
                    Visible = UsesService;
                    ExtendedDatatype = Masked;

                    trigger OnValidate()
                    begin
                        Rec.SetLicenseKey(LicenseKeyText);
                        UpdateState();
                    end;
                }
                field(RequestTimeoutms; Rec."Request Timeout (ms)")
                {
                    ToolTip = 'Cuánto esperar a la IA. Un estado de cuenta de 30 páginas tarda de 1 a 3 minutos.';
                }
                field(ClaudeEndpoint; Rec."Claude Endpoint")
                {
                    ToolTip = 'https://api.anthropic.com/v1/messages, o la dirección de tu despliegue en Microsoft Foundry.';
                    Visible = UsesClaude;
                }
                field(ClaudeKeyHeader; Rec."Claude Key Header")
                {
                    ToolTip = 'Encabezado de la llave: x-api-key para la API de Claude; api-key para algunos despliegues de Microsoft Foundry.';
                    Visible = UsesClaude;
                }
                field(ClaudeKeyText; ClaudeKeyText)
                {
                    Caption = 'Llave de Claude';
                    ToolTip = 'Llave de la API de Claude de tu empresa. Se guarda cifrada y nunca se vuelve a mostrar.';
                    Visible = UsesClaude;
                    ExtendedDatatype = Masked;

                    trigger OnValidate()
                    begin
                        Rec.SetClaudeKey(ClaudeKeyText);
                        UpdateState();
                    end;
                }
                field(ReadingModel; Rec."Reading Model")
                {
                    ToolTip = 'Modelo que transcribe el PDF. Recomendado: claude-sonnet-5-5.';
                    Visible = UsesClaude;
                }
                field(SuggestionModel; Rec."Suggestion Model")
                {
                    ToolTip = 'Modelo que sugiere conciliaciones dudosas.';
                    Visible = UsesClaude;
                }
                field(ExceptionModel; Rec."Exception Model")
                {
                    ToolTip = 'Modelo para casos complejos (reservado para la siguiente versión).';
                    Visible = UsesClaude;
                }
                field(CompatibleEndpoint; Rec."Compatible Endpoint")
                {
                    ToolTip = 'Dirección de la API de chat completions de tu IA. Se llena sola al elegir el proveedor; cámbiala sólo si usas otra región o un servidor propio.';
                    Visible = UsesCompatible;
                }
                field(CompatibleModel; Rec."Compatible Model")
                {
                    ToolTip = 'Modelo de tu cuenta. Se propone uno de fábrica; usa el que tengas contratado.';
                    Visible = UsesCompatible;
                }
                field(CompatibleKeyText; CompatibleKeyText)
                {
                    Caption = 'Llave de tu IA';
                    ToolTip = 'Llave de la API de tu proveedor. Se guarda cifrada y nunca se vuelve a mostrar. Una IA local puede no necesitarla.';
                    Visible = UsesCompatible;
                    ExtendedDatatype = Masked;

                    trigger OnValidate()
                    begin
                        Rec.SetCompatibleKey(CompatibleKeyText);
                        UpdateState();
                    end;
                }
                field(DeepSeekWarning; DeepSeekWarningTxt)
                {
                    Caption = 'Aviso';
                    ToolTip = 'KOSMOS TEK no recomienda DeepSeek. Su uso es decisión y responsabilidad de tu empresa en todo momento.';
                    Editable = false;
                    MultiLine = true;
                    Style = Unfavorable;
                    Visible = UsesDeepSeek;
                }
                field(DataOutsideMXConsent; Rec."Data Outside MX Consent")
                {
                    ToolTip = 'KOSMOS TEK no recomienda DeepSeek: guarda y procesa la información en servidores en China. Sólo actívalo si tu empresa lo decidió por escrito; queda registrado quién y cuándo. Puedes quitar el consentimiento cuando quieras y deja de usarse en ese momento.';
                    Visible = UsesDeepSeek;
                }
                field(ConsentBy; Rec."Consent By")
                {
                    ToolTip = 'Quién dio el consentimiento para usar DeepSeek.';
                    Visible = UsesDeepSeek;
                }
                field(ConsentAt; Rec."Consent At")
                {
                    ToolTip = 'Cuándo se dio el consentimiento para usar DeepSeek.';
                    Visible = UsesDeepSeek;
                }
                field(AzureOpenAIEndpoint; Rec."Azure OpenAI Endpoint")
                {
                    ToolTip = 'Dirección de tu recurso de Azure OpenAI, por ejemplo https://mi-recurso.openai.azure.com.';
                    Visible = UsesAzure;
                }
                field(AzureOpenAIDeployment; Rec."Azure OpenAI Deployment")
                {
                    ToolTip = 'Nombre del despliegue del modelo en Azure OpenAI.';
                    Visible = UsesAzure;
                }
                field(AzureOpenAIAPIVersion; Rec."Azure OpenAI API Version")
                {
                    ToolTip = 'Versión de la API de Azure OpenAI.';
                    Visible = UsesAzure;
                }
                field(AzureKeyText; AzureKeyText)
                {
                    Caption = 'Llave de Azure OpenAI';
                    ToolTip = 'Llave de tu recurso de Azure OpenAI. Se guarda cifrada y nunca se vuelve a mostrar.';
                    Visible = UsesAzure;
                    ExtendedDatatype = Masked;

                    trigger OnValidate()
                    begin
                        Rec.SetAzureKey(AzureKeyText);
                        UpdateState();
                    end;
                }
            }
            group(Thresholds)
            {
                Caption = 'Certeza y conciliación';
                InstructionalText = 'La IA nunca concilia sola si hay duda. Sube los umbrales para pedir más revisión humana; bájalos para automatizar más.';
                field(ReadingThresholdPct; Rec."Reading Threshold %")
                {
                    ToolTip = 'Confianza mínima de la lectura para darla por buena sin revisión. Además, los saldos siempre deben cuadrar.';
                }
                field(AutoMatchEnabled; Rec."Auto Match Enabled")
                {
                    ToolTip = 'Permite aplicar solas las conciliaciones con un único candidato claro, sólo cuando el proceso ya ganó su autonomía (Autonomía del asistente). Apágalo para revisar todo a mano.';
                }
                field(AutoMatchThresholdPct; Rec."Auto Match Threshold %")
                {
                    ToolTip = 'Puntaje mínimo para conciliar solo (importe 40 + fecha 25 + referencia 25 + concepto 10).';
                }
                field(SuggestThresholdPct; Rec."Suggest Threshold %")
                {
                    ToolTip = 'Puntaje mínimo para proponer un candidato a quien revisa.';
                }
                field(MaxAutoAmount; Rec."Max Auto Amount")
                {
                    ToolTip = 'Arriba de este importe nunca se concilia solo. 0 = sin límite.';
                }
                field(DateToleranceDays; Rec."Date Tolerance (Days)")
                {
                    ToolTip = 'Días de diferencia aceptados entre la fecha del banco y la de Business Central.';
                }
                field(MaxDifferenceAmount; Rec."Max Difference Amount")
                {
                    ToolTip = 'Si el banco y Business Central difieren hasta este importe (centavos, redondeos, comisiones retenidas), el asistente propone el ajuste a la cuenta para diferencias. 0 = apagado.';
                }
                field(DifferenceGLAccount; Rec."Difference G/L Account")
                {
                    ToolTip = 'Cuenta contable donde se ajustan las diferencias pequeñas. Sin cuenta, el asistente no propone ajustes.';
                }
            }
            group(Collections)
            {
                Caption = 'Cobranza y complementos de pago';
                field(ReminderDaysBeforeDue; Rec."Reminder Days Before Due")
                {
                    ToolTip = 'A los clientes que suelen pagar tarde, el asistente les prepara un recordatorio estos días antes de que venza la factura. 0 = no se mandan recordatorios antes del vencimiento.';
                }
                field(LateCustomerDays; Rec."Late Customer Days")
                {
                    ToolTip = 'Desde cuántos días de atraso promedio (en las facturas pagadas de los últimos 12 meses) un cliente se considera de pago tardío.';
                }
                field(OverdueReminderEvery; Rec."Overdue Reminder Every (Days)")
                {
                    ToolTip = 'Cada cuántos días el asistente vuelve a preparar el recordatorio de una factura vencida. 0 = no se preparan recordatorios de facturas vencidas.';
                }
                field(VendorComplementAskDays; Rec."Vendor Complement Ask Days")
                {
                    ToolTip = 'Días después del pago para pedirle al proveedor el complemento de pago que no ha mandado. 0 = no se piden.';
                }
                field(VendorComplementBlockDays; Rec."Vendor Complement Block Days")
                {
                    ToolTip = 'Si un proveedor tiene un complemento de pago pendiente desde hace más de estos días, Business Central no deja registrar otro pago a ese proveedor hasta recibirlo. Aplica a quien tiene un permiso de KOSMOS Fiscal AI (asigna KFA VIEW a quien registra pagos). 0 = no se detienen pagos.';
                }
            }
            group(Payables)
            {
                Caption = 'Cuentas por pagar y buzón único';
                field(APAmountTolerance; Rec."AP Amount Tolerance")
                {
                    ToolTip = 'Diferencia máxima para considerar que dos importes cuadran: el subtotal de la factura del proveedor contra lo recibido y no facturado, y el comprobante de pago de un cliente contra el saldo de sus facturas. Arriba de esto, el asistente pregunta.';
                }
                field(MailboxAddress; Rec."Mailbox Address")
                {
                    ToolTip = 'Reenvía aquí el correo facturas@ de la empresa (una regla de reenvío en Outlook o Gmail). El servicio KOSMOS guarda los archivos cifrados y Business Central los recoge cada 10 minutos. Se obtiene con «Dirección para reenviar».';
                }
            }
            group(AgentGroup)
            {
                Caption = 'Asistente y aprobaciones';
                field(AgentUserID; Rec."Agent User ID")
                {
                    ToolTip = 'Opcional. El asistente no necesita licencia propia: trabaja en la cola de proyectos con el usuario que la programó. En línea puedes usar una aplicación de Microsoft Entra (no consume licencia) con el permiso KFA AGENT para que sus movimientos se distingan de los de las personas. Nunca aprueba ni paga.';
                }
                field(RemoteApprovalsEnabled; Rec."Remote Approvals Enabled")
                {
                    ToolTip = 'Envía las solicitudes por correo, WhatsApp, Telegram, Slack, Google Chat, Teams o el portal KOSMOS, según el canal de cada aprobador. Siempre se puede decidir también aquí.';
                }
                field(ApprovalLinkHours; Rec."Approval Link Hours")
                {
                    ToolTip = 'Horas que vive el enlace de aprobación. Al vencer, se decide dentro de Business Central.';
                }
                field(RemoteApprovalMaxAmount; Rec."Remote Approval Max Amount")
                {
                    ToolTip = 'Por encima de este importe sólo se aprueba dentro de Business Central. 0 = sin límite. Los cambios de cuentas bancarias nunca se aprueban fuera.';
                }
            }
            group(Protection)
            {
                Caption = 'Protección y diario';
                field(ProtectBankData; Rec."Protect Bank Data")
                {
                    ToolTip = 'Sólo quien tiene KFA BANK SENSITIVE cambia cuentas, CLABE y SWIFT de proveedores y de tus bancos. Los demás piden el cambio con una solicitud.';
                }
                field(JournalTemplateName; Rec."Journal Template Name")
                {
                    ToolTip = 'Libro del diario donde se proponen comisiones, IVA de comisiones, intereses e ISR retenido.';
                }
                field(JournalBatchName; Rec."Journal Batch Name")
                {
                    ToolTip = 'Sección del diario (de fábrica: KFA-BANCOS).';
                }
                field(DefaultsVersion; Rec."Defaults Version")
                {
                    ToolTip = 'Versión de la configuración inicial cargada.';
                    Editable = false;
                }
                field(DefaultsLoadedAt; Rec."Defaults Loaded At")
                {
                    ToolTip = 'Cuándo se cargó la configuración inicial.';
                    Editable = false;
                }
                field(DefaultsLoadedBy; Rec."Defaults Loaded By")
                {
                    ToolTip = 'Quién cargó la configuración inicial.';
                    Editable = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(LoadDefaults)
            {
                Caption = 'Cargar configuración inicial';
                ToolTip = 'Carga bancos de México, reglas de conceptos, niveles de aprobación, el diario KFA-BANCOS y te asigna KFA ADMIN. No borra lo que ya configuraste.';
                Image = Setup;

                trigger OnAction()
                var
                    Defaults: Codeunit "KFA Defaults";
                begin
                    Defaults.Load(false);
                    Defaults.AssignAdminToCurrentUser();
                    CurrPage.Update(false);
                    UpdateState();
                    Message(LoadedMsg);
                end;
            }
            action(ResetDefaults)
            {
                Caption = 'Restablecer valores de fábrica';
                ToolTip = 'Vuelve a poner los umbrales, modelos y direcciones de fábrica. No borra bancos, reglas ni aprobadores.';
                Image = Restore;

                trigger OnAction()
                var
                    Defaults: Codeunit "KFA Defaults";
                begin
                    if not Confirm(ResetQst, false) then
                        exit;
                    Defaults.Load(true);
                    CurrPage.Update(false);
                    UpdateState();
                end;
            }
            action(TestConnection)
            {
                Caption = 'Probar conexión';
                ToolTip = 'Comprueba que la IA responde con la llave capturada.';
                Image = TestDatabase;

                trigger OnAction()
                var
                    AIReader: Codeunit "KFA AI Reader";
                begin
                    Message(AIReader.TestConnection());
                end;
            }
            action(GetMailboxAddress)
            {
                Caption = 'Dirección para reenviar';
                ToolTip = 'Pide al servicio KOSMOS la dirección a la que reenvías facturas@ y programa la revisión del correo cada 10 minutos.';
                Image = MailSetup;

                trigger OnAction()
                var
                    MailboxPull: Codeunit "KFA Mailbox Pull";
                begin
                    MailboxPull.ShowAddress();
                    CurrPage.Update(false);
                end;
            }
            action(AssignAdmin)
            {
                Caption = 'Asignarme KFA ADMIN';
                ToolTip = 'Te asigna el conjunto de permisos KFA ADMIN en esta empresa (necesitas poder administrar permisos).';
                Image = Permission;

                trigger OnAction()
                var
                    Defaults: Codeunit "KFA Defaults";
                begin
                    if Defaults.AssignAdminToCurrentUser() then
                        Message(AdminMsg)
                    else
                        Message(NoAdminMsg);
                end;
            }
            action(VerifyAudit)
            {
                Caption = 'Verificar bitácora';
                ToolTip = 'Recorre la bitácora encadenada y confirma que nadie la alteró.';
                Image = CheckList;

                trigger OnAction()
                var
                    Audit: Codeunit "KFA Audit";
                    BrokenAt: Integer;
                begin
                    BrokenAt := Audit.VerifyChain();
                    if BrokenAt = 0 then
                        Message(AuditOkMsg)
                    else
                        Message(AuditBrokenMsg, BrokenAt);
                end;
            }
        }
        area(Navigation)
        {
            action(Banks)
            {
                Caption = 'Bancos de México';
                ToolTip = 'Catálogo de bancos por código de CLABE, con pistas para leer su formato.';
                Image = Bank;
                RunObject = page "KFA Mexican Banks";
            }
            action(Rules)
            {
                Caption = 'Reglas de conceptos';
                ToolTip = 'Cómo se clasifican comisiones, IVA, intereses, SPEI y demás, y a qué cuenta contable van.';
                Image = SetupList;
                RunObject = page "KFA Concept Rules";
            }
            action(Levels)
            {
                Caption = 'Niveles de aprobación';
                ToolTip = 'Quién aprueba y a partir de qué monto. Sin niveles, no se pide aprobación.';
                Image = Approvals;
                RunObject = page "KFA Approval Levels";
            }
            action(AgentTasks)
            {
                Caption = 'Bandeja KOSMOS AI';
                ToolTip = 'Lo que el asistente necesita que revises, con su certeza y el motivo de la duda.';
                Image = TaskList;
                RunObject = page "KFA Agent Tasks";
            }
            action(Autonomy)
            {
                Caption = 'Autonomía del asistente';
                ToolTip = 'Qué procesos ya hace solo el asistente, con qué límites, y su porcentaje de aciertos.';
                Image = Setup;
                RunObject = page "KFA Autonomy";
            }
            action(AccountGuards)
            {
                Caption = 'Cuentas protegidas';
                ToolTip = 'Cuentas que el asistente nunca mueve directo (bancos, clientes, proveedores, IVA).';
                Image = Lock;
                RunObject = page "KFA Account Guards";
            }
            action(ApproverContacts)
            {
                Caption = 'Canales de los aprobadores';
                ToolTip = 'Por dónde le llega a cada aprobador la solicitud: correo, WhatsApp, Telegram, Slack, Google Chat, Teams o portal.';
                Image = ContactPerson;
                RunObject = page "KFA Approver Contacts";
            }
            action(Mailbox)
            {
                Caption = 'Buzón único';
                ToolTip = 'Todo lo que llega a facturas@: facturas, notas de crédito y complementos de proveedores, y lo que se archivó.';
                Image = Import;
                RunObject = page "KFA Mailbox";
            }
            action(VendorComplements)
            {
                Caption = 'Complementos de pago de proveedores';
                ToolTip = 'Pagos a facturas a crédito (PPD) que esperan el complemento del proveedor.';
                Image = Documents;
                RunObject = page "KFA Vendor Complements";
            }
            action(AuditLog)
            {
                Caption = 'Bitácora';
                ToolTip = 'Registro inalterable de lecturas, conciliaciones, aprobaciones y cambios de cuentas.';
                Image = Log;
                RunObject = page "KFA Audit Log";
            }
        }
        area(Promoted)
        {
            actionref(LoadDefaults_Promoted; LoadDefaults) { }
            actionref(TestConnection_Promoted; TestConnection) { }
            actionref(Levels_Promoted; Levels) { }
            actionref(AgentTasks_Promoted; AgentTasks) { }
        }
    }

    var
        EditionText: Text;
        LicenseKeyText: Text;
        ClaudeKeyText: Text;
        AzureKeyText: Text;
        CompatibleKeyText: Text;
        DefaultsLoaded: Boolean;
        AIReady: Boolean;
        ApproversReady: Boolean;
        BankAccountsReady: Boolean;
        IsComplete: Boolean;
        UsesService: Boolean;
        UsesClaude: Boolean;
        UsesAzure: Boolean;
        UsesCompatible: Boolean;
        UsesDeepSeek: Boolean;
        DeepSeekWarningTxt: Label 'KOSMOS TEK no recomienda DeepSeek. Guarda y procesa tu información en servidores en China y su uso es decisión y responsabilidad exclusiva de tu empresa en todo momento (términos y condiciones, cláusula 4).';
        LoadedMsg: Label 'Listo. Se cargó la configuración inicial. Revisa los niveles de aprobación y captura la llave de la IA.';
        ResetQst: Label '¿Restablecer umbrales, modelos y direcciones a los valores de fábrica?';
        AdminMsg: Label 'Tienes KFA ADMIN en esta empresa.';
        NoAdminMsg: Label 'No tienes permiso para asignar permisos. Pide a tu administrador de Business Central que te asigne KFA ADMIN.';
        AuditOkMsg: Label 'La bitácora está íntegra.';
        AuditBrokenMsg: Label 'La bitácora se alteró a partir del movimiento %1. Avisa a auditoría interna.', Comment = '%1 = movimiento';
        StoredTok: Label '••••••••', Locked = true;

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
        Rec.GetRecordOnce();
        UpdateState();
    end;

    trigger OnAfterGetRecord()
    begin
        UpdateState();
    end;

    local procedure UpdateState()
    var
        ApprovalLevel: Record "KFA Approval Level";
        BankAccount: Record "Bank Account";
    begin
        EditionText := Rec.Edition();
        IsComplete := Rec.IsCompleteEdition();
        UsesService := Rec."AI Provider" = Rec."AI Provider"::"KOSMOS Service";
        UsesClaude := false;
        UsesAzure := false;
#if KOSMOS_COMPLETA
        UsesClaude := Rec."AI Provider" = Rec."AI Provider"::Claude;
        UsesAzure := Rec."AI Provider" = Rec."AI Provider"::"Azure OpenAI";
        UsesDeepSeek := Rec."AI Provider" = Rec."AI Provider"::DeepSeek;
#endif
        UsesCompatible := Rec.UsesCompatibleApi();
        DefaultsLoaded := Rec."Defaults Version" > 0;
        if UsesService then
            AIReady := Rec.HasLicenseKey()
        else
            AIReady := Rec.HasClaudeKey() or Rec.HasAzureKey() or Rec.HasCompatibleKey() or Rec.IsLocalProvider();
        ApprovalLevel.SetFilter("Approver User ID", '<>%1', '');
        ApproversReady := not ApprovalLevel.IsEmpty();
        BankAccount.SetFilter(IBAN, '<>%1', '');
        BankAccountsReady := not BankAccount.IsEmpty();
        LicenseKeyText := '';
        ClaudeKeyText := '';
        AzureKeyText := '';
        if Rec.HasLicenseKey() then
            LicenseKeyText := StoredTok;
        if Rec.HasClaudeKey() then
            ClaudeKeyText := StoredTok;
        if Rec.HasAzureKey() then
            AzureKeyText := StoredTok;
        CompatibleKeyText := '';
        if Rec.HasCompatibleKey() then
            CompatibleKeyText := StoredTok;
    end;
}

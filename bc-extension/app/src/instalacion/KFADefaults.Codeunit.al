/// <summary>
/// Configuración inicial: valores por defecto, catálogo de bancos, reglas de conceptos, niveles de aprobación,
/// sección del diario y permisos del administrador. Se ejecuta al instalar, al actualizar y con el botón
/// «Cargar configuración inicial». Nunca pisa lo que el cliente cambió, salvo que pida restablecer.
/// Cada elemento tiene la versión en que se introdujo: al actualizar sólo se agrega lo nuevo de esa versión.
/// </summary>
codeunit 50502 "KFA Defaults"
{
    Permissions = tabledata "KFA Setup" = rim,
                  tabledata "KFA Mexican Bank" = rim,
                  tabledata "KFA Concept Rule" = rim,
                  tabledata "KFA Approval Level" = ri,
                  tabledata "KFA Autonomy" = ri,
                  tabledata "KFA Account Guard" = ri,
                  tabledata "Job Queue Entry" = rim,
                  tabledata "KFA Sensitive Access" = ri,
                  tabledata "KBA AI Setup" = rim;

    var
        CurrentVersion: Integer;
        StoredVersion: Integer;
        ResetAll: Boolean;
        ServiceUrlTok: Label 'https://fiscal-ai.kosmostek.com', Locked = true;
#if KOSMOS_COMPLETA
        ClaudeUrlTok: Label 'https://api.anthropic.com/v1/messages', Locked = true;
        ReadingModelTok: Label 'claude-sonnet-5-5', Locked = true;
        SuggestionModelTok: Label 'claude-sonnet-5-5', Locked = true;
        ExceptionModelTok: Label 'claude-opus-5-5', Locked = true;
        ClaudeHeaderTok: Label 'x-api-key', Locked = true;
        AzureVersionTok: Label '2024-10-21', Locked = true;
#endif
        BatchTok: Label 'KFA-BANCOS', Locked = true;
        BatchDescriptionLbl: Label 'KOSMOS Fiscal AI: comisiones e intereses bancarios';
        LoadedTok: Label 'Versión %1, restablecer: %2', Locked = true;
        BankGuardLbl: Label 'Cuenta de banco: se mueve con movimientos bancarios';
        ReceivablesGuardLbl: Label 'Clientes: se mueve con facturas y cobros';
        PayablesGuardLbl: Label 'Proveedores: se mueve con facturas y pagos';
        EmployeeGuardLbl: Label 'Empleados: se mueve con gastos y reembolsos';
        VatGuardLbl: Label 'IVA: lo calcula la configuración de IVA, no la IA';
        JobDescriptionLbl: Label 'KOSMOS Fiscal AI: aplicar aprobaciones de correo, WhatsApp y otros canales';
        CollectionsJobLbl: Label 'KOSMOS Fiscal AI: cobranza y complementos de pago';
        AdminRoleTok: Label 'KFA ADMIN', Locked = true;

    /// <summary>Carga lo que falte. Con ResetValues = true además devuelve umbrales y modelos a sus valores por defecto.</summary>
    procedure Load(ResetValues: Boolean)
    var
        Setup: Record "KFA Setup";
        Audit: Codeunit "KFA Audit";
    begin
        CurrentVersion := 5;
        ResetAll := ResetValues;
        Setup.GetRecordOnce();
        StoredVersion := Setup."Defaults Version";
        if ResetAll then
            StoredVersion := 0;

        LoadSetup(Setup);
        LoadBanks();
        LoadConceptRules();
        LoadApprovalLevels();
        LoadSensitiveAccess();
        LoadAutonomy();
        LoadAccountGuards();
        EnsureApprovalJob();
        EnsureCollectionsJob();
        EnsureJournalBatch(Setup);
        LoadAssistant();

        Setup."Defaults Version" := CurrentVersion;
        Setup."Defaults Loaded At" := CurrentDateTime();
        Setup."Defaults Loaded By" := CopyStr(UserId(), 1, MaxStrLen(Setup."Defaults Loaded By"));
        Setup.Modify();
        Audit.Log('CONFIGURACION_INICIAL', Setup.TableCaption(), '', StrSubstNo(LoadedTok, CurrentVersion, ResetAll));
    end;

    /// <summary>
    /// Kosmo usa la IA de KOSMOS Fiscal AI (una sola configuración, mismos términos) con un tope mensual de tokens. Si la empresa
    /// ya eligió otro proveedor para el asistente, no se toca.
    /// </summary>
    local procedure LoadAssistant()
    var
        AssistantAISetup: Record "KBA AI Setup";
    begin
        if not AssistantAISetup.Get() then begin
            AssistantAISetup.Init();
            AssistantAISetup.Insert();
        end;
        if (AssistantAISetup.Provider <> AssistantAISetup.Provider::"None") and not ResetAll then
            exit;
        AssistantAISetup.Provider := AssistantAISetup.Provider::"KOSMOS Fiscal AI";
        AssistantAISetup.Enabled := true;
        if AssistantAISetup."Monthly Token Limit" = 0 then
            AssistantAISetup."Monthly Token Limit" := 300000;
        if AssistantAISetup."Max Answer Tokens" = 0 then
            AssistantAISetup."Max Answer Tokens" := 800;
        AssistantAISetup.Modify();
    end;

    local procedure LoadSetup(var Setup: Record "KFA Setup")
    var
        DefaultSetup: Record "KFA Setup";
    begin
        if (Setup."Service URL" = '') or ResetAll then
            Setup."Service URL" := ServiceUrlTok;
#if KOSMOS_COMPLETA
        if (Setup."Claude Endpoint" = '') or ResetAll then
            Setup."Claude Endpoint" := ClaudeUrlTok;
        if (Setup."Reading Model" = '') or ResetAll then
            Setup."Reading Model" := ReadingModelTok;
        if (Setup."Suggestion Model" = '') or ResetAll then
            Setup."Suggestion Model" := SuggestionModelTok;
        if (Setup."Exception Model" = '') or ResetAll then
            Setup."Exception Model" := ExceptionModelTok;
        if (Setup."Claude Key Header" = '') or ResetAll then
            Setup."Claude Key Header" := ClaudeHeaderTok;
        if (Setup."Azure OpenAI API Version" = '') or ResetAll then
            Setup."Azure OpenAI API Version" := AzureVersionTok;
#endif
        // Versión 3: ajuste de diferencias pequeñas (apagado sólo si la empresa lo puso en 0 después).
        if (StoredVersion < 3) and (Setup."Max Difference Amount" = 0) then
            Setup."Max Difference Amount" := 1;
        // Versión 4: cobranza y complementos de pago (detener pagos a proveedores queda apagado de fábrica).
        if StoredVersion < 4 then begin
            if Setup."Reminder Days Before Due" = 0 then
                Setup."Reminder Days Before Due" := 3;
            if Setup."Late Customer Days" = 0 then
                Setup."Late Customer Days" := 5;
            if Setup."Overdue Reminder Every (Days)" = 0 then
                Setup."Overdue Reminder Every (Days)" := 7;
            if Setup."Vendor Complement Ask Days" = 0 then
                Setup."Vendor Complement Ask Days" := 10;
        end;
        // Versión 5: cuentas por pagar sin captura.
        if (StoredVersion < 5) and (Setup."AP Amount Tolerance" = 0) then
            Setup."AP Amount Tolerance" := 1;
        if not ResetAll then
            exit;
        DefaultSetup.Init();
        Setup."Reading Threshold %" := DefaultSetup."Reading Threshold %";
        Setup."Auto Match Threshold %" := DefaultSetup."Auto Match Threshold %";
        Setup."Suggest Threshold %" := DefaultSetup."Suggest Threshold %";
        Setup."Auto Match Enabled" := DefaultSetup."Auto Match Enabled";
        Setup."Max Auto Amount" := DefaultSetup."Max Auto Amount";
        Setup."Date Tolerance (Days)" := DefaultSetup."Date Tolerance (Days)";
        Setup."Max Difference Amount" := DefaultSetup."Max Difference Amount";
        Setup."Reminder Days Before Due" := DefaultSetup."Reminder Days Before Due";
        Setup."Late Customer Days" := DefaultSetup."Late Customer Days";
        Setup."Overdue Reminder Every (Days)" := DefaultSetup."Overdue Reminder Every (Days)";
        Setup."Vendor Complement Ask Days" := DefaultSetup."Vendor Complement Ask Days";
        Setup."Vendor Complement Block Days" := DefaultSetup."Vendor Complement Block Days";
        Setup."AP Amount Tolerance" := DefaultSetup."AP Amount Tolerance";
        Setup."Protect Bank Data" := DefaultSetup."Protect Bank Data";
        Setup."Request Timeout (ms)" := DefaultSetup."Request Timeout (ms)";
    end;

    /// <summary>Bancos por clave de 3 dígitos de la CLABE. Las pistas ayudan a la IA con formatos conocidos.</summary>
    local procedure LoadBanks()
    begin
        AddBank(1, '002', 'Banamex', 'Banco Nacional de México', '');
        AddBank(1, '012', 'BBVA', 'BBVA México', 'Puede mostrar dos saldos por renglón (operación y liquidación): usa el de liquidación como saldo.');
        AddBank(1, '014', 'Santander', 'Banco Santander México', '');
        AddBank(1, '021', 'HSBC', 'HSBC México', '');
        AddBank(1, '030', 'BanBajío', 'Banco del Bajío', '');
        AddBank(1, '036', 'Inbursa', 'Banco Inbursa', '');
        AddBank(1, '042', 'Mifel', 'Banca Mifel', '');
        AddBank(1, '044', 'Scotiabank', 'Scotiabank Inverlat', '');
        AddBank(1, '058', 'Banregio', 'Banco Regional', '');
        AddBank(1, '059', 'Invex', 'Banco Invex', '');
        AddBank(1, '062', 'Afirme', 'Banca Afirme', '');
        AddBank(1, '072', 'Banorte', 'Banco Mercantil del Norte', '');
        AddBank(1, '112', 'Monex', 'Banco Monex', '');
        AddBank(1, '113', 'Ve por Más', 'Banco Ve por Más', '');
        AddBank(1, '127', 'Azteca', 'Banco Azteca', '');
        AddBank(1, '132', 'Multiva', 'Banco Multiva', '');
        AddBank(1, '136', 'Intercam', 'Intercam Banco', '');
        AddBank(1, '137', 'BanCoppel', 'BanCoppel', '');
        AddBank(1, '145', 'Banco Base', 'Banco Base', '');
        AddBank(1, '646', 'STP', 'Sistema de Transferencias y Pagos STP', 'Los movimientos suelen traer clave de rastreo SPEI: úsala como referencia.');
    end;

    local procedure AddBank(Since: Integer; BankCode: Code[10]; ShortName: Text[30]; BankName: Text[100]; Hint: Text[250])
    var
        MexicanBank: Record "KFA Mexican Bank";
    begin
        if MexicanBank.Get(BankCode) then begin
            if ResetAll then begin
                MexicanBank."Short Name" := ShortName;
                MexicanBank.Name := BankName;
                MexicanBank."Reading Hint" := Hint;
                MexicanBank.Modify();
            end;
            exit;
        end;
        if Since <= StoredVersion then
            exit; // el cliente lo borró a propósito
        MexicanBank.Init();
        MexicanBank."Code" := BankCode;
        MexicanBank."Short Name" := ShortName;
        MexicanBank.Name := BankName;
        MexicanBank."Reading Hint" := Hint;
        MexicanBank.Insert();
    end;

    /// <summary>
    /// Reglas de concepto. La cuenta SAT es sólo referencia (código agrupador); la cuenta contable la elige el
    /// contador de cada empresa en la página de reglas.
    /// </summary>
    local procedure LoadConceptRules()
    var
        ConceptType: Enum "KFA Concept Type";
    begin
        AddRule(1, 'IVA-COMISION', 'IVA COM', ConceptType::"VAT on Fee", 10, '118.01');
        AddRule(1, 'IVA-POR-COMISION', 'IVA POR COMISION', ConceptType::"VAT on Fee", 10, '118.01');
        AddRule(1, 'COMISION', 'COMISION', ConceptType::"Bank Fee", 20, '701.10');
        AddRule(1, 'ANUALIDAD', 'ANUALIDAD', ConceptType::"Bank Fee", 20, '701.10');
        AddRule(1, 'ISR-RETENIDO', 'ISR RET', ConceptType::"Withheld ISR", 15, '113.02');
        AddRule(1, 'INTERESES', 'INTERES', ConceptType::Interest, 30, '702.01');
        AddRule(1, 'SPEI-RECIBIDO', 'SPEI RECIBIDO', ConceptType::"SPEI In", 50, '');
        AddRule(1, 'SPEI-ENVIADO', 'SPEI ENVIADO', ConceptType::"SPEI Out", 50, '');
        AddRule(1, 'DEPOSITO-TPV', 'TPV', ConceptType::"Card Deposit", 60, '');
        AddRule(1, 'CHEQUE', 'CHEQUE', ConceptType::Check, 60, '');
        AddRule(1, 'TRASPASO', 'TRASPASO', ConceptType::"Own Transfer", 70, '');
        AddRule(1, 'NOMINA', 'NOMINA', ConceptType::Payroll, 70, '');
        AddRule(1, 'SAT', 'PAGO REFERENCIADO SAT', ConceptType::Tax, 40, '');
    end;

    local procedure AddRule(Since: Integer; RuleCode: Code[20]; Contains: Text[100]; ConceptType: Enum "KFA Concept Type"; RulePriority: Integer; SatHint: Text[30])
    var
        ConceptRule: Record "KFA Concept Rule";
    begin
        if ConceptRule.Get(RuleCode) then begin
            if ResetAll then begin
                ConceptRule."Text Contains" := Contains;
                ConceptRule."Concept Type" := ConceptType;
                ConceptRule.Priority := RulePriority;
                ConceptRule."SAT Account Hint" := SatHint;
                ConceptRule.Enabled := true;
                ConceptRule.Modify();
            end;
            exit;
        end;
        if Since <= StoredVersion then
            exit;
        ConceptRule.Init();
        ConceptRule."Code" := RuleCode;
        ConceptRule."Text Contains" := Contains;
        ConceptRule."Concept Type" := ConceptType;
        ConceptRule.Priority := RulePriority;
        ConceptRule."SAT Account Hint" := SatHint;
        ConceptRule.Enabled := true;
        ConceptRule.Insert();
    end;

    /// <summary>
    /// Por defecto sólo se pide aprobación donde hay riesgo real: conciliaciones desde $100,000 y todo cambio de
    /// cuenta bancaria de proveedor. Lecturas con dudas: las valida un revisor, sin aprobación adicional.
    /// </summary>
    local procedure LoadApprovalLevels()
    var
        ApprovalType: Enum "KFA Approval Type";
    begin
        if StoredVersion >= 1 then
            exit;
        AddLevel(ApprovalType::Reconciliation, 1, 100000, 'Conciliaciones grandes');
        AddLevel(ApprovalType::"Bank Account Change", 1, 0, 'Todo cambio de cuenta de proveedor');
    end;

    local procedure AddLevel(ApprovalType: Enum "KFA Approval Type"; LevelNo: Integer; MinAmount: Decimal; LevelDescription: Text[100])
    var
        ApprovalLevel: Record "KFA Approval Level";
    begin
        if ApprovalLevel.Get(ApprovalType, LevelNo) then
            exit;
        ApprovalLevel.Init();
        ApprovalLevel."Approval Type" := ApprovalType;
        ApprovalLevel."Level No." := LevelNo;
        ApprovalLevel."Min. Amount" := MinAmount;
        ApprovalLevel.Description := LevelDescription;
        ApprovalLevel.Insert();
    end;

    local procedure LoadSensitiveAccess()
    var
        SensitiveAccess: Record "KFA Sensitive Access";
    begin
        if SensitiveAccess.IsEmpty() then begin
            SensitiveAccess.Init();
            SensitiveAccess.Insert();
        end;
    end;

    /// <summary>
    /// Autonomía por proceso: todo empieza aprendiendo. Los procesos que mueven dinero o cierran periodos nunca se
    /// gradúan solos (un administrador debe decidirlo).
    /// </summary>
    local procedure LoadAutonomy()
    var
        Process: Enum "KFA Agent Process";
    begin
        AddAutonomy(Process::"Bank Statement", 100, 50000, 5, true);
        AddAutonomy(Process::"CFDI Audit", 200, 0, 5, true);
        AddAutonomy(Process::Payables, 200, 20000, 10, true);
        AddAutonomy(Process::Collections, 100, 0, 5, true);
        AddAutonomy(Process::"Payment Complement", 200, 50000, 5, true);
        AddAutonomy(Process::Expenses, 200, 5000, 10, true);
        AddAutonomy(Process::Purchasing, 200, 0, 10, false);
        AddAutonomy(Process::"Month Close", 200, 0, 20, false);
        AddAutonomy(Process::"Vendor Onboarding", 200, 0, 20, false);
        AddAutonomy(Process::"Sales Orders", 200, 50000, 10, true);
        AddAutonomy(Process::"Cash Flow", 200, 0, 20, false);
        AddAutonomy(Process::"Fraud Watch", 200, 0, 0, false);
    end;

    local procedure AddAutonomy(Process: Enum "KFA Agent Process"; RequiredStreak: Integer; MaxAmount: Decimal; SamplePct: Decimal; AutoGraduation: Boolean)
    var
        Autonomy: Record "KFA Autonomy";
        AutonomyMgt: Codeunit "KFA Autonomy Mgt";
    begin
        if Autonomy.Get(Process) then
            exit;
        Autonomy.Init();
        Autonomy.Process := Process;
        Autonomy.Mode := Autonomy.Mode::Learning;
        Autonomy."Required Streak" := RequiredStreak;
        Autonomy."Max Auto Amount" := MaxAmount;
        Autonomy."Sample %" := SamplePct;
        Autonomy."Allow Auto Graduation" := AutoGraduation;
        Autonomy."AI Fingerprint" := AutonomyMgt.CurrentFingerprint();
        Autonomy.Insert();
    end;

    /// <summary>Protege las cuentas de control de la configuración contable estándar de la empresa.</summary>
    local procedure LoadAccountGuards()
    var
        BankAccountPostingGroup: Record "Bank Account Posting Group";
        CustomerPostingGroup: Record "Customer Posting Group";
        VendorPostingGroup: Record "Vendor Posting Group";
        EmployeePostingGroup: Record "Employee Posting Group";
        VATPostingSetup: Record "VAT Posting Setup";
    begin
        if BankAccountPostingGroup.FindSet() then
            repeat
                AddGuard(BankAccountPostingGroup."G/L Account No.", BankGuardLbl);
            until BankAccountPostingGroup.Next() = 0;
        if CustomerPostingGroup.FindSet() then
            repeat
                AddGuard(CustomerPostingGroup."Receivables Account", ReceivablesGuardLbl);
            until CustomerPostingGroup.Next() = 0;
        if VendorPostingGroup.FindSet() then
            repeat
                AddGuard(VendorPostingGroup."Payables Account", PayablesGuardLbl);
            until VendorPostingGroup.Next() = 0;
        if EmployeePostingGroup.FindSet() then
            repeat
                AddGuard(EmployeePostingGroup."Payables Account", EmployeeGuardLbl);
            until EmployeePostingGroup.Next() = 0;
        if VATPostingSetup.FindSet() then
            repeat
                AddGuard(VATPostingSetup."Sales VAT Account", VatGuardLbl);
                AddGuard(VATPostingSetup."Purchase VAT Account", VatGuardLbl);
                AddGuard(VATPostingSetup."Sales VAT Unreal. Account", VatGuardLbl);
                AddGuard(VATPostingSetup."Purch. VAT Unreal. Account", VatGuardLbl);
            until VATPostingSetup.Next() = 0;
    end;

    local procedure AddGuard(AccountNo: Code[20]; Reason: Text[100])
    var
        AccountGuard: Record "KFA Account Guard";
    begin
        if (AccountNo = '') or AccountGuard.Get(AccountNo) then
            exit;
        AccountGuard.Init();
        AccountGuard."G/L Account No." := AccountNo;
        AccountGuard.Reason := Reason;
        AccountGuard."Loaded By Default" := true;
        AccountGuard.Insert();
    end;

    /// <summary>Programa en la cola de proyectos la aplicación de aprobaciones remotas cada 5 minutos.</summary>
    local procedure EnsureApprovalJob()
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        if GetExecutionContext() <> ExecutionContext::Normal then
            exit; // al instalar o actualizar no se programan tareas; se hace con el botón de configuración inicial
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"KFA Remote Approval Mgt");
        if not JobQueueEntry.IsEmpty() then
            exit;
        JobQueueEntry.Init();
        JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Codeunit;
        JobQueueEntry."Object ID to Run" := Codeunit::"KFA Remote Approval Mgt";
        JobQueueEntry.Description := JobDescriptionLbl;
        JobQueueEntry."Recurring Job" := true;
        JobQueueEntry."No. of Minutes between Runs" := 5;
        JobQueueEntry."Run on Mondays" := true;
        JobQueueEntry."Run on Tuesdays" := true;
        JobQueueEntry."Run on Wednesdays" := true;
        JobQueueEntry."Run on Thursdays" := true;
        JobQueueEntry."Run on Fridays" := true;
        JobQueueEntry."Run on Saturdays" := true;
        JobQueueEntry."Run on Sundays" := true;
        Codeunit.Run(Codeunit::"Job Queue - Enqueue", JobQueueEntry);
    end;

    /// <summary>Programa una vez al día la revisión de cobranza y complementos de pago.</summary>
    local procedure EnsureCollectionsJob()
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        if GetExecutionContext() <> ExecutionContext::Normal then
            exit;
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"KFA Collections Mgt");
        if not JobQueueEntry.IsEmpty() then
            exit;
        JobQueueEntry.Init();
        JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Codeunit;
        JobQueueEntry."Object ID to Run" := Codeunit::"KFA Collections Mgt";
        JobQueueEntry.Description := CollectionsJobLbl;
        JobQueueEntry."Recurring Job" := true;
        JobQueueEntry."No. of Minutes between Runs" := 1440;
        JobQueueEntry."Starting Time" := 070000T;
        JobQueueEntry."Run on Mondays" := true;
        JobQueueEntry."Run on Tuesdays" := true;
        JobQueueEntry."Run on Wednesdays" := true;
        JobQueueEntry."Run on Thursdays" := true;
        JobQueueEntry."Run on Fridays" := true;
        JobQueueEntry."Run on Saturdays" := true;
        JobQueueEntry."Run on Sundays" := true;
        Codeunit.Run(Codeunit::"Job Queue - Enqueue", JobQueueEntry);
    end;

    /// <summary>Crea la sección KFA-BANCOS en el primer libro general (para comisiones e intereses).</summary>
    local procedure EnsureJournalBatch(var Setup: Record "KFA Setup")
    var
        GenJournalTemplate: Record "Gen. Journal Template";
        GenJournalBatch: Record "Gen. Journal Batch";
    begin
        if (Setup."Journal Template Name" <> '') and (Setup."Journal Batch Name" <> '') then
            exit;
        GenJournalTemplate.SetRange(Type, GenJournalTemplate.Type::General);
        GenJournalTemplate.SetRange(Recurring, false);
        if not GenJournalTemplate.FindFirst() then
            exit;
        if not GenJournalBatch.Get(GenJournalTemplate.Name, BatchTok) then begin
            GenJournalBatch.Init();
            GenJournalBatch."Journal Template Name" := GenJournalTemplate.Name;
            GenJournalBatch.Name := BatchTok;
            GenJournalBatch.Description := BatchDescriptionLbl;
            GenJournalBatch.Insert(true);
        end;
        Setup."Journal Template Name" := GenJournalTemplate.Name;
        Setup."Journal Batch Name" := BatchTok;
    end;

    /// <summary>Asigna KFA ADMIN al usuario actual en esta empresa, si tiene permiso para asignar permisos.</summary>
    procedure AssignAdminToCurrentUser(): Boolean
    var
        AccessControl: Record "Access Control";
        Audit: Codeunit "KFA Audit";
        CurrentModule: ModuleInfo;
    begin
        if not AccessControl.WritePermission() then
            exit(false);
        NavApp.GetCurrentModuleInfo(CurrentModule);
        AccessControl.SetRange("User Security ID", UserSecurityId());
        AccessControl.SetRange("Role ID", AdminRoleTok);
        AccessControl.SetRange("Company Name", CompanyName());
        if not AccessControl.IsEmpty() then
            exit(true);
        AccessControl.Init();
        AccessControl."User Security ID" := UserSecurityId();
        AccessControl."Role ID" := AdminRoleTok;
        AccessControl."Company Name" := CopyStr(CompanyName(), 1, MaxStrLen(AccessControl."Company Name"));
        AccessControl.Scope := AccessControl.Scope::System;
        AccessControl."App ID" := CurrentModule.Id();
        AccessControl.Insert(true);
        Audit.Log('ASIGNAR_ADMIN', AccessControl.TableCaption(), AdminRoleTok, CompanyName());
        exit(true);
    end;
}

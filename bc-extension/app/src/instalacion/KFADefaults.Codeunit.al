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
                  tabledata "KFA Sensitive Access" = ri;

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
        AdminRoleTok: Label 'KFA ADMIN', Locked = true;

    /// <summary>Carga lo que falte. Con ResetValues = true además devuelve umbrales y modelos a sus valores por defecto.</summary>
    procedure Load(ResetValues: Boolean)
    var
        Setup: Record "KFA Setup";
        Audit: Codeunit "KFA Audit";
    begin
        CurrentVersion := 1;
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
        EnsureJournalBatch(Setup);

        Setup."Defaults Version" := CurrentVersion;
        Setup."Defaults Loaded At" := CurrentDateTime();
        Setup."Defaults Loaded By" := CopyStr(UserId(), 1, MaxStrLen(Setup."Defaults Loaded By"));
        Setup.Modify();
        Audit.Log('CONFIGURACION_INICIAL', Setup.TableCaption(), '', StrSubstNo(LoadedTok, CurrentVersion, ResetAll));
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
        if not ResetAll then
            exit;
        DefaultSetup.Init();
        Setup."Reading Threshold %" := DefaultSetup."Reading Threshold %";
        Setup."Auto Match Threshold %" := DefaultSetup."Auto Match Threshold %";
        Setup."Suggest Threshold %" := DefaultSetup."Suggest Threshold %";
        Setup."Auto Match Enabled" := DefaultSetup."Auto Match Enabled";
        Setup."Max Auto Amount" := DefaultSetup."Max Auto Amount";
        Setup."Date Tolerance (Days)" := DefaultSetup."Date Tolerance (Days)";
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

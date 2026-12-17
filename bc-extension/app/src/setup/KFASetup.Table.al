/// <summary>
/// Configuración de KOSMOS Fiscal AI (un registro por empresa). Los secretos (licencia y llaves de IA) no se guardan
/// aquí: viven cifrados en IsolatedStorage con alcance de módulo, y sólo los ve el código de esta extensión.
/// </summary>
table 50500 "KFA Setup"
{
    Caption = 'Configuración de KOSMOS Fiscal AI';
    DataClassification = CustomerContent;
    DrillDownPageId = "KFA Setup";
    LookupPageId = "KFA Setup";

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Clave primaria';
        }
        field(10; "AI Provider"; Enum "KFA AI Provider")
        {
            Caption = 'Proveedor de IA';

            trigger OnValidate()
            begin
                SetCompatibleDefaults();
            end;
        }
        field(11; "Service URL"; Text[250])
        {
            Caption = 'URL del servicio KOSMOS';
            ExtendedDatatype = URL;

            trigger OnValidate()
            begin
                "Service URL" := CopyStr("Service URL".TrimEnd('/'), 1, MaxStrLen("Service URL"));
                CheckHttps("Service URL");
            end;
        }
        field(12; "Request Timeout (ms)"; Integer)
        {
            Caption = 'Tiempo de espera de la IA (ms)';
            InitValue = 300000;
            MinValue = 30000;
            MaxValue = 600000;
        }
        field(20; "Claude Endpoint"; Text[250])
        {
            Caption = 'Endpoint de Claude';
            ExtendedDatatype = URL;

            trigger OnValidate()
            begin
                CheckHttps("Claude Endpoint");
            end;
        }
        field(21; "Reading Model"; Text[80])
        {
            Caption = 'Modelo para leer estados de cuenta';
        }
        field(22; "Suggestion Model"; Text[80])
        {
            Caption = 'Modelo para sugerir conciliaciones';
        }
        field(23; "Exception Model"; Text[80])
        {
            Caption = 'Modelo para excepciones complejas';
        }
        field(24; "Claude Key Header"; Text[50])
        {
            Caption = 'Encabezado de la llave de Claude';
        }
        field(25; "Azure OpenAI Endpoint"; Text[250])
        {
            Caption = 'Endpoint de Azure OpenAI';
            ExtendedDatatype = URL;

            trigger OnValidate()
            begin
                "Azure OpenAI Endpoint" := CopyStr("Azure OpenAI Endpoint".TrimEnd('/'), 1, MaxStrLen("Azure OpenAI Endpoint"));
                CheckHttps("Azure OpenAI Endpoint");
            end;
        }
        field(26; "Azure OpenAI Deployment"; Text[100])
        {
            Caption = 'Implementación (deployment) de Azure OpenAI';
        }
        field(27; "Azure OpenAI API Version"; Text[30])
        {
            Caption = 'Versión de la API de Azure OpenAI';
        }
        field(30; "Reading Threshold %"; Decimal)
        {
            Caption = 'Calidad mínima de lectura (%)';
            InitValue = 95;
            MinValue = 0;
            MaxValue = 100;
            DecimalPlaces = 0 : 2;
        }
        field(31; "Auto Match Threshold %"; Decimal)
        {
            Caption = 'Certeza para conciliar solo (%)';
            InitValue = 90;
            MinValue = 50;
            MaxValue = 100;
            DecimalPlaces = 0 : 2;
        }
        field(32; "Suggest Threshold %"; Decimal)
        {
            Caption = 'Certeza para proponer (%)';
            InitValue = 60;
            MinValue = 0;
            MaxValue = 100;
            DecimalPlaces = 0 : 2;
        }
        field(33; "Auto Match Enabled"; Boolean)
        {
            Caption = 'Conciliar automáticamente';
            InitValue = true;
        }
        field(34; "Max Auto Amount"; Decimal)
        {
            Caption = 'Importe máximo para conciliar solo';
            AutoFormatType = 1;
            MinValue = 0;
            InitValue = 50000;
        }
        field(35; "Date Tolerance (Days)"; Integer)
        {
            Caption = 'Tolerancia de fechas (días)';
            InitValue = 3;
            MinValue = 0;
            MaxValue = 30;
        }
        field(36; "Max Difference Amount"; Decimal)
        {
            Caption = 'Diferencia máxima a ajustar';
            AutoFormatType = 1;
            MinValue = 0;
            InitValue = 1;
        }
        field(37; "Difference G/L Account"; Code[20])
        {
            Caption = 'Cuenta para diferencias';
            TableRelation = "G/L Account" where("Account Type" = const(Posting), Blocked = const(false));
        }
        field(40; "Protect Bank Data"; Boolean)
        {
            Caption = 'Proteger datos bancarios';
            InitValue = true;
        }
        field(41; "Journal Template Name"; Code[10])
        {
            Caption = 'Libro del diario general';
            TableRelation = "Gen. Journal Template" where(Type = const(General), Recurring = const(false));
        }
        field(42; "Journal Batch Name"; Code[10])
        {
            Caption = 'Sección del diario general';
            TableRelation = "Gen. Journal Batch".Name where("Journal Template Name" = field("Journal Template Name"));
        }
        field(60; "Remote Approvals Enabled"; Boolean)
        {
            Caption = 'Aprobar fuera de Business Central';
            InitValue = true;
        }
        field(61; "Approval Link Hours"; Integer)
        {
            Caption = 'Vigencia del enlace de aprobación (horas)';
            InitValue = 72;
            MinValue = 1;
            MaxValue = 336;
        }
        field(62; "Remote Approval Max Amount"; Decimal)
        {
            Caption = 'Importe máximo para aprobar fuera (0 = sin límite)';
            AutoFormatType = 1;
            MinValue = 0;
        }
        field(63; "Agent User ID"; Code[50])
        {
            Caption = 'Usuario del asistente';
            DataClassification = EndUserIdentifiableInformation;
            TableRelation = User."User Name";
            ValidateTableRelation = false;
        }
        field(70; "Compatible Endpoint"; Text[250])
        {
            Caption = 'Dirección de la API (chat completions)';
            ExtendedDatatype = URL;

            trigger OnValidate()
            begin
                "Compatible Endpoint" := CopyStr("Compatible Endpoint".Trim(), 1, MaxStrLen("Compatible Endpoint"));
                if not IsLocalProvider() then
                    CheckHttps("Compatible Endpoint");
            end;
        }
        field(71; "Compatible Model"; Text[80])
        {
            Caption = 'Modelo';
        }
        field(72; "Data Outside MX Consent"; Boolean)
        {
            Caption = 'Acepto que DeepSeek procese mis datos en China';

            trigger OnValidate()
            var
                Audit: Codeunit "KFA Audit";
            begin
                "Consent By" := '';
                "Consent At" := 0DT;
                if "Data Outside MX Consent" then begin
                    "Consent By" := CopyStr(UserId(), 1, MaxStrLen("Consent By"));
                    "Consent At" := CurrentDateTime();
                    Audit.Log(ConsentGivenTok, TableCaption(), Format("AI Provider"), ConsentGivenTxt);
                end else
                    Audit.Log(ConsentWithdrawnTok, TableCaption(), Format("AI Provider"), ConsentWithdrawnTxt);
            end;
        }
        field(73; "Consent By"; Code[50])
        {
            Caption = 'Consentimiento de';
            Editable = false;
            DataClassification = EndUserIdentifiableInformation;
        }
        field(74; "Consent At"; DateTime)
        {
            Caption = 'Consentimiento el';
            Editable = false;
        }
        field(80; "Reminder Days Before Due"; Integer)
        {
            Caption = 'Recordar a clientes que pagan tarde (días antes del vencimiento, 0 = no)';
            InitValue = 3;
            MinValue = 0;
            MaxValue = 60;
        }
        field(81; "Late Customer Days"; Integer)
        {
            Caption = 'Cliente que paga tarde (días de atraso promedio)';
            InitValue = 5;
            MinValue = 0;
            MaxValue = 365;
        }
        field(82; "Overdue Reminder Every (Days)"; Integer)
        {
            Caption = 'Recordar facturas vencidas cada (días, 0 = no)';
            InitValue = 7;
            MinValue = 0;
            MaxValue = 90;
        }
        field(83; "Vendor Complement Block Days"; Integer)
        {
            Caption = 'Detener pagos a proveedores con complemento pendiente desde hace (días, 0 = no)';
            MinValue = 0;
            MaxValue = 365;
        }
        field(84; "Vendor Complement Ask Days"; Integer)
        {
            Caption = 'Pedir el complemento al proveedor después de (días, 0 = no)';
            InitValue = 10;
            MinValue = 0;
            MaxValue = 90;
        }
        field(85; "AP Amount Tolerance"; Decimal)
        {
            Caption = 'Tolerancia al empatar importes';
            AutoFormatType = 1;
            InitValue = 1;
            MinValue = 0;
        }
        field(86; "Mailbox Address"; Text[250])
        {
            Caption = 'Dirección para reenviar facturas@';
            Editable = false;
            ExtendedDatatype = EMail;
        }
        field(50; "Defaults Version"; Integer)
        {
            Caption = 'Versión de la configuración inicial';
            Editable = false;
        }
        field(51; "Defaults Loaded At"; DateTime)
        {
            Caption = 'Configuración inicial cargada el';
            Editable = false;
        }
        field(52; "Defaults Loaded By"; Code[50])
        {
            Caption = 'Configuración inicial cargada por';
            Editable = false;
            DataClassification = EndUserIdentifiableInformation;
        }
    }

    keys
    {
        key(PK; "Primary Key") { Clustered = true; }
    }

    var
        ConsentGivenTok: Label 'CONSENTIMIENTO_DEEPSEEK', Locked = true;
        ConsentWithdrawnTok: Label 'CONSENTIMIENTO_RETIRADO', Locked = true;
        ConsentGivenTxt: Label 'Consentimiento para que DeepSeek procese datos en China (no recomendado por KOSMOS TEK).', Locked = true;
        ConsentWithdrawnTxt: Label 'Se retiró el consentimiento para usar DeepSeek.', Locked = true;
        HttpsRequiredErr: Label 'La dirección debe empezar con https://. Business Central sólo habla con servicios cifrados.';
        LicenseKeyTok: Label 'KFA-LICENCIA', Locked = true;
        ClaudeKeyTok: Label 'KFA-CLAUDE', Locked = true;
        AzureKeyTok: Label 'KFA-AZURE-OPENAI', Locked = true;
        CompatibleKeyTok: Label 'KFA-COMPATIBLE', Locked = true;
#if KOSMOS_COMPLETA
        CompleteTok: Label 'Licencia empresarial';
#else
        LiteTok: Label 'Suscripción';
#endif

    procedure GetRecordOnce()
    begin
        if Rec.Get() then
            exit;
        Rec.Init();
        Rec.Insert();
    end;

    local procedure CheckHttps(Url: Text)
    begin
        if (Url <> '') and not Url.StartsWith('https://') then
            Error(HttpsRequiredErr);
    end;

    /// <summary>Lite: IA de KOSMOS incluida. Completa: el cliente administra su IA.</summary>
    procedure Edition(): Text
    begin
#if KOSMOS_COMPLETA
        exit(CompleteTok);
#else
        exit(LiteTok);
#endif
    end;

    procedure IsCompleteEdition(): Boolean
    begin
#if KOSMOS_COMPLETA
        exit(true);
#else
        exit(false);
#endif
    end;

    [NonDebuggable]
    procedure SetLicenseKey(NewValue: Text)
    begin
        StoreSecret(LicenseKeyTok, NewValue);
    end;

    [NonDebuggable]
    procedure GetLicenseKey(): Text
    begin
        exit(ReadSecret(LicenseKeyTok));
    end;

    procedure HasLicenseKey(): Boolean
    begin
        exit(IsolatedStorage.Contains(LicenseKeyTok, DataScope::Module));
    end;

    [NonDebuggable]
    procedure SetClaudeKey(NewValue: Text)
    begin
        StoreSecret(ClaudeKeyTok, NewValue);
    end;

    [NonDebuggable]
    procedure GetClaudeKey(): Text
    begin
        exit(ReadSecret(ClaudeKeyTok));
    end;

    procedure HasClaudeKey(): Boolean
    begin
        exit(IsolatedStorage.Contains(ClaudeKeyTok, DataScope::Module));
    end;

    [NonDebuggable]
    procedure SetAzureKey(NewValue: Text)
    begin
        StoreSecret(AzureKeyTok, NewValue);
    end;

    [NonDebuggable]
    procedure GetAzureKey(): Text
    begin
        exit(ReadSecret(AzureKeyTok));
    end;

    procedure HasAzureKey(): Boolean
    begin
        exit(IsolatedStorage.Contains(AzureKeyTok, DataScope::Module));
    end;

    [NonDebuggable]
    procedure SetCompatibleKey(NewValue: Text)
    begin
        StoreSecret(CompatibleKeyTok, NewValue);
    end;

    [NonDebuggable]
    procedure GetCompatibleKey(): Text
    begin
        exit(ReadSecret(CompatibleKeyTok));
    end;

    procedure HasCompatibleKey(): Boolean
    begin
        exit(IsolatedStorage.Contains(CompatibleKeyTok, DataScope::Module));
    end;

    /// <summary>Proveedores que hablan la API de chat completions de OpenAI.</summary>
    procedure UsesCompatibleApi(): Boolean
    begin
#if KOSMOS_COMPLETA
        exit(Rec."AI Provider" in [Rec."AI Provider"::OpenAI, Rec."AI Provider"::Gemini, Rec."AI Provider"::Grok,
            Rec."AI Provider"::Mistral, Rec."AI Provider"::DeepSeek, Rec."AI Provider"::"Local Model", Rec."AI Provider"::"Other Compatible"]);
#else
        exit(false);
#endif
    end;

    procedure IsLocalProvider(): Boolean
    begin
#if KOSMOS_COMPLETA
        exit(Rec."AI Provider" = Rec."AI Provider"::"Local Model");
#else
        exit(false);
#endif
    end;

    /// <summary>Al elegir proveedor, propone su dirección y un modelo de fábrica (el cliente los puede cambiar).</summary>
    local procedure SetCompatibleDefaults()
    begin
#if KOSMOS_COMPLETA
        case Rec."AI Provider" of
            Rec."AI Provider"::OpenAI:
                SetEndpoint('https://api.openai.com/v1/chat/completions', 'gpt-4.1');
            Rec."AI Provider"::Gemini:
                SetEndpoint('https://generativelanguage.googleapis.com/v1beta/openai/chat/completions', 'gemini-flash-latest');
            Rec."AI Provider"::Grok:
                SetEndpoint('https://api.x.ai/v1/chat/completions', 'grok-4');
            Rec."AI Provider"::Mistral:
                SetEndpoint('https://api.mistral.ai/v1/chat/completions', 'mistral-large-latest');
            Rec."AI Provider"::DeepSeek:
                SetEndpoint('https://api.deepseek.com/chat/completions', 'deepseek-chat');
            Rec."AI Provider"::"Local Model":
                SetEndpoint('http://localhost:11434/v1/chat/completions', 'qwen2.5:14b');
            Rec."AI Provider"::"Other Compatible":
                SetEndpoint('', '');
        end;
#endif
    end;

#if KOSMOS_COMPLETA
    local procedure SetEndpoint(Endpoint: Text; Model: Text)
    begin
        Rec."Compatible Endpoint" := CopyStr(Endpoint, 1, MaxStrLen(Rec."Compatible Endpoint"));
        Rec."Compatible Model" := CopyStr(Model, 1, MaxStrLen(Rec."Compatible Model"));
    end;
#endif

    [NonDebuggable]
    local procedure StoreSecret(SecretKey: Text; NewValue: Text)
    begin
        if NewValue = '' then begin
            if IsolatedStorage.Contains(SecretKey, DataScope::Module) then
                IsolatedStorage.Delete(SecretKey, DataScope::Module);
            exit;
        end;
        if EncryptionEnabled() then
            IsolatedStorage.SetEncrypted(SecretKey, NewValue, DataScope::Module)
        else
            IsolatedStorage.Set(SecretKey, NewValue, DataScope::Module);
    end;

    [NonDebuggable]
    local procedure ReadSecret(SecretKey: Text): Text
    var
        Value: Text;
    begin
        if IsolatedStorage.Get(SecretKey, DataScope::Module, Value) then
            exit(Value);
        exit('');
    end;
}

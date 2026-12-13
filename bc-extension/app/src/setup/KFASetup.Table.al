/// <summary>
/// Configuración de KOSMOS Fiscal AI (un registro por empresa). Los secretos (licencia y llaves de IA) no se guardan
/// aquí: viven cifrados en IsolatedStorage con alcance de módulo, y sólo los ve el código de esta extensión.
/// </summary>
table 50500 "KFA Setup"
{
    InherentEntitlements = R;
    InherentPermissions = R;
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
        HttpsRequiredErr: Label 'La dirección debe empezar con https://. Business Central sólo habla con servicios cifrados.';
        LicenseKeyTok: Label 'KFA-LICENCIA', Locked = true;
        ClaudeKeyTok: Label 'KFA-CLAUDE', Locked = true;
        AzureKeyTok: Label 'KFA-AZURE-OPENAI', Locked = true;
#if KOSMOS_COMPLETA
        CompleteTok: Label 'Completa', Locked = true;
#else
        LiteTok: Label 'Lite', Locked = true;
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

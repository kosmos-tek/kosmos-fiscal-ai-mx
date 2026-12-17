/// <summary>
/// Cliente del servicio KOSMOS Fiscal AI (edición Lite, y opcional en Completa). El servicio lee el PDF con la IA de
/// KOSMOS TEK y no guarda el archivo: sólo registra páginas y tokens para cobrar el plan.
/// </summary>
codeunit 50506 "KFA Service Client"
{
    Access = Internal;

    var
        ReadPathTok: Label '/v1/estados-cuenta/leer', Locked = true;
        SuggestPathTok: Label '/v1/conciliacion/sugerir', Locked = true;
        UsagePathTok: Label '/v1/uso', Locked = true;
        AssistantPathTok: Label '/v1/asistente/preguntar', Locked = true;
        LicensePathTok: Label '/v1/licencia', Locked = true;
        ApprovalsPathTok: Label '/v1/aprobaciones', Locked = true;
        DecisionsPathTok: Label '/v1/aprobaciones/decisiones', Locked = true;
        ConfirmPathTok: Label '/v1/aprobaciones/confirmar', Locked = true;
        CancelPathTok: Label '/v1/aprobaciones/cancelar', Locked = true;
        TermsPathTok: Label '/v1/terminos/aceptar', Locked = true;
        DocumentPathTok: Label '/v1/documentos/leer', Locked = true;
        MailboxAddressPathTok: Label '/v1/buzon/direccion', Locked = true;
        MailboxPendingPathTok: Label '/v1/buzon/pendientes', Locked = true;
        MailboxConfirmPathTok: Label '/v1/buzon/confirmar', Locked = true;
        BearerTok: Label 'Bearer %1', Locked = true;
        TenantHeaderTok: Label 'X-Kosmos-Tenant', Locked = true;
        NoLicenseErr: Label 'Falta la llave de licencia de KOSMOS Fiscal AI. Captúrala en Configuración de KOSMOS Fiscal AI (te la da KOSMOS TEK al contratar).';
        NoUrlErr: Label 'Falta la dirección del servicio KOSMOS Fiscal AI en la configuración. Usa «Cargar configuración inicial» para poner la de fábrica.';
        CallFailedErr: Label 'No se pudo conectar con el servicio KOSMOS Fiscal AI (%1). Revisa tu conexión a internet e intenta de nuevo.', Comment = '%1 = detalle técnico';
        ServiceErr: Label 'El servicio KOSMOS Fiscal AI respondió %1: %2', Comment = '%1 = código HTTP, %2 = mensaje del servicio';
        BadResponseErr: Label 'El servicio KOSMOS Fiscal AI respondió algo que no se entiende. Intenta de nuevo; si persiste, avisa a soporte de KOSMOS TEK.';

    procedure ReadStatement(PdfBase64: Text; Hint: Text; var Statement: JsonObject; var ModelUsed: Text; var PagesUsed: Integer)
    var
        Json: Codeunit "KFA Json";
        Body: JsonObject;
        Response: JsonObject;
        Consumption: JsonObject;
        BodyText: Text;
    begin
        Body.Add('pdfBase64', PdfBase64);
        Body.Add('pista', Hint);
        Body.WriteTo(BodyText);
        Response := Send('POST', ReadPathTok, BodyText);
        if not Json.GetObject(Response, 'estadoCuenta', Statement) then
            Error(BadResponseErr);
        if Json.GetObject(Response, 'consumo', Consumption) then begin
            ModelUsed := Json.GetText(Consumption, 'modelo');
            PagesUsed := Json.GetInteger(Consumption, 'paginas');
        end;
    end;

    /// <summary>Lee con la IA de KOSMOS un PDF o una foto sin XML. El servicio no guarda el archivo.</summary>
    procedure ReadDocument(FileName: Text; ContentBase64: Text; var Document: JsonObject)
    var
        Json: Codeunit "KFA Json";
        Body: JsonObject;
        Response: JsonObject;
        BodyText: Text;
    begin
        Body.Add('nombre', FileName);
        Body.Add('contenidoBase64', ContentBase64);
        Body.WriteTo(BodyText);
        Response := Send('POST', DocumentPathTok, BodyText);
        if not Json.GetObject(Response, 'documento', Document) then
            Error(BadResponseErr);
    end;

    /// <summary>Dirección de KOSMOS a la que la empresa reenvía su facturas@ (se crea la primera vez).</summary>
    procedure MailboxAddress(CompanyKey: Text): Text
    var
        Json: Codeunit "KFA Json";
    begin
        exit(Json.GetText(Send('POST', MailboxAddressPathTok, CompanyBody(CompanyKey)), 'direccion'));
    end;

    /// <summary>Lo que llegó al buzón y la empresa no ha recogido (archivos en Base64). No se borra hasta confirmar.</summary>
    procedure MailboxPending(CompanyKey: Text; MaxFiles: Integer): JsonObject
    var
        Body: JsonObject;
        BodyText: Text;
    begin
        Body.Add('empresa', CompanyKey);
        Body.Add('max', MaxFiles);
        Body.WriteTo(BodyText);
        exit(Send('POST', MailboxPendingPathTok, BodyText));
    end;

    procedure MailboxConfirm(CompanyKey: Text; Ids: JsonArray)
    var
        Body: JsonObject;
        BodyText: Text;
    begin
        Body.Add('empresa', CompanyKey);
        Body.Add('ids', Ids);
        Body.WriteTo(BodyText);
        Send('POST', MailboxConfirmPathTok, BodyText);
    end;

    local procedure CompanyBody(CompanyKey: Text): Text
    var
        Body: JsonObject;
        BodyText: Text;
    begin
        Body.Add('empresa', CompanyKey);
        Body.WriteTo(BodyText);
        exit(BodyText);
    end;

    procedure Suggest(Request: JsonObject; var Suggestion: JsonObject)
    var
        BodyText: Text;
    begin
        Request.WriteTo(BodyText);
        Suggestion := Send('POST', SuggestPathTok, BodyText);
    end;

    /// <summary>Pregunta libre del asistente Kosmo. El servicio no guarda la pregunta: sólo mide los tokens.</summary>
    procedure AskAssistant(Question: Text; Context: Text): JsonObject
    var
        Body: JsonObject;
        BodyText: Text;
    begin
        Body.Add('pregunta', Question);
        Body.Add('contexto', CopyStr(Context, 1, 6000));
        Body.WriteTo(BodyText);
        exit(Send('POST', AssistantPathTok, BodyText));
    end;

    procedure GetUsage(): JsonObject
    begin
        exit(Send('GET', UsagePathTok, ''));
    end;

    /// <summary>Plan, vigencia y módulos activos. Si KOSMOS suspendió el servicio, falla con el mensaje del servicio.</summary>
    procedure GetLicense(): JsonObject
    begin
        exit(Send('GET', LicensePathTok, ''));
    end;

    procedure CreateApproval(Body: JsonObject): JsonObject
    var
        BodyText: Text;
    begin
        Body.WriteTo(BodyText);
        exit(Send('POST', ApprovalsPathTok, BodyText));
    end;

    procedure GetDecisions(): JsonObject
    begin
        exit(Send('GET', DecisionsPathTok, ''));
    end;

    procedure ConfirmDecisions(Ids: JsonArray)
    var
        Body: JsonObject;
        BodyText: Text;
    begin
        Body.Add('ids', Ids);
        Body.WriteTo(BodyText);
        Send('POST', ConfirmPathTok, BodyText);
    end;

    procedure AcceptTerms(Body: JsonObject)
    var
        BodyText: Text;
    begin
        Body.WriteTo(BodyText);
        Send('POST', TermsPathTok, BodyText);
    end;

    procedure CancelApproval(Reference: Text)
    var
        Body: JsonObject;
        BodyText: Text;
    begin
        Body.Add('referencia', Reference);
        Body.WriteTo(BodyText);
        Send('POST', CancelPathTok, BodyText);
    end;

    [NonDebuggable]
    local procedure Send(Method: Text; Path: Text; BodyText: Text): JsonObject
    var
        Setup: Record "KFA Setup";
        AzureADTenant: Codeunit "Azure AD Tenant";
        Json: Codeunit "KFA Json";
        Client: HttpClient;
        Request: HttpRequestMessage;
        Response: HttpResponseMessage;
        Content: HttpContent;
        ContentHeaders: HttpHeaders;
        RequestHeaders: HttpHeaders;
        Result: JsonObject;
        LicenseKey: Text;
        ResponseText: Text;
    begin
        Setup.GetRecordOnce();
        if Setup."Service URL" = '' then
            Error(NoUrlErr);
        if not Setup.HasLicenseKey() then
            Error(NoLicenseErr);
        LicenseKey := Setup.GetLicenseKey();

        Request.Method := Method;
        Request.SetRequestUri(Setup."Service URL".TrimEnd('/') + Path);
        Request.GetHeaders(RequestHeaders);
        RequestHeaders.Add('Authorization', StrSubstNo(BearerTok, LicenseKey));
        RequestHeaders.Add(TenantHeaderTok, AzureADTenant.GetAadTenantId());
        RequestHeaders.Add('Accept', 'application/json');
        if Method = 'POST' then begin
            Content.WriteFrom(BodyText);
            Content.GetHeaders(ContentHeaders);
            ContentHeaders.Remove('Content-Type');
            ContentHeaders.Add('Content-Type', 'application/json');
            Request.Content := Content;
        end;
        if Setup."Request Timeout (ms)" > 0 then
            Client.Timeout := Setup."Request Timeout (ms)";

        if not Client.Send(Request, Response) then
            Error(CallFailedErr, GetLastErrorText());
        Response.Content.ReadAs(ResponseText);
        if not Response.IsSuccessStatusCode() then
            Error(ServiceErr, Response.HttpStatusCode(), Json.ErrorMessage(ResponseText));
        if not Result.ReadFrom(ResponseText) then
            Error(BadResponseErr);
        exit(Result);
    end;
}

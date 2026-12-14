/// <summary>
/// Punto único para hablar con la IA. Decide el proveedor según la edición y la configuración.
/// La IA sólo transcribe y sugiere; nunca aplica nada por sí misma.
/// </summary>
codeunit 50505 "KFA AI Reader"
{
    Access = Internal;

    var
        TermsMgt: Codeunit "KFA Terms Mgt";
#if KOSMOS_COMPLETA
        SuggestPromptTxt: Label 'Eres el asistente de conciliación bancaria de KOSMOS Fiscal AI. Recibes un renglón del estado de cuenta y una lista de candidatos (movimientos contables abiertos, pagos esperados de nómina o de gastos). Elige el candidato que corresponde al renglón sólo si la evidencia es clara: importe, fecha cercana, referencia, RFC o nombre del tercero. Si dudas, no elijas: deja candidato vacío y explica qué falta. Una persona revisará tu propuesta antes de aplicarla. La razón va en español de México, en una o dos frases, citando la evidencia.', Locked = true;
        SuggestSchemaTok: Label '{"type":"object","additionalProperties":false,"required":["candidato","confianza","razon"],"properties":{"candidato":{"type":"string"},"confianza":{"type":"integer"},"razon":{"type":"string"}}}', Locked = true;
        SuggestUserTok: Label 'Renglón del estado de cuenta: %1. Candidatos: %2', Locked = true;
        AzureCannotReadErr: Label 'Azure OpenAI sólo se usa para sugerencias. Para leer PDF elige Claude (directo o en Microsoft Foundry) o el servicio KOSMOS.';
#endif
        NotStatementErr: Label 'El PDF no parece un estado de cuenta bancario. Revisa que subiste el archivo correcto.';

    procedure ReadStatement(PdfBase64: Text; Hint: Text; var Statement: JsonObject; var ModelUsed: Text; var PagesUsed: Integer)
    var
        Setup: Record "KFA Setup";
        ServiceClient: Codeunit "KFA Service Client";
#if KOSMOS_COMPLETA
        ClaudeClient: Codeunit "KFA Claude Client";
        CompatClient: Codeunit "KFA OpenAI Compat Client";
        AIResources: Codeunit "KFA AI Resources";
#endif
        Json: Codeunit "KFA Json";
    begin
        TermsMgt.EnsureAccepted();
        Setup.GetRecordOnce();
        case Setup."AI Provider" of
            Setup."AI Provider"::"KOSMOS Service":
                ServiceClient.ReadStatement(PdfBase64, Hint, Statement, ModelUsed, PagesUsed);
#if KOSMOS_COMPLETA
            Setup."AI Provider"::Claude:
                ClaudeClient.ReadStatement(PdfBase64, Hint, Statement, ModelUsed);
            Setup."AI Provider"::"Azure OpenAI":
                Error(AzureCannotReadErr);
            else
                CompatClient.ReadStatement(AIResources.StatementPrompt(), AIResources.StatementSchema(), PdfBase64, Hint, Statement, ModelUsed);
#endif
        end;
        if not Json.GetBoolean(Statement, 'es_estado_de_cuenta') then
            Error(NotStatementErr);
    end;

    /// <summary>Pide una sugerencia. Devuelve el id del candidato elegido ('' si ninguno), la confianza y la razón.</summary>
    procedure Suggest(LineJson: JsonObject; Candidates: JsonArray; var CandidateId: Text; var Confidence: Integer; var Reason: Text)
    var
        Setup: Record "KFA Setup";
        ServiceClient: Codeunit "KFA Service Client";
#if KOSMOS_COMPLETA
        ClaudeClient: Codeunit "KFA Claude Client";
        AzureClient: Codeunit "KFA Azure OpenAI Client";
        CompatClient: Codeunit "KFA OpenAI Compat Client";
#endif
        Json: Codeunit "KFA Json";
        Request: JsonObject;
        Suggestion: JsonObject;
#if KOSMOS_COMPLETA
        LineText: Text;
        CandidatesText: Text;
#endif
    begin
        TermsMgt.EnsureAccepted();
        Setup.GetRecordOnce();
        case Setup."AI Provider" of
            Setup."AI Provider"::"KOSMOS Service":
                begin
                    Request.Add('renglon', LineJson);
                    Request.Add('candidatos', Candidates);
                    ServiceClient.Suggest(Request, Suggestion);
                end;
#if KOSMOS_COMPLETA
            Setup."AI Provider"::Claude:
                begin
                    LineJson.WriteTo(LineText);
                    Candidates.WriteTo(CandidatesText);
                    ClaudeClient.Suggest(SuggestPromptTxt, SuggestSchemaTok, StrSubstNo(SuggestUserTok, LineText, CandidatesText), Suggestion);
                end;
            Setup."AI Provider"::"Azure OpenAI":
                begin
                    LineJson.WriteTo(LineText);
                    Candidates.WriteTo(CandidatesText);
                    AzureClient.Suggest(SuggestPromptTxt, SuggestSchemaTok, StrSubstNo(SuggestUserTok, LineText, CandidatesText), Suggestion);
                end;
            else begin
                LineJson.WriteTo(LineText);
                Candidates.WriteTo(CandidatesText);
                CompatClient.Suggest(SuggestPromptTxt, SuggestSchemaTok, StrSubstNo(SuggestUserTok, LineText, CandidatesText), Suggestion);
            end;
#endif
        end;
        CandidateId := Json.GetText(Suggestion, 'candidato');
        Confidence := Json.GetInteger(Suggestion, 'confianza');
        if (Confidence < 0) or (Confidence > 100) then
            Confidence := 0;
        Reason := Json.GetText(Suggestion, 'razon');
    end;

    /// <summary>Prueba la conexión con el proveedor configurado y devuelve un texto para mostrar.</summary>
    procedure TestConnection(): Text
    var
        Setup: Record "KFA Setup";
        ServiceClient: Codeunit "KFA Service Client";
#if KOSMOS_COMPLETA
        ClaudeClient: Codeunit "KFA Claude Client";
        CompatClient: Codeunit "KFA OpenAI Compat Client";
#endif
        Json: Codeunit "KFA Json";
        Usage: JsonObject;
        UsageDetail: JsonObject;
        ServiceOkMsg: Label 'Conexión correcta con KOSMOS Fiscal AI. Plan %1: %2 de %3 páginas usadas este mes.', Comment = '%1 = plan, %2 = usadas, %3 = incluidas';
#if KOSMOS_COMPLETA
        ClaudeOkMsg: Label 'Conexión correcta con Claude (%1).', Comment = '%1 = modelo';
        AzureNoteMsg: Label 'Azure OpenAI se prueba al pedir la primera sugerencia.';
        CompatOkMsg: Label 'Conexión correcta con %1 (%2).', Comment = '%1 = proveedor, %2 = modelo';
#endif
    begin
        Setup.GetRecordOnce();
        case Setup."AI Provider" of
            Setup."AI Provider"::"KOSMOS Service":
                begin
                    Usage := ServiceClient.GetUsage();
                    if Json.GetObject(Usage, 'uso', UsageDetail) then;
                    exit(StrSubstNo(ServiceOkMsg, Json.GetText(Usage, 'plan'), Json.GetInteger(UsageDetail, 'paginas'), Json.GetInteger(Usage, 'incluidas')));
                end;
#if KOSMOS_COMPLETA
            Setup."AI Provider"::Claude:
                begin
                    ClaudeClient.Ping();
                    exit(StrSubstNo(ClaudeOkMsg, Setup."Reading Model"));
                end;
            Setup."AI Provider"::"Azure OpenAI":
                exit(AzureNoteMsg);
            else begin
                CompatClient.Ping();
                exit(StrSubstNo(CompatOkMsg, Setup."AI Provider", Setup."Compatible Model"));
            end;
#endif
        end;
    end;
}

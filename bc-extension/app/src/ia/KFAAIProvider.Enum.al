/// <summary>
/// Quién atiende las tareas de IA. La edición Lite sólo trae el servicio de KOSMOS (IA incluida en la suscripción);
/// la edición Completa permite que el cliente use su propia IA: Claude, Azure OpenAI, OpenAI, Gemini, Grok, Mistral,
/// DeepSeek, una IA local en su servidor (on-premises, sin salir de su red) u otro proveedor compatible con OpenAI.
/// </summary>
enum 50500 "KFA AI Provider"
{
    Extensible = false;
    Caption = 'Proveedor de IA';

    value(0; "KOSMOS Service")
    {
        Caption = 'Servicio KOSMOS (IA incluida)';
    }
#if KOSMOS_COMPLETA
    value(1; Claude)
    {
        Caption = 'Claude (Anthropic o Microsoft Foundry)';
    }
    value(2; "Azure OpenAI")
    {
        Caption = 'Azure OpenAI (sólo sugerencias de conciliación)';
    }
    value(3; OpenAI)
    {
        Caption = 'OpenAI';
    }
    value(4; Gemini)
    {
        Caption = 'Google Gemini (sugerencias y clasificación)';
    }
    value(5; Grok)
    {
        Caption = 'xAI Grok (sugerencias y clasificación)';
    }
    value(6; Mistral)
    {
        Caption = 'Mistral AI (sugerencias y clasificación)';
    }
    value(7; DeepSeek)
    {
        Caption = 'DeepSeek (procesa fuera de México; requiere consentimiento)';
    }
    value(8; "Local Model")
    {
        Caption = 'IA local en tu servidor (Ollama · LM Studio · vLLM)';
    }
    value(9; "Other Compatible")
    {
        Caption = 'Otro proveedor compatible con la API de OpenAI';
    }
#endif
}

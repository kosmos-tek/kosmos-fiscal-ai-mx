/// <summary>
/// Quién atiende las tareas de IA. La edición Lite sólo trae el servicio de KOSMOS (IA incluida en la suscripción);
/// la edición Completa permite que el cliente use su propia cuenta de Claude o de Azure OpenAI.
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
#endif
}

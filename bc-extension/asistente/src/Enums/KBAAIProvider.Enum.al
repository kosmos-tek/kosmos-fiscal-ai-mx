enum 95001 "KBA AI Provider" implements "KBA IAI Provider"
{
    // v5.41: who answers the questions that the topics of the Business Assistant cannot answer. Azure OpenAI is the service that
    // Copilot uses: the customer links HIS Azure OpenAI resource (endpoint, deployment, key) and Microsoft bills him the tokens; every
    // call is written in KBA AI Usage Log. Anthropic Claude is ready for a later version. A new provider = a value here + a codeunit.
    Caption = 'AI Provider';
    Extensible = true;
    DefaultImplementation = "KBA IAI Provider" = "KBA AI None";

    value(0; "None")
    {
        Caption = 'None';
        Implementation = "KBA IAI Provider" = "KBA AI None";
    }
    value(1; "Azure OpenAI")
    {
        Caption = 'Azure OpenAI';
        Implementation = "KBA IAI Provider" = "KBA AI Azure OpenAI";
    }
    value(2; "Anthropic Claude")
    {
        Caption = 'Anthropic Claude';
        Implementation = "KBA IAI Provider" = "KBA AI Anthropic";
    }
}
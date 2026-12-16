interface "KBA IAI Provider"
{
    // v5.41: an AI service for the Business Assistant (KBA AI Mgt). Returns the answer and the tokens used (for the usage log).
    procedure Ask(SystemPrompt: Text; UserPrompt: Text; var Answer: Text; var PromptTokens: Integer; var CompletionTokens: Integer; var ErrorText: Text): Boolean;
}
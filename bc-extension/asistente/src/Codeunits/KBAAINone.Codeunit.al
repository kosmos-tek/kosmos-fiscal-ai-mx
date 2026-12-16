codeunit 95006 "KBA AI None" implements "KBA IAI Provider"
{
    // No AI linked: the Business Assistant answers only with its topics and the data functions of the host app.
    var
        NoAiErr: Label 'No AI provider is linked (AI Setup).';

    procedure Ask(SystemPrompt: Text; UserPrompt: Text; var Answer: Text; var PromptTokens: Integer; var CompletionTokens: Integer; var ErrorText: Text): Boolean
    begin
        Answer := '';
        PromptTokens := 0;
        CompletionTokens := 0;
        ErrorText := NoAiErr;
        exit(false);
    end;
}

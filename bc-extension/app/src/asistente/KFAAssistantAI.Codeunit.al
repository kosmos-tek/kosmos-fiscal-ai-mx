/// <summary>
/// Respuestas libres del asistente Kosmo con la IA de KOSMOS Fiscal AI: el servicio KOSMOS en la Suscripción y, en la Licencia
/// empresarial, el proveedor que eligió la empresa. Sin términos aceptados no llama a nadie y dice por qué.
/// </summary>
codeunit 50526 "KFA Assistant AI" implements "KBA IAI Provider"
{
    Access = Internal;

    var
        TermsFirstErr: Label 'Para que Kosmo use la IA, primero acepta los términos y condiciones de KOSMOS Fiscal AI MX (abre la Bandeja KOSMOS AI).';
        EmptyErr: Label 'La IA respondió vacío. Escribe la pregunta de otra forma o usa los temas del asistente.';

    procedure Ask(SystemPrompt: Text; UserPrompt: Text; var Answer: Text; var PromptTokens: Integer; var CompletionTokens: Integer; var ErrorText: Text): Boolean
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        Answer := '';
        PromptTokens := 0;
        CompletionTokens := 0;
        ErrorText := '';
        if not TermsMgt.IsAccepted() then begin
            ErrorText := TermsFirstErr;
            exit(false);
        end;
        ClearLastError();
        if not TryAnswer(SystemPrompt, UserPrompt, Answer, PromptTokens, CompletionTokens) then begin
            ErrorText := GetLastErrorText();
            exit(false);
        end;
        if DelChr(Answer, '<>', ' ') = '' then begin
            ErrorText := EmptyErr;
            exit(false);
        end;
        exit(true);
    end;

    [TryFunction]
    local procedure TryAnswer(Context: Text; Question: Text; var Answer: Text; var PromptTokens: Integer; var CompletionTokens: Integer)
    var
        AIReader: Codeunit "KFA AI Reader";
    begin
        AIReader.AnswerQuestion(Question, Context, Answer, PromptTokens, CompletionTokens);
    end;
}

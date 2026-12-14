/// <summary>Diálogo para escribir una corrección, un motivo o una instrucción al agente.</summary>
page 50517 "KFA Text Dialog"
{
    Caption = 'KOSMOS Fiscal AI';
    PageType = StandardDialog;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            field(QuestionText; Question)
            {
                Caption = 'Pregunta';
                ToolTip = 'Lo que necesita saber el asistente.';
                Editable = false;
                ShowCaption = false;
            }
            field(AnswerText; Answer)
            {
                Caption = 'Respuesta';
                ToolTip = 'Escribe en español, como se lo dirías a un compañero.';
                MultiLine = true;
            }
        }
    }

    var
        Question: Text;
        Answer: Text;

    procedure SetQuestion(NewQuestion: Text)
    begin
        Question := NewQuestion;
    end;

    procedure GetAnswer(): Text
    begin
        exit(Answer);
    end;
}

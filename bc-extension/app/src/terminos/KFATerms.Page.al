/// <summary>Muestra los términos y condiciones. Sin marcar «Acepto» no se puede continuar.</summary>
page 50518 "KFA Terms"
{
    Caption = 'Términos y condiciones de KOSMOS Fiscal AI MX';
    PageType = NavigatePage;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(TermsGroup)
            {
                ShowCaption = false;
                InstructionalText = 'Para usar KOSMOS Fiscal AI MX necesitas leer y aceptar estos términos. Si no los aceptas, no podrás continuar.';

                field(TermsTextField; TermsText)
                {
                    Caption = 'Términos y condiciones';
                    ToolTip = 'Texto completo de los términos y condiciones vigentes.';
                    MultiLine = true;
                    Editable = false;
                    ShowCaption = false;
                }
            }
            group(AcceptGroup)
            {
                ShowCaption = false;
                Visible = not ReadOnlyMode;

                field(AcceptField; Accept)
                {
                    Caption = 'Leí y acepto los términos y condiciones';
                    ToolTip = 'Marca esta casilla para poder continuar. Queda registrado quién, cuándo y qué versión.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(AcceptAction)
            {
                Caption = 'Aceptar y continuar';
                ToolTip = 'Registra tu aceptación y continúa.';
                Image = Approve;
                InFooterBar = true;
                Enabled = Accept;
                Visible = not ReadOnlyMode;

                trigger OnAction()
                var
                    TermsMgt: Codeunit "KFA Terms Mgt";
                begin
                    TermsMgt.RegisterAcceptance();
                    Accepted := true;
                    CurrPage.Close();
                end;
            }
            action(DeclineAction)
            {
                Caption = 'No acepto';
                ToolTip = 'Cierra sin aceptar. No podrás usar KOSMOS Fiscal AI MX.';
                Image = Cancel;
                InFooterBar = true;
                Visible = not ReadOnlyMode;

                trigger OnAction()
                begin
                    CurrPage.Close();
                end;
            }
            action(CloseAction)
            {
                Caption = 'Cerrar';
                ToolTip = 'Cierra el texto.';
                Image = Close;
                InFooterBar = true;
                Visible = ReadOnlyMode;

                trigger OnAction()
                begin
                    CurrPage.Close();
                end;
            }
        }
    }

    var
        TermsText: Text;
        Accept: Boolean;
        Accepted: Boolean;
        ReadOnlyMode: Boolean;

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsText := TermsMgt.TermsText();
    end;

    procedure SetReadOnly()
    begin
        ReadOnlyMode := true;
    end;

    procedure WasAccepted(): Boolean
    begin
        exit(Accepted);
    end;
}

/// <summary>Pagos y cobros que otros sistemas KOSMOS anuncian para que se reconozcan en el estado de cuenta.</summary>
page 50510 "KFA Expected Movements"
{
    Caption = 'Movimientos esperados';
    PageType = List;
    SourceTable = "KFA Expected Movement";
    ApplicationArea = All;
    UsageCategory = Lists;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(Source; Rec.Source)
                {
                    ToolTip = 'De dónde viene: KOSMOS Gastos, KOSMOS Nómina, KOSMOS Impuestos o captura manual.';
                }
                field(ExternalID; Rec."External ID")
                {
                    ToolTip = 'Folio en el sistema de origen (lote de dispersión, recibo de nómina, línea de captura).';
                }
                field(BankAccountNo; Rec."Bank Account No.")
                {
                    ToolTip = 'Cuenta bancaria donde se espera el movimiento. Vacío = cualquiera.';
                }
                field(ExpectedDate; Rec."Expected Date")
                {
                    ToolTip = 'Fecha esperada.';
                }
                field(Amount; Rec.Amount)
                {
                    ToolTip = 'Importe esperado: positivo entra, negativo sale.';
                }
                field(Reference; Rec.Reference)
                {
                    ToolTip = 'Referencia o clave de rastreo esperada.';
                }
                field(CounterpartyName; Rec."Counterparty Name")
                {
                    ToolTip = 'Nombre del tercero.';
                }
                field(CounterpartyRFC; Rec."Counterparty RFC")
                {
                    ToolTip = 'RFC del tercero.';
                }
                field(Description; Rec."Description")
                {
                    ToolTip = 'Descripción.';
                }
                field(Matched; Rec.Matched)
                {
                    ToolTip = 'Ya se encontró en un estado de cuenta.';
                    Editable = false;
                }
                field(MatchedImportNo; Rec."Matched Import No.")
                {
                    ToolTip = 'Estado de cuenta donde se encontró.';
                    Editable = false;
                }
            }
        }
    }

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
    end;
}

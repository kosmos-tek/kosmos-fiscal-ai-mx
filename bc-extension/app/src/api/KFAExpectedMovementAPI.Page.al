/// <summary>
/// API para que KOSMOS Gastos, KOSMOS Nómina y KOSMOS Impuestos anuncien pagos y cobros esperados.
/// /api/kosmostek/fiscalAI/v1.0/companies({id})/expectedMovements. Importes en centavos (entero); fechas AAAA-MM-DD.
/// El par origen + folio externo es único: reenviar el mismo folio no duplica (idempotente).
/// </summary>
page 50550 "KFA Expected Movement API"
{
    PageType = API;
    Caption = 'expectedMovement', Locked = true;
    APIPublisher = 'kosmostek';
    APIGroup = 'fiscalAI';
    APIVersion = 'v1.0';
    EntityName = 'expectedMovement';
    EntitySetName = 'expectedMovements';
    SourceTable = "KFA Expected Movement";
    DelayedInsert = true;
    ODataKeyFields = SystemId;
    Extensible = false;

    layout
    {
        area(Content)
        {
            repeater(Records)
            {
                field(id; Rec.SystemId)
                {
                    Caption = 'id', Locked = true;
                    Editable = false;
                }
                field(source; Rec.Source)
                {
                    Caption = 'source', Locked = true;
                }
                field(externalId; Rec."External ID")
                {
                    Caption = 'externalId', Locked = true;
                }
                field(bankAccountNo; Rec."Bank Account No.")
                {
                    Caption = 'bankAccountNo', Locked = true;
                }
                field(expectedDate; Rec."Expected Date")
                {
                    Caption = 'expectedDate', Locked = true;
                }
                field(amountCents; AmountCents)
                {
                    Caption = 'amountCents', Locked = true;

                    trigger OnValidate()
                    begin
                        Rec.Amount := AmountCents / 100;
                    end;
                }
                field(reference; Rec.Reference)
                {
                    Caption = 'reference', Locked = true;
                }
                field(counterpartyName; Rec."Counterparty Name")
                {
                    Caption = 'counterpartyName', Locked = true;
                }
                field(counterpartyRfc; Rec."Counterparty RFC")
                {
                    Caption = 'counterpartyRfc', Locked = true;
                }
                field(description; Rec.Description)
                {
                    Caption = 'description', Locked = true;
                }
                field(matched; Rec.Matched)
                {
                    Caption = 'matched', Locked = true;
                    Editable = false;
                }
                field(lastModifiedDateTime; Rec.SystemModifiedAt)
                {
                    Caption = 'lastModifiedDateTime', Locked = true;
                    Editable = false;
                }
            }
        }
    }

    var
        AmountCents: BigInteger;
        DuplicateErr: Label 'Ya existe el movimiento esperado %1 de %2. No se duplicó.', Comment = '%1 = folio externo, %2 = origen';
        MatchedErr: Label 'El movimiento esperado ya se concilió y no puede cambiarse.';

    trigger OnAfterGetRecord()
    begin
        AmountCents := Round(Rec.Amount * 100, 1);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        Existing: Record "KFA Expected Movement";
    begin
        Existing.SetRange(Source, Rec.Source);
        Existing.SetRange("External ID", Rec."External ID");
        if not Existing.IsEmpty() then
            Error(DuplicateErr, Rec."External ID", Rec.Source);
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    begin
        if Rec.Matched then
            Error(MatchedErr);
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    begin
        if Rec.Matched then
            Error(MatchedErr);
        exit(true);
    end;
}

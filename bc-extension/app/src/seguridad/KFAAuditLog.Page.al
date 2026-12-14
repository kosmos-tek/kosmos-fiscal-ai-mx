/// <summary>Bitácora de sólo inserción encadenada por SHA-256.</summary>
page 50509 "KFA Audit Log"
{
    Caption = 'Bitácora de KOSMOS Fiscal AI';
    PageType = List;
    SourceTable = "KFA Audit Entry";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(EntryNo; Rec."Entry No.")
                {
                    ToolTip = 'Número consecutivo.';
                }
                field(CreatedAt; Rec."Created At")
                {
                    ToolTip = 'Fecha y hora.';
                }
                field(UserID; Rec."User ID")
                {
                    ToolTip = 'Quién lo hizo.';
                }
                field(Action; Rec."Action")
                {
                    ToolTip = 'Qué se hizo.';
                }
                field(TableCaption; Rec."Table Caption")
                {
                    ToolTip = 'Sobre qué.';
                }
                field(RecordKey; Rec."Record Key")
                {
                    ToolTip = 'Registro afectado.';
                }
                field(Details; Rec.Details)
                {
                    ToolTip = 'Detalle. Las cuentas bancarias sólo muestran los últimos 4 dígitos.';
                }
                field(Hash; Rec.Hash)
                {
                    ToolTip = 'Huella SHA-256 encadenada con la anterior.';
                    Visible = false;
                }
                field(PreviousHash; Rec."Previous Hash")
                {
                    ToolTip = 'Huella del movimiento anterior.';
                    Visible = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Verify)
            {
                Caption = 'Verificar integridad';
                ToolTip = 'Recorre la cadena de huellas y confirma que nadie alteró la bitácora.';
                Image = CheckList;

                trigger OnAction()
                var
                    Audit: Codeunit "KFA Audit";
                    BrokenAt: Integer;
                    OkMsg: Label 'La bitácora está íntegra.';
                    BrokenMsg: Label 'La bitácora se alteró a partir del movimiento %1. Avisa a auditoría interna.', Comment = '%1 = movimiento';
                begin
                    BrokenAt := Audit.VerifyChain();
                    if BrokenAt = 0 then
                        Message(OkMsg)
                    else
                        Message(BrokenMsg, BrokenAt);
                end;
            }
        }
        area(Promoted)
        {
            actionref(Verify_Promoted; Verify) { }
        }
    }

    trigger OnOpenPage()
    var
        TermsMgt: Codeunit "KFA Terms Mgt";
    begin
        TermsMgt.EnsureAccepted();
    end;
}

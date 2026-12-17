/// <summary>
/// Comisiones, IVA de comisiones, intereses e ISR retenido no tienen contraparte en Business Central: se proponen como
/// renglones del diario KFA-BANCOS para que tesorería los revise y registre. Después se vuelve a conciliar.
/// Antes de crear cada renglón, el candado contable lo revisa (cuenta protegida, bloqueada, sin registro directo, sin
/// uso en el último año, fecha fuera de periodo, dimensiones). Lo que el candado detiene va a la Bandeja KOSMOS AI con
/// el motivo y sólo llega al diario si una persona lo confirma.
/// </summary>
codeunit 50514 "KFA Journal Builder"
{

    var
        NoBatchErr: Label 'Falta el libro y la sección del diario en Configuración de KOSMOS Fiscal AI. Usa «Cargar configuración inicial».';
        NothingMsg: Label 'No hay comisiones, intereses ni retenciones pendientes con cuenta contable sugerida en este estado de cuenta.';
        CreatedMsg: Label 'Se crearon %1 renglones en el diario %2 / %3. Revísalos, regístralos y vuelve a conciliar.', Comment = '%1 = cuántos, %2 = libro, %3 = sección';
        StoppedMsg: Label 'El candado contable detuvo %1 renglones. Están en la Bandeja KOSMOS AI con el motivo; si los confirmas, llegan al diario.', Comment = '%1 = cuántos';
        GuardStoppedTok: Label 'Detenido por el candado contable: %1', Comment = '%1 = problemas';
        DocumentNoTok: Label 'KFA%1', Locked = true;
        LineKeyTok: Label '%1/%2', Locked = true;
        LineBreakTok: Label '\', Locked = true;
        DifferenceDescTok: Label 'Diferencia de conciliación: %1', Comment = '%1 = concepto del banco';
        NothingToCaptureErr: Label 'El renglón %1 no tiene un cobro, pago o ajuste propuesto. Dile al asistente de quién es con «Dar instrucción».', Comment = '%1 = renglón';

    procedure CreateJournal(StatementImport: Record "KFA Statement Import")
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        Created: Integer;
        Stopped: Integer;
        Result: Text;
    begin
        BuildJournal(StatementImport, Created, Stopped);
        if (Created = 0) and (Stopped = 0) then begin
            Message(NothingMsg);
            exit;
        end;
        GetBatch(GenJournalBatch);
        if Created > 0 then
            Result := StrSubstNo(CreatedMsg, Created, GenJournalBatch."Journal Template Name", GenJournalBatch.Name);
        if Stopped > 0 then begin
            if Result <> '' then
                Result += LineBreakTok;
            Result += StrSubstNo(StoppedMsg, Stopped);
        end;
        Message(Result);
    end;

    /// <summary>Crea los renglones del diario sin mensajes. Created = renglones en el diario; Stopped = detenidos por el candado.</summary>
    procedure BuildJournal(StatementImport: Record "KFA Statement Import"; var Created: Integer; var Stopped: Integer)
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        StatementLine: Record "KFA Statement Line";
        RuleEngine: Codeunit "KFA Rule Engine";
        DocumentNo: Code[20];
        NextLineNo: Integer;
    begin
        DocumentNo := '';
        GetBatch(GenJournalBatch);
        NextLineNo := LastLineNo(GenJournalBatch);

        StatementLine.SetRange("Import Entry No.", StatementImport."Entry No.");
        StatementLine.SetRange(Status, StatementLine.Status::Open);
        StatementLine.SetFilter("Suggested G/L Account", '<>%1', '');
        if StatementLine.FindSet(true) then
            repeat
                if RuleEngine.IsDirectPosting(StatementLine."Concept Type") then
                    if PassesGuard(StatementLine) then begin
                        InsertLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo);
                        Created += 1;
                    end else
                        Stopped += 1;
            until StatementLine.Next() = 0;
    end;

    /// <summary>Una persona confirmó en la bandeja un renglón que el candado había detenido: va al diario.</summary>
    procedure CreateConfirmedLine(var StatementLine: Record "KFA Statement Line")
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        DocumentNo: Code[20];
        NextLineNo: Integer;
    begin
        DocumentNo := '';
        GetBatch(GenJournalBatch);
        NextLineNo := LastLineNo(GenJournalBatch);
        InsertLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo);
    end;

    local procedure PassesGuard(var StatementLine: Record "KFA Statement Line"): Boolean
    var
        TempProposedLine: Record "Gen. Journal Line" temporary;
        BankTasks: Codeunit "KFA Bank Tasks";
        ProblemsText: Text;
    begin
        TempProposedLine.Init();
        TempProposedLine."Line No." := 10000;
        TempProposedLine."Posting Date" := StatementLine."Transaction Date";
        TempProposedLine."Account Type" := TempProposedLine."Account Type"::"G/L Account";
        TempProposedLine."Account No." := StatementLine."Suggested G/L Account";
        TempProposedLine."Bal. Account Type" := TempProposedLine."Bal. Account Type"::"Bank Account";
        TempProposedLine."Bal. Account No." := StatementLine."Bank Account No.";
        TempProposedLine.Amount := -StatementLine.Amount;
        TempProposedLine.Insert();
        if BankTasks.GuardJournal(StatementLine, TempProposedLine, ProblemsText) then
            exit(true);
        StatementLine."Match Reason" := CopyStr(StrSubstNo(GuardStoppedTok, ProblemsText), 1, MaxStrLen(StatementLine."Match Reason"));
        StatementLine.Modify();
        exit(false);
    end;

    local procedure InsertLine(var StatementLine: Record "KFA Statement Line"; GenJournalBatch: Record "Gen. Journal Batch"; var DocumentNo: Code[20]; var NextLineNo: Integer)
    var
        Audit: Codeunit "KFA Audit";
    begin
        InsertJournalLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo, Enum::"Gen. Journal Document Type"::" ",
            Enum::"Gen. Journal Account Type"::"G/L Account", StatementLine."Suggested G/L Account", '', -StatementLine.Amount, StatementLine.Description);
        Audit.Log('DIARIO_COMISION', StatementLine.TableCaption(), StrSubstNo(LineKeyTok, StatementLine."Import Entry No.", StatementLine."Line No."),
            StatementLine."Suggested G/L Account");
    end;

    /// <summary>
    /// Lleva al diario un cobro, un pago o un ajuste por diferencia que el banco tiene y Business Central no. Nunca registra:
    /// tesorería revisa, registra y vuelve a conciliar. Devuelve el número de documento usado.
    /// </summary>
    procedure CreateCaptureLine(var StatementLine: Record "KFA Statement Line"): Code[20]
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        Audit: Codeunit "KFA Audit";
        DocumentNo: Code[20];
        NextLineNo: Integer;
        AuditCode: Text;
    begin
        DocumentNo := '';
        GetBatch(GenJournalBatch);
        NextLineNo := LastLineNo(GenJournalBatch);
        case StatementLine."Proposal Kind" of
            StatementLine."Proposal Kind"::"Customer Payment":
                begin
                    InsertJournalLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo, Enum::"Gen. Journal Document Type"::Payment,
                        Enum::"Gen. Journal Account Type"::Customer, StatementLine."Proposed Account No.", StatementLine."Applies-to Doc. No.",
                        -StatementLine.Amount, StatementLine.Description);
                    AuditCode := 'DIARIO_COBRO';
                end;
            StatementLine."Proposal Kind"::"Vendor Payment":
                begin
                    InsertJournalLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo, Enum::"Gen. Journal Document Type"::Payment,
                        Enum::"Gen. Journal Account Type"::Vendor, StatementLine."Proposed Account No.", StatementLine."Applies-to Doc. No.",
                        -StatementLine.Amount, StatementLine.Description);
                    AuditCode := 'DIARIO_PAGO';
                end;
            StatementLine."Proposal Kind"::Difference:
                begin
                    InsertJournalLine(StatementLine, GenJournalBatch, DocumentNo, NextLineNo, Enum::"Gen. Journal Document Type"::" ",
                        Enum::"Gen. Journal Account Type"::"G/L Account", StatementLine."Proposed Account No.", '',
                        -StatementLine."Difference Amount", StrSubstNo(DifferenceDescTok, StatementLine.Description));
                    AuditCode := 'DIARIO_DIFERENCIA';
                end;
            else
                Error(NothingToCaptureErr, StatementLine."Line No." div 10000);
        end;
        Audit.Log(AuditCode, StatementLine.TableCaption(), StrSubstNo(LineKeyTok, StatementLine."Import Entry No.", StatementLine."Line No."),
            StatementLine."Proposed Account No.");
        exit(DocumentNo);
    end;

    /// <summary>Quita del diario lo que el asistente capturó solo y el muestreo marcó como incorrecto. False si ya se registró.</summary>
    procedure RemoveCaptureLine(StatementLine: Record "KFA Statement Line"; DocumentNo: Code[20]): Boolean
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        GenJournalLine: Record "Gen. Journal Line";
    begin
        GetBatch(GenJournalBatch);
        GenJournalLine.SetRange("Journal Template Name", GenJournalBatch."Journal Template Name");
        GenJournalLine.SetRange("Journal Batch Name", GenJournalBatch.Name);
        GenJournalLine.SetRange("Document No.", DocumentNo);
        GenJournalLine.SetRange("Account No.", StatementLine."Proposed Account No.");
        GenJournalLine.SetRange("Bal. Account No.", StatementLine."Bank Account No.");
        if not GenJournalLine.FindFirst() then
            exit(false);
        GenJournalLine.Delete(true);
        exit(true);
    end;

    /// <summary>
    /// Cobro de un cliente que mandó su comprobante de pago: un renglón por factura (aplicado a ella) y, si sobra, otro a
    /// cuenta del cliente, todos contra la cuenta bancaria. Nunca registra. Devuelve el número de documento usado.
    /// </summary>
    procedure CreateCustomerReceipt(CustomerNo: Code[20]; BankAccountNo: Code[20]; PostingDate: Date; CurrencyCode: Code[10]; Applications: Dictionary of [Code[20], Decimal]; OnAccount: Decimal; ExternalDocumentNo: Text; LineDescription: Text; DocumentHint: Code[20]): Code[20]
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        GenJournalLine: Record "Gen. Journal Line";
        Audit: Codeunit "KFA Audit";
        InvoiceNo: Code[20];
        DocumentNo: Code[20];
        NextLineNo: Integer;
    begin
        GetBatch(GenJournalBatch);
        NextLineNo := LastLineNo(GenJournalBatch);
        if PostingDate = 0D then
            PostingDate := WorkDate();
        DocumentNo := FreeDocumentNo(GenJournalBatch, PostingDate, DocumentHint);
        foreach InvoiceNo in Applications.Keys() do
            InsertReceiptLine(GenJournalBatch, NextLineNo, DocumentNo, CustomerNo, BankAccountNo, PostingDate, CurrencyCode, InvoiceNo,
                -Applications.Get(InvoiceNo), ExternalDocumentNo, LineDescription);
        if OnAccount <> 0 then
            InsertReceiptLine(GenJournalBatch, NextLineNo, DocumentNo, CustomerNo, BankAccountNo, PostingDate, CurrencyCode, '',
                -OnAccount, ExternalDocumentNo, LineDescription);
        Audit.Log('DIARIO_COBRO_COMPROBANTE', GenJournalLine.TableCaption(), DocumentNo, CustomerNo);
        exit(DocumentNo);
    end;

    /// <summary>Quita del diario el cobro que se capturó desde un comprobante. False si ya no está (por ejemplo, se registró).</summary>
    procedure RemoveCustomerReceipt(CustomerNo: Code[20]; DocumentNo: Code[20]): Boolean
    var
        GenJournalBatch: Record "Gen. Journal Batch";
        GenJournalLine: Record "Gen. Journal Line";
    begin
        GetBatch(GenJournalBatch);
        GenJournalLine.SetRange("Journal Template Name", GenJournalBatch."Journal Template Name");
        GenJournalLine.SetRange("Journal Batch Name", GenJournalBatch.Name);
        GenJournalLine.SetRange("Document No.", DocumentNo);
        GenJournalLine.SetRange("Account Type", GenJournalLine."Account Type"::Customer);
        GenJournalLine.SetRange("Account No.", CustomerNo);
        if GenJournalLine.IsEmpty() then
            exit(false);
        GenJournalLine.DeleteAll(true);
        exit(true);
    end;

    local procedure InsertReceiptLine(GenJournalBatch: Record "Gen. Journal Batch"; var NextLineNo: Integer; DocumentNo: Code[20]; CustomerNo: Code[20]; BankAccountNo: Code[20]; PostingDate: Date; CurrencyCode: Code[10]; AppliesToDocNo: Code[20]; LineAmount: Decimal; ExternalDocumentNo: Text; LineDescription: Text)
    var
        GenJournalLine: Record "Gen. Journal Line";
    begin
        NextLineNo += 10000;
        GenJournalLine.Init();
        GenJournalLine."Journal Template Name" := GenJournalBatch."Journal Template Name";
        GenJournalLine."Journal Batch Name" := GenJournalBatch.Name;
        GenJournalLine."Line No." := NextLineNo;
        GenJournalLine.Validate("Posting Date", PostingDate);
        GenJournalLine.Validate("Document Type", GenJournalLine."Document Type"::Payment);
        GenJournalLine."Document No." := DocumentNo;
        GenJournalLine.Validate("Account Type", GenJournalLine."Account Type"::Customer);
        GenJournalLine.Validate("Account No.", CustomerNo);
        GenJournalLine.Validate("Bal. Account Type", GenJournalLine."Bal. Account Type"::"Bank Account");
        GenJournalLine.Validate("Bal. Account No.", BankAccountNo);
        if CurrencyCode <> '' then
            GenJournalLine.Validate("Currency Code", CurrencyCode);
        GenJournalLine.Validate(Amount, LineAmount);
        if AppliesToDocNo <> '' then begin
            // Sin validar, como en CreateCaptureLine: la validación estándar abre diálogos y aquí puede no haber persona.
            GenJournalLine."Applies-to Doc. Type" := GenJournalLine."Applies-to Doc. Type"::Invoice;
            GenJournalLine."Applies-to Doc. No." := AppliesToDocNo;
        end;
        GenJournalLine.Description := CopyStr(LineDescription, 1, MaxStrLen(GenJournalLine.Description));
        GenJournalLine."External Document No." := CopyStr(ExternalDocumentNo, 1, MaxStrLen(GenJournalLine."External Document No."));
        GenJournalLine.Insert(true);
    end;

    /// <summary>Siguiente número de la serie que todavía no usa otro renglón de la sección (o la pista si no hay serie).</summary>
    local procedure FreeDocumentNo(GenJournalBatch: Record "Gen. Journal Batch"; PostingDate: Date; DocumentHint: Code[20]): Code[20]
    var
        GenJournalLine: Record "Gen. Journal Line";
        DocumentNo: Code[20];
        Tries: Integer;
    begin
        if GenJournalBatch."No. Series" <> '' then
            DocumentNo := PeekNextNo(GenJournalBatch."No. Series", PostingDate);
        if DocumentNo = '' then
            exit(DocumentHint);
        GenJournalLine.SetRange("Journal Template Name", GenJournalBatch."Journal Template Name");
        GenJournalLine.SetRange("Journal Batch Name", GenJournalBatch.Name);
        GenJournalLine.SetRange("Document No.", DocumentNo);
        Tries := 0;
        while (not GenJournalLine.IsEmpty()) and (Tries < 1000) do begin
            DocumentNo := IncStr(DocumentNo);
            GenJournalLine.SetRange("Document No.", DocumentNo);
            Tries += 1;
        end;
        exit(DocumentNo);
    end;

    local procedure InsertJournalLine(var StatementLine: Record "KFA Statement Line"; GenJournalBatch: Record "Gen. Journal Batch"; var DocumentNo: Code[20]; var NextLineNo: Integer; DocumentType: Enum "Gen. Journal Document Type"; AccountType: Enum "Gen. Journal Account Type"; AccountNo: Code[20]; AppliesToDocNo: Code[20]; LineAmount: Decimal; LineDescription: Text)
    var
        GenJournalLine: Record "Gen. Journal Line";
    begin
        if DocumentNo = '' then
            if GenJournalBatch."No. Series" <> '' then
                DocumentNo := PeekNextNo(GenJournalBatch."No. Series", StatementLine."Transaction Date")
            else
                DocumentNo := CopyStr(StrSubstNo(DocumentNoTok, StatementLine."Import Entry No."), 1, MaxStrLen(DocumentNo));
        NextLineNo += 10000;
        GenJournalLine.Init();
        GenJournalLine."Journal Template Name" := GenJournalBatch."Journal Template Name";
        GenJournalLine."Journal Batch Name" := GenJournalBatch.Name;
        GenJournalLine."Line No." := NextLineNo;
        GenJournalLine.Validate("Posting Date", StatementLine."Transaction Date");
        if DocumentType <> DocumentType::" " then
            GenJournalLine.Validate("Document Type", DocumentType);
        GenJournalLine."Document No." := DocumentNo;
        GenJournalLine.Validate("Account Type", AccountType);
        GenJournalLine.Validate("Account No.", AccountNo);
        GenJournalLine.Validate("Bal. Account Type", GenJournalLine."Bal. Account Type"::"Bank Account");
        GenJournalLine.Validate("Bal. Account No.", StatementLine."Bank Account No.");
        GenJournalLine.Validate(Amount, LineAmount);
        if AppliesToDocNo <> '' then begin
            // Se asigna sin validar: la validación estándar abre diálogos de tolerancia de pago y aquí no hay persona.
            GenJournalLine."Applies-to Doc. Type" := GenJournalLine."Applies-to Doc. Type"::Invoice;
            GenJournalLine."Applies-to Doc. No." := AppliesToDocNo;
        end;
        GenJournalLine.Description := CopyStr(LineDescription, 1, MaxStrLen(GenJournalLine.Description));
        GenJournalLine."External Document No." := CopyStr(StatementLine.Reference, 1, MaxStrLen(GenJournalLine."External Document No."));
        GenJournalLine.Insert(true);
        StatementLine.Status := StatementLine.Status::Journal;
        StatementLine.Modify();
    end;

    local procedure GetBatch(var GenJournalBatch: Record "Gen. Journal Batch")
    var
        Setup: Record "KFA Setup";
    begin
        Setup.GetRecordOnce();
        if (Setup."Journal Template Name" = '') or (Setup."Journal Batch Name" = '') then
            Error(NoBatchErr);
        GenJournalBatch.Get(Setup."Journal Template Name", Setup."Journal Batch Name");
    end;

    local procedure LastLineNo(GenJournalBatch: Record "Gen. Journal Batch"): Integer
    var
        GenJournalLine: Record "Gen. Journal Line";
    begin
        GenJournalLine.SetRange("Journal Template Name", GenJournalBatch."Journal Template Name");
        GenJournalLine.SetRange("Journal Batch Name", GenJournalBatch.Name);
        if GenJournalLine.FindLast() then
            exit(GenJournalLine."Line No.");
        exit(0);
    end;

    /// <summary>
    /// Siguiente número de la serie sin consumirlo. Se lee la tabla directamente porque el codeunit de series
    /// cambió en BC 24 («No. Series» reemplazó a «NoSeriesManagement») y la extensión corre desde BC 21.
    /// </summary>
    local procedure PeekNextNo(SeriesCode: Code[20]; PostingDate: Date): Code[20]
    var
        NoSeriesLine: Record "No. Series Line";
        NextNo: Code[20];
        Step: Integer;
    begin
        NoSeriesLine.SetRange("Series Code", SeriesCode);
        NoSeriesLine.SetRange(Open, true);
        NoSeriesLine.SetFilter("Starting Date", '%1|..%2', 0D, PostingDate);
        if not NoSeriesLine.FindLast() then
            exit('');
        if NoSeriesLine."Last No. Used" = '' then
            exit(NoSeriesLine."Starting No.");
        NextNo := NoSeriesLine."Last No. Used";
        for Step := 1 to NoSeriesLine."Increment-by No." do
            NextNo := IncStr(NextNo);
        exit(NextNo);
    end;
}

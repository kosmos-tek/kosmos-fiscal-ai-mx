/// <summary>
/// Sube un PDF, lo manda a leer, convierte la respuesta en renglones y corre la validación de calidad.
/// Nada se escribe hasta que la lectura termina: si la IA falla, no queda basura.
/// </summary>
codeunit 50509 "KFA Statement Mgt"
{
    Access = Internal;

    var
        SelectFileLbl: Label 'Selecciona el estado de cuenta en PDF';
        PdfFilterTok: Label 'PDF (*.pdf)|*.pdf', Locked = true;
        PdfMagicTok: Label 'JVBERi0', Locked = true;
        NotPdfErr: Label 'El archivo «%1» no es un PDF. Descarga el estado de cuenta en PDF desde la banca en línea.', Comment = '%1 = archivo';
        DuplicateErr: Label 'Este PDF ya se subió (estado de cuenta %1, %2). Si quieres leerlo de nuevo, rechaza o borra el anterior.', Comment = '%1 = folio, %2 = archivo';
        BankBlockedErr: Label 'La cuenta bancaria %1 está bloqueada. Desbloquéala antes de conciliar.', Comment = '%1 = cuenta';
        ReadingMsg: Label 'Leyendo el estado de cuenta con IA. Puede tardar un par de minutos…';
        LineKeyTok: Label '%1/%2', Locked = true;
        ReadDetailsTok: Label '%1 · %2 movimientos · calidad %3 %', Comment = '%1 = archivo, %2 = movimientos, %3 = calidad';

    procedure UploadAndRead(BankAccountNo: Code[20]): Integer
    var
        BankAccount: Record "Bank Account";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        OutStr: OutStream;
        UploadStream: InStream;
        FileName: Text;
    begin
        BankAccount.Get(BankAccountNo);
        if BankAccount.Blocked then
            Error(BankBlockedErr, BankAccountNo);
        if not UploadIntoStream(SelectFileLbl, '', PdfFilterTok, FileName, UploadStream) then
            exit(0);
        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, UploadStream);
        TempBlob.CreateInStream(InStr);
        exit(ReadFromBlob(BankAccount, TempBlob, FileName));
    end;

    procedure ReadFromBlob(BankAccount: Record "Bank Account"; var TempBlob: Codeunit "Temp Blob"; FileName: Text): Integer
    var
        StatementImport: Record "KFA Statement Import";
        Setup: Record "KFA Setup";
        Base64Convert: Codeunit "Base64 Convert";
        CryptographyManagement: Codeunit "Cryptography Management";
        AIReader: Codeunit "KFA AI Reader";
        QualityGate: Codeunit "KFA Quality Gate";
        Audit: Codeunit "KFA Audit";
        Statement: JsonObject;
        InStr: InStream;
        OutStr: OutStream;
        Window: Dialog;
        HashAlgorithmType: Option MD5,SHA1,SHA256,SHA384,SHA512;
        FileHash: Text;
        PdfBase64: Text;
        ModelUsed: Text;
        PagesUsed: Integer;
    begin
        Setup.GetRecordOnce();
        TempBlob.CreateInStream(InStr);
        FileHash := LowerCase(CryptographyManagement.GenerateHash(InStr, HashAlgorithmType::SHA256));
        StatementImport.SetRange("File Hash", FileHash);
        StatementImport.SetFilter(Status, '<>%1', StatementImport.Status::Rejected);
        if StatementImport.FindFirst() then
            Error(DuplicateErr, StatementImport."Entry No.", StatementImport."File Name");

        TempBlob.CreateInStream(InStr);
        PdfBase64 := Base64Convert.ToBase64(InStr);
        if not PdfBase64.StartsWith(PdfMagicTok) then
            Error(NotPdfErr, FileName);

        if GuiAllowed() then
            Window.Open(ReadingMsg);
        AIReader.ReadStatement(PdfBase64, BankHint(BankAccount), Statement, ModelUsed, PagesUsed);
        if GuiAllowed() then
            Window.Close();

        StatementImport.Reset();
        StatementImport.Init();
        StatementImport."Bank Account No." := BankAccount."No.";
        StatementImport."File Name" := CopyStr(FileName, 1, MaxStrLen(StatementImport."File Name"));
        StatementImport."File Hash" := CopyStr(FileHash, 1, MaxStrLen(StatementImport."File Hash"));
        StatementImport."AI Provider" := Setup."AI Provider";
        StatementImport."AI Model" := CopyStr(ModelUsed, 1, MaxStrLen(StatementImport."AI Model"));
        StatementImport.Pages := PagesUsed;
        StatementImport."Created By" := CopyStr(UserId(), 1, MaxStrLen(StatementImport."Created By"));
        StatementImport."Created At" := CurrentDateTime();
        StatementImport.Status := StatementImport.Status::Read;
        StatementImport.PDF.CreateOutStream(OutStr);
        TempBlob.CreateInStream(InStr);
        CopyStream(OutStr, InStr);
        StatementImport.Insert(true);

        ApplyStatement(StatementImport, Statement, BankAccount);
        QualityGate.Evaluate(StatementImport);
        StatementImport.CalcFields("Line Count");
        Audit.Log('LEER_ESTADO', StatementImport.TableCaption(), Format(StatementImport."Entry No."),
            StrSubstNo(ReadDetailsTok, FileName, StatementImport."Line Count", StatementImport."Quality Score %"));
        exit(StatementImport."Entry No.");
    end;

    local procedure ApplyStatement(var StatementImport: Record "KFA Statement Import"; Statement: JsonObject; BankAccount: Record "Bank Account")
    var
        StatementLine: Record "KFA Statement Line";
        RuleEngine: Codeunit "KFA Rule Engine";
        Json: Codeunit "KFA Json";
        Movements: JsonArray;
        Warnings: JsonArray;
        Token: JsonToken;
        Movement: JsonObject;
        WarningText: TextBuilder;
        BankCode: Code[10];
        LineNo: Integer;
    begin
        StatementImport."Detected Bank" := CopyStr(Json.GetText(Statement, 'banco'), 1, MaxStrLen(StatementImport."Detected Bank"));
        StatementImport."Detected Account" := CopyStr(Json.GetText(Statement, 'numero_cuenta'), 1, MaxStrLen(StatementImport."Detected Account"));
        StatementImport."Detected CLABE" := CopyStr(DigitsOnly(Json.GetText(Statement, 'clabe')), 1, MaxStrLen(StatementImport."Detected CLABE"));
        StatementImport."Currency Code" := CopyStr(Json.GetText(Statement, 'moneda'), 1, MaxStrLen(StatementImport."Currency Code"));
        StatementImport."Period Start" := Json.GetDate(Statement, 'periodo_inicio');
        StatementImport."Period End" := Json.GetDate(Statement, 'periodo_fin');
        StatementImport."Opening Balance" := Json.GetDecimal(Statement, 'saldo_inicial');
        StatementImport."Closing Balance" := Json.GetDecimal(Statement, 'saldo_final');
        StatementImport."Declared Debits" := Json.GetDecimal(Statement, 'total_cargos');
        StatementImport."Declared Credits" := Json.GetDecimal(Statement, 'total_abonos');
        if Json.GetArray(Statement, 'advertencias', Warnings) then
            foreach Token in Warnings do
                if Token.IsValue() then begin
                    if WarningText.Length() > 0 then
                        WarningText.Append(' · ');
                    WarningText.Append(Token.AsValue().AsText());
                end;
        StatementImport."AI Warnings" := CopyStr(WarningText.ToText(), 1, MaxStrLen(StatementImport."AI Warnings"));
        StatementImport.Modify();

        BankCode := BankCodeFor(BankAccount, StatementImport."Detected CLABE");
        if not Json.GetArray(Statement, 'movimientos', Movements) then
            exit;
        foreach Token in Movements do
            if Token.IsObject() then begin
                Movement := Token.AsObject();
                LineNo += 10000;
                StatementLine.Init();
                StatementLine."Import Entry No." := StatementImport."Entry No.";
                StatementLine."Line No." := LineNo;
                StatementLine."Bank Account No." := StatementImport."Bank Account No.";
                StatementLine."Transaction Date" := Json.GetDate(Movement, 'fecha');
                StatementLine.Description := CopyStr(Json.GetText(Movement, 'descripcion'), 1, MaxStrLen(StatementLine.Description));
                StatementLine.Reference := CopyStr(Json.GetText(Movement, 'referencia'), 1, MaxStrLen(StatementLine.Reference));
                StatementLine.Debit := Abs(Json.GetDecimal(Movement, 'cargo'));
                StatementLine.Credit := Abs(Json.GetDecimal(Movement, 'abono'));
                StatementLine.Amount := StatementLine.Credit - StatementLine.Debit;
                StatementLine."Has Balance" := Json.GetBoolean(Movement, 'tiene_saldo');
                StatementLine.Balance := Json.GetDecimal(Movement, 'saldo');
                StatementLine."Page No." := Json.GetInteger(Movement, 'pagina');
                StatementLine."AI Confidence %" := Json.GetInteger(Movement, 'confianza');
                StatementLine.Status := StatementLine.Status::Open;
                RuleEngine.Classify(StatementLine, BankCode);
                StatementLine.Insert();
            end;
    end;

    /// <summary>Pista de formato del banco: por los 3 primeros dígitos de la CLABE (código del banco ante Banxico).</summary>
    local procedure BankHint(BankAccount: Record "Bank Account"): Text
    var
        MexicanBank: Record "KFA Mexican Bank";
    begin
        if MexicanBank.Get(BankCodeFor(BankAccount, '')) then
            exit(MexicanBank."Reading Hint");
        exit('');
    end;

    local procedure BankCodeFor(BankAccount: Record "Bank Account"; DetectedClabe: Text): Code[10]
    var
        Clabe: Text;
    begin
        Clabe := DigitsOnly(BankAccount.IBAN);
        if StrLen(Clabe) <> 18 then
            Clabe := DetectedClabe;
        if StrLen(Clabe) < 3 then
            exit('');
        exit(CopyStr(Clabe, 1, 3));
    end;

    procedure DigitsOnly(Value: Text): Text
    begin
        exit(DelChr(Value, '=', DelChr(Value, '=', '0123456789')));
    end;

    /// <summary>Quien revisa confirma la lectura. Si los saldos no cuadran, pide confirmación expresa y lo deja en la bitácora.</summary>
    procedure Validate(var StatementImport: Record "KFA Statement Import")
    var
        QualityGate: Codeunit "KFA Quality Gate";
        Audit: Codeunit "KFA Audit";
        NotReviewableErr: Label 'Sólo se validan lecturas en estado «Leído» o «Por revisar». Este está «%1».', Comment = '%1 = estado';
        NotTiedQst: Label 'Los saldos no cuadran: %1. ¿Seguro que la lectura es correcta? Quedará registrado que la validaste con diferencia.', Comment = '%1 = motivo';
        ValidatedWithDiffTok: Label 'Validado con diferencia: %1', Comment = '%1 = motivo';
    begin
        if not (StatementImport.Status in [StatementImport.Status::Read, StatementImport.Status::"Needs Review"]) then
            Error(NotReviewableErr, StatementImport.Status);
        QualityGate.Evaluate(StatementImport);
        if StatementImport.Status = StatementImport.Status::Validated then
            exit;
        if not StatementImport."Balances Tie" then
            if not Confirm(NotTiedQst, false, StatementImport."Review Reason") then
                exit;
        StatementImport.Status := StatementImport.Status::Validated;
        StatementImport."Validated By" := CopyStr(UserId(), 1, MaxStrLen(StatementImport."Validated By"));
        StatementImport."Validated At" := CurrentDateTime();
        StatementImport.Modify();
        Audit.Log('VALIDAR_LECTURA', StatementImport.TableCaption(), Format(StatementImport."Entry No."),
            StrSubstNo(ValidatedWithDiffTok, StatementImport."Review Reason"));
    end;

    procedure Reject(var StatementImport: Record "KFA Statement Import")
    var
        Audit: Codeunit "KFA Audit";
        CannotRejectErr: Label 'No puedes rechazar un estado de cuenta que ya se está conciliando. Deshaz las conciliaciones en Business Central primero.';
    begin
        if StatementImport.Status in [StatementImport.Status::Reconciling, StatementImport.Status::Completed] then
            Error(CannotRejectErr);
        StatementImport.Status := StatementImport.Status::Rejected;
        StatementImport.Modify();
        Audit.Log('RECHAZAR_LECTURA', StatementImport.TableCaption(), Format(StatementImport."Entry No."), StatementImport."File Name");
    end;

    procedure LineKey(StatementLine: Record "KFA Statement Line"): Text
    begin
        exit(StrSubstNo(LineKeyTok, StatementLine."Import Entry No.", StatementLine."Line No."));
    end;

    procedure StatusStyle(Status: Enum "KFA Import Status"): Text
    begin
        case Status of
            Status::Validated, Status::Completed:
                exit('Favorable');
            Status::"Needs Review":
                exit('Attention');
            Status::Reconciling:
                exit('Ambiguous');
            Status::Rejected:
                exit('Unfavorable');
        end;
        exit('Standard');
    end;
}

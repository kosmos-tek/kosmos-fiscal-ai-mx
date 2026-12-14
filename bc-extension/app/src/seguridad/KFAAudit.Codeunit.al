/// <summary>Escribe en la bitácora encadenada. Hash = SHA-256(huella anterior | fecha | usuario | acción | tabla | registro | detalle).</summary>
codeunit 50503 "KFA Audit"
{
    Permissions = tabledata "KFA Audit Entry" = ri;

    var
        ChainTok: Label '%1|%2|%3|%4|%5|%6|%7', Locked = true;

    procedure Log(ActionName: Text; TableName: Text; RecordKey: Text; Details: Text)
    var
        AuditEntry: Record "KFA Audit Entry";
        LastEntry: Record "KFA Audit Entry";
        CryptographyManagement: Codeunit "Cryptography Management";
        HashAlgorithmType: Option MD5,SHA1,SHA256,SHA384,SHA512;
    begin
        LastEntry.LockTable();
        AuditEntry.Init();
        if LastEntry.FindLast() then begin
            AuditEntry."Entry No." := LastEntry."Entry No." + 1;
            AuditEntry."Previous Hash" := LastEntry.Hash;
        end else
            AuditEntry."Entry No." := 1;
        // A segundos: SQL Server guarda datetime con ~3 ms de precisión y la huella debe coincidir al releer.
        AuditEntry."Created At" := RoundDateTime(CurrentDateTime(), 1000, '<');
        AuditEntry."User ID" := CopyStr(UserId(), 1, MaxStrLen(AuditEntry."User ID"));
        AuditEntry.Action := CopyStr(ActionName, 1, MaxStrLen(AuditEntry.Action));
        AuditEntry."Table Caption" := CopyStr(TableName, 1, MaxStrLen(AuditEntry."Table Caption"));
        AuditEntry."Record Key" := CopyStr(RecordKey, 1, MaxStrLen(AuditEntry."Record Key"));
        AuditEntry.Details := CopyStr(Details, 1, MaxStrLen(AuditEntry.Details));
        AuditEntry.Hash := CopyStr(LowerCase(CryptographyManagement.GenerateHash(ChainText(AuditEntry), HashAlgorithmType::SHA256)), 1, MaxStrLen(AuditEntry.Hash));
        AuditEntry.Insert();
    end;

    /// <summary>Recorre la cadena y devuelve el primer movimiento alterado (0 si está íntegra).</summary>
    procedure VerifyChain(): Integer
    var
        AuditEntry: Record "KFA Audit Entry";
        CryptographyManagement: Codeunit "Cryptography Management";
        HashAlgorithmType: Option MD5,SHA1,SHA256,SHA384,SHA512;
        PreviousHash: Text[64];
    begin
        if AuditEntry.FindSet() then
            repeat
                if AuditEntry."Previous Hash" <> PreviousHash then
                    exit(AuditEntry."Entry No.");
                if LowerCase(CryptographyManagement.GenerateHash(ChainText(AuditEntry), HashAlgorithmType::SHA256)) <> AuditEntry.Hash then
                    exit(AuditEntry."Entry No.");
                PreviousHash := AuditEntry.Hash;
            until AuditEntry.Next() = 0;
        exit(0);
    end;

    local procedure ChainText(AuditEntry: Record "KFA Audit Entry"): Text
    begin
        exit(StrSubstNo(ChainTok, AuditEntry."Previous Hash", Format(AuditEntry."Created At", 0, 9), AuditEntry."User ID",
            AuditEntry.Action, AuditEntry."Table Caption", AuditEntry."Record Key", AuditEntry.Details));
    end;
}

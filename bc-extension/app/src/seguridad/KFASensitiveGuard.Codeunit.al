/// <summary>
/// Protege los datos bancarios sensibles: cuentas, CLABE/IBAN y SWIFT de proveedores y de las cuentas propias, y la
/// cuenta preferida del proveedor. Sólo quien tiene KFA BANK SENSITIVE puede cambiarlos (y queda en la bitácora).
/// Los demás piden el cambio con una solicitud que se aprueba. Se apaga con «Proteger datos bancarios» en la configuración.
/// </summary>
codeunit 50513 "KFA Sensitive Guard"
{
    Access = Internal;
    SingleInstance = true;

    var
        AllowedSystemId: Guid;
        ProtectedErr: Label 'Los datos bancarios de %1 están protegidos. Pide el cambio con «Solicitar cambio de cuenta bancaria»; lo aprueba alguien con el permiso KFA BANK SENSITIVE.', Comment = '%1 = tabla';
        ChangeTok: Label '%1: %2 → %3', Comment = '%1 = campo, %2 = antes, %3 = después';
        KeyTok: Label '%1/%2', Locked = true;

    /// <summary>Permite un único cambio sobre el registro indicado (lo usa la solicitud aprobada).</summary>
    procedure AllowOnce(RecordSystemId: Guid)
    begin
        AllowedSystemId := RecordSystemId;
    end;

    local procedure IsAllowed(RecordSystemId: Guid): Boolean
    var
        Setup: Record "KFA Setup";
        SensitiveAccess: Record "KFA Sensitive Access";
    begin
        if not IsNullGuid(AllowedSystemId) and (AllowedSystemId = RecordSystemId) then begin
            Clear(AllowedSystemId);
            exit(true);
        end;
        if Setup.Get() then
            if not Setup."Protect Bank Data" then
                exit(true);
        exit(SensitiveAccess.WritePermission());
    end;

    local procedure Check(RecordSystemId: Guid; TableName: Text; RecordKey: Text; ActionName: Text; Details: Text)
    var
        Audit: Codeunit "KFA Audit";
    begin
        if not IsAllowed(RecordSystemId) then
            Error(ProtectedErr, TableName);
        Audit.Log(ActionName, TableName, RecordKey, Details);
    end;

    local procedure Describe(var Changes: TextBuilder; FieldName: Text; OldValue: Text; NewValue: Text)
    begin
        if OldValue = NewValue then
            exit;
        if Changes.Length() > 0 then
            Changes.Append('; ');
        Changes.Append(StrSubstNo(ChangeTok, FieldName, Mask(OldValue), Mask(NewValue)));
    end;

    /// <summary>En la bitácora sólo quedan los últimos 4 dígitos.</summary>
    local procedure Mask(Value: Text): Text
    begin
        if StrLen(Value) <= 4 then
            exit(Value);
        exit('…' + CopyStr(Value, StrLen(Value) - 3));
    end;

    // ---------- Cuentas bancarias de proveedores ----------

    [EventSubscriber(ObjectType::Table, Database::"Vendor Bank Account", 'OnBeforeInsertEvent', '', false, false)]
    local procedure VendorBankOnBeforeInsert(var Rec: Record "Vendor Bank Account"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), StrSubstNo(KeyTok, Rec."Vendor No.", Rec.Code), 'ALTA_CUENTA_PROVEEDOR', Mask(Rec."Bank Account No." + Rec.IBAN));
    end;

    [EventSubscriber(ObjectType::Table, Database::"Vendor Bank Account", 'OnBeforeModifyEvent', '', false, false)]
    local procedure VendorBankOnBeforeModify(var Rec: Record "Vendor Bank Account"; var xRec: Record "Vendor Bank Account"; RunTrigger: Boolean)
    var
        Stored: Record "Vendor Bank Account";
        Changes: TextBuilder;
    begin
        if Rec.IsTemporary() then
            exit;
        if not Stored.Get(Rec."Vendor No.", Rec.Code) then
            exit;
        Describe(Changes, Rec.FieldCaption("Bank Account No."), Stored."Bank Account No.", Rec."Bank Account No.");
        Describe(Changes, Rec.FieldCaption(IBAN), Stored.IBAN, Rec.IBAN);
        Describe(Changes, Rec.FieldCaption("SWIFT Code"), Stored."SWIFT Code", Rec."SWIFT Code");
        Describe(Changes, Rec.FieldCaption("Bank Branch No."), Stored."Bank Branch No.", Rec."Bank Branch No.");
        Describe(Changes, Rec.FieldCaption("Transit No."), Stored."Transit No.", Rec."Transit No.");
        Describe(Changes, Rec.FieldCaption("Bank Clearing Code"), Stored."Bank Clearing Code", Rec."Bank Clearing Code");
        if Changes.Length() = 0 then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), StrSubstNo(KeyTok, Rec."Vendor No.", Rec.Code), 'CAMBIO_CUENTA_PROVEEDOR', Changes.ToText());
    end;

    [EventSubscriber(ObjectType::Table, Database::"Vendor Bank Account", 'OnBeforeDeleteEvent', '', false, false)]
    local procedure VendorBankOnBeforeDelete(var Rec: Record "Vendor Bank Account"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), StrSubstNo(KeyTok, Rec."Vendor No.", Rec.Code), 'BAJA_CUENTA_PROVEEDOR', Mask(Rec."Bank Account No." + Rec.IBAN));
    end;

    [EventSubscriber(ObjectType::Table, Database::"Vendor Bank Account", 'OnBeforeRenameEvent', '', false, false)]
    local procedure VendorBankOnBeforeRename(var Rec: Record "Vendor Bank Account"; var xRec: Record "Vendor Bank Account"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), StrSubstNo(KeyTok, xRec."Vendor No.", xRec.Code), 'RENOMBRAR_CUENTA_PROVEEDOR', StrSubstNo(KeyTok, Rec."Vendor No.", Rec.Code));
    end;

    [EventSubscriber(ObjectType::Table, Database::Vendor, 'OnBeforeModifyEvent', '', false, false)]
    local procedure VendorOnBeforeModify(var Rec: Record Vendor; var xRec: Record Vendor; RunTrigger: Boolean)
    var
        Stored: Record Vendor;
        Changes: TextBuilder;
    begin
        if Rec.IsTemporary() then
            exit;
        if not Stored.Get(Rec."No.") then
            exit;
        Describe(Changes, Rec.FieldCaption("Preferred Bank Account Code"), Stored."Preferred Bank Account Code", Rec."Preferred Bank Account Code");
        if Changes.Length() = 0 then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), Rec."No.", 'CAMBIO_CUENTA_PREFERIDA', Changes.ToText());
    end;

    // ---------- Cuentas bancarias propias ----------

    [EventSubscriber(ObjectType::Table, Database::"Bank Account", 'OnBeforeInsertEvent', '', false, false)]
    local procedure BankOnBeforeInsert(var Rec: Record "Bank Account"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), Rec."No.", 'ALTA_CUENTA_PROPIA', Mask(Rec."Bank Account No." + Rec.IBAN));
    end;

    [EventSubscriber(ObjectType::Table, Database::"Bank Account", 'OnBeforeModifyEvent', '', false, false)]
    local procedure BankOnBeforeModify(var Rec: Record "Bank Account"; var xRec: Record "Bank Account"; RunTrigger: Boolean)
    var
        Stored: Record "Bank Account";
        Changes: TextBuilder;
    begin
        if Rec.IsTemporary() then
            exit;
        if not Stored.Get(Rec."No.") then
            exit;
        Describe(Changes, Rec.FieldCaption("Bank Account No."), Stored."Bank Account No.", Rec."Bank Account No.");
        Describe(Changes, Rec.FieldCaption(IBAN), Stored.IBAN, Rec.IBAN);
        Describe(Changes, Rec.FieldCaption("SWIFT Code"), Stored."SWIFT Code", Rec."SWIFT Code");
        Describe(Changes, Rec.FieldCaption("Bank Branch No."), Stored."Bank Branch No.", Rec."Bank Branch No.");
        Describe(Changes, Rec.FieldCaption("Transit No."), Stored."Transit No.", Rec."Transit No.");
        if Changes.Length() = 0 then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), Rec."No.", 'CAMBIO_CUENTA_PROPIA', Changes.ToText());
    end;

    [EventSubscriber(ObjectType::Table, Database::"Bank Account", 'OnBeforeDeleteEvent', '', false, false)]
    local procedure BankOnBeforeDelete(var Rec: Record "Bank Account"; RunTrigger: Boolean)
    begin
        if Rec.IsTemporary() then
            exit;
        Check(Rec.SystemId, Rec.TableCaption(), Rec."No.", 'BAJA_CUENTA_PROPIA', Mask(Rec."Bank Account No." + Rec.IBAN));
    end;
}

/// <summary>
/// Candado contable. La IA sólo clasifica (cuenta, dimensión, tipo de movimiento); los importes los calcula el código.
/// Antes de crear cualquier diario se valida aquí, de forma determinista y sin IA:
///   1. el asiento cuadra y la suma de cargos es exactamente la del documento de origen (al centavo);
///   2. cada cuenta existe, es de registro, no está bloqueada, permite registro directo y no es una cuenta protegida
///      (bancos, clientes, proveedores, IVA: se mueven sólo con sus documentos y su configuración contable estándar);
///   3. la fecha está dentro del periodo permitido;
///   4. las dimensiones cumplen las reglas de registro de la empresa;
///   5. una cuenta que no se ha usado en el último año nunca va sola: la ve una persona.
/// Si falla una sola regla, la propuesta va a una persona con el motivo exacto. Al registrar, Business Central vuelve a
/// aplicar todas sus validaciones estándar.
/// </summary>
codeunit 50519 "KFA Posting Guard"
{
    Permissions = tabledata "G/L Entry" = r;

    var
        NoLinesErr: Label 'La propuesta no trae renglones.';
        ZeroAmountErr: Label 'El renglón %1 tiene importe cero.', Comment = '%1 = renglón';
        NoDateErr: Label 'El renglón %1 no tiene fecha de registro.', Comment = '%1 = renglón';
        DateNotAllowedErr: Label 'La fecha %1 está fuera del periodo permitido para registrar. Revisa la configuración de usuarios o de contabilidad.', Comment = '%1 = fecha';
        NotBalancedErr: Label 'El asiento no cuadra: la diferencia es %1.', Comment = '%1 = diferencia';
        TotalMismatchErr: Label 'Los cargos suman %1 y el documento de origen dice %2. La IA no calcula importes: revisa el origen.', Comment = '%1 = suma de cargos, %2 = total del documento';
        GLMissingErr: Label 'La cuenta %1 no existe.', Comment = '%1 = cuenta';
        GLHeadingErr: Label 'La cuenta %1 es de mayor (no de registro).', Comment = '%1 = cuenta';
        GLBlockedErr: Label 'La cuenta %1 está bloqueada.', Comment = '%1 = cuenta';
        GLNoDirectErr: Label 'La cuenta %1 no permite registro directo; se mueve sólo con sus documentos.', Comment = '%1 = cuenta';
        GLGuardedErr: Label 'La cuenta %1 está protegida para el asistente (%2).', Comment = '%1 = cuenta, %2 = motivo';
        GLNewErr: Label 'La cuenta %1 no se ha usado en el último año. Una persona debe confirmar que es la correcta.', Comment = '%1 = cuenta';
        CustomerErr: Label 'El cliente %1 no existe o está bloqueado.', Comment = '%1 = cliente';
        VendorErr: Label 'El proveedor %1 no existe o está bloqueado.', Comment = '%1 = proveedor';
        BankErr: Label 'La cuenta bancaria %1 no existe o está bloqueada.', Comment = '%1 = banco';
        AccountTypeErr: Label 'El asistente sólo propone movimientos a cuentas contables, clientes, proveedores y bancos (renglón %1).', Comment = '%1 = renglón';
        NoAccountErr: Label 'El renglón %1 no tiene cuenta.', Comment = '%1 = renglón';

    /// <summary>Valida los renglones propuestos. ExpectedTotal = total del documento de origen (0 = no comparar).</summary>
    procedure Check(var ProposedLine: Record "Gen. Journal Line" temporary; ExpectedTotal: Decimal; var Problems: List of [Text]): Boolean
    var
        DimensionManagement: Codeunit DimensionManagement;
        UserSetupManagement: Codeunit "User Setup Management";
        TableIDs: array[10] of Integer;
        AccountNos: array[10] of Code[20];
        Unbalanced: Decimal;
        Debits: Decimal;
        LineNo: Integer;
    begin
        Clear(Problems);
        if not ProposedLine.FindSet() then begin
            Problems.Add(NoLinesErr);
            exit(false);
        end;
        repeat
            LineNo += 1;
            if ProposedLine.Amount = 0 then
                Problems.Add(StrSubstNo(ZeroAmountErr, LineNo));
            if ProposedLine."Posting Date" = 0D then
                Problems.Add(StrSubstNo(NoDateErr, LineNo))
            else
                if not UserSetupManagement.IsPostingDateValid(ProposedLine."Posting Date") then
                    Problems.Add(StrSubstNo(DateNotAllowedErr, ProposedLine."Posting Date"));
            CheckAccount(ProposedLine."Account Type", ProposedLine."Account No.", ProposedLine."Posting Date", LineNo, Problems);
            if ProposedLine."Bal. Account No." <> '' then begin
                CheckAccount(ProposedLine."Bal. Account Type", ProposedLine."Bal. Account No.", ProposedLine."Posting Date", LineNo, Problems);
                Debits += Abs(ProposedLine.Amount);
            end else begin
                Unbalanced += ProposedLine.Amount;
                if ProposedLine.Amount > 0 then
                    Debits += ProposedLine.Amount;
            end;
            if ProposedLine."Account Type" = ProposedLine."Account Type"::"G/L Account" then begin
                Clear(TableIDs);
                Clear(AccountNos);
                TableIDs[1] := Database::"G/L Account";
                AccountNos[1] := ProposedLine."Account No.";
                if not DimensionManagement.CheckDimValuePosting(TableIDs, AccountNos, ProposedLine."Dimension Set ID") then
                    Problems.Add(DimensionManagement.GetDimValuePostingErr());
            end;
        until ProposedLine.Next() = 0;

        if Round(Unbalanced, 0.01) <> 0 then
            Problems.Add(StrSubstNo(NotBalancedErr, Format(Unbalanced, 0, '<Precision,2:2><Standard Format,0>')));
        if (ExpectedTotal <> 0) and (Abs(Round(Debits, 0.01) - Round(Abs(ExpectedTotal), 0.01)) > 0.005) then
            Problems.Add(StrSubstNo(TotalMismatchErr, Format(Debits, 0, '<Precision,2:2><Standard Format,0>'), Format(Abs(ExpectedTotal), 0, '<Precision,2:2><Standard Format,0>')));
        exit(Problems.Count() = 0);
    end;

    local procedure CheckAccount(AccountType: Enum "Gen. Journal Account Type"; AccountNo: Code[20]; PostingDate: Date; LineNo: Integer; var Problems: List of [Text])
    var
        GLAccount: Record "G/L Account";
        AccountGuard: Record "KFA Account Guard";
        Customer: Record Customer;
        Vendor: Record Vendor;
        BankAccount: Record "Bank Account";
    begin
        if AccountNo = '' then begin
            Problems.Add(StrSubstNo(NoAccountErr, LineNo));
            exit;
        end;
        case AccountType of
            AccountType::"G/L Account":
                begin
                    if not GLAccount.Get(AccountNo) then begin
                        Problems.Add(StrSubstNo(GLMissingErr, AccountNo));
                        exit;
                    end;
                    if GLAccount."Account Type" <> GLAccount."Account Type"::Posting then
                        Problems.Add(StrSubstNo(GLHeadingErr, AccountNo));
                    if GLAccount.Blocked then
                        Problems.Add(StrSubstNo(GLBlockedErr, AccountNo));
                    if not GLAccount."Direct Posting" then
                        Problems.Add(StrSubstNo(GLNoDirectErr, AccountNo));
                    if AccountGuard.Get(AccountNo) then
                        Problems.Add(StrSubstNo(GLGuardedErr, AccountNo, AccountGuard.Reason));
                    if IsNewForAgent(AccountNo, PostingDate) then
                        Problems.Add(StrSubstNo(GLNewErr, AccountNo));
                end;
            AccountType::Customer:
                if not Customer.Get(AccountNo) or (Customer.Blocked = Customer.Blocked::All) then
                    Problems.Add(StrSubstNo(CustomerErr, AccountNo));
            AccountType::Vendor:
                if not Vendor.Get(AccountNo) or (Vendor.Blocked = Vendor.Blocked::All) then
                    Problems.Add(StrSubstNo(VendorErr, AccountNo));
            AccountType::"Bank Account":
                if not BankAccount.Get(AccountNo) or BankAccount.Blocked then
                    Problems.Add(StrSubstNo(BankErr, AccountNo));
            else
                Problems.Add(StrSubstNo(AccountTypeErr, LineNo));
        end;
    end;

    local procedure IsNewForAgent(AccountNo: Code[20]; PostingDate: Date): Boolean
    var
        GLEntry: Record "G/L Entry";
    begin
        if PostingDate = 0D then
            PostingDate := WorkDate();
        GLEntry.SetRange("G/L Account No.", AccountNo);
        GLEntry.SetRange("Posting Date", CalcDate('<-1Y>', PostingDate), PostingDate);
        exit(GLEntry.IsEmpty());
    end;

    /// <summary>Une los problemas en un solo texto para mostrarlo a la persona.</summary>
    procedure JoinProblems(Problems: List of [Text]): Text
    var
        Problem: Text;
        Result: TextBuilder;
    begin
        foreach Problem in Problems do begin
            if Result.Length() > 0 then
                Result.Append(' · ');
            Result.Append(Problem);
        end;
        exit(Result.ToText());
    end;
}

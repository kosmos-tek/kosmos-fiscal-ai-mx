/// <summary>
/// Validación determinista de la lectura. No confía en la IA: comprueba aritmética, saldos corridos, cuenta y la
/// confianza de cada renglón. Si algo no cuadra, la lectura queda «Por revisar» y dice exactamente qué revisar.
/// </summary>
codeunit 50510 "KFA Quality Gate"
{
    Access = Internal;

    var
        Tolerance: Decimal;
        NotTiedTok: Label 'Saldo inicial %1 + abonos %2 − cargos %3 = %4, pero el saldo final leído es %5.', Comment = '%1 = saldo inicial, %2 = abonos, %3 = cargos, %4 = saldo calculado, %5 = saldo final';
        DeclaredTok: Label 'Los totales del banco (cargos %1, abonos %2) no coinciden con la suma de renglones (cargos %3, abonos %4).', Comment = '%1 = cargos del banco, %2 = abonos del banco, %3 = cargos leídos, %4 = abonos leídos';
        RunningTok: Label '%1 renglones no cuadran con el saldo corrido (el primero: renglón %2).', Comment = '%1 = cuántos, %2 = renglón';
        AccountTok: Label 'La cuenta del PDF (%1) no coincide con la cuenta bancaria %2.', Comment = '%1 = cuenta leída, %2 = cuenta de BC';
        LowConfidenceTok: Label '%1 renglones con confianza menor a %2 %.', Comment = '%1 = cuántos, %2 = umbral';
        NoLinesTok: Label 'No se leyó ningún movimiento.';
        NoDatesTok: Label '%1 renglones sin fecha legible.', Comment = '%1 = cuántos';
        SeparatorTok: Label ' ', Locked = true;

    procedure Evaluate(var StatementImport: Record "KFA Statement Import")
    var
        Setup: Record "KFA Setup";
        StatementLine: Record "KFA Statement Line";
        Reasons: TextBuilder;
        Running: Decimal;
        SumDebits: Decimal;
        SumCredits: Decimal;
        Score: Decimal;
        ConfidenceSum: Decimal;
        LineCount: Integer;
        LowConfidence: Integer;
        RunningBreaks: Integer;
        FirstBreak: Integer;
        NoDate: Integer;
    begin
        Setup.GetRecordOnce();
        Tolerance := 0.01;
        FirstBreak := 0;
        Running := StatementImport."Opening Balance";
        StatementLine.SetRange("Import Entry No.", StatementImport."Entry No.");
        if StatementLine.FindSet() then
            repeat
                LineCount += 1;
                SumDebits += StatementLine.Debit;
                SumCredits += StatementLine.Credit;
                Running += StatementLine.Amount;
                ConfidenceSum += StatementLine."AI Confidence %";
                if StatementLine."AI Confidence %" < Setup."Reading Threshold %" then
                    LowConfidence += 1;
                if StatementLine."Transaction Date" = 0D then
                    NoDate += 1;
                if StatementLine."Has Balance" then
                    if Abs(Running - StatementLine.Balance) > Tolerance then begin
                        RunningBreaks += 1;
                        if FirstBreak = 0 then
                            FirstBreak := StatementLine."Line No." div 10000;
                        Running := StatementLine.Balance;
                    end;
            until StatementLine.Next() = 0;

        Score := 100;
        if LineCount = 0 then begin
            AddReason(Reasons, NoLinesTok);
            Score := 0;
        end else
            Score := Round(ConfidenceSum / LineCount, 0.01);

        StatementImport."Balances Tie" :=
            Abs(StatementImport."Opening Balance" + SumCredits - SumDebits - StatementImport."Closing Balance") <= Tolerance;
        if not StatementImport."Balances Tie" then begin
            AddReason(Reasons, StrSubstNo(NotTiedTok, StatementImport."Opening Balance", SumCredits, SumDebits,
                StatementImport."Opening Balance" + SumCredits - SumDebits, StatementImport."Closing Balance"));
            Score := Min(Score, 50);
        end;
        if ((StatementImport."Declared Debits" <> 0) and (Abs(StatementImport."Declared Debits" - SumDebits) > Tolerance)) or
           ((StatementImport."Declared Credits" <> 0) and (Abs(StatementImport."Declared Credits" - SumCredits) > Tolerance))
        then begin
            AddReason(Reasons, StrSubstNo(DeclaredTok, StatementImport."Declared Debits", StatementImport."Declared Credits", SumDebits, SumCredits));
            Score := Min(Score, 60);
        end;
        if RunningBreaks > 0 then begin
            AddReason(Reasons, StrSubstNo(RunningTok, RunningBreaks, FirstBreak));
            Score := Min(Score, 70);
        end;
        if not AccountMatches(StatementImport) then begin
            AddReason(Reasons, StrSubstNo(AccountTok, AccountShown(StatementImport), StatementImport."Bank Account No."));
            Score := Min(Score, 40);
        end;
        if LowConfidence > 0 then
            AddReason(Reasons, StrSubstNo(LowConfidenceTok, LowConfidence, Setup."Reading Threshold %"));
        if NoDate > 0 then begin
            AddReason(Reasons, StrSubstNo(NoDatesTok, NoDate));
            Score := Min(Score, 50);
        end;

        StatementImport."Quality Score %" := Score;
        StatementImport."Review Reason" := CopyStr(Reasons.ToText(), 1, MaxStrLen(StatementImport."Review Reason"));
        if (Reasons.Length() = 0) and (Score >= Setup."Reading Threshold %") then begin
            StatementImport.Status := StatementImport.Status::Validated;
            StatementImport."Validated By" := '';
            StatementImport."Validated At" := CurrentDateTime();
        end else
            StatementImport.Status := StatementImport.Status::"Needs Review";
        StatementImport.Modify();
    end;

    local procedure AccountMatches(StatementImport: Record "KFA Statement Import"): Boolean
    var
        BankAccount: Record "Bank Account";
        StatementMgt: Codeunit "KFA Statement Mgt";
        Ours: Text;
        OursClabe: Text;
        Detected: Text;
    begin
        if not BankAccount.Get(StatementImport."Bank Account No.") then
            exit(false);
        OursClabe := StatementMgt.DigitsOnly(BankAccount.IBAN);
        Ours := StatementMgt.DigitsOnly(BankAccount."Bank Account No.");
        if (StatementImport."Detected CLABE" <> '') and (OursClabe <> '') then
            exit(StatementImport."Detected CLABE" = OursClabe);
        Detected := StatementMgt.DigitsOnly(StatementImport."Detected Account");
        if (Detected = '') or (Ours = '') then
            exit(false);
        // Los bancos suelen mostrar la cuenta enmascarada: basta que coincidan los últimos 4 dígitos.
        if (StrLen(Detected) < 4) or (StrLen(Ours) < 4) then
            exit(Detected = Ours);
        exit(CopyStr(Detected, StrLen(Detected) - 3) = CopyStr(Ours, StrLen(Ours) - 3));
    end;

    local procedure AccountShown(StatementImport: Record "KFA Statement Import"): Text
    begin
        if StatementImport."Detected CLABE" <> '' then
            exit(StatementImport."Detected CLABE");
        exit(StatementImport."Detected Account");
    end;

    local procedure AddReason(var Reasons: TextBuilder; Reason: Text)
    begin
        if Reasons.Length() > 0 then
            Reasons.Append(SeparatorTok);
        Reasons.Append(Reason);
    end;

    local procedure Min(A: Decimal; B: Decimal): Decimal
    begin
        if A < B then
            exit(A);
        exit(B);
    end;
}

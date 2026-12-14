/// <summary>
/// Términos y condiciones obligatorios: cada persona los acepta una vez por versión antes de usar cualquier función.
/// Sin aceptación no se continúa. La evidencia queda en «KFA Terms Acceptance», en la bitácora y, si hay servicio
/// KOSMOS, también en el servicio (que bloquea los módulos del tenant hasta que alguien acepte).
/// </summary>
codeunit 50525 "KFA Terms Mgt"
{
    Permissions = tabledata "KFA Terms Acceptance" = rim;

    var
        VersionTok: Label '2026-12', Locked = true;
        ResourceTok: Label 'terminos-es-MX.txt', Locked = true;
        AuditActionTok: Label 'TERMINOS_ACEPTADOS', Locked = true;
        AuditDetailTok: Label 'Versión %1 · huella %2', Locked = true, Comment = '%1 = versión, %2 = SHA-256';
        DeclinedErr: Label 'Para usar KOSMOS Fiscal AI MX necesitas aceptar los términos y condiciones. Vuelve a abrir la página y acéptalos, o pide ayuda a tu administrador.';
        PendingErr: Label 'Nadie ha aceptado todavía los términos y condiciones de KOSMOS Fiscal AI MX (versión %1). Abre KOSMOS Fiscal AI en Business Central y acéptalos para que el proceso pueda correr.', Comment = '%1 = versión';

    procedure CurrentVersion(): Code[10]
    begin
        exit(VersionTok);
    end;

    procedure TermsText(): Text
    begin
        exit(NavApp.GetResourceAsText(ResourceTok, TextEncoding::UTF8));
    end;

    procedure TextHash(): Text[64]
    var
        CryptographyManagement: Codeunit "Cryptography Management";
        HashAlgorithmType: Option MD5,SHA1,SHA256,SHA384,SHA512;
    begin
        exit(CopyStr(LowerCase(CryptographyManagement.GenerateHash(TermsText(), HashAlgorithmType::SHA256)), 1, 64));
    end;

    /// <summary>¿La persona actual aceptó la versión vigente?</summary>
    procedure IsAccepted(): Boolean
    var
        Acceptance: Record "KFA Terms Acceptance";
    begin
        Acceptance.SetCurrentKey("User Security ID", "Terms Version");
        Acceptance.SetRange("User Security ID", UserSecurityId());
        Acceptance.SetRange("Terms Version", VersionTok);
        exit(not Acceptance.IsEmpty());
    end;

    /// <summary>¿Alguien en el entorno aceptó la versión vigente? Sirve para procesos en segundo plano.</summary>
    procedure IsAcceptedByAnyone(): Boolean
    var
        Acceptance: Record "KFA Terms Acceptance";
    begin
        Acceptance.SetRange("Terms Version", VersionTok);
        exit(not Acceptance.IsEmpty());
    end;

    /// <summary>
    /// Con pantalla: muestra los términos a quien no los ha aceptado y detiene todo si no acepta.
    /// Sin pantalla (cola de proyectos, API): exige que alguien del entorno los haya aceptado.
    /// </summary>
    procedure EnsureAccepted()
    var
        TermsPage: Page "KFA Terms";
    begin
        if not GuiAllowed() then begin
            if not IsAcceptedByAnyone() then
                Error(PendingErr, VersionTok);
            exit;
        end;
        if IsAccepted() then
            exit;
        TermsPage.RunModal();
        if not TermsPage.WasAccepted() then
            Error(DeclinedErr);
    end;

    procedure ShowTerms()
    var
        TermsPage: Page "KFA Terms";
    begin
        TermsPage.SetReadOnly();
        TermsPage.RunModal();
    end;

    procedure RegisterAcceptance()
    var
        Acceptance: Record "KFA Terms Acceptance";
        User: Record User;
        Setup: Record "KFA Setup";
        Audit: Codeunit "KFA Audit";
    begin
        if IsAccepted() then
            exit;
        Acceptance.Init();
        Acceptance."User Security ID" := UserSecurityId();
        Acceptance."User ID" := CopyStr(UserId(), 1, MaxStrLen(Acceptance."User ID"));
        if User.Get(UserSecurityId()) then
            Acceptance."Full Name" := User."Full Name";
        Acceptance."Terms Version" := VersionTok;
        Acceptance."Accepted At" := CurrentDateTime();
        Acceptance."Text Hash" := TextHash();
        Acceptance."Company Name" := CopyStr(CompanyName(), 1, MaxStrLen(Acceptance."Company Name"));
        if Setup.Get() then
            Acceptance.Edition := CopyStr(Setup.Edition(), 1, MaxStrLen(Acceptance.Edition));
        Acceptance.Insert();
        Audit.Log(AuditActionTok, Acceptance.TableCaption(), Format(Acceptance."Entry No."), StrSubstNo(AuditDetailTok, VersionTok, Acceptance."Text Hash"));
        Commit();
        if TryRegisterInService(Acceptance) then begin
            Acceptance."Service Registered" := true;
            Acceptance.Modify();
        end;
    end;

    [TryFunction]
    local procedure TryRegisterInService(Acceptance: Record "KFA Terms Acceptance")
    var
        ServiceClient: Codeunit "KFA Service Client";
        Body: JsonObject;
    begin
        Body.Add('version', Acceptance."Terms Version");
        Body.Add('usuario', Acceptance."User ID");
        Body.Add('nombre', Acceptance."Full Name");
        Body.Add('empresa', Acceptance."Company Name");
        Body.Add('huella', Acceptance."Text Hash");
        Body.Add('edicion', Acceptance.Edition);
        ServiceClient.AcceptTerms(Body);
    end;
}

codeunit 95007 "KBA AI Secret"
{
    // The key of the AI provider, in the isolated storage of this app (encrypted when the database encryption is on), never in a table.
    // Only a user who can change KBA AI Setup sets or deletes it; the host app can add its own check with OnCheckCanSetKey.
    Access = Internal;

    var
        KeyNameTxt: Label 'KBA-AI-PROVIDER-KEY', Locked = true;
        StoredMsg: Label 'The key of the AI provider was stored (%1 characters). It is never shown again.', Comment = '%1 = length';
        DifferentErr: Label 'The two keys are not the same.';
        NoPermissionErr: Label 'You do not have permission to change the AI setup.';

    [NonDebuggable]
    procedure SetKeyWithPrompt()
    var
        AISetup: Record "KBA AI Setup";
        CryptographyManagement: Codeunit "Cryptography Management";
        PasswordPage: Page "KBA AI Key Dialog";
        NewKey: Text;
        Repeated: Text;
    begin
        CheckCanSetKey();
        if not AISetup.Get() then begin
            AISetup.Init();
            AISetup.Insert();
        end;
        PasswordPage.SetUser(Format(AISetup.Provider));
        if PasswordPage.RunModal() <> Action::OK then
            exit;
        PasswordPage.GetValues(NewKey, Repeated);
        if NewKey <> Repeated then
            Error(DifferentErr);
        NewKey := DelChr(NewKey, '<>', ' ');
        if CryptographyManagement.IsEncryptionEnabled() and (StrLen(NewKey) <= 200) then
            IsolatedStorage.SetEncrypted(KeyNameTxt, NewKey, DataScope::Company)
        else
            IsolatedStorage.Set(KeyNameTxt, NewKey, DataScope::Company);
        AISetup."Key Stored" := NewKey <> '';
        AISetup.Modify();
        Message(StoredMsg, StrLen(NewKey));
    end;

    [NonDebuggable]
    procedure GetKey(var ApiKey: Text): Boolean
    begin
        if not IsolatedStorage.Get(KeyNameTxt, DataScope::Company, ApiKey) then
            exit(false);
        exit(ApiKey <> '');
    end;

    procedure DeleteKey()
    var
        AISetup: Record "KBA AI Setup";
    begin
        CheckCanSetKey();
        if IsolatedStorage.Contains(KeyNameTxt, DataScope::Company) then
            IsolatedStorage.Delete(KeyNameTxt, DataScope::Company);
        if AISetup.Get() then begin
            AISetup."Key Stored" := false;
            AISetup.Modify();
        end;
    end;

    local procedure CheckCanSetKey()
    var
        AISetup: Record "KBA AI Setup";
    begin
        if not AISetup.WritePermission() then
            Error(NoPermissionErr);
        OnCheckCanSetKey();
    end;

    // The host app can stop users that should not change the key (raise an error).
    [IntegrationEvent(false, false)]
    local procedure OnCheckCanSetKey()
    begin
    end;
}

/// <summary>Al actualizar: agrega catálogos y reglas nuevas de esta versión, sin tocar lo que el cliente cambió.</summary>
codeunit 50501 "KFA Upgrade"
{
    Subtype = Upgrade;

    trigger OnUpgradePerCompany()
    var
        Defaults: Codeunit "KFA Defaults";
    begin
        Defaults.Load(false);
    end;
}

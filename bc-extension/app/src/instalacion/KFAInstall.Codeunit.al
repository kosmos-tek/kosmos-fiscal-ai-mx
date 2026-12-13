/// <summary>Al instalar en cada empresa: carga la configuración inicial sin pisar nada que exista.</summary>
codeunit 50500 "KFA Install"
{
    Subtype = Install;

    trigger OnInstallAppPerCompany()
    var
        Defaults: Codeunit "KFA Defaults";
    begin
        Defaults.Load(false);
    end;
}

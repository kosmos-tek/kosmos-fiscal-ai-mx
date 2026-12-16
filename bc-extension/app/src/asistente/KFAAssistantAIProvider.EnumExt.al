/// <summary>El asistente Kosmo usa la IA que la empresa ya configuró en KOSMOS Fiscal AI: una sola configuración y los mismos términos.</summary>
enumextension 50500 "KFA Assistant AI Provider" extends "KBA AI Provider"
{
    value(50500; "KOSMOS Fiscal AI")
    {
        Caption = 'KOSMOS Fiscal AI (la IA que ya configuraste)';
        Implementation = "KBA IAI Provider" = "KFA Assistant AI";
    }
}

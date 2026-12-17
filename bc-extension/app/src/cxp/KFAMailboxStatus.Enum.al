/// <summary>En qué quedó cada archivo del buzón único.</summary>
enum 50516 "KFA Mailbox Status"
{
    Extensible = false;
    Caption = 'Estado en el buzón';

    value(0; New) { Caption = 'Nuevo'; }
    value(1; Processed) { Caption = 'Procesado'; }
    value(2; "Needs Attention") { Caption = 'Necesita tu atención'; }
    value(3; Ignored) { Caption = 'Archivado sin procesar'; }
    value(4; Duplicate) { Caption = 'Duplicado'; }
}

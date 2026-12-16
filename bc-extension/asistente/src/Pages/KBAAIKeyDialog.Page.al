page 95006 "KBA AI Key Dialog"
{
    // Asks the key of the AI provider twice (masked). The key is never shown again; KBA AI Secret keeps it in the isolated storage.
    Caption = 'Key of the AI provider';
    PageType = StandardDialog;

    layout
    {
        area(Content)
        {
            field(ProviderName; ProviderValue)
            {
                ApplicationArea = All;
                Caption = 'Provider';
                ToolTip = 'AI provider of the setup.';
                Editable = false;
            }
            field(KeyField; KeyValue)
            {
                ApplicationArea = All;
                Caption = 'Key';
                ToolTip = 'Key of the AI resource.';
                ExtendedDatatype = Masked;
            }
            field(RepeatField; RepeatValue)
            {
                ApplicationArea = All;
                Caption = 'Repeat the key';
                ToolTip = 'Write the same key again.';
                ExtendedDatatype = Masked;
            }
        }
    }

    var
        ProviderValue: Text;
        KeyValue: Text;
        RepeatValue: Text;

    procedure SetUser(NewProvider: Text)
    begin
        ProviderValue := NewProvider;
    end;

    [NonDebuggable]
    procedure GetValues(var NewKey: Text; var Repeated: Text)
    begin
        NewKey := KeyValue;
        Repeated := RepeatValue;
    end;
}

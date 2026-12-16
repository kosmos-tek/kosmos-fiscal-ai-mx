enum 95002 "KBA Support Status"
{
    // v5.43: status of a support request written from the Business Assistant (page or FactBox).
    Extensible = false;
    Caption = 'Support Status';

    value(0; Pending)
    {
        Caption = 'Pending';
    }
    value(1; Sent)
    {
        Caption = 'Sent';
    }
    value(2; Failed)
    {
        Caption = 'Failed';
    }
}

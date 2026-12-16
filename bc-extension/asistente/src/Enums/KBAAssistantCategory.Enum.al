enum 95000 "KBA Assistant Category"
{
    // v5.41: kind of a topic of the Business Assistant (KBA Assistant Topic).
    Caption = 'Assistant Category';
    Extensible = true;

    value(0; "How To")
    {
        Caption = 'How To';
    }
    value(1; "Where Is")
    {
        Caption = 'Where Is';
    }
    value(2; Explain)
    {
        Caption = 'Explain';
    }
    value(3; Report)
    {
        Caption = 'Report';
    }
    value(4; Process)
    {
        Caption = 'Process';
    }
    value(5; Setup)
    {
        Caption = 'Setup';
    }
    value(6; Security)
    {
        Caption = 'Security';
    }
    value(7; Intelligence)
    {
        Caption = 'Intelligence';
    }
    // v5.47: imported topics of support (frequent errors and support questions) from the topic template (KBA Topic Transfer).
    value(8; "Common Error")
    {
        Caption = 'Common Error';
    }
    value(9; "Support Question")
    {
        Caption = 'Support Question';
    }
}

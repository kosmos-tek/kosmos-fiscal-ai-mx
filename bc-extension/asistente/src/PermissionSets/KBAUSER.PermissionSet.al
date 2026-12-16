permissionset 95001 "KBA USER"
{
    // To use the chat: read topics (the counter of times asked is updated by the codeunit), write the AI usage log and support requests.
    Assignable = true;
    Caption = 'Business Assistant user', Locked = true;
    Permissions = tabledata "KBA Assistant Topic" = R,
        tabledata "KBA AI Setup" = R,
        tabledata "KBA AI Usage Log" = R,
        tabledata "KBA Support Request" = RI,
        tabledata "KBA Assistant Setup" = R,
        table "KBA Assistant Topic" = X,
        table "KBA AI Setup" = X,
        table "KBA AI Usage Log" = X,
        table "KBA Support Request" = X,
        table "KBA Assistant Setup" = X,
        codeunit "KBA Assistant Mgt" = X,
        codeunit "KBA Assistant Knowledge" = X,
        codeunit "KBA AI Mgt" = X,
        codeunit "KBA AI Azure OpenAI" = X,
        codeunit "KBA AI Anthropic" = X,
        codeunit "KBA AI None" = X,
        codeunit "KBA AI Secret" = X,
        codeunit "KBA Support Request Mgt" = X,
        page "KBA Business Assistant" = X,
        page "KBA Assistant FactBox" = X,
        page "KBA Assistant Topics" = X,
        page "KBA Support Requests" = X;
}

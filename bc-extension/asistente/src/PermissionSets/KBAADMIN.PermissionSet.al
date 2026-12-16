permissionset 95000 "KBA ADMIN"
{
    // Everything of the Business Assistant: topics, AI setup and key, usage log, support requests and setup.
    Assignable = true;
    Caption = 'Business Assistant admin', Locked = true;
    Permissions = tabledata "KBA Assistant Topic" = RIMD,
        tabledata "KBA AI Setup" = RIMD,
        tabledata "KBA AI Usage Log" = RIMD,
        tabledata "KBA Support Request" = RIMD,
        tabledata "KBA Assistant Setup" = RIMD,
        table "KBA Assistant Topic" = X,
        table "KBA AI Setup" = X,
        table "KBA AI Usage Log" = X,
        table "KBA Support Request" = X,
        table "KBA Assistant Setup" = X,
        codeunit "KBA Assistant Mgt" = X,
        codeunit "KBA Assistant Knowledge" = X,
        codeunit "KBA Topic Transfer" = X,
        codeunit "KBA AI Mgt" = X,
        codeunit "KBA AI Azure OpenAI" = X,
        codeunit "KBA AI Anthropic" = X,
        codeunit "KBA AI None" = X,
        codeunit "KBA AI Secret" = X,
        codeunit "KBA Support Request Mgt" = X,
        page "KBA Business Assistant" = X,
        page "KBA Assistant FactBox" = X,
        page "KBA Assistant Topics" = X,
        page "KBA AI Setup" = X,
        page "KBA AI Usage Log" = X,
        page "KBA Support Requests" = X,
        page "KBA AI Key Dialog" = X,
        page "KBA Assistant Setup" = X;
}

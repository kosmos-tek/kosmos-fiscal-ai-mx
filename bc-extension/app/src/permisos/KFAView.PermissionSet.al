/// <summary>Consulta: ver estados de cuenta, conciliaciones, aprobaciones y bitácora. No cambia nada.</summary>
permissionset 50500 "KFA VIEW"
{
    Caption = 'KOSMOS Fiscal AI - consulta';
    Assignable = true;
    Permissions =
        tabledata "KFA Setup" = R,
        tabledata "KFA Mexican Bank" = R,
        tabledata "KFA Concept Rule" = R,
        tabledata "KFA Approval Level" = R,
        tabledata "KFA Approval Entry" = R,
        tabledata "KFA Statement Import" = R,
        tabledata "KFA Statement Line" = R,
        tabledata "KFA Audit Entry" = R,
        tabledata "KFA Expected Movement" = R,
        tabledata "KFA Bank Change Request" = R,
        tabledata "KFA Sensitive Access" = R,
        table "KFA Setup" = X,
        table "KFA Mexican Bank" = X,
        table "KFA Concept Rule" = X,
        table "KFA Approval Level" = X,
        table "KFA Approval Entry" = X,
        table "KFA Statement Import" = X,
        table "KFA Statement Line" = X,
        table "KFA Audit Entry" = X,
        table "KFA Expected Movement" = X,
        table "KFA Bank Change Request" = X,
        table "KFA Sensitive Access" = X,
        page "KFA Setup" = X,
        page "KFA Mexican Banks" = X,
        page "KFA Concept Rules" = X,
        page "KFA Approval Levels" = X,
        page "KFA Approval Entries" = X,
        page "KFA Statement Imports" = X,
        page "KFA Statement Import" = X,
        page "KFA Statement Lines Part" = X,
        page "KFA Review Queue" = X,
        page "KFA Audit Log" = X,
        page "KFA Expected Movements" = X,
        page "KFA Bank Change Requests" = X,
        codeunit "KFA Audit" = X,
        codeunit "KFA Json" = X,
        codeunit "KFA Statement Mgt" = X;
}

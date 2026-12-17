/// <summary>
/// Recoge lo que llegó a facturas@. La empresa reenvía su correo a la dirección que le da el servicio KOSMOS; el servicio
/// guarda los adjuntos cifrados y Business Central los jala cada 10 minutos desde la cola de proyectos (OnRun). Cada
/// archivo se guarda en el buzón único, se confirma al servicio (que lo borra) y se procesa por separado: si uno falla,
/// queda «Necesita tu atención» con el error y los demás siguen.
/// </summary>
codeunit 50534 "KFA Mailbox Pull"
{
    Permissions = tabledata "KFA Mailbox Item" = rimd,
                  tabledata "KFA Setup" = rm,
                  tabledata "Job Queue Entry" = rim;

    trigger OnRun()
    begin
        Pull();
    end;

    var
        MailSourceTok: Label 'Correo (servicio KOSMOS)';
        ProcessErrorTok: Label 'No se pudo procesar: %1 Pulsa «Procesar de nuevo».', Comment = '%1 = error';
        JobDescriptionLbl: Label 'KOSMOS Fiscal AI: recoger lo que llegó a facturas@';
        AddressMsg: Label 'Reenvía el correo facturas@ de la empresa a:\\%1\\Crea una regla de reenvío en Outlook o Gmail. Business Central revisa cada 10 minutos; lo que llegue aparece en el Buzón único.', Comment = '%1 = dirección';
        PulledMsg: Label 'Se recibieron %1 archivos. Revisa el Buzón único.', Comment = '%1 = cuántos';
        NothingMsg: Label 'No ha llegado nada nuevo a facturas@.';
        NoAddressErr: Label 'Todavía no hay dirección para reenviar facturas@. Pulsa «Dirección para reenviar» en el Buzón único o en Configuración de KOSMOS Fiscal AI.';
        MaxFilesPerRound: Integer;

    /// <summary>Jala lo pendiente en tandas de hasta 25 archivos. Devuelve cuántos archivos nuevos se guardaron.</summary>
    procedure Pull(): Integer
    var
        Setup: Record "KFA Setup";
        ServiceClient: Codeunit "KFA Service Client";
        Json: Codeunit "KFA Json";
        Response: JsonObject;
        Files: JsonArray;
        Ids: JsonArray;
        Stored: Integer;
        Rounds: Integer;
        More: Boolean;
    begin
        Setup.GetRecordOnce();
        if Setup."Mailbox Address" = '' then
            exit(0);
        MaxFilesPerRound := 25;
        repeat
            Clear(Files);
            Clear(Ids);
            Response := ServiceClient.MailboxPending(CompanyKey(), MaxFilesPerRound);
            if Json.GetArray(Response, 'archivos', Files) then
                Stored += StoreFiles(Files, Ids);
            if Ids.Count() > 0 then
                ServiceClient.MailboxConfirm(CompanyKey(), Ids);
            More := Json.GetBoolean(Response, 'quedan');
            Rounds += 1;
        until (not More) or (Ids.Count() = 0) or (Rounds >= 10);
        exit(Stored);
    end;

    /// <summary>Para «Revisar el correo ahora»: jala y dice cuántos llegaron.</summary>
    procedure PullNow()
    var
        Setup: Record "KFA Setup";
        Stored: Integer;
    begin
        Setup.GetRecordOnce();
        if Setup."Mailbox Address" = '' then
            Error(NoAddressErr);
        Stored := Pull();
        if Stored = 0 then
            Message(NothingMsg)
        else
            Message(PulledMsg, Stored);
    end;

    /// <summary>
    /// Guarda en el buzón único los archivos que entregó el servicio (lo ya guardado no se repite), confirma con Commit y
    /// procesa cada uno por separado. Devuelve cuántos son nuevos; en Ids quedan todos los que se pueden confirmar.
    /// </summary>
    procedure StoreFiles(Files: JsonArray; var Ids: JsonArray): Integer
    var
        Json: Codeunit "KFA Json";
        FileToken: JsonToken;
        NewEntries: List of [Integer];
        EntryNo: Integer;
        Id: Text;
    begin
        foreach FileToken in Files do
            if FileToken.IsObject() then begin
                Id := Json.GetText(FileToken.AsObject(), 'id');
                EntryNo := StoreFile(FileToken.AsObject());
                if EntryNo > 0 then
                    NewEntries.Add(EntryNo);
                if Id <> '' then
                    Ids.Add(Id);
            end;
        Commit();
        foreach EntryNo in NewEntries do
            ProcessIsolated(EntryNo);
        exit(NewEntries.Count());
    end;

    local procedure StoreFile(FileObject: JsonObject): Integer
    var
        MailboxItem: Record "KFA Mailbox Item";
        Base64Convert: Codeunit "Base64 Convert";
        Json: Codeunit "KFA Json";
        OutStr: OutStream;
        MessageId: Text;
        FileName: Text;
        Received: DateTime;
    begin
        MessageId := Json.GetText(FileObject, 'idMensaje');
        FileName := Json.GetText(FileObject, 'nombre');
        if FileName = '' then
            exit(0);
        MailboxItem.SetRange("Message ID", CopyStr(MessageId, 1, MaxStrLen(MailboxItem."Message ID")));
        MailboxItem.SetRange("File Name", CopyStr(FileName, 1, MaxStrLen(MailboxItem."File Name")));
        if not MailboxItem.IsEmpty() then
            exit(0);
        MailboxItem.Reset();
        MailboxItem.Init();
        if not Evaluate(Received, Json.GetText(FileObject, 'recibido'), 9) then
            Received := CurrentDateTime();
        MailboxItem."Received At" := Received;
        MailboxItem.Source := CopyStr(MailSourceTok, 1, MaxStrLen(MailboxItem.Source));
        MailboxItem.Sender := CopyStr(Json.GetText(FileObject, 'de'), 1, MaxStrLen(MailboxItem.Sender));
        MailboxItem.Subject := CopyStr(Json.GetText(FileObject, 'asunto'), 1, MaxStrLen(MailboxItem.Subject));
        MailboxItem."Message ID" := CopyStr(MessageId, 1, MaxStrLen(MailboxItem."Message ID"));
        MailboxItem."File Name" := CopyStr(FileName, 1, MaxStrLen(MailboxItem."File Name"));
        MailboxItem.Content.CreateOutStream(OutStr);
        Base64Convert.FromBase64(Json.GetText(FileObject, 'contenidoBase64'), OutStr);
        MailboxItem.Insert(true);
        exit(MailboxItem."Entry No.");
    end;

    local procedure ProcessIsolated(EntryNo: Integer)
    var
        MailboxItem: Record "KFA Mailbox Item";
        ErrorText: Text;
    begin
        if not MailboxItem.Get(EntryNo) then
            exit;
        Commit();
        ClearLastError();
        if Codeunit.Run(Codeunit::"KFA Mailbox Process", MailboxItem) then
            exit;
        ErrorText := GetLastErrorText();
        if not MailboxItem.Get(EntryNo) then
            exit;
        MailboxItem.Status := MailboxItem.Status::"Needs Attention";
        MailboxItem.Note := CopyStr(StrSubstNo(ProcessErrorTok, ErrorText), 1, MaxStrLen(MailboxItem.Note));
        MailboxItem.Modify();
        Commit();
    end;

    /// <summary>Pide (o recuerda) la dirección para reenviar facturas@ y programa la revisión cada 10 minutos.</summary>
    procedure GetAddress(): Text
    var
        Setup: Record "KFA Setup";
        ServiceClient: Codeunit "KFA Service Client";
        Address: Text;
    begin
        Address := ServiceClient.MailboxAddress(CompanyKey());
        Setup.GetRecordOnce();
        Setup."Mailbox Address" := CopyStr(Address, 1, MaxStrLen(Setup."Mailbox Address"));
        Setup.Modify();
        EnsureJob();
        exit(Address);
    end;

    procedure ShowAddress()
    begin
        Message(AddressMsg, GetAddress());
    end;

    /// <summary>La empresa ante el servicio: su Id (no cambia si se renombra).</summary>
    local procedure CompanyKey(): Text
    var
        Company: Record Company;
    begin
        Company.Get(CompanyName());
        exit(LowerCase(DelChr(Format(Company.Id), '=', '{}')));
    end;

    local procedure EnsureJob()
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        if GetExecutionContext() <> ExecutionContext::Normal then
            exit;
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"KFA Mailbox Pull");
        if not JobQueueEntry.IsEmpty() then
            exit;
        JobQueueEntry.Init();
        JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Codeunit;
        JobQueueEntry."Object ID to Run" := Codeunit::"KFA Mailbox Pull";
        JobQueueEntry.Description := JobDescriptionLbl;
        JobQueueEntry."Recurring Job" := true;
        JobQueueEntry."No. of Minutes between Runs" := 10;
        JobQueueEntry."Run on Mondays" := true;
        JobQueueEntry."Run on Tuesdays" := true;
        JobQueueEntry."Run on Wednesdays" := true;
        JobQueueEntry."Run on Thursdays" := true;
        JobQueueEntry."Run on Fridays" := true;
        JobQueueEntry."Run on Saturdays" := true;
        JobQueueEntry."Run on Sundays" := true;
        Codeunit.Run(Codeunit::"Job Queue - Enqueue", JobQueueEntry);
    end;
}

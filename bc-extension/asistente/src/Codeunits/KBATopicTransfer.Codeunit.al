codeunit 95002 "KBA Topic Transfer"
{
    // TEMPLATE OF THE TOPICS OF THE BUSINESS ASSISTANT (Excel, from Kosmos Nomina v5.47). Export the topics (or the empty template with examples and instructions), add frequent
    // errors and support questions in the same columns, and import them back. Same template as plantillas/Business_Assistant_Temas_Plantilla.xlsx.
    //   Sheet «Temas», row 1 = column names (the order does not matter, the names do):
    //   CODIGO | TITULO | CATEGORIA | PALABRAS_CLAVE | RESPUESTA | PASOS | PAGINA_ID | REPORTE_ID | EDICION | TEMAS_RELACIONADOS | ACTIVO
    //   PALABRAS_CLAVE separated by commas; PASOS separated by | ; CATEGORIA by its name (Cómo hacer, Dónde está, Explicar, Reporte,
    //   Proceso, Configuración, Seguridad, Inteligencia, Error frecuente, Pregunta de soporte) or its number 0-9; ACTIVO Sí / No.
    // Imported topics are Custom: the topics of the module (KBA Assistant Knowledge.EnsureTopics, written again in each new version)
    // never overwrite them. A topic of the module imported with changes becomes Custom too.
    Permissions = tabledata "KBA Assistant Topic" = rimd;

    var
        SheetTxt: Label 'Temas', Locked = true;
        HelpSheetTxt: Label 'Instrucciones', Locked = true;
        FileTxt: Label 'Business_Assistant_Temas', Locked = true;
        TemplateFileTxt: Label 'Business_Assistant_Temas_Plantilla', Locked = true;
        UploadTitleTxt: Label 'Import assistant topics (Excel)';
        ExcelFilterTxt: Label 'Excel (*.xlsx)|*.xlsx', Locked = true;
        NoCodeColumnErr: Label 'The sheet %1 has no column CODIGO in row 1: use the template of the assistant topics.', Comment = '%1 = sheet';
        ResultMsg: Label 'Assistant topics imported: %1 new, %2 updated, %3 skipped.%4', Comment = '%1 = new, %2 = updated, %3 = skipped, %4 = problems';
        RowProblemTxt: Label 'Row %1: %2', Comment = '%1 = row, %2 = problem';
        NoTitleTxt: Label 'without CODIGO or TITULO';
        NoAnswerTxt: Label 'without RESPUESTA';

    procedure ExportTopics(TemplateOnly: Boolean)
    var
        Topic: Record "KBA Assistant Topic";
        TempExcelBuf: Record "Excel Buffer" temporary;
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        FileName: Text;
        DownloadName: Text;
    begin
        AddHeaderRow(TempExcelBuf);
        if TemplateOnly then begin
            AddRow(TempExcelBuf, 'ERR-PERIODO-CERRADO', 'Error: la fecha de registro no está dentro del rango permitido', 'Error frecuente',
                'fecha de registro,rango permitido,periodo cerrado,posting date,not within your range,no deja registrar',
                'Business Central no deja registrar fuera de las fechas permitidas de la configuración de contabilidad o del usuario. Pide que abran el periodo o cambia la fecha del documento.',
                'Abre Configuración de contabilidad|Revisa Permitir registro desde y hasta|Si es por usuario: Configuración de usuarios|Registra de nuevo', 118, 0, '', 'PERIOD-CLOSE', true);
            AddRow(TempExcelBuf, 'SOP-TIPO-CAMBIO', '¿Por qué el documento en dólares no tiene tipo de cambio?', 'Pregunta de soporte',
                'tipo de cambio,no hay tipo de cambio,dolares,moneda extranjera,exchange rate missing',
                'El documento toma el tipo de cambio de la moneda en la fecha del documento. Si no hay tipo capturado para esa fecha o una anterior, falta cargarlo.',
                'Abre Monedas|Elige la moneda > Tipos de cambio|Captura el tipo de la fecha|Vuelve a validar la fecha del documento', 5, 0, '', 'FX-RATES', true);
            FileName := TemplateFileTxt;
        end else begin
            Topic.SetCurrentKey("Code");
            if Topic.FindSet() then
                repeat
                    AddRow(TempExcelBuf, Topic."Code", Topic.Title, CategoryName(Topic.Category), Topic.Keywords, Topic.Answer, Topic.Steps,
                        Topic."Page ID", Topic."Report ID", Topic."Required Edition", Topic."Related Topics", Topic.Active);
                until Topic.Next() = 0;
            FileName := FileTxt;
        end;
        TempExcelBuf.CreateNewBook(SheetTxt);
        TempExcelBuf.WriteSheet(SheetTxt, CompanyName(), UserId());
        TempExcelBuf.DeleteAll();
        AddInstructions(TempExcelBuf);
        TempExcelBuf.SelectOrAddSheet(HelpSheetTxt);
        TempExcelBuf.WriteSheet(HelpSheetTxt, CompanyName(), UserId());
        TempExcelBuf.CloseBook();
        TempExcelBuf.SetFriendlyFilename(FileName);
        TempBlob.CreateOutStream(OutStr);
        TempExcelBuf.SaveToStream(OutStr, true);
        TempBlob.CreateInStream(InStr);
        DownloadName := FileName + '.xlsx';
        DownloadFromStream(InStr, '', '', '', DownloadName);
    end;

    procedure ImportWithPrompt()
    var
        InStr: InStream;
        FileName: Text;
        Added: Integer;
        Updated: Integer;
        Skipped: Integer;
        Problems: Text;
    begin
        if not UploadIntoStream(UploadTitleTxt, '', ExcelFilterTxt, FileName, InStr) then
            exit;
        Import(InStr, Added, Updated, Skipped, Problems);
        if Problems <> '' then
            Problems := '\\' + Problems;
        Message(ResultMsg, Added, Updated, Skipped, Problems);
    end;

    procedure Import(var InStr: InStream; var Added: Integer; var Updated: Integer; var Skipped: Integer; var Problems: Text)
    var
        TempExcelBuf: Record "Excel Buffer" temporary;
        Columns: Dictionary of [Text, Integer];
        LastRow: Integer;
        RowNo: Integer;
    begin
        TempExcelBuf.OpenBookStream(InStr, SheetTxt);
        TempExcelBuf.ReadSheet();
        TempExcelBuf.SetRange("Row No.", 1);
        if TempExcelBuf.FindSet() then
            repeat
                if not Columns.ContainsKey(UpperCase(DelChr(TempExcelBuf."Cell Value as Text", '<>', ' '))) then
                    Columns.Add(UpperCase(DelChr(TempExcelBuf."Cell Value as Text", '<>', ' ')), TempExcelBuf."Column No.");
            until TempExcelBuf.Next() = 0;
        if not Columns.ContainsKey('CODIGO') then
            Error(NoCodeColumnErr, SheetTxt);
        TempExcelBuf.SetRange("Row No.");
        if TempExcelBuf.FindLast() then
            LastRow := TempExcelBuf."Row No.";
        for RowNo := 2 to LastRow do
            ImportRow(TempExcelBuf, Columns, RowNo, Added, Updated, Skipped, Problems);
    end;

    local procedure ImportRow(var TempExcelBuf: Record "Excel Buffer" temporary; Columns: Dictionary of [Text, Integer]; RowNo: Integer; var Added: Integer; var Updated: Integer; var Skipped: Integer; var Problems: Text)
    var
        Topic: Record "KBA Assistant Topic";
        TopicCode: Code[30];
        IntValue: Integer;
        IsNew: Boolean;
    begin
        TopicCode := CopyStr(UpperCase(Value(TempExcelBuf, Columns, RowNo, 'CODIGO')), 1, MaxStrLen(TopicCode));
        if (TopicCode = '') and (Value(TempExcelBuf, Columns, RowNo, 'TITULO') = '') then
            exit;   // empty row
        if (TopicCode = '') or (Value(TempExcelBuf, Columns, RowNo, 'TITULO') = '') then begin
            AddProblem(Problems, StrSubstNo(RowProblemTxt, RowNo, NoTitleTxt));
            Skipped += 1;
            exit;
        end;
        if Value(TempExcelBuf, Columns, RowNo, 'RESPUESTA') = '' then begin
            AddProblem(Problems, StrSubstNo(RowProblemTxt, RowNo, NoAnswerTxt));
            Skipped += 1;
            exit;
        end;
        IsNew := not Topic.Get(TopicCode);
        if IsNew then begin
            Topic.Init();
            Topic."Code" := TopicCode;
            Topic.Insert();
        end;
        Topic.Title := CopyStr(Value(TempExcelBuf, Columns, RowNo, 'TITULO'), 1, MaxStrLen(Topic.Title));
        Topic.Category := CategoryOf(Value(TempExcelBuf, Columns, RowNo, 'CATEGORIA'));
        Topic.Keywords := CopyStr(Value(TempExcelBuf, Columns, RowNo, 'PALABRAS_CLAVE'), 1, MaxStrLen(Topic.Keywords));
        Topic.Answer := CopyStr(Value(TempExcelBuf, Columns, RowNo, 'RESPUESTA'), 1, MaxStrLen(Topic.Answer));
        Topic.Steps := CopyStr(Value(TempExcelBuf, Columns, RowNo, 'PASOS'), 1, MaxStrLen(Topic.Steps));
        if Evaluate(IntValue, Value(TempExcelBuf, Columns, RowNo, 'PAGINA_ID')) then
            Topic."Page ID" := IntValue
        else
            Topic."Page ID" := 0;
        if Evaluate(IntValue, Value(TempExcelBuf, Columns, RowNo, 'REPORTE_ID')) then
            Topic."Report ID" := IntValue
        else
            Topic."Report ID" := 0;
        Topic."Required Edition" := CopyStr(UpperCase(Value(TempExcelBuf, Columns, RowNo, 'EDICION')), 1, MaxStrLen(Topic."Required Edition"));
        Topic."Related Topics" := CopyStr(UpperCase(Value(TempExcelBuf, Columns, RowNo, 'TEMAS_RELACIONADOS')), 1, MaxStrLen(Topic."Related Topics"));
        Topic.Active := not (UpperCase(Value(TempExcelBuf, Columns, RowNo, 'ACTIVO')) in ['NO', 'N', 'FALSE', 'FALSO', '0']);
        Topic.Custom := true;
        Topic.Modify();
        if IsNew then
            Added += 1
        else
            Updated += 1;
    end;

    local procedure Value(var TempExcelBuf: Record "Excel Buffer" temporary; Columns: Dictionary of [Text, Integer]; RowNo: Integer; ColumnName: Text): Text
    begin
        if not Columns.ContainsKey(ColumnName) then
            exit('');
        if TempExcelBuf.Get(RowNo, Columns.Get(ColumnName)) then
            exit(DelChr(TempExcelBuf."Cell Value as Text", '<>', ' '));
        exit('');
    end;

    // Name in the template (Spanish caption), the English name or the number of the category; unknown = Support Question.
    procedure CategoryOf(Name: Text): Enum "KBA Assistant Category"
    var
        Category: Enum "KBA Assistant Category";
        Ordinal: Integer;
        Clean: Text;
    begin
        Clean := Normalize(Name);
        if Evaluate(Ordinal, Clean) then
            if Enum::"KBA Assistant Category".Ordinals().Contains(Ordinal) then
                exit(Enum::"KBA Assistant Category".FromInteger(Ordinal));
        foreach Ordinal in Enum::"KBA Assistant Category".Ordinals() do begin
            Category := Enum::"KBA Assistant Category".FromInteger(Ordinal);
            if (Clean = Normalize(CategoryName(Category))) or (Clean = Normalize(Format(Category, 0, 9))) or (Clean = Normalize(Format(Category))) then
                exit(Category);
        end;
        exit(Category::"Support Question");
    end;

    // The Spanish name of a category in the template (it does not depend on the language of the user).
    procedure CategoryName(Category: Enum "KBA Assistant Category"): Text
    begin
        case Category of
            Category::"How To":
                exit('Cómo hacer');
            Category::"Where Is":
                exit('Dónde está');
            Category::Explain:
                exit('Explicar');
            Category::Report:
                exit('Reporte');
            Category::Process:
                exit('Proceso');
            Category::Setup:
                exit('Configuración');
            Category::Security:
                exit('Seguridad');
            Category::Intelligence:
                exit('Inteligencia');
            Category::"Common Error":
                exit('Error frecuente');
            Category::"Support Question":
                exit('Pregunta de soporte');
        end;
        exit(Format(Category));
    end;

    local procedure Normalize(Name: Text): Text
    begin
        exit(DelChr(ConvertStr(LowerCase(Name), 'áéíóúü', 'aeiouu'), '=', ' _-'));
    end;

    local procedure AddHeaderRow(var TempExcelBuf: Record "Excel Buffer" temporary)
    var
        ColumnNames: Text;
        ColumnName: Text;
    begin
        TempExcelBuf.NewRow();
        ColumnNames := 'CODIGO,TITULO,CATEGORIA,PALABRAS_CLAVE,RESPUESTA,PASOS,PAGINA_ID,REPORTE_ID,EDICION,TEMAS_RELACIONADOS,ACTIVO';
        foreach ColumnName in ColumnNames.Split(',') do
            TempExcelBuf.AddColumn(ColumnName, false, '', true, false, false, '', TempExcelBuf."Cell Type"::Text);
    end;

    local procedure AddRow(var TempExcelBuf: Record "Excel Buffer" temporary; TopicCode: Text; Title: Text; Category: Text; Keywords: Text; Answer: Text; Steps: Text; PageId: Integer; ReportId: Integer; Edition: Text; Related: Text; Active: Boolean)
    begin
        TempExcelBuf.NewRow();
        TempExcelBuf.AddColumn(TopicCode, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        TempExcelBuf.AddColumn(Title, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        TempExcelBuf.AddColumn(Category, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        TempExcelBuf.AddColumn(Keywords, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        TempExcelBuf.AddColumn(Answer, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        TempExcelBuf.AddColumn(Steps, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        TempExcelBuf.AddColumn(PageId, false, '', false, false, false, '0', TempExcelBuf."Cell Type"::Number);
        TempExcelBuf.AddColumn(ReportId, false, '', false, false, false, '0', TempExcelBuf."Cell Type"::Number);
        TempExcelBuf.AddColumn(Edition, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        TempExcelBuf.AddColumn(Related, false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
        if Active then
            TempExcelBuf.AddColumn('Sí', false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text)
        else
            TempExcelBuf.AddColumn('No', false, '', false, false, false, '', TempExcelBuf."Cell Type"::Text);
    end;

    local procedure AddInstructions(var TempExcelBuf: Record "Excel Buffer" temporary)
    begin
        Line(TempExcelBuf, 'Plantilla de temas del Business Assistant', true);
        Line(TempExcelBuf, '', false);
        Line(TempExcelBuf, 'CODIGO: clave única del tema, hasta 30 caracteres, sin espacios (ej. ERR-TIMBRE-CP, SOP-ACCESO-CORRIDA). Si ya existe, se actualiza.', false);
        Line(TempExcelBuf, 'TITULO: la pregunta o el problema como lo diría el usuario (hasta 100 caracteres). Obligatorio.', false);
        Line(TempExcelBuf, 'CATEGORIA: Cómo hacer, Dónde está, Explicar, Reporte, Proceso, Configuración, Seguridad, Inteligencia, Error frecuente o Pregunta de soporte.', false);
        Line(TempExcelBuf, 'PALABRAS_CLAVE: palabras que escribe el usuario, separadas por comas; incluye el texto del error que ve el usuario. Hasta 250 caracteres.', false);
        Line(TempExcelBuf, 'RESPUESTA: la explicación corta (hasta 1,024 caracteres). Obligatoria.', false);
        Line(TempExcelBuf, 'PASOS: los pasos separados por | (barra vertical), en el orden en que se hacen. Hasta 2,048 caracteres.', false);
        Line(TempExcelBuf, 'PAGINA_ID / REPORTE_ID: número de la página o reporte que Kosmo ofrece abrir (0 = ninguno).', false);
        Line(TempExcelBuf, 'EDICION: vacío = todas; un código (ej. PREMIUM) = solo si la app anfitriona lo permite (evento OnIsTopicAvailable).', false);
        Line(TempExcelBuf, 'TEMAS_RELACIONADOS: códigos de otros temas separados por comas.', false);
        Line(TempExcelBuf, 'ACTIVO: Sí o No.', false);
        Line(TempExcelBuf, '', false);
        Line(TempExcelBuf, 'Importar: Temas del asistente > Importar temas de Excel. Los temas importados quedan como propios de la empresa: las actualizaciones del módulo no los cambian.', false);
    end;

    local procedure Line(var TempExcelBuf: Record "Excel Buffer" temporary; Text: Text; Bold: Boolean)
    begin
        TempExcelBuf.NewRow();
        TempExcelBuf.AddColumn(Text, false, '', Bold, false, false, '', TempExcelBuf."Cell Type"::Text);
    end;

    local procedure AddProblem(var Problems: Text; Problem: Text)
    begin
        if StrLen(Problems) > 900 then
            exit;
        if Problems <> '' then
            Problems += '\';
        Problems += Problem;
    end;
}

/// <summary>Lectura tolerante de JSON: si falta un campo o trae otro tipo, devuelve el valor vacío.</summary>
codeunit 50517 "KFA Json"
{
    Access = Internal;

    procedure GetText(JObject: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not JObject.Get(KeyName, Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        if Token.AsValue().IsNull() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    procedure GetDecimal(JObject: JsonObject; KeyName: Text): Decimal
    var
        Token: JsonToken;
    begin
        if not JObject.Get(KeyName, Token) then
            exit(0);
        if not Token.IsValue() then
            exit(0);
        if Token.AsValue().IsNull() then
            exit(0);
        exit(Round(Token.AsValue().AsDecimal(), 0.01));
    end;

    procedure GetInteger(JObject: JsonObject; KeyName: Text): Integer
    begin
        exit(Round(GetDecimal(JObject, KeyName), 1));
    end;

    procedure GetBoolean(JObject: JsonObject; KeyName: Text): Boolean
    var
        Token: JsonToken;
    begin
        if not JObject.Get(KeyName, Token) then
            exit(false);
        if not Token.IsValue() then
            exit(false);
        if Token.AsValue().IsNull() then
            exit(false);
        exit(Token.AsValue().AsBoolean());
    end;

    procedure GetDate(JObject: JsonObject; KeyName: Text): Date
    var
        Result: Date;
    begin
        if Evaluate(Result, GetText(JObject, KeyName), 9) then
            exit(Result);
        exit(0D);
    end;

    procedure GetArray(JObject: JsonObject; KeyName: Text; var Result: JsonArray): Boolean
    var
        Token: JsonToken;
    begin
        if not JObject.Get(KeyName, Token) then
            exit(false);
        if not Token.IsArray() then
            exit(false);
        Result := Token.AsArray();
        exit(true);
    end;

    procedure GetObject(JObject: JsonObject; KeyName: Text; var Result: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        if not JObject.Get(KeyName, Token) then
            exit(false);
        if not Token.IsObject() then
            exit(false);
        Result := Token.AsObject();
        exit(true);
    end;

    /// <summary>Mensaje de error de los servicios KOSMOS ({"error":{"mensaje"}}) o de Anthropic/Azure ({"error":{"message"}}).</summary>
    procedure ErrorMessage(Body: Text): Text
    var
        Root: JsonObject;
        ErrorObject: JsonObject;
        Message: Text;
    begin
        if not Root.ReadFrom(Body) then
            exit(CopyStr(Body, 1, 300));
        if not GetObject(Root, 'error', ErrorObject) then
            exit(CopyStr(Body, 1, 300));
        Message := GetText(ErrorObject, 'mensaje');
        if Message = '' then
            Message := GetText(ErrorObject, 'message');
        exit(Message);
    end;
}

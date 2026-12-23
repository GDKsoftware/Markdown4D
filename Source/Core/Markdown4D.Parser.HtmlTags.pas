unit Markdown4D.Parser.HtmlTags;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils;

type
  // Reads the open tag and the closing tag of the CommonMark specification.
  // By hand and not with a regular expression: the attributes of a tag would be
  // a repeated group, and the regular expression engine of the RTL needs stack
  // for every repetition of one.
  THtmlTagScanner = class
  private
    const
      NoChar = #0;
      TagOpen = '<';
      TagClose = '>';
      Slash = '/';
      EqualsSign = '=';
      SingleQuote = '''';
      DoubleQuote = '"';
      LastControlOrSpace = #$20;
    class function CharAt(const Text: string; const Index: Integer): Char; static;
    class function IsAsciiLetter(const Value: Char): Boolean; static;
    class function IsTagNameChar(const Value: Char): Boolean; static;
    class function IsAttributeNameStart(const Value: Char): Boolean; static;
    class function IsAttributeNameChar(const Value: Char): Boolean; static;
    class function IsUnquotedValueChar(const Value: Char): Boolean; static;
    class function TagNameEnd(const Text: string; const Start: Integer): Integer; static;
    class function TryScanOpenTag(const Text: string; const Start: Integer; out TagEnd: Integer): Boolean; static;
    class function TryScanClosingTag(const Text: string; const Start: Integer; out TagEnd: Integer): Boolean; static;
    class function TryScanAttribute(const Text: string; const NameStart: Integer; out AttributeEnd: Integer): Boolean; static;
    class function TryScanAttributeValue(const Text: string; const Start: Integer; out ValueEnd: Integer): Boolean; static;

  public
    class function IsWhitespace(const Value: Char): Boolean; static;
    // The index of the first character at or after Start that is not whitespace.
    class function WhitespaceEnd(const Text: string; const Start: Integer): Integer; static;
    // Whether an open tag or a closing tag starts at Start. TagEnd is then the
    // index past its closing angle bracket.
    class function TryScanTag(const Text: string; const Start: Integer; out TagEnd: Integer): Boolean; static;
  end;

implementation

{ THtmlTagScanner }

class function THtmlTagScanner.CharAt(const Text: string; const Index: Integer): Char;
begin
  const IsInside = (Index >= 1) and (Index <= Length(Text));
  if not IsInside then
  begin
    Result := NoChar;
    Exit;
  end;

  Result := Text[Index];
end;

class function THtmlTagScanner.IsAsciiLetter(const Value: Char): Boolean;
begin
  Result := CharInSet(Value, ['A'..'Z', 'a'..'z']);
end;

class function THtmlTagScanner.IsTagNameChar(const Value: Char): Boolean;
begin
  Result := CharInSet(Value, ['A'..'Z', 'a'..'z', '0'..'9', '-']);
end;

class function THtmlTagScanner.IsAttributeNameStart(const Value: Char): Boolean;
begin
  Result := CharInSet(Value, ['A'..'Z', 'a'..'z', '_', ':']);
end;

class function THtmlTagScanner.IsAttributeNameChar(const Value: Char): Boolean;
begin
  Result := CharInSet(Value, ['A'..'Z', 'a'..'z', '0'..'9', ':', '.', '_', '-']);
end;

class function THtmlTagScanner.IsUnquotedValueChar(const Value: Char): Boolean;
begin
  Result := (Value > LastControlOrSpace) and (not CharInSet(Value, ['"', '''', '=', '<', '>', '`']));
end;

class function THtmlTagScanner.IsWhitespace(const Value: Char): Boolean;
begin
  Result := CharInSet(Value, [' ', #9, #10, #11, #12, #13]);
end;

class function THtmlTagScanner.WhitespaceEnd(const Text: string; const Start: Integer): Integer;
begin
  Result := Start;

  while IsWhitespace(CharAt(Text, Result)) do
  begin
    Inc(Result);
  end;
end;

class function THtmlTagScanner.TryScanTag(const Text: string; const Start: Integer; out TagEnd: Integer): Boolean;
begin
  TagEnd := Start;

  const StartsWithBracket = (CharAt(Text, Start) = TagOpen);
  if not StartsWithBracket then
  begin
    Result := False;
    Exit;
  end;

  const IsClosingTag = (CharAt(Text, Start + 1) = Slash);
  if IsClosingTag then
    Result := TryScanClosingTag(Text, Start, TagEnd)
  else
    Result := TryScanOpenTag(Text, Start, TagEnd);
end;

// The index past the tag name that starts at Start, or Start itself when no
// name starts there.
class function THtmlTagScanner.TagNameEnd(const Text: string; const Start: Integer): Integer;
begin
  Result := Start;

  if not IsAsciiLetter(CharAt(Text, Start)) then
    Exit;

  while IsTagNameChar(CharAt(Text, Result)) do
  begin
    Inc(Result);
  end;
end;

class function THtmlTagScanner.TryScanOpenTag(const Text: string; const Start: Integer; out TagEnd: Integer): Boolean;
begin
  TagEnd := Start;
  Result := False;

  const NameStart = Start + 1;
  var Index := TagNameEnd(Text, NameStart);

  const HasName = (Index > NameStart);
  if not HasName then
    Exit;

  while True do
  begin
    const AfterWhitespace = WhitespaceEnd(Text, Index);
    const StartsAttribute = (AfterWhitespace > Index) and IsAttributeNameStart(CharAt(Text, AfterWhitespace));
    if not StartsAttribute then
    begin
      Index := AfterWhitespace;
      Break;
    end;

    if not TryScanAttribute(Text, AfterWhitespace, Index) then
      Exit;
  end;

  const IsSelfClosing = (CharAt(Text, Index) = Slash);
  if IsSelfClosing then
    Inc(Index);

  const EndsWithBracket = (CharAt(Text, Index) = TagClose);
  if not EndsWithBracket then
    Exit;

  TagEnd := Index + 1;
  Result := True;
end;

class function THtmlTagScanner.TryScanClosingTag(const Text: string; const Start: Integer; out TagEnd: Integer): Boolean;
begin
  TagEnd := Start;

  const NameStart = Start + 2;
  const NameEnd = TagNameEnd(Text, NameStart);
  const CloseIndex = WhitespaceEnd(Text, NameEnd);

  Result := (NameEnd > NameStart) and (CharAt(Text, CloseIndex) = TagClose);
  if Result then
    TagEnd := CloseIndex + 1;
end;

// A name, and a value when an equals sign follows it. An equals sign without a
// value after it makes the whole tag invalid, so that fails here.
class function THtmlTagScanner.TryScanAttribute(const Text: string; const NameStart: Integer; out AttributeEnd: Integer): Boolean;
begin
  var NameEnd := NameStart + 1;
  while IsAttributeNameChar(CharAt(Text, NameEnd)) do
  begin
    Inc(NameEnd);
  end;

  AttributeEnd := NameEnd;

  const EqualsIndex = WhitespaceEnd(Text, NameEnd);
  const HasValue = (CharAt(Text, EqualsIndex) = EqualsSign);
  if not HasValue then
  begin
    Result := True;
    Exit;
  end;

  const ValueStart = WhitespaceEnd(Text, EqualsIndex + 1);
  Result := TryScanAttributeValue(Text, ValueStart, AttributeEnd);
end;

class function THtmlTagScanner.TryScanAttributeValue(const Text: string; const Start: Integer; out ValueEnd: Integer): Boolean;
begin
  ValueEnd := Start;

  const Quote = CharAt(Text, Start);
  const IsQuoted = (Quote = SingleQuote) or (Quote = DoubleQuote);
  if IsQuoted then
  begin
    const ClosingQuote = Pos(Quote, Text, Start + 1);

    Result := (ClosingQuote > 0);
    if Result then
      ValueEnd := ClosingQuote + 1;

    Exit;
  end;

  while IsUnquotedValueChar(CharAt(Text, ValueEnd)) do
  begin
    Inc(ValueEnd);
  end;

  Result := (ValueEnd > Start);
end;

end.

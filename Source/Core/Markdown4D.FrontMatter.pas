unit Markdown4D.FrontMatter;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Ast.Interfaces;

type
  // One property of front matter: a key with a single value, or with a list.
  // The offsets count from 0 into the text of the front matter, so a host can
  // point at the line a property or value came from. A single unquoted true or
  // false, in any case, is a checkbox, as Obsidian shows it; its value stays
  // the text as written.
  TMarkdownFrontMatterProperty = record
    Key: string;
    Values: TArray<string>;
    IsList: Boolean;
    IsCheckbox: Boolean;
    IsChecked: Boolean;
    KeyOffset: Integer;
    ValueOffsets: TArray<Integer>;
  end;

  // Reads front matter as properties, the way Obsidian shows them. This is
  // not a YAML parser. It reads a small part of YAML and nothing else:
  //
  //   key: value              a plain scalar, a comment after " #" left out
  //   key: "quoted"           double quotes with \" \\ \/ \n \t \r escapes,
  //   key: 'quoted'           or single quotes with '' for a quote
  //   key: [a, "b, c"]        a list of scalars on one line
  //   key:                    a list of scalars, one "- item" per line,
  //     - item                indented or not
  //   key:                    an empty value
  //
  // Blank lines and lines that start with # are skipped. Anything else, such
  // as a nested map, a list of maps, a value over several lines, a block
  // scalar (| or >), an anchor or a tag, makes TryReadProperties answer False,
  // and a viewer then shows the text as it is.
  TMarkdownFrontMatter = class
  public
    // The front matter of a document: its first block, when that is one.
    class function TryFind(const Document: IMarkdownNode; out FrontMatter: IMarkdownFrontMatter): Boolean; static;
    class function TryReadProperties(const Yaml: string;
                                     out Properties: TArray<TMarkdownFrontMatterProperty>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Markdown4D.Defines,
  Markdown4D.Parser.FrontMatterSyntax;

type
  // A line of the front matter without its line feed, and where it starts.
  TYamlLine = record
    Text: string;
    Offset: Integer;
  end;

  // A scalar as read from the text: its value, where it starts, 1-based
  // inside the text it was read from, and whether quotes kept it a string.
  TYamlScalar = record
    Value: string;
    Start: Integer;
    IsQuoted: Boolean;
  end;

  TFrontMatterPropertyReader = class
  private
    const
      CommentMark = TFrontMatterSyntax.CommentMark;
      KeySeparator = TFrontMatterSyntax.KeySeparator;
      ListItemMark = TFrontMatterSyntax.ListItemMark;
      FlowListOpen = '[';
      FlowListClose = ']';
      FlowListSeparator = ',';
      FlowMapOpen = '{';
      DoubleQuote = '"';
      SingleQuote = '''';
      EscapeMark = '\';
      TrueText = 'true';
      FalseText = 'false';
      Blanks = [Space, Tab];
      // A plain scalar may not start with these: each opens a kind of YAML
      // this reader leaves to the raw view.
      IndicatorCharacters = [FlowListOpen, FlowListClose, FlowMapOpen, '}', '&', '*', '!', '|', '>', '%', '@', '`', ',', '?'];
    var
      FLines: TArray<TYamlLine>;
      FIndex: Integer;
      FProperties: TList<TMarkdownFrontMatterProperty>;
    class function SplitLines(const Yaml: string): TArray<TYamlLine>; static;
    class function IsSkippedLine(const Line: string): Boolean; static;
    class function StartsIndented(const Line: string): Boolean; static;
    class function FirstNonBlank(const Text: string; const From: Integer): Integer; static;
    class function IsBlankOrCommentFrom(const Text: string; const From: Integer): Boolean; static;
    class function TrySplitKey(const Line: string; out Key: string; out ValueStart: Integer): Boolean; static;
    class function IsPlainKey(const Key: string): Boolean; static;
    class function TryReadScalar(const Text: string; const From: Integer; out Scalar: TYamlScalar): Boolean; static;
    class function TryReadDoubleQuoted(const Text: string; const From: Integer;
                                       out Value: string; out Finish: Integer): Boolean; static;
    class function TryUnescape(const Escaped: Char; out Value: Char): Boolean; static;
    class function TryReadSingleQuoted(const Text: string; const From: Integer;
                                       out Value: string; out Finish: Integer): Boolean; static;
    class function TryReadPlain(const Text: string; const From: Integer; out Value: string): Boolean; static;
    class function PlainEnd(const Text: string; const From: Integer): Integer; static;
    class function TryReadFlowList(const Text: string; const From: Integer;
                                   out Items: TArray<TYamlScalar>): Boolean; static;
    class function TryReadFlowItem(const Text: string; const From: Integer;
                                   out Item: TYamlScalar; out Finish: Integer): Boolean; static;
    class function TryMatchListItem(const Line: string; out ItemStart: Integer): Boolean; static;
    function TryReadProperty(const Line: TYamlLine): Boolean;
    function TryReadValue(const Line: TYamlLine; const ValueStart: Integer;
                          out Entry: TMarkdownFrontMatterProperty): Boolean;
    function TryReadBlockList(out Entry: TMarkdownFrontMatterProperty): Boolean;
    function NextListItemIndex: Integer;
    class function WithValue(const Entry: TMarkdownFrontMatterProperty; const Value: string;
                             const Offset: Integer): TMarkdownFrontMatterProperty; static;
    class function WithCheckbox(const Entry: TMarkdownFrontMatterProperty;
                                const Scalar: TYamlScalar): TMarkdownFrontMatterProperty; static;

  public
    constructor Create(const Yaml: string);
    destructor Destroy; override;
    function TryRead(out Properties: TArray<TMarkdownFrontMatterProperty>): Boolean;
  end;

class function TMarkdownFrontMatter.TryFind(const Document: IMarkdownNode;
                                            out FrontMatter: IMarkdownFrontMatter): Boolean;
begin
  FrontMatter := nil;

  const HasBlocks = ((Document <> nil) and (Document.ChildCount > 0));
  Result := (HasBlocks and Supports(Document.Children[0], IMarkdownFrontMatter, FrontMatter));
end;

class function TMarkdownFrontMatter.TryReadProperties(const Yaml: string;
                                                      out Properties: TArray<TMarkdownFrontMatterProperty>): Boolean;
begin
  const Reader = TFrontMatterPropertyReader.Create(Yaml);
  try
    Result := Reader.TryRead(Properties);
  finally
    Reader.Free;
  end;
end;

constructor TFrontMatterPropertyReader.Create(const Yaml: string);
begin
  inherited Create;

  FLines := SplitLines(Yaml);
  FProperties := TList<TMarkdownFrontMatterProperty>.Create;
end;

destructor TFrontMatterPropertyReader.Destroy;
begin
  FProperties.Free;

  inherited Destroy;
end;

class function TFrontMatterPropertyReader.SplitLines(const Yaml: string): TArray<TYamlLine>;
begin
  Result := [];

  var LineStart := 1;
  while LineStart <= Length(Yaml) do
  begin
    var LineEnd := Pos(LineFeed, Yaml, LineStart);
    if LineEnd = 0 then
      LineEnd := Length(Yaml) + 1;

    var Line: TYamlLine;
    Line.Text := Copy(Yaml, LineStart, LineEnd - LineStart);
    Line.Offset := LineStart - 1;
    Result := Result + [Line];

    LineStart := LineEnd + 1;
  end;
end;

function TFrontMatterPropertyReader.TryRead(out Properties: TArray<TMarkdownFrontMatterProperty>): Boolean;
begin
  Properties := [];
  FIndex := 0;

  while FIndex < Length(FLines) do
  begin
    const Line = FLines[FIndex];
    Inc(FIndex);

    if IsSkippedLine(Line.Text) then
      Continue;

    if not TryReadProperty(Line) then
    begin
      Result := False;
      Exit;
    end;
  end;

  Properties := FProperties.ToArray;
  Result := True;
end;

class function TFrontMatterPropertyReader.IsSkippedLine(const Line: string): Boolean;
begin
  Result := IsBlankOrCommentFrom(Line, 1);
end;

// A property starts at the left margin; an indented line here continues a
// value or a map this reader does not take.
function TFrontMatterPropertyReader.TryReadProperty(const Line: TYamlLine): Boolean;
begin
  Result := False;

  if StartsIndented(Line.Text) then
    Exit;

  var Key: string;
  var ValueStart: Integer;
  if not TrySplitKey(Line.Text, Key, ValueStart) then
    Exit;

  var Entry: TMarkdownFrontMatterProperty;
  if not TryReadValue(Line, ValueStart, Entry) then
    Exit;

  Entry.Key := Key;
  Entry.KeyOffset := Line.Offset;
  FProperties.Add(Entry);
  Result := True;
end;

class function TFrontMatterPropertyReader.StartsIndented(const Line: string): Boolean;
begin
  Result := ((Line <> '') and CharInSet(Line[1], Blanks));
end;

// The key ends at the first colon that a blank or the end of the line
// follows; a colon inside a word, as in a time or an address, belongs to it.
class function TFrontMatterPropertyReader.TrySplitKey(const Line: string; out Key: string;
                                                      out ValueStart: Integer): Boolean;
begin
  Key := '';
  ValueStart := 0;

  const Separator = TFrontMatterSyntax.KeySeparatorIndex(Line);
  Result := (Separator > 0);
  if not Result then
    Exit;

  Key := Copy(Line, 1, Separator - 1).TrimRight;
  ValueStart := Separator + 1;
  Result := IsPlainKey(Key);
end;

class function TFrontMatterPropertyReader.IsPlainKey(const Key: string): Boolean;
begin
  if Key = '' then
  begin
    Result := False;
    Exit;
  end;

  const First = Key[1];
  const OpensOtherSyntax = (CharInSet(First, IndicatorCharacters) or
                            CharInSet(First, [DoubleQuote, SingleQuote, CommentMark, ListItemMark]));
  Result := not OpensOtherSyntax;
end;

function TFrontMatterPropertyReader.TryReadValue(const Line: TYamlLine; const ValueStart: Integer;
                                                 out Entry: TMarkdownFrontMatterProperty): Boolean;
begin
  Entry := Default(TMarkdownFrontMatterProperty);

  const Text = Line.Text;
  const First = FirstNonBlank(Text, ValueStart);

  if IsBlankOrCommentFrom(Text, First) then
  begin
    Result := TryReadBlockList(Entry);
    Exit;
  end;

  if Text[First] = FlowListOpen then
  begin
    var Items: TArray<TYamlScalar>;
    Result := TryReadFlowList(Text, First, Items);
    if not Result then
      Exit;

    Entry.IsList := True;
    SetLength(Entry.Values, Length(Items));
    SetLength(Entry.ValueOffsets, Length(Items));
    for var Index := 0 to High(Items) do
    begin
      Entry.Values[Index] := Items[Index].Value;
      Entry.ValueOffsets[Index] := Line.Offset + Items[Index].Start - 1;
    end;
    Exit;
  end;

  var Scalar: TYamlScalar;
  Result := TryReadScalar(Text, First, Scalar);
  if not Result then
    Exit;

  Entry := WithValue(Entry, Scalar.Value, Line.Offset + Scalar.Start - 1);
  Entry := WithCheckbox(Entry, Scalar);
end;

// A key without a value holds the "- item" lines under it, or nothing at all
// when the next property follows straight away.
function TFrontMatterPropertyReader.TryReadBlockList(out Entry: TMarkdownFrontMatterProperty): Boolean;
begin
  Entry := Default(TMarkdownFrontMatterProperty);
  var ItemIndex := NextListItemIndex;

  const HasItems = (ItemIndex >= 0);
  if not HasItems then
  begin
    const KeyLine = FLines[FIndex - 1];
    Entry := WithValue(Entry, '', KeyLine.Offset + Length(KeyLine.Text));
    Result := True;
    Exit;
  end;

  Entry.IsList := True;

  // Collected in lists: adding to an array one value at a time copies it for
  // every item.
  const Values = TList<string>.Create;
  const Offsets = TList<Integer>.Create;
  try
    while ItemIndex >= 0 do
    begin
      const Line = FLines[ItemIndex];

      var ItemStart: Integer;
      TryMatchListItem(Line.Text, ItemStart);

      const First = FirstNonBlank(Line.Text, ItemStart);
      const IsNested = ((First <= Length(Line.Text)) and CharInSet(Line.Text[First], [FlowListOpen, ListItemMark]));
      if IsNested then
      begin
        Result := False;
        Exit;
      end;

      var Scalar: TYamlScalar;
      if IsBlankOrCommentFrom(Line.Text, First) then
      begin
        Scalar := Default(TYamlScalar);
        Scalar.Start := First;
      end
      else if not TryReadScalar(Line.Text, First, Scalar) then
      begin
        Result := False;
        Exit;
      end;

      Values.Add(Scalar.Value);
      Offsets.Add(Line.Offset + Scalar.Start - 1);
      FIndex := ItemIndex + 1;
      ItemIndex := NextListItemIndex;
    end;

    Entry.Values := Values.ToArray;
    Entry.ValueOffsets := Offsets.ToArray;
  finally
    Offsets.Free;
    Values.Free;
  end;

  Result := True;
end;

// The index of the next "- item" line, past blank lines and comments; -1 when
// the next line that says something is not one.
function TFrontMatterPropertyReader.NextListItemIndex: Integer;
begin
  for var Index := FIndex to High(FLines) do
  begin
    const Text = FLines[Index].Text;
    if IsSkippedLine(Text) then
      Continue;

    var ItemStart: Integer;
    if TryMatchListItem(Text, ItemStart) then
      Result := Index
    else
      Result := -1;
    Exit;
  end;

  Result := -1;
end;

class function TFrontMatterPropertyReader.TryMatchListItem(const Line: string; out ItemStart: Integer): Boolean;
begin
  const Mark = FirstNonBlank(Line, 1);
  ItemStart := Mark + 1;

  const IsMark = ((Mark <= Length(Line)) and (Line[Mark] = ListItemMark));
  Result := (IsMark and ((Mark = Length(Line)) or CharInSet(Line[Mark + 1], Blanks)));
end;

class function TFrontMatterPropertyReader.WithValue(const Entry: TMarkdownFrontMatterProperty; const Value: string;
                                                    const Offset: Integer): TMarkdownFrontMatterProperty;
begin
  Result := Entry;
  Result.Values := Entry.Values + [Value];
  Result.ValueOffsets := Entry.ValueOffsets + [Offset];
end;

// YAML reads an unquoted true or false as a boolean, and Obsidian shows one as
// a checkbox; in quotes it is text.
class function TFrontMatterPropertyReader.WithCheckbox(const Entry: TMarkdownFrontMatterProperty;
                                                       const Scalar: TYamlScalar): TMarkdownFrontMatterProperty;
begin
  Result := Entry;

  const IsTrue = SameText(Scalar.Value, TrueText);
  const IsFalse = SameText(Scalar.Value, FalseText);
  Result.IsCheckbox := ((IsTrue or IsFalse) and not Scalar.IsQuoted);
  Result.IsChecked := (Result.IsCheckbox and IsTrue);
end;

class function TFrontMatterPropertyReader.TryReadScalar(const Text: string; const From: Integer;
                                                        out Scalar: TYamlScalar): Boolean;
begin
  Scalar.Value := '';
  Scalar.Start := From;
  Scalar.IsQuoted := CharInSet(Text[From], [DoubleQuote, SingleQuote]);

  var Finish: Integer;
  case Text[From] of
    DoubleQuote:
      Result := (TryReadDoubleQuoted(Text, From, Scalar.Value, Finish) and IsBlankOrCommentFrom(Text, Finish));
    SingleQuote:
      Result := (TryReadSingleQuoted(Text, From, Scalar.Value, Finish) and IsBlankOrCommentFrom(Text, Finish));
  else
    Result := TryReadPlain(Text, From, Scalar.Value);
  end;
end;

// Finish is the index after the closing quote.
class function TFrontMatterPropertyReader.TryReadDoubleQuoted(const Text: string; const From: Integer;
                                                              out Value: string; out Finish: Integer): Boolean;
begin
  Value := '';
  Finish := 0;

  var Index := From + 1;
  while Index <= Length(Text) do
  begin
    const Current = Text[Index];

    if Current = DoubleQuote then
    begin
      Finish := Index + 1;
      Result := True;
      Exit;
    end;

    if Current = EscapeMark then
    begin
      var Unescaped: Char;
      const HasEscaped = (Index < Length(Text));
      if not (HasEscaped and TryUnescape(Text[Index + 1], Unescaped)) then
        Break;

      Value := Value + Unescaped;
      Inc(Index, 2);
      Continue;
    end;

    Value := Value + Current;
    Inc(Index);
  end;

  Result := False;
end;

class function TFrontMatterPropertyReader.TryUnescape(const Escaped: Char; out Value: Char): Boolean;
begin
  Result := True;

  case Escaped of
    'n'           : Value := LineFeed;
    't'           : Value := Tab;
    'r'           : Value := CarriageReturn;
    '"', '\', '/' : Value := Escaped;
  else
    Value := #0;
    Result := False;
  end;
end;

class function TFrontMatterPropertyReader.TryReadSingleQuoted(const Text: string; const From: Integer;
                                                              out Value: string; out Finish: Integer): Boolean;
begin
  Value := '';
  Finish := 0;

  var Index := From + 1;
  while Index <= Length(Text) do
  begin
    const Current = Text[Index];
    const IsEscapedQuote = ((Current = SingleQuote) and (Index < Length(Text)) and (Text[Index + 1] = SingleQuote));

    if IsEscapedQuote then
    begin
      Value := Value + SingleQuote;
      Inc(Index, 2);
      Continue;
    end;

    if Current = SingleQuote then
    begin
      Finish := Index + 1;
      Result := True;
      Exit;
    end;

    Value := Value + Current;
    Inc(Index);
  end;

  Result := False;
end;

// A plain scalar runs to the end of the line or to a comment. One that holds
// ": " is a map in YAML, and one that starts with an indicator is some other
// construct, so both are left to the raw view.
class function TFrontMatterPropertyReader.TryReadPlain(const Text: string; const From: Integer;
                                                       out Value: string): Boolean;
begin
  const Finish = PlainEnd(Text, From);
  Value := Copy(Text, From, Finish - From).TrimRight;

  const StartsWithIndicator = CharInSet(Text[From], IndicatorCharacters);
  const StartsNestedList = ((Text[From] = ListItemMark) and ((From = Length(Text)) or CharInSet(Text[From + 1], Blanks)));
  const HoldsMap = (Value.Contains(KeySeparator + Space) or Value.Contains(KeySeparator + Tab) or
                    Value.EndsWith(KeySeparator));
  Result := not (StartsWithIndicator or StartsNestedList or HoldsMap);
end;

// Where a plain scalar stops: at a # after a blank, which starts a comment.
class function TFrontMatterPropertyReader.PlainEnd(const Text: string; const From: Integer): Integer;
begin
  for var Index := From + 1 to Length(Text) do
  begin
    const StartsComment = ((Text[Index] = CommentMark) and CharInSet(Text[Index - 1], Blanks));
    if StartsComment then
    begin
      Result := Index;
      Exit;
    end;
  end;

  Result := Length(Text) + 1;
end;

// [a, "b, c", 'd'] on one line. A nested list or map, or a list that goes on
// past the end of the line, is not read.
class function TFrontMatterPropertyReader.TryReadFlowList(const Text: string; const From: Integer;
                                                          out Items: TArray<TYamlScalar>): Boolean;
begin
  Items := [];

  var Index := FirstNonBlank(Text, From + 1);
  const IsEmpty = ((Index <= Length(Text)) and (Text[Index] = FlowListClose));
  if IsEmpty then
  begin
    Result := IsBlankOrCommentFrom(Text, Index + 1);
    Exit;
  end;

  const Collected = TList<TYamlScalar>.Create;
  try
    while Index <= Length(Text) do
    begin
      var Item: TYamlScalar;
      var Finish: Integer;
      if not TryReadFlowItem(Text, Index, Item, Finish) then
        Break;

      Collected.Add(Item);

      Index := FirstNonBlank(Text, Finish);
      if Index > Length(Text) then
        Break;

      if Text[Index] = FlowListClose then
      begin
        Result := IsBlankOrCommentFrom(Text, Index + 1);
        Exit;
      end;

      if Text[Index] <> FlowListSeparator then
        Break;

      Index := FirstNonBlank(Text, Index + 1);
      const EndsWithSeparator = ((Index <= Length(Text)) and (Text[Index] = FlowListClose));
      if EndsWithSeparator then
      begin
        Result := IsBlankOrCommentFrom(Text, Index + 1);
        Exit;
      end;
    end;

    Result := False;
  finally
    Items := Collected.ToArray;
    Collected.Free;
  end;
end;

// Finish is the index after the item: after its closing quote, or where the
// separator or the closing bracket after it stands.
class function TFrontMatterPropertyReader.TryReadFlowItem(const Text: string; const From: Integer;
                                                          out Item: TYamlScalar; out Finish: Integer): Boolean;
begin
  Item.Value := '';
  Item.Start := From;
  Item.IsQuoted := CharInSet(Text[From], [DoubleQuote, SingleQuote]);
  Finish := From;

  case Text[From] of
    DoubleQuote:
      Result := TryReadDoubleQuoted(Text, From, Item.Value, Finish);
    SingleQuote:
      Result := TryReadSingleQuoted(Text, From, Item.Value, Finish);
    FlowListOpen, FlowMapOpen, FlowListSeparator, FlowListClose:
      Result := False;
  else
    begin
      while (Finish <= Length(Text)) and not CharInSet(Text[Finish], [FlowListSeparator, FlowListClose]) do
      begin
        Inc(Finish);
      end;

      Item.Value := Copy(Text, From, Finish - From).TrimRight;
      Result := not CharInSet(Text[From], IndicatorCharacters);
    end;
  end;
end;

class function TFrontMatterPropertyReader.FirstNonBlank(const Text: string; const From: Integer): Integer;
begin
  Result := From;

  while (Result <= Length(Text)) and CharInSet(Text[Result], Blanks) do
  begin
    Inc(Result);
  end;
end;

class function TFrontMatterPropertyReader.IsBlankOrCommentFrom(const Text: string; const From: Integer): Boolean;
begin
  const First = FirstNonBlank(Text, From);
  Result := ((First > Length(Text)) or (Text[First] = CommentMark));
end;

end.

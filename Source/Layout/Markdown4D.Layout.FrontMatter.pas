unit Markdown4D.Layout.FrontMatter;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.Generics.Collections,
  Markdown4D.Ast.Interfaces,
  Markdown4D.FrontMatter,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Theme;

type
  // Lays front matter out as a block of properties, the way Obsidian shows
  // them: a row per property with the key on the left in the colour of quoted
  // text and the value on the right, each item of a list on a chip of its own.
  // Every key and value is a text run, so it selects and copies like any text:
  // a Tab between a key and its value and between the items of a list, a line
  // break between rows. A true or false shows as a checkbox, which copies as
  // the value it stands for.
  TFrontMatterLayout = class
  private
    const
      // The key column takes the width of the widest key, but never more than
      // this share of the block, so a long key wraps rather than squeezing the
      // values.
      MaxKeyColumnShare = 0.35;
      BorderWidth = 1.0;
    var
      FTheme: TMarkdownTheme;
      FMeasurer: ITextMeasurer;
      FItems: TList<IDisplayItem>;
      FNode: IMarkdownNode;
      FLeft: Single;
      FWidth: Single;
      FKeyColumnWidth: Single;
      FCursorX: Single;
      FCursorY: Single;
      FPendingJoin: TDisplayTextJoin;
    function KeyColumnWidth(const Properties: TArray<TMarkdownFrontMatterProperty>): Single;
    function LayoutRow(const Entry: TMarkdownFrontMatterProperty; const Top: Single): Single;
    function LayoutKey(const Entry: TMarkdownFrontMatterProperty; const Top: Single): Single;
    function LayoutValues(const Entry: TMarkdownFrontMatterProperty; const Top: Single): Single;
    procedure PlaceValue(const Value: string; const Offset: Integer; const AsChip: Boolean);
    procedure PlaceCheckbox(const Entry: TMarkdownFrontMatterProperty);
    procedure EmitRun(const Text: string; const Left, Top: Single; const Color: TLayoutColor;
                      const Offset: Integer; const Role: TDisplayTextRunRole = TDisplayTextRunRole.Text;
                      const Width: Single = 0);
    procedure EmitBorder(const Top: Single);
    function WrapText(const Text: string; const MaxWidth: Single): TArray<string>;
    function AppendWord(const Lines: TList<string>; const Line, Word: string; const MaxWidth: Single): string;
    function SplitLongWord(const Word: string; const MaxWidth: Single): TArray<string>;
    function TextWidth(const Text: string): Single;
    function LineHeight: Single;
    function Padding: Single;
    function ValueLeft: Single;
    function ValueWidth: Single;

  public
    // Whether a block shows as properties: front matter whose text this
    // reader takes whole. Any other front matter shows as its raw text.
    class function TryReadShownProperties(const Node: IMarkdownNode;
                                          out Properties: TArray<TMarkdownFrontMatterProperty>): Boolean; static;
    constructor Create(const Theme: TMarkdownTheme; const Measurer: ITextMeasurer; const Items: TList<IDisplayItem>);
    // Adds the items of the block and answers its height. A block without
    // properties takes no room.
    function Layout(const Node: IMarkdownNode; const Properties: TArray<TMarkdownFrontMatterProperty>;
                    const Left, Top, Width: Single): Single;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Markdown4D.Defines,
  Markdown4D.Layout.Primitives;

class function TFrontMatterLayout.TryReadShownProperties(const Node: IMarkdownNode;
  out Properties: TArray<TMarkdownFrontMatterProperty>): Boolean;
begin
  Properties := [];

  var FrontMatter: IMarkdownFrontMatter;
  Result := (Supports(Node, IMarkdownFrontMatter, FrontMatter) and
             TMarkdownFrontMatter.TryReadProperties(FrontMatter.Literal, Properties));
end;

constructor TFrontMatterLayout.Create(const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
  const Items: TList<IDisplayItem>);
begin
  inherited Create;

  FTheme := Theme;
  FMeasurer := Measurer;
  FItems := Items;
end;

function TFrontMatterLayout.Layout(const Node: IMarkdownNode; const Properties: TArray<TMarkdownFrontMatterProperty>;
  const Left, Top, Width: Single): Single;
begin
  Result := 0;
  if Length(Properties) = 0 then
    Exit;

  FNode := Node;
  FLeft := Left;
  FWidth := Width;
  FKeyColumnWidth := KeyColumnWidth(Properties);

  var RowTop := Top;
  for var Entry in Properties do
  begin
    RowTop := RowTop + LayoutRow(Entry, RowTop);
  end;

  EmitBorder(RowTop);

  Result := RowTop + BorderWidth - Top;
end;

function TFrontMatterLayout.KeyColumnWidth(const Properties: TArray<TMarkdownFrontMatterProperty>): Single;
begin
  var Widest := 0.0;
  for var Entry in Properties do
  begin
    Widest := Max(Widest, TextWidth(Entry.Key));
  end;

  const Limit = FWidth * MaxKeyColumnShare;
  Result := Min(Widest + 2 * Padding, Limit);
end;

function TFrontMatterLayout.LayoutRow(const Entry: TMarkdownFrontMatterProperty; const Top: Single): Single;
begin
  const ContentTop = Top + Padding / 2;

  FPendingJoin := TDisplayTextJoin.LineBreak;
  const KeyHeight = LayoutKey(Entry, ContentTop);

  FPendingJoin := TDisplayTextJoin.Tab;
  const ValuesHeight = LayoutValues(Entry, ContentTop);

  Result := Max(KeyHeight, ValuesHeight) + Padding;
end;

function TFrontMatterLayout.LayoutKey(const Entry: TMarkdownFrontMatterProperty; const Top: Single): Single;
begin
  const Lines = WrapText(Entry.Key, FKeyColumnWidth - Padding);

  var LineTop := Top;
  for var Line in Lines do
  begin
    EmitRun(Line, FLeft, LineTop, FTheme.BlockQuoteTextColor, Entry.KeyOffset);
    FPendingJoin := TDisplayTextJoin.Space;
    LineTop := LineTop + LineHeight;
  end;

  Result := LineTop - Top;
end;

function TFrontMatterLayout.LayoutValues(const Entry: TMarkdownFrontMatterProperty; const Top: Single): Single;
begin
  FCursorX := ValueLeft;
  FCursorY := Top;

  if Entry.IsCheckbox then
  begin
    PlaceCheckbox(Entry);
    Result := LineHeight;
    Exit;
  end;

  for var Index := 0 to High(Entry.Values) do
  begin
    PlaceValue(Entry.Values[Index], Entry.ValueOffsets[Index], Entry.IsList);
    FPendingJoin := TDisplayTextJoin.Tab;
  end;

  Result := FCursorY + LineHeight - Top;
end;

// A chip goes on the line it starts on while it fits there; a value longer
// than the whole column wraps, every line of it on a chip of its own.
procedure TFrontMatterLayout.PlaceValue(const Value: string; const Offset: Integer; const AsChip: Boolean);
begin
  if Value = '' then
    Exit;

  var Inset := 0.0;
  if AsChip then
    Inset := Padding;

  const Lines = WrapText(Value, ValueWidth - 2 * Inset);
  const FirstWidth = TextWidth(Lines[0]) + 2 * Inset;
  const StartsLine = SameValue(FCursorX, ValueLeft);
  const FitsHere = (FCursorX + FirstWidth <= ValueLeft + ValueWidth);
  if not (StartsLine or FitsHere) then
  begin
    FCursorX := ValueLeft;
    FCursorY := FCursorY + LineHeight + Padding / 2;
  end;

  for var Index := 0 to High(Lines) do
  begin
    if Index > 0 then
    begin
      FCursorX := ValueLeft;
      FCursorY := FCursorY + LineHeight + Padding / 2;
      FPendingJoin := TDisplayTextJoin.Space;
    end;

    const LineWidth = TextWidth(Lines[Index]) + 2 * Inset;
    if AsChip then
    begin
      const ChipBounds = TLayoutRectF.Create(FCursorX, FCursorY, FCursorX + LineWidth, FCursorY + LineHeight);
      FItems.Add(TDisplayRectangle.Create(ChipBounds, FNode, FTheme.CodeSpanBackgroundColor, 0, 0));
    end;

    EmitRun(Lines[Index], FCursorX + Inset, FCursorY, FTheme.TextColor, Offset);
    FCursorX := FCursorX + LineWidth + Padding;
  end;
end;

// Read-only, as the viewer has no way to write the value back. The value
// stands over the box as a run that is not painted, so the box copies as true
// or false.
procedure TFrontMatterLayout.PlaceCheckbox(const Entry: TMarkdownFrontMatterProperty);
begin
  const Size = FTheme.CheckboxSize;
  const Top = FCursorY + Max(0, (LineHeight - Size) / 2);
  const Bounds = TLayoutRectF.Create(FCursorX, Top, FCursorX + Size, Top + Size);

  FItems.Add(TDisplayCheckbox.Create(Bounds, FNode, Entry.IsChecked));
  EmitRun(Entry.Values[0], FCursorX, FCursorY, FTheme.TextColor, Entry.ValueOffsets[0], TDisplayTextRunRole.Source,
    Size);
end;

// An empty value shows nothing, and a run without text would only stand in
// the way of a selection. Width is the room the run takes when that is not
// the width of its text, as for the value behind a checkbox.
procedure TFrontMatterLayout.EmitRun(const Text: string; const Left, Top: Single; const Color: TLayoutColor;
  const Offset: Integer; const Role: TDisplayTextRunRole; const Width: Single);
begin
  if Text = '' then
    Exit;

  var RunWidth := Width;
  if RunWidth <= 0 then
    RunWidth := TextWidth(Text);

  const Font = FTheme.BaseFont;
  const Bounds = TLayoutRectF.Create(Left, Top, Left + RunWidth, Top + LineHeight);
  const Run: IDisplayTextRun = TDisplayTextRun.Create(Bounds, FNode, Text, Font, Color, FMeasurer.Baseline(Font),
    Offset, Role);

  FItems.Add(Run.Joined(FPendingJoin, 0));
  FPendingJoin := TDisplayTextJoin.None;
end;

procedure TFrontMatterLayout.EmitBorder(const Top: Single);
begin
  const CenterY = Top + BorderWidth / 2;
  const StartPoint = TLayoutPointF.Create(FLeft, CenterY);
  const EndPoint = TLayoutPointF.Create(FLeft + FWidth, CenterY);
  const Bounds = TLayoutRectF.Create(FLeft, Top, FLeft + FWidth, Top + BorderWidth);

  FItems.Add(TDisplayLine.Create(Bounds, FNode, StartPoint, EndPoint, FTheme.TableBorderColor, BorderWidth));
end;

// Breaks at spaces, and inside a word only when the word alone is wider than
// the column. Always at least one line, so an empty value still takes a row.
function TFrontMatterLayout.WrapText(const Text: string; const MaxWidth: Single): TArray<string>;
begin
  const Lines = TList<string>.Create;
  try
    var Line := '';
    for var Word in Text.Split([Space], TStringSplitOptions.ExcludeEmpty) do
    begin
      Line := AppendWord(Lines, Line, Word, MaxWidth);
    end;

    Lines.Add(Line);
    Result := Lines.ToArray;
  finally
    Lines.Free;
  end;
end;

// Answers the line the word leaves open; the lines it closes go to Lines.
function TFrontMatterLayout.AppendWord(const Lines: TList<string>; const Line, Word: string;
  const MaxWidth: Single): string;
begin
  var Candidate := Word;
  if Line <> '' then
    Candidate := Format('%s %s', [Line, Word]);

  if TextWidth(Candidate) <= MaxWidth then
  begin
    Result := Candidate;
    Exit;
  end;

  if Line <> '' then
    Lines.Add(Line);

  const Pieces = SplitLongWord(Word, MaxWidth);
  for var Index := 0 to High(Pieces) - 1 do
  begin
    Lines.Add(Pieces[Index]);
  end;

  Result := Pieces[High(Pieces)];
end;

// At least one character per piece, so a column narrower than a single
// character still ends.
function TFrontMatterLayout.SplitLongWord(const Word: string; const MaxWidth: Single): TArray<string>;
begin
  Result := [];

  var Rest := Word;
  while (Length(Rest) > 1) and (TextWidth(Rest) > MaxWidth) do
  begin
    var Count := Length(Rest) - 1;
    while (Count > 1) and (TextWidth(Copy(Rest, 1, Count)) > MaxWidth) do
    begin
      Dec(Count);
    end;

    Result := Result + [Copy(Rest, 1, Count)];
    Rest := Copy(Rest, Count + 1, MaxInt);
  end;

  Result := Result + [Rest];
end;

function TFrontMatterLayout.TextWidth(const Text: string): Single;
begin
  Result := FMeasurer.MeasureText(Text, FTheme.BaseFont).Width;
end;

function TFrontMatterLayout.LineHeight: Single;
begin
  Result := FMeasurer.LineHeight(FTheme.BaseFont);
end;

function TFrontMatterLayout.Padding: Single;
begin
  Result := FTheme.TableCellPadding;
end;

function TFrontMatterLayout.ValueLeft: Single;
begin
  Result := FLeft + FKeyColumnWidth;
end;

function TFrontMatterLayout.ValueWidth: Single;
begin
  Result := Max(FWidth - FKeyColumnWidth, 1.0);
end;

end.

unit Markdown4D.Parser.Limits.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Ast.Interfaces;

type
  [TestFixture]
  TParserLimitsTests = class
  private
    const
      BeyondTheLimit = 150;
      VeryDeep = 50000;
      ManyRepetitions = 20000;
      WideTableColumns = 1000;
      WideTableRows = 700;
      MaxPaddedCells = $80000;
      LayoutWidth = 800.0;
      ImageDestination = '](u)';
      ShortTable = '|a|b|c|'#10'|-|-|-|'#10'|1|'#10;
      ShortTableColumns = 3;
    class function Repeated(const Fragment: string; const Count: Integer): string;
    class function CountOf(const Fragment, Text: string): Integer;
    class function CountOfKind(const Node: IMarkdownNode; const Kind: TMarkdownNodeKind): Integer;
    class function DeepestLevel(const Node: IMarkdownNode): Integer;
    class function NestedEmphasis(const Depth: Integer): string;
    class function NestedImages(const Depth: Integer): string;
    class function WideTable(const Columns, Rows: Integer): string;
    class function TagWithManyAttributes: string;
    class function ReferenceTagLength(const Text: string): Integer;
    class function ReferenceEmailLength(const Text: string): Integer;
    class function ScannedTagLength(const Text: string): Integer;
    class function ScannedEmailLength(const Text: string): Integer;
    class procedure CompareEveryText(const Prefix: string; const Alphabet: array of string; const MaxLength: Integer; const ForEmail: Boolean);
    class procedure LayOut(const Source: string);

  public
    [Test]
    procedure BlockQuotes_AtTheNestingLimit_AllNest;

    [Test]
    procedure BlockQuotes_BeyondTheNestingLimit_KeepTheDeeperMarkersAsText;

    [Test]
    procedure ListItems_AtTheNestingLimit_AllNest;

    [Test]
    procedure ListItems_BeyondTheNestingLimit_StopNesting;

    [Test]
    procedure Emphasis_AtTheNestingLimit_AllNests;

    [Test]
    procedure Emphasis_BeyondTheNestingLimit_KeepsTheDeeperDelimitersAsText;

    [Test]
    procedure Images_AtTheNestingLimit_AllNest;

    [Test]
    procedure Images_BeyondTheNestingLimit_StopNesting;

    [Test]
    procedure Parse_VeryDeepNesting_YieldsATreeOfBoundedDepth;

    [Test]
    procedure ToHtml_VeryDeepNesting_RendersWithoutError;

    [Test]
    procedure Layout_VeryDeepNesting_LaysOutWithoutError;

    [Test]
    procedure Table_ShortRow_IsPaddedToTheHeaderWidth;

    [Test]
    [TestCase('Nine digits', '123456789. item,True')]
    [TestCase('Ten digits', '1234567890. item,False')]
    [TestCase('Twenty digits', '99999999999999999999. item,False')]
    procedure OrderedList_DigitsOfTheMarker_DecideWhetherAListStarts(const Line: string; const ExpectedList: Boolean);

    [Test]
    [TestCase('At the limit', '32,True')]
    [TestCase('Past the limit', '33,False')]
    procedure LinkDestination_NestedParentheses_DecideTheLink(const Depth: Integer; const ExpectedLink: Boolean);

    [Test]
    procedure InlineHtml_MarkupOfEveryKind_IsKeptAsHtml;

    [Test]
    procedure InlineHtml_UnclosedMarkupOfOneKind_LeavesTheOtherKindsAlone;

    [Test]
    procedure Links_AfterOpenBrackets_AllBecomeLinks;

    [Test]
    procedure Link_AroundALink_StaysText;

    [Test]
    procedure ExtendedAutolink_UnbalancedClosingParentheses_StayOutsideTheLink;

    [Test]
    procedure ExtendedAutolink_AfterARefusedDomain_IsStillFound;

    [Test]
    procedure InlineMath_AfterAnOpenerWithoutCloser_IsStillFound;

    [Test]
    procedure Table_PaddingBeyondTheCellLimit_EndsTheTable;

    [Test]
    procedure Table_PaddingBeyondTheCellLimit_DoesNotCarryOverToTheNextTable;

    [Test]
    procedure InlineHtml_TagWithManyAttributes_StaysOneTag;

    [Test]
    procedure HtmlBlock_TagWithManyAttributes_StartsABlock;

    [Test]
    procedure EmailAutolink_AddressWithManyDomainLabels_BecomesALink;

    [Test]
    [TestCase('Label of 63 characters', '63,True')]
    [TestCase('Label of 64 characters', '64,False')]
    procedure EmailAutolink_DomainLabelLength_DecidesTheLink(const LabelLength: Integer; const ExpectedLink: Boolean);

    [Test]
    procedure TagScanner_Samples_MatchThePatternOfTheSpecification;

    [Test]
    procedure TagScanner_EveryShortText_MatchesThePatternOfTheSpecification;

    [Test]
    procedure EmailScanner_EveryShortText_MatchesThePatternOfTheSpecification;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Parser.HtmlTags,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.Engine,
  Markdown4D.Layout.FakeMeasurer,
  Markdown4D.Theme;

class function TParserLimitsTests.Repeated(const Fragment: string; const Count: Integer): string;
begin
  const Builder = TStringBuilder.Create(Length(Fragment) * Count);
  try
    for var Index := 1 to Count do
    begin
      Builder.Append(Fragment);
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TParserLimitsTests.CountOf(const Fragment, Text: string): Integer;
begin
  Result := 0;

  var Position := Pos(Fragment, Text);
  while Position > 0 do
  begin
    Inc(Result);
    Position := Pos(Fragment, Text, Position + Length(Fragment));
  end;
end;

// Only called on trees the nesting limit bounds.
class function TParserLimitsTests.CountOfKind(const Node: IMarkdownNode; const Kind: TMarkdownNodeKind): Integer;
begin
  Result := 0;
  if Node.Kind = Kind then
    Result := 1;

  for var Index := 0 to Node.ChildCount - 1 do
  begin
    Inc(Result, CountOfKind(Node.Children[Index], Kind));
  end;
end;

// The document itself is level 0. Only called on trees the nesting limit bounds.
class function TParserLimitsTests.DeepestLevel(const Node: IMarkdownNode): Integer;
begin
  Result := 0;

  for var Index := 0 to Node.ChildCount - 1 do
  begin
    const ChildLevel = DeepestLevel(Node.Children[Index]) + 1;
    if ChildLevel > Result then
      Result := ChildLevel;
  end;
end;

class function TParserLimitsTests.NestedEmphasis(const Depth: Integer): string;
begin
  const Pairs = Depth div 2;

  Result := Repeated('*a _a ', Pairs) + 'x' + Repeated(' a_ a*', Pairs);
end;

class function TParserLimitsTests.NestedImages(const Depth: Integer): string;
begin
  Result := Repeated('![', Depth) + 'x' + Repeated(ImageDestination, Depth);
end;

class function TParserLimitsTests.WideTable(const Columns, Rows: Integer): string;
begin
  Result := Repeated('|h', Columns) + '|'#10 + Repeated('|-', Columns) + '|'#10 + Repeated('|x|'#10, Rows);
end;

class function TParserLimitsTests.TagWithManyAttributes: string;
begin
  Result := '<a' + Repeated(' b=c', ManyRepetitions) + '>';
end;

// The open tag and the closing tag as the CommonMark specification writes them.
// Only ever applied to short texts.
class function TParserLimitsTests.ReferenceTagLength(const Text: string): Integer;
const
  TagName = '[A-Za-z][A-Za-z0-9-]*';
  AttributeName = '[a-zA-Z_:][a-zA-Z0-9:._-]*';
  AttributeValue = '(?:[^"''=<>`\x00-\x20]+|''[^'']*''|"[^"]*")';
  Attribute = '\s+' + AttributeName + '(?:\s*=\s*' + AttributeValue + ')?';
  OpenTag = '<' + TagName + '(?:' + Attribute + ')*\s*/?>';
  ClosingTag = '</' + TagName + '\s*>';
begin
  const Match = TRegEx.Match(Text, '\A(?:' + OpenTag + '|' + ClosingTag + ')');

  Result := Match.Length;
end;

class function TParserLimitsTests.ReferenceEmailLength(const Text: string): Integer;
const
  DomainLabel = '[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?';
  Address = '\A<[a-zA-Z0-9.!#$%&''*+/=?^_`{|}~-]+@' + DomainLabel + '(?:\.' + DomainLabel + ')*>';
begin
  const Match = TRegEx.Match(Text, Address);

  Result := Match.Length;
end;

class function TParserLimitsTests.ScannedTagLength(const Text: string): Integer;
begin
  var TagEnd: Integer;
  if not THtmlTagScanner.TryScanTag(Text, 1, TagEnd) then
  begin
    Result := 0;
    Exit;
  end;

  Result := TagEnd - 1;
end;

// The inline parser has no entry of its own for one address, so the length is
// read back from the link it produces: an address ends at its first closing
// angle bracket. The text in front keeps the line from starting an HTML block.
class function TParserLimitsTests.ScannedEmailLength(const Text: string): Integer;
begin
  const Html = TMarkdown.ToHtml('x ' + Text + 'tail');

  const StartsWithAddress = Html.StartsWith('<p>x <a href="mailto:');
  if not StartsWithAddress then
  begin
    Result := 0;
    Exit;
  end;

  Result := Pos('>', Text);
end;

class procedure TParserLimitsTests.CompareEveryText(const Prefix: string; const Alphabet: array of string; const MaxLength: Integer; const ForEmail: Boolean);
begin
  const LastLetter = High(Alphabet);
  var Letters: TArray<Integer>;

  for var TextLength := 0 to MaxLength do
  begin
    Letters := nil;
    SetLength(Letters, TextLength);

    var Finished := False;
    while not Finished do
    begin
      var Text := Prefix;
      for var Letter in Letters do
      begin
        Text := Text + Alphabet[Letter];
      end;

      if ForEmail then
        Assert.AreEqual(ReferenceEmailLength(Text), ScannedEmailLength(Text), Format('Address length differs for <%s>', [Text]))
      else
        Assert.AreEqual(ReferenceTagLength(Text), ScannedTagLength(Text), Format('Tag length differs for <%s>', [Text]));

      var Position := TextLength - 1;
      while (Position >= 0) and (Letters[Position] = LastLetter) do
      begin
        Letters[Position] := 0;
        Dec(Position);
      end;

      Finished := (Position < 0);
      if not Finished then
        Inc(Letters[Position]);
    end;
  end;
end;

class procedure TParserLimitsTests.LayOut(const Source: string);
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    const Document = TMarkdown.Parse(Source, TMarkdownDialect.Gfm);
    const Measurer: ITextMeasurer = TFakeTextMeasurer.Create;

    const DisplayList = TMarkdownLayoutEngine.LayoutDocument(Document, LayoutWidth, Theme, Measurer);

    Assert.IsTrue(DisplayList.ItemCount > 0, 'The text itself is still laid out');
  finally
    Theme.Free;
  end;
end;

procedure TParserLimitsTests.BlockQuotes_AtTheNestingLimit_AllNest;
begin
  const Document = TMarkdown.Parse(Repeated('>', MaxNestingDepth) + ' x');

  Assert.AreEqual(MaxNestingDepth, CountOfKind(Document, TMarkdownNodeKind.BlockQuote));
end;

procedure TParserLimitsTests.BlockQuotes_BeyondTheNestingLimit_KeepTheDeeperMarkersAsText;
begin
  const Source = Repeated('>', BeyondTheLimit) + ' x';

  const Document = TMarkdown.Parse(Source);
  const Html = TMarkdown.ToHtml(Source);

  Assert.AreEqual(MaxNestingDepth, CountOfKind(Document, TMarkdownNodeKind.BlockQuote));
  Assert.AreEqual(BeyondTheLimit - MaxNestingDepth, CountOf('&gt;', Html), 'The markers past the limit are text');
end;

procedure TParserLimitsTests.ListItems_AtTheNestingLimit_AllNest;
begin
  const Document = TMarkdown.Parse(Repeated('- ', MaxNestingDepth) + 'x');

  Assert.AreEqual(MaxNestingDepth, CountOfKind(Document, TMarkdownNodeKind.ListItem));
end;

procedure TParserLimitsTests.ListItems_BeyondTheNestingLimit_StopNesting;
begin
  const Document = TMarkdown.Parse(Repeated('- ', BeyondTheLimit) + 'x');

  Assert.AreEqual(MaxNestingDepth, CountOfKind(Document, TMarkdownNodeKind.ListItem));
end;

procedure TParserLimitsTests.Emphasis_AtTheNestingLimit_AllNests;
begin
  const Document = TMarkdown.Parse(NestedEmphasis(MaxNestingDepth));

  Assert.AreEqual(MaxNestingDepth, CountOfKind(Document, TMarkdownNodeKind.Emphasis));
end;

procedure TParserLimitsTests.Emphasis_BeyondTheNestingLimit_KeepsTheDeeperDelimitersAsText;
begin
  const Source = NestedEmphasis(BeyondTheLimit);

  const Document = TMarkdown.Parse(Source);
  const Html = TMarkdown.ToHtml(Source);

  Assert.AreEqual(MaxNestingDepth, CountOfKind(Document, TMarkdownNodeKind.Emphasis));
  Assert.IsTrue(Html.Contains('*a'), 'The delimiters past the limit are text');
end;

procedure TParserLimitsTests.Images_AtTheNestingLimit_AllNest;
begin
  const Document = TMarkdown.Parse(NestedImages(MaxNestingDepth));

  Assert.AreEqual(MaxNestingDepth, CountOfKind(Document, TMarkdownNodeKind.Image));
end;

procedure TParserLimitsTests.Images_BeyondTheNestingLimit_StopNesting;
begin
  const Document = TMarkdown.Parse(NestedImages(BeyondTheLimit));

  const Images = CountOfKind(Document, TMarkdownNodeKind.Image);
  Assert.IsTrue(Images <= MaxNestingDepth, Format('%d images nest', [Images]));
end;

procedure TParserLimitsTests.Parse_VeryDeepNesting_YieldsATreeOfBoundedDepth;
begin
  // A paragraph and its text sit below the deepest container and the deepest
  // inline, hence the two extra levels.
  const DeepestAllowed = 2 * MaxNestingDepth + 2;
  const Sources: TArray<string> = [
    Repeated('>', VeryDeep) + ' x',
    Repeated('- ', VeryDeep) + 'x',
    Repeated('>', VeryDeep) + ' ' + NestedEmphasis(VeryDeep),
    NestedImages(VeryDeep),
    Repeated('[', VeryDeep) + 'x' + Repeated(ImageDestination, VeryDeep)];

  for var Source in Sources do
  begin
    const Document = TMarkdown.Parse(Source, TMarkdownDialect.Gfm);

    const Level = DeepestLevel(Document);
    Assert.IsTrue(Level <= DeepestAllowed, Format('The tree is %d levels deep', [Level]));
  end;
end;

procedure TParserLimitsTests.ToHtml_VeryDeepNesting_RendersWithoutError;
begin
  const Html = TMarkdown.ToHtml(Repeated('>', VeryDeep) + ' ' + NestedEmphasis(VeryDeep), TMarkdownDialect.Gfm);

  Assert.AreEqual(MaxNestingDepth, CountOf('<blockquote>', Html));
  Assert.IsTrue(CountOf('<em>', Html) <= MaxNestingDepth);
end;

procedure TParserLimitsTests.Layout_VeryDeepNesting_LaysOutWithoutError;
begin
  LayOut(Repeated('>', VeryDeep) + ' ' + NestedEmphasis(VeryDeep));
  LayOut(Repeated('- ', VeryDeep) + NestedImages(VeryDeep));
end;

procedure TParserLimitsTests.OrderedList_DigitsOfTheMarker_DecideWhetherAListStarts(const Line: string; const ExpectedList: Boolean);
begin
  const Document = TMarkdown.Parse(Line);

  const IsList = (CountOfKind(Document, TMarkdownNodeKind.List) = 1);
  Assert.AreEqual(ExpectedList, IsList);
end;

procedure TParserLimitsTests.LinkDestination_NestedParentheses_DecideTheLink(const Depth: Integer; const ExpectedLink: Boolean);
begin
  const Destination = Repeated('(', Depth) + 'u' + Repeated(')', Depth);

  const Document = TMarkdown.Parse(Format('[a](%s)', [Destination]));

  const IsLink = (CountOfKind(Document, TMarkdownNodeKind.Link) = 1);
  Assert.AreEqual(ExpectedLink, IsLink);
end;

procedure TParserLimitsTests.InlineHtml_MarkupOfEveryKind_IsKeptAsHtml;
begin
  const Source = 'a <!--> b <!---> c <!-- d --> e <?f g?> h <!DOCTYPE i> j <![CDATA[k]]> l';

  const Document = TMarkdown.Parse(Source);

  Assert.AreEqual(6, CountOfKind(Document, TMarkdownNodeKind.InlineHtml));
end;

procedure TParserLimitsTests.InlineHtml_UnclosedMarkupOfOneKind_LeavesTheOtherKindsAlone;
begin
  const Source = 'a <?b c <?d e <!-- f g <!-- h --> i <![CDATA[ j <!k l> m <?n';

  const Document = TMarkdown.Parse(Source);
  const Html = TMarkdown.ToHtml(Source);

  Assert.AreEqual(2, CountOfKind(Document, TMarkdownNodeKind.InlineHtml), 'the comment and the declaration');
  Assert.Contains(Html, '&lt;?b c &lt;?d e');
  Assert.Contains(Html, '&lt;![CDATA[ j');
  Assert.Contains(Html, 'm &lt;?n');
end;

procedure TParserLimitsTests.Links_AfterOpenBrackets_AllBecomeLinks;
begin
  const Document = TMarkdown.Parse('[[[ [a](u) [b](v) ![c [d](w)](x) [e](y)');

  Assert.AreEqual(4, CountOfKind(Document, TMarkdownNodeKind.Link));
  Assert.AreEqual(1, CountOfKind(Document, TMarkdownNodeKind.Image));
end;

procedure TParserLimitsTests.Link_AroundALink_StaysText;
begin
  const Document = TMarkdown.Parse('[a [b](u) [c [d](v) e](w) f](x)');

  Assert.AreEqual(2, CountOfKind(Document, TMarkdownNodeKind.Link));
end;

procedure TParserLimitsTests.ExtendedAutolink_UnbalancedClosingParentheses_StayOutsideTheLink;
begin
  const Html = TMarkdown.ToHtml('http://a.b/((c)))))', TMarkdownDialect.Gfm);

  Assert.Contains(Html, '>http://a.b/((c))</a>)))');
end;

procedure TParserLimitsTests.ExtendedAutolink_AfterARefusedDomain_IsStillFound;
begin
  const Html = TMarkdown.ToHtml('_www.x_www.y', TMarkdownDialect.Gfm);

  Assert.Contains(Html, '_www.x_<a href="http://www.y">www.y</a>');
end;

procedure TParserLimitsTests.InlineMath_AfterAnOpenerWithoutCloser_IsStillFound;
begin
  const Document = TMarkdown.Parse('$a $b `c` $d$ and $e $f$', TMarkdownDialect.Gfm);

  Assert.AreEqual(2, CountOfKind(Document, TMarkdownNodeKind.Math));
end;

procedure TParserLimitsTests.Table_ShortRow_IsPaddedToTheHeaderWidth;
begin
  const Html = TMarkdown.ToHtml(ShortTable, TMarkdownDialect.Gfm);

  Assert.AreEqual(ShortTableColumns, CountOf('<td', Html));
end;

procedure TParserLimitsTests.Table_PaddingBeyondTheCellLimit_EndsTheTable;
begin
  const HeaderRows = 1;
  const PaddedCellsPerRow = WideTableColumns - 1;
  const RowsWithinTheLimit = MaxPaddedCells div PaddedCellsPerRow + 1;

  const Document = TMarkdown.Parse(WideTable(WideTableColumns, WideTableRows), TMarkdownDialect.Gfm);

  Assert.AreEqual(1, CountOfKind(Document, TMarkdownNodeKind.Table));
  Assert.AreEqual(RowsWithinTheLimit + HeaderRows, CountOfKind(Document, TMarkdownNodeKind.TableRow));
end;

// The bound is per table, so many ordinary tables in one document each keep
// their rows.
procedure TParserLimitsTests.Table_PaddingBeyondTheCellLimit_DoesNotCarryOverToTheNextTable;
begin
  const HeaderRows = 1;
  const RowsPerTable = 300;
  const TableCount = 2;
  const OneTable = WideTable(WideTableColumns, RowsPerTable) + #10;

  const Document = TMarkdown.Parse(Repeated(OneTable, TableCount), TMarkdownDialect.Gfm);

  Assert.AreEqual(TableCount, CountOfKind(Document, TMarkdownNodeKind.Table));
  Assert.AreEqual(TableCount * (RowsPerTable + HeaderRows), CountOfKind(Document, TMarkdownNodeKind.TableRow));
end;

procedure TParserLimitsTests.InlineHtml_TagWithManyAttributes_StaysOneTag;
begin
  const Tag = TagWithManyAttributes;

  const Html = TMarkdown.ToUnsafeHtml('x ' + Tag);

  Assert.AreEqual('<p>x ' + Tag + '</p>'#10, Html);
end;

procedure TParserLimitsTests.HtmlBlock_TagWithManyAttributes_StartsABlock;
begin
  const Block = TagWithManyAttributes + #10'*x*';

  const Html = TMarkdown.ToUnsafeHtml(Block);

  Assert.AreEqual(Block + #10, Html);
end;

procedure TParserLimitsTests.EmailAutolink_AddressWithManyDomainLabels_BecomesALink;
begin
  const Address = 'a@' + Repeated('b.', ManyRepetitions) + 'c';

  const Html = TMarkdown.ToHtml('<' + Address + '>');

  Assert.AreEqual(Format('<p><a href="mailto:%s">%s</a></p>'#10, [Address, Address]), Html);
end;

procedure TParserLimitsTests.EmailAutolink_DomainLabelLength_DecidesTheLink(const LabelLength: Integer; const ExpectedLink: Boolean);
begin
  const Html = TMarkdown.ToHtml('<a@' + StringOfChar('b', LabelLength) + '.c>');

  Assert.AreEqual(ExpectedLink, Html.Contains('mailto:'));
end;

procedure TParserLimitsTests.TagScanner_Samples_MatchThePatternOfTheSpecification;
begin
  const Samples: TArray<string> = [
    '<a>',
    '<br/>',
    '</a  >',
    '<a b c=d e=''f'' g="h" _i:j.k-l = m />',
    '<a'#10'b="c'#10'd">',
    '<a'#11'b'#12'c'#13'd'#9'e>',
    '<a'#$A0'b>',
    '<a b="c"d>',
    '<a b=`c`>',
    '<a b="c>',
    '</a b>',
    '<1a>',
    '<a b=>',
    '<a /',
    '<a b = "c" / >'];

  for var Sample in Samples do
  begin
    Assert.AreEqual(ReferenceTagLength(Sample), ScannedTagLength(Sample), Format('Tag length differs for <%s>', [Sample]));
  end;
end;

procedure TParserLimitsTests.TagScanner_EveryShortText_MatchesThePatternOfTheSpecification;
begin
  CompareEveryText('<', ['a', '1', '-', '/', ' ', '>'], 6, False);
  CompareEveryText('<a', ['b', ':', '=', '"', '''', ' ', #10, '/', '>', '`'], 5, False);
  CompareEveryText('<a b=', ['c', '"', '''', ' ', #11, '=', '<', '/', '>'], 5, False);
end;

procedure TParserLimitsTests.EmailScanner_EveryShortText_MatchesThePatternOfTheSpecification;
begin
  CompareEveryText('<', ['a', '.', '-', '@', '>', '!', ' '], 6, True);
  CompareEveryText('<a@b', ['a', '.', '-', '@', '>', '_'], 6, True);
end;

end.

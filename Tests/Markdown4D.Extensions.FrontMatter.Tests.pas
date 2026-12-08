unit Markdown4D.Extensions.FrontMatter.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Defines,
  Markdown4D.Ast.Interfaces,
  Markdown4D.FrontMatter,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Theme;

type
  [TestFixture]
  TFrontMatterParserTests = class
  private
    const
      CaseSeparator = '~';
      // Test cases spell a line end as \n and a tab as \t, so a case fits on
      // one line.
      EscapedLineFeed = '\n';
      EscapedTab = '\t';
      SampleSource = '---\ntitle: Hello\ntags: [a, b]\n---\n# Body\n';
      SampleYaml = 'title: Hello\ntags: [a, b]\n';
    class function Lines(const Text: string): string; static;
    class function WithLineEnding(const Text, Ending: string): string; static;
    class function Parse(const Markdown: string): IMarkdownDocument; static;
    class function Html(const Markdown: string): string; static;
    class function CommonMarkHtml(const Markdown: string): string; static;
    class function FrontMatterOf(const Markdown: string): IMarkdownFrontMatter; static;
    class function CountFrontMatter(const Document: IMarkdownNode): Integer; static;
    class function StreamedHtml(const Markdown: string; const ChunkLength: Integer): string; static;

  public
    [Test]
    procedure Parse_ValidBlock_IsFrontMatterAtTheHead;

    [Test]
    procedure Parse_ValidBlock_KeepsTheRawText;

    [Test]
    procedure Parse_ValidBlock_IsACodeBlockOverItsWholeSource;

    [Test]
    procedure ToHtml_ValidBlock_WritesOnlyTheBody;

    [Test]
    [TestCase('BlankLineBefore', '\n---\ntitle: x\n---\nBody')]
    [TestCase('NoClosingFence', '---\ntitle: x\n\nBody')]
    [TestCase('FourDashesOpening', '----\ntitle: x\n---\nBody')]
    [TestCase('FourDashesClosing', '---\ntitle: x\n----\nBody')]
    [TestCase('IndentedOpening', ' ---\ntitle: x\n---\nBody')]
    [TestCase('IndentedClosing', '---\ntitle: x\n ---\nBody')]
    [TestCase('TextAfterOpening', '--- x\ntitle: x\n---\nBody')]
    [TestCase('DotsOpening', '...\ntitle: x\n...\nBody')]
    [TestCase('SpacedDashes', '- - -\ntitle: x\n---\nBody')]
    [TestCase('InBlockQuote', '> ---\n> title: x\n> ---\nBody')]
    [TestCase('InListItem', '- ---\n  title: x\n  ---\nBody')]
    procedure ToHtml_NotFrontMatter_ReadsAsCommonMark(const Markdown: string);

    [Test]
    [TestCase('Dashes', '---\ntitle: x\n---\nBody~---', CaseSeparator)]
    [TestCase('Dots', '---\ntitle: x\n...\nBody~...', CaseSeparator)]
    [TestCase('TrailingBlanks', '---  \ntitle: x\n--- \t\nBody~---', CaseSeparator)]
    procedure Parse_ClosingFence_IsKept(const Markdown, Expected: string);

    [Test]
    procedure Parse_SecondBlockLater_ReadsAsCommonMark;

    [Test]
    procedure Parse_EmptyBlock_IsFrontMatterWithoutText;

    [Test]
    procedure Parse_BlankLinesInside_StayInTheBlock;

    [Test]
    [TestCase('LF', #10)]
    [TestCase('CRLF', #13#10)]
    [TestCase('CR', #13)]
    procedure Parse_LineEnding_ReadsTheSameBlock(const Ending: string);

    [Test]
    [TestCase('LF', #10)]
    [TestCase('CRLF', #13#10)]
    [TestCase('CR', #13)]
    procedure Parse_LineEndingEmptyBlock_ReadsTheSameBlock(const Ending: string);

    [Test]
    [TestCase('LF', #10)]
    [TestCase('CRLF', #13#10)]
    [TestCase('CR', #13)]
    procedure Parse_LineEndingWithShortFenceLines_KeepsThemAsText(const Ending: string);

    [Test]
    [TestCase('LF', #10)]
    [TestCase('CRLF', #13#10)]
    [TestCase('CR', #13)]
    procedure Parse_LineEndingWithoutClosingFence_ReadsAsCommonMark(const Ending: string);

    [Test]
    procedure Parse_ClosingFenceOnTheLastLineWithoutLineEnd_ClosesTheBlock;

    [Test]
    procedure ToHtml_ExtensionOff_ReadsAsCommonMark;

    [Test]
    procedure Parse_ExtensionOff_HasNoFrontMatter;

    [Test]
    procedure Toc_ValidBlock_LeavesTheKeysOut;

    [Test]
    [TestCase('WithBody', '---\ntitle: Hello\ntags:\n  - a\n  - b\n---\n\n# Body\n')]
    [TestCase('ClosedWithDots', '---\ntitle: Hello\n...\n\nBody\n')]
    [TestCase('Empty', '---\n---\n\nBody\n')]
    [TestCase('BlankLinesAndComments', '---\n# a comment\n\nkey: value\n\n---\n\nBody\n')]
    [TestCase('OnlyFrontMatter', '---\ntitle: Hello\n---\n')]
    procedure ToMarkdown_FrontMatter_WritesTheBlockBack(const Markdown: string);

    [Test]
    procedure ToMarkdown_FrontMatter_ReadsBackTheSameText;

    [Test]
    [TestCase('Whole', '0')]
    [TestCase('ByCharacter', '1')]
    [TestCase('ByFewCharacters', '7')]
    procedure IncrementalParser_StreamedDocument_MatchesTheWholeParse(const ChunkLength: Integer);

    [Test]
    procedure IncrementalParser_DashesLaterInTheDocument_ReadAsCommonMark;

    [Test]
    procedure TryFind_DocumentWithFrontMatter_FindsIt;

    [Test]
    procedure TryFind_DocumentWithoutFrontMatter_FindsNothing;

    [Test]
    procedure ToHtml_FrontMatterTable_WritesARowPerKey;

    [Test]
    procedure ToHtml_FrontMatterTableUnsupportedYaml_WritesTheYamlAsCode;

    [Test]
    procedure ToHtml_FrontMatterTableEmptyBlock_WritesNothing;

    [Test]
    procedure ToHtml_FrontMatterTableWithoutTheExtension_ReadsAsCommonMark;

    [Test]
    procedure IncrementalParser_EditDeletesTheFirstSegment_ReadsTheNextAsTheStart;
  end;

  [TestFixture]
  TFrontMatterHighlighterTests = class
  private
    const
      Document = '---'#10'title: x'#10#10'---'#10'# Body';
    class function TokenKindsPerLine(const Text: string; const Extensions: TMarkdownSyntaxExtensions): string; static;

  public
    [Test]
    procedure TokenizeLine_FrontMatter_ColoursTheBlockAsCode;

    [Test]
    procedure TokenizeLine_ExtensionOff_ColoursMarkdown;

    [Test]
    procedure TokenizeLine_NoClosingFence_ColoursMarkdown;

    [Test]
    procedure TokenizeLine_DashesFurtherDown_ColoursMarkdown;
  end;

  [TestFixture]
  TFrontMatterPropertiesTests = class
  private
    const
      CaseSeparator = '~';
      EscapedLineFeed = '\n';
    class function Lines(const Text: string): string; static;
    class function Read(const Yaml: string): TArray<TMarkdownFrontMatterProperty>; static;
    class function Describe(const Properties: TArray<TMarkdownFrontMatterProperty>): string; static;

  public
    [Test]
    [TestCase('Plain', 'title: Hello world~title=Hello world', CaseSeparator)]
    [TestCase('Number', 'count: 42~count=42', CaseSeparator)]
    [TestCase('Checkbox', 'done: true~done=true', CaseSeparator)]
    [TestCase('Date', 'created: 2026-12-08~created=2026-12-08', CaseSeparator)]
    [TestCase('DateTime', 'created: 2026-12-08T10:30:00~created=2026-12-08T10:30:00', CaseSeparator)]
    [TestCase('Url', 'source: https://example.com/a#b~source=https://example.com/a#b', CaseSeparator)]
    [TestCase('KeyWithBlanks', 'my key: value~my key=value', CaseSeparator)]
    [TestCase('Comment', 'title: Hello # a comment~title=Hello', CaseSeparator)]
    [TestCase('DoubleQuoted', 'title: "Hello: \"you\""~title=Hello: "you"', CaseSeparator)]
    [TestCase('SingleQuoted', 'title: ''it''''s: here''~title=it''s: here', CaseSeparator)]
    [TestCase('QuotedHash', 'title: "a # b"~title=a # b', CaseSeparator)]
    [TestCase('Empty', 'title:~title=', CaseSeparator)]
    [TestCase('EmptyWithComment', 'title: # none~title=', CaseSeparator)]
    [TestCase('FlowList', 'tags: [a, b, "c, d"]~tags=[a|b|c, d]', CaseSeparator)]
    [TestCase('FlowListEmpty', 'tags: []~tags=[]', CaseSeparator)]
    [TestCase('FlowListTrailingSeparator', 'tags: [a, b,]~tags=[a|b]', CaseSeparator)]
    [TestCase('BlockList', 'tags:\n  - a\n  - "b c"\n~tags=[a|b c]', CaseSeparator)]
    [TestCase('BlockListNotIndented', 'tags:\n- a\n- b~tags=[a|b]', CaseSeparator)]
    [TestCase('BlockListWithBlankLine', 'tags:\n  - a\n\n  - b~tags=[a|b]', CaseSeparator)]
    [TestCase('Several', 'a: 1\n\n# comment\nb: [x]\nc:\n  - y\nd: z~a=1;b=[x];c=[y];d=z', CaseSeparator)]
    [TestCase('Nothing', '~', CaseSeparator)]
    [TestCase('OnlyComments', '# one\n\n# two~', CaseSeparator)]
    procedure TryReadProperties_Supported_ReadsThem(const Yaml, Expected: string);

    [Test]
    [TestCase('NestedMap', 'author:\n  name: Ann')]
    [TestCase('ListOfMaps', 'people:\n  - name: Ann')]
    [TestCase('NestedList', 'matrix:\n  - - a')]
    [TestCase('FlowListOverLines', 'tags: [a,\n  b]')]
    [TestCase('NestedFlowList', 'tags: [a, [b]]')]
    [TestCase('FlowMap', 'author: {name: Ann}')]
    [TestCase('LiteralBlock', 'text: |\n  line')]
    [TestCase('FoldedBlock', 'text: >\n  line')]
    [TestCase('Anchor', 'a: &x value')]
    [TestCase('Alias', 'a: *x')]
    [TestCase('Tag', 'a: !!str value')]
    [TestCase('MultiLinePlain', 'a: one\n  two')]
    [TestCase('MapInValue', 'a: b: c')]
    [TestCase('QuotedKey', '"a": b')]
    [TestCase('NoKey', 'just text')]
    [TestCase('ListAtTop', '- a')]
    [TestCase('UnclosedQuote', 'a: "b')]
    [TestCase('TextAfterQuote', 'a: "b" c')]
    [TestCase('UnknownEscape', 'a: "\q"')]
    [TestCase('Directive', '%YAML 1.2')]
    procedure TryReadProperties_Unsupported_AnswersFalse(const Yaml: string);

    [Test]
    procedure TryReadProperties_Offsets_PointAtKeyAndValues;

    [Test]
    [TestCase('True', 'done: true~True~True', CaseSeparator)]
    [TestCase('False', 'done: false~True~False', CaseSeparator)]
    [TestCase('UpperCase', 'done: TRUE~True~True', CaseSeparator)]
    [TestCase('MixedCase', 'done: False~True~False', CaseSeparator)]
    [TestCase('Comment', 'done: true # yes~True~True', CaseSeparator)]
    [TestCase('Quoted', 'done: "true"~False~False', CaseSeparator)]
    [TestCase('SingleQuoted', 'done: ''false''~False~False', CaseSeparator)]
    [TestCase('Text', 'done: yes~False~False', CaseSeparator)]
    [TestCase('InList', 'done: [true]~False~False', CaseSeparator)]
    procedure TryReadProperties_TrueOrFalse_IsACheckbox(const Yaml: string; const IsCheckbox, IsChecked: Boolean);
  end;

  [TestFixture]
  TFrontMatterLayoutTests = class
  private
    const
      Width = 600.0;
      Height = 400.0;
      Properties = '---'#10'title: Hello'#10'tags: [alpha, beta]'#10'---'#10'Body';
    var
      FTheme: TMarkdownTheme;
      FMeasurer: ITextMeasurer;
    function LayoutOf(const Markdown: string): IMarkdownDisplayList;
    class function RunShowing(const DisplayList: IMarkdownDisplayList; const Text: string): IDisplayTextRun; static;
    class function CountChips(const DisplayList: IMarkdownDisplayList; const Node: IMarkdownNode): Integer; static;
    class function ShowsTextContaining(const DisplayList: IMarkdownDisplayList; const Text: string): Boolean; static;
    class function CenterOf(const Run: IDisplayTextRun): TLayoutPointF; static;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure Layout_Properties_PutsKeyLeftOfValueOnOneRow;

    [Test]
    procedure Layout_Properties_DrawsTheKeyInTheColourOfQuotedText;

    [Test]
    procedure Layout_List_ShowsEveryItemOnAChip;

    [Test]
    procedure Layout_Rows_StandBelowEachOther;

    [Test]
    procedure Layout_Properties_RunsMapOntoTheirSourceLine;

    [Test]
    procedure Layout_LongValue_WrapsInsideTheBlock;

    [Test]
    procedure Layout_UnsupportedYaml_ShowsTheRawText;

    [Test]
    procedure Layout_EmptyBlock_TakesNoRoom;

    [Test]
    procedure SelectedText_Properties_CopiesKeyTabValue;

    [Test]
    procedure SelectedMarkdown_Value_TakesTheWholeBlock;

    [Test]
    procedure CodeBlockRegions_Properties_OfferNoCopyButton;

    [Test]
    procedure CodeBlockRegions_RawFrontMatter_OffersTheCopyButton;

    [Test]
    procedure SourceLineOf_ValueRun_IsTheLineOfTheProperty;

    [Test]
    procedure Layout_TrueOrFalse_ShowsACheckbox;

    [Test]
    procedure Layout_QuotedTrue_ShowsText;

    [Test]
    procedure SelectedText_Checkbox_CopiesTheValue;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Markdown4D,
  Markdown4D.Toc,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Parser.Incremental,
  Markdown4D.Layout.Engine,
  Markdown4D.Layout.FakeMeasurer,
  Markdown4D.Viewer.Model,
  Markdown4D.Pipeline,
  Markdown4D.Extensions.FrontMatter,
  Markdown4D.Editor.Highlighter,
  System.Rtti;

{ TFrontMatterParserTests }

class function TFrontMatterParserTests.Lines(const Text: string): string;
begin
  const WithTabs = Text.Replace(EscapedTab, Tab);

  Result := WithTabs.Replace(EscapedLineFeed, LineFeed);
end;

class function TFrontMatterParserTests.WithLineEnding(const Text, Ending: string): string;
begin
  Result := Text.Replace(EscapedLineFeed, Ending);
end;

class function TFrontMatterParserTests.Parse(const Markdown: string): IMarkdownDocument;
begin
  Result := TMarkdown.Parse(Markdown, TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
end;

class function TFrontMatterParserTests.Html(const Markdown: string): string;
begin
  const Pipeline = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);

  Result := Pipeline.ToHtml(Markdown);
end;

class function TFrontMatterParserTests.CommonMarkHtml(const Markdown: string): string;
begin
  Result := TMarkdown.ToHtml(Markdown, TMarkdownDialect.Gfm);
end;

class function TFrontMatterParserTests.FrontMatterOf(const Markdown: string): IMarkdownFrontMatter;
begin
  const Document = Parse(Markdown);

  if not TMarkdownFrontMatter.TryFind(Document, Result) then
    Assert.Fail('The document does not start with front matter');
end;

class function TFrontMatterParserTests.CountFrontMatter(const Document: IMarkdownNode): Integer;
begin
  Result := 0;

  for var Index := 0 to Document.ChildCount - 1 do
  begin
    if Supports(Document.Children[Index], IMarkdownFrontMatter) then
      Inc(Result);
  end;
end;

class function TFrontMatterParserTests.StreamedHtml(const Markdown: string; const ChunkLength: Integer): string;
begin
  const Pipeline = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
  const Parser = TMarkdownIncrementalParser.CreateParser(Pipeline);

  if ChunkLength = 0 then
  begin
    Parser.Append(Markdown);
    Result := Parser.ToHtml;
    Exit;
  end;

  var Position := 1;
  while Position <= Length(Markdown) do
  begin
    Parser.Append(Copy(Markdown, Position, ChunkLength));
    Parser.ToHtml;
    Inc(Position, ChunkLength);
  end;

  Result := Parser.ToHtml;
end;

procedure TFrontMatterParserTests.Parse_ValidBlock_IsFrontMatterAtTheHead;
begin
  const Document = Parse(Lines(SampleSource));

  Assert.AreEqual(2, Document.ChildCount);
  Assert.IsTrue(Supports(Document.Children[0], IMarkdownFrontMatter), 'The first block should be the front matter');
  Assert.AreEqual(TMarkdownNodeKind.Heading, Document.Children[1].Kind);
end;

procedure TFrontMatterParserTests.Parse_ValidBlock_KeepsTheRawText;
begin
  const FrontMatter = FrontMatterOf(Lines(SampleSource));

  Assert.AreEqual(Lines(SampleYaml), FrontMatter.Literal);
  Assert.AreEqual('yaml', FrontMatter.InfoString);
  Assert.AreEqual('---', FrontMatter.ClosingFence);
end;

procedure TFrontMatterParserTests.Parse_ValidBlock_IsACodeBlockOverItsWholeSource;
begin
  const Source = Lines(SampleSource);
  const FrontMatter = FrontMatterOf(Source);

  const Spelled = Copy(Source, FrontMatter.Segment.StartOffset, FrontMatter.Segment.Length);

  Assert.AreEqual(TMarkdownNodeKind.CodeBlock, FrontMatter.Kind);
  Assert.IsTrue(FrontMatter.IsFenced);
  Assert.AreEqual(Lines('---\ntitle: Hello\ntags: [a, b]\n---'), Spelled);
end;

procedure TFrontMatterParserTests.ToHtml_ValidBlock_WritesOnlyTheBody;
begin
  const Actual = Html(Lines(SampleSource));

  Assert.AreEqual('<h1>Body</h1>', Actual.Trim);
end;

procedure TFrontMatterParserTests.ToHtml_NotFrontMatter_ReadsAsCommonMark(const Markdown: string);
begin
  const Source = Lines(Markdown);

  Assert.AreEqual(CommonMarkHtml(Source), Html(Source));
  Assert.AreEqual(0, CountFrontMatter(Parse(Source)));
end;

procedure TFrontMatterParserTests.Parse_ClosingFence_IsKept(const Markdown, Expected: string);
begin
  const FrontMatter = FrontMatterOf(Lines(Markdown));

  Assert.AreEqual(Expected, FrontMatter.ClosingFence);
  Assert.AreEqual(Lines('title: x\n'), FrontMatter.Literal);
end;

procedure TFrontMatterParserTests.Parse_SecondBlockLater_ReadsAsCommonMark;
begin
  const Later = Lines('Body\n\n---\nkey: value\n---\n');
  const Source = Lines('---\ntitle: x\n---\n') + Later;

  const Document = Parse(Source);

  Assert.AreEqual(1, CountFrontMatter(Document));
  Assert.AreEqual(CommonMarkHtml(Later), Html(Source));
end;

procedure TFrontMatterParserTests.Parse_EmptyBlock_IsFrontMatterWithoutText;
begin
  const Source = Lines('---\n---\nBody');

  const FrontMatter = FrontMatterOf(Source);

  Assert.AreEqual('', FrontMatter.Literal);
  Assert.AreEqual('<p>Body</p>', Html(Source).Trim);
end;

procedure TFrontMatterParserTests.Parse_BlankLinesInside_StayInTheBlock;
begin
  const FrontMatter = FrontMatterOf(Lines('---\na: 1\n\n\nb: 2\n---\nBody'));

  Assert.AreEqual(Lines('a: 1\n\n\nb: 2\n'), FrontMatter.Literal);
end;

procedure TFrontMatterParserTests.Parse_LineEnding_ReadsTheSameBlock(const Ending: string);
begin
  const Source = WithLineEnding('---\ntitle: Hello\n\ntags: [a]\n---\nBody\n', Ending);

  const FrontMatter = FrontMatterOf(Source);

  Assert.AreEqual(Lines('title: Hello\n\ntags: [a]\n'), FrontMatter.Literal);
  Assert.AreEqual('<p>Body</p>', Html(Source).Trim);
end;

procedure TFrontMatterParserTests.Parse_LineEndingEmptyBlock_ReadsTheSameBlock(const Ending: string);
begin
  const Source = WithLineEnding('---\n---\nBody', Ending);

  const FrontMatter = FrontMatterOf(Source);

  Assert.AreEqual('', FrontMatter.Literal);
  Assert.AreEqual('<p>Body</p>', Html(Source).Trim);
end;

procedure TFrontMatterParserTests.Parse_LineEndingWithShortFenceLines_KeepsThemAsText(const Ending: string);
begin
  const Source = WithLineEnding('---\n--\n..\n-\n.\n---\nBody', Ending);

  const FrontMatter = FrontMatterOf(Source);

  Assert.AreEqual(Lines('--\n..\n-\n.\n'), FrontMatter.Literal);
end;

procedure TFrontMatterParserTests.Parse_LineEndingWithoutClosingFence_ReadsAsCommonMark(const Ending: string);
begin
  const Source = WithLineEnding('---\ntitle: x\n--\nBody', Ending);

  Assert.AreEqual(0, CountFrontMatter(Parse(Source)));
  Assert.AreEqual(CommonMarkHtml(Source), Html(Source));
end;

procedure TFrontMatterParserTests.Parse_ClosingFenceOnTheLastLineWithoutLineEnd_ClosesTheBlock;
begin
  const FrontMatter = FrontMatterOf(Lines('---\ntitle: x\n...'));

  Assert.AreEqual(Lines('title: x\n'), FrontMatter.Literal);
  Assert.AreEqual('...', FrontMatter.ClosingFence);
end;

procedure TFrontMatterParserTests.ToHtml_ExtensionOff_ReadsAsCommonMark;
begin
  const Expected = '<hr />' + LineFeed + '<h2>title: Hello' + LineFeed + 'tags: [a, b]</h2>' + LineFeed +
    '<h1>Body</h1>';

  const Actual = TMarkdown.ToHtml(Lines(SampleSource), TMarkdownDialect.Gfm);

  Assert.AreEqual(Expected, Actual.Trim);
end;

procedure TFrontMatterParserTests.Parse_ExtensionOff_HasNoFrontMatter;
begin
  const Document = TMarkdown.Parse(Lines(SampleSource), TMarkdownDialect.CommonMark);

  Assert.AreEqual(0, CountFrontMatter(Document));
end;

procedure TFrontMatterParserTests.Toc_ValidBlock_LeavesTheKeysOut;
begin
  const Toc = TMarkdownToc.FromDocument(Parse(Lines(SampleSource)));

  Assert.AreEqual(1, Toc.EntryCount);
  Assert.AreEqual('Body', Toc.Entries[0].Caption);
end;

procedure TFrontMatterParserTests.ToMarkdown_FrontMatter_WritesTheBlockBack(const Markdown: string);
begin
  const Source = Lines(Markdown);

  const Written = TMarkdown.ToMarkdown(Parse(Source));

  Assert.AreEqual(Source, Written);
end;

procedure TFrontMatterParserTests.ToMarkdown_FrontMatter_ReadsBackTheSameText;
begin
  const Original = FrontMatterOf(Lines('---\n  odd:   spacing  \n\tkey: "x"\n...\nBody'));

  const Written = TMarkdown.ToMarkdown(Parse(Lines('---\n  odd:   spacing  \n\tkey: "x"\n...\nBody')));
  const Reread = FrontMatterOf(Written);

  Assert.AreEqual(Original.Literal, Reread.Literal);
  Assert.AreEqual(Original.ClosingFence, Reread.ClosingFence);
end;

procedure TFrontMatterParserTests.IncrementalParser_StreamedDocument_MatchesTheWholeParse(const ChunkLength: Integer);
begin
  var Body := '';
  for var Index := 1 to 40 do
  begin
    Body := Body + Format('Paragraph %d with some words.\n\n', [Index]);
  end;
  const Source = Lines('---\ntitle: Hello\ntags:\n  - a\n---\n# Heading\n\n' + Body);

  const Expected = Html(Source);

  Assert.AreEqual(Expected, StreamedHtml(Source, ChunkLength));
  Assert.IsFalse(Expected.Contains('title'), 'The front matter should not reach the HTML');
end;

procedure TFrontMatterParserTests.IncrementalParser_DashesLaterInTheDocument_ReadAsCommonMark;
begin
  var Body := '';
  for var Index := 1 to 40 do
  begin
    Body := Body + Format('Paragraph %d with some words.\n\n', [Index]);
  end;
  const Source = Lines(Body + '---\nkey: value\n---\n\nEnd\n');

  Assert.AreEqual(CommonMarkHtml(Source), StreamedHtml(Source, 5));
end;

procedure TFrontMatterParserTests.TryFind_DocumentWithFrontMatter_FindsIt;
begin
  var FrontMatter: IMarkdownFrontMatter;
  const Found = TMarkdownFrontMatter.TryFind(Parse(Lines(SampleSource)), FrontMatter);

  Assert.IsTrue(Found);
  Assert.AreEqual(Lines(SampleYaml), FrontMatter.Literal);
end;

procedure TFrontMatterParserTests.TryFind_DocumentWithoutFrontMatter_FindsNothing;
begin
  var FrontMatter: IMarkdownFrontMatter;
  const Found = TMarkdownFrontMatter.TryFind(Parse('# Only a heading'), FrontMatter);

  Assert.IsFalse(Found);
  Assert.IsNull(FrontMatter);
end;

procedure TFrontMatterParserTests.ToHtml_FrontMatterTable_WritesARowPerKey;
begin
  const Pipeline = TMarkdownPipeline.Create.UseGfm.Use(TFrontMatterExtension.Create).FrontMatterTable.Build;
  const Expected = Lines('<table class="front-matter">\n<tbody>\n<tr>\n<th>title</th>\n<td>A &amp; B</td>\n' +
    '</tr>\n<tr>\n<th>tags</th>\n<td><ul><li>x</li><li>&lt;y&gt;</li></ul></td>\n</tr>\n</tbody>\n</table>\n' +
    '<p>Body</p>');

  const Actual = Pipeline.ToHtml(Lines('---\ntitle: A & B\ntags: [x, "<y>"]\n---\nBody'));

  Assert.AreEqual(Expected, Actual.Trim);
end;

procedure TFrontMatterParserTests.ToHtml_FrontMatterTableUnsupportedYaml_WritesTheYamlAsCode;
begin
  const Pipeline = TMarkdownPipeline.Create.UseGfm.Use(TFrontMatterExtension.Create).FrontMatterTable.Build;
  const Expected = Lines('<pre><code class="language-yaml">author:\n  name: &lt;Ann&gt;\n</code></pre>\n<p>Body</p>');

  const Actual = Pipeline.ToHtml(Lines('---\nauthor:\n  name: <Ann>\n---\nBody'));

  Assert.AreEqual(Expected, Actual.Trim);
end;

procedure TFrontMatterParserTests.ToHtml_FrontMatterTableEmptyBlock_WritesNothing;
begin
  const Pipeline = TMarkdownPipeline.Create.UseGfm.Use(TFrontMatterExtension.Create).FrontMatterTable.Build;

  const Actual = Pipeline.ToHtml(Lines('---\n# only a comment\n---\nBody'));

  Assert.AreEqual('<p>Body</p>', Actual.Trim);
end;

procedure TFrontMatterParserTests.ToHtml_FrontMatterTableWithoutTheExtension_ReadsAsCommonMark;
begin
  const Pipeline = TMarkdownPipeline.Create.UseGfm.FrontMatterTable.Build;
  const Source = Lines(SampleSource);

  Assert.AreEqual(CommonMarkHtml(Source), Pipeline.ToHtml(Source));
end;

// The first frozen segment is the start of the document. An edit that removes
// it whole makes the next one the start, and that one must be read again.
procedure TFrontMatterParserTests.IncrementalParser_EditDeletesTheFirstSegment_ReadsTheNextAsTheStart;
begin
  const Opening = StringOfChar('a', 5000) + Lines('\n\n');
  var Rest := Lines('---\nkey: value\n---\n\n');
  for var Index := 1 to 5 do
  begin
    Rest := Rest + Format(Lines('Paragraph %d\n\n'), [Index]);
  end;

  const Pipeline = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
  const Parser = TMarkdownIncrementalParser.CreateParser(Pipeline);
  Parser.Append(Opening + Rest);
  Parser.ToHtml;

  Parser.ReplaceRange(1, Length(Opening), '');

  Assert.AreEqual(Html(Rest), Parser.ToHtml);
end;

{ TFrontMatterHighlighterTests }

class function TFrontMatterHighlighterTests.TokenKindsPerLine(const Text: string;
                                                             const Extensions: TMarkdownSyntaxExtensions): string;
begin
  var Lines: TArray<string> := [];

  const Highlighter = TMarkdownSourceHighlighter.Create;
  try
    Highlighter.SyntaxExtensions := Extensions;

    var State := Highlighter.InitialStateFor(Text);
    for var Line in Text.Split([LineFeed]) do
    begin
      const Tokenized = Highlighter.TokenizeLine(Line, State);
      State := Tokenized.NextState;

      var Kinds: TArray<string> := [];
      for var Token in Tokenized.Tokens do
      begin
        Kinds := Kinds + [TRttiEnumerationType.GetName<TMarkdownSourceTokenKind>(Token.Kind)];
      end;

      Lines := Lines + [string.Join(' ', Kinds)];
    end;
  finally
    Highlighter.Free;
  end;

  Result := string.Join('|', Lines);
end;

procedure TFrontMatterHighlighterTests.TokenizeLine_FrontMatter_ColoursTheBlockAsCode;
begin
  const Actual = TokenKindsPerLine(Document, [TMarkdownSyntaxExtension.FrontMatter]);

  Assert.AreEqual('FrontMatterFence|FrontMatterKey FenceContent||FrontMatterFence|HeadingMarker HeadingText', Actual);
end;

procedure TFrontMatterHighlighterTests.TokenizeLine_ExtensionOff_ColoursMarkdown;
begin
  const Expected = TokenKindsPerLine(Document, []);

  const Actual = TokenKindsPerLine(Document, [TMarkdownSyntaxExtension.WikiLinks]);

  Assert.AreEqual(Expected, Actual);
  Assert.IsFalse(Actual.Contains('FrontMatter'), 'Without the extension no line colours as front matter');
end;

procedure TFrontMatterHighlighterTests.TokenizeLine_NoClosingFence_ColoursMarkdown;
begin
  const Text = '---'#10'title: x'#10'# Body';

  const Actual = TokenKindsPerLine(Text, [TMarkdownSyntaxExtension.FrontMatter]);

  Assert.AreEqual(TokenKindsPerLine(Text, []), Actual);
end;

procedure TFrontMatterHighlighterTests.TokenizeLine_DashesFurtherDown_ColoursMarkdown;
begin
  const Text = 'Body'#10'---'#10'title: x'#10'---';

  const Actual = TokenKindsPerLine(Text, [TMarkdownSyntaxExtension.FrontMatter]);

  Assert.AreEqual(TokenKindsPerLine(Text, []), Actual);
end;

{ TFrontMatterPropertiesTests }

class function TFrontMatterPropertiesTests.Lines(const Text: string): string;
begin
  Result := Text.Replace(EscapedLineFeed, LineFeed);
end;

class function TFrontMatterPropertiesTests.Read(const Yaml: string): TArray<TMarkdownFrontMatterProperty>;
begin
  if not TMarkdownFrontMatter.TryReadProperties(Lines(Yaml), Result) then
    Assert.Fail('The properties should have been read');
end;

// key=value for a single value, key=[a|b] for a list, properties apart by ;.
class function TFrontMatterPropertiesTests.Describe(const Properties: TArray<TMarkdownFrontMatterProperty>): string;
begin
  var Parts: TArray<string> := [];

  for var Entry in Properties do
  begin
    var Value := string.Join('|', Entry.Values);
    if Entry.IsList then
      Value := Format('[%s]', [Value]);

    Parts := Parts + [Format('%s=%s', [Entry.Key, Value])];
  end;

  Result := string.Join(';', Parts);
end;

procedure TFrontMatterPropertiesTests.TryReadProperties_Supported_ReadsThem(const Yaml, Expected: string);
begin
  const Properties = Read(Yaml);

  Assert.AreEqual(Expected, Describe(Properties));
end;

procedure TFrontMatterPropertiesTests.TryReadProperties_Unsupported_AnswersFalse(const Yaml: string);
begin
  var Properties: TArray<TMarkdownFrontMatterProperty>;

  const IsRead = TMarkdownFrontMatter.TryReadProperties(Lines(Yaml), Properties);

  Assert.IsFalse(IsRead);
end;

procedure TFrontMatterPropertiesTests.TryReadProperties_Offsets_PointAtKeyAndValues;
begin
  const Yaml = Lines('title: Hello\ntags: [a, b]\nlist:\n  - x\n');

  const Properties = Read(Yaml);

  Assert.AreEqual(3, Integer(Length(Properties)));
  Assert.AreEqual('title', Copy(Yaml, Properties[0].KeyOffset + 1, 5));
  Assert.AreEqual('Hello', Copy(Yaml, Properties[0].ValueOffsets[0] + 1, 5));
  Assert.AreEqual('tags', Copy(Yaml, Properties[1].KeyOffset + 1, 4));
  Assert.AreEqual('a', Copy(Yaml, Properties[1].ValueOffsets[0] + 1, 1));
  Assert.AreEqual('b', Copy(Yaml, Properties[1].ValueOffsets[1] + 1, 1));
  Assert.AreEqual('x', Copy(Yaml, Properties[2].ValueOffsets[0] + 1, 1));
end;

procedure TFrontMatterPropertiesTests.TryReadProperties_TrueOrFalse_IsACheckbox(const Yaml: string;
                                                                              const IsCheckbox, IsChecked: Boolean);
begin
  const Properties = Read(Yaml);

  Assert.AreEqual(IsCheckbox, Properties[0].IsCheckbox);
  Assert.AreEqual(IsChecked, Properties[0].IsChecked);
end;

{ TFrontMatterLayoutTests }

procedure TFrontMatterLayoutTests.Setup;
begin
  FTheme := TMarkdownTheme.CreateLight;
  FMeasurer := TFakeTextMeasurer.Create;
end;

procedure TFrontMatterLayoutTests.TearDown;
begin
  FMeasurer := nil;
  FTheme.Free;
end;

function TFrontMatterLayoutTests.LayoutOf(const Markdown: string): IMarkdownDisplayList;
begin
  const Document = TMarkdown.Parse(Markdown, TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);

  Result := TMarkdownLayoutEngine.LayoutDocument(Document, Width, FTheme, FMeasurer);
end;

class function TFrontMatterLayoutTests.RunShowing(const DisplayList: IMarkdownDisplayList;
                                                  const Text: string): IDisplayTextRun;
begin
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsShowing = (Supports(DisplayList.Items[Index], IDisplayTextRun, Run) and (Run.Text = Text));
    if IsShowing then
    begin
      Result := Run;
      Exit;
    end;
  end;

  Assert.Fail(Format('No text run shows "%s"', [Text]));
  Result := nil;
end;

class function TFrontMatterLayoutTests.CountChips(const DisplayList: IMarkdownDisplayList;
                                                  const Node: IMarkdownNode): Integer;
begin
  Result := 0;

  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    const Item = DisplayList.Items[Index];
    const IsChip = ((Item.Kind = TDisplayItemKind.Rectangle) and (Item.Node = Node));
    if IsChip then
      Inc(Result);
  end;
end;

class function TFrontMatterLayoutTests.ShowsTextContaining(const DisplayList: IMarkdownDisplayList;
                                                           const Text: string): Boolean;
begin
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsShowing = (Supports(DisplayList.Items[Index], IDisplayTextRun, Run) and Run.Text.Contains(Text));
    if IsShowing then
    begin
      Result := True;
      Exit;
    end;
  end;

  Result := False;
end;

class function TFrontMatterLayoutTests.CenterOf(const Run: IDisplayTextRun): TLayoutPointF;
begin
  const Bounds = Run.Bounds;

  Result := TLayoutPointF.Create((Bounds.Left + Bounds.Right) / 2, (Bounds.Top + Bounds.Bottom) / 2);
end;

procedure TFrontMatterLayoutTests.Layout_Properties_PutsKeyLeftOfValueOnOneRow;
begin
  const DisplayList = LayoutOf(Properties);

  const Key = RunShowing(DisplayList, 'title');
  const Value = RunShowing(DisplayList, 'Hello');

  Assert.IsTrue(Key.Bounds.Right < Value.Bounds.Left, 'The value should stand right of the key');
  Assert.AreEqual(Double(Key.Bounds.Top), Double(Value.Bounds.Top), 0.01);
  Assert.IsFalse(ShowsTextContaining(DisplayList, '---'), 'The fences should not show');
end;

procedure TFrontMatterLayoutTests.Layout_Properties_DrawsTheKeyInTheColourOfQuotedText;
begin
  const DisplayList = LayoutOf(Properties);

  Assert.AreEqual(FTheme.BlockQuoteTextColor, RunShowing(DisplayList, 'title').Color);
  Assert.AreEqual(FTheme.TextColor, RunShowing(DisplayList, 'Hello').Color);
end;

procedure TFrontMatterLayoutTests.Layout_List_ShowsEveryItemOnAChip;
begin
  const DisplayList = LayoutOf(Properties);

  const Alpha = RunShowing(DisplayList, 'alpha');
  const Beta = RunShowing(DisplayList, 'beta');

  Assert.IsTrue(Alpha.Bounds.Right < Beta.Bounds.Left, 'The items should stand side by side');
  Assert.AreEqual(2, CountChips(DisplayList, Alpha.Node));
end;

procedure TFrontMatterLayoutTests.Layout_Rows_StandBelowEachOther;
begin
  const DisplayList = LayoutOf(Properties);

  const Title = RunShowing(DisplayList, 'title');
  const Tags = RunShowing(DisplayList, 'tags');
  const Body = RunShowing(DisplayList, 'Body');

  Assert.IsTrue(Tags.Bounds.Top >= Title.Bounds.Bottom, 'The second row should start below the first');
  Assert.AreEqual(Double(Title.Bounds.Left), Double(Tags.Bounds.Left), 0.01);
  Assert.IsTrue(Body.Bounds.Top >= Tags.Bounds.Bottom, 'The body should follow the properties');
end;

procedure TFrontMatterLayoutTests.Layout_Properties_RunsMapOntoTheirSourceLine;
begin
  const DisplayList = LayoutOf(Properties);

  const Value = RunShowing(DisplayList, 'beta');
  const FrontMatter = Value.Node as IMarkdownFrontMatter;

  Assert.AreEqual('beta', Copy(FrontMatter.Literal, Value.StartOffset + 1, 4));
end;

procedure TFrontMatterLayoutTests.Layout_LongValue_WrapsInsideTheBlock;
begin
  const LongValue = string.Join(' ', TArray<string>.Create('word', 'word', 'word', 'word', 'word', 'word', 'word',
    'word', 'word', 'word', 'word', 'word', 'word', 'word', 'word', 'word'));
  const DisplayList = LayoutOf(Format('---'#10'note: %s'#10'---'#10, [LongValue]));

  var Lines := 0;
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    if Supports(DisplayList.Items[Index], IDisplayTextRun, Run) and Run.Text.StartsWith('word') then
    begin
      Inc(Lines);
      Assert.IsTrue(Run.Bounds.Right <= Width, 'A wrapped line should stay inside the block');
    end;
  end;

  Assert.IsTrue(Lines > 1, 'The value should wrap');
end;

procedure TFrontMatterLayoutTests.Layout_UnsupportedYaml_ShowsTheRawText;
begin
  const DisplayList = LayoutOf('---'#10'author:'#10'  name: Ann'#10'---'#10'Body');

  Assert.IsNotNull(RunShowing(DisplayList, 'author:'));
  Assert.IsNotNull(RunShowing(DisplayList, '  name: Ann'));
end;

procedure TFrontMatterLayoutTests.Layout_EmptyBlock_TakesNoRoom;
begin
  const WithFrontMatter = RunShowing(LayoutOf('---'#10'---'#10'Body'), 'Body');
  const Without = RunShowing(LayoutOf('Body'), 'Body');

  Assert.AreEqual(Double(Without.Bounds.Top), Double(WithFrontMatter.Bounds.Top), 0.01);
end;

procedure TFrontMatterLayoutTests.SelectedText_Properties_CopiesKeyTabValue;
begin
  const Model = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Model.SetViewport(Width, Height);
    Model.Pipeline := TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
    Model.Text := Properties;

    Model.SelectAll;

    const Expected = 'title'#9'Hello'#13#10'tags'#9'alpha'#9'beta'#13#10#13#10'Body';
    Assert.AreEqual(Expected, Model.SelectedText);
  finally
    Model.Free;
  end;
end;

procedure TFrontMatterLayoutTests.SelectedMarkdown_Value_TakesTheWholeBlock;
begin
  const Model = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Model.SetViewport(Width, Height);
    Model.Pipeline := TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
    Model.Text := Properties;

    Model.SelectWordAt(CenterOf(RunShowing(Model.DisplayList, 'Hello')));

    const Expected = '---'#13#10'title: Hello'#13#10'tags: [alpha, beta]'#13#10'---';
    Assert.AreEqual(Expected, Model.SelectedMarkdown);
  finally
    Model.Free;
  end;
end;

procedure TFrontMatterLayoutTests.CodeBlockRegions_Properties_OfferNoCopyButton;
begin
  const Model = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Model.SetViewport(Width, Height);
    Model.Pipeline := TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
    Model.Text := Properties;

    Assert.AreEqual(0, Integer(Length(Model.CodeBlockRegions)));
  finally
    Model.Free;
  end;
end;

procedure TFrontMatterLayoutTests.CodeBlockRegions_RawFrontMatter_OffersTheCopyButton;
begin
  const Model = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Model.SetViewport(Width, Height);
    Model.Pipeline := TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
    Model.Text := '---'#10'author:'#10'  name: Ann'#10'---'#10'Body';

    Assert.AreEqual(1, Integer(Length(Model.CodeBlockRegions)));
  finally
    Model.Free;
  end;
end;

procedure TFrontMatterLayoutTests.SourceLineOf_ValueRun_IsTheLineOfTheProperty;
begin
  const Model = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Model.SetViewport(Width, Height);
    Model.Pipeline := TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
    Model.Text := Properties;

    const Beta = RunShowing(Model.DisplayList, 'beta');
    const Line = Model.ScrollOffsetToSourceLine(Beta.Bounds.Top);

    Assert.AreEqual(2, Line, 'tags stands on the third line, counted from 0');
  finally
    Model.Free;
  end;
end;

procedure TFrontMatterLayoutTests.Layout_TrueOrFalse_ShowsACheckbox;
begin
  const DisplayList = LayoutOf('---'#10'done: true'#10'open: FALSE'#10'---');

  var Checked: TArray<Boolean> := [];
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Checkbox: IDisplayCheckbox;
    if Supports(DisplayList.Items[Index], IDisplayCheckbox, Checkbox) then
    begin
      Checked := Checked + [Checkbox.Checked];
      Assert.IsTrue(Supports(Checkbox.Node, IMarkdownFrontMatter), 'The checkbox belongs to the front matter');
    end;
  end;

  Assert.AreEqual(2, Integer(Length(Checked)));
  Assert.IsTrue(Checked[0]);
  Assert.IsFalse(Checked[1]);
  Assert.AreEqual(TDisplayTextRunRole.Source, RunShowing(DisplayList, 'true').Role);
end;

procedure TFrontMatterLayoutTests.Layout_QuotedTrue_ShowsText;
begin
  const DisplayList = LayoutOf('---'#10'done: "true"'#10'---');

  Assert.AreEqual(TDisplayTextRunRole.Text, RunShowing(DisplayList, 'true').Role);
end;

procedure TFrontMatterLayoutTests.SelectedText_Checkbox_CopiesTheValue;
begin
  const Model = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Model.SetViewport(Width, Height);
    Model.Pipeline := TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
    Model.Text := '---'#10'done: true'#10'---'#10'Body';

    Model.SelectAll;

    Assert.AreEqual('done'#9'true'#13#10#13#10'Body', Model.SelectedText);
  finally
    Model.Free;
  end;
end;

end.
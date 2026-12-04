unit Markdown4D.Extensions.WikiLinks.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Editor.Highlighter;

type
  [TestFixture]
  TWikiLinkExtensionTests = class
  private
    const
      CaseSeparator = '~';
      LineBreak = #10;
      RepeatCount = 20000;
      RepeatScalingCount = 40000;
      RepeatBudgetMilliseconds = 500.0;
      RepeatScalingRatioBudget = 3.0;
    class function Parse(const Markdown: string): IMarkdownDocument; static;
    class function Html(const Markdown: string): string; static;
    class function FirstWikiLink(const Markdown: string): IMarkdownWikiLink; static;
    class function ShownText(const Link: IMarkdownNode): string; static;
    class function HasLink(const Node: IMarkdownNode): Boolean; static;
    class function CountLinks(const Node: IMarkdownNode): Integer; static;
    class function FirstCellOfBodyRow(const Markdown: string): IMarkdownNode; static;
    class function TokenKinds(const Line: string; const WikiLinks: Boolean): string; static;
    class function Repeated(const Piece: string; const Count: Integer): string; static;
    class function ParseMilliseconds(const Markdown: string): Double; static;

  public
    [Test]
    [TestCase('Target', '[[note]]~<p><a href="note" class="wikilink">note</a></p>', CaseSeparator)]
    [TestCase('Text', '[[note|text]]~<p><a href="note" class="wikilink">text</a></p>', CaseSeparator)]
    [TestCase('Heading', '[[note#My heading]]~<p><a href="note#my-heading" class="wikilink">note &gt; My heading</a></p>', CaseSeparator)]
    [TestCase('HeadingAndText', '[[note#My heading|text]]~<p><a href="note#my-heading" class="wikilink">text</a></p>', CaseSeparator)]
    [TestCase('OwnHeading', '[[#My heading]]~<p><a href="#my-heading" class="wikilink">My heading</a></p>', CaseSeparator)]
    [TestCase('Path', '[[folder/A note]]~<p><a href="folder/A%20note" class="wikilink">folder/A note</a></p>', CaseSeparator)]
    [TestCase('EmptyText', '[[note|]]~<p><a href="note" class="wikilink">note</a></p>', CaseSeparator)]
    [TestCase('PipeInText', '[[note|a|b]]~<p><a href="note" class="wikilink">a|b</a></p>', CaseSeparator)]
    [TestCase('InEmphasis', '*[[note]]*~<p><em><a href="note" class="wikilink">note</a></em></p>', CaseSeparator)]
    [TestCase('InText', 'see [[note]].~<p>see <a href="note" class="wikilink">note</a>.</p>', CaseSeparator)]
    [TestCase('TwoInARow', '[[a]][[b]]~<p><a href="a" class="wikilink">a</a><a href="b" class="wikilink">b</a></p>', CaseSeparator)]
    [TestCase('ExtraCloser', '[[a]]]~<p><a href="a" class="wikilink">a</a>]</p>', CaseSeparator)]
    [TestCase('InnerOfNested', '[[a [[b]] c]]~<p>[[a <a href="b" class="wikilink">b</a> c]]</p>', CaseSeparator)]
    [TestCase('EscapedPipe', '[[note\|text]]~<p><a href="note" class="wikilink">text</a></p>', CaseSeparator)]
    procedure ToHtml_WikiLink_WritesAnAnchorWithTheClass(const Markdown, Expected: string);

    [Test]
    [TestCase('Empty', '[[]]')]
    [TestCase('OnlyPipe', '[[|]]')]
    [TestCase('OnlyText', '[[|a]]')]
    [TestCase('OnlyHeadingMark', '[[#]]')]
    [TestCase('OnlyBlanks', '[[  ]]')]
    [TestCase('Unclosed', '[[a')]
    [TestCase('UnclosedWithText', '[[a|b')]
    [TestCase('HalfClosed', '[[a]')]
    [TestCase('CloserInTarget', '[[a]b]]')]
    [TestCase('Embed', '![[embed]]')]
    procedure ToHtml_NotAWikiLink_StaysText(const Markdown: string);

    [Test]
    procedure ToHtml_EscapedOpener_StaysText;

    [Test]
    procedure ToHtml_LineBreakInside_StaysText;

    [Test]
    procedure ToHtml_InCodeSpan_StaysCode;

    [Test]
    procedure ToHtml_InCodeBlock_StaysCode;

    [Test]
    procedure ToHtml_ExtensionOff_StaysText;

    [Test]
    procedure ToHtml_ReferenceWithTheSameName_ExtensionOffKeepsTheReferenceLink;

    [Test]
    procedure ToHtml_ReferenceWithTheSameName_ExtensionOnMakesAWikiLink;

    [Test]
    procedure Parse_TargetHeadingAndText_AreToldApart;

    [Test]
    procedure Parse_BlanksAroundTheParts_AreTrimmed;

    [Test]
    procedure Parse_PathWithFolders_KeepsTheTargetAsWritten;

    [Test]
    procedure Parse_WikiLink_IsALinkNodeOverItsWholeSource;

    [Test]
    procedure Parse_WikiLinkWithText_MapsTheShownTextOntoItsSource;

    [Test]
    procedure Parse_OrdinaryLink_IsNoWikiLink;

    [Test]
    procedure Parse_TocMarker_StillStandsInTheTableOfContents;

    [Test]
    procedure Parse_PipeInTableCell_ExtensionOnKeepsTheLinkWhole;

    [Test]
    procedure Parse_PipeInTableCell_ExtensionOffSplitsTheCell;

    [Test]
    procedure Parse_EscapedPipeInTableCell_MakesTheSameLink;

    [Test]
    [TestCase('Target', '[[note]]')]
    [TestCase('Text', '[[note|text]]')]
    [TestCase('Heading', '[[note#My heading]]')]
    [TestCase('HeadingAndText', '[[note#My heading|text]]')]
    [TestCase('OwnHeading', '[[#My heading]]')]
    [TestCase('Path', '[[2. Projects/Software/Big plan|Big plan]]')]
    [TestCase('InText', 'see [[note|text]] and [[other]] there')]
    procedure ToMarkdown_WikiLink_WritesTheSourceBack(const Markdown: string);

    [Test]
    procedure ToMarkdown_WikiLinkInTable_EscapesThePipe;

    [Test]
    procedure IncrementalParser_WithTheExtension_ReadsWikiLinks;

    [Test]
    procedure SelectedMarkdown_AllShownText_TakesTheLinkWhole;

    [Test]
    procedure SelectedMarkdown_PartOfShownText_TakesOnlyThatPart;

    [Test]
    procedure Highlighter_ExtensionOn_ColoursTargetAndText;

    [Test]
    procedure Highlighter_ExtensionOnWithoutText_ColoursTheTargetAsText;

    [Test]
    procedure Highlighter_ExtensionOff_LeavesItPlain;

    [Test]
    [TestCase('EmptyText', '[[a|]]')]
    [TestCase('Opener', '[[')]
    [TestCase('UnclosedTarget', '[[a|')]
    [TestCase('HalfClosed', '[[a]')]
    procedure Parse_RepeatedPiece_StaysUnderBudget(const Piece: string);

    [Test]
    [TestCase('EmptyText', '[[a|]]')]
    [TestCase('Opener', '[[')]
    [TestCase('UnclosedTarget', '[[a|')]
    procedure Parse_RepeatedPiece_ScalingRatioStaysUnderBudget(const Piece: string);

    [Test]
    procedure Parse_RepeatedWikiLink_MakesOneNodeEach;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.Rtti,
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Extensions.Toc,
  Markdown4D.Parser.Incremental,
  Markdown4D.Layout.SelectedMarkdown;

class function TWikiLinkExtensionTests.Parse(const Markdown: string): IMarkdownDocument;
begin
  Result := TMarkdown.Parse(Markdown, TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);
end;

class function TWikiLinkExtensionTests.Html(const Markdown: string): string;
begin
  const Pipeline = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);

  Result := Pipeline.ToHtml(Markdown).TrimRight;
end;

class function TWikiLinkExtensionTests.FirstWikiLink(const Markdown: string): IMarkdownWikiLink;
begin
  const Paragraph = Parse(Markdown).Children[0];

  if not Supports(Paragraph.Children[0], IMarkdownWikiLink, Result) then
    Assert.Fail('The paragraph does not start with a wiki link');
end;

class function TWikiLinkExtensionTests.ShownText(const Link: IMarkdownNode): string;
begin
  Result := (Link.Children[0] as IMarkdownText).Literal;
end;

class function TWikiLinkExtensionTests.HasLink(const Node: IMarkdownNode): Boolean;
begin
  Result := (CountLinks(Node) > 0);
end;

class function TWikiLinkExtensionTests.CountLinks(const Node: IMarkdownNode): Integer;
begin
  Result := 0;

  if Node.Kind = TMarkdownNodeKind.Link then
    Inc(Result);

  for var Index := 0 to Node.ChildCount - 1 do
  begin
    Result := Result + CountLinks(Node.Children[Index]);
  end;
end;

class function TWikiLinkExtensionTests.FirstCellOfBodyRow(const Markdown: string): IMarkdownNode;
begin
  const Table = Parse(Markdown).Children[0];
  const BodyRow = Table.Children[1];

  Result := BodyRow.Children[0];
end;

class function TWikiLinkExtensionTests.TokenKinds(const Line: string; const WikiLinks: Boolean): string;
begin
  Result := '';

  const Highlighter = TMarkdownSourceHighlighter.Create;
  try
    if WikiLinks then
      Highlighter.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];

    const Tokenized = Highlighter.TokenizeLine(Line, Highlighter.InitialState);
    for var Token in Tokenized.Tokens do
    begin
      Result := Result + TRttiEnumerationType.GetName<TMarkdownSourceTokenKind>(Token.Kind) + ' ';
    end;
  finally
    Highlighter.Free;
  end;
end;

class function TWikiLinkExtensionTests.Repeated(const Piece: string; const Count: Integer): string;
begin
  const Builder = TStringBuilder.Create(Length(Piece) * Count);
  try
    for var Index := 1 to Count do
    begin
      Builder.Append(Piece);
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TWikiLinkExtensionTests.ParseMilliseconds(const Markdown: string): Double;
begin
  const Watch = TStopwatch.StartNew;
  Parse(Markdown);

  Result := Watch.Elapsed.TotalMilliseconds;
end;

procedure TWikiLinkExtensionTests.ToHtml_WikiLink_WritesAnAnchorWithTheClass(const Markdown, Expected: string);
begin
  const Actual = Html(Markdown);

  Assert.AreEqual(Expected, Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_NotAWikiLink_StaysText(const Markdown: string);
begin
  const Expected = Format('<p>%s</p>', [Markdown]);

  const Actual = Html(Markdown);

  Assert.AreEqual(Expected, Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_EscapedOpener_StaysText;
begin
  const Actual = Html('\[[note]]');

  Assert.AreEqual('<p>[[note]]</p>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_LineBreakInside_StaysText;
begin
  const Actual = Html('[[note' + LineBreak + 'more]]');

  Assert.AreEqual('<p>[[note' + LineBreak + 'more]]</p>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_InCodeSpan_StaysCode;
begin
  const Actual = Html('`[[note|text]]`');

  Assert.AreEqual('<p><code>[[note|text]]</code></p>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_InCodeBlock_StaysCode;
begin
  const Actual = Html('```' + LineBreak + '[[note]]' + LineBreak + '```');

  Assert.AreEqual('<pre><code>[[note]]' + LineBreak + '</code></pre>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_ExtensionOff_StaysText;
begin
  const Actual = TMarkdown.ToHtml('[[note|text]]', TMarkdownDialect.Gfm).TrimRight;

  Assert.AreEqual('<p>[[note|text]]</p>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_ReferenceWithTheSameName_ExtensionOffKeepsTheReferenceLink;
begin
  const Actual = TMarkdown.ToHtml('[[a]]' + LineBreak + LineBreak + '[a]: /url', TMarkdownDialect.Gfm).TrimRight;

  Assert.AreEqual('<p>[<a href="/url">a</a>]</p>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_ReferenceWithTheSameName_ExtensionOnMakesAWikiLink;
begin
  const Actual = Html('[[a]]' + LineBreak + LineBreak + '[a]: /url');

  Assert.AreEqual('<p><a href="a" class="wikilink">a</a></p>', Actual);
end;

procedure TWikiLinkExtensionTests.Parse_TargetHeadingAndText_AreToldApart;
begin
  const Link = FirstWikiLink('[[note#My heading|text]]');

  Assert.AreEqual('note', Link.Target);
  Assert.AreEqual('My heading', Link.Heading);
  Assert.AreEqual('text', Link.Text);
  Assert.AreEqual('note#my-heading', Link.Destination);
  Assert.AreEqual('text', ShownText(Link));
end;

procedure TWikiLinkExtensionTests.Parse_BlanksAroundTheParts_AreTrimmed;
begin
  const Link = FirstWikiLink('[[  note # heading |  text  ]]');

  Assert.AreEqual('note', Link.Target);
  Assert.AreEqual('heading', Link.Heading);
  Assert.AreEqual('text', Link.Text);
end;

procedure TWikiLinkExtensionTests.Parse_PathWithFolders_KeepsTheTargetAsWritten;
begin
  const Link = FirstWikiLink('[[2. Projects/Software/Big plan|Big plan]]');

  Assert.AreEqual('2. Projects/Software/Big plan', Link.Target);
  Assert.AreEqual('', Link.Heading);
  Assert.AreEqual('Big plan', ShownText(Link));
end;

procedure TWikiLinkExtensionTests.Parse_WikiLink_IsALinkNodeOverItsWholeSource;
begin
  const Source = 'see [[note|text]]';

  const Paragraph = Parse(Source).Children[0];
  const Link = Paragraph.Children[1];

  Assert.AreEqual(TMarkdownNodeKind.Link, Link.Kind);
  Assert.AreEqual('[[note|text]]', Copy(Source, Link.Segment.StartOffset, Link.Segment.Length));
end;

procedure TWikiLinkExtensionTests.Parse_WikiLinkWithText_MapsTheShownTextOntoItsSource;
begin
  const Source = '[[note| text ]]';

  const Link = FirstWikiLink(Source);
  const Shown = Link.Children[0].Segment;

  Assert.AreEqual('text', Copy(Source, Shown.StartOffset, Shown.Length));
end;

procedure TWikiLinkExtensionTests.Parse_OrdinaryLink_IsNoWikiLink;
begin
  const Paragraph = Parse('[text](note)').Children[0];

  Assert.AreEqual(TMarkdownNodeKind.Link, Paragraph.Children[0].Kind);
  Assert.IsFalse(Supports(Paragraph.Children[0], IMarkdownWikiLink));
end;

procedure TWikiLinkExtensionTests.Parse_TocMarker_StillStandsInTheTableOfContents;
begin
  const Document = Parse('[[_TOC_]]' + LineBreak + LineBreak + '# One');

  var Contents: IMarkdownNode;
  Assert.IsTrue(TMarkdownTocMarkers.TryGetContents(Document.Children[0], Contents));
end;

procedure TWikiLinkExtensionTests.Parse_PipeInTableCell_ExtensionOnKeepsTheLinkWhole;
begin
  const Cell = FirstCellOfBodyRow('| a | b |' + LineBreak + '|---|---|' + LineBreak + '| [[note|text]] | x |');

  var Link: IMarkdownWikiLink;
  Assert.IsTrue(Supports(Cell.Children[0], IMarkdownWikiLink, Link));
  Assert.AreEqual('note', Link.Target);
  Assert.AreEqual('text', Link.Text);
end;

procedure TWikiLinkExtensionTests.Parse_PipeInTableCell_ExtensionOffSplitsTheCell;
begin
  const Source = '| a | b |' + LineBreak + '|---|---|' + LineBreak + '| [[note|text]] | x |';

  const Table = TMarkdown.Parse(Source, TMarkdownDialect.Gfm).Children[0];
  const BodyRow = Table.Children[1];
  const SecondCell = BodyRow.Children[1];

  Assert.IsFalse(HasLink(BodyRow));
  Assert.AreEqual('text', (SecondCell.Children[0] as IMarkdownText).Literal);
end;

procedure TWikiLinkExtensionTests.Parse_EscapedPipeInTableCell_MakesTheSameLink;
begin
  const Cell = FirstCellOfBodyRow('| a |' + LineBreak + '|---|' + LineBreak + '| [[note\|text]] |');

  var Link: IMarkdownWikiLink;
  Assert.IsTrue(Supports(Cell.Children[0], IMarkdownWikiLink, Link));
  Assert.AreEqual('note', Link.Target);
  Assert.AreEqual('text', Link.Text);
end;

procedure TWikiLinkExtensionTests.ToMarkdown_WikiLink_WritesTheSourceBack(const Markdown: string);
begin
  const Document = Parse(Markdown);

  const Actual = TMarkdown.ToMarkdown(Document).TrimRight;

  Assert.AreEqual(Markdown, Actual);
end;

procedure TWikiLinkExtensionTests.ToMarkdown_WikiLinkInTable_EscapesThePipe;
begin
  const Document = Parse('| a |' + LineBreak + '|---|' + LineBreak + '| [[note|text]] |');

  const Written = TMarkdown.ToMarkdown(Document);
  const Cell = FirstCellOfBodyRow(Written);

  Assert.Contains(Written, '[[note\|text]]');
  Assert.IsTrue(Supports(Cell.Children[0], IMarkdownWikiLink));
end;

procedure TWikiLinkExtensionTests.IncrementalParser_WithTheExtension_ReadsWikiLinks;
begin
  const Pipeline = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);
  const Parser = TMarkdownIncrementalParser.CreateParser(Pipeline);

  Parser.Append('see [[note|te');
  Parser.Append('xt]]');

  Assert.AreEqual('<p>see <a href="note" class="wikilink">text</a></p>', Parser.ToHtml.TrimRight);
end;

procedure TWikiLinkExtensionTests.SelectedMarkdown_AllShownText_TakesTheLinkWhole;
begin
  const Source = 'see [[note|text]] there';
  const Document = Parse(Source);
  const Shown = Document.Children[0].Children[1].Children[0].Segment;

  const Actual = TMarkdownSelectedSource.Extract(Source, Document, Shown);

  Assert.AreEqual('[[note|text]]', Actual);
end;

procedure TWikiLinkExtensionTests.SelectedMarkdown_PartOfShownText_TakesOnlyThatPart;
begin
  const Source = 'see [[note|text]] there';
  const Document = Parse(Source);
  const Shown = Document.Children[0].Children[1].Children[0].Segment;
  const Part = TMarkdownSegment.Create(Shown.StartOffset + 1, Shown.EndOffset - 1);

  const Actual = TMarkdownSelectedSource.Extract(Source, Document, Part);

  Assert.AreEqual('ex', Actual);
end;

procedure TWikiLinkExtensionTests.Highlighter_ExtensionOn_ColoursTargetAndText;
begin
  const Actual = TokenKinds('see [[note|text]]', True);

  Assert.AreEqual('Plain LinkBracket LinkUrl LinkBracket LinkText LinkBracket ', Actual);
end;

procedure TWikiLinkExtensionTests.Highlighter_ExtensionOnWithoutText_ColoursTheTargetAsText;
begin
  const Actual = TokenKinds('[[note]]', True);

  Assert.AreEqual('LinkBracket LinkText LinkBracket ', Actual);
end;

procedure TWikiLinkExtensionTests.Highlighter_ExtensionOff_LeavesItPlain;
begin
  const Actual = TokenKinds('see [[note|text]]', False);

  Assert.AreEqual('Plain ', Actual);
end;

procedure TWikiLinkExtensionTests.Parse_RepeatedPiece_StaysUnderBudget(const Piece: string);
begin
  const Source = Repeated(Piece, RepeatCount);

  const ElapsedMilliseconds = ParseMilliseconds(Source);

  const WithinBudget = (ElapsedMilliseconds < RepeatBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Parsing %d times "%s" took %.3f ms which exceeds the %.1f ms budget',
    [RepeatCount, Piece, ElapsedMilliseconds, RepeatBudgetMilliseconds]));
end;

// Guards the shape rather than the clock: twice as many pieces in one
// paragraph may take twice the work, not four times.
procedure TWikiLinkExtensionTests.Parse_RepeatedPiece_ScalingRatioStaysUnderBudget(const Piece: string);
begin
  const SmallSource = Repeated(Piece, RepeatCount);
  const LargeSource = Repeated(Piece, RepeatScalingCount);
  ParseMilliseconds(SmallSource);

  const SmallMilliseconds = ParseMilliseconds(SmallSource);
  const LargeMilliseconds = ParseMilliseconds(LargeSource);

  const WithinBudget = (LargeMilliseconds < SmallMilliseconds * RepeatScalingRatioBudget + 1);
  Assert.IsTrue(WithinBudget, Format('Parsing "%s" took %.3f ms for %d and %.3f ms for %d, more than %.1f times as long',
    [Piece, SmallMilliseconds, RepeatCount, LargeMilliseconds, RepeatScalingCount, RepeatScalingRatioBudget]));
end;

procedure TWikiLinkExtensionTests.Parse_RepeatedWikiLink_MakesOneNodeEach;
begin
  const Document = Parse(Repeated('[[a|]]', RepeatCount));

  const Paragraph = Document.Children[0];

  Assert.AreEqual(RepeatCount, Paragraph.ChildCount);
  Assert.AreEqual(RepeatCount, CountLinks(Paragraph));
end;

end.

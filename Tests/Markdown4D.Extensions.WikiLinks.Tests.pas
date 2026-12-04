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
      HighlighterLinkCount = 1000;
      HighlighterTailLength = 5000000;
      NoteTarget = 'note';
      NoteText = 'text';
      NoteWithText = '[[note|text]]';
      NoteWithEscapedPipe = '[[note\|text]]';
      LinkAfterWord = 'see [[note|text]]';
      LinkInSentence = 'see [[note|text]] there';
      OneColumnTableFormat = '| a |' + LineBreak + '|---|' + LineBreak + '| %s |';
      TwoColumnTableFormat = '| a | b |' + LineBreak + '|---|---|' + LineBreak + '| %s | x |';
      SameRowTwiceFormat = '%s' + LineBreak + '|---|---|' + LineBreak + '%0:s';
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
    class function TokenizeMilliseconds(const Line: string): Double; static;
    class function SourceOffsetOfShown(const Source: string; const Link: IMarkdownNode;
                                       const ShownIndex: Integer): Integer; static;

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
    [TestCase('SpecialCharactersInTarget', '[[a&b"<c>]]~<p><a href="a&amp;b%22%3Cc%3E" class="wikilink">a&amp;b&quot;&lt;c&gt;</a></p>', CaseSeparator)]
    [TestCase('SpecialCharactersInText', '[[a|x & <y> "z"]]~<p><a href="a" class="wikilink">x &amp; &lt;y&gt; &quot;z&quot;</a></p>', CaseSeparator)]
    [TestCase('UnsafeScheme', '[[javascript:alert(1)]]~<p><a href="" class="wikilink">javascript:alert(1)</a></p>', CaseSeparator)]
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
    [TestCase('ClosesAfter', '[[a `b]]`~<p>[[a <code>b]]</code></p>', CaseSeparator)]
    [TestCase('ClosesInside', '[[a `b` c]]~<p>[[a <code>b</code> c]]</p>', CaseSeparator)]
    [TestCase('NeverCloses', '[[a `b]]~<p><a href="a%20%60b" class="wikilink">a `b</a></p>', CaseSeparator)]
    procedure ToHtml_CodeSpanStartingInside_TakesPrecedence(const Markdown, Expected: string);

    [Test]
    procedure ToHtml_InCodeBlock_StaysCode;

    [Test]
    procedure ToHtml_WikiLinkInsideLinkText_DeactivatesTheOuterLink;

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
    [TestCase('BlankTarget', '| [[ |x]] | y |')]
    [TestCase('NoTarget', '| [[|x]] | y |')]
    [TestCase('OnlyHeadingMark', '| [[#|x]] | y |')]
    [TestCase('Embed', '| ![[a|b]] | y |')]
    [TestCase('EscapedOpener', '| \[[a|b]] | y |')]
    [TestCase('InsideCodeSpan', '| `[[` | `]]` |')]
    [TestCase('CodeSpanStartsInside', '| [[a `b|c]]` | y |')]
    procedure ToHtml_TableRowWithoutAWikiLink_ReadsAsWithTheExtensionOff(const Row: string);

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
    procedure ToMarkdown_PipeInTextInTable_ReadsBackTheSameLink;

    [Test]
    procedure IncrementalParser_WithTheExtension_ReadsWikiLinks;

    [Test]
    procedure PipelineFor_NoExtensions_IsTheDialectPipeline;

    [Test]
    procedure PipelineFor_SecondCall_ReturnsTheCachedPipeline;

    [Test]
    procedure SelectedMarkdown_AllShownText_TakesTheLinkWhole;

    [Test]
    procedure SelectedMarkdown_PartOfShownText_TakesOnlyThatPart;

    [Test]
    procedure SelectedMarkdown_AllOfABreadcrumb_TakesTheLinkWhole;

    [Test]
    [TestCase('Target', 'see [[Note#Head]]~1~8', CaseSeparator)]
    [TestCase('Separator', 'see [[Note#Head]]~4~11', CaseSeparator)]
    [TestCase('Heading', 'see [[Note#Head]]~8~13', CaseSeparator)]
    [TestCase('Escape', '[[n|a\*b]]~3~8', CaseSeparator)]
    [TestCase('Entity', '[[n|a&amp;b]]~6~11', CaseSeparator)]
    procedure SourceMapper_CharacterOfTheShownText_MapsOntoItsSource(const Source: string;
                                                                     const ShownIndex, Expected: Integer);

    [Test]
    procedure Highlighter_ExtensionOn_ColoursTargetAndText;

    [Test]
    procedure Highlighter_ExtensionOnWithoutText_ColoursTheTargetAsText;

    [Test]
    procedure Highlighter_ExtensionOff_LeavesItPlain;

    [Test]
    [TestCase('Blank', '[[ ]]')]
    [TestCase('NoTarget', '[[|x]]')]
    [TestCase('OnlyHeadingMark', '[[#]]')]
    [TestCase('TocMarker', '[[_TOC_]]')]
    [TestCase('Embed', '![[x]]')]
    [TestCase('EscapedOpener', '\[[x]]')]
    [TestCase('CodeSpanStartsInside', '[[a `b]]`')]
    procedure Highlighter_NotAWikiLink_ColoursAsWithTheExtensionOff(const Line: string);

    [Test]
    procedure Highlighter_WikiLinksBeforeALongTail_StaysUnderBudget;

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
  Markdown4D.Layout.SelectedMarkdown,
  Markdown4D.Layout.SourceMapping;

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
  var Names: TArray<string> := [];

  const Highlighter = TMarkdownSourceHighlighter.Create;
  try
    if WikiLinks then
      Highlighter.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];

    const Tokenized = Highlighter.TokenizeLine(Line, Highlighter.InitialState);
    for var Token in Tokenized.Tokens do
    begin
      const Name = TRttiEnumerationType.GetName<TMarkdownSourceTokenKind>(Token.Kind);
      Names := Names + [Name];
    end;
  finally
    Highlighter.Free;
  end;

  Result := string.Join(Space, Names);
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

class function TWikiLinkExtensionTests.TokenizeMilliseconds(const Line: string): Double;
begin
  const Watch = TStopwatch.StartNew;
  TokenKinds(Line, True);

  Result := Watch.Elapsed.TotalMilliseconds;
end;

// Walks the shown text the way a viewer walks its runs: each child holds a
// stretch of it, and the one that holds ShownIndex maps it onto the source.
class function TWikiLinkExtensionTests.SourceOffsetOfShown(const Source: string; const Link: IMarkdownNode;
                                                           const ShownIndex: Integer): Integer;
begin
  Result := 0;

  var Remaining := ShownIndex;
  for var Index := 0 to Link.ChildCount - 1 do
  begin
    const Child = Link.Children[Index];
    const Literal = (Child as IMarkdownText).Literal;

    const IsInThisChild = (Remaining < Length(Literal));
    if IsInThisChild then
    begin
      TMarkdownSourceMapper.TryMapLiteralOffset(Source, Child, Remaining, TMarkdownSourceEdge.Leading, Result);
      Exit;
    end;

    Remaining := Remaining - Length(Literal);
  end;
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

procedure TWikiLinkExtensionTests.ToHtml_CodeSpanStartingInside_TakesPrecedence(const Markdown, Expected: string);
begin
  const Actual = Html(Markdown);

  Assert.AreEqual(Expected, Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_InCodeBlock_StaysCode;
begin
  const Actual = Html('```' + LineBreak + '[[note]]' + LineBreak + '```');

  Assert.AreEqual('<pre><code>[[note]]' + LineBreak + '</code></pre>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_WikiLinkInsideLinkText_DeactivatesTheOuterLink;
begin
  const Actual = Html('[x [[a]]](u)');

  Assert.AreEqual('<p>[x <a href="a" class="wikilink">a</a>](u)</p>', Actual);
end;

procedure TWikiLinkExtensionTests.ToHtml_ExtensionOff_StaysText;
begin
  const Actual = TMarkdown.ToHtml(NoteWithText, TMarkdownDialect.Gfm).TrimRight;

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

  Assert.AreEqual(NoteTarget, Link.Target);
  Assert.AreEqual('My heading', Link.Heading);
  Assert.AreEqual(NoteText, Link.Text);
  Assert.AreEqual('note#my-heading', Link.Destination);
  Assert.AreEqual(NoteText, ShownText(Link));
end;

procedure TWikiLinkExtensionTests.Parse_BlanksAroundTheParts_AreTrimmed;
begin
  const Link = FirstWikiLink('[[  note # heading |  text  ]]');

  Assert.AreEqual(NoteTarget, Link.Target);
  Assert.AreEqual('heading', Link.Heading);
  Assert.AreEqual(NoteText, Link.Text);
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
  const Paragraph = Parse(LinkAfterWord).Children[0];
  const Link = Paragraph.Children[1];

  Assert.AreEqual(TMarkdownNodeKind.Link, Link.Kind);
  Assert.AreEqual(NoteWithText, Copy(LinkAfterWord, Link.Segment.StartOffset, Link.Segment.Length));
end;

procedure TWikiLinkExtensionTests.Parse_WikiLinkWithText_MapsTheShownTextOntoItsSource;
begin
  const Source = '[[note| text ]]';

  const Link = FirstWikiLink(Source);
  const Shown = Link.Children[0].Segment;

  Assert.AreEqual(NoteText, Copy(Source, Shown.StartOffset, Shown.Length));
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
  const Cell = FirstCellOfBodyRow(Format(TwoColumnTableFormat, [NoteWithText]));

  var Link: IMarkdownWikiLink;
  Assert.IsTrue(Supports(Cell.Children[0], IMarkdownWikiLink, Link));
  Assert.AreEqual(NoteTarget, Link.Target);
  Assert.AreEqual(NoteText, Link.Text);
end;

procedure TWikiLinkExtensionTests.Parse_PipeInTableCell_ExtensionOffSplitsTheCell;
begin
  const Source = Format(TwoColumnTableFormat, [NoteWithText]);

  const Table = TMarkdown.Parse(Source, TMarkdownDialect.Gfm).Children[0];
  const BodyRow = Table.Children[1];
  const SecondCell = BodyRow.Children[1];

  Assert.IsFalse(HasLink(BodyRow));
  Assert.AreEqual(NoteText, (SecondCell.Children[0] as IMarkdownText).Literal);
end;

procedure TWikiLinkExtensionTests.Parse_EscapedPipeInTableCell_MakesTheSameLink;
begin
  const Cell = FirstCellOfBodyRow(Format(OneColumnTableFormat, [NoteWithEscapedPipe]));

  var Link: IMarkdownWikiLink;
  Assert.IsTrue(Supports(Cell.Children[0], IMarkdownWikiLink, Link));
  Assert.AreEqual(NoteTarget, Link.Target);
  Assert.AreEqual(NoteText, Link.Text);
end;

procedure TWikiLinkExtensionTests.ToHtml_TableRowWithoutAWikiLink_ReadsAsWithTheExtensionOff(const Row: string);
begin
  const Source = Format(SameRowTwiceFormat, [Row]);
  const Expected = TMarkdown.ToHtml(Source, TMarkdownDialect.Gfm).TrimRight;

  const Actual = Html(Source);

  Assert.AreEqual(Expected, Actual);
end;

procedure TWikiLinkExtensionTests.ToMarkdown_WikiLink_WritesTheSourceBack(const Markdown: string);
begin
  const Document = Parse(Markdown);

  const Actual = TMarkdown.ToMarkdown(Document).TrimRight;

  Assert.AreEqual(Markdown, Actual);
end;

procedure TWikiLinkExtensionTests.ToMarkdown_WikiLinkInTable_EscapesThePipe;
begin
  const Document = Parse(Format(OneColumnTableFormat, [NoteWithText]));

  const Written = TMarkdown.ToMarkdown(Document);
  const Cell = FirstCellOfBodyRow(Written);

  Assert.Contains(Written, NoteWithEscapedPipe);
  Assert.IsTrue(Supports(Cell.Children[0], IMarkdownWikiLink));
end;

procedure TWikiLinkExtensionTests.ToMarkdown_PipeInTextInTable_ReadsBackTheSameLink;
begin
  const Document = Parse(Format(OneColumnTableFormat, ['[[a|b|c]]']));

  const Written = TMarkdown.ToMarkdown(Document);
  const Cell = FirstCellOfBodyRow(Written);

  var Link: IMarkdownWikiLink;
  Assert.IsTrue(Supports(Cell.Children[0], IMarkdownWikiLink, Link));
  Assert.AreEqual('a', Link.Target);
  Assert.AreEqual('b|c', Link.Text);
end;

procedure TWikiLinkExtensionTests.IncrementalParser_WithTheExtension_ReadsWikiLinks;
begin
  const Pipeline = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);
  const Parser = TMarkdownIncrementalParser.CreateParser(Pipeline);

  Parser.Append('see [[note|te');
  Parser.Append('xt]]');

  Assert.AreEqual('<p>see <a href="note" class="wikilink">text</a></p>', Parser.ToHtml.TrimRight);
end;

procedure TWikiLinkExtensionTests.PipelineFor_NoExtensions_IsTheDialectPipeline;
begin
  const Source = Format(TwoColumnTableFormat, [NoteWithText]);
  const Expected = TMarkdown.ToHtml(Source, TMarkdownDialect.Gfm);

  const Pipeline = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, []);
  const Actual = Pipeline.ToHtml(Source);

  Assert.AreEqual(Expected, Actual);
end;

procedure TWikiLinkExtensionTests.PipelineFor_SecondCall_ReturnsTheCachedPipeline;
begin
  const First = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, []);
  const FirstExtended = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);

  const Second = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, []);
  const SecondExtended = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);

  Assert.IsTrue(First = Second, 'The pipeline without extensions is built once');
  Assert.IsTrue(FirstExtended = SecondExtended, 'The pipeline with wiki links is built once');
  Assert.IsFalse(First = FirstExtended, 'Each set of extensions has a pipeline of its own');
end;

procedure TWikiLinkExtensionTests.SelectedMarkdown_AllShownText_TakesTheLinkWhole;
begin
  const Document = Parse(LinkInSentence);
  const Shown = Document.Children[0].Children[1].Children[0].Segment;

  const Actual = TMarkdownSelectedSource.Extract(LinkInSentence, Document, Shown);

  Assert.AreEqual(NoteWithText, Actual);
end;

procedure TWikiLinkExtensionTests.SelectedMarkdown_PartOfShownText_TakesOnlyThatPart;
begin
  const Document = Parse(LinkInSentence);
  const Shown = Document.Children[0].Children[1].Children[0].Segment;
  const Part = TMarkdownSegment.Create(Shown.StartOffset + 1, Shown.EndOffset - 1);

  const Actual = TMarkdownSelectedSource.Extract(LinkInSentence, Document, Part);

  Assert.AreEqual('ex', Actual);
end;

procedure TWikiLinkExtensionTests.SelectedMarkdown_AllOfABreadcrumb_TakesTheLinkWhole;
begin
  const Source = 'see [[note#Head]] there';
  const Document = Parse(Source);
  const Link = Document.Children[0].Children[1];
  const FirstShown = Link.Children[0].Segment;
  const LastShown = Link.Children[Link.ChildCount - 1].Segment;
  const Shown = TMarkdownSegment.Create(FirstShown.StartOffset, LastShown.EndOffset);

  const Actual = TMarkdownSelectedSource.Extract(Source, Document, Shown);

  Assert.AreEqual('[[note#Head]]', Actual);
end;

procedure TWikiLinkExtensionTests.SourceMapper_CharacterOfTheShownText_MapsOntoItsSource(const Source: string;
  const ShownIndex, Expected: Integer);
begin
  const Paragraph = Parse(Source).Children[0];
  const Link = Paragraph.Children[Paragraph.ChildCount - 1];

  const Actual = SourceOffsetOfShown(Source, Link, ShownIndex);

  Assert.AreEqual(Expected, Actual);
end;

procedure TWikiLinkExtensionTests.Highlighter_ExtensionOn_ColoursTargetAndText;
begin
  const Actual = TokenKinds(LinkAfterWord, True);

  Assert.AreEqual('Plain LinkBracket LinkUrl LinkBracket LinkText LinkBracket', Actual);
end;

procedure TWikiLinkExtensionTests.Highlighter_ExtensionOnWithoutText_ColoursTheTargetAsText;
begin
  const Actual = TokenKinds('[[note]]', True);

  Assert.AreEqual('LinkBracket LinkText LinkBracket', Actual);
end;

procedure TWikiLinkExtensionTests.Highlighter_ExtensionOff_LeavesItPlain;
begin
  const Actual = TokenKinds(LinkAfterWord, False);

  Assert.AreEqual('Plain', Actual);
end;

procedure TWikiLinkExtensionTests.Highlighter_NotAWikiLink_ColoursAsWithTheExtensionOff(const Line: string);
begin
  const Expected = TokenKinds(Line, False);

  const Actual = TokenKinds(Line, True);

  Assert.AreEqual(Expected, Actual);
end;

// Each link looks for its pipe only up to its own closing brackets, so the
// text after the links costs a single pass however many links precede it.
procedure TWikiLinkExtensionTests.Highlighter_WikiLinksBeforeALongTail_StaysUnderBudget;
begin
  const Links = Repeated('[[a]]', HighlighterLinkCount);
  const Tail = StringOfChar('x', HighlighterTailLength);
  const Line = Links + Tail;

  const ElapsedMilliseconds = TokenizeMilliseconds(Line);

  const WithinBudget = (ElapsedMilliseconds < RepeatBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Colouring %d links before %d characters took %.3f ms, over the %.1f ms budget',
    [HighlighterLinkCount, HighlighterTailLength, ElapsedMilliseconds, RepeatBudgetMilliseconds]));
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

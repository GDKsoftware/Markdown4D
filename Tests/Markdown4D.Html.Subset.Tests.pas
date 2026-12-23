unit Markdown4D.Html.Subset.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Html.Subset;

type
  [TestFixture]
  TMarkdownHtmlSubsetTests = class
  private
    const
      AtTheNestingLimit = 100;
      FarBeyondTheNestingLimit = 150;
      ManyOpenLists = 25000;
      ManyListItems = 20000;
      MaxConvertedLength = 10 * 1000 * 1000;
    procedure AssertConverts(const Html, Expected: string);
    class function LongestConvertedLine(const OpenTag: string; const Depth: Integer): Integer; static;
  public
    [Test]
    procedure Convert_PlainText_IsKept;

    [Test]
    procedure Convert_UnknownTag_DropsTagKeepsContent;

    [Test]
    procedure Convert_Script_DropsContentToo;

    [Test]
    procedure Convert_Style_DropsContentToo;

    [Test]
    procedure Convert_Comment_IsDropped;

    [Test]
    procedure Convert_Strong_BecomesDoubleAsterisks;

    [Test]
    procedure Convert_Emphasis_BecomesSingleAsterisk;

    [Test]
    procedure Convert_Code_BecomesBackticks;

    [Test]
    procedure Convert_Strikethrough_BecomesTildes;

    [Test]
    [TestCase('Subscript', '<p>H<sub>2</sub>O</p>,H<sub>2</sub>O')]
    [TestCase('Superscript', '<div>m<sup>2</sup></div>,m<sup>2</sup>')]
    [TestCase('Inserted', '<p>an <ins>added</ins> word</p>,an <ins>added</ins> word')]
    [TestCase('Mark', '<p>a <mark>marked</mark> word</p>,a <mark>marked</mark> word')]
    [TestCase('Small', '<p>a <small>small</small> print</p>,a <small>small</small> print')]
    [TestCase('Cite', '<p>in <cite>The Book</cite></p>,in <cite>The Book</cite>')]
    [TestCase('Definition', '<p>a <dfn>term</dfn> is</p>,a <dfn>term</dfn> is')]
    [TestCase('Variable', '<p>set <var>x</var></p>,set <var>x</var>')]
    [TestCase('Quote', '<p>said <q>hello</q></p>,said <q>hello</q>')]
    procedure Convert_InlineTagWithoutMarkdown_StaysInlineHtml(const Html, Expected: string);

    [Test]
    [TestCase('Centred paragraph', '<p align="center">Title</p>,Center')]
    [TestCase('Centred div', '<div align=center><img src="logo.png"></div>,Center')]
    [TestCase('Right heading', '<h1 ALIGN="Right">Title</h1>,Right')]
    [TestCase('Left paragraph', '<p align="left">Text</p>,Left')]
    [TestCase('Center tag', '<center>Title</center>,Center')]
    [TestCase('No align', '<p>Text</p>,None')]
    [TestCase('Align on an inner element', '<p>Text <img align="right" src="a.png"></p>,None')]
    procedure BlockAlignment_OfTheOuterElement(const Html: string; const Expected: TMarkdownHtmlAlignment);

    [Test]
    procedure Convert_Image_BecomesImageLink;

    [Test]
    procedure Convert_ImageWithoutSource_IsDropped;

    [Test]
    procedure Convert_Anchor_BecomesLink;

    [Test]
    procedure Convert_AnchorWithoutHref_KeepsTextOnly;

    [Test]
    procedure Convert_Heading_BecomesHashes;

    [Test]
    procedure Convert_HorizontalRule_BecomesThematicBreak;

    [Test]
    procedure Convert_LineBreak_BecomesHardBreak;

    [Test]
    procedure Convert_UnorderedList_BecomesDashes;

    [Test]
    procedure Convert_OrderedList_BecomesNumbers;

    [Test]
    [TestCase('Block quotes', '<blockquote>')]
    [TestCase('Lists', '<ul><li>')]
    procedure Convert_NestingUpToTheLimit_IsKeptLevelForLevel(const OpenTag: string);

    [Test]
    [TestCase('Block quotes', '<blockquote>')]
    [TestCase('Lists', '<ul><li>')]
    procedure Convert_NestingBeyondTheLimit_StopsWideningThePrefix(const OpenTag: string);

    [Test]
    procedure Convert_ManyItemsInManyOpenLists_StaysInProportionToTheSource;

    [Test]
    procedure Convert_BlockQuote_BecomesQuotePrefix;

    [Test]
    procedure Convert_Details_PutsSummaryInBold;

    [Test]
    [TestCase('Level1', '<h1>Large</h1>,# Large')]
    [TestCase('Level4WithAttribute', '<h4 id="large">Large</h4>,#### Large')]
    procedure Convert_SummaryThatIsOneHeading_BecomesThatHeading(const Heading, Expected: string);

    [Test]
    procedure Convert_SummaryWithMoreThanAHeading_StaysBold;

    [Test]
    [TestCase('Summary left open', '<details><summary><h2>Title</h2>,True')]
    [TestCase('Blanks around the heading', '<details><summary> <h2>Title</h2> </summary>text</details>,True')]
    [TestCase('A second heading after the summary', '<details><summary><h2>Title</h2></summary><h2>Two</h2></details>,True')]
    [TestCase('Two headings in the summary', '<details><summary><h2>Title</h2><h2>Two</h2></summary></details>,False')]
    [TestCase('A heading after an open summary', '<details><summary><h2>Title</h2><p>a</p><h3>Two</h3>,False')]
    [TestCase('Text before the heading', '<details><summary>x <h2>Title</h2></summary></details>,False')]
    [TestCase('A second summary before the heading', '<details><summary><summary><h2>Title</h2></summary></details>,False')]
    procedure Convert_Summary_IsAHeadingOnlyWhenItHoldsExactlyOne(const Html: string; const ExpectedHeading: Boolean);

    [Test]
    procedure Convert_Preformatted_BecomesFencedBlock;

    [Test]
    procedure Convert_Entities_AreDecoded;

    [Test]
    procedure Convert_MarkdownCharactersInText_AreEscaped;

    [Test]
    procedure Convert_CentredParagraphWithTwoImages_KeepsBoth;

    [Test]
    procedure Convert_UnbalancedTag_DoesNotHang;

    [Test]
    procedure Convert_WhitespaceOnly_ReturnsEmpty;

    [Test]
    [TestCase('AfterStrongInParagraph', '<p><b>bold</b> and more</p>|**bold** and more', '|')]
    [TestCase('AfterEmphasisAndCode', '<p><i>slanted</i> and <code>c</code> after</p>|*slanted* and `c` after', '|')]
    [TestCase('AfterStrongInDiv', '<div><b>bold</b> and more</div>|**bold** and more', '|')]
    [TestCase('BetweenTwoTags', '<p><b>a</b> <i>b</i></p>|**a** *b*', '|')]
    [TestCase('AfterImage', '<p><img src="a.png" alt="a"> caption</p>|![a](a.png) caption', '|')]
    [TestCase('AtStartOfParagraph', '<p> text</p>|text', '|')]
    [TestCase('InsideOpeningTag', '<p>a <b> bold</b></p>|a **bold**', '|')]
    procedure Convert_SpaceNextToTag_MatchesHtml(const Html, Expected: string);

    [Test]
    procedure IsEmpty_MarkupWithoutContent_IsTrue;

    [Test]
    procedure IsEmpty_MarkupWithContent_IsFalse;

    [Test]
    [TestCase('IdOnEmptyDiv', '<div id="top"></div>|top|1', '|')]
    [TestCase('IdOnInlineSpan', 'Text <span id="spot">here</span>|spot|6', '|')]
    [TestCase('NameOnAnchor', '<p>x</p><a name="named"></a>|named|9', '|')]
    [TestCase('IdOnAnchor', '<a id="deep" href="#x">x</a>|deep|1', '|')]
    [TestCase('UnquotedId', '<h2 id=intro>Intro</h2>|intro|1', '|')]
    [TestCase('UpperCaseAttribute', '<P ID="loud">x</P>|loud|1', '|')]
    [TestCase('EntityInValue', '<div id="a&amp;b"></div>|a&b|1', '|')]
    [TestCase('SecondTag', '<p id="one">a</p><p id="two">b</p>|two|18', '|')]
    procedure TryFindTarget_ElementWithTheName_ReturnsItsTag(const Html, Name: string; const Expected: Integer);

    [Test]
    [TestCase('NameOnSpan', '<span name="named"></span>|named', '|')]
    [TestCase('OtherId', '<div id="top"></div>|bottom', '|')]
    [TestCase('IdDiffersInCase', '<div id="Top"></div>|top', '|')]
    [TestCase('InsideComment', '<!-- <a name="hidden"></a> -->|hidden', '|')]
    [TestCase('InsideScript', '<script>x = "<a id=s>"</script>|s', '|')]
    [TestCase('ClosingTag', '</div id="top">|top', '|')]
    [TestCase('TextOnly', 'id="top"|top', '|')]
    procedure TryFindTarget_NoElementWithTheName_ReturnsFalse(const Html, Name: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

procedure TMarkdownHtmlSubsetTests.AssertConverts(const Html, Expected: string);
begin
  Assert.AreEqual(Expected, TMarkdownHtmlSubset.ToMarkdown(Html));
end;

class function TMarkdownHtmlSubsetTests.LongestConvertedLine(const OpenTag: string; const Depth: Integer): Integer;
begin
  const Converted = TMarkdownHtmlSubset.ToMarkdown(DupeString(OpenTag, Depth) + 'a');

  Result := 0;
  for var Line in Converted.Split([sLineBreak]) do
  begin
    Result := Max(Result, Length(Line));
  end;
end;

procedure TMarkdownHtmlSubsetTests.Convert_NestingUpToTheLimit_IsKeptLevelForLevel(const OpenTag: string);
begin
  const JustBelow = LongestConvertedLine(OpenTag, AtTheNestingLimit - 1);
  const AtTheLimit = LongestConvertedLine(OpenTag, AtTheNestingLimit);

  Assert.IsTrue(AtTheLimit > JustBelow, 'the level at the limit adds its own prefix');
end;

procedure TMarkdownHtmlSubsetTests.Convert_NestingBeyondTheLimit_StopsWideningThePrefix(const OpenTag: string);
begin
  const JustBeyond = LongestConvertedLine(OpenTag, AtTheNestingLimit + 1);
  const FarBeyond = LongestConvertedLine(OpenTag, FarBeyondTheNestingLimit);

  Assert.AreEqual(JustBeyond, FarBeyond);
end;

procedure TMarkdownHtmlSubsetTests.Convert_ManyItemsInManyOpenLists_StaysInProportionToTheSource;
begin
  const Html = DupeString('<ul>', ManyOpenLists) + DupeString('<li>a', ManyListItems);

  const Converted = TMarkdownHtmlSubset.ToMarkdown(Html);

  Assert.IsTrue(Length(Converted) < MaxConvertedLength, Format('%d characters', [Length(Converted)]));
end;

procedure TMarkdownHtmlSubsetTests.Convert_PlainText_IsKept;
begin
  AssertConverts('<p>Hello there</p>', 'Hello there');
end;

procedure TMarkdownHtmlSubsetTests.Convert_UnknownTag_DropsTagKeepsContent;
begin
  AssertConverts('<span class="x">visible</span>', 'visible');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Script_DropsContentToo;
begin
  AssertConverts('<p>before</p><script>alert(1)</script>', 'before');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Style_DropsContentToo;
begin
  AssertConverts('<style>p { color: red }</style><p>after</p>', 'after');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Comment_IsDropped;
begin
  AssertConverts('<!-- badges --><p>text</p>', 'text');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Strong_BecomesDoubleAsterisks;
begin
  AssertConverts('<strong>bold</strong>', '**bold**');
  AssertConverts('<b>bold</b>', '**bold**');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Emphasis_BecomesSingleAsterisk;
begin
  AssertConverts('<em>slanted</em>', '*slanted*');
  AssertConverts('<i>slanted</i>', '*slanted*');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Code_BecomesBackticks;
begin
  AssertConverts('<code>Result</code>', '`Result`');
  AssertConverts('<kbd>Ctrl</kbd>', '`Ctrl`');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Strikethrough_BecomesTildes;
begin
  AssertConverts('<del>gone</del>', '~~gone~~');
end;

procedure TMarkdownHtmlSubsetTests.BlockAlignment_OfTheOuterElement(const Html: string;
  const Expected: TMarkdownHtmlAlignment);
begin
  Assert.AreEqual(Expected, TMarkdownHtmlSubset.BlockAlignment(Html));
end;

// GitHub renders these tags inside an HTML block as it does in a paragraph,
// and the paragraph already draws them as inline HTML.
procedure TMarkdownHtmlSubsetTests.Convert_InlineTagWithoutMarkdown_StaysInlineHtml(const Html, Expected: string);
begin
  AssertConverts(Html, Expected);
end;

procedure TMarkdownHtmlSubsetTests.Convert_Image_BecomesImageLink;
begin
  AssertConverts('<img src="docs/shot.png" alt="A shot">', '![A shot](docs/shot.png)');
end;

procedure TMarkdownHtmlSubsetTests.Convert_ImageWithoutSource_IsDropped;
begin
  AssertConverts('<img alt="nothing">', '');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Anchor_BecomesLink;
begin
  AssertConverts('<a href="https://example.com">the site</a>', '[the site](https://example.com)');
end;

procedure TMarkdownHtmlSubsetTests.Convert_AnchorWithoutHref_KeepsTextOnly;
begin
  AssertConverts('<a name="anchor">label</a>', 'label');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Heading_BecomesHashes;
begin
  AssertConverts('<h2>Title</h2>', '## Title');
  AssertConverts('<h4>Deeper</h4>', '#### Deeper');
end;

procedure TMarkdownHtmlSubsetTests.Convert_HorizontalRule_BecomesThematicBreak;
begin
  AssertConverts('<hr>', '---');
end;

procedure TMarkdownHtmlSubsetTests.Convert_LineBreak_BecomesHardBreak;
begin
  AssertConverts('one<br>two', 'one  ' + sLineBreak + 'two');
end;

procedure TMarkdownHtmlSubsetTests.Convert_UnorderedList_BecomesDashes;
begin
  AssertConverts('<ul><li>first</li><li>second</li></ul>', '- first' + sLineBreak + '- second');
end;

procedure TMarkdownHtmlSubsetTests.Convert_OrderedList_BecomesNumbers;
begin
  AssertConverts('<ol><li>first</li><li>second</li></ol>', '1. first' + sLineBreak + '1. second');
end;

procedure TMarkdownHtmlSubsetTests.Convert_BlockQuote_BecomesQuotePrefix;
begin
  AssertConverts('<blockquote>quoted</blockquote>', '> quoted');
end;

procedure TMarkdownHtmlSubsetTests.Convert_Details_PutsSummaryInBold;
begin
  const Converted = TMarkdownHtmlSubset.ToMarkdown(
    '<details><summary>Show more</summary><p>The hidden part.</p></details>');

  Assert.IsTrue(Converted.Contains('**Show more**'), Format('summary should survive in bold: %s', [Converted]));
  Assert.IsTrue(Converted.Contains('The hidden part.'), Format('body should survive: %s', [Converted]));
end;

procedure TMarkdownHtmlSubsetTests.Convert_SummaryThatIsOneHeading_BecomesThatHeading(const Heading, Expected: string);
begin
  AssertConverts(Format('<details><summary>%s</summary></details>', [Heading]), Expected);
end;

procedure TMarkdownHtmlSubsetTests.Convert_Summary_IsAHeadingOnlyWhenItHoldsExactlyOne(const Html: string;
  const ExpectedHeading: Boolean);
begin
  const Converted = TMarkdownHtmlSubset.ToMarkdown(Html).Trim;

  Assert.AreEqual(ExpectedHeading, Converted.StartsWith('## Title'), Converted);
  Assert.AreEqual(not ExpectedHeading, Converted.StartsWith('**'), Converted);
end;

procedure TMarkdownHtmlSubsetTests.Convert_SummaryWithMoreThanAHeading_StaysBold;
begin
  const Converted = TMarkdownHtmlSubset.ToMarkdown('<details><summary>Large <h3>part</h3></summary></details>');

  Assert.IsTrue(Converted.StartsWith('**Large'), Format('summary should stay bold: %s', [Converted]));
end;

procedure TMarkdownHtmlSubsetTests.Convert_Preformatted_BecomesFencedBlock;
begin
  const Converted = TMarkdownHtmlSubset.ToMarkdown('<pre><code>begin'#10'  Run;'#10'end;</code></pre>');

  Assert.IsTrue(Converted.StartsWith('```'), Format('should open a fence: %s', [Converted]));
  Assert.IsTrue(Converted.Contains('  Run;'), Format('should keep indentation: %s', [Converted]));
  Assert.IsTrue(Converted.TrimRight.EndsWith('```'), Format('should close the fence: %s', [Converted]));
end;

procedure TMarkdownHtmlSubsetTests.Convert_Entities_AreDecoded;
begin
  AssertConverts('<p>Tom &amp; Jerry</p>', 'Tom & Jerry');
  AssertConverts('<p>&#65;BC</p>', 'ABC');
end;

procedure TMarkdownHtmlSubsetTests.Convert_MarkdownCharactersInText_AreEscaped;
begin
  // Without escaping the asterisks would turn into emphasis when the result is
  // parsed back.
  AssertConverts('<p>2 * 3 * 4</p>', '2 \* 3 \* 4');
end;

procedure TMarkdownHtmlSubsetTests.Convert_CentredParagraphWithTwoImages_KeepsBoth;
begin
  const Converted = TMarkdownHtmlSubset.ToMarkdown(
    '<p align="center">'#10 +
    '  <img src="light.png" alt="Light" width="49%">'#10 +
    '  <img src="dark.png" alt="Dark" width="49%">'#10 +
    '</p>');

  Assert.IsTrue(Converted.Contains('![Light](light.png)'), Converted);
  Assert.IsTrue(Converted.Contains('![Dark](dark.png)'), Converted);
end;

procedure TMarkdownHtmlSubsetTests.Convert_UnbalancedTag_DoesNotHang;
begin
  AssertConverts('<strong>open and never closed', '**open and never closed**');
  AssertConverts('</em>closing without opening', 'closing without opening');
end;

procedure TMarkdownHtmlSubsetTests.Convert_WhitespaceOnly_ReturnsEmpty;
begin
  AssertConverts('<p>   </p>', '');
  AssertConverts('<div></div>', '');
end;

procedure TMarkdownHtmlSubsetTests.Convert_SpaceNextToTag_MatchesHtml(const Html, Expected: string);
begin
  AssertConverts(Html, Expected);
end;

procedure TMarkdownHtmlSubsetTests.IsEmpty_MarkupWithoutContent_IsTrue;
begin
  Assert.IsTrue(TMarkdownHtmlSubset.IsEmpty('<div class="only-markup"></div>'));
end;

procedure TMarkdownHtmlSubsetTests.IsEmpty_MarkupWithContent_IsFalse;
begin
  Assert.IsFalse(TMarkdownHtmlSubset.IsEmpty('<div>something</div>'));
end;

procedure TMarkdownHtmlSubsetTests.TryFindTarget_ElementWithTheName_ReturnsItsTag(const Html, Name: string;
  const Expected: Integer);
begin
  var Position: Integer;
  const IsFound = TMarkdownHtmlSubset.TryFindTarget(Html, Name, Position);

  Assert.IsTrue(IsFound);
  Assert.AreEqual(Expected, Position);
end;

procedure TMarkdownHtmlSubsetTests.TryFindTarget_NoElementWithTheName_ReturnsFalse(const Html, Name: string);
begin
  var Position: Integer;
  const IsFound = TMarkdownHtmlSubset.TryFindTarget(Html, Name, Position);

  Assert.IsFalse(IsFound);
end;

end.

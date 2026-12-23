unit Markdown4D.Viewer.Model.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Theme,
  Markdown4D.Layout.TextSearch,
  Markdown4D.Layout.Zoom,
  Markdown4D.Viewer.Model;

type
  [TestFixture]
  TMarkdownViewerModelTests = class
  private
    const
      DefaultWidth = 300.0;
      DefaultHeight = 200.0;
      SmallHeight = 100.0;
      WrapWidthCharacters = 12;
      SmallerCodeFontSize = 14.0;
      BaseCharWidth = 10.0;
      BaseLineHeight = 22.4;
      BlockSpacingValue = 16.0;
      FlushIntervalValue = 100;
      StartTime = 1000;
      SingleTolerance = 0.05;
      TallParagraphCount = 10;
      ImageMarkdown = '![alt](img.png)';
      ImageSource = 'img.png';
      LinkedImageInUnclosedQuote = 'say <q>[![i](x.png)](https://u)';
      WrappingMarkdown = 'alpha beta gamma delta'#10#10'omega';
      LoadedImageWidth = 200.0;
      LoadedImageHeight = 100.0;
      Fence = '```';
      FirstLineY = 10.0;
      SecondLineY = 33.0;
      ThirdLineY = 55.0;
      SummaryText = 'More';
      SectionContentText = 'Body';
      ClosedSectionMarkdown = '<details>'#10'<summary>' + SummaryText + '</summary>'#10#10 + SectionContentText +
        #10#10'</details>';
      HtmlTargetsMarkdown = '<div id="top"></div>'#10#10'# Title'#10#10'Text with <span id="spot">a target</span>.' +
        #10#10'<a name="named"></a>'#10#10'More text.'#10#10'<details>'#10'<summary>' + SummaryText + '</summary>' +
        #10#10'<a name="deep"></a>'#10#10 + SectionContentText + #10#10'</details>';
    var
      FTheme: TMarkdownTheme;
      FMeasurer: ITextMeasurer;
      FModel: TMarkdownViewerModel;
      FReportedSender: TObject;
      FReportedExtension: string;
      FReportedMessage: string;
    class function BuildTallMarkdown: string;
    procedure RecordExtensionError(const Sender: TObject; const Extension: string; const Error: Exception);
    class procedure AssertSingle(const Expected, Actual: Single);
    procedure SelectFromTo(const AnchorX, AnchorY, ExtentX, ExtentY: Single);
    procedure LoadImageDocument;
    function AllHighlightRects: TArray<TLayoutRectF>;
    function RunShowing(const Text: string): IDisplayTextRun;
    function RunContaining(const Text: string): IDisplayTextRun;
    procedure ToggleFirstDisclosure;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure SetText_LayoutsDocumentOnce;

    [Test]
    procedure Selection_WithinSingleRun_ProducesSingleRectAndText;

    [Test]
    procedure Selection_AcrossWrappedLines_ProducesRectPerLine;

    [Test]
    procedure Selection_AcrossParagraphs_JoinsTextWithBlankLine;

    [Test]
    procedure Selection_Backwards_NormalizesToSameText;

    [Test]
    procedure ClearSelection_RemovesSelectionState;

    [Test]
    procedure SelectAll_AcrossBlocks_SelectsWholeDocument;

    [Test]
    [TestCase('BulletList', '- one'#10'- two~'#$2022' one'#13#10#$2022' two', '~', False)]
    [TestCase('OrderedList', '1. one'#10'2. two~1. one'#13#10'2. two', '~', False)]
    [TestCase('NestedList', '- one'#10'  - two~'#$2022' one'#13#10'  '#$2022' two', '~', False)]
    [TestCase('TaskList', '- [x] done'#10'- [ ] open~done'#13#10'open', '~', False)]
    [TestCase('Table', '| A | B |'#10'|---|---|'#10'| a1 | b1 |~A'#9'B'#13#10'a1'#9'b1', '~', False)]
    [TestCase('FencedCode', '```'#10'code 1'#10'code 2'#10'```~code 1'#13#10'code 2', '~', False)]
    [TestCase('HardBreak', 'one\'#10'two~one'#13#10'two', '~', False)]
    [TestCase('HeadingAndParagraph', '# Title'#10'Body~Title'#13#10#13#10'Body', '~', False)]
    [TestCase('TwoHeadings', '# One'#10'## Two~One'#13#10#13#10'Two', '~', False)]
    [TestCase('TwoLists', '- one'#10#10'1. two~'#$2022' one'#13#10#13#10'1. two', '~', False)]
    [TestCase('InlineCode', 'One line has `Code` and **bold** here.~One line has Code and bold here.', '~', False)]
    [TestCase('InlineCodeInQuote', '> Quote has `Code`.~Quote has Code.', '~', False)]
    [TestCase('SecondBlockOfListItem', '- one'#10#10'  two~'#$2022' one'#13#10#13#10'  two', '~', False)]
    [TestCase('TextAfterNestedList', '- one'#10#10'  - two'#10#10'  three~'#$2022' one'#13#10#13#10'  '#$2022' two'#13#10#13#10'  three', '~', False)]
    procedure SelectAll_BlockWithSeveralLines_KeepsLinesMarkersAndCells(const Markdown, Expected: string);

    [Test]
    [TestCase('InsideWord', 'alpha beta gamma~75~beta', '~', False)]
    [TestCase('OnSpace', 'alpha beta~55~ ', '~', False)]
    [TestCase('OnPunctuation', 'one, two~35~,', '~', False)]
    [TestCase('WithUnderscoreAndDigit', 'call foo_bar2 now~80~foo_bar2', '~', False)]
    [TestCase('AcrossStyledRuns', '**Mark**down~60~Markdown', '~', False)]
    procedure SelectWordAt_PointInFirstLine_SelectsWordUnderPointer(const Markdown: string; const X: Single;
      const Expected: string);

    [Test]
    [TestCase('WrappedParagraph', 'alpha beta gamma~120~10~33~alpha beta gamma', '~', False)]
    [TestCase('ListItem', '- one'#10'- two~300~40~33~two', '~', False)]
    [TestCase('TableRow', '| A | B |'#10'|---|---|'#10'| a1 | b1 |~300~12~33~a1'#9'b1', '~', False)]
    [TestCase('Heading', '# Title'#10'Body~300~10~10~Title', '~', False)]
    [TestCase('ParagraphWithHardBreak', 'one\'#10'two~300~10~33~one'#13#10'two', '~', False)]
    [TestCase('CodeLine', '```'#10'code 1'#10'code 2'#10'```~300~18~35~code 2', '~', False)]
    procedure SelectLineAt_Point_SelectsLineOrBlockUnderPointer(const Markdown: string; const Width, X, Y: Single;
      const Expected: string);

    [Test]
    procedure SelectAll_CodeSpanInSmallerFont_CopiesSingleSpaces;

    [Test]
    [TestCase('BracketBeforeCodeSpan', 'gross (`OnDblClick` des Frames)~gross (OnDblClick des Frames)', '~', False)]
    [TestCase('WordWiderThanLine', 'Donaudampfschiff fahrt~Donaudampfschiff fahrt', '~', False)]
    procedure SelectAll_LineWrapsWithoutSpace_CopiesNoSpace(const Markdown, Expected: string);

    [Test]
    procedure SetSelectionExtent_AfterWordSelection_ExtendsByWholeWords;

    [Test]
    procedure SetSelectionExtent_AfterLineSelection_ExtendsByWholeLines;

    [Test]
    procedure SetSelectionAnchor_AfterWordSelection_SelectsByCharacterAgain;

    [Test]
    procedure SelectWordAt_EmptyDocument_ReturnsFalse;

    [Test]
    procedure SelectAll_EmptyDocument_LeavesSelectionEmpty;

    [Test]
    procedure HasSelectableText_FollowsDocumentContent;

    [Test]
    procedure AppendMarkdown_MarksDirtyWithoutRelayout;

    [Test]
    procedure TryFlush_BeforeInterval_ReturnsFalse;

    [Test]
    procedure TryFlush_AfterInterval_AppliesPendingMarkdown;

    [Test]
    procedure TryFlush_IntervalMeasuredFromFirstAppend;

    [Test]
    procedure TryFlush_WhenClean_ReturnsFalse;

    [Test]
    procedure TryFlush_WhenScrolledToBottom_SetsShouldAutoFollow;

    [Test]
    procedure TryFlush_WhenScrolledUp_DoesNotAutoFollow;

    [Test]
    procedure ImageSlot_AfterLayout_IsRequestedWithPendingRequest;

    [Test]
    procedure ImageArrived_TriggersRelayoutExactlyOnce;

    [Test]
    procedure ImagesArrived_InsideOneUpdate_AreLaidOutOnce;

    [Test]
    procedure ImageUpdate_WithoutArrivedImages_DoesNotLayOutAgain;

    [Test]
    procedure ImageFailed_MarksSlotFailed;

    [Test]
    procedure ImageSlot_SurvivesDocumentUpdate_WhenUrlUnchanged;

    [Test]
    procedure ImageSlotState_UnknownSource_ReturnsUnknown;

    [Test]
    procedure FindText_IsCaseInsensitive_ReturnsRangesWithinRun;

    [Test]
    procedure FindText_AcrossBlocks_ReturnsRangePerBlock;

    [Test]
    procedure FindText_NoMatch_ReturnsEmpty;

    [Test]
    procedure FindText_EmptyNeedle_ReturnsEmpty;

    [Test]
    procedure FindText_NonAsciiNeedle_KeepsSourceOffsets;

    [Test]
    procedure TrySelectNextMatch_FirstSearch_SelectsFirstMatch;

    [Test]
    procedure TrySelectNextMatch_RepeatedSearch_SelectsNextMatch;

    [Test]
    procedure TrySelectNextMatch_AfterLastMatch_WrapsToFirstMatch;

    [Test]
    procedure TrySelectNextMatch_SelectionInsideDocument_SelectsMatchAfterSelection;

    [Test]
    procedure TrySelectNextMatch_NoMatch_ReturnsFalseAndKeepsSelection;

    [Test]
    procedure TrySelectNextMatch_AfterClick_SelectsMatchAfterCaret;

    [Test]
    procedure TrySelectNextMatch_CaretAtMatchStart_SelectsThatMatch;

    [Test]
    procedure TrySelectPreviousMatch_AfterClick_SelectsMatchBeforeCaret;

    [Test]
    procedure TrySelectPreviousMatch_NoSelection_SelectsLastMatch;

    [Test]
    procedure TrySelectPreviousMatch_AfterNextMatch_SelectsMatchBefore;

    [Test]
    [TestCase('Narrower', '300,120')]
    [TestCase('Wider', '120,300')]
    procedure SetViewport_WidthChangesAfterSelection_SelectionKeepsItsText(const FirstWidth, SecondWidth: Single);

    [Test]
    procedure NotifyImageArrived_AfterSelection_SelectionKeepsItsText;

    [Test]
    procedure TrySelectNextMatch_AfterRelayout_SelectsMatchAfterSelection;

    [Test]
    procedure TryFlush_SelectedTextBecomesOtherNode_ClearsSelection;

    [Test]
    procedure MatchCount_MatchCase_CountsOnlyExactCase;

    [Test]
    procedure MatchCount_WholeWord_IgnoresPartialMatches;

    [Test]
    procedure TrySelectNextMatch_MatchCase_SkipsOtherCase;

    [Test]
    procedure HighlightMatches_WholeWord_MarksOnlyWholeWords;

    [Test]
    procedure MatchIndex_SecondMatchSelected_ReturnsOne;

    [Test]
    procedure MatchIndex_NoMatchSelected_ReturnsMinusOne;

    [Test]
    procedure TryGetScrollTarget_MatchBelowViewport_CentresIt;

    [Test]
    procedure InlineHtml_StyleTag_HidesTheTagsAndStylesTheText;

    [Test]
    procedure InlineHtml_CommentAndUnknownTag_ShowOnlyTheText;

    [Test]
    procedure InlineHtml_LineBreak_StartsANewLine;

    [Test]
    procedure InlineHtml_Anchor_IsALink;

    [Test]
    procedure InlineHtml_SuperscriptAndSubscript_LeaveTheBaseline;

    [Test]
    procedure HtmlBlock_SuperscriptAndSubscript_LeaveTheBaseline;

    [Test]
    [TestCase('Paragraph', '<p align="center">Title</p>,Title')]
    [TestCase('Heading', '<h1 align="center">Title</h1>,Title')]
    [TestCase('Center tag', '<center>Title</center>,Title')]
    procedure HtmlBlock_AlignCenter_CentresTheLine(const Html, Shown: string);

    [Test]
    procedure HtmlBlock_AlignCenter_CentresEveryLineOnItsOwn;

    [Test]
    procedure HtmlBlock_AlignRight_EndsAtTheRightEdge;

    [Test]
    procedure HtmlBlock_AlignCenter_CentresAnImage;

    [Test]
    procedure HtmlBlock_WithoutAlign_StaysAtTheLeft;

    [Test]
    procedure AlignedElement_WithBlankLines_CentresTheMarkdownInside;

    [Test]
    procedure InlineHtml_Code_UsesTheCodeFont;

    [Test]
    procedure InlineHtml_Mark_HighlightsTheText;

    [Test]
    [TestCase('Paragraph cite', 'a <cite>Cited</cite> b~Cited', '~')]
    [TestCase('Paragraph dfn', 'a <dfn>Defined</dfn> b~Defined', '~')]
    [TestCase('Paragraph var', 'a <var>x</var> b~x', '~')]
    [TestCase('Heading', '# a <cite>Cited</cite>~Cited', '~')]
    [TestCase('Table cell', '| a |'#10'|---|'#10'| <dfn>Defined</dfn> |~Defined', '~')]
    [TestCase('Html block cite', '<p>a <cite>Cited</cite> b</p>~Cited', '~')]
    [TestCase('Html block dfn', '<p>a <dfn>Defined</dfn> b</p>~Defined', '~')]
    [TestCase('Html block var', '<p>a <var>x</var> b</p>~x', '~')]
    procedure InlineHtml_CiteDefinitionVariable_AreItalic(const Markdown, Shown: string);

    [Test]
    [TestCase('Paragraph', 'say <q>hi</q> now~say '#$201C'hi'#$201D' now', '~')]
    [TestCase('Html block', '<p>say <q>hi</q> now</p>~say '#$201C'hi'#$201D' now', '~')]
    [TestCase('Heading', '# say <q>hi</q>~say '#$201C'hi'#$201D, '~')]
    [TestCase('Table cell', '| a |'#10'|---|'#10'| <q>hi</q> |~a'#13#10#$201C'hi'#$201D, '~')]
    [TestCase('Nested', '<q>a <q>b</q> c</q>~'#$201C'a '#$2018'b'#$2019' c'#$201D, '~')]
    [TestCase('Closing without opening', 'a </q>b~a b', '~')]
    [TestCase('Across emphasis', '<q>a *b* c</q>~'#$201C'a b c'#$201D, '~')]
    [TestCase('Across a line break', '<q>a<br>b</q>~'#$201C'a'#13#10'b'#$201D, '~')]
    [TestCase('Closed on a later line', '<q>a'#10'b</q> c~'#$201C'a b'#$201D' c', '~')]
    [TestCase('Unclosed', 'say <q>hi~say '#$201C'hi'#$201D, '~')]
    [TestCase('Unclosed nested', '<q>a <q>b~'#$201C'a '#$2018'b'#$2019#$201D, '~')]
    [TestCase('Unclosed inside emphasis', '*<q>a* b~'#$201C'a'#$201D' b', '~')]
    [TestCase('Closed over a tag left open', '<q>a <b>b</q> c~'#$201C'a b'#$201D' c', '~')]
    [TestCase('Closing tag inside emphasis', '<q>a *b</q> c*~'#$201C'a b c'#$201D, '~')]
    [TestCase('Closing tags of other names', '<q>a</b></i> b</q>~'#$201C'a b'#$201D, '~')]
    [TestCase('Closed by an outer tag', '<b><q>a</b> b~'#$201C'a'#$201D' b', '~')]
    [TestCase('Unclosed in a heading', '# say <q>hi~say '#$201C'hi'#$201D, '~')]
    [TestCase('Unclosed in a table cell', '| a |'#10'|---|'#10'| <q>hi |~a'#13#10#$201C'hi'#$201D, '~')]
    [TestCase('Unclosed in an Html block', '<p>say <q>hi</p>~say '#$201C'hi'#$201D, '~')]
    [TestCase('Unclosed around a closed one', '<q>a <q>b</q> c~'#$201C'a '#$2018'b'#$2019' c'#$201D, '~')]
    [TestCase('Unclosed at the end of strong emphasis', 'a **b <q>c** d~a b '#$201C'c'#$201D' d', '~')]
    procedure InlineHtml_Quote_ShowsQuotationMarks(const Markdown, Expected: string);

    [Test]
    [TestCase('Inside emphasis', '*<q>a* b~True~False', '~')]
    [TestCase('Closed by an outer tag', '<b><q>a</b> b~False~True', '~')]
    procedure InlineHtml_UnclosedQuote_ClosingMarkKeepsTheStyleOfTheQuote(const Markdown: string;
      const IsItalic, IsBold: Boolean);

    [Test]
    [TestCase('Closed', 'say <q>hi</q> now~<q>hi</q>', '~')]
    [TestCase('Unclosed', 'say <q>hi~<q>hi', '~')]
    procedure SelectedMarkdown_Quote_KeepsTheTagsWithoutTheMarks(const Markdown, Expected: string);

    [Test]
    procedure SelectedMarkdown_UnclosedQuoteInsideEmphasis_TakesTheEmphasisWhole;

    [Test]
    procedure SelectedMarkdown_FromImpliedClosingMarkIntoNextParagraph_TakesWholeLines;

    [Test]
    procedure TryFindLink_ImpliedClosingMarkAfterLinkedImage_FindsNoLink;

    [Test]
    procedure SelectedMarkdown_UnclosedQuoteEndingInLinkedImage_TakesTheLinkWhole;

    [Test]
    procedure Text_TocMarker_ShowsTheHeadingsInsteadOfTheMarker;

    [Test]
    procedure Text_TocMarkerWithoutHeadings_ShowsNothing;

    [Test]
    procedure TryGetAnchorOffset_HeadingFarDown_ReturnsItsTop;

    [Test]
    procedure TryGetAnchorOffset_PercentEncodedAnchor_FindsHeading;

    [Test]
    procedure TryGetAnchorOffset_UnknownAnchor_ReturnsFalse;

    [Test]
    [TestCase('IdOnEmptyDiv', '#top')]
    [TestCase('IdOnInlineSpan', '#spot')]
    [TestCase('NameOnAnchor', '#named')]
    procedure TryGetAnchorOffset_HtmlTargetInView_IsFound(const Anchor: string);

    [Test]
    procedure TryGetAnchorOffset_IdOnSpanFarDown_ReturnsTopOfItsLine;

    [Test]
    procedure TryGetAnchorOffset_IdOnHtmlBlockFarDown_ReturnsTopOfTheBlock;

    [Test]
    procedure TryGetAnchorOffset_NamedAnchorInClosedSection_ReturnsFalse;

    [Test]
    procedure TryGetAnchorOffset_TagInCode_ReturnsFalse;

    [Test]
    procedure SelectedMarkdown_WordInBold_TakesTheMarksAlong;

    [Test]
    procedure SelectedMarkdown_SelectAll_ReturnsTheWholeSource;

    [Test]
    procedure SelectedMarkdown_NoSelection_IsEmpty;

    [Test]
    procedure Zoom_NewModel_IsDefault;

    [Test]
    procedure SetZoom_Double_DoublesLineHeight;

    [Test]
    procedure SetZoom_Double_DoublesSpaceBetweenBlocks;

    [Test]
    procedure SetZoom_Double_LeavesAssignedThemeUnchanged;

    [Test]
    procedure SetZoom_Double_DoublesLoadedImage;

    [Test]
    procedure SetZoom_OutOfRange_IsClamped;

    [Test]
    procedure SetZoom_Double_KeepsTopLineAtTop;

    [Test]
    procedure HighlightMatches_SeveralMatches_ReturnsRectPerMatch;

    [Test]
    procedure HighlightMatches_EmptyNeedle_HighlightsNothing;

    [Test]
    procedure HighlightMatches_TextChanges_FollowsNewText;

    [Test]
    procedure ClearHighlights_AfterHighlight_RemovesRects;

    [Test]
    procedure HighlightRectsWithin_Viewport_ReturnsOnlyVisibleMarks;

    [Test]
    procedure CodeBlockRegions_Empty_WhenNoCode;

    [Test]
    procedure TryGetCodeBlockAt_InsideCodeBlock_ReturnsTextAndRect;

    [Test]
    procedure TryGetCodeBlockAt_MultiLineCode_KeepsInternalNewlines;

    [Test]
    procedure TryGetCodeBlockAt_OverParagraph_ReturnsFalse;

    [Test]
    procedure TryGetCodeBlockAt_OverHeading_ReturnsFalse;

    [Test]
    procedure CodeBlockRegions_TwoBlocks_ReturnsTwo;

    [Test]
    procedure CodeBlockRegions_OverriddenBlock_IsExcluded;

    [Test]
    procedure SetText_FailingBlockOverride_ShowsWholeDocument;

    [Test]
    procedure SetText_FailingDocumentProcessor_ShowsWholeDocument;

    [Test]
    procedure SetText_FailingBlockOverride_ReportsExtensionError;

    [Test]
    procedure SetText_FailingDocumentProcessor_ReportsExtensionError;

    [Test]
    procedure ToggleDisclosure_ClosedSection_ShowsContent;

    [Test]
    procedure ToggleDisclosure_Twice_HidesContentAgain;

    [Test]
    procedure ToggleDisclosure_ClosingAtEnd_KeepsScrollInsideDocument;

    [Test]
    procedure SetText_AfterToggle_KeepsSectionOpen;

    [Test]
    procedure SetText_TextAddedAboveOpenedSection_KeepsItOpen;

    [Test]
    procedure SetText_SummaryOfOpenedSectionChanged_ShowsItAsItsTagAsks;

    [Test]
    procedure ToggleDisclosure_SecondSectionWithSameSummary_StaysClosed;

    [Test]
    procedure ResetDisclosures_ThenSetText_ShowsSectionsAsTheirTagsAsk;

    [Test]
    procedure ToggledDisclosures_HandedBack_ReopensSection;

    [Test]
    procedure ExtensionData_Nil_Raises;

    [Test]
    procedure ExtensionData_Set_LaysOutAgainWithIt;

    [Test]
    procedure TryGetDisclosureAt_PointBelowSummary_ReturnsFalse;

    [Test]
    procedure Text_EditInOneBlock_LaysOutOnlyThatBlock;

    [Test]
    procedure Text_EditInOneBlock_MatchesFreshLayout;

    [Test]
    procedure Text_EditAbove_SelectedMarkdownOfLaterBlockIsItsSource;

    [Test]
    procedure Text_EditAbove_AnchorOfLaterHeadingMatchesFreshLayout;

    [Test]
    procedure TrySelectNextMatch_MatchInClosedSection_OpensSectionAndSelectsMatch;

    [Test]
    procedure TrySelectNextMatch_MatchInViewBeforeClosedSection_LeavesSectionClosed;

    [Test]
    procedure TrySelectNextMatch_MatchInNestedClosedSections_OpensBoth;

    [Test]
    procedure TrySelectNextMatch_MatchInClosedWholeSection_OpensIt;

    [Test]
    procedure TrySelectPreviousMatch_MatchInClosedSection_OpensSectionAndSelectsMatch;

    [Test]
    procedure RevealAnchor_HeadingInClosedSection_OpensSectionSoTheAnchorIsFound;

    [Test]
    procedure RevealAnchor_HeadingInView_ReturnsFalse;

    [Test]
    procedure RevealAnchor_NamedAnchorInClosedSection_OpensSectionSoTheAnchorIsFound;

    [Test]
    procedure RevealAnchor_IdInClosedWholeSection_OpensSectionSoTheAnchorIsFound;

    [Test]
    procedure RevealAnchor_IdOnSummaryOfClosedWholeSection_LeavesItClosed;

    [Test]
    procedure RevealAnchor_IdInWholeSectionOpenByDefault_LeavesItOpen;

    [Test]
    procedure SourceLineToScrollOffset_BlocksRegroupedByProcessor_IsTopOfThatLine;

    [Test]
    procedure SourceLineToScrollOffset_NarrowerViewport_FollowsTheNewLayout;
  end;

implementation

uses
  System.Math,
  Markdown4D.Ast,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Defines,
  Markdown4D.Layout.BlockOverride,
  Markdown4D.Layout.ExtensionData,
  Markdown4D.Layout.FakeMeasurer,
  Markdown4D.Layout.HitTest,
  Markdown4D.Tests.FailingExtensions,
  Markdown4D.Tests.DisplayList.Helpers;

type
  // Stands in for the chart/mermaid overrides: claims every code block and
  // draws it as a rectangle so the block renders as graphics, not source.
  TFakeCodeBlockOverride = class(TInterfacedObject, ILayoutBlockOverride)
  public
    function GetName: string;
    function Handles(const Node: IMarkdownNode): Boolean;
    function LayoutBlock(const Node: IMarkdownNode; const Top: Single;
      const Context: ILayoutBlockContext): Single;
  end;

function TFakeCodeBlockOverride.GetName: string;
begin
  Result := 'fake';
end;

function TFakeCodeBlockOverride.Handles(const Node: IMarkdownNode): Boolean;
var
  Code: IMarkdownCodeBlock;
begin
  Result := Supports(Node, IMarkdownCodeBlock, Code);
end;

function TFakeCodeBlockOverride.LayoutBlock(const Node: IMarkdownNode; const Top: Single;
  const Context: ILayoutBlockContext): Single;
const
  BlockHeight = 30.0;
begin
  Context.Canvas.FillRectangle(TLayoutRectF.Create(0, Top, Context.Width, Top + BlockHeight), $FF000000);
  Result := BlockHeight;
end;

type
  // Wraps the first two blocks of the document in a block quote, so the
  // document the viewer lays out has fewer top-level blocks than a fresh parse
  // of the same text.
  TRegroupingDocumentProcessor = class(TInterfacedObject, IMarkdownDocumentProcessor)
  public
    const
      ProcessorName = 'regrouping-processor';
    procedure Process(const Document: IMarkdownDocument);
  end;

procedure TRegroupingDocumentProcessor.Process(const Document: IMarkdownDocument);
begin
  const Root = Document as TMarkdownAstNode;
  const HasTwoBlocks = (Root.ChildCount >= 2);
  if not HasTwoBlocks then
    Exit;

  var Blocks: TArray<IMarkdownNode> := nil;
  for var Index := 0 to Root.ChildCount - 1 do
  begin
    Blocks := Blocks + [Root.GetChild(Index)];
  end;

  for var Index := Root.ChildCount - 1 downto 0 do
  begin
    Root.DeleteChild(Index);
  end;

  const Quote = TMarkdownAstNode.Create(TMarkdownNodeKind.BlockQuote);
  Quote.SetSegment(TMarkdownSegment.Create(Blocks[0].Segment.StartOffset, Blocks[1].Segment.EndOffset));
  Quote.AddChild(Blocks[0]);
  Quote.AddChild(Blocks[1]);
  Root.AddChild(Quote);

  for var Index := 2 to High(Blocks) do
  begin
    Root.AddChild(Blocks[Index]);
  end;
end;

procedure TMarkdownViewerModelTests.Setup;
begin
  FTheme := TMarkdownTheme.CreateLight;
  FTheme.ContentPadding := 0;
  FMeasurer := TFakeTextMeasurer.Create;
  FModel := TMarkdownViewerModel.Create(FTheme, FMeasurer);
end;

procedure TMarkdownViewerModelTests.TearDown;
begin
  FModel.Free;
  FModel := nil;

  FMeasurer := nil;

  FTheme.Free;
  FTheme := nil;
end;

procedure TMarkdownViewerModelTests.SetText_LayoutsDocumentOnce;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha';

  Assert.AreEqual(1, FModel.LayoutCount);
  Assert.AreEqual('alpha', FModel.Text);
  Assert.IsNotNull(FModel.DisplayList);
  AssertSingle(BaseLineHeight, FModel.DisplayList.Height);
end;

procedure TMarkdownViewerModelTests.Selection_WithinSingleRun_ProducesSingleRectAndText;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta';

  SelectFromTo(1, 10, 48, 10);

  Assert.IsTrue(FModel.HasSelection);
  Assert.AreEqual('alpha', FModel.SelectedText);

  const Rects = FModel.SelectionRects;
  Assert.AreEqual(1, Integer(Length(Rects)));
  AssertSingle(0, Rects[0].Left);
  AssertSingle(0, Rects[0].Top);
  AssertSingle(5 * BaseCharWidth, Rects[0].Right);
  AssertSingle(BaseLineHeight, Rects[0].Bottom);
end;

procedure TMarkdownViewerModelTests.Selection_AcrossWrappedLines_ProducesRectPerLine;
begin
  FModel.SetViewport(WrapWidthCharacters * BaseCharWidth, DefaultHeight);
  FModel.Text := 'alpha beta gamma';

  SelectFromTo(1, 10, 30, 33);

  Assert.AreEqual('alpha beta gam', FModel.SelectedText);

  const Rects = FModel.SelectionRects;
  Assert.AreEqual(2, Integer(Length(Rects)));
  AssertSingle(0, Rects[0].Left);
  AssertSingle(0, Rects[0].Top);
  AssertSingle(10 * BaseCharWidth, Rects[0].Right);
  AssertSingle(BaseLineHeight, Rects[0].Bottom);
  AssertSingle(0, Rects[1].Left);
  AssertSingle(BaseLineHeight, Rects[1].Top);
  AssertSingle(3 * BaseCharWidth, Rects[1].Right);
  AssertSingle(2 * BaseLineHeight, Rects[1].Bottom);
end;

procedure TMarkdownViewerModelTests.Selection_AcrossParagraphs_JoinsTextWithBlankLine;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'two';

  SelectFromTo(1, 10, 30, 40);

  Assert.AreEqual('one' + sLineBreak + sLineBreak + 'two', FModel.SelectedText);

  const Rects = FModel.SelectionRects;
  Assert.AreEqual(2, Integer(Length(Rects)));
  AssertSingle(0, Rects[0].Left);
  AssertSingle(3 * BaseCharWidth, Rects[0].Right);
  AssertSingle(BaseLineHeight + BlockSpacingValue, Rects[1].Top);
  AssertSingle(3 * BaseCharWidth, Rects[1].Right);
end;

procedure TMarkdownViewerModelTests.Selection_Backwards_NormalizesToSameText;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta';

  SelectFromTo(48, 10, 1, 10);

  Assert.AreEqual('alpha', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.ClearSelection_RemovesSelectionState;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta';
  SelectFromTo(1, 10, 48, 10);

  FModel.ClearSelection;

  Assert.IsFalse(FModel.HasSelection);
  Assert.AreEqual('', FModel.SelectedText);
  Assert.AreEqual(0, Integer(Length(FModel.SelectionRects)));
end;

procedure TMarkdownViewerModelTests.SelectAll_AcrossBlocks_SelectsWholeDocument;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'two';

  Assert.IsTrue(FModel.SelectAll);
  Assert.IsTrue(FModel.HasSelection);
  Assert.AreEqual('one' + sLineBreak + sLineBreak + 'two', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SelectAll_BlockWithSeveralLines_KeepsLinesMarkersAndCells(const Markdown,
  Expected: string);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := Markdown;

  FModel.SelectAll;

  Assert.AreEqual(Expected, FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SelectWordAt_PointInFirstLine_SelectsWordUnderPointer(const Markdown: string;
  const X: Single; const Expected: string);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := Markdown;

  const Selected = FModel.SelectWordAt(TLayoutPointF.Create(X, FirstLineY));

  Assert.IsTrue(Selected);
  Assert.AreEqual(Expected, FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SelectLineAt_Point_SelectsLineOrBlockUnderPointer(const Markdown: string;
  const Width, X, Y: Single; const Expected: string);
begin
  FModel.SetViewport(Width, DefaultHeight);
  FModel.Text := Markdown;

  const Selected = FModel.SelectLineAt(TLayoutPointF.Create(X, Y));

  Assert.IsTrue(Selected);
  Assert.AreEqual(Expected, FModel.SelectedText);
end;

// A smaller code font sits lower on the shared baseline, so its run starts
// below the text around it while it is still on the same line.
procedure TMarkdownViewerModelTests.SelectAll_CodeSpanInSmallerFont_CopiesSingleSpaces;
begin
  FTheme.CodeFont := TMarkdownFontStyle.Create(FTheme.CodeFont.FamilyName, SmallerCodeFontSize);
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Has `Code` and **bold**.';

  FModel.SelectAll;

  Assert.AreEqual('Has Code and bold.', FModel.SelectedText);
end;

// The line wraps where the source has no space: between a bracket and the code
// span after it, or inside a word too wide for the line.
procedure TMarkdownViewerModelTests.SelectAll_LineWrapsWithoutSpace_CopiesNoSpace(const Markdown, Expected: string);
begin
  FModel.SetViewport(WrapWidthCharacters * BaseCharWidth, DefaultHeight);
  FModel.Text := Markdown;

  FModel.SelectAll;

  Assert.AreEqual(Expected, FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SetSelectionExtent_AfterWordSelection_ExtendsByWholeWords;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta gamma';
  FModel.SelectWordAt(TLayoutPointF.Create(75, FirstLineY));

  FModel.SetSelectionExtent(TLayoutPointF.Create(125, FirstLineY));
  Assert.AreEqual('beta gamma', FModel.SelectedText);

  FModel.SetSelectionExtent(TLayoutPointF.Create(15, FirstLineY));
  Assert.AreEqual('alpha beta', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SetSelectionExtent_AfterLineSelection_ExtendsByWholeLines;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '- one'#10'- two'#10'- three';
  FModel.SelectLineAt(TLayoutPointF.Create(40, SecondLineY));

  FModel.SetSelectionExtent(TLayoutPointF.Create(40, ThirdLineY));

  Assert.AreEqual('two' + sLineBreak + #$2022' three', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SetSelectionAnchor_AfterWordSelection_SelectsByCharacterAgain;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta gamma';
  FModel.SelectWordAt(TLayoutPointF.Create(75, FirstLineY));

  SelectFromTo(60, FirstLineY, 120, FirstLineY);

  Assert.AreEqual('beta g', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SelectWordAt_EmptyDocument_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '';

  const Selected = FModel.SelectWordAt(TLayoutPointF.Create(10, FirstLineY));

  Assert.IsFalse(Selected);
  Assert.IsFalse(FModel.HasSelection);
end;

procedure TMarkdownViewerModelTests.SelectAll_EmptyDocument_LeavesSelectionEmpty;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '';

  Assert.IsFalse(FModel.SelectAll);
  Assert.IsFalse(FModel.HasSelection);
  Assert.AreEqual('', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.HasSelectableText_FollowsDocumentContent;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '';
  Assert.IsFalse(FModel.HasSelectableText);

  FModel.Text := 'alpha';
  Assert.IsTrue(FModel.HasSelectableText);
end;

procedure TMarkdownViewerModelTests.AppendMarkdown_MarksDirtyWithoutRelayout;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one';

  FModel.AppendMarkdown(' two', StartTime);

  Assert.IsTrue(FModel.IsDirty);
  Assert.AreEqual(1, FModel.LayoutCount);
  Assert.AreEqual('one', FModel.Text);
end;

procedure TMarkdownViewerModelTests.TryFlush_BeforeInterval_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.FlushIntervalMilliseconds := FlushIntervalValue;
  FModel.Text := 'one';
  FModel.AppendMarkdown(' two', StartTime);

  Assert.IsFalse(FModel.TryFlush(StartTime + FlushIntervalValue - 1));
  Assert.IsTrue(FModel.IsDirty);
  Assert.AreEqual(1, FModel.LayoutCount);
end;

procedure TMarkdownViewerModelTests.TryFlush_AfterInterval_AppliesPendingMarkdown;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.FlushIntervalMilliseconds := FlushIntervalValue;
  FModel.Text := 'one';
  FModel.AppendMarkdown(' two', StartTime);

  Assert.IsTrue(FModel.TryFlush(StartTime + FlushIntervalValue));
  Assert.IsFalse(FModel.IsDirty);
  Assert.AreEqual('one two', FModel.Text);
  Assert.AreEqual(2, FModel.LayoutCount);
end;

procedure TMarkdownViewerModelTests.TryFlush_IntervalMeasuredFromFirstAppend;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.FlushIntervalMilliseconds := FlushIntervalValue;
  FModel.Text := 'x';
  FModel.AppendMarkdown('a', StartTime);
  FModel.AppendMarkdown('b', StartTime + 80);

  Assert.IsTrue(FModel.TryFlush(StartTime + FlushIntervalValue));
  Assert.AreEqual('xab', FModel.Text);
end;

procedure TMarkdownViewerModelTests.TryFlush_WhenClean_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one';

  Assert.IsFalse(FModel.TryFlush(StartTime));
  Assert.AreEqual(1, FModel.LayoutCount);
end;

procedure TMarkdownViewerModelTests.TryFlush_WhenScrolledToBottom_SetsShouldAutoFollow;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.FlushIntervalMilliseconds := FlushIntervalValue;
  FModel.Text := BuildTallMarkdown;
  FModel.ScrollOffset := FModel.DisplayList.Height - SmallHeight;

  Assert.IsTrue(FModel.IsScrolledToBottom);

  FModel.AppendMarkdown(#10#10'tail', StartTime);
  Assert.IsTrue(FModel.TryFlush(StartTime + FlushIntervalValue));
  Assert.IsTrue(FModel.ShouldAutoFollow);
end;

procedure TMarkdownViewerModelTests.TryFlush_WhenScrolledUp_DoesNotAutoFollow;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.FlushIntervalMilliseconds := FlushIntervalValue;
  FModel.Text := BuildTallMarkdown;
  FModel.ScrollOffset := 0;

  Assert.IsFalse(FModel.IsScrolledToBottom);

  FModel.AppendMarkdown(#10#10'tail', StartTime);
  Assert.IsTrue(FModel.TryFlush(StartTime + FlushIntervalValue));
  Assert.IsFalse(FModel.ShouldAutoFollow);
end;

procedure TMarkdownViewerModelTests.ImageSlot_AfterLayout_IsRequestedWithPendingRequest;
begin
  LoadImageDocument;

  const IsRequested = (FModel.ImageSlotState(ImageSource) = TMarkdownImageSlotState.Requested);
  Assert.IsTrue(IsRequested);

  const Pending = FModel.PendingImageSources;
  Assert.AreEqual(1, Integer(Length(Pending)));
  Assert.AreEqual(ImageSource, Pending[0]);
end;

procedure TMarkdownViewerModelTests.ImageArrived_TriggersRelayoutExactlyOnce;
begin
  LoadImageDocument;
  Assert.AreEqual(1, FModel.LayoutCount);

  FModel.NotifyImageArrived(ImageSource, TLayoutSizeF.Create(LoadedImageWidth, LoadedImageHeight));

  Assert.AreEqual(2, FModel.LayoutCount);
  const IsLoaded = (FModel.ImageSlotState(ImageSource) = TMarkdownImageSlotState.Loaded);
  Assert.IsTrue(IsLoaded);

  var Size: TLayoutSizeF;
  Assert.IsTrue(FModel.TryGetImageSize(ImageSource, Size));
  AssertSingle(LoadedImageWidth, Size.Width);
  AssertSingle(LoadedImageHeight, Size.Height);

  FModel.NotifyImageArrived(ImageSource, TLayoutSizeF.Create(LoadedImageWidth, LoadedImageHeight));
  Assert.AreEqual(2, FModel.LayoutCount);
  Assert.AreEqual(0, Integer(Length(FModel.PendingImageSources)));
end;

procedure TMarkdownViewerModelTests.ImageFailed_MarksSlotFailed;
begin
  LoadImageDocument;

  FModel.NotifyImageFailed(ImageSource);

  const IsFailed = (FModel.ImageSlotState(ImageSource) = TMarkdownImageSlotState.Failed);
  Assert.IsTrue(IsFailed);

  var Size: TLayoutSizeF;
  Assert.IsFalse(FModel.TryGetImageSize(ImageSource, Size));
  Assert.AreEqual(0, Integer(Length(FModel.PendingImageSources)));
end;

procedure TMarkdownViewerModelTests.ImageSlot_SurvivesDocumentUpdate_WhenUrlUnchanged;
begin
  LoadImageDocument;
  FModel.NotifyImageArrived(ImageSource, TLayoutSizeF.Create(LoadedImageWidth, LoadedImageHeight));

  FModel.Text := '# Title'#10#10 + ImageMarkdown;

  const StaysLoaded = (FModel.ImageSlotState(ImageSource) = TMarkdownImageSlotState.Loaded);
  Assert.IsTrue(StaysLoaded);

  var Size: TLayoutSizeF;
  Assert.IsTrue(FModel.TryGetImageSize(ImageSource, Size));
  Assert.AreEqual(0, Integer(Length(FModel.PendingImageSources)));
end;

procedure TMarkdownViewerModelTests.ImageSlotState_UnknownSource_ReturnsUnknown;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'plain';

  const IsUnknown = (FModel.ImageSlotState('missing.png') = TMarkdownImageSlotState.Unknown);
  Assert.IsTrue(IsUnknown);
end;

procedure TMarkdownViewerModelTests.FindText_IsCaseInsensitive_ReturnsRangesWithinRun;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Alpha beta ALPHA';

  const Ranges = FModel.FindText('alpha');

  Assert.AreEqual(2, Integer(Length(Ranges)));
  Assert.AreEqual(Ranges[0].ItemIndex, Ranges[1].ItemIndex);
  Assert.AreEqual(1, Ranges[0].StartCharacter);
  Assert.AreEqual(5, Ranges[0].CharacterCount);
  Assert.AreEqual(12, Ranges[1].StartCharacter);
  Assert.AreEqual(5, Ranges[1].CharacterCount);

  var Run: IDisplayTextRun;
  Assert.IsTrue(Supports(FModel.DisplayList.Items[Ranges[0].ItemIndex], IDisplayTextRun, Run));
  Assert.IsTrue(SameText('alpha', Copy(Run.Text, Ranges[0].StartCharacter, Ranges[0].CharacterCount)));
end;

procedure TMarkdownViewerModelTests.FindText_AcrossBlocks_ReturnsRangePerBlock;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'gone';

  const Ranges = FModel.FindText('one');

  Assert.AreEqual(2, Integer(Length(Ranges)));
  const ItemsDiffer = (Ranges[0].ItemIndex <> Ranges[1].ItemIndex);
  Assert.IsTrue(ItemsDiffer);
  Assert.AreEqual(1, Ranges[0].StartCharacter);
  Assert.AreEqual(2, Ranges[1].StartCharacter);
end;

procedure TMarkdownViewerModelTests.FindText_NoMatch_ReturnsEmpty;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta';

  const Matches = FModel.FindText('zulu');
  Assert.AreEqual(0, Integer(Length(Matches)));
end;

procedure TMarkdownViewerModelTests.FindText_EmptyNeedle_ReturnsEmpty;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta';

  const Matches = FModel.FindText('');
  Assert.AreEqual(0, Integer(Length(Matches)));
end;

procedure TMarkdownViewerModelTests.FindText_NonAsciiNeedle_KeepsSourceOffsets;
begin
  const Sharp = #$00DF;
  const AccentLower = #$00E9;
  const AccentUpper = #$00C9;
  const LowerWord = 'caf' + AccentLower;

  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'gro' + Sharp + ' ' + LowerWord;

  const Ranges = FModel.FindText('CAF' + AccentUpper);

  Assert.AreEqual(1, Integer(Length(Ranges)));
  Assert.AreEqual(6, Ranges[0].StartCharacter);
  Assert.AreEqual(4, Ranges[0].CharacterCount);

  var Run: IDisplayTextRun;
  Assert.IsTrue(Supports(FModel.DisplayList.Items[Ranges[0].ItemIndex], IDisplayTextRun, Run));
  Assert.AreEqual(LowerWord, Copy(Run.Text, Ranges[0].StartCharacter, Ranges[0].CharacterCount));
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_FirstSearch_SelectsFirstMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Alpha beta alpha';

  var Match: TMarkdownFoundRange;
  const Found = FModel.TrySelectNextMatch('alpha', Match);

  Assert.IsTrue(Found);
  Assert.AreEqual(1, Match.StartCharacter);
  Assert.AreEqual('Alpha', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_RepeatedSearch_SelectsNextMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Alpha beta alpha';

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('alpha', Match);
  FModel.TrySelectNextMatch('alpha', Match);

  Assert.AreEqual(12, Match.StartCharacter);
  Assert.AreEqual('alpha', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_AfterLastMatch_WrapsToFirstMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'gone';

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('one', Match);
  const FirstItemIndex = Match.ItemIndex;
  FModel.TrySelectNextMatch('one', Match);
  FModel.TrySelectNextMatch('one', Match);

  Assert.AreEqual(FirstItemIndex, Match.ItemIndex);
  Assert.AreEqual(1, Match.StartCharacter);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_SelectionInsideDocument_SelectsMatchAfterSelection;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';
  FModel.SelectWordAt(TLayoutPointF.Create(75, FirstLineY));

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('alpha', Match);

  Assert.AreEqual(12, Match.StartCharacter);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_NoMatch_ReturnsFalseAndKeepsSelection;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta';

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('beta', Match);
  const Found = FModel.TrySelectNextMatch('zulu', Match);

  Assert.IsFalse(Found);
  Assert.AreEqual('beta', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_AfterClick_SelectsMatchAfterCaret;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';
  FModel.SetSelectionAnchor(TLayoutPointF.Create(75, FirstLineY));

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('alpha', Match);

  Assert.AreEqual(12, Match.StartCharacter);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_CaretAtMatchStart_SelectsThatMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';
  FModel.SetSelectionAnchor(TLayoutPointF.Create(110, FirstLineY));

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('alpha', Match);

  Assert.AreEqual(12, Match.StartCharacter);
end;

procedure TMarkdownViewerModelTests.TrySelectPreviousMatch_AfterClick_SelectsMatchBeforeCaret;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';
  FModel.SetSelectionAnchor(TLayoutPointF.Create(75, FirstLineY));

  var Match: TMarkdownFoundRange;
  FModel.TrySelectPreviousMatch('alpha', Match);

  Assert.AreEqual(1, Match.StartCharacter);
end;

procedure TMarkdownViewerModelTests.TrySelectPreviousMatch_NoSelection_SelectsLastMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Alpha beta alpha';

  var Match: TMarkdownFoundRange;
  const Found = FModel.TrySelectPreviousMatch('alpha', Match);

  Assert.IsTrue(Found);
  Assert.AreEqual(12, Match.StartCharacter);
  Assert.AreEqual('alpha', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectPreviousMatch_AfterNextMatch_SelectsMatchBefore;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Alpha beta alpha';

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('alpha', Match);
  FModel.TrySelectNextMatch('alpha', Match);
  FModel.TrySelectPreviousMatch('alpha', Match);

  Assert.AreEqual(1, Match.StartCharacter);
  Assert.AreEqual('Alpha', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.SetViewport_WidthChangesAfterSelection_SelectionKeepsItsText(const FirstWidth,
  SecondWidth: Single);
begin
  FModel.SetViewport(FirstWidth, DefaultHeight);
  FModel.Text := WrappingMarkdown;
  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('omega', Match);

  FModel.SetViewport(SecondWidth, DefaultHeight);

  Assert.AreEqual('omega', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.NotifyImageArrived_AfterSelection_SelectionKeepsItsText;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ImageMarkdown + ' alpha beta'#10#10'omega';
  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('omega', Match);

  FModel.NotifyImageArrived(ImageSource, TLayoutSizeF.Create(LoadedImageWidth, LoadedImageHeight));

  Assert.AreEqual('omega', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_AfterRelayout_SelectsMatchAfterSelection;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := WrappingMarkdown + ' omega';
  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('omega', Match);

  FModel.SetViewport(WrapWidthCharacters * BaseCharWidth, DefaultHeight);
  FModel.TrySelectNextMatch('omega', Match);

  Assert.AreEqual(7, Match.StartCharacter);
end;

procedure TMarkdownViewerModelTests.TryFlush_SelectedTextBecomesOtherNode_ClearsSelection;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '[omega] beta';
  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('omega', Match);

  FModel.AppendMarkdown(#10#10'[omega]: /target', StartTime);
  FModel.TryFlush(StartTime + FlushIntervalValue);

  Assert.IsFalse(FModel.HasSelection);
end;

procedure TMarkdownViewerModelTests.MatchCount_MatchCase_CountsOnlyExactCase;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Alpha alpha ALPHA';

  const Actual = FModel.MatchCount('alpha', TMarkdownFindOptions.Create(True, False));

  Assert.AreEqual(1, Actual);
end;

procedure TMarkdownViewerModelTests.MatchCount_WholeWord_IgnoresPartialMatches;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'cat category cat';

  const Actual = FModel.MatchCount('cat', TMarkdownFindOptions.Create(False, True));

  Assert.AreEqual(2, Actual);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_MatchCase_SkipsOtherCase;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'Alpha alpha';

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('alpha', TMarkdownFindOptions.Create(True, False), Match);

  Assert.AreEqual(7, Match.StartCharacter);
end;

procedure TMarkdownViewerModelTests.HighlightMatches_WholeWord_MarksOnlyWholeWords;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'cat category cat';

  FModel.HighlightMatches('cat', TMarkdownFindOptions.Create(False, True));

  Assert.AreEqual(2, FModel.HighlightCount);
end;

procedure TMarkdownViewerModelTests.MatchIndex_SecondMatchSelected_ReturnsOne;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';
  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('alpha', Match);
  FModel.TrySelectNextMatch('alpha', Match);

  const Actual = FModel.MatchIndex('alpha', Default(TMarkdownFindOptions));

  Assert.AreEqual(1, Actual);
end;

procedure TMarkdownViewerModelTests.MatchIndex_NoMatchSelected_ReturnsMinusOne;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';
  SelectFromTo(60, FirstLineY, 100, FirstLineY);

  const Actual = FModel.MatchIndex('alpha', Default(TMarkdownFindOptions));

  Assert.AreEqual(-1, Actual);
end;

procedure TMarkdownViewerModelTests.TryGetScrollTarget_MatchBelowViewport_CentresIt;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := BuildTallMarkdown;
  const Matches = FModel.FindText('paragraph6');

  var Offset: Single;
  const ShouldScroll = FModel.TryGetScrollTarget(Matches[0], Offset);

  const MatchTop = 5 * (BaseLineHeight + BlockSpacingValue);
  Assert.IsTrue(ShouldScroll);
  AssertSingle(MatchTop - (SmallHeight - BaseLineHeight) / 2, Offset);
end;

procedure TMarkdownViewerModelTests.InlineHtml_StyleTag_HidesTheTagsAndStylesTheText;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'A <b>bold</b> word';

  FModel.SelectAll;

  Assert.AreEqual('A bold word', FModel.SelectedText);
  Assert.IsTrue(RunShowing('bold').Font.Bold);
end;

procedure TMarkdownViewerModelTests.InlineHtml_CommentAndUnknownTag_ShowOnlyTheText;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'shown<!-- hidden --> and <span>kept</span>';

  FModel.SelectAll;

  Assert.AreEqual('shown and kept', FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.InlineHtml_LineBreak_StartsANewLine;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := 'one<br>two';

  Assert.IsTrue(RunShowing('two').Bounds.Top > RunShowing('one').Bounds.Top);
end;

procedure TMarkdownViewerModelTests.InlineHtml_Anchor_IsALink;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := 'see <a href="https://example.com">the site</a>';

  var Link: IMarkdownLink;
  Assert.IsTrue(Supports(RunShowing('the site').Node, IMarkdownLink, Link));
  Assert.AreEqual('https://example.com', Link.Destination);
end;

procedure TMarkdownViewerModelTests.InlineHtml_SuperscriptAndSubscript_LeaveTheBaseline;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := 'm<sup>2</sup> H<sub>3</sub>';

  const Base = RunShowing('m');
  const Raised = RunShowing('2');
  const Lowered = RunShowing('3');
  Assert.IsTrue(Raised.Font.Size < Base.Font.Size, 'smaller');
  Assert.IsTrue(Raised.Bounds.Top < Base.Bounds.Top, 'raised');
  Assert.IsTrue(Lowered.Bounds.Bottom > Base.Bounds.Bottom, 'lowered');
end;

procedure TMarkdownViewerModelTests.HtmlBlock_SuperscriptAndSubscript_LeaveTheBaseline;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '<p>m<sup>2</sup> H<sub>3</sub></p>';

  const Base = RunShowing('m');
  const Raised = RunShowing('2');
  const Lowered = RunShowing('3');
  Assert.IsTrue(Raised.Font.Size < Base.Font.Size, 'smaller');
  Assert.IsTrue(Raised.Bounds.Top < Base.Bounds.Top, 'raised');
  Assert.IsTrue(Lowered.Bounds.Bottom > Base.Bounds.Bottom, 'lowered');
end;

procedure TMarkdownViewerModelTests.HtmlBlock_AlignCenter_CentresTheLine(const Html, Shown: string);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := Html;

  const Bounds = RunShowing(Shown).Bounds;
  Assert.AreEqual(DefaultWidth / 2, (Bounds.Left + Bounds.Right) / 2, 0.5);
end;

procedure TMarkdownViewerModelTests.HtmlBlock_AlignCenter_CentresEveryLineOnItsOwn;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '<p align="center">a<br>bbbb<br>cc</p>';

  for var Shown in TArray<string>.Create('a', 'bbbb', 'cc') do
  begin
    const Bounds = RunShowing(Shown).Bounds;
    Assert.AreEqual(DefaultWidth / 2, (Bounds.Left + Bounds.Right) / 2, 0.5, Shown);
  end;
end;

procedure TMarkdownViewerModelTests.HtmlBlock_AlignRight_EndsAtTheRightEdge;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '<p align="right">Signed</p>';

  Assert.AreEqual(DefaultWidth, RunShowing('Signed').Bounds.Right, 0.5);
end;

procedure TMarkdownViewerModelTests.HtmlBlock_AlignCenter_CentresAnImage;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '<p align="center"><img src="logo.png" alt="Logo"></p>';

  var Logo: IDisplayImage;
  for var Index := 0 to FModel.DisplayList.ItemCount - 1 do
  begin
    if Supports(FModel.DisplayList.Items[Index], IDisplayImage, Logo) then
      Break;
  end;

  Assert.IsNotNull(Logo, 'the image is laid out');
  Assert.AreEqual(DefaultWidth / 2, (Logo.Bounds.Left + Logo.Bounds.Right) / 2, 0.5);
end;

procedure TMarkdownViewerModelTests.HtmlBlock_WithoutAlign_StaysAtTheLeft;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '<p>Plain text</p>';

  Assert.AreEqual(0.0, RunShowing('Plain text').Bounds.Left, 0.01);
end;

// As README files write it: blank lines around the markdown, so the opening
// and the closing tag are blocks of their own.
procedure TMarkdownViewerModelTests.AlignedElement_WithBlankLines_CentresTheMarkdownInside;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '<div align="center">'#10#10'Inside'#10#10'</div>'#10#10'Outside';

  const Inside = RunShowing('Inside').Bounds;
  Assert.AreEqual(DefaultWidth / 2, (Inside.Left + Inside.Right) / 2, 0.5);
  Assert.AreEqual(0.0, RunShowing('Outside').Bounds.Left, 0.01, 'after the closing tag');
end;

procedure TMarkdownViewerModelTests.InlineHtml_Code_UsesTheCodeFont;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := 'press <kbd>Ctrl</kbd>';

  Assert.AreEqual(FTheme.CodeFont.FamilyName, RunShowing('Ctrl').Font.FamilyName);
end;

procedure TMarkdownViewerModelTests.InlineHtml_Mark_HighlightsTheText;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := 'a <mark>marked</mark> word';

  const Marked = RunShowing('marked').Bounds;
  var IsHighlighted := False;
  for var Index := 0 to FModel.DisplayList.ItemCount - 1 do
  begin
    var Rectangle: IDisplayRectangle;
    if not Supports(FModel.DisplayList.Items[Index], IDisplayRectangle, Rectangle) then
      Continue;

    const Bounds = Rectangle.Bounds;
    const CoversRun = ((Bounds.Left <= Marked.Left) and (Bounds.Right >= Marked.Right));
    if CoversRun and (Rectangle.FillColor = FTheme.MarkBackgroundColor) then
      IsHighlighted := True;
  end;
  Assert.IsTrue(IsHighlighted);
end;

procedure TMarkdownViewerModelTests.InlineHtml_CiteDefinitionVariable_AreItalic(const Markdown, Shown: string);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := Markdown;

  Assert.IsTrue(RunShowing(Shown).Font.Italic, 'italic');
  Assert.IsFalse(RunShowing('a').Font.Italic, 'the text around it stays upright');
end;

// The marks are drawn but not typed: copying the text takes them along, as a
// browser does.
procedure TMarkdownViewerModelTests.InlineHtml_Quote_ShowsQuotationMarks(const Markdown, Expected: string);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := Markdown;

  FModel.SelectAll;

  Assert.AreEqual(Expected, FModel.SelectedText);
end;

// The marks come from the tags, so the markdown of a selection holds the tags
// and not the marks as well.
procedure TMarkdownViewerModelTests.SelectedMarkdown_Quote_KeepsTheTagsWithoutTheMarks(const Markdown, Expected: string);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := Markdown;
  const OpeningMark = RunShowing(#$201C).Bounds;
  const ClosingMark = RunContaining(#$201D).Bounds;
  const LineMiddle = (OpeningMark.Top + OpeningMark.Bottom) / 2;
  FModel.SetSelectionAnchor(TLayoutPointF.Create(OpeningMark.Left, LineMiddle));
  FModel.SetSelectionExtent(TLayoutPointF.Create(ClosingMark.Right, LineMiddle));

  const Actual = FModel.SelectedMarkdown;

  Assert.AreEqual(Expected, Actual);
end;

// Where a quote ends without its closing tag, the closing mark is in the style
// of the quote itself, as a browser draws it.
procedure TMarkdownViewerModelTests.InlineHtml_UnclosedQuote_ClosingMarkKeepsTheStyleOfTheQuote(
  const Markdown: string; const IsItalic, IsBold: Boolean);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := Markdown;

  const ClosingMark = RunContaining(#$201D);
  Assert.AreEqual(IsItalic, ClosingMark.Font.Italic, 'italic');
  Assert.AreEqual(IsBold, ClosingMark.Font.Bold, 'bold');
end;

// The closing mark of a quote left open stands for the end of the quote's
// text, so the emphasis around it comes along whole.
procedure TMarkdownViewerModelTests.SelectedMarkdown_UnclosedQuoteInsideEmphasis_TakesTheEmphasisWhole;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '*<q>a* b';
  const OpeningMark = RunShowing(#$201C).Bounds;
  const ClosingMark = RunContaining(#$201D).Bounds;
  const LineMiddle = (OpeningMark.Top + OpeningMark.Bottom) / 2;
  SelectFromTo(OpeningMark.Left, LineMiddle, ClosingMark.Right, LineMiddle);

  const Actual = FModel.SelectedMarkdown;

  Assert.AreEqual('*<q>a*', Actual);
end;

// A selection over several lines copies whole lines, from the closing mark of
// a quote left open as from that of a closed one.
procedure TMarkdownViewerModelTests.SelectedMarkdown_FromImpliedClosingMarkIntoNextParagraph_TakesWholeLines;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'say <q>hi'#10#10'next';
  const ClosingRun = RunContaining(#$201D);
  const MarkIndex = Pos(#$201D, ClosingRun.Text);
  const TextBeforeMark = Copy(ClosingRun.Text, 1, MarkIndex - 1);
  const WidthBeforeMark = FMeasurer.MeasureText(TextBeforeMark, ClosingRun.Font).Width;
  const ClosingMarkLeft = ClosingRun.Bounds.Left + WidthBeforeMark;
  const FirstLineMiddle = (ClosingRun.Bounds.Top + ClosingRun.Bounds.Bottom) / 2;
  const NextParagraph = RunShowing('next').Bounds;
  const NextLineMiddle = (NextParagraph.Top + NextParagraph.Bottom) / 2;
  SelectFromTo(ClosingMarkLeft, FirstLineMiddle, NextParagraph.Right, NextLineMiddle);

  const Actual = FModel.SelectedMarkdown;

  Assert.AreEqual(Format('say <q>hi%0:s%0:snext', [sLineBreak]), Actual);
end;

// The closing mark after a linked image is drawn outside the link, so it does
// not open the link either.
procedure TMarkdownViewerModelTests.TryFindLink_ImpliedClosingMarkAfterLinkedImage_FindsNoLink;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := LinkedImageInUnclosedQuote;
  const ClosingMark = RunShowing(#$201D).Bounds;
  const MarkMiddle = TLayoutPointF.Create((ClosingMark.Left + ClosingMark.Right) / 2,
                                          (ClosingMark.Top + ClosingMark.Bottom) / 2);

  var Link: IMarkdownLink;
  const IsLink = TMarkdownHitTester.TryFindLink(FModel.DisplayList, MarkMiddle, Link);

  Assert.IsFalse(IsLink);
end;

procedure TMarkdownViewerModelTests.SelectedMarkdown_UnclosedQuoteEndingInLinkedImage_TakesTheLinkWhole;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := LinkedImageInUnclosedQuote;
  const OpeningMark = RunShowing(#$201C).Bounds;
  const ClosingMark = RunShowing(#$201D).Bounds;
  const LineMiddle = (ClosingMark.Top + ClosingMark.Bottom) / 2;
  SelectFromTo(OpeningMark.Left, LineMiddle, ClosingMark.Right, LineMiddle);

  const Actual = FModel.SelectedMarkdown;

  Assert.AreEqual('<q>[![i](x.png)](https://u)', Actual);
end;

procedure TMarkdownViewerModelTests.Text_TocMarker_ShowsTheHeadingsInsteadOfTheMarker;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '[[_TOC_]]'#10#10'# Alpha';

  Assert.AreEqual(2, FModel.MatchCount('Alpha'), 'once in the contents, once as the heading');
  Assert.AreEqual(0, FModel.MatchCount('TOC'));
end;

procedure TMarkdownViewerModelTests.Text_TocMarkerWithoutHeadings_ShowsNothing;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);

  FModel.Text := '[TOC]'#10#10'Only text';

  Assert.AreEqual(0, FModel.MatchCount('TOC'));
  Assert.AreEqual(1, FModel.MatchCount('Only text'));
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_HeadingFarDown_ReturnsItsTop;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := BuildTallMarkdown + #10#10'## Target';
  const HeadingRun = FModel.DisplayList.Items[FModel.FindText('Target')[0].ItemIndex];

  var Offset: Single;
  const IsFound = FModel.TryGetAnchorOffset('#target', Offset);

  Assert.IsTrue(IsFound);
  AssertSingle(HeadingRun.Bounds.Top, Offset);
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_PercentEncodedAnchor_FindsHeading;
begin
  const Caption = 'Caf'#$00E9;
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := BuildTallMarkdown + #10#10'## ' + Caption;

  var Offset: Single;
  const IsFound = FModel.TryGetAnchorOffset('#caf%C3%A9', Offset);

  Assert.IsTrue(IsFound);
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_UnknownAnchor_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := BuildTallMarkdown;

  var Offset: Single;
  const IsFound = FModel.TryGetAnchorOffset('#nowhere', Offset);

  Assert.IsFalse(IsFound);
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_HtmlTargetInView_IsFound(const Anchor: string);
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := HtmlTargetsMarkdown;

  var Offset: Single;
  const IsFound = FModel.TryGetAnchorOffset(Anchor, Offset);

  Assert.IsTrue(IsFound);
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_IdOnSpanFarDown_ReturnsTopOfItsLine;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := BuildTallMarkdown + #10#10'Text with <span id="spot">a target</span>.';
  const TargetRun = FModel.DisplayList.Items[FModel.FindText('a target')[0].ItemIndex];

  var Offset: Single;
  const IsFound = FModel.TryGetAnchorOffset('#spot', Offset);

  Assert.IsTrue(IsFound);
  AssertSingle(TargetRun.Bounds.Top, Offset);
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_IdOnHtmlBlockFarDown_ReturnsTopOfTheBlock;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := BuildTallMarkdown + #10#10'<div id="down">'#10'Down here'#10'</div>';
  const BlockRun = FModel.DisplayList.Items[FModel.FindText('Down here')[0].ItemIndex];

  var Offset: Single;
  const IsFound = FModel.TryGetAnchorOffset('#down', Offset);

  Assert.IsTrue(IsFound);
  AssertSingle(BlockRun.Bounds.Top, Offset);
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_NamedAnchorInClosedSection_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := HtmlTargetsMarkdown;

  var Offset: Single;
  const IsFound = FModel.TryGetAnchorOffset('#deep', Offset);

  Assert.IsFalse(IsFound, 'a target in a closed section is not laid out');
end;

procedure TMarkdownViewerModelTests.TryGetAnchorOffset_TagInCode_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  var Offset: Single;

  FModel.Text := 'Write `<a name="code"></a>` to mark a place.';
  const IsFoundInCodeSpan = FModel.TryGetAnchorOffset('#code', Offset);

  FModel.Text := Fence + #10'<div id="code"></div>'#10 + Fence;
  const IsFoundInCodeBlock = FModel.TryGetAnchorOffset('#code', Offset);

  Assert.IsFalse(IsFoundInCodeSpan, 'code span');
  Assert.IsFalse(IsFoundInCodeBlock, 'code block');
end;

procedure TMarkdownViewerModelTests.SelectedMarkdown_WordInBold_TakesTheMarksAlong;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'A **bold** word';
  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('bold', Match);

  const Actual = FModel.SelectedMarkdown;

  Assert.AreEqual('**bold**', Actual);
end;

procedure TMarkdownViewerModelTests.SelectedMarkdown_SelectAll_ReturnsTheWholeSource;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'See [the docs][ref].'#10#10'[ref]: docs.md';
  FModel.SelectAll;

  const Actual = FModel.SelectedMarkdown;

  Assert.AreEqual('See [the docs][ref].' + sLineBreak + sLineBreak + '[ref]: docs.md', Actual);
end;

procedure TMarkdownViewerModelTests.SelectedMarkdown_NoSelection_IsEmpty;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'A **bold** word';

  const Actual = FModel.SelectedMarkdown;

  Assert.AreEqual('', Actual);
end;

procedure TMarkdownViewerModelTests.Zoom_NewModel_IsDefault;
begin
  Assert.AreEqual(TMarkdownZoom.DefaultPercent, FModel.Zoom);
end;

procedure TMarkdownViewerModelTests.SetZoom_Double_DoublesLineHeight;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha';

  FModel.Zoom := 200;

  AssertSingle(2 * BaseLineHeight, FModel.DisplayList.Height);
end;

procedure TMarkdownViewerModelTests.SetZoom_Double_DoublesSpaceBetweenBlocks;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'two';

  FModel.Zoom := 200;

  const Matches = FModel.FindText('two');
  const Run = FModel.DisplayList.Items[Matches[0].ItemIndex];
  AssertSingle(2 * (BaseLineHeight + BlockSpacingValue), Run.Bounds.Top);
end;

procedure TMarkdownViewerModelTests.SetZoom_Double_LeavesAssignedThemeUnchanged;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha';
  const SizeBefore = FTheme.BaseFont.Size;

  FModel.Zoom := 200;

  AssertSingle(SizeBefore, FTheme.BaseFont.Size);
end;

procedure TMarkdownViewerModelTests.SetZoom_Double_DoublesLoadedImage;
const
  WideWidth = 1000.0;
begin
  FModel.SetViewport(WideWidth, DefaultHeight);
  FModel.Text := ImageMarkdown;
  FModel.NotifyImageArrived(ImageSource, TLayoutSizeF.Create(LoadedImageWidth, LoadedImageHeight));

  FModel.Zoom := 200;

  var ImageWidth := 0.0;
  for var Index := 0 to FModel.DisplayList.ItemCount - 1 do
  begin
    var Image: IDisplayImage;
    if Supports(FModel.DisplayList.Items[Index], IDisplayImage, Image) then
      ImageWidth := Image.Bounds.Width;
  end;
  AssertSingle(2 * LoadedImageWidth, ImageWidth);
end;

procedure TMarkdownViewerModelTests.SetZoom_OutOfRange_IsClamped;
const
  FarTooLarge = 1000;
begin
  FModel.Zoom := FarTooLarge;

  Assert.AreEqual(TMarkdownZoom.MaximumPercent, FModel.Zoom);
end;

procedure TMarkdownViewerModelTests.SetZoom_Double_KeepsTopLineAtTop;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := BuildTallMarkdown;
  const ParagraphPitch = BaseLineHeight + BlockSpacingValue;
  FModel.ScrollOffset := 5 * ParagraphPitch;

  FModel.Zoom := 200;

  AssertSingle(2 * 5 * ParagraphPitch, FModel.ScrollOffset);
end;

procedure TMarkdownViewerModelTests.HighlightMatches_SeveralMatches_ReturnsRectPerMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';

  FModel.HighlightMatches('alpha');

  const Rects = AllHighlightRects;
  Assert.AreEqual(2, FModel.HighlightCount);
  Assert.AreEqual(2, Integer(Length(Rects)));
  AssertSingle(Rects[0].Top, Rects[1].Top);
  AssertSingle(Rects[0].Width, Rects[1].Width);
  const IsSecondToTheRight = (Rects[1].Left >= Rects[0].Right);
  Assert.IsTrue(IsSecondToTheRight);
end;

procedure TMarkdownViewerModelTests.HighlightMatches_EmptyNeedle_HighlightsNothing;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';

  FModel.HighlightMatches('');

  Assert.AreEqual(0, FModel.HighlightCount);
  Assert.AreEqual(0, Integer(Length(AllHighlightRects)));
end;

procedure TMarkdownViewerModelTests.HighlightMatches_TextChanges_FollowsNewText;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha';
  FModel.HighlightMatches('alpha');

  FModel.Text := 'alpha beta alpha gamma alpha';

  Assert.AreEqual(3, FModel.HighlightCount);
end;

procedure TMarkdownViewerModelTests.ClearHighlights_AfterHighlight_RemovesRects;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha beta alpha';
  FModel.HighlightMatches('alpha');

  FModel.ClearHighlights;
  FModel.Text := 'alpha again';

  Assert.AreEqual(0, FModel.HighlightCount);
  Assert.AreEqual(0, Integer(Length(AllHighlightRects)));
end;

procedure TMarkdownViewerModelTests.HighlightRectsWithin_Viewport_ReturnsOnlyVisibleMarks;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := BuildTallMarkdown + #10#10'needle';
  FModel.HighlightMatches('Paragraph');

  const FirstRect = AllHighlightRects[0];
  const Viewport = TLayoutRectF.Create(0, FirstRect.Top, DefaultWidth, FirstRect.Bottom);
  const Visible = FModel.HighlightRectsWithin(Viewport);

  Assert.AreEqual(1, Integer(Length(Visible)));
  AssertSingle(FirstRect.Top, Visible[0].Top);
end;

procedure TMarkdownViewerModelTests.CodeBlockRegions_Empty_WhenNoCode;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'plain paragraph';

  Assert.AreEqual(0, Integer(Length(FModel.CodeBlockRegions)));
end;

procedure TMarkdownViewerModelTests.TryGetCodeBlockAt_InsideCodeBlock_ReturnsTextAndRect;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := Fence + #10 + 'alpha' + #10 + Fence;

  const Regions = FModel.CodeBlockRegions;
  Assert.AreEqual(1, Integer(Length(Regions)));
  const FirstRegion = Regions[0];

  var Region: TMarkdownCodeBlockRegion;
  const Center = TLayoutPointF.Create((FirstRegion.Rect.Left + FirstRegion.Rect.Right) / 2, (FirstRegion.Rect.Top + FirstRegion.Rect.Bottom) / 2);
  Assert.IsTrue(FModel.TryGetCodeBlockAt(Center, Region));
  Assert.AreEqual('alpha', Region.Text);
  AssertSingle(FirstRegion.Rect.Left, Region.Rect.Left);
  AssertSingle(FirstRegion.Rect.Top, Region.Rect.Top);
  AssertSingle(FirstRegion.Rect.Right, Region.Rect.Right);
  AssertSingle(FirstRegion.Rect.Bottom, Region.Rect.Bottom);
end;

procedure TMarkdownViewerModelTests.TryGetCodeBlockAt_MultiLineCode_KeepsInternalNewlines;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := Fence + #10 + 'alpha'#10'beta' + #10 + Fence;

  const Regions = FModel.CodeBlockRegions;
  Assert.AreEqual(1, Integer(Length(Regions)));
  const FirstRegion = Regions[0];

  var Region: TMarkdownCodeBlockRegion;
  const Center = TLayoutPointF.Create((FirstRegion.Rect.Left + FirstRegion.Rect.Right) / 2, (FirstRegion.Rect.Top + FirstRegion.Rect.Bottom) / 2);
  Assert.IsTrue(FModel.TryGetCodeBlockAt(Center, Region));
  Assert.AreEqual('alpha'#10'beta', Region.Text);
end;

procedure TMarkdownViewerModelTests.TryGetCodeBlockAt_OverParagraph_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'para'#10#10 + Fence + #10 + 'code' + #10 + Fence;

  var Region: TMarkdownCodeBlockRegion;
  Assert.IsFalse(FModel.TryGetCodeBlockAt(TLayoutPointF.Create(1, 0.5), Region));

  const Regions = FModel.CodeBlockRegions;
  Assert.AreEqual(1, Integer(Length(Regions)));
  const FirstRegion = Regions[0];
  const Center = TLayoutPointF.Create((FirstRegion.Rect.Left + FirstRegion.Rect.Right) / 2, (FirstRegion.Rect.Top + FirstRegion.Rect.Bottom) / 2);
  Assert.IsTrue(FModel.TryGetCodeBlockAt(Center, Region));
end;

procedure TMarkdownViewerModelTests.TryGetCodeBlockAt_OverHeading_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '# Heading'#10#10 + Fence + #10 + 'code' + #10 + Fence;

  var Region: TMarkdownCodeBlockRegion;
  Assert.IsFalse(FModel.TryGetCodeBlockAt(TLayoutPointF.Create(1, 0.5), Region));
end;

procedure TMarkdownViewerModelTests.CodeBlockRegions_TwoBlocks_ReturnsTwo;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := Fence + #10 + 'a' + #10 + Fence + #10#10 + 'mid' + #10#10 + Fence + #10 + 'b' + #10 + Fence;

  const Regions = FModel.CodeBlockRegions;
  Assert.AreEqual(2, Integer(Length(Regions)));
  Assert.IsTrue(Regions[0].Rect.Top < Regions[1].Rect.Top);
end;

procedure TMarkdownViewerModelTests.CodeBlockRegions_OverriddenBlock_IsExcluded;
begin
  TLayoutBlockOverrideRegistry.Register(TFakeCodeBlockOverride.Create, 0);
  try
    FModel.SetViewport(DefaultWidth, DefaultHeight);
    FModel.Text := Fence + #10 + 'x' + #10 + Fence;

    Assert.AreEqual(0, Integer(Length(FModel.CodeBlockRegions)));
  finally
    TLayoutBlockOverrideRegistry.Clear;
  end;
end;

procedure TMarkdownViewerModelTests.SetText_FailingBlockOverride_ShowsWholeDocument;
begin
  TLayoutBlockOverrideRegistry.Register(TFailingCodeBlockOverride.Create, 100);
  try
    FModel.SetViewport(DefaultWidth, DefaultHeight);
    FModel.Text := '# Title'#10#10 + Fence + #10 + 'code' + #10 + Fence + #10#10 + 'After';

    FModel.SelectAll;

    Assert.AreEqual('Title'#13#10#13#10'code'#13#10#13#10'After', FModel.SelectedText);
  finally
    TLayoutBlockOverrideRegistry.Clear;
  end;
end;

procedure TMarkdownViewerModelTests.SetText_FailingDocumentProcessor_ShowsWholeDocument;
begin
  TLayoutDocumentProcessorRegistry.Register(TFailingDocumentProcessor.ProcessorName, TFailingDocumentProcessor.Create);
  try
    FModel.SetViewport(DefaultWidth, DefaultHeight);
    FModel.Text := '# Title'#10#10'After';

    FModel.SelectAll;

    Assert.AreEqual('Title'#13#10#13#10'After', FModel.SelectedText);
  finally
    TLayoutDocumentProcessorRegistry.Clear;
  end;
end;

procedure TMarkdownViewerModelTests.SetText_FailingBlockOverride_ReportsExtensionError;
begin
  TLayoutBlockOverrideRegistry.Register(TFailingCodeBlockOverride.Create, 100);
  try
    FModel.OnExtensionError := RecordExtensionError;
    FModel.SetViewport(DefaultWidth, DefaultHeight);

    FModel.Text := Fence + #10 + 'code' + #10 + Fence;

    Assert.AreSame(FModel, FReportedSender);
    Assert.AreEqual(TFailingCodeBlockOverride.OverrideName, FReportedExtension);
    Assert.AreEqual(TFailingCodeBlockOverride.FailureMessage, FReportedMessage);
  finally
    TLayoutBlockOverrideRegistry.Clear;
  end;
end;

procedure TMarkdownViewerModelTests.SetText_FailingDocumentProcessor_ReportsExtensionError;
begin
  TLayoutDocumentProcessorRegistry.Register(TFailingDocumentProcessor.ProcessorName, TFailingDocumentProcessor.Create);
  try
    FModel.OnExtensionError := RecordExtensionError;
    FModel.SetViewport(DefaultWidth, DefaultHeight);

    FModel.Text := 'text';

    Assert.AreEqual(TFailingDocumentProcessor.ProcessorName, FReportedExtension);
    Assert.AreEqual(TFailingDocumentProcessor.FailureMessage, FReportedMessage);
  finally
    TLayoutDocumentProcessorRegistry.Clear;
  end;
end;

procedure TMarkdownViewerModelTests.RecordExtensionError(const Sender: TObject; const Extension: string;
  const Error: Exception);
begin
  FReportedSender := Sender;
  FReportedExtension := Extension;
  FReportedMessage := Error.Message;
end;

class function TMarkdownViewerModelTests.BuildTallMarkdown: string;
begin
  Result := '';

  for var Index := 1 to TallParagraphCount do
  begin
    if Result <> '' then
      Result := Result + #10#10;
    Result := Result + Format('paragraph%d', [Index]);
  end;
end;

procedure TMarkdownViewerModelTests.ToggleDisclosure_ClosedSection_ShowsContent;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;
  const ShownBeforeToggle = TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText);
  Assert.IsFalse(ShownBeforeToggle, 'a section starts closed');

  ToggleFirstDisclosure;

  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.ToggleDisclosure_Twice_HidesContentAgain;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;

  ToggleFirstDisclosure;
  ToggleFirstDisclosure;

  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.ToggleDisclosure_ClosingAtEnd_KeepsScrollInsideDocument;
begin
  FModel.SetViewport(DefaultWidth, SmallHeight);
  FModel.Text := '<details open>'#10'<summary>' + SummaryText + '</summary>'#10#10 + BuildTallMarkdown +
    #10#10'</details>';
  FModel.ScrollOffset := FModel.DisplayList.Height;
  Assert.IsTrue(FModel.ScrollOffset > 0, 'the open section is taller than the view');

  ToggleFirstDisclosure;

  const MaxOffset = Max(Single(0), FModel.DisplayList.Height - SmallHeight);
  AssertSingle(MaxOffset, FModel.ScrollOffset);
end;

procedure TMarkdownViewerModelTests.SetText_AfterToggle_KeepsSectionOpen;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;
  ToggleFirstDisclosure;

  FModel.Text := ClosedSectionMarkdown;

  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.SetText_TextAddedAboveOpenedSection_KeepsItOpen;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;
  ToggleFirstDisclosure;

  FModel.Text := 'A new line above.'#10#10 + ClosedSectionMarkdown;

  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.SetText_SummaryOfOpenedSectionChanged_ShowsItAsItsTagAsks;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;
  ToggleFirstDisclosure;

  FModel.Text := ClosedSectionMarkdown.Replace(SummaryText, 'Less');

  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.ToggleDisclosure_SecondSectionWithSameSummary_StaysClosed;
begin
  const OtherContentText = 'Other';
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown + #10#10 + ClosedSectionMarkdown.Replace(SectionContentText, OtherContentText);

  ToggleFirstDisclosure;

  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, OtherContentText));
end;

procedure TMarkdownViewerModelTests.ResetDisclosures_ThenSetText_ShowsSectionsAsTheirTagsAsk;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;
  ToggleFirstDisclosure;

  FModel.ResetDisclosures;
  FModel.Text := ClosedSectionMarkdown;

  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.ToggledDisclosures_HandedBack_ReopensSection;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;
  ToggleFirstDisclosure;
  const Toggled = FModel.ToggledDisclosures;
  FModel.ResetDisclosures;
  FModel.Text := ClosedSectionMarkdown;

  FModel.ToggledDisclosures := Toggled;

  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.ExtensionData_Nil_Raises;
begin
  const Previous = FModel.ExtensionData;

  Assert.WillRaise(
    procedure
    begin
      FModel.ExtensionData := nil;
    end,
    EMarkdownError,
    'Block overrides read the extension data without checking for nil');
  Assert.IsTrue(FModel.ExtensionData = Previous, 'The model keeps what it had');
end;

procedure TMarkdownViewerModelTests.ExtensionData_Set_LaysOutAgainWithIt;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'alpha';
  const LayoutsBefore = FModel.LayoutCount;
  const Data: IMarkdownExtensionData = TMarkdownExtensionData.Create;

  FModel.ExtensionData := Data;

  Assert.IsTrue(FModel.ExtensionData = Data);
  Assert.AreEqual(LayoutsBefore + 1, FModel.LayoutCount, 'Block overrides draw again from the new data');
end;

procedure TMarkdownViewerModelTests.TryGetDisclosureAt_PointBelowSummary_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;

  var Key: Integer;
  const Found = FModel.TryGetDisclosureAt(TLayoutPointF.Create(DefaultWidth / 2, ThirdLineY), Key);

  Assert.IsFalse(Found);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_MatchInClosedSection_OpensSectionAndSelectsMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown;

  var Match: TMarkdownFoundRange;
  const Found = FModel.TrySelectNextMatch(SectionContentText, Match);

  Assert.IsTrue(Found);
  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
  Assert.AreEqual(SectionContentText, FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_MatchInViewBeforeClosedSection_LeavesSectionClosed;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := SectionContentText + ' in view'#10#10 + ClosedSectionMarkdown;

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch(SectionContentText, Match);
  const CountWithSectionClosed = FModel.MatchCount(SectionContentText);
  FModel.TrySelectNextMatch(SectionContentText, Match);

  Assert.AreEqual(1, CountWithSectionClosed, 'the first match is in view, so the section stays closed');
  Assert.AreEqual(2, FModel.MatchCount(SectionContentText), 'the next search opens the section');
  Assert.AreEqual(1, FModel.MatchIndex(SectionContentText, Default(TMarkdownFindOptions)));
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_MatchInNestedClosedSections_OpensBoth;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '<details>'#10'<summary>Outer</summary>'#10#10 + ClosedSectionMarkdown + #10#10'</details>';

  var Match: TMarkdownFoundRange;
  const Found = FModel.TrySelectNextMatch(SectionContentText, Match);

  Assert.IsTrue(Found);
  Assert.AreEqual(SectionContentText, FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectNextMatch_MatchInClosedWholeSection_OpensIt;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '<details><summary>' + SummaryText + '</summary><p>' + SectionContentText + '</p></details>';

  var Match: TMarkdownFoundRange;
  const Found = FModel.TrySelectNextMatch(SectionContentText, Match);

  Assert.IsTrue(Found);
  Assert.AreEqual(SectionContentText, FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.TrySelectPreviousMatch_MatchInClosedSection_OpensSectionAndSelectsMatch;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ClosedSectionMarkdown + #10#10'After';

  var Match: TMarkdownFoundRange;
  const Found = FModel.TrySelectPreviousMatch(SectionContentText, Match);

  Assert.IsTrue(Found);
  Assert.AreEqual(SectionContentText, FModel.SelectedText);
end;

procedure TMarkdownViewerModelTests.RevealAnchor_HeadingInClosedSection_OpensSectionSoTheAnchorIsFound;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '<details>'#10'<summary>' + SummaryText + '</summary>'#10#10'## Target'#10#10'</details>';
  var Offset: Single;
  const FoundWhileClosed = FModel.TryGetAnchorOffset('#target', Offset);

  const Revealed = FModel.RevealAnchor('#target');

  Assert.IsFalse(FoundWhileClosed, 'a heading in a closed section is not laid out');
  Assert.IsTrue(Revealed);
  Assert.IsTrue(FModel.TryGetAnchorOffset('#target', Offset));
end;

procedure TMarkdownViewerModelTests.RevealAnchor_HeadingInView_ReturnsFalse;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '## Target'#10#10 + ClosedSectionMarkdown;

  const Revealed = FModel.RevealAnchor('#target');

  Assert.IsFalse(Revealed);
  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
end;

procedure TMarkdownViewerModelTests.RevealAnchor_NamedAnchorInClosedSection_OpensSectionSoTheAnchorIsFound;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := HtmlTargetsMarkdown;

  const Revealed = FModel.RevealAnchor('#deep');

  var Offset: Single;
  Assert.IsTrue(Revealed);
  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
  Assert.IsTrue(FModel.TryGetAnchorOffset('#deep', Offset));
end;

procedure TMarkdownViewerModelTests.RevealAnchor_IdInClosedWholeSection_OpensSectionSoTheAnchorIsFound;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '<details><summary>' + SummaryText + '</summary><p id="deep">' + SectionContentText +
    '</p></details>';
  var Offset: Single;
  const FoundWhileClosed = FModel.TryGetAnchorOffset('#deep', Offset);

  const Revealed = FModel.RevealAnchor('#deep');

  Assert.IsFalse(FoundWhileClosed, 'the content of a closed section is not laid out');
  Assert.IsTrue(Revealed);
  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
  Assert.IsTrue(FModel.TryGetAnchorOffset('#deep', Offset));
end;

procedure TMarkdownViewerModelTests.RevealAnchor_IdOnSummaryOfClosedWholeSection_LeavesItClosed;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '<details><summary id="sum">' + SummaryText + '</summary><p>' + SectionContentText +
    '</p></details>';

  const Revealed = FModel.RevealAnchor('#sum');

  var Offset: Single;
  Assert.IsFalse(Revealed);
  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
  Assert.IsTrue(FModel.TryGetAnchorOffset('#sum', Offset));
end;

procedure TMarkdownViewerModelTests.RevealAnchor_IdInWholeSectionOpenByDefault_LeavesItOpen;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '<details open><summary>' + SummaryText + '</summary><p id="deep">' + SectionContentText +
    '</p></details>';

  const Revealed = FModel.RevealAnchor('#deep');

  var Offset: Single;
  Assert.IsFalse(Revealed);
  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(FModel.DisplayList, SectionContentText));
  Assert.IsTrue(FModel.TryGetAnchorOffset('#deep', Offset));
end;

procedure TMarkdownViewerModelTests.Text_EditInOneBlock_LaysOutOnlyThatBlock;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'two'#10#10'three';

  FModel.Text := 'one'#10#10'two more'#10#10'three';

  const Recomputed = FModel.DisplayList.RecomputedBlockIndexes;
  Assert.AreEqual(1, Integer(Length(Recomputed)));
  Assert.AreEqual(1, Recomputed[0]);
end;

procedure TMarkdownViewerModelTests.Text_EditInOneBlock_MatchesFreshLayout;
begin
  const Edited = '# Title'#10#10'one'#10#10'two grown considerably longer so that it wraps'#10#10'- three'#10'- four';
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '# Title'#10#10'one'#10#10'two'#10#10'- three'#10'- four';
  FModel.Text := Edited;

  const Fresh = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Fresh.SetViewport(DefaultWidth, DefaultHeight);
    Fresh.Text := Edited;

    Assert.AreEqual(Fresh.DisplayList.ItemCount, FModel.DisplayList.ItemCount, 'item count');
    for var Index := 0 to Fresh.DisplayList.ItemCount - 1 do
    begin
      const Expected = Fresh.DisplayList.Items[Index].Bounds;
      const Actual = FModel.DisplayList.Items[Index].Bounds;
      AssertSingle(Expected.Left, Actual.Left);
      AssertSingle(Expected.Top, Actual.Top);
      AssertSingle(Expected.Bottom, Actual.Bottom);
    end;
    AssertSingle(Fresh.DisplayList.Height, FModel.DisplayList.Height);
  finally
    Fresh.Free;
  end;
end;

procedure TMarkdownViewerModelTests.Text_EditAbove_SelectedMarkdownOfLaterBlockIsItsSource;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'two **three**';
  FModel.Text := 'one more'#10#10'two **three**';

  var Match: TMarkdownFoundRange;
  FModel.TrySelectNextMatch('three', Match);

  Assert.AreEqual('**three**', FModel.SelectedMarkdown);
end;

procedure TMarkdownViewerModelTests.Text_EditAbove_AnchorOfLaterHeadingMatchesFreshLayout;
begin
  const Edited = 'one more'#10'and more'#10#10'## Target';
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := 'one'#10#10'## Target';
  FModel.Text := Edited;

  const Fresh = TMarkdownViewerModel.Create(FTheme, FMeasurer);
  try
    Fresh.SetViewport(DefaultWidth, DefaultHeight);
    Fresh.Text := Edited;

    var Expected: Single;
    var Actual: Single;
    Assert.IsTrue(Fresh.TryGetAnchorOffset('#target', Expected));
    Assert.IsTrue(FModel.TryGetAnchorOffset('#target', Actual));
    AssertSingle(Expected, Actual);
  finally
    Fresh.Free;
  end;
end;

procedure TMarkdownViewerModelTests.ToggleFirstDisclosure;
begin
  var Key: Integer;
  const Found = FModel.TryGetDisclosureAt(TLayoutPointF.Create(DefaultWidth / 2, FirstLineY), Key);
  Assert.IsTrue(Found, 'the first line is a summary');

  FModel.ToggleDisclosure(Key);
end;

procedure TMarkdownViewerModelTests.SourceLineToScrollOffset_BlocksRegroupedByProcessor_IsTopOfThatLine;
begin
  TLayoutDocumentProcessorRegistry.Register(TRegroupingDocumentProcessor.ProcessorName,
    TRegroupingDocumentProcessor.Create);
  try
    FModel.SetViewport(DefaultWidth, DefaultHeight);
    FModel.Text := 'one'#10#10'two'#10#10'three'#10#10'four';

    const FourthParagraph = RunShowing('four');
    AssertSingle(FourthParagraph.Bounds.Top, FModel.SourceLineToScrollOffset(6));
  finally
    TLayoutDocumentProcessorRegistry.Clear;
  end;
end;

procedure TMarkdownViewerModelTests.SourceLineToScrollOffset_NarrowerViewport_FollowsTheNewLayout;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := WrappingMarkdown;
  const WideOffset = FModel.SourceLineToScrollOffset(2);

  FModel.SetViewport(WrapWidthCharacters * BaseCharWidth, DefaultHeight);
  const NarrowOffset = FModel.SourceLineToScrollOffset(2);

  const LastParagraph = RunShowing('omega');
  Assert.IsTrue(NarrowOffset > WideOffset, 'the wrapped paragraph pushes the last line down');
  AssertSingle(LastParagraph.Bounds.Top, NarrowOffset);
end;

function TMarkdownViewerModelTests.RunShowing(const Text: string): IDisplayTextRun;
begin
  for var Index := 0 to FModel.DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsRun = Supports(FModel.DisplayList.Items[Index], IDisplayTextRun, Run);
    if IsRun and (Run.Text.Trim = Text) then
    begin
      Result := Run;
      Exit;
    end;
  end;

  Assert.Fail(Format('No run shows "%s"', [Text]));
end;

function TMarkdownViewerModelTests.RunContaining(const Text: string): IDisplayTextRun;
begin
  for var Index := 0 to FModel.DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsRun = Supports(FModel.DisplayList.Items[Index], IDisplayTextRun, Run);
    if IsRun and Run.Text.Contains(Text) then
    begin
      Result := Run;
      Exit;
    end;
  end;

  Assert.Fail(Format('No run contains "%s"', [Text]));
end;

function TMarkdownViewerModelTests.AllHighlightRects: TArray<TLayoutRectF>;
begin
  const WholeDocument = TLayoutRectF.Create(0, 0, DefaultWidth, FModel.DisplayList.Height);
  Result := FModel.HighlightRectsWithin(WholeDocument);
end;

class procedure TMarkdownViewerModelTests.AssertSingle(const Expected, Actual: Single);
begin
  Assert.AreEqual(Double(Expected), Double(Actual), SingleTolerance);
end;

procedure TMarkdownViewerModelTests.SelectFromTo(const AnchorX, AnchorY, ExtentX, ExtentY: Single);
begin
  FModel.SetSelectionAnchor(TLayoutPointF.Create(AnchorX, AnchorY));
  FModel.SetSelectionExtent(TLayoutPointF.Create(ExtentX, ExtentY));
end;

procedure TMarkdownViewerModelTests.ImagesArrived_InsideOneUpdate_AreLaidOutOnce;
begin
  const Sources: TArray<string> = ['a.png', 'b.png', 'c.png'];
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := '![a](a.png) ![b](b.png) ![c](c.png)';
  const LayoutsBefore = FModel.LayoutCount;

  FModel.BeginImageUpdate;
  for var Source in Sources do
  begin
    FModel.NotifyImageArrived(Source, TLayoutSizeF.Create(LoadedImageWidth, LoadedImageHeight));
  end;
  const LayoutsWhileCollecting = FModel.LayoutCount;
  FModel.EndImageUpdate;

  Assert.AreEqual(LayoutsBefore, LayoutsWhileCollecting);
  Assert.AreEqual(LayoutsBefore + 1, FModel.LayoutCount);
end;

procedure TMarkdownViewerModelTests.ImageUpdate_WithoutArrivedImages_DoesNotLayOutAgain;
begin
  LoadImageDocument;
  const LayoutsBefore = FModel.LayoutCount;

  FModel.BeginImageUpdate;
  FModel.NotifyImageFailed(ImageSource);
  FModel.EndImageUpdate;

  Assert.AreEqual(LayoutsBefore, FModel.LayoutCount);
end;

procedure TMarkdownViewerModelTests.LoadImageDocument;
begin
  FModel.SetViewport(DefaultWidth, DefaultHeight);
  FModel.Text := ImageMarkdown;
end;

end.

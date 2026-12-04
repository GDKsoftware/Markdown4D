unit Markdown4D.Vcl.Viewer.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  DUnitX.TestFramework,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Vcl.Painter,
  Markdown4D.Vcl.Viewer,
  Markdown4D.Tests.HostForm;

type
  TTestableVclViewer = class(TMarkdownViewer)
  public
    function SimulateWheel(const WheelDelta: Integer; const Shift: TShiftState = []): Boolean;
    procedure SimulateKeyDown(const Key: Word; const Shift: TShiftState);
    procedure SimulateMiddlePress;
    procedure SimulateKeyFromMessageLoop(const Key: Word);
    procedure SendMouse(const Message: Cardinal; const X, Y: Integer);
    function IsWaitingToSettle: Boolean;
  end;

  [TestFixture]
  TMarkdownVclViewerTests = class
  private
    const
      HostWidth = 400;
      HostHeight = 120;
      ShortMarkdown = 'one line';
      ParagraphCount = 40;
      RepeatedWordMarkdown = 'Alpha beta alpha';
      RepeatedWord = 'alpha';
      LastParagraph = 'Paragraph 39';
      SecondParagraph = 'Paragraph 01';
      ScaleTolerance = 0.1;
      GrowthNumerator = 3;
      GrowthDenominator = 2;
      ClickMarkdown = 'alpha';
      FormulaMarkdown = 'ratio $\frac{a}{b}$ done';
      FormulaAsText = 'ratio a/b done';
      LinkMarkdown = '[alpha](https://example.com)';
      DragDistance = 40;
      SectionContentText = 'Body';
      ClosedSectionMarkdown = '<details>'#10'<summary>More</summary>'#10#10 + SectionContentText + #10#10'</details>';
      KernedMarkdown = 'AVATAR WAVY Tokyo';
      ToggleHostWidth = 809;
      ToggleHostHeight = 900;
      ToggleMargin = 16;
      SettleTimeoutMilliseconds = 2000;
      MessagePollMilliseconds = 5;
    var
      FHostForm: TTestHostForm;
      FReportedSender: TObject;
      FFormKeyCount: Integer;
      FAutoScrollChangeCount: Integer;
      FZoomChangeCount: Integer;
      FClickCount: Integer;
      FDoubleClickCount: Integer;
      FLinkClickCount: Integer;
      FWikiLinkClickCount: Integer;
      FWikiLinkTarget: string;
      FWikiLinkHeading: string;
    function NewHostedViewer: TTestableVclViewer;
    // What Ctrl+Insert leaves on a clipboard that held 'earlier' while another
    // thread keeps it open for HoldMilliseconds.
    function CopiedOverHeldClipboard(const HoldMilliseconds: Cardinal): string;
    class function ScrollBarToggleMarkdown: string; static;
    class function ScrollBarTogglesUntilSettled(const Viewer: TTestableVclViewer): Integer; static;
    class function ShowsVerticalScrollBar(const Viewer: TMarkdownViewer): Boolean; static;
    class function TryDispatchMessageOrWait: Boolean; static;
    function NewViewerOnPreviewingForm: TTestableVclViewer;
    procedure RecordFormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure RecordAutoScrollChange(Sender: TObject);
    procedure RecordZoomChange(Sender: TObject);
    function NewClickRecordingViewer(const Markdown: string): TTestableVclViewer;
    class function FirstTextRunCenter(const Viewer: TMarkdownViewer): TPoint; static;
    procedure RecordClick(Sender: TObject);
    procedure RecordDoubleClick(Sender: TObject);
    procedure RecordLinkClick(const Sender: TObject; const Url: string);
    procedure RecordWikiLinkClick(const Sender: TObject; const Target, Heading: string);
    function NewWikiLinkViewer(const Markdown: string): TTestableVclViewer;
    class procedure ClickFirstTextRun(const Viewer: TTestableVclViewer); static;
    class function FirstTextRunBounds(const Viewer: TMarkdownViewer): TLayoutRectF; static;
    procedure RecordExtensionError(const Sender: TObject; const Extension: string; const Error: Exception);

  public
    [TearDown]
    procedure TearDown;

    [Test]
    procedure Wheel_ContentFitsViewport_LeavesWheelUnhandled;

    [Test]
    procedure Wheel_ContentOverflowsViewport_ScrollsAndHandles;

    [Test]
    procedure Keyboard_CtrlA_SelectsWholeDocument;

    [Test]
    procedure FormulaCopyText_ByDefault_CopiesFormulaAsTeX;

    [Test]
    procedure FormulaCopyText_Readable_CopiesFormulaAsText;

    [Test]
    procedure HtmlBlock_Quote_CopiesTheQuotationMarks;

    [Test]
    procedure Relayout_AfterExtensionDataChanged_LaysOutAgain;

    [Test]
    procedure ToggledSections_KeyOfSectionInABox_OpensIt;

    [Test]
    [TestCase('On', 'True,**bold**')]
    [TestCase('Off', 'False,bold')]
    procedure Keyboard_CtrlShiftC_CopiesMarkdownWhenOffered(const CopyAsMarkdown: Boolean; const Expected: string);

    [Test]
    procedure Keyboard_CtrlInsert_CopiesTheSelection;

    [Test]
    procedure Keyboard_CtrlInsert_CopiesOnceAHeldClipboardIsFree;

    [Test]
    procedure Keyboard_CtrlInsert_CopiesNothingWhileTheClipboardStaysHeld;

    [Test]
    procedure CtrlWheel_Up_ZoomsInOneLevel;

    [Test]
    [TestCase('MainKeyboard', '187')]
    [TestCase('NumericKeypad', '107')]
    procedure Keyboard_CtrlPlus_ZoomsInOneLevel(const Key: Word);

    [Test]
    procedure Keyboard_CtrlZero_ResetsZoom;

    [Test]
    procedure Zoom_Changed_RaisesOnZoomChange;

    [Test]
    procedure Keyboard_ArrowDown_ScrollsOverflowingContent;

    [Test]
    procedure FindText_RepeatedSearch_SelectsNextMatch;

    [Test]
    procedure FindPrevious_NoSelection_SelectsLastMatch;

    [Test]
    procedure FindText_MatchInView_KeepsScrollPosition;

    [Test]
    procedure FindText_MatchBelowView_ScrollsToMatch;

    [Test]
    procedure HighlightMatches_SeveralMatches_CountsEveryMatch;

    [Test]
    procedure ScaleForPPI_OnHostForm_ScalesText;

    [Test]
    procedure TextRendering_Default_IsDirectWrite;

    [Test]
    procedure TextRendering_Gdi_MeasuresTheTextAgain;

    [Test]
    [TestCase('QuickLayout', 'False')]
    [TestCase('SlowLayout', 'True')]
    procedure Text_ContentThatTogglesTheScrollBar_FinishesWithTheBarShown(const IsLayoutSlow: Boolean);

    [Test]
    [TestCase('ShopAt240', 'class-diagram-shop,240')]
    [TestCase('AnimalsAt240', 'class-diagram-animals,240')]
    [TestCase('ShopAt300', 'class-diagram-shop,300')]
    procedure Text_ClassDiagramInNarrowViewer_StaysInsideClientWidth(const CaseName: string; const Width: Integer);

    [Test]
    procedure Text_FailingExtension_ReportsErrorWithViewerAsSender;

    [Test]
    procedure MiddlePress_OverflowingContent_IsAutoScrolling;

    [Test]
    procedure AutoScrollChange_StartAndStop_RaisedForBoth;

    [Test]
    procedure ShortcutKey_DuringAutoScroll_EndsItBeforeTheForm;

    [Test]
    procedure ShortcutKey_WithoutAutoScroll_ReachesTheForm;

    [Test]
    procedure Click_InText_RaisesOnClickOnce;

    [Test]
    procedure Click_OnLink_RaisesOnlyOnLinkClick;

    [Test]
    procedure Click_OnLinkToHeading_ScrollsThereInsteadOfOnLinkClick;

    [Test]
    procedure Click_OnLinkToNamedAnchorInClosedSection_OpensItAndScrollsThere;

    [Test]
    procedure Click_OnLinkToUnknownAnchor_RaisesOnLinkClick;

    [Test]
    procedure Click_OnWikiLink_RaisesOnWikiLinkClickWithTargetAndHeading;

    [Test]
    procedure Click_OnWikiLinkWithoutItsOwnHandler_RaisesOnLinkClick;

    [Test]
    procedure Click_OnWikiLinkToHeadingOfTheDocument_ScrollsThere;

    [Test]
    procedure Click_OnWikiLinkSyntaxWithTheExtensionOff_RaisesNoLinkClick;

    [Test]
    procedure SyntaxExtensions_SetAfterText_ReadsTheTextAgain;

    [Test]
    procedure Pipeline_OfTheApplication_IsWhatTextIsParsedWith;

    [Test]
    procedure SyntaxExtensions_SetAgainAfterAPipelineOfTheApplication_ReplacesIt;

    [Test]
    procedure Pipeline_SetToNil_GoesBackToTheSyntaxExtensions;

    [Test]
    procedure Drag_PastThreshold_RaisesNoClick;

    [Test]
    procedure DoubleClick_InText_RaisesOnDblClickOnReleaseAndKeepsWord;

    [Test]
    procedure Click_EndingAutoScroll_RaisesNoClick;

    [Test]
    procedure Click_OnSummary_OpensSection;

    [Test]
    procedure Click_OnSummaryOfOpenSection_ClosesIt;

    [Test]
    procedure Press_OnSummaryReleasedBelowIt_KeepsSectionClosed;
  end;

implementation

uses
  System.UITypes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Layout.BlockOverride,
  Markdown4D.Layout.Engine,
  Markdown4D.Layout.ResizePacer,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Extensions.Chart.BlockOverride,
  Markdown4D.Extensions.Mermaid,
  Markdown4D.Extensions.Mermaid.BlockOverride,
  Markdown4D.Mermaid.Corpus,
  Markdown4D.Tests.Pipeline.Helpers,
  Markdown4D.Tests.FailingExtensions,
  Markdown4D.Tests.DelayingProcessor,
  Markdown4D.Tests.VclClipboard,
  Markdown4D.Tests.ClipboardHold,
  Markdown4D.Tests.ClipboardSnapshot,
  Markdown4D.Tests.DisplayList.Helpers,
  Markdown4D.Tests.BoxOverride,
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Pipeline,
  Markdown4D.Extensions.WikiLinks;

const
  WikiLinkMarkdown = '[[note#A heading|text]]';
  WikiLinkToHeadingMarkdown = '[[#Target]]'#10#10'one'#10#10'two'#10#10'three'#10#10'four'#10#10'five'#10#10'six'#10#10'## Target';

function TTestableVclViewer.SimulateWheel(const WheelDelta: Integer; const Shift: TShiftState): Boolean;
begin
  Result := DoMouseWheel(Shift, WheelDelta, TPoint.Create(0, 0));
end;

function TTestableVclViewer.IsWaitingToSettle: Boolean;
begin
  Result := inherited IsWaitingToSettle;
end;

procedure TTestableVclViewer.SimulateKeyDown(const Key: Word; const Shift: TShiftState);
begin
  var PressedKey := Key;
  KeyDown(PressedKey, Shift);
end;

procedure TTestableVclViewer.SimulateMiddlePress;
begin
  MouseDown(TMouseButton.mbMiddle, [], 10, 10);
end;

// As the VCL message loop delivers a key: CN_KEYDOWN first, where menu and
// action shortcuts are handled, and WM_KEYDOWN only when nothing took it.
procedure TTestableVclViewer.SimulateKeyFromMessageLoop(const Key: Word);
begin
  const Handled = (Perform(CN_KEYDOWN, Key, 0) <> 0);
  if not Handled then
    Perform(WM_KEYDOWN, Key, 0);
end;

procedure TTestableVclViewer.SendMouse(const Message: Cardinal; const X, Y: Integer);
begin
  const IsPressed = ((Message = WM_LBUTTONDOWN) or (Message = WM_LBUTTONDBLCLK) or (Message = WM_MOUSEMOVE));
  var Keys: WPARAM := 0;
  if IsPressed then
    Keys := MK_LBUTTON;

  Perform(Message, Keys, MakeLParam(X, Y));
end;

procedure TMarkdownVclViewerTests.TearDown;
begin
  FHostForm.Free;
  FHostForm := nil;

  FFormKeyCount := 0;
  FAutoScrollChangeCount := 0;
  FZoomChangeCount := 0;
  FClickCount := 0;
  FDoubleClickCount := 0;
  FLinkClickCount := 0;
  FWikiLinkClickCount := 0;
  FWikiLinkTarget := '';
  FWikiLinkHeading := '';
end;

function TMarkdownVclViewerTests.NewHostedViewer: TTestableVclViewer;
begin
  FHostForm := TTestHostForm.Create(nil);
  FHostForm.ClientWidth := HostWidth;
  FHostForm.ClientHeight := HostHeight;

  Result := TTestableVclViewer.Create(FHostForm);
  Result.Visible := False;
  Result.Parent := FHostForm;
  Result.SetBounds(0, 0, HostWidth, HostHeight);
  Result.HandleNeeded;
end;

procedure TMarkdownVclViewerTests.Wheel_ContentFitsViewport_LeavesWheelUnhandled;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := ShortMarkdown;

  Assert.IsFalse(Viewer.SimulateWheel(-WHEEL_DELTA),
    'A viewer whose content fits should pass the wheel to its parent');
end;

procedure TMarkdownVclViewerTests.Wheel_ContentOverflowsViewport_ScrollsAndHandles;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := TMarkdownTestPipelineHelpers.ManyParagraphs(ParagraphCount);

  Assert.IsTrue(Viewer.SimulateWheel(-WHEEL_DELTA), 'A scrollable viewer should claim the wheel');
  Assert.IsTrue(Viewer.ScrollOffset > 0, 'The wheel should have scrolled the content down');
end;

procedure TMarkdownVclViewerTests.Keyboard_CtrlShiftC_CopiesMarkdownWhenOffered(const CopyAsMarkdown: Boolean;
  const Expected: string);
begin
  TClipboardSnapshot.RunPreserving(
    procedure
    begin
      if not TVclTestClipboard.IsAccessible then
        Assert.Pass(TClipboardHold.HeldMessage);

      const Viewer = NewHostedViewer;
      Viewer.Text := 'A **bold** word';
      Viewer.CopyAsMarkdown := CopyAsMarkdown;
      Viewer.FindText('bold');

      Viewer.SimulateKeyDown(Ord('C'), [ssCtrl, ssShift]);

      var Copied: string;
      Assert.IsTrue(TVclTestClipboard.TryGetText(Copied));
      Assert.AreEqual(Expected, Copied);
    end);
end;

procedure TMarkdownVclViewerTests.Keyboard_CtrlInsert_CopiesTheSelection;
begin
  TClipboardSnapshot.RunPreserving(
    procedure
    begin
      if not TVclTestClipboard.IsAccessible then
        Assert.Pass(TClipboardHold.HeldMessage);

      const Viewer = NewHostedViewer;
      Viewer.Text := 'A **bold** word';
      Viewer.FindText('bold');
      Assert.IsTrue(TVclTestClipboard.TrySetText('earlier'));

      Viewer.SimulateKeyDown(VK_INSERT, [ssCtrl]);

      var Copied: string;
      Assert.IsTrue(TVclTestClipboard.TryGetText(Copied));
      Assert.AreEqual('bold', Copied);
    end);
end;

procedure TMarkdownVclViewerTests.Keyboard_CtrlInsert_CopiesOnceAHeldClipboardIsFree;
begin
  const Copied = CopiedOverHeldClipboard(TClipboardHold.BriefMilliseconds);

  Assert.AreEqual('bold', Copied);
end;

// A clipboard that stays busy is a copy that did not happen and nothing more.
procedure TMarkdownVclViewerTests.Keyboard_CtrlInsert_CopiesNothingWhileTheClipboardStaysHeld;
begin
  const Copied = CopiedOverHeldClipboard(TClipboardHold.UntilFreed);

  Assert.AreEqual('earlier', Copied);
end;

function TMarkdownVclViewerTests.CopiedOverHeldClipboard(const HoldMilliseconds: Cardinal): string;
begin
  var Copied := '';

  TClipboardSnapshot.RunPreserving(
    procedure
    begin
      if not TVclTestClipboard.IsAccessible then
        Assert.Pass(TClipboardHold.HeldMessage);

      const Viewer = NewHostedViewer;
      Viewer.Text := 'A **bold** word';
      Viewer.FindText('bold');
      Assert.IsTrue(TVclTestClipboard.TrySetText('earlier'));

      const Hold = TClipboardHold.Create(HoldMilliseconds);
      try
        if not Hold.IsHeld then
          Assert.Pass(TClipboardHold.HeldMessage);

        Viewer.SimulateKeyDown(VK_INSERT, [ssCtrl]);
      finally
        Hold.Free;
      end;

      Assert.IsTrue(TVclTestClipboard.TryGetText(Copied));
    end);

  Result := Copied;
end;

procedure TMarkdownVclViewerTests.CtrlWheel_Up_ZoomsInOneLevel;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := ShortMarkdown;

  const Handled = Viewer.SimulateWheel(WHEEL_DELTA, [ssCtrl]);

  Assert.IsTrue(Handled);
  Assert.AreEqual(110, Viewer.Zoom);
end;

procedure TMarkdownVclViewerTests.Keyboard_CtrlPlus_ZoomsInOneLevel(const Key: Word);
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := ShortMarkdown;

  Viewer.SimulateKeyDown(Key, [ssCtrl]);

  Assert.AreEqual(110, Viewer.Zoom);
end;

procedure TMarkdownVclViewerTests.Keyboard_CtrlZero_ResetsZoom;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := ShortMarkdown;
  Viewer.Zoom := 200;

  Viewer.SimulateKeyDown(Ord('0'), [ssCtrl]);

  Assert.AreEqual(100, Viewer.Zoom);
end;

procedure TMarkdownVclViewerTests.Zoom_Changed_RaisesOnZoomChange;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := ShortMarkdown;
  Viewer.OnZoomChange := RecordZoomChange;

  Viewer.Zoom := 150;
  Viewer.Zoom := 150;

  Assert.AreEqual(1, FZoomChangeCount);
end;

// An extension that keeps what the reader did in the viewer's extension data
// asks for a new layout once it changes.
procedure TMarkdownVclViewerTests.Relayout_AfterExtensionDataChanged_LaysOutAgain;
begin
  TMarkdownLayoutEngine.RegisterBlockOverride(TBoxBlockOverride.Create, TBoxBlockOverride.Priority);
  try
    const Viewer = NewHostedViewer;
    Viewer.Text := '```box'#10'```'#10#10'after';
    const LayoutsBefore = Viewer.LayoutCount;
    const HeightBefore = Viewer.ContentHeight;

    Viewer.ExtensionData.SetValue(TBoxBlockOverride.OverrideName, TBoxHeight.Create(60));
    Viewer.Relayout;

    Assert.IsTrue(Viewer.LayoutCount > LayoutsBefore, 'laid out again');
    Assert.IsTrue(Viewer.ContentHeight > HeightBefore, 'the taller box pushes the text down');
  finally
    TMarkdownLayoutEngine.ClearBlockOverrides;
  end;
end;

// A section in content an extension lays out itself opens like one in the
// document.
procedure TMarkdownVclViewerTests.ToggledSections_KeyOfSectionInABox_OpensIt;
begin
  TMarkdownLayoutEngine.RegisterBlockOverride(TBoxBlockOverride.Create, TBoxBlockOverride.Priority);
  try
    const Viewer = NewHostedViewer;
    Viewer.Text := TBoxBlockOverride.Markdown(ClosedSectionMarkdown);
    const Keys = TMarkdownTestDisplayListHelpers.DisclosureKeys(Viewer.DisplayList);

    Viewer.ToggledSections := Keys;

    Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(Viewer.DisplayList, SectionContentText));
  finally
    TMarkdownLayoutEngine.ClearBlockOverrides;
  end;
end;

procedure TMarkdownVclViewerTests.Keyboard_CtrlA_SelectsWholeDocument;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := ShortMarkdown;

  Viewer.SimulateKeyDown(Ord('A'), [ssCtrl]);

  Assert.AreEqual(ShortMarkdown, Viewer.SelectedText);
end;

procedure TMarkdownVclViewerTests.FormulaCopyText_ByDefault_CopiesFormulaAsTeX;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := FormulaMarkdown;

  Viewer.SelectAll;

  Assert.AreEqual(FormulaMarkdown, Viewer.SelectedText);
end;

procedure TMarkdownVclViewerTests.FormulaCopyText_Readable_CopiesFormulaAsText;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := FormulaMarkdown;
  Viewer.FormulaCopyText := TMarkdownFormulaCopyText.Readable;

  Viewer.SelectAll;

  Assert.AreEqual(FormulaAsText, Viewer.SelectedText);
end;

procedure TMarkdownVclViewerTests.HtmlBlock_Quote_CopiesTheQuotationMarks;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := '<p>she said <q>hi</q></p>';

  Viewer.SelectAll;

  Assert.AreEqual('she said '#$201C'hi'#$201D, Viewer.SelectedText);
end;

procedure TMarkdownVclViewerTests.Keyboard_ArrowDown_ScrollsOverflowingContent;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := TMarkdownTestPipelineHelpers.ManyParagraphs(ParagraphCount);

  Viewer.SimulateKeyDown(VK_DOWN, []);

  Assert.IsTrue(Viewer.ScrollOffset > 0, 'The down arrow should scroll a viewer whose content overflows');
end;

procedure TMarkdownVclViewerTests.FindText_RepeatedSearch_SelectsNextMatch;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := RepeatedWordMarkdown;

  Viewer.FindText(RepeatedWord);
  Assert.AreEqual('Alpha', Viewer.SelectedText);

  Viewer.FindText(RepeatedWord);
  Assert.AreEqual('alpha', Viewer.SelectedText);
end;

procedure TMarkdownVclViewerTests.FindPrevious_NoSelection_SelectsLastMatch;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := RepeatedWordMarkdown;

  const Found = Viewer.FindPrevious(RepeatedWord);

  Assert.IsTrue(Found);
  Assert.AreEqual('alpha', Viewer.SelectedText);
end;

procedure TMarkdownVclViewerTests.FindText_MatchInView_KeepsScrollPosition;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := TMarkdownTestPipelineHelpers.ManyParagraphs(ParagraphCount);

  Viewer.FindText(SecondParagraph);

  Assert.AreEqual(0.0, Double(Viewer.ScrollOffset), 0.01);
end;

procedure TMarkdownVclViewerTests.FindText_MatchBelowView_ScrollsToMatch;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := TMarkdownTestPipelineHelpers.ManyParagraphs(ParagraphCount);

  Viewer.FindText(LastParagraph);

  Assert.IsTrue(Viewer.ScrollOffset > 0, 'A match below the viewport should be scrolled into view');
end;

procedure TMarkdownVclViewerTests.HighlightMatches_SeveralMatches_CountsEveryMatch;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := RepeatedWordMarkdown;

  Viewer.HighlightMatches(RepeatedWord);

  Assert.AreEqual(2, Viewer.HighlightCount);
  Assert.AreEqual(2, Viewer.FindMatchCount(RepeatedWord));
end;

procedure TMarkdownVclViewerTests.ScaleForPPI_OnHostForm_ScalesText;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := ShortMarkdown;
  const HeightBefore = FirstTextRunBounds(Viewer).Height;
  const ScaledPixelsPerInch = MulDiv(FHostForm.PixelsPerInch, GrowthNumerator, GrowthDenominator);

  FHostForm.ScaleForPPI(ScaledPixelsPerInch);

  const HeightAfter = FirstTextRunBounds(Viewer).Height;
  const ExpectedHeight = HeightBefore * GrowthNumerator / GrowthDenominator;
  Assert.AreEqual(ExpectedHeight, Double(HeightAfter), Double(HeightBefore * ScaleTolerance),
    'The text must grow with the form it is on, as the controls around it do');
end;

procedure TMarkdownVclViewerTests.TextRendering_Default_IsDirectWrite;
begin
  const Viewer = NewHostedViewer;

  Assert.AreEqual<TMarkdownTextRendering>(TMarkdownTextRendering.DirectWrite, Viewer.TextRendering);
end;

procedure TMarkdownVclViewerTests.TextRendering_Gdi_MeasuresTheTextAgain;
begin
  const Viewer = NewHostedViewer;
  Viewer.Text := KernedMarkdown;
  const DirectWriteWidth = FirstTextRunBounds(Viewer).Width;

  Viewer.TextRendering := TMarkdownTextRendering.Gdi;

  const GdiWidth = FirstTextRunBounds(Viewer).Width;
  Assert.AreNotEqual(Double(DirectWriteWidth), Double(GdiWidth),
    'Switching to Gdi must lay the text out with the widths GDI measures');
end;

// The document from the report of the hang: at the host size used below, laying it out
// without the scroll bar needs the bar, and laying it out with the bar does not.
class function TMarkdownVclViewerTests.ScrollBarToggleMarkdown: string;
begin
  const Lines: TArray<string> = [
    '## Q2 summary',
    '',
    'Sales went up **12%** compared to Q1, led by the *North* region.',
    '',
    '| Region | Q1 | Q2 | Change |',
    '|--------|---:|---:|-------:|',
    '| North  | 40 | 52 | +30% |',
    '| South  | 35 | 38 | +9% |',
    '| West   | 28 | 30 | +7% |',
    '',
    'Growth in the North: $\frac{52 - 40}{40} = 30\%$',
    '',
    '> [!TIP]',
    '> The South grew slowest. Start there next quarter.',
    '',
    '### Next steps',
    '',
    '- [x] Close the open deals in the North',
    '- [ ] Hire two account managers for the South',
    '',
    '```json',
    '{"type":"chart","data":{"type":"bar","data":{"labels":["North","South","West"],"datasets":[' +
      '{"label":"Q1","data":[40,35,28],"backgroundColor":"#1F4A7B"},' +
      '{"label":"Q2","data":[52,38,30],"backgroundColor":"#80D060"}]},' +
      '"options":{"plugins":{"title":{"display":true,"text":"Sales per region"},' +
      '"legend":{"position":"bottom"}}}}}',
    '```'];
  Result := string.Join(#10, Lines);
end;

// A slow layout waits for the width to settle, which must not let the bar toggle
// once per wait.
procedure TMarkdownVclViewerTests.Text_ContentThatTogglesTheScrollBar_FinishesWithTheBarShown(
  const IsLayoutSlow: Boolean);
begin
  var LayoutDelayMilliseconds: Cardinal := 0;
  if IsLayoutSlow then
    LayoutDelayMilliseconds := 2 * TMarkdownResizePacer.LiveLayoutMilliseconds;

  const DelayingProcessor: IMarkdownDocumentProcessor = TDelayingDocumentProcessor.Create(LayoutDelayMilliseconds);
  try
    TChartBlockOverride.RegisterOverride;
    TLayoutDocumentProcessorRegistry.Register(TDelayingDocumentProcessor.ProcessorName, DelayingProcessor);

    FHostForm := TTestHostForm.Create(nil);
    FHostForm.ClientWidth := ToggleHostWidth;
    FHostForm.ClientHeight := ToggleHostHeight;

    const Viewer = TTestableVclViewer.Create(FHostForm);
    Viewer.Parent := FHostForm;
    Viewer.AlignWithMargins := True;
    Viewer.Margins.SetBounds(ToggleMargin, ToggleMargin, ToggleMargin, ToggleMargin);
    Viewer.Align := alClient;
    FHostForm.Show;

    Viewer.Text := ScrollBarToggleMarkdown;
    const ToggleCount = ScrollBarTogglesUntilSettled(Viewer);

    const IsSettled = not Viewer.IsWaitingToSettle;
    Assert.IsTrue(IsSettled, 'The viewer must finish laying out');
    Assert.AreEqual(0, ToggleCount, 'The scroll bar must not keep toggling');
    const IsShown = ShowsVerticalScrollBar(Viewer);
    Assert.IsTrue(IsShown, 'The scroll bar must settle in its shown state');
  finally
    TMarkdownLayoutEngine.ClearBlockOverrides;
  end;
end;

// Runs the messages that arrive, timers included, until no layout of Viewer waits
// any more or SettleTimeoutMilliseconds have passed, and counts how often its bar
// appeared or disappeared meanwhile.
class function TMarkdownVclViewerTests.ScrollBarTogglesUntilSettled(const Viewer: TTestableVclViewer): Integer;
begin
  Result := 0;

  var WasShown := ShowsVerticalScrollBar(Viewer);
  const Deadline = GetTickCount64 + SettleTimeoutMilliseconds;
  while Viewer.IsWaitingToSettle do
  begin
    const IsPastDeadline = (GetTickCount64 >= Deadline);
    if IsPastDeadline then
      Exit;

    if not TryDispatchMessageOrWait then
      Exit;

    const IsShown = ShowsVerticalScrollBar(Viewer);
    const HasToggled = (IsShown <> WasShown);
    if HasToggled then
      Inc(Result);
    WasShown := IsShown;
  end;
end;

class function TMarkdownVclViewerTests.ShowsVerticalScrollBar(const Viewer: TMarkdownViewer): Boolean;
begin
  const Style = GetWindowLong(Viewer.Handle, GWL_STYLE);
  Result := ((Style and WS_VSCROLL) <> 0);
end;

// Dispatches the next message, or waits a moment when there is none. False when
// the message asks the application to quit; that one goes back on the queue.
class function TMarkdownVclViewerTests.TryDispatchMessageOrWait: Boolean;
begin
  Result := True;

  var Message: TMsg;
  const HasMessage = PeekMessage(Message, 0, 0, 0, PM_REMOVE);
  if not HasMessage then
  begin
    Sleep(MessagePollMilliseconds);
    Exit;
  end;

  const IsQuit = (Message.message = WM_QUIT);
  if IsQuit then
  begin
    PostQuitMessage(Message.wParam);
    Exit(False);
  end;

  TranslateMessage(Message);
  DispatchMessage(Message);
end;

procedure TMarkdownVclViewerTests.Text_ClassDiagramInNarrowViewer_StaysInsideClientWidth(const CaseName: string;
  const Width: Integer);
begin
  TMarkdownLayoutEngine.RegisterBlockOverride(TMermaidBlockOverride.Create, TMermaidBlockOverride.OverridePriority);
  TLayoutDocumentProcessorRegistry.Register(TMermaidExtension.ExtensionName, TMermaidExtension.CreateDocumentProcessor);
  try
    const Corpus = TMermaidCorpus.Create;
    try
      const Viewer = NewHostedViewer;
      Viewer.SetBounds(0, 0, Width, HostHeight);
      const CorpusCase = Corpus.FindCase(CaseName);
      Viewer.Text := CorpusCase.Markdown;

      const DisplayList = Viewer.DisplayList;
      const ClientWidth = Viewer.ClientWidth;
      Assert.AreEqual(Single(ClientWidth), DisplayList.Width, 0.5, 'The viewer lays out at its client width');

      var HasMarker := False;
      for var Index := 0 to DisplayList.ItemCount - 1 do
      begin
        const Item = DisplayList.Items[Index];
        const IsInside = (Item.Bounds.Left >= -0.5) and (Item.Bounds.Right <= ClientWidth + 0.5);
        Assert.IsTrue(IsInside, Format('Item %d spans %.1f..%.1f, outside the client width %d',
          [Index, Item.Bounds.Left, Item.Bounds.Right, ClientWidth]));

        if Item.Kind = TDisplayItemKind.Polygon then
          HasMarker := True;
      end;

      Assert.IsTrue(HasMarker, 'The fence must be drawn as a class diagram, markers included');
    finally
      Corpus.Free;
    end;
  finally
    TMarkdownLayoutEngine.ClearBlockOverrides;
  end;
end;
class function TMarkdownVclViewerTests.FirstTextRunBounds(const Viewer: TMarkdownViewer): TLayoutRectF;
begin
  Result := Default(TLayoutRectF);

  const DisplayList = Viewer.DisplayList;
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    if Supports(DisplayList.Items[Index], IDisplayTextRun, Run) then
    begin
      Result := Run.Bounds;
      Exit;
    end;
  end;

  Assert.Fail('The viewer laid out no text run');
end;

procedure TMarkdownVclViewerTests.Text_FailingExtension_ReportsErrorWithViewerAsSender;
begin
  TLayoutDocumentProcessorRegistry.Register(TFailingDocumentProcessor.ProcessorName, TFailingDocumentProcessor.Create);
  try
    const Viewer = NewHostedViewer;
    Viewer.OnExtensionError := RecordExtensionError;

    Viewer.Text := ShortMarkdown;

    Assert.AreSame(Viewer, FReportedSender, 'The viewer, not its internal model, must be the sender');
  finally
    TLayoutDocumentProcessorRegistry.Clear;
  end;
end;

procedure TMarkdownVclViewerTests.RecordExtensionError(const Sender: TObject; const Extension: string;
  const Error: Exception);
begin
  FReportedSender := Sender;
end;

procedure TMarkdownVclViewerTests.MiddlePress_OverflowingContent_IsAutoScrolling;
begin
  const Viewer = NewViewerOnPreviewingForm;

  Viewer.SimulateMiddlePress;

  Assert.IsTrue(Viewer.IsAutoScrolling);
end;

procedure TMarkdownVclViewerTests.AutoScrollChange_StartAndStop_RaisedForBoth;
begin
  const Viewer = NewViewerOnPreviewingForm;
  Viewer.OnAutoScrollChange := RecordAutoScrollChange;

  Viewer.SimulateMiddlePress;
  Viewer.SimulateKeyFromMessageLoop(VK_DOWN);

  Assert.AreEqual(2, FAutoScrollChangeCount);
  Assert.IsFalse(Viewer.IsAutoScrolling);
end;

procedure TMarkdownVclViewerTests.ShortcutKey_DuringAutoScroll_EndsItBeforeTheForm;
begin
  const Viewer = NewViewerOnPreviewingForm;
  Viewer.SimulateMiddlePress;

  Viewer.SimulateKeyFromMessageLoop(VK_F3);

  Assert.IsFalse(Viewer.IsAutoScrolling, 'The key must end autoscroll');
  Assert.AreEqual(0, FFormKeyCount, 'The key that ends autoscroll must not reach the form');
end;

procedure TMarkdownVclViewerTests.ShortcutKey_WithoutAutoScroll_ReachesTheForm;
begin
  const Viewer = NewViewerOnPreviewingForm;

  Viewer.SimulateKeyFromMessageLoop(VK_F3);

  Assert.AreEqual(1, FFormKeyCount);
end;

function TMarkdownVclViewerTests.NewViewerOnPreviewingForm: TTestableVclViewer;
begin
  Result := NewHostedViewer;
  Result.Text := TMarkdownTestPipelineHelpers.ManyParagraphs(ParagraphCount);

  FHostForm.KeyPreview := True;
  FHostForm.OnKeyDown := RecordFormKey;
end;

procedure TMarkdownVclViewerTests.RecordFormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  Inc(FFormKeyCount);
  Key := 0;
end;

procedure TMarkdownVclViewerTests.RecordAutoScrollChange(Sender: TObject);
begin
  Inc(FAutoScrollChangeCount);
end;

procedure TMarkdownVclViewerTests.RecordZoomChange(Sender: TObject);
begin
  Inc(FZoomChangeCount);
end;

procedure TMarkdownVclViewerTests.Click_InText_RaisesOnClickOnce;
begin
  const Viewer = NewClickRecordingViewer(ClickMarkdown);
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.AreEqual(1, FClickCount);
  Assert.AreEqual(0, FDoubleClickCount);
end;

procedure TMarkdownVclViewerTests.Click_OnLinkToHeading_ScrollsThereInsteadOfOnLinkClick;
begin
  const Viewer = NewClickRecordingViewer('[down](#target)'#10#10'one'#10#10'two'#10#10'three'#10#10'four'#10#10'five'#10#10'six'#10#10'## Target');
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.AreEqual(0, FLinkClickCount);
  Assert.IsTrue(Viewer.ScrollOffset > 0, 'The viewer should have scrolled to the heading');
end;

procedure TMarkdownVclViewerTests.Click_OnLinkToNamedAnchorInClosedSection_OpensItAndScrollsThere;
begin
  const Viewer = NewClickRecordingViewer('[down](#deep)'#10#10'one'#10#10'two'#10#10'three'#10#10'four'#10#10'five'#10#10'six'#10#10'<details>'#10'<summary>More</summary>'#10#10'<a name="deep"></a>'#10#10'Hidden text.'#10#10'</details>');
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.AreEqual(0, FLinkClickCount);
  Assert.IsTrue(Viewer.ScrollOffset > 0, 'The viewer should have scrolled to the anchor');
  Assert.AreEqual(1, Integer(Length(Viewer.ToggledSections)), 'The section around the anchor should be open');
end;

procedure TMarkdownVclViewerTests.Click_OnLinkToUnknownAnchor_RaisesOnLinkClick;
begin
  const Viewer = NewClickRecordingViewer('[down](#nowhere)');
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.AreEqual(1, FLinkClickCount);
end;

procedure TMarkdownVclViewerTests.Click_OnWikiLink_RaisesOnWikiLinkClickWithTargetAndHeading;
begin
  const Viewer = NewWikiLinkViewer(WikiLinkMarkdown);
  Viewer.OnWikiLinkClick := RecordWikiLinkClick;

  ClickFirstTextRun(Viewer);

  Assert.AreEqual(1, FWikiLinkClickCount);
  Assert.AreEqual('note', FWikiLinkTarget);
  Assert.AreEqual('A heading', FWikiLinkHeading);
  Assert.AreEqual(0, FLinkClickCount, 'The wiki link has a handler of its own');
end;

procedure TMarkdownVclViewerTests.Click_OnWikiLinkWithoutItsOwnHandler_RaisesOnLinkClick;
begin
  const Viewer = NewWikiLinkViewer(WikiLinkMarkdown);

  ClickFirstTextRun(Viewer);

  Assert.AreEqual(1, FLinkClickCount);
end;

procedure TMarkdownVclViewerTests.Click_OnWikiLinkToHeadingOfTheDocument_ScrollsThere;
begin
  const Viewer = NewWikiLinkViewer(WikiLinkToHeadingMarkdown);
  Viewer.OnWikiLinkClick := RecordWikiLinkClick;

  ClickFirstTextRun(Viewer);

  Assert.AreEqual(0, FWikiLinkClickCount);
  Assert.AreEqual(0, FLinkClickCount);
  Assert.IsTrue(Viewer.ScrollOffset > 0, 'The viewer should have scrolled to the heading');
end;

procedure TMarkdownVclViewerTests.Click_OnWikiLinkSyntaxWithTheExtensionOff_RaisesNoLinkClick;
begin
  const Viewer = NewClickRecordingViewer(WikiLinkMarkdown);
  Viewer.OnWikiLinkClick := RecordWikiLinkClick;

  ClickFirstTextRun(Viewer);

  Assert.AreEqual(0, FWikiLinkClickCount);
  Assert.AreEqual(0, FLinkClickCount);
  Assert.AreEqual(1, FClickCount, 'Without the extension the brackets are text');
end;

procedure TMarkdownVclViewerTests.SyntaxExtensions_SetAfterText_ReadsTheTextAgain;
begin
  const Viewer = NewClickRecordingViewer(WikiLinkMarkdown);
  Viewer.OnWikiLinkClick := RecordWikiLinkClick;

  Viewer.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];
  ClickFirstTextRun(Viewer);

  Assert.AreEqual(1, FWikiLinkClickCount);
end;

procedure TMarkdownVclViewerTests.Pipeline_OfTheApplication_IsWhatTextIsParsedWith;
begin
  const Viewer = NewClickRecordingViewer(WikiLinkMarkdown);
  Viewer.OnWikiLinkClick := RecordWikiLinkClick;

  Viewer.Pipeline := TMarkdownPipeline.Create.UseGfm.Use(TWikiLinkExtension.Create).Build;
  ClickFirstTextRun(Viewer);

  Assert.AreEqual(1, FWikiLinkClickCount);
end;

procedure TMarkdownVclViewerTests.SyntaxExtensions_SetAgainAfterAPipelineOfTheApplication_ReplacesIt;
begin
  const Viewer = NewWikiLinkViewer(WikiLinkMarkdown);
  Viewer.Pipeline := TMarkdownPipeline.Create.UseGfm.Build;

  Viewer.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];

  const Expected = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);
  Assert.IsTrue(Viewer.Pipeline = Expected, 'SyntaxExtensions should replace the pipeline of the application');
end;

procedure TMarkdownVclViewerTests.Pipeline_SetToNil_GoesBackToTheSyntaxExtensions;
begin
  const Viewer = NewWikiLinkViewer(WikiLinkMarkdown);
  Viewer.Pipeline := TMarkdownPipeline.Create.UseGfm.Build;

  Viewer.Pipeline := nil;

  const Expected = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);
  Assert.IsTrue(Viewer.Pipeline = Expected, 'Without a pipeline of its own the viewer reads with SyntaxExtensions');
  Assert.IsTrue(TMarkdownSyntaxExtension.WikiLinks in Viewer.SyntaxExtensions);
end;

function TMarkdownVclViewerTests.NewWikiLinkViewer(const Markdown: string): TTestableVclViewer;
begin
  Result := NewClickRecordingViewer(Markdown);
  Result.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];
end;

class procedure TMarkdownVclViewerTests.ClickFirstTextRun(const Viewer: TTestableVclViewer);
begin
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);
end;

procedure TMarkdownVclViewerTests.RecordWikiLinkClick(const Sender: TObject; const Target, Heading: string);
begin
  Inc(FWikiLinkClickCount);
  FWikiLinkTarget := Target;
  FWikiLinkHeading := Heading;
end;

procedure TMarkdownVclViewerTests.Click_OnLink_RaisesOnlyOnLinkClick;
begin
  const Viewer = NewClickRecordingViewer(LinkMarkdown);
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.AreEqual(1, FLinkClickCount);
  Assert.AreEqual(0, FClickCount, 'A click on a link is not a click in the text');
end;

procedure TMarkdownVclViewerTests.Drag_PastThreshold_RaisesNoClick;
begin
  const Viewer = NewClickRecordingViewer(ClickMarkdown);
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_MOUSEMOVE, Center.X + DragDistance, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X + DragDistance, Center.Y);

  Assert.AreEqual(0, FClickCount, 'A drag selects text and is no click');
end;

procedure TMarkdownVclViewerTests.DoubleClick_InText_RaisesOnDblClickOnReleaseAndKeepsWord;
begin
  const Viewer = NewClickRecordingViewer(ClickMarkdown);
  const Center = FirstTextRunCenter(Viewer);
  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Viewer.SendMouse(WM_LBUTTONDBLCLK, Center.X, Center.Y);
  const DoubleClicksWhilePressed = FDoubleClickCount;
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.AreEqual(0, DoubleClicksWhilePressed, 'The double click comes on release');
  Assert.AreEqual(1, FDoubleClickCount);
  Assert.AreEqual(1, FClickCount, 'The second press of a double click is no extra click');
  Assert.AreEqual(ClickMarkdown, Viewer.SelectedText);
end;

procedure TMarkdownVclViewerTests.Click_EndingAutoScroll_RaisesNoClick;
begin
  const Viewer = NewViewerOnPreviewingForm;
  Viewer.OnClick := RecordClick;
  Viewer.SimulateMiddlePress;

  Viewer.SendMouse(WM_LBUTTONDOWN, 10, 10);
  Viewer.SendMouse(WM_LBUTTONUP, 10, 10);

  Assert.IsFalse(Viewer.IsAutoScrolling);
  Assert.AreEqual(0, FClickCount, 'The click that ends autoscroll is no click in the text');
end;

procedure TMarkdownVclViewerTests.Click_OnSummary_OpensSection;
begin
  const Viewer = NewClickRecordingViewer(ClosedSectionMarkdown);
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(Viewer.DisplayList, SectionContentText));
  Assert.AreEqual(0, FClickCount, 'A click on a summary is not a click in the text');
end;

procedure TMarkdownVclViewerTests.Click_OnSummaryOfOpenSection_ClosesIt;
begin
  const Viewer = NewClickRecordingViewer(ClosedSectionMarkdown);
  const Center = FirstTextRunCenter(Viewer);
  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y);

  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(Viewer.DisplayList, SectionContentText));
end;

procedure TMarkdownVclViewerTests.Press_OnSummaryReleasedBelowIt_KeepsSectionClosed;
begin
  const Viewer = NewClickRecordingViewer(ClosedSectionMarkdown);
  const Center = FirstTextRunCenter(Viewer);

  Viewer.SendMouse(WM_LBUTTONDOWN, Center.X, Center.Y);
  Viewer.SendMouse(WM_LBUTTONUP, Center.X, Center.Y + DragDistance);

  Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(Viewer.DisplayList, SectionContentText));
end;

function TMarkdownVclViewerTests.NewClickRecordingViewer(const Markdown: string): TTestableVclViewer;
begin
  Result := NewHostedViewer;
  Result.Text := Markdown;
  Result.OnClick := RecordClick;
  Result.OnDblClick := RecordDoubleClick;
  Result.OnLinkClick := RecordLinkClick;
end;

class function TMarkdownVclViewerTests.FirstTextRunCenter(const Viewer: TMarkdownViewer): TPoint;
begin
  Result := TPoint.Zero;

  const DisplayList = Viewer.DisplayList;
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    if Supports(DisplayList.Items[Index], IDisplayTextRun, Run) then
    begin
      const Bounds = Run.Bounds;
      Result := TPoint.Create(Round((Bounds.Left + Bounds.Right) / 2), Round((Bounds.Top + Bounds.Bottom) / 2));
      Exit;
    end;
  end;

  Assert.Fail('The viewer laid out no text run');
end;

procedure TMarkdownVclViewerTests.RecordClick(Sender: TObject);
begin
  Inc(FClickCount);
end;

procedure TMarkdownVclViewerTests.RecordDoubleClick(Sender: TObject);
begin
  Inc(FDoubleClickCount);
end;

procedure TMarkdownVclViewerTests.RecordLinkClick(const Sender: TObject; const Url: string);
begin
  Inc(FLinkClickCount);
end;

end.
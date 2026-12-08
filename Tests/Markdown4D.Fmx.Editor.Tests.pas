unit Markdown4D.Fmx.Editor.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.Classes,
  System.UITypes,
  DUnitX.TestFramework,
  Markdown4D.Editor.Model,
  Markdown4D.Layout.KeyConvention,
  Markdown4D.Fmx.Viewer,
  Markdown4D.Fmx.Editor,
  Markdown4D.Tests.FmxClipboard,
  Markdown4D.Tests.FmxExtendedClipboard;

type
  TTestableFmxEditor = class(TMarkdownEditor)
  private
    const
      AutoScrollTimerIntervalMs = 50;
  public
    procedure SimulateMouseDown(const X, Y: Single; const Shift: TShiftState);
    procedure SimulateMouseMove(const X, Y: Single; const Shift: TShiftState);
    procedure SimulateMouseUp(const X, Y: Single; const Shift: TShiftState);
    procedure SimulateKeyDown(const Key: Word; const KeyChar: WideChar; const Shift: TShiftState);
    function SimulateWheel(const WheelDelta: Integer; const Shift: TShiftState = []): Boolean;
    procedure SimulateEnter;
    procedure SimulateExit;
    procedure PumpAutoScrollTimer;
    procedure SimulateMiddlePress;
    function SimulateDialogKey(const Key: Word): Word;
    procedure SimulatePress(const X, Y: Single; const Shift: TShiftState);
    procedure SimulateRelease(const X, Y: Single);
  end;

  [TestFixture]
  TMarkdownFmxEditorTests = class
  private
    const
      HeadingMarkdown = '# Heading';
      WikiLinkMarkdown = '[[note]]';
      PaintWidth = 200;
      PaintHeight = 60;
      MouseText = 'Hello world'#10'second';
      WordPairText = 'foo bar';
      TwoLineText = 'line one'#10'line two';
      SecondLineStart = 9;
      DeleteKeyChar = #127;
      FarRight = 100000;
      FarDown = 100000;
      ShortHeight = 100;
      ManyLineCount = 40;
      PreviewWidth = 400;
      PreviewScrollTarget = 40;
      LargePreviewZoom = 200;
      ThirdParagraphLine = 2;
      PixelTolerance = 0.5;
      ClickX = 20.0;
      ClickY = 8.0;
      DragDistance = 40.0;
      SelectableText = 'alpha beta';
      FirstWord = 'alpha';
      TextAfterFirstWord = ' beta';
      PastedPrefix = 'new ';
      FirstWordLength = Length(FirstWord);
      WindowsLineBreakText = 'one'#13#10'two';
      LineFeedText = 'one'#10'two';
      TypedCharacter = 'x';
      NonTextValue = 42;
      AccessViolationMessage = 'The clipboard service read freed memory on purpose';
      OverflowMessage = 'The clipboard service overflowed on purpose';
    var
      FEditor: TMarkdownEditor;
      FAutoScrollChangeCount: Integer;
      FZoomChangeCount: Integer;
      FClickCount: Integer;
      FDoubleClickCount: Integer;
      FClipboard: TFmxClipboardSwap;
    class function ManyLines(const Count: Integer): string; static;
    function NewOverflowingEditor: TTestableFmxEditor;
    procedure LinkParagraphs(const Editor: TMarkdownEditor; const Viewer: TMarkdownViewer);
    procedure RecordAutoScrollChange(Sender: TObject);
    procedure RecordZoomChange(Sender: TObject);
    function NewClickRecordingEditor: TTestableFmxEditor;
    procedure RecordClick(Sender: TObject);
    procedure RecordDoubleClick(Sender: TObject);
    class function OneWrappedLine: string; static;

  public
    [Test]
    procedure CtrlWheel_Up_ZoomsInOneLevel;

    [Test]
    procedure MacOSCmdWheel_Up_ZoomsInOneLevel;

    [Test]
    [TestCase('MainKeyboard', '187')]
    [TestCase('NumericKeypad', '107')]
    procedure Keyboard_CtrlPlus_ZoomsInOneLevel(const Key: Word);

    [Test]
    procedure Keyboard_CtrlZero_ResetsZoom;

    [Test]
    procedure Zoom_Changed_RaisesOnZoomChange;

    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure NewEditor_ConstructsWithoutForm;

    [Test]
    procedure SetText_RoundTripsThroughTextProperty;

    [Test]
    procedure CaretPosition_IsModelBacked;

    [Test]
    procedure SelectedText_ReflectsModelSelection;

    [Test]
    procedure ExecuteBold_ModifiesText;

    // Bold is a toggle, so a keystroke that reached the command twice would put
    // the markers on and straight back off and the text would come out
    // unchanged. One press changing the text is what proves it ran once.
    [Test]
    [TestCase('Bold', 'B,**alpha** beta')]
    [TestCase('Italic', 'I,*alpha* beta')]
    procedure FormatKey_OnASelection_RunsTheCommandExactlyOnce(const KeyChar: Char; const Expected: string);

    [Test]
    procedure UndoRedo_RestoreAndReapplyEdit;

    [Test]
    procedure AttachPreview_AfterEditAndFlush_PreviewContainsEdit;

    [Test]
    procedure OffscreenPaint_RendersHighlightedSource;

    [Test]
    procedure SyntaxExtensions_Default_IsEmpty;

    [Test]
    procedure SyntaxExtensions_WikiLinks_PaintsTheLinkAsALink;

    [Test]
    procedure Click_PlacesCaretAtClickedTextPosition;

    [Test]
    procedure ClickFarBelow_PlacesCaretOnLastLine;

    [Test]
    procedure ClickDrag_SelectsDraggedRange;

    [Test]
    procedure ShiftClick_ExtendsSelectionToClick;

    [Test]
    procedure DoubleClick_SelectsWordUnderCursor;

    [Test]
    procedure TripleClick_SelectsWholeLine;

    [Test]
    procedure DragBelowLastLine_ClampsToDocumentEnd;

    [Test]
    procedure DragOutsideControlBounds_KeepsSelecting;

    [Test]
    procedure KeyChar_InsertsPrintableCharacter;

    [Test]
    procedure KeyBackspace_DeletesCharBeforeCaret;

    [Test]
    procedure KeyDelete_DeletesCharAfterCaret;

    [Test]
    procedure KeyReturn_InsertsNewLine;

    [Test]
    procedure KeyRightThenLeft_MovesCaretByOne;

    [Test]
    procedure KeyDownThenUp_MovesCaretBetweenLines;

    [Test]
    procedure KeyHomeAndEnd_MoveToLineBounds;

    [Test]
    procedure ShiftArrow_ExtendsSelection;

    [Test]
    procedure CtrlWordArrows_MoveByWord;

    [Test]
    procedure EditWithUnlinkedPreview_KeepsPreviewScrollOffset;

    [Test]
    procedure PreviewScroll_AfterPreviewResize_TracksNewLayout;

    [Test]
    procedure ArrowDown_ToLineThePreviewDoesNotShow_ScrollsPreviewToThatLine;

    [Test]
    procedure EditorScrolledAwayFromCaret_PreviewFollowsTopLine;

    [Test]
    procedure EditorScroll_AfterCaretLineWasShown_PreviewFollowsTopLine;

    [Test]
    procedure ScrollBarDrag_ManyLines_AdvancesViewportWithoutMovingCaret;

    [Test]
    procedure MergeText_KeepsCaretAndUndoHistory;

    [Test]
    procedure CtrlBackspace_DeletesWordBeforeCaret;

    [Test]
    procedure KeyConvention_OnWindows_IsWindows;

    [Test]
    procedure CmdA_OnWindows_SelectsAllText;

    [Test]
    procedure MacOSCmdLeftAndRight_MoveToLineBounds;

    [Test]
    procedure MacOSCmdUpAndDown_MoveToDocumentBounds;

    [Test]
    procedure MacOSOptionLeft_MovesWordLeft;

    [Test]
    procedure MacOSOptionBackspace_DeletesWordBeforeCaret;

    [Test]
    procedure MacOSCmdBackspace_DeletesToLineStart;

    [Test]
    procedure MacOSCmdBackspaceAtLineStart_JoinsTheLineAbove;

    [Test]
    procedure MacOSCmdBackspaceWithSelection_DeletesTheSelection;

    [Test]
    procedure MacOSShiftCmdZ_Redoes;

    [Test]
    procedure CtrlDelete_DeletesWordAfterCaret;

    [Test]
    procedure CtrlHomeAndEnd_MoveToDocumentBounds;

    [Test]
    procedure CtrlA_SelectsAllText;

    [Test]
    procedure CtrlZ_UndoesAndCtrlY_Redoes;

    [Test]
    procedure CtrlB_TogglesBoldFormatting;

    [Test]
    procedure CtrlI_TogglesItalicFormatting;

    [Test]
    procedure CtrlK_InsertsLinkSyntax;

    [Test]
    procedure CtrlC_CopiesSelectionToClipboard;

    [Test]
    procedure CtrlX_CutsSelectionToClipboard;

    [Test]
    procedure CtrlV_PastesClipboardText;

    [Test]
    procedure CopyToClipboard_Selection_PutsSelectionOnClipboard;

    [Test]
    procedure CutToClipboard_Selection_MovesSelectionToClipboard;

    [Test]
    procedure CutToClipboard_ThenUndo_RestoresText;

    [Test]
    procedure PasteFromClipboard_WindowsLineBreaks_InsertsLineFeeds;

    [Test]
    procedure PasteFromClipboard_ThenUndo_RestoresText;

    [Test]
    procedure PasteFromClipboard_ThenTyping_UndoesEachSeparately;

    [Test]
    procedure CanPaste_ClipboardHoldsText_ReturnsTrue;

    [Test]
    procedure CanPaste_EmptyClipboard_ReturnsFalse;

    [Test]
    procedure CanPaste_ClipboardHoldsNoText_ReturnsFalse;

{$IFDEF MSWINDOWS}
    [Test]
    procedure CanPaste_HeldClipboardWithText_ReturnsTrue;
{$ENDIF}

    [Test]
    procedure CanPaste_ReadRaises_ReturnsFalse;

    [Test]
    procedure CopyToClipboard_ApplicationClipboard_WritesOnce;

    [Test]
    procedure CopyToClipboard_WriteLost_WritesAgain;

    [Test]
    procedure CutToClipboard_EveryWriteLost_KeepsText;

    [Test]
    procedure CopyToClipboard_FirstWriteRaises_WritesAgain;

    [Test]
    procedure CutToClipboard_EveryWriteRaises_KeepsText;

    [Test]
    procedure CopyToClipboard_WriteAborts_RaisesToTheApplication;

    [Test]
    procedure CutToClipboard_WriteAborts_KeepsText;

    [Test]
    procedure CopyToClipboard_WriteRunsOutOfMemory_RaisesToTheApplication;

    [Test]
    procedure PasteFromClipboard_EmptyReadWithTextFormat_ReadsAgain;

    [Test]
    procedure PasteFromClipboard_EmptyTextWithoutTextFormat_AnswersAtOnce;

    [Test]
    procedure PasteFromClipboard_EmptyTextFromPlainService_AnswersAtOnce;

    [Test]
    procedure PasteFromClipboard_FirstReadRaises_ReadsAgain;

    [Test]
    procedure PasteFromClipboard_EveryReadRaises_LeavesTextAlone;

    [Test]
    procedure PasteFromClipboard_ReadViolatesAccess_RaisesToTheApplication;

    [Test]
    procedure PasteFromClipboard_ReadOverflows_RaisesToTheApplication;

    [Test]
    procedure PasteFromClipboard_ClipboardHoldsNoText_LeavesTextAlone;

    [Test]
    procedure MouseWheelDown_ScrollsContentDown;

    [Test]
    procedure ClickAfterScroll_MapsToVisibleLine;

    [Test]
    procedure GutterClick_PlacesCaretAtLineStart;

    [Test]
    procedure PageDownAndPageUp_MoveCaretByPage;

    [Test]
    procedure AutoScrollTimer_DuringDragOutside_ExtendsSelection;

    [Test]
    procedure MiddlePress_OverflowingContent_IsAutoScrolling;

    [Test]
    procedure AutoScrollChange_StartAndStop_RaisedForBoth;

    [Test]
    procedure DialogKey_DuringAutoScroll_EndsItAndTakesTheKey;

    [Test]
    procedure DialogKey_WithoutAutoScroll_LeavesTheKey;

    [Test]
    procedure Click_InText_RaisesOnClickOnce;

    [Test]
    procedure Drag_PastThreshold_RaisesNoClick;

    [Test]
    procedure DoubleClick_InText_RaisesOnDblClickOnReleaseAndKeepsWord;

    [Test]
    procedure Click_EndingAutoScroll_RaisesNoClick;

    [Test]
    procedure FocusEnterExit_TogglesCaretWithoutError;

    [Test]
    procedure WordWrap_VerticalArrowsTraverseVisualRows;

    [Test]
    procedure WordWrap_Home_GoesToVisualRowStart;
  end;

implementation

uses
  System.SysUtils,
  System.Rtti,
  FMX.Types,
  FMX.Platform,
  FMX.Clipboard,
{$IFDEF MSWINDOWS}
  Markdown4D.Tests.ClipboardHold,
  Markdown4D.Tests.ClipboardSnapshot,
{$ENDIF}
  Markdown4D.Clipboard.Retry,
  FMX.Graphics,
  Markdown4D.Defines,
  Markdown4D.Tests.Pipeline.Helpers;

procedure TTestableFmxEditor.SimulateMouseDown(const X, Y: Single; const Shift: TShiftState);
begin
  MouseDown(TMouseButton.mbLeft, Shift, X, Y);
end;

procedure TTestableFmxEditor.SimulateMouseMove(const X, Y: Single; const Shift: TShiftState);
begin
  MouseMove(Shift, X, Y);
end;

procedure TTestableFmxEditor.SimulateMouseUp(const X, Y: Single; const Shift: TShiftState);
begin
  MouseUp(TMouseButton.mbLeft, Shift, X, Y);
end;

procedure TTestableFmxEditor.SimulateKeyDown(const Key: Word; const KeyChar: WideChar; const Shift: TShiftState);
begin
  var KeyValue := Key;
  var CharValue := KeyChar;
  KeyDown(KeyValue, CharValue, Shift);
end;

function TTestableFmxEditor.SimulateWheel(const WheelDelta: Integer; const Shift: TShiftState): Boolean;
begin
  var Handled := False;
  MouseWheel(Shift, WheelDelta, Handled);
  Result := Handled;
end;

procedure TTestableFmxEditor.SimulateEnter;
begin
  DoEnter;
end;

procedure TTestableFmxEditor.SimulateExit;
begin
  DoExit;
end;

procedure TTestableFmxEditor.SimulateMiddlePress;
begin
  MouseDown(TMouseButton.mbMiddle, [], 10, 10);
end;

// The form offers F-keys and Ctrl or Alt combinations to the focused
// control's DialogKey before its menus and action lists.
function TTestableFmxEditor.SimulateDialogKey(const Key: Word): Word;
begin
  Result := Key;
  DialogKey(Result, []);
end;

procedure TTestableFmxEditor.SimulatePress(const X, Y: Single; const Shift: TShiftState);
begin
  MouseDown(TMouseButton.mbLeft, Shift + [ssLeft], X, Y);
end;

// In the order the form delivers a release: MouseClick first, then MouseUp.
procedure TTestableFmxEditor.SimulateRelease(const X, Y: Single);
begin
  MouseClick(TMouseButton.mbLeft, [], X, Y);
  MouseUp(TMouseButton.mbLeft, [], X, Y);
end;

procedure TTestableFmxEditor.PumpAutoScrollTimer;
begin
  for var Index := 0 to ComponentCount - 1 do
  begin
    const Timer = Components[Index] as TComponent;
    if (Timer is TTimer) and TTimer(Timer).Enabled and (TTimer(Timer).Interval = AutoScrollTimerIntervalMs) then
    begin
      TTimer(Timer).OnTimer(Timer);
      Exit;
    end;
  end;
end;

procedure TMarkdownFmxEditorTests.Setup;
begin
  FEditor := TMarkdownEditor.Create(nil);
end;

procedure TMarkdownFmxEditorTests.TearDown;
begin
  FEditor.Free;
end;

class function TMarkdownFmxEditorTests.ManyLines(const Count: Integer): string;
begin
  var Builder := '';
  for var Index := 0 to Count - 1 do
  begin
    if Index > 0 then
      Builder := Builder + #10;
    Builder := Builder + Format('L%.2d', [Index]);
  end;
  Result := Builder;
end;

procedure TMarkdownFmxEditorTests.NewEditor_ConstructsWithoutForm;
begin
  Assert.AreEqual('', FEditor.Text);
end;

procedure TMarkdownFmxEditorTests.SetText_RoundTripsThroughTextProperty;
begin
  FEditor.Text := HeadingMarkdown;
  Assert.AreEqual(HeadingMarkdown, FEditor.Text);
end;

procedure TMarkdownFmxEditorTests.CaretPosition_IsModelBacked;
begin
  FEditor.Text := HeadingMarkdown;
  FEditor.CaretPosition := 3;
  Assert.AreEqual(3, FEditor.CaretPosition);
end;

procedure TMarkdownFmxEditorTests.SelectedText_ReflectsModelSelection;
begin
  FEditor.Text := HeadingMarkdown;
  Assert.AreEqual('', FEditor.SelectedText);
end;

procedure TMarkdownFmxEditorTests.FormatKey_OnASelection_RunsTheCommandExactlyOnce(const KeyChar: Char;
  const Expected: string);
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := SelectableText;
    Editor.SelectRange(0, FirstWordLength);

    Editor.SimulateKeyDown(Ord(KeyChar), #0, [ssCtrl]);

    Assert.AreEqual(Expected, Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.ExecuteBold_ModifiesText;
begin
  FEditor.Text := 'word';
  FEditor.ExecuteCommand(TEditorCommand.Bold);
  Assert.AreNotEqual('word', FEditor.Text);
end;

procedure TMarkdownFmxEditorTests.UndoRedo_RestoreAndReapplyEdit;
begin
  FEditor.Text := 'abc';
  FEditor.ExecuteCommand(TEditorCommand.Bold);
  const AfterCommand = FEditor.Text;
  FEditor.Undo;
  Assert.AreEqual('abc', FEditor.Text);
  FEditor.Redo;
  Assert.AreEqual(AfterCommand, FEditor.Text);
end;

procedure TMarkdownFmxEditorTests.AttachPreview_AfterEditAndFlush_PreviewContainsEdit;
begin
  const Viewer = TMarkdownViewer.Create(nil);
  try
    FEditor.Text := HeadingMarkdown;
    FEditor.AttachPreview(Viewer);
    FEditor.CaretPosition := Length(HeadingMarkdown);
    FEditor.ExecuteCommand(TEditorCommand.Bold);
    FEditor.FlushPreview;
    Assert.Contains(Viewer.Text, 'Heading');
  finally
    Viewer.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.OffscreenPaint_RendersHighlightedSource;
begin
  const Bitmap = TBitmap.Create(200, 60);
  try
    FEditor.Text := HeadingMarkdown;
    FEditor.PaintTo(Bitmap);
    Assert.IsTrue(Bitmap.Width > 0);
  finally
    Bitmap.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.SyntaxExtensions_Default_IsEmpty;
begin
  const Actual = FEditor.SyntaxExtensions;

  Assert.IsTrue(Actual = [], 'The editor colours no syntax beyond GFM unless asked to');
end;

procedure TMarkdownFmxEditorTests.SyntaxExtensions_WikiLinks_PaintsTheLinkAsALink;
begin
  const PlainPaint = TBitmap.Create(PaintWidth, PaintHeight);
  const LinkPaint = TBitmap.Create(PaintWidth, PaintHeight);
  try
    FEditor.Text := WikiLinkMarkdown;
    FEditor.PaintTo(PlainPaint);

    FEditor.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];
    FEditor.PaintTo(LinkPaint);

    const IsSamePaint = PlainPaint.EqualsBitmap(LinkPaint);
    Assert.IsFalse(IsSamePaint, 'With WikiLinks the brackets and the target take the colours of a link');
  finally
    LinkPaint.Free;
    PlainPaint.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.Click_PlacesCaretAtClickedTextPosition;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(FarRight, 2, []);
    Assert.AreEqual(Editor.SourceLineStartOffset(1) - 1, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.ClickFarBelow_PlacesCaretOnLastLine;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(0, FarDown, []);
    Assert.AreEqual(Editor.SourceLineStartOffset(1), Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.ClickDrag_SelectsDraggedRange;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseMove(FarRight, 2, []);
    Assert.AreEqual('Hello world', Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.ShiftClick_ExtendsSelectionToClick;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseDown(FarRight, 2, [ssShift]);
    Assert.AreEqual('Hello world', Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.DoubleClick_SelectsWordUnderCursor;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseDown(0, 2, []);
    Assert.AreEqual('Hello', Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.TripleClick_SelectsWholeLine;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseDown(0, 2, []);
    Assert.AreEqual('Hello world', Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.DragBelowLastLine_ClampsToDocumentEnd;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseMove(FarRight, FarDown, []);
    Assert.AreEqual(MouseText, Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.DragOutsideControlBounds_KeepsSelecting;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := MouseText;
    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseMove(FarRight, Editor.Height + 500, []);
    Assert.AreEqual(MouseText, Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyChar_InsertsPrintableCharacter;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := '';
    Editor.SimulateKeyDown(0, 'Z', []);
    Assert.AreEqual('Z', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyBackspace_DeletesCharBeforeCaret;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'ab';
    Editor.CaretPosition := 2;
    Editor.SimulateKeyDown(vkBack, #0, []);
    Assert.AreEqual('a', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyDelete_DeletesCharAfterCaret;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'ab';
    Editor.CaretPosition := 0;
    Editor.SimulateKeyDown(vkDelete, #0, []);
    Assert.AreEqual('b', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyReturn_InsertsNewLine;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'ab';
    Editor.CaretPosition := 1;
    Editor.SimulateKeyDown(vkReturn, #0, []);
    Assert.AreEqual('a'#10'b', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyRightThenLeft_MovesCaretByOne;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'abc';
    Editor.CaretPosition := 0;
    Editor.SimulateKeyDown(vkRight, #0, []);
    Assert.AreEqual(1, Editor.CaretPosition);
    Editor.SimulateKeyDown(vkLeft, #0, []);
    Assert.AreEqual(0, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyDownThenUp_MovesCaretBetweenLines;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'first'#10'second';
    Editor.CaretPosition := 0;
    Editor.SimulateKeyDown(vkDown, #0, []);
    Assert.IsTrue(Editor.CaretPosition >= Editor.SourceLineStartOffset(1),
      Format('Expected caret on second line but got %d', [Editor.CaretPosition]));
    Editor.SimulateKeyDown(vkUp, #0, []);
    Assert.IsTrue(Editor.CaretPosition < Editor.SourceLineStartOffset(1),
      Format('Expected caret back on first line but got %d', [Editor.CaretPosition]));
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyHomeAndEnd_MoveToLineBounds;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'hello';
    Editor.CaretPosition := 2;
    Editor.SimulateKeyDown(vkEnd, #0, []);
    Assert.AreEqual(5, Editor.CaretPosition);
    Editor.SimulateKeyDown(vkHome, #0, []);
    Assert.AreEqual(0, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.ShiftArrow_ExtendsSelection;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'hello';
    Editor.CaretPosition := 0;
    Editor.SimulateKeyDown(vkRight, #0, [ssShift]);
    Editor.SimulateKeyDown(vkRight, #0, [ssShift]);
    Assert.AreEqual('he', Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlWordArrows_MoveByWord;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := WordPairText;
    Editor.CaretPosition := 0;
    Editor.SimulateKeyDown(vkRight, #0, [ssCtrl]);
    Assert.IsTrue(Editor.CaretPosition >= 3,
      Format('Expected caret past first word but got %d', [Editor.CaretPosition]));
    const AfterRight = Editor.CaretPosition;
    Editor.SimulateKeyDown(vkLeft, #0, [ssCtrl]);
    Assert.IsTrue(Editor.CaretPosition < AfterRight,
      Format('Expected caret to move left of %d but got %d', [AfterRight, Editor.CaretPosition]));
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.EditWithUnlinkedPreview_KeepsPreviewScrollOffset;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    const Viewer = TMarkdownViewer.Create(nil);
    try
      Viewer.SetBounds(0, 0, PreviewWidth, ShortHeight);

      Editor.SyncScroll := False;
      Editor.Text := ManyLines(ManyLineCount);
      Editor.AttachPreview(Viewer);
      Editor.FlushPreview;

      Viewer.ScrollOffset := PreviewScrollTarget;
      const Before = Viewer.ScrollOffset;
      Assert.IsTrue(Before > 0, 'Preview should be scrollable for this test');

      Editor.CaretPosition := 0;
      Editor.SimulateKeyDown(vkA, 'X', []);
      Editor.FlushPreview;

      Assert.AreEqual(Double(Before), Double(Viewer.ScrollOffset), 0.5);
    finally
      Editor.DetachPreview;
      Viewer.Free;
    end;
  finally
    Editor.Free;
  end;
end;

// The mapping is first built while the preview still has its default width;
// the resize below relayouts every block, so the mapping has to be rebuilt for
// the preview scroll to land the editor anywhere near the right line.
procedure TMarkdownFmxEditorTests.PreviewScroll_AfterPreviewResize_TracksNewLayout;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    const Viewer = TMarkdownViewer.Create(nil);
    try
      Editor.Height := ShortHeight;
      Editor.Text := TMarkdownTestPipelineHelpers.ManyParagraphs(ManyLineCount);
      Editor.AttachPreview(Viewer);

      Viewer.SetBounds(0, 0, PreviewWidth, ShortHeight);

      Viewer.ScrollOffset := Viewer.ContentHeight;

      Assert.IsTrue(Editor.FirstVisibleSourceLine >= ManyLineCount div 8,
        Format('Expected the editor to land deep into the document but it sits at line %d',
          [Editor.FirstVisibleSourceLine]));
    finally
      Editor.DetachPreview;
      Viewer.Free;
    end;
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.ArrowDown_ToLineThePreviewDoesNotShow_ScrollsPreviewToThatLine;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    const Viewer = TMarkdownViewer.Create(nil);
    try
      LinkParagraphs(Editor, Viewer);
      Editor.CaretPosition := 0;

      Editor.SimulateKeyDown(vkDown, #0, []);
      Editor.SimulateKeyDown(vkDown, #0, []);

      const CaretLineTop = Viewer.SourceLineToScrollOffset(ThirdParagraphLine);
      const CaretLineBottom = Viewer.SourceLineToScrollOffset(ThirdParagraphLine + 1);
      const ViewBottom = Viewer.ScrollOffset + Viewer.Height;
      Assert.AreEqual(0, Editor.FirstVisibleSourceLine, 'the editor shows the line without scrolling');
      Assert.IsTrue(CaretLineTop >= Viewer.ScrollOffset - PixelTolerance, 'the top of the caret line is in sight');
      Assert.IsTrue(CaretLineBottom <= ViewBottom + PixelTolerance, 'the bottom of the caret line is in sight');
    finally
      Editor.DetachPreview;
      Viewer.Free;
    end;
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.EditorScrolledAwayFromCaret_PreviewFollowsTopLine;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    const Viewer = TMarkdownViewer.Create(nil);
    try
      LinkParagraphs(Editor, Viewer);
      Editor.CaretPosition := Length(Editor.Text);

      Editor.ScrollToSourceLine(0);

      const TopLineOffset = Viewer.SourceLineToScrollOffset(0);
      Assert.AreEqual(Double(TopLineOffset), Double(Viewer.ScrollOffset), PixelTolerance);
    finally
      Editor.DetachPreview;
      Viewer.Free;
    end;
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.EditorScroll_AfterCaretLineWasShown_PreviewFollowsTopLine;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    const Viewer = TMarkdownViewer.Create(nil);
    try
      LinkParagraphs(Editor, Viewer);
      Editor.CaretPosition := 0;
      Editor.SimulateKeyDown(vkDown, #0, []);
      Editor.SimulateKeyDown(vkDown, #0, []);

      Editor.ScrollToSourceLine(1);

      const TopLineOffset = Viewer.SourceLineToScrollOffset(Editor.FirstVisibleSourceLine);
      Assert.AreEqual(Double(TopLineOffset), Double(Viewer.ScrollOffset), PixelTolerance);
    finally
      Editor.DetachPreview;
      Viewer.Free;
    end;
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.LinkParagraphs(const Editor: TMarkdownEditor; const Viewer: TMarkdownViewer);
begin
  Editor.SetBounds(0, 0, PreviewWidth, ShortHeight);
  Viewer.SetBounds(0, 0, PreviewWidth, ShortHeight);
  Viewer.Zoom := LargePreviewZoom;

  Editor.Text := TMarkdownTestPipelineHelpers.ManyParagraphs(ManyLineCount);
  Editor.AttachPreview(Viewer);
  Editor.FlushPreview;
end;

procedure TMarkdownFmxEditorTests.ScrollBarDrag_ManyLines_AdvancesViewportWithoutMovingCaret;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.SetBounds(0, 0, PreviewWidth, ShortHeight);
    Editor.Text := ManyLines(ManyLineCount);
    Editor.CaretPosition := 0;

    const LaneX = Editor.Width - 3;
    Editor.SimulateMouseDown(LaneX, 10, []);
    Editor.SimulateMouseMove(LaneX, 60, []);
    Editor.SimulateMouseUp(LaneX, 60, []);

    Assert.IsTrue(Editor.FirstVisibleSourceLine > 0, 'Dragging the scrollbar thumb must advance the viewport');
    Assert.AreEqual(0, Editor.CaretPosition, 'A scrollbar drag must not move the caret');
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MergeText_KeepsCaretAndUndoHistory;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'first line'#10'second line';
    Editor.CaretPosition := 3;

    Assert.IsTrue(Editor.MergeText('first line'#10'second line'#10'third line'));
    Assert.AreEqual(3, Editor.CaretPosition);
    Assert.IsTrue(Editor.CanUndo);
    Assert.IsFalse(Editor.MergeText('first line'#10'second line'#10'third line'));
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlBackspace_DeletesWordBeforeCaret;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := WordPairText;
    Editor.CaretPosition := Length(WordPairText);
    Editor.SimulateKeyDown(vkBack, DeleteKeyChar, [ssCtrl]);
    Assert.AreEqual('foo ', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.KeyConvention_OnWindows_IsWindows;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Assert.AreEqual<TMarkdownKeyConvention>(TMarkdownKeyConvention.Windows, Editor.KeyConvention);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CmdA_OnWindows_SelectsAllText;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'select me';

    Editor.SimulateKeyDown(vkA, #0, [ssCommand]);

    Assert.AreEqual('select me', Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSCmdLeftAndRight_MoveToLineBounds;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := TwoLineText;
    Editor.CaretPosition := SecondLineStart + 2;

    Editor.SimulateKeyDown(vkLeft, #0, [ssCommand]);
    Assert.AreEqual(SecondLineStart, Editor.CaretPosition);

    Editor.SimulateKeyDown(vkRight, #0, [ssCommand]);
    Assert.AreEqual(Length(TwoLineText), Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSCmdUpAndDown_MoveToDocumentBounds;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := TwoLineText;
    Editor.CaretPosition := 3;

    Editor.SimulateKeyDown(vkDown, #0, [ssCommand]);
    Assert.AreEqual(Length(TwoLineText), Editor.CaretPosition);

    Editor.SimulateKeyDown(vkUp, #0, [ssCommand]);
    Assert.AreEqual(0, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSOptionLeft_MovesWordLeft;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := WordPairText;
    Editor.CaretPosition := Length(WordPairText);

    Editor.SimulateKeyDown(vkLeft, #0, [ssAlt]);

    Assert.AreEqual(4, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSOptionBackspace_DeletesWordBeforeCaret;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := WordPairText;
    Editor.CaretPosition := Length(WordPairText);

    Editor.SimulateKeyDown(vkBack, DeleteKeyChar, [ssAlt]);

    Assert.AreEqual('foo ', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSCmdBackspace_DeletesToLineStart;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := TwoLineText;
    Editor.CaretPosition := SecondLineStart + 5;

    Editor.SimulateKeyDown(vkBack, DeleteKeyChar, [ssCommand]);

    Assert.AreEqual('line one'#10'two', Editor.Text);
    Assert.AreEqual(SecondLineStart, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSCmdBackspaceAtLineStart_JoinsTheLineAbove;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := TwoLineText;
    Editor.CaretPosition := SecondLineStart;

    Editor.SimulateKeyDown(vkBack, DeleteKeyChar, [ssCommand]);

    Assert.AreEqual('line oneline two', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSCmdBackspaceWithSelection_DeletesTheSelection;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := TwoLineText;
    Editor.SelectRange(SecondLineStart + 5, 3);

    Editor.SimulateKeyDown(vkBack, DeleteKeyChar, [ssCommand]);

    Assert.AreEqual('line one'#10'line ', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MacOSShiftCmdZ_Redoes;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;
    Editor.Text := 'abc';
    Editor.SimulateKeyDown(vkB, #0, [ssCommand]);
    const AfterBold = Editor.Text;
    Assert.AreNotEqual('abc', AfterBold);
    Editor.SimulateKeyDown(vkZ, #0, [ssCommand]);
    Assert.AreEqual('abc', Editor.Text);

    Editor.SimulateKeyDown(vkZ, #0, [ssCommand, ssShift]);

    Assert.AreEqual(AfterBold, Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlDelete_DeletesWordAfterCaret;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := WordPairText;
    Editor.CaretPosition := 0;
    Editor.SimulateKeyDown(vkDelete, #0, [ssCtrl]);
    Assert.AreEqual('bar', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlHomeAndEnd_MoveToDocumentBounds;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'line one'#10'line two';
    Editor.CaretPosition := 3;
    Editor.SimulateKeyDown(vkEnd, #0, [ssCtrl]);
    Assert.AreEqual(Length(Editor.Text), Editor.CaretPosition);
    Editor.SimulateKeyDown(vkHome, #0, [ssCtrl]);
    Assert.AreEqual(0, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlA_SelectsAllText;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'select me';
    Editor.SimulateKeyDown(vkA, #0, [ssCtrl]);
    Assert.AreEqual('select me', Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlZ_UndoesAndCtrlY_Redoes;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'abc';
    Editor.SimulateKeyDown(vkB, #0, [ssCtrl]);
    const AfterBold = Editor.Text;
    Assert.AreNotEqual('abc', AfterBold);
    Editor.SimulateKeyDown(vkZ, #0, [ssCtrl]);
    Assert.AreEqual('abc', Editor.Text);
    Editor.SimulateKeyDown(vkY, #0, [ssCtrl]);
    Assert.AreEqual(AfterBold, Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlB_TogglesBoldFormatting;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'word';
    Editor.SimulateKeyDown(vkA, #0, [ssCtrl]);
    Editor.SimulateKeyDown(vkB, #0, [ssCtrl]);
    Assert.Contains(Editor.Text, '**');
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlI_TogglesItalicFormatting;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'word';
    Editor.SimulateKeyDown(vkA, #0, [ssCtrl]);
    Editor.SimulateKeyDown(vkI, #0, [ssCtrl]);
    Assert.AreNotEqual('word', Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlK_InsertsLinkSyntax;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'word';
    Editor.SimulateKeyDown(vkA, #0, [ssCtrl]);
    Editor.SimulateKeyDown(vkK, #0, [ssCtrl]);
    Assert.Contains(Editor.Text, '](');
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlC_CopiesSelectionToClipboard;
begin
  FClipboard.Replace;
  try
    const Editor = TTestableFmxEditor.Create(nil);
    try
      Editor.Text := 'copy target';
      Editor.SimulateKeyDown(vkA, #0, [ssCtrl]);
      Editor.SimulateKeyDown(vkC, #0, [ssCtrl]);
      Assert.AreEqual('copy target', FClipboard.Text);
    finally
      Editor.Free;
    end;
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlX_CutsSelectionToClipboard;
begin
  FClipboard.Replace;
  try
    const Editor = TTestableFmxEditor.Create(nil);
    try
      Editor.Text := 'cut target';
      Editor.SimulateKeyDown(vkA, #0, [ssCtrl]);
      Editor.SimulateKeyDown(vkX, #0, [ssCtrl]);
      Assert.AreEqual('cut target', FClipboard.Text);
      Assert.AreEqual('', Editor.Text);
    finally
      Editor.Free;
    end;
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlV_PastesClipboardText;
begin
  FClipboard.Replace;
  try
    const Editor = TTestableFmxEditor.Create(nil);
    try
      FClipboard.Fake.SetClipboard('pasted');
      Editor.Text := '';
      Editor.CaretPosition := 0;
      Editor.SimulateKeyDown(vkV, #0, [ssCtrl]);
      Assert.AreEqual('pasted', Editor.Text);
    finally
      Editor.Free;
    end;
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CopyToClipboard_Selection_PutsSelectionOnClipboard;
begin
  FClipboard.Replace;
  try
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    FEditor.CopyToClipboard;

    Assert.AreEqual(FirstWord, FClipboard.Text);
    Assert.AreEqual(SelectableText, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CutToClipboard_Selection_MovesSelectionToClipboard;
begin
  FClipboard.Replace;
  try
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    FEditor.CutToClipboard;

    Assert.AreEqual(FirstWord, FClipboard.Text);
    Assert.AreEqual(TextAfterFirstWord, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CutToClipboard_ThenUndo_RestoresText;
begin
  FClipboard.Replace;
  try
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);
    FEditor.CutToClipboard;

    FEditor.Undo;

    Assert.AreEqual(SelectableText, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.PasteFromClipboard_WindowsLineBreaks_InsertsLineFeeds;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(WindowsLineBreakText);
    FEditor.Text := '';

    FEditor.PasteFromClipboard;

    Assert.AreEqual(LineFeedText, FEditor.Text);
    Assert.AreEqual(Length(LineFeedText), FEditor.CaretPosition);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.PasteFromClipboard_ThenUndo_RestoresText;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(PastedPrefix);
    FEditor.Text := SelectableText;
    FEditor.CaretPosition := 0;
    FEditor.PasteFromClipboard;
    Assert.AreEqual(PastedPrefix + SelectableText, FEditor.Text);

    FEditor.Undo;

    Assert.AreEqual(SelectableText, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

// Typing right after a paste is an undo step of its own.
procedure TMarkdownFmxEditorTests.PasteFromClipboard_ThenTyping_UndoesEachSeparately;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(FirstWord);

    const Editor = TTestableFmxEditor.Create(nil);
    try
      Editor.PasteFromClipboard;
      Editor.SimulateKeyDown(0, TypedCharacter, []);
      Assert.AreEqual(FirstWord + TypedCharacter, Editor.Text);

      Editor.Undo;
      Assert.AreEqual(FirstWord, Editor.Text);

      Editor.Undo;
      Assert.AreEqual('', Editor.Text);
    finally
      Editor.Free;
    end;
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CanPaste_ClipboardHoldsText_ReturnsTrue;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(FirstWord);

    Assert.IsTrue(FEditor.CanPaste);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CanPaste_EmptyClipboard_ReturnsFalse;
begin
  FClipboard.Replace;
  try
    Assert.IsFalse(FEditor.CanPaste);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CanPaste_ClipboardHoldsNoText_ReturnsFalse;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(NonTextValue);

    Assert.IsFalse(FEditor.CanPaste);
  finally
    FClipboard.Restore;
  end;
end;

{$IFDEF MSWINDOWS}
// A clipboard manager holds the clipboard open for a moment after every
// change, and a menu that opens in that moment still offers the text on it.
// The test goes through the clipboard of Windows, not the fake.
procedure TMarkdownFmxEditorTests.CanPaste_HeldClipboardWithText_ReturnsTrue;
begin
  var Clipboard: IFMXExtendedClipboardService;
  if not TPlatformServices.Current.SupportsPlatformService(IFMXExtendedClipboardService, Clipboard) then
    Assert.Pass(TClipboardHold.UnavailableMessage);

  TClipboardSnapshot.RunPreserving(
    procedure
    begin
      Clipboard.SetText(FirstWord);
      const IsSet = (Clipboard.GetText = FirstWord);
      if not IsSet then
        Assert.Pass(TClipboardHold.HeldMessage);

      const Hold = TClipboardHold.Create(TClipboardHold.UntilFreed);
      try
        if not Hold.IsHeld then
          Assert.Pass(TClipboardHold.HeldMessage);

        Assert.IsTrue(FEditor.CanPaste);
      finally
        Hold.Free;
      end;
    end);
end;
{$ENDIF}

procedure TMarkdownFmxEditorTests.CanPaste_ReadRaises_ReturnsFalse;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(FirstWord);
    FClipboard.Fake.FailingReads := 1;

    Assert.IsFalse(FEditor.CanPaste);
  finally
    FClipboard.Restore;
  end;
end;

// The clipboard of Windows does not change under a service the application
// put in place of FMX's, which is no sign of a copy that has to be tried again.
procedure TMarkdownFmxEditorTests.CopyToClipboard_ApplicationClipboard_WritesOnce;
begin
  FClipboard.Replace;
  try
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    FEditor.CopyToClipboard;

    Assert.AreEqual(1, FClipboard.WriteCount);
  finally
    FClipboard.Restore;
  end;
end;

// A write that left neither a change on the clipboard of Windows nor the text
// in the service is what FMX's service for Windows does while another program
// holds the clipboard.
procedure TMarkdownFmxEditorTests.CopyToClipboard_WriteLost_WritesAgain;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.LostWrites := 1;
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    FEditor.CopyToClipboard;

    Assert.AreEqual(FirstWord, FClipboard.Text);
    Assert.AreEqual(2, FClipboard.WriteCount);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CutToClipboard_EveryWriteLost_KeepsText;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.LostWrites := TMarkdownClipboardRetry.Attempts;
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    FEditor.CutToClipboard;

    Assert.AreEqual(SelectableText, FEditor.Text);
    Assert.AreEqual(TMarkdownClipboardRetry.Attempts, FClipboard.WriteCount);
  finally
    FClipboard.Restore;
  end;
end;

// A write that raises is one failed attempt, not the end of the copy.
procedure TMarkdownFmxEditorTests.CopyToClipboard_FirstWriteRaises_WritesAgain;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.FailingWrites := 1;
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    FEditor.CopyToClipboard;

    Assert.AreEqual(FirstWord, FClipboard.Text);
    Assert.AreEqual(2, FClipboard.WriteCount);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CutToClipboard_EveryWriteRaises_KeepsText;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.FailingWrites := TMarkdownClipboardRetry.Attempts;
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    FEditor.CutToClipboard;

    Assert.AreEqual(SelectableText, FEditor.Text);
    Assert.AreEqual(TMarkdownClipboardRetry.Attempts, FClipboard.WriteCount);
  finally
    FClipboard.Restore;
  end;
end;

// An application aborts on purpose, and that is not a busy clipboard.
procedure TMarkdownFmxEditorTests.CopyToClipboard_WriteAborts_RaisesToTheApplication;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.Failure := Abort;
    FClipboard.Fake.FailingWrites := 1;
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    Assert.WillRaise(
      procedure
      begin
        FEditor.CopyToClipboard;
      end,
      EAbort);
  finally
    FClipboard.Restore;
  end;
end;

// FMX's service for Windows reads a held clipboard as an empty text while
// its HasText still sees the text format, whoever holds the clipboard and
// whether or not they let go before the check.
procedure TMarkdownFmxEditorTests.PasteFromClipboard_EmptyReadWithTextFormat_ReadsAgain;
begin
  const Extended = TFakeExtendedClipboardService.Create;
  FClipboard.Replace(Extended);
  try
    Extended.SetClipboard(FirstWord);
    Extended.HasTextFormat := True;
    Extended.EmptyReads := 1;
    FEditor.Text := '';

    FEditor.PasteFromClipboard;

    Assert.AreEqual(FirstWord, FEditor.Text);
    Assert.AreEqual(2, Extended.ReadCount);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.PasteFromClipboard_EmptyTextWithoutTextFormat_AnswersAtOnce;
begin
  const Extended = TFakeExtendedClipboardService.Create;
  FClipboard.Replace(Extended);
  try
    Extended.SetClipboard('');
    Extended.HasTextFormat := False;
    FEditor.Text := SelectableText;

    FEditor.PasteFromClipboard;

    Assert.AreEqual(1, Extended.ReadCount);
    Assert.AreEqual(SelectableText, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

// A service without HasText gives no sign of a busy clipboard, so its empty
// text is the answer, whatever the clipboard of the platform holds.
procedure TMarkdownFmxEditorTests.PasteFromClipboard_EmptyTextFromPlainService_AnswersAtOnce;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard('');
    FEditor.Text := SelectableText;

    FEditor.PasteFromClipboard;

    Assert.AreEqual(1, FClipboard.Fake.ReadCount);
    Assert.AreEqual(SelectableText, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CutToClipboard_WriteAborts_KeepsText;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.Failure := Abort;
    FClipboard.Fake.FailingWrites := 1;
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    Assert.WillRaise(
      procedure
      begin
        FEditor.CutToClipboard;
      end,
      EAbort);

    Assert.AreEqual(SelectableText, FEditor.Text);
    Assert.AreEqual(FirstWord, FEditor.SelectedText);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.CopyToClipboard_WriteRunsOutOfMemory_RaisesToTheApplication;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.Failure := OutOfMemoryError;
    FClipboard.Fake.FailingWrites := 1;
    FEditor.Text := SelectableText;
    FEditor.SelectRange(0, FirstWordLength);

    Assert.WillRaise(
      procedure
      begin
        FEditor.CopyToClipboard;
      end,
      EOutOfMemory);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.PasteFromClipboard_FirstReadRaises_ReadsAgain;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(FirstWord);
    FClipboard.Fake.FailingReads := 1;
    FEditor.Text := '';

    FEditor.PasteFromClipboard;

    Assert.AreEqual(FirstWord, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.PasteFromClipboard_EveryReadRaises_LeavesTextAlone;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(FirstWord);
    FClipboard.Fake.FailingReads := TMarkdownClipboardRetry.Attempts;
    FEditor.Text := SelectableText;

    FEditor.PasteFromClipboard;

    Assert.AreEqual(SelectableText, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

// A fault in a clipboard service of the application's own stays visible.
procedure TMarkdownFmxEditorTests.PasteFromClipboard_ReadViolatesAccess_RaisesToTheApplication;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(FirstWord);
    FClipboard.Fake.Failure :=
      procedure
      begin
        raise EAccessViolation.Create(AccessViolationMessage);
      end;
    FClipboard.Fake.FailingReads := 1;

    Assert.WillRaise(
      procedure
      begin
        FEditor.PasteFromClipboard;
      end,
      EAccessViolation);
  finally
    FClipboard.Restore;
  end;
end;

// Every fault the processor reports reaches the application, not only an
// access violation.
procedure TMarkdownFmxEditorTests.PasteFromClipboard_ReadOverflows_RaisesToTheApplication;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(FirstWord);
    FClipboard.Fake.Failure :=
      procedure
      begin
        raise EIntOverflow.Create(OverflowMessage);
      end;
    FClipboard.Fake.FailingReads := 1;

    Assert.WillRaise(
      procedure
      begin
        FEditor.PasteFromClipboard;
      end,
      EIntOverflow);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.PasteFromClipboard_ClipboardHoldsNoText_LeavesTextAlone;
begin
  FClipboard.Replace;
  try
    FClipboard.Fake.SetClipboard(NonTextValue);
    FEditor.Text := SelectableText;

    FEditor.PasteFromClipboard;

    Assert.AreEqual(SelectableText, FEditor.Text);
  finally
    FClipboard.Restore;
  end;
end;

procedure TMarkdownFmxEditorTests.MouseWheelDown_ScrollsContentDown;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Height := ShortHeight;
    Editor.Text := ManyLines(ManyLineCount);
    const Before = Editor.FirstVisibleSourceLine;
    Editor.SimulateWheel(-120);
    Assert.IsTrue(Editor.FirstVisibleSourceLine > Before,
      Format('Expected viewport to advance from line %d', [Before]));
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.ClickAfterScroll_MapsToVisibleLine;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Height := ShortHeight;
    Editor.Text := ManyLines(ManyLineCount);

    for var Notch := 1 to 5 do
      Editor.SimulateWheel(-120);

    const VisibleLine = Editor.FirstVisibleSourceLine;
    Assert.IsTrue(VisibleLine > 0, 'Expected content to have scrolled down');

    Editor.SimulateMouseDown(0, 2, []);
    Assert.AreEqual(Editor.SourceLineStartOffset(VisibleLine), Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.GutterClick_PlacesCaretAtLineStart;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.ShowLineNumbers := True;
    Editor.Text := MouseText;

    Editor.SimulateMouseDown(0, 2, []);
    Assert.AreEqual(Editor.SourceLineStartOffset(0), Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.PageDownAndPageUp_MoveCaretByPage;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Height := ShortHeight;
    Editor.Text := ManyLines(ManyLineCount);
    Editor.CaretPosition := 0;

    Editor.SimulateKeyDown(vkNext, #0, []);
    const AfterPageDown = Editor.CaretPosition;
    Assert.IsTrue(AfterPageDown >= Editor.SourceLineStartOffset(1),
      Format('Expected page down to move the caret down a page but caret is at %d', [AfterPageDown]));

    Editor.SimulateKeyDown(vkPrior, #0, []);
    Assert.IsTrue(Editor.CaretPosition < AfterPageDown,
      Format('Expected page up to move the caret back above %d', [AfterPageDown]));
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.AutoScrollTimer_DuringDragOutside_ExtendsSelection;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Height := ShortHeight;
    Editor.Text := ManyLines(ManyLineCount);

    Editor.SimulateMouseDown(0, 2, []);
    Editor.SimulateMouseMove(5, Editor.Height + 50, []);
    Editor.PumpAutoScrollTimer;

    Assert.IsTrue(Length(Editor.SelectedText) > 0, 'Expected drag-outside to extend the selection');
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.FocusEnterExit_TogglesCaretWithoutError;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Text := 'focus body';

    Editor.SimulateEnter;
    Editor.SimulateExit;
    Assert.AreEqual('focus body', Editor.Text);
  finally
    Editor.Free;
  end;
end;

class function TMarkdownFmxEditorTests.OneWrappedLine: string;
begin
  var Builder := '';
  for var Index := 0 to 199 do
    Builder := Builder + 'word ';

  Result := Builder;
end;

procedure TMarkdownFmxEditorTests.WordWrap_VerticalArrowsTraverseVisualRows;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Height := ShortHeight;
    Editor.Text := OneWrappedLine;
    Editor.CaretPosition := 0;

    Editor.SimulateKeyDown(vkDown, #0, []);
    const AfterDown = Editor.CaretPosition;
    Assert.IsTrue(AfterDown > 0,
      Format('Expected wrapping to place a second visual row but the caret stayed at %d', [AfterDown]));
    Assert.IsTrue(AfterDown < Length(Editor.Text), 'Expected the caret to stay within the single wrapped line');

    Editor.SimulateKeyDown(vkUp, #0, []);
    Assert.AreEqual(0, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.WordWrap_Home_GoesToVisualRowStart;
begin
  const Editor = TTestableFmxEditor.Create(nil);
  try
    Editor.Height := ShortHeight;
    Editor.Text := OneWrappedLine;
    Editor.CaretPosition := 0;

    Editor.SimulateKeyDown(vkDown, #0, []);
    const SecondRowStart = Editor.CaretPosition;
    Assert.IsTrue(SecondRowStart > 0, 'Expected a wrapped second visual row');

    Editor.CaretPosition := SecondRowStart + 2;
    Editor.SimulateKeyDown(vkHome, #0, []);
    Assert.AreEqual(SecondRowStart, Editor.CaretPosition);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.MiddlePress_OverflowingContent_IsAutoScrolling;
begin
  const Editor = NewOverflowingEditor;
  try
    Editor.SimulateMiddlePress;

    Assert.IsTrue(Editor.IsAutoScrolling);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.AutoScrollChange_StartAndStop_RaisedForBoth;
begin
  FAutoScrollChangeCount := 0;
  const Editor = NewOverflowingEditor;
  try
    Editor.OnAutoScrollChange := RecordAutoScrollChange;

    Editor.SimulateMiddlePress;
    Editor.SimulateKeyDown(vkDown, #0, []);

    Assert.AreEqual(2, FAutoScrollChangeCount);
    Assert.IsFalse(Editor.IsAutoScrolling);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.DialogKey_DuringAutoScroll_EndsItAndTakesTheKey;
begin
  const Editor = NewOverflowingEditor;
  try
    Editor.SimulateMiddlePress;

    const RemainingKey = Editor.SimulateDialogKey(vkF3);

    Assert.IsFalse(Editor.IsAutoScrolling, 'The key must end autoscroll');
    Assert.AreEqual(0, Integer(RemainingKey), 'The key that ends autoscroll must not reach a shortcut');
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.DialogKey_WithoutAutoScroll_LeavesTheKey;
begin
  const Editor = NewOverflowingEditor;
  try
    const RemainingKey = Editor.SimulateDialogKey(vkF3);

    Assert.AreEqual(Integer(vkF3), Integer(RemainingKey));
  finally
    Editor.Free;
  end;
end;

function TMarkdownFmxEditorTests.NewOverflowingEditor: TTestableFmxEditor;
begin
  Result := TTestableFmxEditor.Create(nil);
  Result.Height := ShortHeight;
  Result.Text := ManyLines(ManyLineCount);
end;

procedure TMarkdownFmxEditorTests.RecordAutoScrollChange(Sender: TObject);
begin
  Inc(FAutoScrollChangeCount);
end;

procedure TMarkdownFmxEditorTests.RecordZoomChange(Sender: TObject);
begin
  Inc(FZoomChangeCount);
end;

procedure TMarkdownFmxEditorTests.MacOSCmdWheel_Up_ZoomsInOneLevel;
begin
  const Editor = NewOverflowingEditor;
  try
    Editor.KeyConvention := TMarkdownKeyConvention.MacOS;

    const Handled = Editor.SimulateWheel(120, [ssCommand]);

    Assert.IsTrue(Handled);
    Assert.AreEqual(110, Editor.Zoom);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.CtrlWheel_Up_ZoomsInOneLevel;
begin
  const Editor = NewOverflowingEditor;
  try
    const Handled = Editor.SimulateWheel(120, [ssCtrl]);

    Assert.IsTrue(Handled);
    Assert.AreEqual(110, Editor.Zoom);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.Keyboard_CtrlPlus_ZoomsInOneLevel(const Key: Word);
begin
  const Editor = NewOverflowingEditor;
  try
    const TextBefore = Editor.Text;

    Editor.SimulateKeyDown(Key, #0, [ssCtrl]);

    Assert.AreEqual(110, Editor.Zoom);
    Assert.AreEqual(TextBefore, Editor.Text);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.Keyboard_CtrlZero_ResetsZoom;
begin
  const Editor = NewOverflowingEditor;
  try
    Editor.Zoom := 200;

    Editor.SimulateKeyDown(vk0, #0, [ssCtrl]);

    Assert.AreEqual(100, Editor.Zoom);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.Zoom_Changed_RaisesOnZoomChange;
begin
  FZoomChangeCount := 0;
  const Editor = NewOverflowingEditor;
  try
    Editor.OnZoomChange := RecordZoomChange;

    Editor.Zoom := 150;
    Editor.Zoom := 150;

    Assert.AreEqual(1, FZoomChangeCount);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.Click_InText_RaisesOnClickOnce;
begin
  const Editor = NewClickRecordingEditor;
  try
    Editor.SimulatePress(ClickX, ClickY, []);
    Editor.SimulateRelease(ClickX, ClickY);

    Assert.AreEqual(1, FClickCount);
    Assert.AreEqual(0, FDoubleClickCount);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.Drag_PastThreshold_RaisesNoClick;
begin
  const Editor = NewClickRecordingEditor;
  try
    Editor.SimulatePress(ClickX, ClickY, []);
    Editor.SimulateMouseMove(ClickX + DragDistance, ClickY, [ssLeft]);
    Editor.SimulateRelease(ClickX + DragDistance, ClickY);

    Assert.AreEqual(0, FClickCount, 'A drag selects text and is no click');
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.DoubleClick_InText_RaisesOnDblClickOnReleaseAndKeepsWord;
begin
  const Editor = NewClickRecordingEditor;
  try
    Editor.SimulatePress(ClickX, ClickY, []);
    Editor.SimulateRelease(ClickX, ClickY);

    Editor.SimulatePress(ClickX, ClickY, [ssDouble]);
    const DoubleClicksWhilePressed = FDoubleClickCount;
    Editor.SimulateRelease(ClickX, ClickY);

    Assert.AreEqual(0, DoubleClicksWhilePressed, 'The double click comes on release');
    Assert.AreEqual(1, FDoubleClickCount);
    Assert.AreEqual(1, FClickCount, 'The second press of a double click is no extra click');
    Assert.AreEqual(FirstWord, Editor.SelectedText);
  finally
    Editor.Free;
  end;
end;

procedure TMarkdownFmxEditorTests.Click_EndingAutoScroll_RaisesNoClick;
begin
  FClickCount := 0;
  const Editor = NewOverflowingEditor;
  try
    Editor.OnClick := RecordClick;
    Editor.SimulateMiddlePress;

    Editor.SimulatePress(ClickX, ClickY, []);
    Editor.SimulateRelease(ClickX, ClickY);

    Assert.IsFalse(Editor.IsAutoScrolling);
    Assert.AreEqual(0, FClickCount, 'The click that ends autoscroll is no click in the text');
  finally
    Editor.Free;
  end;
end;

function TMarkdownFmxEditorTests.NewClickRecordingEditor: TTestableFmxEditor;
begin
  FClickCount := 0;
  FDoubleClickCount := 0;

  Result := TTestableFmxEditor.Create(nil);
  Result.Text := FirstWord;
  Result.OnClick := RecordClick;
  Result.OnDblClick := RecordDoubleClick;
end;

procedure TMarkdownFmxEditorTests.RecordClick(Sender: TObject);
begin
  Inc(FClickCount);
end;

procedure TMarkdownFmxEditorTests.RecordDoubleClick(Sender: TObject);
begin
  Inc(FDoubleClickCount);
end;

end.
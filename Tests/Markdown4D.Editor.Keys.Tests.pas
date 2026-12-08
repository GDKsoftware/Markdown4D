unit Markdown4D.Editor.Keys.Tests;

{$SCOPEDENUMS ON}

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Markdown4D.Layout.KeyConvention,
  Markdown4D.Editor.Model,
  Markdown4D.Editor.Keys;

type
  [TestFixture]
  TMarkdownEditorKeymapTests = class
  private
    class function ResolveOnWindows(const Key: Word; const Shift: TShiftState): TEditorKeyStroke; static;
    class function ResolveOnMacOS(const Key: Word; const Shift: TShiftState): TEditorKeyStroke; static;

  public
    [Test]
    procedure Resolve_PlainLeftArrow_ReturnsMoveLeft;

    [Test]
    procedure Resolve_ShiftRightArrow_ReturnsMoveRightWithExtend;

    [Test]
    procedure Resolve_CtrlArrows_ReturnsMoveWordActions;

    [Test]
    procedure Resolve_CtrlBackspace_ReturnsDeleteWordLeft;

    [Test]
    procedure Resolve_CtrlDelete_ReturnsDeleteWordRight;

    [Test]
    procedure Resolve_PlainTab_ReturnsIndent;

    [Test]
    procedure Resolve_ShiftTab_ReturnsOutdent;

    [Test]
    procedure Resolve_CtrlZVariants_ReturnsUndoOrRedo;

    [Test]
    procedure Resolve_CtrlY_ReturnsRedo;

    [Test]
    [TestCase('PlusMainKeyboard', '187,ZoomIn')]
    [TestCase('PlusNumericKeypad', '107,ZoomIn')]
    [TestCase('MinusMainKeyboard', '189,ZoomOut')]
    [TestCase('MinusNumericKeypad', '109,ZoomOut')]
    [TestCase('ZeroMainKeyboard', '48,ResetZoom')]
    [TestCase('ZeroNumericKeypad', '96,ResetZoom')]
    procedure Resolve_CtrlZoomKey_ReturnsZoomAction(const Key: Word; const Expected: TEditorKeyAction);

    [Test]
    procedure Resolve_ShiftInsert_ReturnsPaste;

    [Test]
    procedure Resolve_CtrlInsert_ReturnsCopy;

    [Test]
    procedure Resolve_ShiftDelete_ReturnsCut;

    [Test]
    procedure Resolve_CtrlAltLetter_IsNotHandled;

    [Test]
    procedure Resolve_PlainAltArrow_IsNotHandled;

    [Test]
    procedure Resolve_UnmappedKey_IsNotHandled;

    [Test]
    [TestCase('A', '65,SelectAll')]
    [TestCase('C', '67,Copy')]
    [TestCase('X', '88,Cut')]
    [TestCase('V', '86,Paste')]
    [TestCase('Z', '90,Undo')]
    [TestCase('Y', '89,Redo')]
    [TestCase('B', '66,Bold')]
    [TestCase('I', '73,Italic')]
    [TestCase('K', '75,Link')]
    [TestCase('Left', '37,MoveWordLeft')]
    [TestCase('Backspace', '8,DeleteWordLeft')]
    procedure Resolve_WindowsCmdKey_ActsAsCtrl(const Key: Word; const Expected: TEditorKeyAction);

    [Test]
    [TestCase('A', '65,SelectAll')]
    [TestCase('C', '67,Copy')]
    [TestCase('X', '88,Cut')]
    [TestCase('V', '86,Paste')]
    [TestCase('Z', '90,Undo')]
    [TestCase('Y', '89,Redo')]
    [TestCase('B', '66,Bold')]
    [TestCase('I', '73,Italic')]
    [TestCase('K', '75,Link')]
    [TestCase('Plus', '187,ZoomIn')]
    [TestCase('Zero', '48,ResetZoom')]
    [TestCase('Home', '36,MoveDocumentStart')]
    [TestCase('ForwardDelete', '46,DeleteWordRight')]
    procedure Resolve_MacOSCmdKey_ActsAsCtrlOnWindows(const Key: Word; const Expected: TEditorKeyAction);

    [Test]
    procedure Resolve_MacOSShiftCmdZ_ReturnsRedo;

    [Test]
    [TestCase('Left', '37,MoveLineStart')]
    [TestCase('Right', '39,MoveLineEnd')]
    [TestCase('Up', '38,MoveDocumentStart')]
    [TestCase('Down', '40,MoveDocumentEnd')]
    [TestCase('Backspace', '8,DeleteToLineStart')]
    procedure Resolve_MacOSCmdArrowOrBackspace_ReachesLineOrDocument(const Key: Word;
                                                                     const Expected: TEditorKeyAction);

    [Test]
    procedure Resolve_MacOSShiftCmdLeft_ExtendsToLineStart;

    [Test]
    [TestCase('Left', '37,MoveWordLeft')]
    [TestCase('Right', '39,MoveWordRight')]
    [TestCase('Backspace', '8,DeleteWordLeft')]
    [TestCase('ForwardDelete', '46,DeleteWordRight')]
    procedure Resolve_MacOSOptionKey_WorksByWord(const Key: Word; const Expected: TEditorKeyAction);

    [Test]
    procedure Resolve_MacOSShiftOptionRight_ExtendsByWord;

    [Test]
    procedure Resolve_MacOSCtrlLeft_ActsAsCmd;

    [Test]
    procedure Resolve_MacOSOptionLetter_IsLeftToTheCharacterPath;

    [Test]
    procedure Resolve_MacOSOptionCmdLetter_IsNotHandled;

    [Test]
    [TestCase('Left', '37,MoveLeft')]
    [TestCase('Home', '36,MoveLineStart')]
    [TestCase('Backspace', '8,DeleteBack')]
    procedure Resolve_MacOSPlainKey_ActsAsOnWindows(const Key: Word; const Expected: TEditorKeyAction);
  end;

  [TestFixture]
  TMarkdownKeyConventionTests = class
  public
    [Test]
    procedure Native_OnWindows_ReturnsWindows;

    [Test]
    procedure IsCommandHeld_CtrlOrCmd_ReturnsTrue;

    [Test]
    procedure IsCommandHeld_ShiftOrAlt_ReturnsFalse;

    [Test]
    procedure CommandShortCut_Windows_AddsCtrl;

    [Test]
    procedure CommandShortCut_MacOS_AddsCmd;
  end;

  [TestFixture]
  TMarkdownEditorKeyDispatchTests = class
  private
    const
      IndentWidth = 2;
    var
      FModel: TMarkdownEditorModel;

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure Apply_MoveRightAction_MovesCaretRightAndReturnsHandled;

    [Test]
    procedure Apply_IndentAction_InsertsIndentWidthSpaces;

    [Test]
    procedure Apply_BoldAction_WrapsSelectionInBoldMarkers;

    [Test]
    procedure Apply_NoneAction_ReturnsNotHandled;
  end;

implementation

uses
  System.UITypes;

class function TMarkdownEditorKeymapTests.ResolveOnWindows(const Key: Word; const Shift: TShiftState): TEditorKeyStroke;
begin
  Result := TMarkdownEditorKeymap.Resolve(Key, Shift, TMarkdownKeyConvention.Windows);
end;

class function TMarkdownEditorKeymapTests.ResolveOnMacOS(const Key: Word; const Shift: TShiftState): TEditorKeyStroke;
begin
  Result := TMarkdownEditorKeymap.Resolve(Key, Shift, TMarkdownKeyConvention.MacOS);
end;

procedure TMarkdownEditorKeymapTests.Resolve_PlainLeftArrow_ReturnsMoveLeft;
begin
  const Stroke = ResolveOnWindows(vkLeft, []);

  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.MoveLeft, Stroke.Action);
  Assert.IsFalse(Stroke.Extend);
end;

procedure TMarkdownEditorKeymapTests.Resolve_ShiftRightArrow_ReturnsMoveRightWithExtend;
begin
  const Stroke = ResolveOnWindows(vkRight, [ssShift]);

  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.MoveRight, Stroke.Action);
  Assert.IsTrue(Stroke.Extend);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlArrows_ReturnsMoveWordActions;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.MoveWordLeft, ResolveOnWindows(vkLeft, [ssCtrl]).Action);
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.MoveWordRight, ResolveOnWindows(vkRight, [ssCtrl]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlBackspace_ReturnsDeleteWordLeft;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.DeleteWordLeft, ResolveOnWindows(vkBack, [ssCtrl]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlDelete_ReturnsDeleteWordRight;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.DeleteWordRight, ResolveOnWindows(vkDelete, [ssCtrl]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_PlainTab_ReturnsIndent;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Indent, ResolveOnWindows(vkTab, []).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_ShiftTab_ReturnsOutdent;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Outdent, ResolveOnWindows(vkTab, [ssShift]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlZVariants_ReturnsUndoOrRedo;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Undo, ResolveOnWindows(vkZ, [ssCtrl]).Action);
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Redo, ResolveOnWindows(vkZ, [ssCtrl, ssShift]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlY_ReturnsRedo;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Redo, ResolveOnWindows(vkY, [ssCtrl]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlZoomKey_ReturnsZoomAction(const Key: Word;
  const Expected: TEditorKeyAction);
begin
  const Actual = ResolveOnWindows(Key, [ssCtrl]).Action;

  Assert.AreEqual<TEditorKeyAction>(Expected, Actual);
end;

procedure TMarkdownEditorKeymapTests.Resolve_ShiftInsert_ReturnsPaste;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Paste, ResolveOnWindows(vkInsert, [ssShift]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlInsert_ReturnsCopy;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Copy, ResolveOnWindows(vkInsert, [ssCtrl]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_ShiftDelete_ReturnsCut;
begin
  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Cut, ResolveOnWindows(vkDelete, [ssShift]).Action);
end;

procedure TMarkdownEditorKeymapTests.Resolve_CtrlAltLetter_IsNotHandled;
begin
  // AltGr reaches the control as Ctrl+Alt; claiming it would eat the character
  // the layout puts behind that combination.
  const Stroke = ResolveOnWindows(vkB, [ssCtrl, ssAlt]);

  Assert.IsFalse(Stroke.Handled);
end;

procedure TMarkdownEditorKeymapTests.Resolve_PlainAltArrow_IsNotHandled;
begin
  Assert.IsFalse(ResolveOnWindows(vkLeft, [ssAlt]).Handled);
end;

procedure TMarkdownEditorKeymapTests.Resolve_UnmappedKey_IsNotHandled;
begin
  Assert.IsFalse(ResolveOnWindows(vkF5, []).Handled);
end;

procedure TMarkdownEditorKeymapTests.Resolve_WindowsCmdKey_ActsAsCtrl(const Key: Word;
  const Expected: TEditorKeyAction);
begin
  const Actual = ResolveOnWindows(Key, [ssCommand]).Action;

  Assert.AreEqual<TEditorKeyAction>(Expected, Actual);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSCmdKey_ActsAsCtrlOnWindows(const Key: Word;
  const Expected: TEditorKeyAction);
begin
  const Actual = ResolveOnMacOS(Key, [ssCommand]).Action;

  Assert.AreEqual<TEditorKeyAction>(Expected, Actual);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSShiftCmdZ_ReturnsRedo;
begin
  const Actual = ResolveOnMacOS(vkZ, [ssCommand, ssShift]).Action;

  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.Redo, Actual);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSCmdArrowOrBackspace_ReachesLineOrDocument(const Key: Word;
  const Expected: TEditorKeyAction);
begin
  const Actual = ResolveOnMacOS(Key, [ssCommand]).Action;

  Assert.AreEqual<TEditorKeyAction>(Expected, Actual);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSShiftCmdLeft_ExtendsToLineStart;
begin
  const Stroke = ResolveOnMacOS(vkLeft, [ssCommand, ssShift]);

  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.MoveLineStart, Stroke.Action);
  Assert.IsTrue(Stroke.Extend);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSOptionKey_WorksByWord(const Key: Word;
  const Expected: TEditorKeyAction);
begin
  const Actual = ResolveOnMacOS(Key, [ssAlt]).Action;

  Assert.AreEqual<TEditorKeyAction>(Expected, Actual);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSShiftOptionRight_ExtendsByWord;
begin
  const Stroke = ResolveOnMacOS(vkRight, [ssAlt, ssShift]);

  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.MoveWordRight, Stroke.Action);
  Assert.IsTrue(Stroke.Extend);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSCtrlLeft_ActsAsCmd;
begin
  const Actual = ResolveOnMacOS(vkLeft, [ssCtrl]).Action;

  Assert.AreEqual<TEditorKeyAction>(TEditorKeyAction.MoveLineStart, Actual);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSOptionLetter_IsLeftToTheCharacterPath;
begin
  // Option+B types a character on a Mac keyboard.
  Assert.IsFalse(ResolveOnMacOS(vkB, [ssAlt]).Handled);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSOptionCmdLetter_IsNotHandled;
begin
  Assert.IsFalse(ResolveOnMacOS(vkB, [ssAlt, ssCommand]).Handled);
end;

procedure TMarkdownEditorKeymapTests.Resolve_MacOSPlainKey_ActsAsOnWindows(const Key: Word;
  const Expected: TEditorKeyAction);
begin
  const Actual = ResolveOnMacOS(Key, []).Action;

  Assert.AreEqual<TEditorKeyAction>(Expected, Actual);
end;

procedure TMarkdownKeyConventionTests.Native_OnWindows_ReturnsWindows;
begin
  Assert.AreEqual<TMarkdownKeyConvention>(TMarkdownKeyConvention.Windows, TMarkdownKeyConvention.Native);
end;

procedure TMarkdownKeyConventionTests.IsCommandHeld_CtrlOrCmd_ReturnsTrue;
begin
  Assert.IsTrue(TMarkdownKeyConvention.IsCommandHeld([ssCtrl]));
  Assert.IsTrue(TMarkdownKeyConvention.IsCommandHeld([ssCommand]));
  Assert.IsTrue(TMarkdownKeyConvention.IsCommandHeld([ssCommand, ssShift]));
end;

procedure TMarkdownKeyConventionTests.IsCommandHeld_ShiftOrAlt_ReturnsFalse;
begin
  Assert.IsFalse(TMarkdownKeyConvention.IsCommandHeld([]));
  Assert.IsFalse(TMarkdownKeyConvention.IsCommandHeld([ssShift, ssAlt]));
end;

procedure TMarkdownKeyConventionTests.CommandShortCut_Windows_AddsCtrl;
begin
  const Expected = (scCtrl or vkC);

  const Actual = TMarkdownKeyConvention.Windows.CommandShortCut(vkC);

  Assert.AreEqual(Integer(Expected), Integer(Actual));
end;

procedure TMarkdownKeyConventionTests.CommandShortCut_MacOS_AddsCmd;
begin
  const Expected = (scCommand or vkC);

  const Actual = TMarkdownKeyConvention.MacOS.CommandShortCut(vkC);

  Assert.AreEqual(Integer(Expected), Integer(Actual));
end;

procedure TMarkdownEditorKeyDispatchTests.Setup;
begin
  FModel := TMarkdownEditorModel.Create;
end;

procedure TMarkdownEditorKeyDispatchTests.TearDown;
begin
  FModel.Free;
end;

procedure TMarkdownEditorKeyDispatchTests.Apply_MoveRightAction_MovesCaretRightAndReturnsHandled;
begin
  FModel.LoadText('hello');
  FModel.CaretPosition := 0;
  const Stroke = TEditorKeyStroke.Create(TEditorKeyAction.MoveRight, False);

  const Handled = TMarkdownEditorKeyDispatch.Apply(FModel, Stroke, IndentWidth);

  Assert.IsTrue(Handled);
  Assert.AreEqual(1, FModel.CaretPosition);
end;

procedure TMarkdownEditorKeyDispatchTests.Apply_IndentAction_InsertsIndentWidthSpaces;
begin
  FModel.LoadText('line');
  FModel.CaretPosition := 0;
  const Stroke = TEditorKeyStroke.Create(TEditorKeyAction.Indent, False);

  TMarkdownEditorKeyDispatch.Apply(FModel, Stroke, IndentWidth);

  Assert.AreEqual('  line', FModel.Text);
end;

procedure TMarkdownEditorKeyDispatchTests.Apply_BoldAction_WrapsSelectionInBoldMarkers;
begin
  FModel.LoadText('Hello');
  FModel.SetSelection(0, 5);
  const Stroke = TEditorKeyStroke.Create(TEditorKeyAction.Bold, False);

  TMarkdownEditorKeyDispatch.Apply(FModel, Stroke, IndentWidth);

  Assert.AreEqual('**Hello**', FModel.Text);
end;

procedure TMarkdownEditorKeyDispatchTests.Apply_NoneAction_ReturnsNotHandled;
begin
  const Stroke = TEditorKeyStroke.Create(TEditorKeyAction.None, False);

  const Handled = TMarkdownEditorKeyDispatch.Apply(FModel, Stroke, IndentWidth);

  Assert.IsFalse(Handled);
end;

end.

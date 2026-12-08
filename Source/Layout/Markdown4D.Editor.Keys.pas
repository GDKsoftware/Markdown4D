unit Markdown4D.Editor.Keys;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

// The editor keymap, shared by every framework. Virtual key codes are identical
// across the VCL (VK_*) and FMX (vk*) constants, so one table serves both and a
// third host would inherit the same bindings for free. The host passes the key
// convention of its platform, so the macOS bindings are tested on Windows too.

interface

uses
  System.Classes,
  Markdown4D.Layout.KeyConvention,
  Markdown4D.Editor.Model;

type
  TEditorKeyAction = (
    None,
    MoveLeft, MoveRight, MoveUp, MoveDown,
    MoveWordLeft, MoveWordRight,
    MoveLineStart, MoveLineEnd,
    MoveDocumentStart, MoveDocumentEnd,
    MovePageUp, MovePageDown,
    DeleteBack, DeleteForward,
    DeleteWordLeft, DeleteWordRight, DeleteToLineStart,
    InsertLineBreak, Indent, Outdent,
    SelectAll, Copy, Cut, Paste, Undo, Redo,
    Bold, Italic, Link,
    ZoomIn, ZoomOut, ResetZoom);

  TEditorKeyStroke = record
    Action: TEditorKeyAction;
    // Shift held on a movement key: carry the selection along instead of
    // collapsing it.
    Extend: Boolean;
    class function Create(const Action: TEditorKeyAction; const Extend: Boolean): TEditorKeyStroke; static;
    function Handled: Boolean;
  end;

  TMarkdownEditorKeymap = record
  strict private
    class function ResolveWindows(const Key: Word; const Shift: TShiftState): TEditorKeyStroke; static;
    class function ResolveMacOS(const Key: Word; const Shift: TShiftState): TEditorKeyStroke; static;
    class function ResolveCommand(const Key: Word; const Extend: Boolean): TEditorKeyStroke; static;
    class function ResolveOption(const Key: Word; const Extend: Boolean): TEditorKeyStroke; static;
    class function ResolveControl(const Key: Word; const Extend: Boolean): TEditorKeyStroke; static;
    class function ResolvePlain(const Key: Word; const Extend: Boolean): TEditorKeyStroke; static;
    class function ZoomActionOf(const Key: Word): TEditorKeyAction; static;
  public
    class function Resolve(const Key: Word; const Shift: TShiftState;
                           const Convention: TMarkdownKeyConvention): TEditorKeyStroke; static;
  end;

  // Everything a keystroke can do to the text alone. What is left over needs the
  // on-screen layout (vertical movement, visual line ends, paging) or the host's
  // clipboard, and stays with the concrete editor control.
  TMarkdownEditorKeyDispatch = record
    class function Apply(const Model: TMarkdownEditorModel; const Stroke: TEditorKeyStroke;
      const IndentWidth: Integer): Boolean; static;
  end;

implementation

uses
  System.UITypes,
  Markdown4D.Defines,
  Markdown4D.Editor.Actions,
  Markdown4D.Layout.Zoom;

class function TEditorKeyStroke.Create(const Action: TEditorKeyAction; const Extend: Boolean): TEditorKeyStroke;
begin
  Result.Action := Action;
  Result.Extend := Extend;
end;

function TEditorKeyStroke.Handled: Boolean;
begin
  Result := Action <> TEditorKeyAction.None;
end;

class function TMarkdownEditorKeymap.Resolve(const Key: Word; const Shift: TShiftState;
  const Convention: TMarkdownKeyConvention): TEditorKeyStroke;
begin
  case Convention of
    TMarkdownKeyConvention.Windows : Result := ResolveWindows(Key, Shift);
    TMarkdownKeyConvention.MacOS   : Result := ResolveMacOS(Key, Shift);
  else
    raise EMarkdownError.CreateFmt(UnhandledKeyConventionMessage, [Ord(Convention)]);
  end;
end;

class function TMarkdownEditorKeymap.ResolveWindows(const Key: Word; const Shift: TShiftState): TEditorKeyStroke;
begin
  const Extend = ssShift in Shift;

  // AltGr arrives as Ctrl+Alt. Claiming those would swallow the characters that
  // layouts put behind AltGr, so the keystroke is left to the character path.
  if ssAlt in Shift then
  begin
    Result := TEditorKeyStroke.Create(TEditorKeyAction.None, False);
    Exit;
  end;

  if TMarkdownKeyConvention.IsCommandHeld(Shift) then
  begin
    Result := ResolveControl(Key, Extend);
    Exit;
  end;

  Result := ResolvePlain(Key, Extend);
end;

class function TMarkdownEditorKeymap.ResolveMacOS(const Key: Word; const Shift: TShiftState): TEditorKeyStroke;
begin
  const Extend = ssShift in Shift;
  const IsCommandHeld = TMarkdownKeyConvention.IsCommandHeld(Shift);
  const IsOptionHeld = (ssAlt in Shift);

  // Option with Cmd belongs to the host's menus.
  if IsOptionHeld and IsCommandHeld then
  begin
    Result := TEditorKeyStroke.Create(TEditorKeyAction.None, False);
    Exit;
  end;

  if IsOptionHeld then
  begin
    Result := ResolveOption(Key, Extend);
    Exit;
  end;

  if IsCommandHeld then
  begin
    Result := ResolveCommand(Key, Extend);
    Exit;
  end;

  Result := ResolvePlain(Key, Extend);
end;

// Cmd does what Ctrl does on Windows, except on the arrows and Delete, where it
// reaches for the line and the document.
class function TMarkdownEditorKeymap.ResolveCommand(const Key: Word; const Extend: Boolean): TEditorKeyStroke;
begin
  var Action: TEditorKeyAction;

  case Key of
    vkLeft:
      Action := TEditorKeyAction.MoveLineStart;
    vkRight:
      Action := TEditorKeyAction.MoveLineEnd;
    vkUp:
      Action := TEditorKeyAction.MoveDocumentStart;
    vkDown:
      Action := TEditorKeyAction.MoveDocumentEnd;
    vkBack:
      Action := TEditorKeyAction.DeleteToLineStart;
  else
    Result := ResolveControl(Key, Extend);
    Exit;
  end;

  Result := TEditorKeyStroke.Create(Action, Extend);
end;

// Option with a letter types a character on macOS, so only the arrows and the
// Delete keys are claimed.
class function TMarkdownEditorKeymap.ResolveOption(const Key: Word; const Extend: Boolean): TEditorKeyStroke;
begin
  var Action := TEditorKeyAction.None;

  case Key of
    vkLeft:
      Action := TEditorKeyAction.MoveWordLeft;
    vkRight:
      Action := TEditorKeyAction.MoveWordRight;
    vkBack:
      Action := TEditorKeyAction.DeleteWordLeft;
    vkDelete:
      Action := TEditorKeyAction.DeleteWordRight;
  end;

  Result := TEditorKeyStroke.Create(Action, Extend);
end;

class function TMarkdownEditorKeymap.ResolveControl(const Key: Word; const Extend: Boolean): TEditorKeyStroke;
begin
  var Action: TEditorKeyAction;

  case Key of
    vkA:
      Action := TEditorKeyAction.SelectAll;
    vkC:
      Action := TEditorKeyAction.Copy;
    vkX:
      Action := TEditorKeyAction.Cut;
    vkV:
      Action := TEditorKeyAction.Paste;
    vkZ:
      if Extend then
        Action := TEditorKeyAction.Redo
      else
        Action := TEditorKeyAction.Undo;
    vkY:
      Action := TEditorKeyAction.Redo;
    vkB:
      Action := TEditorKeyAction.Bold;
    vkI:
      Action := TEditorKeyAction.Italic;
    vkK:
      Action := TEditorKeyAction.Link;
    vkLeft:
      Action := TEditorKeyAction.MoveWordLeft;
    vkRight:
      Action := TEditorKeyAction.MoveWordRight;
    vkHome:
      Action := TEditorKeyAction.MoveDocumentStart;
    vkEnd:
      Action := TEditorKeyAction.MoveDocumentEnd;
    vkBack:
      Action := TEditorKeyAction.DeleteWordLeft;
    vkDelete:
      Action := TEditorKeyAction.DeleteWordRight;
    vkInsert:
      Action := TEditorKeyAction.Copy;
  else
    Action := ZoomActionOf(Key);
  end;

  Result := TEditorKeyStroke.Create(Action, Extend);
end;

class function TMarkdownEditorKeymap.ZoomActionOf(const Key: Word): TEditorKeyAction;
begin
  case TMarkdownZoom.ActionOfKey(Key) of
    TMarkdownZoomAction.StepIn  : Result := TEditorKeyAction.ZoomIn;
    TMarkdownZoomAction.StepOut : Result := TEditorKeyAction.ZoomOut;
    TMarkdownZoomAction.Reset   : Result := TEditorKeyAction.ResetZoom;
  else
    Result := TEditorKeyAction.None;
  end;
end;

class function TMarkdownEditorKeymap.ResolvePlain(const Key: Word; const Extend: Boolean): TEditorKeyStroke;
begin
  var Action := TEditorKeyAction.None;

  case Key of
    vkLeft:
      Action := TEditorKeyAction.MoveLeft;
    vkRight:
      Action := TEditorKeyAction.MoveRight;
    vkUp:
      Action := TEditorKeyAction.MoveUp;
    vkDown:
      Action := TEditorKeyAction.MoveDown;
    vkHome:
      Action := TEditorKeyAction.MoveLineStart;
    vkEnd:
      Action := TEditorKeyAction.MoveLineEnd;
    vkPrior:
      Action := TEditorKeyAction.MovePageUp;
    vkNext:
      Action := TEditorKeyAction.MovePageDown;
    vkBack:
      Action := TEditorKeyAction.DeleteBack;
    vkDelete:
      if Extend then
        Action := TEditorKeyAction.Cut
      else
        Action := TEditorKeyAction.DeleteForward;
    vkInsert:
      if Extend then
        Action := TEditorKeyAction.Paste;
    vkReturn:
      Action := TEditorKeyAction.InsertLineBreak;
    vkTab:
      if Extend then
        Action := TEditorKeyAction.Outdent
      else
        Action := TEditorKeyAction.Indent;
  end;

  Result := TEditorKeyStroke.Create(Action, Extend);
end;

class function TMarkdownEditorKeyDispatch.Apply(const Model: TMarkdownEditorModel;
  const Stroke: TEditorKeyStroke; const IndentWidth: Integer): Boolean;
begin
  Result := True;

  case Stroke.Action of
    TEditorKeyAction.MoveLeft:
      begin
        Model.BreakUndoCoalescing;
        Model.MoveCaret(-1, Stroke.Extend);
      end;
    TEditorKeyAction.MoveRight:
      begin
        Model.BreakUndoCoalescing;
        Model.MoveCaret(1, Stroke.Extend);
      end;
    TEditorKeyAction.MoveWordLeft:
      begin
        Model.BreakUndoCoalescing;
        Model.MoveWordLeft(Stroke.Extend);
      end;
    TEditorKeyAction.MoveWordRight:
      begin
        Model.BreakUndoCoalescing;
        Model.MoveWordRight(Stroke.Extend);
      end;
    TEditorKeyAction.MoveDocumentStart:
      begin
        Model.BreakUndoCoalescing;
        Model.MoveCaretTo(0, Stroke.Extend);
      end;
    TEditorKeyAction.MoveDocumentEnd:
      begin
        Model.BreakUndoCoalescing;
        Model.MoveCaretTo(Length(Model.Text), Stroke.Extend);
      end;
    TEditorKeyAction.DeleteBack:
      Model.DeleteBackward;
    TEditorKeyAction.DeleteForward:
      Model.DeleteForward;
    TEditorKeyAction.DeleteWordLeft:
      Model.DeleteWordLeft;
    TEditorKeyAction.DeleteWordRight:
      Model.DeleteWordRight;
    TEditorKeyAction.InsertLineBreak:
      TMarkdownEditorActions.InsertLineBreak(Model);
    TEditorKeyAction.Indent:
      TMarkdownEditorActions.Indent(Model, IndentWidth);
    TEditorKeyAction.Outdent:
      TMarkdownEditorActions.Outdent(Model, IndentWidth);
    TEditorKeyAction.SelectAll:
      Model.SelectAll;
    TEditorKeyAction.Undo:
      Model.Undo;
    TEditorKeyAction.Redo:
      Model.Redo;
    TEditorKeyAction.Bold:
      Model.ExecuteCommand(TEditorCommand.Bold);
    TEditorKeyAction.Italic:
      Model.ExecuteCommand(TEditorCommand.Italic);
    TEditorKeyAction.Link:
      Model.ExecuteCommand(TEditorCommand.Link);
  else
    Result := False;
  end;
end;

end.

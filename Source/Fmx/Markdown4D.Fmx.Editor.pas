unit Markdown4D.Fmx.Editor;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

// C++Builder: inside Markdown4d::Fmx the generated header would look up Fmx::
// in this namespace, so it gets an alias for each FMX namespace it names.
(*$HPPEMIT 'namespace Markdown4d { namespace Fmx { namespace Controls = ::Fmx::Controls; } }'*)
(*$HPPEMIT 'namespace Markdown4d { namespace Fmx { namespace Graphics = ::Fmx::Graphics; } }'*)
(*$HPPEMIT 'namespace Markdown4d { namespace Fmx { namespace Menus = ::Fmx::Menus; } }'*)
(*$HPPEMIT 'namespace Markdown4d { namespace Fmx { namespace Types = ::Fmx::Types; } }'*)

// C++Builder: the IDE cuts a package name at its first dot and so never adds
// these libraries to a C++ project. The generated header names them itself.
{$HPPEMIT '#ifdef USEPACKAGES'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.bpi"'}
{$HPPEMIT '  #pragma link "Markdown4D.Fmx.bpi"'}
{$HPPEMIT '#elif defined(_WIN64) && (__clang_major__ < 15)'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.a"'}
{$HPPEMIT '  #pragma link "Markdown4D.Fmx.a"'}
{$HPPEMIT '#else'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.lib"'}
{$HPPEMIT '  #pragma link "Markdown4D.Fmx.lib"'}
{$HPPEMIT '#endif'}

{$SCOPEDENUMS ON}

interface

uses
  System.Classes,
  System.Types,
  System.UITypes,
  System.Generics.Collections,
  FMX.Types,
  FMX.Controls,
  FMX.Graphics,
  FMX.Menus,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Theme,
  Markdown4D.Editor.Model,
  Markdown4D.Editor.Rows,
  Markdown4D.Editor.Keys,
  Markdown4D.Editor.Actions,
  Markdown4D.Editor.ContextMenu,
  Markdown4D.Editor.Highlights,
  Markdown4D.Defines,
  Markdown4D.Editor.Highlighter,
  Markdown4D.Viewer.Lifetime,
  Markdown4D.Viewer.Clicks,
  Markdown4D.Editor.PreviewPacer,
  Markdown4D.Layout.ResizePacer,
  Markdown4D.Layout.Zoom,
  Markdown4D.Layout.KeyConvention,
  Markdown4D.Layout.Pointer,
  Markdown4D.Viewer.ScrollBar,
  Markdown4D.Fmx.Painter,
  Markdown4D.AutoScroll,
  Markdown4D.Fmx.AutoScroll,
  Markdown4D.Fmx.Viewer;

type
  // Fired whenever either pane scrolls while a preview is linked, reporting the
  // source line now at the top. Hosts use it to keep an outline/ToC in sync.
  TMarkdownSyncScrollEvent = procedure(Sender: TObject; const SourceLine: Integer) of object;

  TMarkdownEditor = class(TControl, IMarkdownAutoScrollTarget)
  private
    const
      {$IFDEF LINUX}
      // On Linux the middle button pastes the primary selection, which an
      // editor must keep; the viewer has nothing to paste into.
      DefaultAutoScroll = False;
      {$ELSE}
      DefaultAutoScroll = True;
      {$ENDIF}
      DefaultControlWidth = 400;
      DefaultControlHeight = 300;
      SelectionFillColor = TLayoutColor($402F81F7);
      MatchFillColor = TLayoutColor($55E3B341);
      CaretBlinkIntervalMilliseconds = 500;
      DoubleClickWindowMilliseconds = 500;
      DoubleClickSlopDips = 4;
      MinimumWrapWidthDips = 48;
      FoldMarkerWidthDips = 14;
      DeleteChar = #127;
      DefaultIndentWidth = 2;
      DragThresholdPx = 4;
    var
      FLifetime: IMarkdownViewerLifetime;
      FModel: TMarkdownEditorModel;
      FHighlighter: TMarkdownSourceHighlighter;
      FMatches: TMarkdownEditorHighlights;
      FTheme: TMarkdownTheme;
      FOwnsTheme: Boolean;
      FThemePreset: TMarkdownThemePreset;
      FDesignSampleActive: Boolean;
      FMeasureBitmap: TBitmap;
      FMeasurePainter: TMarkdownFmxPainter;
      FMeasurePainterLifetime: IPainter;
      FScrollOffset: Single;
      FIndentWidth: Integer;
      FKeyConvention: TMarkdownKeyConvention;
      FShowLineNumbers: Boolean;
      FSelecting: Boolean;
      FDraggingScrollBar: Boolean;
      FScrollBarGrabDelta: Single;
      FSelectionAnchor: Integer;
      FDragPending: Boolean;
      FDraggingSelection: Boolean;
      FDragOriginX: Single;
      FDragOriginY: Single;
      FDragOffset: Integer;
      FContextMenu: TPopupMenu;
      FClickCount: Integer;
      FClickGesture: TMarkdownClickGesture;
      FLastClickTicks: Cardinal;
      FLastClickX: Single;
      FLastClickY: Single;
      FDragX: Single;
      FDragY: Single;
      FAutoScrollTimer: TTimer;
      FCaretTimer: TTimer;
      FCaretVisible: Boolean;
      FPreview: TMarkdownViewer;
      FPreviewTimer: TTimer;
      FLastPreviewUpdateMilliseconds: Int64;
      FWrapTimer: TTimer;
      FWrapPacer: TMarkdownResizePacer;
      FLastWrapMilliseconds: Int64;
      FZoom: Integer;
      FPendingZoom: Integer;
      FZoomTimer: TTimer;
      FZoomPacer: TMarkdownResizePacer;
      FAppliedWrapWidth: Single;
      FPreviewDirty: Boolean;
      FUpdatingPreview: Boolean;
      FSyncScroll: Boolean;
      FAutoScroller: TMarkdownFmxAutoScroller;
      FSyncing: Boolean;
      FRowModel: TMarkdownEditorRows;
      FRows: TArray<TVisualRow>;
      FOnChange: TNotifyEvent;
      FOnScroll: TNotifyEvent;
      FOnAutoScrollChange: TNotifyEvent;
      FOnZoomChange: TNotifyEvent;
      FOnSyncScroll: TMarkdownSyncScrollEvent;
    procedure CreateCaretTimer;
    procedure CreatePreviewTimer;
    procedure CreateAutoScrollTimer;
    procedure HandleModelChange(const Sender: TObject; const Range: TEditorReplaceRange);
    procedure HandleCaretTimer(Sender: TObject);
    procedure HandlePreviewTimer(Sender: TObject);
    procedure HandleAutoScrollTimer(Sender: TObject);
    function ClickCountAt(const X, Y: Single; const Shift: TShiftState; const Ticks: Cardinal): Integer;
    procedure RecordClick(const X, Y: Single; const Ticks: Cardinal);
    procedure UpdateSelectionToPoint(const X, Y: Single);
    procedure UpdateAutoScroll(const X, Y: Single);
    procedure SchedulePreviewUpdate;
    procedure SetPreview(const Value: TMarkdownViewer);
    function GetSyntaxExtensions: TMarkdownSyntaxExtensions;
    procedure SetSyntaxExtensions(const Value: TMarkdownSyntaxExtensions);
    procedure UnhookPreviewScroll;
    procedure HandleInternalPreviewScroll(Sender: TObject);
    procedure SyncPreviewToEditor;
    procedure KeepCaretLineInPreview;
    function PreviewOffsetShowingLine(const SourceLine: Integer): Single;
    function TryGetVisibleCaretLine(out CaretLine: Integer): Boolean;
    procedure RestorePreviewScroll(const PreviousOffset: Single);
    procedure DoSyncScroll(const SourceLine: Integer);
    function TryBeginScrollBarDrag(const X, Y: Single): Boolean;
    procedure DragScrollBarTo(const Y: Single);
    procedure DrawScrollBar;
    procedure RenderContent(const Target: TCanvas; const TargetWidth, TargetHeight, ScrollY: Single;
      const DrawCaret: Boolean);
    procedure RebuildRows;
    procedure CreateWrapTimer;
    procedure CreateZoomTimer;
    procedure ApplyWrapWidth;
    procedure ApplyWrapWidthNow;
    procedure HandleWrapTimer(Sender: TObject);
    function WrapWidthPx: Single;
    function RowCount: Integer;
    function RowIndexOfOffset(const Offset: Integer): Integer;
    function OffsetAtRowX(const RowIndex: Integer; const TargetX: Single): Integer;
    function RowText(const Row: TVisualRow): string;
    procedure DrawRowSelection(const Painter: IPainter; const Row: TVisualRow;
      const TextLeft, Top, TargetWidth: Single);
    procedure DrawRowMatches(const Painter: IPainter; const Row: TVisualRow; const TextLeft, Top: Single);
    procedure DrawRowTokens(const Painter: IPainter; const Row: TVisualRow; const LineText: string;
      const Tokens: TArray<TMarkdownSourceToken>; const TextLeft, Top: Single);
    procedure DrawGutterNumber(const Painter: IPainter; const LineIndex: Integer; const GutterWidth, Top: Single);
    procedure DrawFoldMarker(const Painter: IPainter; const GutterWidth, Top: Single; const Collapsed: Boolean);
    function HandleFoldClick(const X, Y: Single): Boolean;
    function BeginSelectionDrag(const X, Y: Single; const Offset: Integer): Boolean;
    procedure UpdateSelectionDrag(const X, Y: Single);
    function FinishSelectionDrag(const X, Y: Single): Boolean;
    procedure RaiseClick(const Kind: TMarkdownClickKind);
    procedure PopupContextMenu(const X, Y: Single);
    procedure HandleContextItemClick(Sender: TObject);
    function FoldGutterWidthPx: Single;
    function TokenColor(const Kind: TMarkdownSourceTokenKind): TLayoutColor;
    function GutterWidthPx(const Painter: IPainter): Single;
    function CodeFont: TMarkdownFontStyle;
    procedure SetZoom(const Value: Integer);
    procedure StepZoom(const Percent: Integer);
    procedure ApplyZoomNow;
    procedure HandleZoomTimer(Sender: TObject);
    function LineHeightPx: Single;
    function VisibleLineCount: Integer;
    function TextLeftPx: Single;
    function CaretWidthPx: Single;
    function LineTextAt(const LineIndex: Integer): string;
    function LineStartOffset(const LineIndex: Integer): Integer;
    function OffsetFromPoint(const X, Y: Single): Integer;
    function CurrentAnchor: Integer;
    function CaretPixelPos(const ScrollY: Single): TLayoutPointF;
    function ContentHeightPx: Single;
    function MaxScrollOffset: Single;
    procedure SetScrollOffset(const Value: Single);
    procedure ScrollCaretIntoView;
    procedure RedrawContent;
    function GetAutoScroll: Boolean;
    function GetIsAutoScrolling: Boolean;
    procedure PaintAutoScrollOrigin;
    procedure SetAutoScroll(const Value: Boolean);
    function CanAutoScroll: Boolean;
    procedure AutoScrollBy(const Delta: Single);
    procedure AutoScrollChanged;
    procedure RevealSelection;
    procedure RefreshAfterEdit;
    function CutSelection: Boolean;
    function PasteClipboardText: Boolean;
    procedure RestartCaretBlink;
    procedure MoveVertical(const RowDelta: Integer; const Extend: Boolean);
    procedure SetCaretTo(const Offset: Integer; const Extend: Boolean);
    procedure DeleteToLineStart;
    function HandleKey(const Key: Word; const Shift: TShiftState): Boolean;
    function ApplyKeyStroke(const Stroke: TEditorKeyStroke): Boolean;
    function GetText: string;
    procedure SetText(const Value: string);
    function IsTextStored: Boolean;
    procedure SetThemePreset(const Value: TMarkdownThemePreset);
    procedure EnsureDesignSample;
    function GetCaretPosition: Integer;
    procedure SetCaretPosition(const Value: Integer);
    function GetSelectedText: string;
    procedure SetTheme(const Value: TMarkdownTheme);
    procedure SetShowLineNumbers(const Value: Boolean);

  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Paint; override;
    procedure Resize; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseClick(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure DblClick; override;
    procedure MouseWheel(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); override;
    procedure KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    procedure DialogKey(var Key: Word; Shift: TShiftState); override;

  public
    constructor Create(Owner: TComponent); override;
    destructor Destroy; override;
    procedure ExecuteCommand(const Command: TEditorCommand);
    // Inserts Value at the caret, replacing the selection when there is one.
    procedure InsertText(const Value: string);
    procedure SelectAll;
    procedure ZoomIn;
    procedure ZoomOut;
    procedure ResetZoom;
    // Puts the selection on CharacterCount characters starting at StartOffset,
    // counted from 0 as the caret is, and shows them.
    procedure SelectRange(const StartOffset, CharacterCount: Integer);
    // Moves the selection the reader made in the attached preview onto the
    // same characters here, so a formatting command changes what was pointed
    // at instead of wherever the caret was left. False when the preview holds
    // no selection, or when it still shows an older version of the text, in
    // which case the offsets it hands out belong to another document.
    function TryAdoptPreviewSelection: Boolean;
    procedure Indent;
    procedure Outdent;
    procedure DeleteWordLeft;
    // Takes over Value as the new content through the smallest possible edit, so
    // undo history, caret and selection survive. Returns False when the text was
    // already identical.
    function MergeText(const Value: string): Boolean;
    procedure Undo;
    procedure Redo;
    function CanUndo: Boolean;
    function CanRedo: Boolean;
    // Copy, cut and paste as Ctrl+C, Ctrl+X and Ctrl+V do, for a host that offers
    // them in a menu or toolbar of its own. They try again while another program
    // holds the clipboard, and a cut keeps the text when the copy did not get there.
    procedure CopyToClipboard;
    procedure CutToClipboard;
    procedure PasteFromClipboard;
    // True when the clipboard holds text, so a host can enable its Paste item.
    function CanPaste: Boolean;
    procedure AttachPreview(const Viewer: TMarkdownViewer);
    procedure DetachPreview;
    procedure FlushPreview;
    procedure PaintTo(const Bitmap: TBitmap);
    function FirstVisibleSourceLine: Integer;
    function SourceLineStartOffset(const LineIndex: Integer): Integer;
    procedure ScrollToSourceLine(const LineIndex: Integer);
    function SaveEditState: IMarkdownEditorState;
    procedure LoadEditState(const State: IMarkdownEditorState);
    // Paints every occurrence of Needle, so a find bar can show all hits at
    // once. The marks follow later edits until they are cleared.
    procedure HighlightMatches(const Needle: string); overload;
    procedure HighlightMatches(const Needle: string; const Options: TMarkdownFindOptions); overload;
    procedure ClearHighlights;
    function HighlightCount: Integer;
    function FindMatchCount(const Needle: string): Integer; overload;
    function FindMatchCount(const Needle: string; const Options: TMarkdownFindOptions): Integer; overload;
    // Which match the selection is, counted from 0, for a "3 of 12"; -1 when
    // the selection is not a match.
    function FindMatchIndex(const Needle: string; const Options: TMarkdownFindOptions): Integer;
    function FindNext(const Needle: string): Boolean; overload;
    function FindNext(const Needle: string; const Options: TMarkdownFindOptions): Boolean; overload;
    function FindPrevious(const Needle: string; const Options: TMarkdownFindOptions): Boolean;
    function ReplaceCurrent(const Needle, Replacement: string; const Options: TMarkdownFindOptions): Boolean;
    function ReplaceAll(const Needle, Replacement: string; const Options: TMarkdownFindOptions): Integer;
    property CaretPosition: Integer read GetCaretPosition write SetCaretPosition;
    property SelectedText: string read GetSelectedText;
    property IsAutoScrolling: Boolean read GetIsAutoScrolling;
    property Theme: TMarkdownTheme read FTheme write SetTheme;
    // The keys the editor answers to and its menu shows, set to the platform's
    // own at creation: Cmd and Option on macOS, Ctrl elsewhere. Cmd works as
    // Ctrl does under either.
    property KeyConvention: TMarkdownKeyConvention read FKeyConvention write FKeyConvention;

  published
    property Text: string read GetText write SetText stored IsTextStored;
    property ThemePreset: TMarkdownThemePreset read FThemePreset write SetThemePreset
      default TMarkdownThemePreset.Light;
    property ShowLineNumbers: Boolean read FShowLineNumbers write SetShowLineNumbers default False;
    // Spaces inserted by Tab and removed by Shift+Tab.
    property IndentWidth: Integer read FIndentWidth write FIndentWidth default DefaultIndentWidth;
    // In percent: the text, its line height and the gutter grow with it.
    // Ctrl+wheel and Ctrl+Plus/Minus step through the levels browsers use,
    // Ctrl+0 resets it. The line at the top of the view stays there.
    property Zoom: Integer read FPendingZoom write SetZoom default TMarkdownZoom.DefaultPercent;
    property OnZoomChange: TNotifyEvent read FOnZoomChange write FOnZoomChange;
    // Link an editor to a viewer at design time to get a live preview and, when
    // SyncScroll is on, two-way scroll synchronisation between the panes.
    property Preview: TMarkdownViewer read FPreview write SetPreview;
    property SyncScroll: Boolean read FSyncScroll write FSyncScroll default True;
    // Syntax on top of GitHub Flavored Markdown that the editor colours, each
    // off unless named here. Set it to what the viewer beside it reads.
    property SyntaxExtensions: TMarkdownSyntaxExtensions read GetSyntaxExtensions write SetSyntaxExtensions
      default [];
    // A middle click scrolls the text by the distance of the pointer from
    // where it was pressed, until the next click, key or wheel turn.
    property AutoScroll: Boolean read GetAutoScroll write SetAutoScroll default DefaultAutoScroll;
    property Align;
    property Anchors;
    property Cursor;
    property Enabled;
    property Height;
    property HitTest;
    property Margins;
    property Opacity;
    property Padding;
    property PopupMenu;
    property Position;
    property Size;
    property TabOrder;
    property Visible;
    property Width;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnScroll: TNotifyEvent read FOnScroll write FOnScroll;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnAutoScrollChange: TNotifyEvent read FOnAutoScrollChange write FOnAutoScrollChange;
    property OnSyncScroll: TMarkdownSyncScrollEvent read FOnSyncScroll write FOnSyncScroll;
  end;

implementation

uses
  Markdown4D.Math.Font,
  Markdown4D.DesignSample,
  System.SysUtils,
  System.Math,
  System.Diagnostics,
  FMX.Platform,
  Markdown4D.Fmx.Clipboard,
  Markdown4D.Editor.PreviewScroll,
  Markdown4D.Layout.Defaults;

constructor TMarkdownEditor.Create(Owner: TComponent);
begin
  inherited Create(Owner);

  TMarkdownMathFont.EnsureInstalled;

  FLifetime := TMarkdownViewerLifetime.Create;

  Width := DefaultControlWidth;
  Height := DefaultControlHeight;
  HitTest := True;
  CanFocus := True;
  AutoCapture := True;
  TabStop := True;

  FTheme := TMarkdownTheme.CreateLight;
  FOwnsTheme := True;

  FModel := TMarkdownEditorModel.Create;
  FModel.OnChange := HandleModelChange;
  FRowModel := TMarkdownEditorRows.Create(FModel,
    function(const Text: string): Single
    begin
      Result := FMeasurePainter.MeasureText(Text, CodeFont).Width;
    end);
  FHighlighter := TMarkdownSourceHighlighter.Create;
  FMatches := TMarkdownEditorHighlights.Create;
  FSyncScroll := True;
  FIndentWidth := DefaultIndentWidth;
  FKeyConvention := TMarkdownKeyConvention.Native;

  FMeasureBitmap := TBitmap.Create(1, 1);
  FMeasurePainter := TMarkdownFmxPainter.Create(FMeasureBitmap.Canvas);
  FMeasurePainterLifetime := FMeasurePainter;

  FCaretVisible := True;
  CreateCaretTimer;
  CreatePreviewTimer;
  CreateWrapTimer;
  CreateZoomTimer;
  FZoom := TMarkdownZoom.DefaultPercent;
  FPendingZoom := TMarkdownZoom.DefaultPercent;
  CreateAutoScrollTimer;

  RebuildRows;
end;

destructor TMarkdownEditor.Destroy;
begin
  FAutoScroller.Free;
  FLifetime.Shutdown;
  FPreview := nil;
  if FPreviewTimer <> nil then
    FPreviewTimer.Enabled := False;
  if FCaretTimer <> nil then
    FCaretTimer.Enabled := False;
  if FAutoScrollTimer <> nil then
    FAutoScrollTimer.Enabled := False;

  FHighlighter.Free;
  FMatches.Free;
  FRowModel.Free;
  FModel.Free;
  FMeasurePainter := nil;
  FMeasurePainterLifetime := nil;
  FMeasureBitmap.Free;
  if FOwnsTheme then
    FTheme.Free;

  inherited Destroy;
end;

procedure TMarkdownEditor.CreateCaretTimer;
begin
  var TimerService: IFMXTimerService;
  if not TPlatformServices.Current.SupportsPlatformService(IFMXTimerService, TimerService) then
    Exit;

  FCaretTimer := TTimer.Create(Self);
  FCaretTimer.Enabled := False;
  FCaretTimer.Interval := CaretBlinkIntervalMilliseconds;
  FCaretTimer.OnTimer := HandleCaretTimer;
end;

procedure TMarkdownEditor.CreatePreviewTimer;
begin
  var TimerService: IFMXTimerService;
  if not TPlatformServices.Current.SupportsPlatformService(IFMXTimerService, TimerService) then
    Exit;

  FPreviewTimer := TTimer.Create(Self);
  FPreviewTimer.Enabled := False;
  FPreviewTimer.Interval := PreviewDebounceIntervalMilliseconds;
  FPreviewTimer.OnTimer := HandlePreviewTimer;
end;

procedure TMarkdownEditor.CreateWrapTimer;
begin
  var TimerService: IFMXTimerService;
  if not TPlatformServices.Current.SupportsPlatformService(IFMXTimerService, TimerService) then
    Exit;

  FWrapTimer := TTimer.Create(Self);
  FWrapTimer.Enabled := False;
  FWrapTimer.Interval := TMarkdownResizePacer.SettleMilliseconds;
  FWrapTimer.OnTimer := HandleWrapTimer;
end;

procedure TMarkdownEditor.CreateZoomTimer;
begin
  var TimerService: IFMXTimerService;
  if not TPlatformServices.Current.SupportsPlatformService(IFMXTimerService, TimerService) then
    Exit;

  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Enabled := False;
  FZoomTimer.Interval := TMarkdownResizePacer.SettleMilliseconds;
  FZoomTimer.OnTimer := HandleZoomTimer;
end;

procedure TMarkdownEditor.CreateAutoScrollTimer;
begin
  var TimerService: IFMXTimerService;
  if not TPlatformServices.Current.SupportsPlatformService(IFMXTimerService, TimerService) then
    Exit;

  FAutoScrollTimer := TTimer.Create(Self);
  FAutoScrollTimer.Enabled := False;
  FAutoScrollTimer.Interval := AutoScrollIntervalMilliseconds;
  FAutoScrollTimer.OnTimer := HandleAutoScrollTimer;

  FAutoScroller := TMarkdownFmxAutoScroller.Create(Self, Self);
  FAutoScroller.Enabled := DefaultAutoScroll;
end;

procedure TMarkdownEditor.ExecuteCommand(const Command: TEditorCommand);
begin
  FModel.ExecuteCommand(Command);
  RefreshAfterEdit;
end;

procedure TMarkdownEditor.InsertText(const Value: string);
begin
  FModel.Insert(Value);
  RefreshAfterEdit;
end;

procedure TMarkdownEditor.SelectAll;
begin
  FModel.SelectAll;
  RefreshAfterEdit;
end;

procedure TMarkdownEditor.SelectRange(const StartOffset, CharacterCount: Integer);
begin
  FModel.SetSelection(StartOffset, CharacterCount);
  RevealSelection;
  RefreshAfterEdit;
end;

function TMarkdownEditor.TryAdoptPreviewSelection: Boolean;
begin
  Result := False;
  if FPreview = nil then
    Exit;

  const IsPreviewCurrent = (FPreview.Text = FModel.Text);
  if not IsPreviewCurrent then
    Exit;

  var Segment: TMarkdownSegment;
  if not FPreview.TryGetSelectionSourceSegment(Segment) then
    Exit;

  FModel.SelectTextRange(Segment.StartOffset - 1, Segment.Length);
  if not FModel.HasSelection then
    Exit;

  RevealSelection;
  RefreshAfterEdit;

  Result := True;
end;

procedure TMarkdownEditor.Indent;
begin
  TMarkdownEditorActions.Indent(FModel, FIndentWidth);
  RefreshAfterEdit;
end;

procedure TMarkdownEditor.Outdent;
begin
  TMarkdownEditorActions.Outdent(FModel, FIndentWidth);
  RefreshAfterEdit;
end;

procedure TMarkdownEditor.DeleteWordLeft;
begin
  FModel.DeleteWordLeft;
  RefreshAfterEdit;
end;

function TMarkdownEditor.MergeText(const Value: string): Boolean;
begin
  FDesignSampleActive := False;

  Result := FModel.MergeText(Value);
  if not Result then
    Exit;

  RebuildRows;
  RefreshAfterEdit;
end;

procedure TMarkdownEditor.Undo;
begin
  FModel.Undo;
  RefreshAfterEdit;
end;

procedure TMarkdownEditor.Redo;
begin
  FModel.Redo;
  RefreshAfterEdit;
end;

function TMarkdownEditor.CanUndo: Boolean;
begin
  Result := FModel.CanUndo;
end;

function TMarkdownEditor.CanRedo: Boolean;
begin
  Result := FModel.CanRedo;
end;

procedure TMarkdownEditor.CopyToClipboard;
begin
  FModel.TryCopy(TMarkdownFmxClipboard.TryWriteText);
end;

procedure TMarkdownEditor.CutToClipboard;
begin
  if CutSelection then
    RefreshAfterEdit;
end;

procedure TMarkdownEditor.PasteFromClipboard;
begin
  if PasteClipboardText then
    RefreshAfterEdit;
end;

function TMarkdownEditor.CanPaste: Boolean;
begin
  Result := TMarkdownFmxClipboard.HasText;
end;

function TMarkdownEditor.GetSyntaxExtensions: TMarkdownSyntaxExtensions;
begin
  Result := FHighlighter.SyntaxExtensions;
end;

procedure TMarkdownEditor.SetSyntaxExtensions(const Value: TMarkdownSyntaxExtensions);
begin
  if Value = FHighlighter.SyntaxExtensions then
    Exit;

  FHighlighter.SyntaxExtensions := Value;
  Repaint;
end;

procedure TMarkdownEditor.SetPreview(const Value: TMarkdownViewer);
begin
  if Value = FPreview then
    Exit;

  AttachPreview(Value);
end;

procedure TMarkdownEditor.UnhookPreviewScroll;
begin
  if FPreview = nil then
    Exit;

  var Ours: TNotifyEvent := HandleInternalPreviewScroll;
  if (TMethod(FPreview.OnScroll).Code = TMethod(Ours).Code) and
     (TMethod(FPreview.OnScroll).Data = TMethod(Ours).Data) then
    FPreview.OnScroll := nil;
end;

procedure TMarkdownEditor.AttachPreview(const Viewer: TMarkdownViewer);
begin
  if FPreview <> nil then
  begin
    FPreview.RemoveFreeNotification(Self);
    UnhookPreviewScroll;
  end;

  FPreview := Viewer;
  if FPreview <> nil then
  begin
    FPreview.FreeNotification(Self);
    FPreview.OnScroll := HandleInternalPreviewScroll;
  end;

  FPreviewDirty := True;
  FlushPreview;
end;

procedure TMarkdownEditor.DetachPreview;
begin
  if FPreview <> nil then
  begin
    FPreview.RemoveFreeNotification(Self);
    UnhookPreviewScroll;
  end;

  FPreview := nil;
  FPreviewDirty := False;
  if FPreviewTimer <> nil then
    FPreviewTimer.Enabled := False;
end;

procedure TMarkdownEditor.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);

  if (Operation = TOperation.opRemove) and (AComponent = FPreview) then
  begin
    FPreview := nil;
    FPreviewDirty := False;
    if FPreviewTimer <> nil then
      FPreviewTimer.Enabled := False;
  end;
end;

procedure TMarkdownEditor.FlushPreview;
begin
  if FPreviewTimer <> nil then
    FPreviewTimer.Enabled := False;
  FPreviewDirty := False;
  if FPreview = nil then
    Exit;

  const Watch = TStopwatch.StartNew;
  const PreviousOffset = FPreview.ScrollOffset;

  FUpdatingPreview := True;
  try
    FPreview.Text := FModel.Text;
  finally
    FUpdatingPreview := False;
  end;

  RestorePreviewScroll(PreviousOffset);

  FLastPreviewUpdateMilliseconds := Watch.ElapsedMilliseconds;
end;

procedure TMarkdownEditor.RestorePreviewScroll(const PreviousOffset: Single);
begin
  // Re-rendering the preview parks it back at the top, which would yank the
  // reader away on every keystroke. Linked panes follow the editor; an unlinked
  // preview keeps the offset it had.
  if FSyncScroll then
  begin
    SyncPreviewToEditor;
    KeepCaretLineInPreview;
    Exit;
  end;

  FPreview.ScrollOffset := PreviousOffset;
end;

procedure TMarkdownEditor.HandleInternalPreviewScroll(Sender: TObject);
begin
  if (not FSyncScroll) or FSyncing or (FPreview = nil) then
    Exit;

  FSyncing := True;
  try
    const SourceLine = FPreview.ScrollOffsetToSourceLine(FPreview.ScrollOffset);
    ScrollToSourceLine(SourceLine);
    DoSyncScroll(SourceLine);
  finally
    FSyncing := False;
  end;
end;

procedure TMarkdownEditor.SyncPreviewToEditor;
begin
  if (not FSyncScroll) or FSyncing or (FPreview = nil) then
    Exit;

  FSyncing := True;
  try
    const SourceLine = FirstVisibleSourceLine;
    FPreview.ScrollOffset := FPreview.SourceLineToScrollOffset(SourceLine);
    DoSyncScroll(SourceLine);
  finally
    FSyncing := False;
  end;
end;

// A caret moved by typing, a key or a click takes the preview along when its
// line would otherwise leave it: the preview can need more room than the
// editor for the same lines, as text wraps, images take height or the two zoom
// apart. Scrolling leaves the caret alone and does not come here, so the
// preview then follows the editor's top line only.
procedure TMarkdownEditor.KeepCaretLineInPreview;
begin
  if (not FSyncScroll) or FSyncing or (FPreview = nil) then
    Exit;

  var CaretLine: Integer;
  if not TryGetVisibleCaretLine(CaretLine) then
    Exit;

  const Offset = PreviewOffsetShowingLine(CaretLine);
  const IsMoving = (not SameValue(Offset, FPreview.ScrollOffset));
  if not IsMoving then
    Exit;

  FSyncing := True;
  try
    FPreview.ScrollOffset := Offset;
  finally
    FSyncing := False;
  end;
end;

function TMarkdownEditor.PreviewOffsetShowingLine(const SourceLine: Integer): Single;
begin
  const TopLineOffset = FPreview.SourceLineToScrollOffset(FirstVisibleSourceLine);
  const LineTop = FPreview.SourceLineToScrollOffset(SourceLine);
  const LineBottom = FPreview.SourceLineToScrollOffset(SourceLine + 1);

  Result := TMarkdownPreviewScroll.OffsetShowingLine(TopLineOffset, LineTop, LineBottom, FPreview.Height);
end;

function TMarkdownEditor.TryGetVisibleCaretLine(out CaretLine: Integer): Boolean;
begin
  CaretLine := 0;
  Result := False;
  if Length(FRows) = 0 then
    Exit;

  const CaretRow = RowIndexOfOffset(FModel.CaretPosition);
  const CaretTop = CaretRow * LineHeightPx;
  const IsInSight = ((CaretTop >= FScrollOffset) and (CaretTop + LineHeightPx <= FScrollOffset + Height));
  if not IsInSight then
    Exit;

  CaretLine := FRows[CaretRow].LineIndex;
  Result := True;
end;

procedure TMarkdownEditor.DoSyncScroll(const SourceLine: Integer);
begin
  if Assigned(FOnSyncScroll) then
    FOnSyncScroll(Self, SourceLine);
end;

procedure TMarkdownEditor.PaintTo(const Bitmap: TBitmap);
begin
  Bitmap.Canvas.BeginScene;
  try
    RenderContent(Bitmap.Canvas, Bitmap.Width, Bitmap.Height, 0, False);
  finally
    Bitmap.Canvas.EndScene;
  end;
end;

function TMarkdownEditor.FirstVisibleSourceLine: Integer;
begin
  if Length(FRows) = 0 then
  begin
    Result := 0;
    Exit;
  end;

  const RowIndex = EnsureRange(Trunc(FScrollOffset / LineHeightPx), 0, High(FRows));
  Result := FRows[RowIndex].LineIndex;
end;

function TMarkdownEditor.SourceLineStartOffset(const LineIndex: Integer): Integer;
begin
  Result := FModel.OffsetOfLineStart(LineIndex);
end;

procedure TMarkdownEditor.ScrollToSourceLine(const LineIndex: Integer);
begin
  for var Index := 0 to High(FRows) do
  begin
    const IsTargetLine = FRows[Index].LineIndex = LineIndex;
    if IsTargetLine then
    begin
      SetScrollOffset(Index * LineHeightPx);
      Exit;
    end;
  end;
end;

function TMarkdownEditor.SaveEditState: IMarkdownEditorState;
begin
  Result := FModel.CaptureState;
end;

procedure TMarkdownEditor.LoadEditState(const State: IMarkdownEditorState);
begin
  FDesignSampleActive := False;
  FModel.RestoreState(State);

  FScrollOffset := 0;
  RebuildRows;
  ScrollCaretIntoView;
  RedrawContent;
  SchedulePreviewUpdate;
end;

procedure TMarkdownEditor.HighlightMatches(const Needle: string);
begin
  HighlightMatches(Needle, Default(TMarkdownFindOptions));
end;

procedure TMarkdownEditor.HighlightMatches(const Needle: string; const Options: TMarkdownFindOptions);
begin
  FMatches.SetNeedle(FModel, Needle, Options);
  RedrawContent;
end;

procedure TMarkdownEditor.ClearHighlights;
begin
  FMatches.Clear;
  RedrawContent;
end;

function TMarkdownEditor.HighlightCount: Integer;
begin
  Result := FMatches.Count;
end;

function TMarkdownEditor.FindMatchCount(const Needle: string): Integer;
begin
  Result := FModel.FindMatchCount(Needle);
end;

function TMarkdownEditor.FindMatchCount(const Needle: string; const Options: TMarkdownFindOptions): Integer;
begin
  Result := FModel.FindMatchCount(Needle, Options);
end;

function TMarkdownEditor.FindMatchIndex(const Needle: string; const Options: TMarkdownFindOptions): Integer;
begin
  Result := FModel.FindMatchIndex(Needle, Options);
end;

function TMarkdownEditor.FindNext(const Needle: string): Boolean;
begin
  Result := FindNext(Needle, Default(TMarkdownFindOptions));
end;

function TMarkdownEditor.FindNext(const Needle: string; const Options: TMarkdownFindOptions): Boolean;
begin
  if Needle = '' then
  begin
    Result := False;
    Exit;
  end;

  const StartAfter = FModel.SelectionStart + FModel.SelectionLength - 1;
  const Offset = FModel.FindNext(Needle, StartAfter, Options);
  if Offset < 0 then
  begin
    Result := False;
    Exit;
  end;

  FModel.SetSelection(Offset, Length(Needle));
  RevealSelection;

  Result := True;
end;

function TMarkdownEditor.FindPrevious(const Needle: string; const Options: TMarkdownFindOptions): Boolean;
begin
  if Needle = '' then
  begin
    Result := False;
    Exit;
  end;

  const Offset = FModel.FindPrevious(Needle, FModel.SelectionStart, Options);
  if Offset < 0 then
  begin
    Result := False;
    Exit;
  end;

  FModel.SetSelection(Offset, Length(Needle));
  RevealSelection;

  Result := True;
end;

function TMarkdownEditor.ReplaceCurrent(const Needle, Replacement: string;
  const Options: TMarkdownFindOptions): Boolean;
begin
  if Needle = '' then
  begin
    Result := False;
    Exit;
  end;

  Result := FModel.ReplaceCurrent(Needle, Replacement, Options);
  RevealSelection;
end;

function TMarkdownEditor.ReplaceAll(const Needle, Replacement: string;
  const Options: TMarkdownFindOptions): Integer;
begin
  if Needle = '' then
  begin
    Result := 0;
    Exit;
  end;

  Result := FModel.ReplaceAll(Needle, Replacement, Options);
  RevealSelection;
end;

procedure TMarkdownEditor.RevealSelection;
begin
  FModel.ExpandAt(FModel.SelectionStart);
  RebuildRows;
  ScrollCaretIntoView;
  RestartCaretBlink;
  RedrawContent;
end;

procedure TMarkdownEditor.HandleModelChange(const Sender: TObject; const Range: TEditorReplaceRange);
begin
  FMatches.Refresh(FModel);

  FCaretVisible := True;
  RebuildRows;
  ScrollCaretIntoView;
  RedrawContent;
  SchedulePreviewUpdate;

  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TMarkdownEditor.HandleCaretTimer(Sender: TObject);
begin
  if not FLifetime.IsAlive then
    Exit;

  FCaretVisible := not FCaretVisible;
  RedrawContent;
end;

procedure TMarkdownEditor.HandlePreviewTimer(Sender: TObject);
begin
  const HasWork = (FLifetime.IsAlive and FPreviewDirty);
  if not HasWork then
  begin
    FPreviewTimer.Enabled := False;
    Exit;
  end;

  // A hidden preview lets the update wait; the timer keeps checking until it
  // shows.
  const IsPreviewHidden = ((FPreview <> nil) and not FPreview.ParentedVisible);
  if IsPreviewHidden then
    Exit;

  FlushPreview;
end;

procedure TMarkdownEditor.SchedulePreviewUpdate;
begin
  if (FPreview = nil) or FUpdatingPreview then
    Exit;

  FPreviewDirty := True;
  if FPreviewTimer = nil then
  begin
    FlushPreview;
    Exit;
  end;

  FPreviewTimer.Enabled := False;
  FPreviewTimer.Interval := TMarkdownPreviewPacer.DelayAfter(FLastPreviewUpdateMilliseconds);
  FPreviewTimer.Enabled := True;
end;

procedure TMarkdownEditor.Paint;
begin
  EnsureDesignSample;

  const DrawCaret = IsFocused and FCaretVisible;
  RenderContent(Canvas, Width, Height, FScrollOffset, DrawCaret);
  DrawScrollBar;
  PaintAutoScrollOrigin;
end;

procedure TMarkdownEditor.PaintAutoScrollOrigin;
begin
  if not FAutoScroller.IsActive then
    Exit;

  const Painter: IPainter = TMarkdownFmxPainter.Create(Canvas);
  FAutoScroller.PaintOrigin(Painter, FTheme.BackgroundColor, FTheme.TextColor);
end;

procedure TMarkdownEditor.EnsureDesignSample;
begin
  if not (csDesigning in ComponentState) then
    Exit;

  if FDesignSampleActive then
    Exit;

  if FModel.Text <> '' then
    Exit;

  FDesignSampleActive := True;
  FModel.LoadText(TMarkdownDesignSample.Markdown);
  RebuildRows;
end;

procedure TMarkdownEditor.RenderContent(const Target: TCanvas; const TargetWidth, TargetHeight, ScrollY: Single;
  const DrawCaret: Boolean);
begin
  const Painter = TMarkdownFmxPainter.Create(Target);
  const PainterLifetime: IPainter = Painter;

  // Clip every draw to the control's own bounds so a partially scrolled top or
  // bottom row can never bleed above the editor (e.g. over the toolbar).
  Painter.SaveState;
  Painter.SetClip(TLayoutRectF.Create(0, 0, TargetWidth, TargetHeight));
  try

    Painter.FillRect(TLayoutRectF.Create(0, 0, TargetWidth, TargetHeight), FTheme.BackgroundColor);

    const LineHeight = LineHeightPx;
    const GutterWidth = GutterWidthPx(PainterLifetime);
    const TextLeft = GutterWidth + TextLeftPaddingDips;

    const CaretRow = RowIndexOfOffset(FModel.CaretPosition);
    const ActiveTop = CaretRow * LineHeight - ScrollY;
    Painter.FillRect(TLayoutRectF.Create(0, ActiveTop, TargetWidth, ActiveTop + LineHeight),
      FTheme.CodeBackgroundColor);

    var State := FHighlighter.InitialStateFor(FModel.Text);
    var RowIndex := 0;
    var BelowViewport := False;
    const LineCount = FModel.LineCount;
    for var LineIndex := 0 to LineCount - 1 do
    begin
      if BelowViewport then
        Break;

      const LineText = LineTextAt(LineIndex);
      const Tokenized = FHighlighter.TokenizeLine(LineText, State);

      while (RowIndex <= High(FRows)) and (FRows[RowIndex].LineIndex = LineIndex) do
      begin
        const Row = FRows[RowIndex];
        const Top = RowIndex * LineHeight - ScrollY;
        if Top > TargetHeight then
        begin
          BelowViewport := True;
          Break;
        end;

        const IsVisible = (Top + LineHeight) > 0;
        if IsVisible then
        begin
          DrawRowMatches(PainterLifetime, Row, TextLeft, Top);
          DrawRowSelection(PainterLifetime, Row, TextLeft, Top, TargetWidth);
          if FShowLineNumbers and Row.IsFirst then
            DrawGutterNumber(PainterLifetime, LineIndex, GutterWidth, Top);
          if Row.IsFirst and FModel.IsFoldHeader(LineIndex) then
            DrawFoldMarker(PainterLifetime, GutterWidth, Top, FModel.IsRegionCollapsed(LineIndex));
          DrawRowTokens(PainterLifetime, Row, LineText, Tokenized.Tokens, TextLeft, Top);
        end;

        Inc(RowIndex);
      end;

      State := Tokenized.NextState;
    end;

    if DrawCaret then
    begin
      const CaretPos = CaretPixelPos(ScrollY);
      Painter.FillRect(TLayoutRectF.Create(CaretPos.X, CaretPos.Y, CaretPos.X + CaretWidthPx,
        CaretPos.Y + LineHeight), FTheme.TextColor);
    end;

  finally
    Painter.RestoreState;
  end;
end;

procedure TMarkdownEditor.DrawRowSelection(const Painter: IPainter; const Row: TVisualRow;
  const TextLeft, Top, TargetWidth: Single);
begin
  if not FModel.HasSelection then
    Exit;

  const SelStart = FModel.SelectionStart;
  const SelEnd = SelStart + FModel.SelectionLength;

  const OutsideSelection = (SelEnd <= Row.StartOffset) or (SelStart > Row.EndOffset);
  if OutsideSelection then
    Exit;

  const RowStr = RowText(Row);
  const SegStart = Max(SelStart, Row.StartOffset) - Row.StartOffset;
  const SegEnd = Min(SelEnd, Row.EndOffset) - Row.StartOffset;

  const LeftX = TextLeft + FMeasurePainter.MeasureText(Copy(RowStr, 1, SegStart), CodeFont).Width;

  const SelectionSpansLineBreak = SelEnd > Row.EndOffset;
  var RightX: Single;
  if SelectionSpansLineBreak then
    RightX := TargetWidth
  else
    RightX := TextLeft + FMeasurePainter.MeasureText(Copy(RowStr, 1, SegEnd), CodeFont).Width;

  Painter.FillRect(TLayoutRectF.Create(LeftX, Top, Max(LeftX, RightX), Top + LineHeightPx), SelectionFillColor);
end;

procedure TMarkdownEditor.DrawRowMatches(const Painter: IPainter; const Row: TVisualRow;
  const TextLeft, Top: Single);
begin
  if not FMatches.IsActive then
    Exit;

  const RowStr = RowText(Row);

  for var Span in FMatches.SpansWithin(Row.StartOffset, Row.EndOffset) do
  begin
    const LeftX = TextLeft + FMeasurePainter.MeasureText(
      Copy(RowStr, 1, Span.StartOffset - Row.StartOffset), CodeFont).Width;
    const RightX = TextLeft + FMeasurePainter.MeasureText(
      Copy(RowStr, 1, Span.EndOffset - Row.StartOffset), CodeFont).Width;

    Painter.FillRect(TLayoutRectF.Create(LeftX, Top, Max(LeftX, RightX), Top + LineHeightPx), MatchFillColor);
  end;
end;

procedure TMarkdownEditor.DrawRowTokens(const Painter: IPainter; const Row: TVisualRow; const LineText: string;
  const Tokens: TArray<TMarkdownSourceToken>; const TextLeft, Top: Single);
begin
  const LineStart = LineStartOffset(Row.LineIndex);
  const RowStartCol = Row.StartOffset - LineStart;
  const RowEndCol = Row.EndOffset - LineStart;

  for var Token in Tokens do
  begin
    const TokenStartCol = Token.Start - 1;
    const TokenEndCol = TokenStartCol + Token.Length;
    const SegStartCol = Max(TokenStartCol, RowStartCol);
    const SegEndCol = Min(TokenEndCol, RowEndCol);

    const HasVisibleSegment = SegEndCol > SegStartCol;
    if not HasVisibleSegment then
      Continue;

    const Segment = Copy(LineText, SegStartCol + 1, SegEndCol - SegStartCol);
    const PrefixWithinRow = Copy(LineText, RowStartCol + 1, SegStartCol - RowStartCol);
    const OffsetX = Painter.MeasureText(PrefixWithinRow, CodeFont).Width;
    Painter.DrawTextRun(TLayoutPointF.Create(TextLeft + OffsetX, Top), Segment, CodeFont, TokenColor(Token.Kind));
  end;
end;

procedure TMarkdownEditor.RebuildRows;
begin
  const NotReady = (FRowModel = nil) or (FMeasurePainter = nil);
  if NotReady then
    Exit;

  FRowModel.Rebuild(WrapWidthPx);
  FRows := FRowModel.Items;
end;

function TMarkdownEditor.WrapWidthPx: Single;
begin
  const Available = Width - TextLeftPx - CaretWidthPx;
  const MinimumWidth: Single = MinimumWrapWidthDips;
  Result := Max(Available, MinimumWidth);
end;

function TMarkdownEditor.RowCount: Integer;
begin
  Result := Length(FRows);
end;

function TMarkdownEditor.RowText(const Row: TVisualRow): string;
begin
  Result := FRowModel.TextOf(Row);
end;

function TMarkdownEditor.RowIndexOfOffset(const Offset: Integer): Integer;
begin
  Result := FRowModel.IndexOfOffset(Offset);
end;

function TMarkdownEditor.OffsetAtRowX(const RowIndex: Integer; const TargetX: Single): Integer;
begin
  Result := FRowModel.OffsetAtX(RowIndex, TargetX);
end;

procedure TMarkdownEditor.DrawGutterNumber(const Painter: IPainter; const LineIndex: Integer;
  const GutterWidth, Top: Single);
begin
  const Number = IntToStr(LineIndex + 1);
  const NumberWidth = Painter.MeasureText(Number, CodeFont).Width;
  const NumberLeft = GutterWidth - FoldGutterWidthPx - GutterPaddingDips - NumberWidth;
  Painter.DrawTextRun(TLayoutPointF.Create(NumberLeft, Top), Number, CodeFont, FTheme.BlockQuoteTextColor);
end;

procedure TMarkdownEditor.DrawFoldMarker(const Painter: IPainter; const GutterWidth, Top: Single;
  const Collapsed: Boolean);
begin
  const FoldWidth = FoldGutterWidthPx;
  if FoldWidth <= 0 then
    Exit;

  const ColumnLeft = GutterWidth - FoldWidth;
  const CenterX = ColumnLeft + FoldWidth / 2;
  const CenterY = Top + LineHeightPx / 2;
  const Half = Min(FoldWidth, LineHeightPx) * 0.3;
  const Color = FTheme.BlockQuoteTextColor;

  if Half <= 0 then
    Exit;

  if Collapsed then
    Painter.FillPolygon([TLayoutPointF.Create(CenterX - Half * 0.7, CenterY - Half),
      TLayoutPointF.Create(CenterX + Half * 0.9, CenterY),
      TLayoutPointF.Create(CenterX - Half * 0.7, CenterY + Half)], Color)
  else
    Painter.FillPolygon([TLayoutPointF.Create(CenterX - Half, CenterY - Half * 0.7),
      TLayoutPointF.Create(CenterX + Half, CenterY - Half * 0.7),
      TLayoutPointF.Create(CenterX, CenterY + Half * 0.9)], Color);
end;

function TMarkdownEditor.BeginSelectionDrag(const X, Y: Single; const Offset: Integer): Boolean;
begin
  // A press inside the selection may become a drag, so the selection is left
  // untouched until the mouse either moves far enough or is released in place.
  Result := FModel.OffsetInSelection(Offset);
  if not Result then
    Exit;

  FDragPending := True;
  FDraggingSelection := False;
  FDragOriginX := X;
  FDragOriginY := Y;
  FDragOffset := Offset;
end;

procedure TMarkdownEditor.UpdateSelectionDrag(const X, Y: Single);
begin
  if FDragPending then
  begin
    const MovedFar = (Abs(X - FDragOriginX) > DragThresholdPx) or (Abs(Y - FDragOriginY) > DragThresholdPx);
    if not MovedFar then
      Exit;

    FDragPending := False;
    FDraggingSelection := True;
  end;

  UpdateAutoScroll(X, Y);
end;

function TMarkdownEditor.FinishSelectionDrag(const X, Y: Single): Boolean;
begin
  Result := FDragPending or FDraggingSelection;
  if not Result then
    Exit;

  const WasDragging = FDraggingSelection;

  FDragPending := False;
  FDraggingSelection := False;

  if WasDragging then
    FModel.MoveSelectionTo(OffsetFromPoint(X, Y))
  else
    FModel.CaretPosition := FDragOffset;

  RefreshAfterEdit;
end;

procedure TMarkdownEditor.PopupContextMenu(const X, Y: Single);
begin
  // A menu assigned by the host wins; the built-in one is the fallback.
  if PopupMenu <> nil then
    Exit;

  if FContextMenu = nil then
    FContextMenu := TPopupMenu.Create(Self);

  FContextMenu.Clear;

  for var Item in TMarkdownEditorContextMenu.Build(FModel, CanPaste, FKeyConvention) do
  begin
    var Entry := TMenuItem.Create(FContextMenu);
    Entry.Parent := FContextMenu;
    Entry.Text := Item.Caption;
    Entry.Enabled := Item.Enabled;
    Entry.ShortCut := Item.ShortCut;
    Entry.Tag := Ord(Item.Command);
    Entry.OnClick := HandleContextItemClick;
  end;

  // Without a popup component the menu has no scene to look its style up in,
  // which leaves every entry measuring zero and the menu a few pixels wide.
  FContextMenu.PopupComponent := Self;

  const Origin = LocalToAbsolute(TPointF.Create(X, Y));
  const OnScreen = Scene.LocalToScreen(Origin);
  FContextMenu.Popup(OnScreen.X, OnScreen.Y);
end;

procedure TMarkdownEditor.HandleContextItemClick(Sender: TObject);
begin
  const Command = TEditorContextCommand((Sender as TMenuItem).Tag);

  if TMarkdownEditorContextMenu.Execute(FModel, Command) then
  begin
    RefreshAfterEdit;
    Exit;
  end;

  case Command of
    TEditorContextCommand.Cut:
      CutSelection;
    TEditorContextCommand.Copy:
      CopyToClipboard;
    TEditorContextCommand.Paste:
      PasteClipboardText;
  end;

  RefreshAfterEdit;
end;

function TMarkdownEditor.HandleFoldClick(const X, Y: Single): Boolean;
begin
  Result := False;

  const FoldWidth = FoldGutterWidthPx;
  if FoldWidth <= 0 then
    Exit;

  const GutterWidth = GutterWidthPx(FMeasurePainterLifetime);
  if (X < GutterWidth - FoldWidth) or (X >= GutterWidth) then
    Exit;

  const RowIndex = Trunc((Y + FScrollOffset) / LineHeightPx);
  if (RowIndex < 0) or (RowIndex > High(FRows)) then
    Exit;

  const Row = FRows[RowIndex];
  if not (Row.IsFirst and FModel.IsFoldHeader(Row.LineIndex)) then
    Exit;

  FModel.ToggleFold(Row.LineIndex);
  RebuildRows;
  ScrollCaretIntoView;
  RedrawContent;
  Result := True;
end;

function TMarkdownEditor.TokenColor(const Kind: TMarkdownSourceTokenKind): TLayoutColor;
begin
  case Kind of
    TMarkdownSourceTokenKind.HeadingMarker,
    TMarkdownSourceTokenKind.EmphasisDelimiter,
    TMarkdownSourceTokenKind.CodeSpanDelimiter,
    TMarkdownSourceTokenKind.BlockQuoteMarker,
    TMarkdownSourceTokenKind.ListMarker,
    TMarkdownSourceTokenKind.LinkBracket,
    TMarkdownSourceTokenKind.MathDelimiter,
    TMarkdownSourceTokenKind.FrontMatterFence,
    TMarkdownSourceTokenKind.FrontMatterKey:
      Result := FTheme.BlockQuoteTextColor;
    TMarkdownSourceTokenKind.CodeSpanText,
    TMarkdownSourceTokenKind.FenceLine,
    TMarkdownSourceTokenKind.FenceContent,
    TMarkdownSourceTokenKind.MathText:
      Result := FTheme.CodeTextColor;
    TMarkdownSourceTokenKind.LinkText,
    TMarkdownSourceTokenKind.LinkUrl:
      Result := FTheme.LinkColor;
  else
    Result := FTheme.TextColor;
  end;
end;

function TMarkdownEditor.GutterWidthPx(const Painter: IPainter): Single;
begin
  Result := FoldGutterWidthPx;

  if not FShowLineNumbers then
    Exit;

  const Digits = Length(IntToStr(Max(1, FModel.LineCount)));
  const Sample = StringOfChar('0', Digits);
  Result := Result + Painter.MeasureText(Sample, CodeFont).Width + 2 * GutterPaddingDips;
end;

function TMarkdownEditor.FoldGutterWidthPx: Single;
begin
  if FModel.HasFoldRegions then
    Result := FoldMarkerWidthDips
  else
    Result := 0;
end;

procedure TMarkdownEditor.SetZoom(const Value: Integer);
begin
  FPendingZoom := TMarkdownZoom.Clamp(Value);
  ApplyZoomNow;
end;

procedure TMarkdownEditor.ZoomIn;
begin
  StepZoom(TMarkdownZoom.StepIn(FPendingZoom));
end;

procedure TMarkdownEditor.ZoomOut;
begin
  StepZoom(TMarkdownZoom.StepOut(FPendingZoom));
end;

procedure TMarkdownEditor.ResetZoom;
begin
  StepZoom(TMarkdownZoom.DefaultPercent);
end;

// A long text waits until the wheel rests, so turning it several notches
// wraps the text once. Without a timer service every step wraps.
procedure TMarkdownEditor.StepZoom(const Percent: Integer);
begin
  FPendingZoom := TMarkdownZoom.Clamp(Percent);

  const RewrapsNow = ((FZoomTimer = nil) or
                      FZoomPacer.TryReflowNow(TThread.GetTickCount64, FLastWrapMilliseconds));
  if RewrapsNow then
  begin
    ApplyZoomNow;
    Exit;
  end;

  FZoomTimer.Enabled := False;
  FZoomTimer.Enabled := True;
end;

procedure TMarkdownEditor.ApplyZoomNow;
begin
  if FZoomTimer <> nil then
    FZoomTimer.Enabled := False;

  const IsChange = (FZoom <> FPendingZoom);
  if not IsChange then
    Exit;

  const TopLine = FirstVisibleSourceLine;
  FZoom := FPendingZoom;
  RebuildRows;
  RedrawContent;
  ScrollToSourceLine(TopLine);

  if Assigned(FOnZoomChange) then
    FOnZoomChange(Self);
end;

procedure TMarkdownEditor.HandleZoomTimer(Sender: TObject);
begin
  if FZoomPacer.TryFlush(TThread.GetTickCount64, False) then
    ApplyZoomNow;
end;

function TMarkdownEditor.CodeFont: TMarkdownFontStyle;
begin
  Result := FTheme.CodeFont;
  Result.Size := Result.Size * FZoom / TMarkdownZoom.DefaultPercent;
end;

function TMarkdownEditor.LineHeightPx: Single;
begin
  Result := FMeasurePainter.LineHeight(CodeFont);
  if Result < 1 then
    Result := 1;
end;

function TMarkdownEditor.VisibleLineCount: Integer;
begin
  Result := Max(1, Trunc(Height / LineHeightPx));
end;

function TMarkdownEditor.TextLeftPx: Single;
begin
  Result := GutterWidthPx(FMeasurePainterLifetime) + TextLeftPaddingDips;
end;

function TMarkdownEditor.CaretWidthPx: Single;
begin
  Result := CaretWidthDips;
end;

function TMarkdownEditor.LineTextAt(const LineIndex: Integer): string;
begin
  Result := FRowModel.LineTextAt(LineIndex);
end;

function TMarkdownEditor.LineStartOffset(const LineIndex: Integer): Integer;
begin
  Result := FRowModel.LineStartOffset(LineIndex);
end;

function TMarkdownEditor.OffsetFromPoint(const X, Y: Single): Integer;
begin
  if Length(FRows) = 0 then
  begin
    Result := 0;
    Exit;
  end;

  const RowIndex = EnsureRange(Trunc((Y + FScrollOffset) / LineHeightPx), 0, High(FRows));
  const LocalX = X - TextLeftPx;
  Result := OffsetAtRowX(RowIndex, Max(0, LocalX));
end;

function TMarkdownEditor.CurrentAnchor: Integer;
begin
  if FModel.CaretPosition = FModel.SelectionStart then
    Result := FModel.SelectionStart + FModel.SelectionLength
  else
    Result := FModel.SelectionStart;
end;

function TMarkdownEditor.CaretPixelPos(const ScrollY: Single): TLayoutPointF;
begin
  const Caret = FModel.CaretPosition;
  if Length(FRows) = 0 then
  begin
    Result := TLayoutPointF.Create(TextLeftPx, -ScrollY);
    Exit;
  end;

  const RowIndex = RowIndexOfOffset(Caret);
  const Row = FRows[RowIndex];
  const Prefix = Copy(FModel.Text, Row.StartOffset + 1, Caret - Row.StartOffset);
  const OffsetX = FMeasurePainter.MeasureText(Prefix, CodeFont).Width;
  Result := TLayoutPointF.Create(TextLeftPx + OffsetX, RowIndex * LineHeightPx - ScrollY);
end;

function TMarkdownEditor.ContentHeightPx: Single;
begin
  Result := RowCount * LineHeightPx;
end;

function TMarkdownEditor.MaxScrollOffset: Single;
begin
  Result := Max(0, ContentHeightPx - Height);
end;

procedure TMarkdownEditor.SetScrollOffset(const Value: Single);
begin
  const Clamped = EnsureRange(Value, 0, MaxScrollOffset);
  if SameValue(Clamped, FScrollOffset) then
    Exit;

  FScrollOffset := Clamped;
  RedrawContent;

  if Assigned(FOnScroll) then
    FOnScroll(Self);

  SyncPreviewToEditor;
end;

function TMarkdownEditor.TryBeginScrollBarDrag(const X, Y: Single): Boolean;
begin
  if not TMarkdownScrollBarGeometry.IsVisible(Height, ContentHeightPx) then
  begin
    Result := False;
    Exit;
  end;

  if not TMarkdownScrollBarGeometry.IsOnLane(Width, X) then
  begin
    Result := False;
    Exit;
  end;

  const Thumb = TMarkdownScrollBarGeometry.ThumbRect(Width, Height, ContentHeightPx, FScrollOffset);
  const IsOnThumb = (Y >= Thumb.Top) and (Y <= Thumb.Bottom);
  if IsOnThumb then
    FScrollBarGrabDelta := Y - Thumb.Top
  else
    FScrollBarGrabDelta := Thumb.Height / 2;

  FDraggingScrollBar := True;
  DragScrollBarTo(Y);
  Result := True;
end;

procedure TMarkdownEditor.DragScrollBarTo(const Y: Single);
begin
  const Offset = TMarkdownScrollBarGeometry.OffsetForThumbTop(Height, ContentHeightPx, Y - FScrollBarGrabDelta);
  SetScrollOffset(Offset);
end;

procedure TMarkdownEditor.DrawScrollBar;
begin
  if not TMarkdownScrollBarGeometry.IsVisible(Height, ContentHeightPx) then
    Exit;

  const Painter = TMarkdownFmxPainter.Create(Canvas);
  const PainterLifetime: IPainter = Painter;
  const Thumb = TMarkdownScrollBarGeometry.ThumbRect(Width, Height, ContentHeightPx, FScrollOffset);
  PainterLifetime.FillRect(Thumb, TMarkdownScrollBarGeometry.ThumbColor);
end;

procedure TMarkdownEditor.ScrollCaretIntoView;
begin
  const RowIndex = RowIndexOfOffset(FModel.CaretPosition);
  const Top = RowIndex * LineHeightPx;
  const Bottom = Top + LineHeightPx;

  var NewOffset := FScrollOffset;
  if Top < NewOffset then
    NewOffset := Top
  else if Bottom > NewOffset + Height then
    NewOffset := Bottom - Height;

  SetScrollOffset(NewOffset);
  KeepCaretLineInPreview;
end;

procedure TMarkdownEditor.RedrawContent;
begin
  if Scene <> nil then
    Repaint;
end;

procedure TMarkdownEditor.RefreshAfterEdit;
begin
  ScrollCaretIntoView;
  RestartCaretBlink;
  RedrawContent;
end;

// Only cuts what got onto the clipboard, so a busy clipboard cannot swallow text.
function TMarkdownEditor.CutSelection: Boolean;
begin
  Result := FModel.TryCut(TMarkdownFmxClipboard.TryWriteText);
end;

function TMarkdownEditor.PasteClipboardText: Boolean;
begin
  var Pasted: string;
  Result := TMarkdownFmxClipboard.TryReadText(Pasted);
  if Result then
    FModel.Paste(Pasted);
end;

procedure TMarkdownEditor.RestartCaretBlink;
begin
  FCaretVisible := True;
  if (FCaretTimer <> nil) and IsFocused then
  begin
    FCaretTimer.Enabled := False;
    FCaretTimer.Enabled := True;
  end;
end;

procedure TMarkdownEditor.MoveVertical(const RowDelta: Integer; const Extend: Boolean);
begin
  if Length(FRows) = 0 then
    Exit;

  const Caret = FModel.CaretPosition;
  const RowIndex = RowIndexOfOffset(Caret);
  const Row = FRows[RowIndex];
  const Prefix = Copy(FModel.Text, Row.StartOffset + 1, Caret - Row.StartOffset);
  const TargetX = FMeasurePainter.MeasureText(Prefix, CodeFont).Width;
  const TargetRow = EnsureRange(RowIndex + RowDelta, 0, High(FRows));
  SetCaretTo(OffsetAtRowX(TargetRow, TargetX), Extend);
end;

procedure TMarkdownEditor.SetCaretTo(const Offset: Integer; const Extend: Boolean);
begin
  if Extend then
  begin
    const Anchor = CurrentAnchor;
    FModel.SetSelection(Anchor, Offset - Anchor);
  end
  else
    FModel.CaretPosition := Offset;
end;

// Cmd+Delete on macOS takes everything left of the caret on its line on screen.
// At the start of that line it joins the line above, as Delete alone does.
procedure TMarkdownEditor.DeleteToLineStart;
begin
  const Caret = FModel.CaretPosition;
  const RowIndex = RowIndexOfOffset(Caret);
  const LineStart = FRows[RowIndex].StartOffset;
  const HasTextBeforeCaret = ((not FModel.HasSelection) and (LineStart < Caret));
  if HasTextBeforeCaret then
    FModel.SetSelection(LineStart, Caret - LineStart);

  FModel.DeleteBackward;
end;

procedure TMarkdownEditor.Resize;
begin
  inherited Resize;

  ApplyWrapWidth;
  RedrawContent;
end;

// Wrapping a long document again at every pixel of a splitter drag lags
// behind the mouse, so a slow rewrap waits until the width settles. Without
// a timer to finish it later, the width always applies at once.
procedure TMarkdownEditor.ApplyWrapWidth;
begin
  const NotReady = (FRowModel = nil) or (FMeasurePainter = nil);
  if NotReady then
    Exit;

  const IsNewWidth = not SameValue(WrapWidthPx, FAppliedWrapWidth);
  const RewrapsNow = ((not IsNewWidth) or (FWrapTimer = nil) or FWrapPacer.TryReflowNow(TThread.GetTickCount64, FLastWrapMilliseconds));
  if RewrapsNow then
  begin
    ApplyWrapWidthNow;
    Exit;
  end;

  FWrapTimer.Enabled := False;
  FWrapTimer.Enabled := True;
end;

procedure TMarkdownEditor.ApplyWrapWidthNow;
begin
  if FWrapTimer <> nil then
    FWrapTimer.Enabled := False;

  const Watch = TStopwatch.StartNew;
  FAppliedWrapWidth := WrapWidthPx;
  RebuildRows;
  FLastWrapMilliseconds := Watch.ElapsedMilliseconds;
end;

procedure TMarkdownEditor.HandleWrapTimer(Sender: TObject);
begin
  if not FWrapPacer.TryFlush(TThread.GetTickCount64, TMarkdownPointer.IsPrimaryButtonDown) then
    Exit;

  ApplyWrapWidthNow;
  RedrawContent;
end;

procedure TMarkdownEditor.DoEnter;
begin
  inherited DoEnter;

  FCaretVisible := True;
  if FCaretTimer <> nil then
    FCaretTimer.Enabled := True;
  RedrawContent;
end;

procedure TMarkdownEditor.DoExit;
begin
  FAutoScroller.Stop;

  inherited DoExit;

  if FCaretTimer <> nil then
    FCaretTimer.Enabled := False;
  FCaretVisible := False;
  RedrawContent;
end;

function TMarkdownEditor.GetAutoScroll: Boolean;
begin
  Result := FAutoScroller.Enabled;
end;

function TMarkdownEditor.GetIsAutoScrolling: Boolean;
begin
  Result := FAutoScroller.IsActive;
end;

procedure TMarkdownEditor.SetAutoScroll(const Value: Boolean);
begin
  FAutoScroller.Enabled := Value;
end;

function TMarkdownEditor.CanAutoScroll: Boolean;
begin
  Result := (MaxScrollOffset > 0);
end;

procedure TMarkdownEditor.AutoScrollBy(const Delta: Single);
begin
  SetScrollOffset(FScrollOffset + Delta);
end;

procedure TMarkdownEditor.AutoScrollChanged;
begin
  RedrawContent;

  if Assigned(FOnAutoScrollChange) then
    FOnAutoScrollChange(Self);
end;

procedure TMarkdownEditor.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited MouseDown(Button, Shift, X, Y);

  FClickGesture.PressElsewhere;
  if FAutoScroller.TryHandlePress(Button, X, Y) then
    Exit;

  if Button = TMouseButton.mbRight then
  begin
    if CanFocus and (Scene <> nil) then
      SetFocus;

    const RightOffset = OffsetFromPoint(X, Y);
    if not FModel.OffsetInSelection(RightOffset) then
    begin
      FModel.CaretPosition := RightOffset;
      RestartCaretBlink;
      RedrawContent;
    end;

    PopupContextMenu(X, Y);
    Exit;
  end;

  if Button <> TMouseButton.mbLeft then
    Exit;

  if CanFocus and (Scene <> nil) then
    SetFocus;

  if TryBeginScrollBarDrag(X, Y) then
    Exit;

  FModel.BreakUndoCoalescing;

  if HandleFoldClick(X, Y) then
    Exit;

  const Offset = OffsetFromPoint(X, Y);

  if BeginSelectionDrag(X, Y, Offset) then
  begin
    FClickGesture.PressInText(X, Y, TMarkdownClickCounter.SingleClick);
    Exit;
  end;

  if ssShift in Shift then
  begin
    const Anchor = CurrentAnchor;
    FModel.SetSelection(Anchor, Offset - Anchor);
    FSelectionAnchor := Anchor;
    FSelecting := True;
    FClickCount := 1;
    FLastClickTicks := TThread.GetTickCount;
    FLastClickX := X;
    FLastClickY := Y;
    FClickGesture.PressInText(X, Y, TMarkdownClickCounter.SingleClick);
    RestartCaretBlink;
    RedrawContent;
    Exit;
  end;

  const Ticks = TThread.GetTickCount;
  FClickCount := ClickCountAt(X, Y, Shift, Ticks);
  RecordClick(X, Y, Ticks);
  FClickGesture.PressInText(X, Y, FClickCount);

  case FClickCount of
    2:
      begin
        FModel.SelectWordAt(Offset);
        FSelecting := False;
      end;
    3:
      begin
        FModel.SelectLineAt(Offset);
        FSelecting := False;
      end;
  else
    begin
      FModel.CaretPosition := Offset;
      FSelectionAnchor := Offset;
      FSelecting := True;
    end;
  end;

  RestartCaretBlink;
  RedrawContent;
end;

procedure TMarkdownEditor.MouseMove(Shift: TShiftState; X, Y: Single);
begin
  inherited MouseMove(Shift, X, Y);

  if FAutoScroller.IsActive then
  begin
    FAutoScroller.HandleMove(X, Y);
    Exit;
  end;

  if FDraggingScrollBar then
  begin
    DragScrollBarTo(Y);
    Exit;
  end;

  if FDragPending or FDraggingSelection then
  begin
    UpdateSelectionDrag(X, Y);
    Exit;
  end;

  if not FSelecting then
    Exit;

  UpdateSelectionToPoint(X, Y);
  UpdateAutoScroll(X, Y);
end;

procedure TMarkdownEditor.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited MouseUp(Button, Shift, X, Y);

  if Button = TMouseButton.mbMiddle then
  begin
    FAutoScroller.HandleMiddleUp;
    Exit;
  end;

  if Button <> TMouseButton.mbLeft then
    Exit;

  const ClickKind = FClickGesture.Release(X, Y, DragThresholdPx);

  if FDraggingScrollBar then
    FDraggingScrollBar := False
  else if not FinishSelectionDrag(X, Y) then
  begin
    FSelecting := False;
    if FAutoScrollTimer <> nil then
      FAutoScrollTimer.Enabled := False;
  end;

  KeepCaretLineInPreview;
  RaiseClick(ClickKind);
end;

// Raised last, once the press is fully handled, so a handler may open a modal
// window or free the form. The form calls MouseClick before MouseUp, so that
// is too early.
procedure TMarkdownEditor.RaiseClick(const Kind: TMarkdownClickKind);
begin
  case Kind of
    TMarkdownClickKind.None        : ;
    TMarkdownClickKind.Click       : Click;
    TMarkdownClickKind.DoubleClick : inherited DblClick;
  else
    raise ENotSupportedException.CreateFmt('Unhandled click kind: %d', [Ord(Kind)]);
  end;
end;

// The release decides in MouseUp whether the press was a click; see RaiseClick.
procedure TMarkdownEditor.MouseClick(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
end;

// The base control raises the double click on the second press; RaiseClick
// raises it on release instead.
procedure TMarkdownEditor.DblClick;
begin
end;

function TMarkdownEditor.ClickCountAt(const X, Y: Single; const Shift: TShiftState; const Ticks: Cardinal): Integer;
begin
  const WithinTime = (Ticks - FLastClickTicks) <= DoubleClickWindowMilliseconds;
  const WithinDistance = (Abs(X - FLastClickX) <= DoubleClickSlopDips) and
    (Abs(Y - FLastClickY) <= DoubleClickSlopDips);

  const IsRepeat = ((ssDouble in Shift) or (WithinTime and WithinDistance)) and
    (FClickCount >= 1) and (FClickCount < 3);
  if IsRepeat then
    Result := FClickCount + 1
  else
    Result := 1;
end;

procedure TMarkdownEditor.RecordClick(const X, Y: Single; const Ticks: Cardinal);
begin
  FLastClickTicks := Ticks;
  FLastClickX := X;
  FLastClickY := Y;
end;

procedure TMarkdownEditor.UpdateSelectionToPoint(const X, Y: Single);
begin
  const Offset = OffsetFromPoint(X, Y);
  FModel.SetSelection(FSelectionAnchor, Offset - FSelectionAnchor);
  RedrawContent;
end;

procedure TMarkdownEditor.UpdateAutoScroll(const X, Y: Single);
begin
  if FAutoScrollTimer = nil then
    Exit;

  const Outside = (Y < 0) or (Y > Height);
  const ShouldScroll = Outside and FSelecting and (Scene <> nil);

  if ShouldScroll then
  begin
    FDragX := X;
    FDragY := Y;
  end;

  FAutoScrollTimer.Enabled := ShouldScroll;
end;

procedure TMarkdownEditor.HandleAutoScrollTimer(Sender: TObject);
begin
  if not FLifetime.IsAlive then
    Exit;

  if not (FSelecting and (Scene <> nil)) then
  begin
    FAutoScrollTimer.Enabled := False;
    Exit;
  end;

  if FDragY < 0 then
    SetScrollOffset(FScrollOffset - LineHeightPx)
  else
    SetScrollOffset(FScrollOffset + LineHeightPx);

  UpdateSelectionToPoint(FDragX, FDragY);
end;

procedure TMarkdownEditor.MouseWheel(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Handled := True;
    Exit;
  end;

  // macOS keeps Ctrl+scroll for its own screen zoom, so Cmd zooms there.
  if TMarkdownKeyConvention.IsCommandHeld(Shift) then
  begin
    if WheelDelta > 0 then
      ZoomIn
    else
      ZoomOut;

    Handled := True;
    Exit;
  end;

  inherited MouseWheel(Shift, WheelDelta, Handled);
  if Handled then
    Exit;

  const Notches = WheelDelta / MouseWheelDeltaPerNotch;
  SetScrollOffset(FScrollOffset - (Notches * WheelLinesPerNotch * LineHeightPx));
  Handled := True;
end;

procedure TMarkdownEditor.KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Key := 0;
    KeyChar := #0;
    Exit;
  end;

  inherited KeyDown(Key, KeyChar, Shift);

  if HandleKey(Key, Shift) then
  begin
    Key := 0;
    KeyChar := #0;
    Exit;
  end;

  const IsPrintable = (KeyChar >= ' ') and (KeyChar <> DeleteChar);
  if IsPrintable then
  begin
    FModel.Insert(KeyChar);
    KeyChar := #0;
  end;
end;

// The form offers F-keys and Ctrl or Alt combinations here before its menus
// and action lists, so the key that ends autoscroll reaches none of them.
procedure TMarkdownEditor.DialogKey(var Key: Word; Shift: TShiftState);
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Key := 0;
    Exit;
  end;

  inherited DialogKey(Key, Shift);
end;

function TMarkdownEditor.HandleKey(const Key: Word; const Shift: TShiftState): Boolean;
begin
  Result := ApplyKeyStroke(TMarkdownEditorKeymap.Resolve(Key, Shift, FKeyConvention));

  if Result then
    RefreshAfterEdit;
end;

function TMarkdownEditor.ApplyKeyStroke(const Stroke: TEditorKeyStroke): Boolean;
begin
  if TMarkdownEditorKeyDispatch.Apply(FModel, Stroke, FIndentWidth) then
  begin
    Result := True;
    Exit;
  end;

  // What is left needs the wrapped layout on screen or the host clipboard.
  const Extend = Stroke.Extend;
  const Caret = FModel.CaretPosition;
  Result := True;

  case Stroke.Action of
    TEditorKeyAction.MoveUp:
      begin
        FModel.BreakUndoCoalescing;
        MoveVertical(-1, Extend);
      end;
    TEditorKeyAction.MoveDown:
      begin
        FModel.BreakUndoCoalescing;
        MoveVertical(1, Extend);
      end;
    TEditorKeyAction.MovePageUp:
      begin
        FModel.BreakUndoCoalescing;
        MoveVertical(-VisibleLineCount, Extend);
      end;
    TEditorKeyAction.MovePageDown:
      begin
        FModel.BreakUndoCoalescing;
        MoveVertical(VisibleLineCount, Extend);
      end;
    TEditorKeyAction.MoveLineStart:
      begin
        FModel.BreakUndoCoalescing;
        SetCaretTo(FRows[RowIndexOfOffset(Caret)].StartOffset, Extend);
      end;
    TEditorKeyAction.MoveLineEnd:
      begin
        FModel.BreakUndoCoalescing;
        SetCaretTo(FRows[RowIndexOfOffset(Caret)].EndOffset, Extend);
      end;
    TEditorKeyAction.DeleteToLineStart:
      DeleteToLineStart;
    TEditorKeyAction.Copy:
      CopyToClipboard;
    TEditorKeyAction.Cut:
      CutSelection;
    TEditorKeyAction.Paste:
      PasteClipboardText;
    TEditorKeyAction.ZoomIn:
      ZoomIn;
    TEditorKeyAction.ZoomOut:
      ZoomOut;
    TEditorKeyAction.ResetZoom:
      ResetZoom;
  else
    Result := False;
  end;
end;

function TMarkdownEditor.GetText: string;
begin
  Result := FModel.Text;
end;

procedure TMarkdownEditor.SetText(const Value: string);
begin
  FDesignSampleActive := False;
  FModel.LoadText(Value);
  FScrollOffset := 0;
  RebuildRows;
  ScrollCaretIntoView;
  RedrawContent;
  SchedulePreviewUpdate;
end;

function TMarkdownEditor.IsTextStored: Boolean;
begin
  Result := not FDesignSampleActive;
end;

procedure TMarkdownEditor.SetThemePreset(const Value: TMarkdownThemePreset);
begin
  FThemePreset := Value;

  if FOwnsTheme then
    FTheme.Free;

  FTheme := TMarkdownTheme.CreatePreset(Value);
  FOwnsTheme := True;
  RebuildRows;
  RedrawContent;
end;

function TMarkdownEditor.GetCaretPosition: Integer;
begin
  Result := FModel.CaretPosition;
end;

procedure TMarkdownEditor.SetCaretPosition(const Value: Integer);
begin
  FModel.CaretPosition := Value;
  ScrollCaretIntoView;
  RestartCaretBlink;
  RedrawContent;
end;

function TMarkdownEditor.GetSelectedText: string;
begin
  Result := FModel.SelectedText;
end;

procedure TMarkdownEditor.SetTheme(const Value: TMarkdownTheme);
begin
  const IsUnchanged = (Value = nil) or (Value = FTheme);
  if IsUnchanged then
    Exit;

  if FOwnsTheme then
    FTheme.Free;

  FTheme := Value;
  FOwnsTheme := False;
  RebuildRows;
  RedrawContent;
end;

procedure TMarkdownEditor.SetShowLineNumbers(const Value: Boolean);
begin
  if Value = FShowLineNumbers then
    Exit;

  FShowLineNumbers := Value;
  RebuildRows;
  RedrawContent;
end;

end.

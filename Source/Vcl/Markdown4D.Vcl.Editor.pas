unit Markdown4D.Vcl.Editor;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

// C++Builder: inside Markdown4d::Vcl the generated header would look up Vcl::
// in this namespace, so it gets an alias for each VCL namespace it names.
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Controls = ::Vcl::Controls; } }'*)
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Extctrls = ::Vcl::Extctrls; } }'*)
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Graphics = ::Vcl::Graphics; } }'*)
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Menus = ::Vcl::Menus; } }'*)

// C++Builder: the IDE cuts a package name at its first dot and so never adds
// these libraries to a C++ project, and a new project links no vclimg. The
// generated header names them itself.
{$HPPEMIT '#ifdef USEPACKAGES'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.bpi"'}
{$HPPEMIT '  #pragma link "Markdown4D.Vcl.bpi"'}
{$HPPEMIT '#elif defined(_WIN64) && (__clang_major__ < 15)'}
{$HPPEMIT '  #pragma link "vclimg.a"'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.a"'}
{$HPPEMIT '  #pragma link "Markdown4D.Vcl.a"'}
{$HPPEMIT '#else'}
{$HPPEMIT '  #pragma link "vclimg.lib"'}
{$HPPEMIT '  #pragma link "Markdown4D.Core.lib"'}
{$HPPEMIT '  #pragma link "Markdown4D.Vcl.lib"'}
{$HPPEMIT '#endif'}

{$SCOPEDENUMS ON}

interface

uses
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Vcl.Menus,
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
  Markdown4D.Layout.Pointer,
  Markdown4D.AutoScroll,
  Markdown4D.Vcl.AutoScroll,
  Markdown4D.Vcl.DirectWriteText,
  Markdown4D.Vcl.Painter,
  Markdown4D.Vcl.ScrollBar,
  Markdown4D.Vcl.Viewer;

type
  // Fired whenever either pane scrolls while a preview is linked, reporting the
  // source line now at the top. Hosts use it to keep an outline/ToC in sync.
  TMarkdownSyncScrollEvent = procedure(Sender: TObject; const SourceLine: Integer) of object;

  TMarkdownEditor = class(TCustomControl, IMarkdownAutoScrollTarget)
  private
    const
      DefaultControlWidth = 400;
      DefaultControlHeight = 300;
      SelectionFillColor = TLayoutColor($402F81F7);
      MatchFillColor = TLayoutColor($55E3B341);
      MinimumWrapWidthDips = 48;
      FoldMarkerWidthDips = 14;
      DeleteChar = #127;
      DefaultIndentWidth = 2;
      DragThresholdPx = 4;
      MenuSeparatorCaption = '-';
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
      FMeasurePainter: TMarkdownVclPainter;
      FMeasurePainterLifetime: IPainter;
      FBuffer: TBitmap;
      FScrollOffset: Integer;
      FVerticalScrollBar: TMarkdownVerticalScrollBar;
      FIndentWidth: Integer;
      FShowLineNumbers: Boolean;
      FTextRendering: TMarkdownTextRendering;
      FDirectWriteText: TMarkdownDirectWriteText;
      FSelecting: Boolean;
      FSelectionAnchor: Integer;
      FDragPending: Boolean;
      FDraggingSelection: Boolean;
      FDragOrigin: TPoint;
      FDragOffset: Integer;
      FContextMenu: TPopupMenu;
      FClickCount: Integer;
      FClickGesture: TMarkdownClickGesture;
      FLastClickTicks: Cardinal;
      FLastClickPos: TPoint;
      FDragPoint: TPoint;
      FAutoScrollTimer: TTimer;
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
      FAppliedWrapWidth: Integer;
      FPreviewDirty: Boolean;
      FUpdatingPreview: Boolean;
      FSyncScroll: Boolean;
      FAutoScroller: TMarkdownVclAutoScroller;
      FAutoScrollRemainder: Single;
      FSyncing: Boolean;
      FRowModel: TMarkdownEditorRows;
      FRows: TArray<TVisualRow>;
      FOnChange: TNotifyEvent;
      FOnScroll: TNotifyEvent;
      FOnAutoScrollChange: TNotifyEvent;
      FOnZoomChange: TNotifyEvent;
      FOnSyncScroll: TMarkdownSyncScrollEvent;
    class constructor Create;
    class destructor Destroy;
    procedure HandleModelChange(const Sender: TObject; const Range: TEditorReplaceRange);
    procedure HandlePreviewTimer(Sender: TObject);
    class function HasPendingKeystrokes: Boolean; static;
    procedure HandleAutoScrollTimer(Sender: TObject);
    function RegisterClick(const X, Y: Integer): Integer;
    procedure UpdateSelectionToPoint(const X, Y: Integer);
    procedure UpdateAutoScroll(const X, Y: Integer);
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
    procedure RenderContent(const TargetCanvas: TCanvas; const TargetWidth, TargetHeight, PixelsPerInch,
      ScrollY: Integer);
    procedure RebuildRows;
    procedure ApplyWrapWidth;
    procedure ApplyWrapWidthNow;
    procedure HandleWrapTimer(Sender: TObject);
    function WrapWidthPx: Integer;
    function RowCount: Integer;
    function RowIndexOfOffset(const Offset: Integer): Integer;
    function OffsetAtRowX(const RowIndex, TargetX: Integer): Integer;
    function RowText(const Row: TVisualRow): string;
    procedure DrawRowSelection(const Painter: IPainter; const Row: TVisualRow;
      const TextLeft, Top, TargetWidth: Integer);
    procedure DrawRowMatches(const Painter: IPainter; const Row: TVisualRow; const TextLeft, Top: Integer);
    procedure DrawRowTokens(const Painter: IPainter; const Row: TVisualRow; const LineText: string;
      const Tokens: TArray<TMarkdownSourceToken>; const TextLeft, Top: Integer);
    procedure DrawGutterNumber(const Painter: IPainter; const LineIndex, GutterWidth, Top: Integer);
    procedure DrawFoldMarker(const Painter: IPainter; const GutterWidth, Top: Integer; const Collapsed: Boolean);
    function HandleFoldClick(const X, Y: Integer): Boolean;
    function BeginSelectionDrag(const X, Y, Offset: Integer): Boolean;
    procedure UpdateSelectionDrag(const X, Y: Integer);
    function FinishSelectionDrag(const X, Y: Integer): Boolean;
    procedure RaiseClick(const Kind: TMarkdownClickKind);
    procedure ShowContextMenu(const X, Y: Integer);
    procedure HandleContextItemClick(Sender: TObject);
    function TokenColor(const Kind: TMarkdownSourceTokenKind): TLayoutColor;
    function GutterWidthPx(const Painter: IPainter; const PixelsPerInch: Integer): Integer;
    function FoldGutterWidthPx(const PixelsPerInch: Integer): Integer;
    function CodeFont: TMarkdownFontStyle;
    procedure SetZoom(const Value: Integer);
    procedure StepZoom(const Percent: Integer);
    procedure ApplyZoomNow;
    procedure HandleZoomTimer(Sender: TObject);
    function LineHeightPx: Integer;
    function VisibleLineCount: Integer;
    function TextLeftPx: Integer;
    function CaretWidthPx: Integer;
    function ContentPixelsPerInch: Integer;
    function LineTextAt(const LineIndex: Integer): string;
    function LineStartOffset(const LineIndex: Integer): Integer;
    function OffsetFromPoint(const X, Y: Integer): Integer;
    function CurrentAnchor: Integer;
    function ContentHeightPx: Integer;
    function MaxScrollOffset: Integer;
    procedure SetScrollOffset(const Value: Integer);
    procedure ScrollCaretIntoView;
    procedure RevealSelection;
    procedure UpdateScrollBar;
    procedure ShowScrollBarForLongText;
    procedure UpdateCaret;
    function CaretPixelPos: TPoint;
    procedure RecreateCaret;
    procedure RefreshAfterEdit;
    function CutSelection: Boolean;
    function PasteClipboardText: Boolean;
    procedure MoveVertical(const RowDelta: Integer; const Extend: Boolean);
    procedure SetCaretTo(const Offset: Integer; const Extend: Boolean);
    procedure EnsureBufferSize;
    procedure RecomputeMetrics;
    function GetText: string;
    procedure SetText(const Value: string);
    function IsTextStored: Boolean;
    procedure SetThemePreset(const Value: TMarkdownThemePreset);
    procedure EnsureDesignSample;
    function GetCaretPosition: Integer;
    procedure SetCaretPosition(const Value: Integer);
    function GetSelectedText: string;
    procedure SetTheme(const Value: TMarkdownTheme);
    procedure ApplyScrollBarTheme;
    procedure SetShowLineNumbers(const Value: Boolean);
    procedure SetTextRendering(const Value: TMarkdownTextRendering);
    procedure WMVScroll(var Message: TWMVScroll); message WM_VSCROLL;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure WMSetFocus(var Message: TWMSetFocus); message WM_SETFOCUS;
    procedure CNKeyDown(var Message: TWMKeyDown); message CN_KEYDOWN;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    procedure WMCaptureChanged(var Message: TMessage); message WM_CAPTURECHANGED;
    function GetAutoScroll: Boolean;
    function GetIsAutoScrolling: Boolean;
    procedure PaintAutoScrollOrigin;
    procedure SetAutoScroll(const Value: Boolean);
    function CanAutoScroll: Boolean;
    procedure AutoScrollBy(const Delta: Single);
    procedure AutoScrollChanged;

  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure Resize; override;
    procedure ChangeScale(Multiplier, Divider: Integer; IsDpiChange: Boolean); override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
    function ApplyKeyStroke(const Stroke: TEditorKeyStroke): Boolean;
    procedure KeyPress(var Key: Char); override;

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

  published
    property Text: string read GetText write SetText stored IsTextStored;
    property ThemePreset: TMarkdownThemePreset read FThemePreset write SetThemePreset
      default TMarkdownThemePreset.Light;
    property ShowLineNumbers: Boolean read FShowLineNumbers write SetShowLineNumbers default False;
    // DirectWrite draws emoji in colour, Gdi draws them in one colour. Line
    // heights are the same in both.
    property TextRendering: TMarkdownTextRendering read FTextRendering write SetTextRendering
      default TMarkdownTextRendering.DirectWrite;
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
    property AutoScroll: Boolean read GetAutoScroll write SetAutoScroll default True;
    property Align;
    property Anchors;
    property Constraints;
    property Enabled;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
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
  System.UITypes,
  Vcl.Forms,
  Vcl.Themes,
  Markdown4D.Editor.PreviewScroll,
  Markdown4D.Layout.Defaults,
  Markdown4D.Layout.KeyConvention,
  Markdown4D.Vcl.Clipboard,
  Markdown4D.Vcl.ScrollBarTheme;

class constructor TMarkdownEditor.Create;
begin
  TCustomStyleEngine.RegisterStyleHook(TMarkdownEditor, TScrollingStyleHook);
end;

constructor TMarkdownEditor.Create(Owner: TComponent);
begin
  inherited Create(Owner);

  TMarkdownMathFont.EnsureInstalled;

  FLifetime := TMarkdownViewerLifetime.Create;

  // The control decides itself which release is a click; see RaiseClick.
  ControlStyle := ControlStyle + [csOpaque, csCaptureMouse] - [csClickEvents];
  Width := DefaultControlWidth;
  Height := DefaultControlHeight;
  TabStop := True;

  FTheme := TMarkdownTheme.CreateLight;
  FOwnsTheme := True;

  FModel := TMarkdownEditorModel.Create;
  FModel.OnChange := HandleModelChange;
  FRowModel := TMarkdownEditorRows.Create(FModel,
    function(const Text: string): Single
    begin
      Result := Round(FMeasurePainter.MeasureText(Text, CodeFont).Width);
    end,
    function(const Text: string): TArray<Single>
    begin
      Result := FMeasurePainter.CharacterEdges(Text, CodeFont);
    end);
  FHighlighter := TMarkdownSourceHighlighter.Create;
  FMatches := TMarkdownEditorHighlights.Create;
  FSyncScroll := True;
  FIndentWidth := DefaultIndentWidth;

  FMeasureBitmap := TBitmap.Create;
  FMeasureBitmap.SetSize(1, 1);
  FTextRendering := TMarkdownTextRendering.DirectWrite;
  FDirectWriteText := TMarkdownDirectWriteText.Create;
  FMeasurePainter := TMarkdownVclPainter.Create(FMeasureBitmap.Canvas, ContentPixelsPerInch, FTextRendering,
                                                FDirectWriteText);
  FMeasurePainterLifetime := FMeasurePainter;

  FBuffer := TBitmap.Create;

  FPreviewTimer := TTimer.Create(Self);
  FPreviewTimer.Enabled := False;
  FPreviewTimer.Interval := PreviewDebounceIntervalMilliseconds;
  FPreviewTimer.OnTimer := HandlePreviewTimer;

  FWrapTimer := TTimer.Create(Self);
  FWrapTimer.Enabled := False;
  FWrapTimer.Interval := TMarkdownResizePacer.SettleMilliseconds;
  FWrapTimer.OnTimer := HandleWrapTimer;

  FZoom := TMarkdownZoom.DefaultPercent;
  FPendingZoom := TMarkdownZoom.DefaultPercent;
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Enabled := False;
  FZoomTimer.Interval := TMarkdownResizePacer.SettleMilliseconds;
  FZoomTimer.OnTimer := HandleZoomTimer;

  FAutoScrollTimer := TTimer.Create(Self);
  FAutoScrollTimer.Enabled := False;
  FAutoScrollTimer.Interval := AutoScrollIntervalMilliseconds;
  FAutoScrollTimer.OnTimer := HandleAutoScrollTimer;

  FAutoScroller := TMarkdownVclAutoScroller.Create(Self, Self);

  RebuildRows;
end;

class destructor TMarkdownEditor.Destroy;
begin
  TCustomStyleEngine.UnRegisterStyleHook(TMarkdownEditor, TScrollingStyleHook);
end;

destructor TMarkdownEditor.Destroy;
begin
  FAutoScroller.Free;
  FLifetime.Shutdown;
  FPreview := nil;
  if FPreviewTimer <> nil then
    FPreviewTimer.Enabled := False;
  if FAutoScrollTimer <> nil then
    FAutoScrollTimer.Enabled := False;

  FHighlighter.Free;
  FMatches.Free;
  FRowModel.Free;
  FModel.Free;
  FMeasurePainter := nil;
  FMeasurePainterLifetime := nil;
  FDirectWriteText.Free;
  FMeasureBitmap.Free;
  FBuffer.Free;
  if FOwnsTheme then
    FTheme.Free;

  inherited Destroy;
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
  Invalidate;
end;

procedure TMarkdownEditor.SelectRange(const StartOffset, CharacterCount: Integer);
begin
  FModel.SetSelection(StartOffset, CharacterCount);
  RevealSelection;
  RefreshAfterEdit;
  Invalidate;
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
  Invalidate;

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
  FModel.TryCopy(TMarkdownVclClipboard.TryWriteText);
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
  Result := TMarkdownVclClipboard.HasText;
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
  Invalidate;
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
  FPreviewTimer.Enabled := False;
end;

procedure TMarkdownEditor.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);

  if (Operation = TOperation.opRemove) and (AComponent = FPreview) then
  begin
    FPreview := nil;
    FPreviewDirty := False;
    FPreviewTimer.Enabled := False;
  end;
end;

procedure TMarkdownEditor.FlushPreview;
begin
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
  if not FPreview.HandleAllocated then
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

  Result := TMarkdownPreviewScroll.OffsetShowingLine(TopLineOffset, LineTop, LineBottom, FPreview.ClientHeight);
end;

function TMarkdownEditor.TryGetVisibleCaretLine(out CaretLine: Integer): Boolean;
begin
  CaretLine := 0;
  Result := False;

  const CanLocateCaret = (HandleAllocated and (Length(FRows) > 0));
  if not CanLocateCaret then
    Exit;

  const CaretRow = RowIndexOfOffset(FModel.CaretPosition);
  const CaretTop = CaretRow * LineHeightPx;
  const IsInSight = ((CaretTop >= FScrollOffset) and (CaretTop + LineHeightPx <= FScrollOffset + ClientHeight));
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
  RenderContent(Bitmap.Canvas, Bitmap.Width, Bitmap.Height, ContentPixelsPerInch, 0);
end;

function TMarkdownEditor.FirstVisibleSourceLine: Integer;
begin
  if Length(FRows) = 0 then
  begin
    Result := 0;
    Exit;
  end;

  const RowIndex = EnsureRange(FScrollOffset div LineHeightPx, 0, High(FRows));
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
  UpdateScrollBar;
  ScrollCaretIntoView;
  UpdateCaret;
  Invalidate;
  SchedulePreviewUpdate;
end;

procedure TMarkdownEditor.HighlightMatches(const Needle: string);
begin
  HighlightMatches(Needle, Default(TMarkdownFindOptions));
end;

procedure TMarkdownEditor.HighlightMatches(const Needle: string; const Options: TMarkdownFindOptions);
begin
  FMatches.SetNeedle(FModel, Needle, Options);
  Invalidate;
end;

procedure TMarkdownEditor.ClearHighlights;
begin
  FMatches.Clear;
  Invalidate;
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

  FModel.SetSelection(Offset, System.Length(Needle));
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

  FModel.SetSelection(Offset, System.Length(Needle));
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
  UpdateScrollBar;
  ScrollCaretIntoView;
  UpdateCaret;
  Invalidate;
end;

procedure TMarkdownEditor.HandleModelChange(const Sender: TObject; const Range: TEditorReplaceRange);
begin
  FMatches.Refresh(FModel);

  ShowScrollBarForLongText;
  RebuildRows;
  UpdateScrollBar;
  ScrollCaretIntoView;
  UpdateCaret;
  Invalidate;
  SchedulePreviewUpdate;

  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TMarkdownEditor.HandlePreviewTimer(Sender: TObject);
begin
  const HasWork = (FLifetime.IsAlive and FPreviewDirty);
  if not HasWork then
  begin
    FPreviewTimer.Enabled := False;
    Exit;
  end;

  // A hidden preview and keystrokes still on their way both let the update
  // wait; the timer keeps checking until neither holds.
  const IsPreviewHidden = ((FPreview <> nil) and not FPreview.Showing);
  if IsPreviewHidden or HasPendingKeystrokes then
    Exit;

  FlushPreview;
end;

class function TMarkdownEditor.HasPendingKeystrokes: Boolean;
begin
  var Message: TMsg;
  Result := PeekMessage(Message, 0, WM_KEYFIRST, WM_KEYLAST, PM_NOREMOVE);
end;

procedure TMarkdownEditor.SchedulePreviewUpdate;
begin
  if (FPreview = nil) or FUpdatingPreview then
    Exit;

  FPreviewDirty := True;
  FPreviewTimer.Enabled := False;
  FPreviewTimer.Interval := TMarkdownPreviewPacer.DelayAfter(FLastPreviewUpdateMilliseconds);
  FPreviewTimer.Enabled := True;
end;

procedure TMarkdownEditor.Paint;
begin
  EnsureDesignSample;
  EnsureBufferSize;
  RenderContent(FBuffer.Canvas, Max(1, ClientWidth), Max(1, ClientHeight), ContentPixelsPerInch, FScrollOffset);
  PaintAutoScrollOrigin;
  Canvas.Draw(0, 0, FBuffer);
end;

procedure TMarkdownEditor.PaintAutoScrollOrigin;
begin
  if not FAutoScroller.IsActive then
    Exit;

  const Painter: IPainter = TMarkdownVclPainter.Create(FBuffer.Canvas, CurrentPPI, FTextRendering, FDirectWriteText);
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
  UpdateScrollBar;
end;

procedure TMarkdownEditor.RenderContent(const TargetCanvas: TCanvas; const TargetWidth, TargetHeight, PixelsPerInch,
  ScrollY: Integer);
begin
  const Painter = TMarkdownVclPainter.Create(TargetCanvas, PixelsPerInch, FTextRendering, FDirectWriteText);
  const PainterLifetime: IPainter = Painter;

  Painter.FillRect(TLayoutRectF.Create(0, 0, TargetWidth, TargetHeight), FTheme.BackgroundColor);

  var LineHeight := Round(Painter.LineHeight(CodeFont));
  if LineHeight < 1 then
    LineHeight := 1;

  const GutterWidth = GutterWidthPx(PainterLifetime, PixelsPerInch);
  const TextLeft = GutterWidth + MulDiv(TextLeftPaddingDips, PixelsPerInch, ReferencePixelsPerInch);

  const CaretRow = RowIndexOfOffset(FModel.CaretPosition);
  const ActiveTop = CaretRow * LineHeight - ScrollY;
  Painter.FillRect(TLayoutRectF.Create(0, ActiveTop, TargetWidth, ActiveTop + LineHeight),
    FTheme.CodeBackgroundColor);

  var State := FHighlighter.InitialStateFor(FModel.Text);
  var RowIndex := 0;
  const LineCount = FModel.LineCount;
  for var LineIndex := 0 to LineCount - 1 do
  begin
    const LineText = LineTextAt(LineIndex);
    const Tokenized = FHighlighter.TokenizeLine(LineText, State);

    while (RowIndex <= High(FRows)) and (FRows[RowIndex].LineIndex = LineIndex) do
    begin
      const Row = FRows[RowIndex];
      const Top = RowIndex * LineHeight - ScrollY;
      if Top > TargetHeight then
        Exit;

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
end;

procedure TMarkdownEditor.DrawRowSelection(const Painter: IPainter; const Row: TVisualRow;
  const TextLeft, Top, TargetWidth: Integer);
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

  const LeftX = TextLeft + Round(FMeasurePainter.MeasureText(Copy(RowStr, 1, SegStart), CodeFont).Width);

  const SelectionSpansLineBreak = SelEnd > Row.EndOffset;
  var RightX: Integer;
  if SelectionSpansLineBreak then
    RightX := TargetWidth
  else
    RightX := TextLeft + Round(FMeasurePainter.MeasureText(Copy(RowStr, 1, SegEnd), CodeFont).Width);

  Painter.FillRect(TLayoutRectF.Create(LeftX, Top, Max(LeftX, RightX), Top + LineHeightPx), SelectionFillColor);
end;

procedure TMarkdownEditor.DrawRowMatches(const Painter: IPainter; const Row: TVisualRow;
  const TextLeft, Top: Integer);
begin
  if not FMatches.IsActive then
    Exit;

  const RowStr = RowText(Row);

  for var Span in FMatches.SpansWithin(Row.StartOffset, Row.EndOffset) do
  begin
    const LeftX = TextLeft + Round(FMeasurePainter.MeasureText(
      Copy(RowStr, 1, Span.StartOffset - Row.StartOffset), CodeFont).Width);
    const RightX = TextLeft + Round(FMeasurePainter.MeasureText(
      Copy(RowStr, 1, Span.EndOffset - Row.StartOffset), CodeFont).Width);

    Painter.FillRect(TLayoutRectF.Create(LeftX, Top, Max(LeftX, RightX), Top + LineHeightPx), MatchFillColor);
  end;
end;

procedure TMarkdownEditor.DrawRowTokens(const Painter: IPainter; const Row: TVisualRow; const LineText: string;
  const Tokens: TArray<TMarkdownSourceToken>; const TextLeft, Top: Integer);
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
    const OffsetX = Round(Painter.MeasureText(PrefixWithinRow, CodeFont).Width);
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

function TMarkdownEditor.WrapWidthPx: Integer;
begin
  var ControlWidth := Width;
  if HandleAllocated then
    ControlWidth := ClientWidth;

  const Available = ControlWidth - TextLeftPx - CaretWidthPx;
  const MinimumWidth = MulDiv(MinimumWrapWidthDips, ContentPixelsPerInch, ReferencePixelsPerInch);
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

function TMarkdownEditor.OffsetAtRowX(const RowIndex: Integer; const TargetX: Integer): Integer;
begin
  Result := FRowModel.OffsetAtX(RowIndex, TargetX);
end;

procedure TMarkdownEditor.DrawGutterNumber(const Painter: IPainter; const LineIndex, GutterWidth, Top: Integer);
begin
  const Number = IntToStr(LineIndex + 1);
  const Padding = MulDiv(GutterPaddingDips, ContentPixelsPerInch, ReferencePixelsPerInch);
  const NumberWidth = Round(Painter.MeasureText(Number, CodeFont).Width);
  const NumberLeft = GutterWidth - FoldGutterWidthPx(ContentPixelsPerInch) - Padding - NumberWidth;
  Painter.DrawTextRun(TLayoutPointF.Create(NumberLeft, Top), Number, CodeFont, FTheme.BlockQuoteTextColor);
end;

procedure TMarkdownEditor.DrawFoldMarker(const Painter: IPainter; const GutterWidth, Top: Integer;
  const Collapsed: Boolean);
begin
  const FoldWidth = FoldGutterWidthPx(ContentPixelsPerInch);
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

function TMarkdownEditor.BeginSelectionDrag(const X, Y, Offset: Integer): Boolean;
begin
  // A press inside the selection may become a drag, so the selection is left
  // untouched until the mouse either moves far enough or is released in place.
  Result := FModel.OffsetInSelection(Offset);
  if not Result then
    Exit;

  FDragPending := True;
  FDraggingSelection := False;
  FDragOrigin := TPoint.Create(X, Y);
  FDragOffset := Offset;
end;

procedure TMarkdownEditor.UpdateSelectionDrag(const X, Y: Integer);
begin
  if FDragPending then
  begin
    const MovedFar = (Abs(X - FDragOrigin.X) > DragThresholdPx) or (Abs(Y - FDragOrigin.Y) > DragThresholdPx);
    if not MovedFar then
      Exit;

    FDragPending := False;
    FDraggingSelection := True;
    Cursor := crDrag;
  end;

  UpdateAutoScroll(X, Y);
end;

function TMarkdownEditor.FinishSelectionDrag(const X, Y: Integer): Boolean;
begin
  Result := FDragPending or FDraggingSelection;
  if not Result then
    Exit;

  const WasDragging = FDraggingSelection;

  FDragPending := False;
  FDraggingSelection := False;
  Cursor := crIBeam;

  if WasDragging then
    FModel.MoveSelectionTo(OffsetFromPoint(X, Y))
  else
    FModel.CaretPosition := FDragOffset;

  RefreshAfterEdit;
  Invalidate;
end;

procedure TMarkdownEditor.ShowContextMenu(const X, Y: Integer);
begin
  // A menu assigned by the host wins; the built-in one is the fallback.
  if PopupMenu <> nil then
    Exit;

  if FContextMenu = nil then
    FContextMenu := TPopupMenu.Create(Self);

  FContextMenu.Items.Clear;

  for var Item in TMarkdownEditorContextMenu.Build(FModel, CanPaste, TMarkdownKeyConvention.Windows) do
  begin
    if Item.StartsGroup and (FContextMenu.Items.Count > 0) then
    begin
      var Separator := TMenuItem.Create(FContextMenu);
      Separator.Caption := MenuSeparatorCaption;
      FContextMenu.Items.Add(Separator);
    end;

    var Entry := TMenuItem.Create(FContextMenu);
    Entry.Caption := Item.Caption;
    Entry.Enabled := Item.Enabled;
    Entry.ShortCut := Item.ShortCut;
    Entry.Tag := Ord(Item.Command);
    Entry.OnClick := HandleContextItemClick;
    FContextMenu.Items.Add(Entry);
  end;

  const Origin = ClientToScreen(TPoint.Create(X, Y));
  FContextMenu.Popup(Origin.X, Origin.Y);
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

function TMarkdownEditor.HandleFoldClick(const X, Y: Integer): Boolean;
begin
  Result := False;

  const FoldWidth = FoldGutterWidthPx(ContentPixelsPerInch);
  if FoldWidth <= 0 then
    Exit;

  const GutterWidth = GutterWidthPx(FMeasurePainterLifetime, ContentPixelsPerInch);
  const InFoldColumn = (X >= GutterWidth - FoldWidth) and (X < GutterWidth);
  if not InFoldColumn then
    Exit;

  const RowIndex = (Y + FScrollOffset) div LineHeightPx;
  if (RowIndex < 0) or (RowIndex > High(FRows)) then
    Exit;

  const Row = FRows[RowIndex];
  if not (Row.IsFirst and FModel.IsFoldHeader(Row.LineIndex)) then
    Exit;

  FModel.ToggleFold(Row.LineIndex);
  RebuildRows;
  UpdateScrollBar;
  ScrollCaretIntoView;
  UpdateCaret;
  Invalidate;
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

function TMarkdownEditor.GutterWidthPx(const Painter: IPainter; const PixelsPerInch: Integer): Integer;
begin
  Result := FoldGutterWidthPx(PixelsPerInch);

  if not FShowLineNumbers then
    Exit;

  const LineCount = Max(1, FModel.LineCount);
  const Digits = Length(IntToStr(LineCount));
  const Sample = StringOfChar('0', Digits);
  const Padding = MulDiv(GutterPaddingDips, PixelsPerInch, ReferencePixelsPerInch);
  Result := Result + Round(Painter.MeasureText(Sample, CodeFont).Width) + 2 * Padding;
end;

function TMarkdownEditor.FoldGutterWidthPx(const PixelsPerInch: Integer): Integer;
begin
  if FModel.HasFoldRegions then
    Result := MulDiv(FoldMarkerWidthDips, PixelsPerInch, ReferencePixelsPerInch)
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
// wraps the text once.
procedure TMarkdownEditor.StepZoom(const Percent: Integer);
begin
  FPendingZoom := TMarkdownZoom.Clamp(Percent);

  if FZoomPacer.TryReflowNow(GetTickCount64, FLastWrapMilliseconds) then
  begin
    ApplyZoomNow;
    Exit;
  end;

  FZoomTimer.Enabled := False;
  FZoomTimer.Enabled := True;
end;

procedure TMarkdownEditor.ApplyZoomNow;
begin
  FZoomTimer.Enabled := False;

  const IsChange = (FZoom <> FPendingZoom);
  if not IsChange then
    Exit;

  const TopLine = FirstVisibleSourceLine;
  FZoom := FPendingZoom;
  RecomputeMetrics;
  ScrollToSourceLine(TopLine);

  if Assigned(FOnZoomChange) then
    FOnZoomChange(Self);
end;

procedure TMarkdownEditor.HandleZoomTimer(Sender: TObject);
begin
  if FZoomPacer.TryFlush(GetTickCount64, False) then
    ApplyZoomNow;
end;

function TMarkdownEditor.CodeFont: TMarkdownFontStyle;
begin
  Result := FTheme.CodeFont;
  Result.Size := Result.Size * FZoom / TMarkdownZoom.DefaultPercent;
end;

function TMarkdownEditor.LineHeightPx: Integer;
begin
  Result := Round(FMeasurePainter.LineHeight(CodeFont));
  if Result < 1 then
    Result := 1;
end;

function TMarkdownEditor.VisibleLineCount: Integer;
begin
  Result := Max(1, ClientHeight div LineHeightPx);
end;

function TMarkdownEditor.TextLeftPx: Integer;
begin
  Result := GutterWidthPx(FMeasurePainterLifetime, ContentPixelsPerInch) +
    MulDiv(TextLeftPaddingDips, ContentPixelsPerInch, ReferencePixelsPerInch);
end;

function TMarkdownEditor.CaretWidthPx: Integer;
begin
  Result := Max(1, MulDiv(CaretWidthDips, ContentPixelsPerInch, ReferencePixelsPerInch));
end;

// The content follows the scale the VCL gave this control, as its size does.
// CurrentPPI answers the monitor's DPI once there is a window handle, so it
// misses a form that scales itself with ScaleForPPI or ScaleBy.
function TMarkdownEditor.ContentPixelsPerInch: Integer;
begin
  Result := Round(ReferencePixelsPerInch * ScaleFactor);
end;

function TMarkdownEditor.LineTextAt(const LineIndex: Integer): string;
begin
  Result := FRowModel.LineTextAt(LineIndex);
end;

function TMarkdownEditor.LineStartOffset(const LineIndex: Integer): Integer;
begin
  Result := FRowModel.LineStartOffset(LineIndex);
end;

function TMarkdownEditor.OffsetFromPoint(const X, Y: Integer): Integer;
begin
  if Length(FRows) = 0 then
  begin
    Result := 0;
    Exit;
  end;

  const RowIndex = EnsureRange((Y + FScrollOffset) div LineHeightPx, 0, High(FRows));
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

function TMarkdownEditor.ContentHeightPx: Integer;
begin
  Result := RowCount * LineHeightPx;
end;

function TMarkdownEditor.MaxScrollOffset: Integer;
begin
  Result := Max(0, ContentHeightPx - ClientHeight);
end;

procedure TMarkdownEditor.SetScrollOffset(const Value: Integer);
begin
  if not HandleAllocated then
    Exit;

  const Clamped = EnsureRange(Value, 0, MaxScrollOffset);
  if Clamped = FScrollOffset then
    Exit;

  FScrollOffset := Clamped;
  UpdateScrollBar;
  UpdateCaret;
  Invalidate;

  if Assigned(FOnScroll) then
    FOnScroll(Self);

  SyncPreviewToEditor;
end;

procedure TMarkdownEditor.ScrollCaretIntoView;
begin
  if not HandleAllocated then
    Exit;

  const RowIndex = RowIndexOfOffset(FModel.CaretPosition);
  const Top = RowIndex * LineHeightPx;
  const Bottom = Top + LineHeightPx;

  var NewOffset := FScrollOffset;
  if Top < NewOffset then
    NewOffset := Top
  else if Bottom > NewOffset + ClientHeight then
    NewOffset := Bottom - ClientHeight;

  SetScrollOffset(NewOffset);
  KeepCaretLineInPreview;
end;

procedure TMarkdownEditor.UpdateScrollBar;
begin
  if not HandleAllocated then
    Exit;

  FVerticalScrollBar.Update(Handle, ContentHeightPx, ClientHeight, FScrollOffset);
end;

// Wrapping a text that turns out to need the scroll bar makes the bar appear, and
// the narrower client area wraps the whole text again. A text with more lines than
// fit gets the bar before it is wrapped, so it is wrapped once, at its final width.
procedure TMarkdownEditor.ShowScrollBarForLongText;
begin
  if not HandleAllocated then
    Exit;

  const LinesHeight = FModel.LineCount * LineHeightPx;
  const ContentFitsNow = (ContentHeightPx <= ClientHeight);
  const NeedsScrollBar = (ContentFitsNow and (LinesHeight > ClientHeight));
  if NeedsScrollBar then
    FVerticalScrollBar.Update(Handle, LinesHeight, ClientHeight, FScrollOffset);
end;

procedure TMarkdownEditor.UpdateCaret;
begin
  if not (Focused and HandleAllocated) then
    Exit;

  const Position = CaretPixelPos;
  Winapi.Windows.SetCaretPos(Position.X, Position.Y);
end;

function TMarkdownEditor.CaretPixelPos: TPoint;
begin
  const Caret = FModel.CaretPosition;
  if Length(FRows) = 0 then
  begin
    Result := TPoint.Create(TextLeftPx, -FScrollOffset);
    Exit;
  end;

  const RowIndex = RowIndexOfOffset(Caret);
  const Row = FRows[RowIndex];
  const Prefix = Copy(FModel.Text, Row.StartOffset + 1, Caret - Row.StartOffset);
  const OffsetX = Round(FMeasurePainter.MeasureText(Prefix, CodeFont).Width);
  Result := TPoint.Create(TextLeftPx + OffsetX, RowIndex * LineHeightPx - FScrollOffset);
end;

procedure TMarkdownEditor.RecreateCaret;
begin
  if not (Focused and HandleAllocated) then
    Exit;

  Winapi.Windows.CreateCaret(Handle, 0, CaretWidthPx, LineHeightPx);
  UpdateCaret;
  Winapi.Windows.ShowCaret(Handle);
end;

procedure TMarkdownEditor.RefreshAfterEdit;
begin
  UpdateScrollBar;
  ScrollCaretIntoView;
  UpdateCaret;
  Invalidate;
end;

// Only cuts what got onto the clipboard, so a busy clipboard cannot swallow text.
function TMarkdownEditor.CutSelection: Boolean;
begin
  Result := FModel.TryCut(TMarkdownVclClipboard.TryWriteText);
end;

function TMarkdownEditor.PasteClipboardText: Boolean;
begin
  var Pasted: string;
  Result := TMarkdownVclClipboard.TryReadText(Pasted);
  if Result then
    FModel.Paste(Pasted);
end;

procedure TMarkdownEditor.MoveVertical(const RowDelta: Integer; const Extend: Boolean);
begin
  if Length(FRows) = 0 then
    Exit;

  const Caret = FModel.CaretPosition;
  const RowIndex = RowIndexOfOffset(Caret);
  const Row = FRows[RowIndex];
  const Prefix = Copy(FModel.Text, Row.StartOffset + 1, Caret - Row.StartOffset);
  const TargetX = Round(FMeasurePainter.MeasureText(Prefix, CodeFont).Width);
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

procedure TMarkdownEditor.EnsureBufferSize;
begin
  const BufferWidth = Max(1, ClientWidth);
  const BufferHeight = Max(1, ClientHeight);
  const SizeChanged = (FBuffer.Width <> BufferWidth) or (FBuffer.Height <> BufferHeight);
  if SizeChanged then
    FBuffer.SetSize(BufferWidth, BufferHeight);
end;

procedure TMarkdownEditor.RecomputeMetrics;
begin
  FMeasurePainter.PixelsPerInch := ContentPixelsPerInch;
  RebuildRows;
  UpdateScrollBar;
  RecreateCaret;
  Invalidate;
end;

procedure TMarkdownEditor.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);

  Params.Style := Params.Style or WS_VSCROLL;
end;

procedure TMarkdownEditor.CreateWnd;
begin
  inherited CreateWnd;

  EnsureDesignSample;

  FMeasurePainter.PixelsPerInch := ContentPixelsPerInch;
  RebuildRows;
  UpdateScrollBar;
  ApplyScrollBarTheme;
end;

procedure TMarkdownEditor.Resize;
begin
  inherited Resize;

  ApplyWrapWidth;
  UpdateScrollBar;
  Invalidate;
end;

// Wrapping a long document again at every pixel of a splitter drag lags
// behind the mouse, so a slow rewrap waits until the width settles.
procedure TMarkdownEditor.ApplyWrapWidth;
begin
  const IsNewWidth = (WrapWidthPx <> FAppliedWrapWidth);
  const RewrapsNow = ((not IsNewWidth) or FWrapPacer.TryReflowNow(GetTickCount64, FLastWrapMilliseconds));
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
  FWrapTimer.Enabled := False;

  const Watch = TStopwatch.StartNew;
  FAppliedWrapWidth := WrapWidthPx;
  RebuildRows;
  FLastWrapMilliseconds := Watch.ElapsedMilliseconds;
end;

procedure TMarkdownEditor.HandleWrapTimer(Sender: TObject);
begin
  if not FWrapPacer.TryFlush(GetTickCount64, TMarkdownPointer.IsPrimaryButtonDown) then
    Exit;

  ApplyWrapWidthNow;
  UpdateScrollBar;
  Invalidate;
end;

procedure TMarkdownEditor.ChangeScale(Multiplier, Divider: Integer; IsDpiChange: Boolean);
begin
  inherited ChangeScale(Multiplier, Divider, IsDpiChange);

  FScrollOffset := MulDiv(FScrollOffset, Multiplier, Divider);
  RecomputeMetrics;
end;

procedure TMarkdownEditor.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);

  FClickGesture.PressElsewhere;
  if FAutoScroller.TryHandlePress(Button, X, Y) then
    Exit;

  if Button = TMouseButton.mbRight then
  begin
    if CanFocus then
      SetFocus;

    const RightOffset = OffsetFromPoint(X, Y);
    if not FModel.OffsetInSelection(RightOffset) then
    begin
      FModel.CaretPosition := RightOffset;
      UpdateCaret;
      Invalidate;
    end;

    ShowContextMenu(X, Y);
    Exit;
  end;

  if Button <> TMouseButton.mbLeft then
    Exit;

  if CanFocus then
    SetFocus;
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
    FLastClickTicks := GetTickCount;
    FLastClickPos := TPoint.Create(X, Y);
    FClickGesture.PressInText(X, Y, TMarkdownClickCounter.SingleClick);
    UpdateCaret;
    Invalidate;
    Exit;
  end;

  FClickCount := RegisterClick(X, Y);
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

  UpdateCaret;
  Invalidate;
end;

procedure TMarkdownEditor.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);

  if FAutoScroller.IsActive then
  begin
    FAutoScroller.HandleMove(X, Y);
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

procedure TMarkdownEditor.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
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

  if not FinishSelectionDrag(X, Y) then
  begin
    FSelecting := False;
    if FAutoScrollTimer <> nil then
      FAutoScrollTimer.Enabled := False;
  end;

  KeepCaretLineInPreview;
  RaiseClick(ClickKind);
end;

// Raised last, once the press is fully handled, so a handler may open a modal
// window or free the form.
procedure TMarkdownEditor.RaiseClick(const Kind: TMarkdownClickKind);
begin
  case Kind of
    TMarkdownClickKind.None        : ;
    TMarkdownClickKind.Click       : Click;
    TMarkdownClickKind.DoubleClick : DblClick;
  else
    raise ENotSupportedException.CreateFmt('Unhandled click kind: %d', [Ord(Kind)]);
  end;
end;

function TMarkdownEditor.RegisterClick(const X, Y: Integer): Integer;
begin
  const Ticks = GetTickCount;
  const WithinTime = ((Ticks - FLastClickTicks) <= GetDoubleClickTime);
  const WithinDistance = (Abs(X - FLastClickPos.X) <= GetSystemMetrics(SM_CXDOUBLECLK)) and
    (Abs(Y - FLastClickPos.Y) <= GetSystemMetrics(SM_CYDOUBLECLK));

  const IsRepeat = WithinTime and WithinDistance and (FClickCount >= 1) and (FClickCount < 3);
  if IsRepeat then
    Result := FClickCount + 1
  else
    Result := 1;

  FLastClickTicks := Ticks;
  FLastClickPos := TPoint.Create(X, Y);
end;

procedure TMarkdownEditor.UpdateSelectionToPoint(const X, Y: Integer);
begin
  const Offset = OffsetFromPoint(X, Y);
  FModel.SetSelection(FSelectionAnchor, Offset - FSelectionAnchor);
  UpdateCaret;
  Invalidate;
end;

procedure TMarkdownEditor.UpdateAutoScroll(const X, Y: Integer);
begin
  if (FAutoScrollTimer = nil) or not HandleAllocated then
    Exit;

  const Outside = (Y < 0) or (Y > ClientHeight);
  const ShouldScroll = Outside and FSelecting;

  if ShouldScroll then
    FDragPoint := TPoint.Create(X, Y);

  FAutoScrollTimer.Enabled := ShouldScroll;
end;

procedure TMarkdownEditor.HandleAutoScrollTimer(Sender: TObject);
begin
  if not FLifetime.IsAlive then
    Exit;

  if not (FSelecting and HandleAllocated) then
  begin
    FAutoScrollTimer.Enabled := False;
    Exit;
  end;

  if FDragPoint.Y < 0 then
    SetScrollOffset(FScrollOffset - LineHeightPx)
  else
    SetScrollOffset(FScrollOffset + LineHeightPx);

  UpdateSelectionToPoint(FDragPoint.X, FDragPoint.Y);
end;

function TMarkdownEditor.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Result := True;
    Exit;
  end;

  if ssCtrl in Shift then
  begin
    if WheelDelta > 0 then
      ZoomIn
    else
      ZoomOut;

    Result := True;
    Exit;
  end;

  const Notches = WheelDelta / WHEEL_DELTA;
  SetScrollOffset(FScrollOffset - Round(Notches * WheelLinesPerNotch * LineHeightPx));
  Result := True;
end;

procedure TMarkdownEditor.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Key := 0;
    Exit;
  end;

  inherited KeyDown(Key, Shift);

  if not ApplyKeyStroke(TMarkdownEditorKeymap.Resolve(Key, Shift, TMarkdownKeyConvention.Windows)) then
    Exit;

  Key := 0;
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

procedure TMarkdownEditor.KeyPress(var Key: Char);
begin
  inherited KeyPress(Key);

  if (Key < ' ') or (Key = DeleteChar) then
    Exit;

  FModel.Insert(Key);
  Key := #0;
end;

procedure TMarkdownEditor.WMVScroll(var Message: TWMVScroll);
begin
  case Message.ScrollCode of
    SB_LINEUP:
      SetScrollOffset(FScrollOffset - LineHeightPx);
    SB_LINEDOWN:
      SetScrollOffset(FScrollOffset + LineHeightPx);
    SB_PAGEUP:
      SetScrollOffset(FScrollOffset - ClientHeight);
    SB_PAGEDOWN:
      SetScrollOffset(FScrollOffset + ClientHeight);
    SB_TOP:
      SetScrollOffset(0);
    SB_BOTTOM:
      SetScrollOffset(MaxScrollOffset);
    SB_THUMBPOSITION, SB_THUMBTRACK:
      begin
        var Info := Default(TScrollInfo);
        Info.cbSize := SizeOf(Info);
        Info.fMask := SIF_TRACKPOS;
        if GetScrollInfo(Handle, SB_VERT, Info) then
          SetScrollOffset(Info.nTrackPos);
      end;
  end;

  Message.Result := 0;
end;

procedure TMarkdownEditor.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TMarkdownEditor.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  // Tab indents here instead of moving focus, the way any code editor behaves.
  Message.Result := DLGC_WANTARROWS or DLGC_WANTCHARS or DLGC_WANTTAB;
end;

procedure TMarkdownEditor.WMSetFocus(var Message: TWMSetFocus);
begin
  inherited;

  RecreateCaret;
  Invalidate;
end;

// The message loop sends a key here before menu and action shortcuts and before
// the form's KeyPreview, so the key that ends autoscroll reaches none of them.
procedure TMarkdownEditor.CNKeyDown(var Message: TWMKeyDown);
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Message.Result := 1;
    Exit;
  end;

  inherited;
end;

procedure TMarkdownEditor.WMKillFocus(var Message: TWMKillFocus);
begin
  inherited;

  FAutoScroller.Stop;
  Winapi.Windows.DestroyCaret;
  Invalidate;
end;

// Another window taking the mouse ends autoscroll; releasing it ourselves on
// stop arrives here too and finds nothing left to stop.
procedure TMarkdownEditor.WMCaptureChanged(var Message: TMessage);
begin
  inherited;

  if HWND(Message.LParam) <> Handle then
    FAutoScroller.Stop;
end;

procedure TMarkdownEditor.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
begin
  if FAutoScroller.TakeSuppressedMenu then
  begin
    Handled := True;
    Exit;
  end;

  inherited DoContextPopup(MousePos, Handled);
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

// The editor scrolls by whole pixels; the part of a step below one pixel is
// kept for the next, or a slow scroll would never move.
procedure TMarkdownEditor.AutoScrollBy(const Delta: Single);
begin
  const Total = FAutoScrollRemainder + Delta;
  const WholePixels = Trunc(Total);
  FAutoScrollRemainder := Total - WholePixels;

  if WholePixels <> 0 then
    SetScrollOffset(FScrollOffset + WholePixels);
end;

procedure TMarkdownEditor.AutoScrollChanged;
begin
  FAutoScrollRemainder := 0;
  Invalidate;

  if Assigned(FOnAutoScrollChange) then
    FOnAutoScrollChange(Self);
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
  ShowScrollBarForLongText;
  RebuildRows;
  UpdateScrollBar;
  ScrollCaretIntoView;
  UpdateCaret;
  Invalidate;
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
  RecomputeMetrics;
  ApplyScrollBarTheme;
end;

function TMarkdownEditor.GetCaretPosition: Integer;
begin
  Result := FModel.CaretPosition;
end;

procedure TMarkdownEditor.SetCaretPosition(const Value: Integer);
begin
  FModel.CaretPosition := Value;
  ScrollCaretIntoView;
  UpdateCaret;
  Invalidate;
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
  RecomputeMetrics;
  ApplyScrollBarTheme;
end;

procedure TMarkdownEditor.ApplyScrollBarTheme;
begin
  TMarkdownScrollBarTheme.Apply(Self, FTheme.BackgroundColor);
end;

procedure TMarkdownEditor.SetShowLineNumbers(const Value: Boolean);
begin
  if Value = FShowLineNumbers then
    Exit;

  FShowLineNumbers := Value;
  RebuildRows;
  UpdateScrollBar;
  UpdateCaret;
  Invalidate;
end;

procedure TMarkdownEditor.SetTextRendering(const Value: TMarkdownTextRendering);
begin
  if Value = FTextRendering then
    Exit;

  FTextRendering := Value;
  FMeasurePainter.TextRendering := Value;
  RebuildRows;
  UpdateScrollBar;
  UpdateCaret;
  Invalidate;
end;

end.

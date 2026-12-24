unit Markdown4D.Vcl.Viewer;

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
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Markdown4D.Defines,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Theme,
  Markdown4D.Viewer.Model,
  Markdown4D.Layout.BlockOverride,
  Markdown4D.Layout.TextSearch,
  Markdown4D.Viewer.Clicks,
  Markdown4D.Layout.ResizePacer,
  Markdown4D.Layout.Zoom,
  Markdown4D.Layout.Pointer,
  Markdown4D.Viewer.ContextMenu,
  Markdown4D.AutoScroll,
  Markdown4D.Vcl.AutoScroll,
  Markdown4D.Viewer.ImageDownloader,
  Markdown4D.Image.Header,
  Markdown4D.Viewer.ImageSettings,
  Markdown4D.Viewer.Lifetime,
  Markdown4D.Image.Svg,
  Markdown4D.Vcl.DirectWriteText,
  Markdown4D.Vcl.Painter,
  Markdown4D.Vcl.PrintDocument,
  Markdown4D.Vcl.ScrollBar;

type
  TMarkdownLinkClickEvent = procedure(const Sender: TObject; const Url: string) of object;

  // A click on a link written as [[target#heading]]. Either part may be empty,
  // and both are what the document spells: finding the document the target
  // names is up to the handler.
  TMarkdownWikiLinkClickEvent = procedure(const Sender: TObject; const Target, Heading: string) of object;

  TMarkdownLinkHoverEvent = procedure(const Sender: TObject; const Url: string) of object;

  TMarkdownResolveImageEvent = procedure(const Sender: TObject; const Url: string; const Picture: TPicture;
    var Handled: Boolean) of object;

  // Republished from the shared layer so existing code keeps finding the type
  // through this unit.
  TMarkdownViewerImageSettings = Markdown4D.Viewer.ImageSettings.TMarkdownViewerImageSettings;

  TMarkdownExtensionErrorEvent = Markdown4D.Viewer.Model.TMarkdownExtensionErrorEvent;

  TMarkdownFormulaCopyText = Markdown4D.Viewer.Model.TMarkdownFormulaCopyText;

  // Vetoes or permits one remote image, starting from Images.AllowRemote. Use it
  // to decide per address, for instance to allow only hosts the application
  // knows.
  TMarkdownRemoteImageEvent = procedure(const Sender: TObject; const Url: string;
    var Allow: Boolean) of object;

  TMarkdownViewer = class(TCustomControl, IMarkdownAutoScrollTarget)
  private
    const
      DefaultControlWidth = 300;
      DefaultControlHeight = 200;
      AnchorMark = '#';
      SelectionFillColor = TLayoutColor($402F81F7);
      MatchFillColor = TLayoutColor($55E3B341);
      CopyButtonWidth = 54;
      CopyButtonHeight = 22;
      CopyButtonMargin = 6;
      CopyButtonFontSize = 12;
      CopyButtonStrokeWidth = 1.0;
      CopyFeedbackMilliseconds = 1200;
      MenuSeparatorCaption = '-';
    var
      FLifetime: IMarkdownViewerLifetime;
      FImages: TMarkdownViewerImageSettings;
      FDocumentFolder: string;
      FImageDownloader: TMarkdownImageDownloader;
      FRequestedImageSources: TDictionary<string, Boolean>;
      FTheme: TMarkdownTheme;
      FOwnsTheme: Boolean;
      FThemePreset: TMarkdownThemePreset;
      FDesignSampleActive: Boolean;
      FModel: TMarkdownViewerModel;
      FMeasureBitmap: TBitmap;
      FMeasurePainter: TMarkdownVclPainter;
      FMeasurePainterLifetime: IPainter;
      FBuffer: TBitmap;
      FFlushTimer: TTimer;
      FResizeTimer: TTimer;
      FResizePacer: TMarkdownResizePacer;
      FAppliedWidth: Integer;
      FVerticalScrollBar: TMarkdownVerticalScrollBar;
      FLoadedImages: TObjectDictionary<string, TGraphic>;
      FSelecting: Boolean;
      FClickCounter: TMarkdownClickCounter;
      FClickGesture: TMarkdownClickGesture;
      FAutoScroller: TMarkdownVclAutoScroller;
      FLastMousePoint: TPoint;
      FHasLastMousePoint: Boolean;
      FCodeHoverActive: Boolean;
      FCodeHoverRect: TLayoutRectF;
      FCodeHoverText: string;
      FCopyButtonRect: TLayoutRectF;
      FCopyFeedback: Boolean;
      FCopyFeedbackTimer: TTimer;
      FContextMenu: TPopupMenu;
      FPressedLinkUrl: string;
      FHasPressedDisclosure: Boolean;
      FPressedDisclosureKey: Integer;
      FHoveredLinkUrl: string;
      FOnLinkClick: TMarkdownLinkClickEvent;
      FOnWikiLinkClick: TMarkdownWikiLinkClickEvent;
      FSyntaxExtensions: TMarkdownSyntaxExtensions;
      FOwnPipeline: IMarkdownPipeline;
      FOnLinkHover: TMarkdownLinkHoverEvent;
      FOnResolveImage: TMarkdownResolveImageEvent;
      FOnRemoteImageRequest: TMarkdownRemoteImageEvent;
      FOnScroll: TNotifyEvent;
      FOnImagesLoaded: TNotifyEvent;
      FIsCollectingArrivedImages: Boolean;
      // Counts the texts that were set, so what is queued for one document can
      // tell that another has taken its place.
      FImageDocument: Integer;
      FOnAutoScrollChange: TNotifyEvent;
      FOnZoomChange: TNotifyEvent;
      FZoomTimer: TTimer;
      FZoomPacer: TMarkdownResizePacer;
      FPendingZoom: Integer;
      FCopyAsMarkdown: Boolean;
      FOnExtensionError: TMarkdownExtensionErrorEvent;
      FTextRendering: TMarkdownTextRendering;
      FDirectWriteText: TMarkdownDirectWriteText;
    class constructor Create;
    class destructor Destroy;
    function InvokeOnMainThread(const Action: TThreadProcedure): Boolean;
    procedure HandleModelExtensionError(const Sender: TObject; const Extension: string; const Error: Exception);
    procedure HandleFlushTimer(Sender: TObject);
    procedure ApplyViewport;
    procedure ApplyViewportNow;
    procedure HandleResizeTimer(Sender: TObject);
    procedure StepZoom(const Percent: Integer);
    procedure ApplyZoomNow;
    procedure HandleZoomTimer(Sender: TObject);
    function TryHandleZoomKey(const Key: Word): Boolean;
    procedure ResolvePendingImages;
    procedure ResolvePendingImage(const Source: string);
    function TryResolveImageThroughEvent(const Source, Url: string): Boolean;
    function AllowsRemoteImage(const Url: string): Boolean;
    procedure LoadLocalImage(const Source, FilePath: string);
    procedure ApplyImageData(const Source: string; const Data: TBytes);
    procedure HandleImageDataArrived(const Source: string; const Data: TBytes);
    procedure HandleImageDownloadFailed(const Source: string);
    function TryLoadSvg(const Source: string; const Data: TBytes): Boolean;
    class procedure CopyRasterToPicture(const Raster: TMarkdownSvgRaster; const Picture: TPicture); static;
    procedure ApplyLoadedPicture(const Source: string; const Picture: TPicture);
    procedure ApplyFailedImage(const Source: string);
    procedure StoreLoadedImage(const Source: string; const Graphic: TGraphic);
    function ResolveLoadedImage(const Source: string): TGraphic;
    function IsImageBroken(const Source: string): Boolean;
    procedure RenderToBuffer;
    procedure EnsureBufferSize;
    procedure ScrollToBottom;
    procedure SetScrollPosition(const Value: Single);
    procedure ScrollToMatch(const Match: TMarkdownFoundRange);
    procedure ShowChangedSections;
    function GetToggledSections: TArray<Integer>;
    function GetExtensionData: IMarkdownExtensionData;
    procedure SetToggledSections(const Value: TArray<Integer>);
    procedure UpdateScrollBar;
    function LineScrollAmount: Integer;
    function ContentPixelsPerInch: Integer;
    function ContentPointOf(const X, Y: Integer): TLayoutPointF;
    procedure UpdateHoverCursor(const Point: TLayoutPointF);
    procedure SetHoveredLinkUrl(const Value: string);
    function TryFindLinkUrl(const Point: TLayoutPointF; out Url: string): Boolean;
    function TryFindWikiLink(const Point: TLayoutPointF; out WikiLink: IMarkdownWikiLink): Boolean;
    procedure SetSyntaxExtensions(const Value: TMarkdownSyntaxExtensions);
    function GetPipeline: IMarkdownPipeline;
    procedure SetPipeline(const Value: IMarkdownPipeline);
    procedure ApplyPipeline;
    procedure UpdateCodeHover(const Point: TLayoutPointF);
    procedure RefreshCodeHover;
    function PointOnCopyButton(const Point: TLayoutPointF): Boolean;
    procedure ClearCodeHover;
    procedure CopyCodeToClipboard(const Text: string);
    procedure SelectForPress(const Point: TLayoutPointF; const X, Y: Integer; const IsDoubleClick: Boolean);
    procedure FinishLinkClick(const X, Y: Integer);
    procedure FinishDisclosureClick(const X, Y: Integer);
    procedure RaiseClick(const Kind: TMarkdownClickKind);
    function GetAutoScroll: Boolean;
    function GetIsAutoScrolling: Boolean;
    function GetSelectedMarkdown: string;
    function GetFormulaCopyText: TMarkdownFormulaCopyText;
    procedure SetFormulaCopyText(const Value: TMarkdownFormulaCopyText);
    procedure PutOnClipboard(const Text: string; const Html: string = ''; const MathML: string = '');
    procedure CopyForShortcut(const Shift: TShiftState);
    function GetZoom: Integer;
    procedure SetZoom(const Value: Integer);
    procedure PaintAutoScrollOrigin;
    procedure SetAutoScroll(const Value: Boolean);
    procedure SetTextRendering(const Value: TMarkdownTextRendering);
    function CanAutoScroll: Boolean;
    procedure AutoScrollBy(const Delta: Single);
    procedure AutoScrollChanged;
    procedure CNKeyDown(var Message: TWMKeyDown); message CN_KEYDOWN;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    procedure WMCaptureChanged(var Message: TMessage); message WM_CAPTURECHANGED;
    procedure HandleCopyFeedbackTimer(Sender: TObject);
    procedure DrawCopyButton(const Painter: IPainter);
    procedure ShowContextMenu(const X, Y: Integer);
    procedure HandleContextItemClick(Sender: TObject);
    function GetContentHeight: Integer;
    function GetScrollOffset: Single;
    function GetDisplayList: IMarkdownDisplayList;
    function GetLayoutCount: Integer;
    function GetPendingImageCount: Integer;
    procedure CollectArrivedImages;
    procedure PlaceArrivedImages;
    procedure DoImagesLoaded;
    function GetText: string;
    procedure SetText(const Value: string);
    procedure SetImages(const Value: TMarkdownViewerImageSettings);
    function IsTextStored: Boolean;
    procedure SetThemePreset(const Value: TMarkdownThemePreset);
    procedure EnsureDesignSample;
    procedure SetTheme(const Value: TMarkdownTheme);
    procedure ApplyScrollBarTheme;
    function GetSelectedText: string;
    procedure WMVScroll(var Message: TWMVScroll); message WM_VSCROLL;
    procedure WMMouseHWheel(var Message: TWMMouseWheel); message WM_MOUSEHWHEEL;
    function ScrollSidewaysAt(const ScreenPoint: TPoint; const Notches: Single): Boolean;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;

  protected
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
    // True while a layout waits for the width or the zoom to settle.
    function IsWaitingToSettle: Boolean;

  public
    constructor Create(Owner: TComponent); override;
    destructor Destroy; override;
    procedure LoadFromFile(const FileName: string);
    procedure LoadFromStream(const Stream: TStream);
    procedure AppendMarkdown(const Markdown: string);
    // Select the next match and scroll it into view; a repeated search moves
    // on and wraps to the first match after the last. FindPrevious walks back.
    // A closed <details> section opens when the match lies inside it.
    function FindText(const Needle: string): Boolean; overload;
    function FindText(const Needle: string; const Options: TMarkdownFindOptions): Boolean; overload;
    function FindPrevious(const Needle: string): Boolean; overload;
    function FindPrevious(const Needle: string; const Options: TMarkdownFindOptions): Boolean; overload;
    function FindMatchCount(const Needle: string): Integer; overload;
    function FindMatchCount(const Needle: string; const Options: TMarkdownFindOptions): Integer; overload;
    // Which match the selection is, counted from 0, for a "3 of 12"; -1 when
    // the selection is not a match.
    function FindMatchIndex(const Needle: string; const Options: TMarkdownFindOptions): Integer;
    // Mark every match until ClearHighlights or an empty needle; the marks
    // follow the document as it changes.
    procedure HighlightMatches(const Needle: string); overload;
    procedure HighlightMatches(const Needle: string; const Options: TMarkdownFindOptions); overload;
    procedure ClearHighlights;
    function HighlightCount: Integer;
    procedure CopySelectionToClipboard;
    procedure CopySelectionAsMarkdown;
    // Scrolls the heading a link like #getting-started points at to the top,
    // opening the closed <details> sections around it.
    // A click on such a link does this itself; OnLinkClick is raised only for
    // an anchor the document does not have.
    function ScrollToAnchor(const Anchor: string): Boolean;
    // The <details> sections the reader opened or closed. They stay so while
    // Text changes, as an editor beside the viewer changes it, and a section
    // keeps its state as long as its summary stays the same. LoadFromFile and
    // LoadFromStream start over. A host that shows several documents in one
    // viewer reads this before it switches and hands it back on return.
    property ToggledSections: TArray<Integer> read GetToggledSections write SetToggledSections;
    // Where a line of Text shows, as the ScrollOffset that brings it to the
    // top, and which line shows at an offset, so an editor beside the viewer
    // can keep both in step. Lines count from 0.
    function SourceLineToScrollOffset(const SourceLine: Integer): Single;
    function ScrollOffsetToSourceLine(const Offset: Single): Integer;
    // The markdown behind the selection: within one line with the markup
    // around it, over several lines whole lines, a table whole.
    property SelectedMarkdown: string read GetSelectedMarkdown;
    procedure SelectAll;
    procedure ClearSelection;
    procedure ZoomIn;
    procedure ZoomOut;
    procedure ResetZoom;
    // Lays the document out again with the same text, keeping the scroll
    // position and the selection, as a width change does: for an extension
    // whose drawing depends on ExtensionData that changed.
    procedure Relayout;
    // Answers the stretch of markdown the selection in the preview was
    // rendered from, so an editor can put its own selection on those same
    // characters before a formatting command runs.
    function TryGetSelectionSourceSegment(out Segment: TMarkdownSegment): Boolean;
    // The document as this viewer shows it, ready to be laid out for paper:
    // the same text, theme, open sections, loaded images and extension data.
    // The caller owns it, and it must not outlive the viewer, whose images it
    // draws.
    function CreatePrintDocument: TMarkdownPrintDocument;
    // Prints the document on the default printer, cut into pages between the
    // lines of text where it can. Title names the job in the print queue.
    procedure Print(const Title: string = '');
    property Theme: TMarkdownTheme read FTheme write SetTheme;
    // What extensions keep for this viewer, each under its own name. A block
    // override reads it from its context, so two viewers that show the same
    // text each keep their own.
    property ExtensionData: IMarkdownExtensionData read GetExtensionData;
    // What Text is parsed with: GitHub Flavored Markdown with SyntaxExtensions
    // on top, unless a pipeline of the application's own is set here; nil goes
    // back to it. Setting SyntaxExtensions afterwards replaces it again.
    property Pipeline: IMarkdownPipeline read GetPipeline write SetPipeline;
    property ContentHeight: Integer read GetContentHeight;
    property ScrollOffset: Single read GetScrollOffset write SetScrollPosition;
    property DisplayList: IMarkdownDisplayList read GetDisplayList;
    // Advances every time the content is laid out again (first width, resize,
    // arriving images, upgrading diagrams), so an attached editor can tell that
    // its scroll mapping went stale.
    property LayoutCount: Integer read GetLayoutCount;
    // How many images of the document are still on their way: downloads, and
    // files that are read in the background. Zero right after the text is set
    // means every image is in and nothing will change the layout later.
    property PendingImageCount: Integer read GetPendingImageCount;
    property SelectedText: string read GetSelectedText;
    property IsAutoScrolling: Boolean read GetIsAutoScrolling;

  published
    property Text: string read GetText write SetText stored IsTextStored;
    property ThemePreset: TMarkdownThemePreset read FThemePreset write SetThemePreset
      default TMarkdownThemePreset.Light;
    property Images: TMarkdownViewerImageSettings read FImages write SetImages;
    // A middle click scrolls the content by the distance of the pointer from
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
    property OnLinkClick: TMarkdownLinkClickEvent read FOnLinkClick write FOnLinkClick;
    // Raised for a click on a wiki link instead of OnLinkClick. Left
    // unassigned, the click raises OnLinkClick with the destination of the
    // link, as for any other link.
    property OnWikiLinkClick: TMarkdownWikiLinkClickEvent read FOnWikiLinkClick write FOnWikiLinkClick;
    property OnLinkHover: TMarkdownLinkHoverEvent read FOnLinkHover write FOnLinkHover;
    property OnResolveImage: TMarkdownResolveImageEvent read FOnResolveImage write FOnResolveImage;
    property OnRemoteImageRequest: TMarkdownRemoteImageEvent read FOnRemoteImageRequest
      write FOnRemoteImageRequest;
    property OnScroll: TNotifyEvent read FOnScroll write FOnScroll;
    // Fired on the main thread when the last image that was still on its way
    // has arrived or failed and the document is laid out with it. Not fired
    // for a document whose PendingImageCount was zero from the start.
    property OnImagesLoaded: TNotifyEvent read FOnImagesLoaded write FOnImagesLoaded;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnAutoScrollChange: TNotifyEvent read FOnAutoScrollChange write FOnAutoScrollChange;
    // In percent: every font, spacing and image grows with it. Ctrl+wheel and
    // Ctrl+Plus/Minus step through the levels browsers use, Ctrl+0 resets it.
    property Zoom: Integer read GetZoom write SetZoom default TMarkdownZoom.DefaultPercent;
    property OnZoomChange: TNotifyEvent read FOnZoomChange write FOnZoomChange;
    // Offers Copy as Markdown on the context menu and Ctrl+Shift+C. Off, the
    // menu leaves the entry out and Ctrl+Shift+C copies plain text, for an
    // application that keeps the source to itself.
    property CopyAsMarkdown: Boolean read FCopyAsMarkdown write FCopyAsMarkdown default True;
    // Syntax on top of GitHub Flavored Markdown, each off unless named here:
    // WikiLinks reads [[target]] and [[target|text]] as links; FrontMatter
    // shows the YAML between two lines --- at the top as a block of
    // properties.
    property SyntaxExtensions: TMarkdownSyntaxExtensions read FSyntaxExtensions write SetSyntaxExtensions
      default [];
    // How a whole formula copies as text: as its TeX between dollar signs, or
    // Readable, as text a reader takes in without knowing TeX: UnicodeMath,
    // as Word copies an equation, and a formula that is a table as its cells.
    // Copy as Markdown copies the source either way.
    property FormulaCopyText: TMarkdownFormulaCopyText read GetFormulaCopyText write SetFormulaCopyText
      default TMarkdownFormulaCopyText.TeX;
    // DirectWrite draws emoji in colour, Gdi draws them in one colour. Widths
    // differ slightly where DirectWrite kerns; line heights are the same in both.
    property TextRendering: TMarkdownTextRendering read FTextRendering write SetTextRendering
      default TMarkdownTextRendering.DirectWrite;
    property OnExtensionError: TMarkdownExtensionErrorEvent read FOnExtensionError write FOnExtensionError;
  end;

implementation

uses
  Markdown4D.Math.Font,
  Markdown4D.Consts,
  Markdown4D.DesignSample,
  System.Math,
  System.UITypes,
  System.IOUtils,
  Vcl.Forms,
  Vcl.Printers,
  Vcl.Imaging.pngimage,
  Vcl.Imaging.jpeg,
  Vcl.Imaging.GIFImg,
  Vcl.Themes,
  Markdown4D.Image.Svg.Native,
  Markdown4D.Vcl.ImageDecoder,
  Markdown4D.Layout.Defaults,
  Markdown4D.Layout.KeyConvention,
  Markdown4D,
  Markdown4D.Layout.HitTest,
  Markdown4D.Layout.Renderer,
  Markdown4D.Viewer.Clipboard,
  Markdown4D.Viewer.Shared,
  Markdown4D.Vcl.Clipboard,
  Markdown4D.Vcl.ScrollBarTheme;


class constructor TMarkdownViewer.Create;
begin
  TCustomStyleEngine.RegisterStyleHook(TMarkdownViewer, TScrollingStyleHook);
end;

constructor TMarkdownViewer.Create(Owner: TComponent);
begin
  inherited Create(Owner);

  TMarkdownMathFont.EnsureInstalled;

  FLifetime := TMarkdownViewerLifetime.Create;

  // The control decides itself which release is a click; see RaiseClick.
  ControlStyle := ControlStyle + [csOpaque] - [csClickEvents];
  Width := DefaultControlWidth;
  Height := DefaultControlHeight;
  TabStop := True;

  FImages := TMarkdownViewerImageSettings.Create;
  FTheme := TMarkdownTheme.CreateLight;
  FOwnsTheme := True;
  FLoadedImages := TObjectDictionary<string, TGraphic>.Create([doOwnsValues]);
  FRequestedImageSources := TDictionary<string, Boolean>.Create;
  FImageDownloader := TMarkdownImageDownloader.Create(HandleImageDataArrived, HandleImageDownloadFailed);
  FImageDownloader.OnAddressAllowed := AllowsRemoteImage;

  FMeasureBitmap := TBitmap.Create;
  FMeasureBitmap.SetSize(1, 1);
  FTextRendering := TMarkdownTextRendering.DirectWrite;
  FDirectWriteText := TMarkdownDirectWriteText.Create;
  FMeasurePainter := TMarkdownVclPainter.Create(FMeasureBitmap.Canvas, ContentPixelsPerInch, FTextRendering,
                                                FDirectWriteText);
  FMeasurePainterLifetime := FMeasurePainter;
  FModel := TMarkdownViewerModel.Create(FTheme, FMeasurePainterLifetime);
  FModel.OnExtensionError := HandleModelExtensionError;

  FBuffer := TBitmap.Create;

  FFlushTimer := TTimer.Create(Self);
  FFlushTimer.Enabled := False;
  FFlushTimer.Interval := FlushTimerIntervalMilliseconds;
  FFlushTimer.OnTimer := HandleFlushTimer;

  FResizeTimer := TTimer.Create(Self);
  FResizeTimer.Enabled := False;
  FResizeTimer.Interval := TMarkdownResizePacer.SettleMilliseconds;
  FResizeTimer.OnTimer := HandleResizeTimer;

  FPendingZoom := TMarkdownZoom.DefaultPercent;
  FCopyAsMarkdown := True;
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Enabled := False;
  FZoomTimer.Interval := TMarkdownResizePacer.SettleMilliseconds;
  FZoomTimer.OnTimer := HandleZoomTimer;

  FCopyFeedbackTimer := TTimer.Create(Self);
  FCopyFeedbackTimer.Enabled := False;
  FCopyFeedbackTimer.Interval := CopyFeedbackMilliseconds;
  FCopyFeedbackTimer.OnTimer := HandleCopyFeedbackTimer;

  FAutoScroller := TMarkdownVclAutoScroller.Create(Self, Self);

  TMarkdownViewerShared.RegisterDefaultHighlighters;
end;

function TMarkdownViewer.InvokeOnMainThread(const Action: TThreadProcedure): Boolean;
begin
  if GetCurrentThreadId = MainThreadID then
  begin
    Result := False;
    Exit;
  end;

  const Lifetime = FLifetime;
  TThread.Queue(nil,
    procedure
    begin
      if Lifetime.IsAlive then
        Action();
    end);
  Result := True;
end;

class destructor TMarkdownViewer.Destroy;
begin
  TCustomStyleEngine.UnRegisterStyleHook(TMarkdownViewer, TScrollingStyleHook);
end;

destructor TMarkdownViewer.Destroy;
begin
  FAutoScroller.Free;
  FLifetime.Shutdown;
  FImageDownloader.Free;
  FRequestedImageSources.Free;
  FModel.Free;
  FMeasurePainter := nil;
  FMeasurePainterLifetime := nil;
  FDirectWriteText.Free;
  FMeasureBitmap.Free;
  FBuffer.Free;
  FLoadedImages.Free;
  if FOwnsTheme then
    FTheme.Free;
  FImages.Free;

  inherited Destroy;
end;

procedure TMarkdownViewer.LoadFromFile(const FileName: string);
begin
  FDocumentFolder := TPath.GetDirectoryName(TPath.GetFullPath(FileName));

  const Reader = TStreamReader.Create(FileName, True);
  try
    FModel.ResetDisclosures;
    Text := Reader.ReadToEnd;
  finally
    Reader.Free;
  end;
end;

procedure TMarkdownViewer.LoadFromStream(const Stream: TStream);
begin
  const Reader = TStreamReader.Create(Stream, True);
  try
    FModel.ResetDisclosures;
    Text := Reader.ReadToEnd;
  finally
    Reader.Free;
  end;
end;

procedure TMarkdownViewer.AppendMarkdown(const Markdown: string);
begin
  if InvokeOnMainThread(
    procedure
    begin
      AppendMarkdown(Markdown);
    end) then
    Exit;

  FModel.AppendMarkdown(Markdown, Int64(GetTickCount64));
  FFlushTimer.Enabled := True;
end;

procedure TMarkdownViewer.HandleModelExtensionError(const Sender: TObject; const Extension: string;
  const Error: Exception);
begin
  if Assigned(FOnExtensionError) then
    FOnExtensionError(Self, Extension, Error);
end;

procedure TMarkdownViewer.HandleFlushTimer(Sender: TObject);
begin
  const Flushed = FModel.TryFlush(Int64(GetTickCount64));
  if Flushed then
  begin
    if FModel.ShouldAutoFollow then
      ScrollToBottom;
    ResolvePendingImages;
    RefreshCodeHover;
    UpdateScrollBar;
    Invalidate;
  end;

  if not FModel.IsDirty then
    FFlushTimer.Enabled := False;
end;

function TMarkdownViewer.FindText(const Needle: string): Boolean;
begin
  Result := FindText(Needle, Default(TMarkdownFindOptions));
end;

function TMarkdownViewer.FindText(const Needle: string; const Options: TMarkdownFindOptions): Boolean;
begin
  const LayoutsBefore = FModel.LayoutCount;
  var Match: TMarkdownFoundRange;
  Result := FModel.TrySelectNextMatch(Needle, Options, Match);

  const OpenedSections = (FModel.LayoutCount <> LayoutsBefore);
  if OpenedSections then
    ShowChangedSections;

  if Result then
    ScrollToMatch(Match);
end;

function TMarkdownViewer.FindPrevious(const Needle: string): Boolean;
begin
  Result := FindPrevious(Needle, Default(TMarkdownFindOptions));
end;

function TMarkdownViewer.FindPrevious(const Needle: string; const Options: TMarkdownFindOptions): Boolean;
begin
  const LayoutsBefore = FModel.LayoutCount;
  var Match: TMarkdownFoundRange;
  Result := FModel.TrySelectPreviousMatch(Needle, Options, Match);

  const OpenedSections = (FModel.LayoutCount <> LayoutsBefore);
  if OpenedSections then
    ShowChangedSections;

  if Result then
    ScrollToMatch(Match);
end;

procedure TMarkdownViewer.ScrollToMatch(const Match: TMarkdownFoundRange);
begin
  var Offset: Single;
  if FModel.TryGetScrollTarget(Match, Offset) then
    SetScrollPosition(Offset)
  else
    Invalidate;
end;

function TMarkdownViewer.FindMatchCount(const Needle: string): Integer;
begin
  Result := FindMatchCount(Needle, Default(TMarkdownFindOptions));
end;

function TMarkdownViewer.FindMatchCount(const Needle: string; const Options: TMarkdownFindOptions): Integer;
begin
  Result := FModel.MatchCount(Needle, Options);
end;

function TMarkdownViewer.FindMatchIndex(const Needle: string; const Options: TMarkdownFindOptions): Integer;
begin
  Result := FModel.MatchIndex(Needle, Options);
end;

procedure TMarkdownViewer.HighlightMatches(const Needle: string);
begin
  HighlightMatches(Needle, Default(TMarkdownFindOptions));
end;

procedure TMarkdownViewer.HighlightMatches(const Needle: string; const Options: TMarkdownFindOptions);
begin
  FModel.HighlightMatches(Needle, Options);
  Invalidate;
end;

procedure TMarkdownViewer.ClearHighlights;
begin
  FModel.ClearHighlights;
  Invalidate;
end;

function TMarkdownViewer.HighlightCount: Integer;
begin
  Result := FModel.HighlightCount;
end;

procedure TMarkdownViewer.CopySelectionToClipboard;
begin
  PutOnClipboard(FModel.SelectedText, FModel.SelectedHtml, FModel.SelectedMathML);
end;

procedure TMarkdownViewer.CopySelectionAsMarkdown;
begin
  PutOnClipboard(FModel.SelectedMarkdown);
end;

function TMarkdownViewer.GetSelectedMarkdown: string;
begin
  Result := FModel.SelectedMarkdown;
end;

function TMarkdownViewer.GetFormulaCopyText: TMarkdownFormulaCopyText;
begin
  Result := FModel.FormulaCopyText;
end;

procedure TMarkdownViewer.SetFormulaCopyText(const Value: TMarkdownFormulaCopyText);
begin
  FModel.FormulaCopyText := Value;
end;

// Ctrl+Shift+C copies the markdown, unless the application keeps the source
// to itself; then it copies plain text as Ctrl+C does.
procedure TMarkdownViewer.CopyForShortcut(const Shift: TShiftState);
begin
  const WantsMarkdown = ((ssShift in Shift) and FCopyAsMarkdown);
  if WantsMarkdown then
    CopySelectionAsMarkdown
  else
    CopySelectionToClipboard;
end;

// Formulas go on the clipboard as MathML, in HTML and on their own, next to
// the text: Word and LibreOffice paste them as equations, every other program
// takes the text.
procedure TMarkdownViewer.PutOnClipboard(const Text: string; const Html: string; const MathML: string);
begin
  if Text = '' then
    Exit;

  const HasMath = ((Html <> '') or (MathML <> ''));
  const IsPutWithMath = (HasMath and TMarkdownMathClipboard.TryPutTextWithMath(Text, Html, MathML));
  if IsPutWithMath then
    Exit;

  TMarkdownVclClipboard.TryWriteText(Text);
end;

procedure TMarkdownViewer.SelectAll;
begin
  if FModel.SelectAll then
    Invalidate;
end;

procedure TMarkdownViewer.ClearSelection;
begin
  FModel.ClearSelection;
  Invalidate;
end;

procedure TMarkdownViewer.ShowContextMenu(const X, Y: Integer);
begin
  // A menu assigned by the host wins; the built-in one is the fallback.
  if PopupMenu <> nil then
    Exit;

  if FContextMenu = nil then
    FContextMenu := TPopupMenu.Create(Self);

  FContextMenu.Items.Clear;

  for var Item in TMarkdownViewerContextMenu.Build(FModel, FCopyAsMarkdown, TMarkdownKeyConvention.Windows) do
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

procedure TMarkdownViewer.HandleContextItemClick(Sender: TObject);
begin
  const Command = TViewerContextCommand((Sender as TMenuItem).Tag);

  if TMarkdownViewerContextMenu.Execute(FModel, Command) then
  begin
    Invalidate;
    Exit;
  end;

  case Command of
    TViewerContextCommand.Copy           : CopySelectionToClipboard;
    TViewerContextCommand.CopyAsMarkdown : CopySelectionAsMarkdown;
  else
    raise ENotSupportedException.CreateFmt('Unhandled context command: %d', [Ord(Command)]);
  end;
end;

procedure TMarkdownViewer.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);

  Params.Style := Params.Style or WS_VSCROLL;
end;

procedure TMarkdownViewer.CreateWnd;
begin
  inherited CreateWnd;

  EnsureDesignSample;

  ApplyViewportNow;
  ResolvePendingImages;
  UpdateScrollBar;
  ApplyScrollBarTheme;
end;

procedure TMarkdownViewer.Resize;
begin
  inherited Resize;

  ApplyViewport;
  ResolvePendingImages;
  UpdateScrollBar;
  Invalidate;
end;

procedure TMarkdownViewer.ApplyViewport;
begin
  const IsNewWidth = (ClientWidth <> FAppliedWidth);
  const ReflowsNow = ((not IsNewWidth) or
                      FVerticalScrollBar.IsChanging or
                      FResizePacer.TryReflowNow(GetTickCount64, FModel.LastLayoutMilliseconds));
  if ReflowsNow then
  begin
    ApplyViewportNow;
    Exit;
  end;

  FModel.SetViewport(FAppliedWidth, ClientHeight);
  FResizeTimer.Enabled := False;
  FResizeTimer.Enabled := True;
end;

procedure TMarkdownViewer.ApplyViewportNow;
begin
  FResizeTimer.Enabled := False;
  FAppliedWidth := ClientWidth;
  FModel.SetViewport(ClientWidth, ClientHeight);
end;

procedure TMarkdownViewer.HandleResizeTimer(Sender: TObject);
begin
  if not FResizePacer.TryFlush(GetTickCount64, TMarkdownPointer.IsPrimaryButtonDown) then
    Exit;

  ApplyViewportNow;
  ResolvePendingImages;
  UpdateScrollBar;
  Invalidate;
end;

function TMarkdownViewer.IsWaitingToSettle: Boolean;
begin
  Result := (FResizeTimer.Enabled or FZoomTimer.Enabled);
end;

procedure TMarkdownViewer.ChangeScale(Multiplier, Divider: Integer; IsDpiChange: Boolean);
begin
  inherited ChangeScale(Multiplier, Divider, IsDpiChange);

  FMeasurePainter.PixelsPerInch := ContentPixelsPerInch;
  FModel.RefreshLayout;
  UpdateScrollBar;
  Invalidate;
end;

procedure TMarkdownViewer.Paint;
begin
  EnsureDesignSample;
  EnsureBufferSize;
  RenderToBuffer;
  PaintAutoScrollOrigin;
  Canvas.Draw(0, 0, FBuffer);
end;

procedure TMarkdownViewer.PaintAutoScrollOrigin;
begin
  if not FAutoScroller.IsActive then
    Exit;

  const Painter: IPainter = TMarkdownVclPainter.Create(FBuffer.Canvas, CurrentPPI, FTextRendering, FDirectWriteText);
  FAutoScroller.PaintOrigin(Painter, FTheme.BackgroundColor, FTheme.TextColor);
end;

procedure TMarkdownViewer.EnsureDesignSample;
begin
  if not (csDesigning in ComponentState) then
    Exit;

  if FDesignSampleActive then
    Exit;

  if FModel.FullText <> '' then
    Exit;

  FDesignSampleActive := True;
  FModel.Text := TMarkdownDesignSample.Markdown;
  UpdateScrollBar;
end;

procedure TMarkdownViewer.EnsureBufferSize;
begin
  const BufferWidth = Max(1, ClientWidth);
  const BufferHeight = Max(1, ClientHeight);
  const SizeChanged = (FBuffer.Width <> BufferWidth) or (FBuffer.Height <> BufferHeight);
  if SizeChanged then
    FBuffer.SetSize(BufferWidth, BufferHeight);
end;

procedure TMarkdownViewer.RenderToBuffer;
begin
  const Painter = TMarkdownVclPainter.Create(FBuffer.Canvas, ContentPixelsPerInch, FTextRendering,
                                             FDirectWriteText);
  const PainterLifetime: IPainter = Painter;
  Painter.ImageResolver := ResolveLoadedImage;
  Painter.BrokenImageQuery := IsImageBroken;

  const ScrollY = Round(FModel.ScrollOffset);
  SetWindowOrgEx(FBuffer.Canvas.Handle, 0, ScrollY, nil);
  try
    const Viewport = TLayoutRectF.Create(0, ScrollY, ClientWidth, ScrollY + ClientHeight);
    TMarkdownDisplayListRenderer.Render(FModel.DisplayList, PainterLifetime, Viewport, FTheme.BackgroundColor);

    for var MatchRect in FModel.HighlightRectsWithin(Viewport) do
    begin
      PainterLifetime.FillRect(MatchRect, MatchFillColor);
    end;

    for var SelectionRect in FModel.SelectionRects do
    begin
      PainterLifetime.FillRect(SelectionRect, SelectionFillColor);
    end;

    if FCodeHoverActive then
      DrawCopyButton(PainterLifetime);
  finally
    SetWindowOrgEx(FBuffer.Canvas.Handle, 0, 0, nil);
  end;
end;

function TMarkdownViewer.ResolveLoadedImage(const Source: string): TGraphic;
begin
  if not FLoadedImages.TryGetValue(Source, Result) then
    Result := nil;
end;

function TMarkdownViewer.IsImageBroken(const Source: string): Boolean;
begin
  Result := FModel.ImageSlotState(Source) = TMarkdownImageSlotState.Failed;
end;

procedure TMarkdownViewer.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);

  FClickGesture.PressElsewhere;
  if FAutoScroller.TryHandlePress(Button, X, Y) then
    Exit;

  if Button = TMouseButton.mbRight then
  begin
    if CanFocus then
      SetFocus;

    ShowContextMenu(X, Y);
    Exit;
  end;

  if Button <> TMouseButton.mbLeft then
    Exit;

  if CanFocus then
    SetFocus;

  const Point = ContentPointOf(X, Y);
  if FModel.TryBeginScrollerDrag(Point) then
  begin
    Invalidate;
    Exit;
  end;

  if PointOnCopyButton(Point) then
  begin
    CopyCodeToClipboard(FCodeHoverText);
    FCopyFeedback := True;
    FCopyFeedbackTimer.Enabled := False;
    FCopyFeedbackTimer.Enabled := True;
    Invalidate;
    Exit;
  end;

  if TryFindLinkUrl(Point, FPressedLinkUrl) then
    Exit;

  FPressedLinkUrl := '';
  FHasPressedDisclosure := FModel.TryGetDisclosureAt(Point, FPressedDisclosureKey);
  if FHasPressedDisclosure then
    Exit;

  FSelecting := True;
  SelectForPress(Point, X, Y, ssDouble in Shift);
  Invalidate;
end;

procedure TMarkdownViewer.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
begin
  if FAutoScroller.TakeSuppressedMenu then
  begin
    Handled := True;
    Exit;
  end;

  inherited DoContextPopup(MousePos, Handled);
end;

// Windows reports a double click but not a third one; the counter takes the
// user's double-click time and distance to recognise it.
procedure TMarkdownViewer.SelectForPress(const Point: TLayoutPointF; const X, Y: Integer;
  const IsDoubleClick: Boolean);
begin
  const Tolerance = Max(GetSystemMetrics(SM_CXDOUBLECLK), GetSystemMetrics(SM_CYDOUBLECLK)) / 2;
  const ClickCount = FClickCounter.RegisterPress(GetTickCount64, X, Y, IsDoubleClick, GetDoubleClickTime,
    Tolerance);

  FClickGesture.PressInText(X, Y, ClickCount);

  if ClickCount = TMarkdownClickCounter.TripleClick then
    FModel.SelectLineAt(Point)
  else if ClickCount = TMarkdownClickCounter.DoubleClick then
    FModel.SelectWordAt(Point)
  else
    FModel.SetSelectionAnchor(Point);
end;

procedure TMarkdownViewer.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);

  FLastMousePoint := Point(X, Y);
  FHasLastMousePoint := True;

  if FAutoScroller.IsActive then
  begin
    FAutoScroller.HandleMove(X, Y);
    Exit;
  end;

  const ContentPoint = ContentPointOf(X, Y);
  if FModel.IsDraggingScroller then
  begin
    FModel.DragScrollerThumb(ContentPoint);
    Invalidate;
    Exit;
  end;

  if FSelecting then
  begin
    FModel.SetSelectionExtent(ContentPoint);
    Invalidate;
    Exit;
  end;

  UpdateCodeHover(ContentPoint);
  if PointOnCopyButton(ContentPoint) then
  begin
    Cursor := crHandPoint;
    Exit;
  end;

  UpdateHoverCursor(ContentPoint);
end;

procedure TMarkdownViewer.RefreshCodeHover;
begin
  if not FHasLastMousePoint then
    Exit;

  UpdateCodeHover(ContentPointOf(FLastMousePoint.X, FLastMousePoint.Y));
end;

procedure TMarkdownViewer.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);

  if Button = TMouseButton.mbMiddle then
  begin
    FAutoScroller.HandleMiddleUp;
    Exit;
  end;

  if Button <> TMouseButton.mbLeft then
    Exit;

  const ClickKind = FClickGesture.Release(X, Y, Mouse.DragThreshold);

  if FModel.IsDraggingScroller then
  begin
    FModel.EndScrollerDrag;
    Exit;
  end;

  if FSelecting then
  begin
    FSelecting := False;
  end
  else
  begin
    FinishLinkClick(X, Y);
    FinishDisclosureClick(X, Y);
  end;

  RaiseClick(ClickKind);
end;

procedure TMarkdownViewer.FinishLinkClick(const X, Y: Integer);
begin
  if FPressedLinkUrl = '' then
    Exit;

  const PressedUrl = FPressedLinkUrl;
  FPressedLinkUrl := '';

  var ReleasedUrl: string;
  const IsSameLink = TryFindLinkUrl(ContentPointOf(X, Y), ReleasedUrl) and (ReleasedUrl = PressedUrl);
  if not IsSameLink then
    Exit;

  const IsFollowedHere = (PressedUrl.StartsWith(AnchorMark) and ScrollToAnchor(PressedUrl));
  if IsFollowedHere then
    Exit;

  const ReleasePoint = ContentPointOf(X, Y);
  var WikiLink: IMarkdownWikiLink;
  const IsWikiLinkClick = (Assigned(FOnWikiLinkClick) and TryFindWikiLink(ReleasePoint, WikiLink));
  if IsWikiLinkClick then
  begin
    FOnWikiLinkClick(Self, WikiLink.Target, WikiLink.Heading);
    Exit;
  end;

  if Assigned(FOnLinkClick) then
    FOnLinkClick(Self, PressedUrl);
end;

function TMarkdownViewer.TryFindWikiLink(const Point: TLayoutPointF; out WikiLink: IMarkdownWikiLink): Boolean;
begin
  WikiLink := nil;
  if FModel.DisplayList = nil then
  begin
    Result := False;
    Exit;
  end;

  var Link: IMarkdownLink;
  Result := (TMarkdownHitTester.TryFindLink(FModel.DisplayList, Point, Link) and
             Supports(Link, IMarkdownWikiLink, WikiLink));
end;

// Setting it always takes over from a pipeline of the application's own, also
// when the set does not change, so the last of the two properties set wins.
procedure TMarkdownViewer.SetSyntaxExtensions(const Value: TMarkdownSyntaxExtensions);
begin
  if InvokeOnMainThread(
    procedure
    begin
      SetSyntaxExtensions(Value);
    end) then
    Exit;

  FSyntaxExtensions := Value;
  FOwnPipeline := nil;
  ApplyPipeline;
end;

function TMarkdownViewer.GetPipeline: IMarkdownPipeline;
begin
  Result := FModel.Pipeline;
end;

procedure TMarkdownViewer.SetPipeline(const Value: IMarkdownPipeline);
begin
  if InvokeOnMainThread(
    procedure
    begin
      SetPipeline(Value);
    end) then
    Exit;

  FOwnPipeline := Value;
  ApplyPipeline;
end;

procedure TMarkdownViewer.ApplyPipeline;
begin
  var TextPipeline := FOwnPipeline;

  const UsesSyntaxExtensions = (TextPipeline = nil);
  if UsesSyntaxExtensions then
    TextPipeline := TMarkdown.PipelineFor(TMarkdownDialect.Gfm, FSyntaxExtensions);

  ClearCodeHover;
  FModel.Pipeline := TextPipeline;
  ResolvePendingImages;
  UpdateScrollBar;
  Invalidate;
end;

procedure TMarkdownViewer.FinishDisclosureClick(const X, Y: Integer);
begin
  if not FHasPressedDisclosure then
    Exit;

  FHasPressedDisclosure := False;

  var ReleasedKey: Integer;
  const IsSameDisclosure = (FModel.TryGetDisclosureAt(ContentPointOf(X, Y), ReleasedKey) and
                            (ReleasedKey = FPressedDisclosureKey));
  if not IsSameDisclosure then
    Exit;

  FModel.ToggleDisclosure(FPressedDisclosureKey);
  ShowChangedSections;
end;

function TMarkdownViewer.GetToggledSections: TArray<Integer>;
begin
  Result := FModel.ToggledDisclosures;
end;

function TMarkdownViewer.GetExtensionData: IMarkdownExtensionData;
begin
  Result := FModel.ExtensionData;
end;

procedure TMarkdownViewer.SetToggledSections(const Value: TArray<Integer>);
begin
  FModel.ToggledDisclosures := Value;
  ShowChangedSections;
end;

procedure TMarkdownViewer.ShowChangedSections;
begin
  ResolvePendingImages;
  RefreshCodeHover;
  UpdateScrollBar;
  Invalidate;
end;

function TMarkdownViewer.SourceLineToScrollOffset(const SourceLine: Integer): Single;
begin
  Result := FModel.SourceLineToScrollOffset(SourceLine);
end;

function TMarkdownViewer.ScrollOffsetToSourceLine(const Offset: Single): Integer;
begin
  Result := FModel.ScrollOffsetToSourceLine(Offset);
end;

function TMarkdownViewer.ScrollToAnchor(const Anchor: string): Boolean;
begin
  if FModel.RevealAnchor(Anchor) then
    ShowChangedSections;

  var Offset: Single;
  Result := FModel.TryGetAnchorOffset(Anchor, Offset);
  if Result then
    SetScrollPosition(Offset);
end;

// Raised last, once the press is fully handled, so a handler may open a modal
// window or free the form.
procedure TMarkdownViewer.RaiseClick(const Kind: TMarkdownClickKind);
begin
  case Kind of
    TMarkdownClickKind.None        : ;
    TMarkdownClickKind.Click       : Click;
    TMarkdownClickKind.DoubleClick : DblClick;
  else
    raise ENotSupportedException.CreateFmt('Unhandled click kind: %d', [Ord(Kind)]);
  end;
end;

function TMarkdownViewer.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Result := True;
    Exit;
  end;

  // Shift turns the wheel sideways over a formula wider than the column, as
  // in a browser.
  if (ssShift in Shift) and ScrollSidewaysAt(MousePos, -WheelDelta / WHEEL_DELTA) then
  begin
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

  // Content that already fits has nothing to scroll; leaving the wheel
  // unhandled lets a surrounding scroll box move the viewer itself instead.
  const CanScroll = ContentHeight > ClientHeight;
  if not CanScroll then
  begin
    Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
    Exit;
  end;

  const Notches = WheelDelta / WHEEL_DELTA;
  SetScrollPosition(FModel.ScrollOffset - (Notches * WheelLinesPerNotch * LineScrollAmount));

  Result := True;
end;

procedure TMarkdownViewer.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Key := 0;
    Exit;
  end;

  inherited KeyDown(Key, Shift);

  const IsZoomKey = ((ssCtrl in Shift) and TryHandleZoomKey(Key));
  if IsZoomKey then
  begin
    Key := 0;
    Exit;
  end;

  case Key of
    VK_UP:
      SetScrollPosition(FModel.ScrollOffset - LineScrollAmount);
    VK_DOWN:
      SetScrollPosition(FModel.ScrollOffset + LineScrollAmount);
    VK_PRIOR:
      SetScrollPosition(FModel.ScrollOffset - ClientHeight);
    VK_NEXT:
      SetScrollPosition(FModel.ScrollOffset + ClientHeight);
    VK_HOME:
      SetScrollPosition(0);
    VK_END:
      ScrollToBottom;
    Ord('A'):
      if ssCtrl in Shift then
        SelectAll;
    Ord('C'):
      if ssCtrl in Shift then
        CopyForShortcut(Shift);
    VK_INSERT:
      begin
        const IsCopyKey = (Shift * [ssShift, ssCtrl, ssAlt] = [ssCtrl]);
        if IsCopyKey then
          CopySelectionToClipboard;
      end;
  end;
end;

function TMarkdownViewer.GetAutoScroll: Boolean;
begin
  Result := FAutoScroller.Enabled;
end;

function TMarkdownViewer.GetZoom: Integer;
begin
  Result := FPendingZoom;
end;

procedure TMarkdownViewer.SetZoom(const Value: Integer);
begin
  FPendingZoom := TMarkdownZoom.Clamp(Value);
  ApplyZoomNow;
end;

procedure TMarkdownViewer.ZoomIn;
begin
  StepZoom(TMarkdownZoom.StepIn(FPendingZoom));
end;

procedure TMarkdownViewer.ZoomOut;
begin
  StepZoom(TMarkdownZoom.StepOut(FPendingZoom));
end;

procedure TMarkdownViewer.ResetZoom;
begin
  StepZoom(TMarkdownZoom.DefaultPercent);
end;

procedure TMarkdownViewer.Relayout;
begin
  FModel.RefreshLayout;
  ResolvePendingImages;
  UpdateScrollBar;
  Invalidate;
end;

// A slow document waits until the wheel rests, so turning it several notches
// lays the document out once.
procedure TMarkdownViewer.StepZoom(const Percent: Integer);
begin
  FPendingZoom := TMarkdownZoom.Clamp(Percent);

  if FZoomPacer.TryReflowNow(GetTickCount64, FModel.LastLayoutMilliseconds) then
  begin
    ApplyZoomNow;
    Exit;
  end;

  FZoomTimer.Enabled := False;
  FZoomTimer.Enabled := True;
end;

procedure TMarkdownViewer.ApplyZoomNow;
begin
  FZoomTimer.Enabled := False;

  const IsChange = (FModel.Zoom <> FPendingZoom);
  if not IsChange then
    Exit;

  FModel.Zoom := FPendingZoom;
  UpdateScrollBar;
  Invalidate;

  if Assigned(FOnZoomChange) then
    FOnZoomChange(Self);
end;

procedure TMarkdownViewer.HandleZoomTimer(Sender: TObject);
begin
  if FZoomPacer.TryFlush(GetTickCount64, False) then
    ApplyZoomNow;
end;

function TMarkdownViewer.TryHandleZoomKey(const Key: Word): Boolean;
begin
  Result := True;

  case TMarkdownZoom.ActionOfKey(Key) of
    TMarkdownZoomAction.StepIn  : ZoomIn;
    TMarkdownZoomAction.StepOut : ZoomOut;
    TMarkdownZoomAction.Reset   : ResetZoom;
  else
    Result := False;
  end;
end;

function TMarkdownViewer.GetIsAutoScrolling: Boolean;
begin
  Result := FAutoScroller.IsActive;
end;

procedure TMarkdownViewer.SetAutoScroll(const Value: Boolean);
begin
  FAutoScroller.Enabled := Value;
end;

procedure TMarkdownViewer.SetTextRendering(const Value: TMarkdownTextRendering);
begin
  if Value = FTextRendering then
    Exit;

  FTextRendering := Value;
  FMeasurePainter.TextRendering := Value;
  FModel.RefreshLayout;
  UpdateScrollBar;
  Invalidate;
end;

function TMarkdownViewer.CanAutoScroll: Boolean;
begin
  Result := (ContentHeight > ClientHeight);
end;

procedure TMarkdownViewer.AutoScrollBy(const Delta: Single);
begin
  SetScrollPosition(FModel.ScrollOffset + Delta);
end;

procedure TMarkdownViewer.AutoScrollChanged;
begin
  Invalidate;

  if Assigned(FOnAutoScrollChange) then
    FOnAutoScrollChange(Self);
end;

// The message loop sends a key here before menu and action shortcuts and before
// the form's KeyPreview, so the key that ends autoscroll reaches none of them.
procedure TMarkdownViewer.CNKeyDown(var Message: TWMKeyDown);
begin
  if FAutoScroller.IsActive then
  begin
    FAutoScroller.Stop;
    Message.Result := 1;
    Exit;
  end;

  inherited;
end;

procedure TMarkdownViewer.WMKillFocus(var Message: TWMKillFocus);
begin
  inherited;

  FAutoScroller.Stop;
end;

// Another window taking the mouse ends autoscroll; releasing it ourselves on
// stop arrives here too and finds nothing left to stop.
procedure TMarkdownViewer.WMCaptureChanged(var Message: TMessage);
begin
  inherited;

  if HWND(Message.LParam) <> Handle then
    FAutoScroller.Stop;
end;

procedure TMarkdownViewer.WMVScroll(var Message: TWMVScroll);
begin
  case Message.ScrollCode of
    SB_LINEUP:
      SetScrollPosition(FModel.ScrollOffset - LineScrollAmount);
    SB_LINEDOWN:
      SetScrollPosition(FModel.ScrollOffset + LineScrollAmount);
    SB_PAGEUP:
      SetScrollPosition(FModel.ScrollOffset - ClientHeight);
    SB_PAGEDOWN:
      SetScrollPosition(FModel.ScrollOffset + ClientHeight);
    SB_TOP:
      SetScrollPosition(0);
    SB_BOTTOM:
      ScrollToBottom;
    SB_THUMBPOSITION, SB_THUMBTRACK:
      begin
        var Info := Default(TScrollInfo);
        Info.cbSize := SizeOf(Info);
        Info.fMask := SIF_TRACKPOS;
        if GetScrollInfo(Handle, SB_VERT, Info) then
          SetScrollPosition(Info.nTrackPos);
      end;
  end;

  Message.Result := 0;
end;

procedure TMarkdownViewer.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TMarkdownViewer.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  Message.Result := DLGC_WANTARROWS;
end;

// A tilt of the wheel or a sideways swipe on a touchpad.
procedure TMarkdownViewer.WMMouseHWheel(var Message: TWMMouseWheel);
begin
  if ScrollSidewaysAt(Point(Message.XPos, Message.YPos), Message.WheelDelta / WHEEL_DELTA) then
  begin
    Message.Result := 1;
    Exit;
  end;

  inherited;
end;

function TMarkdownViewer.ScrollSidewaysAt(const ScreenPoint: TPoint; const Notches: Single): Boolean;
begin
  const ClientPoint = ScreenToClient(ScreenPoint);
  Result := FModel.ScrollSideways(ContentPointOf(ClientPoint.X, ClientPoint.Y),
    Notches * WheelLinesPerNotch * LineScrollAmount);
  if Result then
    Invalidate;
end;

procedure TMarkdownViewer.CMMouseLeave(var Message: TMessage);
begin
  inherited;

  Cursor := crDefault;
  SetHoveredLinkUrl('');
  FHasLastMousePoint := False;
  ClearCodeHover;
end;

procedure TMarkdownViewer.ScrollToBottom;
begin
  if FModel.DisplayList = nil then
    Exit;

  SetScrollPosition(FModel.DisplayList.Height);
end;

procedure TMarkdownViewer.SetScrollPosition(const Value: Single);
begin
  FModel.ScrollOffset := Value;
  UpdateScrollBar;
  Invalidate;

  if Assigned(FOnScroll) then
    FOnScroll(Self);
end;

procedure TMarkdownViewer.UpdateScrollBar;
begin
  if not HandleAllocated then
    Exit;

  var ContentHeight := 0;
  if FModel.DisplayList <> nil then
    ContentHeight := Round(FModel.DisplayList.Height);

  FVerticalScrollBar.Update(Handle, ContentHeight, ClientHeight, Round(FModel.ScrollOffset));
end;

function TMarkdownViewer.LineScrollAmount: Integer;
begin
  Result := MulDiv(ScrollLineDips, ContentPixelsPerInch, ReferencePixelsPerInch);
end;

// The content follows the scale the VCL gave this control, as its size does.
// CurrentPPI answers the monitor's DPI once there is a window handle, so it
// misses a form that scales itself with ScaleForPPI or ScaleBy.
function TMarkdownViewer.ContentPixelsPerInch: Integer;
begin
  Result := Round(ReferencePixelsPerInch * ScaleFactor);
end;

function TMarkdownViewer.ContentPointOf(const X, Y: Integer): TLayoutPointF;
begin
  Result := TLayoutPointF.Create(X, Y + FModel.ScrollOffset);
end;

procedure TMarkdownViewer.UpdateHoverCursor(const Point: TLayoutPointF);
begin
  var Url: string;
  var DisclosureKey: Integer;
  const IsOverLink = TryFindLinkUrl(Point, Url);
  const IsOverDisclosure = FModel.TryGetDisclosureAt(Point, DisclosureKey);
  if IsOverLink or IsOverDisclosure then
    Cursor := crHandPoint
  else
    Cursor := crDefault;

  SetHoveredLinkUrl(Url);
end;

procedure TMarkdownViewer.SetHoveredLinkUrl(const Value: string);
begin
  if Value = FHoveredLinkUrl then
    Exit;

  FHoveredLinkUrl := Value;
  if Assigned(FOnLinkHover) then
    FOnLinkHover(Self, FHoveredLinkUrl);
end;

function TMarkdownViewer.TryFindLinkUrl(const Point: TLayoutPointF; out Url: string): Boolean;
begin
  Url := '';
  if FModel.DisplayList = nil then
  begin
    Result := False;
    Exit;
  end;

  var Link: IMarkdownLink;
  Result := TMarkdownHitTester.TryFindLink(FModel.DisplayList, Point, Link);
  if Result then
    Url := Link.Destination;
end;

procedure TMarkdownViewer.UpdateCodeHover(const Point: TLayoutPointF);
begin
  var Region: TMarkdownCodeBlockRegion;
  const OverCode = FModel.TryGetCodeBlockAt(Point, Region);
  const Fits = OverCode and (Region.Rect.Width >= CopyButtonWidth + 2 * CopyButtonMargin) and
    (Region.Rect.Height >= CopyButtonHeight + CopyButtonMargin);

  if not Fits then
  begin
    if FCodeHoverActive then
    begin
      FCodeHoverActive := False;
      FCopyFeedback := False;
      Invalidate;
    end;
    Exit;
  end;

  const Right = Region.Rect.Right - CopyButtonMargin;
  const Top = Region.Rect.Top + CopyButtonMargin;
  const ButtonRect = TLayoutRectF.Create(Right - CopyButtonWidth, Top, Right, Top + CopyButtonHeight);

  const Unchanged = FCodeHoverActive and SameValue(FCodeHoverRect.Top, Region.Rect.Top) and
    SameValue(FCodeHoverRect.Left, Region.Rect.Left) and (FCodeHoverText = Region.Text);
  if Unchanged then
    Exit;

  FCodeHoverActive := True;
  FCodeHoverRect := Region.Rect;
  FCodeHoverText := Region.Text;
  FCopyButtonRect := ButtonRect;
  FCopyFeedback := False;
  Invalidate;
end;

function TMarkdownViewer.PointOnCopyButton(const Point: TLayoutPointF): Boolean;
begin
  Result := FCodeHoverActive and FCopyButtonRect.Contains(Point);
end;

procedure TMarkdownViewer.ClearCodeHover;
begin
  if FCodeHoverActive or FCopyFeedback then
  begin
    FCodeHoverActive := False;
    FCopyFeedback := False;
    FCodeHoverText := '';
    Invalidate;
  end;
end;

procedure TMarkdownViewer.CopyCodeToClipboard(const Text: string);
begin
  if Text = '' then
    Exit;

  TMarkdownVclClipboard.TryWriteText(Text);
end;

procedure TMarkdownViewer.HandleCopyFeedbackTimer(Sender: TObject);
begin
  FCopyFeedback := False;
  FCopyFeedbackTimer.Enabled := False;
  Invalidate;
end;

procedure TMarkdownViewer.DrawCopyButton(const Painter: IPainter);
begin
  var Caption := CopyCodeCaption;
  if FCopyFeedback then
    Caption := CopiedCodeCaption;

  const Font = TMarkdownFontStyle.Create(FTheme.BaseFont.FamilyName, CopyButtonFontSize);

  Painter.FillRect(FCopyButtonRect, FTheme.BackgroundColor);
  Painter.DrawRect(FCopyButtonRect, FTheme.TableBorderColor, CopyButtonStrokeWidth);

  const Size = Painter.MeasureText(Caption, Font);
  const Tx = FCopyButtonRect.Left + (CopyButtonWidth - Size.Width) / 2;
  const Ty = FCopyButtonRect.Top + (CopyButtonHeight - Painter.LineHeight(Font)) / 2;

  var LabelColor := FTheme.BlockQuoteTextColor;
  if FCopyFeedback then
    LabelColor := FTheme.LinkColor;

  Painter.DrawTextRun(TLayoutPointF.Create(Tx, Ty), Caption, Font, LabelColor);
end;

// Every image that is read here and now is placed with one layout for all of
// them, and that layout is done before this returns.
procedure TMarkdownViewer.ResolvePendingImages;
begin
  PlaceArrivedImages;

  const LayoutsBefore = FModel.LayoutCount;
  FModel.BeginImageUpdate;
  try
    for var Source in FModel.PendingImageSources do
    begin
      ResolvePendingImage(Source);
    end;
  finally
    FModel.EndImageUpdate;
  end;

  const WasLaidOutAgain = (FModel.LayoutCount <> LayoutsBefore);
  if WasLaidOutAgain then
  begin
    UpdateScrollBar;
    Invalidate;
  end;
end;

// Images that arrive from the background within one turn of the message loop
// are placed together, once that turn has handed all of them over.
procedure TMarkdownViewer.CollectArrivedImages;
begin
  if FIsCollectingArrivedImages then
    Exit;

  FIsCollectingArrivedImages := True;
  FModel.BeginImageUpdate;

  const Lifetime = FLifetime;
  const Document = FImageDocument;
  TThread.ForceQueue(nil,
    procedure
    begin
      if not Lifetime.IsAlive then
        Exit;

      PlaceArrivedImages;

      const IsStillThatDocument = (Document = FImageDocument);
      const AllImagesAreIn = (FRequestedImageSources.Count = 0);
      if IsStillThatDocument and AllImagesAreIn then
        DoImagesLoaded;
    end);
end;

procedure TMarkdownViewer.PlaceArrivedImages;
begin
  if not FIsCollectingArrivedImages then
    Exit;

  FIsCollectingArrivedImages := False;
  FModel.EndImageUpdate;
  UpdateScrollBar;
  Invalidate;
end;

procedure TMarkdownViewer.DoImagesLoaded;
begin
  if Assigned(FOnImagesLoaded) then
    FOnImagesLoaded(Self);
end;

function TMarkdownViewer.GetPendingImageCount: Integer;
begin
  Result := FRequestedImageSources.Count;
end;

procedure TMarkdownViewer.ResolvePendingImage(const Source: string);
begin
  if FRequestedImageSources.ContainsKey(Source) then
    Exit;

  var Url: string;
  const Resolved = TMarkdownViewerShared.TryResolveImageUrl(Source, FImages.BaseUrl, FDocumentFolder,
    FImages.RestrictToDocumentFolder, FImages.AllowNetworkPaths, Url);
  if not Resolved then
  begin
    ApplyFailedImage(Source);
    Exit;
  end;

  if TryResolveImageThroughEvent(Source, Url) then
    Exit;

  if TMarkdownViewerShared.IsHttpUrl(Url) then
  begin
    if not AllowsRemoteImage(Url) then
    begin
      ApplyFailedImage(Source);
      Exit;
    end;

    FRequestedImageSources.Add(Source, True);
    FImageDownloader.Download(Source, Url, FImages.MaxBytes);
    Exit;
  end;

  // An address with any other scheme is for OnResolveImage alone, and is never
  // handed to the file system.
  if TMarkdownViewerShared.HasUrlScheme(Url) then
  begin
    ApplyFailedImage(Source);
    Exit;
  end;

  LoadLocalImage(Source, Url);
end;

// Starts from the setting and lets the application narrow or widen it per
// address, which is the point of having the event at all.
function TMarkdownViewer.AllowsRemoteImage(const Url: string): Boolean;
begin
  Result := FImages.AllowRemote;

  if Assigned(FOnRemoteImageRequest) then
    FOnRemoteImageRequest(Self, Url, Result);
end;

function TMarkdownViewer.TryResolveImageThroughEvent(const Source, Url: string): Boolean;
begin
  if not Assigned(FOnResolveImage) then
  begin
    Result := False;
    Exit;
  end;

  const Picture = TPicture.Create;
  try
    var Handled := False;
    FOnResolveImage(Self, Url, Picture, Handled);
    if not Handled then
    begin
      Result := False;
      Exit;
    end;

    ApplyLoadedPicture(Source, Picture);
    Result := True;
  finally
    Picture.Free;
  end;
end;

procedure TMarkdownViewer.LoadLocalImage(const Source, FilePath: string);
begin
  // Opening a file on another machine can wait on the network for minutes, so
  // that read happens away from this thread and arrives like a download. A
  // file on this machine is read here unless the application chose otherwise,
  // which keeps its size known to the layout as soon as the text is set.
  const ReadsInBackground = FImages.LoadFilesInBackground or TMarkdownViewerShared.IsNetworkPath(FilePath);
  if ReadsInBackground then
  begin
    FRequestedImageSources.Add(Source, True);
    FImageDownloader.ReadFile(Source, FilePath, FImages.MaxBytes);
    Exit;
  end;

  var FileData: TBytes;
  if not TMarkdownViewerShared.TryReadImageFile(FilePath, FImages.MaxBytes, FileData) then
  begin
    ApplyFailedImage(Source);
    Exit;
  end;

  ApplyImageData(Source, FileData);
end;

procedure TMarkdownViewer.HandleImageDataArrived(const Source: string; const Data: TBytes);
begin
  FRequestedImageSources.Remove(Source);

  CollectArrivedImages;
  ApplyImageData(Source, Data);
end;

procedure TMarkdownViewer.ApplyImageData(const Source: string; const Data: TBytes);
begin
  if TMarkdownSvgSupport.IsAvailable and TMarkdownSvgSupport.LooksLikeSvg(Data) then
  begin
    if not TryLoadSvg(Source, Data) then
      ApplyFailedImage(Source);
    Exit;
  end;

  if not TMarkdownImageHeader.FitsThePixelLimit(Data) then
  begin
    ApplyFailedImage(Source);
    Exit;
  end;

  const Picture = TPicture.Create;
  try
    const Stream = TBytesStream.Create(Data);
    try
      try
        Picture.LoadFromStream(Stream);
      except
        // PNG, JPEG, GIF and BMP each fail decoding through their own exception
        // hierarchy (EPngError does not descend from EInvalidGraphic, unlike
        // EJPEG and GIFException), so no single specific type covers a corrupt
        // image across the registered graphic classes.
        on Exception do
        begin
          ApplyFailedImage(Source);
          Exit;
        end;
      end;
    finally
      Stream.Free;
    end;

    ApplyLoadedPicture(Source, Picture);
  finally
    Picture.Free;
  end;
end;

procedure TMarkdownViewer.HandleImageDownloadFailed(const Source: string);
begin
  FRequestedImageSources.Remove(Source);

  CollectArrivedImages;
  ApplyFailedImage(Source);
end;

function TMarkdownViewer.TryLoadSvg(const Source: string; const Data: TBytes): Boolean;
begin
  var Raster: TMarkdownSvgRaster;
  if not TMarkdownSvgSupport.TryRasterize(Data, 0, 0, Raster) then
  begin
    Result := False;
    Exit;
  end;

  const Picture = TPicture.Create;
  try
    try
      CopyRasterToPicture(Raster, Picture);
    except
      // A drawing within the pixel limit can still be more than the system
      // has a bitmap for at that moment. That is one image that does not
      // appear, not an error for whoever set the text.
      on EOutOfResources do
      begin
        Result := False;
        Exit;
      end;
      on EOutOfMemory do
      begin
        Result := False;
        Exit;
      end;
    end;

    ApplyLoadedPicture(Source, Picture);
  finally
    Picture.Free;
  end;

  Result := True;
end;

class procedure TMarkdownViewer.CopyRasterToPicture(const Raster: TMarkdownSvgRaster; const Picture: TPicture);
begin
  const Bitmap = TBitmap.Create;
  try
    Bitmap.PixelFormat := pf32bit;
    Bitmap.SetSize(Raster.Width, Raster.Height);
    Bitmap.AlphaFormat := afPremultiplied;

    const RowBytes = Raster.Width * 4;
    for var Row := 0 to Raster.Height - 1 do
    begin
      const DestRow: PByte = Bitmap.ScanLine[Row];
      System.Move(Raster.Pixels[Row * RowBytes], DestRow^, RowBytes);
    end;

    Picture.Bitmap.Assign(Bitmap);
  finally
    Bitmap.Free;
  end;
end;

procedure TMarkdownViewer.ApplyLoadedPicture(const Source: string; const Picture: TPicture);
begin
  const HasGraphic = (Picture.Graphic <> nil) and not Picture.Graphic.Empty;
  if not HasGraphic then
  begin
    ApplyFailedImage(Source);
    Exit;
  end;

  StoreLoadedImage(Source, Picture.Graphic);
  FModel.NotifyImageArrived(Source, TLayoutSizeF.Create(Picture.Graphic.Width, Picture.Graphic.Height));
  UpdateScrollBar;
  Invalidate;
end;

procedure TMarkdownViewer.ApplyFailedImage(const Source: string);
begin
  FModel.NotifyImageFailed(Source);
  Invalidate;
end;

procedure TMarkdownViewer.StoreLoadedImage(const Source: string; const Graphic: TGraphic);
begin
  const Clone = TGraphicClass(Graphic.ClassType).Create;
  try
    Clone.Assign(Graphic);
  except
    Clone.Free;
    raise;
  end;

  FLoadedImages.AddOrSetValue(Source, Clone);
end;

function TMarkdownViewer.GetContentHeight: Integer;
begin
  Result := 0;
  if FModel.DisplayList <> nil then
    Result := Ceil(FModel.DisplayList.Height);
end;

function TMarkdownViewer.GetScrollOffset: Single;
begin
  Result := FModel.ScrollOffset;
end;

function TMarkdownViewer.GetDisplayList: IMarkdownDisplayList;
begin
  Result := FModel.DisplayList;
end;

function TMarkdownViewer.GetLayoutCount: Integer;
begin
  Result := FModel.LayoutCount;
end;

function TMarkdownViewer.GetText: string;
begin
  Result := FModel.FullText;
end;

procedure TMarkdownViewer.SetText(const Value: string);
begin
  if InvokeOnMainThread(
    procedure
    begin
      SetText(Value);
    end) then
    Exit;

  FDesignSampleActive := False;
  FImageDownloader.CancelPending;
  FRequestedImageSources.Clear;
  Inc(FImageDocument);
  ClearCodeHover;
  FModel.Text := Value;
  FModel.ScrollOffset := 0;
  ResolvePendingImages;
  UpdateScrollBar;
  Invalidate;
end;

procedure TMarkdownViewer.SetImages(const Value: TMarkdownViewerImageSettings);
begin
  FImages.Assign(Value);
end;

function TMarkdownViewer.IsTextStored: Boolean;
begin
  Result := not FDesignSampleActive;
end;

procedure TMarkdownViewer.SetThemePreset(const Value: TMarkdownThemePreset);
begin
  FThemePreset := Value;

  if FOwnsTheme then
    FTheme.Free;

  FTheme := TMarkdownTheme.CreatePreset(Value);
  FOwnsTheme := True;
  ClearCodeHover;
  FModel.ApplyTheme(FTheme);
  UpdateScrollBar;
  ApplyScrollBarTheme;
  Invalidate;
end;

procedure TMarkdownViewer.SetTheme(const Value: TMarkdownTheme);
begin
  const IsUnchanged = (Value = nil) or (Value = FTheme);
  if IsUnchanged then
    Exit;

  if FOwnsTheme then
    FTheme.Free;

  FTheme := Value;
  FOwnsTheme := False;
  ClearCodeHover;
  FModel.ApplyTheme(FTheme);
  UpdateScrollBar;
  ApplyScrollBarTheme;
  Invalidate;
end;

procedure TMarkdownViewer.ApplyScrollBarTheme;
begin
  TMarkdownScrollBarTheme.Apply(Self, FTheme.BackgroundColor);
end;

function TMarkdownViewer.GetSelectedText: string;
begin
  Result := FModel.SelectedText;
end;

function TMarkdownViewer.TryGetSelectionSourceSegment(out Segment: TMarkdownSegment): Boolean;
begin
  Result := FModel.TryGetSelectionSourceSegment(Segment);
end;

function TMarkdownViewer.CreatePrintDocument: TMarkdownPrintDocument;
begin
  Result := TMarkdownPrintDocument.Create(FTheme);
  try
    Result.Text := FModel.FullText;
    Result.ToggledSections := FModel.ToggledDisclosures;
    Result.ExtensionData := FModel.ExtensionData;
    Result.ImageResolver := ResolveLoadedImage;
    Result.BrokenImageQuery := IsImageBroken;
    Result.OnExtensionError := HandleModelExtensionError;
  except
    Result.Free;
    raise;
  end;
end;

procedure TMarkdownViewer.Print(const Title: string);
begin
  const Document = CreatePrintDocument;
  try
    Document.Print(Printer, Title);
  finally
    Document.Free;
  end;
end;

end.

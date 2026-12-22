unit Markdown4D.Vcl.PrintDocument;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

// C++Builder: inside Markdown4d::Vcl the generated header would look up Vcl::
// in this namespace, so it gets an alias for each VCL namespace it names.
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Graphics = ::Vcl::Graphics; } }'*)
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Printers = ::Vcl::Printers; } }'*)

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Vcl.Graphics,
  Vcl.Printers,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Layout.BlockOverride,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Layout.Pagination,
  Markdown4D.Theme,
  Markdown4D.Viewer.Model,
  Markdown4D.Vcl.Painter;

type
  /// <summary>
  /// A markdown document laid out for paper: cut into pages that split a line only
  /// when it is taller than a page or would otherwise leave a page blank, and drawn
  /// page by page onto a printer, a metafile or any other canvas.
  /// </summary>
  /// <remarks>
  /// The document is laid out at <c>PixelsPerInch</c> layout units per inch, as a viewer
  /// shows it at 100 percent, whatever the resolution of the device it is drawn on; a
  /// page breaks its lines where the viewer does. Text is measured and drawn through
  /// GDI and recorded as a metafile, which scales to a printer; DirectWrite would arrive
  /// there as a picture.
  /// </remarks>
  TMarkdownPrintDocument = class
  private
    const
      DefaultMarginMillimeters = 15.0;
      MillimetersPerInch = 25.4;
      HundredthsPerMillimeter = 100;
      // The model needs a viewport height; a page never shows more than this.
      LayoutViewportHeight = 100000.0;
      NotLaidOutMessage = 'The print document has not been laid out yet; call LayOut first';
      InvalidWidthMessage = 'The content width must be greater than zero: %g';
      InvalidUnitsPerInchMessage = 'The units per inch must be greater than zero: %g';
    var
      FTheme: TMarkdownTheme;
      FMeasureBitmap: TBitmap;
      FMeasurer: IPainter;
      FModel: TMarkdownViewerModel;
      FPagination: TMarkdownPagination;
      FText: string;
      FToggledSections: TArray<Integer>;
      FImageResolver: TMarkdownVclImageResolver;
      FBrokenImageQuery: TMarkdownVclBrokenImageQuery;
      FContentWidth: Single;
      FMarginMillimeters: Single;
    class function CreatePrintTheme(const Theme: TMarkdownTheme): TMarkdownTheme; static;
    procedure ResolveImages;
    procedure RequireLayout;
    procedure DrawSlice(const Canvas: TCanvas; const Placed: TRect; const Span: TMarkdownPageSpan);
    procedure RenderSpan(const Canvas: TCanvas; const Span: TMarkdownPageSpan);
    function SliceFrameSize(const Span: TMarkdownPageSpan): TSize;
    class procedure SetFrameSize(const Metafile: TMetafile; const Size: TSize); static;
    procedure PrintPages(const Printer: TPrinter);
    function PrinterContentRect(const Printer: TPrinter): TRect;
    function GetDisplayList: IMarkdownDisplayList;
    function GetDocument: IMarkdownDocument;
    function GetContentHeight: Single;
    function GetPixelsPerInch: Integer;
    function GetOnExtensionError: TMarkdownExtensionErrorEvent;
    procedure SetOnExtensionError(const Value: TMarkdownExtensionErrorEvent);
    function GetExtensionData: IMarkdownExtensionData;
    procedure SetExtensionData(const Value: IMarkdownExtensionData);
    class function DevicePixelsPerInch(const Canvas: TCanvas): TPoint; static;

  public
    const
      /// <summary>
      /// Units of a slice metafile per layout unit. Font sizes and positions are
      /// whole units of the metafile; a finer unit keeps small or shrunk text at the
      /// size and place the layout gave it, and anti-aliased shapes, such as the
      /// slices of a pie chart, are rasterized at it, so they stay sharp on paper.
      /// </summary>
      SliceUnitsPerLayoutUnit = 4;
    /// <summary>
    /// The page less <c>Margin</c> on every side, relative to the printable area, which
    /// lies at <c>PrintableOrigin</c> on a sheet of <c>PaperSize</c>; all in device units.
    /// A margin narrower than the strip the printer cannot reach grows to that strip.
    /// </summary>
    class function CalculateContentRect(const PrintableSize, PaperSize: TSize; const PrintableOrigin: TPoint; const Margin: TSize): TRect; static;
    /// <summary>
    /// <c>Theme</c> is copied; a dark theme is replaced by the light preset, because
    /// paper is white. The content padding of the theme is dropped: the page margins
    /// take its place. Nil prints with the light preset.
    /// </summary>
    constructor Create(const Theme: TMarkdownTheme = nil);
    destructor Destroy; override;
    /// <summary>
    /// Lays the document out for a column <c>ContentWidth</c> wide, measured in units
    /// of which <c>UnitsPerInch</c> make an inch: device pixels with the device
    /// resolution, or 254 for tenths of a millimetre.
    /// </summary>
    procedure LayOut(const ContentWidth, UnitsPerInch: Single);
    /// <summary>
    /// A length in device units converted to layout units. Raises EMarkdownError for
    /// <c>UnitsPerInch</c> of zero or less.
    /// </summary>
    function ToLayoutUnits(const Value, UnitsPerInch: Single): Single;
    /// <summary>
    /// Where the page that starts at <c>Top</c> ends when it holds at most
    /// <c>AvailableHeight</c>; both in layout units. The end of the document when the
    /// rest fits.
    /// </summary>
    function NextPageBottom(const Top, AvailableHeight: Single): Single;
    /// <summary>The document cut into pages <c>PageHeight</c> layout units high.</summary>
    function Pages(const PageHeight: Single): TArray<TMarkdownPageSpan>;
    /// <summary>
    /// Draws the part of the document <c>Span</c> names into <c>Target</c>, scaled so
    /// that the laid-out column fills its width. Nothing is drawn below the span.
    /// </summary>
    procedure RenderSlice(const Canvas: TCanvas; const Target: TRect; const Span: TMarkdownPageSpan);
    /// <summary>
    /// Where <c>RenderSlice</c> draws <c>Span</c> inside <c>Target</c>: the metafile of the
    /// slice at the scale at which the column fills the width of <c>Target</c>. It may
    /// reach past <c>Target</c> by less than a layout unit, where the metafile is blank.
    /// </summary>
    function SliceTarget(const Target: TRect; const Span: TMarkdownPageSpan): TRect; overload;
    /// <summary>
    /// The same for a device whose horizontal and vertical resolution differ:
    /// <c>UnitsPerInch</c> holds both, and the height follows the vertical one. Raises
    /// EMarkdownError when either is zero or less.
    /// </summary>
    function SliceTarget(const Target: TRect; const Span: TMarkdownPageSpan; const UnitsPerInch: TPoint): TRect; overload;
    /// <summary>
    /// The part of the document <c>Span</c> names as a metafile, <c>SliceUnitsPerLayoutUnit</c>
    /// units to a layout unit, to be stretched onto a page. The caller owns it.
    /// </summary>
    function CreateSliceMetafile(const Span: TMarkdownPageSpan): TMetafile;
    /// <summary>
    /// Prints the whole document with <c>MarginMillimeters</c> on every side.
    /// <c>Title</c> names the job in the print queue.
    /// </summary>
    procedure Print(const Printer: TPrinter; const Title: string = '');
    property Text: string read FText write FText;
    /// <summary>The <c>details</c> sections the reader opened or closed, as the viewer keeps them.</summary>
    property ToggledSections: TArray<Integer> read FToggledSections write FToggledSections;
    /// <summary>
    /// Supplies the pictures the document shows, by source; a viewer hands over the
    /// ones it loaded. An image it cannot supply prints as an empty frame.
    /// </summary>
    property ImageResolver: TMarkdownVclImageResolver read FImageResolver write FImageResolver;
    property BrokenImageQuery: TMarkdownVclBrokenImageQuery read FBrokenImageQuery write FBrokenImageQuery;
    property MarginMillimeters: Single read FMarginMillimeters write FMarginMillimeters;
    /// <summary>Layout units per inch.</summary>
    property PixelsPerInch: Integer read GetPixelsPerInch;
    /// <summary>The width of the laid-out column in layout units.</summary>
    property ContentWidth: Single read FContentWidth;
    /// <summary>The height of the laid-out document in layout units.</summary>
    property ContentHeight: Single read GetContentHeight;
    property DisplayList: IMarkdownDisplayList read GetDisplayList;
    property Document: IMarkdownDocument read GetDocument;
    property Theme: TMarkdownTheme read FTheme;
    property OnExtensionError: TMarkdownExtensionErrorEvent read GetOnExtensionError write SetOnExtensionError;
    /// <summary>
    /// What extensions keep for the document, which the block overrides read from
    /// their context; a viewer hands over its own, so the page shows what it shows.
    /// </summary>
    property ExtensionData: IMarkdownExtensionData read GetExtensionData write SetExtensionData;
  end;

implementation

uses
  System.Math,
  Markdown4D.Defines,
  Markdown4D.Math.Font,
  Markdown4D.Layout.Defaults,
  Markdown4D.Layout.OffsetPainter,
  Markdown4D.Layout.Renderer,
  Markdown4D.Viewer.Shared;

type
  // Records a slice: at a finer unit than the layout, and clipped with regions.
  TMarkdownSlicePainter = class(TMarkdownVclPainter)
  public
    constructor Create(const Canvas: TCanvas; const UnitsPerLayoutUnit: Integer);
  end;

constructor TMarkdownSlicePainter.Create(const Canvas: TCanvas; const UnitsPerLayoutUnit: Integer);
begin
  inherited Create(Canvas, ReferencePixelsPerInch, TMarkdownTextRendering.Gdi);

  LayoutScale := UnitsPerLayoutUnit;
  ClipWithRegion := True;
end;

constructor TMarkdownPrintDocument.Create(const Theme: TMarkdownTheme);
begin
  inherited Create;

  TMarkdownMathFont.EnsureInstalled;
  TMarkdownViewerShared.RegisterDefaultHighlighters;

  FMarginMillimeters := DefaultMarginMillimeters;
  FTheme := CreatePrintTheme(Theme);

  FMeasureBitmap := TBitmap.Create;
  FMeasureBitmap.SetSize(1, 1);
  FMeasurer := TMarkdownVclPainter.Create(FMeasureBitmap.Canvas, ReferencePixelsPerInch,
                                          TMarkdownTextRendering.Gdi);

  FModel := TMarkdownViewerModel.Create(FTheme, FMeasurer);
end;

destructor TMarkdownPrintDocument.Destroy;
begin
  FPagination.Free;
  FModel.Free;
  FMeasurer := nil;
  FMeasureBitmap.Free;
  FTheme.Free;

  inherited Destroy;
end;

class function TMarkdownPrintDocument.CreatePrintTheme(const Theme: TMarkdownTheme): TMarkdownTheme;
begin
  if Theme <> nil then
  begin
    Result := Theme.ForPrinting;
    Exit;
  end;

  const Light = TMarkdownTheme.CreateLight;
  try
    Result := Light.ForPrinting;
  finally
    Light.Free;
  end;
end;

procedure TMarkdownPrintDocument.LayOut(const ContentWidth, UnitsPerInch: Single);
begin
  const Width = ToLayoutUnits(ContentWidth, UnitsPerInch);
  if Width <= 0 then
    raise EMarkdownError.CreateFmt(InvalidWidthMessage, [ContentWidth]);

  FreeAndNil(FPagination);
  FContentWidth := Width;

  // Text first: without a width the model only takes it, and the viewport
  // then lays it out once.
  if FModel.FullText <> FText then
    FModel.Text := FText;
  FModel.SetViewport(FContentWidth, LayoutViewportHeight);

  // Handing the sections over lays out again; skip it when there are none to
  // set and none left from the previous layout to clear.
  const ShouldHandOverSections = (Length(FToggledSections) > 0) or (Length(FModel.ToggledDisclosures) > 0);
  if ShouldHandOverSections then
    FModel.ToggledDisclosures := FToggledSections;

  ResolveImages;

  FPagination := TMarkdownPagination.Create(FModel.DisplayList, FModel.Document);
end;

function TMarkdownPrintDocument.ToLayoutUnits(const Value, UnitsPerInch: Single): Single;
begin
  if UnitsPerInch <= 0 then
    raise EMarkdownError.CreateFmt(InvalidUnitsPerInchMessage, [UnitsPerInch]);

  Result := Value * PixelsPerInch / UnitsPerInch;
end;

// Images take their own size, so a picture prints as large as it shows at
// 100 percent; one that failed in the viewer prints as a broken frame.
procedure TMarkdownPrintDocument.ResolveImages;
begin
  for var Source in FModel.PendingImageSources do
  begin
    var Graphic: TGraphic := nil;
    if Assigned(FImageResolver) then
      Graphic := FImageResolver(Source);

    const IsAvailable = (Graphic <> nil) and not Graphic.Empty;
    if IsAvailable then
    begin
      FModel.NotifyImageArrived(Source, TLayoutSizeF.Create(Graphic.Width, Graphic.Height));
      Continue;
    end;

    const IsBroken = Assigned(FBrokenImageQuery) and FBrokenImageQuery(Source);
    if IsBroken then
      FModel.NotifyImageFailed(Source);
  end;
end;

function TMarkdownPrintDocument.NextPageBottom(const Top, AvailableHeight: Single): Single;
begin
  RequireLayout;

  Result := FPagination.NextPageBottom(Top, AvailableHeight);
end;

function TMarkdownPrintDocument.Pages(const PageHeight: Single): TArray<TMarkdownPageSpan>;
begin
  RequireLayout;

  Result := FPagination.Pages(PageHeight);
end;

procedure TMarkdownPrintDocument.RequireLayout;
begin
  if FPagination = nil then
    raise EMarkdownError.Create(NotLaidOutMessage);
end;

procedure TMarkdownPrintDocument.RenderSlice(const Canvas: TCanvas; const Target: TRect; const Span: TMarkdownPageSpan);
begin
  const Placed = SliceTarget(Target, Span);
  DrawSlice(Canvas, Placed, Span);
end;

function TMarkdownPrintDocument.SliceTarget(const Target: TRect; const Span: TMarkdownPageSpan): TRect;
begin
  const EqualUnits = TPoint.Create(1, 1);
  Result := SliceTarget(Target, Span, EqualUnits);
end;

function TMarkdownPrintDocument.SliceTarget(const Target: TRect; const Span: TMarkdownPageSpan; const UnitsPerInch: TPoint): TRect;
begin
  RequireLayout;

  const LowestResolution: Single = Min(UnitsPerInch.X, UnitsPerInch.Y);
  const IsResolutionInvalid = (LowestResolution <= 0);
  if IsResolutionInvalid then
    raise EMarkdownError.CreateFmt(InvalidUnitsPerInchMessage, [LowestResolution]);

  // The metafile is a whole number of units on each side; both are stretched
  // at the one scale at which the column fills the width, corrected for the
  // shape of a device unit, so a short slice is not squashed more in one
  // direction than in the other.
  const Frame = SliceFrameSize(Span);
  const HorizontalScale = Target.Width / (FContentWidth * SliceUnitsPerLayoutUnit);
  const VerticalScale = HorizontalScale * UnitsPerInch.Y / UnitsPerInch.X;
  Result := TRect.Create(Target.Left, Target.Top, Target.Left + Round(Frame.cx * HorizontalScale),
                         Target.Top + Round(Frame.cy * VerticalScale));
end;

procedure TMarkdownPrintDocument.DrawSlice(const Canvas: TCanvas; const Placed: TRect; const Span: TMarkdownPageSpan);
begin
  const Metafile = CreateSliceMetafile(Span);
  try
    Canvas.StretchDraw(Placed, Metafile);
  finally
    Metafile.Free;
  end;
end;

function TMarkdownPrintDocument.SliceFrameSize(const Span: TMarkdownPageSpan): TSize;
begin
  Result := TSize.Create(Max(1, Ceil(FContentWidth * SliceUnitsPerLayoutUnit)),
                         Max(1, Ceil(Span.Height * SliceUnitsPerLayoutUnit)));
end;

// Text is recorded with the advance of every character as it was measured for
// the layout, so it keeps its place at any scale; drawn straight onto a scaled
// canvas, GDI would measure it again at the size of the device and words
// would run into each other.
function TMarkdownPrintDocument.CreateSliceMetafile(const Span: TMarkdownPageSpan): TMetafile;
begin
  RequireLayout;

  Result := TMetafile.Create;
  try
    const Frame = SliceFrameSize(Span);
    SetFrameSize(Result, Frame);

    const MetafileCanvas = TMetafileCanvas.Create(Result, 0);
    try
      RenderSpan(MetafileCanvas, Span);
    finally
      MetafileCanvas.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

// A metafile keeps its frame in hundredths of a millimetre, which a reader turns
// back into units with the size of the screen in its header. In a process that
// is not DPI-aware GetDeviceCaps, which TMetafileCanvas would use, reports the
// scaled resolution of the screen but the header the real one, and the page
// would fill only part of its frame. So the frame is set from a header.
class procedure TMarkdownPrintDocument.SetFrameSize(const Metafile: TMetafile; const Size: TSize);
begin
  const Reference = TMetafile.Create;
  try
    Reference.SetSize(1, 1);
    const ReferenceCanvas = TMetafileCanvas.Create(Reference, 0);
    ReferenceCanvas.Free;

    var Header: TEnhMetaHeader;
    if GetEnhMetaFileHeader(Reference.Handle, SizeOf(Header), @Header) = 0 then
      RaiseLastOSError;

    Metafile.MMWidth := MulDiv(Size.cx, Header.szlMillimeters.cx * HundredthsPerMillimeter, Header.szlDevice.cx);
    Metafile.MMHeight := MulDiv(Size.cy, Header.szlMillimeters.cy * HundredthsPerMillimeter, Header.szlDevice.cy);
  finally
    Reference.Free;
  end;
end;

procedure TMarkdownPrintDocument.RenderSpan(const Canvas: TCanvas; const Span: TMarkdownPageSpan);
begin
  const Painter = TMarkdownSlicePainter.Create(Canvas, SliceUnitsPerLayoutUnit);
  const PainterLifetime: IPainter = Painter;
  Painter.ImageResolver := FImageResolver;
  Painter.BrokenImageQuery := FBrokenImageQuery;

  // The slice is moved to the top of the metafile and scaled to its unit by
  // the painter, not by the window origin or a world transform, so the
  // recorded clip regions and text are in the same units as the rest of the
  // drawing for any reader of the metafile.
  const SlicePainter: IPainter = TMarkdownOffsetPainter.Create(PainterLifetime,
    TLayoutPointF.Create(0, -Span.Top * SliceUnitsPerLayoutUnit), SliceUnitsPerLayoutUnit);

  const Viewport = TLayoutRectF.Create(0, Span.Top, FContentWidth, Span.Bottom);
  TMarkdownDisplayListRenderer.Render(FModel.DisplayList, SlicePainter, Viewport, FTheme.BackgroundColor,
    TMarkdownViewportCulling.DropTouching, TMarkdownScrollerRendering.FitToWidth);
end;

procedure TMarkdownPrintDocument.Print(const Printer: TPrinter; const Title: string);
begin
  Printer.Title := Title;
  Printer.BeginDoc;
  try
    PrintPages(Printer);
  except
    Printer.Abort;
    raise;
  end;
  Printer.EndDoc;
end;

procedure TMarkdownPrintDocument.PrintPages(const Printer: TPrinter);
begin
  const Content = PrinterContentRect(Printer);
  const Resolution = DevicePixelsPerInch(Printer.Canvas);

  LayOut(Content.Width, Resolution.X);
  const PageHeight = ToLayoutUnits(Content.Height, Resolution.Y);

  var IsFirstPage := True;
  for var Span in Pages(PageHeight) do
  begin
    if not IsFirstPage then
      Printer.NewPage;
    IsFirstPage := False;

    const Placed = SliceTarget(Content, Span, Resolution);
    DrawSlice(Printer.Canvas, Placed, Span);
  end;
end;

// The coordinates of the printer canvas start at the edge of the printable
// area rather than of the paper.
function TMarkdownPrintDocument.PrinterContentRect(const Printer: TPrinter): TRect;
begin
  const Handle          = Printer.Handle;
  const Resolution      = DevicePixelsPerInch(Printer.Canvas);
  const PrintableSize   = TSize.Create(Printer.PageWidth, Printer.PageHeight);
  const PaperWidth      = GetDeviceCaps(Handle, PHYSICALWIDTH);
  const PaperHeight     = GetDeviceCaps(Handle, PHYSICALHEIGHT);
  const PaperSize       = TSize.Create(PaperWidth, PaperHeight);
  const OffsetX         = GetDeviceCaps(Handle, PHYSICALOFFSETX);
  const OffsetY         = GetDeviceCaps(Handle, PHYSICALOFFSETY);
  const PrintableOrigin = TPoint.Create(OffsetX, OffsetY);
  const MarginX         = Round(FMarginMillimeters / MillimetersPerInch * Resolution.X);
  const MarginY         = Round(FMarginMillimeters / MillimetersPerInch * Resolution.Y);
  const Margin          = TSize.Create(MarginX, MarginY);

  Result := CalculateContentRect(PrintableSize, PaperSize, PrintableOrigin, Margin);
end;

class function TMarkdownPrintDocument.CalculateContentRect(const PrintableSize, PaperSize: TSize; const PrintableOrigin: TPoint; const Margin: TSize): TRect;
begin
  const UnprintableRight  = PaperSize.cx - PrintableOrigin.X - PrintableSize.cx;
  const UnprintableBottom = PaperSize.cy - PrintableOrigin.Y - PrintableSize.cy;

  const Left   = Max(Margin.cx, PrintableOrigin.X) - PrintableOrigin.X;
  const Top    = Max(Margin.cy, PrintableOrigin.Y) - PrintableOrigin.Y;
  const Right  = PrintableSize.cx - (Max(Margin.cx, UnprintableRight) - UnprintableRight);
  const Bottom = PrintableSize.cy - (Max(Margin.cy, UnprintableBottom) - UnprintableBottom);

  Result := TRect.Create(Left, Top, Right, Bottom);
end;

class function TMarkdownPrintDocument.DevicePixelsPerInch(const Canvas: TCanvas): TPoint;
begin
  Result := TPoint.Create(GetDeviceCaps(Canvas.Handle, LOGPIXELSX), GetDeviceCaps(Canvas.Handle, LOGPIXELSY));
end;

function TMarkdownPrintDocument.GetDisplayList: IMarkdownDisplayList;
begin
  Result := FModel.DisplayList;
end;

function TMarkdownPrintDocument.GetDocument: IMarkdownDocument;
begin
  Result := FModel.Document;
end;

function TMarkdownPrintDocument.GetContentHeight: Single;
begin
  RequireLayout;

  Result := FPagination.ContentHeight;
end;

function TMarkdownPrintDocument.GetPixelsPerInch: Integer;
begin
  Result := ReferencePixelsPerInch;
end;

function TMarkdownPrintDocument.GetOnExtensionError: TMarkdownExtensionErrorEvent;
begin
  Result := FModel.OnExtensionError;
end;

procedure TMarkdownPrintDocument.SetOnExtensionError(const Value: TMarkdownExtensionErrorEvent);
begin
  FModel.OnExtensionError := Value;
end;

function TMarkdownPrintDocument.GetExtensionData: IMarkdownExtensionData;
begin
  Result := FModel.ExtensionData;
end;

procedure TMarkdownPrintDocument.SetExtensionData(const Value: IMarkdownExtensionData);
begin
  FModel.ExtensionData := Value;
end;

end.

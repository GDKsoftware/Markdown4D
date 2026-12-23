unit Markdown4D.Vcl.Painter;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

// C++Builder: inside Markdown4d::Vcl the generated header would look up Vcl::
// in this namespace, so it gets an alias for each VCL namespace it names.
(*$HPPEMIT 'namespace Markdown4d { namespace Vcl { namespace Graphics = ::Vcl::Graphics; } }'*)

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Types,
  System.Generics.Collections,
  Winapi.Windows,
  Vcl.Graphics,
  Markdown4D.Image.Rasterizer,
  Markdown4D.Layout.Defaults,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.MeasureCache,
  Markdown4D.Vcl.DirectWriteText;

type
  /// <summary>
  /// How the VCL controls measure and draw text: through GDI, or through DirectWrite,
  /// which draws colour emoji in colour. Line height and baseline come from GDI either
  /// way, so the choice changes only the widths of text, not its vertical layout.
  /// </summary>
  TMarkdownTextRendering = (Gdi, DirectWrite);

  TMarkdownVclImageResolver = reference to function(const Source: string): TGraphic;

  TMarkdownVclBrokenImageQuery = reference to function(const Source: string): Boolean;

  TMarkdownVclPainter = class(TInterfacedObject, IPainter)
  private
    const
      OpaqueAlpha = $FF;
      PlaceholderBorderColor = TLayoutColor($FF9E9E9E);
      PlaceholderStrokeWidth = 1;
      BrokenImageCrossColor = TLayoutColor($FFC0392B);
      // Room around a wedge or a stroke for the pixels its anti-aliased edge
      // reaches into.
      WedgeBufferMargin = 2;
      UnsupportedTextRenderingMessage = 'Unsupported text rendering: %d';
      InvalidLayoutScaleMessage = 'The layout scale must be at least 1: %d';
    var
      FCanvas: TCanvas;
      FPixelsPerInch: Integer;
      FSavedStates: TStack<Integer>;
      FFamilyCache: TDictionary<string, string>;
      FMetricsCache: TDictionary<string, TTextMetric>;
      FMeasureCache: TMarkdownMeasureCache;
      FLastMetricsFont: TMarkdownFontStyle;
      FLastMetricsPixelsPerInch: Integer;
      FLastMetrics: TTextMetric;
      FHasLastMetrics: Boolean;
      FAppliedFontKey: string;
      FHasAppliedFont: Boolean;
      FImageResolver: TMarkdownVclImageResolver;
      FBrokenImageQuery: TMarkdownVclBrokenImageQuery;
      FTextRendering: TMarkdownTextRendering;
      FDirectWriteText: TMarkdownDirectWriteText;
      FOwnsDirectWriteText: Boolean;
      FPendingRuns: TList<TMarkdownDirectWriteRun>;
      FLayoutScale: Integer;
      FClipWithRegion: Boolean;
    procedure SetTextRendering(const Value: TMarkdownTextRendering);
    procedure FlushText;
    function TextWidth(const Text: string; const Font: TMarkdownFontStyle): Single;
    function GdiCharacterEdges(const Text: string; const Font: TMarkdownFontStyle): TArray<Single>;
    procedure DrawGdiText(const Left, BaselineY: Single; const Text: string; const Font: TMarkdownFontStyle;
                          const Color: TLayoutColor);
    function DirectWriteText: TMarkdownDirectWriteText;
    function DirectWriteFontOf(const Font: TMarkdownFontStyle): TMarkdownDirectWriteFont;
    procedure ApplyFont(const Font: TMarkdownFontStyle);
    function FontKey(const Font: TMarkdownFontStyle): string;
    function FontPixelHeight(const Font: TMarkdownFontStyle): Integer;
    function ResolveFamilyName(const FamilyName: string): string;
    class function LookupFamilyName(const FamilyName: string): string;
    class function IsFamilyInstalled(const FamilyName: string): Boolean;
    function TextMetricsOf(const Font: TMarkdownFontStyle): TTextMetric;
    function LookupTextMetrics(const Font: TMarkdownFontStyle): TTextMetric;
    function MeasureCache: TMarkdownMeasureCache;
    procedure FillRectOpaque(const Bounds: TLayoutRectF; const Color: TLayoutColor);
    procedure FillRectBlended(const Bounds: TLayoutRectF; const Color: TLayoutColor);
    procedure DrawResolvedImage(const Bounds: TLayoutRectF; const Graphic: TGraphic; const SourceRect: TLayoutRectF);
    procedure BlitBitmap(const Bounds: TLayoutRectF; const Bitmap: TBitmap; const SourceRect: TLayoutRectF);
    function VisiblePart(const Extent: TRect): TRect;
    procedure BlendRaster(const Raster: TMarkdownPixelRaster; const Left, Top: Integer);
    procedure SetLayoutScale(const Value: Integer);
    function LayoutAdvances(const Text: string; const Font: TMarkdownFontStyle): TArray<Integer>;
    procedure IntersectClipRegion(const DeviceBounds: TRect);
    procedure DrawPlaceholderFrame(const Bounds: TLayoutRectF; const StrokeWidth: Integer);
    procedure DrawImagePlaceholder(const Bounds: TLayoutRectF);
    procedure DrawBrokenImagePlaceholder(const Bounds: TLayoutRectF);
    procedure BlendContours(const Contours: TArray<TArray<TLayoutPointF>>; const Color: TLayoutColor);
    class function WedgeOutlineLoops(const Center: TLayoutPointF;
      const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single): TArray<TArray<TLayoutPointF>>;
    class function WedgePath(const Center: TLayoutPointF;
      const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single): TArray<TLayoutPointF>;
    class function PremultipliedPixel(const Color: TLayoutColor): Cardinal;
    class function ToVclColor(const Color: TLayoutColor): TColor;
    class function ToDeviceRect(const Bounds: TLayoutRectF): TRect;
    class function OpaqueBlendFunction: TBlendFunction;

  protected
    /// <summary>
    /// How many units of the canvas make one unit of the layout the painter draws. The
    /// coordinates and font sizes it is given are already in units of the canvas; GDI
    /// text keeps the advance of every character as measured at the layout size, so a
    /// run fills the width the layout gave it, and the frames of missing images keep
    /// their width. 1 suits a screen; more records a page at a finer resolution.
    /// </summary>
    property LayoutScale: Integer read FLayoutScale write SetLayoutScale;
    /// <summary>
    /// Clips with a region in device units rather than a clip rectangle. Some readers
    /// of a recorded metafile place a clip rectangle without the offset they give
    /// everything else.
    /// </summary>
    property ClipWithRegion: Boolean read FClipWithRegion write FClipWithRegion;

  public
    /// <summary>
    /// <c>DirectWriteText</c> is the DirectWrite text engine, with its cached layouts,
    /// that the painter shares with its owner; nil gives the painter one of its own.
    /// </summary>
    constructor Create(const Canvas: TCanvas; const PixelsPerInch: Integer = ReferencePixelsPerInch;
                       const TextRendering: TMarkdownTextRendering = TMarkdownTextRendering.Gdi;
                       const DirectWriteText: TMarkdownDirectWriteText = nil);
    destructor Destroy; override;
    function MeasureText(const Text: string; const Font: TMarkdownFontStyle): TLayoutSizeF;
    /// <summary>
    /// The right edge of every character of <c>Text</c>, measured from its start, in
    /// one call. Cheaper than measuring each prefix when a whole line has to be wrapped.
    /// </summary>
    function CharacterEdges(const Text: string; const Font: TMarkdownFontStyle): TArray<Single>;
    function LineHeight(const Font: TMarkdownFontStyle): Single;
    function Baseline(const Font: TMarkdownFontStyle): Single;
    procedure DrawTextRun(const TopLeft: TLayoutPointF; const Text: string; const Font: TMarkdownFontStyle;
      const Color: TLayoutColor);
    procedure FillRect(const Bounds: TLayoutRectF; const Color: TLayoutColor);
    procedure DrawRect(const Bounds: TLayoutRectF; const Color: TLayoutColor; const StrokeWidth: Single);
    procedure DrawLine(const StartPoint, EndPoint: TLayoutPointF; const Color: TLayoutColor;
      const StrokeWidth: Single);
    procedure DrawImage(const Bounds: TLayoutRectF; const Source: string; const SourceRect: TLayoutRectF);
    procedure FillWedge(const Center: TLayoutPointF; const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single;
      const Color: TLayoutColor);
    procedure DrawWedge(const Center: TLayoutPointF; const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single;
      const Color: TLayoutColor; const StrokeWidth: Single);
    procedure FillPolygon(const Points: TArray<TLayoutPointF>; const Color: TLayoutColor);
    procedure DrawPolygon(const Points: TArray<TLayoutPointF>; const Color: TLayoutColor; const StrokeWidth: Single);
    procedure SaveState;
    procedure SetClip(const Bounds: TLayoutRectF);
    procedure RestoreState;
    property PixelsPerInch: Integer read FPixelsPerInch write FPixelsPerInch;
    property ImageResolver: TMarkdownVclImageResolver read FImageResolver write FImageResolver;
    property BrokenImageQuery: TMarkdownVclBrokenImageQuery read FBrokenImageQuery write FBrokenImageQuery;
    /// <summary>How text is measured and drawn. Changing it drops the measured widths.</summary>
    property TextRendering: TMarkdownTextRendering read FTextRendering write SetTextRendering;
  end;

implementation

uses
  System.Math,
  Vcl.Forms,
  Markdown4D.Defines,
  Markdown4D.Viewer.Shared;

constructor TMarkdownVclPainter.Create(const Canvas: TCanvas; const PixelsPerInch: Integer;
                                       const TextRendering: TMarkdownTextRendering;
                                       const DirectWriteText: TMarkdownDirectWriteText);
begin
  inherited Create;

  FCanvas := Canvas;
  FPixelsPerInch := PixelsPerInch;
  FTextRendering := TextRendering;
  FDirectWriteText := DirectWriteText;
  FPendingRuns := TList<TMarkdownDirectWriteRun>.Create;
  FSavedStates := TStack<Integer>.Create;
  FFamilyCache := TDictionary<string, string>.Create;
  FMetricsCache := TDictionary<string, TTextMetric>.Create;
  FLayoutScale := 1;
end;

destructor TMarkdownVclPainter.Destroy;
begin
  FlushText;
  FPendingRuns.Free;
  if FOwnsDirectWriteText then
    FDirectWriteText.Free;
  FMeasureCache.Free;
  FMetricsCache.Free;
  FFamilyCache.Free;
  FSavedStates.Free;

  inherited Destroy;
end;

function TMarkdownVclPainter.MeasureText(const Text: string; const Font: TMarkdownFontStyle): TLayoutSizeF;
begin
  if MeasureCache.TryGetSize(Text, Font, FPixelsPerInch, Result) then
    Exit;

  const Width = TextWidth(Text, Font);
  const Metrics = TextMetricsOf(Font);
  Result := TLayoutSizeF.Create(Width, Metrics.tmHeight + Metrics.tmExternalLeading);
  MeasureCache.Add(Text, Font, FPixelsPerInch, Result);
end;

function TMarkdownVclPainter.CharacterEdges(const Text: string; const Font: TMarkdownFontStyle): TArray<Single>;
begin
  case FTextRendering of
    TMarkdownTextRendering.Gdi:
      Result := GdiCharacterEdges(Text, Font);
    TMarkdownTextRendering.DirectWrite:
    begin
      const DirectWriteFont = DirectWriteFontOf(Font);
      Result := DirectWriteText.CharacterEdges(Text, DirectWriteFont);
    end;
  else
    raise ENotSupportedException.CreateFmt(UnsupportedTextRenderingMessage, [Ord(FTextRendering)]);
  end;
end;

function TMarkdownVclPainter.GdiCharacterEdges(const Text: string; const Font: TMarkdownFontStyle): TArray<Single>;
begin
  SetLength(Result, Length(Text));
  if Text.IsEmpty then
    Exit;

  ApplyFont(Font);
  var Extents: TArray<Integer>;
  SetLength(Extents, Length(Text));
  var Size: TSize;
  Winapi.Windows.GetTextExtentExPoint(FCanvas.Handle, PChar(Text), Length(Text), 0, nil, @Extents[0], Size);

  for var CharIndex := 0 to High(Extents) do
  begin
    Result[CharIndex] := Extents[CharIndex];
  end;
end;

function TMarkdownVclPainter.TextWidth(const Text: string; const Font: TMarkdownFontStyle): Single;
begin
  case FTextRendering of
    TMarkdownTextRendering.Gdi:
    begin
      ApplyFont(Font);
      Result := FCanvas.TextExtent(Text).cx;
    end;
    TMarkdownTextRendering.DirectWrite:
    begin
      const DirectWriteFont = DirectWriteFontOf(Font);
      Result := DirectWriteText.MeasureWidth(Text, DirectWriteFont);
    end;
  else
    raise ENotSupportedException.CreateFmt(UnsupportedTextRenderingMessage, [Ord(FTextRendering)]);
  end;
end;

function TMarkdownVclPainter.LineHeight(const Font: TMarkdownFontStyle): Single;
begin
  const Metrics = TextMetricsOf(Font);
  Result := Metrics.tmHeight + Metrics.tmExternalLeading;
end;

function TMarkdownVclPainter.Baseline(const Font: TMarkdownFontStyle): Single;
begin
  Result := TextMetricsOf(Font).tmAscent;
end;

procedure TMarkdownVclPainter.DrawTextRun(const TopLeft: TLayoutPointF; const Text: string;
  const Font: TMarkdownFontStyle; const Color: TLayoutColor);
begin
  const BaselineY = TopLeft.Y + TextMetricsOf(Font).tmAscent;
  case FTextRendering of
    TMarkdownTextRendering.Gdi:
    begin
      DrawGdiText(TopLeft.X, BaselineY, Text, Font, Color);
    end;
    TMarkdownTextRendering.DirectWrite:
    begin
      const DirectWriteFont = DirectWriteFontOf(Font);
      const Run = DirectWriteText.PrepareRun(FCanvas.Handle, TopLeft.X, BaselineY, Text, DirectWriteFont,
                                             ToVclColor(Color));
      FPendingRuns.Add(Run);
    end;
  else
    raise ENotSupportedException.CreateFmt(UnsupportedTextRenderingMessage, [Ord(FTextRendering)]);
  end;
end;

procedure TMarkdownVclPainter.DrawGdiText(const Left, BaselineY: Single; const Text: string;
                                          const Font: TMarkdownFontStyle; const Color: TLayoutColor);
begin
  const Advances = LayoutAdvances(Text, Font);

  ApplyFont(Font);
  FCanvas.Font.Color := ToVclColor(Color);
  FCanvas.Brush.Style := bsClear;

  const Handle = FCanvas.Handle;
  const PreviousAlign = GetTextAlign(Handle);
  SetTextAlign(Handle, TA_LEFT or TA_BASELINE);
  SetBkMode(Handle, TRANSPARENT);
  if Length(Advances) = 0 then
    ExtTextOut(Handle, Round(Left), Round(BaselineY), 0, nil, PChar(Text), Length(Text), nil)
  else
    ExtTextOut(Handle, Round(Left), Round(BaselineY), 0, nil, PChar(Text), Length(Text), @Advances[0]);
  SetTextAlign(Handle, PreviousAlign);
end;

// GDI rounds the advance of every character to a whole unit at the size it
// draws; at a size LayoutScale times the one the layout measured, the run
// would no longer end where the layout ends it. Empty leaves them to GDI.
function TMarkdownVclPainter.LayoutAdvances(const Text: string; const Font: TMarkdownFontStyle): TArray<Integer>;
begin
  Result := [];
  if (FLayoutScale = 1) or Text.IsEmpty then
    Exit;

  var LayoutFont := Font;
  LayoutFont.Size := Font.Size / FLayoutScale;
  const Edges = GdiCharacterEdges(Text, LayoutFont);

  SetLength(Result, Length(Edges));
  var PreviousEdge: Single := 0;
  for var CharIndex := 0 to High(Edges) do
  begin
    Result[CharIndex] := Round((Edges[CharIndex] - PreviousEdge) * FLayoutScale);
    PreviousEdge := Edges[CharIndex];
  end;
end;

procedure TMarkdownVclPainter.SetTextRendering(const Value: TMarkdownTextRendering);
begin
  if Value = FTextRendering then
    Exit;

  FlushText;
  FTextRendering := Value;
  FreeAndNil(FMeasureCache);
end;

procedure TMarkdownVclPainter.SetLayoutScale(const Value: Integer);
begin
  if Value < 1 then
    raise EMarkdownError.CreateFmt(InvalidLayoutScaleMessage, [Value]);

  FLayoutScale := Value;
end;

// Text drawn through DirectWrite waits until something else is drawn, so the runs
// in between are drawn together; anything drawn over or under them, and every
// change of clip, comes after.
procedure TMarkdownVclPainter.FlushText;
begin
  if FPendingRuns.Count = 0 then
    Exit;

  const Runs = FPendingRuns.ToArray;
  FPendingRuns.Clear;
  DirectWriteText.DrawRuns(FCanvas.Handle, Runs);
end;

function TMarkdownVclPainter.DirectWriteText: TMarkdownDirectWriteText;
begin
  if FDirectWriteText = nil then
  begin
    FDirectWriteText := TMarkdownDirectWriteText.Create;
    FOwnsDirectWriteText := True;
  end;

  Result := FDirectWriteText;
end;

// A negative GDI font height is the em height, which is what DirectWrite takes as
// its font size when one device pixel is one DIP.
function TMarkdownVclPainter.DirectWriteFontOf(const Font: TMarkdownFontStyle): TMarkdownDirectWriteFont;
begin
  const FamilyName = ResolveFamilyName(Font.FamilyName);
  const EmHeight = Abs(FontPixelHeight(Font));
  const Styles = TMarkdownViewerShared.FontStylesOf(Font);
  Result := TMarkdownDirectWriteFont.Create(FamilyName, EmHeight, Styles);
end;

procedure TMarkdownVclPainter.FillRect(const Bounds: TLayoutRectF; const Color: TLayoutColor);
begin
  FlushText;

  const Alpha = TMarkdownViewerShared.AlphaOf(Color);
  if Alpha = 0 then
    Exit;

  if Alpha = OpaqueAlpha then
    FillRectOpaque(Bounds, Color)
  else
    FillRectBlended(Bounds, Color);
end;

procedure TMarkdownVclPainter.FillRectOpaque(const Bounds: TLayoutRectF; const Color: TLayoutColor);
begin
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := ToVclColor(Color);
  FCanvas.FillRect(ToDeviceRect(Bounds));
end;

procedure TMarkdownVclPainter.FillRectBlended(const Bounds: TLayoutRectF; const Color: TLayoutColor);
begin
  const Cell = TBitmap.Create;
  try
    Cell.PixelFormat := pf32bit;
    Cell.SetSize(1, 1);
    PCardinal(Cell.ScanLine[0])^ := PremultipliedPixel(Color);

    const Dest = ToDeviceRect(Bounds);
    const Blend = OpaqueBlendFunction;
    AlphaBlend(FCanvas.Handle, Dest.Left, Dest.Top, Dest.Width, Dest.Height, Cell.Canvas.Handle, 0, 0, 1, 1, Blend);
  finally
    Cell.Free;
  end;
end;

procedure TMarkdownVclPainter.DrawRect(const Bounds: TLayoutRectF; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FlushText;

  const IsInvisible = (TMarkdownViewerShared.AlphaOf(Color) = 0) or (StrokeWidth <= 0);
  if IsInvisible then
    Exit;

  FCanvas.Pen.Style := psSolid;
  FCanvas.Pen.Color := ToVclColor(Color);
  FCanvas.Pen.Width := Round(StrokeWidth);
  if FCanvas.Pen.Width < 1 then
    FCanvas.Pen.Width := 1;
  FCanvas.Brush.Style := bsClear;

  const Dest = ToDeviceRect(Bounds);
  FCanvas.Rectangle(Dest.Left, Dest.Top, Dest.Right, Dest.Bottom);
end;

procedure TMarkdownVclPainter.DrawLine(const StartPoint, EndPoint: TLayoutPointF; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FlushText;

  if TMarkdownViewerShared.AlphaOf(Color) = 0 then
    Exit;

  FCanvas.Pen.Style := psSolid;
  FCanvas.Pen.Color := ToVclColor(Color);
  FCanvas.Pen.Width := Round(StrokeWidth);
  if FCanvas.Pen.Width < 1 then
    FCanvas.Pen.Width := 1;

  FCanvas.MoveTo(Round(StartPoint.X), Round(StartPoint.Y));
  FCanvas.LineTo(Round(EndPoint.X), Round(EndPoint.Y));
end;

procedure TMarkdownVclPainter.DrawImage(const Bounds: TLayoutRectF; const Source: string;
  const SourceRect: TLayoutRectF);
begin
  FlushText;

  var Graphic: TGraphic := nil;
  if Assigned(FImageResolver) then
    Graphic := FImageResolver(Source);

  const IsAvailable = (Graphic <> nil) and not Graphic.Empty;
  if IsAvailable then
  begin
    DrawResolvedImage(Bounds, Graphic, SourceRect);
    Exit;
  end;

  const IsBroken = Assigned(FBrokenImageQuery) and FBrokenImageQuery(Source);
  if IsBroken then
    DrawBrokenImagePlaceholder(Bounds)
  else
    DrawImagePlaceholder(Bounds);
end;

procedure TMarkdownVclPainter.DrawResolvedImage(const Bounds: TLayoutRectF; const Graphic: TGraphic;
  const SourceRect: TLayoutRectF);
begin
  if Graphic is TBitmap then
  begin
    BlitBitmap(Bounds, TBitmap(Graphic), SourceRect);
    Exit;
  end;

  const Converted = TBitmap.Create;
  try
    Converted.Assign(Graphic);
    BlitBitmap(Bounds, Converted, SourceRect);
  finally
    Converted.Free;
  end;
end;

procedure TMarkdownVclPainter.BlitBitmap(const Bounds: TLayoutRectF; const Bitmap: TBitmap;
  const SourceRect: TLayoutRectF);
begin
  var Source := TRect.Create(0, 0, Bitmap.Width, Bitmap.Height);
  const HasSourceRect = (SourceRect.Width > 0) and (SourceRect.Height > 0);
  if HasSourceRect then
    Source := ToDeviceRect(SourceRect);

  const Dest = ToDeviceRect(Bounds);
  const HasAlphaChannel = (Bitmap.PixelFormat = pf32bit) and (Bitmap.AlphaFormat <> afIgnored);
  if HasAlphaChannel then
  begin
    const Blend = OpaqueBlendFunction;
    AlphaBlend(FCanvas.Handle, Dest.Left, Dest.Top, Dest.Width, Dest.Height, Bitmap.Canvas.Handle,
      Source.Left, Source.Top, Source.Width, Source.Height, Blend);
    Exit;
  end;

  SetStretchBltMode(FCanvas.Handle, HALFTONE);
  SetBrushOrgEx(FCanvas.Handle, 0, 0, nil);
  StretchBlt(FCanvas.Handle, Dest.Left, Dest.Top, Dest.Width, Dest.Height, Bitmap.Canvas.Handle,
    Source.Left, Source.Top, Source.Width, Source.Height, SRCCOPY);
end;

// Filled strips rather than a pen: an image is clipped to its bounds, and when a
// recorded page is scaled GDI may round the centre of a pen along the right and
// bottom edges onto the clip, which loses them.
procedure TMarkdownVclPainter.DrawPlaceholderFrame(const Bounds: TLayoutRectF; const StrokeWidth: Integer);
begin
  const Frame = ToDeviceRect(Bounds);
  const InnerRight = Frame.Right - StrokeWidth;
  const InnerBottom = Frame.Bottom - StrokeWidth;

  FillRect(TLayoutRectF.Create(Frame.Left, Frame.Top, Frame.Right, Frame.Top + StrokeWidth), PlaceholderBorderColor);
  FillRect(TLayoutRectF.Create(Frame.Left, InnerBottom, Frame.Right, Frame.Bottom), PlaceholderBorderColor);
  FillRect(TLayoutRectF.Create(Frame.Left, Frame.Top, Frame.Left + StrokeWidth, Frame.Bottom), PlaceholderBorderColor);
  FillRect(TLayoutRectF.Create(InnerRight, Frame.Top, Frame.Right, Frame.Bottom), PlaceholderBorderColor);
end;

procedure TMarkdownVclPainter.DrawImagePlaceholder(const Bounds: TLayoutRectF);
begin
  DrawPlaceholderFrame(Bounds, PlaceholderStrokeWidth * FLayoutScale);
end;

procedure TMarkdownVclPainter.DrawBrokenImagePlaceholder(const Bounds: TLayoutRectF);
begin
  const StrokeWidth = PlaceholderStrokeWidth * FLayoutScale;
  DrawPlaceholderFrame(Bounds, StrokeWidth);
  DrawLine(TLayoutPointF.Create(Bounds.Left, Bounds.Top), TLayoutPointF.Create(Bounds.Right, Bounds.Bottom),
    BrokenImageCrossColor, StrokeWidth);
  DrawLine(TLayoutPointF.Create(Bounds.Right, Bounds.Top), TLayoutPointF.Create(Bounds.Left, Bounds.Bottom),
    BrokenImageCrossColor, StrokeWidth);
end;

procedure TMarkdownVclPainter.FillWedge(const Center: TLayoutPointF;
  const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single; const Color: TLayoutColor);
begin
  FlushText;

  const Alpha = TMarkdownViewerShared.AlphaOf(Color);
  if (Alpha = 0) or (OuterRadius <= 0) or (SweepAngle = 0) then
    Exit;

  const Path = WedgePath(Center, OuterRadius, InnerRadius, StartAngle, SweepAngle);
  if Length(Path) < 3 then
    Exit;

  // GDI has no anti-aliasing, which leaves pie and doughnut arcs jagged. Fill
  // the wedge into a small transparent buffer with coverage of its own and
  // alpha-blend that onto the canvas. Drawing wedges in order keeps shared
  // radial edges seam-free: a later wedge blends over its neighbour, not the gap.
  var MinX := Path[0].X;
  var MinY := Path[0].Y;
  var MaxX := Path[0].X;
  var MaxY := Path[0].Y;
  for var Index := 1 to High(Path) do
  begin
    MinX := Min(MinX, Path[Index].X);
    MinY := Min(MinY, Path[Index].Y);
    MaxX := Max(MaxX, Path[Index].X);
    MaxY := Max(MaxY, Path[Index].Y);
  end;

  const Extent = TRect.Create(Floor(MinX) - WedgeBufferMargin, Floor(MinY) - WedgeBufferMargin,
    Ceil(MaxX) + WedgeBufferMargin, Ceil(MaxY) + WedgeBufferMargin);
  const Buffer = VisiblePart(Extent);
  if Buffer.IsEmpty then
    Exit;

  const Left = Buffer.Left;
  const Top = Buffer.Top;
  const BufferWidth = Buffer.Width;
  const BufferHeight = Buffer.Height;

  // A shape whose extent holds more pixels than a raster may is left undrawn.
  if not TMarkdownPixelRaster.Fits(BufferWidth, BufferHeight) then
    Exit;

  var Local: TArray<TLayoutPointF>;
  SetLength(Local, Length(Path));
  for var Index := 0 to High(Path) do
  begin
    Local[Index] := TLayoutPointF.Create(Path[Index].X - Left, Path[Index].Y - Top);
  end;

  const Raster = TMarkdownPolygonRasterizer.Fill(Local, Color, BufferWidth, BufferHeight);

  BlendRaster(Raster, Left, Top);
end;

// The part of the extent of a shape that the canvas can show, so a shape that
// runs far past the view costs what is seen of it. Empty when nothing of it
// can show. A metafile is left alone: its clip box is that of the reference
// device, not of the page being recorded.
function TMarkdownVclPainter.VisiblePart(const Extent: TRect): TRect;
begin
  Result := Extent;

  const IsRecording = (GetObjectType(FCanvas.Handle) = OBJ_ENHMETADC);
  if IsRecording then
    Exit;

  var Clip: TRect;
  const Region = GetClipBox(FCanvas.Handle, Clip);

  const IsClipUnknown = (Region = ERROR);
  if IsClipUnknown then
    Exit;

  const ShowsNothing = (Region = NULLREGION);
  if ShowsNothing then
  begin
    Result := TRect.Empty;
    Exit;
  end;

  Result := TRect.Intersect(Extent, Clip);
end;

// Hands a premultiplied BGRA buffer to GDI through a top-down DIB section,
// which is the one path that blends per-pixel alpha onto a device context.
procedure TMarkdownVclPainter.BlendRaster(const Raster: TMarkdownPixelRaster; const Left, Top: Integer);
begin
  if Raster.IsEmpty then
    Exit;

  var Info: TBitmapInfo;
  FillChar(Info, SizeOf(Info), 0);
  Info.bmiHeader.biSize := SizeOf(TBitmapInfoHeader);
  Info.bmiHeader.biWidth := Raster.Width;
  Info.bmiHeader.biHeight := -Raster.Height;
  Info.bmiHeader.biPlanes := 1;
  Info.bmiHeader.biBitCount := 32;
  Info.bmiHeader.biCompression := BI_RGB;

  var Bits: Pointer := nil;
  const Section = CreateDIBSection(FCanvas.Handle, Info, DIB_RGB_COLORS, Bits, 0, 0);
  if (Section = 0) or (Bits = nil) then
  begin
    if Section <> 0 then
      DeleteObject(Section);
    Exit;
  end;

  try
    Move(Raster.Pixels[0], Bits^, Length(Raster.Pixels));

    const Memory = CreateCompatibleDC(FCanvas.Handle);
    if Memory = 0 then
      Exit;

    try
      const Previous = SelectObject(Memory, Section);
      try
        var Blend: TBlendFunction;
        Blend.BlendOp := AC_SRC_OVER;
        Blend.BlendFlags := 0;
        Blend.SourceConstantAlpha := OpaqueAlpha;
        Blend.AlphaFormat := AC_SRC_ALPHA;

        AlphaBlend(FCanvas.Handle, Left, Top, Raster.Width, Raster.Height,
          Memory, 0, 0, Raster.Width, Raster.Height, Blend);
      finally
        SelectObject(Memory, Previous);
      end;
    finally
      DeleteDC(Memory);
    end;
  finally
    DeleteObject(Section);
  end;
end;

// Builds an anti-aliasable float path for a pie slice or doughnut sector, using
// a 0deg-at-3-o'clock clockwise polar convention that matches the chart labels.
class function TMarkdownVclPainter.WedgePath(const Center: TLayoutPointF;
  const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single): TArray<TLayoutPointF>;
const
  DegreesToRadians = Pi / 180;
  SegmentDegrees = 1.5;
begin
  const Steps = Max(1, Ceil(Abs(SweepAngle) / SegmentDegrees));
  const HasHole = (InnerRadius > 0);

  var PointCount := Steps + 1;
  if HasHole then
    PointCount := PointCount + (Steps + 1)
  else
    PointCount := PointCount + 1;

  SetLength(Result, PointCount);

  var Index := 0;
  for var Step := 0 to Steps do
  begin
    const Angle = (StartAngle + SweepAngle * Step / Steps) * DegreesToRadians;
    Result[Index] := TLayoutPointF.Create(Center.X + OuterRadius * Cos(Angle), Center.Y + OuterRadius * Sin(Angle));
    Inc(Index);
  end;

  if HasHole then
  begin
    for var Step := Steps downto 0 do
    begin
      const Angle = (StartAngle + SweepAngle * Step / Steps) * DegreesToRadians;
      Result[Index] := TLayoutPointF.Create(Center.X + InnerRadius * Cos(Angle), Center.Y + InnerRadius * Sin(Angle));
      Inc(Index);
    end;
  end
  else
  begin
    Result[Index] := TLayoutPointF.Create(Center.X, Center.Y);
  end;
end;

procedure TMarkdownVclPainter.FillPolygon(const Points: TArray<TLayoutPointF>; const Color: TLayoutColor);
begin
  FlushText;

  const Alpha = TMarkdownViewerShared.AlphaOf(Color);
  if (Alpha = 0) or (Length(Points) < 3) then
    Exit;

  // GDI fills a polygon without anti-aliasing, which shows on the slanted
  // strokes of a radical sign or a stretched parenthesis. The same coverage
  // rasterizer that draws the wedges gives every polygon smooth edges.
  BlendContours([Points], Color);
end;

// Strokes a polygon by turning it into the same kind of stroke band the SVG
// engine builds for a path (TMarkdownPolygonRasterizer.StrokeContours: a quad
// per edge plus a round join per vertex), then rasterizes and blends it exactly
// as FillWedge does its slice, so a mermaid diamond or stadium border is as
// anti-aliased as the pie chart beside it instead of a plain GDI staircase.
procedure TMarkdownVclPainter.DrawPolygon(const Points: TArray<TLayoutPointF>; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FlushText;

  const IsInvisible = (TMarkdownViewerShared.AlphaOf(Color) = 0) or (StrokeWidth <= 0) or (Length(Points) < 3);
  if IsInvisible then
    Exit;

  const Contours = TMarkdownPolygonRasterizer.StrokeContours(Points, True, StrokeWidth / 2, True, False);
  BlendContours(Contours, Color);
end;

// A wedge's outline is one closed loop (arc plus the straight radii that close
// it) for any partial slice, hole or not: WedgePath already produces exactly
// that shape today for filling. The one case it cannot be reused for is a full
// turn, where its forward-then-backward arcs coincide and would stroke as two
// exactly overlapping, oppositely wound bands that cancel each other out under
// the non-zero rule; a full circle (mermaid's circle node) or a full annulus is
// instead its own outer and, if there is a hole, inner circle.
procedure TMarkdownVclPainter.DrawWedge(const Center: TLayoutPointF;
  const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FlushText;

  const IsInvisible = (TMarkdownViewerShared.AlphaOf(Color) = 0) or (StrokeWidth <= 0) or (OuterRadius <= 0) or
    (SweepAngle = 0);
  if IsInvisible then
    Exit;

  const HalfWidth = StrokeWidth / 2;
  const Loops = WedgeOutlineLoops(Center, OuterRadius, InnerRadius, StartAngle, SweepAngle);

  var Contours: TArray<TArray<TLayoutPointF>> := nil;
  for var Loop in Loops do
  begin
    Contours := Contours + TMarkdownPolygonRasterizer.StrokeContours(Loop, True, HalfWidth, True, False);
  end;

  BlendContours(Contours, Color);
end;

class function TMarkdownVclPainter.WedgeOutlineLoops(const Center: TLayoutPointF;
  const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single): TArray<TArray<TLayoutPointF>>;
begin
  const IsFullTurn = Abs(SweepAngle) >= 360;
  if not IsFullTurn then
  begin
    Result := [WedgePath(Center, OuterRadius, InnerRadius, StartAngle, SweepAngle)];
    Exit;
  end;

  Result := [TMarkdownPolygonRasterizer.Disc(Center, OuterRadius)];
  if InnerRadius > 0 then
    Result := Result + [TMarkdownPolygonRasterizer.Disc(Center, InnerRadius)];
end;

// Shared tail for DrawPolygon and DrawWedge: sizes a buffer to the contours'
// own extent (the stroke geometry already reaches half a stroke width beyond
// the source points), fills every contour into it as one figure, and blends
// it onto the canvas through the same DIB path FillWedge uses.
procedure TMarkdownVclPainter.BlendContours(const Contours: TArray<TArray<TLayoutPointF>>; const Color: TLayoutColor);
begin
  if Length(Contours) = 0 then
    Exit;

  var MinX := Contours[0][0].X;
  var MinY := Contours[0][0].Y;
  var MaxX := Contours[0][0].X;
  var MaxY := Contours[0][0].Y;
  for var Contour in Contours do
  begin
    for var Point in Contour do
    begin
      MinX := Min(MinX, Point.X);
      MinY := Min(MinY, Point.Y);
      MaxX := Max(MaxX, Point.X);
      MaxY := Max(MaxY, Point.Y);
    end;
  end;

  const Extent = TRect.Create(Floor(MinX) - WedgeBufferMargin, Floor(MinY) - WedgeBufferMargin,
    Ceil(MaxX) + WedgeBufferMargin, Ceil(MaxY) + WedgeBufferMargin);
  const Buffer = VisiblePart(Extent);
  if Buffer.IsEmpty then
    Exit;

  const Left = Buffer.Left;
  const Top = Buffer.Top;
  const BufferWidth = Buffer.Width;
  const BufferHeight = Buffer.Height;

  // A shape whose extent holds more pixels than a raster may is left undrawn.
  if not TMarkdownPixelRaster.Fits(BufferWidth, BufferHeight) then
    Exit;

  var Translated: TArray<TArray<TLayoutPointF>>;
  SetLength(Translated, Length(Contours));
  for var ContourIndex := 0 to High(Contours) do
  begin
    SetLength(Translated[ContourIndex], Length(Contours[ContourIndex]));
    for var PointIndex := 0 to High(Contours[ContourIndex]) do
    begin
      const Point = Contours[ContourIndex][PointIndex];
      Translated[ContourIndex][PointIndex] := TLayoutPointF.Create(Point.X - Left, Point.Y - Top);
    end;
  end;

  var Raster := TMarkdownPixelRaster.Create(BufferWidth, BufferHeight);
  TMarkdownPolygonRasterizer.FillContoursInto(Raster, Translated, Color);

  BlendRaster(Raster, Left, Top);
end;

procedure TMarkdownVclPainter.SaveState;
begin
  FlushText;

  FSavedStates.Push(SaveDC(FCanvas.Handle));
end;

procedure TMarkdownVclPainter.SetClip(const Bounds: TLayoutRectF);
begin
  FlushText;

  const DeviceBounds = ToDeviceRect(Bounds);
  if FClipWithRegion then
  begin
    IntersectClipRegion(DeviceBounds);
  end
  else
  begin
    IntersectClipRect(FCanvas.Handle, DeviceBounds.Left, DeviceBounds.Top, DeviceBounds.Right, DeviceBounds.Bottom);
  end;
end;

procedure TMarkdownVclPainter.IntersectClipRegion(const DeviceBounds: TRect);
begin
  var Corners: array[0..1] of TPoint;
  Corners[0] := DeviceBounds.TopLeft;
  Corners[1] := DeviceBounds.BottomRight;
  LPtoDP(FCanvas.Handle, Corners, Length(Corners));

  const Region = CreateRectRgn(Corners[0].X, Corners[0].Y, Corners[1].X, Corners[1].Y);
  try
    ExtSelectClipRgn(FCanvas.Handle, Region, RGN_AND);
  finally
    DeleteObject(Region);
  end;
end;

procedure TMarkdownVclPainter.RestoreState;
begin
  FlushText;

  if FSavedStates.Count = 0 then
    raise EMarkdownError.Create(UnbalancedRestoreMessage);

  RestoreDC(FCanvas.Handle, FSavedStates.Pop);
  FCanvas.Refresh;
end;

procedure TMarkdownVclPainter.ApplyFont(const Font: TMarkdownFontStyle);
begin
  const Key = FontKey(Font);
  if FHasAppliedFont and (Key = FAppliedFontKey) then
    Exit;

  FCanvas.Font.Name := ResolveFamilyName(Font.FamilyName);
  FCanvas.Font.Height := FontPixelHeight(Font);
  FCanvas.Font.Style := TMarkdownViewerShared.FontStylesOf(Font);
  // Force ClearType so text drawn onto the offscreen buffer stays as crisp as the
  // rest of the OS; the default quality falls back to softer greyscale antialiasing.
  FCanvas.Font.Quality := TFontQuality.fqClearTypeNatural;

  FAppliedFontKey := Key;
  FHasAppliedFont := True;
end;

function TMarkdownVclPainter.FontPixelHeight(const Font: TMarkdownFontStyle): Integer;
begin
  Result := -Round(Font.Size * FPixelsPerInch / ReferencePixelsPerInch);
end;

function TMarkdownVclPainter.FontKey(const Font: TMarkdownFontStyle): string;
begin
  Result := Format('%s|%d|%d', [ResolveFamilyName(Font.FamilyName), FontPixelHeight(Font),
    Byte(TMarkdownViewerShared.FontStylesOf(Font))]);
end;

function TMarkdownVclPainter.ResolveFamilyName(const FamilyName: string): string;
begin
  if FFamilyCache.TryGetValue(FamilyName, Result) then
    Exit;

  Result := LookupFamilyName(FamilyName);
  FFamilyCache.Add(FamilyName, Result);
end;

class function TMarkdownVclPainter.LookupFamilyName(const FamilyName: string): string;
begin
  if TMarkdownViewerShared.TryResolveGenericFamily(FamilyName, Result) then
    Exit;

  if IsFamilyInstalled(FamilyName) then
  begin
    Result := FamilyName;
    Exit;
  end;

  Result := DefaultFallbackFamilyName;
end;

class function TMarkdownVclPainter.IsFamilyInstalled(const FamilyName: string): Boolean;
begin
  Result := Screen.Fonts.IndexOf(FamilyName) >= 0;
end;

// Created on the first measurement: the viewer makes a painter for every paint,
// and only the one it lays out with measures.
function TMarkdownVclPainter.MeasureCache: TMarkdownMeasureCache;
begin
  if FMeasureCache = nil then
    FMeasureCache := TMarkdownMeasureCache.Create;

  Result := FMeasureCache;
end;

// Layout asks for the line height and the baseline of nearly every run, mostly
// in the font it asked for last; that answer comes without building a key.
function TMarkdownVclPainter.TextMetricsOf(const Font: TMarkdownFontStyle): TTextMetric;
begin
  const IsLastFont = (FHasLastMetrics and (FLastMetricsPixelsPerInch = FPixelsPerInch) and
                      Font.SameAs(FLastMetricsFont));
  if IsLastFont then
  begin
    Result := FLastMetrics;
    Exit;
  end;

  Result := LookupTextMetrics(Font);

  FLastMetricsFont := Font;
  FLastMetricsPixelsPerInch := FPixelsPerInch;
  FLastMetrics := Result;
  FHasLastMetrics := True;
end;

function TMarkdownVclPainter.LookupTextMetrics(const Font: TMarkdownFontStyle): TTextMetric;
begin
  const Key = FontKey(Font);
  if FMetricsCache.TryGetValue(Key, Result) then
    Exit;

  ApplyFont(Font);
  Result := Default(TTextMetric);
  GetTextMetrics(FCanvas.Handle, Result);
  FMetricsCache.Add(Key, Result);
end;

class function TMarkdownVclPainter.PremultipliedPixel(const Color: TLayoutColor): Cardinal;
begin
  const Alpha = TMarkdownViewerShared.AlphaOf(Color);
  const Red = ((Color shr 16) and $FF) * Alpha div ColorChannelMax;
  const Green = ((Color shr 8) and $FF) * Alpha div ColorChannelMax;
  const Blue = (Color and $FF) * Alpha div ColorChannelMax;
  Result := (Cardinal(Alpha) shl 24) or (Cardinal(Red) shl 16) or (Cardinal(Green) shl 8) or Cardinal(Blue);
end;

class function TMarkdownVclPainter.ToVclColor(const Color: TLayoutColor): TColor;
begin
  const Red = (Color shr 16) and $FF;
  const Green = (Color shr 8) and $FF;
  const Blue = Color and $FF;
  Result := TColor(RGB(Red, Green, Blue));
end;

// Each edge rounds on its own, so shapes that meet share their border. A line
// thinner than two pixels keeps its thickness instead: rounded edge by edge, a
// rule of 1.2 pixels comes out one or two pixels thick depending on where it
// lies, and one of a pixel on a half pixel vanishes.
class function TMarkdownVclPainter.ToDeviceRect(const Bounds: TLayoutRectF): TRect;
const
  ThinLineLimit = 2;
begin
  Result := TRect.Create(Round(Bounds.Left), Round(Bounds.Top), Round(Bounds.Right), Round(Bounds.Bottom));

  const IsThinRow = (Bounds.Height > 0) and (Bounds.Height < ThinLineLimit);
  if IsThinRow then
  begin
    Result.Top := Round(Bounds.Top);
    Result.Bottom := Result.Top + Max(1, Round(Bounds.Height));
  end;

  const IsThinColumn = (Bounds.Width > 0) and (Bounds.Width < ThinLineLimit);
  if IsThinColumn then
  begin
    Result.Left := Round(Bounds.Left);
    Result.Right := Result.Left + Max(1, Round(Bounds.Width));
  end;
end;

class function TMarkdownVclPainter.OpaqueBlendFunction: Winapi.Windows.TBlendFunction;
begin
  Result := Default(Winapi.Windows.TBlendFunction);
  Result.BlendOp             := AC_SRC_OVER;
  Result.SourceConstantAlpha := ColorChannelMax;
  Result.AlphaFormat         := AC_SRC_ALPHA;
end;

end.

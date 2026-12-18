unit Markdown4D.Layout.OffsetPainter;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Layout.Interfaces;

type
  // Hands every drawing call on to another painter scaled by Scale and then
  // moved by Offset, so a part of a document can be drawn at any place and
  // size of a page without changing the transform of the device. Some
  // consumers of a recorded metafile, such as the PDF export of a print
  // preview, move the drawing with the origin but not the clip region.
  TMarkdownOffsetPainter = class(TInterfacedObject, IPainter)
  private
    FInner: IPainter;
    FOffset: TLayoutPointF;
    FScale: Single;
    function Moved(const Point: TLayoutPointF): TLayoutPointF; overload;
    function Moved(const Points: TArray<TLayoutPointF>): TArray<TLayoutPointF>; overload;
    function Scaled(const Font: TMarkdownFontStyle): TMarkdownFontStyle;

  public
    constructor Create(const Inner: IPainter; const Offset: TLayoutPointF; const Scale: Single = 1.0);
    // Where Bounds end up on the painter this one hands on to.
    function Moved(const Bounds: TLayoutRectF): TLayoutRectF; overload;
    function MeasureText(const Text: string; const Font: TMarkdownFontStyle): TLayoutSizeF;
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
    property Offset: TLayoutPointF read FOffset;
    property Scale: Single read FScale;
  end;

implementation

constructor TMarkdownOffsetPainter.Create(const Inner: IPainter; const Offset: TLayoutPointF; const Scale: Single);
begin
  inherited Create;

  FInner := Inner;
  FOffset := Offset;
  FScale := Scale;
end;

function TMarkdownOffsetPainter.Moved(const Point: TLayoutPointF): TLayoutPointF;
begin
  Result := TLayoutPointF.Create(Point.X * FScale + FOffset.X, Point.Y * FScale + FOffset.Y);
end;

function TMarkdownOffsetPainter.Moved(const Bounds: TLayoutRectF): TLayoutRectF;
begin
  Result := TLayoutRectF.Create(Bounds.Left * FScale + FOffset.X, Bounds.Top * FScale + FOffset.Y,
                                Bounds.Right * FScale + FOffset.X, Bounds.Bottom * FScale + FOffset.Y);
end;

function TMarkdownOffsetPainter.Moved(const Points: TArray<TLayoutPointF>): TArray<TLayoutPointF>;
begin
  SetLength(Result, Length(Points));
  for var Index := 0 to High(Points) do
  begin
    Result[Index] := Moved(Points[Index]);
  end;
end;

function TMarkdownOffsetPainter.Scaled(const Font: TMarkdownFontStyle): TMarkdownFontStyle;
begin
  Result := Font;
  Result.Size := Font.Size * FScale;
end;

// Measured at the size the text is drawn at, and given back in the units of
// the caller, so a run placed by its baseline sits on it at any scale.
function TMarkdownOffsetPainter.MeasureText(const Text: string; const Font: TMarkdownFontStyle): TLayoutSizeF;
begin
  const Size = FInner.MeasureText(Text, Scaled(Font));
  Result := TLayoutSizeF.Create(Size.Width / FScale, Size.Height / FScale);
end;

function TMarkdownOffsetPainter.LineHeight(const Font: TMarkdownFontStyle): Single;
begin
  Result := FInner.LineHeight(Scaled(Font)) / FScale;
end;

function TMarkdownOffsetPainter.Baseline(const Font: TMarkdownFontStyle): Single;
begin
  Result := FInner.Baseline(Scaled(Font)) / FScale;
end;

procedure TMarkdownOffsetPainter.DrawTextRun(const TopLeft: TLayoutPointF; const Text: string;
  const Font: TMarkdownFontStyle; const Color: TLayoutColor);
begin
  FInner.DrawTextRun(Moved(TopLeft), Text, Scaled(Font), Color);
end;

procedure TMarkdownOffsetPainter.FillRect(const Bounds: TLayoutRectF; const Color: TLayoutColor);
begin
  FInner.FillRect(Moved(Bounds), Color);
end;

procedure TMarkdownOffsetPainter.DrawRect(const Bounds: TLayoutRectF; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FInner.DrawRect(Moved(Bounds), Color, StrokeWidth * FScale);
end;

procedure TMarkdownOffsetPainter.DrawLine(const StartPoint, EndPoint: TLayoutPointF; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FInner.DrawLine(Moved(StartPoint), Moved(EndPoint), Color, StrokeWidth * FScale);
end;

procedure TMarkdownOffsetPainter.DrawImage(const Bounds: TLayoutRectF; const Source: string;
  const SourceRect: TLayoutRectF);
begin
  FInner.DrawImage(Moved(Bounds), Source, SourceRect);
end;

procedure TMarkdownOffsetPainter.FillWedge(const Center: TLayoutPointF;
  const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single; const Color: TLayoutColor);
begin
  FInner.FillWedge(Moved(Center), OuterRadius * FScale, InnerRadius * FScale, StartAngle, SweepAngle, Color);
end;

procedure TMarkdownOffsetPainter.DrawWedge(const Center: TLayoutPointF;
  const OuterRadius, InnerRadius, StartAngle, SweepAngle: Single; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FInner.DrawWedge(Moved(Center), OuterRadius * FScale, InnerRadius * FScale, StartAngle, SweepAngle, Color,
    StrokeWidth * FScale);
end;

procedure TMarkdownOffsetPainter.FillPolygon(const Points: TArray<TLayoutPointF>; const Color: TLayoutColor);
begin
  FInner.FillPolygon(Moved(Points), Color);
end;

procedure TMarkdownOffsetPainter.DrawPolygon(const Points: TArray<TLayoutPointF>; const Color: TLayoutColor;
  const StrokeWidth: Single);
begin
  FInner.DrawPolygon(Moved(Points), Color, StrokeWidth * FScale);
end;

procedure TMarkdownOffsetPainter.SaveState;
begin
  FInner.SaveState;
end;

procedure TMarkdownOffsetPainter.SetClip(const Bounds: TLayoutRectF);
begin
  FInner.SetClip(Moved(Bounds));
end;

procedure TMarkdownOffsetPainter.RestoreState;
begin
  FInner.RestoreState;
end;

end.

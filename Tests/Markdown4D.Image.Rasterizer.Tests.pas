unit Markdown4D.Image.Rasterizer.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Image.Rasterizer;

type
  [TestFixture]
  TMarkdownPolygonRasterizerTests = class
  private
    const
      RasterWidth = 8;
      RasterHeight = 8;
      OpaqueRed = $FFFF0000;
      OpaqueWhite = $FFFFFFFF;
      TransparentRed = $00FF0000;
      HalfRed = $80FF0000;
      CoverageTolerance = 3;
      JoinDiscRadius = 0.75;
      MermaidCircleNodeRadius = 25.0;
      MinSmoothCircleSegments = 30;
    class function PixelOffset(const Raster: TMarkdownPixelRaster; const X, Y: Integer): Integer;
    class function Alpha(const Raster: TMarkdownPixelRaster; const X, Y: Integer): Integer;
    class function Rectangle(const Left, Top, Right, Bottom: Single): TArray<TLayoutPointF>;

  public
    [Test]
    procedure Fill_RectangleOnPixelBoundaries_CoversExactlyThosePixels;

    [Test]
    [TestCase('Past every edge', '-5,-5,13,13,255')]
    [TestCase('Beyond the bottom right corner', '20,20,30,30,0')]
    [TestCase('Before the top left corner', '-30,-30,-20,-20,0')]
    procedure Fill_RectangleLargerThanOrOutsideTheRaster_CoversWhatItReaches(const Left, Top, Right, Bottom, ExpectedAlpha: Integer);

    [Test]
    procedure Fill_ShapeInOneCorner_LeavesTheOtherPixelsAsTheyWere;

    [Test]
    procedure Fill_ManyStripesInMixedOrder_CoversEveryStripeAndNoGap;

    [Test]
    procedure Fill_RectangleEndingMidPixel_CoversThatPixelPartially;

    [Test]
    procedure Fill_Triangle_ProducesPartiallyCoveredEdgePixels;

    [Test]
    procedure Fill_RingWithReversedInnerContour_LeavesTheHoleEmpty;

    [Test]
    procedure Fill_TransparentColour_LeavesTheRasterEmpty;

    [Test]
    procedure Fill_TranslucentColour_ScalesCoverageByAlpha;

    [Test]
    procedure Fill_AnyCoveredPixel_StaysPremultiplied;

    [Test]
    procedure Fill_FewerThanThreePoints_LeavesTheRasterEmpty;

    [Test]
    [TestCase('Not a number', 'NaN')]
    [TestCase('Without end', 'INF')]
    procedure Fill_PointThatIsNoPlace_IsLeftOut(const Coordinate: string);

    [Test]
    [TestCase('Empty', '0,0,True')]
    [TestCase('Exactly the pixel limit', '8192,8192,True')]
    [TestCase('One row past the pixel limit', '8192,8193,False')]
    [TestCase('Pixel count past the 32-bit range', '65536,65536,False')]
    [TestCase('Byte count past the 32-bit range', '32768,32768,False')]
    [TestCase('Largest sides', '2147483647,2147483647,False')]
    procedure Fits_Size_IsBoundedByThePixelLimit(const Width, Height: Integer; const ExpectedFits: Boolean);

    [Test]
    [TestCase('Pixel count past the 32-bit range', '65536,65536')]
    [TestCase('Byte count past the 32-bit range', '32768,32768')]
    [TestCase('One row past the pixel limit', '8192,8193')]
    procedure Create_SizePastThePixelLimit_Raises(const Width, Height: Integer);

    [Test]
    procedure Create_OrdinarySize_HoldsFourBytesForEveryPixel;

    [Test]
    procedure SegmentsForRadius_LargerRadius_YieldsMoreSegments;

    [Test]
    procedure Disc_MermaidCircleNodeRadius_IsNotVisiblyFaceted;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Markdown4D.Tests.Arrays;

class function TMarkdownPolygonRasterizerTests.PixelOffset(const Raster: TMarkdownPixelRaster; const X, Y: Integer): Integer;
begin
  Result := (Y * Raster.Width + X) * 4;
end;

class function TMarkdownPolygonRasterizerTests.Alpha(const Raster: TMarkdownPixelRaster; const X, Y: Integer): Integer;
begin
  Result := Raster.Pixels[PixelOffset(Raster, X, Y) + 3];
end;

class function TMarkdownPolygonRasterizerTests.Rectangle(const Left, Top, Right, Bottom: Single): TArray<TLayoutPointF>;
begin
  Result := [TLayoutPointF.Create(Left, Top), TLayoutPointF.Create(Right, Top),
    TLayoutPointF.Create(Right, Bottom), TLayoutPointF.Create(Left, Bottom)];
end;

procedure TMarkdownPolygonRasterizerTests.Fill_RectangleOnPixelBoundaries_CoversExactlyThosePixels;
begin
  const Raster = TMarkdownPolygonRasterizer.Fill(Rectangle(2, 2, 5, 5), OpaqueRed, RasterWidth, RasterHeight);

  for var Y := 0 to RasterHeight - 1 do
  begin
    for var X := 0 to RasterWidth - 1 do
    begin
      const Inside = (X >= 2) and (X < 5) and (Y >= 2) and (Y < 5);
      var Expected := 0;
      if Inside then
        Expected := 255;

      Assert.AreEqual(Expected, Alpha(Raster, X, Y), Format('Pixel (%d,%d)', [X, Y]));
    end;
  end;
end;

procedure TMarkdownPolygonRasterizerTests.Fill_RectangleLargerThanOrOutsideTheRaster_CoversWhatItReaches(const Left, Top, Right, Bottom, ExpectedAlpha: Integer);
begin
  const Raster = TMarkdownPolygonRasterizer.Fill(Rectangle(Left, Top, Right, Bottom), OpaqueRed, RasterWidth, RasterHeight);

  for var Y := 0 to RasterHeight - 1 do
  begin
    for var X := 0 to RasterWidth - 1 do
    begin
      Assert.AreEqual(ExpectedAlpha, Alpha(Raster, X, Y), Format('Pixel (%d,%d)', [X, Y]));
    end;
  end;
end;

procedure TMarkdownPolygonRasterizerTests.Fill_ShapeInOneCorner_LeavesTheOtherPixelsAsTheyWere;
begin
  var Raster := TMarkdownPolygonRasterizer.Fill(Rectangle(0, 0, RasterWidth, RasterHeight), OpaqueWhite, RasterWidth, RasterHeight);

  TMarkdownPolygonRasterizer.FillInto(Raster, Rectangle(5, 5, 7, 7), OpaqueRed);

  for var Y := 0 to RasterHeight - 1 do
  begin
    for var X := 0 to RasterWidth - 1 do
    begin
      const Inside = (X >= 5) and (X < 7) and (Y >= 5) and (Y < 7);
      var ExpectedGreen := 255;
      if Inside then
        ExpectedGreen := 0;

      Assert.AreEqual(ExpectedGreen, Integer(Raster.Pixels[PixelOffset(Raster, X, Y) + 1]), Format('Pixel (%d,%d)', [X, Y]));
    end;
  end;
end;

// More crossings on one scanline than are sorted by insertion, and not in
// order from left to right.
procedure TMarkdownPolygonRasterizerTests.Fill_ManyStripesInMixedOrder_CoversEveryStripeAndNoGap;
begin
  const StripeCount = 40;
  const StripeStep = 7;
  const StripedWidth = 2 * StripeCount;

  var Stripes: TArray<TArray<TLayoutPointF>>;
  SetLength(Stripes, StripeCount);
  for var Index := 0 to StripeCount - 1 do
  begin
    const Left = 2 * ((Index * StripeStep) mod StripeCount);
    Stripes[Index] := Rectangle(Left, 0, Left + 1, RasterHeight);
  end;
  var Raster := TMarkdownPixelRaster.Create(StripedWidth, RasterHeight);

  TMarkdownPolygonRasterizer.FillContoursInto(Raster, Stripes, OpaqueRed, TMarkdownFillRule.NonZero);

  for var X := 0 to StripedWidth - 1 do
  begin
    var Expected := 0;
    if not Odd(X) then
      Expected := 255;

    Assert.AreEqual(Expected, Alpha(Raster, X, RasterHeight div 2), Format('Column %d', [X]));
  end;
end;

procedure TMarkdownPolygonRasterizerTests.Fill_RectangleEndingMidPixel_CoversThatPixelPartially;
begin
  const Raster = TMarkdownPolygonRasterizer.Fill(Rectangle(1, 1, 3.5, 4), OpaqueRed, RasterWidth, RasterHeight);

  Assert.AreEqual(255, Alpha(Raster, 2, 2), 'A pixel fully inside stays opaque');
  Assert.IsTrue(Abs(Alpha(Raster, 3, 2) - 128) <= CoverageTolerance,
    Format('Half a pixel wide must give about half coverage, got %d', [Alpha(Raster, 3, 2)]));
  Assert.AreEqual(0, Alpha(Raster, 4, 2), 'A pixel beyond the edge stays empty');
end;

procedure TMarkdownPolygonRasterizerTests.Fill_Triangle_ProducesPartiallyCoveredEdgePixels;
begin
  const Triangle: TArray<TLayoutPointF> = [TLayoutPointF.Create(0, 0), TLayoutPointF.Create(8, 0),
    TLayoutPointF.Create(0, 8)];
  const Raster = TMarkdownPolygonRasterizer.Fill(Triangle, OpaqueRed, RasterWidth, RasterHeight);

  var PartialCount := 0;
  for var Y := 0 to RasterHeight - 1 do
  begin
    for var X := 0 to RasterWidth - 1 do
    begin
      const Value = Alpha(Raster, X, Y);
      if (Value > 0) and (Value < 255) then
        Inc(PartialCount);
    end;
  end;

  Assert.IsTrue(PartialCount >= RasterHeight - 1,
    Format('A diagonal edge must leave partially covered pixels, found %d', [PartialCount]));
end;

// The wedge of a doughnut is one contour: the outer arc runs one way and the
// inner arc back the other, so the non-zero rule has to cancel them out.
procedure TMarkdownPolygonRasterizerTests.Fill_RingWithReversedInnerContour_LeavesTheHoleEmpty;
begin
  const Ring: TArray<TLayoutPointF> = [
    TLayoutPointF.Create(0, 0), TLayoutPointF.Create(8, 0), TLayoutPointF.Create(8, 8), TLayoutPointF.Create(0, 8),
    TLayoutPointF.Create(0, 0),
    TLayoutPointF.Create(3, 3), TLayoutPointF.Create(3, 5), TLayoutPointF.Create(5, 5), TLayoutPointF.Create(5, 3),
    TLayoutPointF.Create(3, 3)];
  const Raster = TMarkdownPolygonRasterizer.Fill(Ring, OpaqueRed, RasterWidth, RasterHeight);

  Assert.AreEqual(255, Alpha(Raster, 1, 1), 'The ring itself stays filled');
  Assert.AreEqual(0, Alpha(Raster, 4, 4), 'The reversed inner contour must punch a hole');
end;

procedure TMarkdownPolygonRasterizerTests.Fill_TransparentColour_LeavesTheRasterEmpty;
begin
  const Raster = TMarkdownPolygonRasterizer.Fill(Rectangle(0, 0, 8, 8), TransparentRed, RasterWidth, RasterHeight);

  Assert.AreEqual(0, Alpha(Raster, 4, 4), 'A fully transparent colour draws nothing');
end;

procedure TMarkdownPolygonRasterizerTests.Fill_TranslucentColour_ScalesCoverageByAlpha;
begin
  const Raster = TMarkdownPolygonRasterizer.Fill(Rectangle(0, 0, 8, 8), HalfRed, RasterWidth, RasterHeight);

  Assert.IsTrue(Abs(Alpha(Raster, 4, 4) - 128) <= CoverageTolerance,
    Format('A half transparent fill must land near 128, got %d', [Alpha(Raster, 4, 4)]));
end;

procedure TMarkdownPolygonRasterizerTests.Fill_AnyCoveredPixel_StaysPremultiplied;
begin
  const Raster = TMarkdownPolygonRasterizer.Fill(Rectangle(1, 1, 3.5, 4), OpaqueWhite, RasterWidth, RasterHeight);

  for var Y := 0 to RasterHeight - 1 do
  begin
    for var X := 0 to RasterWidth - 1 do
    begin
      const Offset = PixelOffset(Raster, X, Y);
      const PixelAlpha = Raster.Pixels[Offset + 3];

      for var Channel := 0 to 2 do
      begin
        Assert.IsTrue(Raster.Pixels[Offset + Channel] <= PixelAlpha,
          Format('Channel %d of pixel (%d,%d) exceeds its alpha', [Channel, X, Y]));
      end;
    end;
  end;
end;

procedure TMarkdownPolygonRasterizerTests.Fill_FewerThanThreePoints_LeavesTheRasterEmpty;
begin
  const Line: TArray<TLayoutPointF> = [TLayoutPointF.Create(0, 0), TLayoutPointF.Create(8, 8)];
  const Raster = TMarkdownPolygonRasterizer.Fill(Line, OpaqueRed, RasterWidth, RasterHeight);

  Assert.IsFalse(Raster.IsEmpty, 'The buffer is still allocated');
  Assert.AreEqual(0, Alpha(Raster, 4, 4), 'Two points enclose no area');
end;

procedure TMarkdownPolygonRasterizerTests.Fill_PointThatIsNoPlace_IsLeftOut(const Coordinate: string);
begin
  const NoPlace: Single = StrToFloat(Coordinate, TFormatSettings.Invariant);
  const Points: TArray<TLayoutPointF> = [TLayoutPointF.Create(1, 1), TLayoutPointF.Create(NoPlace, 1), TLayoutPointF.Create(1, RasterHeight - 1)];

  Assert.WillNotRaise(
    procedure
    begin
      TMarkdownPolygonRasterizer.Fill(Points, TLayoutColor($FF000000), RasterWidth, RasterHeight);
    end);
end;

procedure TMarkdownPolygonRasterizerTests.Fits_Size_IsBoundedByThePixelLimit(const Width, Height: Integer; const ExpectedFits: Boolean);
begin
  Assert.AreEqual(ExpectedFits, TMarkdownPixelRaster.Fits(Width, Height));
end;

procedure TMarkdownPolygonRasterizerTests.Create_SizePastThePixelLimit_Raises(const Width, Height: Integer);
begin
  Assert.WillRaise(
    procedure
    begin
      TMarkdownPixelRaster.Create(Width, Height);
    end,
    EMarkdownRasterTooLarge);
end;

procedure TMarkdownPolygonRasterizerTests.Create_OrdinarySize_HoldsFourBytesForEveryPixel;
begin
  const Raster = TMarkdownPixelRaster.Create(RasterWidth, RasterHeight);

  Assert.AreEqual(RasterWidth * RasterHeight * TMarkdownPixelRaster.BytesPerPixel, TTestArray.CountOf(Raster.Pixels));
end;

// A fixed segment count tuned for a stroke join disc (a pixel or two across)
// turns a mermaid circle node (tens of pixels) into a visible polygon: the
// count has to grow with the radius, the way TSvgPathParser scales a curve's
// segment count with its own size instead of using one fixed number for all.
procedure TMarkdownPolygonRasterizerTests.SegmentsForRadius_LargerRadius_YieldsMoreSegments;
begin
  const SmallRadiusSegments = TMarkdownPolygonRasterizer.SegmentsForRadius(JoinDiscRadius);
  const LargeRadiusSegments = TMarkdownPolygonRasterizer.SegmentsForRadius(MermaidCircleNodeRadius);

  Assert.IsTrue(LargeRadiusSegments > SmallRadiusSegments,
    Format('A %.0fpx circle must use more segments than a %.2fpx join disc, got %d and %d',
    [MermaidCircleNodeRadius, JoinDiscRadius, LargeRadiusSegments, SmallRadiusSegments]));
end;

procedure TMarkdownPolygonRasterizerTests.Disc_MermaidCircleNodeRadius_IsNotVisiblyFaceted;
begin
  const Points = TMarkdownPolygonRasterizer.Disc(TLayoutPointF.Create(0, 0), MermaidCircleNodeRadius);

  Assert.IsTrue(Length(Points) >= MinSmoothCircleSegments,
    Format('A %.0fpx circle border must not be built from as few points as a small join disc (got %d)',
    [MermaidCircleNodeRadius, Length(Points)]));
end;

end.

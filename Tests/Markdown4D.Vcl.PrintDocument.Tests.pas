unit Markdown4D.Vcl.PrintDocument.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  System.Types,
  Winapi.Windows,
  Vcl.Graphics,
  Markdown4D.Vcl.PrintDocument;

type
  [TestFixture]
  TMarkdownVclPrintDocumentTests = class
  private
    const
      TenthsOfMillimetrePerInch = 254;
      LayoutUnitsPerInch = 96;
      BitmapSize = 400;
      SliceLeft = 50;
      SliceTop = 40;
      SliceRight = 250;
      SliceBottom = 360;
      ColumnWidth = 800.0;
      ShortPageHeight = 300.0;
      ParagraphCount = 30;
      WrappedSentenceCount = 200;
      CustomFontSize = 21.0;
      DarkChannelLimit = 128;
      Tolerance = 0.01;
      ShortSliceHeight = 10.3;
      SliceScale = 10;
      HundredthsPerMillimeter = 100;
      // Pixels of a screen are not quite square in whole millimetres.
      AspectTolerance = 0.01;
      WideFormulaTermCount = 150;
      // Shrinks the text of the formula to about 3.5 layout units, half-way
      // between two whole ones.
      ShrunkFormulaTermCount = 135;
      // Shrunk text may be off its size by half a unit of the metafile; whole
      // layout units would put it off by up to half a layout unit.
      ShrunkGlyphSizeTolerance = 0.15;
      MeasuredSentence = 'Some words of a sentence, as the layout measured them.';
      MissingImage = '![missing](missing.png)';
      GrownBoxHeight = 60.0;
      BoxThenText = '```box'#10'```'#10#10'after';
      SampleMarkdown = '# Title'#10#10'Some **bold** text and a list:'#10#10'- one'#10'- two'#10;
      SectionContentText = 'Body';
      PaperWidth = 2480;
      PaperHeight = 3508;
      PrintableLeft = 50;
      PrintableTop = 60;
      PrintableHeight = 3388;
      ClosedSectionMarkdown = '<details>'#10'<summary>More</summary>'#10#10 + SectionContentText + #10#10'</details>';
    class function Paragraphs(const Count: Integer): string;
    class function CreateLaidOutDocument(const Markdown: string): TMarkdownPrintDocument;
    class function CreateWhiteBitmap: TBitmap;
    class function SliceRect: TRect;
    class function IsWhite(const Color: TColor): Boolean;
    class function HasInkIn(const Bitmap: TBitmap; const Area: TRect): Boolean;
    class function IsDark(const Color: TColor): Boolean;
    class function HasDarkPixelIn(const Bitmap: TBitmap; const Area: TRect): Boolean;
    class function HasNonWhitePixelOutside(const Bitmap: TBitmap; const Area: TRect): Boolean;
    class function CountRecords(const Metafile: TMetafile; const RecordType: DWORD): Integer;
    class function LowestTextReferenceY(const Metafile: TMetafile): Integer;
    class function RightmostTextReferenceX(const Metafile: TMetafile): Integer;
    class function RecordedFontHeights(const Metafile: TMetafile): TArray<Integer>;
    class function FirstTextAdvance(const Metafile: TMetafile): Integer;
    class function WidestPen(const Metafile: TMetafile): Integer;
    class function WideFormula(const TermCount: Integer): string;
    class function SectionKeys: TArray<Integer>;

  public
    [Test]
    procedure LayOut_TenthsOfMillimetre_ConvertsToLayoutUnits;

    [Test]
    procedure LayOut_ZeroWidth_Raises;

    [Test]
    procedure LayOut_ZeroUnitsPerInch_Raises;

    [Test]
    procedure LayOut_ToggledSection_PrintsItOpened;

    [Test]
    procedure LayOut_ToggledSectionsCleared_PrintsSectionClosed;

    [Test]
    procedure ExtensionData_Nil_Raises;

    [Test]
    procedure NextPageBottom_BeforeLayOut_Raises;

    [Test]
    procedure Create_DarkTheme_PrintsWithLightPreset;

    [Test]
    procedure Create_LightTheme_KeepsFontsAndDropsPadding;

    [Test]
    procedure Create_NoTheme_PrintsWithLightPresetWithoutPadding;

    [Test]
    procedure Pages_LongDocument_NeedsSeveralPages;

    [Test]
    procedure RenderSlice_FirstPage_DrawsTextInsideTarget;

    [Test]
    procedure RenderSlice_FirstPage_LeavesCanvasOutsideTargetUntouched;

    [Test]
    procedure RenderSlice_AfterDrawing_RestoresTransform;

    [Test]
    procedure RenderSlice_OntoMetafile_RecordsTheText;

    [Test]
    procedure RenderSlice_SecondPage_DrawsTextInsideTarget;

    [Test]
    procedure CreateSliceMetafile_SecondPage_ClipsWithRegionsOnly;

    [Test]
    procedure CreateSliceMetafile_SecondPageOfWrappedParagraph_RecordsNoTextAbovePage;

    [Test]
    procedure SliceTarget_ShortSlice_ScalesBothSidesAlike;

    [Test]
    [TestCase('EqualResolutions', '600,600')]
    [TestCase('FinerHorizontally', '1200,600')]
    [TestCase('FinerVertically', '600,1200')]
    procedure SliceTarget_PrinterResolution_KeepsSizeOnPaper(const HorizontalResolution, VerticalResolution: Integer);

    [Test]
    [TestCase('Horizontal', '0,600')]
    [TestCase('Vertical', '600,0')]
    procedure SliceTarget_ZeroResolution_Raises(const HorizontalResolution, VerticalResolution: Integer);

    [Test]
    procedure CreateSliceMetafile_FormulaWiderThanColumn_FitsIntoColumn;

    [Test]
    procedure CreateSliceMetafile_FormulaWiderThanColumn_KeepsShrunkGlyphSizes;

    [Test]
    procedure CreateSliceMetafile_Sentence_RecordsAdvancesOfLayout;

    [Test]
    procedure CreateSliceMetafile_BrokenImage_KeepsCrossOneLayoutUnitWide;

    [Test]
    procedure RenderSlice_MissingImage_KeepsFrameOneLayoutUnitWide;

    [Test]
    procedure CreateSliceMetafile_DpiUnawareThread_FrameMatchesScreenInHeader;

    [Test]
    [TestCase('ThreeQuarterSize', '600')]
    [TestCase('LayoutSize', '800')]
    [TestCase('ScreenAt125Percent', '1000')]
    [TestCase('PrinterSize', '5000')]
    procedure RenderSlice_MissingImage_DrawsAllFourEdgesOfFrame(const TargetWidth: Integer);

    [Test]
    [TestCase('MarginWiderThanUnprintableStrips', '2380,177,127,117,2253,3271')]
    [TestCase('MarginNarrowerThanUnprintableStrips', '2380,20,0,0,2380,3388')]
    [TestCase('MarginBetweenLeftAndRightStrip', '2330,80,30,20,2330,3368')]
    procedure CalculateContentRect_PerMargin_KeepsMarginFromPaperEdge(const PrintableWidth, Margin, ExpectedLeft, ExpectedTop, ExpectedRight, ExpectedBottom: Integer);

    [Test]
    procedure CreatePrintDocument_FromViewer_CopiesTextAndTheme;

    [Test]
    procedure CreatePrintDocument_FromViewer_LaysOutWithItsExtensionData;

    [Test]
    procedure CreatePrintDocument_FromViewer_PrintsItsOpenedSections;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Markdown4D.Defines,
  Markdown4D.Theme,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Layout.Engine,
  Markdown4D.Layout.Pagination,
  Markdown4D.Tests.BoxOverride,
  Markdown4D.Tests.DisplayList.Helpers,
  Markdown4D.Vcl.Painter,
  Markdown4D.Vcl.Viewer;

class function TMarkdownVclPrintDocumentTests.Paragraphs(const Count: Integer): string;
begin
  Result := '';

  for var Index := 1 to Count do
  begin
    Result := Result + Format('Paragraph number %d with a few words in it.'#10#10, [Index]);
  end;
end;

class function TMarkdownVclPrintDocumentTests.CreateLaidOutDocument(const Markdown: string): TMarkdownPrintDocument;
begin
  Result := TMarkdownPrintDocument.Create;
  try
    Result.Text := Markdown;
    Result.LayOut(ColumnWidth, LayoutUnitsPerInch);
  except
    Result.Free;
    raise;
  end;
end;

class function TMarkdownVclPrintDocumentTests.CreateWhiteBitmap: TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.SetSize(BitmapSize, BitmapSize);
  Result.Canvas.Brush.Color := clWhite;
  Result.Canvas.FillRect(TRect.Create(0, 0, BitmapSize, BitmapSize));
end;

class function TMarkdownVclPrintDocumentTests.SliceRect: TRect;
begin
  Result := TRect.Create(SliceLeft, SliceTop, SliceRight, SliceBottom);
end;

class function TMarkdownVclPrintDocumentTests.IsWhite(const Color: TColor): Boolean;
begin
  Result := (ColorToRGB(Color) and $FFFFFF) = $FFFFFF;
end;

class function TMarkdownVclPrintDocumentTests.HasInkIn(const Bitmap: TBitmap; const Area: TRect): Boolean;
begin
  for var Y := Area.Top to Area.Bottom - 1 do
  begin
    for var X := Area.Left to Area.Right - 1 do
    begin
      if not IsWhite(Bitmap.Canvas.Pixels[X, Y]) then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;

  Result := False;
end;

class function TMarkdownVclPrintDocumentTests.IsDark(const Color: TColor): Boolean;
begin
  const Value = ColorToRGB(Color);
  Result := (GetRValue(Value) < DarkChannelLimit) and (GetGValue(Value) < DarkChannelLimit) and
            (GetBValue(Value) < DarkChannelLimit);
end;

class function TMarkdownVclPrintDocumentTests.HasDarkPixelIn(const Bitmap: TBitmap; const Area: TRect): Boolean;
begin
  for var Y := Area.Top to Area.Bottom - 1 do
  begin
    for var X := Area.Left to Area.Right - 1 do
    begin
      if IsDark(Bitmap.Canvas.Pixels[X, Y]) then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;

  Result := False;
end;

class function TMarkdownVclPrintDocumentTests.HasNonWhitePixelOutside(const Bitmap: TBitmap;
  const Area: TRect): Boolean;
begin
  for var Y := 0 to Bitmap.Height - 1 do
  begin
    for var X := 0 to Bitmap.Width - 1 do
    begin
      const IsInside = Area.Contains(TPoint.Create(X, Y));
      if not IsInside and not IsWhite(Bitmap.Canvas.Pixels[X, Y]) then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;

  Result := False;
end;

class function TMarkdownVclPrintDocumentTests.CountRecords(const Metafile: TMetafile; const RecordType: DWORD): Integer;
begin
  var Bytes: TBytes;
  SetLength(Bytes, GetEnhMetaFileBits(Metafile.Handle, 0, nil));
  GetEnhMetaFileBits(Metafile.Handle, Length(Bytes), @Bytes[0]);

  Result := 0;
  var Offset := 0;
  while Offset < Length(Bytes) do
  begin
    const MetaRecord = PEnhMetaRecord(@Bytes[Offset]);
    if MetaRecord.iType = RecordType then
    begin
      Inc(Result);
    end;

    Inc(Offset, MetaRecord.nSize);
  end;
end;

class function TMarkdownVclPrintDocumentTests.LowestTextReferenceY(const Metafile: TMetafile): Integer;
begin
  var Bytes: TBytes;
  SetLength(Bytes, GetEnhMetaFileBits(Metafile.Handle, 0, nil));
  GetEnhMetaFileBits(Metafile.Handle, Length(Bytes), @Bytes[0]);

  Result := MaxInt;
  var Offset := 0;
  while Offset < Length(Bytes) do
  begin
    const MetaRecord = PEnhMetaRecord(@Bytes[Offset]);
    if MetaRecord.iType = EMR_EXTTEXTOUTW then
    begin
      const TextRecord = PEMRExtTextOut(MetaRecord);
      Result := Min(Result, TextRecord.emrtext.ptlReference.Y);
    end;

    Inc(Offset, MetaRecord.nSize);
  end;
end;

class function TMarkdownVclPrintDocumentTests.RightmostTextReferenceX(const Metafile: TMetafile): Integer;
begin
  var Bytes: TBytes;
  SetLength(Bytes, GetEnhMetaFileBits(Metafile.Handle, 0, nil));
  GetEnhMetaFileBits(Metafile.Handle, Length(Bytes), @Bytes[0]);

  Result := -MaxInt;
  var Offset := 0;
  while Offset < Length(Bytes) do
  begin
    const MetaRecord = PEnhMetaRecord(@Bytes[Offset]);
    if MetaRecord.iType = EMR_EXTTEXTOUTW then
    begin
      const TextRecord = PEMRExtTextOut(MetaRecord);
      Result := Max(Result, TextRecord.emrtext.ptlReference.X);
    end;

    Inc(Offset, MetaRecord.nSize);
  end;
end;

class function TMarkdownVclPrintDocumentTests.RecordedFontHeights(const Metafile: TMetafile): TArray<Integer>;
begin
  var Bytes: TBytes;
  SetLength(Bytes, GetEnhMetaFileBits(Metafile.Handle, 0, nil));
  GetEnhMetaFileBits(Metafile.Handle, Length(Bytes), @Bytes[0]);

  Result := [];
  var Offset := 0;
  while Offset < Length(Bytes) do
  begin
    const MetaRecord = PEnhMetaRecord(@Bytes[Offset]);
    if MetaRecord.iType = EMR_EXTCREATEFONTINDIRECTW then
    begin
      const FontRecord = PEMRExtCreateFontIndirect(MetaRecord);
      Result := Result + [Abs(FontRecord.elfw.elfLogFont.lfHeight)];
    end;

    Inc(Offset, MetaRecord.nSize);
  end;
end;

class function TMarkdownVclPrintDocumentTests.FirstTextAdvance(const Metafile: TMetafile): Integer;
begin
  var Bytes: TBytes;
  SetLength(Bytes, GetEnhMetaFileBits(Metafile.Handle, 0, nil));
  GetEnhMetaFileBits(Metafile.Handle, Length(Bytes), @Bytes[0]);

  Result := 0;
  var Offset := 0;
  while Offset < Length(Bytes) do
  begin
    const MetaRecord = PEnhMetaRecord(@Bytes[Offset]);
    if MetaRecord.iType = EMR_EXTTEXTOUTW then
    begin
      const TextRecord = PEMRExtTextOut(MetaRecord);
      const Advances = PIntegerArray(@Bytes[Offset + Integer(TextRecord.emrtext.offDx)]);
      for var CharIndex := 0 to Integer(TextRecord.emrtext.nChars) - 1 do
      begin
        Inc(Result, Advances[CharIndex]);
      end;

      Exit;
    end;

    Inc(Offset, MetaRecord.nSize);
  end;
end;

class function TMarkdownVclPrintDocumentTests.WidestPen(const Metafile: TMetafile): Integer;
begin
  var Bytes: TBytes;
  SetLength(Bytes, GetEnhMetaFileBits(Metafile.Handle, 0, nil));
  GetEnhMetaFileBits(Metafile.Handle, Length(Bytes), @Bytes[0]);

  Result := 0;
  var Offset := 0;
  while Offset < Length(Bytes) do
  begin
    const MetaRecord = PEnhMetaRecord(@Bytes[Offset]);
    if MetaRecord.iType = EMR_CREATEPEN then
      Result := Max(Result, PEMRCreatePen(MetaRecord).lopn.lopnWidth.X)
    else if MetaRecord.iType = EMR_EXTCREATEPEN then
      Result := Max(Result, Integer(PEMRExtCreatePen(MetaRecord).elp.elpWidth));

    Inc(Offset, MetaRecord.nSize);
  end;
end;

class function TMarkdownVclPrintDocumentTests.WideFormula(const TermCount: Integer): string;
begin
  Result := '$$'#10 + DupeString('a + ', TermCount) + 'b'#10'$$';
end;

// The keys of the sections of ClosedSectionMarkdown, as a viewer keeps them.
class function TMarkdownVclPrintDocumentTests.SectionKeys: TArray<Integer>;
begin
  const Document = CreateLaidOutDocument(ClosedSectionMarkdown);
  try
    Result := TMarkdownTestDisplayListHelpers.DisclosureKeys(Document.DisplayList);
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.LayOut_TenthsOfMillimetre_ConvertsToLayoutUnits;
begin
  const Document = TMarkdownPrintDocument.Create;
  try
    Document.Text := SampleMarkdown;

    Document.LayOut(TenthsOfMillimetrePerInch, TenthsOfMillimetrePerInch);

    Assert.AreEqual(LayoutUnitsPerInch, Document.PixelsPerInch);
    Assert.AreEqual(Single(LayoutUnitsPerInch), Document.ContentWidth, Tolerance);
    Assert.IsTrue(Document.ContentHeight > 0, 'The text takes room');
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.LayOut_ZeroWidth_Raises;
begin
  const Document = TMarkdownPrintDocument.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        Document.LayOut(0, LayoutUnitsPerInch);
      end,
      EMarkdownError,
      'A page needs a width');
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.LayOut_ZeroUnitsPerInch_Raises;
begin
  const Document = TMarkdownPrintDocument.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        Document.LayOut(ColumnWidth, 0);
      end,
      EMarkdownError,
      'A width needs a unit to be measured in');
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.LayOut_ToggledSection_PrintsItOpened;
begin
  const Keys = SectionKeys;
  Assert.AreEqual(1, Integer(Length(Keys)), 'The document has one section');

  const Document = TMarkdownPrintDocument.Create;
  try
    Document.Text := ClosedSectionMarkdown;
    Document.ToggledSections := Keys;

    Document.LayOut(ColumnWidth, LayoutUnitsPerInch);

    Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(Document.DisplayList, SectionContentText));
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.LayOut_ToggledSectionsCleared_PrintsSectionClosed;
begin
  const Document = TMarkdownPrintDocument.Create;
  try
    Document.Text := ClosedSectionMarkdown;
    Document.ToggledSections := SectionKeys;
    Document.LayOut(ColumnWidth, LayoutUnitsPerInch);

    Document.ToggledSections := [];
    Document.LayOut(ColumnWidth, LayoutUnitsPerInch);

    Assert.IsFalse(TMarkdownTestDisplayListHelpers.ShowsText(Document.DisplayList, SectionContentText));
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.ExtensionData_Nil_Raises;
begin
  const Document = TMarkdownPrintDocument.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        Document.ExtensionData := nil;
      end,
      EMarkdownError,
      'Block overrides read the extension data without checking for nil');
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.NextPageBottom_BeforeLayOut_Raises;
begin
  const Document = TMarkdownPrintDocument.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        Document.NextPageBottom(0, ShortPageHeight);
      end,
      EMarkdownError,
      'Pages need a layout');
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.Create_DarkTheme_PrintsWithLightPreset;
begin
  const Light = TMarkdownTheme.CreateLight;
  const Dark = TMarkdownTheme.CreateDark;
  try
    const Document = TMarkdownPrintDocument.Create(Dark);
    try
      Assert.AreEqual(Light.BackgroundColor, Document.Theme.BackgroundColor);
      Assert.AreEqual(Light.TextColor, Document.Theme.TextColor);
    finally
      Document.Free;
    end;
  finally
    Dark.Free;
    Light.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.Create_LightTheme_KeepsFontsAndDropsPadding;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    var BaseFont := Theme.BaseFont;
    BaseFont.Size := CustomFontSize;
    Theme.BaseFont := BaseFont;

    const Document = TMarkdownPrintDocument.Create(Theme);
    try
      Assert.AreEqual(Single(CustomFontSize), Document.Theme.BaseFont.Size, Tolerance);
      Assert.AreEqual(Single(0), Document.Theme.ContentPadding, Tolerance);
      Assert.IsTrue(Document.Theme <> Theme, 'The document keeps a copy of its own');
    finally
      Document.Free;
    end;
  finally
    Theme.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.Create_NoTheme_PrintsWithLightPresetWithoutPadding;
begin
  const Light = TMarkdownTheme.CreateLight;
  try
    const Document = TMarkdownPrintDocument.Create;
    try
      Assert.AreEqual(Light.BackgroundColor, Document.Theme.BackgroundColor);
      Assert.AreEqual(Light.BaseFont.Size, Document.Theme.BaseFont.Size, Tolerance);
      Assert.AreEqual(Single(0), Document.Theme.ContentPadding, Tolerance);
    finally
      Document.Free;
    end;
  finally
    Light.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.Pages_LongDocument_NeedsSeveralPages;
begin
  const Document = CreateLaidOutDocument(Paragraphs(ParagraphCount));
  try
    const Pages = Document.Pages(ShortPageHeight);

    Assert.IsTrue(Length(Pages) > 1, 'The document needs several pages');
    Assert.AreEqual(Document.ContentHeight, Pages[High(Pages)].Bottom, Tolerance);
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.RenderSlice_FirstPage_DrawsTextInsideTarget;
begin
  const Document = CreateLaidOutDocument(SampleMarkdown);
  const Bitmap = CreateWhiteBitmap;
  try
    const Pages = Document.Pages(Document.ContentHeight);

    Document.RenderSlice(Bitmap.Canvas, SliceRect, Pages[0]);

    Assert.IsTrue(HasDarkPixelIn(Bitmap, SliceRect), 'The text shows inside the slice');
  finally
    Bitmap.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.RenderSlice_FirstPage_LeavesCanvasOutsideTargetUntouched;
begin
  const Document = CreateLaidOutDocument(Paragraphs(ParagraphCount));
  const Bitmap = CreateWhiteBitmap;
  try
    const Pages = Document.Pages(ShortPageHeight);

    Document.RenderSlice(Bitmap.Canvas, SliceRect, Pages[0]);

    Assert.IsFalse(HasNonWhitePixelOutside(Bitmap, SliceRect), 'Nothing is drawn outside the slice');
  finally
    Bitmap.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.RenderSlice_AfterDrawing_RestoresTransform;
begin
  const Document = CreateLaidOutDocument(SampleMarkdown);
  const Bitmap = CreateWhiteBitmap;
  try
    const Pages = Document.Pages(Document.ContentHeight);

    Document.RenderSlice(Bitmap.Canvas, SliceRect, Pages[0]);

    var Transform: TXForm;
    GetWorldTransform(Bitmap.Canvas.Handle, Transform);
    Assert.AreEqual(Single(1), Single(Transform.eM11), Tolerance);
    Assert.AreEqual(Single(1), Single(Transform.eM22), Tolerance);
    Assert.AreEqual(Single(0), Single(Transform.eDx), Tolerance);
    Assert.AreEqual(Single(0), Single(Transform.eDy), Tolerance);
  finally
    Bitmap.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.RenderSlice_OntoMetafile_RecordsTheText;
begin
  const Document = CreateLaidOutDocument(SampleMarkdown);
  const Metafile = TMetafile.Create;
  const Bitmap = CreateWhiteBitmap;
  try
    Metafile.SetSize(BitmapSize, BitmapSize);
    const Pages = Document.Pages(Document.ContentHeight);

    const MetafileCanvas = TMetafileCanvas.Create(Metafile, 0);
    try
      Document.RenderSlice(MetafileCanvas, SliceRect, Pages[0]);
    finally
      MetafileCanvas.Free;
    end;

    Bitmap.Canvas.Draw(0, 0, Metafile);

    Assert.IsFalse(Metafile.Empty, 'The page was recorded');
    Assert.IsTrue(HasDarkPixelIn(Bitmap, SliceRect), 'Playing the page back shows the text');
  finally
    Bitmap.Free;
    Metafile.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.RenderSlice_SecondPage_DrawsTextInsideTarget;
begin
  const Document = CreateLaidOutDocument(Paragraphs(ParagraphCount));
  const Bitmap = CreateWhiteBitmap;
  try
    const Pages = Document.Pages(ShortPageHeight);

    Document.RenderSlice(Bitmap.Canvas, SliceRect, Pages[1]);

    Assert.IsTrue(HasDarkPixelIn(Bitmap, SliceRect), 'The second page shows its text');
  finally
    Bitmap.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.CreateSliceMetafile_SecondPage_ClipsWithRegionsOnly;
begin
  const Document = CreateLaidOutDocument(Paragraphs(ParagraphCount));
  try
    const Pages = Document.Pages(ShortPageHeight);
    const Metafile = Document.CreateSliceMetafile(Pages[1]);
    try
      Assert.AreEqual(0, CountRecords(Metafile, EMR_INTERSECTCLIPRECT), 'No clip rectangles');
      Assert.AreEqual(0, CountRecords(Metafile, EMR_SETWINDOWORGEX), 'No moved window origin');
      Assert.IsTrue(CountRecords(Metafile, EMR_EXTSELECTCLIPRGN) > 0, 'The slice is clipped with a region');
    finally
      Metafile.Free;
    end;
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.CreateSliceMetafile_SecondPageOfWrappedParagraph_RecordsNoTextAbovePage;
begin
  const Document = CreateLaidOutDocument(DupeString('Words that wrap onto many lines. ', WrappedSentenceCount));
  try
    const Pages = Document.Pages(ShortPageHeight);
    const Metafile = Document.CreateSliceMetafile(Pages[1]);
    try
      Assert.IsTrue(CountRecords(Metafile, EMR_EXTTEXTOUTW) > 0, 'The second page records its text');
      Assert.IsTrue(LowestTextReferenceY(Metafile) >= 0,
        'The line ending at the top of the page is left out, not recorded and clipped away');
    finally
      Metafile.Free;
    end;
  finally
    Document.Free;
  end;
end;

// The metafile of a slice is a whole number of units high; a slice of a
// fraction of that keeps its proportions on the page.
procedure TMarkdownVclPrintDocumentTests.SliceTarget_ShortSlice_ScalesBothSidesAlike;
begin
  const Document = CreateLaidOutDocument(SampleMarkdown);
  try
    const Span = TMarkdownPageSpan.Create(0, ShortSliceHeight);
    const PageSize = Round(ColumnWidth * SliceScale);
    const Metafile = Document.CreateSliceMetafile(Span);
    try
      const Placed = Document.SliceTarget(TRect.Create(0, 0, PageSize, PageSize), Span);

      const HorizontalScale = Placed.Width / Metafile.MMWidth;
      const VerticalScale = Placed.Height / Metafile.MMHeight;
      Assert.AreEqual(1.0, VerticalScale / HorizontalScale, AspectTolerance);
    finally
      Metafile.Free;
    end;
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.SliceTarget_PrinterResolution_KeepsSizeOnPaper(const HorizontalResolution, VerticalResolution: Integer);
begin
  const Document = CreateLaidOutDocument(SampleMarkdown);
  try
    const Resolution = TPoint.Create(HorizontalResolution, VerticalResolution);
    const ColumnInches = Document.ContentWidth / Document.PixelsPerInch;
    const PageInches = Document.ContentHeight / Document.PixelsPerInch;
    const Target = TRect.Create(0, 0, Round(ColumnInches * Resolution.X), Round(PageInches * Resolution.Y));

    const Pages = Document.Pages(Document.ContentHeight);
    const Placed = Document.SliceTarget(Target, Pages[0], Resolution);

    Assert.AreEqual(Double(ColumnInches), Placed.Width / Resolution.X, Tolerance, 'Width in inches');
    Assert.AreEqual(Double(PageInches), Placed.Height / Resolution.Y, Tolerance, 'Height in inches');
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.SliceTarget_ZeroResolution_Raises(const HorizontalResolution, VerticalResolution: Integer);
begin
  const Document = CreateLaidOutDocument(SampleMarkdown);
  try
    const Resolution = TPoint.Create(HorizontalResolution, VerticalResolution);
    const Pages = Document.Pages(Document.ContentHeight);

    Assert.WillRaise(
      procedure
      begin
        Document.SliceTarget(SliceRect, Pages[0], Resolution);
      end,
      EMarkdownError);
  finally
    Document.Free;
  end;
end;

// Paper does not scroll: a formula wider than the column is shrunk into it,
// rather than cut off at its edge.
procedure TMarkdownVclPrintDocumentTests.CreateSliceMetafile_FormulaWiderThanColumn_FitsIntoColumn;
begin
  const Document = CreateLaidOutDocument(WideFormula(WideFormulaTermCount));
  try
    var Scroller: IDisplayScroller;
    Assert.IsTrue(Supports(Document.DisplayList.Items[0], IDisplayScroller, Scroller), 'The formula scrolls on screen');
    Assert.IsTrue(Scroller.ContentWidth > 2 * Document.ContentWidth, 'The formula is wider than the column');

    const Pages = Document.Pages(Document.ContentHeight);
    const Metafile = Document.CreateSliceMetafile(Pages[0]);
    try
      const Rightmost = RightmostTextReferenceX(Metafile) / TMarkdownPrintDocument.SliceUnitsPerLayoutUnit;
      Assert.IsTrue(Rightmost < Document.ContentWidth, Format('The last term starts inside the column: %g', [Rightmost]));
      Assert.IsTrue(Rightmost > Document.ContentWidth / 2, 'The formula takes the width of the column');
    finally
      Metafile.Free;
    end;
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.CreateSliceMetafile_FormulaWiderThanColumn_KeepsShrunkGlyphSizes;
begin
  const Document = CreateLaidOutDocument(WideFormula(ShrunkFormulaTermCount));
  try
    const DisplayList = Document.DisplayList;
    const Scroller = DisplayList.Items[0] as IDisplayScroller;
    const Scale = Scroller.Bounds.Width / Scroller.ContentWidth;
    const UnitsPerLayoutUnit = TMarkdownPrintDocument.SliceUnitsPerLayoutUnit;

    const Pages = Document.Pages(Document.ContentHeight);
    const Metafile = Document.CreateSliceMetafile(Pages[0]);
    try
      const Heights = RecordedFontHeights(Metafile);
      var RunCount := 0;
      for var Index := 1 to Scroller.ItemCount do
      begin
        var Run: IDisplayTextRun;
        if not Supports(DisplayList.Items[Index], IDisplayTextRun, Run) then
          Continue;
        Inc(RunCount);

        const Expected = Run.Font.Size * Scale;
        var Closest := MaxSingle;
        for var Height in Heights do
        begin
          Closest := Min(Closest, Abs(Height / UnitsPerLayoutUnit - Expected));
        end;
        Assert.IsTrue(Closest <= ShrunkGlyphSizeTolerance,
          Format('A glyph of %g layout units is drawn %g off its size', [Expected, Closest]));
      end;
      Assert.IsTrue(RunCount > 0, 'The formula has text');
    finally
      Metafile.Free;
    end;
  finally
    Document.Free;
  end;
end;

// The page is recorded at a finer unit than the layout; the characters keep
// the advances they have at the size of the layout, so a run ends where the
// next one starts.
procedure TMarkdownVclPrintDocumentTests.CreateSliceMetafile_Sentence_RecordsAdvancesOfLayout;
begin
  const Document = CreateLaidOutDocument(MeasuredSentence);
  const AtLayoutSize = TMetafile.Create;
  try
    var Run: IDisplayTextRun;
    Assert.IsTrue(Supports(Document.DisplayList.Items[0], IDisplayTextRun, Run), 'The sentence is one run');

    AtLayoutSize.SetSize(Ceil(ColumnWidth), Ceil(Run.Bounds.Height));
    const AtLayoutSizeCanvas = TMetafileCanvas.Create(AtLayoutSize, 0);
    try
      const Painter: IPainter = TMarkdownVclPainter.Create(AtLayoutSizeCanvas);
      Painter.DrawTextRun(TLayoutPointF.Create(0, 0), Run.Text, Run.Font, Run.Color);
    finally
      AtLayoutSizeCanvas.Free;
    end;

    const Pages = Document.Pages(Document.ContentHeight);
    const Metafile = Document.CreateSliceMetafile(Pages[0]);
    try
      const Expected = FirstTextAdvance(AtLayoutSize) * TMarkdownPrintDocument.SliceUnitsPerLayoutUnit;
      Assert.AreEqual(Expected, FirstTextAdvance(Metafile));
    finally
      Metafile.Free;
    end;
  finally
    AtLayoutSize.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.RenderSlice_MissingImage_KeepsFrameOneLayoutUnitWide;
begin
  const Document = CreateLaidOutDocument(MissingImage);
  const Bitmap = CreateWhiteBitmap;
  try
    const Scale = TMarkdownPrintDocument.SliceUnitsPerLayoutUnit;
    const TargetWidth = Round(ColumnWidth * Scale);
    const Bounds = Document.DisplayList.Items[0].Bounds;
    const Left = Round(Bounds.Left * Scale);
    const MiddleY = Round((Bounds.Top + Bounds.Bottom) / 2 * Scale);

    const Pages = Document.Pages(Document.ContentHeight);
    Document.RenderSlice(Bitmap.Canvas, TRect.Create(0, 0, TargetWidth, TargetWidth), Pages[0]);

    Assert.IsFalse(IsWhite(Bitmap.Canvas.Pixels[Left + Scale - 1, MiddleY]), 'The frame fills the layout unit');
    Assert.IsTrue(IsWhite(Bitmap.Canvas.Pixels[Left + Scale + 1, MiddleY]), 'The frame is no wider');
  finally
    Bitmap.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.CreateSliceMetafile_BrokenImage_KeepsCrossOneLayoutUnitWide;
begin
  const Document = CreateLaidOutDocument(MissingImage);
  try
    Document.BrokenImageQuery :=
      function(const Source: string): Boolean
      begin
        Result := True;
      end;

    const Pages = Document.Pages(Document.ContentHeight);
    const Metafile = Document.CreateSliceMetafile(Pages[0]);
    try
      Assert.AreEqual(TMarkdownPrintDocument.SliceUnitsPerLayoutUnit, WidestPen(Metafile));
    finally
      Metafile.Free;
    end;
  finally
    Document.Free;
  end;
end;

// Windows gives a thread that is not DPI-aware the scaled resolution of the
// screen, but writes the real one into the header. The two differ only when the
// main screen is scaled, so at 100 percent this passes either way.
procedure TMarkdownVclPrintDocumentTests.CreateSliceMetafile_DpiUnawareThread_FrameMatchesScreenInHeader;
begin
  const Document = CreateLaidOutDocument(SampleMarkdown);
  try
    const Pages = Document.Pages(Document.ContentHeight);

    var Metafile: TMetafile;
    const PreviousContext = SetThreadDpiAwarenessContext(DPI_AWARENESS_CONTEXT_UNAWARE);
    try
      Metafile := Document.CreateSliceMetafile(Pages[0]);
    finally
      SetThreadDpiAwarenessContext(PreviousContext);
    end;

    try
      var Header: TEnhMetaHeader;
      Assert.IsTrue(GetEnhMetaFileHeader(Metafile.Handle, SizeOf(Header), @Header) <> 0, 'The metafile has a header');

      const FrameMillimeters = Header.rclFrame.Width / HundredthsPerMillimeter;
      const FrameUnits = FrameMillimeters * Header.szlDevice.cx / Header.szlMillimeters.cx;
      Assert.AreEqual(Double(ColumnWidth * TMarkdownPrintDocument.SliceUnitsPerLayoutUnit), Double(FrameUnits), 1.0);
    finally
      Metafile.Free;
    end;
  finally
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.RenderSlice_MissingImage_DrawsAllFourEdgesOfFrame(const TargetWidth: Integer);
begin
  const Document = CreateLaidOutDocument(MissingImage);
  const Bitmap = TBitmap.Create;
  try
    const Scale = TargetWidth / ColumnWidth;
    const Bounds = Document.DisplayList.Items[0].Bounds;
    const Frame = TRect.Create(Round(Bounds.Left * Scale), Round(Bounds.Top * Scale), Round(Bounds.Right * Scale),
                               Round(Bounds.Bottom * Scale));
    const MiddleX = (Frame.Left + Frame.Right) div 2;
    const MiddleY = (Frame.Top + Frame.Bottom) div 2;
    const Reach = Ceil(2 * Scale) + 1;

    Bitmap.PixelFormat := pf32bit;
    Bitmap.SetSize(Frame.Right + Reach, Frame.Bottom + Reach);

    const Pages = Document.Pages(Document.ContentHeight);
    Document.RenderSlice(Bitmap.Canvas, TRect.Create(0, 0, TargetWidth, TargetWidth), Pages[0]);

    Assert.IsTrue(HasInkIn(Bitmap, TRect.Create(Frame.Left, MiddleY, Frame.Left + Reach, MiddleY + 1)), 'Left edge');
    Assert.IsTrue(HasInkIn(Bitmap, TRect.Create(MiddleX, Frame.Top, MiddleX + 1, Frame.Top + Reach)), 'Top edge');
    Assert.IsTrue(HasInkIn(Bitmap, TRect.Create(Frame.Right - Reach, MiddleY, Frame.Right, MiddleY + 1)), 'Right edge');
    Assert.IsTrue(HasInkIn(Bitmap, TRect.Create(MiddleX, Frame.Bottom - Reach, MiddleX + 1, Frame.Bottom)),
      'Bottom edge');
  finally
    Bitmap.Free;
    Document.Free;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.CalculateContentRect_PerMargin_KeepsMarginFromPaperEdge(const PrintableWidth, Margin, ExpectedLeft, ExpectedTop, ExpectedRight, ExpectedBottom: Integer);
begin
  const PrintableSize   = TSize.Create(PrintableWidth, PrintableHeight);
  const PaperSize       = TSize.Create(PaperWidth, PaperHeight);
  const PrintableOrigin = TPoint.Create(PrintableLeft, PrintableTop);
  const MarginSize      = TSize.Create(Margin, Margin);

  const Content = TMarkdownPrintDocument.CalculateContentRect(PrintableSize, PaperSize, PrintableOrigin, MarginSize);

  Assert.AreEqual(ExpectedLeft, Content.Left);
  Assert.AreEqual(ExpectedTop, Content.Top);
  Assert.AreEqual(ExpectedRight, Content.Right);
  Assert.AreEqual(ExpectedBottom, Content.Bottom);
end;

procedure TMarkdownVclPrintDocumentTests.CreatePrintDocument_FromViewer_CopiesTextAndTheme;
begin
  const Viewer = TMarkdownViewer.Create(nil);
  try
    Viewer.ThemePreset := TMarkdownThemePreset.Dark;
    Viewer.Text := SampleMarkdown;

    const Document = Viewer.CreatePrintDocument;
    try
      Assert.AreEqual(SampleMarkdown, Document.Text);
      Assert.IsTrue(Document.Theme <> Viewer.Theme, 'The document keeps a theme of its own');
      Assert.AreNotEqual(Viewer.Theme.BackgroundColor, Document.Theme.BackgroundColor,
        'A dark viewer prints on a light page');
    finally
      Document.Free;
    end;
  finally
    Viewer.Free;
  end;
end;

// A block override draws on paper what it draws in the viewer, from what the
// host keeps in the viewer's extension data.
procedure TMarkdownVclPrintDocumentTests.CreatePrintDocument_FromViewer_LaysOutWithItsExtensionData;
begin
  TMarkdownLayoutEngine.RegisterBlockOverride(TBoxBlockOverride.Create, TBoxBlockOverride.Priority);
  try
    const Viewer = TMarkdownViewer.Create(nil);
    const Plain = TMarkdownPrintDocument.Create;
    try
      Viewer.Text := BoxThenText;
      Viewer.ExtensionData.SetValue(TBoxBlockOverride.OverrideName, TBoxHeight.Create(GrownBoxHeight));
      Plain.Text := BoxThenText;
      Plain.LayOut(ColumnWidth, LayoutUnitsPerInch);

      const Document = Viewer.CreatePrintDocument;
      try
        Document.LayOut(ColumnWidth, LayoutUnitsPerInch);

        Assert.IsTrue(Document.ExtensionData = Viewer.ExtensionData, 'The document reads what the viewer keeps');
        Assert.AreEqual(Single(GrownBoxHeight - TBoxBlockOverride.DefaultBarHeight),
          Document.ContentHeight - Plain.ContentHeight, Tolerance, 'The box is as tall as in the viewer');
      finally
        Document.Free;
      end;
    finally
      Plain.Free;
      Viewer.Free;
    end;
  finally
    TMarkdownLayoutEngine.ClearBlockOverrides;
  end;
end;

procedure TMarkdownVclPrintDocumentTests.CreatePrintDocument_FromViewer_PrintsItsOpenedSections;
begin
  const Keys = SectionKeys;
  const Viewer = TMarkdownViewer.Create(nil);
  try
    Viewer.Text := ClosedSectionMarkdown;
    Viewer.ToggledSections := Keys;

    const Document = Viewer.CreatePrintDocument;
    try
      Document.LayOut(ColumnWidth, LayoutUnitsPerInch);

      Assert.AreEqual(1, Integer(Length(Document.ToggledSections)), 'The document takes the sections of the viewer');
      Assert.AreEqual(Keys[0], Document.ToggledSections[0]);
      Assert.IsTrue(TMarkdownTestDisplayListHelpers.ShowsText(Document.DisplayList, SectionContentText),
        'The section the reader opened prints opened');
    finally
      Document.Free;
    end;
  finally
    Viewer.Free;
  end;
end;

end.

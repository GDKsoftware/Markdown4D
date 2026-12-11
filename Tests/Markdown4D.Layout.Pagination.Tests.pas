unit Markdown4D.Layout.Pagination.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.Pagination,
  Markdown4D.Theme;

type
  [TestFixture]
  TMarkdownPaginationTests = class
  private
    const
      BaseFamilyName = 'Test Sans';
      BaseFontSize = 16.0;
      LayoutWidth = 400.0;
      ShortPageHeight = 100.0;
      TinyPageHeight = 10.0;
      ParagraphCount = 40;
      LeadingParagraphCount = 6;
      ImagePageHeight = 1200.0;
      HeadingText = 'Heading';
      Tolerance = 0.01;
      LineHeight = 20.0;
      LineBaseline = 15.0;
      ChartPageHeight = 300.0;
      ChartTop = 100.0;
      FittingChartBottom = 400.0;
      TallChartBottom = 500.0;
      ShortDiagramParagraphCount = 2;
    class function CreateTestTheme: TMarkdownTheme;
    class function LayOut(const Source: string; out Document: IMarkdownDocument): IMarkdownDisplayList;
    class function Paragraphs(const Count: Integer): string;
    class function BlockIndexOf(const Document: IMarkdownDocument; const Kind: TMarkdownNodeKind): Integer;
    class procedure AssertPagesCoverDocument(const Pages: TArray<TMarkdownPageSpan>; const ContentHeight: Single);
    class procedure AssertNoTextCut(const DisplayList: IMarkdownDisplayList; const Pages: TArray<TMarkdownPageSpan>);
    class function ImagesAt(const Bounds: TArray<TLayoutRectF>): IMarkdownDisplayList;
    class function LineThenChart(const ChartBottom: Single): IMarkdownDisplayList;
    class function LayOutDiagramAfterParagraphs(const DiagramParagraphCount: Integer;
      out Document: IMarkdownDocument): IMarkdownDisplayList;

  public
    [Test]
    procedure Pages_ShortDocument_IsOnePage;

    [Test]
    procedure Pages_EmptyDocument_IsOneEmptyPage;

    [Test]
    procedure Pages_LongDocument_CoverItWithoutGaps;

    [Test]
    [TestCase('Short', '100')]
    [TestCase('Odd', '77')]
    [TestCase('Tall', '333')]
    procedure Pages_LongDocument_NeverCutThroughText(const PageHeight: Single);

    [Test]
    procedure Pages_LineTallerThanPage_StillMoveOn;

    [Test]
    procedure Pages_ImageTallerThanPageAfterGap_LeavesNoBlankPage;

    [Test]
    procedure Pages_ImageTallerThanPageBelowContent_StartsNextPage;

    [Test]
    procedure Pages_ImageJustFittingPageAfterGap_LeavesNoBlankPage;

    [Test]
    procedure Pages_HeadingAtEndOfPage_MovesToNextPage;

    [Test]
    procedure Pages_WithoutDocument_LeaveHeadingAtEndOfPage;

    [Test]
    procedure Pages_ChartFittingOnPage_MovesToNextPageWhole;

    [Test]
    procedure Pages_ChartTallerThanPage_IsCut;

    [Test]
    procedure Pages_DiagramOfExtensionFittingOnPage_MovesToNextPageWhole;

    [Test]
    procedure Pages_DiagramOfExtensionTallerThanPage_IsCut;

    [Test]
    procedure Pages_ZeroHeight_Raises;

    [Test]
    procedure NextPageBottom_RestFits_IsEndOfDocument;
  end;

implementation

uses
  System.SysUtils,
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Layout.Engine,
  Markdown4D.Layout.FakeMeasurer,
  Markdown4D.Layout.Primitives,
  Markdown4D.Tests.BoxOverride;

class function TMarkdownPaginationTests.CreateTestTheme: TMarkdownTheme;
begin
  Result := TMarkdownTheme.CreateLight;

  Result.BaseFont := TMarkdownFontStyle.Create(BaseFamilyName, BaseFontSize);
  Result.ContentPadding := 0;
end;

class function TMarkdownPaginationTests.LayOut(const Source: string; out Document: IMarkdownDocument): IMarkdownDisplayList;
begin
  const Theme = CreateTestTheme;
  try
    Document := TMarkdown.Parse(Source, TMarkdownDialect.Gfm);
    const Measurer: ITextMeasurer = TFakeTextMeasurer.Create;

    Result := TMarkdownLayoutEngine.LayoutDocument(Document, LayoutWidth, Theme, Measurer);
  finally
    Theme.Free;
  end;
end;

class function TMarkdownPaginationTests.Paragraphs(const Count: Integer): string;
begin
  Result := '';

  for var Index := 1 to Count do
  begin
    Result := Result + Format('Paragraph number %d with a few words in it.'#10#10, [Index]);
  end;
end;

class function TMarkdownPaginationTests.BlockIndexOf(const Document: IMarkdownDocument;
  const Kind: TMarkdownNodeKind): Integer;
begin
  for var Index := 0 to Document.ChildCount - 1 do
  begin
    if Document.Children[Index].Kind = Kind then
    begin
      Result := Index;
      Exit;
    end;
  end;

  Result := -1;
end;

class procedure TMarkdownPaginationTests.AssertPagesCoverDocument(const Pages: TArray<TMarkdownPageSpan>;
  const ContentHeight: Single);
begin
  Assert.IsTrue(Length(Pages) > 0, 'There is at least one page');
  Assert.AreEqual(Single(0), Pages[0].Top, Tolerance, 'The first page starts at the top');
  Assert.AreEqual(ContentHeight, Pages[High(Pages)].Bottom, Tolerance, 'The last page ends at the end');

  for var Index := 1 to High(Pages) do
  begin
    Assert.AreEqual(Pages[Index - 1].Bottom, Pages[Index].Top, Tolerance,
      Format('Page %d starts where page %d ends', [Index + 1, Index]));
    Assert.IsTrue(Pages[Index - 1].Height > 0, Format('Page %d is not empty', [Index]));
  end;
end;

class procedure TMarkdownPaginationTests.AssertNoTextCut(const DisplayList: IMarkdownDisplayList;
  const Pages: TArray<TMarkdownPageSpan>);
begin
  for var PageIndex := 0 to High(Pages) - 1 do
  begin
    const Cut = Pages[PageIndex].Bottom;
    for var ItemIndex := 0 to DisplayList.ItemCount - 1 do
    begin
      const Item = DisplayList.Items[ItemIndex];
      if Item.Kind <> TDisplayItemKind.TextRun then
        Continue;

      const IsCut = (Item.Bounds.Top < Cut - Tolerance) and (Item.Bounds.Bottom > Cut + Tolerance);
      Assert.IsFalse(IsCut, Format('The cut at %g runs through "%s"', [Cut, (Item as IDisplayTextRun).Text]));
    end;
  end;
end;

class function TMarkdownPaginationTests.ImagesAt(const Bounds: TArray<TLayoutRectF>): IMarkdownDisplayList;
begin
  var Items: TArray<IDisplayItem> := [];
  for var ImageBounds in Bounds do
  begin
    Items := Items + [TDisplayImage.Create(ImageBounds, nil, '', '')];
  end;

  var NoBlocks: TArray<TLayoutBlockInfo>;
  var NoRecomputed: TArray<Integer>;
  const Height = Bounds[High(Bounds)].Bottom;
  Result := TMarkdownDisplayList.Create(Items, NoBlocks, LayoutWidth, LayoutWidth, Height, NoRecomputed);
end;

// A line of text, and below it a chart from ChartTop to ChartBottom drawn
// as a polygon, each a block of its own.
class function TMarkdownPaginationTests.LineThenChart(const ChartBottom: Single): IMarkdownDisplayList;
begin
  const Line: IDisplayItem = TDisplayTextRun.Create(TLayoutRectF.Create(0, 0, LayoutWidth, LineHeight), nil, 'text',
    TMarkdownFontStyle.Create(BaseFamilyName, BaseFontSize), $FF000000, LineBaseline, 0);
  const Corners: TArray<TLayoutPointF> = [
    TLayoutPointF.Create(0, ChartTop),
    TLayoutPointF.Create(LayoutWidth, ChartTop),
    TLayoutPointF.Create(0, ChartBottom)];
  const Chart: IDisplayItem = TDisplayPolygon.Create(TLayoutRectF.Create(0, ChartTop, LayoutWidth, ChartBottom), nil,
    Corners, $FF0000FF, 0, 0);

  const Items: TArray<IDisplayItem> = [Line, Chart];
  const Blocks: TArray<TLayoutBlockInfo> = [
    TLayoutBlockInfo.Create(0, 1, 0, LineHeight, 0, 0),
    TLayoutBlockInfo.Create(1, 1, ChartTop, ChartBottom - ChartTop, 0, 0)];
  var NoRecomputed: TArray<Integer>;
  Result := TMarkdownDisplayList.Create(Items, Blocks, LayoutWidth, LayoutWidth, ChartBottom, NoRecomputed);
end;

// Paragraphs, then a box the test extension draws in place of a fenced
// block: a bar and, below it, DiagramParagraphCount paragraphs of its own.
// The caller registers the extension.
class function TMarkdownPaginationTests.LayOutDiagramAfterParagraphs(const DiagramParagraphCount: Integer;
  out Document: IMarkdownDocument): IMarkdownDisplayList;
begin
  const Source = Paragraphs(LeadingParagraphCount) + TBoxBlockOverride.Markdown(Paragraphs(DiagramParagraphCount));

  Result := LayOut(Source, Document);
end;

procedure TMarkdownPaginationTests.Pages_ShortDocument_IsOnePage;
begin
  var Document: IMarkdownDocument;
  const DisplayList = LayOut('One short paragraph.', Document);
  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    const Pages = Pagination.Pages(ShortPageHeight);

    Assert.AreEqual(1, Integer(Length(Pages)));
    AssertPagesCoverDocument(Pages, DisplayList.Height);
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_EmptyDocument_IsOneEmptyPage;
begin
  var Document: IMarkdownDocument;
  const DisplayList = LayOut('', Document);
  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    const Pages = Pagination.Pages(ShortPageHeight);

    Assert.AreEqual(1, Integer(Length(Pages)));
    Assert.AreEqual(Single(0), Pages[0].Top, Tolerance);
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_LongDocument_CoverItWithoutGaps;
begin
  var Document: IMarkdownDocument;
  const DisplayList = LayOut(Paragraphs(ParagraphCount), Document);
  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    const Pages = Pagination.Pages(ShortPageHeight);

    Assert.IsTrue(Length(Pages) > 1, 'The document needs several pages');
    AssertPagesCoverDocument(Pages, DisplayList.Height);
    for var Page in Pages do
    begin
      Assert.IsTrue(Page.Height <= ShortPageHeight + Tolerance, 'No page holds more than fits');
    end;
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_LongDocument_NeverCutThroughText(const PageHeight: Single);
begin
  var Document: IMarkdownDocument;
  const DisplayList = LayOut(Paragraphs(ParagraphCount), Document);
  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    const Pages = Pagination.Pages(PageHeight);

    AssertPagesCoverDocument(Pages, DisplayList.Height);
    AssertNoTextCut(DisplayList, Pages);
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_LineTallerThanPage_StillMoveOn;
begin
  var Document: IMarkdownDocument;
  const DisplayList = LayOut(Paragraphs(2), Document);
  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    const Pages = Pagination.Pages(TinyPageHeight);

    AssertPagesCoverDocument(Pages, DisplayList.Height);
    for var Page in Pages do
    begin
      Assert.IsTrue(Page.Height <= TinyPageHeight + Tolerance, 'A page too small for a line is still filled');
    end;
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_ImageTallerThanPageAfterGap_LeavesNoBlankPage;
begin
  // The first page ends in the gap above the tall image.
  const DisplayList = ImagesAt([
    TLayoutRectF.Create(0, 0, LayoutWidth, 1190),
    TLayoutRectF.Create(0, 1205, LayoutWidth, 2705)]);

  const Pagination = TMarkdownPagination.Create(DisplayList);
  try
    const Pages = Pagination.Pages(ImagePageHeight);

    AssertPagesCoverDocument(Pages, DisplayList.Height);
    Assert.AreEqual(3, Integer(Length(Pages)));
    Assert.AreEqual(Single(1200), Pages[1].Top, Tolerance);
    Assert.AreEqual(Single(2400), Pages[1].Bottom, Tolerance, 'The tall image is cut on the page it starts on');
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_ImageJustFittingPageAfterGap_LeavesNoBlankPage;
begin
  // The first page ends in the gap above an image a little shorter than a
  // page, which starts below the cut and so overflows the second page.
  const DisplayList = ImagesAt([
    TLayoutRectF.Create(0, 0, LayoutWidth, 1195),
    TLayoutRectF.Create(0, 1205, LayoutWidth, 2402)]);

  const Pagination = TMarkdownPagination.Create(DisplayList);
  try
    const Pages = Pagination.Pages(ImagePageHeight);

    AssertPagesCoverDocument(Pages, DisplayList.Height);
    Assert.AreEqual(Single(1200), Pages[1].Top, Tolerance);
    Assert.AreEqual(Single(2400), Pages[1].Bottom, Tolerance, 'The image stays on the page that holds only the gap above it');
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_ImageTallerThanPageBelowContent_StartsNextPage;
begin
  const DisplayList = ImagesAt([
    TLayoutRectF.Create(0, 0, LayoutWidth, 100),
    TLayoutRectF.Create(0, 105, LayoutWidth, 1605)]);

  const Pagination = TMarkdownPagination.Create(DisplayList);
  try
    const Pages = Pagination.Pages(ImagePageHeight);

    AssertPagesCoverDocument(Pages, DisplayList.Height);
    Assert.AreEqual(Single(105), Pages[0].Bottom, Tolerance, 'The tall image starts the second page');
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_HeadingAtEndOfPage_MovesToNextPage;
begin
  var Document: IMarkdownDocument;
  const Source = Paragraphs(LeadingParagraphCount) + '## ' + HeadingText + #10#10 + Paragraphs(1);
  const DisplayList = LayOut(Source, Document);
  const Heading = DisplayList.BlockInfos[BlockIndexOf(Document, TMarkdownNodeKind.Heading)];
  // Room for the heading but not for the line after it.
  const PageHeight = Heading.Top + Heading.Height + Tolerance;

  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    const Pages = Pagination.Pages(PageHeight);

    Assert.IsTrue(Pages[0].Bottom <= Heading.Top + Tolerance, 'The heading starts the second page');
    AssertNoTextCut(DisplayList, Pages);
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_WithoutDocument_LeaveHeadingAtEndOfPage;
begin
  var Document: IMarkdownDocument;
  const Source = Paragraphs(LeadingParagraphCount) + '## ' + HeadingText + #10#10 + Paragraphs(1);
  const DisplayList = LayOut(Source, Document);
  const Heading = DisplayList.BlockInfos[BlockIndexOf(Document, TMarkdownNodeKind.Heading)];
  const PageHeight = Heading.Top + Heading.Height + Tolerance;

  const Pagination = TMarkdownPagination.Create(DisplayList);
  try
    const Pages = Pagination.Pages(PageHeight);

    Assert.IsTrue(Pages[0].Bottom > Heading.Top + Tolerance, 'Without the document the heading ends the first page');
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_ChartFittingOnPage_MovesToNextPageWhole;
begin
  const DisplayList = LineThenChart(FittingChartBottom);

  const Pagination = TMarkdownPagination.Create(DisplayList);
  try
    const Pages = Pagination.Pages(ChartPageHeight);

    AssertPagesCoverDocument(Pages, DisplayList.Height);
    Assert.AreEqual(2, Integer(Length(Pages)));
    Assert.AreEqual(Single(ChartTop), Pages[0].Bottom, Tolerance, 'The chart starts the second page');
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_ChartTallerThanPage_IsCut;
begin
  const DisplayList = LineThenChart(TallChartBottom);

  const Pagination = TMarkdownPagination.Create(DisplayList);
  try
    const Pages = Pagination.Pages(ChartPageHeight);

    AssertPagesCoverDocument(Pages, DisplayList.Height);
    Assert.AreEqual(Single(ChartPageHeight), Pages[0].Bottom, Tolerance, 'The first page is filled with the chart');
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.Pages_DiagramOfExtensionFittingOnPage_MovesToNextPageWhole;
begin
  TMarkdownLayoutEngine.RegisterBlockOverride(TBoxBlockOverride.Create, TBoxBlockOverride.Priority);
  try
    var Document: IMarkdownDocument;
    const DisplayList = LayOutDiagramAfterParagraphs(ShortDiagramParagraphCount, Document);
    const Diagram = DisplayList.BlockInfos[BlockIndexOf(Document, TMarkdownNodeKind.CodeBlock)];
    // The page ends half-way down the diagram, which would fit on the next.
    const PageHeight = Diagram.Top + Diagram.Height / 2;
    Assert.IsTrue(Diagram.Height <= PageHeight, 'The diagram fits on a page');

    const Pagination = TMarkdownPagination.Create(DisplayList, Document);
    try
      const Pages = Pagination.Pages(PageHeight);

      AssertPagesCoverDocument(Pages, DisplayList.Height);
      Assert.IsTrue(Pages[0].Bottom <= Diagram.Top + Tolerance, 'The diagram starts the second page');
    finally
      Pagination.Free;
    end;
  finally
    TMarkdownLayoutEngine.ClearBlockOverrides;
  end;
end;

procedure TMarkdownPaginationTests.Pages_DiagramOfExtensionTallerThanPage_IsCut;
begin
  TMarkdownLayoutEngine.RegisterBlockOverride(TBoxBlockOverride.Create, TBoxBlockOverride.Priority);
  try
    var Document: IMarkdownDocument;
    const DisplayList = LayOutDiagramAfterParagraphs(ParagraphCount, Document);
    const Diagram = DisplayList.BlockInfos[BlockIndexOf(Document, TMarkdownNodeKind.CodeBlock)];
    const PageHeight = Diagram.Top + Diagram.Height / 2;
    Assert.IsTrue(Diagram.Height > PageHeight, 'The diagram is taller than a page');

    const Pagination = TMarkdownPagination.Create(DisplayList, Document);
    try
      const Pages = Pagination.Pages(PageHeight);

      AssertPagesCoverDocument(Pages, DisplayList.Height);
      AssertNoTextCut(DisplayList, Pages);
      Assert.IsTrue(Pages[0].Bottom > Diagram.Top + Tolerance, 'The first page holds the top of the diagram');
    finally
      Pagination.Free;
    end;
  finally
    TMarkdownLayoutEngine.ClearBlockOverrides;
  end;
end;

procedure TMarkdownPaginationTests.Pages_ZeroHeight_Raises;
begin
  var Document: IMarkdownDocument;
  const DisplayList = LayOut(Paragraphs(2), Document);
  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    Assert.WillRaise(
      procedure
      begin
        Pagination.Pages(0);
      end,
      EMarkdownError,
      'A page needs a height');
  finally
    Pagination.Free;
  end;
end;

procedure TMarkdownPaginationTests.NextPageBottom_RestFits_IsEndOfDocument;
begin
  var Document: IMarkdownDocument;
  const DisplayList = LayOut(Paragraphs(ParagraphCount), Document);
  const Pagination = TMarkdownPagination.Create(DisplayList, Document);
  try
    const Top = DisplayList.Height - ShortPageHeight / 2;

    Assert.AreEqual(DisplayList.Height, Pagination.NextPageBottom(Top, ShortPageHeight), Tolerance);
  finally
    Pagination.Free;
  end;
end;

end.

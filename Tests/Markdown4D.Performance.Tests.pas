unit Markdown4D.Performance.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Defines;

type
  [TestFixture]
  TPerformanceBudgetTests = class
  private
    const
      HundredKilobyteLength = 100 * 1024;
      FourHundredKilobyteLength = 400 * 1024;
      AppendChunkLength = 200;
      ReplaceSamplePositionCount = 25;
      EmphasisDelimiterCount = 2500;
      SingleRun = 1;
      AppendMedianBudgetMilliseconds = 5.0;
      ReplaceMedianBudgetMilliseconds = 10.0;
      ReplaceScalingRatioBudget = 2.5;
      EmphasisBudgetMilliseconds = 500.0;
      NestedListMarkerCount = 10000;
      NestedListMarkerScalingCount = 20000;
      NestedListBudgetMilliseconds = 500.0;
      NestedListScalingRatioBudget = 3.0;
      AngleBracketCount = 20000;
      AngleBracketScalingCount = 40000;
      AngleBracketBudgetMilliseconds = 500.0;
      AngleBracketScalingRatioBudget = 3.0;
      RepeatedFragmentCount = 40000;
      RepeatedShortFragmentCount = 200000;
      RepeatedFragmentBudgetMilliseconds = 500.0;
    var
      FHundredKilobyteDocument: string;
      FFourHundredKilobyteDocument: string;

    procedure AssertParsesWithinBudget(const Source: string; const Dialect: TMarkdownDialect);

  public
    [SetupFixture]
    procedure SetupFixture;

    [Test]
    procedure Append_HundredKilobyteDocumentInChunks_MedianStaysUnderBudget;

    [Test]
    procedure ReplaceRange_SmallEditInHundredKilobyteDocument_MedianStaysUnderBudget;

    [Test]
    procedure ReplaceRange_HundredKilobyteVersusFourHundredKilobyte_ScalingRatioStaysUnderBudget;

    [Test]
    procedure Parse_AlternatingEmphasisDelimiters_StaysUnderBudget;

    [Test]
    procedure Parse_UnclosedEmphasisOpeners_StaysUnderBudget;

    [Test]
    procedure Parse_NestedListMarkers_StaysUnderBudget;

    [Test]
    procedure Parse_NestedListMarkers_ScalingRatioStaysUnderBudget;

    [Test]
    procedure Parse_AngleBracketRun_StaysUnderBudget;

    [Test]
    procedure Parse_AngleBracketRun_ScalingRatioStaysUnderBudget;

    [Test]
    procedure Parse_UnclosedLinkDestinations_StaysUnderBudget;

    [Test]
    [TestCase('Processing instruction', 'a<?,40000')]
    [TestCase('Comment', 'a<!--,30000')]
    [TestCase('Declaration', 'a<!a,100000')]
    [TestCase('CDATA section', 'a<![CDATA[,25000')]
    procedure Parse_UnclosedHtmlMarkup_StaysUnderBudget(const Fragment: string; const Count: Integer);

    [Test]
    procedure Parse_OpenBracketsBeforeManyLinks_StaysUnderBudget;

    [Test]
    procedure Parse_AutolinkBeforeManyClosingParentheses_StaysUnderBudget;

    [Test]
    procedure Parse_UnderscoredDomainStarts_StaysUnderBudget;

    [Test]
    procedure Parse_MathOpenersWithoutCloser_StaysUnderBudget;
  end;

  // Each test repeats one shape that used to cost a pass over everything
  // before it for every repetition. Where one pass takes long enough to time
  // steadily, the test doubles the shape and asks for about double the time.
  [TestFixture]
  TRenderingBudgetTests = class
  private
    const
      BudgetMilliseconds = 500.0;
      ScalingRatioBudget = 3.0;
      ViewportWidth = 800.0;
      ViewportHeight = 600.0;
      SvgOpening = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">';
      SvgClosing = '</svg>';
      SmallDrawingSize = 100;
      LargeDrawingSize = 3000;
      StrokedPointTripleCount = 5000;
      SubPathCount = 10000;
      SmallShapeCount = 100;
      OpenSummaryCount = 8000;
      UnmatchedBlockTagCount = 64000;
      UnmatchedInlineTagCount = 8000;
      OpenQuoteCount = 8000;
      AlignedLineCount = 16000;
      FrontMatterItemCount = 20000;
      ArrayPreambleGroupCount = 100000;
    class function LayoutMilliseconds(const Markdown: string): Double; static;
    class function RasterizeMilliseconds(const Svg: string): Double; static;
    class function StrokedPolyline(const PointTripleCount: Integer): string; static;
    class function UnmatchedInlineTags(const Count: Integer): string; static;
    class procedure AssertWithinBudget(const Milliseconds: Double; const Subject: string); static;
    class procedure AssertScalesInProportion(const SmallMilliseconds, LargeMilliseconds: Double; const Subject: string); static;

  public
    [SetupFixture]
    procedure SetupFixture;

    [Test]
    procedure Rasterize_LongStrokedPolyline_ScalesInProportion;

    [Test]
    procedure Rasterize_ManySubPathsOnTheSameRows_StaysUnderBudget;

    [Test]
    procedure Rasterize_ManySmallShapesInALargeDrawing_StaysUnderBudget;

    [Test]
    procedure HtmlSubset_ManySummariesLeftOpen_StaysUnderBudget;

    [Test]
    procedure HtmlSubset_ManyClosingTagsThatCloseNothing_StaysUnderBudget;

    [Test]
    procedure Layout_ManyInlineClosingTagsThatCloseNothing_ScalesInProportion;

    [Test]
    procedure Layout_ManyQuotesLeftOpen_ScalesInProportion;

    [Test]
    procedure Layout_ManyAlignedLines_StaysUnderBudget;

    [Test]
    procedure Layout_ManyGroupsLeftOpenInAnArrayPreamble_StaysUnderBudget;

    [Test]
    procedure FrontMatterTable_LongList_StaysUnderBudget;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Diagnostics,
  Markdown4D.Pipeline,
  Markdown4D.Html.Subset,
  Markdown4D.Extensions.FrontMatter,
  Markdown4D.Image.Svg,
  Markdown4D.Image.Svg.Native,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.FakeMeasurer,
  Markdown4D.Theme,
  Markdown4D.Viewer.Model,
  Markdown4D.Benchmarks.Scenarios;

procedure TPerformanceBudgetTests.SetupFixture;
begin
  FHundredKilobyteDocument := TBenchmarkScenarios.GenerateDocument(HundredKilobyteLength);
  FFourHundredKilobyteDocument := TBenchmarkScenarios.GenerateDocument(FourHundredKilobyteLength);
end;

procedure TPerformanceBudgetTests.Append_HundredKilobyteDocumentInChunks_MedianStaysUnderBudget;
begin
  const Median = TBenchmarkScenarios.MeasureAppendChunkMedian(FHundredKilobyteDocument, TMarkdownDialect.Gfm, AppendChunkLength);

  const WithinBudget = (Median < AppendMedianBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Median Append latency of %.3f ms exceeds the %.1f ms budget', [Median, AppendMedianBudgetMilliseconds]));
end;

procedure TPerformanceBudgetTests.ReplaceRange_SmallEditInHundredKilobyteDocument_MedianStaysUnderBudget;
begin
  const Median = TBenchmarkScenarios.MeasureReplaceMedian(FHundredKilobyteDocument, TMarkdownDialect.Gfm, ReplaceSamplePositionCount);

  const WithinBudget = (Median < ReplaceMedianBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Median ReplaceRange latency of %.3f ms exceeds the %.1f ms budget', [Median, ReplaceMedianBudgetMilliseconds]));
end;

procedure TPerformanceBudgetTests.ReplaceRange_HundredKilobyteVersusFourHundredKilobyte_ScalingRatioStaysUnderBudget;
begin
  const SmallMedian = TBenchmarkScenarios.MeasureReplaceMedian(FHundredKilobyteDocument, TMarkdownDialect.Gfm, ReplaceSamplePositionCount);
  const LargeMedian = TBenchmarkScenarios.MeasureReplaceMedian(FFourHundredKilobyteDocument, TMarkdownDialect.Gfm, ReplaceSamplePositionCount);

  const Ratio = TBenchmarkScenarios.ScalingRatio(SmallMedian, LargeMedian);
  const WithinBudget = (Ratio < ReplaceScalingRatioBudget);
  Assert.IsTrue(WithinBudget, Format('ReplaceRange scaling ratio of %.3f (small median %.3f ms, large median %.3f ms) exceeds the %.1f budget', [Ratio, SmallMedian, LargeMedian, ReplaceScalingRatioBudget]));
end;

procedure TPerformanceBudgetTests.Parse_AlternatingEmphasisDelimiters_StaysUnderBudget;
begin
  const Source = TBenchmarkScenarios.BuildAlternatingEmphasis(EmphasisDelimiterCount);

  const ElapsedMilliseconds = TBenchmarkScenarios.MeasureFullParseMedian(Source, TMarkdownDialect.CommonMark, SingleRun);
  const WithinBudget = (ElapsedMilliseconds < EmphasisBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Parsing %d alternating emphasis delimiters took %.3f ms which exceeds the %.1f ms budget', [EmphasisDelimiterCount, ElapsedMilliseconds, EmphasisBudgetMilliseconds]));
end;

procedure TPerformanceBudgetTests.Parse_UnclosedEmphasisOpeners_StaysUnderBudget;
begin
  const Source = TBenchmarkScenarios.BuildUnclosedEmphasis(EmphasisDelimiterCount);

  const ElapsedMilliseconds = TBenchmarkScenarios.MeasureFullParseMedian(Source, TMarkdownDialect.CommonMark, SingleRun);
  const WithinBudget = (ElapsedMilliseconds < EmphasisBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Parsing %d unclosed emphasis openers took %.3f ms which exceeds the %.1f ms budget', [EmphasisDelimiterCount, ElapsedMilliseconds, EmphasisBudgetMilliseconds]));
end;

procedure TPerformanceBudgetTests.Parse_NestedListMarkers_StaysUnderBudget;
begin
  const Source = TBenchmarkScenarios.BuildNestedListMarkers(NestedListMarkerCount);

  const ElapsedMilliseconds = TBenchmarkScenarios.MeasureFullParseMedian(Source, TMarkdownDialect.CommonMark, SingleRun);
  const WithinBudget = (ElapsedMilliseconds < NestedListBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Parsing %d nested list markers took %.3f ms which exceeds the %.1f ms budget', [NestedListMarkerCount, ElapsedMilliseconds, NestedListBudgetMilliseconds]));
end;

// Guards the shape rather than the clock: doubling the markers on one line may
// double the work, not quadruple it.
procedure TPerformanceBudgetTests.Parse_NestedListMarkers_ScalingRatioStaysUnderBudget;
begin
  const SmallSource = TBenchmarkScenarios.BuildNestedListMarkers(NestedListMarkerCount);
  const LargeSource = TBenchmarkScenarios.BuildNestedListMarkers(NestedListMarkerScalingCount);

  const SmallMedian = TBenchmarkScenarios.MeasureFullParseMedian(SmallSource, TMarkdownDialect.CommonMark, SingleRun);
  const LargeMedian = TBenchmarkScenarios.MeasureFullParseMedian(LargeSource, TMarkdownDialect.CommonMark, SingleRun);

  const Ratio = TBenchmarkScenarios.ScalingRatio(SmallMedian, LargeMedian);
  const WithinBudget = (Ratio < NestedListScalingRatioBudget);
  Assert.IsTrue(WithinBudget, Format('Nested list marker scaling ratio of %.3f (%d markers %.3f ms, %d markers %.3f ms) exceeds the %.1f budget', [Ratio, NestedListMarkerCount, SmallMedian, NestedListMarkerScalingCount, LargeMedian, NestedListScalingRatioBudget]));
end;

procedure TPerformanceBudgetTests.Parse_AngleBracketRun_StaysUnderBudget;
begin
  const Source = TBenchmarkScenarios.BuildAngleBracketRun(AngleBracketCount);

  const ElapsedMilliseconds = TBenchmarkScenarios.MeasureFullParseMedian(Source, TMarkdownDialect.CommonMark, SingleRun);
  const WithinBudget = (ElapsedMilliseconds < AngleBracketBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Parsing %d angle brackets took %.3f ms which exceeds the %.1f ms budget', [AngleBracketCount, ElapsedMilliseconds, AngleBracketBudgetMilliseconds]));
end;

// Guards the shape rather than the clock: doubling the brackets in one
// paragraph may double the work, not quadruple it.
procedure TPerformanceBudgetTests.Parse_AngleBracketRun_ScalingRatioStaysUnderBudget;
begin
  const SmallSource = TBenchmarkScenarios.BuildAngleBracketRun(AngleBracketCount);
  const LargeSource = TBenchmarkScenarios.BuildAngleBracketRun(AngleBracketScalingCount);

  const SmallMedian = TBenchmarkScenarios.MeasureFullParseMedian(SmallSource, TMarkdownDialect.CommonMark, SingleRun);
  const LargeMedian = TBenchmarkScenarios.MeasureFullParseMedian(LargeSource, TMarkdownDialect.CommonMark, SingleRun);

  const Ratio = TBenchmarkScenarios.ScalingRatio(SmallMedian, LargeMedian);
  const WithinBudget = (Ratio < AngleBracketScalingRatioBudget);
  Assert.IsTrue(WithinBudget, Format('Angle bracket scaling ratio of %.3f (%d brackets %.3f ms, %d brackets %.3f ms) exceeds the %.1f budget', [Ratio, AngleBracketCount, SmallMedian, AngleBracketScalingCount, LargeMedian, AngleBracketScalingRatioBudget]));
end;

// The tests below each repeat one fragment whose handling reads on to the end
// of the paragraph when nothing bounds it. The budget is far above what one
// pass over the text takes and far below what a pass per fragment takes.
procedure TPerformanceBudgetTests.AssertParsesWithinBudget(const Source: string; const Dialect: TMarkdownDialect);
begin
  const ElapsedMilliseconds = TBenchmarkScenarios.MeasureFullParseMedian(Source, Dialect, SingleRun);

  const WithinBudget = (ElapsedMilliseconds < RepeatedFragmentBudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('Parsing %d characters took %.3f ms which exceeds the %.1f ms budget', [Length(Source), ElapsedMilliseconds, RepeatedFragmentBudgetMilliseconds]));
end;

procedure TPerformanceBudgetTests.Parse_UnclosedLinkDestinations_StaysUnderBudget;
begin
  const Source = DupeString('[](', RepeatedFragmentCount);

  AssertParsesWithinBudget(Source, TMarkdownDialect.CommonMark);
end;

procedure TPerformanceBudgetTests.Parse_UnclosedHtmlMarkup_StaysUnderBudget(const Fragment: string; const Count: Integer);
begin
  const Source = DupeString(Fragment, Count);

  AssertParsesWithinBudget(Source, TMarkdownDialect.CommonMark);
end;

procedure TPerformanceBudgetTests.Parse_OpenBracketsBeforeManyLinks_StaysUnderBudget;
begin
  const Source = DupeString('[', RepeatedShortFragmentCount) + DupeString('[]()', RepeatedFragmentCount);

  AssertParsesWithinBudget(Source, TMarkdownDialect.CommonMark);
end;

procedure TPerformanceBudgetTests.Parse_AutolinkBeforeManyClosingParentheses_StaysUnderBudget;
begin
  const Source = 'http://a.b' + DupeString(')', RepeatedShortFragmentCount);

  AssertParsesWithinBudget(Source, TMarkdownDialect.Gfm);
end;

procedure TPerformanceBudgetTests.Parse_UnderscoredDomainStarts_StaysUnderBudget;
begin
  const Source = DupeString('_www.', RepeatedFragmentCount);

  AssertParsesWithinBudget(Source, TMarkdownDialect.Gfm);
end;

procedure TPerformanceBudgetTests.Parse_MathOpenersWithoutCloser_StaysUnderBudget;
begin
  const Source = DupeString('$a ', RepeatedFragmentCount);

  AssertParsesWithinBudget(Source, TMarkdownDialect.Gfm);
end;

procedure TRenderingBudgetTests.SetupFixture;
begin
  RegisterNativeSvgRasterizer;
end;

class function TRenderingBudgetTests.LayoutMilliseconds(const Markdown: string): Double;
begin
  const Theme = TMarkdownTheme.CreateLight;
  try
    const Measurer: ITextMeasurer = TFakeTextMeasurer.Create;
    const Model = TMarkdownViewerModel.Create(Theme, Measurer);
    try
      Model.SetViewport(ViewportWidth, ViewportHeight);

      const Watch = TStopwatch.StartNew;
      Model.Text := Markdown;
      Result := Watch.Elapsed.TotalMilliseconds;
    finally
      Model.Free;
    end;
  finally
    Theme.Free;
  end;
end;

class function TRenderingBudgetTests.RasterizeMilliseconds(const Svg: string): Double;
begin
  const Data = TEncoding.UTF8.GetBytes(Svg);

  const Watch = TStopwatch.StartNew;
  var Raster: TMarkdownSvgRaster;
  Assert.IsTrue(TMarkdownSvgSupport.TryRasterize(Data, 0, 0, Raster), 'The drawing must rasterize');
  Result := Watch.Elapsed.TotalMilliseconds;
end;

class procedure TRenderingBudgetTests.AssertWithinBudget(const Milliseconds: Double; const Subject: string);
begin
  const WithinBudget = (Milliseconds < BudgetMilliseconds);
  Assert.IsTrue(WithinBudget, Format('%s took %.3f ms which exceeds the %.1f ms budget', [Subject, Milliseconds, BudgetMilliseconds]));
end;

class procedure TRenderingBudgetTests.AssertScalesInProportion(const SmallMilliseconds, LargeMilliseconds: Double;
  const Subject: string);
begin
  const Ratio = TBenchmarkScenarios.ScalingRatio(SmallMilliseconds, LargeMilliseconds);
  const WithinBudget = (Ratio < ScalingRatioBudget);
  Assert.IsTrue(WithinBudget, Format('%s: twice as many took %.3f ms against %.3f ms, a ratio of %.3f which exceeds the %.1f budget',
    [Subject, LargeMilliseconds, SmallMilliseconds, Ratio, ScalingRatioBudget]));
end;

class function TRenderingBudgetTests.StrokedPolyline(const PointTripleCount: Integer): string;
begin
  Result := Format(SvgOpening, [SmallDrawingSize, SmallDrawingSize]) + '<polyline fill="none" stroke="black" points="' +
    DupeString('1,1 9,1 9,9 ', PointTripleCount) + '"/>' + SvgClosing;
end;

procedure TRenderingBudgetTests.Rasterize_LongStrokedPolyline_ScalesInProportion;
begin
  const Small = RasterizeMilliseconds(StrokedPolyline(StrokedPointTripleCount));
  const Large = RasterizeMilliseconds(StrokedPolyline(2 * StrokedPointTripleCount));

  AssertScalesInProportion(Small, Large, 'A stroked polyline');
end;

procedure TRenderingBudgetTests.Rasterize_ManySubPathsOnTheSameRows_StaysUnderBudget;
begin
  const Svg = Format(SvgOpening, [SmallDrawingSize, SmallDrawingSize]) + '<path d="' + DupeString('M1 1L9 9L1 9Z', SubPathCount) +
    '"/>' + SvgClosing;

  AssertWithinBudget(RasterizeMilliseconds(Svg), Format('A path of %d sub-paths', [SubPathCount]));
end;

procedure TRenderingBudgetTests.Rasterize_ManySmallShapesInALargeDrawing_StaysUnderBudget;
begin
  const Svg = Format(SvgOpening, [LargeDrawingSize, LargeDrawingSize]) + DupeString('<rect width="1" height="1"/>', SmallShapeCount) +
    SvgClosing;

  AssertWithinBudget(RasterizeMilliseconds(Svg), Format('%d small shapes in a large drawing', [SmallShapeCount]));
end;

procedure TRenderingBudgetTests.HtmlSubset_ManySummariesLeftOpen_StaysUnderBudget;
begin
  const Html = '<details>' + DupeString('<summary><h1>', OpenSummaryCount);

  const Watch = TStopwatch.StartNew;
  TMarkdownHtmlSubset.ToMarkdown(Html);

  AssertWithinBudget(Watch.Elapsed.TotalMilliseconds, Format('%d summaries left open', [OpenSummaryCount]));
end;

procedure TRenderingBudgetTests.HtmlSubset_ManyClosingTagsThatCloseNothing_StaysUnderBudget;
begin
  const Html = DupeString('<b>', UnmatchedBlockTagCount) + DupeString('</i>', UnmatchedBlockTagCount);

  const Watch = TStopwatch.StartNew;
  TMarkdownHtmlSubset.ToMarkdown(Html);

  AssertWithinBudget(Watch.Elapsed.TotalMilliseconds, Format('%d closing tags that close nothing', [UnmatchedBlockTagCount]));
end;

class function TRenderingBudgetTests.UnmatchedInlineTags(const Count: Integer): string;
begin
  Result := 'a ' + DupeString('<b>', Count) + DupeString('</i>', Count);
end;

procedure TRenderingBudgetTests.Layout_ManyInlineClosingTagsThatCloseNothing_ScalesInProportion;
begin
  const Small = LayoutMilliseconds(UnmatchedInlineTags(UnmatchedInlineTagCount));
  const Large = LayoutMilliseconds(UnmatchedInlineTags(2 * UnmatchedInlineTagCount));

  AssertScalesInProportion(Small, Large, 'Closing tags that close nothing');
end;

procedure TRenderingBudgetTests.Layout_ManyQuotesLeftOpen_ScalesInProportion;
begin
  const Small = LayoutMilliseconds(DupeString('<q>a', OpenQuoteCount));
  const Large = LayoutMilliseconds(DupeString('<q>a', 2 * OpenQuoteCount));

  AssertScalesInProportion(Small, Large, 'Quotes left open');
end;

procedure TRenderingBudgetTests.Layout_ManyAlignedLines_StaysUnderBudget;
begin
  const Markdown = '<p align="center">' + DupeString('a<br>', AlignedLineCount) + '</p>';

  AssertWithinBudget(LayoutMilliseconds(Markdown), Format('%d centred lines', [AlignedLineCount]));
end;

procedure TRenderingBudgetTests.Layout_ManyGroupsLeftOpenInAnArrayPreamble_StaysUnderBudget;
begin
  const Markdown = '$$\begin{array}{' + DupeString('p{', ArrayPreambleGroupCount) + '}x\end{array}$$';

  AssertWithinBudget(LayoutMilliseconds(Markdown), Format('An array preamble with %d groups left open', [ArrayPreambleGroupCount]));
end;

procedure TRenderingBudgetTests.FrontMatterTable_LongList_StaysUnderBudget;
begin
  const Pipeline = TMarkdownPipeline.Create.UseGfm.Use(TFrontMatterExtension.Create).FrontMatterTable.Build;
  const Markdown = '---'#10'tags:'#10 + DupeString('  - a'#10, FrontMatterItemCount) + '---'#10'Body';

  const Watch = TStopwatch.StartNew;
  Pipeline.ToHtml(Markdown);

  AssertWithinBudget(Watch.Elapsed.TotalMilliseconds, Format('A front matter list of %d items', [FrontMatterItemCount]));
end;

end.

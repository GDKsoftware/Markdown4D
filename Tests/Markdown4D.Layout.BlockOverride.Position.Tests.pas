unit Markdown4D.Layout.BlockOverride.Position.Tests;

{$SCOPEDENUMS ON}

interface

uses
  DUnitX.TestFramework,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Theme;

type
  TBlockContainer = (TopLevel, ListItem, BlockQuote);

  // A block override draws from x = 0 to its context's width, and that span
  // is the text column the block sits in: the same left edge as the text
  // around it, inside the indent of a list item or a block quote.
  [TestFixture]
  TBlockOverridePositionTests = class
  private
    const
      PageWidth = 600.0;
      LeadText = 'Lead';
      NestedText = 'inside';
      ChartFence = '```chart' + #10 +
        '{"type":"chart","data":{"type":"bar","data":{"labels":["A","B","C"],' +
        '"datasets":[{"label":"S1","data":[1,2,3]}]}}}' + #10 + '```';
      ClassDiagramFence = '```mermaid' + #10 + 'classDiagram' + #10 +
        '  Vehicle <|-- ElectricCar1' + #10 + '  Vehicle <|-- ElectricCar2' + #10 +
        '  Vehicle <|-- ElectricCar3' + #10 + '  Vehicle <|-- ElectricCar4' + #10 +
        '  Vehicle <|-- ElectricCar5' + #10 + '  Vehicle <|-- ElectricCar6' + #10 + '```';
      WideFlowchartFence = '```mermaid' + #10 + 'flowchart TD' + #10 +
        '  A[Start] --> B1[Child 1]' + #10 + '  A --> B2[Child 2]' + #10 + '  A --> B3[Child 3]' + #10 +
        '  A --> B4[Child 4]' + #10 + '  A --> B5[Child 5]' + #10 + '  A --> B6[Child 6]' + #10 +
        '  A --> B7[Child 7]' + #10 + '  A --> B8[Child 8]' + #10 + '```';
      FullSizeLabelFont = 13.0;
      Tolerance = 0.5;
    var
      FTheme: TMarkdownTheme;
      FMeasurer: ITextMeasurer;
    function LayoutInContainer(const Fence: string; const Container: TBlockContainer): IMarkdownDisplayList;
    function ContentRight: Single;
    class function InContainer(const Fence: string; const Container: TBlockContainer): string; static;
    class function PrefixLines(const Text, Prefix: string): string; static;
    class function RunShowing(const DisplayList: IMarkdownDisplayList; const Text: string): IDisplayTextRun; static;
    class function TextColumnLeft(const DisplayList: IMarkdownDisplayList): Single; static;
    class function BlockExtent(const DisplayList: IMarkdownDisplayList): TLayoutRectF; static;
    class function LabelFontSize(const DisplayList: IMarkdownDisplayList): Single; static;
    procedure AssertInsideTextColumn(const DisplayList: IMarkdownDisplayList);

  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    [TestCase('TopLevel', 'TopLevel')]
    [TestCase('ListItem', 'ListItem')]
    [TestCase('BlockQuote', 'BlockQuote')]
    procedure CustomOverride_InContainer_FillsTheTextColumn(const Container: TBlockContainer);

    [Test]
    [TestCase('TopLevel', 'TopLevel')]
    [TestCase('ListItem', 'ListItem')]
    [TestCase('BlockQuote', 'BlockQuote')]
    procedure CustomOverride_NestedText_HitTestsWhereItIsDrawn(const Container: TBlockContainer);

    [Test]
    [TestCase('TopLevel', 'TopLevel')]
    [TestCase('ListItem', 'ListItem')]
    [TestCase('BlockQuote', 'BlockQuote')]
    procedure ChartOverride_InContainer_StaysInsideTheTextColumn(const Container: TBlockContainer);

    [Test]
    [TestCase('TopLevel', 'TopLevel')]
    [TestCase('ListItem', 'ListItem')]
    [TestCase('BlockQuote', 'BlockQuote')]
    procedure MermaidOverride_InContainer_StaysInsideTheTextColumn(const Container: TBlockContainer);

    [Test]
    [TestCase('TopLevel', 'TopLevel')]
    [TestCase('ListItem', 'ListItem')]
    [TestCase('BlockQuote', 'BlockQuote')]
    procedure WideFlowchart_InContainer_ScalesToTheTextColumn(const Container: TBlockContainer);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Layout.Engine,
  Markdown4D.Layout.BlockOverride,
  Markdown4D.Layout.HitTest,
  Markdown4D.Layout.FakeMeasurer,
  Markdown4D.Extensions.Chart,
  Markdown4D.Extensions.Chart.BlockOverride,
  Markdown4D.Extensions.Mermaid,
  Markdown4D.Extensions.Mermaid.BlockOverride,
  Markdown4D.Tests.BoxOverride;

procedure TBlockOverridePositionTests.Setup;
begin
  FTheme := TMarkdownTheme.CreateLight;
  FMeasurer := TFakeTextMeasurer.Create;

  TMarkdownLayoutEngine.RegisterBlockOverride(TBoxBlockOverride.Create, TBoxBlockOverride.Priority);
  TMarkdownLayoutEngine.RegisterBlockOverride(TChartBlockOverride.Create, TChartBlockOverride.OverridePriority);
  TMarkdownLayoutEngine.RegisterBlockOverride(TMermaidBlockOverride.Create, TMermaidBlockOverride.OverridePriority);
  TLayoutDocumentProcessorRegistry.Register(TChartExtension.ExtensionName, TChartExtension.CreateDocumentProcessor);
  TLayoutDocumentProcessorRegistry.Register(TMermaidExtension.ExtensionName, TMermaidExtension.CreateDocumentProcessor);
end;

procedure TBlockOverridePositionTests.TearDown;
begin
  TMarkdownLayoutEngine.ClearBlockOverrides;
  FMeasurer := nil;
  FTheme.Free;
end;

function TBlockOverridePositionTests.LayoutInContainer(const Fence: string;
  const Container: TBlockContainer): IMarkdownDisplayList;
begin
  const Document = TMarkdown.Parse(InContainer(Fence, Container), TMarkdownDialect.Gfm);
  TLayoutDocumentProcessorRegistry.Process(Document);

  Result := TMarkdownLayoutEngine.LayoutDocument(Document, PageWidth, FTheme, FMeasurer);
end;

function TBlockOverridePositionTests.ContentRight: Single;
begin
  Result := PageWidth - FTheme.ContentPadding;
end;

// The paragraph above the block shows where the text column of the container
// starts.
class function TBlockOverridePositionTests.InContainer(const Fence: string; const Container: TBlockContainer): string;
begin
  const Body = Format('%s'#10#10'%s', [LeadText, Fence]);

  case Container of
    TBlockContainer.TopLevel   : Result := Body;
    TBlockContainer.ListItem   : Result := Format('- %s', [PrefixLines(Body, '  ').TrimLeft]);
    TBlockContainer.BlockQuote : Result := PrefixLines(Body, '> ');
  else
    raise ENotSupportedException.CreateFmt('Unsupported block container: %d', [Ord(Container)]);
  end;
end;

class function TBlockOverridePositionTests.PrefixLines(const Text, Prefix: string): string;
begin
  const Lines = Text.Split([#10]);

  var Prefixed: TArray<string> := nil;
  for var Line in Lines do
  begin
    Prefixed := Prefixed + [Format('%s%s', [Prefix, Line])];
  end;

  Result := string.Join(#10, Prefixed);
end;

class function TBlockOverridePositionTests.RunShowing(const DisplayList: IMarkdownDisplayList;
  const Text: string): IDisplayTextRun;
begin
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsShowing = (Supports(DisplayList.Items[Index], IDisplayTextRun, Run) and (Run.Text = Text));
    if IsShowing then
    begin
      Result := Run;
      Exit;
    end;
  end;

  raise EAssertionFailed.CreateFmt('No run shows "%s"', [Text]);
end;

class function TBlockOverridePositionTests.TextColumnLeft(const DisplayList: IMarkdownDisplayList): Single;
begin
  Result := RunShowing(DisplayList, LeadText).Bounds.Left;
end;

// What the override drew itself carries the fenced code block as its node;
// the paragraph, the list marker and the quote bar carry nodes of their own.
class function TBlockOverridePositionTests.BlockExtent(const DisplayList: IMarkdownDisplayList): TLayoutRectF;
begin
  var Left := MaxSingle;
  var Right := -MaxSingle;

  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    const Item = DisplayList.Items[Index];
    var Code: IMarkdownCodeBlock;
    if not Supports(Item.Node, IMarkdownCodeBlock, Code) then
      Continue;

    Left := Min(Left, Item.Bounds.Left);
    Right := Max(Right, Item.Bounds.Right);
  end;

  Assert.IsTrue(Left <= Right, 'The override must draw the block');
  Result := TLayoutRectF.Create(Left, 0, Right, 0);
end;

class function TBlockOverridePositionTests.LabelFontSize(const DisplayList: IMarkdownDisplayList): Single;
begin
  Result := RunShowing(DisplayList, 'Start').Font.Size;
end;

procedure TBlockOverridePositionTests.AssertInsideTextColumn(const DisplayList: IMarkdownDisplayList);
begin
  const ColumnLeft = TextColumnLeft(DisplayList);
  const Extent = BlockExtent(DisplayList);

  Assert.IsTrue(Extent.Left >= ColumnLeft - Tolerance,
    Format('The block starts at %.1f, left of the text column at %.1f', [Extent.Left, ColumnLeft]));
  Assert.IsTrue(Extent.Right <= ContentRight + Tolerance,
    Format('The block ends at %.1f, right of the text column end at %.1f', [Extent.Right, ContentRight]));
end;

procedure TBlockOverridePositionTests.CustomOverride_InContainer_FillsTheTextColumn(const Container: TBlockContainer);
begin
  const DisplayList = LayoutInContainer(TBoxBlockOverride.Markdown(NestedText), Container);

  const ColumnLeft = TextColumnLeft(DisplayList);
  const Extent = BlockExtent(DisplayList);

  Assert.AreEqual(ColumnLeft, Extent.Left, Tolerance, 'x = 0 of the override is the left edge of the text column');
  Assert.AreEqual(ContentRight, Extent.Right, Tolerance, 'the width of the context reaches the end of the column');
  const NestedTextLeft = ColumnLeft + TBoxBlockOverride.NestedLeft + FTheme.ContentPadding;
  Assert.AreEqual(NestedTextLeft, RunShowing(DisplayList, NestedText).Bounds.Left, Tolerance,
    'nested markdown, its own padding included, moves with the block');
end;

procedure TBlockOverridePositionTests.CustomOverride_NestedText_HitTestsWhereItIsDrawn(
  const Container: TBlockContainer);
begin
  const DisplayList = LayoutInContainer(TBoxBlockOverride.Markdown(NestedText), Container);
  const Bounds = RunShowing(DisplayList, NestedText).Bounds;
  const Center = TLayoutPointF.Create((Bounds.Left + Bounds.Right) / 2, (Bounds.Top + Bounds.Bottom) / 2);

  var Hit: TMarkdownTextHit;
  const IsHit = TMarkdownHitTester.TryFindTextPosition(DisplayList, Center, FMeasurer, Hit);

  Assert.IsTrue(IsHit, 'The pointer finds the nested text where it is drawn');
  Assert.AreEqual(NestedText, Hit.Run.Text);
end;

procedure TBlockOverridePositionTests.ChartOverride_InContainer_StaysInsideTheTextColumn(
  const Container: TBlockContainer);
begin
  AssertInsideTextColumn(LayoutInContainer(ChartFence, Container));
end;

procedure TBlockOverridePositionTests.MermaidOverride_InContainer_StaysInsideTheTextColumn(
  const Container: TBlockContainer);
begin
  AssertInsideTextColumn(LayoutInContainer(ClassDiagramFence, Container));
end;

procedure TBlockOverridePositionTests.WideFlowchart_InContainer_ScalesToTheTextColumn(
  const Container: TBlockContainer);
begin
  const DisplayList = LayoutInContainer(WideFlowchartFence, Container);

  const ColumnLeft = TextColumnLeft(DisplayList);
  const Extent = BlockExtent(DisplayList);

  Assert.IsTrue(LabelFontSize(DisplayList) < FullSizeLabelFont, 'The flowchart is drawn smaller to fit');
  Assert.AreEqual(ColumnLeft, Extent.Left, Tolerance, 'A flowchart as wide as the column starts at the column');
  Assert.AreEqual(ContentRight, Extent.Right, Tolerance, 'and ends where the column ends');
end;

end.

unit Markdown4D.Layout.Engine;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Ast.Interfaces,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList,
  Markdown4D.Layout.BlockOverride,
  Markdown4D.Theme;

type
  TLayoutBlockRange = record
    FirstBlockIndex: Integer;
    OldBlockCount: Integer;
    NewBlockCount: Integer;
    class function Create(const FirstBlockIndex, OldBlockCount, NewBlockCount: Integer): TLayoutBlockRange; static;
  end;

  TMarkdownLayoutEngine = class
  private
    class procedure ValidateLayoutArguments(const Document: IMarkdownDocument; const AvailableWidth: Single;
      const Theme: TMarkdownTheme; const Measurer: ITextMeasurer);
    class procedure ValidateChangedRange(const ChangedRange: TLayoutBlockRange; const PreviousBlockCount: Integer);
    class function RangeWithMovedHosts(const Document: IMarkdownDocument;
      const ChangedRange: TLayoutBlockRange): TLayoutBlockRange;

  public
    // Disclosures says which <details> sections are open; without it each
    // section shows as its tag asks, closed unless it carries `open`.
    class function LayoutDocument(const Document: IMarkdownDocument; const AvailableWidth: Single;
      const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
      const ImageSizes: IMarkdownImageSizeProvider = nil;
      const ExtensionErrors: IMarkdownExtensionErrorSink = nil;
      const Disclosures: IMarkdownDisclosureState = nil;
      const ExtensionData: IMarkdownExtensionData = nil): IMarkdownDisplayList;
    // A block outside ChangedRange is reused as the previous layout left it,
    // so a section opened or closed since then needs its blocks in the range.
    // Its display items point at the nodes it was laid out from, so outside
    // the range Document holds the nodes of the previous document, as
    // TMarkdownChangedBlocks.TryReuse arranges. A block among those that lays
    // out a document of its own is laid out again when the change made it
    // another block of its kind, as its sections then have other keys.
    class function UpdateLayout(const Previous: IMarkdownDisplayList; const Document: IMarkdownDocument;
      const ChangedRange: TLayoutBlockRange; const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
      const ImageSizes: IMarkdownImageSizeProvider = nil;
      const ExtensionErrors: IMarkdownExtensionErrorSink = nil;
      const Disclosures: IMarkdownDisclosureState = nil;
      const ExtensionData: IMarkdownExtensionData = nil): IMarkdownDisplayList;
    class procedure RegisterBlockOverride(const Handler: ILayoutBlockOverride; const Priority: Integer);
    class procedure ClearBlockOverrides;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.Math,
  System.Generics.Collections,
  Markdown4D.Defines,
  Markdown4D.Parser.Inlines,
  Markdown4D.Highlighter.Interfaces,
  Markdown4D.Extensions.Alerts,
  Markdown4D.Extensions.Toc,
  Markdown4D,
  Markdown4D.Ast,
  Markdown4D.Html.Subset,
  Markdown4D.Layout.HtmlAlignment,
  Markdown4D.Layout.Disclosure,
  Markdown4D.Layout.NestedScope,
  Markdown4D.Layout.AlertIcons,
  Markdown4D.Layout.FrontMatter,
  Markdown4D.FrontMatter,
  Markdown4D.Layout.ExtensionCanvas,
  Markdown4D.Layout.InlineHtml,
  Markdown4D.Layout.Primitives,
  Markdown4D.Math.Layout;

const
  HtmlSubsetCacheKey = 'markdown4d.html.subset';
  SectionSummaryCacheKey = 'markdown4d.html.subset.summary';
  SectionContentCacheKey = 'markdown4d.html.subset.content';
  InlineMathMarker = '$';
  DisplayMathMarker = '$$';

type
  TMarkdownFontStyleHelper = record helper for TMarkdownFontStyle
    function Equals(const Other: TMarkdownFontStyle): Boolean;
  end;

  TInlineAtomKind = (WordToken, SpaceToken, HardBreakToken, ImageToken, MathToken);

  TInlineAtom = record
    Kind: TInlineAtomKind;
    Text: string;
    Font: TMarkdownFontStyle;
    Color: TLayoutColor;
    Node: IMarkdownNode;
    SourceNode: IMarkdownNode;
    StartOffset: Integer;
    Width: Single;
    Height: Single;
    // A formula sits on the baseline with its own ascent and descent, so a
    // tall fraction pushes the lines around it apart.
    Ascent: Single;
    Descent: Single;
    Formula: IMathLayout;
    Source: string;
    AltText: string;
    CodeSpan: Boolean;
    // How far a superscript (up) or subscript (down) sits from the baseline.
    BaselineShift: Single;
    // The colour behind marked text; zero for none.
    Highlight: TLayoutColor;
  end;

  TInlineStyle = record
    Font: TMarkdownFontStyle;
    Color: TLayoutColor;
    Attribution: IMarkdownNode;
    CodeSpan: Boolean;
    BaselineShift: Single;
    Highlight: TLayoutColor;
  end;

  // A tag inside a paragraph that styles the siblings after it, with the style
  // to go back to at its closing tag.
  TInlineHtmlOpening = record
    Name: string;
    Effect: TInlineHtmlEffect;
    FrameDepth: Integer;
    Saved: TInlineStyle;
    function IsQuote: Boolean;
  end;

  TInlineFrame = record
    Node: IMarkdownNode;
    ChildIndex: Integer;
    Style: TInlineStyle;
  end;

  // Sets the join a text run copies with, on runs already in a display list.
  TTextRunJoins = class
  public
    class function Stronger(const First, Second: TDisplayTextJoin): TDisplayTextJoin; static;
    class function FirstRunIndex(const Items: TList<IDisplayItem>; const FromIndex: Integer): Integer; static;
    class procedure JoinRunAt(const Items: TList<IDisplayItem>; const Index: Integer; const Join: TDisplayTextJoin;
      const IndentLevel: Integer); static;
    class procedure JoinFirstRun(const Items: TList<IDisplayItem>; const FromIndex: Integer;
      const Join: TDisplayTextJoin); static;
  end;

  TInlineWrapper = class
  private
    const
      FitEpsilon = 0.01;
      CodeSpanChipPadding = 3.0;
    var
      FMeasurer: ITextMeasurer;
      FItems: TList<IDisplayItem>;
      FLeft: Single;
      FStartTop: Single;
      FLineTop: Single;
      FAvailableWidth: Single;
      FBaseFont: TMarkdownFontStyle;
      FCodeSpanBackground: TLayoutColor;
      FCommitted: TList<TInlineAtom>;
      FPending: TList<TInlineAtom>;
      FLineWidth: Single;
      FPendingWidth: Single;
      FLineBaseline: Single;
      FCursor: Single;
      FGroupOpen: Boolean;
      FGroupText: string;
      FGroupWidth: Single;
      FGroupFont: TMarkdownFontStyle;
      FGroupColor: TLayoutColor;
      FGroupNode: IMarkdownNode;
      FGroupSourceNode: IMarkdownNode;
      FGroupStartOffset: Integer;
      FGroupCodeSpan: Boolean;
      FGroupBaselineShift: Single;
      FGroupHighlight: TLayoutColor;
      FLineJoin: TDisplayTextJoin;
    procedure AddWordLike(const Atom: TInlineAtom);
    procedure ForceBreakWord(const Atom: TInlineAtom);
    function MaxCharsFitting(const Text: string; const Font: TMarkdownFontStyle): Integer;
    procedure CommitPending;
    procedure CommitAtom(const Atom: TInlineAtom);
    procedure FlushLine(const NextLineJoin: TDisplayTextJoin);
    function WrapJoin: TDisplayTextJoin;
    function LineAdvance: Single;
    function LineBaseline: Single;
    procedure EmitLineItems;
    procedure EmitLineAtom(const Atom: TInlineAtom);
    procedure OpenGroup(const Atom: TInlineAtom);
    procedure AppendToGroup(const Atom: TInlineAtom);
    procedure CloseGroup;
    procedure EmitCodeSpanChip(const RunBounds: TLayoutRectF);
    function SameRunStyle(const Atom: TInlineAtom): Boolean;
    procedure EmitImageItem(const Atom: TInlineAtom);
    procedure EmitMathItem(const Atom: TInlineAtom);
    procedure EmitMathSource(const Atom: TInlineAtom);
    procedure JoinMathGlyphs(const FirstItem: Integer);
    function TakeLineJoin(const Run: IDisplayTextRun): IDisplayTextRun;
    procedure MeasureLine(out MaxAscent, MaxDescent, MaxImageHeight: Single);

  public
    constructor Create(const Measurer: ITextMeasurer; const Items: TList<IDisplayItem>;
      const Left, Top, AvailableWidth: Single; const BaseFont: TMarkdownFontStyle;
      const CodeSpanBackground: TLayoutColor);
    destructor Destroy; override;
    procedure AddAtom(const Atom: TInlineAtom);
    function Finish: Single;
  end;

  // What a layout lays its blocks out with, handed on to the block overrides
  // and to the documents they lay out.
  TLayoutEnvironment = record
    Theme: TMarkdownTheme;
    Measurer: ITextMeasurer;
    ImageSizes: IMarkdownImageSizeProvider;
    ExtensionErrors: IMarkdownExtensionErrorSink;
    Disclosures: IMarkdownDisclosureState;
    ExtensionData: IMarkdownExtensionData;
    // The scopes of the documents the blocks of the layout lay out; owned by
    // whoever starts the layout.
    NestedScopes: TMarkdownNestedScopes;
    class function Create(const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
      const ImageSizes: IMarkdownImageSizeProvider; const ExtensionErrors: IMarkdownExtensionErrorSink;
      const Disclosures: IMarkdownDisclosureState; const ExtensionData: IMarkdownExtensionData;
      const NestedScopes: TMarkdownNestedScopes): TLayoutEnvironment; static;
  end;

  // Valid only while the override's LayoutBlock runs: it adds to the items of
  // the layout and uses its nested scopes, which live as long as that layout.
  TLayoutBlockContext = class(TInterfacedObject, ILayoutBlockContext)
  private
    FEnvironment: TLayoutEnvironment;
    FWidth: Single;
    FItems: TList<IDisplayItem>;
    FNode: IMarkdownNode;
    FCanvas: IExtensionCanvas;
    FNestedCount: Integer;
    function GetMeasurer: ITextMeasurer;
    function GetTheme: TMarkdownTheme;
    function GetWidth: Single;
    function GetCanvas: IExtensionCanvas;
    function GetImageSizes: IMarkdownImageSizeProvider;
    function GetExtensionData: IMarkdownExtensionData;

  public
    constructor Create(const Environment: TLayoutEnvironment; const Width: Single; const Items: TList<IDisplayItem>;
      const Node: IMarkdownNode);
    function LayoutNested(const Document: IMarkdownDocument; const Width: Single): IMarkdownDisplayList;
    procedure AppendNested(const DisplayList: IMarkdownDisplayList; const Left, Top: Single);
  end;

  TLayoutCommandKind = (Block, Gap, QuoteBar, ListItem, AlertTitle, Disclosure, Alignment);

  // Where the next block of a list item starts its copied line: on a line of
  // its own, after the item's marker, or in place of a marker the item lacks.
  TItemLineStart = (OwnLine, AfterMarker, WithoutMarker);

  TLayoutCommand = record
    Kind: TLayoutCommandKind;
    Node: IMarkdownNode;
    X: Single;
    // A block's text colour, a quote bar's colour or an alert title's colour.
    Color: TLayoutColor;
    AlertKind: TMarkdownAlertKind;
    GapAmount: Single;
    InsertIndex: Integer;
    StartY: Single;
    MarkerText: string;
    Tight: Boolean;
    // How deep a list item sits; whether a block or a list is the content of
    // a tight list item, which copies without blank lines; and whether an item
    // is the first of its list.
    ListDepth: Integer;
    InTightItem: Boolean;
    FirstOfList: Boolean;
    // For a disclosure command: whether its <details> section is open, and the
    // height of the summary's first line, which the triangle is centred on.
    DisclosureOpen: Boolean;
    SummaryLineHeight: Single;
    // For an alignment command: the first item it moves, and where to.
    FirstItem: Integer;
    LineAlignment: TMarkdownHtmlAlignment;
  end;

  TInlineAtomCollector = class
  private
    const
      ScriptScale = 0.75;
      SmallScale = 0.85;
      SuperscriptRise = 0.4;
      SubscriptDrop = 0.25;
      // The marks a browser puts around <q> in English: double quotes, and
      // single quotes for a quote inside a quote and deeper.
      OpeningQuotationMarks: array[0..1] of string = (#$201C, #$2018);
      ClosingQuotationMarks: array[0..1] of string = (#$201D, #$2019);
    var
      FMeasurer: ITextMeasurer;
      FTheme: TMarkdownTheme;
      FImageSizes: IMarkdownImageSizeProvider;
      FContentRight: Single;
      FHtmlOpenings: TList<TInlineHtmlOpening>;
      FOpenQuoteCount: Integer;
      // How many openings each name has at each frame depth, so a closing
      // tag that closes nothing is known without a search.
      FHtmlOpeningCounts: TDictionary<string, Integer>;
    class function OpeningKey(const Name: string; const FrameDepth: Integer): string; static;
    procedure PushHtmlOpening(const Opening: TInlineHtmlOpening);
    procedure RemoveHtmlOpening(const Index: Integer);
    procedure ClearHtmlOpenings;
    procedure HandleInlineHtml(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
      const Child: IMarkdownNode);
    procedure AppendOpeningQuotationMark(const Atoms: TList<TInlineAtom>; const Style: TInlineStyle;
      const Child: IMarkdownNode);
    function QuoteDepth: Integer;
    procedure OpenHtmlStyle(const Frames: TList<TInlineFrame>; const Tag: TInlineHtmlTag);
    procedure CloseHtmlStyle(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
      const Child: IMarkdownNode; const Name: string);
    procedure CloseHtmlOpeningsDeeperThan(const Atoms: TList<TInlineAtom>; const FrameDepth: Integer);
    procedure CloseHtmlOpeningsFrom(const Atoms: TList<TInlineAtom>; const Index: Integer);
    procedure AppendImpliedClosingQuotationMark(const Atoms: TList<TInlineAtom>; const Style: TInlineStyle);
    procedure AppendClosingQuotationMark(const Atoms: TList<TInlineAtom>; const Style: TInlineStyle;
      const Source: IMarkdownNode; const SourceOffset: Integer);
    function StyledBy(const Tag: TInlineHtmlTag; const Style: TInlineStyle): TInlineStyle;
    procedure HandleInlineChild(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
      const Child: IMarkdownNode; const Style: TInlineStyle);
    procedure AppendTextAtoms(const Atoms: TList<TInlineAtom>; const Text: string; const Style: TInlineStyle;
      const Leaf: IMarkdownNode; const LeafOffset: Integer = 0);
    procedure AppendCodeSpanAtoms(const Atoms: TList<TInlineAtom>; const Child: IMarkdownNode;
      const Style: TInlineStyle);
    procedure AppendHardBreakAtom(const Atoms: TList<TInlineAtom>);
    procedure AppendImageAtom(const Atoms: TList<TInlineAtom>; const Child: IMarkdownNode;
      const Style: TInlineStyle);
    procedure AppendMathAtom(const Atoms: TList<TInlineAtom>; const Child: IMarkdownNode;
      const Style: TInlineStyle);
    procedure HandleCustomInline(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
      const Child: IMarkdownNode; const Style: TInlineStyle);
    class procedure PushStyledFrame(const Frames: TList<TInlineFrame>; const Node: IMarkdownNode;
      const Style: TInlineStyle);
    class function CollectPlainText(const Node: IMarkdownNode): string;

  public
    constructor Create(const Measurer: ITextMeasurer; const Theme: TMarkdownTheme;
      const ImageSizes: IMarkdownImageSizeProvider; const ContentRight: Single);
    destructor Destroy; override;
    function Collect(const Container: IMarkdownNode; const BaseFont: TMarkdownFontStyle;
      const BaseColor: TLayoutColor): TList<TInlineAtom>;
  end;

  // Moves every line of a stretch of laid-out items to the right edge or to the
  // middle, as a table column or an HTML block with align asks. A line is
  // what overlaps an item vertically, so a raised superscript stays on it.
  TLayoutLineAlignment = class
  private
    const
      LineEpsilon = 0.01;
    type
      // The bounds of the items to align, with for every item the lowest
      // bottom up to it and the highest top from it on, so that a search for
      // the items on one line stops where no further item can reach that line.
      TLineBounds = record
        Bounds: TArray<TLayoutRectF>;
        LowestBottomUpTo: TArray<Single>;
        HighestTopFrom: TArray<Single>;
        class function Create(const Items: TList<IDisplayItem>; const FirstIndex, LastIndex: Integer): TLineBounds; static;
        function IsOnLineOf(const Index: Integer; const Reference: TLayoutRectF): Boolean;
        function MaxRightOnLine(const Index: Integer): Single;
      end;

  public
    class procedure AlignLines(const Items: TList<IDisplayItem>; const FirstIndex, LastIndex: Integer;
                               const RightEdge: Single; const IsCentered: Boolean); static;
  end;

  TTableLayout = class
  private
    const
      GridThickness = 1.0;
    var
      FTheme: TMarkdownTheme;
      FMeasurer: ITextMeasurer;
      FItems: TList<IDisplayItem>;
      FCollector: TInlineAtomCollector;
      FCurrentY: Single;
    function MeasureTableCells(const Command: TLayoutCommand; const ColumnCount: Integer;
      const Cells: TObjectList<TList<TInlineAtom>>): TArray<Single>;
    function ComputeColumnWidths(const NaturalWidths: TArray<Single>;
      const AvailableWidth: Single): TArray<Single>;
    procedure PlaceTableRows(const Command: TLayoutCommand; const ColumnCount: Integer;
      const Cells: TObjectList<TList<TInlineAtom>>; const ColumnWidths: TArray<Single>);
    procedure PlaceTableRow(const Command: TLayoutCommand; const RowIndex, ColumnCount: Integer;
      const Cells: TObjectList<TList<TInlineAtom>>; const ColumnWidths: TArray<Single>; const TableWidth: Single);
    procedure EmitTableGrid(const Node: IMarkdownNode; const Left, Top: Single;
      const RowBottoms, ColumnWidths: TArray<Single>; const TableWidth: Single);
    procedure EmitGridLine(const Node: IMarkdownNode; const StartPoint, EndPoint: TLayoutPointF);
    procedure JoinTableCell(const CellItemIndex, RowIndex, ColumnIndex: Integer);
    function PlaceTableCell(const Row: IMarkdownNode; const ColumnIndex: Integer; const Atoms: TList<TInlineAtom>;
      const CellLeft, RowTop, ColumnWidth: Single; const RowFont: TMarkdownFontStyle): Single;
    procedure AlignCellItems(const FirstIndex, LastIndex: Integer; const Alignment: TMarkdownTableColumnAlignment;
      const ContentRightEdge: Single);
    function TableRowFont(const Row: IMarkdownNode): TMarkdownFontStyle;
    class function NaturalWidthOf(const Atoms: TList<TInlineAtom>): Single;

  public
    constructor Create(const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
      const Items: TList<IDisplayItem>; const Collector: TInlineAtomCollector);
    function Layout(const Command: TLayoutCommand; const StartY, AvailableWidth: Single): Single;
  end;

  TLayoutWorker = class
  private
    const
      BulletMarkerText = #$2022;
      OrderedMarkerFormat = '%d.';
      UnhandledCommandKindMessage = 'Unhandled layout command kind: %d';
      UnhandledItemLineStartMessage = 'Unhandled list item line start: %d';
      ShiftEpsilon = 0.0001;
      AlertIconScale = 0.75;
      AlertIconGapScale = 0.5;
      // The disclosure triangle in front of a summary, and how far the summary
      // text moves right to make room for it, as fractions of the body text size.
      DisclosureMarkerScale = 0.55;
      DisclosureIndentScale = 1.2;
    var
      FEnvironment: TLayoutEnvironment;
      FWidth: Single;
      FItems: TList<IDisplayItem>;
      FCommands: TList<TLayoutCommand>;
      FCollector: TInlineAtomCollector;
      FCurrentY: Single;
      FPendingJoin: TDisplayTextJoin;
      FItemLineStart: TItemLineStart;
    function LayoutBlock(const Node: IMarkdownNode; const Top: Single): Single;
    function SpacingAboveOf(const Node: IMarkdownNode): Single;
    function SpacingBelowOf(const Node: IMarkdownNode): Single;
    function GapBetween(const PreviousBelow, NextAbove: Single): Single;
    procedure ProcessCommand(const Command: TLayoutCommand);
    procedure JoinCommandRuns(const Command: TLayoutCommand; const FirstItemIndex: Integer);
    procedure JoinBlockRuns(const Command: TLayoutCommand; const FirstItemIndex: Integer);
    procedure JoinListItemRuns(const Command: TLayoutCommand; const FirstItemIndex: Integer);
    procedure JoinLeafRuns(const ListDepth, FirstItemIndex: Integer; const Leading, Trailing: TDisplayTextJoin);
    procedure ProcessBlock(const Command: TLayoutCommand);
    function TryApplyBlockOverride(const Command: TLayoutCommand; const Handler: ILayoutBlockOverride): Boolean;
    procedure ShiftItemsFrom(const FirstItemIndex: Integer; const DeltaX: Single);
    procedure DropItemsFrom(const FirstItemIndex: Integer);
    procedure ProcessListItem(const Command: TLayoutCommand);
    procedure EmitListMarker(const Command: TLayoutCommand);
    procedure EmitTaskCheckbox(const Command: TLayoutCommand; const Marker: IMarkdownCustomInline);
    procedure PushBlockQuote(const Command: TLayoutCommand);
    procedure PushAlert(const Command: TLayoutCommand; const Kind: TMarkdownAlertKind);
    procedure PushQuoteBar(const Command: TLayoutCommand; const BarColor: TLayoutColor);
    procedure EmitQuoteBar(const Command: TLayoutCommand);
    procedure EmitAlertTitle(const Command: TLayoutCommand);
    procedure LayoutParagraph(const Command: TLayoutCommand);
    procedure LayoutHeading(const Command: TLayoutCommand);
    procedure PushList(const Command: TLayoutCommand);
    class function TryFindTaskMarker(const ListItem: IMarkdownNode; out Marker: IMarkdownCustomInline): Boolean;
    procedure PushContainerChildren(const Container: IMarkdownNode; const X: Single; const TextColor: TLayoutColor);
    function VisibleChildren(const Container: IMarkdownNode): TArray<IMarkdownNode>;
    procedure PushBlock(const Node: IMarkdownNode; const X: Single; const TextColor: TLayoutColor;
      const ListDepth: Integer = 0; const InTightItem: Boolean = False);
    procedure PushGap(const Amount: Single);
    function GapBetweenNodes(const Previous, Next: IMarkdownNode): Single;
    procedure LayoutInlineBlock(const Container: IMarkdownNode; const X: Single; const BaseFont: TMarkdownFontStyle;
      const TextColor: TLayoutColor);
    procedure EmitCodeBlock(const Command: TLayoutCommand);
    function TryLayoutFrontMatter(const Command: TLayoutCommand): Boolean;
    class function IsEmptyFrontMatter(const Node: IMarkdownNode): Boolean; static;
    procedure EmitCodeLines(const Command: TLayoutCommand; const Code: IMarkdownCodeBlock; const Lines: TArray<string>;
      const LineHeight, Padding: Single);
    function JoinCodeLine(const LineItemIndex, LineIndex: Integer; const PendingJoin: TDisplayTextJoin): TDisplayTextJoin;
    function EmitHighlightedCodeLine(const Command: TLayoutCommand; const Highlighter: IMarkdownSyntaxHighlighter;
      const LineText: string; const Top, LineHeight: Single; const LineStart, State: Integer): Integer;
    procedure EmitCodeLineBackground(const Command: TLayoutCommand; const Line: TSyntaxLine;
      const Top, LineHeight: Single);
    procedure EmitPlainCodeLine(const Command: TLayoutCommand; const LineText: string; const Top, LineHeight: Single;
      const LineStart: Integer);
    class function CodeLanguageOf(const Code: IMarkdownCodeBlock): string;
    function HtmlBlockDocument(const Node: IMarkdownNode): IMarkdownDocument;
    function HtmlDocument(const Node: IMarkdownNode; const CacheKey, Html: string): IMarkdownDocument;
    procedure EmitHtmlBlock(const Command: TLayoutCommand);
    procedure PushAlignment(const Command: TLayoutCommand);
    procedure AlignBlockLines(const Command: TLayoutCommand);
    procedure AlignItemsFrom(const FirstItem: Integer; const Alignment: TMarkdownHtmlAlignment);
    procedure EmitSectionOpener(const Command: TLayoutCommand; const OpenByDefault: Boolean);
    procedure EmitWholeSection(const Command: TLayoutCommand; const OpenByDefault: Boolean);
    procedure PushSectionContent(const Command: TLayoutCommand);
    procedure PushDisclosure(const Command: TLayoutCommand; const IsOpen: Boolean; const Summary: IMarkdownDocument);
    function SummaryLineHeight(const Summary: IMarkdownDocument): Single;
    procedure EmitDisclosure(const Command: TLayoutCommand);
    function DisclosureIndent: Single;
    procedure EmitThematicBreak(const Command: TLayoutCommand);
    procedure EmitMathBlock(const Command: TLayoutCommand);
    class function MathSourceOf(const Math: IMarkdownMath; const AsBlock: Boolean): string;
    procedure JoinFormulaGlyphs(const FirstItem: Integer);
    procedure LayoutTable(const Command: TLayoutCommand);
    function CollectInlineAtoms(const Container: IMarkdownNode; const BaseFont: TMarkdownFontStyle;
      const BaseColor: TLayoutColor): TList<TInlineAtom>;
    class function SplitCodeLines(const Literal: string): TArray<string>;
    class function ShiftedItem(const Item: IDisplayItem; const DeltaX, DeltaY: Single): IDisplayItem;
    function ContentRight: Single;
    property Theme: TMarkdownTheme read FEnvironment.Theme;
    property Measurer: ITextMeasurer read FEnvironment.Measurer;

  public
    // Lays out every block of Document, its section keys in KeyScope.
    // Environment.NestedScopes is not used: Document gets scopes of its own.
    class function LayoutDocument(const Document: IMarkdownDocument; const Width: Single;
      const Environment: TLayoutEnvironment; const KeyScope: string): IMarkdownDisplayList;
    // Lays out the blocks in Range again and reuses the others from Previous;
    // without Previous, Range holds every block.
    class function LayoutBlocks(const Document: IMarkdownDocument; const Width: Single;
      const Environment: TLayoutEnvironment; const Previous: IMarkdownDisplayList;
      const Range: TLayoutBlockRange): IMarkdownDisplayList;
    constructor Create(const Environment: TLayoutEnvironment; const Width: Single; const Items: TList<IDisplayItem>);
    destructor Destroy; override;
    function RecomputeBlock(const Node: IMarkdownNode; const Index: Integer; var Y: Single;
      const PreviousBelow: Single; const Alignment: TMarkdownHtmlAlignment): TLayoutBlockInfo;
    // A block that a <details> section hides takes no room and draws nothing,
    // but keeps its place in the list of blocks.
    function HiddenBlock(const Y: Single): TLayoutBlockInfo;
    function ReusePreviousBlock(const Previous: IMarkdownDisplayList; const ChangedRange: TLayoutBlockRange;
      const Index: Integer; var Y: Single; const PreviousBelow: Single): TLayoutBlockInfo;
    procedure AppendPreviousBlock(const Previous: IMarkdownDisplayList; const Info: TLayoutBlockInfo;
      const DeltaY: Single);
    function ContentWidth: Single;
  end;

class function TLayoutEnvironment.Create(const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
  const ImageSizes: IMarkdownImageSizeProvider; const ExtensionErrors: IMarkdownExtensionErrorSink;
  const Disclosures: IMarkdownDisclosureState; const ExtensionData: IMarkdownExtensionData;
  const NestedScopes: TMarkdownNestedScopes): TLayoutEnvironment;
begin
  Result.Theme           := Theme;
  Result.Measurer        := Measurer;
  Result.ImageSizes      := ImageSizes;
  Result.ExtensionErrors := ExtensionErrors;
  Result.Disclosures     := Disclosures;
  Result.ExtensionData   := ExtensionData;
  Result.NestedScopes    := NestedScopes;
end;

class function TLayoutBlockRange.Create(const FirstBlockIndex, OldBlockCount, NewBlockCount: Integer): TLayoutBlockRange;
begin
  Result.FirstBlockIndex := FirstBlockIndex;
  Result.OldBlockCount := OldBlockCount;
  Result.NewBlockCount := NewBlockCount;
end;

class function TMarkdownLayoutEngine.LayoutDocument(const Document: IMarkdownDocument; const AvailableWidth: Single;
  const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
  const ImageSizes: IMarkdownImageSizeProvider;
  const ExtensionErrors: IMarkdownExtensionErrorSink;
  const Disclosures: IMarkdownDisclosureState;
  const ExtensionData: IMarkdownExtensionData): IMarkdownDisplayList;
begin
  const Environment = TLayoutEnvironment.Create(Theme, Measurer, ImageSizes, ExtensionErrors, Disclosures,
    ExtensionData, nil);
  Result := TLayoutWorker.LayoutDocument(Document, AvailableWidth, Environment, TMarkdownDisclosures.DocumentScope);
end;

class function TMarkdownLayoutEngine.UpdateLayout(const Previous: IMarkdownDisplayList;
  const Document: IMarkdownDocument; const ChangedRange: TLayoutBlockRange; const Theme: TMarkdownTheme;
  const Measurer: ITextMeasurer; const ImageSizes: IMarkdownImageSizeProvider;
  const ExtensionErrors: IMarkdownExtensionErrorSink;
  const Disclosures: IMarkdownDisclosureState;
  const ExtensionData: IMarkdownExtensionData): IMarkdownDisplayList;
begin
  if Previous = nil then
    raise EMarkdownError.Create('Previous display list is required for incremental layout');

  ValidateLayoutArguments(Document, Previous.Width, Theme, Measurer);

  ValidateChangedRange(ChangedRange, Previous.BlockCount);

  const TotalBlockCount = Previous.BlockCount - ChangedRange.OldBlockCount + ChangedRange.NewBlockCount;
  const MatchesDocument = (TotalBlockCount = Document.ChildCount);
  if not MatchesDocument then
    raise EMarkdownError.CreateFmt('Document has %d blocks but the changed range expects %d',
      [Document.ChildCount, TotalBlockCount]);

  const NestedScopes = TMarkdownNestedScopes.Create(Document, TMarkdownDisclosures.DocumentScope);
  try
    const Environment = TLayoutEnvironment.Create(Theme, Measurer, ImageSizes, ExtensionErrors, Disclosures,
      ExtensionData, NestedScopes);
    const Range = RangeWithMovedHosts(Document, ChangedRange);
    Result := TLayoutWorker.LayoutBlocks(Document, Previous.Width, Environment, Previous, Range);
  finally
    NestedScopes.Free;
  end;
end;

// The blocks before the range keep their places, as nothing before them
// changed, and a reused block that laid out no document of its own has no
// place to lose.
class function TMarkdownLayoutEngine.RangeWithMovedHosts(const Document: IMarkdownDocument;
  const ChangedRange: TLayoutBlockRange): TLayoutBlockRange;
begin
  Result := ChangedRange;

  const SuffixStart = ChangedRange.FirstBlockIndex + ChangedRange.NewBlockCount;
  if not TMarkdownNestedScopes.HoldsHostsFrom(Document, SuffixStart) then
    Exit;

  const LastMoved = TMarkdownNestedScopes.LastMovedHostBlock(Document);
  const HasMovedAfterRange = (LastMoved >= SuffixStart);
  if not HasMovedAfterRange then
    Exit;

  const Growth = LastMoved - SuffixStart + 1;
  Result := TLayoutBlockRange.Create(ChangedRange.FirstBlockIndex, ChangedRange.OldBlockCount + Growth,
                                     ChangedRange.NewBlockCount + Growth);
end;

class procedure TMarkdownLayoutEngine.RegisterBlockOverride(const Handler: ILayoutBlockOverride;
  const Priority: Integer);
begin
  TLayoutBlockOverrideRegistry.Register(Handler, Priority);
end;

class procedure TMarkdownLayoutEngine.ClearBlockOverrides;
begin
  TLayoutBlockOverrideRegistry.Clear;
  TLayoutDocumentProcessorRegistry.Clear;
end;

class procedure TMarkdownLayoutEngine.ValidateLayoutArguments(const Document: IMarkdownDocument;
  const AvailableWidth: Single; const Theme: TMarkdownTheme; const Measurer: ITextMeasurer);
begin
  if Document = nil then
    raise EMarkdownError.Create('Document is required for layout');

  if Theme = nil then
    raise EMarkdownError.Create('Theme is required for layout');

  if Measurer = nil then
    raise EMarkdownError.Create('Text measurer is required for layout');

  const HasUsableWidth = (not IsNan(AvailableWidth)) and (not IsInfinite(AvailableWidth)) and (AvailableWidth >= 0);
  if not HasUsableWidth then
    raise EMarkdownError.CreateFmt('Available width %g must be a finite non-negative value', [AvailableWidth]);
end;

class procedure TMarkdownLayoutEngine.ValidateChangedRange(const ChangedRange: TLayoutBlockRange;
  const PreviousBlockCount: Integer);
begin
  const IsValidRange = (ChangedRange.FirstBlockIndex >= 0) and (ChangedRange.OldBlockCount >= 0) and
    (ChangedRange.NewBlockCount >= 0) and
    (ChangedRange.FirstBlockIndex + ChangedRange.OldBlockCount <= PreviousBlockCount);
  if not IsValidRange then
    raise EMarkdownError.CreateFmt('Changed range (first %d, old %d, new %d) is invalid for %d previous blocks',
      [ChangedRange.FirstBlockIndex, ChangedRange.OldBlockCount, ChangedRange.NewBlockCount, PreviousBlockCount]);
end;

class function TLayoutWorker.LayoutDocument(const Document: IMarkdownDocument; const Width: Single;
  const Environment: TLayoutEnvironment; const KeyScope: string): IMarkdownDisplayList;
begin
  TMarkdownLayoutEngine.ValidateLayoutArguments(Document, Width, Environment.Theme, Environment.Measurer);

  const NestedScopes = TMarkdownNestedScopes.Create(Document, KeyScope);
  try
    var Scoped := Environment;
    Scoped.NestedScopes := NestedScopes;

    const EveryBlock = TLayoutBlockRange.Create(0, 0, Document.ChildCount);
    Result := LayoutBlocks(Document, Width, Scoped, nil, EveryBlock);
  finally
    NestedScopes.Free;
  end;
end;

class function TLayoutWorker.LayoutBlocks(const Document: IMarkdownDocument; const Width: Single;
  const Environment: TLayoutEnvironment; const Previous: IMarkdownDisplayList;
  const Range: TLayoutBlockRange): IMarkdownDisplayList;
begin
  const Items = TList<IDisplayItem>.Create;
  try
    const Worker = TLayoutWorker.Create(Environment, Width, Items);
    try
      const BlockCount = Document.ChildCount;
      var Blocks: TArray<TLayoutBlockInfo>;
      SetLength(Blocks, BlockCount);

      var Recomputed: TArray<Integer>;
      SetLength(Recomputed, Range.NewBlockCount);

      TMarkdownDisclosures.AssignKeys(Document, Environment.NestedScopes.Scope);
      const Hidden = TMarkdownDisclosures.HiddenChildren(Document, Environment.Disclosures);
      const Alignments = TMarkdownHtmlAlignments.ChildAlignments(Document);
      const RangeEnd = Range.FirstBlockIndex + Range.NewBlockCount;
      var Y: Single := Environment.Theme.ContentPadding;
      var PreviousBelow: Single := 0.0;

      for var Index := 0 to BlockCount - 1 do
      begin
        const IsRecomputed = ((Index >= Range.FirstBlockIndex) and (Index < RangeEnd));
        if IsRecomputed then
          Recomputed[Index - Range.FirstBlockIndex] := Index;

        if Hidden[Index] then
        begin
          Blocks[Index] := Worker.HiddenBlock(Y);
          Continue;
        end;

        var Info := Default(TLayoutBlockInfo);
        if IsRecomputed then
          Info := Worker.RecomputeBlock(Document.Children[Index], Index, Y, PreviousBelow, Alignments[Index])
        else
          Info := Worker.ReusePreviousBlock(Previous, Range, Index, Y, PreviousBelow);

        Blocks[Index] := Info;
        Y := Y + Info.Height;
        PreviousBelow := Info.SpacingBelow;
      end;

      Y := Y + Environment.Theme.ContentPadding;

      Result := TMarkdownDisplayList.Create(Items.ToArray, Blocks, Width, Worker.ContentWidth, Y, Recomputed);
    finally
      Worker.Free;
    end;
  finally
    Items.Free;
  end;
end;

constructor TLayoutWorker.Create(const Environment: TLayoutEnvironment; const Width: Single;
  const Items: TList<IDisplayItem>);
begin
  inherited Create;

  FEnvironment := Environment;
  FWidth       := Width;
  FItems       := Items;
  FCommands    := TList<TLayoutCommand>.Create;
  FCollector   := TInlineAtomCollector.Create(Environment.Measurer, Environment.Theme, Environment.ImageSizes,
    ContentRight);
end;

destructor TLayoutWorker.Destroy;
begin
  FCollector.Free;
  FCommands.Free;

  inherited Destroy;
end;

function TLayoutWorker.LayoutBlock(const Node: IMarkdownNode; const Top: Single): Single;
begin
  FCurrentY := Top;

  PushBlock(Node, Theme.ContentPadding, Theme.TextColor);

  while FCommands.Count > 0 do
  begin
    const LastIndex = FCommands.Count - 1;
    const Command = FCommands[LastIndex];
    FCommands.Delete(LastIndex);

    ProcessCommand(Command);
  end;

  Result := FCurrentY - Top;
end;

function TLayoutWorker.RecomputeBlock(const Node: IMarkdownNode; const Index: Integer; var Y: Single;
  const PreviousBelow: Single; const Alignment: TMarkdownHtmlAlignment): TLayoutBlockInfo;
begin
  const Above = SpacingAboveOf(Node);

  if Index > 0 then
    Y := Y + GapBetween(PreviousBelow, Above);

  // How a block joins never depends on the block before it, which is what
  // lets an incremental layout reuse a block as it is.
  FPendingJoin := TDisplayTextJoin.None;
  FItemLineStart := TItemLineStart.OwnLine;

  const FirstItemIndex = FItems.Count;
  const Height = LayoutBlock(Node, Y);
  AlignItemsFrom(FirstItemIndex, Alignment);

  Result := TLayoutBlockInfo.Create(FirstItemIndex, FItems.Count - FirstItemIndex, Y, Height, Above,
    SpacingBelowOf(Node));
end;

function TLayoutWorker.HiddenBlock(const Y: Single): TLayoutBlockInfo;
begin
  Result := TLayoutBlockInfo.Create(FItems.Count, 0, Y, 0, 0, 0);
end;

function TLayoutWorker.ReusePreviousBlock(const Previous: IMarkdownDisplayList; const ChangedRange: TLayoutBlockRange;
  const Index: Integer; var Y: Single; const PreviousBelow: Single): TLayoutBlockInfo;
begin
  var OldIndex := Index;
  const IsAfterRange = (Index >= ChangedRange.FirstBlockIndex + ChangedRange.NewBlockCount);
  if IsAfterRange then
    OldIndex := Index - ChangedRange.NewBlockCount + ChangedRange.OldBlockCount;

  Result := Previous.BlockInfos[OldIndex];

  if Index > 0 then
    Y := Y + GapBetween(PreviousBelow, Result.SpacingAbove);

  const FirstItemIndex = FItems.Count;
  AppendPreviousBlock(Previous, Result, Y - Result.Top);
  Result.FirstItemIndex := FirstItemIndex;
  Result.Top := Y;
end;

function TLayoutWorker.SpacingAboveOf(const Node: IMarkdownNode): Single;
begin
  case Node.Kind of
    TMarkdownNodeKind.Heading       : Result := Theme.HeadingSpacingAbove[(Node as IMarkdownHeading).Level];
    TMarkdownNodeKind.ThematicBreak : Result := Theme.ThematicBreakSpacing;
  else
    Result := 0;
  end;
end;

function TLayoutWorker.SpacingBelowOf(const Node: IMarkdownNode): Single;
begin
  if IsEmptyFrontMatter(Node) then
  begin
    Result := 0;
    Exit;
  end;

  case Node.Kind of
    TMarkdownNodeKind.Heading       : Result := Theme.HeadingSpacingBelow[(Node as IMarkdownHeading).Level];
    TMarkdownNodeKind.ThematicBreak : Result := Theme.ThematicBreakSpacing;
  else
    Result := Theme.BlockSpacing;
  end;
end;

// Adjacent spacings collapse to the larger of the two, as CSS margins do, so a
// document keeps the vertical rhythm a browser gives the same markdown.
function TLayoutWorker.GapBetween(const PreviousBelow, NextAbove: Single): Single;
begin
  Result := Max(PreviousBelow, NextAbove);
end;

procedure TLayoutWorker.AppendPreviousBlock(const Previous: IMarkdownDisplayList; const Info: TLayoutBlockInfo;
  const DeltaY: Single);
begin
  const NeedsShift = (Abs(DeltaY) > ShiftEpsilon);

  for var Index := Info.FirstItemIndex to Info.FirstItemIndex + Info.ItemCount - 1 do
  begin
    const Item = Previous.Items[Index];
    if NeedsShift then
      FItems.Add(ShiftedItem(Item, 0, DeltaY))
    else
      FItems.Add(Item);
  end;
end;

function TLayoutWorker.ContentWidth: Single;
begin
  Result := 0;

  for var Item in FItems do
  begin
    Result := Max(Result, Item.Bounds.Right);
  end;
end;

function TLayoutWorker.ContentRight: Single;
begin
  Result := FWidth - Theme.ContentPadding;
end;

procedure TLayoutWorker.ProcessCommand(const Command: TLayoutCommand);
begin
  const FirstItemIndex = FItems.Count;

  case Command.Kind of
    TLayoutCommandKind.Block:
      ProcessBlock(Command);
    TLayoutCommandKind.Gap:
      FCurrentY := FCurrentY + Command.GapAmount;
    TLayoutCommandKind.QuoteBar:
      EmitQuoteBar(Command);
    TLayoutCommandKind.ListItem:
      ProcessListItem(Command);
    TLayoutCommandKind.AlertTitle:
      EmitAlertTitle(Command);
    TLayoutCommandKind.Disclosure:
      EmitDisclosure(Command);
    TLayoutCommandKind.Alignment:
      AlignBlockLines(Command);
  else
    raise EMarkdownError.CreateFmt(UnhandledCommandKindMessage, [Ord(Command.Kind)]);
  end;

  JoinCommandRuns(Command, FirstItemIndex);
end;

// Copied text reads like the markdown it came from: blocks stand a blank line
// apart, the items of a tight list a line break. Containers such as a list or
// a quote add nothing themselves; the blocks inside them do.
procedure TLayoutWorker.JoinCommandRuns(const Command: TLayoutCommand; const FirstItemIndex: Integer);
begin
  case Command.Kind of
    TLayoutCommandKind.Block:
      JoinBlockRuns(Command, FirstItemIndex);
    TLayoutCommandKind.ListItem:
      JoinListItemRuns(Command, FirstItemIndex);
    TLayoutCommandKind.AlertTitle:
      JoinLeafRuns(Command.ListDepth, FirstItemIndex, TDisplayTextJoin.BlankLine, TDisplayTextJoin.LineBreak);
    TLayoutCommandKind.Gap, TLayoutCommandKind.QuoteBar, TLayoutCommandKind.Disclosure,
    TLayoutCommandKind.Alignment:
      Exit;
  else
    raise EMarkdownError.CreateFmt(UnhandledCommandKindMessage, [Ord(Command.Kind)]);
  end;
end;

procedure TLayoutWorker.JoinBlockRuns(const Command: TLayoutCommand; const FirstItemIndex: Integer);
begin
  var Handler: ILayoutBlockOverride;
  const IsOverridden = TLayoutBlockOverrideRegistry.TryFind(Command.Node, Handler);
  const IsContainer = (Command.Node.Kind in [TMarkdownNodeKind.BlockQuote, TMarkdownNodeKind.List,
                                             TMarkdownNodeKind.HtmlBlock]);
  if IsContainer and not IsOverridden then
    Exit;

  if Command.InTightItem then
    JoinLeafRuns(Command.ListDepth, FirstItemIndex, TDisplayTextJoin.LineBreak, TDisplayTextJoin.LineBreak)
  else
    JoinLeafRuns(Command.ListDepth, FirstItemIndex, TDisplayTextJoin.BlankLine, TDisplayTextJoin.BlankLine);
end;

// The marker starts the item's line, indented by the depth of the list; the
// first block inside the item follows the marker after a space. A task item
// has no marker run, so its first block takes the line start instead. A list
// stands apart like any block, unless it is nested in a tight item.
procedure TLayoutWorker.JoinListItemRuns(const Command: TLayoutCommand; const FirstItemIndex: Integer);
begin
  const IndentLevel = Command.ListDepth - 1;

  var LineStart := TTextRunJoins.Stronger(FPendingJoin, TDisplayTextJoin.LineBreak);
  const StartsLooseList = Command.FirstOfList and not Command.InTightItem;
  if StartsLooseList then
    LineStart := TTextRunJoins.Stronger(LineStart, TDisplayTextJoin.BlankLine);

  const MarkerIndex = TTextRunJoins.FirstRunIndex(FItems, FirstItemIndex);
  if MarkerIndex < 0 then
  begin
    FPendingJoin := LineStart;
    FItemLineStart := TItemLineStart.WithoutMarker;
    Exit;
  end;

  TTextRunJoins.JoinRunAt(FItems, MarkerIndex, LineStart, IndentLevel);
  FPendingJoin := TDisplayTextJoin.None;
  FItemLineStart := TItemLineStart.AfterMarker;
end;

// A block inside a list item lines up with the item's text, one level deeper
// than its marker. The first block of an item without a marker takes the
// marker's place instead.
procedure TLayoutWorker.JoinLeafRuns(const ListDepth, FirstItemIndex: Integer; const Leading, Trailing: TDisplayTextJoin);
begin
  const RunIndex = TTextRunJoins.FirstRunIndex(FItems, FirstItemIndex);
  if RunIndex < 0 then
  begin
    FPendingJoin := TTextRunJoins.Stronger(FPendingJoin, Trailing);
    Exit;
  end;

  const LineStart = TTextRunJoins.Stronger(FPendingJoin, Leading);
  case FItemLineStart of
    TItemLineStart.OwnLine       : TTextRunJoins.JoinRunAt(FItems, RunIndex, LineStart, ListDepth);
    TItemLineStart.AfterMarker   : TTextRunJoins.JoinRunAt(FItems, RunIndex, TDisplayTextJoin.Space, 0);
    TItemLineStart.WithoutMarker : TTextRunJoins.JoinRunAt(FItems, RunIndex, LineStart, ListDepth - 1);
  else
    raise EMarkdownError.CreateFmt(UnhandledItemLineStartMessage, [Ord(FItemLineStart)]);
  end;

  FItemLineStart := TItemLineStart.OwnLine;
  FPendingJoin := Trailing;
end;

procedure TLayoutWorker.ProcessBlock(const Command: TLayoutCommand);
begin
  var Handler: ILayoutBlockOverride;
  const HasOverride = TLayoutBlockOverrideRegistry.TryFind(Command.Node, Handler);
  if HasOverride and TryApplyBlockOverride(Command, Handler) then
    Exit;

  case Command.Node.Kind of
    TMarkdownNodeKind.Paragraph:
      LayoutParagraph(Command);
    TMarkdownNodeKind.Heading:
      LayoutHeading(Command);
    TMarkdownNodeKind.CodeBlock:
      begin
        if not TryLayoutFrontMatter(Command) then
          EmitCodeBlock(Command);
      end;
    TMarkdownNodeKind.HtmlBlock:
      EmitHtmlBlock(Command);
    TMarkdownNodeKind.ThematicBreak:
      EmitThematicBreak(Command);
    TMarkdownNodeKind.BlockQuote:
      PushBlockQuote(Command);
    TMarkdownNodeKind.List:
      PushList(Command);
    TMarkdownNodeKind.Table:
      LayoutTable(Command);
    TMarkdownNodeKind.Math:
      EmitMathBlock(Command);
  else
    // PushBlock only ever enqueues genuine block-level nodes (document children,
    // block-quote children, list-item children), and a block override that
    // succeeded is already handled above, so reaching here means an unrecognised
    // node kind was pushed as a block: a programming error, not a document to render.
    raise EMarkdownError.CreateFmt('Unhandled block node kind: %d', [Ord(Command.Node.Kind)]);
  end;
end;

// Extension code may fail on any input, so every exception counts. With an
// error sink the block then falls back to plain markdown. An override draws
// from x = 0, and what it drew moves to the left edge of the block's text
// column, the way its Top already sits below the content padding.
function TLayoutWorker.TryApplyBlockOverride(const Command: TLayoutCommand; const Handler: ILayoutBlockOverride): Boolean;
begin
  const FirstItemIndex = FItems.Count;
  const AvailableWidth = ContentRight - Command.X;
  const Context: ILayoutBlockContext = TLayoutBlockContext.Create(FEnvironment, AvailableWidth, FItems, Command.Node);

  try
    const Height = Handler.LayoutBlock(Command.Node, FCurrentY, Context);
    ShiftItemsFrom(FirstItemIndex, Command.X);

    FCurrentY := FCurrentY + Height;
    Result := True;
  except
    on Error: Exception do
    begin
      if not Assigned(FEnvironment.ExtensionErrors) then
        raise;

      DropItemsFrom(FirstItemIndex);
      FEnvironment.ExtensionErrors.ExtensionFailed(Handler.Name, Error);
      Result := False;
    end;
  end;
end;

procedure TLayoutWorker.ShiftItemsFrom(const FirstItemIndex: Integer; const DeltaX: Single);
begin
  const NeedsShift = (Abs(DeltaX) > ShiftEpsilon);
  if not NeedsShift then
    Exit;

  for var Index := FirstItemIndex to FItems.Count - 1 do
  begin
    FItems[Index] := ShiftedItem(FItems[Index], DeltaX, 0);
  end;
end;

procedure TLayoutWorker.DropItemsFrom(const FirstItemIndex: Integer);
begin
  const DroppedCount = FItems.Count - FirstItemIndex;
  const HasDroppedItems = (DroppedCount > 0);
  if HasDroppedItems then
    FItems.DeleteRange(FirstItemIndex, DroppedCount);
end;

procedure TLayoutWorker.ProcessListItem(const Command: TLayoutCommand);
begin
  var TaskMarker: IMarkdownCustomInline;
  if TryFindTaskMarker(Command.Node, TaskMarker) then
    EmitTaskCheckbox(Command, TaskMarker)
  else
    EmitListMarker(Command);

  const HasContent = (Command.Node.ChildCount > 0);
  if not HasContent then
  begin
    FCurrentY := FCurrentY + Measurer.LineHeight(Theme.BaseFont);
    Exit;
  end;

  const ContentX = Command.X + Theme.ListMarkerWidth;
  const Children = VisibleChildren(Command.Node);

  for var Index := High(Children) downto 0 do
  begin
    const Child = Children[Index];

    var ChildX := ContentX;
    const IsNestedList = (Child.Kind = TMarkdownNodeKind.List);
    if IsNestedList then
      ChildX := Command.X + Theme.ListIndent;

    PushBlock(Child, ChildX, Command.Color, Command.ListDepth, Command.Tight);

    const NeedsGap = (Index > 0) and not Command.Tight;
    if NeedsGap then
    begin
      const Gap = GapBetweenNodes(Children[Index - 1], Child);
      PushGap(Gap);
    end;
  end;
end;

procedure TLayoutWorker.EmitListMarker(const Command: TLayoutCommand);
begin
  const MarkerSize = Measurer.MeasureText(Command.MarkerText, Theme.BaseFont);
  const MarkerHeight = Measurer.LineHeight(Theme.BaseFont);
  const Bounds = TLayoutRectF.Create(Command.X, FCurrentY, Command.X + MarkerSize.Width, FCurrentY + MarkerHeight);

  FItems.Add(TDisplayTextRun.Create(Bounds, Command.Node, Command.MarkerText, Theme.BaseFont, Command.Color,
    Measurer.Baseline(Theme.BaseFont), 0, TDisplayTextRunRole.Marker));
end;

procedure TLayoutWorker.EmitTaskCheckbox(const Command: TLayoutCommand; const Marker: IMarkdownCustomInline);
begin
  // The checkbox takes the marker column a bullet would have occupied; the gap
  // before the text falls out of ListMarkerWidth already being wider than
  // CheckboxSize, so no separate spacing setting is needed.
  const Checked = (Marker.NodeName = TGfmInlineParser.TaskCheckedNodeName);
  const LineHeight = Measurer.LineHeight(Theme.BaseFont);
  const Top = FCurrentY + Max(0, (LineHeight - Theme.CheckboxSize) / 2);
  const Bounds = TLayoutRectF.Create(Command.X, Top, Command.X + Theme.CheckboxSize, Top + Theme.CheckboxSize);

  FItems.Add(TDisplayCheckbox.Create(Bounds, Marker, Checked));
end;

procedure TLayoutWorker.PushBlockQuote(const Command: TLayoutCommand);
begin
  var AlertKind: TMarkdownAlertKind;
  if TMarkdownAlerts.TryGetKind(Command.Node, AlertKind) then
  begin
    PushAlert(Command, AlertKind);
    Exit;
  end;

  PushQuoteBar(Command, Theme.BlockQuoteBarColor);
  PushContainerChildren(Command.Node, Command.X + Theme.BlockQuoteInset, Theme.BlockQuoteTextColor);
end;

// An alert is a quote with its bar in the colour of its kind, a title with an
// icon above the text, and the text in the normal colour, as on GitHub.
procedure TLayoutWorker.PushAlert(const Command: TLayoutCommand; const Kind: TMarkdownAlertKind);
begin
  const AlertColor = Theme.AlertColors[Kind];
  const ContentX = Command.X + Theme.BlockQuoteInset;

  PushQuoteBar(Command, AlertColor);
  PushContainerChildren(Command.Node, ContentX, Theme.TextColor);

  const HasContent = (Command.Node.ChildCount > 0);
  if HasContent then
    PushGap(Theme.BlockSpacing);

  var TitleCommand := Default(TLayoutCommand);
  TitleCommand.Kind := TLayoutCommandKind.AlertTitle;
  TitleCommand.Node := Command.Node;
  TitleCommand.X := ContentX;
  TitleCommand.Color := AlertColor;
  TitleCommand.AlertKind := Kind;
  FCommands.Add(TitleCommand);
end;

procedure TLayoutWorker.PushQuoteBar(const Command: TLayoutCommand; const BarColor: TLayoutColor);
begin
  var BarCommand := Default(TLayoutCommand);
  BarCommand.Kind := TLayoutCommandKind.QuoteBar;
  BarCommand.Node := Command.Node;
  BarCommand.X := Command.X;
  BarCommand.Color := BarColor;
  BarCommand.StartY := FCurrentY;
  BarCommand.InsertIndex := FItems.Count;
  FCommands.Add(BarCommand);
end;

procedure TLayoutWorker.EmitQuoteBar(const Command: TLayoutCommand);
begin
  const Height = FCurrentY - Command.StartY;
  if Height <= 0 then
    Exit;

  const Bounds = TLayoutRectF.Create(Command.X, Command.StartY, Command.X + Theme.BlockQuoteBarWidth,
    Command.StartY + Height);
  FItems.Insert(Command.InsertIndex, TDisplayRectangle.Create(Bounds, Command.Node, Command.Color, 0, 0));
end;

// The icon takes three quarters of the title's line height, centred on the
// line, with half its width as the gap before the title.
procedure TLayoutWorker.EmitAlertTitle(const Command: TLayoutCommand);
begin
  var TitleFont := Theme.BaseFont;
  TitleFont.Bold := True;

  const LineHeight = Measurer.LineHeight(TitleFont);
  const IconSize = LineHeight * AlertIconScale;
  const IconTop = FCurrentY + (LineHeight - IconSize) / 2;

  const Icon = TAlertIconBuilder.Create(Command.X, IconTop, IconSize, Command.Color, Command.Node);
  try
    const IconItems = Icon.Build(Command.AlertKind);
    FItems.AddRange(IconItems);
  finally
    Icon.Free;
  end;

  const Title = Command.AlertKind.Title;
  const TitleLeft = Command.X + IconSize * (1 + AlertIconGapScale);
  const TitleSize = Measurer.MeasureText(Title, TitleFont);
  const Bounds = TLayoutRectF.Create(TitleLeft, FCurrentY, TitleLeft + TitleSize.Width, FCurrentY + LineHeight);
  const TitleBaseline = Measurer.Baseline(TitleFont);
  const TitleRun: IDisplayItem = TDisplayTextRun.Create(Bounds, Command.Node, Title, TitleFont, Command.Color,
    TitleBaseline, 0);
  FItems.Add(TitleRun);

  FCurrentY := FCurrentY + LineHeight;
end;

// A table of contents marker shows the list of links that stands in for it.
procedure TLayoutWorker.LayoutParagraph(const Command: TLayoutCommand);
begin
  var Contents: IMarkdownNode;
  if not TMarkdownTocMarkers.TryGetContents(Command.Node, Contents) then
  begin
    LayoutInlineBlock(Command.Node, Command.X, Theme.BaseFont, Command.Color);
    Exit;
  end;

  var ContentsCommand := Command;
  ContentsCommand.Node := Contents;
  PushList(ContentsCommand);
end;

procedure TLayoutWorker.LayoutHeading(const Command: TLayoutCommand);
begin
  const Heading = Command.Node as IMarkdownHeading;

  var Color := Theme.HeadingColors[Heading.Level];
  const InheritsColor = (Color = TMarkdownTheme.InheritedColor);
  if InheritsColor then
    Color := Command.Color;

  LayoutInlineBlock(Command.Node, Command.X, Theme.HeadingFonts[Heading.Level], Color);
end;

procedure TLayoutWorker.PushList(const Command: TLayoutCommand);
begin
  const List = Command.Node as IMarkdownList;

  var ItemGap := Theme.BlockSpacing;
  if List.IsTight then
    ItemGap := 0;

  for var Index := Command.Node.ChildCount - 1 downto 0 do
  begin
    var ItemCommand := Default(TLayoutCommand);
    ItemCommand.Kind := TLayoutCommandKind.ListItem;
    ItemCommand.Node := Command.Node.Children[Index];
    ItemCommand.X := Command.X;
    ItemCommand.Color := Command.Color;
    ItemCommand.Tight := List.IsTight;
    ItemCommand.ListDepth := Command.ListDepth + 1;
    ItemCommand.InTightItem := Command.InTightItem;
    ItemCommand.FirstOfList := (Index = 0);

    var TaskMarker: IMarkdownCustomInline;
    const IsTaskItem = TryFindTaskMarker(ItemCommand.Node, TaskMarker);
    if not IsTaskItem then
    begin
      if List.IsOrdered then
        ItemCommand.MarkerText := Format(OrderedMarkerFormat, [List.StartNumber + Index])
      else
        ItemCommand.MarkerText := BulletMarkerText;
    end;

    FCommands.Add(ItemCommand);

    if Index > 0 then
      PushGap(ItemGap);
  end;
end;

class function TLayoutWorker.TryFindTaskMarker(const ListItem: IMarkdownNode; out Marker: IMarkdownCustomInline): Boolean;
begin
  Marker := nil;

  const HasFirstBlock = (ListItem.ChildCount > 0);
  if not HasFirstBlock then
  begin
    Result := False;
    Exit;
  end;

  const FirstBlock = ListItem.Children[0];
  const IsParagraph = (FirstBlock.Kind = TMarkdownNodeKind.Paragraph);
  const HasFirstInline = (FirstBlock.ChildCount > 0);
  if not (IsParagraph and HasFirstInline) then
  begin
    Result := False;
    Exit;
  end;

  const FirstInline = FirstBlock.Children[0];
  const IsCustomInline = (FirstInline.Kind = TMarkdownNodeKind.CustomInline);
  if not IsCustomInline then
  begin
    Result := False;
    Exit;
  end;

  const Candidate = FirstInline as IMarkdownCustomInline;
  const IsCheckedTask = (Candidate.NodeName = TGfmInlineParser.TaskCheckedNodeName);
  const IsUncheckedTask = (Candidate.NodeName = TGfmInlineParser.TaskUncheckedNodeName);

  Result := IsCheckedTask or IsUncheckedTask;
  if Result then
    Marker := Candidate;
end;

procedure TLayoutWorker.PushContainerChildren(const Container: IMarkdownNode; const X: Single;
  const TextColor: TLayoutColor);
begin
  const Children = VisibleChildren(Container);

  for var Index := High(Children) downto 0 do
  begin
    const Child = Children[Index];

    PushBlock(Child, X, TextColor);

    if Index > 0 then
    begin
      const Gap = GapBetweenNodes(Children[Index - 1], Child);
      PushGap(Gap);
    end;
  end;
end;

function TLayoutWorker.VisibleChildren(const Container: IMarkdownNode): TArray<IMarkdownNode>;
begin
  const Hidden = TMarkdownDisclosures.HiddenChildren(Container, FEnvironment.Disclosures);

  Result := nil;
  for var Index := 0 to Container.ChildCount - 1 do
  begin
    if not Hidden[Index] then
      Result := Result + [Container.Children[Index]];
  end;
end;

procedure TLayoutWorker.PushBlock(const Node: IMarkdownNode; const X: Single; const TextColor: TLayoutColor;
  const ListDepth: Integer; const InTightItem: Boolean);
begin
  var Command := Default(TLayoutCommand);
  Command.Kind := TLayoutCommandKind.Block;
  Command.Node := Node;
  Command.X := X;
  Command.Color := TextColor;
  Command.ListDepth := ListDepth;
  Command.InTightItem := InTightItem;

  FCommands.Add(Command);
end;

procedure TLayoutWorker.PushGap(const Amount: Single);
begin
  var Command := Default(TLayoutCommand);
  Command.Kind := TLayoutCommandKind.Gap;
  Command.GapAmount := Amount;

  FCommands.Add(Command);
end;

function TLayoutWorker.GapBetweenNodes(const Previous, Next: IMarkdownNode): Single;
begin
  const PreviousBelow = SpacingBelowOf(Previous);
  const NextAbove = SpacingAboveOf(Next);

  Result := GapBetween(PreviousBelow, NextAbove);
end;

procedure TLayoutWorker.LayoutInlineBlock(const Container: IMarkdownNode; const X: Single;
  const BaseFont: TMarkdownFontStyle; const TextColor: TLayoutColor);
begin
  const Atoms = CollectInlineAtoms(Container, BaseFont, TextColor);
  try
    const Wrapper = TInlineWrapper.Create(Measurer, FItems, X, FCurrentY, ContentRight - X, BaseFont,
      Theme.CodeSpanBackgroundColor);
    try
      for var Atom in Atoms do
      begin
        Wrapper.AddAtom(Atom);
      end;

      FCurrentY := FCurrentY + Wrapper.Finish;
    finally
      Wrapper.Free;
    end;
  finally
    Atoms.Free;
  end;
end;

procedure TLayoutWorker.EmitCodeBlock(const Command: TLayoutCommand);
begin
  const Code = Command.Node as IMarkdownCodeBlock;
  const Lines = SplitCodeLines(Code.Literal);
  const LineHeight = Measurer.LineHeight(Theme.CodeFont);
  const Padding = Theme.CodePadding;
  const Height = Length(Lines) * LineHeight + 2 * Padding;

  const Background = TLayoutRectF.Create(Command.X, FCurrentY, ContentRight, FCurrentY + Height);
  FItems.Add(TDisplayRectangle.Create(Background, Command.Node, Theme.CodeBackgroundColor, 0, 0));

  EmitCodeLines(Command, Code, Lines, LineHeight, Padding);

  FCurrentY := FCurrentY + Height;
end;

// Front matter the property reader takes shows as properties; any other
// front matter falls back to a code block, which shows its text as it is.
function TLayoutWorker.TryLayoutFrontMatter(const Command: TLayoutCommand): Boolean;
begin
  var Properties: TArray<TMarkdownFrontMatterProperty>;
  Result := TFrontMatterLayout.TryReadShownProperties(Command.Node, Properties);
  if not Result then
    Exit;

  const FrontMatter = TFrontMatterLayout.Create(Theme, Measurer, FItems);
  try
    const Height = FrontMatter.Layout(Command.Node, Properties, Command.X, FCurrentY, ContentRight - Command.X);
    FCurrentY := FCurrentY + Height;
  finally
    FrontMatter.Free;
  end;
end;

// Front matter that holds no property takes no room, not even the gap below it.
class function TLayoutWorker.IsEmptyFrontMatter(const Node: IMarkdownNode): Boolean;
begin
  var Properties: TArray<TMarkdownFrontMatterProperty>;
  Result := (TFrontMatterLayout.TryReadShownProperties(Node, Properties) and (Length(Properties) = 0));
end;

procedure TLayoutWorker.EmitCodeLines(const Command: TLayoutCommand; const Code: IMarkdownCodeBlock;
  const Lines: TArray<string>; const LineHeight, Padding: Single);
begin
  var Highlighter: IMarkdownSyntaxHighlighter;
  const Language = CodeLanguageOf(Code);
  const UseHighlighter = (Language <> '') and THighlighterRegistry.TryGet(Language, Highlighter);

  var TokenizerState := THighlighterRegistry.DefaultState;
  if UseHighlighter then
    TokenizerState := Highlighter.InitialState;

  var LineStart := 0;
  var LineJoin := TDisplayTextJoin.None;
  for var Index := 0 to Length(Lines) - 1 do
  begin
    const LineText = Lines[Index];
    const Top = FCurrentY + Padding + Index * LineHeight;
    const LineItemIndex = FItems.Count;

    if UseHighlighter then
      TokenizerState := EmitHighlightedCodeLine(Command, Highlighter, LineText, Top, LineHeight, LineStart,
        TokenizerState)
    else if LineText <> '' then
      EmitPlainCodeLine(Command, LineText, Top, LineHeight, LineStart);

    LineJoin := JoinCodeLine(LineItemIndex, Index, LineJoin);
    LineStart := LineStart + Length(LineText) + 1;
  end;
end;

// Every code line copies on a line of its own. An empty line has no run to
// carry that, so it turns the next line's break into a blank line.
function TLayoutWorker.JoinCodeLine(const LineItemIndex, LineIndex: Integer;
  const PendingJoin: TDisplayTextJoin): TDisplayTextJoin;
begin
  var Join := PendingJoin;
  if LineIndex > 0 then
    Join := TTextRunJoins.Stronger(PendingJoin, TDisplayTextJoin.LineBreak);

  const RunIndex = TTextRunJoins.FirstRunIndex(FItems, LineItemIndex);
  if RunIndex < 0 then
  begin
    Result := PendingJoin;
    if LineIndex > 0 then
      Result := TDisplayTextJoin.BlankLine;
    Exit;
  end;

  if Join <> TDisplayTextJoin.None then
    TTextRunJoins.JoinRunAt(FItems, RunIndex, Join, 0);

  Result := TDisplayTextJoin.None;
end;

function TLayoutWorker.EmitHighlightedCodeLine(const Command: TLayoutCommand;
  const Highlighter: IMarkdownSyntaxHighlighter; const LineText: string; const Top, LineHeight: Single;
  const LineStart, State: Integer): Integer;
begin
  const Line = Highlighter.TokenizeLine(LineText, State);
  Result := Line.NextState;

  EmitCodeLineBackground(Command, Line, Top, LineHeight);

  var Left := Command.X + Theme.CodePadding;
  for var Token in Line.Tokens do
  begin
    const TokenText = Copy(LineText, Token.Start, Token.Length);
    const Size = Measurer.MeasureText(TokenText, Theme.CodeFont);
    const Bounds = TLayoutRectF.Create(Left, Top, Left + Size.Width, Top + LineHeight);

    FItems.Add(TDisplayTextRun.Create(Bounds, Command.Node, TokenText, Theme.CodeFont,
      Theme.TokenColors[Token.Kind], Measurer.Baseline(Theme.CodeFont), LineStart + Token.Start - 1));
    Left := Left + Size.Width;
  end;
end;

// An added or removed line of a diff is shaded across the whole code block,
// so the change reads at a glance as it does on GitHub.
procedure TLayoutWorker.EmitCodeLineBackground(const Command: TLayoutCommand; const Line: TSyntaxLine;
  const Top, LineHeight: Single);
begin
  const HasTokens = (Length(Line.Tokens) > 0);
  if not HasTokens then
    Exit;

  const FirstKind = Line.Tokens[0].Kind;
  var Background: TLayoutColor;
  case FirstKind of
    TSyntaxTokenKind.Inserted:
      Background := Theme.DiffInsertedBackgroundColor;
    TSyntaxTokenKind.Deleted:
      Background := Theme.DiffDeletedBackgroundColor;
  else
    Exit;
  end;

  const Bounds = TLayoutRectF.Create(Command.X, Top, ContentRight, Top + LineHeight);
  const LineBackground: IDisplayItem = TDisplayRectangle.Create(Bounds, Command.Node, Background, 0, 0);
  FItems.Add(LineBackground);
end;

procedure TLayoutWorker.EmitPlainCodeLine(const Command: TLayoutCommand; const LineText: string;
  const Top, LineHeight: Single; const LineStart: Integer);
begin
  const Padding = Theme.CodePadding;
  const Size = Measurer.MeasureText(LineText, Theme.CodeFont);
  const Bounds = TLayoutRectF.Create(Command.X + Padding, Top, Command.X + Padding + Size.Width, Top + LineHeight);

  FItems.Add(TDisplayTextRun.Create(Bounds, Command.Node, LineText, Theme.CodeFont, Theme.CodeTextColor,
    Measurer.Baseline(Theme.CodeFont), LineStart));
end;

class function TLayoutWorker.CodeLanguageOf(const Code: IMarkdownCodeBlock): string;
const
  InfoWhitespace = [' ', Tabulator];
begin
  Result := Code.InfoString.Trim;

  for var Index := 1 to Length(Result) do
  begin
    if CharInSet(Result[Index], InfoWhitespace) then
    begin
      Result := Copy(Result, 1, Index - 1);
      Exit;
    end;
  end;
end;

// The markup of an HTML block is never painted as text: the HTML renderer omits
// raw HTML, and tags in front of a reader are not a document. What the block
// says is kept, though. The allowed subset is translated to markdown, parsed,
// and laid out as if it had been written that way, so images, links, emphasis,
// lists and <details> sections all reach the reader through the ordinary path.
//
// The translation is cached on the node, because layout runs again on every
// resize and on every streamed chunk.
function TLayoutWorker.HtmlBlockDocument(const Node: IMarkdownNode): IMarkdownDocument;
begin
  const Html = Node as IMarkdownText;
  Result := HtmlDocument(Node, HtmlSubsetCacheKey, Html.Literal);
end;

function TLayoutWorker.HtmlDocument(const Node: IMarkdownNode; const CacheKey, Html: string): IMarkdownDocument;
begin
  Result := nil;

  var Cached: IInterface;
  if Node.TryGetExtensionData(CacheKey, Cached) then
  begin
    Supports(Cached, IMarkdownDocument, Result);
  end
  else
  begin
    const Translated = TMarkdownHtmlSubset.ToMarkdown(Html);
    if Translated <> '' then
      Result := TMarkdown.Parse(Translated, TMarkdownDialect.Gfm);

    Node.SetExtensionData(CacheKey, Result);
  end;

  if Result <> nil then
    FEnvironment.NestedScopes.AddHtmlDocument(Node, CacheKey, Result);
end;

procedure TLayoutWorker.EmitHtmlBlock(const Command: TLayoutCommand);
begin
  var OpenByDefault: Boolean;
  if TMarkdownDisclosures.IsWholeSection(Command.Node, OpenByDefault) then
  begin
    EmitWholeSection(Command, OpenByDefault);
    Exit;
  end;

  if TMarkdownDisclosures.IsOpener(Command.Node, OpenByDefault) then
  begin
    EmitSectionOpener(Command, OpenByDefault);
    Exit;
  end;

  const Document = HtmlBlockDocument(Command.Node);
  if (Document = nil) or (Document.ChildCount = 0) then
    Exit;

  PushAlignment(Command);
  PushContainerChildren(Document, Command.X, Command.Color);
end;

// Pushed before the block's content, so it runs after it and moves the lines
// that content laid out, as GitHub lines up <p align="center"> and the like.
procedure TLayoutWorker.PushAlignment(const Command: TLayoutCommand);
begin
  const Html = Command.Node as IMarkdownText;
  const LineAlignment = TMarkdownHtmlSubset.BlockAlignment(Html.Literal);
  const MovesLines = (LineAlignment in [TMarkdownHtmlAlignment.Center, TMarkdownHtmlAlignment.Right]);
  if not MovesLines then
    Exit;

  var Alignment := Default(TLayoutCommand);
  Alignment.Kind          := TLayoutCommandKind.Alignment;
  Alignment.Node          := Command.Node;
  Alignment.FirstItem     := FItems.Count;
  Alignment.LineAlignment := LineAlignment;

  FCommands.Add(Alignment);
end;

procedure TLayoutWorker.AlignBlockLines(const Command: TLayoutCommand);
begin
  AlignItemsFrom(Command.FirstItem, Command.LineAlignment);
end;

procedure TLayoutWorker.AlignItemsFrom(const FirstItem: Integer; const Alignment: TMarkdownHtmlAlignment);
begin
  const MovesLines = (Alignment in [TMarkdownHtmlAlignment.Center, TMarkdownHtmlAlignment.Right]);
  if not MovesLines then
    Exit;

  const IsCentered = (Alignment = TMarkdownHtmlAlignment.Center);
  TLayoutLineAlignment.AlignLines(FItems, FirstItem, FItems.Count - 1, ContentRight, IsCentered);
end;

procedure TLayoutWorker.EmitSectionOpener(const Command: TLayoutCommand; const OpenByDefault: Boolean);
begin
  const IsOpen = TMarkdownDisclosures.IsOpen(FEnvironment.Disclosures, Command.Node, OpenByDefault);
  const OpenerHtml = TMarkdownDisclosures.OpenerHtml(Command.Node);
  const Summary = HtmlDocument(Command.Node, HtmlSubsetCacheKey, OpenerHtml);

  PushDisclosure(Command, IsOpen, Summary);
  if Summary <> nil then
    PushContainerChildren(Summary, Command.X + DisclosureIndent, Command.Color);
end;

// Laid out as a run would be: the summary next to the triangle and, when the
// section is open, the content below it from the left edge. The commands run
// in the reverse order of pushing.
procedure TLayoutWorker.EmitWholeSection(const Command: TLayoutCommand; const OpenByDefault: Boolean);
begin
  const IsOpen = TMarkdownDisclosures.IsOpen(FEnvironment.Disclosures, Command.Node, OpenByDefault);
  if IsOpen then
    PushSectionContent(Command);

  const SummaryHtml = TMarkdownDisclosures.SummaryHtml(Command.Node);
  const Summary = HtmlDocument(Command.Node, SectionSummaryCacheKey, SummaryHtml);

  PushDisclosure(Command, IsOpen, Summary);
  if Summary <> nil then
    PushContainerChildren(Summary, Command.X + DisclosureIndent, Command.Color);
end;

procedure TLayoutWorker.PushSectionContent(const Command: TLayoutCommand);
begin
  const ContentHtml = TMarkdownDisclosures.ContentHtml(Command.Node);
  const Content = HtmlDocument(Command.Node, SectionContentCacheKey, ContentHtml);
  if (Content = nil) or (Content.ChildCount = 0) then
    Exit;

  PushContainerChildren(Content, Command.X, Command.Color);

  const Gap = GapBetweenNodes(Command.Node, Content.Children[0]);
  PushGap(Gap);
end;

// Pushed before the summary, so it runs after it: the summary has been laid
// out by then, and the clickable line can cover all of it.
procedure TLayoutWorker.PushDisclosure(const Command: TLayoutCommand; const IsOpen: Boolean;
  const Summary: IMarkdownDocument);
begin
  var Disclosure := Default(TLayoutCommand);
  Disclosure.Kind              := TLayoutCommandKind.Disclosure;
  Disclosure.Node              := Command.Node;
  Disclosure.X                 := Command.X;
  Disclosure.Color             := Command.Color;
  Disclosure.StartY            := FCurrentY;
  Disclosure.DisclosureOpen    := IsOpen;
  Disclosure.SummaryLineHeight := SummaryLineHeight(Summary);

  FCommands.Add(Disclosure);
end;

// A summary that is a heading, as GitHub allows, sets its first line in the
// heading's font.
function TLayoutWorker.SummaryLineHeight(const Summary: IMarkdownDocument): Single;
begin
  Result := Measurer.LineHeight(Theme.BaseFont);

  const HasChildren = (Summary <> nil) and (Summary.ChildCount > 0);
  if not HasChildren then
    Exit;

  var Heading: IMarkdownHeading;
  if Supports(Summary.Children[0], IMarkdownHeading, Heading) then
    Result := Measurer.LineHeight(Theme.HeadingFonts[Heading.Level]);
end;

// A section always gets at least one line, so there is a triangle to click
// and its content does not stay out of reach.
procedure TLayoutWorker.EmitDisclosure(const Command: TLayoutCommand);
begin
  const LineHeight = Command.SummaryLineHeight;
  FCurrentY := Max(FCurrentY, Command.StartY + LineHeight);

  const MarkerSize = Theme.BaseFont.Size * DisclosureMarkerScale;
  const MarkerTop = Command.StartY + (LineHeight - MarkerSize) / 2;
  const Marker = TLayoutRectF.Create(Command.X, MarkerTop, Command.X + MarkerSize, MarkerTop + MarkerSize);
  const Bounds = TLayoutRectF.Create(Command.X, Command.StartY, ContentRight, FCurrentY);
  const Key = TMarkdownDisclosures.KeyOf(Command.Node);

  FItems.Add(TDisplayDisclosure.Create(Bounds, Command.Node, Key, Command.DisclosureOpen, Marker, Command.Color));
end;

function TLayoutWorker.DisclosureIndent: Single;
begin
  Result := Theme.BaseFont.Size * DisclosureIndentScale;
end;

procedure TLayoutWorker.EmitThematicBreak(const Command: TLayoutCommand);
begin
  const Thickness = Theme.ThematicBreakThickness;
  const CenterY = FCurrentY + Thickness / 2;
  const StartPoint = TLayoutPointF.Create(Command.X, CenterY);
  const EndPoint = TLayoutPointF.Create(ContentRight, CenterY);
  const Bounds = TLayoutRectF.Create(Command.X, FCurrentY, ContentRight, FCurrentY + Thickness);

  FItems.Add(TDisplayLine.Create(Bounds, Command.Node, StartPoint, EndPoint, Theme.ThematicBreakColor, Thickness));

  FCurrentY := FCurrentY + Thickness;
end;

// A display formula is centred in the available width and set in display
// style. One wider than the column starts at the left and scrolls sideways
// in its band, as browsers show a long KaTeX or MathJax formula, with the
// track that shows how far it is scrolled right below the formula. The block
// is as tall as the formula and at least a line of text, not a line of the
// math font: Windows gives STIX Two Math a line height of more than four em.
procedure TLayoutWorker.EmitMathBlock(const Command: TLayoutCommand);
begin
  const Math = Command.Node as IMarkdownMath;
  const Font = TMarkdownFontStyle.Create(Theme.MathFont.FamilyName, Theme.MathFont.Size);
  const Options = TMathLayoutOptions.Create(Font, Command.Color, Theme.MathErrorColor, True);
  const Formula = TMathLayouter.Layout(Math.Literal, Options, Measurer);

  const Padding = Theme.BlockSpacing / 2;
  const AvailableWidth = ContentRight - Command.X;
  const Left = Command.X + Max(0, (AvailableWidth - Formula.Width) / 2);
  const IsWide = (Formula.Width > AvailableWidth);
  var DrawnHeight := Formula.Ascent + Formula.Descent;
  if IsWide then
    DrawnHeight := DrawnHeight + TDisplayScroller.TrackSpace;
  const Height = Max(DrawnHeight, Measurer.LineHeight(Theme.BaseFont)) + 2 * Padding;

  const Band = TLayoutRectF.Create(Command.X, FCurrentY, ContentRight, FCurrentY + Padding + DrawnHeight);
  const FirstItem = FItems.Count;

  const Canvas: IExtensionCanvas = TDisplayListExtensionCanvas.Create(Measurer, FItems, Command.Node,
    TDisplayTextRunRole.Drawing, Command.Node);
  const Baseline = FCurrentY + Padding + Formula.Ascent;
  Formula.Draw(Canvas, Left, Baseline);
  JoinFormulaGlyphs(FirstItem);

  const SourceBounds = TLayoutRectF.Create(Left, FCurrentY, Left + Formula.Width, FCurrentY + Height);
  FItems.Add(TDisplayTextRun.Create(SourceBounds, Command.Node, MathSourceOf(Math, True), Font, Command.Color,
    Baseline - FCurrentY, 0, TDisplayTextRunRole.Source));

  if IsWide then
    FItems.Insert(FirstItem, TDisplayScroller.Create(Band, Command.Node, FItems.Count - FirstItem, Formula.Width, 0,
      Command.Node.Segment.StartOffset));

  FCurrentY := FCurrentY + Height;
end;

// The glyphs of a display formula copy as one stretch of text: the first
// carries how the block began, the others follow on directly, whatever line
// of the formula they sit on.
procedure TLayoutWorker.JoinFormulaGlyphs(const FirstItem: Integer);
begin
  var IsFirst := True;
  for var Index := FirstItem to FItems.Count - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsGlyph = (Supports(FItems[Index], IDisplayTextRun, Run) and (Run.Role = TDisplayTextRunRole.Formula));
    if not IsGlyph then
      Continue;

    if not IsFirst then
      FItems[Index] := Run.Joined(TDisplayTextJoin.Adjacent, 0);
    IsFirst := False;
  end;
end;

// What a formula copies as: its markdown, so a paste lands back in a document
// as the same formula.
class function TLayoutWorker.MathSourceOf(const Math: IMarkdownMath; const AsBlock: Boolean): string;
begin
  if AsBlock then
  begin
    Result := string.Join(LineFeed, [DisplayMathMarker, Math.Literal, DisplayMathMarker]);
    Exit;
  end;

  if Math.IsDisplay then
  begin
    Result := DisplayMathMarker + Math.Literal + DisplayMathMarker;
    Exit;
  end;

  Result := InlineMathMarker + Math.Literal + InlineMathMarker;
end;

procedure TLayoutWorker.LayoutTable(const Command: TLayoutCommand);
begin
  const Table = TTableLayout.Create(Theme, Measurer, FItems, FCollector);
  try
    FCurrentY := Table.Layout(Command, FCurrentY, ContentRight - Command.X);
  finally
    Table.Free;
  end;
end;

constructor TTableLayout.Create(const Theme: TMarkdownTheme; const Measurer: ITextMeasurer;
  const Items: TList<IDisplayItem>; const Collector: TInlineAtomCollector);
begin
  inherited Create;

  FTheme := Theme;
  FMeasurer := Measurer;
  FItems := Items;
  FCollector := Collector;
end;

function TTableLayout.Layout(const Command: TLayoutCommand; const StartY, AvailableWidth: Single): Single;
begin
  FCurrentY := StartY;

  const RowCount = Command.Node.ChildCount;

  var ColumnCount := 0;
  for var Index := 0 to RowCount - 1 do
  begin
    ColumnCount := Max(ColumnCount, Command.Node.Children[Index].ChildCount);
  end;

  const HasCells = (RowCount > 0) and (ColumnCount > 0);
  if HasCells then
  begin
    const Cells = TObjectList<TList<TInlineAtom>>.Create(True);
    try
      const NaturalWidths = MeasureTableCells(Command, ColumnCount, Cells);
      const ColumnWidths = ComputeColumnWidths(NaturalWidths, AvailableWidth);

      PlaceTableRows(Command, ColumnCount, Cells, ColumnWidths);
    finally
      Cells.Free;
    end;
  end;

  Result := FCurrentY;
end;

function TTableLayout.MeasureTableCells(const Command: TLayoutCommand; const ColumnCount: Integer;
  const Cells: TObjectList<TList<TInlineAtom>>): TArray<Single>;
begin
  Result := nil;
  SetLength(Result, ColumnCount);

  for var RowIndex := 0 to Command.Node.ChildCount - 1 do
  begin
    const Row = Command.Node.Children[RowIndex];
    const RowFont = TableRowFont(Row);

    for var ColumnIndex := 0 to ColumnCount - 1 do
    begin
      const HasCell = (ColumnIndex < Row.ChildCount);
      if not HasCell then
      begin
        Cells.Add(nil);
        Continue;
      end;

      const Atoms = FCollector.Collect(Row.Children[ColumnIndex], RowFont, Command.Color);
      Cells.Add(Atoms);
      Result[ColumnIndex] := Max(Result[ColumnIndex], NaturalWidthOf(Atoms));
    end;
  end;
end;

function TTableLayout.ComputeColumnWidths(const NaturalWidths: TArray<Single>;
  const AvailableWidth: Single): TArray<Single>;
begin
  const ColumnCount = Length(NaturalWidths);
  const HasMaxCap = FTheme.TableMaxColumnWidth > 0;

  Result := nil;
  SetLength(Result, ColumnCount);

  var Total := 0.0;
  for var Index := 0 to ColumnCount - 1 do
  begin
    var Desired := NaturalWidths[Index] + 2 * FTheme.TableCellPadding;
    if HasMaxCap then
      Desired := Min(Desired, FTheme.TableMaxColumnWidth);
    Desired := Max(Desired, FTheme.TableMinColumnWidth);

    Result[Index] := Desired;
    Total := Total + Desired;
  end;

  const Overflow = Total - AvailableWidth;
  const ContentFitsAvailableWidth = Overflow <= 0;
  if ContentFitsAvailableWidth then
    Exit;

  var SlackTotal := 0.0;
  for var Index := 0 to ColumnCount - 1 do
  begin
    SlackTotal := SlackTotal + (Result[Index] - FTheme.TableMinColumnWidth);
  end;

  const ColumnsAlreadyAtMinimum = SlackTotal <= 0;
  if ColumnsAlreadyAtMinimum then
    Exit;

  const ShrinkRatio = Min(1, Overflow / SlackTotal);
  for var Index := 0 to ColumnCount - 1 do
  begin
    const Slack = Result[Index] - FTheme.TableMinColumnWidth;
    Result[Index] := Result[Index] - Slack * ShrinkRatio;
  end;
end;

procedure TTableLayout.PlaceTableRows(const Command: TLayoutCommand; const ColumnCount: Integer;
  const Cells: TObjectList<TList<TInlineAtom>>; const ColumnWidths: TArray<Single>);
begin
  var TableWidth := 0.0;
  for var Width in ColumnWidths do
  begin
    TableWidth := TableWidth + Width;
  end;

  const TableTop = FCurrentY;
  var RowBottoms: TArray<Single> := nil;

  for var RowIndex := 0 to Command.Node.ChildCount - 1 do
  begin
    PlaceTableRow(Command, RowIndex, ColumnCount, Cells, ColumnWidths, TableWidth);
    RowBottoms := RowBottoms + [FCurrentY];
  end;

  EmitTableGrid(Command.Node, Command.X, TableTop, RowBottoms, ColumnWidths, TableWidth);
end;

// The grid goes in last so it sits over the header band, and it closes on all
// four sides: a row of cells with nothing between them reads as one run of
// text rather than as a table.
procedure TTableLayout.EmitTableGrid(const Node: IMarkdownNode; const Left, Top: Single;
  const RowBottoms, ColumnWidths: TArray<Single>; const TableWidth: Single);
begin
  if Length(RowBottoms) = 0 then
    Exit;

  const Right = Left + TableWidth;
  const Bottom = RowBottoms[High(RowBottoms)];

  EmitGridLine(Node, TLayoutPointF.Create(Left, Top), TLayoutPointF.Create(Right, Top));
  for var RowBottom in RowBottoms do
  begin
    EmitGridLine(Node, TLayoutPointF.Create(Left, RowBottom), TLayoutPointF.Create(Right, RowBottom));
  end;

  var ColumnLeft := Left;
  EmitGridLine(Node, TLayoutPointF.Create(ColumnLeft, Top), TLayoutPointF.Create(ColumnLeft, Bottom));
  for var ColumnWidth in ColumnWidths do
  begin
    ColumnLeft := ColumnLeft + ColumnWidth;
    EmitGridLine(Node, TLayoutPointF.Create(ColumnLeft, Top), TLayoutPointF.Create(ColumnLeft, Bottom));
  end;
end;

procedure TTableLayout.EmitGridLine(const Node: IMarkdownNode; const StartPoint, EndPoint: TLayoutPointF);
begin
  const Bounds = TLayoutRectF.Create(StartPoint.X, StartPoint.Y, Max(EndPoint.X, StartPoint.X + GridThickness),
    Max(EndPoint.Y, StartPoint.Y + GridThickness));

  FItems.Add(TDisplayLine.Create(Bounds, Node, StartPoint, EndPoint, FTheme.TableBorderColor, GridThickness));
end;

procedure TTableLayout.PlaceTableRow(const Command: TLayoutCommand; const RowIndex, ColumnCount: Integer;
  const Cells: TObjectList<TList<TInlineAtom>>; const ColumnWidths: TArray<Single>; const TableWidth: Single);
begin
  const Row = Command.Node.Children[RowIndex];
  const RowFont = TableRowFont(Row);
  const RowTop = FCurrentY;
  const RowItemIndex = FItems.Count;

  var RowHeight := 0.0;
  var CellLeft := Command.X;

  for var ColumnIndex := 0 to ColumnCount - 1 do
  begin
    const Atoms = Cells[RowIndex * ColumnCount + ColumnIndex];
    const CellItemIndex = FItems.Count;
    if Atoms <> nil then
      RowHeight := Max(RowHeight, PlaceTableCell(Row, ColumnIndex, Atoms, CellLeft, RowTop,
        ColumnWidths[ColumnIndex], RowFont));

    JoinTableCell(CellItemIndex, RowIndex, ColumnIndex);
    CellLeft := CellLeft + ColumnWidths[ColumnIndex];
  end;

  if RowHeight = 0 then
    RowHeight := FMeasurer.LineHeight(RowFont);

  const IsHeader = (Row as IMarkdownTableRow).IsHeader;
  if IsHeader then
  begin
    const HeaderBounds = TLayoutRectF.Create(Command.X, RowTop, Command.X + TableWidth, RowTop + RowHeight);
    FItems.Insert(RowItemIndex, TDisplayRectangle.Create(HeaderBounds, Row, FTheme.TableHeaderBackgroundColor, 0, 0));
  end;

  FCurrentY := RowTop + RowHeight;
end;

// A copied table keeps its grid: a Tab between the cells of a row and a line
// break between rows, the way a spreadsheet reads it back.
procedure TTableLayout.JoinTableCell(const CellItemIndex, RowIndex, ColumnIndex: Integer);
begin
  if ColumnIndex > 0 then
    TTextRunJoins.JoinFirstRun(FItems, CellItemIndex, TDisplayTextJoin.Tab)
  else if RowIndex > 0 then
    TTextRunJoins.JoinFirstRun(FItems, CellItemIndex, TDisplayTextJoin.LineBreak);
end;

function TTableLayout.PlaceTableCell(const Row: IMarkdownNode; const ColumnIndex: Integer;
  const Atoms: TList<TInlineAtom>; const CellLeft, RowTop, ColumnWidth: Single;
  const RowFont: TMarkdownFontStyle): Single;
begin
  const Padding = FTheme.TableCellPadding;
  const FirstItemIndex = FItems.Count;

  const Wrapper = TInlineWrapper.Create(FMeasurer, FItems, CellLeft + Padding, RowTop, ColumnWidth - 2 * Padding,
    RowFont, FTheme.CodeSpanBackgroundColor);
  try
    for var Atom in Atoms do
    begin
      Wrapper.AddAtom(Atom);
    end;

    Result := Wrapper.Finish;
  finally
    Wrapper.Free;
  end;

  const Cell = Row.Children[ColumnIndex] as IMarkdownTableCell;
  AlignCellItems(FirstItemIndex, FItems.Count - 1, Cell.Alignment, CellLeft + ColumnWidth - Padding);
end;

procedure TTableLayout.AlignCellItems(const FirstIndex, LastIndex: Integer;
  const Alignment: TMarkdownTableColumnAlignment; const ContentRightEdge: Single);
begin
  const NeedsShift = Alignment in [TMarkdownTableColumnAlignment.Right, TMarkdownTableColumnAlignment.Center];
  if not NeedsShift then
    Exit;

  const IsCentered = (Alignment = TMarkdownTableColumnAlignment.Center);
  TLayoutLineAlignment.AlignLines(FItems, FirstIndex, LastIndex, ContentRightEdge, IsCentered);
end;

class procedure TLayoutLineAlignment.AlignLines(const Items: TList<IDisplayItem>; const FirstIndex, LastIndex: Integer;
                                                const RightEdge: Single; const IsCentered: Boolean);
begin
  const HasItems = (LastIndex >= FirstIndex);
  if not HasItems then
    Exit;

  var Deltas: TArray<Single>;
  SetLength(Deltas, LastIndex - FirstIndex + 1);

  const Lines = TLineBounds.Create(Items, FirstIndex, LastIndex);
  for var Index := 0 to High(Deltas) do
  begin
    var Delta := RightEdge - Lines.MaxRightOnLine(Index);
    if IsCentered then
      Delta := Delta / 2;

    Deltas[Index] := Delta;
  end;

  for var Index := FirstIndex to LastIndex do
  begin
    const Delta = Deltas[Index - FirstIndex];
    const ShouldShift = (Delta > LineEpsilon);
    if ShouldShift then
      Items[Index] := TLayoutWorker.ShiftedItem(Items[Index], Delta, 0);
  end;
end;

class function TLayoutLineAlignment.TLineBounds.Create(const Items: TList<IDisplayItem>; const FirstIndex, LastIndex: Integer): TLineBounds;
begin
  const Count = LastIndex - FirstIndex + 1;
  SetLength(Result.Bounds, Count);
  SetLength(Result.LowestBottomUpTo, Count);
  SetLength(Result.HighestTopFrom, Count);

  for var Index := 0 to Count - 1 do
  begin
    Result.Bounds[Index] := Items[FirstIndex + Index].Bounds;

    Result.LowestBottomUpTo[Index] := Result.Bounds[Index].Bottom;
    if Index > 0 then
      Result.LowestBottomUpTo[Index] := Max(Result.LowestBottomUpTo[Index], Result.LowestBottomUpTo[Index - 1]);
  end;

  for var Index := Count - 1 downto 0 do
  begin
    Result.HighestTopFrom[Index] := Result.Bounds[Index].Top;
    if Index < Count - 1 then
      Result.HighestTopFrom[Index] := Min(Result.HighestTopFrom[Index], Result.HighestTopFrom[Index + 1]);
  end;
end;

function TLayoutLineAlignment.TLineBounds.IsOnLineOf(const Index: Integer; const Reference: TLayoutRectF): Boolean;
begin
  const Candidate = Bounds[Index];
  Result := (Candidate.Top < Reference.Bottom - LineEpsilon) and (Candidate.Bottom > Reference.Top + LineEpsilon);
end;

// The right edge of the line an item stands on: the furthest right of every
// item that overlaps it vertically. Items come in the order they were laid
// out, so those of one line stand close together.
function TLayoutLineAlignment.TLineBounds.MaxRightOnLine(const Index: Integer): Single;
begin
  Result := 0;
  const Reference = Bounds[Index];

  var Before := Index;
  while (Before >= 0) and (LowestBottomUpTo[Before] > Reference.Top + LineEpsilon) do
  begin
    if IsOnLineOf(Before, Reference) then
      Result := Max(Result, Bounds[Before].Right);
    Dec(Before);
  end;

  var After := Index + 1;
  while (After <= High(Bounds)) and (HighestTopFrom[After] < Reference.Bottom - LineEpsilon) do
  begin
    if IsOnLineOf(After, Reference) then
      Result := Max(Result, Bounds[After].Right);
    Inc(After);
  end;
end;

function TTableLayout.TableRowFont(const Row: IMarkdownNode): TMarkdownFontStyle;
begin
  Result := FTheme.BaseFont;

  const IsHeader = (Row as IMarkdownTableRow).IsHeader;
  if IsHeader then
    Result.Bold := True;
end;

class function TTableLayout.NaturalWidthOf(const Atoms: TList<TInlineAtom>): Single;
begin
  Result := 0;

  for var Atom in Atoms do
  begin
    if Atom.Kind <> TInlineAtomKind.HardBreakToken then
      Result := Result + Atom.Width;
  end;
end;

function TLayoutWorker.CollectInlineAtoms(const Container: IMarkdownNode; const BaseFont: TMarkdownFontStyle;
  const BaseColor: TLayoutColor): TList<TInlineAtom>;
begin
  Result := FCollector.Collect(Container, BaseFont, BaseColor);
end;

function TInlineHtmlOpening.IsQuote: Boolean;
begin
  Result := (Effect = TInlineHtmlEffect.Quote);
end;

constructor TInlineAtomCollector.Create(const Measurer: ITextMeasurer; const Theme: TMarkdownTheme;
  const ImageSizes: IMarkdownImageSizeProvider; const ContentRight: Single);
begin
  inherited Create;

  FMeasurer := Measurer;
  FTheme := Theme;
  FImageSizes := ImageSizes;
  FContentRight := ContentRight;
  FHtmlOpenings := TList<TInlineHtmlOpening>.Create;
  FHtmlOpeningCounts := TDictionary<string, Integer>.Create;
end;

destructor TInlineAtomCollector.Destroy;
begin
  FHtmlOpeningCounts.Free;
  FHtmlOpenings.Free;

  inherited Destroy;
end;

function TInlineAtomCollector.Collect(const Container: IMarkdownNode; const BaseFont: TMarkdownFontStyle;
  const BaseColor: TLayoutColor): TList<TInlineAtom>;
begin
  Result := TList<TInlineAtom>.Create;
  try
    const Frames = TList<TInlineFrame>.Create;
    try
      ClearHtmlOpenings;
      var RootStyle := Default(TInlineStyle);
      RootStyle.Font := BaseFont;
      RootStyle.Color := BaseColor;
      PushStyledFrame(Frames, Container, RootStyle);

      while Frames.Count > 0 do
      begin
        const LastIndex = Frames.Count - 1;
        var Frame := Frames[LastIndex];

        const Exhausted = (Frame.ChildIndex >= Frame.Node.ChildCount);
        if Exhausted then
        begin
          Frames.Delete(LastIndex);
          CloseHtmlOpeningsDeeperThan(Result, Frames.Count);
          Continue;
        end;

        const Child = Frame.Node.Children[Frame.ChildIndex];
        Frame.ChildIndex := Frame.ChildIndex + 1;
        Frames[LastIndex] := Frame;

        HandleInlineChild(Result, Frames, Child, Frame.Style);
      end;
    finally
      Frames.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure TInlineAtomCollector.HandleInlineChild(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
  const Child: IMarkdownNode; const Style: TInlineStyle);
begin
  case Child.Kind of
    TMarkdownNodeKind.Text:
      AppendTextAtoms(Atoms, (Child as IMarkdownText).Literal, Style, Child);
    TMarkdownNodeKind.InlineHtml:
      HandleInlineHtml(Atoms, Frames, Child);
    TMarkdownNodeKind.CodeSpan:
      AppendCodeSpanAtoms(Atoms, Child, Style);
    TMarkdownNodeKind.SoftLineBreak:
      AppendTextAtoms(Atoms, ' ', Style, Child);
    TMarkdownNodeKind.HardLineBreak:
      AppendHardBreakAtom(Atoms);
    TMarkdownNodeKind.Image:
      AppendImageAtom(Atoms, Child, Style);
    TMarkdownNodeKind.Math:
      AppendMathAtom(Atoms, Child, Style);
    TMarkdownNodeKind.CustomInline:
      HandleCustomInline(Atoms, Frames, Child, Style);
    TMarkdownNodeKind.Emphasis:
      begin
        var ItalicStyle := Style;
        ItalicStyle.Font.Italic := True;
        PushStyledFrame(Frames, Child, ItalicStyle);
      end;
    TMarkdownNodeKind.Strong:
      begin
        var BoldStyle := Style;
        BoldStyle.Font.Bold := True;
        PushStyledFrame(Frames, Child, BoldStyle);
      end;
    TMarkdownNodeKind.Link, TMarkdownNodeKind.Autolink:
      begin
        var LinkStyle := Style;
        LinkStyle.Font.Underline := True;
        LinkStyle.Color := FTheme.LinkColor;
        LinkStyle.Attribution := Child;
        PushStyledFrame(Frames, Child, LinkStyle);
      end;
  else
    if Child.ChildCount > 0 then
      PushStyledFrame(Frames, Child, Style);
  end;
end;

// LeafOffset is where Text starts inside the literal of Leaf.
procedure TInlineAtomCollector.AppendTextAtoms(const Atoms: TList<TInlineAtom>; const Text: string;
  const Style: TInlineStyle; const Leaf: IMarkdownNode; const LeafOffset: Integer);
begin
  var Attribution := Style.Attribution;
  if Attribution = nil then
    Attribution := Leaf;

  var Index := 1;
  while Index <= Length(Text) do
  begin
    const IsSpace = (Text[Index] = ' ');
    const Start = Index;

    while (Index <= Length(Text)) and ((Text[Index] = ' ') = IsSpace) do
    begin
      Inc(Index);
    end;

    const Token = Copy(Text, Start, Index - Start);
    var Atom := Default(TInlineAtom);
    if IsSpace then
      Atom.Kind := TInlineAtomKind.SpaceToken
    else
      Atom.Kind := TInlineAtomKind.WordToken;
    Atom.Text := Token;
    Atom.Font := Style.Font;
    Atom.Color := Style.Color;
    Atom.CodeSpan := Style.CodeSpan;
    Atom.BaselineShift := Style.BaselineShift;
    Atom.Highlight := Style.Highlight;
    Atom.Node := Attribution;
    Atom.SourceNode := Leaf;
    Atom.StartOffset := LeafOffset + Start - 1;
    Atom.Width := FMeasurer.MeasureText(Token, Style.Font).Width;

    Atoms.Add(Atom);
  end;
end;

procedure TInlineAtomCollector.AppendCodeSpanAtoms(const Atoms: TList<TInlineAtom>; const Child: IMarkdownNode;
  const Style: TInlineStyle);
begin
  var CodeStyle := Style;
  CodeStyle.Font := FTheme.CodeFont;
  CodeStyle.Font.Underline := Style.Font.Underline;
  CodeStyle.Font.Strikeout := Style.Font.Strikeout;
  CodeStyle.Color := FTheme.CodeTextColor;

  const FirstAtomIndex = Atoms.Count;
  AppendTextAtoms(Atoms, (Child as IMarkdownText).Literal, CodeStyle, Child);

  for var Index := FirstAtomIndex to Atoms.Count - 1 do
  begin
    var Atom := Atoms[Index];
    Atom.CodeSpan := True;
    Atoms[Index] := Atom;
  end;
end;

procedure TInlineAtomCollector.AppendHardBreakAtom(const Atoms: TList<TInlineAtom>);
begin
  var Atom := Default(TInlineAtom);
  Atom.Kind := TInlineAtomKind.HardBreakToken;

  Atoms.Add(Atom);
end;

procedure TInlineAtomCollector.AppendImageAtom(const Atoms: TList<TInlineAtom>; const Child: IMarkdownNode;
  const Style: TInlineStyle);
begin
  const ImageLink = Child as IMarkdownLink;

  var Attribution := Style.Attribution;
  if Attribution = nil then
    Attribution := Child;

  var Atom := Default(TInlineAtom);
  Atom.Kind := TInlineAtomKind.ImageToken;
  Atom.Node := Attribution;
  Atom.SourceNode := Child;
  Atom.Width := FTheme.ImagePlaceholderWidth;
  Atom.Height := FTheme.ImagePlaceholderHeight;
  Atom.Source := ImageLink.Destination;
  Atom.AltText := CollectPlainText(Child);

  var LoadedSize: TLayoutSizeF;
  const HasLoadedSize = (FImageSizes <> nil) and FImageSizes.TryGetImageSize(Atom.Source, LoadedSize) and
    (LoadedSize.Width > 0) and (LoadedSize.Height > 0);
  if HasLoadedSize then
  begin
    var Scale: Single := 1.0;
    if LoadedSize.Width > FContentRight then
      Scale := FContentRight / LoadedSize.Width;

    Atom.Width := LoadedSize.Width * Scale;
    Atom.Height := LoadedSize.Height * Scale;
  end;

  Atoms.Add(Atom);
end;

// An inline formula is one unbreakable atom at the size and colour of the
// surrounding text. Display math inside a paragraph keeps display style,
// with its limits above and below, but stays on the line.
procedure TInlineAtomCollector.AppendMathAtom(const Atoms: TList<TInlineAtom>; const Child: IMarkdownNode;
  const Style: TInlineStyle);
begin
  const Math = Child as IMarkdownMath;

  var Attribution := Style.Attribution;
  if Attribution = nil then
    Attribution := Child;

  const Font = TMarkdownFontStyle.Create(FTheme.MathFont.FamilyName, Style.Font.Size);
  const Options = TMathLayoutOptions.Create(Font, Style.Color, FTheme.MathErrorColor, Math.IsDisplay);

  var Atom := Default(TInlineAtom);
  Atom.Kind := TInlineAtomKind.MathToken;
  Atom.Node := Attribution;
  Atom.SourceNode := Child;
  Atom.Text := TLayoutWorker.MathSourceOf(Math, False);
  Atom.Font := Style.Font;
  Atom.Color := Style.Color;
  Atom.Formula := TMathLayouter.Layout(Math.Literal, Options, FMeasurer);
  Atom.Width := Atom.Formula.Width;
  Atom.Ascent := Atom.Formula.Ascent;
  Atom.Descent := Atom.Formula.Descent;
  Atom.Height := Atom.Ascent + Atom.Descent;

  Atoms.Add(Atom);
end;

procedure TInlineAtomCollector.HandleCustomInline(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
  const Child: IMarkdownNode; const Style: TInlineStyle);
begin
  const Custom = Child as IMarkdownCustomInline;
  const IsCheckedTask = (Custom.NodeName = TGfmInlineParser.TaskCheckedNodeName);
  const IsUncheckedTask = (Custom.NodeName = TGfmInlineParser.TaskUncheckedNodeName);

  // The list item's marker column already carries the checkbox for this node
  // (see TLayoutWorker.EmitTaskCheckbox); a task marker contributes no inline content.
  if IsCheckedTask or IsUncheckedTask then
    Exit;

  const IsStrikethrough = (Custom.NodeName = TGfmInlineParser.StrikethroughNodeName);
  if not IsStrikethrough then
  begin
    // An unrecognised custom-inline type (e.g. a third-party extension) has no
    // known styling here, so it renders as plain text rather than being struck
    // through by default.
    PushStyledFrame(Frames, Child, Style);
    Exit;
  end;

  var StrikeStyle := Style;
  StrikeStyle.Font.Strikeout := True;
  PushStyledFrame(Frames, Child, StrikeStyle);
end;

// A subset of tags inside a paragraph styles the text, and no tag is drawn
// itself. A tag arrives as a sibling of the text it styles, so an opening tag
// changes the style of the frame the siblings are read in, and its closing tag
// puts the style back.
procedure TInlineAtomCollector.HandleInlineHtml(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
  const Child: IMarkdownNode);
begin
  const Tag = TInlineHtmlTag.Parse((Child as IMarkdownText).Literal);
  if Tag.IsComment then
    Exit;

  case Tag.Effect of
    TInlineHtmlEffect.Hidden:
      Exit;
    TInlineHtmlEffect.LineBreak:
      begin
        if not Tag.IsClosing then
          AppendHardBreakAtom(Atoms);
        Exit;
      end;
    TInlineHtmlEffect.Quote:
      begin
        if not Tag.IsClosing then
        begin
          const Surrounding = Frames.Last;
          AppendOpeningQuotationMark(Atoms, Surrounding.Style, Child);
        end;
      end;
  else
    // Bold, italic and the other styles have no mark.
  end;

  // Every tag that gets this far lasts up to its closing tag, which a quote
  // needs for its closing mark.
  if Tag.IsClosing then
    CloseHtmlStyle(Atoms, Frames, Child, Tag.Name)
  else
    OpenHtmlStyle(Frames, Tag);
end;

// The quotation marks are text of the tags, in the style of the text around
// them, so they are drawn and copied the way a browser shows them.
procedure TInlineAtomCollector.AppendOpeningQuotationMark(const Atoms: TList<TInlineAtom>;
  const Style: TInlineStyle; const Child: IMarkdownNode);
begin
  const OpeningMark = OpeningQuotationMarks[QuoteDepth];
  AppendTextAtoms(Atoms, OpeningMark, Style, Child);
end;

// How deep the next quote sits: 0 outside any quote, 1 inside one and deeper,
// which is where the marks stop changing.
function TInlineAtomCollector.QuoteDepth: Integer;
begin
  Result := Min(FOpenQuoteCount, High(OpeningQuotationMarks));
end;

class function TInlineAtomCollector.OpeningKey(const Name: string; const FrameDepth: Integer): string;
begin
  Result := Format('%d %s', [FrameDepth, Name]);
end;

procedure TInlineAtomCollector.PushHtmlOpening(const Opening: TInlineHtmlOpening);
begin
  FHtmlOpenings.Add(Opening);

  if Opening.IsQuote then
    Inc(FOpenQuoteCount);

  const Key = OpeningKey(Opening.Name, Opening.FrameDepth);
  var Count := 0;
  FHtmlOpeningCounts.TryGetValue(Key, Count);
  FHtmlOpeningCounts.AddOrSetValue(Key, Count + 1);
end;

procedure TInlineAtomCollector.RemoveHtmlOpening(const Index: Integer);
begin
  const Opening = FHtmlOpenings[Index];
  FHtmlOpenings.Delete(Index);

  if Opening.IsQuote then
    Dec(FOpenQuoteCount);

  const Key = OpeningKey(Opening.Name, Opening.FrameDepth);
  const Remaining = FHtmlOpeningCounts[Key] - 1;
  if Remaining = 0 then
    FHtmlOpeningCounts.Remove(Key)
  else
    FHtmlOpeningCounts[Key] := Remaining;
end;

procedure TInlineAtomCollector.ClearHtmlOpenings;
begin
  FHtmlOpenings.Clear;
  FHtmlOpeningCounts.Clear;
  FOpenQuoteCount := 0;
end;

procedure TInlineAtomCollector.OpenHtmlStyle(const Frames: TList<TInlineFrame>; const Tag: TInlineHtmlTag);
begin
  const Depth = Frames.Count;
  var Frame := Frames[Depth - 1];

  var Opening := Default(TInlineHtmlOpening);
  Opening.Name := Tag.Name;
  Opening.Effect := Tag.Effect;
  Opening.FrameDepth := Depth;
  Opening.Saved := Frame.Style;
  PushHtmlOpening(Opening);

  Frame.Style := StyledBy(Tag, Frame.Style);
  Frames[Depth - 1] := Frame;
end;

// A closing tag without its opening tag in the same frame is ignored; one that
// closes over tags left open closes those as well. A quote closed by its own
// tag takes its closing mark from that tag.
procedure TInlineAtomCollector.CloseHtmlStyle(const Atoms: TList<TInlineAtom>; const Frames: TList<TInlineFrame>;
  const Child: IMarkdownNode; const Name: string);
begin
  const Depth = Frames.Count;
  if not FHtmlOpeningCounts.ContainsKey(OpeningKey(Name, Depth)) then
    Exit;

  for var Index := FHtmlOpenings.Count - 1 downto 0 do
  begin
    const Opening = FHtmlOpenings[Index];
    const IsMatch = ((Opening.FrameDepth = Depth) and (Opening.Name = Name));
    if not IsMatch then
      Continue;

    CloseHtmlOpeningsFrom(Atoms, Index + 1);
    RemoveHtmlOpening(Index);

    var Frame := Frames[Depth - 1];
    Frame.Style := Opening.Saved;
    Frames[Depth - 1] := Frame;

    if Opening.IsQuote then
      AppendClosingQuotationMark(Atoms, Opening.Saved, Child, 0);
    Exit;
  end;
end;

// Tags left open inside a container end where the container ends, as a browser
// closes them at the end of a paragraph.
procedure TInlineAtomCollector.CloseHtmlOpeningsDeeperThan(const Atoms: TList<TInlineAtom>;
  const FrameDepth: Integer);
begin
  var FirstDeeper := FHtmlOpenings.Count;
  while (FirstDeeper > 0) and (FHtmlOpenings[FirstDeeper - 1].FrameDepth > FrameDepth) do
  begin
    Dec(FirstDeeper);
  end;

  CloseHtmlOpeningsFrom(Atoms, FirstDeeper);
end;

// Closes the openings from Index on, the innermost first, so a quote inside a
// quote puts its closing mark before the one around it.
procedure TInlineAtomCollector.CloseHtmlOpeningsFrom(const Atoms: TList<TInlineAtom>; const Index: Integer);
begin
  while FHtmlOpenings.Count > Index do
  begin
    const Opening = FHtmlOpenings.Last;
    RemoveHtmlOpening(FHtmlOpenings.Count - 1);

    if Opening.IsQuote then
      AppendImpliedClosingQuotationMark(Atoms, Opening.Saved);
  end;
end;

// A quote without its own closing tag has no source for its closing mark, so
// the mark stands for the place right after what comes before it: a selection
// that starts or ends on the mark copies the markdown up to that place. A hard
// break has no source, so the search goes on before it; with no source at all
// the mark still shows.
procedure TInlineAtomCollector.AppendImpliedClosingQuotationMark(const Atoms: TList<TInlineAtom>;
  const Style: TInlineStyle);
begin
  for var Index := Atoms.Count - 1 downto 0 do
  begin
    const Previous = Atoms[Index];
    const HasSource = (Previous.SourceNode <> nil);
    if not HasSource then
      Continue;

    const PreviousEnd = Previous.StartOffset + Length(Previous.Text);
    AppendClosingQuotationMark(Atoms, Style, Previous.SourceNode, PreviousEnd);
    Exit;
  end;

  AppendClosingQuotationMark(Atoms, Style, nil, 0);
end;

procedure TInlineAtomCollector.AppendClosingQuotationMark(const Atoms: TList<TInlineAtom>; const Style: TInlineStyle;
  const Source: IMarkdownNode; const SourceOffset: Integer);
begin
  const ClosingMark = ClosingQuotationMarks[QuoteDepth];
  AppendTextAtoms(Atoms, ClosingMark, Style, Source, SourceOffset);
end;

function TInlineAtomCollector.StyledBy(const Tag: TInlineHtmlTag; const Style: TInlineStyle): TInlineStyle;
begin
  Result := Style;
  const Ascent = FMeasurer.Baseline(Style.Font);

  case Tag.Effect of
    TInlineHtmlEffect.Bold:
      Result.Font.Bold := True;
    TInlineHtmlEffect.Italic:
      Result.Font.Italic := True;
    TInlineHtmlEffect.Code:
      begin
        Result.Font := FTheme.CodeFont;
        Result.CodeSpan := True;
      end;
    TInlineHtmlEffect.Strikethrough:
      Result.Font.Strikeout := True;
    TInlineHtmlEffect.Underline:
      Result.Font.Underline := True;
    TInlineHtmlEffect.Subscript:
      begin
        Result.Font.Size := Style.Font.Size * ScriptScale;
        Result.BaselineShift := Style.BaselineShift - Ascent * SubscriptDrop;
      end;
    TInlineHtmlEffect.Superscript:
      begin
        Result.Font.Size := Style.Font.Size * ScriptScale;
        Result.BaselineShift := Style.BaselineShift + Ascent * SuperscriptRise;
      end;
    TInlineHtmlEffect.Small:
      Result.Font.Size := Style.Font.Size * SmallScale;
    TInlineHtmlEffect.Mark:
      Result.Highlight := FTheme.MarkBackgroundColor;
    TInlineHtmlEffect.Quote:
      // Only the marks around it set a quote apart; its text keeps the style.
      Exit;
    TInlineHtmlEffect.Link:
      begin
        // An anchor without href only marks a place; its text stays as it is.
        if Tag.Href = '' then
          Exit;

        Result.Font.Underline := True;
        Result.Color := FTheme.LinkColor;
        Result.Attribution := TMarkdownLinkNode.Create(TMarkdownNodeKind.Link, Tag.Href, '');
      end;
  else
    raise EMarkdownError.CreateFmt('Unhandled inline HTML effect: %d', [Ord(Tag.Effect)]);
  end;
end;

class procedure TInlineAtomCollector.PushStyledFrame(const Frames: TList<TInlineFrame>; const Node: IMarkdownNode;
  const Style: TInlineStyle);
begin
  var Frame := Default(TInlineFrame);
  Frame.Node := Node;
  Frame.ChildIndex := 0;
  Frame.Style := Style;

  Frames.Add(Frame);
end;

class function TInlineAtomCollector.CollectPlainText(const Node: IMarkdownNode): string;
begin
  const Builder = TStringBuilder.Create;
  try
    const Pending = TList<IMarkdownNode>.Create;
    try
      for var Index := Node.ChildCount - 1 downto 0 do
      begin
        Pending.Add(Node.Children[Index]);
      end;

      while Pending.Count > 0 do
      begin
        const LastIndex = Pending.Count - 1;
        const Current = Pending[LastIndex];
        Pending.Delete(LastIndex);

        var Text: IMarkdownText;
        const IsText = Supports(Current, IMarkdownText, Text);
        if IsText then
          Builder.Append(Text.Literal);

        for var Index := Current.ChildCount - 1 downto 0 do
        begin
          Pending.Add(Current.Children[Index]);
        end;
      end;
    finally
      Pending.Free;
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TLayoutWorker.SplitCodeLines(const Literal: string): TArray<string>;
begin
  Result := Literal.Split([LineFeed]);

  const HasTrailingEmptyLine = (Length(Result) > 0) and (Result[High(Result)] = '');
  if HasTrailingEmptyLine then
    SetLength(Result, Length(Result) - 1);
end;

class function TLayoutWorker.ShiftedItem(const Item: IDisplayItem; const DeltaX, DeltaY: Single): IDisplayItem;
begin
  var Shift: IDisplayItemShift;
  const CanShift = Supports(Item, IDisplayItemShift, Shift);
  if not CanShift then
    raise EMarkdownError.Create('Display item does not support shifting');

  Result := Shift.Shifted(DeltaX, DeltaY);
end;

constructor TLayoutBlockContext.Create(const Environment: TLayoutEnvironment; const Width: Single;
  const Items: TList<IDisplayItem>; const Node: IMarkdownNode);
begin
  inherited Create;

  FEnvironment := Environment;
  FWidth       := Width;
  FItems       := Items;
  FNode        := Node;
end;

// An override that fails inside the nested document fails the block around it,
// which then falls back as any failed override does. Each call gets a scope of
// its own, so two columns with the same section open and close apart.
function TLayoutBlockContext.LayoutNested(const Document: IMarkdownDocument; const Width: Single): IMarkdownDisplayList;
begin
  Inc(FNestedCount);
  const KeyScope = FEnvironment.NestedScopes.RecordNestedScope(FNode, FNestedCount);

  var Nested := FEnvironment;
  Nested.ExtensionErrors := nil;
  Result := TLayoutWorker.LayoutDocument(Document, Width, Nested, KeyScope);
end;

procedure TLayoutBlockContext.AppendNested(const DisplayList: IMarkdownDisplayList; const Left, Top: Single);
begin
  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    const Item = DisplayList.Items[Index];
    FItems.Add(TLayoutWorker.ShiftedItem(Item, Left, Top));
  end;
end;

function TLayoutBlockContext.GetMeasurer: ITextMeasurer;
begin
  Result := FEnvironment.Measurer;
end;

function TLayoutBlockContext.GetTheme: TMarkdownTheme;
begin
  Result := FEnvironment.Theme;
end;

function TLayoutBlockContext.GetWidth: Single;
begin
  Result := FWidth;
end;

function TLayoutBlockContext.GetImageSizes: IMarkdownImageSizeProvider;
begin
  Result := FEnvironment.ImageSizes;
end;

function TLayoutBlockContext.GetExtensionData: IMarkdownExtensionData;
begin
  Result := FEnvironment.ExtensionData;
end;

function TLayoutBlockContext.GetCanvas: IExtensionCanvas;
begin
  if FCanvas = nil then
    FCanvas := TDisplayListExtensionCanvas.Create(FEnvironment.Measurer, FItems, FNode);

  Result := FCanvas;
end;

class function TTextRunJoins.Stronger(const First, Second: TDisplayTextJoin): TDisplayTextJoin;
begin
  if Ord(First) >= Ord(Second) then
    Result := First
  else
    Result := Second;
end;

class function TTextRunJoins.FirstRunIndex(const Items: TList<IDisplayItem>; const FromIndex: Integer): Integer;
begin
  for var Index := FromIndex to Items.Count - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsCopiedRun = (Supports(Items[Index], IDisplayTextRun, Run) and (Run.Role <> TDisplayTextRunRole.Drawing));
    if IsCopiedRun then
    begin
      Result := Index;
      Exit;
    end;
  end;

  Result := -1;
end;

class procedure TTextRunJoins.JoinRunAt(const Items: TList<IDisplayItem>; const Index: Integer;
  const Join: TDisplayTextJoin; const IndentLevel: Integer);
begin
  const Run = Items[Index] as IDisplayTextRun;
  Items[Index] := Run.Joined(Join, IndentLevel);
end;

class procedure TTextRunJoins.JoinFirstRun(const Items: TList<IDisplayItem>; const FromIndex: Integer;
  const Join: TDisplayTextJoin);
begin
  const RunIndex = FirstRunIndex(Items, FromIndex);
  if RunIndex >= 0 then
    JoinRunAt(Items, RunIndex, Join, 0);
end;

constructor TInlineWrapper.Create(const Measurer: ITextMeasurer; const Items: TList<IDisplayItem>;
  const Left, Top, AvailableWidth: Single; const BaseFont: TMarkdownFontStyle;
  const CodeSpanBackground: TLayoutColor);
begin
  inherited Create;

  FMeasurer := Measurer;
  FItems := Items;
  FLeft := Left;
  FStartTop := Top;
  FLineTop := Top;
  FAvailableWidth := AvailableWidth;
  FBaseFont := BaseFont;
  FCodeSpanBackground := CodeSpanBackground;
  FCommitted := TList<TInlineAtom>.Create;
  FPending := TList<TInlineAtom>.Create;
end;

destructor TInlineWrapper.Destroy;
begin
  FPending.Free;
  FCommitted.Free;

  inherited Destroy;
end;

procedure TInlineWrapper.AddAtom(const Atom: TInlineAtom);
begin
  case Atom.Kind of
    TInlineAtomKind.SpaceToken:
      begin
        const LineIsEmpty = (FCommitted.Count = 0);
        if not LineIsEmpty then
        begin
          FPending.Add(Atom);
          FPendingWidth := FPendingWidth + Atom.Width;
        end;
      end;
    TInlineAtomKind.HardBreakToken:
      FlushLine(TDisplayTextJoin.HardBreak);
  else
    AddWordLike(Atom);
  end;
end;

function TInlineWrapper.Finish: Single;
begin
  const HasOpenLine = (FCommitted.Count > 0);
  if HasOpenLine then
    FlushLine(TDisplayTextJoin.None);

  Result := FLineTop - FStartTop;
end;

procedure TInlineWrapper.AddWordLike(const Atom: TInlineAtom);
begin
  const Fits = (FLineWidth + FPendingWidth + Atom.Width <= FAvailableWidth + FitEpsilon);
  if Fits then
  begin
    CommitPending;
    CommitAtom(Atom);
    Exit;
  end;

  const HasContent = (FCommitted.Count > 0);
  if HasContent then
    FlushLine(WrapJoin);

  const NeedsForceBreak = (Atom.Kind = TInlineAtomKind.WordToken) and (Atom.Width > FAvailableWidth + FitEpsilon);
  if NeedsForceBreak then
    ForceBreakWord(Atom)
  else
    CommitAtom(Atom);
end;

procedure TInlineWrapper.ForceBreakWord(const Atom: TInlineAtom);
begin
  var Rest := Atom.Text;
  var RestOffset := Atom.StartOffset;

  while Rest <> '' do
  begin
    const FitCount = MaxCharsFitting(Rest, Atom.Font);

    var Chunk := Atom;
    Chunk.Text := Copy(Rest, 1, FitCount);
    Chunk.StartOffset := RestOffset;
    Chunk.Width := FMeasurer.MeasureText(Chunk.Text, Atom.Font).Width;
    CommitAtom(Chunk);

    RestOffset := RestOffset + FitCount;
    Rest := Copy(Rest, FitCount + 1, Length(Rest));
    if Rest <> '' then
      FlushLine(TDisplayTextJoin.Adjacent);
  end;
end;

function TInlineWrapper.MaxCharsFitting(const Text: string; const Font: TMarkdownFontStyle): Integer;
begin
  Result := 1;

  for var CharCount := 2 to Length(Text) do
  begin
    const Prefix = Copy(Text, 1, CharCount);
    const PrefixSize = FMeasurer.MeasureText(Prefix, Font);
    const PrefixFits = (PrefixSize.Width <= FAvailableWidth + FitEpsilon);
    if not PrefixFits then
      Exit;

    Result := CharCount;
  end;
end;

procedure TInlineWrapper.CommitPending;
begin
  FCommitted.AddRange(FPending);

  FLineWidth := FLineWidth + FPendingWidth;
  FPending.Clear;
  FPendingWidth := 0;
end;

procedure TInlineWrapper.CommitAtom(const Atom: TInlineAtom);
begin
  FCommitted.Add(Atom);
  FLineWidth := FLineWidth + Atom.Width;
end;

// A line ends where the next word does not fit, or at a hard break, which
// copies as a line break.
procedure TInlineWrapper.FlushLine(const NextLineJoin: TDisplayTextJoin);
begin
  const Advance = LineAdvance;

  EmitLineItems;

  FLineJoin := NextLineJoin;
  FLineTop := FLineTop + Advance;
  FCommitted.Clear;
  FPending.Clear;
  FLineWidth := 0;
  FPendingWidth := 0;
end;

// A wrap at a space copies as that space. Where the line breaks between two
// pieces that touch in the source, a bracket and a code span for instance,
// nothing stands between them.
function TInlineWrapper.WrapJoin: TDisplayTextJoin;
begin
  const WrapsAtSpace = (FPending.Count > 0);
  if WrapsAtSpace then
    Result := TDisplayTextJoin.Space
  else
    Result := TDisplayTextJoin.Adjacent;
end;

// Text and formulas share one baseline: the line rises as far as the tallest
// ascent and drops as far as the deepest descent. Images keep sitting at the
// top of the line and only stretch it.
procedure TInlineWrapper.MeasureLine(out MaxAscent, MaxDescent, MaxImageHeight: Single);
begin
  MaxAscent := 0;
  MaxDescent := 0;
  MaxImageHeight := 0;

  for var Atom in FCommitted do
  begin
    case Atom.Kind of
      TInlineAtomKind.WordToken, TInlineAtomKind.SpaceToken:
        begin
          const Ascent = FMeasurer.Baseline(Atom.Font) + Atom.BaselineShift;
          MaxAscent := Max(MaxAscent, Ascent);
          MaxDescent := Max(MaxDescent, FMeasurer.LineHeight(Atom.Font) - Ascent);
        end;
      // A formula is at least as tall as a line of text: a small one such as
      // $m$ alone on a line or in a table cell must not lower the line.
      TInlineAtomKind.MathToken:
        begin
          const TextAscent = FMeasurer.Baseline(FBaseFont);
          MaxAscent := Max(MaxAscent, Max(Atom.Ascent, TextAscent));
          MaxDescent := Max(MaxDescent, Max(Atom.Descent, FMeasurer.LineHeight(FBaseFont) - TextAscent));
        end;
      TInlineAtomKind.ImageToken:
        MaxImageHeight := Max(MaxImageHeight, Atom.Height);
    else
      raise EMarkdownError.CreateFmt('Unhandled inline atom kind: %d', [Ord(Atom.Kind)]);
    end;
  end;

  const HasBaselineContent = (MaxAscent > 0) or (MaxDescent > 0);
  if not HasBaselineContent then
  begin
    MaxAscent := FMeasurer.Baseline(FBaseFont);
    MaxDescent := FMeasurer.LineHeight(FBaseFont) - MaxAscent;
  end;
end;

function TInlineWrapper.LineAdvance: Single;
begin
  var MaxAscent, MaxDescent, MaxImageHeight: Single;
  MeasureLine(MaxAscent, MaxDescent, MaxImageHeight);

  Result := Max(MaxAscent + MaxDescent, MaxImageHeight);
end;

function TInlineWrapper.LineBaseline: Single;
begin
  var MaxAscent, MaxDescent, MaxImageHeight: Single;
  MeasureLine(MaxAscent, MaxDescent, MaxImageHeight);

  Result := MaxAscent;
end;

procedure TInlineWrapper.EmitLineItems;
begin
  FCursor := FLeft;
  FGroupOpen := False;
  FLineBaseline := LineBaseline;

  for var Atom in FCommitted do
  begin
    EmitLineAtom(Atom);
  end;

  CloseGroup;
end;

procedure TInlineWrapper.EmitLineAtom(const Atom: TInlineAtom);
begin
  case Atom.Kind of
    TInlineAtomKind.SpaceToken:
      // A space at the start of a wrapped line is dropped. One that follows a
      // run it does not belong to, the space after a link or a strikethrough,
      // starts its own run: drawn inside the other it would carry that run's
      // underline or its line through, and answer for it when asked what sits
      // under the pointer. After an image or a formula no run is open, yet the
      // space is still part of the line.
      if FGroupOpen then
      begin
        if SameRunStyle(Atom) then
        begin
          AppendToGroup(Atom);
        end
        else
        begin
          CloseGroup;
          OpenGroup(Atom);
        end;
      end
      else
      begin
        const FollowsContent = (FCursor > FLeft);
        if FollowsContent then
          OpenGroup(Atom);
      end;
    TInlineAtomKind.WordToken:
      begin
        const Joins = FGroupOpen and SameRunStyle(Atom);
        if Joins then
        begin
          AppendToGroup(Atom);
        end
        else
        begin
          CloseGroup;
          OpenGroup(Atom);
        end;
      end;
    TInlineAtomKind.ImageToken:
      begin
        CloseGroup;
        EmitImageItem(Atom);
      end;
    TInlineAtomKind.MathToken:
      begin
        CloseGroup;
        EmitMathItem(Atom);
      end;
  else
    raise EMarkdownError.CreateFmt('Unhandled inline atom kind: %d', [Ord(Atom.Kind)]);
  end;
end;

procedure TInlineWrapper.OpenGroup(const Atom: TInlineAtom);
begin
  FGroupOpen := True;
  FGroupText := Atom.Text;
  FGroupWidth := Atom.Width;
  FGroupFont := Atom.Font;
  FGroupColor := Atom.Color;
  FGroupNode := Atom.Node;
  FGroupSourceNode := Atom.SourceNode;
  FGroupStartOffset := Atom.StartOffset;
  FGroupCodeSpan := Atom.CodeSpan;
  FGroupBaselineShift := Atom.BaselineShift;
  FGroupHighlight := Atom.Highlight;
end;

procedure TInlineWrapper.AppendToGroup(const Atom: TInlineAtom);
begin
  FGroupText := FGroupText + Atom.Text;
  FGroupWidth := FGroupWidth + Atom.Width;
end;

procedure TInlineWrapper.CloseGroup;
begin
  if not FGroupOpen then
    Exit;

  const RunBaseline = FMeasurer.Baseline(FGroupFont);
  const RunHeight = FMeasurer.LineHeight(FGroupFont);
  const Top = FLineTop + (FLineBaseline - RunBaseline - FGroupBaselineShift);
  const Bounds = TLayoutRectF.Create(FCursor, Top, FCursor + FGroupWidth, Top + RunHeight);

  if FGroupCodeSpan then
    EmitCodeSpanChip(Bounds);

  const IsMarked = (FGroupHighlight <> 0);
  if IsMarked then
    FItems.Add(TDisplayRectangle.Create(Bounds, FGroupNode, FGroupHighlight, 0, 0));

  const Run: IDisplayTextRun = TDisplayTextRun.Create(Bounds, FGroupNode, FGroupText, FGroupFont, FGroupColor,
    RunBaseline, FGroupStartOffset, TDisplayTextRunRole.Text, FGroupSourceNode);
  FItems.Add(TakeLineJoin(Run));

  FCursor := FCursor + FGroupWidth;
  FGroupOpen := False;
end;

procedure TInlineWrapper.EmitCodeSpanChip(const RunBounds: TLayoutRectF);
begin
  const ChipBounds = TLayoutRectF.Create(RunBounds.Left - CodeSpanChipPadding, RunBounds.Top,
    RunBounds.Right + CodeSpanChipPadding, RunBounds.Bottom);

  FItems.Add(TDisplayRectangle.Create(ChipBounds, FGroupNode, FCodeSpanBackground, 0, 0));
end;

function TInlineWrapper.SameRunStyle(const Atom: TInlineAtom): Boolean;
begin
  Result := FGroupFont.Equals(Atom.Font) and (FGroupColor = Atom.Color) and (FGroupNode = Atom.Node) and
    (FGroupSourceNode = Atom.SourceNode) and (FGroupCodeSpan = Atom.CodeSpan) and
    (FGroupBaselineShift = Atom.BaselineShift) and (FGroupHighlight = Atom.Highlight);
end;

function TMarkdownFontStyleHelper.Equals(const Other: TMarkdownFontStyle): Boolean;
begin
  Result := (Self.FamilyName = Other.FamilyName) and (Self.Size = Other.Size) and (Self.Bold = Other.Bold) and
    (Self.Italic = Other.Italic) and (Self.Underline = Other.Underline) and (Self.Strikeout = Other.Strikeout);
end;

procedure TInlineWrapper.EmitImageItem(const Atom: TInlineAtom);
begin
  const Bounds = TLayoutRectF.Create(FCursor, FLineTop, FCursor + Atom.Width, FLineTop + Atom.Height);
  FItems.Add(TDisplayImage.Create(Bounds, Atom.Node, Atom.Source, Atom.AltText));

  FCursor := FCursor + Atom.Width;
end;

procedure TInlineWrapper.EmitMathItem(const Atom: TInlineAtom);
begin
  const Canvas: IExtensionCanvas = TDisplayListExtensionCanvas.Create(FMeasurer, FItems, Atom.Node,
    TDisplayTextRunRole.Drawing, Atom.SourceNode);
  const FirstItem = FItems.Count;
  Atom.Formula.Draw(Canvas, FCursor, FLineTop + FLineBaseline);
  JoinMathGlyphs(FirstItem);
  EmitMathSource(Atom);

  FCursor := FCursor + Atom.Width;
end;

// The source run carries the font of the text around it and sits exactly
// where a text run in that font would, which is how the viewer tells one
// line from the next when it copies a selection.
procedure TInlineWrapper.EmitMathSource(const Atom: TInlineAtom);
begin
  const RunBaseline = FMeasurer.Baseline(Atom.Font);
  const Top = FLineTop + (FLineBaseline - RunBaseline);
  const Bounds = TLayoutRectF.Create(FCursor, Top, FCursor + Atom.Width, Top + FMeasurer.LineHeight(Atom.Font));
  const Run: IDisplayTextRun = TDisplayTextRun.Create(Bounds, Atom.Node, Atom.Text, Atom.Font, Atom.Color,
    RunBaseline, 0, TDisplayTextRunRole.Source, Atom.SourceNode);
  FItems.Add(TakeLineJoin(Run));
end;

// The first glyph of a formula carries how the line began; the glyphs after
// it follow on directly, raised or lowered as they may be.
procedure TInlineWrapper.JoinMathGlyphs(const FirstItem: Integer);
begin
  for var Index := FirstItem to FItems.Count - 1 do
  begin
    var Run: IDisplayTextRun;
    const IsGlyph = (Supports(FItems[Index], IDisplayTextRun, Run) and (Run.Role = TDisplayTextRunRole.Formula));
    if IsGlyph then
      FItems[Index] := TakeLineJoin(Run);
  end;
end;

// The first run of a line carries how the line began; the runs after it on
// the same line follow on directly.
function TInlineWrapper.TakeLineJoin(const Run: IDisplayTextRun): IDisplayTextRun;
begin
  if FLineJoin = TDisplayTextJoin.None then
    Result := Run
  else
    Result := Run.Joined(FLineJoin, 0);

  FLineJoin := TDisplayTextJoin.Adjacent;
end;

end.

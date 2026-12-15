unit Markdown4D.Layout.Pagination;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.Generics.Collections,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Layout.DisplayList;

type
  // One printed page: the stretch of the laid-out document from Top to Bottom.
  TMarkdownPageSpan = record
    Top: Single;
    Bottom: Single;
    class function Create(const Top, Bottom: Single): TMarkdownPageSpan; static;
    function Height: Single;
  end;

  // Splits a laid-out document into pages, moving a line of text, an image or
  // a scrolling formula that does not fit to the next page whole. Where it
  // can, it also keeps a diagram or chart in one piece and a heading together
  // with the first line after it. A piece taller than a page, or one that
  // only blank space comes before on its page, is cut where it must.
  TMarkdownPagination = class
  private
    type
      // Hard zones are cut only when one alone is taller than a page or
      // moving it on would leave a page blank; soft zones are kept whole only
      // when they fit on a page.
      TZoneStrength = (Hard, Soft);

      TZone = record
        Top: Single;
        Bottom: Single;
        Strength: TZoneStrength;
        class function Create(const Top, Bottom: Single; const Strength: TZoneStrength): TZone; static;
        function Height: Single;
        function Contains(const Y: Single): Boolean;
      end;
    var
      FDisplayList: IMarkdownDisplayList;
      FZones: TList<TZone>;
    procedure CollectItemZones;
    procedure CollectBlockZones(const Document: IMarkdownDocument);
    procedure AddZone(const Top, Bottom: Single; const Strength: TZoneStrength);
    function BlockDrawsShapes(const Block: TLayoutBlockInfo): Boolean;
    function IsDrawnByExtension(const Document: IMarkdownDocument; const BlockIndex: Integer): Boolean;
    function IsHeadingBlock(const Document: IMarkdownDocument; const BlockIndex: Integer): Boolean;
    function TryGetBlockNode(const Document: IMarkdownDocument; const BlockIndex: Integer;
                             out Node: IMarkdownNode): Boolean;
    function TryGetFirstLineBottom(const BlockIndex: Integer; out Bottom: Single): Boolean;
    function NextVisibleBlock(const BlockIndex: Integer): Integer;
    function CanCutAt(const Y, PageTop, AvailableHeight: Single; out ZoneTop: Single): Boolean;
    function HasContentBetween(const Top, Bottom: Single): Boolean;
    class function KeepsTogether(const Kind: TDisplayItemKind): Boolean; static;
    class function DrawsShape(const Kind: TDisplayItemKind): Boolean; static;

  public
    // Document is the document the display list was laid out from; it tells
    // which blocks are headings. Nil leaves headings free to end a page.
    constructor Create(const DisplayList: IMarkdownDisplayList; const Document: IMarkdownDocument = nil);
    destructor Destroy; override;
    // Where the page that starts at Top ends when it holds at most
    // AvailableHeight: the lowest cut that leaves every line whole, or the
    // end of the document when the rest fits.
    function NextPageBottom(const Top, AvailableHeight: Single): Single;
    // The whole document cut into pages of PageHeight each.
    function Pages(const PageHeight: Single): TArray<TMarkdownPageSpan>;
    function ContentHeight: Single;
  end;

implementation

uses
  System.Math,
  Markdown4D.Defines,
  Markdown4D.Layout.BlockOverride;

const
  InvalidPageHeightMessage = 'Page height must be greater than zero: %g';
  UnhandledItemKindMessage = 'Unhandled display item kind: %d';

{ TMarkdownPageSpan }

class function TMarkdownPageSpan.Create(const Top, Bottom: Single): TMarkdownPageSpan;
begin
  Result.Top := Top;
  Result.Bottom := Bottom;
end;

function TMarkdownPageSpan.Height: Single;
begin
  Result := Bottom - Top;
end;

{ TMarkdownPagination.TZone }

class function TMarkdownPagination.TZone.Create(const Top, Bottom: Single; const Strength: TZoneStrength): TZone;
begin
  Result.Top := Top;
  Result.Bottom := Bottom;
  Result.Strength := Strength;
end;

function TMarkdownPagination.TZone.Height: Single;
begin
  Result := Bottom - Top;
end;

function TMarkdownPagination.TZone.Contains(const Y: Single): Boolean;
begin
  Result := (Y > Top) and (Y < Bottom);
end;

{ TMarkdownPagination }

constructor TMarkdownPagination.Create(const DisplayList: IMarkdownDisplayList; const Document: IMarkdownDocument);
begin
  inherited Create;

  FDisplayList := DisplayList;
  FZones := TList<TZone>.Create;

  if FDisplayList = nil then
    Exit;

  CollectItemZones;
  CollectBlockZones(Document);
end;

destructor TMarkdownPagination.Destroy;
begin
  FZones.Free;

  inherited Destroy;
end;

function TMarkdownPagination.ContentHeight: Single;
begin
  if FDisplayList = nil then
  begin
    Result := 0;
    Exit;
  end;

  Result := FDisplayList.Height;
end;

function TMarkdownPagination.Pages(const PageHeight: Single): TArray<TMarkdownPageSpan>;
begin
  if PageHeight <= 0 then
    raise EMarkdownError.CreateFmt(InvalidPageHeightMessage, [PageHeight]);

  Result := [];

  var Top: Single := 0;
  repeat
    const Bottom = NextPageBottom(Top, PageHeight);
    Result := Result + [TMarkdownPageSpan.Create(Top, Bottom)];
    Top := Bottom;
  until Top >= ContentHeight;
end;

function TMarkdownPagination.NextPageBottom(const Top, AvailableHeight: Single): Single;
begin
  if AvailableHeight <= 0 then
    raise EMarkdownError.CreateFmt(InvalidPageHeightMessage, [AvailableHeight]);

  const Limit = Top + AvailableHeight;
  if Limit >= ContentHeight then
  begin
    Result := ContentHeight;
    Exit;
  end;

  // Moving the cut up to the top of the zone it falls into can land it in
  // another zone, so repeat until it rests in a gap. Every step moves it up
  // and stays below Top, so the loop ends.
  Result := Limit;
  var ZoneTop: Single;
  while not CanCutAt(Result, Top, AvailableHeight, ZoneTop) do
  begin
    Result := ZoneTop;
  end;
end;

function TMarkdownPagination.CanCutAt(const Y, PageTop, AvailableHeight: Single; out ZoneTop: Single): Boolean;
begin
  ZoneTop := Y;

  for var Zone in FZones do
  begin
    if not Zone.Contains(Y) then
      Continue;

    // A zone that begins at or above the top of the page cannot be moved to
    // the next page whole; it is taller than the room there is.
    const StartsOnPage = (Zone.Top > PageTop);
    if not StartsOnPage then
      Continue;

    // Moving a zone off a page that holds nothing above it but a gap would
    // leave that page blank, whether or not the zone fits on the next one.
    if not HasContentBetween(PageTop, Zone.Top) then
      Continue;

    // A hard zone taller than a page is cut on whichever page it starts; it
    // is moved to the next one only to start there at the top.
    const FitsOnPage = (Zone.Height <= AvailableHeight);
    const IsKeptWhole = FitsOnPage or (Zone.Strength = TZoneStrength.Hard);
    if not IsKeptWhole then
      Continue;

    ZoneTop := Min(ZoneTop, Zone.Top);
  end;

  Result := (ZoneTop = Y);
end;

// Hard zones are where the lines, images and other pieces lie; soft zones
// only group them and can reach into the gap.
function TMarkdownPagination.HasContentBetween(const Top, Bottom: Single): Boolean;
begin
  Result := False;

  for var Zone in FZones do
  begin
    const IsContentBetween = (Zone.Strength = TZoneStrength.Hard) and (Zone.Bottom > Top) and (Zone.Top < Bottom);
    if IsContentBetween then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

procedure TMarkdownPagination.CollectItemZones;
begin
  var Index := 0;
  while Index < FDisplayList.ItemCount do
  begin
    const Item = FDisplayList.Items[Index];

    if KeepsTogether(Item.Kind) then
      AddZone(Item.Bounds.Top, Item.Bounds.Bottom, TZoneStrength.Hard);

    // The content of a scroller lies inside its band, which is one zone.
    if Item.Kind = TDisplayItemKind.Scroller then
      Index := Index + (Item as IDisplayScroller).ItemCount;

    Inc(Index);
  end;
end;

procedure TMarkdownPagination.CollectBlockZones(const Document: IMarkdownDocument);
begin
  for var BlockIndex := 0 to FDisplayList.BlockCount - 1 do
  begin
    const Block = FDisplayList.BlockInfos[BlockIndex];
    if Block.ItemCount = 0 then
      Continue;

    const IsPicture = BlockDrawsShapes(Block) or IsDrawnByExtension(Document, BlockIndex);
    if IsPicture then
      AddZone(Block.Top, Block.Top + Block.Height, TZoneStrength.Soft);

    if not IsHeadingBlock(Document, BlockIndex) then
      Continue;

    var FirstLineBottom: Single;
    if TryGetFirstLineBottom(NextVisibleBlock(BlockIndex), FirstLineBottom) then
      AddZone(Block.Top, FirstLineBottom, TZoneStrength.Soft);
  end;
end;

procedure TMarkdownPagination.AddZone(const Top, Bottom: Single; const Strength: TZoneStrength);
begin
  if Bottom <= Top then
    Exit;

  FZones.Add(TZone.Create(Top, Bottom, Strength));
end;

function TMarkdownPagination.BlockDrawsShapes(const Block: TLayoutBlockInfo): Boolean;
begin
  Result := False;

  const LastIndex = Min(Block.FirstItemIndex + Block.ItemCount, FDisplayList.ItemCount) - 1;
  for var Index := Block.FirstItemIndex to LastIndex do
  begin
    if DrawsShape(FDisplayList.Items[Index].Kind) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

// A chart or a diagram an extension draws in place of the block, even one
// made of rectangles and lines only.
function TMarkdownPagination.IsDrawnByExtension(const Document: IMarkdownDocument; const BlockIndex: Integer): Boolean;
begin
  var Node: IMarkdownNode;
  var Handler: ILayoutBlockOverride;
  Result := TryGetBlockNode(Document, BlockIndex, Node) and TLayoutBlockOverrideRegistry.TryFind(Node, Handler);
end;

function TMarkdownPagination.IsHeadingBlock(const Document: IMarkdownDocument; const BlockIndex: Integer): Boolean;
begin
  var Node: IMarkdownNode;
  Result := TryGetBlockNode(Document, BlockIndex, Node) and (Node.Kind = TMarkdownNodeKind.Heading);
end;

// The blocks of a display list are the top-level children of the document it
// was laid out from, one for one; a document of another shape says nothing.
function TMarkdownPagination.TryGetBlockNode(const Document: IMarkdownDocument; const BlockIndex: Integer;
  out Node: IMarkdownNode): Boolean;
begin
  Node := nil;

  Result := (Document <> nil) and (Document.ChildCount = FDisplayList.BlockCount);
  if Result then
    Node := Document.Children[BlockIndex];
end;

function TMarkdownPagination.NextVisibleBlock(const BlockIndex: Integer): Integer;
begin
  Result := BlockIndex + 1;
  while (Result < FDisplayList.BlockCount) and (FDisplayList.BlockInfos[Result].ItemCount = 0) do
  begin
    Inc(Result);
  end;
end;

function TMarkdownPagination.TryGetFirstLineBottom(const BlockIndex: Integer; out Bottom: Single): Boolean;
begin
  Bottom := 0;

  Result := (BlockIndex < FDisplayList.BlockCount);
  if not Result then
    Exit;

  const Block = FDisplayList.BlockInfos[BlockIndex];
  Bottom := Block.Top + Block.Height;

  var FirstTop := Bottom;
  const LastIndex = Min(Block.FirstItemIndex + Block.ItemCount, FDisplayList.ItemCount) - 1;
  for var Index := Block.FirstItemIndex to LastIndex do
  begin
    const Item = FDisplayList.Items[Index];
    const IsEarlierLine = KeepsTogether(Item.Kind) and (Item.Bounds.Top < FirstTop);
    if IsEarlierLine then
    begin
      FirstTop := Item.Bounds.Top;
      Bottom := Item.Bounds.Bottom;
    end;
  end;
end;

class function TMarkdownPagination.KeepsTogether(const Kind: TDisplayItemKind): Boolean;
begin
  case Kind of
    TDisplayItemKind.TextRun,
    TDisplayItemKind.Image,
    TDisplayItemKind.Checkbox,
    TDisplayItemKind.Disclosure,
    TDisplayItemKind.Scroller:
      Result := True;
    TDisplayItemKind.Rectangle,
    TDisplayItemKind.Line,
    TDisplayItemKind.Wedge,
    TDisplayItemKind.Polygon:
      Result := False;
  else
    raise EMarkdownError.CreateFmt(UnhandledItemKindMessage, [Ord(Kind)]);
  end;
end;

class function TMarkdownPagination.DrawsShape(const Kind: TDisplayItemKind): Boolean;
begin
  Result := (Kind = TDisplayItemKind.Wedge) or (Kind = TDisplayItemKind.Polygon);
end;

end.

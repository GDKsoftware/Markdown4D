unit Markdown4D.Layout.HitTest;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Ast.Interfaces,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.DisplayList;

type
  TMarkdownTextHit = record
    Run: IDisplayTextRun;
    CharacterIndex: Integer;
  end;

  TMarkdownHitTester = class
  private
    class function NextIndex(const DisplayList: IMarkdownDisplayList; const Index: Integer;
      const Point: TLayoutPointF): Integer;
    class function NearestCharacterIndex(const Run: IDisplayTextRun; const Point: TLayoutPointF;
      const Measurer: ITextMeasurer): Integer;

  public
    class function TryFindLink(const DisplayList: IMarkdownDisplayList; const Point: TLayoutPointF;
      out Link: IMarkdownLink): Boolean;
    class function TryFindDisclosure(const DisplayList: IMarkdownDisplayList; const Point: TLayoutPointF;
      out Disclosure: IDisplayDisclosure): Boolean;
    class function TryFindTextPosition(const DisplayList: IMarkdownDisplayList; const Point: TLayoutPointF;
      const Measurer: ITextMeasurer; out Hit: TMarkdownTextHit): Boolean;
  end;

implementation

uses
  System.SysUtils;

class function TMarkdownHitTester.TryFindLink(const DisplayList: IMarkdownDisplayList; const Point: TLayoutPointF;
  out Link: IMarkdownLink): Boolean;
begin
  Link := nil;

  var Index := 0;
  while Index < DisplayList.ItemCount do
  begin
    const Item = DisplayList.Items[Index];
    const Node = Item.Node;
    const IsHit = Item.Bounds.Contains(Point) and (Node <> nil);
    Index := NextIndex(DisplayList, Index, Point);
    if not IsHit then
      Continue;

    const IsLinkNode = (Node.Kind = TMarkdownNodeKind.Link) or (Node.Kind = TMarkdownNodeKind.Autolink);
    const FoundLink = IsLinkNode and Supports(Node, IMarkdownLink, Link);
    if FoundLink then
    begin
      Result := True;
      Exit;
    end;
  end;

  Result := False;
end;

class function TMarkdownHitTester.TryFindDisclosure(const DisplayList: IMarkdownDisplayList;
  const Point: TLayoutPointF; out Disclosure: IDisplayDisclosure): Boolean;
begin
  Disclosure := nil;

  for var Index := 0 to DisplayList.ItemCount - 1 do
  begin
    const Item = DisplayList.Items[Index];
    const IsDisclosureHit = (Item.Kind = TDisplayItemKind.Disclosure) and Item.Bounds.Contains(Point) and
      Supports(Item, IDisplayDisclosure, Disclosure);
    if IsDisclosureHit then
    begin
      Result := True;
      Exit;
    end;
  end;

  Result := False;
end;

class function TMarkdownHitTester.TryFindTextPosition(const DisplayList: IMarkdownDisplayList;
  const Point: TLayoutPointF; const Measurer: ITextMeasurer; out Hit: TMarkdownTextHit): Boolean;
begin
  Hit := Default(TMarkdownTextHit);

  var Index := 0;
  while Index < DisplayList.ItemCount do
  begin
    var Run: IDisplayTextRun;
    const IsTextRunHit = Supports(DisplayList.Items[Index], IDisplayTextRun, Run) and
      (Run.Role <> TDisplayTextRunRole.Drawing) and Run.Bounds.Contains(Point);
    Index := NextIndex(DisplayList, Index, Point);
    if not IsTextRunHit then
      Continue;

    Hit.Run := Run;
    Hit.CharacterIndex := NearestCharacterIndex(Run, Point, Measurer);
    Result := True;
    Exit;
  end;

  Result := False;
end;

// The index to test after Index. The content of a scroller is drawn only
// inside its band, so with the point outside the band all of it is passed
// over: a link scrolled out of view does not answer the pointer.
class function TMarkdownHitTester.NextIndex(const DisplayList: IMarkdownDisplayList; const Index: Integer;
  const Point: TLayoutPointF): Integer;
begin
  Result := Index + 1;

  var Scroller: IDisplayScroller;
  const IsOutsideScroller = Supports(DisplayList.Items[Index], IDisplayScroller, Scroller) and
    not Scroller.Bounds.Contains(Point);
  if IsOutsideScroller then
    Result := Result + Scroller.ItemCount;
end;

class function TMarkdownHitTester.NearestCharacterIndex(const Run: IDisplayTextRun; const Point: TLayoutPointF;
  const Measurer: ITextMeasurer): Integer;
begin
  const LocalX = Point.X - Run.Bounds.Left;

  Result := 0;
  var BestDistance := Abs(LocalX);

  for var CharCount := 1 to Length(Run.Text) do
  begin
    const Prefix = Copy(Run.Text, 1, CharCount);
    const PrefixSize = Measurer.MeasureText(Prefix, Run.Font);
    const BoundaryX = PrefixSize.Width;
    const Distance = Abs(LocalX - BoundaryX);

    if Distance < BestDistance then
    begin
      BestDistance := Distance;
      Result := CharCount;
    end;
  end;
end;

end.

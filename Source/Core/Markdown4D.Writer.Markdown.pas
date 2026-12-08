unit Markdown4D.Writer.Markdown;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Markdown4D.Ast.Interfaces;

type
  TMarkdownWriter = class
  private
    type
      TWritePhase = (Enter, Leave);

      TWriteTask = record
        Node: IMarkdownNode;
        Parent: IMarkdownNode;
        Index: Integer;
        Phase: TWritePhase;
        WasTight: Boolean;
        Delimiter: string;
      end;

    const
      DeleteCharacter = #127;
      QuoteMarker = '>';
      QuoteContentPrefix = '> ';
      AlertMarkerFormat = '[!%s]';
      BulletMarker = '-';
      AlternateBulletMarker = '*';
      OrderedDelimiter = '.';
      AlternateOrderedDelimiter = ')';
      ThematicBreakText = '___';
      HeadingMarker = '#';
      SetextUnderlines: array[1..2] of string = ('===', '---');
      HardBreakMarker = '\';
      ImageMarker = '![';
      LinkMiddle = '](';
      WikiLinkFormat = '[[%s]]';
      WikiLinkHeadingFormat = '%s#%s';
      WikiLinkTextFormat = '%s|%s';
      TitleQuote = '"';
      TabEntity = '&#9;';
      NewlineEntity = '&#10;';
      CarriageReturnEntity = '&#13;';
      SpaceEntity = '&#32;';
      StrikethroughMarker = '~~';
      InlineMathMarker = '$';
      DisplayMathMarker = '$$';
      TaskCheckedText = '[x]';
      TaskUncheckedText = '[ ]';
      TablePipe = '|';
      EscapedPipe = '\|';
      PercentEncodedFormat = '%%%2.2X';
      OrderedMarkerFormat = '%d%s';
      TableDelimiterCells: array[TMarkdownTableColumnAlignment] of string = ('---', ':---', ':---:', '---:');
    var
      FOutput: TStringBuilder;
      FTasks: TStack<TWriteTask>;
      FPrefixes: TList<string>;
      FPrefix: string;
      FAtLineStart: Boolean;
      FPendingSpace: Boolean;
      FTight: Boolean;
      FInTable: Boolean;
      FLastDelimiter: Char;
      FOpenEmphasis: TStack<Char>;
      FListMarkers: TStack<Char>;
      FTableAlignments: TArray<TMarkdownTableColumnAlignment>;
    procedure Render(const Document: IMarkdownDocument);
    procedure EnterNode(const Task: TWriteTask);
    procedure LeaveNode(const Task: TWriteTask);
    procedure EnterParagraph(const Task: TWriteTask);
    procedure EnterHeading(const Task: TWriteTask);
    procedure WriteThematicBreak(const Task: TWriteTask);
    procedure WriteCodeBlock(const Task: TWriteTask);
    procedure WriteFrontMatter(const FrontMatter: IMarkdownFrontMatter);
    procedure EnterBlockQuote(const Task: TWriteTask);
    procedure EnterList(const Task: TWriteTask);
    function ComputeListMarkerChar(const Task: TWriteTask; const List: IMarkdownList): Char;
    procedure EnterListItem(const Task: TWriteTask);
    procedure WriteHtmlBlock(const Task: TWriteTask);
    procedure WriteTextNode(const Task: TWriteTask);
    function FollowsRawAutolink(const Task: TWriteTask): Boolean;
    class function RawAutolinkHeadLength(const Literal: string): Integer;
    procedure EnterEmphasis(const Task: TWriteTask);
    function PreviousContextChar: Char;
    procedure WriteCodeSpan(const Node: IMarkdownText);
    procedure EnterLink(const Task: TWriteTask);
    procedure WriteWikiLink(const Node: IMarkdownWikiLink);
    procedure EnterImage(const Task: TWriteTask);
    procedure LeaveLink(const Node: IMarkdownLink);
    class function FormatDestination(const Value: string): string;
    class function PercentEncodeControlCharacters(const Value: string): string;
    class function FormatTitle(const Value: string): string;
    procedure WriteAutolink(const Node: IMarkdownNode);
    class function AutolinkLabel(const Node: IMarkdownNode): string;
    procedure WriteInlineHtml(const Node: IMarkdownText);
    procedure WriteMath(const Task: TWriteTask);
    procedure WriteInlineMath(const Node: IMarkdownMath);
    procedure WriteMathBlock(const Task: TWriteTask; const Node: IMarkdownMath);
    class function IsBlockContainer(const Kind: TMarkdownNodeKind): Boolean;
    procedure EnterCustomInline(const Task: TWriteTask);
    procedure EnterTable(const Task: TWriteTask);
    procedure EnterTableRow(const Task: TWriteTask);
    procedure EnterTableCell(const Task: TWriteTask);
    procedure LeaveHeading(const Task: TWriteTask);
    procedure LeaveEmphasis(const Task: TWriteTask);
    procedure LeaveBlockQuote(const Task: TWriteTask);
    procedure LeaveList(const Task: TWriteTask);
    procedure LeaveListItem;
    procedure LeaveCustomInline(const Task: TWriteTask);
    procedure LeaveTable;
    procedure LeaveTableRow(const Task: TWriteTask);
    procedure WriteTableDelimiterRow;
    procedure BeginBlock(const Task: TWriteTask);
    procedure ScheduleLeaveAndChildren(const Task: TWriteTask; const Delimiter: string);
    procedure PushChildren(const Node: IMarkdownNode);
    procedure PushPrefix(const Value: string);
    procedure PopPrefix;
    procedure WriteText(const Value: string);
    procedure WriteRaw(const Value: string);
    procedure WriteLineBreak;
    procedure EnsureLineBreak;
    function ContainsLineBreak(const Node: IMarkdownNode): Boolean;
    class function EscapeText(const Value: string): string;
    class function EscapeCharacters(const Value: string; const Characters: TSysCharSet): string;
    class function SplitCodeLines(const Literal: string): TArray<string>;
    class function LongestRun(const Value: string; const Target: Char): Integer;

  public
    class function WriteDocument(const Document: IMarkdownDocument): string;
    constructor Create;
    destructor Destroy; override;
  end;

implementation

uses
  System.Types,
  System.Character,
  System.Math,
  Markdown4D.Defines,
  Markdown4D.Extensions.Alerts,
  Markdown4D.Text.Unescape,
  Markdown4D.Parser.Inlines,
  Markdown4D.Parser.FrontMatterSyntax,
  Markdown4D.Writer.Emphasis;

class function TMarkdownWriter.WriteDocument(const Document: IMarkdownDocument): string;
begin
  const Writer = TMarkdownWriter.Create;
  try
    Writer.Render(Document);

    Result := Writer.FOutput.ToString;
  finally
    Writer.Free;
  end;
end;

constructor TMarkdownWriter.Create;
begin
  inherited Create;

  FOutput := TStringBuilder.Create;
  FTasks := TStack<TWriteTask>.Create;
  FPrefixes := TList<string>.Create;
  FOpenEmphasis := TStack<Char>.Create;
  FListMarkers := TStack<Char>.Create;
  FAtLineStart := True;
end;

destructor TMarkdownWriter.Destroy;
begin
  FListMarkers.Free;
  FOpenEmphasis.Free;
  FPrefixes.Free;
  FTasks.Free;
  FOutput.Free;

  inherited Destroy;
end;

procedure TMarkdownWriter.Render(const Document: IMarkdownDocument);
begin
  PushChildren(Document);

  while FTasks.Count > 0 do
  begin
    const Task = FTasks.Pop;

    if Task.Phase = TWritePhase.Enter then
      EnterNode(Task)
    else
      LeaveNode(Task);
  end;
end;

procedure TMarkdownWriter.EnterNode(const Task: TWriteTask);
begin
  case Task.Node.Kind of
    TMarkdownNodeKind.Paragraph:
      EnterParagraph(Task);
    TMarkdownNodeKind.Heading:
      EnterHeading(Task);
    TMarkdownNodeKind.ThematicBreak:
      WriteThematicBreak(Task);
    TMarkdownNodeKind.CodeBlock:
      WriteCodeBlock(Task);
    TMarkdownNodeKind.BlockQuote:
      EnterBlockQuote(Task);
    TMarkdownNodeKind.List:
      EnterList(Task);
    TMarkdownNodeKind.ListItem:
      EnterListItem(Task);
    TMarkdownNodeKind.HtmlBlock:
      WriteHtmlBlock(Task);
    TMarkdownNodeKind.Text:
      WriteTextNode(Task);
    TMarkdownNodeKind.Emphasis, TMarkdownNodeKind.Strong:
      EnterEmphasis(Task);
    TMarkdownNodeKind.CodeSpan:
      WriteCodeSpan(Task.Node as IMarkdownText);
    TMarkdownNodeKind.Link:
      EnterLink(Task);
    TMarkdownNodeKind.Image:
      EnterImage(Task);
    TMarkdownNodeKind.Autolink:
      WriteAutolink(Task.Node);
    TMarkdownNodeKind.SoftLineBreak:
      WriteLineBreak;
    TMarkdownNodeKind.HardLineBreak:
      begin
        WriteRaw(HardBreakMarker);
        WriteLineBreak;
      end;
    TMarkdownNodeKind.InlineHtml:
      WriteInlineHtml(Task.Node as IMarkdownText);
    TMarkdownNodeKind.CustomInline:
      EnterCustomInline(Task);
    TMarkdownNodeKind.Table:
      EnterTable(Task);
    TMarkdownNodeKind.TableRow:
      EnterTableRow(Task);
    TMarkdownNodeKind.TableCell:
      EnterTableCell(Task);
    TMarkdownNodeKind.Math:
      WriteMath(Task);
  else
    // Render pushes only Document's children (see PushChildren), so Document
    // itself never reaches EnterNode; this guards a future node kind added
    // without updating this dispatcher.
    raise ENotSupportedException.CreateFmt('Unsupported node kind: %d', [Ord(Task.Node.Kind)]);
  end;
end;

procedure TMarkdownWriter.LeaveNode(const Task: TWriteTask);
begin
  case Task.Node.Kind of
    TMarkdownNodeKind.Paragraph:
      EnsureLineBreak;
    TMarkdownNodeKind.Heading:
      LeaveHeading(Task);
    TMarkdownNodeKind.BlockQuote:
      LeaveBlockQuote(Task);
    TMarkdownNodeKind.List:
      LeaveList(Task);
    TMarkdownNodeKind.ListItem:
      LeaveListItem;
    TMarkdownNodeKind.Emphasis, TMarkdownNodeKind.Strong:
      LeaveEmphasis(Task);
    TMarkdownNodeKind.Link, TMarkdownNodeKind.Image:
      LeaveLink(Task.Node as IMarkdownLink);
    TMarkdownNodeKind.CustomInline:
      LeaveCustomInline(Task);
    TMarkdownNodeKind.Table:
      LeaveTable;
    TMarkdownNodeKind.TableRow:
      LeaveTableRow(Task);
    TMarkdownNodeKind.TableCell:
      WriteRaw(Space + TablePipe);
  else
    // Document is never scheduled here either (see EnterNode above), and
    // every other kind that reaches a Leave task is handled above.
    raise ENotSupportedException.CreateFmt('Unsupported node kind: %d', [Ord(Task.Node.Kind)]);
  end;
end;

procedure TMarkdownWriter.EnterParagraph(const Task: TWriteTask);
begin
  BeginBlock(Task);

  ScheduleLeaveAndChildren(Task, '');
end;

procedure TMarkdownWriter.EnterHeading(const Task: TWriteTask);
begin
  BeginBlock(Task);

  const Heading = Task.Node as IMarkdownHeading;
  const UseSetext = (Heading.Level >= Low(SetextUnderlines)) and (Heading.Level <= High(SetextUnderlines)) and
    ContainsLineBreak(Task.Node);
  if UseSetext then
  begin
    ScheduleLeaveAndChildren(Task, SetextUnderlines[Heading.Level]);
    Exit;
  end;

  WriteRaw(StringOfChar(HeadingMarker, Heading.Level));
  FPendingSpace := True;

  ScheduleLeaveAndChildren(Task, '');
end;

procedure TMarkdownWriter.WriteThematicBreak(const Task: TWriteTask);
begin
  BeginBlock(Task);

  WriteRaw(ThematicBreakText);
  EnsureLineBreak;
end;

procedure TMarkdownWriter.WriteCodeBlock(const Task: TWriteTask);
begin
  BeginBlock(Task);

  var FrontMatter: IMarkdownFrontMatter;
  if Supports(Task.Node, IMarkdownFrontMatter, FrontMatter) then
  begin
    WriteFrontMatter(FrontMatter);
    Exit;
  end;

  const Code = Task.Node as IMarkdownCodeBlock;
  var FenceChar := Backtick;
  if Code.InfoString.Contains(Backtick) then
    FenceChar := Tilde;

  const FenceLength = Max(MinFenceLength, LongestRun(Code.Literal, FenceChar) + 1);
  const Fence = StringOfChar(FenceChar, FenceLength);
  WriteRaw(Fence);
  WriteRaw(EscapeText(Code.InfoString));
  WriteLineBreak;

  for var Line in SplitCodeLines(Code.Literal) do
  begin
    WriteRaw(Line);
    WriteLineBreak;
  end;

  WriteRaw(Fence);
  EnsureLineBreak;
end;

// The lines go out as they came in, between the fences they came with, so the
// application that wrote the YAML reads it back unchanged.
procedure TMarkdownWriter.WriteFrontMatter(const FrontMatter: IMarkdownFrontMatter);
begin
  WriteRaw(TFrontMatterSyntax.Fence);
  WriteLineBreak;

  for var Line in SplitCodeLines(FrontMatter.Literal) do
  begin
    WriteRaw(Line);
    WriteLineBreak;
  end;

  WriteRaw(FrontMatter.ClosingFence);
  EnsureLineBreak;
end;

// An alert lost its marker line when it was parsed, so the marker is written
// back as the first line of the quote.
procedure TMarkdownWriter.EnterBlockQuote(const Task: TWriteTask);
begin
  BeginBlock(Task);

  var AlertKind: TMarkdownAlertKind;
  const IsAlert = TMarkdownAlerts.TryGetKind(Task.Node, AlertKind);
  const HasChildren = (Task.Node.ChildCount > 0);

  const IsEmpty = not (HasChildren or IsAlert);
  if IsEmpty then
    WriteRaw(QuoteMarker)
  else if not FAtLineStart then
    WriteRaw(QuoteContentPrefix);

  ScheduleLeaveAndChildren(Task, '');
  PushPrefix(QuoteContentPrefix);
  FTight := False;

  if not IsAlert then
    Exit;

  const Marker = Format(AlertMarkerFormat, [AlertKind.MarkerName]);
  WriteRaw(Marker);
  if HasChildren then
    WriteLineBreak;
end;

procedure TMarkdownWriter.EnterList(const Task: TWriteTask);
begin
  BeginBlock(Task);

  const List = Task.Node as IMarkdownList;
  FListMarkers.Push(ComputeListMarkerChar(Task, List));

  ScheduleLeaveAndChildren(Task, '');
  FTight := List.IsTight;
end;

function TMarkdownWriter.ComputeListMarkerChar(const Task: TWriteTask; const List: IMarkdownList): Char;
begin
  var Alternate := False;
  var SiblingIndex := Task.Index - 1;

  while SiblingIndex >= 0 do
  begin
    const Sibling = Task.Parent.Children[SiblingIndex];
    const IsSameListType = (Sibling.Kind = TMarkdownNodeKind.List) and
      ((Sibling as IMarkdownList).IsOrdered = List.IsOrdered);
    if not IsSameListType then
      Break;

    Alternate := not Alternate;
    Dec(SiblingIndex);
  end;

  if List.IsOrdered then
  begin
    if Alternate then
    begin
      Result := AlternateOrderedDelimiter;
      Exit;
    end;

    Result := OrderedDelimiter;
    Exit;
  end;

  if Alternate then
  begin
    Result := AlternateBulletMarker;
    Exit;
  end;

  Result := BulletMarker;
end;

procedure TMarkdownWriter.EnterListItem(const Task: TWriteTask);
begin
  BeginBlock(Task);

  const List = Task.Parent as IMarkdownList;
  var MarkerText: string := FListMarkers.Peek;
  if List.IsOrdered then
    MarkerText := Format(OrderedMarkerFormat, [List.StartNumber + Task.Index, MarkerText]);

  WriteRaw(MarkerText);
  FPendingSpace := True;

  ScheduleLeaveAndChildren(Task, '');
  PushPrefix(StringOfChar(Space, Length(MarkerText) + 1));
end;

procedure TMarkdownWriter.WriteHtmlBlock(const Task: TWriteTask);
begin
  BeginBlock(Task);

  WriteText((Task.Node as IMarkdownText).Literal);
  EnsureLineBreak;
end;

procedure TMarkdownWriter.WriteTextNode(const Task: TWriteTask);
begin
  var Literal := (Task.Node as IMarkdownText).Literal;

  if FollowsRawAutolink(Task) then
  begin
    const HeadLength = RawAutolinkHeadLength(Literal);
    WriteRaw(Copy(Literal, 1, HeadLength));
    Literal := Copy(Literal, HeadLength + 1, MaxInt);
  end;

  var Escaped := EscapeText(Literal);

  const StartsLineWithSpace = (FAtLineStart or FPendingSpace) and Escaped.StartsWith(Space);
  if StartsLineWithSpace then
    Escaped := SpaceEntity + Copy(Escaped, 2, MaxInt);

  WriteRaw(Escaped);
end;

function TMarkdownWriter.FollowsRawAutolink(const Task: TWriteTask): Boolean;
begin
  const HasPreviousSibling = (Task.Parent <> nil) and (Task.Index > 0);
  if not HasPreviousSibling then
  begin
    Result := False;
    Exit;
  end;

  const Previous = Task.Parent.Children[Task.Index - 1];
  if Previous.Kind <> TMarkdownNodeKind.Autolink then
  begin
    Result := False;
    Exit;
  end;

  Result := AutolinkLabel(Previous).StartsWith(WwwPrefix);
end;

class function TMarkdownWriter.RawAutolinkHeadLength(const Literal: string): Integer;
begin
  Result := 0;

  while (Result < Length(Literal)) and (not Literal[Result + 1].IsWhiteSpace) do
  begin
    Inc(Result);
  end;
end;

procedure TMarkdownWriter.EnterEmphasis(const Task: TWriteTask);
begin
  const ParentDelimiterIsAsterisk = (FOpenEmphasis.Count > 0) and (FOpenEmphasis.Peek = Asterisk);
  const DelimiterChar = TEmphasisDelimiterChooser.Choose(Task.Node, Task.Parent, Task.Index, PreviousContextChar,
    FLastDelimiter, ParentDelimiterIsAsterisk);

  var MarkerLength := 1;
  if Task.Node.Kind = TMarkdownNodeKind.Strong then
    MarkerLength := 2;

  const Marker = StringOfChar(DelimiterChar, MarkerLength);
  WriteRaw(Marker);
  FLastDelimiter := DelimiterChar;
  FOpenEmphasis.Push(DelimiterChar);

  ScheduleLeaveAndChildren(Task, Marker);
end;

function TMarkdownWriter.PreviousContextChar: Char;
begin
  if FPendingSpace then
  begin
    Result := Space;
    Exit;
  end;

  if FAtLineStart or (FOutput.Length = 0) then
  begin
    Result := LineFeed;
    Exit;
  end;

  Result := FOutput.Chars[FOutput.Length - 1];
end;

procedure TMarkdownWriter.WriteCodeSpan(const Node: IMarkdownText);
begin
  var Content := Node.Literal;
  if Content = '' then
    Content := Space;

  const Fence = StringOfChar(Backtick, LongestRun(Content, Backtick) + 1);

  const FirstChar = Content[1];
  const LastChar = Content[Length(Content)];
  const HasNonSpace = (Content.Trim([Space]) <> '');
  const NeedsPadding = (FirstChar = Backtick) or (LastChar = Backtick) or
    ((FirstChar = Space) and (LastChar = Space) and HasNonSpace);
  if NeedsPadding then
    Content := Space + Content + Space;

  if FInTable then
    Content := StringReplace(Content, TablePipe, EscapedPipe, [rfReplaceAll]);

  WriteRaw(Fence + Content + Fence);
end;

procedure TMarkdownWriter.EnterLink(const Task: TWriteTask);
begin
  var WikiLink: IMarkdownWikiLink;
  if Supports(Task.Node, IMarkdownWikiLink, WikiLink) then
  begin
    WriteWikiLink(WikiLink);
    Exit;
  end;

  WriteRaw(OpenBracket);

  ScheduleLeaveAndChildren(Task, '');
end;

// Target, heading and text go out as the source spelled them; the children
// only repeat what the reader sees. In a table every pipe is written \|, which
// the table reads back as a pipe with or without the extension that keeps the
// link whole.
procedure TMarkdownWriter.WriteWikiLink(const Node: IMarkdownWikiLink);
begin
  var Inner := Node.Target;

  const HasHeading = (Node.Heading <> '');
  if HasHeading then
    Inner := Format(WikiLinkHeadingFormat, [Inner, Node.Heading]);

  const HasText = (Node.Text <> '');
  if HasText then
    Inner := Format(WikiLinkTextFormat, [Inner, Node.Text]);

  if FInTable then
    Inner := StringReplace(Inner, TablePipe, EscapedPipe, [rfReplaceAll]);

  const Written = Format(WikiLinkFormat, [Inner]);
  WriteRaw(Written);
end;

procedure TMarkdownWriter.EnterImage(const Task: TWriteTask);
begin
  WriteRaw(ImageMarker);

  ScheduleLeaveAndChildren(Task, '');
end;

procedure TMarkdownWriter.LeaveLink(const Node: IMarkdownLink);
begin
  var Suffix := LinkMiddle + FormatDestination(Node.Destination) + FormatTitle(Node.Title) + CloseParen;

  if FInTable then
    Suffix := StringReplace(Suffix, TablePipe, EscapedPipe, [rfReplaceAll]);

  WriteText(Suffix);
end;

class function TMarkdownWriter.FormatDestination(const Value: string): string;
begin
  const Encoded = PercentEncodeControlCharacters(Value);

  var NeedsAngleBrackets := False;
  for var Current in Encoded do
  begin
    if Current.IsWhiteSpace then
    begin
      NeedsAngleBrackets := True;
      Break;
    end;
  end;

  if NeedsAngleBrackets then
  begin
    Result := LessThan + EscapeCharacters(Encoded, [LessThan, GreaterThan, Ampersand, Backslash]) + GreaterThan;
    Exit;
  end;

  Result := EscapeCharacters(Encoded,
    [OpenParen, CloseParen, LessThan, GreaterThan, Ampersand, Backslash]);
end;

class function TMarkdownWriter.PercentEncodeControlCharacters(const Value: string): string;
begin
  const Builder = TStringBuilder.Create;
  try
    for var Current in Value do
    begin
      const IsControlCharacter = (Current < Space) or (Current = DeleteCharacter);
      if IsControlCharacter then
        Builder.Append(Format(PercentEncodedFormat, [Ord(Current)]))
      else
        Builder.Append(Current);
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TMarkdownWriter.FormatTitle(const Value: string): string;
begin
  if Value = '' then
  begin
    Result := '';
    Exit;
  end;

  Result := Space + TitleQuote + EscapeCharacters(Value, [TitleQuote, Ampersand, Backslash]) + TitleQuote;
end;

procedure TMarkdownWriter.WriteAutolink(const Node: IMarkdownNode);
begin
  const LabelText = AutolinkLabel(Node);

  if LabelText.StartsWith(WwwPrefix) then
  begin
    WriteRaw(LabelText);
    Exit;
  end;

  WriteRaw(LessThan + LabelText + GreaterThan);
end;

class function TMarkdownWriter.AutolinkLabel(const Node: IMarkdownNode): string;
begin
  const HasTextChild = (Node.ChildCount > 0) and (Node.Children[0].Kind = TMarkdownNodeKind.Text);
  if HasTextChild then
  begin
    Result := (Node.Children[0] as IMarkdownText).Literal;
    Exit;
  end;

  Result := (Node as IMarkdownLink).Destination;
end;

procedure TMarkdownWriter.WriteInlineHtml(const Node: IMarkdownText);
begin
  var Content := Node.Literal;

  if FInTable then
    Content := StringReplace(Content, TablePipe, EscapedPipe, [rfReplaceAll]);

  WriteText(Content);
end;

// A formula that sits directly in a container came from a $$ block (or a
// ```math fence) and goes back out as a block; anything inside a paragraph,
// heading or cell is written inline with one or two dollars.
procedure TMarkdownWriter.WriteMath(const Task: TWriteTask);
begin
  const Node = Task.Node as IMarkdownMath;

  const IsBlock = (Task.Parent <> nil) and IsBlockContainer(Task.Parent.Kind);
  if IsBlock then
    WriteMathBlock(Task, Node)
  else
    WriteInlineMath(Node);
end;

procedure TMarkdownWriter.WriteInlineMath(const Node: IMarkdownMath);
begin
  var Marker: string := InlineMathMarker;
  if Node.IsDisplay then
    Marker := DisplayMathMarker;

  var Content := Node.Literal;
  if FInTable then
    Content := StringReplace(Content, TablePipe, EscapedPipe, [rfReplaceAll]);

  WriteRaw(Marker + Content + Marker);
end;

procedure TMarkdownWriter.WriteMathBlock(const Task: TWriteTask; const Node: IMarkdownMath);
begin
  BeginBlock(Task);

  WriteRaw(DisplayMathMarker);
  WriteLineBreak;

  const HasContent = (Node.Literal <> '');
  if HasContent then
  begin
    WriteText(Node.Literal);
    WriteLineBreak;
  end;

  WriteRaw(DisplayMathMarker);
  EnsureLineBreak;
end;

class function TMarkdownWriter.IsBlockContainer(const Kind: TMarkdownNodeKind): Boolean;
begin
  Result := (Kind = TMarkdownNodeKind.Document) or (Kind = TMarkdownNodeKind.BlockQuote) or
    (Kind = TMarkdownNodeKind.ListItem);
end;

procedure TMarkdownWriter.EnterCustomInline(const Task: TWriteTask);
begin
  const NodeName = (Task.Node as IMarkdownCustomInline).NodeName;

  if NodeName = TGfmInlineParser.StrikethroughNodeName then
  begin
    WriteRaw(StrikethroughMarker);
    ScheduleLeaveAndChildren(Task, StrikethroughMarker);
    Exit;
  end;

  if NodeName = TGfmInlineParser.TaskCheckedNodeName then
    WriteRaw(TaskCheckedText);

  if NodeName = TGfmInlineParser.TaskUncheckedNodeName then
    WriteRaw(TaskUncheckedText);

  ScheduleLeaveAndChildren(Task, '');
end;

procedure TMarkdownWriter.EnterTable(const Task: TWriteTask);
begin
  BeginBlock(Task);

  FInTable := True;

  var Alignments: TArray<TMarkdownTableColumnAlignment> := nil;
  const HasHeaderRow = (Task.Node.ChildCount > 0);
  if HasHeaderRow then
  begin
    const HeaderRow = Task.Node.Children[0];
    SetLength(Alignments, HeaderRow.ChildCount);

    for var Index := 0 to HeaderRow.ChildCount - 1 do
    begin
      Alignments[Index] := (HeaderRow.Children[Index] as IMarkdownTableCell).Alignment;
    end;
  end;
  FTableAlignments := Alignments;

  ScheduleLeaveAndChildren(Task, '');
end;

procedure TMarkdownWriter.EnterTableRow(const Task: TWriteTask);
begin
  WriteRaw(TablePipe);

  ScheduleLeaveAndChildren(Task, '');
end;

procedure TMarkdownWriter.EnterTableCell(const Task: TWriteTask);
begin
  WriteRaw(Space);

  ScheduleLeaveAndChildren(Task, '');
end;

procedure TMarkdownWriter.LeaveHeading(const Task: TWriteTask);
begin
  const HasUnderline = (Task.Delimiter <> '');
  if HasUnderline then
  begin
    EnsureLineBreak;
    WriteRaw(Task.Delimiter);
  end;

  EnsureLineBreak;
end;

procedure TMarkdownWriter.LeaveEmphasis(const Task: TWriteTask);
begin
  FOpenEmphasis.Pop;

  WriteRaw(Task.Delimiter);
  FLastDelimiter := Task.Delimiter[1];
end;

procedure TMarkdownWriter.LeaveBlockQuote(const Task: TWriteTask);
begin
  PopPrefix;
  FTight := Task.WasTight;

  EnsureLineBreak;
end;

procedure TMarkdownWriter.LeaveList(const Task: TWriteTask);
begin
  FListMarkers.Pop;
  FTight := Task.WasTight;

  EnsureLineBreak;
end;

procedure TMarkdownWriter.LeaveListItem;
begin
  PopPrefix;

  EnsureLineBreak;
end;

procedure TMarkdownWriter.LeaveCustomInline(const Task: TWriteTask);
begin
  if Task.Delimiter <> '' then
    WriteRaw(Task.Delimiter);
end;

procedure TMarkdownWriter.LeaveTable;
begin
  FInTable := False;

  EnsureLineBreak;
end;

procedure TMarkdownWriter.LeaveTableRow(const Task: TWriteTask);
begin
  EnsureLineBreak;

  if (Task.Node as IMarkdownTableRow).IsHeader then
    WriteTableDelimiterRow;
end;

procedure TMarkdownWriter.WriteTableDelimiterRow;
begin
  WriteRaw(TablePipe);

  for var Alignment in FTableAlignments do
  begin
    WriteRaw(Space + TableDelimiterCells[Alignment] + Space + TablePipe);
  end;

  WriteLineBreak;
end;

procedure TMarkdownWriter.BeginBlock(const Task: TWriteTask);
begin
  if Task.Index = 0 then
    Exit;

  EnsureLineBreak;

  if not FTight then
    WriteLineBreak;
end;

procedure TMarkdownWriter.ScheduleLeaveAndChildren(const Task: TWriteTask; const Delimiter: string);
begin
  var LeaveTask := Task;
  LeaveTask.Phase := TWritePhase.Leave;
  LeaveTask.WasTight := FTight;
  LeaveTask.Delimiter := Delimiter;
  FTasks.Push(LeaveTask);

  PushChildren(Task.Node);
end;

procedure TMarkdownWriter.PushChildren(const Node: IMarkdownNode);
begin
  for var Index := Node.ChildCount - 1 downto 0 do
  begin
    var EnterTask: TWriteTask;
    EnterTask.Node := Node.Children[Index];
    EnterTask.Parent := Node;
    EnterTask.Index := Index;
    EnterTask.Phase := TWritePhase.Enter;
    EnterTask.WasTight := False;
    EnterTask.Delimiter := '';

    FTasks.Push(EnterTask);
  end;
end;

procedure TMarkdownWriter.PushPrefix(const Value: string);
begin
  FPrefixes.Add(Value);
  FPrefix := FPrefix + Value;
end;

procedure TMarkdownWriter.PopPrefix;
begin
  const LastIndex = FPrefixes.Count - 1;

  SetLength(FPrefix, Length(FPrefix) - Length(FPrefixes[LastIndex]));
  FPrefixes.Delete(LastIndex);
end;

procedure TMarkdownWriter.WriteText(const Value: string);
begin
  var Start := 1;

  for var Index := 1 to Length(Value) do
  begin
    if Value[Index] = LineFeed then
    begin
      WriteRaw(Copy(Value, Start, Index - Start));
      WriteLineBreak;
      Start := Index + 1;
    end;
  end;

  WriteRaw(Copy(Value, Start, MaxInt));
end;

procedure TMarkdownWriter.WriteRaw(const Value: string);
begin
  if Value = '' then
    Exit;

  if FAtLineStart then
  begin
    FOutput.Append(FPrefix);
    FAtLineStart := False;
  end;

  if FPendingSpace then
  begin
    FOutput.Append(Space);
    FPendingSpace := False;
  end;

  FOutput.Append(Value);
  FLastDelimiter := #0;
end;

procedure TMarkdownWriter.WriteLineBreak;
begin
  if FAtLineStart then
    FOutput.Append(FPrefix.TrimRight);

  FOutput.Append(LineFeed);
  FAtLineStart := True;
  FPendingSpace := False;
  FLastDelimiter := #0;
end;

procedure TMarkdownWriter.EnsureLineBreak;
begin
  if not FAtLineStart then
    WriteLineBreak;
end;

function TMarkdownWriter.ContainsLineBreak(const Node: IMarkdownNode): Boolean;
begin
  const Pending = TStack<IMarkdownNode>.Create;
  try
    Pending.Push(Node);

    while Pending.Count > 0 do
    begin
      const Current = Pending.Pop;

      const IsBreak = (Current.Kind = TMarkdownNodeKind.SoftLineBreak) or
        (Current.Kind = TMarkdownNodeKind.HardLineBreak);
      if IsBreak then
      begin
        Result := True;
        Exit;
      end;

      for var Index := 0 to Current.ChildCount - 1 do
      begin
        Pending.Push(Current.Children[Index]);
      end;
    end;

    Result := False;
  finally
    Pending.Free;
  end;
end;

class function TMarkdownWriter.EscapeText(const Value: string): string;
begin
  const Builder = TStringBuilder.Create;
  try
    for var Current in Value do
    begin
      if Current = Tabulator then
      begin
        Builder.Append(TabEntity);
        Continue;
      end;

      if Current = LineFeed then
      begin
        Builder.Append(NewlineEntity);
        Continue;
      end;

      if Current = CarriageReturn then
      begin
        Builder.Append(CarriageReturnEntity);
        Continue;
      end;

      if TMarkdownUnescape.IsAsciiPunctuation(Current) then
        Builder.Append(Backslash);

      Builder.Append(Current);
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TMarkdownWriter.EscapeCharacters(const Value: string; const Characters: TSysCharSet): string;
begin
  const Builder = TStringBuilder.Create;
  try
    for var Current in Value do
    begin
      if CharInSet(Current, Characters) then
        Builder.Append(Backslash);

      Builder.Append(Current);
    end;

    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function TMarkdownWriter.SplitCodeLines(const Literal: string): TArray<string>;
begin
  if Literal = '' then
  begin
    Result := nil;
    Exit;
  end;

  var Content := Literal;
  if Content.EndsWith(LineFeed) then
    SetLength(Content, Length(Content) - 1);

  if Content = '' then
  begin
    Result := TArray<string>.Create('');
    Exit;
  end;

  Result := Content.Split([LineFeed]);
end;

class function TMarkdownWriter.LongestRun(const Value: string; const Target: Char): Integer;
begin
  Result := 0;
  var CurrentRun := 0;

  for var Current in Value do
  begin
    if Current = Target then
    begin
      Inc(CurrentRun);

      if CurrentRun > Result then
        Result := CurrentRun;
    end
    else
      CurrentRun := 0;
  end;
end;

end.

unit Markdown4D.Parser.Inlines;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Types,
  System.Generics.Collections,
  System.RegularExpressions,
  Markdown4D.Defines,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Pipeline.Configuration,
  Markdown4D.Parser.References,
  Markdown4D.Parser.SourceMap,
  Markdown4D.Parser.LinkSyntax,
  Markdown4D.Parser.WikiLinkSyntax,
  Markdown4D.Parser.HtmlBlocks,
  Markdown4D.Parser.HtmlTags,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Ast;

type
  TInlineChainNode = class
  private
    FValue: IMarkdownNode;
    FPrev: TInlineChainNode;
    FNext: TInlineChainNode;
    FNestingDepth: Integer;

  public
    constructor Create(const Value: IMarkdownNode);
    property Value: IMarkdownNode read FValue;
    // How many emphasis, link and image nodes sit inside one another under
    // this node, itself included: zero for anything the parser did not wrap.
    property NestingDepth: Integer read FNestingDepth write FNestingDepth;
    property Prev: TInlineChainNode read FPrev write FPrev;
    property Next: TInlineChainNode read FNext write FNext;
  end;

  TInlineDelimiter = class
  private
    FNode: TMarkdownTextNode;
    FChainNode: TInlineChainNode;
    FDelimiterChar: Char;
    FCount: Integer;
    FOriginalCount: Integer;
    FCanOpen: Boolean;
    FCanClose: Boolean;
    FProcessor: IMarkdownDelimiterProcessor;
    FPrev: TInlineDelimiter;
    FNext: TInlineDelimiter;

  public
    constructor Create(const Node: TMarkdownTextNode; const ChainNode: TInlineChainNode;
                       const DelimiterChar: Char; const Count: Integer; const CanOpen, CanClose: Boolean;
                       const Processor: IMarkdownDelimiterProcessor);
    property Node: TMarkdownTextNode read FNode;
    property ChainNode: TInlineChainNode read FChainNode;
    property DelimiterChar: Char read FDelimiterChar;
    property Count: Integer read FCount write FCount;
    property OriginalCount: Integer read FOriginalCount;
    property CanOpen: Boolean read FCanOpen;
    property CanClose: Boolean read FCanClose;
    property Processor: IMarkdownDelimiterProcessor read FProcessor;
    property Prev: TInlineDelimiter read FPrev write FPrev;
    property Next: TInlineDelimiter read FNext write FNext;
  end;

  TInlineBracket = class
  private
    FChainNode: TInlineChainNode;
    FContentStart: Integer;
    FDelimiterBottom: TInlineDelimiter;
    FIsImage: Boolean;
    FActive: Boolean;
    FBracketAfter: Boolean;

  public
    constructor Create(const ChainNode: TInlineChainNode; const ContentStart: Integer;
                       const DelimiterBottom: TInlineDelimiter; const IsImage: Boolean);
    property ChainNode: TInlineChainNode read FChainNode;
    property ContentStart: Integer read FContentStart;
    property DelimiterBottom: TInlineDelimiter read FDelimiterBottom;
    property IsImage: Boolean read FIsImage;
    property Active: Boolean read FActive write FActive;
    property BracketAfter: Boolean read FBracketAfter write FBracketAfter;
  end;

  TInlineParser = class
  private
    type
      THtmlMarkupKind = (Comment, ProcessingInstruction, Declaration, CData);
      TMathCloserSearch = record
        ContentStart: Integer;
        Stop: Integer;
      end;
      TDelimiterRun = record
        Length: Integer;
        CanOpen: Boolean;
        CanClose: Boolean;
      end;
    const
      ImageOpenerText = '![';
      MailtoPrefix = 'mailto:';
      UrlAutolinkSchemes: array[0..2] of string = (HttpSchemePrefix, HttpsSchemePrefix, 'ftp://');
      HardBreakSpaceCount = 2;
      StrongDelimiterCount = 2;
      CollapsedLabelLength = 2;
      TaskMarkerLength = 3;
      WikiLinkBreadcrumbSeparator = ' > ';
      WikiLinkDestinationFormat = '%s#%s';
      RuleOfThreeDivisor = 3;
      OpenersBottomBucketsPerChar = 6;
      MaxMathDelimiterLength = 2;
      BacktickMathCloser = Backtick + Dollar;
      // Anchored with \G instead of ^ so the pattern can be matched in place at
      // the current index. Copying the remainder of the content first would cost
      // a full copy per '<', which is quadratic on a paragraph carrying many.
      UriAutolinkPattern = '\G<[A-Za-z][A-Za-z0-9.+-]{1,31}:[^<>\x00-\x20]*>';
      EmptyComment = '<!-->';
      DashComment = '<!--->';
      CommentOpener = '<!--';
      CommentCloser = '-->';
      InstructionOpener = '<?';
      InstructionCloser = '?>';
      DeclarationOpener = '<!';
      CDataOpener = '<![CDATA[';
      CDataCloser = ']]>';
      NoSearchRecorded = 0;
      MaxEmailDomainLabelLength = 63;
    var
      FConfiguration: TMarkdownPipelineConfiguration;
      FContext: IMarkdownInlineParserContext;
      FTriggerMap: TObjectDictionary<Char, TList<IMarkdownInlineParser>>;
      FParent: TMarkdownAstNode;
      FContent: string;
      FIndex: Integer;
      FTextBuffer: TStringBuilder;
      FFirstInline: TInlineChainNode;
      FLastInline: TInlineChainNode;
      FFirstDelimiter: TInlineDelimiter;
      FLastDelimiter: TInlineDelimiter;
      FOpenersBottom: TDictionary<Integer, TInlineDelimiter>;
      FBrackets: TObjectList<TInlineBracket>;
      FReferenceMap: TLinkReferenceMap;
      FSourceMap: TMarkdownContentSourceMap;
      FTextStart: Integer;
      FTextEnd: Integer;
      FLinkScanner: TLinkSyntaxScanner;
      FUriAutolinkRegex: TRegEx;
      FTaskListCandidate: Boolean;
      // Per kind of markup the first position from which no closer was found.
      // A search further on cannot find one either, so it is not made again.
      FMarkupCloserMissingFrom: array[THtmlMarkupKind] of Integer;
      // Brackets below this index are already switched off for links.
      FDeactivatedBracketCount: Integer;
      FMathCloserMissing: array[1..MaxMathDelimiterLength] of TMathCloserSearch;
      FRefusedDomainStart: Integer;
      FRefusedDomainTailStart: Integer;
    procedure ForgetFailedSearches;
    procedure BuildTriggerMap;
    function TryDispatch(const Current: Char): Boolean;
    function TryHandleCustomDelimiterRun(const Processor: IMarkdownDelimiterProcessor): Boolean;
    procedure HandleBackslash;
    procedure HandleLineEnding;
    procedure HandleBackticks;
    procedure EmitCodeSpan(const RawContent: string; const SyntaxStart, SyntaxEnd: Integer);
    procedure HandleLessThan;
    function TryScanBracketedEmail(out AutolinkEnd: Integer): Boolean;
    function TryScanEmailDomainLabel(const Start: Integer; out LabelEnd: Integer): Boolean;
    function TryScanInlineHtml(out HtmlEnd: Integer): Boolean;
    function TryScanHtmlMarkup(out HtmlEnd: Integer): Boolean;
    function StartsWithAt(const Fragment: string; const Index: Integer): Boolean;
    function TryFindMarkupCloser(const Kind: THtmlMarkupKind; const Closer: string; const SearchFrom: Integer;
                                 out HtmlEnd: Integer): Boolean;
    function ContentCharAt(const Index: Integer): Char;
    procedure EmitAutolink(const LabelText, Destination: string; const SyntaxStart: Integer;
                           const IsBracketed: Boolean);
    procedure HandleAmpersand;
    function TrimTrailingSpacesFromBuffer: Integer;
    procedure HandleDelimiterRun;
    function ScanDelimiterRun: TDelimiterRun;
    procedure EmitDelimiterRun(const Processor: IMarkdownDelimiterProcessor; const Run: TDelimiterRun);
    function CharBefore(const Index: Integer): Char;
    function CharAfter(const Index: Integer): Char;
    procedure HandleOpenBracket;
    procedure HandleBang;
    procedure PushBracket(const ChainNode: TInlineChainNode; const ContentStart: Integer; const IsImage: Boolean);
    procedure HandleCloseBracket;
    procedure AbandonBracket(const CloserPos: Integer);
    procedure AbandonAllBrackets(const CloserPos: Integer);
    function TryParseInlineLinkSuffix(out Destination, Title: string): Boolean;
    function TryResolveReference(const Opener: TInlineBracket; const CloserPos: Integer;
                                 out Destination, Title: string): Boolean;
    procedure EmitLink(const Opener: TInlineBracket; const Destination, Title: string);
    procedure CloseBracketsAfterLink(const IsImage: Boolean);
    function TryParseTaskListMarker: Boolean;
    function TryParseWikiLink: Boolean;
    procedure EmitWikiLink(const Match: TWikiLinkMatch);
    procedure AddWikiLinkShownText(const Node: TMarkdownAstNode; const Match: TWikiLinkMatch);
    procedure AddWikiLinkPart(const Node: TMarkdownAstNode; const Span: TWikiLinkSpan);
    procedure AddWikiLinkShownNode(const Node: TMarkdownAstNode; const Literal: string;
                                   const ContentStart, ContentEnd: Integer);
    procedure DeactivateLinkBrackets;
    procedure RemoveLastBracket;
    class function WikiLinkDestination(const Target, Heading: string): string; static;
    function TryParseWwwAutolink: Boolean;
    function TryParseUrlAutolink: Boolean;
    function TryParseEmailAutolink: Boolean;
    function TryScanEmailDomain(out DomainEnd: Integer): Boolean;
    function TryConsumePrecedingChars(const Count: Integer): Boolean;
    procedure RemoveTrailingInlineNode;
    function TryParseMath: Boolean;
    function TryParseBacktickMath: Boolean;
    function DollarRunLength(const StartIndex: Integer): Integer;
    function IsMathOpener(const ContentStart: Integer): Boolean;
    function TryFindMathCloser(const ContentStart, DelimiterLength: Integer; out ContentEnd: Integer): Boolean;
    function IsMathCloser(const ContentStart, CloserStart, DelimiterLength: Integer): Boolean;
    procedure EmitMath(const Literal: string; const IsDisplay: Boolean; const SyntaxStart, SyntaxEnd: Integer);
    function IsExtendedAutolinkBoundary: Boolean;
    function TryScanAutolinkDomain(const StartIndex: Integer; out DomainEnd: Integer): Boolean;
    function ScanExtendedAutolinkEnd(const StartIndex: Integer): Integer;
    function ApplyExtendedAutolinkTrailing(const StartIndex, CandidateEnd: Integer): Integer;
    class function IsAsciiAlphaNumeric(const Value: Char): Boolean;
    class function IsAsciiLetter(const Value: Char): Boolean;
    class function IsEmailUserChar(const Value: Char): Boolean;
    class function IsBracketedEmailLocalChar(const Value: Char): Boolean; static;
    procedure ProcessEmphasis(const StackBottom: TInlineDelimiter);
    function FirstDelimiterAbove(const StackBottom: TInlineDelimiter): TInlineDelimiter;
    function FindOpener(const Closer, StackBottom: TInlineDelimiter): TInlineDelimiter;
    class function DeepestNestingBetween(const First, Stop: TInlineChainNode): Integer; static;
    class function MayWrap(const First, Stop: TInlineChainNode): Boolean; static;
    function DropDelimitersThrough(const Last, StackBottom: TInlineDelimiter): TInlineDelimiter;
    function OpenersBottomKey(const Closer: TInlineDelimiter): Integer;
    class function IsRuleOfThreeViolated(const Opener, Closer: TInlineDelimiter): Boolean;
    function ApplyMatch(const Opener, Closer: TInlineDelimiter): TInlineDelimiter;
    procedure WrapNodesInContainer(const Opener, Closer: TInlineDelimiter; const Container: TMarkdownAstNode);
    procedure ApplyContainerSegment(const Container: TMarkdownAstNode; const Opener, Closer: TInlineDelimiter;
                                    const UseCount: Integer);
    procedure ShrinkDelimiter(const Delimiter: TInlineDelimiter; const UseCount: Integer; const FromStart: Boolean);
    function RemoveDepletedDelimiters(const Opener, Closer: TInlineDelimiter): TInlineDelimiter;
    procedure AttachInlinesToParent;
    procedure FlushText;
    procedure AddBreak(const Kind: TMarkdownNodeKind; const ContentStart, ContentEnd: Integer);
    procedure BufferText(const Value: string; const ContentStart, ContentEnd: Integer);
    procedure ApplySegment(const Node: TMarkdownAstNode; const ContentStart, ContentEnd: Integer);
    procedure ApplyLinkSegment(const Node: TMarkdownAstNode; const StartOffset: Integer);
    procedure ShrinkSegmentEnd(const Node: TMarkdownAstNode; const Count: Integer);
    function AppendInline(const Node: IMarkdownNode): TInlineChainNode;
    function InsertInlineAfter(const ChainNode: TInlineChainNode; const Node: IMarkdownNode): TInlineChainNode;
    procedure RemoveInlineChainNode(const ChainNode: TInlineChainNode);
    procedure ClearInlineChain;
    procedure AppendDelimiter(const Delimiter: TInlineDelimiter);
    procedure RemoveDelimiter(const Delimiter: TInlineDelimiter);
    procedure RemoveDelimitersAbove(const StackBottom: TInlineDelimiter);
    procedure ClearDelimiterStack;
    class function IsUnicodeWhitespace(const Value: Char): Boolean;
    class function IsUnicodePunctuation(const Value: Char): Boolean;

  public
    constructor Create(const Configuration: TMarkdownPipelineConfiguration);
    destructor Destroy; override;
    procedure ParseInto(const Parent: TMarkdownAstNode; const Content: string;
                        const ReferenceMap: TLinkReferenceMap; const SourceMap: TMarkdownContentSourceMap = nil);
    property TaskListCandidate: Boolean read FTaskListCandidate write FTaskListCandidate;
  end;

  TInlineParserContext = class(TInterfacedObject, IMarkdownInlineParserContext)
  private
    FEngine: TInlineParser;

  public
    constructor Create(const Engine: TInlineParser);
    function GetContent: string;
    function GetPosition: Integer;
    property Engine: TInlineParser read FEngine;
  end;

  TCommonMarkInlineKind = (Backslash, LineEnding, EmphasisRun, CodeSpan, AngleBracket, Entity, LinkOpener,
    ImageOpener, LinkCloser);

  TCommonMarkInlineParser = class(TInterfacedObject, IMarkdownInlineParser)
  private
    const
      Names: array[TCommonMarkInlineKind] of string = ('backslash', 'linebreak', 'emphasis', 'codespan',
        'anglebracket', 'entity', 'linkopener', 'imageopener', 'linkcloser');
    var
      FKind: TCommonMarkInlineKind;

  public
    constructor Create(const Kind: TCommonMarkInlineKind);
    function GetName: string;
    function TryParse(const Context: IMarkdownInlineParserContext): Boolean;
  end;

  TMathInlineParser = class(TInterfacedObject, IMarkdownInlineParser)
  public
    const
      MathParserName = 'math';
    function GetName: string;
    function TryParse(const Context: IMarkdownInlineParserContext): Boolean;
  end;

  TWikiLinkInlineParser = class(TInterfacedObject, IMarkdownInlineParser)
  public
    const
      ParserName = 'wikilink';
    function GetName: string;
    function TryParse(const Context: IMarkdownInlineParserContext): Boolean;
  end;

  TGfmInlineKind = (TaskListMarker, WwwAutolink, UrlAutolink, EmailAutolink);

  TGfmInlineParser = class(TInterfacedObject, IMarkdownInlineParser)
  private
    const
      Names: array[TGfmInlineKind] of string = ('tasklistmarker', 'wwwautolink', 'urlautolink', 'emailautolink');
    var
      FKind: TGfmInlineKind;

  public
    const
      TaskCheckedNodeName = 'gfm-task-checked';
      TaskUncheckedNodeName = 'gfm-task-unchecked';
      StrikethroughNodeName = 'del';
    constructor Create(const Kind: TGfmInlineKind);
    function GetName: string;
    function TryParse(const Context: IMarkdownInlineParserContext): Boolean;
  end;

implementation

uses
  System.Character,
  System.Math,
  Markdown4D.Text.Unescape,
  Markdown4D.Toc;

constructor TInlineChainNode.Create(const Value: IMarkdownNode);
begin
  inherited Create;

  FValue := Value;
end;

constructor TInlineDelimiter.Create(const Node: TMarkdownTextNode; const ChainNode: TInlineChainNode;
                                    const DelimiterChar: Char; const Count: Integer;
                                    const CanOpen, CanClose: Boolean;
                                    const Processor: IMarkdownDelimiterProcessor);
begin
  inherited Create;

  FNode := Node;
  FChainNode := ChainNode;
  FDelimiterChar := DelimiterChar;
  FCount := Count;
  FOriginalCount := Count;
  FCanOpen := CanOpen;
  FCanClose := CanClose;
  FProcessor := Processor;
end;

constructor TInlineBracket.Create(const ChainNode: TInlineChainNode; const ContentStart: Integer;
                                  const DelimiterBottom: TInlineDelimiter; const IsImage: Boolean);
begin
  inherited Create;

  FChainNode := ChainNode;
  FContentStart := ContentStart;
  FDelimiterBottom := DelimiterBottom;
  FIsImage := IsImage;
  FActive := True;
  FBracketAfter := False;
end;

constructor TInlineParser.Create(const Configuration: TMarkdownPipelineConfiguration);
begin
  inherited Create;

  FConfiguration := Configuration;
  FContext := TInlineParserContext.Create(Self);
  FTriggerMap := TObjectDictionary<Char, TList<IMarkdownInlineParser>>.Create([doOwnsValues]);
  FTextBuffer := TStringBuilder.Create;
  FOpenersBottom := TDictionary<Integer, TInlineDelimiter>.Create;
  FBrackets := TObjectList<TInlineBracket>.Create(True);
  FLinkScanner := TLinkSyntaxScanner.Create;
  FUriAutolinkRegex := TRegEx.Create(UriAutolinkPattern);

  BuildTriggerMap;
end;

destructor TInlineParser.Destroy;
begin
  ClearDelimiterStack;
  ClearInlineChain;

  FLinkScanner.Free;
  FBrackets.Free;
  FOpenersBottom.Free;
  FTextBuffer.Free;
  FTriggerMap.Free;

  inherited Destroy;
end;

procedure TInlineParser.BuildTriggerMap;
begin
  for var Registration in FConfiguration.InlineParsers do
  begin
    for var Trigger in Registration.TriggerCharacters do
    begin
      var Parsers: TList<IMarkdownInlineParser>;

      if not FTriggerMap.TryGetValue(Trigger, Parsers) then
      begin
        Parsers := TList<IMarkdownInlineParser>.Create;
        FTriggerMap.Add(Trigger, Parsers);
      end;

      Parsers.Add(Registration.Parser);
    end;
  end;
end;

procedure TInlineParser.ParseInto(const Parent: TMarkdownAstNode; const Content: string;
                                  const ReferenceMap: TLinkReferenceMap; const SourceMap: TMarkdownContentSourceMap);
begin
  FParent := Parent;
  FContent := Content;
  FReferenceMap := ReferenceMap;
  FSourceMap := SourceMap;
  FIndex := 1;
  FTextStart := 1;
  FTextEnd := 1;
  FTextBuffer.Clear;
  ClearDelimiterStack;
  ClearInlineChain;
  FBrackets.Clear;
  ForgetFailedSearches;

  while FIndex <= Length(FContent) do
  begin
    const Current = FContent[FIndex];

    if not TryDispatch(Current) then
    begin
      BufferText(Current, FIndex, FIndex + 1);
      Inc(FIndex);
    end;
  end;

  FlushText;

  ProcessEmphasis(nil);
  AttachInlinesToParent;
end;

function TInlineParser.TryDispatch(const Current: Char): Boolean;
begin
  var Parsers: TList<IMarkdownInlineParser>;

  if FTriggerMap.TryGetValue(Current, Parsers) then
  begin
    for var Parser in Parsers do
    begin
      if Parser.TryParse(FContext) then
      begin
        Result := True;
        Exit;
      end;
    end;
  end;

  var Processor: IMarkdownDelimiterProcessor;

  if FConfiguration.DelimiterProcessors.TryGetValue(Current, Processor) then
  begin
    Result := TryHandleCustomDelimiterRun(Processor);
    Exit;
  end;

  Result := False;
end;

function TInlineParser.TryHandleCustomDelimiterRun(const Processor: IMarkdownDelimiterProcessor): Boolean;
begin
  const Run = ScanDelimiterRun;
  if Run.Length < Processor.MinimumLength then
  begin
    Result := False;
    Exit;
  end;

  EmitDelimiterRun(Processor, Run);
  Result := True;
end;

procedure TInlineParser.HandleBackslash;
begin
  const HasNext = (FIndex < Length(FContent));
  if not HasNext then
  begin
    BufferText(Backslash, FIndex, FIndex + 1);
    Inc(FIndex);
    Exit;
  end;

  const Next = FContent[FIndex + 1];

  if Next = LineFeed then
  begin
    FlushText;
    AddBreak(TMarkdownNodeKind.HardLineBreak, FIndex, FIndex + 2);
    Inc(FIndex, 2);
  end
  else if TMarkdownUnescape.IsAsciiPunctuation(Next) then
  begin
    BufferText(Next, FIndex, FIndex + 2);
    Inc(FIndex, 2);
  end
  else
  begin
    BufferText(Backslash, FIndex, FIndex + 1);
    Inc(FIndex);
  end;
end;

procedure TInlineParser.HandleLineEnding;
begin
  const RemovedSpaces = TrimTrailingSpacesFromBuffer;

  FlushText;

  const IsHardBreak = (RemovedSpaces >= HardBreakSpaceCount);
  if IsHardBreak then
  begin
    AddBreak(TMarkdownNodeKind.HardLineBreak, FIndex - RemovedSpaces, FIndex + 1);
  end
  else
  begin
    AddBreak(TMarkdownNodeKind.SoftLineBreak, FIndex, FIndex + 1);
  end;

  Inc(FIndex);
end;

function TInlineParser.TrimTrailingSpacesFromBuffer: Integer;
begin
  Result := 0;

  while (FTextBuffer.Length > 0) and (FTextBuffer.Chars[FTextBuffer.Length - 1] = Space) do
  begin
    FTextBuffer.Length := FTextBuffer.Length - 1;
    Inc(Result);
  end;

  Dec(FTextEnd, Result);
end;

procedure TInlineParser.HandleBackticks;
begin
  const RunStart = FIndex;
  var RunEnd := FIndex;

  while (RunEnd < Length(FContent)) and (FContent[RunEnd + 1] = Backtick) do
  begin
    Inc(RunEnd);
  end;

  const RunLength = (RunEnd - RunStart + 1);
  var SearchIndex := RunEnd + 1;

  while SearchIndex <= Length(FContent) do
  begin
    if FContent[SearchIndex] <> Backtick then
    begin
      Inc(SearchIndex);
      Continue;
    end;

    var CloserEnd := SearchIndex;

    while (CloserEnd < Length(FContent)) and (FContent[CloserEnd + 1] = Backtick) do
    begin
      Inc(CloserEnd);
    end;

    const CloserLength = (CloserEnd - SearchIndex + 1);
    if CloserLength = RunLength then
    begin
      EmitCodeSpan(Copy(FContent, RunEnd + 1, SearchIndex - RunEnd - 1), RunStart, CloserEnd + 1);
      FIndex := CloserEnd + 1;
      Exit;
    end;

    SearchIndex := CloserEnd + 1;
  end;

  BufferText(StringOfChar(Backtick, RunLength), RunStart, RunEnd + 1);
  FIndex := RunEnd + 1;
end;

procedure TInlineParser.EmitCodeSpan(const RawContent: string; const SyntaxStart, SyntaxEnd: Integer);
begin
  var Content := StringReplace(RawContent, LineFeed, Space, [rfReplaceAll]);

  const HasNonSpace = (Content.Trim([Space]) <> '');
  const CanStripPadding = HasNonSpace and (Length(Content) >= 2) and (Content[1] = Space) and
    (Content[Length(Content)] = Space);
  if CanStripPadding then
    Content := Copy(Content, 2, Length(Content) - 2);

  FlushText;

  const Node = TMarkdownTextNode.Create(TMarkdownNodeKind.CodeSpan, Content);
  ApplySegment(Node, SyntaxStart, SyntaxEnd);

  AppendInline(Node);
end;

procedure TInlineParser.HandleLessThan;
begin
  const UriMatch = FUriAutolinkRegex.Match(FContent, FIndex);
  if UriMatch.Success then
  begin
    const Uri = Copy(UriMatch.Value, 2, UriMatch.Length - 2);
    EmitAutolink(Uri, TMarkdownUnescape.NormalizeUri(Uri), FIndex, True);
    Inc(FIndex, UriMatch.Length);
    Exit;
  end;

  var EmailEnd: Integer;
  if TryScanBracketedEmail(EmailEnd) then
  begin
    const Email = Copy(FContent, FIndex + 1, EmailEnd - FIndex - 2);
    EmitAutolink(Email, TMarkdownUnescape.NormalizeUri(MailtoPrefix + Email), FIndex, True);
    FIndex := EmailEnd;
    Exit;
  end;

  var HtmlEnd: Integer;
  if TryScanInlineHtml(HtmlEnd) then
  begin
    FlushText;

    const HtmlNode = TMarkdownTextNode.Create(TMarkdownNodeKind.InlineHtml, Copy(FContent, FIndex, HtmlEnd - FIndex));
    ApplySegment(HtmlNode, FIndex, HtmlEnd);

    AppendInline(HtmlNode);
    FIndex := HtmlEnd;
    Exit;
  end;

  BufferText(LessThan, FIndex, FIndex + 1);
  Inc(FIndex);
end;

function TInlineParser.ContentCharAt(const Index: Integer): Char;
begin
  const IsInside = (Index >= 1) and (Index <= Length(FContent));
  if not IsInside then
  begin
    Result := #0;
    Exit;
  end;

  Result := FContent[Index];
end;

// An address between angle brackets, as the specification defines it: a local
// part, an at sign and one or more domain labels with a dot between them.
// AutolinkEnd is the index past the closing bracket.
function TInlineParser.TryScanBracketedEmail(out AutolinkEnd: Integer): Boolean;
begin
  AutolinkEnd := FIndex;
  Result := False;

  const LocalStart = FIndex + 1;
  var Index := LocalStart;
  while IsBracketedEmailLocalChar(ContentCharAt(Index)) do
  begin
    Inc(Index);
  end;

  const HasLocalPart = (Index > LocalStart) and (ContentCharAt(Index) = '@');
  if not HasLocalPart then
    Exit;

  var HasNextLabel := True;
  while HasNextLabel do
  begin
    if not TryScanEmailDomainLabel(Index + 1, Index) then
      Exit;

    HasNextLabel := (ContentCharAt(Index) = '.');
  end;

  const EndsWithBracket = (ContentCharAt(Index) = GreaterThan);
  if not EndsWithBracket then
    Exit;

  AutolinkEnd := Index + 1;
  Result := True;
end;

// Letters, digits and hyphens, at most 63 of them, with no hyphen at either end.
function TInlineParser.TryScanEmailDomainLabel(const Start: Integer; out LabelEnd: Integer): Boolean;
begin
  LabelEnd := Start;
  while IsAsciiAlphaNumeric(ContentCharAt(LabelEnd)) or (ContentCharAt(LabelEnd) = '-') do
  begin
    Inc(LabelEnd);
  end;

  const LabelLength = LabelEnd - Start;
  const HasValidLength = (LabelLength >= 1) and (LabelLength <= MaxEmailDomainLabelLength);

  Result := HasValidLength and IsAsciiAlphaNumeric(FContent[Start]) and IsAsciiAlphaNumeric(FContent[LabelEnd - 1]);
end;

function TInlineParser.TryScanInlineHtml(out HtmlEnd: Integer): Boolean;
begin
  Result := THtmlTagScanner.TryScanTag(FContent, FIndex, HtmlEnd);
  if Result then
    Exit;

  Result := TryScanHtmlMarkup(HtmlEnd);
end;

// The inline HTML that is not an open or closing tag: a comment, a processing
// instruction, a declaration or a CDATA section, in the order CommonMark tries
// them.
function TInlineParser.TryScanHtmlMarkup(out HtmlEnd: Integer): Boolean;
begin
  HtmlEnd := FIndex;

  if StartsWithAt(EmptyComment, FIndex) then
  begin
    HtmlEnd := FIndex + Length(EmptyComment);
    Result := True;
    Exit;
  end;

  if StartsWithAt(DashComment, FIndex) then
  begin
    HtmlEnd := FIndex + Length(DashComment);
    Result := True;
    Exit;
  end;

  if StartsWithAt(CommentOpener, FIndex) then
  begin
    Result := TryFindMarkupCloser(THtmlMarkupKind.Comment, CommentCloser, FIndex + Length(CommentOpener), HtmlEnd);
    Exit;
  end;

  if StartsWithAt(InstructionOpener, FIndex) then
  begin
    Result := TryFindMarkupCloser(THtmlMarkupKind.ProcessingInstruction, InstructionCloser,
                                  FIndex + Length(InstructionOpener), HtmlEnd);
    Exit;
  end;

  if StartsWithAt(CDataOpener, FIndex) then
  begin
    Result := TryFindMarkupCloser(THtmlMarkupKind.CData, CDataCloser, FIndex + Length(CDataOpener), HtmlEnd);
    Exit;
  end;

  const NameStart = FIndex + Length(DeclarationOpener);
  const IsDeclaration = StartsWithAt(DeclarationOpener, FIndex) and IsAsciiLetter(ContentCharAt(NameStart));
  if IsDeclaration then
  begin
    Result := TryFindMarkupCloser(THtmlMarkupKind.Declaration, GreaterThan, NameStart + 1, HtmlEnd);
    Exit;
  end;

  Result := False;
end;

function TInlineParser.StartsWithAt(const Fragment: string; const Index: Integer): Boolean;
begin
  const Fits = (Index + Length(Fragment) - 1 <= Length(FContent));

  Result := Fits and (StrLComp(PChar(FContent) + Index - 1, PChar(Fragment), Length(Fragment)) = 0);
end;

function TInlineParser.TryFindMarkupCloser(const Kind: THtmlMarkupKind; const Closer: string;
                                           const SearchFrom: Integer; out HtmlEnd: Integer): Boolean;
begin
  HtmlEnd := FIndex;

  const MissingFrom = FMarkupCloserMissingFrom[Kind];
  const IsKnownToBeMissing = (MissingFrom <> NoSearchRecorded) and (SearchFrom >= MissingFrom);
  if IsKnownToBeMissing then
  begin
    Result := False;
    Exit;
  end;

  const CloserStart = Pos(Closer, FContent, SearchFrom);

  Result := (CloserStart > 0);
  if Result then
    HtmlEnd := CloserStart + Length(Closer)
  else
    FMarkupCloserMissingFrom[Kind] := SearchFrom;
end;

procedure TInlineParser.ForgetFailedSearches;
begin
  for var Kind := Low(THtmlMarkupKind) to High(THtmlMarkupKind) do
  begin
    FMarkupCloserMissingFrom[Kind] := NoSearchRecorded;
  end;

  for var DelimiterLength := Low(FMathCloserMissing) to High(FMathCloserMissing) do
  begin
    FMathCloserMissing[DelimiterLength].ContentStart := NoSearchRecorded;
    FMathCloserMissing[DelimiterLength].Stop := NoSearchRecorded;
  end;

  FDeactivatedBracketCount := 0;
  FRefusedDomainStart := NoSearchRecorded;
  FRefusedDomainTailStart := NoSearchRecorded;
end;

// A bracketed autolink is its label between a pair of angle brackets, an
// extended one is the label and nothing else. Either way the label follows the
// source character for character, so its span falls out of its length.
procedure TInlineParser.EmitAutolink(const LabelText, Destination: string; const SyntaxStart: Integer;
                                     const IsBracketed: Boolean);
begin
  FlushText;

  var BracketWidth := 0;
  if IsBracketed then
    BracketWidth := 1;

  const LabelStart = SyntaxStart + BracketWidth;
  const LabelEnd = LabelStart + Length(LabelText);

  const Node = TMarkdownLinkNode.Create(TMarkdownNodeKind.Autolink, Destination, '');
  ApplySegment(Node, SyntaxStart, LabelEnd + BracketWidth);

  const LabelNode = TMarkdownTextNode.Create(TMarkdownNodeKind.Text, LabelText);
  ApplySegment(LabelNode, LabelStart, LabelEnd);

  Node.AddChild(LabelNode);

  AppendInline(Node);
end;

procedure TInlineParser.HandleAmpersand;
begin
  var Decoded: string;
  var Consumed: Integer;

  if TMarkdownUnescape.TryDecodeEntityAt(FContent, FIndex, Decoded, Consumed) then
  begin
    BufferText(Decoded, FIndex, FIndex + Consumed);
    Inc(FIndex, Consumed);
    Exit;
  end;

  BufferText(Ampersand, FIndex, FIndex + 1);
  Inc(FIndex);
end;

procedure TInlineParser.HandleDelimiterRun;
begin
  EmitDelimiterRun(nil, ScanDelimiterRun);
end;

function TInlineParser.ScanDelimiterRun: TDelimiterRun;
begin
  const DelimiterChar = FContent[FIndex];
  const RunStart = FIndex;
  var RunEnd := FIndex;

  while (RunEnd < Length(FContent)) and (FContent[RunEnd + 1] = DelimiterChar) do
  begin
    Inc(RunEnd);
  end;

  Result.Length := (RunEnd - RunStart + 1);

  const BeforeChar = CharBefore(RunStart);
  const AfterChar = CharAfter(RunEnd);
  const FollowedByWhitespace = IsUnicodeWhitespace(AfterChar);
  const FollowedByPunctuation = IsUnicodePunctuation(AfterChar);
  const PrecededByWhitespace = IsUnicodeWhitespace(BeforeChar);
  const PrecededByPunctuation = IsUnicodePunctuation(BeforeChar);
  const LeftFlanking = (not FollowedByWhitespace) and
    ((not FollowedByPunctuation) or PrecededByWhitespace or PrecededByPunctuation);
  const RightFlanking = (not PrecededByWhitespace) and
    ((not PrecededByPunctuation) or FollowedByWhitespace or FollowedByPunctuation);

  Result.CanOpen := LeftFlanking;
  Result.CanClose := RightFlanking;

  const IsUnderscoreRun = (DelimiterChar = Underscore);
  if IsUnderscoreRun then
  begin
    Result.CanOpen := LeftFlanking and ((not RightFlanking) or PrecededByPunctuation);
    Result.CanClose := RightFlanking and ((not LeftFlanking) or FollowedByPunctuation);
  end;
end;

procedure TInlineParser.EmitDelimiterRun(const Processor: IMarkdownDelimiterProcessor; const Run: TDelimiterRun);
begin
  FlushText;

  const DelimiterChar = FContent[FIndex];
  const Node = TMarkdownTextNode.Create(TMarkdownNodeKind.Text, StringOfChar(DelimiterChar, Run.Length));
  ApplySegment(Node, FIndex, FIndex + Run.Length);

  const ChainNode = AppendInline(Node);
  AppendDelimiter(TInlineDelimiter.Create(Node, ChainNode, DelimiterChar, Run.Length, Run.CanOpen, Run.CanClose,
    Processor));

  Inc(FIndex, Run.Length);
end;

function TInlineParser.CharBefore(const Index: Integer): Char;
begin
  const AtContentStart = (Index <= 1);
  if AtContentStart then
  begin
    Result := LineFeed;
    Exit;
  end;

  Result := FContent[Index - 1];
end;

function TInlineParser.CharAfter(const Index: Integer): Char;
begin
  const AtContentEnd = (Index >= Length(FContent));
  if AtContentEnd then
  begin
    Result := LineFeed;
    Exit;
  end;

  Result := FContent[Index + 1];
end;

procedure TInlineParser.HandleOpenBracket;
begin
  FlushText;

  const OpenerNode = TMarkdownTextNode.Create(TMarkdownNodeKind.Text, OpenBracket);
  ApplySegment(OpenerNode, FIndex, FIndex + 1);

  const ChainNode = AppendInline(OpenerNode);
  PushBracket(ChainNode, FIndex + 1, False);

  Inc(FIndex);
end;

procedure TInlineParser.HandleBang;
begin
  const StartsImage = (FIndex < Length(FContent)) and (FContent[FIndex + 1] = OpenBracket);
  if not StartsImage then
  begin
    BufferText(ExclamationMark, FIndex, FIndex + 1);
    Inc(FIndex);
    Exit;
  end;

  FlushText;

  const OpenerNode = TMarkdownTextNode.Create(TMarkdownNodeKind.Text, ImageOpenerText);
  ApplySegment(OpenerNode, FIndex, FIndex + 2);

  const ChainNode = AppendInline(OpenerNode);
  PushBracket(ChainNode, FIndex + 2, True);

  Inc(FIndex, 2);
end;

procedure TInlineParser.PushBracket(const ChainNode: TInlineChainNode; const ContentStart: Integer;
                                    const IsImage: Boolean);
begin
  const HasOpenBrackets = (FBrackets.Count > 0);
  if HasOpenBrackets then
    FBrackets.Last.BracketAfter := True;

  FBrackets.Add(TInlineBracket.Create(ChainNode, ContentStart, FLastDelimiter, IsImage));
end;

procedure TInlineParser.HandleCloseBracket;
begin
  const CloserPos = FIndex;
  Inc(FIndex);

  FlushText;

  const HasOpener = (FBrackets.Count > 0);
  if not HasOpener then
  begin
    BufferText(CloseBracket, CloserPos, CloserPos + 1);
    Exit;
  end;

  const Opener = FBrackets.Last;
  if not Opener.Active then
  begin
    AbandonBracket(CloserPos);
    Exit;
  end;

  var Destination := '';
  var Title := '';
  var Matched := TryParseInlineLinkSuffix(Destination, Title);

  if not Matched then
    Matched := TryResolveReference(Opener, CloserPos, Destination, Title);

  if not Matched then
  begin
    FIndex := CloserPos + 1;
    AbandonBracket(CloserPos);
    Exit;
  end;

  ProcessEmphasis(Opener.DelimiterBottom);

  if not MayWrap(Opener.ChainNode.Next, nil) then
  begin
    FIndex := CloserPos + 1;
    AbandonAllBrackets(CloserPos);
    Exit;
  end;

  EmitLink(Opener, Destination, Title);
end;

procedure TInlineParser.AbandonBracket(const CloserPos: Integer);
begin
  RemoveLastBracket;
  BufferText(CloseBracket, CloserPos, CloserPos + 1);
end;

// A bracket opened further out would wrap the same content and nest as deep,
// so once one link is refused for its depth none of the open brackets can
// become one.
procedure TInlineParser.AbandonAllBrackets(const CloserPos: Integer);
begin
  FBrackets.Clear;
  FDeactivatedBracketCount := 0;
  BufferText(CloseBracket, CloserPos, CloserPos + 1);
end;

function TInlineParser.TryParseInlineLinkSuffix(out Destination, Title: string): Boolean;
begin
  Destination := '';
  Title := '';

  FLinkScanner.Reset(FContent, FIndex);

  const StartsInline = (FLinkScanner.PeekChar = OpenParen);
  if not StartsInline then
  begin
    Result := False;
    Exit;
  end;

  FLinkScanner.Advance(1);
  FLinkScanner.SkipSpacesWithOneNewline;

  var RawDestination: string;
  if not FLinkScanner.TryParseDestination(RawDestination) then
  begin
    Result := False;
    Exit;
  end;

  const BeforeSpaces = FLinkScanner.Position;
  FLinkScanner.SkipSpacesWithOneNewline;

  var RawTitle := '';
  const HasWhitespaceBeforeTitle = (FLinkScanner.Position > BeforeSpaces);
  if HasWhitespaceBeforeTitle then
    FLinkScanner.TryParseTitle(RawTitle);

  FLinkScanner.SkipSpacesWithOneNewline;

  const HasCloser = (FLinkScanner.PeekChar = CloseParen);
  if not HasCloser then
  begin
    Result := False;
    Exit;
  end;

  FLinkScanner.Advance(1);
  FIndex := FLinkScanner.Position;

  const UnescapedDestination = TMarkdownUnescape.Unescape(RawDestination);
  Destination := TMarkdownUnescape.NormalizeUri(UnescapedDestination);
  Title := TMarkdownUnescape.Unescape(RawTitle);
  Result := True;
end;

function TInlineParser.TryResolveReference(const Opener: TInlineBracket; const CloserPos: Integer;
                                           out Destination, Title: string): Boolean;
begin
  Destination := '';
  Title := '';

  FLinkScanner.Reset(FContent, FIndex);

  var LabelContent: string;
  var LabelLength: Integer;

  if FLinkScanner.TryParseLabel(LabelContent, LabelLength) then
    FIndex := FLinkScanner.Position;

  var RefLabel := '';
  var HasLabel := False;

  if LabelLength > CollapsedLabelLength then
  begin
    RefLabel := LabelContent;
    HasLabel := True;
  end
  else if not Opener.BracketAfter then
  begin
    RefLabel := Copy(FContent, Opener.ContentStart, CloserPos - Opener.ContentStart);
    HasLabel := (RefLabel <> '');
  end;

  var Reference: TLinkReference;
  const Resolved = HasLabel and Assigned(FReferenceMap) and FReferenceMap.TryGet(RefLabel, Reference);
  if not Resolved then
  begin
    Result := False;
    Exit;
  end;

  Destination := Reference.Destination;
  Title := Reference.Title;
  Result := True;
end;

// The emphasis inside the brackets is already processed by the time the caller
// gets here, since the depth of the content decides whether it may be wrapped.
procedure TInlineParser.EmitLink(const Opener: TInlineBracket; const Destination, Title: string);
begin
  var Kind := TMarkdownNodeKind.Link;
  if Opener.IsImage then
    Kind := TMarkdownNodeKind.Image;

  const OpenerSegment = Opener.ChainNode.Value.Segment;

  const LinkNode = TMarkdownLinkNode.Create(Kind, Destination, Title);
  ApplyLinkSegment(LinkNode, OpenerSegment.StartOffset);

  const ContentDepth = DeepestNestingBetween(Opener.ChainNode.Next, nil);

  var Walker := Opener.ChainNode.Next;
  while Walker <> nil do
  begin
    const Successor = Walker.Next;
    LinkNode.AddChild(Walker.Value);
    RemoveInlineChainNode(Walker);
    Walker := Successor;
  end;

  RemoveInlineChainNode(Opener.ChainNode);

  const LinkChainNode = AppendInline(LinkNode);
  LinkChainNode.NestingDepth := ContentDepth + 1;

  CloseBracketsAfterLink(Opener.IsImage);
end;

procedure TInlineParser.CloseBracketsAfterLink(const IsImage: Boolean);
begin
  RemoveLastBracket;

  if IsImage then
    Exit;

  DeactivateLinkBrackets;
end;

function TInlineParser.TryParseTaskListMarker: Boolean;
begin
  const AtTaskPosition = FTaskListCandidate and (FIndex = 1);
  if not AtTaskPosition then
  begin
    Result := False;
    Exit;
  end;

  const HasMarkerShape = (Length(FContent) > TaskMarkerLength) and (FContent[1] = OpenBracket) and
    CharInSet(FContent[2], [Space, 'x', 'X']) and (FContent[3] = CloseBracket) and
    CharInSet(FContent[TaskMarkerLength + 1], [Space, Tabulator]);
  if not HasMarkerShape then
  begin
    Result := False;
    Exit;
  end;

  var NodeName := TGfmInlineParser.TaskUncheckedNodeName;

  const IsChecked = (FContent[2] <> Space);
  if IsChecked then
    NodeName := TGfmInlineParser.TaskCheckedNodeName;

  const MarkerNode = TMarkdownCustomInlineNode.Create(NodeName);
  ApplySegment(MarkerNode, FIndex, TaskMarkerLength + 1);

  AppendInline(MarkerNode);
  FIndex := TaskMarkerLength + 1;

  Result := True;
end;

function TInlineParser.TryParseWikiLink: Boolean;
begin
  var Match: TWikiLinkMatch;
  Result := TWikiLinkSyntax.TryMatch(FContent, FIndex, Match);
  if not Result then
    Exit;

  EmitWikiLink(Match);
  FIndex := Match.SyntaxEnd;
end;

procedure TInlineParser.EmitWikiLink(const Match: TWikiLinkMatch);
begin
  FlushText;

  const Target = TWikiLinkSyntax.TextOf(FContent, Match.Target);
  const Heading = TWikiLinkSyntax.TextOf(FContent, Match.Heading);
  const OwnText = TWikiLinkSyntax.TextOf(FContent, Match.Text);
  const Destination = WikiLinkDestination(Target, Heading);

  const Node = TMarkdownWikiLinkNode.Create(Destination, Target, Heading, OwnText);
  ApplySegment(Node, Match.OpenerPos, Match.SyntaxEnd);
  AddWikiLinkShownText(Node, Match);

  AppendInline(Node);
  DeactivateLinkBrackets;
end;

// Without text of its own the link shows where it leads: the target, the
// heading, or both the way a breadcrumb reads. Each part is a node over its own
// source, and the separator one over what stands between them, so a position
// in what the reader sees maps onto the character it came from.
procedure TInlineParser.AddWikiLinkShownText(const Node: TMarkdownAstNode; const Match: TWikiLinkMatch);
begin
  const HasOwnText = (not Match.Text.IsEmpty);
  if HasOwnText then
  begin
    AddWikiLinkPart(Node, Match.Text);
    Exit;
  end;

  const ShowsTarget = (not Match.Target.IsEmpty);
  const ShowsHeading = (not Match.Heading.IsEmpty);
  const IsBreadcrumb = (ShowsTarget and ShowsHeading);

  if ShowsTarget then
    AddWikiLinkPart(Node, Match.Target);

  if IsBreadcrumb then
    AddWikiLinkShownNode(Node, WikiLinkBreadcrumbSeparator, Match.Target.Finish, Match.Heading.Start);

  if ShowsHeading then
    AddWikiLinkPart(Node, Match.Heading);
end;

procedure TInlineParser.AddWikiLinkPart(const Node: TMarkdownAstNode; const Span: TWikiLinkSpan);
begin
  const Part = TWikiLinkSyntax.TextOf(FContent, Span);

  AddWikiLinkShownNode(Node, Part, Span.Start, Span.Finish);
end;

procedure TInlineParser.AddWikiLinkShownNode(const Node: TMarkdownAstNode; const Literal: string;
                                             const ContentStart, ContentEnd: Integer);
begin
  const ShownNode = TMarkdownTextNode.Create(TMarkdownNodeKind.Text, Literal);
  ApplySegment(ShownNode, ContentStart, ContentEnd);

  Node.AddChild(ShownNode);
end;

// A link cannot hold a link, so a bracket opened before one no longer becomes
// a link around it. The brackets a link before this one switched off are
// skipped, which keeps a long row of open brackets in front of many links from
// being walked once per link.
procedure TInlineParser.DeactivateLinkBrackets;
begin
  for var Index := FDeactivatedBracketCount to FBrackets.Count - 1 do
  begin
    const Bracket = FBrackets[Index];

    if not Bracket.IsImage then
      Bracket.Active := False;
  end;

  FDeactivatedBracketCount := FBrackets.Count;
end;

procedure TInlineParser.RemoveLastBracket;
begin
  FBrackets.Delete(FBrackets.Count - 1);
  FDeactivatedBracketCount := Min(FDeactivatedBracketCount, FBrackets.Count);
end;

// The target as a relative address and the heading as the anchor a table of
// contents gives it, so a link to a heading of the document itself scrolls
// there like any other #anchor link.
class function TInlineParser.WikiLinkDestination(const Target, Heading: string): string;
begin
  Result := TMarkdownUnescape.NormalizeUri(Target);

  const HasHeading = (Heading <> '');
  if HasHeading then
  begin
    const Anchor = TMarkdownToc.AnchorFor(Heading);
    Result := Format(WikiLinkDestinationFormat, [Result, Anchor]);
  end;
end;

function TInlineParser.TryParseWwwAutolink: Boolean;
begin
  if not IsExtendedAutolinkBoundary then
  begin
    Result := False;
    Exit;
  end;

  const HasPrefix = (Copy(FContent, FIndex, Length(WwwPrefix)) = WwwPrefix);
  if not HasPrefix then
  begin
    Result := False;
    Exit;
  end;

  var DomainEnd: Integer;
  if not TryScanAutolinkDomain(FIndex, DomainEnd) then
  begin
    Result := False;
    Exit;
  end;

  const LinkEnd = ApplyExtendedAutolinkTrailing(FIndex, ScanExtendedAutolinkEnd(DomainEnd));

  const HasHost = (LinkEnd - FIndex > Length(WwwPrefix));
  if not HasHost then
  begin
    Result := False;
    Exit;
  end;

  const LabelText = Copy(FContent, FIndex, LinkEnd - FIndex);
  EmitAutolink(LabelText, TMarkdownUnescape.NormalizeUri(HttpSchemePrefix + LabelText), FIndex, False);
  FIndex := LinkEnd;

  Result := True;
end;

function TInlineParser.TryParseUrlAutolink: Boolean;
begin
  if not IsExtendedAutolinkBoundary then
  begin
    Result := False;
    Exit;
  end;

  var SchemeLength := 0;

  for var Scheme in UrlAutolinkSchemes do
  begin
    const HasScheme = (Copy(FContent, FIndex, Length(Scheme)) = Scheme);
    if HasScheme then
    begin
      SchemeLength := Length(Scheme);
      Break;
    end;
  end;

  if SchemeLength = 0 then
  begin
    Result := False;
    Exit;
  end;

  var DomainEnd: Integer;
  if not TryScanAutolinkDomain(FIndex + SchemeLength, DomainEnd) then
  begin
    Result := False;
    Exit;
  end;

  const LinkEnd = ApplyExtendedAutolinkTrailing(FIndex, ScanExtendedAutolinkEnd(DomainEnd));

  const HasHost = (LinkEnd > FIndex + SchemeLength);
  if not HasHost then
  begin
    Result := False;
    Exit;
  end;

  const LabelText = Copy(FContent, FIndex, LinkEnd - FIndex);
  EmitAutolink(LabelText, TMarkdownUnescape.NormalizeUri(LabelText), FIndex, False);
  FIndex := LinkEnd;

  Result := True;
end;

function TInlineParser.TryParseEmailAutolink: Boolean;
begin
  var Rewind := 0;

  while (FIndex - Rewind > 1) and IsEmailUserChar(FContent[FIndex - Rewind - 1]) do
  begin
    Inc(Rewind);
  end;

  if Rewind = 0 then
  begin
    Result := False;
    Exit;
  end;

  var DomainEnd: Integer;
  if not TryScanEmailDomain(DomainEnd) then
  begin
    Result := False;
    Exit;
  end;

  if not TryConsumePrecedingChars(Rewind) then
  begin
    Result := False;
    Exit;
  end;

  const LinkStart = FIndex - Rewind;
  const LabelText = Copy(FContent, LinkStart, DomainEnd - LinkStart);
  EmitAutolink(LabelText, TMarkdownUnescape.NormalizeUri(MailtoPrefix + LabelText), LinkStart, False);
  FIndex := DomainEnd;

  Result := True;
end;

function TInlineParser.TryScanEmailDomain(out DomainEnd: Integer): Boolean;
begin
  var Index := FIndex + 1;
  var DotCount := 0;

  while Index <= Length(FContent) do
  begin
    const Current = FContent[Index];

    if IsAsciiAlphaNumeric(Current) or CharInSet(Current, ['-', '_']) then
      Inc(Index)
    else if (Current = '.') and (Index < Length(FContent)) and IsAsciiAlphaNumeric(FContent[Index + 1]) then
    begin
      Inc(DotCount);
      Inc(Index);
    end
    else
      Break;
  end;

  DomainEnd := Index;

  if DotCount = 0 then
  begin
    Result := False;
    Exit;
  end;

  Result := not CharInSet(FContent[Index - 1], ['-', '_']);
end;

function TInlineParser.TryConsumePrecedingChars(const Count: Integer): Boolean;
begin
  const FromBuffer = Min(FTextBuffer.Length, Count);
  var Remaining := Count - FromBuffer;
  var NodesToRemove := 0;
  var PartialTrim := 0;
  var Walker := FLastInline;

  while Remaining > 0 do
  begin
    const CanExamineNode = (Walker <> nil) and (Walker.Value.Kind = TMarkdownNodeKind.Text);
    if not CanExamineNode then
    begin
      Result := False;
      Exit;
    end;

    const LiteralLength = Length((Walker.Value as IMarkdownText).Literal);

    if LiteralLength <= Remaining then
    begin
      Inc(NodesToRemove);
      Dec(Remaining, LiteralLength);
      Walker := Walker.Prev;
    end
    else
    begin
      PartialTrim := Remaining;
      Remaining := 0;
    end;
  end;

  FTextBuffer.Length := FTextBuffer.Length - FromBuffer;
  Dec(FTextEnd, FromBuffer);

  for var RemoveIndex := 1 to NodesToRemove do
  begin
    RemoveTrailingInlineNode;
  end;

  if PartialTrim > 0 then
  begin
    const TrimmedNode = FLastInline.Value as TMarkdownTextNode;
    const Literal = TrimmedNode.GetLiteral;

    TrimmedNode.SetLiteral(Copy(Literal, 1, Length(Literal) - PartialTrim));
    ShrinkSegmentEnd(TrimmedNode, PartialTrim);
  end;

  Result := True;
end;

procedure TInlineParser.RemoveTrailingInlineNode;
begin
  const Node = FLastInline.Value as TMarkdownTextNode;

  const TrailingDelimiterMatches = (FLastDelimiter <> nil) and (FLastDelimiter.Node = Node);
  if TrailingDelimiterMatches then
    RemoveDelimiter(FLastDelimiter);

  RemoveInlineChainNode(FLastInline);
end;

// Inline math follows the Pandoc and Markdig rules: the opening dollar run may
// not be glued to a preceding word and may not be followed by whitespace, the
// closing run may not be preceded by whitespace and may not be glued to a
// following word. This keeps "$100 and $200" ordinary text. A backslash
// escapes the character after it inside the formula, so "\$" never closes.
function TInlineParser.TryParseMath: Boolean;
begin
  const RunLength = DollarRunLength(FIndex);
  const DelimiterLength = Min(RunLength, MaxMathDelimiterLength);
  const ContentStart = FIndex + DelimiterLength;

  const IsBacktickForm = (DelimiterLength = 1) and (ContentStart <= Length(FContent)) and
    (FContent[ContentStart] = Backtick);
  if IsBacktickForm then
  begin
    Result := TryParseBacktickMath;
    Exit;
  end;

  if not IsMathOpener(ContentStart) then
  begin
    Result := False;
    Exit;
  end;

  var ContentEnd: Integer;
  if not TryFindMathCloser(ContentStart, DelimiterLength, ContentEnd) then
  begin
    Result := False;
    Exit;
  end;

  const IsDisplay = (DelimiterLength = MaxMathDelimiterLength);
  EmitMath(Copy(FContent, ContentStart, ContentEnd - ContentStart), IsDisplay, FIndex,
           ContentEnd + DelimiterLength);
  FIndex := ContentEnd + DelimiterLength;

  Result := True;
end;

// The GitLab form: a dollar, a backtick, the formula, a backtick and a dollar.
// The backticks fence the formula off from the rest of the markdown, which is
// why GitHub accepts the form as well.
function TInlineParser.TryParseBacktickMath: Boolean;
begin
  const PrecededByWord = CharBefore(FIndex).IsLetterOrDigit;
  if PrecededByWord then
  begin
    Result := False;
    Exit;
  end;

  const ContentStart = FIndex + Length(BacktickMathCloser);
  const CloserStart = Pos(BacktickMathCloser, FContent, ContentStart);

  const HasContent = (CloserStart > ContentStart);
  if not HasContent then
  begin
    Result := False;
    Exit;
  end;

  EmitMath(Copy(FContent, ContentStart, CloserStart - ContentStart), False, FIndex,
           CloserStart + Length(BacktickMathCloser));
  FIndex := CloserStart + Length(BacktickMathCloser);

  Result := True;
end;

function TInlineParser.DollarRunLength(const StartIndex: Integer): Integer;
begin
  Result := 0;

  while (StartIndex + Result <= Length(FContent)) and (FContent[StartIndex + Result] = Dollar) do
  begin
    Inc(Result);
  end;
end;

function TInlineParser.IsMathOpener(const ContentStart: Integer): Boolean;
begin
  const PrecededByWord = CharBefore(FIndex).IsLetterOrDigit;
  if PrecededByWord then
  begin
    Result := False;
    Exit;
  end;

  const HasContent = (ContentStart <= Length(FContent));
  if not HasContent then
  begin
    Result := False;
    Exit;
  end;

  Result := not IsUnicodeWhitespace(FContent[ContentStart]);
end;

function TInlineParser.TryFindMathCloser(const ContentStart, DelimiterLength: Integer;
                                         out ContentEnd: Integer): Boolean;
begin
  ContentEnd := 0;

  // An opener further on in a stretch that was searched before reads the same
  // characters and finds no closer either.
  const Missing = FMathCloserMissing[DelimiterLength];
  const IsKnownToBeMissing = (Missing.ContentStart <> NoSearchRecorded) and (ContentStart >= Missing.ContentStart) and
    (ContentStart <= Missing.Stop);
  if IsKnownToBeMissing then
  begin
    Result := False;
    Exit;
  end;

  const AllowsLineBreaks = (DelimiterLength = MaxMathDelimiterLength);
  var Index := ContentStart;

  while Index <= Length(FContent) do
  begin
    const Current = FContent[Index];

    // A code span outranks math, so a formula never runs into one; a single
    // dollar formula also stays on its line.
    const BreaksInlineMath = (Current = Backtick) or ((Current = LineFeed) and (not AllowsLineBreaks));
    if BreaksInlineMath then
      Break;

    if Current = Backslash then
    begin
      Inc(Index, 2);
      Continue;
    end;

    if Current <> Dollar then
    begin
      Inc(Index);
      Continue;
    end;

    const RunLength = DollarRunLength(Index);
    const CloserStart = Index + RunLength - DelimiterLength;

    const ClosesHere = (RunLength >= DelimiterLength) and IsMathCloser(ContentStart, CloserStart, DelimiterLength);
    if ClosesHere then
    begin
      ContentEnd := CloserStart;
      Result := True;
      Exit;
    end;

    Inc(Index, RunLength);
  end;

  FMathCloserMissing[DelimiterLength].ContentStart := ContentStart;
  FMathCloserMissing[DelimiterLength].Stop := Index;
  Result := False;
end;

function TInlineParser.IsMathCloser(const ContentStart, CloserStart, DelimiterLength: Integer): Boolean;
begin
  const HasContent = (CloserStart > ContentStart);
  if not HasContent then
  begin
    Result := False;
    Exit;
  end;

  const PrecededByWhitespace = IsUnicodeWhitespace(FContent[CloserStart - 1]);
  if PrecededByWhitespace then
  begin
    Result := False;
    Exit;
  end;

  Result := not CharAfter(CloserStart + DelimiterLength - 1).IsLetterOrDigit;
end;

procedure TInlineParser.EmitMath(const Literal: string; const IsDisplay: Boolean;
                                 const SyntaxStart, SyntaxEnd: Integer);
begin
  FlushText;

  const Node = TMarkdownMathNode.Create(Literal, IsDisplay);
  ApplySegment(Node, SyntaxStart, SyntaxEnd);

  AppendInline(Node);
end;

function TInlineParser.IsExtendedAutolinkBoundary: Boolean;
begin
  const AtContentStart = (FIndex = 1);
  if AtContentStart then
  begin
    Result := True;
    Exit;
  end;

  Result := CharInSet(FContent[FIndex - 1], [Space, Tabulator, LineFeed, CarriageReturn, Asterisk, Underscore, Tilde, OpenParen]);
end;

function TInlineParser.TryScanAutolinkDomain(const StartIndex: Integer; out DomainEnd: Integer): Boolean;
begin
  DomainEnd := StartIndex;

  // A start inside a domain that was refused for an underscore in one of its
  // last two labels ends on the same two labels, so it is refused as well.
  const IsInsideRefusedDomain = (FRefusedDomainStart <> NoSearchRecorded) and (StartIndex >= FRefusedDomainStart) and
    (StartIndex <= FRefusedDomainTailStart);
  if IsInsideRefusedDomain then
  begin
    Result := False;
    Exit;
  end;

  var Index := StartIndex;
  var DotCount := 0;
  var PreviousUnderscores := 0;
  var CurrentUnderscores := 0;
  var PreviousLabelStart := StartIndex;
  var CurrentLabelStart := StartIndex;

  while Index <= Length(FContent) do
  begin
    const Current = FContent[Index];

    if Current = Underscore then
      Inc(CurrentUnderscores)
    else if Current = '.' then
    begin
      PreviousUnderscores := CurrentUnderscores;
      CurrentUnderscores := 0;
      PreviousLabelStart := CurrentLabelStart;
      CurrentLabelStart := Index + 1;
      Inc(DotCount);
    end
    else if (not IsAsciiAlphaNumeric(Current)) and (Current <> '-') then
      Break;

    Inc(Index);
  end;

  DomainEnd := Index;

  const HasUnderscoreInLastLabels = (PreviousUnderscores > 0) or (CurrentUnderscores > 0);
  if HasUnderscoreInLastLabels then
  begin
    FRefusedDomainStart := StartIndex;
    FRefusedDomainTailStart := PreviousLabelStart;
  end;

  Result := (Index > StartIndex) and (DotCount > 0) and (not HasUnderscoreInLastLabels);
end;

function TInlineParser.ScanExtendedAutolinkEnd(const StartIndex: Integer): Integer;
begin
  var Index := StartIndex;

  while (Index <= Length(FContent)) and
    (not CharInSet(FContent[Index], [Space, Tabulator, LineFeed, VerticalTab, FormFeed, CarriageReturn])) and
    (FContent[Index] <> LessThan) do
  begin
    Inc(Index);
  end;

  Result := Index;
end;

function TInlineParser.ApplyExtendedAutolinkTrailing(const StartIndex, CandidateEnd: Integer): Integer;
begin
  var EndIndex := CandidateEnd;

  // Counted once: nothing but a closing parenthesis that is cut off below
  // changes either number.
  var Opens := 0;
  var Closes := 0;

  for var Index := StartIndex to CandidateEnd - 1 do
  begin
    if FContent[Index] = OpenParen then
      Inc(Opens)
    else if FContent[Index] = CloseParen then
      Inc(Closes);
  end;

  while EndIndex > StartIndex do
  begin
    const Current = FContent[EndIndex - 1];

    if CharInSet(Current, ['?', '!', '.', ',', ':', '*', '_', '~', '''', '"']) then
      Dec(EndIndex)
    else if Current = CloseParen then
    begin
      if Closes <= Opens then
        Break;

      Dec(Closes);
      Dec(EndIndex);
    end
    else if Current = ';' then
    begin
      var ScanIndex := EndIndex - 2;

      while (ScanIndex >= StartIndex) and IsAsciiLetter(FContent[ScanIndex]) do
      begin
        Dec(ScanIndex);
      end;

      const IsEntityLike = (ScanIndex < EndIndex - 2) and (ScanIndex >= StartIndex) and
        (FContent[ScanIndex] = Ampersand);
      if IsEntityLike then
        EndIndex := ScanIndex
      else
        Dec(EndIndex);
    end
    else
      Break;
  end;

  Result := EndIndex;
end;

class function TInlineParser.IsAsciiAlphaNumeric(const Value: Char): Boolean;
begin
  Result := CharInSet(Value, ['0'..'9', 'a'..'z', 'A'..'Z']);
end;

class function TInlineParser.IsAsciiLetter(const Value: Char): Boolean;
begin
  Result := CharInSet(Value, ['a'..'z', 'A'..'Z']);
end;

class function TInlineParser.IsEmailUserChar(const Value: Char): Boolean;
begin
  Result := IsAsciiAlphaNumeric(Value) or CharInSet(Value, ['.', '-', '_', '+']);
end;

class function TInlineParser.IsBracketedEmailLocalChar(const Value: Char): Boolean;
begin
  Result := IsAsciiAlphaNumeric(Value) or CharInSet(Value, ['.', '!', '#', '$', '%', '&', '''', '*', '+', '/', '=',
    '?', '^', '_', '`', '{', '|', '}', '~', '-']);
end;

procedure TInlineParser.ProcessEmphasis(const StackBottom: TInlineDelimiter);
begin
  FOpenersBottom.Clear;

  var Closer := FirstDelimiterAbove(StackBottom);

  while Closer <> nil do
  begin
    if not Closer.CanClose then
    begin
      Closer := Closer.Next;
      Continue;
    end;

    const Opener = FindOpener(Closer, StackBottom);
    if Opener <> nil then
    begin
      if MayWrap(Opener.ChainNode.Next, Closer.ChainNode) then
        Closer := ApplyMatch(Opener, Closer)
      else
        Closer := DropDelimitersThrough(Closer, StackBottom);

      Continue;
    end;

    FOpenersBottom.AddOrSetValue(OpenersBottomKey(Closer), Closer.Prev);

    const Unmatched = Closer;
    Closer := Closer.Next;
    if not Unmatched.CanOpen then
      RemoveDelimiter(Unmatched);
  end;

  RemoveDelimitersAbove(StackBottom);
end;

function TInlineParser.FirstDelimiterAbove(const StackBottom: TInlineDelimiter): TInlineDelimiter;
begin
  if StackBottom = nil then
  begin
    Result := FFirstDelimiter;
    Exit;
  end;

  Result := StackBottom.Next;
end;

function TInlineParser.FindOpener(const Closer, StackBottom: TInlineDelimiter): TInlineDelimiter;
begin
  var SearchBottom := StackBottom;
  var BucketBottom: TInlineDelimiter;

  if FOpenersBottom.TryGetValue(OpenersBottomKey(Closer), BucketBottom) then
    SearchBottom := BucketBottom;

  var Candidate := Closer.Prev;

  while (Candidate <> nil) and (Candidate <> StackBottom) and (Candidate <> SearchBottom) do
  begin
    const Matches = Candidate.CanOpen and (Candidate.DelimiterChar = Closer.DelimiterChar) and (Candidate.Count > 0);

    if Matches then
    begin
      const IsEmphasisRun = (Closer.Processor = nil);
      const RuleOfThreeBlocks = IsEmphasisRun and IsRuleOfThreeViolated(Candidate, Closer);
      if not RuleOfThreeBlocks then
      begin
        Result := Candidate;
        Exit;
      end;
    end;

    Candidate := Candidate.Prev;
  end;

  Result := nil;
end;

// The deepest nesting among the nodes from First up to, and not including,
// Stop; nil for Stop runs to the end of the chain.
class function TInlineParser.DeepestNestingBetween(const First, Stop: TInlineChainNode): Integer;
begin
  Result := 0;

  var Walker := First;
  while (Walker <> nil) and (Walker <> Stop) do
  begin
    Result := Max(Result, Walker.NestingDepth);
    Walker := Walker.Next;
  end;
end;

class function TInlineParser.MayWrap(const First, Stop: TInlineChainNode): Boolean;
begin
  Result := (DeepestNestingBetween(First, Stop) < MaxNestingDepth);
end;

// Content that already nests as deep as it may cannot be wrapped again, and
// every delimiter before the closer would wrap that same content. They all
// stay text, and the closer with them. Returns the delimiter after the closer.
function TInlineParser.DropDelimitersThrough(const Last, StackBottom: TInlineDelimiter): TInlineDelimiter;
begin
  Result := Last.Next;

  var Walker := Last;
  while (Walker <> nil) and (Walker <> StackBottom) do
  begin
    const Predecessor = Walker.Prev;
    RemoveDelimiter(Walker);
    Walker := Predecessor;
  end;

  FOpenersBottom.Clear;
end;

function TInlineParser.OpenersBottomKey(const Closer: TInlineDelimiter): Integer;
begin
  var CanOpenOffset := 0;
  if Closer.CanOpen then
    CanOpenOffset := RuleOfThreeDivisor;

  Result := (Ord(Closer.DelimiterChar) * OpenersBottomBucketsPerChar) + CanOpenOffset
    + (Closer.OriginalCount mod RuleOfThreeDivisor);
end;

class function TInlineParser.IsRuleOfThreeViolated(const Opener, Closer: TInlineDelimiter): Boolean;
begin
  const EitherServesBothRoles = (Closer.CanOpen or Opener.CanClose);
  if not EitherServesBothRoles then
  begin
    Result := False;
    Exit;
  end;

  const SumIsMultipleOfThree = (((Opener.OriginalCount + Closer.OriginalCount) mod RuleOfThreeDivisor) = 0);
  const BothAreMultiplesOfThree = ((Opener.OriginalCount mod RuleOfThreeDivisor) = 0) and
    ((Closer.OriginalCount mod RuleOfThreeDivisor) = 0);

  Result := SumIsMultipleOfThree and (not BothAreMultiplesOfThree);
end;

function TInlineParser.ApplyMatch(const Opener, Closer: TInlineDelimiter): TInlineDelimiter;
begin
  const IsCustomRun = (Closer.Processor <> nil);
  if IsCustomRun then
  begin
    const CustomUseCount = Min(Opener.Count, Closer.Count);
    const CustomNode = TMarkdownCustomInlineNode.Create(Closer.Processor.NodeName);
    ApplyContainerSegment(CustomNode, Opener, Closer, CustomUseCount);
    WrapNodesInContainer(Opener, Closer, CustomNode);

    ShrinkDelimiter(Opener, CustomUseCount, False);
    ShrinkDelimiter(Closer, CustomUseCount, True);

    Result := RemoveDepletedDelimiters(Opener, Closer);
    Exit;
  end;

  const UseStrong = (Opener.Count >= StrongDelimiterCount) and (Closer.Count >= StrongDelimiterCount);

  var UseCount := 1;
  if UseStrong then
    UseCount := StrongDelimiterCount;

  var Kind := TMarkdownNodeKind.Emphasis;
  if UseStrong then
    Kind := TMarkdownNodeKind.Strong;

  const Container = TMarkdownAstNode.Create(Kind);
  ApplyContainerSegment(Container, Opener, Closer, UseCount);
  WrapNodesInContainer(Opener, Closer, Container);

  ShrinkDelimiter(Opener, UseCount, False);
  ShrinkDelimiter(Closer, UseCount, True);

  Result := RemoveDepletedDelimiters(Opener, Closer);
end;

procedure TInlineParser.WrapNodesInContainer(const Opener, Closer: TInlineDelimiter;
                                             const Container: TMarkdownAstNode);
begin
  const ContainerNode: IMarkdownNode = Container;
  const ContentDepth = DeepestNestingBetween(Opener.ChainNode.Next, Closer.ChainNode);
  var Walker := Opener.ChainNode.Next;

  while Walker <> Closer.ChainNode do
  begin
    const Successor = Walker.Next;
    Container.AddChild(Walker.Value);
    RemoveInlineChainNode(Walker);
    Walker := Successor;
  end;

  const ContainerChainNode = InsertInlineAfter(Opener.ChainNode, ContainerNode);
  ContainerChainNode.NestingDepth := ContentDepth + 1;
end;

// An opener gives up the characters closest to the content it wraps, so it
// loses its last ones and a closer loses its first ones.
procedure TInlineParser.ShrinkDelimiter(const Delimiter: TInlineDelimiter; const UseCount: Integer;
                                        const FromStart: Boolean);
begin
  Delimiter.Count := Delimiter.Count - UseCount;

  Delimiter.Node.SetLiteral(StringOfChar(Delimiter.DelimiterChar, Delimiter.Count));

  const Segment = Delimiter.Node.GetSegment;
  const IsMapped = (Segment.StartOffset > 0);
  if not IsMapped then
    Exit;

  if FromStart then
    Delimiter.Node.SetSegment(TMarkdownSegment.Create(Segment.StartOffset + UseCount, Segment.EndOffset))
  else
    Delimiter.Node.SetSegment(TMarkdownSegment.Create(Segment.StartOffset, Segment.EndOffset - UseCount));
end;

// The container reaches from the delimiters the opener gives up to the ones the
// closer gives up, so the markers that made it are part of it.
procedure TInlineParser.ApplyContainerSegment(const Container: TMarkdownAstNode;
                                              const Opener, Closer: TInlineDelimiter; const UseCount: Integer);
begin
  const OpenerSegment = Opener.Node.GetSegment;
  const CloserSegment = Closer.Node.GetSegment;

  const AreMapped = (OpenerSegment.StartOffset > 0) and (CloserSegment.StartOffset > 0);
  if not AreMapped then
    Exit;

  Container.SetSegment(TMarkdownSegment.Create(OpenerSegment.EndOffset - UseCount,
                                               CloserSegment.StartOffset + UseCount));
end;

function TInlineParser.RemoveDepletedDelimiters(const Opener, Closer: TInlineDelimiter): TInlineDelimiter;
begin
  var Walker := Closer.Prev;

  while Walker <> Opener do
  begin
    const Predecessor = Walker.Prev;
    RemoveDelimiter(Walker);
    Walker := Predecessor;
  end;

  const OpenerDepleted = (Opener.Count = 0);
  if OpenerDepleted then
  begin
    RemoveInlineChainNode(Opener.ChainNode);
    RemoveDelimiter(Opener);
  end;

  const CloserDepleted = (Closer.Count = 0);
  if not CloserDepleted then
  begin
    Result := Closer;
    Exit;
  end;

  const Successor = Closer.Next;
  RemoveInlineChainNode(Closer.ChainNode);
  RemoveDelimiter(Closer);
  Result := Successor;
end;

procedure TInlineParser.AttachInlinesToParent;
begin
  var Walker := FFirstInline;

  while Walker <> nil do
  begin
    const Successor = Walker.Next;
    FParent.AddChild(Walker.Value);
    Walker.Free;
    Walker := Successor;
  end;

  FFirstInline := nil;
  FLastInline := nil;
end;

procedure TInlineParser.FlushText;
begin
  const HasText = (FTextBuffer.Length > 0);
  if not HasText then
    Exit;

  const Node = TMarkdownTextNode.Create(TMarkdownNodeKind.Text, FTextBuffer.ToString);
  ApplySegment(Node, FTextStart, FTextEnd);

  AppendInline(Node);
  FTextBuffer.Clear;
end;

procedure TInlineParser.AddBreak(const Kind: TMarkdownNodeKind; const ContentStart, ContentEnd: Integer);
begin
  const Node = TMarkdownAstNode.Create(Kind);
  ApplySegment(Node, ContentStart, ContentEnd);

  AppendInline(Node);
end;

// Collects the characters that make up one text node, remembering the stretch
// of content they were read from. An escape or an entity buffers fewer
// characters than it consumed, which is why the caller states both ends.
procedure TInlineParser.BufferText(const Value: string; const ContentStart, ContentEnd: Integer);
begin
  const StartsNode = (FTextBuffer.Length = 0);
  if StartsNode then
    FTextStart := ContentStart;

  FTextEnd := ContentEnd;
  FTextBuffer.Append(Value);
end;

procedure TInlineParser.ApplySegment(const Node: TMarkdownAstNode; const ContentStart, ContentEnd: Integer);
begin
  if FSourceMap = nil then
    Exit;

  const StartOffset = FSourceMap.SourceOffsetOf(ContentStart);
  const EndOffset = FSourceMap.SourceOffsetOf(ContentEnd);

  const IsMapped = (StartOffset > TMarkdownContentSourceMap.UnknownOffset) and (EndOffset >= StartOffset);
  if not IsMapped then
    Exit;

  Node.SetSegment(TMarkdownSegment.Create(StartOffset, EndOffset));
end;

procedure TInlineParser.ApplyLinkSegment(const Node: TMarkdownAstNode; const StartOffset: Integer);
begin
  if FSourceMap = nil then
    Exit;

  const EndOffset = FSourceMap.SourceOffsetOf(FIndex);

  const IsMapped = (StartOffset > TMarkdownContentSourceMap.UnknownOffset) and (EndOffset >= StartOffset);
  if not IsMapped then
    Exit;

  Node.SetSegment(TMarkdownSegment.Create(StartOffset, EndOffset));
end;

procedure TInlineParser.ShrinkSegmentEnd(const Node: TMarkdownAstNode; const Count: Integer);
begin
  const Segment = Node.GetSegment;

  const IsMapped = (Segment.StartOffset > TMarkdownContentSourceMap.UnknownOffset);
  if not IsMapped then
    Exit;

  Node.SetSegment(TMarkdownSegment.Create(Segment.StartOffset, Segment.EndOffset - Count));
end;

function TInlineParser.AppendInline(const Node: IMarkdownNode): TInlineChainNode;
begin
  Result := TInlineChainNode.Create(Node);
  Result.Prev := FLastInline;

  if FLastInline = nil then
    FFirstInline := Result
  else
    FLastInline.Next := Result;

  FLastInline := Result;
end;

function TInlineParser.InsertInlineAfter(const ChainNode: TInlineChainNode; const Node: IMarkdownNode): TInlineChainNode;
begin
  const Inserted = TInlineChainNode.Create(Node);
  Result := Inserted;

  Inserted.Prev := ChainNode;
  Inserted.Next := ChainNode.Next;

  if ChainNode.Next = nil then
    FLastInline := Inserted
  else
    ChainNode.Next.Prev := Inserted;

  ChainNode.Next := Inserted;
end;

procedure TInlineParser.RemoveInlineChainNode(const ChainNode: TInlineChainNode);
begin
  if ChainNode.Prev = nil then
    FFirstInline := ChainNode.Next
  else
    ChainNode.Prev.Next := ChainNode.Next;

  if ChainNode.Next = nil then
    FLastInline := ChainNode.Prev
  else
    ChainNode.Next.Prev := ChainNode.Prev;

  ChainNode.Free;
end;

procedure TInlineParser.ClearInlineChain;
begin
  var Walker := FFirstInline;

  while Walker <> nil do
  begin
    const Successor = Walker.Next;
    Walker.Free;
    Walker := Successor;
  end;

  FFirstInline := nil;
  FLastInline := nil;
end;

procedure TInlineParser.AppendDelimiter(const Delimiter: TInlineDelimiter);
begin
  Delimiter.Prev := FLastDelimiter;

  if FLastDelimiter = nil then
    FFirstDelimiter := Delimiter
  else
    FLastDelimiter.Next := Delimiter;

  FLastDelimiter := Delimiter;
end;

procedure TInlineParser.RemoveDelimiter(const Delimiter: TInlineDelimiter);
begin
  if Delimiter.Prev = nil then
    FFirstDelimiter := Delimiter.Next
  else
    Delimiter.Prev.Next := Delimiter.Next;

  if Delimiter.Next = nil then
    FLastDelimiter := Delimiter.Prev
  else
    Delimiter.Next.Prev := Delimiter.Prev;

  Delimiter.Free;
end;

procedure TInlineParser.RemoveDelimitersAbove(const StackBottom: TInlineDelimiter);
begin
  while FLastDelimiter <> StackBottom do
  begin
    RemoveDelimiter(FLastDelimiter);
  end;
end;

procedure TInlineParser.ClearDelimiterStack;
begin
  RemoveDelimitersAbove(nil);
end;

class function TInlineParser.IsUnicodeWhitespace(const Value: Char): Boolean;
begin
  Result := Value.IsWhiteSpace;
end;

class function TInlineParser.IsUnicodePunctuation(const Value: Char): Boolean;
begin
  Result := Value.IsPunctuation or Value.IsSymbol;
end;

constructor TInlineParserContext.Create(const Engine: TInlineParser);
begin
  inherited Create;

  FEngine := Engine;
end;

function TInlineParserContext.GetContent: string;
begin
  Result := FEngine.FContent;
end;

function TInlineParserContext.GetPosition: Integer;
begin
  Result := FEngine.FIndex;
end;

constructor TCommonMarkInlineParser.Create(const Kind: TCommonMarkInlineKind);
begin
  inherited Create;

  FKind := Kind;
end;

function TCommonMarkInlineParser.GetName: string;
begin
  Result := Names[FKind];
end;

function TCommonMarkInlineParser.TryParse(const Context: IMarkdownInlineParserContext): Boolean;
begin
  const Engine = (Context as TInlineParserContext).Engine;

  case FKind of
    TCommonMarkInlineKind.Backslash:
      Engine.HandleBackslash;
    TCommonMarkInlineKind.LineEnding:
      Engine.HandleLineEnding;
    TCommonMarkInlineKind.EmphasisRun:
      Engine.HandleDelimiterRun;
    TCommonMarkInlineKind.CodeSpan:
      Engine.HandleBackticks;
    TCommonMarkInlineKind.AngleBracket:
      Engine.HandleLessThan;
    TCommonMarkInlineKind.Entity:
      Engine.HandleAmpersand;
    TCommonMarkInlineKind.LinkOpener:
      Engine.HandleOpenBracket;
    TCommonMarkInlineKind.ImageOpener:
      Engine.HandleBang;
    TCommonMarkInlineKind.LinkCloser:
      Engine.HandleCloseBracket;
  else
    raise EMarkdownError.CreateFmt('Unhandled inline kind: %d', [Ord(FKind)]);
  end;

  Result := True;
end;

function TMathInlineParser.GetName: string;
begin
  Result := MathParserName;
end;

function TMathInlineParser.TryParse(const Context: IMarkdownInlineParserContext): Boolean;
begin
  const Engine = (Context as TInlineParserContext).Engine;

  Result := Engine.TryParseMath;
end;

function TWikiLinkInlineParser.GetName: string;
begin
  Result := ParserName;
end;

function TWikiLinkInlineParser.TryParse(const Context: IMarkdownInlineParserContext): Boolean;
begin
  const Engine = (Context as TInlineParserContext).Engine;

  Result := Engine.TryParseWikiLink;
end;

constructor TGfmInlineParser.Create(const Kind: TGfmInlineKind);
begin
  inherited Create;

  FKind := Kind;
end;

function TGfmInlineParser.GetName: string;
begin
  Result := Names[FKind];
end;

function TGfmInlineParser.TryParse(const Context: IMarkdownInlineParserContext): Boolean;
begin
  const Engine = (Context as TInlineParserContext).Engine;

  case FKind of
    TGfmInlineKind.TaskListMarker:
      Result := Engine.TryParseTaskListMarker;
    TGfmInlineKind.WwwAutolink:
      Result := Engine.TryParseWwwAutolink;
    TGfmInlineKind.UrlAutolink:
      Result := Engine.TryParseUrlAutolink;
  else
    Result := Engine.TryParseEmailAutolink;
  end;
end;

end.

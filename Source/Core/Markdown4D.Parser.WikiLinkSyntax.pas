unit Markdown4D.Parser.WikiLinkSyntax;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

type
  // A stretch of the content without the blanks around it. Finish is the
  // index after its last character, so an empty stretch still says where it
  // would have stood.
  TWikiLinkSpan = record
    Start: Integer;
    Finish: Integer;
    function IsEmpty: Boolean;
  end;

  // Where the parts of [[target#heading|text]] stand in the content, 1-based.
  // SeparatorPos is 0 for a link without text.
  TWikiLinkMatch = record
    OpenerPos: Integer;
    SeparatorPos: Integer;
    CloserPos: Integer;
    SyntaxEnd: Integer;
    Target: TWikiLinkSpan;
    Heading: TWikiLinkSpan;
    Text: TWikiLinkSpan;
  end;

  // The inline parser, the table row splitter and the editor's highlighter
  // each ask here whether [[ starts a link, so the three never disagree on
  // where one ends or on what stays text.
  TWikiLinkSyntax = class
  private
    const
      HeadingMark = '#';
      TocMarkerTarget = '_TOC_';
      TextSeparator = '|';
    class function IsEscapedOrEmbed(const Content: string; const OpenerPos: Integer): Boolean; static;
    class function IsEscaped(const Content: string; const Index: Integer): Boolean; static;
    class function TryFindCloser(const Content: string; const ContentStart: Integer;
                                 out CloserPos: Integer): Boolean; static;
    class function OpensCodeSpan(const Content: string; const Index: Integer): Boolean; static;
    class function BacktickRunEnd(const Content: string; const RunStart: Integer): Integer; static;
    class function TryFindBacktickRun(const Content: string; const From, RunLength: Integer;
                                      out RunEnd: Integer): Boolean; static;
    class function MatchOf(const Content: string; const OpenerPos, CloserPos: Integer): TWikiLinkMatch; static;
    class function TrimmedSpan(const Content: string; const Start, Finish: Integer): TWikiLinkSpan; static;
    class function IndexOfCharIn(const Content: string; const Value: Char;
                                 const Start, Finish: Integer): Integer; static;
    class function LeadsSomewhere(const Content: string; const Match: TWikiLinkMatch): Boolean; static;

  public
    const
      BracketLength = 2;
    class function TryMatch(const Content: string; const OpenerPos: Integer;
                            out Match: TWikiLinkMatch): Boolean; static;
    // Where a code span that opens with the backtick run at RunStart ends:
    // after the run that closes it, or after the opening run when none does.
    class function CodeSpanEndAt(const Content: string; const RunStart: Integer): Integer; static;
    class function TextOf(const Content: string; const Span: TWikiLinkSpan): string; static;
  end;

implementation

uses
  System.SysUtils,
  Markdown4D.Defines;

function TWikiLinkSpan.IsEmpty: Boolean;
begin
  Result := (Finish <= Start);
end;

class function TWikiLinkSyntax.TryMatch(const Content: string; const OpenerPos: Integer;
                                        out Match: TWikiLinkMatch): Boolean;
begin
  Match := Default(TWikiLinkMatch);
  Result := False;

  const StartsWithBrackets = ((OpenerPos >= 1) and (OpenerPos < Length(Content)) and
                              (Content[OpenerPos] = OpenBracket) and
                              (Content[OpenerPos + 1] = OpenBracket));
  if not StartsWithBrackets then
    Exit;

  if IsEscapedOrEmbed(Content, OpenerPos) then
    Exit;

  var CloserPos: Integer;
  if not TryFindCloser(Content, OpenerPos + BracketLength, CloserPos) then
    Exit;

  Match := MatchOf(Content, OpenerPos, CloserPos);
  Result := LeadsSomewhere(Content, Match);
end;

// ![[note]] is how Obsidian embeds a note, which this syntax does not read. The
// inline parser never sees such brackets, but a table row and a line in the
// editor do.
class function TWikiLinkSyntax.IsEscapedOrEmbed(const Content: string; const OpenerPos: Integer): Boolean;
begin
  if IsEscaped(Content, OpenerPos) then
  begin
    Result := True;
    Exit;
  end;

  const BangPos = OpenerPos - 1;
  const FollowsBang = ((BangPos >= 1) and (Content[BangPos] = ExclamationMark));
  Result := (FollowsBang and not IsEscaped(Content, BangPos));
end;

// Backslashes pair off, so only an odd run escapes the character after it.
class function TWikiLinkSyntax.IsEscaped(const Content: string; const Index: Integer): Boolean;
begin
  var BackslashCount := 0;

  while (Index - BackslashCount > 1) and (Content[Index - BackslashCount - 1] = Backslash) do
  begin
    Inc(BackslashCount);
  end;

  Result := Odd(BackslashCount);
end;

// A line break, another opening bracket or a single closing bracket ends the
// search without a closer, so a run of unclosed [[ costs no more than its
// length to refuse. A code span binds tighter than any link, so one that
// opens between the brackets leaves them as text.
class function TWikiLinkSyntax.TryFindCloser(const Content: string; const ContentStart: Integer;
                                             out CloserPos: Integer): Boolean;
begin
  Result := False;
  CloserPos := 0;

  var Index := ContentStart;
  while Index <= Length(Content) do
  begin
    const Current = Content[Index];

    const EndsSearch = ((Current = LineFeed) or (Current = OpenBracket));
    if EndsSearch then
      Exit;

    const IsCloseBracket = (Current = CloseBracket);
    if IsCloseBracket then
    begin
      Result := ((Index < Length(Content)) and (Content[Index + 1] = CloseBracket));
      if Result then
        CloserPos := Index;
      Exit;
    end;

    if OpensCodeSpan(Content, Index) then
      Exit;

    Inc(Index);
  end;
end;

class function TWikiLinkSyntax.OpensCodeSpan(const Content: string; const Index: Integer): Boolean;
begin
  const StartsRun = ((Content[Index] = Backtick) and not IsEscaped(Content, Index));
  if not StartsRun then
  begin
    Result := False;
    Exit;
  end;

  const RunEnd = BacktickRunEnd(Content, Index);
  const CodeSpanEnd = CodeSpanEndAt(Content, Index);
  Result := (CodeSpanEnd > RunEnd);
end;

class function TWikiLinkSyntax.CodeSpanEndAt(const Content: string; const RunStart: Integer): Integer;
begin
  const RunEnd = BacktickRunEnd(Content, RunStart);
  const RunLength = RunEnd - RunStart;

  var CloserEnd: Integer;
  if TryFindBacktickRun(Content, RunEnd, RunLength, CloserEnd) then
    Result := CloserEnd
  else
    Result := RunEnd;
end;

class function TWikiLinkSyntax.BacktickRunEnd(const Content: string; const RunStart: Integer): Integer;
begin
  Result := RunStart;

  while (Result <= Length(Content)) and (Content[Result] = Backtick) do
  begin
    Inc(Result);
  end;
end;

class function TWikiLinkSyntax.TryFindBacktickRun(const Content: string; const From, RunLength: Integer;
                                                  out RunEnd: Integer): Boolean;
begin
  Result := False;
  RunEnd := 0;

  var Index := From;
  while Index <= Length(Content) do
  begin
    const IsBacktick = (Content[Index] = Backtick);
    if not IsBacktick then
    begin
      Inc(Index);
      Continue;
    end;

    const CandidateEnd = BacktickRunEnd(Content, Index);
    const HasSameLength = (CandidateEnd - Index = RunLength);
    if HasSameLength then
    begin
      RunEnd := CandidateEnd;
      Result := True;
      Exit;
    end;

    Index := CandidateEnd;
  end;
end;

// The first pipe ends the address and starts the text; the first number sign
// in the address starts the heading. Obsidian writes that pipe as \| inside a
// table, and the backslash belongs to neither the target nor the heading,
// wherever the link stands.
class function TWikiLinkSyntax.MatchOf(const Content: string; const OpenerPos, CloserPos: Integer): TWikiLinkMatch;
begin
  const ContentStart = OpenerPos + BracketLength;

  Result.OpenerPos := OpenerPos;
  Result.CloserPos := CloserPos;
  Result.SyntaxEnd := CloserPos + BracketLength;
  Result.SeparatorPos := IndexOfCharIn(Content, TextSeparator, ContentStart, CloserPos);
  Result.Text := TrimmedSpan(Content, CloserPos, CloserPos);

  var AddressEnd := CloserPos;

  const HasText = (Result.SeparatorPos > 0);
  if HasText then
  begin
    AddressEnd := Result.SeparatorPos;
    Result.Text := TrimmedSpan(Content, Result.SeparatorPos + 1, CloserPos);

    const IsEscapedPipe = ((Result.SeparatorPos > ContentStart) and
                           (Content[Result.SeparatorPos - 1] = Backslash));
    if IsEscapedPipe then
      Dec(AddressEnd);
  end;

  var TargetEnd := AddressEnd;
  Result.Heading := TrimmedSpan(Content, AddressEnd, AddressEnd);

  const HeadingMarkPos = IndexOfCharIn(Content, HeadingMark, ContentStart, AddressEnd);
  const HasHeading = (HeadingMarkPos > 0);
  if HasHeading then
  begin
    TargetEnd := HeadingMarkPos;
    Result.Heading := TrimmedSpan(Content, HeadingMarkPos + 1, AddressEnd);
  end;

  Result.Target := TrimmedSpan(Content, ContentStart, TargetEnd);
end;

class function TWikiLinkSyntax.TrimmedSpan(const Content: string; const Start, Finish: Integer): TWikiLinkSpan;
begin
  Result.Start := Start;
  Result.Finish := Finish;

  while (Result.Start < Result.Finish) and CharInSet(Content[Result.Start], [Space, Tab]) do
  begin
    Inc(Result.Start);
  end;

  while (Result.Finish > Result.Start) and CharInSet(Content[Result.Finish - 1], [Space, Tab]) do
  begin
    Dec(Result.Finish);
  end;
end;

class function TWikiLinkSyntax.IndexOfCharIn(const Content: string; const Value: Char;
                                              const Start, Finish: Integer): Integer;
begin
  Result := 0;

  for var Index := Start to Finish - 1 do
  begin
    const IsFound = (Content[Index] = Value);
    if IsFound then
    begin
      Result := Index;
      Exit;
    end;
  end;
end;

// [[_TOC_]] is the table of contents marker, which the table of contents
// extension finds in the plain text of a paragraph that holds nothing else.
// It stays text wherever it stands, so a sentence that mentions it reads the
// same with the extension on or off.
class function TWikiLinkSyntax.LeadsSomewhere(const Content: string; const Match: TWikiLinkMatch): Boolean;
begin
  const PointsNowhere = (Match.Target.IsEmpty and Match.Heading.IsEmpty);
  if PointsNowhere then
  begin
    Result := False;
    Exit;
  end;

  const Target = TextOf(Content, Match.Target);
  const IsTocMarker = (Match.Heading.IsEmpty and
                       Match.Text.IsEmpty and
                       SameText(Target, TocMarkerTarget));
  Result := not IsTocMarker;
end;

class function TWikiLinkSyntax.TextOf(const Content: string; const Span: TWikiLinkSpan): string;
begin
  Result := Copy(Content, Span.Start, Span.Finish - Span.Start);
end;

end.

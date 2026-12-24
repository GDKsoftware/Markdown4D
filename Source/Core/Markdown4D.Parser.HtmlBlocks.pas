unit Markdown4D.Parser.HtmlBlocks;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.RegularExpressions;

type
  THtmlBlockKind = (
    RawTextElement,
    Comment,
    ProcessingInstruction,
    Declaration,
    CData,
    BlockElement,
    CompleteTag
  );

  THtmlBlockScanner = class
  private
    const
      FirstKind = THtmlBlockKind.RawTextElement;
      LastKind = THtmlBlockKind.CompleteTag;
      LastPatternKind = THtmlBlockKind.BlockElement;
      LastLineTerminatedKind = THtmlBlockKind.CData;
      InterruptingKindLimit = THtmlBlockKind.CompleteTag;
      BlockTagNames = 'address|article|aside|base|basefont|blockquote|body|caption|center|col|colgroup|dd|details|'
        + 'dialog|dir|div|dl|dt|fieldset|figcaption|figure|footer|form|frame|frameset|h[123456]|head|header|hr|'
        + 'html|iframe|legend|li|link|main|menu|menuitem|nav|noframes|ol|optgroup|option|p|param|search|section|'
        + 'summary|table|tbody|td|tfoot|th|thead|title|tr|track|ul';
    var
      FOpenPatterns: array[FirstKind..LastPatternKind] of TRegEx;
      FClosePatterns: array[FirstKind..LastLineTerminatedKind] of TRegEx;
    function StartsKind(const Kind: THtmlBlockKind; const LineRest: string): Boolean;
    class function IsCompleteTagLine(const LineRest: string): Boolean; static;

  public
    const
      // For code that builds its own expressions; the parser reads tags with
      // THtmlTagScanner. The message of a deprecation has to be a literal,
      // hence its repetition. Each is built from the ones before it, which
      // the compiler would report as a use of them.
      {$WARN SYMBOL_DEPRECATED OFF}
      TagName = '[A-Za-z][A-Za-z0-9-]*' deprecated 'Use THtmlTagScanner';
      AttributeName = '[a-zA-Z_:][a-zA-Z0-9:._-]*' deprecated 'Use THtmlTagScanner';
      AttributeValue = '(?:[^"''=<>`\x00-\x20]+|''[^'']*''|"[^"]*")' deprecated 'Use THtmlTagScanner';
      AttributeValueSpec = '\s*=\s*' + AttributeValue deprecated 'Use THtmlTagScanner';
      Attribute = '\s+' + AttributeName + '(?:' + AttributeValueSpec + ')?' deprecated 'Use THtmlTagScanner';
      OpenTag = '<' + TagName + '(?:' + Attribute + ')*\s*/?>' deprecated 'Use THtmlTagScanner';
      CloseTag = '</' + TagName + '\s*>' deprecated 'Use THtmlTagScanner';
      {$WARN SYMBOL_DEPRECATED DEFAULT}
    class function EndsAtBlankLine(const Kind: THtmlBlockKind): Boolean;
    constructor Create;
    function TryMatchStart(const LineRest: string; const AllowInterruptingKind: Boolean; out Kind: THtmlBlockKind): Boolean;
    function EndsOnSameLine(const Kind: THtmlBlockKind; const LineRest: string): Boolean;
  end;

implementation

uses
  Markdown4D.Parser.HtmlTags;

{ THtmlBlockScanner }

class function THtmlBlockScanner.EndsAtBlankLine(const Kind: THtmlBlockKind): Boolean;
begin
  Result := (Kind > LastLineTerminatedKind);
end;

constructor THtmlBlockScanner.Create;
begin
  inherited Create;

  FOpenPatterns[THtmlBlockKind.RawTextElement] := TRegEx.Create('^<(?:script|pre|textarea|style)(?:\s|>|$)', [roIgnoreCase]);
  FOpenPatterns[THtmlBlockKind.Comment] := TRegEx.Create('^<!--');
  FOpenPatterns[THtmlBlockKind.ProcessingInstruction] := TRegEx.Create('^<\?');
  FOpenPatterns[THtmlBlockKind.Declaration] := TRegEx.Create('^<![A-Za-z]');
  FOpenPatterns[THtmlBlockKind.CData] := TRegEx.Create('^<!\[CDATA\[');
  FOpenPatterns[THtmlBlockKind.BlockElement] := TRegEx.Create('^</?(?:' + BlockTagNames + ')(?:\s|/?>|$)', [roIgnoreCase]);

  FClosePatterns[THtmlBlockKind.RawTextElement] := TRegEx.Create('</(?:script|pre|textarea|style)>', [roIgnoreCase]);
  FClosePatterns[THtmlBlockKind.Comment] := TRegEx.Create('-->');
  FClosePatterns[THtmlBlockKind.ProcessingInstruction] := TRegEx.Create('\?>');
  FClosePatterns[THtmlBlockKind.Declaration] := TRegEx.Create('>');
  FClosePatterns[THtmlBlockKind.CData] := TRegEx.Create('\]\]>');
end;

function THtmlBlockScanner.TryMatchStart(const LineRest: string; const AllowInterruptingKind: Boolean;
                                         out Kind: THtmlBlockKind): Boolean;
begin
  Kind := FirstKind;

  for var Candidate := FirstKind to LastKind do
  begin
    const RequiresNonInterrupting = (Candidate = InterruptingKindLimit) and (not AllowInterruptingKind);
    if RequiresNonInterrupting then
      Continue;

    if StartsKind(Candidate, LineRest) then
    begin
      Kind := Candidate;
      Result := True;
      Exit;
    end;
  end;

  Result := False;
end;

function THtmlBlockScanner.StartsKind(const Kind: THtmlBlockKind; const LineRest: string): Boolean;
begin
  if Kind = THtmlBlockKind.CompleteTag then
    Result := IsCompleteTagLine(LineRest)
  else
    Result := FOpenPatterns[Kind].IsMatch(LineRest);
end;

// One open or closing tag with nothing but whitespace after it.
class function THtmlBlockScanner.IsCompleteTagLine(const LineRest: string): Boolean;
begin
  var TagEnd: Integer;
  if not THtmlTagScanner.TryScanTag(LineRest, 1, TagEnd) then
  begin
    Result := False;
    Exit;
  end;

  Result := (THtmlTagScanner.WhitespaceEnd(LineRest, TagEnd) > Length(LineRest));
end;

function THtmlBlockScanner.EndsOnSameLine(const Kind: THtmlBlockKind; const LineRest: string): Boolean;
begin
  const IsLineTerminated = (Kind >= FirstKind) and (Kind <= LastLineTerminatedKind);
  if not IsLineTerminated then
  begin
    Result := False;
    Exit;
  end;

  Result := FClosePatterns[Kind].IsMatch(LineRest);
end;

end.

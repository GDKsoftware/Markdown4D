unit Markdown4D.Layout.InlineHtml;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

type
  // What a tag inside a paragraph does to the text after it, following the
  // subset GitHub renders. Hidden tags show nothing themselves; the text
  // between them stays. A quote puts quotation marks around its text.
  TInlineHtmlEffect = (Hidden, Bold, Italic, Code, Strikethrough, Underline, Subscript, Superscript, Small, Mark,
    Quote, LineBreak, Link);

  TInlineHtmlTag = record
  private
    const
      CommentStart = '<!--';
      TagPattern = '^<\s*(/?)\s*([A-Za-z][A-Za-z0-9-]*)';
      HrefPattern = '\bhref\s*=\s*(?:"([^"]*)"|''([^'']*)''|([^\s>]+))';

  public
    Name: string;
    IsClosing: Boolean;
    IsComment: Boolean;
    Href: string;
    class function Parse(const Literal: string): TInlineHtmlTag; static;
    // The one list of tags a paragraph draws; an HTML block keeps the same tags.
    class function EffectOf(const Name: string): TInlineHtmlEffect; static;
    function Effect: TInlineHtmlEffect;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions;

class function TInlineHtmlTag.Parse(const Literal: string): TInlineHtmlTag;
begin
  Result := Default(TInlineHtmlTag);

  const Trimmed = Literal.Trim;
  Result.IsComment := Trimmed.StartsWith(CommentStart);
  if Result.IsComment then
    Exit;

  const TagMatch = TRegEx.Match(Trimmed, TagPattern);
  if not TagMatch.Success then
    Exit;

  Result.IsClosing := (TagMatch.Groups[1].Value = '/');
  Result.Name := TagMatch.Groups[2].Value.ToLower;

  const HrefMatch = TRegEx.Match(Trimmed, HrefPattern, [roIgnoreCase]);
  if not HrefMatch.Success then
    Exit;

  // Only the alternative that matched holds a value; the others come back empty.
  for var Group := 1 to HrefMatch.Groups.Count - 1 do
  begin
    const Value = HrefMatch.Groups[Group].Value;
    if Value <> '' then
    begin
      Result.Href := Value;
      Exit;
    end;
  end;
end;

// GitHub drops <u> and everything else outside its subset, keeping the text.
class function TInlineHtmlTag.EffectOf(const Name: string): TInlineHtmlEffect;
begin
  if MatchText(Name, ['b', 'strong']) then
    Result := TInlineHtmlEffect.Bold
  else if MatchText(Name, ['i', 'em', 'var', 'cite', 'dfn']) then
    Result := TInlineHtmlEffect.Italic
  else if MatchText(Name, ['code', 'kbd', 'samp', 'tt']) then
    Result := TInlineHtmlEffect.Code
  else if MatchText(Name, ['s', 'del', 'strike']) then
    Result := TInlineHtmlEffect.Strikethrough
  else if MatchText(Name, ['ins']) then
    Result := TInlineHtmlEffect.Underline
  else if MatchText(Name, ['sub']) then
    Result := TInlineHtmlEffect.Subscript
  else if MatchText(Name, ['sup']) then
    Result := TInlineHtmlEffect.Superscript
  else if MatchText(Name, ['small']) then
    Result := TInlineHtmlEffect.Small
  else if MatchText(Name, ['mark']) then
    Result := TInlineHtmlEffect.Mark
  else if MatchText(Name, ['q']) then
    Result := TInlineHtmlEffect.Quote
  else if MatchText(Name, ['br']) then
    Result := TInlineHtmlEffect.LineBreak
  else if MatchText(Name, ['a']) then
    Result := TInlineHtmlEffect.Link
  else
    Result := TInlineHtmlEffect.Hidden;
end;

function TInlineHtmlTag.Effect: TInlineHtmlEffect;
begin
  Result := EffectOf(Name);
end;

end.

unit Markdown4D.Parser.FrontMatterSyntax;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Defines;

type
  // The fences of a YAML front matter block, as GitHub, Jekyll, Hugo and
  // Markdig read them: exactly three dashes to open on the first line of the
  // document, and exactly three dashes or three dots to close, each followed
  // by blanks at most. The block parser and the streaming parser both ask
  // here, so they never disagree on where a block ends.
  TFrontMatterSyntax = class
  private
    const
      Blanks: array[0..1] of Char = (Space, Tab);
    class function FenceOf(const Line: string): string; static;
    class function FirstLineIsOpeningFence(const Source: string): Boolean; static;

  public
    const
      Fence = '---';
      AlternateClosingFence = '...';
      KeySeparator = ':';
      CommentMark = '#';
      ListItemMark = '-';
    class function IsOpeningFence(const Line: string): Boolean; static;
    class function TryMatchClosingFence(const Line: string; out ClosingFence: string): Boolean; static;
    // Whether a closing fence follows the first line of Source. Lines end the
    // way the block parser reads them: at a line feed, a carriage return, or
    // the two together.
    class function HasClosingFence(const Source: string): Boolean; static;
    // Whether Source opens a front matter block that no line closes yet, so
    // text still to come can turn its first lines into front matter.
    class function OpensUnclosedBlock(const Source: string): Boolean; static;
    // Whether Source starts with front matter: an opening line and, later, a
    // closing one.
    class function OpensClosedBlock(const Source: string): Boolean; static;
    // Where the colon that ends the key of a property stands: the first one a
    // blank or the end of the line follows, on a line that starts at the left
    // margin with neither a comment nor a list item. 0 for any other line.
    class function KeySeparatorIndex(const Line: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Markdown4D.Parser.LineReader;

class function TFrontMatterSyntax.IsOpeningFence(const Line: string): Boolean;
begin
  Result := (FenceOf(Line) = Fence);
end;

class function TFrontMatterSyntax.TryMatchClosingFence(const Line: string; out ClosingFence: string): Boolean;
begin
  ClosingFence := FenceOf(Line);

  Result := (ClosingFence = Fence) or (ClosingFence = AlternateClosingFence);
  if not Result then
    ClosingFence := '';
end;

class function TFrontMatterSyntax.FenceOf(const Line: string): string;
begin
  Result := Line.TrimRight(Blanks);
end;

class function TFrontMatterSyntax.HasClosingFence(const Source: string): Boolean;
begin
  Result := False;

  const Reader = TLineReader.Create(Source);
  try
    var Line: TSourceLine;
    const HasFirstLine = Reader.TryReadLine(Line);
    if not HasFirstLine then
      Exit;

    var ClosingFence: string;
    while (not Result) and Reader.TryReadLine(Line) do
    begin
      Result := TryMatchClosingFence(Line.Text, ClosingFence);
    end;
  finally
    Reader.Free;
  end;
end;

class function TFrontMatterSyntax.OpensUnclosedBlock(const Source: string): Boolean;
begin
  Result := (FirstLineIsOpeningFence(Source) and not HasClosingFence(Source));
end;

class function TFrontMatterSyntax.OpensClosedBlock(const Source: string): Boolean;
begin
  Result := (FirstLineIsOpeningFence(Source) and HasClosingFence(Source));
end;

class function TFrontMatterSyntax.KeySeparatorIndex(const Line: string): Integer;
begin
  Result := 0;

  const StartsAProperty = ((Line <> '') and not CharInSet(Line[1], [Space, Tab, CommentMark, ListItemMark]));
  if not StartsAProperty then
    Exit;

  for var Index := 1 to Length(Line) do
  begin
    const EndsKey = ((Line[Index] = KeySeparator) and
                     ((Index = Length(Line)) or CharInSet(Line[Index + 1], [Space, Tab])));
    if EndsKey then
    begin
      Result := Index;
      Exit;
    end;
  end;
end;

class function TFrontMatterSyntax.FirstLineIsOpeningFence(const Source: string): Boolean;
begin
  const Reader = TLineReader.Create(Source);
  try
    var Line: TSourceLine;
    Result := (Reader.TryReadLine(Line) and IsOpeningFence(Line.Text));
  finally
    Reader.Free;
  end;
end;

end.

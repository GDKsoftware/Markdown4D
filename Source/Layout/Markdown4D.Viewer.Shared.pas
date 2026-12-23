unit Markdown4D.Viewer.Shared;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.UITypes,
  Markdown4D.Layout.Interfaces;

type
  TMarkdownViewerShared = class
  private
    const
      MinSchemeLength = 2;
      DriveColonIndex = 2;
      SchemeTerminator = ':';
      NoByteBound = 0;
    class function TryReadWithinBound(const FilePath: string; const MaxBytes: Integer; out Data: TBytes): Boolean;
    class function IsPathSeparator(const Value: Char): Boolean;
    class function HasColonPastTheDrive(const Path: string): Boolean;
    class function TryResolveLocalImagePath(const Source, BaseUrl, DocumentFolder: string;
      const RestrictToDocumentFolder, AllowNetworkPaths: Boolean; out Path: string): Boolean;
    class function MayOpenOnNetwork(const Path, BaseUrl, DocumentFolder: string;
      const AllowNetworkPaths: Boolean): Boolean;
    class function IsInsideNetworkFolder(const Path, Folder: string): Boolean;
    class function IsInsideRestrictionFolder(const Path, BaseUrl, DocumentFolder: string): Boolean;

  public
    class function AlphaOf(const Color: TLayoutColor): Byte;
    class function FontStylesOf(const Font: TMarkdownFontStyle): TFontStyles;
    class function TryResolveGenericFamily(const FamilyName: string; out Resolved: string): Boolean;
    class function IsHttpUrl(const Url: string): Boolean;
    class function TryResolveImageUrl(const Source, BaseUrl, DocumentFolder: string;
      out Url: string): Boolean; overload;
    class function TryResolveImageUrl(const Source, BaseUrl, DocumentFolder: string;
      const RestrictToDocumentFolder: Boolean; out Url: string): Boolean; overload;
    // Url comes back as one of three things: an http(s) address for the
    // downloader, an address with another scheme that only the application's
    // own resolver can supply, or the canonical path of a local file. False
    // means the settings refuse the destination, and Url is then empty.
    class function TryResolveImageUrl(const Source, BaseUrl, DocumentFolder: string;
      const RestrictToDocumentFolder, AllowNetworkPaths: Boolean; out Url: string): Boolean; overload;
    // Whether the text starts with a URL scheme, such as http: or file:. One
    // letter before the colon is a drive, not a scheme.
    class function HasUrlScheme(const Url: string): Boolean;
    // Reads a local image. False for a file that cannot be opened or read, so
    // a locked or unreadable file is a missing image and not an error that
    // reaches whoever set the text.
    class function TryReadImageFile(const FilePath: string; out Data: TBytes): Boolean; overload;
    // The same, and False as well for a file larger than MaxBytes, decided on
    // its size before anything is read. Zero removes the bound.
    class function TryReadImageFile(const FilePath: string; const MaxBytes: Integer; out Data: TBytes): Boolean; overload;
    // Whether opening the path would reach for another machine or a device: a
    // UNC path in any spelling, or a path in the \\?\ or \\.\ namespace.
    class function IsNetworkPath(const Path: string): Boolean;
    class function NormalizedLocalPath(const Value: string): string;
    class function IsInsideFolder(const Path, Folder: string): Boolean;
    class procedure RegisterDefaultHighlighters;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Markdown4D.Defines,
  Markdown4D.Layout.Defaults,
  Markdown4D.Highlighter.Interfaces,
  Markdown4D.Highlighter.Pascal,
  Markdown4D.Highlighter.Sql,
  Markdown4D.Highlighter.Json,
  Markdown4D.Highlighter.Xml,
  Markdown4D.Highlighter.Diff,
  Markdown4D.Math.Font;

class function TMarkdownViewerShared.AlphaOf(const Color: TLayoutColor): Byte;
begin
  Result := Color shr 24;
end;

class function TMarkdownViewerShared.FontStylesOf(const Font: TMarkdownFontStyle): TFontStyles;
begin
  Result := [];
  if Font.Bold then
    Include(Result, TFontStyle.fsBold);
  if Font.Italic then
    Include(Result, TFontStyle.fsItalic);
  if Font.Underline then
    Include(Result, TFontStyle.fsUnderline);
  if Font.Strikeout then
    Include(Result, TFontStyle.fsStrikeOut);
end;

class function TMarkdownViewerShared.TryResolveGenericFamily(const FamilyName: string; out Resolved: string): Boolean;
begin
  Result := True;

  if SameText(FamilyName, MonospaceFamilyName) then
    Resolved := MonospaceFallbackFamilyName
  else if SameText(FamilyName, SansSerifFamilyName) then
    Resolved := DefaultFallbackFamilyName
  else if SameText(FamilyName, SerifFamilyName) then
    Resolved := SerifFallbackFamilyName
  else if SameText(FamilyName, MathFamilyName) then
    Resolved := TMarkdownMathFont.ResolvedFamily
  else
  begin
    Resolved := '';
    Result := False;
  end;
end;

class function TMarkdownViewerShared.IsHttpUrl(const Url: string): Boolean;
begin
  Result := Url.StartsWith(HttpSchemePrefix, True) or Url.StartsWith(HttpsSchemePrefix, True);
end;

class function TMarkdownViewerShared.TryResolveImageUrl(const Source, BaseUrl, DocumentFolder: string;
  out Url: string): Boolean;
begin
  Result := TryResolveImageUrl(Source, BaseUrl, DocumentFolder, False, Url);
end;

class function TMarkdownViewerShared.TryResolveImageUrl(const Source, BaseUrl, DocumentFolder: string;
  const RestrictToDocumentFolder: Boolean; out Url: string): Boolean;
begin
  Result := TryResolveImageUrl(Source, BaseUrl, DocumentFolder, RestrictToDocumentFolder, False, Url);
end;

class function TMarkdownViewerShared.TryResolveImageUrl(const Source, BaseUrl, DocumentFolder: string;
  const RestrictToDocumentFolder, AllowNetworkPaths: Boolean; out Url: string): Boolean;
begin
  Url := Source;

  if HasUrlScheme(Source) then
  begin
    Result := True;
    Exit;
  end;

  // A base carrying a scheme names a server rather than a folder on this
  // machine, so a folder restriction has nothing to compare against.
  if HasUrlScheme(BaseUrl) then
  begin
    Url := BaseUrl + Source;
    Result := True;
    Exit;
  end;

  try
    Result := TryResolveLocalImagePath(Source, BaseUrl, DocumentFolder, RestrictToDocumentFolder,
      AllowNetworkPaths, Url);
  except
    on EArgumentException do
      Result := False;
    on EInOutError do
      Result := False;
    on ENotSupportedException do
      Result := False;
  end;

  if not Result then
    Url := '';
end;

class function TMarkdownViewerShared.TryResolveLocalImagePath(const Source, BaseUrl, DocumentFolder: string;
  const RestrictToDocumentFolder, AllowNetworkPaths: Boolean; out Path: string): Boolean;
begin
  Path := Source;
  Result := False;

  const UsesDocumentFolder = (BaseUrl = '') and (DocumentFolder <> '') and (not TPath.IsPathRooted(Source));
  if BaseUrl <> '' then
    Path := TPath.Combine(BaseUrl, Source)
  else if UsesDocumentFolder then
    Path := TPath.Combine(DocumentFolder, Source);

  // Decided on the text alone and before anything else looks at the path:
  // even asking whether a file exists on another machine connects to it.
  if not MayOpenOnNetwork(Path, BaseUrl, DocumentFolder, AllowNetworkPaths) then
    Exit;

  Path := NormalizedLocalPath(Path);

  // Once more on the canonical path, which is the one that gets opened.
  if not MayOpenOnNetwork(Path, BaseUrl, DocumentFolder, AllowNetworkPaths) then
    Exit;

  // A colon anywhere else names a stream inside a file or is no path at all.
  if HasColonPastTheDrive(Path) then
    Exit;

  const EscapesFolder = RestrictToDocumentFolder and (not IsInsideRestrictionFolder(Path, BaseUrl, DocumentFolder));
  if EscapesFolder then
    Exit;

  Result := True;
end;

// A path on the network is only opened when the application allows those, or
// when it lies in a network folder the application itself pointed the viewer
// at: the folder of the loaded document or a base folder.
class function TMarkdownViewerShared.MayOpenOnNetwork(const Path, BaseUrl, DocumentFolder: string;
  const AllowNetworkPaths: Boolean): Boolean;
begin
  const IsLocalOrAllowed = AllowNetworkPaths or (not IsNetworkPath(Path));
  if IsLocalOrAllowed then
  begin
    Result := True;
    Exit;
  end;

  Result := IsInsideNetworkFolder(Path, BaseUrl) or IsInsideNetworkFolder(Path, DocumentFolder);
end;

class function TMarkdownViewerShared.IsInsideNetworkFolder(const Path, Folder: string): Boolean;
begin
  Result := (Folder <> '') and IsNetworkPath(Folder) and IsInsideFolder(Path, Folder);
end;

// The folder of the document when there is one, and the base folder otherwise.
// Without either there is no folder to stay inside, so nothing passes. A
// relative folder cannot be compared canonically and holds nothing either.
class function TMarkdownViewerShared.IsInsideRestrictionFolder(const Path, BaseUrl, DocumentFolder: string): Boolean;
begin
  var Folder := DocumentFolder;
  if Folder = '' then
    Folder := BaseUrl;

  const HasFolder = (Folder <> '') and TPath.IsPathRooted(Folder);

  Result := HasFolder and IsInsideFolder(Path, Folder);
end;

class function TMarkdownViewerShared.HasUrlScheme(const Url: string): Boolean;
begin
  Result := False;

  const SchemeEnd = Pos(SchemeTerminator, Url);
  const SchemeLength = SchemeEnd - 1;
  if SchemeLength < MinSchemeLength then
    Exit;

  if not CharInSet(Url[1], ['A'..'Z', 'a'..'z']) then
    Exit;

  for var Index := 2 to SchemeLength do
  begin
    if not CharInSet(Url[Index], ['A'..'Z', 'a'..'z', '0'..'9', '+', '-', '.']) then
      Exit;
  end;

  Result := True;
end;

class function TMarkdownViewerShared.HasColonPastTheDrive(const Path: string): Boolean;
begin
  Result := (Pos(SchemeTerminator, Path, DriveColonIndex + 1) > 0);
end;

class function TMarkdownViewerShared.TryReadImageFile(const FilePath: string; out Data: TBytes): Boolean;
begin
  Result := TryReadImageFile(FilePath, NoByteBound, Data);
end;

class function TMarkdownViewerShared.TryReadImageFile(const FilePath: string; const MaxBytes: Integer; out Data: TBytes): Boolean;
begin
  Data := nil;

  try
    Result := TryReadWithinBound(FilePath, MaxBytes, Data);
  except
    on EInOutError do
      Result := False;
    on EStreamError do
      Result := False;
    on EArgumentException do
      Result := False;
    on ENotSupportedException do
      Result := False;
    on EOutOfMemory do
      Result := False;
  end;

  if not Result then
    Data := nil;
end;

class function TMarkdownViewerShared.TryReadWithinBound(const FilePath: string; const MaxBytes: Integer; out Data: TBytes): Boolean;
begin
  const Stream = TFileStream.Create(FilePath, fmOpenRead or fmShareDenyWrite);
  try
    const FileSize = Stream.Size;
    const IsTooLarge = (MaxBytes > NoByteBound) and (FileSize > MaxBytes);
    if IsTooLarge then
    begin
      Result := False;
      Exit;
    end;

    SetLength(Data, FileSize);
    if FileSize > 0 then
      Stream.ReadBuffer(Data, FileSize);

    Result := True;
  finally
    Stream.Free;
  end;
end;

class function TMarkdownViewerShared.IsPathSeparator(const Value: Char): Boolean;
begin
  Result := (Value = '\') or (Value = '/');
end;

class function TMarkdownViewerShared.IsNetworkPath(const Path: string): Boolean;
begin
  const StartsWithSeparator = (Length(Path) >= 2) and IsPathSeparator(Path[1]);
  if not StartsWithSeparator then
  begin
    Result := False;
    Exit;
  end;

  // \\host\share, //host/share and the mixed spellings, and with them the
  // \\?\ and \\.\ namespaces that reach a share through \\?\UNC\.
  if IsPathSeparator(Path[2]) then
  begin
    Result := True;
    Exit;
  end;

  // \??\ is the same namespace as \\?\ in the spelling of the object manager.
  Result := (Length(Path) >= 4) and (Path[2] = '?') and (Path[3] = '?') and IsPathSeparator(Path[4]);
end;

// Compares canonical paths, so neither "..", a doubled separator nor a differing
// case decides the outcome. The separator guard keeps "C:\docs-private" from
// counting as a child of "C:\docs".
class function TMarkdownViewerShared.IsInsideFolder(const Path, Folder: string): Boolean;
begin
  const FullPath = NormalizedLocalPath(Path);
  const Root = IncludeTrailingPathDelimiter(NormalizedLocalPath(Folder));

  Result := FullPath.StartsWith(Root, True);
end;

// Resolves the ".." segments a document can put in an image path, so callers
// compare, cache and open one canonical path instead of several spellings of
// the same file. Relative results are left alone: they carry no root to resolve
// against and would otherwise be bound to the process working directory.
class function TMarkdownViewerShared.NormalizedLocalPath(const Value: string): string;
begin
  if not TPath.IsPathRooted(Value) then
  begin
    Result := Value;
    Exit;
  end;

  try
    Result := TPath.GetFullPath(Value);
  except
    // TPath refuses a path of MAX_PATH characters or more on a Windows older
    // than 10 version 1607. ExpandFileName resolves the same segments without
    // that check, so a long path stays a path the application may open.
    on EPathTooLongException do
      Result := ExpandFileName(Value);
  end;
end;

class procedure TMarkdownViewerShared.RegisterDefaultHighlighters;
begin
  var Existing: IMarkdownSyntaxHighlighter;

  if not THighlighterRegistry.TryGet(PascalLanguageName, Existing) then
    THighlighterRegistry.Register(PascalLanguageName, TPascalSyntaxHighlighter.Create);

  if not THighlighterRegistry.TryGet(SqlLanguageName, Existing) then
    THighlighterRegistry.Register(SqlLanguageName, TSqlSyntaxHighlighter.Create);

  if not THighlighterRegistry.TryGet(JsonLanguageName, Existing) then
    THighlighterRegistry.Register(JsonLanguageName, TJsonSyntaxHighlighter.Create);

  if not THighlighterRegistry.TryGet(XmlLanguageName, Existing) then
    THighlighterRegistry.Register(XmlLanguageName, TXmlSyntaxHighlighter.Create);

  if not THighlighterRegistry.TryGet(DiffLanguageName, Existing) then
    THighlighterRegistry.Register(DiffLanguageName, TDiffSyntaxHighlighter.Create);
end;

end.

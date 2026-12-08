unit Markdown4D;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

// The facade lives in the namespace Markdown4d itself, so it is named here instead.
{$HPPEMIT END 'using Markdown4d::TMarkdown;'}

{$SCOPEDENUMS ON}

interface

uses
  System.Generics.Collections,
  Markdown4D.Defines,
  Markdown4D.Ast.Interfaces,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Parser.Interfaces;

type
  TMarkdown = class
  private
    type
      // Safe drops raw HTML and scripting destinations, which is what a caller
      // rendering someone else's document needs. Unsafe reproduces the
      // specification byte for byte and trusts the input.
      TRenderMode = (Safe, Unsafe);
    const
      // The dialects take the bits below this one in the key of a pipeline
      // with extensions.
      ExtensionKeyBase = 1 shl 8;
    class var
      FPipelines: array[TMarkdownDialect, TRenderMode] of IMarkdownPipeline;
      FExtendedPipelines: TDictionary<Integer, IMarkdownPipeline>;
      FLock: TObject;
    class function PipelineFor(const Dialect: TMarkdownDialect;
                               const Mode: TRenderMode): IMarkdownPipeline; overload;
    class function BuildPipeline(const Dialect: TMarkdownDialect; const Mode: TRenderMode;
                                 const Extensions: TMarkdownSyntaxExtensions): IMarkdownPipeline;
    class function ExtendedPipelineKey(const Dialect: TMarkdownDialect;
                                       const Extensions: TMarkdownSyntaxExtensions): Integer;

  public
    class constructor Create;
    class destructor Destroy;
    class function Version: string;
    // Renders with raw HTML omitted and javascript:, vbscript:, file: and
    // non-image data: destinations emptied. Use this for anything that did not
    // come from the application itself.
    class function ToHtml(const Source: string; const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): string; overload;
    // Renders a parsed or built document the same safe way, with the renderer
    // hooks of GFM, so task list checkboxes and strikethrough come out too.
    class function ToHtml(const Document: IMarkdownDocument): string; overload;
    // Renders exactly what the CommonMark and GFM specifications prescribe:
    // raw HTML and every destination reach the output untouched. Only safe for
    // documents the application trusts, or when the result passes through an
    // HTML sanitizer afterwards.
    class function ToUnsafeHtml(const Source: string; const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): string;
    class function Parse(const Source: string;
                         const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): IMarkdownDocument; overload;
    // Parses with syntax the dialect leaves out, such as wiki links and front
    // matter.
    class function Parse(const Source: string; const Dialect: TMarkdownDialect;
                         const Extensions: TMarkdownSyntaxExtensions): IMarkdownDocument; overload;
    // The shared pipeline of a dialect with these extensions on top, safe the
    // way ToHtml is. It is what a viewer parses with when its SyntaxExtensions
    // are set, and it serves any thread.
    class function PipelineFor(const Dialect: TMarkdownDialect;
                               const Extensions: TMarkdownSyntaxExtensions): IMarkdownPipeline; overload;
    class function ToMarkdown(const Document: IMarkdownDocument): string;
    class function CreateIncrementalParser(const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): IMarkdownIncrementalParser;
  end;

implementation

uses
  Markdown4D.Version,
  Markdown4D.Pipeline,
  Markdown4D.Pipeline.Configuration,
  Markdown4D.Renderer.Html,
  Markdown4D.Extensions.WikiLinks,
  Markdown4D.Extensions.FrontMatter,
  Markdown4D.Parser.Incremental,
  Markdown4D.Writer.Markdown;

class constructor TMarkdown.Create;
begin
  FLock := TObject.Create;
  FExtendedPipelines := TDictionary<Integer, IMarkdownPipeline>.Create;
end;

class destructor TMarkdown.Destroy;
begin
  FExtendedPipelines.Free;
  FLock.Free;
end;

class function TMarkdown.Version: string;
begin
  Result := Markdown4DVersion;
end;

class function TMarkdown.ToHtml(const Source: string; const Dialect: TMarkdownDialect): string;
begin
  Result := PipelineFor(Dialect, TRenderMode.Safe).ToHtml(Source);
end;

class function TMarkdown.ToHtml(const Document: IMarkdownDocument): string;
begin
  const Pipeline = PipelineFor(TMarkdownDialect.Gfm, TRenderMode.Safe);
  const Provider = Pipeline as IMarkdownPipelineConfigurationProvider;
  const Configuration = Provider.Configuration;

  Result := TMarkdownHtmlRenderer.RenderDocument(Document, Configuration.RendererOptions, Configuration.RendererHooks);
end;

class function TMarkdown.ToUnsafeHtml(const Source: string; const Dialect: TMarkdownDialect): string;
begin
  Result := PipelineFor(Dialect, TRenderMode.Unsafe).ToHtml(Source);
end;

class function TMarkdown.Parse(const Source: string; const Dialect: TMarkdownDialect): IMarkdownDocument;
begin
  Result := PipelineFor(Dialect, TRenderMode.Safe).Parse(Source);
end;

class function TMarkdown.Parse(const Source: string; const Dialect: TMarkdownDialect;
                               const Extensions: TMarkdownSyntaxExtensions): IMarkdownDocument;
begin
  Result := PipelineFor(Dialect, Extensions).Parse(Source);
end;

class function TMarkdown.PipelineFor(const Dialect: TMarkdownDialect;
                                     const Extensions: TMarkdownSyntaxExtensions): IMarkdownPipeline;
begin
  if Extensions = [] then
  begin
    Result := PipelineFor(Dialect, TRenderMode.Safe);
    Exit;
  end;

  const Key = ExtendedPipelineKey(Dialect, Extensions);

  TMonitor.Enter(FLock);
  try
    if not FExtendedPipelines.TryGetValue(Key, Result) then
    begin
      Result := BuildPipeline(Dialect, TRenderMode.Safe, Extensions);
      FExtendedPipelines.Add(Key, Result);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TMarkdown.ExtendedPipelineKey(const Dialect: TMarkdownDialect;
                                             const Extensions: TMarkdownSyntaxExtensions): Integer;
begin
  Result := Ord(Dialect);

  for var Extension in Extensions do
  begin
    Result := Result or (ExtensionKeyBase shl Ord(Extension));
  end;
end;

class function TMarkdown.PipelineFor(const Dialect: TMarkdownDialect; const Mode: TRenderMode): IMarkdownPipeline;
begin
  // The fast path reads the reference without holding the lock, so it carries a
  // barrier of its own: on a weakly ordered processor a thread could otherwise
  // see the reference before the object it points at is fully written. Leaving
  // the lock below publishes the write side.
  const Existing = FPipelines[Dialect, Mode];
  MemoryBarrier;

  if Existing <> nil then
  begin
    Result := Existing;
    Exit;
  end;

  TMonitor.Enter(FLock);
  try
    if FPipelines[Dialect, Mode] = nil then
      FPipelines[Dialect, Mode] := BuildPipeline(Dialect, Mode, []);

    Result := FPipelines[Dialect, Mode];
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TMarkdown.BuildPipeline(const Dialect: TMarkdownDialect; const Mode: TRenderMode;
                                       const Extensions: TMarkdownSyntaxExtensions): IMarkdownPipeline;
begin
  var Builder := TMarkdownPipeline.Create.UseCommonMark;

  const IsGfmDialect = (Dialect = TMarkdownDialect.Gfm);
  if IsGfmDialect then
    Builder := Builder.UseGfm;

  const IsUnsafe = (Mode = TRenderMode.Unsafe);
  if IsUnsafe then
    Builder := Builder.UnsafeHtml.UnsafeLinks;

  if TMarkdownSyntaxExtension.WikiLinks in Extensions then
    Builder := Builder.Use(TWikiLinkExtension.Create);

  if TMarkdownSyntaxExtension.FrontMatter in Extensions then
    Builder := Builder.Use(TFrontMatterExtension.Create);

  Result := Builder.Build;
end;

class function TMarkdown.ToMarkdown(const Document: IMarkdownDocument): string;
begin
  if Document = nil then
  begin
    Result := '';
    Exit;
  end;

  Result := TMarkdownWriter.WriteDocument(Document);
end;

class function TMarkdown.CreateIncrementalParser(const Dialect: TMarkdownDialect): IMarkdownIncrementalParser;
begin
  Result := TMarkdownIncrementalParser.CreateParser(PipelineFor(Dialect, TRenderMode.Safe));
end;

end.

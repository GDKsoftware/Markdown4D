unit Markdown4D.Extensions.FrontMatter;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Extensions.Interfaces;

type
  // Reads a YAML front matter block at the very top of a document: a first
  // line ---, the YAML, and a closing line --- or ..., the way Obsidian,
  // Jekyll, Hugo and GitHub write it. No dialect includes it: add it with
  // Use, or ask TMarkdown and the viewers for
  // TMarkdownSyntaxExtension.FrontMatter. The node is a code block that also
  // answers IMarkdownFrontMatter; TMarkdownFrontMatter reads the properties
  // out of it. The HTML renderer writes nothing for it, as Markdig does: front
  // matter describes the document and is not part of what it shows. A
  // pipeline built with FrontMatterTable writes the properties as a table.
  TFrontMatterExtension = class(TInterfacedObject, IMarkdownExtension)
  public
    procedure Setup(const Pipeline: IMarkdownPipelineBuilder);
  end;

implementation

uses
  Markdown4D.Parser.Blocks;

const
  FrontMatterTriggers = '-';

procedure TFrontMatterExtension.Setup(const Pipeline: IMarkdownPipelineBuilder);
begin
  Pipeline.RegisterBlockParser(TFrontMatterBlockStarter.Create, FrontMatterTriggers,
    TMarkdownPriorities.FrontMatterStart);
end;

end.

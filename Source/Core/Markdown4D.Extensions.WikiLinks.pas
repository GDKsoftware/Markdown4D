unit Markdown4D.Extensions.WikiLinks;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Extensions.Interfaces;

type
  // Reads [[target]], [[target#heading]] and [[#heading]] as links, each with
  // or without |text before the closing brackets, the way Obsidian writes
  // them. No dialect includes it: add it with Use, or ask TMarkdown and the
  // viewers for TMarkdownSyntaxExtension.WikiLinks. The node is a link that
  // also answers IMarkdownWikiLink; finding the document a target names is up
  // to the application.
  TWikiLinkExtension = class(TInterfacedObject, IMarkdownExtension)
  public
    procedure Setup(const Pipeline: IMarkdownPipelineBuilder);
  end;

implementation

uses
  Markdown4D.Defines,
  Markdown4D.Parser.Inlines;

procedure TWikiLinkExtension.Setup(const Pipeline: IMarkdownPipelineBuilder);
begin
  Pipeline.RegisterInlineParser(TWikiLinkInlineParser.Create, OpenBracket, TMarkdownPriorities.WikiLinkInline);
end;

end.
# Markdown4D API reference

This document describes the public surface of Markdown4D: the facade, the
pipeline builder, the abstract syntax tree, the document builder, the table of
contents, the theme, math, and the VCL / FMX viewer and editor components.

All public enumerations are scoped (`{$SCOPEDENUMS ON}`), so qualify them:
`TMarkdownDialect.Gfm`, `TMarkdownNodeKind.Heading`, and so on.

## Contents

- [Facade: `TMarkdown`](#facade-tmarkdown)
- [Pipeline builder](#pipeline-builder)
- [Abstract syntax tree](#abstract-syntax-tree)
- [Document builder](#document-builder)
- [Table of contents](#table-of-contents)
- [Theme](#theme)
- [Wiki links](#wiki-links)
- [Front matter](#front-matter)
- [Math](#math)
- [Incremental parser](#incremental-parser)
- [Viewer components](#viewer-components)
- [Printing](#printing)
- [Editor components](#editor-components)
- [Translating](#translating)
- [Drawing SVG](#drawing-svg)
- [Glyph outlines and image decoding](#glyph-outlines-and-image-decoding)

## Facade: `TMarkdown`

Unit `Markdown4D`. The one-stop entry point for the common cases.

```pascal
type
  TMarkdown = class
    class function Version: string;
    class function ToHtml(const Source: string;
      const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): string; overload;
    class function ToHtml(const Document: IMarkdownDocument): string; overload;
    class function ToUnsafeHtml(const Source: string;
      const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): string;
    class function Parse(const Source: string;
      const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): IMarkdownDocument; overload;
    class function Parse(const Source: string; const Dialect: TMarkdownDialect;
      const Extensions: TMarkdownSyntaxExtensions): IMarkdownDocument; overload;
    class function PipelineFor(const Dialect: TMarkdownDialect;
      const Extensions: TMarkdownSyntaxExtensions): IMarkdownPipeline; overload;
    class function ToMarkdown(const Document: IMarkdownDocument): string;
    class function CreateIncrementalParser(
      const Dialect: TMarkdownDialect = TMarkdownDialect.CommonMark): IMarkdownIncrementalParser;
  end;
```

`Version` returns the library version string (`'2.6.0'`, defined as
`Markdown4DVersion` in unit `Markdown4D.Version`).

`TMarkdownDialect` (unit `Markdown4D.Defines`) is `(CommonMark, Gfm)`. The
facade caches one pipeline per dialect and rendering mode.

`TMarkdownSyntaxExtensions` (same unit) is a set of syntax no dialect includes;
`WikiLinks` (see [Wiki links](#wiki-links)) and `FrontMatter` (see
[Front matter](#front-matter)). The `Parse`
overload that takes the set parses with it, and `PipelineFor` returns the
cached pipeline of a dialect with those extensions on top, safe the way
`ToHtml` is, for `ToHtml(Source)` on the pipeline, for
`TMarkdownIncrementalParser.CreateParser` or for a viewer's `Pipeline`.

`ToHtml` renders safely: raw HTML becomes `<!-- raw HTML omitted -->`, and a
link or image destination using `javascript:`, `vbscript:`, `file:` or a
non-image `data:` scheme is emptied. Use it for any document the application did
not produce itself.

The parser bounds what one document can ask for. Block quotes and list items
nest `MaxNestingDepth` (100, unit `Markdown4D.Defines`) deep, and so do
emphasis, links and images inside one block; markers past that depth stay
text. A GFM table row shorter than its header is filled out with empty cells,
up to about 524,288 such cells per table, after which that table ends and the
remaining rows are ordinary text. The destination of an inline link or a link
reference definition nests its parentheses 32 deep, as the reference
implementation of CommonMark does; a deeper one is not a destination.

`ToHtml(Document)` renders a document you parsed or built in code the same safe
way, with the GFM renderer hooks, so task list checkboxes and strikethrough are
written as well. `TMarkdownHtmlRenderer.RenderDocument(Document)` (unit
`Markdown4D.Renderer.Html`) renders the same. Its overload with options and
hooks takes `TMarkdownRendererOptions.SpecDefaults` when you want the
specification output for a trusted document.

`ToUnsafeHtml` renders what the CommonMark and GFM specifications prescribe:
raw HTML and every destination reach the output untouched. It is the right
choice for trusted input, or when the result passes through an HTML sanitizer
afterwards. The conformance suites are checked against this method.

For finer control build your own pipeline; `UnsafeHtml` and `UnsafeLinks` on the
builder correspond to the two halves of `ToUnsafeHtml`. For untrusted input,
such as user text or the output of a language model, the builder can go further
than `ToHtml`: `EscapeRawHtml` shows raw HTML as text, so `TList<T>` outside a
code span stays readable, and `AllowUrlSchemes` keeps only the schemes you name.
Both apply to what the renderer writes itself; a renderer hook you register
writes its own HTML and has to check its own destinations.

```pascal
const Pipeline = TMarkdownPipeline.Create.UseGfm
  .EscapeRawHtml
  .AllowUrlSchemes(['http', 'https'])
  .NoOpenerLinks
  .Build;
const Html = Pipeline.ToHtml(Source);
```

```pascal
uses
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Ast.Interfaces;

const Doc = TMarkdown.Parse(Source, TMarkdownDialect.Gfm);
const Markdown = TMarkdown.ToMarkdown(Doc);
```

Errors raised by the library derive from `EMarkdownError` (unit
`Markdown4D.Defines`).

## Pipeline builder

Units `Markdown4D.Pipeline` and `Markdown4D.Extensions.Interfaces`.
`TMarkdownPipeline.Create` returns a fluent `IMarkdownPipelineBuilder`. Every
configuration method returns the builder, so calls chain; `Build` produces an
immutable, reusable `IMarkdownPipeline`.

```pascal
type
  IMarkdownPipelineBuilder = interface
    function UseCommonMark: IMarkdownPipelineBuilder;
    function UseGfm: IMarkdownPipelineBuilder;
    function Use(const Extension: IMarkdownExtension): IMarkdownPipelineBuilder;
    function XhtmlOutput: IMarkdownPipelineBuilder;
    function UnsafeHtml: IMarkdownPipelineBuilder;
    function UnsafeLinks: IMarkdownPipelineBuilder;
    function TagFilter: IMarkdownPipelineBuilder;
    function EscapeRawHtml: IMarkdownPipelineBuilder;
    function AllowUrlSchemes(const Schemes: array of string): IMarkdownPipelineBuilder;
    function NoOpenerLinks: IMarkdownPipelineBuilder;
    function FrontMatterTable: IMarkdownPipelineBuilder;
    function RegisterBlockParser(const Parser: IMarkdownBlockParser;
      const TriggerCharacters: string; const Priority: Integer): IMarkdownPipelineBuilder;
    function RegisterInlineParser(const Parser: IMarkdownInlineParser;
      const TriggerCharacters: string; const Priority: Integer): IMarkdownPipelineBuilder;
    function RegisterDelimiterProcessor(const Processor: IMarkdownDelimiterProcessor;
      const Priority: Integer): IMarkdownPipelineBuilder;
    function RegisterRendererHook(const Hook: IMarkdownRendererHook;
      const Priority: Integer): IMarkdownPipelineBuilder;
    function RegisterDocumentProcessor(const Processor: IMarkdownDocumentProcessor;
      const Priority: Integer): IMarkdownPipelineBuilder;
    function Build: IMarkdownPipeline;
  end;

  IMarkdownPipeline = interface
    function ToHtml(const Source: string): string;
    function Parse(const Source: string): IMarkdownDocument;
  end;
```

### Configuration options

| Method | Effect |
|--------|--------|
| `UseCommonMark` | Registers the full CommonMark 0.31.2 block and inline grammar |
| `UseGfm` | `UseCommonMark` plus tables, task lists, strikethrough, autolinks, tag filter, math, GitHub alerts |
| `Use(ext)` | Installs a custom `IMarkdownExtension` |
| `UnsafeHtml` | Allows raw HTML in the rendered output (CommonMark spec behaviour) |
| `UnsafeLinks` | Writes every link and image destination out, including `javascript:`, `vbscript:`, `file:` and non-image `data:` (spec behaviour). Without it those destinations are emptied |
| `XhtmlOutput` | Emits self-closing XHTML tags |
| `TagFilter` | Applies the GFM tag filter to raw HTML |
| `EscapeRawHtml` | Writes raw HTML as escaped text instead of `<!-- raw HTML omitted -->`: inline HTML where it stands, an HTML block in a paragraph. Wins over `UnsafeHtml` |
| `AllowUrlSchemes(['http', 'https'])` | Keeps a link or image destination only when it is relative or its scheme is on the list; otherwise a link gets `href="#"` and an image an empty `src`. `//host` counts as `https`, and a GFM e-mail autolink needs `mailto`. An empty list keeps relative destinations only; a second call replaces the list; a name that is not a scheme, such as `'https://'`, raises `EMarkdownError`. The dangerous schemes stay blocked even when listed, and the list also applies after `UnsafeLinks` |
| `NoOpenerLinks` | Adds `rel="noopener noreferrer"` to every link |
| `FrontMatterTable` | Writes [front matter](#front-matter) as a table of its properties instead of leaving it out |
| `Register*` | Adds a single parser, processor or hook at a given priority |

Higher priority wins; ties break by registration order. Rather than passing
magic numbers, use the named constants on `TMarkdownPriorities` (unit
`Markdown4D.Extensions.Interfaces`): `Highest`, `High`, `AboveNormal`,
`Normal`, `BelowNormal`, `Low`, `Lowest`, and the extension slots
`ExtensionProcessor`, `ExtensionRenderer` and `ExtensionLayoutOverride`. A built
pipeline is thread-safe to reuse for parsing and rendering.

```pascal
uses
  Markdown4D.Pipeline,
  Markdown4D.Extensions.Interfaces;

const Html = TMarkdownPipeline.Create
  .UseGfm
  .UnsafeHtml
  .Build
  .ToHtml(Source);
```

See [EXTENSIONS.md](EXTENSIONS.md) for the extension interfaces used by the
`Register*` and `Use` methods.

## Abstract syntax tree

Unit `Markdown4D.Ast.Interfaces`. `Parse` returns an `IMarkdownDocument`, the
root of a tree of `IMarkdownNode`. Nodes are reference-counted interfaces; hold
the document and the whole tree stays alive.

```pascal
type
  IMarkdownNode = interface
    function GetKind: TMarkdownNodeKind;
    function GetSegment: TMarkdownSegment;
    function GetChildCount: Integer;
    function GetChild(const Index: Integer): IMarkdownNode;
    procedure Accept(const Visitor: IMarkdownVisitor);
    procedure SetExtensionData(const Key: string; const Data: IInterface);
    function TryGetExtensionData(const Key: string; out Data: IInterface): Boolean;
    property Kind: TMarkdownNodeKind read GetKind;
    property Segment: TMarkdownSegment read GetSegment;
    property ChildCount: Integer read GetChildCount;
    property Children[const Index: Integer]: IMarkdownNode read GetChild;
  end;
```

`TMarkdownNodeKind` enumerates every node type: `Document, Paragraph, Heading,
ThematicBreak, CodeBlock, BlockQuote, List, ListItem, HtmlBlock, Text, Emphasis,
Strong, CodeSpan, Link, Image, Autolink, SoftLineBreak, HardLineBreak,
InlineHtml, CustomInline, Table, TableRow, TableCell, Math`.

`TMarkdownSegment` (`StartOffset`, `EndOffset`, `Length`) locates the node in
the source string: `StartOffset` is 1-based and `EndOffset` points at the first
character past the node. Blocks and inlines both carry one, so a `Strong` covers
its `**` markers and the `Text` inside it covers only the characters between
them. A node whose text no longer matches the source character for character
reports `StartOffset = 0`: that is the case inside a table cell, on a line whose
tab the parser replaced by spaces, and for nodes an extension built itself. `SetExtensionData` / `TryGetExtensionData` attach arbitrary
interface payloads keyed by string, the mechanism the chart extension uses to
cache its parsed model on the node.

### Typed node interfaces

Query a node for a richer interface with `as` or `Supports`:

| Interface | Extra members |
|-----------|---------------|
| `IMarkdownHeading` | `Level`, `SourceLine` |
| `IMarkdownCodeBlock` | `Literal`, `InfoString`, `IsFenced` |
| `IMarkdownList` | `IsOrdered`, `StartNumber`, `IsTight` |
| `IMarkdownText` | `Literal` (also used for code spans, HTML blocks, inline HTML) |
| `IMarkdownLink` | `Destination`, `Title` (also used for images and autolinks) |
| `IMarkdownWikiLink` | `Target`, `Heading`, `Text` of a `[[target#heading\|text]]` link; extends `IMarkdownLink` (see [Wiki links](#wiki-links)) |
| `IMarkdownFrontMatter` | `ClosingFence` of YAML front matter; extends `IMarkdownCodeBlock` (see [Front matter](#front-matter)) |
| `IMarkdownMath` | `Literal` (the LaTeX source), `IsDisplay`; extends `IMarkdownText` |
| `IMarkdownCustomInline` | `NodeName` (extension inline nodes such as strikethrough) |
| `IMarkdownTableRow` | `IsHeader` |
| `IMarkdownTableCell` | `Alignment` (`TMarkdownTableColumnAlignment`) |

```pascal
const Doc = TMarkdown.Parse(Source, TMarkdownDialect.Gfm);

for var Index := 0 to Doc.ChildCount - 1 do
begin
  const Child = Doc.Children[Index];
  if Child.Kind = TMarkdownNodeKind.Heading then
  begin
    const Heading = Child as IMarkdownHeading;
    Writeln(Format('H%d at line %d', [Heading.Level, Heading.SourceLine]));
  end;
end;
```

`IMarkdownVisitor` offers a `Visit*` method per node kind for double-dispatch
traversal via `Node.Accept(Visitor)`. Version 2.2 added `VisitMath`; a visitor
written against an earlier version needs that one method to compile again.

## Document builder

Unit `Markdown4D.Ast.Builder`. Constructs a valid document in code, then hands
it to the writer, `TMarkdown.ToHtml` or the layout engine.
`TMarkdownDocumentBuilder.Create` returns a fluent `IMarkdownDocumentBuilder`.

Convenience methods (`Heading`, `Paragraph`, `Bold`, `Italic`, `Code`, `Math`,
`MathBlock`, `Link`, `Image`, `Cell`, …) emit a complete node in one call. `Begin…` / `End…` pairs
open a container you fill with nested content (`BeginParagraph`,
`BeginBulletList`, `BeginOrderedList`, `BeginListItem`, `BeginTaskListItem`,
`BeginTable`, `BeginTableRow`, `BeginTableCell`, `BeginBlockQuote`,
`BeginBold`, `BeginItalic`, `BeginStrikethrough`, `BeginLink`, `BeginHeading`).
Structural rules are enforced (a table may contain only rows, a row only cells),
and `Build` raises `EMarkdownError` if any node is left open.

```pascal
uses
  Markdown4D,
  Markdown4D.Ast.Builder;

const Doc = TMarkdownDocumentBuilder.Create
  .Heading(1, 'Report')
  .Paragraph('Generated by Markdown4D.')
  .BeginBulletList
    .BeginListItem.Text('First item').EndListItem
    .BeginListItem.Text('Second item').EndListItem
  .EndList
  .Build;

const Markdown = TMarkdown.ToMarkdown(Doc);
const Html = TMarkdown.ToHtml(Doc);
```

## Table of contents

Unit `Markdown4D.Toc`. `TMarkdownToc.FromDocument` walks the headings of any
document and returns a nested `IMarkdownToc`. Each `IMarkdownTocEntry` carries
`Caption`, `Level`, `Anchor` (a GitHub-style slug, de-duplicated with a numeric
suffix), `SourceLine`, and nested `Children`. `TMarkdownToc.AnchorFor(Caption)`
answers the anchor of a heading with that text without a document at hand,
before any suffix: `Getting started` gives `getting-started`.

```pascal
uses
  Markdown4D,
  Markdown4D.Toc;

const Doc = TMarkdown.Parse(Source, TMarkdownDialect.Gfm);
const Toc = TMarkdownToc.FromDocument(Doc);

for var Index := 0 to Toc.EntryCount - 1 do
begin
  const Entry = Toc.Entries[Index];
  Writeln(Format('%s -> #%s', [Entry.Caption, Entry.Anchor]));
end;
```

## Theme

Unit `Markdown4D.Theme`. `TMarkdownTheme` holds every colour, font and metric
the layout engine uses. Construct one with `CreateLight`, `CreateDark` or
`CreatePreset(TMarkdownThemePreset)`; you own the instance and must `Free` it.
Assigning it to the `Theme` property of the viewer or editor does not transfer
ownership: keep it alive while the control uses it and free it yourself. Only
the theme a control creates for its `ThemePreset` is freed by the control.

Selected properties: `BaseFont`, `CodeFont`, `MathFont`, `HeadingFonts[Level]`,
`HeadingColors[Level]`, `TextColor`, `BackgroundColor`, `LinkColor`,
`CodeTextColor`, `CodeBackgroundColor`, `BlockQuoteBarColor`,
`TableHeaderBackgroundColor`, `TableBorderColor`, `ThematicBreakColor`,
`MathErrorColor`, `BlockSpacing`, `ListIndent`, `ContentPadding`, the `Chart*`
colours and `ChartPalette`, `TokenColors[Kind]` for code highlighting,
`DiffInsertedBackgroundColor` and `DiffDeletedBackgroundColor` for the lines of
a `diff` block, `MarkBackgroundColor` behind text in a `<mark>` tag, and
`AlertColors[Kind]` for GitHub alerts. Colours are `TLayoutColor`
(`$AARRGGBB`). Chart sizing and axis-label formatting are not part of the
theme; see [Chart layout options](EXTENSIONS.md#chart-layout-options).

`HeadingColors[Level]` gives the headings of one level a colour of their own.
Every level starts as `TMarkdownTheme.InheritedColor`, which means the heading
takes the colour of the text around it. Links and code spans in a heading keep
their own colour.

```pascal
Theme.HeadingColors[1] := $FF0A72A8;
Theme.HeadingColors[2] := $FF2D8D0F;
```

Vertical spacing works like CSS margins. Each block has a spacing above and
below it: `HeadingSpacingAbove[Level]` and `HeadingSpacingBelow[Level]` for
headings, `ThematicBreakSpacing` on both sides of a thematic break, and
`BlockSpacing` below every other block. Two adjacent spacings collapse to
the larger of the two instead of adding up. The defaults follow GitHub's
stylesheet.

`SaveToJson` / `LoadFromJson` serialise a complete theme so you can ship it as a
resource or let users edit it. A theme saved before `blockSpacing` and
`thematicBreakSpacing` existed does not load; add those two keys. The colours a
theme does not contain come from the preset, light or dark, that its background
matches.

`ForPrinting` returns a copy for paper, which you own: a theme whose background
counts as dark by the same test gives way to the light preset, any other keeps
its fonts and colours, and `ContentPadding` is 0 because the page margins take
its place.

```pascal
uses
  Markdown4D.Theme;

const Theme = TMarkdownTheme.CreateDark;
try
  Theme.LinkColor := $FF3B82F6;
  const Json = Theme.SaveToJson;
finally
  Theme.Free;
end;
```

## Alerts

GitHub alerts are part of the GFM dialect. A block quote at the top level of
the document whose first line is `[!NOTE]`, `[!TIP]`, `[!IMPORTANT]`,
`[!WARNING]` or `[!CAUTION]`, in any case, becomes an alert. A quote inside a
list or another quote keeps its marker as text, as on GitHub.

The marker line is taken out of the quote, and the quote carries the kind:
`TMarkdownAlerts.TryGetKind(Node, Kind)` in unit `Markdown4D.Extensions.Alerts`.
The HTML renderer writes GitHub's markup, a
`<div class="markdown-alert markdown-alert-note">` with a
`<p class="markdown-alert-title">`, without GitHub's icon; the markdown writer
writes the marker back. The viewers draw the bar, an icon and the title in
`Theme.AlertColors[Kind]` and the text in `Theme.TextColor`.

## Table of contents

GitLab's table of contents marker is part of the GFM dialect. A paragraph at
the top level of the document that holds nothing but `[[_TOC_]]` or `[TOC]`
gets a nested list of links to every heading, one link per heading to its
anchor (see `ScrollToAnchor`). The paragraph stays in the document and carries
the list: `TMarkdownTocMarkers.TryGetContents(Node, Contents)` in unit
`Markdown4D.Extensions.Toc`. The viewers draw the list in place of the marker;
the HTML renderer and the markdown writer keep the marker as text.

## Wiki links

Links written the way Obsidian writes them are an extension that is off unless
the application turns it on. No dialect includes it, so the CommonMark and GFM
corpora read exactly as before.

| Source | Target | Heading | Shown |
|--------|--------|---------|-------|
| `[[Note]]` | `Note` | | Note |
| `[[Note\|some text]]` | `Note` | | some text |
| `[[Note#A heading]]` | `Note` | `A heading` | Note > A heading |
| `[[Note#A heading\|some text]]` | `Note` | `A heading` | some text |
| `[[#A heading]]` | | `A heading` | A heading |
| `[[Folder/Note]]` | `Folder/Note` | | Folder/Note |

Turn it on in one of three ways:

```pascal
uses
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Pipeline,
  Markdown4D.Extensions.WikiLinks;

// The facade, with its cached pipeline.
const Document = TMarkdown.Parse(Source, TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]);
const Html = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.WikiLinks]).ToHtml(Source);

// A pipeline of your own.
const Pipeline = TMarkdownPipeline.Create.UseGfm.Use(TWikiLinkExtension.Create).Build;

// A viewer, and the editor beside it.
Viewer.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];
Editor.SyntaxExtensions := [TMarkdownSyntaxExtension.WikiLinks];
```

The rules:

- The first `|` ends the address and starts the text; the first `#` in the
  address starts the heading. Blanks around target, heading and text are
  dropped. `[[Note|]]` shows the target.
- The link sits on one line and holds no brackets: a line break, a `[` or a
  single `]` before the `]]` leaves the whole thing as text, so in
  `[[a [[b]] c]]` only `[[b]]` is a link.
- A link that names neither a target nor a heading stays text: `[[]]`, `[[|]]`,
  `[[|text]]`, `[[#]]`.
- Code wins over a link. Brackets in a code block or a code span stay code,
  and a code span that opens between the brackets leaves them as text:
  ``[[a `b]]` `` is the text `[[a ` and the code `` b]] ``.
- `\[[Note]]` is text.
- `[[Note]]` wins over a reference definition `[Note]: /url`; without the
  extension that source is a reference link between two brackets.
- `[[_TOC_]]` is never a link, wherever it stands, so on a line of its own it
  stays the [table of contents](#table-of-contents) marker.
- `![[Note]]`, Obsidian's embed, is not read: it stays text.
- In a table cell the pipe of `[[Note|text]]` belongs to the link and does not
  end the cell; brackets that the rules above leave as text do not keep a pipe.
  The table reads `\|` as a pipe before the link does, so `[[Note\|text]]`
  reads the same, with or without the extension, and `[[a\|b\|c]]` has the
  text `b|c`.

**In the tree** a wiki link is a node of kind `Link` that also answers
`IMarkdownWikiLink` (unit `Markdown4D.Ast.Interfaces`), so code that handles
links handles it unchanged and `Supports(Node, IMarkdownWikiLink, WikiLink)`
tells the two apart. `Target`, `Heading` and `Text` are what the source spells;
`Text` is empty for a link without a pipe. Its children are the text a reader
sees, each a text node over the source it shows: one for the text or the
target, or for `[[Note#A heading]]` three, `Note`, ` > ` and `A heading`, with
the middle one over the `#`. `Destination` is the target as a relative
address, percent-encoded, with the heading as the anchor
`TMarkdownToc.AnchorFor` gives it:
`[[My note#A heading]]` has `My%20note#a-heading`, and `[[#A heading]]` has
`#a-heading`.

**In HTML** it is an anchor with that destination and the class `wikilink`:
`<a href="My%20note#a-heading" class="wikilink">My note &gt; A heading</a>`.
The library does not know where the documents live, so the address is the name
as written; map it in the application, or with CSS and script on the class.

**In markdown** the writer writes `[[target#heading|text]]` back, and `\|` for
every pipe inside a table.

**In the viewers** it looks and hovers like any link. A click raises
`OnWikiLinkClick` with the target and the heading, and `OnLinkClick` with the
destination when that event has no handler. A link to a heading of the document
itself, `[[#A heading]]`, scrolls there and raises nothing, like a `#anchor`
link. Finding the file a target names is up to the application; to show a
heading of the document it opened, it calls
`ScrollToAnchor(TMarkdownToc.AnchorFor(Heading))`. Copy as Markdown takes the
link whole when the selection covers all it shows.

**In the editors** `SyntaxExtensions` colours the brackets, the target and the
text as it does for a link.

## Front matter

A note from Obsidian, Jekyll, Hugo or GitHub often starts with YAML between two
lines of dashes. CommonMark reads those dashes as a thematic break and the YAML
as a setext heading. With this extension the block is front matter instead. It
is off unless the application turns it on, and no dialect includes it, so the
CommonMark and GFM corpora read exactly as before.

```markdown
---
title: Release notes
tags: [delphi, markdown]
aliases:
  - notes
---
# Release notes
```

Turn it on the way you turn on [wiki links](#wiki-links):

```pascal
uses
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Pipeline,
  Markdown4D.Extensions.FrontMatter;

// The facade, with its cached pipeline.
const Document = TMarkdown.Parse(Source, TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]);
const Html = TMarkdown.PipelineFor(TMarkdownDialect.Gfm, [TMarkdownSyntaxExtension.FrontMatter]).ToHtml(Source);

// A pipeline of your own.
const Pipeline = TMarkdownPipeline.Create.UseGfm.Use(TFrontMatterExtension.Create).Build;

// A viewer, and the editor beside it.
Viewer.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];
Editor.SyntaxExtensions := [TMarkdownSyntaxExtension.FrontMatter];
```

The rules are those of GitHub, Markdig and micromark:

- The block opens with a line of exactly `---` on the first line of the
  document. Blanks may follow the dashes; nothing may come before them, not a
  blank line and not an indent.
- It closes at the first line of exactly `---` or `...`, blanks after it
  allowed. `----` neither opens nor closes it.
- Without a closing line there is no front matter, and the document reads as
  CommonMark.
- Blank lines inside are part of it, and `---` straight after `---` is an
  empty block.
- There is one at most, at the top of the document and never inside a quote or
  a list. A second block further down reads as CommonMark.
- A line feed, a carriage return and the two together end a line alike.

**In the tree** front matter is the first block of the document. Its kind is
`CodeBlock`, so code that handles code blocks handles it unchanged, and it also
answers `IMarkdownFrontMatter` (unit `Markdown4D.Ast.Interfaces`): `Literal` is
the YAML between the two lines as written, with line feeds for line ends,
`InfoString` is `yaml`, `IsFenced` is `True`, and `ClosingFence` is `---` or
`...`. The segment runs from the opening line to the closing one.
`TMarkdownFrontMatter.TryFind(Document, FrontMatter)` (unit
`Markdown4D.FrontMatter`) answers it.

**Properties.** `TMarkdownFrontMatter.TryReadProperties(Yaml, Properties)`
reads the YAML as the properties Obsidian shows. It is not a YAML parser; it
reads this much and nothing else:

| YAML | Reads as |
|------|----------|
| `key: value` | One value, the text after the colon. A comment after ` #` is left out |
| `key: "value"` or `key: 'value'` | One value without its quotes. Double quotes take `\"`, `\\`, `\/`, `\n`, `\t` and `\r`; single quotes take `''` for a quote |
| `key: [a, "b, c"]` | A list, on one line |
| `key:` followed by `- item` lines | A list, the items indented or not |
| `key:` | One empty value |

Blank lines and lines that start with `#` are skipped. A value is kept as text:
a number or a date reads as written. A single `true` or `false` without quotes,
in any case, also sets `IsCheckbox`, and `IsChecked` for `true`. Anything else, such as a nested
map, a list of maps, a value over several lines, a block scalar (`|` or `>`), an
anchor, an alias or a tag, makes `TryReadProperties` answer `False`. Each
`TMarkdownFrontMatterProperty` holds `Key`, `Values`, `IsList`, `IsCheckbox`,
`IsChecked`, and `KeyOffset` and `ValueOffsets`, which count from 0 into the
YAML.

**In HTML** front matter writes nothing by default. Markdig does the same, and
Jekyll, Hugo and Pandoc read the block as data about the page rather than as
part of it. `FrontMatterTable` on the pipeline builder writes the properties as
a table instead, a row per key with the key in a `th` and the value in a `td`,
the items of a list as a `ul`, everything escaped:

```html
<table class="front-matter">
<tbody>
<tr>
<th>tags</th>
<td><ul><li>delphi</li><li>markdown</li></ul></td>
</tr>
</tbody>
</table>
```

Front matter that `TryReadProperties` does not take goes out as the code block
it also is, `<pre><code class="language-yaml">`, and a block without
properties writes nothing.

**In markdown** the writer writes the block back as it was read: `---`, the
YAML lines unchanged, and the closing line the block came with.

**In the viewers** front matter shows at the top as a block of properties, the
way Obsidian shows it: a row per property, the key on the left in
`BlockQuoteTextColor` and the value on the right; each item of a list stands on
a chip of its own in `CodeSpanBackgroundColor`, a checkbox value shows as a
checkbox the reader cannot change, and a line in `TableBorderColor` closes the
block. A long value wraps. Front matter that
`TryReadProperties` does not take shows as a code block with its YAML as
written, and an empty block takes no room. Keys and values select like any
text and copy as a key, a tab and the value, a tab between the items of a list,
and a line break between rows; a checkbox copies as `true` or `false`. Copy as Markdown takes the whole block,
fences included.

**In the editors** `SyntaxExtensions` with `FrontMatter` colours the fences
and the keys as markup and the values as code, from the first line to the
closing one. A first line `---` without a closing line colours as ordinary
markdown, as the viewer reads it.

**Streaming.** The [incremental parser](#incremental-parser) of a pipeline with
the extension keeps the first lines of a document that opens with `---` unread
until the closing line arrives, so a block that is still streaming becomes
front matter as soon as it is complete, as a parse of the whole text would.

## Math

Formulas are part of the GFM dialect, so `TMarkdown.Parse(Source,
TMarkdownDialect.Gfm)`, `ToHtml` with that dialect, and both viewers recognise
them. The CommonMark dialect leaves dollars alone.

### Syntax

The rules follow Pandoc, GitHub and Markdig, so a document written for those
renders the same here.

| Form | Example | Rule |
|------|---------|------|
| Inline | `$E = mc^2$` | The opening `$` may not follow a letter or digit and may not be followed by whitespace; the closing `$` may not follow whitespace and may not be followed by a letter or digit. `$100 and $200` therefore stays text. |
| Inline, display style | `$$\sum_{i=1}^n i$$` | Same rules; the formula stays on the line but takes display style, with limits above and below. |
| Block | `$$` on a line of its own, the formula, `$$` again | A block, centred in the column. `$$x$$` on one line is inline display math. |
| Fence alias | ```` ```math ```` | The GitHub and GitLab form; same result as the block. |
| GitLab inline | ``$`x^2`$`` | The backticks fence the formula off from the markdown around it. |

Backslash escapes work as usual: `\$` is a dollar sign. Inside a formula a
backslash escapes the character after it, so `\$` never closes one. A code span
outranks math: `` `$x$` `` is code, and a formula never runs into one.

### In the tree, in HTML, in markdown

A formula is a node of kind `TMarkdownNodeKind.Math`; query it as
`IMarkdownMath` for `Literal` (the LaTeX source, untouched) and `IsDisplay`.
The HTML renderer writes `<span class="math">\(...\)</span>` inline,
`<span class="math">\[...\]</span>` for inline display math, and
`<div class="math">\[...\]</div>` for a block, which is what KaTeX and MathJax
pick up without configuration. The markdown writer round-trips both forms, the
table of contents and image alt text carry the source, and the document builder
has `Math(Literal, IsDisplay)` and `MathBlock(Literal)`.

### In the viewers

The viewers set formulas themselves, with TeX's box model: the eight atom
classes and their spacing, fractions on the math axis, super- and subscripts
with the clearance rules, limits above and below large operators in display
style, radicals with an optional index, delimiters that grow into drawn shapes
when a glyph is too short, accents, and matrix environments. An inline formula
sits on the text baseline and pushes the lines apart when it is tall; a display
formula is centred in the column. A formula selects glyph by glyph, as a
browser selects the MathML it renders. A selection that holds the whole formula
copies its markdown, `$...$` or a `$$` block, so a paste lands back in a
document as the same formula. Part of a formula copies as the text a reader
would type: the glyphs shown, letters of the mathematical alphabets as plain
letters, and the cells of an array or a tabular apart by tabs and its rows by
line breaks. Copy as Markdown takes a formula the selection cuts whole. Find
searches the LaTeX source, not the drawn glyphs, and a match selects the whole
formula.

`FormulaCopyText` on the viewers says how a whole formula copies as text.
`TeX`, the default, is its markdown as above. `Readable` is text a reader takes
in without knowing TeX: UnicodeMath, the linear format Word writes when an
equation is copied as text, so `x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}` copies
as `x=(-b±√(b^2-4ac))/2a`. A formula that is a table and nothing else, an
`array`, a `tabular` or a `matrix` without delimiters, copies as its cells
apart by tabs and its rows by line breaks, as part of one does, and as text
alone, so it pastes as cells into a spreadsheet or a document as well; any
other formula keeps its MathML beside the text. Equations under each other, in
an `aligned` or a `gathered` environment or apart by `\\`, are no table and
stay an equation, and so does a `matrix` of one column. The marks UnicodeMath
has for a program rather than a reader are left out: the function application
after `sin`, the operand mark after a sum, the quotes around text and the mark
of a delimiter that is not drawn. `TUnicodeMathFormat.FromSource` in
`Markdown4D.Math.UnicodeMath` writes the text. `SelectedText` gives the text a
copy would put on the clipboard, so it follows the property as well. Copy as
Markdown copies the source either way.

On Windows the VCL and the FMX viewer also put the formulas `Ctrl+C` copies on
the clipboard as presentation MathML, so a paste into Word or LibreOffice makes
editable equations while every other program takes the text. A selection with
formulas in it adds HTML with a MathML element for each formula, and a
selection of exactly one formula also the formats `MathML` and
`MathML Presentation`. The MathML carries the TeX as an annotation, as KaTeX
and MathJax write it. `TMathMLFormat.FromSource` in `Markdown4D.Math.MathML`
writes it, `SelectedHtml` and `SelectedMathML` on the viewer model return it
for the selection, and `TMarkdownMathClipboard` in
`Markdown4D.Viewer.Clipboard` puts text, HTML and MathML on the clipboard at
once; on other platforms the viewers copy the text only.

A display formula wider than the column scrolls sideways in its band, the way
browsers show a long KaTeX or MathJax formula: a thin track below it shows
which part is in view, and `Shift` with the mouse wheel, a sideways swipe on a
touchpad (VCL) or a drag on the track scrolls it. Find scrolls a match into
view, and a new layout keeps the formula where the reader left it.

`Theme.MathFont` names the family and size; the default family is the generic
`math`, which the painters resolve to the bundled STIX Two Math when
`Markdown4D.Vcl.MathFont` or `Markdown4D.Fmx.MathFont` is in a uses clause, and
to the platform's math font otherwise (Cambria Math on Windows, STIX Two Math
on macOS 13 and later; see `packages/INSTALL.md` for the other platforms).
Inline formulas take the size of the surrounding
text. An unknown command is drawn by name in `Theme.MathErrorColor`.

The parser never raises: an unclosed group closes at the end, a stray closing
brace is dropped, `\right` without `\left` keeps its delimiter. A formula
streaming in token by token therefore draws at every flush and only grows.

### Supported LaTeX

| Area | Commands |
|------|----------|
| Structure | `\frac`, `\dfrac`, `\tfrac`, `\binom`, `\sqrt[n]{}`, `^`, `_`, `'`, `{}` groups, `\left ... \right` with `( ) [ ] \{ \} \| \langle \rangle \lfloor \rfloor \lceil \rceil .` |
| Environments | `matrix`, `pmatrix`, `bmatrix`, `Bmatrix`, `vmatrix`, `Vmatrix`, `cases`, `aligned`, `align`, `gathered`; `\\` at the top level breaks a display formula into lines |
| Tables | `array` with a preamble of `l`, `c`, `r` and `|` for vertical rules (`p{...}` aligns left; `@{...}`, `>{...}` and the like are skipped), `\hline` above or below any row; `tabular` the same with cells set as upright text, as LaTeX's text-mode table, where `\textbf{}`, `\textit{}`, `\emph{}`, `\text{}`, `$...$` and the escaped characters `\& \% \_ \# \$ \{ \}` work |
| Operators | `\sum`, `\prod`, `\int`, `\iint`, `\oint`, `\bigcup`, `\bigcap`, `\lim`, `\max`, `\min`, `\sup`, `\inf`, `\det`, `\gcd`, `\sin` and the other function names, `\operatorname{}`, `\limits`, `\nolimits` |
| Symbols | The Greek alphabet, `\pm \times \cdot \div \circ \cup \cap \wedge \vee \oplus \otimes`, `\leq \geq \neq \approx \equiv \sim \subset \subseteq \in \notin \perp \parallel \mid`, the arrows, `\infty \partial \nabla \forall \exists \emptyset \neg \hbar \ell \aleph \ldots \cdots \vdots \ddots \prime \angle` |
| Alphabets | `\mathrm`, `\mathbf`, `\boldsymbol`, `\mathit`, `\mathbb`, `\mathcal`, `\mathfrak`, `\mathsf`, `\mathtt`, `\text`, `\textit`, `\textbf` |
| Accents | `\hat`, `\bar`, `\vec`, `\dot`, `\ddot`, `\tilde`, `\check`, `\breve`, `\acute`, `\grave`, `\overline` |
| Spacing | `\,`, `\:`, `\;`, `\!`, `\ `, `\space`, `~`, `\quad`, `\qquad` |
| Colour | `\textcolor{colour}{...}` colours its argument; `\color{colour}` is a switch that colours the rest of its group, as in LaTeX, KaTeX and MathJax 3. A colour is a CSS colour name or a hex value in three or six digits, with or without `#` |
| Links | `\href{url}{...}` makes its argument a link and `\url{url}` shows the URL in a typewriter face as a link, as in KaTeX. The URL is taken as typed, so `#` needs no escaping; an escaped TeX special such as `\#` or `\%` becomes the character itself. A click works as on a markdown link: `#...` scrolls to its target in the document, anything else raises `OnLinkClick`. MathJax has `\href` but no `\url` |

Anything else comes out as its name, in the error colour, so the author sees
what did not resolve.

### Chemistry

Inside a formula, `\ce{...}` is a subset of mhchem. The stored formula is
unchanged: HTML, the markdown writer, find, and copy still carry `\ce{...}`.
The viewers lower the command onto the math list above before drawing it.

| Form | Result |
|------|--------|
| `H2O`, `2H2O`, `2.5H2O` | Element symbols stay upright. A count after an atom is a subscript. A leading number is a coefficient and may contain a decimal point. |
| `Ca3(PO4)2`, `[Cu(NH3)4]^2+` | A parenthesised or bracketed group takes a count or a charge like an atom. |
| `SO4^2-`, `Na+`, `[AgCl2]-` | A charge sticks to the last atom or group. |
| `^{14}C`, `^{227}_{90}Th` | Mass and atomic numbers stand to the left of the element that follows. |
| `(s)`, `(l)`, `(g)`, `(aq)` | The state of matter stays upright, and `Cl-(aq)` keeps its charge. |
| `->`, `<-`, `<->`, `<=>` | Reaction, reverse, resonance, and equilibrium arrows. |
| `CH3-CH2-OH`, `C=C`, `C#N` | The bonds stay upright and tight between their atoms: a hyphen, an equals sign, and an equivalence sign for the triple bond. |
| `CuSO4*5H2O`, `CuSO4.5H2O` | An asterisk, or a dot before a number, is the addition dot of a hydrate. |

A space ends a species, so the `+` in `Na +` is an operator rather than a
charge, but it is not drawn: the spacing around `+` and the arrows comes from
the math layout, as it does for any operator.

A piece the subset does not recognise is copied into the formula, so an
unknown command is still drawn by name in `Theme.MathErrorColor`. Text over
an arrow (`->[H2O]`), the `\pu` units command, and italic variables such as
the `n` in `C_nH_{2n+2}` are outside the subset. The mass and atomic numbers
of an isotope align on their left edge, where mhchem aligns them on the
right. The lowering stops at 32 nested groups, drawing a deeper group as an
ellipsis, and at a `\ce` nested inside four others, drawing it in the error
colour; real formulas never come close.

The native viewers need no setup. An HTML consumer must make `\ce` available
to its typesetter: load KaTeX's `contrib/mhchem` extension after KaTeX and
before auto-render, or enable MathJax's `mhchem` package when it is not already
provided by autoload. Both typeset the whole of mhchem, so the forms outside
the subset still render in HTML.

## Incremental parser

Units `Markdown4D` and `Markdown4D.Parser.Interfaces`.
`TMarkdown.CreateIncrementalParser` returns an `IMarkdownIncrementalParser` that
keeps state between edits and reparses only the affected region.

```pascal
type
  IMarkdownIncrementalParser = interface
    procedure Append(const Chunk: string);
    procedure ReplaceRange(const StartIndex, Count: Integer; const Replacement: string);
    function ToHtml: string;
  end;
```

`Append` adds text at the end (the streaming case); `ReplaceRange` edits an
existing region (the editor case); `ToHtml` renders the current document.

```pascal
uses
  Markdown4D,
  Markdown4D.Defines,
  Markdown4D.Parser.Interfaces;

const Parser = TMarkdown.CreateIncrementalParser(TMarkdownDialect.Gfm);

Parser.Append('# Live'#10);
Parser.Append('More **text** streaming in.'#10);

const Html = Parser.ToHtml;
```

The viewer components use the same incremental machinery internally; see
[STREAMING.md](STREAMING.md).

## Viewer components

`TMarkdownViewer` renders markdown natively onto the control canvas, without a
browser.
The VCL control lives in `Markdown4D.Vcl.Viewer` (a `TCustomControl`); the FMX
control in `Markdown4D.Fmx.Viewer` (a `TControl`). Their public surface is the
same.

### Published properties

| Property | Type | Notes |
|----------|------|-------|
| `Text` | `string` | The whole markdown document as one value. Setting it on every keystroke is fine: only the blocks that changed are laid out again |
| `ThemePreset` | `TMarkdownThemePreset` | `Light` / `Dark`, editable in the Object Inspector |
| `Images` | `TMarkdownViewerImageSettings` | How image destinations are resolved and fetched (see below) |
| `Zoom` | `Integer` | In percent (default `100`, from `25` to `500`). Every font, spacing and image grows with it; the theme the application assigned stays as it is. Ctrl+wheel and Ctrl+Plus/Minus step through the levels browsers use (25, 33, 50, 67, 75, 80, 90, 100, 110, 125, 150, 175, 200, 250, 300, 400, 500), Ctrl+0 resets it. The line at the top of the view stays there, and a document that lays out slowly waits until the wheel rests |
| `SyntaxExtensions` | `TMarkdownSyntaxExtensions` | Syntax on top of GFM, each off unless named (default `[]`). `WikiLinks` reads `[[target]]` and `[[target\|text]]` as links (see [Wiki links](#wiki-links)); `FrontMatter` shows YAML front matter as a block of properties (see [Front matter](#front-matter)). Setting it parses `Text` again |
| `CopyAsMarkdown` | `Boolean` | Offers `Copy as Markdown` on the context menu and `Ctrl+Shift+C` (default `True`). Off, the menu leaves the entry out and `Ctrl+Shift+C` copies plain text, for an application that keeps the source to itself |
| `FormulaCopyText` | `TMarkdownFormulaCopyText` | How a whole formula copies as text. `TeX` (default) is its source between dollar signs, which pastes back as the same formula; `Readable` is UnicodeMath, as Word copies an equation, and for a formula that is a table its cells apart by tabs and its rows by line breaks (see [In the viewers](#in-the-viewers)) |
| `TextRendering` | `TMarkdownTextRendering` | VCL only. `DirectWrite` (default) draws emoji in colour; `Gdi` draws them in one colour. Line heights are the same in both, and widths match except where DirectWrite kerns a pair of letters such as `AV` |
| `AutoScroll` | `Boolean` | Middle-click autoscroll: the content scrolls faster the further the pointer is from where it was pressed, until the next click, key or wheel turn (default `True`). The key that ends it reaches no shortcut, menu or form handler; only an Alt+letter accelerator in FMX goes to the form first |

### Public members

| Member | Description |
|--------|-------------|
| `Theme: TMarkdownTheme` | Assign a fully customised theme at run time; the caller keeps ownership and frees it after the control |
| `AppendMarkdown(const Markdown: string)` | Append text and repaint; thread-safe, debounced |
| `LoadFromFile(const FileName)` / `LoadFromStream(const Stream)` | Load a document |
| `FindText(const Needle[; const Options]): Boolean` | Select the next match and scroll it to the middle of the view when it is out of sight; a repeated search moves on to the following match and wraps to the first after the last; a match inside a closed `details` section opens the section. `TMarkdownFindOptions` (unit `Markdown4D.Layout.TextSearch`) adds `MatchCase` and `WholeWord`, as in the editor |
| `FindPrevious(const Needle[; const Options]): Boolean` | The same walk backwards; wraps to the last match before the first |
| `FindMatchCount(const Needle[; const Options]): Integer` | How many matches a walk with `FindText` visits; a formula counts once |
| `FindMatchIndex(const Needle; const Options): Integer` | Which of those matches the selection is, counted from 0, for a "3 of 12"; -1 when the selection is not a match |
| `HighlightMatches(const Needle[; const Options])` / `ClearHighlights` | Mark every match, independently of the selection; the marks follow the document as it changes, an empty needle clears them, and a formula is marked once |
| `HighlightCount: Integer` | How many matches are marked |
| `CopySelectionToClipboard` | Copy the current selection |
| `CopySelectionAsMarkdown` / `SelectedMarkdown: string` | Copy, or read, the markdown behind the selection. Within one line that is the selected source with the markup directly around it (selecting *bold* in `**bold**` gives `**bold**`), and an emphasis, code span or link the selection starts or ends in comes along whole; over several lines whole source lines, so list markers, quote markers and indentation come along; a table always whole; a display formula with the `$$` line that closes it; and a selection of everything the whole source. Line ends are the platform's |
| `SelectAll` | Select the whole document |
| `ClearSelection` | Drop the selection |
| `SelectedText: string` | The selected text |
| `IsAutoScrolling: Boolean` | True while middle-click autoscroll runs |
| `ZoomIn` / `ZoomOut` / `ResetZoom` | Step `Zoom` to the next level up or down, or back to 100, as the keys do |
| `Relayout` | Lay the document out again with the same text, keeping the scroll position and the selection as a width change does, for an extension whose drawing depends on `ExtensionData` that changed |
| `Pipeline: IMarkdownPipeline` | What `Text` is parsed with: GFM with `SyntaxExtensions` on top, unless the application sets a pipeline of its own, for instance one with an inline parser it wrote. Setting it parses `Text` again, and `nil` goes back to GFM with `SyntaxExtensions`. Setting `SyntaxExtensions` afterwards, also to the value it has, replaces it. Set from another thread, either takes effect on the main thread |
| `ExtensionData: IMarkdownExtensionData` | What extensions keep for this viewer, each under its own name; a block override reads it from its context, so two viewers that show the same text each keep their own (see [EXTENSIONS.md](EXTENSIONS.md)) |
| `TryGetSelectionSourceSegment(out Segment: TMarkdownSegment): Boolean` | The stretch of markdown the selection was rendered from, so an editor can format exactly those characters; `False` when there is no selection or the runs carry no source |
| `ContentHeight: Integer` | Laid-out document height, for auto-sizing |
| `ScrollOffset: Single` | Read / set the vertical scroll position |
| `ScrollToAnchor(const Anchor: string): Boolean` | Scroll what a link such as `#getting-started` points at to the top of the view. That is a heading first: heading anchors follow GitHub, lower case, punctuation dropped, accented letters kept, every space a dash, and a repeated heading gets `-1`, `-2`. Otherwise it is the first element in an HTML block or inline HTML whose `id` is the anchor, or an `a` whose `name` is, matched exactly as a browser does, so `<div id="top"></div>` or `<a name="install"></a>` marks a place. A percent-encoded anchor is decoded first, and closed `details` sections around the target open. `False` when the document has no such target |
| `SourceLineToScrollOffset(const SourceLine: Integer): Single` / `ScrollOffsetToSourceLine(const Offset: Single): Integer` | Where a line of `Text` shows, as the `ScrollOffset` that brings it to the top, and which line shows at an offset, so a host with its own editor can keep it in step with the viewer. Lines count from 0. Every rendered line knows the source line it came from, inside long lists, tables and code blocks too; between them the answer is interpolated |
| `LayoutCount: Integer` | Advances on every relayout (first width, resize, arriving images), so a host can notice layout-derived state going stale |
| `PendingImageCount: Integer` | How many images of the document are still being downloaded or read. `0` means every image is in place or shown as missing (see `OnImagesLoaded`) |
| `DisplayList: IMarkdownDisplayList` | The rendered primitives, for advanced hosts |
| `KeyConvention: TMarkdownKeyConvention` | FMX only. Which shortcuts the context menu shows: `MacOS` (Cmd) on macOS and iOS, `Windows` (Ctrl) elsewhere, set at creation. The keys work under both (see [Keyboard](#keyboard)) |
| `Print([const Title])` | VCL only. Print the document on the default printer, see [Printing](#printing) |
| `CreatePrintDocument: TMarkdownPrintDocument` | VCL only. The document as it is shown, ready to be cut into pages; the caller frees it, before the viewer |

### Events

| Event | Signature | Raised when |
|-------|-----------|-------------|
| `OnLinkClick` | `(const Sender: TObject; const Url: string)` | A link is clicked. A `#...` link to a heading or another target in the document (see `ScrollToAnchor`) scrolls there instead and raises nothing |
| `OnWikiLinkClick` | `(const Sender: TObject; const Target, Heading: string)` | A wiki link is clicked, with the target and the heading as the document spells them; either may be empty. Without a handler the click raises `OnLinkClick` with the destination. A link to a heading of the document itself scrolls there and raises nothing (see [Wiki links](#wiki-links)) |
| `OnLinkHover` | `(const Sender: TObject; const Url: string)` | The hovered link changes (`''` on leave) |
| `OnResolveImage` | `(const Sender: TObject; const Url: string; const Picture/Bitmap; var Handled: Boolean)` | An image needs resolving; set `Handled` to supply it yourself |
| `OnRemoteImageRequest` | `(const Sender: TObject; const Url: string; var Allow: Boolean)` | About to fetch a remote image. `Allow` arrives holding `Images.AllowRemote`; clear it to refuse this address |
| `OnImagesLoaded` | `TNotifyEvent` | The last image that was still being downloaded or read has arrived or failed, and the document is laid out with it. Not raised for a document that had nothing to wait for (see [Image settings](#image-settings)) |
| `OnScroll` | `TNotifyEvent` | The scroll position changes |
| `OnAutoScrollChange` | `TNotifyEvent` | Autoscroll starts or stops |
| `OnZoomChange` | `TNotifyEvent` | `Zoom` changes and the document has been laid out at it |
| `OnClick` | `TNotifyEvent` | A click in the text, on release. Not for a link, the copy button of a code block, the scroll bar, a drag that selects text or the click that ends autoscroll |
| `OnDblClick` | `TNotifyEvent` | A double click in the text, on release of the second click, with the same exceptions. The word it selected stays selected. The second click raises no `OnClick` |
| `OnMouseDown` / `OnMouseMove` / `OnMouseUp` | the standard mouse events | Every press, move and release, as on any control |
| `OnExtensionError` | `(const Sender: TObject; const Extension: string; const Error: Exception)` | A block override or a document processor raised. The document shows without what that extension would have drawn or added (see [EXTENSIONS.md](EXTENSIONS.md)) |

The viewer keeps the size of every word it measured, so laying a document out again (a new width, an arriving image, an edited text) costs a fraction of the first layout. When a layout takes longer than a frame, as with very large documents, a new width is laid out once the drag ends rather than on every pixel: when the mouse button is released, or once the width rests and no button is held.

The viewer loads `http(s)` images asynchronously and local images relative to
`Images.BaseUrl` or the loaded document's folder. Code blocks tagged `pascal`,
`sql`, `json`, `xml` or `diff` are syntax-highlighted, and the added and removed
lines of a `diff` block get a background as well; `chart` blocks render as
graphics when the chart block override is registered (see
[EXTENSIONS.md](EXTENSIONS.md)).

An HTML block in the document is never painted as markup: unlike `ToHtml` and
`ToUnsafeHtml`, which either omit or emit raw HTML as text, the viewer
translates an allowed subset to markdown and lays that out through the
ordinary path, so it gets selection, hit-testing and theming for free. The
subset covers `p`, `div`, `center`, `section`, `article`, `h1`-`h6`, `hr`,
`br`, `strong`/`b`, `em`/`i`, `code`/`kbd`/`samp`/`tt`, `del`/`s`/`strike`,
`a`, `img`, `ul`/`ol`/`li`, `blockquote`, `details`/`summary` and `pre`;
`sub`, `sup`, `ins`, `mark`, `small`, `var`, `cite`, `dfn` and `q` stay as
inline HTML, which a paragraph draws as GitHub does. `script`, `style`,
`head`, `iframe` and `object` are dropped along with their content; any other
tag disappears while its content stays, the way a browser would show it with
the styling removed. The translation is implemented in `Markdown4D.Html.Subset`
and cached on the AST node, since layout runs again on every resize and every
streamed chunk.

`align="center"` or `align="right"` on the outer element of an HTML block,
and a `center` tag, line up every line of the block, as GitHub does for a
centred logo, title or row of badges. Written the way README files often do,
with blank lines around the markdown between `<div align="center">` and
`</div>`, the alignment holds for every block in between.

A `details` section folds as it does on GitHub when it is written the way
GitHub needs it: the opening tag and its `summary`, a blank line, the markdown
of the section, a blank line and `</details>`. It starts closed, or open when
the tag carries `open`, and a click on the summary line opens or closes it.
The viewer knows a section by its summary, so a section the reader opened
stays open while `Text` changes, as it does with an editor beside it, until
its summary changes; `LoadFromFile` and `LoadFromStream` show every section as
its tag asks again. `ToggledSections` holds the reader's choices, for a host
that shows several documents in one viewer to keep per document. Sections nest, and
fold inside block quotes and list items too. A section written as one HTML
block, closing tag included, folds as well; its content is HTML then, as on
GitHub, and a `details` section inside it does not fold. A section without a
`summary` shows `DefaultDetailsSummary` ("Details") on its summary line, and a
`summary` that is one `h1` to `h6` shows as that heading. As in a browser,
`FindText` and `FindPrevious` open a closed section when the next match lies
inside it, and `ScrollToAnchor` and a click on a link to a heading or an HTML
`id` open the sections around that target; `FindMatchCount` and
`HighlightMatches` count and mark the matches in view. Without the viewer,
`TMarkdownLayoutEngine.LayoutDocument` and `UpdateLayout` take an
`IMarkdownDisclosureState` that says which sections are open; without one,
each section shows as its tag asks. `UpdateLayout` reuses the blocks outside
the changed range as the previous layout left them, so the document holds the
previous document's nodes there, as `TMarkdownChangedBlocks.TryReuse`
arranges.

A tag inside a paragraph, heading or table cell is never painted either. The
viewer follows the subset GitHub renders: `b`/`strong` bold,
`i`/`em`/`var`/`cite`/`dfn` italic, `code`/`kbd`/`samp`/`tt` in the code font,
`s`/`del`/`strike` struck through, `ins` underlined, `sub` and `sup` smaller and
below or above the baseline, `small` smaller, `mark` on
`Theme.MarkBackgroundColor`, `q` between quotation marks (“ ”, and ‘ ’ for a
quote inside a quote, as a browser shows them in English), `br` a line break
and `a href` a link. The quotation marks are drawn text, so `SelectedText`
copies them; `SelectedMarkdown` keeps the `q` tags instead. A tag left open
ends with the inline element it stands in, such as emphasis or a link, or with
its paragraph, heading or cell, or at the closing tag of an outer tag, and a
`q` gets its closing mark there. A comment shows nothing, and any other tag
disappears while its text stays, `u` among them, as on GitHub. The document
itself keeps the tags, so the editor and the markdown writer see them as
written.

The mouse wheel scrolls the control only while its content overflows;
otherwise the wheel passes through to the parent, so viewers stacked inside a
scroll box scroll the list they sit in. The VCL controls carry the native
window scrollbar; the FMX viewer and editor draw a draggable overlay thumb
whenever their content overflows.

A focused viewer scrolls on the arrow keys, `PgUp` / `PgDn`, `Home` and `End`.
`Ctrl+A` selects the document, `Ctrl+C` copies the selection and `Ctrl+Shift+C`
copies its markdown; the FMX viewer takes Cmd for Ctrl as well (see
[Keyboard](#keyboard)). Right-clicking opens a `Copy` / `Copy as Markdown` /
`Select All` menu; assigning `PopupMenu` replaces it with the host's own menu.

### Image settings

Unit `Markdown4D.Viewer.ImageSettings`, republished by both viewer units.

| Property | Default | Notes |
|----------|---------|-------|
| `BaseUrl` | `''` | Resolves relative image destinations |
| `AllowRemote` | `True` | Whether `http(s)` destinations may be fetched at all |
| `MaxBytes` | 8 MB | Upper bound on one image, downloaded or read from a file; `0` removes the bound |
| `RestrictToDocumentFolder` | `False` | Keeps every image path inside the document's own folder, or inside `BaseUrl` when the text did not come from a file |
| `AllowNetworkPaths` | `False` | Whether a path may name another machine or a device, such as `\\server\share\logo.png` |
| `LoadFilesInBackground` | `False` | Reads every image file in the background, so a slow disk or a mapped network drive does not hold up the application. The size of an image is then known when it arrives, not when the text is set |

Opening a document fetches every remote image it names, which tells those hosts
that the document was read. An application showing documents it did not write
should decide what it wants here: clear `AllowRemote` to fetch nothing, or leave
it on and refuse individual addresses through `OnRemoteImageRequest`.

```pascal
procedure TMainForm.ViewerRemoteImageRequest(const Sender: TObject; const Url: string;
  var Allow: Boolean);
begin
  Allow := Url.StartsWith('https://cdn.example.com/', True);
end;
```

A destination without a scheme is a file path. Windows connects to another
machine as the signed-in user as soon as a path on it is looked at, so a path
that names one (`\\server\share\...`, `//server/share/...`, or one of the
`\\?\` and `\\.\` forms) is not opened unless `AllowNetworkPaths` is set.
The folder of a document loaded from a share, and a `BaseUrl` on a share, stay
readable either way: the application named those itself. A file on another
machine is read in the background and arrives like a downloaded image, so a
share that answers slowly does not hold up the application. A read that is no
longer wanted, because the text changed or the viewer is freed, is broken off;
it does not keep the application alive after its windows have closed. A file
on this machine is read while the document is laid out, so its size is known
at once. Set `LoadFilesInBackground` to read those in the background as well:
a drive letter can be a mapped share, and the viewer cannot tell.

Images that arrive together are placed in one relayout. To print, export or
measure a document only when its images are in, look at `PendingImageCount`
after setting the text and wait for `OnImagesLoaded` when it is not `0`:

```pascal
procedure TMainForm.ShowAndPrint(const Markdown: string);
begin
  Viewer.Text := Markdown;
  if Viewer.PendingImageCount = 0 then
    Viewer.Print;
end;

procedure TMainForm.ViewerImagesLoaded(Sender: TObject);
begin
  Viewer.Print;
end;
```

An image larger than `MaxBytes` is shown as its alternative text, and so is a
PNG, JPEG, GIF or BMP whose header announces more pixels than
`TMarkdownPixelRaster.MaxPixels` (67,108,864): the size is read from the
header, before anything is decoded. The kind of image is taken from its
content, not from the extension of the file.

With `RestrictToDocumentFolder` set, a path is compared after `..`, doubled
separators and forward slashes are resolved, and an absolute path elsewhere is
refused like a relative one that climbs out. A viewer that has neither a
document folder nor a `BaseUrl` then opens no local image at all.

A destination with a scheme other than `http` or `https`, `file:` included, is
offered to `OnResolveImage` and otherwise shown as a missing image.

```pascal
uses
  Markdown4D.Theme,
  Markdown4D.Vcl.Viewer;

const Viewer = TMarkdownViewer.Create(Self);
Viewer.Parent := Self;
Viewer.Align := alClient;
Viewer.ThemePreset := TMarkdownThemePreset.Dark;
Viewer.Text := '# Welcome'#10#10 + 'This is **Markdown4D**.';
```

## Printing

The VCL viewer prints what it shows: the same text, the same sections opened or
closed, the images that have arrived. Dark themes print with the light preset;
other themes keep their fonts and colours. A line of text or an image that does
not fit on what is left of a page moves on to the next page whole. It is cut
only when it is taller than a page, or when nothing but blank space comes before
it on its page, since moving it on would leave that page empty. A chart or a
diagram moves on whole unless it is taller than a page, and a heading moves on
with the line that follows it.
Paper does not scroll: a formula wider than the column is shrunk to its width.

```pascal
Viewer.Print('Release notes');
```

`TMarkdownPrintDocument` (unit `Markdown4D.Vcl.PrintDocument`) is the part that
does the work, for hosts that bring their own page frame:

| Member | Description |
|--------|-------------|
| `Create([const Theme])` | Copies `Theme` with `ForPrinting` (see [Theme](#theme)); nil prints with the light preset. The caller frees the document |
| `Text: string` | The markdown to print |
| `ToggledSections: TArray<Integer>` | The `details` sections the reader opened or closed, as the viewer keeps them; `LayOut` prints with them, and an empty array prints every section as the markdown sets it |
| `ImageResolver: TMarkdownVclImageResolver` | Supplies the picture for a source, at its own size; an image it cannot supply prints as an empty frame |
| `BrokenImageQuery: TMarkdownVclBrokenImageQuery` | Tells whether an image failed to load, so it prints as a broken frame |
| `ExtensionData: IMarkdownExtensionData` | What extensions keep for the document; `CreatePrintDocument` hands over the viewer's own, so block overrides draw the page as they draw the viewer. Setting it lays the document out again; nil raises `EMarkdownError` |
| `OnExtensionError: TMarkdownExtensionErrorEvent` | Raised when an extension fails while the document is laid out, as on the viewer |
| `MarginMillimeters: Single` | The margin `Print` keeps on every side, 15 mm by default; it grows to the strip the printer cannot reach |
| `LayOut(ContentWidth, UnitsPerInch)` | Lay the document out for a column `ContentWidth` wide, measured in units of which `UnitsPerInch` make an inch (254 for tenths of a millimetre). Raises `EMarkdownError` for a width or a `UnitsPerInch` of zero or less |
| `Pages(PageHeight): TArray<TMarkdownPageSpan>` | Cut it into pages of at most `PageHeight` layout units; each span gives `Top`, `Bottom` and `Height` |
| `NextPageBottom(Top, AvailableHeight)` | Where the page that starts at `Top` ends, for pages of different heights |
| `ToLayoutUnits(Value, UnitsPerInch)` | Convert a length of the page into layout units. Raises `EMarkdownError` for a `UnitsPerInch` of zero or less |
| `RenderSlice(Canvas, Target, Span)` | Draw one page into `Target`, scaled to its width |
| `CreateSliceMetafile(Span)` / `SliceTarget(Target, Span)` | The page as a metafile, `SliceUnitsPerLayoutUnit` units to a layout unit, and the rectangle it fills in `Target` at the scale at which the column fills its width, for hosts that draw pictures themselves. The caller frees the metafile |
| `SliceTarget(Target, Span, UnitsPerInch)` | The same for a device whose horizontal and vertical resolution differ; `UnitsPerInch` is a `TPoint` with both. Raises `EMarkdownError` when either is zero or less |
| `Print(Printer[, Title])` | Lay out and print the whole document on `Printer`, with `MarginMillimeters` on every side; `Title` names the job in the print queue |
| `CalculateContentRect(PrintableSize, PaperSize, PrintableOrigin, Margin)` | Class function. The page less `Margin` on every side, relative to the printable area of the device, all in device units; a margin narrower than the strip the printer cannot reach grows to that strip |
| `PixelsPerInch: Integer` | Layout units per inch, as a viewer at 100 percent |
| `ContentWidth: Single` / `ContentHeight: Single` | The size of the laid-out document in layout units |
| `Theme: TMarkdownTheme` | The copy of the theme the document is laid out with; the document owns it |
| `Document: IMarkdownDocument` / `DisplayList: IMarkdownDisplayList` | The parsed document and the laid-out primitives, for advanced hosts |

`Pages`, `NextPageBottom`, `ContentHeight` and the slice members raise
`EMarkdownError` until `LayOut` has run.

Text is recorded with the advance of every character as it was measured for the
layout, so it keeps its place at any printer resolution.

## Editor components

`TMarkdownEditor` is a syntax-highlighting source editor for markdown. The VCL
control lives in `Markdown4D.Vcl.Editor`, the FMX control in
`Markdown4D.Fmx.Editor`.

### Published properties

| Property | Type | Notes |
|----------|------|-------|
| `Text` | `string` | The markdown source |
| `ThemePreset` | `TMarkdownThemePreset` | `Light` / `Dark` |
| `ShowLineNumbers` | `Boolean` | Gutter line numbers (default `False`) |
| `SyntaxExtensions` | `TMarkdownSyntaxExtensions` | Syntax on top of GFM that the editor colours (default `[]`); set it to what the viewer beside it reads |
| `TextRendering` | `TMarkdownTextRendering` | VCL only, as in the viewer (default `DirectWrite`) |
| `Zoom` | `Integer` | In percent, as in the viewer: the text, its line height and the gutter grow with it, with the same keys and levels. The source line at the top of the view stays there. Editor and attached preview zoom independently; a host that wants them together sets one from the other's `OnZoomChange` |
| `AutoScroll` | `Boolean` | Middle-click autoscroll, as in the viewer. Default `True`, except in the FMX editor on Linux, where the middle button pastes the primary selection |

### Public members

| Member | Description |
|--------|-------------|
| `CaretPosition: Integer` | Read / set the caret offset |
| `SelectedText: string` | The current selection |
| `IsAutoScrolling: Boolean` | True while middle-click autoscroll runs |
| `ZoomIn` / `ZoomOut` / `ResetZoom` | Step `Zoom` to the next level up or down, or back to 100, as the keys do |
| `SelectRange(const StartOffset, CharacterCount: Integer)` | Select `CharacterCount` characters from `StartOffset`, counted from 0 as the caret is, and scroll them into view |
| `TryAdoptPreviewSelection: Boolean` | Move the selection the reader made in the attached preview onto the same characters here, leaving the whitespace at its edges out; `False` when the preview holds no selection or is still showing older text |
| `Theme: TMarkdownTheme` | Assign a custom theme at run time |
| `ExecuteCommand(const Command: TEditorCommand)` | Apply `Bold`, `Italic`, `Link` or `CodeBlock` to the selection. `Bold`, `Italic` and `Strikethrough` read the markdown first: a selection that half covers marks of the same style takes that whole stretch in, and a selection that already carries them throughout has them taken off, so running the command twice leaves the text as it was |
| `Undo` / `Redo` / `CanUndo` / `CanRedo` | Undo stack |
| `CopyToClipboard` / `CutToClipboard` / `PasteFromClipboard` | Copy, cut and paste as `Ctrl+C`, `Ctrl+X` and `Ctrl+V` do, for an Edit menu, toolbar or context menu of the host's own. A paste turns its line breaks into the editor's and replaces the selection; a clipboard without text, or with an empty text, leaves the editor as it was. A cut and a paste are each an undo step of their own, apart from the typing around them. Both editors try again while another program holds the clipboard, as the viewers do, and a cut keeps the text when the copy did not get there. The VCL editor knows that moment by `EClipboardException`. The FMX editor knows it by an exception from the clipboard service, except errors in the program itself (such as access violations, heap and assertion errors) and `EAbort`, which reach the application; and by an empty text while the service's `HasText` still sees text, which is what FMX's service for Windows reads from a clipboard another program holds |
| `CanPaste: Boolean` | True when the clipboard holds text, to enable a Paste item. The VCL editor looks at the formats on the clipboard without opening it, so it stays True while another program holds the clipboard. The FMX editor asks `IFMXExtendedClipboardService.HasText` of any clipboard service that offers it, which FMX's service for Windows answers from the formats without opening the clipboard, and asks a service without it for its text. In the FMX editor a service that raises counts as holding no text, with the same exceptions as above |
| `AttachPreview(const Viewer: TMarkdownViewer)` / `DetachPreview` | Bind a live preview viewer |
| `KeyConvention: TMarkdownKeyConvention` | FMX only. Which keys move and delete and which shortcuts the context menu shows: `MacOS` on macOS and iOS, `Windows` elsewhere, set at creation (see [Keyboard](#keyboard)) |
| `FlushPreview` | Force a pending preview refresh immediately |

### Events

| Event | Signature | Raised when |
|-------|-----------|-------------|
| `OnChange` | `TNotifyEvent` | The text changes |
| `OnScroll` | `TNotifyEvent` | The editor scrolls |
| `OnAutoScrollChange` | `TNotifyEvent` | Autoscroll starts or stops |
| `OnZoomChange` | `TNotifyEvent` | `Zoom` changes and the text has been wrapped at it |
| `OnClick` | `TNotifyEvent` | A click in the text, on release. Not for a fold marker, the scroll bar, a drag that selects or moves text or the click that ends autoscroll |
| `OnDblClick` | `TNotifyEvent` | A double click in the text, on release of the second click, with the same exceptions. The second click raises no `OnClick` |
| `OnMouseDown` / `OnMouseMove` / `OnMouseUp` | the standard mouse events | Every press, move and release, as on any control |

`AttachPreview` wires the editor to a `TMarkdownViewer`: edits refresh the
preview after a pause in typing, and the preview keeps its scroll aligned with
the editor's first visible source line. When the caret moves to a line the
preview does not show, because the preview needs more room than the editor for
the same lines, the preview scrolls on just far enough to show it. The pause
grows with how long the last
update took, so a large document does not stall the typing, and a hidden preview
waits until it shows. Like the viewer, the editor wraps a very large document to a
new width once a drag ends rather than on every pixel.

```pascal
uses
  Markdown4D.Vcl.Editor,
  Markdown4D.Vcl.Viewer;

FEditor.AttachPreview(FPreview);
FEditor.Text := '# Live preview'#10#10 + 'Type on the left, rendered on the right.';
```

### Keyboard

The editor takes the keys of a Windows text box: the arrows, `Home` / `End` for
the line on screen, `Ctrl+Home` / `Ctrl+End` for the document, `Ctrl` with an
arrow to move a word, `Ctrl+Backspace` / `Ctrl+Delete` to delete one, `Tab` /
`Shift+Tab` to indent, and `Ctrl` with `A`, `C`, `X`, `V`, `Z` (with `Shift` to
redo), `Y`, `B`, `I` and `K`. Shift with a movement key extends the selection.

FMX does not turn Ctrl into Cmd by itself, so the FMX viewer and editor take Cmd
wherever they take Ctrl, as FMX's own `TMemo` and `TEdit` do, including Cmd+wheel
to zoom, since macOS keeps Ctrl+scroll for its own screen zoom. On macOS and iOS
the FMX editor also follows Apple's conventions (`KeyConvention` is `MacOS`):

| Keys | Does |
|------|------|
| Option+Left / Option+Right | Move a word |
| Cmd+Left / Cmd+Right | Move to the start or end of the line on screen |
| Cmd+Up / Cmd+Down | Move to the start or end of the document |
| Option+Delete / Option+Fn+Delete | Delete the word before or after the caret |
| Cmd+Delete | Delete the line on screen up to the caret; at its start, join the line above |
| Shift+Cmd+Z | Redo |

Option with a letter is left alone, because it types a character on a Mac
keyboard. The context menus show `Cmd` instead of `Ctrl`, and `Shift+Cmd+Z` for
Redo. The VCL controls keep the Windows keys.

## Translating

Every text the viewer and the editor show is a `resourcestring` in unit
`Markdown4D.Consts`: the context menu captions, the copy button on code blocks
and the alert titles (`Note`, `Tip`, `Important`, `Warning`, `Caution`). The
Delphi translation tools and resource DLLs pick them up like the VCL's own
strings. The alert titles appear in the HTML that `ToHtml` writes as well.

The context menus show each entry's shortcut through the menu item's `ShortCut`,
so its text (`Ctrl+C`, or `Strg+C` in a German build, and the Cmd symbol on
macOS) comes from Delphi's own translated key names.

## Drawing SVG

The viewers render SVG images with an engine of this project. Nothing has to be
switched on for that: adding a viewer to a form brings it along.

`Markdown4D.Image.Svg` is the hook the viewers route image bytes through, and
`Markdown4D.Image.Svg.Native` is the engine registered on it:

```pascal
uses
  Markdown4D.Image.Svg,
  Markdown4D.Image.Svg.Native;

// Draws with this engine alone, reporting False for anything it will not draw
// rather than passing it on. TMarkdownSvgSupport.TryRasterize goes through
// whichever engine is registered.
var Raster: TMarkdownSvgRaster;
if TryRasterizeSvgNatively(Bytes, 200, 200, Raster) then
  // Raster.Pixels is premultiplied BGRA, top down, stride = Width * 4.
```

Covered: `path`, `rect` with corner radii, `circle`, `ellipse`, `line`,
`polyline`, `polygon`, `g`, `use`, `svg` with a `viewBox`, transform lists,
solid fills, linear and radial gradients, patterns, strokes with miter and
round joins and caps, opacity, both fill rules, `clipPath`, `mask`, `image`
carrying a data URI, `text`, and filters built from `feGaussianBlur`,
`feOffset`, `feFlood`, `feComposite` and `feMerge`.

Refused whole, so a document is never drawn half right: `foreignObject`, an
image pointing outside the document, and any filter primitive not in that list.
The same goes for a document whose canvas, pattern tile, mask or filter layer
would hold more than `TMarkdownPixelRaster.MaxPixels` pixels (67,108,864):
`TMarkdownPixelRaster.Create` raises `EMarkdownRasterTooLarge` for such a size,
and the engine reports False. A document is also refused when it draws more
than 500,000 elements counting every `use` of a shape, nests its elements more
than 500 deep, or asks for clip, mask and filter layers that together hold more
than sixteen times `MaxPixels` pixels. A blur wider than a standard
deviation of 500 is drawn as one of 500.

Two units underneath are useful on their own. `Markdown4D.Image.Rasterizer`
fills polygons with anti-aliasing, one colour or a gradient or a tile, held
inside an optional mask. `Markdown4D.Image.Filters` holds the pixel operations
the filters are built from.

## Glyph outlines and image decoding

Two things drawing an SVG needs from the machine it runs on. Both sit behind a
seam, and both already have an answer on every platform, so an application
normally does nothing here.

```pascal
uses
  Markdown4D.Image.Glyphs;

// The outlines of a run of text, laid out from an origin at the baseline
// start. Registered by Markdown4D.Image.Glyphs.Gdi on Windows and by
// Markdown4D.Fmx.Glyphs everywhere FMX runs.
TMarkdownGlyphSupport.RegisterOutliner(
  function (const FamilyName: string; const PixelSize: Single; const Bold, Italic: Boolean;
    const Text: string; out Run: TMarkdownGlyphRun): Boolean
  begin
    // Run.Contours in the units of PixelSize, Run.Advance is the width.
  end);
```

```pascal
uses
  Markdown4D.Image.Decoder;

// Encoded image bytes to pixels. Registered by Markdown4D.Vcl.ImageDecoder and
// Markdown4D.Fmx.ImageDecoder, whichever the application already has.
TMarkdownImageDecoding.RegisterDecoder(
  function (const Data: TBytes; out Raster: TMarkdownPixelRaster): Boolean
  begin
  end);
```

Register your own to reach a font or a format the platform does not offer. A
provider registered before the viewer unit initialises keeps its place: the
bundled ones step aside when something is already there.

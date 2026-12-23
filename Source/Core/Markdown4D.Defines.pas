unit Markdown4D.Defines;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Types;

const
  // Line endings and whitespace
  LineFeed = System.Types.LineFeed;
  CarriageReturn = System.Types.CarriageReturn;
  Tab = System.Types.Tabulator;
  Space = System.Types.Space;

  // Markdown syntax characters
  Backslash = '\';
  Asterisk = '*';
  Underscore = '_';
  Backtick = '`';
  Tilde = '~';
  OpenBracket = '[';
  CloseBracket = ']';
  OpenParen = '(';
  CloseParen = ')';
  ExclamationMark = '!';
  Dollar = '$';

  // HTML-significant characters
  Ampersand = '&';
  LessThan = '<';
  GreaterThan = '>';

  // CommonMark structural limits
  MaxHeadingLevel = 6;
  MinFenceLength = 3;

  // How deep block quotes and list items may nest, and how deep emphasis,
  // links and images may nest inside one block. Markers past that depth stay
  // text, so code that walks a document recursively meets a tree of bounded
  // depth whatever the input was.
  MaxNestingDepth = 100;

  // Autolink and URL prefixes
  HttpSchemePrefix = 'http://';
  HttpsSchemePrefix = 'https://';
  WwwPrefix = 'www.';
  UrlSchemeSeparator = '://';

type
  TMarkdownDialect = (CommonMark, Gfm);

  // Syntax a dialect does not include and an application turns on by name.
  // WikiLinks reads [[target]] and [[target|text]] as links. FrontMatter reads
  // a block between two lines --- at the very top of a document as YAML front
  // matter, the way Obsidian, Jekyll, Hugo and GitHub do.
  TMarkdownSyntaxExtension = (WikiLinks, FrontMatter);

  TMarkdownSyntaxExtensions = set of TMarkdownSyntaxExtension;

  EMarkdownError = class(Exception);

  EMarkdownNotImplemented = class(EMarkdownError);

implementation

end.

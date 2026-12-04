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

  // Autolink and URL prefixes
  HttpSchemePrefix = 'http://';
  HttpsSchemePrefix = 'https://';
  WwwPrefix = 'www.';
  UrlSchemeSeparator = '://';

type
  TMarkdownDialect = (CommonMark, Gfm);

  EMarkdownError = class(Exception);

  EMarkdownNotImplemented = class(EMarkdownError);

implementation

end.

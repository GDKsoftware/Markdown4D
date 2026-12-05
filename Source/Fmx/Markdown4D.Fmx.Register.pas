unit Markdown4D.Fmx.Register;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

interface

procedure Register;

implementation

uses
  System.Classes,
  Markdown4D.Fmx.Viewer,
  Markdown4D.Fmx.Editor;

procedure Register;
begin
  RegisterComponents('Markdown4D', [TMarkdownViewer, TMarkdownEditor]);
end;

end.

unit Markdown4D.Vcl.Register;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

interface

procedure Register;

implementation

uses
  System.Classes,
  Markdown4D.Vcl.Viewer,
  Markdown4D.Vcl.Editor;

procedure Register;
begin
  RegisterComponents('Markdown4D', [TMarkdownViewer, TMarkdownEditor]);
end;

end.

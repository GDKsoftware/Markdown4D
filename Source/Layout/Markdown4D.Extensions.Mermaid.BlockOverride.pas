unit Markdown4D.Extensions.Mermaid.BlockOverride;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

interface

uses
  Markdown4D.Ast.Interfaces,
  Markdown4D.Extensions.Interfaces,
  Markdown4D.Layout.Interfaces,
  Markdown4D.Layout.BlockOverride,
  Markdown4D.Extensions.Mermaid;

type
  TMermaidBlockOverride = class(TInterfacedObject, ILayoutBlockOverride)
  strict private
    class var FRegistered: Boolean;
    function GetName: string;
    function Handles(const Node: IMarkdownNode): Boolean;
    function LayoutBlock(const Node: IMarkdownNode; const Top: Single; const Context: ILayoutBlockContext): Single;
    class function TryResolveModel(const Node: IMarkdownNode; out Model: IMermaidModel): Boolean;
  public
    const
      OverridePriority = TMarkdownPriorities.ExtensionLayoutOverride;
    class procedure RegisterOverride;
  end;

implementation

uses
  System.SysUtils,
  Markdown4D.Layout.Engine,
  Markdown4D.Extensions.Mermaid.Layout;

class procedure TMermaidBlockOverride.RegisterOverride;
begin
  if FRegistered then
    Exit;

  TMarkdownLayoutEngine.RegisterBlockOverride(TMermaidBlockOverride.Create, OverridePriority);
  TLayoutDocumentProcessorRegistry.Register(TMermaidExtension.ExtensionName, TMermaidExtension.CreateDocumentProcessor);
  FRegistered := True;
end;

function TMermaidBlockOverride.GetName: string;
begin
  Result := TMermaidExtension.ExtensionName;
end;

class function TMermaidBlockOverride.TryResolveModel(const Node: IMarkdownNode; out Model: IMermaidModel): Boolean;
begin
  Result := TMermaidExtension.TryGetModel(Node, Model);
end;

function TMermaidBlockOverride.Handles(const Node: IMarkdownNode): Boolean;
begin
  var Model: IMermaidModel;
  Result := TryResolveModel(Node, Model);
end;

function TMermaidBlockOverride.LayoutBlock(const Node: IMarkdownNode; const Top: Single;
  const Context: ILayoutBlockContext): Single;
begin
  var Model: IMermaidModel;
  if not TryResolveModel(Node, Model) then
  begin
    Result := 0;
    Exit;
  end;

  const Height = TMermaidLayouter.PreferredHeight(Model, Context.Width, Context.Theme, Context.Measurer);
  const Bounds = TLayoutRectF.Create(0, Top, Context.Width, Top + Height);
  TMermaidLayouter.Draw(Model, Bounds, Context.Theme, Context.Measurer, Context.Canvas);

  Result := Height;
end;

end.

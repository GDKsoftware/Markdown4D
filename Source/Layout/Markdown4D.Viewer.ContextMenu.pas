unit Markdown4D.Viewer.ContextMenu;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

// What the viewer's right-click menu offers and which entries are live, decided
// once for every framework. Hosts turn this list into their own menu widget and
// run the clipboard entry with their own clipboard.

interface

uses
  System.Classes,
  Markdown4D.Layout.KeyConvention,
  Markdown4D.Viewer.Model;

type
  TViewerContextCommand = (Copy, CopyAsMarkdown, SelectAll);

  TViewerContextItem = record
    Command: TViewerContextCommand;
    Caption: string;
    Enabled: Boolean;
    // A separator is drawn above this item when the host builds the menu.
    StartsGroup: Boolean;
    // Shown beside the caption; the control handles the key itself.
    ShortCut: TShortCut;
    class function Create(const Command: TViewerContextCommand; const Caption: string;
      const Enabled, StartsGroup: Boolean; const ShortCut: TShortCut): TViewerContextItem; static;
  end;

  TMarkdownViewerContextMenu = record
    // ShowsCopyAsMarkdown leaves the Copy as Markdown entry out when False, for
    // an application that does not offer the source to its readers. Convention
    // picks the shortcuts the entries show: Ctrl on Windows, Cmd on macOS.
    class function Build(const Model: TMarkdownViewerModel;
                         const ShowsCopyAsMarkdown: Boolean;
                         const Convention: TMarkdownKeyConvention): TArray<TViewerContextItem>; static;
    // Runs the entries that only touch the selection. Copy returns False because
    // it needs the host's clipboard.
    class function Execute(const Model: TMarkdownViewerModel;
      const Command: TViewerContextCommand): Boolean; static;
  end;

implementation

uses
  System.UITypes,
  Markdown4D.Consts;

class function TViewerContextItem.Create(const Command: TViewerContextCommand; const Caption: string;
  const Enabled, StartsGroup: Boolean; const ShortCut: TShortCut): TViewerContextItem;
begin
  Result.Command := Command;
  Result.Caption := Caption;
  Result.Enabled := Enabled;
  Result.StartsGroup := StartsGroup;
  Result.ShortCut := ShortCut;
end;

class function TMarkdownViewerContextMenu.Build(const Model: TMarkdownViewerModel;
  const ShowsCopyAsMarkdown: Boolean; const Convention: TMarkdownKeyConvention): TArray<TViewerContextItem>;
begin
  const HasSelection = Model.HasSelection;
  const CopyShortCut = Convention.CommandShortCut(vkC);
  Result := [TViewerContextItem.Create(TViewerContextCommand.Copy, CopyMenuCaption, HasSelection, False, CopyShortCut)];

  if ShowsCopyAsMarkdown then
    Result := Result + [TViewerContextItem.Create(TViewerContextCommand.CopyAsMarkdown, CopyAsMarkdownMenuCaption,
                                                  HasSelection, False, CopyShortCut or scShift)];

  Result := Result + [TViewerContextItem.Create(TViewerContextCommand.SelectAll, SelectAllMenuCaption,
                                                Model.HasSelectableText, True, Convention.CommandShortCut(vkA))];
end;

class function TMarkdownViewerContextMenu.Execute(const Model: TMarkdownViewerModel;
  const Command: TViewerContextCommand): Boolean;
begin
  Result := Command = TViewerContextCommand.SelectAll;
  if Result then
    Model.SelectAll;
end;

end.

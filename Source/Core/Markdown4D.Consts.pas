unit Markdown4D.Consts;

// C++Builder: "using namespace Markdown4d" would make Vcl:: and Fmx:: ambiguous after this header.
{$HPPEMIT '#define NO_USING_NAMESPACE_MARKDOWN4D'}

{$SCOPEDENUMS ON}

// Every text the viewer and the editor show to a reader, in one place, so the
// Delphi translation tools find them.

interface

resourcestring
  CopyMenuCaption = 'Copy';
  CopyAsMarkdownMenuCaption = 'Copy as Markdown';
  CutMenuCaption = 'Cut';
  PasteMenuCaption = 'Paste';
  DeleteMenuCaption = 'Delete';
  SelectAllMenuCaption = 'Select All';
  UndoMenuCaption = 'Undo';
  RedoMenuCaption = 'Redo';

  CopyCodeCaption = 'Copy';
  CopiedCodeCaption = 'Copied';

  NoteAlertTitle = 'Note';
  TipAlertTitle = 'Tip';
  ImportantAlertTitle = 'Important';
  WarningAlertTitle = 'Warning';
  CautionAlertTitle = 'Caution';

  DefaultDetailsSummary = 'Details';

implementation

end.

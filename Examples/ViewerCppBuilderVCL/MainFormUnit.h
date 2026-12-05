//---------------------------------------------------------------------------
#ifndef MainFormUnitH
#define MainFormUnitH
//---------------------------------------------------------------------------
#include <System.Classes.hpp>
#include <Vcl.Controls.hpp>
#include <Vcl.StdCtrls.hpp>
#include <Vcl.ExtCtrls.hpp>
#include <Vcl.Forms.hpp>
#include <Markdown4D.Vcl.Viewer.hpp>
//---------------------------------------------------------------------------
class TMainForm : public TForm
{
__published:
	TPanel *ToolbarPanel;
	TButton *ThemeButton;
	TLabel *LinkLabel;
	TMarkdownViewer *MarkdownViewer;
	void __fastcall FormCreate(TObject *Sender);
	void __fastcall ThemeButtonClick(TObject *Sender);
	void __fastcall MarkdownViewerLinkClick(TObject* const Sender, const UnicodeString Url);
public:
	__fastcall TMainForm(TComponent* Owner);
};
//---------------------------------------------------------------------------
extern PACKAGE TMainForm *MainForm;
//---------------------------------------------------------------------------
#endif

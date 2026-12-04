//---------------------------------------------------------------------------
#ifndef MainFormUnitH
#define MainFormUnitH
//---------------------------------------------------------------------------
#include <System.Classes.hpp>
#include <FMX.Controls.hpp>
#include <FMX.Controls.Presentation.hpp>
#include <FMX.Forms.hpp>
#include <FMX.StdCtrls.hpp>
#include <FMX.Types.hpp>
#include <Markdown4D.Fmx.Viewer.hpp>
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

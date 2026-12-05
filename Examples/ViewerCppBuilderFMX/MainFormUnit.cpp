//---------------------------------------------------------------------------
#include <fmx.h>
#pragma hdrstop

#include "MainFormUnit.h"
#include <Markdown4D.Theme.hpp>
//---------------------------------------------------------------------------
#pragma package(smart_init)
#pragma link "Markdown4D.Fmx.Viewer"
#pragma resource "*.fmx"
TMainForm *MainForm;
//---------------------------------------------------------------------------
__fastcall TMainForm::TMainForm(TComponent* Owner)
	: TForm(Owner)
{
}
//---------------------------------------------------------------------------
void __fastcall TMainForm::FormCreate(TObject *Sender)
{
	MarkdownViewer->Text =
		L"# Markdown4D in C++Builder\n"
		L"\n"
		L"This viewer is the Delphi `TMarkdownViewer` for FireMonkey, used from a C++Builder form.\n"
		L"\n"
		L"- **Bold**, *italic* and `inline code`\n"
		L"- A [link](https://github.com/GDKsoftware/Markdown4D) that raises `OnLinkClick`\n"
		L"\n"
		L"| Toolchain | Platform |\n"
		L"|-----------|----------|\n"
		L"| bcc64x    | Win64x   |\n"
		L"\n"
		L"```cpp\n"
		L"MarkdownViewer->Text = L\"# Hello\";\n"
		L"```\n";
}
//---------------------------------------------------------------------------
void __fastcall TMainForm::ThemeButtonClick(TObject *Sender)
{
	if (MarkdownViewer->ThemePreset == TMarkdownThemePreset::Light)
		MarkdownViewer->ThemePreset = TMarkdownThemePreset::Dark;
	else
		MarkdownViewer->ThemePreset = TMarkdownThemePreset::Light;
}
//---------------------------------------------------------------------------
void __fastcall TMainForm::MarkdownViewerLinkClick(TObject* const Sender, const UnicodeString Url)
{
	LinkLabel->Text = Url;
}
//---------------------------------------------------------------------------

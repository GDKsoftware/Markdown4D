object MainForm: TMainForm
  Left = 0
  Top = 0
  Caption = 'Markdown4D viewer (C++Builder)'
  ClientHeight = 520
  ClientWidth = 760
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  TextHeight = 15
  object ToolbarPanel: TPanel
    Left = 0
    Top = 0
    Width = 760
    Height = 41
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object LinkLabel: TLabel
      Left = 120
      Top = 13
      Width = 3
      Height = 15
    end
    object ThemeButton: TButton
      Left = 8
      Top = 8
      Width = 97
      Height = 25
      Caption = 'Switch theme'
      TabOrder = 0
      OnClick = ThemeButtonClick
    end
  end
  object MarkdownViewer: TMarkdownViewer
    Left = 0
    Top = 41
    Width = 760
    Height = 479
    Align = alClient
    TabOrder = 1
    OnLinkClick = MarkdownViewerLinkClick
  end
end

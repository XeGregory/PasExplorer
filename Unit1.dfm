object Form1: TForm1
  Left = 0
  Top = 0
  Caption = 'PasExplorer'
  ClientHeight = 424
  ClientWidth = 841
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Menu = MainMenu
  Position = poDesktopCenter
  TextHeight = 15
  object Splitter1: TSplitter
    Left = 244
    Top = 0
    Height = 424
    ResizeStyle = rsLine
    ExplicitLeft = 432
    ExplicitTop = 184
    ExplicitHeight = 100
  end
  object TreeView: TTreeView
    AlignWithMargins = True
    Left = 3
    Top = 3
    Width = 238
    Height = 418
    Align = alLeft
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Consolas'
    Font.Style = []
    Indent = 19
    ParentFont = False
    TabOrder = 0
    OnChange = TreeViewChange
  end
  object Block: TRichEdit
    AlignWithMargins = True
    Left = 250
    Top = 3
    Width = 588
    Height = 418
    Align = alClient
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Consolas'
    Font.Style = []
    ParentFont = False
    PlainText = True
    ReadOnly = True
    ScrollBars = ssBoth
    TabOrder = 1
    ExplicitLeft = 335
    ExplicitTop = 0
    ExplicitWidth = 283
    ExplicitHeight = 424
  end
  object MainMenu: TMainMenu
    Left = 768
    Top = 16
    object Ouvrir1: TMenuItem
      Caption = 'Ouvrir'
      OnClick = Ouvrir1Click
    end
  end
  object OpenDialog: TOpenDialog
    DefaultExt = '.pas'
    Filter = 'Unit (*.pas)|*.pas'
    Left = 768
    Top = 88
  end
end

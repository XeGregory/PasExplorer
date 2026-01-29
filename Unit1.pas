unit Unit1;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.Menus, Vcl.ComCtrls,
  Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TForm1 = class(TForm)
    TreeView: TTreeView;
    MainMenu: TMainMenu;
    Ouvrir1: TMenuItem;
    OpenDialog: TOpenDialog;
    Splitter1: TSplitter;
    Block: TRichEdit;
    procedure Ouvrir1Click(Sender: TObject);
    procedure TreeViewChange(Sender: TObject; Node: TTreeNode);
  private
    { Déclarations privées }

  public
    { Déclarations publiques }
  end;

var
  Form1: TForm1;

implementation

uses PascalParser;

{$R *.dfm}

procedure TForm1.Ouvrir1Click(Sender: TObject);
var
  SourceCode: string;
  SL: TStringList;
  Parser: TPascalParser;
begin
  if OpenDialog.Execute then
  begin
    // Charger le code source depuis le fichier sélectionné
    SL := TStringList.Create;
    try
      SL.LoadFromFile(OpenDialog.FileName);
      SourceCode := SL.Text;
    finally
      SL.Free;
    end;

    TreeView.Items.Clear;
    Block.Lines.Clear;

    // Créer et utiliser le parser pour analyser le code
    Parser := TPascalParser.Create(SourceCode, TreeView);
    try
      Parser.Parse;
    finally
      Parser.Free;
    end;
  end;
end;

procedure TForm1.TreeViewChange(Sender: TObject; Node: TTreeNode);
var
  CodeBlock: TStringList;
begin
  // Lorsqu'un nœud est sélectionné, on vérifie que Data est assigné.
  // Data contient le bloc de code extrait par le parser.
  if Assigned(Node) and (Node.Data <> nil) then
  begin
    CodeBlock := TStringList(Node.Data);
    Block.Lines.Assign(CodeBlock);
    Block.Perform(WM_VSCROLL, SB_TOP, 0);
  end
  else
    Block.Lines.Clear;
end;

end.

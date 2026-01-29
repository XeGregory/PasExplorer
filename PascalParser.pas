unit PascalParser;

interface

uses
  System.Classes, System.Generics.Collections, Vcl.ComCtrls;

{*
  Cette unité définit une classe TPascalParser qui est utilisée pour analyser du code
  Pascal afin d'en extraire les entêtes et blocs de fonctions, procédures, constructeurs
  et destructeurs. Le résultat de l'analyse est ensuite présenté dans un contrôle TTreeView.
*}
type
  TPascalParser = class
  private
    // FSource contiendra la source du code à analyser, sous forme d'une liste de chaines.
    FSource: TStringList;
    // FTreeView est le composant visuel qui affichera l'arborescence des éléments extraits.
    FTreeView: TTreeView;
    // Fonction utilitaire pour retirer les commentaires du code source.
    function RemoveComments(const Source: string): string;
    // Procédure pour supprimer les lignes vides d'une liste de chaînes (pour réduire le bruit).
    procedure RemoveEmptyLines(Lines: TStringList);
    // Procédure qui, à partir de l'indice courant, extrait une entête jusqu'au prochain ';'
    // tout en prenant en compte les parenthèses.
    function ExtractHeader(var Index: Integer): string;
    // Procédure qui, à partir de l'indice courant, extrait le bloc de code associé à une function/procedure.
    procedure ExtractBlock(var Index: Integer; out Block: TStringList);
    // Fonction qui extrait le type (fonction, procédure, constructeur ou destructeur), le qualificateur et le nom
    // à partir de l'entête donnée.
    function ExtractProcFuncDetails(const Header: string; out Kind, Qualifier, Name: string): Boolean;
  public
    // Constructeur : reçoit le code source et le TTreeView qui sera utilisé pour afficher les résultats.
    constructor Create(const SourceCode: string; TreeView: TTreeView);
    // Destructeur : libère les ressources allouées.
    destructor Destroy; override;
    // Procédure principale de parsing qui parcourt FSource pour extraire les éléments du code.
    procedure Parse;
  end;

{*
  Énumération définissant l'état courant du parser lors du traitement du texte source.
*}
type
  TParserState = (stNormal,
    stString,
    stCommentCurly,
    stCommentParen,
    stCommentLine);

implementation

uses
  System.SysUtils, System.RegularExpressions, System.StrUtils;

{*
  Méthode RemoveComments :
  Parcourt le texte source caractère par caractère en gérant distinctement les chaînes de caractères
  et les différents types de commentaires (accolade, (* ... *) et '//'). Seuls les caractères pertinents
  pour la logique du code sont conservés.
*}
function TPascalParser.RemoveComments(const Source: string): string;
var
  i, Len: Integer;
  c: Char;
  ResultStr: string;
  State: TParserState;
begin
  ResultStr := '';
  Len := Length(Source);
  State := stNormal;
  i := 1;

  // Boucle sur chaque caractère du code source.
  while i <= Len do
  begin
    c := Source[i];

    case State of
      stNormal:
        begin
          // Début d'une chaîne de caractères détectée (apostrophe).
          if c = '''' then
          begin
            ResultStr := ResultStr + c;
            State := stString;
          end
          // Début d'un commentaire entre accolades { ... }
          else if c = '{' then
          begin
            State := stCommentCurly;
          end
          // Début d'un commentaire de la forme (* ... *)
          else if (c = '(') and (i < Len) and (Source[i + 1] = '*') then
          begin
            State := stCommentParen;
            Inc(i); // On consomme le caractère '*' dès le début du commentaire
          end
          // Début d'un commentaire sur une ligne : //
          else if (c = '/') and (i < Len) and (Source[i + 1] = '/') then
          begin
            State := stCommentLine;
            Inc(i); // On consomme le second '/' de la séquence
          end
          else
            // Tout autre caractère est ajouté au résultat
            ResultStr := ResultStr + c;
        end;

      stString:
        begin
          // Ajout systématique du caractère courant à la chaîne de résultat.
          ResultStr := ResultStr + c;
          // Détection du caractère de fin (apostrophe) ou d'une apostrophe échappée (double apostrophe)
          if c = '''' then
          begin
            if (i < Len) and (Source[i + 1] = '''') then
            begin
              // Ajoute l'apostrophe échappée et saute le caractère suivant.
              ResultStr := ResultStr + '''';
              Inc(i);
            end
            else
              // Fin de la chaîne, retour à l'état normal.
              State := stNormal;
          end;
        end;

      stCommentCurly:
        begin
          // Reste dans le commentaire jusqu'à trouver la fermeture '}'
          if c = '}' then
            State := stNormal;
          // Les caractères à l'intérieur du commentaire ne sont pas ajoutés.
        end;

      stCommentParen:
        begin
          // À l'intérieur du commentaire délimité par (* ... *), recherche de la séquence de fermeture *)
          if (c = '*') and (i < Len) and (Source[i + 1] = ')') then
          begin
            State := stNormal;
            Inc(i); // On consomme le caractère de fermeture ')'
          end;
          // Aucun caractère du commentaire n'est ajouté.
        end;

      stCommentLine:
        begin
          // Dans un commentaire sur ligne, on attend un saut de ligne pour sortir du commentaire.
          if (c = #10) or (c = #13) then
          begin
            // On conserve le saut de ligne pour préserver la structure du code.
            ResultStr := ResultStr + c;
            State := stNormal;
          end;
          // Les autres caractères sont ignorés.
        end;
    end; // fin du case

    Inc(i);
  end;

  Result := ResultStr;
end;

{*
  Procédure RemoveEmptyLines :
  Parcourt la liste de chaînes en supprimant les lignes qui ne contiennent que des espaces.
*}
procedure TPascalParser.RemoveEmptyLines(Lines: TStringList);
var
  i: Integer;
begin
  // Parcourt la liste à l'envers pour éviter les problèmes d'indexation lors de la suppression.
  for i := Lines.Count - 1 downto 0 do
  begin
    if Trim(Lines[i]) = '' then
      Lines.Delete(i);
  end;
end;

{*
  Constructeur de TPascalParser :
  - Nettoie le code source en retirant les commentaires.
  - Stocke le code nettoyé dans FSource.
  - Si la section "implementation" est présente, ne conserve que la partie après "implementation".
  - Stocke la référence du TTreeView pour l'affichage des résultats.
*}
constructor TPascalParser.Create(const SourceCode: string; TreeView: TTreeView);
var
  CleanSource: string;
  i, ImplIndex: Integer;
  TempList: TStringList;
begin
  // Retrait des commentaires du code source.
  CleanSource := RemoveComments(SourceCode);
  FSource := TStringList.Create;
  FSource.Text := CleanSource;

  ImplIndex := -1;
  // Recherche de la ligne contenant "implementation" pour isoler l'implémentation
  for i := 0 to FSource.Count - 1 do
  begin
    if AnsiSameText(Trim(FSource[i]), 'implementation') then
    begin
      ImplIndex := i;
      Break;
    end;
  end;

  // Si la section "implementation" est introuvable, on lève une exception.
  if ImplIndex = -1 then
    raise Exception.Create('La section "implementation" est introuvable dans le code source.')
  else
  begin
    // Conserve uniquement la partie après "implementation"
    TempList := TStringList.Create;
    try
      for i := ImplIndex + 1 to FSource.Count - 1 do
        TempList.Add(FSource[i]);
      FSource.Assign(TempList);
    finally
      TempList.Free;
    end;
  end;

  // Affecte le TTreeView pour l'affichage des résultats.
  FTreeView := TreeView;
end;

{*
  Destructeur de TPascalParser :
  Libère la mémoire utilisée par la liste de chaînes FSource.
*}
destructor TPascalParser.Destroy;
begin
  FSource.Free;
  inherited;
end;

{*
  Fonction ExtractHeader :
  À partir de l'indice courant dans FSource, extrait l'entête complète d'une déclaration
  (fonction, procédure, etc.) en tenant compte des parenthèses imbriquées et s'arrêtant au ';'
  lorsque les parenthèses sont correctement équilibrées.
*}
function TPascalParser.ExtractHeader(var Index: Integer): string;
var
  Header: string;
  Done: Boolean;
  CountParen: Integer;
  j: Integer;
begin
  // Initialise Header avec la ligne courante.
  Header := FSource[Index];
  Done := False;
  while not Done and (Index < FSource.Count) do
  begin
    CountParen := 0;
    Done := False;
    // Parcourt chaque caractère pour compter les parenthèses et détecter le point-virgule
    for j := 1 to Length(Header) do
    begin
      if Header[j] = '(' then
        Inc(CountParen)
      else if Header[j] = ')' then
        Dec(CountParen)
      // Si on rencontre un ';' et que les parenthèses sont équilibrées, l'entête est terminée.
      else if (Header[j] = ';') and (CountParen = 0) then
      begin
        Done := True;
        Break;
      end;
    end;
    // Si l'entête n'est pas complète, passe à la ligne suivante et concatène.
    if not Done then
    begin
      Inc(Index);
      if Index < FSource.Count then
        Header := Header + ' ' + FSource[Index]
      else
        Break;
    end;
  end;
  // Normalise les espaces multiples en un seul et retourne le header nettoyé.
  Result := Trim(TRegEx.Replace(Header, '\s+', ' '));
end;

{*
  Procédure ExtractBlock :
  À partir de l'indice courant, extrait le bloc de code associé à une déclaration (fonction/procédure)
  en tenant compte des débuts et fins de blocs (begin/end, try/case/etc.) grâce à une pile (Stack).
*}
procedure TPascalParser.ExtractBlock(var Index: Integer; out Block: TStringList);
var
  Line: string;
  CleanLine: string;
  Tokens: TMatchCollection;
  Token: TMatch;
  FoundMainBegin: Boolean;
  BlockStack: TStack<string>;
begin
  Block := TStringList.Create;
  FoundMainBegin := False;
  BlockStack := TStack<string>.Create;
  try
    // Parcours la liste de lignes à partir de l'indice donné.
    while (Index < FSource.Count) do
    begin
      Line := FSource[Index];
      Block.Add(Line);

      // Supprime les chaînes de caractères pour éviter que des mots-clés dans des strings faussent la détection.
      CleanLine := TRegEx.Replace(Line, '''(?:''''|[^''])*''', ' ');

      if not FoundMainBegin then
      begin
        // Détection du début du bloc de code (par exemple, le mot-clé "begin").
        if AnsiStartsText('begin', Trim(CleanLine)) then
        begin
          FoundMainBegin := True;
          BlockStack.Push('begin');
        end;
      end
      else
      begin
        // Recherche des mots-clés indiquant le début ou la fin d'un bloc.
        Tokens := TRegEx.Matches(LowerCase(CleanLine), '\b(begin|end|try|case|except|finally)\b');
        for Token in Tokens do
        begin
          if Token.Value = 'begin' then
            BlockStack.Push('begin')
          else if Token.Value = 'try' then
            BlockStack.Push('try')
          else if Token.Value = 'case' then
            BlockStack.Push('case')
          else if Token.Value = 'end' then
          begin
            // Un mot-clé "end" retire un élément de la pile.
            if BlockStack.Count > 0 then
              BlockStack.Pop;
          end;
        end;
      end;

      Inc(Index);

      // Lorsque la pile est vide, le bloc est complété.
      if FoundMainBegin and (BlockStack.Count = 0) then
        Break;
    end;
  finally
    BlockStack.Free;
  end;
end;

{*
  Fonction ExtractProcFuncDetails :
  Extrait des informations sur une déclaration de fonction, procédure, constructeur ou destructeur.
  Utilise des expressions rationnelles pour déterminer le type de déclaration et pour extraire le nom complet.
  Si le nom contient un qualificateur (par exemple, une classe), il est séparé du nom réel.
*}
function TPascalParser.ExtractProcFuncDetails(const Header: string; out Kind, Qualifier, Name: string): Boolean;
var
  RegEx: TRegEx;
  Match: TMatch;
  FullName: string;
  DotPos: Integer;
begin
  // Expression régulière pour identifier et extraire le type de déclaration et le nom complet.
  RegEx := TRegEx.Create(
    '^\s*(?:class\s+)?(function|procedure|constructor|destructor)\s+((?:[A-Za-z_]\w*\.)*[A-Za-z_]\w*)',
    [roIgnoreCase, roMultiLine]);

  Match := RegEx.Match(Header);
  if Match.Success then
  begin
    Kind := LowerCase(Match.Groups[1].Value);
    FullName := Match.Groups[2].Value;
    // Sépare le qualifier du nom en cherchant le dernier point '.'
    DotPos := LastDelimiter('.', FullName);
    if DotPos > 0 then
    begin
      Qualifier := Copy(FullName, 1, DotPos - 1);
      Name := Copy(FullName, DotPos + 1, Length(FullName) - DotPos);
    end
    else
    begin
      Qualifier := '';
      Name := FullName;
    end;
    Result := True;
  end
  else
    Result := False;
end;

{*
  Procédure Parse :
  Analyse l'intégralité du code source (contenu dans FSource) pour trouver et extraire les déclarations
  de fonctions, procédures, constructeurs et destructeurs.
  Chaque élément trouvé est ensuite ajouté sous le nœud approprié dans le TTreeView avec son code complet attaché
  dans la propriété Data du nœud.
*}
procedure TPascalParser.Parse;
var
  i: Integer;
  Header, Kind, Qualifier, Name, DisplayName: string;
  Node: TTreeNode;
  CodeBlock, FullCode: TStringList;
  ParentFunc, ParentProc, ParentCons, ParentDest: TTreeNode;
begin
  // Création des nœuds racines pour chaque type d'élément.
  ParentFunc := FTreeView.Items.Add(nil, 'Functions');
  ParentProc := FTreeView.Items.Add(nil, 'Procedures');
  ParentCons := FTreeView.Items.Add(nil, 'Constructors');
  ParentDest := FTreeView.Items.Add(nil, 'Destructors');

  i := 0;
  // Parcours chaque ligne du code source.
  while i < FSource.Count do
  begin
    // Vérifie si la ligne contient un mot-clé de déclaration (fonction, procédure, etc.)
    if (Pos(LowerCase('function'), LowerCase(FSource[i])) > 0) or
      (Pos(LowerCase('procedure'), LowerCase(FSource[i])) > 0) or
      (Pos(LowerCase('constructor'), LowerCase(FSource[i])) > 0) or
      (Pos(LowerCase('destructor'), LowerCase(FSource[i])) > 0) then
    begin
      // Extraction de l'entête complet de la déclaration.
      Header := ExtractHeader(i);
      if ExtractProcFuncDetails(Header, Kind, Qualifier, Name) then
      begin
        // Construit le nom d'affichage en ajoutant le qualificateur (classe) si nécessaire.
        if Qualifier <> '' then
          DisplayName := Qualifier + '.' + Name
        else
          DisplayName := Name;

        // Ajoute le nœud sous le parent correspondant.
        if Kind = 'function' then
          Node := FTreeView.Items.AddChild(ParentFunc, DisplayName)
        else if Kind = 'procedure' then
          Node := FTreeView.Items.AddChild(ParentProc, DisplayName)
        else if Kind = 'constructor' then
          Node := FTreeView.Items.AddChild(ParentCons, DisplayName)
        else if Kind = 'destructor' then
          Node := FTreeView.Items.AddChild(ParentDest, DisplayName);

        // Passe à la ligne suivante après l'entête et extrait le bloc de code associé.
        Inc(i);
        ExtractBlock(i, CodeBlock);
        // Concatène l'entête et le bloc en un seul objet TStringList.
        FullCode := TStringList.Create;
        FullCode.Add(Header);
        FullCode.AddStrings(CodeBlock);
        // Supprime les lignes vides pour obtenir un code plus propre.
        RemoveEmptyLines(FullCode);
        // Stocke le code complet dans la propriété Data du nœud pour un éventuel affichage/détaillage.
        Node.Data := FullCode;
        CodeBlock.Free;
      end;
    end
    else
      Inc(i);
  end;
end;

end.


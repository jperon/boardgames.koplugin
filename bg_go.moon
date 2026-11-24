-- bg_go.moon
-- Logique pure du Go (règles chinoises : suicides interdits, superko
-- positionnel). Aucune dépendance KOReader en dehors de `datastorage`, comme
-- `bg_othello`.
--
-- Le KOMI fait partie de la PARTIE (`@komi`) : il voyage dans l'instantane
-- d'annulation (`exporter` / `importer`) et dans go.sav, en derniere ligne
-- optionnelle « komi <nombre> ». Une sauvegarde anterieure, sans cette ligne,
-- reste lisible : `@komi` vaut alors nil et c'est l'appelant
-- (`board_games_go`) qui lui applique le komi courant.
--
-- Repere : plateau[y][x], x = 1..taille (colonnes), y = 1..taille (rangees).
-- Camp : 1 = noir (les noirs commencent), 2 = blanc.
-- Notation : colonnes a..t SANS la lettre i, rangee 1 EN BAS (camp des noirs
-- en bas). `Notation.nom` ne connait pas l'exclusion du 'i' : on gere ici le
-- petit décalage, sans modifier `bg_notation`.
import open from io
import char, byte from string
import concat, remove from table
DataStorage = require"datastorage"
SAV = "#{DataStorage\getDataDir!}/go.sav"

-- Découpe d'un export en lignes, **en conservant les lignes vides** (le
-- journal d'une partie neuve est une ligne vide) : un simple `gmatch "[^\n]+"`
-- la perdrait et décalerait les rangées du plateau.
decouper = (texte) ->
  lignes = {}
  reste = texte or ""
  while reste and #reste > 0
    pos = reste\find "\n"
    if pos
      lignes[#lignes + 1] = reste\sub 1, pos - 1
      reste = reste\sub pos + 1
    else
      lignes[#lignes + 1] = reste
      reste = ""
  lignes

with {}
  -- ----------------------------------------------------------------------------
  -- Notation locale (colonnes sans 'i', rangee 1 en bas)
  -- ----------------------------------------------------------------------------

  -- x = 1..19 -> "a".."h", "j".."t" (la lettre 'i' est sautee).
  .lettre = (x) =>
    char 96 + (x > 8 and x + 1 or x)

  -- "j5" -> x, y ; nil si mal forme ou hors plateau.
  .case = (nom) =>
    lettre, chiffres = (nom or "")\match "^(%l)(%d+)$"
    return nil unless lettre
    index = (byte lettre) - 96
    x = index > 9 and index - 1 or index
    return nil if index == 9 or x < 1 or x > @taille
    rang = tonumber chiffres
    return nil if rang < 1 or rang > @taille
    x, @taille + 1 - rang

  -- (x, y) -> "d4" (rangee 1 en bas).
  .nom_case = (x, y) =>
    "#{@lettre x}#{@taille + 1 - y}"

  -- ----------------------------------------------------------------------------
  -- Outils de plateau
  -- ----------------------------------------------------------------------------

  .dans_plateau = (x, y) => x >= 1 and x <= @taille and y >= 1 and y <= @taille

  -- Copie complete du plateau.
  .copier = =>
    copie = {}
    for y = 1, @taille
      ligne = {}
      for x = 1, @taille
        ligne[x] = @plateau[y][x]
      copie[y] = ligne
    copie

  -- Cle canonique d'une position (superko positionnel).
  .cle = (plateau) =>
    plateau = plateau or @plateau
    concat [concat ligne for ligne in *plateau], "/"

  -- Groupe de la couleur de la case (x, y) et ses libertes.
  -- Renvoie `cases, libertes` (deux listes de {x, y}).
  .groupe = (x, y) =>
    couleur = @plateau[y][x]
    return {}, {} if couleur == 0
    cases, liberties = {}, {}
    vus, marques = {}, {}
    vus[y] = {}
    vus[y][x] = true
    pile = {{x, y}}
    while #pile > 0
      sommet = remove pile
      cx, cy = sommet[1], sommet[2]
      cases[#cases + 1] = {cx, cy}
      for nx = cx - 1, cx + 1
        for ny = cy - 1, cy + 1
          continue unless (nx == cx and ny ~= cy) or (nx ~= cx and ny == cy)
          continue unless @dans_plateau nx, ny
          couleur_voisine = @plateau[ny][nx]
          if couleur_voisine == 0
            unless marques[ny]
              marques[ny] = {}
            unless marques[ny][nx]
              marques[ny][nx] = true
              liberties[#liberties + 1] = {nx, ny}
          else if couleur_voisine == couleur and not (vus[ny] and vus[ny][nx])
            unless vus[ny]
              vus[ny] = {}
            vus[ny][nx] = true
            pile[#pile + 1] = {nx, ny}
    cases, liberties

  -- Retire les groupes adverses sans liberte adjacent a (x, y) ; renvoie le
  -- nombre de pierres retirees. Le coup vient d'etre pose sur (x, y).
  -- `retires`, quand il est fourni, recoit les cases retirees ({x, y}) :
  -- `verifier_coup` s'en sert pour remettre le plateau exactement en etat.
  .retirer = (x, y, retires) =>
    n, adverse = 0, 3 - @joueur
    for nx = x - 1, x + 1
      for ny = y - 1, y + 1
        continue unless (nx == x and ny ~= y) or (nx ~= x and ny == y)
        continue unless @dans_plateau nx, ny
        continue unless @plateau[ny][nx] == adverse
        cases, liberties = @groupe nx, ny
        if #liberties == 0
          for {cx, cy} in *cases
            @plateau[cy][cx] = 0
            retires[#retires + 1] = {cx, cy} if retires
          n += #cases
    n

  -- ----------------------------------------------------------------------------
  -- Partie
  -- ----------------------------------------------------------------------------

  -- `komi` (optionnel) est LE komi de cette partie. Sans argument, il est
  -- laisse a nil : le module pur ne connait pas les reglages de l'interface.
  .commencer = (taille, komi) =>
    taille = taille or 9
    @taille = taille
    @komi = komi
    @plateau = {}
    for _ = 1, taille
      ligne = {}
      for _ = 1, taille
        ligne[#ligne + 1] = 0
      @plateau[#@plateau + 1] = ligne
    @joueur = 1
    @captures = {0, 0}
    @journal, @camps = {}, {}
    @passes = 0
    @vues = {}
    @vues[@cle!] = true
    @

  -- Le coup est-il legal ?  `true`, ou `nil, raison`.
  -- "occupee" (case prise), "suicide" (pas de liberte et aucune capture),
  -- "ko" (la position resultante a deja ete vue : superko positionnel).
  -- Le coup est joue EN PLACE sur le plateau puis integralement annule :
  -- aucune copie, aucun changement de @captures (seul `placer` les compte).
  .verifier_coup = (x, y) =>
    return nil, "hors plateau" unless @dans_plateau x, y
    return nil, "occupée" if @plateau[y][x] ~= 0
    plateau = @plateau
    plateau[y][x] = @joueur
    retires = {}
    @retirer x, y, retires
    _, liberties = @groupe x, y
    -- La cle ne sert qu'a detecter le ko : pas de calcul sur un suicide.
    deja_vue = false
    if #liberties > 0
      deja_vue = @vues[@cle!]
    -- Restauration exacte : pierres capturees remises, pierre jouee enlevee.
    for {cx, cy} in *retires
      plateau[cy][cx] = 3 - @joueur
    plateau[y][x] = 0
    return nil, "suicide" if #liberties == 0
    return nil, "ko" if deja_vue
    true

  .placer = (x, y) =>
    return nil unless @dans_plateau x, y
    return nil unless @verifier_coup x, y
    @plateau[y][x] = @joueur
    @captures[@joueur] += @retirer x, y
    @journal[#@journal + 1] = @nom_case x, y
    @camps[#@camps + 1] = @joueur
    @vues[@cle!] = true
    @passes = 0
    @joueur = 3 - @joueur
    @

  .passer = =>
    @journal[#@journal + 1] = "pass"
    @camps[#@camps + 1] = @joueur
    @passes += 1
    @joueur = 3 - @joueur
    @

  -- Les deux derniers coups du journal sont-ils des passages ?
  .deux_passes = =>
    n = #@journal
    n >= 2 and @journal[n] == "pass" and @journal[n - 1] == "pass"

  -- Copie du journal (noms de cases et "pass").
  .coups = => [nom for nom in *@journal]

  -- Rejoue une liste de coups depuis une partie neuve de la meme taille.
  -- `true`, ou `nil, "coup illégal n°i : nom"`.
  .rejouer = (liste) =>
    @commencer @taille
    for i, nom in ipairs liste or {}
      if nom == "pass"
        @passer!
      else
        x, y = @case nom
        return nil, "coup illégal n°#{i} : #{nom}" unless x
        return nil, "coup illégal n°#{i} : #{nom}" unless @verifier_coup x, y
        @placer x, y
    true

  -- ----------------------------------------------------------------------------
  -- Serialisation
  -- ----------------------------------------------------------------------------

  .exporter = =>
    entete = "#{@taille}\n#{@joueur}\n#{@captures[1]} #{@captures[2]}\n"
    buf = {entete .. concat(@journal, ",")}
    for ligne in *@plateau
      buf[#buf + 1] = concat [tostring c for c in *ligne]
    -- Le komi est en DERNIERE ligne : les anciens instantanes / .sav, qui
    -- s'arretent au plateau, restent lisibles (leur komi est fourni par
    -- l'appelant).
    buf[#buf + 1] = "komi #{@komi}" if @komi ~= nil
    concat buf, "\n"

-- Import d'un export : la taille, le joueur, les captures, le journal et le
  -- plateau sont pris dans le texte ; l'ensemble des positions vues est
  -- reconstruit en rejouant le journal depuis une partie neuve de la même
  -- taille (le plateau importé est ensuite remis en place). Tout est validé
  -- avant d'être appliqué : un import refusé ne change rien à la partie.
  .importer = (texte) =>
    lignes = decouper texte
    return false if #lignes < 5
    taille_lue = tonumber lignes[1]
    return false unless taille_lue == 9 or taille_lue == 13 or taille_lue == 19
    joueur_lu = tonumber lignes[2]
    return false unless joueur_lu == 1 or joueur_lu == 2
    nb1, nb2 = lignes[3]\match "^(%d+)%s+(%d+)$"
    return false unless nb1 and nb2
    -- Ancien format : autant de lignes que le plateau. Format actuel : une
    -- ligne de plus, « komi <nombre> », apres le plateau.
    return false unless #lignes == taille_lue + 4 or #lignes == taille_lue + 5
    komi_lu = nil
    if #lignes == taille_lue + 5
      mot, valeur = lignes[#lignes]\match "^%s*(%a+)%s+(.-)%s*$"
      return false unless mot == "komi"
      komi_lu = tonumber valeur
      return false unless komi_lu
    plateau_lu = {}
    for i = 5, taille_lue + 4
      brute = lignes[i]
      longueur = #brute
      ligne_lu = {}
      for j = 1, longueur
        ligne_lu[j] = tonumber brute\sub j, j
      plateau_lu[#plateau_lu + 1] = ligne_lu
    return false unless #plateau_lu == taille_lue
    for ligne_lu in *plateau_lu
      return false unless #ligne_lu == taille_lue
      for cellule in *ligne_lu
        return false unless cellule == 0 or cellule == 1 or cellule == 2
    journal_lu = {}
    for nom in (lignes[4] or "")\gmatch "[^,]+"
      journal_lu[#journal_lu + 1] = nom
    -- Sauvegarde de l'état courant : le rejeu se fait sur une partie neuve,
    -- l'état précédent est restauré si un coup du journal est refusé.
    taille_sauve = @taille
    plateau_sauve = @plateau
    joueur_sauve = @joueur
    captures_sauve = @captures
    journal_sauve, camps_sauve = @journal, @camps
    passes_sauve = @passes
    komi_sauve = @komi
    vues_sauve = {}
    for cle, vue in pairs @vues
      vues_sauve[cle] = vue
    @commencer taille_lue
    for nom in *journal_lu
      if nom == "pass"
        @passer!
      else
        x, y = @case nom
        if not (x and @verifier_coup x, y)
          @taille, @plateau, @joueur = taille_sauve, plateau_sauve, joueur_sauve
          @captures = captures_sauve
          @journal, @camps, @passes = journal_sauve, camps_sauve, passes_sauve
          @komi = komi_sauve
          @vues = vues_sauve
          return false
        @placer x, y
    @plateau = plateau_lu
    @joueur = joueur_lu
    @captures = {tonumber(nb1), tonumber(nb2)}
    @komi = komi_lu
    true

  .sauver = =>
    if f = open SAV, "w"
      f\write @exporter!
      f\close!
      true

  .charger = =>
    @commencer 9
    if f = open SAV
      texte = f\read "*a"
      f\close!
      @importer texte if texte and #texte > 0
    @

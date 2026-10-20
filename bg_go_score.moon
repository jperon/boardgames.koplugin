-- bg_go_score.moon
-- Décompte chinois du Go (module pur, lot 2). Aucune dépendance KOReader ; le
-- plateau est passe en argument. `ai_go` n'est requis que pour `AiGo.KOMI`.
--
-- Repere : plateau[y][x], x et y = 1..taille (#plateau), 0 = vide,
-- 1 = pierre noire, 2 = pierre blanche.
--
-- Regle chinoise (decompte par surface) : le score d'un camp est la somme de
-- ses pierres vivantes et des points de son territoire, c'est-a-dire les
-- regions vides connexes bordees UNIQUEMENT par ses pierres. Une region vide
-- bordee par les deux couleurs, ou par aucune pierre (plateau vide ou dame),
-- n'est a personne. Le komi s'ajoute au blanc.
import remove from table
AiGo = require "ai_go"

with {}

  -- Copie du plateau sans les pierres listees dans `morts` (liste de {x, y}) :
  -- elles sont retirees et traitees comme vides. L'argument n'est pas modifie.
  .sans_morts = (plateau, morts) =>
    copie = {}
    for y = 1, #plateau
      ligne = {}
      for x = 1, #plateau[y]
        ligne[x] = plateau[y][x]
      copie[y] = ligne
    for {x, y} in *morts or {}
      if x and y and copie[y] and copie[y][x] ~= nil and copie[y][x] ~= 0
        copie[y][x] = 0
    copie

  -- Les regions vides du plateau, en parcours par couche (4 voisins). Chaque
  -- region est `{cases = {{x, y}...}, bordure = {[1] = bool, [2] = bool}}`,
  -- `bordure[c]` vrai si la region touche une pierre de la couleur c.
  .regions = (plateau) =>
    taille = #plateau
    dans = (x, y) -> x >= 1 and x <= taille and y >= 1 and y <= taille
    resultat = {}
    vues = {}
    for y = 1, taille
      vues[y] = {}
    for y = 1, taille
      for x = 1, taille
        continue unless plateau[y][x] == 0
        continue if vues[y][x]
        cases, bordure = {}, {[1]: false, [2]: false}
        pile = {{x, y}}
        vues[y][x] = true
        while #pile > 0
          sommet = remove pile
          cx, cy = sommet[1], sommet[2]
          cases[#cases + 1] = {cx, cy}
          for nx = cx - 1, cx + 1
            for ny = cy - 1, cy + 1
              continue unless (nx == cx and ny ~= cy) or (nx ~= cx and ny == cy)
              continue unless dans nx, ny
              couleur = plateau[ny][nx]
              if couleur == 0
                unless vues[ny][nx]
                  vues[ny][nx] = true
                  pile[#pile + 1] = {nx, ny}
              else
                bordure[couleur] = true
        resultat[#resultat + 1] = {cases: cases, bordure: bordure}
    resultat

  -- Score chinois. `komi` est ajoute au blanc ; `morts` est la liste des
  -- {x, y} des pierres retirees avant le decompte.
  -- Renvoie `{noir, blanc, territoire_noir, territoire_blanc, pierres_noir,
  -- pierres_blanc, vainqueur}` ; `vainqueur` vaut 1 (noir), 2 (blanc) ou 0.
  .score = (plateau, komi, morts) =>
    komi = AiGo.KOMI if komi == nil
    plateau = @sans_morts plateau, morts
    taille = #plateau
    pierres = {0, 0, 0}
    for y = 1, taille
      for x = 1, taille
        couleur = plateau[y][x]
        pierres[couleur] += 1 if couleur == 1 or couleur == 2
    territoire = {0, 0, 0}
    for region in *@regions plateau
      bordure = region.bordure
      -- Exclusif : bordée par une seule couleur. Le reste est dame.
      if bordure[1] and not bordure[2]
        territoire[1] += #region.cases
      else if bordure[2] and not bordure[1]
        territoire[2] += #region.cases
    noir = pierres[1] + territoire[1]
    blanc = pierres[2] + territoire[2] + (komi or 0)
    vainqueur = if noir > blanc then 1 else if blanc > noir then 2 else 0
    {
      noir: noir
      blanc: blanc
      territoire_noir: territoire[1]
      territoire_blanc: territoire[2]
      pierres_noir: pierres[1]
      pierres_blanc: pierres[2]
      vainqueur: vainqueur
    }
-- bg_notation.moon
-- Noms de cases, rotation d'affichage et sérialisation d'un journal de coups.
-- Module PUR (aucun require de KOReader). Les noms sont toujours ceux du camp
-- des blancs : la notation ne dépend jamais de l'orientation d'affichage.
import char, byte from string
import concat from table

Notation = {}

-- (x, y) moteur -> "e4". `depuis_haut` : rangée = y (Othello) ; sinon les
-- blancs sont en bas et la rangée vaut lignes + 1 - y.
Notation.nom = (x, y, lignes, depuis_haut) ->
  rang = depuis_haut and y or lignes + 1 - y
  "#{char 96 + x}#{rang}"

-- "e4" -> x, y moteur ; nil si mal formé ou hors plateau.
Notation.case = (nom, colonnes, lignes, depuis_haut) ->
  lettre, chiffres = (nom or "")\match "^(%l)(%d+)$"
  return nil unless lettre
  x = byte(lettre) - 96
  rang = tonumber chiffres
  return nil if x < 1 or x > colonnes or rang < 1 or rang > lignes
  x, depuis_haut and rang or lignes + 1 - rang

-- Rotation de 180° d'une case d'écran/moteur (vue du second joueur).
Notation.pivoter = (c, r, colonnes, lignes) -> colonnes + 1 - c, lignes + 1 - r

Notation.joindre = (liste) -> concat liste, "|"

Notation.separer = (texte) -> [c for c in (texte or "")\gmatch "[^|]+"]

-- Ligne d'etat commune « Dernier coup : … ». `texte` est la partie propre au
-- jeu (« blancs e2e4 », « noirs passe », « blancs c3-e5-g7 »…) ; nil (ou vide)
-- quand aucun coup n'a ete joue, la base n'ajoute alors aucune ligne.
Notation.LIBELLE_DERNIER_COUP = "Dernier coup : "

Notation.ligne_dernier_coup = (texte) ->
  return nil unless texte and texte != ""
  Notation.LIBELLE_DERNIER_COUP .. texte

Notation
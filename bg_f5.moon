-- bg_f5.moon
-- Suite de coups de l'othello au format `f5d6c3…` : la suite des NOMS de
-- cases jouees (journal othello, voir docs/formats.md), concaténés, sans
-- séparateur. Module PUR (aucun require de KOReader) : la conversion
-- elle-même, c'est-à-dire la lecture d'une suite, ne dépend d'aucun moteur.
--
--   F5.exporter coups -> "f5d6c3…"     -- liste des noms de cases
--   F5.importer texte -> liste | nil, erreur
--
-- L'import est tolérant quant à la mise en forme : espaces, tabulations et
-- fins de ligne sont ignorés, la casse est ramenée en minuscules. Il est
-- strict quant au contenu : un nom hors plateau (`z9`, `a9`, `i1`) est refusé
-- avec une erreur lisible, jamais une exception. La LÉGALITÉ des coups, elle,
-- n'est pas vérifiée ici (un `f5d6…` peut être une partie impossible) : c'est
-- l'appelant qui rejoue la suite sur une copie de la partie avant de l'accepter.

import concat from table
import lower from string

F5 = {}
Notation = require "bg_notation"

COLONNES, LIGNES = 8, 8

-- Liste de noms de cases -> suite concaténée. Les noms sont pris tels quels :
-- ils viennent du journal, donc déjà en minuscules.
F5.exporter = (coups) ->
  concat [tostring(nom)\lower! for nom in *coups or {}]

-- Texte -> liste de noms de cases normalisés | nil, erreur lisible. Le texte
-- est ramené à la forme compacte (espaces, tabulations et fins de ligne
-- retirés), puis lu par groupes de deux caractères ; chaque groupe doit être un
-- nom de case du plateau.
F5.importer = (texte) ->
  return nil, "suite de coups illisible" unless type(texte) == "string"
  compact = texte\lower!\gsub "%s", ""
  return nil, "suite de coups tronquée" if #compact % 2 ~= 0
  coups = {}
  for i = 1, #compact, 2
    nom = compact\sub i, i + 1
    unless (nom\match "^%a%d+$") and Notation.case(nom, COLONNES, LIGNES, true)
      return nil, "nom de case invalide : #{nom}"
    coups[#coups + 1] = nom
  coups

F5.COLONNES = COLONNES
F5.LIGNES = LIGNES

F5
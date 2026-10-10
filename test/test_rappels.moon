-- test/test_rappels.moon
-- Test de garde GLOBAL contre la classe de défaut « flèche épaisse en rappel ».
--
-- Un rappel passé à un autre module et appelé comme FONCTION SIMPLE (un seul
-- argument) ne doit JAMAIS être écrit avec `=>` : la flèche épaisse injecte
-- `self` comme premier argument, l'appelant `rappel x` passe alors `x` dans
-- `self` et l'argument réel est perdu (cf. AGENTS.md, « Rappels et flèches »).
--
-- On scanne la SOURCE des fichiers concernés et on échoue si :
--   - une même ligne contient un appel `\reflechir` et un rappel `) =>` ;
--   - une même ligne contient un champ `rappel:` / `callback:` et `) =>` ;
--   - un champ `rappel:` / `callback:` est suivi, à la ligne non vide
--     suivante, d'une fonction `(x) =>` (cas multi-ligne).
--
-- Les DÉFINITIONS (`Adversaire.reflechir = (…) =>`, `reflechir: (…) =>`) ne
-- sont pas des rappels : on exige `\reflechir` (appel de méthode) et le motif
-- `) =>` pour ne pas les confondre.
helpers = require "test.helpers"
import insert from table

results = {}
push = (v) -> results[#results + 1] = v

FICHIERS = {
  "board_games_othello.moon"
  "board_games_checkers.moon"
  "board_games_latrunculorum.moon"
  "board_games_chess.moon"
  "board_games_rithmomachia.moon"
  "dialogue_partie.moon"
  "adversaire.moon"
  "adversaire_uci.moon"
  "victoires_ui.moon"
}

-- Motifs littéraux d'une flèche épaisse en position de rappel sur UNE ligne.
ligne_fautive = (l) ->
  a_sujet = l\find("\\reflechir", 1, true) or
    l\find("rappel:", 1, true) or
    l\find("callback:", 1, true)
  a_sujet and l\find(") =>", 1, true) != nil

-- Champ `rappel:` / `callback:` sans flèche sur la ligne : on regarde la
-- prochaine ligne non vide (cas multi-ligne `rappel:\n  (x) =>`).
champ_ouvert = (l) ->
  (l\find("rappel:", 1, true) or l\find("callback:", 1, true)) and
    not l\find("=>", 1, true) and not l\find("->", 1, true)

scan = (nom) ->
  fautes = {}
  f = io.open nom, "r"
  unless f
    insert fautes, "#{nom} : introuvable"
    return fautes
  src = f\read "*a"
  f\close!
  lignes = [l for l in src\gmatch "([^\n]*)\n"]
  insert lignes, src\match "([^\n]*)$"
  for i, l in ipairs lignes
    if ligne_fautive l
      insert fautes, "#{nom}:#{i} : rappel en flèche épaisse =>"
    elseif champ_ouvert l
      j = i + 1
      while j <= #lignes and lignes[j]\match "^%s*$"
        j += 1
      if j <= #lignes and lignes[j]\find(") =>", 1, true)
        insert fautes, "#{nom}:#{i}/#{j} : rappel multi-ligne en flèche épaisse =>"
  fautes

push helpers.runTest "rappels : aucune flèche épaisse dans reflechir/rappel/callback", ->
  fautes = {}
  for nom in *FICHIERS
    for faute in *scan nom
      insert fautes, faute
  if #fautes > 0
    msg = "flèches épaisses interdites dans les rappels :\n"
    for faute in *fautes
      msg ..= "  " .. faute .. "\n"
    error msg, 2

os.exit 1 if not helpers.report results
print "All tests passed"

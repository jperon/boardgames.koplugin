-- test/test_pdn.moon
-- Export / import PDN des Dames 10×10 et des Checkers 8×8 : numérotation des
-- cases sombres, partie d'ouverture écrite à la main, rafle, dame volante,
-- rejouage de 20 parties aléatoires sur les deux tailles, lecture d'un
-- fichier réel (CRLF, commentaires, variantes, NAG), coup illégal refusé,
-- ambiguïté d'une rafle, et crochets `def` (export/import) sans jamais
-- toucher à la partie en cours.
helpers = require "test.helpers"
require "test.faux_koreader"

-- Double de tampon : board_games_checkers dessine, il faut le stub minimal.
BB = {}
BB.__index = BB
BB.Color8A = (...) -> {c: table.concat {..., ","}}
BB.COLOR_BLACK = 0x000000
BB.COLOR_WHITE = 0xFFFFFF
BB.COLOR_GRAY_5 = 0x202020
BB.COLOR_GRAY_9 = 0xE0E0E0
BB.new = (w, h) -> setmetatable {w: w, h: h, blits: {}, rects: {}}, BB
BB.fill = -> nil
BB.paintCircle = -> nil
BB.paintRect = (bb, x, y, w, h, c) -> bb.rects[#bb.rects + 1] = {x: x, y: y, w: w, h: h, c: c}
BB.alphablitFrom = (so, s, x, y) -> so.blits[#so.blits + 1] = {sprite: s, x: x, y: y}
package.loaded["ffi/blitbuffer"] = BB

Pdn = require "bg_pdn"
CheckersModule = require "board_games_checkers"
Notation = require "bg_notation"
Checkers = require "bg_checkers"
import concat from table

results = {}
push = (v) -> results[#results + 1] = v

sombre = (x, y) -> (x + y) % 2 == 1

-- Rappel : Pdn.case rend deux valeurs ; un appel entre parenthèses ne les
-- propagerait pas, on passe donc par un rappel.
case_de = (n, taille) -> Pdn.case n, taille

-- Texte des coups d'un export PDN (ce qui suit la ligne vide des en-têtes).
mouvements_de = (texte) ->
  i = texte\find "\n\n", 1, true
  corps = if i then texte\sub(i + 2) else texte
  [m for m in corps\gmatch "%S+"]

-- Ouverture 10×10 écrite à la main, chaque coup vérifié case par case :
--  1. 32-28 18-23   d4(4,7) e5(5,6) / e7(5,4) f6(6,5)
--  2. 34-30 23x32   h4(8,7) i5(9,6) / f6(6,5) x e5(5,6) -> d4(4,7)
--  3. 37x28 12-18   c3(3,8) x d4(4,7) -> e5(5,6) / d8(4,3) e7(5,4)
COUPS_OUVERTURE = {
  "d4 e5",
  "e7 f6",
  "h4 i5",
  "f6 d4",
  "c3 e5",
  "d8 e7",
}
MOUVEMENTS_OUVERTURE = {
  "32-28", "18-23", "34-30", "23x32", "37x28", "12-18",
}
PDN_OUVERTURE = concat {
  '[Event "Dames 10×10"]'
  '[Date "2026.10.13"]'
  '[White "Humain"]'
  '[Black "Machine"]'
  '[Result "*"]'
  '[GameType "20"]'
  ""
  "1. 32-28 18-23"
  "2. 34-30 23x32"
  "3. 37x28 12-18"
  ""
}, "\n"

-- Ouverture des Checkers 8×8 : 21-17 9-13 (a3 b4 / b6 a5), vérifiée sur le
-- moteur : le pion blanc (1,6) joue (2,5), le noir (2,3) répond (1,4).
COUPS_CHECKERS = {
  "a3 b4",
  "b6 a5",
}
MOUVEMENTS_CHECKERS = {
  "21-17", "9-13",
}

-- Partie de 19 coups aboutissant à une dame volante : rafles (33x22x31,
-- 21x12x1), promotion au 18e coup (b6 d8 b10, la case 1) puis prise volante
-- du 19e coup : b10(2,1) glisse au-dessus de la case vide c9 (3,3) pour
-- prendre le noir 7 (3,2) en 12 (4,3), puis prend le noir 18 (5,4) en 23.
COUPS_VOLANT = {
  "b4 a5",
  "a7 b6",
  "d4 c5",
  "b6 d4",
  "c3 e5",
  "b8 a7",
  "a5 b6",
  "a7 c5",
  "e5 d6",
  "c7 e5",
  "f4 d6 b4",
  "a9 b8",
  "b4 a5",
  "b10 a9",
  "a5 b6",
  "d8 c7",
  "b6 d8 b10",
  "d10 c9",
  "b10 d8 f6",
}
MOUVEMENTS_VOLANT = {
  "31-26", "16-21", "32-27", "21x32", "37x28", "11-16", "26-21", "16x27"
  "28-22", "17x28", "33x22x31", "6-11", "31-26", "1-6", "26-21", "12-17"
  "21x12x1", "2-7", "1x12x23"
}

-- Position où deux rafles partent de la même case (20) et finissent sur la
-- même case (38) : 20x29x38x47x36x27x38 et 20x29x38x27x36x47x38.
MOUVEMENTS_AMBIGUS = concat {
  "1. 31-27 17-22"
  "2. 37-31 19-24"
  "3. 42-37 16-21"
  "4. 27x16 24-29"
  "5. 34x23 18x29"
  "6. 33x24 20x29"
  "7. 35-30 14-20"
  "8. 47-42 9-14"
  "9. 39-33 29-34"
  "10. 40x29 4-9"
  "11. 30-25 13-19"
  "12. 31-27 22x31"
  "13. 37x26 8-13"
  "14. 36-31 2-8"
  "15. 33-28 11-17"
  "16. 38-33 17-22"
  "17. 28x17 12x21"
  "18. 26x17 7-11"
  "19. 16x7 1x12x21"
  "20. 29-24"
}, "\n"
COUPS_AMBIGUS = {
  "b4 c5",
  "c7 d6",
  "c3 b4",
  "g7 h6",
  "d2 c3",
  "a7 b6",
  "c5 a7",
  "h6 g5",
  "h4 f6",
  "e7 g5",
  "f4 h6",
  "i7 g5",
  "j4 i5",
  "h8 i7",
  "c1 d2",
  "g9 h8",
  "g3 f4",
  "g5 h4",
  "i3 g5",
  "h10 g9",
  "i5 j6",
  "f8 g7",
  "b4 c5",
  "d6 b4",
  "c3 a5",
  "e9 f8",
  "a3 b4",
  "d10 e9",
  "f4 e5",
  "b8 c7",
  "e3 f4",
  "c7 d6",
  "e5 c7",
  "d8 b6",
  "a5 c7",
  "c9 b8",
  "a7 c9",
  "b10 d8 b6",
  "g5 h6",
}

-- Partie aléatoire à graine fixe : joue des coups légaux (même chemin que le
-- moteur : départ puis chemin) tant que la partie n'est pas finie.
partie_aleatoire = (taille, nb_coups, graine) ->
  math.randomseed graine
  d = CheckersModule.def_dames taille
  d.nouvelle_partie_humaine!
  joues = 0
  garde = 0
  while joues < nb_coups and garde < 20000
    garde += 1
    break if d.est_finie!
    pos = d.position_ia!
    coups = pos\coups!
    n = #coups
    break if n == 0
    avant = #(d.coups!)
    clics = pos\vers_clics coups[math.random n]
    {sx, sy} = clics[1]
    d.tap sx, sy
    for i = 2, #clics
      {mx, my} = clics[i]
      d.tap mx, my
    joues += 1 if #(d.coups!) > avant
  d.coups!

push helpers.runTest "numérotation PDN 10x10 : (2,1)=1, (1,2)=6, aller-retour sur les 50 cases", ->
  helpers.assertEqual Pdn.numero(2, 1, 10), 1, "la case (2,1) vaut 1"
  helpers.assertEqual Pdn.numero(1, 2, 10), 6, "la case (1,2) vaut 6"
  helpers.assertEqual Pdn.numero(1, 1, 10), nil, "une case claire n'a pas de numéro"
  helpers.assertEqual Pdn.numero(2, 2, 10), nil, "ni (2,2)"
  vus = {}
  for y = 1, 10
    for x = 1, 10
      continue unless sombre x, y
      n = Pdn.numero x, y, 10
      helpers.assertTrue n >= 1 and n <= 50, "numéro dans 1..50 (#{n})"
      helpers.assertFalse vus[n], "aucun numéro employé deux fois (#{n})"
      vus[n] = true
      bx, by = case_de n, 10
      helpers.assertEqual "#{bx},#{by}", "#{x},#{y}", "aller-retour numéro -> case"
      nx, ny = Notation.case Notation.nom(x, y, 10, false), 10, 10, false
      helpers.assertEqual "#{nx},#{ny}", "#{x},#{y}", "le nom de la case redonne la même case"
  for n = 51, 60
    bx = case_de n, 10
    helpers.assertFalse bx, "#{n} : hors plateau 10x10"

push helpers.runTest "numérotation PDN 8x8 : 32 cases, 1..12 aux noirs et 21..32 aux blancs", ->
  helpers.assertEqual Pdn.numero(2, 1, 8), 1, "la case (2,1) vaut 1"
  helpers.assertEqual Pdn.numero(1, 2, 8), 5, "la case (1,2) vaut 5"
  vus = {}
  for y = 1, 8
    for x = 1, 8
      continue unless sombre x, y
      n = Pdn.numero x, y, 8
      helpers.assertTrue n >= 1 and n <= 32, "numéro dans 1..32 (#{n})"
      helpers.assertFalse vus[n], "aucun numéro employé deux fois (#{n})"
      vus[n] = true
      bx, by = case_de n, 8
      helpers.assertEqual "#{bx},#{by}", "#{x},#{y}", "aller-retour numéro -> case"
  m = Checkers{board_size: 8}
  m\reset!
  for y = 1, 8
    for x = 1, 8
      p = m\get_piece x, y
      continue unless p
      n = Pdn.numero x, y, 8
      if p\is_white!
        helpers.assertTrue n >= 21 and n <= 32, "un blanc porte un numéro 21..32 (#{n})"
      else
        helpers.assertTrue n >= 1 and n <= 12, "un noir porte un numéro 1..12 (#{n})"

push helpers.runTest "ouverture 10x10 : export exactement attendu, réimport identique", ->
  texte, err = Pdn.exporter COUPS_OUVERTURE, 10,
    Event: "Dames 10×10"
    Date: "2026.10.13"
    White: "Humain"
    Black: "Machine"
    Result: "*"
  helpers.assertFalse err, "pas d'erreur à l'export"
  helpers.assertEqual texte, PDN_OUVERTURE, "texte PDN de l'ouverture"
  r, err = Pdn.importer PDN_OUVERTURE, 10
  helpers.assertFalse err, "pas d'erreur à l'import"
  helpers.assertEqual concat(r.coups, "|"), concat(COUPS_OUVERTURE, "|"), "mêmes coups bruts"
  helpers.assertEqual r.entetes.Event, "Dames 10×10", "en-tête Event relu"
  helpers.assertEqual r.entetes.White, "Humain", "en-tête White relu"
  helpers.assertEqual r.entetes["GameType"], "20", "en-tête GameType relu"

push helpers.runTest "ouverture 8x8 : 21-17 9-13, GameType 21", ->
  texte, err = Pdn.exporter COUPS_CHECKERS, 8,
    Event: "Checkers"
    White: "Humain"
    Black: "Humain"
    Result: "*"
  helpers.assertFalse err, "pas d'erreur à l'export"
  helpers.assertTrue texte\match('%[GameType "21"%]'), "GameType 21 en tête"
  mvt = mouvements_de texte
  helpers.assertEqual concat(mvt, " "), "1. 21-17 9-13", "mouvements exportés"
  r, err = Pdn.importer texte, 8
  helpers.assertFalse err, "pas d'erreur à l'import"
  helpers.assertEqual concat(r.coups, "|"), concat(COUPS_CHECKERS, "|"), "mêmes coups bruts"

push helpers.runTest "un résultat terminé est écrit en fin de texte des coups", ->
  texte = Pdn.exporter COUPS_OUVERTURE, 10, {Event: "Finie", Result: "1-0"}
  mvt = mouvements_de texte
  helpers.assertEqual mvt[#mvt], "1-0", "le résultat clôt le texte"
  r = Pdn.importer texte, 10
  helpers.assertEqual concat(r.coups, "|"), concat(COUPS_OUVERTURE, "|"), "les coups restent lus"
  helpers.assertEqual r.entetes.Result, "1-0", "résultat relu"

push helpers.runTest "rafle et dame volante 10x10 : export attendu, réimport à l'identique", ->
  texte, err = Pdn.exporter COUPS_VOLANT, 10, {Event: "Volante"}
  helpers.assertFalse err, "pas d'erreur à l'export"
  m = mouvements_de texte
  sans_numeros = [c for c in *m when not c\match "^%d+%.$"]
  helpers.assertEqual concat(sans_numeros, " "), concat(MOUVEMENTS_VOLANT, " "), "les 19 coups exportés"
  r, err = Pdn.importer texte, 10
  helpers.assertFalse err, "pas d'erreur à l'import"
  helpers.assertEqual concat(r.coups, "|"), concat(COUPS_VOLANT, "|"), "rejeu identique coup par coup"

push helpers.runTest "la dame volante du 19e coup glisse au-delà d'une case vide", ->
  texte = Pdn.exporter COUPS_VOLANT, 10, {}
  m = mouvements_de texte
  helpers.assertEqual m[#m], "1x12x23", "le dernier coup est la rafle volante 1x12x23"
  -- Le coup brut « b10 d8 f6 » ne peut être rendu que par la chaîne 1x12x23 :
  -- b10 = (2,1) = 1, la case (3,2) = 7 (un noir) est prise en sautant la case
  -- vide (3,3), puis le noir (5,4) = 18 est pris en 23 = (6,5).
  r = Pdn.importer texte, 10
  helpers.assertEqual r.coups[#r.coups], "b10 d8 f6", "import du coup volant"
  dixhuit = [COUPS_VOLANT[i] for i = 1, 18]
  sans_volant = (texte\gsub("%s+1x12x23%s*$", ""))
  complet = sans_volant .. " 20. 1x23"
  r2, err = Pdn.importer complet, 10
  helpers.assertFalse err, "la forme abrégée 1x23 est acceptée"
  helpers.assertEqual r2.coups[#r2.coups], "b10 d8 f6", "et désigne la même rafle volante"
  debut_r2 = [r2.coups[i] for i = 1, 18]
  helpers.assertEqual concat(dixhuit, "|"), concat(debut_r2, "|"), "les dix-huit coups précédents sont inchangés"

push helpers.runTest "ambiguïté d'une rafle (même départ, même arrivée) : premier coup légal", ->
  r, err = Pdn.importer MOUVEMENTS_AMBIGUS, 10
  helpers.assertFalse err, "pas d'erreur sur la position ambiguë"
  helpers.assertEqual concat(r.coups, "|"), concat(COUPS_AMBIGUS, "|"), "les 39 coups sont relus"
  -- Après ces 39 coups, deux rafles partent de 20 et finissent en 38 :
  -- 20x29x38x47x36x27x38 et 20x29x38x27x36x47x38.
  essai = MOUVEMENTS_AMBIGUS .. "\n21. 20x38"
  court, err = Pdn.importer essai, 10
  helpers.assertFalse err, "la forme abrégée ne lève aucune exception"
  helpers.assertEqual court.coups[#court.coups], "i7 g5 e3 c1 a3 c5 e3", "premier coup légal"
  essai = MOUVEMENTS_AMBIGUS .. "\n21. 20x29x38x27x36x47x38"
  complet, err = Pdn.importer essai, 10
  helpers.assertFalse err, "la chaîne complète est acceptée"
  helpers.assertEqual complet.coups[#complet.coups], "i7 g5 e3 c5 a3 c1 e3", "c'est la deuxième chaîne"
  essai = MOUVEMENTS_AMBIGUS .. "\n21. 20x29x38x47x36x27x38"
  autre, err = Pdn.importer essai, 10
  helpers.assertFalse err, "l'autre chaîne est acceptée"
  helpers.assertEqual autre.coups[#autre.coups], "i7 g5 e3 c1 a3 c5 e3", "et rend le premier coup légal"

push helpers.runTest "fichier réel : CRLF, commentaires, variantes, NAG, en-têtes inconnus", ->
    brut = concat {
      '[Event "Dames 10×10"]'
      '[Site "Paris"]'
      '[Unknown "peu importe"]'
      '[GameType "20"]'
      ""
      "1. 32-28 {le gambit du roi} 18-23 ; coup joué"
      "2. 34-30 (variante 34-29) 23x32 $1"
      "3. 37x28 12-18"
      "4-5. *"
    }, "\r\n"
    r, err = Pdn.importer brut, 10
    helpers.assertFalse err, "pas d'erreur : #{err}"
    helpers.assertEqual concat(r.coups, "|"), concat(COUPS_OUVERTURE, "|"), "les six coups malgré les fioritures"
    helpers.assertEqual r.entetes.Site, "Paris", "en-tête Site relu"
    helpers.assertEqual r.entetes.Unknown, "peu importe", "en-tête inconnu conservé"

push helpers.runTest "coup illégal : refus avec un message lisible, jamais d'exception", ->
    r, err = Pdn.importer "1. 32-28 18-23 2. 99-88", 10
    helpers.assertFalse r, "aucune partie rendue"

    trouve = tostring err

    trouve = trouve\match "illégal"

    helpers.assertTrue err and trouve, "message lisible (#{err})"
    r, err = Pdn.importer "1. 32-28 18-23 2. 32-28", 10
    helpers.assertFalse r, "un coup déjà joué est refusé"
    r, err = Pdn.importer "1. 32-28 18-23 2. 34x30", 10
    helpers.assertFalse r, "une prise là où il n'y a rien à prendre est refusée"
    r, err = Pdn.importer "1. 32-28 18-23 2. bidon", 10
    helpers.assertFalse r, "un jeton incompréhensible est refusé"

    trouve = tostring err

    trouve = trouve\match "illisible"

    helpers.assertTrue err and trouve, "message lisible (#{err})"
    r, err = Pdn.importer "", 10
    helpers.assertFalse r, "un fichier vide est refusé"
    texte, err = Pdn.exporter {"d4 e5", "h4 i5"}, 10, {}
    helpers.assertFalse texte, "l'export refuse aussi un coup illégal"

    trouve = tostring err
    trouve = trouve\match "illégal"
    helpers.assertTrue err and trouve, "message d'export lisible (#{err})"

push helpers.runTest "20 parties aléatoires : aller-retour PDN sur les deux tailles", ->
  for taille in *{8, 10}
    prises = 0
    for i = 1, 20
      graine = 30000 + 100 * taille + i
      bruts = partie_aleatoire taille, 40, graine
      helpers.assertTrue #bruts >= 30, "partie jouée (#{taille}, #{#bruts} coups)"
      entetes = {Event: "aléatoire", White: "Humain", Black: "Machine", Result: "*"}
      texte, err = Pdn.exporter bruts, taille, entetes
      helpers.assertFalse err, "export sans erreur (#{taille}, #{i})"
      for mot in texte\gmatch "%S+"
        prises += 1 if mot\match "%d+x"
      r, err = Pdn.importer texte, taille
      helpers.assertFalse err, "import sans erreur (#{taille}, #{i}) : #{err}"
      helpers.assertEqual concat(r.coups, "|"), concat(bruts, "|"), "aller-retour identique (#{taille}, #{i})"
    helpers.assertTrue prises > 0, "des prises exportées et réimportées (#{taille})"

push helpers.runTest "def : formats_echange et conversion PDN des deux variantes", ->
  variantes = {
    {10, "dames", COUPS_OUVERTURE, MOUVEMENTS_OUVERTURE}
    {8, "checkers", COUPS_CHECKERS, MOUVEMENTS_CHECKERS}
  }
  for v = 1, #variantes
    {taille, cle, coups, mouvements} = variantes[v]
    d = CheckersModule.def_dames taille
    fmts = d.formats_echange!
    helpers.assertEqual #fmts, 1, "un seul format d'échange (#{taille})"
    helpers.assertEqual fmts[1].id, "pdn", "identifiant pdn (#{taille})"
    helpers.assertEqual fmts[1].extension, "pdn", "extension pdn (#{taille})"
    helpers.assertTrue fmts[1].libelle, "un libellé (#{taille})"
    d.nouvelle_partie_humaine!
    helpers.assertTrue d.rejouer(coups), "partie rejouée (#{taille})"
    avant = d.exporter!
    partie = {
      jeu: cle
      date: "2026.10.13"
      blancs: "Humain"
      noirs: "Machine"
      resultat: "*"
      coups: d.coups!
    }
    texte, err = d.convertir_export "pdn", partie
    helpers.assertFalse err, "pas d'erreur à l'export du def (#{taille})"
    helpers.assertTrue texte\match("^%[Event"), "texte PDN (#{taille})"
    attendu = if taille == 10 then '%[GameType "20"%]' else '%[GameType "21"%]'
    helpers.assertTrue texte\match(attendu), "bon GameType (#{taille})"
    mvt = mouvements_de texte
    sans_num = [c for c in *mvt when not c\match "^%d+%.$"]
    helpers.assertEqual concat(sans_num, " "), concat(mouvements, " "), "mouvements exportés (#{taille})"
    helpers.assertEqual d.exporter!, avant, "l'export n'a pas touché la partie en cours (#{taille})"
    importee, err = d.convertir_import "pdn", texte
    helpers.assertFalse err, "pas d'erreur à l'import du def (#{taille})"
    helpers.assertEqual concat(importee.coups, "|"), concat(coups, "|"), "mêmes coups (#{taille})"
    helpers.assertEqual importee.jeu, cle, "jeu de la partie importée (#{taille})"
    helpers.assertEqual d.exporter!, avant, "l'import n'a pas touché la partie en cours (#{taille})"
    helpers.assertEqual concat(d.coups!, "|"), concat(coups, "|"), "journal intact (#{taille})"
    texte, err = d.convertir_export "pgn", {}
    helpers.assertFalse texte, "un format inconnu est refusé (#{taille})"
    helpers.assertTrue err, "avec un message (#{taille})"

os.exit 1 if not helpers.report results
print "All tests passed"
-- test/test_chess960.moon
-- Chess960 : generation des 960 positions, puis ROQUE 960.
--
-- Le roque 960 est exerce sur des dispositions de depart publiees
-- (`disposer_960 chaine`), pas sur des parties : les cases qui doivent etre
-- degagees sont videes par `vider` (aucun coup n'est simule), puis le roque
-- est joue comme l'interface le joue (`toucher` sur le roi, puis sur la
-- tour visee ou sur la case finale du roi).
--
-- Regles verifiees :
--   * le roi finit en g (cote h) ou en c (cote a), la tour en f ou en d,
--     chacun restant sur place s'il y est deja ;
--   * tout le parcours du roi ET de la tour doit etre libre (hormis eux) ;
--   * le roi ne doit ni etre en echec, ni traverser une case attaquee, ni
--     arriver en echec ;
--   * les droits, mémorises par COLONNE D'ORIGINE de la tour, sont perdus
--     quand le roi bouge, quand la tour quitte sa rangee, ou quand la tour
--     est prise sur sa case d'origine ;
--   * la partie classique reste inchangee (`commencer!` desarme le 960).
helpers = require "test.helpers"
jeu = require "bg_echecs"
CoupsUci = require "coups_uci"

results = {}
push = (v) -> results[#results + 1] = v

seen = {}
for n=0,959
  p = jeu\generer_position_960 n
  helpers.assertTrue #p == 8, "longueur #{n}"
  seen[p] = true
c = 0
for k, v in pairs seen
  c += 1
helpers.assertEqual c, 960, "positions distinctes"

helpers.assertEqual jeu\generer_position_960(518), "RNBQKBNR", "n=518 classique"

print "chess960 OK"

-- Case notee (« b1 ») -> lettre de la piece qui l'occupe, ou « . » si vide.
en = (notation) ->
  fichier = notation\sub(1, 1)\byte! % 32
  rangee = tonumber notation\sub(2, 2)
  p = jeu.plateau[9 - rangee] and jeu.plateau[9 - rangee][fichier]
  (p and p._let) or "."

-- Case notee -> {x, y} du repere interne (rangee 1 = y 8).
pos = (notation) ->
  {notation\sub(1, 1)\byte! % 32, 9 - tonumber notation\sub(2, 2)}

-- Vide une case de la disposition : les cas ci-dessous partent d'une
-- disposition publiee et degagent la rangee ; aucun coup n'est simule.
vider = (notation) ->
  {x, y} = pos notation
  jeu.plateau[y][x] = false

-- Deplace une piece noire (lue sur sa rangee de depart) vers une case
-- donnee : sert a faire attaquer une case du parcours du roi ou de la tour.
deplacer_noire = (depart, arrivee) ->
  {x1, y1} = pos depart
  p = jeu.plateau[y1][x1]
  error "pas de piece noire en #{depart}" unless p and p.couleur == 2
  jeu.plateau[y1][x1] = false
  {x2, y2} = pos arrivee
  jeu.plateau[y2][x2] = false
  p.position = pos arrivee
  jeu.plateau[y2][x2] = p
  p

-- Nombre de droits de roque encore ouverts pour un camp (1 = blancs).
nb_droits = (couleur=1) ->
  n = 0
  for _ in pairs jeu\droits_960 couleur
    n += 1
  n

-- Joue un coup comme l'interface : selection de la piece, puis arrivee.
jouer = (depart, arrivee) ->
  jeu\toucher pos depart
  jeu\toucher pos arrivee

push helpers.runTest "roque 960 cote a : roi en b1 -> c1, tour a1 -> d1", ->
  jeu\disposer_960 "RKBBNNQR"
  helpers.assertEqual en("b1"), "R", "roi en b1"
  helpers.assertEqual en("a1"), "T", "tour en a1"
  helpers.assertEqual nb_droits(1), 2, "deux droits blancs au depart"
  vider "c1"
  vider "d1"
  jouer "b1", "a1"
  helpers.assertEqual en("c1"), "R", "roi final en c1"
  helpers.assertEqual en("d1"), "T", "tour finale en d1"
  helpers.assertEqual en("b1"), ".", "b1 libere"
  helpers.assertEqual en("a1"), ".", "a1 libere"
  helpers.assertEqual nb_droits(1), 0, "les deux droits blancs sont consommes"

push helpers.runTest "roque 960 cote h : roi deja en g1, seule la tour bouge", ->
  jeu\disposer_960 "RNBBNQKR"
  helpers.assertEqual en("g1"), "R", "roi deja en g1"
  helpers.assertEqual en("h1"), "T", "tour en h1"
  vider "f1"
  jouer "g1", "h1"
  helpers.assertEqual en("g1"), "R", "le roi reste en g1"
  helpers.assertEqual en("f1"), "T", "la tour va en f1"
  helpers.assertEqual en("h1"), ".", "h1 libere"

push helpers.runTest "roque 960 : tour adjacente au roi (d1/e1 -> g1/f1)", ->
  jeu\disposer_960 "RNBKRNQB"
  helpers.assertEqual en("d1"), "R", "roi en d1"
  helpers.assertEqual en("e1"), "T", "tour adjacente en e1"
  vider "f1"
  vider "g1"
  jouer "d1", "e1"
  helpers.assertEqual en("g1"), "R", "roi final en g1"
  helpers.assertEqual en("f1"), "T", "tour finale en f1"
  helpers.assertEqual en("d1"), ".", "d1 libere"
  helpers.assertEqual en("e1"), ".", "e1 libere"

push helpers.runTest "roque 960 refuse : case traversee par le roi attaquee", ->
  jeu\disposer_960 "RKBBNNQR"
  vider "c1"
  vider "d1"
  -- Une tour noire sur la colonne c : c1, case traversee par le roi, est
  -- attaquee (colonnes c2 et c7 degagees pour l'atteindre).
  vider "c2"
  vider "c7"
  tour_noire = jeu.plateau[1][8]
  vider "h8"
  tour_noire.position = pos "c8"
  jeu.plateau[1][3] = tour_noire
  helpers.assertTrue jeu\case_menacee(pos("c1")), "c1 est bien attaquee"
  jouer "b1", "a1"
  helpers.assertEqual en("b1"), "R", "le roi reste en b1"
  helpers.assertEqual en("a1"), "T", "la tour reste en a1"
  helpers.assertEqual nb_droits(1), 2, "un refus ne consomme aucun droit"

push helpers.runTest "roque 960 refuse : droits perdus apres un coup de tour", ->
  jeu\disposer_960 "RKBBNNQR"
  vider "a2"
  vider "a3"
  jouer "a1", "a3"
  helpers.assertEqual en("a3"), "T", "la tour a quitte a1"
  helpers.assertEqual nb_droits(1), 1, "seul le droit de la tour h1 subsiste"
  -- Le roi revient en b1 et tente le grand roque : la tour a1 n'a plus de
  -- droit, donc le coup est refuse.
  vider "c1"
  vider "d1"
  jouer "b1", "a1"
  helpers.assertEqual en("b1"), "R", "le roi reste en b1"
  helpers.assertEqual en("c1"), ".", "le roi n'a pas atteint c1"

push helpers.runTest "roque 960 refuse : droits perdus apres un coup de roi", ->
  jeu\disposer_960 "RKBBNNQR"
  vider "b2"
  jouer "b1", "b2"
  helpers.assertEqual en("b2"), "R", "le roi a joue en b2"
  jouer "a7", "a6"
  jouer "b2", "b1"
  helpers.assertEqual en("b1"), "R", "le roi est revenu en b1"
  helpers.assertEqual nb_droits(1), 0, "un coup de roi perd les deux droits"
  vider "c1"
  vider "d1"
  jouer "b1", "a1"
  helpers.assertEqual en("b1"), "R", "le roque est refuse"
  helpers.assertEqual en("a1"), "T", "la tour reste en a1"

push helpers.runTest "roque 960 : droit perdu quand la tour est prise sur sa case", ->
  jeu\disposer_960 "RKBBNNQR"
  tour_noire = jeu.plateau[1][8]
  vider "h8"
  tour_noire.position = pos "h2"
  vider "h2"
  jeu.plateau[7][8] = tour_noire
  jouer "a2", "a3"
  jouer "h2", "h1"
  helpers.assertEqual en("h1"), "T", "la tour blanche h1 est prise"
  helpers.assertEqual en("a1"), "T", "la tour a1 est intacte"
  helpers.assertEqual nb_droits(1), 1, "le droit de la tour h1 est perdu"

push helpers.runTest "roque 960 refuse : roi en echec (roi toujours en b1)", ->
  jeu\disposer_960 "RKBBNNQR"
  vider "c1"
  vider "d1"
  vider "b2"
  vider "b3"
  deplacer_noire "h8", "b4"
  helpers.assertTrue jeu\case_menacee(pos("b1")), "b1 (roi blanc) est attaquee"
  jouer "b1", "a1"
  helpers.assertEqual en("b1"), "R", "le roi reste en b1"
  helpers.assertEqual en("a1"), "T", "la tour reste en a1"
  helpers.assertEqual en("c1"), ".", "le roi n'a pas atteint c1"
  helpers.assertEqual nb_droits(1), 2, "aucun droit consomme"

push helpers.runTest "roque 960 refuse : case d'arrivee de la tour occupee", ->
  jeu\disposer_960 "RKBBNNQR"
  -- c1 (parcours du roi) est libre, mais d1 (arrivee de la tour) reste
  -- occupee par le fou : le parcours de la TOUR est obstrue.
  vider "c1"
  helpers.assertEqual en("d1"), "F", "d1 occupee par le fou"
  jouer "b1", "a1"
  helpers.assertEqual en("b1"), "R", "le roi reste en b1"
  helpers.assertEqual en("a1"), "T", "la tour reste en a1"
  helpers.assertEqual en("d1"), "F", "le fou n'a pas bouge"

push helpers.runTest "roque 960 : echange roi f1 / tour g1 (croisement)", ->
  jeu\disposer_960 "NNBBQKRR"
  helpers.assertEqual en("f1"), "R", "roi en f1"
  helpers.assertEqual en("g1"), "T", "tour adjacente en g1"
  jouer "f1", "g1"
  helpers.assertEqual en("g1"), "R", "roi final en g1"
  helpers.assertEqual en("f1"), "T", "tour finale en f1"
  helpers.assertEqual nb_droits(1), 0, "les droits sont consommes"

push helpers.runTest "roque 960 accepte : la tour traverse une case attaquee", ->
  -- Seules les cases du ROI doivent etre hors d'attaque : ici le roi est
  -- deja en g1 et ne bouge pas ; la tour va de h1 en f1, case f1 attaquee
  -- par la tour noire f8. Le roque reste legal.
  jeu\disposer_960 "RNBBNQKR"
  vider "f1"
  vider "f2"
  vider "f7"
  deplacer_noire "h8", "f8"
  helpers.assertTrue jeu\case_menacee(pos("f1")), "f1 est attaquee"
  helpers.assertFalse jeu\case_menacee(pos("g1")), "g1 (case du roi) est libre"
  jouer "g1", "h1"
  helpers.assertEqual en("g1"), "R", "le roi reste en g1"
  helpers.assertEqual en("f1"), "T", "la tour va en f1"
  helpers.assertEqual en("h1"), ".", "h1 libere"

push helpers.runTest "classique inchangee : commencer() desarme le 960", ->
  jeu\commencer!
  helpers.assertFalse jeu.chess960, "commencer() rend une partie classique"
  helpers.assertEqual jeu.droits_roque, nil, "aucun droit 960"
  helpers.assertEqual en("e1"), "R", "roi classique en e1"
  -- 1.e4 e5 2.Fc4 Cc6 3.Cf3 Cf6 4.0-0 : le petit roque classique.
  for uci in *{"e2e4", "e7e5", "f1c4", "b8c6", "g1f3", "g8f6"}
    ok, err = CoupsUci.appliquer jeu, uci
    helpers.assertTrue ok, "coup #{uci} joue (#{err})"
  ok, err = CoupsUci.appliquer jeu, "e1g1"
  helpers.assertTrue ok, "petit roque classique accepte (#{err})"
  helpers.assertEqual en("g1"), "R", "roi classique en g1"
  helpers.assertEqual en("f1"), "T", "tour classique en f1"
  helpers.assertEqual en("e1"), ".", "e1 libere"
  helpers.assertEqual en("h1"), ".", "h1 libere"

os.exit 1 if not helpers.report results
print "All tests passed"

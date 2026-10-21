-- test/test_chess960.moon
-- Chess960 : generation des 960 positions, ROQUE 960, puis FORMATS (FEN et
-- PGN en Shredder-FEN / X-FEN, reprise d'une sauvegarde).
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
Fen = require "bg_fen"
Pgn = require "bg_pgn"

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

-- --------------------------------------------------------------------------
-- FEN : format classique inchange, Chess960 en Shredder-FEN, X-FEN en lecture
-- --------------------------------------------------------------------------

-- Moteur de travail isole (meme fabrique que `bg_pgn`) : la partie du
-- singleton `jeu` n'est jamais touchee par un chargement de FEN.
moteur = -> Pgn.nouveau_moteur!

-- Colonnes (triees) des tours ayant encore leur droit de roque 960.
colonnes_droits = (m, couleur) ->
  cols = {}
  for col in pairs (m.droits_roque and m.droits_roque[couleur] or {})
    cols[#cols + 1] = col
  table.sort cols
  table.concat cols, ","

push helpers.runTest "FEN 960 : FEN de depart Shredder pour le moteur UCI", ->
  helpers.assertEqual Fen.exporter_depart_960("BBQNNRKR"),
    "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1",
    "position de depart en Shredder-FEN"
  helpers.assertEqual Fen.exporter_depart_960("RNBQKBNR"),
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w HAha - 0 1",
    "une partie 960 a la disposition classique s'ecrit en 960"
  helpers.assertEqual Fen.exporter_depart_960("pas960!!"), nil,
    "chaine invalide : nil"

push helpers.runTest "FEN : disposer_960 retient la chaine de depart", ->
  m = moteur!
  m\commencer "BBQNNRKR"
  helpers.assertEqual m.chaine_960, "BBQNNRKR", "chaine portee par le jeu"
  helpers.assertEqual Fen.exporter_depart_960(m.chaine_960),
    "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1"
  m\commencer!
  helpers.assertEqual m.chaine_960, nil, "partie classique : aucune chaine 960"

push helpers.runTest "FEN : position de depart classique inchangee (KQkq)", ->
  m = moteur!
  m\commencer!
  helpers.assertEqual Fen.exporter(m),
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
    "FEN de la position initiale"
  -- Apres un coup de tour, le droit correspondant disparait de la FEN.
  for uci in *{"g1f3", "g8f6", "h1g1", "f6g8"}
    ok, err = Pgn.appliquer m, uci
    helpers.assertTrue ok, "coup #{uci} joue (#{err})"
  helpers.assertEqual Fen.champ_droits(m), "Qkq", "droit K perdu apres Rh1-g1"

push helpers.runTest "FEN 960 : droits ecrits en Shredder-FEN (colonnes des tours)", ->
  -- « BBQNNRKR » : tours en f et h ; Blancs « HF », Noirs « hf ».
  m = moteur!
  m\commencer "BBQNNRKR"
  helpers.assertEqual Fen.exporter(m),
    "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1",
    "FEN 960 en Shredder-FEN"
  -- Les quatre droits, et eux seuls, sont armes.
  helpers.assertEqual colonnes_droits(m, 1), "6,8", "tours blanches f et h"
  helpers.assertEqual colonnes_droits(m, 2), "6,8", "tours noires f et h"

push helpers.runTest "FEN 960 : aller-retour position, trait, droits et journal", ->
  m = moteur!
  -- Partie 960 dont la disposition est la classique : ses droits s'ecrivent
  -- donc en Shredder-FEN (« HAha »), pas « KQkq ».
  m\commencer "RNBQKBNR"
  -- Quelques coups qui ne touchent pas aux droits de roque.
  for uci in *{"g1f3", "g8f6", "b1c3", "b8c6"}
    ok, err = Pgn.appliquer m, uci
    helpers.assertTrue ok, "coup #{uci} joue (#{err})"
  texte = Fen.exporter m
  helpers.assertEqual texte,
    "r1bqkb1r/pppppppp/2n2n2/8/8/2N2N2/PPPPPPPP/R1BQKB1R w HAha - 0 1",
    "position apres quatre coups de cavalier, droits 960 intacts"
  r = moteur!
  ok, err = Fen.charger r, texte
  helpers.assertTrue ok, "chargement : #{err}"
  helpers.assertTrue r.chess960, "droits en lettres de colonnes -> 960"
  helpers.assertEqual r.chaine_960, nil,
    "rangee de fond abimee : la chaine n'est plus lisible dans le FEN"
  helpers.assertEqual r\afficher!, m\afficher!, "meme plateau apres aller-retour"
  helpers.assertEqual Fen.exporter(r), texte, "FEN identique apres aller-retour"
  helpers.assertEqual colonnes_droits(r, 1), "1,8", "droits blancs relus"
  -- La chaine de depart se transmet a part (elle fait partie de l'etat
  -- sauvegarde) : la position redevient completement decrite.
  r2 = moteur!
  ok, err = Fen.charger r2, texte, {chess960: true, chaine: "RNBQKBNR"}
  helpers.assertTrue ok, "chargement avec chaine : #{err}"
  helpers.assertEqual r2.chaine_960, "RNBQKBNR", "chaine de depart relue"

push helpers.runTest "FEN 960 : droits partiels preserves a l'aller-retour", ->
  m = moteur!
  m\commencer "BBQNNRKR"
  -- Seul le droit de la tour f subsiste pour les Blancs (tour h devenue
  -- inamovible, par exemple apres un coup de roi et un retour) : la FEN ne
  -- doit porter que « F » pour eux.
  m.droits_roque[1][8] = nil
  texte = Fen.exporter m
  helpers.assertEqual texte,
    "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w Fhf - 0 1",
    "droits partiels ecrits tels quels"
  r = moteur!
  ok, err = Fen.charger r, texte
  helpers.assertTrue ok, "chargement : #{err}"
  helpers.assertEqual colonnes_droits(r, 1), "6", "un seul droit blanc relu"
  helpers.assertEqual colonnes_droits(r, 2), "6,8", "les deux droits noirs relus"
  helpers.assertEqual Fen.exporter(r), texte, "FEN identique apres aller-retour"

push helpers.runTest "FEN : X-FEN « KQkq » lu comme la tour la plus exterieure", ->
  -- Disposition ou le roi n'est pas en e : X-FEN designe, du cote h comme du
  -- cote a, la tour la plus eloignee du roi.
  texte = "rkrbbnnq/pppppppp/8/8/8/8/PPPPPPPP/RKRBBNNQ w KQkq - 0 1"
  r = moteur!
  ok, err = Fen.charger r, texte
  helpers.assertTrue ok, "chargement X-FEN : #{err}"
  helpers.assertTrue r.chess960, "rangee de fond non classique -> 960"
  helpers.assertEqual colonnes_droits(r, 1), "1,3", "tours a et c (les deux seules)"
  helpers.assertEqual colonnes_droits(r, 2), "1,3", "idem pour les Noirs"
  helpers.assertEqual r.chaine_960, "RKRBBNNQ", "chaine relue"
  -- Reecriture en Shredder-FEN (cote h d'abord).
  helpers.assertEqual Fen.exporter(r),
    "rkrbbnnq/pppppppp/8/8/8/8/PPPPPPPP/RKRBBNNQ w CAca - 0 1",
    "reecriture en Shredder-FEN"
  -- Un droit orphelin (aucune tour sur la colonne) est ignore, pas fatal.
  ok, err = Fen.charger r, "rkrbbnnq/pppppppp/8/8/8/8/PPPPPPPP/RKRBBNNQ w Hh - 0 1"
  helpers.assertTrue ok, "droit sans tour ignore : #{err}"
  helpers.assertEqual colonnes_droits(r, 1), "", "aucun droit blanc"

push helpers.runTest "FEN : prise en passant ecrite et relue", ->
  m = moteur!
  m\commencer!
  ok, err = Pgn.appliquer m, "e2e4"
  helpers.assertTrue ok, "e2e4 joue (#{err})"
  helpers.assertEqual Fen.exporter(m),
    "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1",
    "case de prise en passant e3"
  r = moteur!
  ok, err = Fen.charger r, Fen.exporter(m)
  helpers.assertTrue ok, "chargement : #{err}"
  helpers.assertTrue r.prise_en_passant, "prise en passant armee"
  helpers.assertEqual tostring(r.prise_en_passant.position), "e4", "pion vulnerable en e4"
  -- La FEN relue est classique (« KQkq ») : elle se reecrit a l'identique.
  helpers.assertFalse r.chess960, "position classique relue"
  helpers.assertEqual Fen.exporter(r), Fen.exporter(m), "FEN identique apres aller-retour"

push helpers.runTest "FEN : une position classique chargee reste classique", ->
  r = moteur!
  ok, err = Fen.charger r, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
  helpers.assertTrue ok, "chargement : #{err}"
  -- « RNBQKBNR » est une chaine 960 valide, mais ecrite « KQkq » elle est
  -- classique : les deux modes y jouent le roque de la meme facon, et une
  -- partie 960 a cette disposition s'ecrirait « HAha ».
  helpers.assertFalse r.chess960, "disposition classique ecrite KQkq -> classique"
  helpers.assertEqual r.droits_roque, nil, "aucun droit 960"
  helpers.assertEqual Fen.exporter(r),
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
    "reecriture classique inchangee"
  -- Une position sans rangee de fond 960 (ici un fou blanc en moins) reste
  -- classique elle aussi.
  ok, err = Fen.charger r, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNB1KBNR w KQkq - 0 1"
  helpers.assertTrue ok, "chargement : #{err}"
  helpers.assertFalse r.chess960, "position non 960 -> partie classique"
  helpers.assertEqual r.droits_roque, nil, "aucun droit 960"
  helpers.assertEqual Fen.exporter(r),
    "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNB1KBNR w KQkq - 0 1",
    "reecriture classique inchangee"

-- --------------------------------------------------------------------------
-- PGN : en-tetes Variant/SetUp/FEN et roques du Chess960
-- --------------------------------------------------------------------------

-- Disposition « BBQNNRKR » : le roi est en g1 et la tour du cote h en h1. Le
-- petit roque n'y deplace donc QUE la tour (g1 -> f1 apres que la tour f1 a
-- libere la case), geometrie impossible en partie classique.
COUPS_960 = {"e1d3", "d8c6", "f1e1", "e8d6", "g1h1"}

rejouer_sur = (m, coups) ->
  for uci in *coups
    ok, err = Pgn.appliquer m, uci
    helpers.assertTrue ok, "coup #{uci} joue (#{err})"

push helpers.runTest "PGN 960 : en-tetes Variant/SetUp/FEN et roque O-O", ->
  texte, err = Pgn.exporter COUPS_960, {Result: "*"}, {chaine: "BBQNNRKR"}
  helpers.assertTrue texte, "export : #{err}"
  for ligne in *{
    "[Variant \"Chess960\"]"
    "[SetUp \"1\"]"
    "[FEN \"bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1\"]"
  }
    helpers.assertTrue texte\find(ligne, 1, true), "en-tete #{ligne}"
  helpers.assertTrue texte\find("3. O-O", 1, true), "roque note O-O (#{texte})"
  helpers.assertFalse texte\find("xh1", 1, true),
    "le roi qui rejoint sa tour n'est pas une prise"

push helpers.runTest "PGN 960 : relecture d'une partie venue de son en-tete FEN", ->
  texte, err = Pgn.exporter COUPS_960, {Result: "*"}, {chaine: "BBQNNRKR"}
  helpers.assertTrue texte, "export : #{err}"
  r, err = Pgn.importer texte
  helpers.assertTrue r, "import : #{err}"
  helpers.assertEqual table.concat(r.coups, " "), table.concat(COUPS_960, " "),
    "les memes coups sont relus"
  helpers.assertTrue r.chess960, "partie relue en 960"
  helpers.assertEqual r.chaine_960, "BBQNNRKR", "chaine de depart relue"
  helpers.assertEqual r.entetes.Variant, "Chess960", "en-tete Variant relu"
  helpers.assertEqual r.entetes.SetUp, "1", "en-tete SetUp relu"
  -- La partie relue redonne la position finale de l'originale.
  m = moteur!
  m\commencer "BBQNNRKR"
  rejouer_sur m, COUPS_960
  r2 = moteur!
  ok, err = Fen.charger r2, r.fen_depart, {chess960: true}
  helpers.assertTrue ok, "FEN de depart relue (#{err})"
  rejouer_sur r2, r.coups
  helpers.assertEqual r2\afficher!, m\afficher!, "meme position finale"
  helpers.assertEqual colonnes_droits(r2, 1), "", "droits blancs consommes par le roque"

push helpers.runTest "PGN 960 : roque d'une colonne et grand roque (FEN de depart)", ->
  -- Roi f1, tour h1 : le petit roque amene le roi en g1 (une seule colonne).
  texte, err = Pgn.exporter {"f1g1"}, {Result: "*"},
    {fen: "r5kr/pppppppp/8/8/8/8/PPPPPPPP/5K1R w Hh - 0 1"}
  helpers.assertTrue texte, "export : #{err}"
  helpers.assertTrue texte\find("[FEN \"r5kr/pppppppp/8/8/8/8/PPPPPPPP/5K1R w Hh - 0 1\"]", 1, true),
    "FEN de depart recopiee"
  helpers.assertTrue texte\find("1. O-O", 1, true), "petit roque note O-O (#{texte})"
  r, err = Pgn.importer texte
  helpers.assertTrue r, "import : #{err}"
  helpers.assertEqual table.concat(r.coups, " "), "f1g1", "coup de roque relu"
  -- Roi c1, tour b1 : le grand roque ne deplace que la tour (b1 -> d1).
  texte, err = Pgn.exporter {"c1b1"}, {Result: "*"},
    {fen: "r6k/pppppppp/8/8/8/8/PPPPPPPP/1RK5 w B - 0 1"}
  helpers.assertTrue texte, "export : #{err}"
  helpers.assertTrue texte\find("1. O-O-O", 1, true), "grand roque note O-O-O (#{texte})"
  r, err = Pgn.importer texte
  helpers.assertTrue r, "import : #{err}"
  helpers.assertEqual table.concat(r.coups, " "), "c1b1", "grand roque relu"

os.exit 1 if not helpers.report results
print "All tests passed"

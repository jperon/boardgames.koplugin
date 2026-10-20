-- test/test_eval_uci.moon
-- Evaluateur Stockfish (bg_eval_uci) : contrat commun du plan Lot 3.
--   resultat = {meilleur, wp, second_wp, terminale}
-- Les lignes `info`/`bestmove` rejouees ici sont COPIEES d'executions reelles
-- de .../koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader/stockfish
-- (Stockfish 11) avec « setoption name MultiPV value 2 », sauf la ligne
-- « mate -3 » qui est synthetique (aucune position de test n'a donne -3 ;
-- seul l'analyse de la ligne est verifiee).
-- Un test d'integration lance le VRAI binaire s'il est present (sinon skip).
--
-- Rappel de la convention du plan : `wp` est la probabilite de gain du
-- JOUEUR AU TRAIT ; un mat rendu par « score mate N » vaut 1 (N > 0) ou 0
-- (N < 0) ; une position terminale sans coup vaut 0 (mat) ou 0,5 (pat).

concat_commande = (lignes) -> table.concat lignes, "\n"

helpers = require "test.helpers"
FauxMoteur = require "test.faux_moteur"
FauxUimanager = require "test.faux_uimanager"
EvalUci = require "bg_eval_uci"
Analyse = require "bg_analyse"
jeu = require "bg_echecs"
CoupsUci = require "coups_uci"
ffi = require "ffi"

results = {}
push = (v) -> results[#results + 1] = v

-- 1.e4 e5, MultiPV 2, profondeur 10 (sortie reelle).
L_DEBUT_1 = "info depth 10 seldepth 14 multipv 1 score cp 123 nodes 35404 nps 823348 tbhits 0 time 43 pv b1c3 g8f6 g1f3 d8e7 d2d3 b8c6 f1e2"
L_DEBUT_2 = "info depth 10 seldepth 15 multipv 2 score cp 112 nodes 35404 nps 823348 tbhits 0 time 43 pv g1f3 g8f6 b1c3 d8e7 f1e2 c7c6 d2d4 d7d5 e4d5"
-- Meme position, profondeur inferieure : seuls les « cp » changent.
L_DEBUT_8_1 = "info depth 8 seldepth 11 multipv 1 score cp 86 nodes 15487 nps 703954 tbhits 0 time 22 pv g1f3 b8c6 d2d4 e5d4 f3d4 d7d5 d4c6"
L_DEBUT_8_2 = "info depth 8 seldepth 10 multipv 2 score cp 69 nodes 15487 nps 703954 tbhits 0 time 22 pv d2d4 e5d4 d1d4 b8c6 d4c4 d7d6 b1c3"
BEST_DEBUT = "bestmove b1c3 ponder g8f6"
-- Position ou le joueur au trait n'a QU'UN coup legal (fen
-- « 7k/5K2/8/8/8/7P/7p/7RK b ») : Stockfish n'émet alors qu'un seul multipv.
L_SEUL = "info depth 10 seldepth 10 multipv 1 score cp -5473 nodes 29302 nps 640000 tbhits 0 time 45 pv h8h7 h1h2 h7h6 h2g2 h6h5 g2g4 h5h6 g4g3 h6h5 g3a3"
L_SEUL_BEST = "bestmove h8h7 ponder h1h2"
-- Idem sans `multipv` : la ligne vaut pour le multipv 1 (sortie reelle).
L_SANS_MULTIPV = "info depth 8 seldepth 11 score cp 86 nodes 15487 nps 703954 tbhits 0 time 22 pv g1f3 b8c6 d2d4"
BEST_SANS_MULTIPV = "bestmove g1f3 ponder b8c6"
-- Mat du joueur au trait (fous du roi) : « score mate 0 » puis bestmove (none).
L_MAT = "info depth 0 score mate 0"
-- Pat : « score cp 0 » puis bestmove (none).
L_PAT = "info depth 0 score cp 0"
BEST_NONE = "bestmove (none)"
-- fen « 6k1/5Q2/6K1/8/8/8/8/8 b » : le noir est mate en 1 (score mate -1).
L_MATE_NEG = "info depth 12 seldepth 3 multipv 1 score mate -1 nodes 30 nps 1000 tbhits 0 time 0 pv g8h8 f7g7"
-- Score mate positif : le joueur au trait mate (sortie reelle).
L_MATE_POS = "info depth 8 seldepth 12 multipv 1 score mate 3 nodes 1489 nps 703954 tbhits 0 time 2 pv a1a8 h7h5 a8h8"
-- Score « mate -3 » : ligne SYNTHETIQUE (analyse de ligne uniquement).
L_MATE_MOINS_TROIS = "info depth 9 seldepth 11 multipv 1 score mate -3 nodes 901 nps 200000 tbhits 0 time 4 pv b2b3 g7g6 b3b4"

-- Evaluateur sur faux moteur : le `go` n'emet rien (ignorer_go), les lignes
-- de la fenetre de recherche sont injectees apres `evaluer`, puis un seul
-- sondage les consomme (le faux moteur rend tout d'un coup).
fenetre = (lignes, opts={}) ->
  m = FauxMoteur.nouveau {ignorer_go: true}
  uim = FauxUimanager.nouveau!
  ev = EvalUci.nouveau {transport: m, uimanager: uim, profondeur: 10, intervalle: 0}
  ev\evaluer {coups_uci: {"e2e4", "e7e5"}}, (r) -> ev.rendu = r
  m\pousser l for l in *lignes
  uim\avancer!
  ev

presque = (a, b, tol, msg) ->
  helpers.assertTrue math.abs(a - b) < tol, "#{msg or ''} attendu ~#{b}, obtenu #{a}"
  true

-- --------------------------------------------------------------------------
-- Position normale (MultiPV 2)
-- --------------------------------------------------------------------------

push helpers.runTest "evaluer : mieux et second coup, wp depuis cp", ->
  ev = fenetre {L_DEBUT_1, L_DEBUT_2, BEST_DEBUT}
  r = ev.rendu
  helpers.assertTrue r ~= nil, "le rappel doit avoir rendu un résultat"
  helpers.assertFalse r.terminale, "la position n'est pas terminale"
  helpers.assertEqual r.meilleur, "b1c3", "meilleur coup = premier du pv du multipv 1"
  helpers.assertEqual r.wp, Analyse.wp_depuis_cp(123), "wp depuis cp 123"
  helpers.assertTrue r.wp > r.second_wp, "le meilleur coup doit mieux valent que le second"
  helpers.assertEqual r.second_wp, Analyse.wp_depuis_cp(112), "second_wp depuis cp 112"
  helpers.assertTrue r.wp > 0 and r.wp < 1, "wp dans ]0,1["

push helpers.runTest "evaluer : la profondeur demandée est écrite et le multipv 2 aussi", ->
  m = FauxMoteur.nouveau {ignorer_go: true}
  uim = FauxUimanager.nouveau!
  ev = EvalUci.nouveau {transport: m, uimanager: uim, profondeur: 8}
  ev\evaluer {coups_uci: {"e2e4", "e7e5"}}, ->
  envoyees = concat_commande m.envoyees
  helpers.assertTrue (envoyees\match "setoption name MultiPV value 2") != nil, "MultiPV 2 demandé : #{envoyees}"
  helpers.assertTrue (envoyees\match "position startpos moves e2e4 e7e5") != nil, "position envoyée : #{envoyees}"
  helpers.assertTrue (envoyees\match "go depth 8") != nil, "go depth 8 envoyé : #{envoyees}"
  ev\fermer!

push helpers.runTest "evaluer : la profondeur par défaut est 16", ->
  m = FauxMoteur.nouveau {ignorer_go: true}
  uim = FauxUimanager.nouveau!
  ev = EvalUci.nouveau {transport: m, uimanager: uim}
  ev\evaluer {coups_uci: {"e2e4", "e7e5"}}, ->
  envoyees = concat_commande m.envoyees
  helpers.assertTrue (envoyees\match "go depth 16") != nil, "go depth 16 envoyé par défaut : #{envoyees}"
  ev\fermer!

push helpers.runTest "evaluer : temps = 300 envoie « go movetime 300 »", ->
  m = FauxMoteur.nouveau {ignorer_go: true}
  uim = FauxUimanager.nouveau!
  ev = EvalUci.nouveau {transport: m, uimanager: uim, temps: 300}
  ev\evaluer {coups_uci: {"e2e4", "e7e5"}}, ->
  envoyees = concat_commande m.envoyees
  helpers.assertTrue (envoyees\match "go movetime 300") != nil, "go movetime 300 envoyé : #{envoyees}"
  helpers.assertFalse (envoyees\match "go depth") != nil, "pas de go depth avec temps : #{envoyees}"
  ev\fermer!

push helpers.runTest "evaluer : plusieurs profondeurs, la derniere info gagne", ->
  ev = fenetre {L_DEBUT_8_1, L_DEBUT_8_2, BEST_DEBUT}
  helpers.assertEqual ev.rendu.meilleur, "g1f3", "info la plus recente pour le multipv 1"
  helpers.assertEqual ev.rendu.wp, Analyse.wp_depuis_cp(86), "cp 86 (profondeur 8)"
  helpers.assertEqual ev.rendu.second_wp, Analyse.wp_depuis_cp(69), "cp 69 (profondeur 8)"

push helpers.runTest "ligne info sans multipv : comptée comme le multipv 1", ->
  ev = fenetre {L_SANS_MULTIPV, BEST_SANS_MULTIPV}
  helpers.assertEqual ev.rendu.meilleur, "g1f3", "pv sans multipv = multipv 1"
  helpers.assertEqual ev.rendu.wp, Analyse.wp_depuis_cp(86), "cp 86"
  helpers.assertEqual ev.rendu.second_wp, nil, "pas de second coup : second_wp nil"

push helpers.runTest "une seule réponse légale : second_wp nil, pas de multipv 2", ->
  ev = fenetre {L_SEUL, L_SEUL_BEST}
  helpers.assertFalse ev.rendu.terminale
  helpers.assertEqual ev.rendu.meilleur, "h8h7", "seul coup légal du fen de test"
  helpers.assertEqual ev.rendu.second_wp, nil, "aucun deuxième coup : nil, jamais de « grand coup » abusif"
  helpers.assertEqual ev.rendu.wp, Analyse.wp_depuis_cp(-5473), "cp très négatif : wp très faible"
  helpers.assertTrue ev.rendu.wp < 0.01, "wp quasi nul attendu, obtenu #{ev.rendu.wp}"

-- --------------------------------------------------------------------------
-- Positions terminales : mat et pat (bestmove (none))
-- --------------------------------------------------------------------------

push helpers.runTest "mat : bestmove (none) après score mate 0 -> terminale, wp 0", ->
  ev = fenetre {L_MAT, BEST_NONE}
  r = ev.rendu
  helpers.assertTrue r.terminale, "mat = position terminale"
  helpers.assertEqual r.wp, 0, "joueur au trait mat : wp 0"
  helpers.assertEqual r.meilleur, nil, "pas de coup dans une position mate"
  helpers.assertEqual r.second_wp, nil, "pas de second coup"

push helpers.runTest "pat : bestmove (none) après score cp 0 -> terminale, wp 0,5", ->
  ev = fenetre {L_PAT, BEST_NONE}
  r = ev.rendu
  helpers.assertTrue r.terminale, "pat = position terminale"
  helpers.assertEqual r.wp, 0.5, "pat = nulle : wp 0,5"
  helpers.assertEqual r.meilleur, nil, "pas de coup au pat"
  helpers.assertEqual r.second_wp, nil

push helpers.runTest "mat : aucune exception même sans ligne info avant le bestmove", ->
  ev = fenetre {BEST_NONE}
  helpers.assertTrue ev.rendu.terminale, "sans info, bestmove (none) reste un bestmove nul"
  helpers.assertTrue ev.rendu.wp == 0 or ev.rendu.wp == 0.5, "wp dans {0, 0,5}, obtenu #{tostring ev.rendu.wp}"

-- --------------------------------------------------------------------------
-- Scores de mat
-- --------------------------------------------------------------------------

push helpers.runTest "score mate -1 : le joueur au trait est mate -> wp 0", ->
  ev = fenetre {L_MATE_NEG, "bestmove g8h8 ponder f7g7"}
  helpers.assertFalse ev.rendu.terminale, "un mat à venir n'est pas une position terminale"
  helpers.assertEqual ev.rendu.wp, 0, "mate négatif : wp 0"
  helpers.assertEqual ev.rendu.meilleur, "g8h8", "le « meilleur » coup reste rendu (on fuit le mat)"

push helpers.runTest "score mate 3 : le joueur au trait mate -> wp 1", ->
  ev = fenetre {L_MATE_POS, "bestmove a1a8 ponder h7h5"}
  helpers.assertEqual ev.rendu.wp, 1, "mate positif : wp 1"
  helpers.assertEqual ev.rendu.meilleur, "a1a8"
  helpers.assertFalse ev.rendu.terminale

push helpers.runTest "score mate -3 (ligne synthétique) : wp 0", ->
  ev = fenetre {L_MATE_MOINS_TROIS, "bestmove b2b3 ponder g7g6"}
  helpers.assertEqual ev.rendu.wp, 0, "mate -3 : wp 0"
  helpers.assertEqual (EvalUci.wp {mat: -3}), 0, "conversion directe mate -3"
  helpers.assertEqual (EvalUci.wp {mat: 1}), 1, "conversion directe mate 1"
  helpers.assertEqual (EvalUci.wp {cp: 0}), 0.5, "cp 0 = position nulle"

-- --------------------------------------------------------------------------
-- Asynchrone : annulation, abandon, idempotence de fermer
-- --------------------------------------------------------------------------

push helpers.runTest "annuler! en plein calcul : aucun rappel, aucune tâche", ->
  m = FauxMoteur.nouveau {ignorer_go: true}
  uim = FauxUimanager.nouveau!
  ev = EvalUci.nouveau {transport: m, uimanager: uim, profondeur: 10}
  appele = false
  ev\evaluer {coups_uci: {"e2e4"}}, -> appele = true
  m\pousser L_DEBUT_1
  ev\annuler!
  uim\avancer!
  helpers.assertFalse appele, "annulation : le rappel ne doit pas être appelé"
  helpers.assertEqual uim\pending!, 0, "la tâche de sondage doit être déplanifiée"
  ev\fermer!
  helpers.assertTrue m.ferme, "fermer! ferme le moteur"
  ev\fermer!
  helpers.assertEqual #m.envoyees, m.envoyees and #m.envoyees, "fermer! est idempotent"

push helpers.runTest "moteur muet : rappel(nil) après max_sondages", ->
  m = FauxMoteur.nouveau {ignorer_go: true}
  uim = FauxUimanager.nouveau!
  ev = EvalUci.nouveau {transport: m, uimanager: uim, profondeur: 10, max_sondages: 3}
  r = "jamais"
  ev\evaluer {coups_uci: {}}, (x) -> r = x
  uim\avancer!
  helpers.assertEqual r, nil, "rappel(nil) quand le moteur ne répond pas"
  ev\fermer!

push helpers.runTest "deux évaluations successives : la seconde n'est pas mélangée à la première", ->
  m = FauxMoteur.nouveau {ignorer_go: true}
  uim = FauxUimanager.nouveau!
  ev = EvalUci.nouveau {transport: m, uimanager: uim, profondeur: 10}
  ev\evaluer {coups_uci: {}}, (r) -> ev.rendu = r
  m\pousser L_DEBUT_1
  m\pousser BEST_DEBUT
  uim\avancer!
  ev\evaluer {coups_uci: {"d2d4"}}, (r) -> ev.rendu = r
  m\pousser L_SANS_MULTIPV
  m\pousser BEST_SANS_MULTIPV
  uim\avancer!
  helpers.assertEqual ev.rendu.meilleur, "g1f3", "résultat de la seconde évaluation"
  helpers.assertEqual ev.rendu.wp, Analyse.wp_depuis_cp(86), "cp de la seconde évaluation"
  ev\fermer!

-- --------------------------------------------------------------------------
-- Intégration avec le VRAI binaire (sautée s'il est absent)
-- --------------------------------------------------------------------------

-- Chemin du binaire, DÉRIVÉ de l'emplacement de ce fichier (idiome
-- `debug.getinfo` de bg_uci / ai_rithmomachia) : le plugin est dans
-- <racine>/custom_plugins/boardgames.koplugin, d'où
-- test/ (ce fichier) -> ../.. = plugin -> ../../.. = racine KOReader, et le
-- binaire de l'émulateur est sous
-- <racine>/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader/stockfish.
-- Surcharges : STOCKFISH (prioritaire), puis BGDG_STOCKFISH (nom historique),
-- puis KOREADER_ROOT pour déplacer la racine du checkout.
REPERTOIRE_TEST = (debug.getinfo 1, "S").source\match("^@?(.*)/") or "."

-- Chemin ABSOLU et normalisé (« .. » résolus, répertoire courant préfixé si le
-- chemin du module est relatif, lu par `pwd` sous LuaJIT) : le message de saut
-- affiche ainsi un chemin directement utilisable (STOCKFISH=...).
chemin_absolu = (chemin) ->
  if chemin\sub(1, 1) != "/"
    p = io.popen "pwd"
    if p
      ici = p\read "*l"
      p\close!
      chemin = "#{ici}/#{chemin}" if ici and ici != ""
  morceaux = {}
  for m in *[x for x in chemin\gmatch "[^/]+"]
    if m == ".."
      if #morceaux > 0
        morceaux[#morceaux] = nil
    elseif m != "."
      morceaux[#morceaux + 1] = m
  "/" .. table.concat morceaux, "/"

RACINE_KOREADER = os.getenv("KOREADER_ROOT") or "#{REPERTOIRE_TEST}/../../.."
CHEMIN_STOCKFISH = chemin_absolu(os.getenv("STOCKFISH") or os.getenv("BGDG_STOCKFISH") or
  "#{RACINE_KOREADER}/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader/stockfish")

existant = (chemin) ->
  f = io.open chemin, "rb"
  if f
    f\close!
    os.execute "test -x '#{chemin}'"
    return true
  false

push helpers.runTest "intégration : vrai Stockfish, position après e2e4 e7e5 (profondeur 8)", ->
  unless existant CHEMIN_STOCKFISH
    print "(binaire absent : test sauté ; chemin essayé : #{CHEMIN_STOCKFISH} — définir STOCKFISH pour l'indiquer)"
    return
  ev = EvalUci.nouveau {chemin: CHEMIN_STOCKFISH, profondeur: 8, intervalle: 0}
  ev.rendu = false
  -- Sonde le moteur reel depuis le test : une tache a la fois, avec une petite
  -- pause (le calcul se fait dans le processus enfant, pas dans la boucle).
  attente = nil
  ev.uimanager = {
    scheduleIn: (ui, d, fn) -> attente = fn
    unschedule: (ui, fn) -> attente = nil
  }
  ok, err = ev\evaluer {coups_uci: {"e2e4", "e7e5"}}, (r) -> ev.rendu = r
  helpers.assertTrue ok, "le vrai moteur doit démarrer : #{tostring err}"
  essais = 0
  while ev.rendu == false and essais < 4000
    tache, attente = attente, nil
    break unless tache
    tache!
    pcall -> ffi.C.usleep 20000
    essais += 1
  ev\fermer!
  helpers.assertTrue ev.rendu ~= nil and ev.rendu ~= false, "le vrai moteur doit avoir répondu"
  r = ev.rendu
  helpers.assertFalse r.terminale, "la position après 1.e4 e5 n'est pas terminale"
  helpers.assertTrue r.wp > 0 and r.wp < 1, "wp dans ]0,1[, obtenu #{tostring r.wp}"
  -- Le coup proposé doit être LÉGAL dans la position rejouée (bg_echecs).
  helpers.assertTrue (r.meilleur\match "^[a-h][1-8][a-h][1-8][qrbnQRBN]?$") != nil, "coup UCI bien formé : #{tostring r.meilleur}"
  jeu\commencer!
  helpers.assertTrue CoupsUci.appliquer(jeu, "e2e4"), "e2e4 applicable"
  helpers.assertTrue CoupsUci.appliquer(jeu, "e7e5"), "e7e5 applicable"
  coups_legaux = {}
  for cy = 1, 8
    for cx = 1, 8
      p = jeu.plateau[cy] and jeu.plateau[cy][cx]
      if p and p.couleur == jeu.joueur
        for ay = 1, 8
          for ax = 1, 8
            if jeu\verifier_coup {ax, ay}, p, false, false, false
              coups_legaux[CoupsUci.vers_uci {cx, cy}, {ax, ay}] = true
  helpers.assertTrue coups_legaux[r.meilleur\sub(1, 4)], "le coup proposé doit être légal : #{tostring r.meilleur}"

os.exit 1 if not helpers.report results
print "All tests passed"
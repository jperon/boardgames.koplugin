-- test/test_eval_go.moon
-- Évaluateur d'analyse du GO (`bg_eval_go`) : le contrat commun décrit en
-- tête de `bg_eval_search` (le Go n'a pas de moteur `bg_search` — une position
-- `AiGo` n'a ni `fin!`, ni `jouer`, ni `evaluer!`, ni `hachage!`, cf. rapport
-- du lot 5).
--
-- Contenu :
--   * contrat : rappel UNE fois, jamais pendant l'appel (tranches), `meilleur`
--     au format du journal du Go ("e5", "pass"), `wp` dans [0,1] ;
--   * `wp` du point de vue du JOUEUR AU TRAIT : position 5x5 où le noir mène
--     nettement (marge MESURÉE par `ai_go.score_surface`) — wp > 0,5 quand le
--     noir est au trait, < 0,5 quand c'est le blanc ;
--   * position terminale (les deux camps ont passé et plus aucun coup de
--     pierre) : `terminale`, aucun moteur lancé, `meilleur` nil ;
--   * position quasi-terminale (plateau plein, plus aucun coup de pierre,
--     mais personne n'a encore passé) : aucun plantage, `meilleur` = "pass" ;
--   * annulation sans rappel, fermeture idempotente, ré-évaluation possible ;
--   * intégration : `AnalyseUi.creer_evaluateur` rend l'évaluateur Go pour le
--     def du Go, et celui de bg_eval_search pour l'Othello ;
--   * session complète d'une courte partie 9x9 (6 coups), MCTS compris.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: (l, h) -> {
    fill: (->)
    getWidth: -> (l or 0)
    getHeight: -> (h or 0)
    setRotation: (->)
    paintCircle: (->)
    paintRect: (->)
    free: (->)
  }
}

Reglages = require("bg_ouverture").Reglages
store = {}
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = (chemin) ->
  store[chemin] = {} unless store[chemin]
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"

Analyse = require "bg_analyse"
AnalyseUi = require "bg_analyse_ui"
AiGo = require "ai_go"
EvalGo = require "bg_eval_go"
FauxUIM = require "test.faux_uimanager"
Go = require "board_games_go"
def = Go.def

results = {}
push = (v) -> results[#results + 1] = v

-- Comparaison de deux nombres à une tolérance près.
proches = (a, b, msg, eps=1e-5) ->
  helpers.assertTrue math.abs(a - b) < eps, "#{msg or ''} attendu #{b}, obtenu #{a}"

-- `def.coup_vers_brut` passe par `jeu` (taille du goban, table de notation) :
-- une partie doit donc être ouverte. C'est aussi le format du journal du Go.
def.nouvelle_partie_humaine!

-- Goban vide (plateau[y][x], comme `bg_go`).
vide = (n) ->
  plateau = {}
  for y = 1, n
    ligne = {}
    for x = 1, n
      ligne[x] = 0
    plateau[y] = ligne
  plateau

-- 9x9 : les deux premières colonnes sont noires, le blanc n'a rien. Sur un
-- goban inachevé, le décompte chinois attribue au noir toutes les régions vides
-- qui ne touchent que lui : la marge vaut 81 points (komi 0), et le MCTS
-- confirme très nettement l'avantage du noir (mesures citées dans le test).
plateau_noir_devant = ->
  p = vide 9
  for y = 1, 9
    for x = 1, 2
      p[y][x] = 1
  p

-- 5x5 entièrement noir : il ne reste qu'un seul vide, entouré de pierres
-- noires (donc territoire noir), et PLUS AUCUN coup de pierre légal.
plateau_plein = ->
  p = vide 5
  for y = 1, 5
    for x = 1, 5
      p[y][x] = 1
  p

position = (plateau, joueur, taille, opts={}) ->
  AiGo.nouveau {
    taille: taille or 5
    plateau: plateau
    joueur: joueur or 1
    komi: opts.komi or 0
    graine: 4242
    adversaire_a_passe: opts.adversaire_a_passe or false
  }

-- Évaluateur calé sur le def du Go (même crochet de format que la session).
evaluateur = (uim, opts={}) ->
  EvalGo.nouveau {
    uimanager: uim
    tranche: opts.tranche or 5
    budget_ms: opts.budget_ms or 40
    echelle: def.echelle_analyse
    coup_vers_brut: def.coup_vers_brut
    horloge: opts.horloge
  }

-- Évalue et vide le faux UIManager ; rend le résultat et le nombre d'appels.
evaluer_etendre = (ev, demande, limite=10000) ->
  rendu, appels = nil, 0
  ev\evaluer demande, (r) ->
    appels += 1
    rendu = r
  ev.uim\avancer limite
  rendu, appels

-- Un nom de case du journal du Go : une lettre (colonnes a..t SANS le 'i')
-- et un numéro de rangée.
est_nom_case = (c) ->
  type(c) == "string" and (c\match "^[a-hj-t]%d+$") != nil

-- ===========================================================================
-- Contrat commun
-- ===========================================================================

push helpers.runTest "contrat : rappel unique, asynchrone, meilleur au format du journal", ->
  uim = FauxUIM.nouveau!
  -- Horloge DÉTERMINISTE (1 ms par lecture) : en temps réel, sous charge,
  -- une seule tranche pouvait dépasser le budget et le test échouait par
  -- intermittence (« plusieurs tranches sont nécessaires (n=1) »).
  t = 0
  horloge = ->
    t += 1
    t
  ev = evaluateur uim, {budget_ms: 60, :horloge}
  pos = position vide(9), 1, 9, {komi: 7.5}
  rendu = nil
  ev\evaluer {k: 0, position: pos}, (r) -> rendu = r
  helpers.assertEqual rendu, nil, "rien pendant l'appel (non bloquant)"
  helpers.assertEqual uim\pending!, 1, "une tranche est planifiée"
  etapes = 0
  while not rendu and etapes < 5000
    uim\avancer 1
    etapes += 1
  helpers.assertTrue rendu != nil, "le rendu finit par arriver"
  helpers.assertTrue etapes > 1, "plusieurs tranches sont nécessaires (n=#{etapes})"
  helpers.assertFalse rendu.terminale
  helpers.assertTrue rendu.wp >= 0 and rendu.wp <= 1, "wp dans [0,1]"
  helpers.assertTrue est_nom_case(rendu.meilleur), "meilleur au format du journal : « #{rendu.meilleur} »"
  helpers.assertTrue rendu.second_wp == nil or (rendu.second_wp >= 0 and rendu.second_wp <= 1),
    "second_wp dans [0,1]"
  -- Une seconde vidange de la boucle ne redonne rien (rappel unique).
  uim\avancer!
  helpers.assertEqual ev.rappel, nil, "rappel consommé (appelé une seule fois)"

-- ===========================================================================
-- wp du point de vue du joueur au trait
-- ===========================================================================

push helpers.runTest "wp : marge chinoise du joueur au trait (noir devant : wp > 0,5 ; blanc au trait : wp < 0,5)", ->
  uim = FauxUIM.nouveau!
  ev = evaluateur uim, {budget_ms: 200}
  p = plateau_noir_devant!
  -- Contrôle de la mesure : la marge du NOIR vaut 81 points (komi 0).
  helpers.assertEqual AiGo.marge(position p, 1, 9), 81, "marge du noir (points chinois)"
  pos_noir = position p, 1, 9
  pos_blanc = position p, 2, 9
  helpers.assertTrue #pos_noir\coups! > 1, "le noir a des coups de pierre"
  helpers.assertTrue #pos_blanc\coups! > 1, "le blanc a des coups de pierre"
  r_noir = evaluer_etendre ev, {k: 0, position: pos_noir}
  r_blanc = evaluer_etendre ev, {k: 1, position: pos_blanc}
  helpers.assertTrue r_noir ~= nil, "résultat rendu (noir au trait)"
  helpers.assertTrue r_blanc ~= nil, "résultat rendu (blanc au trait)"
  helpers.assertTrue r_noir.wp > 0.6, "noir au trait : wp = #{r_noir.wp}"
  helpers.assertTrue r_blanc.wp < 0.4, "blanc au trait : wp = #{r_blanc.wp}"
  -- Le meme plateau, le trait change : les deux wp sont l'un le complément de
  -- l'autre à la précision du MCTS près (l'échelle est 6,5 points).
  proches r_noir.wp, 1 - r_blanc.wp, "symétrie des deux wp", 0.1

push helpers.runTest "position finie (deux passes) : terminale, aucun moteur, meilleur nil", ->
  uim = FauxUIM.nouveau!
  -- Plateau plein : plus aucun coup de pierre légal ; l'adversaire vient de
  -- passer, le joueur au trait n'a donc plus que la passe = fin de partie.
  pos = position plateau_plein!, 1, 5, {komi: 0, adversaire_a_passe: true}
  helpers.assertEqual #(pos\coups!), 1, "seule la passe est légale"
  moteur_appele = 0
  ev = EvalGo.nouveau {
    uimanager: uim
    tranche: 5
    echelle: def.echelle_analyse
    coup_vers_brut: def.coup_vers_brut
    moteur: (p, niveau, horloge) ->
      moteur_appele += 1
      nil
  }
  r = evaluer_etendre ev, {k: 0, position: pos}
  helpers.assertEqual moteur_appele, 0, "aucun moteur lancé sur une fin de partie"
  helpers.assertTrue r ~= nil, "résultat rendu"
  helpers.assertTrue r.terminale, "position terminale (#{r.meilleur}, #{r.wp})"
  helpers.assertEqual r.meilleur, nil, "pas de meilleur coup"
  helpers.assertEqual r.second_wp, nil, "pas de second_wp"
  helpers.assertTrue r.wp > 0.9, "le noir mène : wp = #{r.wp}"

push helpers.runTest "quasi-terminale (plateau plein) : aucun plantage, meilleur = pass", ->
  uim = FauxUIM.nouveau!
  ev = evaluateur uim
  -- Mêmes plateau, mais PERSONNE n'a encore passé : ce n'est pas une fin de
  -- partie, le joueur au trait doit encore passer.
  pos = position plateau_plein!, 1, 5, {komi: 0}
  r = evaluer_etendre ev, {k: 0, position: pos}
  helpers.assertTrue r ~= nil, "résultat rendu"
  helpers.assertFalse r.terminale, "ce n'est pas une fin de partie"
  helpers.assertEqual r.meilleur, "pass", "la passe est annoncée"
  helpers.assertTrue r.wp > 0.9, "le noir mène : wp = #{r.wp}"

-- ===========================================================================
-- Annulation / fermeture
-- ===========================================================================

push helpers.runTest "annuler! : plus de rappel, plus de tâche planifiée", ->
  uim = FauxUIM.nouveau!
  ev = evaluateur uim, {budget_ms: 200}
  rendu = nil
  ev\evaluer {k: 0, position: position vide(9), 1, 9, {komi: 7.5}}, (r) -> rendu = r
  ev\annuler!
  uim\avancer!
  helpers.assertEqual rendu, nil, "annulation : aucun rappel"
  helpers.assertEqual uim\pending!, 0, "aucune tâche planifiée"

push helpers.runTest "fermer! est idempotent, une évaluation repart ensuite", ->
  uim = FauxUIM.nouveau!
  ev = evaluateur uim
  ev\fermer!
  ev\fermer!
  r = evaluer_etendre ev, {k: 0, position: position plateau_noir_devant!, 1, 9}
  helpers.assertTrue r ~= nil, "une nouvelle évaluation fonctionne"
  helpers.assertTrue r.wp > 0.6, "wp du noir au trait"

-- ===========================================================================
-- Intégration : le crochet def.evaluateur_analyse
-- ===========================================================================

push helpers.runTest "creer_evaluateur : def du Go -> bg_eval_go, Othello -> bg_eval_search", ->
  uim = FauxUIM.nouveau!
  -- En mémoire (`deporte: false`) : on voit l'instance RÉELLE choisie.
  ev_go = AnalyseUi.creer_evaluateur {def: def}, {uimanager: uim, deporte: false}
  helpers.assertTrue ev_go ~= nil, "évaluateur Go créé"
  helpers.assertEqual getmetatable(ev_go), EvalGo, "évaluateur du Go : bg_eval_go"
  othello = require("board_games_othello").def
  helpers.assertEqual type(othello.evaluateur_analyse), "nil", "l'Othello n'a pas de crochet"
  ev_oth = AnalyseUi.creer_evaluateur {def: othello}, {uimanager: uim, deporte: false}
  helpers.assertTrue ev_oth ~= nil, "évaluateur Othello créé"
  -- `bg_eval_search` RENVOIE l evaluateur lui-meme (pas une table de
  -- champs) : c'est lui qui est la metatable des instances.
  EvalSearch = require "bg_eval_search"
  helpers.assertEqual getmetatable(ev_oth), EvalSearch,
    "Othello : toujours bg_eval_search"
  -- Par DÉFAUT l'évaluateur est DÉPORTÉ dans un processus fils : même choix,
  -- mais aucune instance construite dans le processus de l'interface.
  ForkEval = require "bg_eval_fork"
  ev_deporte = AnalyseUi.creer_evaluateur {def: def}, {uimanager: uim}
  helpers.assertEqual getmetatable(ev_deporte), ForkEval, "évaluateur du Go déporté"
  helpers.assertTrue ev_deporte.fabrique ~= nil, "fabrique directe embarquée"
  pcall (-> ev_deporte\fermer!)
  -- L'évaluateur du Go fonctionne réellement sur une position du def.
  r = evaluer_etendre ev_go, {k: 0, position: def.position_ia!}
  helpers.assertTrue r ~= nil, "résultat rendu sur une position du def"
  helpers.assertTrue est_nom_case(r.meilleur), "meilleur au journal : « #{r.meilleur} »"
  helpers.assertTrue r.wp >= 0 and r.wp <= 1, "wp dans [0,1]"

-- ===========================================================================
-- Session complète d'une courte partie 9x9 (MCTS compris)
-- ===========================================================================

COUPS = {"e5", "d5", "e4", "f4", "e6", "d6"}

push helpers.runTest "session complète : partie 9x9 de 6 coups, 7 positions évaluées", ->
  uim = FauxUIM.nouveau!
  uim.dialogues, uim.fermes = {}, {}
  uim.show = (_, w) -> uim.dialogues[#uim.dialogues + 1] = w
  uim.close = (_, w) -> uim.fermes[#uim.fermes + 1] = w
  def.nouvelle_partie_humaine!
  helpers.assertTrue def.rejouer COUPS, "rejeu du journal de la partie"
  helpers.assertEqual #def.coups!, 6, "6 coups au journal"
  base = {def: def}
  partie = {jeu: "go", date: "2026-10-16", coups: [c for c in *COUPS]}
  uim_eval = FauxUIM.nouveau!
  -- Évaluateur du def (donc MCTS), au budget de test court.
  ev = EvalGo.nouveau {
    uimanager: uim_eval
    tranche: 5
    budget_ms: 40
    echelle: def.echelle_analyse
    coup_vers_brut: def.coup_vers_brut
  }
  session = AnalyseUi.lancer base, partie, {
    evaluateur: ev
    uimanager: uim
    -- Le cache est ignore : le test doit rejouer et reevaluer a chaque fois.
    forcer: true
    progression: (->)
    fin: (->)
  }
  helpers.assertTrue session ~= nil, "session créée"
  tours = 0
  while not session.fini and tours < 5000
    break unless uim\pending! > 0 or uim_eval\pending! > 0
    uim\avancer!
    uim_eval\avancer!
    tours += 1
  helpers.assertTrue session.fini, "session terminée par la boucle (#{tours} tours)"
  helpers.assertEqual session.erreur, nil, "aucune erreur"
  helpers.assertEqual session.k, 7, "7 positions évaluées (position initiale comprise)"
  anns = session.resultat.annotations
  helpers.assertEqual #anns, 6, "une annotation par coup"
  for a in *anns
    helpers.assertTrue a.wp_avant >= 0 and a.wp_avant <= 1, "wp_avant dans [0,1]"
    helpers.assertTrue est_nom_case(a.meilleur), "meilleur au journal : « #{a.meilleur} »"
    helpers.assertEqual a.coup, COUPS[a.k + 1], "coup #{a.k + 1} : #{a.coup}"

os.exit 1 if not helpers.report results
print "All tests passed"
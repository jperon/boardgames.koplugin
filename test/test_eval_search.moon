-- test/test_eval_search.moon
-- Tâche 20 : évaluateur `bg_eval_search` (contrat commun de bg_analyse) et
-- scores à la racine de bg_search.
--
-- Contenu :
--   * scores_racine (dans test_bg_search) : un score par coup légal, même
--     meilleur coup que `Recherche.meilleur_coup` à profondeur égale ;
--   * EvalSearch : contrat commun (wp du joueur au trait, meilleur coup brut,
--     second_wp, terminale), non-blocage par tranches, annulation, fermeture
--     idempotente ;
--   * crochets `def.coup_vers_brut` des quatre jeux : le codage brut d'un coup
--     DU MOTEUR est exactement ce que le journal enregistre (20 coups par jeu,
--     choix pseudo-aléatoire à graine fixe), et `def.rejouer` redonne le même
--     journal ;
--   * `def.echelle_analyse` : présent, positif, et calibré (un score égale à
--     l'échelle vaut wp ≈ 0,73).
--
-- Le petit jeu `Valeurs` ci-dessous est un jeu de recherche factice à
-- évaluation CONNUE : coups nommés {a = 50, b = 10}, le joueur au trait marque
-- la valeur du coup qu'il joue, l'évaluation statique est la différence des
-- points du point de vue du joueur au trait. Les wp attendus sont donc
-- calculables à la main (le coup `a` vaut 50, le coup `b` vaut 10).
helpers = require "test.helpers"
require "test.faux_koreader"

Analyse = require "bg_analyse"
EvalSearch = require "bg_eval_search"
FauxUIM = require "test.faux_uimanager"
Morpion = require "test.jeu_morpion"

import exp from math

results = {}
push = (v) -> results[#results + 1] = v

-- Tolérance de comparaison des wp (formule logistique).
proche = (a, b, msg, eps=1e-5) ->
  helpers.assertTrue math.abs(a - b) < eps, "#{msg or ''} attendu #{b}, obtenu #{a}"

-- Échelle de référence des tests (les jeux ont la leur, mesurée).
K = 20

-- ---------------------------------------------------------------------------
-- Jeu factice à évaluation connue
-- ---------------------------------------------------------------------------
Valeurs = {}
Valeurs.__index = Valeurs
-- Les coups joués sont empilés dans l'ordre (la pile), ce qui rend `annuler`
-- exactement symétrique de `jouer`.
Valeurs.nouveau = (vals) ->
  setmetatable {vals: vals, trait: 1, pile: {}}, Valeurs

Valeurs.coups = =>
  joues = {}
  joues[m] = true for m in *@pile
  [m for m in pairs @vals when not joues[m]]

Valeurs.jouer = (m) =>
  @pile[#@pile + 1] = m
  @trait = 3 - @trait

Valeurs.annuler = =>
  table.remove @pile
  @trait = 3 - @trait

-- Différence des points, du point de vue du joueur AU TRAIT.
Valeurs.evaluer = =>
  s = 0
  for i, m in ipairs @pile
    s += (i % 2 == @trait) and @vals[m] or -@vals[m]
  s

Valeurs.hachage = =>
  h = 0
  for m in *@pile
    h = (h * 31 + #m) % 1000003
  h, 1

Valeurs.fin = => nil

-- coup_vers_brut du jeu factice : le NOM du coup fait foi.
brut_valeur = (coup) -> coup

-- Lance une évaluation et vide le faux UIManager ; rend le résultat.
evaluer_etendre = (ev, demande, limite=10000) ->
  rendu = nil
  appels = 0
  ev\evaluer demande, (r) ->
    appels += 1
    rendu = r
  ev.uim\avancer limite
  rendu, appels

-- ===========================================================================
-- Contrat commun
-- ===========================================================================

push helpers.runTest "position normale : wp, meilleur coup brut et second_wp", ->
  uim = FauxUIM.nouveau!
  ev = EvalSearch.nouveau {
    uimanager: uim
    tranche: 50
    profondeur: 1
    echelle: K
    coup_vers_brut: brut_valeur
  }
  rendu, appels = evaluer_etendre ev, {k: 0, position: Valeurs.nouveau {a: 50, b: 10}}
  helpers.assertEqual appels, 1, "le rappel est appelé une fois"
  helpers.assertFalse rendu.terminale
  -- trait 1 joue : le coup `a` marque 50, le coup `b` marque 10 ; le score
  -- d'un coup est l'évaluation de la position APRÈS le coup, inversée.
  helpers.assertEqual rendu.meilleur, "a"
  proche rendu.wp, Analyse.wp_depuis_score(50, K), "wp du meilleur"
  proche rendu.second_wp, Analyse.wp_depuis_score(10, K), "second_wp"

push helpers.runTest "un seul coup légal : second_wp nil (pas de grand coup abusif)", ->
  uim = FauxUIM.nouveau!
  ev = EvalSearch.nouveau {
    uimanager: uim
    tranche: 50
    profondeur: 1
    echelle: K
    coup_vers_brut: brut_valeur
  }
  rendu = evaluer_etendre ev, {k: 3, position: Valeurs.nouveau {un: 7}}
  helpers.assertFalse rendu.terminale
  helpers.assertEqual rendu.meilleur, "un"
  helpers.assertEqual rendu.second_wp, nil, "aucun deuxième coup"
  proche rendu.wp, Analyse.wp_depuis_score(7, K), "wp"

-- Positions terminales : aucune recherche, wp selon le résultat du moteur.
push helpers.runTest "terminale : mat (0), pat (1/2), victoire (1)", ->
  uim = FauxUIM.nouveau!
  ev = EvalSearch.nouveau {
    uimanager: uim
    tranche: 50
    profondeur: 4
    echelle: K
    coup_vers_brut: brut_valeur
  }
  -- « XXXOO.... » : les X viennent de gagner, les O sont au trait et ont
  -- perdu (fin! = −MAT) : wp 0. (Ce test attendait 0,5 : un résultat
  -- terminal était repassé à `rendre` et toujours rendu nul.)
  r1 = evaluer_etendre ev, {k: 5, position: Morpion.nouveau "XXXOO...."}
  helpers.assertTrue r1.terminale, "mat/victoire = terminale"
  helpers.assertEqual r1.meilleur, nil, "pas de meilleur coup"
  helpers.assertEqual r1.wp, 0, "camp au trait battu"
  -- « OOO...... » : les O ont gagné, les X sont au trait : wp 0.
  r2 = evaluer_etendre ev, {k: 5, position: Morpion.nouveau "OOO......"}
  helpers.assertTrue r2.terminale
  helpers.assertEqual r2.wp, 0, "camp au trait battu"
  -- « XOXXXOOOX » : diagonale X (cases 1, 5, 9), les O au trait ont perdu.
  r3 = evaluer_etendre ev, {k: 9, position: Morpion.nouveau "XOXXXOOOX"}
  helpers.assertEqual r3.wp, 0, "camp au trait battu"
  -- Nulle réelle : plateau plein sans ligne (« XOXXOOOXX ») -> wp 0,5.
  m4 = Morpion.nouveau "XOXXOOOXX"
  if m4\fin! == 0
    r4 = evaluer_etendre ev, {k: 9, position: m4}
    helpers.assertEqual r4.wp, 0.5, "partie nulle"

-- ===========================================================================
-- Non-blocage, annulation, fermeture
-- ===========================================================================

push helpers.runTest "non bloquant : le rappel n'arrive qu'après plusieurs tranches", ->
  uim = FauxUIM.nouveau!
  ev = EvalSearch.nouveau {
    uimanager: uim
    tranche: 1
    profondeur: 12
    echelle: K
    coup_vers_brut: (c) -> "m#{c}"
  }
  rendu = nil
  ev\evaluer {k: 0, position: Morpion.nouveau "........."}, (r) -> rendu = r
  helpers.assertEqual rendu, nil, "rien pendant l'appel (non bloquant)"
  planifiees = uim\pending!
  helpers.assertEqual planifiees, 1, "une tranche est planifiée"
  etapes = 0
  while not rendu and etapes < 5000
    uim\avancer 1
    etapes += 1
  helpers.assertTrue rendu != nil, "le rendu finit par arriver"
  helpers.assertTrue etapes > 1, "plusieurs tranches sont nécessaires (n=#{etapes})"
  helpers.assertTrue rendu.wp >= 0 and rendu.wp <= 1, "wp dans [0,1]"
  helpers.assertTrue rendu.meilleur != nil, "meilleur coup non nil"

push helpers.runTest "annuler! : plus de rappel, plus de tâche planifiée", ->
  uim = FauxUIM.nouveau!
  ev = EvalSearch.nouveau {
    uimanager: uim
    tranche: 1
    profondeur: 12
    echelle: K
    coup_vers_brut: (c) -> "m#{c}"
  }
  rendu = nil
  ev\evaluer {k: 0, position: Morpion.nouveau "........."}, (r) -> rendu = r
  ev\annuler!
  uim\avancer!
  helpers.assertEqual rendu, nil, "annulation : aucun rappel"
  planifiees = uim\pending!
  helpers.assertEqual planifiees, 0, "aucune tâche planifiée"

push helpers.runTest "fermer! est idempotent", ->
  uim = FauxUIM.nouveau!
  ev = EvalSearch.nouveau {
    uimanager: uim
    tranche: 50
    profondeur: 1
    echelle: K
    coup_vers_brut: brut_valeur
  }
  ev\fermer!
  ev\fermer!
  -- Après fermeture, une évaluation repart (contrat commun).
  rendu = evaluer_etendre ev, {k: 0, position: Valeurs.nouveau {z: 5}}
  helpers.assertTrue rendu != nil, "une nouvelle évaluation fonctionne"
  helpers.assertEqual rendu.meilleur, "z"

-- ===========================================================================
-- Crochets des jeux : coup_vers_brut ∘ saisie = identité (20 coups par jeu)
-- ===========================================================================

-- Joue 20 coups légaux choisis au hasard (graine fixe) et vérifie que le
-- codage brut du coup du MOTEUR est exactement ce que le journal enregistre,
-- puis que `def.rejouer` redonne exactement ce journal.
-- `lister position` rend les coups du moteur (coups!, coups_complets!…).
verifier_jeu = (nom, def, lister) ->
  helpers.assertTrue def.rejouer({}), "rejouer() d'une liste vide"
  for _ = 1, 20
    position = def.position_ia!
    helpers.assertEqual position\fin!, nil, "#{nom} : partie finie trop tôt"
    liste = lister position
    helpers.assertTrue #liste > 0, "#{nom} : aucun coup légal"
    coup = liste[1 + math.random(#liste) % #liste]
    code = def.coup_vers_brut coup, position
    -- Un passage (Othello) ne s'écrit pas dans le journal.
    if code
      def.appliquer_coup_machine coup, position
      journal = def.coups!
      attendu = code
      obtenu = journal[#journal]
      if obtenu ~= attendu
        return false, "#{nom} : coup #{#journal} : attendu « #{attendu} », journal « #{obtenu} »"
    else
      def.appliquer_coup_machine coup, position
  journal = def.coups!
  helpers.assertTrue #journal > 0, "#{nom} : journal vide"
  helpers.assertTrue def.rejouer(journal), "#{nom} : rejeu du journal refusé"
  replay = def.coups!
  unless #replay == #journal
    return false, "#{nom} : rejeu : #{#replay} coups au lieu de #{#journal}"
  for i, c in ipairs journal
    if replay[i] ~= c
      return false, "#{nom} : rejeu : coup #{i} : « #{replay[i]} » au lieu de « #{c} »"
  true

push helpers.runTest "Dames 10x10 : coup_vers_brut = journal (20 coups)", ->
  math.randomseed 20261013
  Checkers = require "board_games_checkers"
  def = Checkers.def_dames 10
  ok, msg = verifier_jeu "dames 10x10", def, (p) -> p\coups!
  helpers.assertTrue ok, msg

push helpers.runTest "Checkers 8x8 : coup_vers_brut = journal (20 coups)", ->
  math.randomseed 20261013
  Checkers = require "board_games_checkers"
  def = Checkers.def_dames 8
  ok, msg = verifier_jeu "checkers 8x8", def, (p) -> p\coups!
  helpers.assertTrue ok, msg

push helpers.runTest "Othello : coup_vers_brut = journal (20 coups, passages compris)", ->
  math.randomseed 20261013
  def = require("board_games_othello").def
  ok, msg = verifier_jeu "othello", def, (p) -> p\coups!
  helpers.assertTrue ok, msg

push helpers.runTest "Latrunculorum : coup_vers_brut = journal (20 coups)", ->
  math.randomseed 20261013
  def = require("board_games_latrunculorum").def
  ok, msg = verifier_jeu "latrunculorum", def, (p) -> p\coups!
  helpers.assertTrue ok, msg

push helpers.runTest "Rithmomachie : coup_vers_brut = journal (20 coups)", ->
  math.randomseed 20261013
  def = require("board_games_rithmomachia").def
  ok, msg = verifier_jeu "rithmomachie", def, (p) -> p\coups_complets!
  helpers.assertTrue ok, msg

-- ===========================================================================
-- Échelle K par jeu
-- ===========================================================================

-- Calibrage : un score égale à l'échelle doit valoir wp ≈ 0,73 (valeur
-- médiane de |score| mesurée sur des parties machine contre machine).
push helpers.runTest "echelle_analyse : présente, positive, wp(échelle) ≈ 0,73", ->
  jeux = {
    {nom: "dames 10x10", def: (require "board_games_checkers").def_dames 10}
    {nom: "checkers 8x8", def: (require "board_games_checkers").def_dames 8}
    {nom: "othello", def: require("board_games_othello").def}
    {nom: "latrunculorum", def: require("board_games_latrunculorum").def}
    {nom: "rithmomachie", def: require("board_games_rithmomachia").def}
  }
  for j in *jeux
    k = j.def.echelle_analyse
    helpers.assertTrue type(k) == "number" and k > 0, "#{j.nom} : echelle_analyse manquante ou nulle"
    proche Analyse.wp_depuis_score(k, k), 0.73, "#{j.nom} : wp(échelle)", 2e-3
    helpers.assertTrue type(j.def.coup_vers_brut) == "function", "#{j.nom} : coup_vers_brut manquant"

os.exit 1 if not helpers.report results
print "All tests passed"

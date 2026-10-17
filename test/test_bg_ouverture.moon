-- test/test_bg_ouverture.moon
-- Tests purs du module partagé bg_ouverture : la logique d'ouverture
-- (Ouverture.choisir, Ouverture.doit_confirmer), les réglages mémorisés
-- (Reglages) et le bouton KOReader (testé avec le faux KOReader).
--
-- Les premiers tests ne chargent AUCUN module KOReader : bg_ouverture doit
-- rester utilisable sans KOReader. Le faux KOReader n'est chargé qu'au moment
-- de tester la construction du bouton.
helpers = require "test.helpers"
B = require "bg_ouverture"
Ouverture = B.Ouverture
Reglages = B.Reglages

-- Échelle « échecs » : le niveau du moteur est un ELO (1350..2850).
ELO = Ouverture.echelle_elo

results = {}
push = (v) -> results[#results + 1] = v

-- --------------------------------------------------------------------------
-- Ouverture.choisir
-- --------------------------------------------------------------------------

push helpers.runTest "choisir : sauvegarde absente -> nouvelle humaine", ->
  r = Ouverture.choisir {existe: false, finie: false, config: nil, defauts: {niveau: 7}}
  helpers.assertEqual r.mode, "nouvelle_humaine", "mode"
  helpers.assertEqual r.config.machine, false, "humain contre humain"
  helpers.assertEqual r.config.joueur, 1, "joueur premier"
  helpers.assertEqual r.config.niveau, 7, "niveau repris des défauts"

push helpers.runTest "choisir : sauvegarde absente sans défauts -> niveau 5", ->
  r = Ouverture.choisir {existe: false}
  helpers.assertEqual r.mode, "nouvelle_humaine"
  helpers.assertEqual r.config.niveau, 5

push helpers.runTest "choisir : présente non finie (deux joueurs) -> reprendre, config identique", ->
  cfg = {machine: false, joueur: 2, niveau: 3}
  r = Ouverture.choisir {existe: true, finie: false, config: cfg, defauts: {niveau: 9}}
  helpers.assertEqual r.mode, "reprendre"
  helpers.assertTrue r.config == cfg, "la config rendue est celle fournie"

push helpers.runTest "choisir : présente non finie contre machine avec config -> reprendre", ->
  cfg = {machine: true, joueur: 2, niveau: 9}
  r = Ouverture.choisir {existe: true, finie: false, config: cfg, defauts: {}}
  helpers.assertEqual r.mode, "reprendre"
  helpers.assertEqual r.config.machine, true
  helpers.assertEqual r.config.joueur, 2
  helpers.assertEqual r.config.niveau, 9

push helpers.runTest "choisir : présente finie -> nouvelle humaine", ->
  cfg = {machine: true, joueur: 2, niveau: 9}
  r = Ouverture.choisir {existe: true, finie: true, config: cfg, defauts: {niveau: 4}}
  helpers.assertEqual r.mode, "nouvelle_humaine"
  helpers.assertEqual r.config.machine, false
  helpers.assertEqual r.config.joueur, 1
  helpers.assertEqual r.config.niveau, 4

-- --------------------------------------------------------------------------
-- Ouverture.doit_confirmer
-- --------------------------------------------------------------------------

push helpers.runTest "doit_confirmer : aucun coup joué -> faux", ->
  helpers.assertFalse Ouverture.doit_confirmer {coups_joues: 0, finie: false}
  helpers.assertFalse Ouverture.doit_confirmer {finie: false}

push helpers.runTest "doit_confirmer : coups joués et non finie -> vrai", ->
  helpers.assertTrue Ouverture.doit_confirmer {coups_joues: 1, finie: false}

push helpers.runTest "doit_confirmer : coups joués mais finie -> faux", ->
  helpers.assertFalse Ouverture.doit_confirmer {coups_joues: 12, finie: true}

-- --------------------------------------------------------------------------
-- Reglages (stockage injecté)
-- --------------------------------------------------------------------------

faux_stores = {}
faux_open = (chemin) ->
  faux_stores[chemin] or= {}
  data = faux_stores[chemin]
  {
    readSetting: (_, cle) -> data[cle]
    saveSetting: (_, cle, v) -> data[cle] = v
    flush: -> true
    close: -> true
  }
Reglages.data_dir = "/tmp/bg_test_reglages"
Reglages.new_settings = faux_open

push helpers.runTest "Reglages.chemin : <datadir>/bg_reglages_<jeu>.lua", ->
  helpers.assertEqual Reglages.chemin("othello"), "/tmp/bg_test_reglages/bg_reglages_othello.lua"
  helpers.assertEqual Reglages.chemin("checkers"), "/tmp/bg_test_reglages/bg_reglages_checkers.lua"

push helpers.runTest "Reglages.charger : défauts si aucun réglage mémorisé", ->
  r = Reglages.charger "jeu_sans_reglages"
  helpers.assertEqual r.niveau, 5
  helpers.assertEqual r.joueur, 1
  helpers.assertEqual r.victoires, nil

push helpers.runTest "Reglages.sauver puis charger : niveau et couleur mémorisés", ->
  Reglages.sauver "othello", {niveau: 8, joueur: 2}
  r = Reglages.charger "othello"
  helpers.assertEqual r.niveau, 8
  helpers.assertEqual r.joueur, 2

push helpers.runTest "Reglages.sauver puis charger : victoires optionnelles mémorisées", ->
  Reglages.sauver "checkers", {niveau: 6, joueur: 1, victoires: 3}
  r = Reglages.charger "checkers"
  helpers.assertEqual r.niveau, 6
  helpers.assertEqual r.joueur, 1
  helpers.assertEqual r.victoires, 3

-- -- Mode de jeu : un joueur (contre la machine) et couleur de l'humain ---

push helpers.runTest "un_joueur : défaut à deux joueurs", ->
  r = Reglages.charger "jeu_sans_unjoueur"
  helpers.assertEqual r.un_joueur, false
  helpers.assertEqual Reglages.defauts.un_joueur, false

push helpers.runTest "couleur : défaut « blancs », valeursmallocées", ->
  r = Reglages.charger "jeu_sans_couleur"
  helpers.assertEqual r.couleur, "blancs"
  helpers.assertEqual Reglages.defauts.couleur, "blancs"
  faux_stores[Reglages.chemin "jeu_couleur_bidon"] = {couleur: "violet"}
  helpers.assertEqual Reglages.charger("jeu_couleur_bidon").couleur, "blancs", "valeur inconnue -> blancs"

push helpers.runTest "un_joueur / couleur : sauver puis recharger", ->
  Reglages.sauver "dames_uj", {un_joueur: true, couleur: "hasard"}
  r = Reglages.charger "dames_uj"
  helpers.assertEqual r.un_joueur, true
  helpers.assertEqual r.couleur, "hasard"
  Reglages.sauver "dames_uj", {un_joueur: false}
  helpers.assertEqual Reglages.charger("dames_uj").un_joueur, false, "décoché mémorisé"
  helpers.assertEqual Reglages.charger("dames_uj").couleur, "hasard", "la couleur est préservée"

-- -- Option commune « afficher les mouvements possibles » (clé `aide`) -------

push helpers.runTest "aide : défaut désactivé pour les deux joueurs", ->
  r = Reglages.charger "jeu_sans_aide"
  helpers.assertEqual r.aide.j1, false
  helpers.assertEqual r.aide.j2, false

push helpers.runTest "aide : défaut de Reglages.defauts documented", ->
  helpers.assertEqual Reglages.defauts.aide.j1, false
  helpers.assertEqual Reglages.defauts.aide.j2, false

push helpers.runTest "aide : valeur non-table mémorisée -> faux/faux", ->
  faux_stores[Reglages.chemin "jeu_aide_bidon"] = {aide: 7}
  r = Reglages.charger "jeu_aide_bidon"
  helpers.assertEqual r.aide.j1, false
  helpers.assertEqual r.aide.j2, false

push helpers.runTest "aide : sauver puis recharger -> valeurs conservées par joueur", ->
  Reglages.sauver "dames", {aide: {j1: true, j2: false}}
  r = Reglages.charger "dames"
  helpers.assertEqual r.aide.j1, true
  helpers.assertEqual r.aide.j2, false
  Reglages.sauver "dames", {aide: {j1: false, j2: true}}
  r = Reglages.charger "dames"
  helpers.assertEqual r.aide.j1, false
  helpers.assertEqual r.aide.j2, true

push helpers.runTest "aide : sauver le niveau seul ne perd pas l'option", ->
  Reglages.sauver "echecs", {aide: {j1: true, j2: true}}
  Reglages.sauver "echecs", {niveau: 7, joueur: 2}
  r = Reglages.charger "echecs"
  helpers.assertEqual r.niveau, 7
  helpers.assertEqual r.joueur, 2
  helpers.assertEqual r.aide.j1, true
  helpers.assertEqual r.aide.j2, true

push helpers.runTest "aide : la table retournée est neuve (pas de partage)", ->
  Reglages.sauver "latrunculorum", {aide: {j1: false, j2: false}}
  a = Reglages.charger "latrunculorum"
  a.aide.j1 = true
  b = Reglages.charger "latrunculorum"
  helpers.assertEqual b.aide.j1, false, "la modification ne s'écrit pas dans le défaut"

-- -- Échelle de difficulté (niveau de JEU) ---------------------------------
-- Chaque jeu peut surcharger l'échelle via `def.echelle_niveau`
-- ({min, max, pas, defaut, libelle}). Un niveau mémorisé HORS de l'échelle du
-- jeu retombe sur le défaut de cette échelle (aucune compatibilité avec les
-- anciennes valeurs) : les échecs, en Elo, ne gardent pas un « 5 » de dames.

push helpers.runTest "réglements : Reglages.charger avec échelle normalise le niveau", ->
  Reglages.sauver "elo_a", {niveau: 5}
  helpers.assertEqual Reglages.charger("elo_a").niveau, 5, "sans échelle : valeur conservée telle quelle"
  helpers.assertEqual Reglages.charger("elo_a", ELO).niveau, 1800, "5 hors échelle -> défaut de l'échelle"
  Reglages.sauver "elo_a", {niveau: 1823}
  helpers.assertEqual Reglages.charger("elo_a", ELO).niveau, 1800, "arrondi au pas"
  Reglages.sauver "elo_a", {niveau: 2850}
  helpers.assertEqual Reglages.charger("elo_a", ELO).niveau, 2850, "maximum conservé"
  helpers.assertEqual Reglages.charger("elo_a", {max: 10, pas: 1, defaut: 5}).niveau, 5, "2850 hors échelle 1..10 -> 5"

push helpers.runTest "réglements : aucun réglage, échelle fournie -> défaut de l'échelle", ->
  r = Reglages.charger "elo_sans_reglages", ELO
  helpers.assertEqual r.niveau, 1800
  helpers.assertEqual r.niveau, 1800, "deux appels identiques (aucune mutation)"

push helpers.runTest "choisir : l'échelle fournie neutralise un niveau mémorisé hors échelle", ->
  r = Ouverture.choisir {existe: false, echelle: ELO, defauts: {niveau: 5}}
  helpers.assertEqual r.config.niveau, 1800, "niveau 5 des échecs -> défaut Elo"
  r = Ouverture.choisir {existe: false, echelle: ELO, defauts: {niveau: 2400}}
  helpers.assertEqual r.config.niveau, 2400, "niveau dans l'échelle conservé"
  r = Ouverture.choisir {existe: false, defauts: {niveau: 7}}
  helpers.assertEqual r.config.niveau, 7, "sans échelle : comportement inchangé"

-- -- Analyse en arrière-plan (clé `analyse_fond`, DÉFAUT VRAI) --------------

push helpers.runTest "analyse_fond : défaut VRAI (contrairement à un_joueur)", ->
  r = Reglages.charger "jeu_sans_analyse_fond"
  helpers.assertEqual r.analyse_fond, true, "activée par défaut"
  helpers.assertEqual Reglages.defauts.analyse_fond, true, "défaut du module"

push helpers.runTest "analyse_fond : sauver faux puis charger -> faux", ->
  Reglages.sauver "dames_af", {analyse_fond: false}
  helpers.assertEqual Reglages.charger("dames_af").analyse_fond, false, "désactivée mémorisée"
  Reglages.sauver "dames_af", {analyse_fond: true}
  helpers.assertEqual Reglages.charger("dames_af").analyse_fond, true, "réactivée mémorisée"

push helpers.runTest "analyse_fond : valeur absente ou non booléenne -> vrai", ->
  faux_stores[Reglages.chemin "jeu_af_absent"] = {niveau: 3}
  helpers.assertEqual Reglages.charger("jeu_af_absent").analyse_fond, true, "absente -> vrai"
  faux_stores[Reglages.chemin "jeu_af_chaine"] = {analyse_fond: "bof"}
  helpers.assertEqual Reglages.charger("jeu_af_chaine").analyse_fond, true, "chaîne -> vrai"
  faux_stores[Reglages.chemin "jeu_af_zero"] = {analyse_fond: 0}
  helpers.assertEqual Reglages.charger("jeu_af_zero").analyse_fond, true, "0 -> vrai"
  faux_stores[Reglages.chemin "jeu_af_table"] = {analyse_fond: {}}
  helpers.assertEqual Reglages.charger("jeu_af_table").analyse_fond, true, "table -> vrai"

-- --------------------------------------------------------------------------
-- Options d'entraînement `eval_coup` / `meilleur_coup` : deux options
-- INDÉPENDANTES, DÉSACTIVÉES par défaut (contrairement à `analyse_fond`).
-- --------------------------------------------------------------------------

push helpers.runTest "eval_coup / meilleur_coup : défaut FAUX", ->
  r = Reglages.charger "jeu_sans_options"
  helpers.assertEqual r.eval_coup, false, "évaluer chaque coup désactivé par défaut"
  helpers.assertEqual r.meilleur_coup, false, "meilleur coup désactivé par défaut"
  helpers.assertEqual Reglages.defauts.eval_coup, false, "défaut du module"
  helpers.assertEqual Reglages.defauts.meilleur_coup, false, "défaut du module"

push helpers.runTest "eval_coup / meilleur_coup : sauvegarde puis rechargement", ->
  Reglages.sauver "dames_opts", {eval_coup: true}
  r = Reglages.charger "dames_opts"
  helpers.assertEqual r.eval_coup, true, "option activée mémorisée"
  helpers.assertEqual r.meilleur_coup, false, "l'autre option reste désactivée (indépendantes)"
  Reglages.sauver "dames_opts", {meilleur_coup: true}
  r = Reglages.charger "dames_opts"
  helpers.assertEqual r.eval_coup, true, "la première option n'est pas écrasée"
  helpers.assertEqual r.meilleur_coup, true, "seconde option activée mémorisée"
  Reglages.sauver "dames_opts", {eval_coup: false, meilleur_coup: false}
  r = Reglages.charger "dames_opts"
  helpers.assertEqual r.eval_coup, false, "désactivation mémorisée"
  helpers.assertEqual r.meilleur_coup, false, "désactivation mémorisée"

push helpers.runTest "eval_coup / meilleur_coup : valeur absente ou non booléenne -> faux", ->
  helpers.assertEqual Reglages.charger("jeu_opts_absent").eval_coup, false, "absente -> faux"
  helpers.assertEqual Reglages.charger("jeu_opts_absent").meilleur_coup, false, "absente -> faux"
  faux_stores[Reglages.chemin "jeu_opts_chaine"] = {eval_coup: "oui", meilleur_coup: "non"}
  helpers.assertEqual Reglages.charger("jeu_opts_chaine").eval_coup, false, "chaîne -> faux"
  helpers.assertEqual Reglages.charger("jeu_opts_chaine").meilleur_coup, false, "chaîne -> faux"
  faux_stores[Reglages.chemin "jeu_opts_zero"] = {eval_coup: 0, meilleur_coup: 1}
  helpers.assertEqual Reglages.charger("jeu_opts_zero").eval_coup, false, "0 -> faux"
  helpers.assertEqual Reglages.charger("jeu_opts_zero").meilleur_coup, false, "1 -> faux"
  faux_stores[Reglages.chemin "jeu_opts_table"] = {eval_coup: {}}
  helpers.assertEqual Reglages.charger("jeu_opts_table").eval_coup, false, "table -> faux"

-- --------------------------------------------------------------------------
-- Bouton KOReader (faux KOReader chargé seulement ici)
-- --------------------------------------------------------------------------

require "test.faux_koreader"

push helpers.runTest "bouton_nouvelle_partie : texte et rappel transmis", ->
  appele = false
  rappel = -> appele = true
  btn = Ouverture.bouton_nouvelle_partie {rappel: rappel}
  helpers.assertEqual btn.text, "Nouvelle partie"
  helpers.assertEqual btn.callback, rappel
  btn.callback!
  helpers.assertTrue appele, "le rappel est appelé par le bouton"

push helpers.runTest "bouton_nouvelle_partie : texte personnalisable", ->
  btn = Ouverture.bouton_nouvelle_partie {texte: "Autre", rappel: (->)}
  helpers.assertEqual btn.text, "Autre"

os.exit 1 if not helpers.report results
print "All tests passed"

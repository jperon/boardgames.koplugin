-- test/test_ouverture_latrunculorum.moon
-- Tests du comportement d'ouverture du plateau latrunculorum (branche t24) :
--   * ouverture SANS dialogue : reprise d'une partie sauvegardée non terminée,
--     nouvelle partie à deux joueurs sinon ;
--   * confirmation d'abandon avant « Nouvelle partie… » si au moins un coup
--     a été joué et la partie n'est pas finie ;
--   * réglages mémorisés servis au dialogue et re-sauvegardés à la validation.
--
-- Le plateau (InputContainer, chez KOReader) est instancié via setmetatable
-- sans exécuter .init (les entrées E/S et l'adversaire sont des doublables) ;
-- on remplace lire_sauvegarde/lire_config/appliquer_config pour observer les
-- décisions sans dépendre des fichiers ni du dessin.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
B = require "bg_ouverture"
Reglages = B.Reglages
-- TopContainer est requis par board_games_latrunculorum mais absent du faux
-- KOReader minimal ; on le fournit AVANT le require du module d'interface.
package.loaded["ui/widget/container/topcontainer"] = faux.widget!
Plateau = require("board_games_latrunculorum").Plateau
Logique = require("board_games_latrunculorum").Logique

-- Stockage des réglages injecté (pas de datastorage en test pur).
Reglages.data_dir = "/tmp/bg_test_reglages_latr"
faux_store = {}
faux_store_open = (chemin) ->
  {
    readSetting: (_, cle) -> faux_store[cle]
    saveSetting: (_, cle, v) -> faux_store[cle] = v
    flush: -> true
    close: -> true
  }
Reglages.new_settings = faux_store_open

results = {}
push = (v) -> results[#results + 1] = v

nouveau_plateau = ->
  setmetatable {}, {__index: Plateau}

jeu_non_fini = {pile: {1, 2}, vainqueur: -> nil}
jeu_fini = {pile: {1, 2, 3}, vainqueur: -> "nul"}

recueilli = (p) ->
  out = {configs: {}}
  p.appliquer_config = (cfg) => out.configs[#out.configs + 1] = cfg
  p.dessinerPieces = ->
  p.sauver_config = ->
  out

-- --------------------------------------------------------------------------
-- Ouverture : reprise d'une partie en cours, sans dialogue.
-- --------------------------------------------------------------------------
push helpers.runTest "ouverture latrunculorum : sauvegarde non finie -> reprendre", ->
  p = nouveau_plateau!
  obs = recueilli p
  p.lire_sauvegarde = -> jeu_non_fini
  p.lire_config = -> {machine: true, joueur: 2, niveau: 9}
  p\ouvrir!
  helpers.assertEqual #obs.configs, 1, "config appliquée une fois"
  cfg = obs.configs[1]
  helpers.assertEqual cfg.machine, true, "adversaire machine repris"
  helpers.assertEqual cfg.joueur, 2, "couleur noire reprise"
  helpers.assertEqual cfg.niveau, 9, "niveau 9 repris"
  helpers.assertEqual p.etat.jeu, jeu_non_fini, "jeu sauvegardé repris tel quel"

push helpers.runTest "ouverture latrunculorum : aucune sauvegarde -> nouvelle humaine", ->
  p = nouveau_plateau!
  obs = recueilli p
  p.lire_sauvegarde = -> nil
  p.lire_config = -> {}
  p\ouvrir!
  cfg = obs.configs[1]
  helpers.assertEqual cfg.machine, false, "humain contre humain"
  helpers.assertEqual cfg.joueur, 1, "joueur premier"
  helpers.assertEqual p.etat.jeu.phase, 1, "nouveau jeu en phase de pose"

push helpers.runTest "ouverture latrunculorum : partie terminée -> nouvelle humaine", ->
  p = nouveau_plateau!
  obs = recueilli p
  p.lire_sauvegarde = -> jeu_fini
  p.lire_config = -> {machine: true, joueur: 1, niveau: 7}
  p\ouvrir!
  cfg = obs.configs[1]
  helpers.assertEqual cfg.machine, false, "partie terminée : pas de reprise machine"
  helpers.assertFalse p.etat.jeu == jeu_fini, "la partie finie n'est pas relancée"

push helpers.runTest "ouverture latrunculorum : niveau par défaut des réglages pour nouvelle", ->
  faux_store.niveau = 7
  p = nouveau_plateau!
  obs = recueilli p
  p.lire_sauvegarde = -> nil
  p.lire_config = -> {}
  p\ouvrir!
  helpers.assertEqual obs.configs[1].niveau, 7, "niveau mémorisé (7) servi par défaut"
  faux_store.niveau = nil

-- --------------------------------------------------------------------------
-- Confirmation d'abandon avant « Nouvelle partie… ».
-- --------------------------------------------------------------------------
push helpers.runTest "Nouvelle partie… : confirmation modale si coup(s) joué(s) non fini", ->
  p = nouveau_plateau!
  p.etat = {jeu: {pile: {1}, vainqueur: -> nil}}
  pending = nil
  p.lancer_dialogue = -> pending = true
  faux.UIManager.affichages = {}
  p\nouvelle_partie!
  d = faux.UIManager.affichages[1]
  helpers.assertTrue pending == nil, "le dialogue n'est pas encore ouvert (confirmation d'abord)"
  helpers.assertTrue d.modal, "ConfirmBox modale"
  helpers.assertTrue d.ok_callback != nil, "un rappel « Abandonner » est posé"
  helpers.assertTrue d.cancel_callback != nil, "un rappel « Continuer » est posé"

push helpers.runTest "Nouvelle partie… : confirmation puis abandon ouvre le dialogue", ->
  p = nouveau_plateau!
  p.etat = {jeu: {pile: {1}, vainqueur: -> nil}}
  p.appliquer_config = ->
  p.dessinerPieces = ->
  faux.UIManager.affichages = {}
  p\nouvelle_partie!
  d = faux.UIManager.affichages[1]
  d.ok_callback!
  helpers.assertTrue faux.DialoguePartieCaptures.dernier != nil, "dialogue ouvert après abandon"

push helpers.runTest "Nouvelle partie… : sans coup joué, dialogue direct (pas de confirmation)", ->
  p = nouveau_plateau!
  p.etat = {jeu: {pile: {}, vainqueur: -> nil}}
  p.appliquer_config = ->
  faux.DialoguePartieCaptures.dernier = nil
  faux.UIManager.affichages = {}
  p\nouvelle_partie!
  helpers.assertTrue faux.DialoguePartieCaptures.dernier != nil, "dialogue ouvert sans confirmation"

push helpers.runTest "Nouvelle partie… : partie finie -> dialogue direct", ->
  p = nouveau_plateau!
  p.etat = {jeu: {pile: {1, 2}, vainqueur: -> "nul"}}
  p.appliquer_config = ->
  faux.DialoguePartieCaptures.dernier = nil
  faux.UIManager.affichages = {}
  p\nouvelle_partie!
  helpers.assertTrue faux.DialoguePartieCaptures.dernier != nil, "dialogue ouvert (partie finie)"

-- --------------------------------------------------------------------------
-- Réglages mémorisés servis au dialogue et resauvegardés à la validation.
-- --------------------------------------------------------------------------
push helpers.runTest "Nouvelle partie… : dialogue reçoit le niveau mémorisé", ->
  faux_store.niveau = 6
  p = nouveau_plateau!
  p.etat = {jeu: {pile: {}, vainqueur: -> nil}}
  p.appliquer_config = ->
  faux.DialoguePartieCaptures.dernier = nil
  p\nouvelle_partie!
  opts = faux.DialoguePartieCaptures.dernier
  helpers.assertEqual opts.niveau, 6, "niveau 6 mémorisé passé au dialogue"
  faux_store.niveau = nil

push helpers.runTest "Nouvelle partie… : validation du dialogue mémorise niveau et couleur", ->
  p = nouveau_plateau!
  p.etat = {jeu: {pile: {}, vainqueur: -> nil}}
  applique = nil
  p.appliquer_config = (cfg) =>
    applique = cfg
    @niveau = cfg.niveau or @niveau or 5
    @couleur_humain = cfg.joueur or 1
  faux.DialoguePartieCaptures.dernier = nil
  p\nouvelle_partie!
  opts = faux.DialoguePartieCaptures.dernier
  opts.rappel {machine: true, joueur: 2, niveau: 8}
  helpers.assertEqual applique.joueur, 2, "config validée appliquée"
  helpers.assertEqual faux_store.niveau, 8, "niveau mémorisé après validation"
  helpers.assertEqual faux_store.joueur, 2, "couleur mémorisée après validation"

-- --------------------------------------------------------------------------
-- Bouton « Nouvelle partie… » construit par le module partagé.
-- --------------------------------------------------------------------------
push helpers.runTest "bouton « Nouvelle partie… » : texte et rappel du plateau", ->
  p = nouveau_plateau!
  btn = B.Ouverture.bouton_nouvelle_partie {rappel: -> p\nouvelle_partie!}
  helpers.assertEqual btn.text, "Nouvelle partie…", "texte du bouton"
  p.etat = {jeu: {pile: {}, vainqueur: -> nil}}
  p.appliquer_config = ->
  faux.DialoguePartieCaptures.dernier = nil
  btn.callback!
  helpers.assertTrue faux.DialoguePartieCaptures.dernier != nil, "le rappel ouvre le dialogue"

os.exit 1 if not helpers.report results
print "All tests passed"
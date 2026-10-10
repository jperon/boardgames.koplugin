-- test/test_ouverture_chess.moon
-- Comportement d'ouverture du jeu d'échecs (agent t23) :
--   - partie en cours et non terminée  -> reprise SANS dialogue ;
--   - pas de partie                        -> nouvelle partie humaine, SANS dialogue ;
--   - partie terminée (mat/pat)            -> nouvelle partie humaine ;
--   - bouton « Nouvelle partie… »          -> confirmation si partie en cours, puis
--                                             dialogue de réglages ;
--   - la trace `echecs : ouverture <mode>` est émise.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
Captures = faux.DialoguePartieCaptures

-- Logger fictif : enregistre les appels dbg.
LogCalls = {}
package.loaded["logger"] = {dbg: (...) -> LogCalls[#LogCalls + 1] = {...}}

-- ConfirmBox fictif : capture les options (text, modal, ok_callback).
ConfirmerCaptures = {}
package.loaded["ui/widget/confirmbox"] = {
  new: (self, conf) ->
    ConfirmerCaptures[#ConfirmerCaptures + 1] = conf
    conf
}

-- Reglages injecté (aucun stockage KOReader réel).
Reglages = (require "bg_ouverture").Reglages
Reglages.data_dir = "/tmp/bg_test_chess"
Reglages.new_settings = (chemin) ->
  data = {}
  {
    readSetting: (_, cle) -> data[cle]
    saveSetting: (_, cle, v) -> data[cle] = v
    flush: -> true
    close: -> true
  }

faux_jeu = {joueur: 1, historique: {}, plateau: {{}}, sans_verification: false, verifier_coup: -> true}
package.loaded["bg_echecs"] = faux_jeu
package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
package.loaded["adversaire_uci"] = {nouveau: -> {}}

ChessModule = require "board_games_chess"
JeuModule = ChessModule.Plateau

results = {}
push = (v) -> results[#results + 1] = v

construire = ->
  ch = setmetatable {}, {__index: JeuModule}
  ch.message = {setText: (->), dimen: {}}
  ch[1] = {{dimen: {x: 0, y: 0, w: 1, h: 1}}}
  ch.plateau = {dimen: {x: 0, y: 0, w: 1, h: 1}}
  ch.coord_w = 0
  ch.coord_h = 0
  ch.appliquer_config = (cfg) => @_recu_config = cfg
  ch.dessinerPieces = ->
  ch.fermer_adversaire = ->
  ch.sauver_config = ->
  ch.jouer_machine = ->
  ch.init_chrono = (reset) ->
  ch.ouvrir_dialogue = => @_dialogue_ouvert = true
  ch.nouvelle_partie = => @_nouvelle = true
  ch

-- --- Ouverture -----------------------------------------------------------------

push helpers.runTest "ouverture : pas de sauvegarde -> nouvelle_humaine, pas de dialogue", ->
  LogCalls = {}
  Captures.tous = {}
  faux_jeu.historique = {}
  ch = construire!
  ch\initialiser_partie!
  cfg = ch._recu_config
  helpers.assertFalse cfg == nil, "une config est appliquée"
  helpers.assertEqual cfg.machine, false, "contre humain"
  helpers.assertEqual cfg.joueur, 1, "blancs/premier"
  helpers.assertTrue cfg.niveau > 0, "niveau défini"
  helpers.assertFalse ch.dialogue_a_ouvrir, "aucun dialogue retenu pour l'ouverture"
  helpers.assertEqual #Captures.tous, 0, "dialogue jamais ouvert"

push helpers.runTest "ouverture : partie en cours non finie -> reprendre, pas de dialogue", ->
  LogCalls = {}
  Captures.tous = {}
  faux_jeu.historique = {{"e2e4"}}
  ch = construire!
  ch.lire_config = -> {machine: false, joueur: 2, niveau: 6}
  ch.est_finie = -> false
  ch\initialiser_partie!
  cfg = ch._recu_config
  helpers.assertEqual cfg.machine, false, "adversaire repris"
  helpers.assertEqual cfg.joueur, 2, "couleur humaine reprise"
  helpers.assertEqual cfg.niveau, 6, "niveau repris"
  helpers.assertEqual #Captures.tous, 0, "dialogue jamais ouvert"

push helpers.runTest "ouverture : partie en cours mais terminée (mat/pat) -> nouvelle_humaine", ->
  LogCalls = {}
  faux_jeu.historique = {{"e2e4"}, {"a7a5"}}
  ch = construire!
  ch.lire_config = -> {machine: true, joueur: 2, niveau: 9}
  ch.est_finie = -> true
  ch\initialiser_partie!
  cfg = ch._recu_config
  helpers.assertEqual cfg.machine, false, "nouvelle partie humaine"
  helpers.assertEqual cfg.joueur, 1, "premier joueur"
  helpers.assertEqual #Captures.tous, 0, "dialogue jamais ouvert"

push helpers.runTest "ouverture : pas de config mémorisée mais partie en cours -> on reprend avec défauts", ->
  LogCalls = {}
  faux_jeu.historique = {{"e2e4"}}
  ch = construire!
  ch.lire_config = -> nil
  ch.est_finie = -> false
  ch\initialiser_partie!
  cfg = ch._recu_config
  helpers.assertFalse cfg == nil, "on reprend quand même avec une config par défaut"
  helpers.assertEqual cfg.machine, false, "humain par défaut"

push helpers.runTest "ouverture : émet la trace `echecs : ouverture <mode>`", ->
  LogCalls = {}
  faux_jeu.historique = {}
  ch = construire!
  ch\initialiser_partie!
  helpers.assertTrue #LogCalls > 0, "au moins un appel dbg"
  dernier = LogCalls[#LogCalls]
  helpers.assertEqual dernier[1], "echecs : ouverture", "préfixe du message"
  helpers.assertEqual dernier[2], "nouvelle_humaine", "mode dans le second argument"

push helpers.runTest "ouverture (reprendre) : émet la trace avec mode reprendre", ->
  LogCalls = {}
  faux_jeu.historique = {{"e2e4"}}
  ch = construire!
  ch.lire_config = -> {machine: false, joueur: 1, niveau: 5}
  ch.est_finie = -> false
  ch\initialiser_partie!
  dernier = LogCalls[#LogCalls]
  helpers.assertEqual dernier[2], "reprendre", "mode reprendre"

-- --- est_finie ------------------------------------------------------------------

push helpers.runTest "est_finie : aucun coup légal -> vrai (mat/pat)", ->
  faux_jeu.joueur = 1
  faux_jeu.plateau = {{{couleur: 1}}}
  faux_jeu.verifier_coup = -> false
  ch = construire!
  helpers.assertTrue ch\est_finie!, "aucun coup légal = finie"

push helpers.runTest "est_finie : un coup légal existe -> faux", ->
  faux_jeu.joueur = 1
  faux_jeu.plateau = {{{couleur: 1}}}
  faux_jeu.verifier_coup = -> true
  ch = construire!
  helpers.assertFalse ch\est_finie!, "un coup légal reste = non finie"

-- --- Bouton « Nouvelle partie… » ------------------------------------------------

push helpers.runTest "bouton nouvelle partie : partie vide -> ouvre le dialogue sans confirmation", ->
  ConfirmerCaptures = {}
  faux_jeu.historique = {}
  ch = construire!
  ch.est_finie = -> false
  ch._nouvelle = false
  ch\nouvelle_partie_bouton!
  helpers.assertEqual #ConfirmerCaptures, 0, "aucune confirmation demandée"
  helpers.assertTrue ch._nouvelle, "nouvelle_partie lancée"

push helpers.runTest "bouton nouvelle partie : partie en cours -> confirmation modale", ->
  ConfirmerCaptures = {}
  faux_jeu.historique = {{"e2e4"}}
  ch = construire!
  ch.est_finie = -> false
  ch._nouvelle = false
  ch\nouvelle_partie_bouton!
  helpers.assertEqual #ConfirmerCaptures, 1, "une confirmation demandée"
  c = ConfirmerCaptures[1]
  helpers.assertEqual c.text, "Abandonner la partie en cours ?", "texte"
  helpers.assertTrue c.modal, "la confirmation est modale"
  c.ok_callback!
  helpers.assertTrue ch._nouvelle, "confirmer lance nouvelle_partie"

push helpers.runTest "bouton nouvelle partie : partie terminée -> pas de confirmation", ->
  ConfirmerCaptures = {}
  faux_jeu.historique = {{"e2e4"}, {"a7a5"}}
  ch = construire!
  ch.est_finie = -> true
  ch._nouvelle = false
  ch\nouvelle_partie_bouton!
  helpers.assertEqual #ConfirmerCaptures, 0, "aucune confirmation (partie finie)"
  helpers.assertTrue ch._nouvelle, "nouvelle_partie lancée"

os.exit 1 if not helpers.report results
print "All tests passed"
-- test/test_ouverture_chess.moon
-- Echecs : ouverture (reprise d'une partie en cours SANS dialogue, nouvelle
-- partie humaine sans dialogue, partie terminee -> nouvelle partie), fin de
-- partie (mat/pat), comptage des coups, bouton « Nouvelle partie » (lancement
-- direct par bg_plateau) et absence de binaire Stockfish.
--
-- Ces tests exercent le `def` echecs via la base factorisee : l'ancien cycle
-- de vie propre au module a disparu au profit de bg_plateau.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
import sub, len from require".bg_utf8"

package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY_B: 0xBBBBBB
  COLOR_GRAY_D: 0xDDDDDD
  COLOR_GRAY: 0x888888
  new: (l, h) -> {
    fill: (->)
    getWidth: -> (l or 0)
    getHeight: -> (h or 0)
    paintCircle: (->)
    paintRect: (->)
    setRotation: (->)
  }
}

store = {}
Reglages = (require "bg_ouverture").Reglages
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"

-- Pas de binaire Stockfish : seule la partie a deux joueurs est possible.
package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
package.loaded["adversaire_uci"] = {nouveau: -> error "controleur non attendu"}

ChessModule = require "board_games_chess"
Plateau = ChessModule.Plateau
def = ChessModule.def
jeu = require "bg_echecs"
Historique = require("bg_historique").Historique

SAV = "./tests/tmp/chess.sav"

results = {}
push = (v) -> results[#results + 1] = v

replace_col = (s, x, ch) -> sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len s)
lignes_vides = -> ["        " for i = 1, 8]

construire = (cfg) ->
  o = setmetatable {}, {__index: Plateau}
  o.config = cfg or {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  o.historique = Historique.nouveau!
  o.partie_sav = SAV
  o.config_sav = "./tests/tmp/chess_machine.sav"
  o.machine_reflechit = false
  o.appliquer_config = (c, reset) => @_recu = {cfg: c, reset: reset}
  o

-- --------------------------------------------------------------------------
-- Ouverture
-- --------------------------------------------------------------------------

push helpers.runTest "ouverture : sans sauvegarde -> nouvelle_humaine, pas de dialogue", ->
  os.remove SAV
  jeu\commencer!
  n = #faux.UIManager.affichages
  o = construire {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "plateau remis a zero"
  helpers.assertEqual o._recu.cfg.machine, false, "contre humain"
  helpers.assertEqual o._recu.cfg.joueur, 1, "blancs"
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ouvert"

push helpers.runTest "ouverture : sauvegarde non finie -> reprendre la config, sans dialogue", ->
  jeu\commencer!
  jeu\sauver!
  n = #faux.UIManager.affichages
  o = construire {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, false, "plateau conserve"
  helpers.assertTrue o._recu.cfg == o.config, "config de la sauvegarde reprise"
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ouvert"
  os.remove SAV

push helpers.runTest "ouverture : sauvegarde terminee -> nouvelle_humaine", ->
  jeu\commencer!
  jeu\sauver!
  original = def.est_finie
  def.est_finie = -> true
  o = construire {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "nouvelle partie"
  helpers.assertEqual o._recu.cfg.machine, false
  def.est_finie = original
  os.remove SAV

-- --------------------------------------------------------------------------
-- Fin de partie et comptage des coups
-- --------------------------------------------------------------------------

push helpers.runTest "est_finie : position initiale -> faux", ->
  jeu\commencer!
  helpers.assertFalse def.est_finie!, "des coups legaux existent"

push helpers.runTest "est_finie : aucun coup legal -> vrai (mat/pat)", ->
  jeu.plateau = {{{couleur: 1}}}
  jeu.joueur = 1
  original = jeu.verifier_coup
  jeu.verifier_coup = -> false
  helpers.assertTrue def.est_finie!, "aucun coup legal = finie"
  jeu.verifier_coup = -> true
  helpers.assertFalse def.est_finie!, "un coup legal reste = non finie"
  jeu.verifier_coup = original

push helpers.runTest "coups_joues : 0 au depart, 1 apres un coup", ->
  jeu\commencer!
  helpers.assertEqual def.coups_joues!, 0
  jeu\toucher {5, 7}
  jeu\toucher {5, 5}
  helpers.assertEqual def.coups_joues!, 1

-- --------------------------------------------------------------------------
-- Bouton « Nouvelle partie » (cycle de vie de la base)
-- --------------------------------------------------------------------------

push helpers.runTest "bouton nouvelle partie : partie en cours -> confirmation puis lancement direct", ->
  jeu\commencer!
  o = construire!
  o.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  o.coups_joues = => 3
  departs = {}
  o.demarrer_partie = (cfg) => departs[#departs + 1] = cfg
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d and d.modal, "ConfirmBox modale"
  helpers.assertEqual d.text, "Abandonner la partie en cours ?"
  helpers.assertEqual #departs, 0, "rien ne demarre avant confirmation"
  d.ok_callback!
  helpers.assertEqual #departs, 1, "partie lancee apres confirmation"

push helpers.runTest "bouton nouvelle partie : aucun coup -> lancement direct", ->
  jeu\commencer!
  o = construire!
  o.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  o.coups_joues = => 0
  departs = {}
  o.demarrer_partie = (cfg) => departs[#departs + 1] = cfg
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual #departs, 1, "partie lancee sans confirmation"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucune fenetre"

-- --------------------------------------------------------------------------
-- Sans binaire Stockfish : le jeu ne peut pas jouer contre la machine
-- --------------------------------------------------------------------------

push helpers.runTest "nouvelle partie : sans binaire -> seulement deux joueurs", ->
  jeu\commencer!
  o = construire!
  o.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  Reglages.sauver "echecs", {un_joueur: true, couleur: "blancs", niveau: 5}
  cfg = o\config_nouvelle_partie!
  helpers.assertEqual cfg.machine, false, "moteur absent : pas de partie machine"
  Reglages.sauver "echecs", {un_joueur: false}

os.exit 1 if not helpers.report results
print "All tests passed"

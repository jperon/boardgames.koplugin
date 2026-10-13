-- test/test_journal_chess.moon
-- Journal des coups des echecs : `def.coups!`, `def.noter_dernier!`,
-- `def.rejouer!` et persistance des coups UCI dans chess.sav (y compris la
-- promotion `e7e8q`, cas de revue ciblée).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
import sub, len from require".bg_utf8"
import concat from table

-- `dump` fonctionnel (faux_koreader le remplace par une chaine vide).
serialiser = (v) ->
  t = type v
  if t == "table"
    parties = {}
    for k, val in pairs v
      unless type(val) == "function"
        cle = type(k) == "number" and "[#{k}]" or "[\"#{k}\"]"
        parties[#parties+1] = "#{cle} = #{serialiser val},"
    "{" .. concat(parties, "") .. "}"
  elseif t == "string"
    string.format "%q", v
  else
    tostring v
package.loaded["dump"] = serialiser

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
R = (require "bg_ouverture").Reglages
R.data_dir = "./tests/tmp"
R.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"
os.remove "./tests/tmp/chess.sav"
os.remove "./tests/tmp/chess_chrono1.sav"
os.remove "./tests/tmp/chess_chrono2.sav"
os.remove "./tests/tmp/chess_machine.sav"

package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
faux_adv = {}
faux_adv.demarrer = -> nil
package.loaded["adversaire_uci"] = {nouveau: -> faux_adv}

ChessModule = require "board_games_chess"
def = ChessModule.def
jeu = require "bg_echecs"
CoupsUci = require "coups_uci"

results = {}
push = (v) -> results[#results + 1] = v

replace_col = (s, x, ch) -> sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len s)
lignes_vides = -> ["        " for i = 1, 8]

preparer = (lignes, joueur) ->
  jeu.historique = {{}}
  jeu\creer_plateau lignes
  jeu.joueur = joueur
  jeu.piece = nil
  jeu.depart = nil
  jeu.a_promouvoir = nil
  jeu.prise_en_passant = nil
  jeu.clics_piece = 0
  jeu.sans_verification = false
  true

piece_en = (notation) ->
  fichier = notation\sub(1, 1)\byte! % 32
  rangee = tonumber notation\sub(2, 2)
  p = jeu.plateau[9 - rangee] and jeu.plateau[9 - rangee][fichier]
  (p and p._let) or nil

nouvelle = -> def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}

-- Partie du berger jouee coup par coup (coups UCI appliques par le moteur).
berger = {"e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"}

-- --------------------------------------------------------------------------
-- Journal : coups! / noter_dernier!
-- --------------------------------------------------------------------------

push helpers.runTest "coups! : les deux coups d'ouverture sont journalises", ->
  nouvelle!
  helpers.assertFalse def.tap(5, 7), "selection e2 (l'etat ne change pas)"
  helpers.assertTrue def.tap(5, 5), "e2e4 joue"
  helpers.assertFalse def.tap(5, 2), "selection e7 (l'etat ne change pas)"
  helpers.assertTrue def.tap(5, 4), "e7e5 joue"
  helpers.assertEqual(concat(def.coups!, ","), "e2e4,e7e5", "journal des deux coups")
  helpers.assertEqual #jeu.historique, 1, "une paire dans l'historique"

push helpers.runTest "noter_dernier! : camp par parite, ligne complete", ->
  nouvelle!
  helpers.assertEqual def.noter_dernier!, nil, "journal vide -> nil"
  def.tap 5, 7
  def.tap 5, 5
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs e2e4"
  def.tap 5, 2
  def.tap 5, 4
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs e7e5"

push helpers.runTest "coups! renvoie une copie (le journal n'est pas mutable par l'appelant)", ->
  nouvelle!
  def.tap 5, 7
  def.tap 5, 5
  l = def.coups!
  l[1] = "a1a2"
  helpers.assertEqual def.coups![1], "e2e4", "journal intact"

push helpers.runTest "promotion : le coup promu est journalise (a7a8q)", ->
  nouvelle!
  base = lignes_vides!
  base[7] = replace_col base[7], 1, "♙"       -- pion blanc a7 (ligne 7 -> plateau[2])
  base[1] = replace_col base[1], 1, "♔"
  base[8] = replace_col base[8], 8, "♚"
  preparer base, 1
  faux.UIManager.affichages = {}
  def.tap 1, 2                            -- selectionne a7
  helpers.assertTrue def.tap(1, 1), "a7a8 joue (promotion)"
  dlg = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue dlg and dlg.modal, "dialogue de promotion modal"
  dlg.buttons[1][1].callback!              ---Dame
  helpers.assertEqual(concat(def.coups!, ","), "a7a8q", "promotion journalisee en UCI")
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs a7a8q"

-- --------------------------------------------------------------------------
-- rejouer!
-- --------------------------------------------------------------------------

push helpers.runTest "rejouer! : aller-retour sur la partie du berger", ->
  nouvelle!
  for c in *berger
    helpers.assertTrue def.appliquer_coup_machine(c, {}), "coup #{c} applique"
  attendu = jeu\afficher!
  journal = def.coups!
  helpers.assertEqual(concat(journal, ","), concat(berger, ","), "journal de la partie")
  trait_avant = jeu.joueur
  helpers.assertTrue def.rejouer(journal), "rejeu accepte"
  helpers.assertEqual jeu\afficher!, attendu, "meme position apres rejeu"
  helpers.assertEqual(concat(def.coups!, ","), concat(berger, ","), "journal identique")
  helpers.assertEqual jeu.joueur, trait_avant, "trait identique apres rejeu"
  nouvelle!

push helpers.runTest "rejouer! : coup illegal -> faux", ->
  nouvelle!
  illegale = {"a1a8"}
  helpers.assertFalse def.rejouer(illegale), "coup illegal refuse"
  repetee = {"e2e4", "e2e4"}
  helpers.assertFalse def.rejouer(repetee), "second coup illegal refuse"
  helpers.assertEqual #def.coups!, 1, "journal s'arrete au coup refuse"

push helpers.runTest "rejouer! : remis a neuf comme une nouvelle partie", ->
  cfg = {machine: true, joueur: 2, niveau: 5}
  def.nouvelle_partie_humaine cfg
  jeu.joueur = 1                      -- au trait de la machine
  def.appliquer_coup_machine nil, {}   -- moteur muet : machine_bloquee
  helpers.assertFalse def.a_la_machine(cfg), "machine bloquee avant rejeu"
  jeu.sans_verification = true
  un_coup = {"e2e4"}
  def.rejouer(un_coup)
  helpers.assertFalse jeu.sans_verification, "verifications reactives"
  helpers.assertEqual jeu.joueur, 2, "trait apres rejeu du seul coup"
  jeu.joueur = 1
  helpers.assertTrue def.a_la_machine(cfg), "machine relancee par le rejeu"
  nouvelle!

-- --------------------------------------------------------------------------
-- Persistance des coups dans chess.sav
-- --------------------------------------------------------------------------

push helpers.runTest "sauvegarde/rechargement : les coups UCI survivent", ->
  nouvelle!
  def.appliquer_coup_machine "e2e4", {}
  def.appliquer_coup_machine "e7e5", {}
  def.sauver_sauvegarde!
  nouvelle!                                   -- partie neuve
  helpers.assertEqual #def.coups!, 0, "journal vide apres nouvelle partie"
  def.charger_sauvegarde!
  helpers.assertEqual(concat(def.coups!, ","), "e2e4,e7e5", "journal relu du .sav")
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs e7e5"
  helpers.assertEqual jeu.joueur, 1, "trait restaure"
  helpers.assertEqual piece_en("e4"), "P", "pion e4 restaure"

push helpers.runTest "revue ciblée : promotion puis rechargement, le coup n'est pas perdu", ->
  nouvelle!
  base = lignes_vides!
  base[7] = replace_col base[7], 1, "♙"       -- pion blanc a7
  base[1] = replace_col base[1], 1, "♔"
  base[8] = replace_col base[8], 8, "♚"
  preparer base, 1
  faux.UIManager.affichages = {}
  def.tap 1, 2
  helpers.assertTrue def.tap(1, 1), "a7a8 joue"
  faux.UIManager.affichages[#faux.UIManager.affichages].buttons[1][1].callback!
  def.sauver_sauvegarde!
  nouvelle!
  def.charger_sauvegarde!
  helpers.assertEqual(concat(def.coups!, ","), "a7a8q", "coups UCI relus apres rechargement")
  helpers.assertEqual piece_en("a8"), "D", "dame toujours en a8"
  helpers.assertEqual jeu.joueur, 2, "trait aux noirs apres rechargement"
  nouvelle!

-- --------------------------------------------------------------------------
-- Sauvegarde illisible : toujours une partie neuve, jamais une exception
-- --------------------------------------------------------------------------

ecrire_sav = (contenu) ->
  if f = io.open "./tests/tmp/chess.sav", "w"
    f\write contenu
    f\close!

position_depart = ->
  nouvelle!
  jeu\commencer!
  jeu\afficher!

push helpers.runTest "ancien chess.sav (sans ligne coups=) -> partie neuve, sans exception", ->
  attendu = position_depart!
  ecrire_sav "1\ne2 e4\n#{attendu}\n"          -- format d'avant le journal UCI
  ok, err = pcall -> def.charger_sauvegarde!
  helpers.assertTrue ok, "aucune exception (#{tostring err})"
  helpers.assertEqual jeu\afficher!, attendu, "plateau de depart restaure"
  helpers.assertEqual #def.coups!, 0, "journal vide"

push helpers.runTest "chess.sav tronque ou vide -> partie neuve, sans exception", ->
  attendu = position_depart!
  for contenu in *{"", "1\n", "1\ncoups=e2e4\n"}
    ecrire_sav contenu
    ok, err = pcall -> def.charger_sauvegarde!
    helpers.assertTrue ok, "aucune exception (#{len contenu} octet(s)) : #{tostring err}"
    helpers.assertEqual jeu\afficher!, attendu, "plateau de depart (contenu « #{contenu} »)"
    helpers.assertEqual #def.coups!, 0, "journal vide (contenu « #{contenu} »)"
  os.remove "./tests/tmp/chess.sav"
  nouvelle!

os.exit 1 if not helpers.report results
print "All tests passed"

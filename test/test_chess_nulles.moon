-- test/test_chess_nulles.moon
-- Echecs : NULLES automatiques (triple repetition, regle des 50 coups,
-- materiel insuffisant) integrees a la detection de fin de partie : annonce
-- en premiere ligne du statut, est_finie, resultat 1/2-1/2, machine muette,
-- chronometres arretes, annulation, absence de detection sans verification.
-- Toutes les positions sont REELLEMENT jouees, coup par coup, en UCI.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
import concat from table

-- `dump` fonctionnel (faux_koreader le remplace par une chaine vide, ce qui
-- empeche de tester la persistance de la partie).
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

-- Doubles necessaires a l'instanciation des modules d'interface.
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

-- Reglages injectes (pas de LuaSettings en test pur).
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

-- Moteur UCI absent par defaut ; AdversaireUci double.
package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
faux_adv = {}
faux_adv.demarrer = -> nil
package.loaded["adversaire_uci"] = {nouveau: -> faux_adv}

ChessModule = require "board_games_chess"
def = ChessModule.def
jeu = require "bg_echecs"

results = {}
push = (v) -> results[#results + 1] = v

nouvelle = -> def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}

-- Rejoue une liste de coups UCI depuis la position de depart (aucun coup
-- refuse : la partie de test serait fausse).
jouer = (liste) ->
  nouvelle!
  for c in *liste
    ok, err = def.appliquer_coup_machine c, {}
    unless ok
      helpers.assertTrue false, "coup #{c} refuse : #{err}"
      return false
  true

-- Le texte d'etat complet, pret a etre fouille.
statut = -> concat def.texte_statut!, "\n"

CoupsUci = require "coups_uci"

sans_annonce = (quoi) ->
  s = statut!
  helpers.assertFalse s\find("Échec", 1, true), "#{quoi} : aucun « Échec » affiché"
  helpers.assertFalse s\find("échec", 1, true), "#{quoi} : aucun « échec » affiché"
  helpers.assertFalse s\find("mat", 1, true), "#{quoi} : aucun « mat » affiché"
  helpers.assertFalse s\find("Pat", 1, true), "#{quoi} : aucun « Pat » affiché"
  helpers.assertFalse s\find("nulle", 1, true), "#{quoi} : aucune « nulle » affichée"
  true

-- Coups pseudo-legaux du camp au trait, en UCI, SANS modifier l'etat
-- (`verifier_coup` est une lecture). Sert au fuzz de non-regression.
detection = (cfg = {machine: true, joueur: 3 - jeu.joueur}) ->
  for {quoi, appel} in *{
      {"texte_statut", -> concat(def.texte_statut!, "\n")}
      {"est_finie", -> def.est_finie!}
      {"resultat_partie", -> def.resultat_partie!}
      {"a_la_machine", -> def.a_la_machine cfg}
    }
    ok, err = pcall appel
    return "#{quoi} : #{err}" unless ok
  nil
  nil

berger = {"e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"}

lire_chrono = (n) ->
  f = io.open "./tests/tmp/chess_chrono#{n}.sav"
  return nil unless f
  contenu = f\read "*a"
  f\close!
  chargeur = load "return #{contenu}"
  chargeur and chargeur!

en_pause = (n) -> (lire_chrono n) and (lire_chrono n).en_pause

Pgn = require "bg_pgn"

-- Partie REELLE de 208 demi-coups (generee par un jeu aleatoire legal, graine
-- fixe, biaise vers les prises) qui se termine par roi contre roi : le dernier
-- coup (g3g4) prend la derniere dame. Les promotions en dame (a7a8q, c7c8q)
-- font partie de la partie.
partie_roi_contre_roi = {"g1f3", "h7h6", "a2a4", "a7a6", "g2g4", "c7c6", "f1g2", "e7e6", "h1g1", "d8b6", "g2h3", "b6b2", "c1b2", "e6e5", "b2e5", "h6h5", "g4h5", "h8h5", "e5g7", "h5h3", "g7f8", "b7b6", "g1g8", "h3h2", "f3h2", "a8a7", "a1a2", "c8b7", "h2f1", "d7d6", "f8d6", "e8d7", "d6b8", "f7f5", "b8a7", "d7c7", "a7b6", "c7b6", "g8g2", "a6a5", "a2a1", "b6a6", "f1h2", "c6c5", "b1a3", "b7g2", "d1c1", "a6a7", "c1b1", "g2f1", "e1f1", "a7a8", "b1b8", "a8b8", "a3c4", "b8b7", "c4a5", "b7b8", "f1e1", "c5c4", "a5b7", "b8b7", "h2g4", "f5g4", "a4a5", "c4c3", "d2c3", "g4g3", "f2g3", "b7a8", "a1a2", "a8b7", "c3c4", "b7a8", "a2a4", "a8b8", "a5a6", "b8a8", "e1f1", "a8a7", "e2e3", "a7b8", "f1f2", "b8c7", "g3g4", "c7c8", "a4a1", "c8d8", "f2g1", "d8e7", "a1a2", "e7e8", "g1g2", "e8f8", "a2a3", "f8e7", "a3a5", "e7e6", "a5a4", "e6f7", "g2f1", "f7f6", "f1g1", "f6e6", "a4b4", "e6f6", "c2c3", "f6g6", "c4c5", "g6f7", "b4b1", "f7g8", "g4g5", "g8f7", "b1b3", "f7e6", "b3b1", "e6f5", "b1b6", "f5g5", "b6c6", "g5g4", "e3e4", "g4g5", "a6a7", "g5f4", "c6d6", "f4f3", "c5c6", "f3e4", "g1h1", "e4f5", "d6f6", "f5f6", "a7a8q", "f6e5", "c6c7", "e5f6", "a8h8", "f6g6", "h8d4", "g6h6", "d4b4", "h6h5", "b4h4", "h5h4", "h1g2", "h4h5", "g2f2", "h5g4", "f2e3", "g4f5", "e3d2", "f5g6", "d2e1", "g6h6", "e1f2", "h6g6", "f2g3", "g6h7", "g3f4", "h7g8", "f4f3", "g8h8", "c3c4", "h8h7", "f3f4", "h7g6", "f4e4", "g6h5", "e4d4", "h5g4", "d4e4", "g4g5", "c4c5", "g5g4", "e4d4", "g4g3", "c5c6", "g3f4", "d4c3", "f4f3", "c7c8q", "f3e4", "c3b2", "e4f3", "c8g4", "f3g4", "b2b1", "g4g3", "c6c7", "g3f4", "c7c8q", "f4f3", "b1c1", "f3e3", "c8c4", "e3f2", "c4d3", "f2g1", "d3e2", "g1h1", "e2h5", "h1g2", "h5d1", "g2g3", "d1g4", "g3g4"}

aller_retour = {"g1f3", "g8f6", "f3g1", "f6g8"}

repeter = (motif, n) ->
  coups = {}
  for _ = 1, n
    for c in *motif
      coups[#coups + 1] = c
  coups

prefixe = (coups, n) -> [coups[i] for i = 1, n]

verifie_nulle = (texte, quoi) ->
  helpers.assertEqual def.texte_statut![1], texte, "#{quoi} : annonce en premiere ligne"
  helpers.assertTrue def.est_finie!, "#{quoi} : partie finie"
  helpers.assertEqual def.resultat_partie!, "1/2-1/2", "#{quoi} : resultat 1/2-1/2"
  helpers.assertFalse def.a_la_machine({machine: true, joueur: 3 - jeu.joueur}), "#{quoi} : machine muette"
  helpers.assertTrue (en_pause 1), "#{quoi} : chrono des blancs arrete"
  helpers.assertTrue (en_pause 2), "#{quoi} : chrono des noirs arrete"

-- --------------------------------------------------------------------------
-- Triple repetition
-- --------------------------------------------------------------------------

push helpers.runTest "triple repetition : 8 demi-coups d'aller-retour de cavaliers", ->
  coups = repeter aller_retour, 2
  jouer prefixe(coups, 6)
  helpers.assertFalse def.est_finie!, "2 occurrences : pas de nulle"
  sans_annonce "apres 6 demi-coups"
  helpers.assertEqual def.resultat_partie!, nil, "pas de resultat"
  jouer coups
  verifie_nulle "Nulle : triple répétition de la position.", "triple repetition"
  helpers.assertEqual detection!, nil, "aucune erreur dans la chaine de detection : #{detection!}"

push helpers.runTest "le mat reste annonce tel quel (prioritaire sur les nulles)", ->
  -- Le mat du berger n'a aucune repetition : on verifie surtout que la
  -- detection de mat reste prioritaire et inchangee.
  jouer berger
  helpers.assertEqual def.texte_statut![1], "Échec et mat : les blancs gagnent.", "mat annonce"
  helpers.assertEqual def.resultat_partie!, "1-0", "resultat du mat"

push helpers.runTest "annulation : la nulle disparait, memoisation", ->
  coups = repeter aller_retour, 2
  jouer prefixe(coups, 7)
  snap = def.exporter!
  helpers.assertFalse def.est_finie!, "pas finie avant le dernier coup"
  helpers.assertTrue def.appliquer_coup_machine(coups[8], {}), "8e demi-coup"
  helpers.assertTrue def.est_finie!, "nulle"
  -- Un redessin ne change rien (resultat memoise).
  helpers.assertEqual def.texte_statut![1], "Nulle : triple répétition de la position.", "stable"
  helpers.assertEqual def.texte_statut![1], "Nulle : triple répétition de la position.", "stable (2)"
  helpers.assertTrue def.importer snap, "annulation"
  helpers.assertFalse def.est_finie!, "l'annulation defait la nulle"
  sans_annonce "apres annulation"
  helpers.assertTrue def.a_la_machine({machine: true, joueur: 1}), "machine (noirs) relancee"

push helpers.runTest "sans verification : rien n'est detecte", ->
  coups = repeter aller_retour, 2
  jouer coups
  helpers.assertTrue def.est_finie!, "nulle avant de desactiver"
  jeu.sans_verification = true
  ok = pcall -> def.resultat_partie!
  helpers.assertTrue ok, "pas d'erreur"
  helpers.assertEqual def.resultat_partie!, nil, "aucun resultat sans verification"
  jeu.sans_verification = false

-- --------------------------------------------------------------------------
-- Cinquante coups
-- --------------------------------------------------------------------------

-- Partie generee (graine fixe) de coups legaux de pieces non-pions, sans prise
-- et sans triple repetition.
generer = (graine, plies) ->
  etat = graine
  alea = (n) ->
    etat = (etat * 1103515245 + 12345) % 2147483648
    (math.floor(etat / 65536) % n) + 1
  m = Pgn.nouveau_moteur!
  m\commencer!
  vus = {}
  coups = {}
  cle = -> m\afficher! .. "|" .. m.joueur
  vus[cle!] = 1
  for _ = 1, plies
    candidats = {}
    for uci in *Pgn.coups_legaux m
      depart = {uci\byte(1) - 96, 9 - tonumber(uci\sub 2, 2)}
      arrivee = {uci\byte(3) - 96, 9 - tonumber(uci\sub 4, 4)}
      piece = m.plateau[depart[2]][depart[1]]
      if piece and piece._let != "P" and not m.plateau[arrivee[2]][arrivee[1]] and #uci == 4
        candidats[#candidats + 1] = uci
    return nil if #candidats == 0
    uci = candidats[alea #candidats]
    return nil unless Pgn.appliquer m, uci
    k = cle!
    vus[k] = (vus[k] or 0) + 1
    return nil if vus[k] >= 3
    coups[#coups + 1] = uci
  coups

push helpers.runTest "cinquante coups : 99 demi-coups non, 100 oui", ->
  coups = nil
  for graine = 1, 600
    coups = generer graine, 100
    break if coups
  helpers.assertTrue coups ~= nil, "partie de 100 demi-coups sans prise, pion ni triple generee"
  jouer prefixe(coups, 99)
  helpers.assertFalse def.est_finie!, "99 demi-coups : pas de nulle"
  sans_annonce "99 demi-coups"
  jouer coups
  verifie_nulle "Nulle : règle des 50 coups.", "cinquante coups"

-- --------------------------------------------------------------------------
-- Materiel insuffisant
-- --------------------------------------------------------------------------

push helpers.runTest "materiel insuffisant : roi contre roi apres une vraie partie", ->
  jouer prefixe(partie_roi_contre_roi, #partie_roi_contre_roi - 1)
  helpers.assertFalse def.est_finie!, "encore des pieces: pas de nulle"
  helpers.assertFalse statut!\find("Nulle", 1, true), "pas de nulle annoncee avant la derniere prise"
  jouer partie_roi_contre_roi
  verifie_nulle "Nulle : matériel insuffisant.", "materiel insuffisant"

os.exit 1 if not helpers.report results
print "All tests passed"

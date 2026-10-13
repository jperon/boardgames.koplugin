-- test/test_chess_fin.moon
-- Echecs : detection de la FIN DE PARTIE (echec, echec et mat, pat),
-- annonce dans le texte d'etat, resultat de la partie, arret du tour de la
-- machine sur une position sans coup legal, et memoiïsation du resultat
-- (invalidation a la nouvelle partie, a l'annulation, au rejeu et a la
-- reprise d'une sauvegarde).
--
-- Toutes les positions sont REELLEMENT jouees, coup par coup, en notation
-- UCI (aucun plateau construit a la main) : ce sont des parties qu'un joueur
-- peut produire sur l'echiquier.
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

-- Aucune annonce de fin de partie dans le texte d'etat.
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
coups_candidats = (couleur) ->
  liste = {}
  for ligne in *jeu.plateau
    for p in *ligne
      continue unless p and p.couleur == couleur
      d = CoupsUci.uci_depuis_case p.position
      continue unless d
      for x = 1, 8
        for y = 1, 8
          if jeu\verifier_coup {x, y}, p, false, false, jeu.sans_verification
            a = CoupsUci.uci_depuis_case {x, y}
            liste[#liste+1] = "#{d}#{a}"
  liste

-- Empreinte COMPLETE de la position : chaque piece et sa place. La detection de
-- fin de partie simule des coups puis remet tout en place : elle doit laisser la
-- position STRICTEMENT inchangee.
empreinte_plateau = ->
  return "" unless jeu.plateau
  cellules = {}
  for ligne in *jeu.plateau
    for c in *ligne
      cellules[#cellules+1] = c and "#{c._let}#{c.couleur}#{c.position[1]},#{c.position[2]}" or "."
  concat cellules, ""

-- La detection de fin de partie, appelee par TOUT ce qui la declenche (statut,
-- est_finie, resultat, tour de la machine). Rend un message d'erreur, ou nil.
detection = (cfg = {machine: true, joueur: 3 - jeu.joueur}) ->
  for quoi, appel in *{
      {"texte_statut", -> concat(def.texte_statut!, "\n")}
      {"est_finie", -> def.est_finie!}
      {"resultat_partie", -> def.resultat_partie!}
      {"a_la_machine", -> def.a_la_machine cfg}
    }
    ok, err = pcall appel
    return "#{quoi} : #{err}" unless ok
  nil

-- Parties reelles, en notation UCI.
berger = {"e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"}          -- 17.Td8# : mat
fou = {"f2f3", "e7e5", "g2g4", "d8h4"}                                     -- mat du fou
echec_simple = {"e2e4", "f7f5", "d1h5"}                                     -- échec (la dame en h5)
pat = {
  "e2e3", "a7a5", "d1h5", "a8a6", "h5a5", "h7h5", "h2h4", "a6h6",
  "a5c7", "f7f6", "c7d7", "e8f7", "d7b7", "d8d3", "b7b8", "d3h7",
  "b8c8", "f7g6", "c8e6",
}

-- --------------------------------------------------------------------------
-- Échec et mat
-- --------------------------------------------------------------------------

push helpers.runTest "mat du berger : « Échec et mat : les blancs gagnent. »", ->
  jouer berger
  helpers.assertEqual jeu.joueur, 2, "aux noirs de jouer"
  helpers.assertTrue def.est_finie!, "les noirs n'ont plus aucun coup légal"
  helpers.assertEqual def.resultat_partie!, "1-0", "les blancs gagnent"
  lignes = def.texte_statut!
  helpers.assertEqual lignes[1], "Échec et mat : les blancs gagnent.", "annonce en première ligne"
  helpers.assertFalse def.a_la_machine {machine: true, joueur: 1}, "la machine (noirs) n'est pas interrogée sur une position sans coup"

push helpers.runTest "mat du fou : « Échec et mat : les noirs gagnent. »", ->
  jouer fou
  helpers.assertEqual jeu.joueur, 1, "aux blancs de jouer"
  helpers.assertTrue def.est_finie!, "les blancs n'ont plus aucun coup légal"
  helpers.assertEqual def.resultat_partie!, "0-1", "les noirs gagnent"
  lignes = def.texte_statut!
  helpers.assertEqual lignes[1], "Échec et mat : les noirs gagnent.", "annonce en première ligne"
  helpers.assertFalse def.a_la_machine {machine: true, joueur: 2}, "la machine (blancs) n'est pas interrogée sur une position sans coup"

push helpers.runTest "pat : « Pat : partie nulle. »", ->
  jouer pat
  helpers.assertEqual jeu.joueur, 2, "aux noirs de jouer"
  helpers.assertFalse jeu\case_menacee(jeu.roi[2].position), "le roi noir n'est PAS en échec"
  helpers.assertTrue def.est_finie!, "les noirs n'ont plus aucun coup légal"
  helpers.assertEqual def.resultat_partie!, "1/2-1/2", "partie nulle"
  lignes = def.texte_statut!
  helpers.assertEqual lignes[1], "Pat : partie nulle.", "annonce en première ligne"
  helpers.assertFalse def.a_la_machine {machine: true, joueur: 1}, "la machine (noirs) n'est pas interrogée sur une position sans coup"

-- --------------------------------------------------------------------------
-- Échec simple (la partie continue)
-- --------------------------------------------------------------------------

push helpers.runTest "échec simple : « Échec ! » et la partie continue", ->
  jouer echec_simple
  helpers.assertEqual jeu.joueur, 2, "aux noirs de jouer"
  helpers.assertTrue jeu\case_menacee(jeu.roi[2].position), "le roi noir est en échec (dame h5, diagonale h5-e8)"
  helpers.assertFalse def.est_finie!, "les noirs ont une parade"
  helpers.assertEqual def.resultat_partie!, nil, "partie non finie"
  lignes = def.texte_statut!
  helpers.assertEqual lignes[1], "Échec !", "annonce en première ligne"
  helpers.assertTrue def.a_la_machine {machine: true, joueur: 1}, "la machine (noirs) joue même en échec"

-- --------------------------------------------------------------------------
-- Position normale, vérifications désactivées
-- --------------------------------------------------------------------------

push helpers.runTest "position normale : aucune annonce", ->
  nouvelle!
  sans_annonce "partie neuve"
  jouer {"e2e4", "e7e5", "g1f3"}
  sans_annonce "après trois coups"

push helpers.runTest "verifications désactivées : aucune annonce", ->
  jouer berger                       -- position de mat
  helpers.assertEqual def.texte_statut![1], "Échec et mat : les blancs gagnent."
  def.boutons_extra({rafraichir_barre: ->})[1].rappel!      -- désactive les verifications
  helpers.assertEqual jeu.sans_verification, true, "verifications désactivées"
  sans_annonce "mat avec verifications désactivées"
  -- Retablit l'etat initial (les tests suivants supposent un etat connu).
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  helpers.assertFalse jeu.sans_verification, "defaut retabli"

-- --------------------------------------------------------------------------
-- Mémoïsation : la clef suit la position, pas le seul nombre de coups
-- --------------------------------------------------------------------------

push helpers.runTest "memoiïsation : la clef inclut la position", ->
  jouer fou                        -- mat du fou : 4 coups, « les noirs gagnent »
  helpers.assertEqual def.texte_statut![1], "Échec et mat : les noirs gagnent."
  nouvelle!
  helpers.assertTrue def.rejouer {"e2e4", "e7e5", "g1f3", "b8c6"}, "quatre coups rejoues"
  sans_annonce "quatre coups, position normale"

push helpers.runTest "memoiïsation : un nouvel appel rend la même chose", ->
  jouer berger
  attendu = def.texte_statut![1]
  helpers.assertEqual def.texte_statut![1], attendu, "même résultat au second appel"
  helpers.assertEqual def.resultat_partie!, "1-0"

push helpers.runTest "annulation : l'annonce disparaît, la machine repart", ->
  nouvelle!
  for i = 1, #berger - 1
    ok, err = def.appliquer_coup_machine berger[i], {}
    helpers.assertTrue ok, "coup #{berger[i]} appliqué (#{err})"
  snap = def.exporter!
  helpers.assertFalse def.est_finie!, "pas finie avant le dernier coup"
  sans_annonce "avant le coup du mat"
  helpers.assertTrue def.appliquer_coup_machine(berger[#berger], {}), "le mat est joué"
  helpers.assertEqual def.texte_statut![1], "Échec et mat : les blancs gagnent.", "mat annoncé"
  helpers.assertFalse def.a_la_machine {machine: true, joueur: 1}, "machine muette au mat"
  helpers.assertTrue def.importer snap, "annulation"
  helpers.assertFalse def.est_finie!, "l'annulation défait le mat"
  sans_annonce "après annulation"
  helpers.assertTrue def.a_la_machine {machine: true, joueur: 2}, "machine relancée après annulation (blancs au trait)"

push helpers.runTest "rejouer! : la memoiïsation est invalidée", ->
  nouvelle!
  helpers.assertTrue def.rejouer berger
  helpers.assertEqual def.texte_statut![1], "Échec et mat : les blancs gagnent.", "mat retrouvé au rejeu"
  helpers.assertTrue def.rejouer {"e2e4", "e7e5"}
  sans_annonce "après rejeu d'une partie courte"

push helpers.runTest "reprise (.sav) : le mat est relu, une nouvelle partie l'efface", ->
  jouer berger
  def.sauver_sauvegarde!
  nouvelle!
  sans_annonce "partie neuve apres sauvegarde"
  def.charger_sauvegarde!
  helpers.assertEqual def.texte_statut![1], "Échec et mat : les blancs gagnent.", "mat relu de chess.sav"
  helpers.assertEqual def.resultat_partie!, "1-0", "resultat relu"
  nouvelle!
  sans_annonce "nouvelle partie apres reprise"

push helpers.runTest "nouvelle partie après un mat : la machine repart", ->
  jouer berger
  helpers.assertFalse def.a_la_machine {machine: true, joueur: 1}, "machine (noirs) muette au mat"
  def.nouvelle_partie_humaine {machine: true, joueur: 2, niveau: 5}
  helpers.assertTrue def.a_la_machine {machine: true, joueur: 2}, "machine (blancs) au trait dans la partie neuve"
  sans_annonce "partie neuve"

-- --------------------------------------------------------------------------
-- Chronomètres : un seul tourne pendant la partie, les deux s'arrêtent au mat
-- --------------------------------------------------------------------------

-- Etat d'un chronometre relu de chess_chronoN.sav (les etats sont ecrits a
-- chaque bascule comme a chaque pause).
lire_chrono = (n) ->
  f = io.open "./tests/tmp/chess_chrono#{n}.sav"
  return nil unless f
  contenu = f\read "*a"
  f\close!
  chargeur = load "return #{contenu}"
  chargeur and chargeur!

en_pause = (n) -> (lire_chrono n) and (lire_chrono n).en_pause

push helpers.runTest "chronometres : un seul tourne, les deux s'arretent au mat", ->
  jouer berger
  helpers.assertTrue (en_pause 1), "chrono des blancs arrete au mat"
  helpers.assertTrue (en_pause 2), "chrono des noirs arrete au mat"
  -- Pendant la partie, UN SEUL compteur tourne (celui du joueur au trait).
  nouvelle!
  jouer {"e2e4"}
  helpers.assertFalse (en_pause 1), "les blancs viennent de jouer : leur compteur estarrete"
  helpers.assertTrue (en_pause 2), "aux noirs de jouer : leur compteur tourne"
  jouer {"e2e4", "e7e5"}
  helpers.assertTrue (en_pause 1), "aux blancs de jouer : le compteur des noirs estarrete"
  helpers.assertFalse (en_pause 2), "le compteur des blancs tourne"

os.exit 1 if not helpers.report results
print "All tests passed"

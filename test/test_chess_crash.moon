-- test/test_chess_crash.moon
-- REPRODUCTION du plantage REEL signale depuis la liseuse (Kobo), dans la
-- detection de fin de partie des echecs :
--
--   ./luajit: plugins/boardgames.koplugin/board_games_chess.lua:362:
--   attempt to index a nil value
--   in function 'coup_legal' <- 'a_un_coup_legal' <- 'analyser'
--     <- 'partie_terminee' <- 'figer_chronos' (apres un coup HUMAIN)
--
-- La ligne 362 du compile est `jeu.plateau[py][px] = false if pep` dans
-- coup_legal : `py` (et `px`) y valent nil.
--
-- CAUSE MESUREE (deux defauts qui se cumulent) :
--   1. DANS board_games_chess.moon, `{px, py} = pep.position` etait ecrit
--      DANS le `if prise and prise ~= capturee`. MoonScript limite ces
--      locales A CE BLOC : a la remise en etat, plus bas dans la fonction,
--      `py`/`px` sont donc des globales nil -> plantage des qu'une prise en
--      passant est simulee (une VRAIE prise en passant plante aussi : cf. le
--      test « e5d6 » plus bas).
--   2. le declencheur : `verifier_coup` de bg_echecs.moon designe la cible en
--      passant des que l'ecart de RANGEE vaut 1, SANS verifier la COLONNE.
--      Dans la position du journal ci-dessous, un pion blanc en d5 « prend en
--      passant » un pion noir en a5 en jouant simplement d5-c6 : `prise` (le
--      pion a5) differe alors de `capturee` (case c6 vide), ce qui fait entrer
--      dans la branche de prise en passant.
--
-- POSITION EXACTE du plantage (l'humain joue les NOIRS contre la machine) :
--   d2d4 e7e5 d1d2 g8f6 c2c4 b8c6 d4d5 c6b4 b1c3 f8c5 g1f3 d7d6 e2e4 e8g8
--   a2a3 f8e8 a3b4 c5b4 a1a4
-- puis n'importe quel coup noir DOUBLE de pion (a7a5 par exemple) : la
-- detection recalcule alors les coups des blancs et plante.
--
-- Ce test rejoue la position, joue CHAQUE coup legal noir depuis celle-ci et
-- appelle la detection de fin de partie en capturant l'erreur.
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
CoupsUci = require "coups_uci"

results = {}
push = (v) -> results[#results + 1] = v

nouvelle = -> def.nouvelle_partie_humaine {machine: false, joueur: 2, niveau: 5}

-- Journal UCI de la partie sauvegardee sur la liseuse.
journal = {
  "d2d4", "e7e5", "d1d2", "g8f6", "c2c4", "b8c6", "d4d5", "c6b4",
  "b1c3", "f8c5", "g1f3", "d7d6", "e2e4", "e8g8", "a2a3", "f8e8",
  "a3b4", "c5b4", "a1a4",
}

-- Tous les coups pseudo-legaux du camp donne, en UCI, SANS modifier l'etat
-- (`verifier_coup` est une lecture).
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

-- Empreinte COMPLETE de la position : chaque piece et sa place. La detection
-- de fin de partie simule des coups puis remet tout en place : elle doit
-- laisser la position STRICTEMENT inchangee.
empreinte_plateau = ->
  return "" unless jeu.plateau
  cellules = {}
  for ligne in *jeu.plateau
    for c in *ligne
      cellules[#cellules+1] = c and "#{c._let}#{c.couleur}#{c.position[1]},#{c.position[2]}" or "."
  concat cellules, ""

-- Rejoue le journal puis le coup indique, et appele TOUT ce qui declenche la
-- detection de fin de partie, en capturant l'erreur. Rend la liste des plantes
-- (erreurs OU position modifiée par la détection).
planter_avec = (uci) ->
  nouvelle!
  for c in *journal
    def.appliquer_coup_machine c, {}
  ok, err = def.appliquer_coup_machine uci, {}
  return {} unless ok
  avant = empreinte_plateau!
  plantes = {}
  ok, err = pcall -> def.texte_statut!
  plantes[#plantes+1] = "texte_statut : #{err}" unless ok
  ok, err = pcall -> def.est_finie!
  plantes[#plantes+1] = "est_finie : #{err}" unless ok
  ok, err = pcall -> def.resultat_partie!
  plantes[#plantes+1] = "resultat_partie : #{err}" unless ok
  ok, err = pcall -> def.a_la_machine {machine: true, joueur: 1}
  plantes[#plantes+1] = "a_la_machine : #{err}" unless ok
  plantes[#plantes+1] = "position modifiée par la détection" if empreinte_plateau! != avant
  plantes

-- --------------------------------------------------------------------------
-- (1) REPRODUCTION
-- --------------------------------------------------------------------------

push helpers.runTest "position du crash : les 19 coups du journal passent", ->
  nouvelle!
  for c in *journal
    ok, err = def.appliquer_coup_machine c, {}
    helpers.assertTrue ok, "coup #{c} refusé : #{err}"
  helpers.assertEqual jeu.joueur, 2, "aux noirs de jouer"
  helpers.assertEqual #coups_candidats(2), 32, "coups candidats des noirs"

push helpers.runTest "chaque coup legal noir déclenche la fin de partie sans erreur", ->
  candidats = coups_candidats 2
  plantes = {}
  for uci in *candidats
    p = planter_avec uci
    plantes[#plantes+1] = "#{uci} -> #{concat p, ' ; '}" if #p > 0
  for p in *plantes
    (print "    PLANTE : #{p}")
  helpers.assertEqual #plantes, 0, "aucun coup noir ne doit planter la détection de fin de partie"

-- Le cas exact signale : un DOUBLE pas de pion noir (prise en passant
-- disponible pour les blancs) puis la detection du côté des blancs. C'est la
-- position qui plantait sur la liseuse.
push helpers.runTest "a7a5 (double pas) : la détection des blancs ne plante pas", ->
  plantes = planter_avec "a7a5"
  helpers.assertEqual #plantes, 0, "a7a5 ne doit rien planter"
  helpers.assertEqual jeu.joueur, 1, "aux blancs de jouer"
  helpers.assertTrue jeu.prise_en_passant ~= nil, "une cible en passant existe"
  helpers.assertFalse def.est_finie!, "les blancs ont des coups légaux"

-- --------------------------------------------------------------------------
-- Vraie prise en passant : le plantage de `py`/`px` la touchait AUSSI
-- --------------------------------------------------------------------------

push helpers.runTest "vraie prise en passant e5d6 : aucun plantage, position intacte", ->
  suite = {"e2e4", "a7a6", "e4e5", "d7d5", "e5d6"}
  nouvelle!
  for c in *suite
    ok, err = def.appliquer_coup_machine c, {}
    helpers.assertTrue ok, "coup #{c} refusé : #{err}"
  helpers.assertEqual jeu.joueur, 2, "aux noirs de jouer après la prise en passant"
  avant = empreinte_plateau!
  ok, err = pcall -> def.texte_statut!
  helpers.assertTrue ok, "texte_statut ne plante pas (#{err})"
  ok, err = pcall -> def.est_finie!
  helpers.assertTrue ok, "est_finie ne plante pas (#{err})"
  helpers.assertEqual empreinte_plateau!, avant, "la détection n'a pas bougé la position"

-- --------------------------------------------------------------------------
-- La prise en passant est VRAIMENT simulée comme une prise : ici le seul coup
-- légal des blancs est la prise en passant, qui sauve le roi de l'échec. Si la
-- simulation ne retirait pas le pion cible, la position serait déclarée mat.
-- (Position construite à la main, comme dans test_chess : creer_plateau.)
-- --------------------------------------------------------------------------

-- Roi blanc f4 en échec par le pion noir e5 (pion qui vient de doubler : il est
-- donc la cible en passant). Seule parade : le pion blanc d5 prend en passant
-- en e6, ce qui retire le bélier. Toutes les cases de fuite du roi sont
-- couvertes (Fou h1 : e4/f3 ; Tour g1 : g3/g4/g5 ; Cavalier h4 : f3/f5 ;
-- Cavalier f1 : e3/g3 ; Fou b8 défend e5).
-- `creer_plateau` attend les lignes de la RANGEE 1 (côté blanc) à la RANGEE 8.
POSITION_EP = {
  "       ♝ "   -- rangée 1 : fou noir h1
  "  ♞   ♞  "   -- rangée 2 : cavaliers noirs e2 et g2
  "        "   -- rangée 3
  "     ♔   "   -- rangée 4 : roi blanc f4
  "   ♙♟     "   -- rangée 5 : pion blanc d5, pion noir e5
  "     ♝   "   -- rangée 6 : fou noir f6
  "        "   -- rangée 7
  "♚        "   -- rangée 8 : roi noir a8
}

push helpers.runTest "prise en passant : seule parade, pas de faux mat", ->
  nouvelle!
  jeu\creer_plateau POSITION_EP
  jeu.joueur = 1
  cible = jeu.plateau[4][5]
  helpers.assertEqual cible and cible._let, "P", "le pion noir est en e5"
  jeu.prise_en_passant = cible
  helpers.assertTrue jeu\case_menacee(jeu.roi[1].position), "le roi blanc est en échec"
  avant = empreinte_plateau!
  ok, err = pcall -> def.est_finie!
  helpers.assertTrue ok, "est_finie ne plante pas (#{err})"
  helpers.assertFalse def.est_finie!, "la prise en passant e5-d6 est un coup légal (pas de mat)"
  ok, err = pcall -> def.resultat_partie!
  helpers.assertTrue ok, "resultat_partie ne plante pas (#{err})"
  helpers.assertEqual def.resultat_partie!, nil, "aucun résultat : la partie continue"
  lignes = def.texte_statut!
  helpers.assertEqual lignes[1], "Échec !", "échec annoncé, pas de mat"
  helpers.assertEqual empreinte_plateau!, avant, "la détection n'a pas bougé la position"

-- --------------------------------------------------------------------------
-- Protection : même si la détection casse, rien ne plante
-- --------------------------------------------------------------------------

push helpers.runTest "détection en erreur : statut, est_finie et tour de machine ne plantent pas", ->
  nouvelle!
  def.appliquer_coup_machine "e2e4", {}
  def.appliquer_coup_machine "e7e5", {}
  -- Casse UNIQUEMENT la détection de fin de partie : `coup_legal` est le seul
  -- à appeler `verifier_coup` avec une case d'arrivée donnée en table brute
  -- (les appels du moteur passent toujours une `Position`, métatable incluse).
  origine = jeu.verifier_coup
  cassee = (self, arrivee, piece = nil, roque = false, attaque = false, ignore = false) ->
    if getmetatable(arrivee) == nil
      error "panne simulée du calcul de fin de partie"
    origine self, arrivee, piece or jeu.piece, roque, attaque, ignore
  jeu.verifier_coup = cassee
  ok, err = pcall -> def.texte_statut!
  helpers.assertTrue ok, "texte_statut survit à l'erreur (#{err})"
  lignes = def.texte_statut!
  (print "    statut en erreur : #{concat lignes, ' / '}")
  for l in *lignes
    helpers.assertFalse (l\find("Échec", 1, true) or l\find("échec", 1, true) or l\find("mat", 1, true) or l\find("Pat", 1, true)), "pas d'annonce de fin de partie : #{l}"
  ok, err = pcall -> def.est_finie!
  helpers.assertTrue ok, "est_finie survit à l'erreur (#{err})"
  helpers.assertFalse def.est_finie!, "pas de fin de partie annoncée"
  ok, err = pcall -> def.a_la_machine {machine: true, joueur: 2}
  helpers.assertTrue ok, "a_la_machine survit à l'erreur (#{err})"
  -- figer_chronos passe par partie_terminee, appele après chaque coup.
  ok, err = pcall -> def.appliquer_coup_machine "g1f3", {}
  helpers.assertTrue ok, "figer_chronos survit à l'erreur (#{err})"
  jeu.verifier_coup = origine
  helpers.assertTrue def.appliquer_coup_machine("b8c6", {}), "le coup repasse une fois réparé"

os.exit 1 if not helpers.report results
print "All tests passed"

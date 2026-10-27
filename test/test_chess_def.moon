-- test/test_chess_def.moon
-- Tests du `def` echecs (migration vers bg_plateau) : instantanes
-- (export/import : plateau, historique, prise en passant, coups UCI, chronos),
-- promotion (dialogue modal), application d'un coup machine UCI, controleur de
-- repli sans binaire, config au format dump (chess_machine.sav) et bouton a
-- bascule « Sans vérification ».
--
-- La base bg_plateau est testee pour elle-meme dans test_bg_plateau ; ici on
-- teste ce qui est PROPRE aux echecs.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
import sub, len from require".bg_utf8"
import concat from table

-- `dump` fonctionnel (faux_koreader le remplace par une chaine vide, ce qui
-- empeche de tester la persistance de la config) : serialise un tableau
-- quelconque en litteral Lua lisible par `load "return ..."`.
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
  new: (l, h) ->
    bb = {}
    bb.L = l or 0
    bb.H = h or 0
    bb.fill = (->)
    bb.getWidth = => @L
    bb.getHeight = => @H
    bb.getType = => 1
    bb.paintCircle = (->)
    bb.paintRect = (->)
    bb.setRotation = (->)
    bb.blitFrom = (->)
    bb.rotatedCopy = (deg) =>
      rc = {}
      rc.L = @L
      rc.H = @H
      rc.getWidth = => @L
      rc.getHeight = => @H
      rc.free = (->)
      rc.blitFrom = (->)
      rc
    bb.free = (->)
    bb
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
os.remove "./tests/tmp/chess_chrono1.sav"
os.remove "./tests/tmp/chess_chrono2.sav"
os.remove "./tests/tmp/chess_machine.sav"

-- Moteur UCI absent par defaut ; AdversaireUci double.
package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
faux_adv = {}
faux_adv.demarrer = -> nil
package.loaded["adversaire_uci"] = {nouveau: -> faux_adv}

DataStorage = require "datastorage"
ChessModule = require "board_games_chess"
def = ChessModule.def
jeu = require "bg_echecs"
Uci = require "bg_uci"
CHEMIN_CONFIG = "#{DataStorage\getDataDir!}/chess_machine.sav"

results = {}
push = (v) -> results[#results + 1] = v

-- Ecrit directement un fichier de config dump (ce que ferait une ancienne
-- version du plugin, avec sa propre échelle de difficulté).
ecrire_config_bidon = (t) ->
  f = io.open CHEMIN_CONFIG, "w"
  f\write serialiser t
  f\close!

replace_col = (s, x, ch) -> sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len s)
lignes_vides = -> ["        " for i = 1, 8]

-- Prepare une partie minimale : historique non nul, plateau construit a la
-- main, joueur au trait donne.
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

-- --------------------------------------------------------------------------
-- Instantanes
-- --------------------------------------------------------------------------

push helpers.runTest "exporter/importer : aller-retour apres un coup", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  jeu\toucher {5, 7}   -- e2
  jeu\toucher {5, 5}   -- e4
  snap = def.exporter!
  jeu\toucher {5, 2}   -- e7
  jeu\toucher {5, 4}   -- e5
  helpers.assertEqual jeu.joueur, 1, "noirs viennent de jouer"
  helpers.assertTrue def.importer snap
  helpers.assertEqual jeu.joueur, 2, "trait restaure (aux noirs)"
  helpers.assertEqual piece_en("e4"), "P", "pion e4 restaure"
  helpers.assertFalse piece_en("e5"), "case e5 vide restauree"
  helpers.assertEqual #jeu.historique, 1, "historique restaure"
  -- Coups joues par le moteur directement (hors contrat du `def`) : le journal
  -- UCI reste vide et l'instantane le restitue tel quel.
  helpers.assertEqual concat(def.coups!, ","), "", "journal UCI restaure (vide)"

push helpers.runTest "exporter/importer : instantane identique apres retour", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  jeu\toucher {5, 7}
  jeu\toucher {5, 5}
  snap = def.exporter!
  jeu\toucher {5, 2}
  jeu\toucher {5, 4}
  def.importer snap
  helpers.assertEqual def.exporter!, snap, "re-export identique (chronos inclus)"

push helpers.runTest "exporter/importer : prise en passant restauree", ->
  base = lignes_vides!
  base[5] = replace_col base[5], 5, "♙"       -- pion blanc e5
  base[7] = replace_col base[7], 4, "♟"       -- pion noir d7
  base[1] = replace_col base[1], 1, "♔"       -- roi blanc a1
  base[8] = replace_col base[8], 8, "♚"       -- roi noir h8
  preparer base, 2
  -- noir joue d7-d5 (double pas) : prise en passant disponible
  jeu\toucher {4, 2}
  jeu\toucher {4, 4}
  snap = def.exporter!
  helpers.assertTrue jeu.prise_en_passant ~= nil, "prise en passant disponible"
  -- blanc capture en passant e5xd6
  jeu.joueur = 1
  jeu\toucher {5, 4}
  jeu\toucher {4, 3}
  helpers.assertFalse piece_en("d5"), "pion noir pris en passant"
  helpers.assertTrue def.importer snap
  helpers.assertEqual jeu.joueur, 1, "trait restaure aux blancs"
  helpers.assertTrue jeu.prise_en_passant ~= nil, "prise en passant restauree"
  helpers.assertEqual piece_en("d5"), "P", "pion noir restaure"

-- --------------------------------------------------------------------------
-- Promotion (dialogue modal)
-- --------------------------------------------------------------------------

push helpers.runTest "promotion : dialogue modal puis dame", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  base = lignes_vides!
  base[7] = replace_col base[7], 5, "♙"       -- pion blanc e7
  base[1] = replace_col base[1], 1, "♔"
  base[8] = replace_col base[8], 1, "♚"
  preparer base, 1
  faux.UIManager.affichages = {}
  def.tap 5, 2     -- selectionne e7
  change = def.tap 5, 1  -- joue e8 (promotion)
  helpers.assertTrue change, "le coup change l'etat"
  helpers.assertTrue jeu.a_promouvoir ~= nil, "promotion en attente"
  dlg = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue dlg and dlg.modal, "dialogue de promotion modal"
  helpers.assertEqual #dlg.buttons, 4, "quatre choix de promotion"
  dlg.buttons[1][1].callback!
  helpers.assertEqual piece_en("e8"), "D", "pion promu en dame"
  helpers.assertFalse jeu.a_promouvoir, "promotion consommee"
  helpers.assertEqual(concat(def.coups!, ","), "e7e8q", "coup promu journalise")
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs e7e8q"

-- --------------------------------------------------------------------------
-- Machine
-- --------------------------------------------------------------------------

push helpers.runTest "appliquer_coup_machine : coup UCI legal applique", ->
  def.nouvelle_partie_humaine {machine: true, joueur: 1, niveau: 5}
  helpers.assertTrue def.appliquer_coup_machine("e2e4", {coups_uci: {}, fen: nil})
  helpers.assertEqual piece_en("e4"), "P", "coup machine applique"
  helpers.assertFalse def.appliquer_coup_machine("e2e4", {}), "coup illegal refuse"

push helpers.runTest "controleur : repli inerte si le moteur ne demarre pas", ->
  adv = def.controleur 5, 300
  recu = "rien"
  adv\reflechir {coups_uci: {}}, (coup) -> recu = coup
  helpers.assertEqual recu, nil, "rappel(nil) appele une fois"
  adv\annuler!
  adv\fermer!

push helpers.runTest "moteur muet : la machine ne se relance pas en boucle", ->
  def.nouvelle_partie_humaine {machine: true, joueur: 1, niveau: 5}
  jeu.joueur = 2   -- au tour de la machine (noirs)
  helpers.assertTrue def.a_la_machine {machine: true, joueur: 1}
  def.appliquer_coup_machine nil, {}
  helpers.assertFalse def.a_la_machine {machine: true, joueur: 1}, "machine bloquee"
  -- une nouvelle partie debloque la machine
  def.nouvelle_partie_humaine {machine: true, joueur: 1, niveau: 5}
  jeu.joueur = 2
  helpers.assertTrue def.a_la_machine {machine: true, joueur: 1}, "machine relancee apres nouvelle partie"

push helpers.runTest "position_ia : coups UCI transmis", ->
  def.nouvelle_partie_humaine {machine: true, joueur: 1, niveau: 5}
  pos = def.position_ia!
  helpers.assertTrue type(pos.coups_uci) == "table", "liste de coups UCI"

push helpers.runTest "orientation : plateau retourne si l'humain joue les noirs", ->
  def.nouvelle_partie_humaine {machine: true, joueur: 2, niveau: 5}
  base = lignes_vides!
  base[7] = replace_col base[7], 1, "♟"       -- pion noir a7
  base[1] = replace_col base[1], 1, "♔"
  base[8] = replace_col base[8], 8, "♚"
  preparer base, 2
  -- ecran (8,7) -> case jeu a7 ; ecran (8,6) -> a6
  def.tap 8, 7
  change = def.tap 8, 6
  helpers.assertTrue change, "le pion noir a7 se deplace en a6 (vue retournee)"
  helpers.assertEqual piece_en("a6"), "P", "pion noir en a6"

-- --------------------------------------------------------------------------
-- Config (format dump, chess_machine.sav)
-- --------------------------------------------------------------------------

push helpers.runTest "config : aller-retour au format dump", ->
  ancien = Uci.localiser_binaire
  Uci.localiser_binaire = -> "/bin/faux-stockfish"   -- le moteur est « present »
  p = {config: {machine: true, joueur: 2, niveau: 2400}}
  def.config_ecrire p
  p2 = {}
  def.config_lire p2
  helpers.assertEqual p2.config.machine, true, "machine reprise"
  helpers.assertEqual p2.config.joueur, 2, "joueur repris"
  helpers.assertEqual p2.config.niveau, 2400, "niveau Elo repris"
  Uci.localiser_binaire = ancien

push helpers.runTest "config : difficulté par défaut = 1800 Elo", ->
  ancien = Uci.localiser_binaire
  Uci.localiser_binaire = -> "/bin/faux-stockfish"
  helpers.assertEqual def.echelle_niveau.defaut, 1800, "défaut du def échecs"
  os.remove CHEMIN_CONFIG
  p = {}
  def.config_lire p
  helpers.assertEqual p.config.niveau, 1800, "aucun réglage mémorisé -> 1800"
  -- Un ancien niveau 5 (échelle 1..10 d'avant les Elo) retombe sur le défaut.
  ecrire_config_bidon {machine: true, joueur: 1, niveau: 5}
  p = {}
  def.config_lire p
  helpers.assertEqual p.config.niveau, 1800, "hors échelle -> 1800"
  ecrire_config_bidon {machine: true, joueur: 1, niveau: 3000}
  p = {}
  def.config_lire p
  helpers.assertEqual p.config.niveau, 1800, "3000 hors échelle -> 1800"
  ecrire_config_bidon {machine: true, joueur: 1, niveau: 2600}
  p = {}
  def.config_lire p
  helpers.assertEqual p.config.niveau, 2600, "valeur Elo dans l'échelle conservée"
  os.remove CHEMIN_CONFIG
  Uci.localiser_binaire = ancien

push helpers.runTest "config : machine desactivee si le binaire manque", ->
  p = {config: {machine: true, joueur: 2, niveau: 7}}
  def.config_ecrire p
  p2 = {}
  def.config_lire p2          -- Uci.localiser_binaire -> nil (stub)
  helpers.assertFalse p2.config.machine, "pas de partie machine sans binaire"

-- --------------------------------------------------------------------------
-- Bouton a bascule « Sans vérification »
-- --------------------------------------------------------------------------

push helpers.runTest "bouton sans vérification : bascule et icone", ->
  rafraichis = 0
  p = {rafraichir_barre: -> rafraichis += 1}
  avant = jeu.sans_verification
  extra = def.boutons_extra(p)[1]
  helpers.assertEqual extra.nom, "Sans vérification"
  extra.rappel!
  helpers.assertEqual rafraichis, 1, "barre rafraichie"
  helpers.assertNotEqual jeu.sans_verification, avant, "etat bascule"
  extra2 = def.boutons_extra(p)[1]
  helpers.assertNotEqual extra2.icone, extra.icone, "icone inversee"
  -- Retablit l'etat initial (les tests suivants supposent un etat connu).
  extra2.rappel!
  helpers.assertEqual jeu.sans_verification, avant

-- --------------------------------------------------------------------------
-- Geometrie pure : UN SEUL repere (rect_case / case_depuis_point / piece_origine)
-- --------------------------------------------------------------------------

push helpers.runTest "rect_case : les 64 cases dans le tampon (8u), deux orientations", ->
  u = 95
  for _ = 1, 2
    for cy = 1, 8
      for cx = 1, 8
        r = ChessModule.rect_case cx, cy, u, 0, 0, false
        helpers.assertTrue r.x >= 0 and r.y >= 0, "origine dans le tampon"
        helpers.assertTrue r.x + r.w <= 8 * u and r.y + r.h <= 8 * u, "case dans le tampon"
        helpers.assertEqual r.w, u
        helpers.assertEqual r.h, u

push helpers.runTest "rect_case : l'orientation n'altere pas le repere d'ecran", ->
  u = 95
  a = ChessModule.rect_case 3, 5, u, 0, 0, false
  b = ChessModule.rect_case 3, 5, u, 0, 0, true
  helpers.assertEqual a.x, b.x, "colonne inchangee"
  helpers.assertEqual a.y, b.y, "ligne inchangee"

push helpers.runTest "case_depuis_point : clic au centre -> meme case (aller-retour)", ->
  u = 95
  for cy = 1, 8
    for cx = 1, 8
      r = ChessModule.rect_case cx, cy, u, 0, 0, false
      px, py = ChessModule.case_depuis_point r.x + r.w / 2, r.y + r.h / 2, u, 0, 0, false
      helpers.assertEqual px, cx, "colonne aller-retour"
      helpers.assertEqual py, cy, "ligne aller-retour"

push helpers.runTest "piece_origine : centre du glyphe = centre de la case (<= 1 px)", ->
  u = 95
  -- metriques synthetiques d'un glyphe : portees (l, t) et boite (w, h)
  for cy = 1, 8
    for cx = 1, 8
      r = ChessModule.rect_case cx, cy, u, 0, 0, false
      x, baseline = ChessModule.piece_origine r, 3, 40, 70, 90
      cxg = x + 3 + 70 / 2
      cyg = baseline - 40 + 90 / 2
      helpers.assertTrue math.abs(cxg - (r.x + r.w / 2)) <= 1, "centre horizontal aligne"
      helpers.assertTrue math.abs(cyg - (r.y + r.h / 2)) <= 1, "centre vertical aligne"
      -- le glyphe tient dans la case (aucun rognage haut/bas)
      helpers.assertTrue baseline - 40 >= r.y, "haut du glyphe dans la case"
      helpers.assertTrue baseline - 40 + 90 <= r.y + r.h, "bas du glyphe dans la case"

push helpers.runTest "rect_etiquette : dans la case et hors du disque central (64 cases, 2 orientations)", ->
  u = 95
  rayon = 0.42 * u
  for coin in *{"haut_gauche", "bas_droite"}
    for retourne in *{false, true}
      for cy = 1, 8
        for cx = 1, 8
          case = ChessModule.rect_case cx, cy, u, 0, 0, retourne
          r = ChessModule.rect_etiquette cx, cy, u, 0, 0, retourne, coin
          dedans = r.x >= case.x and r.y >= case.y and
            r.x + r.w <= case.x + case.w and r.y + r.h <= case.y + case.h
          helpers.assertTrue dedans, "etiquette #{coin} dans la case (#{cx},#{cy})"
          cxc = case.x + case.w / 2
          cyc = case.y + case.h / 2
          dx = math.max r.x - cxc, cxc - (r.x + r.w), 0
          dy = math.max r.y - cyc, cyc - (r.y + r.h), 0
          d = math.sqrt dx * dx + dy * dy
          helpers.assertTrue d > rayon, "etiquette #{coin} hors du disque central (#{cx},#{cy})"

push helpers.runTest "rect_etiquette : etiquettes de bord visibles dans le tampon", ->
  u = 95
  for retourne in *{false, true}
    for i = 1, 8
      y = retourne and 9 - i or i
      if tostring(9 - y) == "8"
        r = ChessModule.rect_etiquette 1, i, u, 0, 0, retourne, "haut_gauche"
        helpers.assertTrue r.x >= 0 and r.y >= 0 and r.x + r.w <= 8 * u and r.y + r.h <= 8 * u, "chiffre 8 dans le tampon"
      x = retourne and 9 - i or i
      if string.char(96 + x) == "h"
        r = ChessModule.rect_etiquette i, 8, u, 0, 0, retourne, "bas_droite"
        helpers.assertTrue r.x >= 0 and r.y >= 0 and r.x + r.w <= 8 * u and r.y + r.h <= 8 * u, "lettre h dans le tampon"

-- --------------------------------------------------------------------------
-- Bouton « Sans vérification » : icone DISTINCTE de celle de « Quitter »
-- --------------------------------------------------------------------------

push helpers.runTest "icone sans verification : reflète l'état et distincte de Quitter", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  extra = def.boutons_extra({rafraichir_barre: ->})[1]
  helpers.assertEqual extra.icone, "check", "actives -> check"
  extra.rappel!                          -- desactive les verifications
  extra2 = def.boutons_extra({rafraichir_barre: ->})[1]
  helpers.assertEqual extra2.icone, "dogear.abandoned", "desactivees -> dogear.abandoned"
  helpers.assertNotEqual extra2.icone, "exit", "distincte du X de Quitter"
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}

-- --------------------------------------------------------------------------
-- Semantique par defaut : verifications ACTIVES
-- --------------------------------------------------------------------------

push helpers.runTest "nouvelle partie : verifications actives par defaut", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  helpers.assertFalse jeu.sans_verification, "coups illegaux refuses par defaut"
  statut = concat def.texte_statut!, "\n"
  helpers.assertTrue statut\find("Vérifications activées"), "libelle « activées »"

push helpers.runTest "etat reel : desactivees -> libelle « désactivées »", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  def.boutons_extra({rafraichir_barre: ->})[1].rappel!        -- desactive
  statut = concat def.texte_statut!, "\n"
  helpers.assertTrue statut\find("Vérifications désactivées"), "libelle « désactivées »"
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}   -- retablit le defaut
  helpers.assertFalse jeu.sans_verification, "defaut retabli"

push helpers.runTest "bascule : coup illegal refuse si actives, accepte si desactivees", ->
  base = lignes_vides!
  base[1] = replace_col base[1], 5, "♔"   -- roi blanc e1
  base[2] = replace_col base[2], 5, "♘"   -- cavalier blanc e2
  base[8] = replace_col base[8], 5, "♜"   -- tour noire e8
  preparer base, 1
  jeu.sans_verification = false          -- verifications actives : refuse
  def.tap 5, 7                            -- selection e2
  helpers.assertFalse def.tap(7, 6), "coup laissant le roi en echec refuse (actives)"
  helpers.assertEqual piece_en("e2"), "C", "cavalier reste en e2"
  jeu.sans_verification = true           -- verifications desactivees : accepte
  def.tap 5, 7                            -- reselection e2
  helpers.assertTrue def.tap(7, 6), "coup accepte (desactivees)"
  helpers.assertFalse piece_en("e2"), "cavalier a quitte e2"
  helpers.assertEqual piece_en("g3"), "C", "cavalier arrive en g3"

-- --------------------------------------------------------------------------
-- Analyse de partie : materiel du camp (P1 N3 B3 R5 Q9) et coup_vers_brut
-- --------------------------------------------------------------------------

push helpers.runTest "materiel : position initiale = 39 par camp", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  helpers.assertEqual def.materiel(), 39, "les blancs (au trait) ont 39"
  jeu.joueur = 2
  helpers.assertEqual def.materiel(), 39, "les noirs ont aussi 39"

push helpers.runTest "materiel : apres une prise de pion, 38 pour le camp qui a perdu", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  jeu\toucher {5, 7}     -- e2
  jeu\toucher {5, 5}     -- e4
  jeu\toucher {4, 2}     -- d7
  jeu\toucher {4, 4}     -- d5
  jeu\toucher {5, 5}     -- selection du pion e4
  jeu\toucher {4, 4}     -- exd5 : le pion noir d5 est pris
  helpers.assertEqual jeu.joueur, 2, "aux noirs apres le coup des blancs"
  helpers.assertEqual def.materiel(), 38, "les noirs ont perdu un pion"
  jeu.joueur = 1
  helpers.assertEqual def.materiel(), 39, "les blancs sont intacts"

push helpers.runTest "materiel : la prise d'une dame vaut 9", ->
  base = lignes_vides!
  base[1] = replace_col base[1], 5, "♔"   -- roi blanc e1
  base[2] = replace_col base[2], 4, "♕"   -- dame blanche d2
  base[8] = replace_col base[8], 5, "♜"   -- tour noire e8
  base[7] = replace_col base[7], 1, "♟"   -- pion noir a7
  preparer base, 1
  helpers.assertEqual def.materiel(), 9, "dame 9 + roi 0"
  -- le camp noir n'a qu'un pion et une tour : 6 ; on vérifie le camp Adverse
  helpers.assertEqual def.materiel(0, 2), 6, "pion 1 + tour 5"

push helpers.runTest "materiel : valeurs par pièce (N3 B3 R5 Q9, roi 0)", ->
  base = lignes_vides!
  base[1] = replace_col base[1], 1, "♔"   -- roi
  base[1] = replace_col base[1], 2, "♕"   -- dame
  base[2] = replace_col base[2], 3, "♘"   -- cavalier
  base[2] = replace_col base[2], 4, "♗"   -- fou
  base[2] = replace_col base[2], 5, "♖"   -- tour
  base[2] = replace_col base[2], 6, "♙"   -- pion
  preparer base, 1
  helpers.assertEqual def.materiel(), 9 + 3 + 3 + 5 + 1, "somme des pièces blanches"

push helpers.runTest "coup_vers_brut : identité sur les coups du journal", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}
  for c in *{"e2e4", "e7e5", "g1f3", "b8c6", "e1g1"}
    helpers.assertEqual def.coup_vers_brut(c), c, "coup brut inchangé : #{c}"

os.exit 1 if not helpers.report results
print "All tests passed"

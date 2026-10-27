-- test/test_chess960_ui.moon
-- Chess 960, lot D1 : INTEGRATION UI du plateau (option de widget
-- `chess960: true`). Les regles 960 (generation, roque, FEN/PGN) sont testees
-- par test_chess960 ; ici on verifie l'interface :
--
--   * une nouvelle partie 960 tire une position AU HASARD, memorise son NUMERO
--     (0..959) et l'affiche dans la zone d'etat ;
--   * la sauvegarde et la reprise passent par des fichiers PROPRES
--     (chess960.sav, chess960_machine.sav, chess_chrono960_N.sav) : une partie
--     classique en cours n'est JAMAIS ecrasee ;
--   * la reprise remet la position de depart de la chaine puis rejoue le
--     journal (numero, coups et position retrouves) ;
--   * le bouton « Nouvelle partie » tire une NOUVELLE position 960 ;
--   * l'instantane d'annulation rend les droits de roque 960 ;
--   * une partie 960 archivee porte sa chaine de depart (config) et son PGN
--     part de la FEN 960 ([Variant] [SetUp] [FEN]) ;
--   * sans l'option, le mode classique est STRICTEMENT inchange (chess.sav,
--     chess_machine.sav, aucun affichage 960).
--
-- Les modules KOReader sont doubles par test/faux_koreader (aucune interface
-- reelle ne peut etre lancee par un agent).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
package.loaded["ui/widget/spinwidget"] = faux.widget!
import concat from table

-- Doubles supplementaires absents de faux_koreader (cf. test_bg_plateau).
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
-- TextViewer : double generique (conserve title/text/modal). Sert au test de
-- l'action « regles » : le texte doit suivre le MODE (960 ou classique).
package.loaded["ui/widget/textviewer"] = faux.widget!
-- Tampon complet (le doublon generique ne renvoie qu'une methode).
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
    blitFrom: (->)
    rotatedCopy: (deg) => {getWidth: (=> @_l), getHeight: (=> @_h), _l: @getWidth!, _h: @getHeight!, free: (->), blitFrom: (->)}
    free: (self) -> self.libere = true
  }
}

-- `dump` FONCTIONNEL : la config de la machine (chess_machine.sav /
-- chess960_machine.sav) doit etre relisible, donc comparables entre modes.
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

-- Moteur UCI absent : jamais de partie contre la machine, et controleur double.
package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
package.loaded["adversaire_uci"] = {nouveau: -> {demarrer: -> nil}}

DataStorage = require "datastorage"
ChessModule = require "board_games_chess"
Plateau, def = ChessModule.Plateau, ChessModule.def
jeu = require "bg_echecs"
Pgn = require "bg_pgn"

DIR = DataStorage\getDataDir!
PARTIE_960 = "#{DIR}/chess960.sav"
CONFIG_960 = "#{DIR}/chess960_machine.sav"
PARTIE_CLASSIQUE = "#{DIR}/chess.sav"
CONFIG_CLASSIQUE = "#{DIR}/chess_machine.sav"

results = {}
push = (v) -> results[#results + 1] = v

nettoyer = ->
  for nom in *{PARTIE_960, CONFIG_960, PARTIE_CLASSIQUE, CONFIG_CLASSIQUE,
               "#{DIR}/chess_chrono1.sav", "#{DIR}/chess_chrono2.sav",
               "#{DIR}/chess_chrono960_1.sav", "#{DIR}/chess_chrono960_2.sav"}
    os.remove nom
  true

lire = (chemin) ->
  f = io.open chemin
  return nil unless f
  s = f\read "*a"
  f\close!
  s

-- Construit un plateau, comme le fait main.moon (`Plateau\new parent: @`),
-- avec ou sans l'option Chess 960. `init` de la base enchaine chargement de la
-- config, reprise de la sauvegarde et ouverture (nouvelle partie ou reprise).
construire = (mode_960=false) ->
  Plateau\new {parent: nil, chess960: mode_960 and true or nil}

-- Case de notation -> coordonnees MOTEUR attendues par def.tap.
pos = (notation) ->
  {notation\sub(1, 1)\byte! % 32, 9 - tonumber notation\sub(2, 2)}

-- Joue un coup comme les taps de l'interface (selection puis arrivee).
jouer = (depart, arrivee) ->
  {x1, y1} = pos depart
  {x2, y2} = pos arrivee
  def.tap x1, y1
  def.tap x2, y2

vider = (notation) ->
  {x, y} = pos notation
  jeu.plateau[y][x] = false

nb_droits = (couleur=1) ->
  n = 0
  n += 1 for _ in pairs jeu\droits_960 couleur
  n

-- Numero lu dans la ZONE D'ETAT (« Chess 960 — n° 412 »), nil si absent.
numero_affiche = ->
  for ligne in *def.texte_statut!
    n = ligne\match "^Chess 960 — n° (%d+)"
    return tonumber n if n
  nil

ligne_960 = ->
  for ligne in *def.texte_statut!
    return ligne if ligne\match "^Chess 960"
  nil

-- ==========================================================================
-- 1) Option de widget : nouvelle partie 960 tiree au hasard, numero affiche
-- ==========================================================================
push helpers.runTest "widget 960 : position tiree, numero affiche, fichiers propres", ->
  nettoyer!
  o = construire true
  helpers.assertEqual o.def.fichier_partie, "chess960.sav", "fichier de partie propre au 960"
  helpers.assertEqual o.def.fichier_config, "chess960_machine.sav", "config propre au 960"
  helpers.assertEqual o.partie_sav, PARTIE_960, "chemin de sauvegarde 960"
  helpers.assertTrue o.def.titre\match("960"), "titre des dialogues en 960"
  helpers.assertTrue jeu.chess960, "le moteur est en mode 960"
  helpers.assertEqual #jeu.chaine_960, 8, "chaine de depart a 8 pieces"
  n = numero_affiche!
  helpers.assertTrue n, "numero affiche dans la zone d'etat"
  helpers.assertTrue n >= 0 and n <= 959, "numero dans 0..959"
  helpers.assertEqual jeu\generer_position_960(n), jeu.chaine_960, "le numero decrit la position tiree"
  -- Le `def` COMMUN n'a pas ete modifie par l'instance 960.
  helpers.assertEqual def.fichier_partie, "chess.sav", "le modele reste classique"
  helpers.assertEqual def.titre, "Échecs", "titre classique inchange"

-- ==========================================================================
-- 2) Mode classique : strictement inchange
-- ==========================================================================
push helpers.runTest "classique : chess.sav seul, aucun fichier ni affichage 960", ->
  nettoyer!
  o = construire false
  helpers.assertEqual o.def.fichier_partie, "chess.sav", "fichier classique"
  helpers.assertEqual o.partie_sav, PARTIE_CLASSIQUE, "chemin classique"
  helpers.assertFalse jeu.chess960, "moteur classique"
  helpers.assertTrue lire(PARTIE_CLASSIQUE), "chess.sav ecrit a l'ouverture"
  helpers.assertEqual lire(PARTIE_960), nil, "aucun fichier 960 cree"
  helpers.assertEqual ligne_960!, nil, "aucune ligne d'etat 960"
  n = 0
  n += 1 for _ in pairs def.config_archive!
  helpers.assertEqual n, 0, "aucune config 960 archivee"

-- ==========================================================================
-- 3) Sauvegarde 960 : fichiers propres, partie classique intacte
-- ==========================================================================
push helpers.runTest "sauvegarde 960 : chess960.sav, partie classique intacte", ->
  nettoyer!
  -- Une partie classique en cours, avec un coup joue et sa config.
  c = construire false
  jouer "e2", "e4"
  c\sauver!
  classique_avant = lire PARTIE_CLASSIQUE
  config_avant = lire CONFIG_CLASSIQUE
  helpers.assertTrue classique_avant, "partie classique sauvegardee"
  helpers.assertTrue config_avant, "config classique sauvegardee"
  -- Une partie 960, avec un coup joue.
  o = construire true
  chaine, numero = jeu.chaine_960, numero_affiche!
  jouer "e2", "e4"
  o\sauver!
  txt = lire PARTIE_960
  helpers.assertTrue txt, "chess960.sav ecrit"
  helpers.assertEqual txt\match("^(v960 %d+ %S+)"), "v960 #{numero} #{chaine}", "en-tete numero + chaine"
  helpers.assertTrue txt\match("\ncoups=e2e4\n"), "journal UCI dans le fichier 960"
  helpers.assertTrue lire(CONFIG_960), "chess960_machine.sav ecrit"
  helpers.assertEqual lire(PARTIE_CLASSIQUE), classique_avant, "la partie classique n'est pas ecrasee"
  helpers.assertEqual lire(CONFIG_CLASSIQUE), config_avant, "la config classique n'est pas ecrasee"

-- ==========================================================================
-- 4) Reprise 960 : position, numero et coups rejoues
-- ==========================================================================
push helpers.runTest "reprise 960 : position, numero et coups rejoues", ->
  nettoyer!
  o = construire true
  chaine, numero = jeu.chaine_960, numero_affiche!
  jouer "e2", "e4"
  o\sauver!
  -- Nouveau widget 960 : il relit chess960.sav (jamais chess.sav).
  o2 = construire true
  helpers.assertEqual o2.partie_sav, PARTIE_960, "reprise sur le fichier 960"
  helpers.assertEqual jeu.chaine_960, chaine, "meme chaine de depart"
  helpers.assertEqual numero_affiche!, numero, "meme numero de position"
  helpers.assertEqual concat(def.coups!, " "), "e2e4", "journal rejoue"
  helpers.assertEqual jeu.joueur, 2, "trait aux noirs apres le rejeu"
  helpers.assertEqual helpers.debugBoard(jeu.plateau, "e4"), "P", "le pion est bien en e4"

push helpers.runTest "reprise 960 : fichier absent -> nouvelle position 960", ->
  nettoyer!
  o = construire true
  o\sauver!
  os.remove PARTIE_960
  o2 = construire true
  helpers.assertTrue jeu.chess960, "toujours en 960, jamais la position classique"
  helpers.assertEqual #(def.coups!), 0, "partie neuve"
  helpers.assertTrue numero_affiche!, "numero affiche"

-- ==========================================================================
-- 5) Bouton « Nouvelle partie » en 960 : nouvelle position tiree au hasard
-- ==========================================================================
-- Dialogue de choix de la position (apres la confirmation d'abandon) :
-- bouton de libelle `texte` du dernier ButtonDialog affiche.
bouton = (texte) ->
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  for ligne in *(d.buttons or {})
    for b in *ligne
      return b if b.text == texte
  nil

push helpers.runTest "nouvelle partie 960 : position au hasard", ->
  nettoyer!
  o = construire true
  jouer "e2", "e4"
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d, "une confirmation d'abandon"
  helpers.assertTrue d.modal, "confirmation modale (au-dessus du plateau)"
  helpers.assertEqual d.text, "Abandonner la partie en cours ?"
  d.ok_callback!
  helpers.assertEqual #(def.coups!), 1, "rien d'abandonne avant le choix de position"
  bouton("Position au hasard").callback!
  helpers.assertTrue jeu.chess960, "toujours en 960"
  helpers.assertEqual #(def.coups!), 0, "partie remise a neuf"
  n = numero_affiche!
  helpers.assertTrue n and n >= 0 and n <= 959, "numero de la nouvelle position"
  helpers.assertEqual jeu\generer_position_960(n), jeu.chaine_960, "le numero decrit la position"

push helpers.runTest "nouvelle partie 960 : position de numero choisi, sauvegardee", ->
  nettoyer!
  o = construire true
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  bouton("Position n°…").callback!
  spin = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual spin.value_min, 0
  helpers.assertEqual spin.value_max, 959
  spin.callback {value: 412}
  helpers.assertEqual numero_affiche!, 412, "numero affiche"
  helpers.assertEqual jeu.chaine_960, jeu\generer_position_960(412), "position 412"
  jouer "e2", "e4" if jeu.plateau[7][5]
  def.sauver_sauvegarde!
  o2 = construire true
  helpers.assertEqual numero_affiche!, 412, "numero repris de la sauvegarde"
  -- Nouvelle partie suivante sans choix : retour au hasard (le numero impose
  -- ne colle pas).
  faux.UIManager.affichages = {}
  o2\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  d.ok_callback! if d.ok_callback
  bouton("Position au hasard").callback!
  helpers.assertEqual #(def.coups!), 0, "partie neuve"

push helpers.runTest "nouvelle partie 960 : Annuler n'abandonne rien", ->
  nettoyer!
  o = construire true
  jouer "e2", "e4" if jeu.plateau[7][5]
  avant = jeu.chaine_960
  nb = #(def.coups!)
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  d.ok_callback! if d.ok_callback
  bouton("Annuler").callback!
  helpers.assertEqual jeu.chaine_960, avant, "meme position"
  helpers.assertEqual #(def.coups!), nb, "coups intacts"

push helpers.runTest "nouvelle partie classique : aucun dialogue de position", ->
  nettoyer!
  o = construire false
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual #faux.UIManager.affichages, 0, "demarrage direct"
  helpers.assertFalse jeu.chess960, "classique"

-- ==========================================================================
-- 6) Instantane d'annulation : les droits de roque 960 reviennent
-- ==========================================================================
push helpers.runTest "instantane 960 : l'annulation restaure les droits de roque", ->
  nettoyer!
  construire true
  -- Disposition publiee (roi b1, tour a1) : les cases du parcours sont vides
  -- a la main, comme dans test_chess960 (aucun coup n'est simule).
  jeu\disposer_960 "RKBBNNQR"
  vider "c1"
  vider "d1"
  snap = def.exporter!
  helpers.assertEqual snap\sub(1, 4), "v960", "en-tete d'instantane 960"
  helpers.assertTrue snap\find("|RKBBNNQR|", 1, true), "chaine photographiee"
  helpers.assertTrue snap\find("|1,8|1,8", 1, true), "droits de roque photographies"
  jouer "b1", "a1"
  helpers.assertEqual helpers.debugBoard(jeu.plateau, "c1"), "R", "roque joue (roi en c1)"
  helpers.assertEqual nb_droits(1), 0, "droits blancs consommes"
  helpers.assertTrue def.importer snap, "instantane restaure"
  helpers.assertEqual helpers.debugBoard(jeu.plateau, "b1"), "R", "roi revenu en b1"
  helpers.assertEqual nb_droits(1), 2, "les deux droits de roque sont rendus"
  helpers.assertEqual jeu.chaine_960, "RKBBNNQR", "chaine de depart conservee"

-- ==========================================================================
-- 7) Archive et PGN d'une partie 960 : FEN de depart
-- ==========================================================================
push helpers.runTest "archive 960 : config (chaine) et PGN depuis la FEN 960", ->
  nettoyer!
  construire true
  jouer "e2", "e4"
  cfg = def.config_archive!
  helpers.assertTrue cfg.chess960, "l'archive se declare 960"
  helpers.assertEqual cfg.chaine, jeu.chaine_960, "chaine de depart archivee"
  helpers.assertEqual cfg.numero, numero_affiche!, "numero archive"
  partie = {
    jeu: "chess"
    coups: def.coups!
    resultat: "*"
    date: "20260101000000"
    blancs: "Humain"
    noirs: "Humain"
    config: cfg
  }
  texte, err = def.convertir_export "pgn", partie
  helpers.assertTrue texte, "PGN exporte : #{tostring err}"
  helpers.assertTrue texte\match('%[Variant "Chess960"%]'), "en-tete Variant"
  helpers.assertTrue texte\match('%[SetUp "1"%]'), "en-tete SetUp"
  fen = texte\match '%[FEN "([^"]+)"%]'
  helpers.assertTrue fen, "en-tete FEN (position de depart 960)"
  r, err = Pgn.importer texte
  helpers.assertTrue r, "PGN 960 relu : #{tostring err}"
  helpers.assertEqual r.chaine_960, cfg.chaine, "le PGN rend la chaine de depart"
  imp = def.convertir_import "pgn", texte
  helpers.assertTrue imp, "import convertible"
  helpers.assertEqual imp.config.chaine, cfg.chaine, "la config d'import porte la chaine"
  helpers.assertTrue def.rejouer(imp.coups, imp.config), "archive 960 rejouee depuis sa position"
  helpers.assertEqual jeu.chaine_960, cfg.chaine, "rejeu depuis le bon depart"
  helpers.assertEqual concat(def.coups!, " "), "e2e4", "coups rejoues"

-- ==========================================================================
-- 8) Aide : le bouton « Regles » suit le MODE (960 ou classique)
-- ==========================================================================
push helpers.runTest "aide 960 : le bouton Regles ouvre le texte 960", ->
  nettoyer!
  o = construire true
  helpers.assertEqual o.def.regles_nom, "chess960", "cle de regles propre au 960"
  faux.UIManager.affichages = {}
  o\action_bouton "regles"
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d, "un widget affiche"
  helpers.assertTrue d.modal, "viewer modal (au-dessus du plateau)"
  helpers.assertEqual d.title, "Règles du Chess 960", "titre des regles 960"
  helpers.assertTrue d.text\find("roque", 1, true) != nil, "le texte parle du roque"
  helpers.assertTrue d.text\find("960 positions", 1, true) != nil, "le texte parle du tirage"
  helpers.assertEqual def.regles_nom, nil, "le def commun reste classique"

push helpers.runTest "aide classique : le bouton Regles garde les regles des echecs", ->
  nettoyer!
  o = construire false
  helpers.assertEqual o.def.regles_nom, nil, "aucune cle de variante"
  faux.UIManager.affichages = {}
  o\action_bouton "regles"
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d, "un widget affiche"
  helpers.assertTrue d.modal, "viewer modal"
  helpers.assertEqual d.title, "Règles des Échecs", "titre classique inchange"
  helpers.assertEqual d.text\find("960", 1, true), nil, "pas de regles 960"

helpers.report results

-- test/test_ui_dialogue.moon
-- Tests des défauts « dialogue de nouvelle partie » (défauts 1 et 2) :
--   - le rappel passé à dialogue_partie.ouvrir est une fonction simple à UN
--     argument (cfg), pas une méthode : il doit transmettre cfg intact à la
--     méthode du plateau (défaut 1) ;
--   - le dialogue est ouvert depuis onShow, donc après l'affichage du plateau,
--     et une seule fois (défaut 2).
-- Les modules KOReader sont remplacés par test/faux_koreader.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
Captures = faux.DialoguePartieCaptures
OthelloModule = require "board_games_othello"
ChessModule = require "board_games_chess"
CheckersModule = require "board_games_checkers"

results = {}
push = (v) -> results[#results + 1] = v

compte = -> #Captures.tous

construire_othello = ->
  o = setmetatable({}, {__index: OthelloModule.Plateau})
  o.config = {machine: false, joueur: 1, niveau: 5}
  o[1] = {{dimen: {x: 0, y: 0, w: 1, h: 1}}}
  o

construire_chess = ->
  c = setmetatable({}, {__index: ChessModule.Plateau})
  c.plateau = {dimen: {x: 0, y: 0, w: 1, h: 1}}
  c.coord_w = 0
  c.coord_h = 0
  c.dialogue_a_ouvrir = true
  c.message = {setText: (->), dimen: {}}
  c

construire_checkers = ->
  c = setmetatable({}, {__index: CheckersModule.CheckersPlugin})
  c.board_size = 10
  c.dialogue_a_ouvrir = true
  c

-- --------------------------------------------------------------------------
-- Défauts 1 et 2 : othello
-- --------------------------------------------------------------------------
push helpers.runTest "othello : onShow ouvre le dialogue une fois, rappel -> config transmise", ->
  n = compte!
  o = construire_othello!
  recu = nil
  o.demarrer_partie = (cfg) => recu = cfg
  helpers.assertEqual compte!, n, "aucun dialogue ouvert avant onShow"
  o\onShow!
  helpers.assertEqual compte!, n + 1, "onShow ouvre le dialogue"
  opts = Captures.dernier
  helpers.assertTrue opts.rappel, "le dialogue fournit un rappel"
  cfg = {machine: true, joueur: 2, niveau: 7}
  -- Appel exactement comme dialogue_partie : fonction simple, un seul argument.
  opts.rappel cfg
  helpers.assertEqual recu, cfg, "demarrer_partie reçoit exactement la config"
  o\onShow!
  helpers.assertEqual compte!, n + 1, "onShow ne rouvre pas le dialogue (drapeau)"

-- --------------------------------------------------------------------------
-- Défauts 1 et 2 : échecs
-- --------------------------------------------------------------------------
push helpers.runTest "échecs : onShow ouvre le dialogue une fois, rappel -> config transmise", ->
  n = compte!
  c = construire_chess!
  recu = nil
  c.appliquer_config = (cfg) => recu = cfg
  helpers.assertEqual compte!, n, "aucun dialogue ouvert avant onShow"
  c\onShow!
  helpers.assertFalse c.dialogue_a_ouvrir, "le drapeau est consommé"
  helpers.assertEqual compte!, n + 1, "onShow ouvre le dialogue"
  opts = Captures.dernier
  cfg = {machine: true, joueur: 1, niveau: 6}
  opts.rappel cfg
  helpers.assertEqual recu, cfg, "appliquer_config reçoit exactement la config"
  c\onShow!
  helpers.assertEqual compte!, n + 1, "onShow ne rouvre pas le dialogue"

-- --------------------------------------------------------------------------
-- Défauts 1 et 2 : dames / checkers
-- --------------------------------------------------------------------------
push helpers.runTest "dames : onShow ouvre le dialogue une fois, rappel -> config + frais", ->
  n = compte!
  c = construire_checkers!
  recu = nil
  c.appliquer_config = (cfg) => recu = cfg
  helpers.assertEqual compte!, n, "aucun dialogue ouvert avant onShow"
  c\onShow!
  helpers.assertFalse c.dialogue_a_ouvrir, "le drapeau est consommé"
  helpers.assertEqual compte!, n + 1, "onShow ouvre le dialogue"
  opts = Captures.dernier
  cfg = {machine: true, joueur: 2, niveau: 4}
  opts.rappel cfg
  helpers.assertEqual recu, cfg, "appliquer_config reçoit exactement la config"
  helpers.assertTrue cfg.frais == true, "le rappel marque la config comme fraîche"
  c\onShow!
  helpers.assertEqual compte!, n + 1, "onShow ne rouvre pas le dialogue"

os.exit 1 if not helpers.report results
print "All tests passed"

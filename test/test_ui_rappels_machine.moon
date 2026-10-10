-- test/test_ui_rappels_machine.moon
-- Tests comportementaux de la classe de défaut « flèche épaisse en rappel »
-- pour le rappel de RÉPONSE DE LA MACHINE.
--
-- `adversaire.moon` et `adversaire_uci.moon` appellent le rappel comme une
-- FONCTION SIMPLE à UN argument (`rappel coup`, boucle UIManager). Avec une
-- flèche épaisse `(coup) => @methode coup`, la fonction dévient
-- `function(self, coup)` : `rappel coup` met le coup dans `self` et
-- `@methode` est appelée sur un nombre -> « attempt to index a number ».
--
-- On remplace `adversaire` par un double dont `reflechir(position, rappel)`
-- appelle `rappel COUP` EXACTEMENT comme l'appelant réel, puis on vérifie que
-- la méthode de réponse du plateau reçoit le coup avec `self` = le plateau.
--
-- Les modules KOReader viennent de test/faux_koreader ; on installe en plus
-- les modules de jeu et d'IA par des doubles. Chaque module d'interface est
-- testé IMMÉDIATEMENT après son require (ils écrivent des variables globales
-- communes qui seraient écrasées par le require suivant).
helpers = require "test.helpers"
faux = require "test.faux_koreader"

-- TopContainer n'est pas dans faux_koreader mais est requis par latrunculorum.
package.loaded["ui/widget/container/topcontainer"] = faux.widget!

results = {}
push = (v) -> results[#results + 1] = v

COUP = 42
COUP_UCI = "e2e4"

-- Double d'adversaire : `reflechir` appelle le rappel en FONCTION SIMPLE.
faux_adv = {
  reflechir: (position, rappel) => rappel COUP
  fermer: => true
  annuler: => true
}
FauxAdversaire = {nouveau: (opts) -> faux_adv}

enregistreur = (recu) ->
  (coup) =>
    recu.self = @
    recu.coup = coup

-- --------------------------------------------------------------------------
-- Othello
-- --------------------------------------------------------------------------
package.loaded["adversaire"] = FauxAdversaire
package.loaded["ai_othello"] = {depuis_plateau: (p, j) -> {}}
package.loaded["bg_othello"] = {plateau: {}, joueur: 1}
OthelloModule = require "board_games_othello"

push helpers.runTest "othello : le rappel machine reçoit le coup (self = plateau)", ->
  o = setmetatable {}, {__index: OthelloModule.Plateau}
  o.config = {niveau: 1}
  o.redessiner = ->
  recu = {}
  o.appliquer_coup_machine = enregistreur recu
  o\jouer_coup_machine!
  helpers.assertEqual recu.self, o, "self = le plateau"
  helpers.assertEqual recu.coup, COUP, "le coup est transmis"

-- --------------------------------------------------------------------------
-- Dames (checkers)
-- --------------------------------------------------------------------------
package.loaded["ai_checkers"] = {depuis_jeu: (g) -> {}}
CheckersModule = require "board_games_checkers"

push helpers.runTest "dames : le rappel machine reçoit le coup (self = plateau)", ->
  c = setmetatable {}, {__index: CheckersModule.CheckersPlugin}
  c.game = {}
  c.config = {niveau: 1, machine: true}
  c.hints_button = {setText: (->)}
  c.draw_board = ->
  recu = {}
  c.appliquer_coup_machine = enregistreur recu
  c\jouer_coup_machine!
  helpers.assertEqual recu.self, c, "self = le plateau"
  helpers.assertEqual recu.coup, COUP, "le coup est transmis"

-- --------------------------------------------------------------------------
-- Latrunculorum
--
-- Depuis la migration sur bg_plateau, la reponse machine est portee par la
-- base : `jouer_coup_machine` passe a l'adversaire le rappel
-- `(coup) -> @appliquer_coup_machine coup` (fleche fine, sans injection de
-- self). On verifie que le `def.appliquer_coup_machine` recoit bien le coup
-- comme PREMIER argument (le bug d'une fleche epaisse le decalerait dans self).
-- --------------------------------------------------------------------------
LatrunculorumModule = require "board_games_latrunculorum"
Historique = require("bg_historique").Historique

push helpers.runTest "latrunculorum : le rappel machine reçoit le coup (base -> def)", ->
  recu = {}
  deflatr = LatrunculorumModule.def
  orig_controleur = deflatr.controleur
  orig_appliquer = deflatr.appliquer_coup_machine
  deflatr.controleur = (niveau, delai) -> faux_adv
  deflatr.appliquer_coup_machine = (coup, position) ->
    recu.coup = coup
    recu.position = position
    true
  l = setmetatable {}, {__index: LatrunculorumModule.Plateau}
  l.def = deflatr
  l.config = {machine: true, joueur: 2, niveau: 1, delai: 0.3}
  l.historique = Historique.nouveau!
  l.sauver = -> true
  l._maj_barre = -> true
  l.redessiner = -> true
  l.tour = -> true
  l\jouer_coup_machine!
  helpers.assertEqual recu.coup, COUP, "le coup est transmis au def"
  helpers.assertTrue recu.position != nil, "la position est transmise"
  deflatr.controleur = orig_controleur
  deflatr.appliquer_coup_machine = orig_appliquer

-- --------------------------------------------------------------------------
-- Échecs (le rappel reçoit le coup UCI)
-- --------------------------------------------------------------------------
package.loaded["bg_echecs"] = {joueur: 1, a_promouvoir: false}
ChessModule = require "board_games_chess"

push helpers.runTest "échecs : le rappel machine reçoit le coup UCI (self = plateau)", ->
  ch = setmetatable {}, {__index: ChessModule.Plateau}
  ch.machine = true
  ch.couleur_machine = 1
  ch.reflexion = false
  ch.coups_uci = {}
  ch.message = {setText: (->), dimen: {}}
  ch.adversaire = {
    disponible: => true
    reflechir: (position, rappel) => rappel COUP_UCI
  }
  recu = {}
  ch.reponse_machine = enregistreur recu
  ch\jouer_machine!
  helpers.assertEqual recu.self, ch, "self = le plateau"
  helpers.assertEqual recu.coup, COUP_UCI, "le coup UCI est transmis"

os.exit 1 if not helpers.report results
print "All tests passed"

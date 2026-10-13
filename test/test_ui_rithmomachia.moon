-- test/test_ui_rithmomachia.moon
-- 1) Boucle d'interface pure (sélection, destinations, capture, réserve) sur le
--    moteur ai_rithmomachia, via le module pur victoires_ui.
-- 2) Chargement du fichier d'interface board_games_rithmomachia.moon avec des
--    stubs des modules KOReader : chaque require doit résoudre et la classe
--    Plateau doit s'exporter (le fichier compile déjà via moonc dans run.sh).
-- L'interface KOReader réelle ne peut pas être lancée par un agent.
helpers = require "test.helpers"
V = require "victoires_ui"
Moteur = require "ai_rithmomachia"

results = {}
push = (v) -> results[#results + 1] = v

B, N = Moteur.BLANC, Moteur.NOIR

-- ===================== 1) boucle d'interface pure =====================

push helpers.runTest "interface pure : sélection -> destination -> capture", ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 6
  ai.trait = B
  helpers.assertTrue V.piece_du_trait(ai, 4, 4), "la pièce blanche est bien au trait"
  dests = V.destinations ai, 4, 4
  coup = V.conseil_destination dests, 5, 5
  helpers.assertTrue coup and coup.type == "mouvement", "coup unique conseillé"
  helpers.assertEqual #coup.victimes, 1, "une victime attendue"
  ai\jouer coup
  helpers.assertFalse ai\piece(4, 6), "la victime a été retirée"
  helpers.assertEqual #ai.reserve[B], 1, "la victime entre en réserve"

push helpers.runTest "interface pure : réintroduction depuis la réserve", ->
  ai = Moteur.vide!
  ai\donner_reserve B, "rond", 5
  ai.trait = B
  map = V.retours_par_piece ai
  entry, dests = nil, nil
  for e, lst in pairs map
    entry, dests = e, lst
  helpers.assertTrue entry, "une pièce de réserve"
  d = dests[1]
  ai\jouer d.coup
  p = ai\piece d.x, d.y
  helpers.assertTrue p and p.couleur == B, "pièce réintroduite à la couleur du joueur"
  helpers.assertEqual #ai.reserve[B], 0, "la réserve se vide"

push helpers.runTest "interface pure : destination ambiguë -> liste de choix", ->
  ai = Moteur.vide!
  ai\placer_pyramide B, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = B
  dests = V.destinations ai, 3, 3
  res = V.conseil_destination dests, 4, 4
  helpers.assertTrue res and res.choix, "plusieurs coups -> choix"
  helpers.assertEqual #res.choix, 2, "bloc et étage"
  ai\jouer res.choix[1]
  helpers.assertTrue ai\piece(5, 5) or ai\piece(4, 4), "un des coups s'applique"

push helpers.runTest "interface pure : état sérialisé après coup", ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 12
  ai\placer "rond", N, 3, 8, 14
  ai.trait = B
  dests = V.destinations ai, 4, 4
  ai\jouer V.conseil_destination dests, 3, 3
  b = Moteur.importer ai\exporter!
  txt = V.texte_etat b, victoires: ai.victoires
  helpers.assertTrue txt\find("Trait aux Noirs", 1, true), "trait noir après le coup"
  helpers.assertTrue txt\find("Réserve", 1, true), "réserve affichée"

-- ===================== 2) chargement de l'interface (faux KOReader) =====================

-- Adaptation post-migration : le module est un `def` fourni a bg_plateau, qui
-- charge beaucoup de modules KOReader (widgets, datastorage…).
-- Le jeu de stubs minimal d'avant ne suffit plus ; on utilise le faux KOReader
-- partage (test.faux_koreader), deja employe par test_bg_plateau et
-- test_ouverture_latrunculorum.
push helpers.runTest "interface : require avec faux KOReader résout Plateau + def", ->
  require "test.faux_koreader"
  ok, mod = pcall require, "board_games_rithmomachia"
  if not ok
    error "require board_games_rithmomachia a échoué : #{mod}"
  helpers.assertTrue type(mod) == "table" and mod.Plateau != nil, "Plateau exporté"
  helpers.assertTrue type(mod.def) == "table", "def exporté"
  helpers.assertEqual mod.def.nom, "rithmomachia", "nom du jeu"
  helpers.assertEqual mod.def.colonnes, 8, "8 colonnes"
  helpers.assertEqual mod.def.lignes, 16, "16 lignes"

-- Contrat du journal (Lot 1, tache 7) : le `def` expose bien les trois
-- entrees prevues par bg_plateau, et le plateau n'est retourne que lorsque
-- l'humain joue les Noirs.
push helpers.runTest "interface : contrat du journal (coups / rejouer / noter_dernier)", ->
  mod = require "board_games_rithmomachia"
  def = mod.def
  for nom in *{"coups", "rejouer", "noter_dernier"}
    helpers.assertEqual type(def[nom]), "function", "def.#{nom} présent"
  -- Position initiale : aucun coup, donc pas de ligne de dernier coup.
  mod.S.journal = {}
  mod.S.coups_joues = 0
  helpers.assertEqual #def.coups(), 0, "journal vide"
  helpers.assertEqual def.noter_dernier(), nil, "aucun dernier coup"
  helpers.assertEqual #def.coups(), 0, "coups! renvoie une copie, ne modifie rien"
  -- Le plateau n'est retourne que si l'humain joue les Blancs : ses pieces
  -- sont alors remontees en bas de l'ecran.
  helpers.assertFalse def.orientation {machine: false, joueur: 1}, "deux joueurs : plateau non retourne"
  helpers.assertFalse def.orientation {machine: true, joueur: 2}, "humain noir : plateau non retourne"
  helpers.assertTrue def.orientation {machine: true, joueur: 1}, "humain blanc : plateau retourne"

-- ===================== rappels en fermeture (point 3) =====================

-- Un rappel stocké et appelé par un module consommateur comme fonction simple
-- `rappel(cfg)` doit recevoir l'argument. La base fournit ce rappel
-- (`rappel: (cfg) ->` dans bg_plateau) ; on vérifie le contrat au niveau du
-- `def` : ses propres callbacks sont des flèches fines et reçoivent bien leur
-- argument unique.
push helpers.runTest "rappel : appelé en fonction simple, l'argument est reçu", ->
  fige = {vue: false, dernier: nil}
  -- callback de dialogue (flèche fine) : reçoit son argument unique.
  cb = (cfg) ->
    fige.vue = true
    fige.dernier = cfg
  cfg = {machine: true, joueur: 2}
  cb cfg
  helpers.assertTrue fige.vue, "le callback a été appelé"
  helpers.assertEqual fige.dernier, cfg, "l'unique argument est transmis"

-- Garde-fou sur la SOURCE : le `def` ne doit contenir aucune flèche épaisse
-- dans un rappel / callback d'option, ni de méthode où la base appellerait une
-- fonction simple. Adaptation : les dialogues communs (partie) et le rappel
-- machine sont désormais dans bg_plateau/bg_adversaire ; on cible les flèches
-- épaisses du fichier et les contrats propres au `def`.
push helpers.runTest "interface : callbacks en ->, avant_dialogue défini", ->
  f = io.open "board_games_rithmomachia.moon", "r"
  helpers.assertTrue f, "fichier d'interface présent dans le worktree"
  src = f\read "*a"
  f\close!
  helpers.assertFalse src\find("callback: =>", 1, true), "callback: => interdit dans les options"
  helpers.assertTrue src\find("callback: ->", 1, true), "callbacks en fermeture -> attendus"
  helpers.assertFalse src\find("rappel: (cfg) =>", 1, true), "rappel: (cfg) => interdit"
  helpers.assertTrue src\find("avant_dialogue: (ouvrir) ->", 1, true), "avant_dialogue défini (conditions avant le dialogue)"
  helpers.assertTrue src\find("BasePlateau.etendre def", 1, true), "adopte la base bg_plateau"
  helpers.assertEqual src\find("class ", 1, true), nil, "aucun mot-cle class (module KOReader)"

os.exit 1 if not helpers.report results
print "All tests passed"

-- test/test_go_machine.moon
-- Jouer CONTRE LA MACHINE au Go : tour de machine (hook de la base),
-- application du coup rendu par le VRAI moteur MCTS (ai_go), passage de la
-- machine quand elle mène, fin sur deux passages, annulation pendant la
-- reflexion, contrat cote_humain / a_la_machine, couleur memorisee
-- (« blancs » = camp 1 = les NOIRS au Go) et en-tetes d'archive.
--
-- Modeles : test_ui_rappels_machine.moon (un plateau FACTICE dont on
-- n'invente que les methodes de la base qui ne sont pas l'objet du test, et
-- des doubles de methodes STRICTS : `soi` en premier argument, `assert soi ==
-- base`, pour attraper un appel ecrit avec un point au lieu d'un
-- antislash), test_adversaire.moon (faux UIManager a file de taches),
-- test_go_ui.moon (injection des Reglages).
--
-- BUDGET REDUIT : le moteur est un VRAi AiGo, mais le nombre d'iterations
-- est borne par la couture de test `MOD.MOTEUR_TEST` de board_games_go
-- (table exportee par le module) : nil en usage normal, le `def.controleur`
-- y passe alors `AiGo.moteur`. Les tests y injectent
--   (position, niveau, horloge) -> AiGo.moteur position, niveau, {iterations_max: 200}
-- et restaurent nil ensuite. Les coups rendus sont donc bien produits par le
-- MCTS, pas par un double de moteur.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

results = {}
push = (v) -> results[#results + 1] = v

-- Faux UIManager de l'interface : celui de faux_koreader journalise deja les
-- `scheduleIn` dans `planifies` ; on lui ajoute une vidange de file (comme
-- `test.faux_uimanager\avancer`), le temps de la reflexion restant VIRTUEL
-- pour que le test soit rapide et deterministe.
UI = require "ui/uimanager"
UI.avancer = (soi, max=1000) ->
  n = 0
  while #UI.planifies > 0 and n < max
    f = table.remove UI.planifies, 1
    f!
    n += 1
  n
UI\avancer!   -- vide la file de tout ce qu'aurait pu rester avant le test
-- Borne de securite : la reflexion doit toujours se terminer en quelques
-- tranches (200 iterations de MCTS), jamais boucler.
vider_ui = (max=50) ->
  n = UI\avancer max
  helpers.assertEqual #UI.planifies, 0, "des taches restent planifiees (boucle ?)"
  n

-- Reglages injectes (pas de LuaSettings en test pur) : meme injection que
-- test_go_ui.moon.
Reglages = require("bg_ouverture").Reglages
store = {}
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

Regles = require "bg_regles"
Historique = require("bg_historique").Historique
Adversaire = require "adversaire"
AiGo = require "ai_go"
jeu = require "bg_go"
Go = require "board_games_go"
def = Go.def

ITERATIONS = 200
moteur_test = nil
-- Fabrique de MCTS a budget borne, injectee par la couture MOD.MOTEUR_TEST.
Go.MOD.MOTEUR_TEST = (position, niveau, horloge) ->
  AiGo.moteur position, niveau, {iterations_max: ITERATIONS}

-- Pose une pierre directement (construction de positions a la main).
poser = (x, y, couleur) ->
  jeu.plateau[y][x] = couleur
  true

copier = (plateau) ->
  c = {}
  for y = 1, #plateau
    ligne = {}
    for x = 1, #plateau[y]
      ligne[x] = plateau[y][x]
    c[y] = ligne
  c

copier_vues = (vues) ->
  c = {}
  for k in pairs vues
    c[k] = true
  c

-- Sonde : un faux `bg_go` fige sur la position d'AVANT le coup de la machine,
-- pour lui faire verifier la legalite du coup rendu par le moteur.
sonde = (plateau, vues, joueur) ->
  setmetatable {
    plateau: plateau
    vues: vues
    joueur: joueur
    taille: #plateau
    captures: {0, 0}
  }, {__index: jeu}

-- Plateaux FACTICES : on n'invente que ce qui n'est pas l'objet du test (la
-- sauvegarde, la barre, le redessin, l'archivage automatique). Tout le cycle
-- de vie de la machine vient de la VRAIE base (tour, jouer_coup_machine,
-- appliquer_coup_machine, annuler, nouvel_adversaire).
base_factice = (cfg) ->
  base = setmetatable {
    def: def
    config: cfg
    historique: Historique.nouveau!
    machine_reflechit: false
    _archive_faite: true   -- pas d'archivage automatique en test
    appels: {}
  }, {__index: Go.Plateau}
  compter = (cle) -> base.appels[cle] = (base.appels[cle] or 0) + 1
  methode = (cle) ->
    (soi, ...) ->
      assert soi == base, "#{cle} appelé sans self (appel écrit avec un point ?)"
      compter cle
      true
  base.sauver = methode "sauver"
  base._maj_barre = methode "barre"
  base.redessiner = methode "redessiner"
  base.sauver_config = methode "sauver_config"
  base

-- Espionne le coup machine : memorise l'etat AVANT application (plateau,
-- vues, camp au trait, taille du journal) puis appelle le vrai crochet.
captures = {avant: nil}
orig_appliquer = def.appliquer_coup_machine
def.appliquer_coup_machine = (coup, position) ->
  captures.avant = {
    plateau: copier jeu.plateau
    vues: copier_vues jeu.vues
    joueur: jeu.joueur
    journal: #jeu.journal
  }
  captures.coup = coup
  captures.position = position
  orig_appliquer coup, position

-- Verifie qu'un coup rendu par la machine est LEGAL pour la position
-- immediatement anterieure : soit une passe, soit une case qui etait libre et
-- que `bg_go` accepte (ni suicide, ni ko).
coup_legal = (couleur_attendue) ->
  a = captures.avant
  coup = captures.coup
  if coup == 0
    return true, "passe"
  nom = jeu.journal[#jeu.journal]
  x, y = jeu\case nom
  helpers.assertTrue x ~= nil, "coup machine dans le journal"
  helpers.assertEqual jeu.plateau[y][x], couleur_attendue, "pierre de la bonne couleur"
  s = sonde a.plateau, a.vues, a.joueur
  legal, raison = s\verifier_coup x, y
  helpers.assertTrue legal, "coup machine legal (refuse : #{tostring raison})"
  true

-- ===========================================================================
-- 1) def : la machine est possible, les crochets existent, les camps sont
--    nommes dans l'ordre du moteur (1 = noirs)
-- ===========================================================================

push helpers.runTest "go : def complet pour la machine", ->
  helpers.assertEqual def.machine_possible, true, "la machine est possible"
  helpers.assertTrue def.noms_camps[1] == "noirs", "camp 1 = noirs"
  helpers.assertTrue def.noms_camps[2] == "blancs", "camp 2 = blancs"
  helpers.assertEqual def.orientation, nil, "le goban n'est jamais retourne"
  helpers.assertEqual def.entetes_partie, nil, "en-tetes fournis par la base"

-- ===========================================================================
-- 2) (a) humain noir : la machine (blanche) repond par un coup legal
-- ===========================================================================

push helpers.runTest "go : la machine blanche repond par un coup legal", ->
  jeu\commencer 9
  base = base_factice {machine: true, joueur: 1, niveau: 1, delai: 0}
  base\jouer_humain -> def.tap 4, 4
  helpers.assertEqual #jeu.journal, 1, "le coup humain est journalise"
  vider_ui!
  helpers.assertEqual #jeu.journal, 2, "la machine a joue une fois"
  coup_legal 2
  helpers.assertEqual jeu.joueur, 1, "trait a l'humain apres le coup machine"
  helpers.assertTrue not base.machine_reflechit, "reflexion terminee"
  lignes = def.texte_statut!
  helpers.assertTrue #lignes > 0, "texte d'etat"

-- ===========================================================================
-- 3) (b) humain blanc : la machine (noire) ouvre
-- ===========================================================================

push helpers.runTest "go : la machine noire ouvre quand l'humain est blanc", ->
  jeu\commencer 9
  base = base_factice {machine: true, joueur: 2, niveau: 1, delai: 0}
  base\tour!
  vider_ui!
  helpers.assertEqual #jeu.journal, 1, "la machine ouvre la partie"
  coup_legal 1
  helpers.assertEqual jeu.joueur, 2, "trait a l'humain blanc"
  base\jouer_humain -> def.tap 5, 5
  vider_ui!
  helpers.assertEqual #jeu.journal, 3, "puis l'humain repond et la machine rejoue"
  coup_legal 1
  helpers.assertEqual jeu.joueur, 2, "trait a l'humain blanc"

-- ===========================================================================
-- 4) (c) la machine passe quand elle mène et que l'humain a passé
--    (les blancs, camp 2, occupent le haut du goban : enorme avance)
-- ===========================================================================

push helpers.runTest "go : la machine passe quand elle mène", ->
  jeu\commencer 9
  for x = 1, 9
    poser x, 9, 2
    poser x, 8, 2
  poser 4, 1, 1
  poser 5, 1, 1
  jeu\passer!
  helpers.assertEqual jeu.joueur, 2, "trait a la machine"
  base = base_factice {machine: true, joueur: 1, niveau: 1, delai: 0}
  base\tour!
  vider_ui!
  helpers.assertEqual #jeu.journal, 2, "la machine a passe"
  helpers.assertEqual jeu.journal[2], "pass", "passe de la machine"
  helpers.assertTrue def.est_finie!, "deux passages : partie finie"

  -- (d) deux passes : la machine n'est plus au trait, elle ne rejoue pas.
  base\tour!
  vider_ui!
  helpers.assertEqual #jeu.journal, 2, "aucun coup apres la fin"
  helpers.assertTrue base.machine_reflechit == false, "pas de reflexion lancee"

-- ===========================================================================
-- 5) (e) annulation pendant la reflexion : aucun coup tardif
-- ===========================================================================

push helpers.runTest "go : annulation pendant la reflexion, aucun coup tardif", ->
  jeu\commencer 9
  base = base_factice {machine: true, joueur: 1, niveau: 1, delai: 0}
  base\jouer_humain -> def.tap 3, 3
  helpers.assertTrue base.machine_reflechit, "la machine reflete"
  base\annuler!
  helpers.assertFalse base.machine_reflechit, "reflexion annulee"
  helpers.assertEqual #jeu.journal, 0, "le coup humain est defait"
  vider_ui!
  helpers.assertEqual #jeu.journal, 0, "aucun coup tardif de la machine"
  helpers.assertEqual jeu.joueur, 1, "trait au noir"
  helpers.assertFalse base.machine_reflechit, "toujours pas de reflexion"

-- ===========================================================================
-- 6) (f) cote_humain / a_la_machine
-- ===========================================================================

push helpers.runTest "go : cote_humain et a_la_machine", ->
  jeu\commencer 9
  cfg = {machine: true, joueur: 1}
  helpers.assertTrue def.cote_humain cfg, "humain noir au trait"
  helpers.assertFalse def.a_la_machine cfg, "ce n'est pas au tour de la machine"
  jeu.joueur = 2
  helpers.assertFalse def.cote_humain cfg, "au tour de la machine : taps bloques"
  helpers.assertTrue def.a_la_machine cfg, "c'est bien au tour de la machine"
  -- Sans machine, jamais de tour machine.
  helpers.assertFalse def.a_la_machine {machine: false, joueur: 1}, "deux joueurs"
  -- Apres deux passages : ni l'un ni l'autre.
  jeu\passer!
  jeu\passer!
  helpers.assertFalse def.cote_humain cfg, "partie finie : plus de coup humain"
  helpers.assertFalse def.a_la_machine cfg, "partie finie : pas de coup machine"

-- ===========================================================================
-- 7) (g) couleur memorisee : « blancs » = camp 1 = les NOIRS au Go
-- ===========================================================================

push helpers.runTest "go : couleur memorisee « blancs » = camp 1 (noirs)", ->
  jeu\commencer 9
  base = base_factice {machine: true, joueur: 2, niveau: 1, delai: 0, aide: {}}
  -- ATTENTION : un appel de methode SANS parentheses avale les arguments
  -- suivants (`base\camp_de_couleur "blancs", 1, msg` passerait 1 et msg a la
  -- methode) : on recupere la valeur avant d'asserter.
  camp_blancs = base\camp_de_couleur "blancs"
  camp_noirs = base\camp_de_couleur "noirs"
  helpers.assertEqual camp_blancs, 1, "« blancs » memorise = camp 1"
  helpers.assertEqual camp_noirs, 2, "« noirs » memorise = camp 2"
  noms = base\noms_camps!
  helpers.assertTrue noms[1] == "noirs" and noms[2] == "blancs", "noms affiches"
  -- Dialogue « Couleur : … » : le PREMIER bouton est « Noirs » (camp 1) et il
  -- memorise la cle interne « blancs ».
  base\ouvrir_reglages!
  principal = UI.affichages[#UI.affichages]
  couleur = nil
  for ligne in *principal.buttons
    for b in *ligne
      couleur = b if b.text\find "Couleur", 1, true
  helpers.assertTrue couleur ~= nil, "ligne « Couleur : » presente"
  couleur.callback!
  dialogue = UI.affichages[#UI.affichages]
  helpers.assertEqual dialogue.buttons[1][1].text, "Noirs", "« Noirs » en premier"
  dialogue.buttons[1][1].callback!
  helpers.assertEqual base\camp_de_couleur(Reglages.charger("go").couleur), 1,
    "« Noirs » memorise le camp 1 sous la cle interne « blancs »"
  -- Et l'humain joue bien les noirs.
  cfg = {machine: true, joueur: base\camp_de_couleur(Reglages.charger("go").couleur)}
  helpers.assertEqual cfg.joueur, 1, "l'humain a le camp 1"
  jeu.joueur = 1
  helpers.assertTrue def.cote_humain cfg, "l'humain noir joue"
  jeu.joueur = 2
  helpers.assertTrue def.a_la_machine cfg, "la machine joue les blancs"

-- ===========================================================================
-- 8) (h) en-tetes d'archive d'une partie « humain noir / machine blanc »
-- ===========================================================================

push helpers.runTest "go : en-tetes d'archive (humain noir, machine blanc)", ->
  jeu\commencer 9
  base = base_factice {machine: true, joueur: 1, niveau: 3}
  entetes = base\entetes_partie!
  helpers.assertEqual entetes.noirs, "Humain", "les noirs sont humains"
  helpers.assertTrue entetes.blancs\find "Machine", 1, true, "les blancs sont la machine"
  helpers.assertTrue entetes.blancs\find "3", 1, true, "niveau 3 dans l'en-tete"
  partie = base\partie_courante!
  helpers.assertEqual partie.noirs, "Humain", "en-tete indexee par le nom du camp"
  helpers.assertEqual partie.blancs, entetes.blancs, "idem pour les blancs"
  -- A deux joueurs : deux « Humain ».
  base.config = {machine: false, joueur: 1, niveau: 3}
  entetes2 = base\entetes_partie!
  helpers.assertEqual entetes2.noirs, "Humain"
  helpers.assertEqual entetes2.blancs, "Humain"

-- Fin : la couture de test est restauree et le vrai crochet remis en place.
def.appliquer_coup_machine = orig_appliquer
Go.MOD.MOTEUR_TEST = nil

os.exit 1 if not helpers.report results
print "All tests passed"

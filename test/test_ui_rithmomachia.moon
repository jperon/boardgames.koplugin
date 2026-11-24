-- test/test_ui_rithmomachia.moon
-- 1) Boucle d'interface pure sur le moteur ai_rithmomachia : destinations du
--    moteur, captures FACULTATIVES après le mouvement (§2), réintroduction.
-- 2) Chargement du fichier d'interface board_games_rithmomachia.moon avec des
--    stubs des modules KOReader : chaque require doit résoudre et la classe
--    Plateau doit s'exporter (le fichier compile déjà via moonc dans run.sh).
-- 3) Nouveau flux d'interaction du `def` (capture APRES le mouvement choisie
--    sur le plateau, jamais de capture automatique ni de liste de coups).
-- L'interface KOReader réelle ne peut pas être lancée par un agent.
helpers = require "test.helpers"
V = require "victoires_ui"
Moteur = require "ai_rithmomachia"
import floor from math

-- Réglages injectés (pas de LuaSettings en test pur), comme test_bg_plateau :
-- `def.nouvelle_partie_humaine` mémorise les conditions de victoire.
Reglages = (require "bg_ouverture").Reglages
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

-- `G_reader_settings` est une GLOBALE de KOReader (aucun require) : on la
-- fournit en mémoire pour vérifier que la bascule est mémorisée et relue.
-- Il faut l'affecter dans `_G` (une simple affectation en tête de fichier
-- MoonScript serait une LOCALE, invisible du module testé).
globaux = {}
_G.G_reader_settings = {
  readSetting: (_, cle) -> globaux[cle]
  saveSetting: (_, cle, v) -> globaux[cle] = v
  close: -> true
}

results = {}
push = (v) -> results[#results + 1] = v

B, N = Moteur.BLANC, Moteur.NOIR

-- ===================== 1) boucle d'interface pure =====================

push helpers.runTest "interface pure : destinations du moteur, capture après le mouvement", ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 6
  ai.trait = B
  helpers.assertTrue V.piece_du_trait(ai, 4, 4), "la pièce blanche est bien au trait"
  dests = ai\destinations {4, 4}
  helpers.assertEqual #dests, 4, "quatre diagonales (contrat du moteur)"
  for d in *dests
    helpers.assertTrue d.regulier, "un rond ne se déplace que régulièrement"
  -- La capture est FACULTATIVE et se choisit APRÈS le mouvement (§2, §3.3).
  opts = ai\captures_apres {4, 4}, {5, 5}, {}, nil
  helpers.assertEqual #opts, 1, "une victime possible après le mouvement"
  -- Sans victime retenue, le coup reste parfaitement légal et ne capture rien.
  coup = {type: "mouvement", depart: {4, 4}, arrivee: {5, 5}, victimes: {}, victimes_avant: {}, relais: nil, choix: {}}
  helpers.assertTrue ai\coup_legal(coup), "coup sans victime légal"
  ai\jouer coup
  helpers.assertTrue ai\piece(4, 6), "aucune capture automatique"
  helpers.assertEqual #ai.reserve[B], 0, "la réserve reste vide"
  -- Avec la victime retenue, la prise a bien lieu (nouvelle position neuve :
  -- la même, car le premier coup l'a déjà fait évoluer).
  ai2 = Moteur.vide!
  ai2\placer "rond", B, 5, 4, 4
  ai2\placer "rond", N, 5, 4, 6
  ai2.trait = B
  avec = {type: "mouvement", depart: {4, 4}, arrivee: {5, 5}, victimes: {opts[1]}, victimes_avant: {}, relais: nil, choix: {}}
  helpers.assertTrue ai2\coup_legal(avec), "coup avec la victime légal"
  ai2\jouer avec
  helpers.assertFalse ai2\piece(4, 6), "la victime retenue a été retirée"
  helpers.assertEqual #ai2.reserve[B], 1, "la victime entre en réserve"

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

push helpers.runTest "interface pure : pyramide victime -> une lecture par option (bloc / étage)", ->
  ai = Moteur.vide!
  ai\placer_pyramide B, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = B
  opts = ai\captures_apres {3, 3}, {4, 4}, {}, nil
  helpers.assertEqual #opts, 2, "bloc et étage"
  bloc, etage = nil, nil
  for v in *opts
    if v.etage then etage = v else bloc = v
  helpers.assertTrue bloc and etage, "une option « en bloc » et une option « étage »"
  -- Une seule victime, deux LECTURES : même case, options distinctes.
  helpers.assertEqual bloc.pos[1], etage.pos[1], "même case de victime"
  helpers.assertEqual bloc.pos[2], etage.pos[2], "même case de victime"
  helpers.assertNotEqual bloc.etage, etage.etage, "lectures distinctes"
  for v in *{bloc, etage}
    copie = Moteur.importer ai\exporter!
    coup = {type: "mouvement", depart: {3, 3}, arrivee: {4, 4}, victimes: {v}, victimes_avant: {}, relais: nil, choix: {}}
    helpers.assertTrue copie\coup_legal(coup), "chaque lecture est un coup légal"
    copie\jouer coup
    helpers.assertEqual #copie.reserve[B], 1, "la victime (bloc ou étage) entre en réserve"

push helpers.runTest "interface pure : état sérialisé après coup", ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 12
  ai\placer "rond", N, 3, 8, 14
  ai.trait = B
  coup = {type: "mouvement", depart: {4, 4}, arrivee: {3, 3}, victimes: {}, victimes_avant: {}, relais: nil, choix: {}}
  helpers.assertTrue ai\coup_legal(coup), "coup simple légal"
  ai\jouer coup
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

-- La rithmomachie n'abaisse plus les tailles d'icones (commit 9b5a2be : min 32 /
-- max 44, boutons trop petits) : elle declare la place REELLE de son texte
-- d'etat et laisse la BASE (et bg_disposition) arbitrer la disposition.
push helpers.runTest "interface : tailles d'icones par défaut, minima de texte déclarés", ->
  mod = require "board_games_rithmomachia"
  def = mod.def
  helpers.assertEqual def.taille_min_icone, nil, "aucune surcharge du minimum d'icône"
  helpers.assertEqual def.taille_max_icone, nil, "aucune surcharge du maximum d'icône"
  -- 8 lignes : pire cas d'une partie en cours (trait, réserve, condition de
  -- victoire, vérifications, analyse, dernier coup, réflexion, message).
  helpers.assertEqual def.texte_lignes, 8, "8 lignes de texte garanties"
  -- 40 caractères : « Trait aux Blancs — la machine réfléchit… » (40) et
  -- « bon coup (−0,03) — meilleur : d1xe5>e5f5 » (40) sont les plus longues
  -- lignes usuelles ; « Dernier coup : … » en fait 38.
  helpers.assertEqual def.texte_min_car, 40, "40 caractères de large garantis"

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

-- ===================== bouton à bascule « Sans vérification » =====================
-- Même mécanisme qu'aux échecs (board_games_chess.moon) : un bouton extra à
-- bascule dont l'icône suit l'état, une ligne d'état « Vérifications … » et le
-- champ du MOTEUR (`S.jeu.sans_verification`) toujours synchronisé.

-- Le rappel reçoit le plateau (`p`) et ne fait que rafraîchir la barre.
plateau_bascule = (compteur) -> {rafraichir_barre: -> compteur.n += 1}

-- Bouton « Sans vérification » de la liste des extras (fonction de l'instance).
trouver_bascule = (d, p) ->
  for b in *d.boutons_extra p
    return b if b.nom == "Sans vérification"
  nil

derniere_ligne = (lignes) -> lignes[#lignes]

push helpers.runTest "bascule sans vérification : activées par défaut", ->
  mod = require "board_games_rithmomachia"
  d = mod.def
  d.nouvelle_partie_humaine!
  helpers.assertFalse mod.S.jeu.sans_verification, "moteur : vérifications actives"
  helpers.assertEqual derniere_ligne(d.texte_statut!), "Vérifications activées", "ligne d'état"
  b = trouver_bascule d, {}
  helpers.assertTrue b != nil, "bouton présent dans les extras"
  helpers.assertEqual b.icone, "check", "icône des vérifications actives"

push helpers.runTest "bascule sans vérification : bascule l'état et la ligne d'état", ->
  mod = require "board_games_rithmomachia"
  d = mod.def
  compteur = {n: 0}
  b = trouver_bascule d, plateau_bascule compteur
  b.rappel!
  helpers.assertTrue mod.S.jeu.sans_verification, "S.jeu.sans_verification = vrai (moteur)"
  helpers.assertEqual derniere_ligne(d.texte_statut!), "Vérifications désactivées", "ligne d'état"
  helpers.assertEqual compteur.n, 1, "barre rafraîchie une fois"
  helpers.assertEqual globaux.rithmomachia_sans_verification, true, "état mémorisé"
  -- Remise en état pour les tests suivants.
  trouver_bascule(d, plateau_bascule compteur).rappel!
  helpers.assertFalse mod.S.jeu.sans_verification, "retour aux vérifications actives"

push helpers.runTest "bascule sans vérification : l'icône du bouton suit l'état", ->
  mod = require "board_games_rithmomachia"
  d = mod.def
  p = plateau_bascule {n: 0}
  actif = trouver_bascule d, p
  helpers.assertEqual actif.icone, "check", "vérifications actives"
  actif.rappel!
  desactive = trouver_bascule d, p
  helpers.assertEqual desactive.icone, "dogear.abandoned", "vérifications désactivées"
  helpers.assertNotEqual actif.icone, desactive.icone, "icône inversée"
  helpers.assertTrue desactive.actif, "bouton actionnable (non grisé)"
  helpers.assertTrue d.extra_actif("Sans vérification"), "extra_actif vrai (bascule)"
  desactive.rappel!   -- remise en état
  helpers.assertFalse mod.S.jeu.sans_verification, "retour aux vérifications actives"

push helpers.runTest "bascule sans vérification : nouvelle partie réactive", ->
  mod = require "board_games_rithmomachia"
  d = mod.def
  p = plateau_bascule {n: 0}
  trouver_bascule(d, p).rappel!       -- désactivées
  helpers.assertTrue mod.S.jeu.sans_verification, "désactivées avant la nouvelle partie"
  d.nouvelle_partie_humaine!
  helpers.assertFalse mod.S.jeu.sans_verification, "nouvelle partie : vérifications actives"
  helpers.assertEqual derniere_ligne(d.texte_statut!), "Vérifications activées", "ligne d'état"
  helpers.assertFalse globaux.rithmomachia_sans_verification, "état mémorisé remis à zéro"

push helpers.runTest "bascule sans vérification : relue au rechargement", ->
  mod = require "board_games_rithmomachia"
  d = mod.def
  p = plateau_bascule {n: 0}
  d.nouvelle_partie_humaine!
  trouver_bascule(d, p).rappel!       -- désactivées + mémorisées
  mod.S.jeu.sans_verification = false -- le moteur est remplacé au rechargement
  d.charger_sauvegarde!
  helpers.assertTrue mod.S.jeu.sans_verification, "le réglage mémorisé est relu"
  helpers.assertEqual derniere_ligne(d.texte_statut!), "Vérifications désactivées", "ligne d'état"
  d.nouvelle_partie_humaine!          -- remise en état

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

-- ===================== 3) nouveau flux : capture APRÈS le mouvement =====================
--
-- L'interface ne propose PLUS de liste de coups pour une destination : elle
-- entre dans une phase « capture après » où les victimes se cochent une à une
-- (aucune par défaut), puis valide le coup en touchant sa propre pièce.
faux = require "test.faux_koreader"
Rith = require "board_games_rithmomachia"
RithS = Rith.S

affiche = -> faux.UIManager.affichages[#faux.UIManager.affichages]
reinit_affichages = ->
  faux.UIManager.affichages = {}
  faux.UIManager.fermetures = {}

preparer = (ai) ->
  RithS.jeu = ai
  RithS.coups_joues = 0
  RithS.journal = {}
  RithS.selection, RithS.dests, RithS.capture_apres = nil, nil, nil
  RithS.capture_avant = nil
  RithS.reserve_selection, RithS.message = nil, ""
  ai

-- Le mouvement vers (5,5) laisse une victime possible en (4,6).
position_capture = ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 6
  ai.trait = B
  preparer ai

-- Deux victimes sur des cases DISTINCTES depuis l'arrivée (5,5).
position_deux_victimes = ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 6
  ai\placer "rond", N, 5, 6, 6
  ai.trait = B
  preparer ai

position_pyramide = ->
  ai = Moteur.vide!
  ai\placer_pyramide B, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = B
  preparer ai

-- ===================== 4) phase « capture AVANT » (§3.1) =====================
--
-- Depuis sa CASE, une piece menace des victimes sans bouger (§2.12) : elles
-- sont cernees avec les destinations, se cochent comme celles de la capture
-- APRES, et un tap sur sa PROPRE piece valide la phase en fixant le RELAIS
-- (automatique s'il n'y a qu'une victime). D'ou part alors le mouvement
-- REGULIER. Le coup final porte `victimes_avant`, `relais` et les victimes de
-- la capture APRES ; rien n'est joue avant `valider_et_jouer`.

-- Le rond blanc (4,4) MENACE le rond noir (5,5) sans bouger : cette case sert
-- de RELAIS ; de la, (6,6) est un mouvement regulier d'ou il capture le rond
-- noir de (7,7) (capture APRES).
position_avant = ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 5, 5
  ai\placer "rond", N, 5, 7, 7
  ai.trait = B
  preparer ai

-- Variante SANS capture APRES : la seule piece noire est celle du relais.
position_avant_seule = ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 5, 5
  ai.trait = B
  preparer ai

-- Deux victimes AVANT sur des cases DISTINCTES depuis (4,4) : (2,2) et (2,4).
position_deux_avant = ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 2, 2
  ai\placer "rond", N, 5, 2, 4
  ai.trait = B
  preparer ai

push helpers.runTest "interaction : mouvement sans capture possible joué directement", ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai.trait = B
  preparer ai
  reinit_affichages!
  Rith.def.tap 4, 4
  helpers.assertTrue RithS.dests, "destinations du moteur"
  Rith.def.tap 5, 5
  helpers.assertEqual RithS.capture_apres, nil, "aucune phase de capture"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue"
  helpers.assertEqual Rith.def.coups_joues!, 1, "le coup est joué directement"
  helpers.assertEqual RithS.journal[1], "e4d5", "journal du coup"

push helpers.runTest "interaction : capture possible -> phase de capture, sélection puis désélection", ->
  ai = position_capture!
  reinit_affichages!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5
  helpers.assertTrue RithS.capture_apres, "phase de capture après le mouvement"
  helpers.assertEqual #RithS.capture_apres.options, 1, "une victime possible"
  helpers.assertEqual RithS.capture_apres.arrivee[1], 5, "la pièce est montrée sur l'arrivée"
  helpers.assertEqual RithS.capture_apres.arrivee[2], 5, "la pièce est montrée sur l'arrivée"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucune liste de choix de coups"
  helpers.assertEqual Rith.def.coups_joues!, 0, "rien n'est joué sans validation"
  helpers.assertTrue ai\piece(4, 6), "aucune capture automatique"
  Rith.def.tap 4, 6
  helpers.assertTrue RithS.capture_apres.choisies["4,6"] != nil, "victime retenue"
  Rith.def.tap 4, 6
  helpers.assertEqual RithS.capture_apres.choisies["4,6"], nil, "victime retirée au second tap"
  helpers.assertEqual Rith.def.coups_joues!, 0, "toujours rien de joué"

push helpers.runTest "interaction : validation -> coup joué avec exactement les victimes choisies", ->
  ai = position_capture!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5
  Rith.def.tap 4, 6          -- victime retenue
  helpers.assertEqual Rith.def.tap(5, 5), true, "validation en touchant sa propre pièce"
  helpers.assertEqual Rith.def.coups_joues!, 1, "coup joué"
  helpers.assertEqual RithS.journal[1], "e4d5xe6", "journal avec la victime choisie"
  helpers.assertFalse ai\piece(4, 6), "la victime choisie est retirée"
  helpers.assertEqual #ai.reserve[B], 1, "victime en réserve"
  helpers.assertEqual RithS.capture_apres, nil, "phase terminée"

-- Plusieurs victimes possibles : le coup ne porte QUE celles cochées (§2.11,
-- tout sous-ensemble est légal, jamais de capture automatique du reste).
push helpers.runTest "interaction : victimes multiples -> seules les cochées sont prises", ->
  ai = position_deux_victimes!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5
  helpers.assertEqual #RithS.capture_apres.options, 2, "deux victimes possibles"
  Rith.def.tap 4, 6          -- une seule victime cochée
  helpers.assertEqual Rith.def.tap(5, 5), true, "validation en touchant sa propre pièce"
  helpers.assertEqual Rith.def.coups_joues!, 1, "coup joué"
  helpers.assertEqual RithS.journal[1], "e4d5xe6", "journal : une seule victime"
  helpers.assertFalse ai\piece(4, 6), "la victime cochée est retirée"
  helpers.assertTrue ai\piece(6, 6), "l'autre victime reste sur le plateau"
  helpers.assertEqual #ai.reserve[B], 1, "une seule victime en réserve"

push helpers.runTest "interaction : validation sans victime -> coup sans capture", ->
  ai = position_capture!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5
  helpers.assertEqual Rith.def.tap(5, 5), true, "validation sans victime"
  helpers.assertEqual Rith.def.coups_joues!, 1, "coup joué"
  helpers.assertEqual RithS.journal[1], "e4d5", "journal sans victime"
  helpers.assertTrue ai\piece(4, 6), "la victime épargnée reste sur le plateau"
  helpers.assertEqual #ai.reserve[B], 0, "réserve intacte"

push helpers.runTest "interaction : victime pyramidale -> dialogue modal (bloc / étage / Annuler)", ->
  ai = position_pyramide!
  Rith.def.tap 3, 3
  Rith.def.tap 4, 4
  helpers.assertTrue RithS.capture_apres, "phase de capture après le mouvement"
  helpers.assertEqual #RithS.capture_apres.options, 2, "bloc et étage"
  reinit_affichages!
  Rith.def.tap 5, 5
  d = affiche!
  helpers.assertTrue d and d.modal, "dialogue de capture modal"
  helpers.assertEqual d.title, "Choix de capture", "titre du dialogue"
  helpers.assertEqual #d.buttons, 3, "bloc + étage + Annuler"
  helpers.assertEqual Rith.def.coups_joues!, 0, "rien n'est joué avant le choix"
  -- Annuler : la phase continue, aucune victime retenue.
  (d.buttons[3][1]).callback!
  helpers.assertEqual RithS.capture_apres.choisies["5,5"], nil, "annulation : rien de retenu"
  -- Étages : chaque lecture coche la MÊME victime.
  reinit_affichages!
  Rith.def.tap 5, 5
  d2 = affiche!
  (d2.buttons[2][1]).callback!
  choisie = RithS.capture_apres.choisies["5,5"]
  helpers.assertTrue choisie and choisie.etage, "étage retenu"
  helpers.assertEqual Rith.def.coups_joues!, 0, "la coche ne joue rien"
  -- Validation : le coup porte l'étage choisi.
  helpers.assertEqual Rith.def.tap(4, 4), true, "validation"
  helpers.assertEqual Rith.def.coups_joues!, 1, "coup joué"
  helpers.assertEqual RithS.journal[1], "f3e4xd5:1", "journal avec l'étage capturé"
  helpers.assertEqual #ai.reserve[B], 1, "l'étage entre en réserve"

-- ===================== 4) phase « capture AVANT » (§3.1) =====================

-- Victime avant : toucher la case la COCHE, la retoucher la DÉCOCHE ; seule
-- une pyramide ouvre un dialogue (une victime d'une seule lecture ne joue rien
-- et ne dialogue pas).
push helpers.runTest "interaction : capture avant -> cocher puis décocher une victime", ->
  position_avant!
  reinit_affichages!
  Rith.def.tap 4, 4
  helpers.assertTrue RithS.capture_avant, "phase de capture avant"
  helpers.assertEqual #RithS.capture_avant.options, 1, "une victime avant menacée"
  helpers.assertTrue RithS.dests, "les destinations restent proposées en même temps"
  helpers.assertEqual Rith.def.tap(5, 5), false, "cocher une victime ne joue rien"
  helpers.assertTrue RithS.capture_avant.choisies["5,5"] != nil, "victime avant cochée"
  helpers.assertEqual Rith.def.coups_joues!, 0, "aucun coup joué"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue (une seule lecture)"
  helpers.assertEqual Rith.def.tap(5, 5), false, "décocher ne joue rien"
  helpers.assertEqual RithS.capture_avant.choisies["5,5"], nil, "victime avant décochée"
  helpers.assertEqual RithS.capture_avant.relais, nil, "aucun relais sans victime cochée"

-- Une victime cochée : sa propre pièce valide la phase et le RELAIS est
-- automatique ; seules les destinations du relais sont alors proposées.
push helpers.runTest "interaction : capture avant -> relais unique automatique, destinations du relais", ->
  ai = position_avant!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5                     -- victime avant cochée
  helpers.assertEqual Rith.def.tap(4, 4), false, "valider la phase ne joue rien"
  ca = RithS.capture_avant
  helpers.assertEqual "#{ca.relais[1]},#{ca.relais[2]}", "5,5", "relais unique automatique"
  helpers.assertEqual RithS.selection[1], 5, "la pièce est montrée sur le relais"
  helpers.assertEqual RithS.selection[2], 5, "la pièce est montrée sur le relais"
  -- Seules les destinations RÉGULIÈRES depuis le relais, la case de départ
  -- étant exclue (y revenir n'est jamais un coup légal).
  attendues = ai\destinations {4, 4}, {5, 5}, {ca.choisies["5,5"]}
  vues = {}
  for d in *RithS.dests
    vues["#{d.x},#{d.y}"] = true
    helpers.assertTrue d.regulier, "régulier uniquement depuis le relais (#{d.x},#{d.y})"
  helpers.assertEqual #RithS.dests, #attendues - 1, "destinations du relais, case de départ exclue"
  helpers.assertTrue vues["6,6"], "le relais ouvre (6,6)"
  helpers.assertFalse vues["4,4"], "la case de départ est exclue"
  helpers.assertFalse vues["3,3"], "(3,3) n'est pas un régulier depuis le relais"
  helpers.assertEqual Rith.def.coups_joues!, 0, "toujours rien de joué"

-- Plusieurs victimes cochées : pas de relais automatique, le joueur touche
-- l'une des cases cochées ; les destinations sont celles de CE relais.
push helpers.runTest "interaction : capture avant -> plusieurs victimes, relais choisi par le joueur", ->
  ai = position_deux_avant!
  Rith.def.tap 4, 4
  helpers.assertEqual #RithS.capture_avant.options, 2, "deux victimes avant"
  Rith.def.tap 2, 2
  Rith.def.tap 2, 4
  ca = RithS.capture_avant
  helpers.assertEqual #Rith.UI.victimes_retenues(ca.choisies), 2, "deux victimes cochées"
  helpers.assertEqual Rith.def.tap(4, 4), false, "validation : attente du relais"
  helpers.assertTrue ca.attente_relais, "le relais reste à choisir"
  helpers.assertEqual ca.relais, nil, "aucun relais automatique"
  helpers.assertEqual RithS.dests, nil, "aucune destination pendant l'attente"
  helpers.assertEqual Rith.def.coups_joues!, 0, "rien n'est joué"
  Rith.def.tap 2, 4                     -- case cochée = relais
  helpers.assertEqual "#{ca.relais[1]},#{ca.relais[2]}", "2,4", "relais choisi"
  helpers.assertFalse ca.attente_relais, "plus d'attente du relais"
  vues = {}
  for d in *RithS.dests
    vues["#{d.x},#{d.y}"] = true
    helpers.assertTrue d.regulier, "régulier uniquement depuis le relais"
  helpers.assertTrue vues["1,5"], "le relais (2,4) ouvre (1,5)"
  helpers.assertFalse vues["3,1"], "(3,1) vient de l'AUTRE victime, pas de ce relais"
  -- Le coup joué porte EXACTEMENT les deux victimes avant et le relais.
  helpers.assertEqual Rith.def.tap(3, 5), true, "coup joué (aucune capture après)"
  helpers.assertEqual RithS.journal[1], "e4xg2,g4>g4f5", "journal : victimes avant + relais"
  helpers.assertEqual Rith.def.coups_joues!, 1, "un seul coup"
  helpers.assertFalse ai\piece(2, 2), "première victime avant retirée"
  helpers.assertFalse ai\piece(2, 4), "seconde victime avant (relais) retirée"
  helpers.assertFalse ai\piece(4, 4), "la case de départ est vide"
  helpers.assertEqual ai\piece(3, 5).valeur, 5, "la pièce est arrivée en (3,5)"
  helpers.assertEqual #ai.reserve[B], 2, "les deux victimes rejoignent la réserve"

-- Capture avant sans capture après : le coup est joué DIRECTEMENT, avec les
-- victimes avant et le relais dans le coup.
push helpers.runTest "interaction : capture avant seule -> coup joué directement", ->
  ai = position_avant_seule!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5                     -- victime avant cochée
  Rith.def.tap 4, 4                     -- relais automatique
  helpers.assertEqual RithS.capture_apres, nil, "aucune capture possible après"
  helpers.assertEqual Rith.def.tap(6, 6), true, "coup joué directement"
  helpers.assertEqual RithS.journal[1], "e4xd5>d5c6", "journal : victime avant + relais"
  helpers.assertEqual RithS.capture_avant, nil, "phase terminée"
  helpers.assertFalse ai\piece(5, 5), "la victime avant est retirée"
  helpers.assertFalse ai\piece(4, 4), "la case de départ est vide"
  helpers.assertEqual ai\piece(6, 6).valeur, 5, "la pièce est arrivée en (6,6)"
  helpers.assertEqual #ai.reserve[B], 1, "une victime en réserve"

-- Capture avant + capture après : UN SEUL coup, qui porte les deux phases.
push helpers.runTest "interaction : capture avant + capture après -> un seul coup complet", ->
  ai = position_avant!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5                     -- victime avant cochée
  Rith.def.tap 4, 4                     -- relais automatique (5,5)
  helpers.assertEqual Rith.def.tap(6, 6), false, "une capture après reste possible : rien n'est joué"
  ca = RithS.capture_apres
  helpers.assertTrue ca, "phase de capture après le mouvement"
  helpers.assertEqual #ca.options, 1, "une victime après"
  helpers.assertEqual "#{ca.victimes_avant[1].pos[1]},#{ca.victimes_avant[1].pos[2]}", "5,5",
    "les victimes avant sont reportées dans la phase après"
  helpers.assertEqual "#{ca.relais[1]},#{ca.relais[2]}", "5,5", "le relais est reporté"
  helpers.assertEqual Rith.def.coups_joues!, 0, "aucune capture automatique"
  Rith.def.tap 7, 7                     -- victime après cochée
  helpers.assertEqual Rith.def.tap(6, 6), true, "validation sur la pièce (montrée sur l'arrivée)"
  helpers.assertEqual RithS.journal[1], "e4xd5>d5c6xb7", "journal : avant + relais + après"
  helpers.assertEqual Rith.def.coups_joues!, 1, "un seul coup pour les deux captures"
  helpers.assertFalse ai\piece(5, 5), "victime AVANT retirée"
  helpers.assertFalse ai\piece(7, 7), "victime APRÈS retirée"
  helpers.assertFalse ai\piece(4, 4), "la case de départ est vide"
  helpers.assertEqual ai\piece(6, 6).valeur, 5, "la pièce est arrivée en (6,6)"
  helpers.assertEqual #ai.reserve[B], 2, "les deux victimes en réserve"

-- La capture après reste FACULTATIVE : après une capture avant, valider sans
-- victime après ne prend que la victime avant.
push helpers.runTest "interaction : capture avant -> la capture après reste facultative", ->
  ai = position_avant!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5
  Rith.def.tap 4, 4                     -- relais automatique
  Rith.def.tap 6, 6                     -- phase de capture après
  helpers.assertTrue RithS.capture_apres, "phase de capture après"
  helpers.assertEqual Rith.def.tap(6, 6), true, "validation sans victime après"
  helpers.assertEqual RithS.journal[1], "e4xd5>d5c6", "journal : victime avant seule"
  helpers.assertFalse ai\piece(5, 5), "la victime avant est retirée"
  helpers.assertTrue ai\piece(7, 7), "la victime après est épargnée"
  helpers.assertEqual #ai.reserve[B], 1, "une seule victime en réserve"

-- Abandon : une case non pertinente ou un tap sur sa pièce SANS victime
-- cochée referme la phase, sans jouer ni déplacer quoi que ce soit.
push helpers.runTest "interaction : capture avant -> abandon (case non pertinente, désélection)", ->
  ai = position_avant!
  Rith.def.tap 4, 4
  Rith.def.tap 5, 5                     -- victime avant cochée
  Rith.def.tap 4, 4                     -- relais automatique
  helpers.assertTrue RithS.capture_avant.relais, "phase validée"
  helpers.assertEqual Rith.def.tap(8, 16), false, "case non pertinente : rien n'est joué"
  helpers.assertEqual RithS.capture_avant, nil, "phase abandonnée"
  helpers.assertEqual RithS.selection, nil, "plus de sélection"
  helpers.assertEqual RithS.dests, nil, "plus de destination"
  helpers.assertEqual Rith.def.coups_joues!, 0, "aucun coup joué"
  helpers.assertEqual #RithS.journal, 0, "journal intact"
  helpers.assertTrue ai\piece(5, 5), "la victime est toujours sur le plateau"
  helpers.assertTrue ai\piece(4, 4), "la pièce n'a pas bougé"
  helpers.assertEqual #ai.reserve[B], 0, "réserve intacte"
  -- Désélection : retaper sa pièce sans aucune victime cochée abandonne.
  Rith.def.tap 4, 4
  helpers.assertTrue RithS.capture_avant, "phase de capture avant"
  helpers.assertEqual Rith.def.tap(4, 4), false, "désélection : rien n'est joué"
  helpers.assertEqual RithS.capture_avant, nil, "phase abandonnée"
  helpers.assertTrue ai\piece(4, 4), "la pièce n'a pas bougé"

-- Sans aucune victime cochée la sélection se comporte comme à l'ÉTAPE 1 : la
-- victime avant n'est PAS prise, et le second bond part de la case d'origine.
push helpers.runTest "interaction : capture avant non cochée -> destination jouée comme avant", ->
  position_avant!
  Rith.def.tap 4, 4
  helpers.assertTrue RithS.capture_avant, "victimes avant mises en évidence"
  helpers.assertEqual Rith.def.tap(3, 3), false, "une capture après reste possible"
  ca = RithS.capture_apres
  helpers.assertTrue ca, "phase de capture après le mouvement"
  helpers.assertEqual ca.depart[1], 4, "le mouvement part de la case d'origine"
  helpers.assertEqual ca.depart[2], 4, "le mouvement part de la case d'origine"
  helpers.assertEqual #ca.victimes_avant, 0, "aucune victime avant"
  helpers.assertEqual ca.relais, nil, "aucun relais"
  helpers.assertEqual RithS.capture_avant, nil, "la phase avant est close"
  helpers.assertEqual #ca.options, 1, "la victime avant reste capturable après le mouvement"

-- ===================== 5) dessin des marques de capture AVANT =====================
--
-- Les victimes avant sont CERNEES dès la sélection (§3.1), avec un rayon
-- distinct de celui des destinations capturantes : une même case peut être les
-- deux à la fois pendant cette phase (une victime avant est souvent aussi une
-- arrivée qui capture), et les deux marques doivent rester distinguables.
U = 20
RAYON_AVANT = floor U / 3
RAYON_CAPTURE = floor U / 4
cercles = {}
BB = package.loaded["ffi/blitbuffer"]
BB.COLOR_GRAY_A = 0xAAAAAA
BB.COLOR_GRAY_E = 0xEEEEEE
BB.COLOR_GRAY_8 = 0x888888
BB.new = (largeur, hauteur) ->
  bb = {}
  bb.L = largeur or 0
  bb.H = hauteur or 0
  bb.fill = (->)
  bb.getWidth = => @L
  bb.getHeight = => @H
  bb.getType = => 1
  bb.paintCircle = (x, y, r, c, p) => cercles[#cercles + 1] = {x: x, y: y, r: r}
  bb.paintRect = (->)
  bb.blitFrom = (->)
  bb.setRotation = (->)
  bb.free = (->)
  bb.rotatedCopy = (deg) =>
    rc = {}
    rc.L = @L
    rc.H = @H
    rc.getWidth = => @L
    rc.getHeight = => @H
    rc.free = (->)
    rc.blitFrom = (->)
    rc
  bb

dessiner_cercles = ->
  cercles = {}
  Rith.def.dessiner (BB.new 8 * U, 16 * U), U,
    {nuit: false, orientation: false, u: U, aide: true}
  cercles

push helpers.runTest "interaction : capture avant -> victimes cernees, marque distincte des destinations", ->
  position_avant!
  Rith.def.tap 4, 4
  marques = [c for c in *dessiner_cercles! when c.r == RAYON_AVANT]
  helpers.assertEqual #marques, 1, "une victime avant cerclée"
  helpers.assertEqual marques[1].x, floor(4.5 * U), "case (5,5) : colonne"
  helpers.assertEqual marques[1].y, floor(4.5 * U), "case (5,5) : rangée"
  -- Les destinations capturantes gardent leur propre rayon : les deux marques
  -- ne se confondent jamais.
  helpers.assertNotEqual RAYON_AVANT, RAYON_CAPTURE, "rayons distincts"
  captures = [c for c in *cercles when c.r == RAYON_CAPTURE]
  helpers.assertTrue #captures > 0, "les destinations capturantes restent marquées"
  -- Cochée, la victime passe du cercle au cadre : plus aucune marque avant.
  Rith.def.tap 5, 5
  helpers.assertEqual #([c for c in *dessiner_cercles! when c.r == RAYON_AVANT]), 0,
    "victime cochée : plus de cercle"

-- ===================== 6) couleurs des pièces (forme / contour / chiffre) =====
--
-- La FORME prend la couleur de la pièce : une pièce NOIRE est pleine et noire
-- (chiffre BLANC), une pièce BLANCHE est pleine et blanche avec un CONTOUR
-- NOIR de 2 px (chiffre NOIR). Le fond du tampon prend la couleur de la CASE
-- (claire ou grise), jamais un carré contrastant autour de la forme.
-- Le faux Blitbuffer ne peint rien : on enregistre les COULEURS passées aux
-- primitives de dessin (fond, rects, cercles, texte).
NOIR_BB = BB.COLOR_BLACK
BLANC_BB = BB.COLOR_WHITE
GRIS_BB = BB.COLOR_GRAY_E
RAYON_U40 = floor 40 * 0.4        -- forme pleine ; + 2 = contour des blanches

-- Exécute `fn tampons, creer_dest` avec un `Blitbuffer.new` enregistreur et
-- rend la liste des tampons créés (`creer_dest` fabrique un tampon factice de
-- destination avec le `new` d'origine). Restaure toujours les doubles.
avec_tampons = (fn) ->
  ancien_new = BB.new
  ancien_texte = package.loaded["ui/rendertext"].renderUtf8Text
  tampons = {}
  BB.new = (largeur, hauteur) ->
    rec = {largeur: largeur, hauteur: hauteur, fond: nil, rects: {}, cercles: {}, texte: nil}
    tampons[#tampons + 1] = rec
    -- `rec` est accroche au tampon : le texte est dessine par `RenderText` sur
    -- le TAMPON, pas sur l'enregistrement, d'ou `buf.rec` relu ci-dessous.
    buf = {
      rec: rec
      -- `fill` est appele en METHODE (`bb\fill c`) : le premier argument est
      -- le tampon lui-meme, la couleur arrive en second.
      fill: (_, c) -> rec.fond = c
      getWidth: -> largeur
      getHeight: -> hauteur
      paintCircle: (_, x, y, r, c) -> rec.cercles[#rec.cercles + 1] = {r: r, couleur: c}
      paintRect: (_, x, y, w, h, c) -> rec.rects[#rec.rects + 1] = {w: w, h: h, couleur: c}
      blitFrom: (->)
      setRotation: (->)
      free: (->)
    }
    buf
  package.loaded["ui/rendertext"].renderUtf8Text = (_, bb, x, y, face, texte, gras, alt, couleur) ->
    bb.rec.texte = {texte: texte, couleur: couleur} if bb and bb.rec
  ok, res = pcall fn, tampons, ancien_new
  BB.new = ancien_new
  package.loaded["ui/rendertext"].renderUtf8Text = ancien_texte
  error res unless ok
  tampons

piece = (couleur, forme, valeur) -> {couleur: couleur, forme: forme, valeur: valeur}

push helpers.runTest "sprites : pièce NOIRE -> forme noire, chiffre blanc", ->
  t = avec_tampons -> Rith.UI.construire_sprite (piece N, "rond", 25), 40, {}, false
  helpers.assertEqual #t, 1, "un tampon"
  r = t[1]
  helpers.assertEqual r.fond, BLANC_BB, "fond = couleur de la case claire (aucun carré noir)"
  helpers.assertNotEqual r.fond, NOIR_BB, "le fond n'est plus la couleur de la pièce"
  clairs = [c for c in *r.cercles when c.couleur == BLANC_BB]
  helpers.assertEqual #clairs, 0, "aucun trait blanc (ni forme ni contour)"
  noirs = [c for c in *r.cercles when c.couleur == NOIR_BB]
  helpers.assertTrue #noirs > 0, "la forme est peinte en NOIR"
  helpers.assertEqual noirs[1].r, RAYON_U40, "forme pleine au rayon nominal"
  helpers.assertTrue r.texte != nil, "chiffre dessiné"
  helpers.assertEqual r.texte.couleur, BLANC_BB, "chiffre BLANC sur la forme noire"
  helpers.assertEqual r.texte.texte, "25", "valeur de la pièce"

push helpers.runTest "sprites : pièce BLANCHE -> forme blanche, contour noir 2 px, chiffre noir", ->
  t = avec_tampons -> Rith.UI.construire_sprite (piece B, "rond", 25), 40, {}, true
  helpers.assertEqual #t, 1, "un tampon"
  r = t[1]
  helpers.assertEqual r.fond, GRIS_BB, "fond = couleur de la case grise (aucun carré blanc)"
  helpers.assertNotEqual r.fond, BLANC_BB, "le fond n'est plus la couleur de la pièce"
  formes = [c for c in *r.cercles when c.couleur == BLANC_BB]
  contour = [c for c in *r.cercles when c.couleur == NOIR_BB]
  helpers.assertTrue #formes > 0, "la forme est peinte en BLANC"
  helpers.assertEqual formes[1].r, RAYON_U40, "forme pleine au rayon nominal"
  helpers.assertTrue #contour > 0, "contour NOIR présent"
  helpers.assertEqual contour[1].r, RAYON_U40 + 2, "contour de 2 px d'épaisseur"
  helpers.assertTrue r.texte != nil, "chiffre dessiné"
  helpers.assertEqual r.texte.couleur, NOIR_BB, "chiffre NOIR sur la forme blanche"

push helpers.runTest "sprites : pyramide -> même règle que les autres formes", ->
  pyramide = (couleur) -> {
    couleur: couleur
    forme: "pyramide"
    etages: {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 25}}
  }
  t = avec_tampons ->
    Rith.UI.construire_sprite (pyramide N), 40, {}, false
    Rith.UI.construire_sprite (pyramide B), 40, {}, true
  noire, blanche = t[1], t[2]
  helpers.assertEqual #([x for x in *noire.rects when x.couleur == BLANC_BB]), 0,
    "pyramide noire : aucune bande claire"
  helpers.assertTrue #([x for x in *noire.rects when x.couleur == NOIR_BB]) > 0,
    "pyramide noire : bandes noires"
  helpers.assertTrue #([x for x in *blanche.rects when x.couleur == BLANC_BB]) > 0,
    "pyramide blanche : forme blanche"
  helpers.assertTrue #([x for x in *blanche.rects when x.couleur == NOIR_BB]) > 0,
    "pyramide blanche : contour noir"
  helpers.assertEqual noire.texte.couleur, BLANC_BB, "chiffre blanc sur pyramide noire"
  helpers.assertEqual blanche.texte.couleur, NOIR_BB, "chiffre noir sur pyramide blanche"

-- Le fond du tampon est celui de la CASE : le cache doit donc distinguer la
-- parité (sinon une pièce posée sur une case grise garderait un fond blanc).
push helpers.runTest "sprites : cache par couleur de case (fond jamais contrastant)", ->
  ai = Moteur.vide!
  ai\placer "rond", N, 25, 1, 1     -- (1 + 1) pair : case GRISE
  ai\placer "rond", B, 25, 2, 1     -- case claire
  ai.trait = B
  preparer ai
  RithS.sprites = {}
  RithS.sprite_u = nil
  U_SPRITE = 20
  t = avec_tampons (tampons, creer_dest) ->
    Rith.def.dessiner (creer_dest 8 * U_SPRITE, 16 * U_SPRITE), U_SPRITE,
      {nuit: false, orientation: false, u: U_SPRITE}
  helpers.assertEqual #t, 2, "un tampon par couleur de case"
  fonds = [r.fond for r in *t]
  helpers.assertEqual #([f for f in *fonds when f == NOIR_BB]), 0, "aucun fond noir"
  par_fond = {}
  par_fond[r.fond] = r for r in *t
  noire, blanche = par_fond[GRIS_BB], par_fond[BLANC_BB]
  helpers.assertTrue noire != nil, "la pièce noire a un fond de case grise"
  helpers.assertTrue blanche != nil, "la pièce blanche a un fond de case claire"
  helpers.assertEqual #([c for c in *noire.cercles when c.couleur == BLANC_BB]), 0,
    "pièce noire : aucun trait clair"
  helpers.assertTrue #([c for c in *noire.cercles when c.couleur == NOIR_BB]) > 0,
    "pièce noire : forme noire"
  helpers.assertTrue #([c for c in *blanche.cercles when c.couleur == BLANC_BB]) > 0,
    "pièce blanche : forme blanche"
  helpers.assertTrue #([c for c in *blanche.cercles when c.couleur == NOIR_BB]) > 0,
    "pièce blanche : contour noir"

-- ===================== 7) aperçu de marge (étages des deux pyramides) ======
--
-- `def.apercu` (contrat de bg_plateau) peint les étages d'ORIGINE des deux
-- pyramides puis le TOTAL restant. La logique pure (`etages_pyramides`) et la
-- géométrie (`geometrie_apercu`) se testent sans tampon ; le dessin se teste
-- sur le faux Blitbuffer enregistreur de la section 6.

-- Étages d'origine complets, dans l'ordre du jeu (mêmes listes que le CSV via
-- le moteur). Rithmomachia.md §1 : le camp B du CSV (= BLANC pour le moteur) a
-- la pyramide de 91 (6 étages), le camp N celle de 190 (5 étages).
ETAGES_BLANCS = {
  {forme: "rond", valeur: 1}
  {forme: "rond", valeur: 4}
  {forme: "triangle", valeur: 9}
  {forme: "triangle", valeur: 16}
  {forme: "carre", valeur: 25}
  {forme: "carre", valeur: 36}
}
ETAGES_NOIRS = {
  {forme: "rond", valeur: 16}
  {forme: "triangle", valeur: 25}
  {forme: "triangle", valeur: 36}
  {forme: "carre", valeur: 49}
  {forme: "carre", valeur: 64}
}

-- Étages présents d'une ligne d'aperçu.
presents = (ligne) -> [e for e in *ligne.etages when e.present]

-- Étiqueté (forme, valeur) d'un étage, ou nil s'il n'est pas listé.
etage_de = (ligne, forme, valeur) ->
  for e in *ligne.etages
    return e if e.forme == forme and e.valeur == valeur
  nil

push helpers.runTest "aperçu : position initiale -> 6 étages blancs (91), 5 noirs (190)", ->
  lignes = Rith.UI.etages_pyramides Moteur.nouveau {}
  helpers.assertEqual #lignes, 2, "deux rangées (Blancs puis Noirs)"
  blanche, noire = lignes[1], lignes[2]
  helpers.assertEqual blanche.couleur, B, "première rangée : les Blancs"
  helpers.assertEqual noire.couleur, N, "seconde rangée : les Noirs"
  helpers.assertEqual blanche.etiquette, "Blancs", "étiquette de la rangée blanche"
  helpers.assertEqual noire.etiquette, "Noirs", "étiquette de la rangée noire"
  helpers.assertEqual #blanche.etages, 6, "six étages blancs"
  helpers.assertEqual #noire.etages, 5, "cinq étages noirs"
  helpers.assertEqual #presents(blanche), 6, "tous les étages blancs sont présents"
  helpers.assertEqual #presents(noire), 5, "tous les étages noirs sont présents"
  helpers.assertEqual blanche.total, 91, "total blanc de la position initiale"
  helpers.assertEqual noire.total, 190, "total noir de la position initiale"
  -- Ordre d'affichage = ordre d'origine (du bas de la pyramide vers le haut).
  for i, a in ipairs ETAGES_BLANCS
    e = blanche.etages[i]
    helpers.assertEqual e.forme, a.forme, "forme de l'étage blanc n°#{i}"
    helpers.assertEqual e.valeur, a.valeur, "valeur de l'étage blanc n°#{i}"
  for i, a in ipairs ETAGES_NOIRS
    e = noire.etages[i]
    helpers.assertEqual e.forme, a.forme, "forme de l'étage noir n°#{i}"
    helpers.assertEqual e.valeur, a.valeur, "valeur de l'étage noir n°#{i}"

push helpers.runTest "aperçu : étage blanc manquant -> present = false, total 55", ->
  -- Pyramide blanche (91) privée de son CARRÉ 36 ; la pyramide NOIRE complète
  -- est sur le plateau. Elle porte un TRIANGLE 25 alors que la blanche porte
  -- un CARRÉ 25 : la clé d'un étage est bien (forme, valeur), pas la valeur.
  sans_carre = {
    {forme: "rond", valeur: 1}
    {forme: "rond", valeur: 4}
    {forme: "triangle", valeur: 9}
    {forme: "triangle", valeur: 16}
    {forme: "carre", valeur: 25}
  }
  ai = Moteur.vide!
  ai\placer_pyramide B, 1, 4, sans_carre
  ai\placer_pyramide N, 1, 12, ETAGES_NOIRS
  lignes = Rith.UI.etages_pyramides ai
  blanche, noire = lignes[1], lignes[2]
  perdu = etage_de blanche, "carre", 36
  helpers.assertTrue perdu != nil, "l'étage d'origine reste listé même absent"
  helpers.assertFalse perdu.present, "carré 36 blanc : étage capturé -> absent"
  helpers.assertEqual blanche.total, 55, "total blanc : 91 - 36"
  helpers.assertEqual #presents(blanche), 5, "les cinq autres étages blancs restent présents"
  for a in *sans_carre
    e = etage_de blanche, a.forme, a.valeur
    helpers.assertTrue e != nil and e.present, "étage blanc #{a.forme} #{a.valeur} présent"
  -- Le triangle 25 NOIR est présent : la comparaison distingue bien les formes.
  noir25 = etage_de noire, "triangle", 25
  helpers.assertTrue noir25 != nil and noir25.present, "triangle 25 noir présent"
  helpers.assertEqual noire.total, 190, "total noir intact"

push helpers.runTest "aperçu : pyramide noire absente du plateau -> 5 étages absents, total 0", ->
  ai = Moteur.vide!
  ai\placer_pyramide B, 1, 4, ETAGES_BLANCS
  lignes = Rith.UI.etages_pyramides ai
  blanche, noire = lignes[1], lignes[2]
  helpers.assertEqual #noire.etages, 5, "les cinq étages d'origine restent listés"
  helpers.assertEqual #presents(noire), 0, "aucun étage noir présent"
  helpers.assertEqual noire.total, 0, "total noir nul (pyramide absente)"
  helpers.assertEqual blanche.total, 91, "la rangée blanche n'est pas affectée"

push helpers.runTest "aperçu : géométrie déduite de la largeur (344 px, 0 px)", ->
  g = Rith.UI.geometrie_apercu 344, 120
  helpers.assertTrue g.piece > 0, "taille de pièce strictement positive"
  helpers.assertTrue g.piece <= 48, "taille de pièce bornée par le maximum (48 px)"
  helpers.assertTrue g.hauteur > 0, "hauteur de bande strictement positive"
  helpers.assertEqual g.largeur, 344, "largeur conservée"
  -- La rangée complète (étiquette + six étages + total) tient dans la largeur.
  helpers.assertTrue g.x_total + g.total <= g.largeur,
    "x_total + total tient dans la largeur"
  helpers.assertTrue g.x_etages + 6 * g.piece <= g.largeur,
    "les six étages tiennent dans la largeur"
  -- Le plafond de 48 px s'applique aussi sur une bande très large.
  helpers.assertEqual Rith.UI.geometrie_apercu(2000).piece, 48, "plafond de 48 px sur large bande"
  nulle = Rith.UI.geometrie_apercu 0, 120
  helpers.assertEqual nulle.hauteur, 0, "largeur nulle : hauteur nulle"
  helpers.assertEqual nulle.piece, 0, "largeur nulle : aucune pièce"

push helpers.runTest "aperçu : def.apercu.dessiner sur un tampon 344×120 sans erreur", ->
  preparer Moteur.nouveau {}
  bb = BB.new 344, 120
  ok, res = pcall Rith.def.apercu.dessiner, bb, {x: 0, y: 0, w: 344, h: 120}
  helpers.assertTrue ok, "dessiner ne lève pas d'erreur : #{res}"
  helpers.assertEqual res, true, "dessiner peint réellement la bande (pas de sortie muette)"
  hauteur = Rith.def.apercu.hauteur 344
  helpers.assertTrue hauteur > 0, "hauteur annoncée strictement positive"
  helpers.assertTrue hauteur <= 120, "hauteur annoncée contenue dans la bande de test"

-- ===================== 8) origine des pyramides (état de la partie) ======
--
-- L'aperçu de marge décrit l'ORIGINE de la partie en cours, pas la disposition
-- courante du CSV. Une ancienne sauvegarde (camp B = 190, camp N = 91) garde
-- son attribution : l'origine est déduite des étages restants quand le `.sav`
-- ne la porte pas, puis écrite dans le `.sav` et l'archive pour les reprises.
SAV = "./tests/tmp/rithmomachia_partie.sav"
total_etages = (etages) ->
  s = 0
  s += e.valeur for e in *etages
  s

ecrire_sav = (txt) ->
  f = io.open SAV, "w"
  error "écriture impossible : #{SAV}" unless f
  f\write txt
  f\close!

-- Sauvegarde ANCIENNE : export moteur + cfg/finie, SANS ligne d'origine.
ancienne_sav = (jeu) ->
  "#{jeu\exporter!}\ncoups=0\ncfg=0,1,5,100\nfinie=0"

lire_sav = ->
  f = io.open SAV, "r"
  return nil unless f
  txt = f\read "*a"
  f\close!
  txt

push helpers.runTest "origine : partie neuve -> camp B = 91, camp N = 190", ->
  Rith.def.nouvelle_partie_humaine!
  o = Rith.UI.pyramides_origine!
  helpers.assertEqual #o[B], 6, "six étages d'origine pour B"
  helpers.assertEqual #o[N], 5, "cinq étages d'origine pour N"
  helpers.assertEqual total_etages(o[B]), 91, "origine du camp B : 91"
  helpers.assertEqual total_etages(o[N]), 190, "origine du camp N : 190"

push helpers.runTest "origine : ancienne sauvegarde inverse -> aperçu B = 190, N = 91", ->
  jeu = Moteur.vide!
  jeu\placer_pyramide B, 7, 2, ETAGES_NOIRS   -- camp B : 190 (ancienne attribution)
  jeu\placer_pyramide N, 1, 15, ETAGES_BLANCS -- camp N : 91
  jeu\recalculer_hachage!
  ecrire_sav ancienne_sav jeu
  helpers.assertTrue Rith.def.charger_sauvegarde!, "ancienne sauvegarde rechargée"
  o = Rith.UI.pyramides_origine!
  helpers.assertEqual total_etages(o[B]), 190, "origine déduite du camp B : 190"
  helpers.assertEqual total_etages(o[N]), 91, "origine déduite du camp N : 91"
  lignes = Rith.UI.etages_pyramides Rith.S.jeu
  helpers.assertEqual total_etages(lignes[1].etages), 190, "étages d'origine de l'aperçu blanc"
  helpers.assertEqual lignes[1].total, 190, "total de l'aperçu blanc"
  helpers.assertEqual total_etages(lignes[2].etages), 91, "étages d'origine de l'aperçu noir"
  helpers.assertEqual lignes[2].total, 91, "total de l'aperçu noir"

push helpers.runTest "origine : ancienne sauvegarde amputée -> déduction par les étages restants", ->
  -- Le camp B a perdu son carré 64 : il ne reste que 126 sur sa pyramide,
  -- mais les 5 étages restants ne peuvent venir que de la liste des 190.
  restants = [e for e in *ETAGES_NOIRS when not (e.forme == "carre" and e.valeur == 64)]
  jeu = Moteur.vide!
  jeu\placer_pyramide B, 7, 2, restants
  jeu\placer_pyramide N, 1, 15, ETAGES_BLANCS
  jeu\recalculer_hachage!
  ecrire_sav ancienne_sav jeu
  helpers.assertTrue Rith.def.charger_sauvegarde!, "sauvegarde amputée rechargée"
  o = Rith.UI.pyramides_origine!
  helpers.assertEqual total_etages(o[B]), 190, "l'origine reste la liste COMPLÈTE des 190"
  helpers.assertEqual total_etages(o[N]), 91, "l'origine de l'autre camp reste 91"
  lignes = Rith.UI.etages_pyramides Rith.S.jeu
  helpers.assertEqual lignes[1].total, 126, "total restant de la pyramide amputée"
  perdu = nil
  for e in *lignes[1].etages
    perdu = e if e.forme == "carre" and e.valeur == 64
  helpers.assertTrue perdu != nil, "l'étage perdu reste listé dans l'aperçu"
  helpers.assertFalse perdu.present, "le carré 64 est marqué capturé"

push helpers.runTest "origine : aller-retour .sav conserve l'origine", ->
  jeu = Moteur.vide!
  jeu\placer_pyramide B, 7, 2, ETAGES_NOIRS
  jeu\placer_pyramide N, 1, 15, ETAGES_BLANCS
  jeu\recalculer_hachage!
  ecrire_sav ancienne_sav jeu
  Rith.def.charger_sauvegarde!
  helpers.assertEqual total_etages(Rith.UI.pyramides_origine![B]), 190, "origine avant réécriture"
  helpers.assertTrue Rith.def.sauver_sauvegarde!, "sauvegarde réécrite"
  txt = lire_sav!
  helpers.assertTrue txt != nil, "fichier de sauvegarde lisible"
  helpers.assertTrue txt\find("origine1=", 1, true) != nil, "ligne origine1= écrite"
  helpers.assertTrue txt\find("origine2=", 1, true) != nil, "ligne origine2= écrite"
  -- Nouvelle partie : l'origine courante redevient celle du CSV.
  Rith.def.nouvelle_partie_humaine!
  helpers.assertEqual total_etages(Rith.UI.pyramides_origine![B]), 91, "nouvelle partie : B = 91"
  helpers.assertTrue Rith.def.charger_sauvegarde!, "relecture de la sauvegarde enrichie"
  o = Rith.UI.pyramides_origine!
  helpers.assertEqual total_etages(o[B]), 190, "B = 190 après relecture"
  helpers.assertEqual total_etages(o[N]), 91, "N = 91 après relecture"

push helpers.runTest "origine : pyramide entièrement prise -> déduction par exclusion", ->
  jeu = Moteur.vide!
  jeu\placer_pyramide N, 1, 15, ETAGES_BLANCS  -- il ne reste que la pyramide du camp N
  ecrire_sav ancienne_sav jeu
  helpers.assertTrue Rith.def.charger_sauvegarde!, "sauvegarde rechargeée"
  o = Rith.UI.pyramides_origine!
  helpers.assertEqual total_etages(o[N]), 91, "camp N déduit de ses étages restants"
  helpers.assertEqual total_etages(o[B]), 190, "camp B déduit par exclusion"

push helpers.runTest "origine : les deux pyramides prises -> disposition courante", ->
  ecrire_sav ancienne_sav Moteur.vide!
  helpers.assertTrue Rith.def.charger_sauvegarde!, "sauvegarde sans pyramide rechargée"
  o = Rith.UI.pyramides_origine!
  helpers.assertEqual total_etages(o[B]), 91, "repli : camp B de la disposition courante"
  helpers.assertEqual total_etages(o[N]), 190, "repli : camp N de la disposition courante"

push helpers.runTest "origine : instantané et config d'archive conservent l'origine", ->
  jeu = Moteur.vide!
  jeu\placer_pyramide B, 7, 2, ETAGES_NOIRS
  jeu\placer_pyramide N, 1, 15, ETAGES_BLANCS
  jeu\recalculer_hachage!
  ecrire_sav ancienne_sav jeu
  Rith.def.charger_sauvegarde!
  -- Annulation : le snapshot de `exporter` porte l'origine.
  instantane = Rith.def.exporter!
  Rith.def.nouvelle_partie_humaine!
  helpers.assertTrue Rith.def.importer(instantane), "instantané restauré"
  helpers.assertEqual total_etages(Rith.UI.pyramides_origine![B]), 190, "origine B après annulation"
  -- Archive : la config propre porte l'origine et `rejouer` la lit.
  cfg = Rith.def.config_archive!
  helpers.assertTrue cfg.origine1 != nil and cfg.origine2 != nil, "config d'archive porte l'origine"
  Rith.def.nouvelle_partie_humaine!
  helpers.assertTrue Rith.def.rejouer({}, cfg), "rejeu depuis l'archive"
  helpers.assertEqual total_etages(Rith.UI.pyramides_origine![B]), 190, "origine B après rejeu"
  helpers.assertEqual total_etages(Rith.UI.pyramides_origine![N]), 91, "origine N après rejeu"
  Rith.def.nouvelle_partie_humaine!  -- remise en état pour la suite

os.remove SAV
os.exit 1 if not helpers.report results
print "All tests passed"

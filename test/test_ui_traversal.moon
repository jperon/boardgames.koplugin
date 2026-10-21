-- test/test_ui_traversal.moon
-- Le `def` de Traversal branche sur `bg_plateau` (deux humains OU machine) :
-- dimensions et contrat du `def`, selection puis destination (spec §5.1),
-- dialogue de calcul d'une attaque, confirmation d'une sortie, dialogue des
-- cases portant plusieurs actions, instantanes et `.sav` (§8.2), rejeu d'une
-- archive depuis son relief (§8.3), textes d'etat (§5.4) et surcouche d'aide
-- (§7, `bg_traversal_rendu` remplace par un enregistreur).
--
-- L'interface KOReader reelle ne peut pas etre lancee par un agent : on
-- emploie le faux KOReader partage (`test.faux_koreader`), qui journalise les
-- affichages de `UIManager` (`affichages` / `fermetures`) et valide la
-- structure des `buttons` d'un `ButtonDialog`.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
Traversal = require "bg_traversal"
Terrain = require "bg_traversal_terrain"
Notation = require "bg_notation"

-- Rendu enregistreur : le vrai `bg_traversal_rendu` a sa propre suite
-- (test_bg_traversal_rendu). Ici on veut seulement verifier CE QUE le `def`
-- transmet (selection, destinations, attaques, sorties, dernier coup,
-- uniquement avec l'aide). Installe AVANT le require du module d'interface.
rendus = {}
package.loaded["bg_traversal_rendu"] = {
  dessiner: (bb, u, ctx, jeu, opts) ->
    rendus[#rendus + 1] = {bb: bb, u: u, ctx: ctx, jeu: jeu, opts: opts}
    true
}

UI = faux.UIManager
module = require "board_games_traversal"
def, S = module.def, module.S

results = {}
push = (v) -> results[#results + 1] = v

-- Base factice : le `def` passe par `def._base\jouer_humain` pour tout coup
-- joue DEPUIS UN DIALOGUE (historique + sauvegarde). On compte les appels
-- pour prouver que le chemin commun est bien emprunte. Signature de la vraie
-- base (`(fn) =>` : l'appel en methode passe la base en premier argument).
base_factice = {}
base_factice.appels = 0
base_factice.jouer_humain = (_, fn) ->
  base_factice.appels += 1
  fn!
def._base = base_factice

-- ===========================================================================
-- Aides de test
-- ===========================================================================
-- Carte plate : hauteurs[y][x] = h.
plat = (h=0) -> [[h for x = 1, 10] for y = 1, 10]

-- Position construite : plateau vide sur une carte plate (pieces ensuite via
-- `poser`), exactement comme le recommande la spec pour les tests.
vide = (joueur=1) -> Traversal.vide plat!, joueur

vider_aide = ->
  S.selection, S.coups_sel = nil, nil
  S.dests, S.attaques, S.sorties = nil, nil, nil

-- Remplace la partie en cours (et remet la selection a zero).
preparer = (jeu) ->
  S.jeu = jeu
  vider_aide!
  jeu

pieces = ->
  n = 0
  for y = 1, 10
    for x = 1, 10
      n += 1 if S.jeu\piece x, y
  n

affiche = -> UI.affichages[#UI.affichages]
reinit_affichages = ->
  UI.affichages = {}
  UI.fermetures = {}

-- Bouton d'un ButtonDialog par son libelle (les lignes sont des tables de
-- boutons).
bouton_de = (d, texte) ->
  for ligne in *(d.buttons or {})
    for b in *ligne
      return b if b.text == texte
  nil

-- ===========================================================================
-- 1) Contrat du `def`
-- ===========================================================================
push helpers.runTest "def : dimensions, camps, texte et machine possible", ->
  helpers.assertEqual def.nom, "traversal", "nom du jeu"
  helpers.assertEqual def.titre, "Traversal", "titre"
  helpers.assertEqual def.colonnes, 10, "10 colonnes"
  helpers.assertEqual def.lignes, 10, "10 lignes"
  helpers.assertEqual def.texte_lignes, 3, "trois lignes d'etat garanties"
  helpers.assertEqual def.noms_camps[1], "blancs", "camp 1 = blancs"
  helpers.assertEqual def.noms_camps[2], "noirs", "camp 2 = noirs"
  helpers.assertTrue def.machine_possible, "la machine est possible"
  helpers.assertTrue module.Plateau != nil, "Plateau exporte"
  helpers.assertTrue S != nil, "etat partage exporte"
  -- A deux humains (`machine` faux) : tout tap est humain, aucune reflection.
  helpers.assertTrue def.cote_humain {machine: false, joueur: 1}, "deux humains"
  helpers.assertFalse def.a_la_machine {machine: false, joueur: 1}, "pas de machine"
  -- A deux humains le plateau n'est jamais retourne (§5, spec §2).
  helpers.assertFalse def.orientation {machine: false, joueur: 1}, "deux humains"
  helpers.assertFalse def.orientation {machine: false, joueur: 2}, "deux humains, camp 2"
  helpers.assertFalse def.orientation(nil), "config absente"

push helpers.runTest "def : contrat du journal (coups / rejouer / noter_dernier)", ->
  for nom in *{"coups", "coups_joues", "rejouer", "noter_dernier", "importer", "exporter", "config_archive", "resultat_partie"}
    helpers.assertEqual type(def[nom]), "function", "def.#{nom} présent"

push helpers.runTest "source : appels en flèche fine, dialogues modaux, adapte la base", ->
  f = io.open "board_games_traversal.moon", "r"
  helpers.assertTrue f, "fichier d'interface présent"
  src = f\read "*a"
  f\close!
  helpers.assertFalse src\find("callback: =>", 1, true), "callback: => interdit"
  helpers.assertTrue src\find("callback: ->", 1, true), "callbacks en fermeture ->"
  helpers.assertTrue src\find("modal: true", 1, true), "dialogues modaux (AGENTS.md)"
  helpers.assertTrue src\find("BasePlateau.etendre def", 1, true), "adopte bg_plateau"
  helpers.assertEqual src\find("class ", 1, true), nil, "aucun mot-cle class"

-- ===========================================================================
-- 2) Nouvelle partie et texte d'etat initial
-- ===========================================================================
push helpers.runTest "nouvelle partie : 12 pièces et statut initial", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  helpers.assertEqual pieces!, 12, "six pièces par camp"
  lignes = def.texte_statut!
  helpers.assertEqual #lignes, 2, "deux lignes de texte (la base ajoute le dernier coup)"
  helpers.assertEqual lignes[1], "Aux blancs — score 0 à 0 — coup 1/200", "ligne de trait"
  helpers.assertEqual lignes[2], "Touchez une de vos pièces.", "invite"
  helpers.assertEqual def.coups_joues!, 0, "aucun coup"
  helpers.assertEqual #def.coups!, 0, "journal vide"
  helpers.assertEqual def.noter_dernier!, nil, "aucun dernier coup"
  helpers.assertFalse def.est_finie!, "partie en cours"
  helpers.assertEqual def.resultat_partie!, nil, "aucun resultat"
  helpers.assertEqual def.joueur_au_trait!, 1, "les blancs commencent"

-- ===========================================================================
-- 3) Selection puis destination (§5.1 points 1 et 2)
-- ===========================================================================
push helpers.runTest "tap sur une pièce blanche : sélection et texte de contexte", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  helpers.assertEqual def.tap(5, 10), false, "une sélection n'est pas un coup (pas d'instantané d'annulation)"
  helpers.assertEqual S.selection.x, 5, "colonne de la sélection"
  helpers.assertEqual S.selection.y, 10, "rangée de la sélection"
  helpers.assertTrue #S.coups_sel > 0, "les coups de la pièce sont calculés"
  helpers.assertEqual (def.texte_statut!)[2],
    "Explorateur (force 1, mouvement 5) en e1", "texte de sélection (§5.1)"
  -- Une autre pièce amie : la sélection suit.
  helpers.assertEqual def.tap(3, 10), false, "changement de sélection"
  helpers.assertEqual (def.texte_statut!)[2],
    "Sentinelle (force 3, mouvement 3) en c1", "texte de la Sentinelle"
  -- Tap ailleurs : désélection.
  helpers.assertEqual def.tap(1, 5), false, "la désélection n'est pas un coup"
  helpers.assertEqual S.selection, nil, "plus de sélection"
  helpers.assertEqual (def.texte_statut!)[2], "Touchez une de vos pièces.", "invite revenue"

push helpers.runTest "tap sur une destination : coup joué, trait aux noirs", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  def.tap 5, 10
  helpers.assertEqual def.tap(5, 9), true, "un pas est joué"
  helpers.assertEqual def.coups_joues!, 1, "un coup au compteur"
  helpers.assertEqual def.joueur_au_trait!, 2, "le trait passe aux noirs"
  helpers.assertEqual def.coups![1], "e1e2", "jeton brut du journal (§8.1)"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs e1e2", "ligne de dernier coup"
  helpers.assertEqual (def.texte_statut!)[1], "Aux noirs — score 0 à 0 — coup 2/200",
    "ligne de trait après le coup"
  helpers.assertEqual S.selection, nil, "sélection vidée"
  helpers.assertTrue S.jeu\piece(5, 9) != nil, "la pièce est sur l'arrivée"
  helpers.assertEqual S.jeu\piece(5, 9).type, "explorateur", "c'est le même explorateur"
  helpers.assertEqual S.jeu\piece(5, 10), nil, "la case de départ est vide"
  helpers.assertTrue def.exporter!\find("e1e2", 1, true) != nil, "le journal entre dans l'instantané"
  -- Le camp du dernier coup se déduit de la parité du journal.
  def.tap 5, 1       -- explorateur noir
  def.tap 5, 2       -- pas vers le bas
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs e10e9", "coup des noirs"

push helpers.runTest "tap sur une pièce adverse : aucune sélection", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  helpers.assertEqual def.tap(5, 1), false, "rien ne change"
  helpers.assertEqual S.selection, nil, "aucune sélection"
  helpers.assertEqual def.coups_joues!, 0, "aucun coup joué"

-- ===========================================================================
-- 4) Attaque : dialogue de calcul modal (§5.1 point 3)
-- ===========================================================================
push helpers.runTest "attaque : dialogue modal de calcul, « Attaquer » joue la prise", ->
  jeu = vide!
  jeu\poser 5, 5, "avant_garde", 1
  jeu\poser 5, 6, "explorateur", 2
  preparer jeu
  helpers.assertEqual def.tap(5, 5), false, "sélection de l'Avant-garde"
  reinit_affichages!
  base_factice.appels = 0
  helpers.assertEqual def.tap(5, 6), false, "une attaque ouvre un dialogue, elle ne joue pas"
  helpers.assertEqual #UI.affichages, 1, "un seul dialogue"
  d = affiche!
  helpers.assertTrue d.modal, "dialogue modal (plateau modal)"
  helpers.assertEqual d.title,
    "Votre Avant-garde : force 2 contre Explorateur : force 1 → prise",
    "le calcul est le titre du dialogue"
  helpers.assertEqual def.coups_joues!, 0, "rien n'est joué avant le choix"
  helpers.assertEqual base_factice.appels, 0, "la base n'est pas encore sollicitée"
  attaquer = bouton_de d, "Attaquer"
  helpers.assertTrue attaquer != nil, "bouton « Attaquer »"
  helpers.assertTrue bouton_de(d, "Annuler") != nil, "bouton « Annuler »"
  attaquer.callback!
  helpers.assertEqual base_factice.appels, 1, "coup joué par la base (historique + sauvegarde)"
  helpers.assertEqual #UI.fermetures, 1, "le dialogue est refermé"
  helpers.assertEqual def.coups_joues!, 1, "la prise est jouée"
  p = S.jeu\piece 5, 6
  helpers.assertTrue p != nil, "l'attaquant occupe la case"
  helpers.assertEqual p.type, "avant_garde", "c'est l'Avant-garde"
  helpers.assertEqual p.camp, 1, "du camp des blancs"
  helpers.assertEqual S.jeu\piece(5, 5), nil, "la case de départ est vide"
  helpers.assertEqual def.coups![1], "e6xe5", "jeton d'attaque (le « x » est décoratif)"
  helpers.assertEqual S.selection, nil, "sélection vidée"

push helpers.runTest "attaque : « Annuler » referme sans jouer", ->
  jeu = vide!
  jeu\poser 5, 5, "avant_garde", 1
  jeu\poser 5, 6, "explorateur", 2
  preparer jeu
  def.tap 5, 5
  reinit_affichages!
  def.tap 5, 6
  d = affiche!
  annuler = bouton_de d, "Annuler"
  helpers.assertTrue annuler != nil, "bouton « Annuler »"
  annuler.callback!
  helpers.assertEqual def.coups_joues!, 0, "aucun coup joué"
  helpers.assertEqual #UI.fermetures, 1, "dialogue refermé"
  helpers.assertTrue S.jeu\piece(5, 6) != nil, "la cible est toujours là"
  helpers.assertEqual S.selection.x, 5, "la sélection est conservée"
  helpers.assertEqual S.selection.y, 5, "la sélection est conservée"

-- ===========================================================================
-- 5) Sortie (§5.1 point 4)
-- ===========================================================================
push helpers.runTest "sortie seule : ConfirmBox modale, puis la pièce sort", ->
  jeu = vide!
  jeu\poser 5, 1, "explorateur", 1     -- déjà sur la rangée de sortie
  preparer jeu
  helpers.assertEqual def.tap(5, 1), false, "premier tap : sélection"
  reinit_affichages!
  base_factice.appels = 0
  helpers.assertEqual def.tap(5, 1), false, "second tap : sortie seule -> confirmation"
  helpers.assertEqual #UI.affichages, 1, "un ConfirmBox"
  c = affiche!
  helpers.assertTrue c.modal, "ConfirmBox modal"
  helpers.assertEqual c.text, "Sortir par e10 ?", "case de la rangée de sortie (notation du camp 1)"
  helpers.assertEqual def.coups_joues!, 0, "rien n'est joué avant confirmation"
  c.ok_callback!
  helpers.assertEqual base_factice.appels, 1, "sortie jouée par la base"
  helpers.assertEqual def.coups_joues!, 1, "un coup au compteur"
  helpers.assertEqual def.coups![1], "e10e11", "jeton de sortie (§8.1)"
  helpers.assertEqual S.jeu\piece(5, 1), nil, "la pièce a quitté le plateau"
  helpers.assertEqual S.jeu\score(1), 1, "score = force de la pièce sortie"
  -- Dernier coup : la rangée VIRTUELLE (11) est ramenée dans le plateau, sinon
  -- le cadre gris sortirait du tampon.
  rendus = {}
  def.dessiner {}, 40, {nuit: false, orientation: false, aide: false}
  dernier = rendus[1].opts.dernier
  helpers.assertTrue dernier != nil, "dernier coup transmis"
  helpers.assertEqual dernier.y2, 1, "rangée virtuelle ramenée sur la dernière case"

push helpers.runTest "sortie de la Sentinelle en premier : texte spécial et victoire", ->
  jeu = vide!
  jeu\poser 5, 1, "sentinelle", 1
  preparer jeu
  def.tap 5, 1
  reinit_affichages!
  helpers.assertEqual def.tap(5, 1), false, "confirmation avant de sortir"
  c = affiche!
  helpers.assertEqual c.text,
    "Sortir la Sentinelle en premier gagne la partie. Sortir ?",
    "texte spécial de la Sentinelle (§5.1 point 4)"
  c.ok_callback!
  helpers.assertTrue def.est_finie!, "la sortie de la Sentinelle termine la partie"
  helpers.assertEqual S.jeu\fini!.raison, "sentinelle", "raison du moteur"
  helpers.assertEqual def.resultat_partie!, "1-0", "résultat PGN"
  lignes = def.texte_statut!
  helpers.assertEqual #lignes, 1, "plus rien à toucher : une seule ligne"
  helpers.assertEqual lignes[1],
    "Partie finie : les blancs gagnent (Sentinelle sortie la première, 3 à 0)",
    "texte de fin (§5.4)"
  -- Partie finie : les taps sont ignorés.
  helpers.assertEqual def.tap(3, 5), false, "tap ignoré après la fin"

-- ===========================================================================
-- 6) Case portant plusieurs actions (§5.1 point 4)
-- ===========================================================================
-- Une Avant-garde en (5,3) peut à la fois ALLER en (5,1) et SORTIR par la
-- colonne 5 : cette case porte deux actions.
push helpers.runTest "case à deux actions : ButtonDialog modal, « Aller » joue le pas", ->
  jeu = vide!
  jeu\poser 5, 3, "avant_garde", 1
  preparer jeu
  def.tap 5, 3
  reinit_affichages!
  helpers.assertEqual def.tap(5, 1), false, "deux actions : dialogue, aucun coup joué"
  d = affiche!
  helpers.assertTrue d.modal, "dialogue modal"
  helpers.assertEqual d.title, "Plusieurs actions possibles ici", "titre du dialogue"
  helpers.assertEqual #d.buttons, 3, "aller + sortir + annuler"
  helpers.assertEqual d.buttons[1][1].text, "Aller en e10", "ordre fixe : aller d'abord"
  helpers.assertEqual d.buttons[2][1].text, "Sortir par e10", "puis sortir"
  helpers.assertEqual d.buttons[3][1].text, "Annuler", "et annuler"
  (bouton_de d, "Aller en e10").callback!
  helpers.assertEqual def.coups_joues!, 1, "le pas est joué"
  helpers.assertEqual def.coups![1], "e8e10", "jeton du pas"
  p = S.jeu\piece 5, 1
  helpers.assertTrue p != nil, "la pièce est sur la case de la rangée de sortie"
  helpers.assertEqual p.type, "avant_garde", "c'est l'Avant-garde"

push helpers.runTest "case à deux actions : « Sortir » ouvre la confirmation", ->
  jeu = vide!
  jeu\poser 5, 3, "avant_garde", 1
  preparer jeu
  def.tap 5, 3
  reinit_affichages!
  def.tap 5, 1
  d = affiche!
  (bouton_de d, "Sortir par e10").callback!
  c = affiche!
  helpers.assertTrue c.modal, "ConfirmBox modal"
  helpers.assertEqual c.text, "Sortir par e10 ?", "confirmation de sortie"
  c.ok_callback!
  helpers.assertEqual def.coups_joues!, 1, "la sortie est jouée"
  helpers.assertEqual def.coups![1], "e8e11", "jeton de sortie"
  helpers.assertEqual S.jeu\score(1), 2, "score = force de l'Avant-garde"

push helpers.runTest "case à deux actions : « Sélectionner » choisit la pièce amie", ->
  -- Une sortie diagonale d'Explorateur passe AU-DESSUS d'une case occupée
  -- (§5.1 point 4) : la case de sortie porte alors « sélectionner » ET
  -- « sortir ». L'Explorateur est sur sa rangée de sortie, en (4,1) ; la
  -- diagonale (4,1) → colonne 5 est une sortie SPÉCIALE, proposée même si la
  -- case (5,1) est occupée par une pièce amie.
  jeu = vide!
  jeu\poser 4, 1, "explorateur", 1
  jeu\poser 5, 1, "sentinelle", 1
  preparer jeu
  def.tap 4, 1
  reinit_affichages!
  def.tap 5, 1
  d = affiche!
  helpers.assertTrue d.modal, "deux actions : dialogue modal"
  helpers.assertEqual d.buttons[1][1].text, "Sélectionner la pièce en e10", "ordre fixe : sélection avant sortie"
  helpers.assertEqual d.buttons[2][1].text, "Sortir par e10", "puis sortie"
  (bouton_de d, "Sélectionner la pièce en e10").callback!
  helpers.assertEqual def.coups_joues!, 0, "sélectionner ne joue rien"
  helpers.assertEqual S.selection.x, 5, "la Sentinelle est sélectionnée"
  helpers.assertEqual S.selection.y, 1, "la Sentinelle est sélectionnée"
  -- La sortie de la Sentinelle est toujours proposée après le changement de
  -- sélection (elle est sur sa rangée de sortie).
  reinit_affichages!
  def.tap 5, 1
  c = affiche!
  helpers.assertEqual c.text,
    "Sortir la Sentinelle en premier gagne la partie. Sortir ?",
    "sortie de la Sentinelle"

-- ===========================================================================
-- 7) Instantanés, .sav et rejeu (§8.2, §8.3)
-- ===========================================================================
push helpers.runTest "exporter / importer : aller-retour complet", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  def.tap 5, 10
  def.tap 5, 9
  carte = S.jeu.hauteurs
  snap = def.exporter!
  S.jeu = vide!
  vider_aide!
  helpers.assertEqual def.importer(snap), true, "instantané relu"
  helpers.assertEqual def.coups_joues!, 1, "un coup rejoué"
  helpers.assertEqual #def.coups!, 1, "journal reconstruit"
  helpers.assertEqual def.coups![1], "e1e2", "même jeton"
  helpers.assertEqual def.joueur_au_trait!, 2, "même trait"
  helpers.assertTrue S.jeu\piece(5, 9) != nil, "même position"
  helpers.assertEqual S.jeu\hauteur(1, 1), carte[1][1], "mêmes hauteurs"
  helpers.assertEqual S.selection, nil, "sélection vidée à l'import"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs e1e2", "dernier coup conservé"
  -- Instantané illisible : refusé, l'état ne change pas.
  helpers.assertEqual def.importer("n'importe quoi"), false, "instantané refusé"
  helpers.assertEqual def.coups_joues!, 1, "état intact"

push helpers.runTest "sauvegarde : traversal.sav relit la partie (mode et graine compris)", ->
  os.execute "mkdir -p tests/tmp"
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  def.tap 5, 10
  def.tap 5, 9
  mode, graine = S.jeu.mode, S.jeu.graine
  h11 = S.jeu\hauteur 1, 1
  helpers.assertTrue def.sauver_sauvegarde!, "fichier écrit"
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  helpers.assertEqual def.coups_joues!, 0, "partie neuve"
  helpers.assertTrue def.charger_sauvegarde!, "fichier relu"
  helpers.assertEqual def.coups_joues!, 1, "le coup est revenu"
  helpers.assertEqual def.coups![1], "e1e2", "même journal"
  helpers.assertEqual S.jeu.mode, mode, "mode de terrain conservé"
  helpers.assertEqual S.jeu.graine, graine, "graine conservée"
  helpers.assertEqual S.jeu\hauteur(1, 1), h11, "mêmes hauteurs"
  helpers.assertEqual S.selection, nil, "sélection vidée"

push helpers.runTest "rejouer : une archive recale la carte depuis son relief", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  def.tap 5, 10
  def.tap 5, 9
  liste = def.coups!
  -- Carte en escalier, indépendante du terrain de la partie en cours.
  carte = [[ (x + y) % 3 for x = 1, 10] for y = 1, 10]
  relief = (Terrain.vers_texte carte)\gsub "%s", ""
  helpers.assertEqual #relief, 100, "relief de 100 caractères"
  helpers.assertTrue def.rejouer(liste, {terrain: "montagnes", graine: 42, relief: relief}), "rejeu accepté"
  helpers.assertEqual S.jeu\hauteur(1, 1), 2, "carte recalée (1,1)"
  helpers.assertEqual S.jeu\hauteur(1, 2), 0, "carte recalée (1,2)"
  helpers.assertEqual S.jeu\hauteur(10, 10), 2, "carte recalée (10,10)"
  helpers.assertEqual def.coups_joues!, 1, "coup rejoué"
  helpers.assertEqual def.coups![1], "e1e2", "même jeton"
  helpers.assertEqual S.jeu.mode, "montagnes", "mode de l'archive"
  helpers.assertEqual S.jeu.graine, 42, "graine de l'archive"
  helpers.assertEqual S.selection, nil, "sélection vidée"
  -- Coup illégal dans l'archive : refus, partie en cours intacte.
  ok, err = def.rejouer {"zz"}, {relief: relief}
  helpers.assertFalse ok, "journal illégal refusé"
  helpers.assertTrue type(err) == "string", "message d'erreur lisible"
  helpers.assertEqual def.coups_joues!, 1, "partie en cours intacte"

push helpers.runTest "rejouer : sans relief, la carte est régénérée depuis terrain/graine", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  mode = S.jeu.mode
  graine = S.jeu.graine
  helpers.assertTrue def.rejouer({}, {terrain: "everest", graine: 7}), "rejeu accepté"
  helpers.assertEqual def.coups_joues!, 0, "aucun coup"
  helpers.assertEqual S.jeu\hauteur(5, 5), 16, "sommet de l'Everest"
  helpers.assertEqual S.jeu\hauteur(1, 1), 0, "coin de l'Everest"
  helpers.assertEqual S.jeu.mode, "everest", "mode fourni par la config"
  helpers.assertEqual S.jeu.graine, 7, "graine fournie par la config"
  -- Sans config : le mode et la graine de la partie en cours sont gardés.
  helpers.assertTrue def.rejouer({}, nil), "rejeu sans config accepté"
  helpers.assertEqual S.jeu.mode, "everest", "mode conservé"
  helpers.assertEqual S.jeu.graine, 7, "graine conservée"
  helpers.assertEqual def.coups_joues!, 0, "aucun coup"
  -- (mode/graine d'origine simplement relus pour la forme)
  helpers.assertTrue mode != nil, "la partie avait un mode résolu"
  helpers.assertTrue graine != nil, "la partie avait une graine"

push helpers.runTest "config_archive : relief de 100 caractères, terrain et graine", ->
  def.nouvelle_partie_humaine {machine: false, joueur: 1}
  c = def.config_archive!
  helpers.assertEqual #c.relief, 100, "100 caractères de hauteurs"
  helpers.assertEqual c.relief\find("\n", 1, true), nil, "aucun saut de ligne"
  helpers.assertEqual c.relief, (Terrain.vers_texte S.jeu.hauteurs)\gsub("%s", ""),
    "relief = carte courante"
  helpers.assertEqual c.terrain, S.jeu.mode, "terrain publié"
  helpers.assertEqual c.graine, S.jeu.graine, "graine publiée"
  h = Terrain.depuis_texte c.relief
  helpers.assertTrue h != nil, "le relief publié se relit"
  helpers.assertEqual h[1][1], S.jeu.hauteurs[1][1], "mêmes hauteurs"

-- ===========================================================================
-- 8) Textes de fin de partie (§5.4)
-- ===========================================================================
push helpers.runTest "texte de fin : un libellé de raison par cas du §5.4", ->
  jeu = vide!
  jeu\poser 5, 5, "explorateur", 1
  jeu\poser 3, 3, "sentinelle", 2
  preparer jeu
  jeu.fin_partie = {vainqueur: "nulle", raison: "limite", detail: "avancee"}
  helpers.assertTrue def.est_finie!, "partie finie"
  helpers.assertEqual def.resultat_partie!, "1/2-1/2", "nulle"
  helpers.assertEqual (def.texte_statut!)[1],
    "Partie finie : partie nulle (limite de 200 coups à l'avancée, 0 à 0)", "limite à l'avancée"
  jeu.fin_partie = {vainqueur: 1, raison: "limite", detail: "points"}
  helpers.assertEqual (def.texte_statut!)[1],
    "Partie finie : les blancs gagnent (limite de 200 coups aux points, 0 à 0)", "limite aux points"
  jeu.fin_partie = {vainqueur: 2, raison: "blocage"}
  helpers.assertEqual (def.texte_statut!)[1],
    "Partie finie : les noirs gagnent (aucun coup possible, 0 à 0)", "blocage"
  helpers.assertEqual def.resultat_partie!, "0-1", "victoire des noirs"
  jeu.fin_partie = {vainqueur: 1, raison: "repetition"}
  helpers.assertEqual (def.texte_statut!)[1],
    "Partie finie : les blancs gagnent (répétition de position, 0 à 0)", "répétition"
  jeu.fin_partie = {vainqueur: 2, raison: "deux_pieces"}
  helpers.assertEqual (def.texte_statut!)[1],
    "Partie finie : les noirs gagnent (deux pièces sorties, 0 à 0)", "deux pièces"
  jeu.fin_partie = {vainqueur: 2, raison: "elimination"}
  helpers.assertEqual (def.texte_statut!)[1],
    "Partie finie : les noirs gagnent (plus aucune pièce adverse, 0 à 0)", "élimination"
  helpers.assertEqual def.tap(5, 5), false, "aucun tap après la fin"

-- ===========================================================================
-- 9) Surcouche d'aide (§7)
-- ===========================================================================
push helpers.runTest "dessiner : sélection seule sans aide, surcouche complète avec aide", ->
  jeu = vide!
  jeu\poser 5, 3, "explorateur", 1
  jeu\poser 5, 4, "explorateur", 2     -- cible d'attaque (force 1 contre 1)
  preparer jeu
  def.tap 5, 3
  rendus = {}
  def.dessiner {}, 40, {nuit: false, orientation: false, aide: false}
  helpers.assertEqual #rendus, 1, "un appel au rendu"
  r = rendus[1]
  helpers.assertEqual r.jeu, S.jeu, "le moteur courant est transmis"
  helpers.assertEqual r.u, 40, "la taille de case est transmise"
  helpers.assertEqual r.opts.selection.x, 5, "sélection transmise"
  helpers.assertEqual r.opts.selection.y, 3, "sélection transmise"
  helpers.assertEqual r.opts.dests, nil, "sans aide : aucune destination"
  helpers.assertEqual r.opts.attaques, nil, "sans aide : aucune attaque"
  helpers.assertEqual r.opts.sorties, nil, "sans aide : aucune sortie"
  -- Avec l'aide : destinations, attaques et chevrons (§7).
  def.dessiner {}, 40, {nuit: false, orientation: false, aide: true}
  o = rendus[2].opts
  helpers.assertTrue #o.dests > 0, "des destinations"
  helpers.assertEqual #o.attaques, 1, "une cible d'attaque"
  helpers.assertEqual o.attaques[1].x, 5, "colonne de la cible"
  helpers.assertEqual o.attaques[1].y, 4, "rangée de la cible"
  helpers.assertEqual o.attaques[1].reste, 4, "mouvement restant après l'attaque"
  helpers.assertEqual o.camp_sortie, 1, "le camp 1 sort par le haut"
  helpers.assertTrue #o.sorties > 0, "des colonnes de sortie"
  -- Le mouvement restant est budget − coût (§7).
  reste_de = (x, y) ->
    for d in *o.dests
      return d.reste if d.x == x and d.y == y
    nil
  helpers.assertEqual reste_de(6, 3), 4, "un pas : 5 − 1"
  helpers.assertEqual reste_de(5, 1), 3, "deux pas : 5 − 2"
  -- Le dernier coup est transmis (cadre gris).
  def.tap 6, 3
  rendus = {}
  def.dessiner {}, 40, {nuit: false, orientation: false, aide: false}
  dernier = rendus[1].opts.dernier
  helpers.assertTrue dernier != nil, "dernier coup transmis"
  helpers.assertEqual dernier.x1, 5, "origine du dernier coup"
  helpers.assertEqual dernier.y1, 3, "origine du dernier coup"
  helpers.assertEqual dernier.x2, 6, "arrivée du dernier coup"
  helpers.assertEqual dernier.y2, 3, "arrivée du dernier coup"

-- ===========================================================================
-- 10) Machine : copie de position, coup du controleur, tour de la machine
-- ===========================================================================
push helpers.runTest "position_ia : copie independante, le jeu vivant ne bouge pas", ->
  -- Position REELLE (l'export du moteur est un journal rejoue : une position
  -- bricolee avec `vide` + `poser` ne serait pas serialisable).
  def.nouvelle_partie_humaine {machine: true, joueur: 1}
  avant = def.exporter!
  n_coups = #(S.jeu\coups!)
  n_journal = def.coups_joues!
  p = def.position_ia!
  helpers.assertTrue p != nil, "une position pour le controleur"
  helpers.assertTrue p != S.jeu, "ce n'est pas le jeu vivant"
  helpers.assertEqual p\joueur!, 1, "meme camp au trait"
  helpers.assertEqual #(p\coups!), n_coups, "meme liste de coups que le vivant"
  -- `bg_search` joue et annule sur la copie : le vivant doit rester intact.
  p\jouer (p\coups!)[1]
  helpers.assertEqual p\joueur!, 2, "la copie a bien avance"
  helpers.assertEqual def.coups_joues!, n_journal, "aucun coup joue sur le vivant"
  helpers.assertEqual def.exporter!, avant, "instantane du vivant inchange"
  helpers.assertEqual #(S.jeu\coups!), n_coups, "coups du vivant intacts"
  helpers.assertEqual S.jeu\joueur!, 1, "le trait du vivant n'a pas change"

push helpers.runTest "appliquer_coup_machine : joue le coup du controleur sur S.jeu", ->
  def.nouvelle_partie_humaine {machine: true, joueur: 1}
  def.tap 5, 10
  helpers.assertTrue S.selection != nil, "une piece est selectionnee"
  p = def.position_ia!
  coup = (p\coups!)[1]
  jeton = p\jeton coup
  helpers.assertTrue def.appliquer_coup_machine(coup, p), "le coup est joue"
  helpers.assertEqual S.selection, nil, "selection videe"
  helpers.assertEqual def.coups_joues!, 1, "un coup au compteur"
  helpers.assertEqual (def.coups!)[1], jeton, "le meme jeton entre au journal"
  helpers.assertEqual S.jeu\joueur!, 2, "le trait a change"
  -- Machine sans coup (ou jeton absent) : rien ne change, faux.
  helpers.assertFalse def.appliquer_coup_machine(nil, p), "aucun coup : rien"
  helpers.assertFalse def.appliquer_coup_machine({x1: 1, y1: 1, x2: 1, y2: 1}, p),
    "coup etranger : rien"
  helpers.assertEqual def.coups_joues!, 1, "compteur inchange"

push helpers.runTest "tour de la machine : a_la_machine et cote_humain", ->
  cfg = {machine: true, joueur: 1}
  -- Au trait du joueur 1 : c'est l'humain.
  jeu = vide 1
  jeu\poser 5, 5, "explorateur", 1
  jeu\poser 5, 6, "explorateur", 2
  preparer jeu
  helpers.assertTrue def.cote_humain(cfg), "l'humain est au trait"
  helpers.assertFalse def.a_la_machine(cfg), "pas encore a la machine"
  -- Au trait du joueur 2 : c'est la machine.
  jeu2 = vide 2
  jeu2\poser 5, 5, "explorateur", 1
  jeu2\poser 5, 6, "explorateur", 2
  preparer jeu2
  helpers.assertFalse def.cote_humain(cfg), "l'humain n'est pas au trait"
  helpers.assertTrue def.a_la_machine(cfg), "c'est a la machine"
  -- Humain camp 2 : les roles s'inversent.
  cfg2 = {machine: true, joueur: 2}
  helpers.assertTrue def.cote_humain(cfg2), "l'humain (camp 2) est au trait"
  helpers.assertFalse def.a_la_machine(cfg2), "ce n'est pas a la machine"
  -- Partie finie : plus aucune reflection, meme au trait de la machine.
  jeu2.fin_partie = {vainqueur: 1, raison: "blocage"}
  helpers.assertFalse def.a_la_machine(cfg), "partie finie : aucune reflection"
  -- Deux humains : les deux camps sont humains, jamais la machine.
  preparer (vide 1)
  cfg3 = {machine: false, joueur: 2}
  helpers.assertTrue def.cote_humain(cfg3), "deux humains, camp 1 au trait"
  helpers.assertFalse def.a_la_machine(cfg3), "deux humains : jamais la machine"

push helpers.runTest "machine : bg_search fournit un coup que appliquer_coup_machine joue", ->
  def.nouvelle_partie_humaine {machine: true, joueur: 1}
  -- Un coup humain pour passer le trait au camp 2 (la machine).
  def.tap 5, 10
  def.tap 5, 9
  helpers.assertEqual def.joueur_au_trait!, 2, "aux noirs : a la machine"
  Recherche = require "bg_search"
  p = def.position_ia!
  coup = Recherche.meilleur_coup p, {niveau: 1}
  helpers.assertTrue coup != nil, "un coup du moteur"
  jeton = p\jeton coup
  helpers.assertTrue def.appliquer_coup_machine(coup, p), "le coup est joue"
  helpers.assertEqual def.coups_joues!, 2, "un coup de plus au compteur"
  helpers.assertEqual (def.coups!)[2], jeton, "le jeton du moteur entre au journal"
  helpers.assertEqual S.jeu\joueur!, 1, "le trait repasse au camp 1"
  helpers.assertEqual #p\coups_joues!, 1, "la copie du controleur reste intacte"

-- ===========================================================================
-- Rapport
-- ===========================================================================
-- Ouverture sans partie sauvegardee : la base interroge le def avant toute
-- nouvelle partie (bug trouve dans l'emulateur : S.jeu etait nil).
push helpers.runTest "module charge : une partie existe avant toute nouvelle partie", ->
  package.loaded["board_games_traversal"] = nil
  M = require "board_games_traversal"
  helpers.assertTrue M.S.jeu != nil, "S.jeu cree au chargement"
  helpers.assertEqual M.def.joueur_au_trait!, 1, "joueur_au_trait sans nouvelle partie"
  helpers.assertTrue #M.def.texte_statut! >= 1, "texte_statut sans nouvelle partie"

os.exit 1 if not helpers.report results
print "All tests passed"

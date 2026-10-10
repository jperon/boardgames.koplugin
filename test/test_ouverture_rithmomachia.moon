-- test/test_ouverture_rithmomachia.moon
-- Contrat d'ouverture du jeu Rithmomachie (module partagé bg_ouverture +
-- intégration board_games_rithmomachia) :
--   * partie sauvegardée non terminée -> reprise directe, AUCUN dialogue ;
--   * aucune sauvegarde, ou partie terminée -> nouvelle partie à deux
--     joueurs avec les conditions de victoire mémorisées (ou {bonis, seuil
--     100}), AUCUN dialogue ;
--   * bouton « Nouvelle partie… » -> confirmation s'il reste au moins un
--     coup, puis écran des conditions, puis dialogue adversaire/couleur/
--     niveau (modaux) ;
--   * réglages choisis mémorisés (niveau, couleur, conditions) ; quand
--     l'humain prend les noirs, la machine joue immédiatement ;
--   * fin de partie -> sauvegarde marquée `finie=1`.
--
-- Tout se passe avec le faux KOReader : la sauvegarde est injectée
-- (Plateau.chemin_sauvegarde) et les réglages par Reglages.new_settings.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

-- Le double de blitbuffer de faux_koreader n'a ni blitFrom ni free (et son
-- .lua compilé ne renvoie qu'un setRotation : les lignes `cle: valeur` d'une
-- suite de constructeurs sont des instructions séparées en MoonScript), et le
-- double de TextWidget n'a pas de setText : .dessiner! a besoin des deux.
BB = package.loaded["ffi/blitbuffer"]
_new_bb = BB.new
BB.new = (w, h) ->
  o = _new_bb w, h
  o or= {}
  o.fill = ->
  o.paintRect = ->
  o.paintCircle = ->
  o.blitFrom = ->
  o.free = ->
  o.getWidth = -> w
  o.getHeight = -> h
  o
TW = package.loaded["ui/widget/textwidget"]
TW.setText = (txt) => @text = txt

V = require "victoires_ui"
Moteur = require "ai_rithmomachia"
BG = require "bg_ouverture"

-- Double d'adversaire : aucune réelle réflexion, mais l'appel est compté
-- (« si c'est le tour de la machine, elle se remet à réfléchir »).
OBS = {reflexions: {}}
package.loaded["adversaire"] = {
  nouveau: (opts) ->
    {
      reflechir: (jeu, rappel) -> OBS.reflexions[#OBS.reflexions + 1] = opts
      annuler: -> true
      fermer: -> true
    }
}

Rithmo = require "board_games_rithmomachia"
Plateau = Rithmo.Plateau

results = {}
push = (v) -> results[#results + 1] = v

dernieraffiche = -> faux.UIManager.affichages[#faux.UIManager.affichages]
reinit_affichages = ->
  faux.UIManager.affichages = {}
  faux.UIManager.fermetures = {}
reinit_reflexions = -> OBS.reflexions = {}

SAUV = "/tmp/bg_test_rithmo_partie.sav"

-- Réglages mémorisés injectés dans un magasin en mémoire.
STORE = {}
BG.Reglages.data_dir = "/tmp/bg_test_rithmo_reglages"
BG.Reglages.new_settings = (chemin) ->
  data = STORE[chemin]
  unless data
    data = {}
    STORE[chemin] = data
  {
    readSetting: (_, cle) -> data[cle]
    saveSetting: (_, cle, v) -> data[cle] = v
    flush: -> true
    close: -> true
  }

reinit_reglages = ->
  for c in *[k for k in pairs STORE]
    STORE[c] = nil

ecrire_sauvegarde = (txt) ->
  os.remove SAUV
  f = io.open SAUV, "w"
  error "écriture impossible : #{SAUV}" unless f
  f\write txt
  f\close!

lire_fichier = (chemin) ->
  f = io.open chemin, "r"
  return nil unless f
  txt = f\read "*a"
  f\close!
  txt

-- Texte de sauvegarde au format écrit par .sauver (export moteur + cfg=,
-- coups=, finie=).
texte_sauvegarde = (opts) ->
  opts or= {}
  jeu = opts.jeu or Moteur.nouveau {victoires: opts.victoires or V.defaut!, nul_apres: 100}
  "#{jeu\exporter!}\ncfg=#{opts.machine and 1 or 0},#{opts.joueur or 1},#{opts.niveau or 5},100" ..
    "\ncoups=#{opts.coups or 0}\nfinie=#{opts.finie and 1 or 0}"

-- Plateau complet (init compris) instancié à la main : le `new` du faux
-- KOReader n'appelle pas `_init`, donc pas `ges_events`.
nouveau_plateau = ->
  p = setmetatable {ges_events: {}, chemin_sauvegarde: SAUV}, {__index: Plateau}
  p\init!
  p

-- ==========================================================================
-- 1. Ouverture : reprise directe ou nouvelle partie humaine, jamais de
--    dialogue.
-- ==========================================================================

push helpers.runTest "ouverture : sans sauvegarde -> nouvelle partie humaine, aucun dialogue", ->
  os.remove SAUV
  reinit_reglages!
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertFalse p.machine, "deux joueurs (humain contre humain)"
  helpers.assertEqual p.coups_joues, 0, "aucun coup"
  helpers.assertEqual #OBS.reflexions, 0, "pas de machine"
  helpers.assertEqual p.jeu.trait, V.NOIR, "les Noirs commencent (référence)"
  helpers.assertFalse p.jeu\vainqueur!, "partie jouable"
  helpers.assertTrue p.victoires.bonis, "condition par défaut : bonis"
  helpers.assertEqual p.victoires.bonis.seuil, 100, "seuil 100 par défaut"
  helpers.assertEqual V.compter(p.victoires), 1, "une seule condition par défaut"

-- Dans la rithmomachie les Noirs commencent (docs/regles/rithmomachia-
-- reference.md) : au tour de la machine à l'ouverture = l'humain a les Blancs.
push helpers.runTest "ouverture : partie en cours -> reprise directe, aucun dialogue", ->
  ecrire_sauvegarde texte_sauvegarde {machine: true, joueur: 1, niveau: 7, coups: 4}
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertTrue p.machine, "partie contre machine reprise"
  helpers.assertEqual p.couleur_humain, V.BLANC, "l'humain avait les blancs"
  helpers.assertEqual p.niveau, 7, "niveau repris de la sauvegarde"
  helpers.assertEqual p.coups_joues, 4, "compteur de coups repris"
  helpers.assertTrue p.adversaire, "adversaire préparé"
  helpers.assertTrue p.reflexion, "la machine se remet à réfléchir"
  helpers.assertEqual #OBS.reflexions, 1, "un appel de réflexion machine"
  helpers.assertTrue p.victoires.bonis, "conditions de victoire de la partie"
  helpers.assertEqual p.nul_apres, 100, "règle du nul reprise"

push helpers.runTest "ouverture : partie contre machine où c'est à l'humain -> pas de réflexion", ->
  ecrire_sauvegarde texte_sauvegarde {machine: true, joueur: 2, niveau: 7, coups: 5}
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertTrue p.machine, "partie contre machine reprise"
  helpers.assertEqual p.couleur_humain, V.NOIR, "l'humain avait les noirs (et le trait)"
  helpers.assertEqual #OBS.reflexions, 0, "c'est au joueur de jouer"
  helpers.assertFalse p.reflexion, "pas de réflexion machine"

push helpers.runTest "ouverture : partie terminée -> nouvelle partie humaine, aucun dialogue", ->
  ecrire_sauvegarde texte_sauvegarde {machine: true, joueur: 2, niveau: 9, coups: 30, finie: true}
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertFalse p.machine, "la partie terminée n'est pas reprise"
  helpers.assertEqual p.coups_joues, 0, "nouvelle partie à zéro"
  helpers.assertEqual #OBS.reflexions, 0, "pas de machine"
  helpers.assertEqual p.jeu.trait, V.NOIR, "position initiale"

push helpers.runTest "ouverture : conditions de victoire mémorisées servent de défaut", ->
  os.remove SAUV
  reinit_reglages!
  BG.Reglages.sauver "rithmomachia", {niveau: 8, joueur: 2, victoires: {pyramide: {}}}
  reinit_affichages!
  p = nouveau_plateau!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue"
  helpers.assertTrue p.victoires.pyramide, "condition mémorisée reprise"
  helpers.assertFalse p.victoires.bonis, "les conditions par défaut sont remplacées"
  helpers.assertEqual p.niveau, 8, "niveau mémorisé"
  reinit_reglages!

push helpers.runTest "ouverture : config de victoire illisible -> défaut {bonis, 100}", ->
  os.remove SAUV
  reinit_reglages!
  BG.Reglages.sauver "rithmomachia", {niveau: 4, victoires: {bonis: {seuil: -5}}}
  reinit_affichages!
  p = nouveau_plateau!
  helpers.assertTrue p.victoires.bonis, "condition par défaut"
  helpers.assertEqual p.victoires.bonis.seuil, 100, "seuil par défaut"
  helpers.assertEqual p.niveau, 4, "niveau mémorisé conservé"
  reinit_reglages!

-- ==========================================================================
-- 2. Fin de partie : la sauvegarde est marquée terminée.
-- ==========================================================================

push helpers.runTest "fin de partie : sauvegarde marquée finie=1", ->
  jeu = Moteur.nouveau {victoires: V.defaut!, nul_apres: 100}
  termine = Moteur.importer (jeu\exporter!\gsub "gagnant=", "gagnant=1")
  helpers.assertEqual termine\vainqueur!, 1, "partie gagnante importée"
  ecrire_sauvegarde "#{termine\exporter!}\ncfg=0,1,5,100\ncoups=20\nfinie=0"
  reinit_affichages!
  p = nouveau_plateau!
  -- L'ouverture ignore une partie déjà terminée (nouvelle partie humaine)…
  helpers.assertFalse p.machine, "partie terminée non reprise"
  -- …et une écriture ultérieure porte le marqueur `finie=1`.
  p.jeu = termine
  p\sauver!
  txt = lire_fichier SAUV
  helpers.assertTrue txt and txt\find("finie=1", 1, true), "marqueur finie=1 écrit"
  helpers.assertTrue txt\find("coups=", 1, true), "compteur de coups écrit"

-- ==========================================================================
-- 3. Bouton « Nouvelle partie… » : confirmation, conditions, dialogue.
-- ==========================================================================

push helpers.runTest "bouton : partie avec coups -> ConfirmBox de confirmation modal", ->
  ecrire_sauvegarde texte_sauvegarde {machine: false, joueur: 1, niveau: 5, coups: 2}
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  p\nouvelle_partie!
  helpers.assertEqual #faux.UIManager.affichages, 1, "seule la confirmation s'ouvre"
  d = dernieraffiche!
  helpers.assertTrue d.modal, "ConfirmBox modal"
  helpers.assertEqual d.text, "Abandonner la partie en cours ?", "texte demandé"
  helpers.assertTrue d.ok_callback, "bouton Oui branché"

push helpers.runTest "bouton : confirmation OK -> écran des conditions modal", ->
  reinit_affichages!
  p = nouveau_plateau!
  p\nouvelle_partie!
  dernieraffiche!\ok_callback!
  helpers.assertEqual #faux.UIManager.affichages, 2, "écran des conditions ouvert ensuite"
  d = dernieraffiche!
  helpers.assertTrue d.modal, "ButtonDialog modal"
  helpers.assertEqual d.title, "Conditions de victoire", "écran des conditions"
  helpers.assertTrue p.vsel.bonis, "condition mémorisée pré-cochée"
  helpers.assertTrue d.buttons, "lignes de conditions construites"

push helpers.runTest "bouton : validation des conditions -> dialogue adversaire modal", ->
  reinit_affichages!
  p = nouveau_plateau!
  p\nouvelle_partie!
  dernieraffiche!\ok_callback!
  p\valider_victoires!
  opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue opts, "dialogue_partie ouvert"
  helpers.assertEqual opts.titre, "Rithmomachie", "titre du dialogue (tel quel)"
  helpers.assertTrue opts.machine_possible, "machine possible (IA interne)"
  helpers.assertEqual type(opts.rappel), "function", "rappel en fonction simple"
  helpers.assertEqual p.coups_joues, 2, "partie en cours intacte avant le choix"
  helpers.assertTrue p.victoires_attente, "conditions engagées à la validation"

push helpers.runTest "bouton : sans coup en cours -> pas de confirmation", ->
  os.remove SAUV
  reinit_affichages!
  p = nouveau_plateau!
  p\nouvelle_partie!
  helpers.assertEqual #faux.UIManager.affichages, 1, "on va droit à l'écran des conditions"
  helpers.assertEqual dernieraffiche!.title, "Conditions de victoire"

-- ==========================================================================
-- 4. Application de la config : réglages mémorisés, la machine joue.
-- ==========================================================================

-- Les Noirs commencent : c'est donc en prenant les Blancs que la machine
-- (les Noirs) joue immédiatement ; avec les Noirs la main est à l'humain.
push helpers.runTest "dialogue : blancs choisis -> machine joue immédiatement, réglages mémorisés", ->
  os.remove SAUV
  reinit_reglages!
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  p\nouvelle_partie!
  p\valider_victoires!
  opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue opts, "dialogue_partie ouvert"
  helpers.assertEqual opts.titre, "Rithmomachie", "titre du dialogue"
  opts.rappel {machine: true, joueur: 1, niveau: 9}
  helpers.assertTrue p.machine, "partie contre machine"
  helpers.assertEqual p.couleur_humain, V.BLANC, "humain = blancs"
  helpers.assertEqual p.niveau, 9
  helpers.assertEqual p.coups_joues, 0, "nouvelle partie"
  helpers.assertEqual #OBS.reflexions, 1, "la machine joue immédiatement"
  r = BG.Reglages.charger "rithmomachia"
  helpers.assertEqual r.niveau, 9, "niveau mémorisé"
  helpers.assertEqual r.joueur, 1, "couleur mémorisée"
  helpers.assertTrue r.victoires and r.victoires.bonis, "conditions mémorisées"
  txt = lire_fichier SAUV
  helpers.assertTrue txt and txt\find("coups=0", 1, true), "sauvegarde de la nouvelle partie"
  helpers.assertTrue txt\find("cfg=1,1,9", 1, true), "config écrite dans la sauvegarde"

push helpers.runTest "dialogue : noirs choisis -> main à l'humain, aucune réflexion", ->
  os.remove SAUV
  reinit_reglages!
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  p\nouvelle_partie!
  p\valider_victoires!
  opts = faux.DialoguePartieCaptures.dernier
  opts.rappel {machine: true, joueur: 2, niveau: 4}
  helpers.assertTrue p.machine, "partie contre machine"
  helpers.assertEqual p.couleur_humain, V.NOIR, "humain = noirs"
  helpers.assertEqual #OBS.reflexions, 0, "le trait est aux noirs : c'est à l'humain"
  helpers.assertEqual BG.Reglages.charger("rithmomachia").joueur, 2, "couleur mémorisée"

push helpers.runTest "dialogue : deux joueurs -> aucune réflexion machine", ->
  os.remove SAUV
  reinit_reglages!
  reinit_affichages!
  reinit_reflexions!
  p = nouveau_plateau!
  p\nouvelle_partie!
  p\valider_victoires!
  opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue opts, "dialogue_partie ouvert"
  opts.rappel {machine: false, joueur: 1, niveau: 5}
  helpers.assertFalse p.machine, "humain contre humain"
  helpers.assertEqual #OBS.reflexions, 0, "pas de machine"
  helpers.assertEqual p.coups_joues, 0

-- ==========================================================================
-- 5. Coup humain : une destination unique doit jouer le coup (le champ
--    `choix` d'un coup de mouvement est une table VIDE, piège qui ouvrait
--    à tort le dialogue « Plusieurs coups possibles ici »).
-- ==========================================================================

push helpers.runTest "coup : destination unique -> coup joué, aucun dialogue de choix", ->
  os.remove SAUV
  reinit_reglages!
  reinit_affichages!
  p = nouveau_plateau!
  -- Plateau de test 600x800 -> u = 50 ; Noirs au trait : NR9 en (3,13).
  p\onTap nil, {pos: {x: 125, y: 625}}
  helpers.assertEqual p.selection[1], 3, "pièce sélectionnée (colonne)"
  helpers.assertEqual p.selection[2], 13, "pièce sélectionnée (ligne)"
  helpers.assertEqual #p.dests, 2, "deux destinations (diagonales)"
  p\onTap nil, {pos: {x: 175, y: 575}}
  helpers.assertEqual p.dialogue_choix, nil, "aucun dialogue de choix"
  helpers.assertEqual p.coups_joues, 1, "le coup est joué"
  helpers.assertTrue p.jeu\piece(4, 12), "la pièce est arrivée"
  helpers.assertFalse p.jeu\piece(3, 13), "la case de départ est vide"
  helpers.assertTrue lire_fichier(SAUV)\find("coups=1", 1, true), "compteur sauvegardé"

push helpers.runTest "coup : destination ambiguë -> dialogue de choix modal (2 coups + Annuler)", ->
  reinit_affichages!
  p = nouveau_plateau!
  ai = Moteur.vide!
  ai\placer_pyramide V.BLANC, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide V.NOIR, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = V.BLANC
  p.jeu = ai
  p.coups_joues = 0
  p\onTap nil, {pos: {x: 125, y: 125}} -- (3,3)
  helpers.assertTrue p.dests, "sélection faite"
  p\onTap nil, {pos: {x: 175, y: 175}} -- (4,4)
  d = dernieraffiche!
  helpers.assertTrue d.modal, "dialogue de choix modal"
  helpers.assertEqual #d.buttons, 3, "2 lectures du coup + Annuler"
  helpers.assertEqual p.coups_joues, 0, "rien n'est joué avant le choix"

-- ==========================================================================
-- 6. Garde-fous sur la source.
-- ==========================================================================

push helpers.runTest "source : bouton présent, appui long supprimé, rappels en ->", ->
  f = io.open "board_games_rithmomachia.moon", "r"
  helpers.assertTrue f, "fichier source présent"
  src = f\read "*a"
  f\close!
  helpers.assertFalse src\find(".onHold = =>", 1, true), "l'appui long (remise à zéro) est supprimé"
  helpers.assertTrue src\find(".nouvelle_partie = =>", 1, true), "méthode du bouton définie"
  helpers.assertTrue src\find("rappel: -> @nouvelle_partie!", 1, true), "rappel du bouton en ->"
  helpers.assertTrue src\find("Abandonner la partie en cours ?", 1, true), "texte de confirmation"
  helpers.assertTrue src\find("texte: \"Nouvelle partie…\"", 1, true), "libellé du bouton"
  helpers.assertTrue src\find("modal: true", 1, true), "dialogues modaux"
  helpers.assertFalse src\find("rappel: (cfg) =>", 1, true), "rappel dialogue en ->"
  helpers.assertTrue src\find("rappel: (cfg) ->", 1, true), "rappel dialogue en -> (existant)"
  helpers.assertTrue src\find("if res.choix and #res.choix > 0", 1, true), "choix ambigu = liste de coups non vide"

os.remove SAUV
os.exit 1 if not helpers.report results
print "All tests passed"

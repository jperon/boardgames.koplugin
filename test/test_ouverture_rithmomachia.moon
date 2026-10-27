-- test/test_ouverture_rithmomachia.moon
-- Contrat d'ouverture de la rithmomachie APRES migration sur bg_plateau :
--   * aucune sauvegarde -> nouvelle partie a deux joueurs, AUCUN dialogue ;
--   * partie sauvegardee non terminee -> reprise directe (adversaire, couleur,
--     niveau ET conditions de victoire) ;
--   * machine au trait -> la machine se remet a reflechir, et sa reponse est
--     appliquee au plateau ;
--   * partie terminee -> non reprise ;
--   * bouton « Nouvelle partie » -> confirmation si un coup est joue, puis
--     ecran des conditions de victoire, puis dialogue adversaire/couleur ;
--   * conditions memorisees (Reglages) et conditions de la partie sauvegardee
--     restent lisibles (ancien format export+coups+cfg+finie) ;
--   * fin de partie -> la sauvegarde porte finie=1.
--
-- Adaptation post-migration : l'ancien test pilotait les methodes maison du
-- plateau (p.machine, p.victoires, p.onTap, p.nouveau...). Celles-ci ont disparu
-- au profit de la base bg_plateau (deja couverte par test_bg_plateau) et du
-- `def` du jeu. On verifie ici les MEMES intentions via la base, le `def` et
-- l'etat partage expose (Rithmo.S).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
B = require "bg_ouverture"
Reglages = B.Reglages
Historique = require("bg_historique").Historique
V = require "victoires_ui"
Moteur = require "ai_rithmomachia"

-- Doubles supplementaires absents de faux_koreader, necessaires a la base et au
-- dessin (sprites) : widgets de la barre, boites de texte, blitbuffer complet.
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
BB = package.loaded["ffi/blitbuffer"]
BB.new = (largeur, hauteur) ->
  {
    fill: (->)
    getWidth: -> (largeur or 0)
    getHeight: -> (hauteur or 0)
    paintCircle: (->)
    paintRect: (->)
    blitFrom: (->)
    free: (->)
    setRotation: (->)
    rotatedCopy: (deg) => {getWidth: (=> @_l), getHeight: (=> @_h), _l: @getWidth!, _h: @getHeight!, free: (->), blitFrom: (->)}
  }

-- Double d'adversaire : enregistre les reflexions (et le rappel) sans calculer.
OBS = {reflexions: {}}
package.loaded["adversaire"] = {
  nouveau: (opts) ->
    {
      opts: opts
      reflechir: (self, pos, rappel) ->
        OBS.reflexions[#OBS.reflexions + 1] = {opts: opts, pos: pos, rappel: rappel}
        true
      annuler: (->)
      fermer: (->)
    }
}

Rithmo = require "board_games_rithmomachia"
Plateau = Rithmo.Plateau
def = Rithmo.def
S = Rithmo.S

-- Reglages : stockage en memoire (pas de LuaSettings en test pur).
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
DOSSIER = (require "datastorage")\getDataDir!
SAV = "#{DOSSIER}/rithmomachia_partie.sav"
CSAV = "#{DOSSIER}/rithmomachia_config.sav"

results = {}
push = (v) -> results[#results + 1] = v

derniere = -> faux.UIManager.affichages[#faux.UIManager.affichages]
reinit_affichages = ->
  faux.UIManager.affichages = {}
  faux.UIManager.fermetures = {}
reinit_reflexions = -> OBS.reflexions = {}
reinit_reglages = ->
  for c in *[k for k in pairs store]
    store[c] = nil

ecrire_sauvegarde = (txt) ->
  os.remove SAV
  f = io.open SAV, "w"
  error "écriture impossible : #{SAV}" unless f
  f\write txt
  f\close!

lire_fichier = (chemin) ->
  f = io.open chemin, "r"
  return nil unless f
  txt = f\read "*a"
  f\close!
  txt

-- Sauvegarde au format ecrit par def.sauver_sauvegarde (export moteur + coups
-- inclus dans exporter! + cfg= + finie=).
texte_sauvegarde = (opts) ->
  opts or= {}
  jeu = opts.jeu or Moteur.nouveau {victoires: opts.victoires or V.defaut!, nul_apres: 100}
  "#{jeu\exporter!}\ncoups=#{opts.coups or 0}" ..
    "\ncfg=#{opts.machine and 1 or 0},#{opts.joueur or 1},#{opts.niveau or 5},100" ..
    "\nfinie=#{opts.finie and 1 or 0}"

-- Plateau complet (init compris) : c'est `init` qui joue toute l'ouverture.
plateau_init = ->
  o = setmetatable {ges_events: {}}, {__index: Plateau}
  o\init!
  o

-- Point ecran (repere KOReader, sans decalage) du centre de la case (c, r).
position_case = (o, c, r) ->
  p = o.disposition.plateau
  {x: p.x + (c - 0.5) * o.u, y: p.y + (r - 0.5) * o.u}

trouver_bouton = (dlg, motif) ->
  for ligne in *dlg.buttons
    for b in *ligne
      return b if b.text and b.text\find(motif, 1, true)
  nil

-- ==========================================================================
-- 1. Ouverture sans dialogue
-- ==========================================================================

push helpers.runTest "ouverture : sans sauvegarde -> nouvelle partie humaine, aucun dialogue", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_affichages!
  reinit_reflexions!
  o = plateau_init!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertFalse o.config.machine, "deux joueurs (humain contre humain)"
  helpers.assertEqual def.coups_joues!, 0, "aucun coup"
  helpers.assertEqual #OBS.reflexions, 0, "pas de machine"
  helpers.assertEqual S.jeu.trait, V.NOIR, "les Noirs commencent (référence)"
  helpers.assertFalse S.jeu\vainqueur!, "partie jouable"
  helpers.assertTrue S.victoires.bonis, "condition par défaut : bonis"
  helpers.assertEqual S.victoires.bonis.seuil, 100, "seuil 100 par défaut"

-- Dans la rithmomachie les Noirs commencent : la machine (les Noirs) joue donc
-- d'emblee quand l'humain prend les Blancs.
push helpers.runTest "ouverture : partie en cours -> reprise directe, machine au trait", ->
  os.remove CSAV
  ecrire_sauvegarde texte_sauvegarde {machine: true, joueur: 1, niveau: 7, coups: 4}
  reinit_affichages!
  reinit_reflexions!
  o = plateau_init!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertTrue o.config.machine, "partie contre machine reprise"
  helpers.assertEqual o.config.joueur, V.BLANC, "l'humain avait les blancs"
  helpers.assertEqual o.config.niveau, 7, "niveau repris de la sauvegarde"
  helpers.assertEqual def.coups_joues!, 4, "compteur de coups repris"
  helpers.assertEqual #OBS.reflexions, 1, "la machine se remet à réfléchir"

push helpers.runTest "ouverture : partie machine où c'est à l'humain -> pas de réflexion", ->
  os.remove CSAV
  ecrire_sauvegarde texte_sauvegarde {machine: true, joueur: 2, niveau: 7, coups: 5}
  reinit_affichages!
  reinit_reflexions!
  o = plateau_init!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertTrue o.config.machine, "partie contre machine reprise"
  helpers.assertEqual o.config.joueur, V.NOIR, "l'humain avait les noirs (et le trait)"
  helpers.assertEqual #OBS.reflexions, 0, "c'est au joueur de jouer"
  helpers.assertFalse o.machine_reflechit, "pas de réflexion machine"

push helpers.runTest "ouverture : partie terminée -> nouvelle partie humaine", ->
  os.remove CSAV
  ecrire_sauvegarde texte_sauvegarde {machine: true, joueur: 2, niveau: 9, coups: 30, finie: true}
  reinit_affichages!
  reinit_reflexions!
  o = plateau_init!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue ouvert"
  helpers.assertFalse o.config.machine, "la partie terminée n'est pas reprise"
  helpers.assertEqual def.coups_joues!, 0, "nouvelle partie à zéro"
  helpers.assertEqual #OBS.reflexions, 0, "pas de machine"
  helpers.assertEqual S.jeu.trait, V.NOIR, "position initiale"

push helpers.runTest "ouverture : conditions de victoire mémorisées servent de défaut", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  B.Reglages.sauver "rithmomachia", {niveau: 8, joueur: 2, victoires: {pyramide: {}}}
  reinit_affichages!
  o = plateau_init!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue"
  helpers.assertTrue S.victoires.pyramide, "condition mémorisée reprise"
  helpers.assertFalse S.victoires.bonis, "les conditions par défaut sont remplacées"
  helpers.assertEqual o.config.niveau, 8, "niveau mémorisé"
  reinit_reglages!

push helpers.runTest "ouverture : config de victoire illisible -> défaut {bonis, 100}", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  B.Reglages.sauver "rithmomachia", {niveau: 4, victoires: {bonis: {seuil: -5}}}
  reinit_affichages!
  o = plateau_init!
  helpers.assertTrue S.victoires.bonis, "condition par défaut"
  helpers.assertEqual S.victoires.bonis.seuil, 100, "seuil par défaut"
  helpers.assertEqual o.config.niveau, 4, "niveau mémorisé conservé"
  reinit_reglages!

-- ==========================================================================
-- 2. Fin de partie : la sauvegarde est marquée terminée.
-- ==========================================================================

push helpers.runTest "fin de partie : sauvegarde marquée finie=1", ->
  os.remove SAV
  os.remove CSAV
  o = plateau_init!
  jeu = Moteur.nouveau {victoires: V.defaut!, nul_apres: 100}
  S.jeu = Moteur.importer (jeu\exporter!\gsub "gagnant=", "gagnant=1")
  o\sauver!
  txt = lire_fichier SAV
  helpers.assertTrue txt and txt\find("finie=1", 1, true), "marqueur finie=1 écrit"
  helpers.assertTrue txt\find("coups=", 1, true), "compteur de coups écrit"

-- ==========================================================================
-- 3. Réponse de la machine appliquée au plateau.
-- ==========================================================================

push helpers.runTest "machine : la réponse rendue est appliquée (coup + sauvegarde)", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_reflexions!
  o = plateau_init!
  B.Reglages.sauver "rithmomachia", {un_joueur: true, couleur: "blancs", niveau: 5}
  o\ouvrir_nouvelle_partie!
  valider = trouver_bouton derniere!, "Valider"
  valider.callback!
  helpers.assertEqual #OBS.reflexions, 1, "une réflexion lancée"
  refl = OBS.reflexions[1]
  coup = refl.pos\coups_complets![1]
  refl.rappel coup
  helpers.assertEqual def.coups_joues!, 1, "coup machine compté"
  helpers.assertFalse o.machine_reflechit, "réflexion terminée"
  helpers.assertTrue lire_fichier(SAV)\find("coups=1", 1, true), "coup sauvegardé"

-- ==========================================================================
-- 4. Bouton « Nouvelle partie » : confirmation, conditions, lancement direct.
-- ==========================================================================

push helpers.runTest "bouton : partie avec coups -> ConfirmBox de confirmation modal", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  def.tap 3, 14
  def.tap 2, 13
  helpers.assertEqual def.coups_joues!, 1, "un coup joué"
  reinit_affichages!
  departs = {}
  o.demarrer_partie = (cfg) => departs[#departs + 1] = cfg
  o\ouvrir_nouvelle_partie!
  d = derniere!
  helpers.assertTrue d.modal, "ConfirmBox modal"
  helpers.assertEqual d.text, "Abandonner la partie en cours ?", "texte demandé"
  helpers.assertEqual #departs, 0, "rien ne démarre avant confirmation"
  d.ok_callback!
  d2 = derniere!
  helpers.assertTrue d2.modal, "écran des conditions modal"
  helpers.assertEqual d2.title, "Conditions de victoire", "écran des conditions"
  helpers.assertTrue S.vsel.bonis, "condition mémorisée pré-cochée"
  helpers.assertTrue d2.buttons, "lignes de conditions construites"
  helpers.assertEqual #departs, 0, "le hook retarde le démarrage"

push helpers.runTest "bouton : validation des conditions -> la partie démarre", ->
  d = derniere!
  valider = trouver_bouton d, "Valider"
  helpers.assertTrue valider, "bouton Valider présent"
  valider.callback!
  helpers.assertEqual def.coups_joues!, 1, "partie en cours intacte avant le choix"
  helpers.assertTrue S.victoires_attente, "conditions engagées à la validation"

push helpers.runTest "bouton : sans coup en cours -> pas de confirmation", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  reinit_affichages!
  departs = {}
  o.demarrer_partie = (cfg) => departs[#departs + 1] = cfg
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual derniere!.title, "Conditions de victoire", "on va droit à l'écran des conditions"
  (trouver_bouton derniere!, "Valider").callback!
  helpers.assertEqual #departs, 1, "la partie démarre après validation"

-- ==========================================================================
-- 5. Application de la config : réglages mémorisés, la machine joue.
-- ==========================================================================

push helpers.runTest "réglages : un joueur + blancs + niveau 9 -> la machine joue", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_reflexions!
  o = plateau_init!
  -- Réglages posés après l'init : celle-ci décoche « Un joueur » faute de
  -- partie en cours.
  B.Reglages.sauver "rithmomachia", {un_joueur: true, couleur: "blancs", niveau: 9}
  departs = {}
  o.demarrer_partie = (cfg) => departs[#departs + 1] = cfg
  o\ouvrir_nouvelle_partie!
  (trouver_bouton derniere!, "Valider").callback!
  helpers.assertEqual #departs, 1, "démarrage via le hook"
  cfg = departs[1]
  helpers.assertEqual cfg.machine, true, "contre la machine"
  helpers.assertEqual cfg.joueur, V.BLANC, "humain = blancs"
  helpers.assertEqual cfg.niveau, 9, "niveau mémorisé"
  reinit_reglages!

push helpers.runTest "réglages : un joueur + noirs -> main à l'humain, aucune réflexion", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_reflexions!
  o = plateau_init!
  B.Reglages.sauver "rithmomachia", {un_joueur: true, couleur: "noirs", niveau: 4}
  departs = {}
  o.demarrer_partie = (cfg) => departs[#departs + 1] = cfg
  o\ouvrir_nouvelle_partie!
  (trouver_bouton derniere!, "Valider").callback!
  cfg = departs[1]
  helpers.assertEqual cfg.machine, true, "contre la machine"
  helpers.assertEqual cfg.joueur, V.NOIR, "humain = noirs"
  reinit_reglages!

push helpers.runTest "réglages : deux joueurs -> le jeu démarre, conditions mémorisées", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_reflexions!
  o = plateau_init!
  B.Reglages.sauver "rithmomachia", {un_joueur: false, couleur: "blancs", niveau: 5}
  departs = {}
  o.demarrer_partie = (cfg) => departs[#departs + 1] = cfg
  o\ouvrir_nouvelle_partie!
  (trouver_bouton derniere!, "Valider").callback!
  cfg = departs[1]
  helpers.assertEqual cfg.machine, false, "humain contre humain"
  helpers.assertEqual cfg.joueur, V.BLANC
  reinit_reglages!

-- ==========================================================================
-- 6. Coup humain : capture APRÈS le mouvement, FACULTATIVE et jamais
--    automatique (aucune liste de coups pour une destination).
-- ==========================================================================

-- Joue le tap de la case (c, r) en passant par la base (`onTap` -> vers_case ->
-- def.tap), donc avec l'historique d'annulation et la sauvegarde.
tap_case = (o, c, r) ->
  p = position_case o, c, r
  o\onTap nil, {pos: {x: p.x, y: p.y}}

-- Position de travail : `ai` devient le jeu du module, sans coup joué.
poser_position = (ai) ->
  S.jeu, S.coups_joues, S.selection, S.dests = ai, 0, nil, nil
  S.journal, S.capture_apres, S.capture_avant = {}, nil, nil
  S.reserve_selection, S.message = nil, ""
  ai

position_sans_capture = ->
  ai = Moteur.vide!
  ai\placer "rond", V.BLANC, 5, 4, 4
  ai\placer "rond", V.NOIR, 3, 4, 12
  ai.trait = V.BLANC
  poser_position ai

-- Le mouvement vers (5,5) laisse une victime possible en (4,6) (rencontre
-- §5.1 : rond noir de même valeur à un mouvement régulier de l'arrivée).
position_capture = ->
  ai = Moteur.vide!
  ai\placer "rond", V.BLANC, 5, 4, 4
  ai\placer "rond", V.NOIR, 5, 4, 6
  ai.trait = V.BLANC
  poser_position ai

-- Deux victimes sur des cases DISTINCTES depuis l'arrivée (5,5).
position_deux_victimes = ->
  ai = Moteur.vide!
  ai\placer "rond", V.BLANC, 5, 4, 4
  ai\placer "rond", V.NOIR, 5, 4, 6
  ai\placer "rond", V.NOIR, 5, 6, 6
  ai.trait = V.BLANC
  poser_position ai

position_pyramide = ->
  ai = Moteur.vide!
  ai\placer_pyramide V.BLANC, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide V.NOIR, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = V.BLANC
  poser_position ai

-- Capture AVANT le mouvement (§2.12) : le rond blanc (4,4) MENACE le rond noir
-- (5,5) sans bouger (case de RELAIS) ; de la, (6,6) est un mouvement regulier
-- d'ou il capture le rond noir de (7,7) (capture APRES).
position_capture_avant = ->
  ai = Moteur.vide!
  ai\placer "rond", V.BLANC, 5, 4, 4
  ai\placer "rond", V.NOIR, 5, 5, 5
  ai\placer "rond", V.NOIR, 5, 7, 7
  ai.trait = V.BLANC
  poser_position ai

push helpers.runTest "coup : mouvement sans capture possible -> coup joué directement", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  position_sans_capture!
  reinit_affichages!
  tap_case o, 4, 4
  helpers.assertEqual S.selection[1], 4, "pièce sélectionnée (colonne)"
  helpers.assertEqual S.selection[2], 4, "pièce sélectionnée (ligne)"
  tap_case o, 5, 5
  helpers.assertEqual S.capture_apres, nil, "aucune phase de capture"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue de choix"
  helpers.assertEqual def.coups_joues!, 1, "le coup est joué"
  helpers.assertEqual S.journal[1], "e4d5", "journal du coup"
  helpers.assertTrue lire_fichier(SAV)\find("coups=1", 1, true), "compteur sauvegardé"

push helpers.runTest "coup : capture possible -> phase de capture après, aucune capture automatique", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  ai = position_capture!
  reinit_affichages!
  tap_case o, 4, 4
  tap_case o, 5, 5
  helpers.assertTrue S.capture_apres, "phase de capture après le mouvement"
  helpers.assertEqual #S.capture_apres.options, 1, "une victime possible"
  helpers.assertEqual S.selection[1], 5, "la pièce est montrée sur l'arrivée"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucune liste de choix de coups"
  helpers.assertEqual def.coups_joues!, 0, "rien n'est joué sans validation"
  helpers.assertTrue ai\piece(4, 6), "aucune capture automatique"
  -- Sélection puis désélection au second tap.
  tap_case o, 4, 6
  helpers.assertTrue S.capture_apres.choisies["4,6"] != nil, "victime retenue"
  tap_case o, 4, 6
  helpers.assertEqual S.capture_apres.choisies["4,6"], nil, "victime retirée"
  helpers.assertEqual def.coups_joues!, 0, "toujours rien de joué"
  -- Validation avec la victime : le coup joué la porte EXACTEMENT.
  tap_case o, 4, 6
  tap_case o, 5, 5
  helpers.assertEqual def.coups_joues!, 1, "coup joué"
  helpers.assertEqual S.journal[1], "e4d5xe6", "journal avec la victime choisie"
  helpers.assertFalse S.jeu\piece(4, 6), "la victime choisie est retirée"
  helpers.assertEqual S.capture_apres, nil, "phase terminée"
  helpers.assertTrue lire_fichier(SAV)\find("coups=1", 1, true), "coup sauvegardé"

push helpers.runTest "coup : validation sans victime -> coup sans capture", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  ai = position_capture!
  tap_case o, 4, 4
  tap_case o, 5, 5
  tap_case o, 5, 5            -- validation, aucune victime retenue
  helpers.assertEqual def.coups_joues!, 1, "coup joué"
  helpers.assertEqual S.journal[1], "e4d5", "journal sans victime"
  helpers.assertTrue ai\piece(4, 6), "la victime épargnée reste sur le plateau"
  helpers.assertEqual #S.jeu.reserve[V.BLANC], 0, "réserve intacte"

-- Plusieurs victimes possibles : seules les cases cochées sont prises (le
-- moteur rend les captures facultatives, une par case, §2.11).
push helpers.runTest "coup : victimes multiples -> seules les cochées sont prises", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  ai = position_deux_victimes!
  reinit_affichages!
  tap_case o, 4, 4
  tap_case o, 5, 5
  helpers.assertTrue S.capture_apres, "phase de capture après le mouvement"
  helpers.assertEqual #S.capture_apres.options, 2, "deux victimes possibles"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucune liste de choix de coups"
  tap_case o, 4, 6            -- une seule victime cochée
  tap_case o, 5, 5            -- validation
  helpers.assertEqual def.coups_joues!, 1, "coup joué"
  helpers.assertEqual S.journal[1], "e4d5xe6", "journal : une seule victime"
  helpers.assertFalse S.jeu\piece(4, 6), "la victime cochée est retirée"
  helpers.assertTrue S.jeu\piece(6, 6), "l'autre victime reste sur le plateau"
  helpers.assertEqual #S.jeu.reserve[V.BLANC], 1, "une seule victime en réserve"
  helpers.assertTrue lire_fichier(SAV)\find("coups=1", 1, true), "coup sauvegardé"

push helpers.runTest "coup : pyramide victime -> dialogue de capture modal (bloc / étage / Annuler)", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  position_pyramide!
  reinit_affichages!
  tap_case o, 3, 3
  helpers.assertTrue S.dests, "sélection faite"
  tap_case o, 4, 4
  helpers.assertTrue S.capture_apres, "phase de capture après le mouvement"
  helpers.assertEqual #S.capture_apres.options, 2, "bloc et étage"
  tap_case o, 5, 5
  d = derniere!
  helpers.assertTrue d and d.modal, "dialogue de capture modal"
  helpers.assertEqual d.title, "Choix de capture", "titre du dialogue"
  helpers.assertEqual #d.buttons, 3, "bloc + étage + Annuler"
  helpers.assertEqual def.coups_joues!, 0, "rien n'est joué avant le choix"
  -- Annuler : la phase continue, aucune victime retenue.
  (trouver_bouton d, "Annuler").callback!
  helpers.assertEqual S.capture_apres.choisies["5,5"], nil, "annulation : rien de retenu"
  -- L'étage : la victime est cochée, le coup reste à valider.
  reinit_affichages!
  tap_case o, 5, 5
  (trouver_bouton derniere!, "l'étage").callback!
  choisie = S.capture_apres.choisies["5,5"]
  helpers.assertTrue choisie and choisie.etage, "étage retenu"
  helpers.assertEqual def.coups_joues!, 0, "la coche ne joue rien"
  tap_case o, 4, 4            -- validation
  helpers.assertEqual def.coups_joues!, 1, "coup joué"
  helpers.assertEqual S.journal[1], "f3e4xd5:1", "journal avec l'étage capturé"
  helpers.assertEqual #S.jeu.reserve[V.BLANC], 1, "l'étage entre en réserve"

-- Capture AVANT le mouvement (§2.12) : deux phases pour UN SEUL coup, donc UN
-- SEUL instantané d'annulation et une seule entrée de journal.
push helpers.runTest "coup : capture avant + capture après -> un seul coup, une seule annulation", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  ai = position_capture_avant!
  reinit_affichages!
  avant = o.historique\taille!
  tap_case o, 4, 4
  helpers.assertTrue S.capture_avant, "phase de capture avant le mouvement"
  helpers.assertEqual #S.capture_avant.options, 1, "une victime avant menacée"
  tap_case o, 5, 5            -- victime avant cochée
  helpers.assertTrue S.capture_avant.choisies["5,5"] != nil, "victime avant cochée"
  helpers.assertEqual def.coups_joues!, 0, "rien n'est joué avant validation"
  tap_case o, 4, 4            -- validation : relais automatique
  helpers.assertEqual "#{S.capture_avant.relais[1]},#{S.capture_avant.relais[2]}", "5,5", "relais"
  helpers.assertEqual o.historique\taille!, avant, "aucun instantané avant le coup"
  tap_case o, 6, 6            -- phase de capture après le mouvement
  helpers.assertTrue S.capture_apres, "phase de capture après"
  helpers.assertEqual o.historique\taille!, avant, "aucun instantané avant validation"
  tap_case o, 7, 7            -- victime après cochée
  tap_case o, 6, 6            -- validation sur la pièce (montrée sur l'arrivée)
  helpers.assertEqual def.coups_joues!, 1, "un seul coup pour les deux captures"
  helpers.assertEqual S.journal[1], "e4xd5>d5c6xb7", "journal : avant + relais + après"
  helpers.assertTrue lire_fichier(SAV)\find("coups=1", 1, true), "coup sauvegardé"
  helpers.assertEqual o.historique\taille!, avant + 1, "un seul instantané pour le coup"
  helpers.assertFalse ai\piece(5, 5), "victime avant retirée"
  helpers.assertFalse ai\piece(7, 7), "victime après retirée"
  helpers.assertEqual ai\piece(6, 6).valeur, 5, "la pièce est arrivée en (6,6)"
  helpers.assertEqual #ai.reserve[V.BLANC], 2, "les deux victimes en réserve"
  -- Une seule annulation suffit à revenir à la position d'avant le coup.
  o\annuler!
  helpers.assertEqual #S.journal, 0, "journal vidé par l'annulation"
  helpers.assertEqual def.coups_joues!, 0, "aucun coup joué"
  helpers.assertTrue S.jeu\piece(5, 5), "victime avant restaurée"
  helpers.assertTrue S.jeu\piece(7, 7), "victime après restaurée"
  helpers.assertTrue S.jeu\piece(4, 4), "la pièce est revenue au départ"
  helpers.assertEqual #S.jeu.reserve[V.BLANC], 0, "réserve vidée"

-- ==========================================================================
-- 7. Garde-fous sur la source.
-- ==========================================================================
push helpers.runTest "source : adopte la base, dialogues modaux, aucun appui long", ->
  f = io.open "board_games_rithmomachia.moon", "r"
  helpers.assertTrue f, "fichier source présent"
  src = f\read "*a"
  f\close!
  helpers.assertTrue src\find("BasePlateau.etendre def", 1, true), "adopte bg_plateau"
  helpers.assertFalse src\find(".onHold = =>", 1, true), "plus d'appui long maison"
  helpers.assertTrue src\find("modal: true", 1, true), "dialogues modaux"
  helpers.assertFalse src\find("callback: =>", 1, true), "callbacks en ->"
  helpers.assertTrue src\find("tap_capture_apres", 1, true), "phase de capture après le mouvement"
  helpers.assertTrue src\find("jeu\\captures_apres", 1, true), "victimes demandées au moteur"
  helpers.assertFalse src\find("conseil_destination S.dests", 1, true), "plus de liste de coups pour une destination"

os.remove SAV
os.remove CSAV
os.exit 1 if not helpers.report results
print "All tests passed"

-- test/test_ouverture_rithmomachia.moon
-- Contrat d'ouverture de la rithmomachie APRES migration sur bg_plateau :
--   * aucune sauvegarde -> nouvelle partie a deux joueurs, AUCUN dialogue ;
--   * partie sauvegardee non terminee -> reprise directe (adversaire, couleur,
--     niveau ET conditions de victoire) ;
--   * machine au trait -> la machine se remet a reflechir, et sa reponse est
--     appliquee au plateau ;
--   * partie terminee -> non reprise ;
--   * bouton « Nouvelle partie… » -> confirmation si un coup est joue, puis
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
  o\ouvrir_nouvelle_partie!
  valider = trouver_bouton derniere!, "Valider"
  valider.callback!
  opts = faux.DialoguePartieCaptures.dernier
  opts.rappel {machine: true, joueur: 1, niveau: 5} -- humain blancs -> Noirs (machine) jouent
  helpers.assertEqual #OBS.reflexions, 1, "une réflexion lancée"
  refl = OBS.reflexions[1]
  coup = refl.pos\coups_complets![1]
  refl.rappel coup
  helpers.assertEqual def.coups_joues!, 1, "coup machine compté"
  helpers.assertFalse o.machine_reflechit, "réflexion terminée"
  helpers.assertTrue lire_fichier(SAV)\find("coups=1", 1, true), "coup sauvegardé"

-- ==========================================================================
-- 4. Bouton « Nouvelle partie… » : confirmation, conditions, dialogue.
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
  n = #faux.DialoguePartieCaptures.tous
  o\ouvrir_nouvelle_partie!
  d = derniere!
  helpers.assertTrue d.modal, "ConfirmBox modal"
  helpers.assertEqual d.text, "Abandonner la partie en cours ?", "texte demandé"
  helpers.assertEqual #faux.DialoguePartieCaptures.tous, n, "pas de dialogue avant confirmation"
  d.ok_callback!
  d2 = derniere!
  helpers.assertTrue d2.modal, "écran des conditions modal"
  helpers.assertEqual d2.title, "Conditions de victoire", "écran des conditions"
  helpers.assertTrue S.vsel.bonis, "condition mémorisée pré-cochée"
  helpers.assertTrue d2.buttons, "lignes de conditions construites"

push helpers.runTest "bouton : validation des conditions -> dialogue adversaire modal", ->
  d = derniere!
  valider = trouver_bouton d, "Valider"
  helpers.assertTrue valider, "bouton Valider présent"
  valider.callback!
  opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue opts, "dialogue_partie ouvert"
  helpers.assertEqual opts.titre, "Rithmomachie", "titre du dialogue"
  helpers.assertTrue opts.machine_possible, "machine possible"
  helpers.assertEqual type(opts.rappel), "function", "rappel en fonction simple"
  helpers.assertEqual def.coups_joues!, 1, "partie en cours intacte avant le choix"
  helpers.assertTrue S.victoires_attente, "conditions engagées à la validation"

push helpers.runTest "bouton : sans coup en cours -> pas de confirmation", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  reinit_affichages!
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual derniere!.title, "Conditions de victoire", "on va droit à l'écran des conditions"

-- ==========================================================================
-- 5. Application de la config : réglages mémorisés, la machine joue.
-- ==========================================================================

push helpers.runTest "dialogue : blancs choisis -> machine joue immédiatement, réglages mémorisés", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_reflexions!
  o = plateau_init!
  o\ouvrir_nouvelle_partie!
  valider = trouver_bouton derniere!, "Valider"
  valider.callback!
  opts = faux.DialoguePartieCaptures.dernier
  opts.rappel {machine: true, joueur: 1, niveau: 9}
  helpers.assertTrue o.config.machine, "partie contre machine"
  helpers.assertEqual o.config.joueur, V.BLANC, "humain = blancs"
  helpers.assertEqual o.config.niveau, 9
  helpers.assertEqual def.coups_joues!, 0, "nouvelle partie"
  helpers.assertEqual #OBS.reflexions, 1, "la machine joue immédiatement"
  r = B.Reglages.charger "rithmomachia"
  helpers.assertEqual r.niveau, 9, "niveau mémorisé"
  helpers.assertEqual r.joueur, 1, "couleur mémorisée"
  helpers.assertTrue r.victoires and r.victoires.bonis, "conditions mémorisées"
  txt = lire_fichier SAV
  helpers.assertTrue txt and txt\find("coups=0", 1, true), "sauvegarde de la nouvelle partie"
  helpers.assertTrue txt\find("cfg=1,1,9", 1, true), "config écrite dans la sauvegarde"

push helpers.runTest "dialogue : noirs choisis -> main à l'humain, aucune réflexion", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_reflexions!
  o = plateau_init!
  o\ouvrir_nouvelle_partie!
  valider = trouver_bouton derniere!, "Valider"
  valider.callback!
  opts = faux.DialoguePartieCaptures.dernier
  opts.rappel {machine: true, joueur: 2, niveau: 4}
  helpers.assertTrue o.config.machine, "partie contre machine"
  helpers.assertEqual o.config.joueur, V.NOIR, "humain = noirs"
  helpers.assertEqual #OBS.reflexions, 0, "le trait est aux noirs : c'est à l'humain"
  helpers.assertEqual B.Reglages.charger("rithmomachia").joueur, 2, "couleur mémorisée"

push helpers.runTest "dialogue : deux joueurs -> aucune réflexion machine", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  reinit_reflexions!
  o = plateau_init!
  o\ouvrir_nouvelle_partie!
  valider = trouver_bouton derniere!, "Valider"
  valider.callback!
  opts = faux.DialoguePartieCaptures.dernier
  opts.rappel {machine: false, joueur: 1, niveau: 5}
  helpers.assertFalse o.config.machine, "humain contre humain"
  helpers.assertEqual #OBS.reflexions, 0, "pas de machine"
  helpers.assertEqual def.coups_joues!, 0

-- ==========================================================================
-- 6. Coup humain : destination unique vs ambiguë.
-- ==========================================================================

push helpers.runTest "coup : destination unique -> coup joué, aucun dialogue de choix", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  ai = Moteur.vide!
  ai\placer "rond", V.BLANC, 5, 4, 4
  ai\placer "rond", V.NOIR, 5, 4, 6
  ai.trait = V.BLANC
  S.jeu, S.coups_joues, S.selection, S.dests = ai, 0, nil, nil
  p = position_case o, 4, 4
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  helpers.assertEqual S.selection[1], 4, "pièce sélectionnée (colonne)"
  helpers.assertEqual S.selection[2], 4, "pièce sélectionnée (ligne)"
  p2 = position_case o, 5, 5
  o\onTap nil, {pos: {x: p2.x, y: p2.y}}
  helpers.assertEqual S.dialogue_choix, nil, "aucun dialogue de choix"
  helpers.assertEqual def.coups_joues!, 1, "le coup est joué"
  helpers.assertFalse S.jeu\piece(4, 6), "la victime a été retirée"
  helpers.assertTrue lire_fichier(SAV)\find("coups=1", 1, true), "compteur sauvegardé"

push helpers.runTest "coup : destination ambiguë -> dialogue de choix modal (2 coups + Annuler)", ->
  os.remove SAV
  os.remove CSAV
  reinit_reglages!
  o = plateau_init!
  ai = Moteur.vide!
  ai\placer_pyramide V.BLANC, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide V.NOIR, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = V.BLANC
  S.jeu, S.coups_joues, S.selection, S.dests = ai, 0, nil, nil
  reinit_affichages!
  p = position_case o, 3, 3
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  helpers.assertTrue S.dests, "sélection faite"
  p2 = position_case o, 4, 4
  o\onTap nil, {pos: {x: p.x + (4 - 3) * o.u, y: p.y + (4 - 3) * o.u}}
  d = derniere!
  helpers.assertTrue d and d.modal, "dialogue de choix modal"
  helpers.assertEqual #d.buttons, 3, "2 lectures du coup + Annuler"
  helpers.assertEqual def.coups_joues!, 0, "rien n'est joué avant le choix"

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
  helpers.assertTrue src\find("if res.choix and #res.choix > 0", 1, true), "choix ambigu = liste non vide"

os.remove SAV
os.remove CSAV
os.exit 1 if not helpers.report results
print "All tests passed"

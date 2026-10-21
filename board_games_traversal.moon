-- board_games_traversal.moon
-- Traversal, adopte de la base factorisee `bg_plateau` (API du `def` en tete
-- de bg_plateau.moon). Le jeu se joue a deux humains OU contre la machine
-- (`bg_traversal` respecte le contrat de `bg_search` : le controleur commun
-- `Adversaire` cherche directement sur une COPIE de la position).
--
-- Reference : docs/superpowers/specs/2026-10-20-traversal-design.md
--   §5.1 interaction a deux taps (precedent de la rithmomachie),
--   §5.4 textes d'etat, §7 surcouche d'aide (dessinee par
--   `bg_traversal_rendu`), §8 journal des coups bruts, `.sav` et archive.
--
-- Ce module ne contient QUE ce qui est propre au jeu : l'interaction
-- (selection puis destination, dialogues d'attaque et de sortie),
-- l'export/import (instantanes d'annulation ET fichier `traversal.sav`) et le
-- texte d'etat. Tout le cycle de vie commun (ouverture, disposition, barre
-- d'icones, tour de machine, annulation, reglages, sauvegarde/reprise,
-- archive, fermeture) vient de la base.
--
-- Contrat de la base : ses fonctions sont appelees en FONCTION SIMPLE, sans
-- `self`. D'ou, ici, des fleches fines partout (`->`) et un etat de module
-- partage dans `S` plutot que des champs d'instance. `S` est exporte : les
-- tests y remplacent `S.jeu` par une position construite (`Traversal.vide` +
-- `poser`).

ButtonDialog = require "ui/widget/buttondialog"
ConfirmBox = require "ui/widget/confirmbox"
InfoMessage = require "ui/widget/infomessage"
UIManager = require "ui/uimanager"
import max from math
import concat from table
Traversal = require "bg_traversal"
Terrain = require "bg_traversal_terrain"
Rendu = require "bg_traversal_rendu"
Notation = require "bg_notation"
Reglages = require("bg_ouverture").Reglages
BasePlateau = require("bg_plateau").BasePlateau
ok_ds, DataStorage = pcall require, "datastorage"

TAILLE = 10
-- Noms des camps, dans l'ordre du moteur (1 = blancs, 2 = noirs).
joueurs = {"blancs", "noirs"}
-- Etiquettes des pieces (spec §1) pour les textes d'etat et les dialogues.
ETIQUETTE = {
  explorateur: "Explorateur"
  avant_garde: "Avant-garde"
  sentinelle: "Sentinelle"
}
-- Mouvement et force de base (spec §1 : mouvement + force = 6). `bg_traversal`
-- ne les exporte pas : ils ne servent ici qu'a AFFICHER le texte de selection
-- (§5.1) et a interpreter le budget de `parcours` pour le mouvement restant.
MOUVEMENT = {explorateur: 5, avant_garde: 4, sentinelle: 3}
FORCE = {explorateur: 1, avant_garde: 2, sentinelle: 3}

-- Etat partage du module. Toujours MUTER ses champs, jamais remplacer `S`.
S = {
  jeu: nil          -- instance `bg_traversal` (moteur)
  selection: nil    -- {x, y} de la piece selectionnee, en cases MOTEUR
  coups_sel: nil    -- coups de la piece selectionnee (`coups_piece`)
  dests: nil        -- aide : cases vides atteignables, {x, y, reste, special}
  attaques: nil     -- aide : cibles d'attaque, {x, y, reste}
  sorties: nil      -- aide : colonnes de sortie possibles (x)
  mode: nil         -- mode de terrain des PROCHAINES parties (nil = non lu)
  relief: nil       -- mode d'affichage du relief (nil = non lu)
  dialogue: nil     -- ButtonDialog ouvert, ferme avant d'en ouvrir un autre
}
-- Partie par defaut des le chargement (comme Othello et Go) : la base dessine
-- et interroge le def (joueur_au_trait, texte_statut…) dans son `init`, AVANT
-- de charger la sauvegarde ou de lancer une nouvelle partie.
S.jeu = Traversal.commencer {}

-- Declaration AVANT USAGE : `def` est construit plus bas, mais les fermetures
-- des dialogues le lisent a l'EXECUTION (`def._base`, pose par la base a
-- l'ouverture). Sans cette declaration, `def` serait GLOBAL (nil) ici.
local def

-- Nom de case : notation du camp des blancs, rangee 1 EN BAS (spec §2), la
-- meme que celle du journal du moteur.
case_nom = (x, y) -> Notation.nom x, y, TAILLE, false

-- Fichier de partie (le meme nom que celui que la base teste a l'ouverture :
-- `<datadir>/traversal.sav`, cf. `bg_plateau`).
chemin_partie = ->
  return nil unless ok_ds and DataStorage
  "#{DataStorage\getDataDir!}/traversal.sav"

-- Rangee de sortie d'un camp, en cases MOTEUR (spec §1) : le camp 1 sort par
-- le haut (y = 1), le camp 2 par le bas (y = 10). Les rangees VIRTUELLES du
-- moteur (y2 = 0 ou 11) ne sont jamais tapees.
rangee_sortie = (camp) -> camp == 2 and TAILLE or 1

-- Selection videe, avec son cache d'aide.
vider_selection = ->
  S.selection, S.coups_sel = nil, nil
  S.dests, S.attaques, S.sorties = nil, nil, nil
  nil

selectionner = (x, y) ->
  S.selection = {x: x, y: y}
  S.coups_sel = S.jeu\coups_piece x, y
  true

-- Coup JOUE : le moteur tient le journal, l'annulation et la fin de partie, la
-- base empile l'instantane et sauve (`jouer_humain`).
jouer_coup = (coup) ->
  S.jeu\jouer coup
  vider_selection!
  true

-- Joue un coup choisi dans un DIALOGUE, par le chemin commun de la base
-- (`jouer_humain` : historique, sauvegarde, texte, redessin) : sans lui,
-- l'annulation ne pourrait pas revenir sur un coup joue depuis un dialogue.
-- `_base` est nil hors d'un plateau (tests du `def`) : on joue alors le coup
-- directement, sans historique.
jouer_via_base = (coup) ->
  b = def._base
  if b and b.jouer_humain
    b\jouer_humain (-> jouer_coup coup)
  else
    jouer_coup coup
  true

fermer_dialogue = ->
  if S.dialogue
    UIManager\close S.dialogue
    S.dialogue = nil
  nil

-- Dernier coup joue, pour le cadre gris (spec §7). Le moteur empile un
-- enregistrement d'annulation a chaque `jouer` (origine + destination) et le
-- reconstruit en rejouant : apres une reprise ou une annulation, le cadre
-- reste donc juste sans etat a maintenir ici.
dernier_coup = ->
  pile = S.jeu and S.jeu.pile
  return nil unless pile and #pile > 0
  e = pile[#pile]
  return nil unless e and e.de and e.vers
  x2, y2 = e.vers[1], e.vers[2]
  -- Une SORTIE a une arrivee sur une rangee VIRTUELLE (0 ou 11) : le cadre se
  -- pose sur la derniere case du plateau, sinon il sortirait du tampon.
  if e.genre == "sortie"
    y2 = 1 if y2 < 1
    y2 = TAILLE if y2 > TAILLE
  {x1: e.de[1], y1: e.de[2], x2: x2, y2: y2}

-- Aide de la selection (spec §7) : destinations et attaques avec le MOUVEMENT
-- RESTANT (budget de la piece moins le cout du trajet), colonnes de sortie et
-- camp de sortie. Recalculee a chaque dessin SOLLICITE par l'aide : elle suit
-- donc toujours l'etat courant, sans cache a invalider.
aides = ->
  return {} unless S.selection and S.jeu
  p = S.jeu\piece S.selection.x, S.selection.y
  return {} unless p
  budget = MOUVEMENT[p.type] or 0
  dist, dist_ennemi = S.jeu\parcours S.selection.x, S.selection.y, budget, p.camp
  dests, attaques, sorties = {}, {}, {}
  for c in *(S.coups_sel or {})
    switch c.genre
      when "pas"
        -- Un coup SPECIAL d'Explorateur (diagonale, saut) ignore la hauteur :
        -- son cout est celui d'un pas (1). Dans les deux cas le reste ne peut
        -- pas etre negatif.
        reste = if c.special then budget - 1 else budget - (dist[c.y2][c.x2] or 0)
        dests[#dests + 1] = {x: c.x2, y: c.y2, reste: max(0, reste), special: c.special}
      when "attaque"
        reste = if c.special then budget - 1 else budget - (dist_ennemi[c.y2][c.x2] or 0)
        attaques[#attaques + 1] = {x: c.x2, y: c.y2, reste: max(0, reste)}
      when "sortie"
        sorties[#sorties + 1] = c.x2
  {
    dests: dests
    attaques: attaques
    sorties: sorties
    camp_sortie: p.camp
  }

-- Actions que le tap sur la case (x, y) declenche, dans l'ORDRE FIXE du
-- §5.1.4 : aller, attaquer, selectionner une piece amie, sortir. Une sortie
-- se declenche sur la CASE DE LA RANGEE DE SORTIE de la colonne voulue (donc
-- sur la piece elle-meme si elle s'y trouve deja), pas sur la rangee
-- virtuelle du moteur.
actions_sur = (x, y) ->
  jeu = S.jeu
  camp = jeu\joueur!
  camp_sel = nil
  if S.selection
    p = jeu\piece S.selection.x, S.selection.y
    camp_sel = p and p.camp
  rangee = rangee_sortie camp_sel
  aller, attaque, sortie = nil, nil, nil
  for c in *(S.coups_sel or {})
    continue unless c.x2 == x
    switch c.genre
      when "pas"
        aller = c if c.y2 == y
      when "attaque"
        attaque = c if c.y2 == y
      when "sortie"
        sortie = c if y == rangee
  actions = {}
  actions[#actions + 1] = {genre: "pas", coup: aller} if aller
  actions[#actions + 1] = {genre: "attaque", coup: attaque} if attaque
  p = jeu\piece x, y
  if p and p.camp == camp and not (S.selection and S.selection.x == x and S.selection.y == y)
    actions[#actions + 1] = {genre: "selection"}
  actions[#actions + 1] = {genre: "sortie", coup: sortie} if sortie
  actions

-- Dialogue de calcul du combat (spec §5.1.3) : le calcul detaille EST le
-- titre, puis « Attaquer » / « Annuler ». Modal : un plateau est un
-- InputContainer modal (AGENTS.md « Dialogues sur un plateau modal »).
-- Detail du calcul de combat (spec §5.1, exemple : « Votre Avant-garde : 2 +1
-- (hauteur) +2 (allie en e5) = 5 — Sentinelle : 3 +1 (renfort en d4) = 4 → la
-- Sentinelle est prise. »). Les termes sont ceux de la regle (spec §1,
-- Combat) ; la charge de l'Avant-garde est ce qui reste entre le total du
-- moteur et les autres termes (0 ou 1), si bien que le detail additionne
-- toujours exactement au total du moteur.
VOISINS4 = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
detail_combat = (coup) ->
  jeu = S.jeu
  p = jeu\piece coup.x1, coup.y1
  d = jeu\piece coup.x2, coup.y2
  termes = {"#{FORCE[p.type]}"}
  somme = FORCE[p.type]
  ha = jeu\hauteur coup.x1, coup.y1
  hc = jeu\hauteur coup.x2, coup.y2
  if ha > hc
    termes[#termes + 1] = "+1 (hauteur)"
    somme += 1
  elseif ha < hc
    termes[#termes + 1] = "−1 (hauteur)"
    somme -= 1
  renforts = {}
  for v in *VOISINS4
    vx, vy = coup.x2 + v[1], coup.y2 + v[2]
    if vx >= 1 and vx <= TAILLE and vy >= 1 and vy <= TAILLE
      q = jeu\piece vx, vy
      if q and q.camp == p.camp and not (vx == coup.x1 and vy == coup.y1)
        termes[#termes + 1] = "+#{FORCE[q.type]} (allié en #{case_nom vx, vy})"
        somme += FORCE[q.type]
      elseif q and q.camp == d.camp
        renforts[#renforts + 1] = "+1 (renfort en #{case_nom vx, vy})"
  charge = (coup.force_att or somme) - somme
  termes[#termes + 1] = "+#{charge} (charge)" if charge > 0
  defense = {"#{FORCE[d.type]}"}
  defense[#defense + 1] = r for r in *renforts
  "Votre #{ETIQUETTE[p.type]} : #{concat termes, ' '} = #{coup.force_att} — #{ETIQUETTE[d.type]} : #{concat defense, ' '} = #{coup.force_def} → #{ETIQUETTE[d.type]} prise."

ouvrir_combat = (coup) ->
  titre = detail_combat coup
  fermer_dialogue!
  S.dialogue = ButtonDialog\new {
    title: titre
    modal: true
    buttons: {
      {
        {
          text: "Attaquer"
          callback: ->
            fermer_dialogue!
            jouer_via_base coup
        }
        {
          text: "Annuler"
          callback: -> fermer_dialogue!
        }
      }
    }
  }
  UIManager\show S.dialogue
  false

-- Sortie seule (spec §5.1.4) : confirmation, avec le texte special de la
-- Sentinelle qui sortirait la premiere.
ouvrir_sortie = (coup, x, y) ->
  nom = case_nom x, y
  p = S.jeu\piece coup.x1, coup.y1
  texte = "Sortir par #{nom} ?"
  if p and p.type == "sentinelle" and #(S.jeu\sorties!) == 0
    texte = "Sortir la Sentinelle en premier gagne la partie. Sortir ?"
  -- ConfirmBox se ferme lui-meme (contrairement a ButtonDialog) : rien a
  -- fermer ici.
  UIManager\show ConfirmBox\new {
    text: texte
    ok_text: "Sortir"
    cancel_text: "Annuler"
    modal: true
    ok_callback: -> jouer_via_base coup
  }
  false

-- Case portant PLUSIEURS actions (aller / attaquer / selectionner / sortir) :
-- un ButtonDialog les liste dans l'ordre fixe, plus « Annuler ». L'attaque y
-- garde son dialogue de calcul, ouvert APRES le choix.
ouvrir_choix = (actions, x, y) ->
  nom = case_nom x, y
  fermer_dialogue!
  lignes = {}
  for a in *actions
    lignes[#lignes + 1] = switch a.genre
      when "pas"
        {{
          text: "Aller en #{nom}"
          callback: ->
            fermer_dialogue!
            jouer_via_base a.coup
        }}
      when "attaque"
        {{
          text: "Attaquer en #{nom}"
          callback: ->
            fermer_dialogue!
            ouvrir_combat a.coup
        }}
      when "selection"
        {{
          text: "Sélectionner la pièce en #{nom}"
          callback: ->
            fermer_dialogue!
            selectionner x, y
        }}
      when "sortie"
        {{
          text: "Sortir par #{nom}"
          callback: ->
            fermer_dialogue!
            ouvrir_sortie a.coup, x, y
        }}
  lignes[#lignes + 1] = {{text: "Annuler", callback: -> fermer_dialogue!}}
  S.dialogue = ButtonDialog\new {
    title: "Plusieurs actions possibles ici"
    modal: true
    buttons: lignes
  }
  UIManager\show S.dialogue
  false

-- Ligne 1 d'etat d'une partie FINIE (spec §5.4) : issue, raison et score.
-- Definie AVANT `def`, qui la referme dans `texte_statut` (MoonScript ne
-- hisse pas les locales : une fonction definie plus bas serait globale, donc
-- nil a l'appel).
ligne_fin = (f) ->
  issue = switch f.vainqueur
    when "nulle" then "partie nulle"
    when 1 then "les blancs gagnent"
    else "les noirs gagnent"
  -- Les libelles de raison sont ceux du §5.4 ; `limite` porte son departage.
  raison = switch f.raison
    when "sentinelle" then "Sentinelle sortie la première"
    when "deux_pieces" then "deux pièces sorties"
    when "elimination" then "plus aucune pièce adverse"
    when "limite"
      if f.detail == "avancee"
        "limite de 200 coups à l'avancée"
      else
        "limite de 200 coups aux points"
    when "repetition" then "répétition de position"
    when "blocage" then "aucun coup possible"
    else f.raison or "fin de partie"
  "Partie finie : #{issue} (#{raison}, #{S.jeu\score 1} à #{S.jeu\score 2})"

-- ===========================================================================
-- Instantanes (annulation ET fichier de partie) et journal
-- ===========================================================================
-- Le texte du `.sav` est EXACTEMENT `jeu\exporter!` (§8.2) : en-tete
-- « joueur mode graine », journal des jetons, puis les 10 lignes de hauteurs.
-- Les pieces ne sont pas stockees : elles se reconstruisent en rejouant.
-- Fonctions de MODULE (et non entrees de `def`) pour ne pas se referencer
-- elles-memes dans la table qu'elles construisent.
exporter = -> if S.jeu then S.jeu\exporter! else ""

importer = (s) ->
  jeu, err = Traversal.importer s
  unless jeu
    vider_selection!
    return false, err
  S.jeu = jeu
  vider_selection!
  true

-- ===========================================================================
-- Reglages PROPRES au jeu (spec §5.2) : le TERRAIN des prochaines parties et
-- le MODE D'AFFICHAGE du relief.
--
-- Persistance : exactement le mecanisme du komi du Go (`board_games_go`,
-- `komi_courant!` / `poser_komi`) — la valeur vit dans les reglages du jeu
-- (`Reglages.ouvrir "traversal"\readSetting "terrain"`) et non dans le
-- fichier de partie, `Reglages.sauver` l'ecrit, et une valeur inconnue ou
-- absente retombe sur le defaut. Une seule difference : la lecture est
-- MEMORISEE dans `S.mode` / `S.relief`, pour qu'un redessin (donc un
-- `opts.mode` par case) n'ouvre pas un fichier de reglages.
-- ===========================================================================
-- Terrains proposes, dans l'ordre du menu ; les valeurs sont celles du MOTEUR
-- (`Terrain.generer`, spec §3 et §4). « aleatoire » en tire une concrete.
TERRAINS = {
  {valeur: "aleatoire", libelle: "Aléatoire"}
  {valeur: "montagnes", libelle: "Montagnes"}
  {valeur: "vallees", libelle: "Vallées"}
  {valeur: "plaines", libelle: "Plaines"}
  {valeur: "plat", libelle: "Plat"}
  {valeur: "everest", libelle: "Everest"}
  {valeur: "mariana", libelle: "Mariana"}
}
MODE_DEFAUT = "aleatoire"
-- Modes d'affichage du relief (spec §5.2, §6.4 et §6.5), dans l'ordre du
-- cycle du bouton extra « Relief » ; les valeurs sont celles de
-- `Rendu.dessiner` (`opts.mode`).
RELIEFS = {
  {valeur: "chiffres", libelle: "Chiffres"}
  {valeur: "chiffres_relief", libelle: "Chiffres + relief"}
  {valeur: "relief", libelle: "Relief seul"}
}
RELIEF_DEFAUT = "chiffres_relief"

-- Valeur memorisee pour la cle `cle`, ou nil (reglage absent, lecture
-- impossible). Comme `komi_courant` du Go, aucune exception ne remonte : un
-- KOReader sans `luasettings` (tests) doit seulement rendre le defaut.
reglage_memorise = (cle) ->
  ok, v = pcall ->
    (Reglages.ouvrir "traversal")\readSetting cle
  if ok then v else nil

-- Valeur de `liste` egale a `v`, ou nil : toute valeur memorisee hors liste
-- est ignoree (meme tolerance que les komis du Go).
valeur_connue = (liste, v) ->
  for e in *liste
    return e.valeur if e.valeur == v
  nil

libelle_de = (liste, v) ->
  for e in *liste
    return e.libelle if e.valeur == v
  v

-- Terrain des PROCHAINES parties : `S.mode` (cache) sinon le reglage
-- memorise sinon MODE_DEFAUT. `nouvelle_partie_humaine` le consomme.
terrain_courant = ->
  S.mode or= (valeur_connue TERRAINS, reglage_memorise("terrain")) or MODE_DEFAUT
  S.mode

texte_terrain = -> "Terrain : #{libelle_de TERRAINS, terrain_courant!}"

-- Pose le terrain memorise ; la PROCHAINE nouvelle partie en tient compte
-- (la partie en cours garde sa carte).
poser_terrain = (mode) ->
  S.mode = mode
  Reglages.sauver "traversal", {terrain: mode}
  mode

-- Choix du terrain : dialogue modal, meme deroule que le komi du Go (les
-- reglages s'effacent, le dialogue du choix prend la place, puis les reglages
-- se rouvrent : jamais deux dialogues empiles).
choisir_terrain = (base) ->
  base\fermer_reglages! if base and base.fermer_reglages
  choix = nil
  poser = (mode) ->
    UIManager\close choix if choix
    choix = nil
    poser_terrain mode
    base\redessiner! if base and base.redessiner
    base\ouvrir_reglages! if base and base.ouvrir_reglages
  lignes = {}
  for t in *TERRAINS
    lignes[#lignes + 1] = {{text: t.libelle, callback: -> poser t.valeur}}
  choix = ButtonDialog\new {title: "Terrain", modal: true, buttons: lignes}
  UIManager\show choix
  true

-- Mode d'affichage du relief : `S.relief` (cache) sinon le reglage memorise
-- sinon « Chiffres + relief » (defaut du §5.2).
relief_courant = ->
  S.relief or= (valeur_connue RELIEFS, reglage_memorise("relief")) or RELIEF_DEFAUT
  S.relief

texte_relief = -> "Relief : #{libelle_de RELIEFS, relief_courant!}"

poser_relief = (mode) ->
  S.relief = mode
  Reglages.sauver "traversal", {relief: mode}
  mode

-- Mode suivant du cycle Chiffres -> Chiffres + relief -> Relief seul ->
-- Chiffres (bouton extra « Relief »).
relief_suivant = ->
  i = 1
  for n, e in ipairs RELIEFS
    i = n + 1 if e.valeur == relief_courant!
  RELIEFS[(i - 1) % #RELIEFS + 1].valeur

-- Bouton extra « Relief » : fait tourner le MODE D'AFFICHAGE.
-- Ce n'est PAS un coup : on n'appelle pas `jouer_humain` (aucun instantane
-- d'annulation n'est empile, rien n'entre au journal). Le redessin n'est pas
-- fait ici : la base le fait elle-meme apres un bouton extra qui n'a pas de
-- `def.action_extra` (bg_plateau.onTap : `_maj_barre`, `sauver`, `redessiner`).
tourner_relief = ->
  poser_relief relief_suivant!
  true

-- Choix du mode d'affichage : meme deroule que le choix du terrain.
choisir_relief = (base) ->
  base\fermer_reglages! if base and base.fermer_reglages
  choix = nil
  poser = (mode) ->
    UIManager\close choix if choix
    choix = nil
    poser_relief mode
    base\redessiner! if base and base.redessiner
    base\ouvrir_reglages! if base and base.ouvrir_reglages
  lignes = {}
  for r in *RELIEFS
    lignes[#lignes + 1] = {{text: r.libelle, callback: -> poser r.valeur}}
  choix = ButtonDialog\new {title: "Relief", modal: true, buttons: lignes}
  UIManager\show choix
  true

-- Hauteur d'une case de la fenetre d'inspection, sur DEUX caracteres (0..16),
-- ou deux espaces hors du plateau : les colonnes de la fenetre 3x3 restent
-- alignees et une case hors plateau reste blanche (spec §6.5).
cellule = (x, y, jeu) ->
  return "  " unless x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE
  ("%2d")\format jeu\hauteur x, y

-- Ligne de couts vers les quatre voisins ORTHOGONAUX (spec §1 : |dh| + 1),
-- dans l'ordre fixe haut, gauche, droite, bas ; un voisin hors plateau est
-- omis. Rend une chaine vide s'il n'y a aucun voisin (plateau 1x1).
couts_voisins = (jeu, x, y) ->
  couts = {}
  for v in *{{0, -1, "haut"}, {-1, 0, "gauche"}, {1, 0, "droite"}, {0, 1, "bas"}}
    nx, ny = x + v[1], y + v[2]
    continue unless nx >= 1 and nx <= TAILLE and ny >= 1 and ny <= TAILLE
    couts[#couts + 1] = "#{v[3]} #{jeu\cout x, y, nx, ny}"
  concat couts, ", "

-- ===========================================================================
-- Le `def`
-- ===========================================================================
def = {
  nom: "traversal"
  titre: "Traversal"
  colonnes: TAILLE
  lignes: TAILLE
  -- AFFICHAGE seulement : les valeurs memorisees et les numeros de camp ne
  -- changent pas (« blancs » = camp 1).
  noms_camps: joueurs
  -- Le statut porte beaucoup d'information (trait, score, pli, selection).
  texte_lignes: 3
  -- La machine joue sur `bg_traversal`, qui respecte le contrat de `bg_search`.
  machine_possible: true

  nouvelle_partie_humaine: (config) ->
    -- Terrain memorise par le reglage « Terrain » (spec §5.2) : il vaut pour
    -- la PROCHAINE partie, la carte en cours n'est jamais regeneree.
    S.jeu = Traversal.commencer {mode: terrain_courant!}
    vider_selection!
    true

  charger_sauvegarde: ->
    chemin = chemin_partie!
    return false unless chemin
    f = io.open chemin, "r"
    return false unless f
    texte = f\read "*a"
    f\close!
    ok = importer texte
    ok and true or false

  sauver_sauvegarde: ->
    chemin = chemin_partie!
    return false unless chemin and S.jeu
    f = io.open chemin, "w"
    return false unless f
    f\write exporter!
    f\close!
    true

  -- Instantane complet pour l'annulation (le journal en fait partie).
  exporter: -> exporter!
  importer: (s) -> (importer s) and true or false

  est_finie: -> S.jeu\fin!
  coups_joues: -> #S.jeu\coups_joues!
  coups: -> S.jeu\coups_joues!
  resultat_partie: -> S.jeu\resultat!

  -- Rejeu d'une partie ARCHIVEE (spec §8.3) : le champ AUTORITAIRE est
  -- `config.relief` (les 100 caracteres de hauteurs) ; `terrain` et `graine`
  -- ne servent qu'a regenerer une carte quand le relief manque, et a garder
  -- le mode et la graine de la partie rejouee. Ni le mode ni la graine ne sont
  -- perdus quand la config ne les porte pas (une partie en cours rejouee).
  rejouer: (liste, config) ->
    config or= {}
    mode_prec = S.jeu and S.jeu.mode
    graine_prec = S.jeu and S.jeu.graine
    hauteurs = nil
    if config.relief
      hauteurs, err = Terrain.depuis_texte config.relief
      return false, err unless hauteurs
    elseif config.terrain or config.graine
      hauteurs = Terrain.generer (config.terrain or "aleatoire"), (tonumber(config.graine) or os.time!)
    hauteurs or= S.jeu and S.jeu.hauteurs
    return false, "aucune carte disponible" unless hauteurs
    nouveau, err = Traversal.rejouer hauteurs, ((S.jeu and S.jeu.joueur_initial) or 1), (liste or {})
    return false, err unless nouveau
    nouveau.mode = config.terrain or mode_prec
    nouveau.graine = tonumber(config.graine) or graine_prec
    S.jeu = nouveau
    vider_selection!
    true

  -- Entrees de config de la partie archivee (spec §8.3). Le relief est ecrit
  -- SANS sauts de ligne (100 caracteres, base 17) : une seule ligne du .bgp.
  config_archive: ->
    return {} unless S.jeu
    relief = (Terrain.vers_texte S.jeu.hauteurs)\gsub "%s", ""
    {terrain: S.jeu.mode, graine: S.jeu.graine, relief: relief}

  -- Reglages PROPRES au jeu (spec §5.2), ajoutes par la base APRES les
  -- reglages communs (`def.reglages_extra`, cf. bg_plateau) : le terrain des
  -- prochaines parties, puis le mode d'affichage du relief.
  reglages_extra: (base) ->
    {
      {{text: texte_terrain!, callback: -> choisir_terrain base}}
      {{text: texte_relief!, callback: -> choisir_relief base}}
    }

  -- Bouton extra « Relief » (spec §5.2 et §6.5) : icone STOCK
  -- `resources/icons/mdlight/texture-box.svg`. Il fait tourner les trois
  -- modes d'affichage et redessine SANS toucher a l'historique d'annulation :
  -- le rappel ne joue aucun coup (`jouer_humain` n'est pas appele).
  boutons_extra: {
    {icone: "texture-box", nom: "Relief", rappel: -> tourner_relief!}
  }

  -- Inspecteur du plateau (spec §6.5, §10.3 point 3) : APPUI LONG sur une
  -- case. Fenetre 3x3 des hauteurs autour de la case (cases hors plateau
  -- blanches, la case elle-meme au centre), puis les couts vers les quatre
  -- voisins, et la piece s'il y en a une. Le chiffre reste accessible par ce
  -- seul chemin en mode « Relief seul » (§6.5), et sert de verification des
  -- calculs de deplacement et de combat dans les deux autres modes.
  appui_long: (x, y) ->
    return false unless S.jeu
    return false unless x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE
    jeu = S.jeu
    lignes = {"Autour de #{case_nom x, y} (hauteur #{jeu\hauteur x, y})"}
    for dy = -1, 1
      cellules = {}
      for dx = -1, 1
        cellules[#cellules + 1] = if dx == 0 and dy == 0
          " ●"
        else
          cellule (x + dx), (y + dy), jeu
      lignes[#lignes + 1] = concat cellules, " "
    couts = couts_voisins jeu, x, y
    lignes[#lignes + 1] = "Coûts : " .. couts if couts != ""
    p = jeu\piece x, y
    if p
      lignes[#lignes + 1] = "Pièce : #{ETIQUETTE[p.type]} (force #{FORCE[p.type]}, mouvement #{MOUVEMENT[p.type]})"
    UIManager\show InfoMessage\new {text: concat(lignes, "\n"), modal: true}
    false

  -- Camp du dernier coup : les actions alternent strictement depuis le camp
  -- qui a commence la partie (le camp 1 en pratique), la parite du journal
  -- suffit donc a le deduire (comme la rithmomachie).
  noter_dernier: ->
    jetons = S.jeu\coups_joues!
    n = #jetons
    return nil if n == 0
    depart = S.jeu.joueur_initial or 1
    camp = if n % 2 == 1 then depart else 3 - depart
    Notation.ligne_dernier_coup "#{joueurs[camp]} #{jetons[n]}"

  -- Crochets d'analyse (bg_eval_search, docs/formats.md §7). Le coup brut est
  -- le JETON du moteur (seul codeur du journal : aucune divergence possible).
  coup_vers_brut: (coup) -> Traversal.jeton S.jeu, coup
  -- Echelle logistique K (wp = 1/(1 + exp(-score/K))) : CALIBREE par mesure
  -- le 2026-10-21 — 3 parties machine contre machine (bg_search niveau 2,
  -- graines 20261021/22/23, terrain aleatoire), une position sur trois, 49
  -- positions ; mediane de |score| du meilleur coup a profondeur 3 = 40,0.
  echelle_analyse: 40
  -- Profondeur 3 : 0,47 s par position en moyenne sur PC (2,7 s au pire),
  -- dans le processus fils de bg_eval_fork : l'interface reste reactive.
  profondeur_analyse: 3

  -- Joueur dont on affiche l'aide « mouvements possibles » a deux joueurs.
  joueur_au_trait: -> S.jeu\joueur!

  -- Le plateau n'est retourne (180°) que pour un HUMAIN qui joue le camp 2
  -- contre la machine : a deux humains, chacun voit le plateau de son cote
  -- de la table.
  orientation: (cfg) -> (cfg and cfg.machine and cfg.joueur == 2) or false

  -- Dessin du plateau et des pieces (`bg_traversal_rendu`), avec la selection
  -- et, SEULEMENT si l'aide est activee, les destinations, les cibles
  -- d'attaque et les chevrons de sortie (spec §7).
  dessiner: (bb, u, ctx) ->
    opts = {
      mode: relief_courant!
      selection: S.selection
      dernier: dernier_coup!
    }
    if ctx.aide
      a = aides!
      opts.dests = a.dests
      opts.attaques = a.attaques
      opts.sorties = a.sorties
      opts.camp_sortie = a.camp_sortie
    Rendu.dessiner bb, u, ctx, S.jeu, opts

  -- Interaction humaine, cases MOTEUR (spec §5.1) : vrai SEULEMENT si un coup
  -- a ete joue. La base redessine apres chaque tap ; un vrai lui fait empiler
  -- un instantane d'annulation : une simple (de)selection renvoie donc faux,
  -- sinon « Annuler » devrait etre presse plusieurs fois pour un seul coup.
  tap: (x, y) ->
    return false unless S.jeu
    return false unless x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE
    return false if S.jeu\fin!
    actions = actions_sur x, y
    if #actions == 0
      -- Tap ailleurs : deselection (aucun coup joue).
      vider_selection!
      return false
    if #actions > 1
      return ouvrir_choix actions, x, y
    a = actions[1]
    switch a.genre
      when "pas" then return jouer_coup a.coup
      when "attaque" then return ouvrir_combat a.coup
      when "selection"
        selectionner x, y
        return false
      when "sortie" then return ouvrir_sortie a.coup, x, y
    false

  -- Texte d'etat (spec §5.4). La base ajoute elle-meme la ligne « Dernier
  -- coup : … ». Partie finie : une seule ligne (plus rien a toucher).
  texte_statut: ->
    f = S.jeu\fini!
    if f
      return {ligne_fin f}
    jeu = S.jeu
    camp = jeu\joueur!
    lignes = {
      "Aux #{joueurs[camp]} — score #{jeu\score 1} à #{jeu\score 2} — coup #{jeu.nb_coups + 1}/200"
    }
    sel = S.selection
    p = sel and jeu\piece sel.x, sel.y
    if p
      lignes[#lignes + 1] = "#{ETIQUETTE[p.type]} (force #{FORCE[p.type]}, mouvement #{MOUVEMENT[p.type]}) en #{case_nom sel.x, sel.y}"
    else
      lignes[#lignes + 1] = "Touchez une de vos pièces."
    lignes

  -- Camp humain au trait ? A deux humains (`cfg.machine` faux), les deux camps
  -- sont humains : la base laisse donc toujours jouer.
  cote_humain: (cfg) -> not cfg.machine or S.jeu\joueur! == cfg.joueur
  -- Tour de la machine : le camp adverse est au trait et la partie dure
  -- (comme la rithmomachie et les dames, une partie finie ne relance rien).
  a_la_machine: (cfg) ->
    (cfg.machine and S.jeu\joueur! == 3 - cfg.joueur and not S.jeu\fin!) or false

  -- Position du controleur : une COPIE INDEPENDANTE, reconstruite par le
  -- moteur a partir de son export (le rejeu reconstruit aussi l'historique de
  -- repetition). `bg_search` joue et annule sur cette copie, jamais sur le
  -- moteur vivant.
  position_ia: -> Traversal.importer S.jeu\exporter!
  -- Coup du moteur (objet de la copie, applique par son JETON) : on retrouve
  -- le coup equivalent de la position vivante et on le joue. Un coup absent
  -- (machine sans coup, jeton inconnu) ne change rien et renvoie faux.
  appliquer_coup_machine: (coup, position) ->
    return false unless coup and position
    c = S.jeu\coup_depuis_jeton position\jeton coup
    return false unless c
    S.jeu\jouer c
    vider_selection!
    true
}

Plateau = BasePlateau.etendre def

{
  :Plateau
  :def
  :S
  :detail_combat
}

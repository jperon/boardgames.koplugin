-- board_games_rithmomachia.moon
-- Rithmomachie, adoptee de la base factorisee `bg_plateau` (voir l'API du
-- `def` en tete de bg_plateau.moon).
--
-- Ce module ne contient plus QUE ce qui est propre au jeu :
--   * le rendu des pieces (sprites) et du plateau ;
--   * l'interaction humaine (selection, capture, reintroduction depuis la
--     reserve, choix explicite d'une destination ambigue) ;
--   * l'export/import de l'etat (instantanes d'annulation ET fichier de
--     partie) et la position pour le moteur ;
--   * le texte d'etat ;
--   * l'ecran de choix des conditions de victoire (§5) et les extras de la
--     barre (« Reintroduire », « Conditions de victoire »). Le bouton
--     « Regles » commun (bg_barre + bg_plateau) remplace l'ancien extra.
-- Tout le cycle de vie commun (ouverture, disposition, barre d'icones, tour de
-- machine, annulation, reglages, sauvegarde/reprise, fermeture) est fourni par
-- la base.
--
-- Sauvegardes : <datadir>/rithmomachia_partie.sav = export moteur + cfg=
-- (adversaire, couleur, niveau) + coups= + finie= + journal= (codages des
-- coups, cf. « Codage d'un coup » plus bas). La config y etant stockee, le
-- `def` l'expose via config_partie (bg_plateau) en plus de
-- <datadir>/rithmomachia_config.sav.

Blitbuffer = require "ffi/blitbuffer"
Device = require "device"
Dispatcher = require "dispatcher"
Font = require "ui/font"
RenderText = require "ui/rendertext"
UIManager = require "ui/uimanager"
WidgetContainer = require "ui/widget/container/widgetcontainer"
ButtonDialog = require "ui/widget/buttondialog"
InfoMessage = require "ui/widget/infomessage"
_ = require "gettext"
import min, max, floor from math
import insert from table
import open from io

Moteur = require "ai_rithmomachia"
V = require "victoires_ui"
BG = require "bg_ouverture"
BasePlateau = require("bg_plateau").BasePlateau
ui_common = require"ui_common"
Notation = require "bg_notation"
BLANC, NOIR = V.BLANC, V.NOIR
ROWS, COLS = V.ROWS, V.COLS

-- Fichier de partie (ancien nom conserve) et de config (nouveau, ecrit par la
-- base). Suffixe .sav : SMOKE_NOSAVES les efface pour tester l'ouverture
-- « sans partie en cours ».
ok_ds, DataStorage = pcall require, "datastorage"
FICHIER_PARTIE = "rithmomachia_partie.sav"
FICHIER_CONFIG = "rithmomachia_config.sav"
CHEMIN_PARTIE = ok_ds and "#{DataStorage.getDataDir!}/#{FICHIER_PARTIE}" or nil

-- Trace de journal (logger absent en test pur) ; niveau warn pour apparaitre
-- dans le journal de l'emulateur. La base trace deja ouverture / tap / bouton /
-- coup / annulation / nouvelle partie.
trace = (msg, ...) ->
  ok, logger = pcall require, "logger"
  if ok and logger and logger.warn
    logger.warn "TRACE boardgames : rithmomachia : #{msg}", ...
  true

-- ===========================================================================
-- Aides pures
-- ===========================================================================

-- Valeur d'une piece du moteur (somme des etages pour une pyramide).
valeur_de = (p) ->
  return 0 unless p
  return p.valeur unless p.forme == "pyramide"
  s = 0
  s += e.valeur for e in *p.etages
  s

-- ===========================================================================
-- Codage d'un coup (journal) et notation des cases
-- ===========================================================================
--
-- NOTATION. Les cases sont nommees depuis le camp des BLANCS, et la case
-- basse-gauche des Blancs (dans la VUE DES BLANCS, c'est-a-dire le plateau
-- retourne de 180 degres) vaut toujours « a1 ». Or cette vue est exactement
-- celle de `def.orientation` : la colonne de gauche a l'ecran est x = COLS du
-- moteur et la rangee du bas est y = 1. D'ou, en notation : colonne
-- inversee (COLS + 1 - x), rangee = y moteur (`depuis_haut = true`).
-- Concretement : moteur (8,1) = « a1 », (1,1) = « h1 », (8,16) = « a16 ».
-- La notation ne depend JAMAIS de l'orientation d'affichage : un plateau non
-- retourne nomme ses cases de la meme facon.
case_nom = (x, y) -> Notation.nom COLS + 1 - x, y, ROWS, true

-- Cle d'une piece de reserve (couleur + forme + valeurs, etages tries) :
-- meme convention que la deduplication des retours cote moteur
-- (ai_rithmomachia.cle_piece), de sorte que deux entrees de reserve
-- identiques n'ont jamais le meme codage de retour.
LETTRE = {rond: "R", triangle: "T", carre: "C", pyramide: "P"}

cle_reserve = (p) ->
  if p.forme == "pyramide"
    etages = ["#{LETTRE[e.forme]}#{e.valeur}" for e in *p.etages]
    table.sort etages
    "#{p.couleur}P{" .. table.concat(etages, "+") .. "}"
  else
    "#{p.couleur}#{LETTRE[p.forme]}#{p.valeur}"

-- Codage brut d'un coup du moteur :
--   * mouvement  : "d1e3" ; avec prises, les victimes suivent l'arrivee
--     apres un « x », separees par des virgules ; `:N` designe l'etage d'une
--     pyramide capturee ("d1e3xe4,f5:2") ;
--   * reintroduction : "+e3=<cle de la piece de reserve>".
-- Ce codage est INJECTIF sur les coups legaux d'une position : c'est lui que
-- def.rejouer! retrouve parmi jeu\coups_complets! (verifie par test sur 200
-- positions).
codage_coup = (c) ->
  if c.type == "retour"
    return "+#{case_nom c.arrivee[1], c.arrivee[2]}=#{cle_reserve c.choix.entry}"
  base = "#{case_nom c.depart[1], c.depart[2]}#{case_nom c.arrivee[1], c.arrivee[2]}"
  return base if #c.victimes == 0
  vs = {}
  for v in *c.victimes
    s = case_nom v.pos[1], v.pos[2]
    s ..= ":#{v.etage}" if v.etage
    vs[#vs + 1] = s
  base .. "x" .. table.concat(vs, ",")

-- Conditions de victoire memorisees (Reglages), validees ; defaut sinon.
victoires_memorisees = ->
  ok, r = pcall BG.Reglages.charger, "rithmomachia"
  r = {} unless ok and type(r) == "table"
  if type(r.victoires) == "table"
    valide, cfg = V.valider V.selection_depuis_config r.victoires
    return cfg if valide
  V.defaut!

-- ===========================================================================
-- Sprites des pieces (tampon carre, construit pour la taille de case u)
-- ===========================================================================
construire_sprite = (piece, u, font) ->
  r = floor u * 0.4
  size = floor(2 * r) + 4
  bb = Blitbuffer.new size, size
  cx = floor size / 2
  cy = floor size / 2
  bg = piece.couleur == NOIR and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
  bb\fill bg
  c = piece.couleur == NOIR and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
  switch piece.forme
    when "rond"
      bb\paintCircle cx, cy, r, c
      bb\paintCircle cx, cy, r, c, 1
    when "triangle"
      for y = cy - r, cy + r
        progress = (y - (cy - r)) / (2 * r)
        span = floor r * progress
        bb\paintRect cx - span, y, 2 * span, 1, c
    when "carre"
      bb\paintRect cx - r, cy - r, 2 * r, 2 * r, c
      bb\paintRect cx - r, cy - r, 2 * r, 1, c
      bb\paintRect cx - r, cy + r, 2 * r + 1, 1, c
      bb\paintRect cx - r, cy - r, 1, 2 * r, c
      bb\paintRect cx + r, cy - r, 1, 2 * r + 1, c
    when "pyramide"
      for y = cy - r, cy
        progress = (y - (cy - r)) / r
        span = floor r * progress
        bb\paintRect cx - span, y, 2 * span, 1, c
      bb\paintRect cx - r, cy, r * 2, r, c
  v = valeur_de piece
  if v and v > 0
    text = "#{v}"
    fw = floor(u * 0.2)
    dx = floor((fw * 0.9 * #text) / 2)
    dy = -floor(fw * 1)
    tc = piece.couleur == NOIR and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    RenderText\renderUtf8Text bb, cx - dx, cy - dy, font, text, true, true, tc
  {
    r: r
    draw: (dest, x, y) -> dest\blitFrom bb, x - floor(size / 2), y - floor(size / 2)
    free: -> bb\free!
  }

-- ===========================================================================
-- Etat partage (le `def` n'a pas de self : ses fonctions sont appelees en
-- fonction simple par la base). Table unique, exposee aux tests.
-- ===========================================================================
S = {
  jeu: Moteur.nouveau {victoires: V.defaut!, nul_apres: 100}
  victoires: V.defaut!
  vsel: nil
  nul_apres: 100
  coups_joues: 0
  -- Journal des coups joues depuis le debut de la partie : liste de codages
  -- bruts (codage_coup). Il fait partie de l'etat : exporte/importe avec la
  -- partie et le fichier de sauvegarde, donc l'annulation le raccourcit.
  journal: {}
  selection: nil
  dests: nil
  reserve_selection: nil
  message: ""
  victoires_attente: nil
  sauvegarde_finie: false
  cfg_partie: nil
  cfg_actuel: nil
  sprites: {}
  sprite_u: nil
  font: nil
  dialogue_victoires: nil
  dialogue_choix: nil
  dialogue_reserve: nil
  suite_ouverture: nil
}
S.vsel = V.selection_depuis_config S.victoires

vider_selection = ->
  S.selection, S.dests, S.reserve_selection, S.message = nil, nil, nil, ""

-- ===========================================================================
-- Interaction (fermetures partageant l'etat S)
-- ===========================================================================

-- Joue un coup deja valide par le moteur (mouvement ou retour), en
-- l'enregistrant dans le journal ; vrai. Seul chemin de jeu « humain ».
jouer_coup = (c) ->
  S.journal or= {}
  S.jeu\jouer c
  S.coups_joues = (S.coups_joues or 0) + 1
  S.journal[#S.journal + 1] = codage_coup c
  vider_selection!
  true

-- Selectionne la piece du joueur au trait en (x,y), ou signale l'erreur.
selectionner = (x, y) ->
  if V.piece_du_trait S.jeu, x, y
    S.selection = {x, y}
    S.dests = V.destinations S.jeu, x, y
    S.message = ""
  else
    S.selection, S.dests = nil, nil
    S.message = "Sélectionnez une pièce du joueur au trait."
  false

-- Reintroduction : joue le retour si (x,y) est une destination valide ; vrai.
tenter_retour = (x, y) ->
  map = V.retours_par_piece S.jeu
  for d in *(map[S.reserve_selection] or {})
    if d.x == x and d.y == y
      return jouer_coup d.coup
  S.message = "Réintroduction impossible : case occupée ou hors de votre moitié."
  false

decrire_coup = (c) ->
  if c.type == "retour"
    "Réintroduire #{V.etiquette_piece c.choix.entry} en #{c.arrivee[1]},#{c.arrivee[2]}"
  else
    base = "Déplacer en #{c.arrivee[1]},#{c.arrivee[2]}"
    if #c.victimes > 0
      vs = {}
      for v in *c.victimes
        pos = "en #{v.pos[1]},#{v.pos[2]}"
        pos ..= " (étage)" if v.etage
        insert vs, pos
      base .. " — capture " .. table.concat(vs, ", ")
    else
      base

-- Destination ambigue (pyramide victime en bloc/etage) : dialogue explicite.
-- Le coup choisi est joue PAR LA BASE (jouer_humain : historique, sauvegarde,
-- tour machine) — d'ou def._base.
ouvrir_choix = (coups) ->
  UIManager\close S.dialogue_choix if S.dialogue_choix
  lignes = {}
  for c in *coups
    insert lignes, {{
      text: decrire_coup c
      callback: ->
        UIManager\close S.dialogue_choix
        S.dialogue_choix = nil
        base = def._base
        base\jouer_humain -> jouer_coup c
    }}
  insert lignes, {{ text: "Annuler", callback: -> UIManager\close S.dialogue_choix }}
  S.dialogue_choix = ButtonDialog\new title: "Plusieurs coups possibles ici", modal: true, buttons: lignes
  UIManager\show S.dialogue_choix
  true

-- Reintroduction depuis la reserve : choix de la piece dans un dialogue modal,
-- puis placement au tap suivant.
mode_reintroduction = ->
  return false if S.jeu\vainqueur! != nil
  if S.cfg_actuel and S.cfg_actuel.machine and S.jeu.trait != S.cfg_actuel.joueur
    S.message = "C'est à la machine de jouer."
    return false
  S.selection, S.dests, S.reserve_selection = nil, nil, nil
  reserve = V.reserve_du_trait S.jeu
  if #reserve == 0
    S.message = "Votre réserve est vide."
    return false
  UIManager\close S.dialogue_reserve if S.dialogue_reserve
  lignes = {}
  for entry in *reserve
    insert lignes, {{
      text: "Réintroduire #{V.etiquette_piece entry}"
      callback: ->
        UIManager\close S.dialogue_reserve
        S.dialogue_reserve = nil
        S.reserve_selection = entry
        S.selection, S.dests = nil, nil
        S.message = "Placez #{V.etiquette_piece entry} sur une case libre de votre moitié."
        b = def._base
        b\redessiner! if b and b.redessiner
    }}
  insert lignes, {{ text: "Annuler", callback: -> UIManager\close S.dialogue_reserve }}
  S.dialogue_reserve = ButtonDialog\new title: "Réintroduire une pièce capturée", modal: true, buttons: lignes
  UIManager\show S.dialogue_reserve
  true

-- ===========================================================================
-- Ecran des conditions de victoire (§5)
-- ===========================================================================
-- Declarations avant usage (recursion mutuelle afficher_victoires <->
-- regler_param, et afficher -> valider).
valider_victoires = nil
regler_param = nil

afficher_victoires = (ouvrir) ->
  S.suite_ouverture = ouvrir if ouvrir
  UIManager\close S.dialogue_victoires if S.dialogue_victoires
  lignes = {}
  for cle in *V.ORDRE
    coche = S.vsel[cle] != nil
    insert lignes, {{
      text: (coche and "☑ " or "☐ ") .. V.LIBELLES[cle]
      callback: ->
        if coche
          S.vsel[cle] = nil
        else
          S.vsel[cle] = V.fusion cle
        afficher_victoires!
    }}
    if coche
      conf = S.vsel[cle]
      for p in *{"seuil", "chiffres", "pieces"}
        if V.DEFAUTS[cle][p] != nil
          meta = V.PARAMS[p]
          insert lignes, {{
            text: "    #{meta.libelle} : #{conf[p]}  (régler)"
            callback: -> regler_param cle, p
          }}
  insert lignes, {{ text: "✔ Valider", callback: -> valider_victoires! }}
  insert lignes, {{ text: "Annuler / défaut (bonis 100)", callback: ->
    S.vsel = V.selection_depuis_config V.defaut!
    afficher_victoires!
  }}
  S.dialogue_victoires = ButtonDialog\new title: "Conditions de victoire", modal: true, buttons: lignes
  UIManager\show S.dialogue_victoires
  true

regler_param = (cle, p) ->
  meta = V.PARAMS[p]
  InputDialog = require "ui/widget/inputdialog"
  dlg = nil
  dlg = InputDialog\new {
    title: "#{V.LIBELLES[cle]} — #{meta.libelle}"
    input: "#{S.vsel[cle][p]}"
    input_type: "number"
    description: "Entier ≥ #{meta.min}"
    modal: true
    buttons: {{
      { text: "Annuler", callback: -> UIManager\close dlg }
      { text: "OK", callback: ->
        txt = dlg.getInputText and dlg\getInputText! or dlg.input
        n = tonumber txt
        if n and n == floor(n) and n >= meta.min
          S.vsel[cle][p] = n
        UIManager\close dlg
        afficher_victoires!
      }
    }}
  }
  UIManager\show dlg
  true

valider_victoires = ->
  ok, res = V.valider S.vsel
  unless ok
    S.message = res
    b = def._base
    b\redessiner! if b and b.redessiner
    return false
  UIManager\close S.dialogue_victoires
  S.dialogue_victoires = nil
  -- Les conditions ne sont engagees qu'a la fin du parcours (annulation du
  -- dialogue adversaire = partie en cours intacte).
  S.victoires_attente = res
  if S.suite_ouverture
    S.suite_ouverture!
  else
    b = def._base
    b\redessiner! if b and b.redessiner
  true

-- Extra « Conditions de victoire » : affiche la configuration active.
afficher_conditions = ->
  texte = "Conditions de victoire actives :\n" .. table.concat(V.decrire(S.victoires), "\n")
  UIManager\show InfoMessage\new {text: texte, modal: true, timeout: 5}
  true

show_rules = ->
  info = debug.getinfo 1, "S"
  plugin_dir = info.source\match "@(.*/)"
  rules_path = (plugin_dir or "") .. "Rithmomachia.md"
  ReaderUI = require "apps/reader/readerui"
  ReaderUI\showReader rules_path
  true

-- ===========================================================================
-- `def` fourni a la base
-- ===========================================================================

-- Instantane complet (export moteur + compteur de coups), pour l'annulation ET
-- le fichier de partie. Fonction locale (les champs du `def` ne peuvent pas
-- s'appeler entre eux par un nom nu).
exporter = -> S.jeu\exporter! .. "\ncoups=#{S.coups_joues or 0}" ..
                   "\njournal=#{Notation.joindre S.journal or {}}"

-- Journal d'un texte « journal=... » (dernier ligne gagne si plusieurs).
lire_journal = (txt) ->
  ligne = nil
  for l in (txt or "")\gmatch "[^\n]+"
    ligne = (l\match "^journal=(.*)$") or ligne
  Notation.separer ligne

-- Ligne cfg= de la sauvegarde (ancien format : machine,joueur,niveau,nul).
cfg_ecriture = ->
  c = S.cfg_actuel or S.cfg_partie or {}
  "#{c.machine and 1 or 0},#{c.joueur or BLANC},#{c.niveau or 5},#{S.nul_apres or 100}"

def = {
  nom: "rithmomachia"
  titre: "Rithmomachie"
  colonnes: COLS
  lignes: ROWS
  fichier_partie: FICHIER_PARTIE
  fichier_config: FICHIER_CONFIG
  -- Bande libre = colonne etroite a droite du plateau 8x16 (portrait) : on
  -- abaisse le min et le max (pixels, non mis a l'echelle) pour une colonne
  -- d'icones etroite qui laisse au texte d'etat le maximum de largeur.
  taille_min_icone: 32
  taille_max_icone: 44
  machine_possible: true

  -- Rithmomachie : le plateau n'est retourne que pour que l'humain VOIE SES
  -- PIECES EN BAS. Le plateau non retourne a les Noirs (y = 9..16) en bas
  -- (DISPOSITION, ai_rithmomachia) ; il faut donc le retourner (rotation de
  -- 180 degres) quand l'humain joue les Blancs. Cette fonction est aussi le
  -- point ou la base nous transmet la config appliquee (adversaire, couleur,
  -- niveau) : on la memorise pour la ligne cfg= et la garde des taps.
  orientation: (cfg) ->
    S.cfg_actuel = cfg
    cfg.machine and cfg.joueur == BLANC or false

  nouvelle_partie_humaine: ->
    v = S.victoires_attente or S.victoires or V.defaut!
    S.victoires_attente = nil
    S.victoires = v
    S.vsel = V.selection_depuis_config v
    S.jeu = Moteur.nouveau {victoires: v, nul_apres: S.nul_apres or 100}
    S.coups_joues = 0
    S.journal = {}
    S.sauvegarde_finie = false
    S.cfg_partie = nil
    vider_selection!
    BG.Reglages.sauver "rithmomachia", {victoires: v}
    trace "nouvelle partie"
    true

  -- Lecture de la sauvegarde : conditions memorisees, puis partie sauvegardee
  -- (ancien format export moteur + cfg= + coups= + finie=).
  charger_sauvegarde: ->
    S.victoires = victoires_memorisees!
    S.vsel = V.selection_depuis_config S.victoires
    return true unless CHEMIN_PARTIE
    f = open CHEMIN_PARTIE, "r"
    return true unless f
    txt = f\read "*a"
    f\close!
    ok, j = pcall Moteur.importer, txt
    if ok and j
      S.jeu = j
      S.victoires = j.victoires or S.victoires
      S.vsel = V.selection_depuis_config S.victoires
      S.nul_apres = j.nul_apres or 100
      -- Le journal est l'etat : il fait foi. `coups=` n'est ecrit que pour
      -- l'information (aucune estimation depuis la position n'est faite).
      S.journal = lire_journal txt
      S.coups_joues = #S.journal > 0 and #S.journal or (tonumber(txt\match "coups=(%d+)") or 0)
      -- Le marqueur finie= (ancien format) prime sur l'absence de gagnant dans
      -- le moteur importe : une partie marquee terminee ne doit pas etre reprise.
      S.sauvegarde_finie = (txt\match "finie=(%d)") == "1"
      vider_selection!
      ligne = txt\match "cfg=([^\n]+)"
      if ligne
        vals = [tonumber(m) for m in ligne\gmatch "[^,]+"]
        S.cfg_partie = {machine: vals[1] == 1, joueur: vals[2] or BLANC, niveau: vals[3] or 5}
      trace "sauvegarde chargée"
    true

  -- Config lue DANS le fichier de partie (bg_plateau.config_partie).
  config_partie: -> S.cfg_partie

  sauver_sauvegarde: ->
    return false unless CHEMIN_PARTIE
    f = open CHEMIN_PARTIE, "w"
    return false unless f
    f\write exporter!
    f\write "\ncfg=#{cfg_ecriture!}"
    f\write "\nfinie=#{S.jeu\vainqueur! != nil and 1 or 0}"
    f\close!
    true

  :exporter

  importer: (s) ->
    return false unless s
    ok, j = pcall Moteur.importer, s
    if ok and j
      S.jeu = j
      S.victoires = j.victoires or S.victoires
      S.nul_apres = j.nul_apres or S.nul_apres
      S.journal = lire_journal s
      S.coups_joues = #S.journal > 0 and #S.journal or (tonumber(s\match "coups=(%d+)") or 0)
      S.sauvegarde_finie = j\vainqueur! != nil
      vider_selection!
      true
    else
      false

  est_finie: -> S.jeu\vainqueur! != nil or S.sauvegarde_finie
  resultat_partie: ->
    v = S.jeu\vainqueur!
    return nil unless v
    if v == "nul" then "1/2-1/2" elseif v == 1 then "1-0" else "0-1"
  coups_joues: -> S.coups_joues or 0

  -- Journal des coups bruts (copie defensive) ; cf. codage_coup.
  coups: -> [c for c in *(S.journal or {})]

  -- Rejoue une liste de codages depuis la position initiale. `rejouer!` est
  -- aussi le point d'entree de l'analyse : il reconstruit l'etat sans passer
  -- par la base (ni historique, ni sauvegarde).
  rejouer: (liste) ->
    v = S.victoires or V.defaut!
    S.jeu = Moteur.nouveau {victoires: v, nul_apres: S.nul_apres or 100}
    S.victoires = v
    S.journal = {}
    S.coups_joues = 0
    S.sauvegarde_finie = false
    vider_selection!
    for codage in *(liste or {})
      trouve = nil
      for c in *S.jeu\coups_complets!
        if (codage_coup c) == codage
          trouve = c
          break
      return false unless trouve
      S.jeu\jouer trouve
      S.journal[#S.journal + 1] = codage
      S.coups_joues += 1
      vider_selection!
    true

  -- Ligne de dernier coup. Les Noirs commencent et les camps alternent a
  -- chaque coup (mouvement comme reintroduction, le trait change toujours) :
  -- le camp du dernier coup est donc donne par la parite de la longueur du
  -- journal (impair = les Noirs).
  noter_dernier: ->
    n = #(S.journal or {})
    return nil if n == 0
    camp = n % 2 == 1 and "noirs" or "blancs"
    "Dernier coup : #{camp} #{S.journal[n]}"

  -- Dessin du plateau et des pieces (tampon de la taille exacte du plateau).
  -- Quand le plateau est retourne (ctx.orientation), cases, pieces, selection
  -- et points d'aide passent par Notation.pivoter ; le damier garde sa
  -- parite MOTEUR (calculee avant la rotation) et le TEXTE des pieces reste a
  -- sa place (seule la case bouge, jamais le glyphe).
  dessiner: (bb, u, ctx) ->
    S.font or= Font\getFace "scfont", ui_common.taille_px_vers_police(max(8, floor(u * 0.28)))
    if S.sprite_u != u
      S.sprites = {}
      S.sprite_u = u
    bb\fill Blitbuffer.COLOR_WHITE
    black = Blitbuffer.COLOR_BLACK
    pivot = ctx.orientation and true or false
    -- Case moteur (x, y) -> case ecran (ex, ey).
    vers_ecran = (x, y) ->
      if pivot
        Notation.pivoter x, y, COLS, ROWS
      else
        x, y
    -- Damier + grille.
    for x = 1, COLS
      bb\paintRect x * u, 0, 1, ROWS * u, black
    for y = 1, ROWS
      bb\paintRect 0, y * u, COLS * u, 1, black
      bb\paintRect COLS * u, y * u, 1, u, black
    for x = 1, COLS
      bb\paintRect x * u, ROWS * u, 1, 1, black
    for y = 1, ROWS
      for x = 1, COLS
        bb\paintRect (x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_E if (x + y) % 2 == 0
    -- Selection.
    if S.selection
      {sx, sy} = S.selection
      sx, sy = vers_ecran sx, sy
      bb\paintRect (sx - 1) * u, (sy - 1) * u, u, 3, Blitbuffer.COLOR_GRAY_A
      bb\paintRect (sx - 1) * u, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A
      bb\paintRect (sx - 1) * u + u - 3, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A
      bb\paintRect (sx - 1) * u, (sy - 1) * u + u - 3, u, 3, Blitbuffer.COLOR_GRAY_A
    -- Destinations (capture distinguee) : uniquement si l'option « afficher les
    -- mouvements possibles » est activee pour le joueur qui interagit. La
    -- surbrillance de la selection reste, elle, toujours dessinee.
    for d in *(ctx.aide and S.dests or {})
      dx, dy = vers_ecran d.x, d.y
      cx = floor (dx - 1) * u + u / 2
      cy = floor (dy - 1) * u + u / 2
      if d.capture
        bb\paintRect floor((dx - 1) * u + 1), floor((dy - 1) * u + 1), u - 2, u - 2, Blitbuffer.COLOR_GRAY_A
        bb\paintCircle cx, cy, floor(u / 4), Blitbuffer.COLOR_BLACK, 2
      else
        bb\paintCircle cx, cy, floor(u / 6), Blitbuffer.COLOR_GRAY_8
    -- Pieces.
    for y = 1, ROWS
      for x = 1, COLS
        p = S.jeu\piece x, y
        if p
          sp = S.sprites[p]
          unless sp
            sp = construire_sprite p, u, S.font
            S.sprites[p] = sp
          px, py = vers_ecran x, y
          sp.draw bb, floor((px - 1) * u + u / 2), floor((py - 1) * u + u / 2)
    true

  texte_statut: ->
    txt = V.texte_etat S.jeu, victoires: S.victoires, message: S.message
    [l for l in txt\gmatch "[^\n]+"]

  -- Joueur au trait (les pieces destinations appartiennent au trait) : sert a
  -- choisir quelle option « afficher les mouvements possibles » appliquer.
  joueur_au_trait: -> S.jeu.trait

  cote_humain: (cfg) -> S.jeu\vainqueur! == nil and S.jeu.trait == cfg.joueur
  a_la_machine: (cfg) -> cfg.machine and S.jeu\vainqueur! == nil and S.jeu.trait == (3 - cfg.joueur)

  position_ia: -> S.jeu

  -- Copie indépendante pour l'analyse en arrière-plan : reconstruction par le
  -- moteur à partir de S.jeu\exporter! (export moteur, pas def.exporter qui
  -- ajoute le journal). bg_search joue/annule sur cette copie, jamais sur le
  -- moteur vivant. L'export/import restitue intégralement l'état (victoires,
  -- nul_apres, trait, réserves, captures, pyramide, hachage).
  position_copie: -> Moteur.importer S.jeu\exporter!

  -- Crochets d'analyse (tâche 20, lot 3) : un coup du MOTEUR rendu dans le
  -- format BRUT du journal, c'est-à-dire exactement `codage_coup` (mouvement,
  -- prise avec `:étage`, réintroduction — cf. docs/formats.md). C'est le seul
  -- codeur, donc le couplage ne peut pas diverger.
  coup_vers_brut: (coup) -> codage_coup coup

  -- Échelle logistique K de l'analyse (wp = 1/(1 + exp(-score/K))) :
  -- CALIBRÉE par mesure — parties machine contre machine (bg_search niveau 2,
  -- graines 20261013/14/15), 39 positions (ces parties s'achèvent avant 30
  -- demi-coups), évaluation à PROFONDEUR 2 et non 4 : à profondeur 4 la
  -- rithmomachie (plateau 8x16) dépasse le temps utile, même sur cette
  -- machine. Médiane de |score| du meilleur coup = 266,0 ; K est cette
  -- médiane, arrondie, de sorte que la position médiane vaille wp ≈ 0,73 (le
  -- seuil « position nettement favorable » de bg_analyse).
  echelle_analyse: 267

  -- Profondeur de la recherche utilisée par l'analyse de parties (lot 3) :
  -- la rithmomachie (plateau 8x16) est beaucoup trop lente à la profondeur
  -- par défaut de bg_eval_search (4) — même sur cette machine, une position
  -- dépasse largement le temps utile. Le calibrage ci-dessus a d'ailleurs été
  -- mesuré en profondeur 2 : on s'y tient pour l'analyse.
  profondeur_analyse: 2

  appliquer_coup_machine: (coup, position) ->
    if coup
      S.journal or= {}
      S.jeu\jouer coup
      S.coups_joues = (S.coups_joues or 0) + 1
      S.journal[#(S.journal or {}) + 1] = codage_coup coup
      vider_selection!
      trace "coup machine joué"
      true
    else
      S.message = _("La machine n'a pas trouvé de coup.")
      trace "machine sans coup"
      true

  -- Interaction au tap sur une case du plateau ; vrai si l'etat a change.
  tap: (x, y) ->
    trace "tap", x, y
    return false if S.jeu\vainqueur! != nil
    if S.reserve_selection
      return tenter_retour x, y
    if S.selection
      if S.selection[1] == x and S.selection[2] == y
        S.selection, S.dests = nil, nil
        S.message = ""
        return false
      res = V.conseil_destination S.dests or {}, x, y
      if res == nil
        selectionner x, y
        return false
      -- Tout coup de mouvement porte un champ `choix` (table VIDE). Seule une
      -- destination ambigue fournit une liste non vide de coups.
      if res.choix and #res.choix > 0
        ouvrir_choix res.choix
        return false
      return jouer_coup res
    selectionner x, y
    false

  -- Extras de la barre d'icones (icones stock uniquement).
  boutons_extra: {
    {icone: "plus", nom: "Réintroduire une pièce capturée", rappel: -> mode_reintroduction!}
    {icone: "info", nom: "Conditions de victoire", rappel: -> afficher_conditions!}
  }
  extra_actif: (nom) ->
    return false if nom != "Réintroduire une pièce capturée"
    S.jeu\vainqueur! == nil and #(V.reserve_du_trait S.jeu) > 0

  -- Ecran des conditions AVANT le dialogue adversaire/couleur/niveau.
  avant_dialogue: (ouvrir) ->
    S.vsel = V.selection_depuis_config (S.victoires or V.defaut!)
    afficher_victoires ouvrir
    true
}

Plateau = BasePlateau.etendre def

-- Fonctions d'interface exposees pour les tests directs (dialogues modaux).
UI = {
  :afficher_victoires
  :afficher_conditions
  :regler_param
  :valider_victoires
  :ouvrir_choix
  :mode_reintroduction
  :show_rules
  :codage_coup
  :case_nom
  :selectionner
  :tenter_retour
  :jouer_coup
}

-- Export de la classe Plateau, de l'etat (tests) et des fonctions d'interface.
{
  :Plateau
  :def
  :S
  :UI
}

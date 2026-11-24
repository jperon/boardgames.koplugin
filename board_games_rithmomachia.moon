-- board_games_rithmomachia.moon
-- Rithmomachie, adoptee de la base factorisee `bg_plateau` (voir l'API du
-- `def` en tete de bg_plateau.moon).
--
-- Ce module ne contient plus QUE ce qui est propre au jeu :
--   * le rendu des pieces (sprites) et du plateau ;
--   * l'interaction humaine (selection, phase de capture APRES le mouvement,
--     reintroduction depuis la reserve) ;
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

-- Declaration AVANT USAGE : `def` est construit plus bas, mais les fermetures
-- d'interaction (phase de capture apres, dialogues) le lisent a l'EXECUTION et
-- ont besoin de sa version locale. Sans cette declaration, le nom serait
-- GLOBAL (nil) dans ces fermetures, et `def._base` leverait une erreur.
local def

Moteur = require "ai_rithmomachia"
V = require "victoires_ui"
BG = require "bg_ouverture"
BasePlateau = require("bg_plateau").BasePlateau
ui_common = require"ui_common"
Notation = require "bg_notation"
Rot = require "bg_rotation"
BLANC, NOIR = V.BLANC, V.NOIR
ROWS, COLS = V.ROWS, V.COLS

-- Fichier de partie (ancien nom conserve) et de config (nouveau, ecrit par la
-- base). Suffixe .sav : SMOKE_NOSAVES les efface pour tester l'ouverture
-- « sans partie en cours ».
ok_ds, DataStorage = pcall require, "datastorage"
FICHIER_PARTIE = "rithmomachia_partie.sav"
FICHIER_CONFIG = "rithmomachia_config.sav"
CHEMIN_PARTIE = ok_ds and "#{DataStorage.getDataDir!}/#{FICHIER_PARTIE}" or nil

-- Trace de journal (fabrique commune `ui_common.traceur`, prefixe fixe) ;
-- niveau warn pour apparaitre dans le journal de l'emulateur. La base trace
-- deja ouverture / tap / bouton / coup / annulation / nouvelle partie.
trace = ui_common.traceur "rithmomachia"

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
--     pyramide capturee ("d1e3xe4,f5:2") ; les captures AVANT et le relais
--     (§3.1) s'inserent entre le depart et l'arrivee, apres le depart et un
--     « > » (« d1xe5,f7>e5h1xf5 ») : meme convention que Moteur.codage_coup ;
--   * reintroduction : "+e3=<cle de la piece de reserve>".
-- Ce codage est INJECTIF sur les coups legaux d'une position (verifie par test
-- sur 200 positions). `def.rejouer` le decode directement avec
-- `Moteur.decodage_coup` et ne replie sur `jeu\coups_complets!` qu'en cas
-- d'echec (compatibilite avec les journaux anciens).
--
-- Liste de victimes « e4,f5:2 » (etage d'une pyramide suffixe par « :N »).
coder_victimes = (vs) ->
  parts = {}
  for v in *vs
    s = case_nom v.pos[1], v.pos[2]
    s ..= ":#{v.etage}" if v.etage
    parts[#parts + 1] = s
  table.concat parts, ","

codage_coup = (c) ->
  if c.type == "retour"
    return "+#{case_nom c.arrivee[1], c.arrivee[2]}=#{cle_reserve c.choix.entry}"
  base = "#{case_nom c.depart[1], c.depart[2]}"
  -- Captures AVANT et relais (§3.1) : meme convention que Moteur.codage_coup.
  va = c.victimes_avant
  if va and #va > 0
    base ..= "x" .. coder_victimes va
    base ..= ">" .. case_nom(c.relais[1], c.relais[2])
  base ..= case_nom c.arrivee[1], c.arrivee[2]
  return base unless c.victimes and #c.victimes > 0
  base .. "x" .. coder_victimes c.victimes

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
-- Forme PLEINE de rayon (ou demi-largeur) r dans la couleur c. Les quatre
-- formes passent par ici : le CONTOUR d'une piece blanche se dessine avec le
-- meme code et un rayon plus grand (r + 2), la forme par-dessus.
peindre_forme = (bb, forme, cx, cy, r, c) ->
  switch forme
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
    when "pyramide"
      for y = cy - r, cy
        progress = (y - (cy - r)) / r
        span = floor r * progress
        bb\paintRect cx - span, y, 2 * span, 1, c
      bb\paintRect cx - r, cy, r * 2, r, c

-- Tampon carre d'une piece, construit pour la taille de case u et pour la
-- couleur de la CASE survolee (`sombre` : case grise du damier).
--
-- La FORME prend la couleur de la piece : piece NOIRE pleine et noire (chiffre
-- BLANC), piece BLANCHE pleine et blanche avec un CONTOUR noir de 2 px
-- (chiffre NOIR) pour rester lisible sur une case claire. Le fond du tampon
-- prend la COULEUR DE LA CASE (jamais un carre contrastant autour de la
-- forme), d'ou le cache par (piece, couleur de case) cote dessiner. Les
-- pyramides suivent la meme regle.
construire_sprite = (piece, u, font, sombre=false) ->
  r = floor u * 0.4
  size = floor(2 * r) + 4
  bb = Blitbuffer.new size, size
  cx = floor size / 2
  cy = floor size / 2
  noir = piece.couleur == NOIR
  fond = if sombre then Blitbuffer.COLOR_GRAY_E else Blitbuffer.COLOR_WHITE
  bb\fill fond
  c = noir and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
  -- Piece blanche : le contour noir (rayon r + 2, donc 2 px d'epaisseur) est
  -- dessine SOUS la forme blanche.
  unless noir
    peindre_forme bb, piece.forme, cx, cy, r + 2, Blitbuffer.COLOR_BLACK
  peindre_forme bb, piece.forme, cx, cy, r, c
  v = valeur_de piece
  if v and v > 0
    text = "#{v}"
    fw = floor(u * 0.2)
    dx = floor((fw * 0.9 * #text) / 2)
    dy = -floor(fw * 1)
    -- Chiffre a la couleur OPPOSEE a la forme (contraste interne).
    tc = noir and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    RenderText\renderUtf8Text bb, cx - dx, cy - dy, font, text, true, true, tc
  -- `bb` et `size` sont exposes pour la copie tournee (joueur du haut) :
  -- `sprite_tourne_pour` blitte `bb\rotatedCopy 180` sans reconstruire.
  {
    r: r
    :bb
    size: size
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
  -- Origine des DEUX pyramides de la partie en cours (étages d'origine, sous
  -- forme {forme, valeur} dans l'ordre du jeu). Elle fait partie de l'état :
  -- fixée à la création, conservée par annuler/rejouer, écrite dans le .sav
  -- et l'archive. L'aperçu de marge la lit, JAMAIS la disposition courante du
  -- CSV (Moteur.PYRAMIDES), qui ne décrit que les PARTIES NEUVES.
  origine_pyramides: nil
  selection: nil
  -- Destinations de la piece selectionnee : liste RENDUE PAR LE MOTEUR
  -- (`jeu\destinations`), entrees {x, y, regulier} enrichies pour le dessin de
  -- `capture` (une arrivee reguliere peut capturer, cf. `selectionner`).
  dests: nil
  -- Phase « capture APRES le mouvement » (§3.3 des regles) : nil hors phase,
  -- sinon {depart, arrivee, options, choisies, relais, victimes_avant}.
  -- `options` est la liste `jeu\captures_apres` ; `choisies` associe la cle de
  -- case a l'option retenue ; `victimes_avant` et `relais` sont ceux de la
  -- phase de capture AVANT qui a precede, et font partie du coup final. RIEN
  -- n'est joue tant que le joueur n'a pas valide.
  capture_apres: nil
  -- Phase « capture AVANT le mouvement » (§3.1 des regles) : nil hors phase,
  -- sinon {depart, options, choisies, relais, attente_relais}. `options` est la
  -- liste `jeu\captures_avant` ; `choisies` associe la cle de case a l'option
  -- retenue ; `relais` est la case de relais retenue (nil tant que le joueur
  -- n'a pas valide la phase) ; `attente_relais` signale que plusieurs victimes
  -- sont cochees et que le joueur doit designer la case de relais. RIEN n'est
  -- joue avant la validation finale (le coup passe par valider_et_jouer).
  capture_avant: nil
  reserve_selection: nil
  message: ""
  victoires_attente: nil
  sauvegarde_finie: false
  cfg_partie: nil
  cfg_actuel: nil
  sprites: {}
  sprites_tournes: {}
  sprite_u: nil
  font: nil
  dialogue_victoires: nil
  dialogue_choix: nil
  dialogue_pyramide: nil
  dialogue_reserve: nil
  suite_ouverture: nil
}
S.vsel = V.selection_depuis_config S.victoires

-- Sprite d'une piece pour la couleur de CASE sous elle : cache indexe par
-- piece PUIS par couleur de case (1 = case grise, 2 = case claire). Les
-- invalidations restent S.sprites / S.sprites_tournes / S.sprite_u
-- (changement de taille de case).
sprite_pour = (piece, u, sombre) ->
  cache = S.sprites[piece]
  unless cache
    cache = {}
    S.sprites[piece] = cache
  par = sombre and 1 or 2
  sp = cache[par]
  unless sp
    sp = construire_sprite piece, u, S.font, sombre
    cache[par] = sp
  sp

-- Copie TOURNEE de 180 degres d'un sprite (joueur du haut,
-- ctx.pieces_tournees) : cache S.sprites_tournes avec la MEME cle
-- (piece, puis couleur de case) que S.sprites, invalide avec lui quand u
-- change ; la piece « fantome » y passe comme les autres.
sprite_tourne_pour = (piece, u, sombre) ->
  cache = S.sprites_tournes[piece]
  unless cache
    cache = {}
    S.sprites_tournes[piece] = cache
  par = sombre and 1 or 2
  rs = cache[par]
  unless rs
    sp = sprite_pour piece, u, sombre
    rs = sp.bb\rotatedCopy 180
    cache[par] = rs
  rs

-- Blit d'une piece, droite ou tournee (joueur du haut) : le sprite tourne
-- est centre comme le sprite droit (meme taille, rotation 180 degres).
dessiner_piece = (bb, piece, u, sombre, cx, cy, tourne) ->
  if tourne
    rs = sprite_tourne_pour piece, u, sombre
    rs_taille = S.sprites[piece] and S.sprites[piece][sombre and 1 or 2] and S.sprites[piece][sombre and 1 or 2].size or rs\getWidth!
    bb\blitFrom rs, floor(cx - rs_taille / 2), floor(cy - rs_taille / 2)
  else
    sp = sprite_pour piece, u, sombre
    sp.draw bb, cx, cy

-- ===========================================================================
-- Apercu de marge (def.apercu) : les etages des DEUX pyramides
-- ===========================================================================
-- Deux rangees (« Blancs », puis « Noirs »), chacune montrant les etages
-- d'ORIGINE de la pyramide dans l'ordre du jeu, puis le TOTAL restant. Chaque
-- etage est peint comme la piece du plateau (meme `peindre_forme`, memes
-- couleurs : forme de la couleur de la piece, contour noir pour les blanches,
-- chiffre contraste) ; un etage CAPTURE est estompe (gris) et BARRE. Une
-- pyramide absente du plateau barre tous ses etages et met le total a 0.
--
-- Contrat de la base (bg_plateau) : `def.apercu = {hauteur: (largeur) -> px,
-- dessiner: (bb, rect) -> nil}` ; `dessiner` peint dans un Blitbuffer de la
-- taille EXACTE de `rect`, en coordonnees LOCALES 0..w-1 / 0..h-1.
--
-- Etages d'ORIGINE de la PARTIE EN COURS. Deux sources seulement :
--   * S.origine_pyramides, copie faite a la creation puis transportee par le
--     .sav, l'instantane d'annulation et l'archive ;
--   * a defaut, une copie de Moteur.PYRAMIDES (disposition courante du CSV),
--     pour une position de test construite sans passer par le `def`.
-- Les listes du CSV ne sont JAMAIS lues directement pour l'apercu d'une partie
-- deja entamee : une ancienne sauvegarde garde sa propre attribution.
copier_origine = (src) ->
  src or= Moteur.PYRAMIDES
  copie = {}
  for j in *{BLANC, NOIR}
    copie[j] = [{forme: e.forme, valeur: e.valeur} for e in *(src[j] or {})]
  copie

pyramides_origine = -> S.origine_pyramides or copier_origine!

-- Cle d'un etage : la FORME compte autant que la VALEUR. Les deux pyramides
-- partagent des valeurs (25, 36) sous des formes differentes : « present »
-- ne se deduit JAMAIS de la seule valeur.
cle_etage = (etage) -> "#{etage.forme}|#{etage.valeur}"

-- SERIALISATION des etages d'origine. Memes lettres que le .sav du moteur
-- (R = rond, T = triangle, C = carre) ; deux lignes `origine1=` / `origine2=`
-- dans le .sav et l'instantane, deux entrees de config dans l'archive.
FORME_PAR_LETTRE = {R: "rond", T: "triangle", C: "carre"}

encoder_etages = (etages) ->
  table.concat ["#{LETTRE[e.forme]}#{e.valeur}" for e in *etages], "+"

decoder_etages = (texte) ->
  etages = {}
  for part in (texte or "")\gmatch "[^+]+"
    lettre, valeur = part\match "^([RTC])(%d+)$"
    continue unless lettre
    etages[#etages + 1] = {forme: FORME_PAR_LETTRE[lettre], valeur: tonumber valeur}
  etages

-- Lecture des lignes `origineN=` d'un .sav ou d'un instantane (la derniere
-- gagne si plusieurs) ; nil si l'une des deux manque ou est illisible.
lire_origine_texte = (txt) ->
  origine = {}
  for j in *{BLANC, NOIR}
    ligne = nil
    for l in (txt or "")\gmatch "[^\n]+"
      v = l\match "^origine#{j}=(.*)$"
      ligne = v if v
    return nil unless ligne
    etages = decoder_etages ligne
    return nil if #etages == 0
    origine[j] = etages
  origine

-- Meme chose dans la config d'une PARTIE ARCHIVEE.
lire_origine_config = (cfg) ->
  return nil unless cfg and cfg.origine1 and cfg.origine2
  a, b = decoder_etages(cfg.origine1), decoder_etages(cfg.origine2)
  return nil if #a == 0 or #b == 0
  {[BLANC]: a, [NOIR]: b}

-- Etages RESTANTS des pyramides d'une position (plateau + reserve), pour la
-- deduction sur une sauvegarde ancienne qui ne porte pas d'origine.
restantes_pyramides = (jeu) ->
  restants = {[BLANC]: {}, [NOIR]: {}}
  return restants unless jeu
  ajouter = (p) ->
    return unless p and p.forme == "pyramide" and restants[p.couleur]
    for e in *(p.etages or {})
      restants[p.couleur][cle_etage e] = true
  if jeu.piece
    for y = 1, ROWS
      for x = 1, COLS
        ajouter jeu\piece x, y
  for j in *{BLANC, NOIR}
    for p in *(jeu.reserve and jeu.reserve[j] or {})
      ajouter p
  restants

contient_etages = (liste, restants) ->
  presents = {}
  presents[cle_etage e] = true for e in *liste
  for cle in pairs restants
    return false unless presents[cle]
  true

-- Déduction pour un .sav ancien : chaque camp prend, parmi les DEUX listes du
-- CSV, celle qui contient tous ses etages restants (forme + valeur). Les deux
-- listes sont disjointes par (forme, valeur), donc l'appariement est unique.
-- Une pyramide entierement prise n'est determinable par aucun etage : on prend
-- alors la liste de l'autre camp par exclusion ; si les deux camps sont
-- indeterminables, on retombe sur la disposition courante.
deduire_origine = (jeu) ->
  restants = restantes_pyramides jeu
  choix = {}
  for j in *{BLANC, NOIR}
    continue if next(restants[j]) == nil
    for k in *{BLANC, NOIR}
      if contient_etages Moteur.PYRAMIDES[k], restants[j]
        choix[j] = k
        break
  for j in *{BLANC, NOIR}
    unless choix[j]
      autre = 3 - j
      if choix[autre]
        choix[j] = 3 - choix[autre]
      else
        choix[j] = j
  copier_origine {
    [BLANC]: Moteur.PYRAMIDES[choix[BLANC]]
    [NOIR]: Moteur.PYRAMIDES[choix[NOIR]]
  }

-- Origine d'une charge : explicite si le texte la porte, sinon deduite de la
-- position importee (anciens .sav et anciens instantanes).
connaitre_origine = (txt, jeu) -> lire_origine_texte(txt) or deduire_origine(jeu)

-- Etat des etages des deux pyramides pour l'apercu. PUR : ne touche a aucun
-- Blitbuffer ni a aucune police, lit seulement le plateau de `jeu` (defaut :
-- la partie en cours) et l'origine de la partie (`S.origine_pyramides`, ou
-- `origine` fournie explicitement). Rend une liste dans l'ordre d'affichage :
--   { {couleur, etiquette, etages = {{forme, valeur, present}}, total}, ... }
-- `present` = l'etage est encore sur une pyramide de cette couleur (union des
-- pyramides de la couleur : une seule en pratique). `total` = somme des
-- valeurs restantes (0 si la pyramide n'est plus sur le plateau).
etages_pyramides = (jeu, origine) ->
  jeu = S.jeu unless jeu
  restants = {[BLANC]: {}, [NOIR]: {}}
  if jeu and jeu.piece
    for y = 1, ROWS
      for x = 1, COLS
        p = jeu\piece x, y
        continue unless p and p.forme == "pyramide" and restants[p.couleur]
        etages = p.etages or {}
        for e in *etages
          restants[p.couleur][cle_etage e] = true
  origines = origine or pyramides_origine!
  lignes = {}
  for j in *{BLANC, NOIR}
    etages = {}
    total = 0
    for o in *origines[j]
      present = restants[j][cle_etage o] == true
      total += o.valeur if present
      etages[#etages + 1] = {forme: o.forme, valeur: o.valeur, present: present}
    lignes[#lignes + 1] = {
      couleur: j
      etiquette: j == BLANC and "Blancs" or "Noirs"
      :etages
      :total
    }
  lignes

-- Geometrie de l'apercu : tout se deduit de la LARGEUR disponible, de sorte
-- qu'etiquette + six etages + total tiennent sur une rangee. La taille de
-- piece s'adapte a la largeur et reste bornee par APERCU_PIECE_MAX ;
-- `hauteur_dispo` (facultatif) la borne en plus a la bande reellement offerte
-- par la base. Pure (ni police ni tampon).
APERCU_COLONNES = 6     -- etages a loger sur une rangee (maximum du jeu)
APERCU_PIECE_MAX = 48   -- diametre maximal d'un etage (px)
APERCU_ECART = 3        -- ecart minimal entre etages / colonnes (px)
APERCU_MARGE = 2        -- marge interieure de l'apercu (px)

GEOMETRIE_NULLE = {
  largeur: 0, piece: 0, etiquette: 0, total: 0, x_etages: 0, x_total: 0,
  pas: 0, ligne_h: 0, police: 0, hauteur: 0
}

geometrie_apercu = (largeur, hauteur_dispo=nil) ->
  largeur = floor(max(0, type(largeur) == "number" and largeur or 0))
  return GEOMETRIE_NULLE if largeur < 1
  piece = floor((largeur - 2 * APERCU_MARGE - (APERCU_COLONNES + 1) * APERCU_ECART) / (APERCU_COLONNES + 3))
  piece = min(APERCU_PIECE_MAX, piece)
  piece = max(4, piece)
  if hauteur_dispo
    piece = max(4, min(piece, floor(hauteur_dispo / 2) - APERCU_ECART))
  etiquette = floor(piece * 1.8)  -- « Blancs » / « Noirs »
  total = floor(piece * 1.0)      -- « 190 » / « 91 »
  x_etages = APERCU_MARGE + etiquette + APERCU_ECART
  x_total = largeur - APERCU_MARGE - total
  place = x_total - APERCU_ECART - x_etages - APERCU_COLONNES * piece
  pas = piece + APERCU_ECART
  pas += floor(place / (APERCU_COLONNES - 1)) if APERCU_COLONNES > 1 and place > 0
  ligne_h = piece + max(4, floor(piece * 0.3))
  {
    :largeur, :piece, :etiquette, :total, :x_etages, :x_total, :pas, :ligne_h
    police: max(8, floor(piece * 0.45))
    hauteur: 2 * ligne_h
  }

-- Polices de l'apercu, cachen par taille KOReader (la conversion px -> taille
-- de police est celle du plateau : ui_common.taille_px_vers_police).
faces_apercu = {}
face_apercu = (px) ->
  taille = ui_common.taille_px_vers_police(max(8, floor(px)))
  face = faces_apercu[taille]
  unless face
    face = Font\getFace "scfont", taille
    faces_apercu[taille] = face
  face

-- Chiffre centre dans la forme : MEME placement que `construire_sprite`
-- (dx = demi-chasse estimee, baseline sous le centre).
texte_centre = (bb, cx, cy, r, face, texte, c) ->
  fw = max(1, floor(r * 0.5))
  dx = floor((fw * 0.9 * #texte) / 2)
  RenderText\renderUtf8Text bb, cx - dx, cy + fw, face, texte, true, true, c
  true

-- Peint un etage en coordonnees locales : forme PLEINE de la couleur de la
-- piece, contour noir de 2 px pour les blanches, chiffre contraste — la regle
-- exacte de `construire_sprite`. Etage absent : forme grise, chiffre gris et
-- BARRE noire par-dessus (l'etage reste identifiable mais marque pris).
dessiner_etage = (bb, etage, couleur, piece, cx, cy, face) ->
  r = max(1, floor(piece * 0.4))
  noir = couleur == NOIR
  if etage.present
    c = noir and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    peindre_forme bb, etage.forme, cx, cy, r + 2, Blitbuffer.COLOR_BLACK unless noir
    peindre_forme bb, etage.forme, cx, cy, r, c
    tc = noir and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    texte_centre bb, cx, cy, r, face, "#{etage.valeur}", tc
  else
    peindre_forme bb, etage.forme, cx, cy, r, Blitbuffer.COLOR_GRAY
    texte_centre bb, cx, cy, r, face, "#{etage.valeur}", Blitbuffer.COLOR_GRAY
    bb\paintRect cx - r - 2, cy - 1, 2 * r + 4, 2, Blitbuffer.COLOR_BLACK
  true

-- Remplit le tampon de l'apercu (coordonnees LOCALES). Ne leve jamais : une
-- bande trop etroite ou trop basse ne peint simplement rien.
dessiner_apercu = (bb, rect) ->
  return nil unless bb and rect
  largeur = rect.w or rect.width or 0
  hauteur = rect.h or rect.height or 0
  g = geometrie_apercu largeur, hauteur
  return nil if g.piece <= 0 or g.hauteur <= 0
  -- Fond clair, comme le plateau (le jeu se dessine toujours en clair, meme
  -- en mode nuit : la base a rempli le tampon de la couleur opposee).
  bb\fill Blitbuffer.COLOR_WHITE
  face_libelle = face_apercu g.police
  face_chiffre = face_apercu(g.piece * 0.28)
  ligne_h = max(1, floor(hauteur / 2))
  lignes = etages_pyramides S.jeu
  for i, ligne in ipairs lignes
    cy = floor(ligne_h * (i - 0.5))
    -- Etiquette de la couleur, a gauche de la rangee.
    RenderText\renderUtf8Text bb, APERCU_MARGE, cy + floor(g.police * 0.35),
      face_libelle, ligne.etiquette, true, true, Blitbuffer.COLOR_BLACK
    -- Etages, dans l'ordre d'origine.
    for k, etage in ipairs ligne.etages
      cx = g.x_etages + floor((k - 1) * g.pas + g.piece / 2)
      dessiner_etage bb, etage, ligne.couleur, g.piece, cx, cy, face_chiffre
    -- TOTAL restant, a droite de la rangee.
    texte = "#{ligne.total}"
    chasse = floor(g.police * 0.6 * #texte)
    RenderText\renderUtf8Text bb, g.x_total + max(0, floor((g.total - chasse) / 2)),
      cy + floor(g.police * 0.35), face_libelle, texte, true, true, Blitbuffer.COLOR_BLACK
  true

-- Bascule « Sans verification » (mode « coups libres » du moteur, cf.
-- ai_rithmomachia). MEME mecanisme que la Rithmomachie des echecs
-- (board_games_chess.moon) : la valeur par defaut est FAUSSE, c.-a-d.
-- verifications ACTIVES ; une nouvelle partie (ou un rejeu) y revient.
sans_verification = false

-- Cle de memorisation dans les reglages de KOReader.
REGLE_SANS_VERIFICATION = "rithmomachia_sans_verification"

-- Persistance. `G_reader_settings` est une GLOBALE de KOReader (surtout pas un
-- `require`) ; elle est absente en test pur, d'ou la garde.
lire_reglage_sans_verification = ->
  return false unless G_reader_settings and G_reader_settings.readSetting
  G_reader_settings\readSetting(REGLE_SANS_VERIFICATION) == true

ecrire_reglage_sans_verification = ->
  return false unless G_reader_settings and G_reader_settings.saveSetting
  G_reader_settings\saveSetting REGLE_SANS_VERIFICATION, sans_verification
  G_reader_settings\close! if G_reader_settings.close
  true

-- Applique la bascule : etat du module, champ lu par le MOTEUR
-- (`S.jeu.sans_verification`), memorisation, trace, et rafraichissement de la
-- barre d'icones si l'appelant fournit le plateau (`p`) : l'icone du bouton
-- extra suit l'etat.
regler_sans_verification = (valeur, p) ->
  sans_verification = valeur and true or false
  S.jeu.sans_verification = sans_verification if S.jeu
  ecrire_reglage_sans_verification!
  trace "sans vérification", sans_verification
  p\rafraichir_barre! if p and p.rafraichir_barre
  sans_verification

vider_selection = ->
  S.selection, S.dests, S.reserve_selection, S.message = nil, nil, nil, ""
  S.capture_apres, S.capture_avant = nil, nil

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
-- Les destinations viennent du MOTEUR (`jeu\destinations case, relais`,
-- contrat §6) : une entree par case d'arrivee, {x, y, regulier}. Le champ
-- `capture` n'est qu'une AIDE AU DESSIN (une arrivee irreguliere ne capture
-- jamais). Les coups ne sont plus enumeres : la capture APRES se choisit
-- apres le tap, sur la seule case d'arrivee touchee.
selectionner = (x, y) ->
  unless V.piece_du_trait S.jeu, x, y
    S.selection, S.dests, S.capture_apres, S.capture_avant = nil, nil, nil, nil
    S.message = "Sélectionnez une pièce du joueur au trait."
    return false
  S.capture_apres, S.capture_avant = nil, nil
  S.selection = {x, y}
  S.dests = S.jeu\destinations {x, y}
  for d in *S.dests
    d.capture = d.regulier and #(S.jeu\captures_apres {x, y}, {d.x, d.y}, {}, nil) > 0
  -- Victimes capturables AVANT le deplacement (§3.1) : mises en evidence en
  -- meme temps que les destinations. Tant qu'AUCUNE n'est cochee, la
  -- selection se comporte exactement comme avant (toucher une destination
  -- joue le coup).
  avant = S.jeu\captures_avant {x, y}
  if #avant > 0
    S.capture_avant = {
      depart: {x, y}
      options: avant
      choisies: {}
      relais: nil
      attente_relais: false
    }
    S.message = "Captures avant possibles : cochez vos victimes, puis votre pièce."
  else
    S.message = ""
  true

-- Cle de case d'une option de victime : au plus UNE option retenue par case
-- (§2.11), meme quand plusieurs lectures sont possibles (pyramide).
cle_victime = (v) -> "#{v.pos[1]},#{v.pos[2]}"

-- Options de capture groupees par case, dans l'ordre du moteur : une pyramide
-- victime en donne plusieurs (« en bloc » + une par etage).
options_par_case = (options) ->
  map, ordre = {}, {}
  for v in *options
    cle = cle_victime v
    unless map[cle]
      map[cle] = {}
      ordre[#ordre + 1] = cle
    insert map[cle], v
  map, ordre

-- Options RETENUES d'une phase de capture (map cle -> option), dans un ordre
-- STABLE : rangee puis colonne. C'est l'ordre du coup transmis au moteur et
-- celui du codage du journal.
victimes_retenues = (choisies) ->
  liste = [v for _, v in pairs (choisies or {})]
  table.sort liste, (a, b) ->
    a.pos[2] != b.pos[2] and a.pos[2] < b.pos[2] or
      (a.pos[2] == b.pos[2] and a.pos[1] < b.pos[1])
  liste

-- Redessine le plateau apres une mutation faite depuis un DIALOGUE (un tap,
-- lui, est deja suivi d'un dessin par la base).
rafraichir_plateau = ->
  b = def._base
  b\redessiner! if b and b.redessiner
  true

-- Verification par le moteur (`coup_legal`) puis jeu par le chemin commun
-- (journal, annulation, sauvegarde, tour de la machine : `jouer_coup` puis
-- `true` rendu a la base, qui empile l'instantane et relance le tour).
valider_et_jouer = (c) ->
  unless S.jeu\coup_legal c
    S.message = "Coup illégal : vérifiez les victimes choisies."
    return false
  jouer_coup c

-- Coup construit a partir des victimes RETENUES de la phase courante. Aucune
-- victime est une valeur parfaitement legale (§2 : captures FACULTATIVES).
coup_capture_apres = ->
  ca = S.capture_apres
  {
    type: "mouvement"
    depart: ca.depart
    arrivee: ca.arrivee
    victimes: victimes_retenues ca.choisies
    -- Captures AVANT deja validees, et relais emprunte pour le second bond
    -- (§3.1) : ils font partie integrante du coup.
    victimes_avant: ca.victimes_avant or {}
    relais: ca.relais
    choix: {}
  }

-- Entree dans la phase « capture apres » : la piece est MONTREE sur l'arrivee
-- (dessin seulement : le moteur ne la deplace qu'a la validation), les
-- victimes possibles sont mises en evidence. Aucune capture automatique.
-- `victimes_avant` et `relais` viennent de la phase precedente (capture AVANT
-- §3.1) ; vides par defaut (etape 1, inchangee).
entrer_capture_apres = (depart, arrivee, options, victimes_avant, relais) ->
  S.capture_avant = nil
  S.capture_apres = {
    depart: depart
    arrivee: arrivee
    options: options
    choisies: {}
    relais: relais
    victimes_avant: victimes_avant or {}
  }
  S.selection = {arrivee[1], arrivee[2]}
  S.dests = nil
  S.message = "Captures possibles : touchez vos victimes, puis votre pièce pour valider."
  -- Rend `false` : rien n'est joue (ni instantane, ni sauvegarde, ni tour de
  -- la machine). Le dessin est de toute facon rafraichi par la base.
  false

-- Coche une victime de la phase courante (les dialogues rappellent ici). La
-- phase active est celle de la capture APRES si elle existe, sinon celle de la
-- capture AVANT : le dialogue de pyramide est ainsi partage par les deux.
choisir_victime = (cle, v) ->
  if S.capture_apres
    S.capture_apres.choisies[cle] = v
  elseif S.capture_avant
    S.capture_avant.choisies[cle] = v
  else
    return false
  rafraichir_plateau!
  true

-- Pyramide victime : plusieurs lectures (en bloc ou etage par etage) ->
-- dialogue « toute la pyramide » / « étage X » / « Annuler », sur le modele de
-- `choisir_capture_pyramide` de l'ancien plugin
-- (rithmomachie.koplugin/main.moon). Le choix ne JOUE rien : il coche la
-- victime, la validation reste un tap sur sa propre piece.
ouvrir_choix_pyramide = (cle, options) ->
  UIManager\close S.dialogue_pyramide if S.dialogue_pyramide
  lignes = {}
  for v in *options
    texte = nil
    if v.etage
      py = S.jeu\piece v.pos[1], v.pos[2]
      etage = py and py.etages and py.etages[v.etage]
      texte = "Capturer l'étage " .. (etage and V.etiquette_piece(etage) or "#{v.etage}")
    else
      texte = "Capturer toute la pyramide"
    insert lignes, {{
      text: texte
      callback: ->
        UIManager\close S.dialogue_pyramide
        S.dialogue_pyramide = nil
        choisir_victime cle, v
    }}
  insert lignes, {{
    text: "Annuler"
    callback: ->
      UIManager\close S.dialogue_pyramide
      S.dialogue_pyramide = nil
  }}
  S.dialogue_pyramide = ButtonDialog\new title: "Choix de capture", modal: true, buttons: lignes
  UIManager\show S.dialogue_pyramide
  false

-- Phase « capture apres » : toucher une victime proposee la selectionne, la
-- retoucher la deselectionne (pyramide : dialogue en bloc / etage) ; toucher sa
-- PROPRE piece (celle qui vient de bouger, montree sur l'arrivee) VALIDE le
-- coup avec les victimes retenues, eventuellement aucune.
tap_capture_apres = (x, y) ->
  ca = S.capture_apres
  cle = "#{x},#{y}"
  if (x == ca.arrivee[1] and y == ca.arrivee[2]) or (V.piece_du_trait S.jeu, x, y)
    return valider_et_jouer coup_capture_apres!
  opts = (options_par_case ca.options)[cle]
  unless opts
    S.message = "Touchez une victime possible, ou votre pièce pour valider."
    return false
  if ca.choisies[cle]
    ca.choisies[cle] = nil
    S.message = "Victime retirée."
    rafraichir_plateau!
    return false
  unless #opts > 1
    ca.choisies[cle] = opts[1]
    p = S.jeu\piece x, y
    S.message = "Victime retenue : #{p and V.etiquette_piece(p) or "?"}."
    rafraichir_plateau!
    return false
  ouvrir_choix_pyramide cle, opts
  false

-- Coup vers `arrivee` : sans victime possible le coup est joue DIRECTEMENT ;
-- sinon on entre dans la phase « capture apres » (rendre `false` : rien n'est
-- joue, la base ne doit ni empiler d'instantane ni relancer le tour).
tenter_destination = (depart, arrivee) ->
  options = S.jeu\captures_apres depart, arrivee, {}, nil
  if #options == 0
    return valider_et_jouer {
      type: "mouvement"
      depart: depart
      arrivee: arrivee
      victimes: {}
      victimes_avant: {}
      relais: nil
      choix: {}
    }
  entrer_capture_apres depart, arrivee, options
  false

-- Destination de `dests` (liste du moteur) correspondant a la case, ou nil.
trouver_destination = (dests, x, y) ->
  dests or= {}
  for d in *dests
    return d if d.x == x and d.y == y
  nil

-- ===========================================================================
-- Phase « capture AVANT le mouvement » (§3.1 des regles)
-- ===========================================================================
--
-- Deroule : (1) la piece selectionnee menace des victimes (`captures_avant`),
-- les toucher les coche / decoche ; (2) toucher sa PROPRE piece valide la
-- phase et fixe le RELAIS = case d'une des victimes cochees (automatique s'il
-- n'y en a qu'une, sinon le joueur touche l'une des cases cochees) ; (3) seules
-- les destinations REGULIERES depuis le relais sont proposees, la piece etant
-- montree sur le relais ; (4) toucher une destination construit le coup avec
-- `victimes_avant` et `relais`, puis enchaine sur la phase de capture APRES
-- existante. Aucune capture n'est automatique et RIEN n'est joue sans passer
-- par `valider_et_jouer` (journal, annulation, sauvegarde et machine d'etat
-- communs).

-- Abandon de la phase : etat d'affichage restaure (plus de selection, plus de
-- coche, plus de destination). Rien n'ayant ete joue, le moteur, le journal et
-- l'annulation sont intacts.
abandonner_avant = ->
  vider_selection!
  false

-- Coche / decoche une victime avant. Pyramide victime : meme dialogue que
-- pour la capture apres (`ouvrir_choix_pyramide`, une entree par lecture).
cocher_victime_avant = (cle, opts) ->
  ca = S.capture_avant
  if ca.choisies[cle]
    ca.choisies[cle] = nil
    S.message = "Victime avant retirée."
    rafraichir_plateau!
    return false
  unless #opts > 1
    ca.choisies[cle] = opts[1]
    p = S.jeu\piece opts[1].pos[1], opts[1].pos[2]
    S.message = "Victime avant retenue : #{p and V.etiquette_piece(p) or "?"}."
    rafraichir_plateau!
    return false
  ouvrir_choix_pyramide cle, opts
  false

-- Fixe la case de relais (celle d'une victime retenue) : la piece y est
-- MONTREE (dessin seulement) et seules les destinations REGULIERES depuis le
-- relais sont proposees, les victimes retenues etant traitees comme vides.
-- La case de DEPART est retiree de la liste : le moteur la considere vide (le
-- saut vers le relais n'est pas un mouvement) mais y revenir n'est jamais un
-- coup legal (`coup_legal` refuse une arrivee egale au depart).
-- Rend `false` : rien n'est joue, la base ne doit ni empiler d'instantane ni
-- relancer le tour (le dessin est deja rafraichi par la base).
choisir_relais = (ca, x, y) ->
  ca.relais = {x, y}
  ca.attente_relais = false
  S.selection = {x, y}
  dests = S.jeu\destinations ca.depart, ca.relais, victimes_retenues ca.choisies
  S.dests = [d for d in *dests when not (d.x == ca.depart[1] and d.y == ca.depart[2])]
  S.message = "Relais en #{x},#{y} : mouvement régulier depuis le relais uniquement."
  rafraichir_plateau!
  false

-- Validation de la phase de coche (tap sur sa propre piece) : relais
-- automatique s'il n'y a qu'une victime retenue, sinon attente du choix du
-- joueur (il touchera l'une des cases cochees).
valider_avant = ->
  ca = S.capture_avant
  cles = [cle for cle in pairs ca.choisies]
  return abandonner_avant! if #cles == 0
  if #cles == 1
    rx, ry = cles[1]\match "^(%d+),(%d+)$"
    choisir_relais ca, tonumber(rx), tonumber(ry)
  else
    ca.attente_relais = true
    S.dests = nil
    S.message = "Touchez la case de relais parmi vos victimes retenues."
    rafraichir_plateau!
  false

-- Coup vers `arrivee` en tenant compte des captures avant : sans victime
-- possible apres le mouvement, le coup est joue DIRECTEMENT (avec
-- `victimes_avant` et `relais`) ; sinon on enchaine sur la phase de capture
-- APRES, qui les reportera dans le coup final.
tenter_destination_avant = (depart, arrivee) ->
  ca = S.capture_avant
  va = victimes_retenues ca.choisies
  relais = ca.relais
  options = S.jeu\captures_apres depart, arrivee, va, relais
  if #options == 0
    return valider_et_jouer {
      type: "mouvement"
      depart: depart
      arrivee: arrivee
      victimes: {}
      victimes_avant: va
      relais: relais
      choix: {}
    }
  -- Rien n'est joue : la base ne doit ni empiler d'instantane ni relancer le
  -- tour (cf. `tenter_destination` de l'etape 1).
  entrer_capture_apres depart, arrivee, options, va, relais
  false

-- Routage des taps pendant la phase de capture AVANT : coche d'une victime,
-- validation par sa propre piece, choix du relais, choix de la destination, ou
-- abandon (case non pertinente / deselection).
tap_capture_avant = (x, y) ->
  ca = S.capture_avant
  cle = "#{x},#{y}"
  -- Relais deja fixe : seules les destinations comptent ; toucher une AUTRE
  -- victime retenue change le relais, toute autre case abandonne.
  if ca.relais
    if trouver_destination S.dests, x, y
      return tenter_destination_avant ca.depart, {x, y}
    if ca.choisies[cle]
      return choisir_relais ca, x, y
    return abandonner_avant!
  -- Plusieurs victimes retenues : le joueur designe la case de relais.
  if ca.attente_relais
    if ca.choisies[cle]
      return choisir_relais ca, x, y
    return abandonner_avant!
  -- Sa propre piece (celle du depart) : valide la phase ; sans aucune victime
  -- cochee c'est la deselection d'avant.
  if S.selection and S.selection[1] == x and S.selection[2] == y
    return abandonner_avant! if next(ca.choisies) == nil
    return valider_avant!
  opts = (options_par_case ca.options)[cle]
  if opts
    return cocher_victime_avant cle, opts
  -- Une AUTRE piece du trait : nouvelle selection (comportement d'avant).
  if V.piece_du_trait S.jeu, x, y
    selectionner x, y
    return false
  if trouver_destination S.dests, x, y
    -- Aucune victime cochee : comportement de l'etape 1, inchange.
    return tenter_destination ca.depart, {x, y} if next(ca.choisies) == nil
    -- Des victimes sont cochees : la phase doit d'abord etre validee.
    S.message = "Touchez votre pièce pour valider vos captures avant."
    rafraichir_plateau!
    return false
  abandonner_avant!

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

-- Dialogue « plusieurs coups pour la meme arrivee » de l'ANCIEN flux. Il
-- n'est plus utilise par l'interaction (la capture APRES se choisit sur le
-- plateau, cf. `tap_capture_apres`) ; il est conserve tel quel pour les
-- appelants historiques (test/test_ui_modal.moon).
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

-- Marques des victimes d'une phase de capture : CERNEES quand elles sont
-- seulement possibles, encadrees quand elles sont RETENUES. `choisies` est une
-- table cle de case -> option (ou simplement -> vrai pour une liste de
-- victimes deja acquises). `vers_ecran` vient de `def.dessiner` (rotation).
-- `rayon` (facultatif) est celui du cercle des victimes seulement POSSIBLES :
-- la phase de capture AVANT le fixe a `floor(u/3)`, distinct du `floor(u/4)`
-- des destinations capturantes et de la capture APRES, pour que deux marques
-- puissent viser la MEME case pendant cette phase (une victime avant peut
-- aussi etre une destination capturante) sans devenir indiscernables.
dessiner_victimes = (bb, u, vers_ecran, options, choisies, rayon) ->
  vus = {}
  for v in *(options or {})
    cle = cle_victime v
    continue if vus[cle]
    vus[cle] = true
    vx, vy = vers_ecran v.pos[1], v.pos[2]
    bx = (vx - 1) * u
    by = (vy - 1) * u
    if (choisies or {})[cle]
      bb\paintRect bx, by, u, 3, Blitbuffer.COLOR_GRAY_A
      bb\paintRect bx, by, 3, u, Blitbuffer.COLOR_GRAY_A
      bb\paintRect bx + u - 3, by, 3, u, Blitbuffer.COLOR_GRAY_A
      bb\paintRect bx, by + u - 3, u, 3, Blitbuffer.COLOR_GRAY_A
    else
      bb\paintCircle floor(bx + u / 2), floor(by + u / 2), rayon or floor(u / 4), Blitbuffer.COLOR_BLACK, 2
  true

-- Instantane complet (export moteur + origine des pyramides + compteur de
-- coups + journal), pour l'annulation ET le fichier de partie. L'origine y
-- voyage : annuler/rejouer ne peut pas la perdre. Fonction locale (les champs
-- du `def` ne peuvent pas s'appeler entre eux par un nom nu).
exporter = ->
  o = pyramides_origine!
  S.jeu\exporter! .. "\norigine1=#{encoder_etages o[BLANC]}" ..
                   "\norigine2=#{encoder_etages o[NOIR]}" ..
                   "\ncoups=#{S.coups_joues or 0}" ..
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
  -- Bande libre = colonne etroite a droite du plateau 8x16 (portrait). Les
  -- tailles d'icones sont celles de la BASE (min 40 dp, max 64 dp) : la
  -- rithmomachie ne les rabaisse plus (commit 9b5a2be : min 32 / max 44, qui
  -- donnait des boutons trop petits). C'est la place REELLE du texte d'etat,
  -- declaree ci-dessous, qui arbitre la disposition.
  --
  -- texte_lignes = 8 : lignes que `texte_statut` peut afficher SIMULTANEMENT
  -- dans le pire cas d'une partie en cours, dans l'ordre de bg_plateau.statut :
  --   1 « Trait aux Blancs. » / « … la machine réfléchit… » (victoires_ui)
  --   2 « Réserve : 0 blanc(s), 0 noir(s). »
  --   3 une ligne par condition de victoire ACTIVE (V.decrire) : 1 avec le
  --     defaut (De bonis), jusqu'a 10 si l'utilisateur les active toutes
  --   4 « Vérifications activées / désactivées »
  --   5 la ligne d'analyse du dernier coup (options d'entrainement)
  --   6 « Dernier coup : … »
  --   7 « La machine réfléchit… »
  --   8 le message d'aide transitoire (S.message)
  -- Soit 8 lignes SANS les 9 conditions de victoire supplementaires : les
  -- reserver demanderait plus du quart de l'ecran (8 x 26 dp ≈ 208 px pour
  -- 800 px de haut) et 17 lignes en demanderaient plus de la moitie sur un
  -- plateau 8x16 ; au-dela de 8 lignes le texte est enroule puis coupe, comme
  -- avant.
  texte_lignes: 8
  -- texte_min_car = 40 : longueur des plus longues lignes USUELLES (celles qui
  -- sont la en permanence, hors conditions de victoire multiples) :
  --   « Trait aux Blancs — la machine réfléchit… »          40 caracteres
  --   « bon coup (−0,03) — meilleur : d1xe5>e5f5 »           40
  --   « Dernier coup : blancs d1xe5,f7>e5h1xf5 »             38
  --   « Réserve : 0 blanc(s), 0 noir(s). »                   32
  -- « De bonis : somme des captures (Seuil 100) » en fait 41 (un caractere de
  -- plus : il passe a la ligne) et les messages d'aide transitoires montent a
  -- 65 (enroules, comme avant).
  texte_min_car: 40
  machine_possible: true

  -- Apercu de marge (bg_plateau) : les etages des deux pyramides, avec le
  -- total restant (voir « Apercu de marge » plus haut).
  apercu: {
    hauteur: (largeur) -> geometrie_apercu(largeur).hauteur
    dessiner: (bb, rect) -> dessiner_apercu bb, rect
  }

  -- Plateau non retourne : les Noirs en bas, donc les BLANCS en haut (pieces
  -- tournees vers eux a leur tour, ctx.pieces_tournees).
  joueur_haut: BLANC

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
    -- Partie neuve : l'origine des pyramides est la disposition courante du
    -- CSV, copiee dans l'etat (elle ne suivra pas une correction posterieure).
    S.origine_pyramides = copier_origine!
    S.sauvegarde_finie = false
    -- Nouvelle partie : verifications ACTIVES (defaut des echecs).
    regler_sans_verification false
    S.cfg_partie = nil
    vider_selection!
    BG.Reglages.sauver "rithmomachia", {victoires: v}
    trace "nouvelle partie"
    true

  -- Lecture de la sauvegarde : conditions memorisees, puis partie sauvegardee
  -- (ancien format export moteur + cfg= + coups= + finie=).
  charger_sauvegarde: ->
    -- Relue au demarrage : une partie REPRISE retrouve l'etat de la bascule.
    -- (Une partie neuve repasse juste apres par `nouvelle_partie_humaine`, qui
    -- remet les verifications actives.)
    sans_verification = lire_reglage_sans_verification!
    S.jeu.sans_verification = sans_verification if S.jeu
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
      S.jeu.sans_verification = sans_verification
      S.victoires = j.victoires or S.victoires
      S.vsel = V.selection_depuis_config S.victoires
      S.nul_apres = j.nul_apres or 100
      -- Le journal est l'etat : il fait foi. `coups=` n'est ecrit que pour
      -- l'information (aucune estimation depuis la position n'est faite).
      S.journal = lire_journal txt
      S.coups_joues = #S.journal > 0 and #S.journal or (tonumber(txt\match "coups=(%d+)") or 0)
      -- L'origine voyage dans le .sav ; un ancien .sav sans ces lignes est
      -- déduit des étages restants (attribution inverse préservée).
      S.origine_pyramides = connaitre_origine txt, j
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

  -- Config propre a une partie archiviee (bg_plateau.partie_courante) : sans
  -- elle, une partie ancienne rejouee depuis une archive perdrait son
  -- attribution de pyramides et l'apercu montrerait la disposition courante.
  config_archive: ->
    o = pyramides_origine!
    {origine1: encoder_etages(o[BLANC]), origine2: encoder_etages(o[NOIR])}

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
      S.jeu.sans_verification = sans_verification
      S.victoires = j.victoires or S.victoires
      S.nul_apres = j.nul_apres or S.nul_apres
      S.journal = lire_journal s
      S.coups_joues = #S.journal > 0 and #S.journal or (tonumber(s\match "coups=(%d+)") or 0)
      S.origine_pyramides = connaitre_origine s, j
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
  rejouer: (liste, config) ->
    v = S.victoires or V.defaut!
    S.jeu = Moteur.nouveau {victoires: v, nul_apres: S.nul_apres or 100}
    S.victoires = v
    S.journal = {}
    S.coups_joues = 0
    S.sauvegarde_finie = false
    -- Une partie ARCHIVEE porte son origine dans sa config : elle est
    -- restauree au rejeu. Sans config explicite, l'origine de la partie en
    -- cours est preservee (le rejeu sert aussi a l'analyse en arriere-plan).
    o = lire_origine_config config
    S.origine_pyramides = o if o
    S.jeu.sans_verification = sans_verification
    vider_selection!
    for codage in *(liste or {})
      -- Voie rapide : le decodeur du moteur reconstruit le coup directement,
      -- y compris les captures AVANT et les coups libres (sans_verification)
      -- que `coups_complets!` ne contient pas. `coup_legal` arbitre la
      -- validite dans la position courante.
      decode = Moteur.decodage_coup codage
      trouve = decode if decode and S.jeu\coup_legal decode
      -- Repli (compatibilite avec les anciens journaux) : on cherche alors
      -- parmi TOUS les coups complets du moteur.
      unless trouve
        for cand in *S.jeu\coups_complets!
          if (codage_coup cand) == codage
            trouve = cand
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
    Notation.ligne_dernier_coup "#{camp} #{S.journal[n]}"

  -- Dessin du plateau et des pieces (tampon de la taille exacte du plateau).
  -- Quand le plateau est retourne (ctx.orientation), cases, pieces, selection
  -- et points d'aide passent par Notation.pivoter ; le damier garde sa
  -- parite MOTEUR (calculee avant la rotation) et le TEXTE des pieces reste a
  -- sa place (seule la case bouge, jamais le glyphe).
  dessiner: (bb, u, ctx) ->
    S.font or= Font\getFace "scfont", ui_common.taille_px_vers_police(max(8, floor(u * 0.28)))
    if S.sprite_u != u
      S.sprites = {}
      S.sprites_tournes = {}
      S.sprite_u = u
    tourne = ctx and ctx.pieces_tournees and true or false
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
    ca = S.capture_apres
    cv = S.capture_avant
    -- Piece MONTREE hors de sa case moteur (dessin seulement : le moteur ne
    -- deplace rien avant la validation) : sur l'ARRIVEE pendant la phase de
    -- capture APRES, sur le RELAIS pendant la phase de capture AVANT.
    montree = nil
    if ca
      montree = {origine: ca.depart, vers: ca.arrivee}
    elseif cv and cv.relais
      montree = {origine: cv.depart, vers: cv.relais}
    fantome = montree and S.jeu\piece montree.origine[1], montree.origine[2] or nil
    for y = 1, ROWS
      for x = 1, COLS
        p = S.jeu\piece x, y
        if p and not (fantome and p == fantome)
          -- Meme parite que le damier ci-dessus (coordonnees MOTEUR) : le
          -- fond du tampon est la couleur de la case, pas un carre noir/blanc.
          px, py = vers_ecran x, y
          dessiner_piece bb, p, u, (x + y) % 2 == 0, floor((px - 1) * u + u / 2), floor((py - 1) * u + u / 2), tourne
    if fantome
      px, py = vers_ecran montree.vers[1], montree.vers[2]
      dessiner_piece bb, fantome, u, (montree.vers[1] + montree.vers[2]) % 2 == 0, floor((px - 1) * u + u / 2), floor((py - 1) * u + u / 2), tourne
    -- Victimes POSSIBLES cernees, victimes RETENUES encadrees.
    if cv
      -- Victimes avant seulement POSSIBLES : cercle plus large que celui des
      -- destinations capturantes (`floor u/3` contre `floor u/4`), pour rester
      -- distinguables quand les deux visent la meme case.
      dessiner_victimes bb, u, vers_ecran, cv.options, cv.choisies, floor(u / 3)
    if ca
      dessiner_victimes bb, u, vers_ecran, ca.options, ca.choisies
      -- Victimes AVANT deja acquises : montrees comme retenues pendant la
      -- phase de capture APRES.
      retenues = {}
      retenues[cle_victime v] = true for v in *(ca.victimes_avant or {})
      dessiner_victimes bb, u, vers_ecran, ca.victimes_avant or {}, retenues
    true

  -- Texte d'etat : etat de la partie, puis la ligne de la bascule « Sans
  -- verification » (libelles identiques a ceux des echecs, etat REEL).
  texte_statut: ->
    txt = V.texte_etat S.jeu, victoires: S.victoires, message: S.message
    lignes = [l for l in txt\gmatch "[^\n]+"]
    if sans_verification
      lignes[#lignes + 1] = "Vérifications désactivées"
    else
      lignes[#lignes + 1] = "Vérifications activées"
    lignes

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
  -- Phases : reintroduction (reserve), capture APRES un mouvement, capture
  -- AVANT le mouvement (§3.1), puis selection / destination. Aucune capture
  -- n'est automatique et aucune liste de coups n'est proposee.
  tap: (x, y) ->
    trace "tap", x, y
    return false if S.jeu\vainqueur! != nil
    if S.reserve_selection
      return tenter_retour x, y
    if S.capture_apres
      return tap_capture_apres x, y
    if S.capture_avant
      return tap_capture_avant x, y
    if S.selection
      if S.selection[1] == x and S.selection[2] == y
        vider_selection!
        return false
      if trouver_destination S.dests, x, y
        return tenter_destination S.selection, {x, y}
      selectionner x, y
      return false
    selectionner x, y
    false

  -- Extras de la barre d'icones (icones stock uniquement). La liste est une
  -- FONCTION de l'instance : le bouton « Sans verification » a bascule, son
  -- icone depend donc de l'etat courant et bg_plateau la re-evalue a chaque
  -- `rafraichir_barre!` (meme mecanisme que board_games_chess.moon).
  boutons_extra: (p) -> {
    {icone: "plus", nom: "Réintroduire une pièce capturée", rappel: -> mode_reintroduction!}
    {icone: "info", nom: "Conditions de victoire", rappel: -> afficher_conditions!}
    {
      -- icone = etat : « check » = verifications ACTIVES (defaut), «
      -- dogear.abandoned » (coin de page + barres de pause) = DESACTIVEES.
      icone: sans_verification and "dogear.abandoned" or "check"
      nom: "Sans vérification"
      actif: true
      rappel: -> regler_sans_verification not sans_verification, p
    }
  }
  extra_actif: (nom) ->
    -- La bascule est toujours actionnable (elle ne depend pas de la position).
    return true if nom == "Sans vérification"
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
  :ouvrir_choix_pyramide
  :mode_reintroduction
  :show_rules
  :construire_sprite
  -- Apercu de marge : logique pure et geometrie (testables sans tampon).
  :etages_pyramides
  :geometrie_apercu
  :pyramides_origine
  :codage_coup
  :case_nom
  :selectionner
  :tenter_destination
  :entrer_capture_apres
  :tap_capture_apres
  :coup_capture_apres
  -- Phase « capture AVANT le mouvement » (§3.1).
  :tap_capture_avant
  :tenter_destination_avant
  :cocher_victime_avant
  :choisir_relais
  :valider_avant
  :victimes_retenues
  :valider_et_jouer
  :cle_victime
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

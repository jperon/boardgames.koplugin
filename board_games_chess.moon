-- board_games_chess.moon
-- Echecs, adopte de la base factorisee bg_plateau.
--
-- Ce module ne contient plus QUE ce qui est propre aux echecs : regles
-- d'affichage (echiquier + coordonnees + pieces), interaction (selection,
-- deplacement, dialogue de promotion), export/import des instantanes (pour
-- l'annulation), position pour le moteur UCI et texte d'etat (message +
-- chronometres). Tout le cycle de vie commun (ouverture, disposition, barre
-- d'icones, tour de machine, annulation, reglages, sauvegarde/reprise,
-- fermeture) est fourni par `bg_plateau.BasePlateau.etendre def`.
--
-- Sauvegardes : chess.sav (partie + journal des coups UCI, ligne « coups= »
-- sous le trait ; aucun ancien format n'est lu), chess_machine.sav (config
-- adversaire/couleur/niveau, format dump) ; les chronometres restent dans
-- chess_chrono1.sav / chess_chrono2.sav.
--
-- CHESS 960 (lot D1) : l'option de widget `chess960: true` (`Plateau\new
-- chess960: true`) ouvre une partie en position 960 TIREE AU HASARD, avec ses
-- PROPRES fichiers — chess960.sav, chess960_machine.sav et
-- chess_chrono960_1.sav / chess_chrono960_2.sav — pour ne jamais ecraser une
-- partie classique en cours. Sans l'option, tout le comportement classique
-- est strictement inchange.

Blitbuffer = require"ffi/blitbuffer"
DataStorage = require"datastorage"
Font = require"ui/font"
RenderText = require("ui/rendertext")
UIManager = require"ui/uimanager"
dump = require"dump"
time = require"ui/time"
import realpath from require"ffi/util"
import open from io
import floor, max, min from math
import format from string
import concat, remove from table
import unicode from require"bg_utf8"
Notation = require "bg_notation"
jeu = require"bg_echecs"
AdversaireUci = require"adversaire_uci"
CoupsUci = require"coups_uci"
Uci = require"bg_uci"
BasePlateau = require("bg_plateau").BasePlateau
Pgn = require"bg_pgn"
Fen = require"bg_fen"
Rot = require"bg_rotation"
{:Historique} = require"bg_nulles_historique"
ui_common = require"ui_common"
bg_ouverture = require"bg_ouverture"

blancs, noirs = 1, 2
gray = Blitbuffer.COLOR_GRAY_B
lightgray = Blitbuffer.COLOR_GRAY_D
white = Blitbuffer.COLOR_WHITE

-- Difficulté aux échecs : le NIVEAU ELO du moteur, pas une échelle 1..10
-- (cf. bg_ouverture.echelle_elo, traduit en UCI_Elo par bg_uci).
echelle = bg_ouverture.Ouverture.echelle_elo

-- ==========================================================================
-- Geometrie pure de l'echiquier : UN SEUL repere, partage par le dessin des
-- cases, des pieces, des etiquettes et la conversion tap -> case.
--   * (cx, cy) = case d'ECRAN (1..8, ligne 1 en haut) ;
--   * le tampon fait 8u x 8u ; marge_x / marge_y decalent le repere (reserves
--     aux etiquettes dans une marge) ;
--   * l'orientation (plateau retourne) n'altere PAS l'emplacement du
--     rectangle : c'est ecran_vers_jeu qui decide quelle piece est affichee
--     dans quel rectangle (un seul repere evite le decalage pieces/cases).
-- ==========================================================================

-- Rectangle (px, dans le tampon) de la case d'ecran (cx, cy).
rect_case = (cx, cy, u, marge_x, marge_y, orientation) ->
  {
    x: marge_x + (cx - 1) * u
    y: marge_y + (cy - 1) * u
    w: u
    h: u
  }

-- Point (px, tampon) -> case d'ecran (cx, cy). Inverse de rect_case.
case_depuis_point = (x, y, u, marge_x, marge_y, orientation) ->
  cx = min 8, max 1, (floor((x - marge_x) / u) + 1)
  cy = min 8, max 1, (floor((y - marge_y) / u) + 1)
  cx, cy

-- Cote (px) d'une etiquette de coordonnee. Assez petite pour que le carre,
-- colle a un coin de la case, reste HORS du disque central de la piece
-- (rayon 0,42 u) : la distance du centre de la case au coin du carre vaut
-- (u/2 - cote) * sqrt(2), qui reste > 0,42 u pour cote <= 0,18 u.
cote_etiquette = (u) ->
  max 4, floor(u * .18)

-- Rectangle (px, tampon) d'une etiquette posee dans la case d'ecran (cx, cy).
-- coin : "haut_gauche" (etiquettes de rangee, "1".."8") ou "bas_droite"
-- (etiquettes de colonne, "a".."h"). Le carre est dans la case et ne recouvre
-- jamais le centre (donc jamais le glyphe de la piece).
rect_etiquette = (cx, cy, u, marge_x, marge_y, orientation, coin) ->
  r = rect_case cx, cy, u, marge_x, marge_y, orientation
  c = cote_etiquette u
  if coin == "bas_droite"
    {x: r.x + r.w - c, y: r.y + r.h - c, w: c, h: c}
  else
    {x: r.x, y: r.y, w: c, h: c}

-- Origine du trace d'un glyphe de piece dont le glyphe a (l, t, w, h) — l et t
-- = portees depuis la base/la ligne de base, w/h = boite du glyphe — pour que
-- son CENTRE coïncide avec le centre de la case (tol. construction 0 px).
-- Renvoie (x, baseline) a passer a renderUtf8Text.
piece_origine = (rect, l, t, w, h) ->
  x = rect.x + (rect.w - w) / 2 - l
  baseline = rect.y + rect.h / 2 + t - h / 2
  x, baseline

-- Trace de journal : fabrique commune (ui_common.traceur), prefixe fixe.
-- Le logger reste facultatif (pcall) : en test pur la trace est silencieuse.
trace = ui_common.traceur "chess"

-- Second fichier : config de la partie contre la machine (adversaire, couleur
-- de l'humain, niveau). Format dump inchange (chess_machine.sav).
CHEMIN_CONFIG = "#{DataStorage\getDataDir!}/chess_machine.sav"

-- ==========================================================================
-- Chess 960 (lot D1) : option de widget, numero de position, fichiers SEPARES
-- ==========================================================================
-- Noms des fichiers du mode 960 : une partie 960 ne doit JAMAIS ecraser la
-- partie classique en cours, donc rien n'est partage avec chess.sav /
-- chess_machine.sav / chess_chronoN.sav. Les REGLAGES communs (niveau,
-- couleur, aide, analyse), eux, restent ceux de la cle "chess" (`def.nom` ne
-- change pas) : passer d'un mode a l'autre ne perd aucune preference.
NOM_PARTIE_960 = "chess960.sav"
NOM_CONFIG_960 = "chess960_machine.sav"
PREFIXE_CHRONO_960 = "960_"

-- Mode du plateau COURANT (option de widget), et numero de la position 960
-- jouee (0..959, nil en classique). Les fonctions du `def` sont appelees en
-- FONCTION SIMPLE (sans self) : elles lisent ces variables de module. La
-- verite du JEU reste `jeu.chess960` / `jeu.chaine_960` (bg_echecs).
chess960_actif = false
numero_960 = nil
numero_impose = nil

-- Chemin d'un fichier du repertoire de donnees (meme base que CHEMIN_CONFIG).
chemin_fichier = (nom) -> "#{DataStorage\getDataDir!}/#{nom}"

-- Fichier de config de la machine : propre au mode 960 (le mode classique
-- garde exactement chess_machine.sav).
chemin_config = (mode_960=chess960_actif) ->
  if mode_960 then chemin_fichier NOM_CONFIG_960 else CHEMIN_CONFIG

-- Disposition de depart associee a un numero (0..959), et table INVERSE
-- construite une seule fois (les 960 chaines sont pures et deterministes) :
-- c'est ce qui permet de memoriser le NUMERO d'une position tiree au hasard,
-- `tirer_position_960` ne rendant que la chaine.
numeros_960 = nil
numero_de_chaine = (chaine) ->
  return nil unless chaine
  unless numeros_960
    numeros_960 = {}
    for n = 0, 959
      numeros_960[jeu\generer_position_960 n] = n
  numeros_960[chaine]

-- Nouvelle position 960 TIREE AU HASARD : la chaine vient de
-- `bg_echecs.tirer_position_960`, le numero de la table inverse. La partie est
-- remise a neuf (trait aux Blancs, journaux vides, droits de roque armes).
tirer_960 = ->
  chaine = jeu\tirer_position_960!
  numero_960 = numero_de_chaine chaine
  jeu\commencer chaine
  numero_960, chaine

-- ==========================================================================
-- Chronometres (propres aux echecs) : deux compteurs, sauvegardes dans
-- chess_chrono1.sav / chess_chrono2.sav, affiches dans le texte d'etat.
-- ==========================================================================
sum = =>
  res = @[1]
  res += v for v in *@[2,]
  res

Chrono = with {}
  .init = (@en_pause) =>
    @reset! if not @[0]
    @

  .reset = (@en_pause) =>
    while remove @ do ->
    @[0] = time.now!
    @t = @[0]
    @_pauses = @en_pause and {{@[0]}} or {}
    @save!

  .pause = =>
    @en_pause = not @en_pause
    pause = @_pauses[#@_pauses]
    @t = time.now!
    if not pause or #pause == 2
      @_pauses[#@_pauses+1] = {@t}
    else
      pause[2] = @t
    @save!

  .pauses = (t) => sum([p[2] - p[1] for p in *@_pauses when p[2] and p[1] < t]) or 0

  .delta = (t=@t) =>
    delta, pauses = t - @[0], @pauses t
    delta - pauses or 0

  .temps = =>
    if not @en_pause
      @t = time.now!
    sec = time.split_s_us @delta!
    @save!
    format "%.2d:%.2d", sec / 60, sec % 60

  .save = =>
    with open "#{realpath DataStorage\getDataDir!}/chess_chrono#{@name}.sav", "w"
      \write dump {k, v for k, v in pairs @ when type(v) ~= "function"}
      \close!

  -- Instantane compact pour l'annulation : debut|dernier|en_pause|pauses.
  .etat = =>
    pauses = [ (p[2] and "#{p[1]}-#{p[2]}" or "#{p[1]}-") for p in *@_pauses ]
    concat {"#{@[0] or 0}", "#{@t or 0}", @en_pause and "1" or "0", concat pauses, ","}, "|"

  .restaurer = (s) =>
    base, t, pause, pauses = s\match "([^|]*)|([^|]*)|([^|]*)|(.*)"
    @[0] = tonumber base
    @t = tonumber t
    @en_pause = pause == "1"
    @_pauses = {}
    if pauses and pauses != ""
      for p in pauses\gmatch "([^,]+)"
        a, b = p\match "([^-]*)-(.*)"
        @_pauses[#@_pauses+1] = { tonumber(a), (b != "" and tonumber(b)) or nil }
    true

Chrono.__index = Chrono
setmetatable Chrono, __call: (name, o) =>
  if not o
    if f = open"#{realpath DataStorage\getDataDir!}/chess_chrono#{name}.sav"
      ctn = "return #{f\read'*a'}"
      f\close!
      chargeur = load ctn
      o = chargeur and chargeur!
  o or= {}
  o.name = name
  setmetatable o, @
  o\init!
  o

-- ==========================================================================
-- Etat propre au jeu, au niveau du module (le `def` est appele en fonction
-- simple, sans self : ces valeurs partagees portent ce qui n'est pas dans le
-- moteur bg_echecs).
-- ==========================================================================
plateau_ref = nil          -- instance courante (flux asynchrones : promotion)
coups_uci = {}             -- coups UCI envoyes au moteur
promotion_en_attente = nil -- {depart, arrivee} pour la notation UCI d'une promotion
retourne = false           -- plateau tourne (humain joue les noirs)
sans_verification = false
binaire_absent = false
machine_bloquee = false    -- moteur muet / coup refuse : ne pas le relancer en boucle
chrono = nil
chrono_texte = {"--:--", "--:--"}
tick = nil
dialogue_promotion = nil

maj_chrono_texte = ->
  if chrono
    chrono_texte[1] = chrono[1]\temps!
    chrono_texte[2] = chrono[2]\temps!

init_chrono = (reset, joueur) ->
  -- Chronometres du mode 960 dans leurs propres fichiers (chess_chrono960_N.sav) :
  -- une partie 960 ne doit pas heriter du temps de la partie classique.
  prefixe = chess960_actif and PREFIXE_CHRONO_960 or ""
  chrono = {Chrono("#{prefixe}1"), Chrono("#{prefixe}2")}
  c\init(i == joueur) for i, c in ipairs chrono
  if reset
    c\reset(i == joueur) for i, c in ipairs chrono
  maj_chrono_texte!
  true

basculer_chronos = ->
  if chrono
    c\pause! for c in *chrono

-- ==========================================================================
-- Fin de partie (echec, echec et mat, pat).
--
-- `verifier_coup` du moteur ne teste QUE la pseudo-legalite d'un coup : il ne
-- dit pas si le coup laisse son propre roi en echec (c'est `deplacer` qui le
-- fait, en modifiant l'etat). Une boucle sur `verifier_coup` seule croit donc
-- qu'un camp maté a encore des coups : d'où la SIMULATION de chaque coup
-- candidat (`coup_legal`), qui remet rigoureusement la position en place.
--
-- Le résultat complet est MEMOÏSÉ sur la position (empreinte du plateau, trait
-- et longueur du journal) : la base contrôle la fin de partie à chaque
-- redessin (toutes les 10 s, via `_archiver_si_finie`), et un redessin ne
-- doit rien recalculer. Tout ce qui change la position change la clef :
-- nouvelle partie, annulation (l'instantané ramène un journal plus court),
-- rejeu d'une archive, reprise d'une sauvegarde.
-- ==========================================================================

-- Empreinte de la position courante : clef de memoiïsation. Le plateau à lui
-- seul suffit à distinguer deux parties différentes jouées le même nombre de
-- coups (le trait et le journal complètent pour les états internes).
empreinte = ->
  return "" unless jeu.plateau
  cellules = {}
  for ligne in *jeu.plateau
    for c in *ligne
      cellules[#cellules + 1] = c and "#{c._let}#{c.couleur}" or "."
  "#{concat cellules, ''}|#{jeu.joueur}|#{#coups_uci}|#{#(jeu.historique or {})}"

analyse_memo = {cle: nil, coups: nil, echec: nil}

-- Coup candidat REELLEMENT légal ? On simule le déplacement (comme le fait
-- `deplacer`, mais sans historique, sans message et sans bascule de trait),
-- on interroge `case_menacee` sur le propre roi, puis on remet tout en place.
-- La position est STRICTEMENT inchangée au retour.
coup_legal = (piece, arrivee) ->
  depart = piece.position
  -- `px`/`py` sont déclarés ICI, au niveau de la fonction : une
  -- décomposition écrite dans un `if` plus bas créerait des locales limitées à
  -- CE bloc, et `px`/`py` vaudraient nil au moment de la remise en état
  -- (« attempt to index a nil value »).
  px, py = nil, nil
  -- Pièce SANS position exploitable (plateau minimal, ou partiellement
  -- construit) : on ne peut pas simuler le coup, on s'en tient donc au verdict
  -- de `verifier_coup` plutôt que de déclarer la position finie à tort.
  unless depart and depart[1] and depart[2]
    return (jeu\verifier_coup arrivee, piece, true, false, jeu.sans_verification) and true or false
  return false unless jeu.plateau and jeu.roi
  roi = jeu.roi[jeu.joueur]
  return false unless roi
  {ax, ay} = arrivee
  {dx, dy} = depart
  return false if ax == dx and ay == dy
  valide, prise, roque = jeu\verifier_coup arrivee, piece, true, false, jeu.sans_verification
  return false unless valide
  return false unless jeu.plateau[dy] and jeu.plateau[dy][dx] == piece
  return false unless jeu.plateau[ay] and jeu.plateau[ay][ax] ~= nil
  capturee = jeu.plateau[ay][ax]
  -- Prise en passant : la pièce capturée n'est PAS sur la case d'arrivée.
  -- `verifier_coup` désigne la cible en passant dès que l'écart de RANGÉE vaut
  -- 1, SANS vérifier la COLONNE : un pion blanc en d5 « prend en passant » un
  -- pion noir en a5 en jouant simplement d5-c6 (position réelle du plantage
  -- signalé depuis la liseuse). On reverifie donc la géométrie nous-mêmes : la
  -- pièce capturée est sur la MÊME COLONNE que la case d'arrivée et la MÊME
  -- RANGÉE que la case de départ. Sinon, la prise signalée n'est pas une prise
  -- en passant et le coup est simulé comme un déplacement simple.
  pep = nil
  cible = jeu.prise_en_passant
  if (prise and prise ~= capturee and cible and cible == prise and cible ~= piece and
      cible.position and cible.position[1] == ax and cible.position[2] == dy)
    pep = cible
    {px, py} = pep.position
  vulnerable = piece.vulnerable_en_passant
  tour_depart = roque and roque.position
  piece\deplacer arrivee
  if tour_depart
    roque\deplacer {(ax + dx) / 2, ay}
  jeu.plateau[py][px] = false if pep
  menace = jeu\case_menacee roi.position
  -- Remise en état exacte (inverse du déplacement simulé).
  jeu.plateau[py][px] = pep if pep
  if tour_depart
    jeu.plateau[ay][(ax + dx) / 2] = false
    jeu.plateau[tour_depart[2]][tour_depart[1]] = roque
    roque.position = tour_depart
  jeu.plateau[ay][ax] = capturee or false
  jeu.plateau[dy][dx] = piece
  piece.position = depart
  piece.vulnerable_en_passant = vulnerable
  not menace

-- Le joueur donné a-t-il au moins un coup réellement légal ? Même boucle que
-- l'ancien `est_finie` : toutes les pièces du camp, toutes les cases du
-- plateau. Factorisée ici pour ne pas la dupliquer (l'annonce de fin de
-- partie et `def.est_finie` s'en servent toutes les deux).
a_un_coup_legal = (joueur) ->
  return false unless jeu.plateau
  for ligne in *jeu.plateau
    for p in *ligne
      if p and p.couleur == joueur
        for x = 1, #jeu.plateau[1]
          for y = 1, #jeu.plateau
            return true if coup_legal p, {x, y}
  false

-- Analyse complète de la position du joueur au trait, MEMOÏSÉE : rend
-- (coups, echec) — a-t-il au moins un coup légal, son roi est-il en échec.
analyser = ->
  return false, false unless jeu.plateau and jeu.roi and jeu.roi[jeu.joueur]
  cle = empreinte!
  if analyse_memo.cle == cle
    return analyse_memo.coups, analyse_memo.echec
  joueur = jeu.joueur
  coups = a_un_coup_legal joueur
  echec = jeu\case_menacee(jeu.roi[joueur].position) and true or false
  analyse_memo.cle = cle
  analyse_memo.coups = coups
  analyse_memo.echec = echec
  coups, echec

-- Nulles automatiques (matériel insuffisant, triple répétition, règle des 50
-- coups) : verdict calculé à partir du seul journal UCI par un rejeu
-- incrémental sur un moteur de travail (bg_nulles_historique). Priorité :
-- mat > pat > matériel insuffisant > triple répétition > 50 coups.
nulles_historique = nil
verdict_nulle = ->
  nulles_historique or= Historique.nouveau!
  Historique.verdict nulles_historique, coups_uci

-- État de fin de partie du joueur au trait :
--   "echec"  roi en échec mais au moins un coup légal (la partie continue) ;
--   "mat"    échec sans aucun coup légal : l'AUTRE camp gagne ;
--   "pat"    pas d'échec et aucun coup légal : partie nulle ;
--   "nulle_materiel" / "nulle_triple" / "nulle_cinquante" : nulle automatique ;
--   nil      partie en cours.
-- Ne répond RIEN (nil) quand les vérifications sont désactivées : les règles
-- ne s'appliquent plus, aucun résultat ne peut être annoncé.
fin_de_partie = ->
  return nil unless jeu.plateau and jeu.roi and jeu.roi[jeu.joueur]
  return nil if jeu.sans_verification
  coups, echec = analyser!
  if coups
    nulle = verdict_nulle!
    if nulle
      "nulle_#{nulle}"
    else
      echec and "echec" or nil
  else
    echec and "mat" or "pat"

-- Détection de fin de partie PROTÉGÉE. Un simple affichage de statut, une
-- demande de tour de machine ou un arrêt de chronomètres ne doivent JAMAIS
-- planter le jeu : si le calcul lève une erreur inattendue (état incomplet,
-- règle qui casse), on la journalise et on retombe sur « la partie n'est pas
-- finie ». Une annonce de fin de partie ne naît jamais d'un plantage.

-- État de fin de partie, ou nil (partie en cours) si la détection échoue.
fin_de_partie_protegee = ->
  ok, etat = pcall fin_de_partie
  return etat if ok
  trace "détection de fin de partie en erreur", etat
  nil

-- La partie est-elle nulle par une règle automatique (matériel, répétition, 50
-- coups) ?
nulle_automatique = ->
  (fin_de_partie_protegee! or "")\sub(1, 6) == "nulle_"

-- Le camp a-t-il au moins un coup légal ? En cas d'erreur on répond OUI : le
-- camp au trait peut jouer, donc la partie n'est pas finie.
a_un_coup_legal_protege = (joueur) ->
  ok, res = pcall a_un_coup_legal, joueur
  return res if ok
  trace "calcul des coups légaux en erreur", res
  true

-- Partie terminée (mat ou pat) : le joueur au trait n'a plus aucun coup
-- légal, il n'a donc plus de temps à consommer. En cas d'erreur du calcul, la
-- partie est réputée EN COURS (faux) : les chronomètres ne sont pas figés.
partie_terminee = ->
  return false unless jeu.plateau and jeu.roi and jeu.roi[jeu.joueur]
  ok, coups = pcall analyser
  unless ok
    trace "analyse de fin de partie en erreur", coups
    return false
  return true unless coups
  not jeu.sans_verification and verdict_nulle! != nil

-- Fin de partie : les chronomètres s'arrêtent. On met en pause les compteurs
-- qui tournent encore SANS relancer les autres (pendant la partie, `basculer_chronos`
-- garde exactement un compteur en marche) ; l'annulation, elle, restaure
-- l'état exact depuis l'instantané.
figer_chronos = ->
  if chrono and partie_terminee!
    for c in *chrono
      c\pause! unless c.en_pause
    maj_chrono_texte!
  true

-- ==========================================================================
-- Sauvegarde / reprise d'une partie Chess 960
-- ==========================================================================
-- Le format de chess.sav ne connait pas le 960 (`bg_echecs.charger` desarme
-- expres le drapeau) : une partie 960 a donc son PROPRE fichier, a son propre
-- format. Trois lignes de tete, puis le plateau (informatif, il se lit a
-- l'oeil comme un chess.sav) :
--   v960 <numero> <chaine>      numero 0..959 (-1 si inconnu), chaine de depart
--   <joueur au trait>
--   coups=<journal UCI>
--   <plateau, 8 lignes>
-- La reprise ne relit PAS le plateau : elle remet la position de depart de la
-- chaine, puis rejoue le journal UCI. Les droits de roque 960 (mémorisés par
-- colonne d'origine de la tour) se reconstruisent ainsi exactement, ce qu'un
-- plateau relu tel quel ne permettrait pas.

-- Ecriture de chess960.sav. Faux (aucun fichier touche) si la partie courante
-- n'est pas une partie 960.
sauver_960 = ->
  return false unless jeu.chess960 and jeu.chaine_960
  f = open chemin_fichier(NOM_PARTIE_960), "w"
  return false unless f
  f\write "v960 #{numero_960 or -1} #{jeu.chaine_960}\n"
  f\write "#{jeu.joueur or blancs}\n"
  f\write "coups=#{concat coups_uci, ' '}\n"
  f\write jeu\afficher!
  f\close!
  true

-- Reprise de chess960.sav : position de depart de la chaine, puis journal.
-- Faux (sans rien toucher d'autre) si le fichier manque ou si un coup est
-- refuse ; l'appelant demarre alors une NOUVELLE position 960 (jamais une
-- partie classique).
charger_960 = ->
  f = open chemin_fichier(NOM_PARTIE_960)
  return false unless f
  entete = f\read!
  f\read!                                -- joueur au trait : deduit du rejeu
  coups_ligne = f\read!
  f\close!
  numero, chaine = (entete or "")\match "^v960%s+(%-?%d+)%s+(%S+)%s*$"
  return false unless chaine
  return false unless jeu\commencer chaine
  numero = tonumber numero
  numero_960 = (numero and numero >= 0) and numero or numero_de_chaine(jeu.chaine_960)
  coups_texte = (coups_ligne or "")\match "^coups=(.*)$"
  return false unless coups_texte
  coups_uci = {}
  promotion_en_attente = nil
  for c in coups_texte\gmatch "%S+"
    unless CoupsUci.appliquer jeu, c
      trace "reprise 960 : coup refuse", c
      coups_uci = {}
      return false
    coups_uci[#coups_uci+1] = c
  true

-- Nouvelle partie 960 : position imposee (numero_impose, choisi par
-- avant_dialogue, consomme ici) ou, a defaut, tiree au hasard.
nouvelle_960 = ->
  if numero_impose
    n = numero_impose
    numero_impose = nil
    numero_960 = n
    jeu\commencer jeu\generer_position_960 n
  else
    numero_960 = nil
    tirer_960!
  true

-- Decoupe une ligne d'en-tete sur le separateur « | » (tous les champs sont
-- rendus, y compris les vides finaux).
decouper = (s) ->
  res = {}
  i = 1
  while true
    j = s\find "|", i, true
    unless j
      res[#res + 1] = s\sub i
      break
    res[#res + 1] = s\sub i, j - 1
    i = j + 1
  res

-- Colonnes d'origine des tours qui ont encore le droit de roquer, sous la
-- forme « 1,6 » (vide s'il n'y en a aucune). Les droits 960 ne se deduisent
-- pas du plateau : l'instantane d'annulation doit les photographier.
droits_texte = (couleur) ->
  droits = jeu\droits_960 couleur
  cols = [x for x = 1, 8 when droits[x]]
  concat cols, ","

-- Ecriture de chess.sav : le journal UCI du module accompagne la partie.
-- La partie est ecrite dans LE FICHIER DE SON MODE : une partie 960 dans
-- chess960.sav, une partie classique dans chess.sav (comportement historique).
sauver_partie = ->
  if jeu.chess960
    sauver_960!
  else
    jeu.coups_uci = coups_uci
    jeu\sauver!
  true

promouvoir = (classe) ->
  if dialogue_promotion
    UIManager\close dialogue_promotion
    dialogue_promotion = nil
  if jeu.a_promouvoir
    jeu.a_promouvoir\promouvoir classe
    jeu.a_promouvoir = nil
    trace "promotion", classe._let
  if promotion_en_attente
    d, a = promotion_en_attente[1], promotion_en_attente[2]
    coups_uci[#coups_uci+1] = CoupsUci.vers_uci d, a, classe
    promotion_en_attente = nil
  sauver_partie!
  figer_chronos!
  if plateau_ref
    plateau_ref\redessiner! if plateau_ref.redessiner
    plateau_ref\tour! if plateau_ref.tour
  true

ouvrir_promotion = ->
  ButtonDialog = require "ui/widget/buttondialog"
  dialogue_promotion = ButtonDialog\new {
    title: "Promotion"
    modal: true
    buttons: {
      {{text: "♕ Dame", callback: -> promouvoir jeu.Dame}}
      {{text: "♖ Tour", callback: -> promouvoir jeu.Tour}}
      {{text: "♘ Cavalier", callback: -> promouvoir jeu.Cavalier}}
      {{text: "♗ Fou", callback: -> promouvoir jeu.Fou}}
    }
  }
  UIManager\show dialogue_promotion
  true

-- FEN de la position de départ d'une partie Chess960, pour le moteur UCI :
-- « position fen <Shredder-FEN> moves … ». La chaîne de départ est portée par
-- le jeu (`disposer_960` / `Fen.charger`) ; sans elle on renvoie nil (le
-- moteur retomberait sur startpos, qui n'est pas la bonne position).
fen_depart_960 = ->
  return nil unless jeu.chess960 and jeu.chaine_960
  Fen.exporter_depart_960 jeu.chaine_960

-- ==========================================================================
-- `def` fourni a la base.
-- ==========================================================================

-- Coordonnees : chiffres dans le coin superieur GAUCHE de la colonne de
-- gauche, lettres dans le coin inferieur DROIT de la rangee du bas. Petite
-- police dans le coin de la case : jamais au centre, donc jamais sur le glyphe
-- de la piece (voir rect_etiquette, qui garantit le hors-disque central).
dessiner_coordonnees = (bb, u) ->
  face = Font\getFace "scfont", ui_common.taille_px_vers_police(max(6, floor(u * .14)))
  for i = 1, 8
    y = retourne and 9 - i or i
    chiffre = tostring 9 - y
    r = rect_etiquette 1, i, u, 0, 0, retourne, "haut_gauche"
    RenderText\renderUtf8Text bb, r.x + floor(u*.02), r.y + r.h - floor(u*.02), face, chiffre, true
    x = retourne and 9 - i or i
    lettre = string.char 96 + x
    r = rect_etiquette i, 8, u, 0, 0, retourne, "bas_droite"
    RenderText\renderUtf8Text bb, r.x + floor(u*.02), r.y + r.h - floor(u*.02), face, lettre, true
  true

-- Valeurs materielles des pieces (analyse de parties) ; le roi ne vaut rien.
VALEURS = {P: 1, C: 3, F: 3, T: 5, D: 9}

def = {
  nom: "chess"
  titre: "Échecs"
  colonnes: 8
  lignes: 8
  fichier_partie: "chess.sav"
  fichier_config: "chess_machine.sav"

  -- Difficulté : niveau ELO du moteur (1350..2850, pas 50, 1800 par défaut),
  -- pas l'échelle 1..10 des autres jeux.
  echelle_niveau: echelle

  -- La machine (Stockfish) n'est proposee que si le binaire est trouve.
  machine_possible: -> Uci.localiser_binaire! != nil

  -- Reprise de chess.sav : le journal UCI est relu avec la partie (aucun
  -- ancien format n'est lu). En mode 960, c'est chess960.sav qui est relu
  -- (chaine de depart + journal rejoue) ; fichier absent ou illisible = NOUVELLE
  -- position 960, jamais une partie classique.
  charger_sauvegarde: ->
    if chess960_actif
      unless charger_960!
        nouvelle_960!
        trace "reprise 960 : nouvelle position", numero_960
      promotion_en_attente = nil
      return true
    jeu\charger!
    coups_uci = [c for c in *jeu.coups_uci or {}]
    promotion_en_attente = nil
    true

  -- Chess 960 : avant une nouvelle partie, choix de la position — au hasard
  -- (comportement historique) ou d'un NUMERO impose 0..959 (SpinWidget, defaut
  -- = numero de la partie courante, sinon 518, la position classique), pour
  -- rejouer une position interessante. Annuler n'abandonne rien. En mode
  -- classique : demarrage direct, sans dialogue.
  avant_dialogue: (ouvrir) ->
    unless chess960_actif
      ouvrir!
      return true
    ButtonDialog = require "ui/widget/buttondialog"
    dlg = nil
    fermer = -> UIManager\close dlg if dlg
    choisir_numero = ->
      fermer!
      SpinWidget = require "ui/widget/spinwidget"
      UIManager\show SpinWidget\new {
        title_text: "Position 960"
        info_text: "Numéro de la position (0 à 959)"
        value: numero_960 or 518
        value_min: 0
        value_max: 959
        value_step: 1
        value_hold_step: 50
        default_value: 518
        ok_text: "Jouer"
        callback: (spin) ->
          numero_impose = spin.value
          ouvrir!
      }
    dlg = ButtonDialog\new {
      title: "Nouvelle partie 960"
      buttons: {
        {{text: "Position au hasard", callback: ->
          fermer!
          numero_impose = nil
          ouvrir!}}
        {{text: "Position n°…", callback: choisir_numero}}
        {{text: "Annuler", callback: fermer}}
      }
    }
    UIManager\show dlg
    true

  sauver_sauvegarde: -> sauver_partie!

  -- Remise a neuf : le plateau, les coups UCI, les chronometres. La config
  -- (adversaire, couleur) est fournie par la base. Semantique par defaut :
  -- verifications ACTIVES (les coups illegaux sont refuses) ; la bascule
  -- « Sans verification » est remise a sa valeur par defaut (desactivee).
  nouvelle_partie_humaine: (cfg) ->
    if chess960_actif
      -- Chess 960 : la position choisie par avant_dialogue (numero impose), ou
      -- a defaut une position TIREE AU HASARD.
      nouvelle_960!
      trace "nouvelle partie 960", numero_960, jeu.chaine_960
    else
      numero_960 = nil
      jeu\commencer!
    coups_uci = {}
    promotion_en_attente = nil
    machine_bloquee = false
    sans_verification = false
    jeu.sans_verification = false
    retourne = cfg and cfg.machine and cfg.joueur == noirs or false
    init_chrono true, (cfg and cfg.joueur or blancs)
    trace "nouvelle partie", retourne and "noirs" or "blancs"

  config_lire: (p) ->
    cfg = {machine: false, joueur: blancs, niveau: echelle.defaut, delai: 0.3}
    f = open chemin_config!
    if f
      txt = f\read"*a"
      f\close!
      chargeur = load "return #{txt}"
      d = chargeur and chargeur!
      if type(d) == "table"
        cfg.machine = d.machine and true or false
        cfg.joueur = d.joueur or blancs
        -- Un niveau hors de l'échelle Elo (p. ex. un ancien « 5 » d'une
        -- échelle 1..10) retombe sur le défaut, 1800.
        cfg.niveau = bg_ouverture.Ouverture.niveau_propre echelle, d.niveau
    -- Pas de moteur : jamais de partie contre la machine (comportement ancien).
    cfg.machine = false if binaire_absent or Uci.localiser_binaire! == nil
    p.config = cfg
    true

  config_ecrire: (p) ->
    f = open chemin_config!, "w"
    if f
      f\write dump {machine: p.config.machine, joueur: p.config.joueur, niveau: p.config.niveau}
      f\close!
    true

  -- Instantane complet (pour l'annulation) : tour, orientation, coups UCI,
  -- prise en passant, chronometres, historique (roque inclus) et plateau.
  -- En Chess 960, la PREMIERE ligne porte en plus la chaine de depart, le
  -- numero et les droits de roque (colonnes d'origine des tours) : la classe
  -- « v1 » du mode classique n'est pas touchee, et l'annulation d'un roque 960
  -- rend bien ses droits.
  exporter: ->
    hist = jeu.historique or {}
    pep = jeu.prise_en_passant and "#{jeu.prise_en_passant.position[1]},#{jeu.prise_en_passant.position[2]}" or "-"
    entete = "v1"
    if jeu.chess960 and jeu.chaine_960
      entete = "v960|#{jeu.chaine_960}|#{numero_960 or -1}|#{droits_texte blancs}|#{droits_texte noirs}"
    lignes = {entete, tostring(jeu.joueur or blancs), retourne and "1" or "0", concat(coups_uci, " "), pep}
    lignes[#lignes+1] = chrono and chrono[1]\etat! or "|0||"
    lignes[#lignes+1] = chrono and chrono[2]\etat! or "|0||"
    lignes[#lignes+1] = tostring #hist
    for h in *hist
      lignes[#lignes+1] = concat h, " "
    for l in jeu\afficher!\gmatch "[^\n]+"
      lignes[#lignes+1] = l
    concat lignes, "\n"

  importer: (s) ->
    return false unless s and s != ""
    lignes = {}
    for l in (s .. "\n")\gmatch "([^\n]*)\n"
      lignes[#lignes+1] = l
    return false if #lignes < 16
    -- En-tete : « v1 » (classique) ou « v960|chaine|numero|droits blancs|droits
    -- noirs » (Chess 960, cf. exporter). Restaure le MODE de la position
    -- photographiee : la visionneuse peut rejouer une archive 960 puis rendre
    -- la partie classique en cours sans laisser le moteur en 960.
    entete = decouper lignes[1]
    if entete[1] == "v960"
      chaine = entete[2] != "" and entete[2] or nil
      jeu.chess960 = chaine and true or false
      jeu.chaine_960 = chaine
      n = tonumber entete[3]
      numero_960 = (n and n >= 0) and n or nil
      jeu.droits_roque = {[blancs]: {}, [noirs]: {}}
      for couleur, colonnes in pairs {[blancs]: entete[4], [noirs]: entete[5]}
        for c in (colonnes or "")\gmatch "%d+"
          jeu.droits_roque[couleur][tonumber c] = true
    else
      jeu.chess960 = false
      jeu.chaine_960 = nil
      jeu.droits_roque = nil
      numero_960 = nil
    idx = 2
    joueur = tonumber lignes[idx] or blancs
    retourne = lignes[idx + 1] == "1"
    coups_uci = [c for c in lignes[idx + 2]\gmatch "%S+"]
    pep = lignes[idx + 3]
    if chrono
      chrono[1]\restaurer lignes[idx + 4]
      chrono[2]\restaurer lignes[idx + 5]
    nh = tonumber lignes[idx + 6] or 0
    idx += 7
    hist = {}
    for k = 1, nh
      hist[k] = [c for c in lignes[idx]\gmatch "%S+"]
      idx += 1
    plateau = [lignes[k] for k = idx, #lignes]
    jeu.historique = hist
    jeu\creer_plateau plateau
    jeu.joueur = joueur
    jeu.piece = nil
    jeu.depart = nil
    jeu.a_promouvoir = nil
    jeu.clics_piece = 0
    jeu.prise_en_passant = nil
    if pep and pep != "-"
      px, py = pep\match "(%d+),(%d+)"
      if px
        jeu.prise_en_passant = jeu.plateau[tonumber py] and jeu.plateau[tonumber py][tonumber px]
    maj_chrono_texte!
    true

  -- Fin de partie : le joueur au trait n'a plus aucun coup légal (mat ou
  -- pat). Chaque coup candidat est simulé, car `verifier_coup` seul ne voit
  -- pas les coups qui laissent son propre roi en échec.
  est_finie: ->
    return false unless jeu.plateau
    return true unless a_un_coup_legal_protege jeu.joueur
    nulle_automatique!

  -- Résultat d'une partie finie. Le joueur au trait est mat (pas de coup
  -- légal ET roi en échec) -> l'autre gagne ; sinon pat -> nulle.
  resultat_partie: ->
    return nil unless jeu.plateau
    etat = fin_de_partie_protegee!
    if etat == "mat"
      if jeu.joueur == blancs then "0-1" else "1-0"
    elseif etat == "pat" or (etat or "")\sub(1, 6) == "nulle_"
      "1/2-1/2"

  coups_joues: -> #(jeu.historique or {})

  -- Contrat du journal (cf. bg_plateau) : les coups UCI joues, dans l'ordre.
  coups: -> [c for c in *coups_uci]

  -- Ligne d'etat « Dernier coup : … ». Le camp est deduit de la parite du
  -- journal (coup impair = blancs) ; nil tant que la partie n'a pas commence.
  noter_dernier: ->
    n = #coups_uci
    return nil if n == 0
    Notation.ligne_dernier_coup "#{n % 2 == 1 and 'blancs' or 'noirs'} #{coups_uci[n]}"

  -- Rejoue une liste de coups UCI depuis la position de depart. Remet la
  -- partie a neuf comme `nouvelle_partie_humaine` (coups, promotion en
  -- attente, machine, verifications, chronometres) ; faux au premier refus.
  -- `config` (contrat de bg_plateau / visionneuse) porte le mode de la partie
  -- archivee : en Chess 960, `config.chaine` est la position de depart (et
  -- `config.numero` son numero), sans quoi l'archive serait rejouee depuis la
  -- position classique.
  rejouer: (liste, config) ->
    return false unless type(liste) == "table"
    cfg = type(config) == "table" and config or {}
    chaine = cfg.chess960 and type(cfg.chaine) == "string" and cfg.chaine or nil
    if chaine
      unless jeu\commencer chaine
        trace "rejeu 960 refuse", chaine
        return false
      numero_960 = tonumber(cfg.numero) or numero_de_chaine chaine
    else
      jeu\commencer!
      numero_960 = nil
    coups_uci = {}
    promotion_en_attente = nil
    machine_bloquee = false
    sans_verification = false
    jeu.sans_verification = false
    for c in *liste
      unless CoupsUci.appliquer jeu, c
        trace "rejeu refuse", c
        return false
      coups_uci[#coups_uci+1] = c
    init_chrono true, jeu.joueur
    maj_chrono_texte!
    true

  -- Dessine l'echiquier, les pieces et les coordonnees dans le tampon (8x8).
  dessiner: (bb, u, ctx) ->
    bb\setRotation 0
    face = Font\getFace "scfont", ui_common.taille_px_vers_police(max(8, floor(u * .9)))
    for cy = 1, 8
      for cx = 1, 8
        {x, y} = CoupsUci.ecran_vers_jeu cx, cy, retourne
        cellule = jeu.plateau and jeu.plateau[y] and jeu.plateau[y][x]
        rect = rect_case cx, cy, u, 0, 0, retourne
        en_surbrillance = cellule and jeu.piece and cellule == jeu.piece
        couleur = en_surbrillance and lightgray or ((x + y) % 2 == 0 and white or gray)
        bb\paintRect rect.x + 1, rect.y + 1, rect.w - 1, rect.h - 1, couleur
        if cellule
          -- Glyphe centre dans la case (Un seul repere : rect_case).
          symbole = "#{cellule}"
          code = unicode symbole, 1, 1
          glyph = nil
          if code and RenderText.getGlyph
            glyph = RenderText\getGlyph face, code, false
          ox, obase = nil, nil
          if glyph and glyph.l and glyph.t and glyph.bb
            ox, obase = piece_origine rect, glyph.l, glyph.t, glyph.bb\getWidth!, glyph.bb\getHeight!
          else
            -- Repli (sans metriques du glyphe exploitables) : basse de ligne a
            -- 85 % de la hauteur de case, l'ancien affichage correct (centre
            -- approxime par la fonte), jamais au-dessus de la case.
            ox = rect.x + floor(u*.07)
            obase = rect.y + u*.85
          if ctx and ctx.pieces_tournees
            -- Joueur du haut : le glyphe est trace dans un tampon de la
            -- taille de la case, de la couleur de la case (surbrillance
            -- incluse), en gardant le placement actuel (piece_origine
            -- RELATIF a la case), puis blitte tourne de 180 degres.
            Rot.dessiner_tourne bb, rect.w, rect.h, rect.x + floor(rect.w / 2), rect.y + floor(rect.h / 2), couleur, (tmp, _cx, _cy) ->
              RenderText\renderUtf8Text tmp, ox - rect.x, obase - rect.y, face, symbole, true
          else
            RenderText\renderUtf8Text bb, ox, obase, face, symbole, true
    -- Cases d'arrivee legales de la piece selectionnee : un point au centre de
    -- chaque case, SEULEMENT si l'option « afficher les mouvements possibles »
    -- est activee pour le joueur qui interagit. On interroge le verificateur du
    -- moteur pour chaque case SANS jouer ni modifier l'etat (verifier_coup est
    -- une lecture : il n'ecrit ni le plateau ni la piece).
    if ctx.aide and jeu.plateau and jeu.piece
      for cy = 1, 8
        for cx = 1, 8
          {x, y} = CoupsUci.ecran_vers_jeu cx, cy, retourne
          if jeu\verifier_coup {x, y}, jeu.piece, false, false, jeu.sans_verification
            rect = rect_case cx, cy, u, 0, 0, retourne
            -- Couleur inversee de celle de la case, donc toujours visible.
            couleur = (x + y) % 2 == 0 and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
            bb\paintCircle rect.x + floor(rect.w / 2), rect.y + floor(rect.h / 2), floor(u / 8), couleur, 1
    dessiner_coordonnees bb, u
    true

  -- Joueur au trait (blancs/noirs) : c'est lui que concernent les cases
  -- d'arrivee marquees quand l'option d'aide est activee.
  joueur_au_trait: -> jeu.joueur

  -- Selection, deplacement, promotion. Renvoie vrai si un coup a ete joue.
  tap: (x, y) ->
    {px, py} = CoupsUci.ecran_vers_jeu x, y, retourne
    joueur_avant = jeu.joueur
    piece_avant = jeu.piece
    depart_avant = piece_avant and {piece_avant.position[1], piece_avant.position[2]}
    -- Chess960 : le roque s'écrit « roi prend sa tour » pour le moteur. La
    -- conversion est faite AVANT le coup, quand le roi et la tour sont encore
    -- sur leurs cases d'origine (nil si ce n'est pas un roque).
    uci_roque = piece_avant and CoupsUci.vers_uci_roque_960(jeu, piece_avant, {px, py})
    jeu\toucher {px, py}
    change = jeu.joueur != joueur_avant
    if change
      if jeu.a_promouvoir
        promotion_en_attente = {depart_avant, {px, py}}
        ouvrir_promotion!
      else
        coups_uci[#coups_uci+1] = uci_roque or CoupsUci.vers_uci(depart_avant, {px, py})
      basculer_chronos!
      maj_chrono_texte!
      figer_chronos!
      trace "coup", px, py
      true
    else
      false

  -- Texte d'etat : annonce de fin de partie (échec, mat, pat) EN PREMIÈRE
  -- ligne, puis message du moteur, etat des verifications, chronometres.
  -- Le libelle reflète l'ETAT REEL : « activées » (coups illegaux refuses) ou
  -- « désactivées » ; le defaut d'une nouvelle partie est actives.
  texte_statut: ->
    lignes = {}
    -- Chess 960 : la position de la partie (numero et chaine de depart) est la
    -- premiere information, juste avant l'annonce de fin de partie.
    if jeu.chess960
      if numero_960
        lignes[#lignes+1] = "Chess 960 — n° #{numero_960} (#{jeu.chaine_960 or '?'})"
      else
        lignes[#lignes+1] = "Chess 960 (#{jeu.chaine_960 or '?'})"
    -- L'annonce de fin de partie passe AVANT le message du moteur : c'est
    -- l'information la plus importante de la position. Le joueur au trait est
    -- mat -> c'est l' AUTRE camp qui gagne. Détection protégée : un statut ne
    -- plante jamais, même si le calcul de fin de partie échoue.
    etat = fin_de_partie_protegee!
    if etat == "mat"
      gagnant = if jeu.joueur == blancs then "noirs" else "blancs"
      lignes[#lignes + 1] = "Échec et mat : les #{gagnant} gagnent."
    elseif etat == "pat"
      lignes[#lignes + 1] = "Pat : partie nulle."
    elseif etat == "nulle_materiel"
      lignes[#lignes + 1] = "Nulle : matériel insuffisant."
    elseif etat == "nulle_triple"
      lignes[#lignes + 1] = "Nulle : triple répétition de la position."
    elseif etat == "nulle_cinquante"
      lignes[#lignes + 1] = "Nulle : règle des 50 coups."
    elseif etat == "echec"
      lignes[#lignes + 1] = "Échec !"
    lignes[#lignes+1] = jeu.message if jeu.message and jeu.message != ""
    if sans_verification
      lignes[#lignes+1] = "Vérifications désactivées"
    else
      lignes[#lignes+1] = "Vérifications activées"
    if chrono
      lignes[#lignes+1] = chrono_texte[1]
      lignes[#lignes+1] = chrono_texte[2]
    if binaire_absent
      lignes[#lignes+1] = "Moteur Stockfish introuvable : partie à deux joueurs possible."
    lignes

  cote_humain: (cfg) -> jeu.joueur == (cfg and cfg.joueur or blancs)
  -- Au tour de la machine, SAUF si la partie est finie : sur une position de
  -- mat ou de pat il n'y a aucun coup à jouer, le moteur rendrait « Le moteur
  -- n'a pas répondu » (faux) au lieu de laisser la partie tranquille.
  a_la_machine: (cfg) ->
    cfg and cfg.machine and jeu.joueur == (3 - (cfg.joueur or blancs)) and
      not promotion_en_attente and not machine_bloquee and a_un_coup_legal_protege(jeu.joueur) and
      not nulle_automatique!

  -- Position pour le moteur UCI. En Chess960, la position de depart est
  -- transmise en Shredder-FEN (le moteur ne connait pas `startpos` 960) et
  -- le drapeau demande UCI_Chess960 au controleur.
  position_ia: -> {
    coups_uci: coups_uci
    fen: fen_depart_960!
    chess960: jeu.chess960 and true or false
  }

  -- Materiel total d'un camp (analyse de parties, Lot 3). Valeurs usuelles :
  -- P1 C3 F3 T5 D9, roi 0 (la promotion change la nature de la piece, donc sa
  -- valeur, sans traitement particulier). `joueur` est le camp demande ;
  -- par defaut, le JOUEUR AU TRAIT de la partie courante (que la session
  -- d'analyse rejoue avant d'appeler ce crochet).
  materiel: (k, joueur) ->
    joueur = joueur or jeu.joueur
    total = 0
    for ligne in *(jeu.plateau or {})
      for p in *ligne
        total += VALEURS[p._let] or 0 if p and p.couleur == joueur
    total

  -- Le coup du moteur EST deja le coup brut du journal (notation UCI) :
  -- conversion identite.
  coup_vers_brut: (coup) -> coup

  appliquer_coup_machine: (coup, position) ->
    unless coup
      jeu.message = "Le moteur n'a pas répondu."
      machine_bloquee = true
      trace "machine muette"
      return false
    -- En Chess960, le journal garde TOUJOURS la forme « roi prend sa tour »
    -- (UCI_Chess960), même si le moteur a rendu la case finale du roi.
    coup_journal = coup
    if jeu.chess960 and type(coup) == "string"
      depart = CoupsUci.case_depuis_uci coup\sub 1, 2
      arrivee = CoupsUci.case_depuis_uci coup\sub 3, 4
      piece = depart and jeu.plateau[depart[2]] and jeu.plateau[depart[2]][depart[1]]
      canonique = piece and arrivee and CoupsUci.vers_uci_roque_960(jeu, piece, arrivee)
      coup_journal = canonique if canonique
    ok, err = CoupsUci.appliquer jeu, coup
    unless ok
      jeu.message = "Coup machine refusé (#{coup}) : #{err or ''}"
      machine_bloquee = true
      trace "coup machine refusé", coup, err
      return false
    coups_uci[#coups_uci+1] = coup_journal
    basculer_chronos!
    maj_chrono_texte!
    figer_chronos!
    trace "coup machine", coup
    true

  -- Controleur UCI (Stockfish) ; repli inerte si le moteur ne demarre pas.
  controleur: (niveau, delai_ms) ->
    adv = AdversaireUci.nouveau {niveau: niveau, chemin: Uci.localiser_binaire!, uimanager: UIManager}
    if adv\demarrer!
      adv
    else
      stub = {}
      stub.reflechir = (position, rappel) => rappel nil
      stub.annuler = => nil
      stub.fermer = => nil
      stub

  -- Formats d'echange (taskes 13-15) : PGN via `bg_pgn`, module pur qui joue
-- sur une instance NEUVE du moteur : la partie en cours n'est jamais touchee
-- (verifie par test_pgn).
--   def.convertir_export format, partie -> texte   ; `partie` est la table de
--   bg_partie ({coups, resultat, date, blancs, noirs, config}).
--   def.convertir_import format, texte   -> table partie, ou nil + message.

  formats_echange: -> {{id: "pgn", extension: "pgn", libelle: "PGN"}}

  convertir_export: (format, p) ->
    return nil, "format d'échange inconnu : #{tostring format}" unless format == "pgn"
    unless type(p) == "table"
      return nil, "partie inexportable"
    -- Chess 960 : le PGN doit partir de la POSITION DE DEPART de la partie
    -- (`bg_pgn` ajoute alors [Variant "Chess960"], [SetUp "1"] et [FEN]),
    -- sinon les coups seraient decrits depuis la position classique.
    cfg = type(p.config) == "table" and p.config or {}
    chaine = (cfg.chess960 and type(cfg.chaine) == "string" and cfg.chaine) or
      (jeu.chess960 and jeu.chaine_960) or nil
    opts = chaine and {chaine: chaine} or nil
    Pgn.exporter p.coups or {}, {
      Event: "Partie"
      Site: "KOReader"
      Date: (if p.date and p.date\match "^%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d$" then "#{p.date\sub 1, 4}.#{p.date\sub 5, 6}.#{p.date\sub 7, 8}" else (p.date or "????.??.??"))
      White: p.blancs or "?"
      Black: p.noirs or "?"
      Result: p.resultat or "*"
    }, opts

  convertir_import: (format, texte) ->
    return nil, "format d'échange inconnu : #{tostring format}" unless format == "pgn"
    r, err = Pgn.importer texte
    return nil, err unless r
    {
      jeu: "chess"
      coups: r.coups
      date: (if r.entetes.Date and r.entetes.Date\match "^%d%d%d%d%.%d%d%.%d%d$" then "#{r.entetes.Date\sub 1, 4}#{r.entetes.Date\sub 6, 7}#{r.entetes.Date\sub 9, 10}-000000" else nil)
      blancs: r.entetes.White or ""
      noirs: r.entetes.Black or ""
      resultat: r.entetes.Result or "*"
      -- Un PGN 960 porte sa position de depart : la config la transmet au
      -- rejeu (`def.rejouer liste, config`), la partie reste donc rejouable.
      config: (if r.chess960 and r.chaine_960 then {chess960: true, chaine: r.chaine_960} else {})
    }

  -- Config propre aux echecs 960 : la CHAINE de depart (et son numero) suivent
  -- la partie archivee, sinon `def.rejouer` la rejouerait depuis la position
  -- classique. Aucune entree en partie classique (config inchangee).
  config_archive: ->
    return {} unless jeu.chess960 and jeu.chaine_960
    cfg = {chess960: true, chaine: jeu.chaine_960}
    cfg.numero = numero_960 if numero_960
    cfg

  -- Bouton a bascule « Sans vérification » (extras de la barre).
  boutons_extra: (p) ->
    {
      {
        -- icône reflète l'état : « check » = verifications ACTIVES (coups
        -- illegaux refuses, comportement par defaut) ; « dogear.abandoned »
        -- (coin de page + barres de pause) = verifications DESACTIVEES.
        -- ni check ni dogear.abandoned ne se confondent avec « Quitter »
        -- (exit = croix X) ni entre eux.
        icone: sans_verification and "dogear.abandoned" or "check"
        nom: "Sans vérification"
        actif: true
        rappel: ->
          sans_verification = not sans_verification
          jeu.sans_verification = sans_verification
          if G_reader_settings
            G_reader_settings\saveSetting "chess_sans_verification", sans_verification
            G_reader_settings\close! if G_reader_settings.close
          trace "sans vérification", sans_verification
          p\rafraichir_barre! if p and p.rafraichir_barre
      }
    }

  -- Appelee une fois a la fin de init : rafraichissement periodique des
  -- chronometres. La bascule « Sans verification » repart de son defaut
  -- (verifications actives) a chaque nouvelle partie ; on ne relit PAS un
  -- reglage persistant ici.
  attacher: (p) ->
    plateau_ref = p
    binaire_absent = Uci.localiser_binaire! == nil
    machine_bloquee = false
    retourne = p.config and p.config.machine and p.config.joueur == noirs or false
    init_chrono false, (p.config and p.config.joueur or blancs) if not chrono
    maj_chrono_texte!
    tick = ->
      if plateau_ref
        maj_chrono_texte!
        plateau_ref\redessiner! if plateau_ref.redessiner
      UIManager\scheduleIn 10, tick
    UIManager\scheduleIn 10, tick
    true

  avant_fermeture: (p) ->
    UIManager\unschedule tick if tick
    tick = nil
    true
}

Plateau = BasePlateau.etendre def

-- `def` d'une INSTANCE : copie superficielle du `def` commun, surchargee pour
-- le mode Chess 960 (fichiers de sauvegarde et de config PROPRES, titre des
-- dialogues). La copie evite aussi que le champ `_base` pose par la base sur
-- le `def` passe d'une instance a l'autre.
def_pour = (mode_960) ->
  d = {}
  for k, v in pairs def
    d[k] = v
  if mode_960
    d.fichier_partie = NOM_PARTIE_960
    d.fichier_config = NOM_CONFIG_960
    d.titre = "Échecs 960"
    -- Regles propres a la variante : le bouton « Règles » ouvre alors le
    -- texte bg_regles « chess960 » (roque 960, tirage de la position), et non
    -- les regles classiques. Uniquement en 960 : le `def` commun les garde.
    d.regles_nom = "chess960"
  d

-- `Plateau\new chess960: true` : le mode est lu AVANT l'init de la base, qui
-- choisit des `_etats_initial` le fichier de sauvegarde puis lance la reprise
-- (`demarrer_ouverture`) — d'ou l'installation du `def` d'instance ici.
-- Sans l'option, `chess960` est nil : mode classique, strictement inchange.
init_plateau = Plateau.init
Plateau.init = (...) =>
  chess960_actif = @chess960 and true or false
  numero_960 = nil
  @def = def_pour chess960_actif
  init_plateau @, ...

-- Export Plateau class (Board Games plugin) + geometrie pure (tests).
{
  :Plateau
  :def
  :rect_case
  :case_depuis_point
  :piece_origine
  :rect_etiquette
  :cote_etiquette
}

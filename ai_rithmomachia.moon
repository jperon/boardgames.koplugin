-- ai_rithmomachia.moon
-- Adaptateur Rithmomachie pour le moteur de recherche commun (search.moon).
--
-- ===========================================================================
-- SOURCE DES RÈGLES
-- ===========================================================================
-- Sections 1 à 4 de docs/regles/rithmomachia-reference.md, d'après Durnil &
-- Guardia (dénommé [D&G] ci-dessous). Le plateau, la disposition initiale et
-- les étages des pyramides viennent UNIQUEMENT de rithmomachia.csv et
-- rithmomachia.moon (DISPOSITION_INITIALE, l.320-369) :
--   * plateau 8 colonnes (x = 1..8) x 16 lignes (y = 1..16), y = 1..8 moitié
--     blanche, y = 9..16 moitié noire (§4) ; les Noirs commencent (§3).
--   * pyramide blanche : BR16, BT25, BT36, BC49, BC64 (somme 190) ;
--     pyramide noire : NR1, NR4, NT9, NT16, NC25, NC36 (somme 91).
-- Aucun défaut de rithmomachia.moon n'est reproduit : en particulier la
-- puissance n'utilise PAS log(x, 1) (bug de bord) et la valeur 1 est exclue
-- comme base de puissance (§2.4).
--
-- SECTION 5 (victoires configurables) : implémentée. `nouveau {victoires,
-- nul_apres}` ; `vainqueur!` -> nil|1|2|"nul", `raison_fin!` -> clé de la
-- condition ; `fin!` en découle (MAT / -MAT / 0 du point de vue du joueur au
-- trait). Nul après `nul_apres` demi-coups sans capture ni retour (défaut 100)
-- ou sans coup légal. Défaut si aucune condition : {bonis: {seuil: 100}}.
--
-- ===========================================================================
-- RÈGLES IMPLÉMENTÉES (chaque paragraphe cite la section de la référence)
-- ===========================================================================
-- §1 mouvement régulier = ligne droite sans sauter ; irrégulier = régulier +
--    décalage perpendiculaire, peut sauter, ne capture jamais. Rond : 1 case
--    diagonale. Triangle : 2 cases orthogonales ; irrégulier = cavalier (2+1).
--    Carré : 3 cases orthogonales ; irrégulier = chameau (3+1). Pyramide :
--    union des mouvements de ses étages restants.
-- §2 captures (une capture n'est faite que par la pièce déplacée régulièrement) :
--    §2.1 rencontre (portée régulière + valeurs égales) ;
--    §2.2 embûche (2 alliées à portée régulière de V, valeur(V) = somme,
--         différence, produit ou quotient entier des deux) ;
--    §2.3 assaut (alignées, d cases vides, produit/quotient avec d) ;
--    §2.4 puissance/racine (alignées, d cases vides, puissance d ; 1 exclu) ;
--    §2.5 progression (2 alliées à portée régulière de V, valeurs en
--         progression arithmétique, géométrique ou harmonique) ;
--    §2.6 encerclement (pièce adverse sans aucun mouvement après le tour) ;
--    §2.7 captures multiples (toutes les victimes en un tour) ;
--    §2.8 la victime rejoint la réserve du capteur ;
--    §2.9 pyramide victime : en bloc OU étage par étage, chaque lecture est
--         un coup distinct ; un étage capturé rejoint la réserve comme pièce.
-- §3 un tour = (a) déplacer une pièce régulièrement (captures) ou
--    irrégulièrement (sans capture), ou (b) un retour de pièce.
-- §4 retour de pièce : réserve -> moitié propre, à sa couleur, aucune capture.
-- §5 victoires configurables : bonis, corpore, lite, honore, honore_lite,
--    proces (alias de lite), pyramide, magna, superieure, excellentissima ;
--    égalité nulle (compteur `nul_apres`, ou aucun coup légal).
-- §2.10 livraison innocente : NON implémentée (hors périmètre de la référence,
--    qui la marque elle-même « non implémentée »).
--
-- ===========================================================================
-- DÉCISIONS / AMBIGUÏTÉS
-- ===========================================================================
-- * Portée d'une pyramide ATTAQUANTE : elle « se déplace et capture comme un
--   carré, un triangle ou un rond » (§1) ; chaque étage est donc traité comme
--   une unité attaquante indépendante (forme + valeur de l'étage). Les deux
--   attaquantes d'une embûche/progression sont des unités d'étages : l'une
--   vient de la pièce déplacée, l'autre d'une pièce alliée distincte.
-- * Pyramide VICTIME : lecture « en bloc » avec la somme des étages, lecture
--   « par étage » avec la valeur de l'étage (§2.9).
-- * Encerclement (§2.6) : évalué après le tour pour TOUTES les pièces
--   adverses simultanément (mobilité mesurée avant tout retrait).
-- * Return d'une pyramide capturée en bloc : la réserve garde la pièce ; le
--   retour la repose entière, recolorée (§4). Un étage retourné redevient une
--   pièce simple (§4).
-- * Victoires (§5) : « la première atteinte gagne » -> ordre canonique
--   ORDRE_VICTOIRES (celui du tableau de la référence) lorsque plusieurs
--   conditions activées sont remplies ensemble. La victoire du joueur qui
--   vient de jouer est la seule évaluée (une condition adverse ne peut être
--   créée que par le tour de cet adversaire, donc la partie se serait déjà
--   arrêtée).
-- * honore_lite (§5, « combinaison de lite et honore ») : DÉCISION — un même
--   sous-ensemble de pièces capturées respecte à la fois la limite de chiffres
--   (lite) et la limite de pièces (honore), et atteint le seuil.
-- * lite/honore/honore_lite : « pièces capturées retenues » = sous-ensemble
--   choisi par le joueur ; les captures cumulées comptent même après retour.
--
-- ===========================================================================
-- INTERFACE (search.moon) : coups!/coups_complets!/jouer/annuler/fin!/evaluer!/
-- hachage!/ordre + §6 : nouveau, reserve, vainqueur!/raison_fin!,
-- coups_reguliers_depuis. Un coup est une table immuable
-- {type: "mouvement"|"retour", depart, arrivee, victimes, choix}.
--
-- Génération des retours : coups_complets! expose TOUS les retours (chaque
-- case libre de la moitié propre) ; coups! (utilisé par la recherche) élague
-- aux cases pertinentes CASES_RETOUR (4 colonnes centrales des 2 lignes les
-- plus proches de l'adversaire) pour garder le facteur de branchement bas.

import bxor from require "bit"
import abs, max, min from math
import insert, remove, sort, concat from table

Zobrist = require "zobrist"

BLANC = 1
NOIR = 2
MAT = 1000000
COLS = 8
ROWS = 16
NCASES = COLS * ROWS

-- Disposition initiale (rithmomachia.csv), seule autorité.
DISPOSITION = {
  {"BC25", "BC81", "", "", "", "", "BC169", "BC289"}
  {"BC15", "BC45", "BT25", "BT20", "BT42", "BT49", "BP", "BC153"}
  {"BT9", "BT6", "BR4", "BR16", "BR36", "BR64", "BT72", "BT81"}
  {"", "BR2", "BR4", "BR6", "BR8", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "", "", "", "", "", ""}
  {"", "", "NR9", "NR7", "NR5", "NR3", "", ""}
  {"NT100", "NT90", "NR81", "NR49", "NR25", "NR9", "NT12", "NT16"}
  {"NP", "NC120", "NT64", "NT56", "NT30", "NT36", "NC66", "NC28"}
  {"NC361", "NC225", "", "", "", "", "NC121", "NC49"}
}

PYRAMIDE_BLANCHE = {"BR16", "BT25", "BT36", "BC49", "BC64"}
PYRAMIDE_NOIRE = {"NR1", "NR4", "NT9", "NT16", "NC25", "NC36"}

FORME_LETTRE = {carre: "C", triangle: "T", rond: "R", pyramide: "P"}
LETTRE_FORME = {C: "carre", T: "triangle", R: "rond", P: "pyramide"}

REG = {
  rond: {{-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
  triangle: {{0, -2}, {0, 2}, {-2, 0}, {2, 0}}
  carre: {{0, -3}, {0, 3}, {-3, 0}, {3, 0}}
}
IRR = {
  rond: {}
  triangle: {{-1, -2}, {1, -2}, {-2, -1}, {2, -1}, {-2, 1}, {2, 1}, {-1, 2}, {1, 2}}
  carre: {{-1, -3}, {1, -3}, {-3, -1}, {3, -1}, {-3, 1}, {3, 1}, {-1, 3}, {1, 3}}
}

-- Cases de retour proposées par coups! (cf. en-tête).
CASES_RETOUR = {
  [BLANC]: {{3, 7}, {4, 7}, {5, 7}, {6, 7}, {3, 8}, {4, 8}, {5, 8}, {6, 8}}
  [NOIR]: {{3, 9}, {4, 9}, {5, 9}, {6, 9}, {3, 10}, {4, 10}, {5, 10}, {6, 10}}
}

Z = Zobrist.table NCASES, 1024
ZRES = Zobrist.table 2, 1024
ZT = Zobrist.table(1, 2)[1]
-- État de victoire dans le hachage (§5) : captures cumulées, drapeau pyramide,
-- compteur de demi-coups sans progrès.
ZCAP = Zobrist.table 2, 1024
ZSANS = Zobrist.table(1, 256)[1]
ZPJ = Zobrist.table 2, 1

VALIDS = {}
VALIDS_N = 0
id_valeur = (v) ->
  k = "#{v}"
  i = VALIDS[k]
  unless i
    VALIDS_N += 1
    i = VALIDS_N
    VALIDS[k] = i
    error "Zobrist captures sature (#{i})" if i > 1024
  i

XI = {}
YI = {}
for i = 1, NCASES
  XI[i] = ((i - 1) % COLS) + 1
  YI[i] = (i - 1 - (i - 1) % COLS) / COLS + 1

idx = (x, y) -> (y - 1) * COLS + x
dans = (x, y) -> x >= 1 and x <= COLS and y >= 1 and y <= ROWS
signe = (n) -> n > 0 and 1 or (n < 0 and -1 or 0)

-- Formes simples (ordre fixe) et, pour chaque case, les cases sources depuis
-- lesquelles la cible est à la portée régulière EXACTE d'une forme (chemin non
-- testé ici). Évite de balayer toutes les alliées pour chaque capture : pour
-- chaque forme, il n'y a que 4 sources possibles par cible.
FORMES3 = {"rond", "triangle", "carre"}

-- Combo vide partagé (coups sans capture) : évite une table allouée par coup.
VIDE = {}
COMBOS_VIDE = {VIDE}

SOURCES = {}
for i = 1, NCASES
  x, y = XI[i], YI[i]
  t = {}
  for f in *FORMES3
    lst = {}
    for o in *REG[f]
      sx, sy = x - o[1], y - o[2]
      lst[#lst + 1] = {sx, sy} if dans(sx, sy)
    t[f] = lst
  SOURCES[i] = t

-- CHEMIN[src][dst] = liste des cases strictement entre deux cases ALIGNÉES
-- (ligne/colonne/diagonale), ou nil si non alignées. Précaculé : sert à la
-- fois de test d'alignement, de distance (nombre de cases vides possibles) et
-- de test de chemin vide (assaut, puissance, rencontre, glissement allié).
CHEMIN = {}
for s = 1, NCASES
  CHEMIN[s] = {}
for s = 1, NCASES
  x0, y0 = XI[s], YI[s]
  for d = 1, NCASES
    x1, y1 = XI[d], YI[d]
    dx, dy = x1 - x0, y1 - y0
    if (dx != 0 or dy != 0) and (dx == 0 or dy == 0 or abs(dx) == abs(dy))
      sx, sy = signe(dx), signe(dy)
      ch = {}
      x, y = x0 + sx, y0 + sy
      while x != x1 or y != y1
        ch[#ch + 1] = idx(x, y)
        x += sx
        y += sy
      CHEMIN[s][d] = ch

-- REG_T[src][forme][dst] = vrai si dst est à la portée régulière EXACTE de la
-- forme depuis src (chemin non testé ici, cf. CHEMIN).
REG_T = {}
for s = 1, NCASES
  x0, y0 = XI[s], YI[s]
  t = {rond: {}, triangle: {}, carre: {}}
  for f in *FORMES3
    for o in *REG[f]
      nx, ny = x0 + o[1], y0 + o[2]
      t[f][idx(nx, ny)] = true if dans(nx, ny)
  REG_T[s] = t

IDS = {}
IDS_N = 0

cle_piece = (p) ->
  if p.forme == "pyramide"
    cs = ["#{FORME_LETTRE[e.forme]}#{e.valeur}" for e in *p.etages]
    sort cs
    "#{p.couleur}P/" .. concat cs, "+"
  else
    "#{p.couleur}#{FORME_LETTRE[p.forme]}#{p.valeur}"

id_piece = (p) ->
  k = cle_piece p
  i = IDS[k]
  unless i
    IDS_N += 1
    i = IDS_N
    IDS[k] = i
    error "Zobrist sature (#{i})" if i > 1024
  i

valeur_piece = (p) ->
  return p.valeur unless p.forme == "pyramide"
  s = 0
  s += e.valeur for e in *p.etages
  s

unites = (p) ->
  return {{forme: p.forme, valeur: p.valeur}} unless p.forme == "pyramide"
  [{forme: e.forme, valeur: e.valeur} for e in *p.etages]

-- Formes seules (sans valeurs) : constantes partagées pour les pièces simples,
-- évite une allocation par test de mobilité.
FORME_SIMPLE = {
  rond: {{forme: "rond"}}
  triangle: {{forme: "triangle"}}
  carre: {{forme: "carre"}}
}
formes_de = (p) ->
  return FORME_SIMPLE[p.forme] unless p.forme == "pyramide"
  [{forme: e.forme} for e in *p.etages]

parse_code = (code) ->
  coul = code\sub(1, 1) == "B" and BLANC or NOIR
  forme = LETTRE_FORME[code\sub(2, 2)]
  {forme: forme, couleur: coul, valeur: tonumber code\sub(3)}

creer_pyramide = (coul, codes) ->
  {forme: "pyramide", couleur: coul, etages: [parse_code(c) for c in *codes]}

-- ===========================================================================
-- Sérialisation (exporter! / Moteur.importer) : AUCUNE règle, seulement
-- l'aller-retour d'un état. Ne modifie ni coups!/jouer/annuler ni l'évaluation.
-- ===========================================================================

-- Code d'une pièce : couleur (1|2) + lettre de forme + valeur ; une pyramide
-- encode ses étages restants joints par « + » (ex. « 1P R16+C36 »).
encode_piece = (p) ->
  if p.forme == "pyramide"
    stages = ["#{FORME_LETTRE[e.forme]}#{e.valeur}" for e in *p.etages]
    "#{p.couleur}P" .. concat(stages, "+")
  else
    "#{p.couleur}#{FORME_LETTRE[p.forme]}#{p.valeur}"

decode_piece = (s) ->
  coul = tonumber s\sub(1, 1)
  lettre = s\sub(2, 2)
  if lettre == "P"
    stages = {}
    for part in s\sub(3)\gmatch "[^+]+"
      stages[#stages + 1] = {
        forme: LETTRE_FORME[part\sub(1, 1)]
        couleur: coul
        valeur: tonumber part\sub(2)
      }
    {forme: "pyramide", couleur: coul, etages: stages}
  else
    {forme: LETTRE_FORME[lettre], couleur: coul, valeur: tonumber s\sub(3)}

split_slug = (s) -> [t for t in s\gmatch "[^,]+"]
split_esp = (s) -> [t for t in s\gmatch "[^ ]+"]

-- ===========================================================================
-- Géométrie
-- ===========================================================================

chemin_libre = (c, x0, y0, x1, y1) ->
  dx = signe x1 - x0
  dy = signe y1 - y0
  x, y = x0 + dx, y0 + dy
  while x != x1 or y != y1
    return false if c[idx(x, y)]
    x += dx
    y += dy
  true

-- a^d == b ou b^d == a, valeurs 1 exclues (§2.4).
est_puissance_relation = (a, b, d) ->
  return false if a <= 1 or b <= 1
  p = a
  k = 1
  while k < d
    p *= a
    k += 1
  return true if p == b
  q = b
  k = 1
  while k < d
    q *= b
    k += 1
  q == a

-- ===========================================================================
-- Captures
-- ===========================================================================

progression_valide = (a, b, cc) ->
  return true if 2 * b == a + cc or 2 * a == b + cc or 2 * cc == a + b
  return true if b * b == a * cc or a * a == b * cc or cc * cc == a * b
  return true if 2 * a * cc == b * (a + cc)
  return true if 2 * a * b == cc * (a + b)
  return true if 2 * b * cc == a * (b + cc)
  false

valide_paire = (a, b, vval) ->
  return true if vval == a + b or vval == abs(a - b) or vval == a * b
  return true if b != 0 and a % b == 0 and a / b == vval
  return true if a != 0 and b % a == 0 and b / a == vval
  progression_valide a, b, vval

-- Teste si l'une des unités déplacées `us` (positions = arrivée) capture une
-- victime de valeur `vval` : reg[i] = portée régulière, d = cases vides
-- alignées (nil si l'assaut/puissance ne s'applique pas), av[1..av_n] = valeurs
-- alliées à portée régulière de la victime.
capture_possible = (us, n_u, reg, d, av, av_n, vval) ->
  for i = 1, n_u
    u = us[i]
    aval = u.valeur
    return true if reg[i] and aval == vval
    if d
      return true if aval * d == vval or vval * d == aval
      return true if est_puissance_relation aval, vval, d
    if reg[i]
      for k = 1, av_n
        return true if valide_paire aval, av[k], vval
  false

-- Valeurs des unités alliées attaquant la case (vx,vy) par portée régulière
-- (remplit le tampon réutilisé `av`, retourne le nombre d'entrées). `mi` est la
-- case de l'attaquant déplacé, exclue ; seules les 4 sources possibles par
-- forme sont examinées au lieu de toutes les alliées.
candidats_allies = (c, col, mi, vi, av) ->
  n = 0
  src = SOURCES[vi]
  for f in *FORMES3
    for s in *src[f]
      si = idx(s[1], s[2])
      continue if si == mi
      q = c[si]
      continue unless q and q.couleur == col
      ch = CHEMIN[si][vi]
      libre = true
      for k = 1, #ch
        if c[ch[k]]
          libre = false
          break
      continue unless libre
      if q.forme == f
        n += 1
        av[n] = q.valeur
      elseif q.forme == "pyramide"
        for e in *q.etages
          if e.forme == f
            n += 1
            av[n] = e.valeur
  n

combinaisons = (choix, k, courant, res) ->
  if k > #choix
    res[#res + 1] = [x for x in *courant]
    return
  for opt in *choix[k]
    courant[#courant + 1] = opt
    combinaisons choix, k + 1, courant, res
    courant[#courant] = nil

-- Liste des combinaisons de victimes (chaque combinaison = un coup distinct).
-- Renvoie la constante partagée COMBOS_VIDE si aucune victime (évite une
-- allocation par coup sans capture).
resolutions_capture = (c, mx, my, us, n_u, piece, ennemis, av) ->
  choix = {}
  mi = idx(mx, my)
  col = piece.couleur
  reg = {}
  optbuf = {}
  for en in *ennemis
    vi = en.i
    ch = CHEMIN[mi][vi]
    libre = true
    if ch
      for k = 1, #ch
        if c[ch[k]]
          libre = false
          break
    d = nil
    d = #ch if libre and ch and #ch >= 1
    any_reg = false
    for i = 1, n_u
      u = us[i]
      if libre and REG_T[mi][u.forme][vi]
        reg[i] = true
        any_reg = true
      else
        reg[i] = false
    -- Sans portée régulière ni alignement dégagé, aucune capture (ni solitaire,
    -- ni embûche/progression) n'est possible pour cette victime.
    if any_reg or d
      av_n = 0
      av_n = candidats_allies c, col, mi, vi, av if any_reg
      vx, vy = en.x, en.y
      v = en.p
      opts_n = 0
      if v.forme == "pyramide"
        if capture_possible us, n_u, reg, d, av, av_n, valeur_piece(v)
          opts_n += 1
          optbuf[opts_n] = {pos: {vx, vy}, etage: nil}
        for k, e in ipairs v.etages
          if capture_possible us, n_u, reg, d, av, av_n, e.valeur
            opts_n += 1
            optbuf[opts_n] = {pos: {vx, vy}, etage: k}
      else
        if capture_possible us, n_u, reg, d, av, av_n, v.valeur
          opts_n += 1
          optbuf[opts_n] = {pos: {vx, vy}, etage: nil}
      if opts_n > 0
        o = {}
        for k = 1, opts_n
          o[k] = optbuf[k]
        choix[#choix + 1] = o
  return COMBOS_VIDE if #choix == 0
  combos = {}
  combinaisons choix, 1, {}, combos
  combos

-- Tampons réutilisables pour la génération (évite une table par pièce/case).
DESTBUF = {}
for i = 1, 64
  DESTBUF[i] = {0, 0, false}
DESTVUS = {}
DEST_STAMP = 0

-- Remplit DESTBUF[1..n] avec {nx, ny, regulier} ; renvoie n. Le test de chemin
-- utilise CHEMIN (cases intermédiaires précalculées).
destinations_piece = (c, x, y, us) ->
  DEST_STAMP += 1
  stamp = DEST_STAMP
  n = 0
  i0 = idx(x, y)
  for u in *us
    for o in *REG[u.forme]
      nx = x + o[1]
      ny = y + o[2]
      if dans(nx, ny)
        di = idx(nx, ny)
        if not c[di] and DESTVUS[di] != stamp
          ch = CHEMIN[i0][di]
          libre = true
          for k = 1, #ch
            if c[ch[k]]
              libre = false
              break
          if libre
            DESTVUS[di] = stamp
            n += 1
            b = DESTBUF[n]
            b[1], b[2], b[3] = nx, ny, true
  for u in *us
    for o in *IRR[u.forme]
      nx = x + o[1]
      ny = y + o[2]
      if dans(nx, ny)
        di = idx(nx, ny)
        if not c[di] and DESTVUS[di] != stamp
          DESTVUS[di] = stamp
          n += 1
          b = DESTBUF[n]
          b[1], b[2], b[3] = nx, ny, false
  n

mouvements_piece = (c, x, y, piece, us, n_u, ennemis, av, res) ->
  i0 = idx(x, y)
  n_d = destinations_piece c, x, y, us
  for k = 1, n_d
    d = DESTBUF[k]
    nx, ny = d[1], d[2]
    if d[3]
      i1 = idx(nx, ny)
      c[i0] = nil
      c[i1] = piece
      combos = resolutions_capture c, nx, ny, us, n_u, piece, ennemis, av
      c[i1] = nil
      c[i0] = piece
      for combo in *combos
        res[#res + 1] = {type: "mouvement", depart: {x, y}, arrivee: {nx, ny}, victimes: combo, choix: {}}
    else
      res[#res + 1] = {type: "mouvement", depart: {x, y}, arrivee: {nx, ny}, victimes: VIDE, choix: {}}
  res

etat_vide = ->
  {cols: COLS, rows: ROWS, c: {}, trait: NOIR, pile: {}, h1: 0, h2: 0,
   reserve: {[BLANC]: {}, [NOIR]: {}}, victoires: {}, nul_apres: 100,
   capturees: {[BLANC]: {}, [NOIR]: {}},
   pyramide_capturee: {[BLANC]: false, [NOIR]: false},
   sans_progres: 0, _gagnant: nil, _raison_fin: nil}

-- ===========================================================================
-- §5 victoires : ordre canonique, progressions, géométrie
-- ===========================================================================

-- Ordre de priorité quand plusieurs conditions sont activées (§5 : « priorité
-- au joueur qui vient de jouer » ; l'ordre suit le tableau de la référence).
ORDRE_VICTOIRES = {
  "bonis", "corpore", "lite", "honore", "honore_lite", "proces",
  "pyramide", "magna", "superieure", "excellentissima"
}

-- Config de victoires -> texte stable : « cle(param=val,…);cle2(…) ». Les
-- paramètres sont triés par nom pour un aller-retour déterministe. (Défini ici
-- car il dépend de ORDRE_VICTOIRES.)
encode_victoires = (v) ->
  return "" unless v
  parts = {}
  for cle in *ORDRE_VICTOIRES
    conf = v[cle]
    continue unless conf
    if type(conf) == "table"
      ks = [k for k in pairs conf]
      sort ks
      params = ["#{k}=#{conf[k]}" for k in *ks]
      parts[#parts + 1] = "#{cle}(" .. concat(params, ",") .. ")"
    else
      parts[#parts + 1] = cle
  concat parts, ";"

decode_victoires = (s) ->
  v = {}
  return v if not s or s == ""
  for ent in s\gmatch "[^;]+"
    cle, params = ent\match "([%a_]+)%((.*)%)"
    unless cle
      v[ent] = {}
      continue
    conf = {}
    if params and params != ""
      for kv in params\gmatch "[^,]+"
        k, val = kv\match "([%a_]+)=(.+)"
        if val == "true"
          conf[k] = true
        elseif val == "false"
          conf[k] = false
        else
          conf[k] = tonumber val
    v[cle] = conf
  v

TYPES3 = {"arithmetique", "geometrique", "harmonique"}
PERMS3 = {{1, 2, 3}, {1, 3, 2}, {2, 1, 3}, {2, 3, 1}, {3, 1, 2}, {3, 2, 1}}

-- Types de progression vérifiés par un triplet de valeurs (ordre indifférent).
types_progression = (a, b, c) ->
  t = {}
  t[#t + 1] = "arithmetique" if 2 * b == a + c or 2 * a == b + c or 2 * c == a + b
  t[#t + 1] = "geometrique" if b * b == a * c or a * a == b * c or c * c == a * b
  t[#t + 1] = "harmonique" if 2 * a * c == b * (a + c) or 2 * a * b == c * (a + b) or 2 * b * c == a * (b + c)
  t

contient_type = (t, x) ->
  for y in *t
    return true if y == x
  false

aligne = (p1, p2, p3) ->
  (p2[1] - p1[1]) * (p3[2] - p1[2]) == (p2[2] - p1[2]) * (p3[1] - p1[1])

_triangle_axial = (a, b, c) ->
  (b[1] == a[1] and c[2] == a[2]) or (b[2] == a[2] and c[1] == a[1])

triangle_rectangle_axial = (p1, p2, p3) ->
  return true if _triangle_axial p1, p2, p3
  return true if _triangle_axial p2, p1, p3
  return true if _triangle_axial p3, p1, p2
  false

geometrie3 = (p1, p2, p3) ->
  aligne(p1, p2, p3) or triangle_rectangle_axial(p1, p2, p3)

_para = (a, b, c, d) ->
  a[1] + b[1] == c[1] + d[1] and a[2] + b[2] == c[2] + d[2]

geometrie4 = (q) ->
  return true if aligne(q[1], q[2], q[3]) and aligne(q[1], q[2], q[4])
  return true if _para q[1], q[2], q[3], q[4]
  return true if _para q[1], q[3], q[2], q[4]
  return true if _para q[1], q[4], q[2], q[3]
  false


with {}
  .MAT = MAT
  .BLANC = BLANC
  .NOIR = NOIR
  .REG = REG
  .IRR = IRR

  .vide = ->
    j = etat_vide!
    setmetatable j, __index: .methodes
    j\recalculer_hachage!
    j

  .nouveau = (opts={}) ->
    j = etat_vide!
    setmetatable j, __index: .methodes
    j\placer_initiale!
    v = opts.victoires
    if v == nil or next(v) == nil
      v = {bonis: {seuil: 100}}
    j.victoires = v
    j.nul_apres = opts.nul_apres or 100
    j\recalculer_hachage!
    j

  -- Reconstruit une partie depuis la chaîne produite par jeu\exporter!.
  -- L'état (plateau, réserves, captures, trait, config de victoires et nul,
  -- marques de fin) est restauré à l'identique ; l'historique d'annulation
  -- repart vide (annuler! ne remonte qu'aux coups joués après l'import).
  .importer = (chaine) ->
    j = etat_vide!
    setmetatable j, __index: .methodes
    for ligne in chaine\gmatch "[^\n]+"
      cle, val = ligne\match "([^=]+)=(.*)"
      continue unless cle
      by = cle\match "^b(%d+)$"
      if by
        y = tonumber by
        xs = split_esp val
        for x = 1, COLS
          t = xs[x]
          if t and t != "."
            j.c[idx(x, y)] = decode_piece t
      elseif cle == "trait"
        j.trait = tonumber val
      elseif cle == "nul"
        j.nul_apres = tonumber val
      elseif cle == "sans"
        j.sans_progres = tonumber val
      elseif cle == "gagnant"
        j._gagnant = val != "" and tonumber(val) or nil
        j._gagnant = val if val == "nul"
      elseif cle == "raison"
        j._raison_fin = val != "" and val or nil
      elseif cle == "victoires"
        j.victoires = decode_victoires val
      elseif cle == "reserve1"
        j.reserve[BLANC] = [decode_piece c for c in *split_slug val]
      elseif cle == "reserve2"
        j.reserve[NOIR] = [decode_piece c for c in *split_slug val]
      elseif cle == "capturees1"
        j.capturees[BLANC] = [tonumber c for c in *split_slug val]
      elseif cle == "capturees2"
        j.capturees[NOIR] = [tonumber c for c in *split_slug val]
      elseif cle == "pyramide1"
        j.pyramide_capturee[BLANC] = val == "1"
      elseif cle == "pyramide2"
        j.pyramide_capturee[NOIR] = val == "1"
    j\recalculer_hachage!
    j

  .methodes =
    placer_initiale: =>
      for y = 1, ROWS
        for x = 1, COLS
          code = DISPOSITION[y][x]
          continue unless code and code != ""
          p = nil
          if code == "BP"
            p = creer_pyramide BLANC, PYRAMIDE_BLANCHE
          elseif code == "NP"
            p = creer_pyramide NOIR, PYRAMIDE_NOIRE
          else
            p = parse_code code
          @c[idx(x, y)] = p

    recalculer_hachage: =>
      @h1, @h2 = 0, 0
      for i = 1, NCASES
        p = @c[i]
        if p
          id = id_piece p
          @h1 = bxor @h1, Z[i][id][1]
          @h2 = bxor @h2, Z[i][id][2]
      for j = BLANC, NOIR
        for p in *@reserve[j]
          id = id_piece p
          @h1 = bxor @h1, ZRES[j][id][1]
          @h2 = bxor @h2, ZRES[j][id][2]
      t = ZT[@trait]
      @h1 = bxor @h1, t[1]
      @h2 = bxor @h2, t[2]
      @_ccoups = nil

    -- Hachage complet : plateau + réserves + trait + état de victoire (§5).
    hachage: =>
      x1, x2 = 0, 0
      for j = BLANC, NOIR
        for v in *@capturees[j]
          id = id_valeur v
          x1 = bxor x1, ZCAP[j][id][1]
          x2 = bxor x2, ZCAP[j][id][2]
        if @pyramide_capturee[j]
          k = ZPJ[j][1]
          x1 = bxor x1, k[1]
          x2 = bxor x2, k[2]
      s = @sans_progres
      s = 255 if s > 255
      k = ZSANS[s + 1]
      bxor(@h1, x1, k[1]), bxor(@h2, x2, k[2])

    piece: (x, y) => @c[idx(x, y)]

    valeur_en: (x, y) =>
      p = @c[idx(x, y)]
      p and valeur_piece(p) or 0

    -- Mutations bas niveau (enregistrent de quoi annuler).
    _set: (i, p, e) =>
      old = @c[i]
      if old
        id = id_piece old
        @h1 = bxor @h1, Z[i][id][1]
        @h2 = bxor @h2, Z[i][id][2]
      if p
        id = id_piece p
        @h1 = bxor @h1, Z[i][id][1]
        @h2 = bxor @h2, Z[i][id][2]
      @c[i] = p
      e.rev[#e.rev + 1] = {kind: "piece", i: i, old: old}

    _reserve_ajouter: (j, p, e) =>
      insert @reserve[j], p
      id = id_piece p
      @h1 = bxor @h1, ZRES[j][id][1]
      @h2 = bxor @h2, ZRES[j][id][2]
      e.rev[#e.rev + 1] = {kind: "res+", j: j, p: p}

    _reserve_retirer: (j, p, e) =>
      lst = @reserve[j]
      for k = 1, #lst
        if lst[k] == p
          remove lst, k
          break
      id = id_piece p
      @h1 = bxor @h1, ZRES[j][id][1]
      @h2 = bxor @h2, ZRES[j][id][2]
      e.rev[#e.rev + 1] = {kind: "res-", j: j, p: p}

    _recolorer: (entry, coul) =>
      if entry.forme == "pyramide"
        {forme: "pyramide", couleur: coul,
         etages: [{forme: x.forme, couleur: coul, valeur: x.valeur} for x in *entry.etages]}
      else
        {forme: entry.forme, couleur: coul, valeur: entry.valeur}

    _enregistrer_capture: (e, valeur) =>
      insert @capturees[@trait], valeur
      e.caps[#e.caps + 1] = {j: @trait, v: valeur}

    _enregistrer_pyramide: (e) =>
      j = @trait
      unless @pyramide_capturee[j]
        @pyramide_capturee[j] = true
        e.pyramide = {j: j}

    _capturer: (v, e) =>
      i = idx(v.pos[1], v.pos[2])
      p = @c[i]
      return unless p
      if v.etage and p.forme == "pyramide"
        oldid = id_piece p
        @h1 = bxor @h1, Z[i][oldid][1]
        @h2 = bxor @h2, Z[i][oldid][2]
        stage = p.etages[v.etage]
        remove p.etages, v.etage
        @_enregistrer_capture e, stage.valeur
        @_reserve_ajouter @trait, {forme: stage.forme, couleur: stage.couleur, valeur: stage.valeur}, e
        e.rev[#e.rev + 1] = {kind: "etage", i: i, p: p, k: v.etage, stage: stage}
        if #p.etages == 0
          @c[i] = nil
          @_enregistrer_pyramide e
        else
          newid = id_piece p
          @h1 = bxor @h1, Z[i][newid][1]
          @h2 = bxor @h2, Z[i][newid][2]
      else
        @_enregistrer_capture e, valeur_piece(p)
        @_enregistrer_pyramide e if p.forme == "pyramide"
        @_reserve_ajouter @trait, p, e
        @_set i, nil, e

    _a_un_mouvement: (i, p) =>
      x, y = XI[i], YI[i]
      for u in *formes_de(p)
        for o in *REG[u.forme]
          nx = x + o[1]
          ny = y + o[2]
          if dans(nx, ny) and not @c[idx(nx, ny)]
            ch = CHEMIN[i][idx(nx, ny)]
            libre = true
            for k = 1, #ch
              if @c[ch[k]]
                libre = false
                break
            return true if libre
      for u in *formes_de(p)
        for o in *IRR[u.forme]
          nx = x + o[1]
          ny = y + o[2]
          if dans(nx, ny) and not @c[idx(nx, ny)]
            return true
      false

    _encerclement: (e) =>
      adv = 3 - @trait
      a_retirer = {}
      for i = 1, NCASES
        p = @c[i]
        if p and p.couleur == adv
          a_retirer[#a_retirer + 1] = i unless @_a_un_mouvement i, p
      for i in *a_retirer
        @_capturer {pos: {XI[i], YI[i]}, etage: nil}, e
      #a_retirer

    jouer: (coup) =>
      e = {oldtrait: @trait, rev: {}, oldh1: @h1, oldh2: @h2, caps: {},
           old_sans: @sans_progres, old_gagnant: @_gagnant, old_raison: @_raison_fin,
           pyramide: nil}
      insert @pile, e
      a_capture = false
      if coup.type == "retour"
        entry = coup.choix.entry
        @_reserve_retirer @trait, entry, e
        np = @_recolorer entry, @trait
        @_set idx(coup.arrivee[1], coup.arrivee[2]), np, e
      else
        x0, y0 = coup.depart[1], coup.depart[2]
        x1, y1 = coup.arrivee[1], coup.arrivee[2]
        p = @c[idx(x0, y0)]
        @_set idx(x0, y0), nil, e
        @_set idx(x1, y1), p, e
        for v in *coup.victimes
          @_capturer v, e
        a_capture = #coup.victimes > 0
        n_enc = @_encerclement e
        a_capture = true if n_enc > 0
      -- compteur de demi-coups sans capture ni retour (§5, DÉCISION nul)
      if coup.type == "retour" or a_capture
        @sans_progres = 0
      else
        @sans_progres += 1
      -- victoire du joueur qui vient de jouer (priorité au joueur qui a joué)
      unless @_gagnant
        cle = @_victoire_apres_tour @trait
        if cle
          @_gagnant = @trait
          @_raison_fin = cle
      if not @_gagnant and @sans_progres >= @nul_apres
        @_gagnant = "nul"
        @_raison_fin = "nul"
      t0 = ZT[@trait]
      @h1 = bxor @h1, t0[1]
      @h2 = bxor @h2, t0[2]
      @trait = 3 - @trait
      t1 = ZT[@trait]
      @h1 = bxor @h1, t1[1]
      @h2 = bxor @h2, t1[2]
      @_ccoups = nil

    annuler: =>
      e = remove @pile
      return unless e
      rev = e.rev
      for k = #rev, 1, -1
        r = rev[k]
        if r.kind == "piece"
          @c[r.i] = r.old
        elseif r.kind == "etage"
          insert r.p.etages, r.k, r.stage
          @c[r.i] = r.p
        elseif r.kind == "res+"
          lst = @reserve[r.j]
          for m = #lst, 1, -1
            if lst[m] == r.p
              remove lst, m
              break
        else
          insert @reserve[r.j], r.p
      @trait = e.oldtrait
      @h1 = e.oldh1
      @h2 = e.oldh2
      for k = #e.caps, 1, -1
        remove @capturees[e.caps[k].j]
      @pyramide_capturee[e.pyramide.j] = false if e.pyramide
      @sans_progres = e.old_sans
      @_gagnant = e.old_gagnant
      @_raison_fin = e.old_raison
      @_ccoups = nil

    _cases_moitie: (j) =>
      res = {}
      y0 = j == BLANC and 1 or 9
      y1 = j == BLANC and 8 or 16
      for y = y0, y1
        for x = 1, COLS
          res[#res + 1] = {x, y}
      res

    generer: (prune) =>
      res = {}
      ennemis_all = {}
      propres = {}
      for i = 1, NCASES
        p = @c[i]
        if p
          if p.couleur == 3 - @trait
            ennemis_all[#ennemis_all + 1] = {i: i, x: XI[i], y: YI[i], p: p}
          else
            propres[#propres + 1] = i
      av = {}
      for k = 1, #propres
        i = propres[k]
        p = @c[i]
        us = unites p
        mouvements_piece @c, XI[i], YI[i], p, us, #us, ennemis_all, av, res
      resv = @reserve[@trait]
      if #resv > 0
        vus = {}
        cases = prune and CASES_RETOUR[@trait] or @_cases_moitie(@trait)
        for entry in *resv
          k = cle_piece entry
          unless vus[k]
            vus[k] = true
            for pos in *cases
              if not @c[idx(pos[1], pos[2])]
                res[#res + 1] = {type: "retour", depart: nil, arrivee: {pos[1], pos[2]}, victimes: {}, choix: {entry: entry}}
      res

    coups: =>
      if @_ccoups and @_ch1 == @h1 and @_ch2 == @h2 and @_ctrait == @trait
        return @_ccoups
      r = @generer true
      @_ch1, @_ch2, @_ctrait, @_ccoups = @h1, @h2, @trait, r
      r

    coups_complets: => @generer false

    coups_reguliers_depuis: (x, y) =>
      res = {}
      p = @c[idx(x, y)]
      return res unless p
      for u in *unites(p)
        for o in *REG[u.forme]
          nx = x + o[1]
          ny = y + o[2]
          if dans(nx, ny) and not @c[idx(nx, ny)] and chemin_libre(@c, x, y, nx, ny)
            res[#res + 1] = {nx, ny}
      res

    -- ===================== §5 victoires =====================

    _somme_capturees: (j) =>
      s = 0
      s += v for v in *@capturees[j]
      s

    -- lite (§5) : existe un sous-ensemble de pièces capturées dont la somme
    -- atteint seuil et dont le total des chiffres décimaux reste ≤ chiffres.
    _lite: (j, seuil, chiffres) =>
      cap = chiffres
      dp = {}
      for c = 0, cap
        dp[c] = -1
      dp[0] = 0
      for v in *@capturees[j]
        d = #tostring v
        if d <= cap
          for c = cap, d, -1
            if dp[c - d] >= 0
              s = dp[c - d] + v
              dp[c] = s if s > dp[c]
      for c = 0, cap
        return true if dp[c] >= seuil
      false

    -- honore (§5) : les `pieces` plus grosses captures atteignent seuil.
    _honore: (j, seuil, pieces) =>
      vals = [v for v in *@capturees[j]]
      sort vals, (a, b) -> a > b
      s = 0
      n = #vals
      n = pieces if pieces < n
      for k = 1, n
        s += vals[k]
      s >= seuil

    -- honore_lite (§5) : combinaison — un même sous-ensemble respecte à la fois
    -- la limite de chiffres et la limite de pièces (DÉCISION : lecture la plus
    -- stricte de « combinaison de lite et honore »).
    _honore_lite: (j, seuil, chiffres, pieces) =>
      capd = chiffres
      capp = pieces
      dp = {}
      for k = 0, capp
        dp[k] = {}
        for c = 0, capd
          dp[k][c] = -1
      dp[0][0] = 0
      for v in *@capturees[j]
        d = #tostring v
        continue if d > capd
        for k = capp, 1, -1
          for c = capd, d, -1
            if dp[k - 1][c - d] >= 0
              s = dp[k - 1][c - d] + v
              dp[k][c] = s if s > dp[k][c]
      for k = 0, capp
        for c = 0, capd
          return true if dp[k][c] >= seuil
      false

    -- Types de progression des 4 sous-ensembles de 3 d'un quadruplet.
    _types_quad: (q) =>
      tri = {
        {q[1], q[2], q[3]}, {q[1], q[2], q[4]}
        {q[1], q[3], q[4]}, {q[2], q[3], q[4]}
      }
      [types_progression(t[1][3], t[2][3], t[3][3]) for t in *tri]

    _superieure_quad: (q) =>
      ts = @_types_quad q
      for i = 1, 4
        for k = i + 1, 4
          for t1 in *ts[i]
            for t2 in *ts[k]
              return true if t1 != t2
      false

    _excellentissima_quad: (q) =>
      ts = @_types_quad q
      combos = {{1, 2, 3}, {1, 2, 4}, {1, 3, 4}, {2, 3, 4}}
      for combo in *combos
        for perm in *PERMS3
          ok = true
          for k = 1, 3
            ok = false unless contient_type ts[combo[k]], TYPES3[perm[k]]
          return true if ok
      false

    -- magna / superieure / excellentissima (§5) : pièces du joueur dans la
    -- moitié adverse, progressions exigées avec (ou sans) la géométrie.
    _progression_half: (j, n, geometrie, mode) =>
      ymin, ymax = 9, 16
      if j == NOIR
        ymin, ymax = 1, 8
      pts = {}
      for i = 1, NCASES
        p = @c[i]
        if p and p.couleur == j and YI[i] >= ymin and YI[i] <= ymax
          pts[#pts + 1] = {XI[i], YI[i], valeur_piece p}
      return false if #pts < n
      if n == 3
        for a = 1, #pts - 2
          for b = a + 1, #pts - 1
            for c = b + 1, #pts
              tp = types_progression pts[a][3], pts[b][3], pts[c][3]
              if #tp > 0
                return true unless geometrie and not geometrie3(pts[a], pts[b], pts[c])
        return false
      for a = 1, #pts - 3
        for b = a + 1, #pts - 2
          for c = b + 1, #pts - 1
            for d = c + 1, #pts
              quad = {pts[a], pts[b], pts[c], pts[d]}
              continue if geometrie and not geometrie4 quad
              if mode == "superieure"
                return true if @_superieure_quad quad
              else
                return true if @_excellentissima_quad quad
      false

    _condition_remplie: (cle, p, j) =>
      switch cle
        when "bonis"
          @_somme_capturees(j) >= (p.seuil or 100)
        when "corpore"
          #@capturees[j] >= (p.seuil or 8)
        when "lite", "proces"
          @_lite j, (p.seuil or 150), (p.chiffres or 4)
        when "honore"
          @_honore j, (p.seuil or 100), (p.pieces or 2)
        when "honore_lite"
          @_honore_lite j, (p.seuil or 100), (p.chiffres or 4), (p.pieces or 2)
        when "pyramide"
          @pyramide_capturee[j] == true
        when "magna"
          @_progression_half j, 3, p.geometrie != false, "magna"
        when "superieure"
          @_progression_half j, 4, p.geometrie != false, "superieure"
        when "excellentissima"
          @_progression_half j, 4, p.geometrie != false, "excellentissima"
        else
          false

    -- Clé de la première condition activée remplie par le joueur `mover`.
    _victoire_apres_tour: (mover) =>
      for cle in *ORDRE_VICTOIRES
        conf = @victoires[cle]
        if conf
          p = conf
          p = {} unless type(conf) == "table"
          return cle if @_condition_remplie cle, p, mover
      nil

    fin: =>
      g = @_gagnant
      if g == "nul"
        return 0
      if g
        return (g == @trait and MAT or -MAT)
      return 0 if @sans_progres >= @nul_apres
      return 0 if #@coups! == 0
      nil

    vainqueur: =>
      return @_gagnant if @_gagnant
      return "nul" if @sans_progres >= @nul_apres
      return "nul" if #@coups! == 0
      nil

    raison_fin: =>
      return @_raison_fin if @_gagnant
      return "nul" if @sans_progres >= @nul_apres
      return "nul" if #@coups! == 0
      nil

    evaluer: =>
      s = 0
      for i = 1, NCASES
        p = @c[i]
        if p
          v = valeur_piece p
          if p.couleur == @trait
            s += v
          else
            s -= v
      s

    ordre: (coup) =>
      return -1 if coup.type == "retour"
      s = 0
      for v in *coup.victimes
        p = @c[idx(v.pos[1], v.pos[2])]
        s += 1000 + (p and valeur_piece(p) or 0)
      s

    -- Aides de construction (tests).
    placer: (forme, coul, valeur, x, y) =>
      @c[idx(x, y)] = {forme: forme, couleur: coul, valeur: valeur}
      @recalculer_hachage!

    placer_pyramide: (coul, x, y, etages) =>
      @c[idx(x, y)] = {forme: "pyramide", couleur: coul,
        etages: [{forme: e.forme, couleur: e.couleur or coul, valeur: e.valeur} for e in *etages]}
      @recalculer_hachage!

    donner_reserve: (coul, forme, valeur) =>
      insert @reserve[coul], {forme: forme, couleur: coul, valeur: valeur}
      @recalculer_hachage!

    -- Chaîne texte reconstruisant l'état complet (voir Moteur.importer).
    exporter: =>
      L = {"rithmo1"}
      L[#L + 1] = "trait=#{@trait}"
      L[#L + 1] = "nul=#{@nul_apres}"
      L[#L + 1] = "sans=#{@sans_progres}"
      L[#L + 1] = "gagnant=#{@_gagnant or ''}"
      L[#L + 1] = "raison=#{@_raison_fin or ''}"
      L[#L + 1] = "victoires=#{encode_victoires @victoires}"
      for j in *{BLANC, NOIR}
        codes = [encode_piece p for p in *@reserve[j]]
        caps = [tostring(v) for v in *@capturees[j]]
        L[#L + 1] = "reserve#{j}=#{concat codes, ','}"
        L[#L + 1] = "capturees#{j}=#{concat caps, ','}"
        L[#L + 1] = "pyramide#{j}=#{@pyramide_capturee[j] and 1 or 0}"
      for y = 1, ROWS
        row = {}
        for x = 1, COLS
          p = @c[idx(x, y)]
          row[#row + 1] = p and encode_piece(p) or "."
        L[#L + 1] = "b#{y}=#{concat row, ' '}"
      concat L, "\n"

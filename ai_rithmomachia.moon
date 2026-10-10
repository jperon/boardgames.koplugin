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
-- SECTION 5 (victoires configurables) : non implémentée dans cette tâche.
-- fin! ne gère pour l'instant que « aucun coup légal = nul » (§5, DÉCISION).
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
-- §5 DÉCISION : aucun coup légal = nul (les victoires configurables viendront
--    dans la tâche suivante).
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

XI = {}
YI = {}
for i = 1, NCASES
  XI[i] = ((i - 1) % COLS) + 1
  YI[i] = (i - 1 - (i - 1) % COLS) / COLS + 1

idx = (x, y) -> (y - 1) * COLS + x
dans = (x, y) -> x >= 1 and x <= COLS and y >= 1 and y <= ROWS
signe = (n) -> n > 0 and 1 or (n < 0 and -1 or 0)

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

parse_code = (code) ->
  coul = code\sub(1, 1) == "B" and BLANC or NOIR
  forme = LETTRE_FORME[code\sub(2, 2)]
  {forme: forme, couleur: coul, valeur: tonumber code\sub(3)}

creer_pyramide = (coul, codes) ->
  {forme: "pyramide", couleur: coul, etages: [parse_code(c) for c in *codes]}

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

-- V est-il à la portée régulière exacte d'une pièce de forme `forme` en (x0,y0) ?
atteint_regulier = (c, x0, y0, forme, x1, y1) ->
  for o in *REG[forme]
    if x0 + o[1] == x1 and y0 + o[2] == y1
      return chemin_libre c, x0, y0, x1, y1
  false

-- Nombre de cases vides entre deux pièces alignées, nil si non alignées ou
-- si une case intermédiaire est occupée.
distance_alignee = (c, x0, y0, x1, y1) ->
  dx = x1 - x0
  dy = y1 - y0
  return nil if dx == 0 and dy == 0
  return nil unless dx == 0 or dy == 0 or abs(dx) == abs(dy)
  sx = signe dx
  sy = signe dy
  x, y = x0 + sx, y0 + sy
  n = 0
  while x != x1 or y != y1
    return nil if c[idx(x, y)]
    n += 1
    x += sx
    y += sy
  n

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

-- Capture d'une unité simple attaquante sur une valeur de victime.
attaque_unite = (c, x0, y0, aforme, aval, x1, y1, vval) ->
  if aval == vval and atteint_regulier(c, x0, y0, aforme, x1, y1)
    return true
  d = distance_alignee c, x0, y0, x1, y1
  if d and d >= 1
    return true if aval * d == vval or vval * d == aval
    return true if est_puissance_relation aval, vval, d
  false

-- Embûche / progression : u (unité) et q (unité alliée) chacune à portée
-- régulière de la victime de valeur vval.
attaque_paire = (c, u, q, x1, y1, vval) ->
  return false unless atteint_regulier c, u.x, u.y, u.forme, x1, y1
  return false unless atteint_regulier c, q.x, q.y, q.forme, x1, y1
  valide_paire u.valeur, q.valeur, vval

victime_capturable = (c, units_m, allies, vx, vy, vval) ->
  for u in *units_m
    return true if attaque_unite c, u.x, u.y, u.forme, u.valeur, vx, vy, vval
    for q in *allies
      return true if attaque_paire c, u, q, vx, vy, vval
  false

combinaisons = (choix, k, courant, res) ->
  if k > #choix
    res[#res + 1] = [x for x in *courant]
    return
  for opt in *choix[k]
    courant[#courant + 1] = opt
    combinaisons choix, k + 1, courant, res
    courant[#courant] = nil

-- Liste des combinaisons de victimes (chaque combinaison = un coup distinct).
resolutions_capture = (c, mx, my, piece, ennemis, allies) ->
  units_m = [{forme: u.forme, valeur: u.valeur, x: mx, y: my} for u in *unites(piece)]
  choix = {}
  for en in *ennemis
    v = en.p
    vx, vy = en.x, en.y
    opts = {}
    if v.forme == "pyramide"
      if victime_capturable c, units_m, allies, vx, vy, valeur_piece(v)
        opts[#opts + 1] = {pos: {vx, vy}, etage: nil}
      for k, e in ipairs v.etages
        if victime_capturable c, units_m, allies, vx, vy, e.valeur
          opts[#opts + 1] = {pos: {vx, vy}, etage: k}
    else
      if victime_capturable c, units_m, allies, vx, vy, v.valeur
        opts[#opts + 1] = {pos: {vx, vy}, etage: nil}
    if #opts > 0
      choix[#choix + 1] = opts
  combos = {}
  combinaisons choix, 1, {}, combos
  combos

destinations_piece = (c, x, y, piece) ->
  res = {}
  vus = {}
  for u in *unites(piece)
    for o in *REG[u.forme]
      nx = x + o[1]
      ny = y + o[2]
      i = idx(nx, ny)
      if dans(nx, ny) and not c[i] and not vus[i] and chemin_libre(c, x, y, nx, ny)
        vus[i] = true
        res[#res + 1] = {nx, ny, regulier: true}
  for u in *unites(piece)
    for o in *IRR[u.forme]
      nx = x + o[1]
      ny = y + o[2]
      i = idx(nx, ny)
      if dans(nx, ny) and not c[i] and not vus[i]
        vus[i] = true
        res[#res + 1] = {nx, ny, regulier: false}
  res

mouvements_piece = (c, x, y, piece, ennemis, allies) ->
  res = {}
  i0 = idx(x, y)
  for d in *destinations_piece c, x, y, piece
    if d.regulier
      i1 = idx(d[1], d[2])
      c[i0] = nil
      c[i1] = piece
      combos = resolutions_capture c, d[1], d[2], piece, ennemis, allies
      c[i1] = nil
      c[i0] = piece
      for combo in *combos
        res[#res + 1] = {type: "mouvement", depart: {x, y}, arrivee: {d[1], d[2]}, victimes: combo, choix: {}}
    else
      res[#res + 1] = {type: "mouvement", depart: {x, y}, arrivee: {d[1], d[2]}, victimes: {}, choix: {}}
  res

etat_vide = ->
  {cols: COLS, rows: ROWS, c: {}, trait: NOIR, pile: {}, h1: 0, h2: 0,
   reserve: {[BLANC]: {}, [NOIR]: {}}, victoires: {}, nul_apres: 100}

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
    j.victoires = opts.victoires or {}
    j.nul_apres = opts.nul_apres or 100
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

    hachage: => @h1, @h2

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
        @_reserve_ajouter @trait, {forme: stage.forme, couleur: stage.couleur, valeur: stage.valeur}, e
        e.rev[#e.rev + 1] = {kind: "etage", i: i, p: p, k: v.etage, stage: stage}
        if #p.etages == 0
          @c[i] = nil
        else
          newid = id_piece p
          @h1 = bxor @h1, Z[i][newid][1]
          @h2 = bxor @h2, Z[i][newid][2]
      else
        @_reserve_ajouter @trait, p, e
        @_set i, nil, e

    _a_un_mouvement: (i, p) =>
      x, y = XI[i], YI[i]
      for u in *unites(p)
        for o in *REG[u.forme]
          nx = x + o[1]
          ny = y + o[2]
          if dans(nx, ny) and not @c[idx(nx, ny)] and chemin_libre(@c, x, y, nx, ny)
            return true
      for u in *unites(p)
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
        p = @c[i]
        @_reserve_ajouter @trait, p, e
        @_set i, nil, e

    jouer: (coup) =>
      e = {oldtrait: @trait, rev: {}, oldh1: @h1, oldh2: @h2}
      insert @pile, e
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
        @_encerclement e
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
      for i = 1, NCASES
        p = @c[i]
        if p and p.couleur == 3 - @trait
          ennemis_all[#ennemis_all + 1] = {i: i, x: XI[i], y: YI[i], p: p}
      for i = 1, NCASES
        p = @c[i]
        if p and p.couleur == @trait
          ox, oy = XI[i], YI[i]
          allies = {}
          for k = 1, NCASES
            q = @c[k]
            if q and q.couleur == @trait and k != i
              for u in *unites(q)
                allies[#allies + 1] = {forme: u.forme, valeur: u.valeur, x: XI[k], y: YI[k]}
          for m in *mouvements_piece(@c, ox, oy, p, ennemis_all, allies)
            res[#res + 1] = m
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

    fin: =>
      return 0 if #@coups! == 0
      nil

    vainqueur: =>
      return "nul" if #@coups! == 0
      nil

    raison_fin: =>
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

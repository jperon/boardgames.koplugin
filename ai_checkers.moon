-- ai_checkers.moon
-- Adaptateur dames 8x8 (américaines) pour search.moon, en BITBOARDS.
--
-- Représentation : 32 cases jouables (cases sombres, x+y impair) = 1 bit
-- dans un entier 32 bits du module bit ; quatre bitboards : @pb pions
-- blancs (code 1), @nb pions noirs (2), @db dames blanches (3),
-- @dn dames noires (4). Index du bit : b = 4*(y-1) + (x-1)//2, croissant
-- dans le même ordre que idx = (y-1)*8+x : balayer les bits de LSB à MSB
-- reproduit le balayage y,x de l'oracle. Les déplacements diagonaux sont
-- des décalages par masques (4 sens, masques précalculés et vérifiés).
--
-- DÉLÉGATION à ai_checkers_10.moon (implémentation en tables) : test
-- d'égalité stricte à 8, refait à chaque point d'entrée de l'API.
--   * `nouveau opts` : bitboards si `opts.taille == 8` ; sinon
--     `AiCheckers10.nouveau opts`, y compris quand `opts` ou `opts.taille`
--     manque puisque le défaut des deux modules est 10.
--   * `depuis_jeu eng` : bitboards si `eng.board_size == 8` ; sinon
--     `AiCheckers10.depuis_jeu eng` (qui relit `eng.board_size`).
-- Le 10x10 international (Dames, en production) et toutes les autres tailles
-- sont donc servis par ai_checkers_10.moon ; l'API des deux modules est
-- identique et test/ai_checkers_ref.moon est l'oracle gelé des deux.
--
-- Règles identiques à l'oracle (test/ai_checkers_ref.moon) et à
-- bg_checkers.moon (ex-checkers.moon, module de règles du jeu) : capture
-- obligatoire,
-- prises multiples (la pièce continue tant qu'une prise est possible),
-- promotion seulement en fin de tour, pion qui ne capture qu'en avant,
-- dame non volante (la volante n'existe qu'en 10x10). REGLE DE LA QUANTITE
-- (captures_completes) : seules les rafles capturant le plus grand nombre de
-- pièces sont retenues. RETRAIT DIFFERE : les pièces prises restent sur le
-- damier (st[8]) et bloquent jusqu'à la fin de la rafle.
--
-- Aucune allocation de table dans jouer/annuler/coups : les coups sortent
-- d'un pool d'objets avec discipline de curseur (sauvegardée par jouer,
-- restaurée par annuler : la liste vivante d'un nœud n'est jamais
-- recyclée pendant que ses fils tournent) ; la pile d'annulation est un
-- tableau plat réutilisé (entête + paires case/ancien code pour @c).
import band, bor, bxor, bnot, lshift, rshift from require "bit"
Zobrist = require "zobrist"
AiCheckers10 = require "ai_checkers_10"

MAT = 1000000

step_UL = (b) -> bor rshift(band(b, 0x0F0F0F00), 4), rshift(band(b, 0xE0E0E0E0), 5)
step_UR = (b) -> bor rshift(band(b, 0x07070700), 3), rshift(band(b, 0xF0F0F0F0), 4)
step_DL = (b) -> bor lshift(band(b, 0x0F0F0F0F), 4), lshift(band(b, 0x00E0E0E0), 3)
step_DR = (b) -> bor lshift(band(b, 0x07070707), 5), lshift(band(b, 0x00F0F0F0), 4)
STEPS = {step_UL, step_UR, step_DL, step_DR}
DIRS = {{1, 2}, {3, 4}, {1, 2, 3, 4}, {1, 2, 3, 4}}

POW, XS, YS, BIT_OF = {}, {}, {}, {}
WPV, BPV, KV = {}, {}, {}
NB = {{}, {}, {}, {}}
NB2 = {{}, {}, {}, {}}
PC16, CTZ16 = {}, {}

ctz = (v) ->
  t = band v, 0xFFFF
  if t != 0
    CTZ16[t]
  else
    16 + CTZ16[rshift(v, 16)]

popcount = (b) -> PC16[band(b, 0xFFFF)] + PC16[rshift(b, 16)]

init = ->
  PC16[0] = 0
  CTZ16[0] = 0
  for i = 1, 65535
    PC16[i] = PC16[rshift(i, 1)] + band(i, 1)
    CTZ16[i] = if band(i, 1) == 1 then 0 else CTZ16[rshift(i, 1)] + 1
  for b = 0, 31
    POW[b + 1] = lshift 1, b
    s = rshift b, 2
    c = band b, 3
    x = if s % 2 == 0 then 2 * c + 2 else 2 * c + 1
    y = s + 1
    XS[b + 1] = x
    YS[b + 1] = y
    BIT_OF[8 * s + x] = b
    centre = if math.abs(x - 4) <= 1 and math.abs(y - 4) <= 1 then 4 else 0
    WPV[b + 1] = 100 + 2 * (8 - y) + centre + (if y == 8 then 5 else 0)
    BPV[b + 1] = 100 + 2 * (y - 1) + centre + (if y == 1 then 5 else 0)
    KV[b + 1] = 300 + centre
  for y = 1, 8
    for x = 1, 8
      BIT_OF[8 * (y - 1) + x] = -1 if (x + y) % 2 == 0
  for d = 1, 4
    fn = STEPS[d]
    nb, nb2 = NB[d], NB2[d]
    for b = 0, 31
      n1 = fn POW[b + 1]
      if n1 == 0
        nb[b + 1] = -1
        nb2[b + 1] = -1
      else
        i1 = ctz n1
        nb[b + 1] = i1
        n2 = fn POW[i1 + 1]
        nb2[b + 1] = if n2 == 0 then -1 else ctz(n2)

init!

cle_cache = {}
cles = (n) ->
  t = cle_cache[n]
  unless t
    t = {pieces: Zobrist.table(n * n, 4), trait: Zobrist.table(1, 2)[1]}
    cle_cache[n] = t
  t

poser = (j, i, code) ->
  anc = j.c[i]
  return if anc == code
  z = j.Z.pieces[i]
  p = POW[BIT_OF[i] + 1]
  m = bnot p
  if anc != 0
    j.h1 = bxor j.h1, z[anc][1]
    j.h2 = bxor j.h2, z[anc][2]
    if anc == 1
      j.pb = band j.pb, m
    elseif anc == 2
      j.nb = band j.nb, m
    elseif anc == 3
      j.db = band j.db, m
    else
      j.dn = band j.dn, m
  if code != 0
    j.h1 = bxor j.h1, z[code][1]
    j.h2 = bxor j.h2, z[code][2]
    if code == 1
      j.pb = bor j.pb, p
    elseif code == 2
      j.nb = bor j.nb, p
    elseif code == 3
      j.db = bor j.db, p
    else
      j.dn = bor j.dn, p
  j.c[i] = code
  j.nm += 1
  j.undo[j.mb + 8 + 2 * j.nm] = i
  j.undo[j.mb + 9 + 2 * j.nm] = anc

sauts_comptes = (st, b, code) ->
  k = 0
  for d in *DIRS[code]
    n1 = NB[d][b + 1]
    if n1 >= 0 and band(st[7], POW[n1 + 1]) != 0 and band(st[8], POW[n1 + 1]) == 0
      n2 = NB2[d][b + 1]
      if n2 >= 0 and band(st[5], POW[n2 + 1]) == 0 and band(st[8], POW[n2 + 1]) == 0
        k += 1
  k

saut_ieme = (st, b, code, i) ->
  k = 0
  for d in *DIRS[code]
    n1 = NB[d][b + 1]
    if n1 >= 0 and band(st[7], POW[n1 + 1]) != 0 and band(st[8], POW[n1 + 1]) == 0
      n2 = NB2[d][b + 1]
      if n2 >= 0 and band(st[5], POW[n2 + 1]) == 0 and band(st[8], POW[n2 + 1]) == 0
        k += 1
        return d, n1, n2 if k == i
  nil, nil, nil

AiCheckers = {}
AiCheckers.MAT = MAT
AiCheckers.__index = AiCheckers

AiCheckers.nouveau = (opts) ->
  taille = (opts and opts.taille) or 10
  return AiCheckers10.nouveau opts unless taille == 8
  j = {
    N: 8
    recule: false
    volante: false
    c: {}
    pb: 0
    nb: 0
    db: 0
    dn: 0
    trait: 1
    undo: {}
    sp: 0
    bstack: {}
    bt: 0
    mb: 0
    nm: 0
    pool: {}
    listes: {}
    cur: 0
    h1: 0
    h2: 0
    Z: cles(8)
    st: {}
    chm: {}
    prs: {}
    chm_n: 0
    debut: 0
  }
  for i = 1, 64
    j.c[i] = 0
  for y = 1, 3
    for x = 1, 8
      if (x + y) % 2 == 1
        i = 8 * (y - 1) + x
        j.c[i] = 2
        j.nb = bor j.nb, POW[BIT_OF[i] + 1]
  for y = 6, 8
    for x = 1, 8
      if (x + y) % 2 == 1
        i = 8 * (y - 1) + x
        j.c[i] = 1
        j.pb = bor j.pb, POW[BIT_OF[i] + 1]
  setmetatable j, AiCheckers
  j\recalculer_hachage!
  j

AiCheckers.depuis_jeu = (eng) ->
  n = eng.board_size
  return AiCheckers10.depuis_jeu eng unless n == 8
  j = AiCheckers.nouveau taille: 8
  j.pb, j.nb, j.db, j.dn = 0, 0, 0, 0
  for y = 1, n
    for x = 1, n
      p = eng.board[y][x]
      code = (p and p\type!) or 0
      i = 8 * (y - 1) + x
      j.c[i] = code
      if code != 0
        qb = POW[BIT_OF[i] + 1]
        if code == 1
          j.pb = bor j.pb, qb
        elseif code == 2
          j.nb = bor j.nb, qb
        elseif code == 3
          j.db = bor j.db, qb
        else
          j.dn = bor j.dn, qb
  j.trait = eng.turn
  j\recalculer_hachage!
  j

AiCheckers.recalculer_hachage = =>
  z = @Z
  h1, h2 = 0, 0
  for i = 1, 64
    code = @c[i]
    if code != 0
      h1 = bxor h1, z.pieces[i][code][1]
      h2 = bxor h2, z.pieces[i][code][2]
  h1 = bxor h1, z.trait[@trait][1]
  h2 = bxor h2, z.trait[@trait][2]
  @h1, @h2 = h1, h2

AiCheckers.jouer = (coup) =>
  u = @undo
  base = @sp
  @bt += 1
  @bstack[@bt] = base
  u[base + 1] = @trait
  u[base + 2] = @h1
  u[base + 3] = @h2
  u[base + 4] = @pb
  u[base + 5] = @nb
  u[base + 6] = @db
  u[base + 7] = @dn
  u[base + 8] = @cur
  @mb = base
  @nm = 0
  x, y = coup.depart[1], coup.depart[2]
  code = @c[8 * (y - 1) + x]
  for i, hop in ipairs coup.chemin
    poser @, 8 * (y - 1) + x, 0
    prise = coup.prises[i]
    if prise
      poser @, 8 * (prise[2] - 1) + prise[1], 0
    poser @, 8 * (hop[2] - 1) + hop[1], code
    x, y = hop[1], hop[2]
  if code == 1 or code == 2
    rangee = (code == 1) and 1 or @N
    if y == rangee
      poser @, 8 * (y - 1) + x, (code == 1) and 3 or 4
  u[base + 9] = @nm
  @sp = base + 10 + 2 * @nm
  ancien = @trait
  @trait = 3 - @trait
  t = @Z.trait
  @h1 = bxor bxor(@h1, t[ancien][1]), t[@trait][1]
  @h2 = bxor bxor(@h2, t[ancien][2]), t[@trait][2]

AiCheckers.annuler = =>
  base = @bstack[@bt]
  @bt -= 1
  u = @undo
  @trait = u[base + 1]
  @h1 = u[base + 2]
  @h2 = u[base + 3]
  @pb = u[base + 4]
  @nb = u[base + 5]
  @db = u[base + 6]
  @dn = u[base + 7]
  @cur = u[base + 8]
  n = u[base + 9]
  for k = n, 1, -1
    @c[u[base + 8 + 2 * k]] = u[base + 9 + 2 * k]
  @sp = base

AiCheckers.prendre_coup = =>
  @cur += 1
  m = @pool[@cur]
  unless m
    m = {depart: {0, 0}, chemin: {}, prises: {}, nch: 0, npr: 0}
    @pool[@cur] = m
  m

AiCheckers.prendre_liste = =>
  @cur += 1
  l = @listes[@cur]
  unless l
    l = {}
    @listes[@cur] = l
  for k = #l, 1, -1
    l[k] = nil
  l

AiCheckers.emettre = (res) =>
  n = @chm_n
  m = @prendre_coup!
  m.depart[1] = XS[@debut + 1]
  m.depart[2] = YS[@debut + 1]
  for k = 1, n
    e = m.chemin[k]
    unless e
      e = {0, 0}
      m.chemin[k] = e
    e[1] = XS[@chm[k] + 1]
    e[2] = YS[@chm[k] + 1]
    ep = m.prises[k]
    unless ep
      ep = {0, 0}
      m.prises[k] = ep
    ep[1] = XS[@prs[k] + 1]
    ep[2] = YS[@prs[k] + 1]
  for k = n + 1, m.nch
    m.chemin[k] = nil
  for k = n + 1, m.npr
    m.prises[k] = nil
  m.nch = n
  m.npr = n
  res[#res + 1] = m

AiCheckers._chaine = (st, b, code, res) =>
  k = sauts_comptes st, b, code
  if k == 0
    @emettre res
    return
  for i = 1, k
    d, n1, n2 = saut_ieme st, b, code, i
    @chm_n += 1
    @chm[@chm_n] = n2
    @prs[@chm_n] = n1
    pf = POW[b + 1]
    pt = POW[n2 + 1]
    pq = POW[n1 + 1]
    mf = bnot pf
    mq = bnot pq
    st[code] = band st[code], mf
    st[5] = band st[5], mf
    st[6] = band st[6], mf
    -- La pièce prise n'est PAS retirée du damier (retrait différé) : elle
    -- reste bloquante. On la marque dans st[8] pour interdire une reprise.
    st[8] = bor st[8], pq
    st[code] = bor st[code], pt
    st[5] = bor st[5], pt
    st[6] = bor st[6], pt
    @_chaine st, n2, code, res
    mt = bnot pt
    st[code] = band st[code], mt
    st[5] = band st[5], mt
    st[6] = band st[6], mt
    st[8] = band st[8], mq
    st[code] = bor st[code], pf
    st[5] = bor st[5], pf
    st[6] = bor st[6], pf
    @chm_n -= 1

AiCheckers.captures_existent = =>
  occ = bor bor(@pb, @nb), bor(@db, @dn)
  empty = bnot occ
  if @trait == 1
    en = bor @nb, @dn
    av = bor @pb, @db
    t = band step_UL(av), en
    return true if band(step_UL(t), empty) != 0
    t = band step_UR(av), en
    return true if band(step_UR(t), empty) != 0
    t = band step_DL(@db), en
    return true if band(step_DL(t), empty) != 0
    t = band step_DR(@db), en
    return true if band(step_DR(t), empty) != 0
  else
    en = bor @pb, @db
    av = bor @nb, @dn
    t = band step_UL(@dn), en
    return true if band(step_UL(t), empty) != 0
    t = band step_UR(@dn), en
    return true if band(step_UR(t), empty) != 0
    t = band step_DL(av), en
    return true if band(step_DL(t), empty) != 0
    t = band step_DR(av), en
    return true if band(step_DR(t), empty) != 0
  false

AiCheckers.captures_completes = =>
  res = @prendre_liste!
  return res unless @captures_existent!
  st = @st
  st[1], st[2], st[3], st[4] = @pb, @nb, @db, @dn
  st[5] = bor bor(@pb, @nb), bor(@db, @dn)
  st[6] = if @trait == 1 then bor(@pb, @db) else bor(@nb, @dn)
  st[7] = if @trait == 1 then bor(@nb, @dn) else bor(@pb, @db)
  -- st[8] : pièces déjà prises pendant la rafle en cours ; elles restent sur
  -- le damier (bloquantes) jusqu'à la fin de la rafle.
  st[8] = 0
  blanc = @trait == 1
  own = st[6]
  while own != 0
    l = band own, -own
    own = band own, own - 1
    code = if blanc
      (band(st[1], l) != 0) and 1 or 3
    else
      (band(st[2], l) != 0) and 2 or 4
    b = ctz l
    if sauts_comptes(st, b, code) > 0
      @debut = b
      @chm_n = 0
      @_chaine st, b, code, res
  -- Règle de la quantité : ne garder que les rafles capturant le plus grand
  -- nombre de pièces (une dame compte pour une pièce, comme un pion).
  -- Filtrage EN PLACE : aucune table allouée.
  if #res > 0
    maxn = 0
    for m in *res
      maxn = math.max(maxn, m.npr)
    lu = 0
    for m in *res
      if m.npr == maxn
        lu += 1
        res[lu] = m
    for k = #res, lu + 1, -1
      res[k] = nil
  res

AiCheckers.coups_tactiques = => @captures_completes!

AiCheckers.coups = =>
  res = @captures_completes!
  return res if #res > 0
  occ = bor bor(@pb, @nb), bor(@db, @dn)
  blanc = @trait == 1
  own = if blanc then bor(@pb, @db) else bor(@nb, @dn)
  while own != 0
    l = band own, -own
    own = band own, own - 1
    code = if blanc
      (band(@pb, l) != 0) and 1 or 3
    else
      (band(@nb, l) != 0) and 2 or 4
    b = ctz l
    for d in *DIRS[code]
      n1 = NB[d][b + 1]
      if n1 >= 0 and band(occ, POW[n1 + 1]) == 0
        m = @prendre_coup!
        m.depart[1] = XS[b + 1]
        m.depart[2] = YS[b + 1]
        e = m.chemin[1]
        unless e
          e = {0, 0}
          m.chemin[1] = e
        e[1] = XS[n1 + 1]
        e[2] = YS[n1 + 1]
        for k = 2, m.nch
          m.chemin[k] = nil
        for k = 1, m.npr
          m.prises[k] = nil
        m.nch = 1
        m.npr = 0
        res[#res + 1] = m
  res

AiCheckers.fin = =>
  return -MAT unless @captures_existent! or @mobilite(@trait) > 0
  nil

AiCheckers.mobilite = (joueur) =>
  occ = bor bor(@pb, @nb), bor(@db, @dn)
  empty = bnot occ
  k = 0
  if joueur == 1
    p = @pb
    k = popcount(band(step_UL(p), empty)) + popcount(band(step_UR(p), empty))
    d = @db
    k += popcount(band(step_UL(d), empty))
    k += popcount(band(step_UR(d), empty))
    k += popcount(band(step_DL(d), empty))
    k += popcount(band(step_DR(d), empty))
  else
    p = @nb
    k = popcount(band(step_DL(p), empty)) + popcount(band(step_DR(p), empty))
    d = @dn
    k += popcount(band(step_UL(d), empty))
    k += popcount(band(step_UR(d), empty))
    k += popcount(band(step_DL(d), empty))
    k += popcount(band(step_DR(d), empty))
  k

AiCheckers.evaluer = =>
  sc = 0
  bb = @pb
  while bb != 0
    l = band bb, -bb
    sc += WPV[ctz(l) + 1]
    bb = band bb, bb - 1
  bb = @nb
  while bb != 0
    l = band bb, -bb
    sc -= BPV[ctz(l) + 1]
    bb = band bb, bb - 1
  bb = @db
  while bb != 0
    l = band bb, -bb
    sc += KV[ctz(l) + 1]
    bb = band bb, bb - 1
  bb = @dn
  while bb != 0
    l = band bb, -bb
    sc -= KV[ctz(l) + 1]
    bb = band bb, bb - 1
  sc += 2 * (@mobilite 1) - 2 * (@mobilite 2)
  if @trait == 1 then sc else -sc

AiCheckers.hachage = => @h1, @h2

AiCheckers.ordre = (coup) => 100 * #coup.prises

AiCheckers.vers_clics = (coup) =>
  clics = {coup.depart}
  for p in *coup.chemin
    clics[#clics + 1] = p
  clics

AiCheckers

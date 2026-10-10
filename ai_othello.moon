-- Adaptateur othello pour le moteur de recherche commun (bg_search.moon),
-- representation en BITBOARDS (deux entiers de 32 bits : moitie basse = cases
-- 1..32, moitie haute = cases 33..64).
--
-- Memes regles et MEME API que l'oracle test/ai_othello_ref.moon (copie de
-- l'ancien adaptateur) :
--   - codage de coup : entier (y-1)*8 + x (1..64), passe = 0 ;
--   - position initiale / joueur au trait, validation 8 directions, pose +
--     retournement, passe, fin! = MAT / -MAT / 0 selon l'ecart de pions ;
--   - evaluer! numeriquement identique a l'oracle (memes poids positionnels,
--     mobilite 10 x (mes - mes_adv), coins 500).
-- Generation des coups par remplissage de 7 cases (dumb7fill) sur des
-- decalages masques par bords ; retournements par rayon ; clair/sombre
-- decompte par popcount, enumeration des bits par table ctz par octet.
--
-- Le module othello est un singleton cote UI : cet adaptateur travaille sur sa
-- propre representation, convertie depuis un plateau 8x8.
import band, bor, bxor, bnot, lshift, rshift from require "bit"
Zobrist = require "zobrist"
import floor from math

MAT = 1000000
-- Zobrist aplati : ZH1/ZH2[(i-1)*2 + v] pour la case i et le pion v.
ZT = Zobrist.table 64, 2
ZH1, ZH2 = {}, {}
for i = 1, 64
  for v = 1, 2
    ZH1[(i - 1) * 2 + v] = ZT[i][v][1]
    ZH2[(i - 1) * 2 + v] = ZT[i][v][2]

XI, YI = {}, {}
for i = 1, 64
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1

-- Bit de chaque case dans sa moitie (l'autre vaut 0).
BITL, BITH = {}, {}
for i = 1, 64
  if i <= 32
    BITL[i] = lshift 1, i - 1
    BITH[i] = 0
  else
    BITL[i] = 0
    BITH[i] = lshift 1, i - 33

-- Table de popcount par octet ; table ctz par octet (plus bas bit a 1, 0..7).
POP, CTZ = {}, {}
for b = 0, 255
  n, x = 0, b
  while x > 0
    n += band x, 1
    x = rshift x, 1
  POP[b] = n
  if b > 0
    x = b
    c = 0
    while band(x, 1) == 0
      x = rshift x, 1
      c += 1
    CTZ[b] = c

pop32 = (w) ->
  POP[band(w, 0xff)] + POP[band(rshift(w, 8), 0xff)] +
    POP[band(rshift(w, 16), 0xff)] + POP[band(rshift(w, 24), 0xff)]

-- Position (0..31) du plus bas bit a 1 de w (w ~= 0).
idx32 = (w) ->
  b = band w, 0xff
  if b != 0
    CTZ[b]
  else
    b = band rshift(w, 8), 0xff
    if b != 0
      8 + CTZ[b]
    else
      b = band rshift(w, 16), 0xff
      if b != 0
        16 + CTZ[b]
      else
        24 + CTZ[band(rshift(w, 24), 0xff)]

-- Directions (indices 1..8) : E W N S NE NW SE SW.
-- DIRK : decalage du bit (positif = vers les indices croissants).
-- DIRM : masque de bord applique apres un decalage de k (colonne 1 si la
-- direction avance vers la droite, colonne 8 sinon) ; -1 = verticale.
DIRK = {1, -1, -8, 8, -7, -9, 9, 7}
HSIGN = {1, -1, 0, 0, 1, -1, 1, -1}
DIRM = {}
for d = 1, 8
  if HSIGN[d] == 0
    DIRM[d] = -1
  elseif HSIGN[d] > 0
    DIRM[d] = band(0xFE * 0x01010101, -1)
  else
    DIRM[d] = band(0x7F * 0x01010101, -1)

-- Decalage du bitboard (lo, hi) de k bits (|k| <= 63), masque par bords.
gl = (lo, hi, k, ml, mh) ->
  if k > 0
    if k < 32
      band(lshift(lo, k), ml), band(bor(lshift(hi, k), rshift(lo, 32 - k)), mh)
    else
      0, band(lshift(lo, k - 32), mh)
  elseif k < 0
    kk = -k
    if kk < 32
      band(bor(rshift(lo, kk), lshift(hi, 32 - kk)), ml), band(rshift(hi, kk), mh)
    else
      band(rshift(hi, kk - 32), ml), 0
  else
    band(lo, ml), band(hi, mh)

-- Bitboards (P, O) du joueur au trait, a partir des deux camps.
parts = (trait, b1_lo, b1_hi, b2_lo, b2_hi) ->
  if trait == 1
    b1_lo, b1_hi, b2_lo, b2_hi
  else
    b2_lo, b2_hi, b1_lo, b1_hi

-- Bitboard des cases ou P peut jouer (remplissage 7 cases, 8 directions).
gen_coups = (Plo, Phi, Olo, Ohi) ->
  e_lo, e_hi = bnot(bor(Plo, Olo)), bnot(bor(Phi, Ohi))
  mo_lo, mo_hi = 0, 0
  for d = 1, 8
    k, m = DIRK[d], DIRM[d]
    x_lo, x_hi, f_lo, f_hi = 0, 0, 0, 0
    if k > 0
      x_lo = band(lshift(Plo, k), m)
      x_hi = band(bor(lshift(Phi, k), rshift(Plo, 32 - k)), m)
    else
      kk = -k
      x_lo = band(bor(rshift(Plo, kk), lshift(Phi, 32 - kk)), m)
      x_hi = band(rshift(Phi, kk), m)
    x_lo, x_hi = band(x_lo, Olo), band(x_hi, Ohi)
    if k > 0
      for _ = 1, 5
        n_lo = band(lshift(x_lo, k), m)
        n_hi = band(bor(lshift(x_hi, k), rshift(x_lo, 32 - k)), m)
        g_lo = band(band(n_lo, Olo), bnot(x_lo))
        g_hi = band(band(n_hi, Ohi), bnot(x_hi))
        break if g_lo == 0 and g_hi == 0
        x_lo = bor x_lo, g_lo
        x_hi = bor x_hi, g_hi
      f_lo = band(lshift(x_lo, k), m)
      f_hi = band(bor(lshift(x_hi, k), rshift(x_lo, 32 - k)), m)
    else
      kk = -k
      for _ = 1, 5
        n_lo = band(bor(rshift(x_lo, kk), lshift(x_hi, 32 - kk)), m)
        n_hi = band(rshift(x_hi, kk), m)
        g_lo = band(band(n_lo, Olo), bnot(x_lo))
        g_hi = band(band(n_hi, Ohi), bnot(x_hi))
        break if g_lo == 0 and g_hi == 0
        x_lo = bor x_lo, g_lo
        x_hi = bor x_hi, g_hi
      f_lo = band(bor(rshift(x_lo, kk), lshift(x_hi, 32 - kk)), m)
      f_hi = band(rshift(x_hi, kk), m)
    mo_lo = bor mo_lo, band(f_lo, e_lo)
    mo_hi = bor mo_hi, band(f_hi, e_hi)
  mo_lo, mo_hi

-- Bitboard des pions retournes en posant le pion unique (m_lo, m_hi).
retourne = (m_lo, m_hi, Plo, Phi, Olo, Ohi) ->
  fl_lo, fl_hi = 0, 0
  for d = 1, 8
    k, m = DIRK[d], DIRM[d]
    c_lo, c_hi = gl m_lo, m_hi, k, m, m
    c_lo, c_hi = band(c_lo, Olo), band(c_hi, Ohi)
    if c_lo != 0 or c_hi != 0
      f_lo, f_hi = c_lo, c_hi
      while true
        n_lo, n_hi = gl f_lo, f_hi, k, m, m
        n_lo, n_hi = band(n_lo, Olo), band(n_hi, Ohi)
        break if n_lo == 0 and n_hi == 0
        c_lo, c_hi = bor(c_lo, n_lo), bor(c_hi, n_hi)
        f_lo, f_hi = n_lo, n_hi
      t_lo, t_hi = gl c_lo, c_hi, k, m, m
      if band(t_lo, Plo) != 0 or band(t_hi, Phi) != 0
        fl_lo, fl_hi = bor(fl_lo, c_lo), bor(fl_hi, c_hi)
  fl_lo, fl_hi

-- Poids positionnels (identiques a l'oracle).
POIDS = {
  {100, -10,  10,  10,  10,  10, -10, 100}
  {-10, -25,  -1,  -1,  -1,  -1, -25, -10}
  { 10,  -1,   1,   1,   1,   1,  -1,  10}
  { 10,  -1,   1,   1,   1,   1,  -1,  10}
  { 10,  -1,   1,   1,   1,   1,  -1,  10}
  { 10,  -1,   1,   1,   1,   1,  -1,  10}
  {-10, -25,  -1,  -1,  -1,  -1, -25, -10}
  {100, -10,  10,  10,  10,  10, -10, 100}
}
POIDS_I = {}
for y = 1, 8
  for x = 1, 8
    POIDS_I[(y - 1) * 8 + x] = POIDS[y][x]

-- Classes de poids -> masques (lo, hi), pour l'evaluation par popcount.
CLS = {}
CLS_MAP = {}
for i = 1, 64
  v = POIDS_I[i]
  row = CLS_MAP[v]
  unless row
    row = {v, 0, 0}
    CLS_MAP[v] = row
    CLS[#CLS + 1] = row
  if i <= 32
    row[2] = bor row[2], lshift(1, i - 1)
  else
    row[3] = bor row[3], lshift(1, i - 33)

CORNERS = {1, 8, 57, 64}
COR_LO, COR_HI = 0, 0
for i in *CORNERS
  if i <= 32
    COR_LO = bor COR_LO, lshift(1, i - 1)
  else
    COR_HI = bor COR_HI, lshift(1, i - 33)

with {}
  .MAT = MAT
  .depuis_plateau = (plateau, joueur) ->
    error "joueur invalide #{joueur}" if joueur != 1 and joueur != 2
    j = {c: {}, trait: joueur, pile: 0, h1: 0, h2: 0, n: {0, 0}
         b1_lo: 0, b1_hi: 0, b2_lo: 0, b2_hi: 0
         hflips: {}, hflips_n: 0, hcase: {}, hpas: {}, hoff: {}, hn: {}
         hpose_lo: {}, hpose_hi: {}, hfl_lo: {}, hfl_hi: {}
         hdh1: {}, hdh2: {}, cbuf: {}, cbuflen: {}}
    for y = 1, 8
      for x = 1, 8
        i = (y - 1) * 8 + x
        v = plateau[y][x]
        j.c[i] = v
        if v > 0
          j.n[v] += 1
          if i <= 32
            if v == 1
              j.b1_lo = bor j.b1_lo, lshift(1, i - 1)
            else
              j.b2_lo = bor j.b2_lo, lshift(1, i - 1)
          else
            if v == 1
              j.b1_hi = bor j.b1_hi, lshift(1, i - 33)
            else
              j.b2_hi = bor j.b2_hi, lshift(1, i - 33)
          j.h1 = bxor j.h1, ZH1[(i - 1) * 2 + v]
          j.h2 = bxor j.h2, ZH2[(i - 1) * 2 + v]
    setmetatable j, __index: .methodes
    j

  .methodes =
    vers_xy: (coup) =>
      return nil if coup == 0
      XI[coup], YI[coup]

    _valide: => @ch1 == @h1 and @ch2 == @h2 and @ctrait == @trait

    _remplir: =>
      @ch1, @ch2, @ctrait = @h1, @h2, @trait
      Plo, Phi, Olo, Ohi = parts @trait, @b1_lo, @b1_hi, @b2_lo, @b2_hi
      mo_lo, mo_hi = gen_coups Plo, Phi, Olo, Ohi
      @cm_lo, @cm_hi = mo_lo, mo_hi
      @cnn = pop32(mo_lo) + pop32(mo_hi)
      @ccoups = nil
      @cnn_adv = nil

    _lister: =>
      di = @pile + 1
      buf = @cbuf[di]
      unless buf
        buf = {}
        @cbuf[di] = buf
      old = @cbuflen[di] or 0
      n = 0
      w = @cm_lo
      while w != 0
        n += 1
        buf[n] = idx32(w) + 1
        w = band w, w - 1
      w = @cm_hi
      while w != 0
        n += 1
        buf[n] = idx32(w) + 33
        w = band w, w - 1
      for j = n + 1, old
        buf[j] = nil
      @cbuflen[di] = n
      @ccoups = buf
      buf

    _compter_adv: =>
      @_remplir! unless @_valide!
      if @cnn_adv == nil
        Alo, Ahi, Blo, Bhi = parts (3 - @trait), @b1_lo, @b1_hi, @b2_lo, @b2_hi
        mo_lo, mo_hi = gen_coups Alo, Ahi, Blo, Bhi
        @cnn_adv = pop32(mo_lo) + pop32(mo_hi)
      @cnn_adv

    coups: =>
      @_remplir! unless @_valide!
      @_lister! unless @ccoups
      if @cnn == 0 and @_compter_adv! > 0
        di = @pile + 1
        old = @cbuflen[di] or 0
        @ccoups[1] = 0
        for j = 2, old
          @ccoups[j] = nil
        @cbuflen[di] = 1
      @ccoups

    jouer: (coup) =>
      p = @trait
      o = 3 - p
      @pile += 1
      k = @pile
      @hcase[k] = coup
      if coup == 0
        @hpas[k] = true
        @hn[k] = 0
        @hoff[k] = @hflips_n + 1
        @trait = o
        return
      @hpas[k] = false
      @hoff[k] = @hflips_n + 1
      m_lo, m_hi = BITL[coup], BITH[coup]
      Plo, Phi, Olo, Ohi = parts p, @b1_lo, @b1_hi, @b2_lo, @b2_hi
      fl_lo, fl_hi = retourne m_lo, m_hi, Plo, Phi, Olo, Ohi
      pose_lo, pose_hi = bor(m_lo, fl_lo), bor(m_hi, fl_hi)
      @hpose_lo[k], @hpose_hi[k] = pose_lo, pose_hi
      @hfl_lo[k], @hfl_hi[k] = fl_lo, fl_hi
      if p == 1
        @b1_lo, @b1_hi = bor(Plo, pose_lo), bor(Phi, pose_hi)
        @b2_lo, @b2_hi = band(Olo, bnot(pose_lo)), band(Ohi, bnot(pose_hi))
      else
        @b2_lo, @b2_hi = bor(Plo, pose_lo), bor(Phi, pose_hi)
        @b1_lo, @b1_hi = band(Olo, bnot(pose_lo)), band(Ohi, bnot(pose_hi))
      ci = (coup - 1) * 2
      @c[coup] = p
      dh1, dh2 = ZH1[ci + p], ZH2[ci + p]
      @n[p] += 1
      t = @hflips_n
      w = fl_lo
      while w != 0
        sq = idx32(w) + 1
        w = band w, w - 1
        t += 1
        @hflips[t] = sq
        @c[sq] = p
        si = (sq - 1) * 2
        dh1 = bxor(dh1, ZH1[si + o], ZH1[si + p])
        dh2 = bxor(dh2, ZH2[si + o], ZH2[si + p])
      w = fl_hi
      while w != 0
        sq = idx32(w) + 33
        w = band w, w - 1
        t += 1
        @hflips[t] = sq
        @c[sq] = p
        si = (sq - 1) * 2
        dh1 = bxor(dh1, ZH1[si + o], ZH1[si + p])
        dh2 = bxor(dh2, ZH2[si + o], ZH2[si + p])
      @h1 = bxor @h1, dh1
      @h2 = bxor @h2, dh2
      @hdh1[k], @hdh2[k] = dh1, dh2
      cnt = t - (@hoff[k] - 1)
      @hn[k] = cnt
      @n[o] -= cnt
      @n[p] += cnt
      @hflips_n = t
      @trait = o

    annuler: =>
      k = @pile
      @pile -= 1
      if @hpas[k]
        @trait = 3 - @trait
        return
      p = 3 - @trait
      o = @trait
      @trait = p
      pose_lo, pose_hi = @hpose_lo[k], @hpose_hi[k]
      fl_lo, fl_hi = @hfl_lo[k], @hfl_hi[k]
      if p == 1
        @b1_lo = band @b1_lo, bnot(pose_lo)
        @b1_hi = band @b1_hi, bnot(pose_hi)
        @b2_lo = bor @b2_lo, fl_lo
        @b2_hi = bor @b2_hi, fl_hi
      else
        @b2_lo = band @b2_lo, bnot(pose_lo)
        @b2_hi = band @b2_hi, bnot(pose_hi)
        @b1_lo = bor @b1_lo, fl_lo
        @b1_hi = bor @b1_hi, fl_hi
      @h1 = bxor @h1, @hdh1[k]
      @h2 = bxor @h2, @hdh2[k]
      cnt = @hn[k]
      @n[p] -= 1 + cnt
      @n[o] += cnt
      @c[@hcase[k]] = 0
      off = @hoff[k]
      fin = off + cnt - 1
      for j = off, fin
        @c[@hflips[j]] = o
      @hflips_n = off - 1

    fin: =>
      @_remplir! unless @_valide!
      return nil if @cnn > 0 or @_compter_adv! > 0
      diff = @n[@trait] - @n[3 - @trait]
      if diff > 0
        MAT
      elseif diff < 0
        -MAT
      else
        0

    evaluer: =>
      n = @n
      return (n[@trait] - n[3 - @trait]) * 100 if n[1] + n[2] >= 56
      @_remplir! unless @_valide!
      Plo, Phi, Olo, Ohi = parts @trait, @b1_lo, @b1_hi, @b2_lo, @b2_hi
      s = 0
      for cl in *CLS
        s += cl[1] * (pop32(band(Plo, cl[2])) + pop32(band(Phi, cl[3])) -
          pop32(band(Olo, cl[2])) - pop32(band(Ohi, cl[3])))
      @_compter_adv!
      s += 10 * (@cnn - @cnn_adv)
      coins = pop32(band(Plo, COR_LO)) + pop32(band(Phi, COR_HI)) -
        pop32(band(Olo, COR_LO)) - pop32(band(Ohi, COR_HI))
      s + 500 * coins

    ordre: (coup) => POIDS_I[coup] or 0

    hachage: => @h1, @h2

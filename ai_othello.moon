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
Z = Zobrist.table 64, 2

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
-- DIRM : masque de bord applique apres le decalage (colonne 1 ou 8 effacee)
-- pour empecher le rebouclage horizontal ; -1 = aucun masque.
M1, M8 = 0x01010101, 0x80808080
NM1, NM8 = bnot(M1), bnot(M8)
DIRK = {1, -1, -8, 8, -7, -9, 9, 7}
DIRM = {NM1, NM8, -1, -1, NM1, NM8, NM1, NM8}

-- Decalage du bitboard (lo, hi) de k bits, masque par bords (ml, mh).
gl = (lo, hi, k, ml, mh) ->
  if k > 0
    band(lshift(lo, k), ml), band(bor(lshift(hi, k), rshift(lo, 32 - k)), mh)
  else
    kk = -k
    band(bor(rshift(lo, kk), lshift(hi, 32 - kk)), ml), band(rshift(hi, kk), mh)

-- Liste des cases a 1 d'un bitboard (lo, hi) : entiers 1..64.
lister = (lo, hi) ->
  res = {}
  w = lo
  while w != 0
    res[#res + 1] = idx32(w) + 1
    w = band w, w - 1
  w = hi
  while w != 0
    res[#res + 1] = 33 + idx32(w)
    w = band w, w - 1
  res

-- Bitboards (P, O) du joueur au trait, a partir des deux camps.
parts = (trait, b1_lo, b1_hi, b2_lo, b2_hi) ->
  if trait == 1
    b1_lo, b1_hi, b2_lo, b2_hi
  else
    b2_lo, b2_hi, b1_lo, b1_hi

-- Bitboard des cases ou P peut jouer (dumb7fill, 8 directions).
gen_coups = (Plo, Phi, Olo, Ohi) ->
  e_lo, e_hi = bnot(bor(Plo, Olo)), bnot(bor(Phi, Ohi))
  mo_lo, mo_hi = 0, 0
  for d = 1, 8
    k, m = DIRK[d], DIRM[d]
    x_lo, x_hi = gl Plo, Phi, k, m, m
    x_lo, x_hi = band(x_lo, Olo), band(x_hi, Ohi)
    for _ = 1, 6
      n_lo, n_hi = gl x_lo, x_hi, k, m, m
      x_lo = bor x_lo, band(n_lo, Olo)
      x_hi = bor x_hi, band(n_hi, Ohi)
    f_lo, f_hi = gl x_lo, x_hi, k, m, m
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
         hflips: {}, hflips_n: 0, hcase: {}, hpas: {}, hoff: {}, hn: {}}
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
          j.h1 = bxor j.h1, Z[i][v][1]
          j.h2 = bxor j.h2, Z[i][v][2]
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
      @ccoups = lister mo_lo, mo_hi
      @ccoups_adv = nil

    _coups_adv: =>
      @_remplir! unless @_valide!
      unless @ccoups_adv
        Alo, Ahi, Blo, Bhi = parts (3 - @trait), @b1_lo, @b1_hi, @b2_lo, @b2_hi
        mo_lo, mo_hi = gen_coups Alo, Ahi, Blo, Bhi
        @cnn_adv = pop32(mo_lo) + pop32(mo_hi)
        @ccoups_adv = lister mo_lo, mo_hi
      @ccoups_adv

    coups: =>
      @_remplir! unless @_valide!
      if #@ccoups == 0 and #@_coups_adv! > 0
        @ccoups = {0}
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
      if p == 1
        @b1_lo, @b1_hi = bor(Plo, pose_lo), bor(Phi, pose_hi)
        @b2_lo, @b2_hi = band(Olo, bnot(pose_lo)), band(Ohi, bnot(pose_hi))
      else
        @b2_lo, @b2_hi = bor(Plo, pose_lo), bor(Phi, pose_hi)
        @b1_lo, @b1_hi = band(Olo, bnot(pose_lo)), band(Ohi, bnot(pose_hi))
      @c[coup] = p
      @h1 = bxor @h1, Z[coup][p][1]
      @h2 = bxor @h2, Z[coup][p][2]
      @n[p] += 1
      t = @hflips_n
      w = fl_lo
      while w != 0
        sq = idx32(w) + 1
        w = band w, w - 1
        t += 1
        @hflips[t] = sq
        @c[sq] = p
        @h1 = bxor @h1, Z[sq][o][1], Z[sq][p][1]
        @h2 = bxor @h2, Z[sq][o][2], Z[sq][p][2]
        @n[o] -= 1
        @n[p] += 1
      w = fl_hi
      while w != 0
        sq = idx32(w) + 33
        w = band w, w - 1
        t += 1
        @hflips[t] = sq
        @c[sq] = p
        @h1 = bxor @h1, Z[sq][o][1], Z[sq][p][1]
        @h2 = bxor @h2, Z[sq][o][2], Z[sq][p][2]
        @n[o] -= 1
        @n[p] += 1
      @hn[k] = t - (@hoff[k] - 1)
      @hflips_n = t
      @trait = o

    annuler: =>
      k = @pile
      @pile -= 1
      coup = @hcase[k]
      if @hpas[k]
        @trait = 3 - @trait
        return
      p = 3 - @trait
      o = @trait
      @trait = p
      Plo, Phi, Olo, Ohi = parts p, @b1_lo, @b1_hi, @b2_lo, @b2_hi
      Plo, Phi = band(Plo, bnot(BITL[coup])), band(Phi, bnot(BITH[coup]))
      @c[coup] = 0
      @h1 = bxor @h1, Z[coup][p][1]
      @h2 = bxor @h2, Z[coup][p][2]
      @n[p] -= 1
      off = @hoff[k]
      fin = off + @hn[k] - 1
      for j = off, fin
        sq = @hflips[j]
        Plo = band Plo, bnot BITL[sq]
        Phi = band Phi, bnot BITH[sq]
        Olo = bor Olo, BITL[sq]
        Ohi = bor Ohi, BITH[sq]
        @c[sq] = o
        @h1 = bxor @h1, Z[sq][p][1], Z[sq][o][1]
        @h2 = bxor @h2, Z[sq][p][2], Z[sq][o][2]
        @n[p] -= 1
        @n[o] += 1
      if p == 1
        @b1_lo, @b1_hi, @b2_lo, @b2_hi = Plo, Phi, Olo, Ohi
      else
        @b2_lo, @b2_hi, @b1_lo, @b1_hi = Plo, Phi, Olo, Ohi
      @hflips_n = off - 1

    fin: =>
      coups = @coups!
      return nil if #coups > 0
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
      Plo, Phi, Olo, Ohi = parts @trait, @b1_lo, @b1_hi, @b2_lo, @b2_hi
      s = 0
      for cl in *CLS
        s += cl[1] * (pop32(band(Plo, cl[2])) + pop32(band(Phi, cl[3])) -
          pop32(band(Olo, cl[2])) - pop32(band(Ohi, cl[3])))
      @coups!
      @_coups_adv!
      s += 10 * (@cnn - @cnn_adv)
      coins = pop32(band(Plo, COR_LO)) + pop32(band(Phi, COR_HI)) -
        pop32(band(Olo, COR_LO)) - pop32(band(Ohi, COR_HI))
      s + 500 * coins

    ordre: (coup) => POIDS_I[coup] or 0

    hachage: => @h1, @h2

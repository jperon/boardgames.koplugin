-- Adaptateur othello pour le moteur de recherche commun (search.moon).
--
-- Règles reprises de bg_othello.moon (source de vérité) :
--   - position initiale et joueur au trait : commencer, l.20-31 (plateau[y][x] ∈ {0,1,2}, joueur = 2) ;
--   - validation d'un coup (8 directions, prise si rangee adverse fermée par une pièce amie) : verifier_coup, l.71-90 ;
--   - pose + retournement + changement de trait : placer, l.47-55 ;
--   - existence d'au moins un coup légal : coup_possible, l.33-40 ;
--   - passe quand le joueur au trait n'a aucun coup : passer, l.42-45 ;
--   - décompte des pions : scores, l.63-69.
-- Convention retenue du plan : coup = entier (y-1)*8 + x (1..64), passe = 0,
-- seul coup proposé quand le joueur au trait n'a aucun coup mais l'adversaire en a ;
-- partie finie (personne ne peut jouer) = les deux sans coup -> fin! = MAT / -MAT / 0
-- selon l'écart de pions du point de vue du joueur au trait (pas d'invention :
-- comptes de pions repris de scores l.63-69).
--
-- Le module othello est un singleton côté UI : cet adaptateur travaille sur sa
-- propre représentation plate (64 cases), convertie depuis un plateau 8x8.
import bxor from require "bit"
Zobrist = require "zobrist"
import floor from math

MAT = 1000000
Z = Zobrist.table 64, 2

DX = {-1, -1, -1, 0, 0, 1, 1, 1}
DY = {-1, 0, 1, -1, 1, -1, 0, 1}

XI, YI = {}, {}
for i = 1, 64
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1

CORNERS = {1, 8, 57, 64}

-- Poids positionnels symetriques : coins 100, cases X (diagonales des coins) -25,
-- cases C (orthogonales des coins) -10, bords +10, interieur +-1 (valeurs de
-- depart du plan, reglables par le test de force).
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

-- Tampon de travail pour les rangees de retournement (evite une allocation par direction).
scr = {}

-- Cases retournées en posant un pion de p en case i, ou nil si le coup est illegal.
retournes_de = (c, p, i) ->
  autre = 3 - p
  x, y = XI[i], YI[i]
  tout = nil
  for d = 1, 8
    _x, _y = x + DX[d], y + DY[d]
    n = 0
    while _x >= 1 and _x <= 8 and _y >= 1 and _y <= 8 and c[(_y - 1) * 8 + _x] == autre
      n += 1
      scr[n] = (_y - 1) * 8 + _x
      _x += DX[d]
      _y += DY[d]
    if n > 0 and _x >= 1 and _x <= 8 and _y >= 1 and _y <= 8 and c[(_y - 1) * 8 + _x] == p
      tout or= {}
      for k = 1, n
        tout[#tout + 1] = scr[k]
  tout

-- Cases jouables par p (sans leur retournement).
cases_de = (c, p) ->
  res = {}
  for i = 1, 64
    if c[i] == 0
      res[#res + 1] = i if retournes_de c, p, i
  res

with {}
  .MAT = MAT
  .depuis_plateau = (plateau, joueur) ->
    error "joueur invalide #{joueur}" if joueur != 1 and joueur != 2
    j = {c: {}, trait: joueur, pile: {}, h1: 0, h2: 0, n: {0, 0}}
    for y = 1, 8
      for x = 1, 8
        i = (y - 1) * 8 + x
        v = plateau[y][x]
        j.c[i] = v
        if v > 0
          j.n[v] += 1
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
      @ccoups = cases_de @c, @trait
      @ccoups_adv = nil

    _coups_adv: =>
      @_remplir! unless @_valide!
      @ccoups_adv or= cases_de @c, 3 - @trait
      @ccoups_adv

    coups: =>
      @_remplir! unless @_valide!
      if #@ccoups == 0 and #@_coups_adv! > 0
        @ccoups = {0}
      @ccoups

    jouer: (coup) =>
      p = @trait
      autre = 3 - p
      entree = {trait: p, passe: coup == 0, case: coup}
      if coup != 0
        r = retournes_de @c, p, coup
        error "coup illegal #{coup}" if not r
        @c[coup] = p
        @h1 = bxor @h1, Z[coup][p][1]
        @h2 = bxor @h2, Z[coup][p][2]
        @n[p] += 1
        for t in *r
          @c[t] = p
          @h1 = bxor @h1, Z[t][autre][1], Z[t][p][1]
          @h2 = bxor @h2, Z[t][autre][2], Z[t][p][2]
          @n[autre] -= 1
          @n[p] += 1
        entree.retournes = r
      @pile[#@pile + 1] = entree
      @trait = autre

    annuler: =>
      e = table.remove @pile
      @trait = e.trait
      unless e.passe
        autre = 3 - e.trait
        @c[e.case] = 0
        @h1 = bxor @h1, Z[e.case][e.trait][1]
        @h2 = bxor @h2, Z[e.case][e.trait][2]
        @n[e.trait] -= 1
        for t in *e.retournes
          @c[t] = autre
          @h1 = bxor @h1, Z[t][e.trait][1], Z[t][autre][1]
          @h2 = bxor @h2, Z[t][e.trait][2], Z[t][autre][2]
          @n[autre] += 1
          @n[e.trait] -= 1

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
      return (@n[@trait] - @n[3 - @trait]) * 100 if @n[1] + @n[2] >= 56
      s = 0
      for i = 1, 64
        v = @c[i]
        if v == @trait
          s += POIDS_I[i]
        elseif v > 0
          s -= POIDS_I[i]
      coups = @coups!
      mes = (coups[1] == 0) and 0 or #coups
      s += 10 * (mes - #@_coups_adv!)
      coins = 0
      for i in *CORNERS
        v = @c[i]
        if v == @trait
          coins += 1
        elseif v > 0
          coins -= 1
      s + 500 * coins

    ordre: (coup) => POIDS_I[coup] or 0

    hachage: => @h1, @h2

import bxor from require "bit"
Zobrist = require "zobrist"
MAT = 1000000
LIGNES = {{1,2,3},{4,5,6},{7,8,9},{1,4,7},{2,5,8},{3,6,9},{1,5,9},{3,5,7}}
Z = Zobrist.table 9, 2

with {}
  .nouveau = (cases) ->
    -- cases : chaîne de 9 caractères parmi "X", "O", "." ; X joue en premier si égalité de pièces
    j = {c: {}, trait: 1, pile: {}, h1: 0, h2: 0}
    nx, no = 0, 0
    for i = 1, 9
      ch = cases\sub i, i
      v = (ch == "X" and 1) or (ch == "O" and 2) or 0
      j.c[i] = v
      nx += 1 if v == 1
      no += 1 if v == 2
      if v > 0
        j.h1 = bxor j.h1, Z[i][v][1]
        j.h2 = bxor j.h2, Z[i][v][2]
    j.trait = nx > no and 2 or 1
    setmetatable j, __index: .methodes
    j
  .methodes =
    gagnant: =>
      for l in *LIGNES
        v = @c[l[1]]
        return v if v > 0 and v == @c[l[2]] and v == @c[l[3]]
    coups: =>
      return {} if @gagnant!
      [i for i = 1, 9 when @c[i] == 0]
    jouer: (i) =>
      @c[i] = @trait
      @h1 = bxor @h1, Z[i][@trait][1]
      @h2 = bxor @h2, Z[i][@trait][2]
      @pile[#@pile + 1] = i
      @trait = 3 - @trait
    annuler: =>
      i = table.remove @pile
      @trait = 3 - @trait
      @h1 = bxor @h1, Z[i][@trait][1]
      @h2 = bxor @h2, Z[i][@trait][2]
      @c[i] = 0
    fin: =>
      if g = @gagnant!
        return g == @trait and MAT or -MAT
      for i = 1, 9
        return nil if @c[i] == 0
      0
    evaluer: => 0
    hachage: => @h1, @h2

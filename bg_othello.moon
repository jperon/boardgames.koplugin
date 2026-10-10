import open from io
import concat from table
DataStorage = require"datastorage"
SAV = "#{DataStorage\getDataDir!}/othello.sav"

with {}
  joueurs = {2, 1}

  .afficher = =>
    concat [ concat(ligne) for ligne in *@plateau ], "\n"

  .charger = =>
    if f = open SAV
      @joueur = tonumber f\read!
      data = f\read"*a"
      f\close!
      @plateau = [ [ tonumber(ligne\sub i, i) for i = 1, #ligne ] for ligne in data\gmatch"[^\n]+" ]
    @commencer! if not @plateau

  .commencer = =>
    @plateau = {
      {0, 0, 0, 0, 0, 0, 0, 0,}
      {0, 0, 0, 0, 0, 0, 0, 0,}
      {0, 0, 0, 0, 0, 0, 0, 0,}
      {0, 0, 0, 1, 2, 0, 0, 0,}
      {0, 0, 0, 2, 1, 0, 0, 0,}
      {0, 0, 0, 0, 0, 0, 0, 0,}
      {0, 0, 0, 0, 0, 0, 0, 0,}
      {0, 0, 0, 0, 0, 0, 0, 0,}
    }
    @joueur = 2

  .coup_possible = =>
    fini = true
    for y = 1, #@plateau
      for x = 1, #@plateau[y]
        return true if @verifier_coup x, y
        if fini and @plateau[y][x] == 0
          fini = false
    return false, fini or @scores![@joueur] == 0

  .passer = =>
    if not @coup_possible!
      @joueur = joueurs[@joueur]
      return @joueur

  .placer = (x, y) =>
    plateau, autre_joueur = @plateau, joueurs[@joueur]
    if rangees = @verifier_coup x, y
      plateau[y][x] = @joueur
      for rangee in *rangees
        for {_x, _y} in *rangee
          plateau[_y][_x] = @joueur
      @joueur = autre_joueur
    @joueur

  .sauver = =>
    if f = open SAV, "w"
      f\write "#{@joueur}\n"
      f\write @afficher!
      f\close!

  .scores = =>
    _scores = {0, 0}
    for ligne in *@plateau
      for cellule in *ligne
        if cellule ~= 0
          _scores[cellule] += 1
    _scores

  .verifier_coup = (x, y) =>
    plateau, autre_joueur = @plateau, joueurs[@joueur]
    if plateau[y][x] == 0
      rangees = {}
      for dx = -1, 1
        for dy = -1, 1
          _x = x + dx
          _y = y + dy
          continue if (dx == 0 and dy == 0) or _y < 1 or _y > 8
          break if _x < 1 or _x > 8
          rangee = {}
          while plateau[_y][_x] == autre_joueur
            rangee[#rangee+1] = {_x, _y}
            _x += dx
            _y += dy
            break if _x < 1 or _x > 8 or _y < 1 or _y > 8
          if _x > 0 and _y > 0 and _x < 9 and _y < 9 and #rangee > 0 and plateau[_y][_x] == @joueur
            rangees[#rangees+1] = rangee
      #rangees > 0 and rangees


import open from io
import concat from table
DataStorage = require"datastorage"
Notation = require "bg_notation"
SAV = "#{DataStorage\getDataDir!}/othello.sav"

with {}
  joueurs = {2, 1}

  .afficher = =>
    concat [ concat(ligne) for ligne in *@plateau ], "\n"

  -- Journal des coups joues : liste des noms de cases ("f5") et, dans une table
  -- parallele, le joueur correspondant (1 blancs, 2 noirs). Un passage n'est
  -- pas un coup : passer! n'ecrit rien.
  .coups = => [nom for nom in *@journal]

  -- Serialisation du journal : "f5:2|d6:1" (le camp suit le nom de la case).
  .texte_journal = =>
    _texte = {}
    for i, nom in ipairs @journal
      _texte[#_texte + 1] = "#{nom}:#{@camps[i]}"
    Notation.joindre _texte

  .lire_journal = (texte) =>
    @journal, @camps = {}, {}
    for entree in *Notation.separer texte
      nom, camp = entree\match "^([%a%d]+):(%d)$"
      if nom and (camp == '1' or camp == '2')
        @journal[#@journal + 1] = nom
        @camps[#@camps + 1] = tonumber camp

  .charger = =>
    @plateau = nil
    if f = open SAV
      @joueur = tonumber f\read!
      @lire_journal f\read"*l"
      data = f\read"*a"
      f\close!
      @plateau = [ [ tonumber(ligne\sub i, i) for i = 1, #ligne ] for ligne in data\gmatch"[^\n]+" ]
    @commencer! if not @plateau or #@plateau ~= 8

  .commencer = =>
    @journal, @camps = {}, {}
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
      @journal[#@journal + 1] = Notation.nom x, y, 8, true
      @camps[#@camps + 1] = @joueur
      @joueur = autre_joueur
    @joueur

  .sauver = =>
    if f = open SAV, "w"
      f\write "#{@joueur}\n"
      f\write "#{@texte_journal!}\n"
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


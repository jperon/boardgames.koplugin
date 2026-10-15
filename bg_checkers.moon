-- bg_checkers.moon
-- Moteur de jeu pour le Jeu de Dames (générique : américain 8x8 ou international 10x10)
-- Architecture par classes de pièces, inspirée de chess.koplugin
--
-- Règles implémentées (conformes FFJD « Règles du Jeu de Dames International ») :
--   * prise obligatoire, en avant ET en arrière (10x10) ;
--   * dame « volante » (10x10) ;
--   * rafle obligatoire : la pièce continue tant qu'une prise est possible ;
--   * REGLE DE LA QUANTITE : si plusieurs rafles sont possibles, seules les
--     rafles capturant le PLUS GRAND nombre de pièces sont légales (une dame
--     compte pour une pièce, comme un pion) ;
--   * RETRAIT DIFFERE : les pièces prises restent sur le damier (comme
--     bloquantes) jusqu'à la fin complète de la rafle ;
--   * promotion en dame uniquement en fin de tour : un pion qui ne fait que
--     passer sur la rangée de base pendant une rafle reste pion ;
--   * touch-move : une fois une pièce touchée (sélectionnée), on doit la jouer.
import insert from table
import concat from table
Notation = require "bg_notation"

-- ============================================================================
-- Énumération des rafles (règle de la quantité)
-- ============================================================================
-- `blanc code` : vrai pour les codes 1 (pion blanc) et 3 (dame blanche).
blanc = (code) -> code == 1 or code == 3

-- `adverse a, b` : les deux codes sont des pièces de camps opposés.
adverse = (a, b) -> a > 0 and b > 0 and blanc(a) != blanc(b)

-- Ajoute une tête `m` devant une suite de coups `seq`.
prep = (m, seq) ->
  t = {m}
  for v in *seq do t[#t+1] = v
  t

-- Énumère toutes les rafles complètes (maximales) d'une pièce en (x, y).
--   codes    : copie du plateau (0 vide, 1/2 pions, 3/4 dames) ;
--   prises   : table 2D booléen des cases déjà capturées — elles restent sur
--              le damier jusqu'à la fin de la rafle et bloquent (atterrissage
--              et nouveau saut interdits) ;
--   recule   : le pion peut prendre en arrière (10x10) ;
--   volante  : la dame se déplace/capture à distance (10x10).
-- Retourne une liste de suites ; chaque suite est une liste de coups
-- {dest: {x, y}, capture: {x, y}}. La promotion n'est PAS appliquée ici : un
-- pion qui passe sur la rangée de base reste pion pendant la rafle.
enumerer_rafles = (codes, taille, prises, x, y, code, recule, volante) ->
  res = {}
  dans = (cx, cy) -> cx >= 1 and cx <= taille and cy >= 1 and cy <= taille
  est_prise = (cx, cy) -> dans(cx, cy) and prises[cy] and prises[cy][cx]
  -- Une case est libre si elle est vide (les pièces prises, elles, RESTENT
  -- dans `codes` comme bloquantes : `prises` ne sert qu'à interdire une
  -- seconde prise de la même pièce).
  libre = (cx, cy) -> dans(cx, cy) and codes[cy][cx] == 0
  simuler = (px, py, cx, cy, dx, dy) ->
    -- px,py : case de départ ; cx,cy : case prise ; dx,dy : case d'atterrissage.
    -- La pièce prise n'est PAS retirée de `codes` : elle reste sur le damier
    -- jusqu'à la fin de la rafle (retrait différé) et bloque donc le passage.
    cible = codes[cy][cx]
    codes[dy][dx] = code
    codes[py][px] = 0
    prises[cy] = prises[cy] or {}
    prises[cy][cx] = true
    sous = enumerer_rafles(codes, taille, prises, dx, dy, code, recule, volante)
    codes[py][px] = code
    codes[dy][dx] = 0
    prises[cy][cx] = nil
    coup = {dest: {dx, dy}, capture: {cx, cy}}
    if #sous == 0
      res[#res+1] = prep(coup, {})
    else
      for s in *sous
        res[#res+1] = prep(coup, s)
  if code == 1 or code == 2
    dy = (code == 1) and -1 or 1
    dirs = {{-1, dy}, {1, dy}}
    if recule
      dirs[#dirs+1] = {-1, -dy}
      dirs[#dirs+1] = {1, -dy}
    for d in *dirs
      nx, ny = x + d[1], y + d[2]
      if dans(nx, ny) and not est_prise(nx, ny) and codes[ny][nx] != 0 and adverse(codes[ny][nx], code)
        lx, ly = x + 2 * d[1], y + 2 * d[2]
        if libre(lx, ly)
          simuler(x, y, nx, ny, lx, ly)
  else
    for d in *{{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}
      sx, sy = x + d[1], y + d[2]
      -- Vol le long de la diagonale, mais seulement si la dame est volante.
      if volante
        while dans(sx, sy) and codes[sy][sx] == 0
          sx += d[1]
          sy += d[2]
      if dans(sx, sy) and not est_prise(sx, sy) and codes[sy][sx] != 0 and adverse(codes[sy][sx], code)
        lx, ly = sx + d[1], sy + d[2]
        -- Dame non volante : un seul atterrissage. Dame volante : autant de
        -- cases libres que la diagonale en offre.
        while libre(lx, ly)
          simuler(x, y, sx, sy, lx, ly)
          lx += d[1]
          ly += d[2]
          break unless volante
  res

class Piece
  new: (x, y, @board, @turn, @color, @engine) =>
    @[1], @[2] = x, y
    @board_size = @board.board_size
    @capturee = false

  is_white: => @color == 1
  is_black: => @color == 2
  is_king: => false

  type: => 0 -- Should be overridden or handled

  is_opponent: (other) =>
    return false unless other
    (@is_white! and other\is_black!) or (@is_black! and other\is_white!)

  -- Helper to check bounds
  in_bounds: (x, y) => x >= 1 and x <= @board_size and y >= 1 and y <= @board_size

  -- Get possible move directions for this piece
  get_directions: =>
    error "Subclass must implement get_directions"

  -- Check if a simple move is valid (no capture)
  -- Returns: valid (bool), reason (string)
  can_move_to: (dest_x, dest_y, dx, dy) =>
    error "Subclass must implement can_move_to"

  -- Check if a capture in this direction is valid
  -- Returns: valid (bool), reason (string)
  can_capture_in_direction: (dx, dy) =>
    error "Subclass must implement can_capture_in_direction"

  find_moves: =>
    moves = {}
    {x, y} = @
    for d in *@get_directions!
      {dx, dy} = d
      nx, ny = x + dx, y + dy
      if @in_bounds(nx, ny) and not @board[ny][nx]
        valid, reason = @can_move_to(nx, ny, dx, dy)
        insert moves, start: {x, y}, dest: {nx, ny} if valid
    moves

  find_captures: =>
    captures = {}
    {x, y} = @
    for d in *@get_directions!
      {dx, dy} = d
      valid, reason = @can_capture_in_direction(dx, dy)
      continue unless valid

      nx, ny = x + dx, y + dy
      if @in_bounds(nx, ny)
        target = @board[ny][nx]
        if @is_opponent(target) and not target.capturee
          nnx, nny = nx + dx, ny + dy
          if @in_bounds(nnx, nny) and not @board[nny][nnx]
             insert captures, start: {x, y}, dest: {nnx, nny}, capture: {nx, ny}
    captures

class Pion extends Piece
  type: => if @is_white! then 1 else 2

  get_directions: =>
    dy = @is_white! and -1 or 1
    dirs = {{-1, dy}, {1, dy}}
    if @engine.pawn_captures_backward
      insert dirs, {-1, -dy}
      insert dirs, {1, -dy}
    dirs

  can_move_to: (dest_x, dest_y, dx, dy) =>
    return true, "Pion moves forward (dy < 0)" if @is_white! and dy < 0 or @is_black! and dy > 0
    return false, "Pion cannot move backward"

  can_capture_in_direction: (dx, dy) =>
    return true, "International rules: pion can capture in any direction" if @engine.pawn_captures_backward
    return true, "American rules: pion captures forward (dy < 0)" if @is_white! and dy < 0 or @is_black! and dy > 0
    return false, "American rules: pion cannot capture backward"

class Dame extends Piece
  type: => if @is_white! then 3 else 4
  is_king: => true

  get_directions: =>
    return {{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}  -- All four diagonals

  can_move_to: (dest_x, dest_y, dx, dy) =>
    return true, "Dame can move in any direction"

  can_capture_in_direction: (dx, dy) =>
    return true, "Dame can capture in any direction"

  find_moves: =>
    return super! unless @engine.king_flying
    moves = {}
    {x, y} = @
    for d in *@get_directions!
      {dx, dy} = d
      nx, ny = x + dx, y + dy
      while @in_bounds(nx, ny)
        unless @board[ny][nx]
          insert moves, start: {x, y}, dest: {nx, ny}
        else
          break
        nx += dx
        ny += dy
    moves

  find_captures: =>
    return super! unless @engine.king_flying
    captures = {}
    {x, y} = @
    for d in *@get_directions!
      {dx, dy} = d
      scan_x, scan_y = x + dx, y + dy
      while @in_bounds scan_x, scan_y
        target = @board[scan_y][scan_x]
        unless target
          scan_x += dx
          scan_y += dy
        else
          if @is_opponent target and not target.capturee
            land_x, land_y = scan_x + dx, scan_y + dy
            while @in_bounds land_x, land_y
              unless @board[land_y][land_x]
                insert captures, start: {x, y}, dest: {land_x, land_y}, capture: {scan_x, scan_y}
              else
                break
              land_x += dx
              land_y += dy
          break
    captures

-- Mapping for piece codes: 1=White Pawn, 2=Black Pawn, 3=White King, 4=Black King
piece_class = {
    Pion   -- 1: White Pawn
    Pion   -- 2: Black Pawn
    Dame   -- 3: White King
    Dame   -- 4: Black King
}

class Checkers
  new: (options={}) =>
    -- Configuration des règles
    @board_size = options.board_size or 10  -- 8 (américain) ou 10 (international)
    @pawn_captures_backward = options.pawn_captures_backward or @board_size == 10  -- Dames internationales
    @king_flying = options.king_flying or @board_size == 10  -- Dames internationales (dame peut voler)
    @reset!

  reset: =>
    @board = {}
    -- 1=White Pawn, 2=Black Pawn, 3=White King, 4=Black King.

    -- Initialize board
    for y = 1, @board_size
      @board[y] = {}
      -- for x = 1, @board_size
      --   @board[y][x] = nil

    -- Add board_size reference for pieces
    @board.board_size = @board_size    -- Place pieces based on board size
    -- Leave two empty rows in the middle
    for y = 1, @board_size / 2 - 1
      @board[y][x] = Pion(x, y, @board, 1, 2, @) for x = 1, @board_size when (x + y) % 2 == 1
    for y = @board_size / 2 + 2, @board_size
      @board[y][x] = Pion(x, y, @board, 1, 1, @) for x = 1, @board_size when (x + y) % 2 == 1

    @turn = 1 -- 1=White, 2=Black
    @selected = nil -- Piece instance
    @valid_moves = {} -- List of valid moves for current turn
    @must_capture = false -- True if current player must capture
    @active_piece = nil -- If in middle of chain capture, reference to the piece
    @winner = nil
    @history = {}
    -- Journal des coups termines (une rafle = un seul coup) et cases du coup
    -- en cours, vide hors rafle.
    @journal = {}
    @parcours = {}
    -- Demi-coups écoulés depuis la dernière prise ou le dernier coup de pion
    -- (règle des 25 coups). Remis à zéro par les deux événements.
    @compteur_nulle = 0
    -- Résultat « nulle » posé par le module de règles (bg_nulles_dames).
    @nulle = nil
    return @calculate_valid_moves!

  get_piece: (x, y) =>
    return nil if x < 1 or x > @board_size or y < 1 or y > @board_size
    @board[y][x]

  set_piece: (x, y, code) =>
    return if x < 1 or x > @board_size or y < 1 or y > @board_size
    return if code == 0
    piece_cls = piece_class[code]
    return unless piece_cls
    color = if code % 2 == 1 then 1 else 2
    @board[y][x] = piece_cls(x, y, @board, @turn, color, @)

  is_white: (piece) => piece and piece\is_white!
  is_black: (piece) => piece and piece\is_black!
  is_king: (piece) => piece and piece\is_king!

  get_player_pieces: (player) =>
    pieces = {}
    for y = 1, @board_size
      for x = 1, @board_size
        p = @board[y][x]
        if p
          insert pieces, p if (player == 1 and p\is_white!) or (player == 2 and p\is_black!)
    pieces

  -- Copie du plateau en codes (0 vide, 1/2 pions, 3/4 dames), pour l'énumération
  -- des rafles.
  codes_du_plateau: =>
    codes = {}
    for y = 1, @board_size
      codes[y] = {}
      for x = 1, @board_size
        p = @board[y][x]
        codes[y][x] = p and p\type! or 0
    codes

  -- Cases déjà capturées pendant la rafle en cours (elles bloquent).
  prises_du_plateau: =>
    prises = {}
    for y = 1, @board_size
      for x = 1, @board_size
        p = @board[y][x]
        if p and p.capturee
          prises[y] = prises[y] or {}
          prises[y][x] = true
    prises

  -- Clé de position pour la répétition : placement des pièces + trait.
  cle_position: =>
    codes = @codes_du_plateau!
    parts = {}
    for y = 1, @board_size
      for x = 1, @board_size
        parts[#parts+1] = tostring(codes[y][x])
    table.concat(parts, "") .. "|" .. tostring(@turn)

  calculate_valid_moves: =>
    @valid_moves = {}
    moves = {}

    -- If in chain capture, only check moves for that piece
    pieces_to_check = if @active_piece
      {@active_piece}
    else
      @get_player_pieces(@turn)

    -- Coups calmes (uniquement hors rafle en cours).
    if not @active_piece
      for piece in *pieces_to_check
        -- Collect moves (only if not in chain capture)
        for m in *piece\find_moves!
          insert moves, m

    -- Rafles : on énumère toutes les suites de prises complètes, puis on ne
    -- garde que celles qui capturent le PLUS GRAND nombre de pièces (règle de
    -- la quantité). Une dame compte pour une pièce, comme un pion.
    toutes = {}
    vus = {}
    codes = @codes_du_plateau!
    prises = @prises_du_plateau!
    for piece in *pieces_to_check
      for r in *enumerer_rafles(codes, @board_size, prises, piece[1], piece[2], piece\type!, @pawn_captures_backward, @king_flying)
        toutes[#toutes+1] = {piece: {piece[1], piece[2]}, rafle: r}

    if #toutes > 0
      maxn = 0
      for t in *toutes
        maxn = math.max(maxn, #t.rafle)
      for t in *toutes
        if #t.rafle == maxn
          m = t.rafle[1]
          -- Une seule entrée par premier coup : plusieurs rafles maximales
          -- peuvent partager la même première case d'arrivée.
          cle = "#{m.dest[1]},#{m.dest[2]}|#{t.piece[1]},#{t.piece[2]}"
          unless vus[cle]
            vus[cle] = true
            insert @valid_moves, start: t.piece, dest: m.dest, capture: m.capture
      @must_capture = true
    else
      @valid_moves = moves
      @must_capture = false

    if #@valid_moves == 0 and not @active_piece
      -- No moves available for current player -> Loss
      @winner = if @turn == 1 then 2 else 1

  -- Touch-move : une fois une pièce sélectionnée, on ne peut pas en changer.
  -- Toucher à nouveau la même pièce la déselectionne.
  select_piece: (x, y) =>

    -- If we are in a chain capture, we can only select the piece that must capture
    if @active_piece
      {ax, ay} = @active_piece
      if x == ax and y == ay
        @selected = @active_piece
        return true
      else
        return false

    piece = @get_piece(x, y)
    if @selected
      {sx, sy} = @selected
      if x == sx and y == sy
        @selected = nil
        return true
      return false
    if piece and ((@turn == 1 and piece\is_white!) or (@turn == 2 and piece\is_black!))
      -- Check if this piece has valid moves
      has_moves = false
      {px, py} = piece
      for m in *@valid_moves
        if m.start[1] == px and m.start[2] == py
          has_moves = true
          break

      if has_moves
        @selected = piece
        return true

    false

  get_possible_moves_for_selected: =>
    return {} unless @selected
    {sx, sy} = @selected
    [m for m in *@valid_moves when m.start[1] == sx and m.start[2] == sy]

  move: (dest_x, dest_y) =>
    return false unless @selected

    -- Find the move
    move_to_make = nil
    {sx, sy} = @selected
    for m in *@valid_moves
      if m.start[1] == sx and m.start[2] == sy and m.dest[1] == dest_x and m.dest[2] == dest_y
        move_to_make = m
        break

    return false unless move_to_make

    -- Execute move
    piece = @selected

    -- Journal : on empile les cases du coup (depart compris). L'entree n'est
    -- ecrite dans @journal qu'a l'achevement du coup (une rafle = un coup).
    unless #@parcours > 0
      insert @parcours, Notation.nom sx, sy, @board_size, false
    insert @parcours, Notation.nom dest_x, dest_y, @board_size, false

    @board[sy][sx] = nil
    @board[dest_y][dest_x] = piece
    piece[1], piece[2] = dest_x, dest_y

    -- Handle capture
    captured = false
    if move_to_make.capture
      {cx, cy} = move_to_make.capture
      target = @board[cy][cx]
      -- La pièce prise RESTE sur le damier (flag `capturee`) jusqu'à la fin de
      -- la rafle ; elle bloque l'atterrissage et un nouveau saut.
      if target
        target.capturee = true
      captured = true

    -- Compteur de la règle des 25 coups : une prise ou un coup de pion le
    -- remet à zéro.
    if captured or not piece\is_king!
      @compteur_nulle = 0
    else
      @compteur_nulle += 1


    -- Chain capture logic
    @active_piece = nil
    turn_ended = true

    if captured
      -- Check if more captures are possible from new position
      @active_piece = @board[dest_y][dest_x] -- Use current piece at new pos
      @calculate_valid_moves!
      if #@valid_moves > 0
        turn_ended = false
        @selected = @active_piece -- Auto select for next capture
      else
        @active_piece = nil

    if turn_ended
      -- Retrait différé : les pièces prises ne quittent le damier qu'une fois
      -- la rafle entièrement exécutée.
      for y = 1, @board_size
        for x = 1, @board_size
          p = @board[y][x]
          if p and p.capturee
            @board[y][x] = nil
      if #@parcours > 0
        insert @journal, concat @parcours, " "
        @parcours = {}
      -- Un homme qui termine sa serie de captures sur la rangee de promotion
      -- devient dame ; s'il ne fait qu'y passer, il reste homme
      if not piece\is_king!
        promotion_row = if @turn == 1 then 1 else @board_size
        if dest_y == promotion_row
          -- Replace with Dame
          new_piece = Dame(dest_x, dest_y, @board, @turn, piece.color, @)
          @board[dest_y][dest_x] = new_piece
          @selected = new_piece -- Keep selected
      @turn = if @turn == 1 then 2 else 1
      @selected = nil
      @calculate_valid_moves!

    return true

-- Format : taille, une ligne par rangee, trait, selection, vainqueur,
  -- piece active, parcours en cours, cases prises, journal.
  serialize: =>
    lines = {}
    insert lines, tostring(@board_size)
    for y = 1, @board_size
      line = ""
      for x = 1, @board_size
        piece = @board[y][x]
        line ..= tostring(piece and piece\type! or 0)
      insert lines, line

    insert lines, tostring(@turn)
    if @selected
      {sx, sy} = @selected
      insert lines, tostring(sx) .. "," .. tostring(sy)
    else
      insert lines, ""
    insert lines, tostring(@winner or 0)
    if @active_piece
      {ax, ay} = @active_piece
      insert lines, tostring(ax) .. "," .. tostring(ay)
    else
      insert lines, ""
    insert lines, concat @parcours, " "
    -- Cases prises (pièces capturées, encore sur le damier en fin de rafle).
    prises = {}
    for y = 1, @board_size
      for x = 1, @board_size
        p = @board[y][x]
        if p and p.capturee
          prises[#prises+1] = "#{x},#{y}"
    insert lines, concat prises, " "
    insert lines, Notation.joindre @journal
    lines

  deserialize: (lines) =>
    -- Assumes lines[1] (board_size) is already handled by caller to init engine.
    -- UN format, le format etendu : N + 8 lignes (les cases prises avant le
    -- journal). Aucune lecture d'un format antérieur : une sauvegarde trop
    -- courte n'est pas chargée (le def.refuse l'import, ce qui vaut nouvelle
    -- partie).
    if #lines >= @board_size + 8
      for y = 1, @board_size
        line = lines[y + 1]
        for x = 1, @board_size
          code = tonumber(line\sub(x, x)) or 0
          @set_piece(x, y, code)
          @board[y][x] = nil if code == 0

      @turn = tonumber(lines[@board_size + 2]) or 1

      @winner = tonumber(lines[@board_size + 4]) or nil
      @winner = nil if @winner == 0

      @active_piece = nil
      if lines[@board_size + 5] and lines[@board_size + 5] != ""
        parts = [p for p in lines[@board_size + 5]\gmatch "[^,]+"]
        ax, ay = tonumber(parts[1]), tonumber(parts[2])
        @active_piece = @get_piece ax, ay if ax and ay

      @parcours = [c for c in (lines[@board_size + 6] or "")\gmatch "%S+"]
      -- Cases prises : elles restent sur le damier (bloquantes) jusqu'à la fin
      -- de la rafle en cours.
      if lines[@board_size + 7]
        for pos in lines[@board_size + 7]\gmatch "%S+"
          parts = [p for p in pos\gmatch "[^,]+"]
          cx, cy = tonumber(parts[1]), tonumber(parts[2])
          if cx and cy
            target = @get_piece(cx, cy)
            if target
              target.capturee = true
      @journal = Notation.separer lines[@board_size + 8]


      @selected = nil
      if lines[@board_size + 3] != ""
        parts = [p for p in lines[@board_size + 3]\gmatch "[^,]+"]
        sx, sy = tonumber(parts[1]), tonumber(parts[2])
        @selected = @get_piece sx, sy if sx and sy
      @selected = @active_piece if @active_piece

      @calculate_valid_moves!

return Checkers

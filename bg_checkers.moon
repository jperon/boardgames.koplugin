-- bg_checkers.moon
-- Moteur de jeu pour le Jeu de Dames (générique : américain 8x8 ou international 10x10)
-- Architecture par classes de pièces, inspirée de chess.koplugin

import insert from table
import concat from table
Notation = require "bg_notation"

class Piece
  new: (x, y, @board, @turn, @color, @engine) =>
    @[1], @[2] = x, y
    @board_size = @board.board_size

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
        if @is_opponent(target)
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
          if @is_opponent target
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

    @calculate_valid_moves!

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

  calculate_valid_moves: =>
    @valid_moves = {}
    moves = {}
    captures = {}

    -- If in chain capture, only check moves for that piece
    pieces_to_check = if @active_piece
      {@active_piece}
    else
      @get_player_pieces(@turn)

    for piece in *pieces_to_check
      -- Collect captures
      for c in *piece\find_captures!
        insert captures, c

      -- Collect moves (only if not in chain capture)
      if not @active_piece
        for m in *piece\find_moves!
          insert moves, m

    if #captures > 0
      @valid_moves = captures
      @must_capture = true
    else
      @valid_moves = moves
      @must_capture = false

    if #@valid_moves == 0 and not @active_piece
      -- No moves available for current player -> Loss
      @winner = if @turn == 1 then 2 else 1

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
      @board[cy][cx] = nil
      captured = true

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
  -- piece active, parcours en cours, journal.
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
    insert lines, Notation.joindre @journal
    lines

  deserialize: (lines) =>
    -- Assumes lines[1] (board_size) is already handled by caller to init engine
    if #lines >= @board_size + 7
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
      @journal = Notation.separer lines[@board_size + 7]

      @selected = nil
      if lines[@board_size + 3] != ""
        parts = [p for p in lines[@board_size + 3]\gmatch "[^,]+"]
        sx, sy = tonumber(parts[1]), tonumber(parts[2])
        @selected = @get_piece sx, sy if sx and sy
      @selected = @active_piece if @active_piece

      @calculate_valid_moves!

return Checkers

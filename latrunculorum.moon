-- latrunculorum.moon
-- Game engine for Ludus Latrunculorum (Ancient Roman War Game)
-- Simple capture-based strategy game on 8x8 board

import open from io
import concat, insert from table
DataStorage = require"datastorage"
SAV = "#{DataStorage\getDataDir!}/latrunculorum.sav"

with {}
  joueurs = {2, 1}  -- Switch between players (1=white, 2=black)

  -- Board representation:
  -- 0 = empty
  -- 1 = white piece
  -- 2 = black piece

  .afficher = =>
    concat [ concat(ligne, ",") for ligne in *@plateau ], "\n"

  .charger = =>
    if f = open SAV
      @joueur = tonumber f\read!
      @phase = tonumber f\read!
      cap1 = tonumber f\read!
      cap2 = tonumber f\read!
      @captures = {cap1, cap2}
      pieces_white = tonumber f\read!
      pieces_black = tonumber f\read!
      @pieces_placed = {pieces_white, pieces_black}
      cap_to_remove_1 = tonumber f\read!
      cap_to_remove_2 = tonumber f\read!
      @captured_to_remove = {cap_to_remove_1 or 0, cap_to_remove_2 or 0}
      data = f\read"*a"
      f\close!
      @plateau = [ [ tonumber(val) for val in ligne\gmatch"[^,]+" ] for ligne in data\gmatch"[^\n]+" ]
      @last_move = nil
      @captured_pieces = {}
      @jumping_piece = nil
    @commencer! if not @plateau

  .commencer = =>
    -- Initial empty board
    @plateau = {
      {0, 0, 0, 0, 0, 0, 0, 0}
      {0, 0, 0, 0, 0, 0, 0, 0}
      {0, 0, 0, 0, 0, 0, 0, 0}
      {0, 0, 0, 0, 0, 0, 0, 0}
      {0, 0, 0, 0, 0, 0, 0, 0}
      {0, 0, 0, 0, 0, 0, 0, 0}
      {0, 0, 0, 0, 0, 0, 0, 0}
      {0, 0, 0, 0, 0, 0, 0, 0}
    }
    @joueur = 1  -- White starts (player 1)
    @phase = 1   -- Phase 1: Placement
    @pieces_placed = {0, 0}  -- Count of pieces placed per player
    @captures = {0, 0}  -- Captures per player (only used in phase 2)
    @last_move = nil
    @captured_pieces = {}
    @jumping_piece = nil  -- Piece currently in a jump sequence
    @captured_to_remove = {0, 0}  -- Pieces marked for removal at start of turn

  .count_pieces = =>
    count = {0, 0}
    for ligne in *@plateau
      for cellule in *ligne
        if cellule == 1
          count[1] += 1
        elseif cellule == 2
          count[2] += 1
        elseif cellule == 11  -- White captured
          count[1] += 1
        elseif cellule == 22  -- Black captured
          count[2] += 1
    count

  .get_captures = =>
    @captures

  -- Place a piece during phase 1
  .placer_piece_phase1 = (x, y) =>
    return nil, "Phase 1 terminée" if @phase ~= 1
    return nil, "Position invalida" unless @is_valid_position x, y
    return nil, "Quadratum iam occupatum" if @plateau[y][x] ~= 0

    -- Place piece
    @plateau[y][x] = @joueur
    @pieces_placed[@joueur] += 1

    -- Check if both players have placed all 20 pieces
    if @pieces_placed[1] == 20 and @pieces_placed[2] == 20
      -- Both players done, start phase 2 with white (player 1)
      @phase = 2
      @joueur = 1
    else
      -- Switch to other player
      @joueur = joueurs[@joueur]

    true

  .is_placement_phase = =>
    @phase == 1

  .get_placement_status = =>
    "#{joueurs[@joueur]}: #{@pieces_placed[@joueur]}/20"

  .is_valid_position = (x, y) =>
    x >= 1 and x <= 8 and y >= 1 and y <= 8

  -- Check if a piece belongs to current player (active or captured)
  .is_my_piece = (x, y) =>
    return false unless @is_valid_position x, y
    cell = @plateau[y][x]
    cell == @joueur or cell == @joueur + 10  -- Active or captured

  -- Check if a piece belongs to current player and is active (not captured)
  .is_my_active_piece = (x, y) =>
    return false unless @is_valid_position x, y
    @plateau[y][x] == @joueur

  -- Check if a piece belongs to opponent
  .is_opponent_piece = (x, y) =>
    return false unless @is_valid_position x, y
    opponent = joueurs[@joueur]
    @plateau[y][x] == opponent or @plateau[y][x] == opponent + 10

  -- Get possible simple moves (non-capturing adjacent moves)
  .get_simple_moves = (x, y) =>
    return {} unless @is_my_active_piece x, y  -- Only active pieces can move
    moves = {}
    -- Four orthogonal directions
    for {dx, dy} in *{{-1, 0}, {1, 0}, {0, -1}, {0, 1}}
      nx, ny = x + dx, y + dy
      if @is_valid_position(nx, ny) and @plateau[ny][nx] == 0
        insert moves, {nx, ny}
    moves

  -- Get possible jumps (capturing adjacent pieces)
  .get_jumps = (x, y, exclude_captures={}) =>
    return {} unless @is_my_active_piece x, y  -- Only active pieces can jump
    jumps = {}
    opponent = 3 - @joueur  -- Switch between 1 and 2
    for {dx, dy} in *{{-1, 0}, {1, 0}, {0, -1}, {0, 1}}
      nx, ny = x + dx, y + dy
      -- Check if there's a piece to jump over
      if @is_valid_position(nx, ny) and @plateau[ny][nx] ~= 0
        -- Landing square is after the jumped piece
        lx, ly = nx + dx, ny + dy
        if @is_valid_position(lx, ly) and @plateau[ly][lx] == 0
          -- Check what piece we're jumping over
          jumped_piece = @plateau[ny][nx]
          -- Can only jump over opponent's ACTIVE pieces to create a capture
          if jumped_piece == opponent
            capture_key = "#{nx},#{ny}"
            if not exclude_captures[capture_key]
              insert jumps, {lx, ly, capture: {nx, ny}}
          -- Can jump over own pieces or captured opponent pieces without capturing
          elseif jumped_piece == @joueur or jumped_piece == opponent + 10
            insert jumps, {lx, ly}
    jumps

  -- Get all valid moves for a piece (simple moves or jumps)
  .get_moves = (x, y) =>
    return {} unless @is_my_piece x, y
    jumps = @get_jumps x, y
    -- If jumps available, only return jumps (captures are forced)
    if #jumps > 0
      return jumps
    @get_simple_moves x, y

  -- Check capture conditions (encirclement)
  .check_captures_at_position = (x, y) =>
    captured = {}
    opponent = 3 - @joueur  -- Switch between 1 and 2

    -- Check if opponent piece at (x,y) is surrounded
    if @plateau[y][x] == opponent
      -- Check horizontal encirclement
      if x > 1 and x < 8
        if @plateau[y][x-1] == @joueur and @plateau[y][x+1] == @joueur
          captured[#captured+1] = {x, y}

      -- Check vertical encirclement
      if y > 1 and y < 8
        if @plateau[y-1][x] == @joueur and @plateau[y+1][x] == @joueur
          captured[#captured+1] = {x, y}

      -- Check corner captures (two pieces in adjacent corners)
      if x == 1 and y == 1  -- Top-left corner
        if @plateau[y+1][x] == @joueur and @plateau[y][x+1] == @joueur
          captured[#captured+1] = {x, y}
      elseif x == 8 and y == 1  -- Top-right corner
        if @plateau[y+1][x] == @joueur and @plateau[y][x-1] == @joueur
          captured[#captured+1] = {x, y}
      elseif x == 1 and y == 8  -- Bottom-left corner
        if @plateau[y-1][x] == @joueur and @plateau[y][x+1] == @joueur
          captured[#captured+1] = {x, y}
      elseif x == 8 and y == 8  -- Bottom-right corner
        if @plateau[y-1][x] == @joueur and @plateau[y][x-1] == @joueur
          captured[#captured+1] = {x, y}

    captured

  -- Check all capture conditions after a move
  .check_all_captures = =>
    all_captured = {}
    opponent = 3 - @joueur  -- Switch between 1 and 2

    for y = 1, 8
      for x = 1, 8
        if @plateau[y][x] == opponent
          captured = @check_captures_at_position x, y
          for cap in *captured
            unless all_captured["#{cap[1]},#{cap[2]}"]
              all_captured["#{cap[1]},#{cap[2]}"] = cap

    all_captured

  -- Check captures only adjacent to a specific position (for recent moves)
  .check_captures_around = (x, y) =>
    captured_dict = {}

    -- Check the position itself and the four orthogonal neighbors
    for pos in *{{x, y}, {x-1, y}, {x+1, y}, {x, y-1}, {x, y+1}}
      nx, ny = pos[1], pos[2]
      if @is_valid_position(nx, ny)
        captured = @check_captures_at_position nx, ny
        for cap in *captured
          unless captured_dict["#{cap[1]},#{cap[2]}"]
            captured_dict["#{cap[1]},#{cap[2]}"] = cap

    captured_dict

  -- Remove captured pieces
  .remove_captured_pieces = (captured_dict) =>
    for _, {x, y} in pairs captured_dict
      opponent = 3 - @joueur  -- Switch between 1 and 2
      if @plateau[y][x] == opponent
        -- Mark as captured (opponent + 10), don't remove from board
        @plateau[y][x] = opponent + 10
        @captured_to_remove[@joueur] += 1
      elseif @plateau[y][x] == opponent + 10
        -- Opponent piece was already captured - liberate it (this piece was capturing another)
        @plateau[y][x] = opponent
        @captured_to_remove[@joueur] -= 1

  -- Perform a move
  .placer = (from_x, from_y, to_x, to_y) =>
    unless @is_my_piece(from_x, from_y)
      return nil, "Not your piece"

    unless @is_valid_position(to_x, to_y) and @plateau[to_y][to_x] == 0
      return nil, "Invalid destination"

    -- Check if move is valid
    valid_moves = @get_moves from_x, from_y
    is_valid = false
    jumped_piece = nil

    for move in *valid_moves
      if move[1] == to_x and move[2] == to_y
        is_valid = true
        jumped_piece = move.capture
        break

    unless is_valid
      return nil, "Invalid move"

    -- Execute move
    @plateau[from_y][from_x] = 0
    @plateau[to_y][to_x] = @joueur

    -- If jump captures opponent piece
    if jumped_piece
      opponent = joueurs[@joueur]
      @plateau[jumped_piece[2]][jumped_piece[1]] = opponent + 10  -- Mark as captured
      @captured_to_remove[@joueur] += 1

    -- Check for captures only around the destination (newly created situations)
    captured_dict = @check_captures_around to_x, to_y
    @remove_captured_pieces captured_dict

    @last_move = {from_x, from_y, to_x, to_y, captures: @captures[@joueur]}

    -- Check if move was a jump and more jumps are possible
    if jumped_piece
      further_jumps = @get_jumps to_x, to_y

      if #further_jumps > 0
        -- More jumps available - keep piece selected for multi-jump
        @jumping_piece = {to_x, to_y}
        return true, "jump_sequence"

    -- Regular move or no more jumps - end turn
    @jumping_piece = nil
    @joueur = joueurs[@joueur]

    -- At the start of new turn, previous player must remove captured pieces
    @captures[@joueur] = @captured_to_remove[@joueur]
    @captured_to_remove[@joueur] = 0

    return true

  .remove_captured_piece = (x, y) =>
    -- Remove a captured piece from the board
    opponent = joueurs[@joueur]
    if @plateau[y][x] == opponent + 10  -- Is captured
      @plateau[y][x] = 0
      @captures[@joueur] -= 1
      @captured_to_remove[@joueur] -= 1
      return true
    false

  .coup_possible = =>
    -- Check if current player has legal moves
    for y = 1, 8
      for x = 1, 8
        if @plateau[y][x] == @joueur
          moves = @get_moves x, y
          if #moves > 0
            return true
    false

  .end_jump_sequence = =>
    -- Force end of multi-jump sequence
    @jumping_piece = nil
    @joueur = joueurs[@joueur]
    true

  .game_over = =>
    white_pieces, black_pieces = @count_pieces!

    -- Check if either player reduced to 1 piece
    if white_pieces == 1 or black_pieces == 1
      return true, white_pieces == 1 and 2 or 1  -- Return winner (opposite of who has 1 piece)

    -- Check if current player has no legal moves
    unless @coup_possible!
      -- Other player wins
      winner = joueurs[@joueur]
      return true, winner

    false

  .sauver = =>
    if f = open SAV, "w"
      f\write "#{@joueur}\n"
      f\write "#{@phase}\n"
      f\write "#{@captures[1]}\n"
      f\write "#{@captures[2]}\n"
      f\write "#{@pieces_placed[1]}\n"
      f\write "#{@pieces_placed[2]}\n"
      f\write "#{@captured_to_remove[1]}\n"
      f\write "#{@captured_to_remove[2]}\n"
      f\write @afficher!
      f\close!

  .scores = =>
    @captures or {0, 0}

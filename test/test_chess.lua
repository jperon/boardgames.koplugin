local helpers = require('test.helpers')
local sub, len
do
  local _obj_0 = require(".bg_utf8")
  sub, len = _obj_0.sub, _obj_0.len
end
local jeu = require('chess')
_G.jeu = jeu
local pos
pos = function(notation)
  local file = notation:sub(1, 1):byte() % 32
  local rank = tonumber(notation:sub(2, 2))
  local y = 9 - rank
  return {
    file,
    y
  }
end
local replace_col
replace_col = function(s, x, ch)
  return sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len(s))
end
local make_promotion_board
make_promotion_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[7] = replace_col(lines[7], 5, "♙")
  lines[8] = replace_col(lines[8], 1, "♔")
  lines[1] = replace_col(lines[1], 1, "♚")
  return lines
end
local testPromotion
testPromotion = function()
  jeu:creer_plateau(make_promotion_board())
  jeu.joueur = 1
  local piece_at_e7 = helpers.debugBoard(jeu.plateau, "e7")
  helpers.assertEqual(piece_at_e7, "P", "pawn must be at e7, but found " .. tostring(piece_at_e7))
  local ppos = pos("e7")
  local res1 = jeu:toucher({
    ppos[1],
    ppos[2]
  })
  assert(res1, "pawn should be selectable at e7")
  local ppos_end = pos("e8")
  local res = jeu:toucher({
    ppos_end[1],
    ppos_end[2]
  })
  assert(res, "pawn should be able to move forward and promote")
  assert(jeu.a_promouvoir, "pawn should be flagged for promotion")
  jeu.a_promouvoir:promouvoir(jeu.Dame)
  local promoted = jeu.plateau[ppos_end[2]][ppos_end[1]]
  return assert(promoted and promoted._let == "D", "promotion to queen failed")
end
local make_castle_board
make_castle_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[1] = replace_col(lines[1], 5, "♔")
  lines[1] = replace_col(lines[1], 8, "♖")
  lines[8] = replace_col(lines[8], 5, "♚")
  return lines
end
local testCastling
testCastling = function()
  jeu:creer_plateau(make_castle_board())
  jeu.joueur = 1
  local e1_piece = helpers.debugBoard(jeu.plateau, "e1")
  local h1_piece = helpers.debugBoard(jeu.plateau, "h1")
  helpers.assertEqual(e1_piece, "R", "king must be on e1, but found " .. tostring(e1_piece))
  helpers.assertEqual(h1_piece, "T", "rook must be on h1, but found " .. tostring(h1_piece))
  local e1pos = pos("e1")
  local res1 = jeu:toucher({
    e1pos[1],
    e1pos[2]
  })
  assert(res1, "king should be selectable at e1")
  local g1pos = pos("g1")
  local res = jeu:toucher({
    g1pos[1],
    g1pos[2]
  })
  assert(res, "castling should be legal on this setup")
  local g1 = pos("g1")
  local f1 = pos("f1")
  local king = jeu.plateau[g1[2]][g1[1]]
  local rook = jeu.plateau[f1[2]][f1[1]]
  assert(king and king._let == "R", "king should be at g1 after castling")
  return assert(rook and rook._let == "T", "rook should be at f1 after castling")
end
local en_passant_board
en_passant_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[5] = replace_col(lines[5], 5, "♙")
  lines[7] = replace_col(lines[7], 4, "♟")
  lines[8] = replace_col(lines[8], 1, "♔")
  lines[1] = replace_col(lines[1], 8, "♚")
  return lines
end
local testEnPassant
testEnPassant = function()
  jeu:creer_plateau(en_passant_board())
  jeu.joueur = 2
  local d7_piece = helpers.debugBoard(jeu.plateau, "d7")
  local e5_piece = helpers.debugBoard(jeu.plateau, "e5")
  helpers.assertEqual(d7_piece, "P", "black pawn must be at d7, but found " .. tostring(d7_piece))
  helpers.assertEqual(e5_piece, "P", "white pawn must be at e5, but found " .. tostring(e5_piece))
  local d7pos = pos("d7")
  local res1 = jeu:toucher({
    d7pos[1],
    d7pos[2]
  })
  assert(res1, "black pawn should be selectable")
  local d5pos = pos("d5")
  local moved = jeu:toucher({
    d5pos[1],
    d5pos[2]
  })
  assert(moved, "black pawn should be able to move two squares")
  jeu.joueur = 1
  local e5pos = pos("e5")
  local res2 = jeu:toucher({
    e5pos[1],
    e5pos[2]
  })
  assert(res2, "white pawn should be selectable")
  local d6pos = pos("d6")
  local moved2 = jeu:toucher({
    d6pos[1],
    d6pos[2]
  })
  assert(moved2, "white pawn should be able to capture en passant")
  local dp = pos("d5")
  return assert(not jeu.plateau[dp[2]][dp[1]], "black pawn should be removed by en passant")
end
local check_reveal_board
check_reveal_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[1] = replace_col(lines[1], 5, "♔")
  lines[2] = replace_col(lines[2], 5, "♘")
  lines[8] = replace_col(lines[8], 5, "♜")
  return lines
end
local testCheckPreventMove
testCheckPreventMove = function()
  jeu:creer_plateau(check_reveal_board())
  jeu.joueur = 1
  local e2_piece = helpers.debugBoard(jeu.plateau, "e2")
  local e1_piece = helpers.debugBoard(jeu.plateau, "e1")
  local e8_piece = helpers.debugBoard(jeu.plateau, "e8")
  helpers.assertEqual(e2_piece, "C", "knight must be at e2, but found " .. tostring(e2_piece))
  helpers.assertEqual(e1_piece, "R", "king must be at e1, but found " .. tostring(e1_piece))
  helpers.assertEqual(e8_piece, "T", "rook must be at e8, but found " .. tostring(e8_piece))
  local e2pos = pos("e2")
  local res1 = jeu:toucher({
    e2pos[1],
    e2pos[2]
  })
  assert(res1, "knight should be selectable")
  local g3pos = pos("g3")
  local guard = jeu:toucher({
    g3pos[1],
    g3pos[2]
  })
  return assert(not guard, "move leaving king in check should be disallowed")
end
local pawn_opening_board
pawn_opening_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[2] = replace_col(lines[2], 5, "♙")
  lines[4] = replace_col(lines[4], 4, "♟")
  lines[1] = replace_col(lines[1], 8, "♔")
  lines[8] = replace_col(lines[8], 1, "♚")
  return lines
end
local testPawnOpeningMove
testPawnOpeningMove = function()
  jeu:creer_plateau(pawn_opening_board())
  jeu.joueur = 1
  local e2pos = pos("e2")
  local piece_at_e2 = helpers.debugBoard(jeu.plateau, "e2")
  helpers.assertTrue(piece_at_e2 ~= "empty", "Setup: white pawn should be at e2, but found " .. tostring(piece_at_e2))
  local res1 = jeu:toucher({
    e2pos[1],
    e2pos[2]
  })
  helpers.assertTrue(res1, "ERROR: pawn at e2 should be selectable (has no legal moves? board setup incomplete?)")
  local e4pos = pos("e4")
  local res = jeu:toucher({
    e4pos[1],
    e4pos[2]
  })
  helpers.assertTrue(res, "ERROR: pawn should move 2 squares from e2 to e4 (path blocked or move invalid?)")
  local pawn = jeu.plateau[e4pos[2]][e4pos[1]]
  return helpers.assertTrue(pawn and pawn._let == "P", "VERIFY: white pawn should be at e4, but found " .. tostring(pawn and pawn._let or 'empty'))
end
local simple_capture_board
simple_capture_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[4] = replace_col(lines[4], 5, "♙")
  local line5 = "        "
  line5 = replace_col(line5, 4, "♟")
  line5 = replace_col(line5, 6, "♟")
  lines[5] = line5
  lines[1] = replace_col(lines[1], 8, "♔")
  lines[8] = replace_col(lines[8], 1, "♚")
  return lines
end
local testSimpleCapture
testSimpleCapture = function()
  jeu:creer_plateau(simple_capture_board())
  jeu.joueur = 1
  local e4pos = pos("e4")
  local piece_at_e4 = helpers.debugBoard(jeu.plateau, "e4")
  local d5pos = pos("d5")
  local piece_at_d5 = helpers.debugBoard(jeu.plateau, "d5")
  helpers.assertTrue(piece_at_e4 ~= "empty", "Setup: white pawn should be at e4, but found " .. tostring(piece_at_e4))
  helpers.assertTrue(piece_at_d5 ~= "empty", "Setup: black pawn should be at d5, but found " .. tostring(piece_at_d5))
  local res1 = jeu:toucher({
    e4pos[1],
    e4pos[2]
  })
  helpers.assertTrue(res1, "ERROR: white pawn at e4 should be selectable (no legal capture moves? board setup incomplete?)")
  local res = jeu:toucher({
    d5pos[1],
    d5pos[2]
  })
  helpers.assertTrue(res, "ERROR: white pawn should capture black pawn at d5 (capture not recognized as legal?)")
  local pawn = jeu.plateau[d5pos[2]][d5pos[1]]
  return helpers.assertTrue(pawn and pawn._let == "P", "VERIFY: white pawn should be at d5, but found " .. tostring(pawn and pawn._let or 'empty'))
end
local bishop_move_board
bishop_move_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[1] = replace_col(lines[1], 3, "♗")
  lines[4] = replace_col(lines[4], 6, "♟")
  lines[1] = replace_col(lines[1], 8, "♔")
  lines[8] = replace_col(lines[8], 1, "♚")
  return lines
end
local testBishopMove
testBishopMove = function()
  jeu:creer_plateau(bishop_move_board())
  jeu.joueur = 1
  local c1pos = pos("c1")
  local piece_at_c1 = helpers.debugBoard(jeu.plateau, "c1")
  local f4pos = pos("f4")
  local piece_at_f4 = helpers.debugBoard(jeu.plateau, "f4")
  helpers.assertTrue(piece_at_c1 ~= "empty", "Setup: white bishop should be at c1, but found " .. tostring(piece_at_c1))
  helpers.assertTrue(piece_at_f4 ~= "empty", "Setup: black pawn (target) should be at f4, but found " .. tostring(piece_at_f4))
  local res1 = jeu:toucher({
    c1pos[1],
    c1pos[2]
  })
  helpers.assertTrue(res1, "ERROR: bishop at c1 should be selectable (no legal moves? board setup incomplete?)")
  local res = jeu:toucher({
    f4pos[1],
    f4pos[2]
  })
  helpers.assertTrue(res, "ERROR: bishop should move diagonally from c1 to f4 (path blocked or move invalid?)")
  local bishop = jeu.plateau[f4pos[2]][f4pos[1]]
  return helpers.assertTrue(bishop and bishop._let == "F", "VERIFY: bishop should be at f4, but found " .. tostring(bishop and bishop._let or 'empty'))
end
local knight_move_board
knight_move_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  local line1 = "        "
  line1 = replace_col(line1, 2, "♘")
  line1 = replace_col(line1, 8, "♔")
  lines[1] = line1
  lines[3] = replace_col(lines[3], 3, "♟")
  lines[8] = replace_col(lines[8], 1, "♚")
  return lines
end
local testKnightMove
testKnightMove = function()
  jeu:creer_plateau(knight_move_board())
  jeu.joueur = 1
  local b1pos = pos("b1")
  local piece_at_b1 = helpers.debugBoard(jeu.plateau, "b1")
  local c3pos = pos("c3")
  local piece_at_c3 = helpers.debugBoard(jeu.plateau, "c3")
  helpers.assertTrue(piece_at_b1 ~= "empty", "Setup: white knight should be at b1, but found " .. tostring(piece_at_b1))
  helpers.assertTrue(piece_at_c3 ~= "empty", "Setup: black pawn (target) should be at c3, but found " .. tostring(piece_at_c3))
  local res1 = jeu:toucher({
    b1pos[1],
    b1pos[2]
  })
  helpers.assertTrue(res1, "ERROR: knight at b1 should be selectable (no legal moves? board setup incomplete?)")
  local res = jeu:toucher({
    c3pos[1],
    c3pos[2]
  })
  helpers.assertTrue(res, "ERROR: knight should move from b1 to c3 (path blocked or L-move not recognized?)")
  local knight = jeu.plateau[c3pos[2]][c3pos[1]]
  return helpers.assertTrue(knight and knight._let == "C", "VERIFY: knight should be at c3, but found " .. tostring(knight and knight._let or 'empty'))
end
local queenside_castle_board
queenside_castle_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[1] = replace_col(lines[1], 5, "♔")
  lines[1] = replace_col(lines[1], 1, "♖")
  lines[8] = replace_col(lines[8], 5, "♚")
  return lines
end
local testQueensideCastling
testQueensideCastling = function()
  jeu:creer_plateau(queenside_castle_board())
  jeu.joueur = 1
  local e1pos = pos("e1")
  local res1 = jeu:toucher({
    e1pos[1],
    e1pos[2]
  })
  assert(res1, "king should be selectable")
  local c1pos = pos("c1")
  local res = jeu:toucher({
    c1pos[1],
    c1pos[2]
  })
  assert(res, "queenside castling should be legal")
  local c1 = pos("c1")
  local d1 = pos("d1")
  local king = jeu.plateau[c1[2]][c1[1]]
  local rook = jeu.plateau[d1[2]][d1[1]]
  assert(king and king._let == "R", "king should be at c1 after queenside castling")
  return assert(rook and rook._let == "T", "rook should be at d1 after queenside castling")
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("Initial board", function()
  jeu:commencer()
  local count = #jeu:pieces()
  return helpers.assertEqual(count, 32)
end))
push(helpers.runTest("Promotion", testPromotion))
push(helpers.runTest("Castling", testCastling))
push(helpers.runTest("EnPassant", testEnPassant))
push(helpers.runTest("Prevent illegal move leaving king in check", testCheckPreventMove))
push(helpers.runTest("Pawn opening two-square move", testPawnOpeningMove))
push(helpers.runTest("Simple capture", testSimpleCapture))
push(helpers.runTest("Bishop diagonal move", testBishopMove))
push(helpers.runTest("Knight L-shaped move", testKnightMove))
push(helpers.runTest("Queenside castling", testQueensideCastling))
local rook_move_board
rook_move_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  local line1 = "        "
  line1 = replace_col(line1, 1, "♖")
  line1 = replace_col(line1, 8, "♔")
  lines[1] = line1
  lines[5] = replace_col(lines[5], 1, "♟")
  lines[8] = replace_col(lines[8], 5, "♚")
  return lines
end
local testRookMove
testRookMove = function()
  jeu:creer_plateau(rook_move_board())
  jeu.joueur = 1
  local a1pos = pos("a1")
  local a5pos = pos("a5")
  local piece_at_a1 = helpers.debugBoard(jeu.plateau, "a1")
  local piece_at_a5 = helpers.debugBoard(jeu.plateau, "a5")
  helpers.assertTrue(piece_at_a1 ~= "empty", "Setup: white rook should be at a1, but found " .. tostring(piece_at_a1))
  helpers.assertTrue(piece_at_a5 ~= "empty", "Setup: black pawn (target) should be at a5, but found " .. tostring(piece_at_a5))
  local res1 = jeu:toucher({
    a1pos[1],
    a1pos[2]
  })
  helpers.assertTrue(res1, "ERROR: rook at a1 should be selectable (no legal moves?)")
  local res = jeu:toucher({
    a5pos[1],
    a5pos[2]
  })
  helpers.assertTrue(res, "ERROR: rook should move vertically from a1 to a5 (vertical movement not recognized?)")
  local rook = jeu.plateau[a5pos[2]][a5pos[1]]
  return helpers.assertTrue(rook and rook._let == "T", "VERIFY: rook should be at a5, but found " .. tostring(rook and rook._let or 'empty'))
end
local queen_move_board
queen_move_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[1] = replace_col(lines[1], 4, "♕")
  lines[4] = replace_col(lines[4], 7, "♟")
  lines[1] = replace_col(lines[1], 8, "♔")
  lines[8] = replace_col(lines[8], 5, "♚")
  return lines
end
local testQueenMove
testQueenMove = function()
  jeu:creer_plateau(queen_move_board())
  jeu.joueur = 1
  local d1pos = pos("d1")
  local g4pos = pos("g4")
  local piece_at_d1 = helpers.debugBoard(jeu.plateau, "d1")
  local piece_at_g4 = helpers.debugBoard(jeu.plateau, "g4")
  helpers.assertTrue(piece_at_d1 ~= "empty", "Setup: white queen should be at d1, but found " .. tostring(piece_at_d1))
  helpers.assertTrue(piece_at_g4 ~= "empty", "Setup: black pawn (target) should be at g4, but found " .. tostring(piece_at_g4))
  local res1 = jeu:toucher({
    d1pos[1],
    d1pos[2]
  })
  helpers.assertTrue(res1, "ERROR: queen at d1 should be selectable (no legal moves?)")
  local res = jeu:toucher({
    g4pos[1],
    g4pos[2]
  })
  helpers.assertTrue(res, "ERROR: queen should move diagonally from d1 to g4 (diagonal movement not recognized?)")
  local queen = jeu.plateau[g4pos[2]][g4pos[1]]
  return helpers.assertTrue(queen and queen._let == "D", "VERIFY: queen should be at g4, but found " .. tostring(queen and queen._let or 'empty'))
end
local blocked_piece_board
blocked_piece_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[2] = replace_col(lines[2], 5, "♙")
  lines[3] = replace_col(lines[3], 5, "♙")
  lines[1] = replace_col(lines[1], 8, "♔")
  lines[8] = replace_col(lines[8], 1, "♚")
  return lines
end
local testBlockedPiece
testBlockedPiece = function()
  jeu:creer_plateau(blocked_piece_board())
  jeu.joueur = 1
  local e2pos = pos("e2")
  local piece_at_e2 = helpers.debugBoard(jeu.plateau, "e2")
  local piece_at_e3 = helpers.debugBoard(jeu.plateau, "e3")
  helpers.assertTrue(piece_at_e2 ~= "empty", "Setup: white pawn should be at e2")
  helpers.assertTrue(piece_at_e3 ~= "empty", "Setup: white pawn should be at e3 (blocker)")
  local res1 = jeu:toucher({
    e2pos[1],
    e2pos[2]
  })
  return helpers.assertTrue(not res1, "EDGE CASE: blocked pawn should not be selectable (has no legal moves)")
end
local capture_own_piece_board
capture_own_piece_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  lines[4] = replace_col(lines[4], 5, "♙")
  lines[5] = replace_col(lines[5], 4, "♙")
  lines[1] = replace_col(lines[1], 8, "♔")
  lines[8] = replace_col(lines[8], 1, "♚")
  return lines
end
local testCannotCaptureOwnPiece
testCannotCaptureOwnPiece = function()
  jeu:creer_plateau(capture_own_piece_board())
  jeu.joueur = 1
  local e4pos = pos("e4")
  local res1 = jeu:toucher({
    e4pos[1],
    e4pos[2]
  })
  assert(res1, "pawn at e4 should be selectable")
  local d5pos = pos("d5")
  local res = jeu:toucher({
    d5pos[1],
    d5pos[2]
  })
  return helpers.assertTrue(not res, "EDGE CASE: cannot capture own piece at d5")
end
local blocking_capture_board
blocking_capture_board = function()
  local lines
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lines = _accum_0
  end
  local line1 = "        "
  line1 = replace_col(line1, 1, "♖")
  line1 = replace_col(line1, 7, "♔")
  lines[1] = line1
  lines[3] = replace_col(lines[3], 1, "♟")
  lines[8] = replace_col(lines[8], 5, "♚")
  return lines
end
local testBlockingCapture
testBlockingCapture = function()
  jeu:creer_plateau(blocking_capture_board())
  jeu.piece = nil
  jeu.joueur = 1
  local res1 = jeu:toucher("a1")
  helpers.assertTrue(res1, "ERROR: rook at a1 not selectable (no legal moves?)")
  local res = jeu:toucher("a3")
  helpers.assertTrue(res, "EDGE CASE: rook should capture blocking piece at a3 on vertical path")
  local rook = jeu.plateau[9 - 3][1]
  return helpers.assertTrue(rook and rook._let == "T", "rook should be at a3 after capturing")
end
push(helpers.runTest("Rook straight line movement", testRookMove))
push(helpers.runTest("Queen diagonal movement", testQueenMove))
push(helpers.runTest("Blocked piece (no legal moves)", testBlockedPiece))
push(helpers.runTest("Cannot capture own piece", testCannotCaptureOwnPiece))
push(helpers.runTest("Blocking piece capture", testBlockingCapture))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

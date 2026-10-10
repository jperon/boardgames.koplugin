#!/usr/bin/env moon
helpers = require 'test.helpers'
import sub, len from require".bg_utf8"

jeu = require 'chess'
_G.jeu = jeu  -- Make jeu global so helpers can access it

-- Helper to convert chess notation (e.g., "e7") to {x, y} coordinates
-- Note: the game uses y = 8 + 1 - rank (so rank 7 => y=2, rank 1 => y=8)
pos = (notation) ->
  file = notation\sub(1, 1)\byte! % 32  -- a=1, b=2, ..., h=8
  rank = tonumber notation\sub(2, 2)    -- 1-8
  y = 9 - rank  -- convert rank to y coordinate (8+1-rank = 9-rank)
  {file, y}  -- return {x, y}

-- Replace a character at column x (1-based) in a unicode string
replace_col = (s, x, ch) ->
  sub(s, 1, x-1) .. ch .. sub(s, x+1, len s)

-- Build a board with a single white pawn at e7 and kings in corners
make_promotion_board = ->
  lines = ["        " for i = 1, 8]
  -- The Position class converts: y = 8 + 1 - rank
  -- So rank 7 => y = 8 + 1 - 7 = 2
  -- creer_plateau uses rpairs: lines[i] becomes plateau[9-i]
  -- So to get plateau[2], we need to put in lines[7] (since 9 - 7 = 2)
  lines[7] = replace_col(lines[7], 5, "♙")  -- white pawn at e7 (should end up at plateau[2])
  lines[8] = replace_col(lines[8], 1, "♔")  -- white king at a1 (should end up at plateau[1])
  lines[1] = replace_col(lines[1], 1, "♚")  -- black king on a8 (should end up at plateau[8])
  lines

-- Test promotion: promote to queen
testPromotion = ->
  jeu\creer_plateau make_promotion_board!
  jeu.joueur = 1 -- white
  -- Precondition: ensure pawn is on e7
  piece_at_e7 = helpers.debugBoard jeu.plateau, "e7"
  helpers.assertEqual piece_at_e7, "P", "pawn must be at e7, but found #{piece_at_e7}"
  -- Select pawn at e7 and move to e8 (use {x,y} coordinates)
  ppos = pos"e7"
  res1 = jeu\toucher{ppos[1], ppos[2]}
  assert res1, "pawn should be selectable at e7"
  ppos_end = pos"e8"
  res = jeu\toucher{ppos_end[1], ppos_end[2]}
  assert res, "pawn should be able to move forward and promote"
  assert jeu.a_promouvoir, "pawn should be flagged for promotion"
  jeu.a_promouvoir\promouvoir jeu.Dame
  promoted = jeu.plateau[ppos_end[2]][ppos_end[1]]
  assert promoted and promoted._let == "D", "promotion to queen failed"

-- Build a board for castling kingside for white
make_castle_board = ->
  lines = ["        " for i = 1, 8]
  -- Rank 1 => y = 9 - 1 = 8, so rank 1 pieces go in lines[1] (9 - 8 = 1)
  lines[1] = replace_col(lines[1], 5, "♔")  -- king at e1
  lines[1] = replace_col(lines[1], 8, "♖")  -- rook at h1
  -- Rank 8 => y = 9 - 8 = 1, so rank 8 pieces go in lines[8] (9 - 1 = 8)
  lines[8] = replace_col(lines[8], 5, "♚")  -- black king on e8
  lines

testCastling = ->
  jeu\creer_plateau make_castle_board!
  jeu.joueur = 1 -- white
  -- Precondition: ensure king and rook are on e1/h1
  e1_piece = helpers.debugBoard jeu.plateau, "e1"
  h1_piece = helpers.debugBoard jeu.plateau, "h1"
  helpers.assertEqual e1_piece, "R", "king must be on e1, but found #{e1_piece}"
  helpers.assertEqual h1_piece, "T", "rook must be on h1, but found #{h1_piece}"
  -- Select king at e1 and move to g1 (kingside castle)
  e1pos = pos"e1"
  res1 = jeu\toucher{e1pos[1], e1pos[2]}
  assert res1, "king should be selectable at e1"
  g1pos = pos"g1"
  res = jeu\toucher{g1pos[1], g1pos[2]}
  assert res, "castling should be legal on this setup"
  g1 = pos"g1"
  f1 = pos"f1"
  king = jeu.plateau[g1[2]][g1[1]]
  rook = jeu.plateau[f1[2]][f1[1]]
  -- Sanity checks: king at g1, rook at f1
  assert king and king._let == "R", "king should be at g1 after castling"
  assert rook and rook._let == "T", "rook should be at f1 after castling"

-- Build a board for en passant test
en_passant_board = ->
  lines = ["        " for i = 1, 8]
  -- Rank 5 => y = 9 - 5 = 4, so put in lines[5] (9 - 4 = 5)
  -- Rank 7 => y = 9 - 7 = 2, so put in lines[7] (9 - 2 = 7)
  lines[5] = replace_col(lines[5], 5, "♙")  -- white pawn at e5
  lines[7] = replace_col(lines[7], 4, "♟")  -- black pawn at d7
  -- Kings
  lines[8] = replace_col(lines[8], 1, "♔")  -- white king on a1
  lines[1] = replace_col(lines[1], 8, "♚")  -- black king on h8
  lines

testEnPassant = ->
  jeu\creer_plateau en_passant_board!
  jeu.joueur = 2 -- black to move
  -- Precondition: black pawn at d7 and e5 occupied by white pawn
  d7_piece = helpers.debugBoard jeu.plateau, "d7"
  e5_piece = helpers.debugBoard jeu.plateau, "e5"
  helpers.assertEqual d7_piece, "P", "black pawn must be at d7, but found #{d7_piece}"
  helpers.assertEqual e5_piece, "P", "white pawn must be at e5, but found #{e5_piece}"
  -- Black pawn moves d7 to d5
  d7pos = pos"d7"
  res1 = jeu\toucher{d7pos[1], d7pos[2]}
  assert res1, "black pawn should be selectable"
  d5pos = pos"d5"
  moved = jeu\toucher{d5pos[1], d5pos[2]}
  assert moved, "black pawn should be able to move two squares"
  -- Now white captures en passant: pawn e5 -> d6
  jeu.joueur = 1
  e5pos = pos"e5"
  res2 = jeu\toucher{e5pos[1], e5pos[2]}
  assert res2, "white pawn should be selectable"
  d6pos = pos"d6"
  moved2 = jeu\toucher{d6pos[1], d6pos[2]}
  assert moved2, "white pawn should be able to capture en passant"
  -- After en passant, the black pawn on d5 must be removed
  dp = pos"d5"
  assert not jeu.plateau[dp[2]][dp[1]], "black pawn should be removed by en passant"

-- Test that illegal move leaving king in check is reverted
check_reveal_board = ->
  lines = ["        " for i = 1, 8]
  -- Rank 1 => y = 9 - 1 = 8, put in lines[1]
  -- Rank 2 => y = 9 - 2 = 7, put in lines[2]
  -- Rank 8 => y = 9 - 8 = 1, put in lines[8]
  lines[1] = replace_col(lines[1], 5, "♔")  -- white king at e1
  lines[2] = replace_col(lines[2], 5, "♘")  -- white knight at e2
  lines[8] = replace_col(lines[8], 5, "♜")  -- black rook at e8
  lines

testCheckPreventMove = ->
  jeu\creer_plateau check_reveal_board!
  jeu.joueur = 1
  -- Precondition: knight at e2, king at e1, black rook at e8
  e2_piece = helpers.debugBoard jeu.plateau, "e2"
  e1_piece = helpers.debugBoard jeu.plateau, "e1"
  e8_piece = helpers.debugBoard jeu.plateau, "e8"
  helpers.assertEqual e2_piece, "C", "knight must be at e2, but found #{e2_piece}"
  helpers.assertEqual e1_piece, "R", "king must be at e1, but found #{e1_piece}"
  helpers.assertEqual e8_piece, "T", "rook must be at e8, but found #{e8_piece}"
  -- Try move knight away from e2 to g3 (should be disallowed because king would be in check)
  e2pos = pos"e2"
  res1 = jeu\toucher{e2pos[1], e2pos[2]}
  assert res1, "knight should be selectable"
  g3pos = pos"g3"
  guard = jeu\toucher{g3pos[1], g3pos[2]}
  -- Because the move would expose king to rook at e8, it should be reverted
  assert not guard, "move leaving king in check should be disallowed"

-- Build a board for testing pawn initial two-square move
pawn_opening_board = ->
  lines = ["        " for i = 1, 8]
  -- White pawn at e2 (rank 2 => y = 9-2 = 7 => lines[2])
  lines[2] = replace_col(lines[2], 5, "♙")  -- white pawn at e2
  -- Black pawn at d4 (rank 4 => y = 9-4 = 5 => lines[4])
  lines[4] = replace_col(lines[4], 4, "♟")  -- black pawn at d4
  -- Kings (rank 1 => lines[1], rank 8 => lines[8])
  lines[1] = replace_col(lines[1], 8, "♔")  -- white king on h1
  lines[8] = replace_col(lines[8], 1, "♚")  -- black king on a8
  lines

testPawnOpeningMove = ->
  jeu\creer_plateau pawn_opening_board!
  jeu.joueur = 1
  -- Pawn at e2 should be able to move 2 squares to e4
  e2pos = pos"e2"
  piece_at_e2 = helpers.debugBoard jeu.plateau, "e2"
  helpers.assertTrue piece_at_e2 != "empty", "Setup: white pawn should be at e2, but found #{piece_at_e2}"
  res1 = jeu\toucher{e2pos[1], e2pos[2]}
  helpers.assertTrue res1, "ERROR: pawn at e2 should be selectable (has no legal moves? board setup incomplete?)"
  e4pos = pos"e4"
  res = jeu\toucher{e4pos[1], e4pos[2]}
  helpers.assertTrue res, "ERROR: pawn should move 2 squares from e2 to e4 (path blocked or move invalid?)"
  -- Verify pawn is at e4
  pawn = jeu.plateau[e4pos[2]][e4pos[1]]
  helpers.assertTrue pawn and pawn._let == "P", "VERIFY: white pawn should be at e4, but found #{pawn and pawn._let or 'empty'}"

-- Build a board for testing simple capture
simple_capture_board = ->
  lines = ["        " for i = 1, 8]
  -- White pawn at e4 (rank 4 => y = 9-4 = 5 => lines[9-5] = lines[4])
  lines[4] = replace_col(lines[4], 5, "♙")  -- white pawn at e4
  -- Black pawn at d5 (rank 5 => y = 9-5 = 4 => lines[9-4] = lines[5])
  -- Black pawn at f5 (rank 5 => lines[5])
  line5 = "        "
  line5 = replace_col(line5, 4, "♟")  -- black pawn at d5
  line5 = replace_col(line5, 6, "♟")  -- black pawn at f5
  lines[5] = line5
  -- Kings
  lines[1] = replace_col(lines[1], 8, "♔")  -- white king on h1
  lines[8] = replace_col(lines[8], 1, "♚")  -- black king on a8
  lines

testSimpleCapture = ->
  jeu\creer_plateau simple_capture_board!
  jeu.joueur = 1
  -- White pawn captures black pawn diagonally
  e4pos = pos"e4"
  piece_at_e4 = helpers.debugBoard jeu.plateau, "e4"
  d5pos = pos"d5"
  piece_at_d5 = helpers.debugBoard jeu.plateau, "d5"
  helpers.assertTrue piece_at_e4 != "empty", "Setup: white pawn should be at e4, but found #{piece_at_e4}"
  helpers.assertTrue piece_at_d5 != "empty", "Setup: black pawn should be at d5, but found #{piece_at_d5}"
  res1 = jeu\toucher{e4pos[1], e4pos[2]}
  helpers.assertTrue res1, "ERROR: white pawn at e4 should be selectable (no legal capture moves? board setup incomplete?)"
  res = jeu\toucher{d5pos[1], d5pos[2]}
  helpers.assertTrue res, "ERROR: white pawn should capture black pawn at d5 (capture not recognized as legal?)"
  -- Verify white pawn is at d5 and black pawn is gone
  pawn = jeu.plateau[d5pos[2]][d5pos[1]]
  helpers.assertTrue pawn and pawn._let == "P", "VERIFY: white pawn should be at d5, but found #{pawn and pawn._let or 'empty'}"

-- Build a board for testing bishop diagonal movement
bishop_move_board = ->
  lines = ["        " for i = 1, 8]
  -- White bishop at c1 (rank 1 => lines[1])
  lines[1] = replace_col(lines[1], 3, "♗")  -- white bishop at c1
  -- Black pawn at f4 (rank 4 => y = 9-4 = 5 => lines[9-5] = lines[4])
  lines[4] = replace_col(lines[4], 6, "♟")  -- black pawn at f4
  -- Kings
  lines[1] = replace_col(lines[1], 8, "♔")  -- white king on h1 (also rank 1)
  lines[8] = replace_col(lines[8], 1, "♚")  -- black king on a8
  lines

testBishopMove = ->
  jeu\creer_plateau bishop_move_board!
  jeu.joueur = 1
  -- Bishop at c1 moves diagonally to f4
  c1pos = pos"c1"
  piece_at_c1 = helpers.debugBoard jeu.plateau, "c1"
  f4pos = pos"f4"
  piece_at_f4 = helpers.debugBoard jeu.plateau, "f4"
  helpers.assertTrue piece_at_c1 != "empty", "Setup: white bishop should be at c1, but found #{piece_at_c1}"
  helpers.assertTrue piece_at_f4 != "empty", "Setup: black pawn (target) should be at f4, but found #{piece_at_f4}"
  res1 = jeu\toucher{c1pos[1], c1pos[2]}
  helpers.assertTrue res1, "ERROR: bishop at c1 should be selectable (no legal moves? board setup incomplete?)"
  res = jeu\toucher{f4pos[1], f4pos[2]}
  helpers.assertTrue res, "ERROR: bishop should move diagonally from c1 to f4 (path blocked or move invalid?)"
  -- Verify bishop is at f4
  bishop = jeu.plateau[f4pos[2]][f4pos[1]]
  helpers.assertTrue bishop and bishop._let == "F", "VERIFY: bishop should be at f4, but found #{bishop and bishop._let or 'empty'}"

-- Build a board for testing knight movement
knight_move_board = ->
  lines = ["        " for i = 1, 8]
  -- White knight at b1 and white king at h1 (rank 1)
  line1 = "        "
  line1 = replace_col(line1, 2, "♘")  -- knight at b1
  line1 = replace_col(line1, 8, "♔")  -- king at h1
  lines[1] = line1
  -- Black pawn at c3 (rank 3 => y = 9-3 = 6 => lines[9-6] = lines[3])
  lines[3] = replace_col(lines[3], 3, "♟")  -- black pawn at c3
  -- Black king at a8 (rank 8)
  lines[8] = replace_col(lines[8], 1, "♚")  -- black king on a8
  lines

testKnightMove = ->
  jeu\creer_plateau knight_move_board!
  jeu.joueur = 1
  -- Knight at b1 moves to c3 (L-shaped: 1 right, 2 up)
  b1pos = pos"b1"
  piece_at_b1 = helpers.debugBoard jeu.plateau, "b1"
  c3pos = pos"c3"
  piece_at_c3 = helpers.debugBoard jeu.plateau, "c3"
  helpers.assertTrue piece_at_b1 != "empty", "Setup: white knight should be at b1, but found #{piece_at_b1}"
  helpers.assertTrue piece_at_c3 != "empty", "Setup: black pawn (target) should be at c3, but found #{piece_at_c3}"
  res1 = jeu\toucher{b1pos[1], b1pos[2]}
  helpers.assertTrue res1, "ERROR: knight at b1 should be selectable (no legal moves? board setup incomplete?)"
  res = jeu\toucher{c3pos[1], c3pos[2]}
  helpers.assertTrue res, "ERROR: knight should move from b1 to c3 (path blocked or L-move not recognized?)"
  -- Verify knight is at c3
  knight = jeu.plateau[c3pos[2]][c3pos[1]]
  helpers.assertTrue knight and knight._let == "C", "VERIFY: knight should be at c3, but found #{knight and knight._let or 'empty'}"

-- Build a board for testing castling queenside (grand roque)
queenside_castle_board = ->
  lines = ["        " for i = 1, 8]
  -- White king at e1 and rook at a1
  lines[1] = replace_col(lines[1], 5, "♔")  -- king at e1
  lines[1] = replace_col(lines[1], 1, "♖")  -- rook at a1
  -- Black king to avoid threats
  lines[8] = replace_col(lines[8], 5, "♚")  -- black king on e8
  lines

testQueensideCastling = ->
  jeu\creer_plateau queenside_castle_board!
  jeu.joueur = 1
  -- King at e1 moves to c1 (queenside castle)
  e1pos = pos"e1"
  res1 = jeu\toucher{e1pos[1], e1pos[2]}
  assert res1, "king should be selectable"
  c1pos = pos"c1"
  res = jeu\toucher{c1pos[1], c1pos[2]}
  assert res, "queenside castling should be legal"
  -- Verify king at c1 and rook at d1
  c1 = pos"c1"
  d1 = pos"d1"
  king = jeu.plateau[c1[2]][c1[1]]
  rook = jeu.plateau[d1[2]][d1[1]]
  assert king and king._let == "R", "king should be at c1 after queenside castling"
  assert rook and rook._let == "T", "rook should be at d1 after queenside castling"

-- Run tests
results = {}
push = (v) -> results[#results+1] = v

push helpers.runTest "Initial board", ->
  jeu\commencer!
  count = #jeu\pieces!
  helpers.assertEqual count, 32

push helpers.runTest "Promotion", testPromotion
push helpers.runTest "Castling", testCastling
push helpers.runTest "EnPassant", testEnPassant
push helpers.runTest "Prevent illegal move leaving king in check", testCheckPreventMove
push helpers.runTest "Pawn opening two-square move", testPawnOpeningMove
push helpers.runTest "Simple capture", testSimpleCapture
push helpers.runTest "Bishop diagonal move", testBishopMove
push helpers.runTest "Knight L-shaped move", testKnightMove
push helpers.runTest "Queenside castling", testQueensideCastling

-- Build a board for testing rook (tour) straight line movement
rook_move_board = ->
  lines = ["        " for i = 1, 8]
  -- White rook at a1 (rank 1)
  line1 = "        "
  line1 = replace_col(line1, 1, "♖")  -- rook at a1
  line1 = replace_col(line1, 8, "♔")  -- white king on h1
  lines[1] = line1
  -- Black pawn at a5 (rank 5) - target for rook
  lines[5] = replace_col(lines[5], 1, "♟")  -- black pawn at a5
  -- Black king
  lines[8] = replace_col(lines[8], 5, "♚")  -- black king on e8
  lines

testRookMove = ->
  jeu\creer_plateau rook_move_board!
  jeu.joueur = 1
  -- Preconditions
  a1pos = pos"a1"
  a5pos = pos"a5"
  piece_at_a1 = helpers.debugBoard jeu.plateau, "a1"
  piece_at_a5 = helpers.debugBoard jeu.plateau, "a5"
  helpers.assertTrue piece_at_a1 != "empty", "Setup: white rook should be at a1, but found #{piece_at_a1}"
  helpers.assertTrue piece_at_a5 != "empty", "Setup: black pawn (target) should be at a5, but found #{piece_at_a5}"
  -- Rook moves vertically from a1 to a5 (captures black pawn)
  res1 = jeu\toucher{a1pos[1], a1pos[2]}
  helpers.assertTrue res1, "ERROR: rook at a1 should be selectable (no legal moves?)"
  res = jeu\toucher{a5pos[1], a5pos[2]}
  helpers.assertTrue res, "ERROR: rook should move vertically from a1 to a5 (vertical movement not recognized?)"
  -- Verify rook is at a5
  rook = jeu.plateau[a5pos[2]][a5pos[1]]
  helpers.assertTrue rook and rook._let == "T", "VERIFY: rook should be at a5, but found #{rook and rook._let or 'empty'}"

-- Build a board for testing queen (dame) diagonal movement
queen_move_board = ->
  lines = ["        " for i = 1, 8]
  -- White queen at d1 (rank 1)
  lines[1] = replace_col(lines[1], 4, "♕")  -- queen at d1
  -- Black pawn at g4 (rank 4) - target for queen diagonal
  lines[4] = replace_col(lines[4], 7, "♟")  -- black pawn at g4
  -- Kings
  lines[1] = replace_col(lines[1], 8, "♔")  -- white king on h1
  lines[8] = replace_col(lines[8], 5, "♚")  -- black king on e8
  lines

testQueenMove = ->
  jeu\creer_plateau queen_move_board!
  jeu.joueur = 1
  -- Preconditions
  d1pos = pos"d1"
  g4pos = pos"g4"
  piece_at_d1 = helpers.debugBoard jeu.plateau, "d1"
  piece_at_g4 = helpers.debugBoard jeu.plateau, "g4"
  helpers.assertTrue piece_at_d1 != "empty", "Setup: white queen should be at d1, but found #{piece_at_d1}"
  helpers.assertTrue piece_at_g4 != "empty", "Setup: black pawn (target) should be at g4, but found #{piece_at_g4}"
  -- Queen moves diagonally from d1 to g4
  res1 = jeu\toucher{d1pos[1], d1pos[2]}
  helpers.assertTrue res1, "ERROR: queen at d1 should be selectable (no legal moves?)"
  res = jeu\toucher{g4pos[1], g4pos[2]}
  helpers.assertTrue res, "ERROR: queen should move diagonally from d1 to g4 (diagonal movement not recognized?)"
  -- Verify queen is at g4
  queen = jeu.plateau[g4pos[2]][g4pos[1]]
  helpers.assertTrue queen and queen._let == "D", "VERIFY: queen should be at g4, but found #{queen and queen._let or 'empty'}"

-- Edge case 1: Blocked piece cannot move
blocked_piece_board = ->
  lines = ["        " for i = 1, 8]
  -- White pawn at e2 (rank 2 => y = 9-2 = 7 => lines[9-7] = lines[2])
  lines[2] = replace_col(lines[2], 5, "♙")  -- white pawn at e2
  -- Another white pawn at e3 blocking (rank 3 => y = 9-3 = 6 => lines[9-6] = lines[3])
  lines[3] = replace_col(lines[3], 5, "♙")  -- white pawn at e3 (blocks e2 pawn)
  -- Kings
  lines[1] = replace_col(lines[1], 8, "♔")  -- white king on h1
  lines[8] = replace_col(lines[8], 1, "♚")  -- black king on a8
  lines

testBlockedPiece = ->
  jeu\creer_plateau blocked_piece_board!
  jeu.joueur = 1
  -- Preconditions
  e2pos = pos"e2"
  piece_at_e2 = helpers.debugBoard jeu.plateau, "e2"
  piece_at_e3 = helpers.debugBoard jeu.plateau, "e3"
  helpers.assertTrue piece_at_e2 != "empty", "Setup: white pawn should be at e2"
  helpers.assertTrue piece_at_e3 != "empty", "Setup: white pawn should be at e3 (blocker)"
  -- Try to select e2 pawn - it should have no legal moves since e3 is blocked by allied piece
  res1 = jeu\toucher{e2pos[1], e2pos[2]}
  -- Should return nil since pawn is blocked and cannot move
  helpers.assertTrue not res1, "EDGE CASE: blocked pawn should not be selectable (has no legal moves)"

-- Edge case 2: Cannot capture own piece
capture_own_piece_board = ->
  lines = ["        " for i = 1, 8]
  -- White pawn at e4
  lines[4] = replace_col(lines[4], 5, "♙")  -- white pawn at e4
  -- White pawn at d5 (cannot be captured by e4 pawn)
  lines[5] = replace_col(lines[5], 4, "♙")  -- white pawn at d5
  -- Kings
  lines[1] = replace_col(lines[1], 8, "♔")  -- white king on h1
  lines[8] = replace_col(lines[8], 1, "♚")  -- black king on a8
  lines

testCannotCaptureOwnPiece = ->
  jeu\creer_plateau capture_own_piece_board!
  jeu.joueur = 1
  -- Select pawn at e4
  e4pos = pos"e4"
  res1 = jeu\toucher{e4pos[1], e4pos[2]}
  assert res1, "pawn at e4 should be selectable"
  -- Try to capture own piece at d5 - should be rejected
  d5pos = pos"d5"
  res = jeu\toucher{d5pos[1], d5pos[2]}
  helpers.assertTrue not res, "EDGE CASE: cannot capture own piece at d5"

-- Edge case 3: Sliding pieces can capture blocking pieces on their path
blocking_capture_board = ->
  lines = ["        " for i = 1, 8]
  -- For rank N, put pieces in lines[N]
  -- Rank 1: white rook at a1 and white king at g1 (not at starting position to avoid castling)
  line1 = "        "
  line1 = replace_col(line1, 1, "♖")  -- rook at a1
  line1 = replace_col(line1, 7, "♔")  -- king at g1 (not at e1 to avoid castling logic)
  lines[1] = line1
  -- Rank 3: black pawn at a3 (blocks vertical path)
  lines[3] = replace_col(lines[3], 1, "♟")  -- black pawn at a3
  -- Rank 8: black king at e8 (neutral position)
  lines[8] = replace_col(lines[8], 5, "♚")  -- black king on e8
  lines

testBlockingCapture = ->
  jeu\creer_plateau blocking_capture_board!
  jeu.piece = nil
  jeu.joueur = 1
  res1 = jeu\toucher "a1"
  helpers.assertTrue res1, "ERROR: rook at a1 not selectable (no legal moves?)"
  -- Capture the blocking piece at a3
  res = jeu\toucher "a3"
  helpers.assertTrue res, "EDGE CASE: rook should capture blocking piece at a3 on vertical path"
  -- Verify rook is at a3
  rook = jeu.plateau[9-3][1]
  helpers.assertTrue rook and rook._let == "T", "rook should be at a3 after capturing"

-- Run all tests
push helpers.runTest "Rook straight line movement", testRookMove
push helpers.runTest "Queen diagonal movement", testQueenMove
push helpers.runTest "Blocked piece (no legal moves)", testBlockedPiece
push helpers.runTest "Cannot capture own piece", testCannotCaptureOwnPiece
push helpers.runTest "Blocking piece capture", testBlockingCapture

os.exit 1 if not helpers.report results
print "All tests passed"

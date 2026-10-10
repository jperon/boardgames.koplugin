
helpers = {}
import concat from table

-- Double de datastorage pour les tests : le module racine datastorage.lua a
-- été retiré (il masquait le module de KOReader et collisionnait avec
-- chess.koplugin/datastorage.lua). En production, `require "datastorage"`
-- trouve le module de KOReader ; sous les tests, on précharge ce stub.
package.loaded["datastorage"] = require "test.datastorage_stub"

helpers.assertEqual = (a, b, msg) ->
  if a != b
    error msg or "expected #{b}, got #{a}"

helpers.assertNotEqual = (a, b, msg) ->
  if a == b
    error msg or "expected not #{b}"

helpers.assertTrue = (value, msg) ->
  if not value
    error msg or "expected truthy value, got #{value}"

helpers.assertFalse = (value, msg) ->
  if value
    error msg or "expected falsy value, got #{value}"

helpers.debugBoard = (plateau, notation) ->
  -- Helper to show piece at a notation location for debugging
  -- creer_plateau uses rpairs: lines[i] becomes plateau[9-i]
  -- So plateau is indexed by y where y = 9 - rank
  file = notation\sub(1, 1)\byte! % 32
  rank = tonumber notation\sub(2, 2)
  y = 9 - rank
  piece = plateau[y] and plateau[y][file]
  return piece and piece._let or "empty"

helpers.dumpBoard = (plateau) ->
  -- Print the board from white's perspective (rank 8 down to 1) with coordinates
  import char from string

  -- Print ranks 8 down to 1 on the left, squares in middle
  for rank = 8, 1, -1
    y = 9 - rank  -- plateau is indexed by y where y = 9 - rank
    row = {tostring(rank)}  -- rank number on left
    for file = 1, 8
      p = plateau[y] and plateau[y][file]
      if p
        row[#row+1] = tostring p
      else
        row[#row+1] = '.'
    print concat row, ' '

  -- Print file letters on bottom (a-h)
  bottom = {' '}  -- space for rank number column
  for file = 1, 8
    bottom[#bottom+1] = char(file + 96)  -- a=97, b=98, etc
  print concat bottom, ' '

helpers.runTest = (name, fn) ->
  io.write "Running: #{name}... "
  ok, err = pcall fn
  if ok
    print "OK"
    true
  else
    print "FAILED"
    -- Print the raw error first
    print err
    print debug.traceback()
    -- If a global `jeu` exists with a plateau, dump the board snapshot to help diagnose failures
    if _G and _G.jeu and _G.jeu.plateau
      print "\n--- Board snapshot (rank 8 down to 1, file a-h) ---"
      helpers.dumpBoard _G.jeu.plateau
      print "--- End board snapshot ---\n"
    false

helpers.report = (results) ->
  total = #results
  failed = 0
  for r in *results
    unless r
      failed += 1
  print "\nResults: #{total - failed}/#{total} passed"
  failed == 0

helpers

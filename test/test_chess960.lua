local helpers = require("test.helpers")
local jeu = require("bg_echecs")
local seen = { }
for n = 0, 959 do
  local p = jeu:generer_position_960(n)
  helpers.assertTrue(#p == 8, "longueur " .. tostring(n))
  seen[p] = true
end
local c = 0
for k, v in pairs(seen) do
  c = c + 1
end
helpers.assertEqual(c, 960, "positions distinctes")
helpers.assertEqual(jeu:generer_position_960(518), "RNBQKBNR", "n=518 classique")
return print("chess960 OK")

local helpers = require("test.helpers")
local CheckersEngine = require("bg_checkers")
local Recherche = require("bg_search")
local AiCheckers = require("ai_checkers")
local concat, sort
do
  local _obj_0 = table
  concat, sort = _obj_0.concat, _obj_0.sort
end
local MAT = 1000000
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local clone
clone = function(eng)
  local c = CheckersEngine({
    board_size = eng.board_size,
    king_flying = eng.king_flying,
    pawn_captures_backward = eng.pawn_captures_backward
  })
  c:deserialize(eng:serialize())
  if eng.active_piece then
    c.active_piece = c.selected
    c:calculate_valid_moves()
  end
  return c
end
local canon
canon = function(coup)
  local parts = { }
  parts[1] = tostring(coup.depart[1]) .. "," .. tostring(coup.depart[2])
  local _list_0 = coup.chemin
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    parts[#parts + 1] = "[" .. tostring(p[1]) .. "," .. tostring(p[2]) .. "]"
  end
  local s = concat(parts, ">")
  if #coup.prises > 0 then
    local ps = { }
    local _list_1 = coup.prises
    for _index_0 = 1, #_list_1 do
      local q = _list_1[_index_0]
      ps[#ps + 1] = "x" .. tostring(q[1]) .. "," .. tostring(q[2])
    end
    s = s .. ("/" .. concat(ps, ","))
  end
  return s
end
local ensemble
ensemble = function(coups)
  local t
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #coups do
      local c = coups[_index_0]
      _accum_0[_len_0] = canon(c)
      _len_0 = _len_0 + 1
    end
    t = _accum_0
  end
  sort(t)
  return t
end
local ref_rec
ref_rec = function(eng, depart, chemin, prises, res)
  local moves = eng:get_possible_moves_for_selected()
  for _index_0 = 1, #moves do
    local m = moves[_index_0]
    local c = clone(eng)
    c:move(m.dest[1], m.dest[2])
    local nc
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_1 = 1, #chemin do
        local p = chemin[_index_1]
        _accum_0[_len_0] = p
        _len_0 = _len_0 + 1
      end
      nc = _accum_0
    end
    nc[#nc + 1] = m.dest
    local np
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_1 = 1, #prises do
        local q = prises[_index_1]
        _accum_0[_len_0] = q
        _len_0 = _len_0 + 1
      end
      np = _accum_0
    end
    if m.capture then
      np[#np + 1] = m.capture
    end
    if c.active_piece then
      ref_rec(c, depart, nc, np, res)
    else
      res[#res + 1] = {
        depart = depart,
        chemin = nc,
        prises = np
      }
    end
  end
end
local ref_coups
ref_coups = function(eng)
  local res = { }
  local _list_0 = eng:get_player_pieces(eng.turn)
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    local px, py
    px, py = p[1], p[2]
    local e0 = clone(eng)
    if e0:select_piece(px, py) then
      ref_rec(e0, {
        px,
        py
      }, { }, { }, res)
    end
  end
  return res
end
local compare_plateaux
compare_plateaux = function(j, eng)
  local n = j.N
  for y = 1, n do
    for x = 1, n do
      local pe = eng.board[y][x]
      local ce = (pe and pe:type()) or 0
      helpers.assertEqual(j.c[(y - 1) * n + x], ce, "plateau " .. tostring(x) .. "," .. tostring(y))
    end
  end
end
local jouer_moteur
jouer_moteur = function(eng, coup)
  eng:select_piece(coup.depart[1], coup.depart[2])
  local _list_0 = coup.chemin
  for _index_0 = 1, #_list_0 do
    local hop = _list_0[_index_0]
    eng:move(hop[1], hop[2])
  end
end
local partie_differentielle
partie_differentielle = function(n, graine)
  math.randomseed(graine)
  local eng = CheckersEngine({
    board_size = n
  })
  local j = AiCheckers.nouveau({
    taille = n
  })
  local tour = 0
  while tour < 400 do
    tour = tour + 1
    local mc = j:coups()
    local me = ref_coups(eng)
    helpers.assertEqual((concat(ensemble(mc), "|")), (concat(ensemble(me), "|")), "coups taille " .. tostring(n) .. " tour " .. tostring(tour))
    helpers.assertEqual((j:fin() == nil), (#mc > 0), "fin coherente taille " .. tostring(n) .. " tour " .. tostring(tour))
    if #mc == 0 then
      break
    end
    local coup = mc[math.random(#mc)]
    local cs = canon(coup)
    local em = nil
    for _index_0 = 1, #me do
      local m = me[_index_0]
      if canon(m) == cs then
        em = m
      end
    end
    helpers.assertTrue(em ~= nil, "coup moteur introuvable " .. tostring(cs))
    jouer_moteur(eng, em)
    j:jouer(coup)
    compare_plateaux(j, eng)
    helpers.assertEqual(j.trait, eng.turn, "trait taille " .. tostring(n) .. " tour " .. tostring(tour))
  end
  if #(j:coups()) == 0 then
    helpers.assertEqual(j:fin(), -MAT, "fin taille " .. tostring(n))
    helpers.assertEqual(eng.winner, 3 - eng.turn, "gagnant moteur taille " .. tostring(n))
  end
  return tour
end
local aller_retour
aller_retour = function(n, graine)
  math.randomseed(graine)
  local j = AiCheckers.nouveau({
    taille = n
  })
  for tour = 1, 200 do
    local mc = j:coups()
    if #mc == 0 then
      break
    end
    local coup = mc[math.random(#mc)]
    local avant
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = j.c
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        _accum_0[_len_0] = v
        _len_0 = _len_0 + 1
      end
      avant = _accum_0
    end
    local h1, h2 = j:hachage()
    local t = j.trait
    j:jouer(coup)
    j:annuler()
    helpers.assertEqual(j.h1, h1, "h1 restaure")
    helpers.assertEqual(j.h2, h2, "h2 restaure")
    helpers.assertEqual(j.trait, t, "trait restaure")
    for i = 1, n * n do
      helpers.assertEqual(j.c[i], avant[i], "case " .. tostring(i) .. " restaure")
    end
    j:jouer(coup)
  end
end
local depuis_codes
depuis_codes = function(n, pieces, trait)
  local eng = CheckersEngine({
    board_size = n
  })
  for y = 1, n do
    for x = 1, n do
      eng.board[y][x] = nil
    end
  end
  for _index_0 = 1, #pieces do
    local spec = pieces[_index_0]
    eng:set_piece(spec[1], spec[2], spec[3])
  end
  eng.turn = trait or 1
  eng.winner = nil
  eng.selected = nil
  eng.active_piece = nil
  eng:calculate_valid_moves()
  return AiCheckers.depuis_jeu(eng)
end
local jouer_partie
jouer_partie = function(niveau_blanc, niveau_noir)
  local j = AiCheckers.nouveau({
    taille = 8
  })
  for _ = 1, 300 do
    if j:fin() then
      if j.trait == 1 then
        return niveau_noir
      else
        return niveau_blanc
      end
    end
    local niveau
    if j.trait == 1 then
      niveau = niveau_blanc
    else
      niveau = niveau_noir
    end
    local coup = Recherche.meilleur_coup(j, {
      niveau = niveau
    })
    if not coup then
      return 0
    end
    j:jouer(coup)
  end
  return 0
end
push(helpers.runTest("différentiel 8x8 : 100 parties aléatoires", function()
  for g = 1, 100 do
    partie_differentielle(8, 80000 + g)
  end
end))
push(helpers.runTest("différentiel 10x10 : 100 parties aléatoires", function()
  for g = 1, 100 do
    partie_differentielle(10, 100000 + g)
  end
end))
push(helpers.runTest("aller-retour jouer/annuler (8x8 et 10x10)", function()
  aller_retour(8, 42)
  return aller_retour(10, 43)
end))
push(helpers.runTest("prise obligatoire : seules les prises sont proposées", function()
  local j = depuis_codes(8, {
    {
      2,
      3,
      1
    },
    {
      3,
      2,
      2
    },
    {
      5,
      8,
      1
    }
  }, 1)
  local coups = j:coups()
  helpers.assertTrue(#coups > 0, "au moins un coup")
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    helpers.assertTrue(#c.prises > 0, "tous des prises")
  end
end))
push(helpers.runTest("prise arrière du pion : 10x10 oui, 8x8 non", function()
  local j8 = depuis_codes(8, {
    {
      5,
      4,
      1
    },
    {
      4,
      5,
      2
    }
  }, 1)
  local _list_0 = j8:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    local _list_1 = c.prises
    for _index_1 = 1, #_list_1 do
      local q = _list_1[_index_1]
      helpers.assertFalse((q[1] == 4 and q[2] == 5), "pas de prise arriere en 8x8")
    end
  end
  local j10 = depuis_codes(10, {
    {
      5,
      4,
      1
    },
    {
      4,
      5,
      2
    }
  }, 1)
  local trouve = false
  local _list_1 = j10:coups()
  for _index_0 = 1, #_list_1 do
    local c = _list_1[_index_0]
    local _list_2 = c.prises
    for _index_1 = 1, #_list_2 do
      local q = _list_2[_index_1]
      if q[1] == 4 and q[2] == 5 then
        trouve = true
      end
    end
  end
  return helpers.assertTrue(trouve, "prise arriere en 10x10")
end))
push(helpers.runTest("dame volante : 10x10 oui, 8x8 non", function()
  local j8 = depuis_codes(8, {
    {
      1,
      2,
      3
    },
    {
      4,
      5,
      2
    }
  }, 1)
  local _list_0 = j8:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    local _list_1 = c.prises
    for _index_1 = 1, #_list_1 do
      local q = _list_1[_index_1]
      helpers.assertFalse((q[1] == 4 and q[2] == 5), "dame non volante 8x8")
    end
  end
  local j10 = depuis_codes(10, {
    {
      1,
      2,
      3
    },
    {
      4,
      5,
      2
    }
  }, 1)
  local trouve = false
  local _list_1 = j10:coups()
  for _index_0 = 1, #_list_1 do
    local c = _list_1[_index_0]
    local _list_2 = c.prises
    for _index_1 = 1, #_list_2 do
      local q = _list_2[_index_1]
      if q[1] == 4 and q[2] == 5 then
        trouve = true
      end
    end
  end
  return helpers.assertTrue(trouve, "dame volante 10x10")
end))
push(helpers.runTest("pion passant la ligne de promotion sans s'arrêter reste pion", function()
  local j = depuis_codes(10, {
    {
      4,
      3,
      1
    },
    {
      5,
      2,
      2
    },
    {
      7,
      2,
      2
    }
  }, 1)
  local trouve = nil
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if #c.chemin == 2 then
      trouve = c
    end
  end
  helpers.assertTrue(trouve ~= nil, "enchainement trouve")
  helpers.assertEqual(trouve.chemin[1][1], 6, "1re etape x")
  helpers.assertEqual(trouve.chemin[1][2], 1, "1re etape y")
  helpers.assertEqual(trouve.chemin[2][1], 8, "2e etape x")
  helpers.assertEqual(trouve.chemin[2][2], 3, "2e etape y")
  j:jouer(trouve)
  helpers.assertEqual(j.c[2 * 10 + 8], 1, "reste pion")
  j:annuler()
  return helpers.assertEqual(j.c[2 * 10 + 8], 0, "annulation promotion")
end))
push(helpers.runTest("fin : joueur sans coup = -MAT", function()
  local j = depuis_codes(8, {
    {
      1,
      8,
      1
    },
    {
      2,
      7,
      2
    },
    {
      3,
      6,
      2
    }
  }, 1)
  helpers.assertEqual(#j:coups(), 0, "aucun coup")
  return helpers.assertEqual(j:fin(), -MAT, "perdant")
end))
push(helpers.runTest("force : niveau 6 bat niveau 1 (4/6)", function()
  math.randomseed(20261010)
  local victoires = 0
  for g = 1, 6 do
    local v
    if g % 2 == 1 then
      v = jouer_partie(6, 1)
    else
      v = jouer_partie(1, 6)
    end
    if v == 6 then
      victoires = victoires + 1
    end
  end
  return helpers.assertTrue(victoires >= 4, "niveau 6 gagne " .. tostring(victoires) .. "/6")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

local clock, getenv
do
  local _obj_0 = os
  clock, getenv = _obj_0.clock, _obj_0.getenv
end
local format
format = string.format
local concat
concat = table.concat
local faux = require("test.faux_koreader")
package.loaded["ui/widget/overlapgroup"] = faux.widget()
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/geometry"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/gesturerange"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/widget/textboxwidget"].setText = function() end
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  new = function(l, h)
    return {
      fill = (function() end),
      getWidth = function()
        return (l or 0), {
          getHeight = function()
            return (h or 0), {
              paintCircle = (function() end),
              paintRect = (function() end),
              setRotation = (function() end)
            }
          end
        }
      end
    }
  end
}
local Notation = require("bg_notation")
local CheckersEngine = require("bg_checkers")
local Nouveau = require("ai_checkers")
local Recherche = require("bg_search")
local N_LIST = {
  20,
  40,
  60
}
local TAILLES = {
  8,
  10
}
local gen_partie
gen_partie = function(taille, n)
  math.randomseed(42)
  local j = Nouveau.nouveau({
    taille = taille
  })
  local journal = { }
  for p = 1, n do
    local liste = j:coups()
    if #liste == 0 then
      break
    end
    local coup = liste[math.random(#liste)]
    local bruts
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = j:vers_clics(coup)
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = Notation.nom(c[1], c[2], taille, false)
        _len_0 = _len_0 + 1
      end
      bruts = _accum_0
    end
    journal[#journal + 1] = concat(bruts, " ")
    j:jouer(coup)
  end
  return {
    taille = taille,
    journal = journal
  }
end
local rejeu_quadratique
rejeu_quadratique = function(taille, journal, n)
  collectgarbage("collect")
  local t0 = clock()
  for k = 0, math.min(n, #journal) do
    local jeu = CheckersEngine({
      board_size = taille,
      king_flying = (taille == 10),
      pawn_captures_backward = (taille == 10)
    })
    jeu:reset()
    for i = 1, k do
      local cases = { }
      for w in journal[i]:gmatch("%S+") do
        cases[#cases + 1] = w
      end
      for _index_0 = 1, #cases do
        local c = cases[_index_0]
        local x, y = Notation.case(c, taille, taille, false)
        jeu:select_piece(x, y)
        jeu:move(x, y)
      end
    end
  end
  return clock() - t0
end
local rejeu_un
rejeu_un = function(taille, journal, n)
  collectgarbage("collect")
  local jeu = CheckersEngine({
    board_size = taille,
    king_flying = (taille == 10),
    pawn_captures_backward = (taille == 10)
  })
  jeu:reset()
  local t0 = clock()
  for i = 1, math.min(n, #journal) do
    local cases = { }
    for w in journal[i]:gmatch("%S+") do
      cases[#cases + 1] = w
    end
    for _index_0 = 1, #cases do
      local c = cases[_index_0]
      local x, y = Notation.case(c, taille, taille, false)
      jeu:select_piece(x, y)
      jeu:move(x, y)
    end
  end
  return clock() - t0
end
local mesure_search
mesure_search = function(taille, journal, n, prof)
  collectgarbage("collect")
  local j = Nouveau.nouveau({
    taille = taille
  })
  local t0 = clock()
  local meilleurs = 0
  for k = 0, math.min(n, #journal) do
    local j2 = Nouveau.nouveau({
      taille = taille
    })
    for i = 1, k do
      local _scrap_0 = nil
    end
    local r = Recherche.nouveau(j, {
      profondeur = prof,
      temps = 1e9
    })
    while true do
      local fini, c = r:avancer(1e9)
      if fini then
        break
      end
    end
  end
  local dt = clock() - t0
  return {
    dt = dt,
    meilleurs = meilleurs
  }
end
for _index_0 = 1, #TAILLES do
  local taille = TAILLES[_index_0]
  local partie = gen_partie(taille, 60)
  local journal = partie.journal
  for _index_1 = 1, #N_LIST do
    local n = N_LIST[_index_1]
    local rq = rejeu_quadratique(taille, journal, n)
    local ru = rejeu_un(taille, journal, n)
    print(format("taille=%d n=%d rejeu_quad=%.4f rejeu_un=%.4f", taille, n, rq, ru))
  end
end
return print("DONE")

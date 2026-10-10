local helpers = require("test.helpers")
local insert
insert = table.insert
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local FICHIERS = {
  "board_games_othello.moon",
  "board_games_checkers.moon",
  "board_games_latrunculorum.moon",
  "board_games_chess.moon",
  "board_games_rithmomachia.moon",
  "dialogue_partie.moon",
  "adversaire.moon",
  "adversaire_uci.moon",
  "victoires_ui.moon"
}
local ligne_fautive
ligne_fautive = function(l)
  local a_sujet = l:find("\\reflechir", 1, true) or l:find("rappel:", 1, true) or l:find("callback:", 1, true)
  return a_sujet and l:find(") =>", 1, true) ~= nil
end
local champ_ouvert
champ_ouvert = function(l)
  return (l:find("rappel:", 1, true) or l:find("callback:", 1, true)) and not l:find("=>", 1, true) and not l:find("->", 1, true)
end
local scan
scan = function(nom)
  local fautes = { }
  local f = io.open(nom, "r")
  if not (f) then
    insert(fautes, tostring(nom) .. " : introuvable")
    return fautes
  end
  local src = f:read("*a")
  f:close()
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in src:gmatch("([^\n]*)\n") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  insert(lignes, src:match("([^\n]*)$"))
  for i, l in ipairs(lignes) do
    if ligne_fautive(l) then
      insert(fautes, tostring(nom) .. ":" .. tostring(i) .. " : rappel en flèche épaisse =>")
    elseif champ_ouvert(l) then
      local j = i + 1
      while j <= #lignes and lignes[j]:match("^%s*$") do
        j = j + 1
      end
      if j <= #lignes and lignes[j]:find(") =>", 1, true) then
        insert(fautes, tostring(nom) .. ":" .. tostring(i) .. "/" .. tostring(j) .. " : rappel multi-ligne en flèche épaisse =>")
      end
    end
  end
  return fautes
end
push(helpers.runTest("rappels : aucune flèche épaisse dans reflechir/rappel/callback", function()
  local fautes = { }
  for _index_0 = 1, #FICHIERS do
    local nom = FICHIERS[_index_0]
    local _list_0 = scan(nom)
    for _index_1 = 1, #_list_0 do
      local faute = _list_0[_index_1]
      insert(fautes, faute)
    end
  end
  if #fautes > 0 then
    local msg = "flèches épaisses interdites dans les rappels :\n"
    for _index_0 = 1, #fautes do
      local faute = fautes[_index_0]
      msg = msg .. ("  " .. faute .. "\n")
    end
    return error(msg, 2)
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

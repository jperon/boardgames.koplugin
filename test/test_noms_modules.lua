local helpers = require("test.helpers")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local lignes
lignes = function(commande)
  local res = { }
  local p = io.popen(commande)
  if p then
    for l in p:lines() do
      if l ~= "" then
        res[#res + 1] = l
      end
    end
    p:close()
  end
  return res
end
local base
base = function(chemin)
  return chemin:match("([^/]+)$")
end
local notre = { }
local _list_0 = lignes("ls -1 *.lua 2>/dev/null")
for _index_0 = 1, #_list_0 do
  local f = _list_0[_index_0]
  notre[base(f)] = true
end
local candidats = {
  "..",
  "../koreader/custom_plugins"
}
local kroot = os.getenv("KOROOT")
if kroot and kroot ~= "" then
  candidats[#candidats + 1] = tostring(kroot) .. "/custom_plugins"
end
local autres = { }
for _index_0 = 1, #candidats do
  local _continue_0 = false
  repeat
    local racine = candidats[_index_0]
    if not (racine and racine ~= "") then
      _continue_0 = true
      break
    end
    local _list_1 = lignes("ls -d '" .. tostring(racine) .. "'/*.koplugin 2>/dev/null")
    for _index_1 = 1, #_list_1 do
      local _continue_1 = false
      repeat
        local d = _list_1[_index_1]
        if base(d) == "boardgames.koplugin" then
          _continue_1 = true
          break
        end
        local _list_2 = lignes("ls -1 '" .. tostring(d) .. "'/*.lua 2>/dev/null")
        for _index_2 = 1, #_list_2 do
          local f = _list_2[_index_2]
          autres[base(f)] = true
        end
        _continue_1 = true
      until true
      if not _continue_1 then
        break
      end
    end
    _continue_0 = true
  until true
  if not _continue_0 then
    break
  end
end
local exceptions = {
  ["main.lua"] = true,
  ["_meta.lua"] = true
}
push(helpers.runTest("renommage effectif : noms prefixes presents, noms nus absents", function()
  local prefixes = {
    "bg_uci.lua",
    "bg_search.lua",
    "bg_echecs.lua",
    "bg_utf8.lua",
    "bg_checkers.lua",
    "bg_othello.lua"
  }
  local nus = {
    "uci.lua",
    "search.lua",
    "echecs.lua",
    "utf8.lua",
    "checkers.lua",
    "othello.lua",
    "datastorage.lua"
  }
  for _index_0 = 1, #prefixes do
    local nom = prefixes[_index_0]
    helpers.assertTrue(notre[nom], tostring(nom) .. " doit exister")
  end
  for _index_0 = 1, #nus do
    local nom = nus[_index_0]
    helpers.assertFalse(notre[nom], tostring(nom) .. " ne doit plus exister a la racine")
  end
end))
push(helpers.runTest("aucun ancien require de module ne subsiste", function()
  local fichiers = lignes("ls -1 *.moon *.lua test/*.moon test/*.lua 2>/dev/null")
  local anciens = {
    "uci",
    "search",
    "echecs",
    "checkers",
    "othello",
    "utf8",
    ".utf8"
  }
  local fautifs = { }
  for _index_0 = 1, #fichiers do
    local f = fichiers[_index_0]
    local p = io.open(f, "r")
    if p then
      local contenu = p:read("*a")
      p:close()
      for _index_1 = 1, #anciens do
        local nom = anciens[_index_1]
        local motif = "require[%s%(]*[\"']" .. nom:gsub("%.", "%%.") .. "[\"']"
        if contenu:match(motif) then
          fautifs[#fautifs + 1] = tostring(f) .. " -> " .. tostring(nom)
        end
      end
    end
  end
  return helpers.assertEqual(#fautifs, 0, "requires fautifs : " .. table.concat(fautifs, ", "))
end))
push(helpers.runTest("aucune collision de nom de module avec un plugin voisin (sauf main/_meta)", function()
  local collisions = { }
  for nom in pairs(notre) do
    local _continue_0 = false
    repeat
      if exceptions[nom] then
        _continue_0 = true
        break
      end
      if autres[nom] then
        collisions[#collisions + 1] = nom
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  table.sort(collisions)
  return helpers.assertEqual(#collisions, 0, "collisions : " .. table.concat(collisions, ", "))
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

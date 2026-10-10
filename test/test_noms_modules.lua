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
local autres = { }
local _list_1 = lignes("ls -d ../*.koplugin 2>/dev/null")
for _index_0 = 1, #_list_1 do
  local _continue_0 = false
  repeat
    local d = _list_1[_index_0]
    if base(d) == "boardgames.koplugin" then
      _continue_0 = true
      break
    end
    local _list_2 = lignes("ls -1 '" .. tostring(d) .. "'/*.lua 2>/dev/null")
    for _index_1 = 1, #_list_2 do
      local f = _list_2[_index_1]
      autres[base(f)] = true
    end
    _continue_0 = true
  until true
  if not _continue_0 then
    break
  end
end
local exceptions = {
  ["main.lua"] = true,
  ["_meta.lua"] = true,
  ["datastorage.lua"] = true,
  ["echecs.lua"] = true,
  ["utf8.lua"] = true,
  ["checkers.lua"] = true,
  ["othello.lua"] = true
}
push(helpers.runTest("renommage effectif : bg_uci/bg_search présents, anciens noms absents", function()
  helpers.assertTrue(notre["bg_uci.lua"], "bg_uci.lua doit exister")
  helpers.assertTrue(notre["bg_search.lua"], "bg_search.lua doit exister")
  helpers.assertFalse(notre["uci.lua"], "uci.lua ne doit plus exister")
  return helpers.assertFalse(notre["search.lua"], "search.lua ne doit plus exister")
end))
push(helpers.runTest("aucun ancien require de module uci ou search ne subsiste", function()
  local fichiers = lignes("ls -1 *.moon *.lua test/*.moon test/*.lua 2>/dev/null")
  local motif_uci = "require[%s%(]*[\"']uci[\"']"
  local motif_search = "require[%s%(]*[\"']search[\"']"
  local fautifs = { }
  for _index_0 = 1, #fichiers do
    local f = fichiers[_index_0]
    local p = io.open(f, "r")
    if p then
      local contenu = p:read("*a")
      p:close()
      if contenu:match(motif_uci) then
        fautifs[#fautifs + 1] = tostring(f) .. " -> uci"
      end
      if contenu:match(motif_search) then
        fautifs[#fautifs + 1] = tostring(f) .. " -> search"
      end
    end
  end
  return helpers.assertEqual(#fautifs, 0, "requires fautifs : " .. table.concat(fautifs, ", "))
end))
push(helpers.runTest("aucune collision de nom de module avec un plugin voisin (hors exceptions)", function()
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

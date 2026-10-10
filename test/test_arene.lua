local helpers = require("test.helpers")
local Arene = require("test.arene")
local Nouvelle = require("search")
local Ref = require("test.search_ref")
local AiCheckers = require("ai_checkers")
local AiOthello = require("ai_othello")
local Othello = require("othello")
local AiLatrunculorum = require("ai_latrunculorum")
local AiRithmomachia = require("ai_rithmomachia")
local getenv
getenv = os.getenv
local format
format = string.format
local parties = (tonumber(getenv("ARENE_PARTIES"))) or 2
local temps = (tonumber(getenv("ARENE_TEMPS"))) or 300
local profondeur = (tonumber(getenv("ARENE_PROF"))) or 64
local fab_dames
fab_dames = function()
  return AiCheckers.nouveau({
    taille = 8
  })
end
local fab_othello
fab_othello = function()
  local ref = setmetatable({ }, {
    __index = Othello
  })
  ref:commencer()
  return AiOthello.depuis_plateau(ref.plateau, ref.joueur)
end
local fab_latr
fab_latr = function()
  return AiLatrunculorum.nouveau()
end
local fab_rith
fab_rith = function()
  return AiRithmomachia.nouveau()
end
local afficher
afficher = function(nom, res)
  local sn, sr = res.stats_n, res.stats_r
  print(format("%s : nouveau %d - ref %d, nulles %d (%d coups)", nom, res.nouveau, res.ref, res.nulles, res.coups))
  print(format("  nouveau : %.0f n/s, prof moy %.1f sur %d recherches", Arene.ns(sn), Arene.prof_moy(sn), sn.recherche))
  print(format("  ref     : %.0f n/s, prof moy %.1f sur %d recherches", Arene.ns(sr), Arene.prof_moy(sr), sr.recherche))
  return res
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local opts = {
  parties = parties,
  temps = temps,
  profondeur = profondeur
}
local res_dames = afficher("dames 8x8", Arene.jouer(fab_dames, Nouvelle, Ref, opts))
local res_othello = afficher("othello", Arene.jouer(fab_othello, Nouvelle, Ref, opts))
local res_latr = afficher("latrunculorum", Arene.jouer(fab_latr, Nouvelle, Ref, opts))
local res_rith = afficher("rithmomachie (court)", Arene.jouer(fab_rith, Nouvelle, Ref, {
  parties = 1,
  temps = 100,
  profondeur = 8,
  max_coups = 40,
  graine = 555
}))
push(helpers.runTest("arène : scores cohérents (nouveau + ref + nulles = parties)", function()
  local _list_0 = {
    res_dames,
    res_othello,
    res_latr,
    res_rith
  }
  for _index_0 = 1, #_list_0 do
    local res = _list_0[_index_0]
    helpers.assertEqual(res.nouveau + res.ref + res.nulles, res.parties)
    helpers.assertTrue(res.stats_n.recherche > 0, "la nouvelle recherche doit avoir joué")
    helpers.assertTrue(res.stats_r.recherche > 0, "la référence doit avoir joué")
  end
end))
local seuil = (tonumber(getenv("ARENE_SEUIL"))) or 0
if seuil > 0 then
  push(helpers.runTest("arène : la nouvelle recherche ne perd aucun match", function()
    local _list_0 = {
      {
        "dames",
        res_dames
      },
      {
        "othello",
        res_othello
      },
      {
        "latrunculorum",
        res_latr
      }
    }
    for _index_0 = 1, #_list_0 do
      local nom, res = _list_0[_index_0]
      helpers.assertTrue(res.nouveau >= res.ref, tostring(nom) .. " : nouveau " .. tostring(res.nouveau) .. " < ref " .. tostring(res.ref))
    end
  end))
  push(helpers.runTest("arène : gagne ou annule sur >= 2 jeux sur 3", function()
    local bons = 0
    local _list_0 = {
      res_dames,
      res_othello,
      res_latr
    }
    for _index_0 = 1, #_list_0 do
      local res = _list_0[_index_0]
      if res.nouveau >= res.ref then
        bons = bons + 1
      end
    end
    return helpers.assertTrue(bons >= 2, "seulement " .. tostring(bons) .. "/3 jeux à l'égalité ou à la victoire")
  end))
end
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

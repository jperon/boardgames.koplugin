local helpers = require("test.helpers")
local Ai = require("ai_rithmomachia")
local Rithmomachia = require("rithmomachia")
local Recherche = require("search")
local concat, sort
do
  local _obj_0 = table
  concat, sort = _obj_0.concat, _obj_0.sort
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local FORME_LETTRE = {
  rond = "R",
  triangle = "T",
  carre = "C"
}
local COULEUR_LETTRE = {
  [1] = "N",
  [2] = "B"
}
local valeur_piece
valeur_piece = function(p)
  if not (p.forme == "pyramide") then
    return p.valeur
  end
  local s = 0
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    s = s + e.valeur
  end
  return s
end
local code_etage
code_etage = function(e)
  return COULEUR_LETTRE[e.couleur] .. FORME_LETTRE[e.forme] .. e.valeur
end
local code_piece
code_piece = function(p)
  local c = COULEUR_LETTRE[p.couleur]
  if p.forme == "pyramide" then
    return c .. "P|" .. concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = p.etages
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = code_etage(e)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), "|")
  else
    return c .. FORME_LETTRE[p.forme] .. p.valeur
  end
end
local etat_chaine
etat_chaine = function(ai)
  local parts = { }
  for y = 1, ai.rows do
    for x = 1, ai.cols do
      local p = ai.c[y][x]
      if p then
        parts[#parts + 1] = tostring(x) .. "," .. tostring(y) .. ":" .. tostring(code_piece(p))
      end
    end
  end
  sort(parts)
  return concat(parts, ";")
end
local vers_jeu
vers_jeu = function(ai)
  local j = Rithmomachia()
  for y = 1, j.rows do
    for x = 1, j.cols do
      j.plateau[y][x] = nil
    end
  end
  for y = 1, ai.rows do
    for x = 1, ai.cols do
      local p = ai.c[y][x]
      if p then
        local couleur = p.couleur == 1 and "noir" or "blanc"
        if p.forme == "pyramide" then
          j.plateau[y][x] = j:creer_piece(valeur_piece(p), "pyramide", couleur, x, y, (function()
            local _accum_0 = { }
            local _len_0 = 1
            local _list_0 = p.etages
            for _index_0 = 1, #_list_0 do
              local e = _list_0[_index_0]
              _accum_0[_len_0] = code_etage(e)
              _len_0 = _len_0 + 1
            end
            return _accum_0
          end)())
        else
          j.plateau[y][x] = j:creer_piece(p.valeur, p.forme, couleur, x, y, nil)
        end
      end
    end
  end
  j.joueur_actuel = ai.trait == 1 and "noir" or "blanc"
  return j
end
local cle
cle = function(x, y)
  return tostring(x) .. "," .. tostring(y)
end
local compare
compare = function(ai, contexte)
  local j = vers_jeu(ai)
  for y = 1, ai.rows do
    for x = 1, ai.cols do
      local p = ai.c[y][x]
      if p and p.couleur == ai.trait then
        local attendu = { }
        local _list_0 = j:coups_possibles({
          x,
          y
        })
        for _index_0 = 1, #_list_0 do
          local d = _list_0[_index_0]
          attendu[cle(d[1], d[2])] = true
        end
        local obtenu = { }
        local _list_1 = ai:destinations_piece(x, y)
        for _index_0 = 1, #_list_1 do
          local d = _list_1[_index_0]
          obtenu[cle(d[1], d[2])] = true
        end
        for k in pairs(attendu) do
          helpers.assertTrue(obtenu[k], tostring(contexte) .. " piece " .. tostring(x) .. "," .. tostring(y) .. " : coup manquant " .. tostring(k))
        end
        for k in pairs(obtenu) do
          helpers.assertTrue(attendu[k], tostring(contexte) .. " piece " .. tostring(x) .. "," .. tostring(y) .. " : coup en trop " .. tostring(k))
        end
        local att2 = { }
        local _list_2 = j:get_victimes_adjacentes({
          x,
          y
        })
        for _index_0 = 1, #_list_2 do
          local v = _list_2[_index_0]
          att2[cle(v.pos[1], v.pos[2])] = true
        end
        local obt2 = { }
        local _list_3 = ai:victimes_pour(x, y)
        for _index_0 = 1, #_list_3 do
          local v = _list_3[_index_0]
          obt2[cle(v[1], v[2])] = true
        end
        for k in pairs(att2) do
          helpers.assertTrue(obt2[k], tostring(contexte) .. " piece " .. tostring(x) .. "," .. tostring(y) .. " : victime manquante " .. tostring(k))
        end
        for k in pairs(obt2) do
          helpers.assertTrue(att2[k], tostring(contexte) .. " piece " .. tostring(x) .. "," .. tostring(y) .. " : victime en trop " .. tostring(k))
        end
      end
    end
  end
end
local sans_bruit
sans_bruit = function(f)
  local ancien = _G.print
  _G.print = function() end
  local ok, err = pcall(f)
  _G.print = ancien
  if not (ok) then
    return error(err)
  end
end
push(helpers.runTest("différentiel mouvements/captures sur 50 parties aléatoires", function()
  math.randomseed(20261010)
  for partie = 1, 50 do
    local ai = Ai.depuis_jeu(Rithmomachia())
    for ply = 1, 30 do
      if ai:fin() then
        break
      end
      local coups = ai:coups()
      if #coups == 0 then
        break
      end
      if ply <= 3 or ply % 7 == 0 then
        sans_bruit(function()
          return compare(ai, "partie " .. tostring(partie) .. " ply " .. tostring(ply))
        end)
      end
      local c = coups[math.random(#coups)]
      ai:jouer(c)
    end
  end
end))
push(helpers.runTest("aller-retour jouer/annuler (pyramides incluses)", function()
  math.randomseed(7)
  local ai = Ai.depuis_jeu(Rithmomachia())
  local n = 0
  for ply = 1, 40 do
    local coups = ai:coups()
    if #coups == 0 then
      break
    end
    local avant = etat_chaine(ai)
    local h1, h2 = ai:hachage()
    local fin_avant = ai:fin()
    local c = coups[math.random(#coups)]
    ai:jouer(c)
    ai:annuler()
    helpers.assertEqual(etat_chaine(ai), avant, "plateau non restauré (ply " .. tostring(ply) .. ")")
    local h3, h4 = ai:hachage()
    helpers.assertEqual(tostring(h1) .. "," .. tostring(h2), tostring(h3) .. "," .. tostring(h4), "hachage non restauré (ply " .. tostring(ply) .. ")")
    helpers.assertEqual(tostring(ai:fin()), tostring(fin_avant), "état de fin non restauré (ply " .. tostring(ply) .. ")")
    ai:jouer(c)
    n = n + #c.victimes
  end
  return helpers.assertTrue(n > 0, "aucune capture rencontrée dans le test d'aller-retour")
end))
push(helpers.runTest("captures : rencontre, assaut, puissance vs module", function()
  local attendu
  attendu = function(ai, x, y)
    local res = { }
    local _list_0 = ai:victimes_pour(x, y)
    for _index_0 = 1, #_list_0 do
      local v = _list_0[_index_0]
      res[cle(v[1], v[2])] = true
    end
    return res
  end
  local ai = Ai.vide()
  ai:placer("rond", 1, 5, 1, 1)
  ai:placer("rond", 2, 5, 2, 2)
  helpers.assertTrue(attendu(ai, 1, 1)["2,2"], "rencontre non détectée")
  sans_bruit(function()
    return compare(ai, "rencontre")
  end)
  ai = Ai.vide()
  ai:placer("rond", 1, 5, 1, 1)
  ai:placer("rond", 2, 6, 2, 2)
  helpers.assertFalse(attendu(ai, 1, 1)["2,2"], "fausse rencontre")
  sans_bruit(function()
    return compare(ai, "pas de capture")
  end)
  ai = Ai.vide()
  ai:placer("rond", 1, 36, 1, 1)
  ai:placer("carre", 2, 12, 1, 5)
  helpers.assertTrue(attendu(ai, 1, 1)["1,5"], "assaut non détecté")
  sans_bruit(function()
    return compare(ai, "assaut")
  end)
  ai = Ai.vide()
  ai:placer("rond", 1, 3, 1, 1)
  ai:placer("carre", 2, 81, 2, 2)
  helpers.assertTrue(attendu(ai, 1, 1)["2,2"], "puissance non détectée")
  sans_bruit(function()
    return compare(ai, "puissance")
  end)
  ai = Ai.vide()
  ai:placer("rond", 1, 16, 1, 1)
  ai:placer_pyramide(2, 2, 2, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "triangle",
      valeur = 25
    },
    {
      forme = "carre",
      valeur = 64
    }
  })
  helpers.assertTrue(attendu(ai, 1, 1)["2,2"], "capture d'une pyramide par un étage non détectée")
  return sans_bruit(function()
    return compare(ai, "pyramide victime")
  end)
end))
push(helpers.runTest("victoire : capture de la pyramide adverse", function()
  local ai = Ai.vide()
  ai:placer_pyramide(2, 5, 5, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "triangle",
      valeur = 25
    },
    {
      forme = "triangle",
      valeur = 36
    },
    {
      forme = "carre",
      valeur = 49
    },
    {
      forme = "carre",
      valeur = 64
    }
  })
  ai:placer_pyramide(1, 8, 16, {
    {
      forme = "rond",
      valeur = 1
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai:placer("rond", 1, 16, 3, 3)
  ai.trait = 1
  helpers.assertFalse(ai:fin(), "partie non terminée au départ")
  local cible = nil
  local _list_0 = ai:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.depart[1] == 3 and c.depart[2] == 3 and c.arrivee[1] == 4 and c.arrivee[2] == 4 then
      cible = c
    end
  end
  helpers.assertTrue(cible, "coup (3,3)->(4,4) absent")
  helpers.assertTrue(#cible.victimes > 0, "la pyramide blanche doit être capturable")
  ai:jouer(cible)
  helpers.assertFalse(ai.c[5][5], "pyramide blanche non retirée")
  return helpers.assertEqual(ai:fin(), -Recherche.MAT, "la victoire noire doit valoir -MAT pour les blancs au trait")
end))
local position_symetrique
position_symetrique = function()
  local ai = Ai.vide()
  local specs = {
    {
      2,
      16,
      "rond",
      2
    },
    {
      4,
      16,
      "rond",
      4
    },
    {
      6,
      16,
      "rond",
      8
    },
    {
      3,
      15,
      "triangle",
      9
    },
    {
      5,
      15,
      "triangle",
      16
    },
    {
      4,
      14,
      "carre",
      25
    },
    {
      6,
      14,
      "carre",
      36
    }
  }
  for _index_0 = 1, #specs do
    local s = specs[_index_0]
    local x, y, f, v = s[1], s[2], s[3], s[4]
    ai:placer(f, 1, v, x, y)
    ai:placer(f, 2, v, x, 17 - y)
  end
  ai:recalculer_hachage()
  return ai
end
push(helpers.runTest("force : le niveau 5 bat le niveau 1 (position symétrique)", function()
  math.randomseed(999)
  local total = 6
  local gagnes = 0
  for partie = 1, total do
    local fort_noir = partie % 2 == 1
    local couleur_fort = fort_noir and 1 or 2
    local ai = position_symetrique()
    if partie <= 3 then
      ai.trait = 1
    else
      ai.trait = 2
    end
    local gagnant = 0
    for ply = 1, 35 do
      local f = ai:fin()
      if f then
        gagnant = f > 0 and ai.trait or 3 - ai.trait
        break
      end
      local est_fort = (ai.trait == 1) == fort_noir
      local opts = est_fort and {
        niveau = 5,
        temps = 120
      } or {
        niveau = 1
      }
      local c = Recherche.meilleur_coup(ai, opts)
      if not (c) then
        gagnant = 3 - ai.trait
        break
      end
      ai:jouer(c)
    end
    if gagnant == 0 then
      local m = 0
      for y = 1, ai.rows do
        for x = 1, ai.cols do
          local p = ai.c[y][x]
          if p then
            local v = valeur_piece(p)
            m = m + (p.couleur == 1 and v or -v)
          end
        end
      end
      gagnant = m > 0 and 1 or (m < 0 and 2 or 0)
    end
    if gagnant == couleur_fort then
      gagnes = gagnes + 1
    end
  end
  return helpers.assertTrue(gagnes >= 4, "le niveau 5 n'a gagné que " .. tostring(gagnes) .. "/" .. tostring(total))
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

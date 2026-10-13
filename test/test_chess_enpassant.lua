local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local concat
concat = table.concat
local serialiser
serialiser = function(v)
  local t = type(v)
  if t == "table" then
    local parties = { }
    for k, val in pairs(v) do
      if not (type(val) == "function") then
        local cle = type(k) == "number" and "[" .. tostring(k) .. "]" or "[\"" .. tostring(k) .. "\"]"
        parties[#parties + 1] = tostring(cle) .. " = " .. tostring(serialiser(val)) .. ","
      end
    end
    return "{" .. concat(parties, "") .. "}"
  elseif t == "string" then
    return string.format("%q", v)
  else
    return tostring(v)
  end
end
package.loaded["dump"] = serialiser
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
  COLOR_GRAY_B = 0xBBBBBB,
  COLOR_GRAY_D = 0xDDDDDD,
  COLOR_GRAY = 0x888888,
  new = function(l, h)
    return {
      fill = (function() end),
      getWidth = function()
        return (l or 0)
      end,
      getHeight = function()
        return (h or 0)
      end,
      paintCircle = (function() end),
      paintRect = (function() end),
      setRotation = (function() end)
    }
  end
}
local store = { }
local R = (require("bg_ouverture")).Reglages
R.data_dir = "./tests/tmp"
R.new_settings = function(chemin)
  local _update_0 = chemin
  store[_update_0] = store[_update_0] or { }
  local d = store[chemin]
  return {
    readSetting = function(_, cle)
      return d[cle]
    end,
    saveSetting = function(_, cle, v)
      d[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
os.execute("mkdir -p tests/tmp")
os.remove("./tests/tmp/chess.sav")
os.remove("./tests/tmp/chess_chrono1.sav")
os.remove("./tests/tmp/chess_chrono2.sav")
os.remove("./tests/tmp/chess_machine.sav")
package.loaded["bg_uci"] = {
  localiser_binaire = function()
    return nil, {
      emplacements = function()
        return { }
      end
    }
  end
}
local faux_adv = { }
faux_adv.demarrer = function()
  return nil
end
package.loaded["adversaire_uci"] = {
  nouveau = function()
    return faux_adv
  end
}
local ChessModule = require("board_games_chess")
local def = ChessModule.def
local jeu = require("bg_echecs")
local CoupsUci = require("coups_uci")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local nouvelle
nouvelle = function()
  return def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
end
local piece_en
piece_en = function(notation)
  local fichier = notation:sub(1, 1):byte() % 32
  local rangee = tonumber(notation:sub(2, 2))
  local p = jeu.plateau[9 - rangee] and jeu.plateau[9 - rangee][fichier]
  return (p and p._let) or nil
end
local case
case = function(notation)
  local fichier = notation:sub(1, 1):byte() % 32
  local rangee = tonumber(notation:sub(2, 2))
  return {
    fichier,
    9 - rangee
  }
end
local jouer
jouer = function(uci)
  local ok, err = CoupsUci.appliquer(jeu, uci)
  return helpers.assertTrue(ok, "coup " .. tostring(uci) .. " refusé : " .. tostring(err))
end
local refuser
refuser = function(uci, pourquoi)
  local ok, err = CoupsUci.appliquer(jeu, uci)
  return helpers.assertFalse(ok, tostring(pourquoi) .. " : " .. tostring(uci) .. " doit être refusé (rendu : " .. tostring(err) .. ")")
end
local coups_de
coups_de = function(p)
  local liste = { }
  local d = CoupsUci.uci_depuis_case(p.position)
  if not (d) then
    return liste
  end
  for x = 1, 8 do
    for y = 1, 8 do
      if jeu:verifier_coup({
        x,
        y
      }, p, false, false, jeu.sans_verification) then
        liste[#liste + 1] = tostring(d) .. tostring(CoupsUci.uci_depuis_case({
          x,
          y
        }))
      end
    end
  end
  return liste
end
local contient
contient = function(liste, uci)
  for _index_0 = 1, #liste do
    local c = liste[_index_0]
    if c == uci then
      return true
    end
  end
  return false
end
push(helpers.runTest("prise en passant legale e5d6 : le pion d5 est pris", function()
  nouvelle()
  local _list_0 = {
    "e2e4",
    "a7a6",
    "e4e5",
    "d7d5"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    jouer(c)
  end
  helpers.assertEqual(tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "d5", "le pion noir d5 est la cible en passant")
  helpers.assertEqual(piece_en("e5"), "P", "pion blanc en e5 avant la prise")
  helpers.assertFalse(piece_en("d6"), "case d6 vide avant la prise")
  jouer("e5d6")
  helpers.assertEqual(piece_en("d6"), "P", "le pion blanc est sur d6")
  helpers.assertFalse(piece_en("d5"), "le pion noir d5 est retire")
  helpers.assertFalse(piece_en("e5"), "case e5 liberee")
  return helpers.assertEqual(jeu.joueur, 2, "aux noirs de jouer apres la prise")
end))
push(helpers.runTest("prise en passant : le coup figure bien parmi les coups legaux", function()
  nouvelle()
  local _list_0 = {
    "e2e4",
    "a7a6",
    "e4e5",
    "d7d5"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    jouer(c)
  end
  local pion = jeu.plateau[case("e5")[2]][case("e5")[1]]
  helpers.assertEqual(pion._let, "P", "pion blanc en e5")
  return helpers.assertTrue(contient(coups_de(pion), "e5d6"), "e5d6 est légal : " .. tostring(concat(coups_de(pion), ' ')))
end))
push(helpers.runTest("prise en passant illegale e5f6 : cible en passant sur la colonne h", function()
  nouvelle()
  local _list_0 = {
    "e2e4",
    "a7a6",
    "e4e5",
    "h7h5"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    jouer(c)
  end
  helpers.assertEqual(tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "h5", "le pion noir h5 est la cible en passant")
  helpers.assertEqual(piece_en("e5"), "P", "pion blanc en e5 (5e rangee)")
  helpers.assertEqual(piece_en("h5"), "P", "pion noir en h5")
  refuser("e5f6", "f6 n'est pas sur la colonne de la cible (h)")
  helpers.assertEqual(piece_en("h5"), "P", "le pion noir h5 est toujours la")
  helpers.assertEqual(piece_en("e5"), "P", "le pion blanc n'a pas bouge")
  helpers.assertEqual(piece_en("f6"), nil, "case f6 toujours vide")
  helpers.assertEqual(tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "h5", "cible en passant inchangee")
  local pion = jeu.plateau[case("e5")[2]][case("e5")[1]]
  return helpers.assertFalse(contient(coups_de(pion), "e5f6"), "e5f6 n'est même pas proposé : " .. tostring(concat(coups_de(pion), ' ')))
end))
push(helpers.runTest("prise en passant illegale d5c6 : cible deux colonnes plus loin", function()
  nouvelle()
  local _list_0 = {
    "d2d4",
    "g8f6",
    "d4d5",
    "a7a5"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    jouer(c)
  end
  helpers.assertEqual(tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "a5", "le pion noir a5 est la cible en passant")
  helpers.assertEqual(piece_en("d5"), "P", "pion blanc en d5 (5e rangee)")
  refuser("d5c6", "c6 n'est pas sur la colonne de la cible (a)")
  helpers.assertEqual(piece_en("a5"), "P", "le pion noir a5 est toujours la")
  helpers.assertEqual(piece_en("d5"), "P", "le pion blanc n'a pas bouge")
  return helpers.assertEqual(piece_en("c6"), nil, "case c6 toujours vide")
end))
push(helpers.runTest("prise en passant : oubliee apres un autre coup", function()
  nouvelle()
  local _list_0 = {
    "e2e4",
    "a7a6",
    "e4e5",
    "d7d5"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    jouer(c)
  end
  helpers.assertTrue(jeu.prise_en_passant ~= nil, "cible en passant disponible apres d7d5")
  jouer("g1f3")
  helpers.assertEqual(jeu.prise_en_passant, nil, "cible en passant oubliee apres g1f3")
  jouer("b8c6")
  helpers.assertEqual(jeu.prise_en_passant, nil, "cible en passant toujours oubliee")
  refuser("e5d6", "la cible en passant a ete oubliee")
  helpers.assertEqual(piece_en("d5"), "P", "le pion noir d5 est toujours la")
  return helpers.assertEqual(piece_en("e5"), "P", "le pion blanc n'a pas bouge")
end))
push(helpers.runTest("prise en passant noire a4b3 : le pion b4 est pris", function()
  nouvelle()
  local _list_0 = {
    "g1f3",
    "a7a5",
    "a2a3",
    "a5a4",
    "b2b4"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    jouer(c)
  end
  helpers.assertEqual(tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "b4", "le pion blanc b4 est la cible en passant")
  jouer("a4b3")
  helpers.assertEqual(piece_en("b3"), "P", "le pion noir est sur b3")
  helpers.assertFalse(piece_en("b4"), "le pion blanc b4 est retire")
  return helpers.assertEqual(jeu.joueur, 1, "aux blancs de jouer")
end))
push(helpers.runTest("pas diagonal vers une case vide : refuse", function()
  nouvelle()
  local _list_0 = {
    "e2e4",
    "a7a6",
    "e4e5"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    jouer(c)
  end
  helpers.assertEqual(jeu.prise_en_passant, nil, "aucune cible en passant")
  refuser("e5d6", "d6 est vide et aucun pion ne vient de doubler")
  refuser("e5f6", "f6 est vide et aucun pion ne vient de doubler")
  return helpers.assertEqual(piece_en("e5"), "P", "le pion blanc n'a pas bouge")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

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
    joueur = 2,
    niveau = 5
  })
end
local journal = {
  "d2d4",
  "e7e5",
  "d1d2",
  "g8f6",
  "c2c4",
  "b8c6",
  "d4d5",
  "c6b4",
  "b1c3",
  "f8c5",
  "g1f3",
  "d7d6",
  "e2e4",
  "e8g8",
  "a2a3",
  "f8e8",
  "a3b4",
  "c5b4",
  "a1a4"
}
local coups_candidats
coups_candidats = function(couleur)
  local liste = { }
  local _list_0 = jeu.plateau
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local _continue_0 = false
      repeat
        local p = ligne[_index_1]
        if not (p and p.couleur == couleur) then
          _continue_0 = true
          break
        end
        local d = CoupsUci.uci_depuis_case(p.position)
        if not (d) then
          _continue_0 = true
          break
        end
        for x = 1, 8 do
          for y = 1, 8 do
            if jeu:verifier_coup({
              x,
              y
            }, p, false, false, jeu.sans_verification) then
              local a = CoupsUci.uci_depuis_case({
                x,
                y
              })
              liste[#liste + 1] = tostring(d) .. tostring(a)
            end
          end
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  return liste
end
local empreinte_plateau
empreinte_plateau = function()
  if not (jeu.plateau) then
    return ""
  end
  local cellules = { }
  local _list_0 = jeu.plateau
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local c = ligne[_index_1]
      cellules[#cellules + 1] = c and tostring(c._let) .. tostring(c.couleur) .. tostring(c.position[1]) .. "," .. tostring(c.position[2]) or "."
    end
  end
  return concat(cellules, "")
end
local planter_avec
planter_avec = function(uci)
  nouvelle()
  for _index_0 = 1, #journal do
    local c = journal[_index_0]
    def.appliquer_coup_machine(c, { })
  end
  local ok, err = def.appliquer_coup_machine(uci, { })
  if not (ok) then
    return { }
  end
  local avant = empreinte_plateau()
  local plantes = { }
  ok, err = pcall(function()
    return def.texte_statut()
  end)
  if not (ok) then
    plantes[#plantes + 1] = "texte_statut : " .. tostring(err)
  end
  ok, err = pcall(function()
    return def.est_finie()
  end)
  if not (ok) then
    plantes[#plantes + 1] = "est_finie : " .. tostring(err)
  end
  ok, err = pcall(function()
    return def.resultat_partie()
  end)
  if not (ok) then
    plantes[#plantes + 1] = "resultat_partie : " .. tostring(err)
  end
  ok, err = pcall(function()
    return def.a_la_machine({
      machine = true,
      joueur = 1
    })
  end)
  if not (ok) then
    plantes[#plantes + 1] = "a_la_machine : " .. tostring(err)
  end
  if empreinte_plateau() ~= avant then
    plantes[#plantes + 1] = "position modifiée par la détection"
  end
  return plantes
end
push(helpers.runTest("position du crash : les 19 coups du journal passent", function()
  nouvelle()
  for _index_0 = 1, #journal do
    local c = journal[_index_0]
    local ok, err = def.appliquer_coup_machine(c, { })
    helpers.assertTrue(ok, "coup " .. tostring(c) .. " refusé : " .. tostring(err))
  end
  helpers.assertEqual(jeu.joueur, 2, "aux noirs de jouer")
  return helpers.assertEqual(#coups_candidats(2), 32, "coups candidats des noirs")
end))
push(helpers.runTest("chaque coup legal noir déclenche la fin de partie sans erreur", function()
  local candidats = coups_candidats(2)
  local plantes = { }
  for _index_0 = 1, #candidats do
    local uci = candidats[_index_0]
    local p = planter_avec(uci)
    if #p > 0 then
      plantes[#plantes + 1] = tostring(uci) .. " -> " .. tostring(concat(p, ' ; '))
    end
  end
  for _index_0 = 1, #plantes do
    local p = plantes[_index_0]
    local _scrap_0 = (print("    PLANTE : " .. tostring(p)))
  end
  return helpers.assertEqual(#plantes, 0, "aucun coup noir ne doit planter la détection de fin de partie")
end))
push(helpers.runTest("a7a5 (double pas) : la détection des blancs ne plante pas", function()
  local plantes = planter_avec("a7a5")
  helpers.assertEqual(#plantes, 0, "a7a5 ne doit rien planter")
  helpers.assertEqual(jeu.joueur, 1, "aux blancs de jouer")
  helpers.assertTrue(jeu.prise_en_passant ~= nil, "une cible en passant existe")
  return helpers.assertFalse(def.est_finie(), "les blancs ont des coups légaux")
end))
push(helpers.runTest("vraie prise en passant e5d6 : aucun plantage, position intacte", function()
  local suite = {
    "e2e4",
    "a7a6",
    "e4e5",
    "d7d5",
    "e5d6"
  }
  nouvelle()
  for _index_0 = 1, #suite do
    local c = suite[_index_0]
    local ok, err = def.appliquer_coup_machine(c, { })
    helpers.assertTrue(ok, "coup " .. tostring(c) .. " refusé : " .. tostring(err))
  end
  helpers.assertEqual(jeu.joueur, 2, "aux noirs de jouer après la prise en passant")
  local avant = empreinte_plateau()
  local ok, err = pcall(function()
    return def.texte_statut()
  end)
  helpers.assertTrue(ok, "texte_statut ne plante pas (" .. tostring(err) .. ")")
  ok, err = pcall(function()
    return def.est_finie()
  end)
  helpers.assertTrue(ok, "est_finie ne plante pas (" .. tostring(err) .. ")")
  return helpers.assertEqual(empreinte_plateau(), avant, "la détection n'a pas bougé la position")
end))
local POSITION_EP = {
  "       ♝ ",
  "  ♞   ♞  ",
  "        ",
  "     ♔   ",
  "   ♙♟     ",
  "     ♝   ",
  "        ",
  "♚        "
}
push(helpers.runTest("prise en passant : seule parade, pas de faux mat", function()
  nouvelle()
  jeu:creer_plateau(POSITION_EP)
  jeu.joueur = 1
  local cible = jeu.plateau[4][5]
  helpers.assertEqual(cible and cible._let, "P", "le pion noir est en e5")
  jeu.prise_en_passant = cible
  helpers.assertTrue(jeu:case_menacee(jeu.roi[1].position), "le roi blanc est en échec")
  local avant = empreinte_plateau()
  local ok, err = pcall(function()
    return def.est_finie()
  end)
  helpers.assertTrue(ok, "est_finie ne plante pas (" .. tostring(err) .. ")")
  helpers.assertFalse(def.est_finie(), "la prise en passant e5-d6 est un coup légal (pas de mat)")
  ok, err = pcall(function()
    return def.resultat_partie()
  end)
  helpers.assertTrue(ok, "resultat_partie ne plante pas (" .. tostring(err) .. ")")
  helpers.assertEqual(def.resultat_partie(), nil, "aucun résultat : la partie continue")
  local lignes = def.texte_statut()
  helpers.assertEqual(lignes[1], "Échec !", "échec annoncé, pas de mat")
  return helpers.assertEqual(empreinte_plateau(), avant, "la détection n'a pas bougé la position")
end))
push(helpers.runTest("détection en erreur : statut, est_finie et tour de machine ne plantent pas", function()
  nouvelle()
  def.appliquer_coup_machine("e2e4", { })
  def.appliquer_coup_machine("e7e5", { })
  local origine = jeu.verifier_coup
  local cassee
  cassee = function(self, arrivee, piece, roque, attaque, ignore)
    if piece == nil then
      piece = nil
    end
    if roque == nil then
      roque = false
    end
    if attaque == nil then
      attaque = false
    end
    if ignore == nil then
      ignore = false
    end
    if getmetatable(arrivee) == nil then
      error("panne simulée du calcul de fin de partie")
    end
    return origine(self, arrivee, piece or jeu.piece, roque, attaque, ignore)
  end
  jeu.verifier_coup = cassee
  local ok, err = pcall(function()
    return def.texte_statut()
  end)
  helpers.assertTrue(ok, "texte_statut survit à l'erreur (" .. tostring(err) .. ")")
  local lignes = def.texte_statut()
  local _scrap_0 = (print("    statut en erreur : " .. tostring(concat(lignes, ' / '))))
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    helpers.assertFalse((l:find("Échec", 1, true) or l:find("échec", 1, true) or l:find("mat", 1, true) or l:find("Pat", 1, true)), "pas d'annonce de fin de partie : " .. tostring(l))
  end
  ok, err = pcall(function()
    return def.est_finie()
  end)
  helpers.assertTrue(ok, "est_finie survit à l'erreur (" .. tostring(err) .. ")")
  helpers.assertFalse(def.est_finie(), "pas de fin de partie annoncée")
  ok, err = pcall(function()
    return def.a_la_machine({
      machine = true,
      joueur = 2
    })
  end)
  helpers.assertTrue(ok, "a_la_machine survit à l'erreur (" .. tostring(err) .. ")")
  ok, err = pcall(function()
    return def.appliquer_coup_machine("g1f3", { })
  end)
  helpers.assertTrue(ok, "figer_chronos survit à l'erreur (" .. tostring(err) .. ")")
  jeu.verifier_coup = origine
  return helpers.assertTrue(def.appliquer_coup_machine("b8c6", { }), "le coup repasse une fois réparé")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

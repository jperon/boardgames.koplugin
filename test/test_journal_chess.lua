local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local sub, len
do
  local _obj_0 = require(".bg_utf8")
  sub, len = _obj_0.sub, _obj_0.len
end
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
local replace_col
replace_col = function(s, x, ch)
  return sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len(s))
end
local lignes_vides
lignes_vides = function()
  local _accum_0 = { }
  local _len_0 = 1
  for i = 1, 8 do
    _accum_0[_len_0] = "        "
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local preparer
preparer = function(lignes, joueur)
  jeu.historique = {
    { }
  }
  jeu:creer_plateau(lignes)
  jeu.joueur = joueur
  jeu.piece = nil
  jeu.depart = nil
  jeu.a_promouvoir = nil
  jeu.prise_en_passant = nil
  jeu.clics_piece = 0
  jeu.sans_verification = false
  return true
end
local piece_en
piece_en = function(notation)
  local fichier = notation:sub(1, 1):byte() % 32
  local rangee = tonumber(notation:sub(2, 2))
  local p = jeu.plateau[9 - rangee] and jeu.plateau[9 - rangee][fichier]
  return (p and p._let) or nil
end
local nouvelle
nouvelle = function()
  return def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
end
local berger = {
  "e2e4",
  "e7e5",
  "f1c4",
  "b8c6",
  "d1h5",
  "g8f6",
  "h5f7"
}
push(helpers.runTest("coups! : les deux coups d'ouverture sont journalises", function()
  nouvelle()
  helpers.assertFalse(def.tap(5, 7), "selection e2 (l'etat ne change pas)")
  helpers.assertTrue(def.tap(5, 5), "e2e4 joue")
  helpers.assertFalse(def.tap(5, 2), "selection e7 (l'etat ne change pas)")
  helpers.assertTrue(def.tap(5, 4), "e7e5 joue")
  helpers.assertEqual(concat(def.coups(), ","), "e2e4,e7e5", "journal des deux coups")
  return helpers.assertEqual(#jeu.historique, 1, "une paire dans l'historique")
end))
push(helpers.runTest("noter_dernier! : camp par parite, ligne complete", function()
  nouvelle()
  helpers.assertEqual(def.noter_dernier(), nil, "journal vide -> nil")
  def.tap(5, 7)
  def.tap(5, 5)
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs e2e4")
  def.tap(5, 2)
  def.tap(5, 4)
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs e7e5")
end))
push(helpers.runTest("coups! renvoie une copie (le journal n'est pas mutable par l'appelant)", function()
  nouvelle()
  def.tap(5, 7)
  def.tap(5, 5)
  local l = def.coups()
  l[1] = "a1a2"
  return helpers.assertEqual(def.coups()[1], "e2e4", "journal intact")
end))
push(helpers.runTest("promotion : le coup promu est journalise (a7a8q)", function()
  nouvelle()
  local base = lignes_vides()
  base[7] = replace_col(base[7], 1, "♙")
  base[1] = replace_col(base[1], 1, "♔")
  base[8] = replace_col(base[8], 8, "♚")
  preparer(base, 1)
  faux.UIManager.affichages = { }
  def.tap(1, 2)
  helpers.assertTrue(def.tap(1, 1), "a7a8 joue (promotion)")
  local dlg = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(dlg and dlg.modal, "dialogue de promotion modal")
  dlg.buttons[1][1].callback()
  helpers.assertEqual(concat(def.coups(), ","), "a7a8q", "promotion journalisee en UCI")
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs a7a8q")
end))
push(helpers.runTest("rejouer! : aller-retour sur la partie du berger", function()
  nouvelle()
  for _index_0 = 1, #berger do
    local c = berger[_index_0]
    helpers.assertTrue(def.appliquer_coup_machine(c, { }), "coup " .. tostring(c) .. " applique")
  end
  local attendu = jeu:afficher()
  local journal = def.coups()
  helpers.assertEqual(concat(journal, ","), concat(berger, ","), "journal de la partie")
  local trait_avant = jeu.joueur
  helpers.assertTrue(def.rejouer(journal), "rejeu accepte")
  helpers.assertEqual(jeu:afficher(), attendu, "meme position apres rejeu")
  helpers.assertEqual(concat(def.coups(), ","), concat(berger, ","), "journal identique")
  helpers.assertEqual(jeu.joueur, trait_avant, "trait identique apres rejeu")
  return nouvelle()
end))
push(helpers.runTest("rejouer! : coup illegal -> faux", function()
  nouvelle()
  local illegale = {
    "a1a8"
  }
  helpers.assertFalse(def.rejouer(illegale), "coup illegal refuse")
  local repetee = {
    "e2e4",
    "e2e4"
  }
  helpers.assertFalse(def.rejouer(repetee), "second coup illegal refuse")
  return helpers.assertEqual(#def.coups(), 1, "journal s'arrete au coup refuse")
end))
push(helpers.runTest("rejouer! : remis a neuf comme une nouvelle partie", function()
  local cfg = {
    machine = true,
    joueur = 2,
    niveau = 5
  }
  def.nouvelle_partie_humaine(cfg)
  jeu.joueur = 1
  def.appliquer_coup_machine(nil, { })
  helpers.assertFalse(def.a_la_machine(cfg), "machine bloquee avant rejeu")
  jeu.sans_verification = true
  local un_coup = {
    "e2e4"
  }
  def.rejouer(un_coup)
  helpers.assertFalse(jeu.sans_verification, "verifications reactives")
  helpers.assertEqual(jeu.joueur, 2, "trait apres rejeu du seul coup")
  jeu.joueur = 1
  helpers.assertTrue(def.a_la_machine(cfg), "machine relancee par le rejeu")
  return nouvelle()
end))
push(helpers.runTest("sauvegarde/rechargement : les coups UCI survivent", function()
  nouvelle()
  def.appliquer_coup_machine("e2e4", { })
  def.appliquer_coup_machine("e7e5", { })
  def.sauver_sauvegarde()
  nouvelle()
  helpers.assertEqual(#def.coups(), 0, "journal vide apres nouvelle partie")
  def.charger_sauvegarde()
  helpers.assertEqual(concat(def.coups(), ","), "e2e4,e7e5", "journal relu du .sav")
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs e7e5")
  helpers.assertEqual(jeu.joueur, 1, "trait restaure")
  return helpers.assertEqual(piece_en("e4"), "P", "pion e4 restaure")
end))
push(helpers.runTest("revue ciblée : promotion puis rechargement, le coup n'est pas perdu", function()
  nouvelle()
  local base = lignes_vides()
  base[7] = replace_col(base[7], 1, "♙")
  base[1] = replace_col(base[1], 1, "♔")
  base[8] = replace_col(base[8], 8, "♚")
  preparer(base, 1)
  faux.UIManager.affichages = { }
  def.tap(1, 2)
  helpers.assertTrue(def.tap(1, 1), "a7a8 joue")
  faux.UIManager.affichages[#faux.UIManager.affichages].buttons[1][1].callback()
  def.sauver_sauvegarde()
  nouvelle()
  def.charger_sauvegarde()
  helpers.assertEqual(concat(def.coups(), ","), "a7a8q", "coups UCI relus apres rechargement")
  helpers.assertEqual(piece_en("a8"), "D", "dame toujours en a8")
  helpers.assertEqual(jeu.joueur, 2, "trait aux noirs apres rechargement")
  return nouvelle()
end))
local ecrire_sav
ecrire_sav = function(contenu)
  do
    local f = io.open("./tests/tmp/chess.sav", "w")
    if f then
      f:write(contenu)
      return f:close()
    end
  end
end
local position_depart
position_depart = function()
  nouvelle()
  jeu:commencer()
  return jeu:afficher()
end
push(helpers.runTest("ancien chess.sav (sans ligne coups=) -> partie neuve, sans exception", function()
  local attendu = position_depart()
  ecrire_sav("1\ne2 e4\n" .. tostring(attendu) .. "\n")
  local ok, err = pcall(function()
    return def.charger_sauvegarde()
  end)
  helpers.assertTrue(ok, "aucune exception (" .. tostring(tostring(err)) .. ")")
  helpers.assertEqual(jeu:afficher(), attendu, "plateau de depart restaure")
  return helpers.assertEqual(#def.coups(), 0, "journal vide")
end))
push(helpers.runTest("chess.sav tronque ou vide -> partie neuve, sans exception", function()
  local attendu = position_depart()
  local _list_0 = {
    "",
    "1\n",
    "1\ncoups=e2e4\n"
  }
  for _index_0 = 1, #_list_0 do
    local contenu = _list_0[_index_0]
    ecrire_sav(contenu)
    local ok, err = pcall(function()
      return def.charger_sauvegarde()
    end)
    helpers.assertTrue(ok, "aucune exception (" .. tostring(len(contenu)) .. " octet(s)) : " .. tostring(tostring(err)))
    helpers.assertEqual(jeu:afficher(), attendu, "plateau de depart (contenu « " .. tostring(contenu) .. " »)")
    helpers.assertEqual(#def.coups(), 0, "journal vide (contenu « " .. tostring(contenu) .. " »)")
  end
  os.remove("./tests/tmp/chess.sav")
  return nouvelle()
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

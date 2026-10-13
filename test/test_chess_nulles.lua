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
local jouer
jouer = function(liste)
  nouvelle()
  for _index_0 = 1, #liste do
    local c = liste[_index_0]
    local ok, err = def.appliquer_coup_machine(c, { })
    if not (ok) then
      helpers.assertTrue(false, "coup " .. tostring(c) .. " refuse : " .. tostring(err))
      return false
    end
  end
  return true
end
local statut
statut = function()
  return concat(def.texte_statut(), "\n")
end
local CoupsUci = require("coups_uci")
local sans_annonce
sans_annonce = function(quoi)
  local s = statut()
  helpers.assertFalse(s:find("Échec", 1, true), tostring(quoi) .. " : aucun « Échec » affiché")
  helpers.assertFalse(s:find("échec", 1, true), tostring(quoi) .. " : aucun « échec » affiché")
  helpers.assertFalse(s:find("mat", 1, true), tostring(quoi) .. " : aucun « mat » affiché")
  helpers.assertFalse(s:find("Pat", 1, true), tostring(quoi) .. " : aucun « Pat » affiché")
  helpers.assertFalse(s:find("nulle", 1, true), tostring(quoi) .. " : aucune « nulle » affichée")
  return true
end
local detection
detection = function(cfg)
  if cfg == nil then
    cfg = {
      machine = true,
      joueur = 3 - jeu.joueur
    }
  end
  local _list_0 = {
    {
      "texte_statut",
      function()
        return concat(def.texte_statut(), "\n")
      end
    },
    {
      "est_finie",
      function()
        return def.est_finie()
      end
    },
    {
      "resultat_partie",
      function()
        return def.resultat_partie()
      end
    },
    {
      "a_la_machine",
      function()
        return def.a_la_machine(cfg)
      end
    }
  }
  for _index_0 = 1, #_list_0 do
    local _des_0 = _list_0[_index_0]
    local quoi, appel
    quoi, appel = _des_0[1], _des_0[2]
    local ok, err = pcall(appel)
    if not (ok) then
      return tostring(quoi) .. " : " .. tostring(err)
    end
  end
  local _scrap_0 = nil
  return nil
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
local lire_chrono
lire_chrono = function(n)
  local f = io.open("./tests/tmp/chess_chrono" .. tostring(n) .. ".sav")
  if not (f) then
    return nil
  end
  local contenu = f:read("*a")
  f:close()
  local chargeur = load("return " .. tostring(contenu))
  return chargeur and chargeur()
end
local en_pause
en_pause = function(n)
  return (lire_chrono(n)) and (lire_chrono(n)).en_pause
end
local Pgn = require("bg_pgn")
local partie_roi_contre_roi = {
  "g1f3",
  "h7h6",
  "a2a4",
  "a7a6",
  "g2g4",
  "c7c6",
  "f1g2",
  "e7e6",
  "h1g1",
  "d8b6",
  "g2h3",
  "b6b2",
  "c1b2",
  "e6e5",
  "b2e5",
  "h6h5",
  "g4h5",
  "h8h5",
  "e5g7",
  "h5h3",
  "g7f8",
  "b7b6",
  "g1g8",
  "h3h2",
  "f3h2",
  "a8a7",
  "a1a2",
  "c8b7",
  "h2f1",
  "d7d6",
  "f8d6",
  "e8d7",
  "d6b8",
  "f7f5",
  "b8a7",
  "d7c7",
  "a7b6",
  "c7b6",
  "g8g2",
  "a6a5",
  "a2a1",
  "b6a6",
  "f1h2",
  "c6c5",
  "b1a3",
  "b7g2",
  "d1c1",
  "a6a7",
  "c1b1",
  "g2f1",
  "e1f1",
  "a7a8",
  "b1b8",
  "a8b8",
  "a3c4",
  "b8b7",
  "c4a5",
  "b7b8",
  "f1e1",
  "c5c4",
  "a5b7",
  "b8b7",
  "h2g4",
  "f5g4",
  "a4a5",
  "c4c3",
  "d2c3",
  "g4g3",
  "f2g3",
  "b7a8",
  "a1a2",
  "a8b7",
  "c3c4",
  "b7a8",
  "a2a4",
  "a8b8",
  "a5a6",
  "b8a8",
  "e1f1",
  "a8a7",
  "e2e3",
  "a7b8",
  "f1f2",
  "b8c7",
  "g3g4",
  "c7c8",
  "a4a1",
  "c8d8",
  "f2g1",
  "d8e7",
  "a1a2",
  "e7e8",
  "g1g2",
  "e8f8",
  "a2a3",
  "f8e7",
  "a3a5",
  "e7e6",
  "a5a4",
  "e6f7",
  "g2f1",
  "f7f6",
  "f1g1",
  "f6e6",
  "a4b4",
  "e6f6",
  "c2c3",
  "f6g6",
  "c4c5",
  "g6f7",
  "b4b1",
  "f7g8",
  "g4g5",
  "g8f7",
  "b1b3",
  "f7e6",
  "b3b1",
  "e6f5",
  "b1b6",
  "f5g5",
  "b6c6",
  "g5g4",
  "e3e4",
  "g4g5",
  "a6a7",
  "g5f4",
  "c6d6",
  "f4f3",
  "c5c6",
  "f3e4",
  "g1h1",
  "e4f5",
  "d6f6",
  "f5f6",
  "a7a8q",
  "f6e5",
  "c6c7",
  "e5f6",
  "a8h8",
  "f6g6",
  "h8d4",
  "g6h6",
  "d4b4",
  "h6h5",
  "b4h4",
  "h5h4",
  "h1g2",
  "h4h5",
  "g2f2",
  "h5g4",
  "f2e3",
  "g4f5",
  "e3d2",
  "f5g6",
  "d2e1",
  "g6h6",
  "e1f2",
  "h6g6",
  "f2g3",
  "g6h7",
  "g3f4",
  "h7g8",
  "f4f3",
  "g8h8",
  "c3c4",
  "h8h7",
  "f3f4",
  "h7g6",
  "f4e4",
  "g6h5",
  "e4d4",
  "h5g4",
  "d4e4",
  "g4g5",
  "c4c5",
  "g5g4",
  "e4d4",
  "g4g3",
  "c5c6",
  "g3f4",
  "d4c3",
  "f4f3",
  "c7c8q",
  "f3e4",
  "c3b2",
  "e4f3",
  "c8g4",
  "f3g4",
  "b2b1",
  "g4g3",
  "c6c7",
  "g3f4",
  "c7c8q",
  "f4f3",
  "b1c1",
  "f3e3",
  "c8c4",
  "e3f2",
  "c4d3",
  "f2g1",
  "d3e2",
  "g1h1",
  "e2h5",
  "h1g2",
  "h5d1",
  "g2g3",
  "d1g4",
  "g3g4"
}
local aller_retour = {
  "g1f3",
  "g8f6",
  "f3g1",
  "f6g8"
}
local repeter
repeter = function(motif, n)
  local coups = { }
  for _ = 1, n do
    for _index_0 = 1, #motif do
      local c = motif[_index_0]
      coups[#coups + 1] = c
    end
  end
  return coups
end
local prefixe
prefixe = function(coups, n)
  local _accum_0 = { }
  local _len_0 = 1
  for i = 1, n do
    _accum_0[_len_0] = coups[i]
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local verifie_nulle
verifie_nulle = function(texte, quoi)
  helpers.assertEqual(def.texte_statut()[1], texte, tostring(quoi) .. " : annonce en premiere ligne")
  helpers.assertTrue(def.est_finie(), tostring(quoi) .. " : partie finie")
  helpers.assertEqual(def.resultat_partie(), "1/2-1/2", tostring(quoi) .. " : resultat 1/2-1/2")
  helpers.assertFalse(def.a_la_machine({
    machine = true,
    joueur = 3 - jeu.joueur
  }), tostring(quoi) .. " : machine muette")
  helpers.assertTrue((en_pause(1)), tostring(quoi) .. " : chrono des blancs arrete")
  return helpers.assertTrue((en_pause(2)), tostring(quoi) .. " : chrono des noirs arrete")
end
push(helpers.runTest("triple repetition : 8 demi-coups d'aller-retour de cavaliers", function()
  local coups = repeter(aller_retour, 2)
  jouer(prefixe(coups, 6))
  helpers.assertFalse(def.est_finie(), "2 occurrences : pas de nulle")
  sans_annonce("apres 6 demi-coups")
  helpers.assertEqual(def.resultat_partie(), nil, "pas de resultat")
  jouer(coups)
  verifie_nulle("Nulle : triple répétition de la position.", "triple repetition")
  return helpers.assertEqual(detection(), nil, "aucune erreur dans la chaine de detection : " .. tostring(detection()))
end))
push(helpers.runTest("le mat reste annonce tel quel (prioritaire sur les nulles)", function()
  jouer(berger)
  helpers.assertEqual(def.texte_statut()[1], "Échec et mat : les blancs gagnent.", "mat annonce")
  return helpers.assertEqual(def.resultat_partie(), "1-0", "resultat du mat")
end))
push(helpers.runTest("annulation : la nulle disparait, memoisation", function()
  local coups = repeter(aller_retour, 2)
  jouer(prefixe(coups, 7))
  local snap = def.exporter()
  helpers.assertFalse(def.est_finie(), "pas finie avant le dernier coup")
  helpers.assertTrue(def.appliquer_coup_machine(coups[8], { }), "8e demi-coup")
  helpers.assertTrue(def.est_finie(), "nulle")
  helpers.assertEqual(def.texte_statut()[1], "Nulle : triple répétition de la position.", "stable")
  helpers.assertEqual(def.texte_statut()[1], "Nulle : triple répétition de la position.", "stable (2)")
  helpers.assertTrue(def.importer(snap, "annulation"))
  helpers.assertFalse(def.est_finie(), "l'annulation defait la nulle")
  sans_annonce("apres annulation")
  return helpers.assertTrue(def.a_la_machine({
    machine = true,
    joueur = 1
  }), "machine (noirs) relancee")
end))
push(helpers.runTest("sans verification : rien n'est detecte", function()
  local coups = repeter(aller_retour, 2)
  jouer(coups)
  helpers.assertTrue(def.est_finie(), "nulle avant de desactiver")
  jeu.sans_verification = true
  local ok = pcall(function()
    return def.resultat_partie()
  end)
  helpers.assertTrue(ok, "pas d'erreur")
  helpers.assertEqual(def.resultat_partie(), nil, "aucun resultat sans verification")
  jeu.sans_verification = false
end))
local generer
generer = function(graine, plies)
  local etat = graine
  local alea
  alea = function(n)
    etat = (etat * 1103515245 + 12345) % 2147483648
    return (math.floor(etat / 65536) % n) + 1
  end
  local m = Pgn.nouveau_moteur()
  m:commencer()
  local vus = { }
  local coups = { }
  local cle
  cle = function()
    return m:afficher() .. "|" .. m.joueur
  end
  vus[cle()] = 1
  for _ = 1, plies do
    local candidats = { }
    local _list_0 = Pgn.coups_legaux(m)
    for _index_0 = 1, #_list_0 do
      local uci = _list_0[_index_0]
      local depart = {
        uci:byte(1) - 96,
        9 - tonumber(uci:sub(2, 2))
      }
      local arrivee = {
        uci:byte(3) - 96,
        9 - tonumber(uci:sub(4, 4))
      }
      local piece = m.plateau[depart[2]][depart[1]]
      if piece and piece._let ~= "P" and not m.plateau[arrivee[2]][arrivee[1]] and #uci == 4 then
        candidats[#candidats + 1] = uci
      end
    end
    if #candidats == 0 then
      return nil
    end
    local uci = candidats[alea(#candidats)]
    if not (Pgn.appliquer(m, uci)) then
      return nil
    end
    local k = cle()
    vus[k] = (vus[k] or 0) + 1
    if vus[k] >= 3 then
      return nil
    end
    coups[#coups + 1] = uci
  end
  return coups
end
push(helpers.runTest("cinquante coups : 99 demi-coups non, 100 oui", function()
  local coups = nil
  for graine = 1, 600 do
    coups = generer(graine, 100)
    if coups then
      break
    end
  end
  helpers.assertTrue(coups ~= nil, "partie de 100 demi-coups sans prise, pion ni triple generee")
  jouer(prefixe(coups, 99))
  helpers.assertFalse(def.est_finie(), "99 demi-coups : pas de nulle")
  sans_annonce("99 demi-coups")
  jouer(coups)
  return verifie_nulle("Nulle : règle des 50 coups.", "cinquante coups")
end))
push(helpers.runTest("materiel insuffisant : roi contre roi apres une vraie partie", function()
  jouer(prefixe(partie_roi_contre_roi, #partie_roi_contre_roi - 1))
  helpers.assertFalse(def.est_finie(), "encore des pieces: pas de nulle")
  helpers.assertFalse(statut():find("Nulle", 1, true), "pas de nulle annoncee avant la derniere prise")
  jouer(partie_roi_contre_roi)
  return verifie_nulle("Nulle : matériel insuffisant.", "materiel insuffisant")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

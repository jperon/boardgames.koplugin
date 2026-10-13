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
    local quoi, appel = _list_0[_index_0]
    local ok, err = pcall(appel)
    if not (ok) then
      return tostring(quoi) .. " : " .. tostring(err)
    end
  end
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
local fou = {
  "f2f3",
  "e7e5",
  "g2g4",
  "d8h4"
}
local echec_simple = {
  "e2e4",
  "f7f5",
  "d1h5"
}
local pat = {
  "e2e3",
  "a7a5",
  "d1h5",
  "a8a6",
  "h5a5",
  "h7h5",
  "h2h4",
  "a6h6",
  "a5c7",
  "f7f6",
  "c7d7",
  "e8f7",
  "d7b7",
  "d8d3",
  "b7b8",
  "d3h7",
  "b8c8",
  "f7g6",
  "c8e6"
}
push(helpers.runTest("mat du berger : « Échec et mat : les blancs gagnent. »", function()
  jouer(berger)
  helpers.assertEqual(jeu.joueur, 2, "aux noirs de jouer")
  helpers.assertTrue(def.est_finie(), "les noirs n'ont plus aucun coup légal")
  helpers.assertEqual(def.resultat_partie(), "1-0", "les blancs gagnent")
  local lignes = def.texte_statut()
  helpers.assertEqual(lignes[1], "Échec et mat : les blancs gagnent.", "annonce en première ligne")
  return helpers.assertFalse(def.a_la_machine({
    machine = true,
    joueur = 1
  }, "la machine (noirs) n'est pas interrogée sur une position sans coup"))
end))
push(helpers.runTest("mat du fou : « Échec et mat : les noirs gagnent. »", function()
  jouer(fou)
  helpers.assertEqual(jeu.joueur, 1, "aux blancs de jouer")
  helpers.assertTrue(def.est_finie(), "les blancs n'ont plus aucun coup légal")
  helpers.assertEqual(def.resultat_partie(), "0-1", "les noirs gagnent")
  local lignes = def.texte_statut()
  helpers.assertEqual(lignes[1], "Échec et mat : les noirs gagnent.", "annonce en première ligne")
  return helpers.assertFalse(def.a_la_machine({
    machine = true,
    joueur = 2
  }, "la machine (blancs) n'est pas interrogée sur une position sans coup"))
end))
push(helpers.runTest("pat : « Pat : partie nulle. »", function()
  jouer(pat)
  helpers.assertEqual(jeu.joueur, 2, "aux noirs de jouer")
  helpers.assertFalse(jeu:case_menacee(jeu.roi[2].position), "le roi noir n'est PAS en échec")
  helpers.assertTrue(def.est_finie(), "les noirs n'ont plus aucun coup légal")
  helpers.assertEqual(def.resultat_partie(), "1/2-1/2", "partie nulle")
  local lignes = def.texte_statut()
  helpers.assertEqual(lignes[1], "Pat : partie nulle.", "annonce en première ligne")
  return helpers.assertFalse(def.a_la_machine({
    machine = true,
    joueur = 1
  }, "la machine (noirs) n'est pas interrogée sur une position sans coup"))
end))
push(helpers.runTest("échec simple : « Échec ! » et la partie continue", function()
  jouer(echec_simple)
  helpers.assertEqual(jeu.joueur, 2, "aux noirs de jouer")
  helpers.assertTrue(jeu:case_menacee(jeu.roi[2].position), "le roi noir est en échec (dame h5, diagonale h5-e8)")
  helpers.assertFalse(def.est_finie(), "les noirs ont une parade")
  helpers.assertEqual(def.resultat_partie(), nil, "partie non finie")
  local lignes = def.texte_statut()
  helpers.assertEqual(lignes[1], "Échec !", "annonce en première ligne")
  return helpers.assertTrue(def.a_la_machine({
    machine = true,
    joueur = 1
  }, "la machine (noirs) joue même en échec"))
end))
push(helpers.runTest("position normale : aucune annonce", function()
  nouvelle()
  sans_annonce("partie neuve")
  jouer({
    "e2e4",
    "e7e5",
    "g1f3"
  })
  return sans_annonce("après trois coups")
end))
push(helpers.runTest("verifications désactivées : aucune annonce", function()
  jouer(berger)
  helpers.assertEqual(def.texte_statut()[1], "Échec et mat : les blancs gagnent.")
  def.boutons_extra({
    rafraichir_barre = function() end
  })[1].rappel()
  helpers.assertEqual(jeu.sans_verification, true, "verifications désactivées")
  sans_annonce("mat avec verifications désactivées")
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  return helpers.assertFalse(jeu.sans_verification, "defaut retabli")
end))
push(helpers.runTest("memoiïsation : la clef inclut la position", function()
  jouer(fou)
  helpers.assertEqual(def.texte_statut()[1], "Échec et mat : les noirs gagnent.")
  nouvelle()
  helpers.assertTrue(def.rejouer({
    "e2e4",
    "e7e5",
    "g1f3",
    "b8c6"
  }, "quatre coups rejoues"))
  return sans_annonce("quatre coups, position normale")
end))
push(helpers.runTest("memoiïsation : un nouvel appel rend la même chose", function()
  jouer(berger)
  local attendu = def.texte_statut()[1]
  helpers.assertEqual(def.texte_statut()[1], attendu, "même résultat au second appel")
  return helpers.assertEqual(def.resultat_partie(), "1-0")
end))
push(helpers.runTest("annulation : l'annonce disparaît, la machine repart", function()
  nouvelle()
  for i = 1, #berger - 1 do
    local ok, err = def.appliquer_coup_machine(berger[i], { })
    helpers.assertTrue(ok, "coup " .. tostring(berger[i]) .. " appliqué (" .. tostring(err) .. ")")
  end
  local snap = def.exporter()
  helpers.assertFalse(def.est_finie(), "pas finie avant le dernier coup")
  sans_annonce("avant le coup du mat")
  helpers.assertTrue(def.appliquer_coup_machine(berger[#berger], { }), "le mat est joué")
  helpers.assertEqual(def.texte_statut()[1], "Échec et mat : les blancs gagnent.", "mat annoncé")
  helpers.assertFalse(def.a_la_machine({
    machine = true,
    joueur = 1
  }, "machine muette au mat"))
  helpers.assertTrue(def.importer(snap, "annulation"))
  helpers.assertFalse(def.est_finie(), "l'annulation défait le mat")
  sans_annonce("après annulation")
  return helpers.assertTrue(def.a_la_machine({
    machine = true,
    joueur = 2
  }, "machine relancée après annulation (blancs au trait)"))
end))
push(helpers.runTest("rejouer! : la memoiïsation est invalidée", function()
  nouvelle()
  helpers.assertTrue(def.rejouer(berger))
  helpers.assertEqual(def.texte_statut()[1], "Échec et mat : les blancs gagnent.", "mat retrouvé au rejeu")
  helpers.assertTrue(def.rejouer({
    "e2e4",
    "e7e5"
  }))
  return sans_annonce("après rejeu d'une partie courte")
end))
push(helpers.runTest("reprise (.sav) : le mat est relu, une nouvelle partie l'efface", function()
  jouer(berger)
  def.sauver_sauvegarde()
  nouvelle()
  sans_annonce("partie neuve apres sauvegarde")
  def.charger_sauvegarde()
  helpers.assertEqual(def.texte_statut()[1], "Échec et mat : les blancs gagnent.", "mat relu de chess.sav")
  helpers.assertEqual(def.resultat_partie(), "1-0", "resultat relu")
  nouvelle()
  return sans_annonce("nouvelle partie apres reprise")
end))
push(helpers.runTest("nouvelle partie après un mat : la machine repart", function()
  jouer(berger)
  helpers.assertFalse(def.a_la_machine({
    machine = true,
    joueur = 1
  }, "machine (noirs) muette au mat"))
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  helpers.assertTrue(def.a_la_machine({
    machine = true,
    joueur = 2
  }, "machine (blancs) au trait dans la partie neuve"))
  return sans_annonce("partie neuve")
end))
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
push(helpers.runTest("chronometres : un seul tourne, les deux s'arretent au mat", function()
  jouer(berger)
  helpers.assertTrue((en_pause(1)), "chrono des blancs arrete au mat")
  helpers.assertTrue((en_pause(2)), "chrono des noirs arrete au mat")
  nouvelle()
  jouer({
    "e2e4"
  })
  helpers.assertFalse((en_pause(1)), "les blancs viennent de jouer : leur compteur estarrete")
  helpers.assertTrue((en_pause(2)), "aux noirs de jouer : leur compteur tourne")
  jouer({
    "e2e4",
    "e7e5"
  })
  helpers.assertTrue((en_pause(1)), "aux blancs de jouer : le compteur des noirs estarrete")
  return helpers.assertFalse((en_pause(2)), "le compteur des blancs tourne")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

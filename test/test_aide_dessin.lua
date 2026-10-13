local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local floor
floor = math.floor
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local U = 40
local RAYON = floor(U / 8)
local compteur = {
  cercles = 0
}
local BB = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  COLOR_GRAY_A = 0xAAAAAA,
  COLOR_GRAY_B = 0xBBBBBB,
  COLOR_GRAY_D = 0xDDDDDD,
  COLOR_GRAY_E = 0xEEEEEE,
  COLOR_GRAY_8 = 0x888888,
  new = function(l, h)
    local bb = { }
    bb.fill = function() end
    bb.getWidth = function()
      return (l or 0)
    end
    bb.getHeight = function()
      return (h or 0)
    end
    bb.setRotation = function() end
    bb.paintRect = function() end
    bb.paintCircle = function(self, x, y, r, c, plein)
      if r == RAYON then
        compteur.cercles = compteur.cercles + 1
      end
    end
    bb.alphablitFrom = function() end
    bb.blitFrom = function() end
    bb.free = function() end
    return bb
  end
}
package.loaded["ffi/blitbuffer"] = BB
package.loaded["ui/widget/container/topcontainer"] = faux.widget()
local dessiner_en_compte
dessiner_en_compte = function(def, ctx)
  local bb = BB.new(320, 320)
  compteur.cercles = 0
  def.dessiner(bb, U, {
    nuit = false,
    orientation = false,
    u = U,
    aide = ctx
  })
  return compteur.cercles
end
local Rith = require("board_games_rithmomachia")
local MoteurRith = require("ai_rithmomachia")
local B = MoteurRith.BLANC
local position_temoin
position_temoin = function()
  Rith.S.jeu = MoteurRith.vide()
  Rith.S.jeu:placer("rond", B, 5, 3, 3)
  Rith.S.jeu:placer("rond", MoteurRith.NOIR, 5, 5, 5)
  Rith.S.jeu.trait = B
  Rith.S.sprite_u = nil
  Rith.S.sprites = { }
  Rith.UI.selectionner(3, 3)
  return true
end
push(helpers.runTest("rithmomachie : joueur_au_trait = trait courant", function()
  position_temoin()
  helpers.assertEqual(Rith.def.joueur_au_trait(), B, "trait aux blancs")
  Rith.S.jeu.trait = MoteurRith.NOIR
  return helpers.assertEqual(Rith.def.joueur_au_trait(), MoteurRith.NOIR, "trait aux noirs")
end))
local cercles_par_dessin
cercles_par_dessin = function(aide)
  local n = 0
  local bb = BB.new(320, 320)
  bb.paintCircle = function()
    n = n + 1
  end
  Rith.def.dessiner(bb, U, {
    nuit = false,
    orientation = false,
    u = U,
    aide = aide
  })
  return n
end
push(helpers.runTest("rithmomachie : aide false -> aucune destination dessinée", function()
  position_temoin()
  helpers.assertTrue(#(Rith.S.dests or { }) > 0, "des destinations existent bien")
  local avec = cercles_par_dessin(true)
  local sans = cercles_par_dessin(false)
  helpers.assertTrue(avec > sans, "l'aide ajoute des disques (" .. tostring(sans) .. " -> " .. tostring(avec) .. ")")
  return helpers.assertEqual(avec - sans, #Rith.S.dests, "un disque par destination")
end))
push(helpers.runTest("rithmomachie : aide false -> la selection reste soulignee", function()
  position_temoin()
  local rects = 0
  local bb = BB.new(320, 320)
  bb.paintRect = function()
    rects = rects + 1
  end
  Rith.def.dessiner(bb, U, {
    nuit = false,
    orientation = false,
    u = U,
    aide = false
  })
  return helpers.assertTrue(rects > 4, "les 4 barres de surbrillance sont dessinées")
end))
push(helpers.runTest("rithmomachie : l'aide est aussi dessinee quand le plateau est retourne", function()
  position_temoin()
  local orien = Rith.def.orientation({
    machine = true,
    joueur = 1
  })
  helpers.assertTrue(orien, "plateau retourne quand l'humain joue les Blancs")
  local n = 0
  local bb = BB.new(320, 320)
  bb.paintCircle = function()
    n = n + 1
  end
  Rith.def.dessiner(bb, U, {
    nuit = false,
    orientation = orien,
    u = U,
    aide = true
  })
  return helpers.assertEqual(n, cercles_par_dessin(true, "meme nombre de disques, plateau retourne"))
end))
push(helpers.runTest("rithmomachie : conseil_destination intact apres un dessin sans aide", function()
  position_temoin()
  Rith.def.dessiner(BB.new(320, 320), U, {
    nuit = false,
    orientation = false,
    u = U,
    aide = false
  })
  local res = require("victoires_ui").conseil_destination(Rith.S.dests or { }, 2, 2)
  return helpers.assertFalse(res and not res.choix, "aucun coup conseille en (2,2)")
end))
local Othello = require("board_games_othello")
local Oth = require("bg_othello")
local position_othello
position_othello = function()
  Oth:commencer()
  return true
end
push(helpers.runTest("othello : joueur_au_trait = jeu.joueur", function()
  position_othello()
  helpers.assertEqual(Othello.def.joueur_au_trait(), Oth.joueur, "trait aux noirs")
  Oth.joueur = 1
  return helpers.assertEqual(Othello.def.joueur_au_trait(), 1, "trait aux blancs")
end))
push(helpers.runTest("othello : aide false -> aucun marqueur de coup possible", function()
  position_othello()
  local n = dessiner_en_compte(Othello.def, false)
  return helpers.assertEqual(n, 0, "aucun point de coup possible")
end))
push(helpers.runTest("othello : aide true -> un point sur chaque coup legal", function()
  position_othello()
  local n = dessiner_en_compte(Othello.def, true)
  local attendus = 0
  for y = 1, 8 do
    for x = 1, 8 do
      if Oth.plateau[y][x] == 0 and Oth:verifier_coup(x, y) then
        attendus = attendus + 1
      end
    end
  end
  helpers.assertEqual(attendus, 4, "quatre coups legaux au depart (témoin du calcul)")
  return helpers.assertEqual(n, attendus, "un marqueur par coup legal")
end))
package.loaded["bg_uci"] = {
  localiser_binaire = function()
    return nil, {
      emplacements = function()
        return { }
      end
    }
  end
}
package.loaded["adversaire_uci"] = {
  nouveau = function()
    return {
      demarrer = function()
        return nil
      end
    }
  end
}
package.loaded["ui/rendertext"] = {
  renderUtf8Text = (function() end),
  getGlyph = function()
    return nil
  end
}
local ChessModule = require("board_games_chess")
local Echecs = require("bg_echecs")
local LIGNES = {
  "♚        ",
  "        ",
  "        ",
  "        ",
  "        ",
  "        ",
  "        ",
  "♘♔        "
}
local plateau_test
plateau_test = function()
  Echecs.historique = {
    { }
  }
  Echecs:creer_plateau(LIGNES)
  Echecs.joueur = 1
  Echecs.piece = nil
  Echecs.depart = nil
  Echecs.prise_en_passant = nil
  Echecs.sans_verification = false
  Echecs.clics_piece = 0
  Echecs:choisir({
    1,
    1
  })
  return true
end
push(helpers.runTest("echecs : joueur_au_trait = jeu.joueur", function()
  plateau_test()
  helpers.assertEqual(ChessModule.def.joueur_au_trait(), 1, "trait aux blancs")
  Echecs.joueur = 2
  helpers.assertEqual(ChessModule.def.joueur_au_trait(), 2, "trait aux noirs")
  Echecs.joueur = 1
end))
push(helpers.runTest("echecs : aide false -> aucun marqueur", function()
  plateau_test()
  helpers.assertTrue(Echecs.piece, "une piece est selectionnee")
  local n = dessiner_en_compte(ChessModule.def, false)
  return helpers.assertEqual(n, 0, "aucun point d'arrivee")
end))
push(helpers.runTest("echecs : aide true -> un point par arrivee legale du cavalier", function()
  plateau_test()
  local n = dessiner_en_compte(ChessModule.def, true)
  local attendus = 0
  for y = 1, 8 do
    for x = 1, 8 do
      if Echecs:verifier_coup({
        x,
        y
      }, Echecs.piece, false, false, false) then
        attendus = attendus + 1
      end
    end
  end
  helpers.assertEqual(attendus, 2, "deux arrivees legales (témoin du moteur)")
  return helpers.assertEqual(n, attendus, "un marqueur par arrivee legale")
end))
push(helpers.runTest("echecs : aide true mais aucune piece selectionnee -> rien", function()
  plateau_test()
  Echecs.piece = nil
  local n = dessiner_en_compte(ChessModule.def, true)
  return helpers.assertEqual(n, 0, "rien sans piece selectionnee")
end))
push(helpers.runTest("echecs : le dessin ne modifie pas l'etat", function()
  plateau_test()
  local avant = Echecs:afficher()
  dessiner_en_compte(ChessModule.def, true)
  helpers.assertEqual(Echecs:afficher(), avant, "plateau inchange")
  helpers.assertEqual(Echecs.joueur, 1, "trait inchange")
  return helpers.assertTrue(Echecs.piece, "piece toujours selectionnee")
end))
local intercepter_getFace
intercepter_getFace = function()
  local tailles = { }
  local orig = package.loaded["ui/font"].getFace
  package.loaded["ui/font"].getFace = function(self, name, size)
    tailles[#tailles + 1] = size
    return { }
  end
  return function()
    package.loaded["ui/font"].getFace = orig
    return tailles
  end
end
push(helpers.runTest("echecs : police piece echelle 1.5 (u=90) -> 54", function()
  local Device = require("device")
  local Screen = Device.screen
  local scale_orig = Screen.scaleBySize
  Screen.scaleBySize = function(_, dp)
    return dp * 1.5
  end
  local restaurer_font = intercepter_getFace()
  plateau_test()
  ChessModule.def.dessiner(BB.new(720, 720), 90, {
    nuit = false,
    orientation = false,
    u = 90,
    aide = false
  })
  local tailles = restaurer_font()
  Screen.scaleBySize = scale_orig
  return helpers.assertEqual(tailles[1], 54, "piece : " .. tostring(tailles[1]) .. " attendu 54")
end))
push(helpers.runTest("echecs : police coordonnees echelle 1.5 (u=90) -> 8", function()
  local Device = require("device")
  local Screen = Device.screen
  local scale_orig = Screen.scaleBySize
  Screen.scaleBySize = function(_, dp)
    return dp * 1.5
  end
  local restaurer_font = intercepter_getFace()
  plateau_test()
  ChessModule.def.dessiner(BB.new(720, 720), 90, {
    nuit = false,
    orientation = false,
    u = 90,
    aide = false
  })
  local tailles = restaurer_font()
  Screen.scaleBySize = scale_orig
  return helpers.assertEqual(tailles[2], 8, "coordonnees : " .. tostring(tailles[2]) .. " attendu 8")
end))
push(helpers.runTest("echecs : police echelle 1 (u=90) -> inchangée", function()
  local Device = require("device")
  local Screen = Device.screen
  local scale_orig = Screen.scaleBySize
  Screen.scaleBySize = function(_, dp)
    return dp
  end
  local restaurer_font = intercepter_getFace()
  plateau_test()
  ChessModule.def.dessiner(BB.new(720, 720), 90, {
    nuit = false,
    orientation = false,
    u = 90,
    aide = false
  })
  local tailles = restaurer_font()
  Screen.scaleBySize = scale_orig
  helpers.assertEqual(tailles[1], 81, "piece : " .. tostring(tailles[1]) .. " attendu 81")
  return helpers.assertEqual(tailles[2], 12, "coordonnees : " .. tostring(tailles[2]) .. " attendu 12")
end))
push(helpers.runTest("rithmomachie : police valeurs echelle 1.5 (u=90) -> 17", function()
  local Device = require("device")
  local Screen = Device.screen
  local scale_orig = Screen.scaleBySize
  Screen.scaleBySize = function(_, dp)
    return dp * 1.5
  end
  local restaurer_font = intercepter_getFace()
  Rith.S.font = nil
  position_temoin()
  Rith.def.dessiner(BB.new(720, 1440), 90, {
    nuit = false,
    orientation = false,
    u = 90,
    aide = false
  })
  local tailles = restaurer_font()
  Screen.scaleBySize = scale_orig
  helpers.assertEqual(#tailles, 1, "un seul getFace")
  return helpers.assertEqual(tailles[1], 17, "valeurs : " .. tostring(tailles[1]) .. " attendu 17")
end))
push(helpers.runTest("rithmomachie : police valeurs echelle 1 (u=90) -> 25", function()
  local Device = require("device")
  local Screen = Device.screen
  local scale_orig = Screen.scaleBySize
  Screen.scaleBySize = function(_, dp)
    return dp
  end
  local restaurer_font = intercepter_getFace()
  Rith.S.font = nil
  position_temoin()
  Rith.def.dessiner(BB.new(720, 1440), 90, {
    nuit = false,
    orientation = false,
    u = 90,
    aide = false
  })
  local tailles = restaurer_font()
  Screen.scaleBySize = scale_orig
  return helpers.assertEqual(tailles[1], 25, "valeurs : " .. tostring(tailles[1]) .. " attendu 25")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

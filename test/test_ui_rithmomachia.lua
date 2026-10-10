local helpers = require("test.helpers")
local V = require("victoires_ui")
local Moteur = require("ai_rithmomachia")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local B, N = Moteur.BLANC, Moteur.NOIR
push(helpers.runTest("interface pure : sélection -> destination -> capture", function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 6)
  ai.trait = B
  helpers.assertTrue(V.piece_du_trait(ai, 4, 4), "la pièce blanche est bien au trait")
  local dests = V.destinations(ai, 4, 4)
  local coup = V.conseil_destination(dests, 5, 5)
  helpers.assertTrue(coup and coup.type == "mouvement", "coup unique conseillé")
  helpers.assertEqual(#coup.victimes, 1, "une victime attendue")
  ai:jouer(coup)
  helpers.assertFalse(ai:piece(4, 6), "la victime a été retirée")
  return helpers.assertEqual(#ai.reserve[B], 1, "la victime entre en réserve")
end))
push(helpers.runTest("interface pure : réintroduction depuis la réserve", function()
  local ai = Moteur.vide()
  ai:donner_reserve(B, "rond", 5)
  ai.trait = B
  local map = V.retours_par_piece(ai)
  local entry, dests = nil, nil
  for e, lst in pairs(map) do
    entry, dests = e, lst
  end
  helpers.assertTrue(entry, "une pièce de réserve")
  local d = dests[1]
  ai:jouer(d.coup)
  local p = ai:piece(d.x, d.y)
  helpers.assertTrue(p and p.couleur == B, "pièce réintroduite à la couleur du joueur")
  return helpers.assertEqual(#ai.reserve[B], 0, "la réserve se vide")
end))
push(helpers.runTest("interface pure : destination ambiguë -> liste de choix", function()
  local ai = Moteur.vide()
  ai:placer_pyramide(B, 3, 3, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "rond",
      valeur = 52
    }
  })
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai.trait = B
  local dests = V.destinations(ai, 3, 3)
  local res = V.conseil_destination(dests, 4, 4)
  helpers.assertTrue(res and res.choix, "plusieurs coups -> choix")
  helpers.assertEqual(#res.choix, 2, "bloc et étage")
  ai:jouer(res.choix[1])
  return helpers.assertTrue(ai:piece(5, 5) or ai:piece(4, 4), "un des coups s'applique")
end))
push(helpers.runTest("interface pure : état sérialisé après coup", function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 12)
  ai:placer("rond", N, 3, 8, 14)
  ai.trait = B
  local dests = V.destinations(ai, 4, 4)
  ai:jouer(V.conseil_destination(dests, 3, 3))
  local b = Moteur.importer(ai:exporter())
  local txt = V.texte_etat(b, {
    victoires = ai.victoires
  })
  helpers.assertTrue(txt:find("Trait aux Noirs", 1, true), "trait noir après le coup")
  return helpers.assertTrue(txt:find("Réserve", 1, true), "réserve affichée")
end))
local stub_widget
stub_widget = function()
  local _scrap_0 = {
    new = function() end
  }
  return {
    extend = function()
      return { }
    end
  }
end
local stubs = {
  ["ffi/blitbuffer"] = {
    COLOR_BLACK = 0,
    COLOR_WHITE = 1,
    COLOR_GRAY_A = 2,
    COLOR_GRAY_E = 3,
    COLOR_GRAY_8 = 4,
    new = function()
      return {
        fill = function() end,
        paintRect = function() end,
        paintCircle = function() end,
        blitFrom = function() end,
        free = function() end,
        getWidth = function()
          return 1
        end,
        getHeight = function()
          return 1
        end
      }
    end
  },
  ["device"] = {
    screen = {
      getWidth = function()
        return 800
      end,
      getHeight = function()
        return 1200
      end
    },
    isTouchDevice = function()
      return true
    end
  },
  ["dispatcher"] = {
    registerAction = function() end
  },
  ["ui/font"] = {
    getFace = function()
      return { }
    end
  },
  ["ui/geometry"] = {
    new = function(o)
      return o or { }
    end
  },
  ["ui/gesturerange"] = {
    new = function(o)
      return o or { }
    end
  },
  ["ui/rendertext"] = {
    renderUtf8Text = function() end
  },
  ["ui/size"] = {
    padding = {
      fullscreen = 10
    }
  },
  ["ui/uimanager"] = {
    show = function() end,
    close = function() end,
    setDirty = function() end,
    scheduleIn = function() end,
    unschedule = function() end
  },
  ["ui/widget/imagewidget"] = stub_widget(),
  ["ui/widget/textwidget"] = stub_widget(),
  ["ui/widget/button"] = stub_widget(),
  ["ui/widget/buttondialog"] = stub_widget(),
  ["ui/widget/verticalgroup"] = stub_widget(),
  ["ui/widget/horizontalgroup"] = stub_widget(),
  ["ui/widget/overlapgroup"] = stub_widget(),
  ["ui/widget/container/inputcontainer"] = stub_widget(),
  ["ui/widget/container/framecontainer"] = stub_widget(),
  ["ui/widget/container/centercontainer"] = stub_widget(),
  ["ui/widget/container/rightcontainer"] = stub_widget(),
  ["ui/widget/container/widgetcontainer"] = stub_widget(),
  ["gettext"] = function(s)
    return s
  end
}
push(helpers.runTest("interface : require avec stubs KOReader résout Plateau", function()
  for mod, val in pairs(stubs) do
    package.loaded[mod] = val
  end
  local ok, mod = pcall(require, "board_games_rithmomachia")
  if not ok then
    error("require board_games_rithmomachia a échoué : " .. tostring(mod))
  end
  return helpers.assertTrue(type(mod) == "table" and mod.Plateau ~= nil, "Plateau exporté")
end))
push(helpers.runTest("rappel : appelé en fonction simple, l'argument est reçu", function()
  local plateau = {
    vue = false,
    dernier = nil
  }
  plateau.appliquer_config = function(self, cfg)
    plateau.vue = true
    plateau.dernier = cfg
  end
  local rappel
  rappel = function(cfg)
    return plateau:appliquer_config(cfg)
  end
  local cfg = {
    machine = true,
    joueur = 2
  }
  rappel(cfg)
  helpers.assertTrue(plateau.vue, "le rappel a été appelé")
  return helpers.assertEqual(plateau.dernier, cfg, "l'unique argument est transmis")
end))
push(helpers.runTest("interface : rappels en ->, méthode demander_victoires définie", function()
  local f = io.open("board_games_rithmomachia.moon", "r")
  helpers.assertTrue(f, "fichier d'interface présent dans le worktree")
  local src = f:read("*a")
  f:close()
  helpers.assertTrue(src:find("rappel: (cfg) ->", 1, true), "rappel en fermeture -> attendu")
  helpers.assertFalse(src:find("rappel: (cfg) =>", 1, true), "rappel: (cfg) => interdit")
  helpers.assertFalse(src:find("callback: =>", 1, true), "callback: => interdit dans les options")
  helpers.assertTrue(src:find("reflechir @jeu, (coup) ->", 1, true), "rappel machine -> attendu")
  helpers.assertFalse(src:find("reflechir @jeu, (coup) =>", 1, true), "rappel machine => interdit")
  return helpers.assertTrue(src:find("demander_victoires = =>", 1, true), "demander_victoires défini")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

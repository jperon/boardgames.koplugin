local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local moteur = {
  plateau = { },
  joueur = 1,
  _fini = false
}
moteur.coup_possible = function(self)
  return nil, self._fini
end
moteur.commencer = function()
  return true
end
moteur.sauver = function()
  return true
end
moteur.charger = function()
  return true
end
moteur.placer = function(self)
  return self.joueur
end
moteur.passer = function(self)
  return self.joueur
end
moteur.scores = function()
  return {
    2,
    2
  }
end
package.loaded["bg_othello"] = moteur
package.loaded["ai_othello"] = {
  depuis_plateau = function()
    return { }
  end
}
package.loaded["adversaire"] = {
  nouveau = function(o)
    return {
      reflechir = (function() end),
      fermer = (function() end)
    }
  end
}
local Othello = require("board_games_othello").Plateau
local B = require("bg_ouverture")
local Reglages = B.Reglages
local store = { }
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = function(chemin)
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
local SAV = "./tests/tmp/othello.sav"
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local construire_othello
construire_othello = function(config)
  local o = setmetatable({ }, {
    __index = Othello
  })
  o.config = config or {
    machine = false,
    joueur = 1,
    niveau = 5
  }
  o.partie_sav = SAV
  o.config_sav = SAV:gsub("%.sav$", "_config.sav")
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  return o
end
local ecrire_sav
ecrire_sav = function()
  local f = io.open(SAV, "w")
  f:write("2\n")
  f:write(". . . . . . . .\n. . . . . . . .\n. . . . . . . .\n. . . 1 2 . . .\n. . . 2 1 . . .\n. . . . . . . .\n. . . . . . . .\n. . . . . . . .\n")
  return f:close()
end
push(helpers.runTest("othello : sans sauvegarde -> nouvelle humaine, sans dialogue", function()
  os.remove(SAV)
  local n = #faux.UIManager.affichages
  moteur._fini = false
  Reglages.sauver("othello", {
    un_joueur = true
  })
  local o = construire_othello({
    machine = true,
    joueur = 2,
    niveau = 7
  })
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true, "plateau remis à zéro")
  helpers.assertEqual(o._recu.cfg.machine, false)
  helpers.assertEqual(o._recu.cfg.joueur, 1)
  helpers.assertEqual(o._recu.cfg.niveau, 5)
  helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ouvert")
  helpers.assertEqual(Reglages.charger("othello").un_joueur, false, "« Un joueur » décoché et persisté")
  return Reglages.sauver("othello", {
    un_joueur = false,
    couleur = "blancs"
  })
end))
push(helpers.runTest("othello : sauvegarde non finie -> reprendre la config, sans dialogue", function()
  ecrire_sav()
  local n = #faux.UIManager.affichages
  moteur._fini = false
  local o = construire_othello({
    machine = true,
    joueur = 2,
    niveau = 7
  })
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, false, "plateau conservé")
  helpers.assertTrue(o._recu.cfg == o.config, "config de la sauvegarde reprise")
  helpers.assertEqual(o._recu.cfg.machine, true)
  helpers.assertEqual(o._recu.cfg.joueur, 2)
  helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ouvert")
  helpers.assertEqual(Reglages.charger("othello").un_joueur, true, "réglages resynchronisés sur la partie")
  return Reglages.sauver("othello", {
    un_joueur = false,
    couleur = "blancs"
  })
end))
push(helpers.runTest("othello : sauvegarde finie -> nouvelle humaine", function()
  ecrire_sav()
  moteur._fini = true
  Reglages.sauver("othello", {
    un_joueur = true
  })
  local o = construire_othello({
    machine = true,
    joueur = 2,
    niveau = 7
  })
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true)
  helpers.assertEqual(o._recu.cfg.machine, false)
  helpers.assertEqual(o._recu.cfg.joueur, 1)
  helpers.assertEqual(Reglages.charger("othello").un_joueur, false, "« Un joueur » décoché (partie finie)")
  Reglages.sauver("othello", {
    un_joueur = false,
    couleur = "blancs"
  })
  return os.remove(SAV)
end))
push(helpers.runTest("othello : coups_joues compte les pions au-delà des 4 initiaux", function()
  local o = setmetatable({ }, {
    __index = Othello
  })
  o.coups_joues = Othello.coups_joues
  moteur.plateau = {
    {
      0,
      1,
      0
    },
    {
      1,
      1,
      1
    },
    {
      0,
      0,
      2
    },
    {
      0,
      0,
      0
    }
  }
  helpers.assertEqual(o:coups_joues(), 1)
  moteur.plateau = { }
  return helpers.assertEqual(o:coups_joues(), 0)
end))
push(helpers.runTest("othello : bouton, partie en cours avec un coup -> ConfirmBox puis lancement direct", function()
  moteur._fini = false
  local o = construire_othello()
  o.coups_joues = function(self)
    return 3
  end
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  o.demarrer_partie = function(self, cfg)
    self._cfg = cfg
  end
  o:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d.modal, "ConfirmBox modale")
  helpers.assertEqual(d.text, "Abandonner la partie en cours ?")
  helpers.assertEqual(o._cfg, nil, "rien ne démarre avant confirmation")
  d.ok_callback()
  return helpers.assertTrue(o._cfg, "la partie démarre après confirmation")
end))
push(helpers.runTest("othello : bouton, aucun coup -> lancement direct", function()
  moteur._fini = false
  local o = construire_othello()
  o.coups_joues = function(self)
    return 0
  end
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  faux.UIManager.affichages = { }
  o.demarrer_partie = function(self, cfg)
    self._cfg = cfg
  end
  o:ouvrir_nouvelle_partie()
  helpers.assertTrue(o._cfg, "la partie démarre sans confirmation")
  return helpers.assertEqual(#faux.UIManager.affichages, 0, "aucune fenêtre")
end))
push(helpers.runTest("othello : config_nouvelle_partie = réglages (machine, couleur, niveau)", function()
  store = { }
  Reglages.data_dir = "./tests/tmp"
  local o = construire_othello()
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  Reglages.sauver("othello", {
    un_joueur = true,
    couleur = "noirs",
    niveau = 3
  })
  local cfg = o:config_nouvelle_partie()
  helpers.assertEqual(cfg.machine, true, "contre la machine")
  helpers.assertEqual(cfg.joueur, 2, "humain = noirs")
  helpers.assertEqual(cfg.niveau, 3, "niveau mémorisé")
  Reglages.sauver("othello", {
    un_joueur = false,
    couleur = "blancs"
  })
  cfg = o:config_nouvelle_partie()
  helpers.assertEqual(cfg.machine, false, "deux joueurs")
  helpers.assertEqual(cfg.joueur, 1, "humain = blancs")
  local vrai_random = math.random
  math.random = function()
    return 2
  end
  Reglages.sauver("othello", {
    couleur = "hasard"
  })
  helpers.assertEqual(o:config_nouvelle_partie().joueur, 2, "hasard -> tirage")
  math.random = vrai_random
end))
package.loaded["ai_checkers"] = {
  depuis_jeu = function()
    return { }
  end
}
local Ck = require("board_games_checkers")
local Dames = Ck.PlateauDames
local Checkers8 = Ck.PlateauCheckers
local DV = "./tests/tmp/dames.sav"
local exporter = Dames.def.exporter()
local construire_checkers
construire_checkers = function(Plateau, config)
  local c = setmetatable({ }, {
    __index = Plateau
  })
  c.def = Plateau.def
  c.config = config or {
    machine = false,
    joueur = 1,
    niveau = 5
  }
  c.partie_sav = "./tests/tmp/" .. tostring(c.def.nom) .. ".sav"
  c.config_sav = "./tests/tmp/" .. tostring(c.def.nom) .. "_config.sav"
  c.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  return c
end
push(helpers.runTest("dames : pas de sauvegarde -> nouvelle humaine, sans dialogue", function()
  os.remove(DV)
  Dames.def.nouvelle_partie_humaine()
  local n = #faux.UIManager.affichages
  local c = construire_checkers(Dames, {
    machine = true,
    joueur = 2,
    niveau = 7
  })
  c:demarrer_ouverture()
  helpers.assertEqual(c._recu.reset, true, "partie remise à neuf")
  helpers.assertEqual(c._recu.cfg.machine, false)
  helpers.assertEqual(c._recu.cfg.joueur, 1)
  helpers.assertEqual(c._recu.cfg.niveau, 5)
  return helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ouvert")
end))
push(helpers.runTest("dames : sauvegarde non finie -> reprise (reset=false), sans dialogue", function()
  local f = io.open(DV, "w")
  f:write(exporter)
  f:close()
  local n = #faux.UIManager.affichages
  local c = construire_checkers(Dames, {
    machine = true,
    joueur = 2,
    niveau = 7
  })
  c:demarrer_ouverture()
  helpers.assertEqual(c._recu.reset, false, "partie conservée")
  helpers.assertTrue(c._recu.cfg == c.config, "config reprise")
  helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ouvert")
  return os.remove(DV)
end))
push(helpers.runTest("checkers (8×8) : sauvegarde non finie -> reprise aussi", function()
  local f = io.open("./tests/tmp/checkers.sav", "w")
  f:write(exporter)
  f:close()
  local c = construire_checkers(Checkers8, {
    machine = false,
    joueur = 1,
    niveau = 5
  })
  c:demarrer_ouverture()
  helpers.assertEqual(c._recu.reset, false, "partie conservée")
  return os.remove("./tests/tmp/checkers.sav")
end))
push(helpers.runTest("dames : nouvelle_partie_humaine + est_finie faux sur une partie neuve", function()
  Dames.def.nouvelle_partie_humaine()
  return helpers.assertFalse(Dames.def.est_finie(), "partie neuve non finie")
end))
push(helpers.runTest("dames : coups_joues 0 au départ, 1 après un coup", function()
  Dames.def.nouvelle_partie_humaine()
  helpers.assertEqual(Dames.def.coups_joues(), 0)
  helpers.assertFalse(Dames.def.tap(2, 7), "sélection : pas de coup")
  helpers.assertTrue(Dames.def.tap(1, 6), "déplacement : coup joué")
  return helpers.assertEqual(Dames.def.coups_joues(), 1)
end))
push(helpers.runTest("checkers (8×8) : coups_joues 0 au départ, 1 après un coup", function()
  Checkers8.def.nouvelle_partie_humaine()
  helpers.assertEqual(Checkers8.def.coups_joues(), 0)
  helpers.assertFalse(Checkers8.def.tap(1, 6), "sélection")
  helpers.assertTrue(Checkers8.def.tap(2, 5), "déplacement")
  return helpers.assertEqual(Checkers8.def.coups_joues(), 1)
end))
push(helpers.runTest("dames : export puis import préserve l'état (aller-retour)", function()
  Dames.def.nouvelle_partie_humaine()
  Dames.def.tap(2, 7)
  Dames.def.tap(1, 6)
  local coups = Dames.def.coups_joues()
  helpers.assertEqual(coups, 1)
  local etat = Dames.def.exporter()
  Dames.def.importer(etat)
  return helpers.assertEqual(Dames.def.coups_joues(), coups, "état préservé par import")
end))
push(helpers.runTest("dames : migration de l'ancien checkers_game.sav (taille 10)", function()
  os.remove("./tests/tmp/dames.sav")
  os.remove("./tests/tmp/checkers_game.sav")
  Dames.def.nouvelle_partie_humaine()
  local f = io.open("./tests/tmp/checkers_game.sav", "w")
  f:write("10\n")
  for y = 1, 10 do
    f:write(("0"):rep(10 .. "\n"))
  end
  f:write("1\n\n0\n1\n")
  f:close()
  Dames.def.charger_sauvegarde()
  helpers.assertFalse(Dames.def.est_finie(), "partie migrée non terminée")
  local dames_f = io.open("./tests/tmp/dames.sav", "r")
  helpers.assertTrue(dames_f, "dames.sav créé par la migration")
  if dames_f then
    local premiere = dames_f:read()
    dames_f:close()
    helpers.assertEqual(tonumber(premiere), 10, "étiquette de taille conservée")
  end
  os.remove("./tests/tmp/checkers_game.sav")
  return os.remove("./tests/tmp/dames.sav")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

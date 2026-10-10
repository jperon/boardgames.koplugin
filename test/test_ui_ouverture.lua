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
package.loaded["othello"] = moteur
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
  local n = #faux.DialoguePartieCaptures.tous
  moteur._fini = false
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
  return helpers.assertEqual(#faux.DialoguePartieCaptures.tous, n, "aucun dialogue ouvert")
end))
push(helpers.runTest("othello : sauvegarde non finie -> reprendre la config, sans dialogue", function()
  ecrire_sav()
  local n = #faux.DialoguePartieCaptures.tous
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
  return helpers.assertEqual(#faux.DialoguePartieCaptures.tous, n, "aucun dialogue ouvert")
end))
push(helpers.runTest("othello : sauvegarde finie -> nouvelle humaine", function()
  ecrire_sav()
  moteur._fini = true
  local o = construire_othello({
    machine = true,
    joueur = 2,
    niveau = 7
  })
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true)
  helpers.assertEqual(o._recu.cfg.machine, false)
  helpers.assertEqual(o._recu.cfg.joueur, 1)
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
push(helpers.runTest("othello : bouton, partie en cours avec un coup -> ConfirmBox modale puis dialogue", function()
  moteur._fini = false
  local o = construire_othello()
  o.coups_joues = function(self)
    return 3
  end
  o.ouvrir_dialogue = function(self)
    self._dlg = true
  end
  o:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d.modal, "ConfirmBox modale")
  helpers.assertFalse(o._dlg, "le dialogue n'est pas ouvert avant confirmation")
  d.ok_callback()
  return helpers.assertTrue(o._dlg, "le dialogue s'ouvre après confirmation")
end))
push(helpers.runTest("othello : bouton, aucun coup -> dialogue direct", function()
  moteur._fini = false
  local o = construire_othello()
  o.coups_joues = function(self)
    return 0
  end
  o.ouvrir_dialogue = function(self)
    self._dlg = true
  end
  o:ouvrir_nouvelle_partie()
  return helpers.assertTrue(o._dlg, "le dialogue s'ouvre sans confirmation")
end))
push(helpers.runTest("othello : ouvrir_dialogue défauts mémorisés + rappel ->", function()
  store = { }
  Reglages.data_dir = "./tests/tmp"
  Reglages.sauver("othello", {
    niveau = 8,
    joueur = 2
  })
  local n = #faux.DialoguePartieCaptures.tous
  local o = construire_othello()
  o.demarrer_partie = function(self, cfg)
    self._cfg = cfg
  end
  o:ouvrir_dialogue()
  local opts = faux.DialoguePartieCaptures.dernier
  helpers.assertEqual(#faux.DialoguePartieCaptures.tous, n + 1, "dialogue ouvert")
  helpers.assertEqual(opts.niveau, 8, "niveau mémorisé proposé")
  helpers.assertTrue(opts.rappel, "rappel fourni")
  opts.rappel({
    machine = true,
    joueur = 2,
    niveau = 8
  })
  return helpers.assertEqual(o._cfg.niveau, 8, "rappel -> transmis")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

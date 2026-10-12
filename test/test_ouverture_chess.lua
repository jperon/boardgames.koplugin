local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local sub, len
do
  local _obj_0 = require(".bg_utf8")
  sub, len = _obj_0.sub, _obj_0.len
end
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
local Reglages = (require("bg_ouverture")).Reglages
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
    return error("controleur non attendu")
  end
}
local ChessModule = require("board_games_chess")
local Plateau = ChessModule.Plateau
local def = ChessModule.def
local jeu = require("bg_echecs")
local Historique = require("bg_historique").Historique
local SAV = "./tests/tmp/chess.sav"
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
local construire
construire = function(cfg)
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.config = cfg or {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  o.historique = Historique.nouveau()
  o.partie_sav = SAV
  o.config_sav = "./tests/tmp/chess_machine.sav"
  o.machine_reflechit = false
  o.appliquer_config = function(self, c, reset)
    self._recu = {
      cfg = c,
      reset = reset
    }
  end
  return o
end
push(helpers.runTest("ouverture : sans sauvegarde -> nouvelle_humaine, pas de dialogue", function()
  os.remove(SAV)
  jeu:commencer()
  local n = #faux.UIManager.affichages
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 7
  })
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true, "plateau remis a zero")
  helpers.assertEqual(o._recu.cfg.machine, false, "contre humain")
  helpers.assertEqual(o._recu.cfg.joueur, 1, "blancs")
  return helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ouvert")
end))
push(helpers.runTest("ouverture : sauvegarde non finie -> reprendre la config, sans dialogue", function()
  jeu:commencer()
  jeu:sauver()
  local n = #faux.UIManager.affichages
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 7
  })
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, false, "plateau conserve")
  helpers.assertTrue(o._recu.cfg == o.config, "config de la sauvegarde reprise")
  helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ouvert")
  return os.remove(SAV)
end))
push(helpers.runTest("ouverture : sauvegarde terminee -> nouvelle_humaine", function()
  jeu:commencer()
  jeu:sauver()
  local original = def.est_finie
  def.est_finie = function()
    return true
  end
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 7
  })
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true, "nouvelle partie")
  helpers.assertEqual(o._recu.cfg.machine, false)
  def.est_finie = original
  return os.remove(SAV)
end))
push(helpers.runTest("est_finie : position initiale -> faux", function()
  jeu:commencer()
  return helpers.assertFalse(def.est_finie(), "des coups legaux existent")
end))
push(helpers.runTest("est_finie : aucun coup legal -> vrai (mat/pat)", function()
  jeu.plateau = {
    {
      {
        couleur = 1
      }
    }
  }
  jeu.joueur = 1
  local original = jeu.verifier_coup
  jeu.verifier_coup = function()
    return false
  end
  helpers.assertTrue(def.est_finie(), "aucun coup legal = finie")
  jeu.verifier_coup = function()
    return true
  end
  helpers.assertFalse(def.est_finie(), "un coup legal reste = non finie")
  jeu.verifier_coup = original
end))
push(helpers.runTest("coups_joues : 0 au depart, 1 apres un coup", function()
  jeu:commencer()
  helpers.assertEqual(def.coups_joues(), 0)
  jeu:toucher({
    5,
    7
  })
  jeu:toucher({
    5,
    5
  })
  return helpers.assertEqual(def.coups_joues(), 1)
end))
push(helpers.runTest("bouton nouvelle partie : partie en cours -> confirmation puis lancement direct", function()
  jeu:commencer()
  local o = construire()
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  o.coups_joues = function(self)
    return 3
  end
  local departs = { }
  o.demarrer_partie = function(self, cfg)
    departs[#departs + 1] = cfg
  end
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d and d.modal, "ConfirmBox modale")
  helpers.assertEqual(d.text, "Abandonner la partie en cours ?")
  helpers.assertEqual(#departs, 0, "rien ne demarre avant confirmation")
  d.ok_callback()
  return helpers.assertEqual(#departs, 1, "partie lancee apres confirmation")
end))
push(helpers.runTest("bouton nouvelle partie : aucun coup -> lancement direct", function()
  jeu:commencer()
  local o = construire()
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  o.coups_joues = function(self)
    return 0
  end
  local departs = { }
  o.demarrer_partie = function(self, cfg)
    departs[#departs + 1] = cfg
  end
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  helpers.assertEqual(#departs, 1, "partie lancee sans confirmation")
  return helpers.assertEqual(#faux.UIManager.affichages, 0, "aucune fenetre")
end))
push(helpers.runTest("nouvelle partie : sans binaire -> seulement deux joueurs", function()
  jeu:commencer()
  local o = construire()
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  Reglages.sauver("echecs", {
    un_joueur = true,
    couleur = "blancs",
    niveau = 5
  })
  local cfg = o:config_nouvelle_partie()
  helpers.assertEqual(cfg.machine, false, "moteur absent : pas de partie machine")
  return Reglages.sauver("echecs", {
    un_joueur = false
  })
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local Captures = faux.DialoguePartieCaptures
local LogCalls = { }
package.loaded["logger"] = {
  dbg = function(...)
    LogCalls[#LogCalls + 1] = {
      ...
    }
  end
}
local ConfirmerCaptures = { }
package.loaded["ui/widget/confirmbox"] = {
  new = function(self, conf)
    ConfirmerCaptures[#ConfirmerCaptures + 1] = conf
    return conf
  end
}
local Reglages = (require("bg_ouverture")).Reglages
Reglages.data_dir = "/tmp/bg_test_chess"
Reglages.new_settings = function(chemin)
  local data = { }
  return {
    readSetting = function(_, cle)
      return data[cle]
    end,
    saveSetting = function(_, cle, v)
      data[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
local faux_jeu = {
  joueur = 1,
  historique = { },
  plateau = {
    { }
  },
  sans_verification = false,
  verifier_coup = function()
    return true
  end
}
package.loaded["bg_echecs"] = faux_jeu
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
    return { }
  end
}
local ChessModule = require("board_games_chess")
local JeuModule = ChessModule.Plateau
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local construire
construire = function()
  local ch = setmetatable({ }, {
    __index = JeuModule
  })
  ch.message = {
    setText = (function() end),
    dimen = { }
  }
  ch[1] = {
    {
      dimen = {
        x = 0,
        y = 0,
        w = 1,
        h = 1
      }
    }
  }
  ch.plateau = {
    dimen = {
      x = 0,
      y = 0,
      w = 1,
      h = 1
    }
  }
  ch.coord_w = 0
  ch.coord_h = 0
  ch.appliquer_config = function(self, cfg)
    self._recu_config = cfg
  end
  ch.dessinerPieces = function() end
  ch.fermer_adversaire = function() end
  ch.sauver_config = function() end
  ch.jouer_machine = function() end
  ch.init_chrono = function(reset) end
  ch.ouvrir_dialogue = function(self)
    self._dialogue_ouvert = true
  end
  ch.nouvelle_partie = function(self)
    self._nouvelle = true
  end
  return ch
end
push(helpers.runTest("ouverture : pas de sauvegarde -> nouvelle_humaine, pas de dialogue", function()
  LogCalls = { }
  Captures.tous = { }
  faux_jeu.historique = { }
  local ch = construire()
  ch:initialiser_partie()
  local cfg = ch._recu_config
  helpers.assertFalse(cfg == nil, "une config est appliquée")
  helpers.assertEqual(cfg.machine, false, "contre humain")
  helpers.assertEqual(cfg.joueur, 1, "blancs/premier")
  helpers.assertTrue(cfg.niveau > 0, "niveau défini")
  helpers.assertFalse(ch.dialogue_a_ouvrir, "aucun dialogue retenu pour l'ouverture")
  return helpers.assertEqual(#Captures.tous, 0, "dialogue jamais ouvert")
end))
push(helpers.runTest("ouverture : partie en cours non finie -> reprendre, pas de dialogue", function()
  LogCalls = { }
  Captures.tous = { }
  faux_jeu.historique = {
    {
      "e2e4"
    }
  }
  local ch = construire()
  ch.lire_config = function()
    return {
      machine = false,
      joueur = 2,
      niveau = 6
    }
  end
  ch.est_finie = function()
    return false
  end
  ch:initialiser_partie()
  local cfg = ch._recu_config
  helpers.assertEqual(cfg.machine, false, "adversaire repris")
  helpers.assertEqual(cfg.joueur, 2, "couleur humaine reprise")
  helpers.assertEqual(cfg.niveau, 6, "niveau repris")
  return helpers.assertEqual(#Captures.tous, 0, "dialogue jamais ouvert")
end))
push(helpers.runTest("ouverture : partie en cours mais terminée (mat/pat) -> nouvelle_humaine", function()
  LogCalls = { }
  faux_jeu.historique = {
    {
      "e2e4"
    },
    {
      "a7a5"
    }
  }
  local ch = construire()
  ch.lire_config = function()
    return {
      machine = true,
      joueur = 2,
      niveau = 9
    }
  end
  ch.est_finie = function()
    return true
  end
  ch:initialiser_partie()
  local cfg = ch._recu_config
  helpers.assertEqual(cfg.machine, false, "nouvelle partie humaine")
  helpers.assertEqual(cfg.joueur, 1, "premier joueur")
  return helpers.assertEqual(#Captures.tous, 0, "dialogue jamais ouvert")
end))
push(helpers.runTest("ouverture : pas de config mémorisée mais partie en cours -> on reprend avec défauts", function()
  LogCalls = { }
  faux_jeu.historique = {
    {
      "e2e4"
    }
  }
  local ch = construire()
  ch.lire_config = function()
    return nil
  end
  ch.est_finie = function()
    return false
  end
  ch:initialiser_partie()
  local cfg = ch._recu_config
  helpers.assertFalse(cfg == nil, "on reprend quand même avec une config par défaut")
  return helpers.assertEqual(cfg.machine, false, "humain par défaut")
end))
push(helpers.runTest("ouverture : émet la trace `echecs : ouverture <mode>`", function()
  LogCalls = { }
  faux_jeu.historique = { }
  local ch = construire()
  ch:initialiser_partie()
  helpers.assertTrue(#LogCalls > 0, "au moins un appel dbg")
  local dernier = LogCalls[#LogCalls]
  helpers.assertEqual(dernier[1], "echecs : ouverture", "préfixe du message")
  return helpers.assertEqual(dernier[2], "nouvelle_humaine", "mode dans le second argument")
end))
push(helpers.runTest("ouverture (reprendre) : émet la trace avec mode reprendre", function()
  LogCalls = { }
  faux_jeu.historique = {
    {
      "e2e4"
    }
  }
  local ch = construire()
  ch.lire_config = function()
    return {
      machine = false,
      joueur = 1,
      niveau = 5
    }
  end
  ch.est_finie = function()
    return false
  end
  ch:initialiser_partie()
  local dernier = LogCalls[#LogCalls]
  return helpers.assertEqual(dernier[2], "reprendre", "mode reprendre")
end))
push(helpers.runTest("est_finie : aucun coup légal -> vrai (mat/pat)", function()
  faux_jeu.joueur = 1
  faux_jeu.plateau = {
    {
      {
        couleur = 1
      }
    }
  }
  faux_jeu.verifier_coup = function()
    return false
  end
  local ch = construire()
  return helpers.assertTrue(ch:est_finie(), "aucun coup légal = finie")
end))
push(helpers.runTest("est_finie : un coup légal existe -> faux", function()
  faux_jeu.joueur = 1
  faux_jeu.plateau = {
    {
      {
        couleur = 1
      }
    }
  }
  faux_jeu.verifier_coup = function()
    return true
  end
  local ch = construire()
  return helpers.assertFalse(ch:est_finie(), "un coup légal reste = non finie")
end))
push(helpers.runTest("bouton nouvelle partie : partie vide -> ouvre le dialogue sans confirmation", function()
  ConfirmerCaptures = { }
  faux_jeu.historique = { }
  local ch = construire()
  ch.est_finie = function()
    return false
  end
  ch._nouvelle = false
  ch:nouvelle_partie_bouton()
  helpers.assertEqual(#ConfirmerCaptures, 0, "aucune confirmation demandée")
  return helpers.assertTrue(ch._nouvelle, "nouvelle_partie lancée")
end))
push(helpers.runTest("bouton nouvelle partie : partie en cours -> confirmation modale", function()
  ConfirmerCaptures = { }
  faux_jeu.historique = {
    {
      "e2e4"
    }
  }
  local ch = construire()
  ch.est_finie = function()
    return false
  end
  ch._nouvelle = false
  ch:nouvelle_partie_bouton()
  helpers.assertEqual(#ConfirmerCaptures, 1, "une confirmation demandée")
  local c = ConfirmerCaptures[1]
  helpers.assertEqual(c.text, "Abandonner la partie en cours ?", "texte")
  helpers.assertTrue(c.modal, "la confirmation est modale")
  c.ok_callback()
  return helpers.assertTrue(ch._nouvelle, "confirmer lance nouvelle_partie")
end))
push(helpers.runTest("bouton nouvelle partie : partie terminée -> pas de confirmation", function()
  ConfirmerCaptures = { }
  faux_jeu.historique = {
    {
      "e2e4"
    },
    {
      "a7a5"
    }
  }
  local ch = construire()
  ch.est_finie = function()
    return true
  end
  ch._nouvelle = false
  ch:nouvelle_partie_bouton()
  helpers.assertEqual(#ConfirmerCaptures, 0, "aucune confirmation (partie finie)")
  return helpers.assertTrue(ch._nouvelle, "nouvelle_partie lancée")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local B = require("bg_ouverture")
local Reglages = B.Reglages
package.loaded["ui/widget/container/topcontainer"] = faux.widget()
local Plateau = require("board_games_latrunculorum").Plateau
local Logique = require("board_games_latrunculorum").Logique
Reglages.data_dir = "/tmp/bg_test_reglages_latr"
local faux_store = { }
local faux_store_open
faux_store_open = function(chemin)
  return {
    readSetting = function(_, cle)
      return faux_store[cle]
    end,
    saveSetting = function(_, cle, v)
      faux_store[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
Reglages.new_settings = faux_store_open
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local nouveau_plateau
nouveau_plateau = function()
  return setmetatable({ }, {
    __index = Plateau
  })
end
local jeu_non_fini = {
  pile = {
    1,
    2
  },
  vainqueur = function()
    return nil
  end
}
local jeu_fini = {
  pile = {
    1,
    2,
    3
  },
  vainqueur = function()
    return "nul"
  end
}
local recueilli
recueilli = function(p)
  local out = {
    configs = { }
  }
  p.appliquer_config = function(self, cfg)
    out.configs[#out.configs + 1] = cfg
  end
  p.dessinerPieces = function() end
  p.sauver_config = function() end
  return out
end
push(helpers.runTest("ouverture latrunculorum : sauvegarde non finie -> reprendre", function()
  local p = nouveau_plateau()
  local obs = recueilli(p)
  p.lire_sauvegarde = function()
    return jeu_non_fini
  end
  p.lire_config = function()
    return {
      machine = true,
      joueur = 2,
      niveau = 9
    }
  end
  p:ouvrir()
  helpers.assertEqual(#obs.configs, 1, "config appliquée une fois")
  local cfg = obs.configs[1]
  helpers.assertEqual(cfg.machine, true, "adversaire machine repris")
  helpers.assertEqual(cfg.joueur, 2, "couleur noire reprise")
  helpers.assertEqual(cfg.niveau, 9, "niveau 9 repris")
  return helpers.assertEqual(p.etat.jeu, jeu_non_fini, "jeu sauvegardé repris tel quel")
end))
push(helpers.runTest("ouverture latrunculorum : aucune sauvegarde -> nouvelle humaine", function()
  local p = nouveau_plateau()
  local obs = recueilli(p)
  p.lire_sauvegarde = function()
    return nil
  end
  p.lire_config = function()
    return { }
  end
  p:ouvrir()
  local cfg = obs.configs[1]
  helpers.assertEqual(cfg.machine, false, "humain contre humain")
  helpers.assertEqual(cfg.joueur, 1, "joueur premier")
  return helpers.assertEqual(p.etat.jeu.phase, 1, "nouveau jeu en phase de pose")
end))
push(helpers.runTest("ouverture latrunculorum : partie terminée -> nouvelle humaine", function()
  local p = nouveau_plateau()
  local obs = recueilli(p)
  p.lire_sauvegarde = function()
    return jeu_fini
  end
  p.lire_config = function()
    return {
      machine = true,
      joueur = 1,
      niveau = 7
    }
  end
  p:ouvrir()
  local cfg = obs.configs[1]
  helpers.assertEqual(cfg.machine, false, "partie terminée : pas de reprise machine")
  return helpers.assertFalse(p.etat.jeu == jeu_fini, "la partie finie n'est pas relancée")
end))
push(helpers.runTest("ouverture latrunculorum : niveau par défaut des réglages pour nouvelle", function()
  faux_store.niveau = 7
  local p = nouveau_plateau()
  local obs = recueilli(p)
  p.lire_sauvegarde = function()
    return nil
  end
  p.lire_config = function()
    return { }
  end
  p:ouvrir()
  helpers.assertEqual(obs.configs[1].niveau, 7, "niveau mémorisé (7) servi par défaut")
  faux_store.niveau = nil
end))
push(helpers.runTest("Nouvelle partie… : confirmation modale si coup(s) joué(s) non fini", function()
  local p = nouveau_plateau()
  p.etat = {
    jeu = {
      pile = {
        1
      },
      vainqueur = function()
        return nil
      end
    }
  }
  local pending = nil
  p.lancer_dialogue = function()
    pending = true
  end
  faux.UIManager.affichages = { }
  p:nouvelle_partie()
  local d = faux.UIManager.affichages[1]
  helpers.assertTrue(pending == nil, "le dialogue n'est pas encore ouvert (confirmation d'abord)")
  helpers.assertTrue(d.modal, "ConfirmBox modale")
  helpers.assertTrue(d.ok_callback ~= nil, "un rappel « Abandonner » est posé")
  return helpers.assertTrue(d.cancel_callback ~= nil, "un rappel « Continuer » est posé")
end))
push(helpers.runTest("Nouvelle partie… : confirmation puis abandon ouvre le dialogue", function()
  local p = nouveau_plateau()
  p.etat = {
    jeu = {
      pile = {
        1
      },
      vainqueur = function()
        return nil
      end
    }
  }
  p.appliquer_config = function() end
  p.dessinerPieces = function() end
  faux.UIManager.affichages = { }
  p:nouvelle_partie()
  local d = faux.UIManager.affichages[1]
  d.ok_callback()
  return helpers.assertTrue(faux.DialoguePartieCaptures.dernier ~= nil, "dialogue ouvert après abandon")
end))
push(helpers.runTest("Nouvelle partie… : sans coup joué, dialogue direct (pas de confirmation)", function()
  local p = nouveau_plateau()
  p.etat = {
    jeu = {
      pile = { },
      vainqueur = function()
        return nil
      end
    }
  }
  p.appliquer_config = function() end
  faux.DialoguePartieCaptures.dernier = nil
  faux.UIManager.affichages = { }
  p:nouvelle_partie()
  return helpers.assertTrue(faux.DialoguePartieCaptures.dernier ~= nil, "dialogue ouvert sans confirmation")
end))
push(helpers.runTest("Nouvelle partie… : partie finie -> dialogue direct", function()
  local p = nouveau_plateau()
  p.etat = {
    jeu = {
      pile = {
        1,
        2
      },
      vainqueur = function()
        return "nul"
      end
    }
  }
  p.appliquer_config = function() end
  faux.DialoguePartieCaptures.dernier = nil
  faux.UIManager.affichages = { }
  p:nouvelle_partie()
  return helpers.assertTrue(faux.DialoguePartieCaptures.dernier ~= nil, "dialogue ouvert (partie finie)")
end))
push(helpers.runTest("Nouvelle partie… : dialogue reçoit le niveau mémorisé", function()
  faux_store.niveau = 6
  local p = nouveau_plateau()
  p.etat = {
    jeu = {
      pile = { },
      vainqueur = function()
        return nil
      end
    }
  }
  p.appliquer_config = function() end
  faux.DialoguePartieCaptures.dernier = nil
  p:nouvelle_partie()
  local opts = faux.DialoguePartieCaptures.dernier
  helpers.assertEqual(opts.niveau, 6, "niveau 6 mémorisé passé au dialogue")
  faux_store.niveau = nil
end))
push(helpers.runTest("Nouvelle partie… : validation du dialogue mémorise niveau et couleur", function()
  local p = nouveau_plateau()
  p.etat = {
    jeu = {
      pile = { },
      vainqueur = function()
        return nil
      end
    }
  }
  local applique = nil
  p.appliquer_config = function(self, cfg)
    applique = cfg
    self.niveau = cfg.niveau or self.niveau or 5
    self.couleur_humain = cfg.joueur or 1
  end
  faux.DialoguePartieCaptures.dernier = nil
  p:nouvelle_partie()
  local opts = faux.DialoguePartieCaptures.dernier
  opts.rappel({
    machine = true,
    joueur = 2,
    niveau = 8
  })
  helpers.assertEqual(applique.joueur, 2, "config validée appliquée")
  helpers.assertEqual(faux_store.niveau, 8, "niveau mémorisé après validation")
  return helpers.assertEqual(faux_store.joueur, 2, "couleur mémorisée après validation")
end))
push(helpers.runTest("bouton « Nouvelle partie… » : texte et rappel du plateau", function()
  local p = nouveau_plateau()
  local btn = B.Ouverture.bouton_nouvelle_partie({
    rappel = function()
      return p:nouvelle_partie()
    end
  })
  helpers.assertEqual(btn.text, "Nouvelle partie…", "texte du bouton")
  p.etat = {
    jeu = {
      pile = { },
      vainqueur = function()
        return nil
      end
    }
  }
  p.appliquer_config = function() end
  faux.DialoguePartieCaptures.dernier = nil
  btn.callback()
  return helpers.assertTrue(faux.DialoguePartieCaptures.dernier ~= nil, "le rappel ouvre le dialogue")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local B = require("bg_ouverture")
local Reglages = B.Reglages
local Historique = require("bg_historique").Historique
local Latrunculorum = require("ai_latrunculorum")
local Ui = require("board_games_latrunculorum")
local Plateau = Ui.Plateau
local def = Ui.def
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
local DOSSIER = (require("datastorage")):getDataDir()
local SAV = tostring(DOSSIER) .. "/latrunculorum_machine.sav"
local CSAV = tostring(DOSSIER) .. "/latrunculorum_config.sav"
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local plateau_nu
plateau_nu = function()
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.def = def
  o.config = {
    delai = 0.3
  }
  o.historique = Historique.nouveau()
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  return o
end
local ecrire_sauvegarde
ecrire_sauvegarde = function(j)
  local f = io.open(SAV, "w")
  f:write(j:exporter())
  return f:close()
end
push(helpers.runTest("latrunculorum : sauver/charger_sauvegarde sur le fichier moteur", function()
  def.nouvelle_partie_humaine()
  def.tap(1, 1)
  helpers.assertEqual(def.coups_joues(), 1, "une pose jouée")
  def.sauver_sauvegarde()
  local f = io.open(SAV, "r")
  helpers.assertTrue(f, "fichier latrunculorum_machine.sav écrit")
  local entete = f:read()
  f:close()
  helpers.assertEqual(entete, "LATRUN 1", "en-tête du format moteur")
  def.nouvelle_partie_humaine()
  helpers.assertEqual(def.coups_joues(), 0, "partie réinitialisée")
  def.charger_sauvegarde()
  helpers.assertEqual(def.coups_joues(), 1, "sauvegarde relue : une pose")
  helpers.assertFalse(def.est_finie(), "partie non finie en phase 1")
  return os.remove(SAV)
end))
push(helpers.runTest("latrunculorum : exporter/importer restauré à l'identique", function()
  def.nouvelle_partie_humaine()
  def.tap(3, 3)
  local s = def.exporter()
  def.nouvelle_partie_humaine()
  helpers.assertEqual(def.coups_joues(), 0)
  helpers.assertTrue(def.importer(s), "import réussi")
  return helpers.assertEqual(def.coups_joues(), 1, "état restauré")
end))
push(helpers.runTest("latrunculorum : importer rejette une chaîne illisible", function()
  return helpers.assertFalse(def.importer("b x"), "import invalide -> faux")
end))
push(helpers.runTest("latrunculorum : config écrite au format multi-lignes historique", function()
  def.nouvelle_partie_humaine()
  local o = plateau_nu()
  o.config = {
    machine = true,
    joueur = 2,
    niveau = 7,
    delai = 0.3
  }
  o:sauver_config()
  local f = io.open(CSAV, "r")
  local contenu = f:read("*a")
  f:close()
  helpers.assertTrue(contenu:find("machine 1", 1, true), "ligne machine")
  helpers.assertTrue(contenu:find("joueur 2", 1, true), "ligne joueur")
  helpers.assertTrue(contenu:find("niveau 7", 1, true), "ligne niveau")
  local o2 = plateau_nu()
  o2:charger_config()
  helpers.assertEqual(o2.config.machine, true, "relu")
  helpers.assertEqual(o2.config.joueur, 2, "relu joueur")
  helpers.assertEqual(o2.config.niveau, 7, "relu niveau")
  return os.remove(CSAV)
end))
push(helpers.runTest("ouverture : sauvegarde non finie -> reprendre", function()
  local j = Latrunculorum.nouveau()
  j:jouer({
    type = "placement",
    x = 1,
    y = 1
  })
  ecrire_sauvegarde(j)
  local o = plateau_nu()
  o.config = {
    machine = true,
    joueur = 2,
    niveau = 9
  }
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, false, "plateau conservé (reprise)")
  helpers.assertTrue(o._recu.cfg == o.config, "config de reprise conservée")
  return os.remove(SAV)
end))
push(helpers.runTest("ouverture : aucune sauvegarde -> nouvelle humaine", function()
  os.remove(SAV)
  local o = plateau_nu()
  o.config = { }
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true, "plateau remis à zéro")
  return helpers.assertEqual(o._recu.cfg.machine, false, "deux joueurs par défaut")
end))
push(helpers.runTest("Nouvelle partie… : confirmation modale si un coup est joué", function()
  def.nouvelle_partie_humaine()
  def.tap(1, 1)
  local o = plateau_nu()
  faux.UIManager.affichages = { }
  local n = #faux.DialoguePartieCaptures.tous
  o:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d and d.modal, "ConfirmBox modale")
  helpers.assertEqual(#faux.DialoguePartieCaptures.tous, n, "pas de dialogue avant confirmation")
  d.ok_callback()
  return helpers.assertEqual(#faux.DialoguePartieCaptures.tous, n + 1, "dialogue après confirmation")
end))
push(helpers.runTest("Nouvelle partie… : dialogue direct sans coup joué", function()
  def.nouvelle_partie_humaine()
  local o = plateau_nu()
  local n = #faux.DialoguePartieCaptures.tous
  o:ouvrir_nouvelle_partie()
  return helpers.assertEqual(#faux.DialoguePartieCaptures.tous, n + 1, "dialogue direct")
end))
push(helpers.runTest("dialogue : niveau mémorisé servi et resauvegardé", function()
  store[Reglages.chemin("latrunculorum")] = {
    niveau = 6
  }
  def.nouvelle_partie_humaine()
  local o = plateau_nu()
  local recu = { }
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  o:ouvrir_dialogue()
  local opts = faux.DialoguePartieCaptures.dernier
  helpers.assertEqual(opts.titre, "Latrunculorum", "titre du dialogue")
  helpers.assertTrue(opts.machine_possible, "machine proposée")
  helpers.assertEqual(opts.niveau, 6, "niveau 6 mémorisé passé au dialogue")
  opts.rappel({
    machine = true,
    joueur = 2,
    niveau = 8
  })
  helpers.assertEqual(o._recu.cfg.niveau, 8, "config appliquée")
  local r = Reglages.charger("latrunculorum")
  helpers.assertEqual(r.niveau, 8, "niveau resauvegardé")
  store[Reglages.chemin("latrunculorum")] = nil
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

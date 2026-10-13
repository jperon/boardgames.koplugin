local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local Latrunculorum = require("ai_latrunculorum")
local Notation = require("bg_notation")
local Ui = require("board_games_latrunculorum")
local Logique = Ui.Logique
local def = Ui.def
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local idx
idx = function(x, y)
  return (y - 1) * 8 + x
end
local nom
nom = function(x, y)
  return Notation.nom(x, y, 8, false)
end
local construire
construire = function(specs, trait)
  local j = Latrunculorum.nouveau()
  j.phase = 2
  j.pp = {
    20,
    20
  }
  for _index_0 = 1, #specs do
    local s = specs[_index_0]
    j.b[idx(s[1], s[2])] = s[3]
  end
  j.trait = trait
  j:recalculer_hachage()
  Logique.nouvelle()
  local etat = Logique.nouvelle()
  etat.jeu = j
  return etat
end
local DOSSIER = (require("datastorage")):getDataDir()
local SAV = tostring(DOSSIER) .. "/latrunculorum_machine.sav"
os.execute("mkdir -p tests/tmp")
push(helpers.runTest("journal latrunculorum : pose (phase 1) et refus sans ecriture", function()
  local etat = Logique.nouvelle()
  helpers.assertEqual(#etat.journal, 0, "journal vide au depart")
  local r = Logique.tap(etat, 4, 4)
  helpers.assertTrue(r.joue, "pose jouee")
  helpers.assertEqual(#etat.journal, 1, "un coup journalise")
  helpers.assertEqual(etat.journal[1], nom(4, 4), "codage = nom de la case")
  helpers.assertEqual(etat.camps[1], 1, "camp des blancs")
  local r2 = Logique.tap(etat, 4, 4)
  helpers.assertFalse(r2.joue, "pose refusee (case occupee)")
  return helpers.assertEqual(#etat.journal, 1, "le refus n'ecrit rien")
end))
push(helpers.runTest("journal latrunculorum : deplacement (a2a3)", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      1,
      8,
      2
    },
    {
      8,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  Logique.tap(etat, 1, 1)
  helpers.assertEqual(#etat.journal, 0, "la selection n'ecrit rien")
  local r = Logique.tap(etat, 2, 1)
  helpers.assertTrue(r.joue, "deplacement joue")
  helpers.assertEqual(etat.journal[1], tostring(nom(1, 1)) .. tostring(nom(2, 1)), "codage depart+arrivee")
  return helpers.assertEqual(etat.camps[1], 1, "camp des blancs")
end))
push(helpers.runTest("journal latrunculorum : saut (meme codage qu'un deplacement)", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      1,
      8,
      2
    },
    {
      8,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  Logique.tap(etat, 1, 1)
  local r = Logique.tap(etat, 3, 1)
  helpers.assertTrue(r.joue, "saut joue")
  helpers.assertEqual(etat.journal[1], tostring(nom(1, 1)) .. tostring(nom(3, 1)), "codage du saut")
  return helpers.assertEqual(etat.camps[1], 1, "camp des blancs")
end))
push(helpers.runTest("journal latrunculorum : retrait (xd4) sans changer le trait", function()
  local etat = construire({
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
    {
      2,
      5,
      2
    },
    {
      4,
      5,
      2
    },
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      8,
      1,
      2
    },
    {
      8,
      8,
      2
    },
    {
      3,
      3,
      3
    },
    {
      3,
      5,
      3
    }
  }, 1)
  local r = Logique.tap(etat, 3, 3)
  helpers.assertTrue(r.joue, "retrait joue")
  helpers.assertEqual(etat.journal[1], "x" .. tostring(nom(3, 3)), "codage du retrait")
  helpers.assertEqual(etat.camps[1], 1, "camp des blancs")
  helpers.assertEqual(etat.jeu.trait, 1, "le retrait ne change PAS le trait")
  Logique.tap(etat, 1, 1)
  Logique.tap(etat, 1, 2)
  helpers.assertEqual(#etat.journal, 2, "retrait + coup normal = deux entrees")
  return helpers.assertEqual(etat.camps[2], 1, "les deux coups sont des blancs")
end))
push(helpers.runTest("journal latrunculorum : le coup machine est journalise", function()
  def.nouvelle_partie_humaine()
  def.tap(4, 4)
  def.tap(5, 5)
  helpers.assertEqual(#def.coups(), 2, "deux poses")
  local coup = def.position_ia():coups()[1]
  def.appliquer_coup_machine(coup, nil)
  helpers.assertEqual(#def.coups(), 3, "le coup machine est journalise")
  return helpers.assertEqual(def.coups()[3], Logique.codage(coup, "meme codage que Logique"))
end))
push(helpers.runTest("journal latrunculorum : noter_dernier (camp du joueur)", function()
  def.nouvelle_partie_humaine()
  helpers.assertEqual(def.noter_dernier(), nil, "rien avant le premier coup")
  def.tap(4, 4)
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs " .. tostring(nom(4, 4)), "pose blanche")
  def.tap(5, 5)
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs " .. tostring(nom(5, 5)), "pose noire")
end))
push(helpers.runTest("journal latrunculorum : aucun retournement du plateau", function()
  helpers.assertEqual(def.orientation, nil, "def.orientation supprime")
  helpers.assertEqual(Logique.vers_jeu, nil, "Logique.vers_jeu supprime")
  return helpers.assertEqual(Logique.vers_ecran, nil, "Logique.vers_ecran supprime")
end))
push(helpers.runTest("journal latrunculorum : rejouer! o coups! = identite (partie auto)", function()
  def.nouvelle_partie_humaine()
  local k = 0
  for _ = 1, 200 do
    if def.est_finie() then
      break
    end
    local j = def.position_ia()
    local liste = j:coups()
    if #liste == 0 then
      break
    end
    k = k + 1
    def.appliquer_coup_machine(liste[(k * 7) % #liste + 1], j)
  end
  local codes = def.coups()
  helpers.assertTrue(#codes >= 45, "partie aller jusqu'en phase 2 (" .. tostring(#codes) .. " coups)")
  local attendu = def.exporter()
  helpers.assertTrue(def.rejouer(codes), "rejouer! accepte le journal")
  helpers.assertEqual(def.exporter(), attendu, "etat strictement identique apres rejeu")
  helpers.assertEqual(#def.coups(), #codes, "journal de meme longueur")
  return helpers.assertTrue((#codes > 40) == (def.position_ia().phase == 2), "phase 2 atteinte")
end))
push(helpers.runTest("journal latrunculorum : rejouer! refuse un coup inconnu", function()
  def.nouvelle_partie_humaine()
  helpers.assertTrue(def.rejouer({ }), "liste vide : vraie sans erreur")
  helpers.assertEqual(#def.coups(), 0, "rien joue")
  helpers.assertFalse(def.rejouer({
    tostring(nom(1, 1)) .. tostring(nom(1, 1))
  }), "coup nul refuse")
  helpers.assertTrue(def.rejouer({
    nom(3, 3)
  }), "pose rejouee")
  return helpers.assertFalse(def.rejouer({
    nom(3, 3),
    "h9"
  }), "coup illegal en 2e position : faux")
end))
push(helpers.runTest("journal latrunculorum : annulation — l'instantane restaure le journal", function()
  def.nouvelle_partie_humaine()
  def.tap(1, 1)
  local avant_code = def.coups()[1]
  def.tap(2, 2)
  local instantane = def.exporter()
  local avant = def.exporter()
  def.tap(3, 3)
  def.tap(4, 4)
  helpers.assertEqual(#def.coups(), 4, "quatre poses")
  helpers.assertTrue(def.importer(instantane), "retour a l'instantane")
  helpers.assertEqual(#def.coups(), 2, "journal revenu a sa longueur")
  helpers.assertEqual(def.coups()[1], avant_code, "premier coup conserve")
  helpers.assertEqual(def.exporter(), avant, "instantane identique a celui d'avant")
  return helpers.assertEqual(def.position_ia().trait, 1, "trait restaure")
end))
push(helpers.runTest("journal latrunculorum : sauvegarde / rechargement conserve le journal", function()
  os.remove(SAV)
  def.nouvelle_partie_humaine()
  def.tap(4, 4)
  def.tap(5, 5)
  local codes = def.coups()
  local attendu = def.exporter()
  def.sauver_sauvegarde()
  local f = io.open(SAV, "r")
  helpers.assertTrue(f, "fichier ecrit")
  local contenu = f:read("*a")
  f:close()
  helpers.assertTrue(contenu:find("journal=", 1, true), "ligne journal= presente")
  def.nouvelle_partie_humaine()
  helpers.assertEqual(#def.coups(), 0, "partie reinitialisee")
  def.charger_sauvegarde()
  helpers.assertEqual(def.exporter(), attendu, "partie relue a l'identique")
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs " .. tostring(nom(5, 5)), "dernier coup relu")
  return os.remove(SAV)
end))
push(helpers.runTest("journal latrunculorum : importer sans ligne journal = journal vide", function()
  local j = Latrunculorum.nouveau()
  j:jouer({
    type = "placement",
    x = 1,
    y = 1
  })
  helpers.assertTrue(def.importer(tostring(j:exporter()) .. "\njournal=", "import d'un journal vide"))
  helpers.assertEqual(def.coups_joues(), 1, "etat moteur restaure")
  helpers.assertEqual(#def.coups(), 0, "journal vide")
  return helpers.assertEqual(def.noter_dernier(), nil, "aucun dernier coup")
end))
push(helpers.runTest("resultat_partie : latrunculorum — blancs gagnent (1-0)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      1,
      2,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1).jeu
  helpers.assertTrue(def.importer(tostring(j:exporter()) .. "\njournal="), "import blancs gagnent")
  helpers.assertTrue(def.est_finie(), "partie finie")
  return helpers.assertEqual(def.resultat_partie(), "1-0")
end))
push(helpers.runTest("resultat_partie : latrunculorum — noirs gagnent (0-1)", function()
  local j = construire({
    {
      1,
      1,
      2
    },
    {
      2,
      2,
      2
    },
    {
      8,
      8,
      1
    }
  }, 2).jeu
  helpers.assertTrue(def.importer(tostring(j:exporter()) .. "\njournal="), "import noirs gagnent")
  helpers.assertTrue(def.est_finie(), "partie finie")
  return helpers.assertEqual(def.resultat_partie(), "0-1")
end))
push(helpers.runTest("resultat_partie : latrunculorum — nul (1/2-1/2)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1).jeu
  helpers.assertTrue(def.importer(tostring(j:exporter()) .. "\njournal="), "import nul")
  helpers.assertTrue(def.est_finie(), "partie finie")
  return helpers.assertEqual(def.resultat_partie(), "1/2-1/2")
end))
push(helpers.runTest("resultat_partie : latrunculorum — nil si pas finie", function()
  def.nouvelle_partie_humaine()
  helpers.assertFalse(def.est_finie(), "partie neuve pas finie")
  return helpers.assertEqual(def.resultat_partie(), nil, "nil si pas finie")
end))
push(helpers.runTest("position_copie : latrunculorum — copie indépendante, mêmes coups, vivant inchangé", function()
  def.nouvelle_partie_humaine()
  for _ = 1, 50 do
    if def.est_finie() then
      break
    end
    local pos = def.position_ia()
    local liste = pos:coups()
    if #liste == 0 then
      break
    end
    def.appliquer_coup_machine(liste[1], pos)
  end
  helpers.assertTrue(def.position_ia().phase == 2, "en phase 2")
  local vivant = def.position_ia()
  local copie = def.position_copie()
  helpers.assertTrue(copie, "position_copie existe")
  helpers.assertNotEqual(vivant, copie, "copie != moteur vivant (référence)")
  helpers.assertNotEqual(vivant.b, copie.b, "copie : plan (b) différent")
  helpers.assertNotEqual(vivant.src, copie.src, "copie : marques (src) différentes")
  local codes_vivant
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = vivant:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = Logique.codage(c)
      _len_0 = _len_0 + 1
    end
    codes_vivant = _accum_0
  end
  local codes_copie
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = copie:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = Logique.codage(c)
      _len_0 = _len_0 + 1
    end
    codes_copie = _accum_0
  end
  table.sort(codes_vivant)
  table.sort(codes_copie)
  helpers.assertEqual(table.concat(codes_vivant, "|"), table.concat(codes_copie, "|"), "mêmes coups légaux (codages)")
  local h1v, h2v = vivant:hachage()
  local h1c, h2c = copie:hachage()
  helpers.assertEqual(h1v, h1c, "même h1 de hachage")
  helpers.assertEqual(h2v, h2c, "même h2 de hachage")
  local avant = vivant:exporter()
  local coups = vivant:coups()
  if #coups > 0 then
    copie:jouer(coups[1])
    copie:annuler()
  end
  local apres = vivant:exporter()
  return helpers.assertEqual(avant, apres, "moteur vivant inchangé après jouer/annuler sur la copie")
end))
push(helpers.runTest("position_copie : latrunculorum — copie d'une position terminée (ne plante pas)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      1,
      2,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1).jeu
  helpers.assertTrue(def.importer(tostring(j:exporter()) .. "\njournal="), "import position finie")
  helpers.assertTrue(def.est_finie(), "position terminée")
  local copie = def.position_copie()
  helpers.assertTrue(copie:vainqueur() ~= nil, "copie a un gagnant")
  copie:fin()
  copie:raison_fin()
  copie:coups()
  return copie:exporter()
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

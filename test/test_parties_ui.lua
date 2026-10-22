local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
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
package.loaded["ui/widget/spinwidget"] = faux.widget()
package.loaded["ui/widget/textviewer"] = faux.widget()
package.loaded["ui/widget/menu"] = faux.widget()
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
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
local Bg = require("bg_plateau")
local Reglages = require("bg_ouverture").Reglages
local Archive = require("bg_archive")
local Partie = require("bg_partie")
local Parties = require("bg_parties_ui")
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
local BASE = "./tests/tmp/bg_parties_ui"
os.execute("rm -rf " .. tostring(BASE))
os.execute("mkdir -p " .. tostring(BASE))
Archive.data_dir = BASE
local SECONDE = {
  sec = 1
}
Archive.maintenant = function()
  return {
    year = 2026,
    month = 10,
    day = 13,
    hour = 14,
    min = 25,
    sec = SECONDE.sec,
    isdst = false
  }
end
local horloge
horloge = function(sec)
  SECONDE.sec = sec
end
local SAV = "./tests/tmp/fauxjeu_parties.sav"
local CSAV = "./tests/tmp/fauxjeu_parties_config.sav"
local grille = { }
local journal = { }
local joueur = 1
local finie = false
local remise
remise = function()
  grille = {
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  journal = { }
  joueur = 1
  finie = false
end
local jouer
jouer = function(i)
  if grille[i] and grille[i] == 0 then
    grille[i] = 1
    journal[#journal + 1] = "c" .. tostring(i)
    joueur = 3 - joueur
    if i == 3 then
      finie = true
    end
    return true
  else
    return false
  end
end
local def = {
  nom = "fauxjeu",
  titre = "Faux jeu",
  colonnes = 3,
  lignes = 3,
  taille_min_icone = 40,
  machine_possible = false,
  nouvelle_partie_humaine = function()
    return remise()
  end,
  exporter = function()
    return (tostring(joueur) .. ":") .. table.concat(grille, "")
  end,
  importer = function(s)
    local j, cells = s:match("(%d+):(%d*)")
    joueur = tonumber(j)
    for i = 1, 9 do
      grille[i] = tonumber(cells:sub(i, i))
    end
    return true
  end,
  est_finie = function()
    return finie
  end,
  coups_joues = function()
    return #journal
  end,
  dessiner = (function() end),
  tap = function(x, y)
    return jouer((y - 1) * 3 + x)
  end,
  texte_statut = function()
    return {
      "statut"
    }
  end,
  cote_humain = function(cfg)
    return joueur == (cfg.joueur or 1)
  end,
  a_la_machine = function()
    return false
  end,
  position_ia = function()
    return { }
  end,
  appliquer_coup_machine = function()
    return true
  end,
  coups = function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end,
  rejouer = function(liste)
    local avant = {
      grille = (function()
        local _accum_0 = { }
        local _len_0 = 1
        for _index_0 = 1, #grille do
          local v = grille[_index_0]
          _accum_0[_len_0] = v
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)(),
      journal = (function()
        local _accum_0 = { }
        local _len_0 = 1
        for _index_0 = 1, #journal do
          local c = journal[_index_0]
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)(),
      joueur = joueur,
      finie = finie
    }
    remise()
    for _index_0 = 1, #liste do
      local c = liste[_index_0]
      local num = tonumber((tostring(c)):sub(2))
      if not (num and jouer(num)) then
        grille, journal, joueur, finie = avant.grille, avant.journal, avant.joueur, avant.finie
        return false
      end
    end
    return true
  end,
  formats_echange = function()
    return {
      {
        id = "f5",
        extension = "txt",
        libelle = "Suite de coups"
      }
    }
  end,
  convertir_export = function(format, partie)
    if not (format == "f5") then
      return nil, "format inconnu : " .. tostring(format)
    end
    return table.concat(partie.coups or { }, " ")
  end,
  convertir_import = function(format, texte)
    if not (format == "f5") then
      return nil, "format inconnu : " .. tostring(format)
    end
    local liste = { }
    for c in tostring(texte):gmatch("%S+") do
      liste[#liste + 1] = c
    end
    if #liste == 0 then
      return nil, "suite de coups vide"
    end
    if not (liste[1]:match("^c%d+$")) then
      return nil, "coup inconnu : " .. tostring(liste[1])
    end
    return Partie.nouvelle({
      jeu = "fauxjeu",
      coups = liste,
      resultat = "*",
      config = { }
    })
  end
}
local Plateau = Bg.BasePlateau.etendre(def)
local construire
construire = function(config)
  os.remove(SAV)
  os.remove(CSAV)
  store[Reglages.chemin("fauxjeu")] = { }
  remise()
  local o = Plateau:new({
    parent = nil
  })
  o:appliquer_config((config or {
    machine = false,
    joueur = 1,
    niveau = 5
  }), true)
  return o
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local dernier
dernier = function()
  return faux.UIManager.affichages[#faux.UIManager.affichages]
end
local bouton
bouton = function(dialogue, texte)
  local _list_0 = dialogue.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == texte then
        return b
      end
    end
  end
  return nil
end
local cliquer
cliquer = function(dialogue, texte)
  local b = bouton(dialogue, texte)
  helpers.assertTrue(b ~= nil, "bouton introuvable : " .. tostring(texte) .. " (" .. tostring(#dialogue.buttons) .. " lignes)")
  b.callback()
  return b
end
local texte
texte = function(dialogue, fragment)
  local trouve = (dialogue.text or ""):find(fragment, 1, true)
  return helpers.assertTrue(trouve ~= nil, "texte attendu contenant « " .. tostring(fragment) .. " », obtenu « " .. tostring(tostring(dialogue.text)) .. " »")
end
local message_recent
message_recent = function(fragment)
  for i = #faux.UIManager.affichages, 1, -1 do
    local d = faux.UIManager.affichages[i]
    if (d.text or ""):find(fragment, 1, true) then
      return d
    end
  end
  return error("aucun message contenant « " .. tostring(fragment) .. " » parmi les " .. tostring(#faux.UIManager.affichages) .. " fenêtres affichées")
end
local nettoyer_archives
nettoyer_archives = function()
  return os.execute("rm -rf " .. tostring(BASE) .. "/bg_parties " .. tostring(BASE) .. "/bg_export")
end
local date_courante
date_courante = function()
  return Parties.horodatage(Archive.maintenant())
end
local archiver_faux
archiver_faux = function(coups, resultat, config)
  if resultat == nil then
    resultat = "*"
  end
  return Archive.sauver(Partie.nouvelle({
    jeu = "fauxjeu",
    date = date_courante(),
    blancs = "Humain",
    noirs = "Humain",
    resultat = resultat,
    config = config or {
      machine = false,
      joueur = 1,
      niveau = 5
    },
    coups = coups
  }))
end
push(helpers.runTest("partie_courante : jeu, coups, config, date, en-têtes par défaut", function()
  nettoyer_archives()
  horloge(7)
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jouer(1)
  jouer(5)
  local p = o:partie_courante()
  helpers.assertEqual(p.jeu, "fauxjeu")
  helpers.assertEqual(#p.coups, 2, "deux coups journalisés")
  helpers.assertEqual(p.coups[1], "c1")
  helpers.assertEqual(p.coups[2], "c5")
  helpers.assertEqual(p.config.machine, false)
  helpers.assertEqual(p.config.joueur, 1)
  helpers.assertEqual(p.config.niveau, 5)
  helpers.assertEqual(p.date, "20261013-142507", "date = horloge injectée")
  helpers.assertEqual(p.resultat, "*", "partie en cours")
  helpers.assertEqual(p.blancs, "Humain")
  return helpers.assertEqual(p.noirs, "Humain")
end))
push(helpers.runTest("partie_courante : contre la machine, l'adversaire porte le niveau", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  o.config.machine = true
  o.config.joueur = 2
  o.config.niveau = 7
  local p = o:partie_courante()
  helpers.assertEqual(p.blancs, "Machine (niveau 7)", "les blancs jouent (humain=noirs)")
  helpers.assertEqual(p.noirs, "Humain")
  return helpers.assertEqual(p.config.machine, true)
end))
push(helpers.runTest("partie_courante : partie finie sans def.resultat_partie -> « * », jamais une nulle inventee", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jouer(3)
  local est_finie = (o.def).est_finie
  helpers.assertTrue(est_finie(), "partie finie")
  helpers.assertEqual((o:partie_courante()).resultat, "*", "le def ne dit pas qui gagne")
  def.resultat_partie = function()
    return "1-0"
  end
  helpers.assertEqual((o:partie_courante()).resultat, "1-0", "def.resultat_partie prioritaire")
  def.resultat_partie = nil
end))
push(helpers.runTest("partie_courante : def.entetes_partie prime sur les en-têtes par défaut", function()
  nettoyer_archives()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 3
  })
  def.entetes_partie = function()
    return {
      blancs = "Alice",
      noirs = "Bob",
      resultat = "1-0"
    }
  end
  local p = o:partie_courante()
  helpers.assertEqual(p.blancs, "Alice")
  helpers.assertEqual(p.noirs, "Bob")
  helpers.assertEqual(p.resultat, "*", "le résultat vient de la partie, pas des en-têtes")
  def.entetes_partie = nil
end))
push(helpers.runTest("archivage automatique : une partie finie est archivée", function()
  nettoyer_archives()
  horloge(10)
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(#Archive.lister("fauxjeu"), 0, "rien avant la fin")
  jouer(1)
  o:redessiner()
  helpers.assertEqual(#Archive.lister("fauxjeu"), 0, "partie en cours : pas d'archive")
  jouer(3)
  o:redessiner()
  local liste = Archive.lister("fauxjeu")
  helpers.assertEqual(#liste, 1, "partie finie archivée")
  helpers.assertEqual(liste[1].partie.resultat, "*", "le faux def ne publie pas de vainqueur")
  return helpers.assertEqual(#liste[1].partie.coups, 2)
end))
push(helpers.runTest("archivage automatique : une seule fois par partie", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jouer(3)
  o:redessiner()
  o:redessiner()
  o:redessiner()
  return helpers.assertEqual(#Archive.lister("fauxjeu"), 1, "pas de doublon au redessin")
end))
push(helpers.runTest("archivage automatique : remis à zéro par une nouvelle partie", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jouer(3)
  o:redessiner()
  helpers.assertEqual(#Archive.lister("fauxjeu"), 1)
  o:appliquer_config({
    machine = false,
    joueur = 1,
    niveau = 5
  }, true)
  helpers.assertFalse(finie, "partie remise à neuf")
  helpers.assertEqual(#Archive.lister("fauxjeu"), 1, "rien n'est archivé au démarrage")
  jouer(3)
  o:redessiner()
  return helpers.assertEqual(#Archive.lister("fauxjeu"), 2, "la nouvelle partie est archivée à son tour")
end))
push(helpers.runTest("liste : une ligne par partie archivée (date, adversaire, résultat, coups)", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c1",
    "c2"
  }, "1-0")
  horloge(20)
  archiver_faux({
    "c4"
  }, "*", {
    machine = true,
    joueur = 1,
    niveau = 4
  })
  horloge(30)
  archiver_faux({
    "c7",
    "c8"
  }, "0-1", {
    machine = true,
    joueur = 1,
    niveau = 4
  })
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  helpers.assertTrue(d.modal, "liste modale (au-dessus du plateau)")
  helpers.assertTrue(bouton(d, "2026-10-13 14:25 · Machine (niveau 4) · 0-1 · 2 coups"), "partie la plus récente")
  helpers.assertTrue(bouton(d, "2026-10-13 14:25 · Machine (niveau 4) · * · 1 coup"))
  helpers.assertTrue(bouton(d, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"))
  helpers.assertTrue(bouton(d, "Archiver la partie en cours"), "entrée d'archivage")
  return helpers.assertTrue(bouton(d, "Importer…"), "entrée d'import")
end))
push(helpers.runTest("liste : fichier corrompu signalé « illisible », la liste reste complète", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c1"
  }, "1-0")
  local chemin = tostring(BASE) .. "/bg_parties/fauxjeu/20261013-142599.bgp"
  do
    local f = io.open(chemin, "w")
    if f then
      f:write("pas une partie\n")
      f:close()
    end
  end
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  helpers.assertTrue(bouton(d, "2026-10-13 14:25 · illisible"), "entrée illisible signalée")
  helpers.assertTrue(bouton(d, "2026-10-13 14:25 · Humain · 1-0 · 1 coup"), "l'entrée saine reste là")
  local entree = bouton(d, "2026-10-13 14:25 · illisible")
  entree.callback()
  local a2 = dernier()
  helpers.assertTrue(bouton(a2, "Supprimer"), "actions de l'entrée illisible")
  helpers.assertEqual(bouton(a2, "Reprendre"), nil, "pas de reprise possible")
  return helpers.assertEqual(bouton(a2, "Exporter"), nil)
end))
push(helpers.runTest("liste : au-delà de 10 archives, la liste le dit au lieu de déborder", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  for i = 1, 13 do
    horloge(i)
    archiver_faux({
      "c" .. tostring(i)
    }, "*")
  end
  helpers.assertEqual(#Archive.lister("fauxjeu"), 13, "13 archives sur le disque")
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  helpers.assertEqual(#d.buttons, 14)
  helpers.assertEqual(d.buttons[1][1].text, "Analyser la partie en cours")
  helpers.assertEqual(d.buttons[2][1].text, "Archiver la partie en cours")
  helpers.assertTrue(d.buttons[13][1].text:find("3 parties plus anciennes non affichées", 1, true) ~= nil, "décompte annoncé : " .. tostring(d.buttons[13][1].text))
  return nettoyer_archives()
end))
push(helpers.runTest("liste : partie vide -> « Archiver la partie en cours » crée l'archive", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  helpers.assertEqual(#Archive.lister("fauxjeu"), 0, "rien d'archivé avant")
  horloge(30)
  cliquer(d, "Archiver la partie en cours")
  local liste = Archive.lister("fauxjeu")
  helpers.assertEqual(#liste, 1, "archive créée")
  helpers.assertEqual(liste[1].partie.jeu, "fauxjeu")
  local m = message_recent("archivée")
  return texte(m, liste[1].chemin)
end))
push(helpers.runTest("liste : sans archives, la liste n'affiche que les deux entrées", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  helpers.assertEqual(#d.buttons, 3, "analyse + archivage + import")
  helpers.assertEqual(d.buttons[1][1].text, "Analyser la partie en cours")
  helpers.assertEqual(d.buttons[2][1].text, "Archiver la partie en cours")
  return helpers.assertEqual(d.buttons[3][1].text, "Importer…")
end))
local ouvrir_actions
ouvrir_actions = function(o, libelle)
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, libelle)
  return dernier()
end
push(helpers.runTest("reprendre : restitue exactement le journal", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  local chemin = archiver_faux({
    "c4",
    "c7"
  }, "1-0")
  helpers.assertTrue(chemin ~= nil, "archive écrite")
  helpers.assertEqual(#Archive.lister("fauxjeu"), 1)
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  cliquer(a, "Reprendre")
  local m = message_recent("reprise")
  helpers.assertEqual(table.concat(def.coups(), ","), "c4,c7", "journal exactement restitué")
  return helpers.assertEqual(#Archive.lister("fauxjeu"), 1, "l'archive n'est pas consommée")
end))
push(helpers.runTest("reprendre : confirmation exigée si une partie est en cours", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c4",
    "c7"
  }, "1-0")
  jouer(1)
  helpers.assertTrue(o:coups_joues() >= 1, "partie en cours dans le plateau")
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  local n = #faux.UIManager.affichages
  cliquer(a, "Reprendre")
  local c = faux.UIManager.affichages[n + 1]
  helpers.assertTrue(c ~= nil, "confirmation affichée")
  helpers.assertEqual(c.text, "Abandonner la partie en cours ?")
  helpers.assertTrue(c.modal, "confirmation modale")
  helpers.assertEqual(table.concat(def.coups(), ","), "c1", "partie en cours intacte avant confirmation")
  c.ok_callback()
  return helpers.assertEqual(table.concat(def.coups(), ","), "c4,c7", "reprise après confirmation")
end))
push(helpers.runTest("reprendre : pas de confirmation si aucun coup n'est joué", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c4"
  }, "*")
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · * · 1 coup")
  local n = #faux.UIManager.affichages
  cliquer(a, "Reprendre")
  local conf = faux.UIManager.affichages[n + 1]
  helpers.assertEqual(((conf.text or ""):match("Abandonner")), nil, "aucune confirmation")
  local m = message_recent("reprise")
  return helpers.assertEqual(table.concat(def.coups(), ","), "c4")
end))
push(helpers.runTest("reprendre : archive à coup illégal -> message d'erreur, partie intacte", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  Archive.sauver(Partie.nouvelle({
    jeu = "fauxjeu",
    date = "20261013-142501",
    resultat = "*",
    config = {
      machine = false,
      joueur = 1,
      niveau = 5
    },
    coups = {
      "c1",
      "c1"
    }
  }))
  local avant = table.concat(def.coups(), ",")
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · * · 2 coups")
  cliquer(a, "Reprendre")
  local m = message_recent("illégal")
  return helpers.assertEqual(table.concat(def.coups(), ","), avant, "partie en cours inchangée")
end))
push(helpers.runTest("reprendre : une partie déjà finie n'est pas réarchivée", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c3"
  }, "1/2-1/2")
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1/2-1/2 · 1 coup")
  cliquer(a, "Reprendre")
  local m = message_recent("reprise")
  helpers.assertTrue(finie, "la partie restaurée est finie (c3)")
  return helpers.assertEqual(#Archive.lister("fauxjeu"), 1, "aucun doublon d'archive")
end))
push(helpers.runTest("rejouer : sans module de visionneuse -> « Bientôt disponible »", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c1",
    "c2"
  }, "1-0")
  package.loaded["bg_visionneuse"] = {
    ouvrir = nil
  }
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  cliquer(a, "Rejouer")
  local m = message_recent("bientôt disponible")
  return helpers.assertEqual(table.concat(def.coups(), ","), "", "la partie en cours n'a pas bougé")
end))
push(helpers.runTest("rejouer : la visionneuse reçoit la base et la partie", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c1",
    "c2"
  }, "1-0")
  local recu = nil
  package.loaded["bg_visionneuse"] = {
    ouvrir = function(base, partie)
      recu = {
        base,
        partie
      }
    end
  }
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  cliquer(a, "Rejouer")
  helpers.assertTrue(recu ~= nil, "Visionneuse.ouvrir appelée")
  helpers.assertTrue(recu[1] == o, "la base est transmise")
  helpers.assertEqual(recu[2].coups[1], "c1")
  helpers.assertEqual(recu[2].coups[2], "c2")
  package.loaded["bg_visionneuse"] = nil
end))
push(helpers.runTest("analyser : ligne « Analyser » présente dans les actions", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c1",
    "c2"
  }, "1-0")
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  return helpers.assertTrue(bouton(a, "Analyser") ~= nil, "ligne « Analyser » présente")
end))
push(helpers.runTest("analyser : appelle AnalyseUi.lancer avec la bonne partie", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  local chemin = archiver_faux({
    "c1",
    "c2"
  }, "1-0")
  local recu = nil
  package.loaded["bg_analyse_ui"] = {
    lancer = function(base, partie)
      recu = {
        base,
        partie
      }
    end
  }
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  cliquer(a, "Analyser")
  helpers.assertTrue(recu ~= nil, "AnalyseUi.lancer appelée")
  helpers.assertTrue(recu[1] == o, "la base est transmise")
  helpers.assertEqual(recu[2].coups[1], "c1")
  helpers.assertEqual(recu[2].coups[2], "c2")
  helpers.assertEqual(recu[2].chemin, chemin, "chemin de l'archive transmis")
  package.loaded["bg_analyse_ui"] = nil
end))
push(helpers.runTest("analyser la partie en cours : pas de chemin transmis", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jouer(1)
  local recu = nil
  package.loaded["bg_analyse_ui"] = {
    lancer = function(base, partie)
      recu = {
        base,
        partie
      }
    end
  }
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, "Analyser la partie en cours")
  helpers.assertTrue(recu ~= nil, "AnalyseUi.lancer appelée")
  helpers.assertEqual(recu[2].chemin, nil, "pas de chemin pour la partie en cours")
  helpers.assertEqual(#recu[2].coups, 1, "le journal de la partie en cours transmis")
  package.loaded["bg_analyse_ui"] = nil
end))
push(helpers.runTest("analyser : un abandon en cours de session est affiché", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c1",
    "c2"
  }, "1-0")
  package.loaded["bg_analyse_ui"] = {
    lancer = function(base, partie, opts)
      opts.fin(nil, "Analyse interrompue : coup n°1 illégal (c1)")
      return { }
    end
  }
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  cliquer(a, "Analyser")
  local m = message_recent("interrompue")
  helpers.assertTrue(m ~= nil and m.text ~= nil, "l'abandon est affiché")
  package.loaded["bg_analyse_ui"] = nil
end))
push(helpers.runTest("analyser : module absent -> « Analyse indisponible »", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  archiver_faux({
    "c1",
    "c2"
  }, "1-0")
  package.loaded["bg_analyse_ui"] = nil
  package.preload["bg_analyse_ui"] = function()
    return error("module absent")
  end
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  cliquer(a, "Analyser")
  local m = message_recent("indisponible")
  helpers.assertTrue(m.text ~= nil)
  package.preload["bg_analyse_ui"] = nil
  package.loaded["bg_analyse_ui"] = nil
end))
push(helpers.runTest("liste : « Analyser la partie en cours » avant « Archiver »", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jouer(1)
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  local idx_analyser = nil
  local idx_archiver = nil
  for i, ligne in ipairs(d.buttons) do
    for _index_0 = 1, #ligne do
      local b = ligne[_index_0]
      if b.text == "Analyser la partie en cours" then
        idx_analyser = i
      end
      if b.text == "Archiver la partie en cours" then
        idx_archiver = i
      end
    end
  end
  helpers.assertTrue(idx_analyser ~= nil, "ligne « Analyser la partie en cours » présente")
  helpers.assertTrue(idx_archiver ~= nil, "ligne « Archiver la partie en cours » présente")
  return helpers.assertTrue(idx_analyser < idx_archiver, "analyser avant archiver")
end))
push(helpers.runTest("exporter : écrit le fichier du format choisi sous bg_export", function()
  nettoyer_archives()
  horloge(40)
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jouer(1)
  jouer(5)
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, "Archiver la partie en cours")
  d = dernier()
  cliquer(d, "2026-10-13 14:25 · Humain · * · 2 coups")
  local a = dernier()
  cliquer(a, "Exporter")
  local f = dernier()
  helpers.assertTrue(f.modal, "choix du format modal")
  cliquer(f, "Suite de coups")
  local attendu = tostring(BASE) .. "/bg_export/fauxjeu-20261013-142540.txt"
  local m = message_recent(attendu)
  local contenu = nil
  do
    local h = io.open(attendu, "r")
    if h then
      contenu = h:read("*a")
      h:close()
    end
  end
  return helpers.assertEqual(contenu, "c1 c5", "contenu = convertir_export")
end))
push(helpers.runTest("exporter : format inconnu -> message d'erreur, aucun fichier", function()
  nettoyer_archives()
  horloge(1)
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, "Archiver la partie en cours")
  d = dernier()
  cliquer(d, "2026-10-13 14:25 · Humain · * · 0 coup")
  local a = dernier()
  local vrai = def.formats_echange
  def.formats_echange = function()
    return {
      {
        id = "zz",
        extension = "zz",
        libelle = "Format cassé"
      }
    }
  end
  cliquer(a, "Exporter")
  local f = dernier()
  cliquer(f, "Format cassé")
  local m = message_recent("format inconnu")
  local p = io.popen("ls " .. tostring(BASE) .. "/bg_export 2>/dev/null")
  local contenu = ""
  if p then
    contenu = p:read("*a")
    p:close()
  end
  helpers.assertEqual(contenu, "", "aucun fichier écrit")
  def.formats_echange = vrai
end))
local ecrire_export
ecrire_export = function(nom, contenu)
  os.execute("mkdir -p " .. tostring(BASE) .. "/bg_export")
  do
    local f = io.open(tostring(BASE) .. "/bg_export/" .. tostring(nom), "w")
    if f then
      f:write(contenu)
      f:close()
    end
  end
  return true
end
push(helpers.runTest("importer : un fichier sans extension n'est ni listé ni fatal", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  ecrire_export("README", "notes de l'utilisateur")
  ecrire_export("externe-sans-ext.txt", "c7 c8")
  local liste = Parties.lister_echanges(o)
  helpers.assertEqual(#liste, 1, "seul le fichier au bon format est listé")
  helpers.assertEqual(liste[1].nom, "externe-sans-ext.txt")
  helpers.assertEqual(liste[1].format.id, "f5")
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, "Importer…")
  local f = dernier()
  helpers.assertEqual(bouton(f, "README"), nil, "le fichier sans extension n'est pas proposé")
  return helpers.assertTrue(bouton(f, "externe-sans-ext.txt"), "le fichier du format est proposé")
end))
push(helpers.runTest("formats d'échange : une table est acceptée comme une fonction", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local vrai = def.formats_echange
  def.formats_echange = {
    {
      id = "f5",
      extension = "txt",
      libelle = "Suite de coups"
    }
  }
  ecrire_export("en-table.txt", "c7 c8")
  local liste = Parties.lister_echanges(o)
  helpers.assertEqual(#liste, 1, "la table est bien lue")
  helpers.assertEqual(liste[1].nom, "en-table.txt")
  helpers.assertEqual(liste[1].format.id, "f5")
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  helpers.assertTrue(bouton(d, "Importer…"), "l'entrée d'import reste proposée")
  def.formats_echange = vrai
end))
push(helpers.runTest("importer : un fichier du bon format crée une archive", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  ecrire_export("externe-2026.txt", "c7 c8")
  ecrire_export("externe-2026.pgn", "ceci n'est pas une suite f5")
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, "Importer…")
  local f = dernier()
  helpers.assertTrue(bouton(f, "externe-2026.txt"), "seuls les fichiers du format du jeu sont proposés")
  helpers.assertEqual(bouton(f, "externe-2026.pgn"), nil, "extension inconnue écartée")
  cliquer(f, "externe-2026.txt")
  local liste = Archive.lister("fauxjeu")
  helpers.assertEqual(#liste, 1, "archive créée par l'import")
  return helpers.assertEqual(table.concat(liste[1].partie.coups, ","), "c7,c8")
end))
push(helpers.runTest("importer : contenu illisible -> message d'erreur, aucune archive", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  ecrire_export("mauvais.txt", "c9x c1")
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, "Importer…")
  local f = dernier()
  cliquer(f, "mauvais.txt")
  local m = message_recent("inconnu")
  return helpers.assertEqual(#Archive.lister("fauxjeu"), 0, "aucune archive")
end))
push(helpers.runTest("importer : dossier bg_export absent -> liste d'import vide", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:ouvrir_parties()
  local d = dernier()
  cliquer(d, "Importer…")
  local m = message_recent("Aucun fichier")
  return helpers.assertTrue(m.text ~= nil)
end))
push(helpers.runTest("libelle : date AAAAMMJJ-HHMMSS formatée en AAAA-MM-JJ HH:MM", function()
  local p = Partie.nouvelle({
    jeu = "fauxjeu",
    date = "20260615-093045",
    blancs = "Humain",
    noirs = "Humain",
    resultat = "1-0",
    config = {
      machine = false,
      joueur = 1,
      niveau = 5
    },
    coups = {
      "c1",
      "c2",
      "c3"
    }
  })
  return helpers.assertEqual((Parties.libelle({
    partie = p
  })), "2026-06-15 09:30 · Humain · 1-0 · 3 coups")
end))
push(helpers.runTest("libelle : noms de joueurs affiche « Blancs – Noirs »", function()
  local p = Partie.nouvelle({
    jeu = "fauxjeu",
    date = "20261013-142530",
    blancs = "Paul Morphy",
    noirs = "Duke Karl / Count Isouard",
    resultat = "1-0",
    config = { },
    coups = {
      "c1",
      "c2",
      "c3"
    }
  })
  return helpers.assertEqual((Parties.libelle({
    partie = p
  })), "2026-10-13 14:25 · Paul Morphy – Duke Karl / Count Isouard · 1-0 · 3 coups")
end))
push(helpers.runTest("libelle : machine garde l'affichage du niveau", function()
  local p = Partie.nouvelle({
    jeu = "fauxjeu",
    date = "20261013-142530",
    blancs = "Machine (niveau 4)",
    noirs = "Humain",
    resultat = "*",
    config = {
      machine = true,
      joueur = 2,
      niveau = 4
    },
    coups = {
      "c1"
    }
  })
  return helpers.assertEqual((Parties.libelle({
    partie = p
  })), "2026-10-13 14:25 · Machine (niveau 4) · * · 1 coup")
end))
push(helpers.runTest("libelle : date inconnue affichée telle quelle", function()
  local p = Partie.nouvelle({
    jeu = "fauxjeu",
    date = "13 octobre 2026",
    blancs = "Humain",
    noirs = "Humain",
    resultat = "*",
    config = { },
    coups = {
      "c1"
    }
  })
  return helpers.assertEqual((Parties.libelle({
    partie = p
  })), "13 octobre 2026 · Humain · * · 1 coup")
end))
push(helpers.runTest("libelle : partie sans blancs/noirs ne plante pas", function()
  local p = Partie.nouvelle({
    jeu = "fauxjeu",
    date = "20261013-142530",
    resultat = "1-0",
    config = {
      machine = false,
      joueur = 1,
      niveau = 5
    },
    coups = {
      "c1",
      "c2"
    }
  })
  local libelle = Parties.libelle({
    partie = p
  })
  return helpers.assertTrue(libelle ~= nil and libelle:len() > 0, "le libellé ne doit pas être nil")
end))
push(helpers.runTest("libelle : illisible formate aussi la date du nom de fichier", function()
  local chemin = tostring(BASE) .. "/bg_parties/fauxjeu/20261013-142501.bgp"
  local libelle = Parties.libelle({
    chemin = chemin,
    partie = nil
  })
  return helpers.assertEqual(libelle, "2026-10-13 14:25 · illisible")
end))
push(helpers.runTest("supprimer : confirmation obligatoire, le fichier disparaît", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  local chemin = archiver_faux({
    "c1"
  }, "1-0")
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 1 coup")
  local n = #faux.UIManager.affichages
  cliquer(a, "Supprimer")
  local c = faux.UIManager.affichages[n + 1]
  helpers.assertTrue(c ~= nil, "confirmation affichée")
  helpers.assertTrue(c.modal)
  texte(c, "Supprimer")
  helpers.assertTrue(io.open(chemin, "r") ~= nil, "fichier encore là avant confirmation")
  c.ok_callback()
  helpers.assertEqual(io.open(chemin, "r"), nil, "fichier supprimé")
  helpers.assertEqual(#Archive.lister("fauxjeu"), 0, "liste vidée")
  local d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  return helpers.assertEqual(bouton(d2, "2026-10-13 14:25 · Humain · 1-0 · 1 coup"), nil, "liste rouverte")
end))
push(helpers.runTest("supprimer : annulation -> le fichier reste", function()
  nettoyer_archives()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  horloge(1)
  local chemin = archiver_faux({
    "c1"
  }, "1-0")
  local a = ouvrir_actions(o, "2026-10-13 14:25 · Humain · 1-0 · 1 coup")
  local n = #faux.UIManager.affichages
  cliquer(a, "Supprimer")
  local c = faux.UIManager.affichages[n + 1]
  if c.cancel_callback then
    c.cancel_callback()
  end
  return helpers.assertTrue(io.open(chemin, "r") ~= nil, "fichier intact")
end))
os.execute("rm -rf " .. tostring(BASE))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

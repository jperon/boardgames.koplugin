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
local RAYON_AIDE = floor(U / 8)
local RAYON_HOSHI = floor(U / 12)
local RAYON_PIERRE = floor(.45 * U)
local compteur = {
  aide = 0,
  hoshi = 0,
  pierres = 0
}
local BB = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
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
      if r == RAYON_AIDE then
        compteur.aide = compteur.aide + 1
      end
      if r == RAYON_HOSHI then
        compteur.hoshi = compteur.hoshi + 1
      end
      if r == RAYON_PIERRE then
        compteur.pierres = compteur.pierres + 1
      end
    end
    bb.free = function() end
    return bb
  end
}
package.loaded["ffi/blitbuffer"] = BB
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/widget/textboxwidget"].setText = function() end
local Reglages = require("bg_ouverture").Reglages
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
local Regles = require("bg_regles")
local jeu = require("bg_go")
local Score = require("bg_go_score")
local Go = require("board_games_go")
local def = Go.def
local poser
poser = function(x, y, couleur)
  jeu.plateau[y][x] = couleur
  return true
end
local base_factice
base_factice = function()
  local base = { }
  base.appels = { }
  base.historique = {
    vider = function()
      base.appels.vider = (base.appels.vider or 0) + 1
    end
  }
  base._recalculer = function()
    base.appels.recalculer = (base.appels.recalculer or 0) + 1
  end
  base.init_gestes = function()
    base.appels.gestes = (base.appels.gestes or 0) + 1
  end
  base._maj_barre = function()
    base.appels.barre = (base.appels.barre or 0) + 1
  end
  base.sauver = function()
    base.appels.sauver = (base.appels.sauver or 0) + 1
  end
  base.redessiner = function()
    base.appels.redessiner = (base.appels.redessiner or 0) + 1
  end
  base.jouer_humain = function(fn)
    base.appels.jouer = (base.appels.jouer or 0) + 1, fn()
  end
  return base
end
push(helpers.runTest("go : def minimal conforme au contrat de la base", function()
  helpers.assertEqual(def.nom, "go")
  helpers.assertEqual(def.titre, "Go")
  helpers.assertEqual(def.machine_possible, false, "pas d'IA dans ce lot")
  helpers.assertEqual(def.orientation, nil, "le goban n'est jamais retourne")
  helpers.assertEqual(def.position_ia, nil, "pas de crochet IA dans ce lot")
  helpers.assertEqual(def.appliquer_coup_machine, nil, "pas de crochet IA dans ce lot")
  helpers.assertEqual(def.formats_echange, nil, "pas de format d'echange dans ce lot")
  helpers.assertEqual(def.echelle_analyse, nil, "pas d'analyse dans ce lot")
  helpers.assertTrue(def.cote_humain({ }, "deux joueurs"), "cote_humain vrai")
  return helpers.assertFalse(def.a_la_machine({ }), "a_la_machine faux")
end))
push(helpers.runTest("go : un tap legal pose la pierre", function()
  jeu:commencer(9)
  helpers.assertTrue(def.tap(5, 5))
  helpers.assertEqual(jeu.plateau[5][5], 1, "pierre noire posee")
  helpers.assertEqual(jeu.joueur, 2, "trait au blanc")
  return helpers.assertEqual(def.coups_joues(), 1)
end))
push(helpers.runTest("go : tap sur une case occupee -> refus « occupée »", function()
  jeu:commencer(9)
  def.tap(5, 5)
  def.tap(5, 5)
  local lignes = def.texte_statut()
  local trouvee = false
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    if l:find("occupée", 1, true) then
      trouvee = true
    end
  end
  return helpers.assertTrue(trouvee, "le texte d'etat donne la raison du refus")
end))
push(helpers.runTest("go : tap suicide -> refus « suicide »", function()
  jeu:commencer(9)
  for _, case in ipairs({
    {
      5,
      4
    },
    {
      4,
      5
    },
    {
      6,
      5
    },
    {
      5,
      6
    }
  }) do
    poser(case[1], case[2], 2)
  end
  jeu.joueur = 1
  helpers.assertFalse(def.tap(5, 5, "le suicide est refuse"))
  helpers.assertEqual(jeu.plateau[5][5], 0, "aucune pierre posee")
  local lignes = def.texte_statut()
  local trouvee = false
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    if l:find("Suicide", 1, true) then
      trouvee = true
    end
  end
  return helpers.assertTrue(trouvee, "raison du suicide affichee")
end))
push(helpers.runTest("go : tap ko (superko positionnel) -> refus « ko »", function()
  jeu:commencer(9)
  for _, case in ipairs({
    {
      4,
      4
    },
    {
      6,
      4
    },
    {
      5,
      3
    }
  }) do
    poser(case[1], case[2], 1)
  end
  for _, case in ipairs({
    {
      5,
      4
    },
    {
      4,
      5
    },
    {
      6,
      5
    },
    {
      5,
      6
    }
  }) do
    poser(case[1], case[2], 2)
  end
  jeu.vues[jeu:cle(jeu.plateau)] = true
  jeu.joueur = 1
  helpers.assertTrue(def.tap(5, 5, "la prise est legale"))
  helpers.assertEqual(jeu.plateau[4][5], 0, "la pierre blanche (5,4) est capturee")
  helpers.assertEqual(jeu.captures[1], 1, "une pierre capturee")
  helpers.assertEqual(jeu.joueur, 2, "trait au blanc")
  helpers.assertFalse(def.tap(5, 4, "la reprise immediate est interdite (ko)"))
  helpers.assertEqual(jeu.plateau[4][5], 0, "la pierre n'est pas reposee")
  local lignes = def.texte_statut()
  local trouvee = false
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    if l:find("Ko", 1, true) then
      trouvee = true
    end
  end
  return helpers.assertTrue(trouvee, "raison du ko affichee")
end))
push(helpers.runTest("go : le message de refus disparait au coup suivant", function()
  jeu:commencer(9)
  poser(5, 5, 1)
  def.tap(5, 5)
  local avec = false
  local _list_0 = def.texte_statut()
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    if l:find("occupée", 1, true) then
      avec = true
    end
  end
  helpers.assertTrue(avec, "refus affiche")
  def.tap(1, 1)
  avec = false
  local _list_1 = def.texte_statut()
  for _index_0 = 1, #_list_1 do
    local l = _list_1[_index_0]
    if l:find("occupée", 1, true) then
      avec = true
    end
  end
  return helpers.assertFalse(avec, "plus de message de refus")
end))
push(helpers.runTest("go : le bouton Passer passe par jouer_humain", function()
  jeu:commencer(9)
  local base = base_factice()
  def.action_extra("Passer", base)
  helpers.assertEqual(base.appels.jouer, 1, "mutation enveloppee par la base")
  helpers.assertEqual(jeu.journal[1], "pass", "le passage entre dans le journal")
  helpers.assertEqual(jeu.joueur, 2, "trait au blanc")
  helpers.assertEqual(def.coups_joues(), 0, "un passage n'est pas un coup joue")
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs passe")
end))
push(helpers.runTest("go : Passer est inactif une fois la partie finie", function()
  jeu:commencer(9)
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  helpers.assertTrue(def.est_finie())
  helpers.assertFalse(def.extra_actif("Passer", "bouton grise en fin de partie"))
  def.action_extra("Passer", base)
  return helpers.assertEqual(#jeu.journal, 2, "aucun troisieme passage journalise")
end))
local construire_finale_noirs
construire_finale_noirs = function()
  jeu:commencer(9)
  for x = 1, 9 do
    poser(x, 5, 1)
  end
  for x = 1, 9 do
    for y = 6, 9 do
      poser(x, y, 2)
    end
  end
  return true
end
push(helpers.runTest("go : deux passes -> fin de partie, les noirs gagnent", function()
  construire_finale_noirs()
  local base = base_factice()
  def.action_extra("Passer", base)
  helpers.assertFalse(def.est_finie(), "un seul passage ne finit pas la partie")
  def.action_extra("Passer", base)
  helpers.assertTrue(def.est_finie())
  helpers.assertEqual(def.resultat_partie(), "1-0")
  local lignes = def.texte_statut()
  local trouvee = false
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    if l:find("45", 1, true) and l:find("43,5", 1, true) then
      trouvee = true
    end
  end
  return helpers.assertTrue(trouvee, "score detaille affiche (lignes : " .. tostring(table.concat(lignes, ' / ')) .. ")")
end))
push(helpers.runTest("go : les blancs gagnent aussi (0-1)", function()
  jeu:commencer(9)
  for x = 1, 9 do
    poser(x, 5, 2)
  end
  for x = 1, 9 do
    for y = 6, 9 do
      poser(x, y, 2)
    end
  end
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  helpers.assertTrue(def.est_finie())
  return helpers.assertEqual(def.resultat_partie(), "0-1")
end))
push(helpers.runTest("go : egalite -> 1/2-1/2 (aucun vainqueur)", function()
  construire_finale_noirs()
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  local vrai = Score.score
  Score.score = function(soi, plateau, komi, morts)
    return {
      vainqueur = 0,
      noir = 1,
      blanc = 1
    }
  end
  local resultat = def.resultat_partie()
  Score.score = vrai
  return helpers.assertEqual(resultat, "1/2-1/2")
end))
push(helpers.runTest("go : taps et passages refuses apres la fin", function()
  jeu:commencer(9)
  def.tap(1, 1)
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  helpers.assertTrue(def.est_finie())
  local avant = def.coups_joues()
  helpers.assertFalse(def.tap(5, 5, "plus aucun coup apres la fin"))
  return helpers.assertEqual(def.coups_joues(), avant)
end))
push(helpers.runTest("go : resultat_partie nil tant que la partie n'est pas finie", function()
  jeu:commencer(9)
  return helpers.assertFalse(def.resultat_partie() or false, "nil tant que non finie")
end))
local dessiner
dessiner = function(aide, nuit, u)
  if u == nil then
    u = U
  end
  local bb = BB.new(320, 320)
  compteur.aide, compteur.hoshi, compteur.pierres = 0, 0, 0
  def.dessiner(bb, u, {
    nuit = nuit or false,
    orientation = false,
    u = u,
    aide = aide
  })
  return {
    aide = compteur.aide,
    hoshi = compteur.hoshi,
    pierres = compteur.pierres
  }
end
push(helpers.runTest("go : dessin en 9, 13 et 19, jour et nuit, sans plantage", function()
  local _list_0 = Go.TAILLES
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    jeu:commencer(taille)
    def.tap(1, 1)
    local _list_1 = {
      false,
      true
    }
    for _index_1 = 1, #_list_1 do
      local nuit = _list_1[_index_1]
      local _list_2 = {
        false,
        true
      }
      for _index_2 = 1, #_list_2 do
        local aide = _list_2[_index_2]
        local r = dessiner(aide, nuit)
        helpers.assertEqual(r.hoshi, taille == 9 and 5 or taille == 13 and 5 or 9, tostring(taille) .. "x" .. tostring(taille) .. " : " .. tostring(r.hoshi) .. " hoshi")
        helpers.assertEqual(r.pierres, 1, tostring(taille) .. "x" .. tostring(taille) .. " : une pierre dessinee")
      end
    end
  end
  return true
end))
push(helpers.runTest("go : aide off -> aucun marqueur de coup possible", function()
  jeu:commencer(9)
  local r = dessiner(false, false)
  return helpers.assertEqual(r.aide, 0, "aucun marqueur")
end))
push(helpers.runTest("go : aide on -> un marqueur par intersection legale", function()
  jeu:commencer(9)
  def.tap(5, 5)
  local r = dessiner(true, false)
  local attendus = 0
  for y = 1, 9 do
    for x = 1, 9 do
      if jeu.plateau[y][x] == 0 and jeu:verifier_coup(x, y) then
        attendus = attendus + 1
      end
    end
  end
  helpers.assertTrue(attendus > 0, "des coups legaux existent")
  return helpers.assertEqual(r.aide, attendus + 1, tostring(attendus) .. " coups legaux + la derniere pierre")
end))
push(helpers.runTest("go : le dessin ne modifie pas l'etat", function()
  jeu:commencer(9)
  def.tap(5, 5)
  local avant = jeu:exporter()
  dessiner(true, false)
  dessiner(true, true)
  return helpers.assertEqual(jeu:exporter(), avant, "plateau inchange")
end))
push(helpers.runTest("go : def.colonnes / def.lignes valent 9 par defaut", function()
  helpers.assertEqual(def.colonnes, 9)
  return helpers.assertEqual(def.lignes, 9)
end))
push(helpers.runTest("go : changer de taille repart une partie neuve et redessine", function()
  jeu:commencer(9)
  def.tap(5, 5)
  local base = base_factice()
  Go.appliquer_taille(base, 19)
  helpers.assertEqual(def.colonnes, 19)
  helpers.assertEqual(def.lignes, 19)
  helpers.assertEqual(jeu.taille, 19)
  helpers.assertEqual(jeu.joueur, 1, "les noirs commencent")
  helpers.assertEqual(def.coups_joues(), 0, "partie neuve")
  helpers.assertEqual(jeu.plateau[5][5], 0, "goban vide")
  return helpers.assertTrue(base.appels.recalculer and base.appels.gestes and base.appels.redessiner, "la base a recalcule et redessine")
end))
push(helpers.runTest("go : le bouton Taille cycle 9 -> 13 -> 19 -> 9", function()
  jeu:commencer(9)
  Go.appliquer_taille(base_factice(), 9)
  local base = base_factice()
  def.action_extra("Taille du goban", base)
  helpers.assertEqual(def.colonnes, 13, "9 -> 13")
  def.action_extra("Taille du goban", base)
  helpers.assertEqual(def.colonnes, 19, "13 -> 19")
  def.action_extra("Taille du goban", base)
  return helpers.assertEqual(def.colonnes, 9, "19 -> 9")
end))
push(helpers.runTest("go : changer de taille avec une partie en cours demande confirmation", function()
  jeu:commencer(9)
  def.tap(5, 5)
  local base = base_factice()
  local UIManager = require("ui/uimanager")
  local avant = #UIManager.affichages
  def.action_extra("Taille du goban", base)
  helpers.assertEqual(#UIManager.affichages, avant + 1, "une confirmation est ouverte")
  helpers.assertEqual(def.colonnes, 9, "la taille n'a pas encore change")
  local boite = UIManager.affichages[#UIManager.affichages]
  boite.ok_callback()
  return helpers.assertEqual(def.colonnes, 13, "la confirmation applique la nouvelle taille")
end))
push(helpers.runTest("go : la taille est lue dans les reglages a l'ouverture", function()
  os.remove("./tests/tmp/go.sav")
  Reglages.sauver("go", {
    taille = 13
  })
  jeu:commencer(9)
  helpers.assertEqual(def.charger_sauvegarde(), 13, "taille memorisee employee")
  helpers.assertEqual(def.colonnes, 13)
  return helpers.assertEqual(def.lignes, 13)
end))
push(helpers.runTest("go : une partie reprise impose SA taille", function()
  jeu:commencer(19)
  def.tap(10, 10)
  jeu:sauver()
  Reglages.sauver("go", {
    taille = 9
  })
  def.charger_sauvegarde()
  helpers.assertEqual(def.colonnes, 19, "la partie en cours fait foi")
  helpers.assertEqual(def.coups_joues(), 1, "la partie a bien ete rechargee")
  return os.remove("./tests/tmp/go.sav")
end))
push(helpers.runTest("go : exporter/importer aller-retour conserve tout", function()
  jeu:commencer(9)
  def.tap(5, 5)
  def.tap(4, 4)
  local instantane = def.exporter()
  def.tap(3, 3)
  helpers.assertEqual(def.coups_joues(), 3)
  helpers.assertTrue(def.importer(instantane))
  helpers.assertEqual(def.coups_joues(), 2)
  helpers.assertEqual(def.exporter(), instantane, "import/export idempotents")
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs d6")
end))
push(helpers.runTest("go : rejouer! ∘ coups! = identite (passes compris)", function()
  jeu:commencer(9)
  def.tap(5, 5)
  local base = base_factice()
  def.action_extra("Passer", base)
  def.tap(3, 3)
  local liste
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = def.coups()
    for _index_0 = 1, #_list_0 do
      local nom = _list_0[_index_0]
      _accum_0[_len_0] = nom
      _len_0 = _len_0 + 1
    end
    liste = _accum_0
  end
  local attendu = def.exporter()
  helpers.assertTrue(def.rejouer(liste))
  helpers.assertEqual(table.concat(def.coups(), ","), table.concat(liste, ","))
  helpers.assertEqual(def.exporter(), attendu)
  return helpers.assertFalse(def.rejouer({
    "e5",
    "e5"
  }, "coup illegal detecte"))
end))
push(helpers.runTest("go : passer s'ecrit dans le journal, un coup aussi", function()
  jeu:commencer(9)
  def.tap(5, 5)
  local base = base_factice()
  def.action_extra("Passer", base)
  local liste = def.coups()
  helpers.assertEqual(#liste, 2)
  helpers.assertEqual(liste[1], "e5")
  return helpers.assertEqual(liste[2], "pass")
end))
push(helpers.runTest("go : joueur_au_trait suit le moteur", function()
  jeu:commencer(9)
  helpers.assertEqual(def.joueur_au_trait(), 1, "les noirs commencent")
  def.tap(5, 5)
  return helpers.assertEqual(def.joueur_au_trait(), 2, "trait au blanc")
end))
push(helpers.runTest("go : texte d'etat — trait, goban, captures", function()
  jeu:commencer(13)
  def.tap(7, 7)
  local lignes = table.concat(def.texte_statut(), "\n")
  helpers.assertTrue(lignes:find("blancs jouent", 1, true) ~= nil, "trait aux blancs")
  helpers.assertTrue(lignes:find("13", 1, true) ~= nil, "taille du goban")
  return helpers.assertTrue(lignes:find("Captures : noirs 0, blancs 0", 1, true) ~= nil, "captures")
end))
push(helpers.runTest("go : le texte de regles existe et est substantiel", function()
  local t = Regles.texte("go")
  helpers.assertTrue(type(t) == "string", "texte est une chaine")
  helpers.assertTrue(#t > 400, "texte > 400 caracteres (" .. tostring(#t) .. ")")
  helpers.assertTrue(#t < 2500, "texte < 2500 caracteres (" .. tostring(#t) .. ")")
  helpers.assertTrue(type(Regles.titre("go")) == "string" and #Regles.titre("go") > 0, "titre non vide")
  for ligne in t:gmatch("[^\n]*") do
    helpers.assertTrue(#ligne <= 200, "ligne trop longue : " .. tostring(ligne))
  end
  local _list_0 = {
    "libertés",
    "suicide",
    "Passer",
    "7,5"
  }
  for _index_0 = 1, #_list_0 do
    local sujet = _list_0[_index_0]
    helpers.assertTrue(t:find(sujet, 1, true) ~= nil, "le texte parle de « " .. tostring(sujet) .. " »")
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

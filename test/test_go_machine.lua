local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local UI = require("ui/uimanager")
UI.avancer = function(soi, max)
  if max == nil then
    max = 1000
  end
  local n = 0
  while #UI.planifies > 0 and n < max do
    local f = table.remove(UI.planifies, 1)
    f()
    n = n + 1
  end
  return n
end
UI:avancer()
local vider_ui
vider_ui = function(max)
  if max == nil then
    max = 50
  end
  local n = UI:avancer(max)
  helpers.assertEqual(#UI.planifies, 0, "des taches restent planifiees (boucle ?)")
  return n
end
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
local Historique = require("bg_historique").Historique
local Adversaire = require("adversaire")
local AiGo = require("ai_go")
local jeu = require("bg_go")
local Go = require("board_games_go")
local def = Go.def
local ITERATIONS = 200
local moteur_test = nil
Go.MOD.MOTEUR_TEST = function(position, niveau, horloge)
  return AiGo.moteur(position, niveau, {
    iterations_max = ITERATIONS
  })
end
local poser
poser = function(x, y, couleur)
  jeu.plateau[y][x] = couleur
  return true
end
local copier
copier = function(plateau)
  local c = { }
  for y = 1, #plateau do
    local ligne = { }
    for x = 1, #plateau[y] do
      ligne[x] = plateau[y][x]
    end
    c[y] = ligne
  end
  return c
end
local copier_vues
copier_vues = function(vues)
  local c = { }
  for k in pairs(vues) do
    c[k] = true
  end
  return c
end
local sonde
sonde = function(plateau, vues, joueur)
  return setmetatable({
    plateau = plateau,
    vues = vues,
    joueur = joueur,
    taille = #plateau,
    captures = {
      0,
      0
    }
  }, {
    __index = jeu
  })
end
local base_factice
base_factice = function(cfg)
  local base = setmetatable({
    def = def,
    config = cfg,
    historique = Historique.nouveau(),
    machine_reflechit = false,
    _archive_faite = true,
    appels = { }
  }, {
    __index = Go.Plateau
  })
  local compter
  compter = function(cle)
    base.appels[cle] = (base.appels[cle] or 0) + 1
  end
  local methode
  methode = function(cle)
    return function(soi, ...)
      assert(soi == base, tostring(cle) .. " appelé sans self (appel écrit avec un point ?)")
      compter(cle)
      return true
    end
  end
  base.sauver = methode("sauver")
  base._maj_barre = methode("barre")
  base.redessiner = methode("redessiner")
  base.sauver_config = methode("sauver_config")
  return base
end
local captures = {
  avant = nil
}
local orig_appliquer = def.appliquer_coup_machine
def.appliquer_coup_machine = function(coup, position)
  captures.avant = {
    plateau = copier(jeu.plateau),
    vues = copier_vues(jeu.vues),
    joueur = jeu.joueur,
    journal = #jeu.journal
  }
  captures.coup = coup
  captures.position = position
  return orig_appliquer(coup, position)
end
local coup_legal
coup_legal = function(couleur_attendue)
  local a = captures.avant
  local coup = captures.coup
  if coup == 0 then
    return true, "passe"
  end
  local nom = jeu.journal[#jeu.journal]
  local x, y = jeu:case(nom)
  helpers.assertTrue(x ~= nil, "coup machine dans le journal")
  helpers.assertEqual(jeu.plateau[y][x], couleur_attendue, "pierre de la bonne couleur")
  local s = sonde(a.plateau, a.vues, a.joueur)
  local legal, raison = s:verifier_coup(x, y)
  helpers.assertTrue(legal, "coup machine legal (refuse : " .. tostring(tostring(raison)) .. ")")
  return true
end
push(helpers.runTest("go : def complet pour la machine", function()
  helpers.assertEqual(def.machine_possible, true, "la machine est possible")
  helpers.assertTrue(def.noms_camps[1] == "noirs", "camp 1 = noirs")
  helpers.assertTrue(def.noms_camps[2] == "blancs", "camp 2 = blancs")
  helpers.assertEqual(def.orientation, nil, "le goban n'est jamais retourne")
  return helpers.assertEqual(def.entetes_partie, nil, "en-tetes fournis par la base")
end))
push(helpers.runTest("go : la machine blanche repond par un coup legal", function()
  jeu:commencer(9)
  local base = base_factice({
    machine = true,
    joueur = 1,
    niveau = 1,
    delai = 0
  })
  base:jouer_humain(function()
    return def.tap(4, 4)
  end)
  helpers.assertEqual(#jeu.journal, 1, "le coup humain est journalise")
  vider_ui()
  helpers.assertEqual(#jeu.journal, 2, "la machine a joue une fois")
  coup_legal(2)
  helpers.assertEqual(jeu.joueur, 1, "trait a l'humain apres le coup machine")
  helpers.assertTrue(not base.machine_reflechit, "reflexion terminee")
  local lignes = def.texte_statut()
  return helpers.assertTrue(#lignes > 0, "texte d'etat")
end))
push(helpers.runTest("go : la machine noire ouvre quand l'humain est blanc", function()
  jeu:commencer(9)
  local base = base_factice({
    machine = true,
    joueur = 2,
    niveau = 1,
    delai = 0
  })
  base:tour()
  vider_ui()
  helpers.assertEqual(#jeu.journal, 1, "la machine ouvre la partie")
  coup_legal(1)
  helpers.assertEqual(jeu.joueur, 2, "trait a l'humain blanc")
  base:jouer_humain(function()
    return def.tap(5, 5)
  end)
  vider_ui()
  helpers.assertEqual(#jeu.journal, 3, "puis l'humain repond et la machine rejoue")
  coup_legal(1)
  return helpers.assertEqual(jeu.joueur, 2, "trait a l'humain blanc")
end))
push(helpers.runTest("go : la machine passe quand elle mène", function()
  jeu:commencer(9)
  for x = 1, 9 do
    poser(x, 9, 2)
    poser(x, 8, 2)
  end
  poser(4, 1, 1)
  poser(5, 1, 1)
  jeu:passer()
  helpers.assertEqual(jeu.joueur, 2, "trait a la machine")
  local base = base_factice({
    machine = true,
    joueur = 1,
    niveau = 1,
    delai = 0
  })
  base:tour()
  vider_ui()
  helpers.assertEqual(#jeu.journal, 2, "la machine a passe")
  helpers.assertEqual(jeu.journal[2], "pass", "passe de la machine")
  helpers.assertTrue(def.est_finie(), "deux passages : partie finie")
  base:tour()
  vider_ui()
  helpers.assertEqual(#jeu.journal, 2, "aucun coup apres la fin")
  return helpers.assertTrue(base.machine_reflechit == false, "pas de reflexion lancee")
end))
push(helpers.runTest("go : annulation pendant la reflexion, aucun coup tardif", function()
  jeu:commencer(9)
  local base = base_factice({
    machine = true,
    joueur = 1,
    niveau = 1,
    delai = 0
  })
  base:jouer_humain(function()
    return def.tap(3, 3)
  end)
  helpers.assertTrue(base.machine_reflechit, "la machine reflete")
  base:annuler()
  helpers.assertFalse(base.machine_reflechit, "reflexion annulee")
  helpers.assertEqual(#jeu.journal, 0, "le coup humain est defait")
  vider_ui()
  helpers.assertEqual(#jeu.journal, 0, "aucun coup tardif de la machine")
  helpers.assertEqual(jeu.joueur, 1, "trait au noir")
  return helpers.assertFalse(base.machine_reflechit, "toujours pas de reflexion")
end))
push(helpers.runTest("go : cote_humain et a_la_machine", function()
  jeu:commencer(9)
  local cfg = {
    machine = true,
    joueur = 1
  }
  helpers.assertTrue(def.cote_humain(cfg, "humain noir au trait"))
  helpers.assertFalse(def.a_la_machine(cfg, "ce n'est pas au tour de la machine"))
  jeu.joueur = 2
  helpers.assertFalse(def.cote_humain(cfg, "au tour de la machine : taps bloques"))
  helpers.assertTrue(def.a_la_machine(cfg, "c'est bien au tour de la machine"))
  helpers.assertFalse(def.a_la_machine({
    machine = false,
    joueur = 1
  }, "deux joueurs"))
  jeu:passer()
  jeu:passer()
  helpers.assertFalse(def.cote_humain(cfg, "partie finie : plus de coup humain"))
  return helpers.assertFalse(def.a_la_machine(cfg, "partie finie : pas de coup machine"))
end))
push(helpers.runTest("go : couleur memorisee « blancs » = camp 1 (noirs)", function()
  jeu:commencer(9)
  local base = base_factice({
    machine = true,
    joueur = 2,
    niveau = 1,
    delai = 0,
    aide = { }
  })
  local camp_blancs = base:camp_de_couleur("blancs")
  local camp_noirs = base:camp_de_couleur("noirs")
  helpers.assertEqual(camp_blancs, 1, "« blancs » memorise = camp 1")
  helpers.assertEqual(camp_noirs, 2, "« noirs » memorise = camp 2")
  local noms = base:noms_camps()
  helpers.assertTrue(noms[1] == "noirs" and noms[2] == "blancs", "noms affiches")
  base:ouvrir_reglages()
  local principal = UI.affichages[#UI.affichages]
  local couleur = nil
  local _list_0 = principal.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text:find("Couleur", 1, true) then
        couleur = b
      end
    end
  end
  helpers.assertTrue(couleur ~= nil, "ligne « Couleur : » presente")
  couleur.callback()
  local dialogue = UI.affichages[#UI.affichages]
  helpers.assertEqual(dialogue.buttons[1][1].text, "Noirs", "« Noirs » en premier")
  dialogue.buttons[1][1].callback()
  helpers.assertEqual(base:camp_de_couleur(Reglages.charger("go").couleur), 1, "« Noirs » memorise le camp 1 sous la cle interne « blancs »")
  local cfg = {
    machine = true,
    joueur = base:camp_de_couleur(Reglages.charger("go").couleur)
  }
  helpers.assertEqual(cfg.joueur, 1, "l'humain a le camp 1")
  jeu.joueur = 1
  helpers.assertTrue(def.cote_humain(cfg, "l'humain noir joue"))
  jeu.joueur = 2
  return helpers.assertTrue(def.a_la_machine(cfg, "la machine joue les blancs"))
end))
push(helpers.runTest("go : en-tetes d'archive (humain noir, machine blanc)", function()
  jeu:commencer(9)
  local base = base_factice({
    machine = true,
    joueur = 1,
    niveau = 3
  })
  local entetes = base:entetes_partie()
  helpers.assertEqual(entetes.noirs, "Humain", "les noirs sont humains")
  helpers.assertTrue(entetes.blancs:find("Machine", 1, true, "les blancs sont la machine"))
  helpers.assertTrue(entetes.blancs:find("3", 1, true, "niveau 3 dans l'en-tete"))
  local partie = base:partie_courante()
  helpers.assertEqual(partie.noirs, "Humain", "en-tete indexee par le nom du camp")
  helpers.assertEqual(partie.blancs, entetes.blancs, "idem pour les blancs")
  base.config = {
    machine = false,
    joueur = 1,
    niveau = 3
  }
  local entetes2 = base:entetes_partie()
  helpers.assertEqual(entetes2.noirs, "Humain")
  return helpers.assertEqual(entetes2.blancs, "Humain")
end))
def.appliquer_coup_machine = orig_appliquer
Go.MOD.MOTEUR_TEST = nil
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

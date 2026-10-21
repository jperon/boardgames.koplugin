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
local Analyse = require("bg_analyse")
local AnalyseUi = require("bg_analyse_ui")
local Archive = require("bg_archive")
local FauxUIM = require("test.faux_uimanager")
local ButtonDialog = package.loaded["ui/widget/buttondialog"]
ButtonDialog.setTitle = function(d, titre)
  d.title = titre
  d.mises_a_jour = (d.mises_a_jour or 0) + 1
  return true
end
local concat
concat = table.concat
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local presque
presque = function(a, b, msg, eps)
  if eps == nil then
    eps = 1e-6
  end
  return helpers.assertTrue(math.abs(a - b) < eps, tostring(msg or '') .. " attendu " .. tostring(b) .. ", obtenu " .. tostring(a))
end
local lire
lire = function(chemin)
  local f = io.open(chemin, "r")
  if not (f) then
    return nil
  end
  local t = f:read("*a")
  f:close()
  return t
end
local ecrire
ecrire = function(chemin, contenu)
  local f = io.open(chemin, "w")
  if not (f) then
    return false
  end
  f:write(contenu)
  f:close()
  return true
end
local nb_cles
nb_cles = function(t)
  local n = 0
  for _ in pairs(t) do
    n = n + 1
  end
  return n
end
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
local BASE = "./tests/tmp/analyse_ui"
Archive.data_dir = BASE
local grille = {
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
local trait = 1
local journal = { }
local VALEUR = 3
local releve = {
  materiel = { },
  rejouer = 0
}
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
  trait = 1
  journal = { }
end
remise()
local appliquer
appliquer = function(brut)
  local lettre, num = tostring(brut):match("^(%a)(%d)$")
  local i = tonumber(num)
  if not (i and i >= 1 and i <= 9) then
    return false
  end
  if lettre == "c" then
    if not (grille[i] == 0) then
      return false
    end
    grille[i] = trait
  elseif lettre == "s" then
    if not (grille[i] == trait) then
      return false
    end
    grille[i] = 0
  else
    return false
  end
  journal[#journal + 1] = brut
  trait = 3 - trait
  return true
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
    return tostring(trait) .. ":" .. tostring(concat(grille, '')) .. ":" .. tostring(concat(journal, ';'))
  end,
  importer = function(s)
    local t, cells, moves = s:match("^(%d+):(%d*):?(.*)$")
    trait = tonumber(t)
    for i = 1, 9 do
      grille[i] = tonumber(cells:sub(i, i))
    end
    journal = { }
    for c in (moves or ""):gmatch("[^;]+") do
      journal[#journal + 1] = c
    end
    return true
  end,
  est_finie = function()
    return false
  end,
  coups_joues = function()
    return #journal
  end,
  dessiner = (function() end),
  tap = function(x, y)
    return true
  end,
  texte_statut = function()
    return {
      "statut"
    }
  end,
  cote_humain = function(cfg)
    return trait == (cfg and cfg.joueur or 1)
  end,
  a_la_machine = function(cfg)
    return false
  end,
  position_ia = function()
    return {
      faux = true,
      trait = trait
    }
  end,
  appliquer_coup_machine = function(coup, pos)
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
  rejouer = function(liste, config)
    releve.rejouer = releve.rejouer + 1
    releve.config = config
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
      trait = trait
    }
    remise()
    for _index_0 = 1, #liste do
      local c = liste[_index_0]
      if not (appliquer(c)) then
        grille, journal, trait = avant.grille, avant.journal, avant.trait
        return false
      end
    end
    return true
  end,
  joueur_au_trait = function()
    return trait
  end,
  materiel = function(k, joueur)
    releve.materiel[k] = true
    local total = 0
    for _index_0 = 1, #grille do
      local v = grille[_index_0]
      if v == joueur then
        total = total + VALEUR
      end
    end
    return total
  end,
  echelle_analyse = 31,
  coup_vers_brut = function(coup)
    return coup
  end
}
local Plateau = Bg.BasePlateau.etendre(def)
local SAV = "./tests/tmp/fauxjeu_analyse.sav"
local CSAV = "./tests/tmp/fauxjeu_analyse_config.sav"
local construire
construire = function()
  os.remove(SAV)
  os.remove(CSAV)
  store[Reglages.chemin("fauxjeu")] = { }
  remise()
  local o = Plateau:new({
    parent = nil
  })
  o:appliquer_config({
    machine = false,
    joueur = 1,
    niveau = 5
  }, true)
  return o
end
local PARTIE = {
  jeu = "fauxjeu",
  date = "2026-10-13",
  blancs = "Alice",
  noirs = "Bob",
  resultat = "*",
  chemin = tostring(BASE) .. "/20261013-142501.bgp",
  coups = {
    "c1",
    "c2",
    "c3",
    "c4",
    "s1",
    "c5",
    "c6"
  }
}
local RESULTATS = {
  {
    meilleur = "zz9",
    wp = 0.55,
    second_wp = nil,
    terminale = false
  },
  {
    meilleur = "c8",
    wp = 0.80,
    second_wp = nil,
    terminale = false
  },
  {
    meilleur = "x1",
    wp = 0.35,
    second_wp = nil,
    terminale = false
  },
  {
    meilleur = "c4",
    wp = 0.68,
    second_wp = nil,
    terminale = false
  },
  {
    meilleur = "s1",
    wp = 0.85,
    second_wp = nil,
    terminale = false
  },
  {
    meilleur = "c5",
    wp = 0.50,
    second_wp = 0.30,
    terminale = false
  },
  {
    meilleur = "c9",
    wp = 0.62,
    second_wp = nil,
    terminale = false
  },
  {
    meilleur = nil,
    wp = 0.53,
    second_wp = nil,
    terminale = true
  }
}
local CLASSES_ATTENDUES = "gaffe,occasion_manquee,bon,meilleur,brillant,grand_coup,erreur"
local FauxEval = { }
FauxEval.__index = FauxEval
FauxEval.nouveau = function(resultats)
  return setmetatable({
    resultats = resultats or { },
    appels = 0,
    fermes = 0,
    annules = 0,
    demandes = { },
    attente = { },
    auto = true,
    limite = math.huge,
    planter = false,
    uim = nil
  }, FauxEval)
end
FauxEval.evaluer = function(self, demande, rappel)
  self.appels = self.appels + 1
  self.demandes[#self.demandes + 1] = demande
  if self.planter then
    error("évaluateur en panne")
  end
  local resultat = self.resultats[self.appels]
  if self.auto and self.appels <= self.limite then
    self.uim:scheduleIn(0, function()
      return rappel(resultat)
    end)
  else
    self.attente[#self.attente + 1] = {
      rappel = rappel,
      resultat = resultat
    }
  end
  return true
end
FauxEval.attentes = function(self)
  return #self.attente
end
FauxEval.repondre = function(self)
  local a = table.remove(self.attente, 1)
  if not (a) then
    return false
  end
  a.rappel(a.resultat)
  return true
end
FauxEval.annuler = function(self)
  self.annules = self.annules + 1
  self.attente = { }
  return true
end
FauxEval.fermer = function(self)
  self.fermes = self.fermes + 1
  return true
end
local visionneuse = {
  appels = 0,
  dernier = nil
}
package.loaded["bg_visionneuse"] = {
  ouvrir = function(base, partie, opts)
    visionneuse.appels = visionneuse.appels + 1
    visionneuse.dernier = {
      base = base,
      partie = partie,
      opts = opts
    }
  end
}
local nouvel_uim
nouvel_uim = function()
  local uim = FauxUIM.nouveau()
  uim.dialogues = { }
  uim.fermes = { }
  uim.show = function(_, w)
    uim.dialogues[#uim.dialogues + 1] = w
    return true
  end
  uim.close = function(_, w)
    uim.fermes[#uim.fermes + 1] = w
    return true
  end
  return uim
end
local dernier_dialogue
dernier_dialogue = function(uim)
  return uim.dialogues[#uim.dialogues]
end
local dernier_titre_ferme
dernier_titre_ferme = function(uim)
  local w = uim.fermes[#uim.fermes]
  return w and tostring(w.title) or "aucun"
end
local construire_30
construire_30 = function()
  remise()
  local liste = { }
  while #liste < 30 do
    local ajoute = false
    for i = 1, 9 do
      local _list_0 = {
        "c",
        "s"
      }
      for _index_0 = 1, #_list_0 do
        local lettre = _list_0[_index_0]
        local essai
        do
          local _accum_0 = { }
          local _len_0 = 1
          for _index_1 = 1, #liste do
            local c = liste[_index_1]
            _accum_0[_len_0] = c
            _len_0 = _len_0 + 1
          end
          essai = _accum_0
        end
        essai[#essai + 1] = tostring(lettre) .. tostring(i)
        if def.rejouer(essai) then
          liste = essai
          ajoute = true
          break
        end
      end
      if ajoute then
        break
      end
    end
    helpers.assertTrue(ajoute, "coup légal disponible pour la partie de 30")
  end
  remise()
  return liste
end
local lancer_et_vider
lancer_et_vider = function(base, partie, opts)
  local session = AnalyseUi.lancer(base, partie, opts)
  if not (session) then
    return session
  end
  local uim = opts.uimanager
  local tours = 0
  while not session.fini and tours < 500 do
    if not (uim and uim:pending() > 0) then
      break
    end
    uim:avancer()
    tours = tours + 1
  end
  return session
end
local raz
raz = function()
  os.execute("rm -rf " .. tostring(BASE))
  os.execute("mkdir -p " .. tostring(BASE))
  releve.materiel = { }
  releve.rejouer = 0
  visionneuse.appels = 0
  visionneuse.dernier = nil
end
local classes_de
classes_de = function(annotations)
  return concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #annotations do
      local a = annotations[_index_0]
      _accum_0[_len_0] = a.classe
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), ",")
end
push(helpers.runTest("session complète : 7 coups, classes, points, cache, visionneuse", function()
  raz()
  local base = construire()
  local snap = def.exporter()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local vus = { }
  local fins = { }
  local session = AnalyseUi.lancer(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim,
    progression = function(k, n)
      vus[#vus + 1] = tostring(k) .. "/" .. tostring(n)
    end,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  helpers.assertTrue(session ~= nil, "session créée")
  helpers.assertEqual(ev.appels, 0, "rien n'est évalué avant la boucle")
  helpers.assertEqual(def.exporter(), snap, "la partie n'a pas bougé au lancement")
  local tours = 0
  while not session.fini and tours < 500 do
    if not (uim:pending() > 0) then
      break
    end
    uim:avancer()
    tours = tours + 1
  end
  helpers.assertTrue(session.fini, "session terminée par la boucle (" .. tostring(tours) .. " tours)")
  helpers.assertEqual(session.erreur, nil, "aucune erreur")
  helpers.assertEqual(ev.appels, 8, "8 positions évaluées (position initiale comprise)")
  for i = 1, 8 do
    helpers.assertEqual(ev.demandes[i].k, i - 1, "demande " .. tostring(i) .. " : position k")
    helpers.assertEqual(#ev.demandes[i].coups_uci, i - 1, "demande " .. tostring(i) .. " : préfixe de k coups")
    helpers.assertTrue(ev.demandes[i].position ~= nil, "demande " .. tostring(i) .. " : position_ia fournie")
  end
  helpers.assertEqual(concat(ev.demandes[3].coups_uci, ","), "c1,c2", "préfixe de 2 coups")
  helpers.assertEqual(ev.demandes[8].coups_uci[7], "c6")
  helpers.assertEqual(concat(vus, ","), "0/7,1/7,2/7,3/7,4/7,5/7,6/7,7/7", "progression (k, n)")
  local d = dernier_dialogue(uim)
  helpers.assertTrue(d ~= nil, "un dialogue de progression a été affiché")
  helpers.assertTrue(d.modal, "dialogue modal")
  helpers.assertEqual(d.buttons[1][1].text, "Annuler", "bouton d'annulation")
  helpers.assertTrue((d.title:match("Analyse")), "titre : " .. tostring(d.title))
  helpers.assertEqual(#uim.dialogues, 1, "un seul dialogue créé (" .. tostring(#uim.dialogues) .. ")")
  helpers.assertEqual(#uim.fermes, 1, "refermé une fois (" .. tostring(dernier_titre_ferme(uim)) .. ")")
  local anns = session.resultat.annotations
  helpers.assertEqual(#anns, 7, "une annotation par coup")
  helpers.assertEqual(classes_de(anns), CLASSES_ATTENDUES, "classes des 7 coups")
  presque(anns[1].perte, 0.35, "perte du coup 1")
  presque(anns[3].perte, 0.03, "perte du coup 3")
  presque(anns[7].perte, 0.15, "perte du coup 7")
  helpers.assertEqual(anns[5].meilleur, "s1", "le coup jugé meilleur est cité")
  helpers.assertEqual(anns[5].coup, "s1", "le coup joué est cité")
  helpers.assertEqual(anns[1].wp_avant, 0.55)
  helpers.assertEqual(anns[1].wp_apres, 0.80)
  helpers.assertEqual(nb_cles(releve.materiel), 8, "matériel relevé aux 8 positions")
  local points = session.resultat.points
  helpers.assertEqual(#points, 7, "un point par coup")
  helpers.assertEqual(concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #points do
      local p = points[_index_0]
      _accum_0[_len_0] = tostring(p.k)
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), ","), "1,2,3,4,5,6,7", "indices de point")
  helpers.assertEqual(points[5].classe, "brillant", "classe portée par le point")
  local dom = session.resultat.domination
  helpers.assertEqual(#dom, 8, "une valeur par position")
  presque(dom[1], 0.1, "position 0 (trait 1, wp 0,55)")
  presque(dom[2], -0.6, "position 1 (trait 2, wp 0,80)")
  presque(dom[4], -0.36, "position 3 (trait 2, wp 0,68)")
  presque(dom[5], 0.7, "position 4 (trait 1, wp 0,85)")
  helpers.assertEqual(def.exporter(), snap, "partie en cours intacte")
  helpers.assertEqual(concat(journal, ";"), "", "journal vidé par la restitution")
  helpers.assertEqual(trait, 1, "trait restitué")
  helpers.assertEqual(#fins, 1, "opts.fin appelé une fois")
  helpers.assertTrue(fins[1][1] ~= nil, "résultat transmis")
  helpers.assertEqual(fins[1][2], nil, "pas d'erreur")
  local cache = tostring(PARTIE.chemin) .. ".analyse"
  helpers.assertTrue(lire(cache) ~= nil, "cache écrit à côté de l'archive")
  local sig = lire(tostring(cache) .. ".sig")
  helpers.assertTrue(sig ~= nil, "signature écrite")
  helpers.assertEqual(sig:gsub("%s+$", ""), AnalyseUi.signature(PARTIE.coups), "signature du journal")
  helpers.assertEqual(visionneuse.appels, 1, "visionneuse ouverte une fois")
  local o = visionneuse.dernier.opts
  helpers.assertTrue(o ~= nil and o.analyse ~= nil, "opts.analyse fourni")
  helpers.assertEqual(classes_de(o.analyse.annotations), CLASSES_ATTENDUES, "annotations transmises")
  helpers.assertEqual(#o.analyse.domination, 8, "domination transmise")
  helpers.assertTrue(visionneuse.dernier.base == base, "la base est transmise")
  return helpers.assertEqual(concat(visionneuse.dernier.partie.coups, ","), "c1,c2,c3,c4,s1,c5,c6", "partie transmise")
end))
push(helpers.runTest("cache : relu SANS réévaluation si le journal est le même", function()
  visionneuse.appels = 0
  local base = construire()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local fins = { }
  local session = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  helpers.assertTrue(session.fini)
  helpers.assertEqual(ev.appels, 0, "AUCUNE évaluation : le cache est relu")
  helpers.assertEqual(#session.resultat.annotations, 7, "annotations venues du cache")
  helpers.assertEqual(classes_de(session.resultat.annotations), CLASSES_ATTENDUES)
  helpers.assertEqual(#session.resultat.points, 7, "points recomputés depuis les annotations")
  helpers.assertEqual(#session.resultat.domination, 8, "domination venue du cache")
  helpers.assertEqual(visionneuse.appels, 1, "la visionneuse s'ouvre quand même")
  helpers.assertEqual(#fins, 1, "opts.fin appelé une fois")
  return helpers.assertTrue(fins[1][1] ~= nil)
end))
push(helpers.runTest("cache : invalidé quand la liste des coups change", function()
  raz()
  local base = construire()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(ev.appels, 8, "première passe : 8 évaluations")
  local autre = {
    jeu = "fauxjeu",
    date = "2026-10-13",
    resultat = "*",
    chemin = PARTIE.chemin,
    coups = {
      "c1",
      "c9",
      "c3",
      "c4",
      "s1",
      "c5",
      "c6"
    }
  }
  local base2 = construire()
  local ev2 = FauxEval.nouveau(RESULTATS)
  local uim2 = nouvel_uim()
  ev2.uim = uim2
  local s2 = lancer_et_vider(base2, autre, {
    evaluateur = ev2,
    uimanager = uim2
  })
  helpers.assertEqual(ev2.appels, 8, "analyse refaite : 8 évaluations")
  helpers.assertEqual(s2.resultat.annotations[1].coup, "c1")
  helpers.assertEqual(s2.erreur, nil)
  local relu = Analyse.parser(lire(tostring(PARTIE.chemin) .. ".analyse"))
  helpers.assertEqual(#relu.annotations, 7, "cache réécrit")
  return helpers.assertEqual(lire(tostring(PARTIE.chemin) .. ".analyse.sig"):gsub("%s+$", ""), AnalyseUi.signature(autre.coups), "signature du nouveau journal")
end))
push(helpers.runTest("cache : un fichier illisible ne fait pas échouer l'analyse", function()
  raz()
  ecrire(tostring(PARTIE.chemin) .. ".analyse", "ceci n'est pas une analyse\n")
  ecrire(tostring(PARTIE.chemin) .. ".analyse.sig", AnalyseUi.signature(PARTIE.coups))
  local base = construire()
  local snap = def.exporter()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local session = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(ev.appels, 8, "analyse refaite malgré le cache présent")
  helpers.assertEqual(session.erreur, nil, "aucune erreur remontée")
  helpers.assertEqual(classes_de(session.resultat.annotations), CLASSES_ATTENDUES)
  return helpers.assertEqual(def.exporter(), snap, "partie restituée")
end))
push(helpers.runTest("partie vide : une seule évaluation, aucune annotation", function()
  raz()
  local base = construire()
  local snap = def.exporter()
  local ev = FauxEval.nouveau({
    {
      meilleur = nil,
      wp = 0.5,
      second_wp = nil,
      terminale = false
    }
  })
  local uim = nouvel_uim()
  ev.uim = uim
  local fins = { }
  local vide = {
    jeu = "fauxjeu",
    date = "2026-10-13",
    resultat = "*",
    coups = { }
  }
  local session = lancer_et_vider(base, vide, {
    evaluateur = ev,
    uimanager = uim,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  helpers.assertEqual(ev.appels, 1, "une seule position (k = 0)")
  helpers.assertEqual(ev.demandes[1].k, 0)
  helpers.assertEqual(#ev.demandes[1].coups_uci, 0, "aucun coup dans la demande")
  helpers.assertEqual(#session.resultat.annotations, 0, "aucune annotation")
  helpers.assertEqual(#session.resultat.points, 0, "aucun point")
  helpers.assertEqual(#session.resultat.domination, 1, "la position initiale est évaluée")
  helpers.assertEqual(session.erreur, nil)
  helpers.assertEqual(def.exporter(), snap, "partie restituée")
  helpers.assertEqual(visionneuse.appels, 1, "visionneuse ouverte")
  local en_cours = tostring(BASE) .. "/bg_parties/fauxjeu/en_cours.analyse"
  helpers.assertTrue(lire(en_cours) ~= nil, "cache en_cours écrit : " .. tostring(en_cours))
  local base2 = construire()
  local ev2 = FauxEval.nouveau(RESULTATS)
  local uim2 = nouvel_uim()
  ev2.uim = uim2
  local s2 = lancer_et_vider(base2, vide, {
    evaluateur = ev2,
    uimanager = uim2
  })
  helpers.assertEqual(ev2.appels, 0, "cache de la partie en cours relu sans réévaluation")
  return helpers.assertEqual(#s2.resultat.annotations, 0)
end))
push(helpers.runTest("annulation en cours : partie restituée, évaluateur fermé", function()
  raz()
  local base = construire()
  local snap = def.exporter()
  local ev = FauxEval.nouveau(RESULTATS)
  ev.limite = 2
  local uim = nouvel_uim()
  ev.uim = uim
  local horloge_ms = 0
  local horloge
  horloge = function()
    return horloge_ms
  end
  local fins = { }
  local session = AnalyseUi.lancer(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim,
    horloge = horloge,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  while not session.fini and uim:pending() > 0 do
    horloge_ms = horloge_ms + 1000
    uim:avancer(1)
  end
  helpers.assertFalse(session.fini, "l'analyse attend l'évaluateur")
  helpers.assertEqual(ev.appels, 3, "trois positions demandées")
  helpers.assertEqual(ev:attentes(), 1, "une évaluation en attente")
  local d = dernier_dialogue(uim)
  helpers.assertTrue(d ~= nil, "dialogue de progression affiché")
  helpers.assertTrue(d.title:match("Analyse… 2 / 7"), "progression à jour : " .. tostring(d.title))
  helpers.assertEqual(#uim.dialogues, 1, "un seul dialogue pendant l'attente")
  d.buttons[1][1].callback()
  helpers.assertTrue(session.annule, "session annulée")
  helpers.assertTrue(session.fini, "session terminée")
  helpers.assertEqual(session.resultat, nil, "aucun résultat")
  helpers.assertEqual(ev.fermes, 1, "évaluateur fermé")
  helpers.assertEqual(ev.annules, 1, "évaluation en cours annulée")
  helpers.assertEqual(ev:attentes(), 0, "plus aucune évaluation en attente")
  helpers.assertEqual(#fins, 1, "opts.fin appelé une fois")
  helpers.assertEqual(fins[1][1], nil, "pas de résultat")
  helpers.assertEqual(fins[1][2], nil, "pas d'erreur non plus (annulation)")
  return helpers.assertEqual(def.exporter(), snap, "partie en cours EXACTEMENT restituée")
end))
push(helpers.runTest("dialogue de progression : un seul dialogue, titre rafraîchi au plus une fois par pas", function()
  raz()
  local base = construire()
  local courant = def.exporter()
  local partie30 = {
    jeu = "fauxjeu",
    date = "2026-10-13",
    resultat = "*",
    chemin = tostring(BASE) .. "/30.bgp",
    coups = construire_30()
  }
  local horloge_ms = 0
  local horloge
  horloge = function()
    return horloge_ms
  end
  local ev = FauxEval.nouveau((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _ = 1, 31 do
      _accum_0[_len_0] = {
        meilleur = nil,
        wp = 0.5,
        second_wp = nil,
        terminale = false
      }
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)())
  local uim = nouvel_uim()
  ev.uim = uim
  local session = AnalyseUi.lancer(base, partie30, {
    evaluateur = ev,
    uimanager = uim,
    horloge = horloge
  })
  local tours = 0
  while not session.fini and tours < 5000 do
    horloge_ms = horloge_ms + 50
    if not (uim:pending() > 0) then
      break
    end
    uim:avancer(1)
    tours = tours + 1
  end
  helpers.assertTrue(session.fini, "session terminée")
  helpers.assertEqual(ev.appels, 31, "31 positions évaluées (30 coups + position initiale)")
  helpers.assertEqual(#uim.dialogues, 1, "un seul ButtonDialog créé/affiché (" .. tostring(#uim.dialogues) .. ")")
  helpers.assertEqual(#uim.fermes, 1, "refermé une fois (" .. tostring(#uim.fermes) .. ")")
  local mises_a_jour = uim.dialogues[1].mises_a_jour or 0
  local plafond = 1 + math.ceil(31 * 100 / AnalyseUi.pas_titre_ms)
  helpers.assertTrue(mises_a_jour > 0, "le titre a été rafraîchi au moins une fois")
  helpers.assertTrue(mises_a_jour <= plafond, "titre rafraîchi au plus une fois par " .. tostring(AnalyseUi.pas_titre_ms) .. " ms (" .. tostring(mises_a_jour) .. " mises à jour, plafond " .. tostring(plafond) .. ")")
  helpers.assertTrue(mises_a_jour < 31, "pas une mise à jour par position (" .. tostring(mises_a_jour) .. " pour 31 positions)")
  helpers.assertEqual(def.exporter(), courant, "partie en cours restituée")
  raz()
  local base2 = construire()
  local snap2 = def.exporter()
  local ev2 = FauxEval.nouveau(RESULTATS)
  ev2.limite = 1
  local uim2 = nouvel_uim()
  ev2.uim = uim2
  local session2 = AnalyseUi.lancer(base2, partie30, {
    evaluateur = ev2,
    uimanager = uim2,
    horloge = horloge
  })
  while not session2.fini and uim2:pending() > 0 do
    horloge_ms = horloge_ms + 1000
    uim2:avancer()
  end
  helpers.assertFalse(session2.fini, "la session attend l'évaluateur")
  helpers.assertEqual(#uim2.dialogues, 1, "un seul dialogue affiché")
  local d = dernier_dialogue(uim2)
  helpers.assertTrue(d ~= nil, "dialogue affiché")
  d.buttons[1][1].callback()
  helpers.assertTrue(session2.annule, "session annulée par le bouton du dialogue affiché")
  helpers.assertTrue(session2.fini, "session terminée")
  helpers.assertEqual(#uim2.fermes, 1, "le dialogue affiché est refermé")
  return helpers.assertEqual(def.exporter(), snap2, "partie en cours restituée")
end))
push(helpers.runTest("annulation : une session finie ne se réannule pas", function()
  raz()
  local base = construire()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local session = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertTrue(session.fini)
  ev.fermes = 0
  session:annuler()
  helpers.assertEqual(ev.fermes, 0, "l'évaluateur déjà fermé n'est pas refermé")
  return helpers.assertEqual(session.resultat.annotations[1].classe, "gaffe", "résultat intact")
end))
push(helpers.runTest("exception dans l'évaluateur (evaluer) : partie restituée", function()
  raz()
  local base = construire()
  local snap = def.exporter()
  local ev = FauxEval.nouveau(RESULTATS)
  ev.planter = true
  local uim = nouvel_uim()
  ev.uim = uim
  local fins = { }
  local session = AnalyseUi.lancer(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  uim:avancer()
  helpers.assertTrue(session.fini, "session terminée")
  helpers.assertFalse(session.annule, "ce n'est pas une annulation")
  helpers.assertTrue(session.erreur ~= nil, "erreur mémorisée")
  helpers.assertTrue(session.erreur:match("panne", 1, true), "message lisible : " .. tostring(session.erreur))
  helpers.assertEqual(ev.fermes, 1, "évaluateur fermé")
  helpers.assertEqual(#fins, 1)
  helpers.assertEqual(fins[1][1], nil, "pas de résultat")
  helpers.assertTrue(fins[1][2]:match("panne", 1, true), "erreur transmise")
  helpers.assertEqual(def.exporter(), snap, "partie en cours EXACTEMENT restituée")
  return helpers.assertEqual(visionneuse.appels, 0, "la visionneuse ne s'ouvre pas")
end))
push(helpers.runTest("exception APRÈS le rappel de l'évaluateur : partie restituée", function()
  raz()
  local base = construire()
  local snap = def.exporter()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local fins = { }
  local session = AnalyseUi.lancer(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  session.planifier = function()
    return error("planification impossible")
  end
  uim:avancer()
  helpers.assertTrue(session.fini, "session terminée malgré l'exception")
  helpers.assertTrue(session.erreur ~= nil, "erreur mémorisée")
  helpers.assertTrue(session.erreur:match("planification", 1, true), "message : " .. tostring(session.erreur))
  helpers.assertEqual(ev.fermes, 1, "évaluateur fermé")
  helpers.assertEqual(def.exporter(), snap, "partie en cours EXACTEMENT restituée")
  return helpers.assertEqual(visionneuse.appels, 0, "la visionneuse ne s'ouvre pas")
end))
push(helpers.runTest("coup illégal dans la partie : erreur lisible, partie restituée", function()
  raz()
  local base = construire()
  local snap = def.exporter()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local fins = { }
  local session = lancer_et_vider(base, {
    jeu = "fauxjeu",
    date = "2026-10-13",
    resultat = "*",
    coups = {
      "c1",
      "c1"
    }
  }, {
    evaluateur = ev,
    uimanager = uim,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  helpers.assertTrue(session.fini)
  helpers.assertTrue(session.erreur:match("illégal", 1, true), "message : " .. tostring(session.erreur))
  helpers.assertEqual(ev.appels, 2, "seules les positions 0 et 1 sont évaluées")
  helpers.assertEqual(def.exporter(), snap, "partie en cours intacte")
  return helpers.assertEqual(visionneuse.appels, 0)
end))
push(helpers.runTest("échecs sans binaire Stockfish : nil + message, rien d'ouvert", function()
  raz()
  local Uci = require("bg_uci")
  helpers.assertEqual(Uci.localiser_binaire(), nil, "aucun binaire dans l'environnement de test")
  local base = construire()
  def.nom = "chess"
  local snap = def.exporter()
  local fins = { }
  local session, err = AnalyseUi.lancer(base, PARTIE, {
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  helpers.assertEqual(session, nil, "aucune session")
  helpers.assertTrue(err:match("Stockfish introuvable"), "message : " .. tostring(err))
  helpers.assertEqual(#fins, 1, "opts.fin prévenu")
  helpers.assertEqual(fins[1][2], "Stockfish introuvable")
  helpers.assertEqual(def.exporter(), snap, "partie intacte")
  helpers.assertEqual(visionneuse.appels, 0, "rien d'ouvert")
  def.nom = "fauxjeu"
end))
push(helpers.runTest("évaluateur : une fabrique est appelée, une instance prise telle quelle", function()
  raz()
  local base = construire()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local s1 = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(s1.evals[1].wp, 0.55, "le faux évaluateur a servi")
  local ev3 = FauxEval.nouveau(RESULTATS)
  ev3.uim = uim
  local vus_fabrique = { }
  lancer_et_vider(base, PARTIE, {
    evaluateur = function(b, o)
      vus_fabrique = {
        base = b,
        opts = o
      }
      return ev3
    end,
    uimanager = uim,
    forcer = true
  })
  helpers.assertEqual(ev3.appels, 8, "8 évaluations de plus (forcé, cache ignoré)")
  helpers.assertTrue(vus_fabrique.base == base, "la fabrique reçoit la base")
  return helpers.assertEqual(vus_fabrique.opts.forcer, true, "la fabrique reçoit les options")
end))
push(helpers.runTest("cache ignoré quand opts.forcer est vrai", function()
  raz()
  local base = construire()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(ev.appels, 8)
  local ev2 = FauxEval.nouveau(RESULTATS)
  local uim2 = nouvel_uim()
  ev2.uim = uim2
  lancer_et_vider(base, PARTIE, {
    evaluateur = ev2,
    uimanager = uim2,
    forcer = true
  })
  return helpers.assertEqual(ev2.appels, 8, "le cache est ignoré")
end))
local FauxFond = { }
FauxFond.__index = FauxFond
FauxFond.nouveau = function(evals, traits, materiaux, complet)
  return setmetatable({
    appels = 0,
    evals = evals or { },
    traits = traits or { },
    materiaux = materiaux or { },
    complet = complet or false
  }, FauxFond)
end
FauxFond.evals_pour = function(self, coups)
  self.appels = self.appels + 1
  return {
    evals = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.evals
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = e
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    traits = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.traits
      for _index_0 = 1, #_list_0 do
        local t = _list_0[_index_0]
        _accum_0[_len_0] = t
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    materiaux = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.materiaux
      for _index_0 = 1, #_list_0 do
        local m = _list_0[_index_0]
        _accum_0[_len_0] = m
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    complet = self.complet
  }
end
local TRAITS8 = {
  1,
  2,
  1,
  2,
  1,
  2,
  1,
  2
}
local MATERIAUX8 = {
  {
    0,
    0
  },
  {
    3,
    0
  },
  {
    3,
    3
  },
  {
    6,
    3
  },
  {
    6,
    6
  },
  {
    3,
    6
  },
  {
    3,
    9
  },
  {
    6,
    9
  }
}
push(helpers.runTest("fond complet : aucune évaluation, aucun rejeu, annotations, cache, visionneuse", function()
  raz()
  local base = construire()
  helpers.assertTrue(def.rejouer(PARTIE.coups), "partie en cours = PARTIE")
  local courant = def.exporter()
  releve.rejouer = 0
  releve.materiel = { }
  local fond = FauxFond.nouveau(RESULTATS, TRAITS8, MATERIAUX8, true)
  base.fond = fond
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local vus = { }
  local fins = { }
  local session = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim,
    progression = function(k, n)
      vus[#vus + 1] = tostring(k) .. "/" .. tostring(n)
    end,
    fin = function(r, e)
      fins[#fins + 1] = {
        r,
        e
      }
    end
  })
  helpers.assertTrue(session.fini, "session terminée immédiatement")
  helpers.assertEqual(session.erreur, nil, "aucune erreur")
  helpers.assertEqual(fond.appels, 1, "le Fond est interrogé une fois")
  helpers.assertEqual(ev.appels, 0, "AUCUNE évaluation")
  helpers.assertEqual(ev.fermes, 0, "aucun évaluateur démarré")
  helpers.assertEqual(releve.rejouer, 0, "AUCUN rejeu")
  helpers.assertEqual(nb_cles(releve.materiel), 0, "crochet materiel jamais appelé")
  helpers.assertEqual(#vus, 0, "aucune progression rapportée")
  helpers.assertEqual(#uim.dialogues, 0, "AUCUN dialogue de progression")
  local anns = session.resultat.annotations
  helpers.assertEqual(#anns, 7, "une annotation par coup")
  helpers.assertEqual(classes_de(anns), CLASSES_ATTENDUES, "annotations du Fond")
  helpers.assertEqual(anns[5].classe, "brillant", "brillant d'après le matériel du Fond")
  helpers.assertEqual(anns[5].meilleur, "s1")
  presque(anns[1].perte, 0.35, "perte du coup 1")
  presque(anns[3].perte, 0.03, "perte du coup 3")
  helpers.assertEqual(anns[1].wp_avant, 0.55)
  helpers.assertEqual(anns[1].wp_apres, 0.80)
  local points = session.resultat.points
  helpers.assertEqual(#points, 7, "un point par coup")
  helpers.assertEqual(points[5].classe, "brillant", "classe portée par le point")
  local dom = session.resultat.domination
  helpers.assertEqual(#dom, 8, "une valeur par position")
  presque(dom[1], 0.1, "position 0 (trait 1, wp 0,55)")
  presque(dom[2], -0.6, "position 1 (trait 2, wp 0,80)")
  presque(dom[5], 0.7, "position 4 (trait 1, wp 0,85)")
  helpers.assertEqual(#session.evals, 8, "8 évaluations recopiées du Fond")
  helpers.assertEqual(#fins, 1, "opts.fin appelé une fois")
  helpers.assertTrue(fins[1][1] ~= nil, "résultat transmis")
  helpers.assertEqual(fins[1][2], nil, "pas d'erreur")
  helpers.assertEqual(def.exporter(), courant, "partie en cours intacte")
  helpers.assertEqual(trait, 2, "trait de la partie en cours")
  helpers.assertTrue(lire(tostring(PARTIE.chemin) .. ".analyse") ~= nil, "cache écrit")
  helpers.assertEqual(lire(tostring(PARTIE.chemin) .. ".analyse.sig"):gsub("%s+$", ""), AnalyseUi.signature(PARTIE.coups), "signature du journal")
  helpers.assertEqual(visionneuse.appels, 1, "visionneuse ouverte")
  helpers.assertEqual(classes_de(visionneuse.dernier.opts.analyse.annotations), CLASSES_ATTENDUES)
  return helpers.assertEqual(#visionneuse.dernier.opts.analyse.domination, 8, "domination transmise")
end))
push(helpers.runTest("fond partiel : seules les positions manquantes sont rejouées et évaluées", function()
  raz()
  local base = construire()
  helpers.assertTrue(def.rejouer(PARTIE.coups), "partie en cours = PARTIE")
  local courant = def.exporter()
  releve.rejouer = 0
  local fond = FauxFond.nouveau((function()
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 3 do
      _accum_0[_len_0] = RESULTATS[i]
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), (function()
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 3 do
      _accum_0[_len_0] = TRAITS8[i]
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), (function()
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 3 do
      _accum_0[_len_0] = MATERIAUX8[i]
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), false)
  base.fond = fond
  local ev = FauxEval.nouveau((function()
    local _accum_0 = { }
    local _len_0 = 1
    for i = 4, 8 do
      _accum_0[_len_0] = RESULTATS[i]
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)())
  local uim = nouvel_uim()
  ev.uim = uim
  local session = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertTrue(session.fini, "session terminée")
  helpers.assertEqual(session.erreur, nil, "aucune erreur")
  helpers.assertEqual(ev.appels, 5, "seules les positions 3..7 sont évaluées")
  for i = 1, 5 do
    helpers.assertEqual(ev.demandes[i].k, i + 2, "demande " .. tostring(i) .. " : position manquante")
  end
  helpers.assertEqual(releve.rejouer, 5, "seuls les préfixes manquants sont rejoués")
  helpers.assertEqual(def.exporter(), courant, "partie en cours intacte après la session")
  raz()
  local base2 = construire()
  local ev2 = FauxEval.nouveau(RESULTATS)
  local uim2 = nouvel_uim()
  ev2.uim = uim2
  local reference = lancer_et_vider(base2, PARTIE, {
    evaluateur = ev2,
    uimanager = uim2
  })
  helpers.assertEqual(ev2.appels, 8, "référence : analyse complète")
  local a, b = session.resultat.annotations, reference.resultat.annotations
  helpers.assertEqual(#a, #b, "autant d'annotations")
  for i = 1, #a do
    helpers.assertEqual(a[i].classe, b[i].classe, "annotation " .. tostring(i) .. " : classe")
    helpers.assertEqual(a[i].coup, b[i].coup, "annotation " .. tostring(i) .. " : coup")
    helpers.assertEqual(a[i].meilleur, b[i].meilleur, "annotation " .. tostring(i) .. " : meilleur")
    presque(a[i].perte, b[i].perte, "annotation " .. tostring(i) .. " : perte")
    presque(a[i].wp_avant, b[i].wp_avant, "annotation " .. tostring(i) .. " : wp_avant")
    presque(a[i].wp_apres, b[i].wp_apres, "annotation " .. tostring(i) .. " : wp_apres")
  end
  helpers.assertEqual(#session.resultat.points, #reference.resultat.points, "mêmes points")
  local dom = session.resultat.domination
  helpers.assertEqual(#dom, #reference.resultat.domination, "même domination")
  for i = 1, #dom do
    presque(dom[i], reference.resultat.domination[i], "domination " .. tostring(i))
  end
  helpers.assertTrue(lire(tostring(PARTIE.chemin) .. ".analyse") ~= nil, "cache écrit")
  helpers.assertEqual(lire(tostring(PARTIE.chemin) .. ".analyse.sig"):gsub("%s+$", ""), AnalyseUi.signature(PARTIE.coups), "signature du journal")
  return helpers.assertEqual(visionneuse.appels, 1, "visionneuse ouverte")
end))
push(helpers.runTest("fond ignoré : les coups analysés ne sont pas le journal courant", function()
  raz()
  local base = construire()
  helpers.assertTrue(def.rejouer(PARTIE.coups), "partie en cours = PARTIE")
  releve.rejouer = 0
  local fond = FauxFond.nouveau(RESULTATS, TRAITS8, MATERIAUX8, true)
  base.fond = fond
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local autre = {
    jeu = "fauxjeu",
    date = "2026-10-13",
    resultat = "*",
    chemin = PARTIE.chemin,
    coups = {
      "c1",
      "c2",
      "c3",
      "c4",
      "s1",
      "c5",
      "c9"
    }
  }
  local session = lancer_et_vider(base, autre, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(fond.appels, 0, "le Fond n'est même pas interrogé")
  helpers.assertEqual(ev.appels, 8, "analyse complète, comme sans Fond")
  helpers.assertEqual(releve.rejouer, 8, "chaque position est rejouée")
  helpers.assertEqual(session.erreur, nil)
  helpers.assertEqual(#session.resultat.annotations, 7, "analyse complète malgré le Fond")
  return helpers.assertEqual(session.resultat.annotations[7].coup, "c9")
end))
push(helpers.runTest("base.fond nil : comportement inchangé", function()
  raz()
  local base = construire()
  helpers.assertTrue(def.rejouer(PARTIE.coups), "partie en cours = PARTIE")
  local courant = def.exporter()
  releve.rejouer = 0
  base.fond = nil
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local session = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(ev.appels, 8, "analyse complète")
  helpers.assertEqual(releve.rejouer, 8, "chaque position est rejouée")
  helpers.assertEqual(session.erreur, nil)
  helpers.assertEqual(classes_de(session.resultat.annotations), CLASSES_ATTENDUES)
  return helpers.assertEqual(def.exporter(), courant, "partie en cours intacte")
end))
push(helpers.runTest("fond inutilisable : ignoré, sans planter l'analyse", function()
  raz()
  local base = construire()
  helpers.assertTrue(def.rejouer(PARTIE.coups), "partie en cours = PARTIE")
  releve.rejouer = 0
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  base.fond = { }
  local s1 = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(ev.appels, 8, "sans evals_pour : analyse complète")
  helpers.assertEqual(s1.erreur, nil)
  raz()
  local base2 = construire()
  local ev2 = FauxEval.nouveau(RESULTATS)
  local uim2 = nouvel_uim()
  ev2.uim = uim2
  base2.fond = {
    evals_pour = function()
      return error("fond en panne")
    end
  }
  local s2 = lancer_et_vider(base2, PARTIE, {
    evaluateur = ev2,
    uimanager = uim2
  })
  helpers.assertEqual(ev2.appels, 8, "evals_pour en panne : analyse complète")
  helpers.assertEqual(s2.erreur, nil, "aucune erreur remontée")
  return helpers.assertEqual(classes_de(s2.resultat.annotations), CLASSES_ATTENDUES)
end))
push(helpers.runTest("fond complet : traits et matériel du Fond transmis", function()
  raz()
  local base = construire()
  helpers.assertTrue(def.rejouer(PARTIE.coups), "partie en cours = PARTIE")
  releve.rejouer = 0
  releve.materiel = { }
  local traits
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _ = 1, 8 do
      _accum_0[_len_0] = 2
      _len_0 = _len_0 + 1
    end
    traits = _accum_0
  end
  local materiaux = {
    {
      0,
      0
    },
    {
      0,
      0
    },
    {
      0,
      0
    },
    {
      0,
      0
    },
    {
      0,
      6
    },
    {
      0,
      0
    },
    {
      0,
      3
    },
    {
      0,
      0
    }
  }
  local fond = FauxFond.nouveau(RESULTATS, traits, materiaux, true)
  base.fond = fond
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local session = lancer_et_vider(base, PARTIE, {
    evaluateur = ev,
    uimanager = uim
  })
  helpers.assertEqual(ev.appels, 0, "aucune évaluation")
  helpers.assertEqual(releve.rejouer, 0, "aucun rejeu")
  helpers.assertEqual(session.erreur, nil)
  helpers.assertEqual(session.resultat.annotations[5].classe, "brillant", "brillant d'après le matériel du Fond (j2, sacrifice de 3)")
  local dom = session.resultat.domination
  presque(dom[1], -0.1, "trait 2 à la position 0 (wp 0,55) : domination inversée")
  presque(dom[2], -0.6, "trait 2 à la position 1 (wp 0,80)")
  return presque(dom[5], -0.7, "trait 2 à la position 4 (wp 0,85)")
end))
push(helpers.runTest("évaluateur par défaut : EvalSearch des crochets du jeu (en mémoire)", function()
  raz()
  local vrai = package.loaded["bg_eval_search"]
  local recu = nil
  package.loaded["bg_eval_search"] = {
    nouveau = function(opts)
      recu = opts
      local e = FauxEval.nouveau(RESULTATS)
      e.uim = opts.uimanager
      return e
    end
  }
  local base = construire()
  local uim = nouvel_uim()
  local session = lancer_et_vider(base, PARTIE, {
    uimanager = uim,
    deporte = false
  })
  helpers.assertEqual(recu.echelle, 31, "échelle du def (echelle_analyse)")
  helpers.assertEqual(recu.profondeur, 4, "profondeur par défaut")
  helpers.assertTrue(recu.coup_vers_brut == def.coup_vers_brut, "crochet coup_vers_brut du def")
  helpers.assertTrue(recu.uimanager == uim, "uimanager transmis à l'évaluateur")
  helpers.assertEqual(classes_de(session.resultat.annotations), CLASSES_ATTENDUES)
  def.profondeur_analyse = 2
  raz()
  local base2 = construire()
  local uim2 = nouvel_uim()
  lancer_et_vider(base2, PARTIE, {
    uimanager = uim2,
    forcer = true,
    deporte = false
  })
  helpers.assertEqual(recu.profondeur, 2, "profondeur du def (profondeur_analyse)")
  def.profondeur_analyse = nil
  package.loaded["bg_eval_search"] = vrai
end))
push(helpers.runTest("évaluateur par défaut : DÉPORTÉ dans un processus fils", function()
  raz()
  local vrai = package.loaded["bg_eval_search"]
  local recu = nil
  package.loaded["bg_eval_search"] = {
    nouveau = function(opts)
      recu = opts
      local e = FauxEval.nouveau(RESULTATS)
      e.uim = opts.uimanager
      return e
    end
  }
  local base = construire()
  local uim = nouvel_uim()
  local ev, err = AnalyseUi.creer_evaluateur(base, {
    uimanager = uim
  })
  helpers.assertTrue(ev ~= nil, "évaluateur créé (" .. tostring(tostring(err)) .. ")")
  helpers.assertEqual(recu, nil, "aucun évaluateur construit dans le processus du père")
  helpers.assertTrue(type(ev.evaluer) == "function", "evaluer")
  helpers.assertTrue(type(ev.annuler) == "function", "annuler")
  helpers.assertTrue(type(ev.fermer) == "function", "fermer")
  pcall((function()
    return ev:fermer()
  end))
  package.loaded["bg_eval_search"] = vrai
end))
local EvalParPosition = { }
EvalParPosition.__index = EvalParPosition
EvalParPosition.nouveau = function(ordonnanceur, resultats)
  return setmetatable({
    uim = ordonnanceur,
    resultats = resultats,
    appels = 0
  }, EvalParPosition)
end
EvalParPosition.evaluer = function(self, demande, rappel)
  self.appels = self.appels + 1
  local r = self.resultats[demande.k + 1]
  self.uim:scheduleIn(0, function()
    return rappel(r)
  end)
  return true
end
EvalParPosition.annuler = function()
  return true
end
EvalParPosition.fermer = function()
  return true
end
local vider_fils
vider_fils = function(session, uim, budget_s)
  if budget_s == nil then
    budget_s = 60
  end
  local fin = os.clock() + budget_s
  while not session.fini and uim:pending() > 0 and os.clock() < fin do
    uim:avancer()
  end
  return session
end
push(helpers.runTest("déport : la session évalue dans un PROCESSUS FILS", function()
  raz()
  local base = construire()
  def.evaluateur_analyse = function(opts)
    return EvalParPosition.nouveau(opts.uimanager, RESULTATS)
  end
  local uim = nouvel_uim()
  local session = AnalyseUi.lancer(base, PARTIE, {
    uimanager = uim
  })
  helpers.assertTrue(session ~= nil, "session créée")
  vider_fils(session, uim)
  def.evaluateur_analyse = nil
  helpers.assertEqual(session.erreur, nil, "aucune erreur (" .. tostring(tostring(session.erreur)) .. ")")
  helpers.assertTrue(session.fini, "session terminée")
  helpers.assertEqual(classes_de(session.resultat.annotations), CLASSES_ATTENDUES, "classes rendues par les processus fils")
  presque(session.resultat.domination[1], 0.1, "domination à la position 0 (trait 1, wp 0,55)")
  helpers.assertEqual(releve.rejouer, 8, "8 rejeux dans le processus de l'interface")
  return helpers.assertEqual(visionneuse.appels, 1, "visionneuse ouverte avec les annotations")
end))
os.execute("rm -rf " .. tostring(BASE))
push(helpers.runTest("rejeu : la config de la partie archivée est transmise à rejouer", function()
  raz()
  local base = construire()
  local ev = FauxEval.nouveau(RESULTATS)
  local uim = nouvel_uim()
  ev.uim = uim
  local partie
  do
    local _tbl_0 = { }
    for k, v in pairs(PARTIE) do
      _tbl_0[k] = v
    end
    partie = _tbl_0
  end
  partie.config = {
    relief = "carte-de-l-archive"
  }
  releve.config = nil
  lancer_et_vider(base, partie, {
    evaluateur = ev,
    uimanager = uim,
    forcer = true
  })
  helpers.assertTrue(releve.rejouer > 0, "la session a rejoué")
  return helpers.assertTrue(releve.config ~= nil and releve.config.relief == "carte-de-l-archive", "config transmise")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

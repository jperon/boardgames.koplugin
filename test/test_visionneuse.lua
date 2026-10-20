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
local Disposition = require("bg_disposition").Disposition
local Courbe = require("bg_courbe")
local REPERTOIRE_TEST = (debug.getinfo(1, "S")).source:match("^@?(.*)/") or "."
local chemin_absolu
chemin_absolu = function(chemin)
  if chemin:sub(1, 1) ~= "/" then
    local p = io.popen("pwd")
    if p then
      local ici = p:read("*l")
      p:close()
      if ici and ici ~= "" then
        chemin = tostring(ici) .. "/" .. tostring(chemin)
      end
    end
  end
  local morceaux = { }
  local _list_0
  do
    local _accum_0 = { }
    local _len_0 = 1
    for x in chemin:gmatch("[^/]+") do
      _accum_0[_len_0] = x
      _len_0 = _len_0 + 1
    end
    _list_0 = _accum_0
  end
  for _index_0 = 1, #_list_0 do
    local m = _list_0[_index_0]
    if m == ".." then
      if #morceaux > 0 then
        morceaux[#morceaux] = nil
      end
    elseif m ~= "." then
      morceaux[#morceaux + 1] = m
    end
  end
  return "/" .. table.concat(morceaux, "/")
end
local RACINE_KOREADER = chemin_absolu(os.getenv("KOREADER_ROOT") or tostring(REPERTOIRE_TEST) .. "/../../..")
local ICONES_MDLIGHT = tostring(RACINE_KOREADER) .. "/resources/icons/mdlight"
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
local SAV = "./tests/tmp/vision.sav"
local CSAV = "./tests/tmp/vision_config.sav"
local grille = { }
local trait = 1
local journal = { }
local dessins = { }
local nouvelle
nouvelle = function()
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
nouvelle()
local def = {
  nom = "vision",
  titre = "Jeu de vision",
  colonnes = 3,
  lignes = 3,
  taille_min_icone = 40,
  machine_possible = false,
  nouvelle_partie_humaine = function()
    return nouvelle()
  end,
  exporter = function()
    return tostring(trait) .. ":" .. tostring(table.concat(grille, '')) .. ":" .. tostring(table.concat(journal, '|'))
  end,
  importer = function(s)
    local t, g, j = s:match("^(%d+):(%d*):?(.*)$")
    trait = tonumber(t)
    for i = 1, 9 do
      grille[i] = tonumber(g:sub(i, i))
    end
    journal = { }
    for c in (j or ""):gmatch("[^|]+") do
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
  dessiner = function(bb, u, ctx)
    dessins[#dessins + 1] = {
      u = u,
      ctx = ctx
    }
  end,
  tap = function(x, y)
    return true
  end,
  texte_statut = function()
    return {
      "statut"
    }
  end,
  cote_humain = function(cfg)
    return true
  end,
  a_la_machine = function(cfg)
    return false
  end,
  position_ia = function()
    return { }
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
  rejouer = function(liste)
    nouvelle()
    for _index_0 = 1, #liste do
      local c = liste[_index_0]
      local i = tonumber((tostring(c):match("^c(%d)$" or "")))
      if not i or grille[i] ~= 0 then
        return false
      end
      grille[i] = trait
      trait = 3 - trait
      journal[#journal + 1] = c
    end
    return true
  end,
  noter_dernier = function()
    if #journal == 0 then
      return nil
    end
    return "Dernier coup : " .. tostring(#journal % 2 == 1 and 'blancs' or 'noirs') .. " " .. tostring(journal[#journal])
  end
}
local Plateau = Bg.BasePlateau.etendre(def)
local construire_base
construire_base = function()
  os.remove(SAV)
  os.remove(CSAV)
  nouvelle()
  local o = Plateau:new({
    parent = nil
  })
  o:appliquer_config({
    machine = false,
    joueur = 1,
    niveau = 5
  }, true)
  local _list_0 = {
    "c1",
    "c5",
    "c2"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    def.rejouer({
      c
    })
  end
  local compteur = {
    n = 0
  }
  local vrai_redessiner = o.redessiner
  o.redessiner = function(self)
    compteur.n = compteur.n + 1
    return vrai_redessiner(self)
  end
  return o, compteur
end
local PARTIE = {
  jeu = "vision",
  date = "2026-10-13",
  blancs = "Alice",
  noirs = "Machine",
  resultat = "*",
  coups = {
    "c1",
    "c5",
    "c9"
  }
}
local Visionneuse = require("bg_visionneuse").Visionneuse
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local ouvrir
ouvrir = function(base, partie, opts)
  local copie = {
    jeu = partie.jeu,
    date = partie.date,
    blancs = partie.blancs,
    noirs = partie.noirs,
    resultat = partie.resultat,
    coups = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = partie.coups
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    config = partie.config
  }
  return Visionneuse.ouvrir(base, copie, opts)
end
local taper
taper = function(v, action)
  local _list_0 = v.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    if b.action == action then
      v:onTap(nil, {
        pos = {
          x = b.rect.x + 1,
          y = b.rect.y + 1
        }
      })
      return true
    end
  end
  return error("bouton " .. tostring(action) .. " absent de la barre")
end
local actif
actif = function(v, action)
  local _list_0 = v.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    if b.action == action then
      return b.actif
    end
  end
  return nil
end
local lignes
lignes = function(v)
  local l = { }
  for s in (v:statut()):gmatch("[^\n]+") do
    l[#l + 1] = s
  end
  if v:entete() ~= "" and l[#l] == v:entete() then
    table.insert(l, 1, table.remove(l))
  end
  return l
end
local dernier
dernier = function()
  return faux.UIManager.affichages[#faux.UIManager.affichages]
end
local cliquer
cliquer = function(dialogue, texte)
  local _list_0 = (dialogue.buttons or { })
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == texte then
        b.callback()
        return b
      end
    end
  end
  return error("bouton introuvable : " .. tostring(texte))
end
local n_boutons
n_boutons = function(dialogue)
  local n = 0
  local _list_0 = (dialogue.buttons or { })
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local _ = ligne[_index_1]
      n = n + 1
    end
  end
  return n
end
push(helpers.runTest("ouverture : widget modal plein écran, 5 boutons, aucun dialogue", function()
  local base = construire_base()
  dessins = { }
  faux.UIManager.affichages = { }
  local v = ouvrir(base, PARTIE)
  helpers.assertTrue(v, "widget construit")
  helpers.assertTrue(v.modal, "visionneuse modale")
  helpers.assertEqual(#v.barre.boutons, 5, "cinq boutons de navigation")
  local actions
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = v.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      _accum_0[_len_0] = b.action
      _len_0 = _len_0 + 1
    end
    actions = _accum_0
  end
  helpers.assertEqual(table.concat(actions, ","), "debut,precedent,suivant,fin,fermer", "ordre de la barre")
  helpers.assertEqual(#faux.UIManager.affichages, 1, "affichée une seule fois")
  helpers.assertTrue(faux.UIManager.affichages[1] == v, "affichée par UIManager")
  local noms
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = v.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      _accum_0[_len_0] = b.nom
      _len_0 = _len_0 + 1
    end
    noms = _accum_0
  end
  helpers.assertEqual(noms[1], "Début")
  helpers.assertEqual(noms[5], "Fermer")
  local _list_0 = v.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    helpers.assertTrue(b.icone:match("^[%w._-]+$"), "nom d'icône simple : " .. tostring(b.icone))
  end
end))
push(helpers.runTest("ouverture : même taille de case et même marge que le plateau", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  helpers.assertEqual(v.disposition.plateau.u, base.disposition.plateau.u, "même côté de case")
  helpers.assertEqual(v.marge, base.marge, "même marge")
  return helpers.assertEqual(v.taille_min_icone, base.taille_min_icone, "même taille minimale d'icône")
end))
push(helpers.runTest("ouverture : affiche la position initiale (coup 0)", function()
  local base = construire_base()
  dessins = { }
  local v = ouvrir(base, PARTIE)
  helpers.assertEqual(v.k, 0, "on s'ouvre au début de la partie archivée")
  helpers.assertEqual(#journal, 0, "jeu remis à la position initiale")
  helpers.assertEqual(table.concat(grille, ""), "000000000", "grille vide")
  local l = lignes(v)
  helpers.assertEqual(l[#l], "Position initiale (0 / 3)")
  helpers.assertTrue(l[1]:match("2026%-10%-13"), "date de la partie en tête : " .. tostring(l[1]))
  helpers.assertTrue(l[1]:match("Alice"), "noms des joueurs")
  helpers.assertTrue(l[1]:match("Machine"))
  return helpers.assertEqual(#dessins, 1, "plateau dessiné à l'ouverture")
end))
push(helpers.runTest("statut : l'en-tête de partie est la DERNIÈRE ligne", function()
  local base = construire_base()
  dessins = { }
  local v = ouvrir(base, PARTIE)
  local brutes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for s in (v:statut()):gmatch("[^\n]+") do
      _accum_0[_len_0] = s
      _len_0 = _len_0 + 1
    end
    brutes = _accum_0
  end
  helpers.assertEqual(brutes[1], "Position initiale (0 / 3)")
  return helpers.assertTrue(brutes[#brutes]:match("Alice"), "en-tête de partie en dernière ligne : " .. tostring(brutes[#brutes]))
end))
push(helpers.runTest("navigation : suivant / précédent, bornes et boutons inactifs", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  helpers.assertFalse(actif(v, "precedent"), "« précédent » inactif au début")
  helpers.assertFalse(actif(v, "debut"), "« début » inactif au début")
  helpers.assertTrue(actif(v, "suivant"), "« suivant » actif")
  helpers.assertTrue(actif(v, "fin"), "« fin » actif")
  taper(v, "precedent")
  helpers.assertEqual(v.k, 0, "borne basse respectée")
  taper(v, "debut")
  helpers.assertEqual(v.k, 0)
  for i = 1, 3 do
    taper(v, "suivant")
  end
  helpers.assertEqual(v.k, 3, "au bout de la partie")
  helpers.assertFalse(actif(v, "suivant"), "« suivant » inactif à la fin")
  helpers.assertFalse(actif(v, "fin"), "« fin » inactif à la fin")
  helpers.assertTrue(actif(v, "precedent"))
  taper(v, "suivant")
  helpers.assertEqual(v.k, 3, "borne haute respectée")
  taper(v, "precedent")
  helpers.assertEqual(v.k, 2, "un pas en arrière")
  helpers.assertEqual(#journal, 2, "rejeu depuis le début, pas cumulatif")
  taper(v, "fin")
  helpers.assertEqual(v.k, 3, "retour à la fin")
  taper(v, "debut")
  return helpers.assertEqual(v.k, 0, "retour au début")
end))
push(helpers.runTest("navigation : le dessin utilise def.dessiner et la taille de case", function()
  local base = construire_base()
  dessins = { }
  local v = ouvrir(base, PARTIE)
  taper(v, "suivant")
  helpers.assertTrue(#dessins >= 2, "redessiné après navigation")
  local d = dessins[#dessins]
  helpers.assertEqual(d.u, base.disposition.plateau.u, "même u que le plateau")
  return helpers.assertEqual(d.ctx.u, base.disposition.plateau.u, "ctx.u cohérent")
end))
push(helpers.runTest("état : « Coup k / N : camp coup », du texte réel du jeu", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  taper(v, "suivant")
  local l = lignes(v)
  helpers.assertEqual(l[#l], "Coup 1 / 3 : blancs c1", "premier coup, camp des blancs")
  taper(v, "suivant")
  helpers.assertEqual((lignes(v))[#(lignes(v))], "Coup 2 / 3 : noirs c5", "deuxième coup, camp des noirs")
  taper(v, "suivant")
  return helpers.assertEqual((lignes(v))[#(lignes(v))], "Coup 3 / 3 : blancs c9", "troisième coup")
end))
push(helpers.runTest("état : annotation opts.annotations (k) affichée", function()
  local base = construire_base()
  local vues = { }
  local v = ouvrir(base, PARTIE, {
    annotations = function(k)
      if #vues == 0 or vues[#vues] ~= k then
        vues[#vues + 1] = k
      end
      if k == 2 then
        return {
          texte = "Noirs développe un pion",
          classe = "pitfall"
        }
      else
        return {
          texte = "",
          classe = ""
        }
      end
    end
  })
  helpers.assertEqual((lignes(v))[#(lignes(v))], "Position initiale (0 / 3)", "pas d'annotation vide")
  taper(v, "suivant")
  taper(v, "suivant")
  local l = lignes(v)
  helpers.assertEqual(l[#l], "Noirs développe un pion", "annotation affichée sous le coup")
  helpers.assertEqual(l[#l - 1], "Coup 2 / 3 : noirs c5", "le coup reste au-dessus")
  return helpers.assertEqual(table.concat(vues, ","), "0,1,2", "annotation demandée pour chaque position visitée")
end))
push(helpers.runTest("partie vide : ouverture propre, ni coup ni annotation cassante", function()
  local base = construire_base()
  dessins = { }
  local v = ouvrir(base, {
    jeu = "vision",
    resultat = "1-0",
    coups = { }
  }, {
    annotations = function()
      return nil
    end
  })
  helpers.assertEqual(v.k, 0, "aucun coup")
  helpers.assertEqual(v.n, 0, "liste vide")
  helpers.assertEqual((lignes(v))[#(lignes(v))], "Position initiale (0 / 0)")
  helpers.assertFalse(actif(v, "suivant"), "« suivant » inactif")
  helpers.assertFalse(actif(v, "fin"), "« fin » inactif")
  taper(v, "suivant")
  helpers.assertEqual(v.k, 0, "reste en place")
  v:fermer()
  return helpers.assertEqual(def.exporter(), base.def.exporter(), "partie en cours intacte")
end))
push(helpers.runTest("coup illégal dans l'archive : message et arrêt propre", function()
  local base = construire_base()
  local snap = def.exporter()
  dessins = { }
  local v = ouvrir(base, {
    jeu = "vision",
    date = "2026-10-13",
    resultat = "*",
    coups = {
      "c1",
      "c5",
      "c1"
    }
  })
  helpers.assertEqual(v.k, 0)
  taper(v, "suivant")
  helpers.assertEqual(v.k, 1, "le premier coup passe")
  taper(v, "suivant")
  local avant = #dessins
  taper(v, "suivant")
  helpers.assertEqual(v.k, 2, "le coup illégal n'avance pas")
  helpers.assertEqual(#dessins, avant, "aucun redessin : l'image reste celle du coup valide")
  helpers.assertTrue(v.erreur, "erreur mémorisée")
  local l = lignes(v)
  helpers.assertTrue(l[#l]:match("Coup n°3"), "message lisible : " .. tostring(l[#l]))
  helpers.assertTrue(l[#l]:match("c1"), "le coup fautif est cité")
  helpers.assertEqual(#journal, 2, "position du dernier coup valide conservée")
  helpers.assertEqual(table.concat(grille, ""), "100020000")
  taper(v, "debut")
  helpers.assertEqual(v.k, 0)
  helpers.assertEqual(#journal, 0, "retour à la position initiale")
  v:fermer()
  return helpers.assertEqual(def.exporter(), snap, "partie en cours restaurée")
end))
push(helpers.runTest("fermeture : la partie en cours est EXACTEMENT restituée", function()
  local base, redessins = construire_base()
  local snap = def.exporter()
  local v = ouvrir(base, PARTIE)
  taper(v, "suivant")
  taper(v, "suivant")
  helpers.assertNotEqual(def.exporter(), snap, "la visionneuse a modifié le jeu")
  faux.UIManager.fermetures = { }
  v:fermer()
  helpers.assertEqual(def.exporter(), snap, "def.exporter! identique après fermeture")
  helpers.assertEqual(faux.UIManager.fermetures[1], v, "widget fermé par UIManager")
  return helpers.assertTrue(redessins.n >= 1, "le plateau du jeu a été redessiné")
end))
push(helpers.runTest("fermeture par UIManager (onCloseWidget) : même restitution", function()
  local base = construire_base()
  local snap = def.exporter()
  local v = ouvrir(base, PARTIE)
  taper(v, "fin")
  v:onCloseWidget()
  helpers.assertEqual(def.exporter(), snap, "partie en cours restituée")
  v:onCloseWidget()
  v:fermer()
  return helpers.assertEqual(def.exporter(), snap, "toujours restituée")
end))
push(helpers.runTest("apuis longs : nom du bouton affiché", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  faux.UIManager.affichages = { }
  local b = v.barre.boutons[3]
  v:onHold(nil, {
    pos = {
      x = b.rect.x + 1,
      y = b.rect.y + 1
    }
  })
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(d.text, "Coup suivant")
  return helpers.assertTrue(d.modal)
end))
push(helpers.runTest("tap sur le plateau : sans effet (aucune interaction de jeu)", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  dessins = { }
  local p = v.disposition.plateau
  v:onTap(nil, {
    pos = {
      x = p.x + 1,
      y = p.y + 1
    }
  })
  helpers.assertEqual(v.k, 0, "aucun coup joué depuis le plateau")
  helpers.assertEqual(#journal, 0, "le jeu n'a pas bougé")
  return helpers.assertEqual(#dessins, 0, "aucun redessin")
end))
push(helpers.runTest("zones tactiles : un tap et un appui long par bouton, aucun sur le plateau", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  helpers.assertEqual(#v.ges_events.Tap, 5)
  helpers.assertEqual(#v.ges_events.Hold, 5)
  local vus = { }
  local _list_0 = v.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    vus[tostring(b.rect.x) .. "," .. tostring(b.rect.y) .. "," .. tostring(b.rect.w) .. "," .. tostring(b.rect.h)] = true
  end
  local n = 0
  for _ in pairs(vus) do
    n = n + 1
  end
  helpers.assertEqual(n, 5, "rectangles distincts")
  local _list_1 = v.barre.boutons
  for _index_0 = 1, #_list_1 do
    local b = _list_1[_index_0]
    helpers.assertEqual(b.rect.w, b.rect.h, "bouton carré")
  end
end))
push(helpers.runTest("la partie reçue n'est pas modifiée par la navigation", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  taper(v, "fin")
  helpers.assertEqual(table.concat(PARTIE.coups, ","), "c1,c5,c9", "liste de la partie intacte")
  return helpers.assertEqual(v.n, 3)
end))
push(helpers.runTest("jeu sans def.rejouer : message lisible, pas de plantage", function()
  local base = construire_base()
  local snap = def.exporter()
  local vrai_rejouer = def.rejouer
  def.rejouer = nil
  local v = ouvrir(base, PARTIE)
  helpers.assertTrue(v.erreur, "erreur signalée")
  local l = lignes(v)
  helpers.assertTrue(l[#l]:match("indisponible"), "message lisible : " .. tostring(l[#l]))
  helpers.assertEqual(v.k, 0, "aucun coup alloué")
  taper(v, "suivant")
  helpers.assertEqual(v.k, 0, "aucun coup alloué")
  def.rejouer = vrai_rejouer
  v:fermer()
  return helpers.assertEqual(def.exporter(), snap, "partie en cours restaurée")
end))
push(helpers.runTest("taille d'écran : une visionneuse ouverte en paysage suit la nouvelle taille", function()
  faux.fixer_taille(600, 800)
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  local p1 = v.disposition.plateau
  faux.fixer_taille(1000, 500)
  local base2 = construire_base()
  local v2 = ouvrir(base2, PARTIE)
  helpers.assertEqual(v2.width, 1000, "nouvelle largeur lue")
  helpers.assertEqual(v2.height, 500, "nouvelle hauteur lue")
  helpers.assertNotEqual(v2.disposition.plateau.w, p1.w, "le plateau suit la nouvelle largeur")
  local _list_0 = v2.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    helpers.assertTrue(b.rect.x < 1000 and b.rect.y < 500, "bouton " .. tostring(b.nom) .. " dans le nouvel écran")
  end
  v2:fermer()
  return faux.fixer_taille(600, 800)
end))
push(helpers.runTest("onSetRotationMode : la visionneuse déjà ouverte recalcule sa disposition", function()
  faux.fixer_taille(600, 800)
  local base = construire_base()
  local v = ouvrir(base, PARTIE)
  local avant = v.disposition.plateau
  dessins = { }
  faux.fixer_taille(1000, 500)
  v:onSetRotationMode(1)
  helpers.assertEqual(v.width, 1000, "largeur relue sur l'événement")
  helpers.assertEqual(v.height, 500, "hauteur relue sur l'événement")
  helpers.assertNotEqual(v.disposition.plateau.w, avant.w, "disposition recalculée")
  helpers.assertEqual(v.bb:getWidth(), v.disposition.plateau.w, "tampon redimensionné")
  helpers.assertEqual(#v.ges_events.Tap, 5, "zones tactiles reconstruites")
  helpers.assertTrue(#dessins > 0, "plateau redessiné")
  v:fermer()
  return faux.fixer_taille(600, 800)
end))
local PARTIE6 = {
  jeu = "vision",
  date = "2026-10-13",
  blancs = "Alice",
  noirs = "Beto",
  resultat = "*",
  coups = {
    "c1",
    "c5",
    "c2",
    "c3",
    "c7",
    "c9"
  }
}
local ANNOTATIONS6 = {
  {
    k = 0,
    coup = "c1",
    meilleur = "c1",
    perte = 0.0,
    classe = "brillant",
    wp_avant = 0.62,
    wp_apres = 0.38
  },
  {
    k = 1,
    coup = "c5",
    meilleur = "c7",
    perte = 0.85,
    classe = "gaffe",
    wp_avant = 0.70,
    wp_apres = 0.55
  },
  {
    k = 2,
    coup = "c2",
    meilleur = "c7",
    perte = 0.012,
    classe = "excellent",
    wp_avant = 0.50,
    wp_apres = 0.488
  },
  {
    k = 3,
    coup = "c3",
    meilleur = "c3",
    perte = 0.0,
    classe = "meilleur",
    wp_avant = 0.30,
    wp_apres = 0.70
  },
  {
    k = 4,
    coup = "c7",
    meilleur = "c7",
    perte = 0.0,
    classe = "occasion_manquee",
    wp_avant = 0.90,
    wp_apres = 0.95
  },
  {
    k = 5,
    coup = "c9",
    meilleur = "c9",
    perte = 0.0,
    classe = "grand_coup",
    wp_avant = 0.50,
    wp_apres = 0.45
  }
}
local DOMINATION6 = {
  0.24,
  0.40,
  0.02,
  -0.60,
  0.90,
  0.80,
  0.30
}
local ANALYSE6 = {
  annotations = ANNOTATIONS6,
  domination = DOMINATION6
}
local CLASSES_FR = {
  brillant = "brillant",
  grand_coup = "grand coup",
  meilleur = "meilleur coup",
  excellent = "excellent",
  bon = "bon coup",
  imprecision = "imprécision",
  erreur = "erreur",
  gaffe = "gaffe",
  occasion_manquee = "occasion manquée"
}
local libelle_attendu
libelle_attendu = function(a)
  local n = string.format("%.2f", a.perte):gsub("%.", ",")
  local signe = n == "0,00" and "" or "−"
  local t = tostring(CLASSES_FR[a.classe]) .. " (" .. tostring(signe) .. tostring(n) .. ")"
  if a.meilleur and a.meilleur ~= a.coup then
    t = tostring(t) .. " — meilleur : " .. tostring(a.meilleur)
  end
  return t
end
push(helpers.runTest("analyse : la ligne d'état affiche la classe FRANÇAISE du coup k", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE6, {
    analyse = ANALYSE6
  })
  helpers.assertEqual((lignes(v))[#(lignes(v))], "Position initiale (0 / 6)", "aucune annotation au coup 0")
  local attendus = {
    "brillant (0,00)",
    "gaffe (−0,85) — meilleur : c7",
    "excellent (−0,01) — meilleur : c7",
    "meilleur coup (0,00)",
    "occasion manquée (0,00)",
    "grand coup (0,00)"
  }
  for i = 1, 6 do
    taper(v, "suivant")
    local l = lignes(v)
    helpers.assertEqual(l[#l], attendus[i], "classe du coup " .. tostring(i))
    helpers.assertTrue(l[#l - 1]:match("^Coup " .. tostring(i) .. " / 6", 1, true) ~= nil, "ligne du coup " .. tostring(i) .. " au-dessus : " .. tostring(l[#l - 1]))
  end
  return helpers.assertTrue((ANNOTATIONS6[2].meilleur ~= ANNOTATIONS6[2].coup), "le cas de test doit différer")
end))
push(helpers.runTest("perte : (0,00) sans signe quand elle s'annule, (−0,12) sinon", function()
  local M = require("bg_visionneuse")
  local a0 = {
    coup = "c1",
    meilleur = "c1",
    perte = 0,
    classe = "excellent"
  }
  helpers.assertEqual(M.libelle_annotation(a0), "excellent (0,00)", "perte 0 -> (0,00)")
  local a001 = {
    coup = "c1",
    meilleur = "c1",
    perte = 0.001,
    classe = "excellent"
  }
  helpers.assertEqual(M.libelle_annotation(a001), "excellent (0,00)", "perte 0.001 -> (0,00)")
  local a12 = {
    coup = "c1",
    meilleur = "c2",
    perte = 0.12,
    classe = "excellent"
  }
  return helpers.assertEqual(M.libelle_annotation(a12), "excellent (−0,12) — meilleur : c2", "perte 0.12 -> (−0,12)")
end))
push(helpers.runTest("analyse : 7 boutons (« Courbe » et « Critiques » ajoutés)", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE6, {
    analyse = ANALYSE6
  })
  helpers.assertEqual(#v.barre.boutons, 7, "cinq boutons de navigation + deux d'analyse")
  local actions
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = v.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      _accum_0[_len_0] = b.action
      _len_0 = _len_0 + 1
    end
    actions = _accum_0
  end
  helpers.assertEqual(table.concat(actions, ","), "debut,precedent,suivant,fin,courbe,critiques,fermer", "ordre de la barre")
  local aides = { }
  local _list_0 = v.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    aides[b.action] = b.nom
  end
  helpers.assertEqual(aides.courbe, "Courbe")
  helpers.assertEqual(aides.critiques, "Critiques")
  local _list_1 = v.barre.boutons
  for _index_0 = 1, #_list_1 do
    local b = _list_1[_index_0]
    helpers.assertTrue(b.icone:match("^[%w._-]+$"), "nom d'icône simple : " .. tostring(b.icone))
  end
  local absentes = { }
  local _list_2 = v.barre.boutons
  for _index_0 = 1, #_list_2 do
    local _continue_0 = false
    repeat
      local b = _list_2[_index_0]
      if not (b.action == "courbe" or b.action == "critiques") then
        _continue_0 = true
        break
      end
      local f = io.open(tostring(ICONES_MDLIGHT) .. "/" .. tostring(b.icone) .. ".svg", "r")
      if f then
        f:close()
      else
        absentes[#absentes + 1] = b.icone
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  if #absentes > 0 then
    print("(icônes stock absentes de " .. tostring(ICONES_MDLIGHT) .. " : " .. tostring(table.concat(absentes, ", ")) .. " — contrôle sauté ; définir KOREADER_ROOT si le checkout KOReader est ailleurs)")
    return nil
  end
  return nil
end))
push(helpers.runTest("analyse : nb_boutons = 7 passé à Disposition.calculer", function()
  local base = construire_base()
  local sans = ouvrir(base, PARTIE6)
  local avec = ouvrir(base, PARTIE6, {
    analyse = ANALYSE6
  })
  helpers.assertEqual(#sans.barre.boutons, 5, "sans analyse : cinq boutons")
  for i, b in ipairs(avec.barre.boutons) do
    local r = Disposition.bouton_rect(avec.disposition, i)
    helpers.assertEqual(b.rect.x, r.x, "bouton " .. tostring(b.action) .. " : rect de la disposition à 7 boutons")
    helpers.assertEqual(b.rect.w, r.w)
  end
  return helpers.assertEqual(avec.disposition.plateau.u, base.disposition.plateau.u, "même côté de case")
end))
push(helpers.runTest("courbe : écran plein écran, tap = saut à la position k puis fermeture", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE6, {
    analyse = ANALYSE6
  })
  helpers.assertEqual(v.k, 0)
  faux.UIManager.affichages = { }
  faux.UIManager.fermetures = { }
  taper(v, "courbe")
  local e = dernier()
  helpers.assertTrue(e.modal, "écran modal (au-dessus de la visionneuse)")
  local largeur = e.bb:getWidth()
  local hauteur = e.bb:getHeight()
  helpers.assertEqual(largeur, v.disposition.plateau.w, "tampon de la taille du plateau")
  helpers.assertEqual(hauteur, v.disposition.plateau.h, "tampon de la taille du plateau")
  for _ = 1, 4 do
    taper(v, "suivant")
  end
  helpers.assertEqual(v.k, 4, "position courante k = 4")
  faux.UIManager.affichages = { }
  faux.UIManager.fermetures = { }
  taper(v, "courbe")
  e = dernier()
  for j = 0, 5 do
    local x = Courbe.x_depuis_case(j, largeur, #DOMINATION6)
    e:onTap(nil, {
      pos = {
        x = x,
        y = math.floor(hauteur / 2)
      }
    })
    helpers.assertEqual(faux.UIManager.fermetures[1], e, "écran refermé")
    helpers.assertEqual(#faux.UIManager.fermetures, 1, "refermé une seule fois")
    faux.UIManager.fermetures = { }
    helpers.assertEqual(v.k, j + 1, "saut à la position " .. tostring(j + 1))
    local l = lignes(v)
    helpers.assertTrue(l[#l - 1]:match("^Coup " .. tostring(j + 1) .. " / 6", 1, true) ~= nil, "état après saut : " .. tostring(l[#l - 1]))
    local a = ANNOTATIONS6[j + 1]
    helpers.assertEqual(l[#l], libelle_attendu(a), "annotation du coup " .. tostring(j + 1))
  end
  local k_avant = v.k
  faux.UIManager.fermetures = { }
  e:onTap(nil, {
    pos = {
      x = -5,
      y = -5
    }
  })
  helpers.assertEqual(faux.UIManager.fermetures[1], e, "hors courbe : l'écran se referme")
  helpers.assertEqual(v.k, k_avant, "hors courbe : pas de saut")
  helpers.assertTrue(e.ges_events and e.ges_events.Tap ~= nil, "zone de tap enregistrée sur tout l'écran")
  helpers.assertTrue(e.key_events and e.key_events.Close ~= nil, "touche Retour enregistrée")
  faux.UIManager.fermetures = { }
  e:onClose()
  return helpers.assertEqual(faux.UIManager.fermetures[1], e, "onClose referme l'écran")
end))
push(helpers.runTest("critiques : liste paginée (12 max) — 14 critiques → 12 + « … 2 autres »", function()
  local base = construire_base()
  local annotations = { }
  for i = 1, 14 do
    annotations[#annotations + 1] = {
      k = i - 1,
      coup = "c" .. tostring((i - 1) % 6 + 1),
      meilleur = "c9",
      perte = 0.5,
      classe = "gaffe",
      wp_avant = 0.6,
      wp_apres = 0.1
    }
  end
  local analyse = {
    annotations = annotations,
    domination = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for _ = 1, 14 do
        _accum_0[_len_0] = 0.5
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)()
  }
  local v = ouvrir(base, PARTIE6, {
    analyse = analyse,
    points = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for i = 1, 14 do
        _accum_0[_len_0] = {
          k = i - 1,
          classe = "gaffe"
        }
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)()
  })
  faux.UIManager.affichages = { }
  taper(v, "critiques")
  local d = dernier()
  helpers.assertTrue(d.modal, "liste modale (au-dessus de la visionneuse)")
  helpers.assertEqual(n_boutons(d), 13, "12 critiques + l'indication des autres")
  local textes = { }
  local _list_0 = d.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      textes[#textes + 1] = b.text
    end
  end
  helpers.assertEqual(textes[1], "1. blancs — gaffe — c1", "ligne lisible (" .. tostring(textes[1]) .. ")")
  return helpers.assertEqual(textes[13], "… 2 autres", "indication des autres critiques")
end))
push(helpers.runTest("critiques : 12 critiques + 2 non-critiques → 12 lignes, pas d’indication", function()
  local base = construire_base()
  local annotations = { }
  for i = 1, 14 do
    annotations[#annotations + 1] = {
      k = i - 1,
      coup = "c" .. tostring((i - 1) % 6 + 1),
      meilleur = "c9",
      perte = 0.5,
      classe = (function()
        if i > 12 then
          return "excellent"
        else
          return "gaffe"
        end
      end)(),
      wp_avant = 0.6,
      wp_apres = 0.1
    }
  end
  local analyse = {
    annotations = annotations,
    domination = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for _ = 1, 14 do
        _accum_0[_len_0] = 0.5
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)()
  }
  local v = ouvrir(base, PARTIE6, {
    analyse = analyse
  })
  faux.UIManager.affichages = { }
  taper(v, "critiques")
  local d = dernier()
  helpers.assertEqual(n_boutons(d), 12, "12 critiques seulement, pas d'indication")
  local textes = { }
  local _list_0 = d.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      textes[#textes + 1] = b.text
    end
  end
  for _, t in ipairs(textes) do
    helpers.assertEqual(t:find("excellent", 1, true), nil, "pas de coup non critique : " .. tostring(t))
    helpers.assertEqual(t:find("… ", 1, true), nil, "pas de ligne « autres »")
  end
  return helpers.assertEqual(textes[1], "1. blancs — gaffe — c1", "première ligne")
end))
push(helpers.runTest("critiques : un tap saute à la position concernée", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE6, {
    analyse = ANALYSE6
  })
  faux.UIManager.affichages = { }
  faux.UIManager.fermetures = { }
  taper(v, "critiques")
  local d = dernier()
  local textes
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = d.buttons
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      for _index_1 = 1, #ligne do
        local b = ligne[_index_1]
        _accum_0[_len_0] = b.text
        _len_0 = _len_0 + 1
      end
    end
    textes = _accum_0
  end
  helpers.assertEqual(table.concat(textes, " | "), "1. blancs — brillant — c1 | 2. noirs — gaffe — c5 | 5. blancs — occasion manquée — c7 | 6. noirs — grand coup — c9", "toutes les lignes")
  cliquer(d, "2. noirs — gaffe — c5")
  helpers.assertEqual(v.k, 2, "saut à la position 2")
  helpers.assertEqual(faux.UIManager.fermetures[1], d, "liste refermée")
  local l = lignes(v)
  helpers.assertEqual(l[#l], libelle_attendu(ANNOTATIONS6[2]), "annotation de la position 2")
  return helpers.assertTrue(l[#l - 1]:match("^Coup 2 / 6 : noirs", 1, true) ~= nil, "ligne du coup : " .. tostring(l[#l - 1]))
end))
push(helpers.runTest("analyse : points absents -> dérivés des annotations", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE6, {
    analyse = {
      annotations = ANNOTATIONS6,
      domination = DOMINATION6
    }
  })
  local points = { }
  for _index_0 = 1, #ANNOTATIONS6 do
    local a = ANNOTATIONS6[_index_0]
    points[#points + 1] = a.classe
  end
  helpers.assertEqual(table.concat(points, ","), "brillant,gaffe,excellent,meilleur,occasion_manquee,grand_coup", "données de test")
  faux.UIManager.affichages = { }
  taper(v, "courbe")
  return helpers.assertTrue(#faux.UIManager.affichages == 1, "écran ouvert sans points")
end))
push(helpers.runTest("analyse : la partie en cours est restituée à la fermeture", function()
  local base = construire_base()
  local snap = def.exporter()
  local v = ouvrir(base, PARTIE6, {
    analyse = ANALYSE6
  })
  taper(v, "courbe")
  local e = dernier()
  local x = Courbe.x_depuis_case(4, e.bb:getWidth(), #DOMINATION6)
  e:onTap(nil, {
    pos = {
      x = x,
      y = 10
    }
  })
  helpers.assertEqual(v.k, 5, "saut par la courbe")
  taper(v, "critiques")
  local d = dernier()
  cliquer(d, "5. blancs — occasion manquée — c7")
  helpers.assertEqual(v.k, 5, "saut par la liste des critiques")
  v:fermer()
  helpers.assertEqual(def.exporter(), snap, "def.exporter! identique après fermeture")
  helpers.assertEqual(#journal, 1, "la partie en cours est restituée (1 coup : c2)")
  return helpers.assertEqual(def.exporter(), snap, "état du jeu identique après navigation")
end))
push(helpers.runTest("sans analyse : 5 boutons et état inchangé", function()
  local base = construire_base()
  local v = ouvrir(base, PARTIE6)
  helpers.assertEqual(#v.barre.boutons, 5, "cinq boutons seulement")
  local actions
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = v.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      _accum_0[_len_0] = b.action
      _len_0 = _len_0 + 1
    end
    actions = _accum_0
  end
  helpers.assertEqual(table.concat(actions, ","), "debut,precedent,suivant,fin,fermer", "barre d'origine")
  taper(v, "fin")
  local l = lignes(v)
  helpers.assertEqual(l[#l], "Coup 6 / 6 : noirs c9", "état sans annotation")
  faux.UIManager.affichages = { }
  taper(v, "suivant")
  return helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun écran d'analyse ouvert")
end))
push(helpers.runTest("contrat du module : ouvrir exposé comme fonction, Visionneuse présent", function()
  local M = require("bg_visionneuse")
  helpers.assertTrue(type(M.ouvrir) == "function", "require(...).ouvrir est une fonction")
  helpers.assertTrue(type(M.Visionneuse) == "table", ".Visionneuse existe toujours")
  return helpers.assertTrue(M.Visionneuse.ouvrir == M.ouvrir, "ouvrir pointe sur Visionneuse.ouvrir")
end))
push(helpers.runTest("rejeu : la config de la partie ARCHIVEE est passee a def.rejouer", function()
  local base = construire_base()
  local config = {
    terrain = "Everest",
    graine = 4242,
    relief = string.rep("0123456789abcdef", 10)
  }
  local vrai_rejouer = def.rejouer
  local appels = { }
  def.rejouer = function(liste, cfg)
    appels[#appels + 1] = {
      liste = liste,
      config = cfg
    }
    return vrai_rejouer(liste)
  end
  local v = ouvrir(base, {
    jeu = "vision",
    date = "2026-10-13",
    resultat = "*",
    coups = {
      "c1",
      "c5"
    },
    config = config
  })
  helpers.assertTrue(#appels >= 1, "def.rejouer appele a l'ouverture")
  dernier = appels[#appels]
  helpers.assertTrue(type(dernier.config) == "table", "le second argument est une table")
  helpers.assertEqual(dernier.config.terrain, "Everest", "terrain transmis")
  helpers.assertEqual(dernier.config.graine, 4242, "graine transmise")
  helpers.assertEqual(dernier.config.relief, config.relief, "relief transmis")
  taper(v, "suivant")
  dernier = appels[#appels]
  helpers.assertEqual(dernier.config.terrain, "Everest", "terrain transmis a chaque rejeu")
  helpers.assertEqual(#dernier.liste, 1, "la liste des coups reste le premier argument")
  def.rejouer = vrai_rejouer
  return v:fermer()
end))
push(helpers.runTest("rejeu : un def.rejouer qui ignore le second argument n'est pas casse", function()
  local base = construire_base()
  local config = {
    terrain = "Everest"
  }
  local vrai_rejouer = def.rejouer
  def.rejouer = function(liste)
    return vrai_rejouer(liste)
  end
  local v = ouvrir(base, {
    jeu = "vision",
    date = "2026-10-13",
    resultat = "*",
    coups = {
      "c1",
      "c5"
    },
    config = config
  })
  helpers.assertEqual(v.k, 0, "ouverture propre")
  taper(v, "suivant")
  helpers.assertEqual(v.k, 1, "le rejeu a fonctionne")
  helpers.assertEqual((lignes(v))[#(lignes(v))], "Coup 1 / 2 : blancs c1", "etat coherent")
  def.rejouer = vrai_rejouer
  return v:fermer()
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

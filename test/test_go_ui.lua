local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local floor, max, ceil
do
  local _obj_0 = math
  floor, max, ceil = _obj_0.floor, _obj_0.max, _obj_0.ceil
end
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
  if not (store[chemin]) then
    store[chemin] = { }
  end
  local _scrap_0 = store[chemin]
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
  base._recalculer = methode("recalculer")
  base.init_gestes = methode("gestes")
  base._maj_barre = methode("barre")
  base.sauver = methode("sauver")
  base.redessiner = methode("redessiner")
  base.jouer_humain = function(soi, fn)
    assert(soi == base, "jouer_humain appelé sans self (appel écrit avec un point ?)")
    compter("jouer")
    return fn()
  end
  return base
end
push(helpers.runTest("go : def minimal conforme au contrat de la base", function()
  jeu:commencer(9)
  helpers.assertEqual(def.nom, "go")
  helpers.assertEqual(def.titre, "Go")
  helpers.assertEqual(def.machine_possible, true, "l'IA est branchee (voir test_go_machine)")
  helpers.assertEqual(def.orientation, nil, "le goban n'est jamais retourne")
  helpers.assertTrue(type(def.position_ia) == "function", "crochet de position IA")
  helpers.assertTrue(type(def.appliquer_coup_machine) == "function", "crochet de coup machine")
  helpers.assertTrue(type(def.formats_echange) == "function", "format d'echange (SGF)")
  helpers.assertEqual(def.formats_echange()[1].id, "sgf", "format d'echange : SGF")
  helpers.assertTrue(type(def.echelle_analyse) == "number" and def.echelle_analyse > 0, "echelle d'analyse")
  helpers.assertTrue(type(def.coup_vers_brut) == "function", "crochet coup_vers_brut")
  helpers.assertFalse(def.cote_humain({ }, "camp inconnu"), "cote_humain faux")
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
local lignes_verdict
lignes_verdict = function(texte)
  local out = { }
  for _index_0 = 1, #texte do
    local l = texte[_index_0]
    if l:find("gagnent", 1, true) or l:find("Match nul", 1, true) then
      out[#out + 1] = l
    end
  end
  return out
end
local construire_finale_blancs
construire_finale_blancs = function()
  jeu:commencer(9)
  for x = 1, 9 do
    poser(x, 5, 2)
  end
  for x = 1, 9 do
    for y = 6, 9 do
      poser(x, y, 2)
    end
  end
  return true
end
push(helpers.runTest("go : une SEULE ligne de verdict, et la bonne", function()
  construire_finale_noirs()
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  local verdicts = lignes_verdict(def.texte_statut())
  helpers.assertEqual(#verdicts, 1, "un seul verdict (" .. tostring(table.concat(verdicts, ' | ')) .. ")")
  return helpers.assertTrue(verdicts[1]:find("Noirs gagnent", 1, true) ~= nil, "les noirs gagnent (ligne : " .. tostring(verdicts[1]) .. ")")
end))
push(helpers.runTest("go : verdict « Blancs gagnent » sur une position gagnee par le blanc", function()
  construire_finale_blancs()
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  local verdicts = lignes_verdict(def.texte_statut())
  helpers.assertEqual(#verdicts, 1, "un seul verdict (" .. tostring(table.concat(verdicts, ' | ')) .. ")")
  helpers.assertTrue(verdicts[1]:find("Blancs gagnent", 1, true) ~= nil, "les blancs gagnent (ligne : " .. tostring(verdicts[1]) .. ")")
  return helpers.assertEqual(verdicts[1]:find("Noirs gagnent", 1, true), nil, "aucun verdict oppose")
end))
push(helpers.runTest("go : verdict « Match nul » quand aucun camp ne gagne", function()
  construire_finale_noirs()
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  local vrai = Score.score
  Score.score = function(soi, plateau, komi, morts)
    return {
      vainqueur = 0,
      noir = 21,
      blanc = 21
    }
  end
  local verdicts = lignes_verdict(def.texte_statut())
  Score.score = vrai
  helpers.assertEqual(#verdicts, 1, "un seul verdict (" .. tostring(table.concat(verdicts, ' | ')) .. ")")
  return helpers.assertTrue(verdicts[1]:find("Match nul", 1, true) ~= nil, "match nul (ligne : " .. tostring(verdicts[1]) .. ")")
end))
push(helpers.runTest("go : libelles — « Goban », et un seul camp apres un passage", function()
  construire_finale_noirs()
  local base = base_factice()
  def.action_extra("Passer", base)
  local lignes = table.concat(def.texte_statut(), "\n")
  helpers.assertTrue(lignes:find("Goban 9", 1, true) ~= nil, "« Goban » (et non « Gobean »)")
  helpers.assertEqual(lignes:find("Gobean", 1, true), nil, "plus de « Gobean »")
  helpers.assertTrue(lignes:find("Passage : noirs a passé", 1, true) ~= nil, "un seul passage, un seul camp (lignes : " .. tostring(lignes) .. ")")
  def.action_extra("Passer", base)
  lignes = table.concat(def.texte_statut(), "\n")
  helpers.assertTrue(lignes:find("Passages : noirs et blancs ont passé", 1, true) ~= nil, "deux passages, les deux camps (lignes : " .. tostring(lignes) .. ")")
  return helpers.assertEqual(lignes:find("a passé", 1, true), nil, "pas de camp unique")
end))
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
local rects = { }
local cercles_rec = { }
local BBrec = {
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
    bb.paintRect = function(self, x, y, w, h, c)
      rects[#rects + 1] = {
        x = x,
        y = y,
        w = w,
        h = h
      }
    end
    bb.paintCircle = function(self, x, y, r, c, contour)
      cercles_rec[#cercles_rec + 1] = {
        x = x,
        y = y,
        r = r,
        c = c,
        contour = contour
      }
    end
    bb.free = function() end
    return bb
  end
}
local dessiner_enregistre
dessiner_enregistre = function(n, u)
  jeu:commencer(n)
  rects, cercles_rec = { }, { }
  def.dessiner(BBrec.new(n * u, n * u), u, {
    nuit = false,
    orientation = false,
    u = u,
    aide = false
  })
  return {
    rects = rects,
    cercles = cercles_rec
  }
end
local lignes_verticales
lignes_verticales = function(rects)
  local out = { }
  for _index_0 = 1, #rects do
    local r = rects[_index_0]
    if r.w == 1 and r.h > 1 then
      out[#out + 1] = r.x
    end
  end
  return out
end
local lignes_horizontales
lignes_horizontales = function(rects)
  local out = { }
  for _index_0 = 1, #rects do
    local r = rects[_index_0]
    if r.h == 1 and r.w > 1 then
      out[#out + 1] = r.y
    end
  end
  return out
end
local positions_attendues
positions_attendues = function(n, u)
  local _accum_0 = { }
  local _len_0 = 1
  for i = 1, n do
    _accum_0[_len_0] = floor((i - .5) * u)
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
push(helpers.runTest("go : les lignes du goban passent par le CENTRE des cases", function()
  local _list_0 = Go.TAILLES
  for _index_0 = 1, #_list_0 do
    local n = _list_0[_index_0]
    local u = 30
    local r = dessiner_enregistre(n, u)
    local attendus = positions_attendues(n, u)
    local verticals = lignes_verticales(r.rects)
    local horizontales = lignes_horizontales(r.rects)
    helpers.assertEqual(#verticals, #attendus, tostring(n) .. "x" .. tostring(n) .. " : autant de lignes verticales que d'intersections")
    helpers.assertEqual(#horizontales, #attendus, tostring(n) .. "x" .. tostring(n) .. " : autant de lignes horizontales que d'intersections")
    for i = 1, #attendus do
      helpers.assertEqual(verticals[i], attendus[i], tostring(n) .. "x" .. tostring(n) .. " : ligne verticale " .. tostring(i) .. " au centre de la case")
      helpers.assertEqual(horizontales[i], attendus[i], tostring(n) .. "x" .. tostring(n) .. " : ligne horizontale " .. tostring(i) .. " au centre de la case")
    end
  end
  return true
end))
push(helpers.runTest("go : une pierre est posee AU CROISEMENT de deux lignes", function()
  local _list_0 = Go.TAILLES
  for _index_0 = 1, #_list_0 do
    local n = _list_0[_index_0]
    local u = 30
    jeu:commencer(n)
    local x = max(1, floor(n / 2))
    local y = ceil(n / 2)
    jeu.plateau[y][x] = 1
    rects, cercles_rec = { }, { }
    def.dessiner(BBrec.new(n * u, n * u), u, {
      nuit = false,
      orientation = false,
      u = u,
      aide = false
    })
    local verticale = floor((x - .5) * u)
    local horizontale = floor((y - .5) * u)
    local cx, cy = nil, nil
    for _index_1 = 1, #cercles_rec do
      local c = cercles_rec[_index_1]
      if c.r == floor(.45 * u) then
        cx, cy = c.x, c.y
      end
    end
    helpers.assertEqual(cx, verticale, tostring(n) .. "x" .. tostring(n) .. " : pierre sur la ligne verticale x=" .. tostring(x))
    helpers.assertEqual(cy, horizontale, tostring(n) .. "x" .. tostring(n) .. " : pierre sur la ligne horizontale y=" .. tostring(y))
    local trouvee = false
    local _list_1 = lignes_verticales(rects)
    for _index_1 = 1, #_list_1 do
      local v = _list_1[_index_1]
      if v == verticale then
        trouvee = true
      end
    end
    helpers.assertTrue(trouvee, tostring(n) .. "x" .. tostring(n) .. " : une ligne verticale existe en x=" .. tostring(verticale))
    trouvee = false
    local _list_2 = lignes_horizontales(rects)
    for _index_1 = 1, #_list_2 do
      local v = _list_2[_index_1]
      if v == horizontale then
        trouvee = true
      end
    end
    helpers.assertTrue(trouvee, tostring(n) .. "x" .. tostring(n) .. " : une ligne horizontale existe en y=" .. tostring(horizontale))
  end
  return true
end))
local cercles_en
cercles_en = function(cercles, cx, cy, r)
  local out = { }
  for _index_0 = 1, #cercles do
    local c = cercles[_index_0]
    if c.x == cx and c.y == cy and c.r == r then
      out[#out + 1] = c
    end
  end
  return out
end
local dessiner_deux_pierres
dessiner_deux_pierres = function(nuit)
  jeu:commencer(9)
  jeu.plateau[5][5] = 1
  jeu.plateau[4][4] = 2
  rects, cercles_rec = { }, { }
  def.dessiner(BBrec.new(9 * U, 9 * U), U, {
    nuit = nuit,
    orientation = false,
    u = U,
    aide = false
  })
  return cercles_rec
end
push(helpers.runTest("go : pierre NOIRE = disque PLEIN de trait, pierre BLANCHE = fond clair puis anneau de trait", function()
  local _list_0 = {
    false,
    true
  }
  for _index_0 = 1, #_list_0 do
    local nuit = _list_0[_index_0]
    local trait = nuit and BB.COLOR_WHITE or BB.COLOR_BLACK
    local clair = nuit and BB.COLOR_BLACK or BB.COLOR_WHITE
    local cs = dessiner_deux_pierres(nuit)
    local cx_noir, cy_noir = floor((5 - .5) * U), floor((5 - .5) * U)
    local cx_blanc, cy_blanc = floor((4 - .5) * U), floor((4 - .5) * U)
    local noirs = cercles_en(cs, cx_noir, cy_noir, RAYON_PIERRE)
    helpers.assertEqual(#noirs, 1, "une seule paintCircle pour la pierre noire (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(noirs[1].c, trait, "pierre noire de la couleur du trait (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(noirs[1].contour, nil, "pierre noire PLEINE, sans 5e argument (nuit=" .. tostring(nuit) .. ")")
    local blancs = cercles_en(cs, cx_blanc, cy_blanc, RAYON_PIERRE)
    helpers.assertEqual(#blancs, 2, "deux paintCircle pour la pierre blanche (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(blancs[1].c, clair, "fond de la pierre blanche en clair (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(blancs[1].contour, nil, "fond PLEIN, pour masquer la grille (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(blancs[2].c, trait, "anneau de contour en trait (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(blancs[2].contour, 1, "anneau creux (5e argument = 1) (nuit=" .. tostring(nuit) .. ")")
  end
  return true
end))
push(helpers.runTest("go : la marque de la derniere pierre est de la couleur OPPOSEE a celle de la pierre", function()
  local _list_0 = {
    false,
    true
  }
  for _index_0 = 1, #_list_0 do
    local nuit = _list_0[_index_0]
    local trait = nuit and BB.COLOR_WHITE or BB.COLOR_BLACK
    local clair = nuit and BB.COLOR_BLACK or BB.COLOR_WHITE
    jeu:commencer(9)
    def.tap(5, 5)
    rects, cercles_rec = { }, { }
    def.dessiner(BBrec.new(9 * U, 9 * U), U, {
      nuit = nuit,
      orientation = false,
      u = U,
      aide = false
    })
    local cx, cy = floor((5 - .5) * U), floor((5 - .5) * U)
    local marques = cercles_en(cercles_rec, cx, cy, RAYON_AIDE)
    helpers.assertEqual(#marques, 1, "une marque sur la derniere pierre (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(marques[1].c, clair, "marque CLAIR sur une pierre noire (nuit=" .. tostring(nuit) .. ")")
    jeu:commencer(9)
    def.tap(5, 5)
    def.tap(4, 4)
    rects, cercles_rec = { }, { }
    def.dessiner(BBrec.new(9 * U, 9 * U), U, {
      nuit = nuit,
      orientation = false,
      u = U,
      aide = false
    })
    cx, cy = floor((4 - .5) * U), floor((4 - .5) * U)
    marques = cercles_en(cercles_rec, cx, cy, RAYON_AIDE)
    helpers.assertEqual(#marques, 1, "une marque sur la derniere pierre (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(marques[1].c, trait, "marque TRAIT sur une pierre blanche, donc visible (nuit=" .. tostring(nuit) .. ")")
    helpers.assertEqual(marques[1].contour, 1, "petit anneau (nuit=" .. tostring(nuit) .. ")")
  end
  return true
end))
push(helpers.runTest("go : les lignes du goban s'arretent aux intersections extremes", function()
  local _list_0 = Go.TAILLES
  for _index_0 = 1, #_list_0 do
    local n = _list_0[_index_0]
    local u = 30
    local r = dessiner_enregistre(n, u)
    local premier = floor(.5 * u)
    local dernier = floor((n - .5) * u)
    local verticales, horizontales = 0, 0
    local _list_1 = r.rects
    for _index_1 = 1, #_list_1 do
      local l = _list_1[_index_1]
      if l.w == 1 and l.h > 1 then
        verticales = verticales + 1
        helpers.assertTrue(l.x >= premier and l.x <= dernier, tostring(n) .. "x" .. tostring(n) .. " : ligne verticale en " .. tostring(l.x) .. ", hors de [" .. tostring(premier) .. ", " .. tostring(dernier) .. "]")
        helpers.assertEqual(l.y, premier, tostring(n) .. "x" .. tostring(n) .. " : ligne verticale haute")
        helpers.assertEqual(l.y + l.h - 1, dernier, tostring(n) .. "x" .. tostring(n) .. " : ligne verticale basse")
      else
        if l.h == 1 and l.w > 1 then
          horizontales = horizontales + 1
          helpers.assertTrue(l.y >= premier and l.y <= dernier, tostring(n) .. "x" .. tostring(n) .. " : ligne horizontale en " .. tostring(l.y) .. ", hors de [" .. tostring(premier) .. ", " .. tostring(dernier) .. "]")
          helpers.assertEqual(l.x, premier, tostring(n) .. "x" .. tostring(n) .. " : ligne horizontale gauche")
          helpers.assertEqual(l.x + l.w - 1, dernier, tostring(n) .. "x" .. tostring(n) .. " : ligne horizontale droite")
        end
      end
    end
    helpers.assertEqual(verticales, n, tostring(n) .. "x" .. tostring(n) .. " : " .. tostring(verticales) .. " lignes verticales")
    helpers.assertEqual(horizontales, n, tostring(n) .. "x" .. tostring(n) .. " : " .. tostring(horizontales) .. " lignes horizontales")
  end
  return true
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
  jeu:commencer(9, Go.komi_courant())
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
local construire_position_komi
construire_position_komi = function()
  jeu:commencer(9)
  local _list_0 = {
    {
      1,
      2
    },
    {
      1,
      3
    },
    {
      2,
      1
    },
    {
      3,
      1
    },
    {
      2,
      4
    },
    {
      3,
      4
    },
    {
      4,
      2
    },
    {
      4,
      3
    }
  }
  for _index_0 = 1, #_list_0 do
    local _des_0 = _list_0[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    poser(x, y, 1)
  end
  local _list_1 = {
    {
      6,
      6
    },
    {
      6,
      7
    },
    {
      7,
      6
    },
    {
      7,
      7
    },
    {
      6,
      8
    },
    {
      8,
      6
    }
  }
  for _index_0 = 1, #_list_1 do
    local _des_0 = _list_1[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    poser(x, y, 2)
  end
  return true
end
local reglages_go
reglages_go = function()
  local chemin = tostring(Reglages.repertoire()) .. "/" .. tostring(Reglages.nom_fichier("go"))
  if not (store[chemin]) then
    store[chemin] = { }
  end
  return store[chemin]
end
local avec_komi
avec_komi = function(k, fn)
  local s = reglages_go()
  local avant = s.komi
  s.komi = k
  local ok, valeur = pcall(fn)
  s.komi = avant
  if not (ok) then
    error(valeur)
  end
  return valeur
end
push(helpers.runTest("go : komi — le reglage decide du verdict (position a 1 point d'ecart)", function()
  construire_position_komi()
  local base = base_factice()
  local verdict_pour
  verdict_pour = function(k)
    return avec_komi(k, function()
      def.action_extra("Passer", base)
      def.action_extra("Passer", base)
      local v = lignes_verdict(def.texte_statut())
      helpers.assertEqual(#v, 1, "un seul verdict (komi " .. tostring(k) .. ")")
      return v[1]
    end)
  end
  helpers.assertTrue(verdict_pour(6.5):find("Noirs gagnent", 1, true) ~= nil, "komi 6,5 : les noirs gagnent")
  return helpers.assertTrue(verdict_pour(7.5):find("Blancs gagnent", 1, true) ~= nil, "komi 7,5 : les blancs gagnent")
end))
push(helpers.runTest("go : komi — defaut 7,5, et valeur hors liste rejetee", function()
  helpers.assertEqual(Go.KOMI, 7.5, "komi par defaut")
  avec_komi(nil, function()
    return helpers.assertEqual(Go.komi_courant(), 7.5, "sans reglage : 7,5")
  end)
  avec_komi(3.5, function()
    return helpers.assertEqual(Go.komi_courant(), 7.5, "3,5 n'est pas propose : 7,5")
  end)
  return avec_komi("beaucoup", function()
    return helpers.assertEqual(Go.komi_courant(), 7.5, "texte illisible : 7,5")
  end)
end))
push(helpers.runTest("go : komi — le reglage est PERSISTE et repris partout", function()
  local s = reglages_go()
  local avant = s.komi
  local ok, err = pcall(function()
    Go.poser_komi(5.5)
    helpers.assertEqual(s.komi, 5.5, "valeur ecrite dans les reglages")
    helpers.assertEqual(Go.komi_courant(), 5.5, "valeur relue")
    construire_position_komi()
    local base = base_factice()
    def.action_extra("Passer", base)
    def.action_extra("Passer", base)
    local lignes = table.concat(def.texte_statut(), "\n")
    helpers.assertTrue(lignes:find("komi 5,5", 1, true) ~= nil, "komi affiche dans le texte d'etat (lignes : " .. tostring(lignes) .. ")")
    helpers.assertEqual(def.position_ia().komi, 5.5, "komi transmis au moteur")
    local texte = def.convertir_export("sgf", require("bg_partie").nouvelle({
      jeu = "go",
      coups = {
        "e5"
      }
    }))
    helpers.assertTrue(texte:find("KM[5.5]", 1, true) ~= nil, "komi dans l'export SGF (texte : " .. tostring(texte) .. ")")
    helpers.assertEqual(def.resultat_partie(), "1-0", "13 contre 6 + 5,5 : les noirs")
    s.komi = avant
  end)
  s.komi = avant
  if not (ok) then
    return error(err)
  end
end))
push(helpers.runTest("go : le komi fait partie de la partie sauvegardee", function()
  local s = reglages_go()
  local avant = s.komi
  local ok, err = pcall(function()
    Go.poser_komi(5.5)
    def.nouvelle_partie_humaine()
    helpers.assertEqual(Go.komi_partie(), 5.5, "partie neuve : komi du reglage")
    jeu:sauver()
    Go.poser_komi(7.5)
    def.charger_sauvegarde()
    helpers.assertEqual(Go.komi_partie(), 5.5, "reprise : komi de la partie, pas du reglage")
    local Instant = require("bg_partie")
    local texte = def.convertir_export("sgf", Instant.nouvelle({
      jeu = "go",
      coups = {
        "e5"
      }
    }))
    return helpers.assertTrue(texte:find("KM[5.5]", 1, true) ~= nil, "export SGF apres reprise : KM[5.5] (" .. tostring(texte) .. ")")
  end)
  os.remove("./tests/tmp/go.sav")
  s.komi = avant
  if not (ok) then
    return error(err)
  end
end))
push(helpers.runTest("go : une sauvegarde sans komi prend le komi courant", function()
  local s = reglages_go()
  local avant = s.komi
  local ok, err = pcall(function()
    jeu:commencer(9)
    local ancien = jeu:exporter():gsub("\nkomi [^\n]*$", "")
    local f = io.open("./tests/tmp/go.sav", "w")
    f:write(ancien)
    f:close()
    Go.poser_komi(6.5)
    def.charger_sauvegarde()
    return helpers.assertEqual(Go.komi_partie(), 6.5, "ancienne sauvegarde : komi du reglage courant")
  end)
  os.remove("./tests/tmp/go.sav")
  s.komi = avant
  if not (ok) then
    return error(err)
  end
end))
local avec_mortes
avec_mortes = function(v, fn)
  local s = reglages_go()
  local avant = s.mortes
  s.mortes = v
  local ok, valeur = pcall(fn)
  s.mortes = avant
  if not (ok) then
    error(valeur)
  end
  return valeur
end
local construire_marquage
construire_marquage = function()
  jeu:commencer(9)
  local _list_0 = {
    {
      1,
      2
    },
    {
      2,
      1
    },
    {
      2,
      2
    },
    {
      1,
      3
    },
    {
      3,
      3
    },
    {
      3,
      2
    }
  }
  for _index_0 = 1, #_list_0 do
    local _des_0 = _list_0[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    poser(x, y, 2)
  end
  poser(2, 2, 1)
  local _list_1 = {
    {
      5,
      4
    },
    {
      4,
      5
    },
    {
      5,
      5
    },
    {
      5,
      6
    },
    {
      6,
      5
    }
  }
  for _index_0 = 1, #_list_1 do
    local _des_0 = _list_1[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    poser(x, y, 1)
  end
  local base = base_factice()
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  return base
end
local marques
marques = function()
  local liste = { }
  local m = Go.liste_morts()
  for _index_0 = 1, #m do
    local _des_0 = m[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    liste[#liste + 1] = tostring(x) .. "," .. tostring(y)
  end
  table.sort(liste)
  return liste
end
local marquage_vide
marquage_vide = function()
  Go.vider_marquage()
  return true
end
push(helpers.runTest("go : sans le reglage, rien ne change (marquage inactif)", function()
  marquage_vide()
  local base = construire_marquage()
  return avec_mortes(false, function()
    helpers.assertFalse(Go.phase_marquage(), "phase de marquage inactive")
    helpers.assertEqual(#Go.liste_morts(), 0, "aucune pierre marquee")
    local avant = def.coups_joues()
    def.tap(2, 2)
    helpers.assertEqual(#Go.liste_morts(), 0, "toujours aucune pierre marquee")
    return helpers.assertEqual(def.coups_joues(), avant, "aucun coup joue")
  end)
end))
push(helpers.runTest("go : marquage — un tap bascule le GROUPE entier", function()
  marquage_vide()
  local base = construire_marquage()
  return avec_mortes(true, function()
    helpers.assertTrue(Go.phase_marquage(), "phase de marquage active")
    helpers.assertEqual(#Go.liste_morts(), 0, "rien de marque au depart")
    helpers.assertTrue(def.tap(2, 2, "tap sur la pierre morte"))
    local m = marques()
    helpers.assertEqual(#m, 1, "une seule pierre marquee (" .. tostring(table.concat(m, ' ')) .. ")")
    helpers.assertEqual(m[1], "2,2", "la pierre est marquee")
    helpers.assertTrue(def.tap(2, 2, "second tap : on annule"))
    helpers.assertEqual(#Go.liste_morts(), 0, "plus rien de marque")
    jeu:commencer(9)
    for x = 1, 3 do
      poser(x, 9, 1)
      poser(x, 8, 1)
    end
    for x = 1, 3 do
      poser(x, 7, 2)
    end
    local base2 = base_factice()
    def.action_extra("Passer", base2)
    def.action_extra("Passer", base2)
    def.tap(2, 9)
    helpers.assertEqual(#Go.liste_morts(), 6, "les 6 pierres du groupe sont marquees")
    return helpers.assertFalse(def.tap(5, 5, "tap sur une case vide : rien ne change"))
  end)
end))
push(helpers.runTest("go : marquage — le score retire les pierres MARQUEES", function()
  marquage_vide()
  construire_position_komi()
  local base = base_factice()
  return avec_mortes(true, function()
    return avec_komi(6.5, function()
      def.action_extra("Passer", base)
      def.action_extra("Passer", base)
      local v = lignes_verdict(def.texte_statut())
      helpers.assertEqual(#v, 1, "un seul verdict avant marquage")
      helpers.assertTrue(v[1]:find("Noirs gagnent", 1, true) ~= nil, "sans marquage : les noirs gagnent (ligne : " .. tostring(v[1]) .. ")")
      helpers.assertTrue(def.tap(1, 2, "le groupe noir est marque d'un tap"))
      local m = Go.liste_morts()
      helpers.assertEqual(#m, 2, "les deux pierres du groupe sont marquees")
      for _index_0 = 1, #m do
        local _des_0 = m[_index_0]
        local x, y
        x, y = _des_0[1], _des_0[2]
        helpers.assertEqual(jeu.plateau[y][x], 1, "la pierre (" .. tostring(x) .. ", " .. tostring(y) .. ") est bien noire")
      end
      v = lignes_verdict(def.texte_statut())
      helpers.assertEqual(#v, 1, "un seul verdict apres marquage")
      helpers.assertTrue(v[1]:find("Blancs gagnent", 1, true) ~= nil, "une fois marque, les blancs gagnent (ligne : " .. tostring(v[1]) .. ")")
      helpers.assertTrue(v[1]:find("Noirs 6", 1, true) ~= nil, "les pierres retirees ne comptent plus (ligne : " .. tostring(v[1]) .. ")")
      helpers.assertEqual(def.resultat_partie(), "0-1", "resultat de partie 0-1")
      helpers.assertTrue(def.tap(1, 2, "second tap : le marquage s'annule"))
      helpers.assertEqual(#Go.liste_morts(), 0, "plus rien de marque")
      v = lignes_verdict(def.texte_statut())
      helpers.assertTrue(v[1]:find("Noirs gagnent", 1, true) ~= nil, "retour au decompte du plateau brut (ligne : " .. tostring(v[1]) .. ")")
      helpers.assertTrue(def.tap(1, 2))
      helpers.assertEqual(#Go.liste_morts(), 2, "marque")
      def.importer(def.exporter())
      return helpers.assertEqual(#Go.liste_morts(), 0, "l'annulation efface le marquage")
    end)
  end)
end))
push(helpers.runTest("go : marquage — le texte d'etat invite a marquer, UN seul verdict", function()
  marquage_vide()
  construire_marquage()
  return avec_mortes(true, function()
    local lignes = def.texte_statut()
    local texte = table.concat(lignes, "\n")
    helpers.assertTrue(texte:find("Marquez les pierres mortes", 1, true) ~= nil, "consigne de marquage (lignes : " .. tostring(texte) .. ")")
    local verdicts = lignes_verdict(lignes)
    helpers.assertEqual(#verdicts, 1, "un seul verdict (" .. tostring(table.concat(verdicts, ' | ')) .. ")")
    local g = jeu:groupe(1, 2)
    helpers.assertTrue(def.tap(1, 2, "tap sur la pierre"))
    local m = Go.liste_morts()
    helpers.assertEqual(#m, #g, "le groupe entier est marque (" .. tostring(table.concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #g do
        local _ = g[_index_0]
        _accum_0[_len_0] = ""
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), ' ')) .. ")")
    texte = table.concat(def.texte_statut(), "\n")
    helpers.assertTrue(texte:find(tostring(#m) .. " pierre(s) morte(s)", 1, true) ~= nil, "compteur de pierres marquees (lignes : " .. tostring(texte) .. ")")
    verdicts = lignes_verdict(def.texte_statut())
    return helpers.assertEqual(#verdicts, 1, "toujours un seul verdict")
  end)
end))
push(helpers.runTest("go : marquage — le bouton Estimer est toujours dans la barre, actif seulement en phase de marquage", function()
  marquage_vide()
  local base = construire_marquage()
  local noms_extras
  noms_extras = function()
    local liste = { }
    local _list_0 = def.boutons_extra(base)
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      liste[#liste + 1] = b.nom
    end
    return liste
  end
  avec_mortes(false, function()
    helpers.assertTrue(table.concat(noms_extras(), ","):find("Estimer", 1, true) ~= nil, "Estimer toujours present dans la barre")
    return helpers.assertFalse(def.extra_actif("Estimer", "bouton inactif"))
  end)
  return avec_mortes(true, function()
    helpers.assertTrue(table.concat(noms_extras(), ","):find("Estimer", 1, true) ~= nil, "phase de marquage : bouton Estimer")
    helpers.assertTrue(def.action_extra("Estimer", base), "estimation effectuee")
    local m = marques()
    helpers.assertTrue(table.concat(m, ","):find("2,2", 1, true) ~= nil, "la pierre morte est estimee (marques : " .. tostring(table.concat(m, ' ')) .. ")")
    for _index_0 = 1, #m do
      local cle = m[_index_0]
      local x, y = cle:match("^(%d+),(%d+)$")
      helpers.assertNotEqual(jeu.plateau[tonumber(y)][tonumber(x)], 0, "seule une pierre ESTIMEEe est marquee")
    end
  end)
end))
push(helpers.runTest("go : marquage — une nouvelle partie l'efface", function()
  marquage_vide()
  construire_marquage()
  return avec_mortes(true, function()
    def.tap(2, 2)
    helpers.assertEqual(#Go.liste_morts(), 1, "marque")
    def.nouvelle_partie_humaine()
    return helpers.assertEqual(#Go.liste_morts(), 0, "nouvelle partie : marquage efface")
  end)
end))
local compter_rafraichir = nil
local position_marquage
position_marquage = function()
  jeu:commencer(9)
  local _list_0 = {
    {
      1,
      2
    },
    {
      2,
      1
    },
    {
      2,
      2
    },
    {
      1,
      3
    },
    {
      3,
      3
    },
    {
      3,
      2
    }
  }
  for _index_0 = 1, #_list_0 do
    local _des_0 = _list_0[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    poser(x, y, 2)
  end
  poser(2, 2, 1)
  local _list_1 = {
    {
      5,
      4
    },
    {
      4,
      5
    },
    {
      5,
      5
    },
    {
      5,
      6
    },
    {
      6,
      5
    }
  }
  for _index_0 = 1, #_list_1 do
    local _des_0 = _list_1[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    poser(x, y, 1)
  end
  local aide = jeu:exporter()
  local base = base_factice()
  base.rafraichir_barre = function(soi)
    assert(soi == base, "rafraichir_barre appelé sans self (point au lieu d'un antislash ?)")
    return compter_rafraichir()
  end
  def.action_extra("Passer", base)
  def.action_extra("Passer", base)
  return base, aide
end
local noms_barre
noms_barre = function(base)
  local liste = { }
  local _list_0 = def.boutons_extra(base)
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    liste[#liste + 1] = b.nom
  end
  return liste
end
local contient
contient = function(liste, nom)
  for _index_0 = 1, #liste do
    local n = liste[_index_0]
    if n == nom then
      return true
    end
  end
  return false
end
push(helpers.runTest("go : extra_actif \"Estimer\" suit la phase de marquage", function()
  marquage_vide()
  local base, aide = position_marquage()
  helpers.assertFalse(def.extra_actif("Estimer"), "au depart : inactif")
  avec_mortes(true, function()
    return helpers.assertTrue(def.extra_actif("Estimer"), "deux passages : actif")
  end)
  jeu:importer(aide)
  helpers.assertFalse(def.extra_actif("Estimer"), "apres annulation : inactif")
  def.nouvelle_partie_humaine()
  helpers.assertFalse(def.extra_actif("Estimer"), "nouvelle partie : inactif")
  compter_rafraichir = nil
end))
local UI = require("ui/uimanager")
local pile_dialogues = { }
local show_o, close_o = UI.show, UI.close
UI.show = function(soi, w)
  assert(soi == UI, "UIManager\\show appelé sans self")
  pile_dialogues[#pile_dialogues + 1] = w
  return show_o(UI, w)
end
UI.close = function(soi, w)
  assert(soi == UI, "UIManager\\close appelé sans self")
  for i = #pile_dialogues, 1, -1 do
    if pile_dialogues[i] == w then
      table.remove(pile_dialogues, i)
      break
    end
  end
  return close_o(UI, w)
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
local base_reglages
base_reglages = function()
  local base = {
    def = def,
    config = {
      machine = false,
      joueur = 1,
      niveau = 5,
      delai = 0.3,
      aide = {
        j1 = false,
        j2 = false
      }
    },
    appels = { }
  }
  local meta = {
    __index = Go.Plateau
  }
  setmetatable(base, meta)
  base.sauver_config = function(soi)
    base.appels.sauver_config = true
  end
  base.redessiner = function(soi)
    base.appels.redessiner = true
  end
  base.tour = function(soi)
    return true
  end
  return base
end
push(helpers.runTest("go : komi — la liste s'ouvre (liste de LIGNES) et ne laisse qu'un dialogue", function()
  pile_dialogues = { }
  Go.poser_komi(7.5)
  local base = base_reglages()
  base:ouvrir_reglages()
  helpers.assertEqual(#pile_dialogues, 1, "le dialogue des reglages est ouvert")
  local b = bouton(pile_dialogues[1], "Komi : 7,5")
  helpers.assertTrue(b, "ligne « Komi : 7,5 » presente")
  b.callback()
  helpers.assertEqual(#pile_dialogues, 1, "le dialogue des reglages a cede la place a la liste, sans doublon")
  local choix = pile_dialogues[1]
  helpers.assertTrue(choix.modal, "la liste est modale")
  helpers.assertEqual(#choix.buttons, 4, "quatre valeurs de komi")
  for i, k in ipairs({
    0,
    5.5,
    6.5,
    7.5
  }) do
    helpers.assertEqual(#choix.buttons[i], 1, "ligne " .. tostring(i) .. " : un seul bouton")
    helpers.assertEqual(choix.buttons[i][1].text, "Komi : " .. tostring((tostring(k)):gsub("%.", ",")), "valeur " .. tostring(i) .. " de la liste")
  end
  choix.buttons[1][1].callback()
  helpers.assertEqual(#pile_dialogues, 1, "un seul dialogue apres avoir pose le komi")
  helpers.assertEqual(Go.komi_courant(), 0, "komi memorise")
  helpers.assertTrue(bouton(pile_dialogues[1], "Komi : 0"), "l'etat affiche suit")
  base:fermer_reglages()
  helpers.assertEqual(#pile_dialogues, 0, "plus aucun dialogue")
  return Go.poser_komi(7.5)
end))
push(helpers.runTest("go : « Pierres mortes » ne laisse pas deux dialogues", function()
  pile_dialogues = { }
  local s = reglages_go()
  s.mortes = nil
  local base = base_reglages()
  base:ouvrir_reglages()
  local b = bouton(pile_dialogues[1], "[ ] Pierres mortes")
  helpers.assertTrue(b, "ligne « Pierres mortes » presente")
  b.callback()
  helpers.assertEqual(#pile_dialogues, 1, "un seul dialogue apres la bascule")
  helpers.assertTrue(bouton(pile_dialogues[1], "[x] Pierres mortes"), "etat affiche")
  base:fermer_reglages()
  helpers.assertEqual(#pile_dialogues, 0, "plus aucun dialogue")
  s = reglages_go()
  s.mortes = nil
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

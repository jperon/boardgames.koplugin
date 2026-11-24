local helpers = require("test.helpers")
local Traversal = require("bg_traversal")
local Recherche = require("bg_search")
local concat
concat = table.concat
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local plat
plat = function(h)
  if h == nil then
    h = 0
  end
  local _accum_0 = { }
  local _len_0 = 1
  for y = 1, 10 do
    do
      local _accum_1 = { }
      local _len_1 = 1
      for x = 1, 10 do
        _accum_1[_len_1] = h
        _len_1 = _len_1 + 1
      end
      _accum_0[_len_0] = _accum_1
    end
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local trouver
trouver = function(coups, x1, y1, x2, y2, genre)
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.x1 == x1 and c.y1 == y1 and c.x2 == x2 and c.y2 == y2 then
      if genre == nil or c.genre == genre then
        return c
      end
    end
  end
  return nil
end
local coups_vers
coups_vers = function(coups, x1, y1, x2, y2)
  local trouves = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.x1 == x1 and c.y1 == y1 and c.x2 == x2 and c.y2 == y2 then
      trouves[#trouves + 1] = c
    end
  end
  return trouves
end
local colonnes_sortie
colonnes_sortie = function(coups, x1, y1)
  local cols = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.x1 == x1 and c.y1 == y1 and c.genre == "sortie" then
      cols[#cols + 1] = c.x2
    end
  end
  return cols
end
local serialiser
serialiser = function(jeu)
  local parts = {
    "trait:" .. tostring(jeu:joueur()),
    "scores:" .. tostring(jeu:score(1)) .. "," .. tostring(jeu:score(2))
  }
  for y = 1, 10 do
    for x = 1, 10 do
      parts[#parts + 1] = "h" .. tostring(jeu:hauteur(x, y))
      local p = jeu:piece(x, y)
      if p then
        parts[#parts + 1] = tostring(x) .. "," .. tostring(y) .. ":" .. tostring(p.type) .. "/" .. tostring(p.camp)
      end
    end
  end
  local _list_0 = jeu:sorties()
  for _index_0 = 1, #_list_0 do
    local s = _list_0[_index_0]
    parts[#parts + 1] = "sortie:" .. tostring(s.camp) .. "/" .. tostring(s.type)
  end
  return concat(parts, ";")
end
local decouper
decouper = function(texte)
  local lignes = { }
  for l in (texte .. "\n"):gmatch("(.-)\n") do
    lignes[#lignes + 1] = l
  end
  return lignes
end
local graine_rng = 20261020
local aleatoire
aleatoire = function(n)
  graine_rng = (graine_rng * 1103515245 + 12345) % 2147483648
  return (graine_rng % n) + 1
end
push(helpers.runTest("traversal : disposition de depart exacte des 12 pieces", function()
  local jeu = Traversal.depuis_hauteurs(plat())
  helpers.assertEqual(jeu:joueur(), 1, "le camp 1 commence")
  local ordre = {
    "sentinelle",
    "avant_garde",
    "explorateur",
    "explorateur",
    "avant_garde",
    "sentinelle"
  }
  for i, col in ipairs({
    3,
    4,
    5,
    6,
    7,
    8
  }) do
    local p1 = jeu:piece(col, 10)
    helpers.assertTrue(p1 ~= nil, "piece du camp 1 en " .. tostring(col) .. ",10")
    helpers.assertEqual(p1.type, ordre[i], "type en " .. tostring(col) .. ",10")
    helpers.assertEqual(p1.camp, 1, "camp en " .. tostring(col) .. ",10")
    local p2 = jeu:piece(col, 1)
    helpers.assertTrue(p2 ~= nil, "piece du camp 2 en " .. tostring(col) .. ",1")
    helpers.assertEqual(p2.type, ordre[i], "type en " .. tostring(col) .. ",1")
    helpers.assertEqual(p2.camp, 2, "camp en " .. tostring(col) .. ",1")
  end
  local n = 0
  for y = 1, 10 do
    for x = 1, 10 do
      if jeu:piece(x, y) ~= nil then
        n = n + 1
      end
    end
  end
  helpers.assertEqual(n, 12, "exactement 12 pieces")
  helpers.assertEqual(jeu:score(1), 0, "score initial camp 1")
  helpers.assertEqual(jeu:score(2), 0, "score initial camp 2")
  return helpers.assertEqual(#jeu:sorties(), 0, "aucune sortie initiale")
end))
push(helpers.runTest("traversal : cout monter 2 = 3 et descendre 2 = 3", function()
  local H = plat()
  H[5][5] = 0
  H[6][5] = 2
  local jeu = Traversal.vide(H, 1)
  helpers.assertEqual(jeu:cout(5, 5, 5, 6), 3, "monter de 2 coute 3")
  helpers.assertEqual(jeu:cout(5, 6, 5, 5), 3, "descendre de 2 coute 3")
  return helpers.assertEqual(jeu:cout(1, 1, 1, 2), 1, "plat coute 1")
end))
push(helpers.runTest("traversal : case a cout 5 atteinte par l'explorateur, pas l'avant-garde", function()
  local H = plat(16)
  H[5][5] = 0
  H[6][5] = 2
  H[7][5] = 2
  H[8][5] = 2
  local e = Traversal.vide(H, 1)
  e:poser(5, 5, "explorateur", 1)
  helpers.assertTrue(trouver(e:coups(), 5, 5, 5, 8, "pas") ~= nil, "l'explorateur (mouvement 5) atteint la case a cout 5")
  local a = Traversal.vide(H, 1)
  a:poser(5, 5, "avant_garde", 1)
  helpers.assertTrue(trouver(a:coups(), 5, 5, 5, 8) == nil, "l'avant-garde (mouvement 4) n'atteint pas la case a cout 5")
  return helpers.assertTrue(trouver(a:coups(), 5, 5, 5, 7, "pas") ~= nil, "l'avant-garde atteint la case a cout 4")
end))
push(helpers.runTest("traversal : pas de traversee de piece amie ni ennemie", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "sentinelle", 1)
  jeu:poser(5, 6, "avant_garde", 1)
  jeu:poser(5, 7, "explorateur", 2)
  local coups = jeu:coups()
  helpers.assertTrue(trouver(coups, 5, 5, 5, 6) == nil, "jamais sur une piece amie")
  helpers.assertTrue(trouver(coups, 5, 5, 5, 7) == nil, "jamais par-dessus une piece amie")
  local jeu2 = Traversal.vide(plat(), 1)
  jeu2:poser(5, 5, "sentinelle", 1)
  jeu2:poser(5, 6, "explorateur", 2)
  local coups2 = jeu2:coups()
  helpers.assertTrue(trouver(coups2, 5, 5, 5, 6, "attaque") ~= nil, "l'ennemi adjacent est attaquable")
  return helpers.assertTrue(trouver(coups2, 5, 5, 5, 7) == nil, "jamais par-dessus une piece ennemie")
end))
push(helpers.runTest("traversal : depart jamais destination", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "explorateur", 1)
  local _list_0 = jeu:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    helpers.assertFalse(c.x1 == c.x2 and c.y1 == c.y2, "destination " .. tostring(c.x2) .. "," .. tostring(c.y2) .. " confondue avec le depart")
  end
end))
push(helpers.runTest("traversal : attaque a distance 3 sans adjacence initiale", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "sentinelle", 1)
  jeu:poser(5, 8, "explorateur", 2)
  local c = trouver(jeu:coups(), 5, 5, 5, 8, "attaque")
  helpers.assertTrue(c ~= nil, "attaque proposee a distance 3 (cout 3 <= mouvement 3)")
  helpers.assertEqual(c.force_att, 3, "force d'attaque")
  return helpers.assertEqual(c.force_def, 1, "force de defense")
end))
push(helpers.runTest("traversal : modificateur de hauteur +1, -1, 0", function()
  local H = plat()
  H[5][5] = 5
  H[6][5] = 3
  local jeu = Traversal.vide(H, 1)
  jeu:poser(5, 5, "sentinelle", 1)
  jeu:poser(5, 6, "sentinelle", 2)
  local c = trouver(jeu:coups(), 5, 5, 5, 6, "attaque")
  helpers.assertTrue(c ~= nil, "attaque proposee en position haute")
  helpers.assertEqual(c.force_att, 4, "3 + 1 (plus haut)")
  local H2 = plat()
  H2[5][5] = 3
  H2[6][5] = 5
  local jeu2 = Traversal.vide(H2, 1)
  jeu2:poser(5, 5, "sentinelle", 1)
  jeu2:poser(5, 6, "sentinelle", 2)
  helpers.assertTrue(trouver(jeu2:coups(), 5, 5, 5, 6) == nil, "pas d'attaque en position basse (2 < 3)")
  local jeu3 = Traversal.vide(plat(), 1)
  jeu3:poser(5, 5, "sentinelle", 1)
  jeu3:poser(5, 6, "sentinelle", 2)
  local c3 = trouver(jeu3:coups(), 5, 5, 5, 6, "attaque")
  helpers.assertTrue(c3 ~= nil, "attaque proposee a hauteur egale")
  return helpers.assertEqual(c3.force_att, 3, "3 + 0 (hauteur egale)")
end))
push(helpers.runTest("traversal : allie adjacent a la cible ajoute sa force, attaquant exclu", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "sentinelle", 1)
  jeu:poser(5, 6, "sentinelle", 2)
  jeu:poser(4, 6, "avant_garde", 1)
  local c = trouver(jeu:coups(), 5, 5, 5, 6, "attaque")
  helpers.assertTrue(c ~= nil, "attaque proposee avec renfort")
  helpers.assertEqual(c.force_att, 5, "3 (base) + 2 (allie en 4,6), attaquant en 5,5 exclu")
  return helpers.assertEqual(c.force_def, 3, "defense sans renfort")
end))
push(helpers.runTest("traversal : renfort du defenseur", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "sentinelle", 1)
  jeu:poser(5, 6, "explorateur", 2)
  jeu:poser(4, 6, "sentinelle", 2)
  jeu:poser(6, 6, "avant_garde", 2)
  local c = trouver(jeu:coups(), 5, 5, 5, 6, "attaque")
  helpers.assertTrue(c ~= nil, "attaque proposee a egalite 3 contre 3")
  helpers.assertEqual(c.force_def, 3, "1 (base) + 2 renforts")
  local jeu2 = Traversal.vide(plat(), 1)
  jeu2:poser(5, 5, "sentinelle", 1)
  jeu2:poser(5, 6, "explorateur", 2)
  jeu2:poser(4, 6, "sentinelle", 2)
  jeu2:poser(6, 6, "avant_garde", 2)
  jeu2:poser(5, 7, "sentinelle", 2)
  return helpers.assertTrue(trouver(jeu2:coups(), 5, 5, 5, 6) == nil, "pas d'attaque contre 1 + 3 renforts (3 < 4)")
end))
push(helpers.runTest("traversal : bonus avant-garde a cout 4, absent a cout 3", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "avant_garde", 1)
  jeu:poser(5, 9, "sentinelle", 2)
  local c = trouver(jeu:coups(), 5, 5, 5, 9, "attaque")
  helpers.assertTrue(c ~= nil, "attaque proposee a cout minimal 4")
  helpers.assertEqual(c.force_att, 3, "2 (base) + 1 (charge a cout 4)")
  local jeu2 = Traversal.vide(plat(), 1)
  jeu2:poser(5, 5, "avant_garde", 1)
  jeu2:poser(5, 8, "sentinelle", 2)
  helpers.assertTrue(trouver(jeu2:coups(), 5, 5, 5, 8) == nil, "pas d'attaque a cout 3 sans bonus (2 < 3)")
  local jeu3 = Traversal.vide(plat(), 1)
  jeu3:poser(5, 5, "avant_garde", 1)
  jeu3:poser(5, 8, "explorateur", 2)
  return helpers.assertTrue(trouver(jeu3:coups(), 5, 5, 5, 8, "attaque") ~= nil, "geometrie equivalente : l'attaque a cout 3 passe contre defense 1")
end))
push(helpers.runTest("traversal : attaque perdante absente de coups!", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "explorateur", 1)
  jeu:poser(5, 6, "sentinelle", 2)
  return helpers.assertTrue(trouver(jeu:coups(), 5, 5, 5, 6) == nil, "1 contre 3 : attaque perdante jamais proposee")
end))
push(helpers.runTest("traversal : egalite = attaque proposee", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "sentinelle", 1)
  jeu:poser(5, 6, "sentinelle", 2)
  return helpers.assertTrue(trouver(jeu:coups(), 5, 5, 5, 6, "attaque") ~= nil, "3 contre 3 : l'egalite suffit")
end))
push(helpers.runTest("traversal : sortie le meme tour avec reste >= 1, pas avec reste 0", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "explorateur", 1)
  helpers.assertTrue(trouver(jeu:coups(), 5, 5, 5, 0, "sortie") ~= nil, "cout 4, reste 1 : sortie proposee")
  local jeu2 = Traversal.vide(plat(), 1)
  jeu2:poser(5, 6, "explorateur", 1)
  local sorties
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = jeu2:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.x1 == 5 and c.y1 == 6 and c.genre == "sortie" then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    sorties = _accum_0
  end
  helpers.assertEqual(#sorties, 0, "cout 5, reste 0 : aucune sortie")
  local jeu3 = Traversal.vide(plat(), 1)
  jeu3:poser(3, 1, "explorateur", 1)
  return helpers.assertTrue(trouver(jeu3:coups(), 3, 1, 3, 0, "sortie") ~= nil, "piece deja sur la rangee de sortie : sortie proposee")
end))
push(helpers.runTest("traversal : sorties multiples par plusieurs colonnes", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  local cols = colonnes_sortie(jeu:coups(), 5, 2)
  table.sort(cols)
  return helpers.assertEqual(concat(cols, ","), "2,3,4,5,6,7,8", "7 colonnes de sortie (cout |5-x|+1 <= 4)")
end))
push(helpers.runTest("traversal : saut bloque par une piece intermediaire", function()
  local H = plat()
  H[5][7] = 16
  local jeu = Traversal.vide(H, 1)
  jeu:poser(5, 5, "explorateur", 1)
  jeu:poser(6, 5, "avant_garde", 1)
  helpers.assertEqual(#coups_vers(jeu:coups(), 5, 5, 7, 5), 0, "intermediaire ami : aucun coup vers 7,5")
  local jeu2 = Traversal.vide(H, 1)
  jeu2:poser(5, 5, "explorateur", 1)
  jeu2:poser(6, 5, "sentinelle", 2)
  helpers.assertEqual(#coups_vers(jeu2:coups(), 5, 5, 7, 5), 0, "intermediaire ennemi : aucun coup vers 7,5")
  local jeu3 = Traversal.vide(H, 1)
  jeu3:poser(5, 5, "explorateur", 1)
  local c = trouver(jeu3:coups(), 5, 5, 7, 5, "pas")
  helpers.assertTrue(c ~= nil, "temoin : sans bloqueur le saut existe")
  return helpers.assertEqual(c.special, "saut", "c'est bien un saut")
end))
push(helpers.runTest("traversal : diagonale et saut ignorent la hauteur", function()
  local H = plat()
  H[5][5] = 0
  H[6][6] = 0
  H[5][6] = 16
  H[6][5] = 16
  H[5][7] = 16
  local jeu = Traversal.vide(H, 1)
  jeu:poser(5, 5, "explorateur", 1)
  local d = trouver(jeu:coups(), 5, 5, 6, 6, "pas")
  helpers.assertTrue(d ~= nil, "diagonale proposee malgre les murs de 16")
  helpers.assertEqual(d.special, "diagonale", "c'est bien une diagonale")
  local s = trouver(jeu:coups(), 5, 5, 7, 5, "pas")
  helpers.assertTrue(s ~= nil, "saut propose malgre la hauteur 16 a l'arrivee")
  return helpers.assertEqual(s.special, "saut", "c'est bien un saut")
end))
push(helpers.runTest("traversal : diagonale qui attaque", function()
  local H = plat()
  H[5][5] = 10
  H[6][6] = 0
  H[5][6] = 16
  H[6][5] = 16
  local jeu = Traversal.vide(H, 1)
  jeu:poser(5, 5, "explorateur", 1)
  jeu:poser(6, 6, "explorateur", 2)
  local c = trouver(jeu:coups(), 5, 5, 6, 6, "attaque")
  helpers.assertTrue(c ~= nil, "diagonale vers l'ennemi inatteignable autrement")
  helpers.assertEqual(c.special, "diagonale", "c'est bien une diagonale")
  helpers.assertEqual(c.force_att, 2, "1 (base) + 1 (plus haut)")
  return helpers.assertEqual(c.force_def, 1, "defense sans renfort")
end))
push(helpers.runTest("traversal : diagonale et saut qui sortent", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 1, "explorateur", 1)
  jeu:poser(6, 1, "explorateur", 2)
  local d = trouver(jeu:coups(), 5, 1, 6, 0, "sortie")
  helpers.assertTrue(d ~= nil, "diagonale vers le hors-plateau : sortie speciale")
  helpers.assertEqual(d.special, "diagonale", "c'est bien une diagonale")
  helpers.assertTrue(trouver(jeu:coups(), 5, 1, 6, 1, "sortie") == nil, "pas de sortie normale par la colonne occupee")
  local jeu2 = Traversal.vide(plat(), 1)
  jeu2:poser(5, 2, "explorateur", 1)
  local horiz = coups_vers(jeu2:coups(), 5, 2, 5, 0)
  helpers.assertEqual(#horiz, 1, "une seule sortie par la colonne du saut (pas de doublon)")
  return helpers.assertEqual(horiz[1].genre, "sortie", "le saut par-dessus la rangee de sortie sort")
end))
push(helpers.runTest("traversal : jouer/annuler sur 100 coups pseudo-aleatoires", function()
  local construire
  construire = function()
    local j = Traversal.vide(plat(), 1)
    j:poser(5, 5, "explorateur", 1)
    j:poser(4, 4, "avant_garde", 1)
    j:poser(7, 3, "sentinelle", 1)
    j:poser(5, 8, "explorateur", 2)
    j:poser(3, 6, "avant_garde", 2)
    j:poser(6, 2, "sentinelle", 2)
    j:poser(5, 2, "explorateur", 1)
    return j
  end
  local jeu = construire()
  for i = 1, 100 do
    local coups = jeu:coups()
    if #coups == 0 then
      jeu = construire()
      coups = jeu:coups()
    end
    helpers.assertTrue(#coups > 0, "toujours au moins un coup")
    local c = coups[aleatoire(#coups)]
    local avant = serialiser(jeu)
    jeu:jouer(c)
    jeu:annuler()
    helpers.assertEqual(serialiser(jeu), avant, "etat restaure par annuler (coup " .. tostring(i) .. ")")
    if i % 5 == 0 then
      jeu:jouer(coups[aleatoire(#coups)])
    end
  end
  return true
end))
push(helpers.runTest("traversal : score et sorties apres une sortie", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "avant_garde", 1)
  jeu:poser(1, 1, "sentinelle", 2)
  helpers.assertEqual(jeu:score(1), 0, "score nul avant")
  helpers.assertEqual(#jeu:sorties(), 0, "aucune sortie avant")
  local c = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(c ~= nil, "sortie disponible")
  jeu:jouer(c)
  helpers.assertTrue(jeu:piece(5, 2) == nil, "piece retiree du plateau")
  helpers.assertEqual(#jeu:sorties(), 1, "une sortie enregistree")
  helpers.assertEqual(jeu:sorties()[1].camp, 1, "camp de la sortie")
  helpers.assertEqual(jeu:sorties()[1].type, "explorateur", "type de la sortie")
  helpers.assertEqual(jeu:score(1), 1, "score = force de l'explorateur")
  helpers.assertEqual(jeu:score(2), 0, "score adverse inchange")
  helpers.assertEqual(jeu:joueur(), 2, "trait change")
  jeu:annuler()
  helpers.assertTrue(jeu:piece(5, 2) ~= nil, "piece restauree par annuler")
  helpers.assertEqual(jeu:score(1), 0, "score restaure")
  helpers.assertEqual(#jeu:sorties(), 0, "sorties restaurees")
  return helpers.assertEqual(jeu:joueur(), 1, "trait restaure")
end))
push(helpers.runTest("traversal : coups! deterministe", function()
  local cle
  cle = function(c)
    return tostring(c.x1) .. "," .. tostring(c.y1) .. "," .. tostring(c.x2) .. "," .. tostring(c.y2) .. "," .. tostring(c.genre) .. "," .. tostring(c.special or '-')
  end
  local jeu = Traversal.depuis_hauteurs(plat())
  local a
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = jeu:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = cle(c)
      _len_0 = _len_0 + 1
    end
    a = _accum_0
  end
  local b
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = jeu:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = cle(c)
      _len_0 = _len_0 + 1
    end
    b = _accum_0
  end
  return helpers.assertEqual(concat(a, "|"), concat(b, "|"), "deux appels identiques")
end))
push(helpers.runTest("traversal : sentinelle sortie en premier = victoire immediate", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "sentinelle", 1)
  jeu:poser(1, 10, "explorateur", 1)
  jeu:poser(1, 1, "explorateur", 2)
  local c = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(c ~= nil, "sortie de la sentinelle proposee")
  helpers.assertFalse(jeu:fin(), "partie en cours avant la sortie")
  helpers.assertTrue(jeu:fini() == nil, "fini! nil avant la sortie")
  helpers.assertTrue(jeu:resultat() == nil, "resultat nil avant la sortie")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "partie finie")
  local f = jeu:fini()
  helpers.assertEqual(f.vainqueur, 1, "le camp 1 gagne")
  helpers.assertEqual(f.raison, "sentinelle", "raison sentinelle")
  return helpers.assertEqual(jeu:resultat(), "1-0", "resultat 1-0")
end))
push(helpers.runTest("traversal : sentinelle sortie en second = pas de victoire d'office", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "avant_garde", 1)
  jeu:poser(5, 9, "sentinelle", 2)
  jeu:poser(1, 1, "explorateur", 2)
  local c1 = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(c1 ~= nil, "premiere sortie proposee")
  jeu:jouer(c1)
  helpers.assertFalse(jeu:fin(), "pas de fin apres une sortie non sentinelle")
  local c2 = trouver(jeu:coups(), 5, 9, 5, 11, "sortie")
  helpers.assertTrue(c2 ~= nil, "sortie de la sentinelle proposee en second")
  jeu:jouer(c2)
  helpers.assertTrue(jeu:fin(), "partie finie apres deux sorties")
  local f = jeu:fini()
  helpers.assertEqual(f.raison, "deux_pieces", "raison deux_pieces, pas sentinelle")
  helpers.assertEqual(f.vainqueur, 2, "le camp 2 gagne aux points (3 contre 1)")
  return helpers.assertEqual(jeu:resultat(), "0-1", "resultat 0-1")
end))
push(helpers.runTest("traversal : deux sorties = victoire aux points", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "sentinelle", 1)
  jeu:poser(5, 9, "avant_garde", 2)
  jeu:poser(1, 1, "explorateur", 2)
  local c1 = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(c1 ~= nil, "premiere sortie proposee")
  jeu:jouer(c1)
  helpers.assertFalse(jeu:fin(), "pas de fin apres une seule sortie")
  local c2 = trouver(jeu:coups(), 5, 9, 5, 11, "sortie")
  helpers.assertTrue(c2 ~= nil, "seconde sortie proposee")
  jeu:jouer(c2)
  helpers.assertTrue(jeu:fin(), "partie finie")
  local f = jeu:fini()
  helpers.assertEqual(f.raison, "deux_pieces", "raison deux_pieces")
  helpers.assertEqual(jeu:score(1), 1, "score camp 1")
  helpers.assertEqual(jeu:score(2), 2, "score camp 2")
  helpers.assertEqual(f.vainqueur, 2, "le camp 2 gagne aux points")
  return helpers.assertEqual(jeu:resultat(), "0-1", "resultat 0-1")
end))
push(helpers.runTest("traversal : deux sorties a egalite = nulle", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "sentinelle", 1)
  jeu:poser(5, 9, "explorateur", 2)
  jeu:poser(1, 1, "sentinelle", 2)
  local c1 = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(c1 ~= nil, "premiere sortie proposee")
  jeu:jouer(c1)
  local c2 = trouver(jeu:coups(), 5, 9, 5, 11, "sortie")
  helpers.assertTrue(c2 ~= nil, "seconde sortie proposee")
  jeu:jouer(c2)
  helpers.assertTrue(jeu:fin(), "partie finie")
  local f = jeu:fini()
  helpers.assertEqual(f.raison, "deux_pieces", "raison deux_pieces")
  helpers.assertEqual(jeu:score(1), 1, "score camp 1")
  helpers.assertEqual(jeu:score(2), 1, "score camp 2")
  helpers.assertEqual(f.vainqueur, "nulle", "egalite = nulle")
  return helpers.assertEqual(jeu:resultat(), "1/2-1/2", "resultat 1/2-1/2")
end))
push(helpers.runTest("traversal : elimination avec bonus de la plus forte piece restante", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 5, "sentinelle", 1)
  jeu:poser(1, 10, "explorateur", 1)
  jeu:poser(5, 6, "explorateur", 2)
  local c = trouver(jeu:coups(), 5, 5, 5, 6, "attaque")
  helpers.assertTrue(c ~= nil, "attaque proposee")
  helpers.assertFalse(jeu:fin(), "partie en cours avant l'attaque")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "partie finie par elimination")
  local f = jeu:fini()
  helpers.assertEqual(f.raison, "elimination", "raison elimination")
  helpers.assertEqual(jeu:score(1), 3, "camp 1 : bonus de la sentinelle restante (3)")
  helpers.assertEqual(jeu:score(2), 0, "camp 2 : aucun bonus")
  helpers.assertEqual(f.vainqueur, 1, "le camp 1 gagne")
  return helpers.assertEqual(jeu:resultat(), "1-0", "resultat 1-0")
end))
push(helpers.runTest("traversal : coups! vide apres la fin", function()
  local j1 = Traversal.vide(plat(), 1)
  j1:poser(5, 2, "sentinelle", 1)
  j1:poser(1, 1, "explorateur", 2)
  local s1 = trouver(j1:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(s1 ~= nil, "sortie sentinelle proposee")
  j1:jouer(s1)
  helpers.assertTrue(j1:fin(), "fin sentinelle")
  helpers.assertEqual(#j1:coups(), 0, "coups! vide apres sentinelle")
  local j2 = Traversal.vide(plat(), 1)
  j2:poser(5, 2, "explorateur", 1)
  j2:poser(1, 10, "sentinelle", 1)
  j2:poser(5, 9, "explorateur", 2)
  j2:poser(1, 1, "sentinelle", 2)
  local a1 = trouver(j2:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(a1 ~= nil, "premiere sortie proposee")
  j2:jouer(a1)
  local a2 = trouver(j2:coups(), 5, 9, 5, 11, "sortie")
  helpers.assertTrue(a2 ~= nil, "seconde sortie proposee")
  j2:jouer(a2)
  helpers.assertTrue(j2:fin(), "fin deux_pieces")
  helpers.assertEqual(#j2:coups(), 0, "coups! vide apres deux_pieces")
  local j3 = Traversal.vide(plat(), 1)
  j3:poser(5, 5, "sentinelle", 1)
  j3:poser(1, 10, "explorateur", 1)
  j3:poser(5, 6, "explorateur", 2)
  local e1 = trouver(j3:coups(), 5, 5, 5, 6, "attaque")
  helpers.assertTrue(e1 ~= nil, "attaque proposee")
  j3:jouer(e1)
  helpers.assertTrue(j3:fin(), "fin elimination")
  return helpers.assertEqual(#j3:coups(), 0, "coups! vide apres elimination")
end))
push(helpers.runTest("traversal : annuler! restaure fin et scores apres chaque fin", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "sentinelle", 1)
  jeu:poser(1, 10, "explorateur", 1)
  jeu:poser(1, 1, "explorateur", 2)
  local c = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "fin sentinelle")
  jeu:annuler()
  helpers.assertFalse(jeu:fin(), "plus de fin apres annuler (sentinelle)")
  helpers.assertTrue(jeu:fini() == nil, "fini! nil (sentinelle)")
  helpers.assertTrue(jeu:resultat() == nil, "resultat nil (sentinelle)")
  helpers.assertEqual(jeu:score(1), 0, "score camp 1 restaure (sentinelle)")
  helpers.assertEqual(jeu:score(2), 0, "score camp 2 restaure (sentinelle)")
  helpers.assertTrue(jeu:piece(5, 2) ~= nil, "piece restauree (sentinelle)")
  helpers.assertEqual(jeu:joueur(), 1, "trait restaure (sentinelle)")
  local deux = Traversal.vide(plat(), 1)
  deux:poser(5, 2, "explorateur", 1)
  deux:poser(1, 10, "sentinelle", 1)
  deux:poser(5, 9, "avant_garde", 2)
  deux:poser(1, 1, "explorateur", 2)
  local d1 = trouver(deux:coups(), 5, 2, 5, 0, "sortie")
  deux:jouer(d1)
  local s1avant, s2avant = deux:score(1), deux:score(2)
  local d2 = trouver(deux:coups(), 5, 9, 5, 11, "sortie")
  deux:jouer(d2)
  helpers.assertTrue(deux:fin(), "fin deux_pieces")
  deux:annuler()
  helpers.assertFalse(deux:fin(), "plus de fin apres annuler (deux_pieces)")
  helpers.assertTrue(deux:fini() == nil, "fini! nil (deux_pieces)")
  helpers.assertTrue(deux:resultat() == nil, "resultat nil (deux_pieces)")
  helpers.assertEqual(deux:score(1), s1avant, "score camp 1 restaure (deux_pieces)")
  helpers.assertEqual(deux:score(2), s2avant, "score camp 2 restaure (deux_pieces)")
  helpers.assertTrue(deux:piece(5, 9) ~= nil, "piece restauree (deux_pieces)")
  helpers.assertEqual(deux:joueur(), 2, "trait restaure (deux_pieces)")
  local elim = Traversal.vide(plat(), 1)
  elim:poser(5, 5, "sentinelle", 1)
  elim:poser(1, 10, "explorateur", 1)
  elim:poser(5, 6, "explorateur", 2)
  local e = trouver(elim:coups(), 5, 5, 5, 6, "attaque")
  elim:jouer(e)
  helpers.assertTrue(elim:fin(), "fin elimination")
  helpers.assertEqual(elim:score(1), 3, "bonus applique avant annuler")
  elim:annuler()
  helpers.assertFalse(elim:fin(), "plus de fin apres annuler (elimination)")
  helpers.assertTrue(elim:fini() == nil, "fini! nil (elimination)")
  helpers.assertTrue(elim:resultat() == nil, "resultat nil (elimination)")
  helpers.assertEqual(elim:score(1), 0, "score camp 1 restaure, bonus retire")
  helpers.assertEqual(elim:score(2), 0, "score camp 2 restaure")
  helpers.assertTrue(elim:piece(5, 5) ~= nil, "attaquant restaure")
  helpers.assertTrue(elim:piece(5, 6) ~= nil, "prise restauree")
  return helpers.assertEqual(elim:joueur(), 1, "trait restaure (elimination)")
end))
push(helpers.runTest("traversal : limite 200 = victoire aux points", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "sentinelle", 1)
  jeu:poser(8, 8, "explorateur", 2)
  jeu:poser(1, 1, "sentinelle", 2)
  local c1 = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(c1 ~= nil, "sortie proposee")
  jeu:jouer(c1)
  helpers.assertFalse(jeu:fin(), "pas de fin apres une seule sortie")
  helpers.assertEqual(jeu:score(1), 1, "score camp 1")
  jeu.nb_coups = 199
  local c2 = trouver(jeu:coups(), 1, 1, 1, 2, "pas")
  helpers.assertTrue(c2 ~= nil, "pas propose pour le camp 2")
  jeu:jouer(c2)
  helpers.assertEqual(jeu.nb_coups, 200, "200e pli")
  helpers.assertTrue(jeu:fin(), "partie finie a 200 plis")
  local f = jeu:fini()
  helpers.assertEqual(f.vainqueur, 1, "le camp 1 gagne aux points")
  helpers.assertEqual(f.raison, "limite", "raison limite")
  helpers.assertEqual(f.detail, "points", "detail points")
  return helpers.assertEqual(jeu:resultat(), "1-0", "resultat 1-0")
end))
push(helpers.runTest("traversal : limite 200 = victoire a l'avancee", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "sentinelle", 1)
  jeu:poser(5, 8, "explorateur", 2)
  jeu:poser(1, 1, "sentinelle", 2)
  jeu.nb_coups = 199
  local c = trouver(jeu:coups(), 1, 10, 1, 9, "pas")
  helpers.assertTrue(c ~= nil, "pas propose pour le camp 1")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "partie finie a 200 plis")
  local f = jeu:fini()
  helpers.assertEqual(f.vainqueur, 1, "le camp 1 gagne a l'avancee (distance 1 contre 2)")
  helpers.assertEqual(f.raison, "limite", "raison limite")
  helpers.assertEqual(f.detail, "avancee", "detail avancee")
  return helpers.assertEqual(jeu:resultat(), "1-0", "resultat 1-0")
end))
push(helpers.runTest("traversal : limite 200 = avancee departagee par la force", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 3, "sentinelle", 1)
  jeu:poser(1, 10, "explorateur", 1)
  jeu:poser(5, 8, "explorateur", 2)
  jeu:poser(1, 1, "explorateur", 2)
  jeu.nb_coups = 199
  local c = trouver(jeu:coups(), 1, 10, 2, 10, "pas")
  helpers.assertTrue(c ~= nil, "pas propose pour le camp 1")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "partie finie a 200 plis")
  local f = jeu:fini()
  helpers.assertEqual(f.vainqueur, 1, "le camp 1 gagne (sentinelle contre explorateur a distance 2)")
  helpers.assertEqual(f.raison, "limite", "raison limite")
  return helpers.assertEqual(f.detail, "avancee", "detail avancee")
end))
push(helpers.runTest("traversal : limite 200 = nulle si egalite complete", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "sentinelle", 1)
  jeu:poser(5, 9, "explorateur", 2)
  jeu:poser(1, 1, "sentinelle", 2)
  jeu.nb_coups = 199
  local c = trouver(jeu:coups(), 1, 10, 1, 9, "pas")
  helpers.assertTrue(c ~= nil, "pas propose pour le camp 1")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "partie finie a 200 plis")
  local f = jeu:fini()
  helpers.assertEqual(f.vainqueur, "nulle", "egalite distance 1 et force 1 = nulle")
  helpers.assertEqual(f.raison, "limite", "raison limite")
  helpers.assertTrue(f.detail == nil, "detail nil")
  return helpers.assertEqual(jeu:resultat(), "1/2-1/2", "resultat 1/2-1/2")
end))
push(helpers.runTest("traversal : pas de fin a 199 coups", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(2, 5, "explorateur", 1)
  jeu:poser(1, 10, "sentinelle", 1)
  jeu:poser(9, 5, "explorateur", 2)
  jeu:poser(10, 1, "sentinelle", 2)
  jeu.nb_coups = 198
  local c1 = trouver(jeu:coups(), 2, 5, 2, 4, "pas")
  helpers.assertTrue(c1 ~= nil, "pas propose (coup 199)")
  jeu:jouer(c1)
  helpers.assertEqual(jeu.nb_coups, 199, "199e pli")
  helpers.assertFalse(jeu:fin(), "pas de fin a 199 coups")
  local c2 = trouver(jeu:coups(), 9, 5, 9, 6, "pas")
  helpers.assertTrue(c2 ~= nil, "pas propose (coup 200)")
  jeu:jouer(c2)
  helpers.assertEqual(jeu.nb_coups, 200, "200e pli")
  helpers.assertTrue(jeu:fin(), "fin a 200 coups")
  return helpers.assertEqual(jeu:fini().raison, "limite", "raison limite")
end))
local sequence_repetition = {
  {
    4,
    5,
    5,
    5
  },
  {
    7,
    7,
    7,
    6
  },
  {
    5,
    5,
    5,
    6
  },
  {
    7,
    6,
    7,
    7
  },
  {
    5,
    6,
    5,
    5
  },
  {
    7,
    7,
    7,
    6
  },
  {
    5,
    5,
    5,
    6
  },
  {
    7,
    6,
    7,
    7
  },
  {
    5,
    6,
    5,
    5
  },
  {
    7,
    7,
    7,
    6
  },
  {
    5,
    5,
    5,
    6
  },
  {
    7,
    6,
    7,
    7
  }
}
push(helpers.runTest("traversal : repetition = nulle au 12e coup, pas avant", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(4, 5, "explorateur", 1)
  jeu:poser(7, 7, "explorateur", 2)
  helpers.assertEqual(#jeu.historique, 1, "l'historique contient la position initiale")
  for i, m in ipairs(sequence_repetition) do
    local c = trouver(jeu:coups(), m[1], m[2], m[3], m[4], "pas")
    helpers.assertTrue(c ~= nil, "pas propose (coup " .. tostring(i) .. ")")
    jeu:jouer(c)
    if i < 12 then
      helpers.assertFalse(jeu:fin(), "pas de fin avant le 12e coup (coup " .. tostring(i) .. ")")
      helpers.assertEqual(#jeu.historique, i + 1, "une cle par coup (coup " .. tostring(i) .. ")")
    end
  end
  helpers.assertTrue(jeu:fin(), "partie finie au 12e coup")
  local f = jeu:fini()
  helpers.assertEqual(f.vainqueur, "nulle", "repetition = nulle")
  helpers.assertEqual(f.raison, "repetition", "raison repetition")
  helpers.assertEqual(jeu:resultat(), "1/2-1/2", "resultat 1/2-1/2")
  return helpers.assertEqual(#jeu.historique, 13, "position initiale + 12 cles")
end))
push(helpers.runTest("traversal : repetition passant par la position initiale = nulle au 12e coup", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(4, 5, "explorateur", 1)
  jeu:poser(7, 7, "explorateur", 2)
  local cycle = {
    {
      4,
      5,
      5,
      5
    },
    {
      7,
      7,
      7,
      6
    },
    {
      5,
      5,
      4,
      5
    },
    {
      7,
      6,
      7,
      7
    }
  }
  for i = 1, 12 do
    local m = cycle[(i - 1) % 4 + 1]
    local c = trouver(jeu:coups(), m[1], m[2], m[3], m[4], "pas")
    helpers.assertTrue(c ~= nil, "pas propose (coup " .. tostring(i) .. ")")
    jeu:jouer(c)
    if i < 12 then
      helpers.assertFalse(jeu:fin(), "pas de fin avant le 12e coup (coup " .. tostring(i) .. ")")
    end
  end
  helpers.assertTrue(jeu:fin(), "nulle au 12e coup")
  return helpers.assertEqual(jeu:fini().raison, "repetition", "raison repetition")
end))
local blocage_H
blocage_H = function()
  local H = plat()
  H[5][4] = 2
  H[5][6] = 2
  H[4][5] = 2
  H[6][5] = 2
  return H
end
push(helpers.runTest("traversal : blocage = le camp bloque perd", function()
  local jeu = Traversal.vide(blocage_H(), 1)
  jeu:poser(5, 5, "sentinelle", 2)
  jeu:poser(4, 5, "sentinelle", 1)
  jeu:poser(6, 5, "sentinelle", 1)
  jeu:poser(5, 4, "sentinelle", 1)
  jeu:poser(5, 6, "sentinelle", 1)
  jeu:poser(1, 1, "explorateur", 1)
  local c = trouver(jeu:coups(), 1, 1, 1, 2, "pas")
  helpers.assertTrue(c ~= nil, "pas propose pour le camp 1")
  helpers.assertFalse(jeu:fin(), "partie en cours avant le coup")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "partie finie par blocage")
  local f = jeu:fini()
  helpers.assertEqual(f.vainqueur, 1, "le camp 1 gagne, le camp 2 bloque perd")
  helpers.assertEqual(f.raison, "blocage", "raison blocage")
  return helpers.assertEqual(jeu:resultat(), "1-0", "resultat 1-0")
end))
push(helpers.runTest("traversal : annuler! restaure fin et historique apres limite, repetition, blocage", function()
  local jeu = Traversal.vide(plat(), 1)
  jeu:poser(5, 2, "explorateur", 1)
  jeu:poser(1, 10, "sentinelle", 1)
  jeu:poser(8, 8, "explorateur", 2)
  jeu:poser(1, 1, "sentinelle", 2)
  local s = trouver(jeu:coups(), 5, 2, 5, 0, "sortie")
  jeu:jouer(s)
  jeu.nb_coups = 199
  local h_limite = #jeu.historique
  local c = trouver(jeu:coups(), 1, 1, 1, 2, "pas")
  jeu:jouer(c)
  helpers.assertTrue(jeu:fin(), "fin limite")
  helpers.assertEqual(jeu:fini().raison, "limite", "raison limite")
  jeu:annuler()
  helpers.assertFalse(jeu:fin(), "plus de fin apres annuler (limite)")
  helpers.assertTrue(jeu:fini() == nil, "fini! nil (limite)")
  helpers.assertTrue(jeu:resultat() == nil, "resultat nil (limite)")
  helpers.assertEqual(#jeu.historique, h_limite, "historique restaure (limite)")
  helpers.assertEqual(jeu.nb_coups, 199, "compteur restaure (limite)")
  helpers.assertEqual(jeu:joueur(), 2, "trait restaure (limite)")
  helpers.assertEqual(jeu:score(1), 1, "score camp 1 conserve (limite)")
  local rep = Traversal.vide(plat(), 1)
  rep:poser(4, 5, "explorateur", 1)
  rep:poser(7, 7, "explorateur", 2)
  for i, m in ipairs(sequence_repetition) do
    local rc = trouver(rep:coups(), m[1], m[2], m[3], m[4], "pas")
    helpers.assertTrue(rc ~= nil, "pas propose en repetition (coup " .. tostring(i) .. ")")
    if i < 12 then
      rep:jouer(rc)
    else
      local h_rep = #rep.historique
      helpers.assertEqual(h_rep, 12, "12 cles avant le 12e coup")
      rep:jouer(rc)
      helpers.assertTrue(rep:fin(), "fin repetition")
      helpers.assertEqual(rep:fini().raison, "repetition", "raison repetition")
      rep:annuler()
      helpers.assertFalse(rep:fin(), "plus de fin apres annuler (repetition)")
      helpers.assertTrue(rep:fini() == nil, "fini! nil (repetition)")
      helpers.assertEqual(#rep.historique, h_rep, "historique restaure (repetition)")
      helpers.assertEqual(rep:joueur(), 2, "trait restaure (repetition)")
    end
  end
  local bl = Traversal.vide(blocage_H(), 1)
  bl:poser(5, 5, "sentinelle", 2)
  bl:poser(4, 5, "sentinelle", 1)
  bl:poser(6, 5, "sentinelle", 1)
  bl:poser(5, 4, "sentinelle", 1)
  bl:poser(5, 6, "sentinelle", 1)
  bl:poser(1, 1, "explorateur", 1)
  local h_bl = #bl.historique
  local bc = trouver(bl:coups(), 1, 1, 1, 2, "pas")
  bl:jouer(bc)
  helpers.assertTrue(bl:fin(), "fin blocage")
  helpers.assertEqual(bl:fini().raison, "blocage", "raison blocage")
  bl:annuler()
  helpers.assertFalse(bl:fin(), "plus de fin apres annuler (blocage)")
  helpers.assertTrue(bl:fini() == nil, "fini! nil (blocage)")
  helpers.assertEqual(#bl.historique, h_bl, "historique restaure (blocage)")
  return helpers.assertEqual(bl:joueur(), 1, "trait restaure (blocage)")
end))
push(helpers.runTest("traversal : jetons du journal (pas, attaque, sorties)", function()
  local pas = Traversal.vide(plat(), 1)
  pas:poser(5, 10, "explorateur", 1)
  local c = trouver(pas:coups(), 5, 10, 5, 9, "pas")
  helpers.assertTrue(c ~= nil, "pas propose")
  helpers.assertEqual(pas:jeton(c), "e1e2", "jeton d'un pas (y moteur 10 = rangee 1)")
  local att = Traversal.vide(plat(), 1)
  att:poser(5, 10, "sentinelle", 1)
  att:poser(5, 9, "explorateur", 2)
  local a = trouver(att:coups(), 5, 10, 5, 9, "attaque")
  helpers.assertTrue(a ~= nil, "attaque proposee")
  helpers.assertEqual(att:jeton(a), "e1xe2", "jeton d'une attaque (le x est decoratif)")
  local s1 = Traversal.vide(plat(), 1)
  s1:poser(5, 1, "explorateur", 1)
  local o1 = trouver(s1:coups(), 5, 1, 5, 0, "sortie")
  helpers.assertTrue(o1 ~= nil, "sortie du camp 1 proposee")
  helpers.assertEqual(s1:jeton(o1), "e10e11", "sortie du camp 1 : rangee virtuelle 11")
  local s2 = Traversal.vide(plat(), 2)
  s2:poser(5, 10, "explorateur", 2)
  local o2 = trouver(s2:coups(), 5, 10, 5, 11, "sortie")
  helpers.assertTrue(o2 ~= nil, "sortie du camp 2 proposee")
  return helpers.assertEqual(s2:jeton(o2), "e1e0", "sortie du camp 2 : rangee virtuelle 0")
end))
push(helpers.runTest("traversal : coup_depuis_jeton aller-retour sur la position de depart", function()
  local jeu = Traversal.depuis_hauteurs(plat())
  local coups = jeu:coups()
  helpers.assertTrue(#coups > 0, "des coups au depart")
  local vus = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    local jeton = jeu:jeton(c)
    helpers.assertFalse(vus[jeton], "jeton unique : " .. tostring(jeton))
    vus[jeton] = true
    local r = jeu:coup_depuis_jeton(jeton)
    helpers.assertTrue(r ~= nil, "jeton relu : " .. tostring(jeton))
    helpers.assertEqual(tostring(r.x1) .. "," .. tostring(r.y1) .. "," .. tostring(r.x2) .. "," .. tostring(r.y2) .. "," .. tostring(r.genre), tostring(c.x1) .. "," .. tostring(c.y1) .. "," .. tostring(c.x2) .. "," .. tostring(c.y2) .. "," .. tostring(c.genre), "meme coup pour " .. tostring(jeton))
  end
  helpers.assertTrue(jeu:coup_depuis_jeton("zz9") == nil, "jeton inconnu : nil")
  return helpers.assertTrue(jeu:coup_depuis_jeton("") == nil, "jeton vide : nil")
end))
push(helpers.runTest("traversal : exporter!/importer aller-retour", function()
  local neuf = Traversal.commencer({
    mode = "plaines",
    graine = 20261020
  })
  local texte_vide = neuf:exporter()
  local vide, e0 = Traversal.importer(texte_vide)
  helpers.assertTrue(vide ~= nil, "import d'une partie sans coup : " .. tostring(e0))
  helpers.assertEqual(vide:exporter(), texte_vide, "export identique, journal vide")
  local jeu = Traversal.commencer({
    mode = "montagnes",
    graine = 20261020
  })
  helpers.assertEqual(jeu.mode, "montagnes", "mode memorise")
  helpers.assertEqual(jeu.graine, 20261020, "graine memorisee")
  local rejoues = 0
  for i = 1, 6 do
    local coups = jeu:coups()
    if #coups == 0 then
      break
    end
    jeu:jouer(coups[aleatoire(#coups)])
    rejoues = rejoues + 1
  end
  helpers.assertTrue(rejoues > 0, "des coups ont ete joues")
  helpers.assertEqual(#jeu:coups_joues(), rejoues, "un jeton par coup joue")
  local texte = jeu:exporter()
  local importe, err = Traversal.importer(texte)
  helpers.assertTrue(importe ~= nil, "import reussi : " .. tostring(err))
  helpers.assertEqual(importe:exporter(), texte, "meme export apres import")
  local h1a, h2a = jeu:hachage()
  local h1b, h2b = importe:hachage()
  helpers.assertEqual(h1b, h1a, "h1 identique apres import")
  helpers.assertEqual(h2b, h2a, "h2 identique apres import")
  helpers.assertEqual(#importe:coups_joues(), rejoues, "meme journal")
  helpers.assertEqual(concat(importe:coups_joues(), "|"), concat(jeu:coups_joues(), "|"), "memes jetons")
  helpers.assertEqual(importe:joueur(), jeu:joueur(), "meme camp au trait")
  helpers.assertEqual(importe:score(1), jeu:score(1), "meme score camp 1")
  helpers.assertEqual(importe:score(2), jeu:score(2), "meme score camp 2")
  helpers.assertEqual(importe.mode, jeu.mode, "meme mode")
  helpers.assertEqual(importe.graine, jeu.graine, "meme graine")
  importe:annuler()
  helpers.assertEqual(#importe:coups_joues(), rejoues - 1, "journal depile par annuler!")
  local texte_court = importe:exporter()
  local relu, err2 = Traversal.importer(texte_court)
  helpers.assertTrue(relu ~= nil, "reimport apres annuler! : " .. tostring(err2))
  return helpers.assertEqual(relu:exporter(), texte_court, "toujours reimportable")
end))
push(helpers.runTest("traversal : importer refuse un jeton illegal et un texte mal forme", function()
  local base = Traversal.commencer({
    mode = "plaines",
    graine = 20261020
  })
  local texte = base:exporter()
  local mauvais, err = Traversal.importer("n'importe quoi")
  helpers.assertTrue(mauvais == nil, "texte mal forme refuse")
  helpers.assertTrue(err ~= nil, "message d'erreur pour le texte mal forme")
  local rien, err_vide = Traversal.importer("")
  helpers.assertTrue(rien == nil, "texte vide refuse")
  local entete = decouper(texte)
  entete[1] = "un montagnes"
  local r1, e1 = Traversal.importer(concat(entete, "\n"))
  helpers.assertTrue(r1 == nil, "en-tete invalide refuse")
  helpers.assertTrue(e1 ~= nil, "message d'erreur pour l'en-tete")
  local court = decouper(texte)
  court[12] = nil
  local r2, e2 = Traversal.importer(concat(court, "\n"))
  helpers.assertTrue(r2 == nil, "nombre de lignes invalide refuse")
  helpers.assertTrue(e2 ~= nil, "message d'erreur pour le nombre de lignes")
  local relief = decouper(texte)
  relief[5] = "abc"
  local r3, e3 = Traversal.importer(concat(relief, "\n"))
  helpers.assertTrue(r3 == nil, "hauteurs invalides refusees")
  helpers.assertTrue(e3 ~= nil, "message d'erreur pour les hauteurs")
  local illegal = decouper(texte)
  illegal[2] = "a1a2"
  local r4, e4 = Traversal.importer(concat(illegal, "\n"))
  helpers.assertTrue(r4 == nil, "jeton illegal refuse")
  helpers.assertTrue((e4 or ""):find("jeton") ~= nil, "message d'erreur du jeton illegal : " .. tostring(e4))
  local r5, e5 = Traversal.rejouer(plat(), 1, {
    "a1a2"
  })
  helpers.assertTrue(r5 == nil, "rejouer refuse un jeton illegal")
  helpers.assertTrue(e5 ~= nil, "message d'erreur de rejouer")
  local r6 = Traversal.rejouer(plat(), 1, { })
  helpers.assertTrue(r6 ~= nil, "rejouer sans jeton : position de depart")
  return helpers.assertEqual(r6:exporter(), (Traversal.depuis_hauteurs(plat())):exporter(), "position de depart reconstruite")
end))
push(helpers.runTest("traversal : commencer deterministe pour une graine", function()
  local a = Traversal.commencer({
    mode = "aleatoire",
    graine = 12345
  })
  local b = Traversal.commencer({
    mode = "aleatoire",
    graine = 12345
  })
  local c = Traversal.commencer({
    mode = "aleatoire",
    graine = 54321
  })
  helpers.assertTrue(a.mode ~= "aleatoire", "le mode aleatoire est resolu")
  helpers.assertEqual(b.mode, a.mode, "meme mode resolu pour la meme graine")
  helpers.assertEqual(a.graine, 12345, "graine memorisee")
  helpers.assertEqual(b:exporter(), a:exporter(), "meme partie pour la meme graine")
  local h1a, h2a = a:hachage()
  local h1b, h2b = b:hachage()
  helpers.assertEqual(h1b, h1a, "meme h1 pour la meme graine")
  helpers.assertEqual(h2b, h2a, "meme h2 pour la meme graine")
  helpers.assertTrue(c:exporter() ~= a:exporter(), "graine differente : carte differente")
  local plat1 = Traversal.commencer({
    mode = "plat",
    graine = 1
  })
  local plat2 = Traversal.commencer({
    mode = "plat",
    graine = 2
  })
  helpers.assertEqual(plat1.mode, "plat", "mode concret conserve")
  return helpers.assertEqual(serialiser(plat2), serialiser(plat1), "le mode plat ignore la graine")
end))
push(helpers.runTest("traversal : hachage egal par deux chemins (transposition)", function()
  local construire
  construire = function()
    local j = Traversal.vide(plat(), 1)
    j:poser(4, 5, "explorateur", 1)
    j:poser(3, 5, "explorateur", 1)
    j:poser(7, 7, "explorateur", 2)
    j:poser(8, 7, "explorateur", 2)
    return j
  end
  local jouer_par
  jouer_par = function(j, x1, y1, x2, y2)
    local c = trouver(j:coups(), x1, y1, x2, y2, "pas")
    helpers.assertTrue(c ~= nil, "pas " .. tostring(x1) .. "," .. tostring(y1) .. " -> " .. tostring(x2) .. "," .. tostring(y2) .. " propose")
    return j:jouer(c)
  end
  local a = construire()
  jouer_par(a, 4, 5, 4, 4)
  jouer_par(a, 7, 7, 7, 6)
  jouer_par(a, 3, 5, 3, 4)
  jouer_par(a, 8, 7, 8, 6)
  local b = construire()
  jouer_par(b, 3, 5, 3, 4)
  jouer_par(b, 8, 7, 8, 6)
  jouer_par(b, 4, 5, 4, 4)
  jouer_par(b, 7, 7, 7, 6)
  helpers.assertEqual(serialiser(b), serialiser(a), "memes pieces par les deux chemins")
  local h1a, h2a = a:hachage()
  local h1b, h2b = b:hachage()
  helpers.assertEqual(h1b, h1a, "meme h1 par transposition")
  helpers.assertEqual(h2b, h2a, "meme h2 par transposition")
  helpers.assertEqual(#a:coups_joues(), #b:coups_joues(), "meme nombre de coups")
  helpers.assertTrue(concat(a:coups_joues(), "|") ~= concat(b:coups_joues(), "|"), "les journaux different, les positions non")
  local a3 = a:coups()[1]
  a:jouer(a3)
  local h1c, h2c = a:hachage()
  return helpers.assertTrue(h1c ~= h1a or h2c ~= h2a, "le hachage change apres un coup")
end))
push(helpers.runTest("traversal : hachage restaure par annuler! sur 100 coups", function()
  local jeu = Traversal.depuis_hauteurs(plat())
  for i = 1, 100 do
    local coups = jeu:coups()
    if #coups == 0 then
      jeu = Traversal.depuis_hauteurs(plat())
      coups = jeu:coups()
    end
    helpers.assertTrue(#coups > 0, "toujours au moins un coup")
    local c = coups[aleatoire(#coups)]
    local h1, h2 = jeu:hachage()
    jeu:jouer(c)
    local h1p, h2p = jeu:hachage()
    helpers.assertTrue(h1p ~= h1 or h2p ~= h2, "le hachage change apres le coup " .. tostring(i))
    jeu:annuler()
    local r1, r2 = jeu:hachage()
    helpers.assertEqual(r1, h1, "h1 restaure par annuler (coup " .. tostring(i) .. ")")
    helpers.assertEqual(r2, h2, "h2 restaure par annuler (coup " .. tostring(i) .. ")")
    if i % 5 == 0 then
      jeu:jouer(coups[aleatoire(#coups)])
    end
  end
  return true
end))
push(helpers.runTest("traversal : evaluer! antisymetrique et nul sur position symetrique", function()
  local sym = Traversal.depuis_hauteurs(plat())
  helpers.assertEqual(sym:evaluer(), 0, "position de depart symetrique : evaluation nulle")
  local a = Traversal.vide(plat(), 1)
  a:poser(5, 5, "explorateur", 1)
  a:poser(8, 8, "avant_garde", 2)
  local b = Traversal.vide(plat(), 2)
  b:poser(6, 6, "explorateur", 2)
  b:poser(3, 3, "avant_garde", 1)
  helpers.assertEqual(b:evaluer(), a:evaluer(), "position miroir : meme valeur")
  local c = Traversal.vide(plat(), 1)
  c:poser(6, 6, "explorateur", 2)
  c:poser(3, 3, "avant_garde", 1)
  helpers.assertEqual(a:evaluer() + c:evaluer(), 0, "antisymetrie exacte")
  local proche = Traversal.vide(plat(), 1)
  proche:poser(5, 2, "explorateur", 1)
  local loin = Traversal.vide(plat(), 1)
  loin:poser(5, 10, "explorateur", 1)
  helpers.assertTrue(proche:evaluer() > loin:evaluer(), "une piece avancee vaut plus")
  local seul = Traversal.vide(plat(), 1)
  seul:poser(5, 10, "explorateur", 1)
  local garni = Traversal.vide(plat(), 1)
  garni:poser(5, 10, "explorateur", 1)
  garni:poser(5, 1, "sentinelle", 2)
  helpers.assertTrue(seul:evaluer() > garni:evaluer(), "le materiel adverse compte")
  local gagne = Traversal.vide(plat(), 1)
  gagne:poser(5, 2, "sentinelle", 1)
  gagne:poser(1, 1, "explorateur", 2)
  local sortie = trouver(gagne:coups(), 5, 2, 5, 0, "sortie")
  helpers.assertTrue(sortie ~= nil, "sortie de la sentinelle proposee")
  local avant_sortie = gagne:evaluer()
  gagne:jouer(sortie)
  helpers.assertTrue(gagne:fin(), "partie finie")
  helpers.assertEqual(gagne:joueur(), 2, "le camp 2 est au trait")
  helpers.assertEqual(gagne:evaluer(), -Recherche.MAT, "MAT negatif pour le camp au trait perdant")
  gagne:annuler()
  helpers.assertEqual(gagne:evaluer(), avant_sortie, "evaluation restauree par annuler!")
  helpers.assertTrue(avant_sortie > 0, "le camp 1 est mieux avant la sortie (materiel)")
  local nulle = Traversal.vide(plat(), 1)
  nulle:poser(5, 2, "explorateur", 1)
  nulle:poser(1, 10, "sentinelle", 1)
  nulle:poser(5, 9, "explorateur", 2)
  nulle:poser(1, 1, "sentinelle", 2)
  local n1 = trouver(nulle:coups(), 5, 2, 5, 0, "sortie")
  nulle:jouer(n1)
  local n2 = trouver(nulle:coups(), 5, 9, 5, 11, "sortie")
  nulle:jouer(n2)
  helpers.assertTrue(nulle:fin(), "partie finie (deux pieces)")
  helpers.assertEqual(nulle:fini().vainqueur, "nulle", "nulle")
  return helpers.assertEqual(nulle:evaluer(), 0, "evaluation nulle pour une partie nulle")
end))
push(helpers.runTest("traversal : Recherche.meilleur_coup profondeur 2", function()
  local jeu = Traversal.commencer({
    mode = "plaines",
    graine = 20261020
  })
  local avant = jeu:exporter()
  local coups = jeu:coups()
  helpers.assertTrue(#coups > 0, "des coups disponibles")
  local coup = Recherche.meilleur_coup(jeu, {
    profondeur = 2
  })
  helpers.assertTrue(coup ~= nil, "un coup est trouve")
  helpers.assertTrue(trouver(coups, coup.x1, coup.y1, coup.x2, coup.y2, coup.genre) ~= nil, "le coup rendu est un coup legal de la position")
  helpers.assertEqual(jeu:exporter(), avant, "position inchangee apres la recherche")
  local h1a, h2a = jeu:hachage()
  local h1b, h2b = jeu:hachage()
  helpers.assertEqual(h1b, h1a, "h1 stable")
  helpers.assertEqual(h2b, h2a, "h2 stable")
  return helpers.assertEqual(#jeu:coups_joues(), 0, "aucun jeton ajoute par la recherche")
end))
push(helpers.runTest("traversal : le hachage distingue le type de la piece sortie", function()
  local hs
  do
    local _accum_0 = { }
    local _len_0 = 1
    for y = 1, 10 do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for x = 1, 10 do
          _accum_1[_len_1] = 0
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    hs = _accum_0
  end
  local a = Traversal.vide(hs, 1)
  a:poser(5, 1, "explorateur", 1)
  a:poser(9, 9, "sentinelle", 1)
  a:poser(1, 1, "sentinelle", 2)
  local b = Traversal.vide(hs, 1)
  b:poser(5, 1, "avant_garde", 1)
  b:poser(9, 9, "sentinelle", 1)
  b:poser(1, 1, "sentinelle", 2)
  local _list_0 = {
    a,
    b
  }
  for _index_0 = 1, #_list_0 do
    local jeu = _list_0[_index_0]
    local _list_1 = jeu:coups()
    for _index_1 = 1, #_list_1 do
      local c = _list_1[_index_1]
      if c.genre == "sortie" and c.x1 == 5 then
        jeu:jouer(c)
        break
      end
    end
  end
  helpers.assertFalse(a:fin(), "partie en cours (a)")
  helpers.assertFalse(b:fin(), "partie en cours (b)")
  local a1, a2 = a:hachage()
  local b1, b2 = b:hachage()
  return helpers.assertTrue((a1 ~= b1 or a2 ~= b2), "hachages differents")
end))
local alea
alea = function(graine)
  local etat = graine
  return function(n)
    etat = (etat * 1103515245 + 12345) % 2147483648
    return etat % n + 1
  end
end
push(helpers.runTest("traversal : hachage incremental == recalcul complet (300 coups)", function()
  for g = 1, 3 do
    local jeu = Traversal.commencer({
      mode = "montagnes",
      graine = g
    })
    local r = alea(g)
    for i = 1, 300 do
      if jeu:fin() then
        break
      end
      local cs = jeu:coups()
      if r(4) == 1 and #jeu.pile > 0 then
        jeu:annuler()
      else
        jeu:jouer(cs[r(#cs)])
      end
      local a1, a2 = jeu:hachage()
      local b1, b2 = Traversal.hachage_reference(jeu)
      helpers.assertTrue(a1 == b1 and a2 == b2, "hachage coherent (graine " .. tostring(g) .. ", coup " .. tostring(i) .. ")")
    end
  end
end))
push(helpers.runTest("traversal : parcours a seaux == parcours de reference (200 positions)", function()
  local n = 0
  for g = 1, 4 do
    local jeu = Traversal.commencer({
      mode = "vallees",
      graine = 10 + g
    })
    local r = alea(100 + g)
    for i = 1, 50 do
      if jeu:fin() then
        break
      end
      for y = 1, 10 do
        for x = 1, 10 do
          local p = jeu:piece(x, y)
          if p then
            local mv = ({
              explorateur = 5,
              avant_garde = 4,
              sentinelle = 3
            })[p.type]
            local d1, e1 = jeu:parcours(x, y, mv, p.camp)
            local d2, e2 = Traversal.parcours_reference(jeu, x, y, mv, p.camp)
            for yy = 1, 10 do
              for xx = 1, 10 do
                local ok = (d1[yy][xx] == d2[yy][xx] or (d1[yy][xx] > mv and d2[yy][xx] > mv)) and (e1[yy][xx] == e2[yy][xx] or (e1[yy][xx] > mv and e2[yy][xx] > mv))
                helpers.assertTrue(ok, "couts identiques en " .. tostring(xx) .. "," .. tostring(yy) .. " depuis " .. tostring(x) .. "," .. tostring(y))
              end
            end
          end
        end
      end
      n = n + 1
      local cs = jeu:coups()
      jeu:jouer(cs[r(#cs)])
    end
  end
  return helpers.assertTrue(n >= 100, "assez de positions comparees (" .. tostring(n) .. ")")
end))
push(helpers.runTest("traversal : a_un_coup! == liste recalculee (parties aleatoires)", function()
  local modes = {
    "plat",
    "plaines",
    "vallees",
    "montagnes"
  }
  local positions = 0
  for g = 1, 8 do
    local jeu = Traversal.commencer({
      mode = modes[(g - 1) % 4 + 1],
      graine = 700 + g
    })
    local r = alea(800 + g)
    for i = 1, 80 do
      if jeu:fin() then
        break
      end
      local attendu = #jeu:calculer_coups() > 0
      helpers.assertEqual(jeu:a_un_coup(), attendu, "a_un_coup! coherent (graine " .. tostring(g) .. ", pli " .. tostring(i) .. ")")
      positions = positions + 1
      local cs = jeu:coups()
      helpers.assertTrue(#cs > 0, "la liste recalculee est non vide (graine " .. tostring(g) .. ", pli " .. tostring(i) .. ")")
      jeu:jouer(cs[r(#cs)])
    end
  end
  return helpers.assertTrue(positions >= 300, "assez de positions comparees (" .. tostring(positions) .. ")")
end))
push(helpers.runTest("traversal : a_un_coup! vrai sans pas trivial (attaque, special, relief)", function()
  local attaque = Traversal.vide(plat(), 1)
  attaque:poser(5, 5, "sentinelle", 1)
  attaque:poser(5, 4, "explorateur", 2)
  attaque:poser(5, 6, "avant_garde", 2)
  attaque:poser(4, 5, "sentinelle", 2)
  attaque:poser(6, 5, "avant_garde", 2)
  helpers.assertTrue(#attaque:calculer_coups() > 0, "une attaque existe")
  helpers.assertTrue(attaque:a_un_coup(), "l'attaque est trouvee sans pas trivial")
  local special = Traversal.vide(plat(), 1)
  special:poser(5, 5, "explorateur", 1)
  special:poser(5, 4, "sentinelle", 2)
  special:poser(5, 6, "sentinelle", 2)
  special:poser(4, 5, "sentinelle", 2)
  special:poser(6, 5, "sentinelle", 2)
  helpers.assertTrue(#special:calculer_coups() > 0, "un coup special existe")
  helpers.assertTrue(special:a_un_coup(), "le special est trouve sans pas trivial")
  local H = plat()
  H[4][5] = 16
  H[6][5] = 16
  H[5][4] = 16
  H[5][6] = 16
  local relief = Traversal.vide(H, 1)
  relief:poser(5, 5, "explorateur", 1)
  helpers.assertTrue(#relief:calculer_coups() > 0, "un special par relief existe")
  return helpers.assertTrue(relief:a_un_coup(), "le special est trouve malgre le relief")
end))
push(helpers.runTest("traversal : a_un_coup! faux sur position totalement bloquee", function()
  local jeu = Traversal.vide(blocage_H(), 2)
  jeu:poser(5, 5, "sentinelle", 2)
  jeu:poser(4, 5, "sentinelle", 1)
  jeu:poser(6, 5, "sentinelle", 1)
  jeu:poser(5, 4, "sentinelle", 1)
  jeu:poser(5, 6, "sentinelle", 1)
  helpers.assertEqual(#jeu:calculer_coups(), 0, "aucun coup recalcule")
  return helpers.assertFalse(jeu:a_un_coup(), "aucun coup selon le chemin rapide")
end))
push(helpers.runTest("traversal : fin! suit le contrat de bg_search", function()
  local hs
  do
    local _accum_0 = { }
    local _len_0 = 1
    for y = 1, 10 do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for x = 1, 10 do
          _accum_1[_len_1] = 0
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    hs = _accum_0
  end
  local jeu = Traversal.vide(hs, 1)
  jeu:poser(5, 1, "sentinelle", 1)
  jeu:poser(9, 9, "explorateur", 1)
  jeu:poser(1, 5, "explorateur", 2)
  helpers.assertTrue(jeu:fin() == nil, "nil tant que la partie continue")
  local s = trouver(jeu:coups(), 5, 1, 5, 0, "sortie")
  jeu:jouer(s)
  helpers.assertEqual(jeu:fin(), -Recherche.MAT, "le camp au trait (2) a perdu")
  jeu:annuler()
  local c = Recherche.meilleur_coup(jeu, {
    niveau = 3
  })
  helpers.assertEqual(c.genre, "sortie", "la recherche joue une sortie gagnante")
  jeu:jouer(c)
  return helpers.assertEqual(jeu:fini().vainqueur, 1, "et gagne")
end))
push(helpers.runTest("traversal : parties completes machine contre machine", function()
  local modes = {
    "plat",
    "plaines",
    "vallees",
    "montagnes"
  }
  for g = 1, 4 do
    local jeu = Traversal.commencer({
      mode = modes[g],
      graine = 100 + g
    })
    local n = 0
    while not jeu:fin() do
      local c = Recherche.meilleur_coup(jeu, {
        niveau = 2,
        temps = 50
      })
      helpers.assertTrue(c ~= nil, "un coup tant que la partie dure (" .. tostring(modes[g]) .. ", pli " .. tostring(n) .. ")")
      jeu:jouer(c)
      n = n + 1
      helpers.assertTrue(n <= 200, "au plus 200 plis")
    end
    local r = jeu:resultat()
    helpers.assertTrue(r == "1-0" or r == "0-1" or r == "1/2-1/2", "resultat valide (" .. tostring(r) .. ")")
    local copie = Traversal.importer(jeu:exporter())
    helpers.assertTrue(copie:fin() ~= nil, "le rejeu redonne une partie finie")
    helpers.assertEqual(copie:fini().raison, jeu:fini().raison, "meme raison de fin")
    print("    " .. tostring(modes[g]) .. " : " .. tostring(n) .. " plis, " .. tostring(r) .. ", " .. tostring(jeu:fini().raison))
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

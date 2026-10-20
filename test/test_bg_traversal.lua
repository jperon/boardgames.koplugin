local helpers = require("test.helpers")
local Traversal = require("bg_traversal")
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
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

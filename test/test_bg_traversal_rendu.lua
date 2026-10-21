local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local floor, max
do
  local _obj_0 = math
  floor, max = _obj_0.floor, _obj_0.max
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local U = 40
local BB = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  COLOR_GRAY = 0x888888,
  COLOR_GRAY_8 = 0x888888,
  COLOR_DARK_GRAY = 0x444444,
  Color8 = function(v)
    return v
  end,
  Color8A = function(a, alpha)
    return {
      a = a,
      alpha = alpha
    }
  end,
  new = function(l, h)
    local bb = { }
    bb.rects = { }
    bb.cercles = { }
    bb.blits = { }
    bb.L = l or 0
    bb.H = h or 0
    bb.fill = function(self, c)
      self.rects[#self.rects + 1] = {
        x = 0,
        y = 0,
        w = self.L,
        h = self.H,
        couleur = c,
        fill = true
      }
    end
    bb.getWidth = function(self)
      return self.L
    end
    bb.getHeight = function(self)
      return self.H
    end
    bb.setRotation = function(self)
      return nil
    end
    bb.paintRect = function(self, x, y, w, h, c)
      self.rects[#self.rects + 1] = {
        x = x,
        y = y,
        w = w,
        h = h,
        couleur = c
      }
    end
    bb.paintCircle = function(self, x, y, r, c, w)
      self.cercles[#self.cercles + 1] = {
        x = x,
        y = y,
        r = r,
        couleur = c,
        w = w
      }
    end
    bb.blitFrom = function(self, src, x, y)
      self.blits[#self.blits + 1] = {
        src = src,
        x = x,
        y = y
      }
    end
    bb.alphablitFrom = function(self, src, x, y)
      self.blits[#self.blits + 1] = {
        src = src,
        x = x,
        y = y
      }
    end
    bb.free = function(self)
      return nil
    end
    return bb
  end
}
package.loaded["ffi/blitbuffer"] = BB
local Rendu = require("bg_traversal_rendu")
local textes = { }
Rendu.texte = function(bb, x, y, taille, texte, couleur)
  textes[#textes + 1] = {
    x = x,
    y = y,
    taille = taille,
    texte = texte,
    couleur = couleur
  }
  return true
end
local fabriquer_jeu
fabriquer_jeu = function(defaut, modifs, pieces)
  local hs = { }
  for y = 1, 10 do
    local ligne = { }
    for x = 1, 10 do
      ligne[x] = defaut
    end
    hs[y] = ligne
  end
  if modifs then
    for _index_0 = 1, #modifs do
      local m = modifs[_index_0]
      hs[m[2]][m[1]] = m[3]
    end
  end
  local jeu = {
    hauts = hs,
    pcs = pieces or { }
  }
  jeu.hauteur = function(self, x, y)
    return self.hauts[y][x]
  end
  jeu.piece = function(self, x, y)
    local _list_0 = self.pcs
    for _index_0 = 1, #_list_0 do
      local p = _list_0[_index_0]
      if p.x == x and p.y == y then
        return {
          type = p.type,
          camp = p.camp
        }
      end
    end
    return nil
  end
  return jeu
end
local propre
propre = function()
  Rendu.reinitialiser()
  textes = { }
  return nil
end
local ctx
ctx = function(nuit, orientation)
  return {
    nuit = nuit or false,
    orientation = orientation or false
  }
end
local fond_rects
fond_rects = function()
  return Rendu._fond.bb.rects
end
local sans_remplissage
sans_remplissage = function(rects)
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #rects do
    local r = rects[_index_0]
    if not r.fill then
      _accum_0[_len_0] = r
      _len_0 = _len_0 + 1
    end
  end
  return _accum_0
end
local trouver
trouver = function(rects, pred)
  for _index_0 = 1, #rects do
    local r = rects[_index_0]
    if pred(r) then
      return r
    end
  end
  return nil
end
local dans
dans = function(r, x0, y0, x1, y1)
  return r.x >= x0 and r.y >= y0 and r.x + r.w <= x1 and r.y + r.h <= y1
end
local GRIS = {
  0xEE,
  0xBB,
  0x88,
  0x55,
  0x33
}
local est_gris
est_gris = function(c)
  for _index_0 = 1, #GRIS do
    local v = GRIS[_index_0]
    if c == v then
      return true
    end
  end
  return false
end
push(helpers.runTest("palier : quelques valeurs", function()
  helpers.assertEqual(Rendu.palier(0, 0), 0, "hmax = 0 -> 0")
  helpers.assertEqual(Rendu.palier(5, 0), 0, "hmax = 0 -> 0 meme si h > 0")
  helpers.assertEqual(Rendu.palier(0, 5), 0, "h = 0 -> 0")
  helpers.assertEqual(Rendu.palier(5, 16), 1, "floor(25/17) = 1")
  helpers.assertEqual(Rendu.palier(16, 16), 4, "floor(80/17) = 4")
  helpers.assertEqual(Rendu.palier(3, 5), 2, "floor(15/6) = 2")
  helpers.assertEqual(Rendu.palier(5, 5), 4, "floor(25/6) = 4")
  return helpers.assertEqual(Rendu.palier(8, 16), 2, "floor(40/17) = 2")
end))
push(helpers.runTest("bande : quelques valeurs", function()
  helpers.assertEqual(Rendu.bande(0), 0, "bande(0) = 0")
  helpers.assertEqual(Rendu.bande(1), 0, "bande(1) = 0")
  helpers.assertEqual(Rendu.bande(2), 1, "bande(2) = 1")
  helpers.assertEqual(Rendu.bande(3), 1, "bande(3) = 1")
  helpers.assertEqual(Rendu.bande(4), 2, "bande(4) = 2")
  return helpers.assertEqual(Rendu.bande(16), 8, "bande(16) = 8")
end))
push(helpers.runTest("GRIS : cinq paliers du spec", function()
  helpers.assertEqual(#Rendu.GRIS, 5, "cinq paliers")
  helpers.assertEqual(Rendu.GRIS[1], 0xEE, "palier 0")
  helpers.assertEqual(Rendu.GRIS[2], 0xBB, "palier 1")
  helpers.assertEqual(Rendu.GRIS[3], 0x88, "palier 2")
  helpers.assertEqual(Rendu.GRIS[4], 0x55, "palier 3")
  return helpers.assertEqual(Rendu.GRIS[5], 0x33, "palier 4")
end))
push(helpers.runTest("fond : rect de la bonne couleur a la bonne position", function()
  propre()
  local jeu = fabriquer_jeu(0, {
    {
      3,
      4,
      6
    }
  })
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, { })
  local rects = fond_rects()
  local case_haute = trouver(rects, function(r)
    return r.x == 80 and r.y == 120 and r.w == U and r.h == U
  end)
  helpers.assertTrue(case_haute, "rect de fond de la case (3,4) en (80,120)")
  helpers.assertEqual(case_haute.couleur, 0x33, "palier 4 -> 0x33")
  local case_basse = trouver(rects, function(r)
    return r.x == 0 and r.y == 0 and r.w == U and r.h == U
  end)
  helpers.assertTrue(case_basse, "rect de fond de la case (1,1) en (0,0)")
  return helpers.assertEqual(case_basse.couleur, 0xEE, "palier 0 -> 0xEE")
end))
push(helpers.runTest("fond : pas de trait entre bandes egales", function()
  propre()
  local jeu = fabriquer_jeu(0, nil)
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, { })
  local rects = fond_rects()
  for _index_0 = 1, #rects do
    local r = rects[_index_0]
    helpers.assertTrue(r.w == U and r.h == U, "que de la trame (" .. tostring(r.w) .. "x" .. tostring(r.h) .. " en " .. tostring(r.x) .. "," .. tostring(r.y) .. ")")
  end
end))
push(helpers.runTest("courbes : 2 px, 4 px si la bande haute est paire", function()
  propre()
  local jeu = fabriquer_jeu(0, {
    {
      6,
      5,
      4
    },
    {
      2,
      5,
      2
    }
  })
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, { })
  local rects = fond_rects()
  local epais = trouver(rects, function(r)
    return r.x == 200 and r.y == 160 and r.w == 4 and r.h == U
  end)
  helpers.assertTrue(epais, "trait 4 px sur l'arete gauche de (6,5)")
  local fin = trouver(rects, function(r)
    return r.x == 40 and r.y == 160 and r.w == 2 and r.h == U
  end)
  helpers.assertTrue(fin, "trait 2 px sur l'arete gauche de (2,5)")
  local haut = trouver(rects, function(r)
    return r.x == 40 and r.y == 160 and r.w == U and r.h == 2
  end)
  return helpers.assertTrue(haut, "trait 2 px sur l'arete haute de (2,5)")
end))
push(helpers.runTest("mode chiffres : aucun rect de trame grise", function()
  propre()
  local jeu = fabriquer_jeu(0, {
    {
      1,
      1,
      5
    },
    {
      5,
      5,
      9
    }
  })
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, {
    mode = "chiffres"
  })
  local rects = sans_remplissage(fond_rects())
  for _index_0 = 1, #rects do
    local r = rects[_index_0]
    helpers.assertTrue(not est_gris(r.couleur), "pas de trame grise (" .. tostring(r.couleur) .. " en " .. tostring(r.x) .. "," .. tostring(r.y) .. ")")
    helpers.assertTrue(r.w == 1 or r.h == 1, "que de la grille fine (" .. tostring(r.w) .. "x" .. tostring(r.h) .. ")")
  end
  local neuf = trouver(textes, function(t)
    return t.texte == "9"
  end)
  helpers.assertTrue(neuf, "chiffre 9 emis")
  helpers.assertEqual(neuf.couleur, BB.COLOR_BLACK, "chiffre noir sur blanc")
  local cinq = trouver(textes, function(t)
    return t.texte == "5"
  end)
  return helpers.assertTrue(cinq, "chiffre 5 emis")
end))
push(helpers.runTest("rotation : la case moteur (1,1) est dessinee en bas a droite", function()
  propre()
  local jeu = fabriquer_jeu(0, {
    {
      1,
      1,
      5
    }
  })
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(false, false), jeu, { })
  local rects = fond_rects()
  helpers.assertTrue((trouver(rects, function(r)
    return r.x == 0 and r.y == 0 and r.w == U and r.h == U and r.couleur == 0x33
  end)), "sans rotation : (1,1) en haut a gauche")
  propre()
  local bb2 = BB.new(400, 400)
  Rendu.dessiner(bb2, U, ctx(false, true), jeu, { })
  local rects2 = fond_rects()
  return helpers.assertTrue((trouver(rects2, function(r)
    return r.x == 360 and r.y == 360 and r.w == U and r.h == U and r.couleur == 0x33
  end)), "avec rotation : (1,1) en bas a droite")
end))
push(helpers.runTest("nuit : couleurs inverses", function()
  propre()
  local jeu = fabriquer_jeu(0, {
    {
      3,
      4,
      6
    }
  })
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(false, false), jeu, { })
  local jour = trouver(fond_rects(), function(r)
    return r.x == 80 and r.y == 120 and r.w == U and r.h == U
  end)
  helpers.assertEqual(jour.couleur, 0x33, "jour : 0x33")
  propre()
  local bb2 = BB.new(400, 400)
  Rendu.dessiner(bb2, U, ctx(true, false), jeu, { })
  local nuit_rect = trouver(fond_rects(), function(r)
    return r.x == 80 and r.y == 120 and r.w == U and r.h == U
  end)
  return helpers.assertEqual(nuit_rect.couleur, 0xFF - 0x33, "nuit : 0xFF - 0x33")
end))
push(helpers.runTest("fond : deux dessins -> une seule construction", function()
  propre()
  local jeu = fabriquer_jeu(0, {
    {
      3,
      4,
      6
    }
  })
  helpers.assertEqual(Rendu.constructions, 0, "compteur a zero apres reinitialiser")
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, { })
  helpers.assertEqual(Rendu.constructions, 1, "une construction au premier dessin")
  helpers.assertEqual(#bb.blits, 1, "un blit du fond")
  helpers.assertTrue(bb.blits[1].src == Rendu._fond.bb, "blit du tampon de fond")
  local bb2 = BB.new(400, 400)
  Rendu.dessiner(bb2, U, ctx(), jeu, { })
  helpers.assertEqual(Rendu.constructions, 1, "pas de reconstruction au second dessin")
  local bb3 = BB.new(400, 400)
  Rendu.dessiner(bb3, U, ctx(true, false), jeu, { })
  return helpers.assertEqual(Rendu.constructions, 2, "reconstruction quand la nuit change")
end))
push(helpers.runTest("aide : un point par dest, un anneau par attaque", function()
  propre()
  local jeu = fabriquer_jeu(0, nil)
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, {
    dests = {
      {
        x = 3,
        y = 3,
        reste = 2
      }
    },
    attaques = {
      {
        x = 5,
        y = 5,
        reste = 1
      }
    }
  })
  local points
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.r == floor(U / 8) and c.w == nil then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    points = _accum_0
  end
  local anneaux
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.r == floor(U / 8) and c.w ~= nil then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    anneaux = _accum_0
  end
  helpers.assertEqual(#points, 1, "un point plein pour la dest")
  helpers.assertEqual(#anneaux, 1, "un anneau pour l'attaque")
  helpers.assertTrue((trouver(textes, function(t)
    return t.texte == "2"
  end)), "reste 2 emis")
  return helpers.assertTrue((trouver(textes, function(t)
    return t.texte == "1"
  end)), "reste 1 emis")
end))
push(helpers.runTest("aide : dest speciale en losange creux, sans point", function()
  propre()
  local jeu = fabriquer_jeu(0, nil)
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, {
    dests = {
      {
        x = 3,
        y = 3,
        reste = 1,
        special = "diagonale"
      }
    }
  })
  helpers.assertEqual(#bb.cercles, 0, "aucun cercle pour une dest speciale")
  local case_rects
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.rects
    for _index_0 = 1, #_list_0 do
      local r = _list_0[_index_0]
      if dans(r, 80, 80, 120, 120) then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    case_rects = _accum_0
  end
  return helpers.assertTrue(#case_rects >= 8, "losange creux dessine (" .. tostring(#case_rects) .. " rects)")
end))
push(helpers.runTest("aide : selection, dernier coup et sorties", function()
  propre()
  local jeu = fabriquer_jeu(0, nil)
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, {
    selection = {
      x = 5,
      y = 5
    },
    dernier = {
      x1 = 1,
      y1 = 1,
      x2 = 2,
      y2 = 2
    },
    sorties = {
      4
    },
    camp_sortie = 1
  })
  local e = max(3, floor(U / 16))
  local m = max(4, floor(U / 12))
  helpers.assertTrue((trouver(bb.rects, function(r)
    return r.x == 160 + m and r.y == 160 + m and r.w == U - 2 * m and r.h == e and r.couleur == BB.COLOR_BLACK
  end)), "cadre de selection")
  helpers.assertTrue((trouver(bb.rects, function(r)
    return r.x == 160 + m + e and r.y == 160 + m + e and r.h == 2 and r.couleur == BB.COLOR_WHITE
  end)), "lisere clair de la selection")
  helpers.assertTrue((trouver(bb.rects, function(r)
    return r.x == 0 and r.y == 0 and r.w == U and r.h == 2 and r.couleur == BB.COLOR_GRAY
  end)), "cadre gris du dernier coup")
  local chevron
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.rects
    for _index_0 = 1, #_list_0 do
      local r = _list_0[_index_0]
      if dans(r, 120, 0, 160, 40) then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    chevron = _accum_0
  end
  local petits
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #chevron do
      local r = chevron[_index_0]
      if r.w < U and r.h < U then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    petits = _accum_0
  end
  return helpers.assertTrue(#petits >= 3, "chevron de sortie (" .. tostring(#petits) .. " rects)")
end))
push(helpers.runTest("pieces : camp 1 clair cerne, camp 2 en trait", function()
  propre()
  local jeu = fabriquer_jeu(0, nil, {
    {
      x = 5,
      y = 5,
      type = "explorateur",
      camp = 1
    },
    {
      x = 6,
      y = 6,
      type = "sentinelle",
      camp = 2
    }
  })
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(), jeu, { })
  local blancs
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.rects
    for _index_0 = 1, #_list_0 do
      local r = _list_0[_index_0]
      if r.couleur == BB.COLOR_WHITE and dans(r, 160, 160, 200, 200) then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    blancs = _accum_0
  end
  helpers.assertTrue(#blancs > 0, "piece blanche en (5,5)")
  local cernes
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.rects
    for _index_0 = 1, #_list_0 do
      local r = _list_0[_index_0]
      if r.couleur == BB.COLOR_BLACK and dans(r, 160, 160, 200, 200) then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    cernes = _accum_0
  end
  helpers.assertTrue(#cernes > 0, "cerne noir autour de la piece blanche")
  local noirs
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.rects
    for _index_0 = 1, #_list_0 do
      local r = _list_0[_index_0]
      if r.couleur == BB.COLOR_BLACK and dans(r, 200, 200, 240, 240) then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    noirs = _accum_0
  end
  helpers.assertTrue(#noirs > 0, "piece noire en (6,6)")
  local clairs
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = bb.rects
    for _index_0 = 1, #_list_0 do
      local r = _list_0[_index_0]
      if r.couleur == BB.COLOR_WHITE and dans(r, 200, 200, 240, 240) then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    clairs = _accum_0
  end
  return helpers.assertEqual(#clairs, 0, "aucun blanc dans la piece noire")
end))
push(helpers.runTest("rotation : les courbes suivent la case a l'ecran", function()
  propre()
  local jeu = fabriquer_jeu(0, {
    {
      1,
      1,
      2
    }
  })
  local bb = BB.new(400, 400)
  Rendu.dessiner(bb, U, ctx(false, true), jeu, { })
  local noirs
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = fond_rects()
    for _index_0 = 1, #_list_0 do
      local r = _list_0[_index_0]
      if r.couleur == BB.COLOR_BLACK and not r.fill then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    noirs = _accum_0
  end
  helpers.assertTrue((trouver(noirs, function(r)
    return r.x == 9 * U and r.y == 9 * U and r.h == U and r.w <= 4
  end)), "courbe a gauche de la case ecran (10,10)")
  helpers.assertTrue((trouver(noirs, function(r)
    return r.x == 9 * U and r.y == 9 * U and r.w == U and r.h <= 4
  end)), "courbe en haut de la case ecran (10,10)")
  helpers.assertTrue((trouver(noirs, function(r)
    return r.x == 9 * U and r.y == 10 * U - 2 and r.w == U
  end)), "littoral en bas de la case ecran (10,10)")
  return helpers.assertFalse((trouver(noirs, function(r)
    return dans(r, 0, 0, 2 * U, 2 * U)
  end)), "rien autour de la case ecran (1,1)")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

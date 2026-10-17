local helpers = require("test.helpers")
local Blitbuffer = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  COLOR_GRAY = 0x888888,
  COLOR_GRAY_D = 0xDDDDDD,
  COLOR_GREEN = 0x00FF00
}
package.loaded["ffi/blitbuffer"] = Blitbuffer
local Courbe = require("bg_courbe")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local nouveau_bb
nouveau_bb = function()
  local rects = { }
  local cercles = { }
  local bb = {
    fill = function() end,
    getWidth = function()
      return 320
    end,
    getHeight = function()
      return 240
    end,
    paintRect = function(_, x, y, w, h, c)
      rects[#rects + 1] = {
        x,
        y,
        w,
        h,
        c
      }
    end,
    paintCircle = function(_, x, y, r, c, w)
      cercles[#cercles + 1] = {
        x,
        y,
        r,
        c,
        w
      }
    end
  }
  bb.rects = rects
  bb.cercles = cercles
  return bb
end
local rect_avec
rect_avec = function(bb, pred)
  local _list_0 = bb.rects
  for _index_0 = 1, #_list_0 do
    local r = _list_0[_index_0]
    if pred(r) then
      return true
    end
  end
  return false
end
push(helpers.runTest("courbe : case_depuis_x(x_depuis_case(k)) == k", function()
  local n_vals = {
    1,
    2,
    7,
    120
  }
  local w_vals = {
    320,
    600,
    1080
  }
  for i = 1, #n_vals do
    local n = n_vals[i]
    for j = 1, #w_vals do
      local largeur = w_vals[j]
      for k = 0, n - 1 do
        local x = Courbe.x_depuis_case(k, largeur, n)
        local kk = Courbe.case_depuis_x(x, largeur, n)
        helpers.assertEqual(kk, k, "roundtrip n=" .. tostring(n) .. " largeur=" .. tostring(largeur) .. " k=" .. tostring(k) .. " x=" .. tostring(x))
      end
    end
  end
end))
push(helpers.runTest("courbe : case_depuis_x borne a [0, n-1]", function()
  local n = 7
  local largeur = 320
  helpers.assertEqual(Courbe.case_depuis_x(-10, largeur, n), 0, "au-dessous de 0 → 0")
  return helpers.assertEqual(Courbe.case_depuis_x(largeur + 10, largeur, n), n - 1, "au-dessus de n-1 → n-1")
end))
push(helpers.runTest("courbe : n=1 → point au centre (largeur/2)", function()
  helpers.assertEqual(Courbe.x_depuis_case(0, 320, 1), 160, "centre en x")
  helpers.assertEqual(Courbe.case_depuis_x(160, 320, 1), 0, "retour 0")
  helpers.assertEqual(Courbe.case_depuis_x(0, 320, 1), 0, "borner à 0")
  return helpers.assertEqual(Courbe.case_depuis_x(999, 320, 1), 0, "borner à 0")
end))
push(helpers.runTest("courbe : liste vide → axe zéro dessiné, rien d'autre", function()
  local bb = nouveau_bb()
  local res = Courbe.dessiner(bb, 320, 240, { }, { }, nil)
  helpers.assertTrue(res, "dessiner renvoie vrai")
  helpers.assertEqual(#bb.rects, 1, "un seul paintRect (l'axe)")
  local axis = bb.rects[1]
  helpers.assertEqual(axis[1], 0, "axe : x=0")
  helpers.assertEqual(axis[2], 120, "axe : y=milieu (240/2)")
  helpers.assertEqual(axis[3], 320, "axe : largeur pleine")
  helpers.assertEqual(axis[4], 1, "axe : fin (1 px)")
  return helpers.assertEqual(#bb.cercles, 0, "aucun marqueur")
end))
push(helpers.runTest("courbe : extrêmes (+1 blancs en bas, -1 noirs en haut)", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    -1
  }, { }, nil)
  local ymin = nil
  local ymax = nil
  local _list_0 = bb.rects
  for _index_0 = 1, #_list_0 do
    local r = _list_0[_index_0]
    local v = r[2]
    if ymin == nil or v < ymin then
      ymin = v
    end
    if ymax == nil or v > ymax then
      ymax = v
    end
  end
  helpers.assertEqual(ymin, 8, "extrémité haute (-1, noirs) atteinte")
  return helpers.assertEqual(ymax, 232, "extrémité basse (+1, blancs) atteinte")
end))
push(helpers.runTest("courbe : curseur vertical sur le point k_courant", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    0,
    -1
  }, { }, 1)
  local trouve = rect_avec(bb, function(r)
    return r[1] == 160 and r[3] == 1 and r[4] == 240
  end)
  return helpers.assertTrue(trouve, "curseur vertical (x=160, largeur 1, hauteur 240)")
end))
push(helpers.runTest("courbe : un seul point → aucune erreur, curseur présent", function()
  local bb = nouveau_bb()
  local res = Courbe.dessiner(bb, 320, 240, {
    0
  }, { }, 0)
  helpers.assertTrue(res, "dessiner renvoie vrai")
  local trouve = rect_avec(bb, function(r)
    return r[1] == 160 and r[3] == 1 and r[4] == 240
  end)
  helpers.assertTrue(trouve, "curseur du point unique au centre")
  return helpers.assertEqual(#bb.cercles, 0, "aucun marqueur sans annotation")
end))
push(helpers.runTest("courbe : marqueurs pleins (erreur/gaffe/occasion_manquee) et anneaux (grand_coup/brillant)", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    0,
    -1
  }, {
    {
      k = 0,
      classe = "erreur"
    },
    {
      k = 1,
      classe = "grand_coup"
    },
    {
      k = 2,
      classe = "excellent"
    }
  }, nil)
  helpers.assertEqual(#bb.cercles, 4, "deux marqueurs + disques blancs")
  local plein = nil
  local anneau = nil
  local _list_0 = bb.cercles
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c[1] == 8 and c[2] == 232 and c[3] == 3 and c[4] == Blitbuffer.COLOR_BLACK then
      if c[5] == nil then
        plein = c
      end
    elseif c[1] == 160 and c[2] == 120 and c[3] == 3 and c[4] == Blitbuffer.COLOR_BLACK then
      if c[5] ~= nil and c[5] > 0 then
        anneau = c
      end
    end
  end
  helpers.assertTrue(plein, "marqueur PLEIN (erreur) en (8,232) rayon 3, w=nil")
  return helpers.assertTrue(anneau, "marqueur ANNEAU (grand_coup) en (160,120) rayon 3, w>0")
end))
push(helpers.runTest("courbe : classe brillant dessinée en anneau au bon point", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    0,
    -1
  }, {
    {
      k = 0,
      classe = "brillant"
    }
  }, nil)
  helpers.assertEqual(#bb.cercles, 2, "disque blanc + marqueur")
  local c = bb.cercles[2]
  helpers.assertEqual(c[1], 8, "x du marqueur brillant (point 0)")
  helpers.assertEqual(c[2], 232, "y du marqueur brillant (dominant 1 → bas)")
  return helpers.assertTrue(c[5] ~= nil and c[5] > 0, "brillant → anneau (w > 0)")
end))
push(helpers.runTest("courbe : marqueur hors plage k ignoré (n=3, k=5)", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    0,
    -1
  }, {
    {
      k = 5,
      classe = "erreur"
    }
  }, nil)
  return helpers.assertEqual(#bb.cercles, 0, "k hors [0,n-1] ignoré")
end))
push(helpers.runTest("courbe : les segments de la courbe sont des rectangles 2x2 (épaisseur 2, pointillés Bresenham)", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    -1
  }, { }, nil)
  local trouve = rect_avec(bb, function(r)
    return r[3] == 2 and r[4] == 2
  end)
  return helpers.assertTrue(trouve, "segment de courbe de taille 2x2")
end))
push(helpers.runTest("courbe : remplissage noir n=3 colonne point 1", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    0,
    -1
  }, { }, nil)
  local trouve = false
  local _list_0 = bb.rects
  for _index_0 = 1, #_list_0 do
    local r = _list_0[_index_0]
    if r[1] == 160 and r[3] == 1 and r[2] + r[4] == 240 then
      trouve = true
    end
  end
  return helpers.assertTrue(trouve, "paintRect noir largeur 1 de y_courbe au bas")
end))
push(helpers.runTest("courbe : remplissage n<2 absent", function()
  local _list_0 = {
    0,
    1
  }
  for _index_0 = 1, #_list_0 do
    local n = _list_0[_index_0]
    local dom
    if n == 1 then
      dom = {
        0
      }
    else
      dom = { }
    end
    local bb = nouveau_bb()
    Courbe.dessiner(bb, 320, 240, dom, { }, nil)
    local gros = 0
    local _list_1 = bb.rects
    for _index_1 = 1, #_list_1 do
      local r = _list_1[_index_1]
      if r[3] == 1 and r[4] > 2 and r[4] < 230 then
        gros = gros + 1
      end
    end
    helpers.assertEqual(gros, 0, "pas de remplissage pour n=" .. n)
  end
end))
push(helpers.runTest("courbe : zone noire proportionnelle à la domination des noirs", function()
  local cas = {
    {
      dom = {
        -1,
        -1,
        -1
      },
      seuil = 0.80,
      sens = ">",
      msg = "noirs écrasants → > 80 % noir"
    },
    {
      dom = {
        1,
        1,
        1
      },
      seuil = 0.20,
      sens = "<",
      msg = "blancs écrasants → < 20 % noir"
    }
  }
  for _index_0 = 1, #cas do
    local c = cas[_index_0]
    local bb = nouveau_bb()
    Courbe.dessiner(bb, 320, 240, c.dom, { }, nil)
    local colonnes = 0
    local surface = 0
    local _list_0 = bb.rects
    for _index_1 = 1, #_list_0 do
      local r = _list_0[_index_1]
      if r[3] == 1 and r[5] == Blitbuffer.COLOR_BLACK then
        colonnes = colonnes + 1
        surface = surface + r[4]
      end
    end
    helpers.assertTrue(colonnes > 0, "des colonnes de remplissage existent (" .. c.msg .. ")")
    local ratio = surface / (colonnes * 240)
    if c.sens == ">" then
      helpers.assertTrue(ratio > c.seuil, c.msg .. " (ratio=" .. string.format("%.3f", ratio) .. ")")
    else
      helpers.assertTrue(ratio < c.seuil, c.msg .. " (ratio=" .. string.format("%.3f", ratio) .. ")")
    end
  end
end))
push(helpers.runTest("courbe : marqueur précédé d'un disque blanc", function()
  local bb = nouveau_bb()
  Courbe.dessiner(bb, 320, 240, {
    1,
    0,
    -1
  }, {
    {
      k = 0,
      classe = "erreur"
    }
  }, nil)
  helpers.assertTrue(#bb.cercles >= 2, "au moins 2 cercles")
  helpers.assertEqual(bb.cercles[1][3], 4, "disque blanc rayon RAYON+1 en premier")
  return helpers.assertEqual(bb.cercles[2][3], 3, "marqueur noir ensuite")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

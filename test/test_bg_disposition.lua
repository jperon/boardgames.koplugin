local helpers = require("test.helpers")
local D = require("bg_disposition").Disposition
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local ECRANS = {
  {
    w = 800,
    h = 1100,
    nom = "portrait 800x1100"
  },
  {
    w = 1918,
    h = 1165,
    nom = "paysage 1918x1165"
  },
  {
    w = 1100,
    h = 800,
    nom = "paysage 1100x800"
  },
  {
    w = 1000,
    h = 1000,
    nom = "presque carré 1000x1000"
  },
  {
    w = 1100,
    h = 1000,
    nom = "presque carré 1100x1000"
  },
  {
    w = 480,
    h = 1000,
    nom = "très étroit 480x1000"
  }
}
local PLATEAUX = {
  {
    c = 8,
    l = 8,
    nom = "8x8"
  },
  {
    c = 10,
    l = 10,
    nom = "10x10"
  },
  {
    c = 8,
    l = 16,
    nom = "8x16 (rithmomachie, rectangulaire)"
  }
}
push(helpers.runTest("invariants : rien ne déborde, rien ne se chevauche, icônes ≥ min", function()
  local marge = 10
  for _index_0 = 1, #ECRANS do
    local ecran = ECRANS[_index_0]
    for _index_1 = 1, #PLATEAUX do
      local pl = PLATEAUX[_index_1]
      for n = 4, 10 do
        local d = D.calculer({
          ecran_w = ecran.w,
          ecran_h = ecran.h,
          colonnes = pl.c,
          lignes = pl.l,
          nb_boutons = n,
          taille_min_icone = 40,
          taille_max_icone = 64,
          marge = marge
        })
        local p, b, t = d.plateau, d.barre, d.texte
        helpers.assertTrue(p.x >= 0 and p.y >= 0, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " plateau négatif")
        helpers.assertTrue(p.x + p.w <= ecran.w and p.y + p.h <= ecran.h, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " plateau déborde")
        helpers.assertTrue(p.w == pl.c * p.u and p.h == pl.l * p.u, tostring(ecran.nom) .. " plateau ≠ colonnes×u")
        helpers.assertTrue(b.x >= 0 and b.y >= 0 and b.x + b.w <= ecran.w and b.y + b.h <= ecran.h, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " barre déborde")
        helpers.assertTrue(t.x >= 0 and t.y >= 0 and t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte déborde")
        helpers.assertFalse((p.x < b.x + b.w and b.x < p.x + p.w and p.y < b.y + b.h and b.y < p.y + p.h), tostring(ecran.nom) .. " plateau/barre chevauchent")
        helpers.assertFalse((p.x < t.x + t.w and t.x < p.x + p.w and p.y < t.y + t.h and t.y < p.y + p.h), tostring(ecran.nom) .. " plateau/texte chevauchent")
        helpers.assertFalse((t.w > 0 and t.h > 0 and b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), tostring(ecran.nom) .. " barre/texte chevauchent")
        helpers.assertTrue(b.icone >= 40, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " icône < min")
        helpers.assertTrue(b.icone <= 64, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " icône > max")
        for i = 1, n do
          local r = D.bouton_rect(d, i)
          helpers.assertTrue(r.x >= b.x and r.y >= b.y and r.x + r.w <= b.x + b.w and r.y + r.h <= b.y + b.h, tostring(ecran.nom) .. " bouton " .. tostring(i) .. " hors barre")
        end
      end
    end
  end
end))
push(helpers.runTest("orientation : ligne en portrait, colonne en paysage", function()
  local port = D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertEqual(port.barre.orientation, "ligne")
  local p = D.calculer({
    ecran_w = 1918,
    ecran_h = 1165,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  return helpers.assertEqual(p.barre.orientation, "colonne")
end))
push(helpers.runTest("plateau non réduit quand l'espace suffit (u maximal)", function()
  local d = D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertFalse(d.reduit)
  local u_ideal = math.floor(math.min((800 - 20) / 8, (1100 - 20) / 8))
  return helpers.assertEqual(d.plateau.u, u_ideal, "u maximal")
end))
push(helpers.runTest("1000x1000 : réduit du strict nécessaire", function()
  local d = D.calculer({
    ecran_w = 1000,
    ecran_h = 1000,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertTrue(d.reduit, "on a dû réduire pour loger la barre")
  helpers.assertTrue((1000 - (d.plateau.y + d.plateau.h) - 10) >= 40, "barre logeable après réduction")
  return helpers.assertTrue(d.plateau.u > 0)
end))
push(helpers.runTest("1100x1000 : non réduit (bande à droite suffisante)", function()
  local d = D.calculer({
    ecran_w = 1100,
    ecran_h = 1000,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertFalse(d.reduit)
  local u_ideal = math.floor(math.min((1100 - 20) / 8, (1000 - 20) / 8))
  return helpers.assertEqual(d.plateau.u, u_ideal)
end))
push(helpers.runTest("texte adjacent au plateau, barre à l'extrémité opposée", function()
  local d = D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertEqual(d.barre.orientation, "ligne")
  helpers.assertEqual(d.texte.y, d.plateau.y + d.plateau.h, "texte adjacent au plateau")
  helpers.assertEqual(d.texte.x, d.barre.x)
  helpers.assertEqual(d.texte.w, 800 - 2 * d.marge, "texte pleine largeur de la bande")
  helpers.assertEqual(d.texte.y + d.texte.h, d.barre.y, "barre en bas de la bande")
  local dc = D.calculer({
    ecran_w = 1100,
    ecran_h = 800,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertEqual(dc.barre.orientation, "colonne")
  local bande_x = dc.plateau.x + dc.plateau.w
  local bande_w = 1100 - dc.marge - bande_x
  helpers.assertEqual(dc.texte.x, bande_x + dc.marge, "texte adjacent au plateau (à la marge près)")
  helpers.assertEqual(dc.texte.y, dc.barre.y, "texte et barre en haut de la bande")
  return helpers.assertEqual(dc.texte.w, bande_w - dc.barre.w - 2 * dc.marge, "texte entre plateau et barre")
end))
push(helpers.runTest("boutons : ordre déterministe, cases distinctes", function()
  for _index_0 = 1, #ECRANS do
    local ecran = ECRANS[_index_0]
    local d = D.calculer({
      ecran_w = ecran.w,
      ecran_h = ecran.h,
      colonnes = 8,
      lignes = 8,
      nb_boutons = 6,
      taille_min_icone = 40,
      marge = 10
    })
    local positions = { }
    for i = 1, 6 do
      local r = D.bouton_rect(d, i)
      local cle = tostring(r.x) .. "," .. tostring(r.y)
      helpers.assertFalse(positions[cle], tostring(ecran.nom) .. " deux boutons au même endroit")
      positions[cle] = true
    end
  end
end))
push(helpers.runTest("10 boutons très étroit : invariants tiennent (réduction ok)", function()
  local d = D.calculer({
    ecran_w = 480,
    ecran_h = 1000,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 10,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertTrue(d.plateau.u > 0)
  helpers.assertTrue(d.barre.icone >= 40)
  return helpers.assertTrue(d.barre.x + d.barre.w <= 480 and d.barre.y + d.barre.h <= 1000)
end))
push(helpers.runTest("icône ≤ taille_max_icone (toutes combinaisons), barre alignée", function()
  local marge = 10
  local _list_0 = {
    48,
    64,
    88,
    120
  }
  for _index_0 = 1, #_list_0 do
    local max = _list_0[_index_0]
    for _index_1 = 1, #ECRANS do
      local ecran = ECRANS[_index_1]
      for _index_2 = 1, #PLATEAUX do
        local pl = PLATEAUX[_index_2]
        for n = 4, 10 do
          local d = D.calculer({
            ecran_w = ecran.w,
            ecran_h = ecran.h,
            colonnes = pl.c,
            lignes = pl.l,
            nb_boutons = n,
            taille_min_icone = 40,
            taille_max_icone = max,
            marge = marge
          })
          local b, t, p = d.barre, d.texte, d.plateau
          helpers.assertTrue(b.icone <= max, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " max:" .. tostring(max) .. " icône > max")
          helpers.assertTrue(b.icone >= 40, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " max:" .. tostring(max) .. " icône < min")
          if b.orientation == "ligne" then
            helpers.assertEqual(b.x, marge, "barre alignée à gauche")
          else
            helpers.assertEqual(b.y, marge, "barre alignée en haut")
          end
          helpers.assertTrue(t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, "texte déborde")
          helpers.assertFalse((t.w > 0 and t.h > 0 and b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), "barre/texte chevauchent")
        end
      end
    end
  end
end))
push(helpers.runTest("max < min : taille_min_icone l'emporte", function()
  local d = D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 60,
    taille_max_icone = 30,
    marge = 10
  })
  return helpers.assertEqual(d.barre.icone, 60, "le minimum prime sur un max trop petit")
end))
local copie_max
copie_max = function(o, max)
  local r = { }
  for k, v in pairs(o) do
    r[k] = v
  end
  r.taille_max_icone = max
  return r
end
push(helpers.runTest("le texte d'état gagne l'espace libéré par le plafond", function()
  local base = {
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  }
  local grand = D.calculer(copie_max(base, 10000))
  local petit = D.calculer(copie_max(base, 60))
  helpers.assertEqual(petit.barre.orientation, "ligne")
  helpers.assertTrue(petit.barre.h < grand.barre.h, "barre plus courte avec un petit plafond")
  helpers.assertTrue(petit.texte.h > grand.texte.h, "texte plus haut avec un petit plafond")
  return helpers.assertEqual(petit.texte.h, grand.texte.h + (grand.barre.h - petit.barre.h), "espace entièrement rendu au texte")
end))
push(helpers.runTest("texte : entièrement dans l'écran, largeur de bande (toutes combinaisons)", function()
  local marge = 10
  for _index_0 = 1, #ECRANS do
    local ecran = ECRANS[_index_0]
    for _index_1 = 1, #PLATEAUX do
      local pl = PLATEAUX[_index_1]
      for n = 4, 10 do
        local d = D.calculer({
          ecran_w = ecran.w,
          ecran_h = ecran.h,
          colonnes = pl.c,
          lignes = pl.l,
          nb_boutons = n,
          taille_min_icone = 40,
          taille_max_icone = 64,
          marge = marge
        })
        local p, b, t = d.plateau, d.barre, d.texte
        helpers.assertTrue(t.x >= 0 and t.y >= 0, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte négatif")
        helpers.assertTrue(t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte déborde")
        helpers.assertFalse((p.x < t.x + t.w and t.x < p.x + p.w and p.y < t.y + t.h and t.y < p.y + p.h), tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " plateau/texte chevauchent")
        helpers.assertFalse((t.w > 0 and t.h > 0 and b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " barre/texte chevauchent")
        if b.orientation == "colonne" then
          local bande_x = p.x + p.w
          local bande_w = ecran.w - marge - bande_x
          helpers.assertEqual(t.x, bande_x + marge, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte décollé du bord gauche de la bande")
          helpers.assertEqual(t.w, bande_w - b.w - 2 * marge, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte ≠ place entre plateau et barre")
          helpers.assertEqual(t.y, b.y, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte pas en haut de la bande")
          helpers.assertEqual(b.x + b.w, bande_x + bande_w, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " barre décollée du bord droit de la bande")
        else
          helpers.assertEqual(t.x, marge, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte pas au bord gauche")
          helpers.assertEqual(t.w, ecran.w - 2 * marge, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte ≠ largeur de la bande")
          helpers.assertEqual(t.y + t.h, b.y, tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " texte pas au-dessus de la barre")
        end
      end
    end
  end
end))
push(helpers.runTest("colonne : barre au bord droit, texte entre plateau et barre", function()
  local d = D.calculer({
    ecran_w = 1100,
    ecran_h = 200,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 10,
    taille_min_icone = 40,
    taille_max_icone = 64,
    marge = 10
  })
  helpers.assertEqual(d.barre.orientation, "colonne")
  local bande_x = d.plateau.x + d.plateau.w
  local bande_w = 1100 - d.marge - bande_x
  helpers.assertEqual(d.barre.x + d.barre.w, bande_x + bande_w, "barre au bord droit de la bande")
  helpers.assertEqual(d.barre.y, d.marge, "barre en haut de la bande")
  helpers.assertTrue(d.texte.x >= bande_x and d.texte.x + d.texte.w <= d.barre.x, "texte entre plateau et barre")
  return helpers.assertTrue(d.texte.y + d.texte.h <= 200, "texte y reste dans l'écran")
end))
push(helpers.runTest("barre plus loin du plateau que le texte", function()
  local d = D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 10
  })
  helpers.assertEqual(d.barre.orientation, "ligne")
  helpers.assertEqual(d.texte.y, d.plateau.y + d.plateau.h, "texte adjacent au plateau")
  helpers.assertTrue(d.barre.y >= d.texte.y + d.texte.h, "barre sous le texte (plus loin du plateau)")
  local _list_0 = {
    {
      w = 1918,
      h = 1165
    },
    {
      w = 1100,
      h = 800
    }
  }
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    local dc = D.calculer({
      ecran_w = e.w,
      ecran_h = e.h,
      colonnes = 8,
      lignes = 8,
      nb_boutons = 4,
      taille_min_icone = 40,
      marge = 10
    })
    helpers.assertEqual(dc.barre.orientation, "colonne")
    helpers.assertEqual(dc.texte.x, dc.plateau.x + dc.plateau.w + dc.marge, "texte adjacent au plateau (" .. tostring(e.w) .. "x" .. tostring(e.h) .. ")")
    helpers.assertTrue(dc.barre.x > dc.texte.x, "barre à droite du texte (" .. tostring(e.w) .. "x" .. tostring(e.h) .. ")")
  end
end))
local CAS_SUPERPOSE = {
  ecran_w = 1072,
  ecran_h = 1448,
  colonnes = 8,
  lignes = 16,
  nb_boutons = 10,
  taille_min_icone = 40,
  taille_max_icone = 96,
  texte_min_h = 200,
  texte_min_w = 250
}
local chevauche
chevauche = function(a, b)
  return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
push(helpers.runTest("8x16 + texte_min : mode superposé, icônes > 44 px, grille", function()
  local d = D.calculer(CAS_SUPERPOSE)
  local b, t, p = d.barre, d.texte, d.plateau
  helpers.assertEqual(b.mode, "superpose", "candidat superposé retenu")
  helpers.assertEqual(b.orientation, "ligne", "remplissage par rangées (bouton_rect cohérent)")
  helpers.assertTrue(b.icone > 44, "icône > 44 px (plafond historique)")
  helpers.assertTrue(b.cols >= 2, "au moins 2 colonnes d'icônes")
  helpers.assertTrue(b.lignes >= 1)
  helpers.assertTrue(t.h >= 200, "texte.h >= texte_min_h (200), got " .. tostring(t.h))
  helpers.assertTrue(t.w >= 250, "texte.w >= texte_min_w (250), got " .. tostring(t.w))
  local bande_x = p.x + p.w
  local bande_w = 1072 - d.marge - bande_x
  helpers.assertEqual(t.x, bande_x, "texte au bord gauche de la bande")
  helpers.assertEqual(t.w, bande_w, "texte sur toute la largeur de la bande")
  helpers.assertEqual(t.y, p.y, "texte en haut de la bande")
  helpers.assertEqual(t.y + t.h, b.y, "barre juste sous le texte (aucun trou, aucun chevauchement)")
  helpers.assertEqual(b.y + b.h, t.y + t.h + b.h, "barre en bas de la bande")
  helpers.assertEqual(b.y + b.h, 1448 - d.marge, "barre au bord bas de l'écran")
  helpers.assertTrue(b.x >= bande_x and b.x + b.w <= bande_x + bande_w, "barre dans la bande")
  helpers.assertTrue(t.x >= 0 and t.y >= 0 and t.x + t.w <= 1072 and t.y + t.h <= 1448, "texte dans l'écran")
  helpers.assertFalse(chevauche(b, t), "barre et texte ne se chevauchent pas")
  local rects = { }
  for i = 1, CAS_SUPERPOSE.nb_boutons do
    local r = D.bouton_rect(d, i)
    helpers.assertTrue(r.x >= b.x and r.y >= b.y and r.x + r.w <= b.x + b.w and r.y + r.h <= b.y + b.h, "bouton " .. tostring(i) .. " hors de la barre")
    helpers.assertTrue(r.x >= 0 and r.y >= 0 and r.x + r.w <= 1072 and r.y + r.h <= 1448, "bouton " .. tostring(i) .. " hors de l'écran")
    helpers.assertFalse(chevauche(r, t), "bouton " .. tostring(i) .. " sur la zone texte")
    for j = 1, i - 1 do
      helpers.assertFalse(chevauche(r, rects[j]), "boutons " .. tostring(j) .. " et " .. tostring(i) .. " se chevauchent")
    end
    rects[i] = r
  end
end))
push(helpers.runTest("superposé : résultat identique pour deux contextes équivalents", function()
  local a = D.calculer(CAS_SUPERPOSE)
  local autre = {
    lignes = 16,
    ecran_h = 1448,
    texte_min_w = 250,
    nb_boutons = 10,
    ecran_w = 1072,
    texte_min_h = 200,
    taille_max_icone = 96,
    colonnes = 8,
    taille_min_icone = 40
  }
  local b = D.calculer(autre)
  local egaux
  egaux = function(u, v)
    for k, vv in pairs(u) do
      if type(vv) == "table" then
        if not (egaux(vv, v[k])) then
          return false
        end
      else
        if v[k] ~= vv then
          return false
        end
      end
    end
    for k in pairs(v) do
      if u[k] == nil then
        return false
      end
    end
    return true
  end
  helpers.assertTrue(egaux(a, b), "deux appels équivalents donnent le même résultat")
  helpers.assertEqual(a.barre.mode, "superpose")
  helpers.assertEqual(a.barre.icone, b.barre.icone)
  helpers.assertEqual(a.barre.cols, b.barre.cols)
  return helpers.assertEqual(a.texte.w, b.texte.w)
end))
push(helpers.runTest("8x8 1072x1448 sans texte_min : disposition historique figée", function()
  local d = D.calculer({
    ecran_w = 1072,
    ecran_h = 1448,
    colonnes = 8,
    lignes = 8
  })
  helpers.assertEqual(d.marge, 8)
  helpers.assertFalse(d.reduit)
  helpers.assertEqual(d.plateau.x, 8)
  helpers.assertEqual(d.plateau.y, 8)
  helpers.assertEqual(d.plateau.w, 1056)
  helpers.assertEqual(d.plateau.h, 1056)
  helpers.assertEqual(d.plateau.u, 132)
  helpers.assertEqual(d.barre.x, 8)
  helpers.assertEqual(d.barre.y, 1376)
  helpers.assertEqual(d.barre.w, 256)
  helpers.assertEqual(d.barre.h, 64)
  helpers.assertEqual(d.barre.orientation, "ligne")
  helpers.assertEqual(d.barre.cols, 4)
  helpers.assertEqual(d.barre.lignes, 1)
  helpers.assertEqual(d.barre.icone, 64)
  helpers.assertEqual(d.barre.mode, "cote", "sans minima, le candidat historique reste retenu")
  helpers.assertEqual(d.texte.x, 8)
  helpers.assertEqual(d.texte.y, 1064)
  helpers.assertEqual(d.texte.w, 1056)
  return helpers.assertEqual(d.texte.h, 312)
end))
push(helpers.runTest("texte_min démesuré : repli historique, reduit = faux", function()
  local d = D.calculer({
    ecran_w = 1072,
    ecran_h = 1448,
    colonnes = 8,
    lignes = 16,
    nb_boutons = 10,
    taille_min_icone = 40,
    taille_max_icone = 96,
    texte_min_h = 5000,
    texte_min_w = 5000
  })
  local u_max = math.floor(math.min((1072 - 16) / 8, (1448 - 16) / 16))
  helpers.assertEqual(d.plateau.u, u_max, "repli au plateau maximal")
  helpers.assertFalse(d.reduit, "aucune réduction réelle -> reduit = faux")
  helpers.assertEqual(d.barre.mode, "cote", "repli sur la disposition historique")
  helpers.assertTrue(d.barre.x >= 0 and d.barre.y >= 0 and d.barre.x + d.barre.w <= 1072 and d.barre.y + d.barre.h <= 1448, "barre dans l'écran")
  helpers.assertTrue(d.texte.x >= 0 and d.texte.y >= 0 and d.texte.x + d.texte.w <= 1072 and d.texte.y + d.texte.h <= 1448, "texte dans l'écran")
  return helpers.assertFalse(chevauche(d.barre, d.texte), "barre et texte disjoints")
end))
local MINIMA_X2 = {
  h = 8 * 26 * 2,
  w = 40 * 12 * 2
}
local ECRANS_RITHMO = {
  {
    w = 1072,
    h = 1448
  },
  {
    w = 1264,
    h = 1680
  },
  {
    w = 1404,
    h = 1872
  },
  {
    w = 1080,
    h = 1920
  }
}
local avec_minima
avec_minima = function(o, h, w)
  local r
  do
    local _tbl_0 = { }
    for k, v in pairs(o) do
      _tbl_0[k] = v
    end
    r = _tbl_0
  end
  r.texte_min_h = h
  r.texte_min_w = w
  return r
end
push(helpers.runTest("8x16 : le texte ne rétrécit jamais le plateau (4 écrans, minima x2)", function()
  for _index_0 = 1, #ECRANS_RITHMO do
    local e = ECRANS_RITHMO[_index_0]
    local socle = {
      ecran_w = e.w,
      ecran_h = e.h,
      colonnes = 8,
      lignes = 16,
      nb_boutons = 10,
      taille_min_icone = 40,
      taille_max_icone = 96,
      marge = 8
    }
    local nom = tostring(e.w) .. "x" .. tostring(e.h)
    local ref = D.calculer(socle)
    local d = D.calculer(avec_minima(socle, MINIMA_X2.h, MINIMA_X2.w))
    local p, b, t = d.plateau, d.barre, d.texte
    helpers.assertEqual(d.plateau.u, ref.plateau.u, tostring(nom) .. " le plateau ne rétrécit pas pour le texte")
    local u_max = math.floor(math.min((e.w - 2 * socle.marge) / 8, (e.h - 2 * socle.marge) / 16))
    helpers.assertEqual(p.u, u_max, tostring(nom) .. " u = case maximale de l'écran")
    helpers.assertFalse(d.reduit, tostring(nom) .. " aucune réduction (la barre tient)")
    helpers.assertTrue(p.x >= 0 and p.y >= 0 and p.x + p.w <= e.w and p.y + p.h <= e.h, tostring(nom) .. " plateau dans l'écran")
    helpers.assertTrue(b.x >= 0 and b.y >= 0 and b.x + b.w <= e.w and b.y + b.h <= e.h, tostring(nom) .. " barre dans l'écran")
    helpers.assertTrue(t.x >= 0 and t.y >= 0 and t.x + t.w <= e.w and t.y + t.h <= e.h, tostring(nom) .. " texte dans l'écran")
    helpers.assertFalse(chevauche(b, t), tostring(nom) .. " barre et texte disjoints")
    helpers.assertFalse(chevauche(p, t), tostring(nom) .. " plateau et texte disjoints")
    helpers.assertFalse(chevauche(p, b), tostring(nom) .. " plateau et barre disjoints")
    helpers.assertTrue(b.icone >= socle.taille_min_icone, tostring(nom) .. " icône utilisable")
    helpers.assertTrue(t.w * t.h >= ref.texte.w * ref.texte.h, tostring(nom) .. " le texte ne perd pas de surface")
  end
end))
push(helpers.runTest("plateau.u et reduit ne dépendent pas du texte (toutes combinaisons)", function()
  local _list_0 = {
    {
      h = 200,
      w = 250
    },
    MINIMA_X2,
    {
      h = 5000,
      w = 5000
    }
  }
  for _index_0 = 1, #_list_0 do
    local minima = _list_0[_index_0]
    for _index_1 = 1, #ECRANS do
      local ecran = ECRANS[_index_1]
      for _index_2 = 1, #PLATEAUX do
        local pl = PLATEAUX[_index_2]
        for n = 4, 10 do
          local socle = {
            ecran_w = ecran.w,
            ecran_h = ecran.h,
            colonnes = pl.c,
            lignes = pl.l,
            nb_boutons = n,
            taille_min_icone = 40,
            taille_max_icone = 64,
            marge = 10
          }
          local ref = D.calculer(socle)
          local d = D.calculer(avec_minima(socle, minima.h, minima.w))
          local ou = tostring(ecran.nom) .. " " .. tostring(pl.nom) .. " n:" .. tostring(n) .. " minima " .. tostring(minima.h) .. "/" .. tostring(minima.w)
          helpers.assertEqual(d.plateau.u, ref.plateau.u, tostring(ou) .. " u indépendant du texte")
          helpers.assertEqual(d.reduit, ref.reduit, tostring(ou) .. " reduit indépendant du texte")
          local t, b = d.texte, d.barre
          helpers.assertTrue(t.x >= 0 and t.y >= 0 and t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, tostring(ou) .. " texte dans l'écran")
          helpers.assertFalse(chevauche(b, t), tostring(ou) .. " barre et texte disjoints")
          helpers.assertFalse(chevauche(d.plateau, t), tostring(ou) .. " plateau et texte disjoints")
        end
      end
    end
  end
end))
push(helpers.runTest("minima atteignables : à icône égale, « côte à côte » l'emporte", function()
  local socle = {
    ecran_w = 1072,
    ecran_h = 1448,
    colonnes = 8,
    lignes = 16,
    nb_boutons = 10,
    taille_min_icone = 40,
    taille_max_icone = 96,
    marge = 8
  }
  local d = D.calculer(avec_minima(socle, 200, 200))
  local b, t = d.barre, d.texte
  helpers.assertEqual(b.mode, "cote", "à icône égale, « côte à côte » l'emporte")
  helpers.assertEqual(b.icone, 96, "icône au plafond")
  helpers.assertTrue(t.w >= 200 and t.h >= 200, "minima atteignables respectés (got " .. tostring(t.w) .. "x" .. tostring(t.h) .. ")")
  return helpers.assertFalse(chevauche(b, t), "barre et texte disjoints")
end))
local REPRO = {
  ecran_w = 1072,
  ecran_h = 1448,
  colonnes = 8,
  lignes = 16,
  nb_boutons = 10,
  taille_min_icone = 75,
  taille_max_icone = 120,
  marge = 8,
  texte_min_h = 390,
  texte_min_w = 900
}
push(helpers.runTest("1072x1448 minima inatteignables : repli vers le superposé (texte large)", function()
  local d = D.calculer(REPRO)
  local b, t, p = d.barre, d.texte, d.plateau
  local bande_w = REPRO.ecran_w - d.marge - (p.x + p.w)
  helpers.assertEqual(b.mode, "superpose", "le repli préfère le texte large au texte haut et étroit")
  helpers.assertTrue(t.w > 300, "texte.w > 300 (toute la largeur de la bande), got " .. tostring(t.w))
  helpers.assertEqual(t.w, bande_w, "texte sur toute la largeur de la bande")
  local bande_h = REPRO.ecran_h - 2 * d.marge
  local cote_texte_w = bande_w - REPRO.taille_max_icone - 2 * d.marge
  helpers.assertTrue((t.w * t.h) < cote_texte_w * bande_h, "surface " .. tostring(t.w) .. "x" .. tostring(t.h) .. " < côte à côte " .. tostring(cote_texte_w) .. "x" .. tostring(bande_h))
  helpers.assertFalse(d.reduit, "aucune réduction")
  helpers.assertEqual(p.u, 89, "u inchangé (plateau maximal)")
  helpers.assertTrue(b.icone >= REPRO.taille_min_icone and b.icone <= REPRO.taille_max_icone, "icône dans [min, max]")
  helpers.assertTrue(b.orientation == "ligne", "grille remplie par rangées (bouton_rect cohérent)")
  for i = 1, REPRO.nb_boutons do
    local r = D.bouton_rect(d, i)
    helpers.assertTrue(r.x >= b.x and r.y >= b.y and r.x + r.w <= b.x + b.w and r.y + r.h <= b.y + b.h, "bouton " .. tostring(i) .. " dans la barre")
    helpers.assertFalse(chevauche(r, t), "bouton " .. tostring(i) .. " sur la zone texte")
  end
  return helpers.assertFalse(chevauche(b, t), "barre et texte disjoints")
end))
push(helpers.runTest("1072x1448 : même plateau qu'avec des minima nuls", function()
  local sans = {
    ecran_w = REPRO.ecran_w,
    ecran_h = REPRO.ecran_h,
    colonnes = REPRO.colonnes,
    lignes = REPRO.lignes,
    nb_boutons = REPRO.nb_boutons,
    taille_min_icone = REPRO.taille_min_icone,
    taille_max_icone = REPRO.taille_max_icone,
    marge = REPRO.marge,
    texte_min_h = 0,
    texte_min_w = 0
  }
  local ref = D.calculer(sans)
  local d = D.calculer(REPRO)
  helpers.assertEqual(d.plateau.u, ref.plateau.u, "u identique à minima nuls")
  helpers.assertEqual(d.reduit, ref.reduit, "reduit identique à minima nuls")
  helpers.assertEqual(d.plateau.x, ref.plateau.x)
  helpers.assertEqual(d.plateau.y, ref.plateau.y)
  helpers.assertEqual(ref.barre.mode, "cote", "sans minima : disposition historique")
  return helpers.assertTrue(d.texte.w > ref.texte.w, "avec minima, le repli donne un texte plus LARGE (" .. tostring(d.texte.w) .. " > " .. tostring(ref.texte.w) .. ")")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

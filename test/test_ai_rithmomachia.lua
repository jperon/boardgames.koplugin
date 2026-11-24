local helpers = require("test.helpers")
local Ai = require("ai_rithmomachia")
local Recherche = require("bg_search")
local concat, sort
do
  local _obj_0 = table
  concat, sort = _obj_0.concat, _obj_0.sort
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local B, N = Ai.BLANC, Ai.NOIR
local MAT = Recherche.MAT
local LETTRE = {
  rond = "R",
  triangle = "T",
  carre = "C",
  pyramide = "P"
}
local code
code = function(p)
  if p.forme == "pyramide" then
    local cs
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = p.etages
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = tostring(LETTRE[e.forme]) .. tostring(e.valeur)
        _len_0 = _len_0 + 1
      end
      cs = _accum_0
    end
    sort(cs)
    return (tostring(p.couleur) .. "P{") .. concat(cs, "+") .. "}"
  else
    return tostring(p.couleur) .. tostring(LETTRE[p.forme]) .. tostring(p.valeur)
  end
end
local etat_chaine
etat_chaine = function(ai)
  local parts = { }
  for y = 1, ai.rows do
    for x = 1, ai.cols do
      local p = ai:piece(x, y)
      if p then
        parts[#parts + 1] = tostring(x) .. "," .. tostring(y) .. ":" .. tostring(code(p))
      end
    end
  end
  sort(parts)
  return concat(parts, ";")
end
local mouv
mouv = function(coups, x0, y0, x1, y1)
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.type == "mouvement" and c.depart[1] == x0 and c.depart[2] == y0 and c.arrivee[1] == x1 and c.arrivee[2] == y1 then
      return c
    end
  end
  return nil
end
local a_victime
a_victime = function(c, x, y)
  if not (c) then
    return false
  end
  local _list_0 = c.victimes
  for _index_0 = 1, #_list_0 do
    local v = _list_0[_index_0]
    if v.pos[1] == x and v.pos[2] == y then
      return true
    end
  end
  return false
end
local arrivees
arrivees = function(ai)
  local res = { }
  local _list_0 = ai:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "mouvement" then
      res[#res + 1] = {
        c.arrivee[1],
        c.arrivee[2]
      }
    end
  end
  return res
end
local contient
contient = function(liste, x, y)
  for _index_0 = 1, #liste do
    local p = liste[_index_0]
    if p[1] == x and p[2] == y then
      return true
    end
  end
  return false
end
local nb_victimes
nb_victimes = function(coups, x0, y0, x1, y1)
  local c = mouv(coups, x0, y0, x1, y1)
  return c and #c.victimes or 0
end
push(helpers.runTest("§1 pyramides initiales : camp B = 91 (6 étages), camp N = 190 (5 étages)", function()
  local ai = Ai.nouveau({ })
  local specs = {
    {
      camp = B,
      x = 7,
      y = 2,
      total = 91,
      etages = {
        "R1",
        "R4",
        "T9",
        "T16",
        "C25",
        "C36"
      }
    },
    {
      camp = N,
      x = 1,
      y = 15,
      total = 190,
      etages = {
        "R16",
        "T25",
        "T36",
        "C49",
        "C64"
      }
    }
  }
  for _index_0 = 1, #specs do
    local s = specs[_index_0]
    local p = ai:piece(s.x, s.y)
    helpers.assertTrue(p, "pyramide du camp " .. tostring(s.camp) .. " absente de (" .. tostring(s.x) .. "," .. tostring(s.y) .. ")")
    helpers.assertEqual(p.forme, "pyramide", "pièce en (" .. tostring(s.x) .. "," .. tostring(s.y) .. ") : pyramide attendue")
    helpers.assertEqual(p.couleur, s.camp, "couleur de la pyramide en (" .. tostring(s.x) .. "," .. tostring(s.y) .. ")")
    helpers.assertEqual(#p.etages, #s.etages, "nombre d'étages du camp " .. tostring(s.camp))
    local total = 0
    for i, e in ipairs(p.etages) do
      total = total + e.valeur
      helpers.assertEqual(tostring(LETTRE[e.forme]) .. tostring(e.valeur), s.etages[i], "étage n°" .. tostring(i) .. " de la pyramide du camp " .. tostring(s.camp))
    end
    helpers.assertEqual(total, s.total, "valeur totale de la pyramide du camp " .. tostring(s.camp))
  end
  helpers.assertEqual(#Ai.PYRAMIDES[B], 6, "table exportée : 6 étages pour B")
  return helpers.assertEqual(#Ai.PYRAMIDES[N], 5, "table exportée : 5 étages pour N")
end))
push(helpers.runTest("§1 rond : 4 diagonales à 1 case, rien d'autre", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai.trait = B
  local d = arrivees(ai)
  helpers.assertEqual(#d, 4, "un rond isolé doit avoir 4 coups")
  local _list_0 = {
    {
      3,
      3
    },
    {
      5,
      3
    },
    {
      3,
      5
    },
    {
      5,
      5
    }
  }
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "coup manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  return helpers.assertFalse(contient(d, 4, 5), "un rond ne va pas orthogonalement")
end))
push(helpers.runTest("§1 triangle : 4 orthogonales à 2 + 8 sauts de cavalier", function()
  local ai = Ai.vide()
  ai:placer("triangle", B, 9, 4, 8)
  ai.trait = B
  local d = arrivees(ai)
  local reg = {
    {
      4,
      6
    },
    {
      4,
      10
    },
    {
      2,
      8
    },
    {
      6,
      8
    }
  }
  local irr = {
    {
      3,
      6
    },
    {
      5,
      6
    },
    {
      3,
      10
    },
    {
      5,
      10
    },
    {
      2,
      7
    },
    {
      6,
      7
    },
    {
      2,
      9
    },
    {
      6,
      9
    }
  }
  for _index_0 = 1, #reg do
    local p = reg[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "régulier manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  for _index_0 = 1, #irr do
    local p = irr[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "cavalier manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  return helpers.assertEqual(#d, 12, "12 coups attendus")
end))
push(helpers.runTest("§1 carré : 4 orthogonales à 3 + 8 sauts de chameau", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 25, 4, 8)
  ai.trait = B
  local d = arrivees(ai)
  local reg = {
    {
      4,
      5
    },
    {
      4,
      11
    },
    {
      1,
      8
    },
    {
      7,
      8
    }
  }
  local irr = {
    {
      3,
      5
    },
    {
      5,
      5
    },
    {
      3,
      11
    },
    {
      5,
      11
    },
    {
      1,
      7
    },
    {
      7,
      7
    },
    {
      1,
      9
    },
    {
      7,
      9
    }
  }
  for _index_0 = 1, #reg do
    local p = reg[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "régulier manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  for _index_0 = 1, #irr do
    local p = irr[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "chameau manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  return helpers.assertEqual(#d, 12, "12 coups attendus")
end))
push(helpers.runTest("§1 pyramide : union des mouvements de ses étages", function()
  local ai = Ai.vide()
  ai:placer_pyramide(B, 4, 8, {
    {
      forme = "rond",
      valeur = 4
    },
    {
      forme = "carre",
      valeur = 9
    }
  })
  ai.trait = B
  local d = arrivees(ai)
  local rond = {
    {
      3,
      7
    },
    {
      5,
      7
    },
    {
      3,
      9
    },
    {
      5,
      9
    }
  }
  local carre = {
    {
      4,
      5
    },
    {
      4,
      11
    },
    {
      1,
      8
    },
    {
      7,
      8
    }
  }
  local chameau = {
    {
      3,
      5
    },
    {
      5,
      5
    },
    {
      3,
      11
    },
    {
      5,
      11
    },
    {
      1,
      7
    },
    {
      7,
      7
    },
    {
      1,
      9
    },
    {
      7,
      9
    }
  }
  for _index_0 = 1, #rond do
    local p = rond[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "rond manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  for _index_0 = 1, #carre do
    local p = carre[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "carré manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  for _index_0 = 1, #chameau do
    local p = chameau[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "chameau manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  return helpers.assertEqual(#d, 16, "16 coups attendus (8 réguliers + 8 sauts)")
end))
push(helpers.runTest("§1 glissement bloqué par une case intermédiaire", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 25, 4, 8)
  ai:placer("rond", B, 5, 4, 10)
  ai.trait = B
  local d = arrivees(ai)
  helpers.assertFalse(contient(d, 4, 11), "le glissement de 3 cases doit être bloqué")
  helpers.assertTrue(contient(d, 4, 5), "l'autre glissement de 3 cases reste libre")
  return helpers.assertTrue(contient(d, 3, 11), "le saut de chameau passe par-dessus")
end))
push(helpers.runTest("§2.1 rencontre : valeurs égales à portée régulière", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  local c = mouv(ai:coups(), 3, 3, 4, 4)
  helpers.assertTrue(c, "le mouvement (3,3)->(4,4) doit exister")
  return helpers.assertTrue(a_victime(c, 5, 5), "rencontre 5/5 non détectée")
end))
push(helpers.runTest("§2.1 rencontre : valeurs différentes ne capturent pas", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 6, 5, 5)
  ai.trait = B
  local c = mouv(ai:coups(), 3, 3, 4, 4)
  return helpers.assertFalse(a_victime(c, 5, 5), "5 ne doit pas prendre 6")
end))
push(helpers.runTest("§2.2 embûche : somme 8+4=12", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 8, 2, 2)
  ai:placer("rond", B, 4, 5, 5)
  ai:placer("rond", N, 12, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 2, 2, 3, 3)
  return helpers.assertTrue(a_victime(c, 4, 4), "embûche 8+4=12 non détectée")
end))
push(helpers.runTest("§2.2 embûche : produit 3*4=12", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 3, 2, 2)
  ai:placer("rond", B, 4, 5, 5)
  ai:placer("rond", N, 12, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 2, 2, 3, 3)
  return helpers.assertTrue(a_victime(c, 4, 4), "embûche 3*4=12 non détectée")
end))
push(helpers.runTest("§2.2 embûche : différence 20-8=12", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 20, 2, 2)
  ai:placer("rond", B, 8, 5, 5)
  ai:placer("rond", N, 12, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 2, 2, 3, 3)
  return helpers.assertTrue(a_victime(c, 4, 4), "embûche 20-8=12 non détectée")
end))
push(helpers.runTest("§2.2 embûche : quotient 24/2=12", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 24, 2, 2)
  ai:placer("rond", B, 2, 5, 5)
  ai:placer("rond", N, 12, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 2, 2, 3, 3)
  return helpers.assertTrue(a_victime(c, 4, 4), "embûche 24/2=12 non détectée")
end))
push(helpers.runTest("§2.3 assaut : 36 face à 12 à 3 cases vides", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 36, 4, 4)
  ai:placer("rond", N, 12, 1, 1)
  ai.trait = B
  local c = mouv(ai:coups(), 4, 4, 5, 5)
  helpers.assertTrue(c, "le mouvement (4,4)->(5,5) doit exister")
  return helpers.assertTrue(a_victime(c, 1, 1), "assaut 36=12*3 non détecté")
end))
push(helpers.runTest("§2.3 assaut : case intermédiaire occupée annule", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 36, 4, 4)
  ai:placer("rond", N, 12, 1, 1)
  ai:placer("rond", B, 7, 3, 3)
  ai.trait = B
  local c = mouv(ai:coups(), 4, 4, 5, 5)
  return helpers.assertFalse(a_victime(c, 1, 1), "l'assaut exige toutes les cases vides")
end))
push(helpers.runTest("§2.4 puissance : 4^2 = 16", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 4, 1, 4)
  ai:placer("carre", N, 16, 1, 10)
  ai.trait = B
  local c = mouv(ai:coups(), 1, 4, 1, 7)
  helpers.assertTrue(c, "le mouvement (1,4)->(1,7) doit exister")
  return helpers.assertTrue(a_victime(c, 1, 10), "puissance 4^2=16 non détectée")
end))
push(helpers.runTest("§2.4 puissance : la valeur 1 n'est pas une base", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 1, 1, 3)
  ai:placer("carre", N, 1, 1, 10)
  ai.trait = B
  local c = mouv(ai:coups(), 1, 3, 1, 6)
  return helpers.assertFalse(a_victime(c, 1, 10), "1^d ne doit jamais capturer")
end))
push(helpers.runTest("§2.5 progression arithmétique : 2, 5, 8", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 2, 2, 2)
  ai:placer("rond", B, 5, 5, 5)
  ai:placer("rond", N, 8, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 2, 2, 3, 3)
  return helpers.assertTrue(a_victime(c, 4, 4), "progression arithmétique 2,5,8 non détectée")
end))
push(helpers.runTest("§2.5 progression géométrique : 2, 4, 8", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 2, 2, 2)
  ai:placer("rond", B, 4, 5, 5)
  ai:placer("rond", N, 8, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 2, 2, 3, 3)
  return helpers.assertTrue(a_victime(c, 4, 4), "progression géométrique 2,4,8 non détectée")
end))
push(helpers.runTest("§2.5 progression harmonique : 3, 4, 6", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 3, 2, 2)
  ai:placer("rond", B, 6, 5, 5)
  ai:placer("rond", N, 4, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 2, 2, 3, 3)
  return helpers.assertTrue(a_victime(c, 4, 4), "progression harmonique 3,4,6 non détectée")
end))
push(helpers.runTest("§2.6 encerclement : rond noir coincé capturé", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 4, 2, 2)
  ai:placer("rond", N, 9, 1, 1)
  ai:placer("carre", B, 25, 4, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 4, 4, 4, 7)
  ai:jouer(c)
  return helpers.assertFalse(ai:piece(1, 1), "le rond noir encerclé doit être capturé")
end))
push(helpers.runTest("§2.7 captures multiples : deux victimes en un tour", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 6)
  ai:placer("rond", N, 5, 6, 6)
  ai.trait = B
  local c = mouv(ai:coups(), 4, 4, 5, 5)
  helpers.assertTrue(c, "le mouvement (4,4)->(5,5) doit exister")
  helpers.assertEqual(#c.victimes, 2, "les deux ronds noirs doivent tomber")
  helpers.assertTrue(a_victime(c, 4, 6), "victime (4,6) manquante")
  return helpers.assertTrue(a_victime(c, 6, 6), "victime (6,6) manquante")
end))
push(helpers.runTest("§2.9 pyramide victime : bloc et étage = deux coups", function()
  local ai = Ai.vide()
  ai:placer_pyramide(B, 3, 3, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "rond",
      valeur = 52
    }
  })
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai.trait = B
  local coups = ai:coups()
  local bloc, etage = nil, nil
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.type == "mouvement" and c.depart[1] == 3 and c.depart[2] == 3 and c.arrivee[1] == 4 and c.arrivee[2] == 4 then
      local _list_0 = c.victimes
      for _index_1 = 1, #_list_0 do
        local v = _list_0[_index_1]
        if v.pos[1] == 5 and v.pos[2] == 5 then
          if v.etage then
            etage = c
          else
            bloc = c
          end
        end
      end
    end
  end
  helpers.assertTrue(bloc, "la capture en bloc (52) doit être un coup")
  helpers.assertTrue(etage, "la capture d'un étage (16) doit être un coup distinct")
  ai:jouer(etage)
  local p = ai:piece(5, 5)
  helpers.assertTrue(p and p.forme == "pyramide", "la pyramide doit subsister")
  helpers.assertEqual(#p.etages, 1, "un seul étage doit rester")
  ai:annuler()
  ai:jouer(bloc)
  return helpers.assertFalse(ai:piece(5, 5), "la capture en bloc doit tout retirer")
end))
push(helpers.runTest("§3 un déplacement irrégulier ne capture jamais", function()
  local ai = Ai.vide()
  ai:placer("triangle", B, 9, 4, 8)
  ai:placer("rond", N, 9, 5, 4)
  ai.trait = B
  local c = mouv(ai:coups(), 4, 8, 5, 6)
  helpers.assertTrue(c, "le saut de cavalier (4,8)->(5,6) doit exister")
  return helpers.assertEqual(#c.victimes, 0, "un saut irrégulier ne capture pas")
end))
push(helpers.runTest("§4 retour : pose dans sa moitié, sans capture", function()
  local ai = Ai.vide()
  ai:donner_reserve(B, "rond", 5)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  local coups = ai:coups_complets()
  local cible = nil
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.type == "retour" and c.arrivee[1] == 4 and c.arrivee[2] == 4 then
      cible = c
    end
  end
  helpers.assertTrue(cible, "le retour en (4,4) doit être proposé")
  ai:jouer(cible)
  local p = ai:piece(4, 4)
  helpers.assertTrue(p, "la pièce retournée doit être posée")
  helpers.assertEqual(p.couleur, B, "la pièce retournée prend la couleur du joueur")
  return helpers.assertFalse(ai:piece(5, 5) == nil, "le retour ne capture jamais")
end))
push(helpers.runTest("§4 retour : interdit dans la moitié adverse", function()
  local ai = Ai.vide()
  ai:donner_reserve(B, "rond", 5)
  ai.trait = B
  local _list_0 = ai:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "retour" then
      helpers.assertTrue(c.arrivee[2] <= 8, "retour blanc hors de sa moitié")
    end
  end
end))
push(helpers.runTest("§4 réversibilité : la victime rejoint la réserve du capteur", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  local c = mouv(ai:coups(), 3, 3, 4, 4)
  ai:jouer(c)
  helpers.assertEqual(#ai.reserve[B], 1, "la victime doit entrer en réserve")
  helpers.assertEqual(ai.reserve[B][1].forme, "rond", "forme conservée")
  return helpers.assertEqual(ai.reserve[B][1].valeur, 5, "valeur conservée")
end))
push(helpers.runTest("§5 fin! : aucun coup légal = nul", function()
  local ai = Ai.vide()
  ai:placer("rond", N, 9, 1, 1)
  ai:placer("rond", B, 4, 2, 2)
  ai.trait = N
  helpers.assertEqual(#ai:coups(), 0, "aucun coup noir")
  return helpers.assertEqual(ai:fin(), 0, "partie nulle")
end))
local joue_mvt
joue_mvt = function(ai, x0, y0, x1, y1)
  local c = mouv(ai:coups(), x0, y0, x1, y1)
  if not (c) then
    error("mouvement absent (" .. tostring(x0) .. "," .. tostring(y0) .. ")->(" .. tostring(x1) .. "," .. tostring(y1) .. ")")
  end
  ai:jouer(c)
  return c
end
push(helpers.runTest("§5 bonis : somme des valeurs capturées ≥ seuil", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  ai.victoires = {
    bonis = {
      seuil = 5
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B, "victoire de Bien attendue")
  helpers.assertEqual(ai:raison_fin(), "bonis")
  return helpers.assertEqual(ai:fin(), -MAT, "du point de vue du Noir au trait")
end))
push(helpers.runTest("§5 corpore : nombre de pièces capturées ≥ seuil", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 6, 11)
  ai.trait = B
  ai.victoires = {
    corpore = {
      seuil = 1
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "corpore")
end))
push(helpers.runTest("§5 lite : somme ≥ seuil avec au plus chiffres chiffres", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 6, 11)
  ai.trait = B
  ai.victoires = {
    lite = {
      seuil = 5,
      chiffres = 1
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "lite")
end))
push(helpers.runTest("§5 honore : somme ≥ seuil avec au plus pieces pièces", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 6, 11)
  ai.trait = B
  ai.victoires = {
    honore = {
      seuil = 5,
      pieces = 1
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "honore")
end))
push(helpers.runTest("§5 honore_lite : combinaison lite et honore", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 6, 11)
  ai.trait = B
  ai.victoires = {
    honore_lite = {
      seuil = 5,
      chiffres = 1,
      pieces = 1
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "honore_lite")
end))
push(helpers.runTest("§5 proces : alias de lite", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 6, 11)
  ai.trait = B
  ai.victoires = {
    proces = {
      seuil = 5,
      chiffres = 1
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "proces")
end))
push(helpers.runTest("§5 pyramide : capture en bloc de la pyramide adverse", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 41, 3, 3)
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 5
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai.trait = B
  ai.victoires = {
    pyramide = { }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "pyramide")
end))
push(helpers.runTest("§5 pyramide : dernier étage capturé", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", B, 5, 3, 7)
  ai:placer("rond", N, 3, 6, 12)
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 5
    },
    {
      forme = "rond",
      valeur = 5
    }
  })
  ai.trait = B
  ai.victoires = {
    pyramide = { }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertFalse(ai:vainqueur(), "la pyramide subsiste")
  joue_mvt(ai, 6, 12, 5, 11)
  joue_mvt(ai, 3, 7, 4, 6)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "pyramide")
end))
push(helpers.runTest("§5 magna : 3 pièces en progression dans la moitié adverse", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 2, 1, 10)
  ai:placer("rond", B, 5, 2, 10)
  ai:placer("rond", B, 8, 3, 10)
  ai:placer("rond", B, 4, 1, 1)
  ai.trait = B
  ai.victoires = {
    magna = { }
  }
  joue_mvt(ai, 1, 1, 2, 2)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "magna")
end))
push(helpers.runTest("§5 superieure : deux progressions de types différents", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 2, 1, 10)
  ai:placer("rond", B, 4, 2, 10)
  ai:placer("rond", B, 6, 3, 10)
  ai:placer("rond", B, 8, 4, 10)
  ai:placer("rond", B, 4, 1, 1)
  ai.trait = B
  ai.victoires = {
    superieure = { }
  }
  joue_mvt(ai, 1, 1, 2, 2)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "superieure")
end))
push(helpers.runTest("§5 excellentissima : les trois types de progression", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 4, 1, 10)
  ai:placer("rond", B, 6, 2, 10)
  ai:placer("rond", B, 9, 3, 10)
  ai:placer("rond", B, 12, 4, 10)
  ai:placer("rond", B, 4, 1, 1)
  ai.trait = B
  ai.victoires = {
    excellentissima = { }
  }
  joue_mvt(ai, 1, 1, 2, 2)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "excellentissima")
end))
push(helpers.runTest("§5 geometrie=false : désactive la géométrie", function()
  local build
  build = function()
    local a = Ai.vide()
    a:placer("rond", B, 2, 1, 10)
    a:placer("rond", B, 5, 2, 11)
    a:placer("rond", B, 8, 3, 13)
    a:placer("rond", B, 4, 1, 1)
    a:placer("rond", N, 3, 8, 2)
    a.trait = B
    return a
  end
  local avec = build()
  avec.victoires = {
    magna = {
      geometrie = true
    }
  }
  joue_mvt(avec, 1, 1, 2, 2)
  helpers.assertFalse(avec:vainqueur(), "géométrie exigée : pas de victoire")
  local sans = build()
  sans.victoires = {
    magna = {
      geometrie = false
    }
  }
  joue_mvt(sans, 1, 1, 2, 2)
  helpers.assertEqual(sans:vainqueur(), B)
  return helpers.assertEqual(sans:raison_fin(), "magna")
end))
push(helpers.runTest("§5 plusieurs conditions : la première atteinte gagne", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  ai.victoires = {
    corpore = {
      seuil = 1
    },
    bonis = {
      seuil = 5
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "bonis", "bonis précède corpore dans l'ordre canonique")
end))
push(helpers.runTest("§5 seuil non atteint : la partie continue", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 6, 11)
  ai.trait = B
  ai.victoires = {
    bonis = {
      seuil = 100
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertFalse(ai:vainqueur(), "seuil non atteint")
  return helpers.assertEqual(ai:fin(), nil, "la partie continue")
end))
push(helpers.runTest("§5 nul par compteur de demi-coups sans progrès", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 4, 4, 4)
  ai:placer("rond", N, 4, 4, 12)
  ai.trait = B
  ai.victoires = {
    bonis = {
      seuil = 100
    }
  }
  ai.nul_apres = 2
  joue_mvt(ai, 4, 4, 3, 3)
  helpers.assertEqual(ai:vainqueur(), nil, "partie encore en cours")
  joue_mvt(ai, 4, 12, 3, 11)
  helpers.assertEqual(ai:vainqueur(), "nul")
  helpers.assertEqual(ai:raison_fin(), "nul")
  return helpers.assertEqual(ai:fin(), 0)
end))
push(helpers.runTest("§5 « capturées » : une pièce retournée reste comptée", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 4, 11)
  ai.trait = B
  ai.victoires = {
    bonis = {
      seuil = 100
    }
  }
  joue_mvt(ai, 3, 3, 4, 4)
  helpers.assertEqual(ai.capturees[B][1], 5, "valeur capturée enregistrée")
  joue_mvt(ai, 4, 11, 3, 10)
  local cible = nil
  local _list_0 = ai:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "retour" and c.arrivee[1] == 1 and c.arrivee[2] == 1 then
      cible = c
    end
  end
  helpers.assertTrue(cible, "le retour doit être proposé")
  ai:jouer(cible)
  helpers.assertEqual(#ai.reserve[B], 0, "la réserve est vidée par le retour")
  return helpers.assertEqual(ai.capturees[B][1], 5, "la capture reste comptée après retour")
end))
push(helpers.runTest("§5 la recherche poursuit la victoire choisie (corpore)", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 3, 6, 11)
  ai.trait = B
  ai.victoires = {
    corpore = {
      seuil = 1
    }
  }
  ai.nul_apres = 100
  local c = Recherche.meilleur_coup(ai, {
    niveau = 5
  })
  helpers.assertTrue(c, "un coup doit être trouvé")
  helpers.assertEqual(c.type, "mouvement")
  helpers.assertEqual(tostring(c.depart[1]) .. "," .. tostring(c.depart[2]), "3,3")
  helpers.assertEqual(tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2]), "4,4")
  ai:jouer(c)
  helpers.assertEqual(ai:vainqueur(), B)
  return helpers.assertEqual(ai:raison_fin(), "corpore")
end))
push(helpers.runTest("aller-retour jouer/annuler : 100 parties aléatoires", function()
  math.randomseed(20261010)
  local retours, captures = 0, 0
  for partie = 1, 100 do
    local ai = Ai.nouveau()
    for ply = 1, 40 do
      if ai:fin() then
        break
      end
      local coups = ai:coups()
      if #coups == 0 then
        break
      end
      local avant = etat_chaine(ai)
      local h1, h2 = ai:hachage()
      local c = coups[math.random(#coups)]
      ai:jouer(c)
      ai:annuler()
      helpers.assertEqual(etat_chaine(ai), avant, "plateau non restauré (p" .. tostring(partie) .. " ply" .. tostring(ply) .. ")")
      local h3, h4 = ai:hachage()
      helpers.assertEqual(tostring(h1) .. "," .. tostring(h2), tostring(h3) .. "," .. tostring(h4), "hachage non restauré (p" .. tostring(partie) .. " ply" .. tostring(ply) .. ")")
      if #c.victimes > 0 then
        captures = captures + 1
      end
      if c.type == "retour" then
        retours = retours + 1
      end
      ai:jouer(c)
    end
  end
  helpers.assertTrue(captures > 0, "aucune capture rencontrée")
  return helpers.assertTrue(retours > 0, "aucun retour rencontré")
end))
push(helpers.runTest("hachage : identique pour deux constructions identiques", function()
  local a = Ai.vide()
  a:placer("carre", B, 25, 3, 3)
  a:placer("rond", N, 6, 5, 5)
  a.trait = N
  local b = Ai.vide()
  b:placer("carre", B, 25, 3, 3)
  b:placer("rond", N, 6, 5, 5)
  b.trait = N
  local ha1, ha2 = a:hachage()
  local hb1, hb2 = b:hachage()
  helpers.assertEqual(tostring(ha1) .. "," .. tostring(ha2), tostring(hb1) .. "," .. tostring(hb2), "hachages différents")
  local c = Ai.vide()
  c:placer("carre", B, 25, 3, 3)
  c:placer("rond", N, 6, 5, 6)
  c.trait = N
  local hc1, hc2 = c:hachage()
  return helpers.assertNotEqual(tostring(ha1) .. "," .. tostring(ha2), tostring(hc1) .. "," .. tostring(hc2), "hachages identiques")
end))
local coup_chaine
coup_chaine = function(c)
  if c.type == "retour" then
    return "R" .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2]) .. "," .. tostring(code(c.choix.entry))
  else
    local vs
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = c.victimes
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        _accum_0[_len_0] = tostring(v.pos[1]) .. "," .. tostring(v.pos[2]) .. "," .. tostring(v.etage or 0)
        _len_0 = _len_0 + 1
      end
      vs = _accum_0
    end
    sort(vs)
    return "M" .. tostring(c.depart[1]) .. "," .. tostring(c.depart[2]) .. ">" .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2]) .. "," .. tostring(concat(vs, ';'))
  end
end
local coups_chaine
coups_chaine = function(obj)
  local cs
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = obj:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = coup_chaine(c)
      _len_0 = _len_0 + 1
    end
    cs = _accum_0
  end
  sort(cs)
  return concat(cs, " ")
end
push(helpers.runTest("exporter/importer : aller-retour sur 50 parties aléatoires", function()
  math.randomseed(20261010)
  for partie = 1, 50 do
    local ai = Ai.nouveau()
    local plys = math.random(3, 30)
    for ply = 1, plys do
      if ai:fin() then
        break
      end
      local cs = ai:coups()
      if #cs == 0 then
        break
      end
      ai:jouer(cs[math.random(#cs)])
    end
    local ch = ai:exporter()
    local b = Ai.importer(ch)
    helpers.assertEqual(coups_chaine(ai), coups_chaine(b), "coups légaux différents (partie " .. tostring(partie) .. ")")
    helpers.assertEqual(tostring(ai:fin()), tostring(b:fin()), "fin! différent (partie " .. tostring(partie) .. ")")
    helpers.assertEqual(tostring(ai:vainqueur()), tostring(b:vainqueur()), "vainqueur! différent (partie " .. tostring(partie) .. ")")
    helpers.assertEqual(tostring(ai:raison_fin()), tostring(b:raison_fin()), "raison_fin! différent (partie " .. tostring(partie) .. ")")
    local a1, a2 = ai:hachage()
    local b1, b2 = b:hachage()
    helpers.assertEqual(tostring(a1) .. "," .. tostring(a2), tostring(b1) .. "," .. tostring(b2), "hachage différent (partie " .. tostring(partie) .. ")")
  end
end))
push(helpers.runTest("exporter/importer : config victoires et nul conservées", function()
  local ai = Ai.nouveau({
    victoires = {
      corpore = {
        seuil = 3
      },
      magna = {
        geometrie = false
      }
    },
    nul_apres = 42
  })
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  local b = Ai.importer(ai:exporter())
  helpers.assertEqual(b.nul_apres, 42, "nul_apres conservé")
  helpers.assertEqual(b.victoires.corpore.seuil, 3, "seuil corpore conservé")
  helpers.assertEqual(b.victoires.magna.geometrie, false, "geometrie magna conservée")
  return helpers.assertTrue(b.victoires.bonis == nil, "bonis absent conservé")
end))
push(helpers.runTest("sauvegarde existante : import d'une pyramide aux anciens étages", function()
  local anciens_b = {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "triangle",
      valeur = 25
    },
    {
      forme = "triangle",
      valeur = 36
    },
    {
      forme = "carre",
      valeur = 49
    },
    {
      forme = "carre",
      valeur = 64
    }
  }
  local anciens_n = {
    {
      forme = "rond",
      valeur = 1
    },
    {
      forme = "rond",
      valeur = 4
    },
    {
      forme = "triangle",
      valeur = 9
    },
    {
      forme = "triangle",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 25
    },
    {
      forme = "carre",
      valeur = 36
    }
  }
  local ai = Ai.vide()
  ai:placer_pyramide(B, 7, 2, anciens_b)
  ai:placer_pyramide(N, 1, 15, anciens_n)
  local ch = ai:exporter()
  helpers.assertTrue(ch:match("1PR16%+T25%+T36%+C49%+C64") ~= nil, "les étages de l'ancienne pyramide sont bien écrits dans le .sav")
  local b = Ai.importer(ch)
  local p = b:piece(7, 2)
  helpers.assertEqual(#p.etages, 5, "cinq étages conservés au rechargement")
  local total = 0
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    total = total + e.valeur
  end
  helpers.assertEqual(total, 190, "total 190 de l'ancienne pyramide conservé")
  local q = b:piece(1, 15)
  helpers.assertEqual(#q.etages, 6, "six étages conservés pour l'autre camp")
  local c = Ai.decodage_coup("d1e3xe4:2")
  helpers.assertTrue(c ~= nil, "codage d'un coup avec étage relu")
  return helpers.assertEqual(c.victimes[1].etage, 2, "« :2 » reste l'index de l'étage")
end))
local position_symetrique
position_symetrique = function()
  local ai = Ai.vide()
  local specs = {
    {
      2,
      4,
      "rond",
      4
    },
    {
      4,
      4,
      "rond",
      16
    },
    {
      6,
      4,
      "rond",
      36
    },
    {
      3,
      5,
      "triangle",
      9
    },
    {
      5,
      5,
      "triangle",
      25
    },
    {
      4,
      6,
      "carre",
      49
    },
    {
      6,
      6,
      "carre",
      81
    }
  }
  for _index_0 = 1, #specs do
    local s = specs[_index_0]
    ai:placer(s[3], B, s[4], s[1], s[2])
    ai:placer(s[3], N, s[4], s[1], 17 - s[2])
  end
  return ai
end
local joue_partie
joue_partie = function(position, choisir, ply_max)
  local ai = position()
  ai.trait = B
  ai:recalculer_hachage()
  for ply = 1, ply_max do
    local f = ai:fin()
    if f then
      local g = ai:vainqueur()
      return (g == "nul" and "nul" or (g == B and "B" or "N")), ai
    end
    local coups = ai:coups()
    if #coups == 0 then
      return "nul", ai
    end
    local c = choisir(ai, coups)
    if not (c) then
      return "nul", ai
    end
    ai:jouer(c)
  end
  return "nul", ai
end
local materiel
materiel = function(ai)
  local s = 0
  for y = 1, ai.rows do
    for x = 1, ai.cols do
      local p = ai:piece(x, y)
      if p then
        local v = ai:valeur_en(x, y)
        s = s + (p.couleur == B and v or -v)
      end
    end
  end
  return s
end
local PROFONDEUR_PRATIQUE = {
  [3] = 1,
  [5] = 2
}
local coup_niveau
coup_niveau = function(ai, niveau)
  local cfg = Recherche.NIVEAUX[niveau]
  return Recherche.meilleur_coup(ai, {
    profondeur = PROFONDEUR_PRATIQUE[niveau] or cfg.profondeur,
    temps = math.huge,
    bruit = cfg.bruit
  })
end
push(helpers.runTest("force : niveau 5 bat niveau 1 (≥ 4/6, couleurs alternées)", function()
  math.randomseed(999)
  local gagnes = 0
  local total = 6
  for partie = 1, total do
    local fort_blanc = partie % 2 == 1
    local choisir
    choisir = function(ai, coups)
      local est_fort = (ai.trait == B) == fort_blanc
      if not est_fort then
        return coups[math.random(#coups)]
      end
      return coup_niveau(ai, 5)
    end
    local issue, ai = joue_partie(position_symetrique, choisir, 30)
    local gagnant
    if issue == "nul" then
      local m = materiel(ai)
      gagnant = (m > 0 and B) or (m < 0 and N) or 0
    else
      gagnant = 0
    end
    if gagnant == (fort_blanc and B or N) then
      gagnes = gagnes + 1
    end
  end
  return helpers.assertTrue(gagnes >= 4, "le niveau 5 n'a gagné que " .. tostring(gagnes) .. "/" .. tostring(total))
end))
push(helpers.runTest("force : niveau 3 bat un joueur aléatoire (≥ 5/6)", function()
  math.randomseed(4242)
  local gagnes = 0
  local total = 6
  for partie = 1, total do
    local fort_blanc = partie % 2 == 1
    local choisir
    choisir = function(ai, coups)
      local est_fort = (ai.trait == B) == fort_blanc
      if not est_fort then
        return coups[math.random(#coups)]
      end
      return coup_niveau(ai, 3)
    end
    local issue, ai = joue_partie(position_symetrique, choisir, 30)
    local gagnant
    if issue == "nul" then
      local m = materiel(ai)
      gagnant = (m > 0 and B) or (m < 0 and N) or 0
    else
      gagnant = 0
    end
    if gagnant == (fort_blanc and B or N) then
      gagnes = gagnes + 1
    end
  end
  return helpers.assertTrue(gagnes >= 5, "le niveau 3 n'a gagné que " .. tostring(gagnes) .. "/" .. tostring(total))
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

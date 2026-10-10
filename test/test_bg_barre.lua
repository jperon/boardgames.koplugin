local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local D = require("bg_disposition").Disposition
local Barre = require("bg_barre").Barre
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local portrait
portrait = function()
  return D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 6,
    taille_min_icone = 40,
    marge = 10
  })
end
push(helpers.runTest("ordre standard puis extras, icônes stock non vides", function()
  local d = portrait()
  local extras = {
    {
      icone = "check",
      nom = "Terminer",
      rappel = (function() end),
      actif = true
    },
    {
      icone = "plus",
      nom = "Réintroduire",
      rappel = (function() end),
      actif = false
    }
  }
  local b = Barre.construire({
    disposition = d,
    extras = extras
  })
  helpers.assertEqual(#b.boutons, 7)
  helpers.assertEqual(b.boutons[1].nom, "Nouvelle partie…")
  helpers.assertEqual(b.boutons[2].nom, "Annuler")
  helpers.assertEqual(b.boutons[3].nom, "Réglages")
  helpers.assertEqual(b.boutons[4].nom, "Règles")
  helpers.assertEqual(b.boutons[5].nom, "Quitter")
  helpers.assertEqual(b.boutons[6].nom, "Terminer")
  helpers.assertEqual(b.boutons[7].nom, "Réintroduire")
  helpers.assertEqual(b.boutons[1].icone, "cre.render.reload")
  helpers.assertEqual(b.boutons[2].icone, "chevron.left")
  helpers.assertEqual(b.boutons[3].icone, "appbar.settings")
  helpers.assertEqual(b.boutons[4].icone, "notice-question")
  helpers.assertEqual(b.boutons[5].icone, "exit")
  local _list_0 = b.boutons
  for _index_0 = 1, #_list_0 do
    local x = _list_0[_index_0]
    helpers.assertTrue(x.icone and #x.icone > 0, "icône non vide")
  end
end))
push(helpers.runTest("barre standard : « Règles » avant « Quitter », action regles", function()
  local noms
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = Barre.standard
    for _index_0 = 1, #_list_0 do
      local s = _list_0[_index_0]
      _accum_0[_len_0] = s.nom
      _len_0 = _len_0 + 1
    end
    noms = _accum_0
  end
  helpers.assertEqual(table.concat(noms, "|"), "Nouvelle partie…|Annuler|Réglages|Règles|Quitter")
  local i_regles = nil
  local i_quitter = nil
  for i, s in ipairs(Barre.standard) do
    if s.nom == "Règles" then
      i_regles = i
    end
    if s.nom == "Quitter" then
      i_quitter = i
    end
  end
  helpers.assertTrue(i_regles and i_regles < i_quitter, "Règles avant Quitter")
  helpers.assertEqual(Barre.standard[i_regles].action, "regles")
  return helpers.assertEqual(Barre.standard[i_regles].icone, "notice-question")
end))
push(helpers.runTest("peut_annuler faux -> Annuler inactif (grisé)", function()
  local b = Barre.construire({
    disposition = portrait(),
    peut_annuler = false
  })
  local annuler = b.boutons[2]
  helpers.assertFalse(annuler.actif)
  helpers.assertTrue(annuler.dim, "grisé")
  local b2 = Barre.construire({
    disposition = portrait(),
    peut_annuler = true
  })
  return helpers.assertTrue(b2.boutons[2].actif)
end))
push(helpers.runTest("bouton inactif : ne réagit pas (rappel non appelé)", function()
  local appele = false
  local b = Barre.construire({
    disposition = portrait(),
    extras = {
      {
        icone = "plus",
        nom = "Réservé",
        rappel = (function()
          appele = true
        end),
        actif = false
      }
    }
  })
  local extra = b.boutons[6]
  helpers.assertTrue(extra.dim)
  local recu = Barre.declencher(extra)
  helpers.assertFalse(recu, "inactif -> faux")
  return helpers.assertFalse(appele, "rappel non appelé")
end))
push(helpers.runTest("bouton actif : déclenche son rappel", function()
  local appele = false
  local b = Barre.construire({
    disposition = portrait(),
    extras = {
      {
        icone = "check",
        nom = "Terminer",
        rappel = (function()
          appele = true
        end),
        actif = true
      }
    }
  })
  helpers.assertTrue(Barre.declencher(b.boutons[6]))
  return helpers.assertTrue(appele)
end))
push(helpers.runTest("rects depuis la disposition, distincts et dans la barre", function()
  local d = portrait()
  local b = Barre.construire({
    disposition = d,
    extras = {
      {
        icone = "check",
        nom = "A",
        rappel = (function() end)
      },
      {
        icone = "plus",
        nom = "B",
        rappel = (function() end)
      }
    }
  })
  local positions = { }
  for i, x in ipairs(b.boutons) do
    local r = x.rect
    local expected = D.bouton_rect(d, i)
    helpers.assertEqual(r.x, expected.x)
    helpers.assertEqual(r.y, expected.y)
    local cle = tostring(r.x) .. "," .. tostring(r.y)
    helpers.assertFalse(positions[cle], "deux boutons au même endroit")
    positions[cle] = true
  end
end))
push(helpers.runTest("trouver : renvoie le bouton sous le point, nil ailleurs", function()
  local b = Barre.construire({
    disposition = portrait()
  })
  local r2 = b.boutons[2].rect
  local trouve = Barre.trouver(b, r2.x + 1, r2.y + 1)
  helpers.assertEqual(trouve.nom, "Annuler")
  return helpers.assertEqual(Barre.trouver(b, 1, 1), nil)
end))
push(helpers.runTest("widget : une icône par bouton, positionnée par overlap_offset", function()
  local vus = { }
  Barre.new_icon = function(nom, taille)
    local ic = {
      icon = nom,
      width = taille,
      height = taille
    }
    vus[#vus + 1] = ic
    return ic
  end
  local b = Barre.construire({
    disposition = portrait(),
    extras = {
      {
        icone = "check",
        nom = "Terminer",
        rappel = (function() end)
      }
    }
  })
  local g = Barre.widget(b)
  helpers.assertEqual(#vus, 6, "une icône par bouton")
  for i, ic in ipairs(vus) do
    local r = b.boutons[i].rect
    helpers.assertEqual(ic.overlap_offset[1], r.x)
    helpers.assertEqual(ic.overlap_offset[2], r.y)
  end
end))
push(helpers.runTest("appui long : InfoMessage modale avec le nom", function()
  faux.UIManager.affichages = { }
  Barre.afficher_nom("Quitter")
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(d.text, "Quitter")
  return helpers.assertTrue(d.modal, "au-dessus du plateau")
end))
push(helpers.runTest("taille_max_icone : defaut Screen:scaleBySize(64)", function()
  local Device = require("device")
  local scale = Device.screen.scaleBySize
  Device.screen.scaleBySize = nil
  helpers.assertEqual(Barre.taille_max_icone(), 64, "sans scaleBySize -> 64 px")
  Device.screen.scaleBySize = function(_, dp)
    return dp * 2
  end
  helpers.assertEqual(Barre.taille_max_icone(), 128, "scaleBySize appliqué (64 dp -> 128 px)")
  Device.screen.scaleBySize = scale
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

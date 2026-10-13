local helpers = require("test.helpers")
local Nulles = require("bg_nulles").Nulles
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local piece
piece = function(type, couleur, case_couleur)
  return {
    type = type,
    couleur = couleur,
    case_couleur = case_couleur
  }
end
local roi_blanc = piece("K", 1, 0)
local roi_noir = piece("K", 2, 0)
push(helpers.runTest("roi seul contre roi : matériel insuffisant", function()
  local pieces = {
    roi_blanc,
    roi_noir
  }
  return helpers.assertTrue(Nulles.materiel_insuffisant(pieces, "K vs K doit être nul"))
end))
push(helpers.runTest("roi + fou contre roi : matériel insuffisant", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("B", 1, 0)
  }
  return helpers.assertTrue(Nulles.materiel_insuffisant(pieces, "K+B vs K doit être nul"))
end))
push(helpers.runTest("roi + cavalier contre roi : matériel insuffisant", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("N", 1, 1)
  }
  return helpers.assertTrue(Nulles.materiel_insuffisant(pieces, "K+N vs K doit être nul"))
end))
push(helpers.runTest("fous de même couleur de case (les deux camps) : nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("B", 1, 0),
    piece("B", 2, 0)
  }
  return helpers.assertTrue(Nulles.materiel_insuffisant(pieces, "K+B vs K+B, fous sur la même couleur de case : nul"))
end))
push(helpers.runTest("deux fous blancs de même couleur de case contre roi : nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("B", 1, 1),
    piece("B", 1, 1)
  }
  return helpers.assertTrue(Nulles.materiel_insuffisant(pieces, "fous de même couleur de case : nul"))
end))
push(helpers.runTest("fous de couleurs de case opposées : PAS nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("B", 1, 0),
    piece("B", 2, 1)
  }
  return helpers.assertFalse(Nulles.materiel_insuffisant(pieces, "fous sur des couleurs de case opposées : pas une nulle matérielle"))
end))
push(helpers.runTest("roi + tour contre roi : PAS nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("R", 1, 0)
  }
  return helpers.assertFalse(Nulles.materiel_insuffisant(pieces))
end))
push(helpers.runTest("roi + pion contre roi : PAS nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("P", 1, 0)
  }
  return helpers.assertFalse(Nulles.materiel_insuffisant(pieces))
end))
push(helpers.runTest("roi + deux cavaliers contre roi : PAS nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("N", 1, 0),
    piece("N", 1, 1)
  }
  return helpers.assertFalse(Nulles.materiel_insuffisant(pieces))
end))
push(helpers.runTest("roi + dame contre roi : PAS nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("Q", 1, 0)
  }
  return helpers.assertFalse(Nulles.materiel_insuffisant(pieces))
end))
push(helpers.runTest("roi + fou + cavalier contre roi : PAS nul", function()
  local pieces = {
    roi_blanc,
    roi_noir,
    piece("B", 1, 0),
    piece("N", 1, 1)
  }
  return helpers.assertFalse(Nulles.materiel_insuffisant(pieces))
end))
push(helpers.runTest("cinquante coups : 99 demi-coups sans prise, ce n'est pas encore nul", function()
  local suivi = Nulles.nouveau_suivi()
  suivi:ajouter("dep", false)
  for i = 1, 99 do
    suivi:ajouter("p" .. tostring(i), false)
  end
  helpers.assertEqual(suivi:demi_coups_sans_prise(), 99, "99 demi-coups sans prise")
  return helpers.assertFalse(suivi:cinquante_coups(), "99 < 100 : pas nul")
end))
push(helpers.runTest("cinquante coups : 100 demi-coups sans prise, c'est nul", function()
  local suivi = Nulles.nouveau_suivi()
  suivi:ajouter("dep", false)
  for i = 1, 100 do
    suivi:ajouter("p" .. tostring(i), false)
  end
  helpers.assertEqual(suivi:demi_coups_sans_prise(), 100, "100 demi-coups sans prise")
  return helpers.assertTrue(suivi:cinquante_coups(), "100 >= 100 : nul")
end))
push(helpers.runTest("cinquante coups : une prise remet le compteur à zéro", function()
  local suivi = Nulles.nouveau_suivi()
  suivi:ajouter("dep", false)
  for i = 1, 59 do
    suivi:ajouter("p" .. tostring(i), false)
  end
  helpers.assertEqual(suivi:demi_coups_sans_prise(), 59)
  helpers.assertFalse(suivi:cinquante_coups(), "encore 41 demi-coups de marge")
  suivi:ajouter("prise", true)
  helpers.assertEqual(suivi:demi_coups_sans_prise(), 0, "prise : compteur remis à zéro")
  helpers.assertFalse(suivi:cinquante_coups(), "compteur à zéro après une prise")
  for i = 1, 99 do
    suivi:ajouter("q" .. tostring(i), false)
  end
  helpers.assertFalse(suivi:cinquante_coups(), "99 demi-coups depuis la prise")
  suivi:ajouter("q100", false)
  return helpers.assertTrue(suivi:cinquante_coups(), "100 demi-coups depuis la prise")
end))
push(helpers.runTest("répétitions : deux occurrences, ce n'est pas encore nul", function()
  local suivi = Nulles.nouveau_suivi()
  suivi:ajouter("A", false)
  suivi:ajouter("B", false)
  suivi:ajouter("A", false)
  helpers.assertEqual(suivi:nb_repetitions(), 2)
  return helpers.assertFalse(suivi:triple_repetition(), "2 répétitions : pas nul")
end))
push(helpers.runTest("répétitions : triple après A B A B A B A B A", function()
  local suivi = Nulles.nouveau_suivi()
  suivi:ajouter("A", false)
  for i = 1, 8 do
    suivi:ajouter(((function()
      if i % 2 == 1 then
        return "B"
      else
        return "A"
      end
    end)()), false)
  end
  helpers.assertEqual(suivi:nb_repetitions(), 5, "A apparaît 5 fois")
  return helpers.assertTrue(suivi:triple_repetition(), "3 occurrences ou plus : nul")
end))
push(helpers.runTest("répétitions : une prise efface l'historique", function()
  local suivi = Nulles.nouveau_suivi()
  suivi:ajouter("A", false)
  suivi:ajouter("B", false)
  suivi:ajouter("A", false)
  helpers.assertEqual(suivi:nb_repetitions(), 2)
  suivi:ajouter("A-prise", true)
  helpers.assertEqual(suivi:nb_repetitions(), 1, "historique vidé puis clé courante ajoutée")
  helpers.assertFalse(suivi:triple_repetition())
  suivi:ajouter("C", false)
  suivi:ajouter("D", false)
  helpers.assertEqual(suivi:nb_repetitions(), 1, "une seule occurrence de chaque clé depuis la prise")
  return helpers.assertFalse(suivi:triple_repetition())
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

local helpers = require("test.helpers")
local concat
concat = table.concat
local Partie = require("bg_partie")
local Archive = require("bg_archive")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local meme_liste
meme_liste = function(a, b, msg)
  helpers.assertEqual(#a, #b, tostring(tostring(msg or "liste")) .. " : " .. tostring(#a) .. " elements contre " .. tostring(#b))
  for i = 1, #b do
    helpers.assertEqual(a[i], b[i], tostring(tostring(msg or "liste")) .. " : element " .. tostring(i))
  end
  return true
end
local BASE = "./tests/tmp/bg_archive"
os.execute("mkdir -p " .. tostring(BASE))
os.execute("rm -rf " .. tostring(BASE))
Archive.data_dir = BASE
local partie_echecs
partie_echecs = function()
  return Partie.nouvelle({
    jeu = "echecs",
    date = "20261013-142501",
    blancs = "Humain",
    noirs = "Machine (niveau 5)",
    resultat = "1-0",
    config = {
      machine = true,
      joueur = 1,
      niveau = 5
    },
    coups = {
      "e2e4",
      "e7e5",
      "f1c4",
      "b8c6",
      "d1h5",
      "g8f6",
      "h5f7"
    }
  })
end
local SECONDE = {
  sec = 1
}
Archive.maintenant = function()
  return {
    year = 2026,
    month = 10,
    day = 13,
    hour = 14,
    min = 25,
    sec = SECONDE.sec,
    isdst = false
  }
end
local avancer
avancer = function(n)
  SECONDE.sec = n
  return nil
end
push(helpers.runTest("dossier : <data_dir>/bg_parties/<jeu>", function()
  helpers.assertEqual(Archive.dossier("echecs"), tostring(BASE) .. "/bg_parties/echecs")
  return helpers.assertEqual(Archive.dossier("othello"), tostring(BASE) .. "/bg_parties/othello")
end))
push(helpers.runTest("sauver : nom horodate, contenu relisible", function()
  local chemin = Archive.sauver(partie_echecs())
  helpers.assertTrue(type(chemin) == "string", "chemin : " .. tostring(tostring(chemin)))
  local attendu = tostring(BASE) .. "/bg_parties/echecs/20261013-142501.bgp"
  helpers.assertEqual(chemin, attendu)
  local texte = nil
  do
    local f = io.open(chemin, "r")
    if f then
      texte = f:read("*a")
      f:close()
    end
  end
  local p = Partie.parser(texte)
  helpers.assertTrue(p ~= nil, "archive relisible")
  meme_liste(p.coups, partie_echecs().coups, "coups relus")
  return helpers.assertEqual(p.resultat, "1-0")
end))
push(helpers.runTest("sauver : deux parties dans la meme seconde -> deux fichiers", function()
  avancer(2)
  local a = Archive.sauver(partie_echecs())
  local b = Archive.sauver(partie_echecs())
  helpers.assertNotEqual(a, b, "chemins distincts")
  helpers.assertEqual(a, tostring(BASE) .. "/bg_parties/echecs/20261013-142502.bgp")
  helpers.assertEqual(b, tostring(BASE) .. "/bg_parties/echecs/20261013-142502-2.bgp")
  local c = Archive.sauver(partie_echecs())
  helpers.assertEqual(c, tostring(BASE) .. "/bg_parties/echecs/20261013-142502-3.bgp")
  local _list_0 = {
    a,
    b,
    c
  }
  for _index_0 = 1, #_list_0 do
    local chemin = _list_0[_index_0]
    helpers.assertTrue(io.open(chemin, "r") ~= nil, tostring(chemin) .. " existe")
  end
end))
push(helpers.runTest("sauver : sans nom de jeu -> erreur, rien d'ecrit", function()
  local chemin, err = Archive.sauver(Partie.nouvelle({
    blancs = "X"
  }))
  helpers.assertEqual(chemin, nil)
  return helpers.assertTrue((type(err == "string")) and #err > 0, "erreur lisible : " .. tostring(tostring(err)))
end))
push(helpers.runTest("sauver : nom de jeu contenant un separateur de chemin refuse", function()
  local chemin, err = Archive.sauver(Partie.nouvelle({
    jeu = "../echecs"
  }))
  helpers.assertEqual(chemin, nil)
  return helpers.assertTrue((type(err == "string")) and #err > 0, "erreur lisible : " .. tostring(tostring(err)))
end))
push(helpers.runTest("lister : trié du plus récent au plus ancien", function()
  local liste = Archive.lister("echecs")
  helpers.assertEqual(#liste, 4)
  local noms = { }
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    noms[#noms + 1] = e.chemin:match("([^/]*)$")
  end
  local attendus = {
    "20261013-142502-3.bgp",
    "20261013-142502-2.bgp",
    "20261013-142502.bgp",
    "20261013-142501.bgp"
  }
  return helpers.assertEqual(concat(noms, " "), concat(attendus, " "), "ordre décroissant")
end))
push(helpers.runTest("lister : chaque entrée expose la partie relue", function()
  local liste = Archive.lister("echecs")
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    helpers.assertEqual(e.erreur, nil)
    helpers.assertEqual(e.partie.jeu, "echecs")
    meme_liste(e.partie.coups, partie_echecs().coups, "coups de l'entree")
  end
end))
push(helpers.runTest("lister : fichier corrompu -> entrée avec erreur, pas de plantage", function()
  local chemin = tostring(BASE) .. "/bg_parties/echecs/20261013-142503.bgp"
  do
    local f = io.open(chemin, "w")
    if f then
      f:write("ceci n'est pas une partie\n")
      f:close()
    end
  end
  local liste = Archive.lister("echecs")
  helpers.assertEqual(#liste, 5)
  local corrompu = liste[1]
  helpers.assertEqual(corrompu.chemin, chemin)
  helpers.assertEqual(corrompu.partie, nil)
  helpers.assertTrue((type(corrompu.erreur == "string")) and #corrompu.erreur > 0, "erreur : " .. tostring(tostring(corrompu.erreur)))
  local vide = tostring(BASE) .. "/bg_parties/echecs/20261013-142504.bgp"
  do
    local f = io.open(vide, "w")
    if f then
      f:close()
    end
  end
  liste = Archive.lister("echecs")
  helpers.assertEqual(#liste, 6)
  helpers.assertEqual(liste[1].partie, nil)
  return helpers.assertTrue(type(liste[1].erreur) == "string")
end))
push(helpers.runTest("lister : jeu inconnu -> liste vide", function()
  return helpers.assertEqual(#Archive.lister("rithmomachie"), 0)
end))
push(helpers.runTest("lire : chemin valide -> partie ; chemin corrompu -> nil, erreur", function()
  local p = Archive.lire(tostring(BASE) .. "/bg_parties/echecs/20261013-142501.bgp")
  helpers.assertEqual(p.jeu, "echecs")
  local p2, err = Archive.lire(tostring(BASE) .. "/bg_parties/echecs/20261013-142503.bgp")
  helpers.assertEqual(p2, nil)
  helpers.assertTrue((type(err == "string")) and #err > 0, "erreur lisible : " .. tostring(tostring(err)))
  local p3, err3 = Archive.lire(tostring(BASE) .. "/bg_parties/echecs/absent.bgp")
  helpers.assertEqual(p3, nil)
  return helpers.assertTrue(type(err3) == "string")
end))
push(helpers.runTest("supprimer : vrai puis nil, err", function()
  local chemin = Archive.lister("echecs")[#Archive.lister("echecs")].chemin
  helpers.assertTrue(Archive.supprimer(chemin))
  helpers.assertEqual(io.open(chemin, "r"), nil, "fichier disparu")
  local reste, err = Archive.supprimer(chemin)
  helpers.assertEqual(reste, nil)
  return helpers.assertTrue(type(err) == "string")
end))
os.execute("rm -rf " .. tostring(BASE))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

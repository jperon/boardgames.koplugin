local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local concat
concat = table.concat
local gsub
gsub = string.gsub
local Go = require("bg_go")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local SAV = "./tests/tmp/go.sav"
os.execute("mkdir -p tests/tmp")
local poser
poser = function(liste)
  for _index_0 = 1, #liste do
    local _des_0 = liste[_index_0]
    local x, y, c
    x, y, c = _des_0[1], _des_0[2], _des_0[3]
    Go.plateau[y][x] = c
  end
  Go.vues[Go:cle()] = true
  return true
end
push(helpers.runTest("go : commencer 9 par defaut, vide, les noirs commencent", function()
  Go:commencer()
  helpers.assertEqual(Go.taille, 9)
  helpers.assertEqual(Go.joueur, 1, "les noirs commencent")
  helpers.assertEqual(#Go.plateau, 9)
  helpers.assertEqual(#Go.plateau[1], 9)
  local plateau = Go.plateau
  for _index_0 = 1, #plateau do
    local ligne = plateau[_index_0]
    for _index_1 = 1, #ligne do
      local cellule = ligne[_index_1]
      helpers.assertEqual(cellule, 0, "plateau vide")
    end
  end
  helpers.assertEqual(Go.captures[1], 0)
  helpers.assertEqual(Go.captures[2], 0)
  local n_coups = Go:coups()
  helpers.assertEqual(#n_coups, 0)
  return helpers.assertFalse(Go:deux_passes())
end))
push(helpers.runTest("go : tailles 9, 13 et 19", function()
  local _list_0 = {
    9,
    13,
    19
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    Go:commencer(taille)
    helpers.assertEqual(Go.taille, taille)
    helpers.assertEqual(#Go.plateau, taille)
    helpers.assertEqual(Go.plateau[taille][taille], 0, "la case existe et est vide")
    helpers.assertTrue(Go:verifier_coup(1, 1))
    helpers.assertTrue(Go:verifier_coup(taille, taille))
  end
end))
push(helpers.runTest("go : nom de case sans la lettre i, rangee 1 en bas", function()
  Go:commencer(19)
  local colonnes = { }
  for x = 1, 19 do
    colonnes[x] = Go:lettre(x)
  end
  local attendues = ""
  for i = 1, 10 do
    attendues = attendues .. colonnes[i]
  end
  helpers.assertEqual(attendues, "abcdefghjk", "colonnes 1..10 sans le i")
  helpers.assertEqual(colonnes[19], "t")
  local nom = Go:nom_case(4, 1)
  helpers.assertEqual(nom, "d19", "y = 1 est la rangee du haut")
  nom = Go:nom_case(4, 19)
  helpers.assertEqual(nom, "d1", "y = 19 est la rangee du bas")
  nom = Go:nom_case(9, 1)
  helpers.assertEqual(nom, "j19", "colonne 9 -> j")
  local x, y = Go:case("j19")
  helpers.assertEqual(x, 9)
  helpers.assertEqual(y, 1)
  helpers.assertEqual((select(2, Go:case("d4"))), 19 - 4 + 1)
  helpers.assertEqual((Go:case("i4")), nil, "la lettre i n'existe pas")
  helpers.assertEqual((Go:case("z9")), nil, "hors plateau")
  helpers.assertEqual((Go:case("d99")), nil, "rangee hors plateau")
  return helpers.assertEqual((Go:case("n'importe quoi")), nil)
end))
push(helpers.runTest("go : le coup journalise porte le bon nom", function()
  Go:commencer(9)
  Go:placer(4, 6)
  helpers.assertEqual(Go:coups()[1], "d4")
  Go:passer()
  Go:placer(5, 6)
  return helpers.assertEqual(table.concat(Go:coups(), ","), "d4,pass,e4")
end))
push(helpers.runTest("go : capture simple d'une pierre", function()
  Go:commencer(9)
  poser({
    {
      2,
      2,
      1
    },
    {
      2,
      3,
      2
    },
    {
      1,
      2,
      2
    },
    {
      3,
      2,
      2
    }
  })
  Go.joueur = 2
  local cases, lib = Go:groupe(2, 2)
  helpers.assertEqual(#cases, 1)
  helpers.assertEqual(#lib, 1, "la pierre noir est en atari")
  helpers.assertTrue(Go:verifier_coup(2, 1))
  Go:placer(2, 1)
  helpers.assertEqual(Go.plateau[2][2], 0, "la pierre est capturee")
  helpers.assertEqual(Go.captures[2], 1, "un point pour les blancs")
  helpers.assertEqual(Go.captures[1], 0)
  return helpers.assertEqual(Go.joueur, 1)
end))
push(helpers.runTest("go : capture d'un groupe de trois pierres dans un coin", function()
  Go:commencer(9)
  poser({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      1
    },
    {
      1,
      2,
      1
    },
    {
      3,
      1,
      2
    },
    {
      1,
      3,
      2
    }
  })
  Go.joueur = 2
  local cases, lib = Go:groupe(1, 1)
  helpers.assertEqual(#cases, 3)
  helpers.assertEqual(#lib, 1, "une seule liberte")
  Go:placer(2, 2)
  helpers.assertEqual(Go.plateau[1][1], 0)
  helpers.assertEqual(Go.plateau[1][2], 0)
  helpers.assertEqual(Go.plateau[2][1], 0)
  return helpers.assertEqual(Go.captures[2], 3, "trois pierres prises au coin")
end))
push(helpers.runTest("go : capture de quatre groupes par un seul coup", function()
  Go:commencer(9)
  poser({
    {
      4,
      5,
      1
    },
    {
      6,
      5,
      1
    },
    {
      5,
      4,
      1
    },
    {
      5,
      6,
      1
    },
    {
      3,
      5,
      2
    },
    {
      4,
      4,
      2
    },
    {
      4,
      6,
      2
    },
    {
      6,
      4,
      2
    },
    {
      6,
      6,
      2
    },
    {
      7,
      5,
      2
    },
    {
      5,
      3,
      2
    },
    {
      5,
      7,
      2
    }
  })
  Go.joueur = 2
  helpers.assertTrue(Go:verifier_coup(5, 5))
  Go:placer(5, 5)
  helpers.assertEqual(Go.plateau[5][4], 0)
  helpers.assertEqual(Go.plateau[5][6], 0)
  helpers.assertEqual(Go.plateau[4][5], 0)
  helpers.assertEqual(Go.plateau[6][5], 0)
  return helpers.assertEqual(Go.captures[2], 4, "quatre pierres, quatre groupes")
end))
push(helpers.runTest("go : la capture est comptee par le camp qui la fait", function()
  Go:commencer(9)
  poser({
    {
      2,
      2,
      2
    },
    {
      1,
      2,
      1
    },
    {
      3,
      2,
      1
    },
    {
      2,
      1,
      1
    }
  })
  Go.joueur = 1
  helpers.assertEqual(#select(2, Go:groupe(2, 2)), 1, "pierre blanche en atari")
  Go:placer(2, 3)
  helpers.assertEqual(Go.plateau[2][2], 0, "pierre blanche capturee")
  helpers.assertEqual(Go.captures[1], 1)
  return helpers.assertEqual(Go.captures[2], 0)
end))
push(helpers.runTest("go : suicide refuse", function()
  Go:commencer(9)
  poser({
    {
      4,
      4,
      1
    },
    {
      6,
      4,
      1
    },
    {
      5,
      3,
      1
    },
    {
      5,
      5,
      1
    }
  })
  Go.joueur = 2
  local ok, raison = Go:verifier_coup(5, 4)
  helpers.assertEqual(ok, nil)
  helpers.assertEqual(raison, "suicide")
  helpers.assertEqual(Go:placer(5, 4))
  helpers.assertEqual(Go.plateau[4][5], 0)
  helpers.assertEqual(Go.joueur, 2, "le joueur ne change pas")
  local n_coups = Go:coups()
  return helpers.assertEqual(#n_coups, 0)
end))
push(helpers.runTest("go : suicide autorise parce qu'il capture", function()
  Go:commencer(9)
  poser({
    {
      4,
      5,
      1
    },
    {
      3,
      5,
      2
    },
    {
      4,
      4,
      2
    },
    {
      4,
      6,
      2
    },
    {
      6,
      4,
      1
    },
    {
      6,
      5,
      1
    },
    {
      6,
      6,
      1
    },
    {
      5,
      3,
      1
    },
    {
      5,
      6,
      1
    }
  })
  Go.joueur = 2
  helpers.assertEqual(#select(2, Go:groupe(4, 5)), 1, "la pierre noir est en atari")
  helpers.assertTrue(Go:verifier_coup(5, 5))
  Go:placer(5, 5)
  helpers.assertEqual(Go.plateau[5][4], 0, "la pierre en atari est capturee")
  helpers.assertEqual(Go.captures[2], 1)
  local cases, lib = Go:groupe(5, 5)
  return helpers.assertTrue(#lib > 0, "la pierre blanche a des libertes")
end))
push(helpers.runTest("go : case occupee refusee", function()
  Go:commencer(9)
  Go:placer(5, 5)
  local ok, raison = Go:verifier_coup(5, 5)
  helpers.assertEqual(ok, nil)
  helpers.assertEqual(raison, "occupée")
  local n_coups = Go:coups()
  return helpers.assertEqual(#n_coups, 1)
end))
local poser_ko
poser_ko = function()
  Go:commencer(9)
  poser({
    {
      7,
      4,
      1
    },
    {
      8,
      4,
      2
    },
    {
      6,
      5,
      1
    },
    {
      7,
      5,
      2
    },
    {
      9,
      5,
      2
    },
    {
      7,
      6,
      1
    },
    {
      8,
      6,
      2
    }
  })
  return Go
end
push(helpers.runTest("go : ko — la prise est jouee, la recopie refusee", function()
  poser_ko()
  Go.joueur = 1
  helpers.assertEqual(#select(2, Go:groupe(7, 5)), 1, "la pierre blanche est en atari")
  helpers.assertTrue(Go:verifier_coup(8, 5))
  Go:placer(8, 5)
  helpers.assertEqual(Go.plateau[5][7], 0, "pierre blanche capturee")
  Go.joueur = 2
  local ok, raison = Go:verifier_coup(7, 5)
  helpers.assertEqual(ok, nil, "la recopie immediate est interdite")
  helpers.assertEqual(raison, "ko")
  return helpers.assertEqual(Go:placer(7, 5))
end))
push(helpers.runTest("go : ko — la recopie devient legale apres un autre coup", function()
  poser_ko()
  Go.joueur = 1
  Go:placer(8, 5)
  Go.joueur = 2
  Go:placer(1, 1)
  Go.joueur = 1
  Go:placer(9, 9)
  Go.joueur = 2
  helpers.assertTrue(Go:verifier_coup(7, 5))
  Go:placer(7, 5)
  helpers.assertEqual(Go.plateau[5][8], 0, "le noir est capture a son tour")
  helpers.assertEqual(Go.captures[1], 1, "un point au noir (prise du ko)")
  return helpers.assertEqual(Go.captures[2], 1, "un point au blanc (reprise du ko)")
end))
local poser_deux_ko
poser_deux_ko = function()
  Go:commencer(9)
  poser({
    {
      7,
      4,
      1
    },
    {
      8,
      4,
      2
    },
    {
      6,
      5,
      1
    },
    {
      7,
      5,
      2
    },
    {
      9,
      5,
      2
    },
    {
      7,
      6,
      1
    },
    {
      8,
      6,
      2
    },
    {
      2,
      1,
      2
    },
    {
      3,
      1,
      1
    },
    {
      1,
      2,
      2
    },
    {
      2,
      2,
      1
    },
    {
      4,
      2,
      1
    },
    {
      2,
      3,
      2
    },
    {
      3,
      3,
      1
    }
  })
  return Go
end
push(helpers.runTest("go : superko positionnel (reprise de toute la position)", function()
  poser_deux_ko()
  local apres_a = nil
  Go:placer(8, 5)
  apres_a = Go:cle()
  helpers.assertTrue(Go:verifier_coup(3, 2, "le blanc prend le ko B"))
  Go:placer(3, 2)
  local ok, raison = Go:verifier_coup(2, 2)
  helpers.assertEqual(ok, nil, "le coup recreate une position deja vue")
  helpers.assertEqual(raison, "ko", "superko positionnel, pas seulement le ko simple")
  helpers.assertEqual(Go:cle() ~= apres_a, true, "rien n'a ete joue")
  Go:placer(9, 1)
  helpers.assertTrue(Go:verifier_coup(7, 5, "le blanc reprend le ko A"))
  Go:placer(7, 5)
  helpers.assertEqual(Go.joueur, 1, "trait au noir")
  helpers.assertTrue(Go:verifier_coup(2, 2, "la reprise du ko B redevient legale"))
  Go:placer(2, 2)
  helpers.assertEqual(Go.plateau[2][2], 1, "pierre noire posee")
  return helpers.assertEqual(Go.plateau[2][3], 0, "la pierre blanche du ko B est capturee")
end))
push(helpers.runTest("go : chaque coup memorise la position resultante", function()
  Go:commencer(9)
  poser({
    {
      2,
      2,
      1
    },
    {
      3,
      2,
      1
    },
    {
      2,
      3,
      1
    },
    {
      3,
      3,
      2
    },
    {
      2,
      1,
      2
    },
    {
      1,
      2,
      2
    }
  })
  Go.joueur = 2
  helpers.assertTrue(Go:verifier_coup(1, 1))
  local avant = Go:cle()
  Go:placer(1, 1)
  local apres = Go:cle()
  helpers.assertTrue(Go.vues[avant], "la position precedente reste memorisee")
  helpers.assertTrue(Go.vues[apres], "la position resultante est memorisee")
  local ok, raison = Go:verifier_coup(1, 1)
  helpers.assertEqual(ok, nil)
  return helpers.assertEqual(raison, "occupée")
end))
push(helpers.runTest("go : groupe et libertes", function()
  Go:commencer(9)
  poser({
    {
      4,
      4,
      1
    },
    {
      5,
      4,
      1
    },
    {
      4,
      5,
      1
    }
  })
  local cases, lib = Go:groupe(4, 4)
  helpers.assertEqual(#cases, 3, "trois pierres connectees")
  for _index_0 = 1, #cases do
    local _des_0 = cases[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    helpers.assertEqual(Go.plateau[y][x], 1)
  end
  local libere = { }
  for _index_0 = 1, #lib do
    local _des_0 = lib[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    libere[tostring(x) .. "," .. tostring(y)] = true
    helpers.assertEqual(Go.plateau[y][x], 0, "une liberte est vide")
  end
  local _list_0 = {
    "6,4",
    "3,4",
    "5,3",
    "5,5",
    "4,3",
    "3,5",
    "4,6"
  }
  for _index_0 = 1, #_list_0 do
    local attendu = _list_0[_index_0]
    helpers.assertTrue(libere[attendu], "liberte " .. tostring(attendu))
  end
  helpers.assertEqual(#lib, 7)
  cases, lib = Go:groupe(1, 1)
  helpers.assertEqual(#cases, 0, "case vide : aucun groupe")
  return helpers.assertEqual(#lib, 0)
end))
push(helpers.runTest("go : passer ecrit au journal et change le joueur", function()
  Go:commencer(9)
  Go:passer()
  helpers.assertEqual(Go.joueur, 2)
  helpers.assertEqual(Go:coups()[1], "pass")
  helpers.assertEqual(Go.camps[1], 1)
  helpers.assertEqual(Go:deux_passes(), false)
  Go:passer()
  helpers.assertEqual(Go.joueur, 1)
  helpers.assertEqual(table.concat(Go:coups(), ","), "pass,pass")
  helpers.assertEqual(Go:deux_passes(), true)
  helpers.assertEqual(Go.camps[2], 2, "les camps alternent")
  Go:placer(5, 5)
  return helpers.assertEqual(Go:deux_passes(), false, "un coup remet le compteur a zero")
end))
push(helpers.runTest("go : deux passes sont distinguishables d'un coup", function()
  Go:commencer(9)
  Go:placer(5, 5)
  Go:passer()
  helpers.assertFalse(Go:deux_passes())
  Go:passer()
  helpers.assertEqual(Go:deux_passes(), true)
  local n_coups = Go:coups()
  return helpers.assertEqual(#n_coups, 3)
end))
local PARTIE = {
  "d4",
  "f3",
  "c3"
}
push(helpers.runTest("go : rejouer une liste valide", function()
  Go:commencer(9)
  Go:placer(4, 6)
  Go:placer(6, 7)
  Go:placer(3, 7)
  local aide = Go:exporter()
  local liste
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #PARTIE do
      local nom = PARTIE[_index_0]
      _accum_0[_len_0] = nom
      _len_0 = _len_0 + 1
    end
    liste = _accum_0
  end
  helpers.assertTrue(Go:rejouer(liste))
  helpers.assertEqual(#liste, 3, "rejouer ne consume pas la liste")
  helpers.assertEqual(table.concat(Go:coups(), ","), "d4,f3,c3")
  helpers.assertEqual(Go:exporter(), aide, "rejeu identique a la partie")
  return helpers.assertEqual(Go.joueur, 2, "trait rendu au bon joueur")
end))
push(helpers.runTest("go : rejouer avec passages", function()
  Go:commencer(9)
  Go:placer(4, 6)
  Go:passer()
  Go:passer()
  local aide = Go:exporter()
  helpers.assertTrue(Go:rejouer({
    "d4",
    "pass",
    "pass"
  }))
  helpers.assertEqual(table.concat(Go:coups(), ","), "d4,pass,pass")
  helpers.assertTrue(Go:deux_passes())
  return helpers.assertEqual(Go:exporter(), aide)
end))
push(helpers.runTest("go : rejouer renvoie le numero du coup illegal", function()
  Go:commencer(9)
  local ok, raison = Go:rejouer({
    "d4",
    "e5",
    "e5"
  })
  helpers.assertEqual(ok, nil)
  helpers.assertEqual(raison, "coup illégal n°3 : e5")
  ok, raison = Go:rejouer({
    "d4",
    "z9"
  })
  helpers.assertEqual(ok, nil)
  helpers.assertEqual(raison, "coup illégal n°2 : z9")
  ok, raison = Go:rejouer({
    "i5"
  })
  helpers.assertEqual(ok, nil)
  helpers.assertEqual(raison, "coup illégal n°1 : i5")
  local n_coups = Go:coups()
  return helpers.assertEqual(#n_coups, 0, "rien n'est conserve apres un echec")
end))
push(helpers.runTest("go : rejouer refuse une liste consommee", function()
  Go:commencer(9)
  local liste = {
    "d4",
    "f3"
  }
  helpers.assertTrue(Go:rejouer(liste))
  helpers.assertTrue(Go:rejouer(liste, "la liste n'a pas ete consommee"))
  local n_coups = Go:coups()
  return helpers.assertEqual(#n_coups, 2)
end))
push(helpers.runTest("go : aller-retour export/import", function()
  Go:commencer(13)
  Go:placer(4, 8)
  Go:placer(5, 9)
  Go:passer()
  local aide = Go:exporter()
  local texte = aide
  Go:commencer(9)
  Go:placer(1, 1)
  helpers.assertTrue(Go:importer(texte))
  helpers.assertEqual(Go.taille, 13)
  helpers.assertEqual(Go:exporter(), aide, "import/export idempotents")
  helpers.assertEqual(table.concat(Go:coups(), ","), "d6,e5,pass")
  return helpers.assertEqual(Go.joueur, 2, "trait rendu au bon joueur")
end))
push(helpers.runTest("go : l'import retablit les positions vues (superko)", function()
  Go:commencer(9)
  Go:placer(4, 6)
  Go:placer(6, 7)
  Go:passer()
  Go:placer(3, 7)
  local aide = Go:exporter()
  local n_avant = 0
  for _k, v in pairs(Go.vues) do
    if v then
      n_avant = n_avant + 1
    end
  end
  helpers.assertTrue(n_avant > 3, "des positions ont ete vues pendant la partie")
  Go:commencer(13)
  helpers.assertTrue(Go:importer(aide))
  local n_apres = 0
  for _k, v in pairs(Go.vues) do
    if v then
      n_apres = n_apres + 1
    end
  end
  return helpers.assertEqual(n_apres, n_avant, "l'import rejoue le journal et reconstruit les vues")
end))
push(helpers.runTest("go : import refuse un texte invalide", function()
  Go:commencer(9)
  helpers.assertFalse(Go:importer(nil))
  helpers.assertFalse(Go:importer(""))
  helpers.assertFalse(Go:importer("pas un export"))
  helpers.assertFalse(Go:importer("9\n1\n0 0\n\n000000000\n000000000\n"))
  local faux_texte = "10\n1\n0 0\n\n" .. ("000000000\n") .. ("000000000\n")
  helpers.assertFalse(Go:importer(faux_texte, "taille inconnue"))
  return helpers.assertEqual(Go.taille, 9, "la partie est restee jouable")
end))
push(helpers.runTest("go : sauver/charger", function()
  os.remove(SAV)
  poser_ko()
  Go.joueur = 1
  Go:placer(8, 5)
  Go:passer()
  local aide = Go:exporter()
  Go:sauver()
  Go:commencer(13)
  Go:placer(1, 1)
  Go:charger()
  helpers.assertEqual(Go.taille, 9)
  helpers.assertEqual(Go:exporter(), aide)
  helpers.assertEqual(table.concat(Go:coups(), ","), "h5,pass")
  helpers.assertEqual(Go.captures[1], 1, "les captures sont restituees")
  helpers.assertEqual(Go.joueur, 1, "trait apres la reprise et le passage")
  return os.remove(SAV)
end))
push(helpers.runTest("go : fichier illisible -> partie neuve 9x9", function()
  os.remove(SAV)
  do
    local f = io.open(SAV, "w")
    if f then
      f:write("ligne parasite\n")
      f:close()
    end
  end
  Go:commencer(13)
  Go:placer(1, 1)
  Go:charger()
  helpers.assertEqual(Go.taille, 9, "partie neuve")
  helpers.assertEqual(#Go.plateau, 9)
  local n_coups = Go:coups()
  helpers.assertEqual(#n_coups, 0)
  helpers.assertEqual(Go.joueur, 1)
  helpers.assertTrue(Go:verifier_coup(1, 1))
  return os.remove(SAV)
end))
push(helpers.runTest("go : aller-retour export/import d'une partie neuve (9, 13, 19)", function()
  local _list_0 = {
    9,
    13,
    19
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    Go:commencer(taille)
    local aide = Go:exporter()
    Go:placer(1, 1)
    Go:commencer(9)
    helpers.assertTrue(Go:importer(aide, "partie neuve " .. tostring(taille) .. " : import vrai"))
    helpers.assertEqual(Go.taille, taille, "la taille est conservee")
    helpers.assertEqual(Go:exporter(), aide, "aller-retour fidele")
    local n_coups = Go:coups()
    helpers.assertEqual(#n_coups, 0, "journal vide")
    helpers.assertEqual(Go.joueur, 1, "les noirs commencent")
    helpers.assertEqual(Go.captures[1], 0)
    helpers.assertEqual(Go.captures[2], 0)
  end
end))
push(helpers.runTest("go : annulation du premier coup (import de la partie neuve)", function()
  Go:commencer(13)
  local aide = Go:exporter()
  Go:placer(4, 8)
  local n_coups = Go:coups()
  helpers.assertEqual(#n_coups, 1)
  helpers.assertTrue(Go:importer(aide, "retour a la partie neuve"))
  helpers.assertEqual(Go.taille, 13)
  n_coups = Go:coups()
  helpers.assertEqual(#n_coups, 0, "le coup a ete annule")
  return helpers.assertEqual(Go:exporter(), aide)
end))
push(helpers.runTest("go : sauver/charger une partie neuve en 13x13", function()
  os.remove(SAV)
  Go:commencer(13)
  local aide = Go:exporter()
  Go:sauver()
  Go:commencer(9)
  Go:placer(5, 5)
  Go:charger()
  helpers.assertEqual(Go.taille, 13, "la taille 13 est conservee au rechargement")
  helpers.assertEqual(Go:exporter(), aide)
  local n_coups = Go:coups()
  helpers.assertEqual(#n_coups, 0)
  return os.remove(SAV)
end))
push(helpers.runTest("go : verifier_coup ne touche pas les captures", function()
  Go:commencer(9)
  poser({
    {
      2,
      2,
      1
    },
    {
      2,
      3,
      2
    },
    {
      1,
      2,
      2
    },
    {
      3,
      2,
      2
    }
  })
  Go.joueur = 2
  helpers.assertTrue(Go:verifier_coup(2, 1, "la prise est simulee"))
  helpers.assertEqual(Go.captures[2], 0, "aucune capture comptee tant que le coup n'est pas joue")
  Go:placer(2, 1)
  return helpers.assertEqual(Go.captures[2], 1)
end))
push(helpers.runTest("go : un import invalide ne laisse pas l'etat a moitie modifie", function()
  Go:commencer(9)
  Go:placer(4, 6)
  Go:placer(6, 7)
  local avant = Go:exporter()
  local rangees = ""
  for _ = 1, 9 do
    rangees = rangees .. "000000000\n"
  end
  local mauvais = "9\n1\n0 0\nd4,d4\n" .. rangees
  helpers.assertFalse(Go:importer(mauvais, "le coup repete est refuse"))
  helpers.assertEqual(Go:exporter(), avant, "la partie en cours est intacte")
  local n_coups = Go:coups()
  return helpers.assertEqual(#n_coups, 2, "le rejeu n'a pas ete conserve")
end))
push(helpers.runTest("go : un journal de nom invalide laisse la partie intacte", function()
  Go:commencer(9)
  Go:placer(4, 6)
  local avant = Go:exporter()
  helpers.assertFalse(Go:importer((gsub(avant, "d4", "z9")), "nom hors plateau"))
  helpers.assertEqual(Go:exporter(), avant)
  helpers.assertFalse(Go:importer((gsub(avant, "d4", "i4")), "la lettre i n'existe pas"))
  return helpers.assertEqual(Go:exporter(), avant)
end))
push(helpers.runTest("go : un joueur illicile est refuse", function()
  Go:commencer(9)
  local aide = Go:exporter()
  local _list_0 = {
    "0",
    "3",
    "x",
    ""
  }
  for _index_0 = 1, #_list_0 do
    local faux_joueur = _list_0[_index_0]
    faux = gsub(aide, "^(%d\n)%d", "%1" .. faux_joueur)
    helpers.assertFalse(Go:importer(faux, "joueur " .. tostring(faux_joueur) .. " refuse"))
  end
  return helpers.assertEqual(Go:exporter(), aide, "la partie est intacte")
end))
local verifier_ref
verifier_ref = function(x, y)
  if not (Go:dans_plateau(x, y)) then
    return nil, "hors plateau"
  end
  if Go.plateau[y][x] ~= 0 then
    return nil, "occupée"
  end
  local sauvegarde = Go.plateau
  Go.plateau = Go:copier()
  Go.plateau[y][x] = Go.joueur
  Go:retirer(x, y)
  local _, lib = Go:groupe(x, y)
  if #lib == 0 then
    Go.plateau = sauvegarde
    return nil, "suicide"
  end
  local deja = Go.vues[Go:cle()]
  Go.plateau = sauvegarde
  if deja then
    return nil, "ko"
  end
  return true
end
push(helpers.runTest("go : verifier_coup en place — une prise (meme multiple) est totalement annulee", function()
  local _list_0 = {
    1,
    2
  }
  for _index_0 = 1, #_list_0 do
    local scenario = _list_0[_index_0]
    Go:commencer(9)
    local cible = nil
    if scenario == 1 then
      poser({
        {
          2,
          2,
          1
        },
        {
          2,
          3,
          2
        },
        {
          1,
          2,
          2
        },
        {
          3,
          2,
          2
        }
      })
      cible = {
        2,
        1
      }
    else
      poser({
        {
          4,
          5,
          1
        },
        {
          6,
          5,
          1
        },
        {
          5,
          4,
          1
        },
        {
          5,
          6,
          1
        },
        {
          3,
          5,
          2
        },
        {
          4,
          4,
          2
        },
        {
          4,
          6,
          2
        },
        {
          6,
          4,
          2
        },
        {
          6,
          6,
          2
        },
        {
          7,
          5,
          2
        },
        {
          5,
          3,
          2
        },
        {
          5,
          7,
          2
        }
      })
      cible = {
        5,
        5
      }
    end
    Go.joueur = 2
    local avant = Go:exporter()
    local cle = Go:cle()
    local n_vues = 0
    for _k, v in pairs(Go.vues) do
      if v then
        n_vues = n_vues + 1
      end
    end
    local ok, raison = Go:verifier_coup(cible[1], cible[2])
    helpers.assertTrue(ok, "scenario " .. tostring(scenario) .. " : la prise est legale")
    helpers.assertEqual(raison, nil)
    helpers.assertEqual(Go:exporter(), avant, "scenario " .. tostring(scenario) .. " : plateau, captures et journal rendus")
    helpers.assertEqual(Go:cle(), cle, "scenario " .. tostring(scenario) .. " : cle rendue")
    local n_apres = 0
    for _k, v in pairs(Go.vues) do
      if v then
        n_apres = n_apres + 1
      end
    end
    helpers.assertEqual(n_apres, n_vues, "scenario " .. tostring(scenario) .. " : aucune position ajoutee")
    helpers.assertTrue((Go:verifier_coup(cible[1], cible[2])), "scenario " .. tostring(scenario) .. " : verification reiterable")
    helpers.assertEqual(Go:exporter(), avant, "scenario " .. tostring(scenario) .. " : rien n'a bouge au second appel")
  end
end))
push(helpers.runTest("go : verifier_coup en place — un suicide est totalement annule", function()
  Go:commencer(9)
  poser({
    {
      4,
      4,
      1
    },
    {
      6,
      4,
      1
    },
    {
      5,
      3,
      1
    },
    {
      5,
      5,
      1
    }
  })
  Go.joueur = 2
  local avant = Go:exporter()
  local cle = Go:cle()
  local ok, raison = Go:verifier_coup(5, 4)
  helpers.assertEqual(ok, nil)
  helpers.assertEqual(raison, "suicide")
  helpers.assertEqual(Go:exporter(), avant, "plateau, captures et journal rendus")
  helpers.assertEqual(Go:cle(), cle, "cle rendue")
  return helpers.assertEqual(Go.plateau[4][5], 0, "la pierre simulee a ete enlevee")
end))
push(helpers.runTest("go : verifier_coup en place — un ko refuse est totalement annule", function()
  poser_ko()
  Go.joueur = 1
  Go:placer(8, 5)
  Go.joueur = 2
  local avant = Go:exporter()
  local cle = Go:cle()
  local ok, raison = Go:verifier_coup(7, 5)
  helpers.assertEqual(ok, nil)
  helpers.assertEqual(raison, "ko")
  helpers.assertEqual(Go:exporter(), avant, "plateau, captures et journal rendus")
  helpers.assertEqual(Go:cle(), cle, "cle rendue")
  helpers.assertEqual((Go:verifier_coup(7, 5)), nil, "le ko reste refuse au second appel")
  return helpers.assertEqual(Go:exporter(), avant, "rien n'a bouge au second appel")
end))
push(helpers.runTest("go : verifier_coup en place — 200 coups d'une partie aleatoire 9x9 identiques a la reference par copie", function()
  math.randomseed(20261124)
  Go:commencer(9)
  local joues = 0
  for tour = 1, 200 do
    local x = math.random(1, 9)
    local y = math.random(1, 9)
    local avant = Go:exporter()
    local ok, raison = Go:verifier_coup(x, y)
    helpers.assertEqual(Go:exporter(), avant, "tour " .. tostring(tour) .. " : l'etat a change")
    local ok_ref, raison_ref = verifier_ref(x, y)
    helpers.assertEqual(Go:exporter(), avant, "tour " .. tostring(tour) .. " : la reference a change l'etat")
    helpers.assertEqual(ok, ok_ref, "tour " .. tostring(tour) .. " (" .. tostring(x) .. "," .. tostring(y) .. ") : resultat")
    helpers.assertEqual(raison, raison_ref, "tour " .. tostring(tour) .. " (" .. tostring(x) .. "," .. tostring(y) .. ") : raison")
    if ok then
      Go:placer(x, y)
      joues = joues + 1
    else
      if math.random(1, 6) == 1 then
        Go:passer()
      end
    end
  end
  return helpers.assertTrue(joues > 50, "une vraie partie s'est jouee (" .. tostring(joues) .. " coups)")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

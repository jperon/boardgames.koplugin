local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
package.loaded["dump"] = { }
local Pgn = require("bg_pgn")
local Historique
Historique = require("bg_nulles_historique").Historique
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local aller_retour = {
  "g1f3",
  "g8f6",
  "f3g1",
  "f6g8"
}
local repeter
repeter = function(motif, n)
  local coups = { }
  for _ = 1, n do
    for _index_0 = 1, #motif do
      local c = motif[_index_0]
      coups[#coups + 1] = c
    end
  end
  return coups
end
local prefixe
prefixe = function(coups, n)
  local _accum_0 = { }
  local _len_0 = 1
  for i = 1, n do
    _accum_0[_len_0] = coups[i]
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
push(helpers.runTest("triple répétition : 8 demi-coups d'aller-retour de cavaliers", function()
  local coups = repeter(aller_retour, 2)
  local h = Historique.nouveau()
  helpers.assertEqual(Historique.verdict(h, prefixe(coups, 6)), nil, "2 occurrences : pas de nulle")
  return helpers.assertEqual(Historique.verdict(h, coups), "triple", "3e occurrence au 8e demi-coup")
end))
push(helpers.runTest("droits de roque différents : même placement, pas une répétition", function()
  local motif = {
    "g1f3",
    "g8f6",
    "h1g1",
    "h8g8",
    "g1h1",
    "g8h8",
    "f3g1",
    "f6g8"
  }
  local coups = repeter(motif, 3)
  local h = Historique.nouveau()
  helpers.assertEqual(Historique.verdict(h, prefixe(coups, 16)), nil, "2 occurrences seulement")
  return helpers.assertEqual(Historique.verdict(h, coups), "triple", "3e occurrence de la position sans droits (24e demi-coup)")
end))
push(helpers.runTest("incrémental : même résultat qu'un calcul neuf, annulation", function()
  local coups = repeter(aller_retour, 2)
  local h = Historique.nouveau()
  helpers.assertEqual(Historique.verdict(h, prefixe(coups, 4)), nil, "préfixe")
  helpers.assertEqual(Historique.verdict(h, coups), "triple", "prolongé")
  local neuf = Historique.nouveau()
  helpers.assertEqual(Historique.verdict(neuf, coups), "triple", "calcul neuf identique")
  helpers.assertEqual(Historique.verdict(h, prefixe(coups, 6)), nil, "journal raccourci (annulation) : plus de nulle")
  helpers.assertEqual(Historique.verdict(h, coups), "triple", "rejoué à nouveau")
  local autre = {
    "e2e4",
    "e7e5"
  }
  return helpers.assertEqual(Historique.verdict(h, autre), nil, "autre partie : repart de zéro")
end))
push(helpers.runTest("coup illégal dans le journal : nil sans lever d'erreur", function()
  local h = Historique.nouveau()
  helpers.assertEqual(Historique.verdict(h, {
    "e2e5"
  }), nil, "coup illégal")
  return helpers.assertEqual(Historique.verdict(h, {
    "zz"
  }), nil, "coup invalide")
end))
push(helpers.runTest("matériel insuffisant : pièces du plateau (roi + cavalier contre roi)", function()
  local m = Pgn.nouveau_moteur()
  m:commencer()
  m:creer_plateau({
    "□□□□♚□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□♔□♘□"
  })
  helpers.assertTrue(Historique.materiel_insuffisant(m), "K+N contre K")
  m:creer_plateau({
    "□□□□♚□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□♔♖□□"
  })
  helpers.assertFalse(Historique.materiel_insuffisant(m), "K+T contre K")
  m:creer_plateau({
    "□□□□♚♝□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□♗□♔□□□"
  })
  helpers.assertTrue(Historique.materiel_insuffisant(m), "fous de même couleur de case")
  m:creer_plateau({
    "□□□□♚♝□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□♗□□♔□□□"
  })
  return helpers.assertFalse(Historique.materiel_insuffisant(m), "fous de couleurs de case opposées (b1 clair)")
end))
push(helpers.runTest("verdict « materiel » : le plateau du moteur de travail est examiné", function()
  local h = Historique.nouveau()
  helpers.assertEqual(Historique.verdict(h, { }), nil, "position de départ : pas de nulle")
  h.moteur:creer_plateau({
    "□□□□♚□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□♔□♘□"
  })
  return helpers.assertEqual(Historique.verdict(h, { }), "materiel", "K+N contre K")
end))
local generer
generer = function(graine, plies)
  local etat = graine
  local alea
  alea = function(n)
    etat = (etat * 1103515245 + 12345) % 2147483648
    return (etat % n) + 1
  end
  local m = Pgn.nouveau_moteur()
  m:commencer()
  local vus = { }
  local coups = { }
  local cle
  cle = function()
    return m:afficher() .. "|" .. m.joueur
  end
  vus[cle()] = 1
  for _ = 1, plies do
    local candidats = { }
    local _list_0 = Pgn.coups_legaux(m)
    for _index_0 = 1, #_list_0 do
      local uci = _list_0[_index_0]
      local depart = {
        uci:byte(1) - 96,
        9 - tonumber(uci:sub(2, 2))
      }
      local arrivee = {
        uci:byte(3) - 96,
        9 - tonumber(uci:sub(4, 4))
      }
      local piece = m.plateau[depart[2]][depart[1]]
      if piece and piece._let ~= "P" and not m.plateau[arrivee[2]][arrivee[1]] and #uci == 4 then
        candidats[#candidats + 1] = uci
      end
    end
    if #candidats == 0 then
      return nil
    end
    local uci = candidats[alea(#candidats)]
    local ok = Pgn.appliquer(m, uci)
    if not (ok) then
      return nil
    end
    local k = cle()
    vus[k] = (vus[k] or 0) + 1
    if vus[k] >= 3 then
      return nil
    end
    coups[#coups + 1] = uci
  end
  return coups
end
push(helpers.runTest("cinquante coups : 99 demi-coups non, 100 oui (partie générée)", function()
  local coups = nil
  for graine = 1, 40 do
    coups = generer(graine, 100)
    if coups then
      break
    end
  end
  helpers.assertTrue(coups ~= nil, "une partie de 100 demi-coups sans prise, pion ni triple a été générée")
  helpers.assertEqual(#coups, 100, "100 demi-coups")
  local h = Historique.nouveau()
  helpers.assertEqual(Historique.verdict(h, prefixe(coups, 99)), nil, "99 demi-coups")
  return helpers.assertEqual(Historique.verdict(h, coups), "cinquante", "100 demi-coups")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

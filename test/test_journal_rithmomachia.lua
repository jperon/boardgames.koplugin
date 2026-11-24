local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local char, byte
do
  local _obj_0 = string
  char, byte = _obj_0.char, _obj_0.byte
end
local floor, random
do
  local _obj_0 = math
  floor, random = _obj_0.floor, _obj_0.random
end
package.loaded["ui/widget/overlapgroup"] = faux.widget()
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/geometry"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/gesturerange"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/widget/textboxwidget"].setText = function() end
local U = 20
local rayon_capture = floor(U / 4)
local collages = { }
local rectangles = { }
local cercles = { }
local BBfaux = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  COLOR_GRAY_A = 0xAAAAAA,
  COLOR_GRAY_E = 0xEEEEEE,
  COLOR_GRAY_8 = 0x888888,
  new = function(largeur, hauteur)
    return {
      fill = (function() end),
      getWidth = function()
        return (largeur or 0)
      end,
      getHeight = function()
        return (hauteur or 0)
      end,
      paintCircle = function(bb, x, y, r, c, p)
        cercles[#cercles + 1] = {
          x = x,
          y = y,
          r = r,
          c = c
        }
      end,
      paintRect = function(bb, x, y, w, h, c)
        rectangles[#rectangles + 1] = {
          x = x,
          y = y,
          w = w,
          h = h,
          c = c
        }
      end,
      setRotation = (function() end),
      free = (function() end),
      rotatedCopy = function(self, deg)
        return {
          getWidth = (function(self)
            return self._l
          end),
          getHeight = (function(self)
            return self._h
          end),
          _l = self:getWidth(),
          _h = self:getHeight(),
          free = (function() end),
          blitFrom = (function() end)
        }
      end,
      blitFrom = function(dest, src, x, y)
        local r = floor(0.4 * U)
        collages[#collages + 1] = {
          x = x,
          y = y,
          demi = (floor(2 * r) + 4) / 2
        }
      end
    }
  end
}
package.loaded["ffi/blitbuffer"] = BBfaux
local Rithmo = require("board_games_rithmomachia")
local def = Rithmo.def
local S = Rithmo.S
local UI = Rithmo.UI
local Plateau = Rithmo.Plateau
local Moteur = require("ai_rithmomachia")
local Notation = require("bg_notation")
local B, N = Moteur.BLANC, Moteur.NOIR
local COLS, ROWS = 8, 16
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local Reglages = require("bg_ouverture").Reglages
local store = { }
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = function(chemin)
  local _update_0 = chemin
  store[_update_0] = store[_update_0] or { }
  local d = store[chemin]
  return {
    readSetting = function(_, cle)
      return d[cle]
    end,
    saveSetting = function(_, cle, v)
      d[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
os.execute("mkdir -p tests/tmp")
local SAV = "./tests/tmp/rithmomachia_partie.sav"
local partie_neuve
partie_neuve = function()
  S.victoires_attente = nil
  S.victoires = {
    bonis = {
      seuil = 1000000
    }
  }
  S.nul_apres = 10000
  S.jeu = Moteur.nouveau({
    victoires = S.victoires,
    nul_apres = S.nul_apres
  })
  S.journal = { }
  S.coups_joues = 0
  S.sauvegarde_finie = false
  S.cfg_actuel = nil
  S.sprite_u = nil
  S.sprites = { }
  S.selection, S.dests, S.reserve_selection, S.message = nil, nil, nil, ""
  return true
end
local journal_coups
journal_coups = function()
  return def.coups()
end
local coups_joues
coups_joues = function()
  return def.coups_joues()
end
local rejouer
rejouer = function(l)
  return def.rejouer(l)
end
local dernier
dernier = function()
  return def.noter_dernier()
end
local coup_au_hasard
coup_au_hasard = function()
  local l = S.jeu:coups_complets()
  if #l == 0 then
    return nil
  end
  return l[floor(random() * #l) + 1]
end
local premier_coup
premier_coup = function(genre)
  local _list_0 = S.jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if not genre or c.type == genre then
      return c
    end
  end
  return nil
end
local premier_coup_prise
premier_coup_prise = function()
  local _list_0 = S.jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if #c.victimes > 0 then
      return c
    end
  end
  return nil
end
local dessiner
dessiner = function(orien, aide)
  collages = { }
  rectangles = { }
  cercles = { }
  def.dessiner(BBfaux.new(COLS * U, ROWS * U), U, {
    nuit = false,
    orientation = orien,
    u = U,
    aide = aide and true or false
  })
  return true
end
push(helpers.runTest("codage : mouvement simple = depart + arrivee", function()
  partie_neuve()
  local c = premier_coup("mouvement")
  helpers.assertTrue(c, "un mouvement legal existe au depart")
  local attendu = tostring(UI.case_nom(c.depart[1], c.depart[2])) .. tostring(UI.case_nom(c.arrivee[1], c.arrivee[2]))
  helpers.assertEqual(UI.codage_coup(c), attendu)
  local nom = UI.case_nom(c.depart[1], c.depart[2])
  local lettre, rang = nom:match("^(%a)(%d+)$")
  helpers.assertEqual(lettre, char(96 + COLS + 1 - c.depart[1]), "colonne inversee")
  return helpers.assertEqual(tonumber(rang), c.depart[2], "rangee = y moteur")
end))
push(helpers.runTest("notation : a1 = moteur (COLS,1), h1 = (1,1), a16 = (COLS,16)", function()
  helpers.assertEqual(UI.case_nom(COLS, 1), "a1", "coin bas-gauche des Blancs")
  helpers.assertEqual(UI.case_nom(1, 1), "h1", "colonne inversee")
  helpers.assertEqual(UI.case_nom(COLS, ROWS), "a16", "rangée 16, colonne a")
  helpers.assertEqual(UI.case_nom(1, ROWS), "h16", "rangée 16, colonne h")
  helpers.assertEqual(UI.case_nom(COLS, 8), "a8", "derniere rangee du camp blanc")
  helpers.assertEqual(UI.case_nom(1, 9), "h9", "premiere rangee du camp noir")
  for y = 1, ROWS do
    helpers.assertEqual(UI.case_nom(COLS, y), "a" .. tostring(y), "colonne a, rangee " .. tostring(y))
  end
  local cx, cy = Notation.case("a1", COLS, ROWS, true)
  helpers.assertEqual(tostring(cx) .. "," .. tostring(cy), "1,1", "a1 = colonne 1, rangee 1")
  helpers.assertEqual(UI.case_nom(cx, cy), "h1", "moteur (1,1) se nomme h1")
  for y = 1, ROWS do
    for x = 1, COLS do
      local nom = UI.case_nom(x, y)
      local lx, ly = Notation.case(nom, COLS, ROWS, true)
      helpers.assertEqual(tostring(lx) .. "," .. tostring(ly), tostring(COLS + 1 - x) .. "," .. tostring(y), "aller-retour " .. tostring(nom))
    end
  end
end))
push(helpers.runTest("codage : prise = arrivee + x + victimes, etages distincts", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:placer("rond", N, 5, 4, 4)
  S.jeu:placer_pyramide(B, 4, 6, {
    {
      forme = "rond",
      valeur = 5
    },
    {
      forme = "triangle",
      valeur = 5
    }
  })
  S.jeu:placer("rond", N, 2, 5, 7)
  S.jeu.trait = N
  local vus = { }
  local _list_0 = S.jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if #c.victimes > 0 and c.arrivee[1] == 5 and c.arrivee[2] == 5 then
      vus[UI.codage_coup(c)] = true
    end
  end
  local noms
  do
    local _accum_0 = { }
    local _len_0 = 1
    for k in pairs(vus) do
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
    noms = _accum_0
  end
  table.sort(noms)
  local prefixe = tostring(UI.case_nom(4, 4)) .. tostring(UI.case_nom(5, 5)) .. "x"
  local with_etage = 0
  for _index_0 = 1, #noms do
    local k = noms[_index_0]
    helpers.assertTrue(k:match("^" .. prefixe .. "%a%d"), "codage " .. tostring(k) .. " : prefixe puis victime en case")
    if k:find(":", 1, true) then
      with_etage = with_etage + 1
    end
  end
  helpers.assertEqual(#noms, 3, "bloc + deux etages : trois coups distincts")
  return helpers.assertEqual(with_etage, 2, "les deux lectures par etage portent :1 et :2")
end))
push(helpers.runTest("codage : reintroduction = +case=cle de reserve", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:donner_reserve(N, "rond", 5)
  S.jeu:donner_reserve(N, "carre", 5)
  S.jeu.trait = N
  local vus = { }
  local _list_0 = S.jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "retour" then
      vus[UI.codage_coup(c)] = true
    end
  end
  local noms
  do
    local _accum_0 = { }
    local _len_0 = 1
    for k in pairs(vus) do
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
    noms = _accum_0
  end
  table.sort(noms)
  local cles = { }
  for _index_0 = 1, #noms do
    local k = noms[_index_0]
    local _, num, cle = k:match("^(%+)%a(%d+)=(.+)$")
    helpers.assertTrue(num ~= "", "case de la piece reintroduite")
    cles[cle] = true
  end
  local liste_cles
  do
    local _accum_0 = { }
    local _len_0 = 1
    for c in pairs(cles) do
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    liste_cles = _accum_0
  end
  helpers.assertEqual(#liste_cles, 2, "deux cles de reserve distinctes")
  for _index_0 = 1, #liste_cles do
    local cle = liste_cles[_index_0]
    helpers.assertTrue(cle == "2R5" or cle == "2C5", "cle de reserve " .. tostring(cle))
  end
  helpers.assertEqual(#noms, 128, "deux pieces x 64 cases libres de la moitie noir")
  S.jeu = Moteur.vide()
  S.jeu:donner_reserve(N, "rond", 5)
  S.jeu.trait = N
  vus = { }
  local _list_1 = S.jeu:coups_complets()
  for _index_0 = 1, #_list_1 do
    local c = _list_1[_index_0]
    if c.type == "retour" then
      vus[UI.codage_coup(c)] = true
    end
  end
  return helpers.assertTrue(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    for k in pairs(vus) do
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)()) > 1, "les cases de retour font partie du codage")
end))
push(helpers.runTest("journal : deux coups -> deux entrees de cinq caracteres", function()
  partie_neuve()
  for i = 1, 2 do
    UI.jouer_coup(premier_coup("mouvement"))
  end
  helpers.assertEqual(#journal_coups(), 2, "deux coups journalises")
  helpers.assertEqual(coups_joues(), 2, "le compteur de coups avance aussi")
  local _list_0 = journal_coups()
  for _index_0 = 1, #_list_0 do
    local k = _list_0[_index_0]
    helpers.assertTrue(k:match("^%a%d+%a%d+$"), "codage de mouvement : deux cases, rien de plus (" .. tostring(k) .. ")")
  end
end))
push(helpers.runTest("journal : noter_dernier nomme le camp et le coup", function()
  partie_neuve()
  local c1 = premier_coup("mouvement")
  UI.jouer_coup(c1)
  helpers.assertEqual(dernier(), "Dernier coup : noirs " .. tostring(UI.codage_coup(c1)))
  local c2 = premier_coup("mouvement")
  UI.jouer_coup(c2)
  helpers.assertEqual(dernier(), "Dernier coup : blancs " .. tostring(UI.codage_coup(c2)))
  local c3 = premier_coup("mouvement")
  UI.jouer_coup(c3)
  return helpers.assertEqual(dernier(), "Dernier coup : noirs " .. tostring(UI.codage_coup(c3)))
end))
push(helpers.runTest("journal : vide -> noter_dernier renvoie nil", function()
  partie_neuve()
  helpers.assertEqual(#journal_coups(), 0, "aucun coup")
  return helpers.assertEqual(dernier(), nil, "pas de ligne de dernier coup")
end))
push(helpers.runTest("journal : coup machine et reintroduction journalises", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:placer("rond", N, 5, 3, 3)
  S.jeu:donner_reserve(B, "carre", 5)
  S.jeu.trait = N
  local m = premier_coup("mouvement")
  def.appliquer_coup_machine(m, nil)
  helpers.assertEqual(#journal_coups(), 1, "le coup machine est journalise")
  helpers.assertEqual(dernier(), "Dernier coup : noirs " .. tostring(UI.codage_coup(m)))
  helpers.assertEqual(S.jeu.trait, B, "c'est aux Blancs")
  local entry = S.jeu.reserve[B][1]
  S.reserve_selection = entry
  local r = nil
  local _list_0 = S.jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "retour" and c.choix.entry == entry then
      r = c
      break
    end
  end
  helpers.assertTrue(UI.tenter_retour(r.arrivee[1], r.arrivee[2], "reintroduction acceptee"))
  helpers.assertEqual(#journal_coups(), 2, "la reintroduction est un coup a part entiere")
  return helpers.assertTrue(journal_coups()[2]:match("^%+"), "codage de reintroduction")
end))
push(helpers.runTest("codage injectif : 200 positions, aucun codage repete", function()
  partie_neuve()
  random(20261013)
  local positions = 0
  while positions < 200 do
    local l = S.jeu:coups_complets()
    local vus = { }
    for _index_0 = 1, #l do
      local c = l[_index_0]
      local k = UI.codage_coup(c)
      if vus[k] then
        error("codage non injectif (" .. tostring(k) .. ") sur un coup " .. tostring(c.type))
      end
      vus[k] = true
    end
    positions = positions + 1
    if #l == 0 or S.jeu:vainqueur() ~= nil then
      break
    end
    def.appliquer_coup_machine(l[floor(random() * #l) + 1], nil)
  end
  return helpers.assertTrue(positions >= 200, "200 positions parcourues (" .. tostring(positions) .. ")")
end))
local jouer_partie
jouer_partie = function(n)
  for i = 1, n do
    if S.jeu:vainqueur() ~= nil then
      break
    end
    local c = coup_au_hasard()
    if not (c) then
      break
    end
    def.appliquer_coup_machine(c, nil)
  end
  return S.jeu:exporter()
end
push(helpers.runTest("rejouer : 80 coups machine contre machine = meme position", function()
  partie_neuve()
  random(424242)
  jouer_partie(80)
  local journal = journal_coups()
  helpers.assertTrue(#journal >= 20, "partie suffisante (" .. tostring(#journal) .. " coups)")
  local attendu = S.jeu:exporter()
  helpers.assertTrue(rejouer(journal, "rejouer accepte la partie"))
  helpers.assertEqual(S.jeu:exporter(), attendu, "position identique")
  helpers.assertEqual(#journal_coups(), #journal, "journal identique")
  for i, k in ipairs(journal) do
    helpers.assertEqual(journal_coups()[i], k, "coup " .. tostring(i) .. " dans le meme ordre")
  end
end))
push(helpers.runTest("rejouer : partie avec prise ET reintroduction = meme position", function()
  partie_neuve()
  random(987654)
  local nb_coups = 0
  for tour = 1, 400 do
    local l = S.jeu:coups_complets()
    if #l == 0 then
      break
    end
    local r = nil
    for _index_0 = 1, #l do
      local c = l[_index_0]
      if c.type == "retour" then
        r = c
        break
      end
    end
    local a_une_prise = false
    local _list_0 = journal_coups()
    for _index_0 = 1, #_list_0 do
      local k = _list_0[_index_0]
      if k:find("x", 1, true) then
        a_une_prise = true
      end
    end
    if r and a_une_prise then
      S.reserve_selection = r.choix.entry
      helpers.assertTrue(UI.tenter_retour(r.arrivee[1], r.arrivee[2], "reintroduction acceptee"))
      nb_coups = nb_coups + 1
      break
    end
    local prises
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #l do
        local c = l[_index_0]
        if #c.victimes > 0 then
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
      end
      prises = _accum_0
    end
    if #prises > 0 then
      def.appliquer_coup_machine(prises[floor(random() * #prises) + 1], nil)
    else
      def.appliquer_coup_machine(l[floor(random() * #l) + 1], nil)
    end
    nb_coups = nb_coups + 1
  end
  local journal = journal_coups()
  helpers.assertTrue(#journal >= 3, "partie suffisante (" .. tostring(nb_coups) .. " coups)")
  local a_une_prise = false
  local a_un_retour = false
  for _index_0 = 1, #journal do
    local k = journal[_index_0]
    if k:find("x", 1, true) then
      a_une_prise = true
    end
    if k:match("^%+") then
      a_un_retour = true
    end
  end
  helpers.assertTrue(a_une_prise, "la partie contient une prise")
  helpers.assertTrue(a_un_retour, "la partie contient une reintroduction")
  local attendu = S.jeu:exporter()
  helpers.assertTrue(rejouer(journal, "rejouer accepte prise + retour"))
  helpers.assertEqual(S.jeu:exporter(), attendu, "position identique")
  helpers.assertEqual(#journal_coups(), #journal, "journal conserve")
  for i, k in ipairs(journal) do
    helpers.assertEqual(journal_coups()[i], k, "coup " .. tostring(i) .. " dans le meme ordre")
  end
end))
push(helpers.runTest("rejouer : codage inconnu -> faux", function()
  partie_neuve()
  helpers.assertFalse(rejouer({
    "a1a2"
  }, "coup inexistant refuse"))
  helpers.assertFalse(rejouer({
    "+a1=R5"
  }, "reintroduction inexistante refusee"))
  return helpers.assertFalse(rejouer({
    "a1a2",
    "a1a2"
  }, "premier coup illegal -> faux"))
end))
push(helpers.runTest("rejouer : sans verification, coup libre hors coups_complets!", function()
  partie_neuve()
  local p = {
    rafraichir_barre = function() end
  }
  local bascule = nil
  local _list_0 = def.boutons_extra(p)
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    if b.nom == "Sans vérification" then
      bascule = b
    end
  end
  helpers.assertTrue(bascule and bascule.actif, "bouton de bascule present")
  bascule.rappel()
  helpers.assertTrue(S.jeu.sans_verification, "mode coups libres actif")
  local coups = S.jeu:coups_complets()
  helpers.assertTrue(#coups > 0, "des coups existent au depart")
  local depart = nil
  local destinations = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.type == "mouvement" then
      depart = depart or c.depart
      destinations[tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2])] = true
    end
  end
  helpers.assertTrue(depart, "une piece noire peut bouger")
  local libre = nil
  for y = 9, 12 do
    for x = 1, COLS do
      if not (S.jeu:piece(x, y) or destinations[tostring(x) .. "," .. tostring(y)]) then
        libre = {
          type = "mouvement",
          depart = depart,
          arrivee = {
            x,
            y
          },
          victimes = { },
          victimes_avant = { },
          relais = nil,
          choix = { }
        }
        break
      end
    end
    if libre then
      break
    end
  end
  helpers.assertTrue(libre, "une case libre hors coups_complets! existe")
  helpers.assertTrue(S.jeu:coup_legal(libre), "coup libre accepte par le moteur")
  local presents = { }
  local _list_1
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #coups do
      local c = coups[_index_0]
      _accum_0[_len_0] = UI.codage_coup(c)
      _len_0 = _len_0 + 1
    end
    _list_1 = _accum_0
  end
  for _index_0 = 1, #_list_1 do
    local k = _list_1[_index_0]
    presents[k] = true
  end
  helpers.assertFalse(presents[UI.codage_coup(libre)], "codage absent de coups_complets!")
  UI.jouer_coup(libre)
  local journal = journal_coups()
  local attendu = S.jeu:exporter()
  helpers.assertTrue(rejouer(journal, "rejouer accepte le coup libre"))
  helpers.assertEqual(S.jeu:exporter(), attendu, "position finale identique")
  return bascule.rappel()
end))
push(helpers.runTest("rejouer : 65 coups avec prises = meme position", function()
  def.nouvelle_partie_humaine()
  partie_neuve()
  random(20261124)
  local prises = 0
  for tour = 1, 200 do
    if #journal_coups() >= 65 and prises >= 5 then
      break
    end
    local l = S.jeu:coups_complets()
    if #l == 0 or S.jeu:vainqueur() ~= nil then
      break
    end
    local avec_prise
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #l do
        local c = l[_index_0]
        if #c.victimes > 0 or #c.victimes_avant > 0 then
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
      end
      avec_prise = _accum_0
    end
    local c
    if #avec_prise > 0 then
      c = avec_prise[floor(random() * #avec_prise) + 1]
    else
      c = l[floor(random() * #l) + 1]
    end
    if #c.victimes > 0 or #c.victimes_avant > 0 then
      prises = prises + 1
    end
    def.appliquer_coup_machine(c, nil)
  end
  local journal = journal_coups()
  helpers.assertTrue(#journal >= 60, "partie d'au moins 60 coups (" .. tostring(#journal) .. ")")
  helpers.assertTrue(prises >= 5, "partie avec des prises (" .. tostring(prises) .. ")")
  local attendu = S.jeu:exporter()
  helpers.assertTrue(rejouer(journal, "rejouer accepte la partie"))
  return helpers.assertEqual(S.jeu:exporter(), attendu, "position identique")
end))
push(helpers.runTest("sauvegarde : rechargement conserve le journal", function()
  os.remove(SAV)
  partie_neuve()
  for i = 1, 6 do
    def.appliquer_coup_machine(coup_au_hasard(), nil)
  end
  local journal = journal_coups()
  local etat = S.jeu:exporter()
  S.cfg_actuel = {
    machine = false,
    joueur = 1,
    niveau = 5
  }
  helpers.assertTrue(def.sauver_sauvegarde(), "sauvegarde ecrite")
  partie_neuve()
  helpers.assertEqual(#journal_coups(), 0, "journal vide apres nouvelle partie")
  helpers.assertTrue(def.charger_sauvegarde(), "sauvegarde relue")
  helpers.assertEqual(#journal_coups(), #journal, "journal restaure")
  for i, k in ipairs(journal) do
    helpers.assertEqual(journal_coups()[i], k, "coup " .. tostring(i) .. " restaure dans l'ordre")
  end
  return helpers.assertEqual(S.jeu:exporter(), etat, "position restauree")
end))
push(helpers.runTest("annulation : l'instantane anterieur raccourcit exactement le journal", function()
  partie_neuve()
  def.appliquer_coup_machine(coup_au_hasard(), nil)
  local avant = def.exporter()
  local journal_avant
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = journal_coups()
    for _index_0 = 1, #_list_0 do
      local k = _list_0[_index_0]
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
    journal_avant = _accum_0
  end
  for i = 1, 3 do
    def.appliquer_coup_machine(coup_au_hasard(), nil)
  end
  helpers.assertEqual(#journal_coups(), #journal_avant + 3, "trois coups de plus")
  helpers.assertTrue(def.importer(avant), "restauration de l'instantane")
  helpers.assertEqual(#journal_coups(), #journal_avant, "journal exactement revenu a l'etat d'avant")
  for i, k in ipairs(journal_avant) do
    helpers.assertEqual(journal_coups()[i], k, "coup " .. tostring(i) .. " intact")
  end
end))
push(helpers.runTest("annulation : apres un coup machine (deux instantanes)", function()
  partie_neuve()
  def.appliquer_coup_machine(coup_au_hasard(), nil)
  local avant = def.exporter()
  local journal_avant
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = journal_coups()
    for _index_0 = 1, #_list_0 do
      local k = _list_0[_index_0]
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
    journal_avant = _accum_0
  end
  local avant2 = def.exporter()
  def.appliquer_coup_machine(coup_au_hasard(), nil)
  helpers.assertEqual(#journal_coups(), #journal_avant + 1, "un coup de plus")
  helpers.assertTrue(def.importer(avant2))
  helpers.assertTrue(def.importer(avant))
  helpers.assertEqual(#journal_coups(), #journal_avant, "journal exactement revenu avant le coup machine")
  for i, k in ipairs(journal_avant) do
    helpers.assertEqual(journal_coups()[i], k, "coup " .. tostring(i) .. " intact")
  end
end))
push(helpers.runTest("orientation : vrai seulement contre la machine, en Blancs", function()
  helpers.assertFalse(def.orientation({
    machine = false,
    joueur = 1
  }, "deux joueurs : jamais retourne"))
  helpers.assertFalse(def.orientation({
    machine = false,
    joueur = 2
  }, "deux joueurs : jamais retourne"))
  helpers.assertFalse(def.orientation({
    machine = true,
    joueur = 2
  }, "humain noir : pieces deja en bas"))
  helpers.assertTrue(def.orientation({
    machine = true,
    joueur = 1
  }, "humain blanc : ses pieces remontent"))
  local cfg = {
    machine = true,
    joueur = 1,
    niveau = 4
  }
  def.orientation(cfg)
  return helpers.assertEqual(S.cfg_actuel, cfg, "effet de bord conserve : cfg_actuel")
end))
push(helpers.runTest("orientation : le dessin place la piece moteur (1,1) en (COLS,ROWS)", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:placer("rond", B, 5, 1, 1)
  dessiner(false)
  helpers.assertEqual(#collages, 1, "une piece dessinee")
  helpers.assertEqual(collages[1].x + collages[1].demi, 0.5 * U, "colonne 1")
  helpers.assertEqual(collages[1].y + collages[1].demi, 0.5 * U, "rangee 1")
  dessiner(true)
  helpers.assertEqual(#collages, 1, "une piece dessinee")
  helpers.assertEqual(collages[1].x + collages[1].demi, (COLS - 0.5) * U, "colonne " .. tostring(COLS))
  return helpers.assertEqual(collages[1].y + collages[1].demi, (ROWS - 0.5) * U, "rangee " .. tostring(ROWS))
end))
push(helpers.runTest("orientation : le damier sombre est calcule avant la rotation", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  dessiner(false)
  local sombres
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #rectangles do
      local r = rectangles[_index_0]
      if r.c == BBfaux.COLOR_GRAY_E then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    sombres = _accum_0
  end
  local grille = { }
  for _index_0 = 1, #sombres do
    local r = sombres[_index_0]
    grille[tostring(floor((r.x - 1) / U) + 1) .. "," .. tostring(floor((r.y - 1) / U) + 1)] = true
  end
  local aide_case
  aide_case = function(r)
    return grille[tostring(floor((r.x - 1) / U) + 1) .. "," .. tostring(floor((r.y - 1) / U) + 1)]
  end
  local sombre
  sombre = function(x, y)
    return aide_case({
      x = (x - 1) * U + 1,
      y = (y - 1) * U + 1
    })
  end
  for y = 1, ROWS do
    for x = 1, COLS do
      local attendu = (x + y) % 2 == 0
      helpers.assertEqual(sombre(x, y) ~= nil, attendu, "case (" .. tostring(x) .. "," .. tostring(y) .. ") : parite moteur")
    end
  end
end))
push(helpers.runTest("orientation : la selection et les points d'aide suivent la rotation", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:placer("rond", B, 5, 1, 1)
  S.jeu:placer("rond", N, 5, 3, 3)
  S.jeu.trait = B
  UI.selectionner(1, 1)
  dessiner(false, true)
  local marques
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #cercles do
      local c = cercles[_index_0]
      if c.r == rayon_capture then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    marques = _accum_0
  end
  helpers.assertEqual(#marques, 1, "un seul point d'aide (prise)")
  helpers.assertEqual(marques[1].x, floor(1.5 * U), "colonne 2")
  helpers.assertEqual(marques[1].y, floor(1.5 * U), "rangee 2")
  dessiner(true, true)
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #cercles do
      local c = cercles[_index_0]
      if c.r == rayon_capture then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    marques = _accum_0
  end
  helpers.assertEqual(#marques, 1, "un seul point d'aide (prise)")
  helpers.assertEqual(marques[1].x, floor((COLS - 2 + 0.5) * U), "colonne " .. tostring(COLS - 1))
  helpers.assertEqual(marques[1].y, floor((ROWS - 2 + 0.5) * U), "rangee " .. tostring(ROWS - 1))
  dessiner(true, true)
  local barres
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #rectangles do
      local r = rectangles[_index_0]
      if r.w == U and r.h == 3 or r.w == 3 and r.h == U then
        _accum_0[_len_0] = r
        _len_0 = _len_0 + 1
      end
    end
    barres = _accum_0
  end
  local xs, ys = { }, { }
  for _index_0 = 1, #barres do
    local r = barres[_index_0]
    xs[r.x] = true
    ys[r.y] = true
  end
  local minx, miny = nil, nil
  for x in pairs(xs) do
    if not minx or x < minx then
      minx = x
    end
  end
  for y in pairs(ys) do
    if not miny or y < miny then
      miny = y
    end
  end
  helpers.assertEqual(minx, (COLS - 1) * U, "selection retournee : colonne " .. tostring(COLS))
  return helpers.assertEqual(miny, (ROWS - 1) * U, "selection retournee : rangee " .. tostring(ROWS))
end))
push(helpers.runTest("orientation : tap via la base, clic haut-gauche = case moteur (COLS,ROWS)", function()
  os.remove(SAV)
  os.remove("./tests/tmp/rithmomachia_config.sav")
  local o = setmetatable({
    ges_events = { }
  }, {
    __index = Plateau
  })
  o:init()
  o:appliquer_config({
    machine = true,
    joueur = 1,
    niveau = 5
  }, true)
  helpers.assertTrue(o.orien, "plateau retourne (humain blanc : ses pieces en bas)")
  local p = o.disposition.plateau
  local c, r
  do
    local _obj_0 = o:vers_case(p.x + 0.5 * o.u, p.y + 0.5 * o.u)
    c, r = _obj_0[1], _obj_0[2]
  end
  helpers.assertEqual(tostring(c) .. "," .. tostring(r), tostring(COLS) .. "," .. tostring(ROWS), "coin haut-gauche = case moteur opposee")
  local c2, r2
  do
    local _obj_0 = o:vers_case(p.x + p.w - 0.5 * o.u, p.y + p.h - 0.5 * o.u)
    c2, r2 = _obj_0[1], _obj_0[2]
  end
  return helpers.assertEqual(tostring(c2) .. "," .. tostring(r2), "1,1", "coin bas-droit = case moteur (1,1)")
end))
local trouver
trouver = function(x0, y0, x1, y1)
  local _list_0 = S.jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "mouvement" and c.depart[1] == x0 and c.depart[2] == y0 and c.arrivee[1] == x1 and c.arrivee[2] == y1 then
      return c
    end
  end
  return nil
end
push(helpers.runTest("resultat_partie : rithmomachia — BLANC gagne (1-0)", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:placer("rond", B, 5, 3, 3)
  S.jeu:placer("rond", N, 5, 5, 5)
  S.jeu.trait = B
  S.jeu.victoires = {
    bonis = {
      seuil = 5
    }
  }
  local c = trouver(3, 3, 4, 4)
  helpers.assertTrue(c, "coup 3,3->4,4 trouvé")
  def.appliquer_coup_machine(c, nil)
  helpers.assertTrue(def.est_finie(), "partie finie")
  helpers.assertEqual(S.jeu._gagnant, B, "_gagnant = BLANC")
  return helpers.assertEqual(def.resultat_partie(), "1-0")
end))
push(helpers.runTest("resultat_partie : rithmomachia — NOIR gagne (0-1)", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:placer("rond", B, 5, 3, 3)
  S.jeu:placer("rond", N, 5, 5, 5)
  S.jeu.trait = N
  S.jeu.victoires = {
    bonis = {
      seuil = 5
    }
  }
  local c = trouver(5, 5, 4, 4)
  helpers.assertTrue(c, "coup 5,5->4,4 trouvé")
  def.appliquer_coup_machine(c, nil)
  helpers.assertTrue(def.est_finie(), "partie finie")
  helpers.assertEqual(S.jeu._gagnant, N, "_gagnant = NOIR")
  return helpers.assertEqual(def.resultat_partie(), "0-1")
end))
push(helpers.runTest("resultat_partie : rithmomachia — nul (1/2-1/2)", function()
  partie_neuve()
  S.jeu.sans_progres = S.jeu.nul_apres
  helpers.assertTrue(def.est_finie(), "partie nulle")
  return helpers.assertEqual(def.resultat_partie(), "1/2-1/2")
end))
push(helpers.runTest("resultat_partie : rithmomachia — nil si pas finie", function()
  partie_neuve()
  helpers.assertFalse(def.est_finie(), "partie neuve pas finie")
  return helpers.assertEqual(def.resultat_partie(), nil, "nil si pas finie")
end))
push(helpers.runTest("position_copie : rithmomachia — copie indépendante, mêmes coups, vivant inchangé", function()
  partie_neuve()
  random(20261013)
  local a_une_prise = false
  for _ = 1, 30 do
    if S.jeu:vainqueur() ~= nil then
      break
    end
    local l = S.jeu:coups_complets()
    if #l == 0 then
      break
    end
    local prises
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #l do
        local c = l[_index_0]
        if #c.victimes > 0 then
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
      end
      prises = _accum_0
    end
    if #prises > 0 then
      def.appliquer_coup_machine(prises[1], nil)
      a_une_prise = true
      break
    else
      def.appliquer_coup_machine(l[1], nil)
    end
  end
  helpers.assertTrue(#journal_coups() > 0, "au moins un coup joué")
  helpers.assertTrue(S.jeu:vainqueur() == nil, "partie pas finie")
  local vivant = def.position_ia()
  local copie = def.position_copie()
  helpers.assertTrue(copie, "position_copie existe")
  helpers.assertNotEqual(vivant, copie, "copie != moteur vivant (référence)")
  helpers.assertNotEqual(vivant.c, copie.c, "copie : plan (c) différent")
  local codes_vivant
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = vivant:coups_complets()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = UI.codage_coup(c)
      _len_0 = _len_0 + 1
    end
    codes_vivant = _accum_0
  end
  local codes_copie
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = copie:coups_complets()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = UI.codage_coup(c)
      _len_0 = _len_0 + 1
    end
    codes_copie = _accum_0
  end
  table.sort(codes_vivant)
  table.sort(codes_copie)
  helpers.assertEqual(table.concat(codes_vivant, "|"), table.concat(codes_copie, "|"), "mêmes coups légaux (codages)")
  local h1v, h2v = vivant:hachage()
  local h1c, h2c = copie:hachage()
  helpers.assertEqual(h1v, h1c, "même h1 de hachage")
  helpers.assertEqual(h2v, h2c, "même h2 de hachage")
  helpers.assertEqual(vivant.trait, copie.trait, "même trait")
  helpers.assertEqual(vivant.nul_apres, copie.nul_apres, "même nul_apres")
  local avant = vivant:exporter()
  local coups = copie:coups()
  if #coups > 0 then
    copie:jouer(coups[1])
    copie:annuler()
  end
  local apres = vivant:exporter()
  return helpers.assertEqual(avant, apres, "moteur vivant inchangé après jouer/annuler sur la copie")
end))
push(helpers.runTest("position_copie : rithmomachia — copie d'une position terminée (ne plante pas)", function()
  partie_neuve()
  S.jeu = Moteur.vide()
  S.jeu:placer("rond", B, 5, 3, 3)
  S.jeu:placer("rond", N, 5, 5, 5)
  S.jeu.trait = B
  S.jeu.victoires = {
    bonis = {
      seuil = 5
    }
  }
  local c = trouver(3, 3, 4, 4)
  helpers.assertTrue(c, "coup 3,3->4,4 trouvé")
  def.appliquer_coup_machine(c, nil)
  helpers.assertTrue(def.est_finie(), "position terminée")
  local copie = def.position_copie()
  helpers.assertTrue(copie:vainqueur() ~= nil, "copie a un gagnant")
  copie:fin()
  copie:raison_fin()
  copie:coups()
  return copie:exporter()
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

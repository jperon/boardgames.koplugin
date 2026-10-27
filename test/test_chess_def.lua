local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local sub, len
do
  local _obj_0 = require(".bg_utf8")
  sub, len = _obj_0.sub, _obj_0.len
end
local concat
concat = table.concat
local serialiser
serialiser = function(v)
  local t = type(v)
  if t == "table" then
    local parties = { }
    for k, val in pairs(v) do
      if not (type(val) == "function") then
        local cle = type(k) == "number" and "[" .. tostring(k) .. "]" or "[\"" .. tostring(k) .. "\"]"
        parties[#parties + 1] = tostring(cle) .. " = " .. tostring(serialiser(val)) .. ","
      end
    end
    return "{" .. concat(parties, "") .. "}"
  elseif t == "string" then
    return string.format("%q", v)
  else
    return tostring(v)
  end
end
package.loaded["dump"] = serialiser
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
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  COLOR_GRAY_B = 0xBBBBBB,
  COLOR_GRAY_D = 0xDDDDDD,
  COLOR_GRAY = 0x888888,
  new = function(l, h)
    local bb = { }
    bb.L = l or 0
    bb.H = h or 0
    bb.fill = (function() end)
    bb.getWidth = function(self)
      return self.L
    end
    bb.getHeight = function(self)
      return self.H
    end
    bb.getType = function(self)
      return 1
    end
    bb.paintCircle = (function() end)
    bb.paintRect = (function() end)
    bb.setRotation = (function() end)
    bb.blitFrom = (function() end)
    bb.rotatedCopy = function(self, deg)
      local rc = { }
      rc.L = self.L
      rc.H = self.H
      rc.getWidth = function(self)
        return self.L
      end
      rc.getHeight = function(self)
        return self.H
      end
      rc.free = (function() end)
      rc.blitFrom = (function() end)
      return rc
    end
    bb.free = (function() end)
    return bb
  end
}
local store = { }
local R = (require("bg_ouverture")).Reglages
R.data_dir = "./tests/tmp"
R.new_settings = function(chemin)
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
os.remove("./tests/tmp/chess_chrono1.sav")
os.remove("./tests/tmp/chess_chrono2.sav")
os.remove("./tests/tmp/chess_machine.sav")
package.loaded["bg_uci"] = {
  localiser_binaire = function()
    return nil, {
      emplacements = function()
        return { }
      end
    }
  end
}
local faux_adv = { }
faux_adv.demarrer = function()
  return nil
end
package.loaded["adversaire_uci"] = {
  nouveau = function()
    return faux_adv
  end
}
local DataStorage = require("datastorage")
local ChessModule = require("board_games_chess")
local def = ChessModule.def
local jeu = require("bg_echecs")
local Uci = require("bg_uci")
local CHEMIN_CONFIG = tostring(DataStorage:getDataDir()) .. "/chess_machine.sav"
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local ecrire_config_bidon
ecrire_config_bidon = function(t)
  local f = io.open(CHEMIN_CONFIG, "w")
  f:write(serialiser(t))
  return f:close()
end
local replace_col
replace_col = function(s, x, ch)
  return sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len(s))
end
local lignes_vides
lignes_vides = function()
  local _accum_0 = { }
  local _len_0 = 1
  for i = 1, 8 do
    _accum_0[_len_0] = "        "
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local preparer
preparer = function(lignes, joueur)
  jeu.historique = {
    { }
  }
  jeu:creer_plateau(lignes)
  jeu.joueur = joueur
  jeu.piece = nil
  jeu.depart = nil
  jeu.a_promouvoir = nil
  jeu.prise_en_passant = nil
  jeu.clics_piece = 0
  jeu.sans_verification = false
  return true
end
local piece_en
piece_en = function(notation)
  local fichier = notation:sub(1, 1):byte() % 32
  local rangee = tonumber(notation:sub(2, 2))
  local p = jeu.plateau[9 - rangee] and jeu.plateau[9 - rangee][fichier]
  return (p and p._let) or nil
end
push(helpers.runTest("exporter/importer : aller-retour apres un coup", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jeu:toucher({
    5,
    7
  })
  jeu:toucher({
    5,
    5
  })
  local snap = def.exporter()
  jeu:toucher({
    5,
    2
  })
  jeu:toucher({
    5,
    4
  })
  helpers.assertEqual(jeu.joueur, 1, "noirs viennent de jouer")
  helpers.assertTrue(def.importer(snap))
  helpers.assertEqual(jeu.joueur, 2, "trait restaure (aux noirs)")
  helpers.assertEqual(piece_en("e4"), "P", "pion e4 restaure")
  helpers.assertFalse(piece_en("e5"), "case e5 vide restauree")
  helpers.assertEqual(#jeu.historique, 1, "historique restaure")
  return helpers.assertEqual(concat(def.coups(), ","), "", "journal UCI restaure (vide)")
end))
push(helpers.runTest("exporter/importer : instantane identique apres retour", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jeu:toucher({
    5,
    7
  })
  jeu:toucher({
    5,
    5
  })
  local snap = def.exporter()
  jeu:toucher({
    5,
    2
  })
  jeu:toucher({
    5,
    4
  })
  def.importer(snap)
  return helpers.assertEqual(def.exporter(), snap, "re-export identique (chronos inclus)")
end))
push(helpers.runTest("exporter/importer : prise en passant restauree", function()
  local base = lignes_vides()
  base[5] = replace_col(base[5], 5, "♙")
  base[7] = replace_col(base[7], 4, "♟")
  base[1] = replace_col(base[1], 1, "♔")
  base[8] = replace_col(base[8], 8, "♚")
  preparer(base, 2)
  jeu:toucher({
    4,
    2
  })
  jeu:toucher({
    4,
    4
  })
  local snap = def.exporter()
  helpers.assertTrue(jeu.prise_en_passant ~= nil, "prise en passant disponible")
  jeu.joueur = 1
  jeu:toucher({
    5,
    4
  })
  jeu:toucher({
    4,
    3
  })
  helpers.assertFalse(piece_en("d5"), "pion noir pris en passant")
  helpers.assertTrue(def.importer(snap))
  helpers.assertEqual(jeu.joueur, 1, "trait restaure aux blancs")
  helpers.assertTrue(jeu.prise_en_passant ~= nil, "prise en passant restauree")
  return helpers.assertEqual(piece_en("d5"), "P", "pion noir restaure")
end))
push(helpers.runTest("promotion : dialogue modal puis dame", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local base = lignes_vides()
  base[7] = replace_col(base[7], 5, "♙")
  base[1] = replace_col(base[1], 1, "♔")
  base[8] = replace_col(base[8], 1, "♚")
  preparer(base, 1)
  faux.UIManager.affichages = { }
  def.tap(5, 2)
  local change = def.tap(5, 1)
  helpers.assertTrue(change, "le coup change l'etat")
  helpers.assertTrue(jeu.a_promouvoir ~= nil, "promotion en attente")
  local dlg = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(dlg and dlg.modal, "dialogue de promotion modal")
  helpers.assertEqual(#dlg.buttons, 4, "quatre choix de promotion")
  dlg.buttons[1][1].callback()
  helpers.assertEqual(piece_en("e8"), "D", "pion promu en dame")
  helpers.assertFalse(jeu.a_promouvoir, "promotion consommee")
  helpers.assertEqual(concat(def.coups(), ","), "e7e8q", "coup promu journalise")
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs e7e8q")
end))
push(helpers.runTest("appliquer_coup_machine : coup UCI legal applique", function()
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  helpers.assertTrue(def.appliquer_coup_machine("e2e4", {
    coups_uci = { },
    fen = nil
  }))
  helpers.assertEqual(piece_en("e4"), "P", "coup machine applique")
  return helpers.assertFalse(def.appliquer_coup_machine("e2e4", { }), "coup illegal refuse")
end))
push(helpers.runTest("controleur : repli inerte si le moteur ne demarre pas", function()
  local adv = def.controleur(5, 300)
  local recu = "rien"
  adv:reflechir({
    coups_uci = { }
  }, function(coup)
    recu = coup
  end)
  helpers.assertEqual(recu, nil, "rappel(nil) appele une fois")
  adv:annuler()
  return adv:fermer()
end))
push(helpers.runTest("moteur muet : la machine ne se relance pas en boucle", function()
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  jeu.joueur = 2
  helpers.assertTrue(def.a_la_machine({
    machine = true,
    joueur = 1
  }))
  def.appliquer_coup_machine(nil, { })
  helpers.assertFalse(def.a_la_machine({
    machine = true,
    joueur = 1
  }, "machine bloquee"))
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  jeu.joueur = 2
  return helpers.assertTrue(def.a_la_machine({
    machine = true,
    joueur = 1
  }, "machine relancee apres nouvelle partie"))
end))
push(helpers.runTest("position_ia : coups UCI transmis", function()
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  local pos = def.position_ia()
  return helpers.assertTrue(type(pos.coups_uci) == "table", "liste de coups UCI")
end))
push(helpers.runTest("orientation : plateau retourne si l'humain joue les noirs", function()
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  local base = lignes_vides()
  base[7] = replace_col(base[7], 1, "♟")
  base[1] = replace_col(base[1], 1, "♔")
  base[8] = replace_col(base[8], 8, "♚")
  preparer(base, 2)
  def.tap(8, 7)
  local change = def.tap(8, 6)
  helpers.assertTrue(change, "le pion noir a7 se deplace en a6 (vue retournee)")
  return helpers.assertEqual(piece_en("a6"), "P", "pion noir en a6")
end))
push(helpers.runTest("config : aller-retour au format dump", function()
  local ancien = Uci.localiser_binaire
  Uci.localiser_binaire = function()
    return "/bin/faux-stockfish"
  end
  local p = {
    config = {
      machine = true,
      joueur = 2,
      niveau = 2400
    }
  }
  def.config_ecrire(p)
  local p2 = { }
  def.config_lire(p2)
  helpers.assertEqual(p2.config.machine, true, "machine reprise")
  helpers.assertEqual(p2.config.joueur, 2, "joueur repris")
  helpers.assertEqual(p2.config.niveau, 2400, "niveau Elo repris")
  Uci.localiser_binaire = ancien
end))
push(helpers.runTest("config : difficulté par défaut = 1800 Elo", function()
  local ancien = Uci.localiser_binaire
  Uci.localiser_binaire = function()
    return "/bin/faux-stockfish"
  end
  helpers.assertEqual(def.echelle_niveau.defaut, 1800, "défaut du def échecs")
  os.remove(CHEMIN_CONFIG)
  local p = { }
  def.config_lire(p)
  helpers.assertEqual(p.config.niveau, 1800, "aucun réglage mémorisé -> 1800")
  ecrire_config_bidon({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  p = { }
  def.config_lire(p)
  helpers.assertEqual(p.config.niveau, 1800, "hors échelle -> 1800")
  ecrire_config_bidon({
    machine = true,
    joueur = 1,
    niveau = 3000
  })
  p = { }
  def.config_lire(p)
  helpers.assertEqual(p.config.niveau, 1800, "3000 hors échelle -> 1800")
  ecrire_config_bidon({
    machine = true,
    joueur = 1,
    niveau = 2600
  })
  p = { }
  def.config_lire(p)
  helpers.assertEqual(p.config.niveau, 2600, "valeur Elo dans l'échelle conservée")
  os.remove(CHEMIN_CONFIG)
  Uci.localiser_binaire = ancien
end))
push(helpers.runTest("config : machine desactivee si le binaire manque", function()
  local p = {
    config = {
      machine = true,
      joueur = 2,
      niveau = 7
    }
  }
  def.config_ecrire(p)
  local p2 = { }
  def.config_lire(p2)
  return helpers.assertFalse(p2.config.machine, "pas de partie machine sans binaire")
end))
push(helpers.runTest("bouton sans vérification : bascule et icone", function()
  local rafraichis = 0
  local p = {
    rafraichir_barre = function()
      rafraichis = rafraichis + 1
    end
  }
  local avant = jeu.sans_verification
  local extra = def.boutons_extra(p)[1]
  helpers.assertEqual(extra.nom, "Sans vérification")
  extra.rappel()
  helpers.assertEqual(rafraichis, 1, "barre rafraichie")
  helpers.assertNotEqual(jeu.sans_verification, avant, "etat bascule")
  local extra2 = def.boutons_extra(p)[1]
  helpers.assertNotEqual(extra2.icone, extra.icone, "icone inversee")
  extra2.rappel()
  return helpers.assertEqual(jeu.sans_verification, avant)
end))
push(helpers.runTest("rect_case : les 64 cases dans le tampon (8u), deux orientations", function()
  local u = 95
  for _ = 1, 2 do
    for cy = 1, 8 do
      for cx = 1, 8 do
        local r = ChessModule.rect_case(cx, cy, u, 0, 0, false)
        helpers.assertTrue(r.x >= 0 and r.y >= 0, "origine dans le tampon")
        helpers.assertTrue(r.x + r.w <= 8 * u and r.y + r.h <= 8 * u, "case dans le tampon")
        helpers.assertEqual(r.w, u)
        helpers.assertEqual(r.h, u)
      end
    end
  end
end))
push(helpers.runTest("rect_case : l'orientation n'altere pas le repere d'ecran", function()
  local u = 95
  local a = ChessModule.rect_case(3, 5, u, 0, 0, false)
  local b = ChessModule.rect_case(3, 5, u, 0, 0, true)
  helpers.assertEqual(a.x, b.x, "colonne inchangee")
  return helpers.assertEqual(a.y, b.y, "ligne inchangee")
end))
push(helpers.runTest("case_depuis_point : clic au centre -> meme case (aller-retour)", function()
  local u = 95
  for cy = 1, 8 do
    for cx = 1, 8 do
      local r = ChessModule.rect_case(cx, cy, u, 0, 0, false)
      local px, py = ChessModule.case_depuis_point(r.x + r.w / 2, r.y + r.h / 2, u, 0, 0, false)
      helpers.assertEqual(px, cx, "colonne aller-retour")
      helpers.assertEqual(py, cy, "ligne aller-retour")
    end
  end
end))
push(helpers.runTest("piece_origine : centre du glyphe = centre de la case (<= 1 px)", function()
  local u = 95
  for cy = 1, 8 do
    for cx = 1, 8 do
      local r = ChessModule.rect_case(cx, cy, u, 0, 0, false)
      local x, baseline = ChessModule.piece_origine(r, 3, 40, 70, 90)
      local cxg = x + 3 + 70 / 2
      local cyg = baseline - 40 + 90 / 2
      helpers.assertTrue(math.abs(cxg - (r.x + r.w / 2)) <= 1, "centre horizontal aligne")
      helpers.assertTrue(math.abs(cyg - (r.y + r.h / 2)) <= 1, "centre vertical aligne")
      helpers.assertTrue(baseline - 40 >= r.y, "haut du glyphe dans la case")
      helpers.assertTrue(baseline - 40 + 90 <= r.y + r.h, "bas du glyphe dans la case")
    end
  end
end))
push(helpers.runTest("rect_etiquette : dans la case et hors du disque central (64 cases, 2 orientations)", function()
  local u = 95
  local rayon = 0.42 * u
  local _list_0 = {
    "haut_gauche",
    "bas_droite"
  }
  for _index_0 = 1, #_list_0 do
    local coin = _list_0[_index_0]
    local _list_1 = {
      false,
      true
    }
    for _index_1 = 1, #_list_1 do
      local retourne = _list_1[_index_1]
      for cy = 1, 8 do
        for cx = 1, 8 do
          local case = ChessModule.rect_case(cx, cy, u, 0, 0, retourne)
          local r = ChessModule.rect_etiquette(cx, cy, u, 0, 0, retourne, coin)
          local dedans = r.x >= case.x and r.y >= case.y and r.x + r.w <= case.x + case.w and r.y + r.h <= case.y + case.h
          helpers.assertTrue(dedans, "etiquette " .. tostring(coin) .. " dans la case (" .. tostring(cx) .. "," .. tostring(cy) .. ")")
          local cxc = case.x + case.w / 2
          local cyc = case.y + case.h / 2
          local dx = math.max(r.x - cxc, cxc - (r.x + r.w), 0)
          local dy = math.max(r.y - cyc, cyc - (r.y + r.h), 0)
          local d = math.sqrt(dx * dx + dy * dy)
          helpers.assertTrue(d > rayon, "etiquette " .. tostring(coin) .. " hors du disque central (" .. tostring(cx) .. "," .. tostring(cy) .. ")")
        end
      end
    end
  end
end))
push(helpers.runTest("rect_etiquette : etiquettes de bord visibles dans le tampon", function()
  local u = 95
  local _list_0 = {
    false,
    true
  }
  for _index_0 = 1, #_list_0 do
    local retourne = _list_0[_index_0]
    for i = 1, 8 do
      local y = retourne and 9 - i or i
      if tostring(9 - y) == "8" then
        local r = ChessModule.rect_etiquette(1, i, u, 0, 0, retourne, "haut_gauche")
        helpers.assertTrue(r.x >= 0 and r.y >= 0 and r.x + r.w <= 8 * u and r.y + r.h <= 8 * u, "chiffre 8 dans le tampon")
      end
      local x = retourne and 9 - i or i
      if string.char(96 + x) == "h" then
        local r = ChessModule.rect_etiquette(i, 8, u, 0, 0, retourne, "bas_droite")
        helpers.assertTrue(r.x >= 0 and r.y >= 0 and r.x + r.w <= 8 * u and r.y + r.h <= 8 * u, "lettre h dans le tampon")
      end
    end
  end
end))
push(helpers.runTest("icone sans verification : reflète l'état et distincte de Quitter", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local extra = def.boutons_extra({
    rafraichir_barre = function() end
  })[1]
  helpers.assertEqual(extra.icone, "check", "actives -> check")
  extra.rappel()
  local extra2 = def.boutons_extra({
    rafraichir_barre = function() end
  })[1]
  helpers.assertEqual(extra2.icone, "dogear.abandoned", "desactivees -> dogear.abandoned")
  helpers.assertNotEqual(extra2.icone, "exit", "distincte du X de Quitter")
  return def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
end))
push(helpers.runTest("nouvelle partie : verifications actives par defaut", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertFalse(jeu.sans_verification, "coups illegaux refuses par defaut")
  local statut = concat(def.texte_statut(), "\n")
  return helpers.assertTrue(statut:find("Vérifications activées"), "libelle « activées »")
end))
push(helpers.runTest("etat reel : desactivees -> libelle « désactivées »", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  def.boutons_extra({
    rafraichir_barre = function() end
  })[1].rappel()
  local statut = concat(def.texte_statut(), "\n")
  helpers.assertTrue(statut:find("Vérifications désactivées"), "libelle « désactivées »")
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  return helpers.assertFalse(jeu.sans_verification, "defaut retabli")
end))
push(helpers.runTest("bascule : coup illegal refuse si actives, accepte si desactivees", function()
  local base = lignes_vides()
  base[1] = replace_col(base[1], 5, "♔")
  base[2] = replace_col(base[2], 5, "♘")
  base[8] = replace_col(base[8], 5, "♜")
  preparer(base, 1)
  jeu.sans_verification = false
  def.tap(5, 7)
  helpers.assertFalse(def.tap(7, 6), "coup laissant le roi en echec refuse (actives)")
  helpers.assertEqual(piece_en("e2"), "C", "cavalier reste en e2")
  jeu.sans_verification = true
  def.tap(5, 7)
  helpers.assertTrue(def.tap(7, 6), "coup accepte (desactivees)")
  helpers.assertFalse(piece_en("e2"), "cavalier a quitte e2")
  return helpers.assertEqual(piece_en("g3"), "C", "cavalier arrive en g3")
end))
push(helpers.runTest("materiel : position initiale = 39 par camp", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(def.materiel(), 39, "les blancs (au trait) ont 39")
  jeu.joueur = 2
  return helpers.assertEqual(def.materiel(), 39, "les noirs ont aussi 39")
end))
push(helpers.runTest("materiel : apres une prise de pion, 38 pour le camp qui a perdu", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  jeu:toucher({
    5,
    7
  })
  jeu:toucher({
    5,
    5
  })
  jeu:toucher({
    4,
    2
  })
  jeu:toucher({
    4,
    4
  })
  jeu:toucher({
    5,
    5
  })
  jeu:toucher({
    4,
    4
  })
  helpers.assertEqual(jeu.joueur, 2, "aux noirs apres le coup des blancs")
  helpers.assertEqual(def.materiel(), 38, "les noirs ont perdu un pion")
  jeu.joueur = 1
  return helpers.assertEqual(def.materiel(), 39, "les blancs sont intacts")
end))
push(helpers.runTest("materiel : la prise d'une dame vaut 9", function()
  local base = lignes_vides()
  base[1] = replace_col(base[1], 5, "♔")
  base[2] = replace_col(base[2], 4, "♕")
  base[8] = replace_col(base[8], 5, "♜")
  base[7] = replace_col(base[7], 1, "♟")
  preparer(base, 1)
  helpers.assertEqual(def.materiel(), 9, "dame 9 + roi 0")
  return helpers.assertEqual(def.materiel(0, 2), 6, "pion 1 + tour 5")
end))
push(helpers.runTest("materiel : valeurs par pièce (N3 B3 R5 Q9, roi 0)", function()
  local base = lignes_vides()
  base[1] = replace_col(base[1], 1, "♔")
  base[1] = replace_col(base[1], 2, "♕")
  base[2] = replace_col(base[2], 3, "♘")
  base[2] = replace_col(base[2], 4, "♗")
  base[2] = replace_col(base[2], 5, "♖")
  base[2] = replace_col(base[2], 6, "♙")
  preparer(base, 1)
  return helpers.assertEqual(def.materiel(), 9 + 3 + 3 + 5 + 1, "somme des pièces blanches")
end))
push(helpers.runTest("coup_vers_brut : identité sur les coups du journal", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local _list_0 = {
    "e2e4",
    "e7e5",
    "g1f3",
    "b8c6",
    "e1g1"
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    helpers.assertEqual(def.coup_vers_brut(c), c, "coup brut inchangé : " .. tostring(c))
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

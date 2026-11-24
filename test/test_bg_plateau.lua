local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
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
      rc.free = function(self)
        self.libere = true
      end
      rc.blitFrom = (function() end)
      return rc
    end
    bb.free = function(self)
      self.libere = true
    end
    return bb
  end
}
package.loaded["ui/widget/spinwidget"] = faux.widget()
package.loaded["ui/widget/textviewer"] = faux.widget()
local faux_regles = {
  texte = function(n)
    if n == "inconnu" then
      return nil
    else
      return "Texte " .. n
    end
  end,
  titre = function(n)
    if n == "inconnu" then
      return nil
    else
      return "Règles " .. n
    end
  end
}
package.loaded["bg_regles"] = faux_regles
local demandes_eval = { }
local faux_evaluateur = {
  evaluer = function(self, demande, rappel)
    demandes_eval[#demandes_eval + 1] = {
      k = demande.k,
      coups = (function()
        local _accum_0 = { }
        local _len_0 = 1
        local _list_0 = (demande.coups_uci or { })
        for _index_0 = 1, #_list_0 do
          local c = _list_0[_index_0]
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)()
    }
    faux.UIManager:scheduleIn(0, function()
      return rappel({
        meilleur = "c1",
        wp = 0.5,
        second_wp = nil,
        terminale = false
      })
    end)
    return true
  end,
  annuler = function(self)
    self.annule = true
    return true
  end,
  fermer = function(self)
    self.ferme = true
    return true
  end
}
package.loaded["bg_analyse_ui"] = {
  creer_evaluateur = function(base, opts)
    return faux_evaluateur
  end
}
local Bg = require("bg_plateau")
local Disp = require("bg_disposition").Disposition
local Device = require("device")
local B = require("bg_ouverture")
local Reglages = B.Reglages
local Historique = require("bg_historique").Historique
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
local SAV = "./tests/tmp/fauxjeu.sav"
local CSAV = "./tests/tmp/fauxjeu_config.sav"
local grille = { }
local joueur = 1
local dessine_appels = 0
local dernier_adv = nil
local adv_crees = 0
local reset
reset = function()
  grille = {
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  joueur = 1
end
reset()
local creer_adv
creer_adv = function()
  local adv = { }
  adv.reflechir = function(self, pos, rappel)
    self.pos = pos
    self.rappel = rappel
    return self
  end
  adv.fermer = function(self)
    self.ferme = true
  end
  adv.annuler = function(self)
    self.annule = true
  end
  dernier_adv = adv
  adv_crees = adv_crees + 1
  return adv
end
local def = {
  nom = "fauxjeu",
  titre = "Faux jeu",
  colonnes = 3,
  lignes = 3,
  taille_min_icone = 40,
  machine_possible = true,
  nouvelle_partie_humaine = function()
    return reset()
  end,
  exporter = function()
    return (tostring(joueur) .. ":") .. table.concat(grille, "")
  end,
  importer = function(s)
    local j, cells = s:match("(%d+):(%d*)")
    joueur = tonumber(j)
    for i = 1, 9 do
      grille[i] = tonumber(cells:sub(i, i))
    end
    return true
  end,
  est_finie = function()
    return false
  end,
  coups_joues = function()
    local n = 0
    for _index_0 = 1, #grille do
      local v = grille[_index_0]
      if v ~= 0 then
        n = n + 1
      end
    end
    return n
  end,
  dessiner = function(bb, u, ctx)
    dessine_appels = dessine_appels + 1
  end,
  tap = function(x, y)
    local i = (y - 1) * 3 + x
    if grille[i] == 0 then
      grille[i] = 1
      joueur = 3 - joueur
      return true
    else
      return false
    end
  end,
  texte_statut = function()
    return {
      "statut " .. tostring(joueur)
    }
  end,
  cote_humain = function(cfg)
    return joueur == cfg.joueur
  end,
  a_la_machine = function(cfg)
    return cfg.machine and joueur == (3 - cfg.joueur)
  end,
  position_ia = function()
    return {
      coup = 1
    }
  end,
  appliquer_coup_machine = function(coup, pos)
    grille[1] = 2
    joueur = 3 - joueur
    return true
  end,
  controleur = function(niveau, delai)
    return creer_adv()
  end
}
local Plateau = Bg.BasePlateau.etendre(def)
local construire
construire = function(config)
  os.remove(SAV)
  os.remove(CSAV)
  local o = Plateau:new({
    parent = nil
  })
  o:appliquer_config((config or {
    machine = false,
    joueur = 1,
    niveau = 5
  }), true)
  return o
end
local def_elo
do
  local _tbl_0 = { }
  for k, v in pairs(def) do
    _tbl_0[k] = v
  end
  def_elo = _tbl_0
end
def_elo.nom = "fauxelo"
def_elo.titre = "Faux échecs"
def_elo.echelle_niveau = B.Ouverture.echelle_elo
local PlateauElo = Bg.BasePlateau.etendre(def_elo)
local SAV_ELO = "./tests/tmp/fauxelo.sav"
local CSAV_ELO = "./tests/tmp/fauxelo_config.sav"
local construire_elo
construire_elo = function(config)
  os.remove(SAV_ELO)
  os.remove(CSAV_ELO)
  local o = PlateauElo:new({
    parent = nil
  })
  o:appliquer_config((config or {
    machine = true,
    joueur = 2,
    niveau = 1800
  }), true)
  return o
end
local vider_unjoueur_elo
vider_unjoueur_elo = function()
  local d = store[Reglages.chemin("fauxelo")]
  if d then
    d.un_joueur = nil
    d.couleur = nil
  end
end
local g
g = function(x, y)
  return {
    pos = {
      x = x,
      y = y
    }
  }
end
local position_case
position_case = function(o, c, r)
  local p = o.disposition.plateau
  return {
    x = p.x + (c - 0.5) * o.u,
    y = p.y + (r - 0.5) * o.u
  }
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("init : disposition, tampon, zones tactiles, historique", function()
  local o = construire()
  helpers.assertTrue(o.disposition and o.disposition.plateau.u > 0)
  helpers.assertTrue(o.bb, "tampon créé")
  helpers.assertTrue(o.barre and #o.barre.boutons == 6, "barre standard + « Parties »")
  helpers.assertEqual(#o.ges_events.Tap, 1 + 6)
  helpers.assertEqual(#o.ges_events.Hold, 1 + 6)
  return helpers.assertTrue(o.historique, "historique présent")
end))
push(helpers.runTest("texte d'état : TextBoxWidget reçoit width = texte.w", function()
  local o = construire()
  helpers.assertTrue(o.disposition.texte.w > 0, "largeur de texte positive")
  helpers.assertEqual(o.texte.width, o.disposition.texte.w, "largeur exacte du rect texte")
  helpers.assertEqual(o.texte.height, o.disposition.texte.h, "hauteur bornée à texte.h")
  helpers.assertEqual(o.texte.overlap_offset[1], o.disposition.texte.x)
  return helpers.assertEqual(o.texte.overlap_offset[2], o.disposition.texte.y)
end))
local avec_espion
avec_espion = function(fn)
  local appels = { }
  local vrai = Disp.calculer
  Disp.calculer = function(opts)
    appels[#appels + 1] = opts
    return vrai(opts)
  end
  local ok, err = pcall(fn)
  Disp.calculer = vrai
  if not (ok) then
    error(err)
  end
  return appels
end
push(helpers.runTest("texte d'état : def.texte_lignes / def.texte_min_car transmis à Disposition", function()
  local o = nil
  def.texte_lignes = 5
  def.texte_min_car = 12
  local appels = avec_espion(function()
    o = construire()
  end)
  def.texte_lignes = nil
  def.texte_min_car = nil
  local d = appels[#appels]
  helpers.assertTrue(d, "Disposition.calculer appelé par _recalculer")
  helpers.assertTrue(d.texte_min_h > 0, "texte_min_h > 0 avec def.texte_lignes = 5")
  local f = Device.screen:scaleBySize(1)
  helpers.assertEqual(d.texte_min_h, math.floor(5 * 26 * f), "texte_min_h = 5 lignes")
  helpers.assertEqual(d.texte_min_w, math.floor(12 * 12 * f), "texte_min_w = 12 caractères")
  helpers.assertEqual(o.texte_min_h, d.texte_min_h, "texte_min_h exposé sur l'instance")
  return helpers.assertEqual(o.texte_min_w, d.texte_min_w, "texte_min_w exposé sur l'instance")
end))
push(helpers.runTest("texte d'état : sans def.texte_lignes, texte_min_h = 0", function()
  local o = nil
  def.texte_lignes = nil
  def.texte_min_car = nil
  local appels = avec_espion(function()
    o = construire()
  end)
  local d = appels[#appels]
  helpers.assertEqual(d.texte_min_h, 0, "aucune exigence de hauteur par défaut")
  helpers.assertEqual(d.texte_min_w, 0, "aucune exigence de largeur par défaut")
  helpers.assertEqual(o.texte_min_h, 0, "champ exposé à 0")
  return helpers.assertEqual(o.texte_min_w, 0, "champ exposé à 0")
end))
push(helpers.runTest("onShow : aucun dialogue", function()
  local o = construire()
  local n = #faux.UIManager.affichages
  o:onShow()
  return helpers.assertEqual(#faux.UIManager.affichages, n, "onShow n'ouvre aucun dialogue")
end))
push(helpers.runTest("ouverture : sans sauvegarde -> nouvelle humaine, reset", function()
  os.remove(SAV)
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.def = def
  o.config = {
    machine = true,
    joueur = 2,
    niveau = 7,
    delai = 0.3
  }
  o.historique = Historique.nouveau()
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true, "plateau remis à zéro")
  helpers.assertEqual(o._recu.cfg.machine, false)
  return helpers.assertEqual(o._recu.cfg.joueur, 1)
end))
push(helpers.runTest("ouverture : sauvegarde non finie -> reprendre sans reset", function()
  local f = io.open(SAV, "w")
  f:write("2:100000000")
  f:close()
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.def = def
  o.config = {
    machine = true,
    joueur = 2,
    niveau = 7,
    delai = 0.3
  }
  o.historique = Historique.nouveau()
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, false, "plateau conservé")
  helpers.assertTrue(o._recu.cfg == o.config, "config reprise")
  return os.remove(SAV)
end))
local vider_unjoueur
vider_unjoueur = function()
  store[Reglages.chemin("fauxjeu")].un_joueur = nil
  store[Reglages.chemin("fauxjeu")].couleur = nil
end
local plateau_ouverture
plateau_ouverture = function()
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.def = def
  o.config = {
    machine = true,
    joueur = 2,
    niveau = 7,
    delai = 0.3
  }
  o.historique = Historique.nouveau()
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  return o
end
push(helpers.runTest("ouverture sans partie : « Un joueur » décoché silencieusement et persisté", function()
  os.remove(SAV)
  Reglages.sauver("fauxjeu", {
    un_joueur = true,
    couleur = "noirs"
  })
  local n = #faux.UIManager.affichages
  local o = plateau_ouverture()
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true, "partie neuve")
  helpers.assertEqual(o._recu.cfg.machine, false, "deux joueurs")
  helpers.assertEqual(o._recu.cfg.joueur, 2, "couleur mémorisée reprise")
  local r = Reglages.charger("fauxjeu")
  helpers.assertEqual(r.un_joueur, false, "un_joueur persisté à faux")
  helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ni message")
  return vider_unjoueur()
end))
push(helpers.runTest("ouverture avec partie finie : « Un joueur » décoché", function()
  local f = io.open(SAV, "w")
  f:write("2:100000000")
  f:close()
  def.est_finie = function()
    return true
  end
  Reglages.sauver("fauxjeu", {
    un_joueur = true
  })
  local n = #faux.UIManager.affichages
  local o = plateau_ouverture()
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, true, "partie neuve")
  helpers.assertEqual(o._recu.cfg.machine, false, "deux joueurs")
  helpers.assertEqual(Reglages.charger("fauxjeu").un_joueur, false, "persisté à faux")
  helpers.assertEqual(#faux.UIManager.affichages, n, "aucun dialogue ni message")
  def.est_finie = function()
    return false
  end
  os.remove(SAV)
  return vider_unjoueur()
end))
push(helpers.runTest("ouverture avec partie en cours contre la machine : réglages resynchronisés", function()
  local f = io.open(SAV, "w")
  f:write("2:100000000")
  f:close()
  Reglages.sauver("fauxjeu", {
    un_joueur = false,
    couleur = "blancs"
  })
  local o = plateau_ouverture()
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, false, "partie reprise")
  helpers.assertTrue(o._recu.cfg.machine, "partie contre la machine")
  local r = Reglages.charger("fauxjeu")
  helpers.assertEqual(r.un_joueur, true, "« Un joueur » resynchronisé (coché)")
  helpers.assertEqual(r.couleur, "noirs", "couleur = celle de l'humain")
  os.remove(SAV)
  return vider_unjoueur()
end))
push(helpers.runTest("bouton : un joueur + noirs + niveau 3 -> partie lancée directement", function()
  vider_unjoueur()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  Reglages.sauver("fauxjeu", {
    un_joueur = true,
    couleur = "noirs",
    niveau = 3
  })
  grille = {
    1,
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  helpers.assertEqual(#faux.UIManager.affichages, 1, "seule la ConfirmBox est affichée")
  faux.UIManager.affichages[#faux.UIManager.affichages].ok_callback()
  helpers.assertEqual(o.config.machine, true, "contre la machine")
  helpers.assertEqual(o.config.joueur, 2, "l'humain prend les noirs")
  helpers.assertEqual(o.config.niveau, 3, "niveau configuré")
  helpers.assertTrue(o.machine_reflechit, "la machine réfléchit (humain = noirs)")
  helpers.assertEqual(table.concat(grille, ""), "000000000", "partie remise à neuf")
  return vider_unjoueur()
end))
push(helpers.runTest("bouton : deux joueurs -> partie lancée directement", function()
  vider_unjoueur()
  Reglages.sauver("fauxjeu", {
    un_joueur = false,
    couleur = "blancs",
    niveau = 5
  })
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  grille = {
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue sans coup joué")
  helpers.assertEqual(o.config.machine, false, "deux joueurs")
  helpers.assertEqual(o.config.joueur, 1, "blancs")
  helpers.assertEqual(o.config.niveau, 5)
  return vider_unjoueur()
end))
push(helpers.runTest("bouton : couleur « hasard » -> camp tiré à chaque partie", function()
  vider_unjoueur()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  Reglages.sauver("fauxjeu", {
    un_joueur = true,
    couleur = "hasard",
    niveau = 5
  })
  local vrai_random = math.random
  local restantes = {
    2,
    1
  }
  math.random = function()
    local tire = restantes[1]
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #restantes do
        local t = restantes[_index_0]
        if t ~= tire then
          _accum_0[_len_0] = t
          _len_0 = _len_0 + 1
        end
      end
      restantes = _accum_0
    end
    return tire or vrai_random(1, 2)
  end
  grille = {
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  helpers.assertEqual(o.config.joueur, 2, "premier tirage : noirs")
  grille = {
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  o:ouvrir_nouvelle_partie()
  faux.UIManager.affichages[#faux.UIManager.affichages].ok_callback()
  helpers.assertEqual(o.config.joueur, 1, "second tirage : blancs (tirage à chaque partie)")
  math.random = vrai_random
  return vider_unjoueur()
end))
push(helpers.runTest("bouton : avant_dialogue précède le démarrage (contrat inchangé)", function()
  vider_unjoueur()
  local recu = nil
  def.avant_dialogue = function(demarrer)
    recu = demarrer
  end
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  Reglages.sauver("fauxjeu", {
    un_joueur = false,
    couleur = "blancs",
    niveau = 5
  })
  o:ouvrir_nouvelle_partie()
  helpers.assertTrue(recu, "avant_dialogue appelé avant le démarrage")
  o.config.niveau = 9
  recu()
  helpers.assertEqual(o.config.niveau, 5, "démarrage via la fonction transmise")
  def.avant_dialogue = nil
  return vider_unjoueur()
end))
push(helpers.runTest("tap plateau : déf.tap appelé, historique + sauvegarde", function()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local avant = def.exporter()
  local p = position_case(o, 1, 1)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  helpers.assertNotEqual(def.exporter(), avant, "état modifié")
  helpers.assertEqual(#o.historique.t, 1, "instantané empilé")
  return helpers.assertEqual(o.barre.boutons[2].actif, true, "Annuler actif après un coup")
end))
push(helpers.runTest("cadre racine : dessin non décalé, taps alignés sur chaque case", function()
  local o = construire()
  local cadre = o[1]
  helpers.assertTrue(cadre, "cadre racine présent")
  cadre:paintTo(nil, 0, 0)
  helpers.assertEqual(cadre.enfant_x, 0, "décalage horizontal du dessin nul")
  helpers.assertEqual(cadre.enfant_y, 0, "décalage vertical du dessin nul")
  local p = o.disposition.plateau
  for r = 1, o.def.lignes do
    for c = 1, o.def.colonnes do
      local centre = {
        x = p.x + cadre.decalage_x + (c - 0.5) * o.u,
        y = p.y + cadre.decalage_y + (r - 0.5) * o.u
      }
      local cm, rm
      do
        local _obj_0 = o:vers_case(centre.x, centre.y)
        cm, rm = _obj_0[1], _obj_0[2]
      end
      helpers.assertEqual(tostring(cm) .. "," .. tostring(rm), tostring(c) .. "," .. tostring(r), "centre de la case " .. tostring(c) .. "," .. tostring(r))
      local coin = {
        x = p.x + cadre.decalage_x + (c - 1) * o.u + 2,
        y = p.y + cadre.decalage_y + (r - 1) * o.u + 2
      }
      do
        local _obj_0 = o:vers_case(coin.x, coin.y)
        cm, rm = _obj_0[1], _obj_0[2]
      end
      helpers.assertEqual(tostring(cm) .. "," .. tostring(rm), tostring(c) .. "," .. tostring(r), "coin haut-gauche de la case " .. tostring(c) .. "," .. tostring(r))
    end
  end
end))
push(helpers.runTest("tap hors plateau et hors barre : ignoré", function()
  local o = construire()
  local avant = def.exporter()
  o:onTap(nil, {
    pos = {
      x = 1,
      y = 1
    }
  })
  helpers.assertEqual(def.exporter(), avant)
  return helpers.assertEqual(#o.historique.t, 0)
end))
push(helpers.runTest("taps bloqués pendant la réflexion de la machine", function()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  joueur = 2
  o.machine_reflechit = true
  local avant = def.exporter()
  local p = position_case(o, 2, 2)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  return helpers.assertEqual(def.exporter(), avant, "tap ignoré pendant la réflexion")
end))
push(helpers.runTest("tour machine : contrôleur créé, position_ia, puis réponse", function()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  joueur = 2
  o:jouer_coup_machine()
  helpers.assertTrue(o.machine_reflechit, "réflexion en cours")
  helpers.assertTrue(o.adversaire == dernier_adv, "contrôleur en place")
  helpers.assertTrue(dernier_adv.pos, "position_ia transmise")
  dernier_adv.rappel(1)
  helpers.assertFalse(o.machine_reflechit, "réflexion terminée")
  helpers.assertEqual(o.adversaire, nil, "contrôleur fermé")
  helpers.assertEqual(grille[1], 2, "coup appliqué")
  return helpers.assertEqual(#o.historique.t, 1, "instantané machine empilé")
end))
push(helpers.runTest("machine sans coup : ni historique empilé, ni tour relancé", function()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  joueur = 2
  local vrai_appliquer = def.appliquer_coup_machine
  local vrai_tour = o.tour
  local appele = false
  def.appliquer_coup_machine = function(coup, pos)
    appele = true
    if coup then
      grille[1] = 2
      joueur = 3 - joueur
    end
    return true
  end
  local tours = 0
  o.tour = function(self)
    tours = tours + 1
    return vrai_tour(self)
  end
  o:jouer_coup_machine()
  helpers.assertTrue(o.machine_reflechit, "réflexion en cours")
  dernier_adv.rappel(nil)
  def.appliquer_coup_machine = vrai_appliquer
  o.tour = vrai_tour
  helpers.assertTrue(appele, "def.appliquer_coup_machine appelé (message posé)")
  helpers.assertFalse(o.machine_reflechit, "réflexion terminée")
  helpers.assertEqual(o.adversaire, nil, "contrôleur fermé")
  helpers.assertEqual(#o.historique.t, 0, "rien n'est empilé dans l'historique")
  return helpers.assertEqual(tours, 0, "`tour` n'est pas relancé (pas de boucle)")
end))
push(helpers.runTest("annuler contre la machine : retire la paire", function()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  joueur = 1
  local p = position_case(o, 1, 1)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  dernier_adv.rappel(1)
  local n1 = o:coups_joues()
  helpers.assertTrue(n1 >= 1)
  o:annuler()
  helpers.assertEqual(o:coups_joues(), 0, "paire retirée")
  return helpers.assertEqual(#o.historique.t, 0)
end))
push(helpers.runTest("annuler pendant la réflexion : annule le calcul, retire le coup humain", function()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  joueur = 1
  local p = position_case(o, 1, 1)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  helpers.assertTrue(o.machine_reflechit, "machine en train de réfléchir")
  o:annuler()
  helpers.assertFalse(o.machine_reflechit, "réflexion annulée")
  helpers.assertEqual(o:coups_joues(), 0, "coup humain retiré")
  return helpers.assertTrue(dernier_adv.annule, "contrôleur annulé")
end))
push(helpers.runTest("annuler à deux joueurs : retire un coup", function()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local p = position_case(o, 1, 1)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  helpers.assertEqual(#o.historique.t, 1)
  o:annuler()
  helpers.assertEqual(#o.historique.t, 0)
  return helpers.assertEqual(o:coups_joues(), 0)
end))
push(helpers.runTest("nouvelle partie : confirmation d'abandon conservée", function()
  local o = construire()
  grille = {
    1,
    1,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d.modal, "ConfirmBox modale")
  helpers.assertEqual(d.text, "Abandonner la partie en cours ?")
  helpers.assertEqual(#faux.UIManager.affichages, 1, "rien d'autre avant confirmation")
  helpers.assertTrue(grille[1] == 1, "partie encore intacte")
  d.ok_callback()
  return helpers.assertEqual(grille[1], 0, "partie abandonnée puis remise à neuf")
end))
push(helpers.runTest("nouvelle partie : pas de confirmation si aucun coup", function()
  local o = construire()
  grille = {
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
  }
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  return helpers.assertEqual(#faux.UIManager.affichages, 0, "aucune fenêtre")
end))
local bouton
bouton = function(dialogue, texte)
  local _list_0 = dialogue.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == texte then
        return b
      end
    end
  end
  return nil
end
local dernier_dialogue
dernier_dialogue = function()
  return faux.UIManager.affichages[#faux.UIManager.affichages]
end
local ouvrir_reglages
ouvrir_reglages = function(o)
  faux.UIManager.affichages = { }
  o:action_bouton("reglages")
  local d = dernier_dialogue()
  helpers.assertTrue(d.modal, "dialogue Réglages modal")
  return d
end
dernier_dialogue = function()
  return faux.UIManager.affichages[#faux.UIManager.affichages]
end
push(helpers.runTest("réglages : « Un joueur » décoché par défaut, lignes conditionnelles", function()
  vider_unjoueur()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertEqual(d.buttons[1][1].text, "[ ] Un joueur", "case décochée en tête de liste")
  helpers.assertEqual(bouton(d, "[x] Un joueur"), nil)
  helpers.assertEqual(bouton(d, "Couleur : blancs"), nil, "pas de ligne couleur à deux joueurs")
  helpers.assertEqual(bouton(d, "Niveau : 5"), nil, "pas de ligne niveau à deux joueurs")
  helpers.assertTrue(bouton(d, "Délai de la machine : 0,3 s"), "ligne délai présente")
  bouton(d, "[ ] Un joueur").callback()
  local d2 = dernier_dialogue()
  helpers.assertEqual(d2.buttons[1][1].text, "[x] Un joueur", "état affiché après bascule")
  helpers.assertTrue(bouton(d2, "Couleur : blancs"), "ligne couleur contre la machine")
  helpers.assertTrue(bouton(d2, "Niveau : 5"), "ligne niveau contre la machine")
  return vider_unjoueur()
end))
local recu = nil
local reglages_extra_faux
reglages_extra_faux = function(base)
  recu = base
  return {
    {
      {
        text = "Komi : 7,5",
        callback = function()
          return nil
        end
      }
    },
    {
      {
        text = "[ ] Pierres mortes",
        callback = function()
          return nil
        end
      }
    }
  }
end
local verifier_reglages_extra
verifier_reglages_extra = function()
  vider_unjoueur()
  def.reglages_extra = reglages_extra_faux
  recu = nil
  local ok, err = pcall(function()
    local o = construire({
      machine = false,
      joueur = 1,
      niveau = 5
    })
    local d = ouvrir_reglages(o)
    helpers.assertEqual(recu, o, "le jeu recoit la base en argument")
    helpers.assertTrue(bouton(d, "Komi : 7,5"), "ligne propre au jeu presente")
    helpers.assertTrue(bouton(d, "[ ] Pierres mortes"), "les deux lignes propres")
    helpers.assertEqual(d.buttons[#d.buttons][1].text, "[ ] Pierres mortes", "les reglages propres viennent APRES les communs")
    return helpers.assertTrue(bouton(d, "Taille des icônes"), "les reglages communs restent")
  end)
  def.reglages_extra = nil
  local o2 = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local d2 = ouvrir_reglages(o2)
  helpers.assertEqual(bouton(d2, "Komi : 7,5"), nil, "aucune ligne propre sans def.reglages_extra")
  vider_unjoueur()
  if not ok then
    error(err)
  end
  return true
end
push(helpers.runTest("réglages : def.reglages_extra ajoute les lignes PROPRES au jeu", function()
  return verifier_reglages_extra()
end))
push(helpers.runTest("réglages : « Un joueur » absente quand machine_possible est faux", function()
  vider_unjoueur()
  def.machine_possible = false
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertEqual(bouton(d, "[ ] Un joueur"), nil, "aucune ligne « Un joueur »")
  helpers.assertTrue(bouton(d, "Mouvements possibles…"), "les autres réglages restent")
  def.machine_possible = true
  return vider_unjoueur()
end))
push(helpers.runTest("réglages : cocher « Un joueur » -> machine, camp du réglage, relance", function()
  vider_unjoueur()
  Reglages.sauver("fauxjeu", {
    couleur = "noirs"
  })
  reset()
  adv_crees = 0
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  bouton(d, "[ ] Un joueur").callback()
  helpers.assertEqual(o.config.machine, true, "config.machine positionné")
  helpers.assertEqual(o.config.joueur, 2, "l'humain prend les noirs")
  helpers.assertTrue(o.machine_reflechit, "la machine a été lancée (coup au trait adverse)")
  helpers.assertTrue(adv_crees > 0, "un contrôleur a été créé")
  local r = Reglages.charger("fauxjeu")
  helpers.assertEqual(r.un_joueur, true, "un_joueur persisté")
  local f = io.open(CSAV, "r")
  local ligne = f:read()
  f:close()
  helpers.assertTrue(ligne:match("^1 2"), "config de partie écrite avec la machine")
  return vider_unjoueur()
end))
push(helpers.runTest("réglages : décocher « Un joueur » -> machine coupée, réflexion annulée", function()
  vider_unjoueur()
  reset()
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  local adv = creer_adv()
  o.adversaire = adv
  o.machine_reflechit = true
  local d = ouvrir_reglages(o)
  helpers.assertEqual(d.buttons[1][1].text, "[x] Un joueur", "case cochée")
  bouton(d, "[x] Un joueur").callback()
  helpers.assertEqual(o.config.machine, false, "config.machine(positionné à faux)")
  helpers.assertEqual(o.machine_reflechit, false, "réflexion annulée")
  helpers.assertEqual(adv.annule, true, "l'adversaire a été annulé")
  local r = Reglages.charger("fauxjeu")
  helpers.assertEqual(r.un_joueur, false, "un_joueur persisté (false)")
  return vider_unjoueur()
end))
push(helpers.runTest("réglages : couleur — choix persisté, camps d'une partie inchangés", function()
  vider_unjoueur()
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertEqual(bouton(d, "Couleur : blancs").text, "Couleur : blancs")
  bouton(d, "Couleur : blancs").callback()
  local d2 = dernier_dialogue()
  helpers.assertTrue(d2.modal, "étape couleur modal")
  helpers.assertEqual(#d2.buttons, 3, "trois choix")
  helpers.assertEqual(d2.buttons[1][1].text, "Blancs")
  helpers.assertEqual(d2.buttons[2][1].text, "Noirs")
  helpers.assertEqual(d2.buttons[3][1].text, "Hasard")
  d2.buttons[2][1].callback()
  local d3 = dernier_dialogue()
  helpers.assertEqual(bouton(d3, "Couleur : noirs").text, "Couleur : noirs", "libellé à jour")
  helpers.assertEqual(o.config.joueur, 2, "les camps de la partie en cours ne bougent pas")
  helpers.assertEqual(Reglages.charger("fauxjeu").couleur, "noirs", "couleur persistée")
  return vider_unjoueur()
end))
push(helpers.runTest("réglages : niveau saisi au SpinWidget (1..10), persisté", function()
  vider_unjoueur()
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  bouton(d, "Niveau : 5").callback()
  local sw = dernier_dialogue()
  helpers.assertEqual(sw.title_text, "Niveau de difficulté")
  helpers.assertEqual(sw.value, 5, "valeur courante proposée")
  helpers.assertEqual(sw.value_min, 1)
  helpers.assertEqual(sw.value_max, 10)
  helpers.assertTrue(sw.modal, "SpinWidget modal")
  sw.value = 7
  sw.callback(sw)
  local d2 = dernier_dialogue()
  helpers.assertEqual(o.config.niveau, 7, "niveau appliqué")
  helpers.assertTrue(bouton(d2, "Niveau : 7"), "libellé à jour")
  helpers.assertEqual(Reglages.charger("fauxjeu").niveau, 7, "niveau persisté")
  bouton(d2, "Niveau : 7").callback()
  sw = dernier_dialogue()
  sw.value = 42
  sw.callback(sw)
  helpers.assertEqual(o.config.niveau, 10, "borne à 10")
  return vider_unjoueur()
end))
push(helpers.runTest("échelle Elo : SpinWidget 1350..2850 par pas de 50, libellé « Elo : 1800 »", function()
  vider_unjoueur_elo()
  local o = construire_elo()
  helpers.assertEqual(o.config.niveau, 1800, "défaut de l'échelle appliqué")
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "Elo : 1800"), "libellé du bouton avec le libellé de l'échelle")
  bouton(d, "Elo : 1800").callback()
  local sw = dernier_dialogue()
  helpers.assertEqual(sw.value, 1800, "valeur courante proposée")
  helpers.assertEqual(sw.value_min, 1350)
  helpers.assertEqual(sw.value_max, 2850)
  helpers.assertEqual(sw.value_step, 50)
  helpers.assertEqual(sw.value_hold_step, 100, "appui long = un pas double")
  sw.value = 2400
  sw.callback(sw)
  helpers.assertEqual(o.config.niveau, 2400, "niveau Elo appliqué")
  helpers.assertEqual(Reglages.charger("fauxelo").niveau, 2400, "niveau Elo persisté")
  local d2 = dernier_dialogue()
  helpers.assertTrue(bouton(d2, "Elo : 2400"), "libellé à jour")
  return vider_unjoueur_elo()
end))
push(helpers.runTest("échelle Elo : un niveau mémorisé 5 (ancienne échelle) retombe sur 1800", function()
  Reglages.sauver("fauxelo", {
    niveau = 5
  })
  local o = construire_elo({
    machine = true,
    joueur = 2
  })
  helpers.assertEqual(o.config.niveau, 1800, "5 hors échelle -> défaut de l'échelle")
  Reglages.sauver("fauxelo", {
    niveau = 1823
  })
  o = construire_elo({
    machine = true,
    joueur = 2
  })
  helpers.assertEqual(o.config.niveau, 1800, "arrondi au pas de 50")
  Reglages.sauver("fauxelo", {
    niveau = 2500
  })
  o = construire_elo({
    machine = true,
    joueur = 2
  })
  helpers.assertEqual(o.config.niveau, 2500, "valeur dans l'échelle conservée")
  return vider_unjoueur_elo()
end))
push(helpers.runTest("échelle Elo : en-tête d'archive « Machine (Elo 1800) »", function()
  vider_unjoueur_elo()
  local o = construire_elo()
  local e = o:entetes_partie()
  helpers.assertEqual(e.blancs, "Machine (Elo 1800)", "en-tête de la machine avec le libellé Elo")
  helpers.assertEqual(e.noirs, "Humain")
  o.config.niveau = 2400
  e = o:entetes_partie()
  helpers.assertEqual(e.blancs, "Machine (Elo 2400)")
  o.config.joueur = 1
  e = o:entetes_partie()
  helpers.assertEqual(e.noirs, "Machine (Elo 2400)", "en-tête suivant le camp de l'humain")
  return vider_unjoueur_elo()
end))
push(helpers.runTest("réglages : délai de la machine, bouton dédié (3 choix)", function()
  vider_unjoueur()
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  o.config.delai = 0.3
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "Délai de la machine : 0,3 s"), "libellé du délai")
  bouton(d, "Délai de la machine : 0,3 s").callback()
  local d2 = dernier_dialogue()
  helpers.assertTrue(d2.modal)
  helpers.assertEqual(#d2.buttons, 3, "les trois choix historiques")
  helpers.assertEqual(d2.buttons[1][1].text, "Reponse immediate")
  helpers.assertEqual(d2.buttons[2][1].text, "Reponse apres 0,3 s")
  helpers.assertEqual(d2.buttons[3][1].text, "Reponse apres 1 s")
  d2.buttons[3][1].callback()
  local d3 = dernier_dialogue()
  helpers.assertEqual(o.config.delai, 1, "délai appliqué")
  helpers.assertTrue(bouton(d3, "Délai de la machine : 1 s"), "libellé à jour")
  helpers.assertEqual(Reglages.charger("fauxjeu").delai, 1, "délai persisté")
  return vider_unjoueur()
end))
push(helpers.runTest("réglages : « Mouvements possibles… » contre la machine (un bouton)", function()
  store[Reglages.chemin("fauxjeu")].aide = nil
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:action_bouton("reglages")
  local d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  local entree = nil
  local _list_0 = d1.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == "Mouvements possibles…" then
        entree = b
      end
    end
  end
  helpers.assertTrue(entree, "entrée « Mouvements possibles… » présente")
  helpers.assertEqual(d1.buttons[1][1].text, "[x] Un joueur", "« Un joueur » en tête de liste")
  vider_unjoueur()
  entree.callback()
  local d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d2.modal, "étape modal")
  helpers.assertEqual(#d2.buttons, 1, "une seule ligne")
  helpers.assertEqual(#d2.buttons[1], 1, "un seul bouton contre la machine")
  helpers.assertEqual(d2.buttons[1][1].text, "Afficher mes mouvements possibles : non", "état initial")
  d2.buttons[1][1].callback()
  local d3 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(d3.buttons[1][1].text, "Afficher mes mouvements possibles : oui", "étape rouverte, état bascule")
  helpers.assertEqual(o.config.aide.j2, true, "config mise à jour côté joueur humain")
  local r = Reglages.charger("fauxjeu")
  helpers.assertEqual(r.aide.j2, true, "réglage persisté")
  local o2 = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  helpers.assertEqual(o2:ctx().aide, true, "repris au démarrage")
  o2.config.aide = {
    j1 = false,
    j2 = false
  }
  if store[Reglages.chemin("fauxjeu")] then
    store[Reglages.chemin("fauxjeu")].aide = nil
  end
end))
push(helpers.runTest("réglages : « Mouvements possibles… » à deux joueurs (deux boutons)", function()
  store[Reglages.chemin("fauxjeu")].aide = nil
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:action_bouton("reglages")
  local d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  local entree = nil
  local _list_0 = d1.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == "Mouvements possibles…" then
        entree = b
      end
    end
  end
  helpers.assertTrue(entree, "entrée présente")
  entree.callback()
  local d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(#d2.buttons, 2, "deux lignes")
  helpers.assertEqual(#d2.buttons[1], 1, "une ligne par camp")
  helpers.assertEqual(#d2.buttons[2], 1, "une ligne par camp")
  helpers.assertEqual(d2.buttons[1][1].text, "Blancs : non")
  helpers.assertEqual(d2.buttons[2][1].text, "Noirs : non")
  d2.buttons[1][1].callback()
  local d3 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(d3.buttons[1][1].text, "Blancs : oui", "les blancs activés")
  helpers.assertEqual(d3.buttons[2][1].text, "Noirs : non", "les noirs inchangés")
  helpers.assertEqual(o.config.aide.j1, true, "config mise à jour côté blancs")
  local r = Reglages.charger("fauxjeu")
  helpers.assertEqual(r.aide.j1, true, "réglage persisté (blancs)")
  helpers.assertEqual(r.aide.j2, false, "réglage persisté (noirs)")
  d3.buttons[2][1].callback()
  local d4 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(d4.buttons[1][1].text, "Blancs : oui", "les blancs toujours activés")
  helpers.assertEqual(d4.buttons[2][1].text, "Noirs : oui", "les noirs activés")
  local r2 = Reglages.charger("fauxjeu")
  helpers.assertEqual(r2.aide.j1, true)
  helpers.assertEqual(r2.aide.j2, true)
  store[Reglages.chemin("fauxjeu")].aide = nil
end))
push(helpers.runTest("sauvegarde config : format compatible (machine joueur niveau delai)", function()
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 8
  })
  o:sauver_config()
  local f = io.open(CSAV, "r")
  local ligne = f:read()
  f:close()
  local machine, j, niv = ligne:match("(%d+)%s+(%d+)%s+(%d+)")
  helpers.assertEqual(machine, "1")
  helpers.assertEqual(j, "2")
  return helpers.assertEqual(niv, "8")
end))
push(helpers.runTest("onCloseWidget : zones tactiles vidées, réflexion annulée", function()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  joueur = 2
  o:jouer_coup_machine()
  helpers.assertTrue(o.machine_reflechit)
  o:onCloseWidget()
  helpers.assertEqual(#o.ges_events, 0)
  helpers.assertFalse(o.machine_reflechit)
  return helpers.assertTrue(dernier_adv.ferme)
end))
push(helpers.runTest("orientation : plateau retourné pour le second joueur", function()
  def.orientation = function(cfg)
    return cfg.joueur == 2
  end
  local o = construire({
    machine = false,
    joueur = 2,
    niveau = 5
  })
  local p = o.disposition.plateau
  local c, r
  do
    local _obj_0 = o:vers_case(p.x + 0.5 * o.u, p.y + 0.5 * o.u)
    c, r = _obj_0[1], _obj_0[2]
  end
  helpers.assertEqual(c, def.colonnes, "colonne renversée aussi")
  helpers.assertEqual(r, def.lignes, "ligne renversée")
  local c2, r2
  do
    local _obj_0 = o:vers_case(p.x + o.disposition.plateau.w - 0.5 * o.u, p.y + p.h - 0.5 * o.u)
    c2, r2 = _obj_0[1], _obj_0[2]
  end
  helpers.assertEqual(c2, 1)
  helpers.assertEqual(r2, 1)
  def.orientation = nil
  local o2 = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertFalse(o2.orien)
  local c3, r3
  do
    local _obj_0 = o2:vers_case(o2.disposition.plateau.x + 0.5 * o2.u, o2.disposition.plateau.y + 0.5 * o2.u)
    c3, r3 = _obj_0[1], _obj_0[2]
  end
  return helpers.assertEqual(tostring(c3) .. "," .. tostring(r3), "1,1", "orientation fausse : coordonnées écran")
end))
push(helpers.runTest("orientation : rotation 180° sur 10x10 (parité conservée)", function()
  local def10 = {
    nom = "fauxjeu10",
    titre = "Faux jeu 10x10",
    colonnes = 10,
    lignes = 10,
    taille_min_icone = 40,
    machine_possible = false,
    orientation = function(cfg)
      return cfg.joueur == 2
    end,
    nouvelle_partie_humaine = function()
      return true
    end,
    exporter = function()
      return "0"
    end,
    importer = function(s)
      return true
    end,
    est_finie = function()
      return false
    end,
    coups_joues = function()
      return 0
    end,
    dessiner = function(bb, u, ctx)
      return true
    end,
    tap = function(x, y)
      return true
    end,
    texte_statut = function()
      return {
        "statut"
      }
    end,
    cote_humain = function(cfg)
      return true
    end,
    a_la_machine = function(cfg)
      return false
    end,
    position_ia = function()
      return {
        coup = 1
      }
    end,
    appliquer_coup_machine = function(coup, pos)
      return true
    end
  }
  local Plateau10 = Bg.BasePlateau.etendre(def10)
  local o = Plateau10:new({
    parent = nil
  })
  o:appliquer_config({
    machine = false,
    joueur = 2,
    niveau = 5
  }, true)
  helpers.assertTrue(o.orien, "plateau retourné")
  local p = o.disposition.plateau
  for r = 1, 10 do
    for c = 1, 10 do
      local cm, rm
      do
        local _obj_0 = o:vers_case(p.x + (c - 0.5) * o.u, p.y + (r - 0.5) * o.u)
        cm, rm = _obj_0[1], _obj_0[2]
      end
      helpers.assertEqual(tostring(cm) .. "," .. tostring(rm), tostring(11 - c) .. "," .. tostring(11 - r), "rotation 180° de la case écran " .. tostring(c) .. "," .. tostring(r) .. " -> " .. tostring(cm) .. "," .. tostring(rm))
      helpers.assertEqual((c + r) % 2, (cm + rm) % 2, "parité des cases sombres conservée")
    end
  end
end))
push(helpers.runTest("statut : ajoute la ligne de def.noter_dernier! quand elle est fournie", function()
  local o = construire()
  def.noter_dernier = function()
    return "Dernier coup : e2e4"
  end
  local lignes = { }
  for l in (o:statut()):gmatch("[^\n]+") do
    lignes[#lignes + 1] = l
  end
  helpers.assertEqual(#lignes, 2, "texte_statut + dernier coup")
  helpers.assertEqual(lignes[1], "statut " .. tostring(joueur))
  helpers.assertEqual(lignes[2], "Dernier coup : e2e4", "ligne du dernier coup en dernier")
  o.machine_reflechit = true
  local s = o:statut()
  helpers.assertTrue((s:match("Dernier coup : e2e4\nLa machine réfléchit…$")), "ordre des lignes : " .. tostring(s))
  o.machine_reflechit = false
  def.noter_dernier = nil
end))
push(helpers.runTest("statut : sans noter_dernier (ou texte vide), inchangé", function()
  local o = construire()
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "aucune ligne ajoutée")
  def.noter_dernier = function()
    return ""
  end
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "texte vide : aucune ligne ajoutée")
  def.noter_dernier = nil
end))
push(helpers.runTest("annuler contre la machine : le journal revient à l'état d'avant", function()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  local journal = { }
  local vrai_exporter = def.exporter
  local vrai_importer = def.importer
  def.exporter = function()
    local j = { }
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      j[#j + 1] = c
    end
    return table.concat({
      tostring(joueur),
      table.concat(grille, ""),
      table.concat(j, "|")
    }, ":")
  end
  def.importer = function(s)
    vrai_importer((s:gsub("|.*$", "")))
    journal = { }
    for c in ((s:match("|([^|]*)$")) or ""):gmatch("[^|]+") do
      journal[#journal + 1] = c
    end
    return true
  end
  joueur = 1
  local p = position_case(o, 1, 1)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  journal[#journal + 1] = "c1"
  dernier_adv.rappel(1)
  journal[#journal + 1] = "c1m"
  helpers.assertEqual(#journal, 2, "deux coups journalisés")
  o:annuler()
  helpers.assertEqual(#journal, 0, "journal exactement revenu à l'état d'avant")
  def.exporter = vrai_exporter
  def.importer = vrai_importer
end))
push(helpers.runTest("appui long : affiche le nom du bouton", function()
  local o = construire()
  faux.UIManager.affichages = { }
  local b = o.barre.boutons[1].rect
  o:onHold(nil, {
    pos = {
      x = b.x + 1,
      y = b.y + 1
    }
  })
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(d.text, o.barre.boutons[1].nom)
  return helpers.assertTrue(d.modal)
end))
push(helpers.runTest("appui long sur le plateau : def.appui_long recoit la case moteur", function()
  local o = construire()
  recu = { }
  def.appui_long = function(c, r)
    recu[#recu + 1] = {
      c = c,
      r = r
    }
  end
  faux.UIManager.affichages = { }
  local p = position_case(o, 2, 3)
  o:onHold(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  helpers.assertEqual(#recu, 1, "un appel du crochet")
  helpers.assertEqual(recu[1].c, 2, "colonne moteur")
  helpers.assertEqual(recu[1].r, 3, "rangee moteur")
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue de bouton")
  local b = o.barre.boutons[1].rect
  o:onHold(nil, {
    pos = {
      x = b.x + 1,
      y = b.y + 1
    }
  })
  helpers.assertEqual(#recu, 1, "le crochet ne recoit pas les appuis sur la barre")
  def.appui_long = nil
end))
push(helpers.runTest("appui long sur le plateau : sans def.appui_long, rien ne se passe", function()
  local o = construire()
  helpers.assertEqual(def.appui_long, nil, "le faux jeu ne fournit pas le crochet")
  faux.UIManager.affichages = { }
  local p = position_case(o, 2, 2)
  local ok = pcall(function()
    return o:onHold(nil, {
      pos = {
        x = p.x,
        y = p.y
      }
    })
  end)
  helpers.assertTrue(ok, "appui long sur le plateau sans crochet : aucune erreur")
  return helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue")
end))
push(helpers.runTest("appui long sur le plateau : hors plateau, le crochet n'est pas appele", function()
  local o = construire()
  local appels = 0
  def.appui_long = function()
    appels = appels + 1
  end
  local p = o.disposition.plateau
  local ok = pcall(function()
    return o:onHold(nil, {
      pos = {
        x = p.x - 5,
        y = p.y - 5
      }
    })
  end)
  def.appui_long = nil
  helpers.assertTrue(ok, "aucune erreur hors du plateau")
  return helpers.assertEqual(appels, 0, "aucun appel hors du plateau")
end))
push(helpers.runTest("fichiers de partie/config surchargés (compat. sauvegardes)", function()
  def.fichier_partie = "fauxjeu_machine.sav"
  def.fichier_config = "fauxjeu_conf.sav"
  local o = construire()
  helpers.assertEqual(o.partie_sav:sub(-19), "fauxjeu_machine.sav", "fichier de partie surchargé")
  helpers.assertEqual(o.config_sav:sub(-16), "fauxjeu_conf.sav", "fichier de config surchargé")
  def.fichier_partie = nil
  def.fichier_config = nil
end))
push(helpers.runTest("config_partie : prime sur <nom>_config.sav en reprise", function()
  local f = io.open(SAV, "w")
  f:write("2:100000000")
  f:close()
  def.config_partie = function()
    return {
      machine = true,
      joueur = 2,
      niveau = 9
    }
  end
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.def = def
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  o.historique = Historique.nouveau()
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = function(self, cfg, reset)
    self._recu = {
      cfg = cfg,
      reset = reset
    }
  end
  o:demarrer_ouverture()
  helpers.assertEqual(o._recu.reset, false, "reprise sans reset")
  helpers.assertTrue(o._recu.cfg.machine, "machine reprise du fichier de partie")
  helpers.assertEqual(o._recu.cfg.joueur, 2, "couleur reprise du fichier de partie")
  helpers.assertEqual(o._recu.cfg.niveau, 9, "niveau repris du fichier de partie")
  def.config_partie = nil
  return os.remove(SAV)
end))
push(helpers.runTest("def._base : l'instance courante est exposée au def", function()
  local o = construire()
  helpers.assertTrue(def._base == o, "def._base pointe le plateau courant")
  return helpers.assertTrue((function()
    local _base_0 = def._base
    local _fn_0 = _base_0.jouer_humain
    return function(...)
      return _fn_0(_base_0, ...)
    end
  end)(), "jouer_humain accessible depuis le def")
end))
push(helpers.runTest("charger_config : ancien format multi-lignes", function()
  local f = io.open(CSAV, "w")
  f:write("machine 1\njoueur 2\nniveau 6\n")
  f:close()
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.config_sav = CSAV
  o:charger_config()
  helpers.assertEqual(o.config.machine, true, "machine reprise")
  helpers.assertEqual(o.config.joueur, 2, "joueur repris")
  helpers.assertEqual(o.config.niveau, 6, "niveau repris")
  return os.remove(CSAV)
end))
push(helpers.runTest("ecrire_config : le format propre au jeu est utilisé", function()
  def.ecrire_config = function(chemin, config)
    local f = io.open(chemin, "w")
    f:write("perso " .. tostring(config.joueur) .. "\n")
    f:close()
    return true
  end
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.def = def
  o.config_sav = CSAV
  o.config = {
    machine = false,
    joueur = 3,
    niveau = 5,
    delai = 0.3
  }
  o:sauver_config()
  local f = io.open(CSAV, "r")
  local ligne = f:read()
  f:close()
  helpers.assertEqual(ligne, "perso 3", "format du jeu respecté")
  def.ecrire_config = nil
  return os.remove(CSAV)
end))
push(helpers.runTest("extra : routé vers def.action_extra (nom, base)", function()
  recu = nil
  def.boutons_extra = {
    {
      icone = "check",
      nom = "Terminer",
      actif = true
    }
  }
  def.action_extra = function(nom, base)
    recu = {
      nom = nom,
      base = base
    }
  end
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(#o.barre.boutons, 7, "extra présent dans la barre")
  local b = o.barre.boutons[7]
  helpers.assertEqual(b.nom, "Terminer")
  o:onTap(nil, {
    pos = {
      x = b.rect.x + 1,
      y = b.rect.y + 1
    }
  })
  helpers.assertTrue(recu, "action_extra appelé")
  helpers.assertEqual(recu.nom, "Terminer", "nom transmis")
  helpers.assertTrue(recu.base == o, "base (plateau) transmise")
  def.boutons_extra = nil
  def.action_extra = nil
end))
push(helpers.runTest("jouer_humain + extra_actif : instantané, maj du bouton extra", function()
  local vrai_extra = false
  def.boutons_extra = {
    {
      icone = "check",
      nom = "Terminer",
      actif = false
    }
  }
  def.extra_actif = function(nom)
    return nom == "Terminer" and vrai_extra
  end
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertFalse(o.barre.boutons[7].actif, "extra inactif au départ")
  vrai_extra = true
  o:jouer_humain(function()
    grille[1] = 1
    return true
  end)
  helpers.assertEqual(#o.historique.t, 1, "instantané empilé par jouer_humain")
  helpers.assertTrue(o.barre.boutons[7].actif, "extra actif après _maj_barre")
  def.boutons_extra = nil
  def.extra_actif = nil
end))
push(helpers.runTest("attacher : appelé à l'init avec l'instance", function()
  recu = nil
  def.attacher = function(p)
    recu = p
  end
  local o = construire()
  helpers.assertTrue(recu == o, "attacher reçoit le plateau")
  def.attacher = nil
end))
push(helpers.runTest("avant_fermeture : appelé une fois à la fermeture", function()
  local n = 0
  def.avant_fermeture = function(p)
    n = n + 1
  end
  local o = construire()
  o:onCloseWidget()
  helpers.assertEqual(n, 1, "avant_fermeture appelé")
  def.avant_fermeture = nil
end))
push(helpers.runTest("config_lire / config_ecrire : format propre au jeu", function()
  recu = nil
  def.config_lire = function(p)
    p.config = {
      machine = true,
      joueur = 2,
      niveau = 7,
      delai = 0.3
    }
  end
  def.config_ecrire = function(p)
    recu = p.config
  end
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.config_sav = CSAV
  o:charger_config()
  helpers.assertEqual(o.config.machine, true, "config lue par le jeu")
  helpers.assertEqual(o.config.joueur, 2)
  o:sauver_config()
  helpers.assertTrue(recu == o.config, "config écrite par le jeu")
  def.config_lire = nil
  def.config_ecrire = nil
end))
push(helpers.runTest("boutons_extra fonction : rafraichir_barre suit l'état", function()
  local etat = false
  def.boutons_extra = function(p)
    return {
      {
        icone = etat and "close" or "check",
        nom = "Bascule",
        actif = true
      }
    }
  end
  local o = construire()
  helpers.assertEqual(#o.barre.boutons, 7, "un extra")
  helpers.assertEqual(o.barre.boutons[7].icone, "check", "icône initiale")
  etat = true
  o:rafraichir_barre()
  helpers.assertEqual(o.barre.boutons[7].icone, "close", "icône après bascule")
  helpers.assertEqual(#o.ges_events.Tap, 1 + 7, "zones tactiles reconstruites")
  def.boutons_extra = nil
end))
push(helpers.runTest("nouvelle_partie_humaine reçoit la config", function()
  recu = nil
  local original = def.nouvelle_partie_humaine
  def.nouvelle_partie_humaine = function(cfg)
    recu = cfg, reset()
  end
  local o = construire({
    machine = true,
    joueur = 2,
    niveau = 6
  })
  helpers.assertTrue(recu ~= nil, "config transmise")
  helpers.assertEqual(recu.machine, true)
  helpers.assertEqual(recu.joueur, 2)
  helpers.assertEqual(recu.niveau, 6)
  def.nouvelle_partie_humaine = original
end))
push(helpers.runTest("appliquer_config (reset) : la partie est sauvegardée", function()
  local sauv = false
  local save_orig = def.sauver_sauvegarde
  def.sauver_sauvegarde = function()
    sauv = true
  end
  local o = construire()
  helpers.assertTrue(sauv, "partie sauvegardée après la (re)configuration")
  def.sauver_sauvegarde = save_orig
end))
push(helpers.runTest("extra : rappel déclenché puis redessin et sauvegarde", function()
  local extra_appele = false
  local redessine = false
  local sauve = false
  local ole = {
    boutons = {
      {
        nom = "Extra",
        action = "extra",
        actif = true,
        rappel = function()
          extra_appele = true
        end,
        rect = {
          x = 0,
          y = 0,
          w = 40,
          h = 40
        }
      }
    }
  }
  local o = setmetatable({ }, {
    __index = Plateau
  })
  o.barre = ole
  o.redessiner = function()
    redessine = true
  end
  o.sauver = function()
    sauve = true
  end
  o:onTap(nil, {
    pos = {
      x = 5,
      y = 5
    }
  })
  helpers.assertTrue(extra_appele, "rappel déclenché")
  helpers.assertTrue(sauve, "état sauvegardé après l'extra")
  return helpers.assertTrue(redessine, "plateau redessiné après l'extra")
end))
push(helpers.runTest("regles : action « regles » ouvre un TextViewer modal (titre + texte)", function()
  local o = construire()
  faux.UIManager.affichages = { }
  o:action_bouton("regles")
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d, "un widget affiché")
  helpers.assertTrue(d.modal, "viewer modal (au-dessus du plateau)")
  helpers.assertEqual(d.title, "Règles fauxjeu")
  return helpers.assertEqual(d.text, "Texte fauxjeu")
end))
push(helpers.runTest("regles : nom inconnu -> InfoMessage « Règles indisponibles » modale", function()
  local o = construire()
  faux.UIManager.affichages = { }
  local nom = def.nom
  def.nom = "inconnu"
  o:action_bouton("regles")
  def.nom = nom
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d, "un widget affiché")
  helpers.assertTrue(d.modal, "InfoMessage modale")
  return helpers.assertEqual(d.text, "Règles indisponibles")
end))
push(helpers.runTest("regles : bg_regles absent -> InfoMessage (pas de plantage)", function()
  local o = construire()
  faux.UIManager.affichages = { }
  local sauve = package.loaded["bg_regles"]
  package.loaded["bg_regles"] = nil
  o:action_bouton("regles")
  package.loaded["bg_regles"] = sauve
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d, "un widget affiché")
  helpers.assertTrue(d.modal, "InfoMessage modale")
  helpers.assertEqual(d.text, "Règles indisponibles")
  local noms
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = o.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      _accum_0[_len_0] = b.nom
      _len_0 = _len_0 + 1
    end
    noms = _accum_0
  end
  local i_regles = nil
  local i_quitter = nil
  for i, n in ipairs(noms) do
    if n == "Règles" then
      i_regles = i
    end
    if n == "Quitter" then
      i_quitter = i
    end
  end
  return helpers.assertTrue(i_regles and i_regles < i_quitter, "Règles avant Quitter")
end))
local vider_icones
vider_icones = function()
  Reglages.sauver("fauxjeu", { })
  store[Reglages.chemin("fauxjeu")].icones = nil
end
push(helpers.runTest("taille max : defaut Screen:scaleBySize(64) -> 64 en test", function()
  vider_icones()
  local o = construire()
  helpers.assertEqual(o.taille_max_icone, 64)
  return helpers.assertTrue(o.barre.boutons[1].rect.w <= 64, "icône plafonnée")
end))
push(helpers.runTest("taille max : surcharge par def.taille_max_icone", function()
  vider_icones()
  def.taille_max_icone = 100
  local o = construire()
  helpers.assertEqual(o.taille_max_icone, 100)
  helpers.assertTrue(o.barre.boutons[1].rect.w <= 100, "plafond du jeu appliqué")
  def.taille_max_icone = nil
end))
push(helpers.runTest("réglage : entrée « Taille des icônes », applique et mémorise", function()
  vider_icones()
  local o = construire()
  faux.UIManager.affichages = { }
  o:action_bouton("reglages")
  local d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  local entree = nil
  local _list_0 = d1.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == "Taille des icônes" then
        entree = b
      end
    end
  end
  helpers.assertTrue(entree, "entrée Taille des icônes présente")
  entree.callback()
  local d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d2.modal, "dialogue icônes modal")
  local petite, moyenne, grande = nil, nil, nil
  local _list_1 = d2.buttons
  for _index_0 = 1, #_list_1 do
    local ligne = _list_1[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text:match("petite") then
        petite = b
      end
      if b.text:match("moyenne") then
        moyenne = b
      end
      if b.text:match("grande") then
        grande = b
      end
    end
  end
  helpers.assertTrue(petite and moyenne and grande, "trois choix 48/64/88")
  petite.callback()
  helpers.assertEqual(o.taille_max_icone, 48, "appliqué tout de suite")
  helpers.assertTrue(o.barre.boutons[1].rect.w <= 48, "barre redimensionnée")
  local s = Reglages.ouvrir("fauxjeu")
  helpers.assertEqual(s:readSetting("icones"), 48, "réglage mémorisé")
  local o2 = construire()
  helpers.assertEqual(o2.taille_max_icone, 48, "réglage relu à la construction")
  return vider_icones()
end))
local vider_aide
vider_aide = function()
  store[Reglages.chemin("fauxjeu")].aide = nil
end
push(helpers.runTest("ctx.aide : défaut désactivé (contre machine et à deux joueurs)", function()
  vider_aide()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(o:ctx().aide, false, "deux joueurs, sans réglage")
  o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  return helpers.assertEqual(o:ctx().aide, false, "contre machine, sans réglage")
end))
push(helpers.runTest("ctx.aide : contre la machine, l'option du joueur humain", function()
  vider_aide()
  Reglages.sauver("fauxjeu", {
    aide = {
      j1 = true,
      j2 = false
    }
  })
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(o:ctx().aide, true, "humain joueur 1, aide activée")
  o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  helpers.assertEqual(o:ctx().aide, false, "humain joueur 2, aide désactivée")
  Reglages.sauver("fauxjeu", {
    aide = {
      j1 = false,
      j2 = true
    }
  })
  o = construire({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  helpers.assertEqual(o:ctx().aide, true, "humain joueur 2, aide activée")
  return vider_aide()
end))
push(helpers.runTest("ctx.aide : à deux joueurs, l'option du joueur AU TRAIT", function()
  vider_aide()
  Reglages.sauver("fauxjeu", {
    aide = {
      j1 = true,
      j2 = false
    }
  })
  def.joueur_au_trait = function()
    return joueur
  end
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  reset()
  helpers.assertEqual(o:ctx().aide, true, "aux blancs (trait 1), aide activée")
  joueur = 2
  helpers.assertEqual(o:ctx().aide, false, "aux noirs (trait 2), aide désactivée")
  def.joueur_au_trait = nil
  reset()
  return vider_aide()
end))
push(helpers.runTest("ctx.aide : défaut du joueur au trait quand le jeu ne le fournit pas", function()
  vider_aide()
  Reglages.sauver("fauxjeu", {
    aide = {
      j1 = false,
      j2 = true
    }
  })
  local o = construire({
    machine = false,
    joueur = 2,
    niveau = 5
  })
  helpers.assertEqual(o:ctx().aide, true, "sans def.joueur_au_trait, config.joueur")
  o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(o:ctx().aide, false, "idem pour le joueur 1")
  return vider_aide()
end))
push(helpers.runTest("ctx.pieces_tournees : trait, machine, orientation, joueur_haut", function()
  def.joueur_au_trait = function()
    return joueur
  end
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  reset()
  helpers.assertEqual(o:ctx().pieces_tournees, false, "trait 1 (en bas) : droites")
  joueur = 2
  helpers.assertEqual(o:ctx().pieces_tournees, true, "trait 2 (en haut) : tournees")
  o.orien = true
  helpers.assertEqual(o:ctx().pieces_tournees, false, "retourne : 2 en bas")
  joueur = 1
  helpers.assertEqual(o:ctx().pieces_tournees, true, "retourne : 1 en haut")
  o.orien = false
  def.joueur_haut = 1
  helpers.assertEqual(o:ctx().pieces_tournees, true, "def.joueur_haut = 1")
  def.joueur_haut = nil
  joueur = 2
  o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(o:ctx().pieces_tournees, false, "contre la machine : jamais")
  def.joueur_au_trait = nil
  return reset()
end))
push(helpers.runTest("ctx.aide : préservée par appliquer_config (nouvelle partie)", function()
  vider_aide()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  o.config.aide = {
    j1 = false,
    j2 = true
  }
  o:appliquer_config({
    machine = true,
    joueur = 2,
    niveau = 5
  }, true)
  helpers.assertEqual(o:ctx().aide, true, "l'option du joueur 2 est conservée")
  o.config.aide = {
    j1 = false,
    j2 = false
  }
  return vider_aide()
end))
push(helpers.runTest("barre : bouton « Parties » ajouté par la base, action propre", function()
  vider_unjoueur()
  local parties_recu = 0
  local faux_extra = 0
  def.action_extra = function(nom, base)
    faux_extra = faux_extra + 1
    local vrai = 0
  end
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local noms = { }
  local _list_0 = o.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    noms[#noms + 1] = b.nom
  end
  local i_parties = nil
  for i, n in ipairs(noms) do
    if n == "Parties" then
      i_parties = i
    end
  end
  helpers.assertTrue(i_parties ~= nil, "bouton « Parties » dans la barre")
  helpers.assertEqual(noms[6], "Parties", "après les 5 boutons standards")
  local b = o.barre.boutons[6]
  helpers.assertEqual(b.action, "parties", "action propre, pas « extra »")
  helpers.assertEqual(b.icone, "appbar.menu", "icône stock")
  helpers.assertTrue(b.actif, "toujours actif")
  o:onTap(nil, {
    pos = {
      x = b.rect.x + 1,
      y = b.rect.y + 1
    }
  })
  helpers.assertEqual(faux_extra, 0, "def.action_extra non appelé")
  def.action_extra = nil
  return vider_unjoueur()
end))
push(helpers.runTest("barre : le tap sur « Parties » ouvre la liste des archives", function()
  vider_unjoueur()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:action_bouton("parties")
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d.modal, "liste modale")
  local labels = { }
  local _list_0 = d.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      labels[#labels + 1] = b.text
    end
  end
  local archiver = nil
  for _index_0 = 1, #labels do
    local l = labels[_index_0]
    if l:find("Archiver la partie en cours", 1, true) then
      archiver = l
    end
  end
  helpers.assertTrue(archiver ~= nil, "entrée d'archivage")
  return vider_unjoueur()
end))
push(helpers.runTest("taille d'écran : un second plateau suit la nouvelle orientation", function()
  faux.fixer_taille(600, 800)
  local o = construire()
  helpers.assertEqual(o.width, 600, "largeur de l'écran lue à la construction")
  helpers.assertEqual(o.height, 800, "hauteur de l'écran lue à la construction")
  local p1 = o.disposition.plateau
  faux.fixer_taille(1000, 500)
  local o2 = construire()
  helpers.assertEqual(o2.width, 1000, "nouvelle largeur lue")
  helpers.assertEqual(o2.height, 500, "nouvelle hauteur lue")
  helpers.assertNotEqual(o2.disposition.plateau.w, p1.w, "le plateau suit la nouvelle largeur")
  helpers.assertNotEqual(o2.disposition.plateau.u, p1.u, "la taille de case change")
  helpers.assertEqual(o2.disposition.plateau.w, o2.disposition.plateau.u * o2.def.colonnes, "plateau cohérent avec la nouvelle case")
  local _list_0 = o2.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    helpers.assertTrue(b.rect.x < 1000 and b.rect.y < 500, "bouton " .. tostring(b.nom) .. " dans le nouvel écran")
  end
  return faux.fixer_taille(600, 800)
end))
push(helpers.runTest("onSetRotationMode : le plateau déjà ouvert recalcule sa disposition", function()
  faux.fixer_taille(600, 800)
  local o = construire()
  local avant = o.disposition.plateau
  faux.fixer_taille(1000, 500)
  dessine_appels = 0
  o:onSetRotationMode(1)
  helpers.assertEqual(o.width, 1000, "largeur relue sur l'événement")
  helpers.assertEqual(o.height, 500, "hauteur relue sur l'événement")
  helpers.assertNotEqual(o.disposition.plateau.w, avant.w, "disposition recalculée")
  helpers.assertEqual(o.bb:getWidth(), o.disposition.plateau.w, "tampon redimensionné")
  helpers.assertEqual(o.ges_events.Tap[1].range.w, o.disposition.plateau.w, "zone tactile du plateau redimensionnée")
  helpers.assertTrue(dessine_appels > 0, "plateau redessiné")
  return faux.fixer_taille(600, 800)
end))
local journal = { }
local rejoues = 0
local SAVF = "./tests/tmp/fauxfond.sav"
local CSAVF = "./tests/tmp/fauxfond_config.sav"
local restaurer
restaurer = function(s)
  local j, cells, moves = s:match("^(%d+):(%d*):?(.*)$")
  joueur = tonumber(j)
  for i = 1, 9 do
    grille[i] = tonumber(cells:sub(i, i))
  end
  journal = { }
  for c in (moves or ""):gmatch("[^|]+") do
    journal[#journal + 1] = c
  end
  return true
end
local def_fond = {
  nom = "fauxfond",
  titre = "Faux fond",
  colonnes = 3,
  lignes = 3,
  taille_min_icone = 40,
  machine_possible = true,
  nouvelle_partie_humaine = function()
    return reset()
  end,
  charger_sauvegarde = function()
    local f = io.open(SAVF, "r")
    if not (f) then
      return false
    end
    restaurer(f:read("*a"))
    f:close()
    return true
  end,
  exporter = function()
    return tostring(joueur) .. ":" .. tostring(table.concat(grille, '')) .. ":" .. tostring(table.concat(journal, '|'))
  end,
  importer = function(s)
    return restaurer(s)
  end,
  est_finie = function()
    return false
  end,
  coups_joues = function()
    return #journal
  end,
  dessiner = function(bb, u, ctx)
    dessine_appels = dessine_appels + 1
  end,
  tap = function(x, y)
    local i = (y - 1) * 3 + x
    if grille[i] ~= 0 then
      return false
    end
    grille[i] = 1
    joueur = 3 - joueur
    journal[#journal + 1] = "c" .. tostring(i)
    return true
  end,
  texte_statut = function()
    return {
      "statut " .. tostring(joueur)
    }
  end,
  cote_humain = function(cfg)
    return joueur == cfg.joueur
  end,
  a_la_machine = function(cfg)
    return cfg.machine and joueur == (3 - cfg.joueur)
  end,
  position_ia = function()
    return {
      coup = 1
    }
  end,
  appliquer_coup_machine = function(coup, pos)
    grille[1] = 2
    journal[#journal + 1] = "m1"
    joueur = 3 - joueur
    return true
  end,
  controleur = function(niveau, delai)
    return creer_adv()
  end,
  coups = function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end,
  rejouer = function(liste)
    rejoues = rejoues + 1
    return true
  end
}
local PlateauFond = Bg.BasePlateau.etendre(def_fond)
SAVF = "./tests/tmp/fauxfond.sav"
CSAVF = "./tests/tmp/fauxfond_config.sav"
local raz_fond
raz_fond = function()
  reset()
  journal = { }
  rejoues = 0
  demandes_eval = { }
end
local poser_analyse_fond
poser_analyse_fond = function(v)
  local _update_0 = Reglages.chemin("fauxfond")
  store[_update_0] = store[_update_0] or { }
  store[Reglages.chemin("fauxfond")].analyse_fond = v
end
local vider_analyse_fond
vider_analyse_fond = function()
  return poser_analyse_fond(nil)
end
local construire_fond
construire_fond = function(config)
  os.remove(SAVF)
  os.remove(CSAVF)
  raz_fond()
  local o = PlateauFond:new({
    parent = nil
  })
  o:appliquer_config((config or {
    machine = false,
    joueur = 1,
    niveau = 5
  }), true)
  return o
end
local nb_entrees
nb_entrees = function(fond)
  local n = 0
  for k in pairs(fond.entrees) do
    n = n + 1
  end
  return n
end
local nb_cles
nb_cles = function(t)
  local n = 0
  for k in pairs(t) do
    n = n + 1
  end
  return n
end
local jouer_trois
jouer_trois = function(o)
  for c = 1, 3 do
    local p = position_case(o, c, 1)
    o:onTap(nil, {
      pos = {
        x = p.x,
        y = p.y
      }
    })
  end
  return o
end
local pomper
pomper = function(tours)
  if tours == nil then
    tours = 200
  end
  local n = 0
  while n < tours and #faux.UIManager.planifies > 0 do
    local taches = faux.UIManager.planifies
    faux.UIManager.planifies = { }
    for _index_0 = 1, #taches do
      local t = taches[_index_0]
      t()
    end
    n = n + 1
  end
  return n
end
push(helpers.runTest("fond : 3 coups -> 4 positions enregistrées et évaluées", function()
  vider_analyse_fond()
  local o = construire_fond()
  helpers.assertTrue(o.fond ~= nil, "Fond créé (def.coups présent)")
  helpers.assertEqual(nb_entrees(o.fond), 1, "position 0 enregistrée à l'ouverture")
  pomper()
  helpers.assertEqual(#demandes_eval, 1, "la position initiale est évaluée")
  jouer_trois(o)
  helpers.assertEqual(#journal, 3, "trois coups au journal")
  helpers.assertEqual(nb_entrees(o.fond), 4, "positions 0, 1, 2 et 3 enregistrées")
  pomper()
  local r = o.fond:evals_pour(journal)
  helpers.assertTrue(r.complet, "les 4 positions ont une évaluation")
  helpers.assertEqual(#r.evals, 4, "4 évaluations")
  helpers.assertEqual(#demandes_eval, 4, "4 demandes à l'évaluateur")
  for i = 1, 4 do
    helpers.assertEqual(demandes_eval[i].k, i - 1, "demande " .. tostring(i) .. " : position k = " .. tostring(i - 1))
    helpers.assertEqual(#demandes_eval[i].coups, i - 1, "demande " .. tostring(i) .. " : préfixe de " .. tostring(i - 1) .. " coups")
  end
  helpers.assertEqual(rejoues, 0, "def.rejouer n'est jamais appelé")
  return vider_analyse_fond()
end))
push(helpers.runTest("fond : réglage désactivé -> aucune évaluation, puis rattrapage", function()
  poser_analyse_fond(false)
  local o = construire_fond()
  jouer_trois(o)
  helpers.assertEqual(nb_entrees(o.fond), 4, "les positions sont malgré tout enregistrées")
  pomper(2)
  local r = o.fond:evals_pour(journal)
  helpers.assertFalse(r.complet, "réglage inactif : rien n'est évalué")
  helpers.assertEqual(#r.evals, 0, "aucune évaluation disponible")
  helpers.assertEqual(#demandes_eval, 0, "aucune demande à l'évaluateur")
  vider_analyse_fond()
  pomper()
  helpers.assertEqual(#demandes_eval, 4, "les 4 positions manquantes sont évaluées")
  r = o.fond:evals_pour(journal)
  helpers.assertTrue(r.complet, "rattrapage complet")
  return vider_analyse_fond()
end))
push(helpers.runTest("fond : ouverture d'une partie reprise -> position courante enregistrée", function()
  os.remove(CSAVF)
  raz_fond()
  local f = io.open(SAVF, "w")
  f:write("1:100000000:c1|c2")
  f:close()
  local o = PlateauFond:new({
    parent = nil
  })
  helpers.assertEqual(#journal, 2, "partie reprise à deux coups")
  helpers.assertEqual(nb_entrees(o.fond), 1, "une seule position enregistrée (la courante)")
  pomper()
  local derniere = demandes_eval[#demandes_eval]
  helpers.assertEqual(derniere.k, 2, "la position évaluée est celle des deux coups joués")
  local r = o.fond:evals_pour(journal)
  helpers.assertEqual(nb_cles(r.evals), 1, "seule la position courante est évaluée")
  helpers.assertFalse(r.complet, "les positions antérieures ne sont PAS évaluées")
  return os.remove(SAVF)
end))
push(helpers.runTest("fond : base sans def.coups -> @fond nil, aucun plantage", function()
  local o = construire()
  helpers.assertEqual(o.fond, nil, "aucun Fond sans journal de coups")
  local p = position_case(o, 1, 1)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  o:annuler()
  o:onCloseWidget()
  return helpers.assertEqual(#o.historique.t, 0, "annulation normale")
end))
push(helpers.runTest("fond : onCloseWidget ferme le Fond", function()
  local o = construire_fond()
  jouer_trois(o)
  pomper()
  helpers.assertEqual(nb_entrees(o.fond), 4, "positions enregistrées")
  o:onCloseWidget()
  helpers.assertTrue(o.fond.ferme, "le Fond est fermé")
  helpers.assertEqual(nb_entrees(o.fond), 0, "les entrées sont vidées")
  helpers.assertEqual(o.fond:en_attente(), 0, "plus rien en file")
  local r = o.fond:evals_pour(journal)
  return helpers.assertFalse(r.complet, "aucune évaluation après fermeture")
end))
push(helpers.runTest("fond : ligne de réglage « Analyse en arrière-plan »", function()
  vider_analyse_fond()
  local o = construire_fond()
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "[x] Analyse en arrière-plan"), "cochée par défaut")
  helpers.assertEqual(bouton(d, "[ ] Analyse en arrière-plan"), nil)
  bouton(d, "[x] Analyse en arrière-plan").callback()
  local d2 = dernier_dialogue()
  helpers.assertTrue(bouton(d2, "[ ] Analyse en arrière-plan"), "état affiché après bascule")
  helpers.assertEqual(Reglages.charger("fauxfond").analyse_fond, false, "réglage persisté à faux")
  bouton(d2, "[ ] Analyse en arrière-plan").callback()
  helpers.assertEqual(Reglages.charger("fauxfond").analyse_fond, true, "réglage persisté à vrai")
  return vider_analyse_fond()
end))
push(helpers.runTest("fond : sans def.coups, aucune ligne « Analyse en arrière-plan »", function()
  vider_unjoueur()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertEqual(bouton(d, "[x] Analyse en arrière-plan"), nil, "pas de ligne sans journal")
  helpers.assertEqual(bouton(d, "[ ] Analyse en arrière-plan"), nil)
  return vider_unjoueur()
end))
push(helpers.runTest("fond : annuler un coup invalide l'entrée de la position abandonnée", function()
  local o = construire_fond()
  jouer_trois(o)
  pomper()
  local r = o.fond:evals_pour(journal)
  helpers.assertTrue(r.complet, "4 positions évaluées")
  local avant_annuler = #demandes_eval
  o:annuler()
  helpers.assertEqual(#journal, 2, "un coup retiré")
  helpers.assertEqual(o.fond.entrees[3], nil, "l'entrée de la position abandonnée est invalidée")
  pomper()
  r = o.fond:evals_pour(journal)
  helpers.assertTrue(r.complet, "les positions restantes gardent leur évaluation")
  helpers.assertEqual(#r.evals, 3, "3 évaluations pour 3 positions")
  helpers.assertEqual(#demandes_eval, avant_annuler, "aucune nouvelle évaluation après l'annulation")
  local r2 = o.fond:evals_pour({
    "c1",
    "c2",
    "c3"
  })
  helpers.assertFalse(r2.complet, "liste abandonnée : incomplète")
  helpers.assertEqual(r2.evals[4], nil, "la position k = 3 n'a plus d'évaluation")
  helpers.assertTrue(r2.evals[1] ~= nil, "la position initiale est réutilisée")
  return vider_analyse_fond()
end))
local poser_options
poser_options = function(eval_coup, meilleur_coup)
  local _update_0 = Reglages.chemin("fauxfond")
  store[_update_0] = store[_update_0] or { }
  store[Reglages.chemin("fauxfond")].eval_coup = eval_coup
  store[Reglages.chemin("fauxfond")].meilleur_coup = meilleur_coup
end
local vider_options
vider_options = function()
  return poser_options(nil, nil)
end
local faux_fond
faux_fond = function(coups, evals, meilleur)
  evals = evals or { }
  return {
    evals_pour = function(soi, liste)
      if #liste ~= #coups then
        return {
          evals = { },
          traits = { },
          materiaux = { },
          complet = false
        }
      end
      return {
        evals = evals,
        traits = {
          [#coups] = 2
        },
        materiaux = { },
        complet = true
      }
    end,
    meilleur = meilleur
  }
end
local plateau_analyse
plateau_analyse = function(evals, meilleur)
  vider_analyse_fond()
  local o = construire_fond()
  jouer_trois(o)
  o.fond = faux_fond((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), evals, meilleur)
  return o
end
local evals_bon = {
  [1] = {
    meilleur = "c1",
    wp = 0.5,
    second_wp = nil,
    terminale = false
  },
  [2] = {
    meilleur = "c2",
    wp = 0.5,
    second_wp = nil,
    terminale = false
  },
  [3] = {
    meilleur = "c9",
    wp = 0.5,
    second_wp = nil,
    terminale = false
  },
  [4] = {
    meilleur = "c1",
    wp = 0.53,
    second_wp = nil,
    terminale = false
  }
}
push(helpers.runTest("analyse-coup : aucune option -> texte d'état inchangé", function()
  vider_options()
  local o = plateau_analyse(evals_bon, "c9")
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "aucune ligne ajoutée")
  poser_options(false, false)
  return helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "options explicitement fausses : rien")
end))
push(helpers.runTest("analyse-coup : « Évaluer chaque coup » seule -> qualification", function()
  poser_options(true, nil)
  local o = plateau_analyse(evals_bon, "c9")
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur) .. "\nbon coup (−0,03)", "classe et perte du dernier coup")
  local texte = o:statut()
  helpers.assertEqual(texte:find("meilleur", nil, "pas de ligne « meilleur »"))
  return vider_options()
end))
push(helpers.runTest("analyse-coup : « Montrer le meilleur coup » seule", function()
  poser_options(nil, true)
  local o = plateau_analyse(evals_bon, "c9")
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur) .. "\nmeilleur : c9", "meilleur coup du moteur")
  local texte = o:statut()
  helpers.assertEqual(texte:find("bon coup", nil, "pas de qualification"))
  local evals_egal = { }
  for k, v in pairs(evals_bon) do
    evals_egal[k] = {
      meilleur = ((function()
        if k == 3 then
          return "c3"
        else
          return v.meilleur
        end
      end)()),
      wp = v.wp,
      second_wp = v.second_wp,
      terminale = v.terminale
    }
  end
  local o2 = plateau_analyse(evals_egal, "c3")
  helpers.assertEqual(o2:statut(), "statut " .. tostring(joueur), "rien si le coup joué est le meilleur")
  return vider_options()
end))
push(helpers.runTest("analyse-coup : les deux options -> UNE seule ligne", function()
  poser_options(true, true)
  local o = plateau_analyse(evals_bon, "c9")
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur) .. "\nbon coup (−0,03) — meilleur : c9", "une seule ligne")
  return vider_options()
end))
push(helpers.runTest("analyse-coup : ordre état / analyse / dernier coup / réflexion", function()
  poser_options(true, true)
  def_fond.texte_statut = function()
    return {
      "état"
    }
  end
  def_fond.noter_dernier = function()
    return "Dernier coup : " .. tostring(journal[#journal])
  end
  local o = plateau_analyse(evals_bon, "c9")
  o.machine_reflechit = true
  local statut = o:statut()
  def_fond.texte_statut = function()
    return {
      "statut " .. tostring(joueur)
    }
  end
  def_fond.noter_dernier = nil
  local lignes = { }
  for l in statut:gmatch("([^\n]+)") do
    lignes[#lignes + 1] = l
  end
  helpers.assertEqual(#lignes, 4, "quatre lignes")
  helpers.assertEqual(lignes[1], "état", "1re ligne : l'état de la partie")
  helpers.assertEqual(lignes[2], "bon coup (−0,03) — meilleur : c9", "2e ligne : l'analyse")
  helpers.assertEqual(lignes[3], "Dernier coup : c3", "3e ligne : le dernier coup noté")
  helpers.assertEqual(lignes[4], "La machine réfléchit…", "4e ligne : la réflexion de la machine")
  return vider_options()
end))
push(helpers.runTest("analyse-coup : évaluation absente (retard) -> rien, sans erreur", function()
  poser_options(true, true)
  local o = plateau_analyse(evals_bon, "c9")
  o.fond = faux_fond((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), { }, "c9")
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "rien avant l'évaluation")
  local partiels = { }
  for k, v in pairs(evals_bon) do
    if k ~= 4 then
      partiels[k] = v
    end
  end
  o.fond = faux_fond((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), partiels, "c9")
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "rien tant que la position d'après manque")
  return vider_options()
end))
push(helpers.runTest("analyse-coup : analyse en arrière-plan désactivée -> rien", function()
  poser_options(true, true)
  local o = plateau_analyse(evals_bon, "c9")
  poser_analyse_fond(false)
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "les options n'ont aucun effet")
  vider_analyse_fond()
  return vider_options()
end))
push(helpers.runTest("analyse-coup : jeu sans journal -> rien", function()
  poser_options(true, true)
  vider_unjoueur()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(o.fond, nil, "aucun Fond sans journal")
  helpers.assertEqual(o:statut(), "statut " .. tostring(joueur), "texte inchangé")
  vider_unjoueur()
  return vider_options()
end))
push(helpers.runTest("analyse-coup : la ligne arrive avec l'évaluation (retard)", function()
  poser_options(true, true)
  vider_analyse_fond()
  local o = construire_fond()
  jouer_trois(o)
  local avant = o:statut()
  helpers.assertTrue((not (avant:find("coup"))), "rien tant que l'analyse n'a pas rendu")
  local dessins_avant = dessine_appels
  pomper()
  local texte = o:statut()
  helpers.assertTrue((texte:find("excellent")), "la qualification finit par apparaître")
  helpers.assertTrue((texte:find("meilleur : c1")), "et le meilleur coup du moteur")
  helpers.assertEqual(dessine_appels, dessins_avant, "seul le texte est rafraîchi")
  helpers.assertEqual(o._statut_affiche, texte, "le texte affiché porte la qualification")
  local uim = package.loaded["ui/uimanager"]
  helpers.assertTrue(uim.dirties[#uim.dirties] == o, "setDirty sur la fenêtre du plateau")
  return vider_options()
end))
push(helpers.runTest("analyse-coup : fenêtre fermée -> aucun rafraîchissement", function()
  local o = construire_fond()
  o:onCloseWidget()
  local ecrit = false
  o.texte = {
    setText = function()
      ecrit = true
    end
  }
  helpers.assertEqual(o:apres_eval_fond(), false, "rien après fermeture")
  helpers.assertEqual(ecrit, false, "le texte n'est pas touché")
  return vider_options()
end))
push(helpers.runTest("menu : les deux lignes d'entraînement quand def.coups", function()
  vider_options()
  vider_analyse_fond()
  local o = construire_fond()
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "[ ] Évaluer chaque coup"), "ligne présente, décochée par défaut")
  helpers.assertTrue(bouton(d, "[ ] Montrer le meilleur coup"), "ligne présente, décochée par défaut")
  bouton(d, "[ ] Évaluer chaque coup").callback()
  local d2 = dernier_dialogue()
  helpers.assertTrue(bouton(d2, "[x] Évaluer chaque coup"), "état affiché après bascule")
  helpers.assertEqual(Reglages.charger("fauxfond").eval_coup, true, "réglage persisté à vrai")
  helpers.assertEqual(Reglages.charger("fauxfond").meilleur_coup, false, "l'autre option est indépendante")
  bouton(d2, "[ ] Montrer le meilleur coup").callback()
  local d3 = dernier_dialogue()
  helpers.assertTrue(bouton(d3, "[x] Montrer le meilleur coup"), "seconde option cochée")
  helpers.assertEqual(Reglages.charger("fauxfond").eval_coup, true, "la première option est conservée")
  poser_analyse_fond(false)
  local d4 = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d4, "[x] Évaluer chaque coup (nécessite l'analyse en arrière-plan)"), "libellé complété quand l'analyse en arrière-plan est désactivée")
  vider_analyse_fond()
  return vider_options()
end))
push(helpers.runTest("menu : sans def.coups, aucune ligne d'entraînement", function()
  vider_unjoueur()
  local o = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertEqual(bouton(d, "[ ] Évaluer chaque coup"), nil, "pas de ligne sans journal")
  helpers.assertEqual(bouton(d, "[ ] Montrer le meilleur coup"), nil)
  vider_unjoueur()
  return vider_options()
end))
local def_camps
do
  local _tbl_0 = { }
  for k, v in pairs(def) do
    _tbl_0[k] = v
  end
  def_camps = _tbl_0
end
def_camps.nom = "fauxcamps"
def_camps.titre = "Faux camps inverses"
def_camps.noms_camps = {
  "noirs",
  "blancs"
}
def_camps.coups = function()
  return { }
end
local PlateauCamps = Bg.BasePlateau.etendre(def_camps)
local SAV_CAMPS = "./tests/tmp/fauxcamps.sav"
local CSAV_CAMPS = "./tests/tmp/fauxcamps_config.sav"
local construire_camps
construire_camps = function(config)
  os.remove(SAV_CAMPS)
  os.remove(CSAV_CAMPS)
  local o = PlateauCamps:new({
    parent = nil
  })
  o:appliquer_config((config or {
    machine = true,
    joueur = 1,
    niveau = 5
  }), true)
  return o
end
local vider_camps
vider_camps = function()
  local d = store[Reglages.chemin("fauxcamps")]
  if d then
    d.un_joueur = nil
    d.couleur = nil
  end
end
push(helpers.runTest("noms_camps : boutons de couleur « Noirs » / « Blancs » (camp 1 = noirs)", function()
  vider_camps()
  local o = construire_camps({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "Couleur : noirs"), "le camp 1 s'affiche « noirs »")
  helpers.assertEqual(bouton(d, "Couleur : blancs"), nil)
  bouton(d, "Couleur : noirs").callback()
  local d2 = dernier_dialogue()
  helpers.assertEqual(#d2.buttons, 3, "deux camps et le hasard")
  helpers.assertEqual(d2.buttons[1][1].text, "Noirs")
  helpers.assertEqual(d2.buttons[2][1].text, "Blancs")
  helpers.assertEqual(d2.buttons[3][1].text, "Hasard")
  return vider_camps()
end))
push(helpers.runTest("noms_camps : le libellé de la couleur traduite en camp", function()
  vider_camps()
  local o = construire_camps({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  Reglages.sauver("fauxcamps", {
    couleur = "blancs"
  })
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "Couleur : noirs"), "« blancs » (clé interne) s'affiche « noirs »")
  Reglages.sauver("fauxcamps", {
    couleur = "noirs"
  })
  d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "Couleur : blancs"), "« noirs » (clé interne) s'affiche « blancs »")
  return vider_camps()
end))
push(helpers.runTest("noms_camps : le bouton affiché « Noirs » donne le camp 1", function()
  vider_camps()
  Reglages.sauver("fauxcamps", {
    couleur = "noirs"
  })
  local o = construire_camps({
    machine = true,
    joueur = 2,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "Couleur : blancs"), "l'état courant est affiché « blancs »")
  helpers.assertTrue(bouton(d, "[x] Un joueur"), "contre la machine")
  bouton(d, "[x] Un joueur").callback()
  d = dernier_dialogue()
  bouton(d, "[ ] Un joueur").callback()
  d = dernier_dialogue()
  helpers.assertEqual(o.config.joueur, 2, "l'humain prend le camp 2 (affiché « blancs »)")
  bouton(d, "Couleur : blancs").callback()
  d = dernier_dialogue()
  d.buttons[1][1].callback()
  d = dernier_dialogue()
  helpers.assertTrue(bouton(d, "Couleur : noirs"), "« Noirs » memorandum")
  helpers.assertEqual(Reglages.charger("fauxcamps").couleur, "blancs", "la valeur mémorisée reste la clé interne du camp 1")
  bouton(d, "[x] Un joueur").callback()
  d = dernier_dialogue()
  bouton(d, "[ ] Un joueur").callback()
  d = dernier_dialogue()
  helpers.assertEqual(o.config.joueur, 1, "l'humain prend le camp 1 (affiché « noirs »)")
  helpers.assertTrue(bouton(d, "Couleur : noirs"), "l'état suit le camp de l'humain")
  bouton(d, "Couleur : noirs").callback()
  d = dernier_dialogue()
  d.buttons[2][1].callback()
  d = dernier_dialogue()
  helpers.assertTrue(bouton(d, "Couleur : blancs"))
  helpers.assertEqual(Reglages.charger("fauxcamps").couleur, "noirs", "clé interne du camp 2")
  bouton(d, "[x] Un joueur").callback()
  d = dernier_dialogue()
  bouton(d, "[ ] Un joueur").callback()
  helpers.assertEqual(o.config.joueur, 2, "l'humain prend le camp 2 (affiché « blancs »)")
  return vider_camps()
end))
push(helpers.runTest("noms_camps : aide « Noirs : » / « Blancs : » à deux joueurs", function()
  vider_camps()
  store[Reglages.chemin("fauxcamps")].aide = nil
  local o = construire_camps({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  faux.UIManager.affichages = { }
  o:action_bouton("reglages")
  local d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  local entree = nil
  local _list_0 = d1.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == "Mouvements possibles…" then
        entree = b
      end
    end
  end
  helpers.assertTrue(entree, "entrée « Mouvements possibles… »")
  entree.callback()
  local d2 = dernier_dialogue()
  helpers.assertEqual(d2.buttons[1][1].text, "Noirs : non", "libellé du camp 1")
  helpers.assertEqual(d2.buttons[2][1].text, "Blancs : non", "libellé du camp 2")
  d2.buttons[1][1].callback()
  local d3 = dernier_dialogue()
  helpers.assertEqual(d3.buttons[1][1].text, "Noirs : oui", "camp 1 activé")
  helpers.assertEqual(o.config.aide.j1, true, "j1 = camp 1")
  vider_camps()
  store[Reglages.chemin("fauxcamps")].aide = nil
end))
push(helpers.runTest("noms_camps : en-têtes d'archive indexés par le camp réel", function()
  vider_camps()
  local o = construire_camps({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  local e = o:entetes_partie()
  helpers.assertEqual(e.noirs, "Humain", "le camp 1 (affiché « noirs ») est l'humain")
  helpers.assertEqual(e.blancs, "Machine (niveau 5)", "le camp 2 est la machine")
  o.config.joueur = 2
  e = o:entetes_partie()
  helpers.assertEqual(e.blancs, "Humain")
  helpers.assertEqual(e.noirs, "Machine (niveau 5)")
  local p = o:partie_courante()
  helpers.assertEqual(p.blancs, "Humain", "l'en-tête « Blancs » est bien le camp blanc")
  helpers.assertEqual(p.noirs, "Machine (niveau 5)")
  return vider_camps()
end))
push(helpers.runTest("noms_camps : SANS le crochet, les libellés ne bougent pas", function()
  vider_unjoueur()
  local o = construire({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  local d = ouvrir_reglages(o)
  helpers.assertTrue(bouton(d, "Couleur : blancs"), "camp 1 affiché « blancs »")
  bouton(d, "Couleur : blancs").callback()
  local d2 = dernier_dialogue()
  helpers.assertEqual(d2.buttons[1][1].text, "Blancs")
  helpers.assertEqual(d2.buttons[2][1].text, "Noirs")
  local e = o:entetes_partie()
  helpers.assertEqual(e.blancs, "Humain", "camp 1 = « blancs »")
  helpers.assertEqual(e.noirs, "Machine (niveau 5)")
  local o2 = construire({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  store[Reglages.chemin("fauxjeu")].aide = nil
  faux.UIManager.affichages = { }
  o2:action_bouton("reglages")
  local d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  local entree = nil
  local _list_0 = d1.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == "Mouvements possibles…" then
        entree = b
      end
    end
  end
  helpers.assertTrue(entree, "entrée « Mouvements possibles… »")
  entree.callback()
  d2 = dernier_dialogue()
  helpers.assertEqual(d2.buttons[1][1].text, "Blancs : non")
  helpers.assertEqual(d2.buttons[2][1].text, "Noirs : non")
  vider_unjoueur()
  store[Reglages.chemin("fauxjeu")].aide = nil
end))
local apercu_peints = { }
local hauteur_voulue = 120
local apercu_largeur = nil
local def_apercu
do
  local _tbl_0 = { }
  for k, v in pairs(def) do
    _tbl_0[k] = v
  end
  def_apercu = _tbl_0
end
def_apercu.nom = "fauxapercu"
def_apercu.titre = "Faux aperçu"
def_apercu.apercu = {
  hauteur = function(largeur)
    apercu_largeur = largeur
    return hauteur_voulue
  end,
  dessiner = function(bb, rect)
    apercu_peints[#apercu_peints + 1] = {
      bb = bb,
      rect = rect
    }
    return true
  end
}
local PlateauApercu = Bg.BasePlateau.etendre(def_apercu)
local SAV_AP = "./tests/tmp/fauxapercu.sav"
local CSAV_AP = "./tests/tmp/fauxapercu_config.sav"
local construire_apercu
construire_apercu = function(h)
  if h ~= nil then
    hauteur_voulue = h
  end
  apercu_peints = { }
  apercu_largeur = nil
  os.remove(SAV_AP)
  os.remove(CSAV_AP)
  local o = PlateauApercu:new({
    parent = nil
  })
  o:appliquer_config({
    machine = false,
    joueur = 1,
    niveau = 5
  }, true)
  return o
end
local chevauche
chevauche = function(a, b)
  return a and b and a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
local ligne_texte
ligne_texte = function()
  return Device.screen:scaleBySize(26)
end
push(helpers.runTest("aperçu : SANS def.apercu, disposition et texte inchangés", function()
  vider_unjoueur()
  faux.fixer_taille(600, 800)
  local o = nil
  local appels = avec_espion(function()
    o = construire()
  end)
  local ref = Disp.calculer(appels[#appels])
  local _list_0 = {
    "x",
    "y",
    "w",
    "h"
  }
  for _index_0 = 1, #_list_0 do
    local k = _list_0[_index_0]
    helpers.assertEqual(o.disposition.texte[k], ref.texte[k], "texte." .. tostring(k) .. " identique")
    helpers.assertEqual(o.disposition.plateau[k], ref.plateau[k], "plateau." .. tostring(k) .. " identique")
    helpers.assertEqual(o.disposition.barre[k], ref.barre[k], "barre." .. tostring(k) .. " identique")
  end
  helpers.assertEqual(o.apercu_rect, nil, "aucun aperçu sans def.apercu")
  helpers.assertEqual(o.apercu_img, nil, "aucun widget d'aperçu")
  helpers.assertEqual(o.apercu_bb, nil, "aucun tampon d'aperçu")
  helpers.assertEqual(o.texte.height, ref.texte.h, "hauteur du texte = texte.h")
  helpers.assertEqual(o.texte.width, ref.texte.w, "largeur du texte = texte.w")
  helpers.assertEqual(o.texte.overlap_offset[1], ref.texte.x)
  return helpers.assertEqual(o.texte.overlap_offset[2], ref.texte.y)
end))
push(helpers.runTest("aperçu : bande en haut de la zone de texte, dessinée à l'ouverture", function()
  vider_unjoueur()
  faux.fixer_taille(1072, 1448)
  local o = nil
  local appels = avec_espion(function()
    o = construire_apercu(120)
  end)
  local ref = Disp.calculer(appels[#appels])
  local ligne = ligne_texte()
  helpers.assertTrue(ref.texte.h > 120 + 2 * ligne, "zone de texte assez haute pour 120 px + 2 lignes")
  local r = o.apercu_rect
  helpers.assertTrue(r, "un aperçu est calculé")
  helpers.assertEqual(r.h, 120, "hauteur souhaitée respectée")
  helpers.assertEqual(r.x, ref.texte.x, "même x que la zone de texte")
  helpers.assertEqual(r.y, ref.texte.y, "bande en HAUT de la zone de texte")
  helpers.assertEqual(r.w, ref.texte.w, "toute la largeur de la zone de texte")
  helpers.assertEqual(apercu_largeur, ref.texte.w, "hauteur() reçoit la largeur disponible")
  helpers.assertEqual(o.texte.overlap_offset[1], ref.texte.x)
  helpers.assertEqual(o.texte.overlap_offset[2], ref.texte.y + 120, "texte sous l'aperçu")
  helpers.assertEqual(o.texte.height, ref.texte.h - 120, "texte = reste de la zone")
  helpers.assertFalse(chevauche(r, o.disposition.plateau), "aperçu hors du plateau")
  local _list_0 = o.barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    helpers.assertFalse(chevauche(r, b.rect), "aperçu hors du bouton " .. tostring(b.nom))
  end
  local texte_rect = {
    x = o.texte.overlap_offset[1],
    y = o.texte.overlap_offset[2],
    w = o.texte.width,
    h = o.texte.height
  }
  helpers.assertFalse(chevauche(r, texte_rect), "aperçu hors du texte d'état")
  helpers.assertTrue(o.apercu_img, "ImageWidget d'aperçu dans le groupe")
  helpers.assertTrue(o.apercu_img.image == o.apercu_bb, "le widget porte le tampon courant")
  helpers.assertEqual(o.apercu_img.overlap_offset[1], r.x)
  helpers.assertEqual(o.apercu_img.overlap_offset[2], r.y)
  helpers.assertEqual(o.apercu_bb:getWidth(), r.w, "largeur du tampon = rect.w")
  helpers.assertEqual(o.apercu_bb:getHeight(), r.h, "hauteur du tampon = rect.h")
  helpers.assertTrue(#apercu_peints >= 1, "def.apercu.dessiner appelé à l'ouverture")
  local dernier = apercu_peints[#apercu_peints]
  helpers.assertTrue(dernier.bb == o.apercu_bb, "le tampon peint est celui du widget")
  helpers.assertEqual(dernier.rect.x, r.x)
  helpers.assertEqual(dernier.rect.y, r.y)
  helpers.assertEqual(dernier.rect.w, r.w)
  helpers.assertEqual(dernier.rect.h, r.h)
  local n = #apercu_peints
  local bb_avant = o.apercu_bb
  local p = position_case(o, 1, 1)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  helpers.assertTrue(#apercu_peints > n, "def.apercu.dessiner rappelé après un coup")
  helpers.assertTrue(o.apercu_bb ~= bb_avant, "nouveau tampon")
  helpers.assertTrue(bb_avant.libere, "ancien tampon libéré")
  helpers.assertFalse(o.apercu_bb.libere, "le tampon courant n'est pas libéré")
  helpers.assertTrue(o.apercu_img.image == o.apercu_bb, "le widget suit le nouveau tampon")
  helpers.assertTrue(apercu_peints[#apercu_peints].bb == o.apercu_bb, "dernier dessin dans le tampon courant")
  helpers.assertEqual(apercu_peints[#apercu_peints].rect.h, 120, "même bande après le coup")
  return faux.fixer_taille(600, 800)
end))
push(helpers.runTest("aperçu : hauteur démesurée bornée, 2 lignes de texte garanties", function()
  vider_unjoueur()
  faux.fixer_taille(600, 800)
  local o = nil
  local appels = avec_espion(function()
    o = construire_apercu(100000)
  end)
  local ref = Disp.calculer(appels[#appels])
  local ligne = ligne_texte()
  local r = o.apercu_rect
  helpers.assertTrue(r, "un aperçu est calculé")
  helpers.assertEqual(r.h, ref.texte.h - 2 * ligne, "borné à texte.h - 2 lignes")
  helpers.assertTrue(r.h < 100000, "hauteur démesurée effectivement bornée")
  helpers.assertEqual(o.texte.height, 2 * ligne, "il reste exactement 2 lignes de texte")
  helpers.assertEqual(o.texte.overlap_offset[2], ref.texte.y + r.h)
  helpers.assertEqual(r.y + r.h + o.texte.height, ref.texte.y + ref.texte.h, "aperçu en haut, texte en bas (aucun trou)")
  return faux.fixer_taille(600, 800)
end))
push(helpers.runTest("aperçu : hauteur 0 (ou nil) -> aucun aperçu", function()
  vider_unjoueur()
  faux.fixer_taille(600, 800)
  local o = nil
  local appels = avec_espion(function()
    o = construire_apercu(0)
  end)
  local ref = Disp.calculer(appels[#appels])
  helpers.assertEqual(o.apercu_rect, nil, "aucun aperçu")
  helpers.assertEqual(o.apercu_img, nil, "aucun widget d'aperçu")
  helpers.assertEqual(o.apercu_bb, nil, "aucun tampon d'aperçu")
  helpers.assertEqual(#apercu_peints, 0, "def.apercu.dessiner jamais appelé")
  helpers.assertEqual(o.texte.height, ref.texte.h, "texte = zone entière")
  helpers.assertEqual(o.texte.overlap_offset[2], ref.texte.y)
  def_apercu.apercu.hauteur = function()
    return nil
  end
  local o2 = construire_apercu(120)
  helpers.assertEqual(o2.apercu_rect, nil, "hauteur nil = pas d'aperçu")
  helpers.assertEqual(#apercu_peints, 0, "dessiner jamais appelé (nil)")
  def_apercu.apercu.hauteur = function(largeur)
    apercu_largeur = largeur
    return hauteur_voulue
  end
  return faux.fixer_taille(600, 800)
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

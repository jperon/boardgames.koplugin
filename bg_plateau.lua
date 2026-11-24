local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Adversaire = require("adversaire")
local bg_ouverture = require("bg_ouverture")
local Disposition = require("bg_disposition").Disposition
local Barre = require("bg_barre").Barre
local Historique = require("bg_historique").Historique
local Fond = require("bg_analyse_fond")
local Notation = require("bg_notation")
local Archive = require("bg_archive")
local Analyse = require("bg_analyse")
local Annotations = require("bg_annotations").Annotations
local Partie = require("bg_partie")
local Reglages = bg_ouverture.Reglages
local Ouverture = bg_ouverture.Ouverture
local floor, max, min
do
  local _obj_0 = math
  floor, max, min = _obj_0.floor, _obj_0.max, _obj_0.min
end
local sub
sub = string.sub
local TEXTE_CHASSE_DP = 12
local TEXTE_LIGNE_DP = 26
local majuscule
majuscule = function(s)
  s = s or ""
  local t = sub(s, 1, 1)
  if t:match("%l") then
    t = t:upper()
  end
  return t .. sub(s, 2)
end
local trace
trace = function(prefixe, ...)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.warn then
    logger.warn("TRACE boardgames :", prefixe, ...)
  end
  return true
end
local BasePlateau
do
  local _with_0 = InputContainer:extend({
    modal = true,
    parent = nil
  })
  _with_0._etats_initial = function(self)
    if self.def then
      self.def._base = self
    end
    self.machine_reflechit = false
    self.adversaire = nil
    self.position_ai = nil
    self.orien = false
    self._archive_faite = false
    self.historique = Historique.nouveau()
    local nom_partie = self.def.fichier_partie or (self.def.nom .. ".sav")
    local nom_config = self.def.fichier_config or (self.def.nom .. "_config.sav")
    self.partie_sav = tostring(DataStorage:getDataDir()) .. "/" .. tostring(nom_partie)
    self.config_sav = tostring(DataStorage:getDataDir()) .. "/" .. tostring(nom_config)
  end
  _with_0._fond = function(self)
    if Device.screen.night_mode then
      return Blitbuffer.COLOR_BLACK
    else
      return Blitbuffer.COLOR_WHITE
    end
  end
  _with_0._couleur_opposee = function(self)
    if Device.screen.night_mode then
      return Blitbuffer.COLOR_BLACK
    else
      return Blitbuffer.COLOR_WHITE
    end
  end
  _with_0.echelle = function(self)
    return Ouverture.echelle_propre(self.def and self.def.echelle_niveau or nil)
  end
  _with_0.niveau_propre = function(self, n)
    return Ouverture.niveau_propre(self:echelle(), n)
  end
  _with_0.niveau_borne = function(self, n)
    return Ouverture.niveau_borne(self:echelle(), n)
  end
  _with_0.niveau_defaut = function(self)
    return (self:echelle()).defaut
  end
  _with_0.texte_niveau = function(self)
    return Ouverture.libelle_niveau(self:echelle(), self.config and self.config.niveau or nil)
  end
  _with_0._creer_fond = function(self)
    self.fond = nil
    if not (self.def and self.def.coups) then
      return nil
    end
    local base = self
    self.fond = Fond.nouveau({
      def = self.def,
      evaluateur = function()
        local ok, AnalyseUi = pcall(require, "bg_analyse_ui")
        if not (ok and AnalyseUi and AnalyseUi.creer_evaluateur) then
          return nil
        end
        return AnalyseUi.creer_evaluateur(base, { })
      end,
      uimanager = UIManager,
      actif = function()
        return (Reglages.charger(self.def.nom)).analyse_fond
      end,
      occupe = function()
        return self.machine_reflechit
      end,
      apres_eval = function()
        return base:apres_eval_fond()
      end
    })
    if (Reglages.charger(self.def.nom)).analyse_fond then
      trace(self.def.nom, ": analyse en arrière-plan branchée")
    end
    return self.fond
  end
  _with_0.init = function(self)
    if not Device:isTouchDevice() then
      return 
    end
    self.width = Device.screen:getWidth()
    self.height = Device.screen:getHeight()
    self:_etats_initial()
    self:charger_config()
    self:_creer_fond()
    if self.def.charger_sauvegarde then
      self.def.charger_sauvegarde()
    end
    self.marge = Size.padding.fullscreen
    self.taille_min_icone = self.def.taille_min_icone or (Device.screen.scaleBySize and Device.screen:scaleBySize(40)) or 40
    self:_recalculer()
    self:init_gestes()
    self:redessiner()
    self:demarrer_ouverture()
    if self.def.attacher then
      self.def.attacher(self)
    end
    return self
  end
  _with_0.onSetRotationMode = function(self, mode)
    if not mode then
      return false
    end
    self.width = Device.screen:getWidth()
    self.height = Device.screen:getHeight()
    self:_recalculer()
    self:init_gestes()
    self:_maj_barre()
    self:redessiner()
    return true
  end
  _with_0._scale = function(self, dp)
    if Device.screen.scaleBySize then
      return Device.screen:scaleBySize(dp)
    else
      return dp
    end
  end
  _with_0._taille_max = function(self)
    local s = Reglages.ouvrir(self.def.nom)
    local v = s:readSetting("icones")
    if v then
      return self:_scale(v)
    else
      return self.def.taille_max_icone or Barre.taille_max_icone()
    end
  end
  _with_0._minima_texte = function(self)
    local lignes = self.def.texte_lignes or 0
    local car = self.def.texte_min_car or 0
    self.texte_min_h = max(0, floor(lignes * self:_scale(TEXTE_LIGNE_DP)))
    self.texte_min_w = max(0, floor(car * self:_scale(TEXTE_CHASSE_DP)))
    return self.texte_min_h, self.texte_min_w
  end
  _with_0._liberer_apercu = function(self)
    if self.apercu_bb and self.apercu_bb.free then
      self.apercu_bb:free()
    end
    self.apercu_bb = nil
    return true
  end
  _with_0._dessiner_apercu = function(self)
    if not (self.apercu_rect and self.def.apercu and self.def.apercu.dessiner) then
      return false
    end
    self:_liberer_apercu()
    self.apercu_bb = Blitbuffer.new(self.apercu_rect.w, self.apercu_rect.h)
    self.apercu_bb:fill(self:_couleur_opposee())
    if self.apercu_img then
      self.apercu_img.image = self.apercu_bb
      self.apercu_img.overlap_offset = {
        self.apercu_rect.x,
        self.apercu_rect.y
      }
    end
    self.def.apercu.dessiner(self.apercu_bb, self.apercu_rect)
    return true
  end
  _with_0._recalculer = function(self)
    self.taille_max_icone = self:_taille_max()
    local nb = #Barre.standard + #self:_extras()
    local h_min, w_min = self:_minima_texte()
    self.disposition = Disposition.calculer({
      ecran_w = self.width,
      ecran_h = self.height,
      colonnes = self.def.colonnes,
      lignes = self.def.lignes,
      nb_boutons = nb,
      taille_min_icone = self.taille_min_icone,
      taille_max_icone = self.taille_max_icone,
      texte_min_h = h_min,
      texte_min_w = w_min,
      marge = self.marge
    })
    trace("texte minima h=" .. tostring(h_min) .. " w=" .. tostring(w_min))
    self.u = self.disposition.plateau.u
    self.bb = Blitbuffer.new(self.disposition.plateau.w, self.disposition.plateau.h)
    self.bb:fill(self:_couleur_opposee())
    self.barre = Barre.construire({
      disposition = self.disposition,
      peut_annuler = self:peut_annuler(),
      extras = self:_extras()
    })
    local ic = self.barre.boutons[1] and self.barre.boutons[1].rect.w or 0
    trace("barre icone=" .. tostring(ic) .. " max=" .. tostring(self.taille_max_icone))
    self.plateau_img = ImageWidget:new({
      image = self.bb
    })
    self.plateau_img.overlap_offset = {
      self.disposition.plateau.x,
      self.disposition.plateau.y
    }
    local tx, ty = self.disposition.texte.x, self.disposition.texte.y
    local tw, th = self.disposition.texte.w, self.disposition.texte.h
    self:_liberer_apercu()
    self.apercu_rect = nil
    self.apercu_img = nil
    if self.def.apercu and self.def.apercu.hauteur then
      local souhaitee = self.def.apercu.hauteur(tw)
      souhaitee = (type(souhaitee) == "number" and souhaitee or 0)
      local reserve = max(0, th - 2 * self:_scale(TEXTE_LIGNE_DP))
      local h_apercu = min(max(0, floor(souhaitee)), reserve)
      if h_apercu > 0 then
        self.apercu_rect = {
          x = tx,
          y = ty,
          w = tw,
          h = h_apercu
        }
        ty = ty + h_apercu
        th = th - h_apercu
      end
    end
    if self.def.apercu then
      trace(self.def.nom, ": apercu h=" .. tostring(self.apercu_rect and self.apercu_rect.h or 0))
    end
    local taille_police = 20
    if th > 0 and th < 2 * (1.3 * 20) then
      taille_police = 16
    end
    self.texte = TextBoxWidget:new({
      width = tw,
      height = th > 0 and th or nil,
      face = Font:getFace("scfont", taille_police),
      text = ""
    })
    trace("texte x=" .. tostring(tx) .. " y=" .. tostring(ty) .. " w=" .. tostring(tw) .. " h=" .. tostring(th) .. " police=" .. tostring(taille_police))
    if th == 0 then
      trace(self.def.nom, ": texte h=0 (bande saturee) : statut en ligne courte")
    end
    self.texte.overlap_offset = {
      tx,
      ty
    }
    if self.apercu_rect then
      self.apercu_bb = Blitbuffer.new(self.apercu_rect.w, self.apercu_rect.h)
      self.apercu_bb:fill(self:_couleur_opposee())
      self.apercu_img = ImageWidget:new({
        image = self.apercu_bb
      })
    end
    local groupe = OverlapGroup:new({ })
    groupe[#groupe + 1] = self.plateau_img
    if self.apercu_img then
      groupe[#groupe + 1] = self.apercu_img
    end
    groupe[#groupe + 1] = self.texte
    groupe[#groupe + 1] = Barre.widget(self.barre)
    self.groupe = groupe
    self[1] = FrameContainer:new({
      background = self:_couleur_opposee(),
      bordersize = 0,
      padding = 0,
      margin = 0,
      WidgetContainer:new({
        dimen = Geom:new({
          w = self.width,
          h = self.height
        }),
        groupe
      })
    })
    return true
  end
  _with_0.appliquer_taille_icone = function(self, dp)
    self.config.icones = dp
    Reglages.sauver(self.def.nom, {
      niveau = self.config.niveau,
      joueur = self.config.joueur,
      delai = self.config.delai,
      icones = dp
    })
    self:_recalculer()
    self:init_gestes()
    self:_maj_barre()
    self:redessiner()
    return true
  end
  _with_0._extras = function(self)
    local e = self.def.boutons_extra
    if type(e) == "function" then
      e = e(self)
    end
    e = e or { }
    local liste = {
      {
        icone = Barre.icone_parties,
        nom = Barre.PARTIES,
        rappel = function()
          return self:ouvrir_parties()
        end
      }
    }
    for _index_0 = 1, #e do
      local x = e[_index_0]
      liste[#liste + 1] = x
    end
    return liste
  end
  _with_0.init_gestes = function(self)
    self.ges_events = { }
    local p = self.disposition.plateau
    self.ges_events.Tap = {
      GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = p.x,
          y = p.y,
          w = p.w,
          h = p.h
        })
      })
    }
    self.ges_events.Hold = {
      GestureRange:new({
        ges = "hold",
        range = Geom:new({
          x = p.x,
          y = p.y,
          w = p.w,
          h = p.h
        })
      })
    }
    local _list_0 = self.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      local r = b.rect
      self.ges_events.Tap[#self.ges_events.Tap + 1] = GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = r.x,
          y = r.y,
          w = r.w,
          h = r.h
        })
      })
      self.ges_events.Hold[#self.ges_events.Hold + 1] = GestureRange:new({
        ges = "hold",
        range = Geom:new({
          x = r.x,
          y = r.y,
          w = r.w,
          h = r.h
        })
      })
    end
    return true
  end
  _with_0.charger_config = function(self)
    self.config = {
      machine = false,
      joueur = 1,
      niveau = self:niveau_defaut(),
      delai = 0.3
    }
    if self.def.config_lire then
      self.def.config_lire(self)
    else
      do
        local f = io.open(self.config_sav, "r")
        if f then
          local contenu = f:read("*a")
          f:close()
          local machine, joueur, niveau, delai = nil, nil, nil, nil
          if contenu then
            machine, joueur, niveau, delai = contenu:match("^%s*(%d+)%s+(%d+)%s+(%d+)%s*([%d%.]*)")
          end
          if not (machine) then
            if contenu then
              machine = contenu:match("machine%s+(%d+)")
              joueur = contenu:match("joueur%s+(%d+)")
              niveau = contenu:match("niveau%s+(%d+)")
              delai = contenu:match("delai%s+([%d%.]+)")
            end
          end
          if machine then
            self.config.machine = machine == "1"
            self.config.joueur = tonumber(joueur) or 1
            self.config.niveau = self:niveau_propre(tonumber(niveau))
            if delai and delai ~= "" then
              self.config.delai = tonumber(delai)
            end
          end
        end
      end
    end
    return true
  end
  _with_0.sauver_config = function(self)
    if self.def.config_ecrire then
      self.def.config_ecrire(self)
    elseif self.def.ecrire_config then
      self.def.ecrire_config(self.config_sav, self.config)
    else
      do
        local f = io.open(self.config_sav, "w")
        if f then
          f:write(tostring(self.config.machine and 1 or 0) .. " " .. tostring(self.config.joueur) .. " " .. tostring(self.config.niveau or self:niveau_defaut()) .. " " .. tostring(self.config.delai or 0.3) .. "\n")
          f:close()
        end
      end
    end
    return true
  end
  _with_0.sauver = function(self)
    if self.def.sauver_sauvegarde then
      self.def.sauver_sauvegarde()
    end
    self:sauver_config()
    if self.fond then
      pcall((function()
        return self.fond:enregistrer()
      end))
    end
    return true
  end
  _with_0.demarrer_ouverture = function(self)
    local existe = false
    do
      local f = io.open(self.partie_sav, "r")
      if f then
        existe = true
        f:close()
      end
    end
    local fini = self.def.est_finie()
    local defauts = Reglages.charger(self.def.nom, self.def.echelle_niveau)
    local config = self.config
    if existe and self.def.config_partie then
      local pc = self.def.config_partie()
      if pc then
        config = {
          machine = pc.machine and true or false,
          joueur = pc.joueur or config.joueur,
          niveau = pc.niveau or config.niveau,
          delai = config.delai
        }
      end
    end
    local choix = Ouverture.choisir({
      existe = existe,
      finie = fini,
      config = config,
      defauts = defauts
    })
    trace(self.def.nom, ": ouverture", choix.mode)
    if choix.mode == "reprendre" then
      Reglages.sauver(self.def.nom, {
        un_joueur = choix.config.machine and true or false,
        couleur = self:couleur_de_camp(choix.config.joueur)
      })
      return self:appliquer_config(choix.config, false)
    else
      if defauts.un_joueur then
        Reglages.sauver(self.def.nom, {
          un_joueur = false
        })
        trace(self.def.nom, ": un joueur décoché (aucune partie en cours)")
      end
      return self:appliquer_config(choix.config, true)
    end
  end
  _with_0.appliquer_config = function(self, cfg, reset)
    if reset == nil then
      reset = false
    end
    cfg = cfg or { }
    local reglages = Reglages.charger(self.def.nom, self.def.echelle_niveau)
    local aide
    if self.config and self.config.aide then
      aide = self.config.aide
    else
      aide = Reglages.aide_propre(reglages.aide)
    end
    self.config = {
      machine = cfg.machine and true or false,
      joueur = cfg.joueur or 1,
      niveau = self:niveau_propre(cfg.niveau or reglages.niveau),
      delai = reglages.delai or 0.3,
      aide = aide
    }
    self.orien = self.def.orientation and self.def.orientation(self.config) or false
    if reset then
      self.historique = Historique.nouveau()
      self._archive_faite = false
      self.def.nouvelle_partie_humaine(self.config)
    end
    self:sauver()
    self:_maj_barre()
    self:redessiner()
    return self:tour()
  end
  _with_0.demarrer_partie = function(self, cfg)
    Reglages.sauver(self.def.nom, {
      niveau = cfg.niveau,
      joueur = cfg.joueur,
      delai = self.config.delai or 0.3
    })
    self:appliquer_config(cfg, true)
    return trace(self.def.nom, ": nouvelle partie")
  end
  _with_0._horodatage = function(self)
    local t = (Archive.maintenant or os.date)("*t")
    local deux
    deux = function(champ)
      local s = tostring(t[champ])
      if #s < 2 then
        return "0" .. tostring(s)
      else
        return s
      end
    end
    return tostring(deux("year")) .. tostring(deux("month")) .. tostring(deux("day")) .. "-" .. tostring(deux("hour")) .. tostring(deux("min")) .. tostring(deux("sec"))
  end
  _with_0.entetes_partie = function(self)
    local e
    if type(self.def.entetes_partie) == "function" then
      e = self.def.entetes_partie()
    else
      e = nil
    end
    if e then
      return e
    end
    local cfg = self.config or { }
    e = self:echelle()
    local machine = "Machine (" .. tostring(e.libelle) .. " " .. tostring(self:niveau_propre(cfg.niveau)) .. ")"
    local t = { }
    for camp = 1, 2 do
      local est_machine = cfg.machine and camp == (3 - (cfg.joueur or 1))
      if est_machine then
        t[self:nom_camp(camp)] = machine
      else
        t[self:nom_camp(camp)] = "Humain"
      end
    end
    return t
  end
  _with_0.partie_courante = function(self)
    local cfg = self.config or { }
    local resultat = "*"
    if self.def.est_finie() then
      local r
      if type(self.def.resultat_partie) == "function" then
        r = self.def.resultat_partie()
      else
        r = nil
      end
      resultat = r or "*"
    end
    local entetes = self:entetes_partie() or { }
    local config = {
      machine = cfg.machine and true or false,
      joueur = cfg.joueur,
      niveau = cfg.niveau
    }
    local propres
    if type(self.def.config_archive) == "function" then
      propres = self.def.config_archive() or { }
    else
      propres = { }
    end
    for cle, valeur in pairs(propres) do
      config[cle] = valeur
    end
    return Partie.nouvelle({
      jeu = self.def.nom,
      date = self:_horodatage(),
      blancs = entetes.blancs,
      noirs = entetes.noirs,
      resultat = resultat,
      config = config,
      coups = self.def.coups() or { }
    })
  end
  _with_0.archiver = function(self)
    local chemin, err = Archive.sauver(self:partie_courante())
    if chemin then
      trace(self.def.nom, ": partie archivée", chemin)
    else
      trace(self.def.nom, ": archivage impossible", tostring(err))
    end
    return chemin, err
  end
  _with_0._archiver_si_finie = function(self)
    if self._archive_faite then
      return false
    end
    if not (self.config) then
      return false
    end
    if not (self.def.est_finie()) then
      return false
    end
    self._archive_faite = true
    return self:archiver() ~= nil
  end
  _with_0.config_de_partie = function(self, partie)
    local cfg = (partie and partie.config) or { }
    local courant = self.config or { }
    return {
      machine = cfg.machine and true or false,
      joueur = cfg.joueur or courant.joueur or 1,
      niveau = self:niveau_propre(cfg.niveau or courant.niveau)
    }
  end
  _with_0.reprendre = function(self, partie)
    if not (type(partie) == "table" and type(partie.coups) == "table") then
      return false, "partie illisible"
    end
    if not (self.def.rejouer) then
      return false, "ce jeu ne sait pas rejouer une partie archivée"
    end
    local avant = {
      self.def.colonnes,
      self.def.lignes
    }
    local ok, err = self.def.rejouer(partie.coups, partie.config)
    if not (ok) then
      return false, err or "coup illégal dans la partie archivée"
    end
    if type(self.def.apres_reprise) == "function" and (avant[1] ~= self.def.colonnes or avant[2] ~= self.def.lignes) then
      self.def.apres_reprise(self)
    end
    self.historique = Historique.nouveau()
    self.machine_reflechit = false
    local cfg = self:config_de_partie(partie)
    local fini = self.def.est_finie()
    self._archive_faite = fini
    Reglages.sauver(self.def.nom, {
      un_joueur = cfg.machine and true or false,
      couleur = self:couleur_de_camp(cfg.joueur)
    })
    self:appliquer_config(cfg, false)
    return true
  end
  _with_0.ouvrir_parties = function(self)
    local ok, Parties = pcall(require, "bg_parties_ui")
    if ok and Parties and Parties.ouvrir then
      Parties.ouvrir(self)
      return true
    end
    local InfoMessage = require("ui/widget/infomessage")
    UIManager:show(InfoMessage:new({
      text = "Parties indisponibles",
      modal = true
    }))
    return false
  end
  _with_0.ouvrir_nouvelle_partie = function(self)
    if not (self.def.est_finie()) then
      if Ouverture.doit_confirmer({
        coups_joues = self:coups_joues(),
        finie = false
      }) then
        trace(self.def.nom, ": confirmation abandon")
        UIManager:show(ConfirmBox:new({
          text = "Abandonner la partie en cours ?",
          ok_text = "Abandonner",
          cancel_text = "Continuer",
          modal = true,
          ok_callback = function()
            return self:demarrer_nouvelle_partie()
          end
        }))
        return true
      end
    end
    self:demarrer_nouvelle_partie()
    return true
  end
  _with_0.noms_camps = function(self)
    local n = self.def and self.def.noms_camps
    if not (type(n) == "table" and type(n[1]) == "string" and type(n[2]) == "string") then
      return {
        "blancs",
        "noirs"
      }
    end
    return n
  end
  _with_0.nom_camp = function(self, n)
    return self:noms_camps()[n] or "blancs"
  end
  _with_0.cle_camp = function(self, n)
    return (n == 2) and "noirs" or "blancs"
  end
  _with_0.camp_de_couleur = function(self, couleur)
    return (couleur == "noirs") and 2 or 1
  end
  _with_0.couleur_de_camp = function(self, n)
    return self:cle_camp(n)
  end
  _with_0.couleur_affichee = function(self, couleur)
    if couleur == "hasard" then
      return "hasard"
    end
    return self:nom_camp(self:camp_de_couleur(couleur))
  end
  _with_0.machine_possible = function(self)
    local mp = self.def.machine_possible
    if type(mp) == "function" then
      mp = mp()
    end
    if mp == nil then
      mp = true
    end
    return mp
  end
  _with_0.config_nouvelle_partie = function(self)
    local defauts = Reglages.charger(self.def.nom, self.def.echelle_niveau)
    local machine = defauts.un_joueur and self:machine_possible() or false
    if not (machine) then
      machine = false
    end
    return {
      machine = machine,
      joueur = Ouverture.camp_depuis_couleur(defauts.couleur),
      niveau = defauts.niveau
    }
  end
  _with_0.demarrer_nouvelle_partie = function(self)
    local cfg = self:config_nouvelle_partie()
    trace(self.def.nom, ": nouvelle partie", (cfg.machine and "machine") or "deux joueurs", cfg.joueur, cfg.niveau)
    if self.def.avant_dialogue then
      self.def.avant_dialogue(function()
        return self:demarrer_partie(cfg)
      end)
    else
      self:demarrer_partie(cfg)
    end
    return true
  end
  _with_0.tour = function(self)
    self:redessiner()
    if not (self.config.machine) then
      return 
    end
    if self.machine_reflechit then
      return 
    end
    if not (self.def.a_la_machine(self.config)) then
      return 
    end
    return self:jouer_coup_machine()
  end
  _with_0.nouvel_adversaire = function(self)
    local niveau = self:niveau_propre(self.config.niveau)
    local delai_ms = floor((self.config.delai or 0.3) * 1000)
    if self.def.controleur then
      return self.def.controleur(niveau, delai_ms)
    else
      return Adversaire.nouveau({
        niveau = niveau,
        delai_min = delai_ms
      })
    end
  end
  _with_0.jouer_coup_machine = function(self)
    self.machine_reflechit = true
    self._t0_reflexion = os.clock()
    self.position_ai = self.def.position_ia()
    self.adversaire = self:nouvel_adversaire()
    self.adversaire:reflechir(self.position_ai, function(coup)
      return self:appliquer_coup_machine(coup)
    end)
    return self:redessiner()
  end
  _with_0.appliquer_coup_machine = function(self, coup)
    if self._t0_reflexion then
      local ms = floor((os.clock() - self._t0_reflexion) * 1000)
      trace("adversaire : coup rendu en " .. tostring(ms) .. " ms")
      self._t0_reflexion = nil
    end
    self.machine_reflechit = false
    if self.adversaire then
      self.adversaire:fermer()
      self.adversaire = nil
    end
    if coup == nil then
      if self.def.a_la_machine(self.config) then
        self.def.appliquer_coup_machine(coup, self.position_ai)
      end
      self.position_ai = nil
      self:sauver()
      self:_maj_barre()
      self:redessiner()
      return true
    end
    if self.def.a_la_machine(self.config) then
      self.historique:pousser(self.def.exporter())
      self.def.appliquer_coup_machine(coup, self.position_ai)
    end
    self.position_ai = nil
    self:sauver()
    self:_maj_barre()
    self:redessiner()
    self:tour()
    return true
  end
  _with_0._annuler_reflexion = function(self)
    if self.adversaire then
      if self.adversaire.annuler then
        self.adversaire:annuler()
      end
      self.adversaire:fermer()
      self.adversaire = nil
    end
    self.machine_reflechit = false
    self.position_ai = nil
    return true
  end
  _with_0._restaurer_dernier = function(self)
    local s = self.historique:annuler()
    if s then
      return self.def.importer(s)
    else
      return false
    end
  end
  _with_0.peut_annuler = function(self)
    return self.historique:peut_annuler()
  end
  _with_0.coups_joues = function(self)
    return self.def.coups_joues()
  end
  _with_0.annuler = function(self)
    if self.config.machine and self.machine_reflechit then
      self:_annuler_reflexion()
      self:_restaurer_dernier()
    elseif self.config.machine then
      self:_restaurer_dernier()
      self:_restaurer_dernier()
    else
      self:_restaurer_dernier()
    end
    trace(self.def.nom, ": annuler")
    self:sauver()
    self:_maj_barre()
    self:redessiner()
    return true
  end
  _with_0.ouvrir_regles = function(self)
    local ok, Regles = pcall(require, "bg_regles")
    local cle = self.def.regles_nom or self.def.nom
    local texte = ok and Regles and Regles.texte and Regles.texte(cle)
    if not (texte) then
      local InfoMessage = require("ui/widget/infomessage")
      UIManager:show(InfoMessage:new({
        text = "Règles indisponibles",
        modal = true
      }))
      return true
    end
    local titre = (ok and Regles and Regles.titre and Regles.titre(cle)) or self.def.titre
    local TextViewer = require("ui/widget/textviewer")
    UIManager:show(TextViewer:new({
      title = titre,
      text = texte,
      modal = true
    }))
    trace(self.def.nom, ": règles ouvertes")
    return true
  end
  _with_0.ouvrir_reglages = function(self)
    local basculer_aide, choisir_aide, choisir_taille, choisir_couleur, choisir_delai, choisir_niveau, poser_niveau, poser_delai, principal, basculer_unjoueur, sauver_unjoueur, texte_delai, texte_couleur, basculer_analyse_fond, texte_analyse_fond, texte_eval_coup, texte_meilleur_coup, basculer_option, basculer_eval_coup, basculer_meilleur_coup
    local ButtonDialog = require("ui/widget/buttondialog")
    local etape = nil
    local fermer
    fermer = function()
      if etape then
        UIManager:close(etape)
        etape = nil
      end
      return true
    end
    sauver_unjoueur = function()
      return Reglages.sauver(self.def.nom, {
        un_joueur = self.config.machine and true or false
      })
    end
    texte_delai = function()
      local d = self.config.delai or 0.3
      local libelle
      if d <= 0.001 then
        libelle = "reponse immediate"
      else
        if d < 0.6 then
          libelle = "0,3 s"
        else
          libelle = "1 s"
        end
      end
      return "Délai de la machine : " .. tostring(libelle)
    end
    texte_couleur = function()
      return "Couleur : " .. self:couleur_affichee(Reglages.charger(self.def.nom).couleur or "blancs")
    end
    basculer_unjoueur = function()
      if self.config.machine then
        self.config.machine = false
        self:_annuler_reflexion()
      else
        self.config.machine = true
        self.config.joueur = self:camp_de_couleur(Reglages.charger(self.def.nom).couleur)
      end
      self.orien = self.def.orientation and self.def.orientation(self.config) or false
      self:sauver_config()
      sauver_unjoueur()
      trace(self.def.nom, ": un joueur", self.config.machine)
      self:redessiner()
      if self.config.machine then
        self:tour()
      end
      principal()
      return true
    end
    choisir_couleur = function()
      fermer()
      local poser
      poser = function(c)
        Reglages.sauver(self.def.nom, {
          couleur = c
        })
        trace(self.def.nom, ": couleur", c)
        return principal()
      end
      local noms = self:noms_camps()
      local n1, n2 = noms[1], noms[2]
      local lignes = {
        {
          {
            text = (majuscule(n1)),
            callback = function()
              return poser("blancs")
            end
          }
        },
        {
          {
            text = (majuscule(n2)),
            callback = function()
              return poser("noirs")
            end
          }
        },
        {
          {
            text = "Hasard",
            callback = function()
              return poser("hasard")
            end
          }
        }
      }
      etape = ButtonDialog:new({
        title = self.def.titre,
        modal = true,
        buttons = lignes
      })
      return UIManager:show(etape)
    end
    poser_niveau = function(n)
      n = self:niveau_borne(n)
      self.config.niveau = n
      Reglages.sauver(self.def.nom, {
        niveau = n
      })
      self:sauver_config()
      trace(self.def.nom, ": niveau", n)
      return principal()
    end
    choisir_niveau = function()
      local e = self:echelle()
      local SpinWidget = require("ui/widget/spinwidget")
      fermer()
      etape = SpinWidget:new({
        title_text = "Niveau de difficulté",
        value = self:niveau_propre(self.config.niveau),
        value_min = e.min,
        value_max = e.max,
        value_step = e.pas,
        value_hold_step = e.pas * 2,
        modal = true,
        callback = function(w)
          return poser_niveau(w.value)
        end
      })
      return UIManager:show(etape)
    end
    poser_delai = function(d)
      self.config.delai = d
      Reglages.sauver(self.def.nom, {
        delai = d
      })
      self:sauver_config()
      trace(self.def.nom, ": delai", d)
      return principal()
    end
    choisir_delai = function()
      fermer()
      local lignes = {
        {
          {
            text = "Reponse immediate",
            callback = function()
              return poser_delai(0)
            end
          }
        },
        {
          {
            text = "Reponse apres 0,3 s",
            callback = function()
              return poser_delai(0.3)
            end
          }
        },
        {
          {
            text = "Reponse apres 1 s",
            callback = function()
              return poser_delai(1)
            end
          }
        }
      }
      etape = ButtonDialog:new({
        title = self.def.titre,
        modal = true,
        buttons = lignes
      })
      return UIManager:show(etape)
    end
    choisir_taille = function()
      fermer()
      local lignes = {
        {
          {
            text = "Taille des icônes : petite",
            callback = function()
              return self:appliquer_taille_icone(48)
            end
          }
        },
        {
          {
            text = "Taille des icônes : moyenne",
            callback = function()
              return self:appliquer_taille_icone(64)
            end
          }
        },
        {
          {
            text = "Taille des icônes : grande",
            callback = function()
              return self:appliquer_taille_icone(88)
            end
          }
        }
      }
      etape = ButtonDialog:new({
        title = self.def.titre,
        modal = true,
        buttons = lignes
      })
      return UIManager:show(etape)
    end
    basculer_aide = function(num)
      local aide = self.config.aide or {
        j1 = false,
        j2 = false
      }
      aide = {
        j1 = aide.j1 and true or false,
        j2 = aide.j2 and true or false
      }
      aide["j" .. tostring(num)] = not aide["j" .. tostring(num)]
      self.config.aide = aide
      Reglages.sauver(self.def.nom, {
        aide = aide
      })
      trace(self.def.nom, ": mouvements possibles joueur " .. tostring(num), (aide["j" .. tostring(num)] and "oui") or "non")
      self:redessiner()
      return choisir_aide()
    end
    choisir_aide = function()
      fermer()
      local aide = self.config.aide or {
        j1 = false,
        j2 = false
      }
      local etat
      etat = function(v)
        return v and "oui" or "non"
      end
      local noms = self:noms_camps()
      local n1, n2 = noms[1], noms[2]
      local lignes = nil
      if self.config.machine then
        local moi = self.config.joueur or 1
        lignes = {
          {
            {
              text = "Afficher mes mouvements possibles : " .. tostring(etat(aide["j" .. tostring(moi)])),
              callback = function()
                return basculer_aide(moi)
              end
            }
          }
        }
      else
        lignes = {
          {
            {
              text = tostring(majuscule(n1)) .. " : " .. tostring(etat(aide.j1)),
              callback = function()
                return basculer_aide(1)
              end
            }
          },
          {
            {
              text = tostring(majuscule(n2)) .. " : " .. tostring(etat(aide.j2)),
              callback = function()
                return basculer_aide(2)
              end
            }
          }
        }
      end
      etape = ButtonDialog:new({
        title = self.def.titre,
        modal = true,
        buttons = lignes
      })
      return UIManager:show(etape)
    end
    texte_analyse_fond = function()
      local actif = (Reglages.charger(self.def.nom)).analyse_fond
      return tostring(actif and "[x]" or "[ ]") .. " Analyse en arrière-plan"
    end
    basculer_analyse_fond = function()
      local actif = (Reglages.charger(self.def.nom)).analyse_fond
      actif = not actif
      Reglages.sauver(self.def.nom, {
        analyse_fond = actif
      })
      trace(self.def.nom, ": analyse en arrière-plan", actif)
      principal()
      return true
    end
    texte_eval_coup = function()
      local r = Reglages.charger(self.def.nom)
      return (tostring(r.eval_coup and "[x]" or "[ ]") .. " Évaluer chaque coup") .. (r.analyse_fond and "" or " (nécessite l'analyse en arrière-plan)")
    end
    texte_meilleur_coup = function()
      local r = Reglages.charger(self.def.nom)
      return (tostring(r.meilleur_coup and "[x]" or "[ ]") .. " Montrer le meilleur coup") .. (r.analyse_fond and "" or " (nécessite l'analyse en arrière-plan)")
    end
    basculer_option = function(cle)
      local r = Reglages.charger(self.def.nom)
      r[cle] = not r[cle]
      Reglages.sauver(self.def.nom, {
        [cle] = r[cle]
      })
      trace(self.def.nom, ": " .. tostring(cle), r[cle])
      principal()
      return true
    end
    basculer_eval_coup = function()
      return basculer_option("eval_coup")
    end
    basculer_meilleur_coup = function()
      return basculer_option("meilleur_coup")
    end
    principal = function()
      fermer()
      local lignes = { }
      if self:machine_possible() then
        local etat
        if self.config.machine then
          etat = "[x]"
        else
          etat = "[ ]"
        end
        lignes[#lignes + 1] = {
          {
            text = tostring(etat) .. " Un joueur",
            callback = basculer_unjoueur
          }
        }
      end
      if self.config.machine then
        lignes[#lignes + 1] = {
          {
            text = texte_couleur(),
            callback = choisir_couleur
          }
        }
        lignes[#lignes + 1] = {
          {
            text = self:texte_niveau(),
            callback = choisir_niveau
          }
        }
      end
      lignes[#lignes + 1] = {
        {
          text = "Mouvements possibles…",
          callback = choisir_aide
        }
      }
      if self.def.coups then
        lignes[#lignes + 1] = {
          {
            text = texte_analyse_fond(),
            callback = basculer_analyse_fond
          }
        }
      end
      if self.def.coups then
        lignes[#lignes + 1] = {
          {
            text = texte_eval_coup(),
            callback = basculer_eval_coup
          }
        }
      end
      if self.def.coups then
        lignes[#lignes + 1] = {
          {
            text = texte_meilleur_coup(),
            callback = basculer_meilleur_coup
          }
        }
      end
      lignes[#lignes + 1] = {
        {
          text = texte_delai(),
          callback = choisir_delai
        }
      }
      lignes[#lignes + 1] = {
        {
          text = "Taille des icônes",
          callback = choisir_taille
        }
      }
      if self.def.reglages_extra then
        local _list_0 = self.def.reglages_extra(self)
        for _index_0 = 1, #_list_0 do
          local l = _list_0[_index_0]
          lignes[#lignes + 1] = l
        end
      end
      etape = ButtonDialog:new({
        title = self.def.titre,
        modal = true,
        buttons = lignes
      })
      return UIManager:show(etape)
    end
    self._fermer_reglages = fermer
    principal()
    return true
  end
  _with_0.fermer_reglages = function(self)
    if self._fermer_reglages then
      self:_fermer_reglages()
    end
    return true
  end
  _with_0.joueur_aide = function(self)
    local jaf = self.def.joueur_au_trait
    local j
    if self.config.machine then
      j = self.config.joueur
    else
      j = (jaf and jaf() or self.config.joueur)
    end
    if not (j == 1 or j == 2) then
      j = self.config.joueur or 1
    end
    return j
  end
  _with_0.ctx = function(self)
    local aide = self.config.aide or {
      j1 = false,
      j2 = false
    }
    local j = self:joueur_aide()
    local pt = false
    if not self.config.machine then
      local trait = (self.def.joueur_au_trait and self.def.joueur_au_trait() or self.config.joueur) or 1
      local haut = self.def.joueur_haut or 2
      if self.orien then
        haut = 3 - haut
      end
      pt = trait == haut
    end
    return {
      nuit = Device.screen.night_mode,
      orientation = self.orien,
      u = self.u,
      aide = aide["j" .. tostring(j)] and true or false,
      pieces_tournees = pt
    }
  end
  _with_0.lignes_analyse = function(self)
    local lignes = { }
    if not (self.fond and self.def and self.def.coups) then
      return lignes
    end
    local r = Reglages.charger(self.def.nom)
    local eval_coup = r.eval_coup
    local meilleur = r.meilleur_coup
    if not (eval_coup or meilleur) then
      return lignes
    end
    if not (r.analyse_fond) then
      return lignes
    end
    local ok_c, coups = pcall((function()
      return self.def.coups()
    end))
    if not (ok_c and type(coups) == "table") then
      return lignes
    end
    local n = #coups
    if n < 1 then
      return lignes
    end
    local ok_e, res = pcall((function()
      return self.fond:evals_pour(coups)
    end))
    if not (ok_e and type(res) == "table") then
      return lignes
    end
    local evals = res.evals or { }
    local ev_avant = evals[n]
    local ev_apres = evals[n + 1]
    if not (ev_avant and ev_apres) then
      return lignes
    end
    local traits = res.traits or { }
    local trait_avant = traits[n]
    local ok_a, annotations = pcall(Analyse.classer, {
      ev_avant,
      ev_apres
    }, {
      coups[n]
    }, {
      trait = function(k)
        return trait_avant or 1
      end
    })
    local a = ok_a and type(annotations) == "table" and annotations[1] or nil
    if not (a) then
      return lignes
    end
    local qualification
    if eval_coup then
      qualification = Annotations.libelle_classe(a)
    else
      qualification = nil
    end
    local coup
    if meilleur and a.meilleur and a.coup and a.meilleur ~= a.coup then
      coup = "meilleur : " .. tostring(a.meilleur)
    end
    if qualification and coup then
      lignes[#lignes + 1] = tostring(qualification) .. " — " .. tostring(coup)
    else
      if qualification then
        lignes[#lignes + 1] = qualification
      else
        if coup then
          lignes[#lignes + 1] = coup
        end
      end
    end
    return lignes
  end
  _with_0.statut = function(self)
    local lignes = self.def.texte_statut() or { }
    local _list_0 = self:lignes_analyse()
    for _index_0 = 1, #_list_0 do
      local l = _list_0[_index_0]
      lignes[#lignes + 1] = l
    end
    if self.def.noter_dernier then
      local texte = self.def.noter_dernier()
      if texte and texte ~= "" then
        lignes[#lignes + 1] = texte
      end
    end
    if self.machine_reflechit then
      lignes[#lignes + 1] = "La machine réfléchit…"
    end
    return table.concat(lignes, "\n")
  end
  _with_0.apres_eval_fond = function(self)
    if self._fenetre_fermee then
      return false
    end
    local t = self:statut()
    if not (self.texte and t ~= self._statut_affiche) then
      return false
    end
    self._statut_affiche = t
    self.texte:setText(t)
    UIManager:setDirty(self, function()
      return "ui", (self.texte.dimen or (self[1] and self[1][1] and self[1][1].dimen))
    end)
    return true
  end
  _with_0.redessiner = function(self)
    self.def.dessiner(self.bb, self.u, self:ctx())
    self:_dessiner_apercu()
    self:apres_eval_fond()
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    self:_archiver_si_finie()
    return true
  end
  _with_0._maj_barre = function(self)
    if not (self.barre) then
      return 
    end
    if not (self.barre) then
      return 
    end
    local annuler = self.barre.boutons[2]
    if annuler then
      annuler.actif = self:peut_annuler()
      annuler.dim = not annuler.actif
      if annuler.icone_widget then
        annuler.icone_widget.dim = annuler.dim
      end
    end
    if self.def.extra_actif then
      local _list_0 = self.barre.boutons
      for _index_0 = 1, #_list_0 do
        local b = _list_0[_index_0]
        if b.action == "extra" then
          b.actif = self.def.extra_actif(b.nom)
          b.dim = not b.actif
          if b.icone_widget then
            b.icone_widget.dim = b.dim
          end
        end
      end
    end
    return true
  end
  _with_0.rafraichir_barre = function(self)
    if not (self.barre and self.groupe) then
      return false
    end
    self.barre = Barre.construire({
      disposition = self.disposition,
      peut_annuler = self:peut_annuler(),
      extras = self:_extras()
    })
    self.groupe[#self.groupe] = Barre.widget(self.barre)
    self:init_gestes()
    self:_maj_barre()
    self:redessiner()
    return true
  end
  _with_0.vers_case = function(self, x, y)
    local p = self.disposition.plateau
    local c = 1 + floor((x - p.x) / self.u)
    local r = 1 + floor((y - p.y) / self.u)
    c = max(1, min(self.def.colonnes, c))
    r = max(1, min(self.def.lignes, r))
    if self.orien then
      c, r = Notation.pivoter(c, r, self.def.colonnes, self.def.lignes)
    end
    return {
      c,
      r
    }
  end
  _with_0._dans_plateau = function(self, x, y)
    local p = self.disposition.plateau
    return x >= p.x and x < p.x + p.w and y >= p.y and y < p.y + p.h
  end
  _with_0.taps_bloques = function(self)
    return self.config.machine and (self.machine_reflechit or not self.def.cote_humain(self.config))
  end
  _with_0.jouer_humain = function(self, fn)
    local avant = self.def.exporter()
    local change = fn()
    if change then
      self.historique:pousser(avant)
      trace(self.def.nom, ": coup joué")
      self:sauver()
    end
    self:_maj_barre()
    self:redessiner()
    if change then
      self:tour()
    end
    return true
  end
  _with_0._coup_humain = function(self, x, y)
    local c, r
    do
      local _obj_0 = self:vers_case(x, y)
      c, r = _obj_0[1], _obj_0[2]
    end
    return self:jouer_humain(function()
      return self.def.tap(c, r)
    end)
  end
  _with_0.action_bouton = function(self, action)
    local _exp_0 = action
    if "nouvelle_partie" == _exp_0 then
      self:ouvrir_nouvelle_partie()
    elseif "annuler" == _exp_0 then
      if self:peut_annuler() then
        self:annuler()
      end
    elseif "reglages" == _exp_0 then
      self:ouvrir_reglages()
    elseif "regles" == _exp_0 then
      self:ouvrir_regles()
    elseif "parties" == _exp_0 then
      self:ouvrir_parties()
    elseif "quitter" == _exp_0 then
      UIManager:close(self)
    end
    return true
  end
  _with_0.onTap = function(self, _, g)
    local pos = g.pos
    local x = pos.x or pos[1]
    local y = pos.y or pos[2]
    trace(self.def.nom, ": tap", math.floor(x), math.floor(y))
    local b = Barre.trouver(self.barre, x, y)
    if b then
      trace(self.def.nom, ": bouton", b.nom)
      if b.action == "extra" then
        if self.def.action_extra then
          self.def.action_extra(b.nom, self)
        elseif Barre.declencher(b) then
          self:_maj_barre()
          self:sauver()
          self:redessiner()
        end
      else
        self:action_bouton(b.action)
      end
      return true
    end
    if self:_dans_plateau(x, y) then
      if self:taps_bloques() then
        return true
      end
      self:_coup_humain(x, y)
    end
    return true
  end
  _with_0.onHold = function(self, _, g)
    local pos = g.pos
    local x = pos.x or pos[1]
    local y = pos.y or pos[2]
    local b = Barre.trouver(self.barre, x, y)
    if b then
      trace(self.def.nom, ": appui long", b.nom)
      Barre.afficher_nom(b.nom)
      return true
    end
    if self.def.appui_long and self:_dans_plateau(x, y) then
      local c, r
      do
        local _obj_0 = self:vers_case(x, y)
        c, r = _obj_0[1], _obj_0[2]
      end
      trace(self.def.nom, ": appui long plateau", c, r)
      self.def.appui_long(c, r)
      self:redessiner()
    end
    return true
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self[1] and self[1][1] and self[1][1].dimen
    end)
    if self.barre then
      local _list_0 = self.barre.boutons
      for _index_0 = 1, #_list_0 do
        local b = _list_0[_index_0]
        trace(self.def.nom, ": bouton", b.nom, b.rect.x, b.rect.y, b.rect.w, b.rect.h)
      end
    end
    return true
  end
  _with_0.onCloseWidget = function(self)
    if self.def.avant_fermeture then
      self.def.avant_fermeture(self)
    end
    self:_annuler_reflexion()
    self._fenetre_fermee = true
    if self.fond then
      self.fond:fermer()
    end
    self.ges_events = { }
    UIManager:setDirty(nil, "full")
    return true
  end
  BasePlateau = _with_0
end
BasePlateau.etendre = function(def)
  assert(def and def.nom, "bg_plateau : def.nom requis")
  assert(def.colonnes and def.lignes, "bg_plateau : def.colonnes/lignes requis")
  return BasePlateau:extend({
    def = def
  })
end
return {
  BasePlateau = BasePlateau
}

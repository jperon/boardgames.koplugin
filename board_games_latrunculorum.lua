local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local TopContainer = require("ui/widget/container/topcontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Button = require("ui/widget/button")
local _ = require("gettext")
local floor, min
do
  local _obj_0 = math
  floor, min = _obj_0.floor, _obj_0.min
end
local open
open = io.open
local Latrunculorum = require("ai_latrunculorum")
local BGOuverture = require("bg_ouverture")
local Ouverture = BGOuverture.Ouverture
local Reglages = BGOuverture.Reglages
local JEU = "latrunculorum"
local joueurs = {
  'blancs',
  'noirs'
}
local dbg
dbg = function(msg)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.dbg then
    return logger.dbg(msg)
  end
end
local CHEMIN_JEU
do
  local ok, DataStorage = pcall(require, "datastorage")
  CHEMIN_JEU = ok and tostring(DataStorage:getDataDir()) .. "/latrunculorum_machine.sav"
end
local CHEMIN_CONFIG
do
  local ok, DataStorage = pcall(require, "datastorage")
  CHEMIN_CONFIG = ok and tostring(DataStorage:getDataDir()) .. "/latrunculorum_config.sav"
end
local Logique
do
  local _with_0 = { }
  _with_0.idx = function(x, y)
    return (y - 1) * 8 + x
  end
  _with_0.nouvelle = function(opts)
    if opts == nil then
      opts = { }
    end
    return {
      jeu = Latrunculorum.nouveau(opts),
      depart = nil,
      chemin = { }
    }
  end
  _with_0.coups_depart = function(etat)
    local d = etat.depart
    if not (d) then
      return { }
    end
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = etat.jeu:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.type == "tour" and c.depart[1] == d[1] and c.depart[2] == d[2] then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end
  local prefixe
  prefixe = function(c, prefixe_)
    if #c.chemin < #prefixe_ then
      return false
    end
    for k = 1, #prefixe_ do
      local s = c.chemin[k]
      if not (s[1] == prefixe_[k][1] and s[2] == prefixe_[k][2]) then
        return false
      end
    end
    return true
  end
  local egal
  egal = function(a, b)
    if not (#a == #b) then
      return false
    end
    for k = 1, #a do
      if not (a[k][1] == b[k][1] and a[k][2] == b[k][2]) then
        return false
      end
    end
    return true
  end
  _with_0.destinations = function(etat)
    local res, vu = { }, { }
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local _continue_0 = false
      repeat
        local c = _list_0[_index_0]
        if not (prefixe(c, etat.chemin)) then
          _continue_0 = true
          break
        end
        local s = c.chemin[#etat.chemin + 1]
        if not (s) then
          _continue_0 = true
          break
        end
        local k = s[1] * 100 + s[2]
        if not (vu[k]) then
          vu[k] = true
          res[#res + 1] = {
            s[1],
            s[2]
          }
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
    return res
  end
  _with_0.coup_pour = function(etat, chemin)
    if #chemin == 0 then
      return nil
    end
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if egal(c.chemin, chemin) then
        return c
      end
    end
    return nil
  end
  _with_0.suite = function(etat, chemin)
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if #c.chemin > #chemin and prefixe(c, chemin) then
        return true
      end
    end
    return false
  end
  _with_0.coup_chemin = function(etat)
    return Logique.coup_pour(etat, etat.chemin)
  end
  _with_0.terminer = function(etat)
    local coup = Logique.coup_chemin(etat)
    if coup then
      etat.jeu:jouer(coup)
      etat.depart, etat.chemin = nil, { }
      return {
        message = nil,
        joue = true
      }
    end
    return {
      message = nil,
      joue = false
    }
  end
  _with_0.selectionner = function(etat, x, y)
    etat.depart = {
      x,
      y
    }
    etat.chemin = { }
    return true
  end
  _with_0.position_courante = function(etat)
    if not (etat.depart) then
      return nil
    end
    return etat.chemin[#etat.chemin] or etat.depart
  end
  _with_0.tap = function(etat, bx, by)
    local jeu = etat.jeu
    if jeu:fin() ~= nil then
      return {
        message = Logique.etat_texte(etat, {
          joue = false
        })
      }
    end
    if jeu.phase == 1 then
      local _list_0 = jeu:coups()
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        if c.x == bx and c.y == by then
          jeu:jouer(c)
          return {
            message = nil,
            joue = true
          }
        end
      end
      return {
        message = _("Case occupée ou hors limite."),
        joue = false
      }
    end
    if not (etat.depart) then
      if jeu.b[Logique.idx(bx, by)] == jeu.trait then
        Logique.selectionner(etat, bx, by)
        return {
          message = nil,
          joue = false
        }
      end
      if jeu.b[Logique.idx(bx, by)] ~= 0 then
        return {
          message = _("Ce n'est pas votre pièce."),
          joue = false
        }
      end
      return {
        message = _("Sélectionnez une de vos pièces."),
        joue = false
      }
    end
    local dests = Logique.destinations(etat)
    for _index_0 = 1, #dests do
      local d = dests[_index_0]
      if d[1] == bx and d[2] == by then
        local nouveau
        do
          local _accum_0 = { }
          local _len_0 = 1
          local _list_0 = etat.chemin
          for _index_1 = 1, #_list_0 do
            local v = _list_0[_index_1]
            _accum_0[_len_0] = v
            _len_0 = _len_0 + 1
          end
          nouveau = _accum_0
        end
        nouveau[#nouveau + 1] = {
          bx,
          by
        }
        if not Logique.suite(etat, nouveau) then
          local coup = Logique.coup_pour(etat, nouveau)
          if coup then
            jeu:jouer(coup)
            etat.depart, etat.chemin = nil, { }
            return {
              message = nil,
              joue = true
            }
          end
        end
        etat.chemin = nouveau
        local msg = Logique.suite(etat, nouveau) and _("Enchaînez ou terminez.") or nil
        return {
          message = msg,
          joue = false
        }
      end
    end
    if bx == etat.depart[1] and by == etat.depart[2] then
      etat.depart, etat.chemin = nil, { }
      return {
        message = nil,
        joue = false
      }
    end
    local cur = etat.chemin[#etat.chemin]
    if cur and cur[1] == bx and cur[2] == by then
      local coup = Logique.coup_chemin(etat)
      if coup then
        jeu:jouer(coup)
        etat.depart, etat.chemin = nil, { }
        return {
          message = nil,
          joue = true
        }
      end
    end
    if jeu.b[Logique.idx(bx, by)] == jeu.trait then
      Logique.selectionner(etat, bx, by)
      return {
        message = nil,
        joue = false
      }
    end
    return {
      message = _("Destination invalide."),
      joue = false
    }
  end
  local compte
  compte = function(jeu, c)
    local n = 0
    for i = 1, 64 do
      if jeu.b[i] == c then
        n = n + 1
      end
    end
    return n
  end
  _with_0.fin_texte = function(vainqueur)
    if vainqueur == "nul" then
      return _("Match nul.")
    end
    if vainqueur == 1 then
      return _("Les blancs gagnent.")
    end
    return _("Les noirs gagnent.")
  end
  _with_0.etat_texte = function(etat)
    local jeu = etat.jeu
    local txt = "Latrunculorum\n"
    local f = jeu:fin()
    if f ~= nil then
      return txt .. Logique.fin_texte(jeu:vainqueur()) .. "\n" .. ("Fin : " .. tostring(jeu:raison_fin())) .. "\n"
    end
    if jeu.phase == 1 then
      txt = txt .. "Phase 1 — Pose\n"
      txt = txt .. "Blancs " .. tostring(jeu.pp[1]) .. "/20, Noirs " .. tostring(jeu.pp[2]) .. "/20\n"
      return txt .. tostring(joueurs[jeu.trait]) .. " posent.\n"
    end
    txt = txt .. "Phase 2 — C'est aux " .. tostring(joueurs[jeu.trait]) .. ".\n"
    txt = txt .. "Blancs " .. tostring(compte(jeu, 1)) .. ", Noirs " .. tostring(compte(jeu, 2)) .. "\n"
    local code_ret = jeu.trait + 2
    local nb_ret = 0
    for i = 1, 64 do
      if jeu.b[i] == code_ret then
        nb_ret = nb_ret + 1
      end
    end
    if nb_ret > 0 then
      txt = txt .. "Retirez vos pièces capturées.\n"
    end
    if etat.depart then
      local cur = Logique.position_courante(etat)
      txt = txt .. "Pièce " .. tostring(cur[1]) .. "," .. tostring(cur[2]) .. " sélectionnée.\n"
      if #etat.chemin > 0 then
        txt = txt .. ((Logique.continuable(etat)) and "Enchaînement en cours. Pour jouer : terminez.\n" or "")
      end
    end
    return txt
  end
  _with_0.continuable = function(etat)
    return #etat.chemin > 0 and Logique.suite(etat, etat.chemin)
  end
  _with_0.vers_jeu = function(cx, cy, retourne)
    if retourne then
      return {
        9 - cx,
        9 - cy
      }
    end
    return {
      cx,
      cy
    }
  end
  _with_0.vers_ecran = function(x, y, retourne)
    if retourne then
      return {
        9 - x,
        9 - y
      }
    end
    return {
      x,
      y
    }
  end
  _with_0.largeur_panneau = function(screen_w, padding)
    return screen_w - 2 * padding
  end
  _with_0.grouper_boutons = function(largeurs, dispo, espacement)
    espacement = espacement or 0
    local rangees, courante = { }, { }
    local largeur_courante = 0
    for i = 1, #largeurs do
      local w = largeurs[i]
      local ajout = (#courante == 0) and w or (espacement + w)
      if #courante > 0 and largeur_courante + ajout > dispo then
        rangees[#rangees + 1] = courante
        courante, largeur_courante = {
          i
        }, w
      else
        courante[#courante + 1] = i
        largeur_courante = largeur_courante + ajout
      end
    end
    if #courante > 0 then
      rangees[#rangees + 1] = courante
    end
    return rangees
  end
  _with_0.plan_zone_basse = function(screen_w, padding, largeurs, espacement)
    espacement = espacement or padding
    local dispo = Logique.largeur_panneau(screen_w, padding)
    local groupes = Logique.grouper_boutons(largeurs, dispo, espacement)
    local rangees = { }
    for _index_0 = 1, #groupes do
      local g = groupes[_index_0]
      local largeur = 0
      for k, i in ipairs(g) do
        largeur = largeur + largeurs[i]
        if k > 1 then
          largeur = largeur + espacement
        end
      end
      rangees[#rangees + 1] = largeur
    end
    local tient = dispo <= screen_w
    for _index_0 = 1, #rangees do
      local w = rangees[_index_0]
      if w > screen_w then
        tient = false
      end
    end
    return {
      dispo = dispo,
      groupes = groupes,
      rangees = rangees,
      tient = tient
    }
  end
  Logique = _with_0
end
local Screen = Device.screen
local Plateau
do
  local _with_0 = InputContainer:extend({
    modal = true,
    parent = nil,
    width = Screen:getWidth(),
    height = Screen:getHeight()
  })
  _with_0.init = function(self)
    if not Device:isTouchDevice() then
      return 
    end
    local padding = Size.padding.fullscreen
    local screen_h, screen_w = Screen:getHeight(), Screen:getWidth()
    local vertical = screen_h > screen_w
    local size = 0
    if vertical then
      size = min(screen_w - 2 * padding, (screen_h - 100) - 2 * padding)
    else
      size = min(screen_h - 2 * padding, (screen_w - 200) - 2 * padding)
    end
    local u = size / 8
    local face = Font:getFace("scfont", 24)
    local bb = Blitbuffer.new(size, size)
    bb:fill(Blitbuffer.COLOR_WHITE)
    self.ges_events.Tap = {
      GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = 0,
          y = 0,
          w = screen_w,
          h = screen_h
        })
      })
    }
    local zone = Geom:new({
      x = vertical and 0 or screen_w - (screen_w - size) / 2,
      y = vertical and (screen_h - (screen_h - size) / 2) or 0,
      w = vertical and size or size / 2,
      h = vertical and size / 2 or size
    })
    self.ges_events.TapClose = {
      GestureRange:new({
        ges = "tap",
        range = zone
      })
    }
    local panneau_w = Logique.largeur_panneau(screen_w, padding)
    self.bb, self.padding, self.u = bb, padding, u
    self.plateau_x, self.plateau_y = padding, padding
    self.plateau = ImageWidget:new({
      image = bb
    })
    self.status = TextBoxWidget:new({
      w = panneau_w,
      face = face,
      text = "Latrunculorum\n"
    })
    self.terminer_btn = Button:new({
      text = _("Terminer"),
      callback = function(self)
        Logique.terminer(self.etat)
        return self:apres_coup()
      end
    })
    local nouvelle_btn = Ouverture.bouton_nouvelle_partie({
      rappel = function()
        return self:nouvelle_partie()
      end
    })
    local close_btn = Button:new({
      text = "X",
      callback = function()
        return self:onTapClose()
      end
    })
    local spacer = WidgetContainer:new({
      dimen = Geom:new({
        h = 0,
        w = self.padding
      })
    })
    local liste_boutons = {
      self.terminer_btn,
      nouvelle_btn,
      close_btn
    }
    local largeurs
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #liste_boutons do
        local b = liste_boutons[_index_0]
        _accum_0[_len_0] = (b.dimen and b.dimen.w) or 0
        _len_0 = _len_0 + 1
      end
      largeurs = _accum_0
    end
    local plan = Logique.plan_zone_basse(screen_w, padding, largeurs, padding)
    local rangees_boutons
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = plan.groupes
      for _index_0 = 1, #_list_0 do
        local g = _list_0[_index_0]
        local rang = { }
        for k, i in ipairs(g) do
          rang[#rang + 1] = liste_boutons[i]
          if k < #g then
            rang[#rang + 1] = spacer
          end
        end
        local _value_0 = HorizontalGroup:new(rang)
        _accum_0[_len_0] = _value_0
        _len_0 = _len_0 + 1
      end
      rangees_boutons = _accum_0
    end
    local zone_boutons = VerticalGroup:new(rangees_boutons)
    local right_content = vertical and VerticalGroup:new({
      self.status,
      spacer,
      zone_boutons
    } or VerticalGroup:new({
      zone_boutons,
      self.status
    }))
    local main
    if vertical then
      main = VerticalGroup:new({
        TopContainer:new({
          dimen = Geom:new({
            h = size,
            w = screen_w
          }),
          self.plateau
        }),
        CenterContainer:new({
          dimen = Geom:new({
            h = screen_h - size,
            w = screen_w
          }),
          right_content
        })
      })
    else
      main = HorizontalGroup:new({
        TopContainer:new({
          dimen = Geom:new({
            h = screen_h,
            w = size
          }),
          self.plateau
        }),
        WidgetContainer:new({
          dimen = Geom:new({
            h = 0,
            w = 2 * self.padding
          })
        }),
        CenterContainer:new({
          dimen = Geom:new({
            h = screen_h,
            w = screen_w - size - 4 * self.padding
          }),
          right_content
        })
      })
    end
    self[1] = FrameContainer:new({
      background = Blitbuffer.COLOR_WHITE,
      WidgetContainer:new({
        dimen = Geom:new({
          h = screen_h,
          w = screen_w
        }),
        main
      })
    })
    return self:ouvrir()
  end
  _with_0.ouvrir = function(self)
    local defauts = Reglages.charger(JEU)
    local jeu = self:lire_sauvegarde()
    local existe = jeu ~= nil and #jeu.pile > 0
    local config = self:lire_config()
    local finie = existe and jeu:vainqueur() ~= nil
    local choix = Ouverture.choisir({
      existe = existe,
      finie = finie,
      config = config,
      defauts = defauts
    })
    dbg("latrunculorum : ouverture " .. tostring(choix.mode))
    if choix.mode == "reprendre" then
      self.etat = {
        jeu = jeu,
        depart = nil,
        chemin = { }
      }
    else
      self.etat = Logique.nouvelle()
      self.message_actuel = nil
    end
    self:appliquer_config(choix.config)
    return true
  end
  _with_0.lire_sauvegarde = function(self)
    if not (CHEMIN_JEU) then
      return nil
    end
    local f = open(CHEMIN_JEU)
    if not (f) then
      return nil
    end
    local txt = f:read("*a")
    f:close()
    local ok, jeu = pcall(function()
      return Latrunculorum.importer(txt)
    end)
    return (ok and jeu) or nil
  end
  _with_0.nouvelle_partie = function(self)
    if self:doit_confirmer() then
      self:confirmer_abandon(function()
        return self:lancer_dialogue()
      end)
    else
      self:lancer_dialogue()
    end
    return true
  end
  _with_0.doit_confirmer = function(self)
    if not (self.etat and self.etat.jeu) then
      return false
    end
    return Ouverture.doit_confirmer({
      coups_joues = #self.etat.jeu.pile,
      finie = self.etat.jeu:vainqueur() ~= nil
    })
  end
  _with_0.confirmer_abandon = function(self, suite)
    local ok, ConfirmBox = pcall(require, "ui/widget/confirmbox")
    if not (ok and ConfirmBox) then
      return suite()
    end
    self:fermer_adversaire()
    UIManager:show(ConfirmBox:new({
      text = _("Abandonner la partie en cours ?"),
      ok_text = _("Abandonner"),
      cancel_text = _("Continuer"),
      modal = true,
      ok_callback = function()
        return suite()
      end,
      cancel_callback = function()
        return self:jouer_machine()
      end
    }))
    return true
  end
  _with_0.lancer_dialogue = function(self)
    self:fermer_adversaire()
    local defauts = Reglages.charger(JEU)
    local ok, dlg = pcall(require, "dialogue_partie")
    if ok and type(dlg) == "table" and dlg.ouvrir then
      self = self
      dlg.ouvrir({
        titre = _("Latrunculorum"),
        niveau = defauts.niveau or 5,
        machine_possible = true,
        rappel = function(cfg)
          self:appliquer_config(cfg)
          return Reglages.sauver(JEU, {
            niveau = self.niveau,
            joueur = self.couleur_humain
          })
        end
      })
    else
      self.etat = Logique.nouvelle()
      self:appliquer_config({
        machine = false,
        joueur = 1,
        niveau = defauts.niveau or 5
      })
    end
    return true
  end
  _with_0.appliquer_config = function(self, cfg)
    cfg = cfg or { }
    self:fermer_adversaire()
    self.etat = self.etat or Logique.nouvelle()
    self.machine = cfg.machine and true or false
    self.couleur_humain = cfg.joueur or 1
    self.niveau = cfg.niveau or self.niveau or 5
    self.retourne = self.machine and self.couleur_humain == 2
    self.couleur_machine = self.couleur_humain == 1 and 2 or 1
    if self.machine then
      local AdversaireMod = require("adversaire")
      self.adversaire = AdversaireMod.nouveau({
        niveau = self.niveau,
        uim = UIManager
      })
    end
    self:dessinerPieces()
    self:sauver_config()
    return self:jouer_machine()
  end
  _with_0.fermer_adversaire = function(self)
    self.reflexion = false
    if self.adversaire then
      self.adversaire:annuler()
      self.adversaire:fermer()
      self.adversaire = nil
    end
  end
  _with_0.jouer_machine = function(self)
    if not (self.machine and self.adversaire) then
      return 
    end
    if self.reflexion then
      return 
    end
    if not (self.etat.jeu.trait == self.couleur_machine) then
      return 
    end
    if self.etat.jeu:fin() ~= nil then
      return 
    end
    self.reflexion = true
    self.message_actuel = _("La machine réfléchit…")
    self:dessinerPieces()
    return self.adversaire:reflechir(self.etat.jeu, function(coup)
      return self:reponse_machine(coup)
    end)
  end
  _with_0.reponse_machine = function(self, coup)
    self.reflexion = false
    if not (self.machine and self.adversaire) then
      return 
    end
    if coup then
      self.etat.jeu:jouer(coup)
      self.message_actuel = nil
    else
      self.message_actuel = _("La machine n'a pas trouvé de coup.")
    end
    return self:apres_coup()
  end
  _with_0.sauver = function(self)
    if not (CHEMIN_JEU) then
      return 
    end
    local f = open(CHEMIN_JEU, "w")
    if not (f) then
      return 
    end
    f:write(self.etat.jeu:exporter())
    return f:close()
  end
  _with_0.sauver_config = function(self)
    if not (CHEMIN_CONFIG) then
      return 
    end
    local f = open(CHEMIN_CONFIG, "w")
    if not (f) then
      return 
    end
    f:write("machine " .. tostring(self.machine and 1 or 0) .. "\n")
    f:write("joueur " .. tostring(self.couleur_humain or 1) .. "\n")
    f:write("niveau " .. tostring(self.niveau or 5) .. "\n")
    return f:close()
  end
  _with_0.lire_config = function(self)
    if not (CHEMIN_CONFIG) then
      return { }
    end
    local f = open(CHEMIN_CONFIG)
    if not (f) then
      return { }
    end
    local cfg = { }
    for ligne in f:lines() do
      local k, v = ligne:match("^(%S+)%s+(%S+)")
      if k == "machine" then
        cfg.machine = v == "1"
      elseif k == "joueur" then
        cfg.joueur = tonumber(v)
      elseif k == "niveau" then
        cfg.niveau = tonumber(v)
      end
    end
    f:close()
    return cfg
  end
  _with_0.apres_coup = function(self)
    self:dessinerPieces()
    self:sauver()
    return self:jouer_machine()
  end
  _with_0.dessinerPieces = function(self)
    local bb, u, etat = self.bb, self.u, self.etat
    bb:fill(Blitbuffer.COLOR_WHITE)
    local g = Blitbuffer.COLOR_GRAY
    local lg = Blitbuffer.COLOR_DARK_GRAY
    local blk = Blitbuffer.COLOR_BLACK
    local wht = Blitbuffer.COLOR_WHITE
    local jeu = etat.jeu
    for sy = 1, 8 do
      for sx = 1, 8 do
        local x, y
        do
          local _obj_0 = Logique.vers_jeu(sx, sy, self.retourne)
          x, y = _obj_0[1], _obj_0[2]
        end
        local couleur = (x + y) % 2 == 0 and g or lg
        bb:paintRect(floor((sx - 1) * u), floor((sy - 1) * u), floor(u), floor(u), couleur)
      end
    end
    for i = 0, 8 do
      bb:paintRect(0, floor(i * u), floor(8 * u), 1, blk)
      bb:paintRect(floor(i * u), 0, 1, floor(8 * u), blk)
    end
    for x = 1, 8 do
      for y = 1, 8 do
        local _continue_0 = false
        repeat
          local v = jeu.b[Logique.idx(x, y)]
          if v == 0 then
            _continue_0 = true
            break
          end
          local sx, sy
          do
            local _obj_0 = Logique.vers_ecran(x, y, self.retourne)
            sx, sy = _obj_0[1], _obj_0[2]
          end
          local cx = floor((sx - 0.5) * u)
          local cy = floor((sy - 0.5) * u)
          local r = floor(0.34 * u)
          local marquee = v == 3 or v == 4
          local base = marquee and (v - 2) or v
          local rempli = base == 1 and wht or blk
          local contour = base == 1 and blk or wht
          local color_piece
          if marquee then
            color_piece = Blitbuffer.COLOR_DARK_GRAY
          else
            color_piece = rempli
          end
          bb:paintCircle(cx, cy, r, color_piece)
          bb:paintCircle(cx, cy, r - 1, contour, nil)
          if marquee then
            bb:paintRect(cx - r, cy - floor(r / 6), 2 * r, floor(r / 3), blk)
            bb:paintRect(cx - r, cy + floor(r / 6), 2 * r, floor(r / 3), blk)
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
    end
    if etat.depart then
      local cur = Logique.position_courante(etat)
      local sx, sy
      do
        local _obj_0 = Logique.vers_ecran(cur[1], cur[2], self.retourne)
        sx, sy = _obj_0[1], _obj_0[2]
      end
      bb:paintRect(floor((sx - 1) * u + 2), floor((sy - 1) * u + 2), floor(u - 4), floor(u - 4), Blitbuffer.COLOR_GREEN)
      local _list_0 = Logique.destinations(etat)
      for _index_0 = 1, #_list_0 do
        local d = _list_0[_index_0]
        local dx, dy
        do
          local _obj_0 = Logique.vers_ecran(d[1], d[2], self.retourne)
          dx, dy = _obj_0[1], _obj_0[2]
        end
        bb:paintRect(floor((dx - 1) * u + u / 4), floor((dy - 1) * u + u / 4), floor(u / 2), floor(u / 2), Blitbuffer.COLOR_GREEN)
      end
    end
    local texte = Logique.etat_texte(etat)
    if self.message_actuel then
      texte = tostring(texte) .. tostring(self.message_actuel) .. "\n"
    end
    self.status:setText(texte)
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    return true
  end
  _with_0.onCloseWidget = function(self)
    self:fermer_adversaire()
    self.ges_events = { }
    return UIManager:setDirty(nil, "full")
  end
  _with_0.onTap = function(self, __, g)
    if self.reflexion then
      self.message_actuel = _("La machine réfléchit…")
      self:dessinerPieces()
      return true
    end
    if self.machine and self.etat.jeu.trait ~= self.couleur_humain then
      self.message_actuel = _("C'est à la machine de jouer.")
      self:dessinerPieces()
      return true
    end
    local x, y
    do
      local _obj_0 = g.pos
      x, y = _obj_0.x, _obj_0.y
    end
    local bx = 1 + floor((x - self.plateau_x) / self.u)
    local by = 1 + floor((y - self.plateau_y) / self.u)
    if bx >= 1 and bx <= 8 and by >= 1 and by <= 8 then
      local ex, ey
      do
        local _obj_0 = Logique.vers_jeu(bx, by, self.retourne)
        ex, ey = _obj_0[1], _obj_0[2]
      end
      local res = Logique.tap(self.etat, ex, ey)
      self.message_actuel = res.message
      if res.joue then
        self:apres_coup()
      elseif res.message then
        self:dessinerPieces()
      end
    end
    return true
  end
  _with_0.onShow = function(self)
    if self.plateau.dimen then
      self.plateau_x = self.plateau.dimen.x
      self.plateau_y = self.plateau.dimen.y
    end
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    return true
  end
  _with_0.onTapClose = function(self)
    self:fermer_adversaire()
    self:sauver()
    return UIManager:close(self)
  end
  Plateau = _with_0
end
return {
  Plateau = Plateau,
  Logique = Logique
}

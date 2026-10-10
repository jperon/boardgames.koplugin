local Blitbuffer = require("ffi/blitbuffer")
local CheckButton = require("ui/widget/checkbutton")
local Button = require("ui/widget/button")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local RenderText = require("ui/rendertext")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local dump = require("dump")
local time = require("ui/time")
local _ = require("gettext")
local realpath
realpath = require("ffi/util").realpath
local open
open = io.open
local floor, max, min
do
  local _obj_0 = math
  floor, max, min = _obj_0.floor, _obj_0.max, _obj_0.min
end
local format
format = string.format
local concat, remove
do
  local _obj_0 = table
  concat, remove = _obj_0.concat, _obj_0.remove
end
local ui_common = require("ui_common")
local jeu = require("bg_echecs")
local AdversaireUci = require("adversaire_uci")
local CoupsUci = require("coups_uci")
local Uci = require("bg_uci")
local Ouverture, Reglages
do
  local _obj_0 = require("bg_ouverture")
  Ouverture, Reglages = _obj_0.Ouverture, _obj_0.Reglages
end
local joueurs = {
  'blancs',
  'noirs'
}
local blancs, noirs = 1, 2
local dbg
dbg = function(...)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.dbg then
    return logger.dbg(...)
  end
end
local CHEMIN_CONFIG
do
  local ok
  ok, DataStorage = pcall(require, "datastorage")
  CHEMIN_CONFIG = ok and tostring(DataStorage:getDataDir()) .. "/chess_machine.sav"
end
local Screen = Device.screen
local size = 8
local u = 1 / size
local sum
sum = function(self)
  local res = self[1]
  for _index_0 = 2, #self do
    local v = self[_index_0]
    res = res + v
  end
  return res
end
local Chrono
do
  local _with_0 = { }
  _with_0.init = function(self, en_pause)
    self.en_pause = en_pause
    if not self[0] then
      self:reset()
    end
    return self
  end
  _with_0.reset = function(self, en_pause)
    self.en_pause = en_pause
    while remove(self) do
      local _scrap_0
      _scrap_0 = function() end
    end
    self[0] = time.now()
    self.t = self[0]
    self._pauses = self.en_pause and {
      {
        self[0]
      }
    } or { }
    return self:save()
  end
  _with_0.pause = function(self)
    self.en_pause = not self.en_pause
    local pause = self._pauses[#self._pauses]
    self.t = time.now()
    if not pause or #pause == 2 then
      self._pauses[#self._pauses + 1] = {
        self.t
      }
    else
      pause[2] = self.t
    end
    return self:save()
  end
  _with_0.pauses = function(self, t)
    return sum((function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self._pauses
      for _index_0 = 1, #_list_0 do
        local p = _list_0[_index_0]
        if p[2] and p[1] < t then
          _accum_0[_len_0] = p[2] - p[1]
          _len_0 = _len_0 + 1
        end
      end
      return _accum_0
    end)()) or 0
  end
  _with_0.delta = function(self, t)
    if t == nil then
      t = self.t
    end
    local delta, pauses = t - self[0], self:pauses(t)
    return delta - pauses or 0
  end
  _with_0.temps = function(self)
    if not self.en_pause then
      self.t = time.now()
    end
    local sec = time.split_s_us(self:delta())
    self:save()
    return format("%.2d:%.2d", sec / 60, sec % 60)
  end
  _with_0.save = function(self)
    do
      local _with_1 = open(tostring(realpath(DataStorage:getDataDir())) .. "/chess_chrono" .. tostring(self.name) .. ".sav", "w")
      _with_1:write(dump((function()
        local _tbl_0 = { }
        for k, v in pairs(self) do
          if type(v) ~= "function" then
            _tbl_0[k] = v
          end
        end
        return _tbl_0
      end)()))
      _with_1:close()
      return _with_1
    end
  end
  Chrono = _with_0
end
Chrono.__index = Chrono
setmetatable(Chrono, {
  __call = function(self, name, o)
    print(self, name, o)
    if not o then
      print(tostring(realpath(DataStorage:getDataDir())) .. "/chess_chrono" .. tostring(name) .. ".sav")
      do
        local f = open(tostring(realpath(DataStorage:getDataDir())) .. "/chess_chrono" .. tostring(name) .. ".sav")
        if f then
          local ctn = "return " .. tostring(f:read('*a'))
          f:close()
          o = ctn and load(ctn)()
          print(o.t)
        end
      end
    end
    o = o or { }
    o.name = name
    setmetatable(o, self)
    o:init()
    return o
  end
})
local Plateau
do
  local _with_0 = InputContainer:extend({
    modal = true,
    parent = nil,
    width = Screen:getWidth(),
    height = Screen:getHeight()
  })
  local gray, lightgray, white = Blitbuffer.COLOR_GRAY_B, Blitbuffer.COLOR_GRAY_D, Blitbuffer.COLOR_WHITE
  _with_0.init = function(self)
    if not Device:isTouchDevice() then
      return 
    end
    jeu:charger()
    self.joueur = jeu.joueur
    self.sans_verification = G_reader_settings:readSetting("chess_sans_verification", false)
    jeu.sans_verification = self.sans_verification
    local padding = Size.padding.fullscreen
    self.width, self.height = Screen:getWidth(), Screen:getHeight()
    local width, height = self.width - 2 * padding, self.height - 2 * padding
    local max_size
    size, max_size = min(width, height), .75 * max(width, height)
    if size > max_size then
      size = max_size
    end
    u = size / 9
    local coord_w = u / 2
    local coord_h = u / 2
    local plateau_size = u * 8
    local bb = Blitbuffer.new(coord_w + plateau_size + coord_w, coord_h + plateau_size + coord_h)
    bb:fill(Blitbuffer.COLOR_WHITE)
    self.ges_events.Tap = {
      GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = padding + coord_w,
          y = padding + coord_h,
          w = plateau_size,
          h = plateau_size
        })
      })
    }
    local face = Font:getFace("scfont", 24)
    local pieces_size = (self.width * self.height) ^ (1 / 3) / 128 * 72
    local pieces = Font:getFace("scfont", pieces_size)
    local coord_face = Font:getFace("scfont", u / 4)
    local vertical = self.height > self.width
    local zone = Geom:new({
      x = vertical and 0 or self.width - (self.width - size) / 2,
      y = vertical and (self.height - (self.height - size) / 2) or 0,
      w = vertical and size or size / 2,
      h = vertical and size / 2 or size
    })
    self.ges_events.TapClose = {
      GestureRange:new({
        ges = "tap",
        range = zone
      })
    }
    self.ges_events.Hold = {
      GestureRange:new({
        ges = "hold",
        range = zone
      })
    }
    self.bb, self.pieces, self.coord_face, self.padding, self.u, self.coord_w, self.coord_h = bb, pieces, coord_face, padding, u, coord_w, coord_h
    self.plateau = ImageWidget:new({
      image = bb
    })
    self.scores = TextBoxWidget:new({
      w = size,
      face = face,
      text = ""
    })
    local message_face = Font:getFace("scfont", 18)
    self.message = TextBoxWidget:new({
      w = size,
      face = message_face,
      text = "",
      fgcolor = Blitbuffer.COLOR_DARK_GRAY
    })
    local group = vertical and VerticalGroup or HorizontalGroup
    local vgroup = vertical and HorizontalGroup or VerticalGroup
    local buttons
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = {
        {
          "♕",
          jeu.Dame
        },
        {
          "♖",
          jeu.Tour
        },
        {
          "♘",
          jeu.Cavalier
        },
        {
          "♗",
          jeu.Fou
        }
      }
      for _index_0 = 1, #_list_0 do
        local p = _list_0[_index_0]
        _accum_0[_len_0] = Button:new({
          text = p[1],
          text_font_size = pieces_size / 1.5,
          text_font_bold = false,
          callback = function()
            jeu.a_promouvoir:promouvoir(p[2])
            jeu.a_promouvoir = nil
            self.spacer[1] = nil
            if self.promotion_en_attente then
              local d, a = self.promotion_en_attente[1], self.promotion_en_attente[2]
              self:ajouter_coup_uci(CoupsUci.vers_uci(d, a, p[2]))
              self.promotion_en_attente = nil
            end
            jeu:sauver()
            self:dessinerPieces()
            return self:jouer_machine()
          end,
          width = .1 * width
        })
        _len_0 = _len_0 + 1
      end
      buttons = _accum_0
    end
    self.spacer = WidgetContainer:new({
      dimen = Geom:new(vertical and {
        h = 3 * self.padding,
        w = size
      } or {
        w = 3 * self.padding,
        h = size
      })
    })
    self.buttons = HorizontalGroup:new(buttons)
    self.check = CheckButton:new({
      text = _("Sans vérification"),
      checked = self.sans_verification,
      single_line = true,
      width = size,
      parent = self,
      callback = function()
        self.sans_verification = self.check.checked
        jeu.sans_verification = self.sans_verification
        G_reader_settings:saveSetting("chess_sans_verification", self.sans_verification)
        G_reader_settings:close()
        self.message:setText(self.sans_verification and "Vérifications désactivées" or "Vérifications activées")
        return UIManager:setDirty(self, function()
          return "ui", self[1][1].dimen
        end)
      end
    })
    self.nouvelle = Ouverture.bouton_nouvelle_partie({
      texte = "Nouvelle partie…",
      rappel = function()
        return self:nouvelle_partie_bouton()
      end
    })
    self[1] = FrameContainer:new({
      background = Blitbuffer.COLOR_WHITE,
      WidgetContainer:new({
        dimen = Geom:new({
          h = self.height,
          w = self.width
        }),
        group:new({
          self.plateau,
          group:new({
            self.spacer,
            VerticalGroup:new({
              self.scores,
              self.message,
              self.check,
              self.nouvelle
            })
          })
        })
      })
    })
    self.init_chrono = function(reset)
      local chrono = {
        Chrono(blancs),
        Chrono(noirs)
      }
      for i, c in ipairs(chrono) do
        c:init(i == self.joueur)
      end
      self.afficher_chrono = function()
        self.scores:setText(concat((function()
          local _accum_0 = { }
          local _len_0 = 1
          for _index_0 = 1, #chrono do
            local c = chrono[_index_0]
            _accum_0[_len_0] = c:temps()
            _len_0 = _len_0 + 1
          end
          return _accum_0
        end)(), "\n"))
        UIManager:setDirty(self, function()
          return "ui", self.scores.dimen
        end)
        return UIManager:scheduleIn(10, self.afficher_chrono)
      end
      if reset then
        for i, c in ipairs(chrono) do
          c:reset(i == self.joueur)
        end
      end
      self.chrono = function()
        for _index_0 = 1, #chrono do
          local c = chrono[_index_0]
          c:pause()
        end
      end
      return self:afficher_chrono()
    end
    self:init_chrono()
    self:dessinerPieces()
    return self:initialiser_partie()
  end
  _with_0.dessinerPieces = function(self)
    self.bb:setRotation(0)
    local coord_w, coord_h
    u, coord_w, coord_h = self.u, self.coord_w, self.coord_h
    for cy = 1, 8 do
      for cx = 1, 8 do
        local x, y
        do
          local _obj_0 = CoupsUci.ecran_vers_jeu(cx, cy, self.retourne)
          x, y = _obj_0[1], _obj_0[2]
        end
        local cellule = jeu.plateau[y] and jeu.plateau[y][x]
        local en_surbrillance = cellule and jeu.piece and cellule == jeu.piece
        self.bb:paintRect((coord_w + (cx - 1) * u + 1), (coord_h + (cy - 1) * u + 1), u - 1, u - 1, en_surbrillance and lightgray or (x + y) % 2 == 0 and white or gray)
        RenderText:renderUtf8Text(self.bb, (coord_w + (cx - .92) * u + 1), (coord_h + (cy - .15) * u + 1), self.pieces, tostring(cellule or ''), true)
      end
    end
    self:dessinerCoordonnees(self.retourne)
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    return true
  end
  _with_0.dessinerCoordonnees = function(self, retourne)
    local coord_w, coord_h
    u, coord_w, coord_h = self.u, self.coord_w, self.coord_h
    self.bb:setRotation(0)
    for i = 1, 8 do
      local y = retourne and 9 - i or i
      local chiffre = tostring(9 - y)
      self.bb:paintRect(1, (coord_h + (i - 1) * u + 1), coord_w - 1, u - 1, white)
      RenderText:renderUtf8Text(self.bb, (coord_w / 2 - coord_w / 4), (coord_h + (i - .4) * u + 1), self.coord_face, chiffre, true)
      local x = retourne and 9 - i or i
      local lettre = string.char(96 + x)
      self.bb:paintRect((coord_w + (i - 1) * u + 1), (coord_h + 8 * u + 1), u - 1, coord_h - 1, white)
      RenderText:renderUtf8Text(self.bb, (coord_w + (i - .5) * u + 1), (coord_h + 8 * u + coord_h / 2), self.coord_face, lettre, true)
    end
  end
  _with_0.onCloseWidget = function(self)
    self:fermer_adversaire()
    if self.afficher_chrono then
      UIManager:unschedule(self.afficher_chrono)
    end
    self.ges_events = { }
    return UIManager:setDirty(nil, "full")
  end
  _with_0.nouvelle_partie_bouton = function(self)
    local n = #(jeu.historique or { })
    local finie = n > 0 and self:est_finie() or false
    if Ouverture.doit_confirmer({
      coups_joues = n,
      finie = finie
    }) then
      self.confirm_abandon = ConfirmBox:new({
        text = "Abandonner la partie en cours ?",
        modal = true,
        ok_text = "Abandonner",
        cancel_text = "Annuler",
        ok_callback = (function()
          return self:nouvelle_partie()
        end),
        cancel_callback = (function()
          return true
        end)
      })
      return UIManager:show(self.confirm_abandon)
    else
      return self:nouvelle_partie()
    end
  end
  _with_0.nouvelle_partie = function(self)
    self:fermer_adversaire()
    jeu:commencer()
    self.joueur = jeu.joueur
    self.coups_uci = { }
    self.machine = false
    self.couleur_humain = blancs
    self.retourne = false
    self.promotion_en_attente = nil
    self:dessinerPieces()
    if self.afficher_chrono then
      UIManager:unschedule(self.afficher_chrono)
    end
    self:init_chrono(true)
    return self:ouvrir_dialogue()
  end
  _with_0.onTap = function(self, __, g)
    if self.machine and (self.reflexion or jeu.joueur ~= self.couleur_humain) then
      self.message:setText("C'est à la machine de jouer.")
      UIManager:setDirty(self, function()
        return "ui", self.message.dimen
      end)
      return 
    end
    local x, y
    do
      local _obj_0 = g.pos
      x, y = _obj_0.x, _obj_0.y
    end
    if not self.plateau_x then
      self.plateau_x = self.padding / 2 + self.coord_w
      self.plateau_y = self.padding / 2 + self.coord_h
    end
    local cx = 1 + floor((x - self.plateau_x) / self.u)
    local cy = 1 + floor((y - self.plateau_y) / self.u)
    cx = max(1, min(8, cx))
    cy = max(1, min(8, cy))
    local px, py
    do
      local _obj_0 = CoupsUci.ecran_vers_jeu(cx, cy, self.retourne)
      px, py = _obj_0[1], _obj_0[2]
    end
    local joueur_avant = jeu.joueur
    local depart_avant = jeu.piece and {
      jeu.piece.position[1],
      jeu.piece.position[2]
    }
    jeu:toucher({
      px,
      py
    })
    if jeu.joueur ~= joueur_avant then
      if jeu.a_promouvoir then
        self.promotion_en_attente = {
          depart_avant,
          {
            px,
            py
          }
        }
        self:promouvoirPiece()
      else
        self:ajouter_coup_uci(CoupsUci.vers_uci(depart_avant, {
          px,
          py
        }))
      end
    end
    self.message:setText(jeu.message or "")
    self:dessinerPieces()
    if self.joueur ~= jeu.joueur then
      self.joueur = jeu.joueur
      if self.chrono then
        self:chrono()
      end
    end
    jeu:sauver()
    return self:jouer_machine()
  end
  _with_0.onTapClose = function(self)
    jeu:sauver()
    self:sauver_config()
    if self.afficher_chrono then
      UIManager:unschedule(self.afficher_chrono)
    end
    return UIManager:close(self)
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    if self.plateau.dimen then
      self.plateau_x = self.plateau.dimen.x + self.coord_w
      self.plateau_y = self.plateau.dimen.y + self.coord_h
    end
    if self.dialogue_a_ouvrir then
      self.dialogue_a_ouvrir = false
      self:ouvrir_dialogue()
    end
    return true
  end
  _with_0.promouvoirPiece = function(self)
    self.spacer[1] = self.buttons
  end
  _with_0.initialiser_partie = function(self)
    self.reglages = Reglages.charger("chess")
    self.dialogue_a_ouvrir = false
    local mode = "nouvelle_humaine"
    if jeu.historique and #jeu.historique > 0 then
      local cfg = self:lire_config() or {
        machine = false,
        joueur = self.reglages.joueur,
        niveau = self.reglages.niveau
      }
      local finie = self:est_finie()
      local choix = Ouverture.choisir({
        existe = true,
        finie = finie,
        config = cfg,
        defauts = self.reglages
      })
      mode = choix.mode
      self:appliquer_config(choix.config or cfg)
    else
      local choix = Ouverture.choisir({
        existe = false,
        defauts = self.reglages
      })
      mode = choix.mode
      self:appliquer_config(choix.config)
    end
    return dbg("echecs : ouverture", mode)
  end
  _with_0.est_finie = function(self)
    if not (jeu.plateau) then
      return false
    end
    local joueur = jeu.joueur
    local _list_0 = jeu.plateau
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      for _index_1 = 1, #ligne do
        local p = ligne[_index_1]
        if p and p.couleur == joueur then
          for x = 1, #jeu.plateau[1] do
            for y = 1, #jeu.plateau do
              if jeu:verifier_coup({
                x,
                y
              }, p, false, false, jeu.sans_verification) then
                return false
              end
            end
          end
        end
      end
    end
    return true
  end
  _with_0.ouvrir_dialogue = function(self)
    local binaire = Uci.localiser_binaire()
    self.binaire = binaire
    local ok, dlg = pcall(require, "dialogue_partie")
    local niveau = self.reglages and self.reglages.niveau or 5
    if ok and type(dlg) == "table" and dlg.ouvrir then
      dlg.ouvrir({
        titre = "Échecs",
        niveau = niveau,
        machine_possible = binaire ~= nil,
        rappel = function(cfg)
          return self:appliquer_config(cfg)
        end
      })
      if not (binaire) then
        self.message:setText("Moteur Stockfish introuvable : placez le binaire dans " .. concat(Uci.emplacements(), ", ") .. " (partie à deux joueurs possible).")
        return UIManager:setDirty(self, function()
          return "ui", self.message.dimen
        end)
      end
    else
      self.message:setText("Dialogue de partie indisponible : partie à deux joueurs.")
      return self:appliquer_config({
        machine = false,
        joueur = blancs,
        niveau = niveau
      })
    end
  end
  _with_0.appliquer_config = function(self, cfg)
    cfg = cfg or { }
    self:fermer_adversaire()
    self.machine = cfg.machine and true or false
    self.couleur_humain = cfg.joueur or blancs
    self.niveau = cfg.niveau or self.niveau or 5
    self.retourne = self.machine and self.couleur_humain == noirs
    self.couleur_machine = self.couleur_humain == blancs and noirs or blancs
    self.promotion_en_attente = nil
    if self.machine then
      local chemin = self.binaire or Uci.localiser_binaire()
      self.adversaire = AdversaireUci.nouveau({
        niveau = self.niveau,
        chemin = chemin,
        uimanager = UIManager
      })
      local ok, err = self.adversaire:demarrer()
      if not (ok) then
        self.adversaire = nil
        self.machine = false
        self.retourne = false
        self.message:setText("Moteur indisponible (" .. tostring(err or 'inconnu') .. ") : partie à deux joueurs.")
      end
    end
    self.coups_uci = CoupsUci.historique_vers_uci(jeu.historique or { })
    self.joueur = jeu.joueur
    self:dessinerPieces()
    self:sauver_config()
    self.reglages = self.reglages or { }
    self.reglages.niveau = self.niveau
    self.reglages.joueur = self.couleur_humain
    Reglages.sauver("chess", {
      niveau = self.niveau,
      joueur = self.couleur_humain
    })
    return self:jouer_machine()
  end
  _with_0.fermer_adversaire = function(self)
    if self.adversaire then
      self.adversaire:annuler()
      self.adversaire:fermer()
      self.adversaire = nil
    end
  end
  _with_0.jouer_machine = function(self)
    if not (self.machine and self.adversaire and self.adversaire:disponible()) then
      return 
    end
    if self.reflexion or jeu.a_promouvoir then
      return 
    end
    if not (jeu.joueur == self.couleur_machine) then
      return 
    end
    self.reflexion = true
    self.message:setText("réfléchit…")
    UIManager:setDirty(self, function()
      return "ui", self.message.dimen
    end)
    return self.adversaire:reflechir({
      coups_uci = self.coups_uci,
      fen = nil
    }, function(coup)
      return self:reponse_machine(coup)
    end)
  end
  _with_0.reponse_machine = function(self, coup)
    self.reflexion = false
    if not (self.machine and self.adversaire) then
      return 
    end
    if not coup then
      self.message:setText("Le moteur n'a pas répondu.")
      UIManager:setDirty(self, function()
        return "ui", self.message.dimen
      end)
      return 
    end
    local ok, err = CoupsUci.appliquer(jeu, coup)
    if not (ok) then
      print("adversaire_uci: coup machine refusé " .. tostring(coup) .. ": " .. tostring(err))
      self.message:setText("Coup machine refusé (" .. tostring(coup) .. ") : " .. tostring(err or ''))
      self:dessinerPieces()
      return 
    end
    self.coups_uci[#self.coups_uci + 1] = coup
    self.joueur = jeu.joueur
    if self.chrono then
      self:chrono()
    end
    self.message:setText(jeu.message or "Coup machine : " .. tostring(coup))
    self:dessinerPieces()
    return jeu:sauver()
  end
  _with_0.ajouter_coup_uci = function(self, uci)
    if uci then
      self.coups_uci[#self.coups_uci + 1] = uci
    end
  end
  _with_0.lire_config = function(self)
    if not (CHEMIN_CONFIG) then
      return nil
    end
    local f = open(CHEMIN_CONFIG)
    if not (f) then
      return nil
    end
    local txt = f:read("*a")
    f:close()
    local ok, cfg = pcall(load, "return " .. tostring(txt))
    return (ok and type(cfg) == "table") and cfg or nil
  end
  _with_0.sauver_config = function(self)
    if not (CHEMIN_CONFIG) then
      return 
    end
    local f = open(CHEMIN_CONFIG, "w")
    if not (f) then
      return 
    end
    f:write(dump({
      machine = self.machine,
      joueur = self.couleur_humain,
      niveau = self.niveau
    }))
    return f:close()
  end
  Plateau = _with_0
end
return {
  Plateau = Plateau
}

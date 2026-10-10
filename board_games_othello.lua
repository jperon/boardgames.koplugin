local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Dispatcher = require("dispatcher")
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
local _ = require("gettext")
local floor, max, min
do
  local _obj_0 = math
  floor, max, min = _obj_0.floor, _obj_0.max, _obj_0.min
end
local ui_common = require("ui_common")
local jeu = require("bg_othello")
local joueurs = {
  'blancs',
  'noirs'
}
local DataStorage = require("datastorage")
local AiOthello = require("ai_othello")
local Adversaire = require("adversaire")
local dialogue_partie = require("dialogue_partie")
local ConfirmBox = require("ui/widget/confirmbox")
local bg_ouverture = require("bg_ouverture")
local Ouverture = bg_ouverture.Ouverture
local Reglages = bg_ouverture.Reglages
local CONFIG_SAV = tostring(DataStorage:getDataDir()) .. "/othello_config.sav"
local PARTIE_SAV = tostring(DataStorage:getDataDir()) .. "/othello.sav"
local dbg
dbg = function(msg, ...)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.dbg then
    return logger.dbg(msg, ...)
  end
end
local Screen = Device.screen
local size = 8
local u = 1 / size
local Plateau
do
  local _with_0 = InputContainer:extend({
    modal = true,
    parent = nil,
    width = Screen:getWidth(),
    height = Screen:getHeight()
  })
  local black, white = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
  if Screen.night_mode then
    black, white = white, black
  end
  _with_0.init = function(self)
    if not Device:isTouchDevice() then
      return 
    end
    self:charger_config()
    jeu:charger()
    local padding = Size.padding.fullscreen
    local width, height = self.width - 2 * padding, self.height - 2 * padding
    local max_size
    size, max_size = min(width, height), .75 * max(width, height)
    if size > max_size then
      size = max_size
    end
    u = size / 8
    local face = Font:getFace("scfont", 24)
    local bb = ui_common.create_board_buffer(size)
    self.ges_events.Tap = {
      GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = padding,
          y = padding,
          w = size,
          h = size
        })
      })
    }
    local screen_h, screen_w = Screen:getHeight(), Screen:getWidth()
    local vertical = screen_h > screen_w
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
    self.bb, self.padding, self.u = bb, padding, u
    self.plateau = ImageWidget:new({
      image = bb
    })
    self.scores = TextBoxWidget:new({
      w = size,
      face = face,
      text = "scores"
    })
    self.nouvelle_partie_button = Ouverture.bouton_nouvelle_partie({
      rappel = function()
        return self:ouvrir_nouvelle_partie()
      end
    })
    local group = vertical and VerticalGroup or HorizontalGroup
    local spacer = WidgetContainer:new({
      dimen = Geom:new(vertical and {
        h = 3 * self.padding,
        w = size
      } or {
        w = 3 * self.padding,
        h = size
      })
    })
    self[1] = FrameContainer:new({
      background = Blitbuffer.COLOR_WHITE,
      WidgetContainer:new({
        dimen = Geom:new({
          h = screen_h,
          w = screen_w
        }),
        group:new({
          self.plateau,
          spacer,
          self.scores,
          self.nouvelle_partie_button
        })
      })
    })
    return self:demarrer_ouverture()
  end
  _with_0.charger_config = function(self)
    self.config = {
      machine = false,
      joueur = 1,
      niveau = 5
    }
    self.machine_reflechit = false
    self.adversaire = nil
    self.position_ai = nil
    do
      local f = io.open(CONFIG_SAV, "r")
      if f then
        local machine, joueur, niveau = (f:read()):match("(%d+)%s+(%d+)%s+(%d+)")
        f:close()
        if machine then
          self.config.machine = machine == "1"
          self.config.joueur = tonumber(joueur or 1)
          self.config.niveau = tonumber(niveau or 5)
        end
      end
    end
    self.nb_machine = self.config.machine and (3 - self.config.joueur) or nil
  end
  _with_0.sauver_config = function(self)
    do
      local f = io.open(CONFIG_SAV, "w")
      if f then
        f:write(tostring(self.config.machine and 1 or 0) .. " " .. tostring(self.config.joueur) .. " " .. tostring(self.config.niveau or 5) .. "\n")
        return f:close()
      end
    end
  end
  _with_0.demarrer_partie = function(self, cfg)
    Reglages.sauver("othello", {
      niveau = cfg.niveau,
      joueur = cfg.joueur
    })
    return self:appliquer_config(cfg, true)
  end
  _with_0.appliquer_config = function(self, cfg, reset)
    if reset == nil then
      reset = false
    end
    cfg = cfg or { }
    self.config = {
      machine = cfg.machine and true or false,
      joueur = cfg.joueur or 1,
      niveau = cfg.niveau or 5
    }
    self.nb_machine = self.config.machine and (3 - self.config.joueur) or nil
    if reset then
      jeu:commencer()
    end
    self:sauver_config()
    return self:tour()
  end
  _with_0.coups_joues = function(self)
    local n = 0
    local _list_0 = jeu.plateau
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      for _index_1 = 1, #ligne do
        local cellule = ligne[_index_1]
        if cellule ~= 0 then
          n = n + 1
        end
      end
    end
    return max(0, n - 4)
  end
  _with_0.demarrer_ouverture = function(self)
    local existe = false
    do
      local f = io.open(PARTIE_SAV, "r")
      if f then
        existe = true
        f:close()
      end
    end
    local fini
    _, fini = jeu:coup_possible()
    local defauts = Reglages.charger("othello")
    local choix = Ouverture.choisir({
      existe = existe,
      finie = fini,
      config = self.config,
      defauts = defauts
    })
    dbg("othello : ouverture", choix.mode)
    if choix.mode == "reprendre" then
      return self:appliquer_config(choix.config, false)
    else
      return self:appliquer_config(choix.config, true)
    end
  end
  _with_0.ouvrir_dialogue = function(self)
    local defauts = Reglages.charger("othello")
    return dialogue_partie.ouvrir({
      titre = "Othello",
      machine_possible = true,
      niveau = defauts.niveau or 5,
      rappel = function(cfg)
        return self:demarrer_partie(cfg)
      end
    })
  end
  _with_0.ouvrir_nouvelle_partie = function(self)
    local fini
    _, fini = jeu:coup_possible()
    if Ouverture.doit_confirmer({
      coups_joues = self:coups_joues(),
      finie = fini
    }) then
      dbg("othello : confirmation abandon")
      UIManager:show(ConfirmBox:new({
        text = "Abandonner la partie en cours ?",
        ok_text = "Abandonner",
        cancel_text = "Continuer",
        modal = true,
        ok_callback = function()
          return self:ouvrir_dialogue()
        end
      }))
    else
      self:ouvrir_dialogue()
    end
    return true
  end
  _with_0.tour = function(self)
    self:dessinerPieces()
    if not (self.config.machine) then
      return 
    end
    if self.machine_reflechit then
      return 
    end
    local coup_possible, fini = jeu:coup_possible()
    if not fini and jeu.joueur == self.nb_machine then
      return self:jouer_coup_machine()
    end
  end
  _with_0.jouer_coup_machine = function(self)
    self.machine_reflechit = true
    self.position_ai = AiOthello.depuis_plateau(jeu.plateau, jeu.joueur)
    self.adversaire = Adversaire.nouveau({
      niveau = self.config.niveau
    })
    self.adversaire:reflechir(self.position_ai, function(coup)
      return self:appliquer_coup_machine(coup)
    end)
    return self:dessinerPieces()
  end
  _with_0.appliquer_coup_machine = function(self, coup)
    self.machine_reflechit = false
    if self.adversaire then
      self.adversaire:fermer()
      self.adversaire = nil
    end
    if coup and coup ~= 0 then
      local x, y = self.position_ai:vers_xy(coup)
      jeu:placer(x, y)
    else
      jeu:passer()
    end
    self.position_ai = nil
    jeu:sauver()
    return self:tour()
  end
  _with_0.fermer_adversaire = function(self)
    if self.adversaire then
      self.adversaire:fermer()
      self.adversaire = nil
    end
    self.machine_reflechit = false
    self.position_ai = nil
    return true
  end
  _with_0.dessinerPieces = function(self)
    self.bb:fill(white)
    for y, ligne in ipairs(jeu.plateau) do
      for x, cellule in ipairs(ligne) do
        if cellule ~= 0 then
          self.bb:paintCircle(floor((x - .5) * u), floor((y - .5) * u), floor(.3 * u), black, ((Screen.night_mode and cellule == 2) or (not Screen.night_mode and cellule == 1)) and 1 or nil)
        end
      end
    end
    local bw, bh = self.bb:getWidth(), self.bb:getHeight()
    for i = 0, 8 do
      self.bb:paintRect(min(floor(i * u), bw - 1), 0, 1, bh, black)
      self.bb:paintRect(0, min(floor(i * u), bh - 1), bw, 1, black)
    end
    local b, n
    do
      local _obj_0 = jeu:scores()
      b, n = _obj_0[1], _obj_0[2]
    end
    local coup_possible, fini = jeu:coup_possible()
    local txt = ""
    if not fini then
      if not coup_possible then
        txt = txt .. "Les " .. tostring(joueurs[jeu.joueur]) .. " passent.\n"
        jeu:passer()
        coup_possible, fini = jeu:coup_possible()
      end
    end
    if fini then
      local vainqueurs = b > n and "blancs" or b < n and "noirs"
      txt = txt .. tostring(vainqueurs and "Les " .. tostring(vainqueurs) .. " gagnent" or "Match nul") .. "."
    else
      txt = txt .. "Les " .. tostring(joueurs[jeu.joueur]) .. " jouent.\n"
    end
    txt = tostring(b) .. " blanc" .. tostring(b > 1 and 's' or '') .. "\n" .. tostring(n) .. " noir" .. tostring(n > 1 and 's' or '') .. "\n" .. tostring(txt)
    if self.machine_reflechit then
      txt = txt .. "La machine réfléchit…"
    end
    self.scores:setText(txt)
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    return true
  end
  _with_0.onCloseWidget = function(self)
    if self.adversaire then
      self.adversaire:fermer()
      self.adversaire = nil
    end
    self.machine_reflechit = false
    self.position_ai = nil
    self.ges_events = { }
    return UIManager:setDirty(nil, "full")
  end
  _with_0.onTap = function(self, __, g)
    if self.config.machine and (self.machine_reflechit or jeu.joueur ~= self.config.joueur) then
      return true
    end
    local x, y
    do
      local _obj_0 = g.pos
      x, y = _obj_0.x, _obj_0.y
    end
    x = 1 + floor((x - .5 * self.padding) / self.u)
    y = 1 + floor((y - .5 * self.padding) / self.u)
    self.joueur = jeu:placer(x, y)
    jeu:sauver()
    return self:tour()
  end
  _with_0.onTapClose = function(self)
    jeu:sauver()
    return UIManager:close(self)
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    UIManager:scheduleIn(2, function()
      local b = self.nouvelle_partie_button
      if b and b.dimen then
        return dbg("othello : bouton nouvelle partie", b.dimen.x, b.dimen.y, b.dimen.w, b.dimen.h)
      end
    end)
    return true
  end
  Plateau = _with_0
end
local Othello
do
  local _with_0 = WidgetContainer:extend({
    name = "othello",
    is_doc_only = false
  })
  _with_0.init = function(self)
    if self.ui and self.ui.menu then
      self.ui.menu:registerToMainMenu(self)
    end
    if self.ui and self.ui.menu then
      return Dispatcher:registerAction("othello_show", {
        category = "none",
        event = "OthelloShow",
        title = _("Show othello"),
        device = true
      })
    end
  end
  _with_0.addToMainMenu = function(self, menu_items)
    menu_items.othello = {
      text = _("Othello"),
      sorting_hint = "more_tools",
      callback = function()
        return self:newOthello()
      end
    }
  end
  _with_0.newOthello = function(self)
    return UIManager:show(Plateau:new({
      parent = self
    }))
  end
  _with_0.onOthelloShow = function(self)
    return self:newOthello()
  end
  Othello = _with_0
end
return {
  Plateau = Plateau
}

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
local jeu = require("othello")
local joueurs = {
  'blancs',
  'noirs'
}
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
    self.ges_events.Hold = {
      GestureRange:new({
        ges = "hold",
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
          self.scores
        })
      })
    })
    return self:dessinerPieces()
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
    self.scores:setText(tostring(b) .. " blanc" .. tostring(b > 1 and 's' or '') .. "\n" .. tostring(n) .. " noir" .. tostring(n > 1 and 's' or '') .. "\n" .. tostring(txt))
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    return true
  end
  _with_0.onCloseWidget = function(self)
    return UIManager:setDirty(nil, "full")
  end
  _with_0.onHold = function(self)
    jeu:commencer()
    self:dessinerPieces()
    return true
  end
  _with_0.onTap = function(self, __, g)
    local x, y
    do
      local _obj_0 = g.pos
      x, y = _obj_0.x, _obj_0.y
    end
    x = 1 + floor((x - .5 * self.padding) / self.u)
    y = 1 + floor((y - .5 * self.padding) / self.u)
    self.joueur = jeu:placer(x, y)
    self:dessinerPieces()
    return jeu:sauver()
  end
  _with_0.onTapClose = function(self)
    jeu:sauver()
    return UIManager:close(self)
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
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

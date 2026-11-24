local base = { }
base.__index = base
base.extend = function(self, sub)
  local o = sub or { }
  setmetatable(o, self)
  self.__index = self
  return o
end
base.new = function(self, o)
  o = self:extend(o)
  if o.init then
    o:init()
  end
  return o
end
local widget
widget = function()
  local w = { }
  setmetatable(w, base)
  w.__index = w
  return w
end
local installer
installer = function(nom, valeur)
  package.loaded[nom] = valeur
end
local pour_widget = {
  "ui/widget/imagewidget",
  "ui/widget/textboxwidget",
  "ui/widget/verticalgroup",
  "ui/widget/horizontalgroup",
  "ui/widget/checkbutton",
  "ui/widget/button",
  "ui/widget/buttondialog",
  "ui/widget/confirmbox",
  "ui/widget/infomessage",
  "ui/widget/inputdialog",
  "ui/widget/multiinputdialog",
  "ui/widget/textwidget",
  "ui/widget/overlapgroup",
  "ui/widget/container/rightcontainer",
  "ui/widget/container/centercontainer"
}
for _index_0 = 1, #pour_widget do
  local nom = pour_widget[_index_0]
  installer(nom, widget())
end
installer("ui/widget/container/inputcontainer", widget())
installer("ui/widget/container/widgetcontainer", widget())
local valider_boutons
valider_boutons = function(buttons)
  if buttons == nil then
    return true
  end
  if not (type(buttons) == "table") then
    error("ButtonDialog : buttons doit etre une table de lignes")
  end
  for i, ligne in ipairs(buttons) do
    if not (type(ligne) == "table") then
      error("ButtonDialog : ligne invalide " .. tostring(i) .. " (" .. tostring(type(ligne)) .. "), une ligne est une table de boutons")
    end
    if not (#ligne > 0) then
      error("ButtonDialog : ligne invalide " .. tostring(i) .. " (vide), une ligne contient au moins un bouton")
    end
    for j, bouton in ipairs(ligne) do
      if not (type(bouton) == "table") then
        error("ButtonDialog : ligne invalide " .. tostring(i) .. ", bouton " .. tostring(j) .. " : " .. tostring(type(bouton)) .. ", un bouton est une table")
      end
      if not (type(bouton.text) == "string") then
        error("ButtonDialog : ligne invalide " .. tostring(i) .. ", bouton " .. tostring(j) .. " : text manquant ou non chaine")
      end
      if not (type(bouton.callback) == "function") then
        error("ButtonDialog : ligne invalide " .. tostring(i) .. ", bouton " .. tostring(j) .. " : callback manquant ou non fonction")
      end
    end
  end
  return true
end
local ButtonDialog = setmetatable({
  init = function(o)
    return valider_boutons(o.buttons)
  end
}, base)
installer("ui/widget/buttondialog", ButtonDialog)
local UIManager = {
  affichages = { },
  fermetures = { },
  dirties = { },
  planifies = { }
}
UIManager.show = function(self, widget)
  self.affichages[#self.affichages + 1] = widget
  return true
end
UIManager.close = function(self, widget)
  self.fermetures[#self.fermetures + 1] = widget
  return true
end
UIManager.setDirty = function(self, widget)
  self.dirties[#self.dirties + 1] = widget
  return true
end
UIManager.scheduleIn = function(self, delai, fn)
  self.planifies[#self.planifies + 1] = fn
  return fn
end
UIManager.unschedule = function(self, fn)
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = self.planifies
    for _index_0 = 1, #_list_0 do
      local f = _list_0[_index_0]
      if f ~= fn then
        _accum_0[_len_0] = f
        _len_0 = _len_0 + 1
      end
    end
    self.planifies = _accum_0
  end
  return nil
end
UIManager.nextTick = function(self, fn, ...)
  self.planifies[#self.planifies + 1] = fn
  return true
end
installer("ui/uimanager", UIManager)
local Screen = {
  w = 600,
  h = 800,
  night_mode = false,
  getWidth = function(self)
    return self.w
  end,
  getHeight = function(self)
    return self.h
  end,
  scaleBySize = function(_, dp)
    return dp
  end
}
local Device = {
  screen = Screen
}
Device.isTouchDevice = function()
  return true
end
installer("device", Device)
local Blitbuffer = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  COLOR_GRAY_B = 0xBBBBBB,
  COLOR_GRAY_D = 0xDDDDDD,
  COLOR_GRAY = 0x888888,
  COLOR_DARK_GRAY = 0x444444,
  COLOR_GREEN = 0x00FF00,
  new = function(largeur, hauteur)
    local bb = { }
    bb.L = largeur or 0
    bb.H = hauteur or 0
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
  end,
  Color8A = function(a, alpha)
    return {
      a = a,
      alpha = alpha
    }
  end
}
installer("ffi/blitbuffer", Blitbuffer)
installer("gettext", function(s)
  return s
end)
installer("ui/geometry", {
  new = function(o)
    return o or { }
  end
})
installer("ui/gesturerange", {
  new = function(o)
    return o or { }
  end
})
installer("ui/font", {
  getFace = function()
    return { }
  end
})
installer("ui/rendertext", {
  renderUtf8Text = (function() end)
})
installer("ui/size", {
  padding = {
    default = 5,
    fullscreen = 10,
    large = 5,
    button = 5,
    buttontable = 5
  },
  line = {
    medium = 1
  },
  border = {
    default = 1,
    window = 1.5
  },
  radius = {
    window = 1
  }
})
local FrameContainer = setmetatable({
  init = function(self)
    local taille = package.loaded["ui/size"]
    self.bordersize = self.bordersize or taille.border.window
    self.padding = self.padding or taille.padding.default
    self.margin = self.margin or 0
    self._padding_left = self.padding_left or self.padding
    self._padding_top = self.padding_top or self.padding
    self.decalage_x = self.margin + self.bordersize + self._padding_left
    self.decalage_y = self.margin + self.bordersize + self._padding_top
  end,
  paintTo = function(self, bb, x, y)
    self.enfant_x = x + self.decalage_x
    self.enfant_y = y + self.decalage_y
    if self[1] and self[1].paintTo then
      self[1]:paintTo(bb, self.enfant_x, self.enfant_y)
    end
    return true
  end
}, base)
installer("ui/widget/container/framecontainer", FrameContainer)
installer("dump", function()
  return ""
end)
installer("ui/time", {
  now = (function()
    return 0
  end),
  split_s_us = (function()
    return 0, 0
  end),
  to_ms = (function()
    return 0
  end)
})
installer("ffi/util", {
  realpath = function(p)
    return p
  end
})
installer("apps/reader/readerui", { })
installer("dispatcher", {
  registerAction = (function() end)
})
return {
  base = base,
  widget = widget,
  UIManager = UIManager,
  fixer_taille = function(w, h)
    Screen.w = w
    Screen.h = h
  end
}

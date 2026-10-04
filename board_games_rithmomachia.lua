local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local RightContainer = require("ui/widget/container/rightcontainer")
local TopContainer = require("ui/widget/container/topcontainer")
local VerticalGroup = require("ui/widget/verticalgroup")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local RenderText = require("ui/rendertext")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local TextViewer = require("ui/widget/textviewer")
local OverlapGroup = require("ui/widget/overlapgroup")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Tra = require("gettext")
local Screen = Device.screen
local ceil, abs, min, floor
do
  local _obj_0 = math
  ceil, abs, min, floor = _obj_0.ceil, _obj_0.abs, _obj_0.min, _obj_0.floor
end
local insert
insert = table.insert
local RithmomachiaJeu = require("rithmomachia")
local UIPiece
do
  local _class_0
  local _base_0 = {
    _dessiner_base = function(self)
      return error("Must implement _dessiner_base")
    end,
    _ajouter_texte = function(self)
      do
        local valeur = self.piece:get_valeur()
        if valeur then
          local text = tostring(valeur)
          local fw = floor(self.u * 0.2)
          local dx = floor((fw * 0.9 * #text) / 2)
          local dy = -floor(fw * 1)
          local text_color
          if self.piece.couleur == "noir" then
            text_color = Blitbuffer.COLOR_BLACK
          else
            text_color = Blitbuffer.COLOR_WHITE
          end
          return RenderText:renderUtf8Text(self.bb, self.cx - dx, self.cy - dy, self.font, text, true, true, text_color)
        end
      end
    end,
    update_orientation = function(self, target_angle)
      if self.orientation ~= target_angle then
        self.bb:rotate(180)
        self.orientation = target_angle
      end
    end,
    update_couleur = function(self)
      self.couleur_actuelle = self.piece.couleur
    end,
    draw = function(self, dest_bb, x, y)
      local dest_x = x - floor(self.size / 2)
      local dest_y = y - floor(self.size / 2)
      return dest_bb:blitFrom(self.bb, dest_x, dest_y)
    end,
    free = function(self)
      return self.bb:free()
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, piece, u, font, drawLineOn, fillTriangleOn)
      self.piece, self.u, self.font, self.drawLineOn, self.fillTriangleOn = piece, u, font, drawLineOn, fillTriangleOn
      self.r = floor(self.u * 0.4)
      self.size = floor(2 * self.r) + 4
      self.bb = Blitbuffer.new(self.size, self.size)
      self.cx = floor(self.size / 2)
      self.cy = floor(self.size / 2)
      self.orientation = 0
      self.couleur_actuelle = self.piece.couleur
      local bg_color
      if self.piece.couleur == "noir" then
        bg_color = Blitbuffer.COLOR_BLACK
      else
        bg_color = Blitbuffer.COLOR_WHITE
      end
      self.bb:fill(bg_color)
      self:_dessiner_base()
      return self:_ajouter_texte()
    end,
    __base = _base_0,
    __name = "UIPiece"
  }, {
    __index = _base_0,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  UIPiece = _class_0
end
local UIRond
do
  local _class_0
  local _parent_0 = UIPiece
  local _base_0 = {
    _dessiner_base = function(self)
      local shape_color
      if self.piece.couleur == "noir" then
        shape_color = Blitbuffer.COLOR_WHITE
      else
        shape_color = Blitbuffer.COLOR_BLACK
      end
      self.bb:paintCircle(self.cx, self.cy, self.r, shape_color)
      return self.bb:paintCircle(self.cx, self.cy, self.r, shape_color, 1)
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "UIRond",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  UIRond = _class_0
end
local UITriangle
do
  local _class_0
  local _parent_0 = UIPiece
  local _base_0 = {
    _dessiner_base = function(self)
      local shape_color
      if self.piece.couleur == "noir" then
        shape_color = Blitbuffer.COLOR_WHITE
      else
        shape_color = Blitbuffer.COLOR_BLACK
      end
      self:fillTriangleOn(self.bb, self.cx, self.cy, self.r, shape_color)
      local x1, y1 = self.cx, self.cy - self.r
      local x2, y2 = self.cx - self.r, self.cy + self.r
      local x3, y3 = self.cx + self.r, self.cy + self.r
      self:drawLineOn(self.bb, x1, y1, x2, y2, shape_color, 1)
      self:drawLineOn(self.bb, x2, y2, x3, y3, shape_color, 1)
      return self:drawLineOn(self.bb, x3, y3, x1, y1, shape_color, 1)
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "UITriangle",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  UITriangle = _class_0
end
local UICarre
do
  local _class_0
  local _parent_0 = UIPiece
  local _base_0 = {
    _dessiner_base = function(self)
      local shape_color
      if self.piece.couleur == "noir" then
        shape_color = Blitbuffer.COLOR_WHITE
      else
        shape_color = Blitbuffer.COLOR_BLACK
      end
      self.bb:paintRect(self.cx - self.r, self.cy - self.r, 2 * self.r, 2 * self.r, shape_color)
      self.bb:paintRect(self.cx - self.r, self.cy - self.r, 2 * self.r, 1, shape_color)
      self.bb:paintRect(self.cx - self.r, self.cy + self.r, 2 * self.r + 1, 1, shape_color)
      self.bb:paintRect(self.cx - self.r, self.cy - self.r, 1, 2 * self.r, shape_color)
      return self.bb:paintRect(self.cx + self.r, self.cy - self.r, 1, 2 * self.r + 1, shape_color)
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "UICarre",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  UICarre = _class_0
end
local UIPyramide
do
  local _class_0
  local _parent_0 = UIPiece
  local _base_0 = {
    _dessiner_base = function(self)
      local shape_color
      if self.piece.couleur == "noir" then
        shape_color = Blitbuffer.COLOR_WHITE
      else
        shape_color = Blitbuffer.COLOR_BLACK
      end
      for y = self.cy - self.r, self.cy do
        local progress = (y - (self.cy - self.r)) / self.r
        local span_x = floor(self.r * progress)
        local start_x = self.cx - span_x
        local width = 2 * span_x
        self.bb:paintRect(start_x, y, width, 1, shape_color)
      end
      return self.bb:paintRect(self.cx - self.r, self.cy, self.r * 2, self.r, shape_color)
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "UIPyramide",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  UIPyramide = _class_0
end
local UI_CLASSES = {
  rond = UIRond,
  triangle = UITriangle,
  carre = UICarre,
  pyramide = UIPyramide
}
local Plateau
do
  local _with_0 = InputContainer:extend({
    parent = nil,
    width = Screen:getWidth(),
    height = Screen:getHeight()
  })
  _with_0.init = function(self)
    if not (Device:isTouchDevice()) then
      return 
    end
    self.jeu = RithmomachiaJeu()
    self.jeu:charger()
    self.width = Screen:getWidth()
    self.height = Screen:getHeight()
    local padding = Size.padding.fullscreen
    local avail_w, avail_h = self.width - 2 * padding, self.height - 2 * padding
    local cols, rows = self.jeu.cols, self.jeu.rows
    self.u = floor(self.height / rows)
    local board_w = self.u * cols
    local board_h = self.u * rows
    local sidebar_x = board_w
    local sidebar_w = self.width - board_w
    self.off_x = 0
    self.off_y = 0
    self.font = Font:getFace("scfont", floor(self.u * 0.2))
    self.bb = Blitbuffer.new(self.width, self.height)
    self.image_widget = ImageWidget:new({
      image = self.bb
    })
    self.afficher_coups = false
    self.last_event = "Jeu initialisé"
    self.mouvement_affiche = false
    self.event_text_widget = TextWidget:new({
      text = self.last_event,
      face = Font:getFace("scfont", 16),
      width = sidebar_w - 10,
      alignment = "center"
    })
    self.settings_button = Button:new({
      text = "⚙",
      text_font_face = "scfont",
      text_font_size = 30,
      callback = function()
        return self:show_menu()
      end,
      bordersize = 0,
      padding = 5
    })
    self.close_button = Button:new({
      text = "✖",
      text_font_face = "scfont",
      text_font_size = 30,
      callback = function()
        UIManager:close(self)
        return UIManager:setDirty(nil, "full")
      end,
      bordersize = 0,
      padding = 5
    })
    local HorizontalSpan = require("ui/widget/horizontalspan")
    local buttons_group = HorizontalGroup:new({
      self.settings_button,
      HorizontalSpan:new({
        width = 40
      }),
      self.close_button
    })
    self[1] = FrameContainer:new({
      background = Blitbuffer.COLOR_WHITE,
      bordersize = 0,
      padding = 0,
      OverlapGroup:new({
        CenterContainer:new({
          dimen = Geom:new({
            w = self.width,
            h = self.height
          }),
          self.image_widget
        }),
        RightContainer:new({
          dimen = Geom:new({
            w = self.width,
            h = self.height
          }),
          CenterContainer:new({
            dimen = Geom:new({
              w = sidebar_w,
              h = self.height
            }),
            VerticalGroup:new({
              align = "center",
              buttons_group,
              FrameContainer:new({
                background = Blitbuffer.COLOR_WHITE,
                bordersize = 0,
                padding = 5,
                self.event_text_widget
              })
            })
          })
        })
      })
    })
    self.ges_events.Tap = {
      GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = 0,
          y = 0,
          w = self.width,
          h = self.height
        })
      })
    }
    self.sprites = { }
    return self:dessiner()
  end
  _with_0.show_menu = function(self)
    ButtonDialog = require("ui/widget/buttondialog")
    local buttons = {
      {
        {
          text = (self.afficher_coups and "☑" or "☐") .. " Afficher les coups possibles",
          callback = function()
            self.afficher_coups = not self.afficher_coups
            self:dessiner()
            return UIManager:close(self.menu_dialog)
          end
        }
      },
      {
        {
          text = (self.jeu.mode_libre and "☑" or "☐") .. " Mode libre (déplacements)",
          callback = function()
            self.jeu.mode_libre = not self.jeu.mode_libre
            self:dessiner()
            return UIManager:close(self.menu_dialog)
          end
        }
      },
      {
        {
          text = "⬅ Coup précédent",
          callback = function()
            if self.jeu:aller_coup_arriere() then
              self:dessiner()
              self:set_event_text("Retour au coup précédent")
              return UIManager:close(self.menu_dialog)
            else
              return UIManager:show(require("ui/widget/infomessage"):new({
                text = "Aucun coup précédent"
              }))
            end
          end
        },
        {
          text = "Coup suivant ➜",
          callback = function()
            if self.jeu:aller_coup_avant() then
              self:dessiner()
              self:set_event_text("Avancer au coup suivant")
              return UIManager:close(self.menu_dialog)
            else
              return UIManager:show(require("ui/widget/infomessage"):new({
                text = "Aucun coup suivant"
              }))
            end
          end
        }
      },
      {
        {
          text = "Historique",
          callback = function()
            local info = self.jeu:get_info_historique()
            local msg
            if info.coup_actuel == 0 then
              msg = "État initial (0 coups)"
            else
              msg = "Coup " .. tostring(info.coup_actuel) .. "/" .. tostring(info.total_coups)
            end
            return UIManager:show(require("ui/widget/infomessage"):new({
              text = msg
            }))
          end
        }
      },
      {
        {
          text = "Nouvelle partie",
          callback = function()
            UIManager:close(self.menu_dialog)
            local confirm = ConfirmBox:new({
              text = "Voulez-vous vraiment commencer une nouvelle partie ?",
              ok_text = "Oui",
              cancel_text = "Non",
              ok_callback = function()
                self.jeu:initialiser()
                self.jeu:sauvegarder()
                for _, sprite in pairs(self.sprites) do
                  sprite:free()
                end
                self.sprites = { }
                return self:dessiner()
              end
            })
            return UIManager:show(confirm)
          end
        }
      },
      {
        {
          text = "📖 Règles du jeu",
          callback = function()
            UIManager:close(self.menu_dialog)
            return self:show_rules()
          end
        }
      },
      {
        {
          text = "Fermer",
          callback = function()
            return UIManager:close(self.menu_dialog)
          end
        }
      }
    }
    self.menu_dialog = ButtonDialog:new({
      buttons = buttons
    })
    UIManager:show(self.menu_dialog)
    return UIManager:setDirty(self.menu_dialog, "ui")
  end
  _with_0.show_rules = function(self)
    self.jeu:sauvegarder()
    UIManager:close(self)
    local info = debug.getinfo(1, "S")
    local plugin_dir = info.source:match("@(.*/)")
    local rules_path = plugin_dir .. "Rithmomachia.md"
    local f = io.open(rules_path, "r")
    if not (f) then
      UIManager:show(require("ui/widget/infomessage"):new({
        text = "Impossible de charger les règles.\nFichier non trouvé: " .. tostring(rules_path)
      }))
      return 
    end
    f:close()
    local ReaderUI = require("apps/reader/readerui")
    return ReaderUI:showReader(rules_path)
  end
  _with_0.dessiner = function(self)
    self.bb:fill(Blitbuffer.COLOR_WHITE)
    local u = self.u
    local black = Blitbuffer.COLOR_BLACK
    local board_offset_y = 0
    print("Dessiner la grille", self.jeu.cols, self.jeu.rows)
    for x = 1, self.jeu.cols do
      self.bb:paintRect(x * u, 0, 1, self.jeu.rows * u, black)
    end
    for y = 1, self.jeu.rows do
      self.bb:paintRect(0, y * u, self.jeu.cols * u, 1, black)
    end
    local target_orientation = self.jeu.joueur_actuel == "blanc" and 180 or 0
    for y = 1, self.jeu.rows do
      for x = 1, self.jeu.cols do
        if (x + y) % 2 == 0 then
          self.bb:paintRect((x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_E)
        end
        if self.jeu:est_selectionnee({
          x,
          y
        }) then
          if self.jeu.etat == "capture_avant" or self.jeu.etat == "capture_apres" then
            self.bb:paintRect((x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_A)
            self.bb:paintRect((x - 1) * u, (y - 1) * u, u, 3, Blitbuffer.COLOR_BLACK)
            self.bb:paintRect((x - 1) * u, (y - 1) * u, 3, u, Blitbuffer.COLOR_BLACK)
            self.bb:paintRect((x - 1) * u + u - 3, (y - 1) * u, 3, u, Blitbuffer.COLOR_BLACK)
            self.bb:paintRect((x - 1) * u, (y - 1) * u + u - 3, u, 3, Blitbuffer.COLOR_BLACK)
          else
            self.bb:paintRect((x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_E)
            self.bb:paintRect((x - 1) * u, (y - 1) * u, u, 2, Blitbuffer.COLOR_GRAY_8)
            self.bb:paintRect((x - 1) * u, (y - 1) * u, 2, u, Blitbuffer.COLOR_GRAY_8)
            self.bb:paintRect((x - 1) * u + u - 2, (y - 1) * u, 2, u, Blitbuffer.COLOR_GRAY_8)
            self.bb:paintRect((x - 1) * u, (y - 1) * u + u - 2, u, 2, Blitbuffer.COLOR_GRAY_8)
          end
        end
        local is_libered = false
        local _list_0 = self.jeu.cases_liberees
        for _index_0 = 1, #_list_0 do
          local libered_pos = _list_0[_index_0]
          if libered_pos[1] == x and libered_pos[2] == y then
            self.bb:paintRect((x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_C)
            is_libered = true
            break
          end
        end
        local piece = self.jeu:get_piece({
          x,
          y
        })
        if piece then
          local sprite = self.sprites[piece]
          if not (sprite) then
            local ui_class = UI_CLASSES[piece.forme]
            if ui_class then
              sprite = ui_class(piece, self.u, self.font, self.drawLineOn, self.fillTriangleOn)
              self.sprites[piece] = sprite
            end
          end
          if sprite then
            sprite:update_couleur()
            sprite:update_orientation(target_orientation)
            local cx = floor((x - 1) * u + u / 2)
            local cy = floor((y - 1) * u + u / 2)
            sprite:draw(self.bb, cx, cy)
          end
        end
      end
    end
    if self.afficher_coups and self.jeu.piece_selectionnee then
      local coups
      if self.jeu.etat == "mouvement_regulier" then
        if self.jeu.a_fait_capture_avant and not self.jeu.mode_libre then
          coups = self.jeu.piece_selectionnee:mouvements_reguliers()
        else
          coups = self.jeu.piece_selectionnee:coups_possibles()
        end
      else
        coups = self.jeu:coups_possibles({
          self.jeu.piece_selectionnee[1],
          self.jeu.piece_selectionnee[2]
        })
      end
      for _index_0 = 1, #coups do
        local coup = coups[_index_0]
        local x, y
        x, y = coup[1], coup[2]
        if not (self.jeu:get_piece({
          x,
          y
        })) then
          local cx = floor((x - 1) * u + u / 2)
          local cy = floor((y - 1) * u + u / 2)
          self.bb:paintCircle(cx, cy, floor(u / 6), Blitbuffer.COLOR_GRAY_8)
        end
      end
    end
    if self.afficher_coups and (self.jeu.etat == "capture_avant" or self.jeu.etat == "capture_apres") and self.jeu.piece_selectionnee then
      local victimes = self.jeu:get_victimes_adjacentes({
        self.jeu.piece_selectionnee[1],
        self.jeu.piece_selectionnee[2]
      })
      for _index_0 = 1, #victimes do
        local victime_info = victimes[_index_0]
        local cx = floor((victime_info.pos[1] - 1) * u + u / 2)
        local cy = floor((victime_info.pos[2] - 1) * u + u / 2)
        local is_selected = false
        local _list_0 = self.jeu.victimes_selectionnees
        for _index_1 = 1, #_list_0 do
          local v = _list_0[_index_1]
          if v.pos[1] == victime_info.pos[1] and v.pos[2] == victime_info.pos[2] then
            is_selected = true
            break
          end
        end
        local color = is_selected and Blitbuffer.COLOR_GRAY_8 or Blitbuffer.COLOR_GRAY_7
        self.bb:paintCircle(cx, cy, floor(u / 4), color, 2)
      end
    end
    local sidebar_x = self.jeu.cols * u
    local sidebar_w = self.width - sidebar_x
    if self.jeu.reserve then
      if self.jeu.reserve["blanc"] then
        for i, piece in ipairs(self.jeu.reserve["blanc"]) do
          local cols_res = floor(sidebar_w / u)
          if cols_res < 1 then
            cols_res = 1
          end
          local x_res = ((i - 1) % cols_res)
          local y_res = floor((i - 1) / cols_res)
          local cx = sidebar_x + x_res * u + u / 2
          local cy = y_res * u + u / 2
          local sprite = self.sprites[piece]
          if not (sprite) then
            local ui_class = UI_CLASSES[piece.forme]
            if ui_class then
              sprite = ui_class(piece, self.u, self.font, self.drawLineOn, self.fillTriangleOn)
              self.sprites[piece] = sprite
            end
          end
          if sprite then
            sprite:update_couleur()
            sprite:update_orientation(0)
            sprite:draw(self.bb, cx, cy)
          end
        end
      end
      if self.jeu.reserve["noir"] then
        for i, piece in ipairs(self.jeu.reserve["noir"]) do
          local cols_res = floor(sidebar_w / u)
          if cols_res < 1 then
            cols_res = 1
          end
          local x_res = ((i - 1) % cols_res)
          local y_res = floor((i - 1) / cols_res)
          local cx = sidebar_x + x_res * u + u / 2
          local cy = self.height - (y_res * u + u / 2) - u / 2
          local sprite = self.sprites[piece]
          if not (sprite) then
            local ui_class = UI_CLASSES[piece.forme]
            if ui_class then
              sprite = ui_class(piece, self.u, self.font, self.drawLineOn, self.fillTriangleOn)
              self.sprites[piece] = sprite
            end
          end
          if sprite then
            sprite:update_couleur()
            sprite:update_orientation(0)
            sprite:draw(self.bb, cx, cy)
          end
        end
      end
    end
    return UIManager:setDirty(self, function()
      return "ui", self[1].dimen
    end)
  end
  _with_0.dessiner_piece = function(self, x, y, piece)
    local u = self.u
    local cx = floor((x - 1) * u + u / 2)
    local cy = floor((y - 1) * u + u / 2)
    local r = floor(u * 0.4)
    local piece_size = floor(2 * r) + 4
    local piece_bb = Blitbuffer.new(piece_size, piece_size)
    piece_bb:fill(Blitbuffer.COLOR_WHITE)
    local pcx = floor(piece_size / 2)
    local pcy = floor(piece_size / 2)
    local color = Blitbuffer.COLOR_BLACK
    local rendu = RENDUS[piece.forme]
    if rendu then
      if piece.forme == "triangle" then
        rendu:dessiner(piece_bb, pcx, pcy, r, color, self.drawLineOn, self.fillTriangleOn)
      elseif piece.forme == "pyramide" then
        rendu:dessiner(piece_bb, pcx, pcy, r, color, self.drawLineOn)
      else
        rendu:dessiner(piece_bb, pcx, pcy, r, color)
      end
    end
    piece_bb:invert()
    do
      local valeur = piece:get_valeur()
      if valeur then
        local text = tostring(valeur)
        local fw = floor(self.u * 0.2)
        local dx = floor((fw * 0.9 * #text) / 2)
        local dy = -floor(fw * 1)
        RenderText:renderUtf8Text(piece_bb, pcx - dx, pcy - dy, self.font, text, true, Blitbuffer.COLOR_BLACK)
      end
    end
    if piece.couleur == "noir" then
      piece_bb:invert()
    end
    if self.jeu.joueur_actuel ~= "noir" then
      piece_bb:rotate(180)
    end
    local dest_x = cx - floor(piece_size / 2)
    local dest_y = cy - floor(piece_size / 2)
    self.bb:blitFrom(piece_bb, dest_x, dest_y)
    return piece_bb:free()
  end
  _with_0.fillTriangleOn = function(self, bb, cx, cy, r, color)
    local x1, y1 = cx, cy - r
    local x2, y2 = cx - r, cy + r
    for y = y1, y2 do
      local progress = (y - y1) / (y2 - y1)
      local span_x = floor(r * progress)
      local start_x = cx - span_x
      local width = 2 * span_x
      bb:paintRect(start_x, y, width, 1, color)
    end
  end
  _with_0.drawLineOn = function(self, bb, x1, y1, x2, y2, color, width)
    if width == nil then
      width = 1
    end
    x1, y1, x2, y2 = floor(x1), floor(y1), floor(x2), floor(y2)
    local dx = abs(x2 - x1)
    local dy = abs(y2 - y1)
    local sx = x1 < x2 and 1 or -1
    local sy = y1 < y2 and 1 or -1
    local err = dx - dy
    local iters = 0
    local max_iters = 1000
    while iters < max_iters do
      iters = iters + 1
      if width == 1 then
        bb:paintRect(x1, y1, 1, 1, color)
      else
        local offset = floor(width / 2)
        bb:paintRect(x1 - offset, y1 - offset, width, width, color)
      end
      if x1 == x2 and y1 == y2 then
        break
      end
      local e2 = 2 * err
      if e2 > -dy then
        err = err - dy
        x1 = x1 + sx
      end
      if e2 < dx then
        err = err + dx
        y1 = y1 + sy
      end
    end
  end
  _with_0.get_piece_from_reserve = function(self, screen_x, screen_y)
    local u = self.u
    local sidebar_x = self.jeu.cols * u
    local sidebar_w = self.width - sidebar_x
    if screen_x < sidebar_x then
      return nil
    end
    local rel_x = screen_x - sidebar_x
    local rel_y = screen_y
    local cols_res = floor(sidebar_w / u)
    if cols_res < 1 then
      cols_res = 1
    end
    local col = floor(rel_x / u)
    local row = floor(rel_y / u)
    local index_blanc = row * cols_res + col + 1
    if self.jeu.reserve["blanc"] and index_blanc <= #self.jeu.reserve["blanc"] then
      return {
        piece = self.jeu.reserve["blanc"][index_blanc],
        couleur = "blanc"
      }
    end
    local total_rows_h = floor(self.height / u)
    local row_from_bottom = total_rows_h - row - 1
    if row_from_bottom >= 0 then
      local index_noir = row_from_bottom * cols_res + col + 1
      if self.jeu.reserve["noir"] and index_noir <= #self.jeu.reserve["noir"] then
        return {
          piece = self.jeu.reserve["noir"][index_noir],
          couleur = "noir"
        }
      end
    end
    return nil
  end
  _with_0.onTap = function(self, arg, gesture)
    if self.jeu.etat == "selection" then
      local reserve_info = self:get_piece_from_reserve(gesture.pos.x, gesture.pos.y)
      if reserve_info then
        local piece = reserve_info.piece
        local couleur = reserve_info.couleur
        if couleur == self.jeu.joueur_actuel then
          self.jeu.piece_selectionnee = piece
          self.jeu.piece_en_reserve = true
          local piece_notation = RithmomachiaJeu.piece_notation(piece)
          self:set_event_text("Réintroduire " .. tostring(piece_notation) .. " sur première ligne")
        else
          self:set_event_text("Ce n'est pas votre pièce!")
        end
        self:dessiner()
        return 
      end
    end
    local board_offset_y = 0
    local x = ceil(gesture.pos.x / self.u)
    local y = ceil(gesture.pos.y / self.u)
    print("[TAP] Écran: (" .. tostring(gesture.pos.x) .. ", " .. tostring(gesture.pos.y) .. ") Plateau: (x=" .. tostring(x) .. ", y=" .. tostring(y) .. ")")
    if x < 1 or x > self.jeu.cols or y < 1 or y > self.jeu.rows then
      print("[TAP] Clic hors limites du plateau")
      return 
    end
    local _exp_0 = self.jeu.etat
    if "selection" == _exp_0 then
      return self:handle_selection(x, y)
    elseif "capture_avant" == _exp_0 then
      return self:handle_capture_avant(x, y)
    elseif "choix_depart" == _exp_0 then
      return self:handle_choix_depart(x, y)
    elseif "mouvement_regulier" == _exp_0 then
      return self:handle_mouvement_regulier(x, y)
    elseif "capture_apres" == _exp_0 then
      return self:handle_capture_apres(x, y)
    end
  end
  _with_0.set_event_text = function(self, event)
    self.last_event = event
    self.event_text_widget:setText(event)
    print("[RITHMOMACHIE] " .. tostring(event))
    return UIManager:setDirty(self, function()
      return "ui", self[1].dimen
    end)
  end
  _with_0.handle_selection = function(self, x, y)
    local piece = self.jeu:get_piece({
      x,
      y
    })
    if self.jeu.piece_en_reserve then
      local couleur = self.jeu.joueur_actuel
      if couleur == "blanc" and y ~= 1 then
        self:set_event_text("Les blancs réintroduisent sur la ligne 1")
        self:dessiner()
        return 
      end
      if couleur == "noir" and y ~= self.jeu.rows then
        self:set_event_text("Les noirs réintroduisent sur la ligne " .. tostring(self.jeu.rows))
        self:dessiner()
        return 
      end
      if self.jeu:introduire_piece_reserve(self.jeu.piece_selectionnee, {
        x,
        y
      }) then
        local piece_notation = RithmomachiaJeu.piece_notation(self.jeu.piece_selectionnee)
        local end_notation = RithmomachiaJeu.pos_to_notation(x, y)
        self.jeu.piece_en_reserve = false
        self.mouvement_affiche = false
        print("[RÉINTRODUCTION] " .. tostring(piece_notation) .. " " .. tostring(end_notation))
        self:set_event_text("Pièce réintroduite - attendre captures")
        self:dessiner()
        return 
      else
        self:set_event_text("Réintroduction impossible (case occupée)")
        self:dessiner()
        return 
      end
    end
    if piece and piece.couleur == self.jeu.joueur_actuel then
      if self.jeu.piece_selectionnee and self.jeu.piece_selectionnee[1] == x and self.jeu.piece_selectionnee[2] == y then
        self.jeu.piece_selectionnee = nil
        self:set_event_text("Pièce déselectionnée")
      else
        self.jeu.piece_selectionnee = piece
        self.jeu.etat = "capture_avant"
        print("[SELECTION] " .. tostring(piece:to_s()) .. " - Mode capture libre")
        self:set_event_text("Double-clic pour ignorer captures et bouger")
      end
      self:dessiner()
      return 
    end
    if self.jeu.piece_selectionnee then
      local coups = self.jeu:coups_possibles({
        self.jeu.piece_selectionnee[1],
        self.jeu.piece_selectionnee[2]
      })
      for _index_0 = 1, #coups do
        local coup = coups[_index_0]
        if self.jeu:est_a(coup, x, y) then
          local start_notation = RithmomachiaJeu.pos_to_notation(self.jeu.piece_selectionnee[1], self.jeu.piece_selectionnee[2])
          local end_notation = RithmomachiaJeu.pos_to_notation(x, y)
          self.jeu:deplacer({
            self.jeu.piece_selectionnee[1],
            self.jeu.piece_selectionnee[2]
          }, {
            x,
            y
          })
          self.jeu.etat = "capture_apres"
          self.mouvement_affiche = false
          print("[MOUVEMENT] " .. tostring(self.jeu.piece_selectionnee:to_s()) .. " " .. tostring(start_notation) .. "-" .. tostring(end_notation))
          self:set_event_text("Pièce déplacée")
          self:dessiner()
          return 
        end
      end
    end
    self:set_event_text("Action invalide")
    return self:dessiner()
  end
  _with_0.choisir_capture_pyramide = function(self, piece, x, y, on_capture)
    ButtonDialog = require("ui/widget/buttondialog")
    local buttons = { }
    insert(buttons, {
      {
        text = "Capturer toute la pyramide",
        callback = function()
          UIManager:close(self.capture_dialog)
          return on_capture(nil)
        end
      }
    })
    if piece.etages then
      for i, etage in ipairs(piece.etages) do
        local etage_notation = RithmomachiaJeu.piece_notation(etage)
        insert(buttons, {
          {
            text = "Capturer étage " .. tostring(etage_notation),
            callback = function()
              UIManager:close(self.capture_dialog)
              return on_capture(etage)
            end
          }
        })
      end
    end
    insert(buttons, {
      {
        text = "Annuler",
        callback = function()
          return UIManager:close(self.capture_dialog)
        end
      }
    })
    self.capture_dialog = ButtonDialog:new({
      buttons = buttons,
      title = "Choix de capture"
    })
    UIManager:show(self.capture_dialog)
    return UIManager:setDirty(self.capture_dialog, "ui")
  end
  _with_0.handle_capture_avant = function(self, x, y)
    for i, capture_info in ipairs(self.jeu.captures_temporaires) do
      if capture_info.pos[1] == x and capture_info.pos[2] == y then
        local piece = capture_info.piece
        local etage_pris = capture_info.etage_pris
        local px, py
        do
          local _obj_0 = capture_info.pos
          px, py = _obj_0[1], _obj_0[2]
        end
        if etage_pris then
          if piece and piece.forme == "pyramide" and piece.etages then
            insert(piece.etages, etage_pris)
            self.sprites[piece] = nil
          end
        else
          if piece then
            self.jeu.plateau[py][px] = piece
          end
        end
        table.remove(self.jeu.captures_temporaires, i)
        for j, libered_pos in ipairs(self.jeu.cases_liberees) do
          if libered_pos[1] == px and libered_pos[2] == py then
            table.remove(self.jeu.cases_liberees, j)
            break
          end
        end
        local piece_notation = RithmomachiaJeu.piece_notation(piece)
        self:set_event_text(tostring(piece_notation) .. " remis en place")
        self:dessiner()
        return 
      end
    end
    local piece = self.jeu:get_piece({
      x,
      y
    })
    if piece and piece.couleur ~= self.jeu.joueur_actuel then
      local do_capture
      do_capture = function(etage_choisi)
        local attaquant_notation
        if self.jeu.piece_selectionnee then
          attaquant_notation = RithmomachiaJeu.piece_notation(self.jeu.piece_selectionnee)
        end
        local victime_notation = RithmomachiaJeu.piece_notation(piece)
        local victime_pos = RithmomachiaJeu.pos_to_notation(x, y)
        if etage_choisi then
          local found = false
          for i, e in ipairs(piece.etages) do
            if e == etage_choisi then
              table.remove(piece.etages, i)
              found = true
              break
            end
          end
          if found then
            victime_notation = RithmomachiaJeu.piece_notation(etage_choisi)
            insert(self.jeu.captures_temporaires, {
              pos = {
                x,
                y
              },
              piece = piece,
              etage_pris = etage_choisi
            })
            self.sprites[piece] = nil
            if #piece.etages == 0 then
              self.jeu.plateau[y][x] = nil
              insert(self.jeu.cases_liberees, {
                x,
                y
              })
            end
          end
        else
          insert(self.jeu.captures_temporaires, {
            pos = {
              x,
              y
            },
            piece = piece,
            etage_pris = nil
          })
          self.jeu.plateau[y][x] = nil
          insert(self.jeu.cases_liberees, {
            x,
            y
          })
        end
        self.jeu.a_fait_capture_avant = true
        print("[CAPTURE AVANT] " .. tostring(attaquant_notation) .. "x" .. tostring(victime_notation) .. tostring(victime_pos))
        self:set_event_text("Pièce capturée (à valider en fin de phase)")
        return self:dessiner()
      end
      if piece.forme == "pyramide" then
        self:choisir_capture_pyramide(piece, x, y, do_capture)
        return 
      else
        do_capture(nil)
        return 
      end
    end
    if x == self.jeu.piece_selectionnee[1] and y == self.jeu.piece_selectionnee[2] then
      if #self.jeu.cases_liberees > 0 then
        self.jeu.etat = "choix_depart"
        self:set_event_text("Choisissez une case grisée comme point de départ")
      else
        self.jeu.etat = "mouvement_regulier"
        self:set_event_text("Déplacement libre (régulier ou irrégulier)")
      end
      self:dessiner()
      return 
    end
    return self:dessiner()
  end
  _with_0.handle_choix_depart = function(self, x, y)
    for i, libered_pos in ipairs(self.jeu.cases_liberees) do
      if libered_pos[1] == x and libered_pos[2] == y then
        local old_x, old_y = self.jeu.piece_selectionnee[1], self.jeu.piece_selectionnee[2]
        self.jeu.plateau[old_y][old_x] = nil
        self.jeu.plateau[y][x] = self.jeu.piece_selectionnee
        self.jeu.piece_selectionnee[1], self.jeu.piece_selectionnee[2] = x, y
        table.remove(self.jeu.cases_liberees, i)
        self.jeu.etat = "mouvement_regulier"
        local pos_notation = RithmomachiaJeu.pos_to_notation(x, y)
        self:set_event_text("Départ depuis " .. tostring(pos_notation) .. " - mouvement régulier")
        self:dessiner()
        return 
      end
    end
    self:set_event_text("Cliquez sur une case grisée!")
    return self:dessiner()
  end
  _with_0.handle_mouvement_regulier = function(self, x, y)
    if self.jeu.piece_selectionnee then
      local coups
      if self.jeu.a_fait_capture_avant and not self.jeu.mode_libre then
        coups = self.jeu.piece_selectionnee:mouvements_reguliers()
      else
        coups = self.jeu.piece_selectionnee:coups_possibles()
      end
      for _index_0 = 1, #coups do
        local coup = coups[_index_0]
        if self.jeu:est_a(coup, x, y) then
          if not self.jeu:get_piece({
            x,
            y
          }) then
            local start_notation = RithmomachiaJeu.pos_to_notation(self.jeu.piece_selectionnee[1], self.jeu.piece_selectionnee[2])
            local end_notation = RithmomachiaJeu.pos_to_notation(x, y)
            self.jeu:deplacer({
              self.jeu.piece_selectionnee[1],
              self.jeu.piece_selectionnee[2]
            }, {
              x,
              y
            })
            self.jeu.etat = "capture_apres"
            self.mouvement_affiche = false
            local move_type = self.jeu.a_fait_capture_avant and "REGULIER" or "LIBRE"
            print("[MOUVEMENT " .. tostring(move_type) .. "] " .. tostring(start_notation) .. "-" .. tostring(end_notation))
            self:set_event_text("Pièce déplacée - captures après possibles")
            self:dessiner()
            return 
          end
        end
      end
    end
    local msg = self.jeu.a_fait_capture_avant and "Mouvement régulier uniquement!" or "Mouvement invalide!"
    self:set_event_text(msg)
    return self:dessiner()
  end
  _with_0.handle_capture_apres = function(self, x, y)
    for i, capture_info in ipairs(self.jeu.captures_temporaires) do
      if capture_info.pos[1] == x and capture_info.pos[2] == y then
        local piece = capture_info.piece
        local etage_pris = capture_info.etage_pris
        local px, py
        do
          local _obj_0 = capture_info.pos
          px, py = _obj_0[1], _obj_0[2]
        end
        if etage_pris then
          if piece and piece.forme == "pyramide" and piece.etages then
            insert(piece.etages, etage_pris)
            self.sprites[piece] = nil
          end
        else
          if piece then
            self.jeu.plateau[py][px] = piece
          end
        end
        table.remove(self.jeu.captures_temporaires, i)
        for j, libered_pos in ipairs(self.jeu.cases_liberees) do
          if libered_pos[1] == px and libered_pos[2] == py then
            table.remove(self.jeu.cases_liberees, j)
            break
          end
        end
        local piece_notation = RithmomachiaJeu.piece_notation(piece)
        self:set_event_text(tostring(piece_notation) .. " remis en place")
        self:dessiner()
        return 
      end
    end
    if not (self.mouvement_affiche) then
      local piece_pos = {
        self.jeu.piece_selectionnee[1],
        self.jeu.piece_selectionnee[2]
      }
      local piece_notation
      if self.jeu.piece_selectionnee then
        piece_notation = RithmomachiaJeu.piece_notation(self.jeu.piece_selectionnee)
      end
      local piece_notation_pos = RithmomachiaJeu.pos_to_notation(piece_pos[1], piece_pos[2])
      if piece_notation then
        self:set_event_text(tostring(piece_notation) .. tostring(piece_notation_pos) .. " - attendre captures")
      end
      self.mouvement_affiche = true
    end
    local piece = self.jeu:get_piece({
      x,
      y
    })
    if piece and piece.couleur ~= self.jeu.joueur_actuel then
      local do_capture
      do_capture = function(etage_choisi)
        local attaquant_notation
        if self.jeu.piece_selectionnee then
          attaquant_notation = RithmomachiaJeu.piece_notation(self.jeu.piece_selectionnee)
        end
        local victime_notation = RithmomachiaJeu.piece_notation(piece)
        local victime_pos = RithmomachiaJeu.pos_to_notation(x, y)
        if etage_choisi then
          local found = false
          for i, e in ipairs(piece.etages) do
            if e == etage_choisi then
              table.remove(piece.etages, i)
              found = true
              break
            end
          end
          if found then
            victime_notation = RithmomachiaJeu.piece_notation(etage_choisi)
            insert(self.jeu.captures_temporaires, {
              pos = {
                x,
                y
              },
              piece = piece,
              etage_pris = etage_choisi
            })
            self.sprites[piece] = nil
            if #piece.etages == 0 then
              self.jeu.plateau[y][x] = nil
              insert(self.jeu.cases_liberees, {
                x,
                y
              })
            end
          end
        else
          insert(self.jeu.captures_temporaires, {
            pos = {
              x,
              y
            },
            piece = piece,
            etage_pris = nil
          })
          self.jeu.plateau[y][x] = nil
          insert(self.jeu.cases_liberees, {
            x,
            y
          })
        end
        print("[CAPTURE APRES] " .. tostring(attaquant_notation) .. "x" .. tostring(victime_notation) .. tostring(victime_pos))
        self:set_event_text("Pièce capturée (à valider en fin de phase)")
        return self:dessiner()
      end
      if piece.forme == "pyramide" then
        self:choisir_capture_pyramide(piece, x, y, do_capture)
        return 
      else
        do_capture(nil)
        return 
      end
    end
    if x == self.jeu.piece_selectionnee[1] and y == self.jeu.piece_selectionnee[2] then
      self.jeu:finir_tour()
      self.mouvement_affiche = false
      self:set_event_text("Tour terminé")
      self:dessiner()
      return 
    end
    return self:dessiner()
  end
  _with_0.onTapClose = function(self)
    return UIManager:close(self)
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self[1].dimen
    end)
    return true
  end
  Plateau = _with_0
end
return {
  Plateau = Plateau
}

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
local jeu = require("latrunculorum")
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
  _with_0.init = function(self)
    if not Device:isTouchDevice() then
      return 
    end
    jeu:charger()
    if not (jeu.plateau) then
      jeu:commencer()
    end
    local padding = Size.padding.fullscreen
    local screen_h, screen_w = Screen:getHeight(), Screen:getWidth()
    local vertical = screen_h > screen_w
    if vertical then
      size = min(screen_w - 2 * padding, (screen_h - 100) - 2 * padding)
    else
      size = min(screen_h - 2 * padding, (screen_w - 200) - 2 * padding)
    end
    u = size / 8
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
    self.ges_events.Hold = {
      GestureRange:new({
        ges = "hold",
        range = zone
      })
    }
    self.bb, self.padding, self.u = bb, padding, u
    self.selected_piece = nil
    self.valid_moves = { }
    self.show_moves = false
    self.plateau = ImageWidget:new({
      image = bb
    })
    self.status = TextBoxWidget:new({
      w = size,
      face = face,
      text = "Latrunculorum\n"
    })
    local toggle_btn = { }
    toggle_btn = Button:new({
      text = "☐ Coups",
      callback = function()
        self.show_moves = not self.show_moves
        toggle_btn.text = self.show_moves and "☑ Coups" or "☐ Coups"
        self:dessinerPieces()
        UIManager:setDirty(toggle_btn)
        return UIManager:setDirty(self, function()
          return "ui", self[1][1].dimen
        end)
      end
    })
    local new_game_btn = Button:new({
      text = "Nouveau",
      callback = function()
        jeu:commencer()
        self.selected_piece = nil
        self.valid_moves = { }
        return self:dessinerPieces()
      end
    })
    local close_btn = Button:new({
      text = "X",
      callback = function()
        return self:onTapClose()
      end
    })
    local spacer_btn = WidgetContainer:new({
      dimen = Geom:new({
        h = 0,
        w = self.padding
      })
    })
    local controls = HorizontalGroup:new({
      toggle_btn,
      spacer_btn,
      new_game_btn,
      spacer_btn,
      close_btn
    })
    local right_content = { }
    if vertical then
      right_content = HorizontalGroup:new({
        self.status,
        spacer_btn,
        controls
      })
    else
      right_content = VerticalGroup:new({
        controls,
        self.status
      })
    end
    local right_panel = CenterContainer:new({
      dimen = Geom:new({
        h = screen_h,
        w = screen_w - size - 4 * self.padding
      }),
      right_content
    })
    local left_panel = TopContainer:new({
      dimen = Geom:new({
        h = screen_h,
        w = size
      }),
      self.plateau
    })
    local main_layout = { }
    if vertical then
      local bottom_content = VerticalGroup:new({
        controls,
        self.status
      })
      local bottom_panel = CenterContainer:new({
        dimen = Geom:new({
          h = screen_h - size,
          w = screen_w
        }),
        bottom_content
      })
      main_layout = VerticalGroup:new({
        TopContainer:new({
          dimen = Geom:new({
            h = size,
            w = screen_w
          }),
          self.plateau
        }),
        bottom_panel
      })
    else
      main_layout = HorizontalGroup:new({
        left_panel,
        WidgetContainer:new({
          dimen = Geom:new({
            h = 0,
            w = 2 * self.padding
          })
        }),
        right_panel
      })
    end
    self[1] = FrameContainer:new({
      background = Blitbuffer.COLOR_WHITE,
      WidgetContainer:new({
        dimen = Geom:new({
          h = screen_h,
          w = screen_w
        }),
        main_layout
      })
    })
    return self:dessinerPieces()
  end
  _with_0.dessinerPieces = function(self)
    self.bb:fill(Blitbuffer.COLOR_WHITE)
    local dark_gray = Blitbuffer.COLOR_DARK_GRAY
    local light_gray = Blitbuffer.COLOR_GRAY
    local square_color = nil
    for y = 1, 8 do
      for x = 1, 8 do
        if (x + y) % 2 == 0 then
          square_color = dark_gray
        else
          square_color = light_gray
        end
        self.bb:paintRect(floor((x - 1) * self.u), floor((y - 1) * self.u), floor(self.u), floor(self.u), square_color)
      end
    end
    for i = 0, 8 do
      self.bb:paintRect(0, floor(i * self.u), floor(8 * self.u), 1, Blitbuffer.COLOR_BLACK)
      self.bb:paintRect(floor(i * self.u), 0, 1, floor(8 * self.u), Blitbuffer.COLOR_BLACK)
    end
    for y = 1, 8 do
      for x = 1, 8 do
        local cell = jeu.plateau[y][x]
        if cell ~= 0 then
          local is_captured = cell == 11 or cell == 22
          local base_cell = is_captured and (cell % 10) or cell
          local piece_color = base_cell == 1 and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
          local outline_color = base_cell == 1 and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
          local cx = floor((x - 0.5) * self.u)
          local cy = floor((y - 0.5) * self.u)
          local radius = floor(0.35 * self.u)
          self.bb:paintCircle(cx, cy, radius, piece_color)
          self.bb:paintCircle(cx, cy, radius - 1, outline_color, nil)
          if is_captured then
            local inner_radius = floor(radius / 2)
            self.bb:paintCircle(cx, cy, inner_radius, Blitbuffer.COLOR_GRAY)
          end
          if self.selected_piece and self.selected_piece[1] == x and self.selected_piece[2] == y then
            self.bb:paintRect(floor((x - 1) * self.u + 2), floor((y - 1) * self.u + 2), floor(self.u - 4), floor(self.u - 4), outline_color)
          end
        end
      end
    end
    if self.show_moves then
      local _list_0 = self.valid_moves
      for _index_0 = 1, #_list_0 do
        local move = _list_0[_index_0]
        if move[1] and move[2] then
          self.bb:paintRect(floor((move[1] - 1) * self.u + self.u / 4), floor((move[2] - 1) * self.u + self.u / 4), floor(self.u / 2), floor(self.u / 2), Blitbuffer.COLOR_GRAY)
        end
      end
    end
    self:updateStatus()
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    return true
  end
  _with_0.updateStatus = function(self)
    local current_player = joueurs[jeu.joueur]
    local txt = "Latrunculorum\n"
    if jeu:is_placement_phase() then
      txt = txt .. "Phase 1: Positio\n"
      txt = txt .. "Joueur courant: " .. tostring(current_player) .. "\n"
      txt = txt .. (jeu:get_placement_status() .. "\n")
    else
      local captures = jeu:scores()
      txt = txt .. "Phase 2: Motus\n"
      txt = txt .. "Blancs: " .. tostring(captures[1]) .. " captifs\n"
      txt = txt .. "Noirs: " .. tostring(captures[2]) .. " captifs\n"
      txt = txt .. "---\n"
      txt = txt .. "Joueur courant: " .. tostring(current_player) .. "\n"
      if jeu.jumping_piece then
        txt = txt .. "[Sauts multiples]\n"
      end
      local game_over = jeu:game_over()
      if game_over then
        txt = txt .. "Fin du jeu!"
      elseif not jeu:coup_possible() then
        txt = txt .. "Pas de coups possibles!"
      end
    end
    return self.status:setText(txt)
  end
  _with_0.onCloseWidget = function(self)
    return UIManager:setDirty(nil, "full")
  end
  _with_0.onHold = function(self)
    jeu:commencer()
    self.selected_piece = nil
    self.valid_moves = { }
    self:dessinerPieces()
    return true
  end
  _with_0.end_turn = function(self)
    if jeu.jumping_piece then
      jeu:end_jump_sequence()
      self.selected_piece = nil
      self.valid_moves = { }
      self:dessinerPieces()
      return true
    end
    return false
  end
  _with_0.onTap = function(self, __, g)
    local x, y
    do
      local _obj_0 = g.pos
      x, y = _obj_0.x, _obj_0.y
    end
    local bx = 1 + floor(((x - self.padding) / self.u))
    local by = 1 + floor(((y - self.padding) / self.u))
    if not (bx >= 1 and bx <= 8 and by >= 1 and by <= 8) then
      return true
    end
    if jeu:is_placement_phase() then
      local success = jeu:placer_piece_phase1(bx, by)
      if success then
        jeu:sauver()
      end
      self:dessinerPieces()
      return true
    end
    if jeu.jumping_piece then
      if bx == jeu.jumping_piece[1] and by == jeu.jumping_piece[2] then
        self.selected_piece = nil
        self.valid_moves = { }
        self:dessinerPieces()
        return true
      end
      local success, status = jeu:placer(jeu.jumping_piece[1], jeu.jumping_piece[2], bx, by)
      if success then
        jeu:sauver()
        if status == "jump_sequence" then
          self.selected_piece = {
            bx,
            by
          }
          self.valid_moves = jeu:get_jumps(bx, by)
        else
          self.selected_piece = nil
          self.valid_moves = { }
        end
        local game_over = jeu:game_over()
        if game_over then
          _ = nil
        end
        self:dessinerPieces()
      else
        self:dessinerPieces()
      end
      return true
    end
    if not (self.selected_piece) then
      if jeu:is_my_active_piece(bx, by) then
        self.selected_piece = {
          bx,
          by
        }
        self.valid_moves = jeu:get_moves(bx, by)
        self:dessinerPieces()
        return true
      end
      return true
    end
    if self.selected_piece[1] == bx and self.selected_piece[2] == by then
      self.selected_piece = nil
      self.valid_moves = { }
      self:dessinerPieces()
      return true
    end
    local success, status = jeu:placer(self.selected_piece[1], self.selected_piece[2], bx, by)
    if success then
      jeu:sauver()
      if status == "jump_sequence" then
        self.selected_piece = {
          bx,
          by
        }
        self.valid_moves = jeu:get_jumps(bx, by)
      else
        self.selected_piece = nil
        self.valid_moves = { }
      end
      local game_over = jeu:game_over()
      if game_over then
        _ = nil
      end
      self:dessinerPieces()
    else
      if jeu:is_my_active_piece(bx, by) then
        self.selected_piece = {
          bx,
          by
        }
        self.valid_moves = jeu:get_moves(bx, by)
      else
        self.selected_piece = nil
        self.valid_moves = { }
      end
      self:dessinerPieces()
    end
    return true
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
return {
  Plateau = Plateau
}

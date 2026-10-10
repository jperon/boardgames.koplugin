local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InputContainer = require("ui/widget/container/inputcontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local VerticalGroup = require("ui/widget/verticalgroup")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local ImageWidget = require("ui/widget/imagewidget")
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local ReaderUI = require("apps/reader/readerui")
local GestureRange = require("ui/gesturerange")
local DataStorage = require("datastorage")
local Screen = Device.screen
local Geom = require("ui/geometry")
local CheckersEngine = require("bg_checkers")
local ui_common = require("ui_common")
local AiCheckers = require("ai_checkers")
local Adversaire = require("adversaire")
local dialogue_partie = require("dialogue_partie")
local bg_ouverture = require("bg_ouverture")
local Ouverture = bg_ouverture.Ouverture
local Reglages = bg_ouverture.Reglages
local CONFIG_SAV = tostring(DataStorage:getDataDir()) .. "/checkers_config.sav"
local PARTIE_SAV = tostring(DataStorage:getDataDir()) .. "/checkers_game.sav"
local dbg
dbg = function(msg, ...)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.dbg then
    return logger.dbg(msg, ...)
  end
end
local CheckersPlugin = InputContainer:extend({
  modal = true,
  show_hints = false,
  board_size = 10,
  init = function(self)
    self.game = CheckersEngine({
      board_size = self.board_size,
      king_flying = self.board_size == 10,
      pawn_captures_backward = self.board_size == 10
    })
    self:load_game()
    self:charger_config()
    self.width = Screen:getWidth()
    self.height = Screen:getHeight()
    local button_bar_height = 70
    local num_squares = self.board_size
    local min_dim = math.min(self.width, self.height - button_bar_height)
    self.cell_size = math.floor((min_dim - 40) / num_squares)
    self.board_pixel_size = self.cell_size * num_squares
    self.offset_x = math.floor((self.width - self.board_pixel_size) / 2)
    self.offset_y = math.floor((self.height - button_bar_height - self.board_pixel_size) / 2)
    self.bb = ui_common.create_board_buffer(self.board_pixel_size)
    self.image_widget = ImageWidget:new({
      image = self.bb
    })
    self:build_sprites()
    self.turn_bb = Blitbuffer.new(30, 30)
    self.turn_widget = ImageWidget:new({
      image = self.turn_bb
    })
    self.hints_button = Button:new({
      text = (function()
        if self.show_hints then
          return "⊗ Coups"
        else
          return "⊕ Coups"
        end
      end)(),
      callback = function()
        self.show_hints = not self.show_hints
        self.hints_button:setText((function()
          if self.show_hints then
            return "⊗ Coups"
          else
            return "⊕ Coups"
          end
        end)())
        self:save_game()
        return self:draw_board()
      end,
      bordersize = 1,
      padding = 5
    })
    self.new_game_button = Button:new({
      text = "Nouvelle partie…",
      callback = function()
        return self:ouvrir_nouvelle_partie()
      end,
      bordersize = 1,
      padding = 5
    })
    self.screenshot_button = Button:new({
      text = "📷",
      callback = function()
        local dir = DataStorage:getDataDir() .. "/screenshots"
        os.execute("mkdir -p " .. dir)
        local filename = dir .. "/checkers_" .. os.date("%Y%m%d_%H%M%S") .. ".png"
        if Screen.bb:writePNG(filename) then
          return UIManager:show(InfoMessage:new({
            text = "Capture enregistrée:\n" .. filename,
            timeout = 3,
            modal = true
          }))
        else
          return UIManager:show(InfoMessage:new({
            text = "Erreur capture",
            timeout = 3,
            modal = true
          }))
        end
      end,
      bordersize = 1,
      padding = 5
    })
    self.quit_button = Button:new({
      text = "✕ Quitter",
      callback = function()
        self:save_game()
        UIManager:close(self)
        if self.parent then
          UIManager:close(self.parent)
          return UIManager:setDirty(self.parent, "ui")
        end
      end,
      bordersize = 1,
      padding = 5
    })
    self.ges_events = {
      Tap = {
        GestureRange:new({
          ges = "tap",
          range = Geom:new({
            x = self.offset_x,
            y = self.offset_y,
            w = self.board_pixel_size,
            h = self.board_pixel_size
          })
        })
      }
    }
    local board_widget = FrameContainer:new({
      background = Blitbuffer.COLOR_WHITE,
      padding = 0,
      CenterContainer:new({
        dimen = Geom:new({
          w = self.width,
          h = self.height - 70
        }),
        self.image_widget
      })
    })
    local button_group = FrameContainer:new({
      background = Blitbuffer.COLOR_WHITE,
      bordersize = 1,
      padding = 5,
      HorizontalGroup:new({
        self.turn_widget,
        self.hints_button,
        self.new_game_button,
        self.screenshot_button,
        self.quit_button
      })
    })
    self[1] = VerticalGroup:new({
      board_widget,
      button_group
    })
    return self:demarrer_ouverture()
  end,
  charger_config = function(self)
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
          self.config.joueur = tonumber(joueur) or 1
          self.config.niveau = tonumber(niveau) or 5
        end
      end
    end
    self:sauver_config()
    self.nb_machine = self.config.machine and (3 - self.config.joueur) or nil
  end,
  appliquer_config = function(self, cfg, reset)
    if reset == nil then
      reset = false
    end
    cfg = cfg or { }
    self:fermer_adversaire()
    self.config = {
      machine = cfg.machine and true or false,
      joueur = cfg.joueur or 1,
      niveau = cfg.niveau or 5
    }
    if reset then
      self.game:reset()
    end
    self:sauver_config()
    self:save_game()
    self:draw_board()
    return self:machine_tour()
  end,
  coups_joues = function(self)
    local fresh = CheckersEngine({
      board_size = self.board_size,
      king_flying = self.board_size == 10,
      pawn_captures_backward = self.board_size == 10
    })
    local cur, ref = self.game:serialize(), fresh:serialize()
    for i = 2, self.board_size + 1 do
      if cur[i] ~= ref[i] then
        return 1
      end
    end
    if cur[self.board_size + 2] ~= ref[self.board_size + 2] then
      return 1
    end
    return 0
  end,
  demarrer_ouverture = function(self)
    local existe = false
    do
      local f = io.open(PARTIE_SAV, "r")
      if f then
        existe = true
        f:close()
      end
    end
    local finie = self.game.winner ~= nil
    local defauts = Reglages.charger("checkers")
    local choix = Ouverture.choisir({
      existe = existe,
      finie = finie,
      config = self.config,
      defauts = defauts
    })
    dbg("checkers : ouverture", choix.mode)
    if choix.mode == "reprendre" then
      return self:appliquer_config(choix.config, false)
    else
      return self:appliquer_config(choix.config, true)
    end
  end,
  ouvrir_dialogue = function(self)
    local defauts = Reglages.charger("checkers")
    local plateau = self
    return dialogue_partie.ouvrir({
      titre = (function()
        if self.board_size == 10 then
          return "Dames (10×10)"
        else
          return "Checkers (8×8)"
        end
      end)(),
      machine_possible = true,
      niveau = defauts.niveau or 5,
      rappel = function(cfg)
        Reglages.sauver("checkers", {
          niveau = cfg.niveau,
          joueur = cfg.joueur
        })
        return plateau:appliquer_config(cfg, true)
      end
    })
  end,
  ouvrir_nouvelle_partie = function(self)
    if Ouverture.doit_confirmer({
      coups_joues = self:coups_joues(),
      finie = self.game.winner ~= nil
    }) then
      dbg("checkers : confirmation abandon")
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
  end,
  sauver_config = function(self)
    do
      local f = io.open(CONFIG_SAV, "w")
      if f then
        f:write(tostring(self.config.machine and 1 or 0) .. " " .. tostring(self.config.joueur) .. " " .. tostring(self.config.niveau or 5) .. "\n")
        return f:close()
      end
    end
  end,
  fermer_adversaire = function(self)
    if self.adversaire then
      self.adversaire:fermer()
      self.adversaire = nil
    end
    self.machine_reflechit = false
    self.position_ai = nil
    return true
  end,
  machine_tour = function(self)
    if not (self.config.machine) then
      return 
    end
    if self.machine_reflechit then
      return 
    end
    if self.game.winner then
      return 
    end
    if self.game.turn == self.nb_machine then
      return self:jouer_coup_machine()
    end
  end,
  jouer_coup_machine = function(self)
    self.machine_reflechit = true
    self.position_ai = AiCheckers.depuis_jeu(self.game)
    self.adversaire = Adversaire.nouveau({
      niveau = self.config.niveau
    })
    self.adversaire:reflechir(self.position_ai, function(coup)
      return self:appliquer_coup_machine(coup)
    end)
    self.hints_button:setText("⊗ réfléchit…")
    return self:draw_board()
  end,
  rejouer_coup_machine = function(self, coup)
    local clics = self.position_ai:vers_clics(coup)
    local dx, dy
    do
      local _obj_0 = clics[1]
      dx, dy = _obj_0[1], _obj_0[2]
    end
    self.game:select_piece(dx, dy)
    for i = 2, #clics do
      local mx, my
      do
        local _obj_0 = clics[i]
        mx, my = _obj_0[1], _obj_0[2]
      end
      self.game:move(mx, my)
    end
  end,
  appliquer_coup_machine = function(self, coup)
    self.machine_reflechit = false
    if self.adversaire then
      self.adversaire:fermer()
      self.adversaire = nil
    end
    if coup then
      self:rejouer_coup_machine(coup)
    end
    self.position_ai = nil
    self.hints_button:setText((function()
      if self.show_hints then
        return "⊗ Coups"
      else
        return "⊕ Coups"
      end
    end)())
    self:save_game()
    self:draw_board()
    if self.game.winner then
      return UIManager:show(ConfirmBox:new({
        text = "Partie terminée! Vainqueur: " .. (self.game.winner == 1 and "Blancs" or "Noirs"),
        ok_text = "Nouvelle partie",
        cancel_text = "Fermer",
        modal = true,
        ok_callback = function()
          self.game:reset()
          self:save_game()
          self:draw_board()
          return self:machine_tour()
        end,
        cancel_callback = function()
          return UIManager:close(self)
        end
      }))
    else
      return self:machine_tour()
    end
  end,
  onShow = function(self)
    UIManager:setDirty(self, "ui")
    UIManager:scheduleIn(2, function()
      local b = self.new_game_button
      if b and b.dimen then
        return dbg("checkers : bouton nouvelle partie", b.dimen.x, b.dimen.y, b.dimen.w, b.dimen.h)
      end
    end)
    return true
  end,
  onClose = function(self) end,
  onCloseWidget = function(self)
    self:fermer_adversaire()
    self.ges_events = { }
    return UIManager:setDirty(nil, "full")
  end,
  build_sprites = function(self)
    self.piece_r = math.floor(self.cell_size * 0.4)
    self.hint_r = math.floor(self.cell_size / 6)
    local r = self.piece_r
    local hr = self.hint_r
    local white = Blitbuffer.Color8A(0xFF, 0xFF)
    local black = Blitbuffer.Color8A(0x00, 0xFF)
    local new_piece_sprite
    new_piece_sprite = function()
      return Blitbuffer.new(2 * r + 3, 2 * r + 3, Blitbuffer.TYPE_BB8A)
    end
    self.sprite_white_man = new_piece_sprite()
    self.sprite_white_man:paintCircle(r + 1, r + 1, r, white)
    self.sprite_white_man:paintCircle(r + 1, r + 1, r, black, 2)
    self.sprite_white_king = new_piece_sprite()
    self.sprite_white_king:paintCircle(r + 1, r + 1, r, white)
    self.sprite_white_king:paintCircle(r + 1, r + 1, r, black, 2)
    self.sprite_white_king:paintCircle(r + 1, r + 1, math.floor(r / 2), black, 1)
    self.sprite_black_man = new_piece_sprite()
    self.sprite_black_man:paintCircle(r + 1, r + 1, r, black)
    self.sprite_black_king = new_piece_sprite()
    self.sprite_black_king:paintCircle(r + 1, r + 1, r, black)
    self.sprite_black_king:paintCircle(r + 1, r + 1, math.floor(r / 2), white, 2)
    self.sprite_hint = Blitbuffer.new(2 * hr + 3, 2 * hr + 3, Blitbuffer.TYPE_BB8A)
    return self.sprite_hint:paintCircle(hr + 1, hr + 1, hr, black)
  end,
  draw_board = function(self)
    self.bb:fill(Blitbuffer.COLOR_WHITE)
    self.turn_bb:fill(Blitbuffer.COLOR_WHITE)
    local cx, cy, r = 15, 15, 12
    if self.game.turn == 1 then
      self.turn_bb:paintCircle(cx, cy, r, Blitbuffer.COLOR_WHITE)
      self.turn_bb:paintCircle(cx, cy, r, Blitbuffer.COLOR_BLACK, 2)
    else
      self.turn_bb:paintCircle(cx, cy, r, Blitbuffer.COLOR_BLACK)
    end
    for y = 1, self.board_size do
      for x = 1, self.board_size do
        if (x + y) % 2 == 1 then
          self.bb:paintRect((x - 1) * self.cell_size, (y - 1) * self.cell_size, self.cell_size, self.cell_size, Blitbuffer.COLOR_GRAY_9)
        end
      end
    end
    if self.game.selected then
      local sx, sy
      do
        local _obj_0 = self.game.selected
        sx, sy = _obj_0[1], _obj_0[2]
      end
      self.bb:paintRect((sx - 1) * self.cell_size, (sy - 1) * self.cell_size, self.cell_size, self.cell_size, Blitbuffer.COLOR_GRAY_5)
    end
    local moves = self.game:get_possible_moves_for_selected()
    if self.show_hints then
      for _index_0 = 1, #moves do
        local m = moves[_index_0]
        local dx, dy
        do
          local _obj_0 = m.dest
          dx, dy = _obj_0[1], _obj_0[2]
        end
        cx = math.floor((dx - 1) * self.cell_size + self.cell_size / 2)
        cy = math.floor((dy - 1) * self.cell_size + self.cell_size / 2)
        self.bb:alphablitFrom(self.sprite_hint, cx - (self.hint_r + 1), cy - (self.hint_r + 1))
      end
    end
    for y = 1, self.board_size do
      for x = 1, self.board_size do
        local piece = self.game:get_piece(x, y)
        if piece then
          cx = math.floor((x - 1) * self.cell_size + self.cell_size / 2)
          cy = math.floor((y - 1) * self.cell_size + self.cell_size / 2)
          local sprite
          if piece:is_white() then
            if piece:is_king() then
              sprite = self.sprite_white_king
            else
              sprite = self.sprite_white_man
            end
          else
            if piece:is_king() then
              sprite = self.sprite_black_king
            else
              sprite = self.sprite_black_man
            end
          end
          self.bb:alphablitFrom(sprite, cx - (self.piece_r + 1), cy - (self.piece_r + 1))
        end
      end
    end
    return UIManager:setDirty(self, "ui")
  end,
  onTap = function(self, arg, gesture)
    if gesture.pos.x < 100 and gesture.pos.y < 100 then
      UIManager:close(self)
      return 
    end
    if self.config.machine and (self.machine_reflechit or self.game.turn ~= self.config.joueur) then
      return 
    end
    local x = math.ceil((gesture.pos.x - self.offset_x) / self.cell_size)
    local y = math.ceil((gesture.pos.y - self.offset_y) / self.cell_size)
    if x >= 1 and x <= self.board_size and y >= 1 and y <= self.board_size then
      if self.game:select_piece(x, y) then
        self:save_game()
        return self:draw_board()
      else
        if self.game:move(x, y) then
          self:save_game()
          self:draw_board()
          if self.game.winner then
            return UIManager:show(ConfirmBox:new({
              text = "Partie terminée! Vainqueur: " .. (self.game.winner == 1 and "Blancs" or "Noirs"),
              ok_text = "Nouvelle partie",
              cancel_text = "Fermer",
              modal = true,
              ok_callback = function()
                self.game:reset()
                self:save_game()
                self:draw_board()
                return self:machine_tour()
              end,
              cancel_callback = function()
                return UIManager:close(self)
              end
            }))
          else
            return self:machine_tour()
          end
        end
      end
    else
      if gesture.pos.x > self.width - 60 and gesture.pos.y < 60 then
        return self:show_menu()
      end
    end
  end,
  show_menu = function(self)
    local hints_text
    if self.show_hints then
      hints_text = "Masquer les coups"
    else
      hints_text = "Afficher les coups"
    end
    local buttons = {
      {
        {
          text = "Nouvelle partie",
          callback = function()
            UIManager:close(self.menu_dialog)
            self:save_game()
            self.game:reset()
            return self:draw_board()
          end
        }
      },
      {
        {
          text = hints_text,
          callback = function()
            UIManager:close(self.menu_dialog)
            self.show_hints = not self.show_hints
            self:save_game()
            return self:draw_board()
          end
        }
      },
      {
        {
          text = "Règles",
          callback = function()
            UIManager:close(self.menu_dialog)
            return self:show_rules()
          end
        }
      },
      {
        {
          text = "Sortie",
          callback = function()
            UIManager:close(self.menu_dialog)
            self:save_game()
            return UIManager:close(self)
          end
        }
      }
    }
    self.menu_dialog = ButtonDialog:new({
      buttons = buttons,
      modal = true
    })
    return UIManager:show(self.menu_dialog)
  end,
  save_game = function(self)
    local f = io.open(DataStorage:getDataDir() .. "/checkers_game.sav", "w")
    if f then
      local lines = self.game:serialize()
      table.insert(lines, (function()
        if self.show_hints then
          return "1"
        else
          return "0"
        end
      end)())
      f:write(table.concat(lines, "\n"))
      return f:close()
    end
  end,
  load_game = function(self)
    local save_file = DataStorage:getDataDir() .. "/checkers_game.sav"
    local f = io.open(save_file, "r")
    if f then
      local lines
      do
        local _accum_0 = { }
        local _len_0 = 1
        for line in f:lines() do
          _accum_0[_len_0] = line
          _len_0 = _len_0 + 1
        end
        lines = _accum_0
      end
      f:close()
      if #lines >= 2 then
        local saved_board_size = tonumber(lines[1]) or 8
        self.board_size = saved_board_size
        self.game = CheckersEngine({
          board_size = self.board_size,
          king_flying = self.board_size == 10,
          pawn_captures_backward = self.board_size == 10
        })
        self.game:deserialize(lines)
        self.show_hints = lines[self.board_size + 5] == "1"
      end
    end
  end,
  show_rules = function(self)
    local info = debug.getinfo(1, "S")
    local plugin_dir = info.source:match("@(.*/)")
    local rules_path = plugin_dir .. "Regles.md"
    return ReaderUI:showReader(rules_path)
  end
})
local Checkers
do
  local _with_0 = WidgetContainer:extend({
    name = "checkers",
    is_doc_only = false
  })
  _with_0.init = function(self)
    if self.ui and self.ui.menu then
      return self.ui.menu:registerToMainMenu(self)
    end
  end
  _with_0.addToMainMenu = function(self, menu_items)
    menu_items.checkers = {
      text = "Checkers",
      sorting_hint = "more_tools",
      callback = function()
        return self:showModeSelection()
      end
    }
  end
  _with_0.showModeSelection = function(self)
    local buttons = {
      {
        {
          text = "♟ Dames (10x10)",
          callback = function()
            UIManager:close(self.mode_dialog)
            return self:demander_config(10)
          end
        }
      },
      {
        {
          text = "♙ Checkers (8x8)",
          callback = function()
            UIManager:close(self.mode_dialog)
            return self:demander_config(8)
          end
        }
      }
    }
    self.mode_dialog = ButtonDialog:new({
      buttons = buttons,
      modal = true
    })
    UIManager:show(self.mode_dialog)
    return UIManager:scheduleIn(2, function()
      local t = self.mode_dialog.buttontable
      for i, ligne in ipairs((t and t.buttons_layout or { })) do
        local b = ligne[1]
        if b and b.dimen then
          dbg("checkers : mode bouton", i, b.dimen.x, b.dimen.y, b.dimen.w, b.dimen.h)
        end
      end
    end)
  end
  _with_0.demander_config = function(self, board_size)
    return self:newGame(board_size)
  end
  _with_0.newGame = function(self, board_size)
    if board_size == nil then
      board_size = 10
    end
    local save_file = DataStorage:getDataDir() .. "/checkers_game.sav"
    local f = io.open(save_file, "r")
    if f then
      local first_line = f:read("*l")
      f:close()
      local saved_board_size = tonumber(first_line) or 10
      if saved_board_size ~= board_size then
        os.remove(save_file)
      end
    end
    local plugin = CheckersPlugin:new({
      parent = self,
      board_size = board_size
    })
    return UIManager:show(plugin)
  end
  Checkers = _with_0
end
local CheckersModule = {
  CheckersPlugin = CheckersPlugin,
  showModeSelection = function(self, parent_plugin)
    local checkers = Checkers:new({
      ui = parent_plugin.ui
    })
    return checkers:showModeSelection()
  end
}
return CheckersModule

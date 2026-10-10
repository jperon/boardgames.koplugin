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
local OverlapGroup = require("ui/widget/overlapgroup")
local VerticalGroup = require("ui/widget/verticalgroup")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local RenderText = require("ui/rendertext")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local Button = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local _ = require("gettext")
local Screen = Device.screen
local ceil, abs, min, max, floor
do
  local _obj_0 = math
  ceil, abs, min, max, floor = _obj_0.ceil, _obj_0.abs, _obj_0.min, _obj_0.max, _obj_0.floor
end
local insert, remove
do
  local _obj_0 = table
  insert, remove = _obj_0.insert, _obj_0.remove
end
local open
open = io.open
local Moteur = require("ai_rithmomachia")
local V = require("victoires_ui")
local BG = require("bg_ouverture")
local BLANC, NOIR = V.BLANC, V.NOIR
local ROWS, COLS = V.ROWS, V.COLS
local ok_ds, DataStorage = pcall(require, "datastorage")
local SAV = ok_ds and tostring(DataStorage.getDataDir()) .. "/rithmomachia_partie.sav" or nil
local dbg
dbg = function(msg, mode)
  local ok, logger = pcall(require, "logger")
  if not (ok and logger and logger.dbg) then
    return 
  end
  if mode then
    return logger.dbg(msg, mode)
  else
    return logger.dbg(msg)
  end
end
local valeur_de
valeur_de = function(p)
  if not (p) then
    return 0
  end
  if not (p.forme == "pyramide") then
    return p.valeur
  end
  local s = 0
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    s = s + e.valeur
  end
  return s
end
local meme_piece
meme_piece = function(a, b)
  if (a == nil) ~= (b == nil) then
    return false
  end
  if a == nil then
    return true
  end
  if not (a.forme == b.forme and a.couleur == b.couleur) then
    return false
  end
  if a.forme == "pyramide" then
    if not (a.etages and b.etages and #a.etages == #b.etages) then
      return false
    end
    for i = 1, #a.etages do
      local ea, eb = a.etages[i], b.etages[i]
      if not (ea.forme == eb.forme and ea.valeur == eb.valeur) then
        return false
      end
    end
    return true
  end
  return a.valeur == b.valeur
end
local estimer_coups
estimer_coups = function(jeu)
  local ref = Moteur.nouveau({
    victoires = jeu.victoires,
    nul_apres = jeu.nul_apres
  })
  if jeu.trait ~= ref.trait then
    return 1
  end
  local _list_0 = {
    BLANC,
    NOIR
  }
  for _index_0 = 1, #_list_0 do
    local j = _list_0[_index_0]
    if #(jeu.reserve[j] or { }) ~= #(ref.reserve[j] or { }) then
      return 1
    end
    if #(jeu.capturees[j] or { }) ~= #(ref.capturees[j] or { }) then
      return 1
    end
  end
  for y = 1, ROWS do
    for x = 1, COLS do
      if not (meme_piece(ref:piece(x, y), jeu:piece(x, y))) then
        return 1
      end
    end
  end
  return 0
end
local UIPiece
do
  local _class_0
  local _base_0 = {
    _dessiner_base = function(self)
      return error("Must implement _dessiner_base")
    end,
    _ajouter_texte = function(self)
      local v = valeur_de(self.piece)
      if v and v > 0 then
        local text = tostring(v)
        local fw = floor(self.u * 0.2)
        local dx = floor((fw * 0.9 * #text) / 2)
        local dy = -floor(fw * 1)
        local text_color = self.piece.couleur == NOIR and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
        return RenderText:renderUtf8Text(self.bb, self.cx - dx, self.cy - dy, self.font, text, true, true, text_color)
      end
    end,
    draw = function(self, dest_bb, x, y)
      return dest_bb:blitFrom(self.bb, x - floor(self.size / 2), y - floor(self.size / 2))
    end,
    free = function(self)
      return self.bb:free()
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, piece, u, font)
      self.piece, self.u, self.font = piece, u, font
      self.r = floor(self.u * 0.4)
      self.size = floor(2 * self.r) + 4
      self.bb = Blitbuffer.new(self.size, self.size)
      self.cx = floor(self.size / 2)
      self.cy = floor(self.size / 2)
      local bg = self.piece.couleur == NOIR and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
      self.bb:fill(bg)
      self.shape_color = self.piece.couleur == NOIR and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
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
      self.bb:paintCircle(self.cx, self.cy, self.r, self.shape_color)
      return self.bb:paintCircle(self.cx, self.cy, self.r, self.shape_color, 1)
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
      local c = self.shape_color
      for y = self.cy - self.r, self.cy + self.r do
        local progress = (y - (self.cy - self.r)) / (2 * self.r)
        local span = floor(self.r * progress)
        self.bb:paintRect(self.cx - span, y, 2 * span, 1, c)
      end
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
      local c = self.shape_color
      self.bb:paintRect(self.cx - self.r, self.cy - self.r, 2 * self.r, 2 * self.r, c)
      self.bb:paintRect(self.cx - self.r, self.cy - self.r, 2 * self.r, 1, c)
      self.bb:paintRect(self.cx - self.r, self.cy + self.r, 2 * self.r + 1, 1, c)
      self.bb:paintRect(self.cx - self.r, self.cy - self.r, 1, 2 * self.r, c)
      return self.bb:paintRect(self.cx + self.r, self.cy - self.r, 1, 2 * self.r + 1, c)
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
      local c = self.shape_color
      for y = self.cy - self.r, self.cy do
        local progress = (y - (self.cy - self.r)) / self.r
        local span = floor(self.r * progress)
        self.bb:paintRect(self.cx - span, y, 2 * span, 1, c)
      end
      return self.bb:paintRect(self.cx - self.r, self.cy, self.r * 2, self.r, c)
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
    modal = true,
    parent = nil,
    width = Screen:getWidth(),
    height = Screen:getHeight(),
    chemin_sauvegarde = nil
  })
  _with_0.init = function(self)
    if not (Device:isTouchDevice()) then
      return 
    end
    self.width = Screen:getWidth()
    self.height = Screen:getHeight()
    local padding = Size.padding.fullscreen
    self.u = floor(self.height / ROWS)
    local board_w = self.u * COLS
    self.sidebar_x = board_w
    self.sidebar_w = self.width - board_w
    self.font = Font:getFace("scfont", max(8, floor(self.u * 0.28)))
    self.bb = Blitbuffer.new(self.width, self.height)
    self.image_widget = ImageWidget:new({
      image = self.bb
    })
    self.selection = nil
    self.dests = nil
    self.reserve_selection = nil
    self.sprites = { }
    self.message = ""
    self.machine = false
    self.reflexion = false
    self.adversaire = nil
    self.couleur_humain = BLANC
    self.niveau = 5
    self.nul_apres = 100
    self.coups_joues = 0
    self.reglages = self:_charger_reglages()
    self.niveau = self.reglages.niveau or 5
    self.victoires = self.reglages.victoires or V.defaut()
    self.vsel = V.selection_depuis_config(self.victoires)
    self.settings_button = Button:new({
      text = "⚙",
      text_font_face = "scfont",
      text_font_size = 26,
      bordersize = 0,
      padding = 4,
      callback = function()
        return self:show_menu()
      end
    })
    self.close_button = Button:new({
      text = "✖",
      text_font_face = "scfont",
      text_font_size = 26,
      bordersize = 0,
      padding = 4,
      callback = function()
        UIManager:close(self)
        return UIManager:setDirty(nil, "full")
      end
    })
    self.reserve_button = Button:new({
      text = "R",
      text_font_face = "scfont",
      text_font_size = 26,
      bordersize = 0,
      padding = 4,
      callback = function()
        return self:mode_reintroduction()
      end
    })
    self.nouvelle_partie_button = BG.Ouverture.bouton_nouvelle_partie({
      texte = "Nouvelle partie…",
      rappel = function()
        return self:nouvelle_partie()
      end
    })
    self.nouvelle_partie_button.overlap_offset = {
      self.sidebar_x + 8,
      self.height - 64
    }
    local _off = self.nouvelle_partie_button.overlap_offset
    local _ok_taille, _taille = pcall(function()
      return self.nouvelle_partie_button:getSize()
    end)
    if _ok_taille and _taille and _taille.w and _taille.h then
      dbg("rithmomachie : bouton_nouvelle_partie", tostring(_off[1]) .. "," .. tostring(_off[2]) .. "," .. tostring(_taille.w) .. "," .. tostring(_taille.h))
    end
    self.event_text_widget = TextWidget:new({
      text = self.message,
      face = Font:getFace("scfont", 14),
      width = max(40, self.sidebar_w - 8),
      alignment = "center"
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
              w = max(60, self.sidebar_w),
              h = self.height
            }),
            VerticalGroup:new({
              align = "center",
              HorizontalGroup:new({
                self.settings_button,
                self.reserve_button,
                self.close_button
              }),
              FrameContainer:new({
                background = Blitbuffer.COLOR_WHITE,
                bordersize = 0,
                padding = 4,
                self.event_text_widget
              })
            })
          })
        }),
        self.nouvelle_partie_button
      })
    })
    self.ges_events.Tap = {
      GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = 0,
          y = 0,
          w = board_w,
          h = self.height
        })
      })
    }
    self.jeu = Moteur.nouveau({
      victoires = self.victoires,
      nul_apres = self.nul_apres
    })
    return self:_ouvrir_partie()
  end
  _with_0._charger_reglages = function(self)
    local ok, r = pcall(BG.Reglages.charger, "rithmomachia")
    if not (ok and type(r) == "table") then
      r = { }
    end
    if type(r.victoires) == "table" then
      local valide, cfg = V.valider(V.selection_depuis_config(r.victoires))
      if valide then
        r.victoires = cfg
      else
        r.victoires = nil
      end
    else
      r.victoires = nil
    end
    if r.niveau == nil then
      r.niveau = 5
    end
    if r.joueur == nil then
      r.joueur = 1
    end
    return r
  end
  _with_0._memoriser_reglages = function(self)
    self.reglages = {
      niveau = self.niveau,
      joueur = self.couleur_humain,
      victoires = self.victoires
    }
    pcall(BG.Reglages.sauver, "rithmomachia", self.reglages)
    return true
  end
  _with_0._ouvrir_partie = function(self)
    local sauvegarde = self:lire_sauvegarde()
    local finie = false
    if sauvegarde then
      finie = sauvegarde.finie
    end
    local choix = BG.Ouverture.choisir({
      existe = sauvegarde ~= nil,
      finie = finie,
      config = sauvegarde and sauvegarde.cfg,
      defauts = self.reglages
    })
    dbg("rithmomachie : ouverture", choix.mode)
    if sauvegarde and choix.mode == "reprendre" then
      return self:appliquer_reprise(sauvegarde)
    else
      return self:nouvelle_directe(choix.config)
    end
  end
  _with_0.appliquer_reprise = function(self, s)
    self.jeu = s.jeu
    self.victoires = self.jeu.victoires or V.defaut()
    self.vsel = V.selection_depuis_config(self.victoires)
    self.nul_apres = self.jeu.nul_apres
    local cfg = s.cfg or { }
    self.machine = cfg.machine and true or false
    self.couleur_humain = cfg.joueur or BLANC
    self.niveau = cfg.niveau or self.reglages.niveau or 5
    self.coups_joues = s.coups or 0
    self.selection, self.dests, self.reserve_selection = nil, nil, nil
    self.message = ""
    self:_preparer_adversaire()
    self:dessiner()
    self:jouer_machine()
    return true
  end
  _with_0.nouvelle_directe = function(self, config)
    config = config or { }
    self.machine = config.machine and true or false
    self.couleur_humain = config.joueur or BLANC
    self.niveau = config.niveau or self.reglages.niveau or 5
    self.victoires = self.reglages.victoires or V.defaut()
    self.vsel = V.selection_depuis_config(self.victoires)
    self.coups_joues = 0
    self.selection, self.dests, self.reserve_selection = nil, nil, nil
    self.message = ""
    self:fermer_adversaire()
    self.jeu = Moteur.nouveau({
      victoires = self.victoires,
      nul_apres = self.nul_apres
    })
    self:_preparer_adversaire()
    self:dessiner()
    return true
  end
  _with_0.lire_sauvegarde = function(self)
    local chemin = self.chemin_sauvegarde or SAV
    if not (chemin) then
      return nil
    end
    local f = open(chemin, "r")
    if not (f) then
      return nil
    end
    local txt = f:read("*a")
    f:close()
    if not (txt and txt:find("rithmo")) then
      return nil
    end
    local cfg, coups, finie = nil, nil, nil
    for ligne in txt:gmatch("[^\n]+") do
      if ligne:match("^cfg=") then
        local vals
        do
          local _accum_0 = { }
          local _len_0 = 1
          for m in ligne:sub(5):gmatch("[^,]+") do
            _accum_0[_len_0] = tonumber(m)
            _len_0 = _len_0 + 1
          end
          vals = _accum_0
        end
        cfg = {
          machine = vals[1] == 1,
          joueur = vals[2] or BLANC,
          niveau = vals[3] or 5,
          nul = vals[4] or 100
        }
      elseif ligne:match("^coups=") then
        coups = tonumber(ligne:sub(7))
      elseif ligne:match("^finie=") then
        finie = ligne:sub(7) == "1"
      end
    end
    local ok, jeu = pcall(Moteur.importer, txt)
    if not (ok and jeu) then
      return nil
    end
    if jeu:vainqueur() ~= nil then
      finie = true
    end
    if coups == nil then
      coups = estimer_coups(jeu)
    end
    return {
      cfg = cfg,
      jeu = jeu,
      coups = coups,
      finie = finie and true or false
    }
  end
  _with_0.charger = function(self)
    local s = self:lire_sauvegarde()
    if not (s) then
      return false
    end
    self:appliquer_reprise(s)
    return true
  end
  _with_0.sauver = function(self)
    local chemin = self.chemin_sauvegarde or SAV
    if not (chemin) then
      return 
    end
    local f = open(chemin, "w")
    if not (f) then
      return 
    end
    f:write(self.jeu:exporter())
    f:write("\ncfg=" .. tostring(self.machine and 1 or 0) .. "," .. tostring(self.couleur_humain) .. "," .. tostring(self.niveau) .. "," .. tostring(self.nul_apres))
    f:write("\ncoups=" .. tostring(self.coups_joues or 0))
    f:write("\nfinie=" .. tostring(self.jeu:vainqueur() ~= nil and 1 or 0))
    return f:close()
  end
  _with_0.effacer_sauvegarde = function(self)
    local chemin = self.chemin_sauvegarde or SAV
    if not (chemin) then
      return 
    end
    return os.remove(chemin)
  end
  _with_0.demander_victoires = function(self)
    self.selection, self.dests, self.reserve_selection = nil, nil, nil
    dbg("rithmomachie : victoires")
    return self:afficher_victoires()
  end
  _with_0.afficher_victoires = function(self)
    if self.dialogue_victoires then
      UIManager:close(self.dialogue_victoires)
    end
    local lignes = { }
    local _list_0 = V.ORDRE
    for _index_0 = 1, #_list_0 do
      local cle = _list_0[_index_0]
      local coche = self.vsel[cle] ~= nil
      insert(lignes, {
        {
          text = (coche and "☑ " or "☐ ") .. V.LIBELLES[cle],
          callback = function()
            if coche then
              self.vsel[cle] = nil
            else
              self.vsel[cle] = V.fusion(cle)
            end
            return self:afficher_victoires()
          end
        }
      })
      if coche then
        local conf = self.vsel[cle]
        local _list_1 = {
          "seuil",
          "chiffres",
          "pieces"
        }
        for _index_1 = 1, #_list_1 do
          local p = _list_1[_index_1]
          if V.DEFAUTS[cle][p] ~= nil then
            local meta = V.PARAMS[p]
            insert(lignes, {
              {
                text = "    " .. tostring(meta.libelle) .. " : " .. tostring(conf[p]) .. "  (régler)",
                callback = function()
                  return self:regler_param(cle, p)
                end
              }
            })
          end
        end
      end
    end
    insert(lignes, {
      {
        text = "✔ Valider",
        callback = function()
          return self:valider_victoires()
        end
      }
    })
    insert(lignes, {
      {
        text = "Annuler / défaut (bonis 100)",
        callback = function()
          self.vsel = V.selection_depuis_config(V.defaut())
          return self:afficher_victoires()
        end
      }
    })
    self.dialogue_victoires = ButtonDialog:new({
      title = "Conditions de victoire",
      modal = true,
      buttons = lignes
    })
    return UIManager:show(self.dialogue_victoires)
  end
  _with_0.regler_param = function(self, cle, p)
    local meta = V.PARAMS[p]
    local InputDialog = require("ui/widget/inputdialog")
    local dlg = nil
    dlg = InputDialog:new({
      title = tostring(V.LIBELLES[cle]) .. " — " .. tostring(meta.libelle),
      input = tostring(self.vsel[cle][p]),
      input_type = "number",
      description = "Entier ≥ " .. tostring(meta.min),
      modal = true,
      buttons = {
        {
          {
            text = "Annuler",
            callback = function()
              return UIManager:close(dlg)
            end
          },
          {
            text = "OK",
            callback = function()
              local txt = dlg.getInputText and dlg:getInputText() or dlg.input
              local n = tonumber(txt)
              if n and n == floor(n) and n >= meta.min then
                self.vsel[cle][p] = n
              end
              UIManager:close(dlg)
              return self:afficher_victoires()
            end
          }
        }
      }
    })
    return UIManager:show(dlg)
  end
  _with_0.valider_victoires = function(self)
    local ok, res = V.valider(self.vsel)
    if not (ok) then
      self.message = res
      self:dessiner_etat()
      return 
    end
    UIManager:close(self.dialogue_victoires)
    self.victoires_attente = res
    return self:ouvrir_dialogue()
  end
  _with_0.ouvrir_dialogue = function(self)
    local ok, dlg = pcall(require, "dialogue_partie")
    if ok and type(dlg) == "table" and dlg.ouvrir then
      dbg("rithmomachie : dialogue")
      return dlg.ouvrir({
        titre = "Rithmomachie",
        niveau = self.reglages.niveau or self.niveau or 5,
        machine_possible = true,
        rappel = function(cfg)
          return self:appliquer_config(cfg)
        end
      })
    else
      self:appliquer_config({
        machine = false,
        joueur = BLANC,
        niveau = self.niveau
      })
      self.message = "Dialogue indisponible : partie à deux joueurs."
      return self:dessiner_etat()
    end
  end
  _with_0.appliquer_config = function(self, cfg)
    cfg = cfg or { }
    self.machine = cfg.machine and true or false
    self.couleur_humain = cfg.joueur or BLANC
    self.niveau = cfg.niveau or self.niveau or 5
    self.victoires = self.victoires_attente or self.victoires
    self.victoires_attente = nil
    self.vsel = V.selection_depuis_config(self.victoires)
    self:_memoriser_reglages()
    self.coups_joues = 0
    self.selection, self.dests, self.reserve_selection = nil, nil, nil
    self.message = ""
    self:fermer_adversaire()
    self.jeu = Moteur.nouveau({
      victoires = self.victoires,
      nul_apres = self.nul_apres
    })
    self:_preparer_adversaire()
    self:sauver()
    self:dessiner()
    return self:jouer_machine()
  end
  _with_0._preparer_adversaire = function(self)
    self:fermer_adversaire()
    if self.machine then
      local ok, Adv = pcall(require, "adversaire")
      if ok and Adv and Adv.nouveau then
        self.adversaire = Adv.nouveau({
          niveau = self.niveau,
          uim = UIManager
        })
      else
        self.machine = false
        self.message = "Contrôleur machine indisponible."
      end
    end
  end
  _with_0.fermer_adversaire = function(self)
    if self.adversaire then
      self.adversaire:annuler()
      self.adversaire:fermer()
      self.adversaire = nil
    end
    self.reflexion = false
  end
  _with_0.jouer_machine = function(self)
    if not (self.machine and self.adversaire) then
      return 
    end
    if self.reflexion or self.jeu:vainqueur() ~= nil then
      return 
    end
    if not (self.jeu.trait == (self.couleur_humain == BLANC and NOIR or BLANC)) then
      return 
    end
    self.reflexion = true
    self:dessiner_etat()
    return self.adversaire:reflechir(self.jeu, function(coup)
      return self:reponse_machine(coup)
    end)
  end
  _with_0.reponse_machine = function(self, coup)
    self.reflexion = false
    if not (self.machine and self.adversaire) then
      return 
    end
    if coup then
      self.jeu:jouer(coup)
      self.coups_joues = (self.coups_joues or 0) + 1
    end
    self.selection, self.dests, self.reserve_selection = nil, nil, nil
    self:dessiner()
    return self:sauver()
  end
  _with_0.sprite_de = function(self, piece)
    local s = self.sprites[piece]
    if not (s) then
      local cls = UI_CLASSES[piece.forme]
      if cls then
        s = cls(piece, self.u, self.font)
        self.sprites[piece] = s
      end
    end
    return s
  end
  _with_0.dessiner = function(self)
    self.bb:fill(Blitbuffer.COLOR_WHITE)
    local u = self.u
    local black = Blitbuffer.COLOR_BLACK
    for x = 1, COLS do
      self.bb:paintRect(x * u, 0, 1, ROWS * u, black)
    end
    for y = 1, ROWS do
      self.bb:paintRect(0, y * u, COLS * u, 1, black)
      self.bb:paintRect(COLS * u, y * u, 1, u, black)
    end
    for x = 1, COLS do
      self.bb:paintRect(x * u, ROWS * u, 1, 1, black)
    end
    for y = 1, ROWS do
      for x = 1, COLS do
        if (x + y) % 2 == 0 then
          self.bb:paintRect((x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_E)
        end
      end
    end
    if self.selection then
      local sx, sy
      do
        local _obj_0 = self.selection
        sx, sy = _obj_0[1], _obj_0[2]
      end
      self.bb:paintRect((sx - 1) * u, (sy - 1) * u, u, 3, Blitbuffer.COLOR_GRAY_A)
      self.bb:paintRect((sx - 1) * u, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A)
      self.bb:paintRect((sx - 1) * u + u - 3, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A)
      self.bb:paintRect((sx - 1) * u, (sy - 1) * u + u - 3, u, 3, Blitbuffer.COLOR_GRAY_A)
    end
    local _list_0 = (self.dests or { })
    for _index_0 = 1, #_list_0 do
      local d = _list_0[_index_0]
      local cx = floor((d.x - 1) * u + u / 2)
      local cy = floor((d.y - 1) * u + u / 2)
      if d.capture then
        self.bb:paintRect(floor((d.x - 1) * u + 1), floor((d.y - 1) * u + 1), u - 2, u - 2, Blitbuffer.COLOR_GRAY_A)
        self.bb:paintCircle(cx, cy, floor(u / 4), Blitbuffer.COLOR_BLACK, 2)
      else
        self.bb:paintCircle(cx, cy, floor(u / 6), Blitbuffer.COLOR_GRAY_8)
      end
    end
    for y = 1, ROWS do
      for x = 1, COLS do
        local p = self.jeu:piece(x, y)
        if p then
          local sprite = self:sprite_de(p)
          sprite:draw(self.bb, floor((x - 1) * u + u / 2), floor((y - 1) * u + u / 2))
        end
      end
    end
    self:dessiner_sidebar()
    self:dessiner_etat()
    UIManager:setDirty(self, function()
      return "ui", self[1].dimen
    end)
    return true
  end
  _with_0.dessiner_sidebar = function(self)
    local u = self.u
    local x0 = self.sidebar_x + 4
    self.bb:paintRect(self.sidebar_x, 0, self.sidebar_w, self.height, Blitbuffer.COLOR_WHITE)
    self.bb:paintRect(self.sidebar_x, 0, 1, self.height, Blitbuffer.COLOR_BLACK)
    local y = 4
    self.bb:paintRect(x0, y, max(1, self.sidebar_w - 8), 1, Blitbuffer.COLOR_BLACK)
    y = y + 4
    local _list_0 = {
      NOIR,
      BLANC
    }
    for _index_0 = 1, #_list_0 do
      local j = _list_0[_index_0]
      local label = j == NOIR and "Noirs" or "Blancs"
      RenderText:renderUtf8Text(self.bb, x0, y + floor(u * 0.6), self.font, tostring(label), true)
      y = y + floor(u * 0.9)
      local _list_1 = (self.jeu.reserve[j] or { })
      for _index_1 = 1, #_list_1 do
        local p = _list_1[_index_1]
        RenderText:renderUtf8Text(self.bb, x0, y + floor(u * 0.6), self.font, V.etiquette_piece(p), true)
        y = y + floor(u * 0.75)
      end
      y = y + 4
    end
  end
  _with_0.dessiner_etat = function(self)
    local txt = V.texte_etat(self.jeu, {
      victoires = self.victoires,
      machine = self.machine,
      couleur_humain = self.couleur_humain,
      message = self.message
    })
    self.event_text_widget:setText(txt)
    UIManager:setDirty(self, function()
      return "ui", self[1].dimen
    end)
    return true
  end
  _with_0.mode_reintroduction = function(self)
    if self.jeu:vainqueur() ~= nil then
      return 
    end
    if self.machine and self.jeu.trait ~= self.couleur_humain then
      self.message = "C'est à la machine de jouer."
      self:dessiner_etat()
      return 
    end
    self.selection, self.dests = nil, nil
    self.reserve_selection = nil
    local reserve = V.reserve_du_trait(self.jeu)
    if #reserve == 0 then
      self.message = "Votre réserve est vide."
      self:dessiner()
      return 
    end
    if self.dialogue_reserve then
      UIManager:close(self.dialogue_reserve)
    end
    local lignes = { }
    for _index_0 = 1, #reserve do
      local entry = reserve[_index_0]
      insert(lignes, {
        {
          text = "Réintroduire " .. tostring(V.etiquette_piece(entry)),
          callback = function()
            UIManager:close(self.dialogue_reserve)
            self.reserve_selection = entry
            self.selection, self.dests = nil, nil
            self.message = "Placez " .. tostring(V.etiquette_piece(entry)) .. " sur une case libre de votre moitié."
            return self:dessiner()
          end
        }
      })
    end
    insert(lignes, {
      {
        text = "Annuler",
        callback = function()
          return UIManager:close(self.dialogue_reserve)
        end
      }
    })
    self.dialogue_reserve = ButtonDialog:new({
      title = "Réintroduire une pièce capturée",
      modal = true,
      buttons = lignes
    })
    return UIManager:show(self.dialogue_reserve)
  end
  _with_0.onTap = function(self, __, g)
    if self.jeu:vainqueur() ~= nil then
      return 
    end
    if self.reflexion or (self.machine and self.jeu.trait ~= self.couleur_humain) then
      self.message = "C'est à la machine de jouer."
      self:dessiner_etat()
      return 
    end
    local case = V.case_depuis_tap(g.pos.x, g.pos.y, self.u)
    if not (case) then
      return 
    end
    local x, y = case[1], case[2]
    if self.reserve_selection then
      self:tenter_retour(x, y)
      return 
    end
    if self.selection then
      if self.selection[1] == x and self.selection[2] == y then
        self.selection, self.dests = nil, nil
        self.message = ""
        self:dessiner()
        return 
      end
      local res = V.conseil_destination(self.dests or { }, x, y)
      if res == nil then
        self:selectionner(x, y)
        return 
      end
      if res.choix and #res.choix > 0 then
        self:choisir_coup(res.choix)
        return 
      end
      self:jouer_coup(res)
      return 
    end
    return self:selectionner(x, y)
  end
  _with_0.selectionner = function(self, x, y)
    if V.piece_du_trait(self.jeu, x, y) then
      self.selection = {
        x,
        y
      }
      self.dests = V.destinations(self.jeu, x, y)
      self.message = ""
    else
      self.selection, self.dests = nil, nil
      self.message = "Sélectionnez une pièce du joueur au trait."
    end
    return self:dessiner()
  end
  _with_0.tenter_retour = function(self, x, y)
    local map = V.retours_par_piece(self.jeu)
    local _list_0 = (map[self.reserve_selection] or { })
    for _index_0 = 1, #_list_0 do
      local d = _list_0[_index_0]
      if d.x == x and d.y == y then
        self:jouer_coup(d.coup)
        return 
      end
    end
    self.message = "Réintroduction impossible : case occupée ou hors de votre moitié."
    return self:dessiner()
  end
  _with_0.choisir_coup = function(self, coups)
    if self.dialogue_choix then
      UIManager:close(self.dialogue_choix)
    end
    local lignes = { }
    local i = 0
    for _index_0 = 1, #coups do
      local c = coups[_index_0]
      i = i + 1
      local desc = self:decrire_coup(c)
      insert(lignes, {
        {
          text = desc,
          callback = function()
            UIManager:close(self.dialogue_choix)
            return self:jouer_coup(c)
          end
        }
      })
    end
    insert(lignes, {
      {
        text = "Annuler",
        callback = function()
          return UIManager:close(self.dialogue_choix)
        end
      }
    })
    self.dialogue_choix = ButtonDialog:new({
      title = "Plusieurs coups possibles ici",
      modal = true,
      buttons = lignes
    })
    return UIManager:show(self.dialogue_choix)
  end
  _with_0.decrire_coup = function(self, c)
    if c.type == "retour" then
      return "Réintroduire " .. tostring(V.etiquette_piece(c.choix.entry)) .. " en " .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2])
    else
      local base = "Déplacer en " .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2])
      if #c.victimes > 0 then
        local vs = { }
        local _list_0 = c.victimes
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          local pos = "en " .. tostring(v.pos[1]) .. "," .. tostring(v.pos[2])
          if v.etage then
            pos = pos .. " (étage)"
          end
          insert(vs, pos)
        end
        return base .. " — capture " .. table.concat(vs, ", ")
      else
        return base
      end
    end
  end
  _with_0.jouer_coup = function(self, coup)
    self.jeu:jouer(coup)
    self.coups_joues = (self.coups_joues or 0) + 1
    self.selection, self.dests, self.reserve_selection, self.dialogue_choix = nil, nil, nil, nil
    self.message = ""
    self:dessiner()
    self:sauver()
    return self:jouer_machine()
  end
  _with_0.nouvelle_partie = function(self)
    local en_cours = BG.Ouverture.doit_confirmer({
      coups_joues = self.coups_joues or 0,
      finie = self.jeu ~= nil and self.jeu:vainqueur() ~= nil
    })
    if en_cours then
      local ok, ConfirmBox = pcall(require, "ui/widget/confirmbox")
      if ok and ConfirmBox then
        self.dialogue_abandon = ConfirmBox:new({
          text = "Abandonner la partie en cours ?",
          modal = true,
          ok_text = "Oui",
          cancel_text = "Non",
          ok_callback = function()
            return self:lancer_nouvelle_partie()
          end
        })
        UIManager:show(self.dialogue_abandon)
        return 
      end
    end
    return self:lancer_nouvelle_partie()
  end
  _with_0.lancer_nouvelle_partie = function(self)
    if self.dialogue_abandon then
      UIManager:close(self.dialogue_abandon)
      self.dialogue_abandon = nil
    end
    self.selection, self.dests, self.reserve_selection = nil, nil, nil
    self.vsel = V.selection_depuis_config(self.reglages.victoires or self.victoires or V.defaut())
    return self:demander_victoires()
  end
  _with_0.onTapClose = function(self)
    self:sauver()
    return UIManager:close(self)
  end
  _with_0.onCloseWidget = function(self)
    if not (self.sprites) then
      return 
    end
    self:fermer_adversaire()
    if self.dialogue_victoires then
      UIManager:close(self.dialogue_victoires)
    end
    if self.dialogue_choix then
      UIManager:close(self.dialogue_choix)
    end
    if self.dialogue_reserve then
      UIManager:close(self.dialogue_reserve)
    end
    if self.dialogue_abandon then
      UIManager:close(self.dialogue_abandon)
    end
    if self.menu_dialog then
      UIManager:close(self.menu_dialog)
    end
    for _, sprite in pairs(self.sprites) do
      sprite:free()
    end
    self.sprites = { }
    self.ges_events = { }
    return UIManager:setDirty(nil, "full")
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self[1].dimen
    end)
    return true
  end
  _with_0.show_menu = function(self)
    if self.menu_dialog then
      UIManager:close(self.menu_dialog)
    end
    local lignes = {
      {
        {
          text = "Nouvelle partie…",
          callback = function()
            UIManager:close(self.menu_dialog)
            return self:nouvelle_partie()
          end
        }
      },
      {
        {
          text = "Rapprocher la dernière sauvegarde",
          callback = function()
            UIManager:close(self.menu_dialog)
            return self:charger()
          end
        }
      },
      {
        {
          text = "Règles du jeu",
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
      buttons = lignes,
      modal = true
    })
    return UIManager:show(self.menu_dialog)
  end
  _with_0.show_rules = function(self)
    self:sauver()
    local info = debug.getinfo(1, "S")
    local plugin_dir = info.source:match("@(.*/)")
    local rules_path = (plugin_dir or "") .. "Rithmomachia.md"
    local ReaderUI = require("apps/reader/readerui")
    return ReaderUI:showReader(rules_path)
  end
  Plateau = _with_0
end
return {
  Plateau = Plateau
}

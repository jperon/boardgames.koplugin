local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Screen = Device.screen
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InfoMessage = require("ui/widget/infomessage")
local DataStorage = require("datastorage")
local floor
floor = math.floor
local CheckersEngine = require("bg_checkers")
local AiCheckers = require("ai_checkers")
local BasePlateau = require("bg_plateau").BasePlateau
local trace
trace = function(nom, ...)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.warn then
    logger.warn("TRACE boardgames :", nom, ...)
  end
  return true
end
local def_dames
def_dames = function(taille)
  local nom
  if taille == 8 then
    nom = "checkers"
  else
    nom = "dames"
  end
  local titre
  if taille == 8 then
    titre = "Checkers (8×8)"
  else
    titre = "Dames (10×10)"
  end
  local international = taille == 10
  local jeu = CheckersEngine({
    board_size = taille,
    king_flying = international,
    pawn_captures_backward = international
  })
  local affiche_coups = false
  local sprites = nil
  local sprite_u = nil
  local sprite_nuit = nil
  local construire_sprites
  construire_sprites = function(u, nuit)
    local r = floor(u * 0.4)
    local hr = floor(u / 6)
    local blanc = Blitbuffer.Color8A(0xFF, 0xFF)
    local noir = Blitbuffer.Color8A(0x00, 0xFF)
    local nouveau
    nouveau = function()
      return Blitbuffer.new(2 * r + 3, 2 * r + 3, Blitbuffer.TYPE_BB8A)
    end
    local p_homme_blanc = nouveau()
    p_homme_blanc:paintCircle(r + 1, r + 1, r, blanc)
    p_homme_blanc:paintCircle(r + 1, r + 1, r, noir, 2)
    local p_dame_blanche = nouveau()
    p_dame_blanche:paintCircle(r + 1, r + 1, r, blanc)
    p_dame_blanche:paintCircle(r + 1, r + 1, r, noir, 2)
    p_dame_blanche:paintCircle(r + 1, r + 1, floor(r / 2), noir, 1)
    local p_homme_noir = nouveau()
    p_homme_noir:paintCircle(r + 1, r + 1, r, noir)
    local p_dame_noire = nouveau()
    p_dame_noire:paintCircle(r + 1, r + 1, r, noir)
    p_dame_noire:paintCircle(r + 1, r + 1, floor(r / 2), blanc, 2)
    local point_coup = Blitbuffer.new(2 * hr + 3, 2 * hr + 3, Blitbuffer.TYPE_BB8A)
    point_coup:paintCircle(hr + 1, hr + 1, hr, noir)
    return {
      p_homme_blanc = p_homme_blanc,
      p_dame_blanche = p_dame_blanche,
      p_homme_noir = p_homme_noir,
      p_dame_noire = p_dame_noire,
      point_coup = point_coup,
      r = r,
      hr = hr
    }
  end
  local capturer_ecran
  capturer_ecran = function()
    local dossier = tostring(DataStorage:getDataDir()) .. "/screenshots"
    os.execute("mkdir -p " .. tostring(dossier))
    local nom_fichier = tostring(dossier) .. "/" .. tostring(nom) .. "_" .. tostring(os.date("%Y%m%d_%H%M%S")) .. ".png"
    local ok = Screen.bb and (function()
      local _base_0 = Screen.bb
      local _fn_0 = _base_0.writePNG
      return function(...)
        return _fn_0(_base_0, ...)
      end
    end)() and Screen.bb:writePNG(nom_fichier)
    local texte
    if ok then
      texte = "Capture enregistrée :\n" .. tostring(nom_fichier)
    else
      texte = "Erreur capture"
    end
    UIManager:show(InfoMessage:new({
      text = texte,
      timeout = 3,
      modal = true
    }))
    return true
  end
  local exporter
  exporter = function()
    local lignes = jeu:serialize()
    lignes[#lignes + 1] = affiche_coups and "1" or "0"
    local ap = jeu.active_piece
    if ap then
      lignes[#lignes + 1] = tostring(ap[1]) .. "," .. tostring(ap[2])
    else
      lignes[#lignes + 1] = ""
    end
    return table.concat(lignes, "\n")
  end
  local importer
  importer = function(s)
    if not (s and s ~= "") then
      return false
    end
    local lignes
    do
      local _accum_0 = { }
      local _len_0 = 1
      for l in (s .. "\n"):gmatch("([^\n]*)\n") do
        _accum_0[_len_0] = l
        _len_0 = _len_0 + 1
      end
      lignes = _accum_0
    end
    if #lignes == 0 then
      return false
    end
    local taille_sauv = tonumber(lignes[1])
    if taille_sauv and taille_sauv ~= taille then
      return false
    end
    jeu:deserialize(lignes)
    affiche_coups = lignes[taille + 5] == "1"
    local chaine_active = lignes[taille + 6]
    jeu.active_piece = nil
    if chaine_active and chaine_active ~= "" then
      local xs, ys = chaine_active:match("^([%d]+),([%d]+)$")
      if xs then
        jeu.active_piece = jeu:get_piece(tonumber(xs), tonumber(ys))
      end
    end
    jeu:calculate_valid_moves()
    if jeu.active_piece then
      jeu.selected = jeu.active_piece
    end
    return true
  end
  local sauver_sauvegarde
  sauver_sauvegarde = function()
    local chemin = tostring(DataStorage:getDataDir()) .. "/" .. tostring(nom) .. ".sav"
    do
      local f = io.open(chemin, "w")
      if f then
        f:write(exporter())
        f:close()
      end
    end
    return true
  end
  local migrer_ancienne
  migrer_ancienne = function()
    local vieux = tostring(DataStorage:getDataDir()) .. "/checkers_game.sav"
    local f = io.open(vieux, "r")
    if f then
      local contenu = f:read("*a")
      f:close()
      local premiere = contenu:match("^([%d]+)")
      if tonumber(premiere) == taille then
        if importer(contenu) then
          sauver_sauvegarde()
          trace(nom, ": migration depuis checkers_game.sav")
          return true
        end
      end
    end
  end
  local charger_sauvegarde
  charger_sauvegarde = function()
    local chemin = tostring(DataStorage:getDataDir()) .. "/" .. tostring(nom) .. ".sav"
    do
      local f = io.open(chemin, "r")
      if f then
        local contenu = f:read("*a")
        f:close()
        importer(contenu)
      else
        migrer_ancienne()
      end
    end
    return true
  end
  local def = {
    nom = nom,
    titre = titre,
    colonnes = taille,
    lignes = taille,
    nouvelle_partie_humaine = function()
      return jeu:reset()
    end,
    charger_sauvegarde = charger_sauvegarde,
    sauver_sauvegarde = sauver_sauvegarde,
    exporter = exporter,
    importer = importer,
    est_finie = function()
      return jeu.winner ~= nil
    end,
    coups_joues = function()
      local frais = CheckersEngine({
        board_size = taille,
        king_flying = international,
        pawn_captures_backward = international
      })
      local cur, ref = jeu:serialize(), frais:serialize()
      for i = 2, taille + 1 do
        if cur[i] ~= ref[i] then
          return 1
        end
      end
      if cur[taille + 2] ~= ref[taille + 2] then
        return 1
      end
      return 0
    end,
    dessiner = function(bb, u, ctx)
      local fond = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
      local case_sombre = ctx.nuit and Blitbuffer.COLOR_GRAY_5 or Blitbuffer.COLOR_GRAY_9
      bb:fill(fond)
      if sprite_u ~= u or sprite_nuit ~= ctx.nuit then
        sprites = construire_sprites(u, ctx.nuit)
        sprite_u = u
        sprite_nuit = ctx.nuit
      end
      local s = sprites
      for y = 1, taille do
        for x = 1, taille do
          if (x + y) % 2 == 1 then
            bb:paintRect((x - 1) * u, (y - 1) * u, u, u, case_sombre)
          end
        end
      end
      if jeu.selected then
        local sx, sy
        do
          local _obj_0 = jeu.selected
          sx, sy = _obj_0[1], _obj_0[2]
        end
        bb:paintRect((sx - 1) * u, (sy - 1) * u, u, u, Blitbuffer.COLOR_GRAY_5)
      end
      if affiche_coups then
        local _list_0 = jeu:get_possible_moves_for_selected()
        for _index_0 = 1, #_list_0 do
          local m = _list_0[_index_0]
          local dx, dy
          do
            local _obj_0 = m.dest
            dx, dy = _obj_0[1], _obj_0[2]
          end
          local cx = floor((dx - 1) * u + u / 2)
          local cy = floor((dy - 1) * u + u / 2)
          bb:alphablitFrom(s.point_coup, cx - (s.hr + 1), cy - (s.hr + 1))
        end
      end
      for y = 1, taille do
        for x = 1, taille do
          local piece = jeu:get_piece(x, y)
          if piece then
            local cx = floor((x - 1) * u + u / 2)
            local cy = floor((y - 1) * u + u / 2)
            local sprite
            if piece:is_white() then
              if piece:is_king() then
                sprite = s.p_dame_blanche
              else
                sprite = s.p_homme_blanc
              end
            else
              if piece:is_king() then
                sprite = s.p_dame_noire
              else
                sprite = s.p_homme_noir
              end
            end
            bb:alphablitFrom(sprite, cx - (s.r + 1), cy - (s.r + 1))
          end
        end
      end
      return true
    end,
    tap = function(x, y)
      if jeu:select_piece(x, y) then
        trace(nom, ": sélection", x, y)
        return false
      end
      if jeu:move(x, y) then
        trace(nom, ": coup", x, y)
        return true
      end
      return false
    end,
    texte_statut = function()
      local lignes = { }
      if jeu.winner then
        local gagnant
        if jeu.winner == 1 then
          gagnant = "blancs"
        else
          gagnant = "noirs"
        end
        lignes[#lignes + 1] = "Partie terminée : les " .. tostring(gagnant) .. " gagnent."
      else
        local trait
        if jeu.turn == 1 then
          trait = "blancs"
        else
          trait = "noirs"
        end
        lignes[#lignes + 1] = "Trait : " .. tostring(trait)
      end
      if jeu.active_piece then
        lignes[#lignes + 1] = "Prise multiple en cours…"
      elseif jeu.must_capture then
        lignes[#lignes + 1] = "Prise obligatoire."
      end
      if affiche_coups then
        lignes[#lignes + 1] = "Coups possibles affichés."
      end
      return lignes
    end,
    cote_humain = function(cfg)
      return jeu.winner == nil and jeu.turn == cfg.joueur
    end,
    a_la_machine = function(cfg)
      return cfg.machine and jeu.winner == nil and jeu.turn == (3 - cfg.joueur)
    end,
    position_ia = function()
      return AiCheckers.depuis_jeu(jeu)
    end,
    appliquer_coup_machine = function(coup, position)
      if coup and position then
        local clics = position:vers_clics(coup)
        local dx, dy
        do
          local _obj_0 = clics[1]
          dx, dy = _obj_0[1], _obj_0[2]
        end
        jeu:select_piece(dx, dy)
        for i = 2, #clics do
          local mx, my
          do
            local _obj_0 = clics[i]
            mx, my = _obj_0[1], _obj_0[2]
          end
          jeu:move(mx, my)
        end
        trace(nom, ": coup machine joué")
        return true
      else
        return false
      end
    end,
    machine_possible = true,
    boutons_extra = {
      {
        icone = "appbar.search",
        nom = "Coups",
        rappel = function()
          affiche_coups = not affiche_coups
          return trace(nom, ": affichage des coups", (affiche_coups and "on") or "off")
        end
      },
      {
        icone = "appbar.crop",
        nom = "Capture",
        rappel = function()
          return capturer_ecran()
        end
      }
    }
  }
  return def
end
local PlateauCheckers = BasePlateau.etendre(def_dames(8))
local PlateauDames = BasePlateau.etendre(def_dames(10))
return {
  PlateauCheckers = PlateauCheckers,
  PlateauDames = PlateauDames,
  def_dames = def_dames
}

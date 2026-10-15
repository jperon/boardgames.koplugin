local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Screen = Device.screen
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InfoMessage = require("ui/widget/infomessage")
local DataStorage = require("datastorage")
local concat
concat = table.concat
local floor
floor = math.floor
local CheckersEngine = require("bg_checkers")
local Notation = require("bg_notation")
local AiCheckers = require("ai_checkers")
local Pdn = require("bg_pdn")
local NullesDames
NullesDames = require("bg_nulles_dames").NullesDames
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
  local suivi = nil
  local nouveau_suivi
  nouveau_suivi = function()
    suivi = NullesDames.nouveau_suivi()
    return suivi
  end
  local moteur_neuf
  moteur_neuf = function()
    return CheckersEngine({
      board_size = taille,
      king_flying = international,
      pawn_captures_backward = international
    })
  end
  local noter
  noter = function(m)
    if m.winner then
      return 
    end
    suivi = suivi or NullesDames.nouveau_suivi()
    local codes = m:codes_du_plateau()
    local finale = NullesDames.finale_de_dames(NullesDames.materiel(codes, taille))
    local raz = m.compteur_nulle == 0
    suivi:ajouter(m:cle_position(), raz, finale)
    jeu.nulle = suivi:raison()
  end
  local reconstruire_suivi
  reconstruire_suivi = function(m)
    nouveau_suivi()
    local travail = moteur_neuf()
    travail:reset()
    noter(travail)
    local _list_0 = (m.journal or { })
    for _index_0 = 1, #_list_0 do
      local _continue_0 = false
      repeat
        local coup = _list_0[_index_0]
        local cases
        do
          local _accum_0 = { }
          local _len_0 = 1
          for c in (coup or ""):gmatch("%S+") do
            _accum_0[_len_0] = c
            _len_0 = _len_0 + 1
          end
          cases = _accum_0
        end
        if #cases < 2 then
          _continue_0 = true
          break
        end
        local x, y = Notation.case(cases[1], taille, taille, false)
        if not (x) then
          _continue_0 = true
          break
        end
        if not (travail:select_piece(x, y)) then
          _continue_0 = true
          break
        end
        local ok_jouer = true
        for i = 2, #cases do
          x, y = Notation.case(cases[i], taille, taille, false)
          if not (x and travail:move(x, y)) then
            ok_jouer = false
            break
          end
        end
        if not (ok_jouer) then
          break
        end
        noter(travail)
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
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
    return table.concat(jeu:serialize(), "\n")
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
    if #lignes < taille + 8 then
      return false
    end
    jeu:deserialize(lignes)
    reconstruire_suivi(jeu)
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
  local charger_sauvegarde
  charger_sauvegarde = function()
    local chemin = tostring(DataStorage:getDataDir()) .. "/" .. tostring(nom) .. ".sav"
    do
      local f = io.open(chemin, "r")
      if f then
        local contenu = f:read("*a")
        f:close()
        importer(contenu)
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
      jeu:reset()
      nouveau_suivi()
      noter(jeu)
      return true
    end,
    charger_sauvegarde = charger_sauvegarde,
    sauver_sauvegarde = sauver_sauvegarde,
    exporter = exporter,
    importer = importer,
    orientation = function(cfg)
      return cfg.machine and cfg.joueur == 2
    end,
    coups = function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = jeu.journal
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end,
    rejouer = function(liste)
      jeu:reset()
      nouveau_suivi()
      noter(jeu)
      local _list_0 = liste or { }
      for _index_0 = 1, #_list_0 do
        local coup = _list_0[_index_0]
        local cases
        do
          local _accum_0 = { }
          local _len_0 = 1
          for c in (coup or ""):gmatch("%S+") do
            _accum_0[_len_0] = c
            _len_0 = _len_0 + 1
          end
          cases = _accum_0
        end
        if #cases < 2 then
          return false
        end
        local x, y = Notation.case(cases[1], taille, taille, false)
        if not (x) then
          return false
        end
        if not (jeu:select_piece(x, y)) then
          return false
        end
        for i = 2, #cases do
          x, y = Notation.case(cases[i], taille, taille, false)
          if not (x) then
            return false
          end
          if not (jeu:move(x, y)) then
            return false
          end
        end
        noter(jeu)
      end
      return true
    end,
    noter_dernier = function()
      local n = #jeu.journal
      if n == 0 then
        return nil
      end
      local camp
      if n % 2 == 1 then
        camp = "blancs"
      else
        camp = "noirs"
      end
      return "Dernier coup : " .. tostring(camp) .. " " .. tostring(jeu.journal[n]:gsub(' ', '-'))
    end,
    est_finie = function()
      return jeu.winner ~= nil or jeu.nulle ~= nil
    end,
    resultat_partie = function()
      if not (jeu.winner or jeu.nulle) then
        return nil
      end
      if jeu.nulle then
        return "1/2-1/2"
      end
      if jeu.winner == 1 then
        return "1-0"
      else
        return "0-1"
      end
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
      local vers_ecran
      vers_ecran = function(x, y)
        if ctx.orientation then
          return Notation.pivoter(x, y, taille, taille)
        else
          return x, y
        end
      end
      for y = 1, taille do
        for x = 1, taille do
          if (x + y) % 2 == 1 then
            local ex, ey = vers_ecran(x, y)
            bb:paintRect((ex - 1) * u, (ey - 1) * u, u, u, case_sombre)
          end
        end
      end
      if jeu.selected then
        local sx, sy
        do
          local _obj_0 = jeu.selected
          sx, sy = _obj_0[1], _obj_0[2]
        end
        local ex, ey = vers_ecran(sx, sy)
        bb:paintRect((ex - 1) * u, (ey - 1) * u, u, u, Blitbuffer.COLOR_GRAY_5)
      end
      if ctx.aide then
        local _list_0 = jeu:get_possible_moves_for_selected()
        for _index_0 = 1, #_list_0 do
          local m = _list_0[_index_0]
          local dx, dy
          do
            local _obj_0 = m.dest
            dx, dy = _obj_0[1], _obj_0[2]
          end
          local ex, ey = vers_ecran(dx, dy)
          local cx = floor((ex - 1) * u + u / 2)
          local cy = floor((ey - 1) * u + u / 2)
          bb:alphablitFrom(s.point_coup, cx - (s.hr + 1), cy - (s.hr + 1))
        end
      end
      for y = 1, taille do
        for x = 1, taille do
          local piece = jeu:get_piece(x, y)
          if piece then
            local ex, ey = vers_ecran(x, y)
            local cx = floor((ex - 1) * u + u / 2)
            local cy = floor((ey - 1) * u + u / 2)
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
        noter(jeu)
        trace(nom, ": coup", x, y)
        return true
      end
      return false
    end,
    texte_statut = function()
      local lignes = { }
      if jeu.nulle then
        lignes[#lignes + 1] = "Partie nulle (" .. tostring(jeu.nulle) .. ")."
      elseif jeu.winner then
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
        noter(jeu)
        trace(nom, ": coup machine joué")
        return true
      else
        return false
      end
    end,
    machine_possible = true,
    joueur_au_trait = function()
      return jeu.turn
    end,
    formats_echange = function()
      return {
        {
          id = "pdn",
          extension = "pdn",
          libelle = "PDN (dames)"
        }
      }
    end,
    convertir_export = function(format, partie)
      if format ~= "pdn" then
        return nil, "format d'échange inconnu : " .. tostring(format)
      end
      partie = partie or { }
      return Pdn.exporter(partie.coups or { }, taille, {
        Event = titre,
        Date = ((function()
          if partie.date and partie.date:match("^%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d$") then
            return tostring(partie.date:sub(1, 4)) .. "." .. tostring(partie.date:sub(5, 6)) .. "." .. tostring(partie.date:sub(7, 8))
          elseif partie.date then
            return "????.??.??"
          else
            return nil
          end
        end)()),
        White = partie.blancs,
        Black = partie.noirs,
        Result = partie.resultat
      })
    end,
    convertir_import = function(format, texte)
      if format ~= "pdn" then
        return nil, "format d'échange inconnu : " .. tostring(format)
      end
      local lue, err = Pdn.importer(texte, taille)
      if err then
        return nil, err
      end
      local entetes = lue.entetes or { }
      return {
        jeu = nom,
        date = ((function()
          if entetes.Date and entetes.Date:match("^%d%d%d%d%.%d%d%.%d%d$") then
            return tostring(entetes.Date:sub(1, 4)) .. tostring(entetes.Date:sub(6, 7)) .. tostring(entetes.Date:sub(9, 10)) .. "-000000"
          else
            return nil
          end
        end)()),
        blancs = entetes.White,
        noirs = entetes.Black,
        resultat = entetes.Result or "*",
        coups = lue.coups
      }
    end,
    coup_vers_brut = function(coup, position)
      return concat((function()
        local _accum_0 = { }
        local _len_0 = 1
        local _list_0 = position:vers_clics(coup)
        for _index_0 = 1, #_list_0 do
          local c = _list_0[_index_0]
          _accum_0[_len_0] = Notation.nom(c[1], c[2], taille, false)
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)(), " ")
    end,
    echelle_analyse = (function()
      if taille == 10 then
        return 12
      else
        return 110
      end
    end)(),
    boutons_extra = {
      {
        icone = "appbar.crop",
        nom = "Capture",
        rappel = function()
          return capturer_ecran()
        end
      }
    }
  }
  nouveau_suivi()
  noter(jeu)
  return def
end
local PlateauCheckers = BasePlateau.etendre(def_dames(8))
local PlateauDames = BasePlateau.etendre(def_dames(10))
return {
  PlateauCheckers = PlateauCheckers,
  PlateauDames = PlateauDames,
  def_dames = def_dames
}

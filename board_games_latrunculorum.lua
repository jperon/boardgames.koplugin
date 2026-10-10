local Blitbuffer = require("ffi/blitbuffer")
local DataStorage = require("datastorage")
local _ = require("gettext")
local floor, max
do
  local _obj_0 = math
  floor, max = _obj_0.floor, _obj_0.max
end
local open
open = io.open
local Latrunculorum = require("ai_latrunculorum")
local BasePlateau = require("bg_plateau").BasePlateau
local joueurs = {
  'blancs',
  'noirs'
}
local FICHIER_JEU = "latrunculorum_machine.sav"
local FICHIER_CONFIG = "latrunculorum_config.sav"
local CHEMIN_JEU = tostring(DataStorage:getDataDir()) .. "/" .. tostring(FICHIER_JEU)
local trace
trace = function(msg, ...)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.warn then
    logger.warn("TRACE boardgames : latrunculorum : " .. tostring(msg), ...)
  end
  return true
end
local Logique
do
  local _with_0 = { }
  _with_0.idx = function(x, y)
    return (y - 1) * 8 + x
  end
  _with_0.nouvelle = function(opts)
    if opts == nil then
      opts = { }
    end
    return {
      jeu = Latrunculorum.nouveau(opts),
      depart = nil,
      chemin = { }
    }
  end
  _with_0.coups_depart = function(etat)
    local d = etat.depart
    if not (d) then
      return { }
    end
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = etat.jeu:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.type == "tour" and c.depart[1] == d[1] and c.depart[2] == d[2] then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end
  local prefixe
  prefixe = function(c, prefixe_)
    if #c.chemin < #prefixe_ then
      return false
    end
    for k = 1, #prefixe_ do
      local s = c.chemin[k]
      if not (s[1] == prefixe_[k][1] and s[2] == prefixe_[k][2]) then
        return false
      end
    end
    return true
  end
  local egal
  egal = function(a, b)
    if not (#a == #b) then
      return false
    end
    for k = 1, #a do
      if not (a[k][1] == b[k][1] and a[k][2] == b[k][2]) then
        return false
      end
    end
    return true
  end
  _with_0.destinations = function(etat)
    local res, vu = { }, { }
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local _continue_0 = false
      repeat
        local c = _list_0[_index_0]
        if not (prefixe(c, etat.chemin)) then
          _continue_0 = true
          break
        end
        local s = c.chemin[#etat.chemin + 1]
        if not (s) then
          _continue_0 = true
          break
        end
        local k = s[1] * 100 + s[2]
        if not (vu[k]) then
          vu[k] = true
          res[#res + 1] = {
            s[1],
            s[2]
          }
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
    return res
  end
  _with_0.coup_pour = function(etat, chemin)
    if #chemin == 0 then
      return nil
    end
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if egal(c.chemin, chemin) then
        return c
      end
    end
    return nil
  end
  _with_0.suite = function(etat, chemin)
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if #c.chemin > #chemin and prefixe(c, chemin) then
        return true
      end
    end
    return false
  end
  _with_0.coup_chemin = function(etat)
    return Logique.coup_pour(etat, etat.chemin)
  end
  _with_0.terminer = function(etat)
    local coup = Logique.coup_chemin(etat)
    if coup then
      etat.jeu:jouer(coup)
      etat.depart, etat.chemin = nil, { }
      return {
        message = nil,
        joue = true
      }
    end
    return {
      message = nil,
      joue = false
    }
  end
  _with_0.selectionner = function(etat, x, y)
    etat.depart = {
      x,
      y
    }
    etat.chemin = { }
    return true
  end
  _with_0.position_courante = function(etat)
    if not (etat.depart) then
      return nil
    end
    return etat.chemin[#etat.chemin] or etat.depart
  end
  _with_0.tap = function(etat, bx, by)
    local jeu = etat.jeu
    if jeu:fin() ~= nil then
      return {
        message = Logique.etat_texte(etat, {
          joue = false
        })
      }
    end
    if jeu.phase == 1 then
      local _list_0 = jeu:coups()
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        if c.x == bx and c.y == by then
          jeu:jouer(c)
          return {
            message = nil,
            joue = true
          }
        end
      end
      return {
        message = _("Case occupée ou hors limite."),
        joue = false
      }
    end
    if not (etat.depart) then
      if jeu.b[Logique.idx(bx, by)] == jeu.trait then
        Logique.selectionner(etat, bx, by)
        return {
          message = nil,
          joue = false
        }
      end
      if jeu.b[Logique.idx(bx, by)] ~= 0 then
        return {
          message = _("Ce n'est pas votre pièce."),
          joue = false
        }
      end
      return {
        message = _("Sélectionnez une de vos pièces."),
        joue = false
      }
    end
    local dests = Logique.destinations(etat)
    for _index_0 = 1, #dests do
      local d = dests[_index_0]
      if d[1] == bx and d[2] == by then
        local nouveau
        do
          local _accum_0 = { }
          local _len_0 = 1
          local _list_0 = etat.chemin
          for _index_1 = 1, #_list_0 do
            local v = _list_0[_index_1]
            _accum_0[_len_0] = v
            _len_0 = _len_0 + 1
          end
          nouveau = _accum_0
        end
        nouveau[#nouveau + 1] = {
          bx,
          by
        }
        if not Logique.suite(etat, nouveau) then
          local coup = Logique.coup_pour(etat, nouveau)
          if coup then
            jeu:jouer(coup)
            etat.depart, etat.chemin = nil, { }
            return {
              message = nil,
              joue = true
            }
          end
        end
        etat.chemin = nouveau
        local msg = Logique.suite(etat, nouveau) and _("Enchaînez ou terminez.") or nil
        return {
          message = msg,
          joue = false
        }
      end
    end
    if bx == etat.depart[1] and by == etat.depart[2] then
      etat.depart, etat.chemin = nil, { }
      return {
        message = nil,
        joue = false
      }
    end
    local cur = etat.chemin[#etat.chemin]
    if cur and cur[1] == bx and cur[2] == by then
      local coup = Logique.coup_chemin(etat)
      if coup then
        jeu:jouer(coup)
        etat.depart, etat.chemin = nil, { }
        return {
          message = nil,
          joue = true
        }
      end
    end
    if jeu.b[Logique.idx(bx, by)] == jeu.trait then
      Logique.selectionner(etat, bx, by)
      return {
        message = nil,
        joue = false
      }
    end
    return {
      message = _("Destination invalide."),
      joue = false
    }
  end
  local compte
  compte = function(jeu, c)
    local n = 0
    for i = 1, 64 do
      if jeu.b[i] == c then
        n = n + 1
      end
    end
    return n
  end
  _with_0.fin_texte = function(vainqueur)
    if vainqueur == "nul" then
      return _("Match nul.")
    end
    if vainqueur == 1 then
      return _("Les blancs gagnent.")
    end
    return _("Les noirs gagnent.")
  end
  _with_0.etat_texte = function(etat)
    local jeu = etat.jeu
    local txt = "Latrunculorum\n"
    local f = jeu:fin()
    if f ~= nil then
      return txt .. Logique.fin_texte(jeu:vainqueur()) .. "\n" .. ("Fin : " .. tostring(jeu:raison_fin())) .. "\n"
    end
    if jeu.phase == 1 then
      txt = txt .. "Phase 1 — Pose\n"
      txt = txt .. "Blancs " .. tostring(jeu.pp[1]) .. "/20, Noirs " .. tostring(jeu.pp[2]) .. "/20\n"
      return txt .. tostring(joueurs[jeu.trait]) .. " posent.\n"
    end
    txt = txt .. "Phase 2 — C'est aux " .. tostring(joueurs[jeu.trait]) .. ".\n"
    txt = txt .. "Blancs " .. tostring(compte(jeu, 1)) .. ", Noirs " .. tostring(compte(jeu, 2)) .. "\n"
    local code_ret = jeu.trait + 2
    local nb_ret = 0
    for i = 1, 64 do
      if jeu.b[i] == code_ret then
        nb_ret = nb_ret + 1
      end
    end
    if nb_ret > 0 then
      txt = txt .. "Retirez vos pièces capturées.\n"
    end
    if etat.depart then
      local cur = Logique.position_courante(etat)
      txt = txt .. "Pièce " .. tostring(cur[1]) .. "," .. tostring(cur[2]) .. " sélectionnée.\n"
      if #etat.chemin > 0 then
        txt = txt .. ((Logique.continuable(etat)) and "Enchaînement en cours. Pour jouer : terminez.\n" or "")
      end
    end
    return txt
  end
  _with_0.continuable = function(etat)
    return #etat.chemin > 0 and Logique.suite(etat, etat.chemin)
  end
  _with_0.vers_jeu = function(cx, cy, retourne)
    if retourne then
      return {
        cx,
        9 - cy
      }
    end
    return {
      cx,
      cy
    }
  end
  _with_0.vers_ecran = function(x, y, retourne)
    if retourne then
      return {
        x,
        9 - y
      }
    end
    return {
      x,
      y
    }
  end
  Logique = _with_0
end
local couleur_pion
couleur_pion = function(joueur, nuit)
  local clair = nuit and "noir" or "blanc"
  local sombre = nuit and "blanc" or "noir"
  if joueur == 2 then
    return {
      remplissage = sombre,
      contour = clair
    }
  else
    return {
      remplissage = clair,
      contour = sombre
    }
  end
end
local couleur_litterale
couleur_litterale = function(nom, nuit)
  if nom == "blanc" then
    return nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
  else
    return nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
  end
end
local jeu = Latrunculorum.nouveau()
local etat = {
  jeu = jeu,
  depart = nil,
  chemin = { }
}
local message_actuel = nil
local def = {
  nom = "latrunculorum",
  titre = "Latrunculorum",
  colonnes = 8,
  lignes = 8,
  fichier_partie = FICHIER_JEU,
  fichier_config = FICHIER_CONFIG,
  machine_possible = true,
  orientation = function(cfg)
    return cfg.machine and cfg.joueur == 2
  end,
  nouvelle_partie_humaine = function()
    etat = Logique.nouvelle()
    jeu = etat.jeu
    message_actuel = nil
    trace("nouvelle partie")
    return true
  end,
  charger_sauvegarde = function()
    local ok, j = pcall(function()
      local f = open(CHEMIN_JEU, "r")
      if not (f) then
        return nil
      end
      local txt = f:read("*a")
      f:close()
      return Latrunculorum.importer(txt)
    end)
    if ok and j then
      jeu = j
      etat = {
        jeu = jeu,
        depart = nil,
        chemin = { }
      }
      message_actuel = nil
      trace("sauvegarde chargée")
    end
    return true
  end,
  sauver_sauvegarde = function()
    local f = open(CHEMIN_JEU, "w")
    if f then
      f:write(jeu:exporter())
      f:close()
    end
    return true
  end,
  ecrire_config = function(chemin, config)
    local f = open(chemin, "w")
    if f then
      f:write("machine " .. tostring(config.machine and 1 or 0) .. "\n")
      f:write("joueur " .. tostring(config.joueur or 1) .. "\n")
      f:write("niveau " .. tostring(config.niveau or 5) .. "\n")
      f:close()
    end
    return true
  end,
  exporter = function()
    return jeu:exporter()
  end,
  importer = function(s)
    local ok, j = pcall(Latrunculorum.importer, s)
    if ok and j then
      jeu = j
      etat = {
        jeu = jeu,
        depart = nil,
        chemin = { }
      }
      message_actuel = nil
      return true
    else
      return false
    end
  end,
  est_finie = function()
    return jeu:vainqueur() ~= nil
  end,
  coups_joues = function()
    return #jeu.pile
  end,
  dessiner = function(bb, u, ctx)
    local nuit = ctx.nuit
    local retourne = ctx.orientation
    local clair = nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    local sombre = nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    local g = Blitbuffer.COLOR_GRAY
    local lg = Blitbuffer.COLOR_DARK_GRAY
    bb:fill(clair)
    for sy = 1, 8 do
      for sx = 1, 8 do
        local ex, ey
        do
          local _obj_0 = Logique.vers_jeu(sx, sy, retourne)
          ex, ey = _obj_0[1], _obj_0[2]
        end
        local couleur = (ex + ey) % 2 == 0 and g or lg
        bb:paintRect(floor((sx - 1) * u), floor((sy - 1) * u), floor(u), floor(u), couleur)
      end
    end
    for i = 0, 8 do
      bb:paintRect(0, floor(i * u), floor(8 * u), 1, sombre)
      bb:paintRect(floor(i * u), 0, 1, floor(8 * u), sombre)
    end
    for x = 1, 8 do
      for y = 1, 8 do
        local _continue_0 = false
        repeat
          local v = jeu.b[Logique.idx(x, y)]
          if v == 0 then
            _continue_0 = true
            break
          end
          local sx, sy
          do
            local _obj_0 = Logique.vers_ecran(x, y, retourne)
            sx, sy = _obj_0[1], _obj_0[2]
          end
          local cx = floor((sx - 0.5) * u)
          local cy = floor((sy - 0.5) * u)
          local r = floor(0.34 * u)
          local anneau = r > 3 and floor(r / 5) or 1
          local marquee = v == 3 or v == 4
          local base = marquee and (v - 2) or v
          if marquee then
            bb:paintCircle(cx, cy, r, Blitbuffer.COLOR_GRAY)
            bb:paintCircle(cx, cy, r, sombre, anneau)
            bb:paintRect(cx - r, cy - floor(r / 6), 2 * r, max(1, floor(r / 3)), sombre)
            bb:paintRect(cx - r, cy + floor(r / 6), 2 * r, max(1, floor(r / 3)), sombre)
          else
            local coul = couleur_pion(base, nuit)
            local remplissage = couleur_litterale(coul.remplissage, nuit)
            local contour = couleur_litterale(coul.contour, nuit)
            bb:paintCircle(cx, cy, r, remplissage)
            bb:paintCircle(cx, cy, r, contour, anneau)
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
    end
    if etat.depart then
      local cur = Logique.position_courante(etat)
      local sx, sy
      do
        local _obj_0 = Logique.vers_ecran(cur[1], cur[2], retourne)
        sx, sy = _obj_0[1], _obj_0[2]
      end
      bb:paintRect(floor((sx - 1) * u + 2), floor((sy - 1) * u + 2), floor(u - 4), floor(u - 4), Blitbuffer.COLOR_GREEN)
      local _list_0 = Logique.destinations(etat)
      for _index_0 = 1, #_list_0 do
        local d = _list_0[_index_0]
        local dx, dy
        do
          local _obj_0 = Logique.vers_ecran(d[1], d[2], retourne)
          dx, dy = _obj_0[1], _obj_0[2]
        end
        bb:paintRect(floor((dx - 1) * u + u / 4), floor((dy - 1) * u + u / 4), floor(u / 2), floor(u / 2), Blitbuffer.COLOR_GREEN)
      end
    end
    return true
  end,
  tap = function(x, y)
    trace("tap", x, y)
    local res = Logique.tap(etat, x, y)
    message_actuel = res.message
    if res.joue then
      trace("coup joué")
    end
    return res.joue
  end,
  texte_statut = function()
    local lignes = { }
    for ligne in (Logique.etat_texte(etat)):gmatch("[^\n]+") do
      lignes[#lignes + 1] = ligne
    end
    if message_actuel then
      lignes[#lignes + 1] = message_actuel
    end
    return lignes
  end,
  cote_humain = function(cfg)
    return jeu.trait == cfg.joueur
  end,
  a_la_machine = function(cfg)
    return cfg.machine and jeu.trait == (3 - cfg.joueur)
  end,
  position_ia = function()
    return jeu
  end,
  appliquer_coup_machine = function(coup, position)
    if coup then
      jeu:jouer(coup)
      message_actuel = nil
      trace("coup machine joué")
    else
      message_actuel = _("La machine n'a pas trouvé de coup.")
      trace("machine sans coup")
    end
    return true
  end,
  boutons_extra = {
    {
      icone = "check",
      nom = "Terminer",
      actif = false
    }
  },
  action_extra = function(nom, base)
    if nom == "Terminer" then
      trace("terminer")
      base:jouer_humain(function()
        local res = Logique.terminer(etat)
        message_actuel = res.message
        return res.joue
      end)
    end
    return true
  end,
  extra_actif = function(nom)
    return nom == "Terminer" and etat.depart ~= nil and #etat.chemin > 0
  end
}
local Plateau = BasePlateau.etendre(def)
return {
  Plateau = Plateau,
  Logique = Logique,
  couleur_pion = couleur_pion,
  def = def
}

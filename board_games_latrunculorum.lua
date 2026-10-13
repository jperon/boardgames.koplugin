local Blitbuffer = require("ffi/blitbuffer")
local DataStorage = require("datastorage")
local _ = require("gettext")
local abs, floor, max
do
  local _obj_0 = math
  abs, floor, max = _obj_0.abs, _obj_0.floor, _obj_0.max
end
local open
open = io.open
local Latrunculorum = require("ai_latrunculorum")
local Notation = require("bg_notation")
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
local deselectionner
deselectionner = function(etat)
  etat.depart, etat.chemin = nil, { }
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
      chemin = { },
      journal = { },
      camps = { }
    }
  end
  _with_0.nom = function(x, y)
    return Notation.nom(x, y, 8, false)
  end
  _with_0.codage = function(c)
    if c.type == "placement" then
      return Notation.nom(c.x, c.y, 8, false)
    end
    if c.type == "retrait" then
      return "x" .. tostring(Notation.nom(c.x, c.y, 8, false))
    end
    local a = c.chemin[#c.chemin]
    return tostring(Notation.nom(c.depart[1], c.depart[2], 8, false)) .. tostring(Notation.nom(a[1], a[2], 8, false))
  end
  _with_0.jouer = function(etat, coup)
    etat.journal = etat.journal or { }
    etat.camps = etat.camps or { }
    etat.journal[#etat.journal + 1] = Logique.codage(coup)
    etat.camps[#etat.camps + 1] = etat.jeu.trait
    etat.jeu:jouer(coup)
    return true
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
  _with_0.retraits = function(etat)
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = etat.jeu:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.type == "retrait" then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end
  _with_0.destinations = function(etat)
    local res, vu = { }, { }
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local _continue_0 = false
      repeat
        local c = _list_0[_index_0]
        local s = c.chemin[1]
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
  _with_0.coup_pour = function(etat, bx, by)
    local _list_0 = Logique.coups_depart(etat)
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      local s = c.chemin[1]
      if s and s[1] == bx and s[2] == by then
        return c
      end
    end
    return nil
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
    return etat.depart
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
          Logique.jouer(etat, c)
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
    local v = jeu.b[Logique.idx(bx, by)]
    local retraits = Logique.retraits(etat)
    if #retraits > 0 then
      for _index_0 = 1, #retraits do
        local c = retraits[_index_0]
        if c.x == bx and c.y == by then
          Logique.jouer(etat, c)
          deselectionner(etat)
          return {
            message = nil,
            joue = true
          }
        end
      end
      return {
        message = _("Choisissez la pièce à retirer."),
        joue = false
      }
    end
    if not (etat.depart) then
      if v == jeu.trait then
        Logique.selectionner(etat, bx, by)
        return {
          message = nil,
          joue = false
        }
      end
      if v == jeu.trait + 2 then
        return {
          message = _("Cette pièce est capturée : elle ne peut plus bouger."),
          joue = false
        }
      end
      if v ~= 0 then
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
    local coup = Logique.coup_pour(etat, bx, by)
    if coup then
      Logique.jouer(etat, coup)
      deselectionner(etat)
      return {
        message = nil,
        joue = true
      }
    end
    if bx == etat.depart[1] and by == etat.depart[2] then
      deselectionner(etat)
      return {
        message = nil,
        joue = false
      }
    end
    if v == jeu.trait then
      Logique.selectionner(etat, bx, by)
      return {
        message = nil,
        joue = false
      }
    end
    if v == jeu.trait + 2 then
      return {
        message = _("Cette pièce est capturée : elle ne peut plus bouger."),
        joue = false
      }
    end
    if v ~= 0 then
      return {
        message = _("Une pièce ne peut aller que sur une case libre voisine."),
        joue = false
      }
    end
    local d = etat.depart
    local pas = abs(bx - d[1]) + abs(by - d[2])
    if pas == 2 then
      return {
        message = _("On ne saute que par-dessus UNE de ses propres pièces, vers une case libre."),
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
    if #(Logique.retraits(etat)) > 0 then
      txt = txt .. "Choisissez la pièce à retirer.\n"
    end
    if #(jeu:pieces_a_retirer()) > 0 then
      txt = txt .. "Retirez vos pièces capturées.\n"
    end
    if etat.depart then
      local cur = Logique.position_courante(etat)
      txt = txt .. "Pièce " .. tostring(cur[1]) .. "," .. tostring(cur[2]) .. " sélectionnée.\n"
    end
    return txt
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
  chemin = { },
  journal = { },
  camps = { }
}
local message_actuel = nil
local journal_ligne
journal_ligne = function(etat)
  local _accum_0 = { }
  local _len_0 = 1
  for i = 1, #etat.journal do
    _accum_0[_len_0] = tostring(etat.journal[i]) .. ":" .. tostring(etat.camps[i])
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local separer_instantane
separer_instantane = function(s)
  local tete, ligne = (s or ""):match("^(.*)\njournal=([^\n]*)$")
  if not (tete) then
    return nil
  end
  local codes, camps = { }, { }
  local _list_0 = Notation.separer(ligne)
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    local code, camp = e:match("^([^:]+):(%d+)$")
    if code then
      codes[#codes + 1] = code
      camps[#camps + 1] = tonumber(camp)
    end
  end
  return tete, codes, camps
end
local restaurer
restaurer = function(tete, codes, camps)
  local ok, j = pcall(Latrunculorum.importer, tete)
  if ok and j then
    jeu = j
    etat = {
      jeu = j,
      depart = nil,
      chemin = { },
      journal = codes,
      camps = camps
    }
    message_actuel = nil
    return true
  else
    return false
  end
end
local exporter
exporter = function()
  return tostring(jeu:exporter()) .. "\njournal=" .. tostring(Notation.joindre(journal_ligne(etat)))
end
local importer
importer = function(s)
  local tete, codes, camps = separer_instantane(s)
  if not (tete) then
    return false
  end
  return restaurer(tete, codes, camps)
end
local def = {
  nom = "latrunculorum",
  titre = "Latrunculorum",
  colonnes = 8,
  lignes = 8,
  fichier_partie = FICHIER_JEU,
  fichier_config = FICHIER_CONFIG,
  machine_possible = true,
  nouvelle_partie_humaine = function()
    etat = Logique.nouvelle()
    jeu = etat.jeu
    message_actuel = nil
    trace("nouvelle partie")
    return true
  end,
  coups = function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = etat.journal
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end,
  rejouer = function(liste)
    etat = Logique.nouvelle()
    jeu = etat.jeu
    message_actuel = nil
    for _index_0 = 1, #liste do
      local code = liste[_index_0]
      local coup = nil
      local _list_0 = jeu:coups()
      for _index_1 = 1, #_list_0 do
        local c = _list_0[_index_1]
        if Logique.codage(c) == code then
          coup = c
          break
        end
      end
      if not (coup) then
        return false
      end
      Logique.jouer(etat, coup)
    end
    return true
  end,
  noter_dernier = function()
    if #etat.journal == 0 then
      return nil
    end
    local prefixe = _("Dernier coup : ")
    local camp = joueurs[etat.camps[#etat.journal]]
    return tostring(prefixe) .. tostring(camp) .. " " .. tostring(etat.journal[#etat.journal])
  end,
  charger_sauvegarde = function()
    local ok, s = pcall(function()
      local f = open(CHEMIN_JEU, "r")
      if not (f) then
        return nil
      end
      local txt = f:read("*a")
      f:close()
      return txt
    end)
    if ok and s then
      local tete, codes, camps = separer_instantane(s)
      if tete and restaurer(tete, codes, camps) then
        trace("sauvegarde chargée")
      end
    end
    return true
  end,
  sauver_sauvegarde = function()
    local f = open(CHEMIN_JEU, "w")
    if f then
      f:write(exporter())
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
  exporter = exporter,
  importer = importer,
  est_finie = function()
    return jeu:vainqueur() ~= nil
  end,
  resultat_partie = function()
    local v = jeu:vainqueur()
    if not (v) then
      return nil
    end
    if v == "nul" then
      return "1/2-1/2"
    elseif v == 1 then
      return "1-0"
    else
      return "0-1"
    end
  end,
  coups_joues = function()
    return #jeu.pile
  end,
  dessiner = function(bb, u, ctx)
    local nuit = ctx.nuit
    local clair = nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    local sombre = nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    local g = Blitbuffer.COLOR_GRAY
    local lg = Blitbuffer.COLOR_DARK_GRAY
    bb:fill(clair)
    for y = 1, 8 do
      for x = 1, 8 do
        local couleur = (x + y) % 2 == 0 and g or lg
        bb:paintRect(floor((x - 1) * u), floor((y - 1) * u), floor(u), floor(u), couleur)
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
          local cx = floor((x - 0.5) * u)
          local cy = floor((y - 0.5) * u)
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
      bb:paintRect(floor((cur[1] - 1) * u + 2), floor((cur[2] - 1) * u + 2), floor(u - 4), floor(u - 4), Blitbuffer.COLOR_GREEN)
      if ctx.aide then
        local _list_0 = Logique.destinations(etat)
        for _index_0 = 1, #_list_0 do
          local d = _list_0[_index_0]
          bb:paintRect(floor((d[1] - 1) * u + u / 4), floor((d[2] - 1) * u + u / 4), floor(u / 2), floor(u / 2), Blitbuffer.COLOR_GREEN)
        end
      end
    end
    local _list_0 = Logique.retraits(etat)
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      bb:paintRect(floor((c.x - 1) * u + u / 4), floor((c.y - 1) * u + u / 4), floor(u / 2), floor(u / 2), Blitbuffer.COLOR_GREEN)
    end
    return true
  end,
  tap = function(x, y)
    trace("tap", x, y)
    local res = Logique.tap(etat, x, y)
    message_actuel = res.message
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
  joueur_au_trait = function()
    return jeu.trait
  end,
  position_ia = function()
    return jeu
  end,
  position_copie = function()
    return Latrunculorum.importer(jeu:exporter())
  end,
  appliquer_coup_machine = function(coup, position)
    if coup then
      Logique.jouer(etat, coup)
      message_actuel = nil
      trace("coup machine joué", coup.type)
    else
      message_actuel = _("La machine n'a pas trouvé de coup.")
      trace("machine sans coup")
    end
    return true
  end,
  coup_vers_brut = function(coup)
    return Logique.codage(coup)
  end,
  echelle_analyse = 9
}
local Plateau = BasePlateau.etendre(def)
return {
  Plateau = Plateau,
  Logique = Logique,
  couleur_pion = couleur_pion,
  def = def
}

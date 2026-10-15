local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Dispatcher = require("dispatcher")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local floor, max, min
do
  local _obj_0 = math
  floor, max, min = _obj_0.floor, _obj_0.max, _obj_0.min
end
local _ = require("gettext")
local jeu = require("bg_go")
local Score = require("bg_go_score")
local BasePlateau = require("bg_plateau").BasePlateau
local Ouverture = require("bg_ouverture").Ouverture
local Reglages = require("bg_ouverture").Reglages
local TAILLES = {
  9,
  13,
  19
}
local TAILLE_DEFAUT = 9
local KOMI = 7.5
local joueurs = {
  "noirs",
  "blancs"
}
local messages = {
  ["occupée"] = "Case occupée : pierre déjà posée.",
  ["suicide"] = "Suicide interdit : ce groupe n'aurait aucune liberté.",
  ["ko"] = "Ko : cette position a déjà été vue.",
  ["hors plateau"] = "Coup hors du goban."
}
local HOSHI = {
  [9] = {
    {
      3,
      3
    },
    {
      3,
      7
    },
    {
      7,
      3
    },
    {
      7,
      7
    },
    {
      5,
      5
    }
  },
  [13] = {
    {
      4,
      4
    },
    {
      4,
      10
    },
    {
      10,
      4
    },
    {
      10,
      10
    },
    {
      7,
      7
    }
  },
  [19] = {
    {
      4,
      4
    },
    {
      4,
      10
    },
    {
      4,
      16
    },
    {
      10,
      4
    },
    {
      10,
      10
    },
    {
      10,
      16
    },
    {
      16,
      4
    },
    {
      16,
      10
    },
    {
      16,
      16
    }
  }
}
local message = nil
local taille_courante = TAILLE_DEFAUT
local def
local fr
fr = function(v)
  return tostring(v):gsub("%.", ",")
end
local score_courant
score_courant = function()
  return Score:score(jeu.plateau, KOMI)
end
local taille_memorise
taille_memorise = function()
  local v = nil
  local ok, err = pcall(function()
    v = tonumber((Reglages.ouvrir("go")):readSetting("taille"))
  end)
  if not (ok and v) then
    return TAILLE_DEFAUT
  end
  if v == 9 or v == 13 or v == 19 then
    return v
  end
  return TAILLE_DEFAUT
end
local fixer_taille
fixer_taille = function(t)
  taille_courante = t
  def.colonnes = t
  def.lignes = t
  return t
end
local taille_suivante
taille_suivante = function()
  local i = 1
  for k, t in ipairs(TAILLES) do
    if t == taille_courante then
      i = k + 1
    end
  end
  return TAILLES[(i - 1) % #TAILLES + 1]
end
local appliquer_taille
appliquer_taille = function(base, t)
  fixer_taille(t)
  jeu:commencer(t)
  message = nil
  if base.historique then
    base.historique:vider()
  end
  Reglages.sauver("go", {
    taille = t
  })
  base:_recalculer()
  base:init_gestes()
  base:_maj_barre()
  base:sauver()
  base:redessiner()
  return t
end
local demander_taille
demander_taille = function(base)
  local t = taille_suivante()
  if Ouverture.doit_confirmer({
    coups_joues = def.coups_joues(),
    finie = false
  }) then
    UIManager:show(ConfirmBox:new({
      text = "Partie en cours : passer le goban en " .. tostring(t) .. "×" .. tostring(t) .. " ?",
      ok_text = "Changer",
      cancel_text = "Annuler",
      modal = true,
      ok_callback = function()
        return appliquer_taille(base, t)
      end
    }))
    return true
  end
  appliquer_taille(base, t)
  return true
end
def = {
  nom = "go",
  titre = "Go",
  colonnes = TAILLE_DEFAUT,
  lignes = TAILLE_DEFAUT,
  machine_possible = false,
  nouvelle_partie_humaine = function()
    message = nil
    fixer_taille(def.colonnes)
    return jeu:commencer(def.colonnes)
  end,
  charger_sauvegarde = function()
    fixer_taille(taille_memorise())
    do
      local f = io.open(tostring(DataStorage:getDataDir()) .. "/go.sav", "r")
      if f then
        f:close()
        jeu:charger()
        fixer_taille(jeu.taille)
      else
        jeu:commencer(taille_courante)
      end
    end
    return jeu.taille
  end,
  sauver_sauvegarde = function()
    return jeu:sauver()
  end,
  exporter = function()
    return jeu:exporter()
  end,
  importer = function(s)
    return jeu:importer(s)
  end,
  coups = function()
    return jeu:coups()
  end,
  rejouer = function(liste)
    return jeu:rejouer(liste or false)
  end,
  noter_dernier = function()
    local n = #jeu.journal
    if n == 0 then
      return nil
    end
    local camp = joueurs[jeu.camps[n]]
    local nom = jeu.journal[n]
    if nom == "pass" then
      return "Dernier coup : " .. tostring(camp) .. " passe"
    else
      return "Dernier coup : " .. tostring(camp) .. " " .. tostring(nom)
    end
  end,
  est_finie = function()
    return jeu:deux_passes()
  end,
  resultat_partie = function()
    if not (jeu:deux_passes()) then
      return nil
    end
    local v = score_courant().vainqueur
    if v == 1 then
      return "1-0"
    else
      if v == 2 then
        return "0-1"
      else
        return "1/2-1/2"
      end
    end
  end,
  coups_joues = function()
    local n = 0
    local _list_0 = jeu.journal
    for _index_0 = 1, #_list_0 do
      local nom = _list_0[_index_0]
      if nom ~= "pass" then
        n = n + 1
      end
    end
    return n
  end,
  dessiner = function(bb, u, ctx)
    local n = jeu.taille
    local trait = ctx.nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    local clair = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    bb:fill(clair)
    local bw, bh = bb:getWidth(), bb:getHeight()
    local centre
    centre = function(x, y)
      return floor((x - .5) * u), floor((y - .5) * u)
    end
    for i = 0, n - 1 do
      bb:paintRect(min(floor(i * u), bw - 1), 0, 1, bh, trait)
      bb:paintRect(0, min(floor(i * u), bh - 1), bw, 1, trait)
    end
    local rayon_pierre = floor(.45 * u)
    local _list_0 = (HOSHI[n] or { })
    for _index_0 = 1, #_list_0 do
      local etoile = _list_0[_index_0]
      local cx, cy = centre(etoile[1], etoile[2])
      bb:paintCircle(cx, cy, max(1, floor(u / 12)), trait, 1)
    end
    for y = 1, n do
      for x = 1, n do
        local _continue_0 = false
        repeat
          local couleur = jeu.plateau[y][x]
          if not (couleur ~= 0) then
            _continue_0 = true
            break
          end
          local cx, cy = centre(x, y)
          local plein = (ctx.nuit and couleur == 2) or (not ctx.nuit and couleur == 1)
          bb:paintCircle(cx, cy, rayon_pierre, trait, plein and 1 or nil)
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
    end
    if #jeu.journal > 0 and jeu.journal[#jeu.journal] ~= "pass" then
      local x, y = jeu:case(jeu.journal[#jeu.journal])
      if x then
        local cx, cy = centre(x, y)
        bb:paintCircle(cx, cy, floor(u / 8), clair, 1)
      end
    end
    if ctx.aide then
      for y = 1, n do
        for x = 1, n do
          local _continue_0 = false
          repeat
            if not (jeu.plateau[y][x] == 0) then
              _continue_0 = true
              break
            end
            local legal, raison = jeu:verifier_coup(x, y)
            local cx, cy = centre(x, y)
            if legal then
              bb:paintCircle(cx, cy, floor(u / 8), trait, 1)
            else
              if raison == "ko" then
                local c = max(2, floor(u / 6))
                bb:paintRect(cx - c, cy - c, 2 * c, 2 * c, trait)
              end
            end
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
      end
    end
    return true
  end,
  tap = function(x, y)
    if jeu:deux_passes() then
      message = "La partie est finie (deux passages)."
      return false
    end
    local legal, raison = jeu:verifier_coup(x, y)
    if legal then
      jeu:placer(x, y)
      message = nil
      return true
    else
      message = messages[raison] or "Coup refusé."
      return false
    end
  end,
  boutons_extra = {
    {
      icone = "chevron.right",
      nom = "Passer"
    },
    {
      icone = "appbar.crop",
      nom = "Taille du goban"
    }
  },
  action_extra = function(nom, base)
    if nom == "Passer" then
      return base.jouer_humain(function()
        if jeu:deux_passes() then
          message = "La partie est finie (deux passages)."
          return false
        end
        message = nil
        jeu:passer()
        return true
      end)
    else
      if nom == "Taille du goban" then
        return demander_taille(base)
      else
        return false
      end
    end
  end,
  extra_actif = function(nom)
    return nom ~= "Passer" or not jeu:deux_passes()
  end,
  texte_statut = function()
    local lignes = { }
    if message then
      lignes[#lignes + 1] = message
    end
    local fini = jeu:deux_passes()
    if fini then
      local s = score_courant()
      lignes[#lignes + 1] = "Noirs " .. tostring(fr(s.noir)) .. ", Blancs " .. tostring(fr(s.blanc)) .. " (komi " .. tostring(fr(KOMI)) .. ") — Noirs gagnent"
      if s.vainqueur == 2 then
        lignes[#lignes + 1] = "Noirs " .. tostring(fr(s.noir)) .. ", Blancs " .. tostring(fr(s.blanc)) .. " (komi " .. tostring(fr(KOMI)) .. ") — Blancs gagnent"
      else
        if s.vainqueur == 0 then
          lignes[#lignes + 1] = "Noirs " .. tostring(fr(s.noir)) .. ", Blancs " .. tostring(fr(s.blanc)) .. " (komi " .. tostring(fr(KOMI)) .. ") — Match nul"
        end
      end
    else
      lignes[#lignes + 1] = "Les " .. tostring(joueurs[jeu.joueur]) .. " jouent."
    end
    lignes[#lignes + 1] = "Gobean " .. tostring(jeu.taille) .. "×" .. tostring(jeu.taille) .. ", komi " .. tostring(fr(KOMI))
    lignes[#lignes + 1] = "Captures : noirs " .. tostring(jeu.captures[1]) .. ", blancs " .. tostring(jeu.captures[2])
    if jeu.passes > 0 then
      local p = jeu.passes
      lignes[#lignes + 1] = tostring(p > 1 and 'Passages' or 'Passage') .. " : " .. tostring(joueurs[3 - jeu.joueur]) .. tostring(p > 1 and ' ont' or ' a') .. " passé"
    end
    return lignes
  end,
  cote_humain = function()
    return true
  end,
  a_la_machine = function()
    return false
  end,
  joueur_au_trait = function()
    return jeu.joueur
  end
}
local Plateau = BasePlateau.etendre(def)
local Go
do
  local _with_0 = WidgetContainer:extend({
    name = "go",
    is_doc_only = false
  })
  _with_0.init = function(self)
    if self.ui and self.ui.menu then
      self.ui.menu:registerToMainMenu(self)
    end
    if self.ui and self.ui.menu then
      return Dispatcher:registerAction("go_show", {
        category = "none",
        event = "GoShow",
        title = _("Show Go"),
        device = true
      })
    end
  end
  _with_0.addToMainMenu = function(self, menu_items)
    menu_items.go = {
      text = _("Go"),
      sorting_hint = "more_tools",
      callback = function()
        return self:newGo()
      end
    }
  end
  _with_0.newGo = function(self)
    return UIManager:show(Plateau:new({
      parent = self
    }))
  end
  _with_0.onGoShow = function(self)
    return self:newGo()
  end
  Go = _with_0
end
return {
  Plateau = Plateau,
  def = def,
  appliquer_taille = appliquer_taille,
  TAILLES = TAILLES,
  KOMI = KOMI
}

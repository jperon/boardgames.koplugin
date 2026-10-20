local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Dispatcher = require("dispatcher")
local floor, max, min
do
  local _obj_0 = math
  floor, max, min = _obj_0.floor, _obj_0.max, _obj_0.min
end
local concat
concat = table.concat
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local _ = require("gettext")
local jeu = require("bg_othello")
local joueurs = {
  'blancs',
  'noirs'
}
local BasePlateau = require("bg_plateau").BasePlateau
local Notation = require("bg_notation")
local F5 = require("bg_f5")
local Partie = require("bg_partie")
local rejouer_coups
rejouer_coups = function(liste)
  jeu:commencer()
  for i, nom in ipairs(liste) do
    local x, y = Notation.case(nom, 8, 8, true)
    if not (x) then
      return nil, "nom de case invalide : " .. tostring(nom)
    end
    if not (jeu:coup_possible()) then
      jeu:passer()
    end
    if not (jeu:verifier_coup(x, y)) then
      return nil, "coup illégal n°" .. tostring(i) .. " : " .. tostring(nom)
    end
    jeu:placer(x, y)
  end
  return true, nil
end
local exporter
exporter = function()
  return tostring(jeu.joueur) .. "\n" .. tostring(jeu:texte_journal()) .. "\n" .. tostring(jeu:afficher())
end
local importer
importer = function(s)
  if s then
    local tete, journal, corps = s:match("^([^\n]*)\n([^\n]*)\n(.*)$")
    if tete and journal and corps then
      jeu.joueur = tonumber(tete)
      jeu:lire_journal(journal)
      do
        local _accum_0 = { }
        local _len_0 = 1
        for ligne in corps:gmatch("[^\n]+") do
          do
            local _accum_1 = { }
            local _len_1 = 1
            for i = 1, #ligne do
              _accum_1[_len_1] = tonumber(ligne:sub(i, i))
              _len_1 = _len_1 + 1
            end
            _accum_0[_len_0] = _accum_1
          end
          _len_0 = _len_0 + 1
        end
        jeu.plateau = _accum_0
      end
      return true
    else
      return false
    end
  else
    return false
  end
end
local def = {
  nom = "othello",
  titre = "Othello",
  colonnes = 8,
  lignes = 8,
  nouvelle_partie_humaine = function()
    return jeu:commencer()
  end,
  charger_sauvegarde = function()
    return jeu:charger()
  end,
  sauver_sauvegarde = function()
    return jeu:sauver()
  end,
  exporter = function()
    return exporter()
  end,
  importer = function(s)
    return importer(s)
  end,
  coups = function()
    return jeu:coups()
  end,
  rejouer = function(liste)
    local ok = rejouer_coups(liste)
    return ok or false
  end,
  formats_echange = function()
    return {
      {
        id = "f5",
        extension = "txt",
        libelle = "Suite de coups (f5d6…)"
      }
    }
  end,
  convertir_export = function(format, partie)
    if not (format == "f5") then
      return nil, "format inconnu : " .. tostring(format)
    end
    return F5.exporter(partie.coups)
  end,
  convertir_import = function(format, texte)
    if not (format == "f5") then
      return nil, "format inconnu : " .. tostring(format)
    end
    local coups, erreur = F5.importer(texte)
    if not (coups) then
      return nil, erreur
    end
    local aide = exporter()
    local ok
    ok, erreur = rejouer_coups(coups)
    importer(aide)
    if not (ok) then
      return nil, erreur
    end
    return Partie.nouvelle({
      jeu = "othello",
      coups = coups,
      resultat = "*",
      config = { }
    })
  end,
  noter_dernier = function()
    if not (#jeu.journal > 0) then
      return nil
    end
    return Notation.ligne_dernier_coup(tostring(joueurs[jeu.camps[#jeu.camps]]) .. " " .. tostring(jeu.journal[#jeu.journal]))
  end,
  est_finie = function()
    return (select(2, jeu:coup_possible()))
  end,
  resultat_partie = function()
    if not ((select(2, jeu:coup_possible()))) then
      return nil
    end
    local b, n
    do
      local _obj_0 = jeu:scores()
      b, n = _obj_0[1], _obj_0[2]
    end
    if b > n then
      return "1-0"
    elseif b < n then
      return "0-1"
    else
      return "1/2-1/2"
    end
  end,
  coups_joues = function()
    local n = 0
    local _list_0 = jeu.plateau
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      for _index_1 = 1, #ligne do
        local cellule = ligne[_index_1]
        if cellule ~= 0 then
          n = n + 1
        end
      end
    end
    return max(0, n - 4)
  end,
  dessiner = function(bb, u, ctx)
    local blanc = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    local pion = ctx.nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    bb:fill(blanc)
    for y, ligne in ipairs(jeu.plateau) do
      for x, cellule in ipairs(ligne) do
        if cellule ~= 0 then
          local plein = (ctx.nuit and cellule == 2) or (not ctx.nuit and cellule == 1)
          bb:paintCircle(floor((x - .5) * u), floor((y - .5) * u), floor(.3 * u), pion, plein and 1 or nil)
        end
      end
    end
    local bw, bh = bb:getWidth(), bb:getHeight()
    if ctx.aide then
      for y = 1, #jeu.plateau do
        for x = 1, #jeu.plateau[y] do
          if jeu.plateau[y][x] == 0 and jeu:verifier_coup(x, y) then
            bb:paintCircle(floor((x - .5) * u), floor((y - .5) * u), floor(u / 8), pion, 1)
          end
        end
      end
    end
    for i = 0, 8 do
      bb:paintRect(min(floor(i * u), bw - 1), 0, 1, bh, pion)
      bb:paintRect(0, min(floor(i * u), bh - 1), bw, 1, pion)
    end
  end,
  tap = function(x, y)
    if jeu:verifier_coup(x, y) then
      jeu:placer(x, y)
      return true
    else
      return false
    end
  end,
  texte_statut = function()
    local b, n
    do
      local _obj_0 = jeu:scores()
      b, n = _obj_0[1], _obj_0[2]
    end
    local coup_possible, fini = jeu:coup_possible()
    local texte = { }
    if not fini then
      if not (coup_possible) then
        texte[#texte + 1] = "Les " .. tostring(joueurs[jeu.joueur]) .. " passent."
        jeu:passer()
        coup_possible, fini = jeu:coup_possible()
      end
    end
    if fini then
      local vainqueurs = b > n and "blancs" or b < n and "noirs"
      if vainqueurs then
        texte[#texte + 1] = "Les " .. tostring(vainqueurs) .. " gagnent."
      else
        texte[#texte + 1] = "Match nul."
      end
    else
      texte[#texte + 1] = "Les " .. tostring(joueurs[jeu.joueur]) .. " jouent."
    end
    local lignes = {
      tostring(b) .. " blanc" .. tostring(b > 1 and 's' or ''),
      tostring(n) .. " noir" .. tostring(n > 1 and 's' or '')
    }
    for _index_0 = 1, #texte do
      local l = texte[_index_0]
      lignes[#lignes + 1] = l
    end
    return lignes
  end,
  joueur_au_trait = function()
    return jeu.joueur
  end,
  cote_humain = function(cfg)
    return jeu.joueur == cfg.joueur
  end,
  a_la_machine = function(cfg)
    return cfg.machine and jeu.joueur == (3 - cfg.joueur)
  end,
  position_ia = function()
    return (require("ai_othello")).depuis_plateau(jeu.plateau, jeu.joueur)
  end,
  appliquer_coup_machine = function(coup, position)
    if coup and coup ~= 0 then
      local x, y = position:vers_xy(coup)
      return jeu:placer(x, y)
    else
      return jeu:passer()
    end
  end,
  machine_possible = true,
  coup_vers_brut = function(coup, position)
    local x, y = position:vers_xy(coup)
    if not (x) then
      return nil
    end
    return Notation.nom(x, y, 8, 8, true)
  end,
  echelle_analyse = 31
}
local Plateau = BasePlateau.etendre(def)
local Othello
do
  local _with_0 = WidgetContainer:extend({
    name = "othello",
    is_doc_only = false
  })
  _with_0.init = function(self)
    if self.ui and self.ui.menu then
      self.ui.menu:registerToMainMenu(self)
    end
    if self.ui and self.ui.menu then
      return Dispatcher:registerAction("othello_show", {
        category = "none",
        event = "OthelloShow",
        title = _("Show othello"),
        device = true
      })
    end
  end
  _with_0.addToMainMenu = function(self, menu_items)
    menu_items.othello = {
      text = _("Othello"),
      sorting_hint = "more_tools",
      callback = function()
        return self:newOthello()
      end
    }
  end
  _with_0.newOthello = function(self)
    return UIManager:show(Plateau:new({
      parent = self
    }))
  end
  _with_0.onOthelloShow = function(self)
    return self:newOthello()
  end
  Othello = _with_0
end
return {
  Plateau = Plateau,
  def = def
}

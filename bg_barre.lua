local Disposition = require("bg_disposition").Disposition
local Barre = { }
Barre.standard = {
  {
    icone = "cre.render.reload",
    nom = "Nouvelle partie",
    action = "nouvelle_partie"
  },
  {
    icone = "chevron.left",
    nom = "Annuler",
    action = "annuler"
  },
  {
    icone = "appbar.settings",
    nom = "Réglages",
    action = "reglages"
  },
  {
    icone = "notice-question",
    nom = "Règles",
    action = "regles"
  },
  {
    icone = "exit",
    nom = "Quitter",
    action = "quitter"
  }
}
Barre.PARTIES = "Parties"
Barre.icone_parties = "appbar.menu"
Barre.new_icon = function(nom, taille)
  return (require("ui/widget/iconwidget")):new({
    icon = nom,
    width = taille,
    height = taille
  })
end
Barre.taille_max_icone = function()
  local Device = require("device")
  if Device.screen.scaleBySize then
    return Device.screen:scaleBySize(64)
  else
    return 64
  end
end
Barre.construire = function(opts)
  if opts == nil then
    opts = { }
  end
  local d = assert(opts.disposition, "disposition manquante")
  local boutons = { }
  local _list_0 = Barre.standard
  for _index_0 = 1, #_list_0 do
    local s = _list_0[_index_0]
    local b = {
      icone = s.icone,
      nom = s.nom,
      action = s.action,
      actif = true
    }
    if s.action == "annuler" then
      b.actif = opts.peut_annuler ~= false
    end
    boutons[#boutons + 1] = b
  end
  local _list_1 = (opts.extras or { })
  for _index_0 = 1, #_list_1 do
    local e = _list_1[_index_0]
    local action
    if e.nom == Barre.PARTIES then
      action = "parties"
    else
      action = "extra"
    end
    boutons[#boutons + 1] = {
      icone = e.icone,
      nom = e.nom,
      action = action,
      rappel = e.rappel,
      actif = e.actif ~= false
    }
  end
  for i, b in ipairs(boutons) do
    b.rect = Disposition.bouton_rect(d, i)
    b.dim = not b.actif
  end
  return {
    boutons = boutons,
    disposition = d
  }
end
Barre.trouver = function(barre, x, y)
  local _list_0 = barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    local r = b.rect
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
      return b
    end
  end
  return nil
end
Barre.declencher = function(b)
  if not (b and b.actif) then
    return false
  end
  if b.rappel then
    b.rappel()
  end
  return true
end
Barre.widget = function(barre)
  local Group = require("ui/widget/overlapgroup")
  local g = Group:new({ })
  local _list_0 = barre.boutons
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    local ic = Barre.new_icon(b.icone, b.rect.w)
    if not (b.actif) then
      ic.dim = true
    end
    ic.overlap_offset = {
      b.rect.x,
      b.rect.y
    }
    b.icone_widget = ic
    g[#g + 1] = ic
  end
  return g
end
Barre.afficher_nom = function(nom)
  local InfoMessage = require("ui/widget/infomessage")
  local UIManager = require("ui/uimanager")
  UIManager:show(InfoMessage:new({
    text = nom,
    modal = true
  }))
  return true
end
return {
  Barre = Barre
}

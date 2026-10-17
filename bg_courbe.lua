local floor, max, min, abs
do
  local _obj_0 = math
  floor, max, min, abs = _obj_0.floor, _obj_0.max, _obj_0.min, _obj_0.abs
end
local Blitbuffer
local ok
ok, Blitbuffer = pcall(require, "ffi/blitbuffer")
if not (type(Blitbuffer) == "table") then
  Blitbuffer = { }
end
Blitbuffer.COLOR_BLACK = Blitbuffer.COLOR_BLACK or 0x000000
Blitbuffer.COLOR_WHITE = Blitbuffer.COLOR_WHITE or 0xFFFFFF
Blitbuffer.COLOR_GRAY = Blitbuffer.COLOR_GRAY or 0x888888
Blitbuffer.COLOR_GRAY_D = Blitbuffer.COLOR_GRAY_D or 0xDDDDDD
Blitbuffer.COLOR_GREEN = Blitbuffer.COLOR_GREEN or 0x00FF00
local Analyse = require("bg_analyse")
local CRITIQUES = Analyse.CRITIQUES
local Courbe = { }
local MARGE = 8
local RAYON = 3
local EPAISSEUR = 2
local ANNEAU = 1
local COULEUR_COURBE = Blitbuffer.COLOR_BLACK
local COULEUR_AXE = Blitbuffer.COLOR_GRAY_D
local COULEUR_CURSEUR = Blitbuffer.COLOR_GRAY
local PLEIN = {
  erreur = true,
  gaffe = true,
  occasion_manquee = true
}
local est_dans
est_dans = function(liste, valeur)
  for _, v in ipairs(liste) do
    if v == valeur then
      return true
    end
  end
  return false
end
local y_depuis_valeur
y_depuis_valeur = function(d, hauteur)
  local y_top = MARGE
  local y_bot = hauteur - MARGE
  return floor(y_top + (1 + d) / 2 * (y_bot - y_top))
end
local ligne
ligne = function(bb, x0, y0, x1, y1, couleur, epaisseur)
  epaisseur = max(1, floor(epaisseur))
  x0 = floor(x0)
  y0 = floor(y0)
  x1 = floor(x1)
  y1 = floor(y1)
  local dx = abs(x1 - x0)
  local dy = -abs(y1 - y0)
  local sx
  if x0 < x1 then
    sx = 1
  else
    sx = -1
  end
  local sy
  if y0 < y1 then
    sy = 1
  else
    sy = -1
  end
  local err = dx + dy
  local x, y = x0, y0
  while true do
    bb:paintRect(x, y, epaisseur, epaisseur, couleur)
    if x == x1 and y == y1 then
      break
    end
    local e2 = 2 * err
    if e2 >= dy then
      err = err + dy
      x = x + sx
    end
    if e2 <= dx then
      err = err + dx
      y = y + sy
    end
  end
end
Courbe.x_depuis_case = function(k, largeur, n)
  local util = max(0, largeur - 2 * MARGE)
  if n <= 1 then
    return largeur / 2
  end
  return MARGE + k * util / (n - 1)
end
Courbe.case_depuis_x = function(x, largeur, n)
  local util = max(0, largeur - 2 * MARGE)
  if n <= 1 then
    return 0
  end
  local pas = util / (n - 1)
  local k = floor((x - MARGE) / pas + 0.5)
  return max(0, min(n - 1, k))
end
Courbe.dessiner = function(bb, largeur, hauteur, domination, annotations, k_courant)
  local n = #(domination or { })
  if n >= 2 then
    local x_first = Courbe.x_depuis_case(0, largeur, n)
    local x_last = Courbe.x_depuis_case(n - 1, largeur, n)
    local util = max(0, largeur - 2 * MARGE)
    local pas = util / (n - 1)
    for x = floor(x_first), floor(x_last) do
      local k = floor((x - MARGE) / pas)
      if k < 0 then
        k = 0
      end
      if k > n - 2 then
        k = n - 2
      end
      local x0 = Courbe.x_depuis_case(k, largeur, n)
      local x1 = Courbe.x_depuis_case(k + 1, largeur, n)
      local y0 = y_depuis_valeur(domination[k + 1], hauteur)
      local y1 = y_depuis_valeur(domination[k + 2], hauteur)
      local t = 0
      if x1 ~= x0 then
        t = (x - x0) / (x1 - x0)
      end
      local yc = y0 + (y1 - y0) * t
      bb:paintRect(x, floor(yc), 1, hauteur - floor(yc), COULEUR_COURBE)
    end
  end
  bb:paintRect(0, floor(hauteur / 2), largeur, 1, COULEUR_AXE)
  if n >= 2 then
    for k = 0, n - 2 do
      local x0 = Courbe.x_depuis_case(k, largeur, n)
      local y0 = y_depuis_valeur(domination[k + 1], hauteur)
      local x1 = Courbe.x_depuis_case(k + 1, largeur, n)
      local y1 = y_depuis_valeur(domination[k + 2], hauteur)
      ligne(bb, x0, y0, x1, y1, COULEUR_COURBE, EPAISSEUR)
    end
  end
  if k_courant ~= nil and k_courant >= 0 and k_courant < n then
    local xc = floor(Courbe.x_depuis_case(k_courant, largeur, n))
    bb:paintRect(xc - 1, 0, 1, hauteur, Blitbuffer.COLOR_WHITE)
    bb:paintRect(xc, 0, 1, hauteur, COULEUR_CURSEUR)
  end
  if n >= 1 then
    local _list_0 = (annotations or { })
    for _index_0 = 1, #_list_0 do
      local a = _list_0[_index_0]
      local classe = a.classe
      if classe and est_dans(CRITIQUES, classe) and a.k ~= nil and a.k >= 0 and a.k < n then
        local cx = Courbe.x_depuis_case(a.k, largeur, n)
        local cy = y_depuis_valeur(domination[a.k + 1], hauteur)
        bb:paintCircle(floor(cx), floor(cy), RAYON + 1, Blitbuffer.COLOR_WHITE)
        if PLEIN[classe] then
          bb:paintCircle(floor(cx), floor(cy), RAYON, COULEUR_COURBE)
        else
          bb:paintCircle(floor(cx), floor(cy), RAYON, COULEUR_COURBE, ANNEAU)
        end
      end
    end
  end
  return true
end
return Courbe

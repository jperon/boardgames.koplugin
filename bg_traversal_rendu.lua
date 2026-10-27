local Blitbuffer = require("ffi/blitbuffer")
local abs, floor, max, min
do
  local _obj_0 = math
  abs, floor, max, min = _obj_0.abs, _obj_0.floor, _obj_0.max, _obj_0.min
end
local concat
concat = table.concat
local TAILLE = 10
local Rendu = { }
Rendu.GRIS = {
  0xEE,
  0xBB,
  0x88,
  0x55,
  0x33
}
Rendu.TAILLE = TAILLE
Rendu.palier = function(h, hmax)
  if hmax == 0 then
    return 0
  end
  return floor(5 * h / (hmax + 1))
end
Rendu.bande = function(h)
  return floor(h / 2)
end
local encre
encre = function(nuit)
  return nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
end
local papier
papier = function(nuit)
  return nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
end
local couleur_trame
couleur_trame = function(p, nuit)
  local v = Rendu.GRIS[p + 1]
  if nuit then
    v = 0xFF - v
  end
  if Blitbuffer.Color8 then
    return Blitbuffer.Color8(v)
  else
    return v
  end
end
local contraste
contraste = function(p, nuit, seul)
  if seul then
    return Blitbuffer.COLOR_BLACK
  end
  local fonce = p <= 2
  if nuit then
    fonce = not fonce
  end
  if fonce then
    return encre(nuit)
  else
    return papier(nuit)
  end
end
Rendu.texte = function(bb, x, y, taille, texte, couleur)
  local taille_police = taille
  local ok_u, ui_common = pcall(require, "ui_common")
  if ok_u and ui_common and ui_common.taille_px_vers_police then
    taille_police = ui_common.taille_px_vers_police(taille)
  end
  local ok_f, Font = pcall(require, "ui/font")
  if not (ok_f) then
    return nil
  end
  local ok_r, RenderText = pcall(require, "ui/rendertext")
  if not (ok_r) then
    return nil
  end
  local face = Font:getFace("scfont", taille_police)
  RenderText:renderUtf8Text(bb, x, y + floor(taille * 0.85), face, texte, true, true, couleur)
  return true
end
Rendu._glyphes = { }
Rendu.glyphe = function(u, n, v_fond, fonce, nuit)
  local cle = u .. "|" .. tostring(n) .. "|" .. tostring(v_fond) .. "|" .. tostring(fonce) .. "|" .. tostring(nuit)
  local g = Rendu._glyphes[cle]
  if g then
    return g
  end
  local taille = max(6, floor(u * 0.26))
  local texte = tostring(n)
  local larg = max(4, floor(taille * 0.7 * #texte) + 2)
  local haut = taille + 2
  g = Blitbuffer.new(larg, haut)
  if Blitbuffer.Color8 then
    g:fill(Blitbuffer.Color8(v_fond))
  else
    g:fill(v_fond)
  end
  if fonce then
    Rendu.texte(g, 1, 1, taille, texte, encre(nuit))
  else
    Rendu.texte(g, 1, 1, taille, texte, papier(nuit))
  end
  Rendu._glyphes[cle] = g
  return g
end
Rendu._fond = nil
Rendu.constructions = 0
Rendu.reinitialiser = function()
  if Rendu._fond and Rendu._fond.bb and Rendu._fond.bb.free then
    Rendu._fond.bb:free()
  end
  Rendu._fond = nil
  Rendu._glyphes = { }
  Rendu.constructions = 0
  return nil
end
local hmax_de
hmax_de = function(jeu)
  local m = 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local h = jeu:hauteur(x, y)
      if h > m then
        m = h
      end
    end
  end
  return m
end
local cle_carte
cle_carte = function(jeu)
  local parts = { }
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      parts[#parts + 1] = tostring(jeu:hauteur(x, y))
    end
  end
  return concat(parts, ",")
end
local vers_ecran
vers_ecran = function(x, y, orient)
  if orient then
    return TAILLE + 1 - x, TAILLE + 1 - y
  else
    return x, y
  end
end
local epaisseur_courbe
epaisseur_courbe = function(haute)
  if haute % 2 == 0 then
    return 4
  else
    return 2
  end
end
Rendu.fond = function(bb, u, ctx, jeu, opts)
  opts = opts or { }
  local mode = opts.mode or "chiffres_relief"
  if not (mode == "chiffres" or mode == "relief" or mode == "chiffres_relief") then
    mode = "chiffres_relief"
  end
  local nuit = ctx.nuit and true or false
  local orient = ctx.orientation and true or false
  local cle = u .. "|" .. tostring(nuit) .. "|" .. tostring(orient) .. "|" .. mode .. "|" .. cle_carte(jeu)
  if Rendu._fond and Rendu._fond.cle == cle then
    return Rendu._fond.bb
  end
  Rendu.constructions = Rendu.constructions + 1
  if Rendu._fond and Rendu._fond.bb and Rendu._fond.bb.free then
    Rendu._fond.bb:free()
  end
  local fond = Blitbuffer.new(TAILLE * u, TAILLE * u)
  local hmax = hmax_de(jeu)
  local seul = mode == "chiffres"
  local trait = encre(nuit)
  local nuit_eff = nuit and not seul
  if seul then
    fond:fill(Blitbuffer.COLOR_WHITE)
  end
  local h_ecran
  h_ecran = function(ex, ey)
    local x, y = vers_ecran(ex, ey, orient)
    return jeu:hauteur(x, y)
  end
  for ey = 1, TAILLE do
    for ex = 1, TAILLE do
      local h = h_ecran(ex, ey)
      local px = (ex - 1) * u
      local py = (ey - 1) * u
      if seul then
        local g = Rendu.glyphe(u, h, 0xFF, true, false)
        fond:blitFrom(g, px + 1, py + 1)
      else
        fond:paintRect(px, py, u, u, couleur_trame(Rendu.palier(h, hmax), nuit))
      end
    end
  end
  if not (seul) then
    for ey = 1, TAILLE do
      for ex = 1, TAILLE do
        local b = Rendu.bande(h_ecran(ex, ey))
        local px = (ex - 1) * u
        local py = (ey - 1) * u
        local bh
        if ey == 1 then
          bh = 0
        else
          bh = Rendu.bande(h_ecran(ex, ey - 1))
        end
        if bh ~= b then
          fond:paintRect(px, py, u, epaisseur_courbe(max(b, bh)), trait)
        end
        local bg
        if ex == 1 then
          bg = 0
        else
          bg = Rendu.bande(h_ecran(ex - 1, ey))
        end
        if bg ~= b then
          fond:paintRect(px, py, epaisseur_courbe(max(b, bg)), u, trait)
        end
        if ey == TAILLE and b > 0 then
          local e = epaisseur_courbe(b)
          fond:paintRect(px, py + u - e, u, e, trait)
        end
        if ex == TAILLE and b > 0 then
          local e = epaisseur_courbe(b)
          fond:paintRect(px + u - e, py, e, u, trait)
        end
      end
    end
    if mode == "chiffres_relief" then
      for ey = 1, TAILLE do
        for ex = 1, TAILLE do
          local h = h_ecran(ex, ey)
          local p = Rendu.palier(h, hmax)
          local v = Rendu.GRIS[p + 1]
          if nuit then
            v = 0xFF - v
          end
          local fonce = p <= 2
          if nuit then
            fonce = not fonce
          end
          local g = Rendu.glyphe(u, h, v, fonce, nuit)
          fond:blitFrom(g, (ex - 1) * u + 7, (ey - 1) * u + 7)
        end
      end
    end
  end
  if seul then
    for i = 0, TAILLE do
      local gx = min(i * u, TAILLE * u - 1)
      fond:paintRect(gx, 0, 1, TAILLE * u, Blitbuffer.COLOR_BLACK)
      fond:paintRect(0, gx, TAILLE * u, 1, Blitbuffer.COLOR_BLACK)
    end
  end
  Rendu._fond = {
    cle = cle,
    bb = fond
  }
  return fond
end
local forme
forme = function(bb, cx, cy, r, type, coul, inverse)
  if inverse == nil then
    inverse = false
  end
  for dy = -r, r do
    local span = 0
    if type == "avant_garde" then
      span = r - abs(dy)
    elseif type == "sentinelle" then
      span = floor(r * (dy + r) / (2 * r))
    else
      local seuil = floor(-0.31 * r)
      local bas = floor(0.81 * r)
      if dy < seuil then
        span = floor(0.95 * r * (dy + r) / max(1, seuil + r))
      elseif dy <= bas then
        span = floor(0.95 * r - 0.36 * r * (dy - seuil) / max(1, bas - seuil))
      else
        span = floor(0.59 * r)
      end
    end
    if span >= 0 then
      local yy = inverse and cy - dy or cy + dy
      bb:paintRect(cx - span, yy, 2 * span + 1, 1, coul)
    end
  end
  return nil
end
local entree_x
entree_x = function(c)
  return c.x or c[1]
end
local entree_y
entree_y = function(c)
  return c.y or c[2]
end
Rendu.dessiner = function(bb, u, ctx, jeu, opts)
  opts = opts or { }
  local fond = Rendu.fond(bb, u, ctx, jeu, opts)
  bb:blitFrom(fond, 0, 0)
  local nuit = ctx.nuit and true or false
  local orient = ctx.orientation and true or false
  local mode = opts.mode or "chiffres_relief"
  local seul = mode == "chiffres"
  local trait = encre(nuit)
  local clair = papier(nuit)
  local hmax = hmax_de(jeu)
  local centre_x
  centre_x = function(ex)
    return floor((ex - 1) * u + u / 2)
  end
  local centre_y
  centre_y = function(ey)
    return floor((ey - 1) * u + u / 2)
  end
  if opts.selection then
    local sx, sy = vers_ecran(entree_x(opts.selection), entree_y(opts.selection), orient)
    local e = max(3, floor(u / 16))
    local m = 0
    local cadre
    cadre = function(r, ep, coul)
      local px = (sx - 1) * u + r
      local py = (sy - 1) * u + r
      local l = u - 2 * r
      bb:paintRect(px, py, l, ep, coul)
      bb:paintRect(px, py + l - ep, l, ep, coul)
      bb:paintRect(px, py, ep, l, coul)
      return bb:paintRect(px + l - ep, py, ep, l, coul)
    end
    cadre(m, e, trait)
    cadre(m + e, 2, clair)
  end
  local tourne = ctx.pieces_tournees and true or false
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = jeu:piece(x, y)
      if p then
        local ex, ey = vers_ecran(x, y, orient)
        local cx = centre_x(ex)
        local cy = centre_y(ey)
        local r = max(1, floor(0.30 * u))
        if p.camp == 1 then
          forme(bb, cx, cy, r + 4, p.type, clair, tourne)
          forme(bb, cx, cy, r + 2, p.type, trait, tourne)
          forme(bb, cx, cy, r, p.type, clair, tourne)
        else
          forme(bb, cx, cy, r + 4, p.type, trait, tourne)
          forme(bb, cx, cy, r + 2, p.type, clair, tourne)
          forme(bb, cx, cy, r, p.type, trait, tourne)
        end
      end
    end
  end
  if opts.dernier then
    local gris = Blitbuffer.COLOR_GRAY or Blitbuffer.COLOR_DARK_GRAY or Blitbuffer.COLOR_GRAY_8 or 0x888888
    local d = opts.dernier
    local x1 = d.x1 or d[1]
    local y1 = d.y1 or d[2]
    local x2 = d.x2 or d[3]
    local y2 = d.y2 or d[4]
    local _list_0 = {
      {
        x1,
        y1
      },
      {
        x2,
        y2
      }
    }
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      local ex, ey = vers_ecran(c[1], c[2], orient)
      local px = (ex - 1) * u
      local py = (ey - 1) * u
      local e = 2
      bb:paintRect(px, py, u, e, gris)
      bb:paintRect(px, py + u - e, u, e, gris)
      bb:paintRect(px, py, e, u, gris)
      bb:paintRect(px + u - e, py, e, u, gris)
    end
  end
  local rp = max(1, floor(u / 8))
  local reste_en
  reste_en = function(dx, dy, ex, ey, r, coul)
    if r then
      local t = max(6, floor(u * 0.20))
      return Rendu.texte(bb, (ex - 1) * u + u - t - 1, ey * u - t - 1, t, tostring(r), coul)
    end
  end
  if opts.dests then
    local _list_0 = opts.dests
    for _index_0 = 1, #_list_0 do
      local d = _list_0[_index_0]
      local dx = entree_x(d)
      local dy = entree_y(d)
      local ex, ey = vers_ecran(dx, dy, orient)
      local cx = centre_x(ex)
      local cy = centre_y(ey)
      local coul = contraste(Rendu.palier(jeu:hauteur(dx, dy), hmax), nuit, seul)
      local special = d.special or d[4]
      if special then
        for k = 0, rp do
          bb:paintRect(cx - rp + k, cy - k, 1, 1, coul)
          bb:paintRect(cx + rp - k, cy - k, 1, 1, coul)
          bb:paintRect(cx - rp + k, cy + k, 1, 1, coul)
          bb:paintRect(cx + rp - k, cy + k, 1, 1, coul)
        end
      else
        bb:paintCircle(cx, cy, rp, coul)
      end
      reste_en(dx, dy, ex, ey, d.reste or d[3], coul)
    end
  end
  if opts.attaques then
    local _list_0 = opts.attaques
    for _index_0 = 1, #_list_0 do
      local a = _list_0[_index_0]
      local ax = entree_x(a)
      local ay = entree_y(a)
      local ex, ey = vers_ecran(ax, ay, orient)
      local cx = centre_x(ex)
      local cy = centre_y(ey)
      local coul = contraste(Rendu.palier(jeu:hauteur(ax, ay), hmax), nuit, seul)
      bb:paintCircle(cx, cy, rp, coul, 1)
      reste_en(ax, ay, ex, ey, a.reste or a[3], coul)
    end
  end
  if opts.sorties and #opts.sorties > 0 then
    local camp = opts.camp_sortie or 1
    local ys = camp == 1 and 1 or TAILLE
    local _list_0 = opts.sorties
    for _index_0 = 1, #_list_0 do
      local col = _list_0[_index_0]
      local ex, ey = vers_ecran(col, ys, orient)
      local cx = centre_x(ex)
      local cy = centre_y(ey)
      local m = max(1, floor(u / 24))
      for k = 0, 2 do
        local larg = 0
        local y0 = 0
        if camp == 1 then
          larg = (2 * k + 1) * m
          y0 = cy - m - k * 2 * m
        else
          larg = (5 - 2 * k) * m
          y0 = cy + k * 2 * m
        end
        bb:paintRect(floor(cx - larg / 2), y0, larg, m, trait)
      end
    end
  end
  return true
end
return Rendu

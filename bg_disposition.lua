local floor, min, max
do
  local _obj_0 = math
  floor, min, max = _obj_0.floor, _obj_0.min, _obj_0.max
end
local Disposition = { }
Disposition.defauts = {
  marge = 8,
  colonnes = 8,
  lignes = 8,
  nb_boutons = 4,
  taille_min_icone = 40,
  taille_max_icone = 64
}
local plateau_rect
plateau_rect = function(opts, u)
  return {
    x = opts.marge,
    y = opts.marge,
    w = opts.colonnes * u,
    h = opts.lignes * u,
    u = u
  }
end
local bandes
bandes = function(opts, pr)
  local droite_ok = opts.ecran_w - (pr.x + pr.w) - opts.marge
  local bas_ok = opts.ecran_h - (pr.y + pr.h) - opts.marge
  local bande_bas = {
    x = opts.marge,
    y = pr.y + pr.h,
    w = opts.ecran_w - 2 * opts.marge,
    h = max(0, bas_ok),
    a = (opts.ecran_w - 2 * opts.marge) * max(0, bas_ok),
    orientation = "ligne"
  }
  local bande_droite = {
    x = pr.x + pr.w,
    y = opts.marge,
    w = max(0, droite_ok),
    h = opts.ecran_h - 2 * opts.marge,
    a = max(0, droite_ok) * (opts.ecran_h - 2 * opts.marge),
    orientation = "colonne"
  }
  if bande_bas.a >= bande_droite.a then
    return bande_bas, "ligne"
  else
    return bande_droite, "colonne"
  end
end
local grille
grille = function(opts, bande, orient)
  local tmin = opts.taille_min_icone
  local tmax = opts.taille_max_icone
  local n = opts.nb_boutons
  if orient == "ligne" then
    local cols_max = max(1, floor(bande.w / tmin))
    local cols = min(n, cols_max)
    local lignes = math.ceil(n / cols_max)
    if bande.w < tmin or lignes * tmin > bande.h then
      return {
        fits = false
      }
    else
      local brut = max(tmin, min(floor(bande.w / cols), floor(bande.h / lignes)))
      local icone = max(tmin, min(tmax, brut))
      return {
        fits = true,
        cols = cols,
        lignes = lignes,
        icone = icone
      }
    end
  else
    local lignes_max = max(1, floor(bande.h / tmin))
    local lignes = min(n, lignes_max)
    local cols = math.ceil(n / lignes_max)
    if bande.h < tmin or cols * tmin > bande.w then
      return {
        fits = false
      }
    else
      local brut = max(tmin, min(floor(bande.h / lignes), floor(bande.w / cols)))
      local icone = max(tmin, min(tmax, brut))
      return {
        fits = true,
        cols = cols,
        lignes = lignes,
        icone = icone
      }
    end
  end
end
local mise_en_page
mise_en_page = function(opts, u)
  local pr = plateau_rect(opts, u)
  local bande, orient = bandes(opts, pr)
  local g = grille(opts, bande, orient)
  if g.fits then
    return {
      pr = pr,
      bande = bande,
      orient = orient,
      cols = g.cols,
      lignes = g.lignes,
      icone = g.icone
    }
  else
    return nil
  end
end
local fusion
fusion = function(a, b)
  local r = { }
  for k, v in pairs(a) do
    r[k] = v
  end
  for k, v in pairs(b) do
    r[k] = v
  end
  return r
end
Disposition.calculer = function(opts)
  if opts == nil then
    opts = { }
  end
  opts = fusion(Disposition.defauts, opts)
  local m = opts.marge
  local u = floor(min((opts.ecran_w - 2 * m) / opts.colonnes, (opts.ecran_h - 2 * m) / opts.lignes))
  u = max(1, u)
  local mp = mise_en_page(opts, u)
  local reduit = false
  if not mp then
    local u2 = u - 1
    while u2 > 0 do
      mp = mise_en_page(opts, u2)
      if mp then
        break
      end
      u2 = u2 - 1
    end
    reduit = true
    mp = mp or mise_en_page(opts, u)
  end
  local bp = mp.pr
  local plateau = {
    x = bp.x,
    y = bp.y,
    w = bp.w,
    h = bp.h,
    u = bp.u
  }
  local orient = mp.orient
  local icone = mp.icone
  local cols, lignes = mp.cols, mp.lignes
  local bande = mp.bande
  local barre, texte = nil, nil
  if orient == "ligne" then
    barre = {
      x = bande.x,
      y = bande.y + bande.h - lignes * icone,
      w = cols * icone,
      h = lignes * icone,
      orientation = "ligne",
      cols = cols,
      lignes = lignes,
      icone = icone
    }
    texte = {
      x = bande.x,
      y = bande.y,
      w = bande.w,
      h = max(0, bande.h - lignes * icone)
    }
  else
    barre = {
      x = bande.x + bande.w - cols * icone,
      y = bande.y,
      w = cols * icone,
      h = lignes * icone,
      orientation = "colonne",
      cols = cols,
      lignes = lignes,
      icone = icone
    }
    local tx = bande.x + m
    local ty = bande.y
    texte = {
      x = tx,
      y = ty,
      w = max(0, bande.w - cols * icone - 2 * m),
      h = bande.h
    }
  end
  return {
    plateau = plateau,
    barre = barre,
    texte = texte,
    reduit = reduit,
    marge = m
  }
end
Disposition.bouton_rect = function(dispos, i)
  local b = dispos.barre
  local icone = b.icone
  local c, r = nil, nil
  if b.orientation == "ligne" then
    c = (i - 1) % b.cols
    r = floor((i - 1) / b.cols)
  else
    c = floor((i - 1) / b.lignes)
    r = (i - 1) % b.lignes
  end
  return {
    x = b.x + c * icone,
    y = b.y + r * icone,
    w = icone,
    h = icone
  }
end
return {
  Disposition = Disposition
}

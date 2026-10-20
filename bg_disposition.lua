local floor, min, max, ceil
do
  local _obj_0 = math
  floor, min, max, ceil = _obj_0.floor, _obj_0.min, _obj_0.max, _obj_0.ceil
end
local Disposition = { }
Disposition.defauts = {
  marge = 8,
  colonnes = 8,
  lignes = 8,
  nb_boutons = 4,
  taille_min_icone = 40,
  taille_max_icone = 64,
  texte_min_h = 0,
  texte_min_w = 0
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
local cote_a_cote
cote_a_cote = function(opts, bande, orient, g)
  local m = opts.marge
  if orient == "ligne" then
    local barre = {
      x = bande.x,
      y = bande.y + bande.h - g.lignes * g.icone,
      w = g.cols * g.icone,
      h = g.lignes * g.icone,
      orientation = "ligne",
      cols = g.cols,
      lignes = g.lignes,
      icone = g.icone,
      mode = "cote"
    }
    return {
      barre = barre,
      texte = {
        x = bande.x,
        y = bande.y,
        w = bande.w,
        h = max(0, bande.h - g.lignes * g.icone)
      }
    }
  end
  local barre = {
    x = bande.x + bande.w - g.cols * g.icone,
    y = bande.y,
    w = g.cols * g.icone,
    h = g.lignes * g.icone,
    orientation = "colonne",
    cols = g.cols,
    lignes = g.lignes,
    icone = g.icone,
    mode = "cote"
  }
  return {
    barre = barre,
    texte = {
      x = bande.x + m,
      y = bande.y,
      w = max(0, bande.w - g.cols * g.icone - 2 * m),
      h = bande.h
    }
  }
end
local texte_suffisant
texte_suffisant = function(opts, texte)
  return texte.w >= opts.texte_min_w and texte.h >= opts.texte_min_h
end
local superpose_colonne
superpose_colonne = function(opts, bande)
  local tmin, tmax, n = opts.taille_min_icone, opts.taille_max_icone, opts.nb_boutons
  if bande.w < opts.texte_min_w then
    return nil
  end
  local dispo_h = bande.h - min(bande.h, opts.texte_min_h)
  local meilleur = nil
  for k = 1, n do
    local lignes = ceil(n / k)
    local naturelle = min(floor(bande.w / k), floor(dispo_h / lignes))
    if naturelle >= tmin then
      local icone = max(tmin, min(tmax, naturelle))
      if not meilleur or icone >= meilleur.icone then
        meilleur = {
          cols = k,
          lignes = lignes,
          icone = icone
        }
      end
    end
  end
  if not meilleur then
    return nil
  end
  local w = meilleur.cols * meilleur.icone
  local h = meilleur.lignes * meilleur.icone
  local barre = {
    x = bande.x + bande.w - w,
    y = bande.y + bande.h - h,
    w = w,
    h = h,
    orientation = "ligne",
    cols = meilleur.cols,
    lignes = meilleur.lignes,
    icone = meilleur.icone,
    mode = "superpose"
  }
  return {
    barre = barre,
    texte = {
      x = bande.x,
      y = bande.y,
      w = bande.w,
      h = bande.h - h
    }
  }
end
local superpose_ligne
superpose_ligne = function(opts, bande)
  local tmin, tmax, n = opts.taille_min_icone, opts.taille_max_icone, opts.nb_boutons
  if bande.h < opts.texte_min_h then
    return nil
  end
  local dispo_w = bande.w - min(bande.w, opts.texte_min_w)
  local meilleur = nil
  for lignes = 1, n do
    local cols = ceil(n / lignes)
    local naturelle = min(floor(dispo_w / cols), floor(bande.h / lignes))
    if naturelle >= tmin then
      local icone = max(tmin, min(tmax, naturelle))
      if not meilleur or icone >= meilleur.icone then
        meilleur = {
          cols = cols,
          lignes = lignes,
          icone = icone
        }
      end
    end
  end
  if not meilleur then
    return nil
  end
  local w = meilleur.cols * meilleur.icone
  local h = meilleur.lignes * meilleur.icone
  local barre = {
    x = bande.x + bande.w - w,
    y = bande.y + bande.h - h,
    w = w,
    h = h,
    orientation = "ligne",
    cols = meilleur.cols,
    lignes = meilleur.lignes,
    icone = meilleur.icone,
    mode = "superpose"
  }
  return {
    barre = barre,
    texte = {
      x = bande.x,
      y = bande.y,
      w = bande.w - w,
      h = bande.h
    }
  }
end
local mise_en_page
mise_en_page = function(opts, u)
  local pr = plateau_rect(opts, u)
  local bande, orient = bandes(opts, pr)
  local meilleur = nil
  local g = grille(opts, bande, orient)
  if g.fits then
    local c = cote_a_cote(opts, bande, orient, g)
    if texte_suffisant(opts, c.texte) then
      meilleur = c
    end
  end
  if opts.texte_min_h > 0 or opts.texte_min_w > 0 then
    local s
    if orient == "colonne" then
      s = superpose_colonne(opts, bande)
    else
      s = superpose_ligne(opts, bande)
    end
    if s and texte_suffisant(opts, s.texte) and (not meilleur or s.barre.icone > meilleur.barre.icone) then
      meilleur = s
    end
  end
  if meilleur then
    return {
      pr = pr,
      bande = bande,
      orient = orient,
      barre = meilleur.barre,
      texte = meilleur.texte
    }
  else
    return nil
  end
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
  if not mp then
    local u2 = u - 1
    while u2 > 0 do
      mp = mise_en_page(opts, u2)
      if mp then
        break
      end
      u2 = u2 - 1
    end
    mp = mp or mise_en_page(fusion(opts, {
      texte_min_h = 0,
      texte_min_w = 0
    }), u)
  end
  local reduit = mp.pr.u < u
  local bp = mp.pr
  local plateau = {
    x = bp.x,
    y = bp.y,
    w = bp.w,
    h = bp.h,
    u = bp.u
  }
  return {
    plateau = plateau,
    barre = mp.barre,
    texte = mp.texte,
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

local tobit, bxor, lshift, rshift
do
  local _obj_0 = require("bit")
  tobit, bxor, lshift, rshift = _obj_0.tobit, _obj_0.bxor, _obj_0.lshift, _obj_0.rshift
end
local floor, abs, min, max
do
  local _obj_0 = math
  floor, abs, min, max = _obj_0.floor, _obj_0.abs, _obj_0.min, _obj_0.max
end
local concat
concat = table.concat
local TAILLE = 10
local HAUTEUR_MAX = 16
local MODES_CONCRETS = {
  "plaines",
  "vallees",
  "montagnes"
}
local CHIFFRES = {
  "0",
  "1",
  "2",
  "3",
  "4",
  "5",
  "6",
  "7",
  "8",
  "9",
  "a",
  "b",
  "c",
  "d",
  "e",
  "f",
  "g"
}
local VALEURS = { }
for i = 0, 16 do
  VALEURS[CHIFFRES[i + 1]] = i
end
local TOLERANCE_C = 0.07
local TOLERANCE_S = 2
local ESSAIS_MAX = 50
local PARAMS = {
  plaines = {
    K = 6.0,
    p = 2.0,
    ar = 0.10,
    creux = true,
    g = 3,
    cible = -0.5,
    jitter = 0.8
  },
  vallees = {
    K = 16.0,
    p = 1.0,
    ar = 0.45,
    creux = true,
    g = 5,
    cible = -2.0,
    jitter = 1.0
  },
  montagnes = {
    K = 15.0,
    p = 1.0,
    ar = 0.55,
    creux = false,
    g = 6,
    cible = 3.0,
    jitter = 1.0
  }
}
local VOISINS = { }
for i = 1, 100 do
  local sy = floor((i - 1) / 10) + 1
  local sx = (i - 1) % 10 + 1
  local v = { }
  if sx > 1 then
    v[#v + 1] = i - 1
  end
  if sx < TAILLE then
    v[#v + 1] = i + 1
  end
  if sy > 1 then
    v[#v + 1] = i - 10
  end
  if sy < TAILLE then
    v[#v + 1] = i + 10
  end
  VOISINS[i] = v
end
local hachage32
hachage32 = function(x)
  local h = tobit(x)
  local t = lshift(h, 10)
  h = tobit((h + t))
  t = rshift(h, 6)
  h = bxor(h, t)
  t = lshift(h, 3)
  h = tobit((h + t))
  t = rshift(h, 11)
  h = bxor(h, t)
  t = lshift(h, 15)
  h = tobit((h + t))
  local u = h
  if u < 0 then
    u = u + 4294967296
  end
  return u
end
local sous_graine
sous_graine = function(graine, essai)
  return hachage32((graine + essai * 2654435761))
end
local unitaire
unitaire = function(n)
  return hachage32(n) / 4294967296
end
local controle
controle = function(graine, i, j)
  return unitaire((graine + i * 73856093 + j * 19349663))
end
local bruit
bruit = function(graine, x, y, g)
  local u = (x - 1) * g / (TAILLE - 1)
  local v = (y - 1) * g / (TAILLE - 1)
  local i = floor(u)
  local j = floor(v)
  local fu = u - i
  local fv = v - j
  local su = fu * fu * (3 - 2 * fu)
  local sv = fv * fv * (3 - 2 * fv)
  local c00 = controle(graine, i, j)
  local c10 = controle(graine, i + 1, j)
  local c01 = controle(graine, i, j + 1)
  local c11 = controle(graine, i + 1, j + 1)
  local a = c00 + (c10 - c00) * su
  local b = c01 + (c11 - c01) * su
  return a + (b - a) * sv
end
local radial
radial = function(x, y)
  local dx = abs((x - 5.5))
  local dy = abs((y - 5.5))
  local d = max(dx, dy) / 4.5
  if d > 1 then
    d = 1
  end
  return 1 - d
end
local PROFIL = { }
for i = 1, 100 do
  local sy = floor((i - 1) / 10) + 1
  local sx = (i - 1) % 10 + 1
  local r = radial(sx, sy)
  PROFIL[i] = r * r
end
local MOYENNE_PROFIL = 0
for y = 4, 7 do
  for x = 4, 7 do
    MOYENNE_PROFIL = MOYENNE_PROFIL + PROFIL[(y - 1) * TAILLE + x]
  end
end
MOYENNE_PROFIL = MOYENNE_PROFIL / 16
local contraste
contraste = function(H)
  local centre = 0
  for y = 4, 7 do
    for x = 4, 7 do
      centre = centre + H[y][x]
    end
  end
  local bord = 0
  local nb = 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      if x == 1 or x == TAILLE or y == 1 or y == TAILLE then
        bord = bord + H[y][x]
        nb = nb + 1
      end
    end
  end
  return centre / 16 - bord / nb
end
local lisser_flottant
lisser_flottant = function(h)
  for passe = 1, 200 do
    local modifie = false
    for y = 1, TAILLE do
      for x = 1, TAILLE do
        if x < TAILLE then
          local d = h[y][x + 1] - h[y][x]
          if d > 2 then
            local _update_0, _update_1 = y, x + 1
            h[_update_0][_update_1] = h[_update_0][_update_1] - (d - 2)
            modifie = true
          elseif d < -2 then
            local _update_0, _update_1 = y, x
            h[_update_0][_update_1] = h[_update_0][_update_1] - (-d - 2)
            modifie = true
          end
        end
        if y < TAILLE then
          local d = h[y + 1][x] - h[y][x]
          if d > 2 then
            local _update_0, _update_1 = y + 1, x
            h[_update_0][_update_1] = h[_update_0][_update_1] - (d - 2)
            modifie = true
          elseif d < -2 then
            local _update_0, _update_1 = y, x
            h[_update_0][_update_1] = h[_update_0][_update_1] - (-d - 2)
            modifie = true
          end
        end
      end
    end
    if not (modifie) then
      break
    end
  end
  return h
end
local lisser
lisser = function(h)
  local modifie = true
  while modifie do
    modifie = false
    for y = 1, TAILLE do
      for x = 1, TAILLE do
        if x < TAILLE then
          local d = h[y][x + 1] - h[y][x]
          if d > 2 then
            local _update_0, _update_1 = y, x + 1
            h[_update_0][_update_1] = h[_update_0][_update_1] - 1
            modifie = true
          elseif d < -2 then
            local _update_0, _update_1 = y, x
            h[_update_0][_update_1] = h[_update_0][_update_1] - 1
            modifie = true
          end
        end
        if y < TAILLE then
          local d = h[y + 1][x] - h[y][x]
          if d > 2 then
            local _update_0, _update_1 = y + 1, x
            h[_update_0][_update_1] = h[_update_0][_update_1] - 1
            modifie = true
          elseif d < -2 then
            local _update_0, _update_1 = y, x
            h[_update_0][_update_1] = h[_update_0][_update_1] - 1
            modifie = true
          end
        end
      end
    end
  end
  return h
end
local decaler
decaler = function(h)
  local hmin = 1e18
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      if h[y][x] < hmin then
        hmin = h[y][x]
      end
    end
  end
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local v = h[y][x] - hmin
      if v > HAUTEUR_MAX then
        v = HAUTEUR_MAX
      end
      h[y][x] = v
    end
  end
  return h
end
local construire
construire = function(mode, graine)
  local par = PARAMS[mode]
  local champ = { }
  local nmin = 1e18
  local nmax = -1e18
  for y = 1, TAILLE do
    champ[y] = { }
    for x = 1, TAILLE do
      local v = bruit(graine, x, y, par.g)
      champ[y][x] = v
      if v < nmin then
        nmin = v
      end
      if v > nmax then
        nmax = v
      end
    end
  end
  local ecart = nmax - nmin
  if ecart < 1e-9 then
    ecart = 1
  end
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      champ[y][x] = (champ[y][x] - nmin) / ecart
    end
  end
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local r = radial(x, y)
      local base
      if par.creux then
        base = 1 - r
      else
        base = r
      end
      champ[y][x] = (1 - par.ar) * champ[y][x] + par.ar * base
    end
  end
  local H = { }
  for y = 1, TAILLE do
    H[y] = { }
    for x = 1, TAILLE do
      H[y][x] = par.K * (champ[y][x] ^ par.p)
    end
  end
  local tirage = unitaire((sous_graine(graine, 7717)))
  local cible = par.cible + (tirage * 2 - 1) * par.jitter
  for tour = 1, 2 do
    ecart = cible - contraste(H)
    local delta = ecart / MOYENNE_PROFIL
    if abs(ecart) < 0.05 then
      break
    end
    for y = 1, TAILLE do
      for x = 1, TAILLE do
        local _update_0, _update_1 = y, x
        H[_update_0][_update_1] = H[_update_0][_update_1] + (delta * PROFIL[(y - 1) * TAILLE + x])
        if H[y][x] < 0 then
          H[y][x] = 0
        end
      end
    end
  end
  lisser_flottant(H)
  local h = { }
  for y = 1, TAILLE do
    h[y] = { }
    for x = 1, TAILLE do
      h[y][x] = floor((H[y][x] + 0.5))
    end
  end
  lisser(h)
  decaler(h)
  return h
end
local plate
plate = function()
  local h = { }
  for y = 1, TAILLE do
    h[y] = { }
    for x = 1, TAILLE do
      h[y][x] = 0
    end
  end
  return h
end
local everest
everest = function()
  local h = { }
  for y = 1, TAILLE do
    h[y] = { }
    local r = y - 1
    for x = 1, TAILLE do
      local c = x - 1
      h[y][x] = 2 * (min(r, 9 - r) + min(c, 9 - c))
    end
  end
  return h
end
local mariana
mariana = function()
  local h = everest()
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      h[y][x] = HAUTEUR_MAX - h[y][x]
    end
  end
  return h
end
local dijkstra
dijkstra = function(plate, sources)
  local infini = 1e9
  local dist = { }
  for i = 1, 100 do
    dist[i] = infini
  end
  local seaux = { }
  for _index_0 = 1, #sources do
    local s = sources[_index_0]
    dist[s] = 0
    local f = seaux[0]
    if not (f) then
      f = { }
      seaux[0] = f
    end
    f[#f + 1] = s
  end
  local d = 0
  while d <= 200 do
    local f = seaux[d]
    if f then
      while #f > 0 do
        local s = table.remove(f)
        local pv = plate[s]
        local _list_0 = VOISINS[s]
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          local nd = d + abs(plate[v] - pv) + 1
          if nd < dist[v] then
            dist[v] = nd
            local ff = seaux[nd]
            if not (ff) then
              ff = { }
              seaux[nd] = ff
            end
            ff[#ff + 1] = v
          end
        end
      end
    end
    d = d + 1
  end
  return dist
end
local aplatir
aplatir = function(h)
  local p = { }
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      p[(y - 1) * TAILLE + x] = h[y][x]
    end
  end
  return p
end
local equite
equite = function(h)
  local p = aplatir(h)
  local sources1 = { }
  local sources2 = { }
  for x = 1, TAILLE do
    sources1[#sources1 + 1] = x
    sources2[#sources2 + 1] = (TAILLE - 1) * TAILLE + x
  end
  local d1 = dijkstra(p, sources1)
  local d2 = dijkstra(p, sources2)
  local C1 = 0
  local C2 = 0
  for x = 3, 8 do
    C1 = C1 + (d1[(TAILLE - 1) * TAILLE + x] + 1)
    C2 = C2 + (d2[x] + 1)
  end
  local S1 = min(d1[(TAILLE - 1) * TAILLE + 3], d1[(TAILLE - 1) * TAILLE + 8]) + 1
  local S2 = min(d2[3], d2[8]) + 1
  return C1, C2, S1, S2
end
local est_equitable
est_equitable = function(h)
  local C1, C2, S1, S2 = equite(h)
  local ecart = abs(C1 - C2)
  local plus = max(C1, C2)
  if ecart > TOLERANCE_C * plus then
    return false
  end
  if abs(S1 - S2) > TOLERANCE_S then
    return false
  end
  return true
end
local desequilibre
desequilibre = function(h)
  local C1, C2, S1, S2 = equite(h)
  local plus = max(C1, C2)
  local dC = abs(C1 - C2)
  if plus > 0 then
    dC = dC / plus
  end
  local dS = abs(S1 - S2)
  return dC / TOLERANCE_C + dS / TOLERANCE_S
end
local generer_terrain
generer_terrain = function(mode, graine)
  local meilleure = nil
  local meilleur_score = 1e18
  local meilleure_equitable = false
  for essai = 0, ESSAIS_MAX - 1 do
    local g = sous_graine(graine, essai)
    local h = construire(mode, g)
    local score = desequilibre(h)
    if not meilleure or score < meilleur_score then
      meilleure = h
      meilleur_score = score
      meilleure_equitable = score <= 2 and est_equitable(h)
    end
    if meilleure_equitable and meilleur_score <= 0.6 then
      break
    end
  end
  return meilleure
end
local mode_aleatoire
mode_aleatoire = function(graine)
  local idx = floor(unitaire(graine) * #MODES_CONCRETS) + 1
  return MODES_CONCRETS[idx]
end
local generer
generer = function(mode, graine)
  mode = mode or "aleatoire"
  graine = graine or os.time()
  local mode_resolu = mode
  if mode == "aleatoire" then
    mode_resolu = mode_aleatoire(graine)
  end
  if mode_resolu == "plat" then
    return plate(), mode_resolu
  end
  if mode_resolu == "everest" then
    return everest(), mode_resolu
  end
  if mode_resolu == "mariana" then
    return mariana(), mode_resolu
  end
  local h = generer_terrain(mode_resolu, graine)
  return h, mode_resolu
end
local stats
stats = function(h)
  local hmax = 0
  local plat = 0
  local pente2 = 0
  local aretes = 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      if h[y][x] > hmax then
        hmax = h[y][x]
      end
      if x < TAILLE then
        local d = abs(h[y][x + 1] - h[y][x])
        aretes = aretes + 1
        if d == 0 then
          plat = plat + 1
        end
        if d == 2 then
          pente2 = pente2 + 1
        end
      end
      if y < TAILLE then
        local d = abs(h[y + 1][x] - h[y][x])
        aretes = aretes + 1
        if d == 0 then
          plat = plat + 1
        end
        if d == 2 then
          pente2 = pente2 + 1
        end
      end
    end
  end
  local centre = 0
  local nc = 0
  for y = 4, 7 do
    for x = 4, 7 do
      centre = centre + h[y][x]
      nc = nc + 1
    end
  end
  local bord = 0
  local nb = 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      if x == 1 or x == TAILLE or y == 1 or y == TAILLE then
        bord = bord + h[y][x]
        nb = nb + 1
      end
    end
  end
  return {
    max = hmax,
    plat = plat / aretes,
    pente2 = pente2 / aretes,
    centre_bord = centre / nc - bord / nb
  }
end
local vers_texte
vers_texte = function(h)
  local lignes = { }
  for y = 1, TAILLE do
    local l = { }
    for x = 1, TAILLE do
      l[x] = CHIFFRES[h[y][x] + 1]
    end
    lignes[y] = concat(l)
  end
  return concat(lignes, "\n")
end
local depuis_texte
depuis_texte = function(s)
  if not (s and s ~= "") then
    return nil, "texte de hauteurs vide"
  end
  local propre = s:gsub("\r", "")
  local lignes = { }
  for l in (propre .. "\n"):gmatch("(.-)\n") do
    lignes[#lignes + 1] = l
  end
  if #lignes > 1 and lignes[#lignes] == "" then
    table.remove(lignes)
  end
  if #lignes == 1 then
    if #lignes[1] ~= 100 then
      return nil, "longueur invalide : " .. tostring(#lignes[1]) .. " caractères (attendu 100)"
    end
    local plat = lignes[1]
    lignes = { }
    for i = 1, 100 do
      lignes[i] = plat:sub((i - 1) * 10 + 1, i * 10)
    end
  elseif #lignes ~= TAILLE then
    return nil, "nombre de lignes invalide : " .. tostring(#lignes) .. " (attendu 10)"
  end
  for i = 1, TAILLE do
    if #lignes[i] ~= TAILLE then
      return nil, "ligne " .. tostring(i) .. " invalide : " .. tostring(#lignes[i]) .. " caractères (attendu 10)"
    end
  end
  local h = { }
  for y = 1, TAILLE do
    h[y] = { }
    for x = 1, TAILLE do
      local c = lignes[y]:sub(x, x)
      local v = VALEURS[c]
      if not (v) then
        return nil, "caractère invalide : « " .. tostring(c) .. " » (ligne " .. tostring(y) .. ", case " .. tostring(x) .. ")"
      end
      h[y][x] = v
    end
  end
  return h
end
return {
  generer = generer,
  equite = equite,
  est_equitable = est_equitable,
  stats = stats,
  vers_texte = vers_texte,
  depuis_texte = depuis_texte
}

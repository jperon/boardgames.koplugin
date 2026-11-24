local abs, floor
do
  local _obj_0 = math
  abs, floor = _obj_0.abs, _obj_0.floor
end
local concat
concat = table.concat
local bxor
bxor = require("bit").bxor
local Recherche = require("bg_search")
local Notation = require("bg_notation")
local Terrain = require("bg_traversal_terrain")
local Zobrist = require("zobrist")
local Traversal = { }
Traversal.__index = Traversal
local TAILLE = 10
local MOUVEMENT = {
  explorateur = 5,
  avant_garde = 4,
  sentinelle = 3
}
local FORCE = {
  explorateur = 1,
  avant_garde = 2,
  sentinelle = 3
}
local DISPOSITION = {
  "sentinelle",
  "avant_garde",
  "explorateur",
  "explorateur",
  "avant_garde",
  "sentinelle"
}
local RANGEE_DEPART = {
  [1] = 10,
  [2] = 1
}
local RANGEE_SORTIE = {
  [1] = 1,
  [2] = 10
}
local SORTIE_VIRTUELLE = {
  [1] = 0,
  [2] = 11
}
local DIRS = {
  {
    1,
    0
  },
  {
    -1,
    0
  },
  {
    0,
    1
  },
  {
    0,
    -1
  }
}
local DIAGONALES = {
  {
    1,
    1
  },
  {
    1,
    -1
  },
  {
    -1,
    1
  },
  {
    -1,
    -1
  }
}
local SAUTS = {
  {
    2,
    0
  },
  {
    -2,
    0
  },
  {
    0,
    2
  },
  {
    0,
    -2
  }
}
local INF = 1e9
local PLAT = TAILLE * TAILLE
local VOISINS = { }
local XS = { }
local YS = { }
local RP1 = { }
local RP2 = { }
for y = 1, TAILLE do
  for x = 1, TAILLE do
    local i = (y - 1) * TAILLE + x
    local g = i - 1
    if x == 1 then
      g = 0
    end
    local d = i + 1
    if x == TAILLE then
      d = 0
    end
    local h = i - TAILLE
    if y == 1 then
      h = 0
    end
    local b = i + TAILLE
    if y == TAILLE then
      b = 0
    end
    VOISINS[i] = {
      g,
      d,
      h,
      b
    }
    XS[i] = x
    YS[i] = y
    RP1[i] = y - 1
    RP2[i] = TAILLE - y
  end
end
local MAT = Recherche.MAT
local INDICE_TYPE = {
  explorateur = 1,
  avant_garde = 2,
  sentinelle = 3
}
local ZPIECE = Zobrist.table(100, 6)
local ZTRAIT = Zobrist.table(2, 1)
local ZSORTIE = Zobrist.table(6, 2)
local xor_piece
xor_piece = function(jeu, i_case, i_type)
  local k = ZPIECE[i_case][i_type]
  jeu.h1 = bxor(jeu.h1, k[1])
  jeu.h2 = bxor(jeu.h2, k[2])
  return nil
end
local xor_sortie
xor_sortie = function(jeu, i_type, rang)
  if rang <= 2 then
    local k = ZSORTIE[i_type][rang]
    jeu.h1 = bxor(jeu.h1, k[1])
    jeu.h2 = bxor(jeu.h2, k[2])
  end
  return nil
end
local xor_trait
xor_trait = function(jeu, trait)
  local k = ZTRAIT[trait][1]
  jeu.h1 = bxor(jeu.h1, k[1])
  jeu.h2 = bxor(jeu.h2, k[2])
  return nil
end
local remplir
remplir = function(t, v)
  for i = 1, TAILLE * TAILLE do
    t[i] = v
  end
  return t
end
local dans
dans = function(x, y)
  return x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE
end
local cout_pas
cout_pas = function(h1, h2)
  return abs(h1 - h2) + 1
end
local nouveau
nouveau = function(hauteurs, joueur)
  local jeu = {
    hauteurs = hauteurs,
    plateau = { },
    trait = joueur or 1,
    scores = {
      0,
      0
    },
    liste_sorties = { },
    fin_partie = nil,
    nb_coups = 0,
    pile = { },
    compteur = 0,
    journal = { },
    joueur_initial = joueur or 1,
    mode = nil,
    graine = nil,
    historique = { },
    h1 = 0,
    h2 = 0,
    n_sorties = {
      0,
      0,
      0,
      0,
      0,
      0
    },
    coups_cache = nil,
    b_dist = remplir({ }, INF),
    b_ennemi = remplir({ }, INF),
    b_touched = { },
    b_touched_n = 0,
    b_seaux = { },
    p_plat = { },
    h_plat = remplir({ }, 0)
  }
  for y = 1, TAILLE do
    local ligne = { }
    for x = 1, TAILLE do
      ligne[x] = nil
      jeu.h_plat[(y - 1) * TAILLE + x] = hauteurs[y][x]
    end
    jeu.plateau[y] = ligne
  end
  setmetatable(jeu, Traversal)
  xor_trait(jeu, jeu.trait)
  jeu.historique[1] = jeu:cle_position()
  return jeu
end
Traversal.depuis_hauteurs = function(hauteurs, joueur)
  if joueur == nil then
    joueur = 1
  end
  local jeu = nouveau(hauteurs, joueur)
  local _list_0 = {
    1,
    2
  }
  for _index_0 = 1, #_list_0 do
    local camp = _list_0[_index_0]
    local sy = RANGEE_DEPART[camp]
    for i, col in ipairs({
      3,
      4,
      5,
      6,
      7,
      8
    }) do
      jeu:poser(col, sy, DISPOSITION[i], camp)
    end
  end
  return jeu
end
Traversal.vide = function(hauteurs, joueur)
  if joueur == nil then
    joueur = 1
  end
  return nouveau(hauteurs, joueur)
end
Traversal.commencer = function(opts)
  opts = opts or { }
  local mode = opts.mode or "aleatoire"
  local graine = opts.graine or os.time()
  local hauteurs, mode_resolu = Terrain.generer(mode, graine)
  local jeu = Traversal.depuis_hauteurs(hauteurs, opts.joueur or 1)
  jeu.mode = mode_resolu
  jeu.graine = graine
  return jeu
end
Traversal.poser = function(self, x, y, type, camp)
  self.compteur = self.compteur + 1
  local piece = {
    type = type,
    camp = camp,
    id = self.compteur
  }
  self.plateau[y][x] = piece
  local i = (y - 1) * TAILLE + x
  self.p_plat[i] = piece
  xor_piece(self, i, (camp - 1) * 3 + INDICE_TYPE[type])
  self.coups_cache = nil
  if #self.pile == 0 then
    if #self.historique == 0 then
      self.historique[1] = self:cle_position()
    else
      self.historique[#self.historique] = self:cle_position()
    end
  end
  return nil
end
Traversal.cle_position = function(self)
  return tostring(self.h1) .. ":" .. tostring(self.h2)
end
Traversal.avancee = function(self, camp)
  local d_min = 99
  local f_max = 0
  local pp = self.p_plat
  for i = 1, PLAT do
    local p = pp[i]
    if p and p.camp == camp then
      local d = RP2[i]
      if camp == 1 then
        d = RP1[i]
      end
      local f = FORCE[p.type]
      if d < d_min or (d == d_min and f > f_max) then
        d_min = d
        f_max = f
      end
    end
  end
  return d_min, f_max
end
Traversal.hauteur = function(self, x, y)
  return self.hauteurs[y][x]
end
Traversal.cout = function(self, x1, y1, x2, y2)
  return abs(self.hauteurs[y1][x1] - self.hauteurs[y2][x2]) + 1
end
Traversal.piece = function(self, x, y)
  return self.plateau[y][x]
end
Traversal.joueur = function(self)
  return self.trait
end
Traversal.score = function(self, camp)
  return self.scores[camp]
end
Traversal.sorties = function(self)
  return self.liste_sorties
end
local nom_case
nom_case = function(x, y)
  return Notation.nom(x, y, TAILLE, false)
end
Traversal.jeton = function(self, coup)
  local depart = nom_case(coup.x1, coup.y1)
  local arrivee = nom_case(coup.x2, coup.y2)
  if coup.genre == "attaque" then
    return depart .. "x" .. arrivee
  else
    return depart .. arrivee
  end
end
Traversal.coup_depuis_jeton = function(self, s)
  if not (s and s ~= "") then
    return nil
  end
  local _list_0 = self:coups()
  for _index_0 = 1, #_list_0 do
    local coup = _list_0[_index_0]
    if self:jeton(coup) == s then
      return coup
    end
  end
  return nil
end
Traversal.coups_joues = function(self)
  local copie = { }
  local _list_0 = self.journal
  for _index_0 = 1, #_list_0 do
    local jeton = _list_0[_index_0]
    copie[#copie + 1] = jeton
  end
  return copie
end
Traversal.exporter = function(self)
  local mode = self.mode or "plat"
  local graine = self.graine or 0
  local entete = tostring(self.joueur_initial) .. " " .. tostring(mode) .. " " .. tostring(graine)
  local journal = concat(self.journal, "|")
  return tostring(entete) .. "\n" .. tostring(journal) .. "\n" .. tostring(Terrain.vers_texte(self.hauteurs))
end
Traversal.rejouer = function(hauteurs, joueur, jetons)
  local jeu = Traversal.depuis_hauteurs(hauteurs, joueur)
  jetons = jetons or { }
  for i, jeton in ipairs(jetons) do
    local coup = jeu:coup_depuis_jeton(jeton)
    if not (coup) then
      return nil, "jeton illegal en position " .. tostring(i) .. " : « " .. tostring(jeton) .. " »"
    end
    jeu:jouer(coup)
  end
  return jeu
end
Traversal.importer = function(texte)
  if not (texte and texte ~= "") then
    return nil, "texte vide"
  end
  local propre = texte:gsub("\r", "")
  local lignes = { }
  for l in (propre .. "\n"):gmatch("(.-)\n") do
    lignes[#lignes + 1] = l
  end
  if #lignes > 0 and lignes[#lignes] == "" then
    lignes[#lignes] = nil
  end
  if #lignes ~= TAILLE + 2 then
    return nil, "nombre de lignes invalide : " .. tostring(#lignes) .. " (attendu " .. tostring(TAILLE + 2) .. ")"
  end
  local joueur, mode, graine = lignes[1]:match("^([12])%s+(%S+)%s+(%-?%d+)$")
  if not (joueur) then
    return nil, "en-tete invalide : « " .. tostring(lignes[1]) .. " »"
  end
  local relief = { }
  for i = 3, TAILLE + 2 do
    relief[#relief + 1] = lignes[i]
  end
  local hauteurs, err = Terrain.depuis_texte(concat(relief, "\n"))
  if not (hauteurs) then
    return nil, err
  end
  local jeu
  jeu, err = Traversal.rejouer(hauteurs, tonumber(joueur), Notation.separer(lignes[2]))
  if not (jeu) then
    return nil, err
  end
  jeu.mode = mode
  jeu.graine = tonumber(graine)
  return jeu
end
Traversal.parcours_plat = function(self, x, y, budget, camp)
  local dist = self.b_dist
  local dist_ennemi = self.b_ennemi
  local touched = self.b_touched
  for i = 1, self.b_touched_n do
    local j = touched[i]
    dist[j] = INF
    dist_ennemi[j] = INF
  end
  self.b_touched_n = 0
  local seaux = self.b_seaux
  for b = 0, budget do
    local s = seaux[b]
    if s then
      s[0] = 0
    else
      s = { }
      seaux[b] = s
      s[0] = 0
    end
  end
  local pp = self.p_plat
  local hp = self.h_plat
  local depart = (y - 1) * TAILLE + x
  dist[depart] = 0
  touched[1] = depart
  self.b_touched_n = 1
  local seau0 = seaux[0]
  seau0[0] = 1
  seau0[1] = depart
  for b = 0, budget do
    local s = seaux[b]
    local n = s[0]
    local k = 1
    while k <= n do
      local i = s[k]
      k = k + 1
      if dist[i] == b then
        local h0 = hp[i]
        local v = VOISINS[i]
        for d = 1, 4 do
          local j = v[d]
          if j ~= 0 then
            local c = b + abs(hp[j] - h0) + 1
            if c <= budget then
              local occ = pp[j]
              if occ == nil then
                if c < dist[j] then
                  if dist[j] == INF then
                    self.b_touched_n = self.b_touched_n + 1
                    touched[self.b_touched_n] = j
                  end
                  dist[j] = c
                  local sc = seaux[c]
                  local m = sc[0] + 1
                  sc[0] = m
                  sc[m] = j
                end
              elseif occ.camp ~= camp then
                if c < dist_ennemi[j] then
                  if dist_ennemi[j] == INF then
                    self.b_touched_n = self.b_touched_n + 1
                    touched[self.b_touched_n] = j
                  end
                  dist_ennemi[j] = c
                end
              end
            end
          end
        end
      end
    end
  end
  return dist, dist_ennemi
end
Traversal.parcours = function(self, x, y, budget, camp)
  local dp, ep = self:parcours_plat(x, y, budget, camp)
  local dist = { }
  local dist_ennemi = { }
  for yy = 1, TAILLE do
    local dl = { }
    local de = { }
    for xx = 1, TAILLE do
      local i = (yy - 1) * TAILLE + xx
      dl[xx] = dp[i]
      de[xx] = ep[i]
    end
    dist[yy] = dl
    dist_ennemi[yy] = de
  end
  return dist, dist_ennemi
end
Traversal.parcours_reference = function(jeu, x, y, budget, camp)
  local dist = { }
  local dist_ennemi = { }
  for yy = 1, TAILLE do
    local dl = { }
    local de = { }
    for xx = 1, TAILLE do
      dl[xx] = INF
      de[xx] = INF
    end
    dist[yy] = dl
    dist_ennemi[yy] = de
  end
  dist[y][x] = 0
  local change = true
  while change do
    change = false
    for yy = 1, TAILLE do
      for xx = 1, TAILLE do
        local d = dist[yy][xx]
        if d < INF then
          for _index_0 = 1, #DIRS do
            local dvec = DIRS[_index_0]
            local dx, dy = dvec[1], dvec[2]
            local nx = xx + dx
            local ny = yy + dy
            if dans(nx, ny) then
              local c = d + cout_pas(jeu.hauteurs[ny][nx], jeu.hauteurs[yy][xx])
              if c <= budget then
                local occ = jeu.plateau[ny][nx]
                if occ == nil or (nx == x and ny == y) then
                  if c < dist[ny][nx] then
                    dist[ny][nx] = c
                    change = true
                  end
                elseif occ.camp ~= camp then
                  if c < dist_ennemi[ny][nx] then
                    dist_ennemi[ny][nx] = c
                    change = true
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  return dist, dist_ennemi
end
Traversal.forces = function(self, p, x, y, cx, cy, cout_min, bonus)
  local camp = p.camp
  local h_depart = self.hauteurs[y][x]
  local h_cible = self.hauteurs[cy][cx]
  local mod = 0
  if h_depart > h_cible then
    mod = 1
  elseif h_depart < h_cible then
    mod = -1
  end
  local force_att = FORCE[p.type] + mod
  local renfort = 0
  local plan = self.plateau
  if cx > 1 then
    local voisin = plan[cy][cx - 1]
    if voisin then
      if voisin.camp == camp then
        if not (cx - 1 == x and cy == y) then
          force_att = force_att + FORCE[voisin.type]
        end
      else
        renfort = renfort + 1
      end
    end
  end
  if cx < TAILLE then
    local voisin = plan[cy][cx + 1]
    if voisin then
      if voisin.camp == camp then
        if not (cx + 1 == x and cy == y) then
          force_att = force_att + FORCE[voisin.type]
        end
      else
        renfort = renfort + 1
      end
    end
  end
  if cy > 1 then
    local voisin = plan[cy - 1][cx]
    if voisin then
      if voisin.camp == camp then
        if not (cx == x and cy - 1 == y) then
          force_att = force_att + FORCE[voisin.type]
        end
      else
        renfort = renfort + 1
      end
    end
  end
  if cy < TAILLE then
    local voisin = plan[cy + 1][cx]
    if voisin then
      if voisin.camp == camp then
        if not (cx == x and cy + 1 == y) then
          force_att = force_att + FORCE[voisin.type]
        end
      else
        renfort = renfort + 1
      end
    end
  end
  local defenseur = plan[cy][cx]
  local force_def = FORCE[defenseur.type] + renfort
  if bonus and p.type == "avant_garde" and cout_min == 4 then
    force_att = force_att + 1
  end
  return force_att, force_def
end
Traversal.coups_speciaux = function(self, x, y, dist, dist_ennemi, colonnes, liste)
  local p = self.plateau[y][x]
  local camp = p.camp
  local mv = MOUVEMENT[p.type]
  local y_sortie = SORTIE_VIRTUELLE[camp]
  for _index_0 = 1, #DIAGONALES do
    local dvec = DIAGONALES[_index_0]
    local dx, dy = dvec[1], dvec[2]
    local nx = x + dx
    local ny = y + dy
    if dans(nx, ny) then
      local occ = self.plateau[ny][nx]
      if occ == nil then
        if dist[(ny - 1) * TAILLE + nx] > mv then
          liste[#liste + 1] = {
            x1 = x,
            y1 = y,
            x2 = nx,
            y2 = ny,
            genre = "pas",
            special = "diagonale",
            prise = nil,
            force_att = nil,
            force_def = nil
          }
        end
      elseif occ.camp ~= camp then
        if dist_ennemi[(ny - 1) * TAILLE + nx] > mv then
          local force_att, force_def = self:forces(p, x, y, nx, ny, 1, false)
          if force_att >= force_def then
            liste[#liste + 1] = {
              x1 = x,
              y1 = y,
              x2 = nx,
              y2 = ny,
              genre = "attaque",
              special = "diagonale",
              prise = occ,
              force_att = force_att,
              force_def = force_def
            }
          end
        end
      end
    else
      if (camp == 1 and ny < 1) or (camp == 2 and ny > TAILLE) then
        if dans(nx, 1) and not colonnes[nx] then
          colonnes[nx] = true
          liste[#liste + 1] = {
            x1 = x,
            y1 = y,
            x2 = nx,
            y2 = y_sortie,
            genre = "sortie",
            special = "diagonale",
            prise = nil,
            force_att = nil,
            force_def = nil
          }
        end
      end
    end
  end
  for _index_0 = 1, #SAUTS do
    local dvec = SAUTS[_index_0]
    local dx, dy = dvec[1], dvec[2]
    local nx = x + dx
    local ny = y + dy
    local ix = x + dx / 2
    local iy = y + dy / 2
    local saut_possible = dans(ix, iy) and self.plateau[iy][ix] == nil
    if dans(nx, ny) then
      if saut_possible then
        local occ = self.plateau[ny][nx]
        if occ == nil then
          if dist[(ny - 1) * TAILLE + nx] > mv then
            liste[#liste + 1] = {
              x1 = x,
              y1 = y,
              x2 = nx,
              y2 = ny,
              genre = "pas",
              special = "saut",
              prise = nil,
              force_att = nil,
              force_def = nil
            }
          end
        elseif occ.camp ~= camp then
          if dist_ennemi[(ny - 1) * TAILLE + nx] > mv then
            local force_att, force_def = self:forces(p, x, y, nx, ny, 1, false)
            if force_att >= force_def then
              liste[#liste + 1] = {
                x1 = x,
                y1 = y,
                x2 = nx,
                y2 = ny,
                genre = "attaque",
                special = "saut",
                prise = occ,
                force_att = force_att,
                force_def = force_def
              }
            end
          end
        end
      end
    else
      if (camp == 1 and ny < 1) or (camp == 2 and ny > TAILLE) then
        if dans(nx, 1) and saut_possible and not colonnes[nx] then
          colonnes[nx] = true
          liste[#liste + 1] = {
            x1 = x,
            y1 = y,
            x2 = nx,
            y2 = y_sortie,
            genre = "sortie",
            special = "saut",
            prise = nil,
            force_att = nil,
            force_def = nil
          }
        end
      end
    end
  end
  return nil
end
Traversal.coups_piece = function(self, x, y)
  local p = self.plateau[y][x]
  local camp = p.camp
  local mv = MOUVEMENT[p.type]
  local liste = { }
  local dist, dist_ennemi = self:parcours_plat(x, y, mv, camp)
  local depart = (y - 1) * TAILLE + x
  local pp = self.p_plat
  local i = 0
  for yy = 1, TAILLE do
    for xx = 1, TAILLE do
      i = i + 1
      if i ~= depart and dist[i] <= mv then
        liste[#liste + 1] = {
          x1 = x,
          y1 = y,
          x2 = xx,
          y2 = yy,
          genre = "pas",
          special = nil,
          prise = nil,
          force_att = nil,
          force_def = nil
        }
      end
    end
  end
  i = 0
  for yy = 1, TAILLE do
    for xx = 1, TAILLE do
      i = i + 1
      local d = dist_ennemi[i]
      if d <= mv then
        local force_att, force_def = self:forces(p, x, y, xx, yy, d, true)
        if force_att >= force_def then
          liste[#liste + 1] = {
            x1 = x,
            y1 = y,
            x2 = xx,
            y2 = yy,
            genre = "attaque",
            special = nil,
            prise = pp[i],
            force_att = force_att,
            force_def = force_def
          }
        end
      end
    end
  end
  local rangee = RANGEE_SORTIE[camp]
  local y_sortie = SORTIE_VIRTUELLE[camp]
  local colonnes = { }
  local base = (rangee - 1) * TAILLE
  for xx = 1, TAILLE do
    if pp[base + xx] == nil and dist[base + xx] <= mv - 1 then
      colonnes[xx] = true
    end
  end
  if y == rangee then
    colonnes[x] = true
  end
  for xx = 1, TAILLE do
    if colonnes[xx] then
      liste[#liste + 1] = {
        x1 = x,
        y1 = y,
        x2 = xx,
        y2 = y_sortie,
        genre = "sortie",
        special = nil,
        prise = nil,
        force_att = nil,
        force_def = nil
      }
    end
  end
  if p.type == "explorateur" then
    self:coups_speciaux(x, y, dist, dist_ennemi, colonnes, liste)
  end
  return liste
end
Traversal.coups = function(self)
  if self.fin_partie then
    return { }
  end
  local c = self.coups_cache
  if not (c) then
    c = self:calculer_coups()
    self.coups_cache = c
  end
  return c
end
Traversal.coups_en_cache = function(self)
  local c = self.coups_cache
  if not (c) then
    c = self:calculer_coups()
    self.coups_cache = c
  end
  return c
end
Traversal.a_un_coup = function(self)
  local pp = self.p_plat
  local hp = self.h_plat
  local trait = self.trait
  for i = 1, PLAT do
    local p = pp[i]
    if p and p.camp == trait then
      local h0 = hp[i]
      local mv = MOUVEMENT[p.type]
      local v = VOISINS[i]
      for d = 1, 4 do
        local j = v[d]
        if j ~= 0 and pp[j] == nil and cout_pas(h0, hp[j]) <= mv then
          return true
        end
      end
    end
  end
  for i = 1, PLAT do
    local p = pp[i]
    if p and p.camp == trait then
      if #(self:coups_piece(XS[i], YS[i])) > 0 then
        return true
      end
    end
  end
  return false
end
Traversal.calculer_coups = function(self)
  local liste = { }
  local pp = self.p_plat
  for i = 1, PLAT do
    local p = pp[i]
    if p and p.camp == self.trait then
      local sous = self:coups_piece(XS[i], YS[i])
      for _index_0 = 1, #sous do
        local c = sous[_index_0]
        liste[#liste + 1] = c
      end
    end
  end
  return liste
end
Traversal.ordre = function(self, coup)
  local p = self.plateau[coup.y1][coup.x1]
  if not (p) then
    return 0
  end
  if coup.genre == "sortie" then
    if p.type == "sentinelle" then
      return 3000000
    end
    return 2000000
  end
  if coup.genre == "attaque" then
    local fa = coup.force_att or 0
    local fd = coup.force_def or 0
    return 1000000 + 1000 * fd + 100 * (fa - fd)
  end
  local camp = p.camp
  local reste = coup.y2 - 1
  if camp == 2 then
    reste = TAILLE - coup.y2
  end
  return 10000 - 1000 * reste
end
Traversal.jouer = function(self, coup)
  local x1 = coup.x1
  local y1 = coup.y1
  local x2 = coup.x2
  local y2 = coup.y2
  local p = self.plateau[y1][x1]
  if not (p) then
    error("coup sans pièce en " .. tostring(x1) .. "," .. tostring(y1))
  end
  self.coups_cache = nil
  local i_type = (p.camp - 1) * 3 + INDICE_TYPE[p.type]
  local i_de = (y1 - 1) * TAILLE + x1
  local i_vers = (y2 - 1) * TAILLE + x2
  local enregistrement = {
    piece = p,
    de = {
      x1,
      y1
    },
    vers = {
      x2,
      y2
    },
    genre = coup.genre,
    prise = nil,
    score_avant = {
      self.scores[1],
      self.scores[2]
    },
    sorties_n = #self.liste_sorties,
    nb_coups_avant = self.nb_coups,
    trait_avant = self.trait,
    fini_avant = self.fin_partie,
    historique_n = #self.historique,
    journal_avant = #self.journal
  }
  if coup.genre == "sortie" then
    self.plateau[y1][x1] = nil
    self.p_plat[i_de] = nil
    self.liste_sorties[#self.liste_sorties + 1] = {
      camp = p.camp,
      type = p.type
    }
    local _update_0 = p.camp
    self.scores[_update_0] = self.scores[_update_0] + FORCE[p.type]
    xor_piece(self, i_de, i_type)
    local n = self.n_sorties[i_type] + 1
    self.n_sorties[i_type] = n
    xor_sortie(self, i_type, n)
  else
    local prise = self.plateau[y2][x2]
    if prise and prise.camp ~= p.camp then
      enregistrement.prise = prise
      self.plateau[y2][x2] = nil
      xor_piece(self, i_vers, (prise.camp - 1) * 3 + INDICE_TYPE[prise.type])
    end
    self.plateau[y2][x2] = p
    self.plateau[y1][x1] = nil
    self.p_plat[i_vers] = p
    self.p_plat[i_de] = nil
    xor_piece(self, i_de, i_type)
    xor_piece(self, i_vers, i_type)
  end
  self.nb_coups = self.nb_coups + 1
  xor_trait(self, self.trait)
  self.trait = 3 - self.trait
  xor_trait(self, self.trait)
  self:verifier_fin(coup, p)
  self.journal[#self.journal + 1] = self:jeton(coup)
  self.pile[#self.pile + 1] = enregistrement
  return nil
end
Traversal.verifier_fin = function(self, coup, p)
  if coup.genre == "sortie" and #self.liste_sorties == 1 and p.type == "sentinelle" then
    self.fin_partie = {
      vainqueur = p.camp,
      raison = "sentinelle"
    }
  elseif #self.liste_sorties >= 2 then
    self.fin_partie = {
      vainqueur = self:vainqueur_points(),
      raison = "deux_pieces"
    }
  elseif not self:camp_present(1) or not self:camp_present(2) then
    local _list_0 = {
      1,
      2
    }
    for _index_0 = 1, #_list_0 do
      local camp = _list_0[_index_0]
      local _update_0 = camp
      self.scores[_update_0] = self.scores[_update_0] + self:plus_forte(camp)
    end
    self.fin_partie = {
      vainqueur = self:vainqueur_points(),
      raison = "elimination"
    }
  end
  if self.fin_partie then
    return nil
  end
  if self.nb_coups >= 200 then
    if self.scores[1] ~= self.scores[2] then
      self.fin_partie = {
        vainqueur = self:vainqueur_points(),
        raison = "limite",
        detail = "points"
      }
    else
      local d1, f1 = self:avancee(1)
      local d2, f2 = self:avancee(2)
      if d1 < d2 or (d1 == d2 and f1 > f2) then
        self.fin_partie = {
          vainqueur = 1,
          raison = "limite",
          detail = "avancee"
        }
      elseif d2 < d1 or (d1 == d2 and f2 > f1) then
        self.fin_partie = {
          vainqueur = 2,
          raison = "limite",
          detail = "avancee"
        }
      else
        self.fin_partie = {
          vainqueur = "nulle",
          raison = "limite",
          detail = nil
        }
      end
    end
    return nil
  end
  self.historique[#self.historique + 1] = self:cle_position()
  local n = #self.historique
  local f = 2
  while 3 * f <= n - 1 do
    local egales = true
    for i = 1, f do
      if self.historique[n - f + i] ~= self.historique[n - 2 * f + i] or self.historique[n - f + i] ~= self.historique[n - 3 * f + i] then
        egales = false
        break
      end
    end
    if egales then
      self.fin_partie = {
        vainqueur = "nulle",
        raison = "repetition"
      }
      return nil
    end
    f = f + 2
  end
  local bloque = nil
  if self.coups_cache then
    bloque = #self.coups_cache == 0
  else
    bloque = not self:a_un_coup()
  end
  if bloque then
    self.fin_partie = {
      vainqueur = 3 - self.trait,
      raison = "blocage"
    }
  end
  return nil
end
Traversal.vainqueur_points = function(self)
  if self.scores[1] == self.scores[2] then
    return "nulle"
  end
  if self.scores[1] > self.scores[2] then
    return 1
  end
  return 2
end
Traversal.camp_present = function(self, camp)
  local pp = self.p_plat
  for i = 1, PLAT do
    local p = pp[i]
    if p and p.camp == camp then
      return true
    end
  end
  return false
end
Traversal.plus_forte = function(self, camp)
  local m = 0
  local pp = self.p_plat
  for i = 1, PLAT do
    local p = pp[i]
    if p and p.camp == camp and FORCE[p.type] > m then
      m = FORCE[p.type]
    end
  end
  return m
end
Traversal.fin = function(self)
  local f = self.fin_partie
  if not (f) then
    return nil
  end
  if f.vainqueur == "nulle" then
    return 0
  end
  if f.vainqueur == self.trait then
    return MAT
  end
  return -MAT
end
Traversal.fini = function(self)
  return self.fin_partie
end
Traversal.resultat = function(self)
  local f = self.fin_partie
  if not f then
    return nil
  end
  if f.vainqueur == "nulle" then
    return "1/2-1/2"
  end
  if f.vainqueur == 1 then
    return "1-0"
  end
  return "0-1"
end
Traversal.annuler = function(self)
  if #self.pile == 0 then
    return nil
  end
  local e = self.pile[#self.pile]
  self.pile[#self.pile] = nil
  self.coups_cache = nil
  local piece = e.piece
  local i_type = (piece.camp - 1) * 3 + INDICE_TYPE[piece.type]
  local i_de = (e.de[2] - 1) * TAILLE + e.de[1]
  local i_vers = (e.vers[2] - 1) * TAILLE + e.vers[1]
  if e.genre == "sortie" then
    self.plateau[e.de[2]][e.de[1]] = e.piece
    self.p_plat[i_de] = e.piece
    self.liste_sorties[#self.liste_sorties] = nil
    local n = self.n_sorties[i_type]
    xor_sortie(self, i_type, n)
    self.n_sorties[i_type] = n - 1
    xor_piece(self, i_de, i_type)
  else
    self.plateau[e.vers[2]][e.vers[1]] = nil
    self.plateau[e.de[2]][e.de[1]] = e.piece
    self.p_plat[i_vers] = nil
    self.p_plat[i_de] = e.piece
    xor_piece(self, i_vers, i_type)
    xor_piece(self, i_de, i_type)
    if e.prise then
      self.plateau[e.vers[2]][e.vers[1]] = e.prise
      self.p_plat[i_vers] = e.prise
      xor_piece(self, i_vers, (e.prise.camp - 1) * 3 + INDICE_TYPE[e.prise.type])
    end
  end
  self.scores[1] = e.score_avant[1]
  self.scores[2] = e.score_avant[2]
  self.nb_coups = e.nb_coups_avant
  xor_trait(self, self.trait)
  self.trait = e.trait_avant
  xor_trait(self, self.trait)
  self.fin_partie = e.fini_avant
  while #self.historique > e.historique_n do
    self.historique[#self.historique] = nil
  end
  while #self.journal > e.journal_avant do
    self.journal[#self.journal] = nil
  end
  return nil
end
Traversal.hachage = function(self)
  return self.h1, self.h2
end
Traversal.hachage_reference = function(jeu)
  local h1, h2 = 0, 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = jeu.plateau[y][x]
      if p then
        local k = ZPIECE[(y - 1) * TAILLE + x][(p.camp - 1) * 3 + INDICE_TYPE[p.type]]
        h1 = bxor(h1, k[1])
        h2 = bxor(h2, k[2])
      end
    end
  end
  local k = ZTRAIT[jeu.trait][1]
  h1 = bxor(h1, k[1])
  h2 = bxor(h2, k[2])
  local vus = { }
  local _list_0 = jeu.liste_sorties
  for _index_0 = 1, #_list_0 do
    local st = _list_0[_index_0]
    local i = (st.camp - 1) * 3 + INDICE_TYPE[st.type]
    vus[i] = (vus[i] or 0) + 1
    if vus[i] <= 2 then
      k = ZSORTIE[i][vus[i]]
      h1 = bxor(h1, k[1])
      h2 = bxor(h2, k[2])
    end
  end
  return h1, h2
end
Traversal.evaluer = function(self)
  local f = self.fin_partie
  if f then
    if f.vainqueur == "nulle" then
      return 0
    end
    if f.vainqueur == self.trait then
      return MAT
    end
    return -MAT
  end
  local trait = self.trait
  local neuf = 1080 * (self.scores[trait] - self.scores[3 - trait])
  local pp = self.p_plat
  for i = 1, PLAT do
    local p = pp[i]
    if p then
      local force = FORCE[p.type]
      local reste = RP1[i]
      if p.camp == 2 then
        reste = RP2[i]
      end
      local v = (40 * (9 - reste) + 135) * force
      if p.camp == trait then
        neuf = neuf + v
      else
        neuf = neuf - v
      end
    end
  end
  return neuf / 9
end
return Traversal

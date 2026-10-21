local abs
abs = math.abs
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
local MAT = Recherche.MAT
local INDICE_TYPE = {
  explorateur = 1,
  avant_garde = 2,
  sentinelle = 3
}
local ZPIECE = Zobrist.table(100, 6)
local ZTRAIT = Zobrist.table(2, 1)
local ZSORTIE = Zobrist.table(2, 6)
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
    historique = { }
  }
  for y = 1, TAILLE do
    local ligne = { }
    for x = 1, TAILLE do
      ligne[x] = nil
    end
    jeu.plateau[y] = ligne
  end
  setmetatable(jeu, Traversal)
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
  self.plateau[y][x] = {
    type = type,
    camp = camp,
    id = self.compteur
  }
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
  local morceaux = {
    "t" .. tostring(self.trait)
  }
  local pieces = { }
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = self.plateau[y][x]
      if p then
        pieces[#pieces + 1] = tostring(p.camp) .. ":" .. tostring(p.type) .. ":" .. tostring(x) .. ":" .. tostring(y)
      end
    end
  end
  table.sort(pieces)
  for _index_0 = 1, #pieces do
    local s = pieces[_index_0]
    morceaux[#morceaux + 1] = s
  end
  morceaux[#morceaux + 1] = "s"
  local sorties = { }
  local _list_0 = self.liste_sorties
  for _index_0 = 1, #_list_0 do
    local st = _list_0[_index_0]
    sorties[#sorties + 1] = tostring(st.camp) .. ":" .. tostring(st.type)
  end
  table.sort(sorties)
  for _index_0 = 1, #sorties do
    local s = sorties[_index_0]
    morceaux[#morceaux + 1] = s
  end
  return table.concat(morceaux, "|")
end
Traversal.avancee = function(self, camp)
  local d_min = 99
  local f_max = 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = self.plateau[y][x]
      if p and p.camp == camp then
        local d = 10 - y
        if camp == 1 then
          d = y - 1
        end
        local f = FORCE[p.type]
        if d < d_min or (d == d_min and f > f_max) then
          d_min = d
          f_max = f
        end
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
Traversal.parcours = function(self, x, y, budget, camp)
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
              local c = d + cout_pas(self.hauteurs[ny][nx], self.hauteurs[yy][xx])
              if c <= budget then
                local occ = self.plateau[ny][nx]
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
  for _index_0 = 1, #DIRS do
    local dvec = DIRS[_index_0]
    local dx, dy = dvec[1], dvec[2]
    local ax = cx + dx
    local ay = cy + dy
    if dans(ax, ay) then
      local voisin = self.plateau[ay][ax]
      if voisin then
        if voisin.camp == camp then
          if not (ax == x and ay == y) then
            force_att = force_att + FORCE[voisin.type]
          end
        else
          renfort = renfort + 1
        end
      end
    end
  end
  local defenseur = self.plateau[cy][cx]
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
        if dist[ny][nx] > mv then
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
        if dist_ennemi[ny][nx] > mv then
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
          if dist[ny][nx] > mv then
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
          if dist_ennemi[ny][nx] > mv then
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
  local dist, dist_ennemi = self:parcours(x, y, mv, camp)
  for yy = 1, TAILLE do
    for xx = 1, TAILLE do
      if not (xx == x and yy == y) and dist[yy][xx] <= mv then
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
  for yy = 1, TAILLE do
    for xx = 1, TAILLE do
      if dist_ennemi[yy][xx] <= mv then
        local force_att, force_def = self:forces(p, x, y, xx, yy, dist_ennemi[yy][xx], true)
        if force_att >= force_def then
          liste[#liste + 1] = {
            x1 = x,
            y1 = y,
            x2 = xx,
            y2 = yy,
            genre = "attaque",
            special = nil,
            prise = self.plateau[yy][xx],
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
  for xx = 1, TAILLE do
    if self.plateau[rangee][xx] == nil and dist[rangee][xx] <= mv - 1 then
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
  local liste = { }
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = self.plateau[y][x]
      if p and p.camp == self.trait then
        local sous = self:coups_piece(x, y)
        for _index_0 = 1, #sous do
          local c = sous[_index_0]
          liste[#liste + 1] = c
        end
      end
    end
  end
  return liste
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
    self.liste_sorties[#self.liste_sorties + 1] = {
      camp = p.camp,
      type = p.type
    }
    local _update_0 = p.camp
    self.scores[_update_0] = self.scores[_update_0] + FORCE[p.type]
  else
    local prise = self.plateau[y2][x2]
    if prise and prise.camp ~= p.camp then
      enregistrement.prise = prise
      self.plateau[y2][x2] = nil
    end
    self.plateau[y2][x2] = p
    self.plateau[y1][x1] = nil
  end
  self.nb_coups = self.nb_coups + 1
  self.trait = 3 - self.trait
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
  if #(self:coups()) == 0 then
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
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = self.plateau[y][x]
      if p and p.camp == camp then
        return true
      end
    end
  end
  return false
end
Traversal.plus_forte = function(self, camp)
  local m = 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = self.plateau[y][x]
      if p and p.camp == camp and FORCE[p.type] > m then
        m = FORCE[p.type]
      end
    end
  end
  return m
end
Traversal.fin = function(self)
  return self.fin_partie ~= nil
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
  if e.genre == "sortie" then
    self.plateau[e.de[2]][e.de[1]] = e.piece
    self.liste_sorties[#self.liste_sorties] = nil
  else
    self.plateau[e.vers[2]][e.vers[1]] = nil
    self.plateau[e.de[2]][e.de[1]] = e.piece
    if e.prise then
      self.plateau[e.vers[2]][e.vers[1]] = e.prise
    end
  end
  self.scores[1] = e.score_avant[1]
  self.scores[2] = e.score_avant[2]
  self.nb_coups = e.nb_coups_avant
  self.trait = e.trait_avant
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
  local h1, h2 = 0, 0
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = self.plateau[y][x]
      if p then
        local k = ZPIECE[(y - 1) * TAILLE + x][(p.camp - 1) * 3 + INDICE_TYPE[p.type]]
        h1 = bxor(h1, k[1])
        h2 = bxor(h2, k[2])
      end
    end
  end
  local k = ZTRAIT[self.trait][1]
  h1 = bxor(h1, k[1])
  h2 = bxor(h2, k[2])
  local _list_0 = {
    1,
    2
  }
  for _index_0 = 1, #_list_0 do
    local camp = _list_0[_index_0]
    local n = 0
    local _list_1 = self.liste_sorties
    for _index_1 = 1, #_list_1 do
      local st = _list_1[_index_1]
      if st.camp == camp then
        n = n + 1
      end
    end
    if n > 0 and n <= 6 then
      k = ZSORTIE[camp][n]
      h1 = bxor(h1, k[1])
      h2 = bxor(h2, k[2])
    end
  end
  return h1, h2
end
Traversal.evaluer = function(self)
  if self.fin_partie then
    if self.fin_partie.vainqueur == "nulle" then
      return 0
    end
    if self.fin_partie.vainqueur == self.trait then
      return MAT
    end
    return -MAT
  end
  local neuf = 1080 * (self.scores[self.trait] - self.scores[3 - self.trait])
  for y = 1, TAILLE do
    for x = 1, TAILLE do
      local p = self.plateau[y][x]
      if p then
        local f = FORCE[p.type]
        local reste = y - 1
        if p.camp == 2 then
          reste = TAILLE - y
        end
        local v = (40 * (9 - reste) + 135) * f
        if p.camp == self.trait then
          neuf = neuf + v
        else
          neuf = neuf - v
        end
      end
    end
  end
  return neuf / 9
end
return Traversal

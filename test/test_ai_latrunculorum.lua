local helpers = require("test.helpers")
local Recherche = require("search")
local Ai = require("ai_latrunculorum")
local jeu = require("latrunculorum")
local concat
concat = table.concat
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local nouveau_jeu
nouveau_jeu = function()
  local j = setmetatable({ }, {
    __index = jeu
  })
  j:commencer()
  return j
end
local copie_jeu
copie_jeu = function(j)
  local o = setmetatable({ }, {
    __index = jeu
  })
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = j.plateau
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      do
        local _accum_1 = { }
        local _len_1 = 1
        for _index_1 = 1, #ligne do
          local v = ligne[_index_1]
          _accum_1[_len_1] = v
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    o.plateau = _accum_0
  end
  o.joueur = j.joueur
  o.phase = j.phase
  o.pieces_placed = {
    j.pieces_placed[1],
    j.pieces_placed[2]
  }
  o.captures = {
    j.captures[1],
    j.captures[2]
  }
  o.captured_to_remove = {
    j.captured_to_remove[1],
    j.captured_to_remove[2]
  }
  o.jumping_piece = j.jumping_piece and {
    j.jumping_piece[1],
    j.jumping_piece[2]
  } or nil
  o.last_move = nil
  o.captured_pieces = { }
  return o
end
local construire
construire = function(pieces, trait)
  local j = setmetatable({ }, {
    __index = jeu
  })
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _ = 1, 8 do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for _ = 1, 8 do
          _accum_1[_len_1] = 0
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    j.plateau = _accum_0
  end
  for _index_0 = 1, #pieces do
    local p = pieces[_index_0]
    j.plateau[p[2]][p[1]] = p[3]
  end
  j.joueur = trait
  j.phase = 2
  j.pieces_placed = {
    20,
    20
  }
  j.captures = {
    0,
    0
  }
  j.captured_to_remove = {
    0,
    0
  }
  j.jumping_piece = nil
  j.last_move = nil
  j.captured_pieces = { }
  return j
end
local clone_liste
clone_liste = function(l)
  local r = { }
  for _index_0 = 1, #l do
    local e = l[_index_0]
    r[#r + 1] = e
  end
  return r
end
local seq_moteur
seq_moteur = function(j, depart, chemin, prises, out)
  if not (j.jumping_piece) then
    return 
  end
  local px, py = j.jumping_piece[1], j.jumping_piece[2]
  local _list_0 = j:get_jumps(px, py)
  for _index_0 = 1, #_list_0 do
    local m = _list_0[_index_0]
    local k = copie_jeu(j)
    local ok = k:placer(px, py, m[1], m[2])
    if not (ok) then
      error("seq_moteur : coup invalide")
    end
    local c2 = clone_liste(chemin)
    c2[#c2 + 1] = {
      m[1],
      m[2]
    }
    if m.capture then
      local cap = {
        m.capture[1],
        m.capture[2]
      }
      local p2 = clone_liste(prises)
      p2[#p2 + 1] = cap
      out[#out + 1] = {
        depart = depart,
        chemin = c2,
        prises = p2
      }
      seq_moteur(k, depart, c2, p2, out)
    else
      out[#out + 1] = {
        depart = depart,
        chemin = c2,
        prises = prises
      }
    end
  end
end
local tours_moteur
tours_moteur = function(j)
  local out = { }
  if j:is_placement_phase() then
    for y = 1, 8 do
      for x = 1, 8 do
        if j.plateau[y][x] == 0 then
          out[#out + 1] = {
            x,
            y
          }
        end
      end
    end
    return out
  end
  for y = 1, 8 do
    for x = 1, 8 do
      if j.plateau[y][x] == j.joueur then
        local _list_0 = j:get_moves(x, y)
        for _index_0 = 1, #_list_0 do
          local m = _list_0[_index_0]
          if m.capture then
            local k = copie_jeu(j)
            local ok = k:placer(x, y, m[1], m[2])
            if not (ok) then
              error("tours_moteur : coup invalide")
            end
            local cap = {
              m.capture[1],
              m.capture[2]
            }
            out[#out + 1] = {
              depart = {
                x,
                y
              },
              chemin = {
                {
                  m[1],
                  m[2]
                }
              },
              prises = {
                cap
              }
            }
            seq_moteur(k, {
              x,
              y
            }, {
              {
                m[1],
                m[2]
              }
            }, {
              cap
            }, out)
          else
            out[#out + 1] = {
              depart = {
                x,
                y
              },
              chemin = {
                {
                  m[1],
                  m[2]
                }
              },
              prises = { }
            }
          end
        end
      end
    end
  end
  return out
end
local cle
cle = function(tour)
  if tour.depart then
    local parts = { }
    local _list_0 = tour.chemin
    for _index_0 = 1, #_list_0 do
      local s = _list_0[_index_0]
      parts[#parts + 1] = tostring(s[1]) .. "," .. tostring(s[2])
    end
    local pr = { }
    local _list_1 = tour.prises
    for _index_0 = 1, #_list_1 do
      local p = _list_1[_index_0]
      pr[#pr + 1] = tostring(p[1]) .. "," .. tostring(p[2])
    end
    return tostring(tour.depart[1]) .. "," .. tostring(tour.depart[2]) .. "|" .. tostring(concat(parts, "-")) .. "|" .. tostring(concat(pr, "-"))
  else
    return "p:" .. tostring(tour[1]) .. "," .. tostring(tour[2])
  end
end
local ens
ens = function(liste)
  local d = { }
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    d[cle(e)] = true
  end
  return d
end
local compter
compter = function(d)
  local n = 0
  for _ in pairs(d) do
    n = n + 1
  end
  return n
end
local comparer
comparer = function(sa, sj, ctx)
  helpers.assertEqual(compter(sa), compter(sj), tostring(ctx) .. ": " .. tostring(compter(sa)) .. " coups adaptateur vs " .. tostring(compter(sj)) .. " moteur")
  for k in pairs(sa) do
    helpers.assertTrue(sj[k], tostring(ctx) .. ": coup absent du moteur " .. tostring(k))
  end
  for k in pairs(sj) do
    helpers.assertTrue(sa[k], tostring(ctx) .. ": coup en trop côté adaptateur " .. tostring(k))
  end
end
local appliquer_moteur
appliquer_moteur = function(j, tour)
  local px, py = tour.depart[1], tour.depart[2]
  local _list_0 = tour.chemin
  for _index_0 = 1, #_list_0 do
    local s = _list_0[_index_0]
    local ok = j:placer(px, py, s[1], s[2])
    if not (ok) then
      error("appliquer_moteur : coup invalide")
    end
    px, py = s[1], s[2]
  end
  if j.jumping_piece then
    j:end_jump_sequence()
  end
  return true
end
local meme_etat
meme_etat = function(a, j)
  if not (a.trait == j.joueur) then
    return false
  end
  if not (a.phase == j.phase) then
    return false
  end
  if not (a.pieces_placed[1] == j.pieces_placed[1]) then
    return false
  end
  if not (a.pieces_placed[2] == j.pieces_placed[2]) then
    return false
  end
  if j.jumping_piece then
    return false
  end
  for y = 1, 8 do
    for x = 1, 8 do
      if not (a.b[(y - 1) * 8 + x] == j.plateau[y][x]) then
        return false
      end
    end
  end
  return true
end
local meme_snapshot
meme_snapshot = function(s, a)
  if not (s.trait == a.trait) then
    return false
  end
  if not (s.phase == a.phase) then
    return false
  end
  if not (s.h1 == a.h1 and s.h2 == a.h2) then
    return false
  end
  if not (s.pp[1] == a.pieces_placed[1] and s.pp[2] == a.pieces_placed[2]) then
    return false
  end
  for i = 1, 64 do
    if not (s.b[i] == a.b[i]) then
      return false
    end
  end
  return true
end
push(helpers.runTest("latrunculorum : différentiel 100 parties aléatoires", function()
  for graine = 1, 100 do
    math.randomseed(graine * 7919 + 13)
    local j = nouveau_jeu()
    local a = Ai.depuis_jeu(j)
    for ply = 1, 300 do
      local ctx = "graine " .. tostring(graine) .. " ply " .. tostring(ply)
      comparer(ens(a:coups()), ens(tours_moteur(j)), ctx)
      if a.phase == 2 then
        local over, winner = j:game_over()
        local f = a:fin()
        if over then
          local att = (winner == a.trait) and 1000000 or -1000000
          helpers.assertEqual(f, att, tostring(ctx) .. ": fin incohérente")
        else
          helpers.assertFalse(f, tostring(ctx) .. ": fin prématurée")
        end
      end
      if a:fin() then
        break
      end
      local tours = a:coups()
      helpers.assertTrue(#tours > 0, tostring(ctx) .. ": aucun coup sans fin")
      local tour = tours[math.random(#tours)]
      local snap = a:instantane()
      a:jouer(tour)
      a:annuler()
      helpers.assertTrue(meme_snapshot(snap, a), tostring(ctx) .. ": annulation inexacte")
      local phase_avant = a.phase
      a:jouer(tour)
      if phase_avant == 1 then
        j:placer_piece_phase1(tour[1], tour[2])
      else
        appliquer_moteur(j, tour)
      end
      helpers.assertTrue(meme_etat(a, j), tostring(ctx) .. ": états divergents")
      local h1, h2 = a:hachage()
      a:recalculer_hachage()
      local rh1, rh2 = a:hachage()
      helpers.assertTrue(h1 == rh1 and h2 == rh2, tostring(ctx) .. ": hachage incrémental incohérent")
    end
  end
end))
push(helpers.runTest("latrunculorum : saut obligatoire (capture forcée)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      1
    },
    {
      1,
      2,
      2
    },
    {
      7,
      8,
      2
    }
  }, 1)
  local a = Ai.depuis_jeu(j)
  comparer(ens(a:coups()), ens(tours_moteur(j)), "saut obligatoire")
  local _list_0 = a:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.depart and c.depart[1] == 1 and c.depart[2] == 1 then
      helpers.assertTrue(#c.prises > 0, "un saut de (1,1) doit capturer")
      helpers.assertEqual(c.chemin[1][1], 1, "atterrissage x")
      helpers.assertEqual(c.chemin[1][2], 3, "atterrissage y")
    end
  end
end))
push(helpers.runTest("latrunculorum : enchaînement de sauts", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      1
    },
    {
      1,
      2,
      2
    },
    {
      1,
      4,
      2
    },
    {
      7,
      8,
      2
    }
  }, 1)
  local a = Ai.depuis_jeu(j)
  comparer(ens(a:coups()), ens(tours_moteur(j)), "enchaînement")
  local trouve = false
  local _list_0 = a:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.depart and c.depart[1] == 1 and c.depart[2] == 1 and #c.prises == 2 then
      trouve = true
      helpers.assertEqual(c.chemin[2][2], 5, "second atterrissage")
    end
  end
  return helpers.assertTrue(trouve, "l'enchaînement de deux sauts doit être généré")
end))
push(helpers.runTest("latrunculorum : capture par encadrement", function()
  local j = construire({
    {
      4,
      3,
      1
    },
    {
      4,
      6,
      1
    },
    {
      8,
      8,
      1
    },
    {
      4,
      4,
      2
    },
    {
      8,
      1,
      2
    },
    {
      1,
      8,
      2
    }
  }, 1)
  local a = Ai.depuis_jeu(j)
  comparer(ens(a:coups()), ens(tours_moteur(j)), "encadrement")
  local tours = a:coups()
  local tour = nil
  for _index_0 = 1, #tours do
    local c = tours[_index_0]
    if c.depart and c.depart[1] == 4 and c.depart[2] == 6 and c.chemin[1][1] == 4 and c.chemin[1][2] == 5 then
      tour = c
    end
  end
  helpers.assertTrue(tour ~= nil, "le déplacement (4,6)->(4,5) doit être proposé")
  a:jouer(tour)
  appliquer_moteur(j, tour)
  helpers.assertEqual(a.b[(4 - 1) * 8 + 4], 12, "l'adaptateur doit marquer (4,4) prise (12)")
  helpers.assertEqual(j.plateau[4][4], 12, "le moteur doit marquer (4,4) prise (12)")
  return helpers.assertTrue(meme_etat(a, j), "états divergents après encadrement")
end))
push(helpers.runTest("latrunculorum : vers_clics", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      1
    },
    {
      1,
      2,
      2
    },
    {
      1,
      4,
      2
    },
    {
      7,
      8,
      2
    }
  }, 1)
  local a = Ai.depuis_jeu(j)
  local c = nil
  local _list_0 = a:coups()
  for _index_0 = 1, #_list_0 do
    local x = _list_0[_index_0]
    if x.depart and #x.prises == 2 then
      c = x
    end
  end
  helpers.assertTrue(c ~= nil, "séquence à deux prises attendue")
  local clics = a:vers_clics(c)
  helpers.assertEqual(#clics, 1 + #c.chemin, "un clic de départ plus un par saut")
  helpers.assertEqual(clics[1][1], 1, "départ x")
  helpers.assertEqual(clics[1][2], 1, "départ y")
  local j2 = nouveau_jeu()
  local a2 = Ai.depuis_jeu(j2)
  local clics2 = a2:vers_clics({
    3,
    4
  })
  helpers.assertEqual(#clics2, 1, "placement : un seul clic")
  helpers.assertEqual(clics2[1][1], 3, "case x")
  return helpers.assertEqual(clics2[1][2], 4, "case y")
end))
push(helpers.runTest("latrunculorum : niveau 5 bat niveau 1 (>= 4/6)", function()
  math.randomseed(20261010)
  local gagne5 = 0
  for partie = 1, 6 do
    local j = nouveau_jeu()
    local a = Ai.depuis_jeu(j)
    local niv = { }
    if partie % 2 == 1 then
      niv[1], niv[2] = 5, 1
    else
      niv[1], niv[2] = 1, 5
    end
    local id5 = niv[1] == 5 and 1 or 2
    for ply = 1, 600 do
      local f = a:fin()
      if f then
        local gagnant = f > 0 and a.trait or 3 - a.trait
        if gagnant == id5 then
          gagne5 = gagne5 + 1
        end
        break
      end
      local c = Recherche.meilleur_coup(a, {
        niveau = niv[a.trait]
      })
      if not c then
        break
      end
      a:jouer(c)
    end
  end
  print("  (niveau 5 gagne " .. tostring(gagne5) .. "/6)")
  return helpers.assertTrue(gagne5 >= 4, "niveau 5 gagne seulement " .. tostring(gagne5) .. "/6")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

local bxor
bxor = require("bit").bxor
local abs
abs = math.abs
local Zobrist = require("zobrist")
local MAT = 1000000
local DIAG = {
  {
    -1,
    -1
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
    1,
    1
  }
}
local idx
idx = function(n, x, y)
  return (y - 1) * n + x
end
local dans
dans = function(n, x, y)
  return x >= 1 and x <= n and y >= 1 and y <= n
end
local blanc
blanc = function(code)
  return code == 1 or code == 3
end
local adverse
adverse = function(a, b)
  return a > 0 and b > 0 and blanc(a) ~= blanc(b)
end
local directions_pion
directions_pion = function(est_blanc, recule)
  local dy = est_blanc and -1 or 1
  local dirs = {
    {
      -1,
      dy
    },
    {
      1,
      dy
    }
  }
  if recule then
    dirs[#dirs + 1] = {
      -1,
      -dy
    }
    dirs[#dirs + 1] = {
      1,
      -dy
    }
  end
  return dirs
end
local captures_possibles
captures_possibles = function(c, capt, n, x, y, code, recule, volante)
  local res = { }
  local est_prise
  est_prise = function(cx, cy)
    return capt[cy] and capt[cy][cx]
  end
  if code == 1 or code == 2 then
    local _list_0 = directions_pion(blanc(code), recule)
    for _index_0 = 1, #_list_0 do
      local d = _list_0[_index_0]
      local nx, ny = x + d[1], y + d[2]
      if dans(n, nx, ny) and not est_prise(nx, ny) then
        local t = c[idx(n, nx, ny)]
        if adverse(t, code) then
          local lx, ly = x + 2 * d[1], y + 2 * d[2]
          if dans(n, lx, ly) and c[idx(n, lx, ly)] == 0 and not est_prise(lx, ly) then
            res[#res + 1] = {
              dest = {
                lx,
                ly
              },
              prise = {
                nx,
                ny
              }
            }
          end
        end
      end
    end
  elseif volante then
    for _index_0 = 1, #DIAG do
      local d = DIAG[_index_0]
      local sx, sy = x + d[1], y + d[2]
      while dans(n, sx, sy) and c[idx(n, sx, sy)] == 0 do
        sx = sx + d[1]
        sy = sy + d[2]
      end
      if dans(n, sx, sy) and not est_prise(sx, sy) and adverse(c[idx(n, sx, sy)], code) then
        local lx, ly = sx + d[1], sy + d[2]
        while dans(n, lx, ly) and c[idx(n, lx, ly)] == 0 and not est_prise(lx, ly) do
          res[#res + 1] = {
            dest = {
              lx,
              ly
            },
            prise = {
              sx,
              sy
            }
          }
          lx = lx + d[1]
          ly = ly + d[2]
        end
      end
    end
  else
    for _index_0 = 1, #DIAG do
      local d = DIAG[_index_0]
      local nx, ny = x + d[1], y + d[2]
      if dans(n, nx, ny) and not est_prise(nx, ny) then
        local t = c[idx(n, nx, ny)]
        if adverse(t, code) then
          local lx, ly = x + 2 * d[1], y + 2 * d[2]
          if dans(n, lx, ly) and c[idx(n, lx, ly)] == 0 and not est_prise(lx, ly) then
            res[#res + 1] = {
              dest = {
                lx,
                ly
              },
              prise = {
                nx,
                ny
              }
            }
          end
        end
      end
    end
  end
  return res
end
local enum_chaines
enum_chaines = function(c, capt, n, x, y, code, recule, volante, chemin, prises, res)
  local hops = captures_possibles(c, capt, n, x, y, code, recule, volante)
  if #hops == 0 then
    res[#res + 1] = {
      chemin = (function()
        local _accum_0 = { }
        local _len_0 = 1
        for _index_0 = 1, #chemin do
          local p = chemin[_index_0]
          _accum_0[_len_0] = p
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)(),
      prises = (function()
        local _accum_0 = { }
        local _len_0 = 1
        for _index_0 = 1, #prises do
          local q = prises[_index_0]
          _accum_0[_len_0] = q
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)()
    }
    return 
  end
  for _index_0 = 1, #hops do
    local h = hops[_index_0]
    local oi = idx(n, x, y)
    local pi = idx(n, h.prise[1], h.prise[2])
    local di = idx(n, h.dest[1], h.dest[2])
    c[oi] = 0
    c[di] = code
    capt[h.prise[2]] = capt[h.prise[2]] or { }
    capt[h.prise[2]][h.prise[1]] = true
    chemin[#chemin + 1] = h.dest
    prises[#prises + 1] = h.prise
    enum_chaines(c, capt, n, h.dest[1], h.dest[2], code, recule, volante, chemin, prises, res)
    prises[#prises] = nil
    chemin[#chemin] = nil
    capt[h.prise[2]][h.prise[1]] = nil
    c[di] = 0
    c[oi] = code
  end
end
local cle_cache = { }
local cles
cles = function(n)
  local t = cle_cache[n]
  if not t then
    t = {
      pieces = Zobrist.table(n * n, 4),
      trait = Zobrist.table(1, 2)[1]
    }
    cle_cache[n] = t
  end
  return t
end
local AiCheckers = { }
AiCheckers.MAT = MAT
AiCheckers.__index = AiCheckers
AiCheckers.nouveau = function(opts)
  local taille = (opts and opts.taille) or 10
  local j = {
    N = taille,
    recule = taille == 10,
    volante = taille == 10,
    c = { },
    trait = 1,
    pile = { },
    h1 = 0,
    h2 = 0,
    Z = cles(taille)
  }
  for y = 1, taille do
    for x = 1, taille do
      j.c[idx(taille, x, y)] = 0
    end
  end
  for y = 1, taille / 2 - 1 do
    for x = 1, taille do
      if (x + y) % 2 == 1 then
        j.c[idx(taille, x, y)] = 2
      end
    end
  end
  for y = taille / 2 + 2, taille do
    for x = 1, taille do
      if (x + y) % 2 == 1 then
        j.c[idx(taille, x, y)] = 1
      end
    end
  end
  j.trait = 1
  setmetatable(j, AiCheckers)
  j:recalculer_hachage()
  return j
end
AiCheckers.depuis_jeu = function(eng)
  local n = eng.board_size
  local j = AiCheckers.nouveau({
    taille = n
  })
  for y = 1, n do
    for x = 1, n do
      local p = eng.board[y][x]
      j.c[idx(n, x, y)] = (p and p:type()) or 0
    end
  end
  j.trait = eng.turn
  j:recalculer_hachage()
  return j
end
AiCheckers.recalculer_hachage = function(self)
  local z = self.Z
  local h1, h2 = 0, 0
  for i = 1, self.N * self.N do
    local code = self.c[i]
    if code ~= 0 then
      h1 = bxor(h1, z.pieces[i][code][1])
      h2 = bxor(h2, z.pieces[i][code][2])
    end
  end
  h1 = bxor(h1, z.trait[self.trait][1])
  h2 = bxor(h2, z.trait[self.trait][2])
  self.h1, self.h2 = h1, h2
end
AiCheckers.maj = function(self, i, nouveau, entree)
  local ancien = self.c[i]
  if ancien == nouveau then
    return 
  end
  if ancien ~= 0 then
    self.h1 = bxor(self.h1, self.Z.pieces[i][ancien][1])
    self.h2 = bxor(self.h2, self.Z.pieces[i][ancien][2])
  end
  if nouveau ~= 0 then
    self.h1 = bxor(self.h1, self.Z.pieces[i][nouveau][1])
    self.h2 = bxor(self.h2, self.Z.pieces[i][nouveau][2])
  end
  self.c[i] = nouveau
  entree.mods[#entree.mods + 1] = {
    i,
    ancien
  }
end
AiCheckers.jouer = function(self, coup)
  local entree = {
    oldtrait = self.trait,
    oldh1 = self.h1,
    oldh2 = self.h2,
    mods = { }
  }
  self.pile[#self.pile + 1] = entree
  local x, y = coup.depart[1], coup.depart[2]
  local code = self.c[idx(self.N, x, y)]
  for i, hop in ipairs(coup.chemin) do
    local prise = coup.prises[i]
    self:maj(idx(self.N, x, y), 0, entree)
    if prise then
      self:maj(idx(self.N, prise[1], prise[2]), 0, entree)
    end
    self:maj(idx(self.N, hop[1], hop[2]), code, entree)
    x, y = hop[1], hop[2]
  end
  if code == 1 or code == 2 then
    local rangee = code == 1 and 1 or self.N
    if y == rangee then
      local nouveau = code == 1 and 3 or 4
      self:maj(idx(self.N, x, y), nouveau, entree)
    end
  end
  local ancien_trait = self.trait
  self.trait = 3 - self.trait
  self.h1 = bxor(self.h1, self.Z.trait[ancien_trait][1])
  self.h1 = bxor(self.h1, self.Z.trait[self.trait][1])
  self.h2 = bxor(self.h2, self.Z.trait[ancien_trait][2])
  self.h2 = bxor(self.h2, self.Z.trait[self.trait][2])
end
AiCheckers.annuler = function(self)
  local entree = self.pile[#self.pile]
  self.pile[#self.pile] = nil
  self.trait = entree.oldtrait
  self.h1 = entree.oldh1
  self.h2 = entree.oldh2
  for k = #entree.mods, 1, -1 do
    local m = entree.mods[k]
    self.c[m[1]] = m[2]
  end
end
AiCheckers.captures_completes = function(self)
  local res = { }
  local est_blanc = self.trait == 1
  local capt = { }
  for y = 1, self.N do
    for x = 1, self.N do
      local _continue_0 = false
      repeat
        local code = self.c[idx(self.N, x, y)]
        if not (code ~= 0 and blanc(code) == est_blanc) then
          _continue_0 = true
          break
        end
        if #captures_possibles(self.c, capt, self.N, x, y, code, self.recule, self.volante) > 0 then
          local sres = { }
          enum_chaines(self.c, capt, self.N, x, y, code, self.recule, self.volante, { }, { }, sres)
          for _index_0 = 1, #sres do
            local ch = sres[_index_0]
            res[#res + 1] = {
              depart = {
                x,
                y
              },
              chemin = ch.chemin,
              prises = ch.prises
            }
          end
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  if #res > 0 then
    local maxn = 0
    for _index_0 = 1, #res do
      local r = res[_index_0]
      maxn = math.max(maxn, #r.prises)
    end
    local filtres, vus = { }, { }
    for _index_0 = 1, #res do
      local r = res[_index_0]
      if #r.prises == maxn then
        local cle = tostring(r.depart[1]) .. "," .. tostring(r.depart[2])
        local _list_0 = r.chemin
        for _index_1 = 1, #_list_0 do
          local h = _list_0[_index_1]
          cle = cle .. tostring(h[1]) .. "," .. tostring(h[2])
        end
        if not (vus[cle]) then
          vus[cle] = true
          filtres[#filtres + 1] = r
        end
      end
    end
    return filtres
  else
    return res
  end
end
AiCheckers.coups_tactiques = function(self)
  return self:captures_completes()
end
AiCheckers.coups = function(self)
  local res = self:captures_completes()
  if #res > 0 then
    return res
  end
  local est_blanc = self.trait == 1
  for y = 1, self.N do
    for x = 1, self.N do
      local _continue_0 = false
      repeat
        local code = self.c[idx(self.N, x, y)]
        if not (code ~= 0 and blanc(code) == est_blanc) then
          _continue_0 = true
          break
        end
        if code == 1 or code == 2 then
          local dy = blanc(code) and -1 or 1
          local _list_0 = {
            -1,
            1
          }
          for _index_0 = 1, #_list_0 do
            local dx = _list_0[_index_0]
            local nx, ny = x + dx, y + dy
            if dans(self.N, nx, ny) and self.c[idx(self.N, nx, ny)] == 0 then
              res[#res + 1] = {
                depart = {
                  x,
                  y
                },
                chemin = {
                  {
                    nx,
                    ny
                  }
                },
                prises = { }
              }
            end
          end
        elseif self.volante then
          for _index_0 = 1, #DIAG do
            local d = DIAG[_index_0]
            local nx, ny = x + d[1], y + d[2]
            while dans(self.N, nx, ny) and self.c[idx(self.N, nx, ny)] == 0 do
              res[#res + 1] = {
                depart = {
                  x,
                  y
                },
                chemin = {
                  {
                    nx,
                    ny
                  }
                },
                prises = { }
              }
              nx = nx + d[1]
              ny = ny + d[2]
            end
          end
        else
          for _index_0 = 1, #DIAG do
            local d = DIAG[_index_0]
            local nx, ny = x + d[1], y + d[2]
            if dans(self.N, nx, ny) and self.c[idx(self.N, nx, ny)] == 0 then
              res[#res + 1] = {
                depart = {
                  x,
                  y
                },
                chemin = {
                  {
                    nx,
                    ny
                  }
                },
                prises = { }
              }
            end
          end
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  return res
end
AiCheckers.fin = function(self)
  if #self:coups() == 0 then
    return -MAT
  end
  return nil
end
AiCheckers.mobilite = function(self, joueur)
  local n = self.N
  local est_blanc = joueur == 1
  local k = 0
  for y = 1, n do
    for x = 1, n do
      local _continue_0 = false
      repeat
        local code = self.c[idx(n, x, y)]
        if not (code ~= 0 and blanc(code) == est_blanc) then
          _continue_0 = true
          break
        end
        if code == 1 or code == 2 then
          local dy = blanc(code) and -1 or 1
          local _list_0 = {
            -1,
            1
          }
          for _index_0 = 1, #_list_0 do
            local dx = _list_0[_index_0]
            if dans(n, x + dx, y + dy) and self.c[idx(n, x + dx, y + dy)] == 0 then
              k = k + 1
            end
          end
        elseif self.volante then
          for _index_0 = 1, #DIAG do
            local d = DIAG[_index_0]
            local nx, ny = x + d[1], y + d[2]
            while dans(n, nx, ny) and self.c[idx(n, nx, ny)] == 0 do
              k = k + 1
              nx = nx + d[1]
              ny = ny + d[2]
            end
          end
        else
          for _index_0 = 1, #DIAG do
            local d = DIAG[_index_0]
            local nx, ny = x + d[1], y + d[2]
            if dans(n, nx, ny) and self.c[idx(n, nx, ny)] == 0 then
              k = k + 1
            end
          end
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  return k
end
AiCheckers.evaluer = function(self)
  local n = self.N
  local centre = n / 2
  local sc = 0
  for y = 1, n do
    for x = 1, n do
      local _continue_0 = false
      repeat
        local code = self.c[idx(n, x, y)]
        if code == 0 then
          _continue_0 = true
          break
        end
        local v
        if code == 1 then
          v = 100 + 2 * (n - y)
        elseif code == 2 then
          v = 100 + 2 * (y - 1)
        elseif n == 8 then
          v = 300
        else
          v = 320
        end
        if (code == 1 and y == n) or (code == 2 and y == 1) then
          v = v + 5
        end
        if abs(x - centre) <= 1 and abs(y - centre) <= 1 then
          v = v + 4
        end
        if blanc(code) then
          sc = sc + v
        else
          sc = sc - v
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  sc = sc + (2 * (self:mobilite(1)) - 2 * (self:mobilite(2)))
  if self.trait == 1 then
    return sc
  else
    return -sc
  end
end
AiCheckers.hachage = function(self)
  return self.h1, self.h2
end
AiCheckers.ordre = function(self, coup)
  return 100 * #coup.prises
end
AiCheckers.vers_clics = function(self, coup)
  local clics = {
    coup.depart
  }
  local _list_0 = coup.chemin
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    clics[#clics + 1] = p
  end
  return clics
end
return AiCheckers

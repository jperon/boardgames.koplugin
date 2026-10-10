local clock
clock = os.clock
local Arene = { }
Arene._partie = function(fabrique, mod_n, mod_r, nouveau_premier, temps, profondeur, max_coups)
  local jeu = fabrique()
  local n_joue = nouveau_premier
  local coups = 0
  local sn = {
    noeuds = 0,
    ms = 0,
    prof = 0,
    recherche = 0
  }
  local sr = {
    noeuds = 0,
    ms = 0,
    prof = 0,
    recherche = 0
  }
  while true do
    local f = jeu:fin()
    if f ~= nil then
      if f > 0 then
        return (n_joue and "nouveau" or "ref"), coups, sn, sr
      elseif f < 0 then
        return (n_joue and "ref" or "nouveau"), coups, sn, sr
      else
        return "nul", coups, sn, sr
      end
    end
    local liste = jeu:coups()
    if #liste == 0 then
      return (n_joue and "ref" or "nouveau"), coups, sn, sr
    end
    local mod = n_joue and mod_n or mod_r
    local acc = n_joue and sn or sr
    local t0 = clock()
    local rech = mod.nouveau(jeu, {
      temps = temps,
      profondeur = profondeur
    })
    local coup = nil
    while true do
      local fini, c = rech:avancer(1e9)
      if fini then
        coup = c
        break
      end
    end
    acc.ms = acc.ms + ((clock() - t0) * 1000)
    acc.noeuds = acc.noeuds + rech.noeuds
    acc.prof = acc.prof + rech.profondeur_atteinte
    acc.recherche = acc.recherche + 1
    if coup == nil then
      return (n_joue and "ref" or "nouveau"), coups, sn, sr
    end
    jeu:jouer(coup)
    coups = coups + 1
    n_joue = not n_joue
    if coups >= max_coups then
      return "nul", coups, sn, sr
    end
  end
end
Arene.jouer = function(fabrique, mod_n, mod_r, opts)
  if opts == nil then
    opts = { }
  end
  local parties = opts.parties or 2
  local temps = opts.temps or 300
  local profondeur = opts.profondeur or 64
  local max_coups = opts.max_coups or 400
  local graine = opts.graine or 20261010
  local res = {
    nouveau = 0,
    ref = 0,
    nulles = 0,
    parties = parties,
    coups = 0,
    stats_n = {
      noeuds = 0,
      ms = 0,
      prof = 0,
      recherche = 0
    },
    stats_r = {
      noeuds = 0,
      ms = 0,
      prof = 0,
      recherche = 0
    }
  }
  for g = 1, parties do
    math.randomseed(graine + g)
    local gagnant, coups, sn, sr = Arene._partie(fabrique, mod_n, mod_r, (g % 2 == 1), temps, profondeur, max_coups)
    if gagnant == "nouveau" then
      res.nouveau = res.nouveau + 1
    elseif gagnant == "ref" then
      res.ref = res.ref + 1
    else
      res.nulles = res.nulles + 1
    end
    res.coups = res.coups + coups
    local _list_0 = {
      "noeuds",
      "ms",
      "prof",
      "recherche"
    }
    for _index_0 = 1, #_list_0 do
      local k = _list_0[_index_0]
      local _update_0 = k
      res.stats_n[_update_0] = res.stats_n[_update_0] + sn[k]
      local _update_1 = k
      res.stats_r[_update_1] = res.stats_r[_update_1] + sr[k]
    end
  end
  return res
end
Arene.ns = function(st)
  return st.ms > 0 and st.noeuds / (st.ms / 1000) or 0
end
Arene.prof_moy = function(st)
  return st.recherche > 0 and st.prof / st.recherche or 0
end
return Arene

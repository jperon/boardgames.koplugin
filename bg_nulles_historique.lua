local Pgn = require("bg_pgn")
local CoupsUci = require("coups_uci")
local Nulles
Nulles = require("bg_nulles").Nulles
local TYPES = {
  R = "K",
  D = "Q",
  T = "R",
  F = "B",
  C = "N",
  P = "P"
}
local ORIGINES = {
  {
    5,
    8
  },
  {
    1,
    8
  },
  {
    8,
    8
  },
  {
    5,
    1
  },
  {
    1,
    1
  },
  {
    8,
    1
  }
}
local Historique = { }
Historique.pieces = function(m)
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = m:pieces()
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    _accum_0[_len_0] = {
      type = TYPES[p._let],
      couleur = p.couleur,
      case_couleur = (p.position[1] + p.position[2]) % 2
    }
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
Historique.materiel_insuffisant = function(m)
  return Nulles.materiel_insuffisant(Historique.pieces(m))
end
local droits
droits = function(m)
  local r = { }
  for _index_0 = 1, #ORIGINES do
    local _des_0 = ORIGINES[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    local piece = m.plateau[y][x]
    local libre = piece and (piece._let == "R" or piece._let == "T") and not piece:bouge()
    r[#r + 1] = libre and "1" or "0"
  end
  return table.concat(r)
end
local cle
cle = function(m)
  local pep = m.prise_en_passant
  pep = pep and pep.position and tostring(pep.position[1]) .. "," .. tostring(pep.position[2]) or "-"
  return tostring(m:afficher()) .. "|" .. tostring(m.joueur) .. "|" .. tostring(droits(m)) .. "|" .. tostring(pep)
end
local repartir
repartir = function(h)
  local m = Pgn.nouveau_moteur()
  m:commencer()
  local suivi = Nulles.nouveau_suivi()
  suivi:ajouter(cle(m), false)
  h.moteur = m
  h.suivi = suivi
  h.coups = { }
  h.refuse = false
end
Historique.nouveau = function()
  local h = { }
  repartir(h)
  return h
end
local prolonge
prolonge = function(h, coups)
  if #coups < #h.coups then
    return false
  end
  for i, c in ipairs(h.coups) do
    if coups[i] ~= c then
      return false
    end
  end
  return true
end
local calculer
calculer = function(h, coups)
  if not (prolonge(h, coups)) then
    repartir(h)
  end
  if h.refuse then
    return nil
  end
  local m = h.moteur
  for i = #h.coups + 1, #coups do
    local uci = coups[i]
    local depart = CoupsUci.case_depuis_uci(uci:sub(1, 2))
    local piece = depart and m.plateau[depart[2]][depart[1]]
    local etait_pion = piece and piece._let == "P"
    local avant = #m:pieces()
    if not (Pgn.appliquer(m, uci)) then
      h.refuse = true
      return nil
    end
    h.coups[i] = uci
    h.suivi:ajouter(cle(m), (etait_pion or #m:pieces() < avant) and true or false)
  end
  if Historique.materiel_insuffisant(m) then
    return "materiel"
  elseif h.suivi:triple_repetition() then
    return "triple"
  elseif h.suivi:cinquante_coups() then
    return "cinquante"
  end
end
Historique.verdict = function(h, coups)
  local ok, res = pcall(calculer, h, coups)
  return ok and res or nil
end
return {
  Historique = Historique
}

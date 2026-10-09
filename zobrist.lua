local bxor, band, tobit
do
  local _obj_0 = require("bit")
  bxor, band, tobit = _obj_0.bxor, _obj_0.band, _obj_0.tobit
end
local generateur
generateur = function(graine)
  local etat = graine
  return function()
    etat = (etat * 1664525 + 1013904223) % 4294967296
    return tobit(etat)
  end
end
do
  local _with_0 = { }
  _with_0.table = function(n_cases, n_etats)
    local g = generateur(20261010)
    local _accum_0 = { }
    local _len_0 = 1
    for _ = 1, n_cases do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for _ = 1, n_etats do
          _accum_1[_len_1] = {
            g(),
            g()
          }
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end
  return _with_0
end

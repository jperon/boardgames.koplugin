local concat
concat = table.concat
local Analyse = { }
Analyse.SEUILS = {
  excellent = 0.02,
  bon = 0.05,
  imprecision = 0.10,
  erreur = 0.20,
  grand_ecart = 0.15
}
Analyse.CLASSES = {
  "brillant",
  "grand_coup",
  "meilleur",
  "excellent",
  "bon",
  "imprecision",
  "erreur",
  "gaffe",
  "occasion_manquee"
}
Analyse.CRITIQUES = {
  "brillant",
  "grand_coup",
  "occasion_manquee",
  "erreur",
  "gaffe"
}
Analyse.wp_depuis_cp = function(cp)
  return 1 / (1 + math.exp(-0.00368208 * cp))
end
Analyse.wp_depuis_score = function(score, echelle)
  return 1 / (1 + math.exp(-score / echelle))
end
local trait_alternatif
trait_alternatif = function(k)
  if k % 2 == 0 then
    return 1
  else
    return 2
  end
end
local classe_par_perte
classe_par_perte = function(perte)
  local s = Analyse.SEUILS
  if perte < s.excellent then
    return "excellent"
  else
    if perte < s.bon then
      return "bon"
    else
      if perte < s.imprecision then
        return "imprecision"
      else
        if perte < s.erreur then
          return "erreur"
        else
          return "gaffe"
        end
      end
    end
  end
end
local contient
contient = function(liste, valeur)
  for _, v in ipairs(liste) do
    if v == valeur then
      return true
    end
  end
  return false
end
Analyse.classer = function(evals, coups, opts)
  opts = opts or { }
  evals = evals or { }
  coups = coups or { }
  local trait = opts.trait or trait_alternatif
  local n = #coups
  local s = Analyse.SEUILS
  local annotations = { }
  local base = { }
  for k = 0, n - 1 do
    local ev = evals[k + 1]
    local suivant = evals[k + 2]
    local wp_avant = ev.wp
    local wp_apres = suivant.wp
    local perte = math.max(0, wp_avant + wp_apres - 1)
    local ann = {
      k = k,
      coup = coups[k + 1],
      meilleur = ev.meilleur,
      perte = perte,
      classe = nil,
      wp_avant = wp_avant,
      wp_apres = wp_apres
    }
    if ev.meilleur and coups[k + 1] == ev.meilleur then
      local ecart = ev.second_wp and wp_avant - ev.second_wp or nil
      if ecart and ecart >= s.grand_ecart then
        ann.classe = "grand_coup"
      else
        ann.classe = "meilleur"
      end
    else
      ann.classe = classe_par_perte(perte)
    end
    base[k] = ann.classe
    annotations[#annotations + 1] = ann
  end
  for k = 0, n - 1 do
    local ann = annotations[k + 1]
    local ratable = contient({
      "imprecision",
      "erreur",
      "gaffe"
    }, ann.classe)
    local precedente = contient({
      "erreur",
      "gaffe"
    }, base[k - 1])
    if ratable and precedente and ann.wp_avant >= 0.75 and ann.perte >= s.imprecision then
      ann.classe = "occasion_manquee"
    end
  end
  if opts.materiel then
    for k = 0, n - 1 do
      local ann = annotations[k + 1]
      local eligible = k + 2 <= n and contient({
        "meilleur",
        "grand_coup",
        "excellent"
      }, ann.classe)
      if eligible then
        local j = trait(k)
        local sacrifie = opts.materiel(k + 2, j) - opts.materiel(k, j) <= -2
        if sacrifie and ann.wp_avant < 0.90 and 1 - ann.wp_apres >= 0.45 then
          ann.classe = "brillant"
        end
      end
    end
  end
  return annotations
end
Analyse.domination = function(evals, trait)
  evals = evals or { }
  trait = trait or trait_alternatif
  local courbe = { }
  for i, ev in ipairs(evals) do
    local d = 2 * ev.wp - 1
    courbe[i] = trait(i - 1) == 1 and d or -d
  end
  return courbe
end
Analyse.critiques = function(annotations)
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = (annotations or { })
  for _index_0 = 1, #_list_0 do
    local a = _list_0[_index_0]
    if contient(Analyse.CRITIQUES, a.classe) then
      _accum_0[_len_0] = a
      _len_0 = _len_0 + 1
    end
  end
  return _accum_0
end
Analyse.FORMAT = "bg-analyse 1"
Analyse.PRECISION = "%.4f"
local nombre
nombre = function(v)
  return string.format(Analyse.PRECISION, v)
end
local decouper
decouper = function(ligne)
  if ligne == "" then
    return { }
  end
  local _accum_0 = { }
  local _len_0 = 1
  for c in (ligne .. "|"):gmatch("([^|]*)|") do
    _accum_0[_len_0] = c
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
Analyse.serialiser = function(resultat)
  local lignes = {
    Analyse.FORMAT
  }
  local annotations = (resultat or { }).annotations or { }
  local domination = (resultat or { }).domination
  if domination then
    lignes[#lignes + 1] = "domination " .. concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #domination do
        local v = domination[_index_0]
        _accum_0[_len_0] = nombre(v)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), "|")
  end
  for _index_0 = 1, #annotations do
    local a = annotations[_index_0]
    lignes[#lignes + 1] = "coup " .. concat({
      a.k,
      a.classe,
      nombre(a.perte),
      nombre(a.wp_avant),
      nombre(a.wp_apres),
      a.coup or "",
      a.meilleur or ""
    }, "|")
  end
  return concat(lignes, "\n")
end
Analyse.parser = function(texte)
  if not (texte) then
    return nil
  end
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in texte:gmatch("([^\n]+)") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  if #lignes == 0 then
    return nil
  end
  if not (lignes[1] == Analyse.FORMAT) then
    return nil
  end
  local domination = nil
  local annotations = { }
  for i = 2, #lignes do
    local l = lignes[i]
    if l:match("^domination ") then
      local bruts = decouper(l:sub(11))
      if #bruts > 0 then
        local valeurs = { }
        for _, v in ipairs(bruts) do
          local n = tonumber(v)
          if not (n) then
            return nil
          end
          valeurs[#valeurs + 1] = n
        end
        domination = valeurs
      end
    else
      if l:match("^coup ") then
        local c = decouper(l:sub(6))
        if not (#c == 7) then
          return nil
        end
        local k = tonumber(c[1])
        local perte = tonumber(c[3])
        local wp_avant = tonumber(c[4])
        local wp_apres = tonumber(c[5])
        if not (k and perte and wp_avant and wp_apres) then
          return nil
        end
        if not (contient(Analyse.CLASSES, c[2])) then
          return nil
        end
        annotations[#annotations + 1] = {
          k = k,
          classe = c[2],
          perte = perte,
          wp_avant = wp_avant,
          wp_apres = wp_apres,
          coup = c[6] ~= "" and c[6] or nil,
          meilleur = c[7] ~= "" and c[7] or nil
        }
      else
        return nil
      end
    end
  end
  return {
    annotations = annotations,
    domination = domination or { }
  }
end
return Analyse

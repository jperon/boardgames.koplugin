local BLANC = 1
local NOIR = 2
local COLS = 8
local ROWS = 16
local DEFAUTS = {
  bonis = {
    seuil = 100
  },
  corpore = {
    seuil = 8
  },
  lite = {
    seuil = 150,
    chiffres = 4
  },
  honore = {
    seuil = 100,
    pieces = 2
  },
  honore_lite = {
    seuil = 100,
    chiffres = 4,
    pieces = 2
  },
  proces = {
    seuil = 150,
    chiffres = 4
  },
  pyramide = { },
  magna = {
    geometrie = true
  },
  superieure = {
    geometrie = true
  },
  excellentissima = {
    geometrie = true
  }
}
local ORDRE = {
  "bonis",
  "corpore",
  "lite",
  "honore",
  "honore_lite",
  "proces",
  "pyramide",
  "magna",
  "superieure",
  "excellentissima"
}
local LIBELLES = {
  bonis = "De bonis : somme des captures",
  corpore = "De corpore : nombre de pièces",
  lite = "De lite : somme avec limite de chiffres",
  honore = "De honore : somme avec limite de pièces",
  honore_lite = "De honore lite : chiffres et pièces",
  proces = "De procès : alias de lite",
  pyramide = "Capture de la pyramide adverse",
  magna = "Magna : 3 pièces en progression",
  superieure = "Superieure : deux progressions",
  excellentissima = "Excellentissima : trois progressions"
}
local PARAMS = {
  seuil = {
    libelle = "Seuil",
    min = 1
  },
  chiffres = {
    libelle = "Chiffres max",
    min = 1
  },
  pieces = {
    libelle = "Pièces max",
    min = 1
  }
}
local fusion
fusion = function(cle, params)
  local conf = { }
  for k, v in pairs(DEFAUTS[cle] or { }) do
    conf[k] = v
  end
  if params then
    for k, v in pairs(params) do
      conf[k] = v
    end
  end
  return conf
end
local selection_depuis_config
selection_depuis_config = function(config)
  local sel = { }
  for _index_0 = 1, #ORDRE do
    local cle = ORDRE[_index_0]
    local conf = config and config[cle]
    if conf then
      sel[cle] = fusion(cle, conf)
    end
  end
  return sel
end
local compter
compter = function(selection)
  local n = 0
  for _ in pairs(selection or { }) do
    n = n + 1
  end
  return n
end
local valider
valider = function(selection)
  selection = selection or { }
  if compter(selection) == 0 then
    return false, "Choisissez au moins une condition de victoire."
  end
  local config = { }
  for _index_0 = 1, #ORDRE do
    local _continue_0 = false
    repeat
      local cle = ORDRE[_index_0]
      local params = selection[cle]
      if not (params) then
        _continue_0 = true
        break
      end
      local conf = fusion(cle, params)
      for k, v in pairs(conf) do
        if k == "geometrie" then
          if not (type(v) == "boolean") then
            return false, "Géométrie invalide pour « " .. tostring(cle) .. " »."
          end
        else
          local meta = PARAMS[k]
          if not (meta) then
            return false, "Paramètre inconnu « " .. tostring(k) .. " » (" .. tostring(cle) .. ")."
          end
          if type(v) ~= "number" or v ~= math.floor(v) or v < meta.min then
            return false, tostring(meta.libelle) .. " invalide pour « " .. tostring(cle) .. " » (entier ≥ " .. tostring(meta.min) .. ")."
          end
        end
      end
      config[cle] = conf
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return true, config
end
local construire
construire = function(selection)
  local ok, res = valider(selection)
  if not (ok) then
    error(res)
  end
  return res
end
local decrire
decrire = function(config)
  local res = { }
  config = config or { }
  for _index_0 = 1, #ORDRE do
    local _continue_0 = false
    repeat
      local cle = ORDRE[_index_0]
      local conf = config[cle]
      if not (conf) then
        _continue_0 = true
        break
      end
      local det = { }
      local _list_0 = {
        "seuil",
        "chiffres",
        "pieces"
      }
      for _index_1 = 1, #_list_0 do
        local k = _list_0[_index_1]
        if conf[k] then
          det[#det + 1] = tostring(PARAMS[k].libelle) .. " " .. tostring(conf[k])
        end
      end
      if cle == "magna" or cle == "superieure" or cle == "excellentissima" then
        det[#det + 1] = conf.geometrie == false and "sans géométrie" or "avec géométrie"
      end
      local suffixe = #det > 0 and " (" .. table.concat(det, ", ") .. ")" or ""
      res[#res + 1] = (LIBELLES[cle] or cle) .. suffixe
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return res
end
local defaut
defaut = function()
  return {
    bonis = {
      seuil = 100
    }
  }
end
local case_depuis_tap
case_depuis_tap = function(px, py, u)
  if u <= 0 then
    return nil
  end
  local x = math.floor(px / u) + 1
  local y = math.floor(py / u) + 1
  if x >= 1 and x <= COLS and y >= 1 and y <= ROWS then
    return {
      x,
      y
    }
  end
  return nil
end
local destinations
destinations = function(jeu, x, y)
  local res = { }
  local index = { }
  local _list_0 = jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local c = _list_0[_index_0]
      if not (c.type == "mouvement") then
        _continue_0 = true
        break
      end
      if not (c.depart[1] == x and c.depart[2] == y) then
        _continue_0 = true
        break
      end
      if c.victimes_avant and #c.victimes_avant > 0 then
        _continue_0 = true
        break
      end
      local k = c.arrivee[1] .. "," .. c.arrivee[2]
      local e = index[k]
      if not (e) then
        e = {
          x = c.arrivee[1],
          y = c.arrivee[2],
          capture = false,
          sans_capture = false,
          coups = { }
        }
        index[k] = e
        res[#res + 1] = e
      end
      table.insert(e.coups, c)
      if #c.victimes > 0 then
        e.capture = true
      else
        e.sans_capture = true
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  for _index_0 = 1, #res do
    local e = res[_index_0]
    local rang = { }
    for i, c in ipairs(e.coups) do
      rang[c] = i
    end
    table.sort(e.coups, function(a, b)
      local pa = #a.victimes > 0 and 1 or 0
      local pb = #b.victimes > 0 and 1 or 0
      if pa ~= pb then
        return pa < pb
      end
      return rang[a] < rang[b]
    end)
  end
  table.sort(res, function(a, b)
    return a.y ~= b.y and a.y < b.y or (a.y == b.y and a.x < b.x)
  end)
  return res
end
local piece_du_trait
piece_du_trait = function(jeu, x, y)
  local p = jeu:piece(x, y)
  return p and p.couleur == jeu.trait or false
end
local retours_par_piece
retours_par_piece = function(jeu)
  local map = { }
  local _list_0 = jeu:coups_complets()
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local c = _list_0[_index_0]
      if not (c.type == "retour") then
        _continue_0 = true
        break
      end
      local entry = c.choix.entry
      local lst = map[entry]
      if not (lst) then
        lst = { }
        map[entry] = lst
      end
      lst[#lst + 1] = {
        x = c.arrivee[1],
        y = c.arrivee[2],
        coup = c
      }
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return map
end
local reserve_du_trait
reserve_du_trait = function(jeu)
  return jeu.reserve[jeu.trait] or { }
end
local conseil_destination
conseil_destination = function(dests, x, y)
  for _index_0 = 1, #dests do
    local d = dests[_index_0]
    if d.x == x and d.y == y then
      local coups = d.coups or { }
      if #coups == 0 then
        return nil
      end
      if #coups == 1 then
        return coups[1]
      end
      return {
        choix = coups,
        capture = d.capture
      }
    end
  end
  return nil
end
local compte_reserves
compte_reserves = function(jeu)
  return {
    #(jeu.reserve[BLANC] or { }),
    #(jeu.reserve[NOIR] or { })
  }
end
local noms_couleur = {
  [BLANC] = "Blancs",
  [NOIR] = "Noirs"
}
local texte_etat
texte_etat = function(jeu, opts)
  opts = opts or { }
  local lignes = { }
  local g = jeu:vainqueur()
  if g ~= nil then
    if g == "nul" then
      lignes[#lignes + 1] = "Partie nulle" .. tostring(jeu:raison_fin() == "nul" and "" or "") .. "."
    else
      local raison = jeu:raison_fin() or "?"
      lignes[#lignes + 1] = "Victoire des " .. tostring(noms_couleur[g]) .. " (" .. tostring(raison) .. ")."
    end
  else
    local trait = "aux " .. tostring(noms_couleur[jeu.trait])
    if opts.machine and opts.couleur_humain and jeu.trait ~= opts.couleur_humain then
      lignes[#lignes + 1] = "Trait " .. tostring(trait) .. " — la machine réfléchit…"
    else
      lignes[#lignes + 1] = "Trait " .. tostring(trait) .. "."
    end
  end
  local reserves = compte_reserves(jeu)
  local b, n = reserves[1], reserves[2]
  lignes[#lignes + 1] = "Réserve : " .. tostring(b) .. " blanc(s), " .. tostring(n) .. " noir(s)."
  local _list_0 = decrire(opts.victoires)
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    lignes[#lignes + 1] = l
  end
  if opts.message and opts.message ~= "" then
    lignes[#lignes + 1] = opts.message
  end
  return table.concat(lignes, "\n")
end
local LETTRE = {
  rond = "R",
  triangle = "T",
  carre = "C",
  pyramide = "P"
}
local etiquette_piece
etiquette_piece = function(p)
  if not (p) then
    return ""
  end
  if p.forme == "pyramide" then
    local vals
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = p.etages
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = tostring(LETTRE[e.forme]) .. tostring(e.valeur)
        _len_0 = _len_0 + 1
      end
      vals = _accum_0
    end
    return "P{" .. table.concat(vals, "+") .. "}"
  else
    return tostring(LETTRE[p.forme]) .. tostring(p.valeur)
  end
end
return {
  BLANC = BLANC,
  NOIR = NOIR,
  COLS = COLS,
  ROWS = ROWS,
  DEFAUTS = DEFAUTS,
  ORDRE = ORDRE,
  LIBELLES = LIBELLES,
  PARAMS = PARAMS,
  selection_depuis_config = selection_depuis_config,
  valider = valider,
  construire = construire,
  decrire = decrire,
  defaut = defaut,
  compter = compter,
  fusion = fusion,
  case_depuis_tap = case_depuis_tap,
  destinations = destinations,
  piece_du_trait = piece_du_trait,
  retours_par_piece = retours_par_piece,
  reserve_du_trait = reserve_du_trait,
  conseil_destination = conseil_destination,
  compte_reserves = compte_reserves,
  texte_etat = texte_etat,
  etiquette_piece = etiquette_piece,
  noms_couleur = noms_couleur
}

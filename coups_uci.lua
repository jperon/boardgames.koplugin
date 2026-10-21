local char
char = string.char
local insert
insert = table.insert
local CoupsUci = { }
CoupsUci.lettre_promotion = {
  D = "q",
  T = "r",
  F = "b",
  C = "n"
}
CoupsUci.case_depuis_uci = function(case)
  if not (type(case) == "string" and #case == 2) then
    return nil
  end
  local fichier = case:sub(1, 1):lower():byte() - 96
  local rangee = tonumber(case:sub(2, 2))
  if not (fichier >= 1 and fichier <= 8 and rangee and rangee >= 1 and rangee <= 8) then
    return nil
  end
  return {
    fichier,
    9 - rangee
  }
end
CoupsUci.uci_depuis_case = function(pos)
  if not (type(pos) == "table") then
    return nil
  end
  local x, y = pos[1], pos[2]
  if not (x and y and x >= 1 and x <= 8 and y >= 1 and y <= 8) then
    return nil
  end
  return tostring(char(x + 96)) .. tostring(9 - y)
end
CoupsUci.vers_uci = function(depart, arrivee, promotion)
  local d = CoupsUci.uci_depuis_case(depart)
  local a = CoupsUci.uci_depuis_case(arrivee)
  if not (d and a) then
    return nil
  end
  local suffixe = ""
  if promotion then
    if type(promotion) == "string" then
      suffixe = promotion:lower()
    elseif promotion._let then
      suffixe = CoupsUci.lettre_promotion[promotion._let] or "q"
    end
  end
  return tostring(d) .. tostring(a) .. tostring(suffixe)
end
CoupsUci.vers_uci_roque_960 = function(jeu, piece, arrivee)
  if not (jeu and jeu.chess960 and piece and piece.roi and piece.position) then
    return nil
  end
  local ok, prise, roque = jeu:verifier_coup(arrivee, piece, true, false, jeu.sans_verification)
  if not (ok and type(roque) == "table" and roque._let == "T" and roque.couleur == piece.couleur and roque.position) then
    return nil
  end
  return CoupsUci.vers_uci(piece.position, roque.position)
end
CoupsUci.coup_historique_vers_uci = function(coup)
  if not (type(coup) == "string") then
    return nil
  end
  local let, depart, arrivee = coup:match("^(%a)(%a%d)[%-x](%a%d)$")
  if not (let and depart and arrivee) then
    return nil
  end
  local d = CoupsUci.case_depuis_uci(depart)
  local a = CoupsUci.case_depuis_uci(arrivee)
  if not (d and a) then
    return nil
  end
  local uci = tostring(depart) .. tostring(arrivee)
  if let:upper() == "P" and a[2] == 1 then
    uci = uci .. "q"
  end
  return uci
end
CoupsUci.historique_vers_uci = function(historique)
  local liste = { }
  if not (type(historique) == "table") then
    return liste
  end
  for _index_0 = 1, #historique do
    local entree = historique[_index_0]
    if type(entree) == "table" then
      for _index_1 = 1, #entree do
        local coup = entree[_index_1]
        local uci = CoupsUci.coup_historique_vers_uci(coup)
        if uci then
          insert(liste, uci)
        end
      end
    else
      local uci = CoupsUci.coup_historique_vers_uci(entree)
      if uci then
        insert(liste, uci)
      end
    end
  end
  return liste
end
CoupsUci.classe_promotion = function(jeu, lettre)
  if not (type(lettre) == "string") then
    return nil
  end
  local classes = {
    q = jeu.Dame,
    r = jeu.Tour,
    b = jeu.Fou,
    n = jeu.Cavalier
  }
  return classes[lettre:lower()]
end
CoupsUci.appliquer = function(jeu, uci)
  if not (type(uci) == "string" and #uci >= 4) then
    return nil, "coup UCI vide"
  end
  local depart = CoupsUci.case_depuis_uci(uci:sub(1, 2))
  local arrivee = CoupsUci.case_depuis_uci(uci:sub(3, 4))
  if not (depart and arrivee) then
    return nil, "coup UCI invalide : " .. tostring(uci)
  end
  local case_depart = uci:sub(1, 2)
  if not (jeu.plateau and jeu.plateau[depart[2]] and jeu.plateau[depart[2]][depart[1]]) then
    return nil, "aucune pièce en " .. tostring(case_depart)
  end
  if not (jeu:toucher(depart)) then
    return nil, "pièce non sélectionnable en " .. tostring(case_depart)
  end
  if not (jeu:toucher(arrivee)) then
    return nil, "coup refusé par les règles : " .. tostring(uci)
  end
  if jeu.a_promouvoir then
    local lettre = uci:sub(5, 5)
    if lettre == "" then
      lettre = "q"
    end
    local classe = CoupsUci.classe_promotion(jeu, lettre)
    if not (classe) then
      return nil, "promotion inconnue : " .. tostring(lettre)
    end
    jeu.a_promouvoir:promouvoir(classe)
    jeu.a_promouvoir = nil
    return true, lettre
  end
  return true, nil
end
CoupsUci.ecran_vers_jeu = function(colonne, rangee, retourne)
  if not (colonne and rangee) then
    return nil
  end
  if retourne then
    return {
      9 - colonne,
      9 - rangee
    }
  else
    return {
      colonne,
      rangee
    }
  end
end
CoupsUci.jeu_vers_ecran = function(pos, retourne)
  if not (type(pos) == "table" and pos[1] and pos[2]) then
    return nil
  end
  local x, y = pos[1], pos[2]
  if retourne then
    return {
      9 - x,
      9 - y
    }
  else
    return {
      x,
      y
    }
  end
end
return CoupsUci

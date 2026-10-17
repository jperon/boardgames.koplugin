local Annotations = { }
Annotations.CLASSE_FR = {
  meilleur = "meilleur coup",
  excellent = "excellent",
  bon = "bon coup",
  imprecision = "imprécision",
  erreur = "erreur",
  gaffe = "gaffe",
  grand_coup = "grand coup",
  occasion_manquee = "occasion manquée",
  brillant = "brillant"
}
Annotations.nombre_fr = function(v)
  local s = string.format("%.2f", tonumber(v) or 0)
  s = s:gsub("%.", ",")
  return s == "0,00" and s or "−" .. s
end
Annotations.libelle_classe = function(a)
  if not (a and a.classe) then
    return nil
  end
  return tostring(Annotations.CLASSE_FR[a.classe] or a.classe) .. " (" .. tostring(Annotations.nombre_fr(a.perte)) .. ")"
end
return {
  Annotations = Annotations
}

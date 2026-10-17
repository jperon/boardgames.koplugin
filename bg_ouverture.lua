local floor, max
do
  local _obj_0 = math
  floor, max = _obj_0.floor, _obj_0.max
end
local Ouverture = { }
Ouverture.defauts = {
  niveau = 5,
  joueur = 1
}
Ouverture.echelle_defaut = {
  min = 1,
  max = 10,
  pas = 1,
  defaut = 5,
  libelle = "niveau"
}
Ouverture.echelle_elo = {
  min = 1350,
  max = 2850,
  pas = 50,
  defaut = 1800,
  libelle = "Elo"
}
Ouverture.echelle_propre = function(e)
  e = e or Ouverture.echelle_defaut
  return {
    min = e.min or Ouverture.echelle_defaut.min,
    max = e.max or Ouverture.echelle_defaut.max,
    pas = e.pas or Ouverture.echelle_defaut.pas,
    defaut = e.defaut or Ouverture.echelle_defaut.defaut,
    libelle = e.libelle or Ouverture.echelle_defaut.libelle
  }
end
Ouverture.niveau_borne = function(echelle, n)
  local e = Ouverture.echelle_propre(echelle)
  n = tonumber(n)
  if n == nil then
    return e.defaut
  else
    n = floor(n)
    n = max(e.min, n)
    local k = floor((n - e.min) / e.pas + 0.5)
    local v = e.min + k * e.pas
    if v > e.max then
      return e.max
    else
      return v
    end
  end
end
Ouverture.niveau_propre = function(echelle, n)
  local e = Ouverture.echelle_propre(echelle)
  n = tonumber(n)
  if n == nil or floor(n) < e.min or floor(n) > e.max then
    return e.defaut
  else
    return Ouverture.niveau_borne(e, n)
  end
end
Ouverture.libelle_niveau = function(echelle, n)
  local e = Ouverture.echelle_propre(echelle)
  local debut = e.libelle:sub(1, 1)
  if debut:match("%l") then
    debut = debut:upper()
  end
  return tostring(debut) .. tostring(e.libelle:sub(2)) .. " : " .. tostring(Ouverture.niveau_propre(e, n))
end
Ouverture.choisir = function(opts)
  opts = opts or { }
  local defauts = opts.defauts or { }
  if opts.existe and not opts.finie then
    return {
      mode = "reprendre",
      config = opts.config
    }
  else
    return {
      mode = "nouvelle_humaine",
      config = {
        machine = false,
        joueur = Ouverture.camp_depuis_couleur(defauts.couleur),
        niveau = Ouverture.niveau_propre(opts.echelle, defauts.niveau)
      }
    }
  end
end
Ouverture.camp_depuis_couleur = function(couleur, tirage)
  if couleur == "noirs" then
    return 2
  end
  if couleur == "hasard" then
    return (tirage or math.random)(1, 2)
  end
  return 1
end
Ouverture.doit_confirmer = function(opts)
  opts = opts or { }
  local n = opts.coups_joues or 0
  return n > 0 and not opts.finie
end
Ouverture.bouton_nouvelle_partie = function(opts)
  opts = opts or { }
  local Button = require("ui/widget/button")
  return Button:new({
    text = opts.texte or "Nouvelle partie",
    callback = opts.rappel,
    bordersize = opts.bordersize or 1,
    padding = opts.padding or 5
  })
end
local Reglages = { }
Reglages.defauts = {
  niveau = 5,
  joueur = 1,
  aide = {
    j1 = false,
    j2 = false
  },
  un_joueur = false,
  couleur = "blancs",
  analyse_fond = true,
  eval_coup = false,
  meilleur_coup = false
}
Reglages.couleur_propre = function(c)
  if c == "noirs" or c == "hasard" then
    return c
  else
    return "blancs"
  end
end
Reglages.data_dir = nil
Reglages.new_settings = nil
Reglages.nom_fichier = function(nom_jeu)
  return "bg_reglages_" .. tostring(nom_jeu) .. ".lua"
end
Reglages.repertoire = function()
  return Reglages.data_dir or (require("datastorage")):getDataDir()
end
Reglages.chemin = function(nom_jeu)
  return tostring(Reglages.repertoire()) .. "/" .. tostring(Reglages.nom_fichier(nom_jeu))
end
Reglages.ouvrir = function(nom_jeu)
  local chemin = Reglages.chemin(nom_jeu)
  if Reglages.new_settings then
    return Reglages.new_settings(chemin)
  else
    return (require("luasettings")):open(chemin)
  end
end
Reglages.charger = function(nom_jeu, echelle)
  local s = Reglages.ouvrir(nom_jeu)
  local r = { }
  local _list_0 = {
    "niveau",
    "joueur",
    "victoires",
    "delai",
    "aide",
    "un_joueur",
    "couleur",
    "analyse_fond",
    "eval_coup",
    "meilleur_coup"
  }
  for _index_0 = 1, #_list_0 do
    local cle = _list_0[_index_0]
    local v = s:readSetting(cle)
    if v ~= nil then
      r[cle] = v
    end
  end
  if echelle then
    r.niveau = Ouverture.niveau_propre(echelle, r.niveau)
  end
  if r.niveau == nil then
    r.niveau = Reglages.defauts.niveau
  end
  if r.joueur == nil then
    r.joueur = Reglages.defauts.joueur
  end
  r.aide = Reglages.aide_propre(r.aide)
  if not (r.un_joueur == true) then
    r.un_joueur = false
  end
  r.couleur = Reglages.couleur_propre(r.couleur)
  r.analyse_fond = Reglages.analyse_fond_propre(r.analyse_fond)
  r.eval_coup = Reglages.bouton_propre(r.eval_coup)
  r.meilleur_coup = Reglages.bouton_propre(r.meilleur_coup)
  return r
end
Reglages.aide_propre = function(a)
  if a and type(a) == "table" then
    return {
      j1 = a.j1 and true or false,
      j2 = a.j2 and true or false
    }
  else
    return {
      j1 = false,
      j2 = false
    }
  end
end
Reglages.analyse_fond_propre = function(a)
  if a == false then
    return false
  else
    return true
  end
end
Reglages.bouton_propre = function(a)
  if a == true then
    return true
  else
    return false
  end
end
Reglages.sauver = function(nom_jeu, valeurs)
  local s = Reglages.ouvrir(nom_jeu)
  for cle, v in pairs((valeurs or { })) do
    s:saveSetting(cle, v)
  end
  if s.flush then
    s:flush()
  end
  if s.close then
    s:close()
  end
  return true
end
return {
  Ouverture = Ouverture,
  Reglages = Reglages
}

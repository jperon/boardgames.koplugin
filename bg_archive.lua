local Archive = { }
local Partie = require("bg_partie")
Archive.data_dir = nil
Archive.maintenant = nil
Archive.repertoire = function()
  return Archive.data_dir or (require("datastorage")):getDataDir()
end
Archive.dossier = function(jeu)
  return tostring(Archive.repertoire()) .. "/bg_parties/" .. tostring(jeu)
end
local deux_chiffres
deux_chiffres = function(n)
  local s = tostring(n)
  if #s < 2 then
    s = "0" .. tostring(s)
  end
  return s
end
Archive.nom_fichier = function(jeu, t)
  local base = tostring(deux_chiffres(t.year)) .. tostring(deux_chiffres(t.month)) .. tostring(deux_chiffres(t.day)) .. "-" .. tostring(deux_chiffres(t.hour)) .. tostring(deux_chiffres(t.min)) .. tostring(deux_chiffres(t.sec))
  local suffixe = 1
  while true do
    local nom = suffixe == 1 and base or tostring(base) .. "-" .. tostring(suffixe)
    local chemin = tostring(Archive.dossier(jeu)) .. "/" .. tostring(nom) .. ".bgp"
    if io.open(chemin, "r") == nil then
      return chemin
    end
    suffixe = suffixe + 1
  end
end
Archive.sauver = function(partie)
  local p = Partie.nouvelle(partie)
  if not (p.jeu and #tostring(p.jeu) > 0) then
    return nil, "partie sans nom de jeu"
  end
  if tostring(p.jeu):match("[/%s]") then
    return nil, "nom de jeu invalide : " .. tostring(tostring(p.jeu))
  end
  local dossier = Archive.dossier(p.jeu)
  os.execute("mkdir -p \"" .. tostring(dossier) .. "\"")
  local chemin = Archive.nom_fichier(p.jeu, (Archive.maintenant or os.date)("*t"))
  local texte = Partie.serialiser(p)
  local f, err = io.open(chemin, "w")
  if not (f) then
    return nil, "écriture impossible : " .. tostring(tostring(err))
  end
  f:write(texte)
  f:close()
  return chemin
end
Archive.decomposer = function(nom)
  local base, suffixe = nom:match("^(%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d)%-(%d+)%.bgp$")
  if base then
    return base, tonumber(suffixe)
  end
  base = nom:match("^(%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d)%.bgp$")
  if base then
    return base, 1
  end
  return nil
end
Archive.lister = function(jeu)
  local dossier = Archive.dossier(jeu)
  local brut = ""
  local p = io.popen("ls -1 \"" .. tostring(dossier) .. "\" 2>/dev/null")
  if p then
    brut = p:read("*a")
    p:close()
  end
  local noms = { }
  for nom in brut:gmatch("[^\n]+") do
    if nom:match("%.bgp$") then
      noms[#noms + 1] = nom
    end
  end
  table.sort(noms, function(a, b)
    local ha, ra = Archive.decomposer(a)
    local hb, rb = Archive.decomposer(b)
    if ha and hb then
      if ha > hb then
        return true
      end
      if ha < hb then
        return false
      end
      return ra > rb
    end
    if not ha and hb then
      return true
    end
    if ha and not hb then
      return false
    end
    return a > b
  end)
  local liste = { }
  for _index_0 = 1, #noms do
    local nom = noms[_index_0]
    local chemin = tostring(dossier) .. "/" .. tostring(nom)
    local err
    p, err = Archive.lire(chemin)
    liste[#liste + 1] = {
      chemin = chemin,
      partie = p,
      erreur = err
    }
  end
  return liste
end
Archive.lire = function(chemin)
  local f = io.open(chemin, "r")
  if not (f) then
    return nil, "fichier illisible : " .. tostring(tostring(chemin))
  end
  local texte = f:read("*a")
  f:close()
  local p, err = Partie.parser(texte)
  if not (p) then
    return nil, err or "partie illisible : " .. tostring(tostring(chemin))
  end
  return p
end
Archive.supprimer = function(chemin)
  if os.remove(chemin) then
    return true
  end
  return nil, "suppression impossible : " .. tostring(tostring(chemin))
end
return Archive

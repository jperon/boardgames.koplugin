local Archive = require("bg_archive")
local Ouverture = require("bg_ouverture").Ouverture
local Parties = { }
Parties.max_lignes = 25
local deux_chiffres
deux_chiffres = function(n)
  local s = tostring(n)
  if #s < 2 then
    s = "0" .. tostring(s)
  end
  return s
end
Parties.horodatage = function(t)
  return tostring(deux_chiffres(t.year)) .. tostring(deux_chiffres(t.month)) .. tostring(deux_chiffres(t.day)) .. "-" .. tostring(deux_chiffres(t.hour)) .. tostring(deux_chiffres(t.min)) .. tostring(deux_chiffres(t.sec))
end
local maintenant
maintenant = function()
  return (Archive.maintenant or os.date)("*t")
end
Parties.dossier_export = function()
  return tostring(Archive.repertoire()) .. "/bg_export"
end
Parties.nom_export = function(jeu, horodatage, extension)
  return tostring(jeu) .. "-" .. tostring(horodatage) .. "." .. tostring(extension)
end
local formats_de
formats_de = function(base)
  local f = base.def.formats_echange
  if type(f) == "function" then
    return f() or { }
  elseif type(f) == "table" then
    return f
  else
    return { }
  end
end
local formater_date
formater_date = function(date)
  if date then
    local y, m, j, h, mi = date:match("^(%d%d%d%d)(%d%d)(%d%d)%-(%d%d)(%d%d)%d%d$")
    if y then
      return tostring(y) .. "-" .. tostring(m) .. "-" .. tostring(j) .. " " .. tostring(h) .. ":" .. tostring(mi)
    else
      return date
    end
  else
    return "?"
  end
end
local machine_ou_humain
machine_ou_humain = function(nom)
  return nom ~= nil and (nom == "Humain" or nom:match("^Machine") ~= nil)
end
local adversaire
adversaire = function(partie)
  local cfg = partie.config or { }
  if partie.blancs and partie.noirs and not (machine_ou_humain(partie.blancs) and machine_ou_humain(partie.noirs)) then
    return tostring(partie.blancs) .. " – " .. tostring(partie.noirs)
  elseif cfg.machine then
    return "Machine (niveau " .. tostring(cfg.niveau or 5) .. ")"
  else
    return "Humain"
  end
end
Parties.libelle = function(entree)
  local p = entree.partie
  if not (p) then
    local nom = (entree.chemin or ""):match("([^/]*)$" or tostring(entree.chemin))
    nom = nom:gsub("%.bgp$", "")
    return tostring(formater_date(nom)) .. " · illisible"
  end
  local n = #p.coups
  local pluriel
  if n > 1 then
    pluriel = "coups"
  else
    pluriel = "coup"
  end
  return tostring(formater_date(p.date)) .. " · " .. tostring(adversaire(p)) .. " · " .. tostring(p.resultat) .. " · " .. tostring(n) .. " " .. tostring(pluriel)
end
Parties.lister_echanges = function(base)
  local formats = formats_de(base)
  local dossier = Parties.dossier_export()
  local brut = ""
  local p = io.popen("ls -1 \"" .. tostring(dossier) .. "\" 2>/dev/null")
  if p then
    brut = p:read("*a")
    p:close()
  end
  local liste = { }
  for nom in brut:gmatch("[^\n]+") do
    local _continue_0 = false
    repeat
      local ext = nom:match("%.([%w]+)$")
      if not (ext) then
        _continue_0 = true
        break
      end
      for _index_0 = 1, #formats do
        local f = formats[_index_0]
        if f.extension == ext then
          liste[#liste + 1] = {
            nom = nom,
            chemin = tostring(dossier) .. "/" .. tostring(nom),
            format = f
          }
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return liste
end
Parties.ouvrir = function(base)
  local UIManager = require("ui/uimanager")
  local ButtonDialog = require("ui/widget/buttondialog")
  local ConfirmBox = require("ui/widget/confirmbox")
  local InfoMessage = require("ui/widget/infomessage")
  local archiver, confirmer_reprise, reprendre, rejouer, analyser, analyser_courante, exporter, choisir_format, importer_fichier, importer, confirmer_suppression, actions
  local dialog = nil
  local fermer
  fermer = function()
    if dialog then
      UIManager:close(dialog)
      dialog = nil
    end
    return true
  end
  local message
  message = function(t)
    return UIManager:show(InfoMessage:new({
      text = t,
      modal = true
    }))
  end
  local liste = nil
  local rafraichir
  rafraichir = function()
    fermer()
    local lignes = { }
    liste = Archive.lister(base.def.nom)
    if #liste > Parties.max_lignes then
      local nb = #liste - Parties.max_lignes
      local s = nb > 1 and "s" or ""
      lignes[#lignes + 1] = {
        {
          text = "… " .. tostring(nb) .. " partie" .. tostring(s) .. " plus ancienne" .. tostring(s) .. " non affichée" .. tostring(s),
          callback = function() end
        }
      }
      do
        local _accum_0 = { }
        local _len_0 = 1
        for i, e in ipairs(liste) do
          if i <= Parties.max_lignes then
            _accum_0[_len_0] = e
            _len_0 = _len_0 + 1
          end
        end
        liste = _accum_0
      end
    end
    for _index_0 = 1, #liste do
      local e = liste[_index_0]
      lignes[#lignes + 1] = {
        {
          text = (Parties.libelle(e)),
          callback = function()
            return actions(e)
          end
        }
      }
    end
    lignes[#lignes + 1] = {
      {
        text = "Analyser la partie en cours",
        callback = function()
          return analyser_courante()
        end
      }
    }
    lignes[#lignes + 1] = {
      {
        text = "Archiver la partie en cours",
        callback = function()
          return archiver()
        end
      }
    }
    if #formats_de(base) > 0 then
      lignes[#lignes + 1] = {
        {
          text = "Importer…",
          callback = function()
            return importer()
          end
        }
      }
    end
    dialog = ButtonDialog:new({
      title = "Parties — " .. tostring(base.def.titre),
      modal = true,
      buttons = lignes
    })
    UIManager:show(dialog)
    return dialog
  end
  archiver = function()
    fermer()
    local chemin, err = base:archiver()
    if chemin then
      message("Partie archivée :\n" .. tostring(chemin))
      rafraichir()
    else
      message("Archivage impossible : " .. tostring(err or "erreur inconnue"))
    end
    return true
  end
  confirmer_reprise = function(partie)
    fermer()
    local ok, err = base:reprendre(partie)
    if ok then
      message("Partie reprise.")
    else
      message("Reprise impossible : " .. tostring(err or "partie illisible"))
    end
    rafraichir()
    return true
  end
  reprendre = function(partie)
    fermer()
    local finie = (base.def).est_finie
    if Ouverture.doit_confirmer({
      coups_joues = base:coups_joues(),
      finie = finie()
    }) then
      UIManager:show(ConfirmBox:new({
        text = "Abandonner la partie en cours ?",
        ok_text = "Reprendre",
        cancel_text = "Annuler",
        modal = true,
        ok_callback = function()
          return confirmer_reprise(partie)
        end
      }))
    else
      confirmer_reprise(partie)
    end
    return true
  end
  rejouer = function(partie)
    fermer()
    local ok, Visionneuse = pcall(require, "bg_visionneuse")
    if ok and Visionneuse and Visionneuse.ouvrir then
      Visionneuse.ouvrir(base, partie)
    else
      message("Visionneuse : bientôt disponible.")
    end
    return true
  end
  analyser = function(partie)
    fermer()
    local ok, AnalyseUi = pcall(require, "bg_analyse_ui")
    if ok and AnalyseUi and AnalyseUi.lancer then
      local session, err = AnalyseUi.lancer(base, partie, {
        fin = function(resultat, erreur)
          if erreur then
            return message(erreur)
          end
        end
      })
      if not (session) then
        message("Analyse impossible : " .. tostring(err or "erreur inconnue"))
      end
      local _scrap_0 = session
    else
      message("Analyse indisponible")
    end
    return true
  end
  analyser_courante = function()
    return analyser(base:partie_courante())
  end
  exporter = function(partie, format)
    fermer()
    local texte, err = base.def.convertir_export(format.id, partie)
    if not (texte) then
      message("Export impossible : " .. tostring(err or "format inconnu"))
      return true
    end
    local dossier = Parties.dossier_export()
    os.execute("mkdir -p \"" .. tostring(dossier) .. "\"")
    local chemin = tostring(dossier) .. "/" .. tostring(Parties.nom_export(base.def.nom, Parties.horodatage(maintenant()), format.extension))
    local f, erreur = io.open(chemin, "w")
    if not (f) then
      message("Écriture impossible : " .. tostring(tostring(erreur)))
      return true
    end
    f:write(texte)
    f:close()
    message("Partie exportée :\n" .. tostring(chemin))
    return true
  end
  choisir_format = function(partie)
    fermer()
    local lignes = { }
    local _list_0 = formats_de(base)
    for _index_0 = 1, #_list_0 do
      local f = _list_0[_index_0]
      lignes[#lignes + 1] = {
        {
          text = f.libelle or f.id,
          callback = function()
            return exporter(partie, f)
          end
        }
      }
    end
    dialog = ButtonDialog:new({
      title = "Exporter",
      modal = true,
      buttons = lignes
    })
    UIManager:show(dialog)
    return true
  end
  importer_fichier = function(e)
    fermer()
    local f = io.open(e.chemin, "r")
    if not (f) then
      message("Fichier illisible : " .. tostring(e.nom))
      return true
    end
    local contenu = f:read("*a")
    f:close()
    local partie, err = base.def.convertir_import(e.format.id, contenu)
    if not (partie) then
      message("Import impossible : " .. tostring(err or "fichier illisible"))
      return true
    end
    partie.jeu = partie.jeu or base.def.nom
    partie.date = partie.date or Parties.horodatage(maintenant())
    local chemin, erreur = Archive.sauver(partie)
    if not (chemin) then
      message("Archive impossible : " .. tostring(tostring(erreur)))
      return true
    end
    message("Partie importée :\n" .. tostring(chemin))
    rafraichir()
    return true
  end
  importer = function()
    fermer()
    if #formats_de(base) == 0 then
      message("Aucun format d'échange pour ce jeu.")
      return true
    end
    local echange = Parties.lister_echanges(base)
    if #echange == 0 then
      message("Aucun fichier à importer (dossier bg_export vide ou aucun fichier au bon format).")
      return true
    end
    local lignes = { }
    for _index_0 = 1, #echange do
      local e = echange[_index_0]
      lignes[#lignes + 1] = {
        {
          text = e.nom,
          callback = function()
            return importer_fichier(e)
          end
        }
      }
    end
    dialog = ButtonDialog:new({
      title = "Importer",
      modal = true,
      buttons = lignes
    })
    UIManager:show(dialog)
    return true
  end
  confirmer_suppression = function(e)
    fermer()
    UIManager:show(ConfirmBox:new({
      text = "Supprimer cette partie archivée ?",
      ok_text = "Supprimer",
      cancel_text = "Annuler",
      modal = true,
      ok_callback = function()
        local chemin, err = Archive.supprimer(e.chemin)
        if chemin then
          message("Partie supprimée.")
          rafraichir()
        else
          message("Suppression impossible : " .. tostring(tostring(err)))
        end
        return true
      end
    }))
    return true
  end
  actions = function(e)
    fermer()
    local lignes = { }
    if e.partie then
      lignes[#lignes + 1] = {
        {
          text = "Reprendre",
          callback = function()
            return reprendre(e.partie)
          end
        }
      }
      lignes[#lignes + 1] = {
        {
          text = "Rejouer",
          callback = function()
            return rejouer(e.partie)
          end
        }
      }
      lignes[#lignes + 1] = {
        {
          text = "Analyser",
          callback = function()
            local copie
            do
              local _tbl_0 = { }
              for k, v in pairs(e.partie) do
                _tbl_0[k] = v
              end
              copie = _tbl_0
            end
            copie.chemin = e.chemin
            return analyser(copie)
          end
        }
      }
      if #formats_de(base) > 0 then
        lignes[#lignes + 1] = {
          {
            text = "Exporter",
            callback = function()
              return choisir_format(e.partie)
            end
          }
        }
      end
    end
    lignes[#lignes + 1] = {
      {
        text = "Supprimer",
        callback = function()
          return confirmer_suppression(e)
        end
      }
    }
    dialog = ButtonDialog:new({
      title = (Parties.libelle(e)),
      modal = true,
      buttons = lignes
    })
    UIManager:show(dialog)
    return dialog
  end
  return rafraichir()
end
return Parties

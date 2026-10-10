local ButtonDialog = require("ui/widget/buttondialog")
local UIManager = require("ui/uimanager")
local random
random = math.random
local dbg
dbg = function(msg)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.dbg then
    return logger.dbg(msg)
  end
end
local ouvrir
ouvrir = function(opts)
  dbg("dialogue_partie : ouvrir")
  local rappel = opts.rappel
  local titre = opts.titre or "Nouvelle partie"
  local machine_possible = opts.machine_possible ~= false
  local config = {
    machine = false,
    joueur = 1,
    niveau = opts.niveau or 5
  }
  local etape = nil
  local fermer_etape
  fermer_etape = function()
    if etape then
      return UIManager:close(etape)
    end
  end
  local terminer
  terminer = function()
    fermer_etape()
    local cfg = {
      machine = config.machine,
      joueur = config.joueur,
      niveau = config.niveau
    }
    if rappel then
      return rappel(cfg)
    end
  end
  local boutons_niveau
  boutons_niveau = function()
    local lignes = { }
    for base = 1, 10, 5 do
      local ligne = { }
      for k = base, math.min(base + 4, 10) do
        ligne[#ligne + 1] = {
          text = tostring(k),
          callback = function()
            config.niveau = k
            return terminer()
          end
        }
      end
      lignes[#lignes + 1] = ligne
    end
    return lignes
  end
  local demander_niveau
  demander_niveau = function()
    fermer_etape()
    etape = ButtonDialog:new({
      title = titre,
      modal = true,
      buttons = boutons_niveau()
    })
    return UIManager:show(etape)
  end
  local demander_couleur
  demander_couleur = function()
    fermer_etape()
    local lignes = {
      {
        {
          text = "Jouer les blancs",
          callback = function()
            config.joueur = 1
            return demander_niveau()
          end
        }
      },
      {
        {
          text = "Jouer les noirs",
          callback = function()
            config.joueur = 2
            return demander_niveau()
          end
        }
      },
      {
        {
          text = "Couleur au hasard",
          callback = function()
            config.joueur = random(1, 2)
            return demander_niveau()
          end
        }
      }
    }
    etape = ButtonDialog:new({
      title = titre,
      modal = true,
      buttons = lignes
    })
    return UIManager:show(etape)
  end
  local lignes1 = { }
  if machine_possible then
    lignes1[#lignes1 + 1] = {
      {
        text = "Contre la machine",
        callback = function()
          config.machine = true
          return demander_couleur()
        end
      }
    }
  end
  lignes1[#lignes1 + 1] = {
    {
      text = "Deux joueurs",
      callback = function()
        config.machine = false
        return terminer()
      end
    }
  }
  etape = ButtonDialog:new({
    title = titre,
    modal = true,
    buttons = lignes1
  })
  return UIManager:show(etape)
end
return {
  ouvrir = ouvrir
}

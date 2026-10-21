local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local UIManager = require("ui/uimanager")
local max
max = math.max
local Traversal = require("bg_traversal")
local Terrain = require("bg_traversal_terrain")
local Rendu = require("bg_traversal_rendu")
local Notation = require("bg_notation")
local BasePlateau = require("bg_plateau").BasePlateau
local ok_ds, DataStorage = pcall(require, "datastorage")
local TAILLE = 10
local joueurs = {
  "blancs",
  "noirs"
}
local ETIQUETTE = {
  explorateur = "Explorateur",
  avant_garde = "Avant-garde",
  sentinelle = "Sentinelle"
}
local MOUVEMENT = {
  explorateur = 5,
  avant_garde = 4,
  sentinelle = 3
}
local FORCE = {
  explorateur = 1,
  avant_garde = 2,
  sentinelle = 3
}
local S = {
  jeu = nil,
  selection = nil,
  coups_sel = nil,
  dests = nil,
  attaques = nil,
  sorties = nil,
  mode = nil,
  dialogue = nil
}
S.jeu = Traversal.commencer({ })
local def
local case_nom
case_nom = function(x, y)
  return Notation.nom(x, y, TAILLE, false)
end
local chemin_partie
chemin_partie = function()
  if not (ok_ds and DataStorage) then
    return nil
  end
  return tostring(DataStorage:getDataDir()) .. "/traversal.sav"
end
local rangee_sortie
rangee_sortie = function(camp)
  return camp == 2 and TAILLE or 1
end
local vider_selection
vider_selection = function()
  S.selection, S.coups_sel = nil, nil
  S.dests, S.attaques, S.sorties = nil, nil, nil
  return nil
end
local selectionner
selectionner = function(x, y)
  S.selection = {
    x = x,
    y = y
  }
  S.coups_sel = S.jeu:coups_piece(x, y)
  return true
end
local jouer_coup
jouer_coup = function(coup)
  S.jeu:jouer(coup)
  vider_selection()
  return true
end
local jouer_via_base
jouer_via_base = function(coup)
  local b = def._base
  if b and b.jouer_humain then
    b:jouer_humain((function()
      return jouer_coup(coup)
    end))
  else
    jouer_coup(coup)
  end
  return true
end
local fermer_dialogue
fermer_dialogue = function()
  if S.dialogue then
    UIManager:close(S.dialogue)
    S.dialogue = nil
  end
  return nil
end
local dernier_coup
dernier_coup = function()
  local pile = S.jeu and S.jeu.pile
  if not (pile and #pile > 0) then
    return nil
  end
  local e = pile[#pile]
  if not (e and e.de and e.vers) then
    return nil
  end
  local x2, y2 = e.vers[1], e.vers[2]
  if e.genre == "sortie" then
    if y2 < 1 then
      y2 = 1
    end
    if y2 > TAILLE then
      y2 = TAILLE
    end
  end
  return {
    x1 = e.de[1],
    y1 = e.de[2],
    x2 = x2,
    y2 = y2
  }
end
local aides
aides = function()
  if not (S.selection and S.jeu) then
    return { }
  end
  local p = S.jeu:piece(S.selection.x, S.selection.y)
  if not (p) then
    return { }
  end
  local budget = MOUVEMENT[p.type] or 0
  local dist, dist_ennemi = S.jeu:parcours(S.selection.x, S.selection.y, budget, p.camp)
  local dests, attaques, sorties = { }, { }, { }
  local _list_0 = (S.coups_sel or { })
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    local _exp_0 = c.genre
    if "pas" == _exp_0 then
      local reste
      if c.special then
        reste = budget - 1
      else
        reste = budget - (dist[c.y2][c.x2] or 0)
      end
      dests[#dests + 1] = {
        x = c.x2,
        y = c.y2,
        reste = max(0, reste),
        special = c.special
      }
    elseif "attaque" == _exp_0 then
      local reste
      if c.special then
        reste = budget - 1
      else
        reste = budget - (dist_ennemi[c.y2][c.x2] or 0)
      end
      attaques[#attaques + 1] = {
        x = c.x2,
        y = c.y2,
        reste = max(0, reste)
      }
    elseif "sortie" == _exp_0 then
      sorties[#sorties + 1] = c.x2
    end
  end
  return {
    dests = dests,
    attaques = attaques,
    sorties = sorties,
    camp_sortie = p.camp
  }
end
local actions_sur
actions_sur = function(x, y)
  local jeu = S.jeu
  local camp = jeu:joueur()
  local camp_sel = nil
  if S.selection then
    local p = jeu:piece(S.selection.x, S.selection.y)
    camp_sel = p and p.camp
  end
  local rangee = rangee_sortie(camp_sel)
  local aller, attaque, sortie = nil, nil, nil
  local _list_0 = (S.coups_sel or { })
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local c = _list_0[_index_0]
      if not (c.x2 == x) then
        _continue_0 = true
        break
      end
      local _exp_0 = c.genre
      if "pas" == _exp_0 then
        if c.y2 == y then
          aller = c
        end
      elseif "attaque" == _exp_0 then
        if c.y2 == y then
          attaque = c
        end
      elseif "sortie" == _exp_0 then
        if y == rangee then
          sortie = c
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  local actions = { }
  if aller then
    actions[#actions + 1] = {
      genre = "pas",
      coup = aller
    }
  end
  if attaque then
    actions[#actions + 1] = {
      genre = "attaque",
      coup = attaque
    }
  end
  local p = jeu:piece(x, y)
  if p and p.camp == camp and not (S.selection and S.selection.x == x and S.selection.y == y) then
    actions[#actions + 1] = {
      genre = "selection"
    }
  end
  if sortie then
    actions[#actions + 1] = {
      genre = "sortie",
      coup = sortie
    }
  end
  return actions
end
local ouvrir_combat
ouvrir_combat = function(coup)
  local p = S.jeu:piece(coup.x1, coup.y1)
  local d = coup.prise
  local titre = "Votre " .. tostring(ETIQUETTE[p.type]) .. " : force " .. tostring(coup.force_att) .. " contre " .. tostring(ETIQUETTE[d.type]) .. " : force " .. tostring(coup.force_def) .. " → prise"
  fermer_dialogue()
  S.dialogue = ButtonDialog:new({
    title = titre,
    modal = true,
    buttons = {
      {
        {
          text = "Attaquer",
          callback = function()
            fermer_dialogue()
            return jouer_via_base(coup)
          end
        },
        {
          text = "Annuler",
          callback = function()
            return fermer_dialogue()
          end
        }
      }
    }
  })
  UIManager:show(S.dialogue)
  return false
end
local ouvrir_sortie
ouvrir_sortie = function(coup, x, y)
  local nom = case_nom(x, y)
  local p = S.jeu:piece(coup.x1, coup.y1)
  local texte = "Sortir par " .. tostring(nom) .. " ?"
  if p and p.type == "sentinelle" and #(S.jeu:sorties()) == 0 then
    texte = "Sortir la Sentinelle en premier gagne la partie. Sortir ?"
  end
  UIManager:show(ConfirmBox:new({
    text = texte,
    ok_text = "Sortir",
    cancel_text = "Annuler",
    modal = true,
    ok_callback = function()
      return jouer_via_base(coup)
    end
  }))
  return false
end
local ouvrir_choix
ouvrir_choix = function(actions, x, y)
  local nom = case_nom(x, y)
  fermer_dialogue()
  local lignes = { }
  for _index_0 = 1, #actions do
    local a = actions[_index_0]
    local _exp_0 = a.genre
    if "pas" == _exp_0 then
      lignes[#lignes + 1] = {
        {
          text = "Aller en " .. tostring(nom),
          callback = function()
            fermer_dialogue()
            return jouer_via_base(a.coup)
          end
        }
      }
    elseif "attaque" == _exp_0 then
      lignes[#lignes + 1] = {
        {
          text = "Attaquer en " .. tostring(nom),
          callback = function()
            fermer_dialogue()
            return ouvrir_combat(a.coup)
          end
        }
      }
    elseif "selection" == _exp_0 then
      lignes[#lignes + 1] = {
        {
          text = "Sélectionner la pièce en " .. tostring(nom),
          callback = function()
            fermer_dialogue()
            return selectionner(x, y)
          end
        }
      }
    elseif "sortie" == _exp_0 then
      lignes[#lignes + 1] = {
        {
          text = "Sortir par " .. tostring(nom),
          callback = function()
            fermer_dialogue()
            return ouvrir_sortie(a.coup, x, y)
          end
        }
      }
    end
  end
  lignes[#lignes + 1] = {
    {
      text = "Annuler",
      callback = function()
        return fermer_dialogue()
      end
    }
  }
  S.dialogue = ButtonDialog:new({
    title = "Plusieurs actions possibles ici",
    modal = true,
    buttons = lignes
  })
  UIManager:show(S.dialogue)
  return false
end
local ligne_fin
ligne_fin = function(f)
  local issue
  local _exp_0 = f.vainqueur
  if "nulle" == _exp_0 then
    issue = "partie nulle"
  elseif 1 == _exp_0 then
    issue = "les blancs gagnent"
  else
    issue = "les noirs gagnent"
  end
  local raison
  local _exp_1 = f.raison
  if "sentinelle" == _exp_1 then
    raison = "Sentinelle sortie la première"
  elseif "deux_pieces" == _exp_1 then
    raison = "deux pièces sorties"
  elseif "elimination" == _exp_1 then
    raison = "plus aucune pièce adverse"
  elseif "limite" == _exp_1 then
    if f.detail == "avancee" then
      raison = "limite de 200 coups à l'avancée"
    else
      raison = "limite de 200 coups aux points"
    end
  elseif "repetition" == _exp_1 then
    raison = "répétition de position"
  elseif "blocage" == _exp_1 then
    raison = "aucun coup possible"
  else
    raison = f.raison or "fin de partie"
  end
  return "Partie finie : " .. tostring(issue) .. " (" .. tostring(raison) .. ", " .. tostring(S.jeu:score(1)) .. " à " .. tostring(S.jeu:score(2)) .. ")"
end
local exporter
exporter = function()
  if S.jeu then
    return S.jeu:exporter()
  else
    return ""
  end
end
local importer
importer = function(s)
  local jeu, err = Traversal.importer(s)
  if not (jeu) then
    vider_selection()
    return false, err
  end
  S.jeu = jeu
  vider_selection()
  return true
end
def = {
  nom = "traversal",
  titre = "Traversal",
  colonnes = TAILLE,
  lignes = TAILLE,
  noms_camps = joueurs,
  texte_lignes = 3,
  machine_possible = true,
  nouvelle_partie_humaine = function(config)
    S.jeu = Traversal.commencer({
      mode = S.mode or "aleatoire"
    })
    vider_selection()
    return true
  end,
  charger_sauvegarde = function()
    local chemin = chemin_partie()
    if not (chemin) then
      return false
    end
    local f = io.open(chemin, "r")
    if not (f) then
      return false
    end
    local texte = f:read("*a")
    f:close()
    local ok = importer(texte)
    return ok and true or false
  end,
  sauver_sauvegarde = function()
    local chemin = chemin_partie()
    if not (chemin and S.jeu) then
      return false
    end
    local f = io.open(chemin, "w")
    if not (f) then
      return false
    end
    f:write(exporter())
    f:close()
    return true
  end,
  exporter = function()
    return exporter()
  end,
  importer = function(s)
    return (importer(s)) and true or false
  end,
  est_finie = function()
    return S.jeu:fin()
  end,
  coups_joues = function()
    return #S.jeu:coups_joues()
  end,
  coups = function()
    return S.jeu:coups_joues()
  end,
  resultat_partie = function()
    return S.jeu:resultat()
  end,
  rejouer = function(liste, config)
    config = config or { }
    local mode_prec = S.jeu and S.jeu.mode
    local graine_prec = S.jeu and S.jeu.graine
    local hauteurs = nil
    if config.relief then
      local err
      hauteurs, err = Terrain.depuis_texte(config.relief)
      if not (hauteurs) then
        return false, err
      end
    elseif config.terrain or config.graine then
      hauteurs = Terrain.generer((config.terrain or "aleatoire"), (tonumber(config.graine) or os.time()))
    end
    hauteurs = hauteurs or (S.jeu and S.jeu.hauteurs)
    if not (hauteurs) then
      return false, "aucune carte disponible"
    end
    local nouveau, err = Traversal.rejouer(hauteurs, ((S.jeu and S.jeu.joueur_initial) or 1), (liste or { }))
    if not (nouveau) then
      return false, err
    end
    nouveau.mode = config.terrain or mode_prec
    nouveau.graine = tonumber(config.graine) or graine_prec
    S.jeu = nouveau
    vider_selection()
    return true
  end,
  config_archive = function()
    if not (S.jeu) then
      return { }
    end
    local relief = (Terrain.vers_texte(S.jeu.hauteurs)):gsub("%s", "")
    return {
      terrain = S.jeu.mode,
      graine = S.jeu.graine,
      relief = relief
    }
  end,
  noter_dernier = function()
    local jetons = S.jeu:coups_joues()
    local n = #jetons
    if n == 0 then
      return nil
    end
    local depart = S.jeu.joueur_initial or 1
    local camp
    if n % 2 == 1 then
      camp = depart
    else
      camp = 3 - depart
    end
    return Notation.ligne_dernier_coup(tostring(joueurs[camp]) .. " " .. tostring(jetons[n]))
  end,
  joueur_au_trait = function()
    return S.jeu:joueur()
  end,
  orientation = function(cfg)
    return (cfg and cfg.machine and cfg.joueur == 2) or false
  end,
  dessiner = function(bb, u, ctx)
    local opts = {
      selection = S.selection,
      dernier = dernier_coup()
    }
    if ctx.aide then
      local a = aides()
      opts.dests = a.dests
      opts.attaques = a.attaques
      opts.sorties = a.sorties
      opts.camp_sortie = a.camp_sortie
    end
    return Rendu.dessiner(bb, u, ctx, S.jeu, opts)
  end,
  tap = function(x, y)
    if not (S.jeu) then
      return false
    end
    if not (x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE) then
      return false
    end
    if S.jeu:fin() then
      return false
    end
    local actions = actions_sur(x, y)
    if #actions == 0 then
      vider_selection()
      return false
    end
    if #actions > 1 then
      return ouvrir_choix(actions, x, y)
    end
    local a = actions[1]
    local _exp_0 = a.genre
    if "pas" == _exp_0 then
      return jouer_coup(a.coup)
    elseif "attaque" == _exp_0 then
      return ouvrir_combat(a.coup)
    elseif "selection" == _exp_0 then
      selectionner(x, y)
      return false
    elseif "sortie" == _exp_0 then
      return ouvrir_sortie(a.coup, x, y)
    end
    return false
  end,
  texte_statut = function()
    local f = S.jeu:fini()
    if f then
      return {
        ligne_fin(f)
      }
    end
    local jeu = S.jeu
    local camp = jeu:joueur()
    local lignes = {
      "Aux " .. tostring(joueurs[camp]) .. " — score " .. tostring(jeu:score(1)) .. " à " .. tostring(jeu:score(2)) .. " — coup " .. tostring(jeu.nb_coups + 1) .. "/200"
    }
    local sel = S.selection
    local p = sel and jeu:piece(sel.x, sel.y)
    if p then
      lignes[#lignes + 1] = tostring(ETIQUETTE[p.type]) .. " (force " .. tostring(FORCE[p.type]) .. ", mouvement " .. tostring(MOUVEMENT[p.type]) .. ") en " .. tostring(case_nom(sel.x, sel.y))
    else
      lignes[#lignes + 1] = "Touchez une de vos pièces."
    end
    return lignes
  end,
  cote_humain = function(cfg)
    return not cfg.machine or S.jeu:joueur() == cfg.joueur
  end,
  a_la_machine = function(cfg)
    return (cfg.machine and S.jeu:joueur() == 3 - cfg.joueur and not S.jeu:fin()) or false
  end,
  position_ia = function()
    return Traversal.importer(S.jeu:exporter())
  end,
  appliquer_coup_machine = function(coup, position)
    if not (coup and position) then
      return false
    end
    local c = S.jeu:coup_depuis_jeton(position:jeton(coup))
    if not (c) then
      return false
    end
    S.jeu:jouer(c)
    vider_selection()
    return true
  end
}
local Plateau = BasePlateau.etendre(def)
return {
  Plateau = Plateau,
  def = def,
  S = S
}

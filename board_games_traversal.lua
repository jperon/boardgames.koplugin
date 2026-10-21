local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local max
max = math.max
local concat
concat = table.concat
local Traversal = require("bg_traversal")
local Terrain = require("bg_traversal_terrain")
local Rendu = require("bg_traversal_rendu")
local Notation = require("bg_notation")
local Reglages = require("bg_ouverture").Reglages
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
  relief = nil,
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
local VOISINS4 = {
  {
    1,
    0
  },
  {
    -1,
    0
  },
  {
    0,
    1
  },
  {
    0,
    -1
  }
}
local detail_combat
detail_combat = function(coup)
  local jeu = S.jeu
  local p = jeu:piece(coup.x1, coup.y1)
  local d = jeu:piece(coup.x2, coup.y2)
  local termes = {
    tostring(FORCE[p.type])
  }
  local somme = FORCE[p.type]
  local ha = jeu:hauteur(coup.x1, coup.y1)
  local hc = jeu:hauteur(coup.x2, coup.y2)
  if ha > hc then
    termes[#termes + 1] = "+1 (hauteur)"
    somme = somme + 1
  elseif ha < hc then
    termes[#termes + 1] = "−1 (hauteur)"
    somme = somme - 1
  end
  local renforts = { }
  for _index_0 = 1, #VOISINS4 do
    local v = VOISINS4[_index_0]
    local vx, vy = coup.x2 + v[1], coup.y2 + v[2]
    if vx >= 1 and vx <= TAILLE and vy >= 1 and vy <= TAILLE then
      local q = jeu:piece(vx, vy)
      if q and q.camp == p.camp and not (vx == coup.x1 and vy == coup.y1) then
        termes[#termes + 1] = "+" .. tostring(FORCE[q.type]) .. " (allié en " .. tostring(case_nom(vx, vy)) .. ")"
        somme = somme + FORCE[q.type]
      elseif q and q.camp == d.camp then
        renforts[#renforts + 1] = "+1 (renfort en " .. tostring(case_nom(vx, vy)) .. ")"
      end
    end
  end
  local charge = (coup.force_att or somme) - somme
  if charge > 0 then
    termes[#termes + 1] = "+" .. tostring(charge) .. " (charge)"
  end
  local defense = {
    tostring(FORCE[d.type])
  }
  for _index_0 = 1, #renforts do
    local r = renforts[_index_0]
    defense[#defense + 1] = r
  end
  return "Votre " .. tostring(ETIQUETTE[p.type]) .. " : " .. tostring(concat(termes, ' ')) .. " = " .. tostring(coup.force_att) .. " — " .. tostring(ETIQUETTE[d.type]) .. " : " .. tostring(concat(defense, ' ')) .. " = " .. tostring(coup.force_def) .. " → " .. tostring(ETIQUETTE[d.type]) .. " prise."
end
local ouvrir_combat
ouvrir_combat = function(coup)
  local titre = detail_combat(coup)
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
local TERRAINS = {
  {
    valeur = "aleatoire",
    libelle = "Aléatoire"
  },
  {
    valeur = "montagnes",
    libelle = "Montagnes"
  },
  {
    valeur = "vallees",
    libelle = "Vallées"
  },
  {
    valeur = "plaines",
    libelle = "Plaines"
  },
  {
    valeur = "plat",
    libelle = "Plat"
  },
  {
    valeur = "everest",
    libelle = "Everest"
  },
  {
    valeur = "mariana",
    libelle = "Mariana"
  }
}
local MODE_DEFAUT = "aleatoire"
local RELIEFS = {
  {
    valeur = "chiffres",
    libelle = "Chiffres"
  },
  {
    valeur = "chiffres_relief",
    libelle = "Chiffres + relief"
  },
  {
    valeur = "relief",
    libelle = "Relief seul"
  }
}
local RELIEF_DEFAUT = "chiffres_relief"
local reglage_memorise
reglage_memorise = function(cle)
  local ok, v = pcall(function()
    return (Reglages.ouvrir("traversal")):readSetting(cle)
  end)
  if ok then
    return v
  else
    return nil
  end
end
local valeur_connue
valeur_connue = function(liste, v)
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    if e.valeur == v then
      return e.valeur
    end
  end
  return nil
end
local libelle_de
libelle_de = function(liste, v)
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    if e.valeur == v then
      return e.libelle
    end
  end
  return v
end
local terrain_courant
terrain_courant = function()
  S.mode = S.mode or ((valeur_connue(TERRAINS, reglage_memorise("terrain"))) or MODE_DEFAUT)
  return S.mode
end
local texte_terrain
texte_terrain = function()
  return "Terrain : " .. tostring(libelle_de(TERRAINS, terrain_courant()))
end
local poser_terrain
poser_terrain = function(mode)
  S.mode = mode
  Reglages.sauver("traversal", {
    terrain = mode
  })
  return mode
end
local choisir_terrain
choisir_terrain = function(base)
  if base and base.fermer_reglages then
    base:fermer_reglages()
  end
  local choix = nil
  local poser
  poser = function(mode)
    if choix then
      UIManager:close(choix)
    end
    choix = nil
    poser_terrain(mode)
    if base and base.redessiner then
      base:redessiner()
    end
    if base and base.ouvrir_reglages then
      return base:ouvrir_reglages()
    end
  end
  local lignes = { }
  for _index_0 = 1, #TERRAINS do
    local t = TERRAINS[_index_0]
    lignes[#lignes + 1] = {
      {
        text = t.libelle,
        callback = function()
          return poser(t.valeur)
        end
      }
    }
  end
  choix = ButtonDialog:new({
    title = "Terrain",
    modal = true,
    buttons = lignes
  })
  UIManager:show(choix)
  return true
end
local relief_courant
relief_courant = function()
  S.relief = S.relief or ((valeur_connue(RELIEFS, reglage_memorise("relief"))) or RELIEF_DEFAUT)
  return S.relief
end
local texte_relief
texte_relief = function()
  return "Relief : " .. tostring(libelle_de(RELIEFS, relief_courant()))
end
local poser_relief
poser_relief = function(mode)
  S.relief = mode
  Reglages.sauver("traversal", {
    relief = mode
  })
  return mode
end
local relief_suivant
relief_suivant = function()
  local i = 1
  for n, e in ipairs(RELIEFS) do
    if e.valeur == relief_courant() then
      i = n + 1
    end
  end
  return RELIEFS[(i - 1) % #RELIEFS + 1].valeur
end
local tourner_relief
tourner_relief = function()
  poser_relief(relief_suivant())
  return true
end
local choisir_relief
choisir_relief = function(base)
  if base and base.fermer_reglages then
    base:fermer_reglages()
  end
  local choix = nil
  local poser
  poser = function(mode)
    if choix then
      UIManager:close(choix)
    end
    choix = nil
    poser_relief(mode)
    if base and base.redessiner then
      base:redessiner()
    end
    if base and base.ouvrir_reglages then
      return base:ouvrir_reglages()
    end
  end
  local lignes = { }
  for _index_0 = 1, #RELIEFS do
    local r = RELIEFS[_index_0]
    lignes[#lignes + 1] = {
      {
        text = r.libelle,
        callback = function()
          return poser(r.valeur)
        end
      }
    }
  end
  choix = ButtonDialog:new({
    title = "Relief",
    modal = true,
    buttons = lignes
  })
  UIManager:show(choix)
  return true
end
local cellule
cellule = function(x, y, jeu)
  if not (x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE) then
    return "  "
  end
  return ("%2d"):format(jeu:hauteur(x, y))
end
local couts_voisins
couts_voisins = function(jeu, x, y)
  local couts = { }
  local _list_0 = {
    {
      0,
      -1,
      "haut"
    },
    {
      -1,
      0,
      "gauche"
    },
    {
      1,
      0,
      "droite"
    },
    {
      0,
      1,
      "bas"
    }
  }
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local v = _list_0[_index_0]
      local nx, ny = x + v[1], y + v[2]
      if not (nx >= 1 and nx <= TAILLE and ny >= 1 and ny <= TAILLE) then
        _continue_0 = true
        break
      end
      couts[#couts + 1] = tostring(v[3]) .. " " .. tostring(jeu:cout(x, y, nx, ny))
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return concat(couts, ", ")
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
      mode = terrain_courant()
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
  reglages_extra = function(base)
    return {
      {
        {
          text = texte_terrain(),
          callback = function()
            return choisir_terrain(base)
          end
        }
      },
      {
        {
          text = texte_relief(),
          callback = function()
            return choisir_relief(base)
          end
        }
      }
    }
  end,
  boutons_extra = {
    {
      icone = "texture-box",
      nom = "Relief",
      rappel = function()
        return tourner_relief()
      end
    }
  },
  appui_long = function(x, y)
    if not (S.jeu) then
      return false
    end
    if not (x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE) then
      return false
    end
    local jeu = S.jeu
    local lignes = {
      "Autour de " .. tostring(case_nom(x, y)) .. " (hauteur " .. tostring(jeu:hauteur(x, y)) .. ")"
    }
    for dy = -1, 1 do
      local cellules = { }
      for dx = -1, 1 do
        if dx == 0 and dy == 0 then
          cellules[#cellules + 1] = " ●"
        else
          cellules[#cellules + 1] = cellule((x + dx), (y + dy), jeu)
        end
      end
      lignes[#lignes + 1] = concat(cellules, " ")
    end
    local couts = couts_voisins(jeu, x, y)
    if couts ~= "" then
      lignes[#lignes + 1] = "Coûts : " .. couts
    end
    local p = jeu:piece(x, y)
    if p then
      lignes[#lignes + 1] = "Pièce : " .. tostring(ETIQUETTE[p.type]) .. " (force " .. tostring(FORCE[p.type]) .. ", mouvement " .. tostring(MOUVEMENT[p.type]) .. ")"
    end
    UIManager:show(InfoMessage:new({
      text = concat(lignes, "\n"),
      modal = true
    }))
    return false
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
  coup_vers_brut = function(coup)
    return Traversal.jeton(S.jeu, coup)
  end,
  echelle_analyse = 40,
  profondeur_analyse = 3,
  joueur_au_trait = function()
    return S.jeu:joueur()
  end,
  orientation = function(cfg)
    return (cfg and cfg.machine and cfg.joueur == 2) or false
  end,
  dessiner = function(bb, u, ctx)
    local opts = {
      mode = relief_courant(),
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
  S = S,
  detail_combat = detail_combat
}

local Blitbuffer = require("ffi/blitbuffer")
local Dispatcher = require("dispatcher")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local floor, max
do
  local _obj_0 = math
  floor, max = _obj_0.floor, _obj_0.max
end
local _ = require("gettext")
local jeu = require("bg_go")
local Score = require("bg_go_score")
local AiGo = require("ai_go")
local EvalGo = require("bg_eval_go")
local Adversaire = require("adversaire")
local BasePlateau = require("bg_plateau").BasePlateau
local Ouverture = require("bg_ouverture").Ouverture
local Reglages = require("bg_ouverture").Reglages
local Sgf = require("bg_sgf")
local Partie = require("bg_partie")
local TAILLES = {
  9,
  13,
  19
}
local TAILLE_DEFAUT = 9
local KOMI = 7.5
local KOMIS = {
  0,
  5.5,
  6.5,
  7.5
}
local joueurs = {
  "noirs",
  "blancs"
}
local MOD = {
  MOTEUR_TEST = nil
}
local messages = {
  ["occupée"] = "Case occupée : pierre déjà posée.",
  ["suicide"] = "Suicide interdit : ce groupe n'aurait aucune liberté.",
  ["ko"] = "Ko : cette position a déjà été vue.",
  ["hors plateau"] = "Coup hors du goban."
}
local HOSHI = {
  [9] = {
    {
      3,
      3
    },
    {
      3,
      7
    },
    {
      7,
      3
    },
    {
      7,
      7
    },
    {
      5,
      5
    }
  },
  [13] = {
    {
      4,
      4
    },
    {
      4,
      10
    },
    {
      10,
      4
    },
    {
      10,
      10
    },
    {
      7,
      7
    }
  },
  [19] = {
    {
      4,
      4
    },
    {
      4,
      10
    },
    {
      4,
      16
    },
    {
      10,
      4
    },
    {
      10,
      10
    },
    {
      10,
      16
    },
    {
      16,
      4
    },
    {
      16,
      10
    },
    {
      16,
      16
    }
  }
}
local message = nil
local taille_courante = TAILLE_DEFAUT
local def
local trace
trace = function(prefixe, ...)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.warn then
    logger.warn("TRACE boardgames :", prefixe, ...)
  end
  return true
end
local fr
fr = function(v)
  return tostring(v):gsub("%.", ",")
end
local komi_courant
komi_courant = function()
  local v = nil
  local ok, err = pcall(function()
    v = tonumber((Reglages.ouvrir("go")):readSetting("komi"))
  end)
  if not (ok and v) then
    return KOMI
  end
  for _index_0 = 1, #KOMIS do
    local k = KOMIS[_index_0]
    if k == v then
      return v
    end
  end
  return KOMI
end
local marquage = { }
local mortes_memorisees
mortes_memorisees = function()
  local v = nil
  local ok, err = pcall(function()
    v = (Reglages.ouvrir("go")):readSetting("mortes")
  end)
  if not (ok) then
    return false
  end
  return v == true or v == 1 or v == "1"
end
local mortes_autorisees
mortes_autorisees = function()
  return mortes_memorisees() == true
end
local phase_marquage
phase_marquage = function()
  return mortes_autorisees() and jeu:deux_passes()
end
local phase_barre = { }
local surveiller_phase
surveiller_phase = function(base)
  local p = phase_marquage()
  if p == phase_barre then
    return false
  end
  phase_barre = p
  trace("go : phase de marquage", p)
  return true
end
local compte_mortes
compte_mortes = function()
  local n = 0
  for _ in pairs(marquage) do
    n = n + 1
  end
  return n
end
local est_morte
est_morte = function(x, y)
  return marquage[tostring(x) .. "," .. tostring(y)] == true
end
local liste_morts
liste_morts = function()
  local liste = { }
  for cle in pairs(marquage) do
    local x, y = cle:match("^(%d+),(%d+)$")
    if x then
      liste[#liste + 1] = {
        tonumber(x),
        tonumber(y)
      }
    end
  end
  return liste
end
local vider_marquage
vider_marquage = function()
  marquage = { }
  phase_barre = { }
  return true
end
local basculer_morte
basculer_morte = function(x, y)
  if not (jeu:dans_plateau(x, y)) then
    return false
  end
  if jeu.plateau[y][x] == 0 then
    return false
  end
  local cases = jeu:groupe(x, y)
  local mort = est_morte(x, y)
  for _index_0 = 1, #cases do
    local _des_0 = cases[_index_0]
    local cx, cy
    cx, cy = _des_0[1], _des_0[2]
    local cle = tostring(cx) .. "," .. tostring(cy)
    if mort then
      marquage[cle] = nil
    else
      marquage[cle] = true
    end
  end
  return true
end
local texte_mortes
texte_mortes = function()
  return "[" .. tostring(mortes_autorisees() and "x" or " ") .. "] Pierres mortes"
end
local basculer_mortes
basculer_mortes = function(base)
  Reglages.sauver("go", {
    mortes = not mortes_autorisees()
  })
  vider_marquage()
  trace("go : pierres mortes", mortes_autorisees())
  base:redessiner()
  base:fermer_reglages()
  base:ouvrir_reglages()
  return true
end
local estimer
estimer = function()
  if not (phase_marquage()) then
    return false
  end
  local position = AiGo.nouveau({
    taille = jeu.taille,
    plateau = jeu.plateau,
    joueur = jeu.joueur,
    vues = jeu.vues,
    komi = komi_courant()
  })
  vider_marquage()
  local n = 0
  local _list_0 = AiGo.mortes(position)
  for _index_0 = 1, #_list_0 do
    local _des_0 = _list_0[_index_0]
    local x, y
    x, y = _des_0[1], _des_0[2]
    marquage[tostring(x) .. "," .. tostring(y)] = true
    n = n + 1
  end
  if n == 0 then
    message = "Estimation : aucune pierre morte."
  else
    message = "Estimation : " .. tostring(n) .. " pierre(s) morte(s), à corriger au toucher."
  end
  return true
end
local score_courant
score_courant = function()
  return Score:score(jeu.plateau, komi_courant(), liste_morts())
end
local texte_komi
texte_komi = function()
  return "Komi : " .. tostring(fr(komi_courant()))
end
local poser_komi
poser_komi = function(k)
  Reglages.sauver("go", {
    komi = k
  })
  trace("go : komi", k)
  return k
end
local choisir_komi
choisir_komi = function(base)
  local ButtonDialog = require("ui/widget/buttondialog")
  base:fermer_reglages()
  local choix = nil
  local poser
  poser = function(k)
    if choix then
      UIManager:close(choix)
    end
    choix = nil
    poser_komi(k)
    base:redessiner()
    return base:ouvrir_reglages()
  end
  local lignes = { }
  for _index_0 = 1, #KOMIS do
    local k = KOMIS[_index_0]
    lignes[#lignes + 1] = {
      {
        text = "Komi : " .. tostring(fr(k)),
        callback = function()
          return poser(k)
        end
      }
    }
  end
  choix = ButtonDialog:new({
    title = def.titre,
    modal = true,
    buttons = lignes
  })
  UIManager:show(choix)
  return true
end
local taille_memorise
taille_memorise = function()
  local v = nil
  local ok, err = pcall(function()
    v = tonumber((Reglages.ouvrir("go")):readSetting("taille"))
  end)
  if not (ok and v) then
    return TAILLE_DEFAUT
  end
  if v == 9 or v == 13 or v == 19 then
    return v
  end
  return TAILLE_DEFAUT
end
local fixer_taille
fixer_taille = function(t)
  taille_courante = t
  def.colonnes = t
  def.lignes = t
  return t
end
local taille_suivante
taille_suivante = function()
  local i = 1
  for k, t in ipairs(TAILLES) do
    if t == taille_courante then
      i = k + 1
    end
  end
  return TAILLES[(i - 1) % #TAILLES + 1]
end
local appliquer_taille
appliquer_taille = function(base, t)
  fixer_taille(t)
  vider_marquage()
  jeu:commencer(t)
  message = nil
  if base.historique then
    base.historique:vider()
  end
  Reglages.sauver("go", {
    taille = t
  })
  base:_recalculer()
  base:init_gestes()
  base:_maj_barre()
  base:sauver()
  base:redessiner()
  return t
end
local demander_taille
demander_taille = function(base)
  local t = taille_suivante()
  if Ouverture.doit_confirmer({
    coups_joues = def.coups_joues(),
    finie = false
  }) then
    UIManager:show(ConfirmBox:new({
      text = "Partie en cours : passer le goban en " .. tostring(t) .. "×" .. tostring(t) .. " ?",
      ok_text = "Changer",
      cancel_text = "Annuler",
      modal = true,
      ok_callback = function()
        return appliquer_taille(base, t)
      end
    }))
    return true
  end
  appliquer_taille(base, t)
  return true
end
local horloge_murale = nil
horloge_murale = function()
  if horloge_murale then
    return horloge_murale
  end
  local ok, time = pcall(require, "ui/time")
  if ok and time and time.now and time.to_ms then
    horloge_murale = function()
      return time.to_ms(time.now())
    end
  else
    horloge_murale = function()
      return os.time() * 1000 + (os.clock() % 1) * 1000
    end
  end
  return horloge_murale
end
local moteur_go
moteur_go = function(position, niveau, horloge)
  local opts
  if type(horloge) == "table" then
    opts = horloge
  else
    opts = {
      horloge = horloge or horloge_murale()
    }
  end
  return AiGo.moteur(position, niveau, opts)
end
def = {
  nom = "go",
  titre = "Go",
  colonnes = TAILLE_DEFAUT,
  lignes = TAILLE_DEFAUT,
  machine_possible = true,
  noms_camps = joueurs,
  nouvelle_partie_humaine = function()
    message = nil
    vider_marquage()
    fixer_taille(def.colonnes)
    return jeu:commencer(def.colonnes)
  end,
  charger_sauvegarde = function()
    vider_marquage()
    fixer_taille(taille_memorise())
    do
      local f = io.open(tostring(DataStorage:getDataDir()) .. "/go.sav", "r")
      if f then
        f:close()
        jeu:charger()
        fixer_taille(jeu.taille)
      else
        jeu:commencer(taille_courante)
      end
    end
    return jeu.taille
  end,
  sauver_sauvegarde = function()
    return jeu:sauver()
  end,
  exporter = function()
    return jeu:exporter()
  end,
  importer = function(s)
    vider_marquage()
    return jeu:importer(s)
  end,
  coups = function()
    return jeu:coups()
  end,
  rejouer = function(liste, config)
    local v = (config or { }).taille
    local taille = tonumber(v)
    local connue = false
    for _index_0 = 1, #TAILLES do
      local t = TAILLES[_index_0]
      if t == taille then
        connue = true
      end
    end
    if v ~= nil and not connue then
      return false, "taille de goban inconnue dans cette archive"
    end
    local avant = taille_courante
    if taille == avant then
      taille = nil
    end
    if taille then
      fixer_taille(taille)
      vider_marquage()
    end
    local aide = jeu:exporter()
    if taille then
      jeu.taille = taille
    end
    local ok, erreur = jeu:rejouer(liste)
    if not (ok) then
      fixer_taille(avant)
      jeu:importer(aide)
      return false, erreur
    end
    if taille then
      Reglages.sauver("go", {
        taille = taille
      })
    end
    return true
  end,
  apres_reprise = function(base)
    base:_recalculer()
    base:init_gestes()
    base:_maj_barre()
    return true
  end,
  config_archive = function()
    return {
      taille = jeu.taille
    }
  end,
  noter_dernier = function()
    local n = #jeu.journal
    if n == 0 then
      return nil
    end
    local camp = joueurs[jeu.camps[n]]
    local nom = jeu.journal[n]
    if nom == "pass" then
      return "Dernier coup : " .. tostring(camp) .. " passe"
    else
      return "Dernier coup : " .. tostring(camp) .. " " .. tostring(nom)
    end
  end,
  formats_echange = function()
    return {
      {
        id = "sgf",
        extension = "sgf",
        libelle = "SGF"
      }
    }
  end,
  convertir_export = function(format, partie)
    if not (format == "sgf") then
      return nil, "format d'echange inconnu : " .. tostring(tostring(format))
    end
    if not (type(partie) == "table") then
      return nil, "partie inexportable"
    end
    local taille = tonumber((partie.config or { }).taille) or jeu.taille
    return Sgf.exporter({
      coups = partie.coups or { },
      taille = taille,
      komi = komi_courant(),
      resultat = partie.resultat,
      noir = partie.noirs,
      blanc = partie.blancs
    })
  end,
  convertir_import = function(format, texte)
    if not (format == "sgf") then
      return nil, "format d'echange inconnu : " .. tostring(tostring(format))
    end
    local r, err = Sgf.importer(texte)
    if not (r) then
      return nil, err
    end
    local aide = jeu:exporter()
    jeu.taille = r.taille
    local ok, erreur = jeu:rejouer(r.coups)
    jeu:importer(aide)
    if not (ok) then
      return nil, (erreur or "partie SGF illegale")
    end
    return Partie.nouvelle({
      jeu = "go",
      coups = r.coups,
      resultat = r.resultat,
      blancs = r.blanc,
      noirs = r.noir,
      config = {
        taille = r.taille
      }
    })
  end,
  est_finie = function()
    return jeu:deux_passes()
  end,
  resultat_partie = function()
    if not (jeu:deux_passes()) then
      return nil
    end
    local v = score_courant().vainqueur
    if v == 1 then
      return "1-0"
    else
      if v == 2 then
        return "0-1"
      else
        return "1/2-1/2"
      end
    end
  end,
  coups_joues = function()
    local n = 0
    local _list_0 = jeu.journal
    for _index_0 = 1, #_list_0 do
      local nom = _list_0[_index_0]
      if nom ~= "pass" then
        n = n + 1
      end
    end
    return n
  end,
  dessiner = function(bb, u, ctx)
    local n = jeu.taille
    local trait = ctx.nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    local clair = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    bb:fill(clair)
    local centre
    centre = function(x, y)
      return floor((x - .5) * u), floor((y - .5) * u)
    end
    local premier = floor(.5 * u)
    local bord = floor((n - .5) * u)
    local longueur = bord - premier + 1
    for i = 1, n do
      local p = floor((i - .5) * u)
      bb:paintRect(p, premier, 1, longueur, trait)
      bb:paintRect(premier, p, longueur, 1, trait)
    end
    local rayon_pierre = floor(.45 * u)
    local _list_0 = (HOSHI[n] or { })
    for _index_0 = 1, #_list_0 do
      local etoile = _list_0[_index_0]
      local cx, cy = centre(etoile[1], etoile[2])
      bb:paintCircle(cx, cy, max(1, floor(u / 12)), trait, 1)
    end
    for y = 1, n do
      for x = 1, n do
        local _continue_0 = false
        repeat
          local couleur = jeu.plateau[y][x]
          if not (couleur ~= 0) then
            _continue_0 = true
            break
          end
          local cx, cy = centre(x, y)
          if couleur == 1 then
            bb:paintCircle(cx, cy, rayon_pierre, trait)
          else
            bb:paintCircle(cx, cy, rayon_pierre, clair)
            bb:paintCircle(cx, cy, rayon_pierre, trait, 1)
          end
          if phase_marquage() and est_morte(x, y) then
            bb:paintCircle(cx, cy, max(1, floor(u / 6)), couleur == 1 and clair or trait)
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
    end
    if #jeu.journal > 0 and jeu.journal[#jeu.journal] ~= "pass" then
      local x, y = jeu:case(jeu.journal[#jeu.journal])
      if x then
        local cx, cy = centre(x, y)
        local marque = jeu.plateau[y][x] == 1 and clair or trait
        bb:paintCircle(cx, cy, floor(u / 8), marque, 1)
      end
    end
    if ctx.aide then
      for y = 1, n do
        for x = 1, n do
          local _continue_0 = false
          repeat
            if not (jeu.plateau[y][x] == 0) then
              _continue_0 = true
              break
            end
            local legal, raison = jeu:verifier_coup(x, y)
            local cx, cy = centre(x, y)
            if legal then
              bb:paintCircle(cx, cy, floor(u / 8), trait, 1)
            else
              if raison == "ko" then
                local c = max(2, floor(u / 6))
                bb:paintRect(cx - c, cy - c, 2 * c, 2 * c, trait)
              end
            end
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
      end
    end
    return true
  end,
  tap = function(x, y)
    if phase_marquage() then
      if basculer_morte(x, y) then
        message = nil
        return true
      end
      message = "Touchez une pierre pour la marquer morte ou vivante."
      return false
    end
    if jeu:deux_passes() then
      message = "La partie est finie (deux passages)."
      return false
    end
    local legal, raison = jeu:verifier_coup(x, y)
    if legal then
      jeu:placer(x, y)
      message = nil
      return true
    else
      message = messages[raison] or "Coup refusé."
      return false
    end
  end,
  reglages_extra = function(base)
    local lignes = { }
    lignes[#lignes + 1] = {
      {
        text = texte_komi(),
        callback = function()
          return choisir_komi(base)
        end
      }
    }
    lignes[#lignes + 1] = {
      {
        text = texte_mortes(),
        callback = function()
          return basculer_mortes(base)
        end
      }
    }
    return lignes
  end,
  maj_barre = function(base)
    return surveiller_phase(base)
  end,
  boutons_extra = function(base)
    local liste = {
      {
        icone = "chevron.right",
        nom = "Passer"
      },
      {
        icone = "appbar.crop",
        nom = "Taille du goban"
      }
    }
    if phase_marquage() then
      liste[#liste + 1] = {
        icone = "appbar.search",
        nom = "Estimer"
      }
    end
    return liste
  end,
  action_extra = function(nom, base)
    if nom == "Passer" then
      return base:jouer_humain(function()
        if jeu:deux_passes() then
          message = "La partie est finie (deux passages)."
          return false
        end
        message = nil
        jeu:passer()
        return true
      end)
    else
      if nom == "Taille du goban" then
        return demander_taille(base)
      else
        if nom == "Estimer" then
          return base:jouer_humain(estimer)
        else
          return false
        end
      end
    end
  end,
  extra_actif = function(nom)
    if nom == "Estimer" then
      return phase_marquage()
    end
    return nom ~= "Passer" or not jeu:deux_passes()
  end,
  texte_statut = function()
    local lignes = { }
    if message then
      lignes[#lignes + 1] = message
    end
    local fini = jeu:deux_passes()
    if fini then
      local s = score_courant()
      local verdict
      if s.vainqueur == 1 then
        verdict = "Noirs gagnent"
      else
        if s.vainqueur == 2 then
          verdict = "Blancs gagnent"
        else
          verdict = "Match nul"
        end
      end
      lignes[#lignes + 1] = "Noirs " .. tostring(fr(s.noir)) .. ", Blancs " .. tostring(fr(s.blanc)) .. " (komi " .. tostring(fr(komi_courant())) .. ") — " .. tostring(verdict)
      if phase_marquage() then
        local nb = compte_mortes()
        if nb == 0 then
          lignes[#lignes + 1] = "Marquez les pierres mortes (touchez un groupe) — verdict provisoire."
        else
          lignes[#lignes + 1] = "Marquez les pierres mortes (touchez un groupe) — " .. tostring(nb) .. " pierre(s) morte(s)."
        end
      end
    else
      lignes[#lignes + 1] = "Les " .. tostring(joueurs[jeu.joueur]) .. " jouent."
    end
    lignes[#lignes + 1] = "Goban " .. tostring(jeu.taille) .. "×" .. tostring(jeu.taille) .. ", komi " .. tostring(fr(komi_courant()))
    lignes[#lignes + 1] = "Captures : noirs " .. tostring(jeu.captures[1]) .. ", blancs " .. tostring(jeu.captures[2])
    if jeu.passes == 1 then
      lignes[#lignes + 1] = "Passage : " .. tostring(joueurs[3 - jeu.joueur]) .. " a passé"
    else
      if jeu.passes >= 2 then
        lignes[#lignes + 1] = "Passages : noirs et blancs ont passé"
      end
    end
    return lignes
  end,
  cote_humain = function(cfg)
    return not jeu:deux_passes() and jeu.joueur == cfg.joueur
  end,
  a_la_machine = function(cfg)
    return cfg.machine and not jeu:deux_passes() and jeu.joueur == (3 - cfg.joueur)
  end,
  position_ia = function()
    return AiGo.nouveau({
      taille = jeu.taille,
      plateau = jeu.plateau,
      joueur = jeu.joueur,
      vues = jeu.vues,
      komi = komi_courant(),
      adversaire_a_passe = jeu.journal[#jeu.journal] == "pass"
    })
  end,
  appliquer_coup_machine = function(coup, position)
    if coup == 0 then
      jeu:passer()
      return true
    end
    local x, y = position:vers_xy(coup)
    if not (x) then
      return jeu:passer()
    end
    if jeu:placer(x, y) then
      return true
    end
    local ok, logger = pcall(require, "logger")
    if ok and logger then
      logger.warn("go : coup machine refuse, passage a la place")
    end
    jeu:passer()
    return true
  end,
  joueur_au_trait = function()
    return jeu.joueur
  end,
  coup_vers_brut = function(coup, position)
    if coup == 0 then
      return "pass"
    end
    local x, y = position:vers_xy(coup)
    if not (x) then
      return nil
    end
    return jeu:nom_case(x, y)
  end,
  echelle_analyse = 6.5,
  evaluateur_analyse = function(opts)
    return EvalGo.nouveau({
      uimanager = opts.uimanager,
      echelle = def.echelle_analyse,
      coup_vers_brut = def.coup_vers_brut
    })
  end,
  controleur = function(niveau, delai_ms)
    return Adversaire.nouveau({
      niveau = niveau,
      delai_min = delai_ms,
      moteur = MOD.MOTEUR_TEST or moteur_go
    })
  end
}
local Plateau = BasePlateau.etendre(def)
local Go
do
  local _with_0 = WidgetContainer:extend({
    name = "go",
    is_doc_only = false
  })
  _with_0.init = function(self)
    if self.ui and self.ui.menu then
      self.ui.menu:registerToMainMenu(self)
    end
    if self.ui and self.ui.menu then
      return Dispatcher:registerAction("go_show", {
        category = "none",
        event = "GoShow",
        title = _("Show Go"),
        device = true
      })
    end
  end
  _with_0.addToMainMenu = function(self, menu_items)
    menu_items.go = {
      text = _("Go"),
      sorting_hint = "more_tools",
      callback = function()
        return self:newGo()
      end
    }
  end
  _with_0.newGo = function(self)
    return UIManager:show(Plateau:new({
      parent = self
    }))
  end
  _with_0.onGoShow = function(self)
    return self:newGo()
  end
  Go = _with_0
end
return {
  Plateau = Plateau,
  def = def,
  appliquer_taille = appliquer_taille,
  TAILLES = TAILLES,
  KOMI = KOMI,
  KOMIS = KOMIS,
  komi_courant = komi_courant,
  poser_komi = poser_komi,
  choisir_komi = choisir_komi,
  surveiller_phase = surveiller_phase,
  estimer = estimer,
  basculer_morte = basculer_morte,
  compte_mortes = compte_mortes,
  vider_marquage = vider_marquage,
  liste_morts = liste_morts,
  phase_marquage = phase_marquage,
  marquage = marquage,
  MOD = MOD
}

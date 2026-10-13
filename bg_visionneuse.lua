local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local TextBoxWidget = require("ui/widget/textboxwidget")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local Barre = require("bg_barre").Barre
local Disposition = require("bg_disposition").Disposition
local Courbe = require("bg_courbe")
local floor, max, min
do
  local _obj_0 = math
  floor, max, min = _obj_0.floor, _obj_0.max, _obj_0.min
end
local BOUTONS = {
  {
    icone = "chevron.first",
    nom = "Début",
    action = "debut"
  },
  {
    icone = "chevron.left",
    nom = "Coup précédent",
    action = "precedent"
  },
  {
    icone = "chevron.right",
    nom = "Coup suivant",
    action = "suivant"
  },
  {
    icone = "chevron.last",
    nom = "Fin",
    action = "fin"
  }
}
local BOUTONS_ANALYSE = {
  {
    icone = "chevron.up",
    nom = "Courbe",
    action = "courbe"
  },
  {
    icone = "appbar.search",
    nom = "Critiques",
    action = "critiques"
  }
}
local FERMER = {
  icone = "exit",
  nom = "Fermer",
  action = "fermer"
}
local boutons
boutons = function(analyse)
  local liste = { }
  for _index_0 = 1, #BOUTONS do
    local b = BOUTONS[_index_0]
    liste[#liste + 1] = b
  end
  if analyse then
    for _index_0 = 1, #BOUTONS_ANALYSE do
      local b = BOUTONS_ANALYSE[_index_0]
      liste[#liste + 1] = b
    end
  end
  liste[#liste + 1] = FERMER
  return liste
end
local construire_barre
construire_barre = function(dispo, analyse)
  local desc = { }
  for i, b in ipairs(boutons(analyse)) do
    desc[i] = {
      icone = b.icone,
      nom = b.nom,
      action = b.action,
      actif = true,
      rect = Disposition.bouton_rect(dispo, i)
    }
  end
  return {
    boutons = desc,
    disposition = dispo
  }
end
local CLASSE_FR = {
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
local PAR_CAMP = {
  "blancs",
  "noirs"
}
local nombre_fr
nombre_fr = function(v)
  local s = string.format("%.2f", tonumber(v) or 0)
  s = s:gsub("%.", ",")
  return s == "0,00" and s or "−" .. s
end
local annotation
annotation = function(analyse, k)
  local liste = (analyse or { }).annotations or { }
  if not (k >= 1 and k <= #liste) then
    return nil
  end
  local a = liste[k]
  if not (type(a) == "table" and a.k == k - 1 and a.classe) then
    return nil
  end
  return a
end
local libelle_annotation
libelle_annotation = function(a, camp)
  local morceaux = { }
  if camp then
    morceaux[#morceaux + 1] = camp
  end
  morceaux[#morceaux + 1] = CLASSE_FR[a.classe] or a.classe
  morceaux[#morceaux + 1] = "(" .. tostring(nombre_fr(a.perte)) .. ")"
  local texte = table.concat(morceaux, " ")
  if a.meilleur and a.coup and a.meilleur ~= a.coup then
    return tostring(texte) .. " — meilleur : " .. tostring(a.meilleur)
  else
    return texte
  end
end
local points_analyse
points_analyse = function(analyse)
  if (analyse or { }).points then
    return (analyse or { }).points
  end
  local derives = { }
  local _list_0 = ((analyse or { }).annotations or { })
  for _index_0 = 1, #_list_0 do
    local a = _list_0[_index_0]
    derives[#derives + 1] = {
      k = (a.k or 0) + 1,
      classe = a.classe
    }
  end
  return derives
end
local contient_classe
contient_classe = function(liste, valeur)
  for _, v in ipairs(liste) do
    if v == valeur then
      return true
    end
  end
  return false
end
local critique_lignes
critique_lignes = function(analyse)
  local Analyse = require("bg_analyse")
  local lignes = { }
  local _list_0 = ((analyse or { }).annotations or { })
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local a = _list_0[_index_0]
      if not (a.classe and a.k and contient_classe(Analyse.CRITIQUES, a.classe)) then
        _continue_0 = true
        break
      end
      local numero = a.k + 1
      local texte = tostring(numero) .. ". " .. tostring(PAR_CAMP[a.k % 2 + 1]) .. " — " .. tostring(CLASSE_FR[a.classe] or a.classe) .. " — " .. tostring(a.coup or '?')
      lignes[#lignes + 1] = {
        numero,
        texte
      }
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return lignes
end
local CourbeEcran
do
  local _with_0 = InputContainer:extend({
    modal = true,
    MAX = 12
  })
  _with_0.init = function(self)
    self.parent = self.parent or self.opts and self.opts.parent
    self.visionneuse = self.visionneuse or self.opts and self.opts.visionneuse
    self.largeur = self.largeur or 100
    self.hauteur = self.hauteur or 100
    self.fond = self.fond or Blitbuffer.COLOR_WHITE
    self.domination = self.domination or { }
    self.points = self.points or { }
    self.k_courant = self.k_courant or 0
    self.bb = Blitbuffer.new(self.largeur, self.hauteur)
    self.bb:fill(self.fond)
    Courbe.dessiner(self.bb, self.largeur, self.hauteur, self.domination, self.points, self.k_courant)
    self.image = ImageWidget:new({
      image = self.bb
    })
    self.image.overlap_offset = {
      0,
      0
    }
    self.ges_events = {
      Tap = {
        GestureRange:new({
          ges = "tap",
          range = Geom:new({
            x = 0,
            y = 0,
            w = Device.screen:getWidth(),
            h = Device.screen:getHeight()
          })
        })
      }
    }
    self.key_events = {
      Close = {
        {
          "Back"
        }
      }
    }
    self[1] = FrameContainer:new({
      background = self.fond,
      WidgetContainer:new({
        dimen = Geom:new({
          w = self.largeur,
          h = self.hauteur
        }),
        self.image
      })
    })
    return true
  end
  _with_0.onTap = function(self, _, g)
    local pos = g.pos
    local x = pos.x or pos[1]
    local y = pos.y or pos[2]
    if x < 0 or y < 0 or x >= self.largeur or y >= self.hauteur or #self.domination <= 0 then
      UIManager:close(self)
      return true
    end
    local n = #self.domination
    local k = Courbe.case_depuis_x(x, self.largeur, n)
    local v = self.visionneuse
    if v then
      v:_allouer((k + 1))
    end
    UIManager:close(self)
    return true
  end
  _with_0.onClose = function(self)
    UIManager:close(self)
    return true
  end
  _with_0.onCloseWidget = function(self)
    return true
  end
  CourbeEcran = _with_0
end
local dialogue_critiques
dialogue_critiques = function(v)
  local ButtonDialog = require("ui/widget/buttondialog")
  local MAX = CourbeEcran.MAX
  local lignes = { }
  local tous = critique_lignes(v.analyse)
  local dialog
  local choisir
  choisir = function(numero)
    v:_allouer(numero)
    return UIManager:close(dialog)
  end
  for i = 1, #tous do
    if i > MAX then
      break
    end
    local entry = tous[i]
    lignes[#lignes + 1] = {
      {
        text = entry[2],
        callback = function()
          return choisir(entry[1])
        end
      }
    }
  end
  local reste = #tous - MAX
  if reste > 0 then
    lignes[#lignes + 1] = {
      {
        text = "… " .. tostring(reste) .. " autres",
        callback = function() end
      }
    }
  end
  dialog = ButtonDialog:new({
    title = "Coups critiques",
    modal = true,
    buttons = lignes
  })
  UIManager:show(dialog)
  return dialog
end
local Visionneuse
do
  local _with_0 = InputContainer:extend({
    modal = true,
    parent = nil
  })
  _with_0._fond = function(self)
    if Device.screen.night_mode then
      return Blitbuffer.COLOR_BLACK
    else
      return Blitbuffer.COLOR_WHITE
    end
  end
  _with_0.init = function(self)
    self.width = Device.screen:getWidth()
    self.height = Device.screen:getHeight()
    self.opts = self.opts or { }
    self.base = self.base or self.opts.base
    self.partie = self.partie or self.opts.partie or { }
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = (self.partie.coups or { })
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      self.coups = _accum_0
    end
    self.n = #self.coups
    self.k = 0
    self.erreur = nil
    self.restaure = false
    self.snap = self.base.def.exporter()
    self.analyse = self.opts.analyse
    self.marge = self.base.marge or 10
    self.taille_min_icone = self.base.taille_min_icone or 40
    self.taille_max_icone = self.base.taille_max_icone or Barre.taille_max_icone()
    self.disposition = Disposition.calculer({
      ecran_w = self.width,
      ecran_h = self.height,
      colonnes = self.base.def.colonnes,
      lignes = self.base.def.lignes,
      nb_boutons = #boutons(self.analyse),
      taille_min_icone = self.taille_min_icone,
      taille_max_icone = self.taille_max_icone,
      marge = self.marge
    })
    self.u = self.disposition.plateau.u
    local p = self.disposition.plateau
    self.bb = Blitbuffer.new(p.w, p.h)
    self.bb:fill(self:_fond())
    self.plateau_img = ImageWidget:new({
      image = self.bb
    })
    self.plateau_img.overlap_offset = {
      p.x,
      p.y
    }
    self.texte = TextBoxWidget:new({
      width = self.disposition.texte.w,
      height = self.disposition.texte.h > 0 and self.disposition.texte.h or nil,
      face = Font:getFace("scfont", 20),
      text = ""
    })
    self.texte.overlap_offset = {
      self.disposition.texte.x,
      self.disposition.texte.y
    }
    self.barre = construire_barre(self.disposition, self.analyse)
    local groupe = OverlapGroup:new({ })
    groupe[#groupe + 1] = self.plateau_img
    groupe[#groupe + 1] = self.texte
    groupe[#groupe + 1] = Barre.widget(self.barre)
    self.groupe = groupe
    self[1] = FrameContainer:new({
      background = self:_fond(),
      WidgetContainer:new({
        dimen = Geom:new({
          w = self.width,
          h = self.height
        }),
        groupe
      })
    })
    self:init_gestes()
    self:_allouer(0)
    return self
  end
  _with_0.init_gestes = function(self)
    self.ges_events = {
      Tap = { },
      Hold = { }
    }
    local _list_0 = self.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      local r = b.rect
      self.ges_events.Tap[#self.ges_events.Tap + 1] = GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = r.x,
          y = r.y,
          w = r.w,
          h = r.h
        })
      })
      self.ges_events.Hold[#self.ges_events.Hold + 1] = GestureRange:new({
        ges = "hold",
        range = Geom:new({
          x = r.x,
          y = r.y,
          w = r.w,
          h = r.h
        })
      })
    end
    return true
  end
  _with_0._allouer = function(self, k)
    k = max(0, min(self.n, k))
    local coup
    if k > 0 then
      coup = self.coups[k]
    else
      coup = nil
    end
    if not (self.base.def.rejouer) then
      self.erreur = "Rejeu coup par coup indisponible pour ce jeu"
      self:_maj_barre()
      self.texte:setText(self:statut())
      return false
    end
    local liste
    do
      local _accum_0 = { }
      local _len_0 = 1
      for i, c in ipairs(self.coups) do
        if i <= k then
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
      end
      liste = _accum_0
    end
    if not (self.base.def.rejouer(liste)) then
      self.erreur = "Coup n°" .. tostring(k) .. " illégal : " .. tostring(coup)
      self:_maj_barre()
      self.texte:setText(self:statut())
      return false
    end
    self.k = k
    self.erreur = nil
    self:_maj_barre()
    self:_position()
    return true
  end
  _with_0.debut = function(self)
    return self:_allouer(0)
  end
  _with_0.fin = function(self)
    return self:_allouer(self.n)
  end
  _with_0.precedent = function(self)
    return self:_allouer(self.k - 1)
  end
  _with_0.suivant = function(self)
    return self:_allouer(self.k + 1)
  end
  _with_0.ctx = function(self)
    return {
      nuit = Device.screen.night_mode,
      orientation = self.base.orien and true or false,
      u = self.u,
      aide = false
    }
  end
  _with_0._position = function(self)
    self.base.def.dessiner(self.bb, self.u, self:ctx())
    self.texte:setText(self:statut())
    UIManager:setDirty(self, function()
      return "ui", self[1][1].dimen
    end)
    return true
  end
  _with_0._maj_barre = function(self)
    local _list_0 = self.barre.boutons
    for _index_0 = 1, #_list_0 do
      local b = _list_0[_index_0]
      local actif = true
      local _exp_0 = b.action
      if "debut" == _exp_0 or "precedent" == _exp_0 then
        actif = self.k > 0
      elseif "suivant" == _exp_0 or "fin" == _exp_0 then
        actif = self.k < self.n
      end
      b.actif = actif
      b.dim = not actif
      if b.icone_widget then
        b.icone_widget.dim = b.dim
      end
    end
    return true
  end
  _with_0.entete = function(self)
    local p = self.partie
    local morceaux = { }
    if p.date then
      morceaux[#morceaux + 1] = p.date
    end
    local acteurs = { }
    if p.blancs then
      acteurs[#acteurs + 1] = p.blancs
    end
    if p.noirs then
      acteurs[#acteurs + 1] = p.noirs
    end
    if #acteurs > 0 then
      morceaux[#morceaux + 1] = tostring(table.concat(acteurs, ' – ')) .. " (" .. tostring(p.resultat or '*') .. ")"
    end
    return table.concat(morceaux, "  ")
  end
  _with_0._ligne_coup = function(self)
    if self.k == 0 then
      return "Position initiale (0 / " .. tostring(self.n) .. ")"
    end
    local detail = nil
    if self.base.def.noter_dernier then
      local texte = self.base.def.noter_dernier()
      detail = texte and texte:match("^.-:%s*(.+)$")
    end
    detail = detail or tostring(self.k % 2 == 1 and 'blancs' or 'noirs') .. " " .. tostring(self.coups[self.k])
    return "Coup " .. tostring(self.k) .. " / " .. tostring(self.n) .. " : " .. tostring(detail)
  end
  _with_0.statut = function(self)
    local lignes = { }
    local entete = self:entete()
    if entete ~= "" then
      lignes[#lignes + 1] = entete
    end
    if self.erreur then
      lignes[#lignes + 1] = self.erreur
    else
      lignes[#lignes + 1] = self:_ligne_coup()
    end
    if self.opts.annotations then
      local a = self.opts.annotations(self.k)
      if a and a.texte and tostring(a.texte) ~= "" then
        lignes[#lignes + 1] = tostring(a.texte)
      end
    else
      if self.analyse and self.k > 0 then
        local a = annotation(self.analyse, self.k)
        if a then
          lignes[#lignes + 1] = libelle_annotation(a)
        end
      end
    end
    return table.concat(lignes, "\n")
  end
  _with_0.ecran_courbe = function(self)
    local analyse = self.analyse
    local ecran = CourbeEcran:new({
      parent = self,
      visionneuse = self,
      largeur = self.disposition.plateau.w,
      hauteur = self.disposition.plateau.h,
      fond = self:_fond(),
      domination = analyse.domination or { },
      points = points_analyse(analyse),
      k_courant = self.k - 1
    })
    UIManager:show(ecran)
    return true
  end
  _with_0.ecran_critiques = function(self)
    local ButtonDialog = require("ui/widget/buttondialog")
    dialogue_critiques(self)
    return true
  end
  _with_0.onTap = function(self, _, g)
    local pos = g.pos
    local x = pos.x or pos[1]
    local y = pos.y or pos[2]
    local b = Barre.trouver(self.barre, x, y)
    if not (b and b.actif) then
      return true
    end
    local _exp_0 = b.action
    if "debut" == _exp_0 then
      self:debut()
    elseif "precedent" == _exp_0 then
      self:precedent()
    elseif "suivant" == _exp_0 then
      self:suivant()
    elseif "fin" == _exp_0 then
      self:fin()
    elseif "fermer" == _exp_0 then
      self:fermer()
    elseif "courbe" == _exp_0 then
      self:ecran_courbe()
    elseif "critiques" == _exp_0 then
      self:ecran_critiques()
    end
    return true
  end
  _with_0.onHold = function(self, _, g)
    local pos = g.pos
    local b = Barre.trouver(self.barre, (pos.x or pos[1]), (pos.y or pos[2]))
    if b then
      Barre.afficher_nom(b.nom)
    end
    return true
  end
  _with_0._restaurer = function(self)
    if self.restaure then
      return true
    end
    self.restaure = true
    if self.snap and self.base.def.importer then
      self.base.def.importer(self.snap)
    end
    if self.base.redessiner then
      self.base:redessiner()
    end
    return true
  end
  _with_0.fermer = function(self)
    self:_restaurer()
    UIManager:close(self)
    return true
  end
  _with_0.onShow = function(self)
    UIManager:setDirty(self, function()
      return "ui", self[1] and self[1][1] and self[1][1].dimen
    end)
    return true
  end
  _with_0.onCloseWidget = function(self)
    self:_restaurer()
    self.ges_events = { }
    UIManager:setDirty(nil, "full")
    return true
  end
  _with_0.onSetRotationMode = function(self, mode)
    if not mode then
      return false
    end
    self.width = Device.screen:getWidth()
    self.height = Device.screen:getHeight()
    self.disposition = Disposition.calculer({
      ecran_w = self.width,
      ecran_h = self.height,
      colonnes = self.base.def.colonnes,
      lignes = self.base.def.lignes,
      nb_boutons = #BOUTONS,
      taille_min_icone = self.taille_min_icone,
      taille_max_icone = self.taille_max_icone,
      marge = self.marge
    })
    self.u = self.disposition.plateau.u
    local p = self.disposition.plateau
    self.bb = Blitbuffer.new(p.w, p.h)
    self.bb:fill(self:_fond())
    self.plateau_img = ImageWidget:new({
      image = self.bb
    })
    self.plateau_img.overlap_offset = {
      p.x,
      p.y
    }
    self.texte = TextBoxWidget:new({
      width = self.disposition.texte.w,
      height = self.disposition.texte.h > 0 and self.disposition.texte.h or nil,
      face = Font:getFace("scfont", 20),
      text = ""
    })
    self.texte.overlap_offset = {
      self.disposition.texte.x,
      self.disposition.texte.y
    }
    self.barre = construire_barre(self.disposition)
    local groupe = OverlapGroup:new({ })
    groupe[#groupe + 1] = self.plateau_img
    groupe[#groupe + 1] = self.texte
    groupe[#groupe + 1] = Barre.widget(self.barre)
    self.groupe = groupe
    self[1] = FrameContainer:new({
      background = self:_fond(),
      WidgetContainer:new({
        dimen = Geom:new({
          w = self.width,
          h = self.height
        }),
        groupe
      })
    })
    self:init_gestes()
    self:_maj_barre()
    self:_position()
    return true
  end
  Visionneuse = _with_0
end
Visionneuse.ouvrir = function(base, partie, opts)
  if opts == nil then
    opts = { }
  end
  local v = Visionneuse:new({
    base = base,
    partie = partie,
    opts = opts or { }
  })
  UIManager:show(v)
  return v
end
return {
  Visionneuse = Visionneuse,
  ouvrir = Visionneuse.ouvrir,
  CourbeEcran = CourbeEcran,
  CLASSE_FR = CLASSE_FR,
  annotation = annotation,
  libelle_annotation = libelle_annotation,
  points_analyse = points_analyse,
  critique_lignes = critique_lignes
}

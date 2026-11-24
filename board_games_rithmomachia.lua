local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Font = require("ui/font")
local RenderText = require("ui/rendertext")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ButtonDialog = require("ui/widget/buttondialog")
local InfoMessage = require("ui/widget/infomessage")
local _ = require("gettext")
local min, max, floor
do
  local _obj_0 = math
  min, max, floor = _obj_0.min, _obj_0.max, _obj_0.floor
end
local insert
insert = table.insert
local open
open = io.open
local def
local Moteur = require("ai_rithmomachia")
local V = require("victoires_ui")
local BG = require("bg_ouverture")
local BasePlateau = require("bg_plateau").BasePlateau
local ui_common = require("ui_common")
local Notation = require("bg_notation")
local Rot = require("bg_rotation")
local BLANC, NOIR = V.BLANC, V.NOIR
local ROWS, COLS = V.ROWS, V.COLS
local ok_ds, DataStorage = pcall(require, "datastorage")
local FICHIER_PARTIE = "rithmomachia_partie.sav"
local FICHIER_CONFIG = "rithmomachia_config.sav"
local CHEMIN_PARTIE = ok_ds and tostring(DataStorage.getDataDir()) .. "/" .. tostring(FICHIER_PARTIE) or nil
local trace = ui_common.traceur("rithmomachia")
local valeur_de
valeur_de = function(p)
  if not (p) then
    return 0
  end
  if not (p.forme == "pyramide") then
    return p.valeur
  end
  local s = 0
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    s = s + e.valeur
  end
  return s
end
local case_nom
case_nom = function(x, y)
  return Notation.nom(COLS + 1 - x, y, ROWS, true)
end
local LETTRE = {
  rond = "R",
  triangle = "T",
  carre = "C",
  pyramide = "P"
}
local cle_reserve
cle_reserve = function(p)
  if p.forme == "pyramide" then
    local etages
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = p.etages
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = tostring(LETTRE[e.forme]) .. tostring(e.valeur)
        _len_0 = _len_0 + 1
      end
      etages = _accum_0
    end
    table.sort(etages)
    return (tostring(p.couleur) .. "P{") .. table.concat(etages, "+") .. "}"
  else
    return tostring(p.couleur) .. tostring(LETTRE[p.forme]) .. tostring(p.valeur)
  end
end
local coder_victimes
coder_victimes = function(vs)
  local parts = { }
  for _index_0 = 1, #vs do
    local v = vs[_index_0]
    local s = case_nom(v.pos[1], v.pos[2])
    if v.etage then
      s = s .. ":" .. tostring(v.etage)
    end
    parts[#parts + 1] = s
  end
  return table.concat(parts, ",")
end
local codage_coup
codage_coup = function(c)
  if c.type == "retour" then
    return "+" .. tostring(case_nom(c.arrivee[1], c.arrivee[2])) .. "=" .. tostring(cle_reserve(c.choix.entry))
  end
  local base = tostring(case_nom(c.depart[1], c.depart[2]))
  local va = c.victimes_avant
  if va and #va > 0 then
    base = base .. ("x" .. coder_victimes(va))
    base = base .. (">" .. case_nom(c.relais[1], c.relais[2]))
  end
  base = base .. case_nom(c.arrivee[1], c.arrivee[2])
  if not (c.victimes and #c.victimes > 0) then
    return base
  end
  return base .. "x" .. coder_victimes(c.victimes)
end
local victoires_memorisees
victoires_memorisees = function()
  local ok, r = pcall(BG.Reglages.charger, "rithmomachia")
  if not (ok and type(r) == "table") then
    r = { }
  end
  if type(r.victoires) == "table" then
    local valide, cfg = V.valider(V.selection_depuis_config(r.victoires))
    if valide then
      return cfg
    end
  end
  return V.defaut()
end
local peindre_forme
peindre_forme = function(bb, forme, cx, cy, r, c)
  local _exp_0 = forme
  if "rond" == _exp_0 then
    bb:paintCircle(cx, cy, r, c)
    return bb:paintCircle(cx, cy, r, c, 1)
  elseif "triangle" == _exp_0 then
    for y = cy - r, cy + r do
      local progress = (y - (cy - r)) / (2 * r)
      local span = floor(r * progress)
      bb:paintRect(cx - span, y, 2 * span, 1, c)
    end
  elseif "carre" == _exp_0 then
    return bb:paintRect(cx - r, cy - r, 2 * r, 2 * r, c)
  elseif "pyramide" == _exp_0 then
    for y = cy - r, cy do
      local progress = (y - (cy - r)) / r
      local span = floor(r * progress)
      bb:paintRect(cx - span, y, 2 * span, 1, c)
    end
    return bb:paintRect(cx - r, cy, r * 2, r, c)
  end
end
local construire_sprite
construire_sprite = function(piece, u, font, sombre)
  if sombre == nil then
    sombre = false
  end
  local r = floor(u * 0.4)
  local size = floor(2 * r) + 4
  local bb = Blitbuffer.new(size, size)
  local cx = floor(size / 2)
  local cy = floor(size / 2)
  local noir = piece.couleur == NOIR
  local fond
  if sombre then
    fond = Blitbuffer.COLOR_GRAY_E
  else
    fond = Blitbuffer.COLOR_WHITE
  end
  bb:fill(fond)
  local c = noir and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
  if not (noir) then
    peindre_forme(bb, piece.forme, cx, cy, r + 2, Blitbuffer.COLOR_BLACK)
  end
  peindre_forme(bb, piece.forme, cx, cy, r, c)
  local v = valeur_de(piece)
  if v and v > 0 then
    local text = tostring(v)
    local fw = floor(u * 0.2)
    local dx = floor((fw * 0.9 * #text) / 2)
    local dy = -floor(fw * 1)
    local tc = noir and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    RenderText:renderUtf8Text(bb, cx - dx, cy - dy, font, text, true, true, tc)
  end
  return {
    r = r,
    bb = bb,
    size = size,
    draw = function(dest, x, y)
      return dest:blitFrom(bb, x - floor(size / 2), y - floor(size / 2))
    end,
    free = function()
      return bb:free()
    end
  }
end
local S = {
  jeu = Moteur.nouveau({
    victoires = V.defaut(),
    nul_apres = 100
  }),
  victoires = V.defaut(),
  vsel = nil,
  nul_apres = 100,
  coups_joues = 0,
  journal = { },
  origine_pyramides = nil,
  selection = nil,
  dests = nil,
  capture_apres = nil,
  capture_avant = nil,
  reserve_selection = nil,
  message = "",
  victoires_attente = nil,
  sauvegarde_finie = false,
  cfg_partie = nil,
  cfg_actuel = nil,
  sprites = { },
  sprites_tournes = { },
  sprite_u = nil,
  font = nil,
  dialogue_victoires = nil,
  dialogue_choix = nil,
  dialogue_pyramide = nil,
  dialogue_reserve = nil,
  suite_ouverture = nil
}
S.vsel = V.selection_depuis_config(S.victoires)
local sprite_pour
sprite_pour = function(piece, u, sombre)
  local cache = S.sprites[piece]
  if not (cache) then
    cache = { }
    S.sprites[piece] = cache
  end
  local par = sombre and 1 or 2
  local sp = cache[par]
  if not (sp) then
    sp = construire_sprite(piece, u, S.font, sombre)
    cache[par] = sp
  end
  return sp
end
local sprite_tourne_pour
sprite_tourne_pour = function(piece, u, sombre)
  local cache = S.sprites_tournes[piece]
  if not (cache) then
    cache = { }
    S.sprites_tournes[piece] = cache
  end
  local par = sombre and 1 or 2
  local rs = cache[par]
  if not (rs) then
    local sp = sprite_pour(piece, u, sombre)
    rs = sp.bb:rotatedCopy(180)
    cache[par] = rs
  end
  return rs
end
local dessiner_piece
dessiner_piece = function(bb, piece, u, sombre, cx, cy, tourne)
  if tourne then
    local rs = sprite_tourne_pour(piece, u, sombre)
    local rs_taille = S.sprites[piece] and S.sprites[piece][sombre and 1 or 2] and S.sprites[piece][sombre and 1 or 2].size or rs:getWidth()
    return bb:blitFrom(rs, floor(cx - rs_taille / 2), floor(cy - rs_taille / 2))
  else
    local sp = sprite_pour(piece, u, sombre)
    return sp.draw(bb, cx, cy)
  end
end
local copier_origine
copier_origine = function(src)
  src = src or Moteur.PYRAMIDES
  local copie = { }
  local _list_0 = {
    BLANC,
    NOIR
  }
  for _index_0 = 1, #_list_0 do
    local j = _list_0[_index_0]
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_1 = (src[j] or { })
      for _index_1 = 1, #_list_1 do
        local e = _list_1[_index_1]
        _accum_0[_len_0] = {
          forme = e.forme,
          valeur = e.valeur
        }
        _len_0 = _len_0 + 1
      end
      copie[j] = _accum_0
    end
  end
  return copie
end
local pyramides_origine
pyramides_origine = function()
  return S.origine_pyramides or copier_origine()
end
local cle_etage
cle_etage = function(etage)
  return tostring(etage.forme) .. "|" .. tostring(etage.valeur)
end
local FORME_PAR_LETTRE = {
  R = "rond",
  T = "triangle",
  C = "carre"
}
local encoder_etages
encoder_etages = function(etages)
  return table.concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #etages do
      local e = etages[_index_0]
      _accum_0[_len_0] = tostring(LETTRE[e.forme]) .. tostring(e.valeur)
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), "+")
end
local decoder_etages
decoder_etages = function(texte)
  local etages = { }
  for part in (texte or ""):gmatch("[^+]+") do
    local _continue_0 = false
    repeat
      local lettre, valeur = part:match("^([RTC])(%d+)$")
      if not (lettre) then
        _continue_0 = true
        break
      end
      etages[#etages + 1] = {
        forme = FORME_PAR_LETTRE[lettre],
        valeur = tonumber(valeur)
      }
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return etages
end
local lire_origine_texte
lire_origine_texte = function(txt)
  local origine = { }
  local _list_0 = {
    BLANC,
    NOIR
  }
  for _index_0 = 1, #_list_0 do
    local j = _list_0[_index_0]
    local ligne = nil
    for l in (txt or ""):gmatch("[^\n]+") do
      local v = l:match("^origine" .. tostring(j) .. "=(.*)$")
      if v then
        ligne = v
      end
    end
    if not (ligne) then
      return nil
    end
    local etages = decoder_etages(ligne)
    if #etages == 0 then
      return nil
    end
    origine[j] = etages
  end
  return origine
end
local lire_origine_config
lire_origine_config = function(cfg)
  if not (cfg and cfg.origine1 and cfg.origine2) then
    return nil
  end
  local a, b = decoder_etages(cfg.origine1), decoder_etages(cfg.origine2)
  if #a == 0 or #b == 0 then
    return nil
  end
  return {
    [BLANC] = a,
    [NOIR] = b
  }
end
local restantes_pyramides
restantes_pyramides = function(jeu)
  local restants = {
    [BLANC] = { },
    [NOIR] = { }
  }
  if not (jeu) then
    return restants
  end
  local ajouter
  ajouter = function(p)
    if not (p and p.forme == "pyramide" and restants[p.couleur]) then
      return 
    end
    local _list_0 = (p.etages or { })
    for _index_0 = 1, #_list_0 do
      local e = _list_0[_index_0]
      restants[p.couleur][cle_etage(e)] = true
    end
  end
  if jeu.piece then
    for y = 1, ROWS do
      for x = 1, COLS do
        ajouter(jeu:piece(x, y))
      end
    end
  end
  local _list_0 = {
    BLANC,
    NOIR
  }
  for _index_0 = 1, #_list_0 do
    local j = _list_0[_index_0]
    local _list_1 = (jeu.reserve and jeu.reserve[j] or { })
    for _index_1 = 1, #_list_1 do
      local p = _list_1[_index_1]
      ajouter(p)
    end
  end
  return restants
end
local contient_etages
contient_etages = function(liste, restants)
  local presents = { }
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    presents[cle_etage(e)] = true
  end
  for cle in pairs(restants) do
    if not (presents[cle]) then
      return false
    end
  end
  return true
end
local deduire_origine
deduire_origine = function(jeu)
  local restants = restantes_pyramides(jeu)
  local choix = { }
  local _list_0 = {
    BLANC,
    NOIR
  }
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local j = _list_0[_index_0]
      if next(restants[j]) == nil then
        _continue_0 = true
        break
      end
      local _list_1 = {
        BLANC,
        NOIR
      }
      for _index_1 = 1, #_list_1 do
        local k = _list_1[_index_1]
        if contient_etages(Moteur.PYRAMIDES[k], restants[j]) then
          choix[j] = k
          break
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  local _list_1 = {
    BLANC,
    NOIR
  }
  for _index_0 = 1, #_list_1 do
    local j = _list_1[_index_0]
    if not (choix[j]) then
      local autre = 3 - j
      if choix[autre] then
        choix[j] = 3 - choix[autre]
      else
        choix[j] = j
      end
    end
  end
  return copier_origine({
    [BLANC] = Moteur.PYRAMIDES[choix[BLANC]],
    [NOIR] = Moteur.PYRAMIDES[choix[NOIR]]
  })
end
local connaitre_origine
connaitre_origine = function(txt, jeu)
  return lire_origine_texte(txt) or deduire_origine(jeu)
end
local etages_pyramides
etages_pyramides = function(jeu, origine)
  if not (jeu) then
    jeu = S.jeu
  end
  local restants = {
    [BLANC] = { },
    [NOIR] = { }
  }
  if jeu and jeu.piece then
    for y = 1, ROWS do
      for x = 1, COLS do
        local _continue_0 = false
        repeat
          local p = jeu:piece(x, y)
          if not (p and p.forme == "pyramide" and restants[p.couleur]) then
            _continue_0 = true
            break
          end
          local etages = p.etages or { }
          for _index_0 = 1, #etages do
            local e = etages[_index_0]
            restants[p.couleur][cle_etage(e)] = true
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
    end
  end
  local origines = origine or pyramides_origine()
  local lignes = { }
  local _list_0 = {
    BLANC,
    NOIR
  }
  for _index_0 = 1, #_list_0 do
    local j = _list_0[_index_0]
    local etages = { }
    local total = 0
    local _list_1 = origines[j]
    for _index_1 = 1, #_list_1 do
      local o = _list_1[_index_1]
      local present = restants[j][cle_etage(o)] == true
      if present then
        total = total + o.valeur
      end
      etages[#etages + 1] = {
        forme = o.forme,
        valeur = o.valeur,
        present = present
      }
    end
    lignes[#lignes + 1] = {
      couleur = j,
      etiquette = j == BLANC and "Blancs" or "Noirs",
      etages = etages,
      total = total
    }
  end
  return lignes
end
local APERCU_COLONNES = 6
local APERCU_PIECE_MAX = 48
local APERCU_ECART = 3
local APERCU_MARGE = 2
local GEOMETRIE_NULLE = {
  largeur = 0,
  piece = 0,
  etiquette = 0,
  total = 0,
  x_etages = 0,
  x_total = 0,
  pas = 0,
  ligne_h = 0,
  police = 0,
  hauteur = 0
}
local geometrie_apercu
geometrie_apercu = function(largeur, hauteur_dispo)
  if hauteur_dispo == nil then
    hauteur_dispo = nil
  end
  largeur = floor(max(0, type(largeur) == "number" and largeur or 0))
  if largeur < 1 then
    return GEOMETRIE_NULLE
  end
  local piece = floor((largeur - 2 * APERCU_MARGE - (APERCU_COLONNES + 1) * APERCU_ECART) / (APERCU_COLONNES + 3))
  piece = min(APERCU_PIECE_MAX, piece)
  piece = max(4, piece)
  if hauteur_dispo then
    piece = max(4, min(piece, floor(hauteur_dispo / 2) - APERCU_ECART))
  end
  local etiquette = floor(piece * 1.8)
  local total = floor(piece * 1.0)
  local x_etages = APERCU_MARGE + etiquette + APERCU_ECART
  local x_total = largeur - APERCU_MARGE - total
  local place = x_total - APERCU_ECART - x_etages - APERCU_COLONNES * piece
  local pas = piece + APERCU_ECART
  if APERCU_COLONNES > 1 and place > 0 then
    pas = pas + floor(place / (APERCU_COLONNES - 1))
  end
  local ligne_h = piece + max(4, floor(piece * 0.3))
  return {
    largeur = largeur,
    piece = piece,
    etiquette = etiquette,
    total = total,
    x_etages = x_etages,
    x_total = x_total,
    pas = pas,
    ligne_h = ligne_h,
    police = max(8, floor(piece * 0.45)),
    hauteur = 2 * ligne_h
  }
end
local faces_apercu = { }
local face_apercu
face_apercu = function(px)
  local taille = ui_common.taille_px_vers_police(max(8, floor(px)))
  local face = faces_apercu[taille]
  if not (face) then
    face = Font:getFace("scfont", taille)
    faces_apercu[taille] = face
  end
  return face
end
local texte_centre
texte_centre = function(bb, cx, cy, r, face, texte, c)
  local fw = max(1, floor(r * 0.5))
  local dx = floor((fw * 0.9 * #texte) / 2)
  RenderText:renderUtf8Text(bb, cx - dx, cy + fw, face, texte, true, true, c)
  return true
end
local dessiner_etage
dessiner_etage = function(bb, etage, couleur, piece, cx, cy, face)
  local r = max(1, floor(piece * 0.4))
  local noir = couleur == NOIR
  if etage.present then
    local c = noir and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    if not (noir) then
      peindre_forme(bb, etage.forme, cx, cy, r + 2, Blitbuffer.COLOR_BLACK)
    end
    peindre_forme(bb, etage.forme, cx, cy, r, c)
    local tc = noir and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    texte_centre(bb, cx, cy, r, face, tostring(etage.valeur), tc)
  else
    peindre_forme(bb, etage.forme, cx, cy, r, Blitbuffer.COLOR_GRAY)
    texte_centre(bb, cx, cy, r, face, tostring(etage.valeur), Blitbuffer.COLOR_GRAY)
    bb:paintRect(cx - r - 2, cy - 1, 2 * r + 4, 2, Blitbuffer.COLOR_BLACK)
  end
  return true
end
local dessiner_apercu
dessiner_apercu = function(bb, rect)
  if not (bb and rect) then
    return nil
  end
  local largeur = rect.w or rect.width or 0
  local hauteur = rect.h or rect.height or 0
  local g = geometrie_apercu(largeur, hauteur)
  if g.piece <= 0 or g.hauteur <= 0 then
    return nil
  end
  bb:fill(Blitbuffer.COLOR_WHITE)
  local face_libelle = face_apercu(g.police)
  local face_chiffre = face_apercu(g.piece * 0.28)
  local ligne_h = max(1, floor(hauteur / 2))
  local lignes = etages_pyramides(S.jeu)
  for i, ligne in ipairs(lignes) do
    local cy = floor(ligne_h * (i - 0.5))
    RenderText:renderUtf8Text(bb, APERCU_MARGE, cy + floor(g.police * 0.35), face_libelle, ligne.etiquette, true, true, Blitbuffer.COLOR_BLACK)
    for k, etage in ipairs(ligne.etages) do
      local cx = g.x_etages + floor((k - 1) * g.pas + g.piece / 2)
      dessiner_etage(bb, etage, ligne.couleur, g.piece, cx, cy, face_chiffre)
    end
    local texte = tostring(ligne.total)
    local chasse = floor(g.police * 0.6 * #texte)
    RenderText:renderUtf8Text(bb, g.x_total + max(0, floor((g.total - chasse) / 2)), cy + floor(g.police * 0.35), face_libelle, texte, true, true, Blitbuffer.COLOR_BLACK)
  end
  return true
end
local sans_verification = false
local REGLE_SANS_VERIFICATION = "rithmomachia_sans_verification"
local lire_reglage_sans_verification
lire_reglage_sans_verification = function()
  if not (G_reader_settings and G_reader_settings.readSetting) then
    return false
  end
  return G_reader_settings:readSetting(REGLE_SANS_VERIFICATION) == true
end
local ecrire_reglage_sans_verification
ecrire_reglage_sans_verification = function()
  if not (G_reader_settings and G_reader_settings.saveSetting) then
    return false
  end
  G_reader_settings:saveSetting(REGLE_SANS_VERIFICATION, sans_verification)
  if G_reader_settings.close then
    G_reader_settings:close()
  end
  return true
end
local regler_sans_verification
regler_sans_verification = function(valeur, p)
  sans_verification = valeur and true or false
  if S.jeu then
    S.jeu.sans_verification = sans_verification
  end
  ecrire_reglage_sans_verification()
  trace("sans vérification", sans_verification)
  if p and p.rafraichir_barre then
    p:rafraichir_barre()
  end
  return sans_verification
end
local vider_selection
vider_selection = function()
  S.selection, S.dests, S.reserve_selection, S.message = nil, nil, nil, ""
  S.capture_apres, S.capture_avant = nil, nil
end
local jouer_coup
jouer_coup = function(c)
  S.journal = S.journal or { }
  S.jeu:jouer(c)
  S.coups_joues = (S.coups_joues or 0) + 1
  S.journal[#S.journal + 1] = codage_coup(c)
  vider_selection()
  return true
end
local selectionner
selectionner = function(x, y)
  if not (V.piece_du_trait(S.jeu, x, y)) then
    S.selection, S.dests, S.capture_apres, S.capture_avant = nil, nil, nil, nil
    S.message = "Sélectionnez une pièce du joueur au trait."
    return false
  end
  S.capture_apres, S.capture_avant = nil, nil
  S.selection = {
    x,
    y
  }
  S.dests = S.jeu:destinations({
    x,
    y
  })
  local _list_0 = S.dests
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    d.capture = d.regulier and #(S.jeu:captures_apres({
      x,
      y
    }, {
      d.x,
      d.y
    }, { }, nil)) > 0
  end
  local avant = S.jeu:captures_avant({
    x,
    y
  })
  if #avant > 0 then
    S.capture_avant = {
      depart = {
        x,
        y
      },
      options = avant,
      choisies = { },
      relais = nil,
      attente_relais = false
    }
    S.message = "Captures avant possibles : cochez vos victimes, puis votre pièce."
  else
    S.message = ""
  end
  return true
end
local cle_victime
cle_victime = function(v)
  return tostring(v.pos[1]) .. "," .. tostring(v.pos[2])
end
local options_par_case
options_par_case = function(options)
  local map, ordre = { }, { }
  for _index_0 = 1, #options do
    local v = options[_index_0]
    local cle = cle_victime(v)
    if not (map[cle]) then
      map[cle] = { }
      ordre[#ordre + 1] = cle
    end
    insert(map[cle], v)
  end
  return map, ordre
end
local victimes_retenues
victimes_retenues = function(choisies)
  local liste
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _, v in pairs((choisies or { })) do
      _accum_0[_len_0] = v
      _len_0 = _len_0 + 1
    end
    liste = _accum_0
  end
  table.sort(liste, function(a, b)
    return a.pos[2] ~= b.pos[2] and a.pos[2] < b.pos[2] or (a.pos[2] == b.pos[2] and a.pos[1] < b.pos[1])
  end)
  return liste
end
local rafraichir_plateau
rafraichir_plateau = function()
  local b = def._base
  if b and b.redessiner then
    b:redessiner()
  end
  return true
end
local valider_et_jouer
valider_et_jouer = function(c)
  if not (S.jeu:coup_legal(c)) then
    S.message = "Coup illégal : vérifiez les victimes choisies."
    return false
  end
  return jouer_coup(c)
end
local coup_capture_apres
coup_capture_apres = function()
  local ca = S.capture_apres
  return {
    type = "mouvement",
    depart = ca.depart,
    arrivee = ca.arrivee,
    victimes = victimes_retenues(ca.choisies),
    victimes_avant = ca.victimes_avant or { },
    relais = ca.relais,
    choix = { }
  }
end
local entrer_capture_apres
entrer_capture_apres = function(depart, arrivee, options, victimes_avant, relais)
  S.capture_avant = nil
  S.capture_apres = {
    depart = depart,
    arrivee = arrivee,
    options = options,
    choisies = { },
    relais = relais,
    victimes_avant = victimes_avant or { }
  }
  S.selection = {
    arrivee[1],
    arrivee[2]
  }
  S.dests = nil
  S.message = "Captures possibles : touchez vos victimes, puis votre pièce pour valider."
  return false
end
local choisir_victime
choisir_victime = function(cle, v)
  if S.capture_apres then
    S.capture_apres.choisies[cle] = v
  elseif S.capture_avant then
    S.capture_avant.choisies[cle] = v
  else
    return false
  end
  rafraichir_plateau()
  return true
end
local ouvrir_choix_pyramide
ouvrir_choix_pyramide = function(cle, options)
  if S.dialogue_pyramide then
    UIManager:close(S.dialogue_pyramide)
  end
  local lignes = { }
  for _index_0 = 1, #options do
    local v = options[_index_0]
    local texte = nil
    if v.etage then
      local py = S.jeu:piece(v.pos[1], v.pos[2])
      local etage = py and py.etages and py.etages[v.etage]
      texte = "Capturer l'étage " .. (etage and V.etiquette_piece(etage) or tostring(v.etage))
    else
      texte = "Capturer toute la pyramide"
    end
    insert(lignes, {
      {
        text = texte,
        callback = function()
          UIManager:close(S.dialogue_pyramide)
          S.dialogue_pyramide = nil
          return choisir_victime(cle, v)
        end
      }
    })
  end
  insert(lignes, {
    {
      text = "Annuler",
      callback = function()
        UIManager:close(S.dialogue_pyramide)
        S.dialogue_pyramide = nil
      end
    }
  })
  S.dialogue_pyramide = ButtonDialog:new({
    title = "Choix de capture",
    modal = true,
    buttons = lignes
  })
  UIManager:show(S.dialogue_pyramide)
  return false
end
local tap_capture_apres
tap_capture_apres = function(x, y)
  local ca = S.capture_apres
  local cle = tostring(x) .. "," .. tostring(y)
  if (x == ca.arrivee[1] and y == ca.arrivee[2]) or (V.piece_du_trait(S.jeu, x, y)) then
    return valider_et_jouer(coup_capture_apres())
  end
  local opts = (options_par_case(ca.options))[cle]
  if not (opts) then
    S.message = "Touchez une victime possible, ou votre pièce pour valider."
    return false
  end
  if ca.choisies[cle] then
    ca.choisies[cle] = nil
    S.message = "Victime retirée."
    rafraichir_plateau()
    return false
  end
  if not (#opts > 1) then
    ca.choisies[cle] = opts[1]
    local p = S.jeu:piece(x, y)
    S.message = "Victime retenue : " .. tostring(p and V.etiquette_piece(p) or "?") .. "."
    rafraichir_plateau()
    return false
  end
  ouvrir_choix_pyramide(cle, opts)
  return false
end
local tenter_destination
tenter_destination = function(depart, arrivee)
  local options = S.jeu:captures_apres(depart, arrivee, { }, nil)
  if #options == 0 then
    return valider_et_jouer({
      type = "mouvement",
      depart = depart,
      arrivee = arrivee,
      victimes = { },
      victimes_avant = { },
      relais = nil,
      choix = { }
    })
  end
  entrer_capture_apres(depart, arrivee, options)
  return false
end
local trouver_destination
trouver_destination = function(dests, x, y)
  dests = dests or { }
  for _index_0 = 1, #dests do
    local d = dests[_index_0]
    if d.x == x and d.y == y then
      return d
    end
  end
  return nil
end
local abandonner_avant
abandonner_avant = function()
  vider_selection()
  return false
end
local cocher_victime_avant
cocher_victime_avant = function(cle, opts)
  local ca = S.capture_avant
  if ca.choisies[cle] then
    ca.choisies[cle] = nil
    S.message = "Victime avant retirée."
    rafraichir_plateau()
    return false
  end
  if not (#opts > 1) then
    ca.choisies[cle] = opts[1]
    local p = S.jeu:piece(opts[1].pos[1], opts[1].pos[2])
    S.message = "Victime avant retenue : " .. tostring(p and V.etiquette_piece(p) or "?") .. "."
    rafraichir_plateau()
    return false
  end
  ouvrir_choix_pyramide(cle, opts)
  return false
end
local choisir_relais
choisir_relais = function(ca, x, y)
  ca.relais = {
    x,
    y
  }
  ca.attente_relais = false
  S.selection = {
    x,
    y
  }
  local dests = S.jeu:destinations(ca.depart, ca.relais, victimes_retenues(ca.choisies))
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #dests do
      local d = dests[_index_0]
      if not (d.x == ca.depart[1] and d.y == ca.depart[2]) then
        _accum_0[_len_0] = d
        _len_0 = _len_0 + 1
      end
    end
    S.dests = _accum_0
  end
  S.message = "Relais en " .. tostring(x) .. "," .. tostring(y) .. " : mouvement régulier depuis le relais uniquement."
  rafraichir_plateau()
  return false
end
local valider_avant
valider_avant = function()
  local ca = S.capture_avant
  local cles
  do
    local _accum_0 = { }
    local _len_0 = 1
    for cle in pairs(ca.choisies) do
      _accum_0[_len_0] = cle
      _len_0 = _len_0 + 1
    end
    cles = _accum_0
  end
  if #cles == 0 then
    return abandonner_avant()
  end
  if #cles == 1 then
    local rx, ry = cles[1]:match("^(%d+),(%d+)$")
    choisir_relais(ca, tonumber(rx), tonumber(ry))
  else
    ca.attente_relais = true
    S.dests = nil
    S.message = "Touchez la case de relais parmi vos victimes retenues."
    rafraichir_plateau()
  end
  return false
end
local tenter_destination_avant
tenter_destination_avant = function(depart, arrivee)
  local ca = S.capture_avant
  local va = victimes_retenues(ca.choisies)
  local relais = ca.relais
  local options = S.jeu:captures_apres(depart, arrivee, va, relais)
  if #options == 0 then
    return valider_et_jouer({
      type = "mouvement",
      depart = depart,
      arrivee = arrivee,
      victimes = { },
      victimes_avant = va,
      relais = relais,
      choix = { }
    })
  end
  entrer_capture_apres(depart, arrivee, options, va, relais)
  return false
end
local tap_capture_avant
tap_capture_avant = function(x, y)
  local ca = S.capture_avant
  local cle = tostring(x) .. "," .. tostring(y)
  if ca.relais then
    if trouver_destination(S.dests, x, y) then
      return tenter_destination_avant(ca.depart, {
        x,
        y
      })
    end
    if ca.choisies[cle] then
      return choisir_relais(ca, x, y)
    end
    return abandonner_avant()
  end
  if ca.attente_relais then
    if ca.choisies[cle] then
      return choisir_relais(ca, x, y)
    end
    return abandonner_avant()
  end
  if S.selection and S.selection[1] == x and S.selection[2] == y then
    if next(ca.choisies) == nil then
      return abandonner_avant()
    end
    return valider_avant()
  end
  local opts = (options_par_case(ca.options))[cle]
  if opts then
    return cocher_victime_avant(cle, opts)
  end
  if V.piece_du_trait(S.jeu, x, y) then
    selectionner(x, y)
    return false
  end
  if trouver_destination(S.dests, x, y) then
    if next(ca.choisies) == nil then
      return tenter_destination(ca.depart, {
        x,
        y
      })
    end
    S.message = "Touchez votre pièce pour valider vos captures avant."
    rafraichir_plateau()
    return false
  end
  return abandonner_avant()
end
local tenter_retour
tenter_retour = function(x, y)
  local map = V.retours_par_piece(S.jeu)
  local _list_0 = (map[S.reserve_selection] or { })
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    if d.x == x and d.y == y then
      return jouer_coup(d.coup)
    end
  end
  S.message = "Réintroduction impossible : case occupée ou hors de votre moitié."
  return false
end
local decrire_coup
decrire_coup = function(c)
  if c.type == "retour" then
    return "Réintroduire " .. tostring(V.etiquette_piece(c.choix.entry)) .. " en " .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2])
  else
    local base = "Déplacer en " .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2])
    if #c.victimes > 0 then
      local vs = { }
      local _list_0 = c.victimes
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        local pos = "en " .. tostring(v.pos[1]) .. "," .. tostring(v.pos[2])
        if v.etage then
          pos = pos .. " (étage)"
        end
        insert(vs, pos)
      end
      return base .. " — capture " .. table.concat(vs, ", ")
    else
      return base
    end
  end
end
local ouvrir_choix
ouvrir_choix = function(coups)
  if S.dialogue_choix then
    UIManager:close(S.dialogue_choix)
  end
  local lignes = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    insert(lignes, {
      {
        text = decrire_coup(c),
        callback = function()
          UIManager:close(S.dialogue_choix)
          S.dialogue_choix = nil
          local base = def._base
          return base:jouer_humain(function()
            return jouer_coup(c)
          end)
        end
      }
    })
  end
  insert(lignes, {
    {
      text = "Annuler",
      callback = function()
        return UIManager:close(S.dialogue_choix)
      end
    }
  })
  S.dialogue_choix = ButtonDialog:new({
    title = "Plusieurs coups possibles ici",
    modal = true,
    buttons = lignes
  })
  UIManager:show(S.dialogue_choix)
  return true
end
local mode_reintroduction
mode_reintroduction = function()
  if S.jeu:vainqueur() ~= nil then
    return false
  end
  if S.cfg_actuel and S.cfg_actuel.machine and S.jeu.trait ~= S.cfg_actuel.joueur then
    S.message = "C'est à la machine de jouer."
    return false
  end
  S.selection, S.dests, S.reserve_selection = nil, nil, nil
  local reserve = V.reserve_du_trait(S.jeu)
  if #reserve == 0 then
    S.message = "Votre réserve est vide."
    return false
  end
  if S.dialogue_reserve then
    UIManager:close(S.dialogue_reserve)
  end
  local lignes = { }
  for _index_0 = 1, #reserve do
    local entry = reserve[_index_0]
    insert(lignes, {
      {
        text = "Réintroduire " .. tostring(V.etiquette_piece(entry)),
        callback = function()
          UIManager:close(S.dialogue_reserve)
          S.dialogue_reserve = nil
          S.reserve_selection = entry
          S.selection, S.dests = nil, nil
          S.message = "Placez " .. tostring(V.etiquette_piece(entry)) .. " sur une case libre de votre moitié."
          local b = def._base
          if b and b.redessiner then
            return b:redessiner()
          end
        end
      }
    })
  end
  insert(lignes, {
    {
      text = "Annuler",
      callback = function()
        return UIManager:close(S.dialogue_reserve)
      end
    }
  })
  S.dialogue_reserve = ButtonDialog:new({
    title = "Réintroduire une pièce capturée",
    modal = true,
    buttons = lignes
  })
  UIManager:show(S.dialogue_reserve)
  return true
end
local valider_victoires = nil
local regler_param = nil
local afficher_victoires
afficher_victoires = function(ouvrir)
  if ouvrir then
    S.suite_ouverture = ouvrir
  end
  if S.dialogue_victoires then
    UIManager:close(S.dialogue_victoires)
  end
  local lignes = { }
  local _list_0 = V.ORDRE
  for _index_0 = 1, #_list_0 do
    local cle = _list_0[_index_0]
    local coche = S.vsel[cle] ~= nil
    insert(lignes, {
      {
        text = (coche and "☑ " or "☐ ") .. V.LIBELLES[cle],
        callback = function()
          if coche then
            S.vsel[cle] = nil
          else
            S.vsel[cle] = V.fusion(cle)
          end
          return afficher_victoires()
        end
      }
    })
    if coche then
      local conf = S.vsel[cle]
      local _list_1 = {
        "seuil",
        "chiffres",
        "pieces"
      }
      for _index_1 = 1, #_list_1 do
        local p = _list_1[_index_1]
        if V.DEFAUTS[cle][p] ~= nil then
          local meta = V.PARAMS[p]
          insert(lignes, {
            {
              text = "    " .. tostring(meta.libelle) .. " : " .. tostring(conf[p]) .. "  (régler)",
              callback = function()
                return regler_param(cle, p)
              end
            }
          })
        end
      end
    end
  end
  insert(lignes, {
    {
      text = "✔ Valider",
      callback = function()
        return valider_victoires()
      end
    }
  })
  insert(lignes, {
    {
      text = "Annuler / défaut (bonis 100)",
      callback = function()
        S.vsel = V.selection_depuis_config(V.defaut())
        return afficher_victoires()
      end
    }
  })
  S.dialogue_victoires = ButtonDialog:new({
    title = "Conditions de victoire",
    modal = true,
    buttons = lignes
  })
  UIManager:show(S.dialogue_victoires)
  return true
end
regler_param = function(cle, p)
  local meta = V.PARAMS[p]
  local InputDialog = require("ui/widget/inputdialog")
  local dlg = nil
  dlg = InputDialog:new({
    title = tostring(V.LIBELLES[cle]) .. " — " .. tostring(meta.libelle),
    input = tostring(S.vsel[cle][p]),
    input_type = "number",
    description = "Entier ≥ " .. tostring(meta.min),
    modal = true,
    buttons = {
      {
        {
          text = "Annuler",
          callback = function()
            return UIManager:close(dlg)
          end
        },
        {
          text = "OK",
          callback = function()
            local txt = dlg.getInputText and dlg:getInputText() or dlg.input
            local n = tonumber(txt)
            if n and n == floor(n) and n >= meta.min then
              S.vsel[cle][p] = n
            end
            UIManager:close(dlg)
            return afficher_victoires()
          end
        }
      }
    }
  })
  UIManager:show(dlg)
  return true
end
valider_victoires = function()
  local ok, res = V.valider(S.vsel)
  if not (ok) then
    S.message = res
    local b = def._base
    if b and b.redessiner then
      b:redessiner()
    end
    return false
  end
  UIManager:close(S.dialogue_victoires)
  S.dialogue_victoires = nil
  S.victoires_attente = res
  if S.suite_ouverture then
    S.suite_ouverture()
  else
    local b = def._base
    if b and b.redessiner then
      b:redessiner()
    end
  end
  return true
end
local afficher_conditions
afficher_conditions = function()
  local texte = "Conditions de victoire actives :\n" .. table.concat(V.decrire(S.victoires), "\n")
  UIManager:show(InfoMessage:new({
    text = texte,
    modal = true,
    timeout = 5
  }))
  return true
end
local show_rules
show_rules = function()
  local info = debug.getinfo(1, "S")
  local plugin_dir = info.source:match("@(.*/)")
  local rules_path = (plugin_dir or "") .. "Rithmomachia.md"
  local ReaderUI = require("apps/reader/readerui")
  ReaderUI:showReader(rules_path)
  return true
end
local dessiner_victimes
dessiner_victimes = function(bb, u, vers_ecran, options, choisies, rayon)
  local vus = { }
  local _list_0 = (options or { })
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local v = _list_0[_index_0]
      local cle = cle_victime(v)
      if vus[cle] then
        _continue_0 = true
        break
      end
      vus[cle] = true
      local vx, vy = vers_ecran(v.pos[1], v.pos[2])
      local bx = (vx - 1) * u
      local by = (vy - 1) * u
      if (choisies or { })[cle] then
        bb:paintRect(bx, by, u, 3, Blitbuffer.COLOR_GRAY_A)
        bb:paintRect(bx, by, 3, u, Blitbuffer.COLOR_GRAY_A)
        bb:paintRect(bx + u - 3, by, 3, u, Blitbuffer.COLOR_GRAY_A)
        bb:paintRect(bx, by + u - 3, u, 3, Blitbuffer.COLOR_GRAY_A)
      else
        bb:paintCircle(floor(bx + u / 2), floor(by + u / 2), rayon or floor(u / 4), Blitbuffer.COLOR_BLACK, 2)
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return true
end
local exporter
exporter = function()
  local o = pyramides_origine()
  return S.jeu:exporter() .. ("\norigine1=" .. tostring(encoder_etages(o[BLANC]))) .. ("\norigine2=" .. tostring(encoder_etages(o[NOIR]))) .. ("\ncoups=" .. tostring(S.coups_joues or 0)) .. "\njournal=" .. tostring(Notation.joindre(S.journal or { }))
end
local lire_journal
lire_journal = function(txt)
  local ligne = nil
  for l in (txt or ""):gmatch("[^\n]+") do
    ligne = (l:match("^journal=(.*)$")) or ligne
  end
  return Notation.separer(ligne)
end
local cfg_ecriture
cfg_ecriture = function()
  local c = S.cfg_actuel or S.cfg_partie or { }
  return tostring(c.machine and 1 or 0) .. "," .. tostring(c.joueur or BLANC) .. "," .. tostring(c.niveau or 5) .. "," .. tostring(S.nul_apres or 100)
end
def = {
  nom = "rithmomachia",
  titre = "Rithmomachie",
  colonnes = COLS,
  lignes = ROWS,
  fichier_partie = FICHIER_PARTIE,
  fichier_config = FICHIER_CONFIG,
  texte_lignes = 8,
  texte_min_car = 40,
  machine_possible = true,
  apercu = {
    hauteur = function(largeur)
      return geometrie_apercu(largeur).hauteur
    end,
    dessiner = function(bb, rect)
      return dessiner_apercu(bb, rect)
    end
  },
  joueur_haut = BLANC,
  orientation = function(cfg)
    S.cfg_actuel = cfg
    return cfg.machine and cfg.joueur == BLANC or false
  end,
  nouvelle_partie_humaine = function()
    local v = S.victoires_attente or S.victoires or V.defaut()
    S.victoires_attente = nil
    S.victoires = v
    S.vsel = V.selection_depuis_config(v)
    S.jeu = Moteur.nouveau({
      victoires = v,
      nul_apres = S.nul_apres or 100
    })
    S.coups_joues = 0
    S.journal = { }
    S.origine_pyramides = copier_origine()
    S.sauvegarde_finie = false
    regler_sans_verification(false)
    S.cfg_partie = nil
    vider_selection()
    BG.Reglages.sauver("rithmomachia", {
      victoires = v
    })
    trace("nouvelle partie")
    return true
  end,
  charger_sauvegarde = function()
    sans_verification = lire_reglage_sans_verification()
    if S.jeu then
      S.jeu.sans_verification = sans_verification
    end
    S.victoires = victoires_memorisees()
    S.vsel = V.selection_depuis_config(S.victoires)
    if not (CHEMIN_PARTIE) then
      return true
    end
    local f = open(CHEMIN_PARTIE, "r")
    if not (f) then
      return true
    end
    local txt = f:read("*a")
    f:close()
    local ok, j = pcall(Moteur.importer, txt)
    if ok and j then
      S.jeu = j
      S.jeu.sans_verification = sans_verification
      S.victoires = j.victoires or S.victoires
      S.vsel = V.selection_depuis_config(S.victoires)
      S.nul_apres = j.nul_apres or 100
      S.journal = lire_journal(txt)
      S.coups_joues = #S.journal > 0 and #S.journal or (tonumber(txt:match("coups=(%d+)")) or 0)
      S.origine_pyramides = connaitre_origine(txt, j)
      S.sauvegarde_finie = (txt:match("finie=(%d)")) == "1"
      vider_selection()
      local ligne = txt:match("cfg=([^\n]+)")
      if ligne then
        local vals
        do
          local _accum_0 = { }
          local _len_0 = 1
          for m in ligne:gmatch("[^,]+") do
            _accum_0[_len_0] = tonumber(m)
            _len_0 = _len_0 + 1
          end
          vals = _accum_0
        end
        S.cfg_partie = {
          machine = vals[1] == 1,
          joueur = vals[2] or BLANC,
          niveau = vals[3] or 5
        }
      end
      trace("sauvegarde chargée")
    end
    return true
  end,
  config_partie = function()
    return S.cfg_partie
  end,
  config_archive = function()
    local o = pyramides_origine()
    return {
      origine1 = encoder_etages(o[BLANC]),
      origine2 = encoder_etages(o[NOIR])
    }
  end,
  sauver_sauvegarde = function()
    if not (CHEMIN_PARTIE) then
      return false
    end
    local f = open(CHEMIN_PARTIE, "w")
    if not (f) then
      return false
    end
    f:write(exporter())
    f:write("\ncfg=" .. tostring(cfg_ecriture()))
    f:write("\nfinie=" .. tostring(S.jeu:vainqueur() ~= nil and 1 or 0))
    f:close()
    return true
  end,
  exporter = exporter,
  importer = function(s)
    if not (s) then
      return false
    end
    local ok, j = pcall(Moteur.importer, s)
    if ok and j then
      S.jeu = j
      S.jeu.sans_verification = sans_verification
      S.victoires = j.victoires or S.victoires
      S.nul_apres = j.nul_apres or S.nul_apres
      S.journal = lire_journal(s)
      S.coups_joues = #S.journal > 0 and #S.journal or (tonumber(s:match("coups=(%d+)")) or 0)
      S.origine_pyramides = connaitre_origine(s, j)
      S.sauvegarde_finie = j:vainqueur() ~= nil
      vider_selection()
      return true
    else
      return false
    end
  end,
  est_finie = function()
    return S.jeu:vainqueur() ~= nil or S.sauvegarde_finie
  end,
  resultat_partie = function()
    local v = S.jeu:vainqueur()
    if not (v) then
      return nil
    end
    if v == "nul" then
      return "1/2-1/2"
    elseif v == 1 then
      return "1-0"
    else
      return "0-1"
    end
  end,
  coups_joues = function()
    return S.coups_joues or 0
  end,
  coups = function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = (S.journal or { })
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end,
  rejouer = function(liste, config)
    local v = S.victoires or V.defaut()
    S.jeu = Moteur.nouveau({
      victoires = v,
      nul_apres = S.nul_apres or 100
    })
    S.victoires = v
    S.journal = { }
    S.coups_joues = 0
    S.sauvegarde_finie = false
    local o = lire_origine_config(config)
    if o then
      S.origine_pyramides = o
    end
    S.jeu.sans_verification = sans_verification
    vider_selection()
    local _list_0 = (liste or { })
    for _index_0 = 1, #_list_0 do
      local codage = _list_0[_index_0]
      local decode = Moteur.decodage_coup(codage)
      local trouve
      if decode and S.jeu:coup_legal(decode) then
        trouve = decode
      end
      if not (trouve) then
        local _list_1 = S.jeu:coups_complets()
        for _index_1 = 1, #_list_1 do
          local cand = _list_1[_index_1]
          if (codage_coup(cand)) == codage then
            trouve = cand
            break
          end
        end
      end
      if not (trouve) then
        return false
      end
      S.jeu:jouer(trouve)
      S.journal[#S.journal + 1] = codage
      S.coups_joues = S.coups_joues + 1
      vider_selection()
    end
    return true
  end,
  noter_dernier = function()
    local n = #(S.journal or { })
    if n == 0 then
      return nil
    end
    local camp = n % 2 == 1 and "noirs" or "blancs"
    return Notation.ligne_dernier_coup(tostring(camp) .. " " .. tostring(S.journal[n]))
  end,
  dessiner = function(bb, u, ctx)
    S.font = S.font or Font:getFace("scfont", ui_common.taille_px_vers_police(max(8, floor(u * 0.28))))
    if S.sprite_u ~= u then
      S.sprites = { }
      S.sprites_tournes = { }
      S.sprite_u = u
    end
    local tourne = ctx and ctx.pieces_tournees and true or false
    bb:fill(Blitbuffer.COLOR_WHITE)
    local black = Blitbuffer.COLOR_BLACK
    local pivot = ctx.orientation and true or false
    local vers_ecran
    vers_ecran = function(x, y)
      if pivot then
        return Notation.pivoter(x, y, COLS, ROWS)
      else
        return x, y
      end
    end
    for x = 1, COLS do
      bb:paintRect(x * u, 0, 1, ROWS * u, black)
    end
    for y = 1, ROWS do
      bb:paintRect(0, y * u, COLS * u, 1, black)
      bb:paintRect(COLS * u, y * u, 1, u, black)
    end
    for x = 1, COLS do
      bb:paintRect(x * u, ROWS * u, 1, 1, black)
    end
    for y = 1, ROWS do
      for x = 1, COLS do
        if (x + y) % 2 == 0 then
          bb:paintRect((x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_E)
        end
      end
    end
    if S.selection then
      local sx, sy
      do
        local _obj_0 = S.selection
        sx, sy = _obj_0[1], _obj_0[2]
      end
      sx, sy = vers_ecran(sx, sy)
      bb:paintRect((sx - 1) * u, (sy - 1) * u, u, 3, Blitbuffer.COLOR_GRAY_A)
      bb:paintRect((sx - 1) * u, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A)
      bb:paintRect((sx - 1) * u + u - 3, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A)
      bb:paintRect((sx - 1) * u, (sy - 1) * u + u - 3, u, 3, Blitbuffer.COLOR_GRAY_A)
    end
    local _list_0 = (ctx.aide and S.dests or { })
    for _index_0 = 1, #_list_0 do
      local d = _list_0[_index_0]
      local dx, dy = vers_ecran(d.x, d.y)
      local cx = floor((dx - 1) * u + u / 2)
      local cy = floor((dy - 1) * u + u / 2)
      if d.capture then
        bb:paintRect(floor((dx - 1) * u + 1), floor((dy - 1) * u + 1), u - 2, u - 2, Blitbuffer.COLOR_GRAY_A)
        bb:paintCircle(cx, cy, floor(u / 4), Blitbuffer.COLOR_BLACK, 2)
      else
        bb:paintCircle(cx, cy, floor(u / 6), Blitbuffer.COLOR_GRAY_8)
      end
    end
    local ca = S.capture_apres
    local cv = S.capture_avant
    local montree = nil
    if ca then
      montree = {
        origine = ca.depart,
        vers = ca.arrivee
      }
    elseif cv and cv.relais then
      montree = {
        origine = cv.depart,
        vers = cv.relais
      }
    end
    local fantome = montree and S.jeu:piece(montree.origine[1], montree.origine[2] or nil)
    for y = 1, ROWS do
      for x = 1, COLS do
        local p = S.jeu:piece(x, y)
        if p and not (fantome and p == fantome) then
          local px, py = vers_ecran(x, y)
          dessiner_piece(bb, p, u, (x + y) % 2 == 0, floor((px - 1) * u + u / 2), floor((py - 1) * u + u / 2), tourne)
        end
      end
    end
    if fantome then
      local px, py = vers_ecran(montree.vers[1], montree.vers[2])
      dessiner_piece(bb, fantome, u, (montree.vers[1] + montree.vers[2]) % 2 == 0, floor((px - 1) * u + u / 2), floor((py - 1) * u + u / 2), tourne)
    end
    if cv then
      dessiner_victimes(bb, u, vers_ecran, cv.options, cv.choisies, floor(u / 3))
    end
    if ca then
      dessiner_victimes(bb, u, vers_ecran, ca.options, ca.choisies)
      local retenues = { }
      local _list_1 = (ca.victimes_avant or { })
      for _index_0 = 1, #_list_1 do
        local v = _list_1[_index_0]
        retenues[cle_victime(v)] = true
      end
      dessiner_victimes(bb, u, vers_ecran, ca.victimes_avant or { }, retenues)
    end
    return true
  end,
  texte_statut = function()
    local txt = V.texte_etat(S.jeu, {
      victoires = S.victoires,
      message = S.message
    })
    local lignes
    do
      local _accum_0 = { }
      local _len_0 = 1
      for l in txt:gmatch("[^\n]+") do
        _accum_0[_len_0] = l
        _len_0 = _len_0 + 1
      end
      lignes = _accum_0
    end
    if sans_verification then
      lignes[#lignes + 1] = "Vérifications désactivées"
    else
      lignes[#lignes + 1] = "Vérifications activées"
    end
    return lignes
  end,
  joueur_au_trait = function()
    return S.jeu.trait
  end,
  cote_humain = function(cfg)
    return S.jeu:vainqueur() == nil and S.jeu.trait == cfg.joueur
  end,
  a_la_machine = function(cfg)
    return cfg.machine and S.jeu:vainqueur() == nil and S.jeu.trait == (3 - cfg.joueur)
  end,
  position_ia = function()
    return S.jeu
  end,
  position_copie = function()
    return Moteur.importer(S.jeu:exporter())
  end,
  coup_vers_brut = function(coup)
    return codage_coup(coup)
  end,
  echelle_analyse = 267,
  profondeur_analyse = 2,
  appliquer_coup_machine = function(coup, position)
    if coup then
      S.journal = S.journal or { }
      S.jeu:jouer(coup)
      S.coups_joues = (S.coups_joues or 0) + 1
      S.journal[#(S.journal or { }) + 1] = codage_coup(coup)
      vider_selection()
      trace("coup machine joué")
      return true
    else
      S.message = _("La machine n'a pas trouvé de coup.")
      trace("machine sans coup")
      return true
    end
  end,
  tap = function(x, y)
    trace("tap", x, y)
    if S.jeu:vainqueur() ~= nil then
      return false
    end
    if S.reserve_selection then
      return tenter_retour(x, y)
    end
    if S.capture_apres then
      return tap_capture_apres(x, y)
    end
    if S.capture_avant then
      return tap_capture_avant(x, y)
    end
    if S.selection then
      if S.selection[1] == x and S.selection[2] == y then
        vider_selection()
        return false
      end
      if trouver_destination(S.dests, x, y) then
        return tenter_destination(S.selection, {
          x,
          y
        })
      end
      selectionner(x, y)
      return false
    end
    selectionner(x, y)
    return false
  end,
  boutons_extra = function(p)
    return {
      {
        icone = "plus",
        nom = "Réintroduire une pièce capturée",
        rappel = function()
          return mode_reintroduction()
        end
      },
      {
        icone = "info",
        nom = "Conditions de victoire",
        rappel = function()
          return afficher_conditions()
        end
      },
      {
        icone = sans_verification and "dogear.abandoned" or "check",
        nom = "Sans vérification",
        actif = true,
        rappel = function()
          return regler_sans_verification(not sans_verification, p)
        end
      }
    }
  end,
  extra_actif = function(nom)
    if nom == "Sans vérification" then
      return true
    end
    if nom ~= "Réintroduire une pièce capturée" then
      return false
    end
    return S.jeu:vainqueur() == nil and #(V.reserve_du_trait(S.jeu)) > 0
  end,
  avant_dialogue = function(ouvrir)
    S.vsel = V.selection_depuis_config((S.victoires or V.defaut()))
    afficher_victoires(ouvrir)
    return true
  end
}
local Plateau = BasePlateau.etendre(def)
local UI = {
  afficher_victoires = afficher_victoires,
  afficher_conditions = afficher_conditions,
  regler_param = regler_param,
  valider_victoires = valider_victoires,
  ouvrir_choix = ouvrir_choix,
  ouvrir_choix_pyramide = ouvrir_choix_pyramide,
  mode_reintroduction = mode_reintroduction,
  show_rules = show_rules,
  construire_sprite = construire_sprite,
  etages_pyramides = etages_pyramides,
  geometrie_apercu = geometrie_apercu,
  pyramides_origine = pyramides_origine,
  codage_coup = codage_coup,
  case_nom = case_nom,
  selectionner = selectionner,
  tenter_destination = tenter_destination,
  entrer_capture_apres = entrer_capture_apres,
  tap_capture_apres = tap_capture_apres,
  coup_capture_apres = coup_capture_apres,
  tap_capture_avant = tap_capture_avant,
  tenter_destination_avant = tenter_destination_avant,
  cocher_victime_avant = cocher_victime_avant,
  choisir_relais = choisir_relais,
  valider_avant = valider_avant,
  victimes_retenues = victimes_retenues,
  valider_et_jouer = valider_et_jouer,
  cle_victime = cle_victime,
  tenter_retour = tenter_retour,
  jouer_coup = jouer_coup
}
return {
  Plateau = Plateau,
  def = def,
  S = S,
  UI = UI
}

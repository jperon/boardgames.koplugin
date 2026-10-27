local Blitbuffer = require("ffi/blitbuffer")
local DataStorage = require("datastorage")
local Font = require("ui/font")
local RenderText = require("ui/rendertext")
local UIManager = require("ui/uimanager")
local dump = require("dump")
local time = require("ui/time")
local realpath
realpath = require("ffi/util").realpath
local open
open = io.open
local floor, max, min
do
  local _obj_0 = math
  floor, max, min = _obj_0.floor, _obj_0.max, _obj_0.min
end
local format
format = string.format
local concat, remove
do
  local _obj_0 = table
  concat, remove = _obj_0.concat, _obj_0.remove
end
local unicode
unicode = require("bg_utf8").unicode
local Notation = require("bg_notation")
local jeu = require("bg_echecs")
local AdversaireUci = require("adversaire_uci")
local CoupsUci = require("coups_uci")
local Uci = require("bg_uci")
local BasePlateau = require("bg_plateau").BasePlateau
local Pgn = require("bg_pgn")
local Fen = require("bg_fen")
local Rot = require("bg_rotation")
local Historique
Historique = require("bg_nulles_historique").Historique
local ui_common = require("ui_common")
local bg_ouverture = require("bg_ouverture")
local blancs, noirs = 1, 2
local gray = Blitbuffer.COLOR_GRAY_B
local lightgray = Blitbuffer.COLOR_GRAY_D
local white = Blitbuffer.COLOR_WHITE
local echelle = bg_ouverture.Ouverture.echelle_elo
local rect_case
rect_case = function(cx, cy, u, marge_x, marge_y, orientation)
  return {
    x = marge_x + (cx - 1) * u,
    y = marge_y + (cy - 1) * u,
    w = u,
    h = u
  }
end
local case_depuis_point
case_depuis_point = function(x, y, u, marge_x, marge_y, orientation)
  local cx = min(8, max(1, (floor((x - marge_x) / u) + 1)))
  local cy = min(8, max(1, (floor((y - marge_y) / u) + 1)))
  return cx, cy
end
local cote_etiquette
cote_etiquette = function(u)
  return max(4, floor(u * .18))
end
local rect_etiquette
rect_etiquette = function(cx, cy, u, marge_x, marge_y, orientation, coin)
  local r = rect_case(cx, cy, u, marge_x, marge_y, orientation)
  local c = cote_etiquette(u)
  if coin == "bas_droite" then
    return {
      x = r.x + r.w - c,
      y = r.y + r.h - c,
      w = c,
      h = c
    }
  else
    return {
      x = r.x,
      y = r.y,
      w = c,
      h = c
    }
  end
end
local piece_origine
piece_origine = function(rect, l, t, w, h)
  local x = rect.x + (rect.w - w) / 2 - l
  local baseline = rect.y + rect.h / 2 + t - h / 2
  return x, baseline
end
local trace = ui_common.traceur("chess")
local CHEMIN_CONFIG = tostring(DataStorage:getDataDir()) .. "/chess_machine.sav"
local NOM_PARTIE_960 = "chess960.sav"
local NOM_CONFIG_960 = "chess960_machine.sav"
local PREFIXE_CHRONO_960 = "960_"
local chess960_actif = false
local numero_960 = nil
local numero_impose = nil
local chemin_fichier
chemin_fichier = function(nom)
  return tostring(DataStorage:getDataDir()) .. "/" .. tostring(nom)
end
local chemin_config
chemin_config = function(mode_960)
  if mode_960 == nil then
    mode_960 = chess960_actif
  end
  if mode_960 then
    return chemin_fichier(NOM_CONFIG_960)
  else
    return CHEMIN_CONFIG
  end
end
local numeros_960 = nil
local numero_de_chaine
numero_de_chaine = function(chaine)
  if not (chaine) then
    return nil
  end
  if not (numeros_960) then
    numeros_960 = { }
    for n = 0, 959 do
      numeros_960[jeu:generer_position_960(n)] = n
    end
  end
  return numeros_960[chaine]
end
local tirer_960
tirer_960 = function()
  local chaine = jeu:tirer_position_960()
  numero_960 = numero_de_chaine(chaine)
  jeu:commencer(chaine)
  return numero_960, chaine
end
local sum
sum = function(self)
  local res = self[1]
  for _index_0 = 2, #self do
    local v = self[_index_0]
    res = res + v
  end
  return res
end
local Chrono
do
  local _with_0 = { }
  _with_0.init = function(self, en_pause)
    self.en_pause = en_pause
    if not self[0] then
      self:reset()
    end
    return self
  end
  _with_0.reset = function(self, en_pause)
    self.en_pause = en_pause
    while remove(self) do
      local _scrap_0
      _scrap_0 = function() end
    end
    self[0] = time.now()
    self.t = self[0]
    self._pauses = self.en_pause and {
      {
        self[0]
      }
    } or { }
    return self:save()
  end
  _with_0.pause = function(self)
    self.en_pause = not self.en_pause
    local pause = self._pauses[#self._pauses]
    self.t = time.now()
    if not pause or #pause == 2 then
      self._pauses[#self._pauses + 1] = {
        self.t
      }
    else
      pause[2] = self.t
    end
    return self:save()
  end
  _with_0.pauses = function(self, t)
    return sum((function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self._pauses
      for _index_0 = 1, #_list_0 do
        local p = _list_0[_index_0]
        if p[2] and p[1] < t then
          _accum_0[_len_0] = p[2] - p[1]
          _len_0 = _len_0 + 1
        end
      end
      return _accum_0
    end)()) or 0
  end
  _with_0.delta = function(self, t)
    if t == nil then
      t = self.t
    end
    local delta, pauses = t - self[0], self:pauses(t)
    return delta - pauses or 0
  end
  _with_0.temps = function(self)
    if not self.en_pause then
      self.t = time.now()
    end
    local sec = time.split_s_us(self:delta())
    self:save()
    return format("%.2d:%.2d", sec / 60, sec % 60)
  end
  _with_0.save = function(self)
    do
      local _with_1 = open(tostring(realpath(DataStorage:getDataDir())) .. "/chess_chrono" .. tostring(self.name) .. ".sav", "w")
      _with_1:write(dump((function()
        local _tbl_0 = { }
        for k, v in pairs(self) do
          if type(v) ~= "function" then
            _tbl_0[k] = v
          end
        end
        return _tbl_0
      end)()))
      _with_1:close()
      return _with_1
    end
  end
  _with_0.etat = function(self)
    local pauses
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self._pauses
      for _index_0 = 1, #_list_0 do
        local p = _list_0[_index_0]
        _accum_0[_len_0] = (p[2] and tostring(p[1]) .. "-" .. tostring(p[2]) or tostring(p[1]) .. "-")
        _len_0 = _len_0 + 1
      end
      pauses = _accum_0
    end
    return concat({
      tostring(self[0] or 0),
      tostring(self.t or 0),
      self.en_pause and "1" or "0",
      concat(pauses, ",")
    }, "|")
  end
  _with_0.restaurer = function(self, s)
    local base, t, pause, pauses = s:match("([^|]*)|([^|]*)|([^|]*)|(.*)")
    self[0] = tonumber(base)
    self.t = tonumber(t)
    self.en_pause = pause == "1"
    self._pauses = { }
    if pauses and pauses ~= "" then
      for p in pauses:gmatch("([^,]+)") do
        local a, b = p:match("([^-]*)-(.*)")
        self._pauses[#self._pauses + 1] = {
          tonumber(a),
          (b ~= "" and tonumber(b)) or nil
        }
      end
    end
    return true
  end
  Chrono = _with_0
end
Chrono.__index = Chrono
setmetatable(Chrono, {
  __call = function(self, name, o)
    if not o then
      do
        local f = open(tostring(realpath(DataStorage:getDataDir())) .. "/chess_chrono" .. tostring(name) .. ".sav")
        if f then
          local ctn = "return " .. tostring(f:read('*a'))
          f:close()
          local chargeur = load(ctn)
          o = chargeur and chargeur()
        end
      end
    end
    o = o or { }
    o.name = name
    setmetatable(o, self)
    o:init()
    return o
  end
})
local plateau_ref = nil
local coups_uci = { }
local promotion_en_attente = nil
local retourne = false
local sans_verification = false
local binaire_absent = false
local machine_bloquee = false
local chrono = nil
local chrono_texte = {
  "--:--",
  "--:--"
}
local tick = nil
local dialogue_promotion = nil
local maj_chrono_texte
maj_chrono_texte = function()
  if chrono then
    chrono_texte[1] = chrono[1]:temps()
    chrono_texte[2] = chrono[2]:temps()
  end
end
local init_chrono
init_chrono = function(reset, joueur)
  local prefixe = chess960_actif and PREFIXE_CHRONO_960 or ""
  chrono = {
    Chrono(tostring(prefixe) .. "1"),
    Chrono(tostring(prefixe) .. "2")
  }
  for i, c in ipairs(chrono) do
    c:init(i == joueur)
  end
  if reset then
    for i, c in ipairs(chrono) do
      c:reset(i == joueur)
    end
  end
  maj_chrono_texte()
  return true
end
local basculer_chronos
basculer_chronos = function()
  if chrono then
    for _index_0 = 1, #chrono do
      local c = chrono[_index_0]
      c:pause()
    end
  end
end
local empreinte
empreinte = function()
  if not (jeu.plateau) then
    return ""
  end
  local cellules = { }
  local _list_0 = jeu.plateau
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local c = ligne[_index_1]
      cellules[#cellules + 1] = c and tostring(c._let) .. tostring(c.couleur) or "."
    end
  end
  return tostring(concat(cellules, '')) .. "|" .. tostring(jeu.joueur) .. "|" .. tostring(#coups_uci) .. "|" .. tostring(#(jeu.historique or { }))
end
local analyse_memo = {
  cle = nil,
  coups = nil,
  echec = nil
}
local coup_legal
coup_legal = function(piece, arrivee)
  local depart = piece.position
  local px, py = nil, nil
  if not (depart and depart[1] and depart[2]) then
    return (jeu:verifier_coup(arrivee, piece, true, false, jeu.sans_verification)) and true or false
  end
  if not (jeu.plateau and jeu.roi) then
    return false
  end
  local roi = jeu.roi[jeu.joueur]
  if not (roi) then
    return false
  end
  local ax, ay
  ax, ay = arrivee[1], arrivee[2]
  local dx, dy
  dx, dy = depart[1], depart[2]
  if ax == dx and ay == dy then
    return false
  end
  local valide, prise, roque = jeu:verifier_coup(arrivee, piece, true, false, jeu.sans_verification)
  if not (valide) then
    return false
  end
  if not (jeu.plateau[dy] and jeu.plateau[dy][dx] == piece) then
    return false
  end
  if not (jeu.plateau[ay] and jeu.plateau[ay][ax] ~= nil) then
    return false
  end
  local capturee = jeu.plateau[ay][ax]
  local pep = nil
  local cible = jeu.prise_en_passant
  if (prise and prise ~= capturee and cible and cible == prise and cible ~= piece and cible.position and cible.position[1] == ax and cible.position[2] == dy) then
    pep = cible
    do
      local _obj_0 = pep.position
      px, py = _obj_0[1], _obj_0[2]
    end
  end
  local vulnerable = piece.vulnerable_en_passant
  local tour_depart = roque and roque.position
  piece:deplacer(arrivee)
  if tour_depart then
    roque:deplacer({
      (ax + dx) / 2,
      ay
    })
  end
  if pep then
    jeu.plateau[py][px] = false
  end
  local menace = jeu:case_menacee(roi.position)
  if pep then
    jeu.plateau[py][px] = pep
  end
  if tour_depart then
    jeu.plateau[ay][(ax + dx) / 2] = false
    jeu.plateau[tour_depart[2]][tour_depart[1]] = roque
    roque.position = tour_depart
  end
  jeu.plateau[ay][ax] = capturee or false
  jeu.plateau[dy][dx] = piece
  piece.position = depart
  piece.vulnerable_en_passant = vulnerable
  return not menace
end
local a_un_coup_legal
a_un_coup_legal = function(joueur)
  if not (jeu.plateau) then
    return false
  end
  local _list_0 = jeu.plateau
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local p = ligne[_index_1]
      if p and p.couleur == joueur then
        for x = 1, #jeu.plateau[1] do
          for y = 1, #jeu.plateau do
            if coup_legal(p, {
              x,
              y
            }) then
              return true
            end
          end
        end
      end
    end
  end
  return false
end
local analyser
analyser = function()
  if not (jeu.plateau and jeu.roi and jeu.roi[jeu.joueur]) then
    return false, false
  end
  local cle = empreinte()
  if analyse_memo.cle == cle then
    return analyse_memo.coups, analyse_memo.echec
  end
  local joueur = jeu.joueur
  local coups = a_un_coup_legal(joueur)
  local echec = jeu:case_menacee(jeu.roi[joueur].position) and true or false
  analyse_memo.cle = cle
  analyse_memo.coups = coups
  analyse_memo.echec = echec
  return coups, echec
end
local nulles_historique = nil
local verdict_nulle
verdict_nulle = function()
  nulles_historique = nulles_historique or Historique.nouveau()
  return Historique.verdict(nulles_historique, coups_uci)
end
local fin_de_partie
fin_de_partie = function()
  if not (jeu.plateau and jeu.roi and jeu.roi[jeu.joueur]) then
    return nil
  end
  if jeu.sans_verification then
    return nil
  end
  local coups, echec = analyser()
  if coups then
    local nulle = verdict_nulle()
    if nulle then
      return "nulle_" .. tostring(nulle)
    else
      return echec and "echec" or nil
    end
  else
    return echec and "mat" or "pat"
  end
end
local fin_de_partie_protegee
fin_de_partie_protegee = function()
  local ok, etat = pcall(fin_de_partie)
  if ok then
    return etat
  end
  trace("détection de fin de partie en erreur", etat)
  return nil
end
local nulle_automatique
nulle_automatique = function()
  return (fin_de_partie_protegee() or ""):sub(1, 6) == "nulle_"
end
local a_un_coup_legal_protege
a_un_coup_legal_protege = function(joueur)
  local ok, res = pcall(a_un_coup_legal, joueur)
  if ok then
    return res
  end
  trace("calcul des coups légaux en erreur", res)
  return true
end
local partie_terminee
partie_terminee = function()
  if not (jeu.plateau and jeu.roi and jeu.roi[jeu.joueur]) then
    return false
  end
  local ok, coups = pcall(analyser)
  if not (ok) then
    trace("analyse de fin de partie en erreur", coups)
    return false
  end
  if not (coups) then
    return true
  end
  return not jeu.sans_verification and verdict_nulle() ~= nil
end
local figer_chronos
figer_chronos = function()
  if chrono and partie_terminee() then
    for _index_0 = 1, #chrono do
      local c = chrono[_index_0]
      if not (c.en_pause) then
        c:pause()
      end
    end
    maj_chrono_texte()
  end
  return true
end
local sauver_960
sauver_960 = function()
  if not (jeu.chess960 and jeu.chaine_960) then
    return false
  end
  local f = open(chemin_fichier(NOM_PARTIE_960), "w")
  if not (f) then
    return false
  end
  f:write("v960 " .. tostring(numero_960 or -1) .. " " .. tostring(jeu.chaine_960) .. "\n")
  f:write(tostring(jeu.joueur or blancs) .. "\n")
  f:write("coups=" .. tostring(concat(coups_uci, ' ')) .. "\n")
  f:write(jeu:afficher())
  f:close()
  return true
end
local charger_960
charger_960 = function()
  local f = open(chemin_fichier(NOM_PARTIE_960))
  if not (f) then
    return false
  end
  local entete = f:read()
  f:read()
  local coups_ligne = f:read()
  f:close()
  local numero, chaine = (entete or ""):match("^v960%s+(%-?%d+)%s+(%S+)%s*$")
  if not (chaine) then
    return false
  end
  if not (jeu:commencer(chaine)) then
    return false
  end
  numero = tonumber(numero)
  numero_960 = (numero and numero >= 0) and numero or numero_de_chaine(jeu.chaine_960)
  local coups_texte = (coups_ligne or ""):match("^coups=(.*)$")
  if not (coups_texte) then
    return false
  end
  coups_uci = { }
  promotion_en_attente = nil
  for c in coups_texte:gmatch("%S+") do
    if not (CoupsUci.appliquer(jeu, c)) then
      trace("reprise 960 : coup refuse", c)
      coups_uci = { }
      return false
    end
    coups_uci[#coups_uci + 1] = c
  end
  return true
end
local nouvelle_960
nouvelle_960 = function()
  if numero_impose then
    local n = numero_impose
    numero_impose = nil
    numero_960 = n
    jeu:commencer(jeu:generer_position_960(n))
  else
    numero_960 = nil
    tirer_960()
  end
  return true
end
local decouper
decouper = function(s)
  local res = { }
  local i = 1
  while true do
    local j = s:find("|", i, true)
    if not (j) then
      res[#res + 1] = s:sub(i)
      break
    end
    res[#res + 1] = s:sub(i, j - 1)
    i = j + 1
  end
  return res
end
local droits_texte
droits_texte = function(couleur)
  local droits = jeu:droits_960(couleur)
  local cols
  do
    local _accum_0 = { }
    local _len_0 = 1
    for x = 1, 8 do
      if droits[x] then
        _accum_0[_len_0] = x
        _len_0 = _len_0 + 1
      end
    end
    cols = _accum_0
  end
  return concat(cols, ",")
end
local sauver_partie
sauver_partie = function()
  if jeu.chess960 then
    sauver_960()
  else
    jeu.coups_uci = coups_uci
    jeu:sauver()
  end
  return true
end
local promouvoir
promouvoir = function(classe)
  if dialogue_promotion then
    UIManager:close(dialogue_promotion)
    dialogue_promotion = nil
  end
  if jeu.a_promouvoir then
    jeu.a_promouvoir:promouvoir(classe)
    jeu.a_promouvoir = nil
    trace("promotion", classe._let)
  end
  if promotion_en_attente then
    local d, a = promotion_en_attente[1], promotion_en_attente[2]
    coups_uci[#coups_uci + 1] = CoupsUci.vers_uci(d, a, classe)
    promotion_en_attente = nil
  end
  sauver_partie()
  figer_chronos()
  if plateau_ref then
    if plateau_ref.redessiner then
      plateau_ref:redessiner()
    end
    if plateau_ref.tour then
      plateau_ref:tour()
    end
  end
  return true
end
local ouvrir_promotion
ouvrir_promotion = function()
  local ButtonDialog = require("ui/widget/buttondialog")
  dialogue_promotion = ButtonDialog:new({
    title = "Promotion",
    modal = true,
    buttons = {
      {
        {
          text = "♕ Dame",
          callback = function()
            return promouvoir(jeu.Dame)
          end
        }
      },
      {
        {
          text = "♖ Tour",
          callback = function()
            return promouvoir(jeu.Tour)
          end
        }
      },
      {
        {
          text = "♘ Cavalier",
          callback = function()
            return promouvoir(jeu.Cavalier)
          end
        }
      },
      {
        {
          text = "♗ Fou",
          callback = function()
            return promouvoir(jeu.Fou)
          end
        }
      }
    }
  })
  UIManager:show(dialogue_promotion)
  return true
end
local fen_depart_960
fen_depart_960 = function()
  if not (jeu.chess960 and jeu.chaine_960) then
    return nil
  end
  return Fen.exporter_depart_960(jeu.chaine_960)
end
local dessiner_coordonnees
dessiner_coordonnees = function(bb, u)
  local face = Font:getFace("scfont", ui_common.taille_px_vers_police(max(6, floor(u * .14))))
  for i = 1, 8 do
    local y = retourne and 9 - i or i
    local chiffre = tostring(9 - y)
    local r = rect_etiquette(1, i, u, 0, 0, retourne, "haut_gauche")
    RenderText:renderUtf8Text(bb, r.x + floor(u * .02), r.y + r.h - floor(u * .02), face, chiffre, true)
    local x = retourne and 9 - i or i
    local lettre = string.char(96 + x)
    r = rect_etiquette(i, 8, u, 0, 0, retourne, "bas_droite")
    RenderText:renderUtf8Text(bb, r.x + floor(u * .02), r.y + r.h - floor(u * .02), face, lettre, true)
  end
  return true
end
local VALEURS = {
  P = 1,
  C = 3,
  F = 3,
  T = 5,
  D = 9
}
local def = {
  nom = "chess",
  titre = "Échecs",
  colonnes = 8,
  lignes = 8,
  fichier_partie = "chess.sav",
  fichier_config = "chess_machine.sav",
  echelle_niveau = echelle,
  machine_possible = function()
    return Uci.localiser_binaire() ~= nil
  end,
  charger_sauvegarde = function()
    if chess960_actif then
      if not (charger_960()) then
        nouvelle_960()
        trace("reprise 960 : nouvelle position", numero_960)
      end
      promotion_en_attente = nil
      return true
    end
    jeu:charger()
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = jeu.coups_uci or { }
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      coups_uci = _accum_0
    end
    promotion_en_attente = nil
    return true
  end,
  avant_dialogue = function(ouvrir)
    if not (chess960_actif) then
      ouvrir()
      return true
    end
    local ButtonDialog = require("ui/widget/buttondialog")
    local dlg = nil
    local fermer
    fermer = function()
      if dlg then
        return UIManager:close(dlg)
      end
    end
    local choisir_numero
    choisir_numero = function()
      fermer()
      local SpinWidget = require("ui/widget/spinwidget")
      return UIManager:show(SpinWidget:new({
        title_text = "Position 960",
        info_text = "Numéro de la position (0 à 959)",
        value = numero_960 or 518,
        value_min = 0,
        value_max = 959,
        value_step = 1,
        value_hold_step = 50,
        default_value = 518,
        ok_text = "Jouer",
        callback = function(spin)
          numero_impose = spin.value
          return ouvrir()
        end
      }))
    end
    dlg = ButtonDialog:new({
      title = "Nouvelle partie 960",
      buttons = {
        {
          {
            text = "Position au hasard",
            callback = function()
              fermer()
              numero_impose = nil
              return ouvrir()
            end
          }
        },
        {
          {
            text = "Position n°…",
            callback = choisir_numero
          }
        },
        {
          {
            text = "Annuler",
            callback = fermer
          }
        }
      }
    })
    UIManager:show(dlg)
    return true
  end,
  sauver_sauvegarde = function()
    return sauver_partie()
  end,
  nouvelle_partie_humaine = function(cfg)
    if chess960_actif then
      nouvelle_960()
      trace("nouvelle partie 960", numero_960, jeu.chaine_960)
    else
      numero_960 = nil
      jeu:commencer()
    end
    coups_uci = { }
    promotion_en_attente = nil
    machine_bloquee = false
    sans_verification = false
    jeu.sans_verification = false
    retourne = cfg and cfg.machine and cfg.joueur == noirs or false
    init_chrono(true, (cfg and cfg.joueur or blancs))
    return trace("nouvelle partie", retourne and "noirs" or "blancs")
  end,
  config_lire = function(p)
    local cfg = {
      machine = false,
      joueur = blancs,
      niveau = echelle.defaut,
      delai = 0.3
    }
    local f = open(chemin_config())
    if f then
      local txt = f:read("*a")
      f:close()
      local chargeur = load("return " .. tostring(txt))
      local d = chargeur and chargeur()
      if type(d) == "table" then
        cfg.machine = d.machine and true or false
        cfg.joueur = d.joueur or blancs
        cfg.niveau = bg_ouverture.Ouverture.niveau_propre(echelle, d.niveau)
      end
    end
    if binaire_absent or Uci.localiser_binaire() == nil then
      cfg.machine = false
    end
    p.config = cfg
    return true
  end,
  config_ecrire = function(p)
    local f = open(chemin_config(), "w")
    if f then
      f:write(dump({
        machine = p.config.machine,
        joueur = p.config.joueur,
        niveau = p.config.niveau
      }))
      f:close()
    end
    return true
  end,
  exporter = function()
    local hist = jeu.historique or { }
    local pep = jeu.prise_en_passant and tostring(jeu.prise_en_passant.position[1]) .. "," .. tostring(jeu.prise_en_passant.position[2]) or "-"
    local entete = "v1"
    if jeu.chess960 and jeu.chaine_960 then
      entete = "v960|" .. tostring(jeu.chaine_960) .. "|" .. tostring(numero_960 or -1) .. "|" .. tostring(droits_texte(blancs)) .. "|" .. tostring(droits_texte(noirs))
    end
    local lignes = {
      entete,
      tostring(jeu.joueur or blancs),
      retourne and "1" or "0",
      concat(coups_uci, " "),
      pep
    }
    lignes[#lignes + 1] = chrono and chrono[1]:etat() or "|0||"
    lignes[#lignes + 1] = chrono and chrono[2]:etat() or "|0||"
    lignes[#lignes + 1] = tostring(#hist)
    for _index_0 = 1, #hist do
      local h = hist[_index_0]
      lignes[#lignes + 1] = concat(h, " ")
    end
    for l in jeu:afficher():gmatch("[^\n]+") do
      lignes[#lignes + 1] = l
    end
    return concat(lignes, "\n")
  end,
  importer = function(s)
    if not (s and s ~= "") then
      return false
    end
    local lignes = { }
    for l in (s .. "\n"):gmatch("([^\n]*)\n") do
      lignes[#lignes + 1] = l
    end
    if #lignes < 16 then
      return false
    end
    local entete = decouper(lignes[1])
    if entete[1] == "v960" then
      local chaine = entete[2] ~= "" and entete[2] or nil
      jeu.chess960 = chaine and true or false
      jeu.chaine_960 = chaine
      local n = tonumber(entete[3])
      numero_960 = (n and n >= 0) and n or nil
      jeu.droits_roque = {
        [blancs] = { },
        [noirs] = { }
      }
      for couleur, colonnes in pairs({
        [blancs] = entete[4],
        [noirs] = entete[5]
      }) do
        for c in (colonnes or ""):gmatch("%d+") do
          jeu.droits_roque[couleur][tonumber(c)] = true
        end
      end
    else
      jeu.chess960 = false
      jeu.chaine_960 = nil
      jeu.droits_roque = nil
      numero_960 = nil
    end
    local idx = 2
    local joueur = tonumber(lignes[idx] or blancs)
    retourne = lignes[idx + 1] == "1"
    do
      local _accum_0 = { }
      local _len_0 = 1
      for c in lignes[idx + 2]:gmatch("%S+") do
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      coups_uci = _accum_0
    end
    local pep = lignes[idx + 3]
    if chrono then
      chrono[1]:restaurer(lignes[idx + 4])
      chrono[2]:restaurer(lignes[idx + 5])
    end
    local nh = tonumber(lignes[idx + 6] or 0)
    idx = idx + 7
    local hist = { }
    for k = 1, nh do
      do
        local _accum_0 = { }
        local _len_0 = 1
        for c in lignes[idx]:gmatch("%S+") do
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
        hist[k] = _accum_0
      end
      idx = idx + 1
    end
    local plateau
    do
      local _accum_0 = { }
      local _len_0 = 1
      for k = idx, #lignes do
        _accum_0[_len_0] = lignes[k]
        _len_0 = _len_0 + 1
      end
      plateau = _accum_0
    end
    jeu.historique = hist
    jeu:creer_plateau(plateau)
    jeu.joueur = joueur
    jeu.piece = nil
    jeu.depart = nil
    jeu.a_promouvoir = nil
    jeu.clics_piece = 0
    jeu.prise_en_passant = nil
    if pep and pep ~= "-" then
      local px, py = pep:match("(%d+),(%d+)")
      if px then
        jeu.prise_en_passant = jeu.plateau[tonumber(py)] and jeu.plateau[tonumber(py)][tonumber(px)]
      end
    end
    maj_chrono_texte()
    return true
  end,
  est_finie = function()
    if not (jeu.plateau) then
      return false
    end
    if not (a_un_coup_legal_protege(jeu.joueur)) then
      return true
    end
    return nulle_automatique()
  end,
  resultat_partie = function()
    if not (jeu.plateau) then
      return nil
    end
    local etat = fin_de_partie_protegee()
    if etat == "mat" then
      if jeu.joueur == blancs then
        return "0-1"
      else
        return "1-0"
      end
    elseif etat == "pat" or (etat or ""):sub(1, 6) == "nulle_" then
      return "1/2-1/2"
    end
  end,
  coups_joues = function()
    return #(jeu.historique or { })
  end,
  coups = function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #coups_uci do
      local c = coups_uci[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end,
  noter_dernier = function()
    local n = #coups_uci
    if n == 0 then
      return nil
    end
    return Notation.ligne_dernier_coup(tostring(n % 2 == 1 and 'blancs' or 'noirs') .. " " .. tostring(coups_uci[n]))
  end,
  rejouer = function(liste, config)
    if not (type(liste) == "table") then
      return false
    end
    local cfg = type(config) == "table" and config or { }
    local chaine = cfg.chess960 and type(cfg.chaine) == "string" and cfg.chaine or nil
    if chaine then
      if not (jeu:commencer(chaine)) then
        trace("rejeu 960 refuse", chaine)
        return false
      end
      numero_960 = tonumber(cfg.numero) or numero_de_chaine(chaine)
    else
      jeu:commencer()
      numero_960 = nil
    end
    coups_uci = { }
    promotion_en_attente = nil
    machine_bloquee = false
    sans_verification = false
    jeu.sans_verification = false
    for _index_0 = 1, #liste do
      local c = liste[_index_0]
      if not (CoupsUci.appliquer(jeu, c)) then
        trace("rejeu refuse", c)
        return false
      end
      coups_uci[#coups_uci + 1] = c
    end
    init_chrono(true, jeu.joueur)
    maj_chrono_texte()
    return true
  end,
  dessiner = function(bb, u, ctx)
    bb:setRotation(0)
    local face = Font:getFace("scfont", ui_common.taille_px_vers_police(max(8, floor(u * .9))))
    for cy = 1, 8 do
      for cx = 1, 8 do
        local x, y
        do
          local _obj_0 = CoupsUci.ecran_vers_jeu(cx, cy, retourne)
          x, y = _obj_0[1], _obj_0[2]
        end
        local cellule = jeu.plateau and jeu.plateau[y] and jeu.plateau[y][x]
        local rect = rect_case(cx, cy, u, 0, 0, retourne)
        local en_surbrillance = cellule and jeu.piece and cellule == jeu.piece
        local couleur = en_surbrillance and lightgray or ((x + y) % 2 == 0 and white or gray)
        bb:paintRect(rect.x + 1, rect.y + 1, rect.w - 1, rect.h - 1, couleur)
        if cellule then
          local symbole = tostring(cellule)
          local code = unicode(symbole, 1, 1)
          local glyph = nil
          if code and RenderText.getGlyph then
            glyph = RenderText:getGlyph(face, code, false)
          end
          local ox, obase = nil, nil
          if glyph and glyph.l and glyph.t and glyph.bb then
            ox, obase = piece_origine(rect, glyph.l, glyph.t, glyph.bb:getWidth(), glyph.bb:getHeight())
          else
            ox = rect.x + floor(u * .07)
            obase = rect.y + u * .85
          end
          if ctx and ctx.pieces_tournees then
            Rot.dessiner_tourne(bb, rect.w, rect.h, rect.x + floor(rect.w / 2), rect.y + floor(rect.h / 2), couleur, function(tmp, _cx, _cy)
              return RenderText:renderUtf8Text(tmp, ox - rect.x, obase - rect.y, face, symbole, true)
            end)
          else
            RenderText:renderUtf8Text(bb, ox, obase, face, symbole, true)
          end
        end
      end
    end
    if ctx.aide and jeu.plateau and jeu.piece then
      for cy = 1, 8 do
        for cx = 1, 8 do
          local x, y
          do
            local _obj_0 = CoupsUci.ecran_vers_jeu(cx, cy, retourne)
            x, y = _obj_0[1], _obj_0[2]
          end
          if jeu:verifier_coup({
            x,
            y
          }, jeu.piece, false, false, jeu.sans_verification) then
            local rect = rect_case(cx, cy, u, 0, 0, retourne)
            local couleur = (x + y) % 2 == 0 and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
            bb:paintCircle(rect.x + floor(rect.w / 2), rect.y + floor(rect.h / 2), floor(u / 8), couleur, 1)
          end
        end
      end
    end
    dessiner_coordonnees(bb, u)
    return true
  end,
  joueur_au_trait = function()
    return jeu.joueur
  end,
  tap = function(x, y)
    local px, py
    do
      local _obj_0 = CoupsUci.ecran_vers_jeu(x, y, retourne)
      px, py = _obj_0[1], _obj_0[2]
    end
    local joueur_avant = jeu.joueur
    local piece_avant = jeu.piece
    local depart_avant = piece_avant and {
      piece_avant.position[1],
      piece_avant.position[2]
    }
    local uci_roque = piece_avant and CoupsUci.vers_uci_roque_960(jeu, piece_avant, {
      px,
      py
    })
    jeu:toucher({
      px,
      py
    })
    local change = jeu.joueur ~= joueur_avant
    if change then
      if jeu.a_promouvoir then
        promotion_en_attente = {
          depart_avant,
          {
            px,
            py
          }
        }
        ouvrir_promotion()
      else
        coups_uci[#coups_uci + 1] = uci_roque or CoupsUci.vers_uci(depart_avant, {
          px,
          py
        })
      end
      basculer_chronos()
      maj_chrono_texte()
      figer_chronos()
      trace("coup", px, py)
      return true
    else
      return false
    end
  end,
  texte_statut = function()
    local lignes = { }
    if jeu.chess960 then
      if numero_960 then
        lignes[#lignes + 1] = "Chess 960 — n° " .. tostring(numero_960) .. " (" .. tostring(jeu.chaine_960 or '?') .. ")"
      else
        lignes[#lignes + 1] = "Chess 960 (" .. tostring(jeu.chaine_960 or '?') .. ")"
      end
    end
    local etat = fin_de_partie_protegee()
    if etat == "mat" then
      local gagnant
      if jeu.joueur == blancs then
        gagnant = "noirs"
      else
        gagnant = "blancs"
      end
      lignes[#lignes + 1] = "Échec et mat : les " .. tostring(gagnant) .. " gagnent."
    elseif etat == "pat" then
      lignes[#lignes + 1] = "Pat : partie nulle."
    elseif etat == "nulle_materiel" then
      lignes[#lignes + 1] = "Nulle : matériel insuffisant."
    elseif etat == "nulle_triple" then
      lignes[#lignes + 1] = "Nulle : triple répétition de la position."
    elseif etat == "nulle_cinquante" then
      lignes[#lignes + 1] = "Nulle : règle des 50 coups."
    elseif etat == "echec" then
      lignes[#lignes + 1] = "Échec !"
    end
    if jeu.message and jeu.message ~= "" then
      lignes[#lignes + 1] = jeu.message
    end
    if sans_verification then
      lignes[#lignes + 1] = "Vérifications désactivées"
    else
      lignes[#lignes + 1] = "Vérifications activées"
    end
    if chrono then
      lignes[#lignes + 1] = chrono_texte[1]
      lignes[#lignes + 1] = chrono_texte[2]
    end
    if binaire_absent then
      lignes[#lignes + 1] = "Moteur Stockfish introuvable : partie à deux joueurs possible."
    end
    return lignes
  end,
  cote_humain = function(cfg)
    return jeu.joueur == (cfg and cfg.joueur or blancs)
  end,
  a_la_machine = function(cfg)
    return cfg and cfg.machine and jeu.joueur == (3 - (cfg.joueur or blancs)) and not promotion_en_attente and not machine_bloquee and a_un_coup_legal_protege(jeu.joueur) and not nulle_automatique()
  end,
  position_ia = function()
    return {
      coups_uci = coups_uci,
      fen = fen_depart_960(),
      chess960 = jeu.chess960 and true or false
    }
  end,
  materiel = function(k, joueur)
    joueur = joueur or jeu.joueur
    local total = 0
    local _list_0 = (jeu.plateau or { })
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      for _index_1 = 1, #ligne do
        local p = ligne[_index_1]
        if p and p.couleur == joueur then
          total = total + (VALEURS[p._let] or 0)
        end
      end
    end
    return total
  end,
  coup_vers_brut = function(coup)
    return coup
  end,
  appliquer_coup_machine = function(coup, position)
    if not (coup) then
      jeu.message = "Le moteur n'a pas répondu."
      machine_bloquee = true
      trace("machine muette")
      return false
    end
    local coup_journal = coup
    if jeu.chess960 and type(coup) == "string" then
      local depart = CoupsUci.case_depuis_uci(coup:sub(1, 2))
      local arrivee = CoupsUci.case_depuis_uci(coup:sub(3, 4))
      local piece = depart and jeu.plateau[depart[2]] and jeu.plateau[depart[2]][depart[1]]
      local canonique = piece and arrivee and CoupsUci.vers_uci_roque_960(jeu, piece, arrivee)
      if canonique then
        coup_journal = canonique
      end
    end
    local ok, err = CoupsUci.appliquer(jeu, coup)
    if not (ok) then
      jeu.message = "Coup machine refusé (" .. tostring(coup) .. ") : " .. tostring(err or '')
      machine_bloquee = true
      trace("coup machine refusé", coup, err)
      return false
    end
    coups_uci[#coups_uci + 1] = coup_journal
    basculer_chronos()
    maj_chrono_texte()
    figer_chronos()
    trace("coup machine", coup)
    return true
  end,
  controleur = function(niveau, delai_ms)
    local adv = AdversaireUci.nouveau({
      niveau = niveau,
      chemin = Uci.localiser_binaire(),
      uimanager = UIManager
    })
    if adv:demarrer() then
      return adv
    else
      local stub = { }
      stub.reflechir = function(self, position, rappel)
        return rappel(nil)
      end
      stub.annuler = function(self)
        return nil
      end
      stub.fermer = function(self)
        return nil
      end
      return stub
    end
  end,
  formats_echange = function()
    return {
      {
        id = "pgn",
        extension = "pgn",
        libelle = "PGN"
      }
    }
  end,
  convertir_export = function(format, p)
    if not (format == "pgn") then
      return nil, "format d'échange inconnu : " .. tostring(tostring(format))
    end
    if not (type(p) == "table") then
      return nil, "partie inexportable"
    end
    local cfg = type(p.config) == "table" and p.config or { }
    local chaine = (cfg.chess960 and type(cfg.chaine) == "string" and cfg.chaine) or (jeu.chess960 and jeu.chaine_960) or nil
    local opts = chaine and {
      chaine = chaine
    } or nil
    return Pgn.exporter(p.coups or { }, {
      Event = "Partie",
      Site = "KOReader",
      Date = ((function()
        if p.date and p.date:match("^%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d$") then
          return tostring(p.date:sub(1, 4)) .. "." .. tostring(p.date:sub(5, 6)) .. "." .. tostring(p.date:sub(7, 8))
        else
          return (p.date or "????.??.??")
        end
      end)()),
      White = p.blancs or "?",
      Black = p.noirs or "?",
      Result = p.resultat or "*"
    }, opts)
  end,
  convertir_import = function(format, texte)
    if not (format == "pgn") then
      return nil, "format d'échange inconnu : " .. tostring(tostring(format))
    end
    local r, err = Pgn.importer(texte)
    if not (r) then
      return nil, err
    end
    return {
      jeu = "chess",
      coups = r.coups,
      date = ((function()
        if r.entetes.Date and r.entetes.Date:match("^%d%d%d%d%.%d%d%.%d%d$") then
          return tostring(r.entetes.Date:sub(1, 4)) .. tostring(r.entetes.Date:sub(6, 7)) .. tostring(r.entetes.Date:sub(9, 10)) .. "-000000"
        else
          return nil
        end
      end)()),
      blancs = r.entetes.White or "",
      noirs = r.entetes.Black or "",
      resultat = r.entetes.Result or "*",
      config = ((function()
        if r.chess960 and r.chaine_960 then
          return {
            chess960 = true,
            chaine = r.chaine_960
          }
        else
          return { }
        end
      end)())
    }
  end,
  config_archive = function()
    if not (jeu.chess960 and jeu.chaine_960) then
      return { }
    end
    local cfg = {
      chess960 = true,
      chaine = jeu.chaine_960
    }
    if numero_960 then
      cfg.numero = numero_960
    end
    return cfg
  end,
  boutons_extra = function(p)
    return {
      {
        icone = sans_verification and "dogear.abandoned" or "check",
        nom = "Sans vérification",
        actif = true,
        rappel = function()
          sans_verification = not sans_verification
          jeu.sans_verification = sans_verification
          if G_reader_settings then
            G_reader_settings:saveSetting("chess_sans_verification", sans_verification)
            if G_reader_settings.close then
              G_reader_settings:close()
            end
          end
          trace("sans vérification", sans_verification)
          if p and p.rafraichir_barre then
            return p:rafraichir_barre()
          end
        end
      }
    }
  end,
  attacher = function(p)
    plateau_ref = p
    binaire_absent = Uci.localiser_binaire() == nil
    machine_bloquee = false
    retourne = p.config and p.config.machine and p.config.joueur == noirs or false
    if not chrono then
      init_chrono(false, (p.config and p.config.joueur or blancs))
    end
    maj_chrono_texte()
    tick = function()
      if plateau_ref then
        maj_chrono_texte()
        if plateau_ref.redessiner then
          plateau_ref:redessiner()
        end
      end
      return UIManager:scheduleIn(10, tick)
    end
    UIManager:scheduleIn(10, tick)
    return true
  end,
  avant_fermeture = function(p)
    if tick then
      UIManager:unschedule(tick)
    end
    tick = nil
    return true
  end
}
local Plateau = BasePlateau.etendre(def)
local def_pour
def_pour = function(mode_960)
  local d = { }
  for k, v in pairs(def) do
    d[k] = v
  end
  if mode_960 then
    d.fichier_partie = NOM_PARTIE_960
    d.fichier_config = NOM_CONFIG_960
    d.titre = "Échecs 960"
    d.regles_nom = "chess960"
  end
  return d
end
local init_plateau = Plateau.init
Plateau.init = function(self, ...)
  chess960_actif = self.chess960 and true or false
  numero_960 = nil
  self.def = def_pour(chess960_actif)
  return init_plateau(self, ...)
end
return {
  Plateau = Plateau,
  def = def,
  rect_case = rect_case,
  case_depuis_point = case_depuis_point,
  piece_origine = piece_origine,
  rect_etiquette = rect_etiquette,
  cote_etiquette = cote_etiquette
}

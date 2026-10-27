local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
package.loaded["ui/widget/spinwidget"] = faux.widget()
local concat
concat = table.concat
package.loaded["ui/widget/overlapgroup"] = faux.widget()
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/geometry"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/gesturerange"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/widget/textboxwidget"].setText = function() end
package.loaded["ui/widget/textviewer"] = faux.widget()
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  COLOR_GRAY_B = 0xBBBBBB,
  COLOR_GRAY_D = 0xDDDDDD,
  COLOR_GRAY = 0x888888,
  new = function(l, h)
    return {
      fill = (function() end),
      getWidth = function()
        return (l or 0)
      end,
      getHeight = function()
        return (h or 0)
      end,
      paintCircle = (function() end),
      paintRect = (function() end),
      setRotation = (function() end),
      blitFrom = (function() end),
      rotatedCopy = function(self, deg)
        return {
          getWidth = (function(self)
            return self._l
          end),
          getHeight = (function(self)
            return self._h
          end),
          _l = self:getWidth(),
          _h = self:getHeight(),
          free = (function() end),
          blitFrom = (function() end)
        }
      end,
      free = function(self)
        self.libere = true
      end
    }
  end
}
local serialiser
serialiser = function(v)
  local t = type(v)
  if t == "table" then
    local parties = { }
    for k, val in pairs(v) do
      if not (type(val) == "function") then
        local cle = type(k) == "number" and "[" .. tostring(k) .. "]" or "[\"" .. tostring(k) .. "\"]"
        parties[#parties + 1] = tostring(cle) .. " = " .. tostring(serialiser(val)) .. ","
      end
    end
    return "{" .. concat(parties, "") .. "}"
  elseif t == "string" then
    return string.format("%q", v)
  else
    return tostring(v)
  end
end
package.loaded["dump"] = serialiser
local store = { }
local R = (require("bg_ouverture")).Reglages
R.data_dir = "./tests/tmp"
R.new_settings = function(chemin)
  local _update_0 = chemin
  store[_update_0] = store[_update_0] or { }
  local d = store[chemin]
  return {
    readSetting = function(_, cle)
      return d[cle]
    end,
    saveSetting = function(_, cle, v)
      d[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
os.execute("mkdir -p tests/tmp")
package.loaded["bg_uci"] = {
  localiser_binaire = function()
    return nil, {
      emplacements = function()
        return { }
      end
    }
  end
}
package.loaded["adversaire_uci"] = {
  nouveau = function()
    return {
      demarrer = function()
        return nil
      end
    }
  end
}
local DataStorage = require("datastorage")
local ChessModule = require("board_games_chess")
local Plateau, def = ChessModule.Plateau, ChessModule.def
local jeu = require("bg_echecs")
local Pgn = require("bg_pgn")
local DIR = DataStorage:getDataDir()
local PARTIE_960 = tostring(DIR) .. "/chess960.sav"
local CONFIG_960 = tostring(DIR) .. "/chess960_machine.sav"
local PARTIE_CLASSIQUE = tostring(DIR) .. "/chess.sav"
local CONFIG_CLASSIQUE = tostring(DIR) .. "/chess_machine.sav"
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local nettoyer
nettoyer = function()
  local _list_0 = {
    PARTIE_960,
    CONFIG_960,
    PARTIE_CLASSIQUE,
    CONFIG_CLASSIQUE,
    tostring(DIR) .. "/chess_chrono1.sav",
    tostring(DIR) .. "/chess_chrono2.sav",
    tostring(DIR) .. "/chess_chrono960_1.sav",
    tostring(DIR) .. "/chess_chrono960_2.sav"
  }
  for _index_0 = 1, #_list_0 do
    local nom = _list_0[_index_0]
    os.remove(nom)
  end
  return true
end
local lire
lire = function(chemin)
  local f = io.open(chemin)
  if not (f) then
    return nil
  end
  local s = f:read("*a")
  f:close()
  return s
end
local construire
construire = function(mode_960)
  if mode_960 == nil then
    mode_960 = false
  end
  return Plateau:new({
    parent = nil,
    chess960 = mode_960 and true or nil
  })
end
local pos
pos = function(notation)
  return {
    notation:sub(1, 1):byte() % 32,
    9 - tonumber(notation:sub(2, 2))
  }
end
local jouer
jouer = function(depart, arrivee)
  local x1, y1
  do
    local _obj_0 = pos(depart)
    x1, y1 = _obj_0[1], _obj_0[2]
  end
  local x2, y2
  do
    local _obj_0 = pos(arrivee)
    x2, y2 = _obj_0[1], _obj_0[2]
  end
  def.tap(x1, y1)
  return def.tap(x2, y2)
end
local vider
vider = function(notation)
  local x, y
  do
    local _obj_0 = pos(notation)
    x, y = _obj_0[1], _obj_0[2]
  end
  jeu.plateau[y][x] = false
end
local nb_droits
nb_droits = function(couleur)
  if couleur == nil then
    couleur = 1
  end
  local n = 0
  for _ in pairs(jeu:droits_960(couleur)) do
    n = n + 1
  end
  return n
end
local numero_affiche
numero_affiche = function()
  local _list_0 = def.texte_statut()
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    local n = ligne:match("^Chess 960 — n° (%d+)")
    if n then
      return tonumber(n)
    end
  end
  return nil
end
local ligne_960
ligne_960 = function()
  local _list_0 = def.texte_statut()
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    if ligne:match("^Chess 960") then
      return ligne
    end
  end
  return nil
end
push(helpers.runTest("widget 960 : position tiree, numero affiche, fichiers propres", function()
  nettoyer()
  local o = construire(true)
  helpers.assertEqual(o.def.fichier_partie, "chess960.sav", "fichier de partie propre au 960")
  helpers.assertEqual(o.def.fichier_config, "chess960_machine.sav", "config propre au 960")
  helpers.assertEqual(o.partie_sav, PARTIE_960, "chemin de sauvegarde 960")
  helpers.assertTrue(o.def.titre:match("960"), "titre des dialogues en 960")
  helpers.assertTrue(jeu.chess960, "le moteur est en mode 960")
  helpers.assertEqual(#jeu.chaine_960, 8, "chaine de depart a 8 pieces")
  local n = numero_affiche()
  helpers.assertTrue(n, "numero affiche dans la zone d'etat")
  helpers.assertTrue(n >= 0 and n <= 959, "numero dans 0..959")
  helpers.assertEqual(jeu:generer_position_960(n), jeu.chaine_960, "le numero decrit la position tiree")
  helpers.assertEqual(def.fichier_partie, "chess.sav", "le modele reste classique")
  return helpers.assertEqual(def.titre, "Échecs", "titre classique inchange")
end))
push(helpers.runTest("classique : chess.sav seul, aucun fichier ni affichage 960", function()
  nettoyer()
  local o = construire(false)
  helpers.assertEqual(o.def.fichier_partie, "chess.sav", "fichier classique")
  helpers.assertEqual(o.partie_sav, PARTIE_CLASSIQUE, "chemin classique")
  helpers.assertFalse(jeu.chess960, "moteur classique")
  helpers.assertTrue(lire(PARTIE_CLASSIQUE), "chess.sav ecrit a l'ouverture")
  helpers.assertEqual(lire(PARTIE_960), nil, "aucun fichier 960 cree")
  helpers.assertEqual(ligne_960(), nil, "aucune ligne d'etat 960")
  local n = 0
  for _ in pairs(def.config_archive()) do
    n = n + 1
  end
  return helpers.assertEqual(n, 0, "aucune config 960 archivee")
end))
push(helpers.runTest("sauvegarde 960 : chess960.sav, partie classique intacte", function()
  nettoyer()
  local c = construire(false)
  jouer("e2", "e4")
  c:sauver()
  local classique_avant = lire(PARTIE_CLASSIQUE)
  local config_avant = lire(CONFIG_CLASSIQUE)
  helpers.assertTrue(classique_avant, "partie classique sauvegardee")
  helpers.assertTrue(config_avant, "config classique sauvegardee")
  local o = construire(true)
  local chaine, numero = jeu.chaine_960, numero_affiche()
  jouer("e2", "e4")
  o:sauver()
  local txt = lire(PARTIE_960)
  helpers.assertTrue(txt, "chess960.sav ecrit")
  helpers.assertEqual(txt:match("^(v960 %d+ %S+)"), "v960 " .. tostring(numero) .. " " .. tostring(chaine), "en-tete numero + chaine")
  helpers.assertTrue(txt:match("\ncoups=e2e4\n"), "journal UCI dans le fichier 960")
  helpers.assertTrue(lire(CONFIG_960), "chess960_machine.sav ecrit")
  helpers.assertEqual(lire(PARTIE_CLASSIQUE), classique_avant, "la partie classique n'est pas ecrasee")
  return helpers.assertEqual(lire(CONFIG_CLASSIQUE), config_avant, "la config classique n'est pas ecrasee")
end))
push(helpers.runTest("reprise 960 : position, numero et coups rejoues", function()
  nettoyer()
  local o = construire(true)
  local chaine, numero = jeu.chaine_960, numero_affiche()
  jouer("e2", "e4")
  o:sauver()
  local o2 = construire(true)
  helpers.assertEqual(o2.partie_sav, PARTIE_960, "reprise sur le fichier 960")
  helpers.assertEqual(jeu.chaine_960, chaine, "meme chaine de depart")
  helpers.assertEqual(numero_affiche(), numero, "meme numero de position")
  helpers.assertEqual(concat(def.coups(), " "), "e2e4", "journal rejoue")
  helpers.assertEqual(jeu.joueur, 2, "trait aux noirs apres le rejeu")
  return helpers.assertEqual(helpers.debugBoard(jeu.plateau, "e4"), "P", "le pion est bien en e4")
end))
push(helpers.runTest("reprise 960 : fichier absent -> nouvelle position 960", function()
  nettoyer()
  local o = construire(true)
  o:sauver()
  os.remove(PARTIE_960)
  local o2 = construire(true)
  helpers.assertTrue(jeu.chess960, "toujours en 960, jamais la position classique")
  helpers.assertEqual(#(def.coups()), 0, "partie neuve")
  return helpers.assertTrue(numero_affiche(), "numero affiche")
end))
local bouton
bouton = function(texte)
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  local _list_0 = (d.buttons or { })
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == texte then
        return b
      end
    end
  end
  return nil
end
push(helpers.runTest("nouvelle partie 960 : position au hasard", function()
  nettoyer()
  local o = construire(true)
  jouer("e2", "e4")
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d, "une confirmation d'abandon")
  helpers.assertTrue(d.modal, "confirmation modale (au-dessus du plateau)")
  helpers.assertEqual(d.text, "Abandonner la partie en cours ?")
  d.ok_callback()
  helpers.assertEqual(#(def.coups()), 1, "rien d'abandonne avant le choix de position")
  bouton("Position au hasard").callback()
  helpers.assertTrue(jeu.chess960, "toujours en 960")
  helpers.assertEqual(#(def.coups()), 0, "partie remise a neuf")
  local n = numero_affiche()
  helpers.assertTrue(n and n >= 0 and n <= 959, "numero de la nouvelle position")
  return helpers.assertEqual(jeu:generer_position_960(n), jeu.chaine_960, "le numero decrit la position")
end))
push(helpers.runTest("nouvelle partie 960 : position de numero choisi, sauvegardee", function()
  nettoyer()
  local o = construire(true)
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  bouton("Position n°…").callback()
  local spin = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual(spin.value_min, 0)
  helpers.assertEqual(spin.value_max, 959)
  spin.callback({
    value = 412
  })
  helpers.assertEqual(numero_affiche(), 412, "numero affiche")
  helpers.assertEqual(jeu.chaine_960, jeu:generer_position_960(412), "position 412")
  if jeu.plateau[7][5] then
    jouer("e2", "e4")
  end
  def.sauver_sauvegarde()
  local o2 = construire(true)
  helpers.assertEqual(numero_affiche(), 412, "numero repris de la sauvegarde")
  faux.UIManager.affichages = { }
  o2:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  if d.ok_callback then
    d.ok_callback()
  end
  bouton("Position au hasard").callback()
  return helpers.assertEqual(#(def.coups()), 0, "partie neuve")
end))
push(helpers.runTest("nouvelle partie 960 : Annuler n'abandonne rien", function()
  nettoyer()
  local o = construire(true)
  if jeu.plateau[7][5] then
    jouer("e2", "e4")
  end
  local avant = jeu.chaine_960
  local nb = #(def.coups())
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  if d.ok_callback then
    d.ok_callback()
  end
  bouton("Annuler").callback()
  helpers.assertEqual(jeu.chaine_960, avant, "meme position")
  return helpers.assertEqual(#(def.coups()), nb, "coups intacts")
end))
push(helpers.runTest("nouvelle partie classique : aucun dialogue de position", function()
  nettoyer()
  local o = construire(false)
  faux.UIManager.affichages = { }
  o:ouvrir_nouvelle_partie()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "demarrage direct")
  return helpers.assertFalse(jeu.chess960, "classique")
end))
push(helpers.runTest("instantane 960 : l'annulation restaure les droits de roque", function()
  nettoyer()
  construire(true)
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  vider("d1")
  local snap = def.exporter()
  helpers.assertEqual(snap:sub(1, 4), "v960", "en-tete d'instantane 960")
  helpers.assertTrue(snap:find("|RKBBNNQR|", 1, true), "chaine photographiee")
  helpers.assertTrue(snap:find("|1,8|1,8", 1, true), "droits de roque photographies")
  jouer("b1", "a1")
  helpers.assertEqual(helpers.debugBoard(jeu.plateau, "c1"), "R", "roque joue (roi en c1)")
  helpers.assertEqual(nb_droits(1), 0, "droits blancs consommes")
  helpers.assertTrue(def.importer(snap, "instantane restaure"))
  helpers.assertEqual(helpers.debugBoard(jeu.plateau, "b1"), "R", "roi revenu en b1")
  helpers.assertEqual(nb_droits(1), 2, "les deux droits de roque sont rendus")
  return helpers.assertEqual(jeu.chaine_960, "RKBBNNQR", "chaine de depart conservee")
end))
push(helpers.runTest("archive 960 : config (chaine) et PGN depuis la FEN 960", function()
  nettoyer()
  construire(true)
  jouer("e2", "e4")
  local cfg = def.config_archive()
  helpers.assertTrue(cfg.chess960, "l'archive se declare 960")
  helpers.assertEqual(cfg.chaine, jeu.chaine_960, "chaine de depart archivee")
  helpers.assertEqual(cfg.numero, numero_affiche(), "numero archive")
  local partie = {
    jeu = "chess",
    coups = def.coups(),
    resultat = "*",
    date = "20260101000000",
    blancs = "Humain",
    noirs = "Humain",
    config = cfg
  }
  local texte, err = def.convertir_export("pgn", partie)
  helpers.assertTrue(texte, "PGN exporte : " .. tostring(tostring(err)))
  helpers.assertTrue(texte:match('%[Variant "Chess960"%]'), "en-tete Variant")
  helpers.assertTrue(texte:match('%[SetUp "1"%]'), "en-tete SetUp")
  local fen = texte:match('%[FEN "([^"]+)"%]')
  helpers.assertTrue(fen, "en-tete FEN (position de depart 960)")
  local r
  r, err = Pgn.importer(texte)
  helpers.assertTrue(r, "PGN 960 relu : " .. tostring(tostring(err)))
  helpers.assertEqual(r.chaine_960, cfg.chaine, "le PGN rend la chaine de depart")
  local imp = def.convertir_import("pgn", texte)
  helpers.assertTrue(imp, "import convertible")
  helpers.assertEqual(imp.config.chaine, cfg.chaine, "la config d'import porte la chaine")
  helpers.assertTrue(def.rejouer(imp.coups, imp.config), "archive 960 rejouee depuis sa position")
  helpers.assertEqual(jeu.chaine_960, cfg.chaine, "rejeu depuis le bon depart")
  return helpers.assertEqual(concat(def.coups(), " "), "e2e4", "coups rejoues")
end))
push(helpers.runTest("aide 960 : le bouton Regles ouvre le texte 960", function()
  nettoyer()
  local o = construire(true)
  helpers.assertEqual(o.def.regles_nom, "chess960", "cle de regles propre au 960")
  faux.UIManager.affichages = { }
  o:action_bouton("regles")
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d, "un widget affiche")
  helpers.assertTrue(d.modal, "viewer modal (au-dessus du plateau)")
  helpers.assertEqual(d.title, "Règles du Chess 960", "titre des regles 960")
  helpers.assertTrue(d.text:find("roque", 1, true) ~= nil, "le texte parle du roque")
  helpers.assertTrue(d.text:find("960 positions", 1, true) ~= nil, "le texte parle du tirage")
  return helpers.assertEqual(def.regles_nom, nil, "le def commun reste classique")
end))
push(helpers.runTest("aide classique : le bouton Regles garde les regles des echecs", function()
  nettoyer()
  local o = construire(false)
  helpers.assertEqual(o.def.regles_nom, nil, "aucune cle de variante")
  faux.UIManager.affichages = { }
  o:action_bouton("regles")
  local d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue(d, "un widget affiche")
  helpers.assertTrue(d.modal, "viewer modal")
  helpers.assertEqual(d.title, "Règles des Échecs", "titre classique inchange")
  return helpers.assertEqual(d.text:find("960", 1, true), nil, "pas de regles 960")
end))
return helpers.report(results)

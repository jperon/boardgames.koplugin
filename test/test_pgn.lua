local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local sub, len
do
  local _obj_0 = require(".bg_utf8")
  sub, len = _obj_0.sub, _obj_0.len
end
local concat
concat = table.concat
local char
char = string.char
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
      setRotation = (function() end)
    }
  end
}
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
local ChessModule = require("board_games_chess")
local def = ChessModule.def
local jeu = require("bg_echecs")
local Pgn = require("bg_pgn")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local contient
contient = function(s, motif)
  return string.find(s, motif, 1, true) ~= nil
end
local partie
partie = function(coups, extra)
  if extra == nil then
    extra = { }
  end
  local t = {
    jeu = "chess",
    coups = coups,
    resultat = "*",
    date = "2026.10.13",
    blancs = "Humain",
    noirs = "Machine",
    config = {
      machine = true,
      joueur = 1,
      niveau = 5
    }
  }
  for k, v in pairs(extra) do
    t[k] = v
  end
  return t
end
local corps_de
corps_de = function(texte)
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in texte:gmatch("([^\n]*)\n") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  local i = 1
  while i <= #lignes and lignes[i]:match("^%s*%[") do
    i = i + 1
  end
  if lignes[i] and lignes[i]:match("^%s*$") then
    i = i + 1
  end
  return tostring(concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for k = i, #lignes do
      _accum_0[_len_0] = lignes[k]
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), char(10))) .. "\n"
end
local u = {
  "e2e4",
  "e7e5",
  "f1c4",
  "b8c6",
  "d1h5",
  "g8f6",
  "h5f7"
}
push(helpers.runTest("export : mat du berger", function()
  local texte = Pgn.exporter(u, {
    Event = "Partie",
    Site = "KOReader",
    Date = "2026.10.13",
    White = "Humain",
    Black = "Machine",
    Result = "1-0"
  })
  helpers.assertEqual(corps_de(texte), "1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf7# 1-0\n", "corps du mat du berger")
  helpers.assertTrue(contient(texte, "[White \"Humain\"]"), "en-tete White")
  return helpers.assertTrue(contient(texte, "[Result \"1-0\"]"), "en-tete Result")
end))
push(helpers.runTest("export : prise en passant et promotion", function()
  local v = {
    "e2e4",
    "a7a6",
    "e4e5",
    "d7d5",
    "e5d6",
    "e7e5",
    "g1f3",
    "g8f6",
    "f1d3",
    "f8e7",
    "e1g1",
    "e8g8",
    "d6d7",
    "d8e8",
    "d7d8q"
  }
  local texte = Pgn.exporter(v, { })
  return helpers.assertEqual(corps_de(texte), "1. e4 a6 2. e5 d5 3. exd6 e5 4. Nf3 Nf6 5. Bd3 Be7 6. O-O O-O 7. d7 Qe8 8. d8=Q *\n", "corps ep (3. exd6) + promotion (8. d8=Q)")
end))
push(helpers.runTest("export : roques, desambiguïsation de cavalier, repli a 80 colonnes", function()
  local w = {
    "e2e4",
    "e7e5",
    "g1f3",
    "b8c6",
    "f1c4",
    "f8c5",
    "d2d3",
    "d7d6",
    "b1d2",
    "g8f6",
    "e1g1",
    "e8g8",
    "c4b3",
    "f8e8",
    "f1e1",
    "f6d5"
  }
  local texte = Pgn.exporter(w, { })
  return helpers.assertEqual(corps_de(texte), "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 5. Nbd2 Nf6 6. O-O O-O 7. Bb3 Re8\n" .. "8. Re1 Nd5 *\n", "corps roques + desambiguïsation")
end))
push(helpers.runTest("export : desambiguïsation par la rangee", function()
  local z = {
    "e2e4",
    "a7a5",
    "g1f3",
    "a5a4",
    "b1c3",
    "d7d6",
    "f3e5",
    "b8c6",
    "e5d3",
    "g7g6",
    "d3c5",
    "h7h6",
    "c3a4"
  }
  local texte = Pgn.exporter(z, { })
  helpers.assertEqual(corps_de(texte), "1. e4 a5 2. Nf3 a4 3. Nc3 d6 4. Ne5 Nc6 5. Nd3 g6 6. Nc5 h6 7. N3xa4 *\n", "desambiguïsation par la rangee")
  local r, err = Pgn.importer(texte)
  helpers.assertTrue(r, "aller-retour de la partie desambiguisee (" .. tostring(err) .. ")")
  return helpers.assertEqual(concat(r.coups, " "), concat(z, " "), "coups UCI rendus")
end))
push(helpers.runTest("export : entetes echappees et supplementaires", function()
  local texte = Pgn.exporter({ }, {
    Event = "Une \"partie\"",
    White = "a\\b",
    Result = "1/2-1/2",
    Site = "KOReader",
    Annotateur = "moi"
  })
  helpers.assertTrue(contient(texte, "[Event \"Une \\\"partie\\\"\"]"), "guillemets echappes")
  helpers.assertTrue(contient(texte, "[White \"a\\\\b\"]"), "antislash echappe")
  helpers.assertTrue(contient(texte, "[Annotateur \"moi\"]"), "en-tete inconnu conserve")
  return helpers.assertEqual(corps_de(texte), "1/2-1/2\n", "partie vide : resultat seul")
end))
push(helpers.runTest("import : mat du berger", function()
  local r, err = Pgn.importer("1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf7#\n")
  helpers.assertTrue(r, "import valide (" .. tostring(err) .. ")")
  return helpers.assertEqual(concat(r.coups, " "), concat(u, " "), "coups UCI du mat du berger")
end))
push(helpers.runTest("import : ep, promotion, roques, desambiguïsation", function()
  local pgn = concat({
    "[Event \"Amicale\"]",
    "[Site \"inconnu\"]",
    "[Date \"2026.10.13\"]",
    "[Round \"-\"]",
    "[White \"Humain\"]",
    "[Black \"Machine\"]",
    "[Result \"1-0\"]",
    "[EnteteInconnu \"whatever\"]",
    "",
    "1. e4 a6 2. e5 d5 3. exd6 e5 4. Nf3 Nf6 5. Bd3 Be7 6. O-O O-O 7. d7 Qe8 8. d8=Q 1-0"
  }, "\n")
  local r, err = Pgn.importer(pgn)
  helpers.assertTrue(r, "import valide (" .. tostring(err) .. ")")
  helpers.assertEqual(concat(r.coups, " "), "e2e4 a7a6 e4e5 d7d5 e5d6 e7e5 g1f3 g8f6 f1d3 f8e7 e1g1 e8g8 d6d7 d8e8 d7d8q", "coups UCI")
  helpers.assertEqual(r.entetes.White, "Humain", "en-tete White")
  helpers.assertEqual(r.entetes.EnteteInconnu, "whatever", "en-tete inconnu conserve")
  return helpers.assertEqual(r.entetes.Result, "1-0", "resultat")
end))
push(helpers.runTest("import : CRLF, commentaires, variantes, NAG", function()
  local pgn = "[Event \"Partie commentee\"]\r\n\r\n" .. "{Un commentaire} 1. e4 $1 e5 ; en fait un oeuvre\r\n" .. "(1... c5 2. Nf3 {variante} d6) 2. Nf3 Nc6 $6 !? 3. Bc4 Bc5\r\n1-0\r\n"
  local r, err = Pgn.importer(pgn)
  helpers.assertTrue(r, "import valide (" .. tostring(err) .. ")")
  helpers.assertEqual(concat(r.coups, " "), "e2e4 e7e5 g1f3 b8c6 f1c4 f8c5", "coups UCI")
  return helpers.assertEqual(r.entetes.Event, "Partie commentee", "en-tete lu malgre les CRLF")
end))
push(helpers.runTest("import : coup illegal -> erreur lisible", function()
  local r, err = Pgn.importer("1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf8#\n")
  helpers.assertFalse(r, "import refuse")
  helpers.assertTrue(contient(err, "n°7"), "numero du coup dans l'erreur (" .. tostring(err) .. ")")
  return helpers.assertTrue(contient(err, "Qxf8"), "SAN cite dans l'erreur (" .. tostring(err) .. ")")
end))
push(helpers.runTest("import : SAN illisible -> erreur, jamais d'exception", function()
  local pgns = {
    "1. e4 e5 2. Zz9 e5",
    "1. e4 e5 2. Qxz9 e5",
    "",
    "   "
  }
  for _index_0 = 1, #pgns do
    local pgn = pgns[_index_0]
    local r, err = Pgn.importer(pgn)
    helpers.assertFalse(r, "refuse : " .. tostring(pgn))
    helpers.assertTrue(type(err) == "string", "erreur textuelle : " .. tostring(pgn))
    helpers.assertTrue(#err > 0, "erreur non vide : " .. tostring(pgn))
  end
end))
push(helpers.runTest("import : SAN ambigu refuse", function()
  local r, err = Pgn.importer("1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 5. Nd2")
  helpers.assertFalse(r, "SAN ambigu refuse (" .. tostring(err) .. ")")
  helpers.assertTrue(contient(err, "ambigu"), "erreur d'ambiguïté explicite (" .. tostring(err) .. ")")
  r, err = Pgn.importer("1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 5. Nbd2")
  helpers.assertTrue(r, "SAN desambiguise accepte (" .. tostring(err) .. ")")
  return helpers.assertEqual(r.coups[9], "b1d2", "cavalier de b1 choisi")
end))
local generer
generer = function(graine)
  local etat = graine
  return function()
    etat = (1103515245 * etat + 12345) % 2147483648
    return etat / 2147483648
  end
end
local partie_aleatoire
partie_aleatoire = function(graine, nb)
  local m = Pgn.nouveau_moteur()
  m:commencer()
  local coups = { }
  local tir = generer(graine)
  for i = 1, nb do
    local legaux = Pgn.coups_legaux(m)
    if #legaux == 0 then
      break
    end
    local c = legaux[1 + math.floor(tir() * #legaux)]
    coups[#coups + 1] = c
    if not (Pgn.appliquer(m, c)) then
      break
    end
  end
  return coups
end
push(helpers.runTest("aller-retour : 20 parties aleatoires legales", function()
  for graine = 1, 20 do
    local v = partie_aleatoire(graine, 60)
    helpers.assertTrue(#v > 0, "partie " .. tostring(graine) .. " non vide")
    local texte = Pgn.exporter(v, { })
    local r, err = Pgn.importer(texte)
    helpers.assertTrue(r, "partie " .. tostring(graine) .. " : import (" .. tostring(err) .. ")\n" .. tostring(texte))
    helpers.assertEqual(concat(r.coups, " "), concat(v, " "), "partie " .. tostring(graine) .. " : aller-retour identique\n" .. tostring(texte))
  end
end))
push(helpers.runTest("def.formats_echange : PGN", function()
  local f = def.formats_echange()
  helpers.assertEqual(#f, 1, "un seul format")
  helpers.assertEqual(f[1].id, "pgn", "identifiant")
  helpers.assertEqual(f[1].extension, "pgn", "extension")
  return helpers.assertEqual(f[1].libelle, "PGN", "libelle")
end))
push(helpers.runTest("def : format inconnu refuse", function()
  helpers.assertFalse(def.convertir_export("fen", partie({ })), "export fen refuse")
  return helpers.assertFalse(def.convertir_import("fen", ""), "import fen refuse")
end))
push(helpers.runTest("def.convertir_export/import : invariance de la partie", function()
  local v = {
    "e2e4",
    "e7e5",
    "g1f3",
    "b8c6",
    "f1c4",
    "f8c5",
    "d2d3",
    "d7d6"
  }
  helpers.assertTrue(def.rejouer(v, "rejeu de la partie"))
  local avant = def.exporter()
  local p = partie(v, {
    resultat = "1-0"
  })
  local texte, err = def.convertir_export("pgn", p)
  helpers.assertTrue(texte, "export : " .. tostring(err))
  helpers.assertTrue(contient(texte, "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 1-0"), "corps du PGN exporte")
  helpers.assertEqual(def.exporter(), avant, "partie en cours inchangee apres export")
  local q
  q, err = def.convertir_import("pgn", texte)
  helpers.assertTrue(q, "import : " .. tostring(err))
  helpers.assertEqual(concat(q.coups, " "), concat(v, " "), "coups UCI rendus")
  helpers.assertEqual(q.blancs, "Humain", "blancs")
  helpers.assertEqual(q.noirs, "Machine", "noirs")
  helpers.assertEqual(q.resultat, "1-0", "resultat")
  return helpers.assertEqual(def.exporter(), avant, "partie en cours inchangee apres import")
end))
local etat_partie
etat_partie = function()
  local pieces = { }
  local p = jeu.piece
  pieces[#pieces + 1] = "piece=" .. tostring(p and p.position or false)
  local d = jeu.depart
  pieces[#pieces + 1] = "depart=" .. tostring(d and tostring(d) or false)
  pieces[#pieces + 1] = "joueur=" .. tostring(tostring(jeu.joueur))
  pieces[#pieces + 1] = "clics=" .. tostring(tostring(jeu.clics_piece))
  pieces[#pieces + 1] = "pep=" .. tostring(jeu.prise_en_passant and tostring(jeu.prise_en_passant.position) or false)
  pieces[#pieces + 1] = "promo=" .. tostring(jeu.a_promouvoir and tostring(jeu.a_promouvoir.position) or false)
  pieces[#pieces + 1] = "msg=" .. tostring(jeu.message)
  return concat(pieces, "|")
end
local scenario_isole
scenario_isole = function(nom, f_perturber)
  local v = {
    "e2e4",
    "e7e5",
    "g1f3",
    "b8c6"
  }
  jeu:commencer();
  (f_perturber)()
  jeu:commencer()
  local reference = Pgn.exporter(v, { })
  helpers.assertTrue(reference, tostring(nom) .. " : reference exportable sans perturbation")
  jeu:commencer();
  (f_perturber)()
  local avant = etat_partie()
  local texte, err = Pgn.exporter(v, { })
  helpers.assertTrue(texte, tostring(nom) .. " : export malgre la perturbation (" .. tostring(err) .. ")")
  helpers.assertEqual(corps_de(texte), corps_de(reference), tostring(nom) .. " : texte exporte inchange")
  local r
  r, err = Pgn.importer(reference)
  helpers.assertTrue(r, tostring(nom) .. " : import malgre la perturbation (" .. tostring(err) .. ")")
  helpers.assertEqual(concat(r.coups, " "), concat(v, " "), tostring(nom) .. " : coups UCI rendus")
  return helpers.assertEqual(etat_partie(), avant, tostring(nom) .. " : partie en cours inchangee")
end
push(helpers.runTest("isolation : export/import avec une piece selectionnee", function()
  return scenario_isole("piece selectionnee", function()
    jeu:commencer()
    return jeu:toucher({
      7,
      7
    })
  end)
end))
push(helpers.runTest("isolation : export/import avec a_promouvoir et prise_en_passant", function()
  return scenario_isole("promotion et passe", function()
    jeu:commencer()
    rawset(jeu, "a_promouvoir", jeu.plateau[1] and jeu.plateau[1][4])
    rawset(jeu, "prise_en_passant", jeu.plateau[5] and jeu.plateau[5][5])
    rawset(jeu, "piece", jeu.plateau[7] and jeu.plateau[7][7])
    rawset(jeu, "depart", {
      7,
      7
    })
    return rawset(jeu, "clics_piece", 2)
  end)
end))
push(helpers.runTest("isolation : le moteur de travail a ses propres champs", function()
  local m = Pgn.nouveau_moteur()
  local champs = {
    "plateau",
    "joueur",
    "piece",
    "depart",
    "a_promouvoir",
    "clics_piece",
    "prise_en_passant",
    "message",
    "sans_verification",
    "roi",
    "historique",
    "coups_uci"
  }
  for _index_0 = 1, #champs do
    local champ = champs[_index_0]
    helpers.assertTrue(rawget(m, champ) ~= nil, "champ propre « " .. tostring(champ) .. " » present sur l'instance neuve")
  end
  m:commencer()
  for _index_0 = 1, #champs do
    local _continue_0 = false
    repeat
      local champ = champs[_index_0]
      if champ == "plateau" or champ == "piece" then
        _continue_0 = true
        break
      end
      helpers.assertTrue(rawget(m, champ) ~= nil, "champ « " .. tostring(champ) .. " » propre apres commencer")
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

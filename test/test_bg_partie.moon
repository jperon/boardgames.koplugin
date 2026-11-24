-- test/test_bg_partie.moon
-- Tests purs de bg_partie : format brut d'une partie archivée (en-têtes
-- [Cle "valeur"] + ligne de coups « a|b|c »), aller-retour, échappement,
-- en-têtes inconnus, refus d'un fichier sans [Jeu].
helpers = require "test.helpers"
Partie = require "bg_partie"

results = {}
push = (v) -> results[#results + 1] = v

-- helpers.assertEqual compare les tables par identité : on compare donc les
-- listes coup par coup (et la taille).
meme_liste = (a, b, msg) ->
  helpers.assertEqual #a, #b, "#{tostring msg or "liste"} : #{#a} elements contre #{#b}"
  for i = 1, #b
    helpers.assertEqual a[i], b[i], "#{tostring msg or "liste"} : element #{i}"
  true

-- Partie d'échecs écrite à la main : ouverture italienne + mat du berger.
ECHECS = {
  jeu: "echecs"
  date: "20261013-142501"
  blancs: "Humain"
  noirs: "Machine (niveau 5)"
  resultat: "1-0"
  config: {machine: true, joueur: 1, niveau: 5}
  coups: {"e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"}
}

push helpers.runTest "nouvelle : champs par defaut", ->
  p = Partie.nouvelle {jeu: "othello"}
  helpers.assertEqual p.jeu, "othello"
  helpers.assertEqual p.resultat, "*"
  helpers.assertEqual #p.coups, 0
  helpers.assertEqual p.config.machine, nil
  helpers.assertEqual p.config.joueur, nil
  helpers.assertEqual p.config.niveau, nil
  helpers.assertEqual p.date, nil
  helpers.assertEqual p.blancs, nil
  helpers.assertEqual p.noirs, nil

push helpers.runTest "serialiser : en-tetes puis ligne de coups", ->
  texte = Partie.serialiser ECHECS
  lignes = [l for l in texte\gmatch "[^\n]+"]
  helpers.assertEqual lignes[1], "[Jeu \"echecs\"]"
  helpers.assertEqual lignes[2], "[Date \"20261013-142501\"]"
  helpers.assertEqual lignes[3], "[Blancs \"Humain\"]"
  helpers.assertEqual lignes[4], "[Noirs \"Machine (niveau 5)\"]"
  helpers.assertEqual lignes[5], "[Resultat \"1-0\"]"
  helpers.assertEqual lignes[6], "[Machine \"1\"]"
  helpers.assertEqual lignes[7], "[Joueur \"1\"]"
  helpers.assertEqual lignes[8], "[Niveau \"5\"]"
  helpers.assertEqual lignes[9], "Coups e2e4|e7e5|f1c4|b8c6|d1h5|g8f6|h5f7"

push helpers.runTest "aller-retour serialiser/parser, config comprise", ->
  p = Partie.parser Partie.serialiser ECHECS
  helpers.assertTrue p ~= nil
  helpers.assertEqual p.jeu, ECHECS.jeu
  helpers.assertEqual p.date, ECHECS.date
  helpers.assertEqual p.blancs, ECHECS.blancs
  helpers.assertEqual p.noirs, ECHECS.noirs
  helpers.assertEqual p.resultat, ECHECS.resultat
  meme_liste p.coups, ECHECS.coups
  helpers.assertEqual p.config.machine, true
  helpers.assertEqual p.config.joueur, 1
  helpers.assertEqual p.config.niveau, 5
  helpers.assertEqual Partie.serialiser(p), Partie.serialiser(ECHECS), "aller-retour stable"

push helpers.runTest "echappement : guillemets et crochets d'un nom de joueur", ->
  p = Partie.nouvelle {
    jeu: "dames"
    blancs: 'Ada "Blanche" [L]'
    noirs: 'Paul \\Nuance'
    coups: {"a3 b4"}
  }
  texte = Partie.serialiser p
  lignes = [l for l in texte\gmatch "[^\n]+"]
  helpers.assertEqual lignes[2], '[Blancs "Ada \\"Blanche\\" [L\\]"]', "ligne Blancs echappee"
  helpers.assertEqual lignes[3], '[Noirs "Paul \\\\Nuance"]', "antislash double"
  relu = Partie.parser texte
  helpers.assertEqual relu.blancs, p.blancs
  helpers.assertEqual relu.noirs, p.noirs

push helpers.runTest "parser : en-tete inconnu ignore, ordre libre", ->
  texte = '[Resultat "*"]\n[X "peu importe"]\n[Jeu "othello"]\n[Autre 42]\nCoups f5\n'
  p = Partie.parser texte
  helpers.assertTrue p ~= nil
  helpers.assertEqual p.jeu, "othello"
  meme_liste p.coups, {"f5"}
  helpers.assertEqual p.resultat, "*"
  helpers.assertEqual p.date, nil
  helpers.assertEqual p.config.machine, nil
  helpers.assertEqual p.config.joueur, nil
  helpers.assertEqual p.config.niveau, nil

push helpers.runTest "parser : fichier sans [Jeu] refuse", ->
  p, err = Partie.parser "[Date \"20261013-142501\"]\nCoups f5\n"
  helpers.assertEqual p, nil
  helpers.assertTrue (type err == "string") and #err > 0, "erreur lisible : #{tostring err}"

push helpers.runTest "parser : ligne de coups vide = partie vide", ->
  p = Partie.parser "[Jeu \"rithmomachie\"]\nCoups \n"
  helpers.assertTrue p ~= nil
  helpers.assertEqual #p.coups, 0
  p2 = Partie.parser Partie.serialiser Partie.nouvelle {jeu: "othello"}
  helpers.assertEqual #p2.coups, 0

push helpers.runTest "parser : fins de ligne CRLF et espaces tolerees", ->
  texte = "[Jeu \"echecs\"]\r\n[Blancs \"Humain\"]\r\nCoups e2e4|e7e5\r\n"
  p = Partie.parser texte
  helpers.assertTrue p ~= nil
  helpers.assertEqual p.jeu, "echecs"
  helpers.assertEqual p.blancs, "Humain"
  meme_liste p.coups, {"e2e4", "e7e5"}

push helpers.runTest "parser : resultat hors liste ramene a « * »", ->
  p = Partie.parser "[Jeu \"latrunculorum\"]\n[Resultat \"n'importe\"]\nCoups d4\n"
  helpers.assertEqual p.resultat, "*"
  for r in *{"1-0", "0-1", "1/2-1/2", "*"}
    helpers.assertEqual Partie.parser("[Jeu \"x\"]\n[Resultat \"#{r}\"]\nCoups \n").resultat, r

push helpers.runTest "resultats acceptes par Partie.resultat_connu", ->
  for r in *{"1-0", "0-1", "1/2-1/2", "*"}
    helpers.assertTrue Partie.resultat_connu r
  helpers.assertFalse Partie.resultat_connu "10-0"

push helpers.runTest "nouvelle normalise un resultat invalide", ->
  p = Partie.nouvelle {jeu: "echecs", resultat: "bidon"}
  helpers.assertEqual p.resultat, "*"

push helpers.runTest "coups : lrawing complet d'un journal de dames", ->
  p = Partie.nouvelle {
    jeu: "dames"
    coups: {"c3 e5 g7", "b6 d4"}
  }
  relu = Partie.parser Partie.serialiser p
  meme_liste relu.coups, {"c3 e5 g7", "b6 d4"}

-- ==========================================================================
-- En-tetes de config propres a un jeu (Traversal) : Terrain, Graine, Relief.
-- Meme schema que [Taille] : ecrits SEULEMENT s'ils existent, ignores a la
-- lecture sinon.
-- ==========================================================================
-- 100 caracteres de hauteur en base 17 (chiffres 0-9 et lettres a-g).
RELIEF = string.rep("0123456789abcdef", 6) .. "0123"

push helpers.runTest "serialiser : Terrain/Graine/Relief absents -> aucune ligne en trop", ->
  texte = Partie.serialiser ECHECS
  lignes = [l for l in texte\gmatch "[^\n]+"]
  helpers.assertEqual #lignes, 9, "neuf lignes : les huit en-tetes et la ligne de coups"
  for l in *lignes
    helpers.assertTrue l\match("^%[Terrain ") == nil, "pas de ligne Terrain : #{l}"
    helpers.assertTrue l\match("^%[Graine ") == nil, "pas de ligne Graine : #{l}"
    helpers.assertTrue l\match("^%[Relief ") == nil, "pas de ligne Relief : #{l}"
  -- Le texte est exactement celui d'avant l'ajout de ces en-tetes.
  helpers.assertEqual texte,
    '[Jeu "echecs"]\n[Date "20261013-142501"]\n[Blancs "Humain"]\n[Noirs "Machine (niveau 5)"]\n[Resultat "1-0"]\n[Machine "1"]\n[Joueur "1"]\n[Niveau "5"]\nCoups e2e4|e7e5|f1c4|b8c6|d1h5|g8f6|h5f7',
    "texte inchange pour une partie sans ces en-tetes"

push helpers.runTest "serialiser : Terrain/Graine/Relief ecrits apres Taille", ->
  p = Partie.nouvelle {
    jeu: "traversal"
    config: {machine: false, joueur: 1, niveau: 3, terrain: "Everest", graine: 4242, relief: RELIEF}
    coups: {"a1"}
  }
  lignes = [l for l in Partie.serialiser(p)\gmatch "[^\n]+"]
  helpers.assertEqual lignes[6], '[Terrain "Everest"]', "ligne Terrain"
  helpers.assertEqual lignes[7], '[Graine "4242"]', "ligne Graine"
  helpers.assertEqual lignes[8], '[Relief "' .. RELIEF .. '"]', "ligne Relief"
  helpers.assertEqual lignes[9], "Coups a1", "la ligne de coups reste la derniere"

push helpers.runTest "aller-retour : Terrain/Graine/Relief preserves", ->
  p = Partie.nouvelle {
    jeu: "traversal"
    config: {machine: false, joueur: 1, niveau: 3, terrain: "Everest", graine: 4242, relief: RELIEF}
    coups: {"a1", "b2"}
  }
  relu = Partie.parser Partie.serialiser p
  helpers.assertTrue relu ~= nil
  helpers.assertEqual relu.config.terrain, "Everest", "terrain preserve"
  helpers.assertEqual relu.config.graine, 4242, "graine preservee (nombre)"
  helpers.assertEqual relu.config.relief, RELIEF, "relief preserve (chaine de 100 caracteres)"
  helpers.assertEqual #relu.config.relief, 100, "relief de 100 caracteres"
  helpers.assertEqual Partie.serialiser(relu), Partie.serialiser(p), "aller-retour stable"

push helpers.runTest "parser : en-tetes Terrain/Graine/Relief absents -> config inchangee", ->
  p = Partie.parser '[Jeu "othello"]\nCoups f5\n'
  helpers.assertTrue p ~= nil
  helpers.assertEqual p.config.terrain, nil, "pas de terrain"
  helpers.assertEqual p.config.graine, nil, "pas de graine"
  helpers.assertEqual p.config.relief, nil, "pas de relief"

push helpers.runTest "parser : Relief reste une chaine (base 17), Terrain/Graine lisibles", ->
  texte = '[Jeu "traversal"]\n[Terrain "Alpin"]\n[Graine "0007"]\n[Relief "' .. RELIEF .. '"]\nCoups \n'
  p = Partie.parser texte
  helpers.assertTrue p ~= nil
  helpers.assertEqual p.config.terrain, "Alpin", "terrain textuel"
  helpers.assertEqual p.config.graine, 7, "graine numerique"
  helpers.assertEqual p.config.relief, RELIEF, "relief inchange"
  helpers.assertTrue type(p.config.relief) == "string", "le relief est une chaine, jamais un nombre"

push helpers.runTest "parser : relief qui ressemble a un nombre reste une chaine", ->
  -- 100 caracteres '0'/'1' : tonumber en ferait un nombre enorme.
  zers = string.rep "0101", 25
  p = Partie.parser '[Jeu "traversal"]\n[Relief "' .. zers .. '"]\nCoups \n'
  helpers.assertEqual p.config.relief, zers, "relief conserve tel quel"
  helpers.assertTrue type(p.config.relief) == "string", "toujours une chaine"

-- ==========================================================================
-- Komi de la partie de Go : meme schema que [Taille], ecrit seulement s'il
-- existe (le komi appartient a la partie, pas au reglage courant).
-- ==========================================================================

push helpers.runTest "serialiser : Komi absent -> aucune ligne en trop", ->
  texte = Partie.serialiser ECHECS
  helpers.assertEqual texte\find("[Komi ", 1, true), nil, "pas de ligne Komi : #{texte}"

push helpers.runTest "aller-retour : Komi d'une partie de Go conserve", ->
  p = Partie.nouvelle {
    jeu: "go"
    config: {taille: 9, komi: 6.5}
    coups: {"d4"}
  }
  texte = Partie.serialiser p
  helpers.assertTrue texte\find('[Komi "6.5"]', 1, true) ~= nil,
    "ligne Komi ecrite (#{texte})"
  q = Partie.parser texte
  helpers.assertTrue q ~= nil
  helpers.assertEqual q.config.komi, 6.5, "komi relu comme nombre"
  helpers.assertEqual q.config.taille, 9, "taille toujours relue"
  helpers.assertEqual Partie.serialiser(q), texte, "aller-retour stable"

-- ==========================================================================
-- Origine des pyramides de la Rithmomachie : memes regles que [Taille] /
-- [Relief], ecrites seulement si le jeu les publie (config_archive).
-- ==========================================================================

ORIGINE1 = "R16+T25+T36+C49+C64"
ORIGINE2 = "R1+R4+T9+T16+C25+C36"

push helpers.runTest "serialiser : Origine1/Origine2 absentes -> aucune ligne en trop", ->
  texte = Partie.serialiser ECHECS
  helpers.assertEqual texte\find("[Origine1 ", 1, true), nil, "pas de ligne Origine1"
  helpers.assertEqual texte\find("[Origine2 ", 1, true), nil, "pas de ligne Origine2"

push helpers.runTest "aller-retour : Origine1/Origine2 preservees", ->
  p = Partie.nouvelle {
    jeu: "rithmomachia"
    config: {machine: false, joueur: 1, niveau: 5, origine1: ORIGINE1, origine2: ORIGINE2}
    coups: {"h15h14"}
  }
  texte = Partie.serialiser p
  helpers.assertTrue texte\find("[Origine1 \"#{ORIGINE1}\"]", 1, true) ~= nil,
    "ligne Origine1 ecrite (#{texte})"
  helpers.assertTrue texte\find("[Origine2 \"#{ORIGINE2}\"]", 1, true) ~= nil,
    "ligne Origine2 ecrite (#{texte})"
  q = Partie.parser texte
  helpers.assertTrue q ~= nil
  helpers.assertEqual q.config.origine1, ORIGINE1, "origine du camp B relue comme chaine"
  helpers.assertEqual q.config.origine2, ORIGINE2, "origine du camp N relue comme chaine"
  helpers.assertEqual Partie.serialiser(q), texte, "aller-retour stable"

push helpers.runTest "parser : en-tetes Origine absents -> config inchangee", ->
  q = Partie.parser '[Jeu "rithmomachia"]\nCoups \n'
  helpers.assertTrue q ~= nil
  helpers.assertEqual q.config.origine1, nil, "pas d'origine B dans une archive ancienne"
  helpers.assertEqual q.config.origine2, nil, "pas d'origine N dans une archive ancienne"

os.exit 1 if not helpers.report results
print "All tests passed"
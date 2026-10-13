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

os.exit 1 if not helpers.report results
print "All tests passed"
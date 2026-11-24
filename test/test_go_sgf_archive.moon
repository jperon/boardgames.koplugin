-- test/test_go_sgf_archive.moon
-- Lot 5 : branchement du Go aux fonctions communes de l'archive.
--   - `def.formats_echange` publie le format SGF ;
--   - aller-retour export -> import en 9x9 et 13x13, coups et PASSAGES ;
--   - la partie en cours n'est jamais modifiee (ni par un import reussi, ni par
--     un coup illegal refuse) ;
--   - format inconnu -> nil + message lisible.
--
-- Modele : test_journal_othello.moon (contrat du `def`) et test_go_ui.moon pour
-- l'installation des faux KOReader avant le `require` du jeu.

helpers = require "test.helpers"
faux = require "test.faux_koreader"

results = {}
push = (v) -> results[#results + 1] = v

BB = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: ->
    bb = {}
    bb.fill = ->
    bb.getWidth = -> 0
    bb.getHeight = -> 0
    bb.setRotation = ->
    bb.paintRect = ->
    bb.paintCircle = ->
    bb.free = ->
    bb
}
package.loaded["ffi/blitbuffer"] = BB
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/widget/textboxwidget"].setText = ->

Reglages = require("bg_ouverture").Reglages
store = {}
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"

Partie = require "bg_partie"
Sgf = require "bg_sgf"
jeu = require "bg_go"
Go = require "board_games_go"
def = Go.def

-- Une suite de coups LEGALE de la taille demandee (pierre chaque coup, camps
-- alternes) : les noms viennent du moteur lui-meme, on ne les invente pas.
suite = (taille, n) ->
  jeu\commencer taille
  noms = {}
  for _ = 1, n
    trouve = false
    for essai = 1, taille
      for y = 1, taille
        break if trouve
        if jeu\verifier_coup essai, y
          noms[#noms + 1] = jeu\nom_case essai, y
          jeu\placer essai, y
          trouve = true
  jeu\commencer taille
  noms

-- Suite avec un passage au milieu (deux coups, un passage, deux coups) :
-- le passage change de camp sans pierre.
suite_avec_passage = (taille) ->
  jeu\commencer taille
  noms = {}
  for _, case in ipairs {{2, 2}, {3, 3}, {2, 3}, {3, 2}}
    noms[#noms + 1] = jeu\nom_case case[1], case[2]
    jeu\placer case[1], case[2]
  noms[#noms + 1] = "pass"
  jeu\passer!
  for _, case in ipairs {{4, 4}, {5, 5}}
    noms[#noms + 1] = jeu\nom_case case[1], case[2]
    jeu\placer case[1], case[2]
  jeu\commencer taille
  noms

-- --------------------------------------------------------------------------
-- Contrat du format
-- --------------------------------------------------------------------------

push helpers.runTest "go : formats_echange publie le SGF", ->
  fmts = def.formats_echange!
  helpers.assertTrue type(fmts) == "table", "liste de formats"
  helpers.assertEqual #fmts, 1, "un seul format d'echange"
  helpers.assertEqual fmts[1].id, "sgf", "identifiant du format"
  helpers.assertEqual fmts[1].extension, "sgf", "extension du fichier"
  helpers.assertTrue type(fmts[1].libelle) == "string" and #fmts[1].libelle > 0, "libelle"

push helpers.runTest "go : format inconnu -> nil et message", ->
  jeu\commencer 9
  texte, err = def.convertir_export "fen", Partie.nouvelle {jeu: "go", coups: {"e5"}}
  helpers.assertEqual texte, nil, "export refuse"
  helpers.assertTrue type(err) == "string" and #err > 0, "message d'export"
  partie, err = def.convertir_import "fen", "(;GM[1]SZ[9];B[ee])"
  helpers.assertEqual partie, nil, "import refuse"
  helpers.assertTrue type(err) == "string" and #err > 0, "message d'import"
  helpers.assertTrue def.convertir_export("xxx", nil) == nil, "meme format inconnu"

-- --------------------------------------------------------------------------
-- Aller-retour export -> import
-- --------------------------------------------------------------------------

push helpers.runTest "go : aller-retour SGF en 9x9 (coups et passage)", ->
  noms = suite_avec_passage 9
  jeu\rejouer noms
  p = Partie.nouvelle {
    jeu: "go"
    coups: [c for c in *jeu\coups!]
    resultat: "*"
    blancs: "Humain"
    noirs: "Machine"
  }
  texte, err = def.convertir_export "sgf", p
  helpers.assertTrue type(texte) == "string", "texte SGF produit"
  helpers.assertTrue texte\find("SZ[9]", 1, true) ~= nil, "taille 9 dans l'en-tete"
  helpers.assertTrue texte\find("B[]", 1, true) ~= nil, "le passage s'ecrit B[]"
  q, err = def.convertir_import "sgf", texte
  helpers.assertTrue q ~= nil, "import reussi (#{tostring err})"
  helpers.assertEqual q.jeu, "go"
  helpers.assertEqual table.concat(q.coups, ","), table.concat(jeu\coups!, ","), "journal identique"
  helpers.assertEqual q.config.taille, 9, "config.taille"
  helpers.assertEqual q.blancs, "Humain", "PW reprend partie.blancs (camp blanc reel)"
  helpers.assertEqual q.noirs, "Machine", "PB reprend partie.noirs"
  helpers.assertEqual q.resultat, "*", "partie non terminee -> « * »"

push helpers.runTest "go : aller-retour SGF en 13x13", ->
  noms = suite 13, 6
  p = Partie.nouvelle {jeu: "go", coups: noms, resultat: "1-0", blancs: "Humain", noirs: "Humain"}
  texte, err = def.convertir_export "sgf", p
  helpers.assertTrue type(texte) == "string", "texte SGF 13 (#{tostring err})"
  helpers.assertTrue texte\find("SZ[13]", 1, true) ~= nil, "taille 13"
  helpers.assertTrue texte\find("RE[B+]", 1, true) ~= nil, "resultat 1-0 -> RE[B+]"
  q = def.convertir_import "sgf", texte
  helpers.assertTrue q ~= nil
  helpers.assertEqual q.config.taille, 13, "config.taille = 13"
  helpers.assertEqual table.concat(q.coups, ","), table.concat(noms, ","), "journal identique en 13x13"
  helpers.assertEqual q.resultat, "1-0", "resultat conserve"

push helpers.runTest "go : aller-retour SGF avec KM[6.5] et RE[W+R]", ->
  noms = suite 9, 4
  p = Partie.nouvelle {
    jeu: "go"
    coups: noms
    resultat: "0-1"
    noirs: "Humain"
    blancs: "Humain"
    config: {taille: 9, komi: 6.5}
  }
  texte, err = def.convertir_export "sgf", p
  helpers.assertTrue type(texte) == "string", "export SGF (#{tostring err})"
  helpers.assertTrue texte\find("KM[6.5]", 1, true) ~= nil, "KM[6.5] ecrit (#{texte})"
  helpers.assertTrue texte\find("RE[W+]", 1, true) ~= nil, "resultat 0-1 -> RE[W+] (#{texte})"
  -- Le fichier recu peut porter une METHODE de victoire : seul le prefixe
  -- W+ compte, et le komi KM[6.5] doit suivre la partie importee.
  entree = texte\gsub "RE%[W%+]", "RE[W+R]"
  q, err = def.convertir_import "sgf", entree
  helpers.assertTrue q ~= nil, "import RE[W+R] reussi (#{tostring err})"
  helpers.assertEqual q.config.komi, 6.5, "KM[6.5] conserve dans la partie importee"
  helpers.assertEqual q.resultat, "0-1", "RE[W+R] = victoire des blancs"
  sortie = def.convertir_export "sgf", q
  helpers.assertTrue sortie\find("KM[6.5]", 1, true) ~= nil, "KM[6.5] reecrit a l'export (#{sortie})"
  helpers.assertTrue sortie\find("RE[W+]", 1, true) ~= nil, "RE[W+] reecrit a l'export (#{sortie})"

push helpers.runTest "go : le komi importe resiste au reglage (export et resultat)", ->
  -- Une partie importee avec KM[6.5] est rejouee : son komi est celui de la
  -- partie, pas celui du reglage. On la met en fin de partie sur une position
  -- a UN point d'ecart (13 points noirs contre 6 + komi) : 6,5 donne la
  -- victoire aux noirs, 7,5 aux blancs.
  noms = suite 9, 4
  texte = def.convertir_export "sgf", Partie.nouvelle {
    jeu: "go"
    coups: noms
    config: {taille: 9, komi: 6.5}
    resultat: "*"
  }
  q = def.convertir_import "sgf", texte
  helpers.assertTrue q ~= nil, "import reussi"
  helpers.assertTrue def.rejouer(q.coups, q.config), "reprise de la partie importee"
  helpers.assertEqual def.config_archive!.komi, 6.5, "la partie porte son komi"
  -- On remplace le plateau rejoue par une position de test bien precise.
  for y = 1, 9
    for x = 1, 9
      jeu.plateau[y][x] = 0
  for {x, y, camp} in *{
    {1, 2, 1}, {1, 3, 1}, {2, 1, 1}, {3, 1, 1}, {2, 4, 1}, {3, 4, 1}, {4, 2, 1}, {4, 3, 1}
    {6, 6, 2}, {6, 7, 2}, {7, 6, 2}, {7, 7, 2}, {6, 8, 2}, {8, 6, 2}
  }
    jeu.plateau[y][x] = camp
  jeu\passer!
  jeu\passer!
  helpers.assertEqual def.resultat_partie!, "1-0", "13 contre 12,5 : les noirs gagnent"
  avant = Go.komi_courant!
  ok, err = pcall ->
    Go.poser_komi 7.5
    helpers.assertEqual Go.komi_courant!, 7.5, "le reglage a bien change"
    helpers.assertEqual def.config_archive!.komi, 6.5, "la partie garde 6,5"
    helpers.assertEqual def.resultat_partie!, "1-0", "le resultat garde 6,5"
    apres = def.convertir_export "sgf", q
    helpers.assertTrue apres\find("KM[6.5]", 1, true) ~= nil,
      "l'export garde KM[6.5] malgre le reglage (#{apres})"
  Go.poser_komi avant
  error err unless ok

push helpers.runTest "go : un 13x13 importe ne joue PAS sur le goban courant", ->
  noms = suite 13, 4
  texte = def.convertir_export "sgf", Partie.nouvelle {jeu: "go", coups: noms, config: {taille: 13}}
  jeu\commencer 9
  jeu\rejouer {"e5", "f6"}
  aide = jeu\exporter!
  q = def.convertir_import "sgf", texte
  helpers.assertTrue q ~= nil, "import 13x13 accepte depuis une partie 9x9"
  helpers.assertEqual q.config.taille, 13
  helpers.assertEqual jeu\exporter!, aide, "le goban 9x9 est intact"
  helpers.assertEqual jeu.taille, 9, "la taille courante n'a pas change"
  helpers.assertEqual table.concat(jeu\coups!, ","), "e5,f6", "journal courant intact"

push helpers.runTest "go : config.taille de l'export prime sur le goban courant", ->
  noms = suite 13, 3
  jeu\commencer 9
  p = Partie.nouvelle {jeu: "go", coups: noms, config: {taille: 13}}
  texte = def.convertir_export "sgf", p
  helpers.assertTrue texte\find("SZ[13]", 1, true) ~= nil, "SZ[13] attendu"
  -- Sans config.taille, c'est le goban courant qui fait foi.
  jeu\commencer 19
  texte2 = def.convertir_export "sgf", Partie.nouvelle {jeu: "go", coups: suite 19, 3}
  helpers.assertTrue texte2\find("SZ[19]", 1, true) ~= nil, "SZ[19] : goban courant"

-- --------------------------------------------------------------------------
-- Refus : coup illegal, partie en cours intacte
-- --------------------------------------------------------------------------

push helpers.runTest "go : coup illegal refuse, partie en cours intacte", ->
  jeu\commencer 9
  jeu\rejouer {"e5", "f6"}
  aide = jeu\exporter!
  -- Suicide : le blanc rejoue a9, dont les deux seuls voisins (b9 et a8) sont
  -- noirs — un groupe sans liberte, interdit par la regle chinoise.
  q, err = def.convertir_import "sgf", "(;GM[1]FF[4]SZ[9];B[aa];W[ab];B[ba];W[aa])"
  helpers.assertEqual q, nil, "partie refusee"
  helpers.assertTrue type(err) == "string" and #err > 0, "message d'erreur"
  helpers.assertEqual jeu\exporter!, aide, "partie en cours intacte apres le refus"
  helpers.assertEqual table.concat(jeu\coups!, ","), "e5,f6"
  -- Coup sur une case occupee : meme refus, meme restauration.
  q, err = def.convertir_import "sgf", "(;GM[1]FF[4]SZ[9];B[ee];W[fe];B[ee])"
  helpers.assertEqual q, nil, "case occupee refusee"
  helpers.assertEqual jeu\exporter!, aide, "partie en cours intacte"

push helpers.runTest "go : un import reussi ne touche pas la partie en cours", ->
  noms = suite 9, 4
  jeu\commencer 9
  jeu\rejouer {"c3", "d4"}
  aide = jeu\exporter!
  q = def.convertir_import "sgf", def.convertir_export("sgf", Partie.nouvelle {jeu: "go", coups: noms})
  helpers.assertTrue q ~= nil
  helpers.assertEqual jeu\exporter!, aide, "partie en cours intacte"
  helpers.assertEqual jeu.taille, 9

push helpers.runTest "go : texte SGF illisible -> nil et message", ->
  jeu\commencer 9
  aide = jeu\exporter!
  for _, texte in ipairs {"", "pas du sgf", "(;GM[2]SZ[9];B[ee])", "(;GM[1]SZ[7];B[dd])", "(;GM[1]SZ[9];AB[aa];B[ee])"}
    q, err = def.convertir_import "sgf", texte
    helpers.assertEqual q, nil, "refuse : #{tostring texte}"
    helpers.assertTrue type(err) == "string" and #err > 0, "message pour #{tostring texte}"
  helpers.assertEqual jeu\exporter!, aide, "partie en cours intacte"

-- --------------------------------------------------------------------------
-- Crochet d'analyse : un coup du moteur rendu dans le format du journal
-- --------------------------------------------------------------------------

push helpers.runTest "go : coup_vers_brut rend un nom rejouable par jeu\\case", ->
  AiGo = require "ai_go"
  jeu\commencer 9
  position = def.position_ia!
  for coup in *{1, 5, 9, 40, 81}
    nom = def.coup_vers_brut coup, position
    helpers.assertTrue type(nom) == "string" and #nom > 1, "nom pour le coup #{coup}"
    x, y = jeu\case nom
    helpers.assertTrue x ~= nil, "#{nom} est un nom de case ({=nom})"
    helpers.assertEqual x + (y - 1) * 9, coup, "#{nom} redonne le coup #{coup}"
  helpers.assertEqual (def.coup_vers_brut 0, position), "pass", "le coup 0 est un passage"
  helpers.assertEqual (def.coup_vers_brut 0), "pass", "appel en fonction simple (def)"
  -- Aller-retour sur TOUTE la surface 9x9 : nom_case / case.
  for x = 1, 9
    for y = 1, 9
      helpers.assertEqual (def.coup_vers_brut (y - 1) * 9 + x, position), jeu\nom_case(x, y), "(#{x},#{y})"

push helpers.runTest "go : coup_vers_brut suit la taille du goban", ->
  jeu\commencer 13
  position = def.position_ia!
  helpers.assertEqual (def.coup_vers_brut 1, position), "a13"
  jeu\commencer 19
  position = def.position_ia!
  helpers.assertEqual (def.coup_vers_brut 1, position), "a19"
  helpers.assertEqual (def.coup_vers_brut 9, position), "j19", "colonne 9 = « j », sans « i »"

os.exit 1 if not helpers.report results
print "All tests passed"
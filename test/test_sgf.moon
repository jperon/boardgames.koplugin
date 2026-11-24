-- test/test_sgf.moon
-- Format d'echange SGF (FF[4]) du Go : conversions de coordonnées entre la
-- notation locale (colonnes a..t SANS la lettre 'i', rangee 1 EN BAS) et la
-- notation SGF (deux lettres, rangee a depuis le HAUT), export avec en-tetes
-- et resultat, import tolerant (espaces, casse, commentaires, variations :
-- ligne principale seulement), et refus des parties a handicap, des tailles
-- de goban hors 9/13/19 et des coordonnees hors goban.
helpers = require "test.helpers"
import concat from table

Sgf = require "bg_sgf"

results = {}
push = (v) -> results[#results + 1] = v

contient = (s, motif) -> string.find(s, motif, 1, true) ~= nil

partie = (coups, extra={}) ->
  t = {coups: coups, taille: 9}
  for k, v in pairs extra
    t[k] = v
  t

-- --------------------------------------------------------------------------
-- Conversions de coordonnées
-- --------------------------------------------------------------------------

push helpers.runTest "conversion : 9x9 (cas de reference)", ->
  helpers.assertEqual "ee", Sgf.vers_sgf("e5", 9), "centre e5 -> ee"
  helpers.assertEqual "aa", Sgf.vers_sgf("a9", 9), "coin haut-gauche a9 -> aa"
  helpers.assertEqual "ii", Sgf.vers_sgf("j1", 9), "coin bas-droit j1 -> ii"
  helpers.assertEqual "e5", Sgf.depuis_sgf("ee", 9), "ee -> e5"
  helpers.assertEqual "a9", Sgf.depuis_sgf("aa", 9), "aa -> a9"
  helpers.assertEqual "j1", Sgf.depuis_sgf("ii", 9), "ii -> j1"

push helpers.runTest "conversion : la colonne apres 'h' saute la lettre 'i'", ->
  -- Chez nous la colonne 9 est « j » (le « i » est saute) ; en SGF elle vaut
  -- l'index 9, écrit « i ».
  helpers.assertEqual "is", Sgf.vers_sgf("j1", 19), "j1 (19) -> is"
  helpers.assertEqual "sa", Sgf.vers_sgf("t19", 19), "t19 (19) -> sa (haut-droit)"
  helpers.assertEqual "aa", Sgf.vers_sgf("a19", 19), "a19 (19) -> aa"
  helpers.assertEqual "ss", Sgf.vers_sgf("t1", 19), "t1 (19) -> ss (bas-droit)"
  helpers.assertEqual "t19", Sgf.depuis_sgf("sa", 19), "sa -> t19"
  helpers.assertEqual "t1", Sgf.depuis_sgf("ss", 19), "ss -> t1"
  helpers.assertEqual "j11", Sgf.depuis_sgf("ii", 19), "ii (19) -> j11"
  helpers.assertEqual "k10", Sgf.depuis_sgf("jj", 19), "colonne SGF 10 -> notre k"
  helpers.assertEqual "j1", Sgf.depuis_sgf("ii", 9), "ii (9) -> j1 : notre lettre « i » n existe pas"

push helpers.runTest "conversion : 13x13", ->
  helpers.assertEqual "eg", Sgf.vers_sgf("e7", 13), "centre e7 -> eg"
  helpers.assertEqual "aa", Sgf.vers_sgf("a13", 13), "coin haut-gauche"
  helpers.assertEqual "lm", Sgf.vers_sgf("m1", 13), "coin bas-droit"
  helpers.assertEqual "m1", Sgf.depuis_sgf("lm", 13), "lm -> m1"
  helpers.assertEqual "a13", Sgf.depuis_sgf("aa", 13), "aa -> a13"
  helpers.assertEqual "e7", Sgf.depuis_sgf("eg", 13), "eg -> e7"

push helpers.runTest "conversion : aller-retour sur toute la surface 9x9", ->
  for r = 1, 9
    for c = 1, 9
      nom = Sgf.nom_case c, r, 9
      sgf = Sgf.vers_sgf nom, 9
      helpers.assertTrue sgf, "#{nom} exportable"
      helpers.assertEqual nom, Sgf.depuis_sgf(sgf, 9), "aller-retour #{nom} -> #{sgf}"

push helpers.runTest "conversion : une passe", ->
  helpers.assertEqual "", Sgf.vers_sgf("pass", 9), "pass -> valeur vide"
  helpers.assertEqual "pass", Sgf.depuis_sgf("", 9), "valeur vide -> pass"
  -- Tolerance FF[3] : « tt » vaut une passe sur un goban de 19 au plus.
  helpers.assertEqual "pass", Sgf.depuis_sgf("tt", 19), "tt -> pass sur 19"
  helpers.assertEqual "pass", Sgf.depuis_sgf("tt", 9), "tt vaut aussi une passe sur 9"

push helpers.runTest "conversion : noms et coordonnees invalides", ->
  helpers.assertEqual nil, Sgf.vers_sgf("z9", 9), "colonne inexistante"
  helpers.assertEqual nil, Sgf.vers_sgf("i5", 9), "la lettre « i » n'existe pas chez nous"
  helpers.assertEqual nil, Sgf.vers_sgf("e0", 9), "rangee nulle"
  helpers.assertEqual nil, Sgf.vers_sgf("k9", 9), "colonne 10 (« k ») hors goban 9"
  helpers.assertEqual nil, Sgf.depuis_sgf("zz", 9), "coordonnee hors goban"
  helpers.assertEqual nil, Sgf.depuis_sgf("d", 9), "coordonnee trop courte"

-- --------------------------------------------------------------------------
-- Export
-- --------------------------------------------------------------------------

push helpers.runTest "export : partie courte, en-tetes et resultat", ->
  p = {coups: {"d4", "pass"}, taille: 9, komi: 7.5, resultat: "1-0",
       noir: "Humain", blanc: "Machine (niveau 5)"}
  texte, err = Sgf.exporter p
  helpers.assertTrue texte, "export valide (#{err})"
  helpers.assertEqual "(;GM[1]FF[4]CA[UTF-8]SZ[9]KM[7.5]RU[Chinese]PB[Humain]" ..
                       "PW[Machine (niveau 5)]RE[B+];B[df];W[])", texte, "texte SGF exact"

push helpers.runTest "export : les noirs jouent en premier, la passe est vide", ->
  texte = Sgf.exporter partie {"e5", "e4", "pass", "d5", "pass", "pass"}
  helpers.assertEqual "(;GM[1]FF[4]CA[UTF-8]SZ[9]RU[Chinese];B[ee];W[ef];B[];W[de];B[];W[])",
    texte, "alternance noir/blanc et passes vides"

push helpers.runTest "export : resultats", ->
  cas = {"1-0", "B+", "0-1", "W+", "1/2-1/2", "0", "*", false, "", false}
  for i = 1, #cas, 2
    resultat, attendu = cas[i], cas[i + 1]
    texte = Sgf.exporter {coups: {"e5"}, taille: 9, resultat: resultat}
    if attendu
      helpers.assertTrue contient(texte, "RE[#{attendu}]"), "RE pour #{resultat} (#{texte})"
    else
      helpers.assertFalse contient(texte, "RE["), "pas de RE pour #{resultat} (#{texte})"
  texte = Sgf.exporter partie {"e5"}
  helpers.assertFalse contient(texte, "RE["), "pas de RE sans resultat"

push helpers.runTest "export : komi entier ou absent", ->
  texte = Sgf.exporter {coups: {"e5"}, taille: 9, komi: 6}
  helpers.assertTrue contient(texte, "KM[6]"), "KM[6] : entier sans decimale (#{texte})"
  texte = Sgf.exporter partie {"e5"}
  helpers.assertFalse contient(texte, "KM["), "pas de KM sans komi"

push helpers.runTest "export : valeurs echappees", ->
  texte = Sgf.exporter {coups: {"e5"}, taille: 9, noir: "a]b", blanc: "c\\d"}
  helpers.assertTrue contient(texte, "PB[a\\]b]"), "crochet echappe (#{texte})"
  helpers.assertTrue contient(texte, "PW[c\\\\d]"), "antislash echappe (#{texte})"

push helpers.runTest "export : erreurs lisibles", ->
  texte, err = Sgf.exporter nil
  helpers.assertFalse texte, "partie absente refusee"
  helpers.assertTrue type(err) == "string" and #err > 0, "erreur textuelle"
  texte, err = Sgf.exporter {taille: 9, coups: {"z9"}}
  helpers.assertFalse texte, "case invalide refusee"
  helpers.assertTrue contient(err, "z9"), "case citee dans l'erreur (#{err})"
  texte, err = Sgf.exporter {taille: 11, coups: {}}
  helpers.assertFalse texte, "taille hors 9/13/19 refusee"
  helpers.assertTrue type(err) == "string" and #err > 0, "erreur textuelle (taille)"

-- --------------------------------------------------------------------------
-- Import
-- --------------------------------------------------------------------------

push helpers.runTest "import : le texte exporte", ->
  p = {coups: {"d4", "pass"}, taille: 9, komi: 7.5, resultat: "1-0",
       noir: "Humain", blanc: "Machine (niveau 5)"}
  texte = Sgf.exporter p
  r, err = Sgf.importer texte
  helpers.assertTrue r, "import valide (#{err})"
  helpers.assertEqual "d4 pass", concat(r.coups, " "), "coups rendus"
  helpers.assertEqual 9, r.taille, "taille"
  helpers.assertEqual 7.5, r.komi, "komi"
  helpers.assertEqual "1-0", r.resultat, "resultat"
  helpers.assertEqual "Humain", r.noir, "noir"
  helpers.assertEqual "Machine (niveau 5)", r.blanc, "blanc"

push helpers.runTest "import : tolerances de mise en forme", ->
  r, err = Sgf.importer "( ; GM[1] FF[4]\n SZ[13] KM[6.5]\n ; B[EE]\n ; W[dd] ; B[] )"
  helpers.assertTrue r, "import valide (#{err})"
  helpers.assertEqual "e9 d10 pass", concat(r.coups, " "), "coups lus (#{err})"
  helpers.assertEqual 13, r.taille, "taille 13"
  helpers.assertEqual 6.5, r.komi, "komi 6.5"

push helpers.runTest "import : proprietes et commentaires ignores", ->
  r, err = Sgf.importer "(;GM[1]FF[4]SZ[9]AN[Une \\] partie]C[debut]PB[A]PW[B]" ..
                         ";C[un \\] ici]B[dd];B[ee]C[note];W[])"
  helpers.assertTrue r, "import valide (#{err})"
  helpers.assertEqual "d6 e5 pass", concat(r.coups, " "), "coups (#{err})"
  helpers.assertEqual "A", r.noir, "PB lu malgre le commentaire"

push helpers.runTest "import : variations -> ligne principale", ->
  r, err = Sgf.importer "(;GM[1]SZ[9];B[dd](;W[cc];B[ee](;W[ff]))(;W[aa]);W[ee])"
  helpers.assertTrue r, "import valide (#{err})"
  helpers.assertEqual "d6 e5", concat(r.coups, " "), "ligne principale seule (#{err})"

push helpers.runTest "import : resultats lus", ->
  -- RE[B+…] / RE[W+…] : le SGF precise la METHODE de victoire (R = abandon,
  -- 3.5 = marge, T = temps, Resign…) ; seul le PREFIXE compte pour nous.
  -- « 0 » / « Draw » / « Jigo » sont des nulles ; « ? » / « Void » / absent
  -- sont un resultat INCONNU (« * »), pas une nulle.
  cas = {"RE[B+]", "1-0", "RE[B+R]", "1-0", "RE[B+3.5]", "1-0", "RE[B+T]", "1-0",
         "RE[W+]", "0-1", "RE[W+R]", "0-1", "RE[W+Resign]", "0-1", "RE[W+3.5]", "0-1",
         "RE[0]", "1/2-1/2", "RE[Draw]", "1/2-1/2", "RE[Jigo]", "1/2-1/2",
         "RE[?]", "*", "RE[Void]", "*", "", "*"}
  for i = 1, #cas, 2
    re, attendu = cas[i], cas[i + 1]
    r, err = Sgf.importer "(;GM[1]SZ[9]#{re};B[dd])"
    helpers.assertTrue r, "import RE[#{re}] (#{err})"
    helpers.assertEqual attendu, r.resultat, "RE[#{re}] -> #{attendu}"

push helpers.runTest "import : SZ absent -> 19, SZ invalide refuse", ->
  r, err = Sgf.importer "(;GM[1];B[dd])"
  helpers.assertTrue r, "import sans SZ (#{err})"
  helpers.assertEqual 19, r.taille, "taille par defaut 19"
  tailles = {"11", "5", "19:13", "0", "abc"}
  for sz in *tailles
    r, err = Sgf.importer "(;GM[1]SZ[#{sz}];B[dd])"
    helpers.assertFalse r, "SZ[#{sz}] refuse"
    helpers.assertTrue type(err) == "string" and #err > 0, "erreur textuelle pour SZ[#{sz}]"

push helpers.runTest "import : handicap refuse", ->
  props = {"AB[dd]", "AW[ee]", "AE[aa][bb]"}
  for prop in *props
    r, err = Sgf.importer "(;GM[1]SZ[9]#{prop};B[dd])"
    helpers.assertFalse r, "#{prop} refuse"
    helpers.assertTrue contient(err, "handicap"), "handicap cite pour #{prop} (#{err})"
  r, err = Sgf.importer "(;GM[1]SZ[9]HA[3];B[dd])"
  helpers.assertFalse r, "HA[3] refuse"
  helpers.assertTrue contient(err, "handicap"), "handicap cite pour HA[3] (#{err})"
  r, err = Sgf.importer "(;GM[1]SZ[9]HA[1];B[dd])"
  helpers.assertTrue r, "HA[1] accepte (partie sans pierres de handicap) (#{err})"

push helpers.runTest "import : jeu autre que le go refuse", ->
  r, err = Sgf.importer "(;GM[2]SZ[9];B[dd])"
  helpers.assertFalse r, "GM[2] refuse"
  helpers.assertTrue type(err) == "string" and #err > 0, "erreur textuelle (#{err})"

push helpers.runTest "import : coordonnee hors goban refusee", ->
  r, err = Sgf.importer "(;GM[1]SZ[9];B[dd];W[zz])"
  helpers.assertFalse r, "coordonnee hors goban refusee"
  helpers.assertTrue type(err) == "string" and #err > 0, "erreur textuelle (#{err})"
  r, err = Sgf.importer "(;GM[1]SZ[9];B[dd];W[jj])"
  helpers.assertFalse r, "colonne hors goban 9 refusee"

push helpers.runTest "import : texte vide ou illisible -> erreur, jamais d'exception", ->
  textes = {"", "   ", "pas du sgf", "(;GM[1]SZ[9];B[dd)", "(;GM[1]SZ[9];B[dd]X[", "()"}
  for t in *textes
    r, err = Sgf.importer t
    helpers.assertFalse r, "refuse : #{t}"
    helpers.assertTrue type(err) == "string", "erreur textuelle : #{t}"
    helpers.assertTrue #err > 0, "erreur non vide : #{t}"
  valeurs = {false, 42}
  for valeur in *valeurs
    r, err = Sgf.importer valeur
    helpers.assertFalse r, "refuse : #{tostring valeur}"
    helpers.assertTrue type(err) == "string", "erreur textuelle : #{tostring valeur}"

push helpers.runTest "import : deux coups de la meme couleur d'affilee acceptes", ->
  r, err = Sgf.importer "(;GM[1]SZ[9];B[dd];B[ee];W[cc])"
  helpers.assertTrue r, "la legitimite n'est pas verifiee ici (#{err})"
  helpers.assertEqual "d6 e5 c7", concat(r.coups, " "), "coups acceptes tels quels"

-- --------------------------------------------------------------------------
-- Aller-retour
-- --------------------------------------------------------------------------

push helpers.runTest "aller-retour : KM[6.5] et RE[W+R]", ->
  -- Le komi et le resultat font partie de la partie : un RE[W+R] est une
  -- victoire des blancs et doit rester lisible apres un nouvel export.
  r, err = Sgf.importer "(;GM[1]FF[4]SZ[9]KM[6.5]RU[Chinese]RE[W+R];B[df];W[])"
  helpers.assertTrue r, "import KM[6.5] RE[W+R] (#{err})"
  helpers.assertEqual 6.5, r.komi, "KM[6.5] lu"
  helpers.assertEqual "0-1", r.resultat, "RE[W+R] = victoire des blancs"
  texte = Sgf.exporter {coups: r.coups, taille: r.taille, komi: r.komi, resultat: r.resultat}
  helpers.assertTrue contient(texte, "KM[6.5]"), "KM[6.5] reecrit tel quel (#{texte})"
  helpers.assertTrue contient(texte, "RE[W+]"), "RE[W+R] reecrit en RE[W+] (#{texte})"

push helpers.runTest "aller-retour : export puis import", ->
  tailles = {9, 13, 19}
  for taille in *tailles
    coups = {}
    for i = 1, 40
      coups[#coups + 1] = Sgf.nom_case 1 + (i * 5) % taille, 1 + (i * 3) % taille, taille
    coups[3], coups[4] = "pass", "pass"
    p = {coups: coups, taille: taille, komi: 7.5, resultat: "1/2-1/2",
         noir: "Humain", blanc: "Machine"}
    texte, err = Sgf.exporter p
    helpers.assertTrue texte, "export #{taille} (#{err})"
    r, err = Sgf.importer texte
    helpers.assertTrue r, "import #{taille} (#{err})\n#{texte}"
    helpers.assertEqual concat(coups, " "), concat(r.coups, " "), "aller-retour #{taille}"
    helpers.assertEqual taille, r.taille, "taille #{taille}"
    helpers.assertEqual 7.5, r.komi, "komi #{taille}"
    helpers.assertEqual "1/2-1/2", r.resultat, "resultat #{taille}"
    helpers.assertEqual "Humain", r.noir, "noir #{taille}"
    helpers.assertEqual "Machine", r.blanc, "blanc #{taille}"

os.exit 1 if not helpers.report results
print "All tests passed"
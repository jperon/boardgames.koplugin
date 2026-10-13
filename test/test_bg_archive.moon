-- test/test_bg_archive.moon
-- Tests purs de bg_archive : dossier d'archives, nom horodaté unique,
-- écriture, liste triée du plus récent au plus ancien, fichier illisible
-- signalé sans plantage, suppression.
helpers = require "test.helpers"
import concat from table
Partie = require "bg_partie"
Archive = require "bg_archive"

results = {}
push = (v) -> results[#results + 1] = v

-- helpers.assertEqual compare les tables par identité : on compare les listes
-- coup par coup (et leur taille).
meme_liste = (a, b, msg) ->
  helpers.assertEqual #a, #b, "#{tostring msg or "liste"} : #{#a} elements contre #{#b}"
  for i = 1, #b
    helpers.assertEqual a[i], b[i], "#{tostring msg or "liste"} : element #{i}"
  true

BASE = "./tests/tmp/bg_archive"
os.execute "mkdir -p #{BASE}"
os.execute "rm -rf #{BASE}"
Archive.data_dir = BASE

-- Une partie d'échecs écrite à la main (ouverture italienne + mat du berger).
partie_echecs = ->
  Partie.nouvelle {
    jeu: "echecs"
    date: "20261013-142501"
    blancs: "Humain"
    noirs: "Machine (niveau 5)"
    resultat: "1-0"
    config: {machine: true, joueur: 1, niveau: 5}
    coups: {"e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"}
  }

-- Horloge injectée et pilotable : chaque test fixe SECONDE (et, pour les
-- collisions, LAISSE l'horloge immobile).
SECONDE = {sec: 1}
Archive.maintenant = ->
  {year: 2026, month: 10, day: 13, hour: 14, min: 25, sec: SECONDE.sec, isdst: false}
avancer = (n) ->
  SECONDE.sec = n
  nil

push helpers.runTest "dossier : <data_dir>/bg_parties/<jeu>", ->
  helpers.assertEqual Archive.dossier("echecs"), "#{BASE}/bg_parties/echecs"
  helpers.assertEqual Archive.dossier("othello"), "#{BASE}/bg_parties/othello"

push helpers.runTest "sauver : nom horodate, contenu relisible", ->
  chemin = Archive.sauver partie_echecs!
  helpers.assertTrue type(chemin) == "string", "chemin : #{tostring chemin}"
  attendu = "#{BASE}/bg_parties/echecs/20261013-142501.bgp"
  helpers.assertEqual chemin, attendu
  texte = nil
  if f = io.open chemin, "r"
    texte = f\read "*a"
    f\close!
  p = Partie.parser texte
  helpers.assertTrue p ~= nil, "archive relisible"
  meme_liste p.coups, partie_echecs!.coups, "coups relus"
  helpers.assertEqual p.resultat, "1-0"

push helpers.runTest "sauver : deux parties dans la meme seconde -> deux fichiers", ->
  avancer 2
  a = Archive.sauver partie_echecs!
  b = Archive.sauver partie_echecs!
  helpers.assertNotEqual a, b, "chemins distincts"
  helpers.assertEqual a, "#{BASE}/bg_parties/echecs/20261013-142502.bgp"
  helpers.assertEqual b, "#{BASE}/bg_parties/echecs/20261013-142502-2.bgp"
  c = Archive.sauver partie_echecs!
  helpers.assertEqual c, "#{BASE}/bg_parties/echecs/20261013-142502-3.bgp"
  for chemin in *{a, b, c}
    helpers.assertTrue io.open(chemin, "r") ~= nil, "#{chemin} existe"

push helpers.runTest "sauver : sans nom de jeu -> erreur, rien d'ecrit", ->
  chemin, err = Archive.sauver Partie.nouvelle {blancs: "X"}
  helpers.assertEqual chemin, nil
  helpers.assertTrue (type err == "string") and #err > 0, "erreur lisible : #{tostring err}"

push helpers.runTest "sauver : nom de jeu contenant un separateur de chemin refuse", ->
  chemin, err = Archive.sauver Partie.nouvelle {jeu: "../echecs"}
  helpers.assertEqual chemin, nil
  helpers.assertTrue (type err == "string") and #err > 0, "erreur lisible : #{tostring err}"

push helpers.runTest "lister : trié du plus récent au plus ancien", ->
  liste = Archive.lister "echecs"
  helpers.assertEqual #liste, 4
  noms = {}
  for e in *liste
    noms[#noms + 1] = e.chemin\match "([^/]*)$"
  attendus = {
    "20261013-142502-3.bgp"
    "20261013-142502-2.bgp"
    "20261013-142502.bgp"
    "20261013-142501.bgp"
  }
  helpers.assertEqual concat(noms, " "), concat(attendus, " "), "ordre décroissant"

push helpers.runTest "lister : chaque entrée expose la partie relue", ->
  liste = Archive.lister "echecs"
  for e in *liste
    helpers.assertEqual e.erreur, nil
    helpers.assertEqual e.partie.jeu, "echecs"
    meme_liste e.partie.coups, partie_echecs!.coups, "coups de l'entree"

push helpers.runTest "lister : fichier corrompu -> entrée avec erreur, pas de plantage", ->
  chemin = "#{BASE}/bg_parties/echecs/20261013-142503.bgp"
  if f = io.open chemin, "w"
    f\write "ceci n'est pas une partie\n"
    f\close!
  liste = Archive.lister "echecs"
  helpers.assertEqual #liste, 5
  corrompu = liste[1]
  helpers.assertEqual corrompu.chemin, chemin
  helpers.assertEqual corrompu.partie, nil
  helpers.assertTrue (type corrompu.erreur == "string") and #corrompu.erreur > 0, "erreur : #{tostring corrompu.erreur}"
  -- un fichier vide est illisible lui aussi
  vide = "#{BASE}/bg_parties/echecs/20261013-142504.bgp"
  if f = io.open vide, "w"
    f\close!
  liste = Archive.lister "echecs"
  helpers.assertEqual #liste, 6
  helpers.assertEqual liste[1].partie, nil
  helpers.assertTrue type(liste[1].erreur) == "string"

push helpers.runTest "lister : jeu inconnu -> liste vide", ->
  helpers.assertEqual #Archive.lister("rithmomachie"), 0

push helpers.runTest "lire : chemin valide -> partie ; chemin corrompu -> nil, erreur", ->
  p = Archive.lire "#{BASE}/bg_parties/echecs/20261013-142501.bgp"
  helpers.assertEqual p.jeu, "echecs"
  p2, err = Archive.lire "#{BASE}/bg_parties/echecs/20261013-142503.bgp"
  helpers.assertEqual p2, nil
  helpers.assertTrue (type err == "string") and #err > 0, "erreur lisible : #{tostring err}"
  p3, err3 = Archive.lire "#{BASE}/bg_parties/echecs/absent.bgp"
  helpers.assertEqual p3, nil
  helpers.assertTrue type(err3) == "string"

push helpers.runTest "supprimer : vrai puis nil, err", ->
  chemin = Archive.lister("echecs")[#Archive.lister "echecs"].chemin
  helpers.assertTrue Archive.supprimer chemin
  helpers.assertEqual io.open(chemin, "r"), nil, "fichier disparu"
  reste, err = Archive.supprimer chemin
  helpers.assertEqual reste, nil
  helpers.assertTrue type(err) == "string"

os.execute "rm -rf #{BASE}"
os.exit 1 if not helpers.report results
print "All tests passed"
-- test/test_noms_modules.moon
-- Défaut 3 : collision de noms de modules entre plugins. Vérifie que nos
-- modules n'écrasent pas ceux d'un plugin voisin (../*.koplugin/*.lua) et
-- qu'aucun ancien require (« uci »/« search ») ne subsiste.
--
-- En worktree git, ../ ne contient aucun *.koplugin : la comparaison aux
-- plugins voisins ne trouve alors rien (le test reste probant grâce aux
-- contrôles directs sur nos fichiers). Installé dans koreader/custom_plugins,
-- ../ contient les plugins voisins (kochess, chess, vatican, …).
helpers = require "test.helpers"

results = {}
push = (v) -> results[#results + 1] = v

lignes = (commande) ->
  res = {}
  p = io.popen commande
  if p
    for l in p\lines!
      res[#res + 1] = l if l != ""
    p\close!
  res

base = (chemin) -> chemin\match "([^/]+)$"

-- Modules du plugin : *.lua à la racine.
notre = {}
for f in *lignes "ls -1 *.lua 2>/dev/null"
  notre[base f] = true

-- Modules de premier niveau des plugins voisins (sauf boardgames.koplugin).
autres = {}
for d in *lignes "ls -d ../*.koplugin 2>/dev/null"
  continue if base(d) == "boardgames.koplugin"
  for f in *lignes "ls -1 '#{d}'/*.lua 2>/dev/null"
    autres[base f] = true

-- Collisions pré-existantes, documentées et tolérées :
--   main / _meta : point d'entrée et métadonnées de tout plugin KOReader ;
--   datastorage / echecs / utf8 : modules fournis par chess.koplugin ;
--   checkers : module fourni par checkers.koplugin ;
--   othello : module fourni par othello.koplugin.
-- (À l'inverse, bg_uci / bg_search ne doivent collisionner avec personne.)
exceptions = {
  "main.lua": true
  "_meta.lua": true
  "datastorage.lua": true
  "echecs.lua": true
  "utf8.lua": true
  "checkers.lua": true
  "othello.lua": true
}

push helpers.runTest "renommage effectif : bg_uci/bg_search présents, anciens noms absents", ->
  helpers.assertTrue notre["bg_uci.lua"], "bg_uci.lua doit exister"
  helpers.assertTrue notre["bg_search.lua"], "bg_search.lua doit exister"
  helpers.assertFalse notre["uci.lua"], "uci.lua ne doit plus exister"
  helpers.assertFalse notre["search.lua"], "search.lua ne doit plus exister"

push helpers.runTest "aucun ancien require de module uci ou search ne subsiste", ->
  fichiers = lignes "ls -1 *.moon *.lua test/*.moon test/*.lua 2>/dev/null"
  motif_uci = "require[%s%(]*[\"']uci[\"']"
  motif_search = "require[%s%(]*[\"']search[\"']"
  fautifs = {}
  for f in *fichiers
    p = io.open f, "r"
    if p
      contenu = p\read "*a"
      p\close!
      fautifs[#fautifs + 1] = "#{f} -> uci" if contenu\match motif_uci
      fautifs[#fautifs + 1] = "#{f} -> search" if contenu\match motif_search
  helpers.assertEqual #fautifs, 0, "requires fautifs : " .. table.concat(fautifs, ", ")

push helpers.runTest "aucune collision de nom de module avec un plugin voisin (hors exceptions)", ->
  collisions = {}
  for nom in pairs notre
    continue if exceptions[nom]
    if autres[nom]
      collisions[#collisions + 1] = nom
  table.sort collisions
  helpers.assertEqual #collisions, 0, "collisions : " .. table.concat(collisions, ", ")

os.exit 1 if not helpers.report results
print "All tests passed"

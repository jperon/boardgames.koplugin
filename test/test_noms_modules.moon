-- test/test_noms_modules.moon
-- Défaut 3 : collision de noms de modules entre plugins. Vérifie que nos
-- modules n'écrasent pas ceux d'un plugin voisin (*.koplugin/*.lua) et
-- qu'aucun ancien require ne subsiste.
--
-- Les plugins voisins sont cherchés dans plusieurs répertoires :
--   1) `..` : position installée (notre dossier = custom_plugins/boardgames.koplugin) ;
--   2) `../koreader/custom_plugins` : position worktree git (koreader voisin) ;
--   3) `$KOROOT/custom_plugins` si la variable KOROOT est positionnée.
-- Le plugin boardgames.koplugin (nous) est exclu de la comparaison.
-- Seuls `main.lua` et `_meta.lua` sont tolérés : noms imposés par KOReader.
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

-- Répertoires candidats pour les plugins voisins.
candidats = {"..", "../koreader/custom_plugins"}
kroot = os.getenv "KOROOT"
candidats[#candidats + 1] = "#{kroot}/custom_plugins" if kroot and kroot != ""

-- Modules de premier niveau des plugins voisins (sauf boardgames.koplugin).
autres = {}
for racine in *candidats
  continue unless racine and racine != ""
  for d in *lignes "ls -d '#{racine}'/*.koplugin 2>/dev/null"
    continue if base(d) == "boardgames.koplugin"
    for f in *lignes "ls -1 '#{d}'/*.lua 2>/dev/null"
      autres[base f] = true

-- Seuls main / _meta (point d'entrée et métadonnées de tout plugin KOReader)
-- sont des collisions inévitables. Toute autre collision est un défaut.
exceptions = {
  "main.lua": true
  "_meta.lua": true
}

push helpers.runTest "renommage effectif : noms prefixes presents, noms nus absents", ->
  prefixes = {"bg_uci.lua", "bg_search.lua", "bg_echecs.lua", "bg_utf8.lua", "bg_checkers.lua", "bg_othello.lua"}
  nus = {"uci.lua", "search.lua", "echecs.lua", "utf8.lua", "checkers.lua", "othello.lua", "datastorage.lua"}
  for nom in *prefixes
    helpers.assertTrue notre[nom], "#{nom} doit exister"
  for nom in *nus
    helpers.assertFalse notre[nom], "#{nom} ne doit plus exister a la racine"

push helpers.runTest "aucun ancien require de module ne subsiste", ->
  fichiers = lignes "ls -1 *.moon *.lua test/*.moon test/*.lua 2>/dev/null"
  anciens = {"uci", "search", "echecs", "checkers", "othello", "utf8", ".utf8"}
  fautifs = {}
  for f in *fichiers
    p = io.open f, "r"
    if p
      contenu = p\read "*a"
      p\close!
      for nom in *anciens
        motif = "require[%s%(]*[\"']" .. nom\gsub("%.", "%%.") .. "[\"']"
        if contenu\match motif
          fautifs[#fautifs + 1] = "#{f} -> #{nom}"
  helpers.assertEqual #fautifs, 0, "requires fautifs : " .. table.concat(fautifs, ", ")

push helpers.runTest "aucune collision de nom de module avec un plugin voisin (sauf main/_meta)", ->
  collisions = {}
  for nom in pairs notre
    continue if exceptions[nom]
    if autres[nom]
      collisions[#collisions + 1] = nom
  table.sort collisions
  helpers.assertEqual #collisions, 0, "collisions : " .. table.concat(collisions, ", ")

os.exit 1 if not helpers.report results
print "All tests passed"

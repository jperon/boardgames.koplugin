-- test/test_journal_dames.moon
-- Journal des coups des Dames / Checkers : enregistrement à l'achèvement du
-- coup (une rafle = UN coup), persistance en pleine rafle, rejeu du journal,
-- orientation 180° du dessin et disparition de la migration d'ancienne
-- sauvegarde.
helpers = require "test.helpers"
require "test.faux_koreader"

-- Double de tampon : enregistre les rectangles peints et les blits, pour
-- vérifier la position écran des pièces quand le plateau est retourné.
BB = {}
BB.__index = BB
BB.Color8A = (...) -> {c: table.concat {..., ","}}
BB.COLOR_BLACK = 0x000000
BB.COLOR_WHITE = 0xFFFFFF
BB.COLOR_GRAY_5 = 0x202020
BB.COLOR_GRAY_9 = 0xE0E0E0
BB.new = (w, h) -> setmetatable {w: w, h: h, blits: {}, rects: {}}, BB
BB.fill = -> nil
BB.paintCircle = -> nil
BB.paintRect = (bb, x, y, w, h, c) -> bb.rects[#bb.rects + 1] = {x: x, y: y, w: w, h: h, c: c}
BB.alphablitFrom = (so, s, x, y) -> so.blits[#so.blits + 1] = {sprite: s, x: x, y: y}
package.loaded["ffi/blitbuffer"] = BB

CheckersModule = require "board_games_checkers"
Notation = require "bg_notation"
import concat from table
import floor from math

results = {}
push = (v) -> results[#results + 1] = v

U = 100
RAYON = floor(U * 0.4)

-- Coin haut-gauche du blit d'une pièce centrée sur la case écran (c, r).
coin_piece = (c, r) ->
  floor((c - 1) * U + U / 2) - (RAYON + 1), floor((r - 1) * U + U / 2) - (RAYON + 1)

blits_de = (bb, autres) ->
  liste = {}
  for b in *bb.blits
    absent = true
    for a in *autres
      absent = false if a.x == b.x and a.y == b.y
    liste[#liste + 1] = b if absent
  liste

nom = (x, y) -> Notation.nom x, y, 8, false

tri = (liste) ->
  t = {}
  for b in *liste
    t[#t + 1] = "#{b.x},#{b.y}"
  table.sort t
  t


position_rafle = (trait) ->
  -- 8x8 : le pion blanc (2,5) prend (3,4) puis (5,2) : rafle de deux sauts.
  concat {
    "8"
    "00000000"
    "00002000"
    "00000000"
    "00200000"
    "01000000"
    "00000000"
    "00000000"
    "00000000"
    trait
    ""
    "0"
    ""
    ""
    ""
    ""
    ""
  }, "\n"

push helpers.runTest "un pas simple blanc puis un noir : deux coups a deux cases", ->
  d = CheckersModule.def_dames 8
  d.nouvelle_partie_humaine!
  helpers.assertEqual #(d.coups!), 0, "journal vide au depart"
  helpers.assertEqual d.noter_dernier!, nil, "aucun dernier coup au depart"
  helpers.assertFalse d.tap(1, 6), "la selection seule n'ecrit rien"
  helpers.assertEqual #(d.coups!), 0, "la selection n'ecrit rien"
  helpers.assertTrue d.tap(2, 5), "coup joue"
  c = d.coups!
  helpers.assertEqual #c, 1, "un coup joue"
  helpers.assertEqual c[1], "#{Notation.nom 1, 6, 8, false} #{Notation.nom 2, 5, 8, false}"
  helpers.assertEqual d.noter_dernier!, "Dernier coup : blancs #{c[1]\gsub ' ', '-'}"
  helpers.assertFalse d.tap(2, 3), "selection noire"
  helpers.assertTrue d.tap(1, 4), "coup noir joue"
  c = d.coups!
  helpers.assertEqual #c, 2, "deux coups joues"
  helpers.assertEqual c[2], "#{Notation.nom 2, 3, 8, false} #{Notation.nom 1, 4, 8, false}"
  helpers.assertEqual d.noter_dernier!, "Dernier coup : noirs #{c[2]\gsub ' ', '-'}"

push helpers.runTest "une rafle de deux prises est UN seul coup a trois cases", ->
  d = CheckersModule.def_dames 8
  helpers.assertTrue d.importer(position_rafle 1), "position importee"
  d.tap 2, 5
  helpers.assertEqual #(d.coups!), 0, "rien pendant la rafle"
  helpers.assertTrue d.tap(4, 3), "premiere prise"
  helpers.assertEqual #(d.coups!), 0, "toujours rien : la rafle n'est pas finie"
  helpers.assertTrue d.tap(6, 1), "seconde prise : la rafle est finie"
  c = d.coups!
  helpers.assertEqual #c, 1, "un seul coup pour toute la rafle"
  cases = {nom 2, 5}
  cases[#cases + 1] = nom 4, 3
  cases[#cases + 1] = nom 6, 1
  attendu = concat cases, " "
  helpers.assertEqual c[1], attendu, "les trois cases du coup, depart compris"
  helpers.assertEqual d.noter_dernier!, "Dernier coup : blancs #{attendu\gsub ' ', '-'}"

push helpers.runTest "sauvegarde/rechargement en pleine rafle : parcours conserve, coup non duplique", ->
  d = CheckersModule.def_dames 8
  helpers.assertTrue d.importer(position_rafle 1), "position importee"
  d.tap 2, 5
  helpers.assertTrue d.tap(4, 3), "premiere prise"
  milieu = d.exporter!
  d2 = CheckersModule.def_dames 8
  helpers.assertTrue d2.importer(milieu), "rechargement en pleine rafle"
  helpers.assertEqual #(d2.coups!), 0, "aucun coup enregistre avant la fin"
  pieces = d2.texte_statut!
  trouvee = false
  for l in *pieces
    if l\match "Prise multiple"
      trouvee = true
  helpers.assertTrue trouvee, "le parcours en cours est conserve (piece active)"
  helpers.assertTrue d2.tap(6, 1), "la rafle peut etre achevee apres rechargement"
  c = d2.coups!
  helpers.assertEqual #c, 1, "le coup acheve est enregistre une seule fois"
  cases = {nom 2, 5}
  cases[#cases + 1] = nom 4, 3
  cases[#cases + 1] = nom 6, 1
  helpers.assertEqual c[1], concat cases, " "
  helpers.assertTrue d.tap(6, 1), "la rafle d'origine est achevee elle aussi"
  helpers.assertEqual d2.exporter!, d.exporter!, "etats identiques apres rejeu du coup"

push helpers.runTest "annulation (import d'un export anterieur) : journal identique a avant", ->
  d = CheckersModule.def_dames 8
  d.nouvelle_partie_humaine!
  d.tap 1, 6
  d.tap 2, 5
  avant = d.exporter!
  coup_avant = d.coups!
  d.tap 2, 3
  d.tap 1, 4
  helpers.assertEqual #(d.coups!), 2, "deux coups de plus"
  helpers.assertTrue d.importer(avant), "retour a l'instantane"
  helpers.assertEqual table.concat(d.coups!, "|"), table.concat(coup_avant, "|"), "journal exactement restaure"
  helpers.assertEqual d.exporter!, avant, "etat exactement restaure"

-- Partie aleatoire a graine fixe : joue des coups legaux (meme chemin que le
-- moteur : depart puis chemin) tant que la partie n'est pas finie.
partie_aleatoire = (taille, nb_coups) ->
  d = CheckersModule.def_dames taille
  d.nouvelle_partie_humaine!
  joues = 0
  garde = 0
  while joues < nb_coups and garde < 20000
    garde += 1
    break if d.est_finie!
    pos = d.position_ia!
    coups = pos\coups!
    n = #coups
    break if n == 0
    avant = #(d.coups!)
    clics = pos\vers_clics coups[math.random n]
    {sx, sy} = clics[1]
    d.tap sx, sy
    for i = 2, #clics
      {mx, my} = clics[i]
      d.tap mx, my
    joues += 1 if #(d.coups!) > avant
  d, joues

push helpers.runTest "rejouer! (coups!) redonne exactement l'export (8x8)", ->
  math.randomseed 20261013
  d, joues = partie_aleatoire 8, 40
  helpers.assertTrue joues >= 30, "partie jouee jusqu'au bout (#{joues} coups)"
  attendu = d.exporter!
  d2 = CheckersModule.def_dames 8
  liste = d.coups!
  helpers.assertTrue d2.rejouer liste, "rejeu accepte"
  helpers.assertEqual #(d2.coups!), #(d.coups!), " meme nombre de coups"
  helpers.assertEqual table.concat(d2.coups!, "|"), table.concat(d.coups!, "|"), "memes coups"
  helpers.assertEqual d2.exporter!, attendu, "etat identique"

push helpers.runTest "rejouer! (coups!) redonne exactement l'export (10x10)", ->
  math.randomseed 4242
  d, joues = partie_aleatoire 10, 40
  helpers.assertTrue joues >= 30, "partie jouee jusqu'au bout (#{joues} coups)"
  attendu = d.exporter!
  d2 = CheckersModule.def_dames 10
  liste = d.coups!
  helpers.assertTrue d2.rejouer liste, "rejeu accepte"
  helpers.assertEqual table.concat(d2.coups!, "|"), table.concat(d.coups!, "|"), "memes coups"
  helpers.assertEqual d2.exporter!, attendu, "etat identique"

push helpers.runTest "rejouer! refuse un coup illegal", ->
  d = CheckersModule.def_dames 8
  helpers.assertFalse d.rejouer {"a1 b2"}, "coup illegal -> faux"
  helpers.assertFalse d.rejouer {""}, "coup vide -> faux"
  helpers.assertFalse d.rejouer {"a1"}, "une seule case -> faux"
  helpers.assertFalse d.rejouer {"z9 b2"}, "nom hors plateau -> faux"
  helpers.assertTrue d.rejouer {}, "liste vide -> vrai"

push helpers.runTest "orientation : vrai seulement pour la machine en couleur noire", ->
  for taille in *{8, 10}
    d = CheckersModule.def_dames taille
    helpers.assertTrue d.orientation({machine: true, joueur: 2}), "machine, noirs : retourne"
    helpers.assertFalse d.orientation({machine: false, joueur: 2}), "deux joueurs, noirs : droit"
    helpers.assertFalse d.orientation({machine: true, joueur: 1}), "machine, blancs : droit"
    helpers.assertFalse d.orientation({}), "config absente : droit"

push helpers.runTest "dessiner retourne : les pieces tournent de 180 degres", ->
  d = CheckersModule.def_dames 10
  d.nouvelle_partie_humaine!
  bb = BB.new 1000, 1000
  d.dessiner bb, U, {nuit: false, orientation: true, u: U, aide: false}
  -- La piece moteur (2,1) est peinte en case ecran (9,10).
  xa, ya = coin_piece 9, 10
  present = false
  for b in *bb.blits
    if b.x == xa and b.y == ya
      present = true
  helpers.assertTrue present, "blit en (#{xa},#{ya}) : #{#bb.blits} blits, premier #{bb.blits[1].x},#{bb.blits[1].y}"
  -- Sans rotation, elle est en (2,1).
  bb2 = BB.new 1000, 1000
  d.dessiner bb2, U, {nuit: false, orientation: false, u: U, aide: false}
  xm, ym = coin_piece 2, 1
  present2 = false
  for b in *bb2.blits
    if b.x == xm and b.y == ym
      present2 = true
  helpers.assertTrue present2, "sans rotation, blit en (#{xm},#{ym})"
  -- Les deux tampons sont exactement l'image l'un de l'autre par la rotation.
  pivote = {}
  for b in *bb2.blits
    -- On retrouve la case ecran non retournee a partir du blit retourne.
    c = math.floor(b.x + (RAYON + 1) - U / 2) / U + 1
    r = math.floor(b.y + (RAYON + 1) - U / 2) / U + 1
    pc, pr = Notation.pivoter c, r, 10, 10
    px, py = coin_piece pc, pr
    pivote[#pivote + 1] = {x: px, y: py}
  helpers.assertEqual table.concat(tri pivote, " "), table.concat(tri bb2.blits, " "), "le contenu est bien une rotation"
  sombres = 0
  for r in *bb.rects
    if r.c == BB.COLOR_GRAY_9
      sombres += 1
  helpers.assertEqual sombres, 50, "le damier garde ses 50 cases sombres"
  -- En mode nuit, c'est l'autre gris qui alterne, toujours 50 cases.
  bb3 = BB.new 1000, 1000
  d.dessiner bb3, U, {nuit: true, orientation: true, u: U, aide: false}
  sombres_nuit = 0
  for r in *bb3.rects
    if r.c == BB.COLOR_GRAY_5
      sombres_nuit += 1
  helpers.assertEqual sombres_nuit, 50, "damier de nuit : 50 cases sombres"

push helpers.runTest "les points de coup (aide) suivent la rotation", ->
  d = CheckersModule.def_dames 10
  d.nouvelle_partie_humaine!
  d.tap 2, 7
  -- Destinations legales du pion selectionne, d'apres le moteur.
  attendus = {}
  pos = d.position_ia!
  for c in *pos\coups!
    continue unless c.depart[1] == 2 and c.depart[2] == 7
    for p in *c.chemin
      cx, cy = Notation.pivoter p[1], p[2], 10, 10
      attendus[#attendus + 1] = {x: floor((cx - 1) * U + U / 2), y: floor((cy - 1) * U + U / 2)}
  helpers.assertTrue #attendus > 0, "des destinations existent"
  hr = floor(U / 6)
  bb = BB.new 1000, 1000
  d.dessiner bb, U, {nuit: false, orientation: true, u: U, aide: true}
  bb2 = BB.new 1000, 1000
  d.dessiner bb2, U, {nuit: false, orientation: true, u: U, aide: false}
  points = blits_de bb, bb2.blits
  vus = {}
  for b in *points
    vus[#vus + 1] = {x: b.x + (hr + 1), y: b.y + (hr + 1)}
  helpers.assertEqual #vus, #attendus, "un point par destination (#{#vus} vs #{#attendus})"
  for a in *attendus
    trouve = false
    for v in *vus
      if v.x == a.x and v.y == a.y
        trouve = true
    helpers.assertTrue trouve, "point attendu en (#{a.x},#{a.y})"

push helpers.runTest "aucune migration : l'ancien checkers_game.sav est ignore", ->
  os.execute "mkdir -p ./tests/tmp"
  os.execute "rm -f ./tests/tmp/checkers.sav ./tests/tmp/checkers_game.sav"
  ancien = concat {
    "8"
    "00000000"
    "00000000"
    "00000000"
    "00000000"
    "00000000"
    "00000000"
    "00000000"
    "00000000"
    "2"
    ""
    "1"
    "0"
    ""
    ""
    ""
  }, "\n"
  f = io.open "./tests/tmp/checkers_game.sav", "w"
  f\write ancien
  f\close!
  d = CheckersModule.def_dames 8
  d.charger_sauvegarde!
  helpers.assertEqual d.joueur_au_trait!, 1, "la partie n'est pas reprise"
  helpers.assertFalse d.est_finie!, "et n'est pas declaree finie non plus"
  cree = io.open "./tests/tmp/checkers.sav", "r"
  helpers.assertFalse cree, "aucun checkers.sav cree par migration"
  cree\close! if cree
  os.execute "rm -f ./tests/tmp/checkers_game.sav"

-- Position finale serialisée (tableau vide + vainqueur sur une ligne dédiée).
-- Le trait est mis au perdant : l'absence de coup légal du camp au trait doit
-- confirmer le vainqueur (sinon calculate_valid_moves l'écraserait).
position_finie = (taille, gagnant) ->
  lignes = {"#{taille}"}
  for _ = 1, taille
    lignes[#lignes + 1] = string.rep("0", taille)
  tour = gagnant == 1 and 2 or 1
  lignes[#lignes + 1] = "#{tour}"     -- trait = camp qui vient de perdre
  lignes[#lignes + 1] = ""            -- sélection
  lignes[#lignes + 1] = "#{gagnant}"  -- vainqueur
  lignes[#lignes + 1] = ""            -- pièce active
  lignes[#lignes + 1] = ""            -- parcours
  lignes[#lignes + 1] = ""            -- cases prises
  lignes[#lignes + 1] = ""            -- journal
  concat lignes, "\n"

push helpers.runTest "resultat_partie : dames 8x8 et 10x10 — blancs gagnent (1-0)", ->
  for taille in *{8, 10}
    d = CheckersModule.def_dames taille
    helpers.assertTrue d.importer(position_finie(taille, 1)), "import gagnant 1"
    helpers.assertTrue d.est_finie!, "partie finie (winner=1)"
    helpers.assertEqual d.resultat_partie!, "1-0", "#{taille}x#{taille} : 1-0"

push helpers.runTest "resultat_partie : dames 8x8 et 10x10 — noirs gagnent (0-1)", ->
  for taille in *{8, 10}
    d = CheckersModule.def_dames taille
    helpers.assertTrue d.importer(position_finie(taille, 2)), "import gagnant 2"
    helpers.assertTrue d.est_finie!, "partie finie (winner=2)"
    helpers.assertEqual d.resultat_partie!, "0-1", "#{taille}x#{taille} : 0-1"

push helpers.runTest "resultat_partie : nil tant que la partie n'est pas finie", ->
  d = CheckersModule.def_dames 8
  d.nouvelle_partie_humaine!
  helpers.assertFalse d.est_finie!, "partie non finie au départ"
  helpers.assertEqual d.resultat_partie!, nil, "nil si pas finie"

os.exit 1 if not helpers.report results
print "All tests passed"

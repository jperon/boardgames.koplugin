-- test/test_bg_traversal_rendu.moon
-- Dessin du plateau de Traversal (bg_traversal_rendu) : paliers, bandes,
-- trame, courbes, modes, rotation, nuit, cache du fond, aide.
--
-- Methode : un faux Blitbuffer COMPTABILISANT (installe AVANT le require du
-- module, comme dans test_aide_dessin) enregistre chaque paintRect
-- {x, y, w, h, couleur} et chaque blitFrom ; `Rendu.texte` est remplace par
-- un enregistreur (couture prevue par le module). Le fond est observe via
-- `Rendu._fond.bb` (tampon de 10u x 10u construit par `Rendu.fond`).

helpers = require "test.helpers"
faux = require "test.faux_koreader"
import floor, max from math

results = {}
push = (v) -> results[#results + 1] = v

U = 40

-- Faux Blitbuffer comptabilisant : `Color8` est l'identite pour que les
-- couleurs de trame restent les valeurs 0xEE..0x33 du spec.
BB = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY: 0x888888
  COLOR_GRAY_8: 0x888888
  COLOR_DARK_GRAY: 0x444444
  Color8: (v) -> v
  Color8A: (a, alpha) -> {a: a, alpha: alpha}
  new: (l, h) ->
    bb = {}
    bb.rects = {}
    bb.cercles = {}
    bb.blits = {}
    bb.L = l or 0
    bb.H = h or 0
    bb.fill = (c) =>
      @rects[#@rects + 1] = {x: 0, y: 0, w: @L, h: @H, couleur: c, fill: true}
    bb.getWidth = => @L
    bb.getHeight = => @H
    bb.setRotation = => nil
    bb.paintRect = (x, y, w, h, c) =>
      @rects[#@rects + 1] = {x: x, y: y, w: w, h: h, couleur: c}
    bb.paintCircle = (x, y, r, c, w) =>
      @cercles[#@cercles + 1] = {x: x, y: y, r: r, couleur: c, w: w}
    bb.blitFrom = (src, x, y) =>
      @blits[#@blits + 1] = {src: src, x: x, y: y}
    bb.alphablitFrom = (src, x, y) =>
      @blits[#@blits + 1] = {src: src, x: x, y: y}
    bb.free = => nil
    bb
}
package.loaded["ffi/blitbuffer"] = BB

Rendu = require "bg_traversal_rendu"

-- Enregistreur de texte (couture Rendu.texte) : le faux environnement ne
-- fournit pas RenderText.
textes = {}
Rendu.texte = (bb, x, y, taille, texte, couleur) ->
  textes[#textes + 1] = {x: x, y: y, taille: taille, texte: texte, couleur: couleur}
  true

-- Jeu factice : hauteurs + pieces explicites. Methodes en fleche EPAISSE
-- (appelees avec `\` par le module).
fabriquer_jeu = (defaut, modifs, pieces) ->
  hs = {}
  for y = 1, 10
    ligne = {}
    for x = 1, 10
      ligne[x] = defaut
    hs[y] = ligne
  if modifs
    for m in *modifs
      hs[m[2]][m[1]] = m[3]
  jeu = {hauts: hs, pcs: pieces or {}}
  jeu.hauteur = (x, y) => @hauts[y][x]
  jeu.piece = (x, y) =>
    for p in *@pcs
      if p.x == x and p.y == y
        return {type: p.type, camp: p.camp}
    nil
  jeu

propre = ->
  Rendu.reinitialiser!
  textes = {}
  nil

ctx = (nuit, orientation) -> {nuit: nuit or false, orientation: orientation or false}

fond_rects = ->
  Rendu._fond.bb.rects

sans_remplissage = (rects) ->
  [r for r in *rects when not r.fill]

trouver = (rects, pred) ->
  for r in *rects
    if pred r
      return r
  nil

dans = (r, x0, y0, x1, y1) ->
  r.x >= x0 and r.y >= y0 and r.x + r.w <= x1 and r.y + r.h <= y1

GRIS = {0xEE, 0xBB, 0x88, 0x55, 0x33}
est_gris = (c) ->
  for v in *GRIS
    if c == v
      return true
  false

-- ===========================================================================
-- 1) Paliers et bandes
-- ===========================================================================

push helpers.runTest "palier : quelques valeurs", ->
  helpers.assertEqual Rendu.palier(0, 0), 0, "hmax = 0 -> 0"
  helpers.assertEqual Rendu.palier(5, 0), 0, "hmax = 0 -> 0 meme si h > 0"
  helpers.assertEqual Rendu.palier(0, 5), 0, "h = 0 -> 0"
  helpers.assertEqual Rendu.palier(5, 16), 1, "floor(25/17) = 1"
  helpers.assertEqual Rendu.palier(16, 16), 4, "floor(80/17) = 4"
  helpers.assertEqual Rendu.palier(3, 5), 2, "floor(15/6) = 2"
  helpers.assertEqual Rendu.palier(5, 5), 4, "floor(25/6) = 4"
  helpers.assertEqual Rendu.palier(8, 16), 2, "floor(40/17) = 2"

push helpers.runTest "bande : quelques valeurs", ->
  helpers.assertEqual Rendu.bande(0), 0, "bande(0) = 0"
  helpers.assertEqual Rendu.bande(1), 0, "bande(1) = 0"
  helpers.assertEqual Rendu.bande(2), 1, "bande(2) = 1"
  helpers.assertEqual Rendu.bande(3), 1, "bande(3) = 1"
  helpers.assertEqual Rendu.bande(4), 2, "bande(4) = 2"
  helpers.assertEqual Rendu.bande(16), 8, "bande(16) = 8"

push helpers.runTest "GRIS : cinq paliers du spec", ->
  helpers.assertEqual #Rendu.GRIS, 5, "cinq paliers"
  helpers.assertEqual Rendu.GRIS[1], 0xEE, "palier 0"
  helpers.assertEqual Rendu.GRIS[2], 0xBB, "palier 1"
  helpers.assertEqual Rendu.GRIS[3], 0x88, "palier 2"
  helpers.assertEqual Rendu.GRIS[4], 0x55, "palier 3"
  helpers.assertEqual Rendu.GRIS[5], 0x33, "palier 4"

-- ===========================================================================
-- 2) Fond : trame d'une case
-- ===========================================================================

push helpers.runTest "fond : rect de la bonne couleur a la bonne position", ->
  propre!
  jeu = fabriquer_jeu 0, {{3, 4, 6}}
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {}
  rects = fond_rects!
  -- Case (3,4) : hmax = 6, palier = floor(30/7) = 4 -> 0x33.
  case_haute = trouver rects, (r) -> r.x == 80 and r.y == 120 and r.w == U and r.h == U
  helpers.assertTrue case_haute, "rect de fond de la case (3,4) en (80,120)"
  helpers.assertEqual case_haute.couleur, 0x33, "palier 4 -> 0x33"
  -- Case (1,1) : palier(0, 6) = 0 -> 0xEE.
  case_basse = trouver rects, (r) -> r.x == 0 and r.y == 0 and r.w == U and r.h == U
  helpers.assertTrue case_basse, "rect de fond de la case (1,1) en (0,0)"
  helpers.assertEqual case_basse.couleur, 0xEE, "palier 0 -> 0xEE"

push helpers.runTest "fond : pas de trait entre bandes egales", ->
  propre!
  jeu = fabriquer_jeu 0, nil
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {}
  rects = fond_rects!
  -- Plateau plat : que des rects de trame uxu, aucun trait fin.
  for r in *rects
    helpers.assertTrue r.w == U and r.h == U, "que de la trame (#{r.w}x#{r.h} en #{r.x},#{r.y})"

push helpers.runTest "courbes : 2 px, 4 px si la bande haute est paire", ->
  propre!
  -- (6,5) a h = 4 (bande 2, paire), (2,5) a h = 2 (bande 1, impaire).
  jeu = fabriquer_jeu 0, {{6, 5, 4}, {2, 5, 2}}
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {}
  rects = fond_rects!
  -- Arete gauche de (6,5) : bandes 2 contre 0 -> courbe maitresse 4 px.
  epais = trouver rects, (r) -> r.x == 200 and r.y == 160 and r.w == 4 and r.h == U
  helpers.assertTrue epais, "trait 4 px sur l'arete gauche de (6,5)"
  -- Arete gauche de (2,5) : bandes 1 contre 0 -> trait fin 2 px.
  fin = trouver rects, (r) -> r.x == 40 and r.y == 160 and r.w == 2 and r.h == U
  helpers.assertTrue fin, "trait 2 px sur l'arete gauche de (2,5)"
  -- Arete haute de (2,5) : bandes 1 contre 0 -> trait fin 2 px horizontal.
  haut = trouver rects, (r) -> r.x == 40 and r.y == 160 and r.w == U and r.h == 2
  helpers.assertTrue haut, "trait 2 px sur l'arete haute de (2,5)"

-- ===========================================================================
-- 3) Modes, rotation, nuit
-- ===========================================================================

push helpers.runTest "mode chiffres : aucun rect de trame grise", ->
  propre!
  jeu = fabriquer_jeu 0, {{1, 1, 5}, {5, 5, 9}}
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {mode: "chiffres"}
  rects = sans_remplissage fond_rects!
  for r in *rects
    helpers.assertTrue not est_gris(r.couleur), "pas de trame grise (#{r.couleur} en #{r.x},#{r.y})"
    helpers.assertTrue r.w == 1 or r.h == 1, "que de la grille fine (#{r.w}x#{r.h})"
  -- Les chiffres sont emis (via la couture Rendu.texte), en noir.
  neuf = trouver textes, (t) -> t.texte == "9"
  helpers.assertTrue neuf, "chiffre 9 emis"
  helpers.assertEqual neuf.couleur, BB.COLOR_BLACK, "chiffre noir sur blanc"
  cinq = trouver textes, (t) -> t.texte == "5"
  helpers.assertTrue cinq, "chiffre 5 emis"

push helpers.runTest "rotation : la case moteur (1,1) est dessinee en bas a droite", ->
  propre!
  jeu = fabriquer_jeu 0, {{1, 1, 5}}
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx(false, false), jeu, {}
  rects = fond_rects!
  helpers.assertTrue (trouver rects, (r) -> r.x == 0 and r.y == 0 and r.w == U and r.h == U and r.couleur == 0x33), "sans rotation : (1,1) en haut a gauche"
  propre!
  bb2 = BB.new 400, 400
  Rendu.dessiner bb2, U, ctx(false, true), jeu, {}
  rects2 = fond_rects!
  helpers.assertTrue (trouver rects2, (r) -> r.x == 360 and r.y == 360 and r.w == U and r.h == U and r.couleur == 0x33), "avec rotation : (1,1) en bas a droite"

push helpers.runTest "nuit : couleurs inverses", ->
  propre!
  jeu = fabriquer_jeu 0, {{3, 4, 6}}
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx(false, false), jeu, {}
  jour = trouver fond_rects!, (r) -> r.x == 80 and r.y == 120 and r.w == U and r.h == U
  helpers.assertEqual jour.couleur, 0x33, "jour : 0x33"
  propre!
  bb2 = BB.new 400, 400
  Rendu.dessiner bb2, U, ctx(true, false), jeu, {}
  nuit_rect = trouver fond_rects!, (r) -> r.x == 80 and r.y == 120 and r.w == U and r.h == U
  helpers.assertEqual nuit_rect.couleur, 0xFF - 0x33, "nuit : 0xFF - 0x33"

-- ===========================================================================
-- 4) Cache du fond
-- ===========================================================================

push helpers.runTest "fond : deux dessins -> une seule construction", ->
  propre!
  jeu = fabriquer_jeu 0, {{3, 4, 6}}
  helpers.assertEqual Rendu.constructions, 0, "compteur a zero apres reinitialiser"
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {}
  helpers.assertEqual Rendu.constructions, 1, "une construction au premier dessin"
  helpers.assertEqual #bb.blits, 1, "un blit du fond"
  helpers.assertTrue bb.blits[1].src == Rendu._fond.bb, "blit du tampon de fond"
  bb2 = BB.new 400, 400
  Rendu.dessiner bb2, U, ctx!, jeu, {}
  helpers.assertEqual Rendu.constructions, 1, "pas de reconstruction au second dessin"
  bb3 = BB.new 400, 400
  Rendu.dessiner bb3, U, ctx(true, false), jeu, {}
  helpers.assertEqual Rendu.constructions, 2, "reconstruction quand la nuit change"

-- ===========================================================================
-- 5) Aide
-- ===========================================================================

push helpers.runTest "aide : un point par dest, un anneau par attaque", ->
  propre!
  jeu = fabriquer_jeu 0, nil
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {dests: {{x: 3, y: 3, reste: 2}}, attaques: {{x: 5, y: 5, reste: 1}}}
  points = [c for c in *bb.cercles when c.r == floor(U / 8) and c.w == nil]
  anneaux = [c for c in *bb.cercles when c.r == floor(U / 8) and c.w ~= nil]
  helpers.assertEqual #points, 1, "un point plein pour la dest"
  helpers.assertEqual #anneaux, 1, "un anneau pour l'attaque"
  helpers.assertTrue (trouver textes, (t) -> t.texte == "2"), "reste 2 emis"
  helpers.assertTrue (trouver textes, (t) -> t.texte == "1"), "reste 1 emis"

push helpers.runTest "aide : dest speciale en losange creux, sans point", ->
  propre!
  jeu = fabriquer_jeu 0, nil
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {dests: {{x: 3, y: 3, reste: 1, special: "diagonale"}}}
  helpers.assertEqual #bb.cercles, 0, "aucun cercle pour une dest speciale"
  case_rects = [r for r in *bb.rects when dans r, 80, 80, 120, 120]
  helpers.assertTrue #case_rects >= 8, "losange creux dessine (#{#case_rects} rects)"

push helpers.runTest "aide : selection, dernier coup et sorties", ->
  propre!
  jeu = fabriquer_jeu 0, nil
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {
    selection: {x: 5, y: 5}
    dernier: {x1: 1, y1: 1, x2: 2, y2: 2}
    sorties: {4}
    camp_sortie: 1
  }
  -- Cadre epais EN RETRAIT dans (5,5) : barre haute d'encre a (160+m,160+m),
  -- longueur U-2m, epaisseur e ; puis lisere papier juste a l'interieur.
  e = max 3, floor(U / 16)
  m = 0
  helpers.assertTrue (trouver bb.rects, (r) -> r.x == 160 + m and r.y == 160 + m and r.w == U - 2 * m and r.h == e and r.couleur == BB.COLOR_BLACK), "cadre de selection"
  helpers.assertTrue (trouver bb.rects, (r) -> r.x == 160 + m + e and r.y == 160 + m + e and r.h == 2 and r.couleur == BB.COLOR_WHITE), "lisere clair de la selection"
  -- Cadre gris autour de (1,1).
  helpers.assertTrue (trouver bb.rects, (r) -> r.x == 0 and r.y == 0 and r.w == U and r.h == 2 and r.couleur == BB.COLOR_GRAY), "cadre gris du dernier coup"
  -- Chevron dans la case (4,1) : petits rects a l'interieur.
  chevron = [r for r in *bb.rects when dans r, 120, 0, 160, 40]
  petits = [r for r in *chevron when r.w < U and r.h < U]
  helpers.assertTrue #petits >= 3, "chevron de sortie (#{#petits} rects)"

-- ===========================================================================
-- 6) Pieces
-- ===========================================================================

push helpers.runTest "pieces : camp 1 clair cerne, camp 2 en trait", ->
  propre!
  jeu = fabriquer_jeu 0, nil, {
    {x: 5, y: 5, type: "explorateur", camp: 1}
    {x: 6, y: 6, type: "sentinelle", camp: 2}
  }
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx!, jeu, {}
  blancs = [r for r in *bb.rects when r.couleur == BB.COLOR_WHITE and dans r, 160, 160, 200, 200]
  helpers.assertTrue #blancs > 0, "piece blanche en (5,5)"
  cernes = [r for r in *bb.rects when r.couleur == BB.COLOR_BLACK and dans r, 160, 160, 200, 200]
  helpers.assertTrue #cernes > 0, "cerne noir autour de la piece blanche"
  noirs = [r for r in *bb.rects when r.couleur == BB.COLOR_BLACK and dans r, 200, 200, 240, 240]
  helpers.assertTrue #noirs > 0, "piece noire en (6,6)"
  -- Double cerne : la piece noire est entouree d'un anneau CLAIR (lisible
  -- sur fond sombre), lui-meme borde d'encre.
  clairs = [r for r in *bb.rects when r.couleur == BB.COLOR_WHITE and dans r, 200, 200, 240, 240]
  helpers.assertTrue #clairs > 0, "anneau clair autour de la piece noire"

-- Rotation : une case haute en (1,1) (bande 1) sur un plateau plat. En vue
-- retournee, elle s'affiche en (10,10) et ses courbes doivent entourer la
-- case ECRAN (10,10) : bord gauche (x = 9U) et bord haut (y = 9U) dessines
-- dans la case elle-meme, et rien sur les bords bas/droite de la case ecran
-- (1,1) (cas qui trahissait des courbes calculees sur les voisins moteur).
push helpers.runTest "rotation : les courbes suivent la case a l'ecran", ->
  propre!
  jeu = fabriquer_jeu 0, {{1, 1, 2}}
  bb = BB.new 400, 400
  Rendu.dessiner bb, U, ctx(false, true), jeu, {}
  noirs = [r for r in *fond_rects! when r.couleur == BB.COLOR_BLACK and not r.fill]
  helpers.assertTrue (trouver noirs, (r) -> r.x == 9 * U and r.y == 9 * U and r.h == U and r.w <= 4), "courbe a gauche de la case ecran (10,10)"
  helpers.assertTrue (trouver noirs, (r) -> r.x == 9 * U and r.y == 9 * U and r.w == U and r.h <= 4), "courbe en haut de la case ecran (10,10)"
  helpers.assertTrue (trouver noirs, (r) -> r.x == 9 * U and r.y == 10 * U - 2 and r.w == U), "littoral en bas de la case ecran (10,10)"
  helpers.assertFalse (trouver noirs, (r) -> dans(r, 0, 0, 2 * U, 2 * U)), "rien autour de la case ecran (1,1)"

os.exit 1 if not helpers.report results
print "All tests passed"

-- test/test_courbe.moon
-- Tests du module de dessin de la courbe de domination (bg_courbe).
-- Un faux Blitbuffer (tampon) COMPTABILISE les appels paintRect / paintCircle
-- pour verifier les coordonnees des pixels, comme test_aide_dessin /
-- test_ui_latrunculorum.
helpers = require "test.helpers"

-- Le faux Blitbuffer doit exposer les CONSTANTES de couleur utilisées par
-- bg_courbe (chargées via ffi/blitbuffer) : on les preload avant le require.
Blitbuffer = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY: 0x888888
  COLOR_GRAY_D: 0xDDDDDD
  COLOR_GREEN: 0x00FF00
}
package.loaded["ffi/blitbuffer"] = Blitbuffer

Courbe = require "bg_courbe"

results = {}
push = (v) -> results[#results + 1] = v

-- Faux Blitbuffer qui enregistre les appels. Les methodes prennent `self`
-- (premier argument) car bg_courbe les appelle via `bb\paintRect(...)`.
nouveau_bb = ->
  rects = {}
  cercles = {}
  bb = {
    fill: -> 
    getWidth: -> 320
    getHeight: -> 240
    paintRect: (_, x, y, w, h, c) -> rects[#rects + 1] = {x, y, w, h, c}
    paintCircle: (_, x, y, r, c, w) -> cercles[#cercles + 1] = {x, y, r, c, w}
  }
  bb.rects = rects
  bb.cercles = cercles
  bb

rect_avec = (bb, pred) ->
  for r in *bb.rects
    return true if pred r
  false

-- ===========================================================================
-- case_depuis_x / x_depuis_case : aller-retour exact.
-- ===========================================================================
push helpers.runTest "courbe : case_depuis_x(x_depuis_case(k)) == k", ->
  n_vals = {1, 2, 7, 120}
  w_vals = {320, 600, 1080}
  for i = 1, #n_vals
    n = n_vals[i]
    for j = 1, #w_vals
      largeur = w_vals[j]
      for k = 0, n - 1
        x = Courbe.x_depuis_case k, largeur, n
        kk = Courbe.case_depuis_x x, largeur, n
        helpers.assertEqual kk, k, "roundtrip n=#{n} largeur=#{largeur} k=#{k} x=#{x}"

push helpers.runTest "courbe : case_depuis_x borne a [0, n-1]", ->
  n = 7
  largeur = 320
  helpers.assertEqual Courbe.case_depuis_x(-10, largeur, n), 0, "au-dessous de 0 → 0"
  helpers.assertEqual Courbe.case_depuis_x(largeur + 10, largeur, n), n - 1, "au-dessus de n-1 → n-1"

push helpers.runTest "courbe : n=1 → point au centre (largeur/2)", ->
  helpers.assertEqual Courbe.x_depuis_case(0, 320, 1), 160, "centre en x"
  helpers.assertEqual Courbe.case_depuis_x(160, 320, 1), 0, "retour 0"
  helpers.assertEqual Courbe.case_depuis_x(0, 320, 1), 0, "borner à 0"
  helpers.assertEqual Courbe.case_depuis_x(999, 320, 1), 0, "borner à 0"

-- ===========================================================================
-- dessiner : liste vide.
-- ===========================================================================
push helpers.runTest "courbe : liste vide → axe zéro dessiné, rien d'autre", ->
  bb = nouveau_bb!
  res = Courbe.dessiner bb, 320, 240, {}, {}, nil
  helpers.assertTrue res, "dessiner renvoie vrai"
  helpers.assertEqual #bb.rects, 1, "un seul paintRect (l'axe)"
  axis = bb.rects[1]
  helpers.assertEqual axis[1], 0, "axe : x=0"
  helpers.assertEqual axis[2], 120, "axe : y=milieu (240/2)"
  helpers.assertEqual axis[3], 320, "axe : largeur pleine"
  helpers.assertEqual axis[4], 1, "axe : fin (1 px)"
  helpers.assertEqual #bb.cercles, 0, "aucun marqueur"

-- ===========================================================================
-- dessiner : extrêmes (+1 blancs en BAS, -1 noirs en HAUT).
-- ===========================================================================
push helpers.runTest "courbe : extrêmes (+1 blancs en bas, -1 noirs en haut)", ->
  bb = nouveau_bb!
  Courbe.dessiner bb, 320, 240, {1, -1}, {}, nil
  -- y(1) = hauteur - marge = 232 (bas) ; y(-1) = marge = 8 (haut).
  ymin = nil
  ymax = nil
  for r in *bb.rects
    v = r[2]
    ymin = v if ymin == nil or v < ymin
    ymax = v if ymax == nil or v > ymax
  helpers.assertEqual ymin, 8, "extrémité haute (-1, noirs) atteinte"
  helpers.assertEqual ymax, 232, "extrémité basse (+1, blancs) atteinte"

-- ===========================================================================
-- dessiner : curseur vertical sur k_courant.
-- ===========================================================================
push helpers.runTest "courbe : curseur vertical sur le point k_courant", ->
  bb = nouveau_bb!
  Courbe.dessiner bb, 320, 240, {1, 0, -1}, {}, 1
  -- k_courant=1 → x = x_depuis_case(1, 320, 3) = 160 → barre verticale pleine hauteur.
  trouve = rect_avec bb, (r) -> r[1] == 160 and r[3] == 1 and r[4] == 240
  helpers.assertTrue trouve, "curseur vertical (x=160, largeur 1, hauteur 240)"

-- ===========================================================================
-- dessiner : un seul point.
-- ===========================================================================
push helpers.runTest "courbe : un seul point → aucune erreur, curseur présent", ->
  bb = nouveau_bb!
  res = Courbe.dessiner bb, 320, 240, {0}, {}, 0
  helpers.assertTrue res, "dessiner renvoie vrai"
  -- n=1 : aucun segment (rectangle 2x2 de courbe), mais le curseur k=0 est dessiné
  -- en x = largeur/2 = 160.
  trouve = rect_avec bb, (r) -> r[1] == 160 and r[3] == 1 and r[4] == 240
  helpers.assertTrue trouve, "curseur du point unique au centre"
  helpers.assertEqual #bb.cercles, 0, "aucun marqueur sans annotation"

-- ===========================================================================
-- dessiner : marqueurs pleins et anneaux aux bonnes coordonnées.
-- ===========================================================================
push helpers.runTest "courbe : marqueurs pleins (erreur/gaffe/occasion_manquee) et anneaux (grand_coup/brillant)", ->
  bb = nouveau_bb!
  -- domination {1, 0, -1} : 3 points en (8,232), (160,120), (312,8)
  -- (axe vertical inversé : +1 blancs en bas, -1 noirs en haut).
  -- {0,"erreur"}    → plein  au point 0 → (8, 232)
  -- {1,"grand_coup"}→ anneau au point 1 → (160, 120)
  -- {2,"excellent"} → PAS de marqueur (classe non critique)
  Courbe.dessiner bb, 320, 240, {1, 0, -1}, {
    {k: 0, classe: "erreur"}
    {k: 1, classe: "grand_coup"}
    {k: 2, classe: "excellent"}
  }, nil
  helpers.assertEqual #bb.cercles, 4, "deux marqueurs + disques blancs"
  plein = nil
  anneau = nil
  for c in *bb.cercles
    if c[1] == 8 and c[2] == 232 and c[3] == 3 and c[4] == Blitbuffer.COLOR_BLACK
      plein = c if c[5] == nil
    elseif c[1] == 160 and c[2] == 120 and c[3] == 3 and c[4] == Blitbuffer.COLOR_BLACK
      anneau = c if c[5] ~= nil and c[5] > 0
  helpers.assertTrue plein, "marqueur PLEIN (erreur) en (8,232) rayon 3, w=nil"
  helpers.assertTrue anneau, "marqueur ANNEAU (grand_coup) en (160,120) rayon 3, w>0"

push helpers.runTest "courbe : classe brillant dessinée en anneau au bon point", ->
  bb = nouveau_bb!
  Courbe.dessiner bb, 320, 240, {1, 0, -1}, {
    {k: 0, classe: "brillant"}
  }, nil
  helpers.assertEqual #bb.cercles, 2, "disque blanc + marqueur"
  c = bb.cercles[2]
  helpers.assertEqual c[1], 8, "x du marqueur brillant (point 0)"
  helpers.assertEqual c[2], 232, "y du marqueur brillant (dominant 1 → bas)"
  helpers.assertTrue c[5] ~= nil and c[5] > 0, "brillant → anneau (w > 0)"

push helpers.runTest "courbe : marqueur hors plage k ignoré (n=3, k=5)", ->
  bb = nouveau_bb!
  Courbe.dessiner bb, 320, 240, {1, 0, -1}, {
    {k: 5, classe: "erreur"}
  }, nil
  helpers.assertEqual #bb.cercles, 0, "k hors [0,n-1] ignoré"

-- ===========================================================================
-- dessiner : chaque segment a une épaisseur >= 2 (pas de zones remplies).
-- ===========================================================================
push helpers.runTest "courbe : les segments de la courbe sont des rectangles 2x2 (épaisseur 2, pointillés Bresenham)", ->
  bb = nouveau_bb!
  Courbe.dessiner bb, 320, 240, {1, -1}, {}, nil
  -- Au moins un paintRect 2x2 (segment) ; l'axe est 320x1, le segment est 2x2.
  trouve = rect_avec bb, (r) -> r[3] == 2 and r[4] == 2
  helpers.assertTrue trouve, "segment de courbe de taille 2x2"


push helpers.runTest "courbe : remplissage noir n=3 colonne point 1", ->
  bb = nouveau_bb!
  Courbe.dessiner bb, 320, 240, {1, 0, -1}, {}, nil
  -- colonne x=160 (point 1) : y_courbe = 120, hauteur jusqu'en bas
  trouve = false
  for r in *bb.rects
    if r[1] == 160 and r[3] == 1 and r[2] + r[4] == 240
      trouve = true
  helpers.assertTrue trouve, "paintRect noir largeur 1 de y_courbe au bas"

push helpers.runTest "courbe : remplissage n<2 absent", ->
  for n in *{0, 1}
    dom = if n == 1 then {0} else {}
    bb = nouveau_bb!
    Courbe.dessiner bb, 320, 240, dom, {}, nil
    gros = 0
    for r in *bb.rects
      if r[3] == 1 and r[4] > 2 and r[4] < 230
        gros += 1
    helpers.assertEqual gros, 0, "pas de remplissage pour n=" .. n

push helpers.runTest "courbe : zone noire proportionnelle à la domination des noirs", ->
  -- Axe vertical inversé : la zone noire est SOUS la courbe. Noirs dominants
  -- (-1) → courbe en haut → presque tout le tampon noir ; blancs dominants
  -- (+1) → courbe en bas → presque tout blanc. On mesure la surface noire
  -- des colonnes de remplissage (paintRect noirs de largeur 1).
  cas = {
    {dom: {-1, -1, -1}, seuil: 0.80, sens: ">", msg: "noirs écrasants → > 80 % noir"}
    {dom: {1, 1, 1}, seuil: 0.20, sens: "<", msg: "blancs écrasants → < 20 % noir"}
  }
  for c in *cas
    bb = nouveau_bb!
    Courbe.dessiner bb, 320, 240, c.dom, {}, nil
    colonnes = 0
    surface = 0
    for r in *bb.rects
      if r[3] == 1 and r[5] == Blitbuffer.COLOR_BLACK
        colonnes += 1
        surface += r[4]
    helpers.assertTrue colonnes > 0, "des colonnes de remplissage existent (" .. c.msg .. ")"
    ratio = surface / (colonnes * 240)
    if c.sens == ">"
      helpers.assertTrue ratio > c.seuil, c.msg .. " (ratio=" .. string.format("%.3f", ratio) .. ")"
    else
      helpers.assertTrue ratio < c.seuil, c.msg .. " (ratio=" .. string.format("%.3f", ratio) .. ")"

push helpers.runTest "courbe : marqueur précédé d'un disque blanc", ->
  bb = nouveau_bb!
  Courbe.dessiner bb, 320, 240, {1, 0, -1}, {{k: 0, classe: "erreur"}}, nil
  -- premier cercle blanc rayon 4, puis noir rayon 3
  helpers.assertTrue #bb.cercles >= 2, "au moins 2 cercles"
  helpers.assertEqual bb.cercles[1][3], 4, "disque blanc rayon RAYON+1 en premier"
  helpers.assertEqual bb.cercles[2][3], 3, "marqueur noir ensuite"

if not helpers.report results
  os.exit 1
print "All tests passed"

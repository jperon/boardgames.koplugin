-- bg_courbe.moon
-- Dessin pur de la courbe de domination d'une partie analysée. Ne requiert que
-- ffi/blitbuffer pour les constantes de couleur (recevables via un faux en
-- test) ; le Blitbuffer (bb) est reçu en argument. Aucun autre require de
-- KOReader. (Tâche 21, lot 3 — analyse de parties.)
--
-- =========================================================================
-- API
-- =========================================================================
-- Courbe.dessiner bb, largeur, hauteur, domination, annotations, k_courant -> vrai
--      ligne de domination [-1,1] (joueur 1/blancs EN BAS, joueur 2/noirs EN
--      HAUT), axe 0, marqueurs des coups critiques, curseur sur le point
--      k_courant (0..n-1). La zone noire est celle SOUS la courbe : elle est
--      donc grande quand les noirs dominent (courbe haute) et petite quand les
--      blancs dominent (courbe basse).
-- Courbe.case_depuis_x x, largeur, n -> k   -- toucher -> indice de point
-- Courbe.x_depuis_case k, largeur, n -> x   -- indice de point -> centre x
--
-- Primitives : uniquement Blitbuffer.paintRect / paintCircle (une ligne oblique
-- est une suite de petits paintRect — algorithme de Bresenham). Aucun require de
-- KOReader en dehors de ffi/blitbuffer.
-- =========================================================================
import floor, max, min, abs from math

local Blitbuffer
ok, Blitbuffer = pcall require, "ffi/blitbuffer"
unless type(Blitbuffer) == "table"
  Blitbuffer = {}
Blitbuffer.COLOR_BLACK  or= 0x000000
Blitbuffer.COLOR_WHITE  or= 0xFFFFFF
Blitbuffer.COLOR_GRAY   or= 0x888888
Blitbuffer.COLOR_GRAY_D or= 0xDDDDDD
Blitbuffer.COLOR_GREEN  or= 0x00FF00

-- La liste des classes critiques et leur ordre proviennent de bg_analyse ; un
-- marqueur n'est dessiné que pour ces classes.
Analyse = require "bg_analyse"
CRITIQUES = Analyse.CRITIQUES

Courbe = {}

-- Marge (px) autour de la courbe dans la largeur, et en haut/bas de la hauteur.
MARGE = 8
-- Rayon des marqueurs et épaisseur minimale (2 px) des segments de courbe.
RAYON = 3
EPAISSEUR = 2
-- Épaisseur d’un anneau (marqueur de type « grand coup » / « brillant »).
ANNEAU = 1
-- Couleurs (lisibles noir sur blanc / blanc sur noir sur e-ink).
COULEUR_COURBE = Blitbuffer.COLOR_BLACK
COULEUR_AXE = Blitbuffer.COLOR_GRAY_D
COULEUR_CURSEUR = Blitbuffer.COLOR_GRAY

-- Disque plein pour ces classes critiques (lisibles en B/N).
PLEIN = {erreur: true, gaffe: true, occasion_manquee: true}

-- Appartenance à une liste (moon 0.8 n’a pas d’opérateur `in`).
est_dans = (liste, valeur) ->
  for _, v in ipairs liste
    return true if v == valeur
  false

-- y en pixels d’une valeur de domination d ∈ [-1,1] : +1 (blancs) en BAS
-- (y_bot), -1 (noirs) en HAUT (y_top). La zone noire étant dessinée SOUS la
-- courbe (de la courbe jusqu'au bas du tampon), une domination noire (courbe
-- haute) remplit presque tout le tampon, une domination blanche (courbe basse)
-- presque rien.
y_depuis_valeur = (d, hauteur) ->
  y_top = MARGE
  y_bot = hauteur - MARGE
  floor y_top + (1 + d) / 2 * (y_bot - y_top)

-- Segment de droite (Bresenham) de épaisseur epaisseur, dessiné comme une suite
-- de petits paintRect (convenant à tout Blitbuffer raster).
ligne = (bb, x0, y0, x1, y1, couleur, epaisseur) ->
  epaisseur = max 1, floor epaisseur
  x0 = floor x0
  y0 = floor y0
  x1 = floor x1
  y1 = floor y1
  dx = abs(x1 - x0)
  dy = -abs(y1 - y0)
  sx = if x0 < x1 then 1 else -1
  sy = if y0 < y1 then 1 else -1
  err = dx + dy
  x, y = x0, y0
  while true
    bb\paintRect x, y, epaisseur, epaisseur, couleur
    if x == x1 and y == y1
      break
    e2 = 2 * err
    if e2 >= dy
      err += dy
      x += sx
    if e2 <= dx
      err += dx
      y += sy

-- x en pixels du centre du point d’indice k ∈ [0, n-1]. n points répartis
-- uniformément de gauche à droite avec une marge ; n <= 1 : point centré.
Courbe.x_depuis_case = (k, largeur, n) ->
  util = max 0, largeur - 2 * MARGE
  if n <= 1
    return largeur / 2
  MARGE + k * util / (n - 1)

-- Indice du point d’abscissa x, borné à [0, n-1]. n = 1 : toujours 0.
Courbe.case_depuis_x = (x, largeur, n) ->
  util = max 0, largeur - 2 * MARGE
  if n <= 1
    return 0
  pas = util / (n - 1)
  k = floor((x - MARGE) / pas + 0.5)
  max 0, min(n - 1, k)

-- Dessine la courbe. renvoie vrai.
Courbe.dessiner = (bb, largeur, hauteur, domination, annotations, k_courant) ->
  n = #(domination or {})
  -- Remplissage noir : de la courbe jusqu'au bas du tampon (zone des noirs).
  if n >= 2
    x_first = Courbe.x_depuis_case 0, largeur, n
    x_last = Courbe.x_depuis_case n - 1, largeur, n
    util = max 0, largeur - 2 * MARGE
    pas = util / (n - 1)
    for x = floor(x_first), floor(x_last)
      k = floor((x - MARGE) / pas)
      if k < 0
        k = 0
      if k > n - 2
        k = n - 2
      x0 = Courbe.x_depuis_case k, largeur, n
      x1 = Courbe.x_depuis_case k + 1, largeur, n
      y0 = y_depuis_valeur domination[k + 1], hauteur
      y1 = y_depuis_valeur domination[k + 2], hauteur
      t = 0
      if x1 != x0
        t = (x - x0) / (x1 - x0)
      yc = y0 + (y1 - y0) * t
      bb\paintRect x, floor(yc), 1, hauteur - floor(yc), COULEUR_COURBE
  -- Axe zéro : ligne horizontale fine au milieu (dessiné après remplissage).
  bb\paintRect 0, floor(hauteur / 2), largeur, 1, COULEUR_AXE
  -- Courbe : segments droits entre points consécutifs.
  if n >= 2
    for k = 0, n - 2
      x0 = Courbe.x_depuis_case k, largeur, n
      y0 = y_depuis_valeur domination[k + 1], hauteur
      x1 = Courbe.x_depuis_case k + 1, largeur, n
      y1 = y_depuis_valeur domination[k + 2], hauteur
      ligne bb, x0, y0, x1, y1, COULEUR_COURBE, EPAISSEUR
  -- Curseur : barre verticale sur le point k_courant (0..n-1), liseré blanc.
  if k_courant != nil and k_courant >= 0 and k_courant < n
    xc = floor Courbe.x_depuis_case k_courant, largeur, n
    bb\paintRect xc - 1, 0, 1, hauteur, Blitbuffer.COLOR_WHITE
    bb\paintRect xc, 0, 1, hauteur, COULEUR_CURSEUR
  -- Marqueurs des coups critiques (disque blanc puis marqueur).
  if n >= 1
    for a in *(annotations or {})
      classe = a.classe
      if classe and est_dans(CRITIQUES, classe) and a.k != nil and a.k >= 0 and a.k < n
        cx = Courbe.x_depuis_case a.k, largeur, n
        cy = y_depuis_valeur domination[a.k + 1], hauteur
        bb\paintCircle floor(cx), floor(cy), RAYON + 1, Blitbuffer.COLOR_WHITE
        if PLEIN[classe]
          bb\paintCircle floor(cx), floor(cy), RAYON, COULEUR_COURBE
        else
          bb\paintCircle floor(cx), floor(cy), RAYON, COULEUR_COURBE, ANNEAU
  true

Courbe
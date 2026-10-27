-- bg_traversal_rendu.moon
-- Dessin du plateau de Traversal dans un Blitbuffer KOReader.
--
-- Source : docs/superpowers/specs/2026-10-20-traversal-design.md, §6
-- (representation de l'altitude : carte topographique, §6.1 a §6.7) et §7
-- (surcouche d'aide). Aucune interaction tactile ici, aucun `def` : ce
-- module ne fournit QUE des fonctions de dessin (lot 2 du §12 du spec).
--
-- Module quasi pur : seul `Blitbuffer` (constructions, couleurs) est requis
-- au chargement ; `ui/font` et `ui/rendertext` ne sont requis qu'a
-- l'interieur de `Rendu.texte`, remplace par un enregistreur dans les tests.
--
-- Conventions (spec §2 et §6) : `x` 1..10 de gauche a droite, `y` 1..10 de
-- haut en bas ; la case moteur (x, y) occupe ((x-1)*u, (y-1)*u, u, u) dans
-- un tampon de 10u x 10u. `ctx.orientation` vraie = rotation de 180 degres :
-- la case moteur (x, y) est dessinee en (11-x, 11-y) ; les chiffres restent
-- droits et a leur place relative (spec §6.6).
--
-- API :
--   Rendu.GRIS                      -- {0xEE, 0xBB, 0x88, 0x55, 0x33}
--   Rendu.palier h, hmax            -- 0..4 = floor(5*h/(hmax+1)), 0 si hmax = 0
--   Rendu.bande h                   -- floor(h/2)
--   Rendu.fond bb, u, ctx, jeu, opts -- fond 10u x 10u mis en cache
--   Rendu.dessiner bb, u, ctx, jeu, opts -- blit du fond, puis pieces et aide
--   Rendu.texte bb, x, y, taille, texte, couleur -- rendu de texte (remplacable)
--   Rendu.glyphe u, n, v_fond, fonce, nuit -- chiffre en cache, colle par blitFrom
--   Rendu.reinitialiser ()          -- vide les caches (tests)
--   Rendu.constructions             -- nombre de reconstructions du fond (tests)
--
-- `jeu` fournit `jeu\hauteur x, y` (0..16) et `jeu\piece x, y`
-- ({type: "explorateur"|"avant_garde"|"sentinelle", camp: 1|2} ou nil).
-- `ctx` vaut {nuit, orientation}. `opts` vaut {mode, selection, dests,
-- attaques, sorties, camp_sortie, dernier} :
--   mode : "chiffres" | "relief" | "chiffres_relief" (defaut)
--   selection : {x, y} (cadre epais)
--   dests : liste de {x, y, reste, special} (special = coup d'Explorateur)
--   attaques : liste de {x, y, reste}
--   sorties : liste de colonnes x (chevron sur la rangee de sortie du camp
--     `opts.camp_sortie`, 1 = sortie par y = 1)
--   dernier : {x1, y1, x2, y2} (cadre gris sur les deux cases)
-- Les entrees {x, y, ...} acceptent les formes positionnelles ({x, y} ou
-- {x1, y1, x2, y2}) comme les formes nommees ({x: x, y: y}).

Blitbuffer = require "ffi/blitbuffer"
import abs, floor, max, min from math
import concat from table

TAILLE = 10

Rendu = {}

-- Cinq paliers de gris, largement espaces pour survivre au dithering
-- (spec §6.3, decision D12). Utilises via Blitbuffer.Color8(v) ; en mode
-- nuit, la densite est inversee (0xFF - v).
Rendu.GRIS = {0xEE, 0xBB, 0x88, 0x55, 0x33}

Rendu.TAILLE = TAILLE

-- Palier de gris d'une hauteur h (spec §6.3) : floor(5*h/(hmax+1)), 0..4,
-- relatif a la carte (hmax = maximum de la carte) ; 0 si hmax = 0.
Rendu.palier = (h, hmax) ->
  return 0 if hmax == 0
  floor(5 * h / (hmax + 1))

-- Bande d'une hauteur h (spec §6.3) : floor(h/2). Une arete entre deux cases
-- orthogonalement adjacentes est une courbe si les bandes different.
Rendu.bande = (h) -> floor(h / 2)

-- Encre et papier (spec §6.3 : la trame est une densite d'encre, inversee
-- en mode nuit sur le meme principe que la base).
encre = (nuit) -> nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
papier = (nuit) -> nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE

-- Couleur de trame d'un palier (spec §6.3).
couleur_trame = (p, nuit) ->
  v = Rendu.GRIS[p + 1]
  v = 0xFF - v if nuit
  if Blitbuffer.Color8
    Blitbuffer.Color8 v
  else
    v

-- Couleur de texte contrastant avec la trame d'un palier (spec §6.3) :
-- encre si le palier p <= 2, papier sinon ; inversee en nuit ; en mode
-- "chiffres" (fond toujours blanc) : toujours l'encre noire (spec §6.4).
contraste = (p, nuit, seul) ->
  if seul
    return Blitbuffer.COLOR_BLACK
  fonce = p <= 2
  if nuit
    fonce = not fonce
  if fonce
    encre nuit
  else
    papier nuit

-- Rendu du texte, isole derriere une fonction REMPLACABLE : les tests la
-- substituent par un enregistreur (RenderText indisponible dans le faux
-- environnement). En production, police "scfont" compensee pour l'echelle
-- d'affichage (meme schema que les autres jeux via ui_common).
Rendu.texte = (bb, x, y, taille, texte, couleur) ->
  taille_police = taille
  ok_u, ui_common = pcall require, "ui_common"
  if ok_u and ui_common and ui_common.taille_px_vers_police
    taille_police = ui_common.taille_px_vers_police taille
  ok_f, Font = pcall require, "ui/font"
  return nil unless ok_f
  ok_r, RenderText = pcall require, "ui/rendertext"
  return nil unless ok_r
  face = Font\getFace "scfont", taille_police
  -- (x, y) est le coin HAUT-GAUCHE du texte ; renderUtf8Text attend la LIGNE
  -- DE BASE : on descend de la hauteur des chiffres (sans jambage), sinon le
  -- texte est dessiné au-dessus de sa zone (invisible dans un petit tampon).
  RenderText\renderUtf8Text bb, x, y + floor(taille * 0.85), face, texte, true, true, couleur
  true

-- Cache des chiffres (spec §6.3) : un petit Blitbuffer par (u, n, couleur),
-- construit une fois puis colle avec blitFrom. `v_fond` est la valeur de
-- gris du fond (0..255, stable pour la cle), `fonce` dit si le chiffre est
-- en encre (vrai) ou sur papier (faux), `nuit` le mode nuit effectif
-- (toujours faux en mode "chiffres", spec §6.4).
Rendu._glyphes = {}

Rendu.glyphe = (u, n, v_fond, fonce, nuit) ->
  cle = u .. "|" .. tostring(n) .. "|" .. tostring(v_fond) .. "|" .. tostring(fonce) .. "|" .. tostring(nuit)
  g = Rendu._glyphes[cle]
  return g if g
  taille = max 6, floor(u * 0.26)
  texte = tostring n
  larg = max 4, floor(taille * 0.7 * #texte) + 2
  haut = taille + 2
  g = Blitbuffer.new larg, haut
  if Blitbuffer.Color8
    g\fill Blitbuffer.Color8 v_fond
  else
    g\fill v_fond
  if fonce
    Rendu.texte g, 1, 1, taille, texte, encre nuit
  else
    Rendu.texte g, 1, 1, taille, texte, papier nuit
  Rendu._glyphes[cle] = g
  g

-- Cache du fond : {cle, bb}. Reconstruit quand (u, nuit, orientation, mode,
-- carte) change ; la carte est sa concatenation des 100 hauteurs.
Rendu._fond = nil
Rendu.constructions = 0

Rendu.reinitialiser = ->
  if Rendu._fond and Rendu._fond.bb and Rendu._fond.bb.free
    Rendu._fond.bb\free!
  Rendu._fond = nil
  Rendu._glyphes = {}
  Rendu.constructions = 0
  nil

hmax_de = (jeu) ->
  m = 0
  for y = 1, TAILLE
    for x = 1, TAILLE
      h = jeu\hauteur x, y
      m = h if h > m
  m

cle_carte = (jeu) ->
  parts = {}
  for y = 1, TAILLE
    for x = 1, TAILLE
      parts[#parts + 1] = tostring jeu\hauteur x, y
  concat parts, ","

-- Case moteur -> case ecran (spec §6.6 : 180 degres si oriente).
vers_ecran = (x, y, orient) ->
  if orient
    return TAILLE + 1 - x, TAILLE + 1 - y
  else
    return x, y

-- Epaisseur d'une courbe (spec §6.3) : 2 px, 4 px si la bande la plus haute
-- de l'arete est paire (courbe maitresse).
epaisseur_courbe = (haute) ->
  if haute % 2 == 0
    4
  else
    2

-- Fond (spec §6.3 et §6.4) : trame + courbes + chiffres dans un Blitbuffer
-- de 10u x 10u, mis en cache. `bb` n'est pas touche : seul le tampon de fond
-- est construit (puis renvoye) ; c'est `dessiner` qui le blitte.
Rendu.fond = (bb, u, ctx, jeu, opts) ->
  opts = opts or {}
  mode = opts.mode or "chiffres_relief"
  unless mode == "chiffres" or mode == "relief" or mode == "chiffres_relief"
    mode = "chiffres_relief"
  nuit = ctx.nuit and true or false
  orient = ctx.orientation and true or false
  cle = u .. "|" .. tostring(nuit) .. "|" .. tostring(orient) .. "|" .. mode .. "|" .. cle_carte(jeu)
  if Rendu._fond and Rendu._fond.cle == cle
    return Rendu._fond.bb
  Rendu.constructions += 1
  if Rendu._fond and Rendu._fond.bb and Rendu._fond.bb.free
    Rendu._fond.bb\free!
  fond = Blitbuffer.new TAILLE * u, TAILLE * u
  hmax = hmax_de jeu
  seul = mode == "chiffres"
  trait = encre nuit
  nuit_eff = nuit and not seul
  if seul
    fond\fill Blitbuffer.COLOR_WHITE
  -- Hauteur de la case MOTEUR affichée en case ÉCRAN (ex, ey) : la rotation
  -- est une involution, donc vers_ecran sert aussi d'inverse.
  h_ecran = (ex, ey) ->
    x, y = vers_ecran ex, ey, orient
    jeu\hauteur x, y
  -- Passe 1 : trame (ou chiffres seuls en mode « chiffres », spec §6.4).
  for ey = 1, TAILLE
    for ex = 1, TAILLE
      h = h_ecran ex, ey
      px = (ex - 1) * u
      py = (ey - 1) * u
      if seul
        g = Rendu.glyphe u, h, 0xFF, true, false
        fond\blitFrom g, px + 1, py + 1
      else
        fond\paintRect px, py, u, u, couleur_trame(Rendu.palier(h, hmax), nuit)
  unless seul
    -- Passe 2 : courbes de niveau (spec §6.3), calculées sur les voisins À
    -- L'ÉCRAN (haut et gauche de chaque case, plus bas et droite au bord du
    -- plateau) : la rotation à 180° est ainsi correcte sans cas particulier.
    -- Bordures incluses (bande > 0 = littoral).
    for ey = 1, TAILLE
      for ex = 1, TAILLE
        b = Rendu.bande h_ecran(ex, ey)
        px = (ex - 1) * u
        py = (ey - 1) * u
        bh = if ey == 1 then 0 else Rendu.bande h_ecran(ex, ey - 1)
        if bh != b
          fond\paintRect px, py, u, epaisseur_courbe(max b, bh), trait
        bg = if ex == 1 then 0 else Rendu.bande h_ecran(ex - 1, ey)
        if bg != b
          fond\paintRect px, py, epaisseur_courbe(max b, bg), u, trait
        if ey == TAILLE and b > 0
          e = epaisseur_courbe b
          fond\paintRect px, py + u - e, u, e, trait
        if ex == TAILLE and b > 0
          e = epaisseur_courbe b
          fond\paintRect px + u - e, py, e, u, trait
    -- Passe 3 : chiffre d'altitude en haut à gauche (spec §6.3), sauf en
    -- mode « relief » (spec §6.5 : relief seul, chiffre à l'appui long).
    if mode == "chiffres_relief"
      for ey = 1, TAILLE
        for ex = 1, TAILLE
          h = h_ecran ex, ey
          p = Rendu.palier h, hmax
          v = Rendu.GRIS[p + 1]
          v = 0xFF - v if nuit
          fonce = p <= 2
          fonce = not fonce if nuit
          g = Rendu.glyphe u, h, v, fonce, nuit
          -- Décalé de 7 px : au-delà des courbes (4 px au plus) et du cadre de
          -- sélection (encre + liseré), qui le masqueraient sinon.
          fond\blitFrom g, (ex - 1) * u + 7, (ey - 1) * u + 7
  if seul
    -- Grille fine de 1 px (spec §6.4).
    for i = 0, TAILLE
      gx = min i * u, TAILLE * u - 1
      fond\paintRect gx, 0, 1, TAILLE * u, Blitbuffer.COLOR_BLACK
      fond\paintRect 0, gx, TAILLE * u, 1, Blitbuffer.COLOR_BLACK
  Rendu._fond = {cle: cle, bb: fond}
  fond

-- Forme d'une piece, balayee en lignes horizontales : pentagone pointe en
-- haut (explorateur), losange (avant_garde), triangle pointe en haut
-- (sentinelle). `r` est le rayon interieur ; l'appelant trace d'abord la
-- forme elargie d'un pixel dans la couleur du cerne. `inverse` (joueur du
-- haut, ctx.pieces_tournees) retourne la forme de 180 degres : la ligne de
-- decalage dy est peinte en -dy (pointe vers le bas). Les trois formes sont
-- symetriques autour de l'axe vertical, donc ce miroir vertical vaut une
-- rotation de 180 degres.
forme = (bb, cx, cy, r, type, coul, inverse=false) ->
  for dy = -r, r
    span = 0
    if type == "avant_garde"
      span = r - abs(dy)
    elseif type == "sentinelle"
      span = floor(r * (dy + r) / (2 * r))
    else
      -- Explorateur : pentagone pointe en haut (epaules a -0.31r, base a
      -- +0.81r, demi-largeurs 0.95r aux epaules et 0.59r a la base).
      seuil = floor(-0.31 * r)
      bas = floor(0.81 * r)
      if dy < seuil
        span = floor(0.95 * r * (dy + r) / max(1, seuil + r))
      elseif dy <= bas
        span = floor(0.95 * r - 0.36 * r * (dy - seuil) / max(1, bas - seuil))
      else
        span = floor(0.59 * r)
    if span >= 0
      yy = inverse and cy - dy or cy + dy
      bb\paintRect cx - span, yy, 2 * span + 1, 1, coul
  nil

-- Acces tolerants aux deux formes d'entrees {x, y} : positionnelles ou nommees.
entree_x = (c) -> c.x or c[1]
entree_y = (c) -> c.y or c[2]

-- Dessin complet (spec §6 et §7) : blit du fond (construit une fois, spec
-- §6.3), puis pieces centrees (rayon ~0.30u, DOUBLE CERNE : anneau exterieur
-- ~2 px de la couleur opposee au cerne interieur, cerne interieur ~2 px de
-- la couleur opposee au remplissage — blanche : papier/encre/papier, noire :
-- encre/papier/encre — pour rester lisibles sur fond clair comme sombre),
-- puis aide (point plein + reste, losange creux, anneau, chevron, cadres).
Rendu.dessiner = (bb, u, ctx, jeu, opts) ->
  opts = opts or {}
  fond = Rendu.fond bb, u, ctx, jeu, opts
  bb\blitFrom fond, 0, 0
  nuit = ctx.nuit and true or false
  orient = ctx.orientation and true or false
  mode = opts.mode or "chiffres_relief"
  seul = mode == "chiffres"
  trait = encre nuit
  clair = papier nuit
  hmax = hmax_de jeu
  centre_x = (ex) -> floor((ex - 1) * u + u / 2)
  centre_y = (ey) -> floor((ey - 1) * u + u / 2)
  -- Selection : cadre epais (spec §7), dessine AVANT les pieces pour que son
  -- lisere ne morde pas sur la piece selectionnee.
  if opts.selection
    sx, sy = vers_ecran entree_x(opts.selection), entree_y(opts.selection), orient
    -- Cadre d'encre au bord de la case, doublé d'un liseré papier à
    -- l'intérieur : le liseré le distingue des courbes de niveau, et le
    -- chiffre d'altitude (décalé de 7 px) reste dégagé.
    e = max 3, floor(u / 16)
    m = 0
    cadre = (r, ep, coul) ->
      px = (sx - 1) * u + r
      py = (sy - 1) * u + r
      l = u - 2 * r
      bb\paintRect px, py, l, ep, coul
      bb\paintRect px, py + l - ep, l, ep, coul
      bb\paintRect px, py, ep, l, coul
      bb\paintRect px + l - ep, py, ep, l, coul
    cadre m, e, trait
    cadre m + e, 2, clair
  -- Pieces (tournees de 180 degres pour le joueur du haut).
  tourne = ctx.pieces_tournees and true or false
  for y = 1, TAILLE
    for x = 1, TAILLE
      p = jeu\piece x, y
      if p
        ex, ey = vers_ecran x, y, orient
        cx = centre_x ex
        cy = centre_y ey
        r = max 1, floor(0.30 * u)
        -- Double cerne (~2 px chacun) : exterieur oppose au cerne
        -- interieur, interieur oppose au remplissage.
        if p.camp == 1
          forme bb, cx, cy, r + 4, p.type, clair, tourne
          forme bb, cx, cy, r + 2, p.type, trait, tourne
          forme bb, cx, cy, r, p.type, clair, tourne
        else
          forme bb, cx, cy, r + 4, p.type, trait, tourne
          forme bb, cx, cy, r + 2, p.type, clair, tourne
          forme bb, cx, cy, r, p.type, trait, tourne
  -- Dernier coup : cadre gris sur les deux cases (spec §7).
  if opts.dernier
    gris = Blitbuffer.COLOR_GRAY or Blitbuffer.COLOR_DARK_GRAY or Blitbuffer.COLOR_GRAY_8 or 0x888888
    d = opts.dernier
    x1 = d.x1 or d[1]
    y1 = d.y1 or d[2]
    x2 = d.x2 or d[3]
    y2 = d.y2 or d[4]
    for c in *{{x1, y1}, {x2, y2}}
      ex, ey = vers_ecran c[1], c[2], orient
      px = (ex - 1) * u
      py = (ey - 1) * u
      e = 2
      bb\paintRect px, py, u, e, gris
      bb\paintRect px, py + u - e, u, e, gris
      bb\paintRect px, py, e, u, gris
      bb\paintRect px + u - e, py, e, u, gris
  -- Destinations et attaques (spec §7) : point plein de rayon u/8 + chiffre
  -- du reste en bas a droite, losange creux pour les coups speciaux de
  -- l'Explorateur, anneau evide + reste pour les attaques.
  rp = max 1, floor(u / 8)
  reste_en = (dx, dy, ex, ey, r, coul) ->
    if r
      t = max 6, floor(u * 0.20)
      Rendu.texte bb, (ex - 1) * u + u - t - 1, ey * u - t - 1, t, tostring(r), coul
  if opts.dests
    for d in *opts.dests
      dx = entree_x d
      dy = entree_y d
      ex, ey = vers_ecran dx, dy, orient
      cx = centre_x ex
      cy = centre_y ey
      coul = contraste Rendu.palier(jeu\hauteur(dx, dy), hmax), nuit, seul
      special = d.special or d[4]
      if special
        for k = 0, rp
          bb\paintRect cx - rp + k, cy - k, 1, 1, coul
          bb\paintRect cx + rp - k, cy - k, 1, 1, coul
          bb\paintRect cx - rp + k, cy + k, 1, 1, coul
          bb\paintRect cx + rp - k, cy + k, 1, 1, coul
      else
        bb\paintCircle cx, cy, rp, coul
      reste_en dx, dy, ex, ey, d.reste or d[3], coul
  if opts.attaques
    for a in *opts.attaques
      ax = entree_x a
      ay = entree_y a
      ex, ey = vers_ecran ax, ay, orient
      cx = centre_x ex
      cy = centre_y ey
      coul = contraste Rendu.palier(jeu\hauteur(ax, ay), hmax), nuit, seul
      bb\paintCircle cx, cy, rp, coul, 1
      reste_en ax, ay, ex, ey, a.reste or a[3], coul
  -- Sorties : petit chevron vers le bord de sortie, sur la case de la
  -- rangee de sortie de chaque colonne (spec §7).
  if opts.sorties and #opts.sorties > 0
    camp = opts.camp_sortie or 1
    ys = camp == 1 and 1 or TAILLE
    for col in *opts.sorties
      ex, ey = vers_ecran col, ys, orient
      cx = centre_x ex
      cy = centre_y ey
      m = max 1, floor(u / 24)
      for k = 0, 2
        larg = 0
        y0 = 0
        if camp == 1
          larg = (2 * k + 1) * m
          y0 = cy - m - k * 2 * m
        else
          larg = (5 - 2 * k) * m
          y0 = cy + k * 2 * m
        bb\paintRect floor(cx - larg / 2), y0, larg, m, trait
  true

Rendu

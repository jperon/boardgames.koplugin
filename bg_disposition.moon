-- bg_disposition.moon
-- Fondation partagee : calcul de la disposition d'un plateau de jeu de
-- societe sur un ecran KOReader. Logique PURE (aucun require KOReader), donc
-- testable sans emulateur.
--
--   Disposition.calculer {
--     ecran_w, ecran_h     -- dimensions de l'ecran (pixels)
--     colonnes, lignes     -- dimensions du plateau en cases (8x8, 8x16…)
--     nb_boutons           -- nombre de boutons de la barre (4..10)
--     taille_min_icone     -- cote minimale d'une icone (pixels)
--     taille_max_icone     -- cote maximale d'une icone (pixels)
--     marge                -- marge autour de l'ecran (pixels)
--   }
--   -> {
--     plateau: {x, y, w, h, u}        -- cases carrées de cote `u`, en haut à gauche
--     barre:   {x, y, w, h, orientation, cols, lignes, icone}
--     texte:   {x, y, w, h}           -- reste de la bande libre pour le texte d'état
--     reduit:  vrai|faux              -- plateau réduit (strict nécessaire) ?
--     marge:   marge utilisée
--   }
--
-- Principes (spec docs/superpowers/specs/2026-10-10-ui-commune-design.md) :
--   * le plateau est le PLUS GRAND possible : u = floor(min((ecran_w-2m)/colonnes,
--     (ecran_h-2m)/lignes)), aligné en haut à gauche avec la marge ;
--   * l'espace libre est la plus grande bande restante (sous le plateau si
--     elle est plus grande que celle de droite, sinon à droite) ;
--   * la barre y est posée en LIGNE si la bande est horizontale, en COLONNE si
--     elle est verticale ; la taille d'une icône est
--     clamp(taille_min_icone, taille naturelle, taille_max_icone) ; si
--     taille_max_icone < taille_min_icone, c'est taille_min_icone qui l'emporte
--     (le minimum prime : une icône reste utilisable) ;
--   * quand les icônes sont plus petites que la bande, la barre est ALIGNÉE :
--     à gauche (bande en ligne) ou en haut (bande en colonne), à la marge ;
--   * le texte d'état prend le reste de la bande (il gagne l'espace libéré par
--     le plafond de taille d'icône) ;
--   * cas limite : si la bande ne permet pas une icône ≥ taille_min_icone, le
--     plateau est réduit du STRICT nécessaire (reduit = vrai).
--
-- Aide : Disposition.bouton_rect dispos, index -> {x, y, w, h} du bouton
-- `index` (1..nb_boutons, ordre de remplissage de la grille de la barre). Sert
-- au routage des taps et au calcul des coordonnées de fumée.
import floor, min, max from math

Disposition = {}

Disposition.defauts = {
  marge: 8
  colonnes: 8
  lignes: 8
  nb_boutons: 4
  taille_min_icone: 40
  taille_max_icone: 64
}

-- Rectangle du plateau, en haut à gauche à la marge, pour une taille de case u.
plateau_rect = (opts, u) ->
  {x: opts.marge, y: opts.marge, w: opts.colonnes * u, h: opts.lignes * u, u: u}

-- Les deux bandes libres candidates et la plus grande (et son orientation).
bandes = (opts, pr) ->
  droite_ok = opts.ecran_w - (pr.x + pr.w) - opts.marge
  bas_ok = opts.ecran_h - (pr.y + pr.h) - opts.marge
  bande_bas = {
    x: opts.marge
    y: pr.y + pr.h
    w: opts.ecran_w - 2 * opts.marge
    h: max 0, bas_ok
    a: (opts.ecran_w - 2 * opts.marge) * max(0, bas_ok)
    orientation: "ligne"
  }
  bande_droite = {
    x: pr.x + pr.w
    y: opts.marge
    w: max 0, droite_ok
    h: opts.ecran_h - 2 * opts.marge
    a: max(0, droite_ok) * (opts.ecran_h - 2 * opts.marge)
    orientation: "colonne"
  }
  if bande_bas.a >= bande_droite.a then bande_bas, "ligne" else bande_droite, "colonne"

-- Grille des icones dans la bande : {fits, cols, lignes, icone}.
-- Une icône est clamp(taille_min_icone, taille naturelle, taille_max_icone) :
-- jamais < min, jamais > max ; si max < min, le minimum l'emporte. La grille
-- elle-même est dimensionnée sur taille_min_icone (une icône minimale doit
-- tenir), donc cols/lignes ne dépendent pas du plafond.
grille = (opts, bande, orient) ->
  tmin = opts.taille_min_icone
  tmax = opts.taille_max_icone
  n = opts.nb_boutons
  if orient == "ligne"
    cols_max = max 1, floor(bande.w / tmin)
    cols = min n, cols_max
    lignes = math.ceil n / cols_max
    if bande.w < tmin or lignes * tmin > bande.h
      {fits: false}
    else
      brut = max tmin, min(floor(bande.w / cols), floor(bande.h / lignes))
      icone = max tmin, min tmax, brut
      {fits: true, cols: cols, lignes: lignes, icone: icone}
  else
    lignes_max = max 1, floor(bande.h / tmin)
    lignes = min n, lignes_max
    cols = math.ceil n / lignes_max
    if bande.h < tmin or cols * tmin > bande.w
      {fits: false}
    else
      brut = max tmin, min(floor(bande.h / lignes), floor(bande.w / cols))
      icone = max tmin, min tmax, brut
      {fits: true, cols: cols, lignes: lignes, icone: icone}

-- Grille complete pour un plateau de case u : bande + grille (ou nil si la
-- bande de ce u ne convient pas).
mise_en_page = (opts, u) ->
  pr = plateau_rect opts, u
  bande, orient = bandes opts, pr
  g = grille opts, bande, orient
  if g.fits
    {pr: pr, bande: bande, orient: orient, cols: g.cols, lignes: g.lignes, icone: g.icone}
  else
    nil

fusion = (a, b) ->
  r = {}
  r[k] = v for k, v in pairs a
  r[k] = v for k, v in pairs b
  r

Disposition.calculer = (opts={}) ->
  opts = fusion Disposition.defauts, opts
  m = opts.marge
  -- Plateau maximal.
  u = floor min((opts.ecran_w - 2 * m) / opts.colonnes, (opts.ecran_h - 2 * m) / opts.lignes)
  u = max 1, u
  -- Barre et texte dans la bande libre ; si la bande du plateau maximal ne
  -- convient pas, on réduit u du strict nécessaire.
  mp = mise_en_page opts, u
  reduit = false
  if not mp
    u2 = u - 1
    while u2 > 0
      mp = mise_en_page opts, u2
      break if mp
      u2 -= 1
    reduit = true
    mp = mp or mise_en_page opts, u
  bp = mp.pr
  plateau = {x: bp.x, y: bp.y, w: bp.w, h: bp.h, u: bp.u}
  orient = mp.orient
  icone = mp.icone
  cols, lignes = mp.cols, mp.lignes
  bande = mp.bande
  barre, texte = nil, nil
  if orient == "ligne"
    barre = {x: bande.x, y: bande.y, w: cols * icone, h: lignes * icone, orientation: "ligne", cols: cols, lignes: lignes, icone: icone}
    texte = {x: bande.x, y: bande.y + lignes * icone, w: bande.w, h: max(0, bande.h - lignes * icone)}
  else
    -- Bande verticale : la colonne d'icones est empilee en HAUT de la bande ;
    -- le texte d'etat est place SOUS la colonne, sur toute la largeur de la
    -- bande (encadre de la marge). La fin `... - marge` borne le bas au bord
    -- bas de la bande (ecran_h - marge). Si la colonne occupe toute la
    -- hauteur, le texte n'a plus de place : texte.h = 0 (la base le signale).
    barre = {x: bande.x, y: bande.y, w: cols * icone, h: lignes * icone, orientation: "colonne", cols: cols, lignes: lignes, icone: icone}
    tx = bande.x + m
    ty = bande.y + lignes * icone + m
    texte = {x: tx, y: ty, w: max(0, bande.w - 2 * m), h: max(0, bande.y + bande.h - ty)}
  {
    plateau: plateau
    barre: barre
    texte: texte
    reduit: reduit
    marge: m
  }

-- Rectangle du bouton `i` (1..nb_boutons) dans la grille de la barre.
-- ordre de remplissage : ligne -> rangs successifs gauche→droite puis de
-- haut en bas ; colonne -> colonnes successives haut→bas puis de gauche à
-- droite (coherence avec l'affichage et le routage des taps).
Disposition.bouton_rect = (dispos, i) ->
  b = dispos.barre
  icone = b.icone
  c, r = nil, nil
  if b.orientation == "ligne"
    c = (i - 1) % b.cols
    r = floor (i - 1) / b.cols
  else
    c = floor (i - 1) / b.lignes
    r = (i - 1) % b.lignes
  {x: b.x + c * icone, y: b.y + r * icone, w: icone, h: icone}

{
  :Disposition
}
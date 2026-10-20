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
--     texte_min_h          -- hauteur minimale NECESSAIRE au texte d'etat (defaut 0)
--     texte_min_w          -- largeur minimale NECESSAIRE au texte d'etat (defaut 0)
--   }
--   -> {
--     plateau: {x, y, w, h, u}        -- cases carrées de cote `u`, en haut à gauche
--     barre:   {x, y, w, h, orientation, cols, lignes, icone, mode}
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
--   * le texte d'état est ADJACENT au plateau (haut de la bande en ligne,
--     gauche de la bande en colonne), à la marge près ; la barre est repoussée
--     à l'extrémité OPPOSÉE de la bande (bas en ligne, droite en colonne),
--     pour éviter les appuis involontaires : les boutons sont plus loin du
--     plateau que le texte ;
--   * quand les icônes sont plus petites que la bande, la barre reste ALIGNÉE :
--     à gauche (bande en ligne) ou en haut (bande en colonne), à la marge ;
--   * le texte d'état prend le reste de la bande (il gagne l'espace libéré par
--     le plafond de taille d'icône) ;
--   * PRIORITÉ ABSOLUE au plateau : il n'est réduit QUE si la barre d'icônes
--     ne tient pas du tout à sa taille MINIMALE (bande < taille_min_icone) ;
--     les minima du TEXTE ne participent JAMAIS à ce test (sinon la place
--     demandée par le texte rétrécirait le plateau : bug de la rithmomachie
--     8x16 en portrait). `reduit = vrai` uniquement dans ce cas ;
--   * place minimale du texte : une fois `u` fixé, la bande libre est répartie
--     entre texte et boutons. Quand l'appelant impose `texte_min_h` et/ou
--     `texte_min_w`, on évalue en plus un candidat « superposé » (texte sur
--     toute la largeur en HAUT de la bande verticale, icônes en grille en bas ;
--     symétriquement texte à GAUCHE et icônes à droite en bande horizontale).
--     On retient d'abord, parmi les candidats qui RESPECTENT les minima, celui
--     à la PLUS GRANDE icône ; à icône égale, « côte à côte » (la disposition
--     historique) l'emporte. Si AUCUN ne les respecte, on prend le candidat le
--     PLUS PROCHE des minima : score = min(1, texte.w / texte_min_w) ×
--     min(1, texte.h / texte_min_h), un minimum nul n'imposant rien (son
--     facteur vaut 1). À score égal (à 1 % près), la plus grande icône
--     l'emporte, puis « côte à côte ». Le texte est alors plus petit que
--     souhaité, le plateau reste maximal. Sans minima (0 / 0 par défaut), seul
--     « côte à côte » est évalué : comportement historique strictement
--     inchangé. `barre.mode` dit lequel est retenu ("cote" | "superpose") ;
--   * cas limite : si la bande ne permet pas une icône ≥ taille_min_icone, le
--     plateau est réduit du STRICT nécessaire (reduit = vrai).
--
-- Aide : Disposition.bouton_rect dispos, index -> {x, y, w, h} du bouton
-- `index` (1..nb_boutons, ordre de remplissage de la grille de la barre). Sert
-- au routage des taps et au calcul des coordonnées de fumée.
import floor, min, max, ceil, abs from math

Disposition = {}

Disposition.defauts = {
  marge: 8
  colonnes: 8
  lignes: 8
  nb_boutons: 4
  taille_min_icone: 40
  taille_max_icone: 64
  texte_min_h: 0
  texte_min_w: 0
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

fusion = (a, b) ->
  r = {}
  r[k] = v for k, v in pairs a
  r[k] = v for k, v in pairs b
  r

-- Rectangle de la barre et du texte pour le candidat « cote a cote » (la
-- disposition historique) : le texte est du cote du plateau, la barre calée a
-- l'extremite OPPOSEE de la bande.
cote_a_cote = (opts, bande, orient, g) ->
  m = opts.marge
  if orient == "ligne"
    -- Bande horizontale : texte en HAUT de la bande, barre en BAS, alignee a
    -- gauche.
    barre = {
      x: bande.x
      y: bande.y + bande.h - g.lignes * g.icone
      w: g.cols * g.icone
      h: g.lignes * g.icone
      orientation: "ligne"
      cols: g.cols
      lignes: g.lignes
      icone: g.icone
      mode: "cote"
    }
    return {barre: barre, texte: {x: bande.x, y: bande.y, w: bande.w, h: max(0, bande.h - g.lignes * g.icone)}}
  -- Bande verticale : texte a GAUCHE de la bande (entre le plateau et la
  -- barre), barre calée au bord DROIT et en haut.
  barre = {
    x: bande.x + bande.w - g.cols * g.icone
    y: bande.y
    w: g.cols * g.icone
    h: g.lignes * g.icone
    orientation: "colonne"
    cols: g.cols
    lignes: g.lignes
    icone: g.icone
    mode: "cote"
  }
  {barre: barre, texte: {x: bande.x + m, y: bande.y, w: max(0, bande.w - g.cols * g.icone - 2 * m), h: bande.h}}

-- Le texte d'etat a-t-il au moins la place demandee ? Avec les defauts
-- (0 / 0), c'est toujours vrai : le comportement historique est preserve.
texte_suffisant = (opts, texte) ->
  texte.w >= opts.texte_min_w and texte.h >= opts.texte_min_h

-- Candidat « superpose » en bande VERTICALE : le texte occupe le HAUT de la
-- bande sur toute sa largeur (au moins texte_min_h de haut, adjacent au
-- plateau), les icones forment une GRILLE en BAS de la bande, sur toute sa
-- largeur, avec k colonnes (k = 1..nb_boutons) et un remplissage par RANGEES
-- (orientation "ligne", pour que bouton_rect reste coherent). On retient le k
-- qui donne la plus grande icone ; a icone egale, le plus grand k (barre la
-- plus plate, la moins gourmande en hauteur). nil si aucune grille minimale ne
-- tient. Le candidat est construit MEME si la bande est plus etroite que
-- texte_min_w : il ne respecte alors pas le minimum, mais le repli
-- « le plus proche des minima » doit pouvoir le comparer a « cote a cote ».
superpose_colonne = (opts, bande) ->
  tmin, tmax, n = opts.taille_min_icone, opts.taille_max_icone, opts.nb_boutons
  dispo_h = bande.h - min(bande.h, opts.texte_min_h)
  meilleur = nil
  for k = 1, n
    lignes = ceil n / k
    naturelle = min floor(bande.w / k), floor(dispo_h / lignes)
    if naturelle >= tmin
      icone = max tmin, min(tmax, naturelle)
      if not meilleur or icone >= meilleur.icone
        meilleur = {cols: k, lignes: lignes, icone: icone}
  return nil if not meilleur
  w = meilleur.cols * meilleur.icone
  h = meilleur.lignes * meilleur.icone
  barre = {
    x: bande.x + bande.w - w
    y: bande.y + bande.h - h
    w: w
    h: h
    orientation: "ligne"
    cols: meilleur.cols
    lignes: meilleur.lignes
    icone: meilleur.icone
    mode: "superpose"
  }
  {barre: barre, texte: {x: bande.x, y: bande.y, w: bande.w, h: bande.h - h}}

-- Candidat « superpose » en bande HORIZONTALE (symetrique) : le texte occupe
-- la GAUCHE de la bande sur toute sa hauteur (au moins texte_min_w de large,
-- adjacent au plateau), les icones forment une grille a DROITE, sur toute la
-- hauteur, avec `lignes` rangees et un remplissage par RANGEES. On retient le
-- nombre de rangees qui donne la plus grande icone ; a icone egale, le plus
-- grand nombre de rangees. Comme superpose_colonne, le candidat existe meme
-- s'il ne respecte pas texte_min_w / texte_min_h (repli « le plus proche des
-- minima »).
superpose_ligne = (opts, bande) ->
  tmin, tmax, n = opts.taille_min_icone, opts.taille_max_icone, opts.nb_boutons
  dispo_w = bande.w - min(bande.w, opts.texte_min_w)
  meilleur = nil
  for lignes = 1, n
    cols = ceil n / lignes
    naturelle = min floor(dispo_w / cols), floor(bande.h / lignes)
    if naturelle >= tmin
      icone = max tmin, min(tmax, naturelle)
      if not meilleur or icone >= meilleur.icone
        meilleur = {cols: cols, lignes: lignes, icone: icone}
  return nil if not meilleur
  w = meilleur.cols * meilleur.icone
  h = meilleur.lignes * meilleur.icone
  barre = {
    x: bande.x + bande.w - w
    y: bande.y + bande.h - h
    w: w
    h: h
    orientation: "ligne"
    cols: meilleur.cols
    lignes: meilleur.lignes
    icone: meilleur.icone
    mode: "superpose"
  }
  {barre: barre, texte: {x: bande.x, y: bande.y, w: bande.w - w, h: bande.h}}

-- Candidats de mise en page dans la bande du plateau : « cote a cote »
-- (toujours evalue, des lors que la grille minimale tient) et « superpose »
-- (seulement si l'appelant impose une place minimale au texte : sans minima,
-- le comportement historique reste strictement inchange).
candidats = (opts, bande, orient) ->
  liste = {}
  g = grille opts, bande, orient
  liste[#liste + 1] = cote_a_cote opts, bande, orient, g if g.fits
  if opts.texte_min_h > 0 or opts.texte_min_w > 0
    s = if orient == "colonne" then superpose_colonne(opts, bande) else superpose_ligne(opts, bande)
    liste[#liste + 1] = s if s
  liste

-- Proximite des minima du texte, dans [0, 1] : produit des ratios
-- texte / minimum, chacun plafonne a 1. Un minimum nul n'impose rien, son
-- facteur vaut 1 (les deux minima a 0 donnent donc 1 pour tout candidat).
-- Illustre le repli : a bande egale, un texte HAUT et ETROIT (cote a cote)
-- marque moins qu'un texte sur toute la largeur (superpose), meme si sa
-- surface est plus grande.
score_minima = (opts, texte) ->
  sw = if opts.texte_min_w > 0 then min(1, texte.w / opts.texte_min_w) else 1
  sh = if opts.texte_min_h > 0 then min(1, texte.h / opts.texte_min_h) else 1
  sw * sh

-- « A score egal » : le score vit dans [0, 1], 1 % de l'echelle est donc une
-- tolerance absolue de 0,01.
SCORE_EPSILON = 0.01

-- Choix dans la bande d'un plateau de case u :
--   1. parmi les candidats qui RESPECTENT les minima du texte, celui a la plus
--      grande icone (a icone egale, « cote a cote » l'emporte : il est evalue
--      en premier) ;
--   2. si AUCUN ne les respecte, celui dont le texte est le PLUS PROCHE des
--      minima (score_minima) ; a score egal (a 1 % pres), la plus grande
--      icone, puis « cote a cote » (evalue en premier). Le texte est alors
--      simplement plus petit que souhaite : le plateau, lui, n'est jamais
--      touche.
choisir = (opts, bande, orient) ->
  liste = candidats opts, bande, orient
  meilleur = nil
  for c in *liste
    if texte_suffisant opts, c.texte
      if not meilleur or c.barre.icone > meilleur.barre.icone
        meilleur = c
  return meilleur if meilleur
  for c in *liste
    if not meilleur
      meilleur = c
    else
      s, sm = score_minima(opts, c.texte), score_minima(opts, meilleur.texte)
      if s > sm + SCORE_EPSILON or (abs(s - sm) <= SCORE_EPSILON and c.barre.icone > meilleur.barre.icone)
        meilleur = c
  meilleur

Disposition.calculer = (opts={}) ->
  opts = fusion Disposition.defauts, opts
  m = opts.marge
  -- Plateau maximal.
  u = floor min((opts.ecran_w - 2 * m) / opts.colonnes, (opts.ecran_h - 2 * m) / opts.lignes)
  u = max 1, u
  -- 1. Le plateau n'est reduit QUE si la barre d'icones ne tient pas du tout a
  -- sa taille MINIMALE dans la bande libre. Les minima du TEXTE sont ignores
  -- pour ce test (`grille` n'en depend pas) : la place demandee par le texte
  -- ne retrecit JAMAIS le plateau.
  u_plateau = u
  while u_plateau > 0
    pr = plateau_rect opts, u_plateau
    bande, orient = bandes opts, pr
    break if (grille opts, bande, orient).fits
    u_plateau -= 1
  reduit = u_plateau < u
  -- Repli (ecran minuscule : meme u = 1 ne loge pas la barre) : plateau
  -- MAXIMAL et aucune reduction reelle, `reduit` ne ment pas.
  if u_plateau == 0
    u_plateau = u
    reduit = false
  -- 2. Bande de ce plateau : la repartir entre texte et boutons (minima du
  -- texte respectes si possible, sinon candidat le plus proche des minima).
  pr = plateau_rect opts, u_plateau
  bande, orient = bandes opts, pr
  mp = choisir opts, bande, orient
  {
    plateau: {x: pr.x, y: pr.y, w: pr.w, h: pr.h, u: pr.u}
    barre: mp.barre
    texte: mp.texte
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
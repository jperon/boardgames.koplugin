-- bg_traversal_terrain.moon
-- Générateur de cartes de hauteurs du jeu Traversal.
--
-- Module PUR : aucune dépendance KOReader, aucun état global. Le tirage
-- pseudo-aléatoire est LOCAL (hachage congruentiel du même esprit que
-- zobrist.moon) : jamais de math.random / math.randomseed global. Même
-- (mode, graine) → même carte, toujours.
--
-- Référence : spec « traversal-design » §4 (générateur de terrain) et §1
-- (« Plateau », « Terrain ») + §11 D6/D7 (plage de hauteurs, équité).
--
-- API :
--   Terrain.generer mode, graine  -> hauteurs, mode_resolu
--   Terrain.equite hauteurs        -> C1, C2, S1, S2
--   Terrain.est_equitable hauteurs -> vrai|faux
--   Terrain.stats hauteurs         -> {max, plat, pente2, centre_bord}
--   Terrain.vers_texte hauteurs    -> texte (10 lignes de 10 caractères)
--   Terrain.depuis_texte texte     -> hauteurs | nil, err
--
-- Les hauteurs sont `hauteurs[y][x]`, x et y de 1 à 10, y = 1 en HAUT
-- (coordonnées moteur du dépôt, cf. spec §2).

import tobit, bxor, lshift, rshift from require "bit"
import floor, abs, min, max from math
import concat from table

TAILLE = 10
HAUTEUR_MAX = 16
MODES_CONCRETS = {"plaines", "vallees", "montagnes"}
CHIFFRES = {"0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f", "g"}
VALEURS = {}
for i = 0, 16
  VALEURS[CHIFFRES[i + 1]] = i

-- Part des arêtes orthogonales tolérée sur le coût de sortie (spec §4 étape 6) :
-- |C1 - C2| <= 7 % du plus grand, |S1 - S2| <= 2.
TOLERANCE_C = 0.07
TOLERANCE_S = 2
ESSAIS_MAX = 50

-- Paramètres du bruit, CALIBRÉS sur les cibles officielles (spec §4, tableau
-- des cibles) : K = hauteur maximale visée, p = exposant de concentration
-- (p > 1 : les hauteurs se tassent vers le bas ; p = 1 : réponse linéaire,
-- nécessaire au relief raide de `vallees` et `montagnes`), ar = poids de la
-- forme radiale, creux = vrai si la forme radiale est INVERSÉE (centre creux).
-- g = nombre de cellules de la grille grossière du bruit de valeur (grille
-- fine pour un relief peu plat : les cartes officielles de `vallees` et
-- `montagnes` ont presque toutes leurs pentes à 0 ou 2).
--   cible  = contraste centre-bord visé (moyenne des 16 cases centrales
--             moins moyenne des 36 cases du pourtour) ;
--   jitter = amplitude de la variation aléatoire de ce contraste d'une carte
--             à l'autre (elle reste dans les bornes « par carte » du spec).
PARAMS =
  plaines: {K: 6.0, p: 2.0, ar: 0.10, creux: true, g: 3, cible: -0.5, jitter: 0.8}
  vallees: {K: 16.0, p: 1.0, ar: 0.45, creux: true, g: 5, cible: -2.0, jitter: 1.0}
  montagnes: {K: 15.0, p: 1.0, ar: 0.55, creux: false, g: 6, cible: 3.0, jitter: 1.0}

-- Voisinage orthogonal précalculé (cases 1..100, index = (y-1)*10 + x).
VOISINS = {}
for i = 1, 100
  sy = floor((i - 1) / 10) + 1
  sx = (i - 1) % 10 + 1
  v = {}
  v[#v + 1] = i - 1 if sx > 1
  v[#v + 1] = i + 1 if sx < TAILLE
  v[#v + 1] = i - 10 if sy > 1
  v[#v + 1] = i + 10 if sy < TAILLE
  VOISINS[i] = v

-- Hachage 32 bits (Jenkins) : mélange avalanches une graine et des indices en
-- entiers, sans dépendre du RNG global.
hachage32 = (x) ->
  h = tobit x
  t = lshift h, 10
  h = tobit (h + t)
  t = rshift h, 6
  h = bxor h, t
  t = lshift h, 3
  h = tobit (h + t)
  t = rshift h, 11
  h = bxor h, t
  t = lshift h, 15
  h = tobit (h + t)
  u = h
  u += 4294967296 if u < 0
  u

-- Sous-graine déterministe (graine, essai) : §4 étape 6.
sous_graine = (graine, essai) ->
  hachage32 (graine + essai * 2654435761)

-- Tirage uniforme dans [0,1) à partir d'un entier.
unitaire = (n) -> hachage32(n) / 4294967296

-- Valeur de bruit au point de contrôle (i, j) de la grille grossière.
controle = (graine, i, j) ->
  unitaire (graine + i * 73856093 + j * 19349663)

-- Bruit de valeur : interpolation bicubique-linéaire (smoothstep) sur la
-- grille grossière de g cellules.
bruit = (graine, x, y, g) ->
  u = (x - 1) * g / (TAILLE - 1)
  v = (y - 1) * g / (TAILLE - 1)
  i = floor u
  j = floor v
  fu = u - i
  fv = v - j
  su = fu * fu * (3 - 2 * fu)
  sv = fv * fv * (3 - 2 * fv)
  c00 = controle graine, i, j
  c10 = controle graine, i + 1, j
  c01 = controle graine, i, j + 1
  c11 = controle graine, i + 1, j + 1
  a = c00 + (c10 - c00) * su
  b = c01 + (c11 - c01) * su
  a + (b - a) * sv

-- Forme radiale : 1 au centre, 0 sur le pourtour (distance de Tchebychev
-- normalisée). Aucune symétrie n'est imposée par ailleurs (D7).
radial = (x, y) ->
  dx = abs (x - 5.5)
  dy = abs (y - 5.5)
  d = max(dx, dy) / 4.5
  d = 1 if d > 1
  1 - d

-- Profil de correction du contraste centre-bord : 0 sur le pourtour (et
-- pente nulle au bord), 1 au centre. Il sert à caler le contraste d'une
-- carte sur la cible du mode (cf. PARAMS.cible).
PROFIL = {}
for i = 1, 100
  sy = floor((i - 1) / 10) + 1
  sx = (i - 1) % 10 + 1
  r = radial sx, sy
  PROFIL[i] = r * r
MOYENNE_PROFIL = 0
for y = 4, 7
  for x = 4, 7
    MOYENNE_PROFIL += PROFIL[(y - 1) * TAILLE + x]
MOYENNE_PROFIL /= 16

-- Contraste centre-bord d'une grille de hauteurs (16 cases centrales moins
-- 36 cases du pourtour).
contraste = (H) ->
  centre = 0
  for y = 4, 7
    for x = 4, 7
      centre += H[y][x]
  bord = 0
  nb = 0
  for y = 1, TAILLE
    for x = 1, TAILLE
      if x == 1 or x == TAILLE or y == 1 or y == TAILLE
        bord += H[y][x]
        nb += 1
  centre / 16 - bord / nb

-- Lissage des hauteurs FLOTTANTES : même relaxation (descendre la case la
-- plus haute de toute arête trop raide), mais par l'excédent EXACT de l'arête
-- au lieu d'un cran entier. La correction est minimale : le relief raide est
-- conservé (le max et les pentes 2 du champ arrondi survivent), alors que la
-- relaxation entière aplatissait les crêtes. L'arrondi qui suit préserve
-- |Δh| ≤ 2 (si |Δ| ≤ 2 en flottant, l'écart des arrondis vaut au plus 2).
lisser_flottant = (h) ->
  for passe = 1, 200
    modifie = false
    for y = 1, TAILLE
      for x = 1, TAILLE
        if x < TAILLE
          d = h[y][x + 1] - h[y][x]
          if d > 2
            h[y][x + 1] -= d - 2
            modifie = true
          elseif d < -2
            h[y][x] -= -d - 2
            modifie = true
        if y < TAILLE
          d = h[y + 1][x] - h[y][x]
          if d > 2
            h[y + 1][x] -= d - 2
            modifie = true
          elseif d < -2
            h[y][x] -= -d - 2
            modifie = true
    break unless modifie
  h

-- Lissage par relaxation (abaisser la case la plus haute).
lisser = (h) ->
  modifie = true
  while modifie
    modifie = false
    for y = 1, TAILLE
      for x = 1, TAILLE
        if x < TAILLE
          d = h[y][x + 1] - h[y][x]
          if d > 2
            h[y][x + 1] -= 1
            modifie = true
          elseif d < -2
            h[y][x] -= 1
            modifie = true
        if y < TAILLE
          d = h[y + 1][x] - h[y][x]
          if d > 2
            h[y + 1][x] -= 1
            modifie = true
          elseif d < -2
            h[y][x] -= 1
            modifie = true
  h

-- Ramène le minimum à 0 (le maximum baisse d'autant) et plafonne à 16.
decaler = (h) ->
  hmin = 1e18
  for y = 1, TAILLE
    for x = 1, TAILLE
      hmin = h[y][x] if h[y][x] < hmin
  for y = 1, TAILLE
    for x = 1, TAILLE
      v = h[y][x] - hmin
      v = HAUTEUR_MAX if v > HAUTEUR_MAX
      h[y][x] = v
  h

-- Carte de bruit + forme, arrondie en entiers, lissée par relaxation.
construire = (mode, graine) ->
  par = PARAMS[mode]
  -- champ de bruit normalisé 0..1
  champ = {}
  nmin = 1e18
  nmax = -1e18
  for y = 1, TAILLE
    champ[y] = {}
    for x = 1, TAILLE
      v = bruit graine, x, y, par.g
      champ[y][x] = v
      nmin = v if v < nmin
      nmax = v if v > nmax
  ecart = nmax - nmin
  ecart = 1 if ecart < 1e-9
  for y = 1, TAILLE
    for x = 1, TAILLE
      champ[y][x] = (champ[y][x] - nmin) / ecart
  -- forme
  for y = 1, TAILLE
    for x = 1, TAILLE
      r = radial x, y
      base = if par.creux then 1 - r else r
      champ[y][x] = (1 - par.ar) * champ[y][x] + par.ar * base
  -- hauteurs flottantes
  H = {}
  for y = 1, TAILLE
    H[y] = {}
    for x = 1, TAILLE
      H[y][x] = par.K * (champ[y][x] ^ par.p)
  -- calibration du contraste centre-bord : le bruit de valeur a une
  -- composante basse fréquence qui le fait varier d'une carte à l'autre ;
  -- on la corrige pour tenir la cible du mode (les cibles du spec §4
  -- définissent le mode, cf. PARAMS.cible / PARAMS.jitter).
  tirage = unitaire (sous_graine graine, 7717)
  cible = par.cible + (tirage * 2 - 1) * par.jitter
  for tour = 1, 2
    ecart = cible - contraste H
    delta = ecart / MOYENNE_PROFIL
    break if abs(ecart) < 0.05
    for y = 1, TAILLE
      for x = 1, TAILLE
        H[y][x] += delta * PROFIL[(y - 1) * TAILLE + x]
        H[y][x] = 0 if H[y][x] < 0
  -- lissage flottant : |Δh| <= 2 partout avant l'arrondi (spec §4 étape 4).
  lisser_flottant H
  -- arrondi
  h = {}
  for y = 1, TAILLE
    h[y] = {}
    for x = 1, TAILLE
      h[y][x] = floor (H[y][x] + 0.5)
  -- filet de sécurité entier : l'arrondi d'un champ déjà contraint ne peut
  -- violer |Δh| <= 2, mais la contrainte de la spec §4 étape 4 reste garantie.
  lisser h
  -- minimum à 0, plafond à 16 (D6)
  decaler h
  h

-- Grille plate (mode « plat », officiel « hell »).
plate = ->
  h = {}
  for y = 1, TAILLE
    h[y] = {}
    for x = 1, TAILLE
      h[y][x] = 0
  h

-- Everest : h = 2 * (min(r, 9 - r) + min(c, 9 - c)), r = y - 1, c = x - 1.
everest = ->
  h = {}
  for y = 1, TAILLE
    h[y] = {}
    r = y - 1
    for x = 1, TAILLE
      c = x - 1
      h[y][x] = 2 * (min(r, 9 - r) + min(c, 9 - c))
  h

-- Mariana : 16 - Everest.
mariana = ->
  h = everest!
  for y = 1, TAILLE
    for x = 1, TAILLE
      h[y][x] = HAUTEUR_MAX - h[y][x]
  h

-- Dijkstra multi-source (poids d'arête |Δh| + 1, de 1 à 3) : distance
-- minimale de chaque case jusqu'à la SOURCE la plus proche. Les pas sont
-- orthogonaux et le coût est symétrique : une seule execution par camp.
dijkstra = (plate, sources) ->
  infini = 1e9
  dist = {}
  for i = 1, 100
    dist[i] = infini
  seaux = {}
  for s in *sources
    dist[s] = 0
    f = seaux[0]
    unless f
      f = {}
      seaux[0] = f
    f[#f + 1] = s
  d = 0
  while d <= 200
    f = seaux[d]
    if f
      while #f > 0
        s = table.remove f
        pv = plate[s]
        for v in *VOISINS[s]
          nd = d + abs(plate[v] - pv) + 1
          if nd < dist[v]
            dist[v] = nd
            ff = seaux[nd]
            unless ff
              ff = {}
              seaux[nd] = ff
            ff[#ff + 1] = v
    d += 1
  dist

-- Aplatit une grille 10x10 en table de 100 cases (index = (y-1)*10 + x).
aplatir = (h) ->
  p = {}
  for y = 1, TAILLE
    for x = 1, TAILLE
      p[(y - 1) * TAILLE + x] = h[y][x]
  p

-- Coûts de sortie des deux camps (spec §4 étape 6) :
--   C(camp) = somme, sur les 6 cases de départ (x = 3..8), du coût minimal
--             de sortie (chemin orthogonal de coût |Δh| + 1 jusqu'à la
--             rangée de sortie, + 1 pour sortir) ;
--   S(camp) = minimum de ce coût sur les deux cases de Sentinelle (x = 3, 8).
equite = (h) ->
  p = aplatir h
  sources1 = {}
  sources2 = {}
  for x = 1, TAILLE
    sources1[#sources1 + 1] = x               -- rangée de sortie du camp 1 (y = 1)
    sources2[#sources2 + 1] = (TAILLE - 1) * TAILLE + x  -- rangée y = 10
  d1 = dijkstra p, sources1
  d2 = dijkstra p, sources2
  C1 = 0
  C2 = 0
  for x = 3, 8
    C1 += d1[(TAILLE - 1) * TAILLE + x] + 1
    C2 += d2[x] + 1
  S1 = min(d1[(TAILLE - 1) * TAILLE + 3], d1[(TAILLE - 1) * TAILLE + 8]) + 1
  S2 = min(d2[3], d2[8]) + 1
  C1, C2, S1, S2

-- Équité officielle : |C1 - C2| <= 7 % du plus grand ET |S1 - S2| <= 2.
est_equitable = (h) ->
  C1, C2, S1, S2 = equite h
  ecart = abs(C1 - C2)
  plus = max(C1, C2)
  return false if ecart > TOLERANCE_C * plus
  return false if abs(S1 - S2) > TOLERANCE_S
  true

-- Mesure du déséquilibre (0 = parfaitement équilibré) : sert à conserver la
-- carte la plus équilibrée rencontrée lors du rejet.
desequilibre = (h) ->
  C1, C2, S1, S2 = equite h
  plus = max(C1, C2)
  dC = abs(C1 - C2)
  dC = dC / plus if plus > 0
  dS = abs(S1 - S2)
  dC / TOLERANCE_C + dS / TOLERANCE_S

-- Génération d'un terrain bruité avec REJET sur l'équité (spec §4 étape 6) :
-- au plus ESSAIS_MAX essais, sous-graine déterministe (graine, essai) ; on
-- garde la carte la plus équilibrée rencontrée.
generer_terrain = (mode, graine) ->
  meilleure = nil
  meilleur_score = 1e18
  meilleure_equitable = false
  for essai = 0, ESSAIS_MAX - 1
    g = sous_graine graine, essai
    h = construire mode, g
    score = desequilibre h
    if not meilleure or score < meilleur_score
      meilleure = h
      meilleur_score = score
      meilleure_equitable = score <= 2 and est_equitable h
    if meilleure_equitable and meilleur_score <= 0.6
      break
  meilleure

-- Mode concret tiré pour « aleatoire » (uniforme, avec la graine).
mode_aleatoire = (graine) ->
  idx = floor(unitaire(graine) * #MODES_CONCRETS) + 1
  MODES_CONCRETS[idx]

-- Génère une carte. `mode` : "plat" | "plaines" | "vallees" | "montagnes" |
-- "aleatoire" | "everest" | "mariana". `graine` : entier (os.time par défaut).
-- Renvoie les hauteurs et le mode RÉSOLU (« aleatoire » → mode concret).
generer = (mode, graine) ->
  mode = mode or "aleatoire"
  graine = graine or os.time!
  mode_resolu = mode
  mode_resolu = mode_aleatoire graine if mode == "aleatoire"
  if mode_resolu == "plat"
    return plate!, mode_resolu
  if mode_resolu == "everest"
    return everest!, mode_resolu
  if mode_resolu == "mariana"
    return mariana!, mode_resolu
  h = generer_terrain mode_resolu, graine
  h, mode_resolu

-- Statistiques de la carte (spec §4, tableau des cibles) :
--   max        = hauteur maximale ;
--   plat       = part des arêtes orthogonales avec |Δh| = 0 ;
--   pente2     = part des arêtes orthogonales avec |Δh| = 2 ;
--   centre_bord = moyenne des 16 cases centrales moins moyenne des 36 cases
--                  du pourtour.
stats = (h) ->
  hmax = 0
  plat = 0
  pente2 = 0
  aretes = 0
  for y = 1, TAILLE
    for x = 1, TAILLE
      hmax = h[y][x] if h[y][x] > hmax
      if x < TAILLE
        d = abs(h[y][x + 1] - h[y][x])
        aretes += 1
        plat += 1 if d == 0
        pente2 += 1 if d == 2
      if y < TAILLE
        d = abs(h[y + 1][x] - h[y][x])
        aretes += 1
        plat += 1 if d == 0
        pente2 += 1 if d == 2
  centre = 0
  nc = 0
  for y = 4, 7
    for x = 4, 7
      centre += h[y][x]
      nc += 1
  bord = 0
  nb = 0
  for y = 1, TAILLE
    for x = 1, TAILLE
      if x == 1 or x == TAILLE or y == 1 or y == TAILLE
        bord += h[y][x]
        nb += 1
  {
    max: hmax
    plat: plat / aretes
    pente2: pente2 / aretes
    centre_bord: centre / nc - bord / nb
  }

-- Texte : 10 lignes de 10 caractères en base 17 (0-9 puis a-g), y = 1 en
-- premier, lignes jointes par « \n ».
vers_texte = (h) ->
  lignes = {}
  for y = 1, TAILLE
    l = {}
    for x = 1, TAILLE
      l[x] = CHIFFRES[h[y][x] + 1]
    lignes[y] = concat l
  concat lignes, "\n"

-- Relit un texte de hauteurs : 10 lignes de 10 caractères, ou les 100
-- caractères collés (en-tête d'archive « Relief »). Renvoie les hauteurs,
-- ou nil et un message d'erreur.
depuis_texte = (s) ->
  return nil, "texte de hauteurs vide" unless s and s != ""
  propre = s\gsub "\r", ""
  lignes = {}
  for l in (propre .. "\n")\gmatch "(.-)\n"
    lignes[#lignes + 1] = l
  if #lignes > 1 and lignes[#lignes] == ""
    table.remove lignes
  if #lignes == 1
    if #lignes[1] ~= 100
      return nil, "longueur invalide : #{#lignes[1]} caractères (attendu 100)"
    plat = lignes[1]
    lignes = {}
    for i = 1, 100
      lignes[i] = plat\sub((i - 1) * 10 + 1, i * 10)
  elseif #lignes ~= TAILLE
    return nil, "nombre de lignes invalide : #{#lignes} (attendu 10)"
  for i = 1, TAILLE
    if #lignes[i] ~= TAILLE
      return nil, "ligne #{i} invalide : #{#lignes[i]} caractères (attendu 10)"
  h = {}
  for y = 1, TAILLE
    h[y] = {}
    for x = 1, TAILLE
      c = lignes[y]\sub x, x
      v = VALEURS[c]
      return nil, "caractère invalide : « #{c} » (ligne #{y}, case #{x})" unless v
      h[y][x] = v
  h

return {
  generer: generer
  equite: equite
  est_equitable: est_equitable
  stats: stats
  vers_texte: vers_texte
  depuis_texte: depuis_texte
}

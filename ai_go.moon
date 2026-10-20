-- ai_go.moon
-- Moteur MCTS/UCT du Go (règles chinoises : suicides interdits, superko
-- positionnel à la racine, komi `KOMI` = 7.5). MODULE PUR : aucun `require`
-- (ni KOReader, ni `bg_go`, ni `bg_go_score`), et `math.random` n'est jamais
-- utilisé. Le plateau reçu est COPIÉ.
--
-- Repère : plateau[y][x] comme dans `bg_go` (x, y = 1..taille, 0 vide,
-- 1 = noir, 2 = blanc). En interne tout est un TABLEAU PLAT indexé par la
-- case : `i = (y - 1) * taille + x`, ce qui est exactement le codage de coup
-- public (1..taille², passe = 0).
--
-- Contrat de recherche (comme `bg_search`) : `AiGo.moteur position, niveau,
-- horloge` renvoie un objet ayant les champs `temps` (budget en ms de TEMPS
-- RÉEL quand `horloge` est une horloge murale) et `stop` (le mettre à true
-- puis appeler `avancer 0` rend le meilleur coup connu), et la méthode
-- `avancer ms` -> `false` tant que la recherche n'est pas finie, `true, coup`
-- sinon. `horloge` peut aussi être une table `{horloge: f, iterations_max: n,
-- noeuds_max: n}` :
-- `iterations_max` REMPLACE le budget de temps par un nombre de simulations
-- (mode déterministe des tests) ; `noeuds_max` remplace le plafond de nœuds
-- `NOEUDS_MAX` de l'arbre (défaut : 200000). Le moteur expose `noeuds`, le
-- nombre de nœuds de l'arbre courant.
import abs, floor, log, sqrt from math
import char from string
import clock from os
import concat, remove from table

-- Komi par défaut (points), ajouté au blanc ; source unique de cette valeur.
KOMI = 7.5
-- Constante d'exploration UCT.
C_EXPL = 0.7
-- Poids de tirage des playouts : prise > sauvetage > coup quelconque.
W_PRISE, W_SAUV = 6, 3

TEMPS = {300, 500, 800, 1200, 2000, 3000, 4500, 6000, 8000, 10000}
NIVEAUX = {}
for i, t in ipairs TEMPS
  NIVEAUX[i] = {temps: t}

maintenant = -> clock! * 1000

-- Générateur congruentiel PROPRE au module (Lehmer, période 2^31 - 2) :
-- même graine => même recherche, sans dépendre de l'état global de Lua.
aleatoire = (graine) ->
  s = if graine then floor(graine) % 2147483646 + 1 else 20261015
  ->
    s = (s * 16807) % 2147483647
    s

-- ---------------------------------------------------------------------------
-- Géométrie (mise en cache par taille) et zone de travail partagée
-- ---------------------------------------------------------------------------

GEOM = {}

geometrie = (taille) ->
  g = GEOM[taille]
  return g if g
  vois, diag, prio, proche = {}, {}, {}, {}
  for y = 1, taille
    for x = 1, taille
      i = (y - 1) * taille + x
      v, d = {}, {}
      for nx = x - 1, x + 1
        for ny = y - 1, y + 1
          continue if nx < 1 or nx > taille or ny < 1 or ny > taille
          if nx == x and ny == y
            continue
          else if nx == x or ny == y
            v[#v + 1] = (ny - 1) * taille + nx
          else
            d[#d + 1] = (ny - 1) * taille + nx
      vois[i], diag[i] = v, d
      -- Priorité de départ : distance à l'axe central (le coup de repli est
      -- donc central, et les égalités d'UCT sont tranchées utilement).
      prio[i] = abs(x - (taille + 1) / 2) + abs(y - (taille + 1) / 2)
  -- Voisinage de rayon 2 (distance de Manhattan) : c'est ce que la simulation
  -- explore autour du dernier coup joué (localité, comme dans MIGOS).
  for y = 1, taille
    for x = 1, taille
      i = (y - 1) * taille + x
      l = {}
      for dy = -2, 2
        for dx = -2, 2
          nx, ny = x + dx, y + dy
          continue if abs(dx) + abs(dy) > 2
          continue if nx < 1 or nx > taille or ny < 1 or ny > taille
          l[#l + 1] = (ny - 1) * taille + nx
      proche[i] = l
  tous = {}
  for i = 1, taille * taille
    tous[i] = i
  demi = floor (taille + 1) / 2
  centre = (demi - 1) * taille + demi
  g = {taille: taille, n: taille * taille, vois: vois, diag: diag,
       prio: prio, proche: proche, tous: tous, centre: centre}
  GEOM[taille] = g
  g

-- Tampons partagés, marqués par une étiquette croissante : aucune table
-- temporaire n'est allouée dans la boucle de playout.
etiquette = 0
MARQ = {}      -- étiquette de visite (groupes)
LIBMARQ = {}   -- étiquette de la dernière région vide visitée
PILE = {}
MEMBRES = {}  -- 1..nb : cases du groupe courant
CAP = {}      -- cases capturées par le dernier coup joué
C1, C2, C3 = {}, {}, {}  -- candidats de playout
-- Pile de coups (chemin MCTS + playout) : retour exact à la racine sans
-- jamais copier le plateau.
CU, CC, COFF = {}, {}, {}
CAPS = {}
prof, ncaps = 0, 0
CHEMIN = {}
nchemin = 0

-- Nombre de libertés DISTINCTES du groupe contenant la pierre i ; ses cases
-- sont laissées dans MEMBRES (1..nb). Ne modifie pas P.
groupe = (P, i, vois) ->
  couleur = P[i]
  etiquette += 1
  m = etiquette
  nlib, n, np = 0, 0, 1
  PILE[1] = i
  MARQ[i], LIBMARQ[i] = m, m
  while np > 0
    c = PILE[np]
    np -= 1
    MEMBRES[n + 1] = c
    n += 1
    for v in *vois[c]
      if P[v] == 0
        if LIBMARQ[v] != m
          LIBMARQ[v] = m
          nlib += 1
          -- Au-delà d'une liberté, le groupe est vivant : inutile de le
          -- parcourir en entier (c'est le cas le plus fréquent).
          return 2, n if nlib > 1
      elseif P[v] == couleur and MARQ[v] != m
        MARQ[v] = m
        np += 1
        PILE[np] = v
  nlib, n

-- Le groupe contenant la pierre i est-il en atari (une seule liberté) ?
-- Parcours AVEC SORTIE PRÉCOCE dès la deuxième liberté : c'est le test le plus
-- fréquent de la simulation, et il est de très loin le plus rare qu'un groupe ait
-- une seule liberté.
en_atari = (P, i, vois) ->
  couleur = P[i]
  etiquette += 1
  m = etiquette
  np = 1
  PILE[1] = i
  MARQ[i], LIBMARQ[i] = m, m
  nlib = 0
  while np > 0
    c = PILE[np]
    np -= 1
    for v in *vois[c]
      if P[v] == 0
        if LIBMARQ[v] != m
          LIBMARQ[v] = m
          nlib += 1
          return false if nlib > 1
      elseif P[v] == couleur and MARQ[v] != m
        MARQ[v] = m
        np += 1
        PILE[np] = v
  true

-- Joue la pierre de couleur c sur i et retire les groupes adverses capturés.
-- `false` si le coup est un suicide (aucune capture n'est alors possible, le
-- plateau est donc déjà restauré) ; sinon `true, ncap` et CAP[1..ncap] sont
-- les cases capturées, à restaurer par `annuler_coup`.
jouer = (P, i, c, vois) ->
  adverse = 3 - c
  P[i] = c
  ncap = 0
  for v in *vois[i]
    if P[v] == adverse
      -- Filtre bon marché : deux vides au voisinage direct de la pierre
      -- adverse, et son groupe a deux libertés : aucune capture.
      libres = 0
      for w in *vois[v]
        if P[w] == 0
          libres += 1
          break if libres == 2
      continue if libres == 2
      nlib, n = groupe P, v, vois
      if nlib == 0
        for k = 1, n
          CAP[ncap + 1] = MEMBRES[k]
          ncap += 1
          P[MEMBRES[k]] = 0
  -- Suicide : il suffit qu'un voisin orthogonal soit vide pour que la pierre
  -- ait une liberté.
  for w in *vois[i]
    if P[w] == 0
      return true, ncap
  if (groupe P, i, vois) == 0
    P[i] = 0
    return false
  true, ncap

-- Annule le coup joué par `jouer` (indispensable : le MCTS rejoue sans copier
-- le plateau).
annuler_coup = (P, i, c, ncap) ->
  P[i] = 0
  adverse = 3 - c
  for k = 1, ncap
    P[CAP[k]] = adverse

-- Œil : case vide dont tous les voisins orthogonaux sont à soi et dont au
-- moins 3 des 4 diagonales (2 sur un bord, 1 en coin) le sont aussi.
est_oeil = (P, i, c, vois, diag) ->
  for v in *vois[i]
    return false unless P[v] == c
  d = diag[i]
  nd = #d
  req = if nd == 4 then 3 else nd
  n = 0
  for v in *d
    n += 1 if P[v] == c
  n >= req

-- Tous les voisins orthogonaux sont à soi : la pierre n'aurait aucune liberté
-- et ne capturerait rien ; c'est donc un suicide, à ne pas tirer.
entoure = (P, i, c, vois) ->
  for v in *vois[i]
    return false unless P[v] == c
  true

-- Un point touche-t-il une pierre ADVERSE ? Un coup ordinaire (ni prise, ni
-- sauvetage) ne se joue jamais à côté de l'adversaire : ce sont ces coups-là
-- qui transforment une simulation en transport de pierre dans le territoire
-- adverse — et notamment en invasion des petites poches qu'une prise vient
-- d'ouvrir — ce qui noie le décompte de surface et fait perdre au moteur le
-- sens de la valeur d'une prise.
contre_adverse = (P, i, c, vois) ->
  for v in *vois[i]
    return true if P[v] == 3 - c
  false

-- Clé canonique d'une position, EXACTEMENT celle de `bg_go.cle` (chiffres de 0
-- à 9, lignes jointes par "/"), pour le superko positionnel.
cle = (P, taille) ->
  lignes = {}
  for y = 1, taille
    d = y - 1
    ligne = {}
    for x = 1, taille
      ligne[x] = char 48 + P[d * taille + x]
    lignes[y] = concat ligne
  concat lignes, "/"

-- ---------------------------------------------------------------------------
-- Pile de coups
-- ---------------------------------------------------------------------------

empiler = (i, c, ncap) ->
  prof += 1
  CU[prof] = i
  CC[prof] = c
  COFF[prof] = ncaps
  for k = 1, ncap
    ncaps += 1
    CAPS[ncaps] = CAP[k]

-- Dépile jusqu'à la profondeur `cible` (exclusive) en restaurant le plateau.
depiler = (P, cible) ->
  while prof > cible
    i, c = CU[prof], CC[prof]
    P[i] = 0
    adverse = 3 - c
    for k = COFF[prof] + 1, ncaps
      P[CAPS[k]] = adverse
    ncaps = COFF[prof]
    prof -= 1

-- ---------------------------------------------------------------------------
-- Coups légaux
-- ---------------------------------------------------------------------------

-- Tri par priorité de départ (distance au centre, puis indice).
trier = (liste, g) ->
  for i = 2, #liste
    v = liste[i]
    pv = g.prio[v]
    k = i - 1
    while k >= 1 and (g.prio[liste[k]] > pv or (g.prio[liste[k]] == pv and liste[k] > v))
      liste[k + 1] = liste[k]
      k -= 1
    liste[k + 1] = v
  liste

-- Coups légaux (suicide interdit ; superko positionnel appliqué si `vues`).
coups_legaux = (P, c, g, vues, avec_superko) ->
  liste, nl = {}, 0
  for i = 1, g.n
    continue unless P[i] == 0
    ok, ncap = jouer P, i, c, g.vois
    if ok
      if not avec_superko or not (vues and vues[cle P, g.taille])
        nl += 1
        liste[nl] = i
      annuler_coup P, i, c, ncap
  trier liste, g

-- ---------------------------------------------------------------------------
-- Évaluation : décompte chinois minimal et autonome (pierres + régions vides
-- bordées par UNE seule couleur, komi au blanc). Renvoie noir - blanc.
-- ---------------------------------------------------------------------------

score_surface = (P, g, komi) ->
  points = {0, 0, 0}
  for i = 1, g.n
    c = P[i]
    points[c] += 1 if c == 1 or c == 2
  etiquette += 1
  m = etiquette
  for i = 1, g.n
    continue unless P[i] == 0
    continue if LIBMARQ[i] == m
    np = 1
    PILE[1] = i
    LIBMARQ[i] = m
    b1, b2, nr = false, false, 0
    while np > 0
      cur = PILE[np]
      np -= 1
      nr += 1
      for v in *g.vois[cur]
        cv = P[v]
        if cv == 0
          unless LIBMARQ[v] == m
            LIBMARQ[v] = m
            np += 1
            PILE[np] = v
        else if cv == 1
          b1 = true
        else
          b2 = true
    if b1 and not b2
      points[1] += nr
    else if b2 and not b1
      points[2] += nr
  points[1] - (points[2] + komi)

-- ---------------------------------------------------------------------------
-- Position publique
-- ---------------------------------------------------------------------------

Position = {}
Position.__index = Position

-- (coup) -> x, y ; nil pour la passe (coup 0).
Position.vers_xy = (coup) =>
  return nil if coup == 0
  i = coup - 1
  i % @taille + 1, floor(i / @taille) + 1

-- (x, y) -> codage de coup.
Position.index = (x, y) => (y - 1) * @taille + x

-- Coups légaux pour le joueur au trait ; la passe (0) TOUJOURS en dernier.
Position.coups = =>
  liste = coups_legaux @p, @joueur, @g, @vues, true
  liste[#liste + 1] = 0
  liste

-- Plafond de NŒUDS de l'arbre. En 19x19 aux niveaux longs (10 s, ~600
-- simulations/s, ~360 nœuds créés par expansion) l'arbre dépasserait plusieurs
-- millions de nœuds, soit des centaines de Mo : inacceptable sur une liseuse.
-- Une fois le plafond atteint, `developper` ne crée PLUS de nœud : les
-- itérations continuent (sélection, simulation, remontée du résultat) sur
-- l'arbre déjà bâti, et le moteur rend toujours son meilleur coup connu.
NOEUDS_MAX = 200000

AiGo = {KOMI: KOMI, NIVEAUX: NIVEAUX, NOEUDS_MAX: NOEUDS_MAX}

-- Constructeur : {taille, plateau, joueur, vues, komi, graine,
-- adversaire_a_passe}. `plateau` et `vues` sont COPIÉS.
AiGo.nouveau = (opts={}) ->
  taille = opts.taille or 9
  g = geometrie taille
  p = {}
  plateau = opts.plateau or {}
  for y = 1, taille
    ligne = plateau[y]
    for x = 1, taille
      p[(y - 1) * taille + x] = (ligne and ligne[x]) or 0
  vues = {}
  for k in pairs opts.vues or {}
    vues[k] = true
  komi = if opts.komi == nil then KOMI else opts.komi
  setmetatable {
    taille: taille
    g: g
    p: p
    joueur: opts.joueur or 1
    vues: vues
    komi: komi
    graine: opts.graine
    adversaire_a_passe: opts.adversaire_a_passe and true or false
  }, Position

-- Même chose depuis un objet `bg_go` ; `jeu` n'est PAS modifié.
AiGo.depuis_jeu = (jeu) ->
  AiGo.nouveau {
    taille: jeu.taille
    plateau: jeu.plateau
    joueur: jeu.joueur
    vues: jeu.vues
  }

-- ---------------------------------------------------------------------------
-- Recherche MCTS
-- ---------------------------------------------------------------------------

Moteur = {}
Moteur.__index = Moteur

-- Arbre : un nœud est un index entier, libéré à chaque `AiGo.moteur`.
NV, VW, FILS, CCOUP = {}, {}, {}, {}
dernier = 0

-- CANDIDATS d'une simulation : ils sont rangés par priorité — prise d'un
-- groupe adverse en atari (C3), sauvetage d'un groupe à soi en atari (C2),
-- coup quelconque (C1) — et le tirage est pondéré.
collecter = (P, c, g, m, liste, tabou) ->
  vois, diag = g.vois, g.diag
  nc1, nc2, nc3 = 0, 0, 0
  for i in *liste
    continue unless P[i] == 0
    continue if i == tabou
    continue if est_oeil P, i, c, vois, diag
    continue if entoure P, i, c, vois
    prio = 1
    for v in *vois[i]
      pv = P[v]
      continue if pv == 0
      -- Filtre bon marché : deux vides au voisinage direct de la pierre, et
      -- son groupe a forcément deux libertés : il n'est pas en atari.
      libres = 0
      for w in *vois[v]
        if P[w] == 0
          libres += 1
          break if libres == 2
      continue if libres == 2
      continue unless en_atari P, v, vois
      prio = W_SAUV if pv == c and prio < 2
      prio = 3 if pv != c
    if prio == 3
      nc3 += 1
      C3[nc3] = i
    else if prio == 2
      nc2 += 1
      C2[nc2] = i
    else
      -- Un coup QUELCONQUE ne se joue jamais à côté d'une pierre adverse :
      -- ce sont ces coups qui font passer la simulation à démonter le
      -- territoire adverse (et notamment à envahir la petite poche qu'une prise
      -- vient d'ouvrir), ce qui noie le décompte de surface et fait perdre au
      -- moteur le sens de la valeur d'une prise.
      continue if contre_adverse P, i, c, vois
      nc1 += 1
      C1[nc1] = i
  nc1, nc2, nc3

-- Simulation (playout) : on tire au hasard parmi les coups légaux, avec
-- priorité simple aux prises et aux sauvetages, sans jamais remplir ses propres
-- yeux (un point entièrement entouré de pierres de sa couleur est de toute
-- façon un suicide).
--
-- * LOCALITÉ : les quatre premiers coups sont tirés sur tout le goban, les
--   suivants à rayon 2 du DERNIER COUP JOUÉ (celui de l'arbre, puis le sien) —
--   sans quoi la simulation disperserait ses pierres sur tout le goban, serait
--   bien plus lente, et ne verrait ni les environs du coup joué ni les
--   combinaisons de la position réelle.
-- * Arrêt après `maxcoups` (taille² × 2) coups ou deux passes consécutives.
-- * Ko simple : la case du dernier coup joué est taboue pour le coup suivant
--   (le superko complet, lui, n'a de sens qu'à la racine, où `coups_legaux`
--   l'applique déjà).
-- `P` est modifié, puis rendu par `depiler`.
playout = (P, c, g, rnd, maxcoups, ref) ->
  tabou = 0
  passes = 0
  for tour = 1, maxcoups
    etiquette += 1
    m = etiquette
    ouverture = tour <= 4
    liste = if ouverture then g.tous else g.proche[ref]
    nc1, nc2, nc3 = collecter P, c, g, m, liste, tabou
    if nc1 + nc2 + nc3 == 0 and not ouverture
      -- le voisinage est saturé : on élargit à tout le goban
      etiquette += 1
      nc1, nc2, nc3 = collecter P, c, g, m, g.tous, tabou
    total = nc1 + nc2 + nc3
    if total == 0 or (not ouverture and rnd! % 64 == 0)
      passes += 1
      break if passes >= 2
      c = 3 - c
      continue
    passes = 0
    -- Tirage pondéré. La prise est BEAUCOUP plus probable qu'un coup
    -- quelconque, mais elle n'est JAMAIS imposée : une simulation où la prise
    -- serait systématique ne distinguerait plus les coups de la racine, et
    -- l'arbre n'aurait aucun signal.
    w1, w2 = W_PRISE * nc3, W_SAUV * nc2
    r = rnd! % (w1 + w2 + nc1)
    i = if r < w1
      C3[floor(r / W_PRISE) + 1]
    else if r < w1 + w2
      C2[floor((r - w1) / W_SAUV) + 1]
    else
      C1[r - w1 - w2 + 1]
    ok, ncap = jouer P, i, c, g.vois
    continue unless ok
    empiler i, c, ncap
    ref = i
    tabou = i
    c = 3 - c

-- Existe-t-il un coup qui capture un groupe adverse en atari ou sauve un
-- groupe à soi en atari ? (le moteur ne passe jamais tant que oui)
a_tactique = (P, c, g) ->
  vois = g.vois
  for i = 1, g.n
    continue unless P[i] == 0
    continue if est_oeil P, i, c, vois, g.diag
    continue if entoure P, i, c, vois
    for v in *vois[i]
      pv = P[v]
      continue if pv == 0
      return true if en_atari P, v, vois
  false

-- Vide entièrement l'arbre. `FILS[k]` est une table d'indices (jamais une
-- chaîne d'arêtes), la libérer suffit donc à tout libérer : aucune table ne
-- survit d'une recherche à l'autre, quelle que soit la taille du goban.
liberer_arbre = ->
  for k = 1, dernier
    NV[k], VW[k], FILS[k], CCOUP[k] = nil, nil, nil, nil
  dernier = 0

-- `horloge` : fonction sans argument (ms) OU table d'options
-- {horloge: fonction, iterations_max: entier, noeuds_max: entier}.
AiGo.moteur = (position, niveau, horloge) ->
  itmax, noeuds_max = nil, nil
  horloge = horloge or maintenant
  if type(horloge) == "table"
    itmax = horloge.iterations_max
    noeuds_max = horloge.noeuds_max
    horloge = horloge.horloge or maintenant
  noeuds_max or= NOEUDS_MAX
  n = niveau or 5
  n = 10 if n > 10
  n = 1 if n < 1
  cfg = NIVEAUX[n]
  g = position.g
  -- Libération complète de l'arbre précédent.
  liberer_arbre!
  m = setmetatable {
    temps: cfg.temps
    niveau: n
    stop: false
    fini: false
    horloge: horloge
    iterations_max: itmax
    noeuds_max: noeuds_max
    noeuds: 0
    iterations: 0
    position: position
    p: position.p
    joueur: position.joueur
    komi: position.komi
    g: g
    rnd: aleatoire position.graine
  }, Moteur
  m\demarrer!
  m

-- Appelée en méthode (`@nouveau_noeud`) : `soi` est le récepteur.
Moteur.nouveau_noeud = (soi, coup) ->
  dernier += 1
  NV[dernier] = 0
  VW[dernier] = 0
  CCOUP[dernier] = coup
  FILS[dernier] = nil
  soi.noeuds = dernier
  dernier

contient = (liste, v) ->
  for x in *liste
    return true if x == v
  false

-- Prépare la recherche : coups de la racine, décision de passer, arbre vide.
Moteur.demarrer = =>
  @coups = coups_legaux @p, @joueur, @g, @position.vues, true
  -- Coups écartés par le superko positionnel : ils sont exclus de TOUT
  -- l'arbre, sinon un nœud profond pourrait rendre un coup que `bg_go`
  -- refuse (le coup rendu doit toujours être légal).
  @interdits = {}
  for i in *coups_legaux @p, @joueur, @g, nil, false
    @interdits[i] = true unless contient @coups, i
  @meilleur = if #@coups > 0 then @coups[1] else 0
  if #@coups == 0 or @doit_passer!
    @meilleur = 0
    @fini = true
    return
  -- FILS[racine] reste nil : la racine n'est pas encore développée.
  @racine = @nouveau_noeud 0

-- Le moteur passe-t-il ?
Moteur.doit_passer = =>
  P, g = @p, @g
  d = score_surface P, g, @komi
  ecart = if @joueur == 1 then d else -d
  return false unless ecart > 0
  -- Jamais de passe tant qu'un coup capture ou sauve un groupe en atari.
  return false if a_tactique P, @joueur, g
  return true if @position.adversaire_a_passe
  for i in *@coups
    return false unless est_oeil P, i, @joueur, g.vois, g.diag
  true

-- Développement en largeur : tous les coups légaux de la position du nœud.
-- PLAFOND DE MÉMOIRE : au-delà de `noeuds_max` nœuds, plus aucun nœud n'est
-- créé (ni même la liste des coups légaux n'est calculée). `FILS[noeud]` reste
-- alors nil : la sélection s'arrêtera à ce nœud à la prochaine itération, qui
-- se poursuivra normalement (simulation et remontée du résultat).
Moteur.developper = (noeud, ply) =>
  return if dernier >= @noeuds_max
  c = if ply == 0 then @joueur else 3 - @joueur
  fils = {}
  for i in *coups_legaux @p, c, @g, nil, false
    continue if @interdits[i]
    fils[#fils + 1] = @nouveau_noeud i
    break if dernier >= @noeuds_max
  FILS[noeud] = fils

-- Sélection UCT parmi les enfants d'un nœud visité. Les valeurs sont stockées
-- du point de vue du joueur de la racine : le signe alterne avec la ply.
Moteur.choisir = (noeud, ply) =>
  fils = FILS[noeud]
  return nil unless fils and #fils > 0
  signe = if ply % 2 == 0 then 1 else -1
  base = log NV[noeud] + 1
  meilleur, ms = nil, -1e18
  for f in *fils
    nv = NV[f]
    -- Un enfant jamais joué passe AVANT tout enfant joué, quelle que soit sa
    -- valeur : sans cela la recherche se refermerait sur le premier coup
    -- essayé et n'explorerait plus rien.
    s = if nv == 0
      1e9
    else
      (VW[f] / nv) * signe + C_EXPL * sqrt(base / nv)
    -- `>=` : à égalité (typiquement entre enfants inexplorés, tous à 1e9) on
    -- retient le dernier de la liste, donc les coups sont d'abord essayés dans
    -- l'ordre de la liste avant d'être départagés par leur valeur.
    if s >= ms
      meilleur, ms = f, s
  meilleur

Moteur.iteration = =>
  P, g = @p, @g
  @iterations += 1
  base_prof = prof
  nchemin = 1
  CHEMIN[1] = @racine
  noeud = @racine
  ply = 0
  -- La simulation repart du DERNIER COUP RÉELLEMENT JOUÉ dans l'arbre : c'est
  -- ce qui la rend consciente de la position réelle (sinon elle explorerait le
  -- centre du goban et ne verrait jamais les combinaisons qui comptent).
  ref = g.centre
  while NV[noeud] > 0
    f = @choisir noeud, ply
    break unless f
    i = CCOUP[f]
    c = if ply % 2 == 0 then @joueur else 3 - @joueur
    ok, ncap = jouer P, i, c, g.vois
    break unless ok
    empiler i, c, ncap
    ref = i
    ply += 1
    noeud = f
    nchemin += 1
    CHEMIN[nchemin] = f
  -- Un nœud déjà développé ne l'est jamais deux fois (sinon ses enfants
  -- repartiraient de zéro visites à chaque itération).
  @developper noeud, ply unless FILS[noeud]
  c = if ply % 2 == 0 then @joueur else 3 - @joueur
  playout P, c, g, @rnd, g.n * 2, ref
  -- L'évaluation se fait SUR LA POSITION FINALE DE LA SIMULATION, avant tout
  -- retour en arrière : c'est elle qui donne le signal au MCTS.
  v = score_surface P, g, @komi
  depiler P, base_prof
  v = if @joueur == 1 then v else -v
  v /= g.n
  for k = 1, nchemin
    NV[CHEMIN[k]] += 1
    VW[CHEMIN[k]] += v
  @meilleur_coup!

-- Coup le plus visité à la racine (le passe n'est jamais dans l'arbre : c'est
-- `doit_passer` qui en décide).
Moteur.meilleur_coup = =>
  fils = FILS[@racine]
  return unless fils
  best, bnv, bs = @meilleur, -1, -1e18
  for f in *fils
    i = CCOUP[f]
    continue if i == 0
    nv = NV[f]
    q = if nv > 0 then VW[f] / nv else -1e18
    -- À égalité de visites (fréquent avec peu de simulations), c'est la
    -- meilleure valeur moyenne qui tranche.
    if nv > bnv or (nv == bnv and q > bs)
      best, bnv, bs = i, nv, q
  @meilleur = best

-- Diagnostic : pour chaque coup de la racine, son nombre de visites et sa
-- valeur moyenne (du point de vue du joueur de la racine). Sans effet sur la
-- recherche ; sert aux tests et à la mise au point.
Moteur.classement = =>
  fils = FILS[@racine]
  return {} unless fils
  liste = {}
  for f in *fils
    nv = NV[f]
    liste[#liste + 1] = {coup: CCOUP[f], visites: nv,
                         moyenne: if nv > 0 then VW[f] / nv * @g.n else nil}
  liste

Moteur.avancer = (ms) =>
  return true, @meilleur if @fini
  @debut or= (@horloge)!
  @echeance or= @debut + @temps
  -- Une tranche ne dépasse jamais `ms` : l'appelant garde la main.
  limite = (@horloge)! + (ms or 1e9)
  while true
    break if @stop
    if @iterations_max
      break if @iterations >= @iterations_max
    else
      break if @iterations % 16 == 0 and (@horloge)! >= @echeance
    break if @iterations % 16 == 0 and (@horloge)! >= limite
    @iteration!
  fini = @stop
  if not fini and @iterations_max
    fini = @iterations >= @iterations_max
  if not fini and not @iterations_max
    fini = (@horloge)! >= @echeance
  if fini
    @fini = true
    return true, @meilleur
  false

AiGo

-- ---------------------------------------------------------------------------
-- Pierres mortes (marquage, regle chinoise)
-- ---------------------------------------------------------------------------

-- Seuil de majorite : un groupe est mort quand il a perdu PLUS DE 70 % de ses
-- pierres dans les fins de partie simulees.
SEUIL_MORT = 0.7
-- Nombre de fins de partie simulees quand l'appelant n'en impose pas.
MORTES_PAR_DEFAUT = 40

-- Copie du plateau plat (les simulations modifient le plateau : la position
-- de depart, elle, n'est jamais touchee).
copier_plateau = (P, n) ->
  C = {}
  for i = 1, n
    C[i] = P[i]
  C

-- Groupe ENTIER de la pierre i (liste de cases), sans sortie precoce : ici on
-- veut TOUTES les cases du groupe, pas son nombre de libertes. `vus` marque les
-- cases deja traitees.
groupe_entier = (P, g, i, vus) ->
  couleur = P[i]
  pile = {i}
  vus[i] = true
  cases = {}
  while #pile > 0
    c = remove pile
    cases[#cases + 1] = c
    for v in *g.vois[c]
      if P[v] == couleur and not vus[v]
        vus[v] = true
        pile[#pile + 1] = v
  cases

-- Estimation des pierres MORTES d'une position : `position` est une
-- `AiGo.nouveau` (le tableau plat est lu, jamais modifie), `nb_playouts` le
-- nombre de fins de partie tirees au hasard (defaut MORTES_PAR_DEFAUT).
-- Un groupe est mort s'il perd plus de SEUIL_MORT de ses pierres de depart
-- dans ces fins de partie ; la couleur n'entre pas dans le critere (les deux
-- camps sont estimes). Renvoie la liste des {x, y} de TOUTES les pierres des
-- groupes morts, liste directement exploitable par `bg_go_score.score`.
--
-- Le tirage utilise le generateur PROPRE du module : meme graine de position,
-- memes fins de partie, donc resultat REPRODUCTIBLE (graine absente : graine
-- fixe 20261015, cf. `aleatoire`).
Moteur.mortes = (position, nb_playouts) ->
  P, g = position.p, position.g
  return {} unless P and g
  nb = nb_playouts or MORTES_PAR_DEFAUT
  nb = 1 if nb < 1
  -- Groupes de la position de depart.
  vus = {}
  groupes = {}
  for i = 1, g.n
    continue if P[i] == 0 or vus[i]
    groupes[#groupes + 1] = groupe_entier P, g, i, vus
  return {} if #groupes == 0
  perdus = {}
  for k = 1, #groupes
    perdus[k] = 0
  for t = 1, nb
    C = copier_plateau P, g.n
    rnd = aleatoire if position.graine then position.graine + t else nil
    playout C, position.joueur, g, rnd, g.n * 2, g.centre
    for k = 1, #groupes
      n = 0
      for c in *groupes[k]
        n += 1 if C[c] ~= P[c]
      perdus[k] += n
  morts = {}
  for k = 1, #groupes
    continue if perdus[k] <= SEUIL_MORT * nb * #groupes[k]
    for c in *groupes[k]
      x = c % g.taille
      x = g.taille if x == 0 else x
      morts[#morts + 1] = {x, floor((c - 1) / g.taille) + 1}
  morts

-- Meme estimation, appelee par le jeu sur une position FRAICHEMENT construite
-- (`AiGo.mortes position [, nb_playouts]`).
AiGo.mortes = Moteur.mortes
-- Seuil et nombre de simulations par defaut (tests, mise au point).
AiGo.SEUIL_MORT = SEUIL_MORT
AiGo.MORTES_PAR_DEFAUT = MORTES_PAR_DEFAUT

-- Marge de points chinois de la position, du point de vue du camp 1 (le
-- komi est deja retire au blanc), SANS modifier le plateau : c'est exactement
-- `score_surface`, l'UNITE de score du moteur, exposee aux consommateurs
-- (evaluateur d'analyse `bg_eval_go`). Une position sans plateau n'a pas de
-- marge (nil) plutot que de planter.
AiGo.marge = (position) ->
  return nil unless position and position.p and position.g
  score_surface position.p, position.g, position.komi or KOMI

AiGo

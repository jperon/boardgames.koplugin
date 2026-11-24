-- bg_traversal.moon
-- Logique pure de Traversal (sous-lot 1a) : plateau, coûts de déplacement,
-- combat, sorties, liste de coups déterministe, application et annulation.
--
-- Source de vérité : docs/superpowers/specs/2026-10-20-traversal-design.md
-- §1 (règles), §2 (modèle de données), §3 (contrat du module).
--
-- Module pur : aucun `require` KOReader (spec §3).
--
-- Fin de partie (sous-lot 1b, spec §1 « Fin de partie » points 1 à 6) :
-- sentinelle sortie en premier, deux pièces sorties, élimination, limite de
-- 200 coups, répétition, blocage.
--
-- Sous-lot 1c (spec §3, §8.1, §8.2) : journal de coups bruts, export /
-- import `.sav`, hachage Zobrist et évaluation, plus le constructeur
-- `Traversal.commencer` adossé au générateur de terrain.
--
-- Représentation (spec §2) : `x` de 1 à 10 de gauche à droite, `y` de 1 à 10
-- de haut en bas ; `hauteurs[y][x]` (entier) ; `plateau[y][x]` = nil |
-- {type: "explorateur"|"avant_garde"|"sentinelle", camp: 1|2, id: n}.
import abs, floor from math
import concat from table
import bxor from require "bit"
Recherche = require "bg_search"
Notation = require "bg_notation"
Terrain = require "bg_traversal_terrain"
Zobrist = require "zobrist"

Traversal = {}
Traversal.__index = Traversal

TAILLE = 10
-- Mouvement et force de base (spec §1) : mouvement + force = 6.
MOUVEMENT = {explorateur: 5, avant_garde: 4, sentinelle: 3}
FORCE = {explorateur: 1, avant_garde: 2, sentinelle: 3}
-- Disposition de départ (spec §1) : colonnes moteur x = 3..8, ordre S V E E V S.
DISPOSITION = {"sentinelle", "avant_garde", "explorateur", "explorateur", "avant_garde", "sentinelle"}
-- Rangée de départ par camp (spec §2) : camp 1 en bas (y = 10), camp 2 en haut.
RANGEE_DEPART = {[1]: 10, [2]: 1}
-- Rangée de sortie par camp (spec §1) : camp 1 sort par le haut (y = 1),
-- camp 2 sort par le bas (y = 10).
RANGEE_SORTIE = {[1]: 1, [2]: 10}
-- Rangée virtuelle de sortie (spec §3) : y = 0 pour le camp 1, y = 11 pour le camp 2.
SORTIE_VIRTUELLE = {[1]: 0, [2]: 11}
DIRS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
DIAGONALES = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}}
SAUTS = {{2, 0}, {-2, 0}, {0, 2}, {0, -2}}
INF = 1e9

-- Index PLAT d'une case : (y − 1) · 10 + x, de 1 à 100. Les tampons plats du
-- parcours, les pièces et les hauteurs sont indexés ainsi, ce qui évite les
-- doubles indexations `[y][x]` et les tests de bord dans les boucles chaudes.
-- VOISINS[i] = les 4 voisins orthogonaux (0 = hors plateau), XS / YS = les
-- coordonnées de la case, RP1 / RP2 = les rangées restantes des camps 1 et 2.
PLAT = TAILLE * TAILLE
VOISINS = {}
XS = {}
YS = {}
RP1 = {}
RP2 = {}
for y = 1, TAILLE
  for x = 1, TAILLE
    i = (y - 1) * TAILLE + x
    g = i - 1
    g = 0 if x == 1
    d = i + 1
    d = 0 if x == TAILLE
    h = i - TAILLE
    h = 0 if y == 1
    b = i + TAILLE
    b = 0 if y == TAILLE
    VOISINS[i] = {g, d, h, b}
    XS[i] = x
    YS[i] = y
    RP1[i] = y - 1
    RP2[i] = TAILLE - y

-- Valeur de mat : la constante de `bg_search` (spec §3, contrat de recherche).
MAT = Recherche.MAT
-- Clés Zobrist (spec §3) : par case et état de pièce (camp × type), par camp
-- au trait, par pièce sortie (camp, type, rang). Les hauteurs ne changent pas
-- pendant une partie : aucune clé de relief n'est nécessaire.
INDICE_TYPE = {explorateur: 1, avant_garde: 2, sentinelle: 3}
ZPIECE = Zobrist.table 100, 6
ZTRAIT = Zobrist.table 2, 1
ZSORTIE = Zobrist.table 6, 2

-- Mises à jour Zobrist INCRÉMENTALES (spec §3) : chaque modification du
-- plateau (pièce retirée ou posée), du camp au trait ou de la liste des
-- sorties applique un XOR — la même opération l'annule. Le rang d'une pièce
-- sortie se compte par (camp, type), et seules les deux premières sorties de
-- chaque couple comptent, comme dans `hachage_reference`.
xor_piece = (jeu, i_case, i_type) ->
  k = ZPIECE[i_case][i_type]
  jeu.h1 = bxor jeu.h1, k[1]
  jeu.h2 = bxor jeu.h2, k[2]
  nil

xor_sortie = (jeu, i_type, rang) ->
  if rang <= 2
    k = ZSORTIE[i_type][rang]
    jeu.h1 = bxor jeu.h1, k[1]
    jeu.h2 = bxor jeu.h2, k[2]
  nil

xor_trait = (jeu, trait) ->
  k = ZTRAIT[trait][1]
  jeu.h1 = bxor jeu.h1, k[1]
  jeu.h2 = bxor jeu.h2, k[2]
  nil

-- Table PLATE de 100 cases remplie à `v` (tampons réutilisés du parcours).
remplir = (t, v) ->
  for i = 1, TAILLE * TAILLE
    t[i] = v
  t

dans = (x, y) -> x >= 1 and x <= TAILLE and y >= 1 and y <= TAILLE

-- Coût d'un pas orthogonal (spec §1) : |Δh| + 1 (plat = 1, monter de 2 = 3).
cout_pas = (h1, h2) -> abs(h1 - h2) + 1

nouveau = (hauteurs, joueur) ->
  jeu = {
    hauteurs: hauteurs
    plateau: {}
    trait: joueur or 1
    scores: {0, 0}
    liste_sorties: {}
    -- Fin de partie (spec §1, points 1–6) : nil ou
    -- {vainqueur: 1|2|"nulle", raison: string}. Le champ s'appelle
    -- `fin_partie` et non `fini`, qui serait masqué par la méthode homonyme
    -- (un champ brut l'emporte toujours sur `__index`).
    fin_partie: nil
    nb_coups: 0
    pile: {}
    compteur: 0
    -- Journal des coups bruts (spec §8.1) : jetons joués, dans l'ordre.
    journal: {}
    -- Camp au trait à la construction, mode de terrain et graine (spec §8.2).
    joueur_initial: joueur or 1
    mode: nil
    graine: nil
    -- Historique des clés de position (spec §1, point 5) : une entrée par
    -- position, position initiale comprise ; `jouer` empile la clé
    -- d'après-coup, `annuler!` tronque à `historique_n`.
    historique: {}
    -- Hachage Zobrist INCRÉMENTAL (spec §3) : `h1`, `h2` suivent le plateau,
    -- le camp au trait et les sorties ; `hachage!` et `cle_position` sont en
    -- O(1) au lieu d'un balayage du plateau.
    h1: 0
    h2: 0
    -- Nombre de pièces sorties par état (camp × type) : rang de ZSORTIE.
    n_sorties: {0, 0, 0, 0, 0, 0}
    -- Cache de la liste de coups de la position courante (invalidé par
    -- `jouer`, `annuler!` et `poser`) : `verifier_fin` et `bg_search`
    -- partagent ainsi un seul calcul.
    coups_cache: nil
    -- Tampons réutilisés du parcours (tables plates de 100 cases, index
    -- `(y − 1) · 10 + x`) ; `b_touched` ne remet à INF que les cases salies
    -- au parcours précédent.
    b_dist: remplir {}, INF
    b_ennemi: remplir {}, INF
    b_touched: {}
    b_touched_n: 0
    b_seaux: {}
    -- Vues PLATES de la position, tenues à jour par `poser`, `jouer` et
    -- `annuler!` : pièces (index de case) et hauteurs. C'est la seule
    -- représentation lue par les boucles chaudes (parcours, évaluation).
    p_plat: {}
    h_plat: remplir {}, 0
  }
  for y = 1, TAILLE
    ligne = {}
    for x = 1, TAILLE
      ligne[x] = nil
      jeu.h_plat[(y - 1) * TAILLE + x] = hauteurs[y][x]
    jeu.plateau[y] = ligne
  setmetatable jeu, Traversal
  -- Clé du camp au trait (le plateau est vide : seules les poses la suivent).
  xor_trait jeu, jeu.trait
  jeu.historique[1] = jeu\cle_position!
  jeu

-- Position de départ complète (spec §1) : les deux camps, colonnes x = 3..8,
-- ordre S V E E V S ; camp 1 en y = 10, camp 2 en y = 1 ; le camp 1 joue.
Traversal.depuis_hauteurs = (hauteurs, joueur=1) ->
  jeu = nouveau hauteurs, joueur
  for camp in *{1, 2}
    sy = RANGEE_DEPART[camp]
    for i, col in ipairs {3, 4, 5, 6, 7, 8}
      jeu\poser col, sy, DISPOSITION[i], camp
  jeu

-- Plateau vide (tests) : les pièces se posent ensuite avec `poser`.
Traversal.vide = (hauteurs, joueur=1) ->
  nouveau hauteurs, joueur

-- Nouvelle partie (spec §3) : `opts` = {mode, graine, joueur}. Le terrain vient
-- du générateur (`Terrain.generer`, mode « aleatoire » par défaut, graine
-- `os.time` par défaut) ; le mode RÉSOLU et la graine sont mémorisés pour
-- l'export `.sav` (spec §8.2).
Traversal.commencer = (opts) ->
  opts or= {}
  mode = opts.mode or "aleatoire"
  graine = opts.graine or os.time!
  hauteurs, mode_resolu = Terrain.generer mode, graine
  jeu = Traversal.depuis_hauteurs hauteurs, opts.joueur or 1
  jeu.mode = mode_resolu
  jeu.graine = graine
  jeu

-- Pose d'une pièce (spec §2) : `type` et `camp` explicites. Tant qu'aucun
-- coup n'est joué, recalcule la dernière clé d'historique pour que les
-- positions construites par poses successives soient correctes (spec §1,
-- point 5).
Traversal.poser = (x, y, type, camp) =>
  @compteur += 1
  piece = {type: type, camp: camp, id: @compteur}
  @plateau[y][x] = piece
  i = (y - 1) * TAILLE + x
  @p_plat[i] = piece
  xor_piece @, i, (camp - 1) * 3 + INDICE_TYPE[type]
  @coups_cache = nil
  if #@pile == 0
    if #@historique == 0
      @historique[1] = @\cle_position!
    else
      @historique[#@historique] = @\cle_position!
  nil

-- Clé de position (spec §1, point 5) : trait + pièces du plateau + sorties,
-- condensés par le hachage Zobrist incrémental — même rôle que l'ancienne
-- chaîne triée, en O(1). Deux positions identiques ont la même clé, et
-- `annuler!` restaure la clé de l'état précédent par construction.
Traversal.cle_position = => "#{@h1}:#{@h2}"

-- Avancée d'un camp (spec §1, point 4) : distance de sa pièce la plus proche
-- de la sortie (rangées restantes : y − 1 pour le camp 1, 10 − y pour le
-- camp 2) et, à distance égale, force de base de la plus forte d'entre elles.
-- Renvoie distance, force (distance 99, force 0 si aucune pièce).
Traversal.avancee = (camp) =>
  d_min = 99
  f_max = 0
  pp = @p_plat
  for i = 1, PLAT
    p = pp[i]
    if p and p.camp == camp
      d = RP2[i]
      d = RP1[i] if camp == 1
      f = FORCE[p.type]
      if d < d_min or (d == d_min and f > f_max)
        d_min = d
        f_max = f
  return d_min, f_max

-- Accesseurs.
Traversal.hauteur = (x, y) => @hauteurs[y][x]
Traversal.cout = (x1, y1, x2, y2) => abs(@hauteurs[y1][x1] - @hauteurs[y2][x2]) + 1
Traversal.piece = (x, y) => @plateau[y][x]
Traversal.joueur = => @trait
Traversal.score = (camp) => @scores[camp]
Traversal.sorties = => @liste_sorties

-- Nom de case du journal (spec §8.1) : celui du camp 1, rangée 1 en bas
-- (y moteur 10 → rangée 1). Les rangées virtuelles de sortie tombent hors
-- plateau (y virtuel 0 → rangée 11, y virtuel 11 → rangée 0) : `Notation.nom`
-- ne borne pas la rangée, il les nomme donc directement.
nom_case = (x, y) -> Notation.nom x, y, TAILLE, false

-- Jeton d'un coup (spec §8.1) : origine + destination, un `x` décoratif entre
-- les deux pour une attaque. Ex. `e1e2`, `e1xe2`, `e10e11`, `e1e0`.
Traversal.jeton = (coup) =>
  depart = nom_case coup.x1, coup.y1
  arrivee = nom_case coup.x2, coup.y2
  if coup.genre == "attaque"
    depart .. "x" .. arrivee
  else
    depart .. arrivee

-- Coup de `coups!` correspondant à un jeton du journal, nil si le jeton n'est
-- pas un coup légal de la position courante (jeton inconnu ou illégal).
Traversal.coup_depuis_jeton = (s) =>
  return nil unless s and s != ""
  for coup in *@\coups!
    return coup if @\jeton(coup) == s
  nil

-- Copie du journal des coups joués (jetons §8.1, dans l'ordre).
Traversal.coups_joues = =>
  copie = {}
  for jeton in *@journal
    copie[#copie + 1] = jeton
  copie

-- Export `.sav` (spec §8.2) : en-tête « joueur initial mode graine », journal
-- joint par `|` (ligne vide si aucun coup), puis les 10 lignes de hauteurs.
Traversal.exporter = =>
  mode = @mode or "plat"
  graine = @graine or 0
  entete = "#{@joueur_initial} #{mode} #{graine}"
  journal = concat @journal, "|"
  "#{entete}\n#{journal}\n#{Terrain.vers_texte @hauteurs}"

-- Rejeu d'un journal depuis la position de départ (spec §8.2) : source unique
-- de vérité, l'état et l'historique de répétition se reconstruisent en
-- rejouant. Renvoie le jeu, ou nil et un message d'erreur (jeton illégal).
Traversal.rejouer = (hauteurs, joueur, jetons) ->
  jeu = Traversal.depuis_hauteurs hauteurs, joueur
  jetons or= {}
  for i, jeton in ipairs jetons
    coup = jeu\coup_depuis_jeton jeton
    unless coup
      return nil, "jeton illegal en position #{i} : « #{jeton} »"
    jeu\jouer coup
  jeu

-- Import `.sav` (spec §8.2) : relit l'en-tête, les hauteurs, puis rejoue le
-- journal. Renvoie le jeu, ou nil et un message d'erreur (texte mal formé,
-- hauteurs invalides, jeton illégal).
Traversal.importer = (texte) ->
  return nil, "texte vide" unless texte and texte != ""
  propre = texte\gsub "\r", ""
  lignes = {}
  for l in (propre .. "\n")\gmatch "(.-)\n"
    lignes[#lignes + 1] = l
  -- un unique saut de ligne final éventuel ne compte pas comme une ligne
  if #lignes > 0 and lignes[#lignes] == ""
    lignes[#lignes] = nil
  if #lignes != TAILLE + 2
    return nil, "nombre de lignes invalide : #{#lignes} (attendu #{TAILLE + 2})"
  joueur, mode, graine = lignes[1]\match "^([12])%s+(%S+)%s+(%-?%d+)$"
  return nil, "en-tete invalide : « #{lignes[1]} »" unless joueur
  relief = {}
  for i = 3, TAILLE + 2
    relief[#relief + 1] = lignes[i]
  hauteurs, err = Terrain.depuis_texte concat relief, "\n"
  return nil, err unless hauteurs
  jeu, err = Traversal.rejouer hauteurs, tonumber(joueur), Notation.separer lignes[2]
  return nil, err unless jeu
  jeu.mode = mode
  jeu.graine = tonumber graine
  jeu

-- Parcours par coût croissant depuis la case de départ (spec §1) : pas
-- orthogonaux de coût |Δh|+1, budget = mouvement de la pièce. Les cases
-- occupées sont TERMINALES : une case ennemie atteinte devient une cible
-- d'attaque au coût MINIMAL, on ne traverse jamais une pièce (amie ou
-- ennemie) ; la case de départ n'est jamais une destination.
--
-- Dijkstra à SEAUX (coûts entiers, budget ≤ 5) : seules les cases
-- atteignables dans le budget sont visitées, au lieu du Bellman-Ford sur tout
-- le plateau. Les deux grilles de résultats sont des tables PLATES (index
-- `(y − 1) · 10 + x`) réutilisées d'un appel à l'autre : aucune allocation par
-- appel, et seules les cases salies au parcours précédent sont remises à INF.
-- Une case jamais atteinte dans le budget vaut INF. Les tampons rendus sont
-- écrasés par le parcours suivant.
Traversal.parcours_plat = (x, y, budget, camp) =>
  dist = @b_dist
  dist_ennemi = @b_ennemi
  touched = @b_touched
  for i = 1, @b_touched_n
    j = touched[i]
    dist[j] = INF
    dist_ennemi[j] = INF
  @b_touched_n = 0
  -- Un seau par coût entier de 0 au budget ; l'indice 0 compte les cases.
  seaux = @b_seaux
  for b = 0, budget
    s = seaux[b]
    if s
      s[0] = 0
    else
      s = {}
      seaux[b] = s
      s[0] = 0
  pp = @p_plat
  hp = @h_plat
  depart = (y - 1) * TAILLE + x
  dist[depart] = 0
  touched[1] = depart
  @b_touched_n = 1
  seau0 = seaux[0]
  seau0[0] = 1
  seau0[1] = depart
  for b = 0, budget
    s = seaux[b]
    n = s[0]
    k = 1
    while k <= n
      i = s[k]
      k += 1
      -- entrée périmée : la case a été atteinte moins cher depuis
      if dist[i] == b
        h0 = hp[i]
        v = VOISINS[i]
        for d = 1, 4
          j = v[d]
          if j != 0
            c = b + abs(hp[j] - h0) + 1
            if c <= budget
              occ = pp[j]
              if occ == nil
                if c < dist[j]
                  if dist[j] == INF
                    @b_touched_n += 1
                    touched[@b_touched_n] = j
                  dist[j] = c
                  sc = seaux[c]
                  m = sc[0] + 1
                  sc[0] = m
                  sc[m] = j
              elseif occ.camp != camp
                if c < dist_ennemi[j]
                  if dist_ennemi[j] == INF
                    @b_touched_n += 1
                    touched[@b_touched_n] = j
                  dist_ennemi[j] = c
  dist, dist_ennemi

-- Parcours PUBLIC (interface : mouvement restant affiché par l'aide) : mêmes
-- coûts que `parcours_plat`, rendus en grilles `[y][x]` neuves (INF = non
-- atteinte), indépendantes des tampons internes.
Traversal.parcours = (x, y, budget, camp) =>
  dp, ep = @\parcours_plat x, y, budget, camp
  dist = {}
  dist_ennemi = {}
  for yy = 1, TAILLE
    dl = {}
    de = {}
    for xx = 1, TAILLE
      i = (yy - 1) * TAILLE + xx
      dl[xx] = dp[i]
      de[xx] = ep[i]
    dist[yy] = dl
    dist_ennemi[yy] = de
  dist, dist_ennemi

-- Ancien parcours (Bellman-Ford sur tout le plateau, grilles 10 × 10) :
-- RÉFÉRENCE des tests seulement, pour vérifier que le Dijkstra à seaux rend
-- exactement les mêmes coûts.
Traversal.parcours_reference = (jeu, x, y, budget, camp) ->
  dist = {}
  dist_ennemi = {}
  for yy = 1, TAILLE
    dl = {}
    de = {}
    for xx = 1, TAILLE
      dl[xx] = INF
      de[xx] = INF
    dist[yy] = dl
    dist_ennemi[yy] = de
  dist[y][x] = 0
  change = true
  while change
    change = false
    for yy = 1, TAILLE
      for xx = 1, TAILLE
        d = dist[yy][xx]
        if d < INF
          for dvec in *DIRS
            dx, dy = dvec[1], dvec[2]
            nx = xx + dx
            ny = yy + dy
            if dans nx, ny
              c = d + cout_pas(jeu.hauteurs[ny][nx], jeu.hauteurs[yy][xx])
              if c <= budget
                occ = jeu.plateau[ny][nx]
                if occ == nil or (nx == x and ny == y)
                  if c < dist[ny][nx]
                    dist[ny][nx] = c
                    change = true
                elseif occ.camp != camp
                  if c < dist_ennemi[ny][nx]
                    dist_ennemi[ny][nx] = c
                    change = true
  dist, dist_ennemi

-- Forces de combat (spec §1, D11, D15) : force d'attaque = force de base de
-- l'attaquant + modificateur de hauteur (hauteur de la case de DÉPART
-- comparée à celle de la case CIBLE : plus haute +1, plus basse −1,
-- égale 0) + somme des forces de base des AUTRES pièces amies
-- orthogonalement adjacentes à la case cible (l'attaquant exclu) + 1 pour
-- l'avant-garde si le coût minimal vaut exactement 4 (D10). Force de
-- défense = force de base du défenseur + 1 par pièce amie du défenseur
-- orthogonalement adjacente à lui. `bonus` désactive le bonus d'avant-garde
-- (coups spéciaux).
Traversal.forces = (p, x, y, cx, cy, cout_min, bonus) =>
  camp = p.camp
  h_depart = @hauteurs[y][x]
  h_cible = @hauteurs[cy][cx]
  mod = 0
  if h_depart > h_cible
    mod = 1
  elseif h_depart < h_cible
    mod = -1
  force_att = FORCE[p.type] + mod
  renfort = 0
  -- Voisins orthogonaux de la case cible, déroulés : plus d'itérateur alloué
  -- par appel (`for dvec in *DIRS`).
  plan = @plateau
  if cx > 1
    voisin = plan[cy][cx - 1]
    if voisin
      if voisin.camp == camp
        if not (cx - 1 == x and cy == y)
          force_att += FORCE[voisin.type]
      else
        renfort += 1
  if cx < TAILLE
    voisin = plan[cy][cx + 1]
    if voisin
      if voisin.camp == camp
        if not (cx + 1 == x and cy == y)
          force_att += FORCE[voisin.type]
      else
        renfort += 1
  if cy > 1
    voisin = plan[cy - 1][cx]
    if voisin
      if voisin.camp == camp
        if not (cx == x and cy - 1 == y)
          force_att += FORCE[voisin.type]
      else
        renfort += 1
  if cy < TAILLE
    voisin = plan[cy + 1][cx]
    if voisin
      if voisin.camp == camp
        if not (cx == x and cy + 1 == y)
          force_att += FORCE[voisin.type]
      else
        renfort += 1
  defenseur = plan[cy][cx]
  force_def = FORCE[defenseur.type] + renfort
  if bonus and p.type == "avant_garde" and cout_min == 4
    force_att += 1
  force_att, force_def

-- Coups spéciaux de l'Explorateur (spec §1, D3, D4) : 4 diagonales et 4 sauts
-- orthogonaux de 2 cases depuis la case de départ, hauteur IGNORÉE ; le saut
-- exige que la case intermédiaire soit sur le plateau et vide ; l'arrivée
-- doit être une case NON déjà atteignable par le parcours normal (ni case
-- vide atteinte, ni cible d'attaque atteinte) ; une arrivée hors plateau
-- DANS LA DIRECTION DE SORTIE, sur une colonne du plateau, est une sortie
-- par cette colonne, si la colonne n'a pas déjà une sortie.
Traversal.coups_speciaux = (x, y, dist, dist_ennemi, colonnes, liste) =>
  p = @plateau[y][x]
  camp = p.camp
  mv = MOUVEMENT[p.type]
  y_sortie = SORTIE_VIRTUELLE[camp]
  for dvec in *DIAGONALES
    dx, dy = dvec[1], dvec[2]
    nx = x + dx
    ny = y + dy
    if dans nx, ny
      occ = @plateau[ny][nx]
      if occ == nil
        if dist[(ny - 1) * TAILLE + nx] > mv
          liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: ny, genre: "pas", special: "diagonale", prise: nil, force_att: nil, force_def: nil}
      elseif occ.camp != camp
        if dist_ennemi[(ny - 1) * TAILLE + nx] > mv
          force_att, force_def = @\forces p, x, y, nx, ny, 1, false
          if force_att >= force_def
            liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: ny, genre: "attaque", special: "diagonale", prise: occ, force_att: force_att, force_def: force_def}
    else
      if (camp == 1 and ny < 1) or (camp == 2 and ny > TAILLE)
        if dans(nx, 1) and not colonnes[nx]
          colonnes[nx] = true
          liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: y_sortie, genre: "sortie", special: "diagonale", prise: nil, force_att: nil, force_def: nil}
  for dvec in *SAUTS
    dx, dy = dvec[1], dvec[2]
    nx = x + dx
    ny = y + dy
    ix = x + dx / 2
    iy = y + dy / 2
    saut_possible = dans(ix, iy) and @plateau[iy][ix] == nil
    if dans nx, ny
      if saut_possible
        occ = @plateau[ny][nx]
        if occ == nil
          if dist[(ny - 1) * TAILLE + nx] > mv
            liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: ny, genre: "pas", special: "saut", prise: nil, force_att: nil, force_def: nil}
        elseif occ.camp != camp
          if dist_ennemi[(ny - 1) * TAILLE + nx] > mv
            force_att, force_def = @\forces p, x, y, nx, ny, 1, false
            if force_att >= force_def
              liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: ny, genre: "attaque", special: "saut", prise: occ, force_att: force_att, force_def: force_def}
    else
      if (camp == 1 and ny < 1) or (camp == 2 and ny > TAILLE)
        if dans(nx, 1) and saut_possible and not colonnes[nx]
          colonnes[nx] = true
          liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: y_sortie, genre: "sortie", special: "saut", prise: nil, force_att: nil, force_def: nil}
  nil

-- Tous les coups d'une pièce (spec §1), dans un ordre déterministe :
-- pas vers les cases vides, attaques, sorties, puis coups spéciaux.
Traversal.coups_piece = (x, y) =>
  p = @plateau[y][x]
  camp = p.camp
  mv = MOUVEMENT[p.type]
  liste = {}
  dist, dist_ennemi = @\parcours_plat x, y, mv, camp
  depart = (y - 1) * TAILLE + x
  pp = @p_plat
  -- (a) pas vers les cases VIDES ; l'ordre y puis x est celui des tables
  -- plates, donc identique à celui de la référence.
  i = 0
  for yy = 1, TAILLE
    for xx = 1, TAILLE
      i += 1
      if i != depart and dist[i] <= mv
        liste[#liste + 1] = {x1: x, y1: y, x2: xx, y2: yy, genre: "pas", special: nil, prise: nil, force_att: nil, force_def: nil}
  -- (b) attaques : une attaque perdante n'est jamais proposée
  i = 0
  for yy = 1, TAILLE
    for xx = 1, TAILLE
      i += 1
      d = dist_ennemi[i]
      if d <= mv
        force_att, force_def = @\forces p, x, y, xx, yy, d, true
        if force_att >= force_def
          liste[#liste + 1] = {x1: x, y1: y, x2: xx, y2: yy, genre: "attaque", special: nil, prise: pp[i], force_att: force_att, force_def: force_def}
  -- (c) sorties (D1) : chaque case de la rangée de sortie atteinte avec
  -- reste >= 1 (coût minimal <= mouvement - 1), plus la case de départ si
  -- la pièce s'y trouve déjà ; une seule sortie par colonne.
  rangee = RANGEE_SORTIE[camp]
  y_sortie = SORTIE_VIRTUELLE[camp]
  colonnes = {}
  base = (rangee - 1) * TAILLE
  for xx = 1, TAILLE
    if pp[base + xx] == nil and dist[base + xx] <= mv - 1
      colonnes[xx] = true
  if y == rangee
    colonnes[x] = true
  for xx = 1, TAILLE
    if colonnes[xx]
      liste[#liste + 1] = {x1: x, y1: y, x2: xx, y2: y_sortie, genre: "sortie", special: nil, prise: nil, force_att: nil, force_def: nil}
  -- (d) coups spéciaux de l'Explorateur
  if p.type == "explorateur"
    @\coups_speciaux x, y, dist, dist_ennemi, colonnes, liste
  liste

-- Liste DÉTERMINISTE des coups du camp au trait (spec §3, contrat bg_search) :
-- {x1, y1, x2, y2, genre: "pas"|"attaque"|"sortie", special: nil|
-- "diagonale"|"saut", prise: pièce|nil, force_att, force_def}.
-- La liste est calculée UNE fois par position, à la demande, puis mise en
-- cache : `coups!` rend LA table du cache telle quelle, sans copie. Deux
-- appels rendent donc la même table et les mêmes objets de coup ; `bg_search`
-- la trie en place (et non une copie), et un appelant qui veut la modifier
-- sans affecter les autres doit en faire une copie lui-même.
-- `verifier_fin` (détection de blocage) partage ce calcul via
-- `coups_en_cache!`, qui rend la même table.
Traversal.coups = =>
  -- La partie terminée n'a plus de coups (spec §1, points 1–6).
  return {} if @fin_partie
  c = @coups_cache
  unless c
    c = @\calculer_coups!
    @coups_cache = c
  c

-- Liste de coups de la position courante, SANS recopier le cache : même
-- table que `coups!`. Sert au test de blocage de `verifier_fin`.
Traversal.coups_en_cache = =>
  c = @coups_cache
  unless c
    c = @\calculer_coups!
    @coups_cache = c
  c

-- Vrai si le camp au trait a au moins un coup légal (test de blocage, spec §1
-- point 6) : sort dès le premier coup trouvé, sans construire la liste
-- complète. Équivalent exact de `#coups! > 0`.
--
-- Chemin rapide : un pas orthogonal vers une case VIDE et dont le coût
-- (`cout_pas`, entrée comprise) tient dans le mouvement de la pièce est
-- toujours un coup légal. On l'essaie d'abord sur toutes les pièces du camp,
-- sans lancer `parcours_plat` ni allouer la liste de `coups_piece`. Ce n'est
-- que si aucune pièce n'a un tel pas trivial qu'on retombe sur le calcul
-- complet, seul capable de trouver une attaque, une sortie ou un coup
-- spécial (explorateur).
Traversal.a_un_coup = =>
  pp = @p_plat
  hp = @h_plat
  trait = @trait
  for i = 1, PLAT
    p = pp[i]
    if p and p.camp == trait
      h0 = hp[i]
      mv = MOUVEMENT[p.type]
      v = VOISINS[i]
      for d = 1, 4
        j = v[d]
        if j != 0 and pp[j] == nil and cout_pas(h0, hp[j]) <= mv
          return true
  -- Repli : aucune pièce n'a de pas trivial ; il peut rester une attaque,
  -- une sortie ou un coup spécial.
  for i = 1, PLAT
    p = pp[i]
    if p and p.camp == trait
      return true if #(@\coups_piece XS[i], YS[i]) > 0
  false

-- Calcul complet de la liste des coups (camp au trait), dans l'ordre
-- déterministe : pièces en ordre de balayage, puis coups de chaque pièce.
Traversal.calculer_coups = =>
  liste = {}
  pp = @p_plat
  for i = 1, PLAT
    p = pp[i]
    if p and p.camp == @trait
      sous = @\coups_piece XS[i], YS[i]
      for c in *sous
        liste[#liste + 1] = c
  liste

-- Priorité d'ordonnancement (méthode OPTIONNELLE du contrat `bg_search`, plus
-- grand = exploré d'abord) : sorties d'abord (une sentinelle sortie gagne
-- immédiatement, donc encore plus haut), puis attaques classées par force du
-- défenseur (à défenseur égal, le meilleur échange d'abord), puis pas qui
-- avancent vers la sortie. N'influe que sur l'ordre d'exploration, jamais sur
-- les coups légaux ni sur l'évaluation.
Traversal.ordre = (coup) =>
  p = @plateau[coup.y1][coup.x1]
  return 0 unless p
  if coup.genre == "sortie"
    return 3000000 if p.type == "sentinelle"
    return 2000000
  if coup.genre == "attaque"
    fa = coup.force_att or 0
    fd = coup.force_def or 0
    return 1000000 + 1000 * fd + 100 * (fa - fd)
  camp = p.camp
  reste = coup.y2 - 1
  reste = TAILLE - coup.y2 if camp == 2
  10000 - 1000 * reste

-- Application d'un coup (spec §1) : prise retirée, pièce déplacée ; pour une
-- sortie la pièce quitte le plateau, rejoint `sorties` et marque les points
-- de son camp ; le trait change, le compteur de coups augmente, un
-- enregistrement d'annulation est empilé.
Traversal.jouer = (coup) =>
  x1 = coup.x1
  y1 = coup.y1
  x2 = coup.x2
  y2 = coup.y2
  p = @plateau[y1][x1]
  error "coup sans pièce en #{x1},#{y1}" unless p
  -- La position change : le cache de coups et le hachage suivent.
  @coups_cache = nil
  i_type = (p.camp - 1) * 3 + INDICE_TYPE[p.type]
  i_de = (y1 - 1) * TAILLE + x1
  i_vers = (y2 - 1) * TAILLE + x2
  enregistrement = {
    piece: p
    de: {x1, y1}
    vers: {x2, y2}
    genre: coup.genre
    prise: nil
    score_avant: {@scores[1], @scores[2]}
    sorties_n: #@liste_sorties
    nb_coups_avant: @nb_coups
    trait_avant: @trait
    fini_avant: @fin_partie
    historique_n: #@historique
    journal_avant: #@journal
  }
  if coup.genre == "sortie"
    @plateau[y1][x1] = nil
    @p_plat[i_de] = nil
    @liste_sorties[#@liste_sorties + 1] = {camp: p.camp, type: p.type}
    @scores[p.camp] += FORCE[p.type]
    xor_piece @, i_de, i_type
    n = @n_sorties[i_type] + 1
    @n_sorties[i_type] = n
    xor_sortie @, i_type, n
  else
    prise = @plateau[y2][x2]
    if prise and prise.camp != p.camp
      enregistrement.prise = prise
      @plateau[y2][x2] = nil
      xor_piece @, i_vers, (prise.camp - 1) * 3 + INDICE_TYPE[prise.type]
    @plateau[y2][x2] = p
    @plateau[y1][x1] = nil
    @p_plat[i_vers] = p
    @p_plat[i_de] = nil
    xor_piece @, i_de, i_type
    xor_piece @, i_vers, i_type
  @nb_coups += 1
  xor_trait @, @trait
  @trait = 3 - @trait
  xor_trait @, @trait
  @\verifier_fin coup, p
  @journal[#@journal + 1] = @\jeton coup
  @pile[#@pile + 1] = enregistrement
  nil

-- Fin de partie (spec §1 « Fin de partie », points 1 à 6) : évaluée après
-- chaque action, à la PREMIÈRE condition remplie. Appelée après le changement
-- de trait et l'incrément du compteur : le point 6 teste donc le camp
-- désormais au trait, et le point 5 empile la clé d'après-coup.
Traversal.verifier_fin = (coup, p) =>
  if coup.genre == "sortie" and #@liste_sorties == 1 and p.type == "sentinelle"
    -- 1) Sentinelle toute première pièce sortie : victoire immédiate.
    @fin_partie = {vainqueur: p.camp, raison: "sentinelle"}
  elseif #@liste_sorties >= 2
    -- 2) Deux pièces sorties : plus haut score gagne, égalité = nulle.
    @fin_partie = {vainqueur: @\vainqueur_points!, raison: "deux_pieces"}
  elseif not @\camp_present(1) or not @\camp_present(2)
    -- 3) Élimination : chaque camp ajoute à son score la force de base de
    -- sa plus forte pièce restante sur le plateau (0 si aucune).
    for camp in *{1, 2}
      @scores[camp] += @\plus_forte camp
    @fin_partie = {vainqueur: @\vainqueur_points!, raison: "elimination"}
  if @fin_partie
    return nil
  if @nb_coups >= 200
    -- 4) Limite de 200 plis (spec §1, D8–D9) : score, sinon pièce la plus
    -- proche de la sortie, à distance égale la plus forte, sinon nulle.
    if @scores[1] != @scores[2]
      @fin_partie = {vainqueur: @\vainqueur_points!, raison: "limite", detail: "points"}
    else
      d1, f1 = @\avancee 1
      d2, f2 = @\avancee 2
      if d1 < d2 or (d1 == d2 and f1 > f2)
        @fin_partie = {vainqueur: 1, raison: "limite", detail: "avancee"}
      elseif d2 < d1 or (d1 == d2 and f2 > f1)
        @fin_partie = {vainqueur: 2, raison: "limite", detail: "avancee"}
      else
        @fin_partie = {vainqueur: "nulle", raison: "limite", detail: nil}
    return nil
  -- 5) Répétition (spec §1, D13) : empile la clé d'après-coup, puis pour
  -- f pair de 2 à plancher(n/3), si les trois derniers blocs de f clés sont
  -- identiques élément par élément → nulle.
  @historique[#@historique + 1] = @\cle_position!
  -- Le moteur de référence ne compte que les positions qui SUIVENT un coup :
  -- la position initiale (historique[1]) n'entre jamais dans un bloc.
  n = #@historique
  f = 2
  while 3 * f <= n - 1
    egales = true
    for i = 1, f
      if @historique[n - f + i] != @historique[n - 2 * f + i] or @historique[n - f + i] != @historique[n - 3 * f + i]
        egales = false
        break
    if egales
      @fin_partie = {vainqueur: "nulle", raison: "repetition"}
      return nil
    f += 2
  -- 6) Blocage (spec §1, D5) : si le camp désormais au trait n'a aucun coup
  -- légal, il perd. `coups!` renvoie {} si la partie est finie, donc ce test
  -- ne s'applique qu'à une partie encore en cours.
  bloque = nil
  if @coups_cache
    bloque = #@coups_cache == 0
  else
    bloque = not @\a_un_coup!
  if bloque
    @fin_partie = {vainqueur: 3 - @trait, raison: "blocage"}
  nil

-- Camp en tête aux points ; égalité → "nulle".
Traversal.vainqueur_points = =>
  return "nulle" if @scores[1] == @scores[2]
  return 1 if @scores[1] > @scores[2]
  2

-- Ce camp a encore au moins une pièce sur le plateau ?
Traversal.camp_present = (camp) =>
  pp = @p_plat
  for i = 1, PLAT
    p = pp[i]
    if p and p.camp == camp
      return true
  false

-- Force de base de la plus forte pièce d'un camp sur le plateau (0 si aucune).
Traversal.plus_forte = (camp) =>
  m = 0
  pp = @p_plat
  for i = 1, PLAT
    p = pp[i]
    if p and p.camp == camp and FORCE[p.type] > m
      m = FORCE[p.type]
  m

-- État de fin (spec §1, points 1–6) : `fin!` dit si la partie est terminée,
-- `fini!` donne {vainqueur: 1|2|"nulle", raison: ...} ou nil.
-- Contrat de `bg_search` (et de `bg_eval_search`) : nil tant que la partie
-- continue ; sinon un SCORE du point de vue du camp au trait : MAT s'il a
-- gagné, −MAT s'il a perdu, 0 pour une nulle (0 reste vrai en Lua : `fin!`
-- s'emploie aussi comme simple test « partie finie ? »).
Traversal.fin = =>
  f = @fin_partie
  return nil unless f
  return 0 if f.vainqueur == "nulle"
  return MAT if f.vainqueur == @trait
  -MAT
Traversal.fini = => @fin_partie

-- Résultat au format PGN, nil si la partie est en cours.
Traversal.resultat = =>
  f = @fin_partie
  return nil if not f
  return "1/2-1/2" if f.vainqueur == "nulle"
  return "1-0" if f.vainqueur == 1
  "0-1"

-- Annulation EXACTE (spec §3, contrat bg_search) : plateau, prise, score,
-- sorties, compteur de coups, trait et fin de partie restaurés à l'état
-- précédent (y compris les points d'élimination).
Traversal.annuler = =>
  return nil if #@pile == 0
  e = @pile[#@pile]
  @pile[#@pile] = nil
  @coups_cache = nil
  piece = e.piece
  i_type = (piece.camp - 1) * 3 + INDICE_TYPE[piece.type]
  i_de = (e.de[2] - 1) * TAILLE + e.de[1]
  i_vers = (e.vers[2] - 1) * TAILLE + e.vers[1]
  if e.genre == "sortie"
    @plateau[e.de[2]][e.de[1]] = e.piece
    @p_plat[i_de] = e.piece
    @liste_sorties[#@liste_sorties] = nil
    n = @n_sorties[i_type]
    xor_sortie @, i_type, n
    @n_sorties[i_type] = n - 1
    xor_piece @, i_de, i_type
  else
    @plateau[e.vers[2]][e.vers[1]] = nil
    @plateau[e.de[2]][e.de[1]] = e.piece
    @p_plat[i_vers] = nil
    @p_plat[i_de] = e.piece
    xor_piece @, i_vers, i_type
    xor_piece @, i_de, i_type
    if e.prise
      @plateau[e.vers[2]][e.vers[1]] = e.prise
      @p_plat[i_vers] = e.prise
      xor_piece @, i_vers, (e.prise.camp - 1) * 3 + INDICE_TYPE[e.prise.type]
  @scores[1] = e.score_avant[1]
  @scores[2] = e.score_avant[2]
  @nb_coups = e.nb_coups_avant
  xor_trait @, @trait
  @trait = e.trait_avant
  xor_trait @, @trait
  @fin_partie = e.fini_avant
  while #@historique > e.historique_n
    @historique[#@historique] = nil
  while #@journal > e.journal_avant
    @journal[#@journal] = nil
  nil

-- Hachage Zobrist (spec §3, contrat bg_search) : deux entiers 32 bits
-- (`h1, h2 = jeu\hachage!`), maintenus INCRÉMENTALEMENT par `jouer`,
-- `annuler!` et `poser` (XOR des clés touchées). O(1) : c'est la même valeur
-- que `hachage_reference`, qui recompte tout le plateau.
Traversal.hachage = => @h1, @h2

-- Hachage complet de référence (ancien calcul O(plateau), gardé pour le test
-- de cohérence de l'incrémental). Clés des pièces (camp, type, case), du camp
-- au trait et des pièces sorties par (camp, type) et rang.
Traversal.hachage_reference = (jeu) ->
  h1, h2 = 0, 0
  for y = 1, TAILLE
    for x = 1, TAILLE
      p = jeu.plateau[y][x]
      if p
        k = ZPIECE[(y - 1) * TAILLE + x][(p.camp - 1) * 3 + INDICE_TYPE[p.type]]
        h1 = bxor h1, k[1]
        h2 = bxor h2, k[2]
  k = ZTRAIT[jeu.trait][1]
  h1 = bxor h1, k[1]
  h2 = bxor h2, k[2]
  vus = {}
  for st in *jeu.liste_sorties
    i = (st.camp - 1) * 3 + INDICE_TYPE[st.type]
    vus[i] = (vus[i] or 0) + 1
    if vus[i] <= 2
      k = ZSORTIE[i][vus[i]]
      h1 = bxor h1, k[1]
      h2 = bxor h2, k[2]
  h1, h2

-- Évaluation (spec §3, §9), du point de vue du camp au trait :
--   120 · (écart de score)
-- +  40 · (Σ force · (9 − rangées restantes) / 9, mien − sien)
-- +  15 · (Σ des forces sur le plateau, mien − sien)
-- Rangées restantes : y − 1 pour le camp 1, 10 − y pour le camp 2. Le tout est
-- accumulé en neuvièmes entiers, pour une division finale unique (et une
-- antisymétrie exacte entre positions miroir). Partie finie : ±MAT, ou 0 pour
-- une nulle, toujours du point de vue du camp au trait.
Traversal.evaluer = =>
  f = @fin_partie
  if f
    return 0 if f.vainqueur == "nulle"
    return MAT if f.vainqueur == @trait
    return -MAT
  trait = @trait
  neuf = 1080 * (@scores[trait] - @scores[3 - trait])
  pp = @p_plat
  for i = 1, PLAT
    p = pp[i]
    if p
      force = FORCE[p.type]
      reste = RP1[i]
      reste = RP2[i] if p.camp == 2
      v = (40 * (9 - reste) + 135) * force
      if p.camp == trait
        neuf += v
      else
        neuf -= v
  neuf / 9

Traversal

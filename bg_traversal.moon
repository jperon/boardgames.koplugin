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
-- HORS PÉRIMÈTRE (prévu aux lots suivants) : journal, export / import,
-- générateur de terrain, hachage et évaluation.
--
-- Représentation (spec §2) : `x` de 1 à 10 de gauche à droite, `y` de 1 à 10
-- de haut en bas ; `hauteurs[y][x]` (entier) ; `plateau[y][x]` = nil |
-- {type: "explorateur"|"avant_garde"|"sentinelle", camp: 1|2, id: n}.
import abs from math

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
    -- Historique des clés de position (spec §1, point 5) : une entrée par
    -- position, position initiale comprise ; `jouer` empile la clé
    -- d'après-coup, `annuler!` tronque à `historique_n`.
    historique: {}
  }
  for y = 1, TAILLE
    ligne = {}
    for x = 1, TAILLE
      ligne[x] = nil
    jeu.plateau[y] = ligne
  setmetatable jeu, Traversal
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

-- Pose d'une pièce (spec §2) : `type` et `camp` explicites. Tant qu'aucun
-- coup n'est joué, recalcule la dernière clé d'historique pour que les
-- positions construites par poses successives soient correctes (spec §1,
-- point 5).
Traversal.poser = (x, y, type, camp) =>
  @compteur += 1
  @plateau[y][x] = {type: type, camp: camp, id: @compteur}
  if #@pile == 0
    if #@historique == 0
      @historique[1] = @\cle_position!
    else
      @historique[#@historique] = @\cle_position!
  nil

-- Clé de position (spec §1, point 5) : trait + pièces du plateau triées
-- (camp, type, x, y) + sorties triées (camp, type).
Traversal.cle_position = =>
  morceaux = {"t#{@trait}"}
  pieces = {}
  for y = 1, TAILLE
    for x = 1, TAILLE
      p = @plateau[y][x]
      if p
        pieces[#pieces + 1] = "#{p.camp}:#{p.type}:#{x}:#{y}"
  table.sort pieces
  for s in *pieces
    morceaux[#morceaux + 1] = s
  morceaux[#morceaux + 1] = "s"
  sorties = {}
  for st in *@liste_sorties
    sorties[#sorties + 1] = "#{st.camp}:#{st.type}"
  table.sort sorties
  for s in *sorties
    morceaux[#morceaux + 1] = s
  table.concat morceaux, "|"

-- Avancée d'un camp (spec §1, point 4) : distance de sa pièce la plus proche
-- de la sortie (rangées restantes : y − 1 pour le camp 1, 10 − y pour le
-- camp 2) et, à distance égale, force de base de la plus forte d'entre elles.
-- Renvoie distance, force (distance 99, force 0 si aucune pièce).
Traversal.avancee = (camp) =>
  d_min = 99
  f_max = 0
  for y = 1, TAILLE
    for x = 1, TAILLE
      p = @plateau[y][x]
      if p and p.camp == camp
        d = 10 - y
        if camp == 1
          d = y - 1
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

-- Parcours par coût croissant depuis la case de départ (spec §1) : pas
-- orthogonaux de coût |Δh|+1, budget = mouvement de la pièce. Les cases
-- occupées sont TERMINALES : une case ennemie atteinte devient une cible
-- d'attaque au coût MINIMAL, on ne traverse jamais une pièce (amie ou
-- ennemie) ; la case de départ n'est jamais une destination.
-- Renvoie les coûts minimaux des cases vides et des cases ennemies.
Traversal.parcours = (x, y, budget, camp) =>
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
              c = d + cout_pas(@hauteurs[ny][nx], @hauteurs[yy][xx])
              if c <= budget
                occ = @plateau[ny][nx]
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
  for dvec in *DIRS
    dx, dy = dvec[1], dvec[2]
    ax = cx + dx
    ay = cy + dy
    if dans ax, ay
      voisin = @plateau[ay][ax]
      if voisin
        if voisin.camp == camp
          if not (ax == x and ay == y)
            force_att += FORCE[voisin.type]
        else
          renfort += 1
  defenseur = @plateau[cy][cx]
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
        if dist[ny][nx] > mv
          liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: ny, genre: "pas", special: "diagonale", prise: nil, force_att: nil, force_def: nil}
      elseif occ.camp != camp
        if dist_ennemi[ny][nx] > mv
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
          if dist[ny][nx] > mv
            liste[#liste + 1] = {x1: x, y1: y, x2: nx, y2: ny, genre: "pas", special: "saut", prise: nil, force_att: nil, force_def: nil}
        elseif occ.camp != camp
          if dist_ennemi[ny][nx] > mv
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
  dist, dist_ennemi = @\parcours x, y, mv, camp
  -- (a) pas vers les cases VIDES
  for yy = 1, TAILLE
    for xx = 1, TAILLE
      if not (xx == x and yy == y) and dist[yy][xx] <= mv
        liste[#liste + 1] = {x1: x, y1: y, x2: xx, y2: yy, genre: "pas", special: nil, prise: nil, force_att: nil, force_def: nil}
  -- (b) attaques : une attaque perdante n'est jamais proposée
  for yy = 1, TAILLE
    for xx = 1, TAILLE
      if dist_ennemi[yy][xx] <= mv
        force_att, force_def = @\forces p, x, y, xx, yy, dist_ennemi[yy][xx], true
        if force_att >= force_def
          liste[#liste + 1] = {x1: x, y1: y, x2: xx, y2: yy, genre: "attaque", special: nil, prise: @plateau[yy][xx], force_att: force_att, force_def: force_def}
  -- (c) sorties (D1) : chaque case de la rangée de sortie atteinte avec
  -- reste >= 1 (coût minimal <= mouvement - 1), plus la case de départ si
  -- la pièce s'y trouve déjà ; une seule sortie par colonne.
  rangee = RANGEE_SORTIE[camp]
  y_sortie = SORTIE_VIRTUELLE[camp]
  colonnes = {}
  for xx = 1, TAILLE
    if @plateau[rangee][xx] == nil and dist[rangee][xx] <= mv - 1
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
Traversal.coups = =>
  -- La partie terminée n'a plus de coups (spec §1, points 1–6).
  return {} if @fin_partie
  liste = {}
  for y = 1, TAILLE
    for x = 1, TAILLE
      p = @plateau[y][x]
      if p and p.camp == @trait
        sous = @\coups_piece x, y
        for c in *sous
          liste[#liste + 1] = c
  liste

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
  }
  if coup.genre == "sortie"
    @plateau[y1][x1] = nil
    @liste_sorties[#@liste_sorties + 1] = {camp: p.camp, type: p.type}
    @scores[p.camp] += FORCE[p.type]
  else
    prise = @plateau[y2][x2]
    if prise and prise.camp != p.camp
      enregistrement.prise = prise
      @plateau[y2][x2] = nil
    @plateau[y2][x2] = p
    @plateau[y1][x1] = nil
  @nb_coups += 1
  @trait = 3 - @trait
  @\verifier_fin coup, p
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
  if #(@\coups!) == 0
    @fin_partie = {vainqueur: 3 - @trait, raison: "blocage"}
  nil

-- Camp en tête aux points ; égalité → "nulle".
Traversal.vainqueur_points = =>
  return "nulle" if @scores[1] == @scores[2]
  return 1 if @scores[1] > @scores[2]
  2

-- Ce camp a encore au moins une pièce sur le plateau ?
Traversal.camp_present = (camp) =>
  for y = 1, TAILLE
    for x = 1, TAILLE
      p = @plateau[y][x]
      if p and p.camp == camp
        return true
  false

-- Force de base de la plus forte pièce d'un camp sur le plateau (0 si aucune).
Traversal.plus_forte = (camp) =>
  m = 0
  for y = 1, TAILLE
    for x = 1, TAILLE
      p = @plateau[y][x]
      if p and p.camp == camp and FORCE[p.type] > m
        m = FORCE[p.type]
  m

-- État de fin (spec §1, points 1–6) : `fin!` dit si la partie est terminée,
-- `fini!` donne {vainqueur: 1|2|"nulle", raison: ...} ou nil.
Traversal.fin = => @fin_partie != nil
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
  if e.genre == "sortie"
    @plateau[e.de[2]][e.de[1]] = e.piece
    @liste_sorties[#@liste_sorties] = nil
  else
    @plateau[e.vers[2]][e.vers[1]] = nil
    @plateau[e.de[2]][e.de[1]] = e.piece
    if e.prise
      @plateau[e.vers[2]][e.vers[1]] = e.prise
  @scores[1] = e.score_avant[1]
  @scores[2] = e.score_avant[2]
  @nb_coups = e.nb_coups_avant
  @trait = e.trait_avant
  @fin_partie = e.fini_avant
  while #@historique > e.historique_n
    @historique[#@historique] = nil
  nil

Traversal

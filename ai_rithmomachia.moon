-- Adaptateur Rithmomachie pour le moteur de recherche commun (search.moon).
--
-- =====================================================================
-- ÉTUDE PRÉALABLE DES RÈGLES (toute règle cite le fichier et les lignes)
-- =====================================================================
-- Sources : rithmomachia.moon (moteur de référence, 917 lignes),
--           Rithmomachia.md (règles rédigées), rithmomachia.csv (disposition).
--
-- 1. PLATEAU ET PIÈCES
--    - Plateau 8 colonnes (x) x 16 lignes (y) : rithmomachia.moon:320-321
--      (@rows = #DISPOSITION_INITIALE = 16, @cols = #DISPOSITION_INITIALE[1]
--      = 8). Le .md (l.13) décrit l'orientation inverse (16x8) ; le code fait
--      foi : y=1 est la ligne des Blancs, y=16 celle des Noirs (le CSV
--      rithmomachia.csv a les Blancs en haut et les Noirs en bas).
--    - Formes et mouvements : rithmomachia.moon
--        Rond    : régulier diagonal 1 case ; irrégulier aucun      (l.186-189)
--        Triangle: régulier orthogonal 2 cases ; irrégulier cavalier (l.193-196)
--        Carré   : régulier orthogonal 3 cases ; irrégulier chameau  (l.199-202)
--        Pyramide: union des mouvements de tous ses étages           (l.205-264)
--      (cohérent avec Rithmomachia.md:18-24 et 90-157).
--    - Pyramide noire  : étages NR1,NR4,NT9,NT16,NC25,NC36 (somme 91)
--      rithmomachia.moon:15. Pyramide blanche : BR16,BT25,BT36,BC49,BC64
--      (somme 190) rithmomachia.moon:16.
--    - Valeur d'une pièce : Rond/Triangle/Carré = son nombre ; Pyramide =
--      somme des étages (rithmomachia.moon:249-254 ; Rithmomachia.md:275-277).
--    - Les Noirs commencent : rithmomachia.moon:329.
--
-- 2. DÉPLACEMENTS
--    - Réguliers (glissement) : cases intermédiaires obligatoirement libres.
--      rithmomachia.moon:136-152 (chemin_libre, mouvements_reguliers) ;
--      Rithmomachia.md:74-80.
--    - Irréguliers (sauts) : par-dessus les obstacles, case d'arrivée libre.
--      rithmomachia.moon:154-156 (mouvements_irreguliers) ; md:82-88.
--    - Ensembles de cases atteignables : rithmomachia.moon:99-112
--      (coups_possibles) : réguliers (chemin libre) + irréguliers, filtrés par
--      case dans les limites et libre.
--    - La pyramide combine les mouvements de ses étages : rithmomachia.moon:
--      206-215 (chaque étage est positionné sur la case de la pyramide avant
--      de calculer ses coups) ; Rithmomachia.md:135-157.
--
-- 3. CAPTURES (rithmomachia.moon:651-717 ; Rithmomachia.md:170-258)
--    capture(a,v) est faux si même couleur (l.677). Trois prédicats :
--    - RENCONTRE (l.651-660) : l'attaquant peut-atteindre la victime par un
--      mouvement RÉGULIER (peut_theoriquement_atteindre == "regulier", l.158-164)
--      ET les valeurs sont égales.
--    - ASSAUT (l.662-668) : distance d = nb de cases vides séparant les deux
--      pièces (dx-1 ou dy-1, l.665) ; capture si d * min(valeurs) == max.
--    - PUISSANCE (l.670-673) : atteinte régulière ET log_base_min(max) entier
--      (l.672 `log max,_v, min` = log(max)/log(min)) — équivaut à min^k == max.
--      NB : pour min == 1 le module calcule log(x,1) = inf et conclut VRAI
--      (bug de bord reproduit ici à l'identique pour le test différentiel).
--    - Pyramide ATTAQUANTE : teste chacun de ses étages comme attaquant
--      (l.682-693). Pyramide VICTIME : teste l'attaquant contre chacun de ses
--      étages, renvoie l'étage capturé (l.694-704).
--    - Victimes d'une pièce depuis sa case : get_victimes_adjacentes
--      (l.719-740) : balaie les 8 directions ; sur une diagonale une seule
--      case est examinée (l.738), sur une orthogonale le rayon entier est
--      balayé (pas de coupure sur une pièce). Chaque pièce rencontrée est
--      testée par capture ; la position est retenue si capture est vraie.
--    Rithmomachia.md:172 précise : « une capture ne se fait que lors d'un
--    déplacement régulier » ; le code n'impose PAS cette restriction dans
--    capture() — voir DÉCISIONS.
--
-- 4. VICTOIRES (Rithmomachia.md:281-300)
--    - Victoires communes (Corps, Bien, Procès) : par accord entre joueurs.
--    - Victoires propres : capturer la pyramide adverse, ou aligner 3-4 pions
--      formant une progression dans le camp adverse.
--    AUCUNE condition de victoire n'est implémentée dans rithmomachia.moon :
--    finir_tour (l.878-916) ne fait que valider les captures et changer de
--    trait. Le module ne fournit donc aucun état « partie finie » à comparer.
--
-- =====================================================================
-- DÉCISIONS (ambiguïtés du module, faute de règle exécutable univoque)
-- =====================================================================
-- - TOUR : un tour = déplacer UNE pièce alliée (mouvement régulier ou
--   irrégulier de la section 2) vers une case libre, PUIS capturer les pièces
--   adverses que cette pièce attaque depuis sa nouvelle case (section 3).
--   En l'absence d'API de tour complète dans rithmomachia.moon (le tour est
--   piloté par la machine à états de board_games_rithmomachia.moon et les
--   captures y sont libres, « mode LIBRE (aucune validation) », l.872,
--   1048), ce modèle est celui qui s'appuie uniquement sur les fonctions de
--   règles déterministes du module (coups_possibles, get_victimes_adjacentes).
-- - CAPTURES : toutes les victimes disponibles depuis la case d'arrivée sont
--   capturées (pas de choix de sous-ensemble, pas de capture avant
--   déplacement). Une pyramide victime est capturée EN BLOC, alors que
--   rithmomachia.moon:886-895 / board_games_rithmomachia.moon:828-870
--   permettent aussi de ne retirer qu'un étage : le choix d'étage n'étant pas
--   déterministe, il est écarté.
-- - RÉINTRODUCTION (Rithmomachia.md:262-266) : NON implémentée. Les pièces
--   capturées quittent le jeu. rithmomachia.moon:introduire_piece_reserve
--   (l.842-876) n'est pas reproduit.
-- - VICTOIRE : seule la capture de la pyramide adverse est décisive (md:297) ;
--   elle est mémorisée par le drapeau @gagnant posé dans jouer. Aucun match
--   nul n'est défini (fin! ne renvoie que ±MAT ou nil). Les victoires de
--   progression (md:298-300) ne sont pas implémentées.
-- - L'évaluation (evaluer!) est matérielle + mobilité + avancement ; la
--   mobilité est une approximation pseudo-légale (sans test de chemin).
--
-- =====================================================================
-- INTERFACE « jeu » (search.moon) : coups!, jouer, annuler, fin!, evaluer!,
-- hachage!, ordre. Un coup est {depart:{x,y}, arrivee:{x,y}, victimes:{pos,...}}.

import bxor from require "bit"
import abs, min, max from math
import insert, remove, sort, concat from table

Zobrist = require "zobrist"
MAT = 1000000

-- Décalages des mouvements simples, recopiés de rithmomachia.moon:186-202.
OFF_REG = {
  rond: {{-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
  triangle: {{0, -2}, {0, 2}, {-2, 0}, {2, 0}}
  carre: {{0, -3}, {0, 3}, {-3, 0}, {3, 0}}
}
OFF_IRR = {
  rond: {}
  triangle: {{-1, -2}, {1, -2}, {-2, -1}, {2, -1}, {-2, 1}, {2, 1}, {-1, 2}, {1, 2}}
  carre: {{-1, -3}, {1, -3}, {-3, -1}, {3, -1}, {-3, 1}, {3, 1}, {-1, 3}, {1, 3}}
}
DIRS8 = {{0, -1}, {0, 1}, {-1, 0}, {1, 0}, {-1, -1}, {-1, 1}, {1, -1}, {1, 1}}

signe = (n) -> n > 0 and 1 or (n < 0 and -1 or 0)

offsets_piece = (p) ->
  return OFF_REG[p.forme], OFF_IRR[p.forme] unless p.forme == "pyramide"
  reg, irr = {}, {}
  for e in *p.etages
    for o in *OFF_REG[e.forme]
      insert reg, o
    for o in *OFF_IRR[e.forme]
      insert irr, o
  reg, irr

valeur_piece = (p) ->
  return p.valeur unless p.forme == "pyramide"
  s = 0
  s += e.valeur for e in *p.etages
  s

cle_piece = (p) ->
  if p.forme == "pyramide"
    cs = ["#{e.forme}#{e.valeur}" for e in *p.etages]
    sort cs
    "#{p.couleur}P:" .. concat(cs, "|")
  else
    "#{p.couleur}:#{p.forme}:#{p.valeur}"

-- min^k == max pour un entier k >= 1 ; mn == 1 renvoie vrai (comme le module,
-- rithmomachia.moon:670-673, où log(x,1) = inf).
est_puissance = (x, y) ->
  mn = min x, y
  mx = max x, y
  return false if mn <= 0
  return true if mn == 1
  t = mn
  while t < mx
    t *= mn
  t == mx

-- Attaque d'une pièce SIMPLE sur une pièce SIMPLE ; dxu,dyu = victime - attaquant.
attaque_simple = (a, dxu, dyu, v) ->
  atteint = false
  for o in *OFF_REG[a.forme]
    atteint = true if o[1] == dxu and o[2] == dyu
  -- rencontre : atteinte régulière ET valeurs égales (rithmomachia.moon:651-660)
  return true if atteint and a.valeur == v.valeur
  -- assaut : distance vide * min == max (rithmomachia.moon:662-668)
  ax, ay = abs(dxu), abs(dyu)
  d = if ax == 0 then ay - 1 elseif (ay == 0 or ay == ax) then ax - 1 else false
  if d and d >= 1
    return true if d * min(a.valeur, v.valeur) == max(a.valeur, v.valeur)
  -- puissance : atteinte régulière ET min^k == max (rithmomachia.moon:670-673)
  return true if atteint and est_puissance(a.valeur, v.valeur)
  false

attaque = (a, dxu, dyu, v) ->
  return false if a.couleur == v.couleur
  if a.forme == "pyramide"
    for e in *a.etages
      return true if attaque e, dxu, dyu, v
    return false
  if v.forme == "pyramide"
    for e in *v.etages
      return true if attaque_simple a, dxu, dyu, e
    return false
  attaque_simple a, dxu, dyu, v

-- Conversion d'une pièce du module rithmomachia.moon vers la représentation compacte.
piece_depuis_module = (p) ->
  couleur = p.couleur == "noir" and 1 or 2
  if p.forme == "pyramide"
    etages = [{forme: e.forme, couleur: couleur, valeur: tonumber(e\get_valeur!)} for e in *p.etages]
    {forme: "pyramide", couleur: couleur, valeur: tonumber(p\get_valeur!), :etages}
  else
    {forme: p.forme, couleur: couleur, valeur: tonumber(p\get_valeur!)}

etat_vide = (cols, rows) ->
  j = {cols: cols, rows: rows, c: {}, trait: 1, pile: {}, h1: 0, h2: 0, ids: {}, ids_n: 0}
  for y = 1, rows
    j.c[y] = {}
  j

Z = Zobrist.table 128, 512

with {}
  .depuis_jeu = (rith) ->
    j = etat_vide rith.cols, rith.rows
    j.trait = rith.joueur_actuel == "noir" and 1 or 2
    for y = 1, j.rows
      for x = 1, j.cols
        p = rith.plateau[y][x]
        j.c[y][x] = piece_depuis_module p if p
    setmetatable j, __index: .methodes
    j\recalculer_hachage!
    j

  .vide = ->
    j = etat_vide 8, 16
    setmetatable j, __index: .methodes
    j

  .methodes =
    recalculer_hachage: =>
      @h1, @h2 = 0, 0
      for y = 1, @rows
        for x = 1, @cols
          p = @c[y][x]
          @ajouter_hash p, x, y if p

    ajouter_hash: (p, x, y) =>
      i = @id_piece p
      idx = (y - 1) * @cols + x
      @h1 = bxor @h1, Z[idx][i][1]
      @h2 = bxor @h2, Z[idx][i][2]

    retirer_hash: (p, x, y) => @ajouter_hash p, x, y

    id_piece: (p) =>
      k = cle_piece p
      i = @ids[k]
      unless i
        @ids_n += 1
        i = @ids_n
        @ids[k] = i
      i

    hachage: => @h1, @h2

    dans: (x, y) => x >= 1 and x <= @cols and y >= 1 and y <= @rows

    case_vide: (x, y) => @dans(x, y) and not @c[y][x]

    chemin_libre: (x1, y1, x2, y2) =>
      dx = signe x2 - x1
      dy = signe y2 - y1
      x, y = x1 + dx, y1 + dy
      while x != x2 or y != y2
        return false if @dans(x, y) and @c[y][x]
        x, y = x + dx, y + dy
      true

    destinations_piece: (x, y) =>
      p = @c[y][x]
      return {} unless p
      reg, irr = offsets_piece p
      vus, res = {}, {}
      for o in *reg
        nx, ny = x + o[1], y + o[2]
        k = "#{nx},#{ny}"
        if @case_vide(nx, ny) and @chemin_libre(x, y, nx, ny) and not vus[k]
          vus[k] = true
          insert res, {nx, ny}
      for o in *irr
        nx, ny = x + o[1], y + o[2]
        k = "#{nx},#{ny}"
        if @case_vide(nx, ny) and not vus[k]
          vus[k] = true
          insert res, {nx, ny}
      res

    -- Victimes capturables par la pièce EN (x,y), balayage des 8 directions
    -- recopié de rithmomachia.moon:719-740.
    victimes_pour: (x, y) =>
      a = @c[y][x]
      return {} unless a
      res, vus = {}, {}
      for d in *DIRS8
        nx, ny = x, y
        while true
          nx, ny = nx + d[1], ny + d[2]
          break unless @dans nx, ny
          v = @c[ny][nx]
          if v and attaque(a, nx - x, ny - y, v)
            k = "#{nx},#{ny}"
            unless vus[k]
              vus[k] = true
              insert res, {nx, ny}
          break if d[1] != 0 and d[2] != 0
      res

    coups: =>
      return {} if @gagnant
      res = {}
      for y = 1, @rows
        for x = 1, @cols
          p = @c[y][x]
          if p and p.couleur == @trait
            for d in *@destinations_piece x, y
              nx, ny = d[1], d[2]
              @c[y][x] = nil
              @c[ny][nx] = p
              victimes = @victimes_pour nx, ny
              @c[ny][nx] = nil
              @c[y][x] = p
              insert res, {depart: {x, y}, arrivee: {nx, ny}, :victimes}
      res

    jouer: (coup) =>
      y0, x0 = coup.depart[2], coup.depart[1]
      y1, x1 = coup.arrivee[2], coup.arrivee[1]
      p = @c[y0][x0]
      e = {coup: coup, piece: p, capturees: {}, h1: @h1, h2: @h2, gagnant_avant: @gagnant}
      insert @pile, e
      @retirer_hash p, x0, y0
      @c[y0][x0] = nil
      @c[y1][x1] = p
      @ajouter_hash p, x1, y1
      for vpos in *coup.victimes
        vx, vy = vpos[1], vpos[2]
        v = @c[vy][vx]
        if v
          @retirer_hash v, vx, vy
          @c[vy][vx] = nil
          insert e.capturees, {pos: vpos, piece: v}
          @gagnant = @trait if v.forme == "pyramide"
      @trait = 3 - @trait

    annuler: =>
      e = remove @pile
      return unless e
      for cap in *e.capturees
        @c[cap.pos[2]][cap.pos[1]] = cap.piece
      y1, x1 = e.coup.arrivee[2], e.coup.arrivee[1]
      y0, x0 = e.coup.depart[2], e.coup.depart[1]
      @c[y1][x1] = nil
      @c[y0][x0] = e.piece
      @h1, @h2 = e.h1, e.h2
      @gagnant = e.gagnant_avant
      @trait = 3 - @trait

    -- Victoire par capture de la pyramide adverse : le drapeau @gagnant est
    -- posé dans jouer (rithmomachia.moon n'implémente aucune condition de fin,
    -- Rithmomachia.md:281-300 : la victoire propre est la capture de la
    -- pyramide). Aucun match nul n'est défini.
    fin: =>
      return (@gagnant == @trait and MAT or -MAT) if @gagnant
      nil

    pseudo_mobilite: (couleur) =>
      n = 0
      for y = 1, @rows
        for x = 1, @cols
          p = @c[y][x]
          if p and p.couleur == couleur
            reg, irr = offsets_piece p
            vus = {}
            for o in *reg
              nx, ny = x + o[1], y + o[2]
              k = "#{nx},#{ny}"
              if @case_vide(nx, ny) and not vus[k]
                vus[k] = true
                n += 1
            for o in *irr
              nx, ny = x + o[1], y + o[2]
              k = "#{nx},#{ny}"
              if @case_vide(nx, ny) and not vus[k]
                vus[k] = true
                n += 1
      n

    evaluer: =>
      diff, avance = 0, 0
      for y = 1, @rows
        for x = 1, @cols
          p = @c[y][x]
          if p
            v = valeur_piece p
            prog = if p.couleur == 1 then @rows - y else y - 1
            if p.couleur == @trait
              diff += v
              avance += prog
            else
              diff -= v
              avance -= prog
      mob = (@pseudo_mobilite @trait) - (@pseudo_mobilite (3 - @trait))
      diff + 2 * mob + avance

    ordre: (coup) =>
      s = 0
      for vpos in *coup.victimes
        v = @c[vpos[2]][vpos[1]]
        s += 1000 + (v and valeur_piece(v) or 0)
      s

    vers_actions: (coup) =>
      actions = {{type: "deplacer", depart: coup.depart, arrivee: coup.arrivee}}
      insert actions, {type: "capturer", pos: vpos} for vpos in *coup.victimes
      actions

    -- Aides de construction (tests).
    placer: (forme, couleur, valeur, x, y) =>
      @c[y][x] = {forme: forme, couleur: couleur, valeur: valeur}
      @recalculer_hachage!

    placer_pyramide: (couleur, x, y, etages) =>
      @c[y][x] = {forme: "pyramide", couleur: couleur,
        etages: [{forme: e.forme, couleur: couleur, valeur: e.valeur} for e in *etages]}
      @recalculer_hachage!

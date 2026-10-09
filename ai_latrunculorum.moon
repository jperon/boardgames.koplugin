-- ai_latrunculorum.moon
-- Adaptateur moteur de recherche pour le Ludus Latrunculorum.
--
-- Règles reprises de latrunculorum.moon (fichier:lignes) :
--   * placement (phase 1) : placer_piece_phase1 l.81-99. Un pion par tour sur
--     n'importe quelle case vide ; phase 2 quand les deux joueurs ont posé 20
--     pièces (l.91-94), sinon alternance.
--   * mouvements simples : get_simple_moves l.128-136 (case vide adjacente
--     orthogonale).
--   * sauts : get_jumps l.139-160. Au-dessus d'une pièce adverse active :
--     saut = prise. Au-dessus d'une pièce propre ou d'une pièce adverse déjà
--     prise (valeurs +10) : saut sans prise. Atterrissage vide obligatoire.
--   * capture forcée : get_moves l.163-169 (si un saut existe pour la pièce,
--     seuls les sauts sont proposés).
--   * exécution : placer l.248-302. La pièce sautée est marquée adverse+10
--     (l.276) ; encerclement via check_captures_around l.220-232 puis
--     remove_captured_pieces l.235-245 (marque adverse+10) ; enchaînement de
--     sauts tant qu'un saut existe après un saut-capture (l.286-292).
--   * encerclement : check_captures_at_position l.172-202 (deux pièces propres
--     opposées horizontalement ou verticalement, ou deux pièces propres en
--     coins adjacents pour une pièce sur un coin).
--   * fin : game_over l.330-343 (une couleur réduite à 1 pièce — les pièces
--     prises comptent encore, count_pieces l.63-75 — ou le joueur au trait sans
--     coup).
--
-- Décisions et preuves :
--   * Retrait différé : remove_captured_piece l.304-312 n'est appelé nulle part
--     hors de latrunculorum.moon (grep sur tout le dépôt sans résultat) ;
--     l'interface (board_games_latrunculorum.moon) ne l'appelle jamais. Les
--     pièces prises restent donc sur le plateau marquées adverse+10 : elles ne
--     bougent plus (is_my_active_piece l.117), bloquent les cases
--     (get_simple_moves l.134) et peuvent être sautées sans prise (l.158). On
--     reproduit cet état à l'identique. Valeurs produites : une pièce blanche
--     prise vaut 11 (seul cas compté par count_pieces l.71), une pièce noire
--     prise vaut 12 (opponent+10 avec opponent = 3 - joueur = 2, l.237-240) :
--     count_pieces l.71-74 ne teste que 11 et 22, donc une pièce noire prise
--     n'est pas recomptée. L'adaptateur reproduit aussi cette asymétrie.
--   * Phase 1 et fin : game_over n'est consulté par l'interface qu'en phase 2
--     (board_games_latrunculorum.moon updateStatus l.283-302). En phase 1,
--     count_pieces vaudrait {1,0} après le premier placement et déclarerait une
--     fin absurde ; fin! renvoie donc nil tant que @phase ~= 2.
--   * Enchaînement : l'interface permet d'arrêter une séquence de sauts après
--     une prise (clic sur la pièce, onTap l.347-354 -> deselect). Chaque préfixe
--     d'une séquence commençant par un saut-capture est donc un coup légal ; la
--     génération émet l'arrêt possible et toutes les continuations.

import bxor from require "bit"
import abs, floor from math
Zobrist = require "zobrist"

MAT = 1000000
Zb = Zobrist.table 64, 5
Zs = Zobrist.table 2, 1
DIRS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

idx = (x, y) -> (y - 1) * 8 + x
valide = (x, y) -> x >= 1 and x <= 8 and y >= 1 and y <= 8
code_val = (v) -> (v == 1 and 1) or (v == 2 and 2) or (v == 11 and 3) or 4

with {}
  .depuis_jeu = (latr) ->
    b = {}
    for y = 1, 8
      for x = 1, 8
        b[idx(x, y)] = latr.plateau[y][x]
    o = {
      b: b
      trait: latr.joueur
      phase: latr.phase
      pieces_placed: {latr.pieces_placed[1], latr.pieces_placed[2]}
      pile: {}
      h1: 0
      h2: 0
    }
    setmetatable o, __index: .methodes
    o\recalculer_hachage!
    o

  .MAT = MAT

  .methodes =
    recalculer_hachage: =>
      @h1, @h2 = 0, 0
      for i = 1, 64
        v = @b[i]
        if v ~= 0
          @h1 = bxor @h1, Zb[i][code_val(v)][1]
          @h2 = bxor @h2, Zb[i][code_val(v)][2]
      if @trait == 2
        @h1 = bxor @h1, Zs[2][1][1]
        @h2 = bxor @h2, Zs[2][1][2]

    set_case: (i, val) =>
      old = @b[i]
      return if old == val
      @b[i] = val
      if old ~= 0
        @h1 = bxor @h1, Zb[i][code_val(old)][1]
        @h2 = bxor @h2, Zb[i][code_val(old)][2]
      if val ~= 0
        @h1 = bxor @h1, Zb[i][code_val(val)][1]
        @h2 = bxor @h2, Zb[i][code_val(val)][2]

    basculer: =>
      @h1 = bxor @h1, Zs[2][1][1]
      @h2 = bxor @h2, Zs[2][1][2]
      @trait = 3 - @trait

    instantane: =>
      {
        b: [v for v in *@b]
        trait: @trait
        phase: @phase
        pp: {@pieces_placed[1], @pieces_placed[2]}
        h1: @h1
        h2: @h2
      }

    annuler: =>
      s = table.remove @pile
      @b = s.b
      @trait = s.trait
      @phase = s.phase
      @pieces_placed = s.pp
      @h1 = s.h1
      @h2 = s.h2

    hachage: => @h1, @h2

    -- Mouvements simples : case vide adjacente orthogonale (get_simple_moves l.128-136).
    simples: (x, y, t) =>
      res = {}
      return res unless @b[idx(x, y)] == t
      for d in *DIRS
        nx, ny = x + d[1], y + d[2]
        if valide(nx, ny) and @b[idx(nx, ny)] == 0
          res[#res + 1] = {nx, ny}
      res

    -- Sauts (get_jumps l.139-160).
    sauts: (x, y, t) =>
      res = {}
      return res unless @b[idx(x, y)] == t
      opp = 3 - t
      for d in *DIRS
        nx, ny = x + d[1], y + d[2]
        if valide(nx, ny) and @b[idx(nx, ny)] ~= 0
          lx, ly = nx + d[1], ny + d[2]
          if valide(lx, ly) and @b[idx(lx, ly)] == 0
            jumped = @b[idx(nx, ny)]
            if jumped == opp
              res[#res + 1] = {lx, ly, capture: {nx, ny}}
            elseif jumped == t or jumped == opp + 10
              res[#res + 1] = {lx, ly}
      res

    -- get_moves l.163-169 : sauts s'il y en a, sinon mouvements simples.
    get_moves: (x, y, t) =>
      return {} unless @b[idx(x, y)] == t
      j = @sauts x, y, t
      return j if #j > 0
      @simples x, y, t

    -- Encirclements autour de (x,y) (check_captures_around l.220-232 +
    -- check_captures_at_position l.172-202). Rend un dict index -> {x,y}.
    captures_autour: (x, y, t) =>
      opp = 3 - t
      dict = {}
      for site in *{{x, y}, {x - 1, y}, {x + 1, y}, {x, y - 1}, {x, y + 1}}
        ax, ay = site[1], site[2]
        if valide(ax, ay) and @b[idx(ax, ay)] == opp
          if ax > 1 and ax < 8
            if @b[idx(ax - 1, ay)] == t and @b[idx(ax + 1, ay)] == t
              dict[idx(ax, ay)] = {ax, ay}
          if ay > 1 and ay < 8
            if @b[idx(ax, ay - 1)] == t and @b[idx(ax, ay + 1)] == t
              dict[idx(ax, ay)] = {ax, ay}
          if ax == 1 and ay == 1
            if @b[idx(1, 2)] == t and @b[idx(2, 1)] == t
              dict[idx(1, 1)] = {1, 1}
          elseif ax == 8 and ay == 1
            if @b[idx(8, 2)] == t and @b[idx(7, 1)] == t
              dict[idx(8, 1)] = {8, 1}
          elseif ax == 1 and ay == 8
            if @b[idx(1, 7)] == t and @b[idx(2, 8)] == t
              dict[idx(1, 8)] = {1, 8}
          elseif ax == 8 and ay == 8
            if @b[idx(8, 7)] == t and @b[idx(7, 8)] == t
              dict[idx(8, 8)] = {8, 8}
      dict

    -- Applique un pas (saut ou simple) et les encerclements induits ; rend la
    -- liste des cases encerclement (pour retablir). N'agit pas sur le trait.
    appliquer: (sx, sy, tx, ty, cap) =>
      t = @trait
      opp = 3 - t
      @set_case idx(sx, sy), 0
      @set_case idx(tx, ty), t
      if cap
        @set_case idx(cap[1], cap[2]), opp + 10
      dict = @captures_autour tx, ty, t
      liste = {}
      for i, c in pairs dict
        liste[#liste + 1] = c
        @set_case i, opp + 10
      liste

    retablir: (sx, sy, tx, ty, cap, liste) =>
      t = @trait
      opp = 3 - t
      for c in *liste
        @set_case idx(c[1], c[2]), opp
      if cap
        @set_case idx(cap[1], cap[2]), opp
      @set_case idx(tx, ty), 0
      @set_case idx(sx, sy), t

    ajoute: (l, v) =>
      r = {}
      for e in *l
        r[#r + 1] = e
      r[#r + 1] = v
      r

    coups: =>
      out = {}
      if @phase == 1
        for y = 1, 8
          for x = 1, 8
            if @b[idx(x, y)] == 0
              out[#out + 1] = {x, y}
        return out
      for y = 1, 8
        for x = 1, 8
          if @b[idx(x, y)] == @trait
            @premier x, y, out
      out

    premier: (x, y, out) =>
      for m in *@get_moves(x, y, @trait)
        if m.capture
          cap = m.capture
          liste = @appliquer x, y, m[1], m[2], cap
          out[#out + 1] = {depart: {x, y}, chemin: {{m[1], m[2]}}, prises: {{cap[1], cap[2]}}}
          @continuation m[1], m[2], {x, y}, {{m[1], m[2]}}, {{cap[1], cap[2]}}, out
          @retablir x, y, m[1], m[2], cap, liste
        else
          out[#out + 1] = {depart: {x, y}, chemin: {{m[1], m[2]}}, prises: {}}

    continuation: (x, y, depart, chemin, prises, out) =>
      for j in *@sauts(x, y, @trait)
        if j.capture
          cap = j.capture
          liste = @appliquer x, y, j[1], j[2], cap
          c2 = @ajoute chemin, {j[1], j[2]}
          p2 = @ajoute prises, {cap[1], cap[2]}
          out[#out + 1] = {depart: depart, chemin: c2, prises: p2}
          @continuation j[1], j[2], depart, c2, p2, out
          @retablir x, y, j[1], j[2], cap, liste
        else
          c2 = @ajoute chemin, {j[1], j[2]}
          out[#out + 1] = {depart: depart, chemin: c2, prises: prises}

    jouer: (coup) =>
      @pile[#@pile + 1] = @instantane!
      if @phase == 1
        @set_case idx(coup[1], coup[2]), @trait
        @pieces_placed[@trait] += 1
        if @pieces_placed[1] == 20 and @pieces_placed[2] == 20
          @phase = 2
          @basculer! if @trait ~= 1
        else
          @basculer!
        return
      t = @trait
      opp = 3 - t
      px, py = coup.depart[1], coup.depart[2]
      for step in *coup.chemin
        nx, ny = step[1], step[2]
        dx, dy = nx - px, ny - py
        jumped = nil
        if abs(dx) + abs(dy) == 2
          jumped = {px + dx / 2, py + dy / 2} if @b[idx(px + dx / 2, py + dy / 2)] == opp
        @set_case idx(px, py), 0
        @set_case idx(nx, ny), t
        if jumped
          @set_case idx(jumped[1], jumped[2]), opp + 10
        dict = @captures_autour nx, ny, t
        for i, c in pairs dict
          @set_case i, opp + 10
        px, py = nx, ny
      @basculer!

    coup_possible: (t) =>
      for y = 1, 8
        for x = 1, 8
          if @b[idx(x, y)] == t
            return true if #@get_moves(x, y, t) > 0
      false

    fin: =>
      return nil if @phase ~= 2
      t = @trait
      wc, bc = 0, 0
      for i = 1, 64
        v = @b[i]
        if v == 1 or v == 11
          wc += 1
        elseif v == 2 or v == 22
          bc += 1
      if wc == 1 or bc == 1
        winner = wc == 1 and 2 or 1
        return winner == t and MAT or -MAT
      unless @coup_possible t
        return -MAT
      nil

    bonus_centre: (i) =>
      x = (i - 1) % 8 + 1
      y = floor((i - 1) / 8) + 1
      d = abs(x - 4.5) + abs(y - 4.5)
      floor 7 - d

    mobilite: (t) =>
      n = 0
      for y = 1, 8
        for x = 1, 8
          if @b[idx(x, y)] == t
            n += #@get_moves(x, y, t)
      n

    evaluer: =>
      t = @trait
      opp = 3 - t
      s = 0
      if @phase == 1
        for i = 1, 64
          v = @b[i]
          if v == t
            s += 100 + @bonus_centre i
          elseif v == opp
            s -= 100 + @bonus_centre i
        return s
      for i = 1, 64
        v = @b[i]
        if v == t
          s += 100
        elseif v == opp
          s -= 100
      s + 3 * (@mobilite(t) - @mobilite(opp))

    ordre: (coup) =>
      return @bonus_centre idx(coup[1], coup[2]) if @phase == 1
      n = 100 * #coup.prises
      last = coup.chemin[#coup.chemin]
      n + @bonus_centre idx(last[1], last[2])

    vers_clics: (coup) =>
      if @phase == 1
        return {{coup[1], coup[2]}}
      r = {{coup.depart[1], coup.depart[2]}}
      for s in *coup.chemin
        r[#r + 1] = {s[1], s[2]}
      r

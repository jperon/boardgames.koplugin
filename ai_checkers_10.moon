-- ai_checkers_10.moon
-- Adaptateur dames à plateau en TABLES pour search.moon, et implémentation
-- ACTIVE de TOUTES les tailles sauf 8 : ce n'est ni un vestige ni une copie
-- gelée de l'ancienne version, il est maintenu (règle de la quantité, retrait
-- différé, rafles maximales) et sert en production pour les « Dames 10×10 »
-- (`def_dames 10` de board_games_checkers.moon, 50 cases, dame volante,
-- prise arrière).
--
-- Répartition avec ai_checkers.moon (bitboards) : le routage se fait à chaque
-- point d'entrée de l'API, par ÉGALITÉ STRICTE à 8.
--   * `AiCheckers.nouveau opts` (ai_checkers.moon) : bitboards si
--     `opts.taille == 8`, sinon `AiCheckers10.nouveau opts` — y compris
--     quand `opts` ou `opts.taille` manque, les deux modules prenant alors 10
--     par défaut. Un plateau 8x8 n'est donc jamais routé ici.
--   * `AiCheckers.depuis_jeu eng` (ai_checkers.moon) : bitboards si
--     `eng.board_size == 8`, sinon `AiCheckers10.depuis_jeu eng`, qui relit
--     `eng.board_size` comme taille (`nouveau taille: n`).
-- Ici `nouveau` accepte n'importe quelle taille : `recule` (pion qui capture
-- en arrière) et `volante` (dame volante) ne sont activés que pour la taille
-- 10, les autres tailles jouant la variante non internationale ; l'évaluation
-- de ce module possède en plus un barème propre à 8x8, jamais atteint par le
-- routage ci-dessus. Les deux modules exposent la même API (`nouveau`,
-- `depuis_jeu`, `coups!`, `jouer`, `annuler`, `evaluer`, …) et
-- test/ai_checkers_ref.moon est l'oracle gelé des deux.
--
-- Règles de l'adaptateur (les numéros de ligne cités renvoient à l'ancien
-- module de règles checkers.moon, devenu bg_checkers.moon) :
--   * options l.150-155 : board_size 8|10 ; pawn_captures_backward et
--     king_flying valent (board_size == 10).
--   * directions du pion l.70-76 : diagonales avant, plus arrière si
--     pawn_captures_backward ; le pion ne se déplace que vers l'avant
--     (can_move_to l.78-80) mais capture dans les directions autorisées.
--   * dame l.87-139 : 4 diagonales ; dame volante (king_flying) glisse et
--     capture à distance, sinon pas de déplacement/capture à distance.
--   * find_moves l.39-48 / find_captures l.50-65 : case vide pour se
--     déplacer, pièce adverse encadrée par une case vide pour capturer.
--   * capture obligatoire l.210-240 : s'il existe une prise, seules les
--     prises sont jouées ; enchaînement forcé tant qu'une prise reste
--     possible depuis la pièce active (move l.300-328). REGLE DE LA QUANTITE
--     (captures_completes l.222) : seules les rafles capturant le plus grand
--     nombre de pièces sont retenues.
--   * retrait différé : les pièces prises restent sur le damier (`capt`) et
--     bloquent jusqu'à la fin de la rafle (enum_chaines l.85).
--   * promotion l.314-323 : un homme qui TERMINE son tour sur la rangée de
--     promotion devient dame ; s'il ne fait qu'y passer, il reste homme.
--   * défaite l.238-240 : joueur sans coup au trait perd.
import bxor from require "bit"
import abs from math
Zobrist = require "zobrist"

MAT = 1000000
DIAG = {{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}

idx = (n, x, y) -> (y - 1) * n + x
dans = (n, x, y) -> x >= 1 and x <= n and y >= 1 and y <= n
blanc = (code) -> code == 1 or code == 3
adverse = (a, b) -> a > 0 and b > 0 and blanc(a) != blanc(b)

directions_pion = (est_blanc, recule) ->
  dy = est_blanc and -1 or 1
  dirs = {{-1, dy}, {1, dy}}
  if recule
    dirs[#dirs + 1] = {-1, -dy}
    dirs[#dirs + 1] = {1, -dy}
  dirs

-- Captures d'une case (un saut), au plus loin pour une dame volante.
-- `capt` : table 2D booléen des cases déjà capturées pendant la rafle en
-- cours. Les pièces prises RESTENT sur le damier (retrait différé) : elles
-- bloquent le passage et l'atterrissage et ne peuvent pas être reprises.
captures_possibles = (c, capt, n, x, y, code, recule, volante) ->
  res = {}
  est_prise = (cx, cy) -> capt[cy] and capt[cy][cx]
  if code == 1 or code == 2
    for d in *directions_pion(blanc(code), recule)
      nx, ny = x + d[1], y + d[2]
      if dans(n, nx, ny) and not est_prise(nx, ny)
        t = c[idx(n, nx, ny)]
        if adverse(t, code)
          lx, ly = x + 2 * d[1], y + 2 * d[2]
          if dans(n, lx, ly) and c[idx(n, lx, ly)] == 0 and not est_prise(lx, ly)
            res[#res + 1] = {dest: {lx, ly}, prise: {nx, ny}}
  elseif volante
    for d in *DIAG
      sx, sy = x + d[1], y + d[2]
      while dans(n, sx, sy) and c[idx(n, sx, sy)] == 0
        sx += d[1]
        sy += d[2]
      if dans(n, sx, sy) and not est_prise(sx, sy) and adverse(c[idx(n, sx, sy)], code)
        lx, ly = sx + d[1], sy + d[2]
        while dans(n, lx, ly) and c[idx(n, lx, ly)] == 0 and not est_prise(lx, ly)
          res[#res + 1] = {dest: {lx, ly}, prise: {sx, sy}}
          lx += d[1]
          ly += d[2]
  else
    for d in *DIAG
      nx, ny = x + d[1], y + d[2]
      if dans(n, nx, ny) and not est_prise(nx, ny)
        t = c[idx(n, nx, ny)]
        if adverse(t, code)
          lx, ly = x + 2 * d[1], y + 2 * d[2]
          if dans(n, lx, ly) and c[idx(n, lx, ly)] == 0 and not est_prise(lx, ly)
            res[#res + 1] = {dest: {lx, ly}, prise: {nx, ny}}
  res

-- Tous les enchaînements de prises maximaux depuis (x, y) : la pièce continue
-- tant qu'une prise lui reste possible, comme move l.300-313.
-- `capt` suit les cases déjà prises (elles restent bloquantes sur `c`).
enum_chaines = (c, capt, n, x, y, code, recule, volante, chemin, prises, res) ->
  hops = captures_possibles(c, capt, n, x, y, code, recule, volante)
  if #hops == 0
    res[#res + 1] = {chemin: [p for p in *chemin], prises: [q for q in *prises]}
    return
  for h in *hops
    oi = idx(n, x, y)
    pi = idx(n, h.prise[1], h.prise[2])
    di = idx(n, h.dest[1], h.dest[2])
    c[oi] = 0
    c[di] = code
    -- La pièce prise n'est PAS retirée de `c` : elle reste sur le damier
    -- jusqu'à la fin de la rafle et bloque donc le passage.
    capt[h.prise[2]] = capt[h.prise[2]] or {}
    capt[h.prise[2]][h.prise[1]] = true
    chemin[#chemin + 1] = h.dest
    prises[#prises + 1] = h.prise
    enum_chaines(c, capt, n, h.dest[1], h.dest[2], code, recule, volante, chemin, prises, res)
    prises[#prises] = nil
    chemin[#chemin] = nil
    capt[h.prise[2]][h.prise[1]] = nil
    c[di] = 0
    c[oi] = code

cle_cache = {}
cles = (n) ->
  t = cle_cache[n]
  if not t
    t = {pieces: Zobrist.table(n * n, 4), trait: Zobrist.table(1, 2)[1]}
    cle_cache[n] = t
  t

AiCheckers = {}
AiCheckers.MAT = MAT
AiCheckers.__index = AiCheckers

AiCheckers.nouveau = (opts) ->
  taille = (opts and opts.taille) or 10
  j = {
    N: taille
    recule: taille == 10
    volante: taille == 10
    c: {}
    trait: 1
    pile: {}
    h1: 0
    h2: 0
    Z: cles(taille)
  }
  for y = 1, taille
    for x = 1, taille
      j.c[idx(taille, x, y)] = 0
  for y = 1, taille / 2 - 1
    for x = 1, taille
      j.c[idx(taille, x, y)] = 2 if (x + y) % 2 == 1
  for y = taille / 2 + 2, taille
    for x = 1, taille
      j.c[idx(taille, x, y)] = 1 if (x + y) % 2 == 1
  j.trait = 1
  setmetatable j, AiCheckers
  j\recalculer_hachage!
  j

AiCheckers.depuis_jeu = (eng) ->
  n = eng.board_size
  j = AiCheckers.nouveau taille: n
  for y = 1, n
    for x = 1, n
      p = eng.board[y][x]
      j.c[idx(n, x, y)] = (p and p\type!) or 0
  j.trait = eng.turn
  j\recalculer_hachage!
  j

AiCheckers.recalculer_hachage = =>
  z = @Z
  h1, h2 = 0, 0
  for i = 1, @N * @N
    code = @c[i]
    if code != 0
      h1 = bxor h1, z.pieces[i][code][1]
      h2 = bxor h2, z.pieces[i][code][2]
  h1 = bxor h1, z.trait[@trait][1]
  h2 = bxor h2, z.trait[@trait][2]
  @h1, @h2 = h1, h2

AiCheckers.maj = (i, nouveau, entree) =>
  ancien = @c[i]
  return if ancien == nouveau
  if ancien != 0
    @h1 = bxor @h1, @Z.pieces[i][ancien][1]
    @h2 = bxor @h2, @Z.pieces[i][ancien][2]
  if nouveau != 0
    @h1 = bxor @h1, @Z.pieces[i][nouveau][1]
    @h2 = bxor @h2, @Z.pieces[i][nouveau][2]
  @c[i] = nouveau
  entree.mods[#entree.mods + 1] = {i, ancien}

AiCheckers.jouer = (coup) =>
  entree = {oldtrait: @trait, oldh1: @h1, oldh2: @h2, mods: {}}
  @pile[#@pile + 1] = entree
  x, y = coup.depart[1], coup.depart[2]
  code = @c[idx(@N, x, y)]
  for i, hop in ipairs(coup.chemin)
    prise = coup.prises[i]
    @maj(idx(@N, x, y), 0, entree)
    @maj(idx(@N, prise[1], prise[2]), 0, entree) if prise
    @maj(idx(@N, hop[1], hop[2]), code, entree)
    x, y = hop[1], hop[2]
  if code == 1 or code == 2
    rangee = code == 1 and 1 or @N
    if y == rangee
      nouveau = code == 1 and 3 or 4
      @maj(idx(@N, x, y), nouveau, entree)
  ancien_trait = @trait
  @trait = 3 - @trait
  @h1 = bxor @h1, @Z.trait[ancien_trait][1]
  @h1 = bxor @h1, @Z.trait[@trait][1]
  @h2 = bxor @h2, @Z.trait[ancien_trait][2]
  @h2 = bxor @h2, @Z.trait[@trait][2]

AiCheckers.annuler = =>
  entree = @pile[#@pile]
  @pile[#@pile] = nil
  @trait = entree.oldtrait
  @h1 = entree.oldh1
  @h2 = entree.oldh2
  for k = #entree.mods, 1, -1
    m = entree.mods[k]
    @c[m[1]] = m[2]

-- Tous les tours complets à prises (vide s'il n'y en a aucun) : c'est
-- exactement la branche « captures » de coups!, extraite pour coups_tactiques!.
AiCheckers.captures_completes = =>
  res = {}
  est_blanc = @trait == 1
  capt = {}
  for y = 1, @N
    for x = 1, @N
      code = @c[idx(@N, x, y)]
      continue unless code != 0 and blanc(code) == est_blanc
      if #captures_possibles(@c, capt, @N, x, y, code, @recule, @volante) > 0
        sres = {}
        enum_chaines(@c, capt, @N, x, y, code, @recule, @volante, {}, {}, sres)
        for ch in *sres
          res[#res + 1] = {depart: {x, y}, chemin: ch.chemin, prises: ch.prises}
  -- Règle de la quantité : ne garder que les rafles capturant le plus grand
  -- nombre de pièces. Une dame compte pour une pièce, comme un pion.
  if #res > 0
    maxn = 0
    for r in *res
      maxn = math.max(maxn, #r.prises)
    filtres, vus = {}, {}
    for r in *res
      if #r.prises == maxn
        -- Une seule entrée par coup complet.
        cle = "#{r.depart[1]},#{r.depart[2]}"
        for h in *r.chemin
          cle ..= "#{h[1]},#{h[2]}"
        unless vus[cle]
          vus[cle] = true
          filtres[#filtres + 1] = r
    filtres
  else
    res

-- Contrat optionnel de search.moon : coups tactiques pour la quiétude.
AiCheckers.coups_tactiques = => @captures_completes!

AiCheckers.coups = =>
  res = @captures_completes!
  return res if #res > 0
  est_blanc = @trait == 1
  for y = 1, @N
    for x = 1, @N
      code = @c[idx(@N, x, y)]
      continue unless code != 0 and blanc(code) == est_blanc
      if code == 1 or code == 2
        dy = blanc(code) and -1 or 1
        for dx in *{-1, 1}
          nx, ny = x + dx, y + dy
          if dans(@N, nx, ny) and @c[idx(@N, nx, ny)] == 0
            res[#res + 1] = {depart: {x, y}, chemin: {{nx, ny}}, prises: {}}
      elseif @volante
        for d in *DIAG
          nx, ny = x + d[1], y + d[2]
          while dans(@N, nx, ny) and @c[idx(@N, nx, ny)] == 0
            res[#res + 1] = {depart: {x, y}, chemin: {{nx, ny}}, prises: {}}
            nx += d[1]
            ny += d[2]
      else
        for d in *DIAG
          nx, ny = x + d[1], y + d[2]
          if dans(@N, nx, ny) and @c[idx(@N, nx, ny)] == 0
            res[#res + 1] = {depart: {x, y}, chemin: {{nx, ny}}, prises: {}}
  res

AiCheckers.fin = =>
  return -MAT if #@coups! == 0
  nil

AiCheckers.mobilite = (joueur) =>
  n = @N
  est_blanc = joueur == 1
  k = 0
  for y = 1, n
    for x = 1, n
      code = @c[idx(n, x, y)]
      continue unless code != 0 and blanc(code) == est_blanc
      if code == 1 or code == 2
        dy = blanc(code) and -1 or 1
        for dx in *{-1, 1}
          k += 1 if dans(n, x + dx, y + dy) and @c[idx(n, x + dx, y + dy)] == 0
      elseif @volante
        for d in *DIAG
          nx, ny = x + d[1], y + d[2]
          while dans(n, nx, ny) and @c[idx(n, nx, ny)] == 0
            k += 1
            nx += d[1]
            ny += d[2]
      else
        for d in *DIAG
          nx, ny = x + d[1], y + d[2]
          k += 1 if dans(n, nx, ny) and @c[idx(n, nx, ny)] == 0
  k

AiCheckers.evaluer = =>
  n = @N
  centre = n / 2
  sc = 0
  for y = 1, n
    for x = 1, n
      code = @c[idx(n, x, y)]
      continue if code == 0
      v = if code == 1
        100 + 2 * (n - y)
      elseif code == 2
        100 + 2 * (y - 1)
      elseif n == 8
        300
      else
        320
      v += 5 if (code == 1 and y == n) or (code == 2 and y == 1)
      v += 4 if abs(x - centre) <= 1 and abs(y - centre) <= 1
      if blanc(code)
        sc += v
      else
        sc -= v
  sc += 2 * (@mobilite 1) - 2 * (@mobilite 2)
  if @trait == 1 then sc else -sc

AiCheckers.hachage = => @h1, @h2

AiCheckers.ordre = (coup) => 100 * #coup.prises

AiCheckers.vers_clics = (coup) =>
  clics = {coup.depart}
  for p in *coup.chemin
    clics[#clics + 1] = p
  clics

AiCheckers

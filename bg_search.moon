-- Recherche commune : negamax alpha-bêta, approfondissement itératif,
-- table de transposition, limite de temps, exécution par tranches.
import abs, huge, max, min from math
import clock from os
import create, resume, yield, status from coroutine
import sort, insert from table

MAT = 1000000
TT_MAX = 200000

NIVEAUX = {
  {profondeur: 1, temps: 100, bruit: 150}
  {profondeur: 2, temps: 150, bruit: 100}
  {profondeur: 2, temps: 200, bruit: 60}
  {profondeur: 3, temps: 300, bruit: 30}
  {profondeur: 4, temps: 500, bruit: 10}
  {profondeur: 5, temps: 800, bruit: 0}
  {profondeur: 6, temps: 1200, bruit: 0}
  {profondeur: 8, temps: 2000, bruit: 0}
  {profondeur: 12, temps: 3000, bruit: 0}
  {profondeur: 64, temps: 5000, bruit: 0}
}

maintenant = -> clock! * 1000

Recherche = {:MAT, :NIVEAUX}
Recherche.__index = Recherche

Recherche.nouveau = (jeu, opts={}) ->
  niveau = opts.niveau
  cfg = NIVEAUX[niveau or 5]
  r = setmetatable {
    :jeu
    profondeur_max: opts.profondeur or cfg.profondeur
    temps: opts.temps or cfg.temps
    bruit: opts.bruit or (niveau and cfg.bruit or 0)
    rng: opts.rng or math.random
    tt: {}
    tt_n: 0
    noeuds: 0
    profondeur_atteinte: 0
    fini: false
  }, Recherche
  r.co = create -> r\_iterer!
  r

Recherche.avancer = (ms) =>
  return true, @meilleur if @fini
  @debut or= maintenant!
  @echeance or= @debut + @temps
  @fin_tranche = maintenant! + ms
  ok, err = resume @co
  error err if not ok
  @fini = status(@co) == "dead"
  if @fini
    return true, @meilleur
  false

Recherche.meilleur_coup = (jeu, opts) ->
  r = Recherche.nouveau jeu, opts
  while true
    fini, coup = r\avancer 1e9
    return coup if fini

Recherche.verifier = =>
  t = maintenant!
  if @meilleur != nil and t >= @echeance
    @stop = true
  elseif t >= @fin_tranche
    yield!

Recherche.ordonner = (coups, coup_tt) =>
  return unless @jeu.ordre or coup_tt != nil
  cles = {}
  for c in *coups
    cles[c] = (c == coup_tt) and huge or (@jeu.ordre and @jeu\ordre(c) or 0)
  sort coups, (a, b) -> cles[a] > cles[b]

Recherche._iterer = =>
  coups = @jeu\coups!
  return if #coups == 0
  for prof = 1, @profondeur_max
    coup, score = @racine prof, coups
    break if @stop or coup == nil
    @meilleur, @score, @profondeur_atteinte = coup, score, prof
    break if abs(score) > MAT - 1000
    -- meilleur coup en tête pour l'itération suivante
    for i, c in ipairs coups
      if c == coup
        table.remove coups, i
        insert coups, 1, c
        break

Recherche.racine = (prof, coups) =>
  alpha = -huge
  meilleur, meilleur_s = nil, -huge
  for coup in *coups
    @jeu\jouer coup
    s = -@negamax prof - 1, -huge, -alpha, 1
    @jeu\annuler!
    return nil if @stop
    s += (@rng)(-@bruit, @bruit) if @bruit > 0
    if s > meilleur_s
      meilleur, meilleur_s = coup, s
    alpha = s if @bruit == 0 and s > alpha
  meilleur, meilleur_s

Recherche.negamax = (prof, alpha, beta, ply) =>
  @noeuds += 1
  @verifier! if @noeuds % 256 == 0
  return 0 if @stop
  if f = @jeu\fin!
    if f > 0
      return f - ply
    elseif f < 0
      return f + ply
    else
      return 0
  return @jeu\evaluer! if prof <= 0
  h1, h2 = @jeu\hachage!
  e = @tt[h1]
  coup_tt = nil
  if e and e.h2 == h2
    coup_tt = e.coup
    if e.prof >= prof
      if e.drap == 0
        return e.score
      elseif e.drap == 1
        alpha = max alpha, e.score
      else
        beta = min beta, e.score
      return e.score if alpha >= beta
  coups = @jeu\coups!
  return @jeu\evaluer! if #coups == 0
  @ordonner coups, coup_tt
  alpha0 = alpha
  meilleur_s, meilleur_c = -huge, nil
  for coup in *coups
    @jeu\jouer coup
    s = -@negamax prof - 1, -beta, -alpha, ply + 1
    @jeu\annuler!
    return 0 if @stop
    if s > meilleur_s
      meilleur_s, meilleur_c = s, coup
    alpha = s if s > alpha
    break if alpha >= beta
  drap = (meilleur_s <= alpha0 and 2) or (meilleur_s >= beta and 1) or 0
  if @tt_n >= TT_MAX
    @tt, @tt_n = {}, 0
  @tt_n += 1 if not @tt[h1]
  @tt[h1] = {:h2, :prof, :drap, score: meilleur_s, coup: meilleur_c}
  meilleur_s

Recherche

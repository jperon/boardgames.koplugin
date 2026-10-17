-- Recherche commune : negamax alpha-bêta, approfondissement itératif,
-- table de transposition, limite de temps, exécution par tranches.
--
-- Horloge : par défaut (`maintenant`) les temps sont mesurés en temps
-- PROCESSEUR (os.clock), ce qui sous-estime le temps réel dès que la
-- recherche est entrecoupée de pauses. Le champ `temps` est alors un budget
-- de temps processeur. Si `opts.horloge` (fonction sans argument renvoyant
-- des millisecondes) est fournie — typiquement une horloge MURALE —, toutes
-- les mesures (échéance totale, fin de tranche) passent par elle et `temps`
-- devient un budget de TEMPS RÉEL.
--
-- Contrat « jeu » (méthodes obligatoires) : coups!, jouer, annuler, fin!,
-- evaluer!, hachage!. Méthodes optionnelles :
--   jeu.ordre coup → priorité de tri (plus grand = d'abord) ; si absente,
--     le moteur ordonne avec les coups tueurs (2 par profondeur) et
--     l'historique des coupes ;
--   jeu.calme! → vrai si la position est calme (aucun coup tactique) ;
--   jeu.coups_tactiques! → liste des coups tactiques (ex. captures) pour
--     la recherche de quiétude. Si l'une ou l'autre est fournie, les
--     feuilles sont prolongées jusqu'à 6 plis de quiétude.
import abs, huge, max, min from math
import clock from os
import create, resume, yield, status from coroutine
import sort, insert from table

MAT = 1000000
TT_MAX = 200000
QMAX = 6
-- Bornes finies des fenêtres : avec math.huge, une fenêtre nulle
-- (alpha+1) dégénère (huge+1 == huge) et casse le PVS.
INF = 1e9

NIVEAUX = {
  {profondeur: 1, temps: 100, bruit: 150}
  {profondeur: 2, temps: 150, bruit: 100}
  {profondeur: 2, temps: 200, bruit: 60}
  {profondeur: 3, temps: 300, bruit: 30}
  {profondeur: 4, temps: 500, bruit: 10}
  {profondeur: 5, temps: 800, bruit: 0}
  {profondeur: 6, temps: 1200, bruit: 0}
  {profondeur: 8, temps: 2000, bruit: 0}
  -- Niveaux 9 et 10 plafonnés : en temps réel sur une liseuse, 3 s / 5 s de
  -- réflexion sont déjà très longs pour l'utilisateur ; 2 s / 3 s suffisent.
  {profondeur: 12, temps: 2000, bruit: 0}
  {profondeur: 64, temps: 3000, bruit: 0}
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
    horloge: opts.horloge or maintenant
    tt: {}
    tt_n: 0
    killers: {}
    histe: {}
    histe_n: 0
    prec: {}
    noeuds: 0
    profondeur_atteinte: 0
    fini: false
  }, Recherche
  r.co = create -> r\_iterer!
  r

Recherche.avancer = (ms) =>
  return true, @meilleur if @fini
  @debut or= (@horloge)!
  @echeance or= @debut + @temps
  @fin_tranche = (@horloge)! + ms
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
  t = (@horloge)!
  if @meilleur != nil and t >= @echeance
    @stop = true
  elseif t >= @fin_tranche
    yield!

-- ---------------------------------------------------------------------------
-- Scores de TOUS les coups de la racine (analyse de partie)
-- ---------------------------------------------------------------------------
-- Profondeur FIXE, sans élagage entre coups de la racine : chaque coup est
-- joué puis évalué en fenêtre pleine (`-negamax(prof-1, -INF, INF)`), ce qui
-- donne le score de CHAQUE coup légal et pas seulement le meilleur. Le
-- score est celui du joueur AU TRAIT (comme `Recherche.racine`).
--
-- Complément STRICTEMENT additif : la recherche normale (`nouveau` /
-- `avancer` / `meilleur_coup`) n'est pas touchée — instance et coroutine
-- dédiés, et `jouer`/`annuler` sont équilibrés coup par coup comme dans
-- `racine`.
--
-- `opts.elaguer` (défaut FAUX = comportement historique inchangé) : au lieu
-- d'évaluer chaque coup en fenêtre pleine, on fait monter l'alpha de la
-- racine au deuxieme meilleur score déjà trouvé. Un coup dont le score
-- rendu est <= alpha est alors une BORNE SUPÉRIEURE (fail-soft), signalée
-- par `borne: true` ; la liste conserve un élément par coup légal, dans
-- l'ordre de génération, mais le meilleur et le deuxième meilleur score
-- — ainsi que l'indice du meilleur (égalité : le premier coup généré) —
-- restent EXACTS, identiques à la version sans élagage.
Recherche.scores_nouveau = (jeu, opts={}) ->
  prof = opts.profondeur or Recherche.NIVEAUX[opts.niveau or 5].profondeur
  r = Recherche.nouveau jeu, {
    profondeur: prof
    temps: opts.temps or huge
    bruit: 0
    horloge: opts.horloge
  }
  r.elaguer = opts.elaguer or false
  r.scores = {}
  r.fini_scores = false
  r.co_scores = create -> r\_scores_lancer!
  r

-- Sans élagage : chaque coup en fenêtre pleine, score EXACT.
Recherche._scores = =>
  prof = @profondeur_max
  for coup in *@jeu\coups!
    @noeuds += 1
    @verifier!
    break if @stop
    @jeu\jouer coup
    s = -@negamax prof - 1, -INF, INF, 1
    @jeu\annuler!
    break if @stop
    @scores[#@scores + 1] = {coup: coup, score: s}
  @scores

-- Avec élagage : fenêtre racine (alpha, +INF) avec alpha = deuxieme meilleur
-- score déjà trouvé. Le fail-soft de `negamax` garantit alors un score EXACT
-- si s > alpha, et une borne SUPERIEURE sinon — borne qui ne peut donc pas
-- dépasser alpha, c'est-à-dire le deuxième meilleur exact : le tri final
-- reste inchangé en tête.
--
-- Les coups de la racine sont en outre SONDE d'abord à profondeur réduite
-- (`prof - 2`, un seul coup joué puis annulé, sans table de scores : c'est un
-- simple classement, la sonde ne change aucun résultat) et sont ensuite
-- cherchés dans cet ordre, pour trouver le bon alpha tout de suite. Les
-- résultats sont rangés par rang de GÉNÉRATION : la liste rendue garde donc
-- l'ordre de génération, et l'égalité est tranchée comme sans élagage (le
-- premier coup généré reste le premier du tri).
-- Bonde : `s <= b2 <= b1`. Si `s == b1` (coup dont la borne égale le
-- meilleur score connu), la borne ne dit RIEN de sa vraie valeur : on la
-- relance en fenêtre pleine pour obtenir un score exact — sans quoi un coup
-- borné pourrait égaler le meilleur sur un rang antérieur et fausser l'indice
-- du premier ex æquo.
Recherche._scores_elague = =>
  prof = @profondeur_max
  coups = @jeu\coups!
  n = #coups
  res = {}
  exact = {}
  ordre = nil
  if prof >= 4
    -- Sonde d'ordre : profondeur réduite, fenêtre pleine, un coup à la fois.
    cles = {}
    for i = 1, n
      @noeuds += 1
      @verifier!
      break if @stop
      @jeu\jouer coups[i]
      cles[i] = -@negamax prof - 3, -INF, INF, 1
      @jeu\annuler!
      break if @stop
    unless @stop
      ordre = [i for i = 1, n]
      sort ordre, (a, b) -> cles[a] > cles[b]
  ordre or= [i for i = 1, n]
  for i in *ordre
    @noeuds += 1
    @verifier!
    break if @stop
    -- alpha = deuxième meilleur score EXACT déjà connu.
    b1, b2 = -INF, -INF
    for k = 1, n
      v = exact[k]
      if v != nil
        if v > b1
          b1, b2 = v, b1
        elseif v > b2
          b2 = v
    coup = coups[i]
    @jeu\jouer coup
    s = -@negamax prof - 1, -INF, -b2, 1
    if s == b1 and b1 > -INF
      s = -@negamax prof - 1, -INF, INF, 1
    @jeu\annuler!
    break if @stop
    if s > b2
      exact[i] = s
      res[i] = {coup: coup, score: s}
    else
      res[i] = {coup: coup, score: s, borne: true}
  for i = 1, n
    @scores[#@scores + 1] = res[i] if res[i]
  @scores

Recherche._scores_lancer = =>
  if @elaguer
    @_scores_elague!
  else
    @_scores!

-- Une tranche de calcul ; vrai (et la liste des scores) quand c'est fini.
Recherche.avancer_scores = (ms) =>
  return true, @scores if @fini_scores
  @debut or= (@horloge)!
  @echeance or= @debut + @temps
  @fin_tranche = (@horloge)! + ms
  ok, err = resume @co_scores
  error err if not ok
  @fini_scores = status(@co_scores) == "dead"
  return true, @scores if @fini_scores
  false

-- Version bloquante (tests, arène) : toute la liste des scores.
Recherche.scores_racine = (jeu, opts) ->
  r = Recherche.scores_nouveau jeu, opts
  while true
    fini, scores = r\avancer_scores 1e9
    return scores if fini

Recherche.ordonner = (coups, coup_tt, ply) =>
  sans_ordre = not @jeu.ordre
  ks = @killers[ply or 1]
  return unless coup_tt != nil or sans_ordre or ks
  cles = {}
  for c in *coups
    v = 0
    if c == coup_tt
      v = huge
    elseif ks
      v = huge - 1 if ks[1] != nil and c == ks[1]
      v = huge - 2 if v == 0 and ks[2] != nil and c == ks[2]
    if v < huge - 1
      if sans_ordre
        v = (@histe[c] or 0) if v == 0
      else
        v = @jeu\ordre c if v == 0
    cles[c] = v
  sort coups, (a, b) -> cles[a] > cles[b]

Recherche._iterer = =>
  coups = @jeu\coups!
  return if #coups == 0
  for prof = 1, @profondeur_max
    if prof > 1
      -- racine ordonnée par les scores de l'itération précédente
      sort coups, (a, b) -> (@prec[a] or -INF) > (@prec[b] or -INF)
    coup = nil
    score = nil
    if @bruit == 0 and prof >= 3 and @score != nil
      -- fenêtre d'aspiration autour du score de l'itération précédente ;
      -- échec → une seule relance en fenêtre complète.
      delta = 30
      alpha_a, beta_a = @score - delta, @score + delta
      while true
        coup, score, code = @racine prof, coups, alpha_a, beta_a
        break if @stop or coup == nil
        break if code == 0
        if code > 0
          beta_a = INF
        else
          alpha_a = -INF
    else
      coup, score = @racine prof, coups
    break if @stop or coup == nil
    @meilleur, @score, @profondeur_atteinte = coup, score, prof
    break if abs(score) > MAT - 1000

Recherche.racine = (prof, coups, alpha, beta) =>
  alpha or= -INF
  beta or= INF
  alpha0 = alpha
  haut = false
  meilleur, meilleur_s = nil, -INF
  pvs = @bruit == 0
  premier = true
  for coup in *coups
    s = nil
    @jeu\jouer coup
    if pvs and not premier
      s = -@negamax prof - 1, -alpha - 1, -alpha, 1
      s = -@negamax prof - 1, -beta, -alpha, 1 if s > alpha and s < beta
    else
      s = -@negamax prof - 1, -beta, -alpha, 1
    premier = false
    @jeu\annuler!
    return nil if @stop
    @prec[coup] = s
    s += (@rng)(-@bruit, @bruit) if @bruit > 0
    if s > meilleur_s
      meilleur, meilleur_s = coup, s
    if @bruit == 0 and s > alpha
      alpha = s
      if alpha >= beta
        haut = true
        break
  return nil if @stop
  code = 0
  if @bruit == 0
    code = 1 if haut
    code = -1 if not haut and meilleur_s <= alpha0
  meilleur, meilleur_s, code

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
  return @jeu\evaluer! if prof <= 0 and not (@jeu.calme or @jeu.coups_tactiques)
  return @quiescence alpha, beta, ply, 0 if prof <= 0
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
  @ordonner coups, coup_tt, ply
  alpha0 = alpha
  meilleur_s, meilleur_c = -INF, nil
  premier = true
  for coup in *coups
    s = nil
    @jeu\jouer coup
    if premier
      s = -@negamax prof - 1, -beta, -alpha, ply + 1
      premier = false
    else
      -- PVS : fenêtre nulle d'abord, relance complète si elle améliore.
      s = -@negamax prof - 1, -alpha - 1, -alpha, ply + 1
      s = -@negamax prof - 1, -beta, -alpha, ply + 1 if s > alpha and s < beta
    @jeu\annuler!
    return 0 if @stop
    if s > meilleur_s
      meilleur_s, meilleur_c = s, coup
    alpha = s if s > alpha
    if alpha >= beta
      -- coups tueurs : utiles pour tous les jeux dont les coups sont des
      -- valeurs comparables (entiers) ; sans effet sur les jeux à coups-tables
      ks = @killers[ply]
      unless ks
        ks = {}
        @killers[ply] = ks
      if ks[1] != coup
        ks[2] = ks[1]
        ks[1] = coup
      unless @jeu.ordre
        if @histe_n > 50000
          @histe, @histe_n = {}, 0
        old = @histe[coup] or 0
        @histe[coup] = old + prof * prof
        @histe_n += 1 if old == 0
      break
  drap = (meilleur_s <= alpha0 and 2) or (meilleur_s >= beta and 1) or 0
  -- remplacement par profondeur ; à saturation, évacuation d'une fraction
  -- des entrées plutôt qu'un vidage complet qui perd tout d'un coup.
  e = @tt[h1]
  if e == nil
    if @tt_n >= TT_MAX
      n = 0
      for k in pairs @tt
        @tt[k] = nil
        n += 1
        break if n >= TT_MAX / 8
      @tt_n -= n
    @tt_n += 1
    @tt[h1] = {:h2, :prof, :drap, score: meilleur_s, coup: meilleur_c}
  elseif prof >= e.prof
    @tt[h1] = {:h2, :prof, :drap, score: meilleur_s, coup: meilleur_c}
  meilleur_s

-- Recherche de quiétude : prolonge aux coups tactiques jusqu'à QMAX plis.
-- calme! (vrai = rien à tenter) ou coups_tactiques! (liste) activent la
-- prolongation ; sans ces méthodes, negamax s'arrête à l'évaluation.
Recherche.quiescence = (alpha, beta, ply, qply) =>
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
  stand = @jeu\evaluer!
  return stand if @jeu.calme and @jeu\calme!
  coups = @jeu.coups_tactiques and @jeu\coups_tactiques! or nil
  coups = @jeu\coups! if coups == nil and @jeu.calme
  return stand if coups == nil or #coups == 0
  return stand if stand >= beta or qply >= QMAX
  alpha = stand if stand > alpha
  @ordonner coups, nil, ply
  meilleur = stand
  for coup in *coups
    @jeu\jouer coup
    s = -@quiescence -beta, -alpha, ply + 1, qply + 1
    @jeu\annuler!
    return 0 if @stop
    if s > meilleur
      meilleur = s
      alpha = s if s > alpha
      break if alpha >= beta
  meilleur

Recherche

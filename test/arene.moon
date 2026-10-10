-- Arène : oppose deux modules de recherche (nouvelle version vs référence)
-- sur un jeu donné, couleurs alternées, graine fixe, même budget de temps
-- par coup. Le jeu est partagé et muté par la recherche (contrat jouer/
-- annuler équilibré) ; chaque recherche est créée par coup via nouveau.
import clock from os

Arene = {}

-- Renvoie le gagnant ("nouveau" | "ref" | "nul"), le nombre de coups joués
-- et les statistiques de chaque moteur.
Arene._partie = (fabrique, mod_n, mod_r, nouveau_premier, temps, profondeur, max_coups) ->
  jeu = fabrique!
  n_joue = nouveau_premier
  coups = 0
  sn = {noeuds: 0, ms: 0, prof: 0, recherche: 0}
  sr = {noeuds: 0, ms: 0, prof: 0, recherche: 0}
  while true
    f = jeu\fin!
    if f != nil
      if f > 0
        return (n_joue and "nouveau" or "ref"), coups, sn, sr
      elseif f < 0
        return (n_joue and "ref" or "nouveau"), coups, sn, sr
      else
        return "nul", coups, sn, sr
    liste = jeu\coups!
    if #liste == 0
      return (n_joue and "ref" or "nouveau"), coups, sn, sr
    mod = n_joue and mod_n or mod_r
    acc = n_joue and sn or sr
    t0 = clock!
    rech = mod.nouveau jeu, {temps: temps, profondeur: profondeur}
    coup = nil
    while true
      fini, c = rech\avancer 1e9
      if fini
        coup = c
        break
    acc.ms += (clock! - t0) * 1000
    acc.noeuds += rech.noeuds
    acc.prof += rech.profondeur_atteinte
    acc.recherche += 1
    if coup == nil
      return (n_joue and "ref" or "nouveau"), coups, sn, sr
    jeu\jouer coup
    coups += 1
    n_joue = not n_joue
    return "nul", coups, sn, sr if coups >= max_coups

-- fabrique : fonction sans argument retournant un jeu neuf (contrat « jeu »).
-- opts : {parties:, temps:, profondeur:, max_coups:, graine:}
Arene.jouer = (fabrique, mod_n, mod_r, opts={}) ->
  parties = opts.parties or 2
  temps = opts.temps or 300
  profondeur = opts.profondeur or 64
  max_coups = opts.max_coups or 400
  graine = opts.graine or 20261010
  res = {
    nouveau: 0
    ref: 0
    nulles: 0
    :parties
    coups: 0
    stats_n: {noeuds: 0, ms: 0, prof: 0, recherche: 0}
    stats_r: {noeuds: 0, ms: 0, prof: 0, recherche: 0}
  }
  for g = 1, parties
    math.randomseed graine + g
    gagnant, coups, sn, sr = Arene._partie fabrique, mod_n, mod_r, (g % 2 == 1), temps, profondeur, max_coups
    if gagnant == "nouveau"
      res.nouveau += 1
    elseif gagnant == "ref"
      res.ref += 1
    else
      res.nulles += 1
    res.coups += coups
    for k in *{"noeuds", "ms", "prof", "recherche"}
      res.stats_n[k] += sn[k]
      res.stats_r[k] += sr[k]
  res

Arene.ns = (st) -> st.ms > 0 and st.noeuds / (st.ms / 1000) or 0
Arene.prof_moy = (st) -> st.recherche > 0 and st.prof / st.recherche or 0

Arene

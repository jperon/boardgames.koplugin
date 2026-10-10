-- Différentiel othello : nouvel adaptateur (ai_othello, bitboards) contre
-- l'oracle gelé (test.ai_othello_ref, copie de l'ancien adaptateur).
--
-- Sur 500 parties aléatoires à graine fixe : à chaque trait, ensemble de coups
-- identique (y compris la passe et la fin de partie), plateaux identiques après
-- le même coup, compteurs et trait identiques, évaluation identique (tolérance
-- zéro), hachage cohérent jouer/annuler. Les deux adaptateurs utilisent le MÊME
-- codage de coup, ils sont donc pilotés par la même séquence.
helpers = require "test.helpers"
Nouveau = require "ai_othello"
Ref = require "test.ai_othello_ref"
Othello = require "bg_othello"
import concat from table

results = {}
push = (v) -> results[#results + 1] = v

plateau_initial = ->
  ref = setmetatable({}, {__index: Othello})
  ref\commencer!
  ref.plateau, ref.joueur

ensemble = (coups) ->
  s = {}
  for c in *coups
    s[c] = true
  s

memes_coups = (a, b, ctx) ->
  sa, sb = ensemble(a), ensemble(b)
  na, nb = 0, 0
  for _ in pairs sa
    na += 1
  for _ in pairs sb
    nb += 1
  if na != nb
    error "#{ctx} : #{na} coups nouveau #{concat [tostring c for c in *a], ','} vs #{nb} oracle #{concat [tostring c for c in *b], ','}"
  for c in pairs sa
    if not sb[c]
      error "#{ctx} : coup #{c} seulement côté nouveau"
  true

memes_plateaux = (a, b, ctx) ->
  for i = 1, 64
    if a.c[i] != b.c[i]
      error "#{ctx} : case #{i} = #{a.c[i]} (nouveau) vs #{b.c[i]} (oracle)"
  for p = 1, 2
    if a.n[p] != b.n[p]
      error "#{ctx} : compteur joueur #{p} = #{a.n[p]} (nouveau) vs #{b.n[p]} (oracle)"
  true

push helpers.runTest "othello différentiel 500 parties (nouveau bitboards vs oracle)", ->
  math.randomseed 20261011
  for partie = 1, 500
    pl, joueur = plateau_initial!
    new = Nouveau.depuis_plateau pl, joueur
    ref = Ref.depuis_plateau pl, joueur
    plies = 0
    while true
      plies += 1
      error "partie #{partie} : plus de 200 plis" if plies > 200
      ctx = "partie #{partie} pli #{plies}"
      if new.trait != ref.trait
        error "#{ctx} : trait #{new.trait} vs #{ref.trait}"
      memes_coups new\coups!, ref\coups!, ctx
      sn, sr = new\evaluer!, ref\evaluer!
      if sn != sr
        error "#{ctx} : évaluation #{sn} vs #{sr}"
      coups = ref\coups!
      if #coups == 0
        memes_plateaux new, ref, ctx
        if new\fin! != ref\fin!
          error "#{ctx} : fin! #{new\fin!} vs #{ref\fin!}"
        break
      c = coups[math.random #coups]
      -- état avant, pour éprouver l'annulation exacte
      avant = [v for v in *new.c]
      h1, h2 = new.h1, new.h2
      new\jouer c
      ref\jouer c
      memes_plateaux new, ref, ctx
      if new\fin! != ref\fin!
        error "#{ctx} : fin! après coup #{c} : #{new\fin!} vs #{ref\fin!}"
      -- annulation puis rejeu : plateau, hachage et trait restaurés à l'identique
      new\annuler!
      for i = 1, 64
        if new.c[i] != avant[i]
          error "#{ctx} : plateau non restauré après annulation du coup #{c} (case #{i})"
      if new.h1 != h1 or new.h2 != h2
        error "#{ctx} : hachage non restauré après annulation du coup #{c}"
      new\jouer c
      memes_plateaux new, ref, ctx
  true

os.exit 1 if not helpers.report results
print "All tests passed"

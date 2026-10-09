import bxor, band, tobit from require "bit"

-- Générateur congruentiel fixe : mêmes clés à chaque exécution (hachages reproductibles).
generateur = (graine) ->
  etat = graine
  ->
    etat = (etat * 1664525 + 1013904223) % 4294967296
    tobit etat

with {}
  .table = (n_cases, n_etats) ->
    g = generateur 20261010
    [[{g!, g!} for _ = 1, n_etats] for _ = 1, n_cases]

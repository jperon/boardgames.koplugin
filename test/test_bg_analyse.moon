-- test/test_bg_analyse.moon
-- Tests purs de bg_analyse : conversion score -> probabilité de gain,
-- classification des coups (meilleur, grand coup, excellent … gaffe,
-- occasion manquée, brillant), courbe de domination, sérialisation.
--
-- Tous les scénarios sont écrits à la main. Rappel du contrat de
-- l'évaluateur (plans/2026-10-13-lot3-analyse.md) : `wp` est la probabilité
-- de gain du JOUEUR AU TRAIT dans la position évaluée, et
--   perte_k = max(0, wp_k − (1 − wp_{k+1}))
-- où wp_{k+1} est donc celle de l'ADVERSAIRE du joueur qui vient de jouer.
-- D'où les deux identités utilisées plus bas :
--   perte = wp_avant + wp_apres − 1
--   wp_apres = 1 + perte − wp_avant
import concat from table

helpers = require "test.helpers"
Analyse = require "bg_analyse"

results = {}
push = (v) -> results[#results + 1] = v

-- Évaluateur factice : wp du joueur au trait, second_wp, meilleur coup brut.
E = (wp, second, meilleur) ->
  {
    wp: wp
    second_wp: second
    meilleur: meilleur
    terminale: false
  }

-- Les nombres sont sérialisés à 4 décimales : comparaison à 1e-4 près.
presque = (a, b, msg) ->
  return true if a == b
  unless math.abs(a - b) < 1e-4
    error msg or "attendu ~#{b}, obtenu #{a}"
  true

alternatif = (k) -> if k % 2 == 0 then 1 else 2

------------------------------------------------------------------------------
push helpers.runTest "wp_depuis_cp : 0 -> 0,5 ; grand cp -> proche de 1", ->
  helpers.assertEqual Analyse.wp_depuis_cp(0), 0.5, "cp nul"
  -- 1/(1+exp(-0,00368208*1000)) = 0,9754474363
  presque Analyse.wp_depuis_cp(1000), 0.9754474363
  presque Analyse.wp_depuis_cp(-1000), 0.0245525637
  -- 1/(1+exp(-1,104624)) = 0,7511255009
  presque Analyse.wp_depuis_cp(300), 0.7511255009
  presque Analyse.wp_depuis_cp(-300), 0.2488744991
  presque Analyse.wp_depuis_cp(-1000) + Analyse.wp_depuis_cp(1000), 1, "symétrie"
  helpers.assertTrue Analyse.wp_depuis_cp(100) < Analyse.wp_depuis_cp(200), "croissant"
  helpers.assertEqual Analyse.wp_depuis_cp(math.huge), 1, "mat vu comme +inf"
  helpers.assertEqual Analyse.wp_depuis_cp(-math.huge), 0

------------------------------------------------------------------------------
push helpers.runTest "wp_depuis_score : logistique centrée sur l'échelle", ->
  helpers.assertEqual Analyse.wp_depuis_score(0, 100), 0.5
  -- score = échelle -> 1/(1+e^-1) = 0,73105857863
  presque Analyse.wp_depuis_score(100, 100), 0.7310585786
  presque Analyse.wp_depuis_score(-100, 100), 0.2689414214
  presque Analyse.wp_depuis_score(300, 100), 0.9525741268
  helpers.assertTrue Analyse.wp_depuis_score(200, 100) > 0.88

------------------------------------------------------------------------------
push helpers.runTest "SEUILS : les seuils du plan, dans l'ordre", ->
  s = Analyse.SEUILS
  helpers.assertEqual s.excellent, 0.02
  helpers.assertEqual s.bon, 0.05
  helpers.assertEqual s.imprecision, 0.10
  helpers.assertEqual s.erreur, 0.20
  helpers.assertEqual s.grand_ecart, 0.15

------------------------------------------------------------------------------
push helpers.runTest "classer : partie vide (0 coup)", ->
  anns = Analyse.classer {E(0.5)}, {}, {}
  helpers.assertEqual type(anns), "table"
  helpers.assertEqual #anns, 0

------------------------------------------------------------------------------
push helpers.runTest "classer : partie à un coup ; coup de mat (perte 0)", ->
  evals = {E(0.6, nil, "e2e4"), E(0)}
  anns = Analyse.classer evals, {"e2e4"}
  helpers.assertEqual #anns, 1
  helpers.assertEqual anns[1].k, 0
  helpers.assertEqual anns[1].coup, "e2e4"
  helpers.assertEqual anns[1].meilleur, "e2e4"
  helpers.assertEqual anns[1].wp_avant, 0.6
  helpers.assertEqual anns[1].wp_apres, 0
  helpers.assertEqual anns[1].perte, 0, "un coup qui donne mat ne perd rien"
  helpers.assertEqual anns[1].classe, "meilleur"

------------------------------------------------------------------------------
push helpers.runTest "classer : chaque seuil de perte à ses bornes", ->
  -- (libellé, wp_avant, wp_apres, classe attendue)
  cas = {
    {"0,019 -> excellent", 0.5, 0.519, "excellent"}
    {"0,02  -> bon", 0.5, 0.52, "bon"}
    {"0,049 -> bon", 0.5, 0.549, "bon"}
    {"0,05  -> imprécision", 0.5, 0.55, "imprecision"}
    {"0,099 -> imprécision", 0.5, 0.599, "imprecision"}
    {"0,10  -> erreur", 0.5, 0.6, "erreur"}
    {"0,199 -> erreur", 0.5, 0.699, "erreur"}
    {"0,20  -> gaffe", 0.4, 0.8, "gaffe"}
    {"0,60  -> gaffe", 0.4, 1.0, "gaffe"}
  }
  for _, c in ipairs cas
    evals = {E(c[2], nil, "autre"), E(c[3])}
    anns = Analyse.classer evals, {"moncoup"}
    helpers.assertEqual anns[1].classe, c[4], c[1]
    helpers.assertEqual anns[1].coup, "moncoup"
    helpers.assertEqual anns[1].meilleur, "autre"
    if c[1]\match "^0,019"
      presque anns[1].perte, 0.019

------------------------------------------------------------------------------
push helpers.runTest "classer : perte nulle ou négative bornée à 0", ->
  evals = {E(0.3, nil, "autre"), E(0.2)}
  anns = Analyse.classer evals, {"moncoup"}
  helpers.assertEqual anns[1].perte, 0
  helpers.assertEqual anns[1].classe, "excellent"

------------------------------------------------------------------------------
push helpers.runTest "classer : meilleur coup / grand coup", ->
  -- coup joué = meilleur, aucun second coup évalué -> meilleur
  anns = Analyse.classer {E(0.8, nil, "g1f3"), E(0.8)}, {"g1f3"}
  helpers.assertEqual anns[1].classe, "meilleur"
  helpers.assertEqual anns[1].meilleur, "g1f3"
  presque anns[1].perte, 0.6

  -- écart au 2e exactement 0,15 -> grand coup
  anns = Analyse.classer {E(0.75, 0.60, "g1f3"), E(0.75)}, {"g1f3"}
  helpers.assertEqual anns[1].classe, "grand_coup"

  -- écart de 0,10 -> meilleur coup ordinaire
  anns = Analyse.classer {E(0.75, 0.65, "g1f3"), E(0.75)}, {"g1f3"}
  helpers.assertEqual anns[1].classe, "meilleur"

  -- le meilleur est un autre coup : excellent si la perte est nulle
  anns = Analyse.classer {E(0.75, 0.65, "b1c3"), E(0.25)}, {"g1f3"}
  helpers.assertEqual anns[1].classe, "excellent"

------------------------------------------------------------------------------
push helpers.runTest "classer : occasion manquée, cas positif", ->
  -- evals[i+1] est l'évaluation de la position i. Coup 0 : wp 0,7 -> 0,9,
  -- perte 0,6 (gaffe de l'adversaire). Coup 1 : wp 0,9 -> 0,3, perte 0,2 ;
  -- la position était nettement favorable (0,9 >= 0,75) et l'adversaire vient
  -- de fauter : c'est une occasion manquée.
  evals = {
    E(0.7, nil, "autre")
    E(0.9, 0.3, "autre")
    E(0.3, nil, "autre")
    E(0.3)
  }
  anns = Analyse.classer evals, {"c0", "c1"}
  helpers.assertEqual anns[1].classe, "gaffe", "coup 0"
  helpers.assertEqual anns[2].classe, "occasion_manquee", "coup 1"

------------------------------------------------------------------------------
push helpers.runTest "classer : occasion manquée, cas négatifs", ->
  -- L'adversaire n'a pas fauté (coup 0 « excellent », perte nulle) : coup 1
  -- part d'une position gagnante (wp 0,8) et perd 0,15 (wp 0,8 -> 0,35).
  evals = {
    E(0.2, nil, "autre")
    E(0.8, nil, "autre")
    E(0.35, nil, "autre")
    E(0.35)
  }
  anns = Analyse.classer evals, {"c0", "c1"}
  helpers.assertEqual anns[1].classe, "excellent", "coup 0 : excellent"
  helpers.assertEqual anns[2].classe, "erreur", "pas d'occasion manquée"

  -- L'adversaire a bien fauté (coup 0 : wp 0,51 -> 0,70, perte 0,21 =
  -- gaffe), mais la position n'était PAS nettement favorable pour le
  -- joueur (0,70 < 0,75) : son coup 1 (wp 0,70 -> 0,40, perte 0,30) reste
  -- une gaffe et ne devient pas une occasion manquée.
  evals = {
    E(0.51, nil, "autre")
    E(0.7, nil, "autre")
    E(0.7, nil, "autre")
    E(0.4)
  }
  anns = Analyse.classer evals, {"c0", "c1"}
  helpers.assertEqual anns[1].classe, "gaffe", "coup 0 : gaffe"
  helpers.assertEqual anns[2].classe, "gaffe", "position pas assez bonne"

  -- L'adversaire a fauté (coup 0 : wp 0,7 -> 0,9, perte 0,6) et la position
  -- est bonne (0,9), mais la perte est faible : wp 0,9 -> 0,19, perte 0,09.
  evals = {
    E(0.7, nil, "autre")
    E(0.9, 0.3, "autre")
    E(0.19, nil, "autre")
    E(0.19)
  }
  anns = Analyse.classer evals, {"c0", "c1"}
  helpers.assertEqual anns[2].classe, "imprecision", "perte trop faible"

  -- Premier coup de la partie : aucune faute précédente, wp 0,9 -> 0,21.
  anns = Analyse.classer {E(0.9, nil, "autre"), E(0.21)}, {"c0"}
  helpers.assertEqual anns[1].classe, "erreur", "pas de coup précédent"

------------------------------------------------------------------------------
push helpers.runTest "classer : deux fautes de suite restent deux fautes", ->
  -- On juge le coup de l'adversaire sur sa classe DE BASE (erreur ou gaffe),
  -- pas sur sa classe finale : deux occasions manquées à la suite restent
  -- deux occasions manquées (et non occasion puis gaffe).
  evals = {
    E(0.7, nil, "autre")    -- position 0 : coup 0, wp 0,7 -> 0,9, perte 0,6
    E(0.9, 0.3, "autre")    -- position 1 : coup 1, wp 0,9 -> 0,3, perte 0,2
    E(0.3, nil, "autre")    -- position 2 : coup 2, wp 0,3 -> 0,21, perte 0
    E(0.21)                 -- position 3
  }
  anns = Analyse.classer evals, {"c0", "c1", "c2"}
  helpers.assertEqual anns[1].classe, "gaffe"
  helpers.assertEqual anns[2].classe, "occasion_manquee"
  -- coup 2 : perte nulle -> excellent, donc rien à voir avec une occasion
  helpers.assertEqual anns[3].classe, "excellent"

push helpers.runTest "classer : brillant (positif)", ->
  -- 39 -> 36 de matériel sur deux demi-coups, position moyenne (0,5 avant),
  -- le coup laisse 1 - 0,5 = 0,5 au joueur : ce n'est pas un coup perdant.
  mat = (k, j) -> 39 - 3 * math.floor(k / 2)
  evals = {E(0.5, nil, "autre"), E(0.5), E(0.6)}
  anns = Analyse.classer evals, {"c0", "c1"}, {materiel: mat, trait: alternatif}
  helpers.assertEqual anns[1].perte, 0
  helpers.assertEqual anns[1].classe, "brillant"
  helpers.assertEqual anns[2].classe, "erreur", "k+2 hors partie : jamais brillant"

------------------------------------------------------------------------------
push helpers.runTest "classer : brillant (négatifs)", ->
  mat = (k, j) -> 39 - 3 * math.floor(k / 2)
  -- le matériel ne perd qu'un point
  evals = {E(0.5, nil, "autre"), E(0.5), E(0.6)}
  mat1 = (k, j) -> 39 - math.floor(k / 2)
  anns = Analyse.classer evals, {"c0", "c1"}, {materiel: mat1, trait: alternatif}
  helpers.assertEqual anns[1].classe, "excellent", "sacrifice insuffisant"

  -- la position était déjà écrasante (0,95 avant le coup)
  evals = {E(0.95, nil, "autre"), E(0.05), E(0.6)}
  anns = Analyse.classer evals, {"c0", "c1"}, {materiel: mat, trait: alternatif}
  helpers.assertEqual anns[1].classe, "excellent", "position déjà gagnée"

  -- le coup laisse 1 - 0,6 = 0,4 au joueur (0,45 requis)
  evals = {E(0.4, nil, "autre"), E(0.6), E(0.6)}
  anns = Analyse.classer evals, {"c0", "c1"}, {materiel: mat, trait: alternatif}
  helpers.assertEqual anns[1].classe, "excellent", "coup trop mauvais"

  -- aucun décompte de matériel fourni
  evals = {E(0.5, nil, "autre"), E(0.5), E(0.6)}
  anns = Analyse.classer evals, {"c0", "c1"}
  helpers.assertEqual anns[1].classe, "excellent", "pas de matériel"

------------------------------------------------------------------------------
push helpers.runTest "classer : le comptage matériel suit le joueur au trait", ->
  vus = {}
  mat = (k, j) ->
    vus[#vus + 1] = j
    39 - 3 * math.floor(k / 2)
  -- 3 coups, wp 0,5 / 0,5 / 0,45 / 0,6 : les coups 0 et 1 sont « excellent »
  evals = {E(0.5, nil, "autre"), E(0.5), E(0.45), E(0.6)}
  anns = Analyse.classer evals, {"c0", "c1", "c2"}, {materiel: mat, trait: alternatif}
  helpers.assertEqual anns[1].classe, "brillant", "coup 0 (joueur 1)"
  helpers.assertEqual anns[2].classe, "brillant", "coup 1 (joueur 2)"
  helpers.assertEqual concat(vus, ","), "1,1,2,2", "deux demi-coups par coup"
  -- sans opts.trait, l'alternance par défaut donne le même compte
  vus = {}
  mat2 = (k, j) ->
    vus[#vus + 1] = j
    39 - 3 * math.floor(k / 2)
  Analyse.classer evals, {"c0", "c1", "c2"}, {materiel: mat2}
  helpers.assertEqual concat(vus, ","), "1,1,2,2", "alternance par défaut"

------------------------------------------------------------------------------
push helpers.runTest "domination : point de vue joueur 1, trait alterné", ->
  d = Analyse.domination {E(0.5), E(0.8), E(0.25)}, alternatif
  helpers.assertEqual #d, 3
  helpers.assertEqual d[1], 0, "0,5 en position 0 (joueur 1 au trait)"
  presque d[2], -0.6, "joueur 2 au trait : 1 - 2*0,8"
  presque d[3], -0.5, "joueur 1 au trait : 2*0,25 - 1"
  for v in *d
    helpers.assertTrue v >= -1 and v <= 1, "valeur bornée dans [-1,1]"

------------------------------------------------------------------------------
push helpers.runTest "domination : passage (même joueur deux fois de suite)", ->
  trait = (k) -> 1
  d = Analyse.domination {E(0.5), E(0.9), E(0.9)}, trait
  helpers.assertEqual d[1], 0
  presque d[2], 0.8
  presque d[3], 0.8, "aucun décalage de camp sur un passage"

------------------------------------------------------------------------------
push helpers.runTest "domination : partie vide et camps successifs", ->
  d = Analyse.domination {E(0.75)}, alternatif
  helpers.assertEqual #d, 1
  presque d[1], 0.5
  -- position 1 : les noirs au trait sont perdus -> domination +1
  d = Analyse.domination {E(1), E(0), E(1)}, alternatif
  presque d[1], 1, "blancs gagnants"
  presque d[2], 1, "noirs au trait perdus"
  presque d[3], 1
  -- position 1 : les blancs au trait sont perdus -> domination -1
  d = Analyse.domination {E(0), E(1)}, (k) -> if k == 1 then 1 else 1
  presque d[1], -1, "blancs perdants"
  presque d[2], 1, "noirs gagnants"

------------------------------------------------------------------------------
push helpers.runTest "critiques : classes retenues, dans l'ordre des coups", ->
  evals = {
    E(0.7, nil, "autre")    -- k0 : perte 0,6 -> gaffe
    E(0.9, 0.3, "autre")    -- k1 : perte 0,2 -> occasion manquée
    E(0.3, 0.10, "c2")      -- k2 : écart 0,2 -> grand coup
    E(0.3, nil, "autre")    -- k3 : perte 0,15 -> erreur
    E(0.85, nil, "autre")   -- k4 : perte 0 -> excellent
    E(0.1, nil, "autre")    -- k5 : perte 0,04 -> bon
    E(0.94)
  }
  coups = {"c0", "c1", "c2", "c3", "c4", "c5"}
  anns = Analyse.classer evals, coups
  classes = [a.classe for a in *anns]
  helpers.assertEqual concat(classes, ","),
    "gaffe,occasion_manquee,grand_coup,erreur,excellent,bon"
  crit = Analyse.critiques anns
  helpers.assertEqual concat([a.classe for a in *crit], ","),
    "gaffe,occasion_manquee,grand_coup,erreur"
  helpers.assertEqual concat([a.k for a in *crit], ","), "0,1,2,3"
  helpers.assertEqual #Analyse.critiques({}), 0

------------------------------------------------------------------------------
push helpers.runTest "sérialisation : aller-retour", ->
  evals = {
    E(0.7, nil, "autre")
    E(0.6, nil, "g1f3")
    E(0.75, 0.60, "b1c3")
    E(0.6)
    E(0.6)
  }
  anns = Analyse.classer evals, {"c0", "c1", "c2"}
  dom = Analyse.domination evals, alternatif
  texte = Analyse.serialiser {annotations: anns, domination: dom}
  relu = Analyse.parser texte
  helpers.assertEqual type(relu), "table", "texte relu"
  helpers.assertEqual #relu.annotations, #anns
  helpers.assertEqual #relu.domination, #dom
  for i, a in ipairs anns
    b = relu.annotations[i]
    helpers.assertEqual b.k, a.k, "k #{i}"
    helpers.assertEqual b.classe, a.classe, "classe #{i}"
    helpers.assertEqual b.coup, a.coup, "coup #{i}"
    helpers.assertEqual b.meilleur, a.meilleur, "meilleur #{i}"
    presque b.perte, a.perte, "perte #{i}"
    presque b.wp_avant, a.wp_avant, "wp avant #{i}"
    presque b.wp_apres, a.wp_apres, "wp après #{i}"
  for i, v in ipairs dom
    presque relu.domination[i], v, "domination #{i}"

------------------------------------------------------------------------------
push helpers.runTest "sérialisation : meilleur absent, coup à espaces", ->
  anns = Analyse.classer {E(0.5), E(0.5)}, {"b4 d6 f8"}
  texte = Analyse.serialiser {annotations: anns}
  relu = Analyse.parser texte
  helpers.assertEqual #relu.annotations, 1
  helpers.assertEqual relu.annotations[1].coup, "b4 d6 f8"
  helpers.assertEqual relu.annotations[1].meilleur, nil, "meilleur absent"
  helpers.assertEqual relu.annotations[1].classe, "excellent"
  helpers.assertEqual #relu.domination, 0, "pas de domination sérialisée"
  vide = Analyse.parser Analyse.serialiser {annotations: {}}
  helpers.assertEqual #vide.annotations, 0

------------------------------------------------------------------------------
push helpers.runTest "parser : un texte étranger ou cassé vaut nil", ->
  helpers.assertEqual Analyse.parser(""), nil, "texte vide"
  helpers.assertEqual Analyse.parser("n'importe quoi"), nil
  helpers.assertEqual Analyse.parser(nil), nil
  texte = Analyse.serialiser {annotations: {}, domination: {0.5}}
  helpers.assertEqual Analyse.parser(texte\sub(1, 4)), nil, "en-tête coupé"
  casse = texte.."\ncoup 0|inconnu|0,5|0,5|0,5|c0|c0"
  helpers.assertEqual Analyse.parser(casse), nil, "ligne de coup mal formée"
  helpers.assertEqual Analyse.parser(texte.."\ncourbe 0,5"), nil, "ligne inconnue"

os.exit 1 if not helpers.report results
print "All tests passed"
-- bg_analyse.moon
-- Classification des coups et courbe de domination. Module PUR (aucun
-- require de KOReader), testable sans émulateur.
--
-- =========================================================================
-- Contrat de l'évaluateur (fourni par bg_eval_uci / bg_eval_search)
-- =========================================================================
-- Pour chaque position k de la partie (k = 0..N), l'évaluateur rend :
--   wp         probabilité de gain du JOUEUR AU TRAIT dans cette position
--              (0 = il est mat, 0,5 = nulle, 1 = il vient de gagner)
--   meilleur   coup brut du journal que l'évaluateur préfère (nil si la
--              position est terminale)
--   second_wp  wp du deuxième meilleur coup (nil s'il n'y en a pas)
--
-- Convention : `wp` est TOUJOURS du point de vue du joueur au trait. La perte
-- du coup k (joué par ce joueur) vaut donc
--   perte_k = max(0, wp_k - (1 - wp_{k+1}))
-- où wp_{k+1} est celle de son adversaire. Un coup qui donne mat a donc une
-- perte nulle (wp_{k+1} = 0).
--
-- =========================================================================
-- API
-- =========================================================================
-- Analyse.wp_depuis_cp cp              -> [0,1]  (formule Lichess)
-- Analyse.wp_depuis_score score, echelle -> [0,1] (logistique de bg_search)
-- Analyse.SEUILS                        seuils de perte
-- Analyse.classer evals, coups, opts    -> annotations
-- Analyse.domination evals, trait       -> courbe ∈ [-1,1] (joueur 1)
-- Analyse.critiques annotations         -> les coups à revoir
-- Analyse.serialiser resultat           -> texte
-- Analyse.parser texte                  -> resultat | nil
--
-- Indexation : `evals[k+1]` est le résultat de l'évaluateur pour la position
-- k, `coups[k+1]` le coup brut joué à la position k (0 ≤ k < N). Les
-- annotations rendues portent le même k (base 0) que le plan.
import concat from table

Analyse = {}

-- Seuils de perte (cf. docs/superpowers/plans/2026-10-13-lot3-analyse.md).
Analyse.SEUILS =
  excellent: 0.02
  bon: 0.05
  imprecision: 0.10
  erreur: 0.20
  grand_ecart: 0.15

-- Ordre d'évaluation des classes (ordre d'affichage) ; `occasion_manquee`
-- vient en dernier car elle REMPLACE une classe déjà calculée.
Analyse.CLASSES = {
  "brillant"
  "grand_coup"
  "meilleur"
  "excellent"
  "bon"
  "imprecision"
  "erreur"
  "gaffe"
  "occasion_manquee"
}

-- Coups listés dans l'écran « Critiques ».
Analyse.CRITIQUES = {"brillant", "grand_coup", "occasion_manquee", "erreur", "gaffe"}

-- Formules de conversion d'une évaluation en probabilité de gain.
Analyse.wp_depuis_cp = (cp) -> 1 / (1 + math.exp(-0.00368208 * cp))
Analyse.wp_depuis_score = (score, echelle) -> 1 / (1 + math.exp(-score / echelle))

-- Trait par défaut : alternance stricte (le mode « passer » de l'Othello
-- impose de fournir opts.trait, cf. domination).
trait_alternatif = (k) -> if k % 2 == 0 then 1 else 2

-- Classe d'un coup qui n'est pas le meilleur, d'après sa seule perte.
classe_par_perte = (perte) ->
  s = Analyse.SEUILS
  if perte < s.excellent then "excellent"
  else if perte < s.bon then "bon"
  else if perte < s.imprecision then "imprecision"
  else if perte < s.erreur then "erreur"
  else "gaffe"

-- moon 0.8 n'a pas d'opérateur `in` : appartenance explicite.
contient = (liste, valeur) ->
  for _, v in ipairs liste
    return true if v == valeur
  false

-- evals[k+1] : résultat d'évaluateur de la position k
-- coups[k+1] : coup brut joué à la position k
-- opts.materiel (option) : (k, joueur) -> total matériel du joueur à la
--            position k ; absent = pas de classe « brillant »
-- opts.trait   (option) : (k) -> 1|2, joueur au trait à la position k
--            (par défaut, alternance stricte)
Analyse.classer = (evals, coups, opts) ->
  opts or= {}
  evals or= {}
  coups or= {}
  trait = opts.trait or trait_alternatif
  n = #coups
  s = Analyse.SEUILS
  annotations = {}
  base = {}
  -- 1re passe : classe de BASE de chaque coup (règles 1 et 2 du plan)
  for k = 0, n - 1
    ev = evals[k + 1]
    suivant = evals[k + 2]
    wp_avant = ev.wp
    wp_apres = suivant.wp
    perte = math.max 0, wp_avant + wp_apres - 1
    ann = {
      k: k
      coup: coups[k + 1]
      meilleur: ev.meilleur
      perte: perte
      classe: nil
      wp_avant: wp_avant
      wp_apres: wp_apres
    }
    if ev.meilleur and coups[k + 1] == ev.meilleur
      ecart = ev.second_wp and wp_avant - ev.second_wp or nil
      if ecart and ecart >= s.grand_ecart
        ann.classe = "grand_coup"
      else
        ann.classe = "meilleur"
    else
      ann.classe = classe_par_perte perte
    base[k] = ann.classe
    annotations[#annotations + 1] = ann
  -- Règle 3 : occasion manquée. Le coup précédent de l'adversaire doit
  -- avoir été une erreur ou une gaffe ; on regarde sa classe DE BASE, donc
  -- deux fautes de suite donnent deux occasions manquées (et non la
  -- deuxième une gaffe).
  for k = 0, n - 1
    ann = annotations[k + 1]
    ratable = contient {"imprecision", "erreur", "gaffe"}, ann.classe
    precedente = contient {"erreur", "gaffe"}, base[k - 1]
    if ratable and precedente and ann.wp_avant >= 0.75 and ann.perte >= s.imprecision
      ann.classe = "occasion_manquee"
  -- Règle 4 : brillant. Sacrifice net sur deux demi-coups, position pas
  -- déjà écrasante, coup non perdant. Le comptage porte sur le joueur qui
  -- vient de jouer, à la position k et à la position k+2 (même joueur de
  -- nouveau au trait, deux demi-coups plus tard).
  if opts.materiel
    for k = 0, n - 1
      ann = annotations[k + 1]
      eligible = k + 2 <= n and contient {"meilleur", "grand_coup", "excellent"}, ann.classe
      if eligible
        j = trait k
        sacrifie = opts.materiel(k + 2, j) - opts.materiel(k, j) <= -2
        if sacrifie and ann.wp_avant < 0.90 and 1 - ann.wp_apres >= 0.45
          ann.classe = "brillant"
  annotations

-- Courbe de domination ∈ [-1,1], TOUJOURS du point de vue du joueur 1 (les
-- blancs) : +1 = les blancs gagnent à coup sûr, -1 = les noirs. `trait`
-- peut être une fonction (k) -> 1|2 ; un passage (même joueur deux fois de
-- suite) ne provoque donc AUCUN décalage de camp.
Analyse.domination = (evals, trait) ->
  evals or= {}
  trait or= trait_alternatif
  courbe = {}
  for i, ev in ipairs evals
    d = 2 * ev.wp - 1
    courbe[i] = trait(i - 1) == 1 and d or -d
  courbe

Analyse.critiques = (annotations) ->
  [a for a in *(annotations or {}) when contient Analyse.CRITIQUES, a.classe]

-- ---------------------------------------------------------------------------
-- Sérialisation du résultat d'analyse (cache `<partie>.analyse`)
-- ---------------------------------------------------------------------------
--   bg-analyse 1
--   domination <v>|<v>|…
--   coup <k>|<classe>|<perte>|<wp_avant>|<wp_apres>|<coup>|<meilleur>
--
-- Les nombres sont écrits à 4 décimales ; un champ vide vaut nil (le coup ou
-- le meilleur coup n'existe pas). Le coup brut peut contenir des espaces
-- (Dames) mais jamais le séparateur `|`.
Analyse.FORMAT = "bg-analyse 1"
Analyse.PRECISION = "%.4f"

nombre = (v) -> string.format Analyse.PRECISION, v

-- Découpe d'une ligne en champs, séparateur `|`, champs vides conservés.
decouper = (ligne) ->
  return {} if ligne == ""
  [c for c in (ligne .. "|")\gmatch "([^|]*)|"]

Analyse.serialiser = (resultat) ->
  lignes = {Analyse.FORMAT}
  annotations = (resultat or {}).annotations or {}
  domination = (resultat or {}).domination
  if domination
    lignes[#lignes + 1] = "domination "..concat [nombre v for v in *domination], "|"
  for a in *annotations
    lignes[#lignes + 1] = "coup "..concat {
      a.k
      a.classe
      nombre a.perte
      nombre a.wp_avant
      nombre a.wp_apres
      a.coup or ""
      a.meilleur or ""
    }, "|"
  concat lignes, "\n"

-- nil si le texte n'est pas un résultat d'analyse lisible (en-tête absent,
-- ligne inconnue, ligne de coup mal formée) : le cache est alors considéré
-- comme absent et l'analyse est refaite.
Analyse.parser = (texte) ->
  return nil unless texte
  lignes = [l for l in texte\gmatch "([^\n]+)"]
  return nil if #lignes == 0
  return nil unless lignes[1] == Analyse.FORMAT
  domination = nil
  annotations = {}
  for i = 2, #lignes
    l = lignes[i]
    if l\match "^domination "
      bruts = decouper l\sub(11)
      if #bruts > 0
        valeurs = {}
        for _, v in ipairs bruts
          n = tonumber v
          return nil unless n
          valeurs[#valeurs + 1] = n
        domination = valeurs
    else if l\match "^coup "
      c = decouper l\sub(6)
      return nil unless #c == 7
      k = tonumber c[1]
      perte = tonumber c[3]
      wp_avant = tonumber c[4]
      wp_apres = tonumber c[5]
      return nil unless k and perte and wp_avant and wp_apres
      return nil unless contient Analyse.CLASSES, c[2]
      annotations[#annotations + 1] = {
        k: k
        classe: c[2]
        perte: perte
        wp_avant: wp_avant
        wp_apres: wp_apres
        coup: c[6] ~= "" and c[6] or nil
        meilleur: c[7] ~= "" and c[7] or nil
      }
    else
      return nil
  {annotations: annotations, domination: domination or {}}

Analyse
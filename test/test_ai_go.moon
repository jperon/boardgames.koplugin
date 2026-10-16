-- test/test_ai_go.moon
-- Moteur MCTS du Go (lot 4a) : légalité des coups, tactique (prise, sauvetage,
-- respect de ses propres yeux), contrat de recherche (temps, `stop`),
-- déterminisme, et force contre un joueur purement aléatoire.
--
-- Le moteur est PUR : il ne reçoit qu'un plateau. Les positions de tactique
-- sont posées à la main ; les positions de la.force viennent de parties
-- réellement jouées avec `bg_go`, et le coup rendu est ensuite vérifié par
-- `bg_go.verifier_coup` (le contrat d'interface du lot 4b).
helpers = require "test.helpers"
import concat from table
import floor from math
AiGo = require "ai_go"
BgGo = require "bg_go"
Score = require "bg_go_score"

results = {}
push = (v) -> results[#results + 1] = v

VOIS4 = {{-1, 0}, {1, 0}, {0, -1}, {0, 1}}

goban = (n) ->
  plateau = {}
  for _ = 1, n
    ligne = {}
    for _ = 1, n
      ligne[#ligne + 1] = 0
    plateau[#plateau + 1] = ligne
  plateau

-- Plateau entièrement noir de taille n.
tout_noir = (n) ->
  plateau = goban n
  for y = 1, n
    for x = 1, n
      plateau[y][x] = 1
  plateau

monter = (n, liste) ->
  plateau = goban n
  for {x, y, c} in *liste
    plateau[y][x] = c
  plateau

position = (plateau, opts={}) ->
  AiGo.nouveau {
    taille: #plateau
    plateau: plateau
    joueur: opts.joueur or 1
    vues: opts.vues
    komi: opts.komi
    graine: opts.graine or 20261015
    adversaire_a_passe: opts.adversaire_a_passe
  }

-- Horloge factice : chaque appel avance de `pas` ms, donc le nombre de
-- simulations est reproductible d'un run à l'autre.
horloge_fausse = (pas) ->
  t = 0
  ->
    t += pas
    t

-- Fait tourner le moteur jusqu'à la fin et rend le coup joué.
jouer_moteur = (pos, niveau, options) ->
  m = AiGo.moteur pos, niveau, options
  fini, coup = false, nil
  while true
    fini, coup = m\avancer 1e9
    break if fini
  helpers.assertTrue coup != nil, "le moteur doit toujours rendre un coup"
  coup

contient = (liste, v) ->
  for x in *liste
    return true if x == v
  false

-- Un coup au hasard parmi les légaux de `jeu`, qui ne remplit jamais ses
-- propres yeux (c'est aussi ce qui exclut les suicides). Rend x, y ; nil, nil
-- pour la passe.
coup_aleatoire = (jeu, rnd) ->
  pos = AiGo.depuis_jeu jeu
  liste = {}
  for coup in *pos\coups!
    continue if coup == 0
    x, y = pos\vers_xy coup
    continue unless jeu\verifier_coup x, y
    yeux = true
    for v in *VOIS4
      nx, ny = x + v[1], y + v[2]
      dedans = jeu\dans_plateau nx, ny
      if dedans and jeu.plateau[ny][nx] ~= jeu.joueur
        yeux = false
        break
    liste[#liste + 1] = {x, y} unless yeux
  return nil, nil if #liste == 0
  c = liste[rnd! % #liste + 1]
  c[1], c[2]

aleatoire = (graine) ->
  s = graine % 2147483646 + 1
  ->
    s = (s * 16807) % 2147483647
    s

-- ------------------------------------------------------------------------------
-- 1. Coups légaux
-- ------------------------------------------------------------------------------

push helpers.runTest "ai_go : plateau vide 9x9, 81 coups plus la passe en dernier", ->
  pos = position goban(9)
  coups = pos\coups!
  helpers.assertEqual #coups, 82
  helpers.assertEqual coups[#coups], 0, "la passe est toujours en dernier"
  helpers.assertTrue contient(coups, 41), "le tengen (5,5) est jouable"
  helpers.assertTrue contient(coups, 1), "la case (1,1) est jouable"

push helpers.runTest "ai_go : les suicides sont absents de la liste des coups", ->
  -- Un point entouré des quatre pierres de l'adversaire, elles-mêmes bien
  -- vivantes : y jouer serait un suicide.
  entourages = {{joueur: 1, plateau: monter 9, {{4, 5, 2}, {6, 5, 2}, {5, 4, 2}, {5, 6, 2}}}
               {joueur: 2, plateau: monter 9, {{4, 5, 1}, {6, 5, 1}, {5, 4, 1}, {5, 6, 1}}}}
  for e in *entourages
    coups = position(e.plateau, joueur: e.joueur)\coups!
    helpers.assertFalse contient(coups, 41),
      "le point (5,5) entoure est un suicide pour le camp #{e.joueur}"
  -- En revanche, un point qui a une seule pierre adverse autour et une
  -- liberté est un coup tout à fait légal.
  plateau2 = monter 9, {{5, 4, 1}, {6, 5, 1}, {5, 6, 1}}
  helpers.assertTrue contient(position(plateau2, joueur: 2)\coups!, 41)

push helpers.runTest "ai_go : le coup de ko est absent quand la position a déjà été vue", ->
  -- Ko construit à la main. Position A : le blanc (5,5) n'a qu'une liberté en
  -- (5,6), et la pierre noire (5,6) n'a qu'une liberté en (5,5). Le noir joue
  -- (5,6) et prend ; le blanc ne peut pas reprendre immédiatement en (5,5),
  -- car cela recréerait la position A, qui a déjà été vue (superko
  -- positionnel).
  position_a = monter 9, {{5, 5, 2}, {4, 5, 1}, {6, 5, 1}, {5, 4, 1}, {4, 6, 2}, {6, 6, 2}, {5, 7, 2}}
  position_b = monter 9, {{4, 5, 1}, {6, 5, 1}, {5, 4, 1}, {5, 6, 1}, {4, 6, 2}, {6, 6, 2}, {5, 7, 2}}
  jeu = BgGo\commencer 9
  jeu.plateau = position_a
  vues = {}
  vues[jeu\cle!] = true
  reprise = (5 - 1) * 9 + 5
  avec_vues = position position_b, joueur: 2, vues: vues
  sans_vues = position position_b, joueur: 2
  helpers.assertTrue contient(sans_vues\coups!, reprise),
    "sans la position vue, la reprise est légale"
  helpers.assertFalse contient(avec_vues\coups!, reprise),
    "la reprise qui recrée une position déjà vue est interdite"
  helpers.assertEqual #sans_vues\coups!, #avec_vues\coups! + 1

-- 2. Prise immédiate
-- ------------------------------------------------------------------------------

push helpers.runTest "ai_go : le moteur prend une pierre blanche en atari", ->
  -- Mur noir de 7 pierres (la 4e colonne et la 4e rangee) qui ferme le coin
  -- haut-gauche ; le groupe blanc (1,1),(2,1),(1,2) n'a qu'une liberte en
  -- (2,2), avec du noir en (3,1) et (1,3). La prise vide tout le coin : le
  -- noir passe de 7 a 13 points et le blanc de 7,5 a 11,5, soit 9 points
  -- d'ecart decides par le seul coup de prise.
  liste = {{4, 1, 1}, {4, 2, 1}, {4, 3, 1}, {4, 4, 1}, {1, 4, 1}, {2, 4, 1}, {3, 4, 1}}
  liste[#liste + 1] = {3, 1, 1}
  liste[#liste + 1] = {1, 3, 1}
  liste[#liste + 1] = {1, 1, 2}
  liste[#liste + 1] = {2, 1, 2}
  liste[#liste + 1] = {1, 2, 2}
  -- Pierres blanches eloignees : le grand reste du goban est alors du dame,
  -- et non du territoire noir.
  liste[#liste + 1] = {9, 1, 2}
  liste[#liste + 1] = {1, 9, 2}
  liste[#liste + 1] = {9, 9, 2}
  liste[#liste + 1] = {5, 9, 2}
  pos = position monter(9, liste), joueur: 1, graine: 4242
  coup = jouer_moteur pos, 5, {horloge: horloge_fausse 8}
  helpers.assertEqual coup, (2 - 1) * 9 + 2,
    "le moteur doit prendre en (2,2), il a rendu le coup #{coup}"

push helpers.runTest "ai_go : le moteur sauve son groupe en atari", ->
  -- Même coin que le test précédent, mais les rôles sont inversés : ce sont
  -- les pierres NOIRES qui n'ont qu'une liberte, en (2,2), et qui s'en
  -- sortiront en y jouant (les deux autres voisins de ce point sont libres).
  -- Ne rien faire, et le blanc prend les trois pierres au coup suivant.
  liste = {{1, 1, 1}, {2, 1, 1}, {1, 2, 1}, {1, 3, 2}, {3, 1, 2}}
  for y = 1, 4
    liste[#liste + 1] = {4, y, 2}
  for x = 1, 4
    liste[#liste + 1] = {x, 4, 2}
  pos = position monter(9, liste), joueur: 1, graine: 1337
  coup = jouer_moteur pos, 5, {horloge: horloge_fausse 4}
  helpers.assertEqual coup, (2 - 1) * 9 + 2,
    "le moteur doit jouer en (2,2), il a rendu le coup #{coup}"

-- ------------------------------------------------------------------------------
-- 4. Ne remplit jamais ses propres yeux
-- ------------------------------------------------------------------------------

push helpers.runTest "ai_go : vivant avec deux yeux, le moteur passe au lieu de remplir ses yeux", ->
  plateau = tout_noir 5
  plateau[2][2] = 0
  plateau[4][4] = 0
  pos = position plateau, joueur: 1, graine: 5
  coups = pos\coups!
  helpers.assertEqual #coups, 3, "les deux yeux et la passe"
  helpers.assertTrue contient(coups, (2 - 1) * 5 + 2)
  helpers.assertTrue contient(coups, (4 - 1) * 5 + 4)
  coup = jouer_moteur pos, 5, {iterations_max: 500}
  helpers.assertEqual coup, 0, "la surface est favorable : le moteur passe"

push helpers.runTest "ai_go : après la passe de l'adversaire, le moteur passe s'il mène", ->
  plateau = tout_noir 5
  plateau[2][2] = 0
  plateau[4][4] = 0
  pos = position plateau, joueur: 1, graine: 5, adversaire_a_passe: true
  helpers.assertEqual jouer_moteur(pos, 5, {iterations_max: 300}), 0

push helpers.runTest "ai_go : le moteur ne passe pas si un groupe est en atari", ->
  -- Le goban est plein, le noir mène de beaucoup, et un blanc est en atari en
  -- (4,5) : la passe serait permise par la surface, mais il reste une prise.
  plateau = tout_noir 5
  plateau[2][2] = 0
  plateau[4][5] = 2
  plateau[5][5] = 0
  pos = position plateau, joueur: 1, graine: 5, adversaire_a_passe: true
  coup = jouer_moteur pos, 5, {iterations_max: 800}
  helpers.assertNotEqual coup, 0, "un blanc en atari interdit la passe"
  helpers.assertTrue contient(pos\coups!, coup), "le coup rendu reste légal"

-- ------------------------------------------------------------------------------
-- 5. Légalité sur des positions de parties réelles
-- ------------------------------------------------------------------------------

push helpers.runTest "ai_go : sur des parties jouées avec bg_go, le coup rendu est toujours légal", ->
  rnd = aleatoire 987654321
  for partie = 1, 20
    jeu = BgGo\commencer 9
    for tour = 1, 60
      if rnd! % 16 == 0
        jeu\passer!
      else
        x, y = coup_aleatoire jeu, rnd
        if x
          jeu\placer x, y
        else
          jeu\passer!
      -- tous les dix coups, on interroge le moteur sur la vraie partie
      if tour % 10 == 0
        cle_avant = jeu\cle!
        pos = AiGo.depuis_jeu jeu
        pos.adversaire_a_passe = jeu.passes >= 1
        coup = jouer_moteur pos, 5, {iterations_max: 200}
        helpers.assertEqual jeu\cle!, cle_avant,
          "le moteur ne doit pas modifier la partie"
        if coup != 0
          cx, cy = pos\vers_xy coup
          helpers.assertTrue cx and cy, "coordonnees invalides pour le coup #{coup}"
          ok = jeu\verifier_coup cx, cy
          helpers.assertTrue ok,
            "partie #{partie}, tour #{tour} : coup #{coup} (#{cx},#{cy}) illegal"
    break if jeu\deux_passes!

-- ------------------------------------------------------------------------------
-- 6. Contrat de recherche : `temps`, `stop`
-- ------------------------------------------------------------------------------

push helpers.runTest "ai_go : les niveaux donnent le budget de temps annoncé", ->
  attendus = {300, 500, 800, 1200, 2000, 3000, 4500, 6000, 8000, 10000}
  for niveau, t in ipairs attendus
    helpers.assertEqual AiGo.NIVEAUX[niveau].temps, t

push helpers.runTest "ai_go : `stop` puis `avancer 0` rend le meilleur coup", ->
  pos = position goban(9), graine: 7
  m = AiGo.moteur pos, 5, {iterations_max: 1e9}
  m\avancer 5
  m.stop = true
  fini, coup = m\avancer 0
  helpers.assertTrue fini, "la recherche s'arête sur `stop`"
  helpers.assertTrue coup != nil, "un coup est rendu"
  if coup != 0
    helpers.assertTrue contient(pos\coups!, coup),
      "le coup rendu par `stop` est légal (coup #{coup})"
  -- Un second appel est idempotent.
  fini2, coup2 = m\avancer 0
  helpers.assertTrue fini2
  helpers.assertEqual coup2, coup

-- ------------------------------------------------------------------------------
-- 7. Force : le moteur bat un joueur purement aléatoire
-- ------------------------------------------------------------------------------

-- Trois parties (et non cinq : chacune fait jusqu'à 120 coups de moteur, et la
-- suite complète doit rester rapide) ; seuil inchangé : deux victoires sur
-- trois. Couleurs alternees, graines fixees.
parties = 3
victoires = 0
details = {}
push helpers.runTest "ai_go : le moteur bat un joueur aléatoire sur 9x9", ->
  rnd = aleatoire 20261015
  for partie = 1, parties
    jeu = BgGo\commencer 9
    machine = if partie % 2 == 1 then 1 else 2
    coups_jeu = 0
    while not jeu\deux_passes! and coups_jeu < 120
      if jeu.joueur == machine
        pos = AiGo.depuis_jeu jeu
        pos.adversaire_a_passe = jeu.passes >= 1
        coup = jouer_moteur pos, 5, {iterations_max: 1000}
        if coup == 0
          jeu\passer!
        else
          x, y = pos\vers_xy coup
          helpers.assertTrue jeu\verifier_coup x, y,
            "partie #{partie} : le moteur a joué un coup illégal (#{x},#{y})"
          jeu\placer x, y
      else
        x, y = coup_aleatoire jeu, rnd
        if x
          jeu\placer x, y
        else
          jeu\passer!
      coups_jeu += 1
    s = Score\score jeu.plateau, 7.5
    details[#details + 1] = "p#{partie} (machine #{machine}) : noir #{s.noir} / blanc #{s.blanc} apres #{coups_jeu} coups, vainqueur #{s.vainqueur}"
    victoires += 1 if s.vainqueur == machine
  print "\n  #{concat details, ' | '}"
  helpers.assertTrue victoires >= 2,
    "le moteur doit gagner au moins 2 parties sur #{parties} (#{victoires})"

-- ------------------------------------------------------------------------------
-- 8. Déterminisme
-- ------------------------------------------------------------------------------

push helpers.runTest "ai_go : même graine et même budget donnent le même coup", ->
  plateau = goban 9
  for y = 1, 9
    for x = 1, 9
      plateau[y][x] = 2 if y >= 3 and y <= 7 and (x == y or x == 10 - y)
  a = jouer_moteur position(plateau, joueur: 1, graine: 99), 5, {iterations_max: 800}
  b = jouer_moteur position(plateau, joueur: 1, graine: 99), 5, {iterations_max: 800}
  helpers.assertEqual a, b, "deux recherches identiques doivent rendre le même coup"
  -- Une graine différente a le droit de donner autre chose, mais la position
  -- reste jouable : le coup rendu est toujours légal.
  c = jouer_moteur position(plateau, joueur: 1, graine: 1234), 5, {iterations_max: 800}
  helpers.assertTrue contient(position(plateau, joueur: 1)\coups!, c)

-- ------------------------------------------------------------------------------
-- 9. Plafond de mémoire de l'arbre
-- ------------------------------------------------------------------------------

-- Fait tourner le moteur jusqu'à la fin et rend le moteur lui-même (le coup
-- rendu est dans `m\meilleur`).
moteur_complet = (pos, niveau, options) ->
  m = AiGo.moteur pos, niveau, options
  fini, coup = false, nil
  while true
    fini, coup = m\avancer 1e9
    break if fini
  helpers.assertTrue coup != nil, "le moteur doit toujours rendre un coup"
  m

-- Position à mi-partie sur n×n : quelques pierres du tour 1, symmetries
-- comprises, pour que les coups rendus aient vraiment à être vérifiés.
partie_en_cours = (n) ->
  plateau = goban n
  liste = {{n - 1, n - 1, 1}, {n, n - 2, 1}, {n - 2, n - 1, 1},
           {n - 1, n - 2, 2}, {2, 2, 2}, {2, 3, 2}, {3, 2, 2}}
  for {x, y, c} in *liste
    plateau[y][x] = c
  plateau

-- Le coup rendu est accepté par `bg_go.verifier_coup`.
verifier_legal = (plateau, coup, etiquette) ->
  helpers.assertTrue coup != 0, "#{etiquette} : le moteur doit rendre un coup, pas la passe"
  taille = #plateau
  jeu = BgGo\commencer taille
  jeu.plateau = plateau
  x, y = (coup - 1) % taille + 1, floor((coup - 1) / taille) + 1
  helpers.assertTrue jeu\verifier_coup x, y,
    "#{etiquette} : coup #{coup} (#{x},#{y}) refusé par bg_go"

push helpers.runTest "ai_go : le plafond de noeuds est exporté et vaut 200000", ->
  helpers.assertEqual AiGo.NOEUDS_MAX, 200000

push helpers.runTest "ai_go : un plafond minuscule borne l'arbre et rend un coup légal", ->
  plateau = partie_en_cours 9
  pos = position plateau, joueur: 1, graine: 31337
  m = moteur_complet pos, 5, {iterations_max: 400, noeuds_max: 50}
  helpers.assertTrue m.noeuds <= 50,
    "l'arbre doit rester sous le plafond (il en a #{m.noeuds})"
  helpers.assertTrue m.iterations >= 400,
    "le budget de simulations doit être respecté (#{m.iterations})"
  verifier_legal plateau, m.meilleur, "plafond 50"

push helpers.runTest "ai_go : plafond atteint dès la racine, le moteur rend quand même un coup", ->
  plateau = partie_en_cours 9
  pos = position plateau, joueur: 1, graine: 4242
  m = moteur_complet pos, 5, {iterations_max: 50, noeuds_max: 1}
  helpers.assertTrue m.noeuds <= 1, "aucun nœud ne doit être créé (#{m.noeuds})"
  verifier_legal plateau, m.meilleur, "plafond 1"

push helpers.runTest "ai_go : deux recherches successives ne se polluent pas", ->
  p9 = partie_en_cours 9
  m9 = moteur_complet position(p9, joueur: 1, graine: 555), 5,
       {iterations_max: 200, noeuds_max: 2000}
  helpers.assertTrue m9.noeuds > 1, "la première recherche a bien construit un arbre"
  -- L'arbre de la première recherche est libéré : la seconde repart de la
  -- racine seule, quelle que soit la taille du goban.
  p13 = partie_en_cours 13
  pos13 = position p13, joueur: 1, graine: 555
  m13 = AiGo.moteur pos13, 5, {iterations_max: 300}
  helpers.assertEqual m13.noeuds, 1,
    "la seconde recherche repart d'un arbre vide (noeuds = #{m13.noeuds})"
  fini, coup = false, nil
  while true
    fini, coup = m13\avancer 1e9
    break if fini
  helpers.assertTrue m13.noeuds < AiGo.NOEUDS_MAX,
    "13x13 : l'arbre de la seconde recherche reste sous le plafond (#{m13.noeuds})"
  verifier_legal p13, coup, "13x13"
  -- Et de même en revenant à la première taille.
  m9b = AiGo.moteur position(p9, joueur: 1, graine: 555), 5, {iterations_max: 10}
  helpers.assertEqual m9b.noeuds, 1,
    "une troisième recherche repart encore d'un arbre vide (#{m9b.noeuds})"

push helpers.runTest "ai_go : 19x19, le plafond par défaut borne l'arbre et reste rapide", ->
  plateau = goban 19
  pos = position plateau, joueur: 1, graine: 20261015
  t0 = os.clock!
  m = moteur_complet pos, 5, {iterations_max: 300}
  duree = os.clock! - t0
  helpers.assertTrue m.noeuds <= AiGo.NOEUDS_MAX,
    "l'arbre doit rester sous le plafond par défaut (il en a #{m.noeuds})"
  helpers.assertTrue duree < 120,
    "300 simulations en 19x19 doivent rester rapides (#{math.floor duree} s)"
  print "\n  19x19 : #{m.iterations} simulations, #{m.noeuds} nœuds, " ..
        "#{math.floor(duree * 1000)} ms (plafond #{AiGo.NOEUDS_MAX})"
  verifier_legal plateau, m.meilleur, "19x19"

-- ===========================================================================
-- Pierres mortes : estimation par simulation (`AiGo.mortes`)
-- ===========================================================================

-- Position de reference : sur 9x9, un groupe NOIR d'une pierre (2, 2)
-- entoure de blanc — donc mort — et un groupe noir VIVANT a quatre yeux, au
-- centre du goban. Le marquage doit retenir le premier et laisser le second.
plateau_mortes = ->
  plateau = goban 9
  for _, c in ipairs {{1, 2}, {2, 1}, {2, 2}, {1, 3}, {3, 3}, {3, 2}}
    plateau[c[2]][c[1]] = 2
  plateau[2][2] = 1
  for _, c in ipairs {{5, 4}, {4, 5}, {5, 5}, {5, 6}, {6, 5}}
    plateau[c[2]][c[1]] = 1
  plateau

position_mortes = (plateau, graine) ->
  AiGo.nouveau {taille: 9, plateau: plateau, joueur: 1, komi: 7.5, graine: graine}

liste = (m) ->
  sortie = {}
  for _, c in ipairs m
    sortie[#sortie + 1] = "#{c[1]},#{c[2]}"
  table.sort sortie
  sortie

push helpers.runTest "ai_go :AiGo.mortes marque la pierre NOIRE entouree, pas le groupe vivant", ->
  plateau = plateau_mortes!
  m = AiGo.mortes position_mortes(plateau, 20261016), 40
  l = liste m
  helpers.assertEqual #l, 1, "une seule pierre estimee morte (#{concat l, ' '})"
  helpers.assertEqual l[1], "2,2", "la pierre noire entouree de blanc"
  -- La position n'est pas modifiee par l'estimation.
  helpers.assertEqual plateau[2][2], 1, "la pierre est toujours la"

push helpers.runTest "ai_go :AiGo.mortes est DETERMINISTE (graine fixe)", ->
  plateau = plateau_mortes!
  p = position_mortes plateau, 20261016
  l1 = liste AiGo.mortes p, 40
  l2 = liste AiGo.mortes p, 40
  helpers.assertEqual concat(l1, ","), concat(l2, ","),
    "meme graine, memes fins de partie, meme resultat"
  -- Sans graine, le tirage utilise la graine fixe du module : la suite reste
  -- donc elle aussi reproductible.
  q = AiGo.nouveau {taille: 9, plateau: plateau, joueur: 1, komi: 7.5}
  helpers.assertEqual concat(liste(AiGo.mortes q, 40), ","), concat(l1, ","),
    "sans graine explicite, meme resultat"

push helpers.runTest "ai_go :AiGo.mortes est ROBUSTE aux graines et au nombre de simulations", ->
  plateau = plateau_mortes!
  for _, graine in ipairs {1, 2, 42, 777, 987654}
    for _, n in ipairs {20, 40, 60}
      l = liste AiGo.mortes position_mortes(plateau, graine), n
      helpers.assertEqual concat(l, ","), "2,2",
        "graine #{graine}, #{n} simulations : #{concat l, ' '} (seuil #{AiGo.SEUIL_MORT})"

push helpers.runTest "ai_go :AiGo.mortes rend une liste exploitable par Score.score", ->
  plateau = plateau_mortes!
  m = AiGo.mortes position_mortes(plateau, 20261016), 40
  avant = Score\score plateau, 7.5
  apres = Score\score plateau, 7.5, m
  helpers.assertEqual apres.noir, avant.noir - 1,
    "la pierre estimee morte sort du decompte chinois (#{avant.noir} -> #{apres.noir})"

push helpers.runTest "ai_go :AiGo.mortes tolere un goban vide et un nombre aberrant", ->
  vide = goban 9
  helpers.assertEqual #AiGo.mortes(position_mortes(vide, 1), 10), 0, "goban vide : rien a marquer"
  helpers.assertEqual #AiGo.mortes(position_mortes(plateau_mortes!, 1), 0), 1,
    "zero simulation : on prend la majorite des groupes (0/1 = mort)"
  helpers.assertEqual #AiGo.mortes(position_mortes(plateau_mortes!, 1), -3), 1,
    "nombre negatif : ramene a 1"

os.exit 1 if not helpers.report results
print "All tests passed"
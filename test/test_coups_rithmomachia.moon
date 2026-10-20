-- test/test_coups_rithmomachia.moon
-- Coups etendus de la rithmomachie : contrat d'interface des captures
-- FACULTATIVES (§2.11), de la capture AVANT deplacement avec relais (§2.12),
-- de la validation `coup_legal`, du codage/decodage du journal et du mode
-- « coups libres » (`jeu.sans_verification`).
--
-- Chaque test construit une position minimale (aucune piece en reserve, aucune
-- condition de victoire active) et n'utilise que l'API publique du moteur.
-- Duree totale : quelques millisecondes.
helpers = require "test.helpers"
Moteur = require "ai_rithmomachia"
Recherche = require "bg_search"

results = {}
push = (v) -> results[#results + 1] = v

B, N = Moteur.BLANC, Moteur.NOIR

-- --------------------------------------------------------------------------
-- Outils
-- --------------------------------------------------------------------------

-- Position vide au trait donne (hachage recalcule par chaque `placer`).
partie = (trait) ->
  j = Moteur.vide!
  j.trait = trait or B
  j

-- Coup de mouvement au format du contrat : les champs etendus ont leur
-- valeur par defaut (aucune victime avant, pas de relais).
coup = (depart, arrivee, opts={}) ->
  {type: "mouvement", depart: depart, arrivee: arrivee,
   victimes: opts.victimes or {}, victimes_avant: opts.victimes_avant or {},
   relais: opts.relais, choix: {}}

-- Victime au format du contrat (`etage` nil = en bloc).
pos = (x, y, etage) -> {pos: {x, y}, etage: etage}

-- La liste d'options `{pos, etage}` contient-elle cette victime ?
option = (liste, x, y, etage) ->
  for o in *liste
    if o.pos[1] == x and o.pos[2] == y and (o.etage or nil) == (etage or nil)
      return true
  false

-- Coups legaux de cette piece vers cette case d'arrivee.
vers = (coups, x0, y0, x1, y1) ->
  res = {}
  for c in *coups
    if c.type == "mouvement" and c.depart[1] == x0 and c.depart[2] == y0 and
       c.arrivee[1] == x1 and c.arrivee[2] == y1
      res[#res + 1] = c
  res

-- ==========================================================================
-- 1) §2.11 captures facultatives : le coup SANS victime existe toujours.
-- ==========================================================================

push helpers.runTest "§2.11 : coup sans victime possible quand une capture existe", ->
  j = partie B
  -- Rond blanc (4,4) -> (5,5) ; depuis (5,5) il MENACE le rond noir de (6,6)
  -- par rencontre (portee reguliere, valeurs egales).
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 5, 6, 6
  l = vers j\coups!, 4, 4, 5, 5
  -- Les captures AVANT (§2.12) sont desormais generees elles aussi vers la
  -- meme arrivee (de (4,4), le rond noir de (6,6) est menacable sur place) :
  -- ce test porte sur les captures APRES, on restreint donc aux coups SANS
  -- victime avant.
  avec = [c for c in *l when #c.victimes > 0 and #c.victimes_avant == 0]
  sans = [c for c in *l when #c.victimes == 0 and #c.victimes_avant == 0]
  helpers.assertEqual #avec, 1, "la prise est generee (recherche)"
  helpers.assertEqual #sans, 1, "le coup sans victime aussi (recherche)"
  -- Les deux sont legaux, et `captures_apres` expose la victime.
  apres = j\captures_apres {4, 4}, {5, 5}
  helpers.assertEqual #apres, 1, "une case de victime a l'arrivee"
  helpers.assertTrue option(apres, 6, 6), "la victime est le rond noir"
  helpers.assertTrue j\coup_legal(coup {4, 4}, {5, 5}), "sans victime : legal"
  helpers.assertTrue j\coup_legal(coup {4, 4}, {5, 5}, victimes: {pos 6, 6}), "avec victime : legal"

-- ==========================================================================
-- 2) §2.11 sous-ensembles : une partie des victimes suffit.
-- ==========================================================================

push helpers.runTest "§2.11 : sous-ensemble de victimes accepte et joue", ->
  j = partie B
  -- Depuis (5,5) le rond blanc menace DEUX ronds noirs (rencontre, valeur 5).
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 5, 4, 6
  j\placer "rond", N, 5, 6, 6
  apres = j\captures_apres {4, 4}, {5, 5}
  helpers.assertEqual #apres, 2, "deux cases de victime"
  -- `coups_complets!` enumere les 2^2 sous-ensembles, tous legaux. Meme
  -- restriction que ci-dessus : les captures AVANT (§2.12), elles aussi
  -- generees vers (5,5) depuis (4,4), ne sont pas des sous-ensembles de
  -- captures APRES.
  n = 0
  for c in *vers(j\coups_complets!, 4, 4, 5, 5)
    continue if #c.victimes_avant > 0
    n += 1
    helpers.assertTrue j\coup_legal(c), "chaque sous-ensemble est legal"
  helpers.assertEqual n, 4, "quatre sous-ensembles (dont l'ensemble vide)"
  -- Un seul des deux : accepte tel quel et joue correctement.
  c = coup {4, 4}, {5, 5}, victimes: {pos 4, 6}
  helpers.assertTrue j\coup_legal(c), "sous-ensemble choisi legal"
  avant = j\piece 6, 6
  h1, h2 = j\hachage!
  etat = j\exporter!
  j\jouer c
  helpers.assertFalse j\piece(4, 6), "la victime choisie est retiree"
  helpers.assertTrue j\piece(6, 6) == avant, "l'autre victime reste en place"
  helpers.assertEqual j\piece(5, 5).valeur, 5, "la piece a bien bouge"
  -- Annulation : etat ET hachage restaures a l'identique.
  j\annuler!
  h1b, h2b = j\hachage!
  helpers.assertEqual h1, h1b, "hachage h1 restaure"
  helpers.assertEqual h2, h2b, "hachage h2 restaure"
  helpers.assertEqual j\exporter!, etat, "etat restaure a l'identique"

-- ==========================================================================
-- 3) Victimes illegales refusees.
-- ==========================================================================

push helpers.runTest "§2.11 : victime illegale refusee", ->
  j = partie B
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 5, 6, 6
  j\placer "rond", N, 9, 1, 1
  helpers.assertFalse j\coup_legal(coup {4, 4}, {5, 5}, victimes: {pos 1, 1}),
    "victime hors de portee refusee (ni rencontre, ni assaut, ni puissance)"
  helpers.assertFalse j\coup_legal(coup {4, 4}, {5, 5}, victimes: {pos 7, 7}),
    "case vide refusee"
  helpers.assertFalse j\coup_legal(coup {4, 4}, {5, 5}, victimes: {pos 6, 6, 1}),
    "etage d'une piece simple refuse"
  helpers.assertFalse j\coup_legal(coup {4, 4}, {5, 5},
    victimes: {pos(6, 6), pos(6, 6)}), "deux lectures de la meme case refusees"
  -- Une victime ALLIEE n'est jamais une option.
  j\placer "rond", B, 5, 5, 3
  helpers.assertFalse j\coup_legal(coup {4, 4}, {3, 3}, victimes: {pos 5, 3}),
    "victime alliee refusee"
  -- Un coup BIEN FORME mais dont la victime n'est pas dans les options
  -- legitimes de l'arrivee est refuse (ici une autre case voisine).
  helpers.assertFalse j\coup_legal(coup {4, 4}, {3, 3}, victimes: {pos 6, 6}),
    "victime capturable ailleurs qu'a l'arrivee refusee"

-- ==========================================================================
-- 4) §2.12 capture AVANT + relais + mouvement regulier + capture APRES.
-- ==========================================================================

push helpers.runTest "§2.12 : capture avant, relais, regulier, capture apres", ->
  j = partie B
  -- Rond blanc (4,4) ; il MENACE depuis sa case le rond noir de (5,5)
  -- (rencontre), qui sert de RELAIS ; de la il gagne (6,6) en regulier, d'ou
  -- il capture le rond noir de (7,7) (rencontre).
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 5, 5, 5
  j\placer "rond", N, 5, 7, 7
  avant = j\captures_avant {4, 4}
  helpers.assertEqual #avant, 1, "une seule victime avant (rencontre depuis la case actuelle)"
  helpers.assertTrue option(avant, 5, 5), "la victime avant est le rond de (5,5)"
  helpers.assertFalse option(avant, 7, 7), "(7,7) n'est pas menacable sans bouger"
  dests = j\destinations {4, 4}, {5, 5}
  helpers.assertTrue #dests > 0, "le relais ouvre des destinations"
  for d in *dests
    helpers.assertTrue d.regulier, "avec relais : reguliers seulement (#{d.x},#{d.y})"
  -- `destinations` rend {x, y, regulier} (contrat docs §6), pas {pos, etage} :
  -- la case (6,6) se cherche donc sur x/y.
  atteint = [d for d in *dests when d.x == 6 and d.y == 6]
  helpers.assertTrue #atteint > 0, "le relais permet d'atteindre (6,6)"
  apres = j\captures_apres {4, 4}, {6, 6}, {pos 5, 5}, {5, 5}
  helpers.assertEqual #apres, 1, "une capture apres le mouvement"
  helpers.assertTrue option(apres, 7, 7), "la victime apres est le rond de (7,7)"
  c = coup {4, 4}, {6, 6},
    victimes_avant: {pos 5, 5}, relais: {5, 5}, victimes: {pos 7, 7}
  helpers.assertTrue j\coup_legal(c), "coup etendu complet legal"
  -- Etat ET hachage d'avant le coup : l'annulation doit les rendre tels quels.
  h1, h2 = j\hachage!
  etat = j\exporter!
  j\jouer c
  helpers.assertFalse j\piece(5, 5), "victime AVANT retiree"
  helpers.assertFalse j\piece(7, 7), "victime APRES retiree"
  helpers.assertFalse j\piece(4, 4), "la case de depart est vide"
  helpers.assertEqual j\piece(6, 6).valeur, 5, "la piece est arrivee en (6,6)"
  helpers.assertEqual j\piece(6, 6).forme, "rond", "la piece n'a pas change de forme"
  helpers.assertEqual #j.reserve[B], 2, "les deux victimes rejoignent la reserve du capteur"
  -- Annulation : retour exact a l'etat d'avant (hachage + export).
  j\annuler!
  h1b, h2b = j\hachage!
  helpers.assertEqual h1, h1b, "hachage h1 identique apres annulation"
  helpers.assertEqual h2, h2b, "hachage h2 identique apres annulation"
  helpers.assertEqual j\exporter!, etat, "etat identique apres annulation"
  helpers.assertEqual j.trait, B, "le trait est revenu au joueur"

-- ==========================================================================
-- 5) §2.12 capture avant ILLEGALE refusee.
-- ==========================================================================

push helpers.runTest "§2.12 : capture avant illegale refusee", ->
  j = partie B
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 5, 5, 5
  j\placer "rond", N, 7, 7, 7
  helpers.assertEqual #(j\captures_avant {4, 4}), 1, "une seule victime avant"
  -- (7,7) n'est pas menacable depuis (4,4) : la capture avant est illicite.
  helpers.assertFalse j\coup_legal(coup {4, 4}, {6, 6},
    victimes_avant: {pos 7, 7}, relais: {7, 7}), "victime avant non menacable refusee"
  -- Un relais qui n'est pas la case d'une victime avant est refuse.
  helpers.assertFalse j\coup_legal(coup {4, 4}, {6, 6},
    victimes_avant: {pos 5, 5}, relais: {6, 4}), "relais hors des victimes refuse"
  -- Des victimes avant sans relais sont refusees (le relais est obligatoire).
  helpers.assertFalse j\coup_legal(coup {4, 4}, {5, 5}, victimes_avant: {pos 5, 5}),
    "victimes avant sans relais refusees"
  -- La version correcte du meme coup reste legale (temoin).
  helpers.assertTrue j\coup_legal(coup {4, 4}, {6, 6},
    victimes_avant: {pos 5, 5}, relais: {5, 5})

-- ==========================================================================
-- 6) §2.12 le SECOND bond doit etre regulier.
-- ==========================================================================

push helpers.runTest "§2.12 : mouvement irregulier apres capture avant refuse", ->
  j = partie B
  -- Triangle blanc (4,4) : il menace le rond noir (4,6) a portee REGULIERE
  -- (2 cases orthogonales, valeurs egales -> rencontre).
  j\placer "triangle", B, 9, 4, 4
  j\placer "rond", N, 9, 4, 6
  helpers.assertTrue option((j\captures_avant {4, 4}), 4, 6),
    "rencontre depuis la case actuelle"
  -- Depuis (4,4) le saut de cavalier (5,6) est un irregulier legal.
  irr = false
  for d in *j\destinations {4, 4}
    irr = true if d.x == 5 and d.y == 6 and not d.regulier
  helpers.assertTrue irr, "le cavalier (5,6) est une destination irreguliere"
  helpers.assertTrue j\coup_legal(coup {4, 4}, {5, 6}), "l'irregulier sans capture est legal"
  helpers.assertEqual #(j\captures_apres {4, 4}, {5, 6}), 0, "un irregulier ne capture jamais"
  -- Le meme saut, mais DEPUIS LE RELAIS (4,6), n'est pas un mouvement
  -- regulier : le coup avec capture avant est refuse.
  helpers.assertFalse j\coup_legal(coup {4, 4}, {5, 8},
    victimes_avant: {pos 4, 6}, relais: {4, 6}),
    "irregulier (cavalier) depuis le relais refuse"
  -- Depuis le relais (4,6), un regulier (4,8) est en revanche accepte.
  helpers.assertTrue j\coup_legal(coup {4, 4}, {4, 8},
    victimes_avant: {pos 4, 6}, relais: {4, 6}),
    "regulier depuis le relais accepte"

-- ==========================================================================
-- 7) Journal : codage / decodage d'un coup etendu.
-- ==========================================================================

push helpers.runTest "journal : codage/decodage d'un coup avec victimes_avant et relais", ->
  j = partie B
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 5, 5, 5
  j\placer "rond", N, 5, 7, 7
  c = coup {4, 4}, {6, 6},
    victimes_avant: {pos 5, 5}, relais: {5, 5}, victimes: {pos 7, 7}
  s = Moteur.codage_coup c
  -- <depart>x<victimes avant>><relais><arrivee>x<victimes apres>
  helpers.assertEqual s, "e4xd5>d5c6xb7", "codage du coup etendu"
  d = Moteur.decodage_coup s
  helpers.assertTrue d, "decodage reussi"
  helpers.assertEqual d.type, "mouvement"
  helpers.assertEqual "#{d.depart[1]},#{d.depart[2]}", "4,4", "depart"
  helpers.assertEqual "#{d.arrivee[1]},#{d.arrivee[2]}", "6,6", "arrivee"
  helpers.assertEqual "#{d.relais[1]},#{d.relais[2]}", "5,5", "relais"
  helpers.assertEqual #d.victimes_avant, 1, "une victime avant"
  helpers.assertEqual "#{d.victimes_avant[1].pos[1]},#{d.victimes_avant[1].pos[2]}", "5,5"
  helpers.assertEqual d.victimes_avant[1].etage, nil, "victime avant en bloc"
  helpers.assertEqual #d.victimes, 1, "une victime apres"
  helpers.assertEqual "#{d.victimes[1].pos[1]},#{d.victimes[1].pos[2]}", "7,7"
  helpers.assertTrue j\coup_legal(d), "le coup decode est directement jouable"
  -- L'etage d'une pyramide victime porte « :k ».
  s2 = Moteur.codage_coup coup {4, 4}, {5, 5}, victimes: {pos 6, 6, 2}
  helpers.assertTrue s2\find(":2", 1, true), "un etage porte :2 (#{s2})"
  helpers.assertEqual Moteur.decodage_coup(s2).victimes[1].etage, 2, "etage decode"
  -- Les coups ANTERIEURS gardent leur codage et se decodent a l'identique.
  s3 = Moteur.codage_coup coup {4, 4}, {5, 5}
  helpers.assertEqual s3, "e4d5", "mouvement simple : codage inchange"
  d3 = Moteur.decodage_coup s3
  helpers.assertEqual #d3.victimes_avant, 0, "aucune victime avant"
  helpers.assertEqual d3.relais, nil, "aucun relais"
  helpers.assertEqual Moteur.codage_coup(Moteur.decodage_coup("e4d5")),
    Moteur.codage_coup(Moteur.decodage_coup(s3)), "decodage deterministe"

-- ==========================================================================
-- 8) sans_verification (« coups libres »).
-- ==========================================================================

push helpers.runTest "sans_verification : capture et destination arbitraires", ->
  j = partie B
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 3, 1, 1
  -- Par defaut : rien d'arbitraire n'est accepte.
  helpers.assertEqual #(j\captures_avant {4, 4}), 0, "aucune capture avant par defaut"
  helpers.assertFalse j\coup_legal(coup {4, 4}, {8, 16}, victimes: {pos 1, 1}),
    "capture arbitraire refusee par defaut"
  helpers.assertFalse j\coup_legal(coup {4, 4}, {8, 16}), "destination arbitraire refusee par defaut"
  j.sans_verification = true
  avant = j\captures_avant {4, 4}
  helpers.assertEqual #avant, 1, "toutes les pieces adverses sont capturables"
  helpers.assertTrue option(avant, 1, 1), "la piece lointaine est proposee"
  helpers.assertEqual #(j\destinations {4, 4}), 8 * 16 - 2, "toutes les cases libres sont proposees"
  helpers.assertTrue j\coup_legal(coup {4, 4}, {8, 16}, victimes: {pos 1, 1}),
    "capture arbitraire acceptee"
  helpers.assertTrue j\coup_legal(coup {4, 4}, {2, 15}), "destination arbitraire acceptee"
  helpers.assertFalse j\coup_legal(coup {4, 4}, {4, 4}), "arrivee occupee refusee"
  helpers.assertFalse j\coup_legal(coup {4, 4}, {9, 3}), "case hors plateau refusee"
  helpers.assertFalse j\coup_legal(coup {8, 16}, {2, 15}), "depart vide refuse"
  -- Le mode est conserve par exporter/importer.
  j2 = Moteur.importer j\exporter!
  helpers.assertTrue j2.sans_verification, "sans_verification conserve"
  h1, h2 = j\hachage!
  h1b, h2b = j2\hachage!
  helpers.assertEqual h1, h1b, "hachage h1 identique apres relecture"
  helpers.assertEqual h2, h2b, "hachage h2 identique apres relecture"

-- ==========================================================================
-- 9) §2.12 generation : les captures AVANT sont des coups comme les autres.
-- ==========================================================================

push helpers.runTest "§2.12 generation : coups! et coups_complets! produisent les captures avant", ->
  j = partie B
  j\placer "rond", B, 5, 4, 4
  j\placer "rond", N, 5, 5, 5
  j\placer "rond", N, 5, 7, 7
  cs = j\coups!
  ccs = j\coups_complets!
  avant = [c for c in *cs when #c.victimes_avant > 0]
  helpers.assertTrue #avant > 0, "coups! doit proposer au moins une capture avant"
  relais_ok = false
  for c in *avant
    helpers.assertTrue c.relais, "un coup avant porte toujours un relais"
    relais_ok = true if c.relais[1] == 5 and c.relais[2] == 5
    -- `ordre` doit traiter les victimes AVANT comme les autres captures (elles
    -- passent en premier, valeur comprise) : 1000 par victime + sa valeur.
    helpers.assertTrue j\ordre(c) >= 1000, "ordre() compte les victimes avant"
  helpers.assertTrue relais_ok, "le relais est la case de la victime avant (5,5)"
  -- Politique de branchement : `coups!` genere la combinaison MAXIMALE de
  -- victimes avant et, pour les captures APRES, la combinaison maximale ET le
  -- coup sans victime apres (comme pour les coups sans victime avant).
  avec_apres = [c for c in *avant when #c.victimes > 0]
  sans_apres = [c for c in *avant when #c.victimes == 0]
  helpers.assertTrue #avec_apres > 0, "la capture apres le mouvement est generee"
  helpers.assertTrue #sans_apres > 0, "le coup avant sans capture apres aussi"
  -- Chaque coup genere est legal, et aucune generation ne contient de doublon.
  for liste in *{cs, ccs}
    vus = {}
    for c in *liste
      helpers.assertTrue j\coup_legal(c), "coup genere legal (#{Moteur.codage_coup c})"
      k = Moteur.codage_coup c
      helpers.assertFalse vus[k], "aucun doublon (#{k})"
      vus[k] = true
  -- Jouer puis annuler chaque coup avant restaure EXACTEMENT l'etat (hachage
  -- Zobrist compris) : la generation ne mute pas le moteur.
  h1, h2 = j\hachage!
  etat = j\exporter!
  for c in *avant
    j\jouer c
    helpers.assertFalse j\piece(c.depart[1], c.depart[2]), "la case de depart est videe"
    for v in *c.victimes_avant
      helpers.assertFalse j\piece(v.pos[1], v.pos[2]),
        "la victime avant #{v.pos[1]},#{v.pos[2]} est retiree"
    helpers.assertTrue j\piece(c.arrivee[1], c.arrivee[2]), "la piece est arrivee"
    j\annuler!
    a1, a2 = j\hachage!
    helpers.assertEqual a1, h1, "hachage h1 restaure apres #{Moteur.codage_coup c}"
    helpers.assertEqual a2, h2, "hachage h2 restaure apres #{Moteur.codage_coup c}"
    helpers.assertEqual j\exporter!, etat, "etat restaure apres #{Moteur.codage_coup c}"

-- ==========================================================================
-- 10) §2.12 generation : la recherche sait s'en servir.
-- ==========================================================================

push helpers.runTest "§2.12 generation : la recherche joue la capture avant, seul gain materiel", ->
  j = partie B
  -- Carre blanc 4 en (4,8) ; rond noir 12 en (4,12) : 3 cases vides entre eux,
  -- donc assaut (4 x 3 = 12) DEPUIS la case actuelle. Aucune case d'arrivee du
  -- carre (reguliers a 3 cases, sauts 3+1) ne remet la victime a sa portee :
  -- la capture avant est le SEUL gain de materiel.
  j\placer "carre", B, 4, 4, 8
  j\placer "rond", N, 12, 4, 12
  j\placer "rond", N, 3, 8, 16    -- second pion noir : la partie continue
  j.nul_apres = 100
  helpers.assertEqual #(j\captures_avant {4, 8}), 1, "la victime avant est menacable sans bouger"
  for c in *j\coups!
    if #c.victimes_avant == 0
      helpers.assertEqual #c.victimes, 0,
        "aucun coup SANS capture avant ne gagne de materiel (#{Moteur.codage_coup c})"
  -- Profondeur faible. Le BRUIT est desactive : au niveau 3 il vaut +/- 60
  -- (bg_search.NIVEAUX), ce qui masque le gain de 12 points de materiel de la
  -- seule capture avant disponible ; la recherche choisissait alors un coup
  -- tranquille au hasard du bruit. Sans bruit, la comparaison de materiel
  -- (`evaluer`) tranche sans ambiguite.
  c = Recherche.meilleur_coup j, profondeur: 3, bruit: 0
  helpers.assertTrue c, "un coup doit etre trouve"
  helpers.assertEqual c.type, "mouvement"
  helpers.assertTrue #c.victimes_avant > 0,
    "la recherche doit jouer une capture avant (#{Moteur.codage_coup c})"
  helpers.assertEqual "#{c.depart[1]},#{c.depart[2]}", "4,8", "depart inchange"
  helpers.assertEqual "#{c.relais[1]},#{c.relais[2]}", "4,12", "relais sur la victime avant"
  helpers.assertEqual c.victimes_avant[1].pos[1], 4, "victime avant en colonne 4"
  helpers.assertEqual c.victimes_avant[1].pos[2], 12, "victime avant en rangee 12"
  j\jouer c
  helpers.assertEqual #j.reserve[B], 1, "la victime avant rejoint la reserve du capteur"

-- ==========================================================================
-- 11) §2.12 generation : rien d'invente dans la position initiale.
-- ==========================================================================

push helpers.runTest "§2.12 generation : aucune capture avant dans la position initiale", ->
  j = Moteur.nouveau!
  for liste in *{j\coups!, j\coups_complets!}
    for c in *liste
      helpers.assertEqual #c.victimes_avant, 0,
        "aucune victime avant au premier tour (#{Moteur.codage_coup c})"
  -- Et la generation reste celle des regles : aucun coup illegal.
  for c in *j\coups!
    helpers.assertTrue j\coup_legal(c), "coup initial legal (#{Moteur.codage_coup c})"

os.exit 1 if not helpers.report results
print "All tests passed"

-- Tests des RÈGLES de la Rithmomachie (rapides), pour ai_rithmomachia.moon.
--
-- Chaque test est construit à la main sur un plateau minimal (plateau vide +
-- quelques pièces) et nommé d'après la section de
-- docs/regles/rithmomachia-reference.md qu'il vérifie ; la phrase de la source
-- qui le justifie est citée en commentaire.
--
-- Assertions volontairement robustes : le moteur peut générer PLUSIEURS coups
-- pour une même case d'arrivée (captures facultatives, §2.11), on vérifie donc
-- « un coup avec EXACTEMENT ces victimes existe » et « aucun coup n'a de
-- victime illégale » plutôt que le nombre de coups.
helpers = require "test.helpers"
Ai = require "ai_rithmomachia"
import concat, sort from table

results = {}
push = (v) -> results[#results + 1] = v

B, N = Ai.BLANC, Ai.NOIR

-- ===================== outils =====================

-- Nombre de pièces présentes sur le plateau (les pyramides comptent pour 1).
nb_pieces = (ai) ->
  n = 0
  for y = 1, ai.rows
    for x = 1, ai.cols
      n += 1 if ai\piece x, y
  n

-- Coups (type "mouvement") de (x0,y0) vers (x1,y1).
coups_vers = (coups, x0, y0, x1, y1) ->
  [c for c in *coups when c.type == "mouvement" and
    c.depart[1] == x0 and c.depart[2] == y0 and
    c.arrivee[1] == x1 and c.arrivee[2] == y1]

-- Clé stable d'une liste de victimes : cases triées (+ indice d'étage).
-- Accepte les deux formes : {x, y, etage} (tests) et {pos: {x, y}, etage} (coup).
cle_victimes = (victimes) ->
  t = {}
  for v in *victimes
    if v.pos
      x, y, e = v.pos[1], v.pos[2], v.etage
    else
      x, y, e = v[1], v[2], v[3]
    t[#t + 1] = "#{x},#{y}" .. (e and "e#{e}" or "")
  sort t
  concat t, ";"

-- « Un coup avec EXACTEMENT ces victimes existe ». `victimes` est une liste
-- {x, y} ou {x, y, etage}. Renvoie le coup, ou nil.
coup_exact = (coups, x0, y0, x1, y1, victimes) ->
  cible = cle_victimes victimes
  for c in *coups_vers(coups, x0, y0, x1, y1)
    return c if cle_victimes(c.victimes) == cible
  nil

msg_coup = (x0, y0, x1, y1, victimes) ->
  "(#{x0},#{y0})->(#{x1},#{y1}) victimes [#{cle_victimes victimes}]"

-- Aucun coup ne doit porter de victime illégale : victime absente, victime
-- alliée, étage inexistant, ou victime sur un retour de pièce (§4).
verifier_victimes_legales = (ai, coups) ->
  for c in *coups
    if c.type == "retour"
      helpers.assertEqual #c.victimes, 0, "un retour de pièce ne capture jamais (§4)"
      continue
    p = ai\piece c.depart[1], c.depart[2]
    helpers.assertTrue p, "coup sans pièce au départ (#{c.depart[1]},#{c.depart[2]})"
    for v in *c.victimes
      q = ai\piece v.pos[1], v.pos[2]
      helpers.assertTrue q, "victime annoncée absente en #{v.pos[1]},#{v.pos[2]}"
      helpers.assertNotEqual q.couleur, p.couleur,
        "victime alliée en #{v.pos[1]},#{v.pos[2]}"
      if v.etage
        helpers.assertEqual q.forme, "pyramide", "étage annoncé sur une pièce simple"
        helpers.assertTrue q.etages[v.etage], "étage #{v.etage} inexistant"
  true

-- ===================== Lot 1 : position initiale, encerclement =====================

-- §1/§2.6 : la disposition initiale ne doit produire aucune capture au premier
-- tour (elle est la seule autorité de la référence, cf. en-tête [CSV]).
push helpers.runTest "§1 position initiale : aucun coup du premier joueur n'a de victime", ->
  ai = Ai.nouveau!
  helpers.assertEqual ai.trait, N, "les Noirs commencent (§ en-tête [CSV])"
  coups = ai\coups_complets!
  helpers.assertTrue #coups > 0, "le premier joueur doit avoir des coups"
  for c in *coups
    helpers.assertEqual #c.victimes, 0,
      "coup (#{c.depart[1]},#{c.depart[2]})->(#{c.arrivee[1]},#{c.arrivee[2]}) capture sur la position initiale"
  verifier_victimes_legales ai, coups

-- § En-tête [CSV] : la disposition initiale est LUE dans rithmomachia.csv (le
-- moteur n'en garde plus de copie en dur). Quelques cases repères suffisent à
-- détecter une lecture décalée ou une divergence : deux coins de chaque camp,
-- la pyramide blanche, et le premier rang des ronds blancs (2, 4, 6, 8 aux
-- colonnes 3 à 6 de y = 4), qui avait déjà dérivé d'une colonne (commit
-- 8a1477e).
push helpers.runTest "§1 position initiale : cases repères lues dans rithmomachia.csv", ->
  ai = Ai.nouveau!
  repere = (x, y, forme, valeur, coul) ->
    p = ai\piece x, y
    helpers.assertTrue p, "case (#{x},#{y}) vide"
    helpers.assertEqual p.forme, forme, "forme en (#{x},#{y})"
    helpers.assertEqual p.valeur, valeur, "valeur en (#{x},#{y})"
    helpers.assertEqual p.couleur, coul, "couleur en (#{x},#{y})"
  repere 1, 1, "carre", 25, B
  repere 8, 1, "carre", 289, B
  repere 1, 16, "carre", 361, N
  repere 8, 16, "carre", 49, N
  pyr = ai\piece 7, 2
  helpers.assertTrue pyr, "la pyramide du camp B (blanche pour le moteur) doit être en (7,2)"
  helpers.assertEqual pyr.forme, "pyramide", "(7,2) doit porter la pyramide du camp B"
  helpers.assertEqual #pyr.etages, 6, "la pyramide du camp B a 6 étages (91)"
  total = 0
  total += e.valeur for e in *pyr.etages
  helpers.assertEqual total, 91, "valeur totale de la pyramide du camp B"
  -- Ronds blancs du premier rang : 2, 4, 6, 8 aux colonnes 3 à 6 de y = 4.
  for i, v in ipairs {2, 4, 6, 8}
    repere 2 + i, 4, "rond", v, B

-- §5.6 : « Évalué pour les pièces adverses après chaque tour du joueur. » Sur la
-- position initiale, aucune pièce ne doit être encerclée (les pièces sont
-- serrées par leurs ALLIÉES : un encerclement par ses propres pièces n'existe
-- pas, cf. §2.6/encerclement ci-dessous).
push helpers.runTest "§1 position initiale : jouer puis annuler rend le plateau et le hachage intacts", ->
  ai = Ai.nouveau!
  n0 = nb_pieces ai
  avant = ai\exporter!
  h1, h2 = ai\hachage!
  for c in *ai\coups_complets!
    ai\jouer c
    helpers.assertEqual nb_pieces(ai), n0,
      "une pièce a disparu après (#{c.depart[1]},#{c.depart[2]})->(#{c.arrivee[1]},#{c.arrivee[2]}) (encerclement indu ?)"
    ai\annuler!
    helpers.assertEqual ai\exporter!, avant,
      "l'annulation de (#{c.depart[1]},#{c.depart[2]})->(#{c.arrivee[1]},#{c.arrivee[2]}) ne restaure pas l'état"
    a1, a2 = ai\hachage!
    helpers.assertEqual a1, h1, "hachage h1 non restauré"
    helpers.assertEqual a2, h2, "hachage h2 non restauré"

-- Le triangle 12 noir est en (7,14) dans rithmomachia.csv ; ses 4 coups (2 réguliers
-- de 2 cases, 2 sauts de cavalier) ne doivent jamais capturer au premier tour.
push helpers.runTest "§1 position initiale : le triangle 12 de (7,14) a 4 coups sans victime", ->
  ai = Ai.nouveau!
  p = ai\piece 7, 14
  helpers.assertTrue p, "le triangle 12 doit être en (7,14)"
  helpers.assertEqual p.forme, "triangle", "(7,14) doit porter un triangle"
  helpers.assertEqual p.valeur, 12, "(7,14) doit porter la valeur 12"
  attends = {{7, 12}, {6, 12}, {8, 12}, {6, 16}}
  coups = ai\coups_complets!
  for a in *attends
    helpers.assertTrue coup_exact(coups, 7, 14, a[1], a[2], {}),
      "coup manquant " .. msg_coup(7, 14, a[1], a[2], {})
  for c in *coups
    continue unless c.type == "mouvement" and c.depart[1] == 7 and c.depart[2] == 14
    helpers.assertEqual #c.victimes, 0,
      "le triangle 12 capture au premier tour vers #{c.arrivee[1]},#{c.arrivee[2]}"

-- « Une pièce bloquée par ses PROPRES alliées n'est PAS encerclée. »
push helpers.runTest "§2.6 encerclement (négatif) : bloquée par ses alliées, elle n'est pas capturée", ->
  ai = Ai.vide!
  ai\placer "rond", N, 9, 1, 1     -- rond noir au coin : une seule diagonale
  ai\placer "rond", N, 4, 2, 2     -- allié noir : la seule diagonale est bouchée
  ai\placer "carre", B, 25, 5, 5
  ai.trait = B
  verifier_victimes_legales ai, ai\coups_complets!
  c = coup_exact ai\coups_complets!, 5, 5, 5, 8, {}
  helpers.assertTrue c, "le carré blanc (5,5)->(5,8) doit exister"
  ai\jouer c
  helpers.assertTrue ai\piece(1, 1), "un rond bloqué par ses alliées ne doit pas être encerclé"
  helpers.assertTrue ai\piece(2, 2), "l'allié bloqueur ne doit pas être capturé"

-- « ... due to the placement of the capturing pieces. This can take place by an
--  edge of the board or entirely by pieces surrounding it. »
push helpers.runTest "§2.6 encerclement (positif) : bloquée par un adverse et le bord, elle est capturée", ->
  ai = Ai.vide!
  ai\placer "rond", N, 9, 1, 1     -- rond noir au coin (le bord complète)
  ai\placer "rond", B, 4, 2, 2     -- seule diagonale bouchée par un ADVERSE
  ai\placer "carre", B, 25, 5, 5
  ai.trait = B
  c = coup_exact ai\coups_complets!, 5, 5, 5, 8, {}
  helpers.assertTrue c, "le carré blanc (5,5)->(5,8) doit exister"
  ai\jouer c
  helpers.assertFalse ai\piece(1, 1), "le rond noir du coin doit être capturé par encerclement"
  helpers.assertTrue ai\piece(2, 2), "la pièce blanche bloqueuse reste sur le plateau"
  helpers.assertEqual ai\piece(2, 2).couleur, B, "la pièce blanche ne change pas de camp"

push helpers.runTest "§2.6 encerclement (positif) : entourée de toutes parts par des adverses", ->
  ai = Ai.vide!
  ai\placer "rond", N, 9, 4, 4
  for p in *{{3, 3}, {5, 3}, {3, 5}, {5, 5}}
    ai\placer "rond", B, 2, p[1], p[2]
  ai\placer "carre", B, 25, 1, 12
  ai.trait = B
  c = coup_exact ai\coups_complets!, 1, 12, 1, 15, {}
  helpers.assertTrue c, "le carré blanc (1,12)->(1,15) doit exister"
  ai\jouer c
  helpers.assertFalse ai\piece(4, 4), "le rond noir entouré doit être capturé"

-- ===================== Lot 2 : §1 mouvements =====================

-- Cases d'arrivée (régulières et irrégulières) de toutes les pièces du trait.
arrivees = (ai) ->
  res = {}
  for c in *ai\coups_complets!
    if c.type == "mouvement"
      res[#res + 1] = {c.arrivee[1], c.arrivee[2]}
  res

contient = (liste, x, y) ->
  for p in *liste
    return true if p[1] == x and p[2] == y
  false

-- « Rond : exactement 1 case en diagonale (régulier) ; pas d'irrégulier. »
push helpers.runTest "§1 rond : exactement 1 case en diagonale, rien d'autre", ->
  ai = Ai.vide!
  ai\placer "rond", B, 4, 4, 8
  ai.trait = B
  d = arrivees ai
  helpers.assertEqual #d, 4, "un rond isolé doit avoir exactement 4 coups"
  for p in *{{3, 7}, {5, 7}, {3, 9}, {5, 9}}
    helpers.assertTrue contient(d, p[1], p[2]), "diagonale manquante #{p[1]},#{p[2]}"
  helpers.assertFalse contient(d, 4, 5), "un rond ne va pas orthogonalement"
  helpers.assertFalse contient(d, 6, 10), "un rond n'a pas de saut irrégulier"

-- « Triangle : exactement 2 cases orthogonales ; irrégulier = saut de cavalier
--  (2+1). »
push helpers.runTest "§1 triangle : 2 cases orthogonales + 8 sauts de cavalier", ->
  ai = Ai.vide!
  ai\placer "triangle", B, 9, 4, 8
  ai.trait = B
  d = arrivees ai
  reg = {{4, 6}, {4, 10}, {2, 8}, {6, 8}}
  irr = {{3, 6}, {5, 6}, {3, 10}, {5, 10}, {2, 7}, {6, 7}, {2, 9}, {6, 9}}
  for p in *reg
    helpers.assertTrue contient(d, p[1], p[2]), "régulier manquant #{p[1]},#{p[2]}"
  for p in *irr
    helpers.assertTrue contient(d, p[1], p[2]), "saut de cavalier manquant #{p[1]},#{p[2]}"
  helpers.assertEqual #d, 12, "12 coups attendus (4 réguliers + 8 sauts)"
  helpers.assertFalse contient(d, 4, 5), "le triangle ne va pas à 3 cases"

-- « Carré : exactement 3 cases orthogonales ; irrégulier = 3+1. »
push helpers.runTest "§1 carré : 3 cases orthogonales + 8 sauts de chameau", ->
  ai = Ai.vide!
  ai\placer "carre", B, 25, 4, 8
  ai.trait = B
  d = arrivees ai
  reg = {{4, 5}, {4, 11}, {1, 8}, {7, 8}}
  irr = {{3, 5}, {5, 5}, {3, 11}, {5, 11}, {1, 7}, {7, 7}, {1, 9}, {7, 9}}
  for p in *reg
    helpers.assertTrue contient(d, p[1], p[2]), "régulier manquant #{p[1]},#{p[2]}"
  for p in *irr
    helpers.assertTrue contient(d, p[1], p[2]), "saut de chameau manquant #{p[1]},#{p[2]}"
  helpers.assertEqual #d, 12, "12 coups attendus (4 réguliers + 8 sauts)"
  helpers.assertFalse contient(d, 4, 9), "le carré ne glisse pas de 1 case"

-- « Mouvement irrégulier = régulier + un décalage perpendiculaire ; il peut
--  sauter. » Les cases traversées par le saut ne comptent pas.
push helpers.runTest "§1 mouvement irrégulier : il saute par-dessus les pièces", ->
  ai = Ai.vide!
  ai\placer "triangle", B, 5, 4, 8
  ai\placer "rond", B, 2, 3, 7
  ai\placer "rond", B, 3, 4, 7
  ai.trait = B
  d = arrivees ai
  helpers.assertTrue contient(d, 3, 6), "le saut de cavalier doit passer par-dessus les pièces"
  ai2 = Ai.vide!
  ai2\placer "carre", B, 5, 4, 8
  ai2\placer "rond", B, 2, 3, 7
  ai2.trait = B
  helpers.assertTrue contient(arrivees(ai2), 3, 5),
    "le saut 3+1 du carré doit passer par-dessus une pièce voisine"

-- « Mouvement régulier = en ligne droite, sans sauter. »
push helpers.runTest "§1 mouvement régulier : il ne saute pas une case occupée", ->
  ai = Ai.vide!
  ai\placer "carre", B, 25, 4, 8
  ai\placer "rond", B, 2, 4, 6     -- alliée sur le chemin (4,8)->(4,5)
  ai.trait = B
  d = arrivees ai
  helpers.assertFalse contient(d, 4, 5), "le glissement de 3 cases doit être bloqué"
  helpers.assertTrue contient(d, 4, 11), "l'autre glissement de 3 cases reste libre"
  ai2 = Ai.vide!
  ai2\placer "carre", B, 25, 4, 8
  ai2\placer "rond", N, 2, 4, 6    -- adverse sur le chemin : bloque aussi
  ai2.trait = B
  helpers.assertFalse contient(arrivees(ai2), 4, 5),
    "une pièce adverse intermédiaire bloque le glissement"

-- « DÉCISION : une case d'arrivée doit être libre. »
push helpers.runTest "§1 arrivée occupée : interdite, alliée comme adverse", ->
  ai = Ai.vide!
  ai\placer "rond", B, 4, 4, 8
  ai\placer "rond", B, 5, 3, 7     -- alliée
  ai\placer "rond", N, 5, 5, 9     -- adverse
  ai.trait = B
  coups = ai\coups_complets!
  helpers.assertFalse #coups_vers(coups, 4, 8, 3, 7) > 0,
    "on ne peut pas atterrir sur une pièce alliée"
  helpers.assertFalse #coups_vers(coups, 4, 8, 5, 9) > 0,
    "on ne peut pas atterrir sur une pièce adverse (la capture est à distance)"
  verifier_victimes_legales ai, coups

-- « Mouvement irrégulier ... ne capture jamais (il sert à fuir). »
push helpers.runTest "§1 mouvement irrégulier : jamais de victime, même à portée de capture", ->
  ai = Ai.vide!
  ai\placer "triangle", B, 5, 4, 8
  ai\placer "rond", N, 5, 5, 4     -- à portée régulière (2 orthogonales) de (5,6)
  ai.trait = B
  c = coup_exact ai\coups_complets!, 4, 8, 5, 6, {}
  helpers.assertTrue c, "le saut de cavalier (4,8)->(5,6) doit exister, sans victime"
  verifier_victimes_legales ai, ai\coups_complets!

-- « Pyramide : se déplace et capture comme un carré, un triangle ou un rond
--  (union des mouvements de ses étages restants). »
push helpers.runTest "§1 pyramide : union des mouvements de ses étages", ->
  ai = Ai.vide!
  ai\placer_pyramide B, 4, 8, {{forme: "rond", valeur: 4}, {forme: "carre", valeur: 9}}
  ai.trait = B
  d = arrivees ai
  for p in *{{3, 7}, {5, 7}, {3, 9}, {5, 9}}       -- étage rond
    helpers.assertTrue contient(d, p[1], p[2]), "rond manquant #{p[1]},#{p[2]}"
  for p in *{{4, 5}, {4, 11}, {1, 8}, {7, 8}}     -- étage carré
    helpers.assertTrue contient(d, p[1], p[2]), "carré manquant #{p[1]},#{p[2]}"
  helpers.assertTrue contient(d, 3, 5), "saut de chameau manquant (3,5)"
  helpers.assertEqual #d, 16, "16 coups attendus (8 réguliers + 8 sauts)"

-- ===================== Lot 3 : §2.1 à §2.5 captures =====================

-- « Rencontre (§5.1) : après le mouvement, P est à un mouvement régulier de V
--  et valeur(P) == valeur(V). »
push helpers.runTest "§2.1 rencontre : valeurs égales à portée régulière exacte", ->
  ai = Ai.vide!
  ai\placer "rond", B, 5, 3, 3
  ai\placer "rond", N, 5, 5, 5
  ai.trait = B
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  helpers.assertTrue coup_exact(coups, 3, 3, 4, 4, {{5, 5}}),
    "rencontre 5/5 manquante : " .. msg_coup(3, 3, 4, 4, {{5, 5}})
  -- Contrôle : le même coup SANS capture existe aussi (§2.11 captures
  -- facultatives) et reste légal.
  helpers.assertTrue coup_exact(coups, 3, 3, 4, 4, {}),
    "le coup sans capture doit aussi être généré"

push helpers.runTest "§2.1 rencontre (négatif) : hors de la portée régulière exacte", ->
  ai = Ai.vide!
  ai\placer "rond", B, 5, 3, 3
  ai\placer "rond", N, 5, 7, 7     -- 2 diagonales : hors portée d'un rond
  ai.trait = B
  c = coup_exact ai\coups_complets!, 3, 3, 4, 4, {}
  helpers.assertTrue c, "le coup (3,3)->(4,4) doit exister"
  helpers.assertFalse coup_exact(ai\coups_complets!, 3, 3, 4, 4, {{7, 7}}),
    "un rond ne capture pas à 2 cases en diagonale"
  ai2 = Ai.vide!
  ai2\placer "triangle", B, 5, 4, 8
  ai2\placer "triangle", N, 5, 5, 8   -- 1 case : pas la portée exacte (2)
  ai2.trait = B
  helpers.assertFalse coup_exact(ai2\coups_complets!, 4, 8, 6, 8, {{5, 8}}),
    "un triangle capture à 2 cases orthogonalement, pas à 1"

-- « Embûche (§5.2) : deux pièces alliées P1, P2 (dont celle qui vient de
--  bouger) sont chacune à un mouvement régulier de V, et valeur(V) = P1+P2,
--  |P1-P2|, P1*P2 ou P1/P2 (ou P2/P1, quotient entier). »
embuche = (v1, v2) ->
  ai = Ai.vide!
  ai\placer "rond", B, v1, 2, 2
  ai\placer "rond", B, v2, 5, 5
  ai\placer "rond", N, 12, 4, 4
  ai.trait = B
  ai

push helpers.runTest "§2.2 embûche : somme 8 + 4 = 12", ->
  ai = embuche 8, 4
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  helpers.assertTrue coup_exact(coups, 2, 2, 3, 3, {{4, 4}}), "embûche 8+4=12 manquante"

push helpers.runTest "§2.2 embûche : différence 20 - 8 = 12", ->
  coups = (embuche 20, 8)\coups_complets!
  helpers.assertTrue coup_exact(coups, 2, 2, 3, 3, {{4, 4}}), "embûche |20-8|=12 manquante"

push helpers.runTest "§2.2 embûche : produit 3 * 4 = 12", ->
  coups = (embuche 3, 4)\coups_complets!
  helpers.assertTrue coup_exact(coups, 2, 2, 3, 3, {{4, 4}}), "embûche 3*4=12 manquante"

push helpers.runTest "§2.2 embûche : quotient 24 / 2 = 12", ->
  coups = (embuche 24, 2)\coups_complets!
  helpers.assertTrue coup_exact(coups, 2, 2, 3, 3, {{4, 4}}), "embûche 24/2=12 manquante"

-- Négatif : l'alliée P2 n'est PAS à un mouvement régulier de V (son chemin est
-- bouché par une alliée), donc l'embûche 8+4=12 ne s'applique pas.
push helpers.runTest "§2.2 embûche (négatif) : alliée dont le chemin est bouché", ->
  -- Contrôle positif d'abord : même position SANS le bloqueur -> capture.
  ai = Ai.vide!
  ai\placer "carre", B, 8, 1, 5
  ai\placer "carre", B, 4, 4, 11
  ai\placer "carre", N, 12, 4, 8
  ai.trait = B
  helpers.assertTrue coup_exact(ai\coups_complets!, 1, 5, 4, 5, {{4, 8}}),
    "contrôle : embûche 8+4=12 doit capturer quand le chemin est libre"
  -- Même position, avec une alliée en (4,10) qui bouche le chemin de P2.
  ai2 = Ai.vide!
  ai2\placer "carre", B, 8, 1, 5
  ai2\placer "carre", B, 4, 4, 11
  ai2\placer "carre", B, 2, 4, 10     -- bloque (4,11) -> (4,8)
  ai2\placer "carre", N, 12, 4, 8
  ai2.trait = B
  coups = ai2\coups_complets!
  verifier_victimes_legales ai2, coups
  helpers.assertTrue coup_exact(coups, 1, 5, 4, 5, {}),
    "le coup (1,5)->(4,5) doit exister, sans capture"
  helpers.assertFalse coup_exact(coups, 1, 5, 4, 5, {{4, 8}}),
    "P2 n'est plus à un mouvement régulier de V : pas d'embûche"

-- « Assaut (§5.3) : P et V sont alignées ..., d = nombre de cases vides entre
--  elles (d >= 1, toutes vides) ; capture si valeur(P)*d == valeur(V) ou
--  valeur(V)*d == valeur(P). Seuls produit et quotient. »
push helpers.runTest "§2.3 assaut : sur une ligne, 24 = 12 × 2 cases vides", ->
  ai = Ai.vide!
  ai\placer "carre", B, 24, 1, 4
  ai\placer "carre", N, 12, 1, 10
  ai.trait = B
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  helpers.assertTrue coup_exact(coups, 1, 4, 1, 7, {{1, 10}}),
    "assaut en ligne manquant : " .. msg_coup(1, 4, 1, 7, {{1, 10}})

push helpers.runTest "§2.3 assaut : en diagonale, 36 = 12 × 3 cases vides", ->
  ai = Ai.vide!
  ai\placer "rond", B, 36, 4, 4
  ai\placer "rond", N, 12, 1, 1
  ai.trait = B
  coups = ai\coups_complets!
  helpers.assertTrue coup_exact(coups, 4, 4, 5, 5, {{1, 1}}),
    "assaut diagonal 36=12*3 manquant"

push helpers.runTest "§2.3 assaut (négatif) : une case intermédiaire occupée annule", ->
  ai = Ai.vide!
  ai\placer "rond", B, 36, 4, 4
  ai\placer "rond", N, 12, 1, 1
  ai\placer "rond", B, 7, 3, 3     -- occupe une case entre (4,4) et (1,1)
  ai.trait = B
  helpers.assertFalse coup_exact(ai\coups_complets!, 4, 4, 5, 5, {{1, 1}}),
    "l'assaut exige que toutes les cases intermédiaires soient vides"

push helpers.runTest "§2.3 assaut (négatif) : pièces non alignées", ->
  ai = Ai.vide!
  ai\placer "rond", B, 36, 4, 4
  ai\placer "rond", N, 12, 2, 1     -- non alignée avec (5,5)
  ai.trait = B
  helpers.assertFalse coup_exact(ai\coups_complets!, 4, 4, 5, 5, {{2, 1}}),
    "un assaut exige un alignement (ligne, colonne ou diagonale)"

-- « Puissance / racine (§5.4) : ... capture si valeur(P)^d == valeur(V) ou
--  valeur(V)^d == valeur(P). DÉCISION : la valeur 1 est exclue. »
push helpers.runTest "§2.4 puissance : 4² = 16 à 2 cases vides", ->
  ai = Ai.vide!
  ai\placer "carre", B, 4, 1, 4
  ai\placer "carre", N, 16, 1, 10
  ai.trait = B
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  helpers.assertTrue coup_exact(coups, 1, 4, 1, 7, {{1, 10}}),
    "puissance 4^2=16 manquante"

push helpers.runTest "§2.4 puissance (négatif) : la valeur 1 n'est jamais une base", ->
  ai = Ai.vide!
  ai\placer "carre", B, 1, 1, 3
  ai\placer "carre", N, 1, 1, 10
  ai.trait = B
  helpers.assertFalse coup_exact(ai\coups_complets!, 1, 3, 1, 6, {{1, 10}}),
    "1^d == 1 est vrai pour tout d, exclu de la puissance (§2.4 DÉCISION)"

-- « Progression (§5.5) : deux pièces alliées P1, P2, chacune à un mouvement
--  régulier de V, et les trois valeurs forment, dans un ordre quelconque, une
--  progression arithmétique, géométrique ou harmonique. »
progression = (v1, v2, vv) ->
  ai = Ai.vide!
  ai\placer "rond", B, v1, 2, 2
  ai\placer "rond", B, v2, 5, 5
  ai\placer "rond", N, vv, 4, 4
  ai.trait = B
  ai

push helpers.runTest "§2.5 progression arithmétique : 2, 5, 8", ->
  ai = progression 2, 8, 5
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  helpers.assertTrue coup_exact(coups, 2, 2, 3, 3, {{4, 4}}),
    "progression arithmétique 2,5,8 manquante"

push helpers.runTest "§2.5 progression géométrique : 2, 4, 8", ->
  coups = (progression 2, 8, 4)\coups_complets!
  helpers.assertTrue coup_exact(coups, 2, 2, 3, 3, {{4, 4}}),
    "progression géométrique 2,4,8 manquante"

push helpers.runTest "§2.5 progression harmonique : 3, 4, 6", ->
  coups = (progression 3, 6, 4)\coups_complets!
  helpers.assertTrue coup_exact(coups, 2, 2, 3, 3, {{4, 4}}),
    "progression harmonique 3,4,6 manquante"

push helpers.runTest "§2.5 progression (négatif) : 2, 5, 9 n'est d'aucun des trois types", ->
  coups = (progression 2, 9, 5)\coups_complets!
  helpers.assertFalse coup_exact(coups, 2, 2, 3, 3, {{4, 4}}),
    "2,5,9 ne forme ni progression arithmétique, ni géométrique, ni harmonique"

-- ===================== Lot 4 : §2.9 pyramide victime, §4 retour, annulation =====================

-- « Pyramide victime [MD §4] : capturée en bloc (valeur = somme de ses étages
--  restants) ou étage par étage (la valeur de l'étage est utilisée, l'étage
--  est retiré). »
push helpers.runTest "§2.9 pyramide victime : capture en bloc, valeur = somme des étages", ->
  ai = Ai.vide!
  ai\placer "rond", B, 52, 3, 3                                -- 16 + 36
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = B
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  c = coup_exact coups, 3, 3, 4, 4, {{5, 5}}                     -- 52 = 16+36
  helpers.assertTrue c, "la capture en bloc 52 manque"
  ai\jouer c
  helpers.assertFalse ai\piece(5, 5), "la capture en bloc retire la pyramide entière"
  helpers.assertEqual #ai.reserve[B], 1, "la pyramide en bloc rejoint la réserve comme une pièce"

push helpers.runTest "§2.9 pyramide victime : capture par étage, valeur de l'étage", ->
  ai = Ai.vide!
  ai\placer "rond", B, 16, 3, 3
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = B
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  c = coup_exact coups, 3, 3, 4, 4, {{5, 5, 1}}                   -- étage 1 = 16
  helpers.assertTrue c, "la capture de l'étage 16 manque"
  ai\jouer c
  p = ai\piece 5, 5
  helpers.assertTrue p, "la pyramide doit subsister après la perte d'un étage"
  helpers.assertEqual p.forme, "pyramide", "la pièce reste une pyramide"
  helpers.assertEqual #p.etages, 1, "un seul étage doit rester"
  helpers.assertEqual p.etages[1].valeur, 36, "c'est l'étage 36 qui reste"
  helpers.assertEqual ai.reserve[B][1].valeur, 16, "l'étage capturé rejoint la réserve"

-- « Un joueur peut, à la place d'un mouvement, prendre une pièce qu'il a
--  capturée (de sa réserve), la retourner à sa couleur et la poser sur
--  n'importe quelle case libre de sa moitié de plateau (y de 1 à 8 pour les
--  Blancs, 9 à 16 pour les Noirs). »
push helpers.runTest "§4 retour de pièce : posée dans sa moitié propre, sans capture", ->
  ai = Ai.vide!
  ai\donner_reserve B, "rond", 5
  ai\placer "rond", N, 5, 4, 5       -- voisin diagonal de la case de retour
  ai.trait = B
  coups = ai\coups_complets!
  verifier_victimes_legales ai, coups
  for c in *coups
    continue unless c.type == "retour"
    helpers.assertTrue c.arrivee[2] <= 8, "un retour blanc doit rester dans y <= 8"
    helpers.assertEqual #c.victimes, 0, "un retour ne capture jamais"
    helpers.assertTrue not ai\piece(c.arrivee[1], c.arrivee[2]),
      "un retour doit viser une case libre"
  c = nil
  for x in *coups
    if x.type == "retour" and x.arrivee[1] == 3 and x.arrivee[2] == 4
      c = x
  helpers.assertTrue c, "le retour en (3,4) doit être proposé"
  ai\jouer c
  p = ai\piece 3, 4
  helpers.assertTrue p, "la pièce retournée doit être posée"
  helpers.assertEqual p.couleur, B, "la pièce retournée prend la couleur du joueur"
  helpers.assertEqual p.valeur, 5, "la valeur de la pièce est conservée"
  helpers.assertTrue ai\piece(4, 5), "le retour ne capture jamais la pièce voisine"
  helpers.assertEqual #ai.reserve[B], 0, "la réserve est débitée par le retour"

-- Rejouer un journal reconstruit les retours avec `decodage_coup`, qui crée une
-- NOUVELLE table pour la pièce de réserve : l'égalité par identité échoue. Il
-- faut retrouver la vraie pièce par sa clé et la SUBSTITUER dans le coup, sinon
-- `jouer`/_reserve_retirer ne débite pas la réserve (§4).
push helpers.runTest "§4 retour décodé : coup_legal substitue la vraie pièce de réserve", ->
  ai = Ai.vide!
  ai\donner_reserve N, "rond", 3
  ai\donner_reserve N, "rond", 5
  ai.trait = N
  c = Ai.decodage_coup "+e10=2R5"
  helpers.assertTrue c, "le codage de retour se décode"
  helpers.assertNotEqual c.choix.entry, ai.reserve[N][2], "la pièce décodée est une copie"
  helpers.assertTrue ai\coup_legal(c), "le retour décodé est accepté"
  helpers.assertEqual c.choix.entry, ai.reserve[N][2], "substitution par la vraie pièce de réserve"
  avant = #ai.reserve[N]
  ai\jouer c
  helpers.assertEqual #ai.reserve[N], avant - 1, "la réserve est débitée par le retour"
  helpers.assertEqual ai.reserve[N][1].valeur, 3, "c'est bien le rond 5 qui a été retiré"
  p = ai\piece 4, 10
  helpers.assertTrue p, "la pièce est posée en (4,10)"
  helpers.assertEqual p.valeur, 5, "avec sa valeur"
  helpers.assertEqual p.couleur, N, "et la couleur du joueur"

-- « Le retour ne peut provoquer aucune capture (même si la pièce posée est en
--  position de capturer au tour suivant). »
push helpers.runTest "§4 retour de pièce : aucune capture, encerclement compris", ->
  ai = Ai.vide!
  ai\donner_reserve B, "rond", 2
  ai\placer "rond", N, 9, 4, 4
  for p in *{{3, 3}, {5, 3}, {3, 5}}       -- trois des quatre diagonales
    ai\placer "rond", B, 4, p[1], p[2]
  ai.trait = B
  c = nil
  for x in *ai\coups_complets!
    if x.type == "retour" and x.arrivee[1] == 5 and x.arrivee[2] == 5
      c = x
  helpers.assertTrue c, "le retour en (5,5) doit être proposé"
  ai\jouer c
  helpers.assertTrue ai\piece(4, 4),
    "un retour ne capture jamais, même s'il ferme un encerclement (§4)"

-- « Une pièce capturée est retirée du plateau (§5) et rejoint la réserve du
--  capteur » : l'annulation doit tout remettre en place.
push helpers.runTest "§4 annulation : après une capture, l'état est restauré à l'identique", ->
  ai = Ai.vide!
  ai\placer "rond", B, 5, 3, 3
  ai\placer "rond", N, 5, 5, 5
  ai.trait = B
  avant = ai\exporter!
  h1, h2 = ai\hachage!
  n0 = nb_pieces ai
  c = coup_exact ai\coups_complets!, 3, 3, 4, 4, {{5, 5}}
  helpers.assertTrue c, "la rencontre (3,3)->(4,4) doit exister"
  ai\jouer c
  helpers.assertEqual nb_pieces(ai), n0 - 1, "la victime doit être retirée du plateau"
  helpers.assertEqual #ai.reserve[B], 1, "la victime doit rejoindre la réserve"
  ai\annuler!
  helpers.assertEqual nb_pieces(ai), n0, "l'annulation doit remettre la victime sur le plateau"
  helpers.assertTrue ai\piece(5, 5), "la victime doit revenir à sa case"
  helpers.assertEqual ai\piece(5, 5).couleur, N, "la victime doit retrouver sa couleur"
  helpers.assertTrue ai\piece(3, 3), "la pièce jouée doit revenir à son départ"
  helpers.assertFalse ai\piece(4, 4), "la case d'arrivée doit être vidée"
  helpers.assertEqual #ai.reserve[B], 0, "la réserve doit être vidée"
  helpers.assertEqual ai\exporter!, avant, "l'état complet doit être restauré"
  a1, a2 = ai\hachage!
  helpers.assertEqual a1, h1, "hachage h1 non restauré"
  helpers.assertEqual a2, h2, "hachage h2 non restauré"

os.exit 1 if not helpers.report results
print "All tests passed"

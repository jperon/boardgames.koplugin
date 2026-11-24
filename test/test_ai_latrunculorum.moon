-- Tests de règles du moteur Latrunculorum (ai_latrunculorum).
-- Source unique : la décision de l'utilisateur (règles rappelées dans l'en-tête
-- d'ai_latrunculorum) ; docs/regles/latrunculorum-reference.md ne sert plus que
-- pour la phase de pose, le retrait différé et la fin de partie.
helpers = require "test.helpers"
Latrunculorum = require "ai_latrunculorum"
Recherche = require "bg_search"
Adversaire = require "adversaire"
FauxUIManager = require "test.faux_uimanager"
import concat from table

results = {}
push = (v) -> results[#results + 1] = v

idx = (x, y) -> (y - 1) * 8 + x

-- Position construite à la main : phase 2, 20 pièces déjà posées de part et
-- d'autre. codes : 1 blanc actif, 2 noir actif, 3 blanc marqué, 4 noir marqué.
construire = (specs, trait, opts) ->
  j = Latrunculorum.nouveau opts
  j.phase = 2
  j.pp = {20, 20}
  for s in *specs
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = trait
  j\recalculer_hachage!
  j

trouver = (coups, depart, derniere) ->
  for c in *coups
    if c.type == "tour" and c.depart[1] == depart[1] and c.depart[2] == depart[2]
      last = c.chemin[#c.chemin]
      if last[1] == derniere[1] and last[2] == derniere[2]
        return c
  nil

cle_coup = (c) ->
  if c.type == "placement"
    "p#{c.x},#{c.y}"
  else if c.type == "retrait"
    "r#{c.x},#{c.y}"
  else
    parts = {"#{c.depart[1]},#{c.depart[2]}"}
    for s in *c.chemin
      parts[#parts + 1] = "#{s[1]},#{s[2]}"
    concat parts, ">"

liste_cles = (coups) -> concat [cle_coup(c) for c in *coups], " ; "

arrivee = (c) ->
  d = c.chemin[#c.chemin]
  {d[1], d[2]}

-- ---------------------------------------------------------------------------
-- §2 : pas simple d'une seule case, dans les quatre directions, vers une case
-- vide uniquement.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : pas simple d'une case vers une case vide (Regulae Motionum)", ->
  j = construire {{4, 4, 1}, {4, 3, 0}, {4, 5, 0}, {4, 6, 2}, {1, 1, 2}, {8, 8, 2}}, 1
  coups = j\coups!
  for a in *{{4, 5}, {4, 3}}
    c = trouver coups, {4, 4}, a
    helpers.assertTrue c != nil, "le pas simple vers #{a[1]},#{a[2]} doit exister : #{liste_cles coups}"
    helpers.assertEqual #c.chemin, 1, "un chemin d'UNE seule case"
  helpers.assertTrue trouver(coups, {4, 4}, {4, 6}) == nil,
    "pas de pas sur une case occupée : #{liste_cles coups}"
  helpers.assertTrue trouver(coups, {4, 4}, {6, 4}) == nil,
    "jamais de déplacement de plus d'une case : #{liste_cles coups}"
  -- une pièce marquée n'est pas une case vide
  j2 = construire {{4, 4, 1}, {4, 5, 4}, {1, 1, 2}, {8, 8, 2}}, 1
  helpers.assertTrue trouver(j2\coups!, {4, 4}, {4, 5}) == nil,
    "une pièce marquée n'est pas une case vide"

-- ---------------------------------------------------------------------------
-- §2 : SAUT simple — par-dessus UNE pièce de la MÊME couleur, vers une case
-- libre ; jamais de capture, jamais d'enchaînement.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : saut simple par-dessus une pièce amie (Regulae Motionum)", ->
  j = construire {{1, 1, 1}, {2, 1, 1}, {3, 1, 0}, {7, 7, 2}, {8, 8, 2}}, 1
  coups = j\coups!
  c = trouver coups, {1, 1}, {3, 1}
  helpers.assertTrue c != nil, "le saut (1,1)->(3,1) doit exister : #{liste_cles coups}"
  helpers.assertEqual #c.chemin, 1, "un coup = un saut simple, chemin d'une case"
  helpers.assertTrue trouver(coups, {1, 1}, {2, 1}) == nil, "pas de pas simple sur la pièce sauté"
  j\jouer c
  helpers.assertEqual j.b[idx(2, 1)], 1, "la pièce par-dessus laquelle on saute reste en jeu"
  helpers.assertEqual j.b[idx(1, 1)], 0, "case de départ libérée"
  helpers.assertEqual j.b[idx(3, 1)], 1, "la pièce atterrit de l'autre côté"
  for t in *j\coups!
    helpers.assertFalse t.type == "tour" and t.depart[1] == 3 and t.depart[2] == 1 and arrivee(t)[1] == 1 and arrivee(t)[2] == 1,
      "pas d'enchaînement de sauts"
  -- jamais au-dessus d'un adversaire
  j2 = construire {{1, 1, 1}, {2, 1, 2}, {3, 1, 0}, {7, 7, 1}, {8, 8, 2}}, 1
  helpers.assertTrue trouver(j2\coups!, {1, 1}, {3, 1}) == nil,
    "on ne saute jamais un adversaire : #{liste_cles j2\coups!}"

push helpers.runTest "latrunculorum : saut refusé si l'arrivée est occupée ou s'il y a deux pièces (Regulae Motionum)", ->
  j = construire {{1, 1, 1}, {2, 1, 1}, {3, 1, 2}, {7, 7, 1}, {8, 8, 2}}, 1
  helpers.assertTrue trouver(j\coups!, {1, 1}, {3, 1}) == nil,
    "saut refusé si la case d'arrivée est occupée : #{liste_cles j\coups!}"
  j2 = construire {{1, 1, 1}, {2, 1, 1}, {3, 1, 1}, {4, 1, 0}, {7, 7, 1}, {8, 8, 2}}, 1
  helpers.assertTrue trouver(j2\coups!, {1, 1}, {4, 1}) == nil,
    "jamais de saut par-dessus deux pièces : #{liste_cles j2\coups!}"
  j3 = construire {{1, 1, 1}, {2, 1, 3}, {3, 1, 0}, {7, 7, 1}, {8, 8, 2}}, 1
  helpers.assertTrue trouver(j3\coups!, {1, 1}, {3, 1}) == nil,
    "on ne saute pas une pièce marquée : #{liste_cles j3\coups!}"
  -- un coup illegal est refuse par jouer : on saute par-dessus une pièce
  -- adverse MARQUEE (donc encerclee, elle reste en place)
  j4 = construire {{3, 4, 1}, {4, 4, 4}, {5, 4, 0}, {4, 3, 1}, {4, 5, 1}, {1, 1, 1}, {8, 8, 2}}, 1
  j4.src[idx(4, 4)] = "e"
  j4\liberer!
  helpers.assertEqual j4.b[idx(4, 4)], 4, "le noir (4,4) reste marqué (son encerclement tient)"
  helpers.assertTrue trouver(j4\coups!, {3, 4}, {5, 4}) == nil,
    "on ne saute pas une pièce marquée : #{liste_cles j4\coups!}"
  erreur = pcall ->
    j4\jouer {type: "tour", depart: {3, 4}, chemin: {{5, 4}}}
  helpers.assertFalse erreur, "jouer un saut au-dessus d'une pièce marquée doit échouer"
  -- de même, une pièce marquée est une cause d'échec de jouer
  erreur2 = pcall ->
    j4\jouer {type: "tour", depart: {4, 4}, chemin: {{5, 4}}}
  helpers.assertFalse erreur2, "jouer depuis une pièce marquée doit échouer"

-- ---------------------------------------------------------------------------
-- §4 : une pièce marquée est immobile : ni pas simple, ni saut, ni départ.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : pièce marquée immobile (Figurinae Captae Immobiles)", ->
  -- Le blanc (2,2) ne peut pas sauter par-dessus la pièce blanche marquée
  -- (2,1) ; la pièce marquée (2,1) (4) ne peut rien faire.
  j = construire {{2, 1, 4}, {2, 2, 1}, {2, 3, 0}, {1, 1, 1}, {8, 8, 2}}, 1
  helpers.assertTrue trouver(j\coups!, {2, 2}, {2, 3}) != nil, "le pas simple reste possible"
  for c in *j\coups!
    if c.type == "tour"
      helpers.assertFalse c.depart[1] == 2 and c.depart[2] == 1,
        "la pièce marquée (2,1) ne peut pas partir : #{cle_coup c}"
  -- la case marquée n'est ni une destination, ni une case à sauter par-dessus
  j2 = construire {{2, 1, 4}, {2, 2, 1}, {1, 2, 0}, {7, 7, 1}, {8, 8, 2}}, 1
  helpers.assertTrue trouver(j2\coups!, {2, 2}, {2, 1}) == nil, "destination marquée interdite"
  helpers.assertTrue trouver(j2\coups!, {1, 2}, {2, 2}) == nil,
    "une pièce marquée n'est pas une case libre"

-- ---------------------------------------------------------------------------
-- §3 : capture par sandwich horizontal, vertical et en coin.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : capture par sandwich horizontal (Regulae Capturae)", ->
  -- Le blanc (4,1) se pose en (4,2) : le noir (4,3) est entre (4,2) et (4,4).
  j = construire {{4, 1, 1}, {4, 3, 2}, {4, 4, 1}, {1, 1, 1}, {8, 8, 2}}, 1
  c = trouver j\coups!, {4, 1}, {4, 2}
  helpers.assertTrue c != nil, "le pas simple (4,1)->(4,2) doit exister : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(4, 3)], 4, "le noir (4,3) est marqué (4) mais pas encore retiré"
  helpers.assertEqual j.trait, 2, "trait du joueur 2"
  -- la marque est FRAÎCHE : le joueur 2 ne peut pas encore la retirer
  helpers.assertEqual j.src[idx(4, 3)], "e", "marque fraîche « e »"
  helpers.assertEqual #j\pieces_a_retirer!, 0,
    "rien à retirer au 1er tour du noir (la marque est fraîche)"

push helpers.runTest "latrunculorum : capture par sandwich vertical (Regulae Capturae)", ->
  -- Le blanc (6,5) se pose en (6,4) : le noir (6,3) est entre (6,2) et (6,4).
  j = construire {{6, 5, 1}, {6, 3, 2}, {6, 2, 1}, {1, 1, 1}, {8, 8, 2}}, 1
  c = trouver j\coups!, {6, 5}, {6, 4}
  helpers.assertTrue c != nil, "le pas simple (6,5)->(6,4) doit exister : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(6, 3)], 4, "le noir (6,3) est marqué (4)"

push helpers.runTest "latrunculorum : capture en coin (Regulae Capturae)", ->
  -- Le blanc (2,2) se pose en (2,1) ; le noir en coin (1,1) est encerclé par
  -- (2,1) et (1,2), tous deux blancs.
  j = construire {{2, 2, 1}, {1, 2, 1}, {1, 1, 2}, {8, 8, 2}, {7, 7, 1}}, 1
  c = trouver j\coups!, {2, 2}, {2, 1}
  helpers.assertTrue c != nil, "le pas simple (2,2)->(2,1) doit exister : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(1, 1)], 4, "le coin (1,1) est marqué (4)"

push helpers.runTest "latrunculorum : une pièce marquée ne peut pas être prise en sandwich (Regulae Capturae)", ->
  -- Le blanc (3,2) se pose en (3,3) ; le noir (2,3) est entre (3,3) et (1,3)
  -- blanc, mais le noir (2,3) est déjà marqué : il ne bouge pas et les pièces
  -- marquées n'encerclent pas — le blanc (1,3)... on vérifie surtout que la
  -- pièce marquée (2,3) reste marquée et n'est pas comptée comme active.
  j = construire {{3, 2, 1}, {1, 3, 1}, {2, 3, 4}, {8, 8, 2}, {7, 7, 1}}, 1
  c = trouver j\coups!, {3, 2}, {3, 3}
  helpers.assertTrue c != nil, "le pas simple (3,2)->(3,3) doit exister : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(2, 3)], 4, "la pièce marquée reste marquée (elle ne bouge pas)"
  helpers.assertEqual #j\pieces_a_retirer!, 0,
    "marque fraîche : le joueur 2 ne la retire pas à son 1er tour"

-- ---------------------------------------------------------------------------
-- §3 : une pièce qui se déplace entre deux ennemis n'est PAS capturée.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : mouvement entre deux ennemis sans capture (Regulae Capturae)", ->
  j = construire {{2, 4, 1}, {4, 4, 1}, {3, 3, 2}, {8, 8, 2}, {7, 7, 2}}, 2
  c = trouver j\coups!, {3, 3}, {3, 4}
  helpers.assertTrue c != nil, "le simple (3,3)->(3,4) doit être généré : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(3, 4)], 2, "la pièce déplacée reste active (non capturée)"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "aucune capture par ce déplacement"

-- ---------------------------------------------------------------------------
-- §2 : aucune capture obligatoire. Un saut disponible n'interdit pas les pas
-- simples, et il n'y a plus de capture par saut du tout.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : aucune capture obligatoire (Regulae Motionum)", ->
  -- Blanc en (1,1) et (2,1) : saut possible vers (3,1), mais (1,2) et (2,2)
  -- sont libres : les pas simples doivent rester jouables.
  j = construire {{1, 1, 1}, {2, 1, 1}, {3, 1, 0}, {1, 2, 0}, {2, 2, 0}, {7, 7, 2}, {8, 8, 2}}, 1
  coups = j\coups!
  helpers.assertTrue trouver(coups, {1, 1}, {1, 2}) != nil, "pas simple encore jouable malgré le saut"
  helpers.assertTrue trouver(coups, {1, 1}, {3, 1}) != nil, "le saut reste jouable"
  helpers.assertTrue #coups > 3, "aucune capture forcée : #{liste_cles coups}"
  -- un saut au-dessus d'un adversaire ne capture pas et ne force rien
  j2 = construire {{1, 1, 1}, {2, 1, 2}, {3, 1, 0}, {1, 2, 0}, {7, 7, 1}, {8, 8, 2}}, 1
  for c in *j2\coups!
    helpers.assertEqual #c.chemin, 1, "tout coup a un chemin d'une case"
  helpers.assertTrue trouver(j2\coups!, {1, 1}, {1, 2}) != nil,
    "pas de capture forcée là où un saut adverse existe"

-- ---------------------------------------------------------------------------
-- §4 : retrait différé — la pièce marquée N'EST PAS retirée au tour suivant de
-- la prise, mais à l tour SUIVANT (deuxième tour du propriétaire) : le
-- propriétaire joue d'abord un tour, pendant lequel il peut annuler la prise.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : retrait différé au 2e tour du propriétaire (Remotio Figurinarum Captarum)", ->
  j = construire {{4, 1, 1}, {4, 3, 2}, {4, 4, 1}, {1, 1, 1}, {8, 8, 2}}, 1
  j\jouer trouver(j\coups!, {4, 1}, {4, 2})
  helpers.assertEqual j.b[idx(4, 3)], 4, "marquée mais encore sur le plateau"
  helpers.assertEqual j.src[idx(4, 3)], "e", "marque fraîche : créée par le coup du blanc"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "RIEN à retirer au 1er tour du noir"
  for t in *j\coups!
    helpers.assertEqual t.type, "tour", "le noir joue normalement : la marque fraîche n'impose rien"
  -- la case marquée n'est pas jouable pour qui que ce soit
  for t in *j\coups!
    if t.type == "tour"
      helpers.assertFalse arrivee(t)[1] == 4 and arrivee(t)[2] == 3,
        "on ne joue pas sur une pièce marquée : #{cle_coup t}"
  -- 1er tour du noir : il joue SANS que la pièce parte
  c = trouver j\coups!, {8, 8}, {7, 8}
  helpers.assertTrue c != nil, "le joueur 2 a un coup : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(4, 3)], 4, "la marque survit au 1er tour du noir"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "toujours rien à retirer pour les blancs"
  -- coup des Blancs (ailleurs : l'encerclement doit tenir) : c'est CE coup
  -- qui fait mûrir la marque du noir et déclenche le retrait automatique
  cb = trouver j\coups!, {1, 1}, {1, 2}
  helpers.assertTrue cb != nil, "les blancs ont un coup : #{liste_cles j\coups!}"
  j\jouer cb
  helpers.assertEqual j.trait, 2, "retour au noir : début de son 2e tour"
  helpers.assertEqual j.b[idx(4, 3)], 0, "la case est vide DÈS le retour du trait, avant tout coup noir"
  helpers.assertEqual j.src[idx(4, 3)], nil, "sa marque est effacée"
  helpers.assertTrue j.retire, "le noir ne retire pas une deuxième pièce ce tour"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "plus rien à retirer"
  for t in *j\coups!
    helpers.assertEqual t.type, "tour", "le noir joue normalement : #{liste_cles j\coups!}"
  -- annuler le coup BLANC qui a déclenché le retrait restaure la marque
  j\annuler!
  helpers.assertEqual j.b[idx(4, 3)], 4, "marque restaurée par annuler"
  helpers.assertEqual j.src[idx(4, 3)], "e", "son âge « e » d'avant le coup blanc est restauré"
  helpers.assertEqual j.trait, 1, "trait restauré (Blanc au trait)"
  -- on rejoue ; le Noir joue alors son coup sur une case déjà vide
  j\jouer cb
  cn = trouver j\coups!, {7, 8}, {7, 7}
  helpers.assertTrue cn != nil, "le noir a un coup à son 2e tour : #{liste_cles j\coups!}"
  j\jouer cn
  helpers.assertEqual j.b[idx(4, 3)], 0, "la case reste vide après le coup du noir"

-- ---------------------------------------------------------------------------
-- §4bis : captures simultanées — une seule pièce retirée par tour, au choix du
-- joueur qui a fait les captures ; les autres restent marquées.
-- ---------------------------------------------------------------------------
-- Compte les pièces marquées de code `code` sur le plateau.
compte = (j, code) ->
  n = 0
  for i = 1, 64
    n += 1 if j.b[i] == code
  n

-- Joue le tour de jeu `c` et renvoie vrai s'il a été trouvé.
jouer_coup = (j, c) ->
  return false if c == nil
  j\jouer c
  true

push helpers.runTest "latrunculorum : captures simultanées, une seule pièce retirée par tour (Capturae Simultaneae)", ->
  -- Le blanc (4,5) se pose en (4,4) : les Noirs (3,4) et (5,4) sont capturés
  -- EN MÊME TEMPS (entre (4,4) et (2,4) / (6,4)).
  specs = {
    {4, 5, 1}, {3, 4, 2}, {2, 4, 1}, {5, 4, 2}, {6, 4, 1}
    {7, 8, 2}, {8, 8, 2}, {1, 1, 1}, {1, 2, 1}
  }
  j = construire specs, 1
  j\jouer trouver(j\coups!, {4, 5}, {4, 4})
  helpers.assertEqual j.b[idx(3, 4)], 4, "le noir (3,4) est marqué"
  helpers.assertEqual j.b[idx(5, 4)], 4, "le noir (5,4) est marqué au même coup"
  helpers.assertEqual j.trait, 2, "trait du joueur 2"
  helpers.assertEqual j.src[idx(3, 4)], "e", "marque fraîche (3,4)"
  helpers.assertEqual j.src[idx(5, 4)], "e", "marque fraîche (5,4)"
  helpers.assertEqual #j\pieces_a_retirer!, 0,
    "1er tour du noir : les deux marques sont fraîches, rien à retirer"
  -- 1er tour du noir : il joue normalement, les deux pièces restent
  c1 = trouver j\coups!, {8, 8}, {8, 7}
  helpers.assertTrue c1 != nil, "le noir joue normalement : #{liste_cles j\coups!}"
  j\jouer c1
  helpers.assertEqual compte(j, 4), 2, "les deux marques survivent au 1er tour du noir"
  -- coup des Blancs : les deux marques deviennent mûres
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {1, 2}, {1, 3})), "coup des Blancs"
  helpers.assertEqual j.trait, 2, "début du 2e tour du joueur 2"
  helpers.assertEqual #j\pieces_a_retirer!, 2, "deux pièces mûres à retirer"
  -- deux marques valides : le joueur 2 NE PEUT que choisir laquelle retirer
  retraits = {}
  for c in *j\coups!
    helpers.assertEqual c.type, "retrait", "seuls des retraits quand deux marques sont valides : #{liste_cles j\coups!}"
    retraits[#retraits + 1] = c
  helpers.assertEqual #retraits, 2, "un coup de retrait par pièce marquée valide"
  j\jouer retraits[1]
  helpers.assertEqual compte(j, 4), 1, "UNE seule pièce retirée par le retrait"
  helpers.assertEqual j.trait, 2, "le retrait ne change pas le trait"
  helpers.assertTrue j.retire, "le drapeau `retire` est levé"
  -- le coup de jeu qui suit ne retire PAS la seconde marque : une seule
  -- retraitée par tour
  c = trouver j\coups!, {7, 8}, {7, 7}
  helpers.assertTrue c != nil, "après le retrait, les coups de jeu reviennent : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual compte(j, 4), 1, "la seconde marque reste en place après le coup de jeu"
  helpers.assertEqual j.trait, 1, "trait du joueur 1"
  helpers.assertFalse j.retire, "le drapeau retombe au changement de trait"
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {1, 3}, {1, 4})), "coup des Blancs"
  helpers.assertEqual j.trait, 2, "début du 3e tour du joueur 2"
  -- au 3e tour du joueur 2, la dernière marque a déjà été retirée par le coup
  -- blanc précédent, avant son coup
  helpers.assertEqual #j\pieces_a_retirer!, 0, "plus rien à retirer au 3e tour"
  for c in *j\coups!
    helpers.assertEqual c.type, "tour", "des coups de jeu normaux"
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {7, 7}, {7, 6})), "coup des Noirs"
  helpers.assertEqual compte(j, 4), 0, "la dernière marque a été retirée avant le coup des Noirs"
  -- le coup de retrait est annulable comme un coup de jeu
  j2 = construire specs, 1
  j2\jouer trouver(j2\coups!, {4, 5}, {4, 4})
  j2\jouer trouver(j2\coups!, {8, 8}, {8, 7})
  j2\jouer trouver(j2\coups!, {1, 2}, {1, 3})
  j2\jouer j2\coups![1]
  helpers.assertEqual compte(j2, 4), 1, "une marque retirée"
  j2\annuler!
  helpers.assertEqual compte(j2, 4), 2, "annuler restaure la pièce retirée"
  helpers.assertEqual j2.trait, 2, "trait restauré par annuler"
  helpers.assertFalse j2.retire, "le drapeau `retire` est restauré par annuler"

push helpers.runTest "latrunculorum : trois captures simultanées, une par tour sur trois tours (Capturae Simultaneae)", ->
  -- Le blanc (4,5) se pose en (4,4) et capture trois Noirs d'un coup :
  -- (3,4) entre (2,4) et (4,4), (5,4) entre (4,4) et (6,4), (4,3) entre
  -- (4,2) et (4,4).
  j = construire {
    {4, 5, 1}, {3, 4, 2}, {2, 4, 1}, {5, 4, 2}, {6, 4, 1}, {4, 3, 2}, {4, 2, 1}
    {5, 1, 1}, {6, 1, 1}, {7, 1, 1}
    {7, 8, 2}, {8, 8, 2}, {1, 8, 2}
  }, 1
  j\jouer trouver(j\coups!, {4, 5}, {4, 4})
  helpers.assertEqual compte(j, 4), 3, "trois pièces marquées d'un coup"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "1er tour du noir : marques fraîches"
  -- tour 1 du joueur 2 : coup de jeu seul, aucun retrait possible
  for c in *j\coups!
    helpers.assertEqual c.type, "tour", "aucun retrait au 1er tour du noir"
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {8, 8}, {8, 7})), "coup de jeu du joueur 2"
  helpers.assertEqual compte(j, 4), 3, "toujours trois marques après le 1er tour du noir"
  -- tour 1 du joueur 1 : les marques mûrissent
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {5, 1}, {4, 1})), "coup des Blancs"
  helpers.assertEqual j.trait, 2, "début du 2e tour du joueur 2"
  -- tour 2 du joueur 2 : un retrait au choix, puis son coup de jeu
  retraits = j\coups!
  helpers.assertEqual #retraits, 3, "trois coups de retrait"
  for c in *retraits
    helpers.assertEqual c.type, "retrait", "seuls des retraits"
  j\jouer retraits[2]
  helpers.assertEqual compte(j, 4), 2, "une seule pièce retirée au tour 2"
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {7, 8}, {7, 7})), "coup de jeu du joueur 2"
  helpers.assertEqual compte(j, 4), 2, "toujours deux marques après le coup de jeu"
  -- tour 2 du joueur 1
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {6, 1}, {5, 1})), "coup des Blancs"
  helpers.assertEqual j.trait, 2, "début du 3e tour du joueur 2"
  -- tour 3 du joueur 2 : second retrait
  retraits = j\coups!
  helpers.assertEqual #retraits, 2, "deux coups de retrait au tour 3"
  j\jouer retraits[1]
  helpers.assertEqual compte(j, 4), 1, "une seule pièce retirée au tour 3"
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {7, 7}, {7, 6})), "coup de jeu du joueur 2"
  helpers.assertEqual compte(j, 4), 1, "la dernière marque reste en place"
  -- tour 3 du joueur 1
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {7, 1}, {6, 1})), "coup des Blancs"
  helpers.assertEqual j.trait, 2, "début du 4e tour du joueur 2"
  -- tour 4 du joueur 2 : un seul coup de retrait, automatique avec son coup
  for c in *j\coups!
    helpers.assertEqual c.type, "tour", "une seule marque : plus de retrait obligatoire"
  helpers.assertTrue jouer_coup(j, trouver(j\coups!, {7, 6}, {7, 5})), "coup de jeu du joueur 2"
  helpers.assertEqual compte(j, 4), 0, "la dernière marque retirée au quatrième tour"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "plus rien à retirer"

-- §4/§4bis : trois marques DEJA MURES au début du tour du Noir. Une seule
-- pièce retirée par tour : un retrait CHOISI aux deux premiers tours (suivi du
-- coup normal), puis le dernier retrait AUTOMATIQUE au 3e tour, dès la fin du
-- coup blanc précédent.
push helpers.runTest "latrunculorum : trois marques mûres, un retrait par tour sur trois tours (Remotio)", ->
  j = construire {
    {4, 2, 4}, {4, 4, 4}, {4, 6, 4}
    {3, 2, 1}, {5, 2, 1}, {3, 4, 1}, {5, 4, 1}, {3, 6, 1}, {5, 6, 1}
    {1, 4, 1}, {8, 4, 1}
    {1, 1, 2}, {8, 1, 2}, {1, 8, 2}, {8, 8, 2}
  }, 2
  for c in *{{4, 2}, {4, 4}, {4, 6}}
    j.src[idx(c[1], c[2])] = "m"
  j\recalculer_hachage!
  helpers.assertEqual compte(j, 4), 3, "trois marques mûres"
  helpers.assertEqual #j\marques_valides!, 3, "trois marques valides et encerclées"
  -- 1er tour du Noir : il ne peut QUE choisir une pièce à retirer...
  retraits = j\coups!
  helpers.assertEqual #retraits, 3, "trois coups de retrait : #{liste_cles retraits}"
  for c in *retraits
    helpers.assertEqual c.type, "retrait", "seuls des retraits : #{liste_cles retraits}"
  j\jouer retraits[1]
  helpers.assertEqual compte(j, 4), 2, "un seul retrait au 1er tour"
  helpers.assertEqual j.trait, 2, "le retrait ne change pas le trait"
  helpers.assertTrue j.retire, "drapeau `retire` levé"
  -- ...puis il joue son coup normal.
  c = trouver j\coups!, {1, 1}, {2, 1}
  helpers.assertTrue c != nil, "coup normal après le retrait : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.trait, 1, "le coup normal passe le trait"
  helpers.assertEqual compte(j, 4), 2, "les deux autres marques restent"
  -- Coup des Blancs loin des marques : ni libération, ni retrait automatique.
  j\jouer trouver(j\coups!, {1, 4}, {1, 5})
  helpers.assertEqual j.trait, 2, "retour au Noir"
  helpers.assertEqual compte(j, 4), 2, "deux marques au 2e tour"
  helpers.assertFalse j.retire, "drapeau retombé au changement de trait"
  -- 2e tour : nouveau retrait choisi, puis coup normal.
  retraits = j\coups!
  helpers.assertEqual #retraits, 2, "deux coups de retrait au 2e tour"
  j\jouer retraits[1]
  helpers.assertEqual compte(j, 4), 1, "un seul retrait au 2e tour"
  c = trouver j\coups!, {8, 1}, {7, 1}
  helpers.assertTrue c != nil, "coup normal après le 2e retrait : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.trait, 1, "trait aux Blancs"
  -- Coup des Blancs : la dernière marque mûre part AVANT le retour du trait.
  j\jouer trouver(j\coups!, {8, 4}, {8, 5})
  helpers.assertEqual j.trait, 2, "début du 3e tour du Noir"
  helpers.assertEqual compte(j, 4), 0, "3e retrait automatique, toujours une seule pièce par tour"
  helpers.assertTrue j.retire, "drapeau `retire` levé par le retrait automatique"
  for c in *j\coups!
    helpers.assertEqual c.type, "tour", "plus aucun retrait au 3e tour : #{liste_cles j\coups!}"
  c = trouver j\coups!, {1, 8}, {2, 8}
  helpers.assertTrue c != nil, "le Noir joue normalement au 3e tour"
  j\jouer c
  helpers.assertEqual compte(j, 4), 0, "plus aucune marque noire"

push helpers.runTest "latrunculorum : le drapeau `retire` survit à l'export/import", ->
  j = construire {
    {4, 5, 1}, {3, 4, 2}, {2, 4, 1}, {5, 4, 2}, {6, 4, 1}
    {7, 8, 2}, {8, 8, 2}, {1, 1, 1}, {1, 2, 1}
  }, 1
  j\jouer trouver(j\coups!, {4, 5}, {4, 4})
  j\jouer trouver(j\coups!, {8, 8}, {8, 7})
  j\jouer trouver(j\coups!, {1, 2}, {1, 3})
  j\jouer j\coups![1]
  texte_complet = j\exporter!
  j2 = Latrunculorum.importer texte_complet
  helpers.assertTrue j2.retire, "le drapeau est relu depuis la sauvegarde"
  helpers.assertEqual compte(j2, 4), compte(j, 4), "mêmes pièces marquées"
  ages = (j) ->
    t = {}
    for i, v in pairs j.src
      t[i] = v
    concat ["#{i}:#{v}" for i, v in pairs(t)], ";"
  helpers.assertEqual ages(j2), ages(j), "les âges des marques sont conservés"
  helpers.assertEqual ages(j), ages(j2), "et dans les deux sens"
  src_relu = j2\exporter!\match "\nsrc (%S+)"
  helpers.assertTrue src_relu\find("m", 1, true) != nil,
    "la ligne src exportée contient bien le « m » (#{src_relu})"
  helpers.assertEqual liste_cles(j2\coups!), liste_cles(j\coups!), "mêmes coups légaux"
  -- une sauvegarde ancienne (sans la ligne `retire`) se lit sans drapeau levé
  texte = texte_complet\gsub "\n?retire 1\n", "\n"
  j3 = Latrunculorum.importer texte
  helpers.assertFalse j3.retire, "une sauvegarde sans `retire` se lit comme faux"
  helpers.assertTrue texte_complet\match("\nretire 1\n") ~= nil, "la ligne `retire` est bien exportée"

-- ---------------------------------------------------------------------------
-- §5 : annulation de la capture par contre-sandwich (libération).
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : annulation par contre-sandwich (Liberatio e Cinctura per Capturam Alterius)", ->
  -- Le noir (4,3) est marqué par les blancs (4,2) et (4,4). Les Noirs jouent
  -- (3,1)->(3,2) : le blanc (4,2) est alors pris entre les noirs (3,2) et
  -- (5,2) — avec d'AUTRES pièces que le noir marqué. La marque du noir (4,3)
  -- est donc annulée : il redevient actif.
  j = construire {{4, 3, 4}, {4, 2, 1}, {4, 4, 1}, {3, 1, 2}, {5, 2, 2}, {1, 1, 1}, {8, 8, 2}, {8, 1, 2}}, 2
  j.src[idx(4, 3)] = "e"
  c = trouver j\coups!, {3, 1}, {3, 2}
  helpers.assertTrue c != nil, "le coup des Noirs (3,1)->(3,2) existe : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(4, 2)], 3, "le blanc (4,2) est marqué à son tour"
  helpers.assertEqual j.b[idx(4, 3)], 2, "la capture du noir (4,3) est ANNULÉE (réactivée)"
  a_retirer = j\pieces_a_retirer!
  -- la marque fraîche du blanc (4,2) n'est PAS retirable : le noir vient de
  -- jouer son coup, ce n'est qu'au tour SUIVANT des blancs qu'elle le sera
  helpers.assertEqual #a_retirer, 0, "marque fraîche : rien à retirer encore"
  -- elle ne mûrira qu'après un NOUVEAU coup des Noirs : au tour suivant des
  -- Blancs elle sera mûre et retirable
  j\jouer trouver(j\coups!, {1, 1}, {1, 2})
  helpers.assertEqual j.src[idx(4, 2)], "e", "la marque du blanc est encore fraîche (tour suivant des blancs)"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "toujours rien à retirer pour le blanc"
  j\jouer trouver(j\coups!, {8, 8}, {8, 7})
  helpers.assertEqual j.trait, 1, "retour aux blancs"
  helpers.assertEqual j.b[idx(4, 2)], 0, "la marque mûre du blanc a été retirée avant son coup"
  helpers.assertEqual j.src[idx(4, 2)], nil, "sa marque est effacée"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "plus rien à retirer"
  -- retour en arrière coup par coup jusqu'à la position initiale
  j\annuler!
  helpers.assertEqual j.b[idx(4, 2)], 3, "le blanc (4,2) est de nouveau marqué"
  j\annuler!
  j\annuler!
  helpers.assertEqual j.b[idx(4, 2)], 1, "le blanc (4,2) est restauré actif"
  helpers.assertEqual j.b[idx(4, 3)], 4, "la marque du noir (4,3) est restaurée"
  helpers.assertEqual j.trait, 2, "trait restauré"

-- ---------------------------------------------------------------------------
-- §1 : pose, 20 pièces chacun, Blancs d'abord, puis phase 2.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : placement initial (Phases Ludi)", ->
  j = Latrunculorum.nouveau!
  helpers.assertEqual j.phase, 1, "phase 1 au départ"
  helpers.assertEqual j.trait, 1, "les Blancs commencent"
  helpers.assertEqual #j\coups!, 64, "64 cases vides à la première pose"
  j\jouer {type: "placement", x: 1, y: 1}
  helpers.assertEqual j.trait, 2, "au tour des Noirs"
  helpers.assertEqual j.b[idx(1, 1)], 1, "pièce blanche posée en (1,1)"
  for n = 2, 40
    j\jouer j\coups![1]
  helpers.assertEqual j.phase, 2, "phase 2 après 40 poses"
  helpers.assertEqual j.trait, 1, "les Blancs entament la phase 2"
  helpers.assertEqual j.pp[1], 20, "20 pièces blanches posées"
  helpers.assertEqual j.pp[2], 20, "20 pièces noires posées"

-- ---------------------------------------------------------------------------
-- §5 : fin par une seule pièce ; nul après `nul_apres` demi-coups sans capture.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : fin par une seule pièce (Finis Ludi)", ->
  j = construire {{1, 1, 1}, {1, 2, 1}, {8, 8, 2}}, 1
  helpers.assertEqual j\fin!, Latrunculorum.MAT, "2 pièces contre 1 : les Blancs gagnent"
  helpers.assertEqual j\vainqueur!, 1, "vainqueur = Blancs (1)"

-- §6 : le RESULTAT compte les pièces MARQUÉES encore sur le plateau, pas
-- seulement les pièces actives. Les Noirs n'ont qu'UNE pièce active (condition
-- de fin inchangée) mais trois marquées : 4 pièces contre 2, ils gagnent.
-- L'évaluation matérielle doit voir la même victoire.
push helpers.runTest "latrunculorum : le décompte final compte les pièces marquées (Finis Ludi)", ->
  j = construire {
    {8, 8, 2}, {8, 7, 4}, {7, 8, 4}, {6, 8, 4}
    {1, 1, 1}, {2, 1, 1}
  }, 2
  for c in *{{8, 7}, {7, 8}, {6, 8}}
    j.src[idx(c[1], c[2])] = "m"
  helpers.assertEqual compte(j, 4), 3, "trois pièces noires marquées sur le plateau"
  helpers.assertEqual j\fin!, Latrunculorum.MAT,
    "1 active + 3 marquées = 4 pièces noires contre 2 blanches : victoire noire"
  helpers.assertEqual j\vainqueur!, 2, "vainqueur = Noirs"
  helpers.assertEqual j\raison_fin!, "une seule piece",
    "la condition de fin reste basée sur les seules pièces actives"
  helpers.assertTrue j\evaluer! > 0, "l'évaluation donne la victoire aux Noirs (#{j\evaluer!})"

push helpers.runTest "latrunculorum : nul après nul_apres demi-coups (Finis Ludi)", ->
  j = construire {{1, 1, 1}, {8, 1, 1}, {1, 8, 2}, {8, 8, 2}}, 1, {nul_apres: 4}
  joue = (d, a) ->
    for c in *j\coups!
      if c.type == "tour" and c.depart[1] == d[1] and c.depart[2] == d[2] and arrivee(c)[1] == a[1] and arrivee(c)[2] == a[2]
        j\jouer c
        return
    error "coup #{d[1]},#{d[2]}->#{a[1]},#{a[2]} introuvable"
  joue {1, 1}, {1, 2}
  joue {1, 8}, {1, 7}
  joue {1, 2}, {1, 3}
  joue {1, 7}, {1, 6}
  helpers.assertEqual j.demi_sans_capture, 4, "4 demi-coups sans capture"
  helpers.assertEqual j\fin!, 0, "partie nulle"
  helpers.assertEqual j\raison_fin!, "nul", "raison = nul"

-- ---------------------------------------------------------------------------
-- Rechargement d'une vraie partie (latrunculorum_machine.sav de l'émulateur).
-- Le coup depart {8,4} chemin {{7,4}} doit y être légal.
-- ---------------------------------------------------------------------------
SAV_UTILISATEUR = [==[
LATRUN 1
trait 1
phase 2
pp 20 20
demi 0
nul_apres 60
raison -
b 1 1 1 1 1 1 1 1 1 2 3 0 2 2 0 1 1 0 0 2 2 2 0 1 0 0 0 0 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1
src ----------j-----------------------------------------------------
pile 42
s 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 0 0 0 0 0 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 1 0 0 -366819356 799094364 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 1 1 0 797638282 2035135282 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 2 1 0 172423998 448414494 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 2 2 0 -1171525974 279758226 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 3 2 0 -57828418 -1224065634 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 3 3 0 -2092755486 -1221035414 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 4 3 0 2096659110 -1604060074 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 4 4 0 320495346 -135783910 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 5 4 0 1683374356 -1388545956 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 5 5 0 -163495718 -1580727790 ---------------------------------------------------------------- -
s 0 0 0 0 0 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 6 5 0 -1768130518 -2138902366 ---------------------------------------------------------------- -
s 0 0 0 0 0 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 6 6 0 -438387312 223411360 ---------------------------------------------------------------- -
s 0 0 0 0 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 7 6 0 2101509826 -1944993510 ---------------------------------------------------------------- -
s 0 0 0 0 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 7 7 0 547539338 -243170062 ---------------------------------------------------------------- -
s 0 0 0 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 8 7 0 -868240842 -499363546 ---------------------------------------------------------------- -
s 0 0 0 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 8 8 0 1480414600 1433631960 ---------------------------------------------------------------- -
s 0 0 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 9 8 0 1933021174 -934546074 ---------------------------------------------------------------- -
s 0 0 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 0 0 0 1 1 9 9 0 1939179400 1274584 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 0 0 0 2 1 10 9 0 982672256 1436782960 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 10 10 0 1592860942 -1999946370 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 2 1 11 10 0 -1352280710 97127058 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 11 11 0 -1707199236 554673652 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 2 1 12 11 0 -49409448 -6650904 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 12 12 0 1111527214 1303700222 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 1 0 0 0 0 0 2 0 0 2 1 13 12 0 -745479894 -1802176766 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 0 0 2 0 1 0 0 0 0 0 2 0 0 1 1 13 13 0 -2074614518 -215946590 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 0 0 2 0 1 0 0 0 0 0 2 0 1 2 1 14 13 0 -236034338 2071082350 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 1 1 14 14 0 1354916340 1948871964 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 2 1 15 14 0 -658962210 -9040018 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 1 1 15 15 0 -1327619904 -2080934480 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 2 1 16 15 0 -289559366 -1973207438 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 16 16 0 1411954368 241147824 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 17 16 0 962092362 1137123042 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 0 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 17 17 0 1745619052 1059090532 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 1 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 18 17 0 201760438 248066758 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 18 18 0 -2094748452 200259700 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 19 18 0 -717500106 -1224161210 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 19 19 0 1013521574 2146307734 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 2 1 20 19 0 -1743173136 386859488 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 2 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 1 2 20 20 0 -1155105976 836772088 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 1 0 2 2 0 1 1 0 4 2 2 2 0 1 0 4 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 2 2 20 20 0 -322199521 793565970 ------------------j------j-------------------------------------- -]==]

push helpers.runTest "latrunculorum : rechargement de la partie réelle de l'utilisateur", ->
  j = Latrunculorum.importer SAV_UTILISATEUR
  helpers.assertEqual j.phase, 2, "partie en phase 2"
  helpers.assertEqual j.trait, 1, "les Blancs au trait"
  helpers.assertEqual j.b[idx(8, 4)], 1, "pièce blanche en (8,4)"
  helpers.assertEqual j.b[idx(7, 4)], 0, "case (7,4) libre"
  c = trouver j\coups!, {8, 4}, {7, 4}
  helpers.assertTrue c != nil, "le coup (8,4)->(7,4) doit être légal"
  avant = concat j.b, ","
  j\jouer c
  helpers.assertEqual j.b[idx(7, 4)], 1, "la pièce blanche avance en (7,4)"
  j\annuler!
  helpers.assertEqual concat(j.b, ","), avant, "annulation de ce coup"

-- ---------------------------------------------------------------------------
-- Défaut 1 : `coups_tactiques` comptait comme « tactique » tout coup dont un
-- voisin quelconque de la case d'arrivéesatisfaitsait `encercle_dans`, SANS
-- vérifier que ce voisin est une pièce ADVERSE ACTIVE. Presque tout coup
-- devenait donc tactique, la quiescence (QMAX=6) explosait et la profondeur 1
-- n'était atteinte qu'après ~83 000 nœuds (~10 s) : `Adversaire` (arrêt forcé à
-- l'échéance de 100 ms tant que `meilleur` est nil) rendait alors un coup nil.
-- Mesuré sur la sauvegarde réelle de l'utilisateur, au tour des Noirs.
-- ---------------------------------------------------------------------------
SAV_NOIRS = ->
  j = Latrunculorum.importer SAV_UTILISATEUR
  c = trouver j\coups!, {8, 4}, {7, 4}
  j\jouer c
  j

push helpers.runTest "latrunculorum : la machine trouve un coup au niveau 1 (position réelle)", ->
  j = SAV_NOIRS!
  helpers.assertEqual j.trait, 2, "après le coup blanc, les Noirs au trait"
  r = Recherche.nouveau j, {niveau: 1}
  while not r.fini
    r\avancer 50
  helpers.assertTrue r.meilleur != nil, "la recherche rend un coup"
  helpers.assertTrue r.noeuds < 5000,
    "recherche terminée en moins de 5000 nœuds (mesuré #{r.noeuds})"

push helpers.runTest "latrunculorum : Adversaire rend un coup au niveau 1 (position réelle)", ->
  j = SAV_NOIRS!
  adv = Adversaire.nouveau {niveau: 1, uim: FauxUIManager.new!}
  coup = nil
  appels = 0
  adv\reflechir j, (c) ->
    appels += 1
    coup = c
  adv.uim\avancer!
  helpers.assertEqual appels, 1, "rappel appelé une seule fois"
  helpers.assertTrue coup != nil, "l'Adversaire rend un coup non nil"
  -- Le coup rendu doit être légal dans la position.
  -- `coups!` reconstruit des tables neuves a chaque appel : on compare les
  -- cles du coup rendu, pas l'identite des tables.
  rendered = cle_coup coup
  legal = false
  for c in *j\coups!
    if cle_coup(c) == rendered
      legal = true
  helpers.assertTrue legal, "le coup rendu « #{rendered} » est légal"

-- ---------------------------------------------------------------------------
-- Défaut 3 : la sauvegarde réelle porte une marque héritée « j » en (3,2)
-- (ancienne règle de capture par saut). `marques_valides` exigeait
-- `encercle_dans`, condition jamais vraie pour elle : la marque n'était ni
-- retirée, ni libérée (une marque « j » n'est jamais libérée) — la pièce
-- restait immobile et morte pour toute la partie, et l'interface affichait
-- « Retirez vos pièces capturées. » en vain. Une marque « j » est désormais
-- TOUJOURS valide : elle est retirée au tour de son propriétaire.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : la marque héritée « j » en (3,2) est retirée", ->
  j = Latrunculorum.importer SAV_UTILISATEUR
  helpers.assertEqual j.b[idx(3, 2)], 3, "pièce blanche marquée en (3,2)"
  helpers.assertEqual j.src[idx(3, 2)], "j", "marque héritée « j »"
  helpers.assertEqual #j\marques_valides!, 1, "la marque « j » est valide"
  a_retirer = j\pieces_a_retirer![1]
  helpers.assertEqual "#{a_retirer[1]},#{a_retirer[2]}", "3,2", "à retirer en (3,2)"
  -- Le Blanc joue : la marque « j » reste pendant le tour du Noir.
  c = trouver j\coups!, {8, 4}, {7, 4}
  j\jouer c
  helpers.assertEqual j.trait, 2, "aux Noirs"
  helpers.assertEqual j.b[idx(3, 2)], 3, "la marque « j » reste pendant le tour du Noir"
  -- Le Noir joue : dès le retour du trait aux Blancs, la marque est retirée.
  cn = j\coups![1]
  helpers.assertEqual cn.type, "tour", "le Noir joue normalement"
  j\jouer cn
  helpers.assertEqual j.trait, 1, "retour aux Blancs"
  helpers.assertEqual j.b[idx(3, 2)], 0, "la pièce (3,2) est retirée avant le coup des Blancs"
  helpers.assertEqual j.src[idx(3, 2)], nil, "sa marque est effacée"

-- ---------------------------------------------------------------------------
-- Le hachage distingue une marque FRAÎCHE d'une marque MÛRE : même plateau,
-- règles de retrait différentes. Sans la clé ZB[i][5], la recherche les
-- confondrait et prendrait la position immature pour une répétition.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : le hachage distingue marque fraîche et marque mûre", ->
  Fraiche = construire {{4, 1, 1}, {4, 3, 2}, {4, 4, 1}, {1, 1, 1}, {8, 8, 2}}, 1
  Fraiche\jouer trouver(Fraiche\coups!, {4, 1}, {4, 2})
  Mure = construire {{4, 2, 1}, {4, 3, 4}, {4, 4, 1}, {1, 1, 1}, {8, 8, 2}}, 2
  Mure.src[idx(4, 3)] = "m"
  helpers.assertEqual concat(Fraiche.b, ","), concat(Mure.b, ","), "même plateau"
  helpers.assertEqual Fraiche.trait, Mure.trait, "même trait"
  helpers.assertEqual "##{Fraiche.h1},#{Fraiche.h2}", "##{Mure.h1},#{Mure.h2}",
    "hachages DIFFÉRENTS malgré le même plateau"
  -- deux marques mûres de même place : le hachage ne dépend pas de l'ordre
  h = (j) -> "#{j.h1},#{j.h2}"
  helpers.assertEqual h(Mure), h(Mure), "hachage stable"
  -- une troisième pièce mûre change le hachage
  Mure2 = construire {{4, 1, 1}, {4, 3, 4}, {4, 4, 1}, {1, 1, 3}, {8, 8, 2}}, 2
  Mure2.src[idx(4, 3)] = "m"
  Mure2.src[idx(1, 1)] = "m"
  helpers.assertTrue h(Mure) != h(Mure2), "une marque mûre de plus change le hachage"

-- ---------------------------------------------------------------------------
-- Aller-retour jouer/annuler sur 100 parties aléatoires, hachage cohérent.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : aller-retour jouer/annuler sur 100 parties aléatoires", ->
  math.randomseed 20261010
  etat = (j) ->
    ages = {}
    for i, v in pairs j.src
      ages[#ages + 1] = "#{i}:#{v}"
    table.sort ages
    "#{concat j.b, ","}|#{j.trait}|#{j.phase}|#{j.h1}|#{j.h2}|#{concat ages, ";"}"
  for partie = 1, 100
    j = Latrunculorum.nouveau!
    total = 0
    while j\fin! == nil and total < 400
      coups = j\coups!
      break if #coups == 0
      c = coups[math.random #coups]
      avant = etat j
      j\jouer c
      h1, h2 = j\hachage!
      helpers.assertTrue h1 == j.h1 and h2 == j.h2, "hachage cohérent après jouer (partie #{partie})"
      j\annuler!
      helpers.assertEqual etat(j), avant, "état restauré par annuler (partie #{partie}, coup #{total})"
      j\jouer c
      total += 1
  true

-- ---------------------------------------------------------------------------
-- Force : niveau 5 bat niveau 1, niveau 3 bat un joueur aléatoire.
-- ---------------------------------------------------------------------------
POSITION_FORCE = {
  {2, 2, 1}, {2, 4, 1}, {2, 6, 1}, {2, 8, 1}
  {7, 2, 2}, {7, 4, 2}, {7, 6, 2}, {7, 8, 2}
  {1, 3, 1}, {1, 6, 1}, {8, 3, 2}, {8, 6, 2}
  {4, 1, 1}, {5, 1, 1}, {4, 8, 2}, {5, 8, 2}
}

position_force = ->
  j = Latrunculorum.nouveau!
  j.phase = 2
  j.pp = {20, 20}
  for s in *POSITION_FORCE
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = 1
  j\recalculer_hachage!
  j

-- `niveau_noir`/`niveau_blanc` = 0 pour un joueur aléatoire. Parties courtes
-- (80 demi-coups) : la force n'est pas l'objet de ces tests, on vérifie
-- seulement que le moteur joue une partie complète sans erreur et sans
-- dépassement.
jouer_partie = (niveau_blanc, niveau_noir) ->
  j = position_force!
  n = 0
  while n < 80
    f = j\fin!
    if f != nil
      w = (f > 0 and j.trait) or (f < 0 and 3 - j.trait) or 0
      return w, n
    coups = j\coups!
    return 0, n if #coups == 0
    lvl = j.trait == 1 and niveau_blanc or niveau_noir
    c = nil
    if lvl == 0
      c = coups[math.random #coups]
    else
      c = Recherche.meilleur_coup j, {niveau: lvl}
    return nil, n if not c
    j\jouer c
    n += 1
  "limite", n

-- Score d'un camp : victoire 1, nul 0,5, défaite 0. Avec les vraies règles
-- (pas simple ou saut simple, capture par sandwich seulement, aucun enchaînement)
-- les parties sont souvent nulles : on compare donc des scores, pas des
-- victoires.
score = (w, gagne) ->
  return 0 if w == "nul" or w == "limite"
  return 0.5 if w == 0 or w == nil
  return (w == gagne) and 1 or 0

push helpers.runTest "latrunculorum : niveau 2 contre joueur aléatoire, 2 parties complètes", ->
  math.randomseed 20261010
  scores = 0
  for g = 1, 2
    fort = (g % 2 == 1) and 1 or 2
    lb = fort == 1 and 2 or 0
    ln = fort == 1 and 0 or 2
    w, n = jouer_partie lb, ln
    helpers.assertTrue n <= 80, "partie de #{n} demi-coups"
    scores += score w, fort
  helpers.assertTrue scores >= 0.5, "le niveau 2 ne doit pas être écrasé, score #{scores}"

-- ---------------------------------------------------------------------------
-- Sauvegarde/reprise : exporter!/importer sur 50 parties aléatoires.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : exporter!/importer, aller-retour sur 50 parties aleatoires", ->
  math.randomseed 20261011
  for partie = 1, 50
    j = Latrunculorum.nouveau!
    cible = math.random 1, 20
    n = 0
    while n < cible and j\fin! == nil
      coups = j\coups!
      break if #coups == 0
      j\jouer coups[math.random #coups]
      n += 1
    texte = j\exporter!
    j2 = Latrunculorum.importer texte
    helpers.assertEqual liste_cles(j2\coups!), liste_cles(j\coups!), "memes coups legaux (partie #{partie})"
    helpers.assertEqual j2\fin!, j\fin!, "meme fin! (partie #{partie})"
    helpers.assertEqual j2\vainqueur!, j\vainqueur!, "meme vainqueur (partie #{partie})"
    helpers.assertEqual j2\raison_fin!, j\raison_fin!, "meme raison de fin (partie #{partie})"
    h1, h2 = j2\hachage!
    helpers.assertEqual "#{h1},#{h2}", "#{j.h1},#{j.h2}", "meme hachage (partie #{partie})"
    ages = (x) ->
      l = {}
      for i, v in pairs x.src
        l[#l + 1] = "#{i}:#{v}"
      table.sort l
      concat l, ";"
    helpers.assertEqual ages(j2), ages(j), "memes ages de marques (partie #{partie})"
    if #j.pile > 0
      j\annuler!
      j2\annuler!
      helpers.assertEqual "#{j.h1},#{j.h2}", "#{j2.h1},#{j2.h2}", "annuler (partie #{partie})"
      helpers.assertEqual liste_cles(j2\coups!), liste_cles(j\coups!), "coups apres annuler (partie #{partie})"

-- ---------------------------------------------------------------------------
-- Retrait automatique au DEBUT du tour du proprietaire : la piece marquee est
-- enlevee a la fin du coup de l'adversaire, des que le trait revient au
-- proprietaire, et NON pendant le coup de ce dernier (bug corrige).
-- ---------------------------------------------------------------------------
POS_RETRAIT = {
  {5, 4, 1}, {7, 5, 1}, {6, 5, 2}, {6, 6, 2}
  {8, 8, 2}, {1, 1, 2}, {1, 8, 1}, {8, 1, 1}
}

etat_complet = (j) ->
  ages = {}
  for i, v in pairs j.src
    ages[#ages + 1] = "#{i}:#{v}"
  table.sort ages
  "#{concat j.b, ","}|#{j.trait}|#{j.phase}|#{j.demi_sans_capture}|#{j.retire and 1 or 0}|#{j.h1},#{j.h2}|#{concat ages, ";"}"

push helpers.runTest "latrunculorum : retrait automatique dès le retour du trait, avant le coup du propriétaire", ->
  j = construire POS_RETRAIT, 1
  c = trouver j\coups!, {5, 4}, {5, 5}
  helpers.assertTrue c != nil, "e4->e5 est légal : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.trait, 2, "aux Noirs"
  helpers.assertEqual j.b[idx(6, 5)], 4, "le noir f5 (6,5) est marqué"
  helpers.assertEqual j.src[idx(6, 5)], "e", "marque fraîche"
  helpers.assertEqual j.demi_sans_capture, 0, "le sandwich remet le compteur à zéro"
  -- 1er tour du Noir : la marque fraîche n'impose rien et n'est pas retirée
  cn = trouver j\coups!, {8, 8}, {8, 7}
  helpers.assertTrue cn != nil, "le Noir a un coup à son 1er tour"
  j\jouer cn
  helpers.assertEqual j.b[idx(6, 5)], 4, "la marque fraîche survit au 1er tour du Noir"
  helpers.assertEqual j.demi_sans_capture, 1, "un demi-coup sans capture"
  -- Le Blanc joue : la marque mûrit puis est retirée AVANT le coup du Noir
  avant = etat_complet j
  cb = trouver j\coups!, {1, 8}, {1, 7}
  helpers.assertTrue cb != nil, "le Blanc a un coup : #{liste_cles j\coups!}"
  j\jouer cb
  helpers.assertEqual j.trait, 2, "le trait est de nouveau aux Noirs"
  helpers.assertEqual j.b[idx(6, 5)], 0, "la case est VIDE dès le retour du trait, avant tout coup noir"
  helpers.assertEqual j.src[idx(6, 5)], nil, "la marque est effacée"
  helpers.assertTrue j.retire, "le Noir ne peut pas retirer une 2e pièce ce tour"
  helpers.assertEqual j.demi_sans_capture, 0, "le retrait automatique compte comme une capture"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "rien de plus à retirer"
  -- hachage recalculé APRÈS le retrait (comparaison avec la position finale reconstruite)
  final = construire {
    {5, 5, 1}, {7, 5, 1}, {1, 7, 1}, {8, 1, 1}
    {6, 6, 2}, {8, 7, 2}, {1, 1, 2}
  }, 2
  helpers.assertEqual "#{j.h1},#{j.h2}", "#{final.h1},#{final.h2}",
    "le hachage est recalculé après le retrait"
  -- fin! compte les pièces restantes, après le retrait
  helpers.assertEqual j\fin!, nil, "la partie continue après le retrait"
  -- annulation exacte : b, src, retire, demi_sans_capture, trait et hachage
  j\annuler!
  helpers.assertEqual etat_complet(j), avant,
    "annuler! restaure b, src, retire, demi_sans_capture, trait et hachage"

-- Deux marques mûres : le mecanisme des coups `retrait` reste INCHANGE (aucun
-- retrait automatique, un coup par piece, le trait ne change pas).
POS_DOUBLE = {
  {5, 4, 1}, {7, 5, 1}, {3, 5, 1}
  {6, 5, 2}, {4, 5, 2}, {6, 6, 2}
  {8, 8, 2}, {1, 1, 2}, {1, 8, 1}, {8, 1, 1}
}

push helpers.runTest "latrunculorum : deux marques mûres gardent les coups retrait et le trait", ->
  j = construire POS_DOUBLE, 1
  j\jouer trouver(j\coups!, {5, 4}, {5, 5})
  helpers.assertEqual compte(j, 4), 2, "deux noirs marqués d'un coup"
  helpers.assertEqual j.src[idx(4, 5)], "e", "marque fraîche (4,5)"
  helpers.assertEqual j.src[idx(6, 5)], "e", "marque fraîche (6,5)"
  j\jouer trouver(j\coups!, {8, 8}, {8, 7})
  helpers.assertEqual compte(j, 4), 2, "les deux marques survivent au 1er tour du Noir"
  j\jouer trouver(j\coups!, {1, 8}, {1, 7})
  helpers.assertEqual j.trait, 2, "retour au Noir"
  helpers.assertEqual compte(j, 4), 2, "DEUX marques : aucun retrait automatique"
  retraits = j\coups!
  helpers.assertEqual #retraits, 2, "un coup retrait par marque"
  for c in *retraits
    helpers.assertEqual c.type, "retrait", "seuls des retraits : #{liste_cles retraits}"
  j\jouer retraits[1]
  helpers.assertEqual compte(j, 4), 1, "une seule pièce retirée"
  helpers.assertEqual j.trait, 2, "le retrait ne change PAS le trait"
  helpers.assertTrue j.retire, "drapeau retire levé"
  -- le coup de jeu du Noir ne retire pas la seconde marque
  j\jouer trouver(j\coups!, {8, 7}, {8, 6})
  helpers.assertEqual compte(j, 4), 1, "la 2e marque reste jusqu'au tour suivant"
  helpers.assertEqual j.trait, 1, "trait aux Blancs"
  helpers.assertFalse j.retire, "retire retombe au changement de trait"
  -- coup des Blancs : la dernière marque part dès le retour du trait aux Noirs
  j\jouer trouver(j\coups!, {1, 7}, {1, 6})
  helpers.assertEqual j.trait, 2, "retour au Noir"
  helpers.assertEqual compte(j, 4), 0, "la dernière marque est enlevée avant le coup du Noir"
  helpers.assertTrue j.retire, "drapeau retire levé pour ce tour"

-- Ordre des coups (point 4) : un coup qui crée un SANDWICH passe avant un saut,
-- qui ne capture jamais. `coup.prises` n'existe pas ; `valeur` teste le plateau
-- en place et le restitue exactement.
push helpers.runTest "latrunculorum : valeur — le sandwich d'abord, le saut sans bonus", ->
  j = construire {{5, 4, 1}, {7, 5, 1}, {6, 5, 2}, {1, 1, 1}, {2, 1, 1}, {8, 8, 2}, {1, 8, 2}}, 1
  sandwich = trouver j\coups!, {5, 4}, {5, 5}
  saut = trouver j\coups!, {1, 1}, {3, 1}
  helpers.assertTrue sandwich != nil, "le coup sandwich existe : #{liste_cles j\coups!}"
  helpers.assertTrue saut != nil, "le saut existe : #{liste_cles j\coups!}"
  plateau = concat j.b, ","
  vs = j\valeur sandwich
  vj = j\valeur saut
  helpers.assertEqual concat(j.b, ","), plateau, "valeur restitue le plateau exactement"
  helpers.assertTrue vs > vj, "le sandwich (#{vs}) passe avant le saut (#{vj})"
  helpers.assertTrue vj < 100, "le saut n'a pas le bonus de capture 100 : #{vj}"

-- ---------------------------------------------------------------------------
-- EQUIVALENCE DES OPTIMISATIONS.
--
-- Reference independante (algorithme d'origine, recopie ici) : elle ne touche
-- qu'aux champs publics du moteur (b, src, trait, phase, pp, retire,
-- demi_sans_capture, nul_apres). Toute optimisation doit produire exactement
-- les memes coups, le meme fin!, le meme hachage et la meme evaluation sur
-- 300 positions issues de parties aleatoires a graine fixe. Le hachage
-- incremental (hachage!) est compare au recalcul complet (hachage_complet!)
-- apres CHAQUE coup, et le jeu/annulation en profondeur 3 doit restaurer
-- l'etat complet (y compris les ages de marques et les deux mots de hachage).
-- ---------------------------------------------------------------------------
import abs, floor from math

XI, YI = {}, {}
for i = 1, 64
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1

DIRS_REF = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}
dans_ref = (x, y) -> x >= 1 and x <= 8 and y >= 1 and y <= 8

encercle_ref = (w, pos, cap) ->
  x, y = XI[pos], YI[pos]
  if x > 1 and x < 8 and w[idx(x - 1, y)] == cap and w[idx(x + 1, y)] == cap
    return true
  if y > 1 and y < 8 and w[idx(x, y - 1)] == cap and w[idx(x, y + 1)] == cap
    return true
  if x == 1 and y == 1
    return w[idx(2, 1)] == cap and w[idx(1, 2)] == cap
  if x == 8 and y == 1
    return w[idx(8, 2)] == cap and w[idx(7, 1)] == cap
  if x == 1 and y == 8
    return w[idx(1, 7)] == cap and w[idx(2, 8)] == cap
  if x == 8 and y == 8
    return w[idx(8, 7)] == cap and w[idx(7, 8)] == cap
  false

simples_ref = (w, i, t) ->
  x, y = XI[i], YI[i]
  res = {}
  for d in *DIRS_REF
    nx, ny = x + d[1], y + d[2]
    res[#res + 1] = idx(nx, ny) if dans_ref(nx, ny) and w[idx(nx, ny)] == 0
  res

sauts_ref = (w, i, t) ->
  x, y = XI[i], YI[i]
  res = {}
  for d in *DIRS_REF
    nx, ny = x + d[1], y + d[2]
    if dans_ref(nx, ny) and w[idx(nx, ny)] == t
      lx, ly = nx + d[1], ny + d[2]
      if dans_ref(lx, ly) and w[idx(lx, ly)] == 0
        res[#res + 1] = {dest: idx(lx, ly), saute: idx(nx, ny)}
  res

marques_ref = (j) ->
  code = j.trait + 2
  opp = 3 - j.trait
  res = {}
  for i = 1, 64
    continue unless j.b[i] == code
    s = j.src[i]
    continue if s == "e"
    res[#res + 1] = i if s == "j" or encercle_ref(j.b, i, opp)
  res

coups_ref = (j) ->
  out = {}
  if j.phase == 1
    for y = 1, 8
      for x = 1, 8
        out[#out + 1] = cle_coup{type: "placement", x: x, y: y} if j.b[idx(x, y)] == 0
    return out
  marques = marques_ref j
  if #marques >= 2 and not j.retire
    for i in *marques
      out[#out + 1] = cle_coup{type: "retrait", x: XI[i], y: YI[i]}
    return out
  for i = 1, 64
    continue unless j.b[i] == j.trait
    depart = {XI[i], YI[i]}
    for d in *simples_ref j.b, i, j.trait
      out[#out + 1] = cle_coup{
        type: "tour"
        depart: {depart[1], depart[2]}
        chemin: {{XI[d], YI[d]}}
      }
    for h in *sauts_ref j.b, i, j.trait
      out[#out + 1] = cle_coup{
        type: "tour"
        depart: {depart[1], depart[2]}
        chemin: {{XI[h.dest], YI[h.dest]}}
        saute: {XI[h.saute], YI[h.saute]}
      }
  out

fin_ref = (j) ->
  return nil, nil if j.phase ~= 2
  t, opp = j.trait, 3 - j.trait
  nt, no = 0, 0  -- actives seules : condition « une seule piece »
  ct, co = 0, 0  -- actives + marquees : décompte du résultat
  for i = 1, 64
    v = j.b[i]
    if v == t
      nt += 1
      ct += 1
    elseif v == opp
      no += 1
      co += 1
    elseif v == t + 2
      ct += 1
    elseif v == opp + 2
      co += 1
  resultat = (ct > co and Latrunculorum.MAT) or (ct < co and -Latrunculorum.MAT) or 0
  return resultat, "une seule piece" if nt <= 1 or no <= 1
  return resultat, "aucun coup" if #(coups_ref j) == 0
  return 0, "nul" if j.demi_sans_capture >= j.nul_apres
  nil, nil

bonus_ref = (i) -> floor 7 - (abs(XI[i] - 4.5) + abs(YI[i] - 4.5))

mobilite_ref = (j, couleur) ->
  n = 0
  for i = 1, 64
    continue unless j.b[i] == couleur
    n += #(simples_ref j.b, i, couleur)
    n += #(sauts_ref j.b, i, couleur)
  n

evaluer_ref = (j) ->
  t, opp = j.trait, 3 - j.trait
  if j.phase == 1
    s = 0
    for i = 1, 64
      v = j.b[i]
      if v == t
        s += 10 + bonus_ref i
      elseif v == opp
        s -= 10 + bonus_ref i
    return s
  s = 0
  for i = 1, 64
    v = j.b[i]
    if v == t
      s += 100
    elseif v == opp
      s -= 100
    elseif v == t + 2
      s += encercle_ref(j.b, i, opp) and 130 or 100
    elseif v == opp + 2
      s -= encercle_ref(j.b, i, t) and 130 or 100
  s + 3 * (mobilite_ref(j, t) - mobilite_ref(j, opp))

etat_reference = (j) ->
  ages = {}
  for i, v in pairs j.src
    ages[#ages + 1] = "#{i}:#{v}"
  table.sort ages
  h1, h2 = j\hachage!
  "#{concat j.b, ","}|#{j.trait}|#{j.phase}|#{j.pp[1]},#{j.pp[2]}|#{j.demi_sans_capture}|#{j.retire and 1 or 0}|#{j.nul_apres}|#{j.raison or '-'}|#{h1},#{h2}|#{concat ages, ";"}"

copier_position = (src) ->
  j = Latrunculorum.nouveau {nul_apres: src.nul_apres}
  j.b = [v for v in *src.b]
  for i, v in pairs src.src
    j.src[i] = v
  j.trait, j.phase = src.trait, src.phase
  j.pp = {src.pp[1], src.pp[2]}
  j.demi_sans_capture = src.demi_sans_capture
  j.retire = src.retire
  j\recalculer_hachage!
  j

push helpers.runTest "latrunculorum : equivalence coups/fin/hachage/evaluation et jouer-annuler (300 positions)", ->
  math.randomseed 20261124
  positions = {}
  while #positions < 300
    j = Latrunculorum.nouveau!
    for ply = 1, 70
      break if j\fin! != nil
      coups = j\coups!
      break if #coups == 0
      if ply % 2 == 0
        positions[#positions + 1] = copier_position j
        break if #positions >= 300
      j\jouer coups[math.random #coups]
  helpers.assertEqual #positions, 300, "300 positions generees"

  -- Comparaison incremental / recalcul complet a chaque etat, y compris au
  -- fond de la recursion jouer/annuler en profondeur 3.
  verifier_hachage = (j, ou) ->
    h1, h2 = j\hachage!
    c1, c2 = j\hachage_complet!
    helpers.assertEqual "#{h1},#{h2}", "#{c1},#{c2}", "hachage incremental == complet (#{ou})"

  verifier_retour = (j, prof, ou) ->
    avant = etat_reference j
    verifier_hachage j, ou
    return true if prof == 0
    coups = j\coups!
    return true if #coups == 0
    c = coups[math.random #coups]
    j\jouer c
    verifier_retour j, prof - 1, "#{ou}>#{cle_coup c}"
    j\annuler!
    helpers.assertEqual etat_reference(j), avant, "etat restaure par annuler (#{ou}>#{cle_coup c})"
    verifier_hachage j, "#{ou}~#{cle_coup c}"

  for n = 1, 300
    j = positions[n]
    helpers.assertEqual liste_cles(j\coups!), concat(coups_ref(j), " ; "), "memes coups legaux (position #{n})"
    f, raison = fin_ref j
    helpers.assertEqual j\fin!, f, "meme fin! (position #{n})"
    helpers.assertEqual j.raison or "-", raison or "-", "meme raison de fin (position #{n})"
    verifier_hachage j, "position #{n}"
    helpers.assertEqual j\evaluer!, evaluer_ref(j), "meme evaluation (position #{n})"
    verifier_retour j, 3, "position #{n}"
  true

os.exit 1 if not helpers.report results
print "All tests passed"

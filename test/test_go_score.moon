-- test/test_go_score.moon
-- Décompte chinois du Go (lot 2) : régions vides, territoire, pierres mortes,
-- komi et vainqueur. Module pur, sans dépendance KOReader ni à `bg_go` :
-- le plateau est passé en argument (plateau[y][x], 0 vide / 1 noir /
-- 2 blanc).
--
-- Toutes les positions sont posées à la main sur un tableau neuf ; les
-- coordonnées sont celles du moteur (x = colonne 1..taille, y = rangée
-- 1..taille), comme dans `bg_go`.
helpers = require "test.helpers"
import concat from table

Score = require "bg_go_score"

results = {}
push = (v) -> results[#results + 1] = v

-- Plateau vide de taille n.
goban = (n) ->
  plateau = {}
  for _ = 1, n
    ligne = {}
    for _ = 1, n
      ligne[#ligne + 1] = 0
    plateau[#plateau + 1] = ligne
  plateau

-- Pose des pierres sur un plateau neuf : {x, y, couleur}, 1 = noir, 2 = blanc.
monter = (n, liste) ->
  plateau = goban n
  for {x, y, c} in *liste
    plateau[y][x] = c
  plateau

-- ------------------------------------------------------------------------------
-- Plateau vide
-- ------------------------------------------------------------------------------

push helpers.runTest "go_score : plateau vide, tout est dame, le komi 7,5 donne la victoire au blanc", ->
  plateau = goban 9
  s = Score\score plateau
  helpers.assertEqual s.pierres_noir, 0
  helpers.assertEqual s.pierres_blanc, 0
  helpers.assertEqual s.territoire_noir, 0, "la region vide n'est a personne"
  helpers.assertEqual s.territoire_blanc, 0
  helpers.assertEqual s.noir, 0
  helpers.assertEqual s.blanc, 7.5, "komi par defaut de 7,5"
  helpers.assertEqual s.vainqueur, 2, "le blanc gagne de 7,5"

-- ------------------------------------------------------------------------------
-- Un côté tenu
-- ------------------------------------------------------------------------------

-- Le noir tient la colonne de droite (x = 9, les 9 pierres) ; les 72 cases
-- restantes forment une seule région vide bordée **uniquement** par du noir
-- (les pierres de la colonne 9 d'un côté, le bord du goban de l'autre) :
-- 9 pierres + 72 points de territoire = 81, soit la surface totale du goban.
push helpers.runTest "go_score : 9x9, le noir tient un côté (9 pierres + 72 points)", ->
  liste = {}
  for y = 1, 9
    liste[#liste + 1] = {9, y, 1}
  plateau = monter 9, liste
  s = Score\score plateau
  helpers.assertEqual s.pierres_noir, 9
  helpers.assertEqual s.pierres_blanc, 0
  helpers.assertEqual s.territoire_noir, 72, "72 cases vides bordées par le seul noir"
  helpers.assertEqual s.territoire_blanc, 0
  helpers.assertEqual s.noir, 81, "9 + 72"
  helpers.assertEqual s.blanc, 7.5
  helpers.assertEqual s.vainqueur, 1, "le noir gagne de 73,5"

push helpers.runTest "go_score : mêmes colonnes en 13 et 19 (n et n x (n-1))", ->
  for taille in *{13, 19}
    liste = {}
    for y = 1, taille
      liste[#liste + 1] = {taille, y, 1}
    s = Score\score monter(taille, liste)
    helpers.assertEqual s.pierres_noir, taille
    helpers.assertEqual s.territoire_noir, taille * (taille - 1)
    helpers.assertEqual s.noir, taille * taille, "tout le goban est noir"
    helpers.assertEqual s.blanc, 7.5

-- ------------------------------------------------------------------------------
-- Régions neutres (dame) et seki
-- ------------------------------------------------------------------------------

push helpers.runTest "go_score : région bordée par les deux couleurs = dame", ->
  -- Un noir en haut à gauche, un blanc en bas à droite : l'unique région vide
  -- (79 cases) touche les deux couleurs, elle n'est donc comptée par personne.
  plateau = monter 9, {{1, 1, 1}, {9, 9, 2}}
  regions = Score\regions plateau
  helpers.assertEqual #regions, 1, "une seule région vide"
  helpers.assertEqual #regions[1].cases, 79
  helpers.assertEqual regions[1].bordure[1], true, "bordée par du noir"
  helpers.assertEqual regions[1].bordure[2], true, "bordée par du blanc"
  s = Score\score plateau
  helpers.assertEqual s.pierres_noir, 1
  helpers.assertEqual s.pierres_blanc, 1
  helpers.assertEqual s.territoire_noir, 0
  helpers.assertEqual s.territoire_blanc, 0
  helpers.assertEqual s.noir, 1
  helpers.assertEqual s.blanc, 8.5, "1 pierre + 7,5 de komi"
  helpers.assertEqual s.vainqueur, 2

push helpers.runTest "go_score : seki simple, seule la région exclusive est comptée", ->
  -- Trois regions fermees, chacune d'une seule case :
  --   (3,3) entouree de 4 pierres noires   -> 1 point noir
  --   (7,7) entouree de 4 pierres blanches -> 1 point blanc
  --   (1,9) entouree de 1 noir + 1 blanc  -> dame, 0 point (au coin, elle n'a
  --                                          que ces deux voisins)
  -- Les pierres sont espacees pour qu'aucune autre case ne se retrouve isolee.
  -- Pierres posees : 5 noires, 5 blanches.
  plateau = monter 9, {
    {2, 3, 1}, {4, 3, 1}, {3, 2, 1}, {3, 4, 1}, {1, 8, 1}
    {6, 7, 2}, {8, 7, 2}, {7, 6, 2}, {7, 8, 2}, {2, 9, 2}}
  regions = Score\regions plateau
  petites = 0
  exclusives = 0
  for r in *regions
    continue unless #r.cases == 1
    petites += 1
    exclusives += 1 if r.bordure[1] ~= r.bordure[2]
  helpers.assertEqual petites, 3, "trois regions fermees d'une case"
  helpers.assertEqual #regions, 4, "les trois enceintes plus le grand reste"
  helpers.assertEqual exclusives, 2, "deux regions exclusives, une dame"
  s = Score\score plateau
  helpers.assertEqual s.pierres_noir, 5
  helpers.assertEqual s.pierres_blanc, 5
  helpers.assertEqual s.territoire_noir, 1
  helpers.assertEqual s.territoire_blanc, 1
  helpers.assertEqual s.noir, 6, "5 pierres + 1 point"
  helpers.assertEqual s.blanc, 13.5, "5 pierres + 1 point + 7,5"
  helpers.assertEqual s.vainqueur, 2

-- ------------------------------------------------------------------------------
-- Pierres mortes
-- ------------------------------------------------------------------------------

-- Deux pierres blanches au milieu du territoire noir. Tant qu'elles sont la,
-- elles bordent la grande région : celle-ci est alors une dame (bordée par les
-- deux couleurs) et le noir n'a aucun territoire.
cote_noir = ->
  liste = {}
  for y = 1, 9
    liste[#liste + 1] = {9, y, 1}
  liste

push helpers.runTest "go_score : pierres blanches vivantes dans le territoire noir rendent la région neutre", ->
  liste = cote_noir!
  liste[#liste + 1] = {7, 3, 2}
  liste[#liste + 1] = {7, 4, 2}
  s = Score\score monter(9, liste)
  helpers.assertEqual s.pierres_noir, 9
  helpers.assertEqual s.pierres_blanc, 2
  helpers.assertEqual s.territoire_noir, 0, "la région touche aussi le blanc"
  helpers.assertEqual s.territoire_blanc, 0
  helpers.assertEqual s.noir, 9
  helpers.assertEqual s.blanc, 9.5

push helpers.runTest "go_score : pierres mortes retirées, leurs cases deviennent du territoire noir", ->
  liste = cote_noir!
  liste[#liste + 1] = {7, 3, 2}
  liste[#liste + 1] = {7, 4, 2}
  plateau = monter 9, liste
  morts = {{7, 3}, {7, 4}}
  -- Le retrait seul ne suffit pas : le décompte doit voir le plateau vidé.
  copie = Score\sans_morts plateau, morts
  helpers.assertEqual copie[3][7], 0, "la pierre morte est retirée"
  helpers.assertEqual copie[4][7], 0
  helpers.assertEqual copie[9][9], 1, "les pierres vivantes restent"
  helpers.assertEqual #copie[3], 9
  s = Score\score plateau, 7.5, morts
  helpers.assertEqual s.pierres_noir, 9
  helpers.assertEqual s.pierres_blanc, 0, "les pierres mortes ne comptent pas"
  helpers.assertEqual s.territoire_noir, 72, "les 2 cases rendues Integrent le territoire"
  helpers.assertEqual s.territoire_blanc, 0
  helpers.assertEqual s.noir, 81
  helpers.assertEqual s.blanc, 7.5
  helpers.assertEqual s.vainqueur, 1

push helpers.runTest "go_score : sans_morts ne modifie pas le plateau passe en argument", ->
  liste = cote_noir!
  liste[#liste + 1] = {7, 3, 2}
  plateau = monter 9, liste
  avant = goban 9
  for y = 1, 9
    for x = 1, 9
      avant[y][x] = plateau[y][x]
  -- Le decompte lui-meme ne doit pas non plus toucher au plateau.
  Score\score plateau, 7.5, {{7, 3}, {7, 4}}
  for y = 1, 9
    for x = 1, 9
      helpers.assertEqual plateau[y][x], avant[y][x], "case #{x},#{y} inchangee"
  Score\sans_morts plateau, {{7, 3}, {7, 4}}
  helpers.assertEqual plateau[3][7], 2, "l'argument est intact apres sans_morts"
  helpers.assertEqual #plateau[3], 9, "les lignes gardent leur taille"
  sans = Score\sans_morts plateau
  helpers.assertEqual sans[3][7], 2, "sans liste de morts, rien n'est retire"
  helpers.assertFalse sans == plateau, "sans_morts renvoie bien une copie"

-- ------------------------------------------------------------------------------
-- Komi et vainqueur
-- ------------------------------------------------------------------------------

push helpers.runTest "go_score : komi entier donnant l'égalité, vainqueur 0", ->
  -- Le noir tient la colonne 9 (9 pierres + 72 points = 81), le blanc rien.
  -- Un komi ENTIER de 81 remet les comptes à égalité ; 80,5 les départage.
  liste = {}
  for y = 1, 9
    liste[#liste + 1] = {9, y, 1}
  plateau = monter 9, liste
  s = Score\score plateau, 81
  helpers.assertEqual s.pierres_noir, 9
  helpers.assertEqual s.territoire_noir, 72
  helpers.assertEqual s.territoire_blanc, 0
  helpers.assertEqual s.noir, 81
  helpers.assertEqual s.blanc, 81, "komi entier de 81"
  helpers.assertEqual s.vainqueur, 0, "égalité"
  -- Un demi-point de plus suffit à départager : le blanc l'emporte de 0,5.
  s = Score\score plateau, 81.5
  helpers.assertEqual s.blanc, 81.5
  helpers.assertEqual s.vainqueur, 2
  s = Score\score plateau, 0
  helpers.assertEqual s.vainqueur, 1, "sans komi, le noir gagne"

push helpers.runTest "go_score : une pierre isolée en bord de goban prend toute la région", ->
  -- Règle chinoise à la lettre : le bord du goban n'est pas une bordure de
  -- couleur. Une pierre noire au coin laisse une région vide bordée du seul
  -- noir : 1 pierre + 80 cases = 81, toute la surface.
  plateau = monter 9, {{1, 1, 1}}
  s = Score\score plateau
  helpers.assertEqual s.pierres_noir, 1
  helpers.assertEqual s.territoire_noir, 80
  helpers.assertEqual s.noir, 81
  helpers.assertEqual s.blanc, 7.5
  helpers.assertEqual s.vainqueur, 1

push helpers.runTest "go_score : komi par defaut de 7,5 sur les trois tailles", ->
  for taille in *{9, 13, 19}
    s = Score\score goban(taille)
    helpers.assertEqual s.noir, 0, "#{taille} : le noir n'a rien"
    helpers.assertEqual s.blanc, 7.5, "#{taille} : komi de 7,5 par defaut"
    helpers.assertEqual s.blanc - s.pierres_blanc - s.territoire_blanc, 7.5
    helpers.assertEqual s.vainqueur, 2

push helpers.runTest "go_score : le komi s'ajoute au blanc, jamais au noir", ->
  for komi in *{0, 0.5, 7.5, 9}
    plateau = monter 9, {{1, 1, 1}, {9, 9, 2}}
    s = Score\score plateau, komi
    helpers.assertEqual s.noir, 1, "le score du noir ne depend pas du komi"
    helpers.assertEqual s.blanc, 1 + komi

push helpers.runTest "go_score : le vainqueur suit les totaux", ->
  plateau_noir = monter 9, {{1, 1, 1}}
  plateau_blanc = monter 9, {{1, 1, 2}}
  helpers.assertEqual (Score\score plateau_noir, 0).vainqueur, 1
  helpers.assertEqual (Score\score plateau_blanc, 0).vainqueur, 2

-- ------------------------------------------------------------------------------
-- regions / sans_morts : details
-- ------------------------------------------------------------------------------

push helpers.runTest "go_score : regions renvoie les cases et la bordure de chacune", ->
  plateau = monter 9, {{3, 4, 1}, {5, 4, 1}, {4, 3, 1}, {4, 5, 1}}
  regions = Score\regions plateau
  helpers.assertEqual #regions, 2, "l'enceinte et le grand reste"
  trouvee = nil
  for r in *regions
    if #r.cases == 1 and r.cases[1][1] == 4 and r.cases[1][2] == 4
      trouvee = r
  helpers.assertTrue trouvee ~= nil, "la case enclosee est une region a part entiere"
  helpers.assertEqual trouvee.bordure[1], true
  helpers.assertEqual trouvee.bordure[2], false, "aucune pierre blanche autour"
  for r in *regions
    for {x, y} in *r.cases
      helpers.assertEqual plateau[y][x], 0, "les regions ne contiennent que du vide"

push helpers.runTest "go_score : la bordure d'une region touche toutes les pierres voisines", ->
  -- Une seule pierre blanche au centre : la grande région est bordée des deux
  -- côtés, et chaque pierre voisine est bien prise en compte.
  plateau = monter 9, {{5, 5, 2}}
  regions = Score\regions plateau
  helpers.assertEqual #regions, 1
  helpers.assertEqual #regions[1].cases, 80
  helpers.assertEqual regions[1].bordure[1], false, "aucune pierre noire"
  helpers.assertEqual regions[1].bordure[2], true

push helpers.runTest "go_score : les regions de deux plateaux de tailles differentes se comptent juste", ->
  for taille in *{9, 13, 19}
    total = 0
    for r in *Score\regions goban(taille)
      total += #r.cases
    helpers.assertEqual total, taille * taille, "#{taille} : toutes les cases vides"

os.exit 1 if not helpers.report results
print "All tests passed"
-- test/test_go_logique.moon
-- Logique pure du Go (lot 1) : captures, suicide, superko positionnel,
-- passages, journal, rejeu, export/import et sauvegarde.
--
-- Notation : colonnes a..t SANS le 'i', rangee 1 EN BAS. Sur le plateau
-- moteur (x = 1..taille de gauche a droite, y = 1..taille de haut en bas), la
-- rangee vaut taille + 1 - y. Les cases nommees directement dans les
-- scenarios ci-dessous sont donNEes en coordonnees moteur pour rester lisibles
-- (la notation est verifiee separement).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
import concat from table
import gsub from string

Go = require "bg_go"

results = {}
push = (v) -> results[#results + 1] = v

SAV = "./tests/tmp/go.sav"
os.execute "mkdir -p tests/tmp"

-- Pose directement des pierres (scenario) : pierre 1 = noir, 2 = blanc.
poser = (liste) ->
  for {x, y, c} in *liste
    Go.plateau[y][x] = c
  -- La position obtenue a la main a ete vue : elle compte pour le superko.
  Go.vues[Go\cle!] = true
  true

-- Coordonnees moteur de la notation "d4" sur un goban de taille n.

-- ------------------------------------------------------------------------------
-- Depart de partie
-- ------------------------------------------------------------------------------

push helpers.runTest "go : commencer 9 par defaut, vide, les noirs commencent", ->
  Go\commencer!
  helpers.assertEqual Go.taille, 9
  helpers.assertEqual Go.joueur, 1, "les noirs commencent"
  helpers.assertEqual #Go.plateau, 9
  helpers.assertEqual #Go.plateau[1], 9
  plateau = Go.plateau
  for ligne in *plateau
    for cellule in *ligne
      helpers.assertEqual cellule, 0, "plateau vide"
  helpers.assertEqual Go.captures[1], 0
  helpers.assertEqual Go.captures[2], 0
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 0
  helpers.assertFalse Go\deux_passes!

push helpers.runTest "go : tailles 9, 13 et 19", ->
  for taille in *{9, 13, 19}
    Go\commencer taille
    helpers.assertEqual Go.taille, taille
    helpers.assertEqual #Go.plateau, taille
    helpers.assertEqual Go.plateau[taille][taille], 0, "la case existe et est vide"
    helpers.assertTrue Go\verifier_coup 1, 1
    helpers.assertTrue Go\verifier_coup taille, taille

-- ------------------------------------------------------------------------------
-- Notation
-- ------------------------------------------------------------------------------

push helpers.runTest "go : nom de case sans la lettre i, rangee 1 en bas", ->
  Go\commencer 19
  colonnes = {}
  for x = 1, 19
    colonnes[x] = Go\lettre x
  attendues = ""
  for i = 1, 10
    attendues ..= colonnes[i]
  helpers.assertEqual attendues, "abcdefghjk", "colonnes 1..10 sans le i"
  helpers.assertEqual colonnes[19], "t"
  nom = Go\nom_case 4, 1
  helpers.assertEqual nom, "d19", "y = 1 est la rangee du haut"
  nom = Go\nom_case 4, 19
  helpers.assertEqual nom, "d1", "y = 19 est la rangee du bas"
  nom = Go\nom_case 9, 1
  helpers.assertEqual nom, "j19", "colonne 9 -> j"
  x, y = Go\case "j19"
  helpers.assertEqual x, 9
  helpers.assertEqual y, 1
  helpers.assertEqual (select 2, Go\case "d4"), 19 - 4 + 1
  helpers.assertEqual (Go\case "i4"), nil, "la lettre i n'existe pas"
  helpers.assertEqual (Go\case "z9"), nil, "hors plateau"
  helpers.assertEqual (Go\case "d99"), nil, "rangee hors plateau"
  helpers.assertEqual (Go\case "n'importe quoi"), nil

push helpers.runTest "go : le coup journalise porte le bon nom", ->
  Go\commencer 9
  Go\placer 4, 6 -- rangee 4
  helpers.assertEqual Go\coups![1], "d4"
  Go\passer!
  Go\placer 5, 6 -- rangee 4
  helpers.assertEqual table.concat(Go\coups!, ","), "d4,pass,e4"

-- ------------------------------------------------------------------------------
-- Captures
-- ------------------------------------------------------------------------------

push helpers.runTest "go : capture simple d'une pierre", ->
  Go\commencer 9
  poser {{2, 2, 1}, {2, 3, 2}, {1, 2, 2}, {3, 2, 2}}
  Go.joueur = 2
  cases, lib = Go\groupe 2, 2
  helpers.assertEqual #cases, 1
  helpers.assertEqual #lib, 1, "la pierre noir est en atari"
  helpers.assertTrue Go\verifier_coup 2, 1
  Go\placer 2, 1
  helpers.assertEqual Go.plateau[2][2], 0, "la pierre est capturee"
  helpers.assertEqual Go.captures[2], 1, "un point pour les blancs"
  helpers.assertEqual Go.captures[1], 0
  helpers.assertEqual Go.joueur, 1

push helpers.runTest "go : capture d'un groupe de trois pierres dans un coin", ->
  Go\commencer 9
  poser {{1, 1, 1}, {2, 1, 1}, {1, 2, 1}, {3, 1, 2}, {1, 3, 2}}
  Go.joueur = 2
  cases, lib = Go\groupe 1, 1
  helpers.assertEqual #cases, 3
  helpers.assertEqual #lib, 1, "une seule liberte"
  Go\placer 2, 2
  helpers.assertEqual Go.plateau[1][1], 0
  helpers.assertEqual Go.plateau[1][2], 0
  helpers.assertEqual Go.plateau[2][1], 0
  helpers.assertEqual Go.captures[2], 3, "trois pierres prises au coin"

push helpers.runTest "go : capture de quatre groupes par un seul coup", ->
  Go\commencer 9
  poser {{4, 5, 1}, {6, 5, 1}, {5, 4, 1}, {5, 6, 1}
    {3, 5, 2}, {4, 4, 2}, {4, 6, 2}, {6, 4, 2}, {6, 6, 2}
    {7, 5, 2}, {5, 3, 2}, {5, 7, 2}}
  Go.joueur = 2
  helpers.assertTrue Go\verifier_coup 5, 5
  Go\placer 5, 5
  helpers.assertEqual Go.plateau[5][4], 0
  helpers.assertEqual Go.plateau[5][6], 0
  helpers.assertEqual Go.plateau[4][5], 0
  helpers.assertEqual Go.plateau[6][5], 0
  helpers.assertEqual Go.captures[2], 4, "quatre pierres, quatre groupes"

push helpers.runTest "go : la capture est comptee par le camp qui la fait", ->
  Go\commencer 9
  poser {{2, 2, 2}, {1, 2, 1}, {3, 2, 1}, {2, 1, 1}}
  Go.joueur = 1
  helpers.assertEqual #select(2, Go\groupe 2, 2), 1, "pierre blanche en atari"
  Go\placer 2, 3
  helpers.assertEqual Go.plateau[2][2], 0, "pierre blanche capturee"
  helpers.assertEqual Go.captures[1], 1
  helpers.assertEqual Go.captures[2], 0

-- ------------------------------------------------------------------------------
-- Suicide
-- ------------------------------------------------------------------------------

push helpers.runTest "go : suicide refuse", ->
  Go\commencer 9
  poser {{4, 4, 1}, {6, 4, 1}, {5, 3, 1}, {5, 5, 1}}
  Go.joueur = 2
  ok, raison = Go\verifier_coup 5, 4
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "suicide"
  helpers.assertEqual Go\placer 5, 4
  helpers.assertEqual Go.plateau[4][5], 0
  helpers.assertEqual Go.joueur, 2, "le joueur ne change pas"
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 0

push helpers.runTest "go : suicide autorise parce qu'il capture", ->
  Go\commencer 9
  -- pierre noire en atari dont la seule liberte est la case jouee
  poser {{4, 5, 1}, {3, 5, 2}, {4, 4, 2}, {4, 6, 2}
    -- groupe noir vivant autour
    {6, 4, 1}, {6, 5, 1}, {6, 6, 1}, {5, 3, 1}, {5, 6, 1}}
  Go.joueur = 2
  helpers.assertEqual #select(2, Go\groupe 4, 5), 1, "la pierre noir est en atari"
  helpers.assertTrue Go\verifier_coup 5, 5
  Go\placer 5, 5
  helpers.assertEqual Go.plateau[5][4], 0, "la pierre en atari est capturee"
  helpers.assertEqual Go.captures[2], 1
  cases, lib = Go\groupe 5, 5
  helpers.assertTrue #lib > 0, "la pierre blanche a des libertes"

push helpers.runTest "go : case occupee refusee", ->
  Go\commencer 9
  Go\placer 5, 5
  ok, raison = Go\verifier_coup 5, 5
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "occupée"
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 1

-- ------------------------------------------------------------------------------
-- Ko et superko
-- ------------------------------------------------------------------------------

-- Pose le canon classique du ko : la pierre blanche (7,5) est en atari sur la
-- case (8,5) ; en posant (8,5) le noir la capture et se retrouve lui-meme en
-- atari sur (7,5) : la recopie immediate recree la position precedente.
poser_ko = ->
  Go\commencer 9
  poser {{7, 4, 1}, {8, 4, 2}, {6, 5, 1}, {7, 5, 2}, {9, 5, 2}
    {7, 6, 1}, {8, 6, 2}}
  Go

push helpers.runTest "go : ko — la prise est jouee, la recopie refusee", ->
  poser_ko!
  Go.joueur = 1
  helpers.assertEqual #select(2, Go\groupe 7, 5), 1, "la pierre blanche est en atari"
  helpers.assertTrue Go\verifier_coup 8, 5
  Go\placer 8, 5
  helpers.assertEqual Go.plateau[5][7], 0, "pierre blanche capturee"
  Go.joueur = 2
  ok, raison = Go\verifier_coup 7, 5
  helpers.assertEqual ok, nil, "la recopie immediate est interdite"
  helpers.assertEqual raison, "ko"
  helpers.assertEqual Go\placer 7, 5

push helpers.runTest "go : ko — la recopie devient legale apres un autre coup", ->
  poser_ko!
  Go.joueur = 1
  Go\placer 8, 5
  Go.joueur = 2
  Go\placer 1, 1 -- menace de ko
  Go.joueur = 1
  Go\placer 9, 9
  Go.joueur = 2
  helpers.assertTrue Go\verifier_coup 7, 5
  Go\placer 7, 5
  helpers.assertEqual Go.plateau[5][8], 0, "le noir est capture a son tour"
  helpers.assertEqual Go.captures[1], 1, "un point au noir (prise du ko)"
  helpers.assertEqual Go.captures[2], 1, "un point au blanc (reprise du ko)"

-- Deux formes de ko disjointes sur le meme goban : en A la pierre a capturer
-- est blanche (ko Capture par le noir), en B elle est noire (capture par le
-- blanc). Quatre coups restituent exactement la position de depart.
poser_deux_ko = ->
  Go\commencer 9
  poser {{7, 4, 1}, {8, 4, 2}, {6, 5, 1}, {7, 5, 2}, {9, 5, 2}
    {7, 6, 1}, {8, 6, 2}
    {2, 1, 2}, {3, 1, 1}, {1, 2, 2}, {2, 2, 1}, {4, 2, 1}
    {2, 3, 2}, {3, 3, 1}}
  Go

push helpers.runTest "go : superko positionnel (reprise de toute la position)", ->
  poser_deux_ko!
  apres_a = nil
  Go\placer 8, 5 -- le noir prend le ko A
  apres_a = Go\cle!
  helpers.assertTrue Go\verifier_coup 3, 2, "le blanc prend le ko B"
  Go\placer 3, 2
  ok, raison = Go\verifier_coup 2, 2
  helpers.assertEqual ok, nil, "le coup recreate une position deja vue"
  helpers.assertEqual raison, "ko", "superko positionnel, pas seulement le ko simple"
  helpers.assertEqual Go\cle! ~= apres_a, true, "rien n'a ete joue"
  Go\placer 9, 1 -- coup neutre
  helpers.assertTrue Go\verifier_coup 7, 5, "le blanc reprend le ko A"
  Go\placer 7, 5
  helpers.assertEqual Go.joueur, 1, "trait au noir"
  helpers.assertTrue Go\verifier_coup 2, 2, "la reprise du ko B redevient legale"
  Go\placer 2, 2
  helpers.assertEqual Go.plateau[2][2], 1, "pierre noire posee"
  helpers.assertEqual Go.plateau[2][3], 0, "la pierre blanche du ko B est capturee"

push helpers.runTest "go : chaque coup memorise la position resultante", ->
  Go\commencer 9
  poser {{2, 2, 1}, {3, 2, 1}, {2, 3, 1}, {3, 3, 2}, {2, 1, 2}, {1, 2, 2}}
  Go.joueur = 2
  helpers.assertTrue Go\verifier_coup 1, 1
  avant = Go\cle!
  Go\placer 1, 1
  apres = Go\cle!
  helpers.assertTrue Go.vues[avant], "la position precedente reste memorisee"
  helpers.assertTrue Go.vues[apres], "la position resultante est memorisee"
  ok, raison = Go\verifier_coup 1, 1
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "occupée"

-- ------------------------------------------------------------------------------
-- Groupes
-- ------------------------------------------------------------------------------

push helpers.runTest "go : groupe et libertes", ->
  Go\commencer 9
  poser {{4, 4, 1}, {5, 4, 1}, {4, 5, 1}}
  cases, lib = Go\groupe 4, 4
  helpers.assertEqual #cases, 3, "trois pierres connectees"
  for {x, y} in *cases
    helpers.assertEqual Go.plateau[y][x], 1
  libere = {}
  for {x, y} in *lib
    libere["#{x},#{y}"] = true
    helpers.assertEqual Go.plateau[y][x], 0, "une liberte est vide"
  for attendu in *{"6,4", "3,4", "5,3", "5,5", "4,3", "3,5", "4,6"}
    helpers.assertTrue libere[attendu], "liberte #{attendu}"
  helpers.assertEqual #lib, 7
  cases, lib = Go\groupe 1, 1
  helpers.assertEqual #cases, 0, "case vide : aucun groupe"
  helpers.assertEqual #lib, 0

-- ------------------------------------------------------------------------------
-- Passages
-- ------------------------------------------------------------------------------

push helpers.runTest "go : passer ecrit au journal et change le joueur", ->
  Go\commencer 9
  Go\passer!
  helpers.assertEqual Go.joueur, 2
  helpers.assertEqual Go\coups![1], "pass"
  helpers.assertEqual Go.camps[1], 1
  helpers.assertEqual Go\deux_passes!, false
  Go\passer!
  helpers.assertEqual Go.joueur, 1
  helpers.assertEqual table.concat(Go\coups!, ","), "pass,pass"
  helpers.assertEqual Go\deux_passes!, true
  helpers.assertEqual Go.camps[2], 2, "les camps alternent"
  Go\placer 5, 5
  helpers.assertEqual Go\deux_passes!, false, "un coup remet le compteur a zero"

push helpers.runTest "go : deux passes sont distinguishables d'un coup", ->
  Go\commencer 9
  Go\placer 5, 5
  Go\passer!
  helpers.assertFalse Go\deux_passes!
  Go\passer!
  helpers.assertEqual Go\deux_passes!, true
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 3

-- ------------------------------------------------------------------------------
-- Rejeu
-- ------------------------------------------------------------------------------

PARTIE = {"d4", "f3", "c3"}

push helpers.runTest "go : rejouer une liste valide", ->
  Go\commencer 9
  Go\placer 4, 6 -- d4
  Go\placer 6, 7 -- f3
  Go\placer 3, 7 -- c3
  aide = Go\exporter!
  liste = [nom for nom in *PARTIE]
  helpers.assertTrue Go\rejouer liste
  helpers.assertEqual #liste, 3, "rejouer ne consume pas la liste"
  helpers.assertEqual table.concat(Go\coups!, ","), "d4,f3,c3"
  helpers.assertEqual Go\exporter!, aide, "rejeu identique a la partie"
  helpers.assertEqual Go.joueur, 2, "trait rendu au bon joueur"

push helpers.runTest "go : rejouer avec passages", ->
  Go\commencer 9
  Go\placer 4, 6
  Go\passer!
  Go\passer!
  aide = Go\exporter!
  helpers.assertTrue Go\rejouer {"d4", "pass", "pass"}
  helpers.assertEqual table.concat(Go\coups!, ","), "d4,pass,pass"
  helpers.assertTrue Go\deux_passes!
  helpers.assertEqual Go\exporter!, aide

push helpers.runTest "go : rejouer renvoie le numero du coup illegal", ->
  Go\commencer 9
  ok, raison = Go\rejouer {"d4", "e5", "e5"}
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "coup illégal n°3 : e5"
  ok, raison = Go\rejouer {"d4", "z9"}
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "coup illégal n°2 : z9"
  ok, raison = Go\rejouer {"i5"}
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "coup illégal n°1 : i5"
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 0, "rien n'est conserve apres un echec"

push helpers.runTest "go : rejouer refuse une liste consommee", ->
  Go\commencer 9
  liste = {"d4", "f3"}
  helpers.assertTrue Go\rejouer liste
  helpers.assertTrue Go\rejouer liste, "la liste n'a pas ete consommee"
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 2

-- ------------------------------------------------------------------------------
-- Export / import
-- ------------------------------------------------------------------------------

push helpers.runTest "go : aller-retour export/import", ->
  Go\commencer 13
  Go\placer 4, 8
  Go\placer 5, 9
  Go\passer!
  aide = Go\exporter!
  texte = aide
  Go\commencer 9
  Go\placer 1, 1
  helpers.assertTrue Go\importer texte
  helpers.assertEqual Go.taille, 13
  helpers.assertEqual Go\exporter!, aide, "import/export idempotents"
  helpers.assertEqual table.concat(Go\coups!, ","), "d6,e5,pass"
  helpers.assertEqual Go.joueur, 2, "trait rendu au bon joueur"

push helpers.runTest "go : l'import retablit les positions vues (superko)", ->
  Go\commencer 9
  Go\placer 4, 6
  Go\placer 6, 7
  Go\passer!
  Go\placer 3, 7
  aide = Go\exporter!
  n_avant = 0
  for _k, v in pairs Go.vues
    n_avant += 1 if v
  helpers.assertTrue n_avant > 3, "des positions ont ete vues pendant la partie"
  Go\commencer 13
  helpers.assertTrue Go\importer aide
  n_apres = 0
  for _k, v in pairs Go.vues
    n_apres += 1 if v
  helpers.assertEqual n_apres, n_avant, "l'import rejoue le journal et reconstruit les vues"

push helpers.runTest "go : import refuse un texte invalide", ->
  Go\commencer 9
  helpers.assertFalse Go\importer nil
  helpers.assertFalse Go\importer ""
  helpers.assertFalse Go\importer "pas un export"
  helpers.assertFalse Go\importer "9\n1\n0 0\n\n000000000\n000000000\n"
  faux_texte = "10\n1\n0 0\n\n" .. ("000000000\n") .. ("000000000\n")
  helpers.assertFalse Go\importer faux_texte, "taille inconnue"
  helpers.assertEqual Go.taille, 9, "la partie est restee jouable"

-- ------------------------------------------------------------------------------
-- Sauvegarde
-- ------------------------------------------------------------------------------

push helpers.runTest "go : sauver/charger", ->
  os.remove SAV
  poser_ko!
  Go.joueur = 1
  Go\placer 8, 5
  Go\passer!
  aide = Go\exporter!
  Go\sauver!
  Go\commencer 13
  Go\placer 1, 1
  Go\charger!
  helpers.assertEqual Go.taille, 9
  helpers.assertEqual Go\exporter!, aide
  helpers.assertEqual table.concat(Go\coups!, ","), "h5,pass"
  helpers.assertEqual Go.captures[1], 1, "les captures sont restituees"
  helpers.assertEqual Go.joueur, 1, "trait apres la reprise et le passage"
  os.remove SAV

push helpers.runTest "go : fichier illisible -> partie neuve 9x9", ->
  os.remove SAV
  if f = io.open SAV, "w"
    f\write "ligne parasite\n"
    f\close!
  Go\commencer 13
  Go\placer 1, 1
  Go\charger!
  helpers.assertEqual Go.taille, 9, "partie neuve"
  helpers.assertEqual #Go.plateau, 9
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 0
  helpers.assertEqual Go.joueur, 1
  helpers.assertTrue Go\verifier_coup 1, 1
  os.remove SAV

-- ------------------------------------------------------------------------------
-- Partie neuve : l'export doit avoir un journal vide lisible
-- ------------------------------------------------------------------------------

push helpers.runTest "go : aller-retour export/import d'une partie neuve (9, 13, 19)", ->
  for taille in *{9, 13, 19}
    Go\commencer taille
    aide = Go\exporter!
    Go\placer 1, 1 -- on casse l'etat courant
    Go\commencer 9
    helpers.assertTrue Go\importer aide, "partie neuve #{taille} : import vrai"
    helpers.assertEqual Go.taille, taille, "la taille est conservee"
    helpers.assertEqual Go\exporter!, aide, "aller-retour fidele"
    n_coups = Go\coups!
    helpers.assertEqual #n_coups, 0, "journal vide"
    helpers.assertEqual Go.joueur, 1, "les noirs commencent"
    helpers.assertEqual Go.captures[1], 0
    helpers.assertEqual Go.captures[2], 0

push helpers.runTest "go : annulation du premier coup (import de la partie neuve)", ->
  Go\commencer 13
  aide = Go\exporter!
  Go\placer 4, 8
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 1
  helpers.assertTrue Go\importer aide, "retour a la partie neuve"
  helpers.assertEqual Go.taille, 13
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 0, "le coup a ete annule"
  helpers.assertEqual Go\exporter!, aide

push helpers.runTest "go : sauver/charger une partie neuve en 13x13", ->
  os.remove SAV
  Go\commencer 13
  aide = Go\exporter!
  Go\sauver!
  Go\commencer 9
  Go\placer 5, 5
  Go\charger!
  helpers.assertEqual Go.taille, 13, "la taille 13 est conservee au rechargement"
  helpers.assertEqual Go\exporter!, aide
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 0
  os.remove SAV

push helpers.runTest "go : verifier_coup ne touche pas les captures", ->
  Go\commencer 9
  poser {{2, 2, 1}, {2, 3, 2}, {1, 2, 2}, {3, 2, 2}}
  Go.joueur = 2
  helpers.assertTrue Go\verifier_coup 2, 1, "la prise est simulee"
  helpers.assertEqual Go.captures[2], 0, "aucune capture comptee tant que le coup n'est pas joue"
  Go\placer 2, 1
  helpers.assertEqual Go.captures[2], 1

push helpers.runTest "go : un import invalide ne laisse pas l'etat a moitie modifie", ->
  Go\commencer 9
  Go\placer 4, 6
  Go\placer 6, 7
  avant = Go\exporter!
  rangees = ""
  for _ = 1, 9
    rangees ..= "000000000\n"
  mauvais = "9\n1\n0 0\nd4,d4\n" .. rangees
  helpers.assertFalse Go\importer mauvais, "le coup repete est refuse"
  helpers.assertEqual Go\exporter!, avant, "la partie en cours est intacte"
  n_coups = Go\coups!
  helpers.assertEqual #n_coups, 2, "le rejeu n'a pas ete conserve"

push helpers.runTest "go : un journal de nom invalide laisse la partie intacte", ->
  Go\commencer 9
  Go\placer 4, 6
  avant = Go\exporter!
  helpers.assertFalse Go\importer (gsub(avant, "d4", "z9")), "nom hors plateau"
  helpers.assertEqual Go\exporter!, avant
  helpers.assertFalse Go\importer (gsub(avant, "d4", "i4")), "la lettre i n'existe pas"
  helpers.assertEqual Go\exporter!, avant

push helpers.runTest "go : un joueur illicile est refuse", ->
  Go\commencer 9
  aide = Go\exporter!
  for faux_joueur in *{"0", "3", "x", ""}
    faux = gsub(aide, "^(%d\n)%d", "%1" .. faux_joueur)
    helpers.assertFalse Go\importer faux, "joueur #{faux_joueur} refuse"
  helpers.assertEqual Go\exporter!, aide, "la partie est intacte"

-- ------------------------------------------------------------------------------
-- verifier_coup SANS COPIE : l'etat doit etre rendu exactement a son entree
-- ------------------------------------------------------------------------------

-- Ancienne implementation par copie, gardee ici comme reference de comportement
-- (les resultats des deux versions doivent etre identiques coup pour coup).
verifier_ref = (x, y) ->
  return nil, "hors plateau" unless Go\dans_plateau x, y
  return nil, "occupée" if Go.plateau[y][x] ~= 0
  sauvegarde = Go.plateau
  Go.plateau = Go\copier!
  Go.plateau[y][x] = Go.joueur
  Go\retirer x, y
  _, lib = Go\groupe x, y
  if #lib == 0
    Go.plateau = sauvegarde
    return nil, "suicide"
  deja = Go.vues[Go\cle!]
  Go.plateau = sauvegarde
  return nil, "ko" if deja
  true

push helpers.runTest "go : verifier_coup en place — une prise (meme multiple) est totalement annulee", ->
  for scenario in *{1, 2}
    Go\commencer 9
    cible = nil
    if scenario == 1
      poser {{2, 2, 1}, {2, 3, 2}, {1, 2, 2}, {3, 2, 2}}
      cible = {2, 1}
    else
      -- Quatre groupes distincts, quatre coins a remettre.
      poser {{4, 5, 1}, {6, 5, 1}, {5, 4, 1}, {5, 6, 1}
        {3, 5, 2}, {4, 4, 2}, {4, 6, 2}, {6, 4, 2}, {6, 6, 2}
        {7, 5, 2}, {5, 3, 2}, {5, 7, 2}}
      cible = {5, 5}
    Go.joueur = 2
    avant = Go\exporter!
    cle = Go\cle!
    n_vues = 0
    for _k, v in pairs Go.vues
      n_vues += 1 if v
    ok, raison = Go\verifier_coup cible[1], cible[2]
    helpers.assertTrue ok, "scenario #{scenario} : la prise est legale"
    helpers.assertEqual raison, nil
    helpers.assertEqual Go\exporter!, avant, "scenario #{scenario} : plateau, captures et journal rendus"
    helpers.assertEqual Go\cle!, cle, "scenario #{scenario} : cle rendue"
    n_apres = 0
    for _k, v in pairs Go.vues
      n_apres += 1 if v
    helpers.assertEqual n_apres, n_vues, "scenario #{scenario} : aucune position ajoutee"
    helpers.assertTrue (Go\verifier_coup cible[1], cible[2]), "scenario #{scenario} : verification reiterable"
    helpers.assertEqual Go\exporter!, avant, "scenario #{scenario} : rien n'a bouge au second appel"

push helpers.runTest "go : verifier_coup en place — un suicide est totalement annule", ->
  Go\commencer 9
  poser {{4, 4, 1}, {6, 4, 1}, {5, 3, 1}, {5, 5, 1}}
  Go.joueur = 2
  avant = Go\exporter!
  cle = Go\cle!
  ok, raison = Go\verifier_coup 5, 4
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "suicide"
  helpers.assertEqual Go\exporter!, avant, "plateau, captures et journal rendus"
  helpers.assertEqual Go\cle!, cle, "cle rendue"
  helpers.assertEqual Go.plateau[4][5], 0, "la pierre simulee a ete enlevee"

push helpers.runTest "go : verifier_coup en place — un ko refuse est totalement annule", ->
  poser_ko!
  Go.joueur = 1
  Go\placer 8, 5
  Go.joueur = 2
  avant = Go\exporter!
  cle = Go\cle!
  ok, raison = Go\verifier_coup 7, 5
  helpers.assertEqual ok, nil
  helpers.assertEqual raison, "ko"
  helpers.assertEqual Go\exporter!, avant, "plateau, captures et journal rendus"
  helpers.assertEqual Go\cle!, cle, "cle rendue"
  helpers.assertEqual (Go\verifier_coup 7, 5), nil, "le ko reste refuse au second appel"
  helpers.assertEqual Go\exporter!, avant, "rien n'a bouge au second appel"

push helpers.runTest "go : verifier_coup en place — 200 coups d'une partie aleatoire 9x9 identiques a la reference par copie", ->
  math.randomseed 20261124
  Go\commencer 9
  joues = 0
  for tour = 1, 200
    x = math.random 1, 9
    y = math.random 1, 9
    avant = Go\exporter!
    ok, raison = Go\verifier_coup x, y
    helpers.assertEqual Go\exporter!, avant, "tour #{tour} : l'etat a change"
    ok_ref, raison_ref = verifier_ref x, y
    helpers.assertEqual Go\exporter!, avant, "tour #{tour} : la reference a change l'etat"
    helpers.assertEqual ok, ok_ref, "tour #{tour} (#{x},#{y}) : resultat"
    helpers.assertEqual raison, raison_ref, "tour #{tour} (#{x},#{y}) : raison"
    if ok
      Go\placer x, y
      joues += 1
    else if math.random(1, 6) == 1
      Go\passer!
  helpers.assertTrue joues > 50, "une vraie partie s'est jouee (#{joues} coups)"

os.exit 1 if not helpers.report results
print "All tests passed"
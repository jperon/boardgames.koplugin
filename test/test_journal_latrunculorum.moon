-- test/test_journal_latrunculorum.moon
-- Journal des coups du latrunculorum : codage d'un coup, enregistrement a son
-- achèvement (taps humains ET coup machine), retrait comme coup a part
-- entière, « Dernier coup : … », `rejouer!`o`coups!` = identité, annulation,
-- sauvegarde / rechargement, et disparition du retournement.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
Latrunculorum = require "ai_latrunculorum"
Notation = require "bg_notation"
Ui = require "board_games_latrunculorum"
Logique = Ui.Logique
def = Ui.def

results = {}
push = (v) -> results[#results + 1] = v

idx = (x, y) -> (y - 1) * 8 + x
nom = (x, y) -> Notation.nom x, y, 8, false

-- Position phase 2 construite a la main. codes : 1/2 actives, 3/4 marquees.
construire = (specs, trait) ->
  j = Latrunculorum.nouveau!
  j.phase = 2
  j.pp = {20, 20}
  for s in *specs
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = trait
  j\recalculer_hachage!
  Logique.nouvelle!
  etat = Logique.nouvelle!
  etat.jeu = j
  etat

DOSSIER = (require "datastorage")\getDataDir!
SAV = "#{DOSSIER}/latrunculorum_machine.sav"
os.execute "mkdir -p tests/tmp"

-- 1. Pose (phase 1) : le coup est journalise a son achevement, avec son camp ;
--    un tap refuse n'ecrit rien.
push helpers.runTest "journal latrunculorum : pose (phase 1) et refus sans ecriture", ->
  etat = Logique.nouvelle!
  helpers.assertEqual #etat.journal, 0, "journal vide au depart"
  r = Logique.tap etat, 4, 4
  helpers.assertTrue r.joue, "pose jouee"
  helpers.assertEqual #etat.journal, 1, "un coup journalise"
  helpers.assertEqual etat.journal[1], nom(4, 4), "codage = nom de la case"
  helpers.assertEqual etat.camps[1], 1, "camp des blancs"
  r2 = Logique.tap etat, 4, 4
  helpers.assertFalse r2.joue, "pose refusee (case occupee)"
  helpers.assertEqual #etat.journal, 1, "le refus n'ecrit rien"

-- 2. Deplacement (phase 2) : codage « depart + arrivee ».
push helpers.runTest "journal latrunculorum : deplacement (a2a3)", ->
  etat = construire {{1, 1, 1}, {7, 7, 1}, {1, 8, 2}, {8, 1, 2}, {8, 8, 2}}, 1
  Logique.tap etat, 1, 1
  helpers.assertEqual #etat.journal, 0, "la selection n'ecrit rien"
  r = Logique.tap etat, 2, 1
  helpers.assertTrue r.joue, "deplacement joue"
  helpers.assertEqual etat.journal[1], "#{nom(1, 1)}#{nom(2, 1)}", "codage depart+arrivee"
  helpers.assertEqual etat.camps[1], 1, "camp des blancs"

-- 3. Saut : meme codage qu'un deplacement (« le saut est determine par la
--    geometrie »).
push helpers.runTest "journal latrunculorum : saut (meme codage qu'un deplacement)", ->
  etat = construire {{1, 1, 1}, {2, 1, 1}, {7, 7, 1}, {1, 8, 2}, {8, 1, 2}, {8, 8, 2}}, 1
  Logique.tap etat, 1, 1
  r = Logique.tap etat, 3, 1
  helpers.assertTrue r.joue, "saut joue"
  helpers.assertEqual etat.journal[1], "#{nom(1, 1)}#{nom(3, 1)}", "codage du saut"
  helpers.assertEqual etat.camps[1], 1, "camp des blancs"

-- 4. Retrait (§4bis) : « x<case> », le trait NE change pas, et le retrait est
--    bien un coup du journal a part entiere.
push helpers.runTest "journal latrunculorum : retrait (xd4) sans changer le trait", ->
  etat = construire {{2, 3, 2}, {4, 3, 2}, {2, 5, 2}, {4, 5, 2}, {1, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}, {3, 3, 3}, {3, 5, 3}}, 1
  r = Logique.tap etat, 3, 3
  helpers.assertTrue r.joue, "retrait joue"
  helpers.assertEqual etat.journal[1], "x#{nom(3, 3)}", "codage du retrait"
  helpers.assertEqual etat.camps[1], 1, "camp des blancs"
  helpers.assertEqual etat.jeu.trait, 1, "le retrait ne change PAS le trait"
  -- le coup normal de ce tour est un AUTRE coup du journal
  Logique.tap etat, 1, 1
  Logique.tap etat, 1, 2
  helpers.assertEqual #etat.journal, 2, "retrait + coup normal = deux entrees"
  helpers.assertEqual etat.camps[2], 1, "les deux coups sont des blancs"

-- 5. Le coup de la machine passe par le meme journal (`Logique.jouer`).
push helpers.runTest "journal latrunculorum : le coup machine est journalise", ->
  def.nouvelle_partie_humaine!
  def.tap 4, 4
  def.tap 5, 5
  helpers.assertEqual #def.coups(), 2, "deux poses"
  coup = def.position_ia!\coups![1]
  def.appliquer_coup_machine coup, nil
  helpers.assertEqual #def.coups(), 3, "le coup machine est journalise"
  helpers.assertEqual def.coups()[3], Logique.codage coup, "meme codage que Logique"

-- 6. « Dernier coup : … » : le camp est celui qui a joue.
push helpers.runTest "journal latrunculorum : noter_dernier (camp du joueur)", ->
  def.nouvelle_partie_humaine!
  helpers.assertEqual def.noter_dernier(), nil, "rien avant le premier coup"
  def.tap 4, 4
  helpers.assertEqual def.noter_dernier(), "Dernier coup : blancs #{nom(4, 4)}", "pose blanche"
  def.tap 5, 5
  helpers.assertEqual def.noter_dernier(), "Dernier coup : noirs #{nom(5, 5)}", "pose noire"

-- 7. Plus de retournement : `orientation` et les conversions supprimees.
push helpers.runTest "journal latrunculorum : aucun retournement du plateau", ->
  helpers.assertEqual def.orientation, nil, "def.orientation supprime"
  helpers.assertEqual Logique.vers_jeu, nil, "Logique.vers_jeu supprime"
  helpers.assertEqual Logique.vers_ecran, nil, "Logique.vers_ecran supprime"

-- 8. Partie machine contre machine : `rejouer!` o `coups!` = identite, en
--    passant par la phase 2 (le journal contient des deplacements).
push helpers.runTest "journal latrunculorum : rejouer! o coups! = identite (partie auto)", ->
  def.nouvelle_partie_humaine!
  k = 0
  for _ = 1, 200
    break if def.est_finie!
    j = def.position_ia!
    liste = j\coups!
    break if #liste == 0
    k += 1
    def.appliquer_coup_machine liste[(k * 7) % #liste + 1], j
  codes = def.coups()
  helpers.assertTrue #codes >= 45, "partie aller jusqu'en phase 2 (#{#codes} coups)"
  attendu = def.exporter()
  helpers.assertTrue def.rejouer(codes), "rejouer! accepte le journal"
  helpers.assertEqual def.exporter(), attendu, "etat strictement identique apres rejeu"
  helpers.assertEqual #def.coups(), #codes, "journal de meme longueur"
  helpers.assertTrue (#codes > 40) == (def.position_ia!.phase == 2), "phase 2 atteinte"

-- 9. `rejouer!` refuse un codage inconnu.
push helpers.runTest "journal latrunculorum : rejouer! refuse un coup inconnu", ->
  def.nouvelle_partie_humaine!
  helpers.assertTrue def.rejouer({}), "liste vide : vraie sans erreur"
  helpers.assertEqual #def.coups(), 0, "rien joue"
  helpers.assertFalse def.rejouer({"#{nom(1, 1)}#{nom(1, 1)}"}), "coup nul refuse"
  helpers.assertTrue def.rejouer({nom(3, 3)}), "pose rejouee"
  helpers.assertFalse def.rejouer({nom(3, 3), "h9"}), "coup illegal en 2e position : faux"

-- 10. Annulation : `importer(exporter)` restaure le journal EXACTEMENT (le
--     journal fait partie de l'etat).
push helpers.runTest "journal latrunculorum : annulation — l'instantane restaure le journal", ->
  def.nouvelle_partie_humaine!
  def.tap 1, 1
  avant_code = def.coups()[1]
  def.tap 2, 2
  instantane = def.exporter()
  avant = def.exporter()
  def.tap 3, 3
  def.tap 4, 4
  helpers.assertEqual #def.coups(), 4, "quatre poses"
  helpers.assertTrue def.importer(instantane), "retour a l'instantane"
  helpers.assertEqual #def.coups(), 2, "journal revenu a sa longueur"
  helpers.assertEqual def.coups()[1], avant_code, "premier coup conserve"
  helpers.assertEqual def.exporter(), avant, "instantane identique a celui d'avant"
  helpers.assertEqual def.position_ia!.trait, 1, "trait restaure"

-- 11. Sauvegarde / rechargement : le journal survit au fichier.
push helpers.runTest "journal latrunculorum : sauvegarde / rechargement conserve le journal", ->
  os.remove SAV
  def.nouvelle_partie_humaine!
  def.tap 4, 4
  def.tap 5, 5
  codes = def.coups()
  attendu = def.exporter()
  def.sauver_sauvegarde!
  f = io.open SAV, "r"
  helpers.assertTrue f, "fichier ecrit"
  contenu = f\read "*a"
  f\close!
  helpers.assertTrue contenu\find("journal=", 1, true), "ligne journal= presente"
  def.nouvelle_partie_humaine!
  helpers.assertEqual #def.coups(), 0, "partie reinitialisee"
  def.charger_sauvegarde!
  helpers.assertEqual def.exporter(), attendu, "partie relue a l'identique"
  helpers.assertEqual def.noter_dernier(), "Dernier coup : noirs #{nom(5, 5)}", "dernier coup relu"
  os.remove SAV

-- 12. La ligne de journal est bien celle du `def` : le texte moteur seul
--     n'est pas relu comme un instantane complet.
push helpers.runTest "journal latrunculorum : importer sans ligne journal = journal vide", ->
  j = Latrunculorum.nouveau!
  j\jouer {type: "placement", x: 1, y: 1}
  helpers.assertTrue def.importer "#{j\exporter!}\njournal=", "import d'un journal vide"
  helpers.assertEqual def.coups_joues!, 1, "etat moteur restaure"
  helpers.assertEqual #def.coups(), 0, "journal vide"
  helpers.assertEqual def.noter_dernier(), nil, "aucun dernier coup"

-- resultat_partie! : le `construire` existant cree une position finie (phase 2,
-- pieces rares). On exporte le moteur et on l'importe via def.importer pour que
-- le `jeu` du module pointe sur cette position ; resultat_partie! delegue ensuite
-- a `jeu\vainqueur!` du moteur.
push helpers.runTest "resultat_partie : latrunculorum — blancs gagnent (1-0)", ->
  j = construire({{1, 1, 1}, {1, 2, 1}, {8, 8, 2}}, 1).jeu
  helpers.assertTrue def.importer("#{j\exporter!}\njournal="), "import blancs gagnent"
  helpers.assertTrue def.est_finie!, "partie finie"
  helpers.assertEqual def.resultat_partie!, "1-0"

push helpers.runTest "resultat_partie : latrunculorum — noirs gagnent (0-1)", ->
  j = construire({{1, 1, 2}, {2, 2, 2}, {8, 8, 1}}, 2).jeu
  helpers.assertTrue def.importer("#{j\exporter!}\njournal="), "import noirs gagnent"
  helpers.assertTrue def.est_finie!, "partie finie"
  helpers.assertEqual def.resultat_partie!, "0-1"

push helpers.runTest "resultat_partie : latrunculorum — nul (1/2-1/2)", ->
  -- 1 blanc, 1 noir : Finis Ludi donne match nul.
  j = construire({{1, 1, 1}, {8, 8, 2}}, 1).jeu
  helpers.assertTrue def.importer("#{j\exporter!}\njournal="), "import nul"
  helpers.assertTrue def.est_finie!, "partie finie"
  helpers.assertEqual def.resultat_partie!, "1/2-1/2"

push helpers.runTest "resultat_partie : latrunculorum — nil si pas finie", ->
  def.nouvelle_partie_humaine!
  helpers.assertFalse def.est_finie!, "partie neuve pas finie"
  helpers.assertEqual def.resultat_partie!, nil, "nil si pas finie"

-- 12. position_copie : reconstruction indépendante du moteur vivant, pour
--     l'analyse en arrière-plan (bg_search joue/annule sur la copie, jamais sur
--     le moteur vivant).
push helpers.runTest "position_copie : latrunculorum — copie indépendante, mêmes coups, vivant inchangé", ->
  def.nouvelle_partie_humaine!
  -- Jouer à travers la phase 1 (pose) et quelques coups de phase 2.
  for _ = 1, 50
    break if def.est_finie!
    pos = def.position_ia!
    liste = pos\coups!
    break if #liste == 0
    def.appliquer_coup_machine liste[1], pos
  helpers.assertTrue def.position_ia!.phase == 2, "en phase 2"
  -- Le moteur vivant et la copie sont des objets distincts.
  vivant = def.position_ia!
  copie = def.position_copie!
  helpers.assertTrue copie, "position_copie existe"
  helpers.assertNotEqual vivant, copie, "copie != moteur vivant (référence)"
  helpers.assertNotEqual vivant.b, copie.b, "copie : plan (b) différent"
  helpers.assertNotEqual vivant.src, copie.src, "copie : marques (src) différentes"
  -- Mêmes coups légaux (comparaison des codages triés).
  codes_vivant = [Logique.codage c for c in *vivant\coups!]
  codes_copie = [Logique.codage c for c in *copie\coups!]
  table.sort codes_vivant
  table.sort codes_copie
  helpers.assertEqual table.concat(codes_vivant, "|"), table.concat(codes_copie, "|"), "mêmes coups légaux (codages)"
  -- Même hachage.
  h1v, h2v = vivant\hachage!
  h1c, h2c = copie\hachage!
  helpers.assertEqual h1v, h1c, "même h1 de hachage"
  helpers.assertEqual h2v, h2c, "même h2 de hachage"
  -- Jouer puis annuler sur la copie : le moteur vivant est STRICTEMENT inchangé.
  avant = vivant\exporter!
  coups = vivant\coups!
  if #coups > 0
    copie\jouer coups[1]
    copie\annuler!
  apres = vivant\exporter!
  helpers.assertEqual avant, apres, "moteur vivant inchangé après jouer/annuler sur la copie"

push helpers.runTest "position_copie : latrunculorum — copie d'une position terminée (ne plante pas)", ->
  j = construire({{1, 1, 1}, {1, 2, 1}, {8, 8, 2}}, 1).jeu
  helpers.assertTrue def.importer("#{j\exporter!}\njournal="), "import position finie"
  helpers.assertTrue def.est_finie!, "position terminée"
  copie = def.position_copie!
  helpers.assertTrue copie\vainqueur! != nil, "copie a un gagnant"
  -- Les appels suivants ne doivent pas planter.
  copie\fin!
  copie\raison_fin!
  copie\coups!
  copie\exporter!

os.exit 1 if not helpers.report results
print "All tests passed"
-- test/test_echelle_niveau.moon
-- Échelles de difficulté par jeu : normalisation du niveau (bornage, arrondi au
-- pas, défaut hors échelle), échelle ELO des échecs (bg_ouverture.echelle_elo)
-- et traduction UCI correspondante (bg_uci.niveau : UCI_LimitStrength +
-- UCI_Elo, jamais Skill Level). L'autre jeu témoin (Othello) garde son
-- échelle 1..10, défaut 5.
--
-- Rien de KOReader ici : bg_ouverture et bg_uci sont des modules purs.
helpers = require "test.helpers"
B = require "bg_ouverture"
Ouverture = B.Ouverture
Uci = require "bg_uci"
FauxMoteur = require "test.faux_moteur"

results = {}
push = (v) -> results[#results + 1] = v

ELO = Ouverture.echelle_elo

derniere = (m) -> m.envoyees[#m.envoyees]

-- --------------------------------------------------------------------------
-- Échelles
-- --------------------------------------------------------------------------

push helpers.runTest "echelle_elo : 1350..2850 par pas de 50, défaut 1800", ->
  helpers.assertEqual ELO.min, 1350
  helpers.assertEqual ELO.max, 2850
  helpers.assertEqual ELO.pas, 50
  helpers.assertEqual ELO.defaut, 1800
  helpers.assertEqual ELO.libelle, "Elo"

push helpers.runTest "echelle_propre : défaut 1..10, pas 1, défaut 5, libellé « niveau »", ->
  e = Ouverture.echelle_propre nil
  helpers.assertEqual e.min, 1
  helpers.assertEqual e.max, 10
  helpers.assertEqual e.pas, 1
  helpers.assertEqual e.defaut, 5
  helpers.assertEqual e.libelle, "niveau"

push helpers.runTest "echelle_propre : complète une échelle partielle, recopie l'échelle fournie", ->
  e = Ouverture.echelle_propre {min: 2, max: 8}
  helpers.assertEqual e.min, 2
  helpers.assertEqual e.max, 8
  helpers.assertEqual e.pas, 1, "pas par défaut"
  helpers.assertEqual e.defaut, 5, "défaut par défaut"
  e2 = Ouverture.echelle_propre ELO
  helpers.assertEqual e2.defaut, 1800
  -- Une nouvelle table à chaque appel : aucune modification d'un jeu ne se
  -- répercute sur l'échelle partagée.
  helpers.assertTrue e2 ~= ELO, "échelle copiée"

-- --------------------------------------------------------------------------
-- Normalisation : hors échelle -> défaut
-- --------------------------------------------------------------------------

push helpers.runTest "niveau_propre : échelle 1..10 inchangée par ailleurs", ->
  helpers.assertEqual Ouverture.niveau_propre(nil, nil), 5, "absent -> 5"
  helpers.assertEqual Ouverture.niveau_propre(nil, 1), 1
  helpers.assertEqual Ouverture.niveau_propre(nil, 10), 10
  helpers.assertEqual Ouverture.niveau_propre(nil, 42), 5, "hors échelle -> défaut"
  helpers.assertEqual Ouverture.niveau_propre(nil, 0), 5, "sous le minimum -> défaut"
  helpers.assertEqual Ouverture.niveau_propre(nil, "7"), 7, "chaîne numérique acceptée"

push helpers.runTest "niveau_propre : échecs, un niveau mémorisé 5 retombe sur 1800", ->
  helpers.assertEqual Ouverture.niveau_propre(ELO, nil), 1800, "absent -> défaut"
  helpers.assertEqual Ouverture.niveau_propre(ELO, 5), 1800, "ancien 5 hors échelle -> 1800"
  helpers.assertEqual Ouverture.niveau_propre(ELO, 5.5), 1800
  helpers.assertEqual Ouverture.niveau_propre(ELO, 1800), 1800
  helpers.assertEqual Ouverture.niveau_propre(ELO, 100), 1800, "sous le minimum -> défaut"
  helpers.assertEqual Ouverture.niveau_propre(ELO, 3000), 1800, "au-dessus du maximum -> défaut"

push helpers.runTest "niveau_propre : échecs, arrondi au pas de 50 depuis 1350", ->
  helpers.assertEqual Ouverture.niveau_propre(ELO, 1823), 1800, "1823 -> 1800"
  helpers.assertEqual Ouverture.niveau_propre(ELO, 1877), 1900, "1877 -> 1900"
  helpers.assertEqual Ouverture.niveau_propre(ELO, 1350), 1350
  helpers.assertEqual Ouverture.niveau_propre(ELO, 2850), 2850
  helpers.assertEqual Ouverture.niveau_propre(ELO, 2770), 2750

-- --------------------------------------------------------------------------
-- Normalisation bornée (saisie utilisateur) : jamais de saut au défaut
-- --------------------------------------------------------------------------

push helpers.runTest "niveau_borne : borne aux extrémités et arrondit au pas", ->
  helpers.assertEqual Ouverture.niveau_borne(nil, 42), 10, "borné à 10"
  helpers.assertEqual Ouverture.niveau_borne(nil, -3), 1, "borné à 1"
  helpers.assertEqual Ouverture.niveau_borne(nil, 100), 10, "loin au-dessus -> 10 (pas 1350)"
  helpers.assertEqual Ouverture.niveau_borne(nil, nil), 5, "absent -> défaut"
  helpers.assertEqual Ouverture.niveau_borne(ELO, 5), 1350, "ancien 5 -> 1350"
  helpers.assertEqual Ouverture.niveau_borne(ELO, 100), 1350
  helpers.assertEqual Ouverture.niveau_borne(ELO, 3000), 2850
  helpers.assertEqual Ouverture.niveau_borne(ELO, 1820), 1800

push helpers.runTest "niveau_borne : échelle sans minimum explicite (pas relatif à 1)", ->
  e = {max: 20, pas: 5, defaut: 5}
  helpers.assertEqual Ouverture.niveau_borne(e, 12), 11, "arrondi au pas depuis le minimum 1"
  helpers.assertEqual Ouverture.niveau_borne(e, 13), 11, "13 est plus près de 11 que de 16"

-- --------------------------------------------------------------------------
-- Libellés
-- --------------------------------------------------------------------------

push helpers.runTest "libelle_niveau : « Niveau : 5 » par défaut, « Elo : 1800 » aux échecs", ->
  helpers.assertEqual Ouverture.libelle_niveau(nil, 5), "Niveau : 5"
  helpers.assertEqual Ouverture.libelle_niveau(ELO, 1800), "Elo : 1800"
  helpers.assertEqual Ouverture.libelle_niveau(ELO, nil), "Elo : 1800", "absent -> défaut de l'échelle"
  helpers.assertEqual Ouverture.libelle_niveau(ELO, 5), "Elo : 1800", "hors échelle -> défaut"

-- --------------------------------------------------------------------------
-- UCI : Elo (setoption UCI_LimitStrength + UCI_Elo) vs Skill Level
-- --------------------------------------------------------------------------

demarre = ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  m, u

push helpers.runTest "UCI : niveau 1800 -> UCI_LimitStrength true puis UCI_Elo 1800", ->
  m, u = demarre!
  helpers.assertEqual u\niveau(1800), 1800, "renvoie l'Elo appliqué"
  helpers.assertEqual m.envoyees[#m.envoyees - 1], "setoption name UCI_LimitStrength value true"
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Elo value 1800"
  for l in *m.envoyees
    helpers.assertFalse (l\match "Skill Level") != nil, "aucun Skill Level en mode Elo : #{l}"
  helpers.assertEqual u.skill, nil, "le champ skill est remis à nil"
  helpers.assertEqual u.movetime, 370, "movetime linéaire 100 ms (1350) -> 1000 ms (2850)"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 370"

push helpers.runTest "UCI : bornes Elo 100 -> 1350 et 3000 -> 2850", ->
  m, u = demarre!
  helpers.assertEqual u\niveau(100), 1350
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Elo value 1350"
  helpers.assertEqual u.movetime, 100, "movetime minimum à 1350"
  m, u = demarre!
  helpers.assertEqual u\niveau(3000), 2850
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Elo value 2850"
  helpers.assertEqual u.movetime, 1000, "movetime maximum à 2850"

push helpers.runTest "UCI : niveau 5 (échelle 1..10) -> Skill Level 8 et movetime 500", ->
  m, u = demarre!
  helpers.assertEqual u\niveau(5), 8
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name Skill Level value 8"
  for l in *m.envoyees
    helpers.assertFalse (l\match "UCI_Elo") != nil, "aucun UCI_Elo en mode Skill Level"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 500"

push helpers.runTest "UCI : un niveau 1..10 après un Elo revient au Skill Level", ->
  m, u = demarre!
  u\niveau 1800
  u\niveau 10
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name Skill Level value 20", "dernière commande = Skill Level"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 1000"
  u\niveau 7
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name Skill Level value 13"

os.exit 1 if not helpers.report results
print "All tests passed"

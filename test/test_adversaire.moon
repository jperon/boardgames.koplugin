-- Tests du contrôleur d'adversaire (adversaire.moon) : mécanique de tranches,
-- rappel unique, annulation, fermeture idempotente. Utilise jeu_morpion
-- (contrat de recherche complet) et un faux UIManager.
helpers = require "test.helpers"
Adversaire = require "adversaire"
Recherche = require "search"
FauxUIManager = require "test.faux_uimanager"
Morpion = require "test.jeu_morpion"

results = {}
push = (v) -> results[#results + 1] = v

coup_dans = (coups, c) ->
  for x in *coups
    return true if x == c
  false

-- 1. Réflexion aboutit à un coup légal, appel du rappel exactement une fois,
--    et totalement exécutée par la vidange de la file du faux UIManager.
push helpers.runTest "adversaire : réflexion aboutie (coup légal, rappel unique)", ->
  adv = Adversaire.nouveau {niveau: 1, uim: FauxUIManager.new!}
  position = Morpion.nouveau "........."
  appels = 0
  coup = nil
  adv\reflechir position, (c) ->
    appels += 1
    coup = c
  helpers.assertEqual adv.uim\pending!, 1, "une tranche planifiée au départ"
  adv.uim\drain!
  helpers.assertEqual appels, 1, "rappel appelé une seule fois"
  helpers.assertTrue coup != nil, "un coup a été rendu"
  helpers.assertTrue coup_dans(position\coups!, coup), "coup légal"
  helpers.assertEqual adv.uim\pending!, 0, "plus aucune tâche en attente après la fin"

-- 2. Position déjà gagnée (aucun coup) : rappel avec nil, toujours une seule fois.
push helpers.runTest "adversaire : position sans coup -> rappel(nil)", ->
  adv = Adversaire.nouveau {niveau: 1, uim: FauxUIManager.new!}
  -- Morpion presque plein : X gagne (ligne 1,2,3).
  position = Morpion.nouveau "XXXOO . . ."
  appels = 0
  adv\reflechir position, (c) ->
    appels += 1
    helpers.assertEqual c, nil, "rappel nil sur position finie"
  adv.uim\drain!
  helpers.assertEqual appels, 1, "rappel appelé une fois"
  helpers.assertEqual adv.uim\pending!, 0, "plus aucune tâche"

-- 3. annuler : abandonne la réflexion en cours sans rappel, puis fermer idempotent.
push helpers.runTest "adversaire : annuler puis fermer (idempotent, aucun rappel)", ->
  uim = FauxUIManager.new!
  adv = Adversaire.nouveau {niveau: 3, uim: uim}
  appels = 0
  adv\reflechir Morpion.nouveau("........."), (c) -> appels += 1
  helpers.assertEqual uim\pending!, 1, "une tranche planifiée"
  adv\annuler!
  helpers.assertEqual uim\pending!, 0, "tâche déplanifiée par annuler"
  adv.ferme = false
  adv\fermer!
  adv\fermer!
  uim\drain!
  helpers.assertEqual appels, 0, "aucun rappel après annuler/fermer"

-- 4. Une tâche déjà planifiée ne fait rien après fermer (rappel jamais appelé).
push helpers.runTest "adversaire : tranche résiduelle ignorée après fermeture", ->
  uim = FauxUIManager.new!
  adv = Adversaire.nouveau {niveau: 3, uim: uim}
  appels = 0
  adv\reflechir Morpion.nouveau("........."), (c) -> appels += 1
  -- On exécute manuellement la première tranche (sans drain : elle relance).
  tache = table.remove uim.queue, 1
  adv\fermer!
  tache.fn!
  uim\drain!
  helpers.assertEqual appels, 0, "rappel jamais appelé après fermeture"

-- 5. La qualité du coup par tranches = celle du coup bloquant de Recherche.
--    Niveau 6 (bruit 0) => coup déterministe : les deux chemins doivent
--    produire exactement le même coup sur la même position.
push helpers.runTest "adversaire : coup par tranches == coup bloquant de Recherche", ->
  math.randomseed 7
  for partie = 1, 30
    position = Morpion.nouveau "........."
    uim = FauxUIManager.new!
    adv = Adversaire.nouveau {niveau: 6, uim: uim}
    fait = nil
    adv\reflechir position, (c) -> fait = c
    uim\drain!
    attendu = Recherche.meilleur_coup Morpion.nouveau("........."), niveau: 6
    helpers.assertEqual fait, attendu, "partie #{partie} : coup #{fait} != #{attendu}"
    helpers.assertTrue fait != nil, "partie #{partie} : aucun coup"

os.exit 1 if not helpers.report results
print "All tests passed"
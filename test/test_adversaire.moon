-- Tests du contrôleur d'adversaire (adversaire.moon) : mécanique de tranches,
-- rappel unique, annulation, fermeture idempotente. Utilise jeu_morpion
-- (contrat de recherche complet) et un faux UIManager.
helpers = require "test.helpers"
Adversaire = require "adversaire"
Recherche = require "bg_search"
FauxUIManager = require "test.faux_uimanager"
Morpion = require "test.jeu_morpion"
CheckersEngine = require "bg_checkers"
AiCheckers = require "ai_checkers"

results = {}
push = (v) -> results[#results + 1] = v

coup_dans = (coups, c) ->
  for x in *coups
    return true if x == c
  false

clone_eng = (eng) ->
  c = CheckersEngine board_size: eng.board_size, king_flying: eng.king_flying, pawn_captures_backward: eng.pawn_captures_backward
  c\deserialize eng\serialize!
  if eng.active_piece
    c.active_piece = c.selected
    c\calculate_valid_moves!
  c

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

-- 1bis. L'unité de temps passée à UIManager:scheduleIn est en SECONDES : la
--       tranche (25 ms) doit donner un délai <= 0.1 s. Avant correction,
--       scheduleIn recevait 25 (ms) = 25 secondes, d'où le blocage.
push helpers.runTest "adversaire : délai planifié en SECONDES (<= 0.1)", ->
  uim = FauxUIManager.new!
  adv = Adversaire.nouveau {niveau: 1, uim: uim}
  adv\reflechir Morpion.nouveau("........."), (c) ->
  helpers.assertEqual #uim.planifies, 1, "une tranche planifiée"
  delai = uim.planifies[1].delai
  helpers.assertTrue delai <= 0.1, "délai en secondes attendu (<= 0.1), obtenu #{delai}"

-- 1ter. Budget en TEMPS RÉEL : avec une horloge factice qui avance à chaque
--       lecture (modélise le travail écoulé), la durée simulée totale
--       (tranches + pauses) reste <= budget + une tranche. Position lourde
--       (dames) pour que le budget soit réellement atteint.
push helpers.runTest "adversaire : budget borné en TEMPS RÉEL (budget + une tranche)", ->
  t = 0
  horloge = ->
    t += 10
    t
  uim = FauxUIManager.new!
  adv = Adversaire.nouveau {niveau: 8, uim: uim, horloge: horloge, tranche: 100}
  eng = CheckersEngine board_size: 10
  ai = AiCheckers.depuis_jeu eng
  fait = nil
  adv\reflechir ai, (c) -> fait = c
  budget = adv.recherche.temps
  uim\drain!
  helpers.assertTrue fait != nil, "un coup a été rendu"
  ecoule = t - adv.debut
  helpers.assertTrue ecoule <= budget + adv.tranche, "durée simulée #{ecoule} > budget+tranche #{budget + adv.tranche}"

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

-- 6. Coup de dames rejouable « en cliquant » : rejouer le coup du moteur via
--    AiCheckers.vers_clics + select_piece/move sur l'engine reproduit
--    exactement l'état final simulé par AiCheckers.jouer.
push helpers.runTest "checkers : coup machine rejoué par clics == coup du moteur", ->
  math.randomseed 99
  for partie = 1, 20
    eng = CheckersEngine board_size: 10, king_flying: true, pawn_captures_backward: true
    ai = AiCheckers.depuis_jeu eng
    coup = Recherche.meilleur_coup ai, niveau: 3
    helpers.assertTrue coup != nil, "partie #{partie} : aucun coup rendu"
    clics = ai\vers_clics coup
    ai\jouer coup
    replay = clone_eng eng
    {dx, dy} = clics[1]
    helpers.assertTrue replay\select_piece(dx, dy), "partie #{partie} : sélection départ #{dx},#{dy}"
    for i = 2, #clics
      {mx, my} = clics[i]
      helpers.assertTrue replay\move(mx, my), "partie #{partie} : clic #{i} en #{mx},#{my} refusé"
    for y = 1, 10
      for x = 1, 10
        p = replay.board[y][x]
        code = (p and p\type!) or 0
        helpers.assertEqual ai.c[(y - 1) * 10 + x], code, "partie #{partie} : case #{x},#{y}"
  true

os.exit 1 if not helpers.report results
print "All tests passed"
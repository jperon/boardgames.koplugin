-- Tests de la logique pure de l'interface latrunculorum (module `Logique` de
-- board_games_latrunculorum.moon) : conversion tap→coup, sélection,
-- enchaînement de sauts, capture forcée, retrait différé visible, message de
-- fin, retournement du plateau. Le fichier d'interface COMPILE (moonc) et
-- chaque require KOReader est résolu par des stubs (package.preload) ; la
-- logique ne touche pas KOReader.
helpers = require "test.helpers"
Latrunculorum = require "ai_latrunculorum"

-- Stubs des modules KOReader requis par board_games_latrunculorum.
stub = (nom) -> package.preload[nom] = ->
  if nom == "gettext"
    return (s) -> s
  if nom == "device"
    return {screen: {getWidth: (-> 800), getHeight: (-> 600)}}
  {extend: (t) -> t}
stub "ffi/blitbuffer"
stub "device"
stub "ui/font"
stub "ui/widget/container/framecontainer"
stub "ui/geometry"
stub "ui/gesturerange"
stub "ui/widget/imagewidget"
stub "ui/widget/container/inputcontainer"
stub "ui/size"
stub "ui/widget/textboxwidget"
stub "ui/uimanager"
stub "ui/widget/verticalgroup"
stub "ui/widget/horizontalgroup"
stub "ui/widget/container/widgetcontainer"
stub "ui/widget/container/topcontainer"
stub "ui/widget/container/centercontainer"
stub "ui/widget/button"
stub "gettext"

Ui = require "board_games_latrunculorum"
Logique = Ui.Logique
assert Logique, "Logique non exporté"
Adversaire = require "adversaire"
FauxUIManager = require "test.faux_uimanager"

results = {}
push = (v) -> results[#results + 1] = v

idx = (x, y) -> (y - 1) * 8 + x

-- Position phase 2 construite à la main. codes : 1/2 actives, 3/4 marquées.
construire = (specs, trait, opts) ->
  j = Latrunculorum.nouveau opts
  j.phase = 2
  j.pp = {20, 20}
  for s in *specs
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = trait
  j\recalculer_hachage!
  {jeu: j, depart: nil, chemin: {}}

dans = (liste, x, y) ->
  for d in *liste
    return true if d[1] == x and d[2] == y
  false

-- 1. Placement (phase 1) : tap sur case libre joue, case occupée renvoie msg.
push helpers.runTest "ui latrunculorum : placement en phase 1 (Logique.tap)", ->
  etat = Logique.nouvelle!
  j = etat.jeu
  helpers.assertEqual j.phase, 1, "phase 1 au départ"
  r = Logique.tap etat, 1, 1
  helpers.assertTrue r.joue, "posé en (1,1)"
  helpers.assertEqual j.b[idx(1, 1)], 1, "pièce blanche en (1,1)"
  helpers.assertEqual j.trait, 2, "au tour des noirs"
  r2 = Logique.tap etat, 1, 1
  helpers.assertFalse r2.joue, "pose refusée sur case occupée"
  helpers.assertTrue r2.message != nil, "message de refus"

-- 2. Sélection : destinations déduites de jeu\coups!, jouer un simple.
push helpers.runTest "ui latrunculorum : sélection + destinations + simple", ->
  etat = construire {{1, 1, 1}, {7, 7, 1}, {1, 8, 2}, {8, 1, 2}, {8, 8, 2}}, 1
  r = Logique.tap etat, 1, 1
  helpers.assertFalse r.joue, "selection ne joue pas"
  helpers.assertTrue etat.depart != nil, "pièce sélectionnée"
  dests = Logique.destinations etat
  helpers.assertTrue dans(dests, 2, 1), "dest (2,1) présent (simple 1,1->2,1)"
  helpers.assertTrue dans(dests, 1, 1) == false, "pas la case de départ"
  r2 = Logique.tap etat, 2, 1
  helpers.assertTrue r2.joue, "simple joué"
  helpers.assertEqual etat.jeu.b[idx(2, 1)], 1, "pièce déplacée en (2,1)"
  helpers.assertEqual etat.jeu.trait, 2, "tour passé"

-- 3. Enchaînement de sauts : propose la suite, auto-joue en fin de chaîne.
push helpers.runTest "ui latrunculorum : enchaînement de sauts (avancer puis jouer)", ->
  -- Blanc (1,1) saute (3,1) par-dessus (2,1), puis (5,1) par-dessus (4,1).
  etat = construire {{1, 1, 1}, {7, 7, 1}, {2, 1, 2}, {4, 1, 2}, {8, 8, 2}}, 1
  Logique.tap etat, 1, 1
  dests = Logique.destinations etat
  helpers.assertTrue dans(dests, 3, 1), "premier saut (3,1) proposé"
  r = Logique.tap etat, 3, 1
  helpers.assertFalse r.joue, "pas joué : enchaînement en cours"
  helpers.assertEqual #etat.chemin, 1, "premier pas mémorisé"
  dests2 = Logique.destinations etat
  helpers.assertTrue dans(dests2, 5, 1), "sauts suivants proposés depuis (3,1)"
  r2 = Logique.tap etat, 5, 1
  helpers.assertTrue r2.joue, "fin de chaîne : coup joué"
  helpers.assertEqual etat.jeu.b[idx(2, 1)], 4, "noir (2,1) marqué (4)"
  helpers.assertEqual etat.jeu.b[idx(4, 1)], 4, "noir (4,1) marqué (4)"
  helpers.assertEqual etat.jeu.b[idx(5, 1)], 1, "blanc (5,1)"
  helpers.assertEqual etat.depart, nil, "sélection réinitialisée"

-- 4. Terminer un enchaînement (arrêter la suite, jouer le préfixe).
push helpers.runTest "ui latrunculorum : Terminer joue le préfixe de chaîne", ->
  etat = construire {{1, 1, 1}, {7, 7, 1}, {2, 1, 2}, {4, 1, 2}, {8, 8, 2}}, 1
  Logique.tap etat, 1, 1
  Logique.tap etat, 3, 1  -- debut de chaîne, contrinuable
  helpers.assertTrue Logique.continuable etat, "chaîne contrinuable"
  r = Logique.terminer etat
  helpers.assertTrue r.joue, "Terminer joue"
  helpers.assertEqual etat.jeu.trait, 2, "tour passé après Terminer"
  helpers.assertEqual etat.jeu.b[idx(2, 1)], 4, "(2,1) marqué, chaîne arrêtée là"
  helpers.assertEqual etat.jeu.b[idx(4, 1)], 2, "(4,1) noir intact (non sauté)"

-- 5. Capture forcée : seuls les sauts sont jouables.
push helpers.runTest "ui latrunculorum : capture forcée (destinations = sauts seuls)", ->
  etat = construire {{1, 1, 1}, {7, 7, 1}, {2, 1, 2}, {8, 8, 2}}, 1
  Logique.tap etat, 7, 7
  dests = Logique.destinations etat
  helpers.assertEqual #dests, 0, "pièce sans saut capturant : aucune destination"
  etat.depart, etat.chemin = nil, {}
  Logique.tap etat, 1, 1
  dests2 = Logique.destinations etat
  helpers.assertEqual #dests2, 1, "un seul saut capturant proposé"
  helpers.assertTrue dans(dests2, 3, 1), "le saut (3,1) capture (2,1)"

-- 6. Retrait différé visible : les marques du trait sont annoncées au dessin.
push helpers.runTest "ui latrunculorum : retrait différé visible (Retirez vos pièces)", ->
  etat = construire {{1, 1, 1}, {7, 7, 1}, {6, 6, 1}, {2, 1, 2}, {8, 8, 2}, {7, 2, 2}, {3, 3, 2}}, 1
  coups = etat.jeu\coups!
  etat.jeu\jouer coups[1]  -- saut (1,1)->(3,1) capture (2,1), trait passe à 2
  txt = Logique.etat_texte etat
  helpers.assertTrue txt\find("Retirez vos pièces"), "message de retrait présent : #{txt}"
  -- la marque reste sur le plateau (visible), le prochain coup l'enlève.
  helpers.assertEqual etat.jeu.b[idx(2, 1)], 4, "marque restée sur le plateau"
  j2 = etat.jeu
  prochain = [c for c in *j2\coups! when c.type == "tour"]
  j2\jouer prochain[1]
  helpers.assertEqual j2.b[idx(2, 1)], 0, "marque retirée par le coup du trait"

-- 7. Fin de partie : texte de fin avec vainqueur et raison.
push helpers.runTest "ui latrunculorum : message de fin (vainqueur + raison)", ->
  etat = construire {{1, 1, 1}, {1, 2, 1}, {8, 8, 2}}, 1
  txt = Logique.etat_texte etat
  helpers.assertTrue txt\find("blancs gagnent"), "vainqueur blancs : #{txt}"
  helpers.assertTrue txt\find("une seule piece"), "raison présente : #{txt}"
  etat2 = construire {{1, 1, 1}, {8, 1, 1}, {1, 8, 2}, {8, 8, 2}}, 1, {nul_apres: 2}
  helpers.assertEqual etat2.jeu\fin!, nil, "pas encore fin"

-- 8. Retournement du plateau (vue noire) : symétrie des conversions.
push helpers.runTest "ui latrunculorum : retournement du plateau (vers_jeu/vers_ecran)", ->
  je, ec = Logique.vers_jeu(1, 1, false), Logique.vers_ecran(1, 1, false)
  helpers.assertEqual je[1], 1, "(1,1) non retourné"
  dr, dc = Logique.vers_jeu(1, 1, true), Logique.vers_ecran(1, 1, true)
  helpers.assertEqual dr[1], 8, "case écran (1,1) -> moteur (8,8)"
  helpers.assertEqual dr[2], 8, "case écran (1,1) -> moteur (8,8) y"
  helpers.assertEqual dc[1], 8, "moteur (1,1) -> écran (8,8)"
  -- aller-retour
  for x = 1, 8
    for y = 1, 8
      {sx, sy} = Logique.vers_ecran x, y, true
      {jx, jy} = Logique.vers_jeu sx, sy, true
      helpers.assertEqual jx, x, "aller-retour x (#{x},#{y})"
      helpers.assertEqual jy, y, "aller-retour y (#{x},#{y})"

-- 9. Adversaire machine : position = le moteur lui-même ; la machine renvoie
--    un coup légal, appliqué par jeu\jouer, et le trait bascule.
cle_coup = (c) ->
  parts = {"#{c.depart[1]},#{c.depart[2]}:#{c.type}"}
  for s in *c.chemin
    parts[#parts + 1] = "#{s[1]},#{s[2]}"
  table.concat parts, ">"

push helpers.runTest "ui latrunculorum : machine, coup renvoyé appliqué par jeu\\jouer", ->
  math.randomseed 20261012
  etat = construire {{1, 1, 1}, {7, 7, 1}, {6, 6, 1}, {2, 1, 2}, {8, 8, 2}, {7, 2, 2}, {3, 3, 2}}, 1
  jeu = etat.jeu
  uim = FauxUIManager.new!
  adv = Adversaire.nouveau {niveau: 1, uim: uim}
  coup = nil
  adv\reflechir jeu, (c) -> coup = c
  uim\avancer!
  helpers.assertTrue coup != nil, "la machine a rendu un coup"
  legal = false
  for c in *jeu\coups!
    legal = true if cle_coup(c) == cle_coup(coup)
  helpers.assertTrue legal, "coup machine légal"
  trait = jeu.trait
  jeu\jouer coup
  helpers.assertEqual jeu.trait, 3 - trait, "trait basculé après le coup machine"
  adv\fermer!

-- 10. Mise en page de la zone sous le plateau (largeurs <= largeur de l'écran).
push helpers.runTest "ui latrunculorum : largeur_panneau (marges symétriques)", ->
  helpers.assertEqual Logique.largeur_panneau(800, 15), 770, "800 - 2*15"
  helpers.assertEqual Logique.largeur_panneau(600, 10), 580, "600 - 2*10"

push helpers.runTest "ui latrunculorum : grouper_boutons (une seule rangée)", ->
  rangees = Logique.grouper_boutons {200, 102, 26}, 770, 15
  helpers.assertEqual #rangees, 1, "tout tient sur une rangée"
  helpers.assertEqual rangees[1][1], 1
  helpers.assertEqual rangees[1][3], 3

push helpers.runTest "ui latrunculorum : grouper_boutons (retours à la ligne)", ->
  -- Largeurs réelles des boutons latrunculorum + marge : tiennent sur une
  -- rangée (267 px) ; un cas pathologique large force deux rangées.
  rangees = Logique.grouper_boutons {500, 500, 26}, 770, 15
  helpers.assertEqual #rangees, 2, "deux rangées nécessaires"
  helpers.assertEqual #rangees[1], 1, "500 trop large : seul"
  helpers.assertEqual #rangees[2], 2, "500 + 26 tient avec 15 d'espacement"

push helpers.runTest "ui latrunculorum : plan_zone_basse, tout tient dans l'écran", ->
  -- largeurs : Terminer + Nouvelle partie… + X, marge 15 sur 800x1100.
  plan = Logique.plan_zone_basse 800, 15, {102, 200, 26}, 15
  helpers.assertEqual plan.dispo, 770, "largeur disponible"
  helpers.assertTrue plan.tient, "aucune largeur de rangée ne dépasse l'écran"
  for w in *plan.rangees
    helpers.assertTrue w <= 800, "rangée #{w} <= 800"
  helpers.assertEqual #plan.groupes, 1, "un seul groupe"

push helpers.runTest "ui latrunculorum : plan_zone_basse, pas de débordement même serré", ->
  for grande = 100, 780, 40
    plan = Logique.plan_zone_basse 800, 15, {grande, grande}, 15
    for w in *plan.rangees
      helpers.assertTrue w <= 800, "rangée #{w} <= 800 (grande=#{grande})"

os.exit 1 if not helpers.report results
print "All tests passed"
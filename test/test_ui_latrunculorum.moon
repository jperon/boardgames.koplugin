-- Tests de la logique pure de l'interface latrunculorum (module `Logique` de
-- board_games_latrunculorum.moon) : conversion tap→coup, sélection,
-- enchaînement de sauts, capture forcée, retrait différé visible, message de
-- fin, retournement du plateau (convention bg_plateau : inversion des lignes),
-- table pure joueur→couleur des pions, disposition du plateau maximal.
--
-- Depuis la migration sur bg_plateau, le module d'interface chargé déclenche
-- aussi `require "bg_plateau"` : les doubles KOReader sont fournis par
-- test.faux_koreader (datastorage est préchargé par test.helpers).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
Latrunculorum = require "ai_latrunculorum"
D = require("bg_disposition").Disposition

Ui = require "board_games_latrunculorum"
Logique = Ui.Logique
couleur_pion = Ui.couleur_pion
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

-- 8. Retournement du plateau (vue noire) : meme convention que
--    bg_plateau.vers_case (inversion des LIGNES seulement), aller-retour.
push helpers.runTest "ui latrunculorum : retournement du plateau (vers_jeu/vers_ecran)", ->
  je, ec = Logique.vers_jeu(1, 1, false), Logique.vers_ecran(1, 1, false)
  helpers.assertEqual je[1], 1, "(1,1) non retourné"
  helpers.assertEqual je[2], 1, "(1,1) non retourné y"
  dr, dc = Logique.vers_jeu(1, 1, true), Logique.vers_ecran(1, 1, true)
  helpers.assertEqual dr[1], 1, "colonne conservée en vue retournée"
  helpers.assertEqual dr[2], 8, "ligne inversée en vue retournée"
  helpers.assertEqual dc[1], 1, "colonne conservée au dessin"
  helpers.assertEqual dc[2], 8, "ligne inversée au dessin"
  -- aller-retour
  for x = 1, 8
    for y = 1, 8
      {sx, sy} = Logique.vers_ecran x, y, true
      {jx, jy} = Logique.vers_jeu sx, sy, true
      helpers.assertEqual jx, x, "aller-retour x (#{x},#{y})"
      helpers.assertEqual jy, y, "aller-retour y (#{x},#{y})"

-- 8bis. Table pure joueur -> couleurs du pion (bug corrigé : un pion blanc
--       s'affichait noir car le contour remplissait le disque interieur). En
--       mode nuit l'affichage inverse noir et blanc : les deux sont échangés.
push helpers.runTest "ui latrunculorum : couleur_pion (blanc/noir, jour/nuit)", ->
  bj = couleur_pion 1, false
  helpers.assertEqual bj.remplissage, "blanc", "pion blanc : disque blanc"
  helpers.assertEqual bj.contour, "noir", "pion blanc : contour noir"
  nj = couleur_pion 2, false
  helpers.assertEqual nj.remplissage, "noir", "pion noir : disque noir"
  helpers.assertEqual nj.contour, "blanc", "pion noir : contour blanc"
  bn = couleur_pion 1, true
  helpers.assertEqual bn.remplissage, "noir", "mode nuit : blanc inversé en noir littéral"
  helpers.assertEqual bn.contour, "blanc", "mode nuit : contour inversé"
  nn = couleur_pion 2, true
  helpers.assertEqual nn.remplissage, "blanc", "mode nuit : noir inversé en blanc littéral"
  helpers.assertEqual nn.contour, "noir", "mode nuit : contour noir littéral"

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

-- 10. Mise en page : le plateau maximal et la barre (5 boutons : 4 standard +
--     « Terminer ») tiennent dans l'écran (remplace les anciens tests de la
--     zone basse maison, désormais fournie par bg_disposition).
push helpers.runTest "ui latrunculorum : disposition 8x8 + barre de 5 boutons dans l'écran", ->
  d = D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 5, taille_min_icone: 40, marge: 8}
  helpers.assertTrue d.plateau.u > 0, "taille de case positive"
  helpers.assertEqual d.plateau.w, d.plateau.h, "plateau carré 8x8"
  helpers.assertTrue d.plateau.x >= 0 and d.plateau.y >= 0, "plateau dans l'écran"
  helpers.assertTrue d.plateau.x + d.plateau.w <= 800, "plateau dans la largeur"
  helpers.assertTrue d.plateau.y + d.plateau.h <= 1100, "plateau dans la hauteur"
  helpers.assertTrue d.barre and d.barre.icone >= 40, "icônes >= taille minimale"
  for i = 1, 5
    r = D.bouton_rect d, i
    helpers.assertTrue r.x >= 0 and r.x + r.w <= 800, "bouton #{i} dans l'écran (x)"
    helpers.assertTrue r.y >= 0 and r.y + r.h <= 1100, "bouton #{i} dans l'écran (y)"
  -- paysage aussi (le plateau reste entier)
  d2 = D.calculer {ecran_w: 1100, ecran_h: 800, colonnes: 8, lignes: 8, nb_boutons: 5, taille_min_icone: 40, marge: 8}
  for i = 1, 5
    r = D.bouton_rect d2, i
    helpers.assertTrue r.x >= 0 and r.x + r.w <= 1100, "bouton #{i} paysage (x)"
    helpers.assertTrue r.y >= 0 and r.y + r.h <= 800, "bouton #{i} paysage (y)"

-- 11. Câblage du `def` : « Terminer » (extra) clôt un enchaînement via la base
--     (base\jouer_humain), et extra_actif ne l'active qu'en cours de chaîne.
push helpers.runTest "def.latrunculorum : action_extra Terminer clôt la chaîne", ->
  def = Ui.def
  j = Latrunculorum.nouveau!
  j.phase = 2
  j.pp = {20, 20}
  for s in *{{1, 1, 1}, {7, 7, 1}, {2, 1, 2}, {4, 1, 2}, {8, 8, 2}}
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = 1
  j\recalculer_hachage!
  helpers.assertTrue def.importer(j\exporter!), "état phase 2 importé"
  helpers.assertFalse def.extra_actif("Terminer"), "Terminer inactif sans sélection"
  def.tap 1, 1
  def.tap 3, 1
  helpers.assertTrue def.extra_actif("Terminer"), "Terminer actif en cours d'enchaînement"
  base_faux = {jouer_humain: (_, fn) -> fn!}
  def.action_extra "Terminer", base_faux
  helpers.assertEqual def.coups_joues!, 1, "le coup de chaîne est joué"
  helpers.assertFalse def.extra_actif("Terminer"), "Terminer inactif après coup"

-- 12. Dessin d'un pion blanc (régression) : disque PLEIN blanc + ANNEAU noir,
--     et non un disque noir intérieur (ancien `paintCircle(..., contour, nil)`
--     qui remplissait tout l'intérieur).
push helpers.runTest "def.latrunculorum : un pion blanc se dessine blanc (anneau, pas disque noir)", ->
  def = Ui.def
  Blitbuffer = require "ffi/blitbuffer"
  cercles = {}
  bb_faux = {
    fill: (->)
    paintRect: (->)
    paintCircle: (_, cx, cy, r, color, w) ->
      cercles[#cercles + 1] = {cx: cx, cy: cy, r: r, color: color, w: w}
  }
  j = Latrunculorum.nouveau!
  j\jouer {type: "placement", x: 1, y: 1}
  def.importer j\exporter!
  u = 100
  def.dessiner bb_faux, u, {nuit: false, orientation: false, u: u}
  cx, cy, r = 50, 50, 34
  plein_blanc = nil
  anneau_noir = nil
  for c in *cercles
    if c.cx == cx and c.cy == cy and c.r == r
      plein_blanc = c if c.color == Blitbuffer.COLOR_WHITE and c.w == nil
      anneau_noir = c if c.color == Blitbuffer.COLOR_BLACK and c.w and c.w > 0
  helpers.assertTrue plein_blanc, "disque blanc plein présent"
  helpers.assertTrue anneau_noir, "contour noir dessiné en ANNEAU (w > 0), pas en disque plein"

os.exit 1 if not helpers.report results
print "All tests passed"
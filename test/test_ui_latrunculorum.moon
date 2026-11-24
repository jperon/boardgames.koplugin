-- Tests de la logique pure de l'interface latrunculorum (module `Logique` de
-- board_games_latrunculorum.moon) : conversion tap->coup selon les VRAIES
-- regles (pas simple OU saut simple, jamais les deux enchaines, aucune capture
-- forcee), refus explicites, retrait §4bis (une piece retiree par tour, au
-- choix du joueur parmi ses pieces marquees valides), absence du bouton
-- « Terminer », rechargement de la vraie sauvegarde de l'utilisateur,
-- message de fin, absence de retournement du plateau, table pure
-- joueur→couleur des pions, disposition du plateau.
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
floor = math.floor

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

-- 2. Sélection puis pas simple joué AU TAP : deux taps, le coup part aussitôt.
push helpers.runTest "ui latrunculorum : sélection + pas simple joué au tap", ->
  etat = construire {{1, 1, 1}, {7, 7, 1}, {1, 8, 2}, {8, 1, 2}, {8, 8, 2}}, 1
  r = Logique.tap etat, 1, 1
  helpers.assertFalse r.joue, "selection ne joue pas"
  helpers.assertTrue etat.depart != nil, "pièce sélectionnée"
  dests = Logique.destinations etat
  helpers.assertTrue dans(dests, 2, 1), "dest (2,1) présent (simple 1,1->2,1)"
  helpers.assertTrue dans(dests, 1, 1) == false, "pas la case de départ"
  r2 = Logique.tap etat, 2, 1
  helpers.assertTrue r2.joue, "simple joué au tap"
  helpers.assertEqual etat.jeu.b[idx(2, 1)], 1, "pièce déplacée en (2,1)"
  helpers.assertEqual etat.jeu.trait, 2, "tour passé"
  helpers.assertEqual etat.depart, nil, "sélection réinitialisée"

-- 2b. Taper la case de départ désélectionne ; taper une autre pièce à soi
--     change la sélection.
push helpers.runTest "ui latrunculorum : désélection et changement de pièce", ->
  etat = construire {{1, 1, 1}, {5, 1, 1}, {7, 7, 1}, {1, 8, 2}, {8, 1, 2}, {8, 8, 2}}, 1
  Logique.tap etat, 1, 1
  r = Logique.tap etat, 1, 1
  helpers.assertFalse r.joue, "désélection ne joue pas"
  helpers.assertEqual etat.depart, nil, "sélection effacée"
  Logique.tap etat, 1, 1
  Logique.tap etat, 5, 1
  helpers.assertEqual etat.depart[1], 5, "sélection déplacée sur (5,1)"
  helpers.assertEqual etat.jeu.b[idx(1, 1)], 1, "aucun coup joué par la sélection"

-- 3. Saut SIMPLE par-dessus une pièce de la même couleur, joué au tap.
push helpers.runTest "ui latrunculorum : saut simple par-dessus une pièce amie", ->
  etat = construire {{1, 1, 1}, {2, 1, 1}, {7, 7, 1}, {1, 8, 2}, {8, 1, 2}, {8, 8, 2}}, 1
  Logique.tap etat, 1, 1
  dests = Logique.destinations etat
  helpers.assertTrue dans(dests, 3, 1), "saut (1,1)->(3,1) proposé"
  r = Logique.tap etat, 3, 1
  helpers.assertTrue r.joue, "saut joué immédiatement au tap"
  helpers.assertEqual etat.jeu.b[idx(1, 1)], 0, "case de départ libérée"
  helpers.assertEqual etat.jeu.b[idx(3, 1)], 1, "pièce en (3,1)"
  helpers.assertEqual etat.jeu.b[idx(2, 1)], 1, "pièce sauteuse INTACTE (le saut ne capture pas)"
  helpers.assertEqual etat.jeu.trait, 2, "tour passé"
  helpers.assertEqual etat.depart, nil, "sélection réinitialisée"

-- 4. Sauts refusés, avec message explicite :
--     (a) par-dessus un ADVERSAIRE ; (b) arrivée OCCUPÉE ;
--     (c) au-delà de DEUX pièces d'affilée (distance 3 : destination invalide).
push helpers.runTest "ui latrunculorum : sauts refusés avec message", ->
  -- (a) par-dessus un adversaire
  ea = construire {{1, 1, 1}, {2, 1, 2}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}}, 1
  Logique.tap ea, 1, 1
  helpers.assertFalse dans(Logique.destinations(ea), 3, 1), "pas de saut au-dessus d'un adversaire"
  ra = Logique.tap ea, 3, 1
  helpers.assertFalse ra.joue, "saut sur adversaire refusé"
  helpers.assertTrue (ra.message\find "par%-dessus UNE de ses propres pièces") != nil,
    "message de saut refusé : #{ra.message}"
  -- (b) arrivée occupée (le saut, lui, serait légal)
  eb = construire {{1, 1, 1}, {2, 1, 1}, {3, 1, 2}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}}, 1
  Logique.tap eb, 1, 1
  helpers.assertTrue dans(Logique.destinations(eb), 3, 1) == false, "(3,1) occupée : pas une destination"
  rb = Logique.tap eb, 3, 1
  helpers.assertFalse rb.joue, "arrivée occupée : coup refusé"
  helpers.assertTrue (rb.message\find "case libre voisine") != nil, "message case occupée : #{rb.message}"
  -- (c) deux pièces d'affilée : (1,1) saute par-dessus (2,1) ET (3,1) vers (4,1)
  ec = construire {{1, 1, 1}, {2, 1, 1}, {3, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}}, 1
  Logique.tap ec, 1, 1
  helpers.assertFalse dans(Logique.destinations(ec), 4, 1), "jamais deux pièces à la suite"
  rc = Logique.tap ec, 4, 1
  helpers.assertFalse rc.joue, "saut au-delà de deux pièces refusé"
  helpers.assertTrue rc.message == "Destination invalide." or rc.message ~= nil, "message de destination invalide"
  helpers.assertEqual ec.jeu.b[idx(1, 1)], 1, "aucun coup joué"

-- 5. Une pièce MARQUÉE (capturée) n'est pas sélectionnable : message dédié.
push helpers.runTest "ui latrunculorum : pièce marquée non sélectionnable", ->
  -- (3,3) est une pièce BLANCHE marquée (code 3), encadrée par les noirs.
  etat = construire {{2, 3, 2}, {4, 3, 2}, {3, 3, 3}, {1, 1, 1}, {8, 1, 1}, {8, 8, 1}, {7, 8, 2}, {7, 7, 2}}, 1
  r = Logique.tap etat, 3, 3
  helpers.assertFalse r.joue, "pièce marquée : rien joué"
  helpers.assertEqual etat.depart, nil, "pas de sélection"
  helpers.assertTrue (r.message\find "capturée") != nil, "message de pièce capturée : #{r.message}"

-- 6. §4bis : deux pièces marquées valides -> le joueur doit d'abord en retirer
--     une ; le retrait se choisit AU TAP, le trait ne change pas, tout autre tap
--     est refusé avec message, et `etat_texte` l'annonce.
push helpers.runTest "ui latrunculorum : choix du retrait par tap", ->
  -- Au trait des BLANCS : (3,3) et (3,5) sont des pièces blanches marquées (3),
  -- encadrées par des noires (2) -> deux retraits à choisir.
  etat = construire {{2, 3, 2}, {4, 3, 2}, {2, 5, 2}, {4, 5, 2}, {1, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}, {3, 3, 3}, {3, 5, 3}}, 1
  retraits = Logique.retraits etat
  helpers.assertEqual #retraits, 2, "deux retraits proposés"
  cases = {}
  for c in *retraits
    cases[Logique.idx(c.x, c.y)] = true
  helpers.assertTrue cases[idx(3, 3)] and cases[idx(3, 5)], "les deux pièces marquées sont listées"
  txt = Logique.etat_texte etat
  helpers.assertTrue (txt\find "Choisissez la pièce à retirer") != nil, "choix de retrait annoncé : #{txt}"
  r = Logique.tap etat, 8, 1
  helpers.assertFalse r.joue, "un tap hors retrait ne joue pas"
  helpers.assertTrue (r.message\find "Choisissez la pièce à retirer") != nil, "message de retrait exigé : #{r.message}"
  r2 = Logique.tap etat, 3, 3
  helpers.assertTrue r2.joue, "retrait joué au tap"
  helpers.assertEqual etat.jeu.b[idx(3, 3)], 0, "pièce retirée du plateau"
  helpers.assertEqual etat.jeu.b[idx(3, 5)], 3, "l'autre marque reste, pour le tour suivant"
  helpers.assertEqual etat.jeu.trait, 1, "le retrait ne change PAS le trait"
  -- le joueur joue ensuite son coup normal
  r3 = Logique.tap etat, 1, 1
  helpers.assertFalse r3.joue, "sélection de la pièce à jouer"
  r4 = Logique.tap etat, 1, 2
  helpers.assertTrue r4.joue, "coup normal joué après le retrait"
  helpers.assertEqual etat.jeu.trait, 2, "là le tour passe à l'adversaire"

-- 6bis. Le message « Retirez vos pièces capturées. » ne doit apparaître que
--       si un TAP peut effectivement retirer : une marque fraîche attend encore
--       un tour, et une marque mûre unique a déjà été enlevée par le moteur.
push helpers.runTest "ui latrunculorum : message de retrait — fraîche, mûre unique, vrai choix", ->
  etat = construire {{2, 3, 2}, {4, 3, 2}, {1, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}, {3, 3, 3}}, 1
  etat.jeu.src[idx(3, 3)] = "e"
  helpers.assertEqual #etat.jeu\pieces_a_retirer!, 0, "marque fraîche : rien à retirer"
  txt = Logique.etat_texte etat
  helpers.assertTrue (txt\find "Retirez vos pièces capturées") == nil,
    "PAS de message de retrait pour une marque fraîche : #{txt}"
  -- Une marque mûre unique est enlevée automatiquement par le moteur : aucun
  -- tap ne peut retirer, donc toujours pas de message.
  etat.jeu.src[idx(3, 3)] = "m"
  helpers.assertEqual #etat.jeu\pieces_a_retirer!, 1, "marque mûre : une pièce à retirer"
  helpers.assertEqual #Logique.retraits(etat), 0, "mais aucun coup retrait (marque unique)"
  txt2 = Logique.etat_texte etat
  helpers.assertTrue (txt2\find "Retirez vos pièces capturées") == nil,
    "PAS de message pour une marque unique : #{txt2}"
  -- Avec deux marques, un vrai choix de retrait existe : le message revient.
  etat.jeu.b[idx(3, 5)] = 3
  etat.jeu.b[idx(2, 5)] = 2
  etat.jeu.b[idx(4, 5)] = 2
  etat.jeu.src[idx(3, 5)] = "m"
  etat.jeu\recalculer_hachage!
  helpers.assertEqual #Logique.retraits(etat), 2, "deux coups retrait"
  txt3 = Logique.etat_texte etat
  helpers.assertTrue (txt3\find "Retirez vos pièces capturées") != nil,
    "message présent quand un tap peut retirer : #{txt3}"

-- 7. Fin de partie : texte de fin avec vainqueur et raison.
push helpers.runTest "ui latrunculorum : message de fin (vainqueur + raison)", ->
  etat = construire {{1, 1, 1}, {1, 2, 1}, {8, 8, 2}}, 1
  txt = Logique.etat_texte etat
  helpers.assertTrue txt\find("blancs gagnent"), "vainqueur blancs : #{txt}"
  helpers.assertTrue txt\find("une seule piece"), "raison présente : #{txt}"
  etat2 = construire {{1, 1, 1}, {8, 1, 1}, {1, 8, 2}, {8, 8, 2}}, 1, {nul_apres: 2}
  helpers.assertEqual etat2.jeu\fin!, nil, "pas encore fin"

-- 7bis. Le compteur « Blancs N, Noirs M » n'affiche que les pièces ACTIVES
-- (§6) : ici les Blancs ont 2 actives + 2 marquées contre 3 actives noires —
-- c'est bien « Blancs 2, Noirs 3 » qui doit s'afficher, pas « Blancs 4, Noirs 3 ».
push helpers.runTest "ui latrunculorum : le compteur ignore les pièces marquées", ->
  etat = construire {
    {1, 1, 1}, {2, 1, 1}, {3, 1, 3}, {4, 1, 3}
    {8, 8, 2}, {7, 8, 2}, {6, 8, 2}
  }, 1
  txt = Logique.etat_texte etat
  helpers.assertTrue (txt\find "Blancs 2, Noirs 3") != nil,
    "seules les actives dans le décompte affiché : #{txt}"
  helpers.assertTrue (txt\find "Blancs 4, Noirs 3") == nil,
    "les marquées ne sont pas comptées : #{txt}"

-- 8. Le plateau n'est JAMAIS retourne : ni orientation dans le `def`, ni
--    conversion ecran <-> moteur dans la Logique (le journal des coups, lui, se
--    trouve dans test_journal_latrunculorum).
push helpers.runTest "ui latrunculorum : aucun retournement du plateau", ->
  helpers.assertEqual Ui.def.orientation, nil, "def.orientation absent"
  helpers.assertEqual Logique.vers_jeu, nil, "Logique.vers_jeu absent"
  helpers.assertEqual Logique.vers_ecran, nil, "Logique.vers_ecran absent"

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
  if c.type == "retrait"
    return "retrait:#{c.x},#{c.y}"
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
  if coup.type == "retrait"
    helpers.assertEqual jeu.trait, trait, "un retrait machine NE change pas le trait"
  else
    helpers.assertEqual jeu.trait, 3 - trait, "trait basculé après le coup machine"
  adv\fermer!

-- 10. Mise en page : le plateau maximal et la barre (les 4 boutons standard,
--     plus aucun extra) tiennent dans l'écran.
push helpers.runTest "ui latrunculorum : disposition 8x8 + barre de 4 boutons dans l'écran", ->
  d = D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 8}
  helpers.assertTrue d.plateau.u > 0, "taille de case positive"
  helpers.assertEqual d.plateau.w, d.plateau.h, "plateau carré 8x8"
  helpers.assertTrue d.plateau.x >= 0 and d.plateau.y >= 0, "plateau dans l'écran"
  helpers.assertTrue d.plateau.x + d.plateau.w <= 800, "plateau dans la largeur"
  helpers.assertTrue d.plateau.y + d.plateau.h <= 1100, "plateau dans la hauteur"
  helpers.assertTrue d.barre and d.barre.icone >= 40, "icônes >= taille minimale"
  for i = 1, 4
    r = D.bouton_rect d, i
    helpers.assertTrue r.x >= 0 and r.x + r.w <= 800, "bouton #{i} dans l'écran (x)"
    helpers.assertTrue r.y >= 0 and r.y + r.h <= 1100, "bouton #{i} dans l'écran (y)"
  -- paysage aussi (le plateau reste entier)
  d2 = D.calculer {ecran_w: 1100, ecran_h: 800, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 8}
  for i = 1, 4
    r = D.bouton_rect d2, i
    helpers.assertTrue r.x >= 0 and r.x + r.w <= 1100, "bouton #{i} paysage (x)"
    helpers.assertTrue r.y >= 0 and r.y + r.h <= 800, "bouton #{i} paysage (y)"

-- 11. Plus aucun bouton extra : ni « Terminer », ni enchaînement.
push helpers.runTest "ui latrunculorum : aucun bouton « Terminer »", ->
  def = Ui.def
  helpers.assertEqual def.boutons_extra, nil, "boutons_extra supprimé"
  helpers.assertEqual def.action_extra, nil, "action_extra supprimé"
  helpers.assertEqual def.extra_actif, nil, "extra_actif supprimé"
  helpers.assertEqual Logique.terminer, nil, "Logique.terminer supprimé"
  helpers.assertEqual Logique.suite, nil, "Logique.suite supprimé"
  helpers.assertEqual Logique.coup_chemin, nil, "Logique.coup_chemin supprimé"
  helpers.assertEqual Logique.continuable, nil, "Logique.continuable supprimé"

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
  def.importer "#{j\exporter!}\njournal="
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

-- 13. Dessin : les pièces retirables sont mises en évidence (rect vert au
--     centre de la case), comme les destinations.
push helpers.runTest "def.latrunculorum : les pièces retirables sont surlignées au dessin", ->
  def = Ui.def
  Blitbuffer = require "ffi/blitbuffer"
  rects = {}
  bb_faux = {
    fill: (->)
    paintRect: (_, x, y, w, h, color) -> rects[#rects + 1] = {x: x, y: y, w: w, h: h, color: color}
    paintCircle: (->)
  }
  j = Latrunculorum.nouveau!
  j.phase = 2
  j.pp = {20, 20}
  for s in *{{2, 3, 2}, {4, 3, 2}, {2, 5, 2}, {4, 5, 2}, {1, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}}
    j.b[idx(s[1], s[2])] = s[3]
  j.b[idx(3, 3)] = 3
  j.b[idx(3, 5)] = 3
  j.trait = 1
  j\recalculer_hachage!
  helpers.assertTrue def.importer("#{j\exporter!}\njournal="), "position importée"
  rects = {}
  u = 100
  def.dessiner bb_faux, u, {nuit: false, orientation: false, u: u}
  surlignees = {}
  for r in *rects
    surlignees[#surlignees + 1] = r if r.color == Blitbuffer.COLOR_GREEN
  -- damier : la case (x,y) occupe l'écran (x-1)*u, (y-1)*u ; la surbrillance des
  -- retraits est centrée (u/4, u/2, u/2).
  attendu = {}
  attendu[3 * 100 + 3] = true
  attendu[3 * 100 + 5] = true
  for r in *surlignees
    cx = floor((r.x + r.w / 2) / 100) + 1
    cy = floor((r.y + r.h / 2) / 100) + 1
    helpers.assertTrue attendu[cx * 100 + cy] == true, "surlignage sur une case retirable (#{cx},#{cy})"
    attendu[cx * 100 + cy] = nil
  helpers.assertEqual #surlignees, 2, "exactement les deux pièces retirables sont surlignées"

-- 13 bis. Dessin : les DESTINATIONS ne sont montrees que si l'option commune
--     « afficher les mouvements possibles » est activee (ctx.aide). La
--     surbrillance du pion selectionne reste toujours presente.
push helpers.runTest "def.latrunculorum : destinations dessinees seulement si ctx.aide", ->
  def = Ui.def
  Blitbuffer = require "ffi/blitbuffer"
  rects = {}
  bb_faux = {
    fill: (->)
    paintRect: (_, x, y, w, h, color) -> rects[#rects + 1] = {x: x, y: y, w: w, h: h, color: color}
    paintCircle: (->)
  }
  j = Latrunculorum.nouveau!
  j.phase = 2
  j.pp = {20, 20}
  for s in *{{2, 3, 2}, {4, 3, 2}, {2, 5, 2}, {4, 5, 2}, {1, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}}
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = 1
  j\recalculer_hachage!
  helpers.assertTrue def.importer("#{j\exporter!}\njournal="), "position importée"
  helpers.assertFalse def.est_finie(), "partie en cours"
  def.tap 1, 1
  u = 100
  vertes = (aide) ->
    rects = {}
    def.dessiner bb_faux, u, {nuit: false, orientation: false, u: u, aide: aide}
    n = 0
    for r in *rects
      n += 1 if r.color == Blitbuffer.COLOR_GREEN
    n
  -- La case (x,y) occupe l'écran (x-1)*u, (y-1)*u ; les DESTINATIONS sont
  -- centrees (u/4, u/2, u/2), la selection (2, 2, u-4, u-4).
  contient = (liste, x, y, w, h) ->
    for r in *liste
      return true if r.color == Blitbuffer.COLOR_GREEN and r.x == x and r.y == y and r.w == w and r.h == h
    false
  rects = {}
  def.dessiner bb_faux, u, {nuit: false, orientation: false, u: u, aide: false}
  sans = [r for r in *rects]
  helpers.assertTrue contient(sans, 2, 2, u - 4, u - 4), "pion sélectionné toujours surligné sans aide"
  helpers.assertFalse contient(sans, 25, 125, u / 2, u / 2), "pas de destination (1,2) sans aide"
  rects = {}
  def.dessiner bb_faux, u, {nuit: false, orientation: false, u: u, aide: true}
  avec = [r for r in *rects]
  helpers.assertTrue contient(avec, 2, 2, u - 4, u - 4), "sélection toujours surlignée avec aide"
  helpers.assertTrue contient(avec, 25, 125, u / 2, u / 2), "destination (1,2) présente avec aide"
  helpers.assertTrue vertes(true) > vertes(false), "l'aide ajoute des destinations"

-- 14. La vraie sauvegarde de l'utilisateur (même chaîne que le test moteur
--     « rechargement de la partie réelle de l'utilisateur ») se recharge par
--     `def.importer` et le coup (8,4)->(7,4) est jouable AU TAP.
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
]==]

push helpers.runTest "ui latrunculorum : vraie sauvegarde de l'utilisateur rejouée au tap", ->
  def = Ui.def
  def.nouvelle_partie_humaine!
  helpers.assertTrue def.importer(SAV_UTILISATEUR .. "\njournal="), "sauvegarde réelle importée"
  helpers.assertFalse def.est_finie!, "partie non finie"
  avant = def.coups_joues!
  r1 = def.tap 8, 4
  helpers.assertFalse r1, "taper (8,4) sélectionne sans jouer"
  helpers.assertEqual def.coups_joues!, avant, "la sélection ne joue rien"
  r2 = def.tap 7, 4
  helpers.assertTrue r2, "(8,4)->(7,4) joué au tap"
  helpers.assertEqual def.coups_joues!, avant + 1, "le coup est bien dans l'historique du moteur"

-- ---------------------------------------------------------------------------
-- Sequence complete de l'interface : apres la capture blanche, le tour du Noir,
-- le tour du Blanc, la case marquee est vide DES LE RETOUR DU TRAIT aux Noirs,
-- et un tap noir peut y jouer. Le message « Retirez » n'apparait que lorsqu'un
-- tap peut effectivement retirer une piece.
-- ---------------------------------------------------------------------------
push helpers.runTest "ui latrunculorum : tap sur la case libérée par le retrait automatique", ->
  etat = construire {
    {5, 4, 1}, {7, 5, 1}, {6, 5, 2}, {6, 6, 2}
    {8, 8, 2}, {1, 1, 2}, {1, 8, 1}, {8, 1, 1}
  }, 1
  j = etat.jeu
  -- Blanc e4->e5 marque le noir f5 (6,5)
  r = Logique.tap etat, 5, 4
  helpers.assertFalse r.joue, "sélection du blanc"
  r = Logique.tap etat, 5, 5
  helpers.assertTrue r.joue, "e4->e5 joué au tap"
  helpers.assertEqual j.b[idx(6, 5)], 4, "noir f5 marqué"
  -- 1er tour du Noir
  Logique.tap etat, 8, 8
  r = Logique.tap etat, 8, 7
  helpers.assertTrue r.joue, "1er coup du Noir"
  helpers.assertEqual j.b[idx(6, 5)], 4, "le noir marqué est toujours là"
  -- Blanc joue : le retrait automatique vide (6,5) avant le coup du Noir
  Logique.tap etat, 1, 8
  r = Logique.tap etat, 1, 7
  helpers.assertTrue r.joue, "coup du Blanc"
  helpers.assertEqual j.trait, 2, "trait aux Noirs"
  helpers.assertEqual j.b[idx(6, 5)], 0, "case (6,5) vidée dès le retour du trait"
  helpers.assertTrue (Logique.etat_texte(etat)\find "Retirez") == nil,
    "aucun message « Retirez » : aucun retrait n'est jouable"
  -- un tap noir sur cette case vide, depuis le voisin (6,6), réussit
  r = Logique.tap etat, 6, 6
  helpers.assertFalse r.joue, "sélection du noir voisin"
  r = Logique.tap etat, 6, 5
  helpers.assertTrue r.joue, "le Noir joue sur la case libérée"
  helpers.assertEqual j.b[idx(6, 5)], 2, "pièce noire sur la case libérée"

push helpers.runTest "ui latrunculorum : « Retirez » seulement si un tap peut retirer", ->
  -- Une marque mûre unique est retirée automatiquement par le moteur : il n'y
  -- a aucun coup retrait à proposer, donc aucun message ne doit apparaître.
  etat = construire {{2, 3, 2}, {4, 3, 2}, {3, 3, 3}, {1, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}}, 1
  etat.jeu.src[idx(3, 3)] = "m"
  etat.jeu\recalculer_hachage!
  helpers.assertEqual #etat.jeu\pieces_a_retirer!, 1, "une marque mûre"
  helpers.assertEqual #Logique.retraits(etat), 0, "aucun coup retrait (marque unique)"
  txt = Logique.etat_texte etat
  helpers.assertTrue (txt\find "Retirez") == nil, "pas de message « Retirez » : #{txt}"
  -- Dès qu'un vrai choix de retrait existe, le message apparaît.
  etat2 = construire {{2, 3, 2}, {4, 3, 2}, {2, 5, 2}, {4, 5, 2}, {3, 3, 3}, {3, 5, 3}, {1, 1, 1}, {7, 7, 1}, {8, 1, 2}, {8, 8, 2}}, 1
  etat2.jeu.src[idx(3, 3)] = "m"
  etat2.jeu.src[idx(3, 5)] = "m"
  etat2.jeu\recalculer_hachage!
  helpers.assertEqual #Logique.retraits(etat2), 2, "deux coups retrait"
  txt2 = Logique.etat_texte etat2
  helpers.assertTrue (txt2\find "Retirez") != nil, "message « Retirez » avec un vrai choix : #{txt2}"

os.exit 1 if not helpers.report results
print "All tests passed"
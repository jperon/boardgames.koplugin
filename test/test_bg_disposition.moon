-- test/test_bg_disposition.moon
-- Tests purs de bg_disposition : invariants vérifiés sur TOUTES les
-- combinaisons d'écrans, de plateaux et de nombres de boutons.
helpers = require "test.helpers"
D = require("bg_disposition").Disposition

results = {}
push = (v) -> results[#results + 1] = v

-- Écrans du cahier des charges.
ECRANS = {
  {w: 800,  h: 1100, nom: "portrait 800x1100"}
  {w: 1918, h: 1165, nom: "paysage 1918x1165"}
  {w: 1100, h: 800,  nom: "paysage 1100x800"}
  {w: 1000, h: 1000, nom: "presque carré 1000x1000"}
  {w: 1100, h: 1000, nom: "presque carré 1100x1000"}
  {w: 480,  h: 1000, nom: "très étroit 480x1000"}
}

PLATEAUX = {
  {c: 8,  l: 8,  nom: "8x8"}
  {c: 10, l: 10, nom: "10x10"}
  {c: 8,  l: 16, nom: "8x16 (rithmomachie, rectangulaire)"}
}

-- 1. Toutes combinaisons (ecran x plateau x nb_boutons) : invariants.
push helpers.runTest "invariants : rien ne déborde, rien ne se chevauche, icônes ≥ min", ->
  marge = 10
  for ecran in *ECRANS
    for pl in *PLATEAUX
      for n = 4, 10
        d = D.calculer {
          ecran_w: ecran.w
          ecran_h: ecran.h
          colonnes: pl.c
          lignes: pl.l
          nb_boutons: n
          taille_min_icone: 40
          taille_max_icone: 64
          marge: marge
        }
        p, b, t = d.plateau, d.barre, d.texte
        -- Le plateau ne déborde pas.
        helpers.assertTrue p.x >= 0 and p.y >= 0, "#{ecran.nom} #{pl.nom} n:#{n} plateau négatif"
        helpers.assertTrue p.x + p.w <= ecran.w and p.y + p.h <= ecran.h, "#{ecran.nom} #{pl.nom} n:#{n} plateau déborde"
        helpers.assertTrue p.w == pl.c * p.u and p.h == pl.l * p.u, "#{ecran.nom} plateau ≠ colonnes×u"
        -- La barre ne déborde pas.
        helpers.assertTrue b.x >= 0 and b.y >= 0 and b.x + b.w <= ecran.w and b.y + b.h <= ecran.h, "#{ecran.nom} #{pl.nom} n:#{n} barre déborde"
        -- Le texte ne déborde pas.
        helpers.assertTrue t.x >= 0 and t.y >= 0 and t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, "#{ecran.nom} #{pl.nom} n:#{n} texte déborde"
        -- Aucun chevauchement plateau/barre/texte.
        helpers.assertFalse (p.x < b.x + b.w and b.x < p.x + p.w and p.y < b.y + b.h and b.y < p.y + p.h), "#{ecran.nom} plateau/barre chevauchent"
        helpers.assertFalse (p.x < t.x + t.w and t.x < p.x + p.w and p.y < t.y + t.h and t.y < p.y + p.h), "#{ecran.nom} plateau/texte chevauchent"
        -- Un rect texte vide (w=0 : barre en colonne sans place) n'occupe rien.
        helpers.assertFalse (t.w > 0 and t.h > 0 and b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), "#{ecran.nom} barre/texte chevauchent"
        -- icônes ≥ taille_min_icone et ≤ taille_max_icone.
        helpers.assertTrue b.icone >= 40, "#{ecran.nom} #{pl.nom} n:#{n} icône < min"
        helpers.assertTrue b.icone <= 64, "#{ecran.nom} #{pl.nom} n:#{n} icône > max"
        -- Les boutons restent dans la grille de la barre.
        for i = 1, n
          r = D.bouton_rect d, i
          helpers.assertTrue r.x >= b.x and r.y >= b.y and r.x + r.w <= b.x + b.w and r.y + r.h <= b.y + b.h, "#{ecran.nom} bouton #{i} hors barre"

-- 2. Orientation : barre en ligne pour un bande horizontale (portrait),
--    en colonne pour une bande verticale (paysage).
push helpers.runTest "orientation : ligne en portrait, colonne en paysage", ->
  port = D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertEqual port.barre.orientation, "ligne"
  p = D.calculer {ecran_w: 1918, ecran_h: 1165, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertEqual p.barre.orientation, "colonne"

-- 3. Le plateau n'est pas réduit quand l'espace suffit (u maximal).
push helpers.runTest "plateau non réduit quand l'espace suffit (u maximal)", ->
  d = D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertFalse d.reduit
  u_ideal = math.floor math.min((800 - 20) / 8, (1100 - 20) / 8)
  helpers.assertEqual d.plateau.u, u_ideal, "u maximal"

-- 4. Presque carré : réduction si (et seulement si) inévitable.
push helpers.runTest "1000x1000 : réduit du strict nécessaire", ->
  d = D.calculer {ecran_w: 1000, ecran_h: 1000, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertTrue d.reduit, "on a dû réduire pour loger la barre"
  -- Le plateau réduit doit loger la barre : une ligne de 40 px tient en dessous.
  helpers.assertTrue (1000 - (d.plateau.y + d.plateau.h) - 10) >= 40, "barre logeable après réduction"
  helpers.assertTrue d.plateau.u > 0

push helpers.runTest "1100x1000 : non réduit (bande à droite suffisante)", ->
  d = D.calculer {ecran_w: 1100, ecran_h: 1000, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertFalse d.reduit
  u_ideal = math.floor math.min((1100 - 20) / 8, (1000 - 20) / 8)
  helpers.assertEqual d.plateau.u, u_ideal

-- 5. texte d'état adjacent au plateau, barre à l'extrémité opposée.
push helpers.runTest "texte adjacent au plateau, barre à l'extrémité opposée", ->
  -- Bande horizontale (portrait) : texte en haut de la bande (sous le
  -- plateau), barre en bas de la bande, alignée à gauche.
  d = D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertEqual d.barre.orientation, "ligne"
  helpers.assertEqual d.texte.y, d.plateau.y + d.plateau.h, "texte adjacent au plateau"
  helpers.assertEqual d.texte.x, d.barre.x
  helpers.assertEqual d.texte.w, 800 - 2 * d.marge, "texte pleine largeur de la bande"
  helpers.assertEqual d.texte.y + d.texte.h, d.barre.y, "barre en bas de la bande"
  -- Bande verticale (paysage) : texte à gauche de la bande (adjacent au
  -- plateau), barre calée à droite de la bande.
  dc = D.calculer {ecran_w: 1100, ecran_h: 800, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertEqual dc.barre.orientation, "colonne"
  bande_x = dc.plateau.x + dc.plateau.w
  bande_w = 1100 - dc.marge - bande_x
  helpers.assertEqual dc.texte.x, bande_x + dc.marge, "texte adjacent au plateau (à la marge près)"
  helpers.assertEqual dc.texte.y, dc.barre.y, "texte et barre en haut de la bande"
  helpers.assertEqual dc.texte.w, bande_w - dc.barre.w - 2 * dc.marge, "texte entre plateau et barre"

-- 6. Boutons indexés : l'ordre de remplissage est déterministe et dans la
--    grille ; chaque bouton occupe une case distincte.
push helpers.runTest "boutons : ordre déterministe, cases distinctes", ->
  for ecran in *ECRANS
    d = D.calculer {ecran_w: ecran.w, ecran_h: ecran.h, colonnes: 8, lignes: 8, nb_boutons: 6, taille_min_icone: 40, marge: 10}
    positions = {}
    for i = 1, 6
      r = D.bouton_rect d, i
      cle = "#{r.x},#{r.y}"
      helpers.assertFalse positions[cle], "#{ecran.nom} deux boutons au même endroit"
      positions[cle] = true

-- 7. Beaucoup de boutons sur petit écran : tout tient (quitte à réduire).
push helpers.runTest "10 boutons très étroit : invariants tiennent (réduction ok)", ->
  d = D.calculer {ecran_w: 480, ecran_h: 1000, colonnes: 8, lignes: 8, nb_boutons: 10, taille_min_icone: 40, marge: 10}
  helpers.assertTrue d.plateau.u > 0
  helpers.assertTrue d.barre.icone >= 40
  helpers.assertTrue d.barre.x + d.barre.w <= 480 and d.barre.y + d.barre.h <= 1000

-- 8. Plafond taille_max_icone : icône ≤ max pour toutes les combinaisons,
--    quelle que soit la valeur du plafond ; barre alignée (gauche/haut).
push helpers.runTest "icône ≤ taille_max_icone (toutes combinaisons), barre alignée", ->
  marge = 10
  for max in *{48, 64, 88, 120}
    for ecran in *ECRANS
      for pl in *PLATEAUX
        for n = 4, 10
          d = D.calculer {
            ecran_w: ecran.w
            ecran_h: ecran.h
            colonnes: pl.c
            lignes: pl.l
            nb_boutons: n
            taille_min_icone: 40
            taille_max_icone: max
            marge: marge
          }
          b, t, p = d.barre, d.texte, d.plateau
          helpers.assertTrue b.icone <= max, "#{ecran.nom} #{pl.nom} n:#{n} max:#{max} icône > max"
          helpers.assertTrue b.icone >= 40, "#{ecran.nom} #{pl.nom} n:#{n} max:#{max} icône < min"
          -- Alignement : bande en ligne -> barre collée à gauche (marge) ;
          -- bande en colonne -> barre collée en haut (marge).
          if b.orientation == "ligne"
            helpers.assertEqual b.x, marge, "barre alignée à gauche"
          else
            helpers.assertEqual b.y, marge, "barre alignée en haut"
          -- Le texte reste dans la bande, sans chevauchement.
          helpers.assertTrue t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, "texte déborde"
          helpers.assertFalse (t.w > 0 and t.h > 0 and b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), "barre/texte chevauchent"

-- 9. Cas limite : taille_max_icone < taille_min_icone -> le minimum l'emporte.
push helpers.runTest "max < min : taille_min_icone l'emporte", ->
  d = D.calculer {
    ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4
    taille_min_icone: 60
    taille_max_icone: 30
    marge: 10
  }
  helpers.assertEqual d.barre.icone, 60, "le minimum prime sur un max trop petit"

copie_max = (o, max) ->
  r = {}
  r[k] = v for k, v in pairs o
  r.taille_max_icone = max
  r

-- 10. Un plafond plus petit libère de l'espace pour le texte d'état.
push helpers.runTest "le texte d'état gagne l'espace libéré par le plafond", ->
  base = {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  grand = D.calculer copie_max base, 10000
  petit = D.calculer copie_max base, 60
  -- La barre en ligne libère de la hauteur ; le texte en ligne gagne.
  helpers.assertEqual petit.barre.orientation, "ligne"
  helpers.assertTrue petit.barre.h < grand.barre.h, "barre plus courte avec un petit plafond"
  helpers.assertTrue petit.texte.h > grand.texte.h, "texte plus haut avec un petit plafond"
  helpers.assertEqual petit.texte.h, grand.texte.h + (grand.barre.h - petit.barre.h), "espace entièrement rendu au texte"

-- 11. En COLONNE, le texte est à GAUCHE de la bande (entre le plateau et la
--     barre) et occupe toute la hauteur de la bande ; pour TOUTES les
--     combinaisons il est entièrement dans l'écran et ne chevauche ni la
--     barre ni le plateau. En ligne, il occupe toute la largeur de la bande.
push helpers.runTest "texte : entièrement dans l'écran, largeur de bande (toutes combinaisons)", ->
  marge = 10
  for ecran in *ECRANS
    for pl in *PLATEAUX
      for n = 4, 10
        d = D.calculer {
          ecran_w: ecran.w
          ecran_h: ecran.h
          colonnes: pl.c
          lignes: pl.l
          nb_boutons: n
          taille_min_icone: 40
          taille_max_icone: 64
          marge: marge
        }
        p, b, t = d.plateau, d.barre, d.texte
        -- Entièrement dans l'écran.
        helpers.assertTrue t.x >= 0 and t.y >= 0, "#{ecran.nom} #{pl.nom} n:#{n} texte négatif"
        helpers.assertTrue t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, "#{ecran.nom} #{pl.nom} n:#{n} texte déborde"
        -- Aucun chevauchement.
        helpers.assertFalse (p.x < t.x + t.w and t.x < p.x + p.w and p.y < t.y + t.h and t.y < p.y + p.h), "#{ecran.nom} #{pl.nom} n:#{n} plateau/texte chevauchent"
        helpers.assertFalse (t.w > 0 and t.h > 0 and b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), "#{ecran.nom} #{pl.nom} n:#{n} barre/texte chevauchent"
        if b.orientation == "colonne"
          -- bande verticale = tout ce qui reste à droite du plateau.
          bande_x = p.x + p.w
          bande_w = ecran.w - marge - bande_x
          helpers.assertEqual t.x, bande_x + marge, "#{ecran.nom} #{pl.nom} n:#{n} texte décollé du bord gauche de la bande"
          helpers.assertEqual t.w, bande_w - b.w - 2 * marge, "#{ecran.nom} #{pl.nom} n:#{n} texte ≠ place entre plateau et barre"
          helpers.assertEqual t.y, b.y, "#{ecran.nom} #{pl.nom} n:#{n} texte pas en haut de la bande"
          helpers.assertEqual b.x + b.w, bande_x + bande_w, "#{ecran.nom} #{pl.nom} n:#{n} barre décollée du bord droit de la bande"
        else
          -- bande horizontale = toute la largeur restante sous le plateau.
          helpers.assertEqual t.x, marge, "#{ecran.nom} #{pl.nom} n:#{n} texte pas au bord gauche"
          helpers.assertEqual t.w, ecran.w - 2 * marge, "#{ecran.nom} #{pl.nom} n:#{n} texte ≠ largeur de la bande"
          helpers.assertEqual t.y + t.h, b.y, "#{ecran.nom} #{pl.nom} n:#{n} texte pas au-dessus de la barre"

-- 12. Bande verticale étroite : la barre est calée au bord DROIT de la bande,
--     le texte (entre plateau et barre) reste dans l'écran et ne chevauche ni
--     le plateau ni la barre.
push helpers.runTest "colonne : barre au bord droit, texte entre plateau et barre", ->
  d = D.calculer {ecran_w: 1100, ecran_h: 200, colonnes: 8, lignes: 8, nb_boutons: 10, taille_min_icone: 40, taille_max_icone: 64, marge: 10}
  helpers.assertEqual d.barre.orientation, "colonne"
  bande_x = d.plateau.x + d.plateau.w
  bande_w = 1100 - d.marge - bande_x
  helpers.assertEqual d.barre.x + d.barre.w, bande_x + bande_w, "barre au bord droit de la bande"
  helpers.assertEqual d.barre.y, d.marge, "barre en haut de la bande"
  helpers.assertTrue d.texte.x >= bande_x and d.texte.x + d.texte.w <= d.barre.x, "texte entre plateau et barre"
  helpers.assertTrue d.texte.y + d.texte.h <= 200, "texte y reste dans l'écran"

-- 13. Les boutons sont plus éloignés du plateau que le texte, pour éviter les
--     appuis involontaires.
push helpers.runTest "barre plus loin du plateau que le texte", ->
  -- Portrait (bande horizontale) : le texte touche le plateau, la barre est
  -- sous le texte.
  d = D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  helpers.assertEqual d.barre.orientation, "ligne"
  helpers.assertEqual d.texte.y, d.plateau.y + d.plateau.h, "texte adjacent au plateau"
  helpers.assertTrue d.barre.y >= d.texte.y + d.texte.h, "barre sous le texte (plus loin du plateau)"
  -- Paysage (bandes verticales) : le texte touche le plateau, la barre est à
  -- droite du texte.
  for e in *{{w: 1918, h: 1165}, {w: 1100, h: 800}}
    dc = D.calculer {ecran_w: e.w, ecran_h: e.h, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
    helpers.assertEqual dc.barre.orientation, "colonne"
    helpers.assertEqual dc.texte.x, dc.plateau.x + dc.plateau.w + dc.marge, "texte adjacent au plateau (#{e.w}x#{e.h})"
    helpers.assertTrue dc.barre.x > dc.texte.x, "barre à droite du texte (#{e.w}x#{e.h})"

-- 14. Place minimale du texte (bande VERTICALE) : le candidat « superposé »
--     est retenu pour un plateau haut (8x16 sur 1072x1448, 10 boutons) —
--     texte en haut sur toute la largeur de la bande, grille d'icônes en bas —
--     avec des icônes plus grandes que le plafond de 44 px imposé jusqu'ici
--     faute de place pour le texte en « côte à côte ».
CAS_SUPERPOSE = {
  ecran_w: 1072
  ecran_h: 1448
  colonnes: 8
  lignes: 16
  nb_boutons: 10
  taille_min_icone: 40
  taille_max_icone: 96
  texte_min_h: 200
  texte_min_w: 250
}

chevauche = (a, b) ->
  a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h

push helpers.runTest "8x16 + texte_min : mode superposé, icônes > 44 px, grille", ->
  d = D.calculer CAS_SUPERPOSE
  b, t, p = d.barre, d.texte, d.plateau
  helpers.assertEqual b.mode, "superpose", "candidat superposé retenu"
  helpers.assertEqual b.orientation, "ligne", "remplissage par rangées (bouton_rect cohérent)"
  helpers.assertTrue b.icone > 44, "icône > 44 px (plafond historique)"
  helpers.assertTrue b.cols >= 2, "au moins 2 colonnes d'icônes"
  helpers.assertTrue b.lignes >= 1
  -- Place minimale du texte garantie.
  helpers.assertTrue t.h >= 200, "texte.h >= texte_min_h (200), got #{t.h}"
  helpers.assertTrue t.w >= 250, "texte.w >= texte_min_w (250), got #{t.w}"
  -- Texte en HAUT de la bande (adjacent au plateau), barre en BAS.
  bande_x = p.x + p.w
  bande_w = 1072 - d.marge - bande_x
  helpers.assertEqual t.x, bande_x, "texte au bord gauche de la bande"
  helpers.assertEqual t.w, bande_w, "texte sur toute la largeur de la bande"
  helpers.assertEqual t.y, p.y, "texte en haut de la bande"
  helpers.assertEqual t.y + t.h, b.y, "barre juste sous le texte (aucun trou, aucun chevauchement)"
  helpers.assertEqual b.y + b.h, t.y + t.h + b.h, "barre en bas de la bande"
  helpers.assertEqual b.y + b.h, 1448 - d.marge, "barre au bord bas de l'écran"
  -- Barre et texte dans la bande, dans l'écran, sans chevauchement.
  helpers.assertTrue b.x >= bande_x and b.x + b.w <= bande_x + bande_w, "barre dans la bande"
  helpers.assertTrue t.x >= 0 and t.y >= 0 and t.x + t.w <= 1072 and t.y + t.h <= 1448, "texte dans l'écran"
  helpers.assertFalse chevauche(b, t), "barre et texte ne se chevauchent pas"
  -- Boutons : deux à deux disjoints, dans la barre, hors de la zone texte.
  rects = {}
  for i = 1, CAS_SUPERPOSE.nb_boutons
    r = D.bouton_rect d, i
    helpers.assertTrue r.x >= b.x and r.y >= b.y and r.x + r.w <= b.x + b.w and r.y + r.h <= b.y + b.h, "bouton #{i} hors de la barre"
    helpers.assertTrue r.x >= 0 and r.y >= 0 and r.x + r.w <= 1072 and r.y + r.h <= 1448, "bouton #{i} hors de l'écran"
    helpers.assertFalse chevauche(r, t), "bouton #{i} sur la zone texte"
    for j = 1, i - 1
      helpers.assertFalse chevauche(r, rects[j]), "boutons #{j} et #{i} se chevauchent"
    rects[i] = r

-- 15. Déterminisme : les mêmes réglages donnent le même résultat quel que soit
--     l'ordre des clés / l'identité du jeu appelant (aucun cas particulier).
--     Le module ne connaît pas de jeu : deux contextes équivalents (mêmes
--     nombres, tables distinctes, ordre de clés différent) doivent être égaux.
push helpers.runTest "superposé : résultat identique pour deux contextes équivalents", ->
  a = D.calculer CAS_SUPERPOSE
  autre = {
    lignes: 16
    ecran_h: 1448
    texte_min_w: 250
    nb_boutons: 10
    ecran_w: 1072
    texte_min_h: 200
    taille_max_icone: 96
    colonnes: 8
    taille_min_icone: 40
  }
  b = D.calculer autre
  egaux = (u, v) ->
    for k, vv in pairs u
      if type(vv) == "table"
        return false unless egaux(vv, v[k])
      else
        return false if v[k] != vv
    for k in pairs v
      return false if u[k] == nil
    true
  helpers.assertTrue egaux(a, b), "deux appels équivalents donnent le même résultat"
  helpers.assertEqual a.barre.mode, "superpose"
  helpers.assertEqual a.barre.icone, b.barre.icone
  helpers.assertEqual a.barre.cols, b.barre.cols
  helpers.assertEqual a.texte.w, b.texte.w

-- 16. Valeur FIGÉE du comportement historique : 8x8 sur 1072x1448 sans
--     texte_min_* (défauts = 8 de marge, 4 boutons, 40..64 d'icône). Valeurs
--     relevées AVANT l'ajout des minima ; toute dérive est une régression.
push helpers.runTest "8x8 1072x1448 sans texte_min : disposition historique figée", ->
  d = D.calculer {ecran_w: 1072, ecran_h: 1448, colonnes: 8, lignes: 8}
  helpers.assertEqual d.marge, 8
  helpers.assertFalse d.reduit
  helpers.assertEqual d.plateau.x, 8
  helpers.assertEqual d.plateau.y, 8
  helpers.assertEqual d.plateau.w, 1056
  helpers.assertEqual d.plateau.h, 1056
  helpers.assertEqual d.plateau.u, 132
  helpers.assertEqual d.barre.x, 8
  helpers.assertEqual d.barre.y, 1376
  helpers.assertEqual d.barre.w, 256
  helpers.assertEqual d.barre.h, 64
  helpers.assertEqual d.barre.orientation, "ligne"
  helpers.assertEqual d.barre.cols, 4
  helpers.assertEqual d.barre.lignes, 1
  helpers.assertEqual d.barre.icone, 64
  helpers.assertEqual d.barre.mode, "cote", "sans minima, le candidat historique reste retenu"
  helpers.assertEqual d.texte.x, 8
  helpers.assertEqual d.texte.y, 1064
  helpers.assertEqual d.texte.w, 1056
  helpers.assertEqual d.texte.h, 312

-- 17. Minima de texte inatteignables (démesurés par rapport à l'écran) : repli
--     sur la disposition historique au plateau MAXIMAL, et `reduit` ne ment
--     pas (aucune réduction réelle).
push helpers.runTest "texte_min démesuré : repli historique, reduit = faux", ->
  d = D.calculer {
    ecran_w: 1072
    ecran_h: 1448
    colonnes: 8
    lignes: 16
    nb_boutons: 10
    taille_min_icone: 40
    taille_max_icone: 96
    texte_min_h: 5000
    texte_min_w: 5000
  }
  u_max = math.floor math.min((1072 - 16) / 8, (1448 - 16) / 16)
  helpers.assertEqual d.plateau.u, u_max, "repli au plateau maximal"
  helpers.assertFalse d.reduit, "aucune réduction réelle -> reduit = faux"
  helpers.assertEqual d.barre.mode, "cote", "repli sur la disposition historique"
  helpers.assertTrue d.barre.x >= 0 and d.barre.y >= 0 and d.barre.x + d.barre.w <= 1072 and d.barre.y + d.barre.h <= 1448, "barre dans l'écran"
  helpers.assertTrue d.texte.x >= 0 and d.texte.y >= 0 and d.texte.x + d.texte.w <= 1072 and d.texte.y + d.texte.h <= 1448, "texte dans l'écran"
  helpers.assertFalse chevauche(d.barre, d.texte), "barre et texte disjoints"

-- 18. RÈGLE DE PRIORITÉ du plateau (bug rithmomachie 8x16 en portrait) : le
--     plateau est le PLUS GRAND possible ; la place demandée par le texte
--     d'état ne le rétrécit JAMAIS. Minima RÉELS de la rithmomachie (8 lignes
--     x 26 px, 40 caractères x 12 px) pris à l'échelle x2 (cas extrême) :
--     `plateau.u` doit rester EXACTEMENT celui obtenu avec texte_min_* = 0,
--     `reduit` doit rester faux, et barre/texte rester disjoints et dans
--     l'écran (le texte est alors simplement plus petit que souhaité).
MINIMA_X2 = {h: 8 * 26 * 2, w: 40 * 12 * 2}

ECRANS_RITHMO = {
  {w: 1072, h: 1448}
  {w: 1264, h: 1680}
  {w: 1404, h: 1872}
  {w: 1080, h: 1920}
}

avec_minima = (o, h, w) ->
  r = {k, v for k, v in pairs o}
  r.texte_min_h = h
  r.texte_min_w = w
  r

push helpers.runTest "8x16 : le texte ne rétrécit jamais le plateau (4 écrans, minima x2)", ->
  for e in *ECRANS_RITHMO
    socle = {
      ecran_w: e.w
      ecran_h: e.h
      colonnes: 8
      lignes: 16
      nb_boutons: 10
      taille_min_icone: 40
      taille_max_icone: 96
      marge: 8
    }
    nom = "#{e.w}x#{e.h}"
    ref = D.calculer socle
    d = D.calculer avec_minima socle, MINIMA_X2.h, MINIMA_X2.w
    p, b, t = d.plateau, d.barre, d.texte
    -- 1) Plateau maximal : rien ne change par rapport à texte_min_* = 0.
    helpers.assertEqual d.plateau.u, ref.plateau.u, "#{nom} le plateau ne rétrécit pas pour le texte"
    u_max = math.floor math.min((e.w - 2 * socle.marge) / 8, (e.h - 2 * socle.marge) / 16)
    helpers.assertEqual p.u, u_max, "#{nom} u = case maximale de l'écran"
    helpers.assertFalse d.reduit, "#{nom} aucune réduction (la barre tient)"
    -- 2) Le plateau tient dans l'écran.
    helpers.assertTrue p.x >= 0 and p.y >= 0 and p.x + p.w <= e.w and p.y + p.h <= e.h, "#{nom} plateau dans l'écran"
    -- 3) Barre et texte disjoints, dans l'écran.
    helpers.assertTrue b.x >= 0 and b.y >= 0 and b.x + b.w <= e.w and b.y + b.h <= e.h, "#{nom} barre dans l'écran"
    helpers.assertTrue t.x >= 0 and t.y >= 0 and t.x + t.w <= e.w and t.y + t.h <= e.h, "#{nom} texte dans l'écran"
    helpers.assertFalse chevauche(b, t), "#{nom} barre et texte disjoints"
    helpers.assertFalse chevauche(p, t), "#{nom} plateau et texte disjoints"
    helpers.assertFalse chevauche(p, b), "#{nom} plateau et barre disjoints"
    helpers.assertTrue b.icone >= socle.taille_min_icone, "#{nom} icône utilisable"
    -- 4) Aucun candidat ne respecte des minima aussi larges : le texte
    --    garde au moins la surface de la disposition historique « côte à côte ».
    helpers.assertTrue t.w * t.h >= ref.texte.w * ref.texte.h, "#{nom} le texte ne perd pas de surface"

-- 19. La réduction du plateau ne dépend QUE de la barre : pour toutes les
--     combinaisons (écran x plateau x nb_boutons), `plateau.u` et `reduit`
--     sont identiques avec des minima de texte modestes, larges ou absurdes,
--     et barre/texte restent disjoints et dans l'écran.
push helpers.runTest "plateau.u et reduit ne dépendent pas du texte (toutes combinaisons)", ->
  for minima in *{{h: 200, w: 250}, MINIMA_X2, {h: 5000, w: 5000}}
    for ecran in *ECRANS
      for pl in *PLATEAUX
        for n = 4, 10
          socle = {
            ecran_w: ecran.w
            ecran_h: ecran.h
            colonnes: pl.c
            lignes: pl.l
            nb_boutons: n
            taille_min_icone: 40
            taille_max_icone: 64
            marge: 10
          }
          ref = D.calculer socle
          d = D.calculer avec_minima socle, minima.h, minima.w
          ou = "#{ecran.nom} #{pl.nom} n:#{n} minima #{minima.h}/#{minima.w}"
          helpers.assertEqual d.plateau.u, ref.plateau.u, "#{ou} u indépendant du texte"
          helpers.assertEqual d.reduit, ref.reduit, "#{ou} reduit indépendant du texte"
          t, b = d.texte, d.barre
          helpers.assertTrue t.x >= 0 and t.y >= 0 and t.x + t.w <= ecran.w and t.y + t.h <= ecran.h, "#{ou} texte dans l'écran"
          helpers.assertFalse chevauche(b, t), "#{ou} barre et texte disjoints"
          helpers.assertFalse chevauche(d.plateau, t), "#{ou} plateau et texte disjoints"

-- 20. À icône égale, « côte à côte » (disposition historique) l'emporte ; les
--     minima du texte sont respectés quand ils sont atteignables.
push helpers.runTest "minima atteignables : à icône égale, « côte à côte » l'emporte", ->
  socle = {
    ecran_w: 1072
    ecran_h: 1448
    colonnes: 8
    lignes: 16
    nb_boutons: 10
    taille_min_icone: 40
    taille_max_icone: 96
    marge: 8
  }
  d = D.calculer avec_minima socle, 200, 200
  b, t = d.barre, d.texte
  -- La colonne d'icônes du plateau maximal donne déjà l'icône maximale : le
  -- candidat superposé n'apporterait rien, c'est donc « côte à côte ».
  helpers.assertEqual b.mode, "cote", "à icône égale, « côte à côte » l'emporte"
  helpers.assertEqual b.icone, 96, "icône au plafond"
  helpers.assertTrue t.w >= 200 and t.h >= 200, "minima atteignables respectés (got #{t.w}x#{t.h})"
  helpers.assertFalse chevauche(b, t), "barre et texte disjoints"

-- 21. Repli « le plus proche des minima » (le cas de la liseuse : plateau
--     8x16 de la rithmomachie, minima réels inatteignables). L'ancien critère
--     (plus grande SURFACE de texte) retenait « côte à côte » : le texte y
--     était haut mais étroit (208 px sur 1072x1448), coincé entre le plateau
--     et la colonne d'icônes. Le nouveau critère, score = min(1, w/min_w) ×
--     min(1, h/min_h), retient « superposé » : le texte occupe TOUTE la
--     largeur de la bande (344 px), bien plus lisible, même si sa surface est
--     plus petite (il perd la hauteur gagnée par la colonne d'icônes).
REPRO = {
  ecran_w: 1072
  ecran_h: 1448
  colonnes: 8
  lignes: 16
  nb_boutons: 10
  taille_min_icone: 75
  taille_max_icone: 120
  marge: 8
  texte_min_h: 390
  texte_min_w: 900
}

push helpers.runTest "1072x1448 minima inatteignables : repli vers le superposé (texte large)", ->
  d = D.calculer REPRO
  b, t, p = d.barre, d.texte, d.plateau
  bande_w = REPRO.ecran_w - d.marge - (p.x + p.w)
  helpers.assertEqual b.mode, "superpose", "le repli préfère le texte large au texte haut et étroit"
  helpers.assertTrue t.w > 300, "texte.w > 300 (toute la largeur de la bande), got #{t.w}"
  helpers.assertEqual t.w, bande_w, "texte sur toute la largeur de la bande"
  -- L'ancien critère (plus grande SURFACE) aurait retenu « côte à côte » : texte
  -- de bande_w - 120 (icône au plafond) - 2 marges sur toute la hauteur de la
  -- bande. Le texte retenu a une surface PLUS PETITE : la surface n'est plus
  -- le critère.
  bande_h = REPRO.ecran_h - 2 * d.marge
  cote_texte_w = bande_w - REPRO.taille_max_icone - 2 * d.marge
  helpers.assertTrue (t.w * t.h) < cote_texte_w * bande_h, "surface #{t.w}x#{t.h} < côte à côte #{cote_texte_w}x#{bande_h}"
  -- Le repli ne touche ni le plateau ni l'utilisabilité des icônes.
  helpers.assertFalse d.reduit, "aucune réduction"
  helpers.assertEqual p.u, 89, "u inchangé (plateau maximal)"
  helpers.assertTrue b.icone >= REPRO.taille_min_icone and b.icone <= REPRO.taille_max_icone, "icône dans [min, max]"
  helpers.assertTrue b.orientation == "ligne", "grille remplie par rangées (bouton_rect cohérent)"
  for i = 1, REPRO.nb_boutons
    r = D.bouton_rect d, i
    helpers.assertTrue r.x >= b.x and r.y >= b.y and r.x + r.w <= b.x + b.w and r.y + r.h <= b.y + b.h, "bouton #{i} dans la barre"
    helpers.assertFalse chevauche(r, t), "bouton #{i} sur la zone texte"
  helpers.assertFalse chevauche(b, t), "barre et texte disjoints"

-- 22. Les minima du texte ne changent QUE la répartition de la bande : le
--     plateau (u) et `reduit` sont ceux obtenus avec des minima nuls, et sans
--     minima c'est la disposition historique « côte à côte » qui revient.
push helpers.runTest "1072x1448 : même plateau qu'avec des minima nuls", ->
  sans = {
    ecran_w: REPRO.ecran_w
    ecran_h: REPRO.ecran_h
    colonnes: REPRO.colonnes
    lignes: REPRO.lignes
    nb_boutons: REPRO.nb_boutons
    taille_min_icone: REPRO.taille_min_icone
    taille_max_icone: REPRO.taille_max_icone
    marge: REPRO.marge
    texte_min_h: 0
    texte_min_w: 0
  }
  ref = D.calculer sans
  d = D.calculer REPRO
  helpers.assertEqual d.plateau.u, ref.plateau.u, "u identique à minima nuls"
  helpers.assertEqual d.reduit, ref.reduit, "reduit identique à minima nuls"
  helpers.assertEqual d.plateau.x, ref.plateau.x
  helpers.assertEqual d.plateau.y, ref.plateau.y
  helpers.assertEqual ref.barre.mode, "cote", "sans minima : disposition historique"
  helpers.assertTrue d.texte.w > ref.texte.w, "avec minima, le repli donne un texte plus LARGE (#{d.texte.w} > #{ref.texte.w})"

os.exit 1 if not helpers.report results
print "All tests passed"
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

os.exit 1 if not helpers.report results
print "All tests passed"
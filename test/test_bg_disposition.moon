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
        helpers.assertFalse (b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), "#{ecran.nom} barre/texte chevauchent"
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

-- 5. texte d'état dans le reste de la bande.
push helpers.runTest "texte dans le reste de la bande, orienté selon la barre", ->
  d = D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 4, taille_min_icone: 40, marge: 10}
  if d.barre.orientation == "ligne"
    helpers.assertEqual d.texte.y, d.barre.y + d.barre.h, "texte sous la barre"
    helpers.assertEqual d.texte.x, d.barre.x
  else
    helpers.assertEqual d.texte.x, d.barre.x + d.barre.w, "texte à droite de la barre"
    helpers.assertEqual d.texte.y, d.barre.y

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
          helpers.assertFalse (b.x < t.x + t.w and t.x < b.x + b.w and b.y < t.y + t.h and t.y < b.y + b.h), "barre/texte chevauchent"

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

os.exit 1 if not helpers.report results
print "All tests passed"
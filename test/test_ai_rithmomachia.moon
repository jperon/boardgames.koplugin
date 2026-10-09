helpers = require "test.helpers"
Ai = require "ai_rithmomachia"
Rithmomachia = require "rithmomachia"
Recherche = require "search"
import concat, sort from table

results = {}
push = (v) -> results[#results + 1] = v

FORME_LETTRE = {rond: "R", triangle: "T", carre: "C"}
COULEUR_LETTRE = {[1]: "N", [2]: "B"}

valeur_piece = (p) ->
  return p.valeur unless p.forme == "pyramide"
  s = 0
  s += e.valeur for e in *p.etages
  s

code_etage = (e) -> COULEUR_LETTRE[e.couleur] .. FORME_LETTRE[e.forme] .. e.valeur

code_piece = (p) ->
  c = COULEUR_LETTRE[p.couleur]
  if p.forme == "pyramide"
    c .. "P|" .. concat([code_etage(e) for e in *p.etages], "|")
  else
    c .. FORME_LETTRE[p.forme] .. p.valeur

etat_chaine = (ai) ->
  parts = {}
  for y = 1, ai.rows
    for x = 1, ai.cols
      p = ai.c[y][x]
      parts[#parts + 1] = "#{x},#{y}:#{code_piece p}" if p
  sort parts
  concat parts, ";"

-- Reconstruit un objet rithmomachia.moon à partir de l'état de l'adaptateur :
-- les étages des pyramides sont recréés à la position courante de la pyramide,
-- ce qui neutralise l'obsolescence de leurs coordonnées dans le module.
vers_jeu = (ai) ->
  j = Rithmomachia!
  for y = 1, j.rows
    for x = 1, j.cols
      j.plateau[y][x] = nil
  for y = 1, ai.rows
    for x = 1, ai.cols
      p = ai.c[y][x]
      if p
        couleur = p.couleur == 1 and "noir" or "blanc"
        if p.forme == "pyramide"
          j.plateau[y][x] = j\creer_piece valeur_piece(p), "pyramide", couleur, x, y, [code_etage(e) for e in *p.etages]
        else
          j.plateau[y][x] = j\creer_piece p.valeur, p.forme, couleur, x, y, nil
  j.joueur_actuel = ai.trait == 1 and "noir" or "blanc"
  j

cle = (x, y) -> "#{x},#{y}"

-- Test différentiel : mouvements et victimes doivent coïncider avec le module.
compare = (ai, contexte) ->
  j = vers_jeu ai
  for y = 1, ai.rows
    for x = 1, ai.cols
      p = ai.c[y][x]
      if p and p.couleur == ai.trait
        attendu = {}
        for d in *j\coups_possibles {x, y}
          attendu[cle d[1], d[2]] = true
        obtenu = {}
        for d in *ai\destinations_piece x, y
          obtenu[cle d[1], d[2]] = true
        for k in pairs attendu
          helpers.assertTrue obtenu[k], "#{contexte} piece #{x},#{y} : coup manquant #{k}"
        for k in pairs obtenu
          helpers.assertTrue attendu[k], "#{contexte} piece #{x},#{y} : coup en trop #{k}"

        att2 = {}
        for v in *j\get_victimes_adjacentes {x, y}
          att2[cle v.pos[1], v.pos[2]] = true
        obt2 = {}
        for v in *ai\victimes_pour x, y
          obt2[cle v[1], v[2]] = true
        for k in pairs att2
          helpers.assertTrue obt2[k], "#{contexte} piece #{x},#{y} : victime manquante #{k}"
        for k in pairs obt2
          helpers.assertTrue att2[k], "#{contexte} piece #{x},#{y} : victime en trop #{k}"

sans_bruit = (f) ->
  ancien = _G.print
  _G.print = ->
  ok, err = pcall f
  _G.print = ancien
  error err unless ok

-- ===================== TESTS =====================

push helpers.runTest "différentiel mouvements/captures sur 50 parties aléatoires", ->
  math.randomseed 20261010
  for partie = 1, 50
    ai = Ai.depuis_jeu Rithmomachia!
    for ply = 1, 30
      break if ai\fin!
      coups = ai\coups!
      break if #coups == 0
      if ply <= 3 or ply % 7 == 0
        sans_bruit -> compare ai, "partie #{partie} ply #{ply}"
      c = coups[math.random #coups]
      ai\jouer c

push helpers.runTest "aller-retour jouer/annuler (pyramides incluses)", ->
  math.randomseed 7
  ai = Ai.depuis_jeu Rithmomachia!
  n = 0
  for ply = 1, 40
    coups = ai\coups!
    break if #coups == 0
    avant = etat_chaine ai
    h1, h2 = ai\hachage!
    fin_avant = ai\fin!
    c = coups[math.random #coups]
    ai\jouer c
    ai\annuler!
    helpers.assertEqual etat_chaine(ai), avant, "plateau non restauré (ply #{ply})"
    h3, h4 = ai\hachage!
    helpers.assertEqual "#{h1},#{h2}", "#{h3},#{h4}", "hachage non restauré (ply #{ply})"
    helpers.assertEqual tostring(ai\fin!), tostring(fin_avant), "état de fin non restauré (ply #{ply})"
    ai\jouer c
    n += #c.victimes
  helpers.assertTrue n > 0, "aucune capture rencontrée dans le test d'aller-retour"

push helpers.runTest "captures : rencontre, assaut, puissance vs module", ->
  attendu = (ai, x, y) ->
    res = {}
    for v in *ai\victimes_pour x, y
      res[cle v[1], v[2]] = true
    res

  -- Rencontre : deux ronds de valeur 5 en diagonale adjacente.
  ai = Ai.vide!
  ai\placer "rond", 1, 5, 1, 1
  ai\placer "rond", 2, 5, 2, 2
  helpers.assertTrue attendu(ai, 1, 1)["2,2"], "rencontre non détectée"
  sans_bruit -> compare ai, "rencontre"

  -- Rencontre : valeurs différentes, pas d'autres prédicats -> aucune capture.
  ai = Ai.vide!
  ai\placer "rond", 1, 5, 1, 1
  ai\placer "rond", 2, 6, 2, 2
  helpers.assertFalse attendu(ai, 1, 1)["2,2"], "fausse rencontre"
  sans_bruit -> compare ai, "pas de capture"

  -- Assaut : 36 à 3 cases vides d'un 12 (dy=4 -> d=3 ; 3*12=36). -.md:192-199
  ai = Ai.vide!
  ai\placer "rond", 1, 36, 1, 1
  ai\placer "carre", 2, 12, 1, 5
  helpers.assertTrue attendu(ai, 1, 1)["1,5"], "assaut non détecté"
  sans_bruit -> compare ai, "assaut"

  -- Puissance : 3 prend 81 par atteinte régulière (3^4=81). -.md:201-211
  ai = Ai.vide!
  ai\placer "rond", 1, 3, 1, 1
  ai\placer "carre", 2, 81, 2, 2
  helpers.assertTrue attendu(ai, 1, 1)["2,2"], "puissance non détectée"
  sans_bruit -> compare ai, "puissance"

  -- Pyramide victime capturée par un étage : rond 16 vs pyramide blanche (BR16).
  ai = Ai.vide!
  ai\placer "rond", 1, 16, 1, 1
  ai\placer_pyramide 2, 2, 2, {{forme: "rond", valeur: 16}, {forme: "triangle", valeur: 25}, {forme: "carre", valeur: 64}}
  helpers.assertTrue attendu(ai, 1, 1)["2,2"], "capture d'une pyramide par un étage non détectée"
  sans_bruit -> compare ai, "pyramide victime"

push helpers.runTest "victoire : capture de la pyramide adverse", ->
  ai = Ai.vide!
  ai\placer_pyramide 2, 5, 5, {{forme: "rond", valeur: 16}, {forme: "triangle", valeur: 25},
                               {forme: "triangle", valeur: 36}, {forme: "carre", valeur: 49}, {forme: "carre", valeur: 64}}
  ai\placer_pyramide 1, 8, 16, {{forme: "rond", valeur: 1}, {forme: "carre", valeur: 36}}
  ai\placer "rond", 1, 16, 3, 3
  ai.trait = 1

  helpers.assertFalse ai\fin!, "partie non terminée au départ"

  cible = nil
  for c in *ai\coups!
    if c.depart[1] == 3 and c.depart[2] == 3 and c.arrivee[1] == 4 and c.arrivee[2] == 4
      cible = c
  helpers.assertTrue cible, "coup (3,3)->(4,4) absent"
  helpers.assertTrue #cible.victimes > 0, "la pyramide blanche doit être capturable"
  ai\jouer cible
  helpers.assertFalse ai.c[5][5], "pyramide blanche non retirée"
  helpers.assertEqual ai\fin!, -Recherche.MAT, "la victoire noire doit valoir -MAT pour les blancs au trait"

-- La position initiale complète ne permet PAS de comparer la force :
--   * la disposition du plugin donne aux Noirs 341 points de matériel de plus
--     qu'aux Blancs (hors pyramides), donc un départage matériel favorise
--     toujours les Noirs ;
--   * la pyramide noire contient l'étage NR1 (valeur 1, rithmomachia.moon:15),
--     ce qui la rend capturable à distance par l'assaut (d * min == max,
--     l.665-668) ou la puissance (l.670-673) : sur la position complète les
--     Blancs gagnent en 2 coups quel que soit le niveau.
-- Mesuré : position complète niveau 5 vs 1 -> 3/6 (les Blancs gagnent
-- toujours) ; position complète sans pyramides -> les Noirs gagnent par
-- matériel quels que soient les niveaux. On teste donc l'adaptateur sur une
-- position SYNÉTRIQUE (miroir y -> 17-y), où seule la force de recherche
-- départage.
position_symetrique = ->
  ai = Ai.vide!
  specs = {
    {2, 16, "rond", 2}, {4, 16, "rond", 4}, {6, 16, "rond", 8}
    {3, 15, "triangle", 9}, {5, 15, "triangle", 16}
    {4, 14, "carre", 25}, {6, 14, "carre", 36}
  }
  for s in *specs
    x, y, f, v = s[1], s[2], s[3], s[4]
    ai\placer f, 1, v, x, y
    ai\placer f, 2, v, x, 17 - y
  ai\recalculer_hachage!
  ai

push helpers.runTest "force : le niveau 5 bat le niveau 1 (position symétrique)", ->
  math.randomseed 999
  total = 6
  gagnes = 0
  for partie = 1, total
    fort_noir = partie % 2 == 1
    couleur_fort = fort_noir and 1 or 2
    ai = position_symetrique!
    ai.trait = if partie <= 3 then 1 else 2
    gagnant = 0
    for ply = 1, 35
      f = ai\fin!
      if f
        gagnant = f > 0 and ai.trait or 3 - ai.trait
        break
      est_fort = (ai.trait == 1) == fort_noir
      opts = est_fort and {niveau: 5, temps: 120} or {niveau: 1}
      c = Recherche.meilleur_coup ai, opts
      unless c
        gagnant = 3 - ai.trait
        break
      ai\jouer c
    if gagnant == 0
      m = 0
      for y = 1, ai.rows
        for x = 1, ai.cols
          p = ai.c[y][x]
          if p
            v = valeur_piece p
            m += (p.couleur == 1 and v or -v)
      gagnant = m > 0 and 1 or (m < 0 and 2 or 0)
    gagnes += 1 if gagnant == couleur_fort
  helpers.assertTrue gagnes >= 4, "le niveau 5 n'a gagné que #{gagnes}/#{total}"

os.exit 1 if not helpers.report results
print "All tests passed"

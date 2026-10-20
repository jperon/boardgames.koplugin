-- Tests du module pur d'interface victoires_ui.moon (sans KOReader).
helpers = require "test.helpers"
V = require "victoires_ui"
Ai = require "ai_rithmomachia"

results = {}
push = (v) -> results[#results + 1] = v

B, N = Ai.BLANC, Ai.NOIR

-- ===================== §5 config de victoires =====================

push helpers.runTest "config : aucune condition refusée", ->
  ok, msg = V.valider {}
  helpers.assertFalse ok, "une sélection vide doit être refusée"
  helpers.assertTrue type(msg) == "string" and #msg > 0, "message attendu"

push helpers.runTest "config : défauts appliqués et config construite", ->
  ok, cfg = V.valider {bonis: {}, corpere: nil}
  helpers.assertTrue ok, "bonis seul doit être valide"
  helpers.assertEqual cfg.bonis.seuil, 100, "seuil par défaut de bonis"
  helpers.assertTrue cfg.corpere == nil, "aucune clé parasite"

push helpers.runTest "config : paramètre numérique invalide refusé", ->
  ok = V.valider {bonis: {seuil: 0}}
  helpers.assertFalse ok, "seuil 0 doit être refusé"
  ok2 = V.valider {bonis: {seuil: 1.5}}
  helpers.assertFalse ok2, "seuil non entier refusé"
  ok3 = V.valider {corpore: {bidule: 3}}
  helpers.assertFalse ok3, "paramètre inconnu refusé"

push helpers.runTest "config : géométrie non booléenne refusée", ->
  ok = V.valider {magna: {geometrie: "oui"}}
  helpers.assertFalse ok, "geometrie non booléenne refusée"

push helpers.runTest "config : plusieurs conditions valides", ->
  cfg = V.construire {corpore: {seuil: 3}, magna: {geometrie: false}}
  helpers.assertEqual cfg.corpore.seuil, 3
  helpers.assertEqual cfg.magna.geometrie, false

push helpers.runTest "config : aller-retour sélection <-> config", ->
  cfg = V.construire {lite: {seuil: 150, chiffres: 4}, pyramide: {}}
  sel = V.selection_depuis_config cfg
  helpers.assertEqual V.compter(sel), 2, "deux conditions"
  helpers.assertEqual sel.pyramide.seuil, nil, "pyramide sans paramètre"

push helpers.runTest "config : décrire mentionne libellés et paramètres", ->
  lignes = V.decrire {bonis: {seuil: 100}, magna: {geometrie: false}}
  txt = table.concat lignes, "|"
  helpers.assertTrue txt\find("bonis", 1, true), "libellé bonis attendu"
  helpers.assertTrue txt\find("Seuil 100", 1, true), "seuil attendu"
  helpers.assertTrue txt\find("sans géométrie", 1, true), "géométrie attendue"

push helpers.runTest "config : défaut = bonis 100", ->
  d = V.defaut!
  helpers.assertEqual d.bonis.seuil, 100

-- ===================== interaction plateau =====================

push helpers.runTest "tap : conversion écran -> case et hors plateau", ->
  c = V.case_depuis_tap 25, 25, 50
  helpers.assertEqual "#{c[1]},#{c[2]}", "1,1", "première case"
  c2 = V.case_depuis_tap 125, 25, 50
  helpers.assertEqual "#{c2[1]},#{c2[2]}", "3,1", "troisième colonne"
  helpers.assertTrue V.case_depuis_tap(25, 25, 0) == nil, "u nul -> nil"
  helpers.assertTrue V.case_depuis_tap(8 * 50 + 10, 25, 50) == nil, "hors largeur -> nil"

push helpers.runTest "destinations : cases et drapeau capture", ->
  ai = Ai.vide!
  ai\placer "rond", B, 5, 4, 4
  ai.trait = B
  dests = V.destinations ai, 4, 4
  helpers.assertEqual #dests, 4, "un rond isolé a 4 destinations"
  for d in *dests
    helpers.assertFalse d.capture, "aucune capture ici"

-- Captures FACULTATIVES (référence §2 : « n'importe quel sous-ensemble des
-- victimes légales, y compris aucune ») : la case d'arrivée (4,4) porte
-- désormais DEUX coups, la rencontre et le mouvement sans victime. `capture`
-- signale la POSSIBILITÉ de capturer, et `conseil_destination` rend un choix
-- (ne rien capturer / capturer) au lieu d'un coup unique.
push helpers.runTest "destinations : capture signalée (et coup sans victime toujours offert)", ->
  ai = Ai.vide!
  ai\placer "rond", B, 5, 3, 3
  ai\placer "rond", N, 5, 5, 5
  ai.trait = B
  dests = V.destinations ai, 3, 3
  cible = nil
  for d in *dests
    cible = d if d.x == 4 and d.y == 4
  helpers.assertTrue cible, "destination (4,4) attendue"
  helpers.assertTrue cible.capture, "la rencontre doit être signalée comme capture"
  helpers.assertTrue cible.sans_capture, "le coup sans victime existe toujours"
  res = V.conseil_destination dests, 4, 4
  helpers.assertTrue res and res.choix, "capture possible -> choix proposé"
  helpers.assertEqual #res.choix, 2, "capturer, ou ne rien capturer"
  avec = [c for c in *res.choix when #c.victimes > 0]
  sans = [c for c in *res.choix when #c.victimes == 0]
  helpers.assertEqual #avec, 1, "un coup avec victime"
  helpers.assertEqual #sans, 1, "un coup sans victime"
  helpers.assertEqual res.choix[1], sans[1], "le coup sans victime est proposé en premier"

-- Une pyramide victime donne une lecture par case de victime (en bloc + un
-- étage), PLUS — captures facultatives — le mouvement sans victime : trois
-- options pour la même case d'arrivée, la paix d'abord.
push helpers.runTest "destination ambiguë : pyramide victime (bloc, étage, sans victime)", ->
  ai = Ai.vide!
  ai\placer_pyramide B, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = B
  dests = V.destinations ai, 3, 3
  res = V.conseil_destination dests, 4, 4
  helpers.assertTrue res and res.choix, "plusieurs lectures doivent exiger un choix"
  helpers.assertEqual #res.choix, 3, "sans victime, bloc et étage"
  lectures = [c for c in *res.choix when #c.victimes > 0]
  helpers.assertEqual #lectures, 2, "bloc et étage"
  helpers.assertEqual res.choix[1], ([c for c in *res.choix when #c.victimes == 0])[1],
    "le coup sans victime est proposé en premier"

push helpers.runTest "destination inconnue : conseil nil", ->
  ai = Ai.vide!
  ai\placer "rond", B, 5, 4, 4
  ai.trait = B
  dests = V.destinations ai, 4, 4
  helpers.assertTrue V.conseil_destination(dests, 1, 1) == nil, "case sans coup"

push helpers.runTest "réintroduction : destinations par pièce de réserve", ->
  ai = Ai.vide!
  ai\donner_reserve B, "rond", 5
  ai.trait = B
  map = V.retours_par_piece ai
  n = 0
  for _ in pairs map
    n += 1
  helpers.assertEqual n, 1, "une pièce de réserve"
  for entry, lst in pairs map
    helpers.assertTrue #lst > 0, "des destinations de retour"
    for d in *lst
      helpers.assertTrue d.y <= 8, "retour blanc dans sa moitié"

push helpers.runTest "état : trait, réserves, config ; et fin de partie", ->
  ai = Ai.vide!
  ai\placer "rond", B, 5, 3, 3
  ai\placer "rond", N, 5, 5, 5
  ai.trait = B
  ai.victoires = {bonis: {seuil: 5}}
  txt = V.texte_etat ai, victoires: ai.victoires
  helpers.assertTrue txt\find("Trait aux Blancs", 1, true), "trait attendu"
  helpers.assertTrue txt\find("bonis", 1, true), "config rappelée"
  -- Captures facultatives : plusieurs coups mènent à (4,4), dont le coup SANS
  -- victime (qui ne remplit pas « bonis »). La victoire ne doit être constatée
  -- qu'après la CAPTURE : on la choisit explicitement.
  c = nil
  for cand in *ai\coups!
    if cand.type == "mouvement" and cand.depart[1] == 3 and cand.depart[2] == 3 and
       cand.arrivee[1] == 4 and cand.arrivee[2] == 4 and #cand.victimes > 0
      c = cand
  helpers.assertTrue c, "coup de capture vers (4,4) attendu"
  helpers.assertTrue ai\vainqueur! == nil, "pas encore de vainqueur avant le coup"
  ai\jouer c
  txt2 = V.texte_etat ai, victoires: ai.victoires
  helpers.assertTrue txt2\find("Victoire des Blancs", 1, true), "fin affichée"
  helpers.assertTrue txt2\find("bonis", 1, true), "raison affichée"

-- Défaut constaté à l'écran : la ligne d'état affichait « Réserve : table:
-- 0x… blanc(s), nil noir(s). » au lieu des nombres. compte_reserves renvoie
-- {blanc, noir}, et texte_etat doit indexer cette table (un piège classique de
-- Lua : `b, n = f()` n'éclate PAS une table rendue).
push helpers.runTest "état : réserve = nombres de pièces (jamais table/nil)", ->
  ai = Ai.vide!
  ai\donner_reserve B, "rond", 5
  ai\donner_reserve B, "carre", 9
  ai\donner_reserve N, "triangle", 16
  ai.trait = B
  ai.victoires = {bonis: {seuil: 100}}
  txt = V.texte_etat ai, victoires: ai.victoires
  helpers.assertTrue txt\find("Réserve : 2 blanc(s), 1 noir(s).", 1, true),
    "nombres attendus (obtenu : #{txt\match 'Réserve : [^\n]*'})"
  helpers.assertFalse txt\find("table:", 1, true), "aucune adresse de table"
  helpers.assertFalse txt\find("nil", 1, true), "aucun nil"

push helpers.runTest "étiquette pièce : forme et valeur", ->
  ai = Ai.vide!
  ai\placer "carre", B, 25, 4, 4
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 4}, {forme: "carre", valeur: 9}}
  helpers.assertEqual V.etiquette_piece(ai\piece(4, 4)), "C25"
  helpers.assertEqual V.etiquette_piece(ai\piece(5, 5)), "P{R4+C9}"

os.exit 1 if not helpers.report results
print "All tests passed"

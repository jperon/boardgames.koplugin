-- test/test_nulles_historique.moon
-- bg_nulles_historique : verdict de nulle (matériel, triple répétition,
-- cinquante coups) calculé en rejouant un journal UCI sur un moteur de
-- travail, de façon incrémentale. Toutes les positions sont jouées coup par
-- coup depuis la position de départ.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
package.loaded["dump"] = {}
Pgn = require "bg_pgn"
{:Historique} = require "bg_nulles_historique"

results = {}
push = (v) -> results[#results + 1] = v

-- Aller-retour de cavaliers : g1f3 g8f6 f3g1 f6g8. Après 4 demi-coups on
-- retrouve la position de départ (2e occurrence), après 8 : 3e occurrence.
aller_retour = {"g1f3", "g8f6", "f3g1", "f6g8"}

repeter = (motif, n) ->
  coups = {}
  for _ = 1, n
    for c in *motif
      coups[#coups + 1] = c
  coups

prefixe = (coups, n) -> [coups[i] for i = 1, n]

push helpers.runTest "triple répétition : 8 demi-coups d'aller-retour de cavaliers", ->
  coups = repeter aller_retour, 2
  h = Historique.nouveau!
  helpers.assertEqual Historique.verdict(h, prefixe(coups, 6)), nil, "2 occurrences : pas de nulle"
  helpers.assertEqual Historique.verdict(h, coups), "triple", "3e occurrence au 8e demi-coup"

push helpers.runTest "droits de roque différents : même placement, pas une répétition", ->
  -- g1f3 g8f6 h1g1 h8g8 g1h1 g8h8 f3g1 f6g8 : placement initial, mais les
  -- deux tours de l'aile roi ont bougé (droit de petit roque perdu).
  motif = {"g1f3", "g8f6", "h1g1", "h8g8", "g1h1", "g8h8", "f3g1", "f6g8"}
  coups = repeter motif, 3
  h = Historique.nouveau!
  -- Après 16 demi-coups : la position (sans droits) a 2 occurrences, le
  -- départ (avec droits) une seule : pas de nulle.
  helpers.assertEqual Historique.verdict(h, prefixe(coups, 16)), nil, "2 occurrences seulement"
  helpers.assertEqual Historique.verdict(h, coups), "triple", "3e occurrence de la position sans droits (24e demi-coup)"
  -- Le départ (avec droits) ne compte que pour 1 : si les droits étaient
  -- ignorés, le triple aurait déjà été annoncé au 16e demi-coup.

push helpers.runTest "incrémental : même résultat qu'un calcul neuf, annulation", ->
  coups = repeter aller_retour, 2
  h = Historique.nouveau!
  helpers.assertEqual Historique.verdict(h, prefixe(coups, 4)), nil, "préfixe"
  helpers.assertEqual Historique.verdict(h, coups), "triple", "prolongé"
  neuf = Historique.nouveau!
  helpers.assertEqual Historique.verdict(neuf, coups), "triple", "calcul neuf identique"
  helpers.assertEqual Historique.verdict(h, prefixe(coups, 6)), nil, "journal raccourci (annulation) : plus de nulle"
  helpers.assertEqual Historique.verdict(h, coups), "triple", "rejoué à nouveau"
  autre = {"e2e4", "e7e5"}
  helpers.assertEqual Historique.verdict(h, autre), nil, "autre partie : repart de zéro"

push helpers.runTest "coup illégal dans le journal : nil sans lever d'erreur", ->
  h = Historique.nouveau!
  helpers.assertEqual Historique.verdict(h, {"e2e5"}), nil, "coup illégal"
  helpers.assertEqual Historique.verdict(h, {"zz"}), nil, "coup invalide"

push helpers.runTest "matériel insuffisant : pièces du plateau (roi + cavalier contre roi)", ->
  m = Pgn.nouveau_moteur!
  m\commencer!
  -- Rangées affichées de la 8 (haut) à la 1 (bas).
  m\creer_plateau {
    "□□□□♚□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□♔□♘□"
  }
  helpers.assertTrue Historique.materiel_insuffisant(m), "K+N contre K"
  m\creer_plateau {
    "□□□□♚□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□♔♖□□"
  }
  helpers.assertFalse Historique.materiel_insuffisant(m), "K+T contre K"
  -- Fous de même couleur de case : c1 et f8 sont tous deux sombres (c1 : x=3,
  -- y=8 -> 11 impair ; f8 : x=6, y=1 -> 7 impair).
  m\creer_plateau {
    "□□□□♚♝□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□♗□♔□□□"
  }
  helpers.assertTrue Historique.materiel_insuffisant(m), "fous de même couleur de case"
  m\creer_plateau {
    "□□□□♚♝□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□♗□□♔□□□"
  }
  helpers.assertFalse Historique.materiel_insuffisant(m), "fous de couleurs de case opposées (b1 clair)"

push helpers.runTest "verdict « materiel » : le plateau du moteur de travail est examiné", ->
  h = Historique.nouveau!
  helpers.assertEqual Historique.verdict(h, {}), nil, "position de départ : pas de nulle"
  h.moteur\creer_plateau {
    "□□□□♚□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□♔□♘□"
  }
  helpers.assertEqual Historique.verdict(h, {}), "materiel", "K+N contre K"

-- Cinquante coups : partie générée (graine fixe) de coups légaux de pièces
-- non-pions, sans prise et sans triple répétition.
generer = (graine, plies) ->
  etat = graine
  alea = (n) ->
    etat = (etat * 1103515245 + 12345) % 2147483648
    (etat % n) + 1
  m = Pgn.nouveau_moteur!
  m\commencer!
  vus = {}
  coups = {}
  cle = -> m\afficher! .. "|" .. m.joueur
  vus[cle!] = 1
  for _ = 1, plies
    candidats = {}
    for uci in *Pgn.coups_legaux m
      depart = {uci\byte(1) - 96, 9 - tonumber(uci\sub 2, 2)}
      arrivee = {uci\byte(3) - 96, 9 - tonumber(uci\sub 4, 4)}
      piece = m.plateau[depart[2]][depart[1]]
      if piece and piece._let != "P" and not m.plateau[arrivee[2]][arrivee[1]] and #uci == 4
        candidats[#candidats + 1] = uci
    return nil if #candidats == 0
    uci = candidats[alea #candidats]
    ok = Pgn.appliquer m, uci
    return nil unless ok
    k = cle!
    vus[k] = (vus[k] or 0) + 1
    return nil if vus[k] >= 3
    coups[#coups + 1] = uci
  coups

push helpers.runTest "cinquante coups : 99 demi-coups non, 100 oui (partie générée)", ->
  coups = nil
  for graine = 1, 40
    coups = generer graine, 100
    break if coups
  helpers.assertTrue coups ~= nil, "une partie de 100 demi-coups sans prise, pion ni triple a été générée"
  helpers.assertEqual #coups, 100, "100 demi-coups"
  h = Historique.nouveau!
  helpers.assertEqual Historique.verdict(h, prefixe(coups, 99)), nil, "99 demi-coups"
  helpers.assertEqual Historique.verdict(h, coups), "cinquante", "100 demi-coups"

os.exit 1 if not helpers.report results
print "All tests passed"

-- Conversion des coups entre bg_echecs.moon (règles/UI) et la notation UCI.
-- Module pur : aucune dépendance à KOReader, testable sous LuaJIT.
--
-- Repère de bg_echecs.moon (voir Position dans bg_echecs.moon) :
--   * deux entiers {x, y} : x = 1..8 pour a..h, y = 1 pour la rangée 8
--     (côté noir) et y = 8 pour la rangée 1 (côté blanc) ; la notation d'une
--     Position est donc "#{char(x+96)}#{9-y}" (e2 = {5, 7}).
--   * l'historique est une liste de paires {coup_blanc, coup_noir}, chaque
--     coup étant écrit "#{_let}#{depart}[-x]#{arrivee}" (par ex. "Pe2-e4",
--     "Pe4xd5", "Re1-g1"). La pièce promue n'y figure pas.
--
-- Notation UCI : "e2e4", capture "e4d5" (la case de départ suit), roque
-- "e1g1" (petit) / "e1c1" (grand), prise en passant comme un coup normal
-- (case de destination vide), promotion suffixée "e7e8q/r/b/n".
--
-- Chess960 : l'option UCI_Chess960 du moteur impose le roque écrit « le roi
-- prend sa tour » (roi b1 + tour a1 -> "b1a1"), y compris quand le roi est
-- déjà sur sa case finale (roi g1 + tour h1 -> "g1h1"). `vers_uci_roque_960`
-- fait cette conversion sur l'état d'AVANT le coup ; les coups du moteur au
-- même format sont appliqués par `appliquer` (la case d'arrivée est alors une
-- tour du même camp, ce que `bg_echecs` reconnaît comme un roque).

import char from string
import insert from table

CoupsUci = {}

-- Lettre UCI d'une promotion d'après la lettre interne de bg_echecs.moon
-- (Pion "P", Dame "D", Tour "T", Fou "F", Cavalier "C").
CoupsUci.lettre_promotion = {
  D: "q"
  T: "r"
  F: "b"
  C: "n"
}

-- Case UCI "e2" -> {x, y} de bg_echecs.moon, ou nil si mal formée.
CoupsUci.case_depuis_uci = (case) ->
  return nil unless type(case) == "string" and #case == 2
  fichier = case\sub(1, 1)\lower!\byte! - 96
  rangee = tonumber case\sub(2, 2)
  return nil unless fichier >= 1 and fichier <= 8 and rangee and rangee >= 1 and rangee <= 8
  {fichier, 9 - rangee}

-- {x, y} de bg_echecs.moon (ou Position) -> case UCI, ou nil si hors plateau.
CoupsUci.uci_depuis_case = (pos) ->
  return nil unless type(pos) == "table"
  x, y = pos[1], pos[2]
  return nil unless x and y and x >= 1 and x <= 8 and y >= 1 and y <= 8
  "#{char x + 96}#{9 - y}"

-- Coup UCI à partir des cases de départ/arrivée de bg_echecs.moon.
-- `promotion` : nil, une lettre "q"|"r"|"b"|"n", ou une pièce (table avec
-- `_let`, par ex. jeu.Dame). Les cases acceptent les deux formes.
CoupsUci.vers_uci = (depart, arrivee, promotion) ->
  d = CoupsUci.uci_depuis_case depart
  a = CoupsUci.uci_depuis_case arrivee
  return nil unless d and a
  suffixe = ""
  if promotion
    if type(promotion) == "string"
      suffixe = promotion\lower!
    elseif promotion._let
      suffixe = CoupsUci.lettre_promotion[promotion._let] or "q"
  "#{d}#{a}#{suffixe}"

-- UCI d'un roque Chess960 (« roi prend sa tour ») si le coup de `piece` vers
-- `arrivee` est un roque, sinon nil. À appeler AVANT de jouer le coup : le
-- roi et la tour doivent encore être sur leurs cases de départ. La validité
-- est demandée aux règles du jeu (`verifier_coup` avec le drapeau roque), si
-- bien qu'un simple pas du roi vers g/c n'est jamais confondu avec un roque.
CoupsUci.vers_uci_roque_960 = (jeu, piece, arrivee) ->
  return nil unless jeu and jeu.chess960 and piece and piece.roi and piece.position
  ok, prise, roque = jeu\verifier_coup arrivee, piece, true, false, jeu.sans_verification
  return nil unless ok and type(roque) == "table" and roque._let == "T" and
    roque.couleur == piece.couleur and roque.position
  CoupsUci.vers_uci piece.position, roque.position

-- Un coup de l'historique de bg_echecs.moon ("Pe2-e4", "Pe4xd5", "Re1-g1",
-- "Pe7-e8") -> UCI. La pièce promue n'est pas inscrite dans l'historique :
-- une promotion est donc rendue avec la dame ("q") par défaut. En Chess960,
-- l'historique d'un roque note déjà « roi prend sa tour » (cf. `.deplacer`
-- dans bg_echecs), donc la conversion est la même qu'en classique.
CoupsUci.coup_historique_vers_uci = (coup) ->
  return nil unless type(coup) == "string"
  let, depart, arrivee = coup\match "^(%a)(%a%d)[%-x](%a%d)$"
  return nil unless let and depart and arrivee
  d = CoupsUci.case_depuis_uci depart
  a = CoupsUci.case_depuis_uci arrivee
  return nil unless d and a
  uci = "#{depart}#{arrivee}"
  uci ..= "q" if let\upper! == "P" and a[2] == 1
  uci

-- Historique complet (liste plate ou liste de paires) -> liste de coups UCI
-- depuis la position de départ, pour "position startpos moves ...".
CoupsUci.historique_vers_uci = (historique) ->
  liste = {}
  return liste unless type(historique) == "table"
  for entree in *historique
    if type(entree) == "table"
      for coup in *entree
        uci = CoupsUci.coup_historique_vers_uci coup
        insert liste, uci if uci
    else
      uci = CoupsUci.coup_historique_vers_uci entree
      insert liste, uci if uci
  liste

-- Classe de pièce de bg_echecs.moon correspondant à une lettre de promotion UCI.
CoupsUci.classe_promotion = (jeu, lettre) ->
  return nil unless type(lettre) == "string"
  classes = {q: jeu.Dame, r: jeu.Tour, b: jeu.Fou, n: jeu.Cavalier}
  classes[lettre\lower!]

-- Applique un coup UCI à une partie bg_echecs.moon par ses fonctions existantes
-- (toucher/choisir/deplacer pour la validation, promouvoir pour la finale).
-- Renvoie true, lettre_promotion en cas de succès ; nil, message sinon.
-- Ne plante jamais sur un coup illégal : c'est l'appelant qui journalise.
CoupsUci.appliquer = (jeu, uci) ->
  return nil, "coup UCI vide" unless type(uci) == "string" and #uci >= 4
  depart = CoupsUci.case_depuis_uci uci\sub(1, 2)
  arrivee = CoupsUci.case_depuis_uci uci\sub(3, 4)
  return nil, "coup UCI invalide : #{uci}" unless depart and arrivee
  case_depart = uci\sub(1, 2)
  return nil, "aucune pièce en #{case_depart}" unless jeu.plateau and jeu.plateau[depart[2]] and jeu.plateau[depart[2]][depart[1]]
  return nil, "pièce non sélectionnable en #{case_depart}" unless jeu\toucher depart
  return nil, "coup refusé par les règles : #{uci}" unless jeu\toucher arrivee
  if jeu.a_promouvoir
    lettre = uci\sub(5, 5)
    lettre = "q" if lettre == ""
    classe = CoupsUci.classe_promotion jeu, lettre
    return nil, "promotion inconnue : #{lettre}" unless classe
    jeu.a_promouvoir\promouvoir classe
    jeu.a_promouvoir = nil
    return true, lettre
  true, nil

-- Orientation du plateau (vue du joueur blanc ou du joueur noir).
-- Les coordonnées écran sont des indices de case 1..8 : colonne de gauche à
-- droite, rangée de haut en bas. En vue blanche elles coïncident avec le
-- repère de jeu ; en vue noire elles sont retournées (180°).
CoupsUci.ecran_vers_jeu = (colonne, rangee, retourne) ->
  return nil unless colonne and rangee
  if retourne
    {9 - colonne, 9 - rangee}
  else
    {colonne, rangee}

CoupsUci.jeu_vers_ecran = (pos, retourne) ->
  return nil unless type(pos) == "table" and pos[1] and pos[2]
  x, y = pos[1], pos[2]
  if retourne
    {9 - x, 9 - y}
  else
    {x, y}

CoupsUci

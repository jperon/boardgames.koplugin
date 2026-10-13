-- test/test_chess_enpassant.moon
-- Echecs : PRISE EN PASSANT — la regle de COLONNE.
--
-- DEFAUT MESURE (bg_echecs.moon, `.verifier_coup`) : la cible en passant etait
-- designee des que l'ecart de RANGEE valait 1, SANS verifier la COLONNE. Un
-- pion blanc en d5 « prenait en passant » un pion noir en a5 (fraichement
-- arrive par a7-a5) en jouant simplement d5-c6 : le coup illegal etait accepte
-- et un pion eloigne de deux colonnes disparaissait de l'echiquier.
--
-- REGLE EXACTE : la prise en passant n'est valide que si
--   * la case d'arrivee est sur la MEME COLONNE que le pion a prendre
--     (c'est la case « derriere » lui) ;
--   * le pion qui prend est sur la MEME RANGEE que ce pion ;
--   * les deux pions sont ADJACENTS en colonne (ecart de 1).
-- L'ecart de rangee (la case d'arrivee est une rangee plus loin, dans le sens
-- de marche du pion qui prend) est deja couvert par le `== 1` existant.
--
-- Toutes les positions sont REELLEMENT jouees, coup par coup, en notation UCI,
-- par `CoupsUci.appliquer` (qui passe par `jeu\toucher`) : aucune table d'etat
-- fabriquee a la main.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
import concat from table

-- `dump` fonctionnel (faux_koreader le remplace par une chaine vide, ce qui
-- empeche de tester la persistance de la partie).
serialiser = (v) ->
  t = type v
  if t == "table"
    parties = {}
    for k, val in pairs v
      unless type(val) == "function"
        cle = type(k) == "number" and "[#{k}]" or "[\"#{k}\"]"
        parties[#parties+1] = "#{cle} = #{serialiser val},"
    "{" .. concat(parties, "") .. "}"
  elseif t == "string"
    string.format "%q", v
  else
    tostring v
package.loaded["dump"] = serialiser

-- Doubles necessaires a l'instanciation des modules d'interface.
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY_B: 0xBBBBBB
  COLOR_GRAY_D: 0xDDDDDD
  COLOR_GRAY: 0x888888
  new: (l, h) -> {
    fill: (->)
    getWidth: -> (l or 0)
    getHeight: -> (h or 0)
    paintCircle: (->)
    paintRect: (->)
    setRotation: (->)
  }
}

-- Reglages injectes (pas de LuaSettings en test pur).
store = {}
R = (require "bg_ouverture").Reglages
R.data_dir = "./tests/tmp"
R.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"
os.remove "./tests/tmp/chess.sav"
os.remove "./tests/tmp/chess_chrono1.sav"
os.remove "./tests/tmp/chess_chrono2.sav"
os.remove "./tests/tmp/chess_machine.sav"

-- Moteur UCI absent par defaut ; AdversaireUci double.
package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
faux_adv = {}
faux_adv.demarrer = -> nil
package.loaded["adversaire_uci"] = {nouveau: -> faux_adv}

ChessModule = require "board_games_chess"
def = ChessModule.def
jeu = require "bg_echecs"
CoupsUci = require "coups_uci"

results = {}
push = (v) -> results[#results + 1] = v

nouvelle = -> def.nouvelle_partie_humaine {machine: false, joueur: 1, niveau: 5}

-- Lettre de la piece sur une case notee (« e5 »), ou nil si elle est vide.
piece_en = (notation) ->
  fichier = notation\sub(1, 1)\byte! % 32
  rangee = tonumber notation\sub(2, 2)
  p = jeu.plateau[9 - rangee] and jeu.plateau[9 - rangee][fichier]
  (p and p._let) or nil

-- Position (x, y) d'une case notee (« e5 » -> {5, 4}, y = 9 - rangee).
case = (notation) ->
  fichier = notation\sub(1, 1)\byte! % 32
  rangee = tonumber notation\sub(2, 2)
  {fichier, 9 - rangee}

-- Joue un coup UCI, et echoue si le moteur le refuse.
jouer = (uci) ->
  ok, err = CoupsUci.appliquer jeu, uci
  helpers.assertTrue ok, "coup #{uci} refusé : #{err}"

-- Le coup doit etre REFUSE : `CoupsUci.appliquer` rend nil + message.
refuser = (uci, pourquoi) ->
  ok, err = CoupsUci.appliquer jeu, uci
  helpers.assertFalse ok, "#{pourquoi} : #{uci} doit être refusé (rendu : #{err})"

-- Coups pseudo-legaux d'une piece, en UCI, sans modifier l'etat
-- (`verifier_coup` est une lecture). Sert a prouver qu'un coup illegal n'est
-- meme PAS propose par le moteur.
coups_de = (p) ->
  liste = {}
  d = CoupsUci.uci_depuis_case p.position
  return liste unless d
  for x = 1, 8
    for y = 1, 8
      if jeu\verifier_coup {x, y}, p, false, false, jeu.sans_verification
        liste[#liste+1] = "#{d}#{CoupsUci.uci_depuis_case {x, y}}"
  liste

contient = (liste, uci) ->
  for c in *liste
    return true if c == uci
  false

-- --------------------------------------------------------------------------
-- (1) Prise en passant LEGALE : elle reste possible, et le pion pris part
-- --------------------------------------------------------------------------
-- Repere : colonne x = 1..8 pour a..h, rangee y = 1..8 avec y = 9 - rangee
-- (e5 = {5, 4}, d6 = {4, 3}, d5 = {4, 4}).
--   e2e4  pion blanc e2 {5,7} -> e4 {5,5}   (double pas, cible ep temporaire)
--   a7a6  pion noir a7 {1,2} -> a6 {1,3}    (un seul pas : cible ep oubliee)
--   e4e5  pion blanc e4 {5,5} -> e5 {5,4}   (5e rangee, y = 4)
--   d7d5  pion noir d7 {4,2} -> d5 {4,4}    (double pas : cible en passant)
--   e5d6  pion blanc e5 {5,4} -> d6 {4,3}   : d6 {4,3} est sur la MEME COLONNE
--         que d5 {4,4}, e5 est sur la MEME RANGEE que d5, colonnes 4 et 5
--         adjacentes -> prise en passant LEGALE, le pion d5 disparait.
push helpers.runTest "prise en passant legale e5d6 : le pion d5 est pris", ->
  nouvelle!
  for c in *{"e2e4", "a7a6", "e4e5", "d7d5"}
    jouer c
  helpers.assertEqual tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "d5", "le pion noir d5 est la cible en passant"
  helpers.assertEqual piece_en("e5"), "P", "pion blanc en e5 avant la prise"
  helpers.assertFalse piece_en("d6"), "case d6 vide avant la prise"
  jouer "e5d6"
  helpers.assertEqual piece_en("d6"), "P", "le pion blanc est sur d6"
  helpers.assertFalse piece_en("d5"), "le pion noir d5 est retire"
  helpers.assertFalse piece_en("e5"), "case e5 liberee"
  helpers.assertEqual jeu.joueur, 2, "aux noirs de jouer apres la prise"

push helpers.runTest "prise en passant : le coup figure bien parmi les coups legaux", ->
  nouvelle!
  for c in *{"e2e4", "a7a6", "e4e5", "d7d5"}
    jouer c
  pion = jeu.plateau[case("e5")[2]][case("e5")[1]]
  helpers.assertEqual pion._let, "P", "pion blanc en e5"
  helpers.assertTrue contient(coups_de(pion), "e5d6"), "e5d6 est légal : #{concat coups_de(pion), ' '}"

-- --------------------------------------------------------------------------
-- (2) Cas ILLEGAL : la cible est sur une AUTRE COLONNE (le defaut mesure)
-- --------------------------------------------------------------------------
--   e2e4  pion blanc e2 {5,7} -> e4 {5,5}
--   a7a6  pion noir a7 {1,2} -> a6 {1,3}   (un seul pas : pas de cible)
--   e4e5  pion blanc e4 {5,5} -> e5 {5,4}   (5e rangee, y = 4 : verifie)
--   h7h5  pion noir h7 {8,2} -> h5 {8,4}    (double pas : cible en h5 {8,4})
--   e5f6  pion blanc e5 {5,4} -> f6 {6,3}   : f6 {6,3} est bien un « saut »
--         de rangee 1 par rapport a h5 {8,4} (Mouvement(h5, f6, blanc)[2] == 1,
--         la condition buguee), mais f6 n'est PAS sur la colonne h : ILLEGAL.
--         Le moteur retirait le pion h5 en jouant ce coup.
push helpers.runTest "prise en passant illegale e5f6 : cible en passant sur la colonne h", ->
  nouvelle!
  for c in *{"e2e4", "a7a6", "e4e5", "h7h5"}
    jouer c
  helpers.assertEqual tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "h5", "le pion noir h5 est la cible en passant"
  helpers.assertEqual piece_en("e5"), "P", "pion blanc en e5 (5e rangee)"
  helpers.assertEqual piece_en("h5"), "P", "pion noir en h5"
  refuser "e5f6", "f6 n'est pas sur la colonne de la cible (h)"
  helpers.assertEqual piece_en("h5"), "P", "le pion noir h5 est toujours la"
  helpers.assertEqual piece_en("e5"), "P", "le pion blanc n'a pas bouge"
  helpers.assertEqual piece_en("f6"), nil, "case f6 toujours vide"
  helpers.assertEqual tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "h5", "cible en passant inchangee"
  pion = jeu.plateau[case("e5")[2]][case("e5")[1]]
  helpers.assertFalse contient(coups_de(pion), "e5f6"), "e5f6 n'est même pas proposé : #{concat coups_de(pion), ' '}"

-- La position EXACTE du plantage signale depuis la liseuse : pion blanc en d5,
-- pion noir en a5 (double pas a7-a5), et d5-c6 joue.
--   d2d4  pion blanc d2 {4,7} -> d4 {4,5}
--   g8f6  cavalier noir g8 {7,1} -> f6 {6,3}   (les noirs attendent)
--   d4d5  pion blanc d4 {4,5} -> d5 {4,4}     (5e rangee, y = 4)
--   a7a5  pion noir a7 {1,2} -> a5 {1,4}      (double pas : cible en a5)
--   d5c6  pion blanc d5 {4,4} -> c6 {3,3}     : c6 {3,3} est sur la colonne c,
--         la cible sur la colonne a -> c6 n'est PAS derriere a5 : ILLEGAL.
push helpers.runTest "prise en passant illegale d5c6 : cible deux colonnes plus loin", ->
  nouvelle!
  for c in *{"d2d4", "g8f6", "d4d5", "a7a5"}
    jouer c
  helpers.assertEqual tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "a5", "le pion noir a5 est la cible en passant"
  helpers.assertEqual piece_en("d5"), "P", "pion blanc en d5 (5e rangee)"
  refuser "d5c6", "c6 n'est pas sur la colonne de la cible (a)"
  helpers.assertEqual piece_en("a5"), "P", "le pion noir a5 est toujours la"
  helpers.assertEqual piece_en("d5"), "P", "le pion blanc n'a pas bouge"
  helpers.assertEqual piece_en("c6"), nil, "case c6 toujours vide"

-- --------------------------------------------------------------------------
-- (3) La cible en passant est OUBLIEE des le coup suivant
-- --------------------------------------------------------------------------
--   e2e4  pion blanc e2 -> e4 {5,5}
--   a7a6  pion noir a7 -> a6 {1,3}   (un seul pas : pas de cible)
--   e4e5  pion blanc e4 -> e5 {5,4}
--   d7d5  pion noir d7 -> d5 {4,4}   (double pas : cible en d5)
--   g1f3  cavalier blanc : la cible en passant est OUBLIEE
--   b8c6  cavalier noir (les noirs jouent a leur tour)
--   e5d6  -> refusé : d6 {4,3} est vide et il n'y a plus de cible en passant
push helpers.runTest "prise en passant : oubliee apres un autre coup", ->
  nouvelle!
  for c in *{"e2e4", "a7a6", "e4e5", "d7d5"}
    jouer c
  helpers.assertTrue jeu.prise_en_passant ~= nil, "cible en passant disponible apres d7d5"
  jouer "g1f3"
  helpers.assertEqual jeu.prise_en_passant, nil, "cible en passant oubliee apres g1f3"
  jouer "b8c6"
  helpers.assertEqual jeu.prise_en_passant, nil, "cible en passant toujours oubliee"
  refuser "e5d6", "la cible en passant a ete oubliee"
  helpers.assertEqual piece_en("d5"), "P", "le pion noir d5 est toujours la"
  helpers.assertEqual piece_en("e5"), "P", "le pion blanc n'a pas bouge"

-- --------------------------------------------------------------------------
-- (4) Symetrie : un pion NOIR prend aussi en passant (aucune regression)
-- ---------------------------------------------------------------------------
--   g1f3  cavalier blanc {7,8} -> f3 {6,6}   (les blancs ouvrent)
--   a7a5  pion noir a7 {1,2} -> a5 {1,4}
--   a2a3  pion blanc a2 {1,7} -> a3 {1,6}    (les blancs attendent)
--   a5a4  pion noir a5 {1,4} -> a4 {1,5}     (4e rangee, y = 5)
--   b2b4  pion blanc b2 {2,7} -> b4 {2,5}    (double pas : cible en b4 {2,5})
--   a4b3  pion noir a4 {1,5} -> b3 {2,6}     : b3 {2,6} est sur la MEME COLONNE
--         que b4 {2,5}, a4 est sur la MEME RANGEE, colonnes adjacentes ->
--         prise en passant LEGALE pour les noirs, le pion b4 disparait.
push helpers.runTest "prise en passant noire a4b3 : le pion b4 est pris", ->
  nouvelle!
  for c in *{"g1f3", "a7a5", "a2a3", "a5a4", "b2b4"}
    jouer c
  helpers.assertEqual tostring(jeu.prise_en_passant and jeu.prise_en_passant.position), "b4", "le pion blanc b4 est la cible en passant"
  jouer "a4b3"
  helpers.assertEqual piece_en("b3"), "P", "le pion noir est sur b3"
  helpers.assertFalse piece_en("b4"), "le pion blanc b4 est retire"
  helpers.assertEqual jeu.joueur, 1, "aux blancs de jouer"

-- --------------------------------------------------------------------------
-- (5) Sans cible en passant, un pas diagonal vers une case vide reste refuse
-- --------------------------------------------------------------------------
push helpers.runTest "pas diagonal vers une case vide : refuse", ->
  nouvelle!
  for c in *{"e2e4", "a7a6", "e4e5"}
    jouer c
  helpers.assertEqual jeu.prise_en_passant, nil, "aucune cible en passant"
  refuser "e5d6", "d6 est vide et aucun pion ne vient de doubler"
  refuser "e5f6", "f6 est vide et aucun pion ne vient de doubler"
  helpers.assertEqual piece_en("e5"), "P", "le pion blanc n'a pas bouge"

os.exit 1 if not helpers.report results
print "All tests passed"

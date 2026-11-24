-- test/test_journal_rithmomachia.moon
-- Journal des coups, dernier coup et plateau retourne de la rithmomachie
-- (Lot 1, tache 7).
--
-- Le journal est une liste de CODAGES bruts (Notation) :
--   * mouvement  : "d1e3" ; avec prises : "d1e3xe4,f5" (victimes dans
--     l'ordre du moteur, `:2` pour le deuxieme etage d'une pyramide) ;
--   * reintroduction (retour) : "+e3=<cle de la piece de reserve>".
-- Les cases sont nommees depuis le camp des BLANCS, et la case basse-gauche
-- des Blancs — dans la vue des Blancs, c'est-a-dire le plateau RETOURNE de
-- 180 degres — vaut toujours « a1 ». Cette vue a pour colonne de gauche
-- x = COLS du moteur et pour rangee du bas y = 1 : d'ou, en notation,
-- colonne inversee (COLS + 1 - x) et rangee = y moteur (`depuis_haut`).
-- Moteur (8,1) = « a1 », (1,1) = « h1 », (8,16) = « a16 ».
helpers = require "test.helpers"
faux = require "test.faux_koreader"

import char, byte from string
import floor, random from math

-- Doubles supplementaires necessaires a bg_plateau et au dessin des sprites.
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->

U = 20
rayon_capture = floor(U / 4)

-- Faux Blitbuffer qui CONSIGNE les collages (blitFrom) : c'est par eux que le
-- dessin place les pieces a l'ecran. `demi` = demi-cote du tampon d'un sprite
-- (construire_sprite : cote = floor(2 * floor(u * 0.4)) + 4).
collages = {}
rectangles = {}
cercles = {}
BBfaux = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY_A: 0xAAAAAA
  COLOR_GRAY_E: 0xEEEEEE
  COLOR_GRAY_8: 0x888888
  new: (largeur, hauteur) ->
    {
      fill: (->)
      getWidth: -> (largeur or 0)
      getHeight: -> (hauteur or 0)
      paintCircle: (bb, x, y, r, c, p) -> cercles[#cercles + 1] = {x: x, y: y, r: r, c: c}
      paintRect: (bb, x, y, w, h, c) -> rectangles[#rectangles + 1] = {x: x, y: y, w: w, h: h, c: c}
      setRotation: (->)
      free: (->)
      rotatedCopy: (deg) => {getWidth: (=> @_l), getHeight: (=> @_h), _l: @getWidth!, _h: @getHeight!, free: (->), blitFrom: (->)}
      -- Appelee en methode : (dest, src, x, y). On enregistre le coin haut
      -- gauche du sprite ; son centre vaut coin + demi-cote du tampon.
      blitFrom: (dest, src, x, y) ->
        r = floor 0.4 * U
        collages[#collages + 1] = {x: x, y: y, demi: (floor(2 * r) + 4) / 2}
    }
}
package.loaded["ffi/blitbuffer"] = BBfaux

Rithmo = require "board_games_rithmomachia"
def = Rithmo.def
S = Rithmo.S
UI = Rithmo.UI
Plateau = Rithmo.Plateau
Moteur = require "ai_rithmomachia"
Notation = require "bg_notation"

B, N = Moteur.BLANC, Moteur.NOIR
COLS, ROWS = 8, 16

results = {}
push = (v) -> results[#results + 1] = v

-- Reglages : stockage en memoire (pas de LuaSettings en test pur).
Reglages = require("bg_ouverture").Reglages
store = {}
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"
SAV = "./tests/tmp/rithmomachia_partie.sav"

-- Partie sans fin prematuree (seuil de bonis enorme, nul tres loin) pour que
-- les tests d'integrite disposent d'un reservoir de coups.
partie_neuve = ->
  S.victoires_attente = nil
  S.victoires = {bonis: {seuil: 1000000}}
  S.nul_apres = 10000
  S.jeu = Moteur.nouveau {victoires: S.victoires, nul_apres: S.nul_apres}
  S.journal = {}
  S.coups_joues = 0
  S.sauvegarde_finie = false
  S.cfg_actuel = nil
  S.sprite_u = nil
  S.sprites = {}
  S.selection, S.dests, S.reserve_selection, S.message = nil, nil, nil, ""
  true

-- Un coup legal au hasard parmi TOUS les coups (mouvements + retours).
-- Acces au `def` par des fonctions simples : `def.coups!` s'ecrit `def.coups`
-- en MoonScript, que l'analyseur ambiguise des qu'un argument suit.
journal_coups = -> def.coups!
coups_joues = -> def.coups_joues!
rejouer = (l) -> def.rejouer l
dernier = -> def.noter_dernier!

coup_au_hasard = ->
  l = S.jeu\coups_complets!
  return nil if #l == 0
  l[floor(random! * #l) + 1]

-- Premier coup legal de la liste (ordre du moteur, donc deterministe).
premier_coup = (genre) ->
  for c in *S.jeu\coups_complets!
    return c if not genre or c.type == genre
  nil

-- Premier coup qui porte au moins une victime.
premier_coup_prise = ->
  for c in *S.jeu\coups_complets!
    return c if #c.victimes > 0
  nil

dessiner = (orien, aide) ->
  collages = {}
  rectangles = {}
  cercles = {}
  def.dessiner BBfaux.new(COLS * U, ROWS * U), U,
    {nuit: false, orientation: orien, u: U, aide: aide and true or false}
  true

-- ==========================================================================
-- 1) Codage des coups
-- ==========================================================================

push helpers.runTest "codage : mouvement simple = depart + arrivee", ->
  partie_neuve!
  c = premier_coup "mouvement"
  helpers.assertTrue c, "un mouvement legal existe au depart"
  attendu = "#{UI.case_nom c.depart[1], c.depart[2]}#{UI.case_nom c.arrivee[1], c.arrivee[2]}"
  helpers.assertEqual UI.codage_coup(c), attendu
  -- La rangee peut atteindre deux chiffres (plateau 8x16) : le codage est
  -- exactement la concatenation des deux noms de case, rien de plus.
  nom = UI.case_nom c.depart[1], c.depart[2]
  lettre, rang = nom\match "^(%a)(%d+)$"
  helpers.assertEqual lettre, char(96 + COLS + 1 - c.depart[1]), "colonne inversee"
  helpers.assertEqual tonumber(rang), c.depart[2], "rangee = y moteur"

-- Notation depuis le camp des BLANCS : la case basse-gauche de la vue des
-- Blancs (plateau retourne : colonne de gauche = x = COLS, rangee du bas =
-- y = 1) vaut « a1 ». Independent de l'affichage.
push helpers.runTest "notation : a1 = moteur (COLS,1), h1 = (1,1), a16 = (COLS,16)", ->
  helpers.assertEqual UI.case_nom(COLS, 1), "a1", "coin bas-gauche des Blancs"
  helpers.assertEqual UI.case_nom(1, 1), "h1", "colonne inversee"
  helpers.assertEqual UI.case_nom(COLS, ROWS), "a16", "rangée 16, colonne a"
  helpers.assertEqual UI.case_nom(1, ROWS), "h16", "rangée 16, colonne h"
  helpers.assertEqual UI.case_nom(COLS, 8), "a8", "derniere rangee du camp blanc"
  helpers.assertEqual UI.case_nom(1, 9), "h9", "premiere rangee du camp noir"
  -- La colonne « a » est toujours celle des Blancs a gauche, la rangee vaut y.
  for y = 1, ROWS
    helpers.assertEqual UI.case_nom(COLS, y), "a#{y}", "colonne a, rangee #{y}"
  -- Notation.case est une primitive « colonne = lettre, rangee = y » : c'est
  -- case_nom qui inverse la colonne. L'aller-retour se fait donc par case_nom.
  cx, cy = Notation.case "a1", COLS, ROWS, true
  helpers.assertEqual "#{cx},#{cy}", "1,1", "a1 = colonne 1, rangee 1"
  helpers.assertEqual UI.case_nom(cx, cy), "h1", "moteur (1,1) se nomme h1"
  -- Aller-retour sur tout le plateau.
  for y = 1, ROWS
    for x = 1, COLS
      nom = UI.case_nom x, y
      lx, ly = Notation.case nom, COLS, ROWS, true
      helpers.assertEqual "#{lx},#{ly}", "#{COLS + 1 - x},#{y}", "aller-retour #{nom}"

-- Prise : les victimes suivent l'arrivee, apres un « x », separees par des
-- virgules ; `:N` designe l'etage d'une pyramide capturee.
push helpers.runTest "codage : prise = arrivee + x + victimes, etages distincts", ->
  partie_neuve!
  S.jeu = Moteur.vide!
  -- Un rond noir 5 en (4,4) peut se poser en (5,5) et capter la pyramide
  -- blanche de (4,6) : en bloc (somme 10) ou etage par etage (5 et 5).
  S.jeu\placer "rond", N, 5, 4, 4
  S.jeu\placer_pyramide B, 4, 6, {{forme: "rond", valeur: 5}, {forme: "triangle", valeur: 5}}
  S.jeu\placer "rond", N, 2, 5, 7
  S.jeu.trait = N
  vus = {}
  for c in *S.jeu\coups_complets!
    vus[UI.codage_coup c] = true if #c.victimes > 0 and c.arrivee[1] == 5 and c.arrivee[2] == 5
  noms = [k for k in pairs vus]
  table.sort noms
  prefixe = "#{UI.case_nom 4, 4}#{UI.case_nom 5, 5}x"
  with_etage = 0
  for k in *noms
    helpers.assertTrue k\match("^" .. prefixe .. "%a%d"), "codage #{k} : prefixe puis victime en case"
    with_etage += 1 if k\find(":", 1, true)
  -- Bloc (somme 10, sans :N) et les deux etages (:1 et :2).
  helpers.assertEqual #noms, 3, "bloc + deux etages : trois coups distincts"
  helpers.assertEqual with_etage, 2, "les deux lectures par etage portent :1 et :2"

-- Reintroduction : "+<case>=<cle de la piece de reserve>".
push helpers.runTest "codage : reintroduction = +case=cle de reserve", ->
  partie_neuve!
  S.jeu = Moteur.vide!
  S.jeu\donner_reserve N, "rond", 5
  S.jeu\donner_reserve N, "carre", 5
  S.jeu.trait = N
  vus = {}
  for c in *S.jeu\coups_complets!
    vus[UI.codage_coup c] = true if c.type == "retour"
  noms = [k for k in pairs vus]
  table.sort noms
  -- Chaque piece peut revenir sur toutes les cases libres de sa moitie : les
  -- codages se distinguent par la CLE, jamais par le nombre d'entrees.
  cles = {}
  for k in *noms
    _, num, cle = k\match "^(%+)%a(%d+)=(.+)$"
    helpers.assertTrue num != "", "case de la piece reintroduite"
    cles[cle] = true
  liste_cles = [c for c in pairs cles]
  helpers.assertEqual #liste_cles, 2, "deux cles de reserve distinctes"
  for cle in *liste_cles
    helpers.assertTrue cle == "2R5" or cle == "2C5", "cle de reserve #{cle}"
  helpers.assertEqual #noms, 128, "deux pieces x 64 cases libres de la moitie noir"
  -- Deux retours de la meme piece sur deux cases differentes : distincts.
  S.jeu = Moteur.vide!
  S.jeu\donner_reserve N, "rond", 5
  S.jeu.trait = N
  vus = {}
  for c in *S.jeu\coups_complets!
    vus[UI.codage_coup c] = true if c.type == "retour"
  helpers.assertTrue #([k for k in pairs vus]) > 1, "les cases de retour font partie du codage"


-- ==========================================================================
-- 2) Enregistrement dans le journal
-- ==========================================================================

push helpers.runTest "journal : deux coups -> deux entrees de cinq caracteres", ->
  partie_neuve!
  for i = 1, 2
    UI.jouer_coup premier_coup "mouvement"
  helpers.assertEqual #journal_coups!, 2, "deux coups journalises"
  helpers.assertEqual coups_joues!, 2, "le compteur de coups avance aussi"
  for k in *journal_coups!
    helpers.assertTrue k\match("^%a%d+%a%d+$"), "codage de mouvement : deux cases, rien de plus (#{k})"

push helpers.runTest "journal : noter_dernier nomme le camp et le coup", ->
  partie_neuve!
  c1 = premier_coup "mouvement"
  UI.jouer_coup c1
  helpers.assertEqual dernier!, "Dernier coup : noirs #{UI.codage_coup c1}"
  c2 = premier_coup "mouvement"
  UI.jouer_coup c2
  helpers.assertEqual dernier!, "Dernier coup : blancs #{UI.codage_coup c2}"
  -- Trois coups : on a bien le dernier (les Noirs commencent).
  c3 = premier_coup "mouvement"
  UI.jouer_coup c3
  helpers.assertEqual dernier!, "Dernier coup : noirs #{UI.codage_coup c3}"

push helpers.runTest "journal : vide -> noter_dernier renvoie nil", ->
  partie_neuve!
  helpers.assertEqual #journal_coups!, 0, "aucun coup"
  helpers.assertEqual dernier!, nil, "pas de ligne de dernier coup"

push helpers.runTest "journal : coup machine et reintroduction journalises", ->
  partie_neuve!
  S.jeu = Moteur.vide!
  S.jeu\placer "rond", N, 5, 3, 3
  S.jeu\donner_reserve B, "carre", 5
  S.jeu.trait = N
  -- Coup machine : les Noirs deplacent leur rond.
  m = premier_coup "mouvement"
  def.appliquer_coup_machine m, nil
  helpers.assertEqual #journal_coups!, 1, "le coup machine est journalise"
  helpers.assertEqual dernier!, "Dernier coup : noirs #{UI.codage_coup m}"
  helpers.assertEqual S.jeu.trait, B, "c'est aux Blancs"
  -- Reintroduction humaine : le carre blanc de la reserve revient sur sa
  -- moitie (coup du journal a part entiere).
  entry = S.jeu.reserve[B][1]
  S.reserve_selection = entry
  r = nil
  for c in *S.jeu\coups_complets!
    if c.type == "retour" and c.choix.entry == entry
      r = c
      break
  helpers.assertTrue UI.tenter_retour r.arrivee[1], r.arrivee[2], "reintroduction acceptee"
  helpers.assertEqual #journal_coups!, 2, "la reintroduction est un coup a part entiere"
  helpers.assertTrue journal_coups![2]\match("^%+"), "codage de reintroduction"

-- ==========================================================================
-- 3) Codage injectif (revue ciblee) : deux coups legaux distincts d'une meme
--    position ne peuvent pas porter le meme codage.
-- ==========================================================================

push helpers.runTest "codage injectif : 200 positions, aucun codage repete", ->
  partie_neuve!
  random 20261013
  positions = 0
  while positions < 200
    l = S.jeu\coups_complets!
    vus = {}
    for c in *l
      k = UI.codage_coup c
      error "codage non injectif (#{k}) sur un coup #{c.type}" if vus[k]
      vus[k] = true
    positions += 1
    break if #l == 0 or S.jeu\vainqueur! ~= nil
    def.appliquer_coup_machine l[floor(random! * #l) + 1], nil
  helpers.assertTrue positions >= 200, "200 positions parcourues (#{positions})"

-- ==========================================================================
-- 4) Rejouer !
-- ==========================================================================

-- Joue n coups « machine contre machine » via le `def` (donc journalises).
jouer_partie = (n) ->
  for i = 1, n
    break if S.jeu\vainqueur! ~= nil
    c = coup_au_hasard!
    break unless c
    def.appliquer_coup_machine c, nil
  S.jeu\exporter!

push helpers.runTest "rejouer : 80 coups machine contre machine = meme position", ->
  partie_neuve!
  random 424242
  jouer_partie 80
  journal = journal_coups!
  helpers.assertTrue #journal >= 20, "partie suffisante (#{#journal} coups)"
  attendu = S.jeu\exporter!
  helpers.assertTrue rejouer journal, "rejouer accepte la partie"
  helpers.assertEqual S.jeu\exporter!, attendu, "position identique"
  helpers.assertEqual #journal_coups!, #journal, "journal identique"
  for i, k in ipairs journal
    helpers.assertEqual journal_coups![i], k, "coup #{i} dans le meme ordre"

push helpers.runTest "rejouer : partie avec prise ET reintroduction = meme position", ->
  partie_neuve!
  -- On joue depuis la position INITIALE (seule position que rejouer! sait
  -- retrouver) en preferant les prises, jusqu'a ce qu'une reintroduction soit
  -- possible ; elle est alors jouee par le canal du jeu.
  random 987654
  -- Le journal doit contenir une PRISE (victimes listees dans le coup ; les
  -- captures par encerclement §2.6 ne sont pas dans le coup) et une
  -- REINTRODUCTION : on joue donc en preferant les coups a victimes, et on ne
  -- rejoue la reintroduction qu'une fois la prise faite.
  nb_coups = 0
  for tour = 1, 400
    l = S.jeu\coups_complets!
    break if #l == 0
    r = nil
    for c in *l
      if c.type == "retour"
        r = c
        break
    a_une_prise = false
    for k in *journal_coups!
      a_une_prise = true if k\find("x", 1, true)
    if r and a_une_prise
      S.reserve_selection = r.choix.entry
      helpers.assertTrue UI.tenter_retour r.arrivee[1], r.arrivee[2], "reintroduction acceptee"
      nb_coups += 1
      break
    prises = [c for c in *l when #c.victimes > 0]
    if #prises > 0
      def.appliquer_coup_machine prises[floor(random! * #prises) + 1], nil
    else
      def.appliquer_coup_machine l[floor(random! * #l) + 1], nil
    nb_coups += 1
  journal = journal_coups!
  helpers.assertTrue #journal >= 3, "partie suffisante (#{nb_coups} coups)"
  -- La partie contient bien une prise et une reintroduction.
  a_une_prise = false
  a_un_retour = false
  for k in *journal
    a_une_prise = true if k\find("x", 1, true)
    a_un_retour = true if k\match "^%+"
  helpers.assertTrue a_une_prise, "la partie contient une prise"
  helpers.assertTrue a_un_retour, "la partie contient une reintroduction"
  attendu = S.jeu\exporter!
  helpers.assertTrue rejouer journal, "rejouer accepte prise + retour"
  helpers.assertEqual S.jeu\exporter!, attendu, "position identique"
  helpers.assertEqual #journal_coups!, #journal, "journal conserve"
  for i, k in ipairs journal
    helpers.assertEqual journal_coups![i], k, "coup #{i} dans le meme ordre"

push helpers.runTest "rejouer : codage inconnu -> faux", ->
  partie_neuve!
  helpers.assertFalse rejouer {"a1a2"}, "coup inexistant refuse"
  helpers.assertFalse rejouer {"+a1=R5"}, "reintroduction inexistante refusee"
  helpers.assertFalse rejouer {"a1a2", "a1a2"}, "premier coup illegal -> faux"

-- En mode « sans verification », coup_legal accepte un coup libre absent de
-- `coups_complets!`. L'ancien `rejouer` n'essayait le decodeur que pour les
-- codages avec « > » : un tel coup ne se rejouait donc jamais.
push helpers.runTest "rejouer : sans verification, coup libre hors coups_complets!", ->
  partie_neuve!
  -- Le drapeau module (lu par def.rejouer) n'est public que via le bouton extra.
  p = {rafraichir_barre: -> }
  bascule = nil
  for b in *def.boutons_extra(p)
    bascule = b if b.nom == "Sans vérification"
  helpers.assertTrue bascule and bascule.actif, "bouton de bascule present"
  bascule.rappel!
  helpers.assertTrue S.jeu.sans_verification, "mode coups libres actif"
  -- rejouer part TOUJOURS de la position initiale : le coup libre doit donc
  -- etre joue depuis elle (une piece noire du camp de depart).
  coups = S.jeu\coups_complets!
  helpers.assertTrue #coups > 0, "des coups existent au depart"
  depart = nil
  destinations = {}
  for c in *coups
    if c.type == "mouvement"
      depart or= c.depart
      destinations["#{c.arrivee[1]},#{c.arrivee[2]}"] = true
  helpers.assertTrue depart, "une piece noire peut bouger"
  libre = nil
  for y = 9, 12
    for x = 1, COLS
      unless S.jeu\piece(x, y) or destinations["#{x},#{y}"]
        libre = {type: "mouvement", depart: depart, arrivee: {x, y},
                 victimes: {}, victimes_avant: {}, relais: nil, choix: {}}
        break
    break if libre
  helpers.assertTrue libre, "une case libre hors coups_complets! existe"
  helpers.assertTrue S.jeu\coup_legal(libre), "coup libre accepte par le moteur"
  presents = {}
  for k in *[UI.codage_coup c for c in *coups]
    presents[k] = true
  helpers.assertFalse presents[UI.codage_coup(libre)], "codage absent de coups_complets!"
  UI.jouer_coup libre
  journal = journal_coups!
  attendu = S.jeu\exporter!
  helpers.assertTrue rejouer journal, "rejouer accepte le coup libre"
  helpers.assertEqual S.jeu\exporter!, attendu, "position finale identique"
  bascule.rappel!  -- remise en etat : le drapeau survit a partie_neuve!

-- Une partie ordinaire (graine fixe) assez longue, avec des prises : le
-- decodage direct doit redonner exactement la meme position que l'enumeration.
push helpers.runTest "rejouer : 65 coups avec prises = meme position", ->
  -- Le drapeau « sans verification » est module-level : on le remet a faux
  -- avant tout (un test precedent peut l'avoir bascule).
  def.nouvelle_partie_humaine!
  partie_neuve!
  random 20261124
  prises = 0
  for tour = 1, 200
    break if #journal_coups! >= 65 and prises >= 5
    l = S.jeu\coups_complets!
    break if #l == 0 or S.jeu\vainqueur! != nil
    avec_prise = [c for c in *l when #c.victimes > 0 or #c.victimes_avant > 0]
    c = if #avec_prise > 0
      avec_prise[floor(random! * #avec_prise) + 1]
    else
      l[floor(random! * #l) + 1]
    prises += 1 if #c.victimes > 0 or #c.victimes_avant > 0
    def.appliquer_coup_machine c, nil
  journal = journal_coups!
  helpers.assertTrue #journal >= 60, "partie d'au moins 60 coups (#{#journal})"
  helpers.assertTrue prises >= 5, "partie avec des prises (#{prises})"
  attendu = S.jeu\exporter!
  helpers.assertTrue rejouer journal, "rejouer accepte la partie"
  helpers.assertEqual S.jeu\exporter!, attendu, "position identique"

-- ==========================================================================
-- 5) Etat : sauvegarde / rechargement / annulation
-- ==========================================================================

push helpers.runTest "sauvegarde : rechargement conserve le journal", ->
  os.remove SAV
  partie_neuve!
  for i = 1, 6
    def.appliquer_coup_machine coup_au_hasard!, nil
  journal = journal_coups!
  etat = S.jeu\exporter!
  S.cfg_actuel = {machine: false, joueur: 1, niveau: 5}
  helpers.assertTrue def.sauver_sauvegarde!, "sauvegarde ecrite"
  partie_neuve!
  helpers.assertEqual #journal_coups!, 0, "journal vide apres nouvelle partie"
  helpers.assertTrue def.charger_sauvegarde!, "sauvegarde relue"
  helpers.assertEqual #journal_coups!, #journal, "journal restaure"
  for i, k in ipairs journal
    helpers.assertEqual journal_coups![i], k, "coup #{i} restaure dans l'ordre"
  helpers.assertEqual S.jeu\exporter!, etat, "position restauree"

push helpers.runTest "annulation : l'instantane anterieur raccourcit exactement le journal", ->
  partie_neuve!
  def.appliquer_coup_machine coup_au_hasard!, nil
  avant = def.exporter!
  journal_avant = [k for k in *journal_coups!]
  for i = 1, 3
    def.appliquer_coup_machine coup_au_hasard!, nil
  helpers.assertEqual #journal_coups!, #journal_avant + 3, "trois coups de plus"
  helpers.assertTrue def.importer(avant), "restauration de l'instantane"
  helpers.assertEqual #journal_coups!, #journal_avant, "journal exactement revenu a l'etat d'avant"
  for i, k in ipairs journal_avant
    helpers.assertEqual journal_coups![i], k, "coup #{i} intact"

push helpers.runTest "annulation : apres un coup machine (deux instantanes)", ->
  partie_neuve!
  def.appliquer_coup_machine coup_au_hasard!, nil
  avant = def.exporter!
  journal_avant = [k for k in *journal_coups!]
  avant2 = def.exporter!
  def.appliquer_coup_machine coup_au_hasard!, nil
  helpers.assertEqual #journal_coups!, #journal_avant + 1, "un coup de plus"
  -- La base restaure deux fois d'affilee (coup machine + coup humain).
  helpers.assertTrue def.importer(avant2)
  helpers.assertTrue def.importer(avant)
  helpers.assertEqual #journal_coups!, #journal_avant, "journal exactement revenu avant le coup machine"
  for i, k in ipairs journal_avant
    helpers.assertEqual journal_coups![i], k, "coup #{i} intact"

-- ==========================================================================
-- 6) Orientation (rotation de 180 degres)
-- ==========================================================================

-- Le but est que l'humain VOIE SES PIECES EN BAS : le plateau non retourne a
-- les Noirs en bas (DISPOSITION), il faut donc le retourner quand l'humain
-- joue les Blancs.
push helpers.runTest "orientation : vrai seulement contre la machine, en Blancs", ->
  helpers.assertFalse def.orientation {machine: false, joueur: 1}, "deux joueurs : jamais retourne"
  helpers.assertFalse def.orientation {machine: false, joueur: 2}, "deux joueurs : jamais retourne"
  helpers.assertFalse def.orientation {machine: true, joueur: 2}, "humain noir : pieces deja en bas"
  helpers.assertTrue def.orientation {machine: true, joueur: 1}, "humain blanc : ses pieces remontent"
  cfg = {machine: true, joueur: 1, niveau: 4}
  def.orientation cfg
  helpers.assertEqual S.cfg_actuel, cfg, "effet de bord conserve : cfg_actuel"

push helpers.runTest "orientation : le dessin place la piece moteur (1,1) en (COLS,ROWS)", ->
  partie_neuve!
  S.jeu = Moteur.vide!
  S.jeu\placer "rond", B, 5, 1, 1
  dessiner false
  helpers.assertEqual #collages, 1, "une piece dessinee"
  helpers.assertEqual collages[1].x + collages[1].demi, 0.5 * U, "colonne 1"
  helpers.assertEqual collages[1].y + collages[1].demi, 0.5 * U, "rangee 1"
  dessiner true
  helpers.assertEqual #collages, 1, "une piece dessinee"
  helpers.assertEqual collages[1].x + collages[1].demi, (COLS - 0.5) * U, "colonne #{COLS}"
  helpers.assertEqual collages[1].y + collages[1].demi, (ROWS - 0.5) * U, "rangee #{ROWS}"

push helpers.runTest "orientation : le damier sombre est calcule avant la rotation", ->
  partie_neuve!
  S.jeu = Moteur.vide!
  -- Une seule piece : les rectangles gris E dessines sont le damier.
  dessiner false
  sombres = [r for r in *rectangles when r.c == BBfaux.COLOR_GRAY_E]
  grille = {}
  for r in *sombres
    grille["#{floor((r.x - 1) / U) + 1},#{floor((r.y - 1) / U) + 1}"] = true
  aide_case = (r) -> grille["#{floor((r.x - 1) / U) + 1},#{floor((r.y - 1) / U) + 1}"]
  sombre = (x, y) -> aide_case {x: (x - 1) * U + 1, y: (y - 1) * U + 1}
  for y = 1, ROWS
    for x = 1, COLS
      attendu = (x + y) % 2 == 0
      helpers.assertEqual sombre(x, y) ~= nil, attendu, "case (#{x},#{y}) : parite moteur"

push helpers.runTest "orientation : la selection et les points d'aide suivent la rotation", ->
  partie_neuve!
  S.jeu = Moteur.vide!
  S.jeu\placer "rond", B, 5, 1, 1
  S.jeu\placer "rond", N, 5, 3, 3
  S.jeu.trait = B
  UI.selectionner 1, 1
  -- Non retournee : la prise possible est marquee au centre de (2,2).
  dessiner false, true
  marques = [c for c in *cercles when c.r == rayon_capture]
  helpers.assertEqual #marques, 1, "un seul point d'aide (prise)"
  helpers.assertEqual marques[1].x, floor(1.5 * U), "colonne 2"
  helpers.assertEqual marques[1].y, floor(1.5 * U), "rangee 2"
  -- Retournee : le meme point d'aide est a la case opposee (7,15).
  dessiner true, true
  marques = [c for c in *cercles when c.r == rayon_capture]
  helpers.assertEqual #marques, 1, "un seul point d'aide (prise)"
  -- La destination moteur (2,2) devient la case ecran (COLS-1, ROWS-1).
  helpers.assertEqual marques[1].x, floor((COLS - 2 + 0.5) * U), "colonne #{COLS - 1}"
  helpers.assertEqual marques[1].y, floor((ROWS - 2 + 0.5) * U), "rangee #{ROWS - 1}"
  -- La selection retournee n'est plus en haut a gauche : elle est en bas droite.
  dessiner true, true
  barres = [r for r in *rectangles when r.w == U and r.h == 3 or r.w == 3 and r.h == U]
  xs, ys = {}, {}
  for r in *barres
    xs[r.x] = true
    ys[r.y] = true
  minx, miny = nil, nil
  for x in pairs xs
    minx = x if not minx or x < minx
  for y in pairs ys
    miny = y if not miny or y < miny
  helpers.assertEqual minx, (COLS - 1) * U, "selection retournee : colonne #{COLS}"
  helpers.assertEqual miny, (ROWS - 1) * U, "selection retournee : rangee #{ROWS}"

push helpers.runTest "orientation : tap via la base, clic haut-gauche = case moteur (COLS,ROWS)", ->
  os.remove SAV
  os.remove "./tests/tmp/rithmomachia_config.sav"
  o = setmetatable {ges_events: {}}, {__index: Plateau}
  o\init!
  o\appliquer_config {machine: true, joueur: 1, niveau: 5}, true
  helpers.assertTrue o.orien, "plateau retourne (humain blanc : ses pieces en bas)"
  p = o.disposition.plateau
  {c, r} = o\vers_case p.x + 0.5 * o.u, p.y + 0.5 * o.u
  helpers.assertEqual "#{c},#{r}", "#{COLS},#{ROWS}", "coin haut-gauche = case moteur opposee"
  {c2, r2} = o\vers_case p.x + p.w - 0.5 * o.u, p.y + p.h - 0.5 * o.u
  helpers.assertEqual "#{c2},#{r2}", "1,1", "coin bas-droit = case moteur (1,1)"

-- ==========================================================================
-- resultat_partie! : le vainqueur du moteur (BLANC=1, NOIR=2, "nul").
-- ==========================================================================

-- Trouve un mouvement depart->arrivee parmi les coups legaux du moteur.
trouver = (x0, y0, x1, y1) ->
  for c in *S.jeu\coups_complets!
    if c.type == "mouvement" and c.depart[1] == x0 and c.depart[2] == y0 and
       c.arrivee[1] == x1 and c.arrivee[2] == y1
      return c
  nil

push helpers.runTest "resultat_partie : rithmomachia — BLANC gagne (1-0)", ->
  -- Moteur vide, seuil bonis bas : capturer une piece de valeur >= seuil fait
  -- gagner le joueur qui vient de jouer (BLANC).
  partie_neuve!
  S.jeu = Moteur.vide!
  S.jeu\placer "rond", B, 5, 3, 3
  S.jeu\placer "rond", N, 5, 5, 5
  S.jeu.trait = B
  S.jeu.victoires = {bonis: {seuil: 5}}
  c = trouver 3, 3, 4, 4
  helpers.assertTrue c, "coup 3,3->4,4 trouvé"
  def.appliquer_coup_machine c, nil
  helpers.assertTrue def.est_finie!, "partie finie"
  helpers.assertEqual S.jeu._gagnant, B, "_gagnant = BLANC"
  helpers.assertEqual def.resultat_partie!, "1-0"

push helpers.runTest "resultat_partie : rithmomachia — NOIR gagne (0-1)", ->
  partie_neuve!
  S.jeu = Moteur.vide!
  S.jeu\placer "rond", B, 5, 3, 3
  S.jeu\placer "rond", N, 5, 5, 5
  S.jeu.trait = N
  S.jeu.victoires = {bonis: {seuil: 5}}
  c = trouver 5, 5, 4, 4
  helpers.assertTrue c, "coup 5,5->4,4 trouvé"
  def.appliquer_coup_machine c, nil
  helpers.assertTrue def.est_finie!, "partie finie"
  helpers.assertEqual S.jeu._gagnant, N, "_gagnant = NOIR"
  helpers.assertEqual def.resultat_partie!, "0-1"

push helpers.runTest "resultat_partie : rithmomachia — nul (1/2-1/2)", ->
  -- Contre l'absence de _gagnant, le compteur de demi-coups sans progrès
  -- atteint le seuil : nulle.
  partie_neuve!
  S.jeu.sans_progres = S.jeu.nul_apres
  helpers.assertTrue def.est_finie!, "partie nulle"
  helpers.assertEqual def.resultat_partie!, "1/2-1/2"

push helpers.runTest "resultat_partie : rithmomachia — nil si pas finie", ->
  partie_neuve!
  helpers.assertFalse def.est_finie!, "partie neuve pas finie"
  helpers.assertEqual def.resultat_partie!, nil, "nil si pas finie"

-- ==========================================================================
-- 7) position_copie — reconstruction indépendante du moteur vivant
-- ==========================================================================
-- Contexte : bg_search joue/annule des coups sur l'objet position lui donné.
-- Pour le latrunculorum et la rithmomachie, def.position_ia! rend le moteur
-- VIVANT (jeu / S.jeu) — une recherche en arrière-plan le corromprîrait.
-- position_copie! rend une copie indépendante (reconstruction par le moteur à
-- partir de l'export), équivalente à position_ia!.

push helpers.runTest "position_copie : rithmomachia — copie indépendante, mêmes coups, vivant inchangé", ->
  partie_neuve!
  -- Jouer au moins un mouvement, et si possible une prise.
  random 20261013
  a_une_prise = false
  for _ = 1, 30
    break if S.jeu\vainqueur! != nil
    l = S.jeu\coups_complets!
    break if #l == 0
    prises = [c for c in *l when #c.victimes > 0]
    if #prises > 0
      def.appliquer_coup_machine prises[1], nil
      a_une_prise = true
      break
    else
      def.appliquer_coup_machine l[1], nil
  helpers.assertTrue #journal_coups! > 0, "au moins un coup joué"
  helpers.assertTrue S.jeu\vainqueur! == nil, "partie pas finie"
  -- Le moteur vivant et la copie sont des objets distincts.
  vivant = def.position_ia!
  copie = def.position_copie!
  helpers.assertTrue copie, "position_copie existe"
  helpers.assertNotEqual vivant, copie, "copie != moteur vivant (référence)"
  helpers.assertNotEqual vivant.c, copie.c, "copie : plan (c) différent"
  -- Mêmes coups légaux (comparaison des codages triés).
  codes_vivant = [UI.codage_coup c for c in *vivant\coups_complets!]
  codes_copie = [UI.codage_coup c for c in *copie\coups_complets!]
  table.sort codes_vivant
  table.sort codes_copie
  helpers.assertEqual table.concat(codes_vivant, "|"), table.concat(codes_copie, "|"), "mêmes coups légaux (codages)"
  -- Même hachage.
  h1v, h2v = vivant\hachage!
  h1c, h2c = copie\hachage!
  helpers.assertEqual h1v, h1c, "même h1 de hachage"
  helpers.assertEqual h2v, h2c, "même h2 de hachage"
  -- Même trait, même nul_apres, mêmes réserves (export/import restituent tout).
  helpers.assertEqual vivant.trait, copie.trait, "même trait"
  helpers.assertEqual vivant.nul_apres, copie.nul_apres, "même nul_apres"
  -- Jouer puis annuler sur la copie : le moteur vivant est STRICTEMENT inchangé.
  avant = vivant\exporter!
  coups = copie\coups!
  if #coups > 0
    copie\jouer coups[1]
    copie\annuler!
  apres = vivant\exporter!
  helpers.assertEqual avant, apres, "moteur vivant inchangé après jouer/annuler sur la copie"

push helpers.runTest "position_copie : rithmomachia — copie d'une position terminée (ne plante pas)", ->
  -- Moteur vide, seuil de bonis bas : capturer une pièce de valeur >= seuil fait
  -- gagner le joueur qui vient de jouer (BLANC).
  partie_neuve!
  S.jeu = Moteur.vide!
  S.jeu\placer "rond", B, 5, 3, 3
  S.jeu\placer "rond", N, 5, 5, 5
  S.jeu.trait = B
  S.jeu.victoires = {bonis: {seuil: 5}}
  c = trouver 3, 3, 4, 4
  helpers.assertTrue c, "coup 3,3->4,4 trouvé"
  def.appliquer_coup_machine c, nil
  helpers.assertTrue def.est_finie!, "position terminée"
  copie = def.position_copie!
  helpers.assertTrue copie\vainqueur! != nil, "copie a un gagnant"
  -- Les appels suivants ne doivent pas planter.
  copie\fin!
  copie\raison_fin!
  copie\coups!
  copie\exporter!

os.exit 1 if not helpers.report results
print "All tests passed"
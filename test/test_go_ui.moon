-- test/test_go_ui.moon
-- Interface du Go a DEUX JOUEURS (lot 3) : interaction (coups legaux / refus et
-- leur raison), bouton « Passer », fin de partie sur deux passages et resultat
-- en regle chinoise, dessin du goban en 9 / 13 / 19 (mode nuit compris),
-- changement de taille (def.colonnes / def.lignes), aller-retour
-- exporter/importer, dernier coup, joueur au trait, texte de regles.
--
-- Modele : test_aide_dessin.moon pour le faux Blitbuffer qui COMPTABILISE les
-- `paintCircle` par rayon (les marqueurs de coups possibles ont le rayon
-- floor(u/8), les hoshi floor(u/12), les pierres floor(.45*u) : trois rayons
-- disjoints), test_journal_othello.moon pour le contrat du `def`.

helpers = require "test.helpers"
faux = require "test.faux_koreader"

import floor, max, ceil from math

results = {}
push = (v) -> results[#results + 1] = v

U = 40
RAYON_AIDE = floor(U / 8)      -- marqueurs de coups possibles et derniere pierre
RAYON_HOSHI = floor(U / 12)     -- etoiles du goban
RAYON_PIERRE = floor(.45 * U)   -- pierres

-- Faux Blitbuffer installe AVANT le require du jeu (le module capture la table).
compteur = {aide: 0, hoshi: 0, pierres: 0}
BB = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: (l, h) ->
    bb = {}
    bb.fill = ->
    bb.getWidth = -> (l or 0)
    bb.getHeight = -> (h or 0)
    bb.setRotation = ->
    bb.paintRect = ->
    bb.paintCircle = (x, y, r, c, plein) =>
      compteur.aide += 1 if r == RAYON_AIDE
      compteur.hoshi += 1 if r == RAYON_HOSHI
      compteur.pierres += 1 if r == RAYON_PIERRE
    bb.free = ->
    bb
}
package.loaded["ffi/blitbuffer"] = BB
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/widget/textboxwidget"].setText = ->

Reglages = require("bg_ouverture").Reglages
-- Reglages injectes (pas de LuaSettings en test pur).
store = {}
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = (chemin) ->
  store[chemin] = {} unless store[chemin]
  store[chemin]
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"

Regles = require "bg_regles"
jeu = require "bg_go"
Score = require "bg_go_score"
Go = require "board_games_go"
def = Go.def

-- Pose une pierre directement (construction de positions a la main).
poser = (x, y, couleur) ->
  jeu.plateau[y][x] = couleur
  true

-- Base factice : compte les rebuilds attendus apres un changement de taille.
-- Ses methodes sont STRICTES : comme les vraies methodes de bg_plateau, elles
-- recoivent `soi` en premier argument et verifient que c'est bien la base. Un
-- appel ecrit avec un POINT (`base.jouer_humain fn`, compile en
-- `base.jouer_humain(fn)` SANS self) passe la fonction-lui-meme a la place de
-- `soi` : l'assert le detecte au lieu d'avaler l'erreur (piege AGENTS.md,
-- « Rappels et flèches » — ce defaut a plante l'emulateur).
base_factice = ->
  base = {}
  base.appels = {}
  base.historique = {vider: -> base.appels.vider = (base.appels.vider or 0) + 1}
  compter = (cle) -> base.appels[cle] = (base.appels[cle] or 0) + 1
  methode = (cle) ->
    (soi, ...) ->
      assert soi == base, "#{cle} appelé sans self (appel écrit avec un point ?)"
      compter cle
      true
  base._recalculer = methode "recalculer"
  base.init_gestes = methode "gestes"
  base._maj_barre = methode "barre"
  base.sauver = methode "sauver"
  base.redessiner = methode "redessiner"
  base.jouer_humain = (soi, fn) ->
    assert soi == base, "jouer_humain appelé sans self (appel écrit avec un point ?)"
    compter "jouer"
    fn!
  base

-- ===========================================================================
-- 1) Interaction : coups legaux, refus et raison
-- ===========================================================================

push helpers.runTest "go : def minimal conforme au contrat de la base", ->
  jeu\commencer 9
  helpers.assertEqual def.nom, "go"
  helpers.assertEqual def.titre, "Go"
  helpers.assertEqual def.machine_possible, true, "l'IA est branchee (voir test_go_machine)"
  helpers.assertEqual def.orientation, nil, "le goban n'est jamais retourne"
  helpers.assertTrue type(def.position_ia) == "function", "crochet de position IA"
  helpers.assertTrue type(def.appliquer_coup_machine) == "function", "crochet de coup machine"
  -- Lot 5 : le Go publie un format d'echange (SGF, cf. bg_sgf) et une echelle
  -- d'analyse calibree (cf. test/echelle_go.moon) ; les conversions sont
  -- verifiees dans test/test_go_sgf_archive.moon.
  helpers.assertTrue type(def.formats_echange) == "function", "format d'echange (SGF)"
  helpers.assertEqual def.formats_echange![1].id, "sgf", "format d'echange : SGF"
  helpers.assertTrue type(def.echelle_analyse) == "number" and def.echelle_analyse > 0, "echelle d'analyse"
  helpers.assertTrue type(def.coup_vers_brut) == "function", "crochet coup_vers_brut"
  -- A DEUX JOUEURS : `cfg` sans machine ni camp ne vaut rien : le trait est au
  -- camp 1 (les noirs), le coup appartient donc a un joueur.joeur absent ->
  -- ni l'un ni l'autre. Contre la machine, voir test_go_machine.moon.
  helpers.assertFalse def.cote_humain({}, "camp inconnu"), "cote_humain faux"
  helpers.assertFalse def.a_la_machine({}), "a_la_machine faux"

push helpers.runTest "go : un tap legal pose la pierre", ->
  jeu\commencer 9
  helpers.assertTrue def.tap 5, 5
  helpers.assertEqual jeu.plateau[5][5], 1, "pierre noire posee"
  helpers.assertEqual jeu.joueur, 2, "trait au blanc"
  helpers.assertEqual def.coups_joues!, 1

push helpers.runTest "go : tap sur une case occupee -> refus « occupée »", ->
  jeu\commencer 9
  def.tap 5, 5
  def.tap 5, 5
  lignes = def.texte_statut!
  trouvee = false
  for l in *lignes
    trouvee = true if l\find("occupée", 1, true)
  helpers.assertTrue trouvee, "le texte d'etat donne la raison du refus"

push helpers.runTest "go : tap suicide -> refus « suicide »", ->
  jeu\commencer 9
  for _, case in ipairs {{5, 4}, {4, 5}, {6, 5}, {5, 6}}
    poser case[1], case[2], 2
  jeu.joueur = 1
  helpers.assertFalse def.tap 5, 5, "le suicide est refuse"
  helpers.assertEqual jeu.plateau[5][5], 0, "aucune pierre posee"
  lignes = def.texte_statut!
  trouvee = false
  for l in *lignes
    trouvee = true if l\find("Suicide", 1, true)
  helpers.assertTrue trouvee, "raison du suicide affichee"

push helpers.runTest "go : tap ko (superko positionnel) -> refus « ko »", ->
  jeu\commencer 9
  -- Position de ko classique construite a la main : les noirs (4,4), (6,4) et
  -- (5,3) enferment la pierre blanche (5,4), dont la seule liberte est (5,5).
  -- En jouant (5,5), les noirs la capturent ET se placent dans un groupe qui
  -- n'a plus qu'une liberte, (5,4) : la reprise blanche y recreerait une
  -- position deja vue, que le superko positionnel interdit. La position de
  -- depart est enregistree dans les vues, comme le ferait un vrai deroule.
  for _, case in ipairs {{4, 4}, {6, 4}, {5, 3}}
    poser case[1], case[2], 1
  for _, case in ipairs {{5, 4}, {4, 5}, {6, 5}, {5, 6}}
    poser case[1], case[2], 2
  jeu.vues[jeu\cle jeu.plateau] = true
  jeu.joueur = 1
  helpers.assertTrue def.tap 5, 5, "la prise est legale"
  helpers.assertEqual jeu.plateau[4][5], 0, "la pierre blanche (5,4) est capturee"
  helpers.assertEqual jeu.captures[1], 1, "une pierre capturee"
  helpers.assertEqual jeu.joueur, 2, "trait au blanc"
  helpers.assertFalse def.tap 5, 4, "la reprise immediate est interdite (ko)"
  helpers.assertEqual jeu.plateau[4][5], 0, "la pierre n'est pas reposee"
  lignes = def.texte_statut!
  trouvee = false
  for l in *lignes
    trouvee = true if l\find("Ko", 1, true)
  helpers.assertTrue trouvee, "raison du ko affichee"

push helpers.runTest "go : le message de refus disparait au coup suivant", ->
  jeu\commencer 9
  poser 5, 5, 1
  def.tap 5, 5
  avec = false
  for l in *def.texte_statut!
    avec = true if l\find("occupée", 1, true)
  helpers.assertTrue avec, "refus affiche"
  def.tap 1, 1
  avec = false
  for l in *def.texte_statut!
    avec = true if l\find("occupée", 1, true)
  helpers.assertFalse avec, "plus de message de refus"

-- ===========================================================================
-- 2) Bouton « Passer » (machinerie commune)
-- ===========================================================================

push helpers.runTest "go : le bouton Passer passe par jouer_humain", ->
  jeu\commencer 9
  base = base_factice!
  def.action_extra "Passer", base
  helpers.assertEqual base.appels.jouer, 1, "mutation enveloppee par la base"
  helpers.assertEqual jeu.journal[1], "pass", "le passage entre dans le journal"
  helpers.assertEqual jeu.joueur, 2, "trait au blanc"
  helpers.assertEqual def.coups_joues!, 0, "un passage n'est pas un coup joue"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs passe"

push helpers.runTest "go : Passer est inactif une fois la partie finie", ->
  jeu\commencer 9
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  helpers.assertTrue def.est_finie!
  helpers.assertFalse def.extra_actif "Passer", "bouton grise en fin de partie"
  def.action_extra "Passer", base
  helpers.assertEqual #jeu.journal, 2, "aucun troisieme passage journalise"

-- ===========================================================================
-- 3) Fin de partie et resultat (regle chinoise, komi 7,5)
-- ===========================================================================

-- Position finale a la main : le mur de pierres-noires (rangee 5) borde la
-- region vide des rangees 1 a 4, qui est donc du territoire noir (36 points).
construire_finale_noirs = ->
  jeu\commencer 9
  for x = 1, 9
    poser x, 5, 1
  for x = 1, 9
    for y = 6, 9
      poser x, y, 2
  true

-- Les lignes de VERDICT (« Noirs gagnent », « Blancs gagnent », « Match nul »)
-- du texte d'etat : il ne doit y en avoir qu'UNE, et la bonne.
lignes_verdict = (texte) ->
  out = {}
  for l in *texte
    out[#out + 1] = l if l\find("gagnent", 1, true) or l\find("Match nul", 1, true)
  out

-- Position finale ou les BLANCS gagnent : mur blanc en rangee 5 (territoire
-- blanc de 41 cases), aucun point noir.
construire_finale_blancs = ->
  jeu\commencer 9
  for x = 1, 9
    poser x, 5, 2
  for x = 1, 9
    for y = 6, 9
      poser x, y, 2
  true

push helpers.runTest "go : une SEULE ligne de verdict, et la bonne", ->
  construire_finale_noirs!
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  verdicts = lignes_verdict def.texte_statut!
  helpers.assertEqual #verdicts, 1, "un seul verdict (#{table.concat verdicts, ' | '})"
  helpers.assertTrue verdicts[1]\find("Noirs gagnent", 1, true) != nil,
    "les noirs gagnent (ligne : #{verdicts[1]})"

push helpers.runTest "go : verdict « Blancs gagnent » sur une position gagnee par le blanc", ->
  construire_finale_blancs!
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  verdicts = lignes_verdict def.texte_statut!
  helpers.assertEqual #verdicts, 1, "un seul verdict (#{table.concat verdicts, ' | '})"
  helpers.assertTrue verdicts[1]\find("Blancs gagnent", 1, true) != nil,
    "les blancs gagnent (ligne : #{verdicts[1]})"
  helpers.assertEqual verdicts[1]\find("Noirs gagnent", 1, true), nil,
    "aucun verdict oppose"

push helpers.runTest "go : verdict « Match nul » quand aucun camp ne gagne", ->
  construire_finale_noirs!
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  vrai = Score.score
  Score.score = (soi, plateau, komi, morts) -> {vainqueur: 0, noir: 21, blanc: 21}
  verdicts = lignes_verdict def.texte_statut!
  Score.score = vrai
  helpers.assertEqual #verdicts, 1, "un seul verdict (#{table.concat verdicts, ' | '})"
  helpers.assertTrue verdicts[1]\find("Match nul", 1, true) != nil,
    "match nul (ligne : #{verdicts[1]})"

push helpers.runTest "go : libelles — « Goban », et un seul camp apres un passage", ->
  construire_finale_noirs!
  base = base_factice!
  def.action_extra "Passer", base
  lignes = table.concat def.texte_statut!, "\n"
  helpers.assertTrue lignes\find("Goban 9", 1, true) ~= nil, "« Goban » (et non « Gobean »)"
  helpers.assertEqual lignes\find("Gobean", 1, true), nil, "plus de « Gobean »"
  helpers.assertTrue lignes\find("Passage : noirs a passé", 1, true) != nil,
    "un seul passage, un seul camp (lignes : #{lignes})"
  def.action_extra "Passer", base
  lignes = table.concat def.texte_statut!, "\n"
  helpers.assertTrue lignes\find("Passages : noirs et blancs ont passé", 1, true) != nil,
    "deux passages, les deux camps (lignes : #{lignes})"
  helpers.assertEqual lignes\find("a passé", 1, true), nil, "pas de camp unique"

push helpers.runTest "go : deux passes -> fin de partie, les noirs gagnent", ->
  construire_finale_noirs!
  base = base_factice!
  def.action_extra "Passer", base
  helpers.assertFalse def.est_finie!, "un seul passage ne finit pas la partie"
  def.action_extra "Passer", base
  helpers.assertTrue def.est_finie!
  -- Noirs : 9 pierres + 36 points = 45 ; Blancs : 36 pierres + 7,5 = 43,5.
  helpers.assertEqual def.resultat_partie!, "1-0"
  lignes = def.texte_statut!
  trouvee = false
  for l in *lignes
    trouvee = true if l\find("45", 1, true) and l\find("43,5", 1, true)
  helpers.assertTrue trouvee, "score detaille affiche (lignes : #{table.concat lignes, ' / '})"

push helpers.runTest "go : les blancs gagnent aussi (0-1)", ->
  jeu\commencer 9
  for x = 1, 9
    poser x, 5, 2
  for x = 1, 9
    for y = 6, 9
      poser x, y, 2
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  helpers.assertTrue def.est_finie!
  -- Blancs : 45 pierres + 7,5 de komi ; Noirs : rien du tout.
  helpers.assertEqual def.resultat_partie!, "0-1"

push helpers.runTest "go : egalite -> 1/2-1/2 (aucun vainqueur)", ->
  construire_finale_noirs!
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  vrai = Score.score
  Score.score = (soi, plateau, komi, morts) -> {vainqueur: 0, noir: 1, blanc: 1}
  resultat = def.resultat_partie!
  Score.score = vrai
  helpers.assertEqual resultat, "1/2-1/2"


push helpers.runTest "go : taps et passages refuses apres la fin", ->
  jeu\commencer 9
  def.tap 1, 1
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  helpers.assertTrue def.est_finie!
  avant = def.coups_joues!
  helpers.assertFalse def.tap 5, 5, "plus aucun coup apres la fin"
  helpers.assertEqual def.coups_joues!, avant

push helpers.runTest "go : resultat_partie nil tant que la partie n'est pas finie", ->
  jeu\commencer 9
  helpers.assertFalse def.resultat_partie! or false, "nil tant que non finie"

-- ===========================================================================
-- 4) Dessin
-- ===========================================================================

dessiner = (aide, nuit, u = U) ->
  bb = BB.new 320, 320
  compteur.aide, compteur.hoshi, compteur.pierres = 0, 0, 0
  def.dessiner bb, u, {nuit: nuit or false, orientation: false, u: u, aide: aide}
  {aide: compteur.aide, hoshi: compteur.hoshi, pierres: compteur.pierres}

push helpers.runTest "go : dessin en 9, 13 et 19, jour et nuit, sans plantage", ->
  for taille in *Go.TAILLES
    jeu\commencer taille
    def.tap 1, 1
    for nuit in *{false, true}
      for aide in *{false, true}
        r = dessiner aide, nuit
        helpers.assertEqual r.hoshi, taille == 9 and 5 or taille == 13 and 5 or 9,
          "#{taille}x#{taille} : #{r.hoshi} hoshi"
        helpers.assertEqual r.pierres, 1, "#{taille}x#{taille} : une pierre dessinee"
  true

push helpers.runTest "go : aide off -> aucun marqueur de coup possible", ->
  jeu\commencer 9
  r = dessiner false, false
  helpers.assertEqual r.aide, 0, "aucun marqueur"

push helpers.runTest "go : aide on -> un marqueur par intersection legale", ->
  jeu\commencer 9
  def.tap 5, 5
  r = dessiner true, false
  attendus = 0
  for y = 1, 9
    for x = 1, 9
      attendus += 1 if jeu.plateau[y][x] == 0 and jeu\verifier_coup x, y
  helpers.assertTrue attendus > 0, "des coups legaux existent"
  -- Le compte inclut le marqueur de la DERNIERE pierre jouee (meme rayon).
  helpers.assertEqual r.aide, attendus + 1, "#{attendus} coups legaux + la derniere pierre"

-- Faux tampon qui ENREGISTRE les appels : ici la position exacte des lignes du
-- goban et des pierres, que le compteur de rayons ne voit pas.
rects = {}
cercles_rec = {}
BBrec = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: (l, h) ->
    bb = {}
    bb.fill = ->
    bb.getWidth = -> (l or 0)
    bb.getHeight = -> (h or 0)
    bb.setRotation = ->
    -- Fleches EPAISSES : le jeu appelle `bb\paintRect ...` (appel de methode),
    -- et la fleche epaisse prepend `self` — d'ou les 5 parametres declares et
    -- les 6 recus (comme dans test_aide_dessin).
    bb.paintRect = (x, y, w, h, c) => rects[#rects + 1] = {x: x, y: y, w: w, h: h}
    bb.paintCircle = (x, y, r, c, contour) =>
      cercles_rec[#cercles_rec + 1] = {x: x, y: y, r: r, c: c, contour: contour}
    bb.free = ->
    bb
}

-- Dessine sur le faux tampon enregistreur, avec un tampon carre de cote n*u
-- (le goban occupe alors exactement tout le tampon).
dessiner_enregistre = (n, u) ->
  jeu\commencer n
  rects, cercles_rec = {}, {}
  def.dessiner(BBrec.new(n * u, n * u), u, {nuit: false, orientation: false, u: u, aide: false})
  {rects: rects, cercles: cercles_rec}

-- Abscisses des lignes VERTICALES (rectangles de largeur 1) et ordonnees des
-- lignes HORIZONTALES (rectangles de hauteur 1), dans l'ordre d'appel.
lignes_verticales = (rects) ->
  out = {}
  for r in *rects
    out[#out + 1] = r.x if r.w == 1 and r.h > 1
  out

lignes_horizontales = (rects) ->
  out = {}
  for r in *rects
    out[#out + 1] = r.y if r.h == 1 and r.w > 1
  out

-- Positions de lignes attendues : la ligne i passe par le CENTRE de la case i.
positions_attendues = (n, u) -> [floor((i - .5) * u) for i = 1, n]

push helpers.runTest "go : les lignes du goban passent par le CENTRE des cases", ->
  for n in *Go.TAILLES
    u = 30
    r = dessiner_enregistre n, u
    attendus = positions_attendues n, u
    verticals = lignes_verticales r.rects
    horizontales = lignes_horizontales r.rects
    helpers.assertEqual #verticals, #attendus, "#{n}x#{n} : autant de lignes verticales que d'intersections"
    helpers.assertEqual #horizontales, #attendus, "#{n}x#{n} : autant de lignes horizontales que d'intersections"
    for i = 1, #attendus
      helpers.assertEqual verticals[i], attendus[i], "#{n}x#{n} : ligne verticale #{i} au centre de la case"
      helpers.assertEqual horizontales[i], attendus[i], "#{n}x#{n} : ligne horizontale #{i} au centre de la case"
  true

push helpers.runTest "go : une pierre est posee AU CROISEMENT de deux lignes", ->
  for n in *Go.TAILLES
    u = 30
    jeu\commencer n
    -- Une pierre posee a la main en (x, y) : elle doit etre centree sur la
    -- ligne x ET sur la ligne y.
    x = max 1, floor(n / 2)
    y = ceil n / 2
    jeu.plateau[y][x] = 1
    rects, cercles_rec = {}, {}
    def.dessiner BBrec.new(n * u, n * u), u, {nuit: false, orientation: false, u: u, aide: false}
    verticale = floor((x - .5) * u)
    horizontale = floor((y - .5) * u)
    cx, cy = nil, nil
    for c in *cercles_rec
      if c.r == floor(.45 * u)
        cx, cy = c.x, c.y
    helpers.assertEqual cx, verticale, "#{n}x#{n} : pierre sur la ligne verticale x=#{x}"
    helpers.assertEqual cy, horizontale, "#{n}x#{n} : pierre sur la ligne horizontale y=#{y}"
    trouvee = false
    for v in *lignes_verticales rects
      trouvee = true if v == verticale
    helpers.assertTrue trouvee, "#{n}x#{n} : une ligne verticale existe en x=#{verticale}"
    trouvee = false
    for v in *lignes_horizontales rects
      trouvee = true if v == horizontale
    helpers.assertTrue trouvee, "#{n}x#{n} : une ligne horizontale existe en y=#{horizontale}"
  true

-- Cercles de rayon `r` centres exactement en (cx, cy) : sert a verifier le
-- remplissage d'UNE pierre (couleur, plein ou anneau).
cercles_en = (cercles, cx, cy, r) ->
  out = {}
  for c in *cercles
    out[#out + 1] = c if c.x == cx and c.y == cy and c.r == r
  out

-- Position a deux pierres posees A LA MAIN (pas de journal, donc pas de marque
-- de derniere pierre) : NOIR en (5,5), BLANC en (4,4).
dessiner_deux_pierres = (nuit) ->
  jeu\commencer 9
  jeu.plateau[5][5] = 1
  jeu.plateau[4][4] = 2
  rects, cercles_rec = {}, {}
  def.dessiner BBrec.new(9 * U, 9 * U), U, {nuit: nuit, orientation: false, u: U, aide: false}
  cercles_rec

push helpers.runTest "go : pierre NOIRE = disque PLEIN de trait, pierre BLANCHE = fond clair puis anneau de trait", ->
  -- Jour ET nuit : `trait` et `clair` s'inversent en mode nuit, mais les CAMPES
  -- ne changent pas. Aucune condition sur `ctx.nuit` pour les pierres.
  for nuit in *{false, true}
    trait = nuit and BB.COLOR_WHITE or BB.COLOR_BLACK
    clair = nuit and BB.COLOR_BLACK or BB.COLOR_WHITE
    cs = dessiner_deux_pierres nuit
    cx_noir, cy_noir = floor((5 - .5) * U), floor((5 - .5) * U)
    cx_blanc, cy_blanc = floor((4 - .5) * U), floor((4 - .5) * U)
    noirs = cercles_en cs, cx_noir, cy_noir, RAYON_PIERRE
    helpers.assertEqual #noirs, 1, "une seule paintCircle pour la pierre noire (nuit=#{nuit})"
    helpers.assertEqual noirs[1].c, trait, "pierre noire de la couleur du trait (nuit=#{nuit})"
    helpers.assertEqual noirs[1].contour, nil, "pierre noire PLEINE, sans 5e argument (nuit=#{nuit})"
    blancs = cercles_en cs, cx_blanc, cy_blanc, RAYON_PIERRE
    helpers.assertEqual #blancs, 2, "deux paintCircle pour la pierre blanche (nuit=#{nuit})"
    helpers.assertEqual blancs[1].c, clair, "fond de la pierre blanche en clair (nuit=#{nuit})"
    helpers.assertEqual blancs[1].contour, nil, "fond PLEIN, pour masquer la grille (nuit=#{nuit})"
    helpers.assertEqual blancs[2].c, trait, "anneau de contour en trait (nuit=#{nuit})"
    helpers.assertEqual blancs[2].contour, 1, "anneau creux (5e argument = 1) (nuit=#{nuit})"
  true

push helpers.runTest "go : la marque de la derniere pierre est de la couleur OPPOSEE a celle de la pierre", ->
  -- Sur une pierre blanche, une marque de couleur `clair` serait invisible.
  for nuit in *{false, true}
    trait = nuit and BB.COLOR_WHITE or BB.COLOR_BLACK
    clair = nuit and BB.COLOR_BLACK or BB.COLOR_WHITE
    jeu\commencer 9
    def.tap 5, 5                       -- pierre NOIRE jouee en dernier
    rects, cercles_rec = {}, {}
    def.dessiner BBrec.new(9 * U, 9 * U), U, {nuit: nuit, orientation: false, u: U, aide: false}
    cx, cy = floor((5 - .5) * U), floor((5 - .5) * U)
    marques = cercles_en cercles_rec, cx, cy, RAYON_AIDE
    helpers.assertEqual #marques, 1, "une marque sur la derniere pierre (nuit=#{nuit})"
    helpers.assertEqual marques[1].c, clair,
      "marque CLAIR sur une pierre noire (nuit=#{nuit})"
    jeu\commencer 9
    def.tap 5, 5
    def.tap 4, 4                       -- pierre BLANCHE jouee en dernier
    rects, cercles_rec = {}, {}
    def.dessiner BBrec.new(9 * U, 9 * U), U, {nuit: nuit, orientation: false, u: U, aide: false}
    cx, cy = floor((4 - .5) * U), floor((4 - .5) * U)
    marques = cercles_en cercles_rec, cx, cy, RAYON_AIDE
    helpers.assertEqual #marques, 1, "une marque sur la derniere pierre (nuit=#{nuit})"
    helpers.assertEqual marques[1].c, trait,
      "marque TRAIT sur une pierre blanche, donc visible (nuit=#{nuit})"
    helpers.assertEqual marques[1].contour, 1, "petit anneau (nuit=#{nuit})"
  true

push helpers.runTest "go : les lignes du goban s'arretent aux intersections extremes", ->
  -- Les lignes doivent aller du CENTRE de la premiere intersection au CENTRE
  -- de la derniere, sans deborder sur le bord du tampon.
  for n in *Go.TAILLES
    u = 30
    r = dessiner_enregistre n, u
    premier = floor(.5 * u)
    dernier = floor((n - .5) * u)
    verticales, horizontales = 0, 0
    for l in *r.rects
      if l.w == 1 and l.h > 1
        verticales += 1
        helpers.assertTrue l.x >= premier and l.x <= dernier,
          "#{n}x#{n} : ligne verticale en #{l.x}, hors de [#{premier}, #{dernier}]"
        helpers.assertEqual l.y, premier, "#{n}x#{n} : ligne verticale haute"
        helpers.assertEqual l.y + l.h - 1, dernier, "#{n}x#{n} : ligne verticale basse"
      else if l.h == 1 and l.w > 1
        horizontales += 1
        helpers.assertTrue l.y >= premier and l.y <= dernier,
          "#{n}x#{n} : ligne horizontale en #{l.y}, hors de [#{premier}, #{dernier}]"
        helpers.assertEqual l.x, premier, "#{n}x#{n} : ligne horizontale gauche"
        helpers.assertEqual l.x + l.w - 1, dernier, "#{n}x#{n} : ligne horizontale droite"
    helpers.assertEqual verticales, n, "#{n}x#{n} : #{verticales} lignes verticales"
    helpers.assertEqual horizontales, n, "#{n}x#{n} : #{horizontales} lignes horizontales"
  true

push helpers.runTest "go : le dessin ne modifie pas l'etat", ->
  jeu\commencer 9
  def.tap 5, 5
  avant = jeu\exporter!
  dessiner true, false
  dessiner true, true
  helpers.assertEqual jeu\exporter!, avant, "plateau inchange"

-- ===========================================================================
-- 5) Taille variable
-- ===========================================================================

push helpers.runTest "go : def.colonnes / def.lignes valent 9 par defaut", ->
  helpers.assertEqual def.colonnes, 9
  helpers.assertEqual def.lignes, 9

push helpers.runTest "go : changer de taille repart une partie neuve et redessine", ->
  jeu\commencer 9
  def.tap 5, 5
  base = base_factice!
  Go.appliquer_taille base, 19
  helpers.assertEqual def.colonnes, 19
  helpers.assertEqual def.lignes, 19
  helpers.assertEqual jeu.taille, 19
  helpers.assertEqual jeu.joueur, 1, "les noirs commencent"
  helpers.assertEqual def.coups_joues!, 0, "partie neuve"
  helpers.assertEqual jeu.plateau[5][5], 0, "goban vide"
  helpers.assertTrue base.appels.recalculer and base.appels.gestes and base.appels.redessiner,
    "la base a recalcule et redessine"

push helpers.runTest "go : le bouton Taille cycle 9 -> 13 -> 19 -> 9", ->
  jeu\commencer 9
  Go.appliquer_taille base_factice!, 9
  base = base_factice!
  def.action_extra "Taille du goban", base
  helpers.assertEqual def.colonnes, 13, "9 -> 13"
  def.action_extra "Taille du goban", base
  helpers.assertEqual def.colonnes, 19, "13 -> 19"
  def.action_extra "Taille du goban", base
  helpers.assertEqual def.colonnes, 9, "19 -> 9"

push helpers.runTest "go : changer de taille avec une partie en cours demande confirmation", ->
  jeu\commencer 9
  def.tap 5, 5
  base = base_factice!
  UIManager = require "ui/uimanager"
  avant = #UIManager.affichages
  def.action_extra "Taille du goban", base
  helpers.assertEqual #UIManager.affichages, avant + 1, "une confirmation est ouverte"
  helpers.assertEqual def.colonnes, 9, "la taille n'a pas encore change"
  boite = UIManager.affichages[#UIManager.affichages]
  boite.ok_callback!
  helpers.assertEqual def.colonnes, 13, "la confirmation applique la nouvelle taille"

push helpers.runTest "go : la taille est lue dans les reglages a l'ouverture", ->
  -- def.charger_sauvegarde est le crochet appele par la base AVANT son premier
  -- _recalculer : c'est la qu'il faut que def.colonnes/def.lignes soient justes.
  os.remove "./tests/tmp/go.sav"
  Reglages.sauver "go", {taille: 13}
  jeu\commencer 9
  helpers.assertEqual def.charger_sauvegarde!, 13, "taille memorisee employee"
  helpers.assertEqual def.colonnes, 13
  helpers.assertEqual def.lignes, 13

push helpers.runTest "go : une partie reprise impose SA taille", ->
  jeu\commencer 19
  def.tap 10, 10
  jeu\sauver!
  Reglages.sauver "go", {taille: 9}
  def.charger_sauvegarde!
  helpers.assertEqual def.colonnes, 19, "la partie en cours fait foi"
  helpers.assertEqual def.coups_joues!, 1, "la partie a bien ete rechargee"
  os.remove "./tests/tmp/go.sav"

-- ===========================================================================
-- 6) Contrat : export/import, dernier coup, joueur au trait
-- ===========================================================================

push helpers.runTest "go : exporter/importer aller-retour conserve tout", ->
  jeu\commencer 9
  def.tap 5, 5
  def.tap 4, 4
  instantane = def.exporter!
  def.tap 3, 3
  helpers.assertEqual def.coups_joues!, 3
  helpers.assertTrue def.importer instantane
  helpers.assertEqual def.coups_joues!, 2
  helpers.assertEqual def.exporter!, instantane, "import/export idempotents"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs d6"

push helpers.runTest "go : rejouer! ∘ coups! = identite (passes compris)", ->
  -- Une partie porte son komi : l'instantane avant le rejeu doit le porter
  -- aussi, sinon la comparaison comparerait deux etats de regles differentes.
  jeu\commencer 9, Go.komi_courant!
  def.tap 5, 5
  base = base_factice!
  def.action_extra "Passer", base
  def.tap 3, 3
  liste = [nom for nom in *def.coups!]
  attendu = def.exporter!
  helpers.assertTrue def.rejouer liste
  helpers.assertEqual table.concat(def.coups!, ","), table.concat liste, ","
  helpers.assertEqual def.exporter!, attendu
  helpers.assertFalse def.rejouer {"e5", "e5"}, "coup illegal detecte"

push helpers.runTest "go : passer s'ecrit dans le journal, un coup aussi", ->
  jeu\commencer 9
  def.tap 5, 5
  base = base_factice!
  def.action_extra "Passer", base
  liste = def.coups!
  helpers.assertEqual #liste, 2
  helpers.assertEqual liste[1], "e5"
  helpers.assertEqual liste[2], "pass"

push helpers.runTest "go : joueur_au_trait suit le moteur", ->
  jeu\commencer 9
  helpers.assertEqual def.joueur_au_trait!, 1, "les noirs commencent"
  def.tap 5, 5
  helpers.assertEqual def.joueur_au_trait!, 2, "trait au blanc"

push helpers.runTest "go : texte d'etat — trait, goban, captures", ->
  jeu\commencer 13
  def.tap 7, 7
  lignes = table.concat def.texte_statut!, "\n"
  helpers.assertTrue lignes\find("blancs jouent", 1, true) ~= nil, "trait aux blancs"
  helpers.assertTrue lignes\find("13", 1, true) ~= nil, "taille du goban"
  helpers.assertTrue lignes\find("Captures : noirs 0, blancs 0", 1, true) ~= nil, "captures"

-- ===========================================================================
-- 7) Regles
-- ===========================================================================

push helpers.runTest "go : le texte de regles existe et est substantiel", ->
  t = Regles.texte "go"
  helpers.assertTrue type(t) == "string", "texte est une chaine"
  helpers.assertTrue #t > 400, "texte > 400 caracteres (#{#t})"
  helpers.assertTrue #t < 2500, "texte < 2500 caracteres (#{#t})"
  helpers.assertTrue type(Regles.titre "go") == "string" and #Regles.titre("go") > 0, "titre non vide"
  for ligne in t\gmatch "[^\n]*"
    helpers.assertTrue #ligne <= 200, "ligne trop longue : #{ligne}"
  for sujet in *{"libertés", "suicide", "Passer", "7,5"}
    helpers.assertTrue t\find(sujet, 1, true) ~= nil, "le texte parle de « #{sujet} »"

-- ===========================================================================
-- 8) Komi configurable (lot 5)
-- ===========================================================================

-- Position a UN point d'ecart : un anneau de 8 pierres-noires ferme au coin
-- un oeil de 5 points (13 points noirs), et 6 pierres blanches dans le grand
-- reste du goban (6 points blancs) : le reste du plateau est dame. Le decompte
-- chinois donne donc 13 contre 6, et c'est le komi qui decide du verdict entre
-- 6,5 (les noirs gagnent) et 7,5 (les blancs gagnent).
construire_position_komi = ->
  jeu\commencer 9
  for {x, y} in *{{1, 2}, {1, 3}, {2, 1}, {3, 1}, {2, 4}, {3, 4}, {4, 2}, {4, 3}}
    poser x, y, 1
  for {x, y} in *{{6, 6}, {6, 7}, {7, 6}, {7, 7}, {6, 8}, {8, 6}}
    poser x, y, 2
  true

-- Reglages memorises du jeu (store injecte en tete de fichier) : la table
-- n'existe qu'apres le premier `Reglages.ouvrir`, on la cree donc ici
-- (c'est la meme table que celle qu'`ouvrir` reutilise).
reglages_go = ->
  chemin = "#{Reglages.repertoire!}/#{Reglages.nom_fichier "go"}"
  store[chemin] = {} unless store[chemin]
  store[chemin]

-- Fait tourner `fn` avec un komi memorise, puis rend la valeur memorisee.
avec_komi = (k, fn) ->
  s = reglages_go!
  avant = s.komi
  s.komi = k
  ok, valeur = pcall fn
  s.komi = avant
  error valeur unless ok
  valeur

push helpers.runTest "go : komi — le reglage decide du verdict (position a 1 point d'ecart)", ->
  construire_position_komi!
  base = base_factice!
  verdict_pour = (k) ->
    avec_komi k, ->
      def.action_extra "Passer", base
      def.action_extra "Passer", base
      v = lignes_verdict def.texte_statut!
      helpers.assertEqual #v, 1, "un seul verdict (komi #{k})"
      v[1]
  helpers.assertTrue verdict_pour(6.5)\find("Noirs gagnent", 1, true) ~= nil,
    "komi 6,5 : les noirs gagnent"
  helpers.assertTrue verdict_pour(7.5)\find("Blancs gagnent", 1, true) ~= nil,
    "komi 7,5 : les blancs gagnent"

push helpers.runTest "go : komi — defaut 7,5, et valeur hors liste rejetee", ->
  helpers.assertEqual Go.KOMI, 7.5, "komi par defaut"
  avec_komi nil, ->
    helpers.assertEqual Go.komi_courant!, 7.5, "sans reglage : 7,5"
  avec_komi 3.5, ->
    helpers.assertEqual Go.komi_courant!, 7.5, "3,5 n'est pas propose : 7,5"
  avec_komi "beaucoup", ->
    helpers.assertEqual Go.komi_courant!, 7.5, "texte illisible : 7,5"

push helpers.runTest "go : komi — le reglage est PERSISTE et repris partout", ->
  s = reglages_go!
  avant = s.komi
  ok, err = pcall ->
    Go.poser_komi 5.5
    helpers.assertEqual s.komi, 5.5, "valeur ecrite dans les reglages"
    helpers.assertEqual Go.komi_courant!, 5.5, "valeur relue"
    construire_position_komi!
    base = base_factice!
    def.action_extra "Passer", base
    def.action_extra "Passer", base
    lignes = table.concat def.texte_statut!, "\n"
    helpers.assertTrue lignes\find("komi 5,5", 1, true) ~= nil,
      "komi affiche dans le texte d'etat (lignes : #{lignes})"
    helpers.assertEqual def.position_ia!.komi, 5.5, "komi transmis au moteur"
    texte = def.convertir_export "sgf", require("bg_partie").nouvelle {jeu: "go", coups: {"e5"}}
    helpers.assertTrue texte\find("KM[5.5]", 1, true) ~= nil,
      "komi dans l'export SGF (texte : #{texte})"
    helpers.assertEqual def.resultat_partie!, "1-0", "13 contre 6 + 5,5 : les noirs"
    s.komi = avant
  s.komi = avant
  error err unless ok

push helpers.runTest "go : le komi fait partie de la partie sauvegardee", ->
  s = reglages_go!
  avant = s.komi
  ok, err = pcall ->
    Go.poser_komi 5.5
    def.nouvelle_partie_humaine!
    helpers.assertEqual Go.komi_partie!, 5.5, "partie neuve : komi du reglage"
    jeu\sauver!
    Go.poser_komi 7.5
    def.charger_sauvegarde!
    helpers.assertEqual Go.komi_partie!, 5.5, "reprise : komi de la partie, pas du reglage"
    Instant = require "bg_partie"
    texte = def.convertir_export "sgf", Instant.nouvelle {jeu: "go", coups: {"e5"}}
    helpers.assertTrue texte\find("KM[5.5]", 1, true) ~= nil,
      "export SGF apres reprise : KM[5.5] (#{texte})"
  os.remove "./tests/tmp/go.sav"
  s.komi = avant
  error err unless ok

push helpers.runTest "go : une sauvegarde sans komi prend le komi courant", ->
  s = reglages_go!
  avant = s.komi
  ok, err = pcall ->
    jeu\commencer 9
    -- Ancien format de go.sav : il s'arrete au plateau, sans ligne « komi ».
    ancien = jeu\exporter!\gsub "\nkomi [^\n]*$", ""
    f = io.open "./tests/tmp/go.sav", "w"
    f\write ancien
    f\close!
    Go.poser_komi 6.5
    def.charger_sauvegarde!
    helpers.assertEqual Go.komi_partie!, 6.5, "ancienne sauvegarde : komi du reglage courant"
  os.remove "./tests/tmp/go.sav"
  s.komi = avant
  error err unless ok

-- ===========================================================================
-- 9) Pierres mortes : marquage facultatif (lot 5)
-- ===========================================================================

-- Fait tourner `fn` avec le reglage « Pierres morts » a `v`, puis rend la
-- valeur memorisee (les reglages sont partages par tous les tests du fichier).
avec_mortes = (v, fn) ->
  s = reglages_go!
  avant = s.mortes
  s.mortes = v
  ok, valeur = pcall fn
  s.mortes = avant
  error valeur unless ok
  valeur

-- Position de marquage : deux groupes noirs, l'un mort (entoure de blanc),
-- l'autre vivant a deux yeux. Terminee par deux passages.
construire_marquage = ->
  jeu\commencer 9
  for {x, y} in *{{1, 2}, {2, 1}, {2, 2}, {1, 3}, {3, 3}, {3, 2}}
    poser x, y, 2
  poser 2, 2, 1
  for {x, y} in *{{5, 4}, {4, 5}, {5, 5}, {5, 6}, {6, 5}}
    poser x, y, 1
  base = base_factice!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  base

-- Liste des pierres marquees, dans un ordre stable.
marques = ->
  liste = {}
  m = Go.liste_morts!
  for {x, y} in *m
    liste[#liste + 1] = "#{x},#{y}"
  table.sort liste
  liste

-- Le marquage est un etat TRANSITOIRE partage par tous les tests du fichier :
-- chaque test de cette section repart d'un marquage vide.
marquage_vide = ->
  Go.vider_marquage!
  true

push helpers.runTest "go : sans le reglage, rien ne change (marquage inactif)", ->
  marquage_vide!
  base = construire_marquage!
  avec_mortes false, ->
    helpers.assertFalse Go.phase_marquage!, "phase de marquage inactive"
    -- Le decompte porte sur le plateau BRUT : le groupe noir (2, 2) compte.
    helpers.assertEqual #Go.liste_morts!, 0, "aucune pierre marquee"
    -- Un tap ne marque rien, et ne pose pas non plus de pierre (partie finie).
    avant = def.coups_joues!
    def.tap 2, 2
    helpers.assertEqual #Go.liste_morts!, 0, "toujours aucune pierre marquee"
    helpers.assertEqual def.coups_joues!, avant, "aucun coup joue"

push helpers.runTest "go : marquage — un tap bascule le GROUPE entier", ->
  marquage_vide!
  base = construire_marquage!
  avec_mortes true, ->
    helpers.assertTrue Go.phase_marquage!, "phase de marquage active"
    helpers.assertEqual #Go.liste_morts!, 0, "rien de marque au depart"
    helpers.assertTrue def.tap 2, 2, "tap sur la pierre morte"
    -- (assertEqual compare avec `!=` : deux tables ne sont JAMAIS egales, on
    -- compare donc la liste elt par elt.)
    m = marques!
    helpers.assertEqual #m, 1, "une seule pierre marquee (#{table.concat m, ' '})"
    helpers.assertEqual m[1], "2,2", "la pierre est marquee"
    helpers.assertTrue def.tap 2, 2, "second tap : on annule"
    helpers.assertEqual #Go.liste_morts!, 0, "plus rien de marque"
    -- Le GROUPE entier : les deux pierres du groupe sont marquees d'un coup.
    jeu\commencer 9
    for x = 1, 3
      poser x, 9, 1
      poser x, 8, 1
    for x = 1, 3
      poser x, 7, 2
    base2 = base_factice!
    def.action_extra "Passer", base2
    def.action_extra "Passer", base2
    def.tap 2, 9
    helpers.assertEqual #Go.liste_morts!, 6, "les 6 pierres du groupe sont marquees"
    helpers.assertFalse def.tap 5, 5, "tap sur une case vide : rien ne change"

push helpers.runTest "go : marquage — le score retire les pierres MARQUEES", ->
  -- Position a oeil + pierres noires (cf. construire_position_komi), komi 6,5 :
  -- sans marquage les NOIRS gagnent 13 a 12,5. Les deux pierres noires du
  -- groupe de (2, 2) sont MORTES : une fois marquees, elles sont retirees du
  -- decompte (13 - 7 = 6) et les BLANCS gagnent — le marquage change donc bien
  -- le verdict, il ne fait pas qu'un detail d'affichage.
  marquage_vide!
  construire_position_komi!
  base = base_factice!
  avec_mortes true, ->
    avec_komi 6.5, ->
      def.action_extra "Passer", base
      def.action_extra "Passer", base
      v = lignes_verdict def.texte_statut!
      helpers.assertEqual #v, 1, "un seul verdict avant marquage"
      helpers.assertTrue v[1]\find("Noirs gagnent", 1, true) ~= nil,
        "sans marquage : les noirs gagnent (ligne : #{v[1]})"
      helpers.assertTrue def.tap 1, 2, "le groupe noir est marque d'un tap"
      -- Le groupe de (2, 2) est le couple (1, 2)-(1, 3) : un tap marque le
      -- GROUPE entier, pas la seule pierre touchee.
      m = Go.liste_morts!
      helpers.assertEqual #m, 2, "les deux pierres du groupe sont marquees"
      for {x, y} in *m
        helpers.assertEqual jeu.plateau[y][x], 1, "la pierre (#{x}, #{y}) est bien noire"
      v = lignes_verdict def.texte_statut!
      helpers.assertEqual #v, 1, "un seul verdict apres marquage"
      helpers.assertTrue v[1]\find("Blancs gagnent", 1, true) ~= nil,
        "une fois marque, les blancs gagnent (ligne : #{v[1]})"
      helpers.assertTrue v[1]\find("Noirs 6", 1, true) ~= nil,
        "les pierres retirees ne comptent plus (ligne : #{v[1]})"
      helpers.assertEqual def.resultat_partie!, "0-1", "resultat de partie 0-1"
      helpers.assertTrue def.tap 1, 2, "second tap : le marquage s'annule"
      helpers.assertEqual #Go.liste_morts!, 0, "plus rien de marque"
      v = lignes_verdict def.texte_statut!
      helpers.assertTrue v[1]\find("Noirs gagnent", 1, true) ~= nil,
        "retour au decompte du plateau brut (ligne : #{v[1]})"
      -- L'annulation passe par l'importeur, qui vide aussi le marquage.
      helpers.assertTrue def.tap 1, 2
      helpers.assertEqual #Go.liste_morts!, 2, "marque"
      def.importer def.exporter!
      helpers.assertEqual #Go.liste_morts!, 0, "l'annulation efface le marquage"

push helpers.runTest "go : marquage — le texte d'etat invite a marquer, UN seul verdict", ->
  marquage_vide!
  construire_marquage!
  avec_mortes true, ->
    lignes = def.texte_statut!
    texte = table.concat lignes, "\n"
    helpers.assertTrue texte\find("Marquez les pierres mortes", 1, true) ~= nil,
      "consigne de marquage (lignes : #{texte})"
    verdicts = lignes_verdict lignes
    helpers.assertEqual #verdicts, 1, "un seul verdict (#{table.concat verdicts, ' | '})"
    -- Le tap marque le GROUPE entier de la pierre touchee : on compare au
    -- groupe rendu par le moteur, sans figer un nombre.
    g = jeu\groupe 1, 2
    helpers.assertTrue def.tap 1, 2, "tap sur la pierre"
    m = Go.liste_morts!
    helpers.assertEqual #m, #g, "le groupe entier est marque (#{table.concat ["" for _ in *g], ' '})"
    texte = table.concat def.texte_statut!, "\n"
    helpers.assertTrue texte\find("#{#m} pierre(s) morte(s)", 1, true) ~= nil,
      "compteur de pierres marquees (lignes : #{texte})"
    verdicts = lignes_verdict def.texte_statut!
    helpers.assertEqual #verdicts, 1, "toujours un seul verdict"

push helpers.runTest "go : marquage — le bouton Estimer est toujours dans la barre, actif seulement en phase de marquage", ->
  marquage_vide!
  base = construire_marquage!
  noms_extras = ->
    liste = {}
    for b in *def.boutons_extra base
      liste[#liste + 1] = b.nom
    liste
  avec_mortes false, ->
    helpers.assertTrue table.concat(noms_extras!, ",")\find("Estimer", 1, true) ~= nil,
      "Estimer toujours present dans la barre"
    helpers.assertFalse def.extra_actif "Estimer", "bouton inactif"
  avec_mortes true, ->
    helpers.assertTrue table.concat(noms_extras!, ",")\find("Estimer", 1, true) ~= nil,
      "phase de marquage : bouton Estimer"
    -- Estimation : la pierre noire entouree est morte, le groupe a deux yeux
    -- reste vivant (tirage deterministe du moteur, cf. test_ai_go).
    helpers.assertTrue def.action_extra("Estimer", base), "estimation effectuee"
    m = marques!
    helpers.assertTrue table.concat(m, ",")\find("2,2", 1, true) ~= nil,
      "la pierre morte est estimee (marques : #{table.concat m, ' '})"
    for cle in *m
      x, y = cle\match "^(%d+),(%d+)$"
      helpers.assertNotEqual jeu.plateau[tonumber y][tonumber x], 0,
        "seule une pierre ESTIMEEe est marquee"

push helpers.runTest "go : marquage — une nouvelle partie l'efface", ->
  marquage_vide!
  construire_marquage!
  avec_mortes true, ->
    def.tap 2, 2
    helpers.assertEqual #Go.liste_morts!, 1, "marque"
    def.nouvelle_partie_humaine!
    helpers.assertEqual #Go.liste_morts!, 0, "nouvelle partie : marquage efface"

-- ===========================================================================
-- 10) Barre : « Estimer » APPARAIT en phase de marquage, et DISPARAIT
-- ===========================================================================
-- La barre n'est reconstruite que sur demande explicite : `def.maj_barre base`
-- (appele par la VRAIE base a chaque `_maj_barre`, cf. test_bg_plateau) rend
-- vrai exactement quand la phase de marquage change depuis le dernier appel.
-- Ici on reproduit ce que fait la base — `if def.maj_barre base then
-- base\rafraichir_barre!` — sur une base factice dont les methodes sont
-- STRICTES (cf. `base_factice` en tete de fichier).

-- Meme position que `construire_marquage`, mais elle rend aussi l'instantane
-- d'AVANT les deux passages : c'est lui que l'annulation restaure, et c'est ce
-- qui fait quitter la phase de marquage.
compter_rafraichir = nil

position_marquage = ->
  jeu\commencer 9
  for {x, y} in *{{1, 2}, {2, 1}, {2, 2}, {1, 3}, {3, 3}, {3, 2}}
    poser x, y, 2
  poser 2, 2, 1
  for {x, y} in *{{5, 4}, {4, 5}, {5, 5}, {5, 6}, {6, 5}}
    poser x, y, 1
  aide = jeu\exporter!
  base = base_factice!
  base.rafraichir_barre = (soi) ->
    assert soi == base, "rafraichir_barre appelé sans self (point au lieu d'un antislash ?)"
    compter_rafraichir!
  def.action_extra "Passer", base
  def.action_extra "Passer", base
  base, aide

-- Les boutons presents dans la barre, lus par leur nom.
noms_barre = (base) ->
  liste = {}
  for b in *def.boutons_extra base
    liste[#liste + 1] = b.nom
  liste

contient = (liste, nom) ->
  for n in *liste
    return true if n == nom
  false

push helpers.runTest "go : extra_actif \"Estimer\" suit la phase de marquage", ->
  marquage_vide!
  base, aide = position_marquage!
  helpers.assertFalse def.extra_actif("Estimer"), "au depart : inactif"
  avec_mortes true, ->
    helpers.assertTrue def.extra_actif("Estimer"), "deux passages : actif"
  jeu\importer aide
  helpers.assertFalse def.extra_actif("Estimer"), "apres annulation : inactif"
  def.nouvelle_partie_humaine!
  helpers.assertFalse def.extra_actif("Estimer"), "nouvelle partie : inactif"
  compter_rafraichir = nil

-- ===========================================================================
-- 11) Komi : la liste des 4 valeurs, et un seul dialogue a l'ecran
-- ===========================================================================
-- On pilote la VRAIE `ouvrir_reglages` de la base (instance a double de
-- `__index = Go.Plateau`), et le faux UIManager est instrumente pour TENIR LA
-- PILE des dialogues affiches : c'est elle qui prouve qu'aucun dialogue ne
-- reste empile.

UI = require "ui/uimanager"
pile_dialogues = {}
show_o, close_o = UI.show, UI.close
UI.show = (soi, w) ->
  assert soi == UI, "UIManager\\show appelé sans self"
  pile_dialogues[#pile_dialogues + 1] = w
  show_o UI, w
UI.close = (soi, w) ->
  assert soi == UI, "UIManager\\close appelé sans self"
  for i = #pile_dialogues, 1, -1
    if pile_dialogues[i] == w
      table.remove pile_dialogues, i
      break
  close_o UI, w

-- Bouton d'un dialogue, cherche par son libelle exact.
bouton = (dialogue, texte) ->
  for ligne in *dialogue.buttons
    for b in *ligne
      return b if b.text == texte
  nil

-- Plateau a double : tout le cycle de vie des reglages est celui de la VRAIE
-- base ; seules la sauvegarde de config, le redessin et le tour sont doubles
-- (ils ne sont pas l'objet du test).
base_reglages = ->
  base = {
    def: def
    config: {machine: false, joueur: 1, niveau: 5, delai: 0.3
             aide: {j1: false, j2: false}}
    appels: {}
  }
  meta = {__index: Go.Plateau}
  setmetatable base, meta
  base.sauver_config = (soi) -> base.appels.sauver_config = true

  base.redessiner = (soi) -> base.appels.redessiner = true
  base.tour = (soi) -> true
  base

push helpers.runTest "go : komi — la liste s'ouvre (liste de LIGNES) et ne laisse qu'un dialogue", ->
  pile_dialogues = {}
  Go.poser_komi 7.5
  base = base_reglages!
  base\ouvrir_reglages!
  helpers.assertEqual #pile_dialogues, 1, "le dialogue des reglages est ouvert"
  -- Le bouton « Komi » est bien la, avec son etat courant.
  b = bouton pile_dialogues[1], "Komi : 7,5"
  helpers.assertTrue b, "ligne « Komi : 7,5 » presente"
  b.callback!
  -- La liste des choix : 4 LIGNES d'UN bouton chacune (ButtonDialog rejette un
  -- bouton pose a plat — cf. le double `ui/widget/buttondialog`).
  helpers.assertEqual #pile_dialogues, 1,
    "le dialogue des reglages a cede la place a la liste, sans doublon"
  choix = pile_dialogues[1]
  helpers.assertTrue choix.modal, "la liste est modale"
  helpers.assertEqual #choix.buttons, 4, "quatre valeurs de komi"
  for i, k in ipairs {0, 5.5, 6.5, 7.5}
    helpers.assertEqual #choix.buttons[i], 1, "ligne #{i} : un seul bouton"
    helpers.assertEqual choix.buttons[i][1].text, "Komi : #{(tostring k)\gsub "%.", ","}",
      "valeur #{i} de la liste"
  -- Choix de 0 : la liste se ferme, le komi est pose, les reglages reviennent —
  -- et il n'y a qu'UN dialogue.
  choix.buttons[1][1].callback!
  helpers.assertEqual #pile_dialogues, 1, "un seul dialogue apres avoir pose le komi"
  helpers.assertEqual Go.komi_courant!, 0, "komi memorise"
  helpers.assertTrue bouton(pile_dialogues[1], "Komi : 0"), "l'etat affiche suit"
  -- Et les reglages se ferment normalement (un seul Escape suffira).
  base\fermer_reglages!
  helpers.assertEqual #pile_dialogues, 0, "plus aucun dialogue"
  Go.poser_komi 7.5

push helpers.runTest "go : « Pierres mortes » ne laisse pas deux dialogues", ->
  pile_dialogues = {}
  s = reglages_go!
  s.mortes = nil
  base = base_reglages!
  base\ouvrir_reglages!
  b = bouton pile_dialogues[1], "[ ] Pierres mortes"
  helpers.assertTrue b, "ligne « Pierres mortes » presente"
  b.callback!
  helpers.assertEqual #pile_dialogues, 1, "un seul dialogue apres la bascule"
  helpers.assertTrue bouton(pile_dialogues[1], "[x] Pierres mortes"), "etat affiche"
  base\fermer_reglages!
  helpers.assertEqual #pile_dialogues, 0, "plus aucun dialogue"
  s = reglages_go!
  s.mortes = nil

os.exit 1 if not helpers.report results
print "All tests passed"

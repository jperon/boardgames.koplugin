-- test/test_bg_plateau.moon
-- Tests purs de la base bg_plateau avec un faux jeu minimal (faux `def`) :
-- disposition, zones tactiles, ouverture, tour de machine, annulation,
-- nouvelle partie, réglages, sauvegarde/reprise, fermeture.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

-- Doubles supplémentaires absents de faux_koreader.
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
-- Geom/GestureRange : le doublon de faux_koreader ne renvoie pas la table
-- construite quand on l'appelle en méthode (Geom\new{...}) : on le corrige.
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
-- TextBoxWidget\setText n'est pas fourni par le doublon générique.
package.loaded["ui/widget/textboxwidget"].setText = ->
-- Le doublon Blitbuffer de faux_koreader ne renvoie qu'une méthode (bug de
-- construction) : on fournit un tampon complet. `free` marque le tampon
-- `libere` (le vrai Blitbuffer de KOReader le libère vraiment) : sert à prouver
-- que l'aperçu de marge RECREE son tampon à chaque redessin.
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: (l, h) ->
    bb = {}
    bb.L = l or 0
    bb.H = h or 0
    bb.fill = (->)
    bb.getWidth = => @L
    bb.getHeight = => @H
    bb.getType = => 1
    bb.paintCircle = (->)
    bb.paintRect = (->)
    bb.setRotation = (->)
    bb.blitFrom = (->)
    bb.rotatedCopy = (deg) =>
      rc = {}
      rc.L = @L
      rc.H = @H
      rc.getWidth = => @L
      rc.getHeight = => @H
      rc.free = (self) -> self.libere = true
      rc.blitFrom = (->)
      rc
    bb.free = (self) -> self.libere = true
    bb
}

-- SpinWidget : double générique (conserve les options passées au
-- constructeur : title_text, value, value_min/max, callback…). Sert au test
-- de la saisie du niveau de difficulté.
package.loaded["ui/widget/spinwidget"] = faux.widget!

-- TextViewer : double générique (conserve les options passées au constructeur,
-- dont title/text/modal). Sert au test de l'action « regles ».
package.loaded["ui/widget/textviewer"] = faux.widget!

-- Faux module de règles injecté AVANT le chargement de bg_plateau. Il imite
-- l'interface Regles.texte/titre nom -> chaîne|nil ; le nom « inconnu » simule
-- un jeu sans texte (-> InfoMessage).
faux_regles = {
  texte: (n) -> if n == "inconnu" then nil else "Texte "..n
  titre: (n) -> if n == "inconnu" then nil else "Règles "..n
}
package.loaded["bg_regles"] = faux_regles

-- bg_analyse_ui n'est PAS chargé pour de vrai : la fabrique d'évaluateur de la
-- base passe par ce double. Comme un vrai moteur (bg_eval_search, bg_eval_uci),
-- il ne répond PAS pendant `evaluer` : le résultat est rendu par un
-- `scheduleIn`, que `pomper` (plus bas) exécute.
demandes_eval = {}
faux_evaluateur = {
  evaluer: (self, demande, rappel) ->
    demandes_eval[#demandes_eval + 1] = {k: demande.k, coups: [c for c in *(demande.coups_uci or {})]}
    faux.UIManager\scheduleIn 0, -> rappel {meilleur: "c1", wp: 0.5, second_wp: nil, terminale: false}
    true
  annuler: (self) ->
    self.annule = true
    true
  fermer: (self) ->
    self.ferme = true
    true
}
package.loaded["bg_analyse_ui"] = {
  creer_evaluateur: (base, opts) -> faux_evaluateur
}

Bg = require "bg_plateau"
Disp = require("bg_disposition").Disposition
Device = require "device"
B = require "bg_ouverture"
Reglages = B.Reglages
Historique = require("bg_historique").Historique

-- Réglages injectés (pas de LuaSettings en test pur).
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
SAV = "./tests/tmp/fauxjeu.sav"
CSAV = "./tests/tmp/fauxjeu_config.sav"

-- ==========================================================================
-- Faux moteur + def minimaux (3x3).
-- ==========================================================================
grille = {}
joueur = 1
dessine_appels = 0
dernier_adv = nil
-- Nombre de controleurs crees : sert a prouver qu'un `tour` relance (donc un
-- nouveau controleur) n'a PAS eu lieu quand la machine rend nil.
adv_crees = 0

reset = ->
  grille = {0,0,0,0,0,0,0,0,0}
  joueur = 1

reset!

creer_adv = ->
  adv = {}
  adv.reflechir = (self, pos, rappel) ->
    self.pos = pos
    self.rappel = rappel
    self
  adv.fermer = (self) ->
    self.ferme = true
  adv.annuler = (self) ->
    self.annule = true
  dernier_adv = adv
  adv_crees += 1
  adv

def = {
  nom: "fauxjeu"
  titre: "Faux jeu"
  colonnes: 3
  lignes: 3
  taille_min_icone: 40
  machine_possible: true
  nouvelle_partie_humaine: -> reset!
  exporter: -> "#{joueur}:" .. table.concat(grille, "")
  importer: (s) ->
    j, cells = s\match "(%d+):(%d*)"
    joueur = tonumber j
    for i = 1, 9
      grille[i] = tonumber cells\sub i, i
    true
  est_finie: -> false
  coups_joues: ->
    n = 0
    n += 1 for v in *grille when v != 0
    n
  dessiner: (bb, u, ctx) -> dessine_appels += 1
  tap: (x, y) ->
    i = (y - 1) * 3 + x
    if grille[i] == 0
      grille[i] = 1
      joueur = 3 - joueur
      true
    else
      false
  texte_statut: -> {"statut #{joueur}"}
  cote_humain: (cfg) -> joueur == cfg.joueur
  a_la_machine: (cfg) -> cfg.machine and joueur == (3 - cfg.joueur)
  position_ia: -> {coup: 1}
  appliquer_coup_machine: (coup, pos) ->
    grille[1] = 2
    joueur = 3 - joueur
    true
  controleur: (niveau, delai) -> creer_adv!
}

Plateau = Bg.BasePlateau.etendre def

construire = (config) ->
  os.remove SAV
  os.remove CSAV
  o = Plateau\new parent: nil
  o\appliquer_config (config or {machine: false, joueur: 1, niveau: 5}), true
  o

-- ==========================================================================
-- Second faux jeu : la difficulté est un NIVEAU ELO (échelle des échecs),
-- pour vérifier que le crochet `def.echelle_niveau` transforme SpinWidget,
-- libellés et valeurs mémorisées sans toucher aux autres jeux.
-- ==========================================================================
def_elo = {k, v for k, v in pairs def}
def_elo.nom = "fauxelo"
def_elo.titre = "Faux échecs"
def_elo.echelle_niveau = B.Ouverture.echelle_elo

PlateauElo = Bg.BasePlateau.etendre def_elo
SAV_ELO = "./tests/tmp/fauxelo.sav"
CSAV_ELO = "./tests/tmp/fauxelo_config.sav"

construire_elo = (config) ->
  os.remove SAV_ELO
  os.remove CSAV_ELO
  o = PlateauElo\new parent: nil
  o\appliquer_config (config or {machine: true, joueur: 2, niveau: 1800}), true
  o

vider_unjoueur_elo = ->
  d = store[Reglages.chemin "fauxelo"]
  if d
    d.un_joueur = nil
    d.couleur = nil

g = (x, y) -> {pos: {x: x, y: y}}

position_case = (o, c, r) ->
  p = o.disposition.plateau
  {x: p.x + (c - 0.5) * o.u, y: p.y + (r - 0.5) * o.u}

results = {}
push = (v) -> results[#results + 1] = v

-- ==========================================================================

push helpers.runTest "init : disposition, tampon, zones tactiles, historique", ->
  o = construire!
  helpers.assertTrue o.disposition and o.disposition.plateau.u > 0
  helpers.assertTrue o.bb, "tampon créé"
  helpers.assertTrue o.barre and #o.barre.boutons == 6, "barre standard + « Parties »"
  -- 1 range tap + 1 range hold sur le plateau, puis 1 par bouton.
  helpers.assertEqual #o.ges_events.Tap, 1 + 6
  helpers.assertEqual #o.ges_events.Hold, 1 + 6
  helpers.assertTrue o.historique, "historique présent"

push helpers.runTest "texte d'état : TextBoxWidget reçoit width = texte.w", ->
  o = construire!
  helpers.assertTrue o.disposition.texte.w > 0, "largeur de texte positive"
  helpers.assertEqual o.texte.width, o.disposition.texte.w, "largeur exacte du rect texte"
  helpers.assertEqual o.texte.height, o.disposition.texte.h, "hauteur bornée à texte.h"
  helpers.assertEqual o.texte.overlap_offset[1], o.disposition.texte.x
  helpers.assertEqual o.texte.overlap_offset[2], o.disposition.texte.y

-- --------------------------------------------------------------------------
-- Minima du texte d'état (def.texte_lignes / def.texte_min_car) : la base les
-- traduit en PIXELS et les TRANSMET à Disposition.calculer (champs
-- `texte_min_h` / `texte_min_w` de la table d'options). Sans ce passage,
-- bg_disposition ne peut pas tenir compte de la place réellement nécessaire au
-- texte d'état — c'est justement ce qui manquait au jeu à colonne d'icônes
-- étroite (rithmomachie). Sans déclaration, les deux valent 0 : comportement
-- historique, aucune disposition ne change.
-- --------------------------------------------------------------------------

-- Appelle `fn` avec `Disposition.calculer` ESPIONNÉ et rend les tables d'options
-- reçues. L'espion est TOUJOURS retiré avant de rendre la main (même si `fn`
-- échoue), pour ne jamais polluer les tests suivants ; l'erreur est relancée.
avec_espion = (fn) ->
  appels = {}
  vrai = Disp.calculer
  Disp.calculer = (opts) ->
    appels[#appels + 1] = opts
    vrai opts
  ok, err = pcall fn
  Disp.calculer = vrai
  error err unless ok
  appels

push helpers.runTest "texte d'état : def.texte_lignes / def.texte_min_car transmis à Disposition", ->
  o = nil
  def.texte_lignes = 5
  def.texte_min_car = 12
  appels = avec_espion -> o = construire!
  -- `def` est PARTAGÉ par les autres tests : remis en état avant les assertions.
  def.texte_lignes = nil
  def.texte_min_car = nil
  d = appels[#appels]
  helpers.assertTrue d, "Disposition.calculer appelé par _recalculer"
  helpers.assertTrue d.texte_min_h > 0, "texte_min_h > 0 avec def.texte_lignes = 5"
  -- 5 lignes de police 20 -> 5 x (1,3 x 20) = 130 dp ; 12 caractères -> 12 x 12
  -- = 144 dp (chasse estimée, cf. TEXTE_CHASSE_DP dans bg_plateau), le tout
  -- mis à l'échelle comme le fait Font:getFace (identité dans le faux écran :
  -- le facteur est relu sur le périphérique, jamais supposé).
  f = Device.screen\scaleBySize 1
  helpers.assertEqual d.texte_min_h, math.floor(5 * 26 * f), "texte_min_h = 5 lignes"
  helpers.assertEqual d.texte_min_w, math.floor(12 * 12 * f), "texte_min_w = 12 caractères"
  -- Les minima sont AUSSI exposés sur l'instance (trace et diagnostic).
  helpers.assertEqual o.texte_min_h, d.texte_min_h, "texte_min_h exposé sur l'instance"
  helpers.assertEqual o.texte_min_w, d.texte_min_w, "texte_min_w exposé sur l'instance"

push helpers.runTest "texte d'état : sans def.texte_lignes, texte_min_h = 0", ->
  o = nil
  def.texte_lignes = nil
  def.texte_min_car = nil
  appels = avec_espion -> o = construire!
  d = appels[#appels]
  helpers.assertEqual d.texte_min_h, 0, "aucune exigence de hauteur par défaut"
  helpers.assertEqual d.texte_min_w, 0, "aucune exigence de largeur par défaut"
  helpers.assertEqual o.texte_min_h, 0, "champ exposé à 0"
  helpers.assertEqual o.texte_min_w, 0, "champ exposé à 0"

push helpers.runTest "onShow : aucun dialogue", ->
  o = construire!
  n = #faux.UIManager.affichages
  o\onShow!
  helpers.assertEqual #faux.UIManager.affichages, n, "onShow n'ouvre aucun dialogue"

push helpers.runTest "ouverture : sans sauvegarde -> nouvelle humaine, reset", ->
  os.remove SAV
  o = setmetatable {}, {__index: Plateau}
  o.def = def
  o.config = {machine: true, joueur: 2, niveau: 7, delai: 0.3}
  o.historique = Historique.nouveau!
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = (cfg, reset) => @_recu = {cfg: cfg, reset: reset}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "plateau remis à zéro"
  helpers.assertEqual o._recu.cfg.machine, false
  helpers.assertEqual o._recu.cfg.joueur, 1

push helpers.runTest "ouverture : sauvegarde non finie -> reprendre sans reset", ->
  f = io.open SAV, "w"
  f\write "2:100000000"
  f\close!
  o = setmetatable {}, {__index: Plateau}
  o.def = def
  o.config = {machine: true, joueur: 2, niveau: 7, delai: 0.3}
  o.historique = Historique.nouveau!
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = (cfg, reset) => @_recu = {cfg: cfg, reset: reset}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, false, "plateau conservé"
  helpers.assertTrue o._recu.cfg == o.config, "config reprise"
  os.remove SAV

-- Vide les réglages « un joueur » / couleur du faux jeu.
vider_unjoueur = ->
  store[Reglages.chemin "fauxjeu"].un_joueur = nil
  store[Reglages.chemin "fauxjeu"].couleur = nil

-- -- Lancement : règle de « Un joueur » -------------------------------------
-- Plateau nu (appliquer_config doublé) prêt pour demarrer_ouverture.
plateau_ouverture = ->
  o = setmetatable {}, {__index: Plateau}
  o.def = def
  o.config = {machine: true, joueur: 2, niveau: 7, delai: 0.3}
  o.historique = Historique.nouveau!
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = (cfg, reset) => @_recu = {cfg: cfg, reset: reset}
  o

push helpers.runTest "ouverture sans partie : « Un joueur » décoché silencieusement et persisté", ->
  os.remove SAV
  Reglages.sauver "fauxjeu", {un_joueur: true, couleur: "noirs"}
  n = #faux.UIManager.affichages
  o = plateau_ouverture!
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "partie neuve"
  helpers.assertEqual o._recu.cfg.machine, false, "deux joueurs"
  helpers.assertEqual o._recu.cfg.joueur, 2, "couleur mémorisée reprise"
  r = Reglages.charger "fauxjeu"
  helpers.assertEqual r.un_joueur, false, "un_joueur persisté à faux"
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ni message"
  vider_unjoueur!

push helpers.runTest "ouverture avec partie finie : « Un joueur » décoché", ->
  f = io.open SAV, "w"
  f\write "2:100000000"
  f\close!
  def.est_finie = -> true
  Reglages.sauver "fauxjeu", {un_joueur: true}
  n = #faux.UIManager.affichages
  o = plateau_ouverture!
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "partie neuve"
  helpers.assertEqual o._recu.cfg.machine, false, "deux joueurs"
  helpers.assertEqual Reglages.charger("fauxjeu").un_joueur, false, "persisté à faux"
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ni message"
  def.est_finie = -> false
  os.remove SAV
  vider_unjoueur!

push helpers.runTest "ouverture avec partie en cours contre la machine : réglages resynchronisés", ->
  f = io.open SAV, "w"
  f\write "2:100000000"
  f\close!
  Reglages.sauver "fauxjeu", {un_joueur: false, couleur: "blancs"}
  o = plateau_ouverture!
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, false, "partie reprise"
  helpers.assertTrue o._recu.cfg.machine, "partie contre la machine"
  r = Reglages.charger "fauxjeu"
  helpers.assertEqual r.un_joueur, true, "« Un joueur » resynchronisé (coché)"
  helpers.assertEqual r.couleur, "noirs", "couleur = celle de l'humain"
  os.remove SAV
  vider_unjoueur!

-- -- Bouton « Nouvelle partie » : lancement direct ----------------------------

push helpers.runTest "bouton : un joueur + noirs + niveau 3 -> partie lancée directement", ->
  vider_unjoueur!
  o = construire {machine: false, joueur: 1, niveau: 5}
  -- Réglages posés APRÈS la construction : celle-ci lance demarrer_ouverture,
  -- qui décoche « Un joueur » faute de partie en cours.
  Reglages.sauver "fauxjeu", {un_joueur: true, couleur: "noirs", niveau: 3}
  grille = {1,1,0,0,0,0,0,0,0}
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual #faux.UIManager.affichages, 1, "seule la ConfirmBox est affichée"
  faux.UIManager.affichages[#faux.UIManager.affichages].ok_callback!
  helpers.assertEqual o.config.machine, true, "contre la machine"
  helpers.assertEqual o.config.joueur, 2, "l'humain prend les noirs"
  helpers.assertEqual o.config.niveau, 3, "niveau configuré"
  helpers.assertTrue o.machine_reflechit, "la machine réfléchit (humain = noirs)"
  helpers.assertEqual table.concat(grille, ""), "000000000", "partie remise à neuf"
  vider_unjoueur!

push helpers.runTest "bouton : deux joueurs -> partie lancée directement", ->
  vider_unjoueur!
  Reglages.sauver "fauxjeu", {un_joueur: false, couleur: "blancs", niveau: 5}
  o = construire {machine: false, joueur: 1, niveau: 5}
  grille = {0,0,0,0,0,0,0,0,0}
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue sans coup joué"
  helpers.assertEqual o.config.machine, false, "deux joueurs"
  helpers.assertEqual o.config.joueur, 1, "blancs"
  helpers.assertEqual o.config.niveau, 5
  vider_unjoueur!

push helpers.runTest "bouton : couleur « hasard » -> camp tiré à chaque partie", ->
  vider_unjoueur!
  o = construire {machine: false, joueur: 1, niveau: 5}
  Reglages.sauver "fauxjeu", {un_joueur: true, couleur: "hasard", niveau: 5}
  vrai_random = math.random
  restantes = {2, 1}
  math.random = ->
    tire = restantes[1]
    restantes = [t for t in *restantes when t != tire]
    tire or vrai_random 1, 2
  grille = {0,0,0,0,0,0,0,0,0}
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual o.config.joueur, 2, "premier tirage : noirs"
  grille = {1,0,0,0,0,0,0,0,0}
  o\ouvrir_nouvelle_partie!
  faux.UIManager.affichages[#faux.UIManager.affichages].ok_callback!
  helpers.assertEqual o.config.joueur, 1, "second tirage : blancs (tirage à chaque partie)"
  math.random = vrai_random
  vider_unjoueur!

push helpers.runTest "bouton : avant_dialogue précède le démarrage (contrat inchangé)", ->
  vider_unjoueur!
  recu = nil
  def.avant_dialogue = (demarrer) -> recu = demarrer
  o = construire {machine: false, joueur: 1, niveau: 5}
  Reglages.sauver "fauxjeu", {un_joueur: false, couleur: "blancs", niveau: 5}
  o\ouvrir_nouvelle_partie!
  helpers.assertTrue recu, "avant_dialogue appelé avant le démarrage"
  o.config.niveau = 9
  recu!
  helpers.assertEqual o.config.niveau, 5, "démarrage via la fonction transmise"
  def.avant_dialogue = nil
  vider_unjoueur!

push helpers.runTest "tap plateau : déf.tap appelé, historique + sauvegarde", ->
  o = construire {machine: false, joueur: 1, niveau: 5}
  avant = def.exporter!
  p = position_case o, 1, 1
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  helpers.assertNotEqual def.exporter!, avant, "état modifié"
  helpers.assertEqual #o.historique.t, 1, "instantané empilé"
  helpers.assertEqual o.barre.boutons[2].actif, true, "Annuler actif après un coup"

-- Cadre racine : le vrai FrameContainer décale son enfant de bordersize +
-- padding (margin = 0). Or les coordonnées de `disposition.plateau` sont
-- celles des taps : si le dessin est décalé, un tap à l'intérieur d'une case
-- dessinée n'est pas interprété comme cette case.
push helpers.runTest "cadre racine : dessin non décalé, taps alignés sur chaque case", ->
  o = construire!
  cadre = o[1]
  helpers.assertTrue cadre, "cadre racine présent"
  -- Le double enregistre où l'enfant est effectivement peint.
  cadre\paintTo nil, 0, 0
  helpers.assertEqual cadre.enfant_x, 0, "décalage horizontal du dessin nul"
  helpers.assertEqual cadre.enfant_y, 0, "décalage vertical du dessin nul"
  p = o.disposition.plateau
  for r = 1, o.def.lignes
    for c = 1, o.def.colonnes
      -- Centre de la case TELLE QUE DESSINÉE (décalage du cadre inclus).
      centre = {
        x: p.x + cadre.decalage_x + (c - 0.5) * o.u
        y: p.y + cadre.decalage_y + (r - 0.5) * o.u
      }
      {cm, rm} = o\vers_case centre.x, centre.y
      helpers.assertEqual "#{cm},#{rm}", "#{c},#{r}", "centre de la case #{c},#{r}"
      -- 2 px à l'intérieur du coin haut-gauche de cette case dessinée.
      coin = {
        x: p.x + cadre.decalage_x + (c - 1) * o.u + 2
        y: p.y + cadre.decalage_y + (r - 1) * o.u + 2
      }
      {cm, rm} = o\vers_case coin.x, coin.y
      helpers.assertEqual "#{cm},#{rm}", "#{c},#{r}", "coin haut-gauche de la case #{c},#{r}"

push helpers.runTest "tap hors plateau et hors barre : ignoré", ->
  o = construire!
  avant = def.exporter!
  o\onTap nil, {pos: {x: 1, y: 1}}
  helpers.assertEqual def.exporter!, avant
  helpers.assertEqual #o.historique.t, 0

push helpers.runTest "taps bloqués pendant la réflexion de la machine", ->
  o = construire {machine: true, joueur: 1, niveau: 5}
  joueur = 2  -- au tour de la machine
  o.machine_reflechit = true
  avant = def.exporter!
  p = position_case o, 2, 2
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  helpers.assertEqual def.exporter!, avant, "tap ignoré pendant la réflexion"

push helpers.runTest "tour machine : contrôleur créé, position_ia, puis réponse", ->
  o = construire {machine: true, joueur: 1, niveau: 5}
  joueur = 2
  o\jouer_coup_machine!
  helpers.assertTrue o.machine_reflechit, "réflexion en cours"
  helpers.assertTrue o.adversaire == dernier_adv, "contrôleur en place"
  helpers.assertTrue dernier_adv.pos, "position_ia transmise"
  -- La machine rend son coup.
  dernier_adv.rappel 1
  helpers.assertFalse o.machine_reflechit, "réflexion terminée"
  helpers.assertEqual o.adversaire, nil, "contrôleur fermé"
  helpers.assertEqual grille[1], 2, "coup appliqué"
  helpers.assertEqual #o.historique.t, 1, "instantané machine empilé"

-- La machine rend nil (« aucun coup »). Avant correction, la base empilait
-- quand meme l'historique et rappelait `tour` : la machine, toujours au
-- trait, etait relancee toutes les 150 ms sans fin (journal : des dizaines de
-- « machine sans coup »), avec un historique d'annulation qui grossissait.
push helpers.runTest "machine sans coup : ni historique empilé, ni tour relancé", ->
  o = construire {machine: true, joueur: 1, niveau: 5}
  joueur = 2
  -- Le def du test applique toujours un coup : on le remplace le temps du
  -- test par une version qui, comme un vrai jeu, pose un message et n'a rien
  -- joue quand le coup est nil.
  vrai_appliquer = def.appliquer_coup_machine
  vrai_tour = o.tour
  appele = false
  def.appliquer_coup_machine = (coup, pos) ->
    appele = true
    if coup
      grille[1] = 2
      joueur = 3 - joueur
    true
  tours = 0
  o.tour = (self) ->
    tours += 1
    vrai_tour self
  o\jouer_coup_machine!
  helpers.assertTrue o.machine_reflechit, "réflexion en cours"
  -- La machine ne trouve rien.
  dernier_adv.rappel nil
  def.appliquer_coup_machine = vrai_appliquer
  o.tour = vrai_tour
  helpers.assertTrue appele, "def.appliquer_coup_machine appelé (message posé)"
  helpers.assertFalse o.machine_reflechit, "réflexion terminée"
  helpers.assertEqual o.adversaire, nil, "contrôleur fermé"
  helpers.assertEqual #o.historique.t, 0, "rien n'est empilé dans l'historique"
  helpers.assertEqual tours, 0, "`tour` n'est pas relancé (pas de boucle)"

push helpers.runTest "annuler contre la machine : retire la paire", ->
  o = construire {machine: true, joueur: 1, niveau: 5}
  joueur = 1
  -- coup humain
  p = position_case o, 1, 1
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  -- réponse machine
  dernier_adv.rappel 1
  n1 = o\coups_joues!
  helpers.assertTrue n1 >= 1
  o\annuler!
  -- retour à la position avant le coup humain
  helpers.assertEqual o\coups_joues!, 0, "paire retirée"
  helpers.assertEqual #o.historique.t, 0

push helpers.runTest "annuler pendant la réflexion : annule le calcul, retire le coup humain", ->
  o = construire {machine: true, joueur: 1, niveau: 5}
  joueur = 1
  p = position_case o, 1, 1
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  helpers.assertTrue o.machine_reflechit, "machine en train de réfléchir"
  o\annuler!
  helpers.assertFalse o.machine_reflechit, "réflexion annulée"
  helpers.assertEqual o\coups_joues!, 0, "coup humain retiré"
  helpers.assertTrue dernier_adv.annule, "contrôleur annulé"

push helpers.runTest "annuler à deux joueurs : retire un coup", ->
  o = construire {machine: false, joueur: 1, niveau: 5}
  p = position_case o, 1, 1
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  helpers.assertEqual #o.historique.t, 1
  o\annuler!
  helpers.assertEqual #o.historique.t, 0
  helpers.assertEqual o\coups_joues!, 0

push helpers.runTest "nouvelle partie : confirmation d'abandon conservée", ->
  o = construire!
  grille = {1,1,0,0,0,0,0,0,0}
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d.modal, "ConfirmBox modale"
  helpers.assertEqual d.text, "Abandonner la partie en cours ?"
  helpers.assertEqual #faux.UIManager.affichages, 1, "rien d'autre avant confirmation"
  helpers.assertTrue grille[1] == 1, "partie encore intacte"
  d.ok_callback!
  helpers.assertEqual grille[1], 0, "partie abandonnée puis remise à neuf"

push helpers.runTest "nouvelle partie : pas de confirmation si aucun coup", ->
  o = construire!
  grille = {0,0,0,0,0,0,0,0,0}
  faux.UIManager.affichages = {}
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucune fenêtre"

-- Cherche un bouton par son libellé exact dans un ButtonDialog.
bouton = (dialogue, texte) ->
  for ligne in *dialogue.buttons
    for b in *ligne
      return b if b.text == texte
  nil

dernier_dialogue = -> faux.UIManager.affichages[#faux.UIManager.affichages]

-- Ouvre les réglages et rend le dialogue principal (modal) ouvert.
ouvrir_reglages = (o) ->
  faux.UIManager.affichages = {}
  o\action_bouton "reglages"
  d = dernier_dialogue!
  helpers.assertTrue d.modal, "dialogue Réglages modal"
  d

dernier_dialogue = -> faux.UIManager.affichages[#faux.UIManager.affichages]

push helpers.runTest "réglages : « Un joueur » décoché par défaut, lignes conditionnelles", ->
  vider_unjoueur!
  o = construire {machine: false, joueur: 1, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertEqual d.buttons[1][1].text, "[ ] Un joueur", "case décochée en tête de liste"
  helpers.assertEqual bouton(d, "[x] Un joueur"), nil
  helpers.assertEqual bouton(d, "Couleur : blancs"), nil, "pas de ligne couleur à deux joueurs"
  helpers.assertEqual bouton(d, "Niveau : 5"), nil, "pas de ligne niveau à deux joueurs"
  helpers.assertTrue bouton(d, "Délai de la machine : 0,3 s"), "ligne délai présente"
  -- Les lignes conditionnelles apparaissent une fois cochées.
  bouton(d, "[ ] Un joueur").callback!
  d2 = dernier_dialogue!
  helpers.assertEqual d2.buttons[1][1].text, "[x] Un joueur", "état affiché après bascule"
  helpers.assertTrue bouton(d2, "Couleur : blancs"), "ligne couleur contre la machine"
  helpers.assertTrue bouton(d2, "Niveau : 5"), "ligne niveau contre la machine"
  vider_unjoueur!

-- Lignes du jeu : `def.reglages_extra (base)` est appele en FONCTION SIMPLE
-- par la base et rend une liste de LIGNES de boutons, ajoutees apres les
-- reglages communs. `recu` note l'argument recu pour le controler.
recu = nil
reglages_extra_faux = (base) ->
  recu = base
  {
    {{text: "Komi : 7,5", callback: -> nil}}
    {{text: "[ ] Pierres mortes", callback: -> nil}}
  }

-- Le corps est dans un pcall : def.reglages_extra est toujours retire, meme
-- en cas d'echec, sinon tous les reglages suivants seraient pollues.
verifier_reglages_extra = ->
  vider_unjoueur!
  def.reglages_extra = reglages_extra_faux
  recu = nil
  ok, err = pcall ->
    o = construire {machine: false, joueur: 1, niveau: 5}
    d = ouvrir_reglages o
    helpers.assertEqual recu, o, "le jeu recoit la base en argument"
    helpers.assertTrue bouton(d, "Komi : 7,5"), "ligne propre au jeu presente"
    helpers.assertTrue bouton(d, "[ ] Pierres mortes"), "les deux lignes propres"
    helpers.assertEqual d.buttons[#d.buttons][1].text, "[ ] Pierres mortes",
      "les reglages propres viennent APRES les communs"
    helpers.assertTrue bouton(d, "Taille des icônes"), "les reglages communs restent"
  def.reglages_extra = nil
  o2 = construire {machine: false, joueur: 1, niveau: 5}
  d2 = ouvrir_reglages o2
  helpers.assertEqual bouton(d2, "Komi : 7,5"), nil, "aucune ligne propre sans def.reglages_extra"
  vider_unjoueur!
  error err if not ok
  true

push helpers.runTest "réglages : def.reglages_extra ajoute les lignes PROPRES au jeu", ->
  verifier_reglages_extra!

push helpers.runTest "réglages : « Un joueur » absente quand machine_possible est faux", ->
  vider_unjoueur!
  def.machine_possible = false
  o = construire {machine: false, joueur: 1, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertEqual bouton(d, "[ ] Un joueur"), nil, "aucune ligne « Un joueur »"
  helpers.assertTrue bouton(d, "Mouvements possibles…"), "les autres réglages restent"
  def.machine_possible = true
  vider_unjoueur!

push helpers.runTest "réglages : cocher « Un joueur » -> machine, camp du réglage, relance", ->
  vider_unjoueur!
  Reglages.sauver "fauxjeu", {couleur: "noirs"}
  reset!
  adv_crees = 0
  o = construire {machine: false, joueur: 1, niveau: 5}
  d = ouvrir_reglages o
  bouton(d, "[ ] Un joueur").callback!
  helpers.assertEqual o.config.machine, true, "config.machine positionné"
  helpers.assertEqual o.config.joueur, 2, "l'humain prend les noirs"
  helpers.assertTrue o.machine_reflechit, "la machine a été lancée (coup au trait adverse)"
  helpers.assertTrue adv_crees > 0, "un contrôleur a été créé"
  r = Reglages.charger "fauxjeu"
  helpers.assertEqual r.un_joueur, true, "un_joueur persisté"
  -- Le fichier de config de la partie porte aussi machine = 1.
  f = io.open CSAV, "r"
  ligne = f\read!
  f\close!
  helpers.assertTrue ligne\match("^1 2"), "config de partie écrite avec la machine"
  vider_unjoueur!

push helpers.runTest "réglages : décocher « Un joueur » -> machine coupée, réflexion annulée", ->
  vider_unjoueur!
  reset!
  o = construire {machine: true, joueur: 2, niveau: 5}
  adv = creer_adv!
  o.adversaire = adv
  o.machine_reflechit = true
  d = ouvrir_reglages o
  helpers.assertEqual d.buttons[1][1].text, "[x] Un joueur", "case cochée"
  bouton(d, "[x] Un joueur").callback!
  helpers.assertEqual o.config.machine, false, "config.machine(positionné à faux)"
  helpers.assertEqual o.machine_reflechit, false, "réflexion annulée"
  helpers.assertEqual adv.annule, true, "l'adversaire a été annulé"
  r = Reglages.charger "fauxjeu"
  helpers.assertEqual r.un_joueur, false, "un_joueur persisté (false)"
  vider_unjoueur!

push helpers.runTest "réglages : couleur — choix persisté, camps d'une partie inchangés", ->
  vider_unjoueur!
  o = construire {machine: true, joueur: 2, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertEqual bouton(d, "Couleur : blancs").text, "Couleur : blancs"
  bouton(d, "Couleur : blancs").callback!
  d2 = dernier_dialogue!
  helpers.assertTrue d2.modal, "étape couleur modal"
  helpers.assertEqual #d2.buttons, 3, "trois choix"
  helpers.assertEqual d2.buttons[1][1].text, "Blancs"
  helpers.assertEqual d2.buttons[2][1].text, "Noirs"
  helpers.assertEqual d2.buttons[3][1].text, "Hasard"
  d2.buttons[2][1].callback!
  d3 = dernier_dialogue!
  helpers.assertEqual bouton(d3, "Couleur : noirs").text, "Couleur : noirs", "libellé à jour"
  helpers.assertEqual o.config.joueur, 2, "les camps de la partie en cours ne bougent pas"
  helpers.assertEqual Reglages.charger("fauxjeu").couleur, "noirs", "couleur persistée"
  vider_unjoueur!

push helpers.runTest "réglages : niveau saisi au SpinWidget (1..10), persisté", ->
  vider_unjoueur!
  o = construire {machine: true, joueur: 2, niveau: 5}
  d = ouvrir_reglages o
  bouton(d, "Niveau : 5").callback!
  sw = dernier_dialogue!
  helpers.assertEqual sw.title_text, "Niveau de difficulté"
  helpers.assertEqual sw.value, 5, "valeur courante proposée"
  helpers.assertEqual sw.value_min, 1
  helpers.assertEqual sw.value_max, 10
  helpers.assertTrue sw.modal, "SpinWidget modal"
  sw.value = 7
  sw.callback sw
  d2 = dernier_dialogue!
  helpers.assertEqual o.config.niveau, 7, "niveau appliqué"
  helpers.assertTrue bouton(d2, "Niveau : 7"), "libellé à jour"
  helpers.assertEqual Reglages.charger("fauxjeu").niveau, 7, "niveau persisté"
  -- Valeur hors plage bornée.
  bouton(d2, "Niveau : 7").callback!
  sw = dernier_dialogue!
  sw.value = 42
  sw.callback sw
  helpers.assertEqual o.config.niveau, 10, "borne à 10"
  vider_unjoueur!

push helpers.runTest "échelle Elo : SpinWidget 1350..2850 par pas de 50, libellé « Elo : 1800 »", ->
  vider_unjoueur_elo!
  o = construire_elo!
  helpers.assertEqual o.config.niveau, 1800, "défaut de l'échelle appliqué"
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "Elo : 1800"), "libellé du bouton avec le libellé de l'échelle"
  bouton(d, "Elo : 1800").callback!
  sw = dernier_dialogue!
  helpers.assertEqual sw.value, 1800, "valeur courante proposée"
  helpers.assertEqual sw.value_min, 1350
  helpers.assertEqual sw.value_max, 2850
  helpers.assertEqual sw.value_step, 50
  helpers.assertEqual sw.value_hold_step, 100, "appui long = un pas double"
  sw.value = 2400
  sw.callback sw
  helpers.assertEqual o.config.niveau, 2400, "niveau Elo appliqué"
  helpers.assertEqual Reglages.charger("fauxelo").niveau, 2400, "niveau Elo persisté"
  d2 = dernier_dialogue!
  helpers.assertTrue bouton(d2, "Elo : 2400"), "libellé à jour"
  vider_unjoueur_elo!

push helpers.runTest "échelle Elo : un niveau mémorisé 5 (ancienne échelle) retombe sur 1800", ->
  Reglages.sauver "fauxelo", {niveau: 5}
  o = construire_elo {machine: true, joueur: 2}
  helpers.assertEqual o.config.niveau, 1800, "5 hors échelle -> défaut de l'échelle"
  Reglages.sauver "fauxelo", {niveau: 1823}
  o = construire_elo {machine: true, joueur: 2}
  helpers.assertEqual o.config.niveau, 1800, "arrondi au pas de 50"
  Reglages.sauver "fauxelo", {niveau: 2500}
  o = construire_elo {machine: true, joueur: 2}
  helpers.assertEqual o.config.niveau, 2500, "valeur dans l'échelle conservée"
  vider_unjoueur_elo!

push helpers.runTest "échelle Elo : en-tête d'archive « Machine (Elo 1800) »", ->
  vider_unjoueur_elo!
  o = construire_elo!
  e = o\entetes_partie!
  helpers.assertEqual e.blancs, "Machine (Elo 1800)", "en-tête de la machine avec le libellé Elo"
  helpers.assertEqual e.noirs, "Humain"
  o.config.niveau = 2400
  e = o\entetes_partie!
  helpers.assertEqual e.blancs, "Machine (Elo 2400)"
  o.config.joueur = 1
  e = o\entetes_partie!
  helpers.assertEqual e.noirs, "Machine (Elo 2400)", "en-tête suivant le camp de l'humain"
  vider_unjoueur_elo!

push helpers.runTest "réglages : délai de la machine, bouton dédié (3 choix)", ->
  vider_unjoueur!
  o = construire {machine: true, joueur: 2, niveau: 5}
  o.config.delai = 0.3
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "Délai de la machine : 0,3 s"), "libellé du délai"
  bouton(d, "Délai de la machine : 0,3 s").callback!
  d2 = dernier_dialogue!
  helpers.assertTrue d2.modal
  helpers.assertEqual #d2.buttons, 3, "les trois choix historiques"
  helpers.assertEqual d2.buttons[1][1].text, "Reponse immediate"
  helpers.assertEqual d2.buttons[2][1].text, "Reponse apres 0,3 s"
  helpers.assertEqual d2.buttons[3][1].text, "Reponse apres 1 s"
  d2.buttons[3][1].callback!
  d3 = dernier_dialogue!
  helpers.assertEqual o.config.delai, 1, "délai appliqué"
  helpers.assertTrue bouton(d3, "Délai de la machine : 1 s"), "libellé à jour"
  helpers.assertEqual Reglages.charger("fauxjeu").delai, 1, "délai persisté"
  vider_unjoueur!

-- Dialogue Réglages : nouvelle entrée « Mouvements possibles… » (boutons par
-- joueur, bascule persistee, redessin et reouverture de l'etape).
push helpers.runTest "réglages : « Mouvements possibles… » contre la machine (un bouton)", ->
  store[Reglages.chemin "fauxjeu"].aide = nil
  o = construire {machine: true, joueur: 2, niveau: 5}
  faux.UIManager.affichages = {}
  o\action_bouton "reglages"
  d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  entree = nil
  for ligne in *d1.buttons
    for b in *ligne
      entree = b if b.text == "Mouvements possibles…"
  helpers.assertTrue entree, "entrée « Mouvements possibles… » présente"
  helpers.assertEqual d1.buttons[1][1].text, "[x] Un joueur", "« Un joueur » en tête de liste"
  vider_unjoueur!
  entree.callback!
  d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d2.modal, "étape modal"
  helpers.assertEqual #d2.buttons, 1, "une seule ligne"
  helpers.assertEqual #d2.buttons[1], 1, "un seul bouton contre la machine"
  helpers.assertEqual d2.buttons[1][1].text, "Afficher mes mouvements possibles : non", "état initial"
  d2.buttons[1][1].callback!
  d3 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual d3.buttons[1][1].text, "Afficher mes mouvements possibles : oui", "étape rouverte, état bascule"
  helpers.assertEqual o.config.aide.j2, true, "config mise à jour côté joueur humain"
  r = Reglages.charger "fauxjeu"
  helpers.assertEqual r.aide.j2, true, "réglage persisté"
  -- Un second plateau lit la valeur persistée.
  o2 = construire {machine: true, joueur: 2, niveau: 5}
  helpers.assertEqual o2\ctx!.aide, true, "repris au démarrage"
  o2.config.aide = {j1: false, j2: false}
  store[Reglages.chemin "fauxjeu"].aide = nil if store[Reglages.chemin "fauxjeu"]

push helpers.runTest "réglages : « Mouvements possibles… » à deux joueurs (deux boutons)", ->
  store[Reglages.chemin "fauxjeu"].aide = nil
  o = construire {machine: false, joueur: 1, niveau: 5}
  faux.UIManager.affichages = {}
  o\action_bouton "reglages"
  d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  entree = nil
  for ligne in *d1.buttons
    for b in *ligne
      entree = b if b.text == "Mouvements possibles…"
  helpers.assertTrue entree, "entrée présente"
  entree.callback!
  d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual #d2.buttons, 2, "deux lignes"
  helpers.assertEqual #d2.buttons[1], 1, "une ligne par camp"
  helpers.assertEqual #d2.buttons[2], 1, "une ligne par camp"
  helpers.assertEqual d2.buttons[1][1].text, "Blancs : non"
  helpers.assertEqual d2.buttons[2][1].text, "Noirs : non"
  d2.buttons[1][1].callback!
  d3 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual d3.buttons[1][1].text, "Blancs : oui", "les blancs activés"
  helpers.assertEqual d3.buttons[2][1].text, "Noirs : non", "les noirs inchangés"
  helpers.assertEqual o.config.aide.j1, true, "config mise à jour côté blancs"
  r = Reglages.charger "fauxjeu"
  helpers.assertEqual r.aide.j1, true, "réglage persisté (blancs)"
  helpers.assertEqual r.aide.j2, false, "réglage persisté (noirs)"
  d3.buttons[2][1].callback!
  d4 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual d4.buttons[1][1].text, "Blancs : oui", "les blancs toujours activés"
  helpers.assertEqual d4.buttons[2][1].text, "Noirs : oui", "les noirs activés"
  r2 = Reglages.charger "fauxjeu"
  helpers.assertEqual r2.aide.j1, true
  helpers.assertEqual r2.aide.j2, true
  store[Reglages.chemin "fauxjeu"].aide = nil

push helpers.runTest "sauvegarde config : format compatible (machine joueur niveau delai)", ->
  o = construire {machine: true, joueur: 2, niveau: 8}
  o\sauver_config!
  f = io.open CSAV, "r"
  ligne = f\read!
  f\close!
  machine, j, niv = ligne\match "(%d+)%s+(%d+)%s+(%d+)"
  helpers.assertEqual machine, "1"
  helpers.assertEqual j, "2"
  helpers.assertEqual niv, "8"

push helpers.runTest "onCloseWidget : zones tactiles vidées, réflexion annulée", ->
  o = construire {machine: true, joueur: 1, niveau: 5}
  joueur = 2
  o\jouer_coup_machine!
  helpers.assertTrue o.machine_reflechit
  o\onCloseWidget!
  helpers.assertEqual #o.ges_events, 0
  helpers.assertFalse o.machine_reflechit
  helpers.assertTrue dernier_adv.ferme

-- Orientation = rotation de 180° : le coin haut-gauche de l'écran est la case
-- moteur (colonnes, lignes), pas (1, lignes) (symétrie par les seules lignes).
push helpers.runTest "orientation : plateau retourné pour le second joueur", ->
  def.orientation = (cfg) -> cfg.joueur == 2
  o = construire {machine: false, joueur: 2, niveau: 5}
  p = o.disposition.plateau
  {c, r} = o\vers_case p.x + 0.5 * o.u, p.y + 0.5 * o.u
  helpers.assertEqual c, def.colonnes, "colonne renversée aussi"
  helpers.assertEqual r, def.lignes, "ligne renversée"
  -- Coin bas-droit de l'écran -> case moteur (1, 1).
  {c2, r2} = o\vers_case p.x + o.disposition.plateau.w - 0.5 * o.u, p.y + p.h - 0.5 * o.u
  helpers.assertEqual c2, 1
  helpers.assertEqual r2, 1
  -- Sans orientation, rien ne bouge.
  def.orientation = nil
  o2 = construire {machine: false, joueur: 1, niveau: 5}
  helpers.assertFalse o2.orien
  {c3, r3} = o2\vers_case o2.disposition.plateau.x + 0.5 * o2.u, o2.disposition.plateau.y + 0.5 * o2.u
  helpers.assertEqual "#{c3},#{r3}", "1,1", "orientation fausse : coordonnées écran"

-- Revue ciblée : sur 10x10, une symétrie par les seules lignes casserait la
-- parité des cases sombres ; la rotation de 180° la conserve.
push helpers.runTest "orientation : rotation 180° sur 10x10 (parité conservée)", ->
  def10 = {
    nom: "fauxjeu10"
    titre: "Faux jeu 10x10"
    colonnes: 10
    lignes: 10
    taille_min_icone: 40
    machine_possible: false
    orientation: (cfg) -> cfg.joueur == 2
    nouvelle_partie_humaine: -> true
    exporter: -> "0"
    importer: (s) -> true
    est_finie: -> false
    coups_joues: -> 0
    dessiner: (bb, u, ctx) -> true
    tap: (x, y) -> true
    texte_statut: -> {"statut"}
    cote_humain: (cfg) -> true
    a_la_machine: (cfg) -> false
    position_ia: -> {coup: 1}
    appliquer_coup_machine: (coup, pos) -> true
  }
  Plateau10 = Bg.BasePlateau.etendre def10
  o = Plateau10\new parent: nil
  o\appliquer_config {machine: false, joueur: 2, niveau: 5}, true
  helpers.assertTrue o.orien, "plateau retourné"
  p = o.disposition.plateau
  for r = 1, 10
    for c = 1, 10
      {cm, rm} = o\vers_case p.x + (c - 0.5) * o.u, p.y + (r - 0.5) * o.u
      helpers.assertEqual "#{cm},#{rm}", "#{11 - c},#{11 - r}", "rotation 180° de la case écran #{c},#{r} -> #{cm},#{rm}"
      helpers.assertEqual (c + r) % 2, (cm + rm) % 2, "parité des cases sombres conservée"

-- Ligne « Dernier coup : … » : ajoutée par la base, à la fin de texte_statut,
-- avant « La machine réfléchit… ».
push helpers.runTest "statut : ajoute la ligne de def.noter_dernier! quand elle est fournie", ->
  o = construire!
  def.noter_dernier = -> "Dernier coup : e2e4"
  lignes = {}
  for l in (o\statut!)\gmatch "[^\n]+"
    lignes[#lignes + 1] = l
  helpers.assertEqual #lignes, 2, "texte_statut + dernier coup"
  helpers.assertEqual lignes[1], "statut #{joueur}"
  helpers.assertEqual lignes[2], "Dernier coup : e2e4", "ligne du dernier coup en dernier"
  -- Pendant la réflexion de la machine, la ligne reste avant l'indicateur.
  o.machine_reflechit = true
  s = o\statut!
  helpers.assertTrue (s\match "Dernier coup : e2e4\nLa machine réfléchit…$"), "ordre des lignes : #{s}"
  o.machine_reflechit = false
  def.noter_dernier = nil

push helpers.runTest "statut : sans noter_dernier (ou texte vide), inchangé", ->
  o = construire!
  helpers.assertEqual o\statut!, "statut #{joueur}", "aucune ligne ajoutée"
  def.noter_dernier = -> ""
  helpers.assertEqual o\statut!, "statut #{joueur}", "texte vide : aucune ligne ajoutée"
  def.noter_dernier = nil

-- Revue ciblée : après un coup machine (deux instantanés), l'annulation rend
-- le journal exactement à l'état d'avant.
push helpers.runTest "annuler contre la machine : le journal revient à l'état d'avant", ->
  o = construire {machine: true, joueur: 1, niveau: 5}
  journal = {}
  vrai_exporter = def.exporter
  vrai_importer = def.importer
  def.exporter = ->
    j = {}
    for c in *journal
      j[#j + 1] = c
    table.concat {tostring(joueur), table.concat(grille, ""), table.concat(j, "|")}, ":"
  def.importer = (s) ->
    vrai_importer (s\gsub "|.*$", "")
    journal = {}
    for c in ((s\match "|([^|]*)$") or "")\gmatch "[^|]+"
      journal[#journal + 1] = c
    true
  joueur = 1
  p = position_case o, 1, 1
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  journal[#journal + 1] = "c1"
  dernier_adv.rappel 1
  journal[#journal + 1] = "c1m"
  helpers.assertEqual #journal, 2, "deux coups journalisés"
  o\annuler!
  helpers.assertEqual #journal, 0, "journal exactement revenu à l'état d'avant"
  def.exporter = vrai_exporter
  def.importer = vrai_importer

push helpers.runTest "appui long : affiche le nom du bouton", ->
  o = construire!
  faux.UIManager.affichages = {}
  b = o.barre.boutons[1].rect
  o\onHold nil, {pos: {x: b.x + 1, y: b.y + 1}}
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual d.text, o.barre.boutons[1].nom
  helpers.assertTrue d.modal

-- def.appui_long (spec Traversal §10.3 point 3) : appui long sur le PLATEAU,
-- recu en case MOTEUR comme def.tap. Additif : sans le crochet, rien ne change.
push helpers.runTest "appui long sur le plateau : def.appui_long recoit la case moteur", ->
  o = construire!
  recu = {}
  def.appui_long = (c, r) -> recu[#recu + 1] = {c: c, r: r}
  faux.UIManager.affichages = {}
  p = position_case o, 2, 3
  o\onHold nil, {pos: {x: p.x, y: p.y}}
  helpers.assertEqual #recu, 1, "un appel du crochet"
  helpers.assertEqual recu[1].c, 2, "colonne moteur"
  helpers.assertEqual recu[1].r, 3, "rangee moteur"
  -- Aucune bulle de bouton : le point n'est pas sur la barre.
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue de bouton"
  -- Un appui long sur un BOUTON ne declenche pas l'inspecteur.
  b = o.barre.boutons[1].rect
  o\onHold nil, {pos: {x: b.x + 1, y: b.y + 1}}
  helpers.assertEqual #recu, 1, "le crochet ne recoit pas les appuis sur la barre"
  def.appui_long = nil

push helpers.runTest "appui long sur le plateau : sans def.appui_long, rien ne se passe", ->
  o = construire!
  helpers.assertEqual def.appui_long, nil, "le faux jeu ne fournit pas le crochet"
  faux.UIManager.affichages = {}
  p = position_case o, 2, 2
  ok = pcall -> o\onHold nil, {pos: {x: p.x, y: p.y}}
  helpers.assertTrue ok, "appui long sur le plateau sans crochet : aucune erreur"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun dialogue"

push helpers.runTest "appui long sur le plateau : hors plateau, le crochet n'est pas appele", ->
  o = construire!
  appels = 0
  def.appui_long = -> appels += 1
  p = o.disposition.plateau
  ok = pcall -> o\onHold nil, {pos: {x: p.x - 5, y: p.y - 5}}
  def.appui_long = nil
  helpers.assertTrue ok, "aucune erreur hors du plateau"
  helpers.assertEqual appels, 0, "aucun appel hors du plateau"

push helpers.runTest "fichiers de partie/config surchargés (compat. sauvegardes)", ->
  def.fichier_partie = "fauxjeu_machine.sav"
  def.fichier_config = "fauxjeu_conf.sav"
  o = construire!
  helpers.assertEqual o.partie_sav\sub(-19), "fauxjeu_machine.sav", "fichier de partie surchargé"
  helpers.assertEqual o.config_sav\sub(-16), "fauxjeu_conf.sav", "fichier de config surchargé"
  def.fichier_partie = nil
  def.fichier_config = nil

push helpers.runTest "config_partie : prime sur <nom>_config.sav en reprise", ->
  f = io.open SAV, "w"
  f\write "2:100000000"
  f\close!
  def.config_partie = -> {machine: true, joueur: 2, niveau: 9}
  o = setmetatable {}, {__index: Plateau}
  o.def = def
  o.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  o.historique = Historique.nouveau!
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o.appliquer_config = (cfg, reset) => @_recu = {cfg: cfg, reset: reset}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, false, "reprise sans reset"
  helpers.assertTrue o._recu.cfg.machine, "machine reprise du fichier de partie"
  helpers.assertEqual o._recu.cfg.joueur, 2, "couleur reprise du fichier de partie"
  helpers.assertEqual o._recu.cfg.niveau, 9, "niveau repris du fichier de partie"
  def.config_partie = nil
  os.remove SAV

push helpers.runTest "def._base : l'instance courante est exposée au def", ->
  o = construire!
  helpers.assertTrue def._base == o, "def._base pointe le plateau courant"
  helpers.assertTrue def._base\jouer_humain, "jouer_humain accessible depuis le def"

push helpers.runTest "charger_config : ancien format multi-lignes", ->
  f = io.open CSAV, "w"
  f\write "machine 1\njoueur 2\nniveau 6\n"
  f\close!
  o = setmetatable {}, {__index: Plateau}
  o.config_sav = CSAV
  o\charger_config!
  helpers.assertEqual o.config.machine, true, "machine reprise"
  helpers.assertEqual o.config.joueur, 2, "joueur repris"
  helpers.assertEqual o.config.niveau, 6, "niveau repris"
  os.remove CSAV

push helpers.runTest "ecrire_config : le format propre au jeu est utilisé", ->
  def.ecrire_config = (chemin, config) ->
    f = io.open chemin, "w"
    f\write "perso #{config.joueur}\n"
    f\close!
    true
  o = setmetatable {}, {__index: Plateau}
  o.def = def
  o.config_sav = CSAV
  o.config = {machine: false, joueur: 3, niveau: 5, delai: 0.3}
  o\sauver_config!
  f = io.open CSAV, "r"
  ligne = f\read!
  f\close!
  helpers.assertEqual ligne, "perso 3", "format du jeu respecté"
  def.ecrire_config = nil
  os.remove CSAV

push helpers.runTest "extra : routé vers def.action_extra (nom, base)", ->
  recu = nil
  def.boutons_extra = {{icone: "check", nom: "Terminer", actif: true}}
  def.action_extra = (nom, base) -> recu = {nom: nom, base: base}
  o = construire {machine: false, joueur: 1, niveau: 5}
  helpers.assertEqual #o.barre.boutons, 7, "extra présent dans la barre"
  b = o.barre.boutons[7]
  helpers.assertEqual b.nom, "Terminer"
  o\onTap nil, {pos: {x: b.rect.x + 1, y: b.rect.y + 1}}
  helpers.assertTrue recu, "action_extra appelé"
  helpers.assertEqual recu.nom, "Terminer", "nom transmis"
  helpers.assertTrue recu.base == o, "base (plateau) transmise"
  def.boutons_extra = nil
  def.action_extra = nil

push helpers.runTest "jouer_humain + extra_actif : instantané, maj du bouton extra", ->
  vrai_extra = false
  def.boutons_extra = {{icone: "check", nom: "Terminer", actif: false}}
  def.extra_actif = (nom) -> nom == "Terminer" and vrai_extra
  o = construire {machine: false, joueur: 1, niveau: 5}
  helpers.assertFalse o.barre.boutons[7].actif, "extra inactif au départ"
  vrai_extra = true
  o\jouer_humain ->
    grille[1] = 1
    true
  helpers.assertEqual #o.historique.t, 1, "instantané empilé par jouer_humain"
  helpers.assertTrue o.barre.boutons[7].actif, "extra actif après _maj_barre"
  def.boutons_extra = nil
  def.extra_actif = nil

push helpers.runTest "attacher : appelé à l'init avec l'instance", ->
  recu = nil
  def.attacher = (p) -> recu = p
  o = construire!
  helpers.assertTrue recu == o, "attacher reçoit le plateau"
  def.attacher = nil

push helpers.runTest "avant_fermeture : appelé une fois à la fermeture", ->
  n = 0
  def.avant_fermeture = (p) -> n += 1
  o = construire!
  o\onCloseWidget!
  helpers.assertEqual n, 1, "avant_fermeture appelé"
  def.avant_fermeture = nil

push helpers.runTest "config_lire / config_ecrire : format propre au jeu", ->
  recu = nil
  def.config_lire = (p) -> p.config = {machine: true, joueur: 2, niveau: 7, delai: 0.3}
  def.config_ecrire = (p) -> recu = p.config
  o = setmetatable {}, {__index: Plateau}
  o.config_sav = CSAV
  o\charger_config!
  helpers.assertEqual o.config.machine, true, "config lue par le jeu"
  helpers.assertEqual o.config.joueur, 2
  o\sauver_config!
  helpers.assertTrue recu == o.config, "config écrite par le jeu"
  def.config_lire = nil
  def.config_ecrire = nil

push helpers.runTest "boutons_extra fonction : rafraichir_barre suit l'état", ->
  etat = false
  def.boutons_extra = (p) -> {{icone: etat and "close" or "check", nom: "Bascule", actif: true}}
  o = construire!
  helpers.assertEqual #o.barre.boutons, 7, "un extra"
  helpers.assertEqual o.barre.boutons[7].icone, "check", "icône initiale"
  etat = true
  o\rafraichir_barre!
  helpers.assertEqual o.barre.boutons[7].icone, "close", "icône après bascule"
  helpers.assertEqual #o.ges_events.Tap, 1 + 7, "zones tactiles reconstruites"
  def.boutons_extra = nil

push helpers.runTest "nouvelle_partie_humaine reçoit la config", ->
  recu = nil
  original = def.nouvelle_partie_humaine
  def.nouvelle_partie_humaine = (cfg) -> recu = cfg; reset!
  o = construire {machine: true, joueur: 2, niveau: 6}
  helpers.assertTrue recu ~= nil, "config transmise"
  helpers.assertEqual recu.machine, true
  helpers.assertEqual recu.joueur, 2
  helpers.assertEqual recu.niveau, 6
  def.nouvelle_partie_humaine = original

push helpers.runTest "appliquer_config (reset) : la partie est sauvegardée", ->
  sauv = false
  save_orig = def.sauver_sauvegarde
  def.sauver_sauvegarde = -> sauv = true
  o = construire!
  helpers.assertTrue sauv, "partie sauvegardée après la (re)configuration"
  def.sauver_sauvegarde = save_orig

push helpers.runTest "extra : rappel déclenché puis redessin et sauvegarde", ->
  extra_appele = false
  redessine = false
  sauve = false
  ole = {
    boutons: {
      {
        nom: "Extra"
        action: "extra"
        actif: true
        rappel: -> extra_appele = true
        rect: {x: 0, y: 0, w: 40, h: 40}
      }
    }
  }
  o = setmetatable {}, {__index: Plateau}
  o.barre = ole
  o.redessiner = -> redessine = true
  o.sauver = -> sauve = true
  o\onTap nil, {pos: {x: 5, y: 5}}
  helpers.assertTrue extra_appele, "rappel déclenché"
  helpers.assertTrue sauve, "état sauvegardé après l'extra"
  helpers.assertTrue redessine, "plateau redessiné après l'extra"

-- Règles : l'action standard « regles » ouvre un TextViewer modal avec le
-- titre/texte fournis par bg_regles (injecté ci-dessus).
push helpers.runTest "regles : action « regles » ouvre un TextViewer modal (titre + texte)", ->
  o = construire!
  faux.UIManager.affichages = {}
  o\action_bouton "regles"
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d, "un widget affiché"
  helpers.assertTrue d.modal, "viewer modal (au-dessus du plateau)"
  helpers.assertEqual d.title, "Règles fauxjeu"
  helpers.assertEqual d.text, "Texte fauxjeu"

push helpers.runTest "regles : nom inconnu -> InfoMessage « Règles indisponibles » modale", ->
  o = construire!
  faux.UIManager.affichages = {}
  nom = def.nom
  def.nom = "inconnu"
  o\action_bouton "regles"
  def.nom = nom
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d, "un widget affiché"
  helpers.assertTrue d.modal, "InfoMessage modale"
  helpers.assertEqual d.text, "Règles indisponibles"

push helpers.runTest "regles : bg_regles absent -> InfoMessage (pas de plantage)", ->
  o = construire!
  faux.UIManager.affichages = {}
  sauve = package.loaded["bg_regles"]
  package.loaded["bg_regles"] = nil
  o\action_bouton "regles"
  package.loaded["bg_regles"] = sauve
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d, "un widget affiché"
  helpers.assertTrue d.modal, "InfoMessage modale"
  helpers.assertEqual d.text, "Règles indisponibles"
  -- la barre standard contient bien « Règles » avant « Quitter »
  noms = [b.nom for b in *o.barre.boutons]
  i_regles = nil
  i_quitter = nil
  for i, n in ipairs noms
    i_regles = i if n == "Règles"
    i_quitter = i if n == "Quitter"
  helpers.assertTrue i_regles and i_regles < i_quitter, "Règles avant Quitter"

-- Taille maximale des icônes : défaut, surcharge du jeu, réglage utilisateur.
vider_icones = ->
  Reglages.sauver "fauxjeu", {}
  store[Reglages.chemin "fauxjeu"].icones = nil

push helpers.runTest "taille max : defaut Screen:scaleBySize(64) -> 64 en test", ->
  vider_icones!
  o = construire!
  helpers.assertEqual o.taille_max_icone, 64
  helpers.assertTrue o.barre.boutons[1].rect.w <= 64, "icône plafonnée"

push helpers.runTest "taille max : surcharge par def.taille_max_icone", ->
  vider_icones!
  def.taille_max_icone = 100
  o = construire!
  helpers.assertEqual o.taille_max_icone, 100
  helpers.assertTrue o.barre.boutons[1].rect.w <= 100, "plafond du jeu appliqué"
  def.taille_max_icone = nil

push helpers.runTest "réglage : entrée « Taille des icônes », applique et mémorise", ->
  vider_icones!
  o = construire!
  faux.UIManager.affichages = {}
  o\action_bouton "reglages"
  d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  entree = nil
  for ligne in *d1.buttons
    for b in *ligne
      entree = b if b.text == "Taille des icônes"
  helpers.assertTrue entree, "entrée Taille des icônes présente"
  entree.callback!
  d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d2.modal, "dialogue icônes modal"
  petite, moyenne, grande = nil, nil, nil
  for ligne in *d2.buttons
    for b in *ligne
      petite = b if b.text\match "petite"
      moyenne = b if b.text\match "moyenne"
      grande = b if b.text\match "grande"
  helpers.assertTrue petite and moyenne and grande, "trois choix 48/64/88"
  petite.callback!
  helpers.assertEqual o.taille_max_icone, 48, "appliqué tout de suite"
  helpers.assertTrue o.barre.boutons[1].rect.w <= 48, "barre redimensionnée"
  s = Reglages.ouvrir "fauxjeu"
  helpers.assertEqual s\readSetting("icones"), 48, "réglage mémorisé"
  -- Une nouvelle construction relit le réglage mémorisé.
  o2 = construire!
  helpers.assertEqual o2.taille_max_icone, 48, "réglage relu à la construction"
  -- Remise en place pour ne pas polluer d'éventuels tests suivants.
  vider_icones!

-- Option commune « afficher les mouvements possibles » : ctx.aide vaut
-- l'option du joueur qui interagit (humain contre la machine, joueur au
-- trait a deux joueurs), desactivee par defaut.
vider_aide = ->
  store[Reglages.chemin "fauxjeu"].aide = nil

push helpers.runTest "ctx.aide : défaut désactivé (contre machine et à deux joueurs)", ->
  vider_aide!
  o = construire {machine: false, joueur: 1, niveau: 5}
  helpers.assertEqual o\ctx!.aide, false, "deux joueurs, sans réglage"
  o = construire {machine: true, joueur: 2, niveau: 5}
  helpers.assertEqual o\ctx!.aide, false, "contre machine, sans réglage"

push helpers.runTest "ctx.aide : contre la machine, l'option du joueur humain", ->
  vider_aide!
  Reglages.sauver "fauxjeu", {aide: {j1: true, j2: false}}
  o = construire {machine: true, joueur: 1, niveau: 5}
  helpers.assertEqual o\ctx!.aide, true, "humain joueur 1, aide activée"
  o = construire {machine: true, joueur: 2, niveau: 5}
  helpers.assertEqual o\ctx!.aide, false, "humain joueur 2, aide désactivée"
  Reglages.sauver "fauxjeu", {aide: {j1: false, j2: true}}
  o = construire {machine: true, joueur: 2, niveau: 5}
  helpers.assertEqual o\ctx!.aide, true, "humain joueur 2, aide activée"
  vider_aide!

push helpers.runTest "ctx.aide : à deux joueurs, l'option du joueur AU TRAIT", ->
  vider_aide!
  Reglages.sauver "fauxjeu", {aide: {j1: true, j2: false}}
  def.joueur_au_trait = -> joueur
  o = construire {machine: false, joueur: 1, niveau: 5}
  reset!
  helpers.assertEqual o\ctx!.aide, true, "aux blancs (trait 1), aide activée"
  joueur = 2
  helpers.assertEqual o\ctx!.aide, false, "aux noirs (trait 2), aide désactivée"
  def.joueur_au_trait = nil
  reset!
  vider_aide!

push helpers.runTest "ctx.aide : défaut du joueur au trait quand le jeu ne le fournit pas", ->
  vider_aide!
  Reglages.sauver "fauxjeu", {aide: {j1: false, j2: true}}
  o = construire {machine: false, joueur: 2, niveau: 5}
  helpers.assertEqual o\ctx!.aide, true, "sans def.joueur_au_trait, config.joueur"
  o = construire {machine: false, joueur: 1, niveau: 5}
  helpers.assertEqual o\ctx!.aide, false, "idem pour le joueur 1"
  vider_aide!

-- Pieces tournees vers le joueur au trait (deux humains, liseuse a plat) :
-- le joueur en HAUT (def.joueur_haut, defaut 2 ; echange par l'orientation)
-- lit ses pieces tournees de 180 degres.
push helpers.runTest "ctx.pieces_tournees : trait, machine, orientation, joueur_haut", ->
  def.joueur_au_trait = -> joueur
  o = construire {machine: false, joueur: 1, niveau: 5}
  reset!
  helpers.assertEqual o\ctx!.pieces_tournees, false, "trait 1 (en bas) : droites"
  joueur = 2
  helpers.assertEqual o\ctx!.pieces_tournees, true, "trait 2 (en haut) : tournees"
  o.orien = true
  helpers.assertEqual o\ctx!.pieces_tournees, false, "retourne : 2 en bas"
  joueur = 1
  helpers.assertEqual o\ctx!.pieces_tournees, true, "retourne : 1 en haut"
  o.orien = false
  def.joueur_haut = 1
  helpers.assertEqual o\ctx!.pieces_tournees, true, "def.joueur_haut = 1"
  def.joueur_haut = nil
  joueur = 2
  o = construire {machine: true, joueur: 1, niveau: 5}
  helpers.assertEqual o\ctx!.pieces_tournees, false, "contre la machine : jamais"
  def.joueur_au_trait = nil
  reset!

push helpers.runTest "ctx.aide : préservée par appliquer_config (nouvelle partie)", ->
  vider_aide!
  o = construire {machine: false, joueur: 1, niveau: 5}
  o.config.aide = {j1: false, j2: true}
  o\appliquer_config {machine: true, joueur: 2, niveau: 5}, true
  helpers.assertEqual o\ctx!.aide, true, "l'option du joueur 2 est conservée"
  o.config.aide = {j1: false, j2: false}
  vider_aide!

-- Bouton « Parties » : ajouté par la BASE à la barre de tous les jeux, avec sa
-- PROPRE action (« parties ») : def.action_extra, qui ne concerne que les
-- extras du jeu, ne doit jamais le capter.
push helpers.runTest "barre : bouton « Parties » ajouté par la base, action propre", ->
  vider_unjoueur!
  parties_recu = 0
  faux_extra = 0
  def.action_extra = (nom, base) ->
    faux_extra += 1
    vrai = 0
  o = construire {machine: false, joueur: 1, niveau: 5}
  noms = {}
  for b in *o.barre.boutons
    noms[#noms + 1] = b.nom
  i_parties = nil
  for i, n in ipairs noms
    i_parties = i if n == "Parties"
  helpers.assertTrue i_parties ~= nil, "bouton « Parties » dans la barre"
  helpers.assertEqual noms[6], "Parties", "après les 5 boutons standards"
  b = o.barre.boutons[6]
  helpers.assertEqual b.action, "parties", "action propre, pas « extra »"
  helpers.assertEqual b.icone, "appbar.menu", "icône stock"
  helpers.assertTrue b.actif, "toujours actif"
  -- def.action_extra ne doit pas recevoir « Parties ».
  o\onTap nil, {pos: {x: b.rect.x + 1, y: b.rect.y + 1}}
  helpers.assertEqual faux_extra, 0, "def.action_extra non appelé"
  def.action_extra = nil
  vider_unjoueur!

push helpers.runTest "barre : le tap sur « Parties » ouvre la liste des archives", ->
  vider_unjoueur!
  o = construire {machine: false, joueur: 1, niveau: 5}
  faux.UIManager.affichages = {}
  o\action_bouton "parties"
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d.modal, "liste modale"
  -- Le faux jeu n'a aucun format d'échange : pas d'entrée « Importer ».
  labels = {}
  for ligne in *d.buttons
    for b in *ligne
      labels[#labels + 1] = b.text
  archiver = nil
  for l in *labels
    if l\find("Archiver la partie en cours", 1, true)
      archiver = l
  helpers.assertTrue archiver ~= nil, "entrée d'archivage"
  vider_unjoueur!

-- -- Taille de l'écran : portrait -> paysage --------------------------------
-- Bug mesuré : width/height étaient figés au niveau de la CLASSE (évalués une
-- fois au chargement du module), donc sur l'orientation de la PREMIÈRE
-- ouverture : en paysage, le plateau gardait ses dimensions de portrait et les
-- boutons restaient sous le plateau, inaccessibles.
push helpers.runTest "taille d'écran : un second plateau suit la nouvelle orientation", ->
  faux.fixer_taille 600, 800
  o = construire!
  helpers.assertEqual o.width, 600, "largeur de l'écran lue à la construction"
  helpers.assertEqual o.height, 800, "hauteur de l'écran lue à la construction"
  p1 = o.disposition.plateau
  -- Passage en paysage SANS recharger le module.
  faux.fixer_taille 1000, 500
  o2 = construire!
  helpers.assertEqual o2.width, 1000, "nouvelle largeur lue"
  helpers.assertEqual o2.height, 500, "nouvelle hauteur lue"
  helpers.assertNotEqual o2.disposition.plateau.w, p1.w, "le plateau suit la nouvelle largeur"
  helpers.assertNotEqual o2.disposition.plateau.u, p1.u, "la taille de case change"
  helpers.assertEqual o2.disposition.plateau.w, o2.disposition.plateau.u * o2.def.colonnes, "plateau cohérent avec la nouvelle case"
  -- Les boutons suivent aussi : leurs rectangles sont dans la nouvelle bande.
  for b in *o2.barre.boutons
    helpers.assertTrue b.rect.x < 1000 and b.rect.y < 500, "bouton #{b.nom} dans le nouvel écran"
  faux.fixer_taille 600, 800

push helpers.runTest "onSetRotationMode : le plateau déjà ouvert recalcule sa disposition", ->
  faux.fixer_taille 600, 800
  o = construire!
  avant = o.disposition.plateau
  -- Changement d'orientation PENDANT que le plateau est ouvert.
  faux.fixer_taille 1000, 500
  dessine_appels = 0
  o\onSetRotationMode 1
  helpers.assertEqual o.width, 1000, "largeur relue sur l'événement"
  helpers.assertEqual o.height, 500, "hauteur relue sur l'événement"
  helpers.assertNotEqual o.disposition.plateau.w, avant.w, "disposition recalculée"
  helpers.assertEqual o.bb\getWidth!, o.disposition.plateau.w, "tampon redimensionné"
  helpers.assertEqual o.ges_events.Tap[1].range.w, o.disposition.plateau.w, "zone tactile du plateau redimensionnée"
  helpers.assertTrue dessine_appels > 0, "plateau redessiné"
  faux.fixer_taille 600, 800

-- ==========================================================================
-- Analyse en arrière-plan : le Fond (bg_analyse_fond) est créé pour tout jeu
-- qui tient un journal (def.coups) et reçoit chaque position de la partie.
-- ==========================================================================
journal = {}
rejoues = 0
SAVF = "./tests/tmp/fauxfond.sav"
CSAVF = "./tests/tmp/fauxfond_config.sav"

-- Restaure un instantané complet (trait + grille + journal), comme un vrai jeu.
restaurer = (s) ->
  j, cells, moves = s\match "^(%d+):(%d*):?(.*)$"
  joueur = tonumber j
  for i = 1, 9
    grille[i] = tonumber cells\sub i, i
  journal = {}
  for c in (moves or "")\gmatch "[^|]+"
    journal[#journal + 1] = c
  true

def_fond = {
  nom: "fauxfond"
  titre: "Faux fond"
  colonnes: 3
  lignes: 3
  taille_min_icone: 40
  machine_possible: true
  nouvelle_partie_humaine: -> reset!
  -- Reprend la partie sauvegardée (même format qu'exporter) : la reprise d'une
  -- partie en cours doit être vue par l'analyse de fond.
  charger_sauvegarde: ->
    f = io.open SAVF, "r"
    return false unless f
    restaurer f\read "*a"
    f\close!
    true
  -- Comme les vrais jeux, l'instantané porte AUSSI le journal : l'annulation le
  -- raccourcit d'elle-même.
  exporter: -> "#{joueur}:#{table.concat grille, ''}:#{table.concat journal, '|'}"
  importer: (s) -> restaurer s
  est_finie: -> false
  coups_joues: -> #journal
  dessiner: (bb, u, ctx) -> dessine_appels += 1
  tap: (x, y) ->
    i = (y - 1) * 3 + x
    return false if grille[i] != 0
    grille[i] = 1
    joueur = 3 - joueur
    journal[#journal + 1] = "c#{i}"
    true
  texte_statut: -> {"statut #{joueur}"}
  cote_humain: (cfg) -> joueur == cfg.joueur
  a_la_machine: (cfg) -> cfg.machine and joueur == (3 - cfg.joueur)
  position_ia: -> {coup: 1}
  appliquer_coup_machine: (coup, pos) ->
    grille[1] = 2
    journal[#journal + 1] = "m1"
    joueur = 3 - joueur
    true
  controleur: (niveau, delai) -> creer_adv!
  -- Contrat du journal : c'est ce crochet qui fait créer le Fond.
  coups: -> [c for c in *journal]
  rejouer: (liste) ->
    rejoues += 1
    true
}

PlateauFond = Bg.BasePlateau.etendre def_fond
SAVF = "./tests/tmp/fauxfond.sav"
CSAVF = "./tests/tmp/fauxfond_config.sav"

raz_fond = ->
  reset!
  journal = {}
  rejoues = 0
  demandes_eval = {}

-- Réglage « analyse en arrière-plan » du faux jeu (nil = absent, donc défaut
-- vrai). L'entrée de stockage est créée au besoin : aucun test ne la suppose.
poser_analyse_fond = (v) ->
  store[Reglages.chemin "fauxfond"] or= {}
  store[Reglages.chemin "fauxfond"].analyse_fond = v

vider_analyse_fond = -> poser_analyse_fond nil

construire_fond = (config) ->
  os.remove SAVF
  os.remove CSAVF
  raz_fond!
  o = PlateauFond\new parent: nil
  o\appliquer_config (config or {machine: false, joueur: 1, niveau: 5}), true
  o

-- Nombre de positions enregistrées (les clés sont 0..#coups, `#` ne veut rien
-- dire sur une table à clé 0).
nb_entrees = (fond) ->
  n = 0
  n += 1 for k in pairs fond.entrees
  n

-- Nombre de clés d'une table (les évaluations sont indexées à partir de 1, avec
-- des trous quand une position manque : `#` ne veut alors rien dire).
nb_cles = (t) ->
  n = 0
  n += 1 for k in pairs t
  n

-- Trois coups humains sur la première ligne (« c1 », « c2 », « c3 »).
jouer_trois = (o) ->
  for c = 1, 3
    p = position_case o, c, 1
    o\onTap nil, {pos: {x: p.x, y: p.y}}
  o

-- Fait avancer l'analyse de fond : à chaque tour on prend la file du faux
-- UIManager, on la vide AVANT d'exécuter ses tâches, si bien que seules les
-- tâches replanifiées pendant le tour restent pour le tour suivant ; `tours`
-- borne le nombre de passages (un réglage inactif replanifie indéfiniment).
pomper = (tours=200) ->
  n = 0
  while n < tours and #faux.UIManager.planifies > 0
    taches = faux.UIManager.planifies
    faux.UIManager.planifies = {}
    for t in *taches
      t!
    n += 1
  n
push helpers.runTest "fond : 3 coups -> 4 positions enregistrées et évaluées", ->
  vider_analyse_fond!
  o = construire_fond!
  helpers.assertTrue o.fond ~= nil, "Fond créé (def.coups présent)"
  helpers.assertEqual nb_entrees(o.fond), 1, "position 0 enregistrée à l'ouverture"
  pomper!
  helpers.assertEqual #demandes_eval, 1, "la position initiale est évaluée"
  jouer_trois o
  helpers.assertEqual #journal, 3, "trois coups au journal"
  helpers.assertEqual nb_entrees(o.fond), 4, "positions 0, 1, 2 et 3 enregistrées"
  pomper!
  r = o.fond\evals_pour journal
  helpers.assertTrue r.complet, "les 4 positions ont une évaluation"
  helpers.assertEqual #r.evals, 4, "4 évaluations"
  helpers.assertEqual #demandes_eval, 4, "4 demandes à l'évaluateur"
  for i = 1, 4
    helpers.assertEqual demandes_eval[i].k, i - 1, "demande #{i} : position k = #{i - 1}"
    helpers.assertEqual #demandes_eval[i].coups, i - 1, "demande #{i} : préfixe de #{i - 1} coups"
  -- La partie en cours n'est JAMAIS touchée par l'analyse de fond.
  helpers.assertEqual rejoues, 0, "def.rejouer n'est jamais appelé"
  vider_analyse_fond!

push helpers.runTest "fond : réglage désactivé -> aucune évaluation, puis rattrapage", ->
  poser_analyse_fond false
  o = construire_fond!
  jouer_trois o
  helpers.assertEqual nb_entrees(o.fond), 4, "les positions sont malgré tout enregistrées"
  pomper 2
  r = o.fond\evals_pour journal
  helpers.assertFalse r.complet, "réglage inactif : rien n'est évalué"
  helpers.assertEqual #r.evals, 0, "aucune évaluation disponible"
  helpers.assertEqual #demandes_eval, 0, "aucune demande à l'évaluateur"
  -- Le réglage repasse à vrai (valeur absente) : tout est rattrapé.
  vider_analyse_fond!
  pomper!
  helpers.assertEqual #demandes_eval, 4, "les 4 positions manquantes sont évaluées"
  r = o.fond\evals_pour journal
  helpers.assertTrue r.complet, "rattrapage complet"
  vider_analyse_fond!

-- Ouverture d'une partie REPRISE : le journal est déjà long, seule la position
-- courante est connue (les précédentes n'ont jamais été vues).
push helpers.runTest "fond : ouverture d'une partie reprise -> position courante enregistrée", ->
  os.remove CSAVF
  raz_fond!
  f = io.open SAVF, "w"
  f\write "1:100000000:c1|c2"
  f\close!
  o = PlateauFond\new parent: nil
  helpers.assertEqual #journal, 2, "partie reprise à deux coups"
  helpers.assertEqual nb_entrees(o.fond), 1, "une seule position enregistrée (la courante)"
  pomper!
  derniere = demandes_eval[#demandes_eval]
  helpers.assertEqual derniere.k, 2, "la position évaluée est celle des deux coups joués"
  r = o.fond\evals_pour journal
  helpers.assertEqual nb_cles(r.evals), 1, "seule la position courante est évaluée"
  helpers.assertFalse r.complet, "les positions antérieures ne sont PAS évaluées"
  os.remove SAVF

push helpers.runTest "fond : base sans def.coups -> @fond nil, aucun plantage", ->
  o = construire!
  helpers.assertEqual o.fond, nil, "aucun Fond sans journal de coups"
  -- Rien ne plante : les coups, l'annulation et la fermeture passent normalement.
  p = position_case o, 1, 1
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  o\annuler!
  o\onCloseWidget!
  helpers.assertEqual #o.historique.t, 0, "annulation normale"

push helpers.runTest "fond : onCloseWidget ferme le Fond", ->
  o = construire_fond!
  jouer_trois o
  pomper!
  helpers.assertEqual nb_entrees(o.fond), 4, "positions enregistrées"
  o\onCloseWidget!
  helpers.assertTrue o.fond.ferme, "le Fond est fermé"
  helpers.assertEqual nb_entrees(o.fond), 0, "les entrées sont vidées"
  helpers.assertEqual o.fond\en_attente!, 0, "plus rien en file"
  -- Une tâche de l'évaluateur (sa réponse) peut rester empilée : ce qui compte
  -- est que le Fond ne replanifie plus rien et ne rende aucun résultat.
  r = o.fond\evals_pour journal
  helpers.assertFalse r.complet, "aucune évaluation après fermeture"

push helpers.runTest "fond : ligne de réglage « Analyse en arrière-plan »", ->
  vider_analyse_fond!
  o = construire_fond!
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "[x] Analyse en arrière-plan"), "cochée par défaut"
  helpers.assertEqual bouton(d, "[ ] Analyse en arrière-plan"), nil
  bouton(d, "[x] Analyse en arrière-plan").callback!
  d2 = dernier_dialogue!
  helpers.assertTrue bouton(d2, "[ ] Analyse en arrière-plan"), "état affiché après bascule"
  helpers.assertEqual Reglages.charger("fauxfond").analyse_fond, false, "réglage persisté à faux"
  bouton(d2, "[ ] Analyse en arrière-plan").callback!
  helpers.assertEqual Reglages.charger("fauxfond").analyse_fond, true, "réglage persisté à vrai"
  vider_analyse_fond!

push helpers.runTest "fond : sans def.coups, aucune ligne « Analyse en arrière-plan »", ->
  vider_unjoueur!
  o = construire {machine: false, joueur: 1, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertEqual bouton(d, "[x] Analyse en arrière-plan"), nil, "pas de ligne sans journal"
  helpers.assertEqual bouton(d, "[ ] Analyse en arrière-plan"), nil
  vider_unjoueur!

push helpers.runTest "fond : annuler un coup invalide l'entrée de la position abandonnée", ->
  o = construire_fond!
  jouer_trois o
  pomper!
  r = o.fond\evals_pour journal
  helpers.assertTrue r.complet, "4 positions évaluées"
  avant_annuler = #demandes_eval
  o\annuler!
  helpers.assertEqual #journal, 2, "un coup retiré"
  helpers.assertEqual o.fond.entrees[3], nil, "l'entrée de la position abandonnée est invalidée"
  pomper!
  r = o.fond\evals_pour journal
  helpers.assertTrue r.complet, "les positions restantes gardent leur évaluation"
  helpers.assertEqual #r.evals, 3, "3 évaluations pour 3 positions"
  helpers.assertEqual #demandes_eval, avant_annuler, "aucune nouvelle évaluation après l'annulation"
  -- L'ancienne liste (3 coups) n'est plus complète : la position 3 n'existe plus.
  r2 = o.fond\evals_pour {"c1", "c2", "c3"}
  helpers.assertFalse r2.complet, "liste abandonnée : incomplète"
  helpers.assertEqual r2.evals[4], nil, "la position k = 3 n'a plus d'évaluation"
  helpers.assertTrue r2.evals[1] ~= nil, "la position initiale est réutilisée"
  vider_analyse_fond!

-- ==========================================================================
-- Options d'entraînement du texte d'état : « Évaluer chaque coup » et
-- « Montrer le meilleur coup », INDÉPENDANTES, DÉSACTIVÉES par défaut, et
-- calculées par le Fond d'analyse en arrière-plan (avec RETARD : rien tant que
-- l'évaluation n'est pas arrivée).
-- ==========================================================================

-- Options « entraînement » du faux jeu (nil = absent, donc désactivées).
poser_options = (eval_coup, meilleur_coup) ->
  store[Reglages.chemin "fauxfond"] or= {}
  store[Reglages.chemin "fauxfond"].eval_coup = eval_coup
  store[Reglages.chemin "fauxfond"].meilleur_coup = meilleur_coup

vider_options = -> poser_options nil, nil

-- Faux Fond déterministe : le journal attendu DOIT correspondre à celui de la
-- partie (sinon aucune évaluation n'est servie, comme un vrai Fond dont les
-- entrées ont été invalidées).
faux_fond = (coups, evals, meilleur) ->
  evals = evals or {}
  {
    evals_pour: (soi, liste) ->
      return {evals: {}, traits: {}, materiaux: {}, complet: false} if #liste != #coups
      {evals: evals, traits: {[#coups]: 2}, materiaux: {}, complet: true}
    meilleur: meilleur
  }

-- Trois coups joués au journal (« c1 », « c2 », « c3 »), puis un faux Fond
-- déterministebranché à la place du Fond réel.
plateau_analyse = (evals, meilleur) ->
  vider_analyse_fond!
  o = construire_fond!
  jouer_trois o
  o.fond = faux_fond([c for c in *journal], evals, meilleur)
  o

-- Positions 1..4 : avant le coup 3, wp 0,50 ; après, wp 0,53 -> perte 0,03,
-- classe « bon coup » (le seuil « excellent » est à 0,02). Le meilleur coup du
-- moteur en position D'AVANT est « c9 », différent du coup joué « c3 ».
evals_bon = {
  [1]: {meilleur: "c1", wp: 0.5, second_wp: nil, terminale: false}
  [2]: {meilleur: "c2", wp: 0.5, second_wp: nil, terminale: false}
  [3]: {meilleur: "c9", wp: 0.5, second_wp: nil, terminale: false}
  [4]: {meilleur: "c1", wp: 0.53, second_wp: nil, terminale: false}
}

push helpers.runTest "analyse-coup : aucune option -> texte d'état inchangé", ->
  vider_options!
  o = plateau_analyse evals_bon, "c9"
  helpers.assertEqual o\statut!, "statut #{joueur}", "aucune ligne ajoutée"
  poser_options false, false
  helpers.assertEqual o\statut!, "statut #{joueur}", "options explicitement fausses : rien"

push helpers.runTest "analyse-coup : « Évaluer chaque coup » seule -> qualification", ->
  poser_options true, nil
  o = plateau_analyse evals_bon, "c9"
  helpers.assertEqual o\statut!, "statut #{joueur}\nbon coup (−0,03)", "classe et perte du dernier coup"
  texte = o\statut!
  helpers.assertEqual texte\find "meilleur", nil, "pas de ligne « meilleur »"
  vider_options!

push helpers.runTest "analyse-coup : « Montrer le meilleur coup » seule", ->
  poser_options nil, true
  o = plateau_analyse evals_bon, "c9"
  helpers.assertEqual o\statut!, "statut #{joueur}\nmeilleur : c9", "meilleur coup du moteur"
  texte = o\statut!
  helpers.assertEqual texte\find "bon coup", nil, "pas de qualification"
  -- Meilleur coup IDENTIQUE au coup joué : rien à afficher.
  evals_egal = {}
  for k, v in pairs evals_bon
    evals_egal[k] = {meilleur: (if k == 3 then "c3" else v.meilleur), wp: v.wp, second_wp: v.second_wp, terminale: v.terminale}
  o2 = plateau_analyse evals_egal, "c3"
  helpers.assertEqual o2\statut!, "statut #{joueur}", "rien si le coup joué est le meilleur"
  vider_options!

push helpers.runTest "analyse-coup : les deux options -> UNE seule ligne", ->
  poser_options true, true
  o = plateau_analyse evals_bon, "c9"
  -- La zone de texte est de hauteur fixe : les deux informations tiennent sur
  -- UNE ligne, séparées par « — » (comme le libellé de la visionneuse).
  helpers.assertEqual o\statut!, "statut #{joueur}\nbon coup (−0,03) — meilleur : c9", "une seule ligne"
  vider_options!

push helpers.runTest "analyse-coup : ordre état / analyse / dernier coup / réflexion", ->
  poser_options true, true
  -- `texte_statut` ne rend qu'UNE ligne, comme un jeu à l'écran étroit.
  def_fond.texte_statut = -> {"état"}
  def_fond.noter_dernier = -> "Dernier coup : #{journal[#journal]}"
  o = plateau_analyse evals_bon, "c9"
  o.machine_reflechit = true
  statut = o\statut!
  -- Le `def` partagé est RESTAURÉ avant toute assertion : un échec ne doit pas
  -- laisser le faux jeu modifié pour les tests suivants.
  def_fond.texte_statut = -> {"statut #{joueur}"}
  def_fond.noter_dernier = nil
  lignes = {}
  for l in statut\gmatch "([^\n]+)"
    lignes[#lignes + 1] = l
  helpers.assertEqual #lignes, 4, "quatre lignes"
  helpers.assertEqual lignes[1], "état", "1re ligne : l'état de la partie"
  helpers.assertEqual lignes[2], "bon coup (−0,03) — meilleur : c9", "2e ligne : l'analyse"
  helpers.assertEqual lignes[3], "Dernier coup : c3", "3e ligne : le dernier coup noté"
  helpers.assertEqual lignes[4], "La machine réfléchit…", "4e ligne : la réflexion de la machine"
  vider_options!

push helpers.runTest "analyse-coup : évaluation absente (retard) -> rien, sans erreur", ->
  poser_options true, true
  o = plateau_analyse evals_bon, "c9"
  -- Aucune évaluation du tout : la liste est VIDE, le texte reste lisible.
  o.fond = faux_fond [c for c in *journal], {}, "c9"
  helpers.assertEqual o\statut!, "statut #{joueur}", "rien avant l'évaluation"
  -- Seule la position D'APRÈS manque (le Fond n'a pas encore fini) : rien non
  -- plus, il faut les DEUX positions.
  partiels = {}
  for k, v in pairs evals_bon
    partiels[k] = v if k != 4
  o.fond = faux_fond [c for c in *journal], partiels, "c9"
  helpers.assertEqual o\statut!, "statut #{joueur}", "rien tant que la position d'après manque"
  vider_options!

push helpers.runTest "analyse-coup : analyse en arrière-plan désactivée -> rien", ->
  poser_options true, true
  o = plateau_analyse evals_bon, "c9"
  poser_analyse_fond false
  helpers.assertEqual o\statut!, "statut #{joueur}", "les options n'ont aucun effet"
  vider_analyse_fond!
  vider_options!

push helpers.runTest "analyse-coup : jeu sans journal -> rien", ->
  poser_options true, true
  vider_unjoueur!
  o = construire {machine: false, joueur: 1, niveau: 5}
  helpers.assertEqual o.fond, nil, "aucun Fond sans journal"
  helpers.assertEqual o\statut!, "statut #{joueur}", "texte inchangé"
  vider_unjoueur!
  vider_options!

-- Retard réel : la ligne n'apparaît qu'ARRIVÉE, via le rappel `apres_eval`
-- branché sur le Fond, et seul le TEXTE est rafraîchi (le plateau n'est pas
-- redessiné).
push helpers.runTest "analyse-coup : la ligne arrive avec l'évaluation (retard)", ->
  poser_options true, true
  vider_analyse_fond!
  o = construire_fond!
  jouer_trois o
  -- Évaluations absentes : rien à afficher, et le jeu n'est pas bloqué.
  avant = o\statut!
  helpers.assertTrue (not (avant\find "coup")), "rien tant que l'analyse n'a pas rendu"
  dessins_avant = dessine_appels
  pomper!
  texte = o\statut!
  helpers.assertTrue (texte\find "excellent"), "la qualification finit par apparaître"
  helpers.assertTrue (texte\find "meilleur : c1"), "et le meilleur coup du moteur"
  helpers.assertEqual dessine_appels, dessins_avant, "seul le texte est rafraîchi"
  -- Le texte AFFICHÉ a bien été mis à jour par le rappel `apres_eval` (et non
  -- par un redessin du plateau) : il vaut le statut courant.
  helpers.assertEqual o._statut_affiche, texte, "le texte affiché porte la qualification"
  -- Le rafraîchissement vise la FENÊTRE du plateau (setDirty sur le widget de
  -- texte, qui n'est pas une fenêtre, ne repeignait rien dans KOReader).
  uim = package.loaded["ui/uimanager"]
  helpers.assertTrue uim.dirties[#uim.dirties] == o, "setDirty sur la fenêtre du plateau"
  vider_options!

push helpers.runTest "analyse-coup : fenêtre fermée -> aucun rafraîchissement", ->
  o = construire_fond!
  o\onCloseWidget!
  ecrit = false
  o.texte = {setText: -> ecrit = true}
  helpers.assertEqual o\apres_eval_fond!, false, "rien après fermeture"
  helpers.assertEqual ecrit, false, "le texte n'est pas touché"
  vider_options!

push helpers.runTest "menu : les deux lignes d'entraînement quand def.coups", ->
  vider_options!
  vider_analyse_fond!
  o = construire_fond!
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "[ ] Évaluer chaque coup"), "ligne présente, décochée par défaut"
  helpers.assertTrue bouton(d, "[ ] Montrer le meilleur coup"), "ligne présente, décochée par défaut"
  -- Bascule de la première : elle est persistée et l'étape est rouverte.
  bouton(d, "[ ] Évaluer chaque coup").callback!
  d2 = dernier_dialogue!
  helpers.assertTrue bouton(d2, "[x] Évaluer chaque coup"), "état affiché après bascule"
  helpers.assertEqual Reglages.charger("fauxfond").eval_coup, true, "réglage persisté à vrai"
  helpers.assertEqual Reglages.charger("fauxfond").meilleur_coup, false, "l'autre option est indépendante"
  -- La seconde option se règle à son tour, sans toucher la première.
  bouton(d2, "[ ] Montrer le meilleur coup").callback!
  d3 = dernier_dialogue!
  helpers.assertTrue bouton(d3, "[x] Montrer le meilleur coup"), "seconde option cochée"
  helpers.assertEqual Reglages.charger("fauxfond").eval_coup, true, "la première option est conservée"
  -- Analyse en arrière-plan désactivée : le libellé le rappelle.
  poser_analyse_fond false
  d4 = ouvrir_reglages o
  helpers.assertTrue bouton(d4, "[x] Évaluer chaque coup (nécessite l'analyse en arrière-plan)"),
    "libellé complété quand l'analyse en arrière-plan est désactivée"
  vider_analyse_fond!
  vider_options!

push helpers.runTest "menu : sans def.coups, aucune ligne d'entraînement", ->
  vider_unjoueur!
  o = construire {machine: false, joueur: 1, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertEqual bouton(d, "[ ] Évaluer chaque coup"), nil, "pas de ligne sans journal"
  helpers.assertEqual bouton(d, "[ ] Montrer le meilleur coup"), nil
  vider_unjoueur!
  vider_options!

-- ==========================================================================
-- def.noms_camps : AFFICHAGE seul des noms de camps (le Go, dont le camp 1
-- est le camp des NOIRS). Un faux jeu a camps inverses ; un faux jeu sans le
-- crochet doit rester STRICTEMENT inchangé.
-- ==========================================================================

def_camps = {k, v for k, v in pairs def}
def_camps.nom = "fauxcamps"
def_camps.titre = "Faux camps inverses"
-- Le camp 1 s'affiche « noirs », le camp 2 « blancs ».
def_camps.noms_camps = {"noirs", "blancs"}
-- Un journal (vide) : l'archive de la partie en cours est alors disponible.
def_camps.coups = -> {}

PlateauCamps = Bg.BasePlateau.etendre def_camps
SAV_CAMPS = "./tests/tmp/fauxcamps.sav"
CSAV_CAMPS = "./tests/tmp/fauxcamps_config.sav"

construire_camps = (config) ->
  os.remove SAV_CAMPS
  os.remove CSAV_CAMPS
  o = PlateauCamps\new parent: nil
  o\appliquer_config (config or {machine: true, joueur: 1, niveau: 5}), true
  o

vider_camps = ->
  d = store[Reglages.chemin "fauxcamps"]
  if d
    d.un_joueur = nil
    d.couleur = nil

push helpers.runTest "noms_camps : boutons de couleur « Noirs » / « Blancs » (camp 1 = noirs)", ->
  vider_camps!
  o = construire_camps {machine: true, joueur: 1, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "Couleur : noirs"), "le camp 1 s'affiche « noirs »"
  helpers.assertEqual bouton(d, "Couleur : blancs"), nil
  -- La liste de choix propose les noms AFFICHES, dans l'ordre des camps.
  bouton(d, "Couleur : noirs").callback!
  d2 = dernier_dialogue!
  helpers.assertEqual #d2.buttons, 3, "deux camps et le hasard"
  helpers.assertEqual d2.buttons[1][1].text, "Noirs"
  helpers.assertEqual d2.buttons[2][1].text, "Blancs"
  helpers.assertEqual d2.buttons[3][1].text, "Hasard"
  vider_camps!

push helpers.runTest "noms_camps : le libellé de la couleur traduite en camp", ->
  vider_camps!
  o = construire_camps {machine: true, joueur: 1, niveau: 5}
  -- Couleur mémorisée « blancs » = camp 1, affiché « noirs ».
  Reglages.sauver "fauxcamps", {couleur: "blancs"}
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "Couleur : noirs"), "« blancs » (clé interne) s'affiche « noirs »"
  Reglages.sauver "fauxcamps", {couleur: "noirs"}
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "Couleur : blancs"), "« noirs » (clé interne) s'affiche « blancs »"
  vider_camps!

-- Choisir une couleur ne déplace PAS le camp en cours : elle est mémorisée,
-- et c'est le re-cochage de « Un joueur » qui l'applique à l'humain. On vérifie
-- donc les deux liens : libellé affiché <-> valeur mémorisée, puis camp obtenu.
push helpers.runTest "noms_camps : le bouton affiché « Noirs » donne le camp 1", ->
  vider_camps!
  -- Couleur mémorisée : camp 2 (clé interne « noirs »), affichée « blancs ».
  Reglages.sauver "fauxcamps", {couleur: "noirs"}
  o = construire_camps {machine: true, joueur: 2, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "Couleur : blancs"), "l'état courant est affiché « blancs »"
  helpers.assertTrue bouton(d, "[x] Un joueur"), "contre la machine"
  -- On décoche puis on rechèque pour appliquer la couleur mémorisée.
  bouton(d, "[x] Un joueur").callback!
  d = dernier_dialogue!
  bouton(d, "[ ] Un joueur").callback!
  d = dernier_dialogue!
  helpers.assertEqual o.config.joueur, 2, "l'humain prend le camp 2 (affiché « blancs »)"
  -- Choix du bouton AFFICHÉ « Noirs » : il mémorise la clé interne du camp 1.
  bouton(d, "Couleur : blancs").callback!
  d = dernier_dialogue!
  d.buttons[1][1].callback!
  d = dernier_dialogue!
  helpers.assertTrue bouton(d, "Couleur : noirs"), "« Noirs » memorandum"
  helpers.assertEqual Reglages.charger("fauxcamps").couleur, "blancs",
    "la valeur mémorisée reste la clé interne du camp 1"
  -- On décoche puis on rechèque : le camp mémorisé s'applique.
  bouton(d, "[x] Un joueur").callback!
  d = dernier_dialogue!
  bouton(d, "[ ] Un joueur").callback!
  d = dernier_dialogue!
  helpers.assertEqual o.config.joueur, 1, "l'humain prend le camp 1 (affiché « noirs »)"
  helpers.assertTrue bouton(d, "Couleur : noirs"), "l'état suit le camp de l'humain"
  -- Et le bouton affiché « Blancs » donne bien le camp 2.
  bouton(d, "Couleur : noirs").callback!
  d = dernier_dialogue!
  d.buttons[2][1].callback!
  d = dernier_dialogue!
  helpers.assertTrue bouton(d, "Couleur : blancs")
  helpers.assertEqual Reglages.charger("fauxcamps").couleur, "noirs",
    "clé interne du camp 2"
  bouton(d, "[x] Un joueur").callback!
  d = dernier_dialogue!
  bouton(d, "[ ] Un joueur").callback!
  helpers.assertEqual o.config.joueur, 2, "l'humain prend le camp 2 (affiché « blancs »)"
  vider_camps!

push helpers.runTest "noms_camps : aide « Noirs : » / « Blancs : » à deux joueurs", ->
  vider_camps!
  store[Reglages.chemin "fauxcamps"].aide = nil
  o = construire_camps {machine: false, joueur: 1, niveau: 5}
  faux.UIManager.affichages = {}
  o\action_bouton "reglages"
  d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  entree = nil
  for ligne in *d1.buttons
    for b in *ligne
      entree = b if b.text == "Mouvements possibles…"
  helpers.assertTrue entree, "entrée « Mouvements possibles… »"
  entree.callback!
  d2 = dernier_dialogue!
  helpers.assertEqual d2.buttons[1][1].text, "Noirs : non", "libellé du camp 1"
  helpers.assertEqual d2.buttons[2][1].text, "Blancs : non", "libellé du camp 2"
  d2.buttons[1][1].callback!
  d3 = dernier_dialogue!
  helpers.assertEqual d3.buttons[1][1].text, "Noirs : oui", "camp 1 activé"
  helpers.assertEqual o.config.aide.j1, true, "j1 = camp 1"
  vider_camps!
  store[Reglages.chemin "fauxcamps"].aide = nil

push helpers.runTest "noms_camps : en-têtes d'archive indexés par le camp réel", ->
  vider_camps!
  o = construire_camps {machine: true, joueur: 1, niveau: 5}
  -- Les en-têtes sont indexés par le NOM AFFICHÉ du camp : l'humain est le
  -- camp 1, affiché « noirs ».
  e = o\entetes_partie!
  helpers.assertEqual e.noirs, "Humain", "le camp 1 (affiché « noirs ») est l'humain"
  helpers.assertEqual e.blancs, "Machine (niveau 5)", "le camp 2 est la machine"
  o.config.joueur = 2
  e = o\entetes_partie!
  helpers.assertEqual e.blancs, "Humain"
  helpers.assertEqual e.noirs, "Machine (niveau 5)"
  -- L'archive elle-même porte les bons noms de camps.
  p = o\partie_courante!
  helpers.assertEqual p.blancs, "Humain", "l'en-tête « Blancs » est bien le camp blanc"
  helpers.assertEqual p.noirs, "Machine (niveau 5)"
  vider_camps!

push helpers.runTest "noms_camps : SANS le crochet, les libellés ne bougent pas", ->
  vider_unjoueur!
  o = construire {machine: true, joueur: 1, niveau: 5}
  d = ouvrir_reglages o
  helpers.assertTrue bouton(d, "Couleur : blancs"), "camp 1 affiché « blancs »"
  bouton(d, "Couleur : blancs").callback!
  d2 = dernier_dialogue!
  helpers.assertEqual d2.buttons[1][1].text, "Blancs"
  helpers.assertEqual d2.buttons[2][1].text, "Noirs"
  e = o\entetes_partie!
  helpers.assertEqual e.blancs, "Humain", "camp 1 = « blancs »"
  helpers.assertEqual e.noirs, "Machine (niveau 5)"
  o2 = construire {machine: false, joueur: 1, niveau: 5}
  store[Reglages.chemin "fauxjeu"].aide = nil
  faux.UIManager.affichages = {}
  o2\action_bouton "reglages"
  d1 = faux.UIManager.affichages[#faux.UIManager.affichages]
  entree = nil
  for ligne in *d1.buttons
    for b in *ligne
      entree = b if b.text == "Mouvements possibles…"
  helpers.assertTrue entree, "entrée « Mouvements possibles… »"
  entree.callback!
  d2 = dernier_dialogue!
  helpers.assertEqual d2.buttons[1][1].text, "Blancs : non"
  helpers.assertEqual d2.buttons[2][1].text, "Noirs : non"
  vider_unjoueur!
  store[Reglages.chemin "fauxjeu"].aide = nil

-- ==========================================================================
-- APERÇU GÉNÉRIQUE DE MARGE (def.apercu)
-- Contrat : {hauteur: (largeur) -> px, dessiner: (bb, rect) -> nil}. La base
-- prend une BANDE EN HAUT de la zone de TEXTE d'état, de hauteur
-- min(hauteur(largeur), texte.h - 2 lignes de texte) ; le texte d'état prend le
-- reste, en dessous. bg_disposition n'est pas modifiée : plateau et boutons ne
-- bougent jamais. Sans def.apercu, le comportement doit rester STRICTEMENT
-- inchangé.
-- ==========================================================================
apercu_peints = {}      -- journal des appels à def.apercu.dessiner
hauteur_voulue = 120    -- hauteur SOUHAITÉE (px), pilotée par les tests
apercu_largeur = nil    -- largeur reçue par def.apercu.hauteur

def_apercu = {k, v for k, v in pairs def}
def_apercu.nom = "fauxapercu"
def_apercu.titre = "Faux aperçu"
def_apercu.apercu = {
  hauteur: (largeur) ->
    apercu_largeur = largeur
    hauteur_voulue
  dessiner: (bb, rect) ->
    apercu_peints[#apercu_peints + 1] = {bb: bb, rect: rect}
    true
}
PlateauApercu = Bg.BasePlateau.etendre def_apercu
SAV_AP = "./tests/tmp/fauxapercu.sav"
CSAV_AP = "./tests/tmp/fauxapercu_config.sav"

construire_apercu = (h) ->
  hauteur_voulue = h if h != nil
  apercu_peints = {}
  apercu_largeur = nil
  os.remove SAV_AP
  os.remove CSAV_AP
  o = PlateauApercu\new parent: nil
  o\appliquer_config {machine: false, joueur: 1, niveau: 5}, true
  o

-- Deux rectangles se chevauchent-ils ?
chevauche = (a, b) ->
  a and b and a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h

-- Hauteur d'une ligne du texte d'état (TEXTE_LIGNE_DP mis à l'échelle comme
-- dans la base).
ligne_texte = -> Device.screen\scaleBySize 26

push helpers.runTest "aperçu : SANS def.apercu, disposition et texte inchangés", ->
  vider_unjoueur!
  faux.fixer_taille 600, 800
  o = nil
  appels = avec_espion -> o = construire!
  -- Géométrie de RÉFÉRENCE : Disposition.calculer rejouée avec les options que
  -- la base a réellement transmises (donc celles qu'on aurait sans l'option).
  ref = Disp.calculer appels[#appels]
  for k in *{"x", "y", "w", "h"}
    helpers.assertEqual o.disposition.texte[k], ref.texte[k], "texte.#{k} identique"
    helpers.assertEqual o.disposition.plateau[k], ref.plateau[k], "plateau.#{k} identique"
    helpers.assertEqual o.disposition.barre[k], ref.barre[k], "barre.#{k} identique"
  helpers.assertEqual o.apercu_rect, nil, "aucun aperçu sans def.apercu"
  helpers.assertEqual o.apercu_img, nil, "aucun widget d'aperçu"
  helpers.assertEqual o.apercu_bb, nil, "aucun tampon d'aperçu"
  -- Le texte d'état occupe TOUTE la zone de texte.
  helpers.assertEqual o.texte.height, ref.texte.h, "hauteur du texte = texte.h"
  helpers.assertEqual o.texte.width, ref.texte.w, "largeur du texte = texte.w"
  helpers.assertEqual o.texte.overlap_offset[1], ref.texte.x
  helpers.assertEqual o.texte.overlap_offset[2], ref.texte.y

push helpers.runTest "aperçu : bande en haut de la zone de texte, dessinée à l'ouverture", ->
  vider_unjoueur!
  faux.fixer_taille 1072, 1448
  o = nil
  appels = avec_espion -> o = construire_apercu 120
  ref = Disp.calculer appels[#appels]
  ligne = ligne_texte!
  helpers.assertTrue ref.texte.h > 120 + 2 * ligne, "zone de texte assez haute pour 120 px + 2 lignes"
  r = o.apercu_rect
  helpers.assertTrue r, "un aperçu est calculé"
  helpers.assertEqual r.h, 120, "hauteur souhaitée respectée"
  helpers.assertEqual r.x, ref.texte.x, "même x que la zone de texte"
  helpers.assertEqual r.y, ref.texte.y, "bande en HAUT de la zone de texte"
  helpers.assertEqual r.w, ref.texte.w, "toute la largeur de la zone de texte"
  helpers.assertEqual apercu_largeur, ref.texte.w, "hauteur() reçoit la largeur disponible"
  -- Le texte d'état prend le RESTE, en dessous.
  helpers.assertEqual o.texte.overlap_offset[1], ref.texte.x
  helpers.assertEqual o.texte.overlap_offset[2], ref.texte.y + 120, "texte sous l'aperçu"
  helpers.assertEqual o.texte.height, ref.texte.h - 120, "texte = reste de la zone"
  -- Disjonctions : plateau, boutons, texte d'état.
  helpers.assertFalse chevauche(r, o.disposition.plateau), "aperçu hors du plateau"
  for b in *o.barre.boutons
    helpers.assertFalse chevauche(r, b.rect), "aperçu hors du bouton #{b.nom}"
  texte_rect = {x: o.texte.overlap_offset[1], y: o.texte.overlap_offset[2], w: o.texte.width, h: o.texte.height}
  helpers.assertFalse chevauche(r, texte_rect), "aperçu hors du texte d'état"
  -- ImageWidget + tampon de la taille EXACTE du rect.
  helpers.assertTrue o.apercu_img, "ImageWidget d'aperçu dans le groupe"
  helpers.assertTrue o.apercu_img.image == o.apercu_bb, "le widget porte le tampon courant"
  helpers.assertEqual o.apercu_img.overlap_offset[1], r.x
  helpers.assertEqual o.apercu_img.overlap_offset[2], r.y
  helpers.assertEqual o.apercu_bb\getWidth!, r.w, "largeur du tampon = rect.w"
  helpers.assertEqual o.apercu_bb\getHeight!, r.h, "hauteur du tampon = rect.h"
  -- Dessiné à l'ouverture, dans le tampon courant, en coordonnées locales.
  helpers.assertTrue #apercu_peints >= 1, "def.apercu.dessiner appelé à l'ouverture"
  dernier = apercu_peints[#apercu_peints]
  helpers.assertTrue dernier.bb == o.apercu_bb, "le tampon peint est celui du widget"
  helpers.assertEqual dernier.rect.x, r.x
  helpers.assertEqual dernier.rect.y, r.y
  helpers.assertEqual dernier.rect.w, r.w
  helpers.assertEqual dernier.rect.h, r.h
  -- Redessiné après un coup (même point que le plateau), tampon RECRÉÉ et
  -- ancien LIBÉRÉ. Un coup humain redessine plusieurs fois (jouer_humain puis
  -- tour) : on vérifie DONC « au moins un redessin de plus », pas un compte
  -- exact.
  n = #apercu_peints
  bb_avant = o.apercu_bb
  p = position_case o, 1, 1
  o\onTap nil, {pos: {x: p.x, y: p.y}}
  helpers.assertTrue #apercu_peints > n, "def.apercu.dessiner rappelé après un coup"
  helpers.assertTrue o.apercu_bb != bb_avant, "nouveau tampon"
  helpers.assertTrue bb_avant.libere, "ancien tampon libéré"
  helpers.assertFalse o.apercu_bb.libere, "le tampon courant n'est pas libéré"
  helpers.assertTrue o.apercu_img.image == o.apercu_bb, "le widget suit le nouveau tampon"
  helpers.assertTrue apercu_peints[#apercu_peints].bb == o.apercu_bb, "dernier dessin dans le tampon courant"
  helpers.assertEqual apercu_peints[#apercu_peints].rect.h, 120, "même bande après le coup"
  faux.fixer_taille 600, 800

push helpers.runTest "aperçu : hauteur démesurée bornée, 2 lignes de texte garanties", ->
  vider_unjoueur!
  faux.fixer_taille 600, 800
  o = nil
  appels = avec_espion -> o = construire_apercu 100000
  ref = Disp.calculer appels[#appels]
  ligne = ligne_texte!
  r = o.apercu_rect
  helpers.assertTrue r, "un aperçu est calculé"
  helpers.assertEqual r.h, ref.texte.h - 2 * ligne, "borné à texte.h - 2 lignes"
  helpers.assertTrue r.h < 100000, "hauteur démesurée effectivement bornée"
  helpers.assertEqual o.texte.height, 2 * ligne, "il reste exactement 2 lignes de texte"
  helpers.assertEqual o.texte.overlap_offset[2], ref.texte.y + r.h
  helpers.assertEqual r.y + r.h + o.texte.height, ref.texte.y + ref.texte.h, "aperçu en haut, texte en bas (aucun trou)"
  faux.fixer_taille 600, 800

push helpers.runTest "aperçu : hauteur 0 (ou nil) -> aucun aperçu", ->
  vider_unjoueur!
  faux.fixer_taille 600, 800
  o = nil
  appels = avec_espion -> o = construire_apercu 0
  ref = Disp.calculer appels[#appels]
  helpers.assertEqual o.apercu_rect, nil, "aucun aperçu"
  helpers.assertEqual o.apercu_img, nil, "aucun widget d'aperçu"
  helpers.assertEqual o.apercu_bb, nil, "aucun tampon d'aperçu"
  helpers.assertEqual #apercu_peints, 0, "def.apercu.dessiner jamais appelé"
  helpers.assertEqual o.texte.height, ref.texte.h, "texte = zone entière"
  helpers.assertEqual o.texte.overlap_offset[2], ref.texte.y
  -- nil (aucune hauteur rendue) se comporte comme 0.
  def_apercu.apercu.hauteur = -> nil
  o2 = construire_apercu 120
  helpers.assertEqual o2.apercu_rect, nil, "hauteur nil = pas d'aperçu"
  helpers.assertEqual #apercu_peints, 0, "dessiner jamais appelé (nil)"
  def_apercu.apercu.hauteur = (largeur) ->
    apercu_largeur = largeur
    hauteur_voulue
  faux.fixer_taille 600, 800

os.exit 1 if not helpers.report results
print "All tests passed"
-- test/test_visionneuse.moon
-- Tests de la visionneuse (tâche 16) : navigation coup par coup, ligne d'état,
-- annotations, bornage, partie vide, coup illégal, et RESTITUTION EXACTE de la
-- partie en cours (def.exporter! identique avant/après, fermeture comprise).
helpers = require "test.helpers"
faux = require "test.faux_koreader"

-- Doubles supplémentaires absents de faux_koreader (mêmes correctifs que
-- test_bg_plateau).
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: (l, h) -> {
    fill: (->)
    getWidth: -> (l or 0)
    getHeight: -> (h or 0)
    paintCircle: (->)
    paintRect: (->)
    setRotation: (->)
  }
}

Bg = require "bg_plateau"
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
SAV = "./tests/tmp/vision.sav"
CSAV = "./tests/tmp/vision_config.sav"

-- ==========================================================================
-- Faux jeu 3x3 : grille + journal de coups bruts « c<i> » (1..9).
-- Un coup est illégal si la case est déjà prise ou si le code est inconnu.
-- ==========================================================================
grille = {}
trait = 1
journal = {}
dessins = {}

nouvelle = ->
  grille = {0,0,0,0,0,0,0,0,0}
  trait = 1
  journal = {}

nouvelle!

def = {
  nom: "vision"
  titre: "Jeu de vision"
  colonnes: 3
  lignes: 3
  taille_min_icone: 40
  machine_possible: false
  nouvelle_partie_humaine: -> nouvelle!
  exporter: -> "#{trait}:#{table.concat grille, ''}:#{table.concat journal, '|'}"
  importer: (s) ->
    t, g, j = s\match "^(%d+):(%d*):?(.*)$"
    trait = tonumber t
    for i = 1, 9
      grille[i] = tonumber g\sub i, i
    journal = {}
    for c in (j or "")\gmatch "[^|]+"
      journal[#journal + 1] = c
    true
  est_finie: -> false
  coups_joues: -> #journal
  dessiner: (bb, u, ctx) ->
    dessins[#dessins + 1] = {u: u, ctx: ctx}
  tap: (x, y) -> true
  texte_statut: -> {"statut"}
  cote_humain: (cfg) -> true
  a_la_machine: (cfg) -> false
  position_ia: -> {}
  appliquer_coup_machine: (coup, pos) -> true
  -- Contrat du journal (Lot 1) : coups bruts et rejeu.
  coups: -> [c for c in *journal]
  rejouer: (liste) ->
    nouvelle!
    for c in *liste
      i = tonumber (tostring(c)\match "^c(%d)$" or "")
      if not i or grille[i] ~= 0
        return false
      grille[i] = trait
      trait = 3 - trait
      journal[#journal + 1] = c
    true
  noter_dernier: ->
    return nil if #journal == 0
    "Dernier coup : #{#journal % 2 == 1 and 'blancs' or 'noirs'} #{journal[#journal]}"
}

Plateau = Bg.BasePlateau.etendre def

-- Plateau de base factice : partie en cours à trois coups, instantiation
-- réelle de BasePlateau (disposition, taille de case, redessin).
construire_base = ->
  os.remove SAV
  os.remove CSAV
  nouvelle!
  o = Plateau\new parent: nil
  o\appliquer_config {machine: false, joueur: 1, niveau: 5}, true
  for c in *{"c1", "c5", "c2"}
    def.rejouer {c}
  compteur = {n: 0}
  vrai_redessiner = o.redessiner
  o.redessiner = (self) ->
    compteur.n += 1
    vrai_redessiner self
  o, compteur

PARTIE = {
  jeu: "vision"
  date: "2026-10-13"
  blancs: "Alice"
  noirs: "Machine"
  resultat: "*"
  coups: {"c1", "c5", "c9"}
}

Visionneuse = require("bg_visionneuse").Visionneuse

results = {}
push = (v) -> results[#results + 1] = v

-- Ouvre une visionneuse sur une partie (deep-copy des coups : le module ne
-- doit jamais modifier la partie reçue).
ouvrir = (base, partie, opts) ->
  copie = {jeu: partie.jeu, date: partie.date, blancs: partie.blancs, noirs: partie.noirs, resultat: partie.resultat, coups: [c for c in *partie.coups]}
  Visionneuse.ouvrir base, copie, opts

-- Tap sur un bouton de la barre, par son ACTION (le rectangle est calculé
-- par le module : le test vérifie les rectangles séparément).
taper = (v, action) ->
  for b in *v.barre.boutons
    if b.action == action
      v\onTap nil, {pos: {x: b.rect.x + 1, y: b.rect.y + 1}}
      return true
  error "bouton #{action} absent de la barre"

actif = (v, action) ->
  for b in *v.barre.boutons
    return b.actif if b.action == action
  nil

lignes = (v) ->
  l = {}
  for s in (v\statut!)\gmatch "[^\n]+"
    l[#l + 1] = s
  l

-- ==========================================================================
push helpers.runTest "ouverture : widget modal plein écran, 5 boutons, aucun dialogue", ->
  base = construire_base!
  dessins = {}
  faux.UIManager.affichages = {}
  v = ouvrir base, PARTIE
  helpers.assertTrue v, "widget construit"
  helpers.assertTrue v.modal, "visionneuse modale"
  helpers.assertEqual #v.barre.boutons, 5, "cinq boutons de navigation"
  actions = [b.action for b in *v.barre.boutons]
  helpers.assertEqual table.concat(actions, ","), "debut,precedent,suivant,fin,fermer", "ordre de la barre"
  helpers.assertEqual #faux.UIManager.affichages, 1, "affichée une seule fois"
  helpers.assertTrue faux.UIManager.affichages[1] == v, "affichée par UIManager"
  -- Pas de bouton ajouté aux réglages / nouvelle partie : la barre est propre.
  noms = [b.nom for b in *v.barre.boutons]
  helpers.assertEqual noms[1], "Début"
  helpers.assertEqual noms[5], "Fermer"
  -- Icônes stock de KOReader uniquement (existence vérifiée dans
  -- koreader/resources/icons/mdlight).
  for b in *v.barre.boutons
    helpers.assertTrue b.icone\match("^[%w._-]+$"), "nom d'icône simple : #{b.icone}"

push helpers.runTest "ouverture : même taille de case et même marge que le plateau", ->
  base = construire_base!
  v = ouvrir base, PARTIE
  helpers.assertEqual v.disposition.plateau.u, base.disposition.plateau.u, "même côté de case"
  helpers.assertEqual v.marge, base.marge, "même marge"
  helpers.assertEqual v.taille_min_icone, base.taille_min_icone, "même taille minimale d'icône"

push helpers.runTest "ouverture : affiche la position initiale (coup 0)", ->
  base = construire_base!
  dessins = {}
  v = ouvrir base, PARTIE
  helpers.assertEqual v.k, 0, "on s'ouvre au début de la partie archivée"
  helpers.assertEqual #journal, 0, "jeu remis à la position initiale"
  helpers.assertEqual table.concat(grille, ""), "000000000", "grille vide"
  l = lignes v
  helpers.assertEqual l[#l], "Position initiale (0 / 3)"
  helpers.assertTrue l[1]\match("2026%-10%-13"), "date de la partie en tête : #{l[1]}"
  helpers.assertTrue l[1]\match("Alice"), "noms des joueurs"
  helpers.assertTrue l[1]\match("Machine")
  helpers.assertEqual #dessins, 1, "plateau dessiné à l'ouverture"

push helpers.runTest "navigation : suivant / précédent, bornes et boutons inactifs", ->
  base = construire_base!
  v = ouvrir base, PARTIE
  helpers.assertFalse actif(v, "precedent"), "« précédent » inactif au début"
  helpers.assertFalse actif(v, "debut"), "« début » inactif au début"
  helpers.assertTrue actif(v, "suivant"), "« suivant » actif"
  helpers.assertTrue actif(v, "fin"), "« fin » actif"
  -- Deux taps « précédent » sans effet (borne 0).
  taper v, "precedent"
  helpers.assertEqual v.k, 0, "borne basse respectée"
  taper v, "debut"
  helpers.assertEqual v.k, 0
  -- Trois « suivant ».
  for i = 1, 3
    taper v, "suivant"
  helpers.assertEqual v.k, 3, "au bout de la partie"
  helpers.assertFalse actif(v, "suivant"), "« suivant » inactif à la fin"
  helpers.assertFalse actif(v, "fin"), "« fin » inactif à la fin"
  helpers.assertTrue actif(v, "precedent")
  taper v, "suivant"
  helpers.assertEqual v.k, 3, "borne haute respectée"
  -- Retour au milieu, puis « fin ».
  taper v, "precedent"
  helpers.assertEqual v.k, 2, "un pas en arrière"
  helpers.assertEqual #journal, 2, "rejeu depuis le début, pas cumulatif"
  taper v, "fin"
  helpers.assertEqual v.k, 3, "retour à la fin"
  taper v, "debut"
  helpers.assertEqual v.k, 0, "retour au début"

push helpers.runTest "navigation : le dessin utilise def.dessiner et la taille de case", ->
  base = construire_base!
  dessins = {}
  v = ouvrir base, PARTIE
  taper v, "suivant"
  helpers.assertTrue #dessins >= 2, "redessiné après navigation"
  d = dessins[#dessins]
  helpers.assertEqual d.u, base.disposition.plateau.u, "même u que le plateau"
  helpers.assertEqual d.ctx.u, base.disposition.plateau.u, "ctx.u cohérent"

push helpers.runTest "état : « Coup k / N : camp coup », du texte réel du jeu", ->
  base = construire_base!
  v = ouvrir base, PARTIE
  taper v, "suivant"
  l = lignes v
  helpers.assertEqual l[#l], "Coup 1 / 3 : blancs c1", "premier coup, camp des blancs"
  taper v, "suivant"
  helpers.assertEqual (lignes v)[#(lignes v)], "Coup 2 / 3 : noirs c5", "deuxième coup, camp des noirs"
  taper v, "suivant"
  helpers.assertEqual (lignes v)[#(lignes v)], "Coup 3 / 3 : blancs c9", "troisième coup"

push helpers.runTest "état : annotation opts.annotations (k) affichée", ->
  base = construire_base!
  -- On ne retient que les VISITES SUCCESSIVES (la ligne d'état est recomposée
  -- à chaque affichage) : elles doivent suivre l'ordre des positions.
  vues = {}
  v = ouvrir base, PARTIE, {
    annotations: (k) ->
      vues[#vues + 1] = k if #vues == 0 or vues[#vues] != k
      if k == 2 then {texte: "Noirs développe un pion", classe: "pitfall"} else {texte: "", classe: ""}
  }
  helpers.assertEqual (lignes v)[#(lignes v)], "Position initiale (0 / 3)", "pas d'annotation vide"
  taper v, "suivant"
  taper v, "suivant"
  l = lignes v
  helpers.assertEqual l[#l], "Noirs développe un pion", "annotation affichée sous le coup"
  helpers.assertEqual l[#l - 1], "Coup 2 / 3 : noirs c5", "le coup reste au-dessus"
  helpers.assertEqual table.concat(vues, ","), "0,1,2", "annotation demandée pour chaque position visitée"

push helpers.runTest "partie vide : ouverture propre, ni coup ni annotation cassante", ->
  base = construire_base!
  dessins = {}
  v = ouvrir base, {jeu: "vision", resultat: "1-0", coups: {}}, {
    annotations: -> nil
  }
  helpers.assertEqual v.k, 0, "aucun coup"
  helpers.assertEqual v.n, 0, "liste vide"
  helpers.assertEqual (lignes v)[#(lignes v)], "Position initiale (0 / 0)"
  helpers.assertFalse actif(v, "suivant"), "« suivant » inactif"
  helpers.assertFalse actif(v, "fin"), "« fin » inactif"
  taper v, "suivant"
  helpers.assertEqual v.k, 0, "reste en place"
  v\fermer!
  helpers.assertEqual def.exporter!, base.def.exporter!, "partie en cours intacte"

push helpers.runTest "coup illégal dans l'archive : message et arrêt propre", ->
  base = construire_base!
  snap = def.exporter!
  dessins = {}
  v = ouvrir base, {jeu: "vision", date: "2026-10-13", resultat: "*", coups: {"c1", "c5", "c1"}}
  helpers.assertEqual v.k, 0
  taper v, "suivant"
  helpers.assertEqual v.k, 1, "le premier coup passe"
  taper v, "suivant"
  avant = #dessins
  taper v, "suivant"
  helpers.assertEqual v.k, 2, "le coup illégal n'avance pas"
  helpers.assertEqual #dessins, avant, "aucun redessin : l'image reste celle du coup valide"
  helpers.assertTrue v.erreur, "erreur mémorisée"
  l = lignes v
  helpers.assertTrue l[#l]\match("Coup n°3"), "message lisible : #{l[#l]}"
  helpers.assertTrue l[#l]\match("c1"), "le coup fautif est cité"
  -- Le rejeu est reparti de zéro : la position affichée reste celle de k=2.
  helpers.assertEqual #journal, 2, "position du dernier coup valide conservée"
  helpers.assertEqual table.concat(grille, ""), "100020000"
  -- Navigation vers le début possible malgré l'erreur.
  taper v, "debut"
  helpers.assertEqual v.k, 0
  helpers.assertEqual #journal, 0, "retour à la position initiale"
  -- La fermeture restitue la partie en cours.
  v\fermer!
  helpers.assertEqual def.exporter!, snap, "partie en cours restaurée"

push helpers.runTest "fermeture : la partie en cours est EXACTEMENT restituée", ->
  base, redessins = construire_base!
  snap = def.exporter!
  v = ouvrir base, PARTIE
  taper v, "suivant"
  taper v, "suivant"
  helpers.assertNotEqual def.exporter!, snap, "la visionneuse a modifié le jeu"
  faux.UIManager.fermetures = {}
  v\fermer!
  helpers.assertEqual def.exporter!, snap, "def.exporter! identique après fermeture"
  helpers.assertEqual faux.UIManager.fermetures[1], v, "widget fermé par UIManager"
  helpers.assertTrue redessins.n >= 1, "le plateau du jeu a été redessiné"

push helpers.runTest "fermeture par UIManager (onCloseWidget) : même restitution", ->
  base = construire_base!
  snap = def.exporter!
  v = ouvrir base, PARTIE
  taper v, "fin"
  v\onCloseWidget!
  helpers.assertEqual def.exporter!, snap, "partie en cours restituée"
  -- Idempotent : une seconde fermeture ne rebruit pas l'état.
  v\onCloseWidget!
  v\fermer!
  helpers.assertEqual def.exporter!, snap, "toujours restituée"

push helpers.runTest "apuis longs : nom du bouton affiché", ->
  base = construire_base!
  v = ouvrir base, PARTIE
  faux.UIManager.affichages = {}
  b = v.barre.boutons[3]
  v\onHold nil, {pos: {x: b.rect.x + 1, y: b.rect.y + 1}}
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual d.text, "Coup suivant"
  helpers.assertTrue d.modal

push helpers.runTest "tap sur le plateau : sans effet (aucune interaction de jeu)", ->
  base = construire_base!
  v = ouvrir base, PARTIE
  dessins = {}
  p = v.disposition.plateau
  v\onTap nil, {pos: {x: p.x + 1, y: p.y + 1}}
  helpers.assertEqual v.k, 0, "aucun coup joué depuis le plateau"
  helpers.assertEqual #journal, 0, "le jeu n'a pas bougé"
  helpers.assertEqual #dessins, 0, "aucun redessin"

push helpers.runTest "zones tactiles : un tap et un appui long par bouton, aucun sur le plateau", ->
  base = construire_base!
  v = ouvrir base, PARTIE
  helpers.assertEqual #v.ges_events.Tap, 5
  helpers.assertEqual #v.ges_events.Hold, 5
  vus = {}
  for b in *v.barre.boutons
    vus["#{b.rect.x},#{b.rect.y},#{b.rect.w},#{b.rect.h}"] = true
  n = 0
  for _ in pairs vus
    n += 1
  helpers.assertEqual n, 5, "rectangles distincts"
  for b in *v.barre.boutons
    helpers.assertEqual b.rect.w, b.rect.h, "bouton carré"

push helpers.runTest "la partie reçue n'est pas modifiée par la navigation", ->
  base = construire_base!
  v = ouvrir base, PARTIE
  taper v, "fin"
  helpers.assertEqual table.concat(PARTIE.coups, ","), "c1,c5,c9", "liste de la partie intacte"
  helpers.assertEqual v.n, 3

push helpers.runTest "jeu sans def.rejouer : message lisible, pas de plantage", ->
  base = construire_base!
  snap = def.exporter!
  vrai_rejouer = def.rejouer
  def.rejouer = nil
  v = ouvrir base, PARTIE
  helpers.assertTrue v.erreur, "erreur signalée"
  l = lignes v
  helpers.assertTrue l[#l]\match("indisponible"), "message lisible : #{l[#l]}"
  helpers.assertEqual v.k, 0, "aucun coup alloué"
  taper v, "suivant"
  helpers.assertEqual v.k, 0, "aucun coup alloué"
  def.rejouer = vrai_rejouer
  v\fermer!
  helpers.assertEqual def.exporter!, snap, "partie en cours restaurée"

-- -- Taille de l'écran : portrait -> paysage --------------------------------
-- Même défaut que la base : width/height figés au niveau de la classe. Une
-- visionneuse ouverte en paysage gardait la disposition de la première
-- ouverture (portrait) : barre et texte hors écran.
push helpers.runTest "taille d'écran : une visionneuse ouverte en paysage suit la nouvelle taille", ->
  faux.fixer_taille 600, 800
  base = construire_base!
  v = ouvrir base, PARTIE
  p1 = v.disposition.plateau
  -- Passage en paysage SANS recharger le module.
  faux.fixer_taille 1000, 500
  base2 = construire_base!
  v2 = ouvrir base2, PARTIE
  helpers.assertEqual v2.width, 1000, "nouvelle largeur lue"
  helpers.assertEqual v2.height, 500, "nouvelle hauteur lue"
  helpers.assertNotEqual v2.disposition.plateau.w, p1.w, "le plateau suit la nouvelle largeur"
  for b in *v2.barre.boutons
    helpers.assertTrue b.rect.x < 1000 and b.rect.y < 500, "bouton #{b.nom} dans le nouvel écran"
  v2\fermer!
  faux.fixer_taille 600, 800

push helpers.runTest "onSetRotationMode : la visionneuse déjà ouverte recalcule sa disposition", ->
  faux.fixer_taille 600, 800
  base = construire_base!
  v = ouvrir base, PARTIE
  avant = v.disposition.plateau
  dessins = {}
  faux.fixer_taille 1000, 500
  v\onSetRotationMode 1
  helpers.assertEqual v.width, 1000, "largeur relue sur l'événement"
  helpers.assertEqual v.height, 500, "hauteur relue sur l'événement"
  helpers.assertNotEqual v.disposition.plateau.w, avant.w, "disposition recalculée"
  helpers.assertEqual v.bb\getWidth!, v.disposition.plateau.w, "tampon redimensionné"
  helpers.assertEqual #v.ges_events.Tap, 5, "zones tactiles reconstruites"
  helpers.assertTrue #dessins > 0, "plateau redessiné"
  v\fermer!
  faux.fixer_taille 600, 800

os.exit 1 if not helpers.report results
print "All tests passed"

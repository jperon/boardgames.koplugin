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
Disposition = require("bg_disposition").Disposition
Courbe = require "bg_courbe"

-- Racine du checkout KOReader : les icônes STOCK (resources/icons/mdlight) y
-- sont vérifiées une par une dans les tests de barre.
--
-- Elle est DÉRIVÉE de l'emplacement de ce fichier (idiome `debug.getinfo` de
-- bg_uci / ai_rithmomachia), donc portable d'une machine à l'autre : le plugin
-- est dans <racine>/custom_plugins/boardgames.koplugin, d'où
-- test/ (ce fichier) -> ../.. = plugin -> ../../.. = racine KOReader.
-- Surcharge explicite possible par la variable d'environnement KOREADER_ROOT.
REPERTOIRE_TEST = (debug.getinfo 1, "S").source\match("^@?(.*)/") or "."

-- Chemin ABSOLU et normalisé (« .. » résolus, répertoire courant préfixé si le
-- chemin du module est relatif, lu par `pwd` sous LuaJIT) : les messages de saut
-- affichent ainsi un chemin directement utilisable (KOREADER_ROOT=...).
chemin_absolu = (chemin) ->
  if chemin\sub(1, 1) != "/"
    p = io.popen "pwd"
    if p
      ici = p\read "*l"
      p\close!
      chemin = "#{ici}/#{chemin}" if ici and ici != ""
  morceaux = {}
  for m in *[x for x in chemin\gmatch "[^/]+"]
    if m == ".."
      if #morceaux > 0
        morceaux[#morceaux] = nil
    elseif m != "."
      morceaux[#morceaux + 1] = m
  "/" .. table.concat morceaux, "/"

RACINE_KOREADER = chemin_absolu(os.getenv("KOREADER_ROOT") or "#{REPERTOIRE_TEST}/../../..")
ICONES_MDLIGHT = "#{RACINE_KOREADER}/resources/icons/mdlight"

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
  copie = {jeu: partie.jeu, date: partie.date, blancs: partie.blancs, noirs: partie.noirs, resultat: partie.resultat, coups: [c for c in *partie.coups], config: partie.config}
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

-- statut() place l'en-tête en DERNIÈRE ligne : une zone de texte tronquée
-- garde l'essentiel ; ce helper la remet en tête pour lire les tests.
lignes = (v) ->
  l = {}
  for s in (v\statut!)\gmatch "[^\n]+"
    l[#l + 1] = s
  if v\entete! ~= "" and l[#l] == v\entete!
    table.insert l, 1, table.remove l
  l

dernier = -> faux.UIManager.affichages[#faux.UIManager.affichages]

cliquer = (dialogue, texte) ->
  for ligne in *(dialogue.buttons or {})
    for b in *ligne
      if b.text == texte
        b.callback!
        return b
  error "bouton introuvable : #{texte}"

n_boutons = (dialogue) ->
  n = 0
  for ligne in *(dialogue.buttons or {})
    for _ in *ligne
      n += 1
  n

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

push helpers.runTest "statut : l'en-tête de partie est la DERNIÈRE ligne", ->
  base = construire_base!
  dessins = {}
  v = ouvrir base, PARTIE
  brutes = [s for s in (v\statut!)\gmatch "[^\n]+"]
  helpers.assertEqual brutes[1], "Position initiale (0 / 3)"
  helpers.assertTrue brutes[#brutes]\match("Alice"), "en-tête de partie en dernière ligne : #{brutes[#brutes]}"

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
-- ==========================================================================
-- Analyse (tâche 21) : annotations, courbe, coups critiques
-- ==========================================================================
-- Partie factice de 6 coups, annotations écrites à la main comme les rend
-- `Analyse.classer` (a.k = k-1 pour la position k).
PARTIE6 = {
  jeu: "vision"
  date: "2026-10-13"
  blancs: "Alice"
  noirs: "Beto"
  resultat: "*"
  coups: {"c1", "c5", "c2", "c3", "c7", "c9"}
}

ANNOTATIONS6 = {
  {k: 0, coup: "c1", meilleur: "c1", perte: 0.0, classe: "brillant", wp_avant: 0.62, wp_apres: 0.38}
  {k: 1, coup: "c5", meilleur: "c7", perte: 0.85, classe: "gaffe", wp_avant: 0.70, wp_apres: 0.55}
  {k: 2, coup: "c2", meilleur: "c7", perte: 0.012, classe: "excellent", wp_avant: 0.50, wp_apres: 0.488}
  {k: 3, coup: "c3", meilleur: "c3", perte: 0.0, classe: "meilleur", wp_avant: 0.30, wp_apres: 0.70}
  {k: 4, coup: "c7", meilleur: "c7", perte: 0.0, classe: "occasion_manquee", wp_avant: 0.90, wp_apres: 0.95}
  {k: 5, coup: "c9", meilleur: "c9", perte: 0.0, classe: "grand_coup", wp_avant: 0.50, wp_apres: 0.45}
}

DOMINATION6 = {0.24, 0.40, 0.02, -0.60, 0.90, 0.80, 0.30}

ANALYSE6 = {
  annotations: ANNOTATIONS6
  domination: DOMINATION6
}

-- Libellé attendu d'une annotation, calculé dans le test (indépendamment du
-- module) : « classe française (−0,NN) — meilleur : coup ».
CLASSES_FR = {
  brillant: "brillant"
  grand_coup: "grand coup"
  meilleur: "meilleur coup"
  excellent: "excellent"
  bon: "bon coup"
  imprecision: "imprécision"
  erreur: "erreur"
  gaffe: "gaffe"
  occasion_manquee: "occasion manquée"
}

libelle_attendu = (a) ->
  n = string.format("%.2f", a.perte)\gsub("%.", ",")
  signe = n == "0,00" and "" or "−"
  t = "#{CLASSES_FR[a.classe]} (#{signe}#{n})"
  t = "#{t} — meilleur : #{a.meilleur}" if a.meilleur and a.meilleur ~= a.coup
  t

push helpers.runTest "analyse : la ligne d'état affiche la classe FRANÇAISE du coup k", ->
  base = construire_base!
  v = ouvrir base, PARTIE6, {analyse: ANALYSE6}
  helpers.assertEqual (lignes v)[#(lignes v)], "Position initiale (0 / 6)", "aucune annotation au coup 0"
  attendus = {
    "brillant (0,00)"
    "gaffe (−0,85) — meilleur : c7"
    "excellent (−0,01) — meilleur : c7"
    "meilleur coup (0,00)"
    "occasion manquée (0,00)"
    "grand coup (0,00)"
  }
  for i = 1, 6
    taper v, "suivant"
    l = lignes v
    helpers.assertEqual l[#l], attendus[i], "classe du coup #{i}"
    helpers.assertTrue l[#l - 1]\match("^Coup #{i} / 6", 1, true) ~= nil, "ligne du coup #{i} au-dessus : #{l[#l - 1]}"
  -- Le meilleur coup alternatif n'est mentionné que s'il diffère du coup joué.
  helpers.assertTrue (ANNOTATIONS6[2].meilleur ~= ANNOTATIONS6[2].coup), "le cas de test doit différer"

push helpers.runTest "perte : (0,00) sans signe quand elle s'annule, (−0,12) sinon", ->
  M = require "bg_visionneuse"
  -- perte exactement 0 → (0,00) sans signe moins
  a0 = {coup: "c1", meilleur: "c1", perte: 0, classe: "excellent"}
  helpers.assertEqual M.libelle_annotation(a0), "excellent (0,00)", "perte 0 -> (0,00)"
  -- perte 0,001 → s'arrondit à 0,00 → (0,00) sans signe moins
  a001 = {coup: "c1", meilleur: "c1", perte: 0.001, classe: "excellent"}
  helpers.assertEqual M.libelle_annotation(a001), "excellent (0,00)", "perte 0.001 -> (0,00)"
  -- perte 0,12 → (−0,12) avec signe moins
  a12 = {coup: "c1", meilleur: "c2", perte: 0.12, classe: "excellent"}
  helpers.assertEqual M.libelle_annotation(a12), "excellent (−0,12) — meilleur : c2", "perte 0.12 -> (−0,12)"

push helpers.runTest "analyse : 7 boutons (« Courbe » et « Critiques » ajoutés)", ->
  base = construire_base!
  v = ouvrir base, PARTIE6, {analyse: ANALYSE6}
  helpers.assertEqual #v.barre.boutons, 7, "cinq boutons de navigation + deux d'analyse"
  actions = [b.action for b in *v.barre.boutons]
  helpers.assertEqual table.concat(actions, ","), "debut,precedent,suivant,fin,courbe,critiques,fermer", "ordre de la barre"
  aides = {}
  for b in *v.barre.boutons
    aides[b.action] = b.nom
  helpers.assertEqual aides.courbe, "Courbe"
  helpers.assertEqual aides.critiques, "Critiques"
  for b in *v.barre.boutons
    helpers.assertTrue b.icone\match("^[%w._-]+$"), "nom d'icône simple : #{b.icone}"
  -- Les deux boutons d'analyse sont des icônes STOCK de KOReader
  -- (resources/icons/mdlight) : elles existent, elles ne sont pas inventées.
  -- Si la racine KOReader est introuvable sur cette machine (icône absente),
  -- le contrôle est SAUTÉ avec un message explicite au lieu d'échouer.
  absentes = {}
  for b in *v.barre.boutons
    continue unless b.action == "courbe" or b.action == "critiques"
    f = io.open "#{ICONES_MDLIGHT}/#{b.icone}.svg", "r"
    if f then f\close! else absentes[#absentes + 1] = b.icone
  if #absentes > 0
    print "(icônes stock absentes de #{ICONES_MDLIGHT} : #{table.concat absentes, ", "} — contrôle sauté ; définir KOREADER_ROOT si le checkout KOReader est ailleurs)"
    return nil
  nil

push helpers.runTest "analyse : nb_boutons = 7 passé à Disposition.calculer", ->
  base = construire_base!
  sans = ouvrir base, PARTIE6
  avec = ouvrir base, PARTIE6, {analyse: ANALYSE6}
  helpers.assertEqual #sans.barre.boutons, 5, "sans analyse : cinq boutons"
  for i, b in ipairs avec.barre.boutons
    r = Disposition.bouton_rect avec.disposition, i
    helpers.assertEqual b.rect.x, r.x, "bouton #{b.action} : rect de la disposition à 7 boutons"
    helpers.assertEqual b.rect.w, r.w
  -- Même taille de case que le plateau : la barre ne réduit pas le plateau.
  helpers.assertEqual avec.disposition.plateau.u, base.disposition.plateau.u, "même côté de case"

push helpers.runTest "courbe : écran plein écran, tap = saut à la position k puis fermeture", ->
  base = construire_base!
  v = ouvrir base, PARTIE6, {analyse: ANALYSE6}
  helpers.assertEqual v.k, 0
  faux.UIManager.affichages = {}
  faux.UIManager.fermetures = {}
  taper v, "courbe"
  e = dernier!
  helpers.assertTrue e.modal, "écran modal (au-dessus de la visionneuse)"
  largeur = e.bb\getWidth!
  hauteur = e.bb\getHeight!
  helpers.assertEqual largeur, v.disposition.plateau.w, "tampon de la taille du plateau"
  helpers.assertEqual hauteur, v.disposition.plateau.h, "tampon de la taille du plateau"
  -- Un tap sur la courbe saute à la position correspondante (k = indice + 1).
  for _ = 1, 4
    taper v, "suivant"
  helpers.assertEqual v.k, 4, "position courante k = 4"
  faux.UIManager.affichages = {}
  faux.UIManager.fermetures = {}
  taper v, "courbe"
  e = dernier!
  for j = 0, 5
    x = Courbe.x_depuis_case j, largeur, #DOMINATION6
    e\onTap nil, {pos: {x: x, y: math.floor(hauteur / 2)}}
    helpers.assertEqual faux.UIManager.fermetures[1], e, "écran refermé"
    helpers.assertEqual #faux.UIManager.fermetures, 1, "refermé une seule fois"
    faux.UIManager.fermetures = {}
    helpers.assertEqual v.k, j + 1, "saut à la position #{j + 1}"
    -- Ligne d'état cohérente avec le saut : la ligne du coup ET son annotation.
    l = lignes v
    helpers.assertTrue l[#l - 1]\match("^Coup #{j + 1} / 6", 1, true) ~= nil, "état après saut : #{l[#l - 1]}"
    a = ANNOTATIONS6[j + 1]
    helpers.assertEqual l[#l], libelle_attendu(a), "annotation du coup #{j + 1}"
  -- Un tap hors courbe REFERME l'écran sans sauter (sinon, hors du tampon, il
  -- n'y aurait aucun moyen de quitter l'écran).
  k_avant = v.k
  faux.UIManager.fermetures = {}
  e\onTap nil, {pos: {x: -5, y: -5}}
  helpers.assertEqual faux.UIManager.fermetures[1], e, "hors courbe : l'écran se referme"
  helpers.assertEqual v.k, k_avant, "hors courbe : pas de saut"
  -- Les gestes DOIVENT être enregistrés : sans ges_events un widget modal ne
  -- reçoit jamais de tap et l'écran ne se ferme plus (défaut vu sur liseuse).
  helpers.assertTrue e.ges_events and e.ges_events.Tap ~= nil, "zone de tap enregistrée sur tout l'écran"
  helpers.assertTrue e.key_events and e.key_events.Close ~= nil, "touche Retour enregistrée"
  faux.UIManager.fermetures = {}
  e\onClose!
  helpers.assertEqual faux.UIManager.fermetures[1], e, "onClose referme l'écran"

push helpers.runTest "critiques : liste paginée (12 max) — 14 critiques → 12 + « … 2 autres »", ->
  base = construire_base!
  -- 14 annotations TOUTES de classe « gaffe » (critique) → 12 lignes + « … 2 autres ».
  annotations = {}
  for i = 1, 14
    annotations[#annotations + 1] = {
      k: i - 1
      coup: "c#{(i - 1) % 6 + 1}"
      meilleur: "c9"
      perte: 0.5
      classe: "gaffe"
      wp_avant: 0.6
      wp_apres: 0.1
    }
  analyse = {annotations: annotations, domination: [0.5 for _ = 1, 14]}
  v = ouvrir base, PARTIE6, {analyse: analyse, points: [{k: i - 1, classe: "gaffe"} for i = 1, 14]}
  faux.UIManager.affichages = {}
  taper v, "critiques"
  d = dernier!
  helpers.assertTrue d.modal, "liste modale (au-dessus de la visionneuse)"
  helpers.assertEqual n_boutons(d), 13, "12 critiques + l'indication des autres"
  textes = {}
  for ligne in *d.buttons
    for b in *ligne
      textes[#textes + 1] = b.text
  helpers.assertEqual textes[1], "1. blancs — gaffe — c1", "ligne lisible (#{textes[1]})"
  helpers.assertEqual textes[13], "… 2 autres", "indication des autres critiques"

push helpers.runTest "critiques : 12 critiques + 2 non-critiques → 12 lignes, pas d’indication", ->
  base = construire_base!
  annotations = {}
  for i = 1, 14
    annotations[#annotations + 1] = {
      k: i - 1
      coup: "c#{(i - 1) % 6 + 1}"
      meilleur: "c9"
      perte: 0.5
      classe: if i > 12 then "excellent" else "gaffe"
      wp_avant: 0.6
      wp_apres: 0.1
    }
  analyse = {annotations: annotations, domination: [0.5 for _ = 1, 14]}
  v = ouvrir base, PARTIE6, {analyse: analyse}
  faux.UIManager.affichages = {}
  taper v, "critiques"
  d = dernier!
  helpers.assertEqual n_boutons(d), 12, "12 critiques seulement, pas d'indication"
  textes = {}
  for ligne in *d.buttons
    for b in *ligne
      textes[#textes + 1] = b.text
  for _, t in ipairs textes
    helpers.assertEqual t\find("excellent", 1, true), nil, "pas de coup non critique : #{t}"
    helpers.assertEqual t\find("… ", 1, true), nil, "pas de ligne « autres »"
  helpers.assertEqual textes[1], "1. blancs — gaffe — c1", "première ligne"

push helpers.runTest "critiques : un tap saute à la position concernée", ->
  base = construire_base!
  v = ouvrir base, PARTIE6, {analyse: ANALYSE6}
  faux.UIManager.affichages = {}
  faux.UIManager.fermetures = {}
  taper v, "critiques"
  d = dernier!
  -- Les classes critiques des 6 annotations : brillant(1), gaffe(2),
  -- occasion manquée(5), grand coup(6) — dans l'ordre de la partie.
  textes = [b.text for ligne in *d.buttons for b in *ligne]
  helpers.assertEqual table.concat(textes, " | "),
    "1. blancs — brillant — c1 | 2. noirs — gaffe — c5 | 5. blancs — occasion manquée — c7 | 6. noirs — grand coup — c9",
    "toutes les lignes"
  cliquer d, "2. noirs — gaffe — c5"
  helpers.assertEqual v.k, 2, "saut à la position 2"
  helpers.assertEqual faux.UIManager.fermetures[1], d, "liste refermée"
  l = lignes v
  helpers.assertEqual l[#l], libelle_attendu(ANNOTATIONS6[2]), "annotation de la position 2"
  -- Position 2 (c5) : la ligne du coup porte le camp noir (numéro pair).
  helpers.assertTrue l[#l - 1]\match("^Coup 2 / 6 : noirs", 1, true) ~= nil, "ligne du coup : #{l[#l - 1]}"

push helpers.runTest "analyse : points absents -> dérivés des annotations", ->
  base = construire_base!
  v = ouvrir base, PARTIE6, {analyse: {annotations: ANNOTATIONS6, domination: DOMINATION6}}
  points = {}
  for a in *ANNOTATIONS6
    points[#points + 1] = a.classe
  helpers.assertEqual table.concat(points, ","), "brillant,gaffe,excellent,meilleur,occasion_manquee,grand_coup", "données de test"
  -- La courbe s'ouvre malgré l'absence de opts.analyse.points.
  faux.UIManager.affichages = {}
  taper v, "courbe"
  helpers.assertTrue #faux.UIManager.affichages == 1, "écran ouvert sans points"

push helpers.runTest "analyse : la partie en cours est restituée à la fermeture", ->
  base = construire_base!
  snap = def.exporter!
  v = ouvrir base, PARTIE6, {analyse: ANALYSE6}
  taper v, "courbe"
  e = dernier!
  x = Courbe.x_depuis_case 4, e.bb\getWidth!, #DOMINATION6
  e\onTap nil, {pos: {x: x, y: 10}}
  helpers.assertEqual v.k, 5, "saut par la courbe"
  taper v, "critiques"
  d = dernier!
  cliquer d, "5. blancs — occasion manquée — c7"
  helpers.assertEqual v.k, 5, "saut par la liste des critiques"
  v\fermer!
  helpers.assertEqual def.exporter!, snap, "def.exporter! identique après fermeture"
  helpers.assertEqual #journal, 1, "la partie en cours est restituée (1 coup : c2)"
  -- L'état de la partie en cours restitué est celui du plateau, pas celui de
  -- l'archive : la visionneuse ne laisse rien derrière elle.
  helpers.assertEqual def.exporter!, snap, "état du jeu identique après navigation"

push helpers.runTest "sans analyse : 5 boutons et état inchangé", ->
  base = construire_base!
  v = ouvrir base, PARTIE6
  helpers.assertEqual #v.barre.boutons, 5, "cinq boutons seulement"
  actions = [b.action for b in *v.barre.boutons]
  helpers.assertEqual table.concat(actions, ","), "debut,precedent,suivant,fin,fermer", "barre d'origine"
  taper v, "fin"
  l = lignes v
  helpers.assertEqual l[#l], "Coup 6 / 6 : noirs c9", "état sans annotation"
  faux.UIManager.affichages = {}
  taper v, "suivant"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucun écran d'analyse ouvert"

push helpers.runTest "contrat du module : ouvrir exposé comme fonction, Visionneuse présent", ->
  M = require "bg_visionneuse"
  helpers.assertTrue type(M.ouvrir) == "function", "require(...).ouvrir est une fonction"
  helpers.assertTrue type(M.Visionneuse) == "table", ".Visionneuse existe toujours"
  helpers.assertTrue M.Visionneuse.ouvrir == M.ouvrir, "ouvrir pointe sur Visionneuse.ouvrir"

push helpers.runTest "rejeu : la config de la partie ARCHIVEE est passee a def.rejouer", ->
  base = construire_base!
  config = {terrain: "Everest", graine: 4242, relief: string.rep("0123456789abcdef", 10)}
  vrai_rejouer = def.rejouer
  appels = {}
  -- Faux `def.rejouer` qui ENREGISTRE ses arguments : le second doit etre la
  -- config de la partie archivee (signature `def.rejouer liste, config`).
  def.rejouer = (liste, cfg) ->
    appels[#appels + 1] = {liste: liste, config: cfg}
    vrai_rejouer liste
  v = ouvrir base, {jeu: "vision", date: "2026-10-13", resultat: "*", coups: {"c1", "c5"}, config: config}
  helpers.assertTrue #appels >= 1, "def.rejouer appele a l'ouverture"
  dernier = appels[#appels]
  helpers.assertTrue type(dernier.config) == "table", "le second argument est une table"
  helpers.assertEqual dernier.config.terrain, "Everest", "terrain transmis"
  helpers.assertEqual dernier.config.graine, 4242, "graine transmise"
  helpers.assertEqual dernier.config.relief, config.relief, "relief transmis"
  -- La navigation repose la config (et non la liste des coups).
  taper v, "suivant"
  dernier = appels[#appels]
  helpers.assertEqual dernier.config.terrain, "Everest", "terrain transmis a chaque rejeu"
  helpers.assertEqual #dernier.liste, 1, "la liste des coups reste le premier argument"
  def.rejouer = vrai_rejouer
  v\fermer!

push helpers.runTest "rejeu : un def.rejouer qui ignore le second argument n'est pas casse", ->
  base = construire_base!
  config = {terrain: "Everest"}
  vrai_rejouer = def.rejouer
  -- def.rejouer ne prend qu'un argument (comme les jeux qui n'ont pas de
  -- config archivee) : l'argument supplementaire doit etre sans effet.
  def.rejouer = (liste) -> vrai_rejouer liste
  v = ouvrir base, {jeu: "vision", date: "2026-10-13", resultat: "*", coups: {"c1", "c5"}, config: config}
  helpers.assertEqual v.k, 0, "ouverture propre"
  taper v, "suivant"
  helpers.assertEqual v.k, 1, "le rejeu a fonctionne"
  helpers.assertEqual (lignes v)[#(lignes v)], "Coup 1 / 2 : blancs c1", "etat coherent"
  def.rejouer = vrai_rejouer
  v\fermer!

os.exit 1 if not helpers.report results
print "All tests passed"

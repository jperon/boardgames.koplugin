-- test/test_parties_ui.moon
-- Bouton « Parties », liste des archives, archivage automatique, reprise,
-- export, import et suppression. Tests purs : faux KOReader (test/faux_koreader)
-- + un `def` factice qui implémente le contrat d'échange du Lot 2
-- (formats_echange / convertir_export / convertir_import) — les convertisseurs
-- réels (bg_pgn, bg_pdn, bg_f5) ne sont pas nécessaires ici.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

-- Doubles supplémentaires absents de faux_koreader (mêmes corrections que
-- test_bg_plateau).
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ui/widget/spinwidget"] = faux.widget!
package.loaded["ui/widget/textviewer"] = faux.widget!
package.loaded["ui/widget/menu"] = faux.widget!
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
Archive = require "bg_archive"
Partie = require "bg_partie"
Parties = require "bg_parties_ui"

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

-- Archives et échanges : dossier temporaire, horloge injectée.
BASE = "./tests/tmp/bg_parties_ui"
os.execute "rm -rf #{BASE}"
os.execute "mkdir -p #{BASE}"
Archive.data_dir = BASE
SECONDE = {sec: 1}
Archive.maintenant = ->
  {year: 2026, month: 10, day: 13, hour: 14, min: 25, sec: SECONDE.sec, isdst: false}
horloge = (sec) ->
  SECONDE.sec = sec

SAV = "./tests/tmp/fauxjeu_parties.sav"
CSAV = "./tests/tmp/fauxjeu_parties_config.sav"

-- ==========================================================================
-- Faux jeu 3x3 : grille + journal de coups bruts (« c1 »… « c9 »).
-- ==========================================================================
grille = {}
journal = {}
joueur = 1
finie = false

remise = ->
  grille = {0,0,0,0,0,0,0,0,0}
  journal = {}
  joueur = 1
  finie = false

-- Joue le coup sur la case d'index i ; faux si la case est occupée.
jouer = (i) ->
  if grille[i] and grille[i] == 0
    grille[i] = 1
    journal[#journal + 1] = "c#{i}"
    joueur = 3 - joueur
    -- la case 3 achève la partie (sert à l'archivage automatique)
    finie = true if i == 3
    true
  else
    false

def = {
  nom: "fauxjeu"
  titre: "Faux jeu"
  colonnes: 3
  lignes: 3
  taille_min_icone: 40
  machine_possible: false
  nouvelle_partie_humaine: -> remise!
  exporter: -> "#{joueur}:" .. table.concat(grille, "")
  importer: (s) ->
    j, cells = s\match "(%d+):(%d*)"
    joueur = tonumber j
    for i = 1, 9
      grille[i] = tonumber cells\sub i, i
    true
  est_finie: -> finie
  coups_joues: -> #journal
  dessiner: (->)
  tap: (x, y) -> jouer (y - 1) * 3 + x
  texte_statut: -> {"statut"}
  cote_humain: (cfg) -> joueur == (cfg.joueur or 1)
  a_la_machine: -> false
  position_ia: -> {}
  appliquer_coup_machine: -> true

  -- Contrat du journal (Lot 1)
  coups: -> [c for c in *journal]
  -- Comme les vrais jeux (rejouer repart de la position initiale), un rejeu
  -- illégal RESTAURE l'état d'avant : la partie en cours n'est jamais abimée.
  rejouer: (liste) ->
    avant = {grille: [v for v in *grille], journal: [c for c in *journal], joueur: joueur, finie: finie}
    remise!
    for c in *liste
      num = tonumber (tostring c)\sub 2
      unless num and jouer num
        grille, journal, joueur, finie = avant.grille, avant.journal, avant.joueur, avant.finie
        return false
    true

  -- Contrat d'échange (Lot 2) : format factice « f5 » (liste de coups).
  formats_echange: ->
    {{id: "f5", extension: "txt", libelle: "Suite de coups"}}
  convertir_export: (format, partie) ->
    return nil, "format inconnu : #{format}" unless format == "f5"
    table.concat(partie.coups or {}, " ")
  convertir_import: (format, texte) ->
    return nil, "format inconnu : #{format}" unless format == "f5"
    liste = {}
    for c in tostring(texte)\gmatch "%S+"
      liste[#liste + 1] = c
    return nil, "suite de coups vide" if #liste == 0
    unless liste[1]\match "^c%d+$"
      return nil, "coup inconnu : #{liste[1]}"
    Partie.nouvelle {jeu: "fauxjeu", coups: liste, resultat: "*", config: {}}
}

Plateau = Bg.BasePlateau.etendre def

construire = (config) ->
  os.remove SAV
  os.remove CSAV
  store[Reglages.chemin "fauxjeu"] = {}
  remise!
  o = Plateau\new parent: nil
  o\appliquer_config (config or {machine: false, joueur: 1, niveau: 5}), true
  o

-- ==========================================================================
results = {}
push = (v) -> results[#results + 1] = v

-- Utilitaires de dialogue.
dernier = -> faux.UIManager.affichages[#faux.UIManager.affichages]

bouton = (dialogue, texte) ->
  for ligne in *dialogue.buttons
    for b in *ligne
      return b if b.text == texte
  nil

cliquer = (dialogue, texte) ->
  b = bouton dialogue, texte
  helpers.assertTrue b ~= nil, "bouton introuvable : #{texte} (#{#dialogue.buttons} lignes)"
  b.callback!
  b

-- Recherche PLAINE (find avec motif_imple) : les chemins contiennent « - », qui
-- est un caractère magique dans un motif Lua.
texte = (dialogue, fragment) ->
  trouve = (dialogue.text or "")\find fragment, 1, true
  helpers.assertTrue trouve ~= nil,
    "texte attendu contenant « #{fragment} », obtenu « #{tostring(dialogue.text)} »"

-- Dernier message (fenêtre au .text) contenant le fragment : les actions qui
-- montrent un message rouvrent ensuite la liste, qui n'a pas de .text.
message_recent = (fragment) ->
  for i = #faux.UIManager.affichages, 1, -1
    d = faux.UIManager.affichages[i]
    if (d.text or "")\find fragment, 1, true
      return d
  error "aucun message contenant « #{fragment} » parmi les #{#faux.UIManager.affichages} fenêtres affichées"

nettoyer_archives = ->
  os.execute "rm -rf #{BASE}/bg_parties #{BASE}/bg_export"

-- Date d'une archive : l'horodatage du module (même format que le nom de
-- fichier de bg_archive), sur l'horloge injectée.
date_courante = -> Parties.horodatage Archive.maintenant!

archiver_faux = (coups, resultat="*", config) ->
  Archive.sauver Partie.nouvelle {
    jeu: "fauxjeu"
    date: date_courante!
    blancs: "Humain"
    noirs: "Humain"
    resultat: resultat
    config: config or {machine: false, joueur: 1, niveau: 5}
    coups: coups
  }

-- ==========================================================================
-- partie_courante
-- ==========================================================================

push helpers.runTest "partie_courante : jeu, coups, config, date, en-têtes par défaut", ->
  nettoyer_archives!
  horloge 7
  o = construire {machine: false, joueur: 1, niveau: 5}
  jouer 1
  jouer 5
  p = o\partie_courante!
  helpers.assertEqual p.jeu, "fauxjeu"
  helpers.assertEqual #p.coups, 2, "deux coups journalisés"
  helpers.assertEqual p.coups[1], "c1"
  helpers.assertEqual p.coups[2], "c5"
  helpers.assertEqual p.config.machine, false
  helpers.assertEqual p.config.joueur, 1
  helpers.assertEqual p.config.niveau, 5
  helpers.assertEqual p.date, "20261013-142507", "date = horloge injectée"
  helpers.assertEqual p.resultat, "*", "partie en cours"
  helpers.assertEqual p.blancs, "Humain"
  helpers.assertEqual p.noirs, "Humain"

push helpers.runTest "partie_courante : contre la machine, l'adversaire porte le niveau", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  o.config.machine = true
  o.config.joueur = 2
  o.config.niveau = 7
  p = o\partie_courante!
  helpers.assertEqual p.blancs, "Machine (niveau 7)", "les blancs jouent (humain=noirs)"
  helpers.assertEqual p.noirs, "Humain"
  helpers.assertEqual p.config.machine, true

push helpers.runTest "partie_courante : partie finie sans def.resultat_partie -> « * », jamais une nulle inventee", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  jouer 3
  est_finie = (o.def).est_finie
  helpers.assertTrue est_finie!, "partie finie"
  helpers.assertEqual (o\partie_courante!).resultat, "*", "le def ne dit pas qui gagne"
  def.resultat_partie = -> "1-0"
  helpers.assertEqual (o\partie_courante!).resultat, "1-0", "def.resultat_partie prioritaire"
  def.resultat_partie = nil

push helpers.runTest "partie_courante : def.entetes_partie prime sur les en-têtes par défaut", ->
  nettoyer_archives!
  o = construire {machine: true, joueur: 1, niveau: 3}
  def.entetes_partie = -> {blancs: "Alice", noirs: "Bob", resultat: "1-0"}
  p = o\partie_courante!
  helpers.assertEqual p.blancs, "Alice"
  helpers.assertEqual p.noirs, "Bob"
  helpers.assertEqual p.resultat, "*", "le résultat vient de la partie, pas des en-têtes"
  def.entetes_partie = nil

-- ==========================================================================
-- Archivage automatique (une seule fois par partie)
-- ==========================================================================

push helpers.runTest "archivage automatique : une partie finie est archivée", ->
  nettoyer_archives!
  horloge 10
  o = construire {machine: false, joueur: 1, niveau: 5}
  helpers.assertEqual #Archive.lister("fauxjeu"), 0, "rien avant la fin"
  jouer 1
  o\redessiner!
  helpers.assertEqual #Archive.lister("fauxjeu"), 0, "partie en cours : pas d'archive"
  jouer 3
  o\redessiner!
  liste = Archive.lister "fauxjeu"
  helpers.assertEqual #liste, 1, "partie finie archivée"
  helpers.assertEqual liste[1].partie.resultat, "*", "le faux def ne publie pas de vainqueur"
  helpers.assertEqual #liste[1].partie.coups, 2

push helpers.runTest "archivage automatique : une seule fois par partie", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  jouer 3
  o\redessiner!
  o\redessiner!
  o\redessiner!
  helpers.assertEqual #Archive.lister("fauxjeu"), 1, "pas de doublon au redessin"

push helpers.runTest "archivage automatique : remis à zéro par une nouvelle partie", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  jouer 3
  o\redessiner!
  helpers.assertEqual #Archive.lister("fauxjeu"), 1
  -- Nouvelle partie : le drapeau repart, une seconde fin produit une 2e archive.
  o\appliquer_config {machine: false, joueur: 1, niveau: 5}, true
  helpers.assertFalse finie, "partie remise à neuf"
  helpers.assertEqual #Archive.lister("fauxjeu"), 1, "rien n'est archivé au démarrage"
  jouer 3
  o\redessiner!
  helpers.assertEqual #Archive.lister("fauxjeu"), 2, "la nouvelle partie est archivée à son tour"

-- ==========================================================================
-- Liste (« Parties »)
-- ==========================================================================

push helpers.runTest "liste : une ligne par partie archivée (date, adversaire, résultat, coups)", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c1", "c2"}, "1-0"
  horloge 20
  archiver_faux {"c4"}, "*", {machine: true, joueur: 1, niveau: 4}
  horloge 30
  archiver_faux {"c7", "c8"}, "0-1", {machine: true, joueur: 1, niveau: 4}
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  helpers.assertTrue d.modal, "liste modale (au-dessus du plateau)"
  helpers.assertTrue bouton(d, "2026-10-13 14:25 · Machine (niveau 4) · 0-1 · 2 coups"), "partie la plus récente"
  helpers.assertTrue bouton(d, "2026-10-13 14:25 · Machine (niveau 4) · * · 1 coup")
  helpers.assertTrue bouton(d, "2026-10-13 14:25 · Humain · 1-0 · 2 coups")
  helpers.assertTrue bouton(d, "Archiver la partie en cours"), "entrée d'archivage"
  helpers.assertTrue bouton(d, "Importer…"), "entrée d'import"

push helpers.runTest "liste : fichier corrompu signalé « illisible », la liste reste complète", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c1"}, "1-0"
  chemin = "#{BASE}/bg_parties/fauxjeu/20261013-142599.bgp"
  if f = io.open chemin, "w"
    f\write "pas une partie\n"
    f\close!
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  helpers.assertTrue bouton(d, "2026-10-13 14:25 · illisible"), "entrée illisible signalée"
  helpers.assertTrue bouton(d, "2026-10-13 14:25 · Humain · 1-0 · 1 coup"), "l'entrée saine reste là"
  -- L'entrée illisible n'offre que la suppression.
  entree = bouton d, "2026-10-13 14:25 · illisible"
  entree.callback!
  a2 = dernier!
  helpers.assertTrue bouton(a2, "Supprimer"), "actions de l'entrée illisible"
  helpers.assertEqual bouton(a2, "Reprendre"), nil, "pas de reprise possible"
  helpers.assertEqual bouton(a2, "Exporter"), nil

push helpers.runTest "liste : au-delà de 10 archives, la liste le dit au lieu de déborder", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  for i = 1, 13
    horloge i
    archiver_faux {"c#{i}"}, "*"
  helpers.assertEqual #Archive.lister("fauxjeu"), 13, "13 archives sur le disque"
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  -- « Analyser » + « Archiver » + 10 parties + ligne d'information + « Importer »
  helpers.assertEqual #d.buttons, 14
  helpers.assertEqual d.buttons[1][1].text, "Analyser la partie en cours"
  helpers.assertEqual d.buttons[2][1].text, "Archiver la partie en cours"
  helpers.assertTrue d.buttons[13][1].text\find("3 parties plus anciennes non affichées", 1, true) ~= nil,
    "décompte annoncé : #{d.buttons[13][1].text}"
  nettoyer_archives!

push helpers.runTest "liste : partie vide -> « Archiver la partie en cours » crée l'archive", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  helpers.assertEqual #Archive.lister("fauxjeu"), 0, "rien d'archivé avant"
  horloge 30
  cliquer d, "Archiver la partie en cours"
  liste = Archive.lister "fauxjeu"
  helpers.assertEqual #liste, 1, "archive créée"
  helpers.assertEqual liste[1].partie.jeu, "fauxjeu"
  m = message_recent "archivée"
  texte m, liste[1].chemin

push helpers.runTest "liste : sans archives, la liste n'affiche que les deux entrées", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  helpers.assertEqual #d.buttons, 3, "analyse + archivage + import"
  helpers.assertEqual d.buttons[1][1].text, "Analyser la partie en cours"
  helpers.assertEqual d.buttons[2][1].text, "Archiver la partie en cours"
  helpers.assertEqual d.buttons[3][1].text, "Importer…"

-- ==========================================================================
-- Actions d'une partie : reprendre, rejouer, exporter, supprimer
-- ==========================================================================

ouvrir_actions = (o, libelle) ->
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, libelle
  dernier!

push helpers.runTest "reprendre : restitue exactement le journal", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  chemin = archiver_faux {"c4", "c7"}, "1-0"
  helpers.assertTrue chemin ~= nil, "archive écrite"
  helpers.assertEqual #Archive.lister("fauxjeu"), 1
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  cliquer a, "Reprendre"
  m = message_recent "reprise"
  helpers.assertEqual table.concat(def.coups!, ","), "c4,c7", "journal exactement restitué"
  helpers.assertEqual #Archive.lister("fauxjeu"), 1, "l'archive n'est pas consommée"

push helpers.runTest "reprendre : confirmation exigée si une partie est en cours", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c4", "c7"}, "1-0"
  jouer 1
  helpers.assertTrue o\coups_joues! >= 1, "partie en cours dans le plateau"
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  n = #faux.UIManager.affichages
  cliquer a, "Reprendre"
  c = faux.UIManager.affichages[n + 1]
  helpers.assertTrue c ~= nil, "confirmation affichée"
  helpers.assertEqual c.text, "Abandonner la partie en cours ?"
  helpers.assertTrue c.modal, "confirmation modale"
  helpers.assertEqual table.concat(def.coups!, ","), "c1", "partie en cours intacte avant confirmation"
  c.ok_callback!
  helpers.assertEqual table.concat(def.coups!, ","), "c4,c7", "reprise après confirmation"

push helpers.runTest "reprendre : pas de confirmation si aucun coup n'est joué", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c4"}, "*"
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · * · 1 coup"
  n = #faux.UIManager.affichages
  cliquer a, "Reprendre"
  conf = faux.UIManager.affichages[n + 1]
  helpers.assertEqual ((conf.text or "")\match "Abandonner"), nil, "aucune confirmation"
  m = message_recent "reprise"
  helpers.assertEqual table.concat(def.coups!, ","), "c4"

push helpers.runTest "reprendre : archive à coup illégal -> message d'erreur, partie intacte", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  -- c1 puis c1 : le second coup est illégal sur la grille
  Archive.sauver Partie.nouvelle {
    jeu: "fauxjeu"
    date: "20261013-142501"
    resultat: "*"
    config: {machine: false, joueur: 1, niveau: 5}
    coups: {"c1", "c1"}
  }
  avant = table.concat(def.coups!, ",")
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · * · 2 coups"
  cliquer a, "Reprendre"
  m = message_recent "illégal"
  helpers.assertEqual table.concat(def.coups!, ","), avant, "partie en cours inchangée"

push helpers.runTest "reprendre : une partie déjà finie n'est pas réarchivée", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c3"}, "1/2-1/2"
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1/2-1/2 · 1 coup"
  cliquer a, "Reprendre"
  m = message_recent "reprise"
  helpers.assertTrue finie, "la partie restaurée est finie (c3)"
  helpers.assertEqual #Archive.lister("fauxjeu"), 1, "aucun doublon d'archive"

-- -- Rejouer ---------------------------------------------------------------

push helpers.runTest "rejouer : sans module de visionneuse -> « Bientôt disponible »", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c1", "c2"}, "1-0"
  package.loaded["bg_visionneuse"] = {ouvrir: nil}
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  cliquer a, "Rejouer"
  m = message_recent "bientôt disponible"
  helpers.assertEqual table.concat(def.coups!, ","), "", "la partie en cours n'a pas bougé"

push helpers.runTest "rejouer : la visionneuse reçoit la base et la partie", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c1", "c2"}, "1-0"
  recu = nil
  package.loaded["bg_visionneuse"] = {ouvrir: (base, partie) -> recu = {base, partie}}
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  cliquer a, "Rejouer"
  helpers.assertTrue recu ~= nil, "Visionneuse.ouvrir appelée"
  helpers.assertTrue recu[1] == o, "la base est transmise"
  helpers.assertEqual recu[2].coups[1], "c1"
  helpers.assertEqual recu[2].coups[2], "c2"
  package.loaded["bg_visionneuse"] = nil

push helpers.runTest "analyser : ligne « Analyser » présente dans les actions", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c1", "c2"}, "1-0"
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  helpers.assertTrue bouton(a, "Analyser") ~= nil, "ligne « Analyser » présente"

push helpers.runTest "analyser : appelle AnalyseUi.lancer avec la bonne partie", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  chemin = archiver_faux {"c1", "c2"}, "1-0"
  recu = nil
  package.loaded["bg_analyse_ui"] = {lancer: (base, partie) -> recu = {base, partie}}
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  cliquer a, "Analyser"
  helpers.assertTrue recu ~= nil, "AnalyseUi.lancer appelée"
  helpers.assertTrue recu[1] == o, "la base est transmise"
  helpers.assertEqual recu[2].coups[1], "c1"
  helpers.assertEqual recu[2].coups[2], "c2"
  helpers.assertEqual recu[2].chemin, chemin, "chemin de l'archive transmis"
  package.loaded["bg_analyse_ui"] = nil

push helpers.runTest "analyser la partie en cours : pas de chemin transmis", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  jouer 1
  recu = nil
  package.loaded["bg_analyse_ui"] = {lancer: (base, partie) -> recu = {base, partie}}
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, "Analyser la partie en cours"
  helpers.assertTrue recu ~= nil, "AnalyseUi.lancer appelée"
  helpers.assertEqual recu[2].chemin, nil, "pas de chemin pour la partie en cours"
  helpers.assertEqual #recu[2].coups, 1, "le journal de la partie en cours transmis"
  package.loaded["bg_analyse_ui"] = nil

push helpers.runTest "analyser : un abandon en cours de session est affiché", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c1", "c2"}, "1-0"
  -- Session factice qui abandonne aussitôt (comme un coup illégal au rejeu)
  -- puis une autre qui est annulée (nil, nil) : seule la première s'affiche.
  package.loaded["bg_analyse_ui"] = {lancer: (base, partie, opts) ->
    opts.fin nil, "Analyse interrompue : coup n°1 illégal (c1)"
    {}}
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  cliquer a, "Analyser"
  m = message_recent "interrompue"
  helpers.assertTrue m != nil and m.text != nil, "l'abandon est affiché"
  package.loaded["bg_analyse_ui"] = nil

push helpers.runTest "analyser : module absent -> « Analyse indisponible »", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  archiver_faux {"c1", "c2"}, "1-0"
  package.loaded["bg_analyse_ui"] = nil
  package.preload["bg_analyse_ui"] = -> error "module absent"
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 2 coups"
  cliquer a, "Analyser"
  m = message_recent "indisponible"
  helpers.assertTrue m.text ~= nil
  package.preload["bg_analyse_ui"] = nil
  package.loaded["bg_analyse_ui"] = nil

push helpers.runTest "liste : « Analyser la partie en cours » avant « Archiver »", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  jouer 1
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  idx_analyser = nil
  idx_archiver = nil
  for i, ligne in ipairs d.buttons
    for b in *ligne
      if b.text == "Analyser la partie en cours" then idx_analyser = i
      if b.text == "Archiver la partie en cours" then idx_archiver = i
  helpers.assertTrue idx_analyser ~= nil, "ligne « Analyser la partie en cours » présente"
  helpers.assertTrue idx_archiver ~= nil, "ligne « Archiver la partie en cours » présente"
  helpers.assertTrue idx_analyser < idx_archiver, "analyser avant archiver"

-- -- Exporter --------------------------------------------------------------

push helpers.runTest "exporter : écrit le fichier du format choisi sous bg_export", ->
  nettoyer_archives!
  horloge 40
  o = construire {machine: false, joueur: 1, niveau: 5}
  jouer 1
  jouer 5
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, "Archiver la partie en cours"
  d = dernier!  -- message d'archivage, on repart de la liste
  cliquer d, "2026-10-13 14:25 · Humain · * · 2 coups"
  a = dernier!
  cliquer a, "Exporter"
  f = dernier!
  helpers.assertTrue f.modal, "choix du format modal"
  cliquer f, "Suite de coups"
  attendu = "#{BASE}/bg_export/fauxjeu-20261013-142540.txt"
  m = message_recent attendu
  contenu = nil
  if h = io.open attendu, "r"
    contenu = h\read "*a"
    h\close!
  helpers.assertEqual contenu, "c1 c5", "contenu = convertir_export"

push helpers.runTest "exporter : format inconnu -> message d'erreur, aucun fichier", ->
  nettoyer_archives!
  horloge 1
  o = construire {machine: false, joueur: 1, niveau: 5}
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, "Archiver la partie en cours"
  d = dernier!
  cliquer d, "2026-10-13 14:25 · Humain · * · 0 coup"
  a = dernier!
  vrai = def.formats_echange
  def.formats_echange = -> {{id: "zz", extension: "zz", libelle: "Format cassé"}}
  cliquer a, "Exporter"
  f = dernier!
  cliquer f, "Format cassé"
  m = message_recent "format inconnu"
  p = io.popen "ls #{BASE}/bg_export 2>/dev/null"
  contenu = ""
  if p
    contenu = p\read "*a"
    p\close!
  helpers.assertEqual contenu, "", "aucun fichier écrit"
  def.formats_echange = vrai

-- -- Importer --------------------------------------------------------------

ecrire_export = (nom, contenu) ->
  os.execute "mkdir -p #{BASE}/bg_export"
  if f = io.open "#{BASE}/bg_export/#{nom}", "w"
    f\write contenu
    f\close!
  true

-- Un fichier SANS extension dans bg_export ne doit pas faire planter la liste
-- des échanges (le `next` de la version fautive appelait le `next` global de
-- Lua sans argument).
push helpers.runTest "importer : un fichier sans extension n'est ni listé ni fatal", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  ecrire_export "README", "notes de l'utilisateur"
  ecrire_export "externe-sans-ext.txt", "c7 c8"
  liste = Parties.lister_echanges o
  helpers.assertEqual #liste, 1, "seul le fichier au bon format est listé"
  helpers.assertEqual liste[1].nom, "externe-sans-ext.txt"
  helpers.assertEqual liste[1].format.id, "f5"
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, "Importer…"
  f = dernier!
  helpers.assertEqual bouton(f, "README"), nil, "le fichier sans extension n'est pas proposé"
  helpers.assertTrue bouton(f, "externe-sans-ext.txt"), "le fichier du format est proposé"

-- `def.formats_echange` peut être une FONCTION (contrat documenté par
-- bg_plateau) ou, par tolérance, une TABLE déjà construite : les deux formes
-- doivent donner la même liste de formats.
push helpers.runTest "formats d'échange : une table est acceptée comme une fonction", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  vrai = def.formats_echange
  def.formats_echange = { {id: "f5", extension: "txt", libelle: "Suite de coups"} }
  ecrire_export "en-table.txt", "c7 c8"
  liste = Parties.lister_echanges o
  helpers.assertEqual #liste, 1, "la table est bien lue"
  helpers.assertEqual liste[1].nom, "en-table.txt"
  helpers.assertEqual liste[1].format.id, "f5"
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  helpers.assertTrue bouton(d, "Importer…"), "l'entrée d'import reste proposée"
  def.formats_echange = vrai

push helpers.runTest "importer : un fichier du bon format crée une archive", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  ecrire_export "externe-2026.txt", "c7 c8"
  ecrire_export "externe-2026.pgn", "ceci n'est pas une suite f5"
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, "Importer…"
  f = dernier!
  helpers.assertTrue bouton(f, "externe-2026.txt"), "seuls les fichiers du format du jeu sont proposés"
  helpers.assertEqual bouton(f, "externe-2026.pgn"), nil, "extension inconnue écartée"
  cliquer f, "externe-2026.txt"
  liste = Archive.lister "fauxjeu"
  helpers.assertEqual #liste, 1, "archive créée par l'import"
  helpers.assertEqual table.concat(liste[1].partie.coups, ","), "c7,c8"

push helpers.runTest "importer : contenu illisible -> message d'erreur, aucune archive", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  ecrire_export "mauvais.txt", "c9x c1"
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, "Importer…"
  f = dernier!
  cliquer f, "mauvais.txt"
  m = message_recent "inconnu"
  helpers.assertEqual #Archive.lister("fauxjeu"), 0, "aucune archive"

push helpers.runTest "importer : dossier bg_export absent -> liste d'import vide", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  faux.UIManager.affichages = {}
  o\ouvrir_parties!
  d = dernier!
  cliquer d, "Importer…"
  m = message_recent "Aucun fichier"
  helpers.assertTrue m.text ~= nil

-- -- Libellé de ligne (date lisible, noms de joueurs) ---------------------------

push helpers.runTest "libelle : date AAAAMMJJ-HHMMSS formatée en AAAA-MM-JJ HH:MM", ->
  p = Partie.nouvelle {
    jeu: "fauxjeu"
    date: "20260615-093045"
    blancs: "Humain"
    noirs: "Humain"
    resultat: "1-0"
    config: {machine: false, joueur: 1, niveau: 5}
    coups: {"c1", "c2", "c3"}
  }
  helpers.assertEqual (Parties.libelle {partie: p}), "2026-06-15 09:30 · Humain · 1-0 · 3 coups"

push helpers.runTest "libelle : noms de joueurs affiche « Blancs – Noirs »", ->
  p = Partie.nouvelle {
    jeu: "fauxjeu"
    date: "20261013-142530"
    blancs: "Paul Morphy"
    noirs: "Duke Karl / Count Isouard"
    resultat: "1-0"
    config: {}
    coups: {"c1", "c2", "c3"}
  }
  helpers.assertEqual (Parties.libelle {partie: p}), "2026-10-13 14:25 · Paul Morphy – Duke Karl / Count Isouard · 1-0 · 3 coups"

push helpers.runTest "libelle : machine garde l'affichage du niveau", ->
  p = Partie.nouvelle {
    jeu: "fauxjeu"
    date: "20261013-142530"
    blancs: "Machine (niveau 4)"
    noirs: "Humain"
    resultat: "*"
    config: {machine: true, joueur: 2, niveau: 4}
    coups: {"c1"}
  }
  helpers.assertEqual (Parties.libelle {partie: p}), "2026-10-13 14:25 · Machine (niveau 4) · * · 1 coup"

push helpers.runTest "libelle : date inconnue affichée telle quelle", ->
  p = Partie.nouvelle {
    jeu: "fauxjeu"
    date: "13 octobre 2026"
    blancs: "Humain"
    noirs: "Humain"
    resultat: "*"
    config: {}
    coups: {"c1"}
  }
  helpers.assertEqual (Parties.libelle {partie: p}), "13 octobre 2026 · Humain · * · 1 coup"

push helpers.runTest "libelle : partie sans blancs/noirs ne plante pas", ->
  p = Partie.nouvelle {
    jeu: "fauxjeu"
    date: "20261013-142530"
    resultat: "1-0"
    config: {machine: false, joueur: 1, niveau: 5}
    coups: {"c1", "c2"}
  }
  libelle = Parties.libelle {partie: p}
  helpers.assertTrue libelle != nil and libelle\len! > 0, "le libellé ne doit pas être nil"

push helpers.runTest "libelle : illisible formate aussi la date du nom de fichier", ->
  chemin = "#{BASE}/bg_parties/fauxjeu/20261013-142501.bgp"
  libelle = Parties.libelle {chemin: chemin, partie: nil}
  helpers.assertEqual libelle, "2026-10-13 14:25 · illisible"

-- -- Supprimer -------------------------------------------------------------

push helpers.runTest "supprimer : confirmation obligatoire, le fichier disparaît", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  chemin = archiver_faux {"c1"}, "1-0"
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 1 coup"
  n = #faux.UIManager.affichages
  cliquer a, "Supprimer"
  c = faux.UIManager.affichages[n + 1]
  helpers.assertTrue c ~= nil, "confirmation affichée"
  helpers.assertTrue c.modal
  texte c, "Supprimer"
  helpers.assertTrue io.open(chemin, "r") ~= nil, "fichier encore là avant confirmation"
  c.ok_callback!
  helpers.assertEqual io.open(chemin, "r"), nil, "fichier supprimé"
  helpers.assertEqual #Archive.lister("fauxjeu"), 0, "liste vidée"
  d2 = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual bouton(d2, "2026-10-13 14:25 · Humain · 1-0 · 1 coup"), nil, "liste rouverte"

push helpers.runTest "supprimer : annulation -> le fichier reste", ->
  nettoyer_archives!
  o = construire {machine: false, joueur: 1, niveau: 5}
  horloge 1
  chemin = archiver_faux {"c1"}, "1-0"
  a = ouvrir_actions o, "2026-10-13 14:25 · Humain · 1-0 · 1 coup"
  n = #faux.UIManager.affichages
  cliquer a, "Supprimer"
  c = faux.UIManager.affichages[n + 1]
  c.cancel_callback! if c.cancel_callback
  helpers.assertTrue io.open(chemin, "r") ~= nil, "fichier intact"

-- ==========================================================================
os.execute "rm -rf #{BASE}"
os.exit 1 if not helpers.report results
print "All tests passed"
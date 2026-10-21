-- test/test_analyse_ui.moon
-- Tâche 21 (partie « session ») : session d'analyse d'une partie.
--
-- Contenu :
--   * session complète sur une partie de 7 coups : un résultat d'évaluateur
--     fourni à la main par position, classes attendues vérifiées (les neuf
--     seuils et cas particuliers de bg_analyse sont testés dans
--     test_bg_analyse ; ici on vérifie que la session relie bien les
--     positions aux coups et rend les classes attendues), points de la
--     courbe, cache écrit, visionneuse ouverte avec les annotations ;
--   * cache relu SANS réévaluation, et invalidé quand les coups changent ;
--   * partie vide (0 coup : une seule évaluation, aucune annotation) ;
--   * annulation en cours : partie restituée, évaluateur fermé ;
--   * exception dans l'évaluateur (appel ou rappel) : partie restituée ;
--   * échecs sans binaire Stockfish : nil + message.
--   * analyse en arrière-plan (`base.fond`) : fond complet -> aucune
--     évaluation, aucun rejeu, aucun dialogue de progression, annotations du
--     Fond, cache et visionneuse ; fond partiel -> seules les positions
--     manquantes sont rejouées et évaluées, résultat identique à une analyse
--     complète ; fond ignoré si les coups ne sont pas le journal courant, si
--     `base.fond` est nil ou si le Fond est inutilisable ; traits et matériel
--     du Fond transmis à la classification.
--
-- Tests purs : faux KOReader (test/faux_koreader) + faux UIManager
-- (test/faux_uimanager) + faux évaluateur déterministe + faux `def`.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

-- Doubles supplémentaires absents de faux_koreader (mêmes correctifs que
-- test_visionneuse / test_parties_ui).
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
Analyse = require "bg_analyse"
AnalyseUi = require "bg_analyse_ui"
Archive = require "bg_archive"
FauxUIM = require "test.faux_uimanager"

-- Le faux ButtonDialog de test/faux_koreader n'expose pas `setTitle` : on
-- l'ajoute pour miroirer l'API publique de KOReader
-- (frontend/ui/widget/buttondialog.lua:321-325), qui met à jour le titre sans
-- recréer le dialogue. On compte les mises à jour pour vérifier le throttle.
ButtonDialog = package.loaded["ui/widget/buttondialog"]
ButtonDialog.setTitle = (d, titre) ->
  d.title = titre
  d.mises_a_jour = (d.mises_a_jour or 0) + 1
  true

import concat from table

results = {}
push = (v) -> results[#results + 1] = v

presque = (a, b, msg, eps=1e-6) ->
  helpers.assertTrue math.abs(a - b) < eps, "#{msg or ''} attendu #{b}, obtenu #{a}"

-- Lecture / écriture de fichiers factices (dossier temporaire du cache).
lire = (chemin) ->
  f = io.open chemin, "r"
  return nil unless f
  t = f\read "*a"
  f\close!
  t

ecrire = (chemin, contenu) ->
  f = io.open chemin, "w"
  return false unless f
  f\write contenu
  f\close!
  true

-- Nombre de clés d'une table (tables de relevé indexées par k).
nb_cles = (t) ->
  n = 0
  for _ in pairs t
    n += 1
  n

-- Réglages injectés (pas de LuaSettings en test pur), comme test_parties_ui.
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

-- Dossier des archives factices (le cache est écrit à côté du .bgp).
BASE = "./tests/tmp/analyse_ui"
Archive.data_dir = BASE

-- ==========================================================================
-- Faux jeu 3x3 : journal de coups bruts.
--   « c<i> » pose une pièce du joueur au trait sur la case i (libre)
--   « s<i> » SACRIFIE sa propre pièce de la case i (matériel : -3)
-- Chaque pièce vaut 3 points, ce qui rend le calcul du matériel trivial et
-- vérifiable à la main (indispensable à la classe « brillant »).
-- ==========================================================================
grille = {0, 0, 0, 0, 0, 0, 0, 0, 0}
trait = 1
journal = {}
VALEUR = 3

-- Relevé des appels aux crochets d'analyse (k transmis par la session).
releve = {materiel: {}, rejouer: 0}

remise = ->
  grille = {0, 0, 0, 0, 0, 0, 0, 0, 0}
  trait = 1
  journal = {}

remise!

-- Applique un coup brut ; faux (et rien ne change) s'il est illégal.
appliquer = (brut) ->
  lettre, num = tostring(brut)\match "^(%a)(%d)$"
  i = tonumber num
  return false unless i and i >= 1 and i <= 9
  if lettre == "c"
    return false unless grille[i] == 0
    grille[i] = trait
  elseif lettre == "s"
    return false unless grille[i] == trait
    grille[i] = 0
  else
    return false
  journal[#journal + 1] = brut
  trait = 3 - trait
  true

def = {
  nom: "fauxjeu"
  titre: "Faux jeu"
  colonnes: 3
  lignes: 3
  taille_min_icone: 40
  machine_possible: false
  nouvelle_partie_humaine: -> remise!
  exporter: -> "#{trait}:#{concat grille, ''}:#{concat journal, ';'}"
  importer: (s) ->
    t, cells, moves = s\match "^(%d+):(%d*):?(.*)$"
    trait = tonumber t
    for i = 1, 9
      grille[i] = tonumber cells\sub i, i
    journal = {}
    for c in (moves or "")\gmatch "[^;]+"
      journal[#journal + 1] = c
    true
  est_finie: -> false
  coups_joues: -> #journal
  dessiner: (->)
  tap: (x, y) -> true
  texte_statut: -> {"statut"}
  cote_humain: (cfg) -> trait == (cfg and cfg.joueur or 1)
  a_la_machine: (cfg) -> false
  position_ia: -> {faux: true, trait: trait}
  appliquer_coup_machine: (coup, pos) -> true

  -- Contrat du journal (Lot 1).
  coups: -> [c for c in *journal]
  rejouer: (liste, config) ->
    releve.rejouer += 1
    releve.config = config
    avant = {grille: [v for v in *grille], journal: [c for c in *journal], trait: trait}
    remise!
    for c in *liste
      unless appliquer c
        grille, journal, trait = avant.grille, avant.journal, avant.trait
        return false
    true

  -- Crochets d'analyse (Lots 1 et 3).
  joueur_au_trait: -> trait
  materiel: (k, joueur) ->
    releve.materiel[k] = true
    total = 0
    for v in *grille
      total += VALEUR if v == joueur
    total
  echelle_analyse: 31
  coup_vers_brut: (coup) -> coup
}

Plateau = Bg.BasePlateau.etendre def

SAV = "./tests/tmp/fauxjeu_analyse.sav"
CSAV = "./tests/tmp/fauxjeu_analyse_config.sav"

construire = ->
  os.remove SAV
  os.remove CSAV
  store[Reglages.chemin "fauxjeu"] = {}
  remise!
  o = Plateau\new parent: nil
  o\appliquer_config {machine: false, joueur: 1, niveau: 5}, true
  o

-- ==========================================================================
-- Partie analysée : 7 coups. Le coup n°5 (k = 4) est un SACRIFICE du joueur
-- au trait : c'est lui qui doit être classé « brillant ».
--   positions :  0     1     2     3     4     5     6     7
--   wp        : 0.55  0.80  0.35  0.68  0.85  0.50  0.62  0.53
--   pertes    : 0.35  0.15  0.03   —     —     —    0.15
-- ==========================================================================
PARTIE = {
  jeu: "fauxjeu"
  date: "2026-10-13"
  blancs: "Alice"
  noirs: "Bob"
  resultat: "*"
  chemin: "#{BASE}/20261013-142501.bgp"
  coups: {"c1", "c2", "c3", "c4", "s1", "c5", "c6"}
}

-- Résultats d'évaluateur fournis à la main (un par position, k = 0..7).
RESULTATS = {
  {meilleur: "zz9", wp: 0.55, second_wp: nil, terminale: false}
  {meilleur: "c8", wp: 0.80, second_wp: nil, terminale: false}
  {meilleur: "x1", wp: 0.35, second_wp: nil, terminale: false}
  {meilleur: "c4", wp: 0.68, second_wp: nil, terminale: false}
  {meilleur: "s1", wp: 0.85, second_wp: nil, terminale: false}
  {meilleur: "c5", wp: 0.50, second_wp: 0.30, terminale: false}
  {meilleur: "c9", wp: 0.62, second_wp: nil, terminale: false}
  {meilleur: nil, wp: 0.53, second_wp: nil, terminale: true}
}

CLASSES_ATTENDUES = "gaffe,occasion_manquee,bon,meilleur,brillant,grand_coup,erreur"

-- ==========================================================================
-- Faux évaluateur (contrat commun de bg_analyse) : déterministe, il rend les
-- résultats de `RESULTATS` dans l'ordre. Jamais bloquant : en mode `auto`, la
-- réponse est replanifiée dans le faux UIManager par `scheduleIn` — le test
-- pilote donc tout par `avancer!`. `limite` borne le nombre de réponses
-- automatiques (au-delà, l'évaluateur se taît et attend `repondre!`) : c'est
-- ce qui permet de tester l'annulation en cours de route.
-- ==========================================================================
FauxEval = {}
FauxEval.__index = FauxEval

FauxEval.nouveau = (resultats) ->
  setmetatable {
    resultats: resultats or {}
    appels: 0
    fermes: 0
    annules: 0
    demandes: {}
    attente: {}
    auto: true
    limite: math.huge
    planter: false
    uim: nil
  }, FauxEval

FauxEval.evaluer = (demande, rappel) =>
  @appels += 1
  @demandes[#@demandes + 1] = demande
  error "évaluateur en panne" if @planter
  resultat = @resultats[@appels]
  if @auto and @appels <= @limite
    @uim\scheduleIn 0, -> rappel resultat
  else
    @attente[#@attente + 1] = {rappel: rappel, resultat: resultat}
  true

FauxEval.attentes = => #@attente

FauxEval.repondre = =>
  a = table.remove @attente, 1
  return false unless a
  a.rappel a.resultat
  true

FauxEval.annuler = =>
  @annules += 1
  @attente = {}
  true

FauxEval.fermer = =>
  @fermes += 1
  true

-- ==========================================================================
-- Observation de la visionneuse (requise de façon protégée par le module).
-- ==========================================================================
visionneuse = {appels: 0, dernier: nil}
package.loaded["bg_visionneuse"] = {
  ouvrir: (base, partie, opts) ->
    visionneuse.appels += 1
    visionneuse.dernier = {base: base, partie: partie, opts: opts}
}

-- Faux UIManager instrumenté : `show`/`close` manquent à test/faux_uimanager,
-- on les ajoute sur l'instance (le module s'en sert pour la progression).
nouvel_uim = ->
  uim = FauxUIM.nouveau!
  uim.dialogues = {}
  uim.fermes = {}
  uim.show = (_, w) ->
    uim.dialogues[#uim.dialogues + 1] = w
    true
  uim.close = (_, w) ->
    uim.fermes[#uim.fermes + 1] = w
    true
  uim

dernier_dialogue = (uim) -> uim.dialogues[#uim.dialogues]

-- Dernier titre de dialogue refermé (message d'échec lisible).
dernier_titre_ferme = (uim) ->
  w = uim.fermes[#uim.fermes]
  w and tostring(w.title) or "aucun"

-- Construit une partie de 30 coups LÉGAUX pour le faux jeu, en ne retenant à
-- chaque étape qu'un coup accepté par `def.rejouer`. Sert à faire défiler 31
-- positions (30 coups + position initiale) assez vite pour vérifier que le
-- dialogue n'est pas recréé à chaque position.
construire_30 = ->
  remise!
  liste = {}
  while #liste < 30
    ajoute = false
    for i = 1, 9
      for lettre in *{"c", "s"}
        essai = [c for c in *liste]
        essai[#essai + 1] = "#{lettre}#{i}"
        if def.rejouer essai
          liste = essai
          ajoute = true
          break
      break if ajoute
    helpers.assertTrue ajoute, "coup légal disponible pour la partie de 30"
  remise!
  liste

-- Lance une session et vide la boucle de l'UIManager jusqu'à la fin (ou
-- jusqu'à ce que la session attende l'évaluateur).
lancer_et_vider = (base, partie, opts) ->
  session = AnalyseUi.lancer base, partie, opts
  return session unless session
  uim = opts.uimanager
  tours = 0
  while not session.fini and tours < 500
    break unless uim and uim\pending! > 0
    uim\avancer!
    tours += 1
  session

raz = ->
  os.execute "rm -rf #{BASE}"
  os.execute "mkdir -p #{BASE}"
  releve.materiel = {}
  releve.rejouer = 0
  visionneuse.appels = 0
  visionneuse.dernier = nil

classes_de = (annotations) -> concat [a.classe for a in *annotations], ","

-- ==========================================================================
push helpers.runTest "session complète : 7 coups, classes, points, cache, visionneuse", ->
  raz!
  base = construire!
  snap = def.exporter!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  vus = {}
  fins = {}
  session = AnalyseUi.lancer base, PARTIE, {
    evaluateur: ev
    uimanager: uim
    progression: (k, n) -> vus[#vus + 1] = "#{k}/#{n}"
    fin: (r, e) -> fins[#fins + 1] = {r, e}
  }
  helpers.assertTrue session ~= nil, "session créée"
  helpers.assertEqual ev.appels, 0, "rien n'est évalué avant la boucle"
  helpers.assertEqual def.exporter!, snap, "la partie n'a pas bougé au lancement"

  tours = 0
  while not session.fini and tours < 500
    break unless uim\pending! > 0
    uim\avancer!
    tours += 1
  helpers.assertTrue session.fini, "session terminée par la boucle (#{tours} tours)"
  helpers.assertEqual session.erreur, nil, "aucune erreur"

  -- Une évaluation par position (k = 0..N), dans l'ordre.
  helpers.assertEqual ev.appels, 8, "8 positions évaluées (position initiale comprise)"
  for i = 1, 8
    helpers.assertEqual ev.demandes[i].k, i - 1, "demande #{i} : position k"
    helpers.assertEqual #ev.demandes[i].coups_uci, i - 1, "demande #{i} : préfixe de k coups"
    helpers.assertTrue ev.demandes[i].position ~= nil, "demande #{i} : position_ia fournie"
  helpers.assertEqual concat(ev.demandes[3].coups_uci, ","), "c1,c2", "préfixe de 2 coups"
  helpers.assertEqual ev.demandes[8].coups_uci[7], "c6"

  -- Progression « Analyse… k / N » pour chaque position, fenêtre MODALE avec
  -- un bouton Annuler (même règle que bg_parties_ui).
  helpers.assertEqual concat(vus, ","), "0/7,1/7,2/7,3/7,4/7,5/7,6/7,7/7", "progression (k, n)"
  d = dernier_dialogue uim
  helpers.assertTrue d ~= nil, "un dialogue de progression a été affiché"
  helpers.assertTrue d.modal, "dialogue modal"
  helpers.assertEqual d.buttons[1][1].text, "Annuler", "bouton d'annulation"
  helpers.assertTrue (d.title\match "Analyse"), "titre : #{d.title}"
  -- Un SEUL dialogue, créé une fois et refermé une fois en fin de session (on
  -- ne le recrée plus à chaque position : cf. le test dédié plus bas).
  helpers.assertEqual #uim.dialogues, 1, "un seul dialogue créé (#{#uim.dialogues})"
  helpers.assertEqual #uim.fermes, 1, "refermé une fois (#{dernier_titre_ferme uim})"

  -- Classes attendues (perte, occasion manquée, meilleur, brillant, grand coup).
  anns = session.resultat.annotations
  helpers.assertEqual #anns, 7, "une annotation par coup"
  helpers.assertEqual classes_de(anns), CLASSES_ATTENDUES, "classes des 7 coups"
  presque anns[1].perte, 0.35, "perte du coup 1"
  presque anns[3].perte, 0.03, "perte du coup 3"
  presque anns[7].perte, 0.15, "perte du coup 7"
  helpers.assertEqual anns[5].meilleur, "s1", "le coup jugé meilleur est cité"
  helpers.assertEqual anns[5].coup, "s1", "le coup joué est cité"
  helpers.assertEqual anns[1].wp_avant, 0.55
  helpers.assertEqual anns[1].wp_apres, 0.80

  -- Matériel relevé aux bonnes positions (crochet appelé par la session, pas
  -- après coup, quand le jeu est déjà restitué).
  helpers.assertEqual nb_cles(releve.materiel), 8, "matériel relevé aux 8 positions"

  -- Points de la courbe : le point d'un coup est la position APRÈS le coup.
  points = session.resultat.points
  helpers.assertEqual #points, 7, "un point par coup"
  helpers.assertEqual concat([tostring(p.k) for p in *points], ","), "1,2,3,4,5,6,7", "indices de point"
  helpers.assertEqual points[5].classe, "brillant", "classe portée par le point"

  -- Domination, du point de vue du joueur 1 quel que soit le trait.
  dom = session.resultat.domination
  helpers.assertEqual #dom, 8, "une valeur par position"
  presque dom[1], 0.1, "position 0 (trait 1, wp 0,55)"
  presque dom[2], -0.6, "position 1 (trait 2, wp 0,80)"
  presque dom[4], -0.36, "position 3 (trait 2, wp 0,68)"
  presque dom[5], 0.7, "position 4 (trait 1, wp 0,85)"

  -- La partie en cours est restituée EXACTEMENT (ici : la partie vierge du
  -- début de test, pas la partie analysée).
  helpers.assertEqual def.exporter!, snap, "partie en cours intacte"
  helpers.assertEqual concat(journal, ";"), "", "journal vidé par la restitution"
  helpers.assertEqual trait, 1, "trait restitué"

  -- Un seul rapport de fin, avec le résultat.
  helpers.assertEqual #fins, 1, "opts.fin appelé une fois"
  helpers.assertTrue fins[1][1] ~= nil, "résultat transmis"
  helpers.assertEqual fins[1][2], nil, "pas d'erreur"

  -- Cache écrit à côté de l'archive (résultat + signature du journal).
  cache = "#{PARTIE.chemin}.analyse"
  helpers.assertTrue lire(cache) ~= nil, "cache écrit à côté de l'archive"
  sig = lire "#{cache}.sig"
  helpers.assertTrue sig ~= nil, "signature écrite"
  helpers.assertEqual sig\gsub("%s+$", ""), AnalyseUi.signature(PARTIE.coups), "signature du journal"

  -- La visionneuse est ouverte avec les annotations ET la domination.
  helpers.assertEqual visionneuse.appels, 1, "visionneuse ouverte une fois"
  o = visionneuse.dernier.opts
  helpers.assertTrue o ~= nil and o.analyse ~= nil, "opts.analyse fourni"
  helpers.assertEqual classes_de(o.analyse.annotations), CLASSES_ATTENDUES, "annotations transmises"
  helpers.assertEqual #o.analyse.domination, 8, "domination transmise"
  helpers.assertTrue visionneuse.dernier.base == base, "la base est transmise"
  helpers.assertEqual concat(visionneuse.dernier.partie.coups, ","), "c1,c2,c3,c4,s1,c5,c6", "partie transmise"

push helpers.runTest "cache : relu SANS réévaluation si le journal est le même", ->
  -- Le cache de la session complète précédente est sur le disque.
  visionneuse.appels = 0
  base = construire!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  fins = {}
  session = lancer_et_vider base, PARTIE, {
    evaluateur: ev
    uimanager: uim
    fin: (r, e) -> fins[#fins + 1] = {r, e}
  }
  helpers.assertTrue session.fini
  helpers.assertEqual ev.appels, 0, "AUCUNE évaluation : le cache est relu"
  helpers.assertEqual #session.resultat.annotations, 7, "annotations venues du cache"
  helpers.assertEqual classes_de(session.resultat.annotations), CLASSES_ATTENDUES
  helpers.assertEqual #session.resultat.points, 7, "points recomputés depuis les annotations"
  helpers.assertEqual #session.resultat.domination, 8, "domination venue du cache"
  helpers.assertEqual visionneuse.appels, 1, "la visionneuse s'ouvre quand même"
  helpers.assertEqual #fins, 1, "opts.fin appelé une fois"
  helpers.assertTrue fins[1][1] ~= nil

push helpers.runTest "cache : invalidé quand la liste des coups change", ->
  raz!
  base = construire!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual ev.appels, 8, "première passe : 8 évaluations"
  -- Même archive (même chemin), journal différent : le cache ne sert plus.
  autre = {
    jeu: "fauxjeu"
    date: "2026-10-13"
    resultat: "*"
    chemin: PARTIE.chemin
    coups: {"c1", "c9", "c3", "c4", "s1", "c5", "c6"}
  }
  base2 = construire!
  ev2 = FauxEval.nouveau RESULTATS
  uim2 = nouvel_uim!
  ev2.uim = uim2
  s2 = lancer_et_vider base2, autre, {evaluateur: ev2, uimanager: uim2}
  helpers.assertEqual ev2.appels, 8, "analyse refaite : 8 évaluations"
  helpers.assertEqual s2.resultat.annotations[1].coup, "c1"
  helpers.assertEqual s2.erreur, nil
  -- Le nouveau résultat a remplacé l'ancien cache, avec sa signature.
  relu = Analyse.parser lire "#{PARTIE.chemin}.analyse"
  helpers.assertEqual #relu.annotations, 7, "cache réécrit"
  helpers.assertEqual lire("#{PARTIE.chemin}.analyse.sig")\gsub("%s+$", ""),
    AnalyseUi.signature(autre.coups), "signature du nouveau journal"

push helpers.runTest "cache : un fichier illisible ne fait pas échouer l'analyse", ->
  raz!
  ecrire "#{PARTIE.chemin}.analyse", "ceci n'est pas une analyse\n"
  ecrire "#{PARTIE.chemin}.analyse.sig", AnalyseUi.signature(PARTIE.coups)
  base = construire!
  snap = def.exporter!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  session = lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual ev.appels, 8, "analyse refaite malgré le cache présent"
  helpers.assertEqual session.erreur, nil, "aucune erreur remontée"
  helpers.assertEqual classes_de(session.resultat.annotations), CLASSES_ATTENDUES
  helpers.assertEqual def.exporter!, snap, "partie restituée"

push helpers.runTest "partie vide : une seule évaluation, aucune annotation", ->
  raz!
  base = construire!
  snap = def.exporter!
  ev = FauxEval.nouveau {{meilleur: nil, wp: 0.5, second_wp: nil, terminale: false}}
  uim = nouvel_uim!
  ev.uim = uim
  fins = {}
  -- Sans `chemin` : le cache va dans <datadir>/bg_parties/<jeu>/en_cours.analyse
  vide = {jeu: "fauxjeu", date: "2026-10-13", resultat: "*", coups: {}}
  session = lancer_et_vider base, vide, {
    evaluateur: ev
    uimanager: uim
    fin: (r, e) -> fins[#fins + 1] = {r, e}
  }
  helpers.assertEqual ev.appels, 1, "une seule position (k = 0)"
  helpers.assertEqual ev.demandes[1].k, 0
  helpers.assertEqual #ev.demandes[1].coups_uci, 0, "aucun coup dans la demande"
  helpers.assertEqual #session.resultat.annotations, 0, "aucune annotation"
  helpers.assertEqual #session.resultat.points, 0, "aucun point"
  helpers.assertEqual #session.resultat.domination, 1, "la position initiale est évaluée"
  helpers.assertEqual session.erreur, nil
  helpers.assertEqual def.exporter!, snap, "partie restituée"
  helpers.assertEqual visionneuse.appels, 1, "visionneuse ouverte"
  -- Cache de la partie en cours, dans le dossier du jeu.
  en_cours = "#{BASE}/bg_parties/fauxjeu/en_cours.analyse"
  helpers.assertTrue lire(en_cours) ~= nil, "cache en_cours écrit : #{en_cours}"
  -- Une seconde session relit ce cache sans réévaluer.
  base2 = construire!
  ev2 = FauxEval.nouveau RESULTATS
  uim2 = nouvel_uim!
  ev2.uim = uim2
  s2 = lancer_et_vider base2, vide, {evaluateur: ev2, uimanager: uim2}
  helpers.assertEqual ev2.appels, 0, "cache de la partie en cours relu sans réévaluation"
  helpers.assertEqual #s2.resultat.annotations, 0

push helpers.runTest "annulation en cours : partie restituée, évaluateur fermé", ->
  raz!
  base = construire!
  snap = def.exporter!
  ev = FauxEval.nouveau RESULTATS
  ev.limite = 2 -- deux réponses automatiques, puis l'évaluateur se taît
  uim = nouvel_uim!
  ev.uim = uim
  -- Horloge injectable avançant de 1 s par position : le titre est alors
  -- rafraîchi à chaque position (le throttle de 500 ms est écoulé).
  -- Une position = deux tâches (étape + réponse de l'évaluateur) : on avance
  -- d'une tâche à la fois (`avancer 1`) pour que l'horloge progresse entre
  -- les positions au lieu d'être figée pendant que `avancer` vide la file.
  horloge_ms = 0
  horloge = -> horloge_ms
  fins = {}
  session = AnalyseUi.lancer base, PARTIE, {
    evaluateur: ev
    uimanager: uim
    horloge: horloge
    fin: (r, e) -> fins[#fins + 1] = {r, e}
  }
  while not session.fini and uim\pending! > 0
    horloge_ms += 1000
    uim\avancer 1
  helpers.assertFalse session.fini, "l'analyse attend l'évaluateur"
  helpers.assertEqual ev.appels, 3, "trois positions demandées"
  helpers.assertEqual ev\attentes!, 1, "une évaluation en attente"
  -- Le bouton Annuler du dialogue de progression (le dialogue n'a pas été
  -- refermé ni recréé pendant l'attente de l'évaluateur).
  d = dernier_dialogue uim
  helpers.assertTrue d ~= nil, "dialogue de progression affiché"
  helpers.assertTrue d.title\match("Analyse… 2 / 7"), "progression à jour : #{d.title}"
  helpers.assertEqual #uim.dialogues, 1, "un seul dialogue pendant l'attente"
  d.buttons[1][1].callback!
  helpers.assertTrue session.annule, "session annulée"
  helpers.assertTrue session.fini, "session terminée"
  helpers.assertEqual session.resultat, nil, "aucun résultat"
  helpers.assertEqual ev.fermes, 1, "évaluateur fermé"
  helpers.assertEqual ev.annules, 1, "évaluation en cours annulée"
  helpers.assertEqual ev\attentes!, 0, "plus aucune évaluation en attente"
  helpers.assertEqual #fins, 1, "opts.fin appelé une fois"
  helpers.assertEqual fins[1][1], nil, "pas de résultat"
  helpers.assertEqual fins[1][2], nil, "pas d'erreur non plus (annulation)"
  helpers.assertEqual def.exporter!, snap, "partie en cours EXACTEMENT restituée"

push helpers.runTest "dialogue de progression : un seul dialogue, titre rafraîchi au plus une fois par pas", ->
  raz!
  base = construire!
  courant = def.exporter!
  partie30 = {
    jeu: "fauxjeu", date: "2026-10-13", resultat: "*"
    chemin: "#{BASE}/30.bgp"
    coups: construire_30!
  }
  -- 100 ms par position (10 positions/s) : plus rapide que le pas de 500 ms.
  -- Une position = deux tâches (étape + réponse) : 50 ms par tâche, et on
  -- n'exécute qu'une tâche par appel (`avancer 1`) pour que l'horloge avance
  -- entre les positions (sinon `avancer` vide toute la file d'un coup).
  horloge_ms = 0
  horloge = -> horloge_ms
  ev = FauxEval.nouveau [{meilleur: nil, wp: 0.5, second_wp: nil, terminale: false} for _ = 1, 31]
  uim = nouvel_uim!
  ev.uim = uim
  session = AnalyseUi.lancer base, partie30, {
    evaluateur: ev
    uimanager: uim
    horloge: horloge
  }
  tours = 0
  while not session.fini and tours < 5000
    horloge_ms += 50
    break unless uim\pending! > 0
    uim\avancer 1
    tours += 1
  helpers.assertTrue session.fini, "session terminée"
  helpers.assertEqual ev.appels, 31, "31 positions évaluées (30 coups + position initiale)"

  -- PAS un dialogue par position : un seul créé/affiché, refermé une fois en fin
  -- de session (le nombre d'entrées de `dialogues` compte les `uim.show`).
  helpers.assertEqual #uim.dialogues, 1, "un seul ButtonDialog créé/affiché (#{#uim.dialogues})"
  helpers.assertEqual #uim.fermes, 1, "refermé une fois (#{#uim.fermes})"

  -- Le titre n'est rafraîchi qu'au plus une fois par `pas_titre_ms` : avec
  -- 100 ms/position, au plus ~1 + 31*100/500 mises à jour. Seuil raisonnable :
  -- le compteur doit rester très en dessous du nombre de positions, sans être
  -- nul puisque le titre a bien été rafraîchi en place.
  mises_a_jour = uim.dialogues[1].mises_a_jour or 0
  plafond = 1 + math.ceil(31 * 100 / AnalyseUi.pas_titre_ms)
  helpers.assertTrue mises_a_jour > 0, "le titre a été rafraîchi au moins une fois"
  helpers.assertTrue mises_a_jour <= plafond,
    "titre rafraîchi au plus une fois par #{AnalyseUi.pas_titre_ms} ms (#{mises_a_jour} mises à jour, plafond #{plafond})"
  helpers.assertTrue mises_a_jour < 31,
    "pas une mise à jour par position (#{mises_a_jour} pour 31 positions)"

  helpers.assertEqual def.exporter!, courant, "partie en cours restituée"

  -- Le bouton Annuler d'un dialogue ENCORE AFFICHÉ annule la session : on
  -- refait une session laissée en attente de l'évaluateur.
  raz!
  base2 = construire!
  snap2 = def.exporter!
  ev2 = FauxEval.nouveau RESULTATS
  ev2.limite = 1 -- une seule réponse automatique, puis l'évaluateur se taît
  uim2 = nouvel_uim!
  ev2.uim = uim2
  session2 = AnalyseUi.lancer base2, partie30, {
    evaluateur: ev2
    uimanager: uim2
    horloge: horloge
  }
  while not session2.fini and uim2\pending! > 0
    horloge_ms += 1000
    uim2\avancer!
  helpers.assertFalse session2.fini, "la session attend l'évaluateur"
  helpers.assertEqual #uim2.dialogues, 1, "un seul dialogue affiché"
  d = dernier_dialogue uim2
  helpers.assertTrue d ~= nil, "dialogue affiché"
  d.buttons[1][1].callback!
  helpers.assertTrue session2.annule, "session annulée par le bouton du dialogue affiché"
  helpers.assertTrue session2.fini, "session terminée"
  helpers.assertEqual #uim2.fermes, 1, "le dialogue affiché est refermé"
  helpers.assertEqual def.exporter!, snap2, "partie en cours restituée"

push helpers.runTest "annulation : une session finie ne se réannule pas", ->
  raz!
  base = construire!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  session = lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertTrue session.fini
  ev.fermes = 0
  session\annuler!
  helpers.assertEqual ev.fermes, 0, "l'évaluateur déjà fermé n'est pas refermé"
  helpers.assertEqual session.resultat.annotations[1].classe, "gaffe", "résultat intact"

push helpers.runTest "exception dans l'évaluateur (evaluer) : partie restituée", ->
  raz!
  base = construire!
  snap = def.exporter!
  ev = FauxEval.nouveau RESULTATS
  ev.planter = true
  uim = nouvel_uim!
  ev.uim = uim
  fins = {}
  session = AnalyseUi.lancer base, PARTIE, {
    evaluateur: ev
    uimanager: uim
    fin: (r, e) -> fins[#fins + 1] = {r, e}
  }
  uim\avancer!
  helpers.assertTrue session.fini, "session terminée"
  helpers.assertFalse session.annule, "ce n'est pas une annulation"
  helpers.assertTrue session.erreur ~= nil, "erreur mémorisée"
  helpers.assertTrue session.erreur\match("panne", 1, true), "message lisible : #{session.erreur}"
  helpers.assertEqual ev.fermes, 1, "évaluateur fermé"
  helpers.assertEqual #fins, 1
  helpers.assertEqual fins[1][1], nil, "pas de résultat"
  helpers.assertTrue fins[1][2]\match("panne", 1, true), "erreur transmise"
  helpers.assertEqual def.exporter!, snap, "partie en cours EXACTEMENT restituée"
  helpers.assertEqual visionneuse.appels, 0, "la visionneuse ne s'ouvre pas"

push helpers.runTest "exception APRÈS le rappel de l'évaluateur : partie restituée", ->
  raz!
  base = construire!
  snap = def.exporter!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  fins = {}
  session = AnalyseUi.lancer base, PARTIE, {
    evaluateur: ev
    uimanager: uim
    fin: (r, e) -> fins[#fins + 1] = {r, e}
  }
  -- La suite de la session (planification) lève : le pcall posé autour de
  -- l'appel au rappel doit le capter, sans laisser la partie rejouée.
  session.planifier = -> error "planification impossible"
  uim\avancer!
  helpers.assertTrue session.fini, "session terminée malgré l'exception"
  helpers.assertTrue session.erreur ~= nil, "erreur mémorisée"
  helpers.assertTrue session.erreur\match("planification", 1, true), "message : #{session.erreur}"
  helpers.assertEqual ev.fermes, 1, "évaluateur fermé"
  helpers.assertEqual def.exporter!, snap, "partie en cours EXACTEMENT restituée"
  helpers.assertEqual visionneuse.appels, 0, "la visionneuse ne s'ouvre pas"

push helpers.runTest "coup illégal dans la partie : erreur lisible, partie restituée", ->
  raz!
  base = construire!
  snap = def.exporter!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  fins = {}
  -- c1 puis c1 : le second coup est illégal (case déjà prise).
  session = lancer_et_vider base, {
    jeu: "fauxjeu", date: "2026-10-13", resultat: "*", coups: {"c1", "c1"}
  }, {evaluateur: ev, uimanager: uim, fin: (r, e) -> fins[#fins + 1] = {r, e}}
  helpers.assertTrue session.fini
  helpers.assertTrue session.erreur\match("illégal", 1, true), "message : #{session.erreur}"
  helpers.assertEqual ev.appels, 2, "seules les positions 0 et 1 sont évaluées"
  helpers.assertEqual def.exporter!, snap, "partie en cours intacte"
  helpers.assertEqual visionneuse.appels, 0

push helpers.runTest "échecs sans binaire Stockfish : nil + message, rien d'ouvert", ->
  raz!
  Uci = require "bg_uci"
  helpers.assertEqual Uci.localiser_binaire!, nil, "aucun binaire dans l'environnement de test"
  base = construire!
  def.nom = "chess"
  snap = def.exporter!
  fins = {}
  session, err = AnalyseUi.lancer base, PARTIE, {fin: (r, e) -> fins[#fins + 1] = {r, e}}
  helpers.assertEqual session, nil, "aucune session"
  helpers.assertTrue err\match("Stockfish introuvable"), "message : #{err}"
  helpers.assertEqual #fins, 1, "opts.fin prévenu"
  helpers.assertEqual fins[1][2], "Stockfish introuvable"
  helpers.assertEqual def.exporter!, snap, "partie intacte"
  helpers.assertEqual visionneuse.appels, 0, "rien d'ouvert"
  def.nom = "fauxjeu"

push helpers.runTest "évaluateur : une fabrique est appelée, une instance prise telle quelle", ->
  raz!
  base = construire!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  -- Instance : prise telle quelle.
  s1 = lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual s1.evals[1].wp, 0.55, "le faux évaluateur a servi"
  -- Fabrique : elle reçoit la base et les options et rend l'évaluateur.
  ev3 = FauxEval.nouveau RESULTATS
  ev3.uim = uim
  vus_fabrique = {}
  lancer_et_vider base, PARTIE, {
    evaluateur: (b, o) ->
      vus_fabrique = {base: b, opts: o}
      ev3
    uimanager: uim
    forcer: true
  }
  helpers.assertEqual ev3.appels, 8, "8 évaluations de plus (forcé, cache ignoré)"
  helpers.assertTrue vus_fabrique.base == base, "la fabrique reçoit la base"
  helpers.assertEqual vus_fabrique.opts.forcer, true, "la fabrique reçoit les options"

push helpers.runTest "cache ignoré quand opts.forcer est vrai", ->
  raz!
  base = construire!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual ev.appels, 8
  ev2 = FauxEval.nouveau RESULTATS
  uim2 = nouvel_uim!
  ev2.uim = uim2
  lancer_et_vider base, PARTIE, {evaluateur: ev2, uimanager: uim2, forcer: true}
  helpers.assertEqual ev2.appels, 8, "le cache est ignoré"

-- ==========================================================================
-- Faux Fond d'analyse en arrière-plan (contrat `base.fond`) : il ne rend que
-- ce qu'on lui donne, et compte ses appels.
-- ==========================================================================
FauxFond = {}
FauxFond.__index = FauxFond

FauxFond.nouveau = (evals, traits, materiaux, complet) ->
  setmetatable {
    appels: 0
    evals: evals or {}
    traits: traits or {}
    materiaux: materiaux or {}
    complet: complet or false
  }, FauxFond

FauxFond.evals_pour = (coups) =>
  @appels += 1
  {
    evals: [e for e in *@evals]
    traits: [t for t in *@traits]
    materiaux: [m for m in *@materiaux]
    complet: @complet
  }

-- Traits et matériel des 8 positions de PARTIE (k = 0..7), tels que les
-- publie le Fond. Alternance stricte ; chaque pièce vaut 3 points.
--   positions :  0     1     2     3     4     5     6     7
--   trait    :  1     2     1     2     1     2     1     2
--   mat. j1  :  0     3     3     6     6     3     3     6
--   mat. j2  :  0     0     3     3     6     6     9     9
TRAITS8 = {1, 2, 1, 2, 1, 2, 1, 2}
MATERIAUX8 = {
  {0, 0}, {3, 0}, {3, 3}, {6, 3}, {6, 6}, {3, 6}, {3, 9}, {6, 9}
}

push helpers.runTest "fond complet : aucune évaluation, aucun rejeu, annotations, cache, visionneuse", ->
  raz!
  base = construire!
  -- Le Fond ne sert que si la partie analysée EST la partie en cours.
  helpers.assertTrue def.rejouer(PARTIE.coups), "partie en cours = PARTIE"
  courant = def.exporter!
  releve.rejouer = 0
  releve.materiel = {}
  fond = FauxFond.nouveau RESULTATS, TRAITS8, MATERIAUX8, true
  base.fond = fond
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  vus = {}
  fins = {}
  session = lancer_et_vider base, PARTIE, {
    evaluateur: ev
    uimanager: uim
    progression: (k, n) -> vus[#vus + 1] = "#{k}/#{n}"
    fin: (r, e) -> fins[#fins + 1] = {r, e}
  }
  helpers.assertTrue session.fini, "session terminée immédiatement"
  helpers.assertEqual session.erreur, nil, "aucune erreur"
  helpers.assertEqual fond.appels, 1, "le Fond est interrogé une fois"
  helpers.assertEqual ev.appels, 0, "AUCUNE évaluation"
  helpers.assertEqual ev.fermes, 0, "aucun évaluateur démarré"
  helpers.assertEqual releve.rejouer, 0, "AUCUN rejeu"
  helpers.assertEqual nb_cles(releve.materiel), 0, "crochet materiel jamais appelé"
  helpers.assertEqual #vus, 0, "aucune progression rapportée"
  helpers.assertEqual #uim.dialogues, 0, "AUCUN dialogue de progression"

  -- Annotations venues du Fond, valeurs vérifiées à la main.
  anns = session.resultat.annotations
  helpers.assertEqual #anns, 7, "une annotation par coup"
  helpers.assertEqual classes_de(anns), CLASSES_ATTENDUES, "annotations du Fond"
  helpers.assertEqual anns[5].classe, "brillant", "brillant d'après le matériel du Fond"
  helpers.assertEqual anns[5].meilleur, "s1"
  presque anns[1].perte, 0.35, "perte du coup 1"
  presque anns[3].perte, 0.03, "perte du coup 3"
  helpers.assertEqual anns[1].wp_avant, 0.55
  helpers.assertEqual anns[1].wp_apres, 0.80
  points = session.resultat.points
  helpers.assertEqual #points, 7, "un point par coup"
  helpers.assertEqual points[5].classe, "brillant", "classe portée par le point"
  dom = session.resultat.domination
  helpers.assertEqual #dom, 8, "une valeur par position"
  presque dom[1], 0.1, "position 0 (trait 1, wp 0,55)"
  presque dom[2], -0.6, "position 1 (trait 2, wp 0,80)"
  presque dom[5], 0.7, "position 4 (trait 1, wp 0,85)"
  helpers.assertEqual #session.evals, 8, "8 évaluations recopiées du Fond"

  helpers.assertEqual #fins, 1, "opts.fin appelé une fois"
  helpers.assertTrue fins[1][1] ~= nil, "résultat transmis"
  helpers.assertEqual fins[1][2], nil, "pas d'erreur"
  helpers.assertEqual def.exporter!, courant, "partie en cours intacte"
  helpers.assertEqual trait, 2, "trait de la partie en cours"

  -- Cache et visionneuse, comme d'habitude.
  helpers.assertTrue lire("#{PARTIE.chemin}.analyse") ~= nil, "cache écrit"
  helpers.assertEqual lire("#{PARTIE.chemin}.analyse.sig")\gsub("%s+$", ""),
    AnalyseUi.signature(PARTIE.coups), "signature du journal"
  helpers.assertEqual visionneuse.appels, 1, "visionneuse ouverte"
  helpers.assertEqual classes_de(visionneuse.dernier.opts.analyse.annotations), CLASSES_ATTENDUES
  helpers.assertEqual #visionneuse.dernier.opts.analyse.domination, 8, "domination transmise"

push helpers.runTest "fond partiel : seules les positions manquantes sont rejouées et évaluées", ->
  raz!
  base = construire!
  helpers.assertTrue def.rejouer(PARTIE.coups), "partie en cours = PARTIE"
  courant = def.exporter!
  releve.rejouer = 0
  -- Positions 0, 1 et 2 déjà évaluées par le Fond ; 3..7 restent à faire.
  fond = FauxFond.nouveau [RESULTATS[i] for i = 1, 3], [TRAITS8[i] for i = 1, 3],
    [MATERIAUX8[i] for i = 1, 3], false
  base.fond = fond
  -- Le faux évaluateur rend ses résultats dans l'ordre des APPELS : les cinq
  -- positions manquantes 3..7 prennent donc les résultats k = 3..7.
  ev = FauxEval.nouveau [RESULTATS[i] for i = 4, 8]
  uim = nouvel_uim!
  ev.uim = uim
  session = lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertTrue session.fini, "session terminée"
  helpers.assertEqual session.erreur, nil, "aucune erreur"
  helpers.assertEqual ev.appels, 5, "seules les positions 3..7 sont évaluées"
  for i = 1, 5
    helpers.assertEqual ev.demandes[i].k, i + 2, "demande #{i} : position manquante"
  helpers.assertEqual releve.rejouer, 5, "seuls les préfixes manquants sont rejoués"
  helpers.assertEqual def.exporter!, courant, "partie en cours intacte après la session"

  -- Résultat IDENTIQUE à une analyse complète sans Fond.
  raz!
  base2 = construire!
  ev2 = FauxEval.nouveau RESULTATS
  uim2 = nouvel_uim!
  ev2.uim = uim2
  reference = lancer_et_vider base2, PARTIE, {evaluateur: ev2, uimanager: uim2}
  helpers.assertEqual ev2.appels, 8, "référence : analyse complète"
  a, b = session.resultat.annotations, reference.resultat.annotations
  helpers.assertEqual #a, #b, "autant d'annotations"
  for i = 1, #a
    helpers.assertEqual a[i].classe, b[i].classe, "annotation #{i} : classe"
    helpers.assertEqual a[i].coup, b[i].coup, "annotation #{i} : coup"
    helpers.assertEqual a[i].meilleur, b[i].meilleur, "annotation #{i} : meilleur"
    presque a[i].perte, b[i].perte, "annotation #{i} : perte"
    presque a[i].wp_avant, b[i].wp_avant, "annotation #{i} : wp_avant"
    presque a[i].wp_apres, b[i].wp_apres, "annotation #{i} : wp_apres"
  helpers.assertEqual #session.resultat.points, #reference.resultat.points, "mêmes points"
  dom = session.resultat.domination
  helpers.assertEqual #dom, #reference.resultat.domination, "même domination"
  for i = 1, #dom
    presque dom[i], reference.resultat.domination[i], "domination #{i}"
  -- Cache écrit, comme pour une analyse complète.
  helpers.assertTrue lire("#{PARTIE.chemin}.analyse") ~= nil, "cache écrit"
  helpers.assertEqual lire("#{PARTIE.chemin}.analyse.sig")\gsub("%s+$", ""),
    AnalyseUi.signature(PARTIE.coups), "signature du journal"
  helpers.assertEqual visionneuse.appels, 1, "visionneuse ouverte"

push helpers.runTest "fond ignoré : les coups analysés ne sont pas le journal courant", ->
  raz!
  base = construire!
  helpers.assertTrue def.rejouer(PARTIE.coups), "partie en cours = PARTIE"
  releve.rejouer = 0
  fond = FauxFond.nouveau RESULTATS, TRAITS8, MATERIAUX8, true
  base.fond = fond
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  autre = {
    jeu: "fauxjeu"
    date: "2026-10-13"
    resultat: "*"
    chemin: PARTIE.chemin
    coups: {"c1", "c2", "c3", "c4", "s1", "c5", "c9"}
  }
  session = lancer_et_vider base, autre, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual fond.appels, 0, "le Fond n'est même pas interrogé"
  helpers.assertEqual ev.appels, 8, "analyse complète, comme sans Fond"
  helpers.assertEqual releve.rejouer, 8, "chaque position est rejouée"
  helpers.assertEqual session.erreur, nil
  helpers.assertEqual #session.resultat.annotations, 7, "analyse complète malgré le Fond"
  -- Journal différent de PARTIE : les annotations ne sont donc PAS celles que
  -- le Fond aurait pu fournir (il n'a servi à rien ici).
  helpers.assertEqual session.resultat.annotations[7].coup, "c9"

push helpers.runTest "base.fond nil : comportement inchangé", ->
  raz!
  base = construire!
  helpers.assertTrue def.rejouer(PARTIE.coups), "partie en cours = PARTIE"
  courant = def.exporter!
  releve.rejouer = 0
  base.fond = nil
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  session = lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual ev.appels, 8, "analyse complète"
  helpers.assertEqual releve.rejouer, 8, "chaque position est rejouée"
  helpers.assertEqual session.erreur, nil
  helpers.assertEqual classes_de(session.resultat.annotations), CLASSES_ATTENDUES
  helpers.assertEqual def.exporter!, courant, "partie en cours intacte"

push helpers.runTest "fond inutilisable : ignoré, sans planter l'analyse", ->
  raz!
  base = construire!
  helpers.assertTrue def.rejouer(PARTIE.coups), "partie en cours = PARTIE"
  releve.rejouer = 0
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  -- Fond sans `evals_pour` : rien à réutiliser, comportementinchangé.
  base.fond = {}
  s1 = lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual ev.appels, 8, "sans evals_pour : analyse complète"
  helpers.assertEqual s1.erreur, nil
  raz!
  base2 = construire!
  ev2 = FauxEval.nouveau RESULTATS
  uim2 = nouvel_uim!
  ev2.uim = uim2
  -- Fond dont `evals_pour` lève : l'exception est capturée.
  base2.fond = {evals_pour: -> error "fond en panne"}
  s2 = lancer_et_vider base2, PARTIE, {evaluateur: ev2, uimanager: uim2}
  helpers.assertEqual ev2.appels, 8, "evals_pour en panne : analyse complète"
  helpers.assertEqual s2.erreur, nil, "aucune erreur remontée"
  helpers.assertEqual classes_de(s2.resultat.annotations), CLASSES_ATTENDUES

push helpers.runTest "fond complet : traits et matériel du Fond transmis", ->
  raz!
  base = construire!
  helpers.assertTrue def.rejouer(PARTIE.coups), "partie en cours = PARTIE"
  releve.rejouer = 0
  releve.materiel = {}
  -- Traits INVERSÉS par rapport à l'alternance : la domination doit suivre le
  -- Fond, pas le défaut du module.
  traits = [2 for _ = 1, 8]
  -- Matériel : le joueur 2 sacrifie 3 points entre les positions 4 et 6, ce qui
  -- rend le coup n°5 (k = 4) « brillant » d'après le seul matériel du Fond.
  materiaux = {
    {0, 0}, {0, 0}, {0, 0}, {0, 0}
    {0, 6}
    {0, 0}
    {0, 3}
    {0, 0}
  }
  fond = FauxFond.nouveau RESULTATS, traits, materiaux, true
  base.fond = fond
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  session = lancer_et_vider base, PARTIE, {evaluateur: ev, uimanager: uim}
  helpers.assertEqual ev.appels, 0, "aucune évaluation"
  helpers.assertEqual releve.rejouer, 0, "aucun rejeu"
  helpers.assertEqual session.erreur, nil
  helpers.assertEqual session.resultat.annotations[5].classe, "brillant",
    "brillant d'après le matériel du Fond (j2, sacrifice de 3)"
  dom = session.resultat.domination
  presque dom[1], -0.1, "trait 2 à la position 0 (wp 0,55) : domination inversée"
  presque dom[2], -0.6, "trait 2 à la position 1 (wp 0,80)"
  presque dom[5], -0.7, "trait 2 à la position 4 (wp 0,85)"

push helpers.runTest "évaluateur par défaut : EvalSearch des crochets du jeu (en mémoire)", ->
  raz!
  vrai = package.loaded["bg_eval_search"]
  recu = nil
  package.loaded["bg_eval_search"] = {
    nouveau: (opts) ->
      recu = opts
      e = FauxEval.nouveau RESULTATS
      e.uim = opts.uimanager
      e
  }
  base = construire!
  uim = nouvel_uim!
  -- `deporte: false` : évaluateur construit et conduit DANS le processus
  -- courant (repli sans fork, et couture de ce test).
  session = lancer_et_vider base, PARTIE, {uimanager: uim, deporte: false}
  helpers.assertEqual recu.echelle, 31, "échelle du def (echelle_analyse)"
  helpers.assertEqual recu.profondeur, 4, "profondeur par défaut"
  helpers.assertTrue recu.coup_vers_brut == def.coup_vers_brut, "crochet coup_vers_brut du def"
  helpers.assertTrue recu.uimanager == uim, "uimanager transmis à l'évaluateur"
  helpers.assertEqual classes_de(session.resultat.annotations), CLASSES_ATTENDUES
  -- def.profondeur_analyse (rithmomachie) est prise en compte.
  def.profondeur_analyse = 2
  raz!
  base2 = construire!
  uim2 = nouvel_uim!
  lancer_et_vider base2, PARTIE, {uimanager: uim2, forcer: true, deporte: false}
  helpers.assertEqual recu.profondeur, 2, "profondeur du def (profondeur_analyse)"
  def.profondeur_analyse = nil
  package.loaded["bg_eval_search"] = vrai

push helpers.runTest "évaluateur par défaut : DÉPORTÉ dans un processus fils", ->
  raz!
  vrai = package.loaded["bg_eval_search"]
  recu = nil
  package.loaded["bg_eval_search"] = {
    nouveau: (opts) ->
      recu = opts
      e = FauxEval.nouveau RESULTATS
      e.uim = opts.uimanager
      e
  }
  base = construire!
  uim = nouvel_uim!
  ev, err = AnalyseUi.creer_evaluateur base, {uimanager: uim}
  helpers.assertTrue ev ~= nil, "évaluateur créé (#{tostring err})"
  helpers.assertEqual recu, nil, "aucun évaluateur construit dans le processus du père"
  -- L'évaluateur déporté expose le contrat commun, sans démarrage de calcul.
  helpers.assertTrue type(ev.evaluer) == "function", "evaluer"
  helpers.assertTrue type(ev.annuler) == "function", "annuler"
  helpers.assertTrue type(ev.fermer) == "function", "fermer"
  pcall (-> ev\fermer!)
  package.loaded["bg_eval_search"] = vrai

-- ==========================================================================
-- Déport réel : la session d'analyse évalue dans un PROCESSUS FILS
-- ==========================================================================
-- Évaluateur sans état, dont le résultat ne dépend que de la position (k) :
-- chaque processus fils rend donc la sienne, et les annotations doivent être
-- exactement celles de l'évaluateur en mémoire.
EvalParPosition = {}
EvalParPosition.__index = EvalParPosition

EvalParPosition.nouveau = (ordonnanceur, resultats) ->
  setmetatable {uim: ordonnanceur, resultats: resultats, appels: 0}, EvalParPosition

EvalParPosition.evaluer = (demande, rappel) =>
  @appels += 1
  r = @resultats[demande.k + 1]
  @uim\scheduleIn 0, -> rappel r
  true

EvalParPosition.annuler = -> true
EvalParPosition.fermer = -> true

-- Vide la boucle de l'UIManager jusqu'à la fin de la session, en laissant au
-- processus fils le temps de travailler (budget en temps CPU, jamais infini).
vider_fils = (session, uim, budget_s=60) ->
  fin = os.clock! + budget_s
  while not session.fini and uim\pending! > 0 and os.clock! < fin
    uim\avancer!
  session

push helpers.runTest "déport : la session évalue dans un PROCESSUS FILS", ->
  raz!
  base = construire!
  def.evaluateur_analyse = (opts) -> EvalParPosition.nouveau opts.uimanager, RESULTATS
  uim = nouvel_uim!
  session = AnalyseUi.lancer base, PARTIE, {uimanager: uim}
  helpers.assertTrue session ~= nil, "session créée"
  vider_fils session, uim
  def.evaluateur_analyse = nil
  helpers.assertEqual session.erreur, nil, "aucune erreur (#{tostring session.erreur})"
  helpers.assertTrue session.fini, "session terminée"
  helpers.assertEqual classes_de(session.resultat.annotations), CLASSES_ATTENDUES,
    "classes rendues par les processus fils"
  presque session.resultat.domination[1], 0.1, "domination à la position 0 (trait 1, wp 0,55)"
  -- Le rejeu, lui, est resté dans le père : une fois par position (k = 0..7).
  helpers.assertEqual releve.rejouer, 8, "8 rejeux dans le processus de l'interface"
  helpers.assertEqual visionneuse.appels, 1, "visionneuse ouverte avec les annotations"

os.execute "rm -rf #{BASE}"
-- Le rejeu de l'analyse transmet la config de la partie ARCHIVÉE (carte de
-- Traversal, taille du Go) : sans elle, le rejeu se faisait sur la position
-- courante (coups illégaux, abandon silencieux, vu dans l'émulateur).
push helpers.runTest "rejeu : la config de la partie archivée est transmise à rejouer", ->
  raz!
  base = construire!
  ev = FauxEval.nouveau RESULTATS
  uim = nouvel_uim!
  ev.uim = uim
  partie = {k, v for k, v in pairs PARTIE}
  partie.config = {relief: "carte-de-l-archive"}
  releve.config = nil
  lancer_et_vider base, partie, {evaluateur: ev, uimanager: uim, forcer: true}
  helpers.assertTrue releve.rejouer > 0, "la session a rejoué"
  helpers.assertTrue releve.config != nil and releve.config.relief == "carte-de-l-archive", "config transmise"

os.exit 1 if not helpers.report results
print "All tests passed"

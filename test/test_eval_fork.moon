-- test/test_eval_fork.moon
-- Évaluateur déporté (bg_eval_fork) : l'évaluation d'une position tourne dans
-- un PROCESSUS FILS, le père ne fait que sonder le tube sans bloquer.
--
-- Contenu :
--   * encodage/décodage de la ligne d'échange (chaîne avec espaces et
--     guillemets, nombres, booléens, nil) et refus du bruit ;
--   * aller-retour RÉEL (fork) : un évaluateur qui avance par tranches dans
--     l'ordonnanceur du fils rend son résultat au père, sans bloquer ;
--   * la position n'est pas transportée : le fils travaille sur une COPIE
--     (copie sur écriture) et ses modifications ne touchent pas le père ;
--   * `annuler!` tue le fils (aucun rappel, aucun zombie) et un nouveau
--     calcul peut repartir ensuite ;
--   * fabrique indisponible / délai dépassé / aucun rappel : le père reçoit
--     nil + un message lisible, jamais d'exception ;
--   * repli SANS fork : évaluation en mémoire, pilotée par l'UIManager ;
--   * UIManager absent : refus explicite ;
--   * `fermer!` idempotent et définitif.
--
-- Les tests qui touchent au processus fils utilisent la vraie fourche FFI
-- (`ForkEval.forker_ffi`), comme test_bg_uci le fait pour le transport UCI ;
-- `test/faux_koreader` remplace `ffi/util` (la fourche de référence de
-- KOReader) par un bouchon, d'où l'injection explicite.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
FauxUIM = require "test.faux_uimanager"
ForkEval = require "bg_eval_fork"
-- Chargés AVANT tout fork : un vrai évaluateur sert au test d'intégration,
-- et `require` dans un processus fils doit rester l'exception.
EvalSearch = require "bg_eval_search"
Morpion = require "test.jeu_morpion"
ffi = require "ffi"

import concat, remove from table

results = {}
push = (v) -> results[#results + 1] = v

-- ==========================================================================
-- Évaluateurs factices
-- ==========================================================================
-- Répond après `tranches` planifications dans l'ordonnanceur reçu : c'est la
-- forme exacte sous laquelle les vrais évaluateurs (bg_eval_search,
-- bg_eval_go, bg_eval_uci) avancent.
EvalTranches = {}
EvalTranches.__index = EvalTranches

EvalTranches.nouveau = (resultat, tranches, releve) ->
  setmetatable {
    resultat: resultat
    tranches: tranches or 1
    releve: releve or {}
    uim: nil
    ferme: 0
    vu_demande: nil
  }, EvalTranches

EvalTranches.evaluer = (demande, rappel) =>
  @vu_demande = demande
  @releve.evaluations = (@releve.evaluations or 0) + 1
  @releve.position_vue = demande.position
  -- Modification de la position DANS le fils : preuve de la copie privée.
  if @releve.muter and demande.position
    demande.position.mutation = "fils"
    if type(demande.position.journal) == "table"
      demande.position.journal[#demande.position.journal + 1] = "coup-du-fils"
  reste = @tranches
  etape = nil
  etape = ->
    reste -= 1
    if reste <= 0
      rappel @resultat
    else
      @uim\scheduleIn 0, etape
  @uim\scheduleIn 0, etape
  true

EvalTranches.annuler = => @releve.annules = (@releve.annules or 0) + 1
EvalTranches.fermer = => @ferme += 1

-- Évaluateur MUET : il ne planifie rien et n'appelle jamais le rappel.
EvalMuet = {}
EvalMuet.__index = EvalMuet
EvalMuet.nouveau = -> setmetatable {ferme: 0}, EvalMuet
EvalMuet.evaluer = => true
EvalMuet.annuler = -> true
EvalMuet.fermer = =>
  @ferme += 1
  true

-- Évaluateur qui lève dans `evaluer`.
EvalPanne = {}
EvalPanne.__index = EvalPanne
EvalPanne.nouveau = -> setmetatable {ferme: 0}, EvalPanne
EvalPanne.evaluer = -> error "évaluateur en panne"
EvalPanne.annuler = -> true
EvalPanne.fermer = =>
  @ferme += 1
  true

-- ==========================================================================
-- Outils
-- ==========================================================================
-- Pousse le faux UIManager jusqu'à ce que le rappel soit arrivé (ou épuisement).
drainer = (uim, recu, max=20000) ->
  tours = 0
  while recu.vu == nil and recu.erreur == nil and tours < max
    uim\avancer 1
    tours += 1
  recu

-- Fourche réelle instrumentée : le test relève les pid pour vérifier ensuite
-- qu'aucun fils ne survit (kill(pid, 0) -> ESRCH).
fourche_suivie = (pids) ->
  (enfant) ->
    pid, fd = ForkEval.forker_ffi enfant
    pids[#pids + 1] = pid if pid
    pid, fd

vivant = (pid) ->
  return false unless pid
  ffi.C.kill(pid, 0) == 0

-- ==========================================================================
-- Encodage / décodage
-- ==========================================================================
push helpers.runTest "littéral : valeurs simples, une seule ligne", ->
  helpers.assertEqual ForkEval.litteral(nil), "nil", "nil"
  helpers.assertEqual ForkEval.litteral(true), "true", "booléen vrai"
  helpers.assertEqual ForkEval.litteral(false), "false", "booléen faux"
  helpers.assertEqual ForkEval.litteral(0.5), "0.5", "nombre"
  helpers.assertEqual ForkEval.litteral(2), "2", "entier"
  s = ForkEval.litteral "e2 e4 \"x\""
  helpers.assertEqual #(s\gsub "\n", ""), #s, "aucun saut de ligne"
  -- Le littéral se relit tel quel.
  v = (loadstring "return #{s}")!
  helpers.assertEqual v, "e2 e4 \"x\"", "chaîne relue à l'identique"
  -- L'encodeur produit une ligne complète, décodable telle quelle.
  ligne = ForkEval.encoder {meilleur: "a1 b2", wp: 0.25, second_wp: nil, terminale: true}
  helpers.assertEqual ligne\sub(1, 1), "R", "étiquette de résultat"
  r = ForkEval.decoder ligne
  helpers.assertEqual r.meilleur, "a1 b2", "chaîne avec espace"
  helpers.assertEqual r.wp, 0.25, "wp"
  helpers.assertEqual r.second_wp, nil, "second_wp nil"
  helpers.assertEqual r.terminale, true, "terminale"

push helpers.runTest "decoder : bruit, erreur du fils, résultat", ->
  r, err = ForkEval.decoder nil
  helpers.assertEqual r, nil
  helpers.assertTrue (err\match "aucune réponse"), "message : #{err}"
  r, err = ForkEval.decoder "Xbidule"
  helpers.assertEqual r, nil
  helpers.assertTrue (err\match "inconnue"), "message : #{err}"
  r, err = ForkEval.decoder 'E"moteur absent"'
  helpers.assertEqual r, nil
  helpers.assertEqual err, "moteur absent", "message d'erreur du fils"
  r = ForkEval.decoder 'R{meilleur = "e2e4", wp = 0.25, second_wp = nil, terminale = false}'
  helpers.assertEqual r.meilleur, "e2e4"
  helpers.assertEqual r.wp, 0.25
  helpers.assertEqual r.second_wp, nil
  helpers.assertEqual r.terminale, false

-- ==========================================================================
-- Aller-retour réel dans un processus fils
-- ==========================================================================
push helpers.runTest "réel : le fils évalue par tranches et le père reçoit le résultat", ->
  uim = FauxUIM.nouveau!
  pids = {}
  releve = {}
  resultat = {meilleur: "e2 e4", wp: 0.75, second_wp: 0.5, terminale: false}
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      e = EvalTranches.nouveau resultat, 3, releve
      e.uim = ordonnanceur
      e
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie pids
  }
  recu = {}
  demande = {k: 2, position: {journal: {"a1", "b2"}, mutation: nil}}
  ok, err = ev\evaluer demande, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  helpers.assertTrue ok, "evaluer accepté (#{tostring err})"
  -- Rien n'est encore arrivé : le père a rendu la main.
  helpers.assertTrue recu.vu == nil, "aucune réponse immédiate"
  drainer uim, recu
  helpers.assertTrue recu.vu, "le rappel est arrivé"
  helpers.assertEqual recu.erreur, nil, "aucune erreur"
  helpers.assertEqual recu.r.meilleur, "e2 e4", "coup transmis (espaces compris)"
  helpers.assertEqual recu.r.wp, 0.75, "wp transmis"
  helpers.assertEqual recu.r.second_wp, 0.5, "second_wp transmis"
  helpers.assertEqual recu.r.terminale, false, "terminale transmis"
  helpers.assertEqual #pids, 1, "un seul fils"
  helpers.assertFalse vivant(pids[1]), "fils récolté (aucun zombie)"
  ev\fermer!
  helpers.assertEqual ev\fermer!, true, "fermer! idempotent"

push helpers.runTest "réel : la position du père n'est pas touchée par le fils", ->
  uim = FauxUIM.nouveau!
  releve = {muter: true}
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      e = EvalTranches.nouveau({meilleur: nil, wp: 0.5, second_wp: nil, terminale: true}, 1, releve)
      e.uim = ordonnanceur
      e
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie {}
  }
  position = {journal: {"a1"}, mutation: nil}
  recu = {}
  ev\evaluer {k: 1, position: position}, (r) ->
    recu.r = r
    recu.vu = true
  drainer uim, recu
  helpers.assertTrue recu.vu, "le rappel est arrivé"
  helpers.assertEqual position.mutation, nil, "le père ne voit pas la mutation du fils"
  helpers.assertEqual #position.journal, 1, "journal du père intact"
  ev\fermer!

push helpers.runTest "réel : annuler! tue le fils, sans rappel, puis un calcul repart", ->
  uim = FauxUIM.nouveau!
  pids = {}
  releve = {}
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      -- Le fils ne répond jamais : il boucle par tranches.
      e = EvalTranches.nouveau({wp: 0.5}, 1e9, releve)
      e.uim = ordonnanceur
      e
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie pids
  }
  appels = 0
  ev\evaluer {k: 1, position: {}}, ->
    appels += 1
  uim\avancer 3
  pid = pids[1]
  helpers.assertTrue pid != nil, "un fils a démarré"
  helpers.assertTrue vivant(pid), "le fils travaille"
  ev\annuler!
  helpers.assertFalse vivant(pid), "le fils est mort (SIGKILL + récolte)"
  helpers.assertEqual appels, 0, "aucun rappel après annulation"
  -- Un nouveau calcul repart de zéro.
  ev.fabrique = (ordonnanceur) ->
    e = EvalTranches.nouveau({meilleur: "h8", wp: 1, second_wp: nil, terminale: false}, 1, releve)
    e.uim = ordonnanceur
    e
  recu = {}
  ev\evaluer {k: 2, position: {}}, (r) ->
    recu.r = r
    recu.vu = true
  drainer uim, recu
  helpers.assertEqual recu.r.meilleur, "h8", "nouveau calcul après annulation"
  helpers.assertEqual #pids, 2, "un second fils"
  helpers.assertFalse vivant(pids[2]), "second fils récolté"
  ev\fermer!

-- ==========================================================================
-- Intégration : un VRAI évaluateur dans un vrai processus fils
-- ==========================================================================
push helpers.runTest "réel : un VRAI évaluateur (EvalSearch) rend son résultat à travers le fil", ->
  uim = FauxUIM.nouveau!
  fabriques = 0
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      -- Compté dans le FILS : la copie sur écriture laisse le compteur du
      -- père à zéro, preuve que la construction a bien lieu de l'autre côté.
      fabriques += 1
      EvalSearch.nouveau {
        uimanager: ordonnanceur
        tranche: 5
        profondeur: 2
        echelle: 20
        coup_vers_brut: (coup) -> tostring coup
      }
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie {}
  }
  -- X en 1, X en 2, O en 4, O en 5 : X au trait gagne en jouant la case 3.
  position = Morpion.nouveau "XX.OO...."
  recu = {}
  ok = ev\evaluer {k: 4, position: position}, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  helpers.assertTrue ok, "evaluer accepté"
  drainer uim, recu
  helpers.assertEqual recu.erreur, nil, "aucune erreur"
  helpers.assertTrue recu.r ~= nil, "un résultat est revenu du fil"
  helpers.assertEqual recu.r.terminale, false, "position non terminale"
  helpers.assertEqual recu.r.meilleur, "3", "le gain immédiat est trouvé dans le fil"
  helpers.assertEqual fabriques, 0, "l'évaluateur est construit dans le FILS, pas dans le père"
  helpers.assertEqual #position.pile, 0, "la position du père n'a pas été jouée"
  ev\fermer!

-- ==========================================================================
-- Fourche de référence de KOReader (`ffi/util`)
-- ==========================================================================
-- Faux `ffi/util` : mêmes fonctions que KOReader (`runInSubProcess`,
-- `writeToFD`), sur de vrais tuyaux et un vrai fork. Il sert à exercer
-- l'ADAPTATEUR de la fourche de référence, et pas seulement la fourche FFI de
-- repli — c'est par elle que passe la production, et un saut de ligne oublié
-- y a déjà fait perdre une analyse entière (le père ne voyant jamais de
-- ligne).
faux_ffi_util = ->
  {
    runInSubProcess: (travail, with_pipe) ->
      tube = ffi.new "int[2]"
      return false, "pipe" if ffi.C.pipe(tube) != 0
      pid = ffi.C.fork!
      if pid < 0
        ffi.C.close tube[0]
        ffi.C.close tube[1]
        return false, "fork"
      if pid == 0
        ffi.C.close tube[0]
        pcall (-> ffi.C.setpgid 0, 0)
        pcall travail, pid, tube[1]
        ffi.C.close tube[1]
        ffi.C._exit 0
      ffi.C.close tube[1]
      pid, tube[0]
    writeToFD: (fd, data, close_fd) ->
      n = ffi.C.write fd, data, #data
      ffi.C.close fd if close_fd
      n == #data
  }

push helpers.runTest "réel : la fourche de KOReader (ffi/util) écrit bien une LIGNE", ->
  vrai = package.loaded["ffi/util"]
  package.loaded["ffi/util"] = faux_ffi_util!
  uim = FauxUIM.nouveau!
  forker = ForkEval.forker_ffiutil!
  helpers.assertTrue (forker != nil), "adaptateur ffi/util disponible"
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      e = EvalTranches.nouveau({meilleur: "g1 g2", wp: 0.5, second_wp: nil, terminale: false}, 1, {})
      e.uim = ordonnanceur
      e
    uimanager: uim
    intervalle: 0
    forker: forker
  }
  recu = {}
  ev\evaluer {k: 0, position: {}}, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  drainer uim, recu
  package.loaded["ffi/util"] = vrai
  helpers.assertEqual recu.erreur, nil, "aucune erreur (#{tostring recu.erreur})"
  helpers.assertEqual recu.r.meilleur, "g1 g2", "résultat venu par la fourche ffi/util"
  helpers.assertEqual recu.r.wp, 0.5, "wp transmis"
  ev\fermer!

-- ==========================================================================
-- Résolution de l'UIManager (aucun injecté : le cas de la PRODUCTION)
-- ==========================================================================
push helpers.runTest "UIManager résolu par require quand aucun n'est injecté", ->
  vrai = package.loaded["ui/uimanager"]
  uim = FauxUIM.nouveau!
  package.loaded["ui/uimanager"] = uim
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      e = EvalTranches.nouveau({meilleur: "a1", wp: 0.4, second_wp: nil, terminale: false}, 1, {})
      e.uim = ordonnanceur
      e
    intervalle: 0
    forker: fourche_suivie {}
  }
  -- `uim_reel` doit RENDRE l'UIManager résolu (une affectation seule ne rend
  -- rien en MoonScript : cette régression rendait toute analyse muette, car
  -- `AnalyseUi.lancer` n'injecte pas d'UIManager).
  helpers.assertTrue (ev\uim_reel! == uim), "uim_reel rend l'UIManager résolu"
  recu = {}
  ok = ev\evaluer {k: 0, position: {}}, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  helpers.assertTrue ok, "evaluer accepté"
  drainer uim, recu
  package.loaded["ui/uimanager"] = vrai
  helpers.assertEqual recu.erreur, nil, "aucune erreur (#{tostring recu.erreur})"
  helpers.assertEqual recu.r.meilleur, "a1", "résultat rendu sans UIManager injecté"
  ev\fermer!

-- ==========================================================================
-- Échecs
-- ==========================================================================
push helpers.runTest "fils : fabrique indisponible -> nil + message, sans exception", ->
  uim = FauxUIM.nouveau!
  ev = ForkEval.nouveau {
    fabrique: -> nil
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie {}
  }
  recu = {}
  ok = ev\evaluer {k: 0, position: {}}, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  helpers.assertTrue ok, "evaluer accepté"
  drainer uim, recu
  helpers.assertEqual recu.r, nil, "aucun résultat"
  helpers.assertTrue (recu.erreur\match "indisponible"), "message : #{recu.erreur}"
  ev\fermer!

push helpers.runTest "fils : évaluateur en panne -> nil + message", ->
  uim = FauxUIM.nouveau!
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      e = EvalPanne.nouveau!
      e.uim = ordonnanceur
      e
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie {}
  }
  recu = {}
  ev\evaluer {k: 0, position: {}}, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  drainer uim, recu
  helpers.assertEqual recu.r, nil, "aucun résultat"
  helpers.assertTrue (recu.erreur\match "panne"), "message : #{recu.erreur}"
  ev\fermer!

push helpers.runTest "fils : aucun rappel planifié -> nil + message", ->
  uim = FauxUIM.nouveau!
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      e = EvalMuet.nouveau!
      e.uim = ordonnanceur
      e
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie {}
  }
  recu = {}
  ev\evaluer {k: 0, position: {}}, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  drainer uim, recu
  helpers.assertEqual recu.r, nil, "aucun résultat"
  helpers.assertTrue (recu.erreur\match "planifiée"), "message : #{recu.erreur}"
  ev\fermer!

push helpers.runTest "fils : délai dépassé -> nil + message", ->
  uim = FauxUIM.nouveau!
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      -- Le fils se replanifie sans fin à 50 ms : le délai (20 ms) tombe avant.
      boucle = nil
      boucle = -> ordonnanceur\scheduleIn 0.05, boucle
      {
        evaluer: (demande, rappel) ->
          boucle!
          true
        annuler: -> true
        fermer: -> true
      }
    uimanager: uim
    intervalle: 0
    limite_ms: 20
    forker: fourche_suivie {}
  }
  recu = {}
  ev\evaluer {k: 0, position: {}}, (r, e) ->
    recu.r = r
    recu.erreur = e
    recu.vu = true
  drainer uim, recu
  helpers.assertEqual recu.r, nil, "aucun résultat"
  helpers.assertTrue (recu.erreur\match "délai"), "message : #{recu.erreur}"
  ev\fermer!

-- ==========================================================================
-- Replis
-- ==========================================================================
push helpers.runTest "repli : fork refusé -> évaluation en MÉMOIRE (même contrat)", ->
  uim = FauxUIM.nouveau!
  releve = {}
  ev = ForkEval.nouveau {
    fabrique: (gestionnaire) ->
      e = EvalTranches.nouveau({meilleur: "d4", wp: 0.6, second_wp: nil, terminale: false}, 2, releve)
      -- L'évaluateur en mémoire reçoit l'UIManager du PÈRE.
      e.uim = gestionnaire
      e
    uimanager: uim
    forker: (-> nil, "fork refusé")
  }
  recu = {}
  ok = ev\evaluer {k: 0, position: {}}, (r) ->
    recu.r = r
    recu.vu = true
  helpers.assertTrue ok, "evaluer accepté"
  drainer uim, recu
  helpers.assertEqual recu.r.meilleur, "d4", "résultat rendu en mémoire"
  helpers.assertEqual releve.evaluations, 1, "une évaluation"
  -- `annuler!` atteint l'évaluateur en mémoire (un par évaluation lancée).
  ev\evaluer {k: 0, position: {}}, ->
  ev\annuler!
  helpers.assertEqual releve.annules, 2, "annuler! transmis à l'évaluateur en mémoire"
  ev\fermer!

push helpers.runTest "sans UIManager : refus explicite, aucun calcul", ->
  ev = ForkEval.nouveau {fabrique: -> error "jamais appelée"}
  -- UIManager sans `scheduleIn` : le père n'aurait aucun moyen de sonder.
  ev.uim = {}
  ev.forker = -> error "jamais appelée"
  r, err = ev\evaluer {k: 0, position: {}}, ->
  helpers.assertEqual r, nil
  helpers.assertTrue (err\match "UIManager"), "message : #{err}"

push helpers.runTest "fermer! : définitif, aucun rappel, idempotent", ->
  uim = FauxUIM.nouveau!
  ev = ForkEval.nouveau {
    fabrique: (ordonnanceur) ->
      e = EvalTranches.nouveau({wp: 0.5}, 1, {})
      e.uim = ordonnanceur
      e
    uimanager: uim
    intervalle: 0
    forker: fourche_suivie {}
  }
  appels = 0
  ev\evaluer {k: 0, position: {}}, ->
    appels += 1
  ev\fermer!
  helpers.assertEqual ev\fermer!, true, "idempotent"
  uim\avancer 100
  helpers.assertEqual appels, 0, "aucun rappel après fermeture"

os.exit 1 if not helpers.report results
print "All tests passed"

-- bg_eval_fork.moon
-- ÉVALUATEUR DÉPORTÉ : l'évaluation d'une position tourne dans un PROCESSUS
-- FILS, jamais dans celui de l'interface.
--
-- =========================================================================
-- Pourquoi
-- =========================================================================
-- Les évaluateurs réels (bg_eval_search, bg_eval_go, bg_eval_uci) avancent
-- par « tranches » replanifiées dans la boucle de l'UIManager. Sur un
-- lecteur de livres électronique, une tranche dure 100 ms et une recherche
-- profonde en enchaîne des dizaines : l'interface répond, mais saccade, et
-- l'analyse de toute une partie (des dizaines de positions) laisse la
-- liseuse poussive du début à la fin. Ce module déplace le calcul : chaque
-- position est confiée à un `fork`, le fils travaille d'un trait et rend son
-- résultat par un tube, le père ne fait plus que sonder ce tube
-- (non bloquant) depuis la boucle de l'UIManager.
--
-- =========================================================================
-- Contrat (identique à celui de bg_eval_search / bg_eval_go / bg_eval_uci)
-- =========================================================================
--   ev = ForkEval.nouveau {
--     fabrique   = (uimanager) -> <instance d'évaluateur réel>
--                  FABRIQUE, jamais une instance : elle est appelée DANS LE
--                  FILS, avec l'ordonnanceur local du fils (voir plus bas).
--     uimanager  = <UIManager du PÈRE>   -- optionnel, résolu paresseusement
--     intervalle = 0.05                 -- secondes entre deux sondages
--     limite_ms  = 300000               -- borne du calcul DU FILS ; faux =
--                                          aucune borne (nil = défaut)
--     forker     = <fonction de fork>   -- optionnel (couture de test) :
--                                          (enfant) -> pid, fd_lecture
--     horloge    = <() -> ms>           -- optionnel (couture de test)
--   }
--   ev\evaluer demande, rappel     -- NON bloquant
--   ev\annuler!                    -- tue le fils en cours, sans rappel
--   ev\fermer!                     -- annuler! + définitif, idempotent
--
-- `demande` et `rappel` ont le contrat des évaluateurs ci-dessus. La
-- `demande` contient un OBJET `position` incrémentable (position de jeu) :
-- il n'est jamais sérialisé — le `fork` en donne une copie privée au fils
-- (copie sur écriture), qui peut donc le faire évoluer sans que la partie en
-- cours ni l'analyse du père n'en voient rien.
--
-- =========================================================================
-- Ce que fait chaque camp
-- =========================================================================
-- FILS : construit l'évaluateur réel (`fabrique`), le fait avancer jusqu'à
-- son rappel au moyen d'un ordonnanceur minimal (les évaluateurs ne parlent
-- que `scheduleIn`/`unschedule`), puis écrit UNE ligne dans le tube et
-- sort par `_exit` — jamais par `os.exit`, qui viderait les tampons stdio
-- hérités du père. Le tube est le SEUL canal : aucune sortie standard,
-- aucun effet de bord sur les fichiers du père.
--
-- PÈRE : `evaluer` rend tout de suite ; `sonder` (replanifié dans
-- l'UIManager) lit ce qui est disponible sans bloquer, récolte le fils
-- (`waitpid` non bloquant) et, dès que la ligne est complète, appelle le
-- rappel. `annuler!` tue le groupe du fils (SIGKILL) et le récolte : aucun
-- zombie, aucun calcul orphelin après la fermeture d'un plateau.
--
-- =========================================================================
-- Ligne d'échange
-- =========================================================================
--   « R » + littéral Lua du résultat {meilleur, wp, second_wp, terminale}
--   « E » + littéral Lua d'un message d'erreur (chaîne)
-- Le père relit le littéral avec `loadstring` : aucun format maison, et les
-- coups du journal passent sans ambiguïté (espaces compris).
--
-- =========================================================================
-- Replis
-- =========================================================================
-- 1. Aucun fork possible (plateforme sans ffi, ressource refusée) :
--    l'évaluation se fait EN MÉMOIRE dans le père, par tranches, exactement
--    comme avant ce module — l'analyse est dégradée, jamais perdue.
-- 2. Le fils échoue (évaluateur indisponible, délai dépassé) : le rappel
--    reçoit `nil` + un message. C'est le contrat « moteur muet » de
--    bg_analyse_fond (une seule nouvelle tentative) ; bg_analyse_ui s'en
--    sert pour interrompre proprement la session.
ForkEval = {}
ForkEval.__index = ForkEval

ffi = require "ffi"
C = ffi.C

import concat, remove from table
import format from string

-- Déclarations C : mêmes précautions que bg_uci (LuaJIT refuse la
-- redéclaration d'un symbole déjà déclaré par KOReader, d'où le pcall).
pcall ffi.cdef, [[
typedef long ssize_t;
int pipe(int[2]);
int fork(void);
int close(int);
int setpgid(int, int);
ssize_t read(int, void *, size_t);
ssize_t write(int, const void *, size_t);
int waitpid(int, int *, int);
int kill(int, int);
void _exit(int);
void usleep(unsigned int);
char *strerror(int);
int errno;
int poll(struct pollfd *, unsigned long, int);
]]
pcall ffi.cdef, [[struct pollfd { int fd; short events; short revents; };]]
-- Horloge monotone : déclarée à part, KOReader l'ayant souvent déjà fait
-- (base/ffi/posix_h.lua) — l'échec de ce bloc ne doit pas emporter les
-- symboles des blocs précédents.
pcall ffi.cdef, [[
typedef long time_t;
struct timespec { time_t tv_sec; long tv_nsec; };
int clock_gettime(int, struct timespec *);
]]

POLLIN = 0x001
WNOHANG = 1
SIGKILL = 9
CLOCK_MONOTONIC = 1
TAILLE_TAMPON = 4096

-- Secondes entre deux sondages du tube (même ordre de grandeur que le
-- sondage de bg_eval_uci).
INTERVALLE = 0.05
-- Borne par défaut du calcul d'UNE position dans le fils : très au-dessus de
-- ce que demandent les jeux du catalogue (la plus lente est la rithmomachie
-- à profondeur 2), uniquement là pour qu'un moteur qui s'emballe ne laisse
-- pas un processus occupé indéfiniment.
LIMITE_MS = 300000

erreurs = (quoi) ->
  "#{quoi}: #{ffi.string(ffi.C.strerror(ffi.C.errno))}"

dormir = (micros) -> pcall (-> C.usleep micros)

-- Journalisation facultative (présente seulement sous KOReader).
journal = (msg) ->
  ok, logger = pcall require, "logger"
  if ok and logger and logger.dbg
    logger.dbg "TRACE bg_eval_fork: #{msg}"

-- Horloge murale en millisecondes. On préfère `clock_gettime` (monotone,
-- milliseconde) : elle avance TOUJOURS — une horloge figée ferait tourner
-- `Ordonnanceur.executer` sans fin dans le fils. Replis : `ui/time` de
-- KOReader (monotone aussi, mais un double de test peut la figer), puis
-- `os.time`/`os.clock`.
horloge_reelle = nil
horloge_ffi = ->
  return nil if ffi.os == "Windows"
  return nil unless pcall (-> C.clock_gettime)
  tampon = ffi.new "struct timespec"
  return nil if C.clock_gettime(CLOCK_MONOTONIC, tampon) != 0
  ->
    C.clock_gettime CLOCK_MONOTONIC, tampon
    tonumber(tampon.tv_sec) * 1000 + tonumber(tampon.tv_nsec) / 1e6

resoudre_horloge = ->
  f = horloge_ffi!
  return f if f
  ok, time = pcall require, "ui/time"
  if ok and type(time) == "table" and time.now and time.to_ms
    return -> time.to_ms time.now!
  t0 = os.time!
  ->
    (os.time! - t0) * 1000 + (os.clock! % 1) * 1000

horloge = ->
  horloge_reelle or= resoudre_horloge!
  horloge_reelle!

-- =========================================================================
-- Encodage / décodage de la ligne d'échange
-- =========================================================================
-- Littéral Lua d'une valeur simple, sur UNE ligne (un `%q` de chaîne
-- contenant un saut de ligne est réécrit en `\n` : le tube est lu ligne par
-- ligne).
litteral = (v) ->
  t = type v
  if t == "string"
    esc = format "%q", v
    esc = esc\gsub "\\\n", "\\n"
    esc
  elseif t == "number"
    if v != v
      "0/0"
    elseif v == math.huge
      "1/0"
    elseif v == -math.huge
      "-1/0"
    else
      format "%.17g", v
  elseif t == "boolean"
    tostring v
  else
    "nil"

encoder = (r) ->
  "R" .. concat {
    "{meilleur = #{litteral r.meilleur}"
    "wp = #{litteral r.wp}"
    "second_wp = #{litteral r.second_wp}"
    "terminale = #{litteral r.terminale}}"
  }, ", "

charger_litteral = (texte) ->
  chargeur = loadstring or load
  return nil, "aucun chargeur Lua" unless chargeur
  f, err = chargeur "return #{texte}"
  return nil, tostring err unless f
  ok, v = pcall f
  return nil, tostring v unless ok
  v

-- Ligne -> resultat ; nil + message si c'est une erreur ou du bruit.
decoder = (ligne) ->
  return nil, "aucune réponse de l'analyse" unless type(ligne) == "string" and ligne != ""
  etiquette, charge = ligne\sub(1, 1), ligne\sub 2
  if etiquette == "E"
    msg = charger_litteral charge
    return nil, (type(msg) == "string" and msg) or "évaluation impossible"
  return nil, "réponse inconnue du processus d'analyse" unless etiquette == "R"
  r = charger_litteral charge
  return nil, "réponse illisible du processus d'analyse" unless type(r) == "table"
  r

-- =========================================================================
-- Ordonnanceur du fils
-- =========================================================================
-- Dans le fils il n'y a PAS de boucle UIManager ; les évaluateurs réels
-- avancent pourtant par `scheduleIn`. Cet ordonnanceur minimal exécute les
-- tâches dans l'ordre des échéances (en dormant entre deux) : le calcul se
-- déroule d'un trait, hors du processus de l'interface.
Ordonnanceur = {}
Ordonnanceur.__index = Ordonnanceur

Ordonnanceur.nouveau = (fn_horloge) ->
  setmetatable {taches: {}, horloge: fn_horloge or horloge}, Ordonnanceur

Ordonnanceur.scheduleIn = (delai, fn) =>
  @taches[#@taches + 1] = {echeance: (@horloge!) + (delai or 0), fn: fn}
  fn

Ordonnanceur.unschedule = (fn) =>
  i = 1
  while i <= #@taches
    if fn == nil or @taches[i].fn == fn
      remove @taches, i
    else
      i += 1
  nil

-- Tâche la plus proche, retirée de la file.
Ordonnanceur.suivante = =>
  return nil if #@taches == 0
  i_min = 1
  for i = 2, #@taches
    if @taches[i].echeance < @taches[i_min].echeance
      i_min = i
  remove @taches, i_min

-- Avance jusqu'à `fini!` (le rappel de l'évaluateur). Rend vrai si le rappel
-- est arrivé, sinon nil + la raison (délai dépassé, file vide, exception).
Ordonnanceur.executer = (fini, limite_ms) =>
  debut = @horloge!
  while not fini!
    if limite_ms and (@horloge! - debut) > limite_ms
      return nil, "délai d'analyse dépassé"
    tache = @suivante!
    return nil, "aucune évaluation planifiée" unless tache
    attente = tache.echeance - @horloge!
    dormir math.floor(attente * 1000) if attente > 1
    return nil, "évaluation interrompue par une exception" unless pcall tache.fn
  true

-- =========================================================================
-- Travail du fils
-- =========================================================================
-- Construit l'évaluateur réel avec l'ordonnanceur local, le fait avancer
-- jusqu'au rappel, le referme (moteur UCI compris : aucun processus
-- Stockfish ne survit au fils), puis rend la ligne à écrire. Aucune
-- exception ne sort.
ForkEval.travailler = (fabrique, demande, opts) ->
  opts or= {}
  ord = Ordonnanceur.nouveau opts.horloge
  ok_f, ev = pcall fabrique, ord
  unless ok_f and type(ev) == "table" and ev.evaluer
    msg = if ok_f then "évaluateur indisponible" else tostring ev
    return "E#{litteral msg}"
  fini, resultat = false, nil
  terminer = (r) ->
    resultat = r
    fini = true
  vermine = -> pcall (-> ev\fermer!)
  ok_e, rendu, err_e = pcall (-> ev\evaluer demande, terminer)
  unless ok_e
    vermine!
    return "E#{litteral tostring rendu}"
  if rendu == false or (rendu == nil and err_e != nil)
    vermine!
    return "E#{litteral tostring(err_e or "l'évaluateur n'a pas démarré")}"
  ok_ord, raison = ord\executer (-> fini), opts.limite_ms
  vermine!
  return "E#{litteral raison}" unless ok_ord
  if resultat == nil
    return "E#{litteral "aucune évaluation rendue"}"
  encoder resultat

-- =========================================================================
-- Fourches
-- =========================================================================
-- Le tube est lu LIGNE par LIGNE : toute réponse du fils se termine par un
-- saut de ligne, quelle que soit la fourche (ne pas l'oublier ici a déjà
-- coûté une analyse entière : le père voyait EOF sans jamais voir de ligne).
ligne_tube = (texte) -> texte .. "\n"

-- Fourche de référence : `ffi/util` de KOReader. Elle exécute les crochets
-- d'avant/après fork du backend SDL (arrêt des sous-systèmes qui pourraient
-- tenir un verrou de l'allocateur glibc au moment du fork : sans eux, un fils
-- qui alloue beaucoup — c'est notre cas — peut se figer). Le fils est placé
-- dans son propre groupe de processus, donc `kill(-pid)` l'emporte d'un bloc.
forker_ffiutil = ->
  ok, util = pcall require, "ffi/util"
  return nil unless ok and type(util) == "table"
  return nil unless type(util.runInSubProcess) == "function"
  return nil unless type(util.writeToFD) == "function"
  (enfant) ->
    travail = (pid_fils, fd_ecriture) ->
      ecrire = (texte) -> util.writeToFD fd_ecriture, (ligne_tube texte), true
      enfant ecrire
    ok_f, pid, fd = pcall util.runInSubProcess, travail, true
    return nil, "fork impossible" unless ok_f and pid
    pid, fd

-- Repli FFI direct (mêmes appels système que bg_uci) : utilisé quand
-- `ffi/util` n'est pas celui de KOReader (tests hors application) ou qu'il ne
-- fournit pas `runInSubProcess`.
ForkEval.forker_ffi = (enfant) ->
  tube = ffi.new "int[2]"
  return nil, erreurs "pipe" if C.pipe(tube) != 0
  pid = C.fork!
  if pid < 0
    C.close tube[0]
    C.close tube[1]
    return nil, erreurs "fork"
  if pid == 0
    -- FILS : ne JAMAIS revenir dans la boucle du père.
    C.close tube[0]
    pcall (-> C.setpgid 0, 0)
    ecrire = (texte) ->
      s = ligne_tube texte
      pos = 1
      while pos <= #s
        n = C.write tube[1], s\sub(pos), #s - pos + 1
        break if n <= 0
        pos += n
    pcall (-> enfant ecrire)
    C.close tube[1]
    C._exit 0
  C.close tube[1]
  pid, tube[0]

ffi_disponible = ->
  return false if ffi.os == "Windows"
  ok, f = pcall (-> C.fork)
  ok and f != nil

forker_retenu = nil
choisir_forker = ->
  f = forker_ffiutil!
  return f if f
  return ForkEval.forker_ffi if ffi_disponible!
  nil

-- =========================================================================
-- Objet
-- =========================================================================
-- Coutures de test : le codage de la ligne d'échange et son décodage sont
-- vérifiés directement, et `ForkEval.forker_ffiutil` permet de tester
-- l'adaptateur `ffi/util` sans KOReader (brancher un faux `ffi/util`).
ForkEval.litteral = litteral
ForkEval.encoder = encoder
ForkEval.decoder = decoder
ForkEval.forker_ffiutil = forker_ffiutil

ForkEval.nouveau = (opts={}) ->
  opts or= {}
  setmetatable {
    fabrique: opts.fabrique
    uim: opts.uimanager
    intervalle: opts.intervalle or INTERVALLE
    -- `false` = aucune borne ; nil = borne par défaut.
    limite_ms: if opts.limite_ms == nil then LIMITE_MS else opts.limite_ms
    forker: opts.forker
    horloge: opts.horloge
    -- Fils en cours : pid, tube de lecture, ce qui en a été lu, EOF, récolte.
    pid: nil
    fd: nil
    tampon: ""
    eof: false
    recolte: false
    rappel: nil
    tache: nil
    -- Évaluateur en mémoire (repli sans fork seulement).
    interne: nil
    ferme: false
  }, ForkEval

ForkEval.uim_reel = =>
  return @uim if @uim
  ok, u = pcall require, "ui/uimanager"
  -- Attention : en MoonScript, la DERNIÈRE instruction d'une fonction doit être
  -- une EXPRESSION pour être rendue. `@uim = …` seul ne renvoyait rien, et le
  -- module se croyait sans UIManager dès que l'appelant n'en injectait pas
  -- (cas de `AnalyseUi.lancer`, donc des boutons « Analyser »).
  u = (ok and u) or nil
  @uim = u
  u

ForkEval.forker_effectif = =>
  return @forker if @forker
  forker_retenu or= choisir_forker!
  forker_retenu

-- -- Évaluation ------------------------------------------------------------
ForkEval.evaluer = (demande, rappel) =>
  @annuler!
  @ferme = false
  u = @uim_reel!
  return nil, "UIManager indisponible : analyse impossible" unless u and u.scheduleIn
  forker = @forker_effectif!
  unless forker
    journal "aucun fork possible : évaluation en mémoire"
    return @evaluer_en_memoire demande, rappel
  @rappel = rappel
  @tampon = ""
  @eof = false
  @recolte = false
  fabrique = @fabrique
  options = {limite_ms: @limite_ms, horloge: @horloge}
  enfant = (ecrire) ->
    ecrire (ForkEval.travailler fabrique, demande, options)
  ok, pid, fd = pcall forker, enfant
  unless ok and pid and fd
    journal "fork refusé (#{tostring pid}) : évaluation en mémoire"
    @rappel = nil
    return @evaluer_en_memoire demande, rappel
  @pid = pid
  @fd = fd
  @programmer!
  true

-- Repli SANS fork : l'évaluateur réel est construit dans le processus courant
-- et avance par tranches dans l'UIManager, comme avant ce module.
ForkEval.evaluer_en_memoire = (demande, rappel) =>
  u = @uim_reel!
  ok, ev = pcall @fabrique, u
  unless ok and type(ev) == "table" and ev.evaluer
    return nil, "évaluateur indisponible"
  @interne = ev
  ok_e, rendu, err_e = pcall (-> ev\evaluer demande, rappel)
  unless ok_e
    @interne = nil
    return nil, tostring rendu
  if rendu == false or (rendu == nil and err_e != nil)
    @interne = nil
    return nil, tostring(err_e or "l'évaluateur n'a pas démarré")
  true

-- -- Sondage du fils -------------------------------------------------------
ForkEval.programmer = =>
  @deprogrammer!
  @tache = -> @sonder!
  u = @uim_reel!
  return (u\scheduleIn @intervalle, @tache) if u and u.scheduleIn
  @tache = nil
  nil

ForkEval.deprogrammer = =>
  if @tache and @uim and @uim.unschedule
    @uim\unschedule @tache
  @tache = nil
  true

ForkEval.sonder = =>
  @tache = nil
  return true if @ferme or @fd == nil
  @lire_tube!
  @recolter!
  if @recolte and (@ligne! or @eof)
    @terminer!
    return true
  @programmer!
  true

-- Lit tout ce qui est disponible SANS bloquer ; `eof` est posé quand le fils
-- a fermé son côté du tube.
ForkEval.lire_tube = =>
  return true unless @fd
  while true
    sonde = ffi.new "struct pollfd[1]"
    sonde[0].fd = @fd
    sonde[0].events = POLLIN
    sonde[0].revents = 0
    break if C.poll(sonde, 1, 0) <= 0
    break if sonde[0].revents == 0
    tampon = ffi.new "char[?]", TAILLE_TAMPON
    n = C.read @fd, tampon, TAILLE_TAMPON - 1
    if n <= 0
      @eof = true
      break
    @tampon ..= ffi.string tampon, n
  true

-- Première ligne complète reçue, ou nil.
ForkEval.ligne = => @tampon\match "^([^\n]*)\n"

-- Récolte le fils sans bloquer (aucun zombie).
ForkEval.recolter = =>
  return true if @recolte
  return true unless @pid
  etat = ffi.new "int[1]"
  reste = C.waitpid @pid, etat, WNOHANG
  if reste == @pid or reste == -1
    @recolte = true
    @pid = nil
  @recolte

ForkEval.fermer_tube = =>
  if @fd and @fd >= 0
    C.close @fd
  @fd = nil
  true

ForkEval.tuer = =>
  return true unless @pid
  pid = @pid
  @pid = nil
  C.kill(-pid, SIGKILL)
  C.kill(pid, SIGKILL)
  etat = ffi.new "int[1]"
  -- SIGKILL : l'attente est de l'ordre de la microseconde.
  C.waitpid pid, etat, 0
  @recolte = true
  true

-- Le fils a parlé (ou est mort) : on rend le résultat une seule fois.
ForkEval.terminer = =>
  ligne = @ligne!
  @fermer_tube!
  @pid = nil
  @tache = nil
  r = @rappel
  @rappel = nil
  return true unless r
  resultat, err = decoder ligne
  r resultat, err
  true

-- -- Abandon / fermeture ---------------------------------------------------
ForkEval.annuler = =>
  @deprogrammer!
  @rappel = nil
  @fermer_tube!
  @tuer!
  @tampon = ""
  @eof = false
  @recolte = false
  if @interne
    e = @interne
    @interne = nil
    pcall (-> e\annuler!) if e.annuler
  true

ForkEval.fermer = =>
  @annuler!
  @ferme = true
  true

ForkEval

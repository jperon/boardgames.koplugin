-- Client UCI pour Stockfish 11 (échecs).
-- Idée reprise (sans dépendance) de ../kochess.koplugin/uci.lua et utils.lua
-- : fork/exec/pipe/poll en FFI, lecture non bloquante pilotée par l'appelant.
-- Poignée de main `uci`/`isready` : docs/superpowers/specs/2026-10-10-moteurs-adversaires-design.md l.42-44.
-- Localisation du binaire : même spec l.38-41.
-- Cycle de vie (quit, waitpid, kill en dernier recours, aucun orphelin) : même spec l.48-50.

ffi = require "ffi"
C = ffi.C

import concat from table

-- Échelles de difficulté (normalisation du niveau, traduction Elo) : module pur,
-- sans aucune dépendance à KOReader.
bg_ouverture = require "bg_ouverture"

-- lfs : répertoire courant et mode de fichier. Dans KOReader le module est
-- libs/libkoreader-lfs ; en test hors KOReader, "lfs" système. On garde un
-- repli (répertoire courant inchangé, aucun mode) si l'un et l'autre manquent.
lfs = nil
for nom in *{"libs/libkoreader-lfs", "lfs"}
  ok, m = pcall require, nom
  if ok and m and m.currentdir
    lfs = m
    break

-- Journalisation facultative : présente seulement sous KOReader (l'émulateur
-- écrit les warnings dans son journal). Inerte dans les tests unitaires.
journal = (msg) ->
  ok, logger = pcall require, "logger"
  if ok and logger and logger.warn
    logger.warn "TRACE bg_uci: #{msg}"

-- Redéclarations possibles (KOReader déclare déjà certains de ces symboles) :
-- LuaJIT refuse la redéclaration de struct, d'où les pcall. `poll` est déclaré
-- avant `struct pollfd` : un pointeur vers un type incomplet est accepté, et
-- la définition complète est alors ajoutée par le second pcall.
pcall ffi.cdef, [[
typedef long ssize_t;
int pipe(int[2]);
int fork(void);
int execvp(const char *, char *const argv[]);
void _exit(int);
int close(int);
int dup2(int, int);
ssize_t read(int, void *, size_t);
ssize_t write(int, const void *, size_t);
int waitpid(int, int *, int);
int kill(int, int);
int access(const char *, int);
void usleep(unsigned int);
char *strerror(int);
int errno;
int poll(struct pollfd *, unsigned long, int);
]]
pcall ffi.cdef, [[struct pollfd { int fd; short events; short revents; };]]
-- Android : dlopen/dlsym et le nom de la machine pour choisir l'ABI du .so.
-- `struct utsname` est declaree a part : KOReader la declare deja peut-etre, et
-- LuaJIT refuse une redeclaration. Les deux blocs sont donc independants.
pcall ffi.cdef, [[struct utsname {
  char sysname[65]
  char nodename[65]
  char release[65]
  char version[65]
  char machine[65]
};]]
pcall ffi.cdef, [[
int uname(struct utsname *);
void *dlopen(const char *, int);
void *dlsym(void *, const char *);
]]

POLLIN = 0x001
RTLD_NOW = 2
WNOHANG = 1
SIGTERM = 15
SIGKILL = 9
X_OK = 1
TAILLE_TAMPON = 4096

erreurs = (quoi) ->
  "#{quoi}: #{ffi.string(ffi.C.strerror(ffi.C.errno))}"

dormir = (micros) ->
  pcall -> C.usleep micros

fichier_existe = (chemin) ->
  f = io.open chemin, "rb"
  if f
    f\close!
    true
  else
    false

-- Résout un chemin relatif par rapport au répertoire courant du processus en
-- chemin absolu. execvp n'exécute un chemin sans barre oblique que via le PATH
-- (jamais le répertoire courant) : passer un absolu lève l'ambiguïté.
chemin_absolu = (chemin) ->
  return chemin if chemin\sub(1, 1) == "/"
  base = (lfs and lfs.currentdir and lfs.currentdir!) or "."
  "#{base}/#{chemin}"

-- Exécutable et fichier régulier : mode "file" (exclut les répertoires) et
-- permission d'exécution (access X_OK). Un candidat non exécutable est sauté.
fichier_executable = (chemin) ->
  if lfs and lfs.attributes
    return false unless lfs.attributes(chemin, "mode") == "file"
  else
    return false unless fichier_existe chemin
  C.access(chemin_absolu(chemin), X_OK) == 0

-- Répertoire de uci.lua (les tests le chargent en "./uci.lua").
-- Sans "/" dans le chemin, require a résolu depuis le répertoire courant :
-- on prend donc "." comme répertoire du module.
source_module = (debug.getinfo 1, "S").source or ""
chemin_module = source_module\match "^@(.+)$"
repertoire_module = nil
if chemin_module
  repertoire_module = chemin_module\match "^(.*)/[^/]+$" or "."

-- La bibliotheque Android est un FICHIER, pas un executable : /sdcard est
-- monte en noexec et `access(X_OK)` y refuserait le .so que dlopen sait pourtant
-- charger. On ne verifie donc que le mode "file" et la presence.
fichier_bibliotheque = (chemin) ->
  if lfs and lfs.attributes
    return false unless lfs.attributes(chemin, "mode") == "file"
  fichier_existe chemin

Uci = {}

-- Present sous KOReader/Android ; absent dans les tests et sur les liseuses.
-- Surchargeable (Uci.est_android = -> ...) pour tester la selection d'ABI.
Uci.est_android = ->
  ok, android = pcall require, "android"
  ok and type(android) == "table" and android != false

-- Correspondance `uname -m` -> ABI Android (pure, testable sans appareil).
Uci.abi_depuis_machine = (machine) ->
  switch machine
    when "aarch64", "arm64" then "arm64-v8a"
    when "armv7l", "armv8l", "armv6l" then "armeabi-v7a"
    when "x86_64" then "x86_64"
    when "i686", "i386" then "x86"
    else nil

-- ABI Android : `android.abi` quand le frontend l'expose, sinon `uname -m`
-- (les versions recettes de KOReader ne publient pas toutes ce champ).
Uci.abi_android = ->
  ok, android = pcall require, "android"
  if ok and type(android) == "table" and type(android.abi) == "string" and android.abi != ""
    return android.abi
  return nil if ffi.os == "Windows"
  ok_u, u = pcall ffi.new, "struct utsname"
  if ok_u
    ok_u, r = pcall C.uname, u
    if ok_u and r == 0
      abi = Uci.abi_depuis_machine ffi.string(u.machine)
      return abi if abi
  -- Dernier repli : `ffi.arch` de LuaJIT, toujours present. Certaines versions
  -- de KOReader declarent deja `uname` ou `struct utsname` d'une facon qui rend
  -- l'appel FFI impossible ; l'ABI reste neanmoins determinable.
  Uci.abi_depuis_arch ffi.arch

Uci.abi_depuis_arch = (arch) ->
  switch arch
    when "arm64" then "arm64-v8a"
    when "arm" then "armeabi-v7a"
    when "x64" then "x86_64"
    when "x86" then "x86"
    else nil

-- Linux (Kobo, Kindle, PocketBook, Cervantes, reMarkable, bureau, AppImage) :
-- un executable statique musl par architecture, range sous
-- bin/linux-<arch>/stockfish. Les deux tables ci-dessous sont pures et
-- testables sans appareil ; elles ne dependent ni de l'UIManager ni du code
-- natif. `uname -m` est la source, `ffi.arch` le repli (KOReader declare
-- parfois deja uname/struct utsname d'une facon qui rend l'appel impossible).
Uci.arch_depuis_machine = (machine) ->
  switch machine
    when "x86_64", "amd64" then "x86_64"
    when "i386", "i486", "i586", "i686" then "i686"
    when "aarch64", "arm64" then "aarch64"
    when "armv7l", "armv8l" then "armv7"
    else nil

Uci.arch_depuis_ffi = (arch) ->
  switch arch
    when "x64" then "x86_64"
    when "x86" then "i686"
    when "arm64" then "aarch64"
    when "arm" then "armv7"
    else nil

-- Sur macOS, aucun binaire n'est construit ici (pas de chaine macOS sous
-- Linux/Nix) : on ne propose aucun candidat embarque et le plugin cherche
-- seulement un `stockfish` du PATH, comme avant. Surchargeable pour les tests.
Uci.est_linux = -> ffi.os == "Linux"

Uci.architecture_linux = ->
  return nil if Uci.est_android! or not Uci.est_linux!
  ok_u, u = pcall ffi.new, "struct utsname"
  if ok_u
    ok_u, r = pcall C.uname, u
    if ok_u and r == 0
      arch = Uci.arch_depuis_machine ffi.string(u.machine)
      return arch if arch
  Uci.arch_depuis_ffi ffi.arch

-- Emplacement de l'executable embarque, s'il existe pour cette architecture.
-- Sous Android, c'est la bibliotheque bin/android-<abi>/libstockfish.so qui
-- est utilisee : le .so est dispense du bit executable, pas l'inverse.
Uci.binaire_linux = ->
  return nil unless repertoire_module
  arch = Uci.architecture_linux!
  return nil unless arch
  chemin_absolu "#{repertoire_module}/bin/linux-#{arch}/stockfish"

-- Emplacement du .so installé a cote du plugin, sous bin/android-<abi>/.
Uci.bibliotheque_android = ->
  return nil unless Uci.est_android!
  abi = Uci.abi_android!
  return nil unless abi and repertoire_module
  chemin_absolu "#{repertoire_module}/bin/android-#{abi}/libstockfish.so"

-- /sdcard est monte en noexec et le seccomp d'Android interdit memfd_create
-- (syscall 319) dans une application : le chargeur ne peut donc pas mapper le
-- .so depuis le dossier du plugin. On le copie UNE fois dans le dossier prive
-- de l'application (`android.dir`, fourni par le frontend KOReader), ou
-- dlopen peut travailler. La copie est faite par le PERE, avant le fork : le
-- fils ne manipule plus que des descripteurs et du code natif.
Uci.bibliotheque_privee = (chemin) ->
  return nil unless Uci.est_android!
  ok, android = pcall require, "android"
  return nil unless ok and type(android) == "table" and type(android.dir) == "string"
  dest = "#{android.dir}/libstockfish.so"
  if lfs and lfs.attributes
    src_taille = lfs.attributes(chemin, "size")
    dst_taille = lfs.attributes(dest, "size")
    return dest if src_taille and src_taille == dst_taille
  entree = io.open chemin, "rb"
  return nil unless entree
  sortie = io.open dest, "wb"
  unless sortie
    entree\close!
    return nil
  while true
    bloc = entree\read 65536
    break unless bloc
    sortie\write bloc
  entree\close!
  sortie\close!
  dest

Uci.nouveau = (transport) ->
  u = {
    transport: transport
    uciok: false
    readyok: false
    bestmove: nil
    movetime: 1000
    skill: nil
    elo: nil
    arrete: false
    -- Nombre de variantes demandées au moteur (MultiPV, cf. `multipv`).
    nb_multipv: 1
    -- Dernière `info` connue pour chaque multipv : {cp = n} ou {mat = n},
    -- plus `pv` (liste de coups UCI depuis la racine). Vidé par `position` et
    -- par `chercher`/`chercher_profondeur` (chaque `go` commence une recherche).
    infos_courant: {}
    -- "mate" / "pat" quand le dernier `bestmove` était `(none)` ; nil sinon.
    fin_recherche: nil
    -- Nature de la DERNIÈRE ligne `info` de profondeur 0 (mate ou pat) : sert
    -- à distinguer un mat d'un pat, tous deux rendus par `bestmove (none)`.
    score_terminal: nil
    -- Dernière valeur de l'option UCI_Chess960 envoyée (nil : jamais envoyée).
    option_960: nil
  }
  setmetatable u, __index: Uci.methodes
  u

Uci.methodes = {
  -- Envoie `uci`, attend `uciok`, puis `isready` et `readyok` (spec l.44).
  -- Renvoie true, ou nil + message si le moteur ne répond pas en 5 s.
  demarrer: =>
    if not @uciok
      @transport\ecrire "uci"
      ok, err = @attendre "uciok"
      return nil, err if not ok
      @transport\ecrire "isready"
      ok, err = @attendre "readyok"
      return nil, err if not ok
      journal "moteur UCI démarré (uciok + readyok)"
    true

  -- Appelle `sonder!` jusqu'à ce que le champ `cle` soit posé.
  attendre: (cle, delai=5) =>
    debut = os.time!
    while not @[cle]
      @sonder!
      if os.time! - debut >= delai
        return nil, "#{cle} non reçu en #{delai} s"
      dormir 10000
    true

  -- Lit les lignes disponibles (sans bloquer) et renvoie le coup UCI du
  -- dernier `bestmove`, ou nil (aucun bestmove, ou `bestmove (none)`).
  -- Le coup est rendu une seule fois.
  sonder: =>
    for ligne in *@transport\lire!
      @analyser ligne
    if @bestmove != nil
      coup = @bestmove
      @bestmove = nil
      return nil if coup == "(none)"
      return coup
    nil

  -- Une ligne : uciok/readyok sont suivis, `info` est analysée, `bestmove`
  -- est mémorisé, tout le reste (id, option, lignes inconnues) est ignoré.
  analyser: (ligne) =>
    l = (ligne\match "^%s*(.-)%s*$") or ""
    if l == "uciok"
      @uciok = true
    elseif l == "readyok"
      @readyok = true
    elseif l\match "^info%s"
      @analyser_info l
    else
      coup = ligne\match "^bestmove%s+(%S+)"
      if coup
        @bestmove = coup
        -- `bestmove (none)` = position terminale : la dernière ligne `info`
        -- (profondeur 0) dit si c'est un mat (`score mate 0`) ou un pat
        -- (`score cp 0`). Sans cette ligne, on suppose le pat (jamais d'erreur).
        @fin_recherche = (coup == "(none)") and (@score_terminal or "pat") or nil
        @score_terminal = nil
        journal "bestmove #{coup}"
        journal "position finie : #{@fin_recherche}" if @fin_recherche

  -- Une ligne `info … [multipv M] score cp X | mate Y … pv …`. `M` absent = 1.
  -- Seule la DERNIÈRE ligne de chaque multipv est conservée ; un `mate`
  -- remplace un `cp` antérieur du même multipv (et réciproquement) : les deux
  -- ne sont jamais concomitants pour un même multipv à une même profondeur.
  analyser_info: (l) =>
    -- « info string … » (banner NNUE, message de sortie) : aucune notion de score.
    m = tonumber(l\match "multipv%s+(%d+)") or 1
    d = tonumber(l\match "^info%s+depth%s+(%d+)%s")
    cp = tonumber l\match "score%s+cp%s+(-?%d+)"
    mat = tonumber l\match "score%smate%s+(-?%d+)"
    info = @infos_courant[m] or {}
    @infos_courant[m] = info
    if cp
      info.cp = cp
      info.mat = nil
    if mat
      info.mat = mat
      info.cp = nil
    -- Profondeur 0 : le moteur ne cherche plus, il constate le résultat.
    if d == 0
      if mat == 0
        @score_terminal = "mate"
      elseif cp == 0
        @score_terminal = "pat"
    pv = l\match "%spv%s+(.*)$"
    if pv and pv != ""
      info.pv = [c for c in pv\gmatch "%S+"]
    true

  -- Dernière `info` connue pour chaque multipv : {[1] = {cp|mat, pv}, …}.
  infos: => @infos_courant

  -- "mate" / "pat" si la DERNIÈRE recherche s'est terminée sans coup, nil sinon.
  fin: => @fin_recherche

  -- n : nombre de variantes rendues par `go` (1 par défaut). Le moteur
  -- restitue alors n lignes `info … multipv k` par profondeur.
  multipv: (n) =>
    n = math.floor n
    n = 1 if n < 1
    n = 64 if n > 64
    @nb_multipv = n
    @transport\ecrire "setoption name MultiPV value #{n}"
    n

  -- Deux modes exclusifs, sur le MÊME processus moteur. `UCI_LimitStrength` est
  -- une option PERSISTANTE : quitter le mode Elo sans la remettre à false
  -- laisserait la limite de force active et le Skill Level serait ignoré par
  -- Stockfish. On lève donc la limite AVANT d'envoyer un Skill Level, et
  -- réciproquement on l'active avant un `UCI_Elo` (jamais les deux ensemble).
  --
  -- n <= 10 : Skill Level = ⌊(n-1)*20/9⌋ (0 à 20), movetime = 100*n ms.
  --
  -- n >= 1350 : difficulté en NIVEAU ELO du moteur (échelle des échecs). On
  -- limite alors la force (`UCI_LimitStrength true`) et on fixe l'Elo
  -- (`UCI_Elo`, spin 1350..2850 de Stockfish 11) ; le Skill Level, INCOMPATIBLE
  -- avec la limite de force, n'est pas envoyé et le champ `@skill` est remis à
  -- nil. movetime linéaire : 100 ms à 1350 Elo, 1000 ms à 2850.
  niveau: (n) =>
    echelle = bg_ouverture.Ouverture.echelle_elo
    -- Au-dessus du plus haut cran de l'échelle 1..10, le niveau est un ELO.
    -- Une valeur entre les deux échelles (11..1349) est bornée au minimum Elo.
    if tonumber(n) != nil and tonumber(n) > bg_ouverture.Ouverture.echelle_defaut.max
      elo = bg_ouverture.Ouverture.niveau_borne echelle, n
      @skill = nil
      @elo = elo
      @movetime = math.floor(100 + 900 * (elo - echelle.min) / (echelle.max - echelle.min))
      @transport\ecrire "setoption name UCI_LimitStrength value true"
      @transport\ecrire "setoption name UCI_Elo value #{elo}"
      elo
    else
      n = math.floor n
      n = 1 if n < 1
      n = 10 if n > 10
      skill = math.floor(((n - 1) * 20) / 9)
      @elo = nil
      @skill = skill
      @movetime = 100 * n
      -- La limite de force posée par un passage en mode Elo ne doit pas
      -- survivre au retour en Skill Level.
      @transport\ecrire "setoption name UCI_LimitStrength value false"
      @transport\ecrire "setoption name Skill Level value #{skill}"
      skill

  -- Option UCI_Chess960 de Stockfish 11, envoyée UNIQUEMENT quand sa valeur
  -- change (nil au départ : la première demande l'envoie). En Chess960 le
  -- moteur attend les roques « roi prend sa tour » et interprète la position
  -- de départ comme une position 960 ; en classique `false` rétablit le
  -- comportement normal. À appeler AVANT `position`.
  chess960: (actif) =>
    actif = actif and true or false
    return @option_960 if @option_960 == actif
    @option_960 = actif
    @transport\ecrire "setoption name UCI_Chess960 value #{actif and 'true' or 'false'}"
    actif

  -- coups_uci : liste de coups UCI ({e2e4, e7e5}) ou chaîne déjà écrite ;
  -- fen : position de départ optionnelle (nil, "" ou "startpos" = position initiale).
  position: (coups_uci, fen) =>
    commande = "position"
    if fen != nil and fen != "" and fen != "startpos"
      commande ..= " fen #{fen}"
    else
      commande ..= " startpos"
    -- `chaine` est déclarée ici : une première assignation dans une branche
    -- serait locale à cette branche et vaudrait nil à ce niveau.
    chaine = ""
    if type(coups_uci) == "table"
      chaine = concat coups_uci, " "
    elseif type(coups_uci) == "string"
      chaine = coups_uci
    elseif coups_uci != nil
      chaine = tostring coups_uci
    if chaine != ""
      commande ..= " moves #{chaine}"
    @transport\ecrire commande
    -- Nouvelle position : les `info` et l'issue de la recherche précédente
    -- (mat/pat) ne concernent plus rien.
    @infos_courant = {}
    @fin_recherche = nil
    @score_terminal = nil

  chercher: =>
    -- Écarte les réponses de la recherche précédente encore en attente :
    -- un `bestmove` non consommé ne doit pas être rendu pour cette recherche.
    @transport\lire!
    @bestmove = nil
    @infos_courant = {}
    @fin_recherche = nil
    @score_terminal = nil
    @transport\ecrire "go movetime #{@movetime}"

  -- `go depth d` (ou `go movetime @movetime` si d est absent). NE MODIFIE PAS
  -- `chercher`, qui reste la recherche de l'adversaire (`go movetime`) : les
  -- deux peuvent cohabiter sur le même client.
  chercher_profondeur: (d) =>
    @transport\lire!
    @bestmove = nil
    @infos_courant = {}
    @fin_recherche = nil
    @score_terminal = nil
    if d
      @transport\ecrire "go depth #{math.floor d}"
    else
      @transport\ecrire "go movetime #{@movetime}"

  -- quit puis fermeture du transport (spec l.48-50) ; sans effet répété.
  arreter: =>
    if not @arrete
      @arrete = true
      @transport\ecrire "quit"
      @transport\fermer!
    nil
}

-- Transport réel : processus enfant, tubes, lecture non bloquante par poll.
TransportProcessus = {}
TransportProcessus.__index = TransportProcessus

fermer_tubes = (a, b) ->
  C.close a[0]
  C.close a[1]
  C.close b[0]
  C.close b[1]

-- Android : meme client UCI, mais le fils ne fait PAS execve. Android 10+
-- interdit d'executer un fichier des donnees de l'application ; il autorise
-- dlopen. Le .so exporte `stockfish_uci_main(in_fd, out_fd)`, qui execute la
-- boucle UCI de Stockfish sur ces descripteurs. Le fils est persistant : un
-- seul fork et un seul dlopen pour toute la partie, exactement comme pour
-- l'executable sur les autres plateformes.
--
-- /sdcard est noexec et memfd_create est interdit par le seccomp de l'app :
-- le pere copie le .so dans le dossier prive de l'application avant le fork.
--
-- Apres le fork d'un processus Android (JVM + threads), l'enfant ne touche ni
-- au JNI ni a l'etat Lua : les chaines C sont allouees AVANT le fork ; il ne
-- reste que dlopen, dlsym, l'appel de la fonction C et _exit. Le pere garde les
-- tubes, les delais, le waitpid et la relocation eventuelle du client.
Uci.transport_bibliotheque = (chemin) ->
  chemin = chemin_absolu chemin
  chemin = Uci.bibliotheque_privee(chemin) or chemin
  nom_bib = ffi.new "char[?]", #chemin + 1
  ffi.copy nom_bib, chemin
  nom_symbole = ffi.new "char[?]", 20
  ffi.copy nom_symbole, "stockfish_uci_main"
  tube_in = ffi.new "int[2]"
  tube_out = ffi.new "int[2]"
  if C.pipe(tube_in) != 0
    return nil, erreurs "pipe entrant"
  if C.pipe(tube_out) != 0
    C.close tube_in[0]
    C.close tube_in[1]
    return nil, erreurs "pipe sortant"
  pid = C.fork!
  if pid < 0
    fermer_tubes tube_in, tube_out
    return nil, erreurs "fork"
  if pid == 0
    C.close tube_in[1]
    C.dup2 tube_in[0], 0
    C.close tube_in[0]
    C.close tube_out[0]
    C.dup2 tube_out[1], 1
    C.close tube_out[1]
    bib = C.dlopen nom_bib, RTLD_NOW
    C._exit 127 if bib == nil
    sym = C.dlsym bib, nom_symbole
    C._exit 127 if sym == nil
    fn = ffi.cast "int (*)(int, int)", sym
    code = fn 0, 1
    C._exit code == 0 and 0 or 1
  C.close tube_in[0]
  C.close tube_out[1]
  t = {
    pid: pid
    fd_ecrire: tube_in[1]
    fd_lire: tube_out[0]
    tampon: ""
    ferme: false
    eof: false
  }
  setmetatable t, __index: TransportProcessus
  t

Uci.transport_processus = (chemin, args={}) ->
  -- Sur Android, la bibliotheque du plugin est chargee par dlopen ; toute
  -- autre plateforme (et tout executable installe manuellement) garde la voie
  -- fork/exec historique, strictement inchangee.
  if Uci.est_android! and chemin\match "libstockfish%.so$"
    return Uci.transport_bibliotheque chemin
  -- Résolution AVANT fork : execvp doit recevoir un chemin absolu (un chemin
  -- relatif sans "/" n'est cherché que dans le PATH, jamais à côté).
  chemin = chemin_absolu chemin
  tube_in = ffi.new "int[2]"
  tube_out = ffi.new "int[2]"
  if C.pipe(tube_in) != 0
    return nil, erreurs "pipe entrant"
  if C.pipe(tube_out) != 0
    C.close tube_in[0]
    C.close tube_in[1]
    return nil, erreurs "pipe sortant"
  pid = C.fork!
  if pid < 0
    fermer_tubes tube_in, tube_out
    return nil, erreurs "fork"
  if pid == 0
    C.close tube_in[1]
    C.dup2 tube_in[0], 0
    C.close tube_in[0]
    C.close tube_out[0]
    C.dup2 tube_out[1], 1
    C.close tube_out[1]
    n_args = #args
    -- argv[0] doit être le nom du programme : sans cela, argc vaut 0 sur les
    -- anciens noyaux et le moteur UCI ne lit pas son entrée.
    argv = ffi.new "char *[?]", n_args + 2
    argv[0] = ffi.cast "char *", chemin
    for i = 1, n_args
      argv[i] = ffi.cast "char *", args[i]
    argv[n_args + 1] = nil
    C.execvp chemin, argv
    C._exit 127
  C.close tube_in[0]
  C.close tube_out[1]
  t = {
    pid: pid
    fd_ecrire: tube_in[1]
    fd_lire: tube_out[0]
    tampon: ""
    ferme: false
    eof: false
  }
  setmetatable t, __index: TransportProcessus
  t

TransportProcessus.ecrire = (ligne) =>
  return if @ferme
  s = ligne .. "\n"
  pos = 1
  longueur = #s
  while pos <= longueur
    n = C.write @fd_ecrire, s\sub(pos), longueur - pos + 1
    break if n <= 0
    pos += n

-- Renvoie les lignes complètes disponibles, {} sinon. Les lignes coupées
-- restent dans le tampon jusqu'à leur `\n`.
TransportProcessus.lire = =>
  lignes = {}
  return lignes if @ferme
  pollfds = ffi.new "struct pollfd[1]"
  pollfds[0].fd = @fd_lire
  pollfds[0].events = POLLIN
  pollfds[0].revents = 0
  while true
    if C.poll(pollfds, 1, 0) <= 0
      break
    if pollfds[0].revents == 0
      break
    tampon = ffi.new "char[?]", TAILLE_TAMPON
    n = C.read @fd_lire, tampon, TAILLE_TAMPON - 1
    if n <= 0
      @eof = true
      break
    @tampon ..= ffi.string(tampon, n)
    while true
      l, suite = @tampon\match "^(.-)\n(.*)$"
      break if not l
      lignes[#lignes + 1] = l
      @tampon = suite
  lignes

-- Vrai si le fils est PARTI (tube ferme ou deja reapé). Le sondage non bloquant
-- rend la main tout de suite : un moteur tue pendant une reflexion ne doit pas
-- garder l'interface bloquee jusqu'au delai maximum de sondages.
TransportProcessus.mort = =>
  return true if @pid == nil or @eof
  etat = ffi.new "int[1]"
  reste = C.waitpid @pid, etat, WNOHANG
  if reste == @pid or reste == -1
    @pid = nil
    return true
  false

TransportProcessus.fermer = =>
  if not @ferme
    @ferme = true
    if @fd_ecrire >= 0
      C.close @fd_ecrire
      @fd_ecrire = -1
    if @fd_lire >= 0
      C.close @fd_lire
      @fd_lire = -1
    if @pid and @pid > 0
      etat = ffi.new "int[1]"
      essais = 0
      reste = 0
      -- `quit` a été envoyé : on laisse au moteur ~100 ms, puis SIGTERM,
      -- ~200 ms de plus, puis SIGKILL et attente bloquante (spec l.48-50 :
      -- quit, waitpid, kill en dernier recours ; aucun processus orphelin).
      while reste == 0 and essais < 30
        if essais == 10
          C.kill @pid, SIGTERM
        dormir 10000
        reste = C.waitpid @pid, etat, WNOHANG
        essais += 1
      if reste == 0
        C.kill @pid, SIGKILL
        C.waitpid @pid, etat, 0
      @pid = nil
  nil

-- Ordre des candidats : d'abord le moteur embarque A COTE DU PLUGIN —
-- bin/android-<abi>/libstockfish.so sous Android, sinon
-- bin/linux-<arch>/stockfish sur toutes les autres plateformes — puis
-- resources/bin/stockfish (emplacement hérité de kochess.koplugin), stockfish
-- et koreader/stockfish (relatifs au répertoire de lancement : koreader.sh fait
-- `cd` dans le répertoire d'application `<racine>/koreader`), puis installation
-- manuelle <répertoire du plugin>/bin/stockfish. macOS n'a pas de binaire
-- construit ici : le plugin y cherche uniquement un `stockfish` du PATH.
-- Plus aucun candidat `nativeLibraryDir` : il supposait un APK specifique, qui
-- n'existe pas ici, et Android 10+ interdit de toute facon d'execver son
-- contenu. Le vieux .so de l'APK n'est donc jamais utilise.
Uci.candidats = ->
  candidats = {}
  lib = Uci.bibliotheque_android!
  candidats[#candidats + 1] = lib if lib
  exe = Uci.binaire_linux!
  candidats[#candidats + 1] = exe if exe
  candidats[#candidats + 1] = "resources/bin/stockfish"
  candidats[#candidats + 1] = "stockfish"
  candidats[#candidats + 1] = "koreader/stockfish"
  if repertoire_module
    candidats[#candidats + 1] = repertoire_module .. "/bin/stockfish"
  candidats

-- Retourne le premier candidat utilisable. La .so Android est dispensee du
-- bit executable (voir fichier_bibliotheque) ; les executables gardent la
-- regle historique : present, regulier et executable.
Uci.localiser_binaire = ->
  lib = Uci.bibliotheque_android!
  for c in *Uci.candidats!
    if c == lib
      return c if fichier_bibliotheque c
    else
      return c if fichier_executable c
  nil

-- Liste (pour l'interface) des emplacements où l'on cherche le binaire.
Uci.emplacements = ->
  Uci.candidats!

Uci

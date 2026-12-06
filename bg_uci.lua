local ffi = require("ffi")
local C = ffi.C
local concat
concat = table.concat
local bg_ouverture = require("bg_ouverture")
local lfs = nil
local _list_0 = {
  "libs/libkoreader-lfs",
  "lfs"
}
for _index_0 = 1, #_list_0 do
  local nom = _list_0[_index_0]
  local ok, m = pcall(require, nom)
  if ok and m and m.currentdir then
    lfs = m
    break
  end
end
local journal
journal = function(msg)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.warn then
    return logger.warn("TRACE bg_uci: " .. tostring(msg))
  end
end
pcall(ffi.cdef, [[typedef long ssize_t;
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
]])
pcall(ffi.cdef, [[struct pollfd { int fd; short events; short revents; };]])
pcall(ffi.cdef, [[struct utsname {
  char sysname[65]
  char nodename[65]
  char release[65]
  char version[65]
  char machine[65]
};]])
pcall(ffi.cdef, [[int uname(struct utsname *);
void *dlopen(const char *, int);
void *dlsym(void *, const char *);
]])
local POLLIN = 0x001
local RTLD_NOW = 2
local WNOHANG = 1
local SIGTERM = 15
local SIGKILL = 9
local X_OK = 1
local TAILLE_TAMPON = 4096
local erreurs
erreurs = function(quoi)
  return tostring(quoi) .. ": " .. tostring(ffi.string(ffi.C.strerror(ffi.C.errno)))
end
local dormir
dormir = function(micros)
  return pcall(function()
    return C.usleep(micros)
  end)
end
local fichier_existe
fichier_existe = function(chemin)
  local f = io.open(chemin, "rb")
  if f then
    f:close()
    return true
  else
    return false
  end
end
local chemin_absolu
chemin_absolu = function(chemin)
  if chemin:sub(1, 1) == "/" then
    return chemin
  end
  local base = (lfs and lfs.currentdir and lfs.currentdir()) or "."
  return tostring(base) .. "/" .. tostring(chemin)
end
local fichier_present
fichier_present = function(chemin, executable)
  if lfs and lfs.attributes then
    if not (lfs.attributes(chemin, "mode") == "file") then
      return false
    end
  end
  if not (fichier_existe(chemin)) then
    return false
  end
  if not (executable) then
    return true
  end
  return C.access(chemin_absolu(chemin), X_OK) == 0
end
local source_module = (debug.getinfo(1, "S")).source or ""
local chemin_module = source_module:match("^@(.+)$")
local repertoire_module = nil
if chemin_module then
  repertoire_module = chemin_module:match("^(.*)/[^/]+$" or ".")
end
local Uci = { }
local android_module
android_module = function()
  local ok, m = pcall(require, "android")
  if not (ok and type(m) == "table" and m ~= false) then
    return nil
  end
  return m
end
Uci.est_android = function()
  return android_module() ~= nil
end
Uci.est_linux = function()
  return ffi.os == "Linux"
end
Uci.abi_android = function()
  local android = android_module()
  if not (android) then
    return nil
  end
  if type(android.abi) == "string" and android.abi ~= "" then
    return android.abi
  end
  return nil
end
Uci.machine = function()
  if ffi.os == "Windows" then
    return nil
  end
  local ok, u = pcall(ffi.new, "struct utsname")
  if ok then
    local ok_u, r = pcall(C.uname, u)
    if ok_u and r == 0 then
      local m = ffi.string(u.machine)
      if m and m ~= "" then
        return m
      end
    end
  end
  return nil
end
Uci.cible_machine = {
  x86_64 = {
    linux = "x86_64",
    android = "x86_64"
  },
  amd64 = {
    linux = "x86_64",
    android = "x86_64"
  },
  aarch64 = {
    linux = "aarch64",
    android = "arm64-v8a"
  },
  arm64 = {
    linux = "aarch64",
    android = "arm64-v8a"
  },
  armv7l = {
    linux = "armv7",
    android = "armeabi-v7a"
  },
  armv8l = {
    linux = "armv7",
    android = "armeabi-v7a"
  },
  i386 = {
    linux = "i686",
    android = "x86"
  },
  i486 = {
    linux = "i686",
    android = "x86"
  },
  i586 = {
    linux = "i686",
    android = "x86"
  },
  i686 = {
    linux = "i686",
    android = "x86"
  }
}
Uci.cible_ffi = {
  x64 = {
    linux = "x86_64",
    android = "x86_64"
  },
  x86 = {
    linux = "i686",
    android = "x86"
  },
  arm64 = {
    linux = "aarch64",
    android = "arm64-v8a"
  },
  arm = {
    linux = "armv7",
    android = "armeabi-v7a"
  }
}
Uci.cible = function()
  local android = Uci.est_android()
  if not (android or Uci.est_linux()) then
    return nil
  end
  local machine = Uci.machine()
  local cible = machine and Uci.cible_machine[machine]
  cible = cible or Uci.cible_ffi[ffi.arch]
  local nom = android and (Uci.abi_android() or cible and cible.android) or cible and cible.linux
  if not (nom) then
    return nil
  end
  return {
    plateforme = android and "android" or "linux",
    nom = nom,
    chemin = android and "bin/android-" .. tostring(nom) .. "/libstockfish.so" or "bin/linux-" .. tostring(nom) .. "/stockfish",
    bibliotheque = android
  }
end
Uci.binaire_embarque = function()
  local cible = Uci.cible()
  if not (cible and repertoire_module) then
    return nil
  end
  return chemin_absolu(tostring(repertoire_module) .. "/" .. tostring(cible.chemin)), cible.bibliotheque
end
Uci.bibliotheque_privee = function(chemin)
  if not (Uci.est_android()) then
    return nil
  end
  local android = android_module()
  if not (android and type(android.dir) == "string") then
    return nil
  end
  local dest = tostring(android.dir) .. "/libstockfish.so"
  if lfs and lfs.attributes then
    local src_taille = lfs.attributes(chemin, "size")
    local dst_taille = lfs.attributes(dest, "size")
    if src_taille and src_taille == dst_taille then
      return dest
    end
  end
  local entree = io.open(chemin, "rb")
  if not (entree) then
    return nil
  end
  local sortie = io.open(dest, "wb")
  if not (sortie) then
    entree:close()
    return nil
  end
  while true do
    local bloc = entree:read(65536)
    if not (bloc) then
      break
    end
    sortie:write(bloc)
  end
  entree:close()
  sortie:close()
  return dest
end
Uci.nouveau = function(transport)
  local u = {
    transport = transport,
    uciok = false,
    readyok = false,
    bestmove = nil,
    movetime = 1000,
    skill = nil,
    elo = nil,
    arrete = false,
    nb_multipv = 1,
    infos_courant = { },
    fin_recherche = nil,
    score_terminal = nil,
    option_960 = nil
  }
  setmetatable(u, {
    __index = Uci.methodes
  })
  return u
end
Uci.methodes = {
  demarrer = function(self)
    if not self.uciok then
      self.transport:ecrire("uci")
      local ok, err = self:attendre("uciok")
      if not ok then
        return nil, err
      end
      self.transport:ecrire("isready")
      ok, err = self:attendre("readyok")
      if not ok then
        return nil, err
      end
      journal("moteur UCI démarré (uciok + readyok)")
    end
    return true
  end,
  attendre = function(self, cle, delai)
    if delai == nil then
      delai = 5
    end
    local debut = os.time()
    while not self[cle] do
      self:sonder()
      if os.time() - debut >= delai then
        return nil, tostring(cle) .. " non reçu en " .. tostring(delai) .. " s"
      end
      dormir(10000)
    end
    return true
  end,
  sonder = function(self)
    local _list_1 = self.transport:lire()
    for _index_0 = 1, #_list_1 do
      local ligne = _list_1[_index_0]
      self:analyser(ligne)
    end
    if self.bestmove ~= nil then
      local coup = self.bestmove
      self.bestmove = nil
      if coup == "(none)" then
        return nil
      end
      return coup
    end
    return nil
  end,
  analyser = function(self, ligne)
    local l = (ligne:match("^%s*(.-)%s*$")) or ""
    if l == "uciok" then
      self.uciok = true
    elseif l == "readyok" then
      self.readyok = true
    elseif l:match("^info%s") then
      return self:analyser_info(l)
    else
      local coup = ligne:match("^bestmove%s+(%S+)")
      if coup then
        self.bestmove = coup
        self.fin_recherche = (coup == "(none)") and (self.score_terminal or "pat") or nil
        self.score_terminal = nil
        journal("bestmove " .. tostring(coup))
        if self.fin_recherche then
          return journal("position finie : " .. tostring(self.fin_recherche))
        end
      end
    end
  end,
  analyser_info = function(self, l)
    local m = tonumber(l:match("multipv%s+(%d+)")) or 1
    local d = tonumber(l:match("^info%s+depth%s+(%d+)%s"))
    local cp = tonumber(l:match("score%s+cp%s+(-?%d+)"))
    local mat = tonumber(l:match("score%smate%s+(-?%d+)"))
    local info = self.infos_courant[m] or { }
    self.infos_courant[m] = info
    if cp then
      info.cp = cp
      info.mat = nil
    end
    if mat then
      info.mat = mat
      info.cp = nil
    end
    if d == 0 then
      if mat == 0 then
        self.score_terminal = "mate"
      elseif cp == 0 then
        self.score_terminal = "pat"
      end
    end
    local pv = l:match("%spv%s+(.*)$")
    if pv and pv ~= "" then
      do
        local _accum_0 = { }
        local _len_0 = 1
        for c in pv:gmatch("%S+") do
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
        info.pv = _accum_0
      end
    end
    return true
  end,
  infos = function(self)
    return self.infos_courant
  end,
  fin = function(self)
    return self.fin_recherche
  end,
  multipv = function(self, n)
    n = math.floor(n)
    if n < 1 then
      n = 1
    end
    if n > 64 then
      n = 64
    end
    self.nb_multipv = n
    self.transport:ecrire("setoption name MultiPV value " .. tostring(n))
    return n
  end,
  niveau = function(self, n)
    local echelle = bg_ouverture.Ouverture.echelle_elo
    if tonumber(n) ~= nil and tonumber(n) > bg_ouverture.Ouverture.echelle_defaut.max then
      local elo = bg_ouverture.Ouverture.niveau_borne(echelle, n)
      self.skill = nil
      self.elo = elo
      self.movetime = math.floor(100 + 900 * (elo - echelle.min) / (echelle.max - echelle.min))
      self.transport:ecrire("setoption name UCI_LimitStrength value true")
      self.transport:ecrire("setoption name UCI_Elo value " .. tostring(elo))
      return elo
    else
      n = math.floor(n)
      if n < 1 then
        n = 1
      end
      if n > 10 then
        n = 10
      end
      local skill = math.floor(((n - 1) * 20) / 9)
      self.elo = nil
      self.skill = skill
      self.movetime = 100 * n
      self.transport:ecrire("setoption name UCI_LimitStrength value false")
      self.transport:ecrire("setoption name Skill Level value " .. tostring(skill))
      return skill
    end
  end,
  chess960 = function(self, actif)
    actif = actif and true or false
    if self.option_960 == actif then
      return self.option_960
    end
    self.option_960 = actif
    self.transport:ecrire("setoption name UCI_Chess960 value " .. tostring(actif and 'true' or 'false'))
    return actif
  end,
  position = function(self, coups_uci, fen)
    local commande = "position"
    if fen ~= nil and fen ~= "" and fen ~= "startpos" then
      commande = commande .. " fen " .. tostring(fen)
    else
      commande = commande .. " startpos"
    end
    local chaine = ""
    if type(coups_uci) == "table" then
      chaine = concat(coups_uci, " ")
    elseif type(coups_uci) == "string" then
      chaine = coups_uci
    elseif coups_uci ~= nil then
      chaine = tostring(coups_uci)
    end
    if chaine ~= "" then
      commande = commande .. " moves " .. tostring(chaine)
    end
    self.transport:ecrire(commande)
    self.infos_courant = { }
    self.fin_recherche = nil
    self.score_terminal = nil
  end,
  preparer_go = function(self)
    self.transport:lire()
    self.bestmove = nil
    self.infos_courant = { }
    self.fin_recherche = nil
    self.score_terminal = nil
  end,
  chercher = function(self)
    self:preparer_go()
    return self.transport:ecrire("go movetime " .. tostring(self.movetime))
  end,
  chercher_profondeur = function(self, d)
    self:preparer_go()
    if d then
      return self.transport:ecrire("go depth " .. tostring(math.floor(d)))
    else
      return self.transport:ecrire("go movetime " .. tostring(self.movetime))
    end
  end,
  arreter = function(self)
    if not self.arrete then
      self.arrete = true
      self.transport:ecrire("quit")
      self.transport:fermer()
    end
    return nil
  end
}
local TransportProcessus = { }
TransportProcessus.__index = TransportProcessus
local fermer_tubes
fermer_tubes = function(a, b)
  C.close(a[0])
  C.close(a[1])
  C.close(b[0])
  return C.close(b[1])
end
Uci.action_fils = function(chemin, args)
  if args == nil then
    args = { }
  end
  chemin = chemin_absolu(chemin)
  if Uci.est_android() and chemin:match("libstockfish%.so$") then
    local prive = Uci.bibliotheque_privee(chemin) or chemin
    local nom_bib = ffi.new("char[?]", #prive + 1)
    ffi.copy(nom_bib, prive)
    local nom_symbole = ffi.new("char[?]", 20)
    ffi.copy(nom_symbole, "stockfish_uci_main")
    return function()
      local bib = C.dlopen(nom_bib, RTLD_NOW)
      if bib == nil then
        C._exit(127)
      end
      local sym = C.dlsym(bib, nom_symbole)
      if sym == nil then
        C._exit(127)
      end
      local fn = ffi.cast("int (*)(int, int)", sym)
      local code = fn(0, 1)
      return C._exit(code == 0 and 0 or 1)
    end
  else
    local n_args = #args
    local argv = ffi.new("char *[?]", n_args + 2)
    argv[0] = ffi.cast("char *", chemin)
    for i = 1, n_args do
      argv[i] = ffi.cast("char *", args[i])
    end
    argv[n_args + 1] = nil
    return function()
      return C.execvp(chemin, argv)
    end
  end
end
Uci.transport_processus = function(chemin, args)
  if args == nil then
    args = { }
  end
  local action = Uci.action_fils(chemin, args)
  local tube_in = ffi.new("int[2]")
  local tube_out = ffi.new("int[2]")
  if C.pipe(tube_in) ~= 0 then
    return nil, erreurs("pipe entrant")
  end
  if C.pipe(tube_out) ~= 0 then
    C.close(tube_in[0])
    C.close(tube_in[1])
    return nil, erreurs("pipe sortant")
  end
  local pid = C.fork()
  if pid < 0 then
    fermer_tubes(tube_in, tube_out)
    return nil, erreurs("fork")
  end
  if pid == 0 then
    C.close(tube_in[1])
    C.dup2(tube_in[0], 0)
    C.close(tube_in[0])
    C.close(tube_out[0])
    C.dup2(tube_out[1], 1)
    C.close(tube_out[1])
    action()
    C._exit(127)
  end
  C.close(tube_in[0])
  C.close(tube_out[1])
  local t = {
    pid = pid,
    fd_ecrire = tube_in[1],
    fd_lire = tube_out[0],
    tampon = "",
    ferme = false,
    eof = false
  }
  setmetatable(t, {
    __index = TransportProcessus
  })
  return t
end
TransportProcessus.ecrire = function(self, ligne)
  if self.ferme then
    return 
  end
  local s = ligne .. "\n"
  local pos = 1
  local longueur = #s
  while pos <= longueur do
    local n = C.write(self.fd_ecrire, s:sub(pos), longueur - pos + 1)
    if n <= 0 then
      break
    end
    pos = pos + n
  end
end
TransportProcessus.lire = function(self)
  local lignes = { }
  if self.ferme then
    return lignes
  end
  local pollfds = ffi.new("struct pollfd[1]")
  pollfds[0].fd = self.fd_lire
  pollfds[0].events = POLLIN
  pollfds[0].revents = 0
  while true do
    if C.poll(pollfds, 1, 0) <= 0 then
      break
    end
    if pollfds[0].revents == 0 then
      break
    end
    local tampon = ffi.new("char[?]", TAILLE_TAMPON)
    local n = C.read(self.fd_lire, tampon, TAILLE_TAMPON - 1)
    if n <= 0 then
      self.eof = true
      break
    end
    self.tampon = self.tampon .. ffi.string(tampon, n)
    while true do
      local l, suite = self.tampon:match("^(.-)\n(.*)$")
      if not l then
        break
      end
      lignes[#lignes + 1] = l
      self.tampon = suite
    end
  end
  return lignes
end
TransportProcessus.mort = function(self)
  if self.pid == nil or self.eof then
    return true
  end
  local etat = ffi.new("int[1]")
  local reste = C.waitpid(self.pid, etat, WNOHANG)
  if reste == self.pid or reste == -1 then
    self.pid = nil
    return true
  end
  return false
end
TransportProcessus.fermer = function(self)
  if not self.ferme then
    self.ferme = true
    if self.fd_ecrire >= 0 then
      C.close(self.fd_ecrire)
      self.fd_ecrire = -1
    end
    if self.fd_lire >= 0 then
      C.close(self.fd_lire)
      self.fd_lire = -1
    end
    if self.pid and self.pid > 0 then
      local etat = ffi.new("int[1]")
      local essais = 0
      local reste = 0
      while reste == 0 and essais < 30 do
        if essais == 10 then
          C.kill(self.pid, SIGTERM)
        end
        dormir(10000)
        reste = C.waitpid(self.pid, etat, WNOHANG)
        essais = essais + 1
      end
      if reste == 0 then
        C.kill(self.pid, SIGKILL)
        C.waitpid(self.pid, etat, 0)
      end
      self.pid = nil
    end
  end
  return nil
end
Uci.candidats = function()
  local liste = { }
  local embarque = Uci.binaire_embarque()
  if embarque then
    liste[#liste + 1] = embarque
  end
  liste[#liste + 1] = "stockfish"
  return liste
end
Uci.localiser_binaire = function()
  local embarque, bibliotheque = Uci.binaire_embarque()
  if embarque and fichier_present(embarque, not bibliotheque) then
    return embarque
  end
  if fichier_present("stockfish", true) then
    return "stockfish"
  end
  return nil
end
Uci.emplacements = function()
  return Uci.candidats()
end
return Uci

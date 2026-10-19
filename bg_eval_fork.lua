local ForkEval = { }
ForkEval.__index = ForkEval
local ffi = require("ffi")
local C = ffi.C
local concat, remove
do
  local _obj_0 = table
  concat, remove = _obj_0.concat, _obj_0.remove
end
local format
format = string.format
pcall(ffi.cdef, [[typedef long ssize_t;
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
]])
pcall(ffi.cdef, [[struct pollfd { int fd; short events; short revents; };]])
pcall(ffi.cdef, [[typedef long time_t;
struct timespec { time_t tv_sec; long tv_nsec; };
int clock_gettime(int, struct timespec *);
]])
local POLLIN = 0x001
local WNOHANG = 1
local SIGKILL = 9
local CLOCK_MONOTONIC = 1
local TAILLE_TAMPON = 4096
local INTERVALLE = 0.05
local LIMITE_MS = 300000
local erreurs
erreurs = function(quoi)
  return tostring(quoi) .. ": " .. tostring(ffi.string(ffi.C.strerror(ffi.C.errno)))
end
local dormir
dormir = function(micros)
  return pcall((function()
    return C.usleep(micros)
  end))
end
local journal
journal = function(msg)
  local ok, logger = pcall(require, "logger")
  if ok and logger and logger.dbg then
    return logger.dbg("TRACE bg_eval_fork: " .. tostring(msg))
  end
end
local horloge_reelle = nil
local horloge_ffi
horloge_ffi = function()
  if ffi.os == "Windows" then
    return nil
  end
  if not (pcall((function()
    return C.clock_gettime
  end))) then
    return nil
  end
  local tampon = ffi.new("struct timespec")
  if C.clock_gettime(CLOCK_MONOTONIC, tampon) ~= 0 then
    return nil
  end
  return function()
    C.clock_gettime(CLOCK_MONOTONIC, tampon)
    return tonumber(tampon.tv_sec) * 1000 + tonumber(tampon.tv_nsec) / 1e6
  end
end
local resoudre_horloge
resoudre_horloge = function()
  local f = horloge_ffi()
  if f then
    return f
  end
  local ok, time = pcall(require, "ui/time")
  if ok and type(time) == "table" and time.now and time.to_ms then
    return function()
      return time.to_ms(time.now())
    end
  end
  local t0 = os.time()
  return function()
    return (os.time() - t0) * 1000 + (os.clock() % 1) * 1000
  end
end
local horloge
horloge = function()
  horloge_reelle = horloge_reelle or resoudre_horloge()
  return horloge_reelle()
end
local litteral
litteral = function(v)
  local t = type(v)
  if t == "string" then
    local esc = format("%q", v)
    esc = esc:gsub("\\\n", "\\n")
    return esc
  elseif t == "number" then
    if v ~= v then
      return "0/0"
    elseif v == math.huge then
      return "1/0"
    elseif v == -math.huge then
      return "-1/0"
    else
      return format("%.17g", v)
    end
  elseif t == "boolean" then
    return tostring(v)
  else
    return "nil"
  end
end
local encoder
encoder = function(r)
  return "R" .. concat({
    "{meilleur = " .. tostring(litteral(r.meilleur)),
    "wp = " .. tostring(litteral(r.wp)),
    "second_wp = " .. tostring(litteral(r.second_wp)),
    "terminale = " .. tostring(litteral(r.terminale)) .. "}"
  }, ", ")
end
local charger_litteral
charger_litteral = function(texte)
  local chargeur = loadstring or load
  if not (chargeur) then
    return nil, "aucun chargeur Lua"
  end
  local f, err = chargeur("return " .. tostring(texte))
  if not (f) then
    return nil, tostring(err)
  end
  local ok, v = pcall(f)
  if not (ok) then
    return nil, tostring(v)
  end
  return v
end
local decoder
decoder = function(ligne)
  if not (type(ligne) == "string" and ligne ~= "") then
    return nil, "aucune réponse de l'analyse"
  end
  local etiquette, charge = ligne:sub(1, 1), ligne:sub(2)
  if etiquette == "E" then
    local msg = charger_litteral(charge)
    return nil, (type(msg) == "string" and msg) or "évaluation impossible"
  end
  if not (etiquette == "R") then
    return nil, "réponse inconnue du processus d'analyse"
  end
  local r = charger_litteral(charge)
  if not (type(r) == "table") then
    return nil, "réponse illisible du processus d'analyse"
  end
  return r
end
local Ordonnanceur = { }
Ordonnanceur.__index = Ordonnanceur
Ordonnanceur.nouveau = function(fn_horloge)
  return setmetatable({
    taches = { },
    horloge = fn_horloge or horloge
  }, Ordonnanceur)
end
Ordonnanceur.scheduleIn = function(self, delai, fn)
  self.taches[#self.taches + 1] = {
    echeance = (self:horloge()) + (delai or 0),
    fn = fn
  }
  return fn
end
Ordonnanceur.unschedule = function(self, fn)
  local i = 1
  while i <= #self.taches do
    if fn == nil or self.taches[i].fn == fn then
      remove(self.taches, i)
    else
      i = i + 1
    end
  end
  return nil
end
Ordonnanceur.suivante = function(self)
  if #self.taches == 0 then
    return nil
  end
  local i_min = 1
  for i = 2, #self.taches do
    if self.taches[i].echeance < self.taches[i_min].echeance then
      i_min = i
    end
  end
  return remove(self.taches, i_min)
end
Ordonnanceur.executer = function(self, fini, limite_ms)
  local debut = self:horloge()
  while not fini() do
    if limite_ms and (self:horloge() - debut) > limite_ms then
      return nil, "délai d'analyse dépassé"
    end
    local tache = self:suivante()
    if not (tache) then
      return nil, "aucune évaluation planifiée"
    end
    local attente = tache.echeance - self:horloge()
    if attente > 1 then
      dormir(math.floor(attente * 1000))
    end
    if not (pcall(tache.fn)) then
      return nil, "évaluation interrompue par une exception"
    end
  end
  return true
end
ForkEval.travailler = function(fabrique, demande, opts)
  opts = opts or { }
  local ord = Ordonnanceur.nouveau(opts.horloge)
  local ok_f, ev = pcall(fabrique, ord)
  if not (ok_f and type(ev) == "table" and ev.evaluer) then
    local msg
    if ok_f then
      msg = "évaluateur indisponible"
    else
      msg = tostring(ev)
    end
    return "E" .. tostring(litteral(msg))
  end
  local fini, resultat = false, nil
  local terminer
  terminer = function(r)
    resultat = r
    fini = true
  end
  local vermine
  vermine = function()
    return pcall((function()
      return ev:fermer()
    end))
  end
  local ok_e, rendu, err_e = pcall((function()
    return ev:evaluer(demande, terminer)
  end))
  if not (ok_e) then
    vermine()
    return "E" .. tostring(litteral(tostring(rendu)))
  end
  if rendu == false or (rendu == nil and err_e ~= nil) then
    vermine()
    return "E" .. tostring(litteral(tostring(err_e or "l'évaluateur n'a pas démarré")))
  end
  local ok_ord, raison = ord:executer((function()
    return fini
  end), opts.limite_ms)
  vermine()
  if not (ok_ord) then
    return "E" .. tostring(litteral(raison))
  end
  if resultat == nil then
    return "E" .. tostring(litteral("aucune évaluation rendue"))
  end
  return encoder(resultat)
end
local ligne_tube
ligne_tube = function(texte)
  return texte .. "\n"
end
local forker_ffiutil
forker_ffiutil = function()
  local ok, util = pcall(require, "ffi/util")
  if not (ok and type(util) == "table") then
    return nil
  end
  if not (type(util.runInSubProcess) == "function") then
    return nil
  end
  if not (type(util.writeToFD) == "function") then
    return nil
  end
  return function(enfant)
    local travail
    travail = function(pid_fils, fd_ecriture)
      local ecrire
      ecrire = function(texte)
        return util.writeToFD(fd_ecriture, (ligne_tube(texte)), true)
      end
      return enfant(ecrire)
    end
    local ok_f, pid, fd = pcall(util.runInSubProcess, travail, true)
    if not (ok_f and pid) then
      return nil, "fork impossible"
    end
    return pid, fd
  end
end
ForkEval.forker_ffi = function(enfant)
  local tube = ffi.new("int[2]")
  if C.pipe(tube) ~= 0 then
    return nil, erreurs("pipe")
  end
  local pid = C.fork()
  if pid < 0 then
    C.close(tube[0])
    C.close(tube[1])
    return nil, erreurs("fork")
  end
  if pid == 0 then
    C.close(tube[0])
    pcall((function()
      return C.setpgid(0, 0)
    end))
    local ecrire
    ecrire = function(texte)
      local s = ligne_tube(texte)
      local pos = 1
      while pos <= #s do
        local n = C.write(tube[1], s:sub(pos), #s - pos + 1)
        if n <= 0 then
          break
        end
        pos = pos + n
      end
    end
    pcall((function()
      return enfant(ecrire)
    end))
    C.close(tube[1])
    C._exit(0)
  end
  C.close(tube[1])
  return pid, tube[0]
end
local ffi_disponible
ffi_disponible = function()
  if ffi.os == "Windows" then
    return false
  end
  local ok, f = pcall((function()
    return C.fork
  end))
  return ok and f ~= nil
end
local forker_retenu = nil
local choisir_forker
choisir_forker = function()
  local f = forker_ffiutil()
  if f then
    return f
  end
  if ffi_disponible() then
    return ForkEval.forker_ffi
  end
  return nil
end
ForkEval.litteral = litteral
ForkEval.encoder = encoder
ForkEval.decoder = decoder
ForkEval.forker_ffiutil = forker_ffiutil
ForkEval.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  opts = opts or { }
  return setmetatable({
    fabrique = opts.fabrique,
    uim = opts.uimanager,
    intervalle = opts.intervalle or INTERVALLE,
    limite_ms = (function()
      if opts.limite_ms == nil then
        return LIMITE_MS
      else
        return opts.limite_ms
      end
    end)(),
    forker = opts.forker,
    horloge = opts.horloge,
    pid = nil,
    fd = nil,
    tampon = "",
    eof = false,
    recolte = false,
    rappel = nil,
    tache = nil,
    interne = nil,
    ferme = false
  }, ForkEval)
end
ForkEval.uim_reel = function(self)
  if self.uim then
    return self.uim
  end
  local ok, u = pcall(require, "ui/uimanager")
  u = (ok and u) or nil
  self.uim = u
  return u
end
ForkEval.forker_effectif = function(self)
  if self.forker then
    return self.forker
  end
  forker_retenu = forker_retenu or choisir_forker()
  return forker_retenu
end
ForkEval.evaluer = function(self, demande, rappel)
  self:annuler()
  self.ferme = false
  local u = self:uim_reel()
  if not (u and u.scheduleIn) then
    return nil, "UIManager indisponible : analyse impossible"
  end
  local forker = self:forker_effectif()
  if not (forker) then
    journal("aucun fork possible : évaluation en mémoire")
    return self:evaluer_en_memoire(demande, rappel)
  end
  self.rappel = rappel
  self.tampon = ""
  self.eof = false
  self.recolte = false
  local fabrique = self.fabrique
  local options = {
    limite_ms = self.limite_ms,
    horloge = self.horloge
  }
  local enfant
  enfant = function(ecrire)
    return ecrire((ForkEval.travailler(fabrique, demande, options)))
  end
  local ok, pid, fd = pcall(forker, enfant)
  if not (ok and pid and fd) then
    journal("fork refusé (" .. tostring(tostring(pid)) .. ") : évaluation en mémoire")
    self.rappel = nil
    return self:evaluer_en_memoire(demande, rappel)
  end
  self.pid = pid
  self.fd = fd
  self:programmer()
  return true
end
ForkEval.evaluer_en_memoire = function(self, demande, rappel)
  local u = self:uim_reel()
  local ok, ev = pcall(self.fabrique, u)
  if not (ok and type(ev) == "table" and ev.evaluer) then
    return nil, "évaluateur indisponible"
  end
  self.interne = ev
  local ok_e, rendu, err_e = pcall((function()
    return ev:evaluer(demande, rappel)
  end))
  if not (ok_e) then
    self.interne = nil
    return nil, tostring(rendu)
  end
  if rendu == false or (rendu == nil and err_e ~= nil) then
    self.interne = nil
    return nil, tostring(err_e or "l'évaluateur n'a pas démarré")
  end
  return true
end
ForkEval.programmer = function(self)
  self:deprogrammer()
  self.tache = function()
    return self:sonder()
  end
  local u = self:uim_reel()
  if u and u.scheduleIn then
    return (u:scheduleIn(self.intervalle, self.tache))
  end
  self.tache = nil
  return nil
end
ForkEval.deprogrammer = function(self)
  if self.tache and self.uim and self.uim.unschedule then
    self.uim:unschedule(self.tache)
  end
  self.tache = nil
  return true
end
ForkEval.sonder = function(self)
  self.tache = nil
  if self.ferme or self.fd == nil then
    return true
  end
  self:lire_tube()
  self:recolter()
  if self.recolte and (self:ligne() or self.eof) then
    self:terminer()
    return true
  end
  self:programmer()
  return true
end
ForkEval.lire_tube = function(self)
  if not (self.fd) then
    return true
  end
  while true do
    local sonde = ffi.new("struct pollfd[1]")
    sonde[0].fd = self.fd
    sonde[0].events = POLLIN
    sonde[0].revents = 0
    if C.poll(sonde, 1, 0) <= 0 then
      break
    end
    if sonde[0].revents == 0 then
      break
    end
    local tampon = ffi.new("char[?]", TAILLE_TAMPON)
    local n = C.read(self.fd, tampon, TAILLE_TAMPON - 1)
    if n <= 0 then
      self.eof = true
      break
    end
    self.tampon = self.tampon .. ffi.string(tampon, n)
  end
  return true
end
ForkEval.ligne = function(self)
  return self.tampon:match("^([^\n]*)\n")
end
ForkEval.recolter = function(self)
  if self.recolte then
    return true
  end
  if not (self.pid) then
    return true
  end
  local etat = ffi.new("int[1]")
  local reste = C.waitpid(self.pid, etat, WNOHANG)
  if reste == self.pid or reste == -1 then
    self.recolte = true
    self.pid = nil
  end
  return self.recolte
end
ForkEval.fermer_tube = function(self)
  if self.fd and self.fd >= 0 then
    C.close(self.fd)
  end
  self.fd = nil
  return true
end
ForkEval.tuer = function(self)
  if not (self.pid) then
    return true
  end
  local pid = self.pid
  self.pid = nil
  C.kill(-pid, SIGKILL)
  C.kill(pid, SIGKILL)
  local etat = ffi.new("int[1]")
  C.waitpid(pid, etat, 0)
  self.recolte = true
  return true
end
ForkEval.terminer = function(self)
  local ligne = self:ligne()
  self:fermer_tube()
  self.pid = nil
  self.tache = nil
  local r = self.rappel
  self.rappel = nil
  if not (r) then
    return true
  end
  local resultat, err = decoder(ligne)
  r(resultat, err)
  return true
end
ForkEval.annuler = function(self)
  self:deprogrammer()
  self.rappel = nil
  self:fermer_tube()
  self:tuer()
  self.tampon = ""
  self.eof = false
  self.recolte = false
  if self.interne then
    local e = self.interne
    self.interne = nil
    if e.annuler then
      pcall((function()
        return e:annuler()
      end))
    end
  end
  return true
end
ForkEval.fermer = function(self)
  self:annuler()
  self.ferme = true
  return true
end
return ForkEval

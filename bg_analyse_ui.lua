local concat
concat = table.concat
local Analyse = require("bg_analyse")
local Archive = require("bg_archive")
local AnalyseUi = { }
AnalyseUi.suffixe_cache = ".analyse"
AnalyseUi.suffixe_signature = ".sig"
AnalyseUi.entete_signature = "bg-analyse-sig 1"
AnalyseUi.pas_titre_ms = 500
AnalyseUi.chemin_cache = function(partie)
  local chemin = partie and partie.chemin
  if chemin and #tostring(chemin) > 0 then
    return tostring(chemin) .. tostring(AnalyseUi.suffixe_cache)
  else
    return tostring(Archive.dossier((partie and partie.jeu) or "inconnu")) .. "/en_cours" .. tostring(AnalyseUi.suffixe_cache)
  end
end
AnalyseUi.chemin_signature = function(partie)
  return tostring(AnalyseUi.chemin_cache(partie)) .. tostring(AnalyseUi.suffixe_signature)
end
AnalyseUi.signature = function(coups)
  local liste = coups or { }
  local texte = concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #liste do
      local c = liste[_index_0]
      _accum_0[_len_0] = tostring(c)
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), "|")
  local h = 0
  for i = 1, #texte do
    h = (h * 31 + texte:byte(i)) % 2147483647
  end
  return tostring(AnalyseUi.entete_signature) .. " " .. tostring(#liste) .. " " .. tostring(h)
end
local lire_fichier
lire_fichier = function(chemin)
  local f = io.open(chemin, "r")
  if not (f) then
    return nil
  end
  local texte = f:read("*a")
  f:close()
  return texte
end
local ecrire_fichier
ecrire_fichier = function(chemin, texte)
  local dossier = chemin:match("^(.*)/[^/]*$")
  if dossier and #dossier > 0 then
    os.execute("mkdir -p \"" .. tostring(dossier) .. "\"")
  end
  local f, err = io.open(chemin, "w")
  if not (f) then
    return nil, tostring(err or "écriture impossible")
  end
  f:write(texte)
  f:close()
  return true
end
AnalyseUi.cache_lire = function(partie, coups)
  local texte = lire_fichier(AnalyseUi.chemin_cache(partie))
  if not (texte and #texte > 0) then
    return nil, "aucun cache"
  end
  local resultat = Analyse.parser(texte)
  if not (resultat) then
    return nil, "cache illisible"
  end
  local trouvee = lire_fichier(AnalyseUi.chemin_signature(partie))
  if not (trouvee) then
    return nil, "signature absente"
  end
  trouvee = trouvee:gsub("%s+$", "")
  if trouvee ~= AnalyseUi.signature(coups) then
    return nil, "journal modifié"
  end
  return resultat
end
AnalyseUi.cache_ecrire = function(partie, coups, resultat)
  local chemin = AnalyseUi.chemin_cache(partie)
  local ok, err = ecrire_fichier(chemin, Analyse.serialiser(resultat))
  if not (ok) then
    return nil, err
  end
  ecrire_fichier((AnalyseUi.chemin_signature(partie)), AnalyseUi.signature(coups))
  return chemin
end
local points_de
points_de = function(annotations)
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = (annotations or { })
  for _index_0 = 1, #_list_0 do
    local a = _list_0[_index_0]
    _accum_0[_len_0] = {
      k = a.k + 1,
      classe = a.classe
    }
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local memes_coups
memes_coups = function(a, b)
  if not (a and b) then
    return false
  end
  if not (#a == #b) then
    return false
  end
  for i = 1, #a do
    if not (a[i] == b[i]) then
      return false
    end
  end
  return true
end
local fond_a_materiel
fond_a_materiel = function(pre)
  if not (pre) then
    return false
  end
  for _, m in pairs(pre.materiaux or { }) do
    if m ~= nil then
      return true
    end
  end
  return false
end
AnalyseUi.evals_fond = function(base, def, coups)
  local fond = base and base.fond
  if not (fond and fond.evals_pour) then
    return nil
  end
  local ok_j, journal = pcall((function()
    return def.coups()
  end))
  if not (ok_j and type(journal) == "table") then
    return nil
  end
  if not (memes_coups(coups, journal)) then
    return nil
  end
  local ok_f, pre = pcall((function()
    return fond:evals_pour(coups)
  end))
  return (ok_f and pre) or nil
end
AnalyseUi.fabrique_directe = function(base, opts, uimanager)
  opts = opts or { }
  local def = (base and base.def) or { }
  if type(def.evaluateur_analyse) == "function" then
    local ok_g, ev_g = pcall(def.evaluateur_analyse, {
      uimanager = uimanager,
      def = def,
      base = base,
      opts = opts
    })
    if ok_g and ev_g then
      return ev_g
    end
    return nil, "évaluateur du jeu indisponible"
  end
  if def.nom == "chess" then
    local Uci = require("bg_uci")
    if not (Uci.localiser_binaire()) then
      return nil, "Stockfish introuvable"
    end
    local EvalUci = require("bg_eval_uci")
    return EvalUci.nouveau({
      uimanager = uimanager
    })
  else
    local EvalSearch = require("bg_eval_search")
    return EvalSearch.nouveau({
      uimanager = uimanager,
      echelle = def.echelle_analyse,
      coup_vers_brut = def.coup_vers_brut,
      profondeur = def.profondeur_analyse or 4
    })
  end
end
AnalyseUi.creer_evaluateur = function(base, opts)
  opts = opts or { }
  local def = (base and base.def) or { }
  local injecte = opts.evaluateur
  if injecte ~= nil then
    if type(injecte) ~= "function" then
      return injecte
    end
    local ok, ev = pcall(injecte, base, opts)
    if ok and ev then
      return ev
    end
    return nil, "évaluateur indisponible"
  end
  if def.nom == "chess" and type(def.evaluateur_analyse) ~= "function" then
    local Uci = require("bg_uci")
    if not (Uci.localiser_binaire()) then
      return nil, "Stockfish introuvable"
    end
  end
  local fabrique
  fabrique = function(uimanager)
    return AnalyseUi.fabrique_directe(base, opts, uimanager)
  end
  if opts.deporte == false then
    local ev, err = fabrique(opts.uimanager)
    if ev then
      return ev
    end
    return nil, err
  end
  local ForkEval = require("bg_eval_fork")
  return ForkEval.nouveau({
    fabrique = fabrique,
    uimanager = opts.uimanager,
    limite_ms = opts.limite_ms
  })
end
local resoudre_uim
resoudre_uim = function(opts)
  if opts and opts.uimanager then
    return opts.uimanager
  end
  local ok, u = pcall(require, "ui/uimanager")
  return (ok and u) or nil
end
local Session = { }
Session.__index = Session
local trait_par_defaut
trait_par_defaut = function(k)
  if k % 2 == 0 then
    return 1
  else
    return 2
  end
end
Session.nouveau = function(champs)
  local partie = champs.partie or { }
  local materiaux
  if champs.avec_materiel then
    materiaux = { }
  else
    materiaux = nil
  end
  local s = {
    base = champs.base,
    def = champs.def,
    partie = partie,
    coups = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = (partie.coups or { })
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    opts = champs.opts or { },
    evaluateur = champs.evaluateur,
    uim = champs.uim,
    snap = champs.snap,
    en_cache = champs.en_cache or false,
    pre = champs.pre or nil,
    n = #(partie.coups or { }),
    k = 0,
    evals = { },
    traits = { },
    materiaux = materiaux,
    casse_materiel = false,
    tache = nil,
    dialog = nil,
    titre_affiche = nil,
    titre_ms = nil,
    fn_horloge = nil,
    fini = false,
    annule = false,
    restaure = false,
    erreur = nil,
    resultat = nil
  }
  setmetatable(s, Session)
  return s
end
Session.planifier = function(self)
  self:deprogrammer()
  self.tache = function()
    return self:etape()
  end
  if self.uim then
    self.uim:scheduleIn(0, self.tache)
  end
  return true
end
Session.deprogrammer = function(self)
  if self.tache and self.uim and self.uim.unschedule then
    self.uim:unschedule(self.tache)
  end
  self.tache = nil
  return true
end
Session.afficher_progression = function(self)
  local session = self
  local titre = "Analyse… " .. tostring(self.k) .. " / " .. tostring(self.n)
  if self.dialog then
    if self.titre_affiche ~= titre and self:titre_doit_rafraichir() then
      self:maj_titre(titre)
    end
  else
    local ok, ButtonDialog = pcall(require, "ui/widget/buttondialog")
    if ok and ButtonDialog then
      self.dialog = ButtonDialog:new({
        title = titre,
        modal = true,
        buttons = {
          {
            {
              text = "Annuler",
              callback = function()
                return session:annuler()
              end
            }
          }
        }
      })
      if self.uim and self.uim.show then
        self.uim:show(self.dialog)
      end
      self.titre_affiche = titre
      self.titre_ms = self:maintenant()
    end
  end
  if self.opts.progression then
    pcall(self.opts.progression, self.k, self.n)
  end
  return true
end
Session.maintenant = function(self)
  if self.fn_horloge then
    return (self.fn_horloge)()
  end
  local injecte = self.opts and self.opts.horloge
  if injecte then
    self.fn_horloge = injecte
  else
    local ok, time = pcall(require, "ui/time")
    if ok and time and time.now and time.to_ms then
      self.fn_horloge = function()
        return time.to_ms(time.now())
      end
    else
      self.fn_horloge = function()
        return os.time() * 1000 + (os.clock() % 1) * 1000
      end
    end
  end
  return (self.fn_horloge)()
end
Session.titre_doit_rafraichir = function(self)
  return self.titre_ms == nil or (self:maintenant() - self.titre_ms) >= AnalyseUi.pas_titre_ms
end
Session.maj_titre = function(self, titre)
  local d = self.dialog
  if not (d and d.setTitle) then
    return true
  end
  if pcall(function()
    return d:setTitle(titre)
  end) then
    self.titre_affiche = titre
    self.titre_ms = self:maintenant()
  end
  return true
end
Session.fermer_progression = function(self)
  if self.dialog and self.uim and self.uim.close then
    self.uim:close(self.dialog)
  end
  self.dialog = nil
  self.titre_affiche = nil
  self.titre_ms = nil
  return true
end
Session.demarrer = function(self)
  self:planifier()
  return true
end
Session.servir_fond = function(self, debut, fin)
  if not (self.pre) then
    return true
  end
  local i = debut or 1
  fin = fin or (self.n + 1)
  while i <= fin do
    local ev = self.pre.evals[i]
    if not (ev) then
      break
    end
    self.evals[i] = ev
    self.traits[i] = self.pre.traits[i]
    if self.materiaux then
      self.materiaux[i] = self.pre.materiaux[i]
    end
    i = i + 1
  end
  return true
end
Session.etape = function(self)
  self.tache = nil
  if self.fini or self.annule then
    return true
  end
  if self.k > self.n then
    self:terminer()
    return true
  end
  if self.pre and self.pre.evals[self.k + 1] ~= nil then
    self:servir_fond(self.k + 1, self.k + 1)
    self.k = self.k + 1
    self:planifier()
    return true
  end
  if not (self.def.rejouer) then
    self:abandonner("Analyse interrompue : rejeu coup par coup indisponible pour ce jeu")
    return false
  end
  local prefixe
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i, c in ipairs(self.coups) do
      if i <= self.k then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    prefixe = _accum_0
  end
  local ok, rejoue = pcall((function()
    return self.def.rejouer(prefixe, self.partie.config)
  end))
  if not (ok) then
    self:abandonner("Analyse interrompue : rejeu impossible (" .. tostring(tostring(rejoue)) .. ")")
    return false
  end
  if rejoue == false then
    local coup
    if self.k > 0 then
      coup = self.coups[self.k]
    else
      coup = nil
    end
    self:abandonner("Analyse interrompue : coup n°" .. tostring(self.k) .. " illégal (" .. tostring(tostring(coup)) .. ")")
    return false
  end
  self:capturer_etat()
  self:afficher_progression()
  local position
  if self.def.position_ia then
    position = self.def.position_ia()
  else
    position = nil
  end
  local demande = {
    k = self.k,
    coups_uci = prefixe,
    position = position
  }
  local session = self
  local repondre
  repondre = function(r, err)
    local ok_r, err_r = pcall((function()
      return session:recevoir(r, err)
    end))
    if not (ok_r) then
      return session:abandonner("Analyse interrompue : " .. tostring(tostring(err_r)))
    end
  end
  local ok_e, rendu, err_e = pcall((function()
    return self.evaluateur:evaluer(demande, repondre)
  end))
  if not (ok_e) then
    self:abandonner("Analyse interrompue : " .. tostring(tostring(rendu)))
    return false
  end
  if rendu == false or (rendu == nil and err_e ~= nil) then
    self:abandonner("Évaluation impossible : " .. tostring(err_e or "l'évaluateur n'a pas démarré"))
    return false
  end
  return true
end
Session.capturer_etat = function(self)
  if self.def.joueur_au_trait then
    self.traits[self.k + 1] = self.def.joueur_au_trait()
  else
    self.traits[self.k + 1] = trait_par_defaut(self.k)
  end
  if self.def.materiel and self.materiaux and not self.casse_materiel then
    local ok1, v1 = pcall((function()
      return self.def.materiel(self.k, 1)
    end))
    local ok2, v2 = pcall((function()
      return self.def.materiel(self.k, 2)
    end))
    if ok1 and ok2 then
      self.materiaux[self.k + 1] = {
        v1,
        v2
      }
    else
      self.casse_materiel = true
      self.materiaux = nil
    end
  end
  return true
end
Session.recevoir = function(self, resultat, err)
  if self.fini or self.annule then
    return true
  end
  if not (resultat) then
    self:abandonner("Analyse interrompue : " .. tostring(tostring(err or "aucune évaluation rendue")))
    return false
  end
  self.evals[self.k + 1] = resultat
  self.k = self.k + 1
  self:planifier()
  return true
end
Session.terminer = function(self)
  self.fini = true
  self:deprogrammer()
  self:fermer_evaluateur()
  if not (self.resultat) then
    self:classer()
  end
  if not (self.en_cache) then
    pcall((function()
      return AnalyseUi.cache_ecrire(self.partie, self.coups, self.resultat)
    end))
  end
  self:fermer_progression()
  self:restaurer()
  self:notifier(self.resultat, nil)
  self:ouvrir_visionneuse()
  return true
end
Session.classer = function(self)
  local traits = self.traits
  local trait
  trait = function(k)
    return traits[k + 1] or trait_par_defaut(k)
  end
  local materiel = nil
  if self.materiaux then
    local captures = self.materiaux
    materiel = function(k, joueur)
      return (captures[k + 1] or { })[joueur] or 0
    end
  end
  local annotations = Analyse.classer(self.evals, self.coups, {
    trait = trait,
    materiel = materiel
  })
  self.resultat = {
    annotations = annotations,
    domination = Analyse.domination(self.evals, trait),
    points = points_de(annotations)
  }
  return true
end
Session.abandonner = function(self, message)
  if self.fini then
    return true
  end
  self.fini = true
  self.erreur = message
  self:deprogrammer()
  self:fermer_evaluateur()
  self:fermer_progression()
  self:restaurer()
  self:notifier(nil, message)
  return true
end
Session.annuler = function(self)
  if self.fini then
    return true
  end
  self.annule = true
  self.fini = true
  self:deprogrammer()
  self:fermer_evaluateur()
  self:fermer_progression()
  self:restaurer()
  self:notifier(nil, nil)
  return true
end
Session.fermer_evaluateur = function(self)
  local e = self.evaluateur
  if not (e) then
    return true
  end
  if e.annuler then
    pcall((function()
      return e:annuler()
    end))
  end
  if e.fermer then
    pcall((function()
      return e:fermer()
    end))
  end
  self.evaluateur = nil
  return true
end
Session.restaurer = function(self)
  if self.restaure then
    return true
  end
  self.restaure = true
  if self.snap and self.def.importer then
    pcall((function()
      return self.def.importer(self.snap)
    end))
  end
  return true
end
Session.notifier = function(self, resultat, erreur)
  local f = self.opts.fin
  if not (f) then
    return true
  end
  pcall(f, resultat, erreur)
  return true
end
Session.ouvrir_visionneuse = function(self)
  local ok, Visionneuse = pcall(require, "bg_visionneuse")
  if not (ok and Visionneuse and Visionneuse.ouvrir) then
    return false
  end
  local analyse = nil
  if self.resultat then
    analyse = {
      annotations = self.resultat.annotations,
      domination = self.resultat.domination
    }
  end
  pcall((function()
    return Visionneuse.ouvrir(self.base, self.partie, {
      analyse = analyse
    })
  end))
  return true
end
AnalyseUi.lancer = function(base, partie, opts)
  opts = opts or { }
  local def = (base and base.def) or { }
  partie = partie or { }
  local coups = partie.coups or { }
  local n = #coups
  local snap = nil
  if def.exporter then
    local ok, s = pcall((function()
      return def.exporter()
    end))
    if ok and s then
      snap = s
    end
  end
  if not (opts.forcer) then
    local cache = nil
    local ok_cache, c = pcall((function()
      return AnalyseUi.cache_lire(partie, coups)
    end))
    if ok_cache and c then
      cache = c
    end
    if cache then
      cache.points = points_de(cache.annotations)
      local session = Session.nouveau({
        base = base,
        def = def,
        partie = partie,
        opts = opts,
        uim = resoudre_uim(opts),
        snap = snap,
        en_cache = true
      })
      session.resultat = cache
      session:terminer()
      return session
    end
  end
  local pre = AnalyseUi.evals_fond(base, def, coups)
  local avec_materiel = def.materiel ~= nil or fond_a_materiel(pre)
  if pre and pre.complet then
    local session = Session.nouveau({
      base = base,
      def = def,
      partie = partie,
      opts = opts,
      uim = resoudre_uim(opts),
      snap = snap,
      pre = pre,
      avec_materiel = avec_materiel
    })
    session:servir_fond()
    if #session.evals >= n + 1 then
      session:terminer()
      return session
    end
  end
  local evaluateur, err_eval = AnalyseUi.creer_evaluateur(base, opts)
  if not (evaluateur) then
    local session = Session.nouveau({
      base = base,
      def = def,
      partie = partie,
      opts = opts,
      uim = resoudre_uim(opts),
      snap = snap
    })
    session:restaurer()
    session:notifier(nil, err_eval)
    return nil, err_eval
  end
  local uim = resoudre_uim(opts)
  if not (uim) then
    local e = evaluateur
    if e and e.fermer then
      pcall((function()
        return e:fermer()
      end))
    end
    return nil, "UIManager indisponible : analyse impossible"
  end
  local session = Session.nouveau({
    base = base,
    def = def,
    partie = partie,
    opts = opts,
    uim = uim,
    snap = snap,
    evaluateur = evaluateur,
    pre = pre,
    avec_materiel = avec_materiel
  })
  session:demarrer()
  return session
end
return AnalyseUi

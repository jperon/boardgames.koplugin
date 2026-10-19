local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local FauxUIM = require("test.faux_uimanager")
local ForkEval = require("bg_eval_fork")
local EvalSearch = require("bg_eval_search")
local Morpion = require("test.jeu_morpion")
local ffi = require("ffi")
local concat, remove
do
  local _obj_0 = table
  concat, remove = _obj_0.concat, _obj_0.remove
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local EvalTranches = { }
EvalTranches.__index = EvalTranches
EvalTranches.nouveau = function(resultat, tranches, releve)
  return setmetatable({
    resultat = resultat,
    tranches = tranches or 1,
    releve = releve or { },
    uim = nil,
    ferme = 0,
    vu_demande = nil
  }, EvalTranches)
end
EvalTranches.evaluer = function(self, demande, rappel)
  self.vu_demande = demande
  self.releve.evaluations = (self.releve.evaluations or 0) + 1
  self.releve.position_vue = demande.position
  if self.releve.muter and demande.position then
    demande.position.mutation = "fils"
    if type(demande.position.journal) == "table" then
      demande.position.journal[#demande.position.journal + 1] = "coup-du-fils"
    end
  end
  local reste = self.tranches
  local etape = nil
  etape = function()
    reste = reste - 1
    if reste <= 0 then
      return rappel(self.resultat)
    else
      return self.uim:scheduleIn(0, etape)
    end
  end
  self.uim:scheduleIn(0, etape)
  return true
end
EvalTranches.annuler = function(self)
  self.releve.annules = (self.releve.annules or 0) + 1
end
EvalTranches.fermer = function(self)
  self.ferme = self.ferme + 1
end
local EvalMuet = { }
EvalMuet.__index = EvalMuet
EvalMuet.nouveau = function()
  return setmetatable({
    ferme = 0
  }, EvalMuet)
end
EvalMuet.evaluer = function(self)
  return true
end
EvalMuet.annuler = function()
  return true
end
EvalMuet.fermer = function(self)
  self.ferme = self.ferme + 1
  return true
end
local EvalPanne = { }
EvalPanne.__index = EvalPanne
EvalPanne.nouveau = function()
  return setmetatable({
    ferme = 0
  }, EvalPanne)
end
EvalPanne.evaluer = function()
  return error("évaluateur en panne")
end
EvalPanne.annuler = function()
  return true
end
EvalPanne.fermer = function(self)
  self.ferme = self.ferme + 1
  return true
end
local drainer
drainer = function(uim, recu, max)
  if max == nil then
    max = 20000
  end
  local tours = 0
  while recu.vu == nil and recu.erreur == nil and tours < max do
    uim:avancer(1)
    tours = tours + 1
  end
  return recu
end
local fourche_suivie
fourche_suivie = function(pids)
  return function(enfant)
    local pid, fd = ForkEval.forker_ffi(enfant)
    if pid then
      pids[#pids + 1] = pid
    end
    return pid, fd
  end
end
local vivant
vivant = function(pid)
  if not (pid) then
    return false
  end
  return ffi.C.kill(pid, 0) == 0
end
push(helpers.runTest("littéral : valeurs simples, une seule ligne", function()
  helpers.assertEqual(ForkEval.litteral(nil), "nil", "nil")
  helpers.assertEqual(ForkEval.litteral(true), "true", "booléen vrai")
  helpers.assertEqual(ForkEval.litteral(false), "false", "booléen faux")
  helpers.assertEqual(ForkEval.litteral(0.5), "0.5", "nombre")
  helpers.assertEqual(ForkEval.litteral(2), "2", "entier")
  local s = ForkEval.litteral("e2 e4 \"x\"")
  helpers.assertEqual(#(s:gsub("\n", "")), #s, "aucun saut de ligne")
  local v = (loadstring("return " .. tostring(s)))()
  helpers.assertEqual(v, "e2 e4 \"x\"", "chaîne relue à l'identique")
  local ligne = ForkEval.encoder({
    meilleur = "a1 b2",
    wp = 0.25,
    second_wp = nil,
    terminale = true
  })
  helpers.assertEqual(ligne:sub(1, 1), "R", "étiquette de résultat")
  local r = ForkEval.decoder(ligne)
  helpers.assertEqual(r.meilleur, "a1 b2", "chaîne avec espace")
  helpers.assertEqual(r.wp, 0.25, "wp")
  helpers.assertEqual(r.second_wp, nil, "second_wp nil")
  return helpers.assertEqual(r.terminale, true, "terminale")
end))
push(helpers.runTest("decoder : bruit, erreur du fils, résultat", function()
  local r, err = ForkEval.decoder(nil)
  helpers.assertEqual(r, nil)
  helpers.assertTrue((err:match("aucune réponse")), "message : " .. tostring(err))
  r, err = ForkEval.decoder("Xbidule")
  helpers.assertEqual(r, nil)
  helpers.assertTrue((err:match("inconnue")), "message : " .. tostring(err))
  r, err = ForkEval.decoder('E"moteur absent"')
  helpers.assertEqual(r, nil)
  helpers.assertEqual(err, "moteur absent", "message d'erreur du fils")
  r = ForkEval.decoder('R{meilleur = "e2e4", wp = 0.25, second_wp = nil, terminale = false}')
  helpers.assertEqual(r.meilleur, "e2e4")
  helpers.assertEqual(r.wp, 0.25)
  helpers.assertEqual(r.second_wp, nil)
  return helpers.assertEqual(r.terminale, false)
end))
push(helpers.runTest("réel : le fils évalue par tranches et le père reçoit le résultat", function()
  local uim = FauxUIM.nouveau()
  local pids = { }
  local releve = { }
  local resultat = {
    meilleur = "e2 e4",
    wp = 0.75,
    second_wp = 0.5,
    terminale = false
  }
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalTranches.nouveau(resultat, 3, releve)
      e.uim = ordonnanceur
      return e
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie(pids)
  })
  local recu = { }
  local demande = {
    k = 2,
    position = {
      journal = {
        "a1",
        "b2"
      },
      mutation = nil
    }
  }
  local ok, err = ev:evaluer(demande, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  helpers.assertTrue(ok, "evaluer accepté (" .. tostring(tostring(err)) .. ")")
  helpers.assertTrue(recu.vu == nil, "aucune réponse immédiate")
  drainer(uim, recu)
  helpers.assertTrue(recu.vu, "le rappel est arrivé")
  helpers.assertEqual(recu.erreur, nil, "aucune erreur")
  helpers.assertEqual(recu.r.meilleur, "e2 e4", "coup transmis (espaces compris)")
  helpers.assertEqual(recu.r.wp, 0.75, "wp transmis")
  helpers.assertEqual(recu.r.second_wp, 0.5, "second_wp transmis")
  helpers.assertEqual(recu.r.terminale, false, "terminale transmis")
  helpers.assertEqual(#pids, 1, "un seul fils")
  helpers.assertFalse(vivant(pids[1]), "fils récolté (aucun zombie)")
  ev:fermer()
  return helpers.assertEqual(ev:fermer(), true, "fermer! idempotent")
end))
push(helpers.runTest("réel : la position du père n'est pas touchée par le fils", function()
  local uim = FauxUIM.nouveau()
  local releve = {
    muter = true
  }
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalTranches.nouveau({
        meilleur = nil,
        wp = 0.5,
        second_wp = nil,
        terminale = true
      }, 1, releve)
      e.uim = ordonnanceur
      return e
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie({ })
  })
  local position = {
    journal = {
      "a1"
    },
    mutation = nil
  }
  local recu = { }
  ev:evaluer({
    k = 1,
    position = position
  }, function(r)
    recu.r = r
    recu.vu = true
  end)
  drainer(uim, recu)
  helpers.assertTrue(recu.vu, "le rappel est arrivé")
  helpers.assertEqual(position.mutation, nil, "le père ne voit pas la mutation du fils")
  helpers.assertEqual(#position.journal, 1, "journal du père intact")
  return ev:fermer()
end))
push(helpers.runTest("réel : annuler! tue le fils, sans rappel, puis un calcul repart", function()
  local uim = FauxUIM.nouveau()
  local pids = { }
  local releve = { }
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalTranches.nouveau({
        wp = 0.5
      }, 1e9, releve)
      e.uim = ordonnanceur
      return e
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie(pids)
  })
  local appels = 0
  ev:evaluer({
    k = 1,
    position = { }
  }, function()
    appels = appels + 1
  end)
  uim:avancer(3)
  local pid = pids[1]
  helpers.assertTrue(pid ~= nil, "un fils a démarré")
  helpers.assertTrue(vivant(pid), "le fils travaille")
  ev:annuler()
  helpers.assertFalse(vivant(pid), "le fils est mort (SIGKILL + récolte)")
  helpers.assertEqual(appels, 0, "aucun rappel après annulation")
  ev.fabrique = function(ordonnanceur)
    local e = EvalTranches.nouveau({
      meilleur = "h8",
      wp = 1,
      second_wp = nil,
      terminale = false
    }, 1, releve)
    e.uim = ordonnanceur
    return e
  end
  local recu = { }
  ev:evaluer({
    k = 2,
    position = { }
  }, function(r)
    recu.r = r
    recu.vu = true
  end)
  drainer(uim, recu)
  helpers.assertEqual(recu.r.meilleur, "h8", "nouveau calcul après annulation")
  helpers.assertEqual(#pids, 2, "un second fils")
  helpers.assertFalse(vivant(pids[2]), "second fils récolté")
  return ev:fermer()
end))
push(helpers.runTest("réel : un VRAI évaluateur (EvalSearch) rend son résultat à travers le fil", function()
  local uim = FauxUIM.nouveau()
  local fabriques = 0
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      fabriques = fabriques + 1
      return EvalSearch.nouveau({
        uimanager = ordonnanceur,
        tranche = 5,
        profondeur = 2,
        echelle = 20,
        coup_vers_brut = function(coup)
          return tostring(coup)
        end
      })
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie({ })
  })
  local position = Morpion.nouveau("XX.OO....")
  local recu = { }
  local ok = ev:evaluer({
    k = 4,
    position = position
  }, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  helpers.assertTrue(ok, "evaluer accepté")
  drainer(uim, recu)
  helpers.assertEqual(recu.erreur, nil, "aucune erreur")
  helpers.assertTrue(recu.r ~= nil, "un résultat est revenu du fil")
  helpers.assertEqual(recu.r.terminale, false, "position non terminale")
  helpers.assertEqual(recu.r.meilleur, "3", "le gain immédiat est trouvé dans le fil")
  helpers.assertEqual(fabriques, 0, "l'évaluateur est construit dans le FILS, pas dans le père")
  helpers.assertEqual(#position.pile, 0, "la position du père n'a pas été jouée")
  return ev:fermer()
end))
local faux_ffi_util
faux_ffi_util = function()
  return {
    runInSubProcess = function(travail, with_pipe)
      local tube = ffi.new("int[2]")
      if ffi.C.pipe(tube) ~= 0 then
        return false, "pipe"
      end
      local pid = ffi.C.fork()
      if pid < 0 then
        ffi.C.close(tube[0])
        ffi.C.close(tube[1])
        return false, "fork"
      end
      if pid == 0 then
        ffi.C.close(tube[0])
        pcall((function()
          return ffi.C.setpgid(0, 0)
        end))
        pcall(travail, pid, tube[1])
        ffi.C.close(tube[1])
        ffi.C._exit(0)
      end
      ffi.C.close(tube[1])
      return pid, tube[0]
    end,
    writeToFD = function(fd, data, close_fd)
      local n = ffi.C.write(fd, data, #data)
      if close_fd then
        ffi.C.close(fd)
      end
      return n == #data
    end
  }
end
push(helpers.runTest("réel : la fourche de KOReader (ffi/util) écrit bien une LIGNE", function()
  local vrai = package.loaded["ffi/util"]
  package.loaded["ffi/util"] = faux_ffi_util()
  local uim = FauxUIM.nouveau()
  local forker = ForkEval.forker_ffiutil()
  helpers.assertTrue((forker ~= nil), "adaptateur ffi/util disponible")
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalTranches.nouveau({
        meilleur = "g1 g2",
        wp = 0.5,
        second_wp = nil,
        terminale = false
      }, 1, { })
      e.uim = ordonnanceur
      return e
    end,
    uimanager = uim,
    intervalle = 0,
    forker = forker
  })
  local recu = { }
  ev:evaluer({
    k = 0,
    position = { }
  }, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  drainer(uim, recu)
  package.loaded["ffi/util"] = vrai
  helpers.assertEqual(recu.erreur, nil, "aucune erreur (" .. tostring(tostring(recu.erreur)) .. ")")
  helpers.assertEqual(recu.r.meilleur, "g1 g2", "résultat venu par la fourche ffi/util")
  helpers.assertEqual(recu.r.wp, 0.5, "wp transmis")
  return ev:fermer()
end))
push(helpers.runTest("UIManager résolu par require quand aucun n'est injecté", function()
  local vrai = package.loaded["ui/uimanager"]
  local uim = FauxUIM.nouveau()
  package.loaded["ui/uimanager"] = uim
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalTranches.nouveau({
        meilleur = "a1",
        wp = 0.4,
        second_wp = nil,
        terminale = false
      }, 1, { })
      e.uim = ordonnanceur
      return e
    end,
    intervalle = 0,
    forker = fourche_suivie({ })
  })
  helpers.assertTrue((ev:uim_reel() == uim), "uim_reel rend l'UIManager résolu")
  local recu = { }
  local ok = ev:evaluer({
    k = 0,
    position = { }
  }, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  helpers.assertTrue(ok, "evaluer accepté")
  drainer(uim, recu)
  package.loaded["ui/uimanager"] = vrai
  helpers.assertEqual(recu.erreur, nil, "aucune erreur (" .. tostring(tostring(recu.erreur)) .. ")")
  helpers.assertEqual(recu.r.meilleur, "a1", "résultat rendu sans UIManager injecté")
  return ev:fermer()
end))
push(helpers.runTest("fils : fabrique indisponible -> nil + message, sans exception", function()
  local uim = FauxUIM.nouveau()
  local ev = ForkEval.nouveau({
    fabrique = function()
      return nil
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie({ })
  })
  local recu = { }
  local ok = ev:evaluer({
    k = 0,
    position = { }
  }, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  helpers.assertTrue(ok, "evaluer accepté")
  drainer(uim, recu)
  helpers.assertEqual(recu.r, nil, "aucun résultat")
  helpers.assertTrue((recu.erreur:match("indisponible")), "message : " .. tostring(recu.erreur))
  return ev:fermer()
end))
push(helpers.runTest("fils : évaluateur en panne -> nil + message", function()
  local uim = FauxUIM.nouveau()
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalPanne.nouveau()
      e.uim = ordonnanceur
      return e
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie({ })
  })
  local recu = { }
  ev:evaluer({
    k = 0,
    position = { }
  }, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  drainer(uim, recu)
  helpers.assertEqual(recu.r, nil, "aucun résultat")
  helpers.assertTrue((recu.erreur:match("panne")), "message : " .. tostring(recu.erreur))
  return ev:fermer()
end))
push(helpers.runTest("fils : aucun rappel planifié -> nil + message", function()
  local uim = FauxUIM.nouveau()
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalMuet.nouveau()
      e.uim = ordonnanceur
      return e
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie({ })
  })
  local recu = { }
  ev:evaluer({
    k = 0,
    position = { }
  }, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  drainer(uim, recu)
  helpers.assertEqual(recu.r, nil, "aucun résultat")
  helpers.assertTrue((recu.erreur:match("planifiée")), "message : " .. tostring(recu.erreur))
  return ev:fermer()
end))
push(helpers.runTest("fils : délai dépassé -> nil + message", function()
  local uim = FauxUIM.nouveau()
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local boucle = nil
      boucle = function()
        return ordonnanceur:scheduleIn(0.05, boucle)
      end
      return {
        evaluer = function(demande, rappel)
          boucle()
          return true
        end,
        annuler = function()
          return true
        end,
        fermer = function()
          return true
        end
      }
    end,
    uimanager = uim,
    intervalle = 0,
    limite_ms = 20,
    forker = fourche_suivie({ })
  })
  local recu = { }
  ev:evaluer({
    k = 0,
    position = { }
  }, function(r, e)
    recu.r = r
    recu.erreur = e
    recu.vu = true
  end)
  drainer(uim, recu)
  helpers.assertEqual(recu.r, nil, "aucun résultat")
  helpers.assertTrue((recu.erreur:match("délai")), "message : " .. tostring(recu.erreur))
  return ev:fermer()
end))
push(helpers.runTest("repli : fork refusé -> évaluation en MÉMOIRE (même contrat)", function()
  local uim = FauxUIM.nouveau()
  local releve = { }
  local ev = ForkEval.nouveau({
    fabrique = function(gestionnaire)
      local e = EvalTranches.nouveau({
        meilleur = "d4",
        wp = 0.6,
        second_wp = nil,
        terminale = false
      }, 2, releve)
      e.uim = gestionnaire
      return e
    end,
    uimanager = uim,
    forker = (function()
      return nil, "fork refusé"
    end)
  })
  local recu = { }
  local ok = ev:evaluer({
    k = 0,
    position = { }
  }, function(r)
    recu.r = r
    recu.vu = true
  end)
  helpers.assertTrue(ok, "evaluer accepté")
  drainer(uim, recu)
  helpers.assertEqual(recu.r.meilleur, "d4", "résultat rendu en mémoire")
  helpers.assertEqual(releve.evaluations, 1, "une évaluation")
  ev:evaluer({
    k = 0,
    position = { }
  }, function() end)
  ev:annuler()
  helpers.assertEqual(releve.annules, 2, "annuler! transmis à l'évaluateur en mémoire")
  return ev:fermer()
end))
push(helpers.runTest("sans UIManager : refus explicite, aucun calcul", function()
  local ev = ForkEval.nouveau({
    fabrique = function()
      return error("jamais appelée")
    end
  })
  ev.uim = { }
  ev.forker = function()
    return error("jamais appelée")
  end
  local r, err = ev:evaluer({
    k = 0,
    position = { }
  }, function() end)
  helpers.assertEqual(r, nil)
  return helpers.assertTrue((err:match("UIManager")), "message : " .. tostring(err))
end))
push(helpers.runTest("fermer! : définitif, aucun rappel, idempotent", function()
  local uim = FauxUIM.nouveau()
  local ev = ForkEval.nouveau({
    fabrique = function(ordonnanceur)
      local e = EvalTranches.nouveau({
        wp = 0.5
      }, 1, { })
      e.uim = ordonnanceur
      return e
    end,
    uimanager = uim,
    intervalle = 0,
    forker = fourche_suivie({ })
  })
  local appels = 0
  ev:evaluer({
    k = 0,
    position = { }
  }, function()
    appels = appels + 1
  end)
  ev:fermer()
  helpers.assertEqual(ev:fermer(), true, "idempotent")
  uim:avancer(100)
  return helpers.assertEqual(appels, 0, "aucun rappel après fermeture")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

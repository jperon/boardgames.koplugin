local helpers = require("test.helpers")
local FauxUIM = require("test.faux_uimanager")
local Fond = require("bg_analyse_fond")
local remove
remove = table.remove
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local grille = { }
for i = 1, 64 do
  grille[i] = 0
end
local trait = 1
local journal = { }
local VALEUR = 3
local releve = {
  materiel = { },
  rejouer = 0,
  importer = 0
}
local raz_jeu
raz_jeu = function()
  for i = 1, 64 do
    grille[i] = 0
  end
  trait = 1
  journal = { }
end
local jouer
jouer = function(brut)
  journal[#journal + 1] = brut
  trait = 3 - trait
  return true
end
local annuler_coup
annuler_coup = function()
  if not (#journal > 0) then
    return false
  end
  remove(journal)
  trait = 3 - trait
  return true
end
local def = {
  nom = "fauxjeu",
  coups = function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end,
  joueur_au_trait = function()
    return trait
  end,
  materiel = function(k, joueur)
    releve.materiel[k] = (releve.materiel[k] or 0) + 1
    local total = 0
    for i = 1, k do
      local camp
      if i % 2 == 1 then
        camp = 1
      else
        camp = 2
      end
      if camp == joueur then
        total = total + VALEUR
      end
    end
    return total
  end,
  position_ia = function()
    return {
      ia = true,
      trait = trait,
      k = #journal
    }
  end,
  rejouer = function(liste)
    releve.rejouer = releve.rejouer + 1
    return true
  end,
  importer = function(s)
    releve.importer = releve.importer + 1
    return true
  end
}
local def_partiel = {
  nom = "partiel",
  coups = function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #journal do
      local c = journal[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end,
  joueur_au_trait = function()
    return error("trait en panne")
  end,
  materiel = function(k, joueur)
    return error("matériel en panne")
  end,
  position_ia = function()
    return error("position en panne")
  end
}
local def_casse = {
  nom = "casse",
  coups = function()
    return error("journal en panne")
  end
}
local FauxEval = { }
FauxEval.__index = FauxEval
FauxEval.nouveau = function()
  return setmetatable({
    appels = 0,
    demandes = { },
    annules = 0,
    fermes = 0,
    attente = { },
    auto = true,
    limite = math.huge,
    muet = false,
    planter = false,
    refus = false,
    uim = nil
  }, FauxEval)
end
FauxEval.evaluer = function(self, demande, rappel)
  self.appels = self.appels + 1
  self.demandes[#self.demandes + 1] = demande
  if self.planter then
    error("évaluateur en panne")
  end
  if self.refus then
    return nil, "moteur refusé"
  end
  local resultat
  if self.muet then
    resultat = nil
  else
    resultat = {
      meilleur = "c1",
      wp = 0.5,
      second_wp = nil,
      terminale = false,
      appel = self.appels
    }
  end
  if self.auto and self.appels <= self.limite then
    self.uim:scheduleIn(0, function()
      return rappel(resultat)
    end)
  else
    self.attente[#self.attente + 1] = {
      rappel = rappel,
      resultat = resultat
    }
  end
  return true
end
FauxEval.annuler = function(self)
  self.annules = self.annules + 1
  return true
end
FauxEval.fermer = function(self)
  self.fermes = self.fermes + 1
  return true
end
local etat = {
  actif = true,
  occupe = false
}
local nouveau_fond
nouveau_fond = function(opts)
  if opts == nil then
    opts = { }
  end
  etat.actif = true
  etat.occupe = false
  local uim = FauxUIM.nouveau()
  local ev = FauxEval.nouveau()
  ev.uim = uim
  local source_def = opts.def
  if source_def == nil then
    source_def = def
  end
  local f = Fond.nouveau({
    def = source_def,
    evaluateur = opts.source or ev,
    uimanager = uim,
    actif = function()
      return etat.actif
    end,
    occupe = function()
      return etat.occupe
    end,
    apres_eval = opts.apres_eval,
    intervalle = 0.5
  })
  return f, uim, ev
end
local vider
vider = function(uim, tours_max)
  if tours_max == nil then
    tours_max = 500
  end
  local tours = 0
  while uim:pending() > 0 and tours < tours_max do
    uim:avancer()
    tours = tours + 1
  end
  return tours
end
local nb_cles
nb_cles = function(t)
  local n = 0
  for _ in pairs(t) do
    n = n + 1
  end
  return n
end
local nb_evals
nb_evals = function(evals)
  return nb_cles(evals)
end
local ouvrir
ouvrir = function(f)
  f:enregistrer()
  return f
end
push(helpers.runTest("5 coups enregistrés -> 6 évaluations reçues dans l'ordre", function()
  raz_jeu()
  releve.materiel = { }
  releve.rejouer = 0
  releve.importer = 0
  local f, uim, ev = nouveau_fond()
  f:enregistrer()
  for i = 1, 5 do
    jouer("c" .. tostring(i))
    f:enregistrer()
  end
  helpers.assertEqual(f:en_attente(), 6, "les 6 positions sont en file")
  helpers.assertEqual(ev.appels, 0, "rien n'est évalué avant la boucle")
  helpers.assertEqual(uim:pending(), 1, "une seule tâche planifiée (pas d'accumulation)")
  vider(uim)
  helpers.assertEqual(ev.appels, 6, "6 positions évaluées (initiale comprise)")
  for i = 1, 6 do
    helpers.assertEqual(ev.demandes[i].k, i - 1, "demande " .. tostring(i) .. " : position k")
    helpers.assertEqual(#ev.demandes[i].coups_uci, i - 1, "demande " .. tostring(i) .. " : préfixe de k coups")
    helpers.assertEqual(ev.demandes[i].position.ia, true, "demande " .. tostring(i) .. " : position_ia")
  end
  helpers.assertEqual(ev.demandes[1].position.trait, 1, "position initiale : trait 1")
  helpers.assertEqual(ev.demandes[6].position.k, 5, "position après 5 coups")
  helpers.assertEqual(f:en_attente(), 0, "plus rien en file")
  helpers.assertEqual(uim:pending(), 0, "la boucle s'arrête quand tout est fait")
  local r = f:evals_pour(def.coups())
  helpers.assertTrue(r.complet, "les 6 positions ont toutes une évaluation")
  helpers.assertEqual(#r.evals, 6, "6 évaluations")
  helpers.assertEqual(r.evals[6].wp, 0.5)
  helpers.assertEqual(r.traits[6], 2, "après 5 coups : trait 2")
  helpers.assertTrue(r.materiaux[6] ~= nil, "matériel capturé")
  helpers.assertEqual(r.traits[1], 1, "position initiale : trait 1")
  helpers.assertEqual(releve.rejouer, 0, "def.rejouer n'est jamais appelé")
  return helpers.assertEqual(releve.importer, 0, "def.importer n'est jamais appelé")
end))
push(helpers.runTest("actif() faux : rien n'est évalué, puis tout quand le réglage s'active", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  etat.actif = false
  f:enregistrer()
  jouer("c1")
  f:enregistrer()
  vider(uim)
  helpers.assertEqual(ev.appels, 0, "réglage inactif : aucune évaluation")
  helpers.assertEqual(uim:pending(), 1, "la boucle attend le réglage (replanifiée)")
  etat.actif = true
  vider(uim)
  helpers.assertEqual(ev.appels, 2, "réglage actif : les 2 positions sont évaluées")
  local r = f:evals_pour(def.coups())
  return helpers.assertTrue(r.complet, "les positions sont évaluées")
end))
push(helpers.runTest("occupe() vrai : aucune évaluation pendant que la machine réfléchit", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  etat.occupe = true
  f:enregistrer()
  jouer("c1")
  f:enregistrer()
  jouer("c2")
  f:enregistrer()
  helpers.assertEqual(uim:pending(), 1, "la boucle est planifiée")
  local tache = uim.planifies[1].fn
  uim:unschedule(tache)
  tache()
  helpers.assertEqual(ev.appels, 0, "la machine réfléchit : aucune évaluation")
  helpers.assertEqual(uim:pending(), 1, "replanifiée à l'intervalle")
  etat.occupe = false
  vider(uim)
  helpers.assertEqual(ev.appels, 3, "machine libre : les 3 positions sont évaluées")
  local r = f:evals_pour(def.coups())
  return helpers.assertTrue(r.complet)
end))
push(helpers.runTest("evals_pour : liste complète, liste divergente au coup 3, préfixe court", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  f:enregistrer()
  for i = 1, 5 do
    jouer("c" .. tostring(i))
    f:enregistrer()
  end
  vider(uim)
  local complete = f:evals_pour(def.coups())
  helpers.assertTrue(complete.complet, "liste complète : complet")
  helpers.assertEqual(#complete.evals, 6)
  local autre = {
    "c1",
    "c2",
    "c9",
    "c4",
    "c5"
  }
  local r = f:evals_pour(autre)
  helpers.assertFalse(r.complet, "coup 3 différent : incomplet")
  for k = 0, 2 do
    helpers.assertTrue(r.evals[k + 1] ~= nil, "position " .. tostring(k) .. " réutilisée")
    helpers.assertTrue(r.traits[k + 1] ~= nil, "trait de la position " .. tostring(k))
    helpers.assertTrue(r.materiaux[k + 1] ~= nil, "matériel de la position " .. tostring(k))
  end
  for k = 3, 4 do
    helpers.assertEqual(r.evals[k + 1], nil, "position " .. tostring(k) .. " absente")
  end
  helpers.assertEqual(r.traits[1], 1, "position 0 : trait 1")
  helpers.assertEqual(r.traits[3], 1, "position 2 : trait 1")
  local prefixe = f:evals_pour({
    "c1",
    "c2",
    "c3"
  })
  helpers.assertTrue(prefixe.complet, "préfixe déjà évalué")
  return helpers.assertEqual(#prefixe.evals, 4)
end))
push(helpers.runTest("annulation : entrées invalidées, évaluation annulée, aucun résultat périmé", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  ev.limite = 3
  f:enregistrer()
  for i = 1, 5 do
    jouer("c" .. tostring(i))
    f:enregistrer()
  end
  vider(uim)
  helpers.assertEqual(ev.appels, 4, "quatre positions demandées (la quatrième attend)")
  helpers.assertEqual(#ev.attente, 1, "une évaluation en attente")
  helpers.assertEqual(f:en_attente(), 2, "deux positions encore en file (k = 4, k = 5)")
  for i = 1, 3 do
    annuler_coup()
  end
  f:enregistrer()
  helpers.assertEqual(ev.annules, 1, "l'évaluation en cours (k = 3, périmée) est annulée")
  helpers.assertEqual(f:en_attente(), 0, "plus rien en file")
  local r = f:evals_pour(def.coups())
  helpers.assertEqual(nb_evals(r.evals), 3, "les 3 positions de la partie raccourcie gardent leur évaluation")
  helpers.assertTrue(r.complet, "les deux positions de la partie raccourcie sont évaluées")
  jouer("c3")
  f:enregistrer()
  jouer("c4")
  f:enregistrer()
  vider(uim)
  helpers.assertEqual(#ev.attente, 2, "l'ancienne évaluation attend toujours, la nouvelle aussi")
  ev.attente[1].rappel(ev.attente[1].resultat)
  r = f:evals_pour(def.coups())
  helpers.assertEqual(r.evals[4], nil, "aucun résultat périmé enregistré")
  helpers.assertFalse(r.complet, "la position k = 3 n'est toujours pas évaluée")
  helpers.assertEqual(f:en_attente(), 1, "la position k = 4 attend son tour")
  ev.attente[2].rappel(ev.attente[2].resultat)
  r = f:evals_pour(def.coups())
  helpers.assertTrue(r.evals[4] ~= nil, "la position k = 3 est enfin évaluée")
  helpers.assertEqual(r.evals[4].appel, 5, "c'est bien la NOUVELLE évaluation, pas la périmée")
  helpers.assertFalse(r.complet, "la position k = 4 attend encore")
  ev.limite = math.huge
  vider(uim)
  r = f:evals_pour(def.coups())
  helpers.assertTrue(r.complet, "la position k = 4 est évaluée à son tour")
  return helpers.assertEqual(nb_evals(r.evals), 5, "5 évaluations pour 5 positions")
end))
push(helpers.runTest("nouvelle partie : les entrées de l'ancienne partie sont invalidées", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  f:enregistrer()
  for i = 1, 3 do
    jouer("c" .. tostring(i))
    f:enregistrer()
  end
  vider(uim)
  local r = f:evals_pour(def.coups())
  helpers.assertTrue(r.complet)
  local dernier_appel = ev.appels
  raz_jeu()
  jouer("c5")
  f:enregistrer()
  helpers.assertEqual(f:en_attente(), 1, "seule la position courante est mise en file")
  local r2 = f:evals_pour(def.coups())
  helpers.assertEqual(#r2.evals, 1, "la position initiale (préfixe vide) est conservée")
  vider(uim)
  local r3 = f:evals_pour(def.coups())
  helpers.assertTrue(r3.complet, "les 2 positions de la nouvelle partie sont évaluées")
  helpers.assertEqual(#r3.evals, 2)
  return helpers.assertEqual(r3.evals[2].appel, dernier_appel + 1, "l'évaluation de k = 1 est neuve")
end))
push(helpers.runTest("reprise d'une partie de 40 coups : seule la position courante est mise en file", function()
  raz_jeu()
  for i = 1, 40 do
    journal[#journal + 1] = "c" .. tostring(i)
    trait = 3 - trait
  end
  local f, uim, ev = nouveau_fond()
  f:enregistrer()
  helpers.assertEqual(f:en_attente(), 1, "une seule position en file (la courante)")
  vider(uim)
  helpers.assertEqual(ev.appels, 1, "une seule évaluation")
  helpers.assertEqual(ev.demandes[1].k, 40)
  helpers.assertEqual(#ev.demandes[1].coups_uci, 40, "préfixe de 40 coups")
  local r = f:evals_pour(def.coups())
  helpers.assertFalse(r.complet, "les positions antérieures ne sont PAS évaluées")
  helpers.assertEqual(nb_evals(r.evals), 1, "seule la position 40 est évaluée")
  return helpers.assertEqual(r.evals[41].wp, 0.5)
end))
push(helpers.runTest("évaluateur muet : un résultat nil ne boucle pas", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  ev.muet = true
  jouer("c1")
  f:enregistrer()
  vider(uim)
  helpers.assertEqual(ev.appels, 2, "une seconde tentative, jamais une boucle")
  helpers.assertEqual(f:en_attente(), 0, "plus rien en file")
  local r = f:evals_pour(def.coups())
  helpers.assertFalse(r.complet, "aucune évaluation : le moteur est muet")
  return helpers.assertEqual(uim:pending(), 0, "la boucle s'arrête")
end))
push(helpers.runTest("évaluateur qui refuse de démarrer : la file ne se bloque pas", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  ev.refus = true
  f:enregistrer()
  jouer("c1")
  f:enregistrer()
  vider(uim)
  helpers.assertEqual(ev.appels, 2, "les deux positions sont tentées (aucun blocage)")
  helpers.assertEqual(f:en_attente(), 0, "plus rien en file (positions en échec)")
  helpers.assertEqual(uim:pending(), 0, "la boucle s'arrête")
  local r = f:evals_pour(def.coups())
  helpers.assertFalse(r.complet, "aucune position n'a d'évaluation")
  return f:fermer()
end))
push(helpers.runTest("fermer! : annule l'évaluation en cours, déprogramme, idempotent", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond()
  ev.limite = 0
  jouer("c1")
  f:enregistrer()
  vider(uim)
  helpers.assertEqual(ev.appels, 1, "une évaluation lancée")
  f:fermer()
  helpers.assertEqual(ev.annules, 1, "l'évaluation en cours est annulée")
  helpers.assertEqual(ev.fermes, 1, "l'évaluateur est fermé")
  helpers.assertEqual(uim:pending(), 0, "la boucle est déprogrammée")
  helpers.assertEqual(f:en_attente(), 0, "plus aucune position en file")
  ev.attente[1].rappel(ev.attente[1].resultat)
  helpers.assertEqual(uim:pending(), 0, "rien n'est replanifié après la fermeture")
  f:fermer()
  f:fermer()
  helpers.assertEqual(ev.fermes, 1, "fermer! est idempotent")
  helpers.assertEqual(ev.annules, 1, "l'annulation n'est pas répétée")
  local r = f:evals_pour(def.coups())
  return helpers.assertFalse(r.complet, "aucun résultat après fermeture")
end))
push(helpers.runTest("position_copie est préférée à position_ia", function()
  raz_jeu()
  def.position_copie = function()
    return {
      copie = true,
      trait = trait,
      k = #journal
    }
  end
  local f, uim, ev = nouveau_fond()
  jouer("c1")
  f:enregistrer()
  vider(uim)
  helpers.assertEqual(ev.appels, 1)
  helpers.assertEqual(ev.demandes[1].position.copie, true, "position_copie utilisée")
  helpers.assertEqual(ev.demandes[1].position.ia, nil, "position_ia PAS utilisée")
  def.position_copie = nil
  raz_jeu()
  local f2, uim2, ev2 = nouveau_fond()
  jouer("c1")
  f2:enregistrer()
  vider(uim2)
  return helpers.assertEqual(ev2.demandes[1].position.ia, true, "sans position_copie : position_ia")
end))
push(helpers.runTest("matériel et trait capturés au bon k", function()
  raz_jeu()
  releve.materiel = { }
  local f, uim, ev = nouveau_fond()
  f:enregistrer()
  for i = 1, 4 do
    jouer("c" .. tostring(i))
    f:enregistrer()
  end
  vider(uim)
  local r = f:evals_pour(def.coups())
  helpers.assertEqual(r.materiaux[3][1], VALEUR, "matériel du joueur 1 à k = 2")
  helpers.assertEqual(r.materiaux[3][2], VALEUR, "matériel du joueur 2 à k = 2")
  helpers.assertEqual(r.materiaux[5][1], 2 * VALEUR, "matériel du joueur 1 à k = 4")
  helpers.assertEqual(r.materiaux[5][2], 2 * VALEUR, "matériel du joueur 2 à k = 4")
  helpers.assertEqual(r.traits[1], 1, "position initiale : joueur 1")
  helpers.assertEqual(r.traits[2], 2, "après 1 coup : joueur 2")
  helpers.assertEqual(r.traits[5], 1, "après 4 coups : joueur 1")
  for k = 0, 4 do
    helpers.assertTrue(releve.materiel[k] ~= nil, "matériel relevé à k = " .. tostring(k))
  end
  return helpers.assertEqual(nb_cles(releve.materiel), 5, "5 positions capturées (k = 0..4)")
end))
push(helpers.runTest("fabrique d'évaluateur : appelée paressement, au premier besoin", function()
  raz_jeu()
  etat.actif = true
  etat.occupe = false
  local uim = FauxUIM.nouveau()
  local cree = 0
  local interne = nil
  local f = Fond.nouveau({
    def = def,
    evaluateur = function()
      cree = cree + 1
      interne = FauxEval.nouveau()
      interne.uim = uim
      return interne
    end,
    uimanager = uim,
    actif = function()
      return etat.actif
    end,
    occupe = function()
      return etat.occupe
    end,
    intervalle = 0.5
  })
  helpers.assertEqual(cree, 0, "la fabrique n'est pas appelée à la construction")
  jouer("c1")
  f:enregistrer()
  helpers.assertEqual(cree, 0, "ni à l'enregistrement")
  vider(uim)
  helpers.assertEqual(cree, 1, "appelée au premier besoin")
  helpers.assertEqual(interne.appels, 1, "l'évaluateur créé a servi")
  return helpers.assertEqual(interne.demandes[1].k, 1)
end))
push(helpers.runTest("robustesse : aucun crochet cassé ni évaluateur en panne ne fait sortir d'exception", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond({
    def = def_partiel
  })
  f:enregistrer()
  for i = 1, 2 do
    jouer("c" .. tostring(i))
    f:enregistrer()
  end
  vider(uim)
  helpers.assertEqual(ev.appels, 3, "les 3 positions sont évaluées malgré les crochets cassés")
  local r = f:evals_pour(def.coups())
  helpers.assertTrue(r.complet, "évaluations reçues")
  helpers.assertEqual(r.traits[3], 1, "trait indisponible : alternance par défaut, pas une erreur")
  helpers.assertEqual(r.materiaux[3], nil, "matériel indisponible : nil, pas une erreur")
  helpers.assertEqual(ev.demandes[3].position, nil, "position indisponible : nil, pas une erreur")
  local f2, uim2, ev2 = nouveau_fond({
    def = def_casse
  })
  f2:enregistrer()
  helpers.assertEqual(ev2.appels, 0, "aucune évaluation")
  helpers.assertEqual(uim2:pending(), 0, "rien n'est planifié")
  helpers.assertEqual(f2:en_attente(), 0)
  local r2 = f2:evals_pour({
    "c1"
  })
  helpers.assertFalse(r2.complet)
  raz_jeu()
  local f3, uim3, ev3 = nouveau_fond()
  ev3.planter = true
  jouer("c1")
  f3:enregistrer()
  vider(uim3)
  helpers.assertEqual(ev3.appels, 1, "une seule tentative")
  helpers.assertEqual(f3:en_attente(), 0, "plus rien en file")
  helpers.assertEqual(uim3:pending(), 0, "la boucle s'arrête")
  local r3 = f3:evals_pour(def.coups())
  return helpers.assertFalse(r3.complet, "aucune évaluation")
end))
push(helpers.runTest("apres_eval : appelé à chaque évaluation enregistrée", function()
  raz_jeu()
  local appels = 0
  local f, uim = nouveau_fond({
    apres_eval = function()
      appels = appels + 1
    end
  })
  ouvrir(f)
  helpers.assertEqual(appels, 0, "rien avant la première évaluation")
  vider(uim)
  helpers.assertEqual(appels, 1, "un appel pour la position initiale")
  jouer("c1")
  f:enregistrer()
  vider(uim)
  helpers.assertEqual(appels, 2, "un appel par évaluation reçue")
  local r = f:evals_pour(def.coups())
  helpers.assertTrue(r.complet, "les deux positions sont évaluées")
  vider(uim)
  helpers.assertEqual(appels, 2, "aucun appel supplémentaire")
  return f:fermer()
end))
push(helpers.runTest("apres_eval : une exception ne sort pas, rien après fermeture", function()
  raz_jeu()
  local appels = 0
  local f, uim = nouveau_fond({
    apres_eval = function()
      return error("rappel en panne")
    end
  })
  ouvrir(f)
  vider(uim)
  local r = f:evals_pour(def.coups())
  helpers.assertTrue(r.complet, "l'évaluation est bien enregistrée malgré le rappel en panne")
  f:fermer()
  local appels_fonds = 0
  raz_jeu()
  local f2, uim2 = nouveau_fond({
    apres_eval = function()
      appels_fonds = appels_fonds + 1
    end
  })
  ouvrir(f2)
  vider(uim2)
  helpers.assertEqual(appels_fonds, 1, "une évaluation avant fermeture")
  f2:fermer()
  f2:enregistrer()
  vider(uim2)
  return helpers.assertEqual(appels_fonds, 1, "aucun appel après fermeture")
end))
push(helpers.runTest("def absent : rien à faire, aucune exception", function()
  raz_jeu()
  local f, uim, ev = nouveau_fond({
    def = false
  })
  f:enregistrer()
  f:enregistrer()
  helpers.assertEqual(uim:pending(), 0, "rien n'est planifié")
  helpers.assertEqual(ev.appels, 0)
  helpers.assertEqual(f:en_attente(), 0)
  helpers.assertEqual(f:evals_pour(def.coups()).complet, false)
  f:fermer()
  return helpers.assertTrue(true, "fermer! sur un def absent ne lève pas")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

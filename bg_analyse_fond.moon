-- bg_analyse_fond.moon
-- ANALYSE EN ARRIÈRE-PLAN de la partie en cours. À chaque coup abouti, la
-- position obtenue est confiée à un évaluateur asynchrone : le calcul avance
-- par tranches dans la boucle de l'UIManager, sans jamais bloquer
-- l'interface, et sans toucher à la partie en cours (ni `def.rejouer`, ni
-- `def.importer` — aucune position n'est rejouée).
--
-- Quand le joueur lance l'analyse (ou que la partie se termine), les
-- évaluations déjà faites sont réutilisées telles quelles par `evals_pour` :
-- seules les positions manquantes restent à calculer.
--
-- =========================================================================
-- API
-- =========================================================================
--   Fond = require "bg_analyse_fond"
--   f = Fond.nouveau {
--     def        = <def du jeu (contrat de bg_plateau)> | faux
--     evaluateur = <instance du contrat> | <fonction fabrique () -> instance>
--     uimanager  = <UIManager injectable>
--     actif      = () -> vrai|faux   -- réglage « analyse en arrière-plan »
--     occupe     = () -> vrai|faux   -- la machine réfléchit : on attend
--     apres_eval = () -> rien         -- (option) appelée dans un pcall chaque
--                                    -- fois qu'une évaluation vient d'être
--                                    -- enregistrée dans une entrée : la base
--                                    -- s'en sert pour rafraîchir le TEXTE
--                                    -- d'état (qualification du dernier coup)
--                                    -- sans jamais redessiner le plateau
--     intervalle = 0.5               -- seconde de replanification (réglage
--                                    -- inactif ou machine occupée)
--   }
--   f\enregistrer!     à appeler par la base APRÈS chaque coup abouti, et une
--                     fois à l'ouverture d'une partie (position initiale ou
--                     reprise) : capture la position courante (k = #coups)
--                     et la met en file si elle n'a pas déjà son évaluation.
--                     AVANT cela, toute entrée dont la liste de coups n'est
--                     plus un préfixe du journal courant est invalidée
--                     (annulation, nouvelle partie, reprise).
--   f\evals_pour coups -> {evals = {}, traits = {}, materiaux = {},
--                           complet = vrai si les positions 0..#coups ont
--                           TOUTES une évaluation}
--   f\en_attente!      -> nombre de positions encore en file
--   f\fermer!          -> idempotent : annule l'évaluation en cours,
--                          déprogramme, referme l'évaluateur, vide tout
--
-- Contrat de l'évaluateur (comme bg_analyse / bg_eval_search / bg_eval_uci) :
--   ev\evaluer {k, coups_uci, position}, rappel   -- NON bloquant
--   ev\annuler!                                    -- abandon, sans rappel
--   ev\fermer!                                     -- idempotent
--   rappel(resultat) avec resultat = {meilleur, wp, second_wp, terminale}
--
-- Aucune exception ne sort de ces méthodes : les crochets du `def` et les
-- appels à l'évaluateur sont entourés d'un `pcall`.
Fond = {}
Fond.__index = Fond

import remove from table

-- Trait par défaut d'une position (jeu sans crochet `joueur_au_trait`) :
-- alternance stricte, comme bg_analyse et bg_analyse_ui.
trait_par_defaut = (k) -> if k % 2 == 0 then 1 else 2

-- Appel protégé d'une fonction sans argument : vrai seulement si elle a
-- répondu sans lever ET rendu une valeur vraie.
vrai = (f) ->
  return false unless f
  ok, v = pcall f
  (ok and v) and true or false

Fond.nouveau = (opts={}) ->
  opts or= {}
  setmetatable {
    def: opts.def or false
    -- Évaluateur : instance du contrat, ou FABRIQUE appelée paresseusement au
    -- premier besoin (un évaluateur réel coûte un process : on n'en crée un
    -- que si une position doit vraiment être évaluée).
    source_eval: opts.evaluateur
    evaluateur: nil
    uim: opts.uimanager
    actif: opts.actif or (-> true)
    occupe: opts.occupe or (-> false)
    -- Rappel « une évaluation vient d'arriver » (option) : la base y rafraîchit
    -- son TEXTE d'état. Protégé par un pcall, comme tout le reste.
    apres_eval: opts.apres_eval
    intervalle: opts.intervalle or 0.5
    -- Entrées indexées par k (position obtenue après k coups) ; une seule
    -- entrée par k : l'entrée courante de la partie en cours.
    entrees: {}
    -- k en attente d'évaluation, dans l'ordre.
    file: {}
    -- k de l'évaluation en cours (nil si aucune).
    en_cours: nil
    -- Incrémentée à chaque invalidation : un résultat rendu par une
    -- évaluation périmée (génération différente) est abandonné, jamais
    -- enregistré.
    generation: 0
    tache: nil
    ferme: false
  }, Fond

-- =========================================================================
-- Évaluateur
-- =========================================================================
-- L'instance effective : la fabrique n'est appelée qu'au premier besoin.
Fond.evaluateur_effectif = =>
  return @evaluateur unless @evaluateur == nil
  source = @source_eval
  ev = source
  if type(source) == "function"
    ok, cree = pcall source
    ev = (ok and cree) or nil
  @evaluateur = ev
  @evaluateur

-- =========================================================================
-- Enregistrement
-- =========================================================================
Fond.enregistrer = =>
  return true if @ferme
  def = @def
  return true unless def and def.coups
  ok, coups = pcall (-> def.coups!)
  return true unless ok and type(coups) == "table"
  n = #coups
  -- Invalidation AVANT la capture : ce qui ne précède plus le journal courant
  -- (annulation, nouvelle partie, reprise) est jeté.
  @invalider coups
  entree = @entrees[n]
  -- Position déjà évaluée (ou déjà en échec) : rien de neuf à mettre en file.
  return @relancer! if entree and (entree.eval or entree.echec)
  trait = if def.joueur_au_trait
    t = nil
    ok_t, v_t = pcall (-> def.joueur_au_trait!)
    t = v_t if ok_t and v_t
    t or trait_par_defaut n
  else
    trait_par_defaut n
  materiel = nil
  if def.materiel
    ok1, v1 = pcall (-> def.materiel n, 1)
    ok2, v2 = pcall (-> def.materiel n, 2)
    materiel = {v1, v2} if ok1 and ok2
  position = nil
  source_position = def.position_copie or def.position_ia
  if source_position
    ok_p, p = pcall (-> source_position!)
    position = p if ok_p and p ~= nil
  @entrees[n] = {
    k: n
    coups: [c for c in *coups]
    trait: trait
    materiel: materiel
    position: position
    eval: nil
    tentatives: 0
    echec: false
  }
  @file[#@file + 1] = n
  @relancer!
  true

-- Supprime toute entrée dont la liste de coups n'est plus un préfixe du
-- journal courant. Si l'évaluation EN COURS portait sur une position
-- périmée, elle est annulée et son résultat futur abandonné.
Fond.invalider = (coups) =>
  n = #coups
  for k, entree in pairs @entrees
    prefixe = true
    if #entree.coups > n
      prefixe = false
    else
      for i = 1, #entree.coups
        if entree.coups[i] ~= coups[i]
          prefixe = false
          break
    unless prefixe
      @entrees[k] = nil
      @retirer_file k
  if @en_cours and not @entrees[@en_cours]
    @annuler_evaluation!
  true

Fond.retirer_file = (k) =>
  i = 1
  while i <= #@file
    if @file[i] == k
      remove @file, i
    else
      i += 1
  true

Fond.en_file = (k) =>
  for j in *@file
    return true if j == k
  false

-- Abandonne l'évaluation en cours : le rappel qui viendrait encore porterait
-- sur une position périmée.
Fond.annuler_evaluation = =>
  @en_cours = nil
  ev = @evaluateur_effectif!
  if ev and ev.annuler
    pcall (-> ev\annuler!)
  @generation += 1
  true

-- =========================================================================
-- Boucle
-- =========================================================================
-- Replanifie immédiatement (délai nul) : l'analyse avance au prochain rendu.
Fond.relancer = =>
  return true if @ferme
  @deprogrammer!
  @tache = -> @avancer!
  @uim\scheduleIn 0, @tache if @uim
  true

-- Replanifie à l'intervalle : réglage inactif ou machine occupée.
Fond.attendre = =>
  return true if @ferme
  @deprogrammer!
  @tache = -> @avancer!
  @uim\scheduleIn @intervalle, @tache if @uim
  true

Fond.deprogrammer = =>
  if @tache and @uim and @uim.unschedule
    @uim\unschedule @tache
  @tache = nil
  true

-- Une seule évaluation à la fois ; elle ne démarre que si le réglage est actif
-- et que la machine ne réfléchit pas.
Fond.avancer = =>
  @tache = nil
  return true if @ferme
  unless vrai @actif
    @attendre!
    return true
  if vrai @occupe
    @attendre!
    return true
  return true if @en_cours
  k = @suivant!
  if k == nil
    return true
  @lancer k
  true

-- Prochaine position à évaluer (une entrée périmée ou déjà évaluée est sautée).
Fond.suivant = =>
  while #@file > 0
    k = remove @file, 1
    entree = @entrees[k]
    return k if entree and not entree.eval and not entree.echec
  nil

Fond.lancer = (k) =>
  entree = @entrees[k]
  return true unless entree
  ev = @evaluateur_effectif!
  unless ev
    -- Aucun évaluateur disponible : la position est en échec, sans boucle.
    entree.echec = true
    return @relancer!
  demande = {
    k: k
    coups_uci: [c for c in *entree.coups]
    position: entree.position
  }
  generation = @generation
  fond = @
  ok, rendu, err_e = pcall (-> ev\evaluer demande, (r) -> fond\recevoir k, generation, r)
  -- Un démarrage REFUSÉ (`false`, ou `nil` + message — le contrat commun)
  -- ne doit pas laisser `en_cours` armé : rien n'appellerait jamais le
  -- rappel, et toute la file d'analyse resterait bloquée derrière.
  if ok and rendu != false and (rendu != nil or err_e == nil)
    @en_cours = k
    return true
  -- L'évaluateur a refusé ou levé : on abandonne la position, sans boucle.
  entree.echec = true
  @relancer!
  true

-- Rappel de l'évaluateur : enregistre le résultat et enchaîne la suivante.
Fond.recevoir = (k, generation, resultat) =>
  return true if @ferme
  -- Résultat périmé (position invalidée ou annulée entre-temps) : abandonné.
  return true if generation ~= @generation
  entree = @entrees[k]
  unless entree
    @en_cours = nil if @en_cours == k
    return @relancer!
  @en_cours = nil
  if resultat == nil
    -- Moteur muet : au plus UNE nouvelle tentative, jamais une boucle.
    entree.tentatives += 1
    if entree.tentatives <= 1
      @file[#@file + 1] = k unless @en_file k
    else
      entree.echec = true
  else
    entree.eval = resultat
    @prevenir!
  @relancer!
  true

-- Prévient la base qu'une évaluation vient d'être enregistrée (jamais si le
-- Fond est fermé, et sans jamais laisser une exception sortir).
Fond.prevenir = =>
  return true if @ferme
  if @apres_eval
    pcall @apres_eval
  true

-- =========================================================================
-- Lecture
-- =========================================================================
-- Évaluations disponibles pour une liste de coups : seules les positions dont
-- l'entrée enregistrée a pour coups EXACTEMENT le préfixe de longueur k de la
-- liste donnée sont réutilisées.
Fond.evals_pour = (coups) =>
  coups = coups or {}
  n = #coups
  evals, traits, materiaux = {}, {}, {}
  complet = true
  for k = 0, n
    entree = @entrees[k]
    if entree and entree.eval and #entree.coups == k
      meme = true
      for i = 1, k
        if entree.coups[i] ~= coups[i]
          meme = false
          break
      if meme
        evals[k + 1] = entree.eval
        traits[k + 1] = entree.trait
        materiaux[k + 1] = entree.materiel
        continue
    complet = false
  {
    evals: evals
    traits: traits
    materiaux: materiaux
    complet: complet
  }

-- Positions encore en file (évaluation en cours non comprise).
Fond.en_attente = =>
  n = 0
  for k in *@file
    e = @entrees[k]
    n += 1 if e and not e.eval and not e.echec
  n

-- =========================================================================
-- Fermeture
-- =========================================================================
Fond.fermer = =>
  return true if @ferme
  @ferme = true
  @annuler_evaluation! if @en_cours
  @deprogrammer!
  ev = @evaluateur
  if ev and ev.fermer
    pcall (-> ev\fermer!)
  @entrees = {}
  @file = {}
  @evaluateur = nil
  @source_eval = nil
  @en_cours = nil
  true

Fond

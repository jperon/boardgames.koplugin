-- adversaire.moon
-- Contrôleur d'adversaire à base de bg_search.moon : exécute la recherche par
-- tranches (100 ms par défaut) replanifiées SANS pause par l'UIManager, pour
-- garder l'interface réactive et permettre d'annuler/fermer une réflexion.
--
-- Le budget de recherche est un budget de TEMPS RÉEL : une horloge murale
-- (ui/time, monotone) est passée à la recherche et sert aussi de garde-fou
-- côté contrôleur. Le coup est rendu au plus tard `temps` ms après le début,
-- pauses UI comprises (jamais 2x le budget comme avec os.clock + pause).
--
-- Interface commune à tous les contrôleurs d'adversaire :
--   adv = Adversaire.nouveau {niveau: n, uim: ui}
--   adv\reflechir position, rappel   -- non bloquant ; rappel(coup) une fois, dans la boucle UIManager
--   adv\annuler!                     -- abandonne une réflexion, sans rappel
--   adv\fermer!                      -- libère tout ; idempotent
--
-- `position` est un objet jeu respectant le contrat de recherche de
-- bg_search.moon (coups / jouer / annuler / evaluer / hachage / fini).
--
-- MOTEUR INJECTABLE : `opts.moteur` est une FABRIQUE
-- `(position, niveau, horloge) -> recherche`, de MEME contrat que `Recherche`
-- (champs `temps` et `stop`, méthode `avancer ms` -> fini, coup). Elle permet
-- de brancher un moteur de jeu (MCTS du Go…) sans toucher au contrôleur, et
-- aux tests de vérifier l'appel et l'annulation. ABSENTE (defaut, et
-- comportement inchangé) : `Recherche.nouveau position, niveau: …,
-- horloge: h`.
--
-- Options : `horloge` (fonction ms, injectable pour les tests), `tranche`
-- (durée de calcul par tranche, en ms ; défaut 100) et `delai_min` (délai
-- MINIMUM de rendu du coup, en ms ; défaut 300). Quand la recherche aboutit
-- plus vite que `delai_min`, l'appel du rappel est différé d'autant via
-- l'UIManager, pour un rendu plus « humain » ; un calcul plus long n'est
-- jamais retardé.
Recherche = require "bg_search"

Adversaire = {}
Adversaire.__index = Adversaire

Adversaire.nouveau = (opts={}) ->
  setmetatable {
    niveau: opts.niveau or 5
    uim: opts.uim
    position: nil
    recherche: nil
    rappel: nil
    tache: nil
    ferme: false
    debut: nil
    echeance: nil
    tranche: opts.tranche or 100
    delai_min: opts.delai_min or 300
    horloge: opts.horloge
    moteur: opts.moteur
  }, Adversaire

-- UIManager réel, requis paresseusement (permettra un faux dans les tests).
Adversaire._uim = =>
  @uim or= require "ui/uimanager"
  @uim

-- Horloge murale : `ui/time` de KOReader (monotone) converti en ms ; repli sur
-- os.time*1000 + fraction d'os.clock si le module est absent (tests purs).
-- Injectable via `opts.horloge`.
Adversaire._horloge = =>
  return @horloge if @horloge
  @horloge = do
    ok, time = pcall require, "ui/time"
    if ok and time and time.now and time.to_ms
      -> time.to_ms time.now!
    else
      -> os.time! * 1000 + (os.clock! % 1) * 1000
  @horloge

-- Lance une réflexion. `position` = objet jeu ; `rappel(coup)` est appelé une
-- seule fois quand la recherche aboutit (ou avec nil si la position est sans coup).
Adversaire.reflechir = (position, rappel) =>
  @annuler!
  @ferme = false
  @position = position
  @rappel = rappel
  h = @_horloge!
  -- Fabrique de moteur injectable (option `moteur`) ; sans elle, le comportement
  -- historique : bg_search.Recherche.
  @recherche = if @moteur
    (@moteur)(@position, @niveau, h)   -- (@moteur) : appel FONCTION SIMPLE
  else
    Recherche.nouveau @position, niveau: @niveau, horloge: h
  @debut = h!
  @echeance = @debut + @recherche.temps
  @programmer 0

-- Planifie la prochaine tranche. Aucune pause : `delai_ms` vaut 0 par défaut,
-- l'UIManager reprend la main entre deux tranches (une tranche = `@tranche` ms
-- de calcul) sans temps mort. L'API UIManager attend des SECONDES.
Adversaire.programmer = (delai_ms=0) =>
  action = -> @avancer_tranche!
  @tache = action
  @_uim!\scheduleIn delai_ms / 1000, action

Adversaire.avancer_tranche = =>
  @tache = nil
  return if @ferme or not @recherche
  fini, coup = @recherche\avancer @tranche
  -- Garde-fou : si le budget de temps réel est dépassé (pause UI comprise),
  -- on force l'arrêt de la recherche sur le meilleur coup déjà trouvé.
  h = (@horloge)!
  if not fini and h >= @echeance
    @recherche.stop = true
    fini, coup = @recherche\avancer 0
  if fini
    rappel = @rappel
    @rappel = nil
    @recherche = nil
    if rappel
      duree_ms = math.floor(h - @debut)
      -- Délai minimum : différer le rendu si la recherche a été plus rapide.
      if @delai_min > 0 and duree_ms < @delai_min
        reste = @delai_min - duree_ms
        action = -> @_rendre rappel, coup, duree_ms, reste
        @tache = action
        @_uim!\scheduleIn reste / 1000, action
      else
        @_rendre rappel, coup, duree_ms, 0
  else
    @programmer 0

-- Rend le coup au rappel et journalise la durée RÉELLE de recherche ainsi que
-- le délai ajouté (0 s'il n'y en a pas). Appelé immédiatement ou après
-- `delai_min` ; ne fait rien après fermeture ou annulation (tâche déplanifiée).
Adversaire._rendre = (rappel, coup, duree_ms, delai_ajoute) =>
  @tache = nil
  return if @ferme
  ok, logger = pcall require, "logger"
  if ok and logger
    msg = "adversaire : coup rendu en #{duree_ms} ms"
    msg ..= " (delai ajoute #{delai_ajoute} ms)" if delai_ajoute > 0
    logger.dbg msg
  rappel coup

-- Abandonne une réflexion en cours, sans rappel.
Adversaire.annuler = =>
  @recherche = nil
  @rappel = nil
  @_deprogrammer!
  true

Adversaire._deprogrammer = =>
  if @tache
    u = @_uim!
    u\unschedule @tache if u.unschedule
    @tache = nil
  true

-- Libère tout (processus moteur, tâches planifiées) ; idempotent.
Adversaire.fermer = =>
  @annuler!
  @ferme = true
  true

Adversaire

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
-- Options : `horloge` (fonction ms, injectable pour les tests) et `tranche`
-- (durée de calcul par tranche, en ms ; défaut 100).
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
    horloge: opts.horloge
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
  @recherche = Recherche.nouveau position, niveau: @niveau, horloge: h
  @debut = h!
  @echeance = @debut + @recherche.temps
  @programmer 0

-- Planifie la prochaine tranche. Aucune pause : `delai_ms` vaut 0 par défaut,
-- l'UIManager reprend la main entre deux tranches (une tranche = `@tranche` ms
-- de calcul) sans temps mort. L'API UIManager attend des SECONDES.
Adversaire.programmer = (delai_ms=0) =>
  @tache = @_uim!\scheduleIn delai_ms / 1000, -> @avancer_tranche!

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
      ok, logger = pcall require, "logger"
      logger.dbg("adversaire : coup rendu en", duree_ms, "ms") if ok and logger
      rappel coup
  else
    @programmer 0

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

-- adversaire.moon
-- Contrôleur d'adversaire à base de search.moon : exécute la recherche par
-- tranches (~25 ms) planifiées par l'UIManager, pour garder l'interface
-- réactive et permettre d'annuler/fermer une réflexion en cours.
--
-- Interface commune à tous les contrôleurs d'adversaire :
--   adv = Adversaire.nouveau {niveau: n, uim: ui}
--   adv\reflechir position, rappel   -- non bloquant ; rappel(coup) une fois, dans la boucle UIManager
--   adv\annuler!                     -- abandonne une réflexion, sans rappel
--   adv\fermer!                      -- libère tout ; idempotent
--
-- `position` est un objet jeu respectant le contrat de recherche de
-- search.moon (coups / jouer / annuler / evaluer / hachage / fini).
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
    tranche: opts.tranche or 25
  }, Adversaire

-- UIManager réel, requis paresseusement (permettra un faux dans les tests).
Adversaire._uim = =>
  @uim or= require "ui/uimanager"
  @uim

-- Lance une réflexion. `position` = objet jeu ; `rappel(coup)` est appelé une
-- seule fois quand la recherche aboutit (ou avec nil si la position est sans coup).
Adversaire.reflechir = (position, rappel) =>
  @annuler!
  @ferme = false
  @position = position
  @rappel = rappel
  @recherche = Recherche.nouveau position, niveau: @niveau
  @debut = os.clock!
  @programmer @tranche

-- `ms` est le budget de recherche en millisecondes (cf. `tranche`) ; l'API
-- UIManager, elle, attend des SECONDES : on convertit à l'appel.
Adversaire.programmer = (ms) =>
  @tache = @_uim!\scheduleIn ms / 1000, -> @avancer_tranche!

Adversaire.avancer_tranche = =>
  @tache = nil
  return if @ferme or not @recherche
  fini, coup = @recherche\avancer @tranche
  if fini
    rappel = @rappel
    @rappel = nil
    @recherche = nil
    if rappel
      duree_ms = math.floor((os.clock! - @debut) * 1000)
      ok, logger = pcall require, "logger"
      logger\dbg("adversaire : coup rendu en", duree_ms, "ms") if ok and logger
      rappel coup
  else
    @programmer @tranche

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
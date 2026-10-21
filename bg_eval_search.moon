-- bg_eval_search.moon
-- Évaluateur de positions pour les jeux de notre moteur (Dames, Checkers,
-- Othello, Latrunculorum, Rithmomachie) : le contrat commun décrit dans
-- bg_analyse, rendu à partir des scores à la racine de bg_search.
--
-- =========================================================================
-- Contrat
-- =========================================================================
--   ev = EvalSearch.nouveau {
--     uimanager = <UIManager>     -- optionnel (faux gestionnaire en test)
--     tranche = 100               -- ms de calcul entre deux rendus de boucle
--     niveau = 5 | profondeur = n  -- profondeur fixe de la recherche
--     echelle = <K>               -- échelle logistique du jeu (def.echelle_analyse)
--     coup_vers_brut = (coup, position) -> chaîne du journal
--   }
--   ev\evaluer demande, rappel     -- NON bloquant ; rappel(resultat) une fois
--     demande = {k, position = <objet respectant le contrat « jeu » de
--                bg_search, cf. def.position_ia>}
--   ev\annuler!                    -- abandonne l'évaluation, sans rappel
--   ev\fermer!                     -- idempotent
--
--   resultat = {
--     meilleur  = <coup brut du journal> | nil
--     wp        = probabilité de gain du JOUEUR AU TRAIT, dans [0,1]
--     second_wp = wp du deuxième meilleur coup, ou nil s'il n'y en a pas un
--     terminale = vrai | faux
--   }
--
-- Position terminale (`position\fin!` non nil) : AUCUNE recherche, `wp` = 1 si
-- le joueur au trait vient de gagner, 0 s'il est mat, 0,5 s'il est nulle,
-- `meilleur` et `second_wp` nil (cf. « Revue ciblée » du plan du lot 3).
--
-- `coup_vers_brut` est un crochet du `def` de chaque jeu (voir
-- docs/formats.md pour le format brut d'un coup) : il rend la chaîne que le
-- journal enregistre pour ce coup. Il est donc appelé avec le coup du MOTEUR
-- et l'objet `position` de la demande.
--
-- Le calcul est non bloquant : une tranche par `scheduleIn(0)` de l'UIManager,
-- comme `adversaire.moon` ; l'appel n'envoie aucun coup au jeu de la partie
-- (c'est la session d'analyse qui rejoue la partie), et `jouer`/`annuler` de
-- bg_search sont équilibrés coup par coup.
Analyse = require "bg_analyse"
Recherche = require "bg_search"
import sort from table

EvalSearch = {}
EvalSearch.__index = EvalSearch

EvalSearch.nouveau = (opts={}) ->
  setmetatable {
    uim: opts.uimanager
    tranche: opts.tranche or 100
    niveau: opts.niveau
    profondeur: opts.profondeur
    echelle: opts.echelle or 100
    coup_vers_brut: opts.coup_vers_brut
    horloge: opts.horloge
    recherche: nil
    demande: nil
    rappel: nil
    tache: nil
    pret: nil
    ferme: false
  }, EvalSearch

-- UIManager réel, résolu paresseusement (permet un double dans les tests).
EvalSearch.uim_reel = =>
  @uim or= require "ui/uimanager"
  @uim

-- Évalue une position et appelle `rappel(resultat)` UNE fois, dans la boucle
-- de l'UIManager (jamais pendant l'appel lui-même).
EvalSearch.evaluer = (demande, rappel) =>
  @annuler!
  @ferme = false
  @demande = demande
  @rappel = rappel
  position = demande.position
  f = position\fin!
  if f != nil
    -- Position terminale : résultat PRÊT, rendu dans la boucle comme les
    -- autres (jamais pendant l'appel), sans aucune recherche.
    @pret = {
      meilleur: nil
      wp: if f > 0 then 1 elseif f < 0 then 0 else 0.5
      second_wp: nil
      terminale: true
    }
    @programmer!
    return true
  @pret = nil
  @recherche = Recherche.scores_nouveau position, {
    niveau: @niveau
    profondeur: @profondeur
    horloge: @horloge
    -- seuls le meilleur et le deuxième meilleur score sont rendus : on peut
    -- élaguer entre les coups de la racine (fenêtre (alpha, +INF)), le gain
    -- est alors bien plus grand qu'en fenêtre pleine.
    elaguer: true
  }
  @programmer!
  true

-- Planifie la tranche suivante dans la boucle de l'UIManager (délai nul : pas
-- de temps mort entre deux tranches, l'interface reste réactive).
EvalSearch.programmer = =>
  @tache = -> @avancer_tranche!
  (@uim_reel!)\scheduleIn 0, @tache

EvalSearch.avancer_tranche = =>
  @tache = nil
  return if @ferme
  if @pret
    -- Résultat terminal DÉJÀ construit par `evaluer` : il est rendu tel quel.
    -- (Le passer à `rendre`, qui attend une LISTE de scores, le prenait pour
    -- une position sans coup et rendait toujours wp 0,5, même perdue/gagnée.)
    pret, @pret = @pret, nil
    rappel = @rappel
    @rappel = nil
    rappel pret if rappel and not @ferme
    return
  return unless @recherche
  fini, scores = @recherche\avancer_scores @tranche
  if fini
    @recherche = nil
    @rendre scores
  else
    @programmer!

-- Traduit la liste de scores en résultat commun. Tri décroissant : à score
-- égal, l'ordre de génération est conservé (les ex æquo n'ont pas d'ordre
-- signifiant, mais le résultat reste déterministe).
EvalSearch.rendre = (scores) =>
  rappel = @rappel
  @rappel = nil
  return unless rappel and not @ferme
  tri = [s for s in *(scores or {})]
  sort tri, (a, b) -> a.score > b.score
  -- Aucun coup légal alors que la position n'est pas terminale : rien à
  -- comparer, on la déclare nulle plutôt que de rendre un `meilleur` vide.
  return rappel {meilleur: nil, wp: 0.5, second_wp: nil, terminale: true} if #tri == 0
  meilleur = tri[1]
  -- Appel en FONCTION SIMPLE (`self.coup_vers_brut`, pas `@coup_vers_brut`) :
  -- le crochet du def ne doit pas recevoir l'évaluateur comme premier argument.
  rappel {
    meilleur: self.coup_vers_brut meilleur.coup, @demande.position
    wp: Analyse.wp_depuis_score meilleur.score, @echelle
    second_wp: if #tri > 1
      Analyse.wp_depuis_score tri[2].score, @echelle
    else
      nil
    terminale: false
  }

-- Abandonne l'évaluation en cours, sans rappel.
EvalSearch.annuler = =>
  @recherche = nil
  @pret = nil
  @rappel = nil
  @deprogrammer!
  true

EvalSearch.deprogrammer = =>
  if @tache
    u = @uim_reel!
    u\unschedule @tache if u.unschedule
    @tache = nil
  true

-- Libère tout ; idempotent. Une évaluation peut repartir ensuite (la session
-- d'analyse évalue les positions les unes après les autres).
EvalSearch.fermer = =>
  @annuler!
  @ferme = true
  true

EvalSearch
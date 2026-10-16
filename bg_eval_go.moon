-- bg_eval_go.moon
-- Évaluateur de positions de GO pour la session d'analyse (bg_analyse). Le
-- contrat est EXACTEMENT celui décrit en tête de `bg_eval_search.moon` : ce
-- module en est l'implémentation MCTS, l'autre celle en recherche par
-- `bg_search` (que le Go ne parle pas : une position `AiGo` n'a ni `fin!`,
-- ni `jouer`, ni `evaluer!`, ni `hachage!` — cf. rapport du lot 5).
--
-- =========================================================================
-- Contrat
-- =========================================================================
--   ev = EvalGo.nouveau {
--     uimanager = <UIManager>     -- optionnel (faux gestionnaire en test)
--     tranche = 100               -- ms de calcul entre deux rendus de boucle
--     budget_ms = 300             -- budget TOTAL d'une position (voir plus bas)
--     niveau = 5                  -- niveau MCTS (inutilisé si budget_ms)
--     echelle = 6.5               -- échelle logistique du jeu (def.echelle_analyse)
--     coup_vers_brut = (coup, position) -> chaîne du journal
--     moteur = (position, niveau, horloge) -> moteur   -- option (test)
--     horloge = fonction sans argument (ms)            -- option (test)
--   }
--   ev\evaluer demande, rappel     -- NON bloquant ; rappel(resultat) une fois
--     demande = {k, position = <un `AiGo.nouveau`, cf. def.position_ia>}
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
-- =========================================================================
-- Ce que fait l'évaluation
-- =========================================================================
-- Le MCTS `ai_go` (`AiGo.moteur position, niveau, horloge`, `avancer ms` ->
-- false | true, coup) est conduit par tranches de `tranche` ms, exactement
-- comme le fait `bg_eval_search` avec `bg_search`.
--
-- * SCORE : la marge de points chinois du joueur AU TRAIT après le coup
--   (`Moteur.classement` : `moyenne` = VW/NV x taille, c'est-à-dire la même
--   unité que `ai_go.score_surface`, komi compris, et déjà du point de vue du
--   joueur de la racine). `wp = Analyse.wp_depuis_score moyenne, echelle` :
--   l'unité est donc la MARGE en points, celle de `def.echelle_analyse`
--   (6,5, mesurée par test/echelle_go.moon) — aucune valeur inventée.
-- * MEILLEUR : le coup le plus VISITÉ à la racine, à égalité la meilleure
--   moyenne (même règle que `Moteur.meilleur_coup`), rendu par le crochet
--   `coup_vers_brut` du `def` ("pass" pour le coup 0).
-- * TERMINALE : le Go n'a pas de mat. La partie est finie quand les deux
--   camps ont passé ; la position expose alors `adversaire_a_passe` ET n'a
--   plus aucun coup de pierre légal (`position\coups`, où la passe 0 est
--   toujours en dernier : une liste d'un seul élément). Aucun moteur n'est
--   alors lancé : `wp` vaut la logistique de la marge du plateau.
--   Le cas « le MCTS choisit de passer » (toutes les cases libres sont des
--   yeux et le joueur mène : `Moteur.doit_passer`) n'est PAS une fin de
--   partie : `meilleur` vaut alors "pass", avec le wp de la marge.
-- * DÉGRADATION : aucun coup à la racine (arbre vide) => `meilleur` "pass",
--   `wp` celui de la marge. L'appel NE PLANTE JAMAIS.
--
-- =========================================================================
-- Budget
-- =========================================================================
-- `budget_ms` est un budget TOTAL par position, et il est transmis au moteur
-- en écrivant `moteur.temps` (le moteur s'en sert comme échéance) : les
-- tranches restent courtes (`tranche`), donc l'interface reste réactive.
-- Mesure (`ai_go` 9x9, 2 s de budget : 11 648 itérations, soit ~0,17 ms par
-- itération sur cette machine de bureau) : le budget de 300 ms laisse ~1 700
-- simulations, de quoi départager les coups de la racine ; 60 positions
-- s'analysent donc en ~20 s, l'ordre de grandeur du reste de la session
-- (rejeu + tri + courbe). Les trois valeurs couvrent les trois tailles du jeu
-- (une itération 19x19 coûte bien plus cher) ; le budget est BORNÉ par
-- construction, contrairement au temps du niveau de jeu.
Analyse = require "bg_analyse"
AiGo = require "ai_go"
import sort from table

-- Budget total par position, en ms, par taille de goban. Mesuré (voir
-- l'en-tête) : ~1 700 simulations en 9x9 pour 300 ms.
BUDGETS = {[9]: 300, [13]: 500, [19]: 800}
BUDGET_DEFAUT = 300

-- Reconstruit le plateau 2D (plateau[y][x], comme `bg_go`) d'une position
-- `AiGo`, qui ne stocke qu'un tableau PLAT ; la position n'est pas modifiée.
vers_2d = (position) ->
  P, n = position.p, position.taille
  return {} unless P and n
  lignes = {}
  for y = 1, n
    ligne = {}
    for x = 1, n
      ligne[x] = P[(y - 1) * n + x]
    lignes[y] = ligne
  lignes

EvalGo = {}
EvalGo.__index = EvalGo
EvalGo.BUDGETS = BUDGETS

EvalGo.nouveau = (opts={}) ->
  echelle = opts.echelle or 6.5
  setmetatable {
    uim: opts.uimanager
    tranche: opts.tranche or 100
    budget_ms: opts.budget_ms
    niveau: opts.niveau
    echelle: echelle
    coup_vers_brut: opts.coup_vers_brut
    fabrique: opts.moteur or AiGo.moteur
    horloge: opts.horloge
    moteur: nil
    demande: nil
    rappel: nil
    tache: nil
    pret: nil
    ferme: false
  }, EvalGo

-- UIManager réel, résolu paresseusement (permet un double dans les tests).
EvalGo.uim_reel = =>
  @uim or= require "ui/uimanager"
  @uim

-- Budget retenu pour cette position : le `budget_ms` de l'instance, sinon
-- celui de la taille du goban, sinon le défaut.
EvalGo.budget = =>
  return @budget_ms if @budget_ms
  n = @demande and @demande.position and @demande.position.taille
  BUDGETS[n] or BUDGET_DEFAUT

-- Marge de points chinois de la position, DU POINT DE VUE DU JOUEUR AU TRAIT
-- (`ai_go.score_surface` rend le camp 1 positif : elle est donc inversée quand
-- c'est le camp 2 qui joue). Le plateau n'est jamais modifié ; nil si la
-- position n'en expose pas.
EvalGo.marge = (position) ->
  return nil unless position
  m = AiGo.marge position
  return nil unless m
  if position.joueur == 2 then -m else m

-- wp d'une marge de points, ramené dans [0,1] (la logistique l'y est déjà,
-- la borne n'est là que pour une marge absente : nulle = position nulle).
EvalGo.wp_marge = (marge) =>
  Analyse.wp_depuis_score (marge or 0), @echelle

-- Évalue une position et appelle `rappel(resultat)` UNE fois, dans la boucle
-- de l'UIManager (jamais pendant l'appel lui-même).
EvalGo.evaluer = (demande, rappel) =>
  @annuler!
  @ferme = false
  @demande = demande
  @rappel = rappel
  position = demande.position
  -- Fin de partie : l'adversaire a passé ET il ne reste aucun coup de pierre
  -- (la liste des coups légaux ne contient alors que la passe 0).
  if position and position.adversaire_a_passe and #position\coups! <= 1
    @pret = {
      meilleur: nil
      wp: @wp_marge self.marge position
      second_wp: nil
      terminale: true
    }
    @programmer!
    return true
  @pret = nil
  -- Position dupliquée AVANT toute recherche : la session d'analyse rejoue
  -- la partie entre deux évaluations, or `AiGo.moteur` lit (et simule sur) le
  -- plateau de la position.
  travail = if type(position) == "table" and position.taille
    AiGo.nouveau {
      taille: position.taille
      plateau: vers_2d position
      joueur: position.joueur
      vues: position.vues
      komi: position.komi
      graine: position.graine
      adversaire_a_passe: position.adversaire_a_passe
    }
  else
    position
  @moteur = self.fabrique travail, @niveau, @horloge
  if @moteur
    -- Budget borné : l'échéance du moteur est notre budget, pas le temps du
    -- niveau de jeu.
    @moteur.temps = @budget!
  @programmer!
  true

-- Planifie la tranche suivante dans la boucle de l'UIManager (délai nul :
-- l'interface reste réactive).
EvalGo.programmer = =>
  @tache = -> @avancer_tranche!
  (@uim_reel!)\scheduleIn 0, @tache

EvalGo.avancer_tranche = =>
  @tache = nil
  return if @ferme
  if @pret
    @rendre_pret!
    return
  return unless @moteur
  fini = @moteur\avancer @tranche
  if fini
    @rendre @classement!
  else
    @programmer!

-- Liste des coups de la racine, triée comme `meilleur_coup` : le plus
-- VISITÉ d'abord, à égalité la meilleure moyenne ; la passe (0) est écartée
-- (elle n'est jamais dans l'arbre). La liste peut être VIDE (arbre non
-- développé : voir `EvalGo.rendre`).
EvalGo.classement = =>
  liste = [e for e in *(@moteur\classement!) when e.coup != 0]
  moyenne = (e) -> e.moyenne or -1e18
  sort liste, (a, b) ->
    if a.visites != b.visites
      a.visites > b.visites
    else
      moyenne(a) > moyenne(b)
  liste

-- Fin de partie : le résultat est PRÊT, il ne reste qu'à le rendre dans la
-- boucle (jamais pendant l'appel), comme les autres.
EvalGo.rendre_pret = =>
  pret, @pret = @pret, nil
  rappel = @rappel
  @rappel = nil
  rappel pret if rappel and not @ferme
  true

-- Traduit le classement de la racine en résultat commun. Référence
-- conventionnelle : `self.coup_vers_brut` (FONCTION SIMPLE, jamais
-- `@coup_vers_brut` qui injecterait l'évaluateur comme premier argument).
EvalGo.rendre = (liste) =>
  rappel = @rappel
  @rappel = nil
  @moteur = nil
  return unless rappel and not @ferme
  position = @demande.position
  wp_de = (e) -> @wp_marge e and e.moyenne
  if not liste or #liste == 0
    -- Arbre vide (le moteur a décidé de passer, ou aucun coup de pierre
    -- n'est légal) : on annonce quand même la passe, avec le wp de la marge.
    return rappel {
      meilleur: self.coup_vers_brut 0, position
      wp: @wp_marge self.marge position
      second_wp: nil
      terminale: false
    }
  meilleur = liste[1]
  rappel {
    meilleur: self.coup_vers_brut meilleur.coup, position
    wp: wp_de meilleur
    second_wp: if #liste > 1 then wp_de liste[2] else nil
    terminale: false
  }

-- Abandonne l'évaluation en cours, sans rappel.
EvalGo.annuler = =>
  @moteur = nil
  @pret = nil
  @rappel = nil
  @deprogrammer!
  true

EvalGo.deprogrammer = =>
  if @tache
    u = @uim_reel!
    u\unschedule @tache if u.unschedule
    @tache = nil
  true

-- Libère tout ; idempotent. Une évaluation peut repartir ensuite (la session
-- d'analyse évalue les positions les unes après les autres).
EvalGo.fermer = =>
  @annuler!
  @ferme = true
  true

EvalGo
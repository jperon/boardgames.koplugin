-- bg_analyse_ui.moon
-- Session d'analyse d'une partie (lot 3, tâche 21) : la partie est rejouée
-- position par position sous instantané, chaque position est confiée à un
-- évaluateur asynchrone, puis les coups sont classés, la courbe de domination
-- tracée, et la visionneuse s'ouvre sur les annotations.
--
-- =========================================================================
-- API
-- =========================================================================
--   session = AnalyseUi.lancer base, partie, opts  -> session | nil, erreur
--     base   : instance de plateau (bg_plateau) ; seuls `base.def` et ses
--              crochets sont utilisés (contrat de bg_plateau).
--     partie : table bg_partie ; `partie.coups` (coups BRUTS, cf.
--              docs/formats.md) est la liste analysée. `partie.chemin`
--              (option) est le chemin de l'archive : le cache d'analyse est
--              alors écrit à côté.
--     opts.evaluateur  (option) : instance respectant le contrat commun de
--              bg_analyse (`evaluer`, `annuler`, `fermer`), ou FABRIQUE
--              (fonction -> évaluateur). Sans lui le choix est automatique :
--              Stockfish aux échecs (`EvalUci`), notre moteur de recherche
--              ailleurs (`EvalSearch`).
--     opts.uimanager   (option) : UIManager injectable (test/faux_uimanager).
--              Tout passe par `scheduleIn` : jamais d'appel bloquant.
--     opts.horloge     (option) : horloge injectable en MILLIsecondes
--              (fonction -> nombre), servant à limiter le rafraîchissement du
--              titre du dialogue de progression. Sans elle : `ui/time` de
--              KOReader (monotone), sinon un repli `os.time`/`os.clock`.
--     opts.progression (option) : fonction (k, n) appelée à chaque position.
--     opts.fin         (option) : fonction (resultat|nil, erreur), appelée
--              une seule fois en sortie (résultat, annulation ou erreur) ;
--              les deux arguments à nil signifient « annulé ».
--     opts.forcer      (option) : ignore le cache et réévalue tout.
--
-- Fond d'analyse en arrière-plan (`base.fond`, champ posé par la base, peut
-- être nil) : si `partie.coups` est EXACTEMENT le journal de la partie en
-- cours (`def.coups!`), les évaluations déjà publiées par le Fond sont
-- réutilisées. Fond complet : la session se termine tout de suite, sans aucun
-- rejeu, sans aucune évaluation et sans dialogue de progression. Fond partiel :
-- seules les positions manquantes sont rejouées et évaluées. Tout autre cas
-- (archive, journal différent, Fond absent) : comportement inchangé.
--
-- La session rend la main IMMÉDIATEMENT : chaque position est replanifiée
-- dans la boucle de l'UIManager et l'évaluateur rend son résultat par un
-- rappel. `session\annuler!` interrompt l'analyse en cours.
--
--   session.resultat : {annotations = [...], domination = [...], points = ...}
--              `points` est la liste des indices de POINT de la courbe : le
--              point d'un coup est la position APRÈS ce coup, donc k + 1.
--   session.evals    : résultats bruts de l'évaluateur (une entrée par
--              position, base 1) ; session.k le nombre de positions évaluées.
--
-- La partie en cours est restituée EXACTEMENT (`def.importer` de l'instantané
-- pris au lancement) dans TOUS les cas : fin, annulation, erreur, exception
-- capturée par pcall.
--
-- =========================================================================
-- Cache d'analyse
-- =========================================================================
-- Deux fichiers à côté de l'archive (ou dans le dossier du jeu pour une partie
-- en cours) :
--   <X>.analyse      le résultat sérialisé (`Analyse.serialiser`, bg_analyse)
--   <X>.analyse.sig  la signature du journal analysé
-- Le cache n'est relu que si les DEUX sont lisibles et que la signature
-- correspond exactement à la liste des coups : un journal modifié (ou un
-- cache tronqué, corrompu, d'un autre format) invalide la reprise.
import concat from table

Analyse = require "bg_analyse"
Archive = require "bg_archive"

AnalyseUi = {}

AnalyseUi.suffixe_cache = ".analyse"
AnalyseUi.suffixe_signature = ".sig"
AnalyseUi.entete_signature = "bg-analyse-sig 1"

-- Délai minimal (ms) entre deux mises à jour du titre du dialogue de
-- progression. Les positions avancent dans la boucle de l'UIManager (une par
-- tick) et peuvent donc défiler bien plus vite qu'un rafraîchissement e-ink :
-- reconstruire le dialogue à chaque position (l'ancien comportement) détruisait
-- la cible tactile entre le `close` et le `show` et provoquait un rafraîchissement
-- à chaque fois. On ne reconstruit plus le dialogue, on ne met à jour son titre
-- qu'au plus une fois par ce délai, et seulement s'il a changé.
AnalyseUi.pas_titre_ms = 500

-- Chemin du cache d'une partie : à côté de l'archive si la partie en possède
-- un (`partie.chemin`, rempli par Archive.lister), sinon dans le dossier du
-- jeu (<datadir>/bg_parties/<jeu>/en_cours.analyse) pour la partie en cours.
AnalyseUi.chemin_cache = (partie) ->
  chemin = partie and partie.chemin
  if chemin and #tostring(chemin) > 0
    "#{chemin}#{AnalyseUi.suffixe_cache}"
  else
    "#{Archive.dossier (partie and partie.jeu) or "inconnu"}/en_cours#{AnalyseUi.suffixe_cache}"

AnalyseUi.chemin_signature = (partie) ->
  "#{AnalyseUi.chemin_cache partie}#{AnalyseUi.suffixe_signature}"

-- Signature du journal : empreinte de la liste des coups bruts jointe. Elle
-- change dès qu'un coup est ajouté, retiré ou modifié.
AnalyseUi.signature = (coups) ->
  liste = coups or {}
  texte = concat [tostring c for c in *liste], "|"
  h = 0
  for i = 1, #texte
    h = (h * 31 + texte\byte(i)) % 2147483647
  "#{AnalyseUi.entete_signature} #{#liste} #{h}"

lire_fichier = (chemin) ->
  f = io.open chemin, "r"
  return nil unless f
  texte = f\read "*a"
  f\close!
  texte

ecrire_fichier = (chemin, texte) ->
  dossier = chemin\match "^(.*)/[^/]*$"
  os.execute "mkdir -p \"#{dossier}\"" if dossier and #dossier > 0
  f, err = io.open chemin, "w"
  return nil, tostring(err or "écriture impossible") unless f
  f\write texte
  f\close!
  true

-- Résultat en cache, ou nil + raison (absent, illisible, journal différent).
-- Le texte est relu par `Analyse.parser` : un fichier tronqué ou d'un autre
-- format vaut « cache absent », jamais une erreur fatale.
AnalyseUi.cache_lire = (partie, coups) ->
  texte = lire_fichier AnalyseUi.chemin_cache partie
  return nil, "aucun cache" unless texte and #texte > 0
  resultat = Analyse.parser texte
  return nil, "cache illisible" unless resultat
  trouvee = lire_fichier AnalyseUi.chemin_signature partie
  return nil, "signature absente" unless trouvee
  trouvee = trouvee\gsub "%s+$", ""
  return nil, "journal modifié" if trouvee ~= AnalyseUi.signature(coups)
  resultat

-- Écrit le résultat et sa signature. Renvoie le chemin du cache, ou nil + erreur.
AnalyseUi.cache_ecrire = (partie, coups, resultat) ->
  chemin = AnalyseUi.chemin_cache partie
  ok, err = ecrire_fichier chemin, Analyse.serialiser resultat
  return nil, err unless ok
  ecrire_fichier (AnalyseUi.chemin_signature partie), AnalyseUi.signature(coups)
  chemin

-- Points de la courbe : le point d'un coup est la position APRÈS ce coup.
points_de = (annotations) ->
  [{k: a.k + 1, classe: a.classe} for a in *(annotations or {})]

-- =========================================================================
-- Analyse en arrière-plan (Fond)
-- =========================================================================
-- Vrai si deux listes de coups bruts sont EXACTEMENT les mêmes : même longueur
-- et même élément à chaque rang (comparaison un par un).
memes_coups = (a, b) ->
  return false unless a and b
  return false unless #a == #b
  for i = 1, #a
    return false unless a[i] == b[i]
  true

-- Vrai si le Fond publie au moins un matériel : sans lui la classe
-- « brillant » n'a pas de sens (même si le jeu n'expose pas `materiel`).
fond_a_materiel = (pre) ->
  return false unless pre
  for _, m in pairs pre.materiaux or {}
    return true if m ~= nil
  false

-- Évaluations déjà publiées par le Fond pour la liste `coups`, ou nil.
-- Réutilisables UNIQUEMENT si `coups` est exactement le journal de la partie EN
-- COURS : une archive, ou un journal différent, n'a rien à voir avec ce que le
-- Fond a calculé. Les crochets du Fond et du `def` sont appelés sous `pcall` :
-- un Fond muet, incomplet ou absent ne fait jamais échouer l'analyse.
AnalyseUi.evals_fond = (base, def, coups) ->
  fond = base and base.fond
  return nil unless fond and fond.evals_pour
  ok_j, journal = pcall (-> def.coups!)
  return nil unless ok_j and type(journal) == "table"
  return nil unless memes_coups coups, journal
  -- Appel en MÉTHODE (`\evals_pour`) : le double du test et le vrai Fond
  -- attendent `self` en premier argument, comme tout objet du projet.
  ok_f, pre = pcall (-> fond\evals_pour coups)
  (ok_f and pre) or nil

-- =========================================================================
-- Choix de l'évaluateur
-- =========================================================================
-- Aux échecs : Stockfish. Sans binaire, aucune analyse n'est possible et on
-- le dit (l'appelant n'ouvre rien). Pour un jeu qui fournit son propre
-- évaluateur (`def.evaluateur_analyse`, cf. `bg_eval_go` pour le Go) : ce
-- crochet. Partout ailleurs : notre moteur de recherche, à l'échelle et à la
-- profondeur calibrées du jeu.
--
-- FABRIQUE DIRECTE : elle construit l'instance RÉELLE, celle qui a besoin
-- d'un UIManager pour avancer. Elle est appelée DANS LE PROCESSUS FILS par
-- `bg_eval_fork`, avec l'ordonnanceur local du fils (ou dans le processus
-- courant quand le fork est impossible ou désactivé).
AnalyseUi.fabrique_directe = (base, opts, uimanager) ->
  opts or= {}
  def = (base and base.def) or {}
  -- Crochet du jeu : appelé en FONCTION SIMPLE (options en table, pas de
  -- self). Un jeu sans crochet suit le chemin historique ci-dessous.
  if type(def.evaluateur_analyse) == "function"
    ok_g, ev_g = pcall def.evaluateur_analyse, {
      uimanager: uimanager
      def: def
      base: base
      opts: opts
    }
    return ev_g if ok_g and ev_g
    return nil, "évaluateur du jeu indisponible"
  if def.nom == "chess"
    Uci = require "bg_uci"
    return nil, "Stockfish introuvable" unless Uci.localiser_binaire!
    EvalUci = require "bg_eval_uci"
    EvalUci.nouveau {uimanager: uimanager}
  else
    EvalSearch = require "bg_eval_search"
    EvalSearch.nouveau {
      uimanager: uimanager
      echelle: def.echelle_analyse
      coup_vers_brut: def.coup_vers_brut
      profondeur: def.profondeur_analyse or 4
    }

-- Évaluateur d'analyse, DÉPORTÉ dans un processus fils (`bg_eval_fork`) :
-- pendant l'analyse d'une partie — en cours (`bg_analyse_fond`) comme au
-- chargement d'une ancienne partie (`AnalyseUi.lancer`) — le calcul ne tourne
-- jamais dans le processus de l'interface, qui reste donc réactive même sur
-- les positions lentes (MCTS du Go, recherche profonde des autres jeux,
-- poignée de main du moteur UCI des échecs).
--
-- Une instance (ou une fabrique) INJECTÉE par l'appelant est prise telle
-- quelle, sans déport : c'est la couture des tests, et le moyen de revenir au
-- calcul en mémoire si besoin. `opts.deporte: false` fait de même pour
-- l'évaluateur construit ici.
AnalyseUi.creer_evaluateur = (base, opts) ->
  opts or= {}
  def = (base and base.def) or {}
  injecte = opts.evaluateur
  if injecte ~= nil
    -- Une instance est prise telle quelle ; une fabrique est appelée (elle
    -- reçoit la base et les options, comme les vrais constructeurs).
    return injecte if type(injecte) ~= "function"
    ok, ev = pcall injecte, base, opts
    return ev if ok and ev
    return nil, "évaluateur indisponible"
  -- Binaire Stockfish cherché AVANT le fork : le message d'erreur doit arriver
  -- tout de suite, sans aller-retour par le processus fils.
  if def.nom == "chess" and type(def.evaluateur_analyse) != "function"
    Uci = require "bg_uci"
    return nil, "Stockfish introuvable" unless Uci.localiser_binaire!
  fabrique = (uimanager) -> AnalyseUi.fabrique_directe base, opts, uimanager
  if opts.deporte == false
    ev, err = fabrique opts.uimanager
    return ev if ev
    return nil, err
  ForkEval = require "bg_eval_fork"
  ForkEval.nouveau {
    fabrique: fabrique
    uimanager: opts.uimanager
    limite_ms: opts.limite_ms
  }

-- UIManager injectable, sinon le module de KOReader, sinon nil.
resoudre_uim = (opts) ->
  return opts.uimanager if opts and opts.uimanager
  ok, u = pcall require, "ui/uimanager"
  (ok and u) or nil

-- =========================================================================
-- Session
-- =========================================================================
Session = {}
Session.__index = Session

-- Trait par défaut (un jeu sans crochet `joueur_au_trait`) : alternance.
trait_par_defaut = (k) -> if k % 2 == 0 then 1 else 2

Session.nouveau = (champs) ->
  partie = champs.partie or {}
  materiaux = if champs.avec_materiel then {} else nil
  s = {
    base: champs.base
    def: champs.def
    partie: partie
    -- Liste recopiée : l'analyse ne modifie jamais la partie reçue.
    coups: [c for c in *(partie.coups or {})]
    opts: champs.opts or {}
    evaluateur: champs.evaluateur
    uim: champs.uim
    snap: champs.snap
    en_cache: champs.en_cache or false
    -- Évaluations déjà publiées par le Fond (nil si rien à réutiliser).
    pre: champs.pre or nil
    n: #(partie.coups or {})
    k: 0
    evals: {}
    -- Trait et matériel sont CAPTURÉS pendant le rejeu : après la restitution
    -- de la partie en cours, le jeu ne sait plus répondre pour la position k.
    traits: {}
    materiaux: materiaux
    casse_materiel: false
    tache: nil
    dialog: nil
    -- Titre actuellement affiché et horodatage (ms) de sa dernière mise à jour.
    titre_affiche: nil
    titre_ms: nil
    -- Horloge en ms (paresseuse : `opts.horloge`, sinon `ui/time`, sinon repli).
    fn_horloge: nil
    fini: false
    annule: false
    restaure: false
    erreur: nil
    resultat: nil
  }
  setmetatable s, Session
  s

-- Replanifie l'étape suivante dans la boucle de l'UIManager (délai nul : la
-- session avance au prochain rendu, l'interface reste réactive).
Session.planifier = =>
  @deprogrammer!
  @tache = -> @etape!
  @uim\scheduleIn 0, @tache if @uim
  true

Session.deprogrammer = =>
  if @tache and @uim and @uim.unschedule
    @uim\unschedule @tache
  @tache = nil
  true

-- Message de progression « Analyse… k / N » (fenêtre MODALE, comme
-- bg_parties_ui) avec un bouton Annuler.
--
-- Le dialogue est créé UNE seule fois, puis conservé : il n'est refermé qu'en
-- sortie de session (`fermer_progression`). Le recréer à chaque position (le
-- comportement d'avant) détruisait puis réinsérait la fenêtre dans la pile de
-- l'UIManager (`UIManager:close` puis `UIManager:show`, uimanager.lua:290 et
-- 229) : entre les deux, la cible tactile disparaissait et un tap pouvait
-- tomber sur le plateau ; de plus chaque recréation forçait un rafraîchissement
-- e-ink. On ne fait que mettre à jour le titre EN PLACE.
--
-- `opts.progression` est appelé à CHAQUE position, comme avant.
Session.afficher_progression = =>
  session = @
  titre = "Analyse… #{@k} / #{@n}"
  if @dialog
    -- Dialogue déjà affiché : on ne le recrée PAS, on ne met à jour son titre
    -- que si le texte a changé ET si le délai `pas_titre_ms` est écoulé.
    if @titre_affiche != titre and @titre_doit_rafraichir!
      @maj_titre titre
  else
    ok, ButtonDialog = pcall require, "ui/widget/buttondialog"
    if ok and ButtonDialog
      @dialog = ButtonDialog\new {
        title: titre
        modal: true
        -- Une LIGNE de boutons (boutons = liste de lignes, cf. bg_parties_ui).
        buttons: {
          {{text: "Annuler", callback: -> session\annuler!}}
        }
      }
      @uim\show @dialog if @uim and @uim.show
      @titre_affiche = titre
      @titre_ms = @maintenant!
  if @opts.progression
    pcall @opts.progression, @k, @n
  true

-- Horloge en millisecondes : `opts.horloge` injectable (tests), sinon `ui/time`
-- de KOReader (monotone, cf. ui/time.lua:300 `time.now`), sinon un repli
-- `os.time`/`os.clock` (tests purs). Même idiom que `adversaire.moon`.
Session.maintenant = =>
  return (@fn_horloge)! if @fn_horloge
  injecte = @opts and @opts.horloge
  if injecte
    @fn_horloge = injecte
  else
    ok, time = pcall require, "ui/time"
    if ok and time and time.now and time.to_ms
      @fn_horloge = -> time.to_ms time.now!
    else
      @fn_horloge = -> os.time! * 1000 + (os.clock! % 1) * 1000
  (@fn_horloge)!

-- Vrai si le délai minimal depuis la dernière mise à jour du titre est écoulé.
Session.titre_doit_rafraichir = =>
  @titre_ms == nil or (@maintenant! - @titre_ms) >= AnalyseUi.pas_titre_ms

-- Met à jour le titre EN PLACE. `ButtonDialog:setTitle` est l'API publique de
-- KOReader (frontend/ui/widget/buttondialog.lua:321-325) : elle pose
-- `self.title`, reconstruit le widget (`reinit` -> `free` + `init`) et demande
-- un rafraîchissement, SANS retirer le dialogue de la pile de l'UIManager : la
-- cible tactile reste la même. Si `setTitle` manque (ancienne version), on ne
-- recrée rien : le bouton Annuler reste opérationnel, seul le compteur peut
-- stagner (d'où le `return` avant `@titre_affiche`).
Session.maj_titre = (titre) =>
  d = @dialog
  return true unless d and d.setTitle
  if pcall -> d\setTitle titre
    @titre_affiche = titre
    @titre_ms = @maintenant!
  true

Session.fermer_progression = =>
  if @dialog and @uim and @uim.close
    @uim\close @dialog
  @dialog = nil
  @titre_affiche = nil
  @titre_ms = nil
  true

-- -- Boucle d'analyse --------------------------------------------------------
Session.demarrer = =>
  @planifier!
  true

-- Recopie dans les champs de la session les évaluations du Fond : ni rejeu du
-- préfixe, ni appel à l'évaluateur. Sans argument, toute la session est servie
-- (fond complet) ; `debut, fin` ne recopient que les positions début-1 à fin-1.
Session.servir_fond = (debut, fin) =>
  return true unless @pre
  i = debut or 1
  fin or= @n + 1
  while i <= fin
    ev = @pre.evals[i]
    break unless ev
    @evals[i] = ev
    @traits[i] = @pre.traits[i]
    @materiaux[i] = @pre.materiaux[i] if @materiaux
    i += 1
  true

-- Une position : rejeu du préfixe, lecture des crochets, évaluation, puis
-- attente du rappel (qui reprogramme l'étape suivante).
Session.etape = =>
  @tache = nil
  return true if @fini or @annule
  if @k > @n
    @terminer!
    return true
  -- Position déjà évaluée par le Fond : on recopie son résultat, sans rejouer
  -- le préfixe et sans déranger l'évaluateur.
  if @pre and @pre.evals[@k + 1] ~= nil
    @servir_fond @k + 1, @k + 1
    @k += 1
    @planifier!
    return true
  unless @def.rejouer
    @abandonner "Analyse interrompue : rejeu coup par coup indisponible pour ce jeu"
    return false
  prefixe = [c for i, c in ipairs @coups when i <= @k]
  -- La config de la partie ARCHIVÉE est transmise (signature `def.rejouer
  -- liste, config` de bg_plateau, comme la visionneuse) : un jeu dont la
  -- position initiale en dépend (taille du Go, carte de Traversal) rejouerait
  -- sinon sur la position courante, et l'analyse abandonnerait en silence.
  ok, rejoue = pcall (-> @def.rejouer prefixe, @partie.config)
  unless ok
    @abandonner "Analyse interrompue : rejeu impossible (#{tostring rejoue})"
    return false
  if rejoue == false
    coup = if @k > 0 then @coups[@k] else nil
    @abandonner "Analyse interrompue : coup n°#{@k} illégal (#{tostring coup})"
    return false
  @capturer_etat!
  @afficher_progression!
  position = if @def.position_ia then @def.position_ia! else nil
  demande = {k: @k, coups_uci: prefixe, position: position}
  -- Rappel en flèche FINE : l'évaluateur l'appelle en fonction simple, et la
  -- session est capturée dans la fermeture ( jamais de `=>` ici ).
  session = @
  repondre = (r, err) ->
    ok_r, err_r = pcall (-> session\recevoir r, err)
    session\abandonner "Analyse interrompue : #{tostring err_r}" unless ok_r
  ok_e, rendu, err_e = pcall (-> @evaluateur\evaluer demande, repondre)
  unless ok_e
    @abandonner "Analyse interrompue : #{tostring rendu}"
    return false
  if rendu == false or (rendu == nil and err_e ~= nil)
    @abandonner "Évaluation impossible : #{err_e or "l'évaluateur n'a pas démarré"}"
    return false
  -- On attend le rappel : rien n'est fait ici, la suite est reprogrammée.
  true

-- Traits et matériel de la position courante (k coups alloués), tant que les
-- crochets existent et répondent.
Session.capturer_etat = =>
  @traits[@k + 1] = if @def.joueur_au_trait then @def.joueur_au_trait! else trait_par_defaut @k
  if @def.materiel and @materiaux and not @casse_materiel
    ok1, v1 = pcall (-> @def.materiel @k, 1)
    ok2, v2 = pcall (-> @def.materiel @k, 2)
    if ok1 and ok2
      -- Joueur 1 en case 1, joueur 2 en case 2 : (k, joueur) suffit.
      @materiaux[@k + 1] = {v1, v2}
    else
      -- Crochet cassé : on renonce au matériel plutôt qu'à l'analyse.
      @casse_materiel = true
      @materiaux = nil
  true

-- Rappel de l'évaluateur : mémorise le résultat et fait avancer la session.
-- Un résultat nil (moteur muet, processus d'analyse mort sans avoir répondu)
-- est une ERREUR, pas une position : on interrompt proprement, sinon la
-- classification lirait un trou dans `evals`.
Session.recevoir = (resultat, err) =>
  return true if @fini or @annule
  unless resultat
    @abandonner "Analyse interrompue : #{tostring(err or "aucune évaluation rendue")}"
    return false
  @evals[@k + 1] = resultat
  @k += 1
  @planifier!
  true

-- -- Sorties -----------------------------------------------------------------
Session.terminer = =>
  @fini = true
  @deprogrammer!
  @fermer_evaluateur!
  -- Résultat déjà connu (cache relu) : rien à recalculer.
  @classer! unless @resultat
  unless @en_cache
    pcall (-> AnalyseUi.cache_ecrire @partie, @coups, @resultat)
  @fermer_progression!
  @restaurer!
  @notifier @resultat, nil
  @ouvrir_visionneuse!
  true

-- Classification, courbe et points de la courbe, à partir des évaluations.
-- Les crochets `trait` et `materiel` relisent ce qui a été capturé pendant le
-- rejeu : la partie en cours est déjà restituée à ce moment.
Session.classer = =>
  traits = @traits
  trait = (k) -> traits[k + 1] or trait_par_defaut k
  materiel = nil
  if @materiaux
    captures = @materiaux
    materiel = (k, joueur) -> (captures[k + 1] or {})[joueur] or 0
  annotations = Analyse.classer @evals, @coups, {trait: trait, materiel: materiel}
  @resultat = {
    annotations: annotations
    domination: Analyse.domination @evals, trait
    points: points_de annotations
  }
  true

-- Sortie en erreur : la partie est restituée et `opts.fin` prévenu.
Session.abandonner = (message) =>
  return true if @fini
  @fini = true
  @erreur = message
  @deprogrammer!
  @fermer_evaluateur!
  @fermer_progression!
  @restaurer!
  @notifier nil, message
  true

-- Annulation par l'utilisateur (bouton du dialogue de progression) : ni
-- résultat ni erreur, les deux champs de `opts.fin` sont nil.
Session.annuler = =>
  return true if @fini
  @annule = true
  @fini = true
  @deprogrammer!
  @fermer_evaluateur!
  @fermer_progression!
  @restaurer!
  @notifier nil, nil
  true

-- Ferme l'évaluateur (et annule une évaluation en cours) : aucun processus
-- moteur ne survit à la session, quelle qu'en soit la sortie.
Session.fermer_evaluateur = =>
  e = @evaluateur
  return true unless e
  pcall (-> e\annuler!) if e.annuler
  pcall (-> e\fermer!) if e.fermer
  @evaluateur = nil
  true

-- Restitue EXACTEMENT la partie en cours (instantané pris au lancement).
Session.restaurer = =>
  return true if @restaure
  @restaure = true
  if @snap and @def.importer
    pcall (-> @def.importer @snap)
  true

Session.notifier = (resultat, erreur) =>
  f = @opts.fin
  return true unless f
  pcall f, resultat, erreur
  true

-- Ouvre la visionneuse sur la partie analysée, annotations en main. Le module
-- est requis de façon protégée : il est modifié en parallèle (lot 3) et son
-- absence ne doit pas annuler l'analyse.
Session.ouvrir_visionneuse = =>
  ok, Visionneuse = pcall require, "bg_visionneuse"
  return false unless ok and Visionneuse and Visionneuse.ouvrir
  analyse = nil
  if @resultat
    analyse = {annotations: @resultat.annotations, domination: @resultat.domination}
  pcall (-> Visionneuse.ouvrir @base, @partie, {analyse: analyse})
  true

-- =========================================================================
-- Lancement
-- =========================================================================
AnalyseUi.lancer = (base, partie, opts) ->
  opts or= {}
  def = (base and base.def) or {}
  partie = partie or {}
  coups = partie.coups or {}
  n = #coups

  -- Instantané de la partie en cours, pris AVANT tout rejeu : c'est lui qui
  -- sera restitué, quelle que soit la sortie.
  snap = nil
  if def.exporter
    ok, s = pcall (-> def.exporter!)
    snap = s if ok and s

  -- 1. Cache : relu SANS réévaluation si le journal n'a pas changé.
  unless opts.forcer
    cache = nil
    ok_cache, c = pcall (-> AnalyseUi.cache_lire partie, coups)
    cache = c if ok_cache and c
    if cache
      cache.points = points_de cache.annotations
      session = Session.nouveau {
        base: base, def: def, partie: partie, opts: opts
        uim: resoudre_uim(opts), snap: snap, en_cache: true
      }
      session.resultat = cache
      session\terminer!
      return session

  -- 2. Fond d'analyse en arrière-plan : les positions déjà évaluées sont
  --    réutilisées telles quelles, sans rejeu ni évaluation.
  pre = AnalyseUi.evals_fond base, def, coups
  avec_materiel = def.materiel ~= nil or fond_a_materiel pre
  if pre and pre.complet
    -- Rien à calculer : la session se termine tout de suite, sans dialogue de
    -- progression (la partie en cours n'est jamais rejouée).
    session = Session.nouveau {
      base: base, def: def, partie: partie, opts: opts
      uim: resoudre_uim(opts), snap: snap, pre: pre
      avec_materiel: avec_materiel
    }
    session\servir_fond!
    -- Garde-fou : un Fond qui se dit complet sans l'être est ignoré (l'analyse
    -- repart normalement, rejeu et évaluateur compris).
    if #session.evals >= n + 1
      session\terminer!
      return session

  -- 3. Évaluateur (injecté, ou choisi selon le jeu).
  evaluateur, err_eval = AnalyseUi.creer_evaluateur base, opts
  unless evaluateur
    -- Rien n'a bougé, mais l'instantané est restitué par sécurité.
    session = Session.nouveau {
      base: base, def: def, partie: partie, opts: opts
      uim: resoudre_uim(opts), snap: snap
    }
    session\restaurer!
    session\notifier nil, err_eval
    return nil, err_eval

  uim = resoudre_uim opts
  unless uim
    -- L'évaluateur vient d'être créé : on le referme avant de renoncer.
    e = evaluateur
    pcall (-> e\fermer!) if e and e.fermer
    return nil, "UIManager indisponible : analyse impossible"

  -- 4. Session : le matériel n'est capturé que si le jeu en publie un (seuls
  --    les échecs en ont besoin, pour la classe « brillant »), ou si le Fond en
  --    a déjà publié. `pre` porte les positions déjà évaluées par le Fond.
  session = Session.nouveau {
    base: base, def: def, partie: partie, opts: opts
    uim: uim, snap: snap, evaluateur: evaluateur, pre: pre
    avec_materiel: avec_materiel
  }
  session\demarrer!
  session

AnalyseUi

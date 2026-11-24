-- bg_plateau.moon
-- FONDATION : base factorisee du cycle de vie d'un plateau de jeu. Un jeu
-- fournit un `def` (table de donnees + fonctions propres) et obtient un widget
-- InputContainer complet via `BasePlateau.etendre def`.
--
-- =========================================================================
-- API du `def` fourni par chaque jeu
-- =========================================================================
-- Donnees :
--   def.nom                  cle de sauvegarde et des reglages (ex. "othello")
--   def.fichier_partie       (option) nom du fichier de partie ; par defaut
--                            "<nom>.sav" (permet de garder d'anciens noms,
--                            ex. "latrunculorum_machine.sav")
--   def.fichier_config       (option) nom du fichier de config ; par defaut
--                            "<nom>_config.sav"
--   def.titre                titre du dialogue de nouvelle partie
--   def.regles_nom           (option) cle du texte de regles dans le module
--                            `bg_regles` (`Regles.texte` / `Regles.titre`) ;
--                            par defaut `def.nom`. Sert aux VARIANTES d'un
--                            meme jeu, qui partagent le `def` mais ont leurs
--                            propres regles (echecs : "chess" -> "chess960").
--                            Inchange pour les jeux qui ne le declarent pas.
--   def.colonnes, def.lignes dimensions du plateau en cases (8x8, 8x16…)
--   def.taille_min_icone     (option) cote minimal d'une icone ; par defaut
--                            Screen:scaleBySize(40)
--   def.taille_max_icone     (option) cote maximal d'une icone (pixels) ;
--                            par defaut Barre.taille_max_icone!
--                            (Screen:scaleBySize(64))
--   def.texte_lignes         (option) nombre de lignes d'etat a GARANTIR a la
--                            police 20 (defaut nil => 0, aucune exigence). La
--                            base le traduit en `texte_min_h` =
--                            texte_lignes x 1,3 x 20 mis a l'echelle (hauteur
--                            d'une ligne du texte d'etat) et le passe a
--                            Disposition.calculer. A declarer par les jeux
--                            dont le texte d'etat est long (rithmomachie) : la
--                            disposition peut alors preferer un texte en
--                            pleine largeur, icones en grille dessous, plutot
--                            que de sacrifier le texte.
--   def.texte_min_car        (option) nombre de CARACTERES de large a
--                            garantir par ligne (defaut nil => 0, aucune
--                            exigence). La base le traduit en `texte_min_w` =
--                            texte_min_car x chasse estimee d'un caractere
--                            (TEXTE_CHASSE_DP) et le passe a
--                            Disposition.calculer.
-- Les deux minima sont de simples CHAMPS de la table d'options : une version
-- de bg_disposition qui ne les connait pas les ignore (0 = comportement
-- historique, aucun changement pour les jeux qui ne declarent rien).
--   def.apercu              (option) apercu generique dans la MARGE, dessine
--                            par le jeu : {hauteur: (largeur) -> px,
--                            dessiner: (bb, rect) -> nil}.
--                            `hauteur` recoit la largeur disponible (celle de
--                            la zone de texte d'etat) et rend la hauteur
--                            SOUHAITEE en pixels ; 0 (ou nil) = pas d'apercu.
--                            La base prend une BANDE EN HAUT de la zone de
--                            texte (bg_disposition n'est PAS modifiee : le
--                            plateau et les boutons ne bougent jamais), de
--                            hauteur min(hauteur(largeur), texte.h - 2 lignes
--                            de texte) : le texte d'etat garde toujours au
--                            moins deux lignes sous l'apercu. Si le resultat
--                            est <= 0, il n'y a pas d'apercu.
--                            `dessiner` peint dans le Blitbuffer `bb` (taille
--                            EXACTE de l'apercu, coordonnees LOCALES 0..w-1,
--                            0..h-1) et recoit `rect` = {x, y, w, h} en
--                            coordonnees ECRAN. Le tampon est recree (ancien
--                            libere) et `dessiner` rappele a CHAQUE redessin
--                            du plateau (coup, annulation, reprise,
--                            changement de taille d'icones, orientation).
--                            La base expose `@apercu_rect` (nil sans apercu)
--                            et `@apercu_img` (ImageWidget du groupe).
--   def.echelle_niveau       (option) echelle de difficulte {min, max, pas,
--                            defaut, libelle} ; par defaut {min: 1, max: 10,
--                            pas: 1, defaut: 5, libelle: "niveau"}. Les echecs
--                            jouent en ELO du moteur : {min: 1350, max: 2850,
--                            pas: 50, defaut: 1800, libelle: "Elo"}
--                            (bg_ouverture.Ouverture.echelle_elo). La base
--                            normalise PARTOUT le niveau (config, reglages,
--                            SpinWidget, libelles, en-tetes d'archive) : une
--                            valeur memorisee hors de l'echelle du jeu retombe
--                            sur son defaut (aucune compatibilite avec
--                            l'ancienne echelle d'un autre jeu).
--   def.machine_possible     (option) vrai|faux ou fonction -> vrai par defaut
--   def.noms_camps           (option) {"<nom du camp 1>", "<nom du camp 2>"} ;
--                            AFFICHAGE seulement (defaut {"blancs", "noirs"},
--                            c'est-a-dire le comportement historique). La
--                            base l'utilise la ou elle AFFICHE ou DEDUIT un
--                            nom de camp : boutons de couleur, libelle
--                            « Couleur : », libelles « Blancs/Noirs » de
--                            l'aide, en-tetes d'archive. Les valeurs
--                            MEMORISEES et les numeros de camp (config, .sav)
--                            ne changent pas : « blancs » = camp 1, « noirs » =
--                            camp 2. Exemple : le Go (noms_camps =
--                            {"noirs", "blancs"}, le camp 1 y est le camp des
--                            noirs) affiche « Noirs » pour le camp 1.
--                            Le libelle de camp est capitalise dans les
--                            dialogues (« Noirs »).
--   def.boutons_extra        (option) [{icone, nom, rappel, actif}] ou une
--                            fonction (base) -> liste (permet un bouton a
--                            bascule dont l'icone suit l'etat courant)
--   def.action_extra         (option) (nom, base) -> traite un bouton extra
--                            AVEC la machinerie commune (historique,
--                            sauvegarde, tour machine) via base\jouer_humain.
--                            Remplace alors le rappel du bouton.
--   def.extra_actif          (option) (nom) -> bouton extra actif ? (mis a jour
--                            apres chaque coup)
--   def.avant_dialogue       (option) fonction (demarrer) -> écran préalable
--                            (ex. victoires) execute AVANT le démarrage direct
--                            de la nouvelle partie ; le jeu appelle `demarrer`
--                            quand son écran est validé. Contrat inchangé.
--
-- Configuration : trois modes de lecture/ecriture, par ordre de specificite
-- (le plus specifique d'abord) :
--   1. def.config_lire (base)  / def.config_ecrire (base)
--      -> le jeu lit/ecrit lui-meme base.config (tout format) ;
--   2. def.ecrire_config (chemin, config)
--      -> ecriture a la charge du jeu ; la LECTURE reste generique et accepte
--         la ligne unique "machine joueur niveau delai" comme l'ancien format
--         multi-lignes "cle valeur" (machine 1 / joueur 2 / niveau 5 / ...) ;
--   3. aucun crochet -> format generique une ligne.
-- Un jeu qui fournit def.config_lire court-circuite tout le reste en lecture ;
-- def.config_ecrire est prioritaire sur def.ecrire_config et sur le generique.
--
-- Cycle de vie (hooks optionnels) :
--   def.attacher             (option) (base) -> appele une fois a la fin de
--                            init (demarrage d'un rafraichissement periodique,
--                            reference vers l'instance pour un flux asynchrone)
--   def.avant_fermeture      (option) (base) -> appele au debut de
--                            onCloseWidget (arreter un rafraichissement
--                            periodique, fermer des ressources propres)
--
-- Fonctions (toutes appelees par la base) :
--   def.charger_sauvegarde!  (option) charge <nom>.sav
--   def.sauver_sauvegarde!   (option) ecrit <nom>.sav
--   def.config_partie!       (option) -> {machine, joueur, niveau} lu DANS le
--                            fichier de partie (compatibilite des anciennes
--                            sauvegardes ou la config y etait stockee) ; prime
--                            sur <nom>_config.sav en mode « reprendre »
--   def.config_archive!      (option) -> table d'ENTREES de config en plus pour
--                            la partie en cours archivee (Go : taille). La base
--                            y ajoute machine / joueur / niveau.
--   def.nouvelle_partie_humaine!   remet le jeu a neuf ; recoit la config
--                            (machine/joueur/niveau) en argument
--   def.exporter!            -> chaine (instantane complet pour l'annulation)
--   def.importer! chaine     restaure un instantane
--   def.est_finie!           -> vrai|faux
--   def.coups_joues!         -> entier
--   def.dessiner bb, u, ctx  dessine plateau et pieces dans bb
--                            (ctx : {nuit, orientation, u, aide, pieces_tournees} ; `orientation`
--                            est le meme booleen que def.orientation, c'est-a-dire
--                            une ROTATION DE 180° du plateau : cases, pieces,
--                            points d'aide et etiquettes passent alors par
--                            Notation.pivoter c, r, def.colonnes, def.lignes.
--                            La notation des cases, elle, ne change JAMAIS : elle
--                            est toujours celle du camp des blancs.)
--                            `pieces_tournees` vaut vrai a deux HUMAINS quand le
--                            joueur au trait (def.joueur_au_trait) est assis EN
--                            HAUT : ses pieces se dessinent tournees de 180
--                            degres. Le joueur en haut du plateau NON retourne
--                            est def.joueur_haut (defaut 2) ; l'orientation
--                            l'echange avec l'autre. Les pieces s'obtiennent
--                            tournees via le module generique bg_rotation.
--   def.tap x, y             interaction humaine -> vrai si l'etat a change
--                            (x, y = case MOTEUR, jamais case ecran)
--   def.appui_long x, y      (option) appui long sur le PLATEAU, recu en case
--                            MOTEUR comme def.tap ; sert d'inspecteur au jeu
--                            (Traversal : fenetre 3x3 des hauteurs, §6.5 du
--                            spec). La base redessine ensuite le plateau. Sans
--                            ce crochet, un appui long sur le plateau ne fait
--                            rien, exactement comme avant.
--   def.texte_statut!        -> liste de lignes d'etat
--   def.coups!               (option) -> liste des coups bruts joues depuis le
--                            debut de la partie (voir `def.rejouer!`) ; le
--                            journal fait partie de l'etat : il est serialize
--                            par def.exporter!/def.importer! (l'annulation le
--                            raccourcit donc d'elle-meme) et par le .sav
--   def.rejouer! liste, config (option) liste de coups bruts + config de la
--                            partie archivee -> repart de la position initiale
--                            et rejoue la liste ; vrai, ou faux (+ message
--                            facultatif) au premier coup illegal. Le second
--                            argument est IGNORE par les jeux qui n'en ont pas
--                            besoin ; un jeu a taille variable (Go) s'en sert
--                            pour recaler son plateau sur `config.taille`.
--                            Si `def.rejouer` a change `def.colonnes` /
--                            `def.lignes` et que le jeu fournit
--                            `def.apres_reprise` (option) base, la base lui
--                            demande de reconstruire l'interface (tampon,
--                            gestes, barre) AVANT d'appliquer la config.
--   def.noter_dernier!       (option) -> texte du dernier coup (« Dernier coup :
--                            blancs e2e4 ») ou nil ; la base l'ajoute comme
--                            DERNIERE ligne d'etat, avant « La machine
--                            reflectit... ». La base n'invente aucun coup :
--                            seul le moteur sait quand un coup est acheve (une
--                            rafle compte pour un seul coup).
--   def.cote_humain! config  -> le camp humain joue-t-il maintenant ?
--   def.a_la_machine! config -> est-ce au tour de la machine ?
--   def.position_ia!         -> objet position pour le controleur
--   def.appliquer_coup_machine! coup, position
--   def.entetes_partie!      (option) -> {blancs, noirs, resultat} : en-têtes
--                            d'archive ; par defaut « Humain » / « Machine
--                            (niveau N) » d'après la config en cours
--   def.resultat_partie!     (option) -> "1-0" | "0-1" | "1/2-1/2" | nil :
--                            resultat d'une partie FINIE ; JOUEUR 1 = blancs,
--                            "1-0" = victoire du joueur 1. Appelee seulement
--                            quand `def.est_finie!` est vrai. Sans elle, le
--                            resultat reste "*" : la base n'invente JAMAIS
--                            une nulle (les cinq jeux la publient)
--   def.formats_echange!     (option) -> {{id, extension, libelle}} : formats
--                            d'échange du jeu (PGN, PDN, suite f5d6…) ;
--                            sans eux, ni export ni import
--   def.convertir_export!    (option) (format, partie) -> texte | nil, err
--   def.convertir_import!    (option) (format, texte) -> partie | nil, err
--   def.controleur           (option) (niveau, delai_ms) -> controleur ;
--                            par defaut Adversaire.nouveau
--   def.orientation          (option) config -> vrai si plateau retourne, c'est-
--                            a-dire.rotation de 180° (vue du second joueur) ;
--   def.joueur_haut          (option) 1|2 : joueur assis en haut quand le plateau
--                            n'est pas retourne (defaut 2) ; sert a
--                            ctx.pieces_tournees
--   def.joueur_au_trait      (option) -> 1|2 : joueur dont on affiche l'aide
--                            « mouvements possibles » a deux joueurs ; la
--                            base retombe sur config.joueur si absent
--
-- La base ecrit tout le reste : disposition, tampon, zones tactiles, barre
-- d'icones (bg_barre), ouverture (bg_ouverture), tour de machine, annulation
-- (bg_historique), reglages, sauvegarde/reprise, fermeture propre, et l'archive
-- des parties (partie_courante / archiver / reprendre, voir bg_parties_ui).
--
-- =========================================================================
-- Champs d'instance propres a la base
-- =========================================================================
--   @fond                 Fond d'analyse en arrière-plan (bg_analyse_fond) :
--                         nil si le jeu ne tient pas de journal (def.coups),
--                         sinon l'instance creee a l'init. Chaque appel de
--                         `.sauver` (coup humain, coup machine, annulation,
--                         nouvelle partie, reprise) lui confie la position
--                         obtenue ; il l'evalue par tranches dans la boucle de
--                         l'UIManager, sans jamais bloquer l'interface ni
--                         toucher a la partie en cours. Le reglage « analyse
--                         en arriere-plan » (Reglages.analyse_fond, DEF AUT
--                         VRAI) decide s'il evalue effectivement ; il est
--                         referme dans onCloseWidget.
--   @machine_reflechit    vrai pendant la reflexion de la machine : l'analyse
--                         de fond attend qu'elle soit terminee.
--   @apercu_rect          rect ECRAN {x, y, w, h} de l'apercu de marge
--                         (def.apercu), nil quand le jeu n'en declare pas ou
--                         que la bande disponible est nulle ; @apercu_img est
--                         son ImageWidget, @apercu_bb son Blitbuffer.
--
-- =========================================================================
-- Exemple d'adoption (Othello)
-- =========================================================================
--   def = { nom: "othello", titre: "Othello", colonnes: 8, lignes: 8
--           nouvelle_partie_humaine!: -> jeu\commencer!
--           exporter!: -> "#{jeu.joueur}\n#{jeu\afficher!}"
--           importer!: (s) -> ...
--           dessiner: (bb, u, ctx) -> ..., tap: (x, y) -> ..., ... }
--   Plateau = require("bg_plateau").BasePlateau.etendre def
--   -- puis  UIManager\show Plateau\new parent: @
Blitbuffer = require"ffi/blitbuffer"
Device = require"device"
Font = require"ui/font"
FrameContainer = require"ui/widget/container/framecontainer"
Geom = require"ui/geometry"
GestureRange = require"ui/gesturerange"
ImageWidget = require"ui/widget/imagewidget"
InputContainer = require"ui/widget/container/inputcontainer"
OverlapGroup = require"ui/widget/overlapgroup"
Size = require"ui/size"
TextBoxWidget = require"ui/widget/textboxwidget"
UIManager = require"ui/uimanager"
WidgetContainer = require"ui/widget/container/widgetcontainer"
ConfirmBox = require"ui/widget/confirmbox"
DataStorage = require"datastorage"
Adversaire = require"adversaire"
bg_ouverture = require"bg_ouverture"
Disposition = require("bg_disposition").Disposition
Barre = require("bg_barre").Barre
Historique = require("bg_historique").Historique
Fond = require "bg_analyse_fond"
Notation = require "bg_notation"
Archive = require "bg_archive"
Analyse = require "bg_analyse"
Annotations = require("bg_annotations").Annotations
Partie = require "bg_partie"
Reglages = bg_ouverture.Reglages
Ouverture = bg_ouverture.Ouverture
import floor, max, min from math
import sub from string

-- Estimation de la place du texte d'etat, pour les minima demandes par le jeu
-- (def.texte_lignes / def.texte_min_car). Le texte est dessine en `scfont`
-- (DroidSansMono), police MONOSPACE : sa chasse vaut environ 0,6 em, soit
-- 0,6 x 20 = 12 dp pour la taille de police 20 utilisee par `_recalculer`.
-- Estimations volontairement simples : aucune mesure de glyphes n'est faite ici
-- (bg_disposition reste PUR, testable sans KOReader), il s'agit seulement de
-- reserver une place PLAUSIBLE. `Font\getFace` applique Screen:scaleBySize a
-- la taille demandee : les deux constantes sont donc mises a l'echelle par
-- `_scale` avant d'etre transmises a Disposition.calculer.
TEXTE_CHASSE_DP = 12    -- chasse moyenne d'un caractere (~0,6 em a la taille 20)
TEXTE_LIGNE_DP = 26     -- hauteur d'une ligne (interligne 1,3 x taille 20)

-- Trace de journal visible (logger absent en test pur). Niveau warn pour
-- apparaitre dans le journal de l'emulateur (le niveau par defaut masque dbg) ;
-- sert aux parcours de fumee a prouver chaque action.
-- Première lettre en capitale (« blancs » -> « Blancs ») : les libellés de
-- camps des boites de dialogue.
majuscule = (s) ->
  s or= ""
  t = sub s, 1, 1
  t = t\upper! if t\match "%l"
  t .. sub s, 2

trace = (prefixe, ...) ->
  ok, logger = pcall require, "logger"
  if ok and logger and logger.warn
    logger.warn "TRACE boardgames :", prefixe, ...
  true

BasePlateau = with InputContainer\extend
  modal: true
  parent: nil
  -- width/height NE sont PAS posés au niveau de la classe : ils y seraient
  -- évalués UNE fois, au chargement du module, et figés sur l'orientation de la
  -- première ouverture (bug : en paysage, la barre restait sous le plateau).
  -- Ils sont lus dans init (et relus sur changement d'orientation).

  -- -- Etat initial commun -------------------------------------------------
  ._etats_initial = =>
    -- Reference a l'instance courante, exposée au `def` : les fonctions du
    -- `def` appelées sans self (tap, rappels de dialogues) peuvent y relancer
    -- une mutation humaine via @def._base\jouer_humain (historique, sauvegarde,
    -- tour machine). Un seul plateau modal est ouvert à la fois.
    @def._base = @ if @def
    @machine_reflechit = false
    @adversaire = nil
    @position_ai = nil
    @orien = false
    -- Une partie terminée est archivée AUTOMATIQUEMENT, une seule fois : le
    -- drapeau est armé à chaque nouvelle partie (appliquer_config avec reset).
    @_archive_faite = false
    @historique = Historique.nouveau!
    nom_partie = @def.fichier_partie or (@def.nom .. ".sav")
    nom_config = @def.fichier_config or (@def.nom .. "_config.sav")
    @partie_sav = "#{DataStorage\getDataDir!}/#{nom_partie}"
    @config_sav = "#{DataStorage\getDataDir!}/#{nom_config}"

  ._fond = => if Device.screen.night_mode then Blitbuffer.COLOR_BLACK else Blitbuffer.COLOR_WHITE

  ._couleur_opposee = =>
    if Device.screen.night_mode then Blitbuffer.COLOR_BLACK else Blitbuffer.COLOR_WHITE

  -- -- Échelle de difficulté ------------------------------------------------
  -- Chaque jeu peut surcharger l'échelle du niveau de difficulté par
  -- `def.echelle_niveau` = {min, max, pas, defaut, libelle} ; sans elle, un
  -- niveau 1..10 (défaut 5). La normalisation vit dans bg_ouverture, une seule
  -- fois pour tous les jeux (bg_ouverture.Ouverture.echelle_propre).
  .echelle = =>
    Ouverture.echelle_propre @def and @def.echelle_niveau or nil

  -- Niveau ramené dans l'échelle du jeu ; un niveau absent ou hors échelle
  -- (p. ex. un ancien « 5 » aux échecs) vaut le défaut de l'échelle.
  .niveau_propre = (n) =>
    Ouverture.niveau_propre @echelle!, n

  -- Niveau borné aux crans de l'échelle (jamais de saut au défaut) : saisie
  -- utilisateur, SpinWidget.
  .niveau_borne = (n) =>
    Ouverture.niveau_borne @echelle!, n

  -- Défaut de l'échelle du jeu (1800 aux échecs, 5 ailleurs).
  .niveau_defaut = =>
    (@echelle!).defaut

  -- Libellé du niveau dans les réglages : « Niveau : 5 », « Elo : 1800 ».
  .texte_niveau = =>
    Ouverture.libelle_niveau @echelle!, @config and @config.niveau or nil

  -- -- Analyse en arrière-plan ---------------------------------------------
  -- Fond d'analyse (bg_analyse_fond) : il évalue chaque position de la partie
  -- en cours, par tranches, sans jamais bloquer l'interface ni rejouer la
  -- partie. Créé seulement pour un jeu qui tient un journal (def.coups) — sinon
  -- @fond reste nil et rien n'est jamais appelé.
  --
  -- L'évaluateur est fourni par une FABRIQUE (bg_analyse_ui.creer_evaluateur,
  -- donc Stockfish aux échecs et notre moteur de recherche ailleurs) : le Fond
  -- ne l'appelle qu'au premier besoin, et un module absent (require protégé par
  -- pcall) ou un moteur introuvable rend un évaluateur nil — l'entrée est alors
  -- marquée en échec, sans boucle, et le jeu n'en souffre pas.
  ._creer_fond = =>
    @fond = nil
    return nil unless @def and @def.coups
    base = @
    @fond = Fond.nouveau {
      def: @def
      evaluateur: ->
        ok, AnalyseUi = pcall require, "bg_analyse_ui"
        return nil unless ok and AnalyseUi and AnalyseUi.creer_evaluateur
        AnalyseUi.creer_evaluateur base, {}
      uimanager: UIManager
      actif: -> (Reglages.charger @def.nom).analyse_fond
      occupe: -> @machine_reflechit
      -- Une évaluation vient d'arriver : seule la zone de texte d'état est
      -- rafraîchie (qualification du dernier coup), jamais le plateau.
      apres_eval: -> base\apres_eval_fond!
    }
    trace @def.nom, ": analyse en arrière-plan branchée" if (Reglages.charger @def.nom).analyse_fond
    @fond

  -- -- Cycle de vie --------------------------------------------------------
  .init = =>
    return if not Device\isTouchDevice!
    -- Taille de l'écran LUE À L'INSTANCIATION : un plateau ouvert en paysage
    -- après une première ouverture en portrait doit suivre la nouvelle taille.
    @width = Device.screen\getWidth!
    @height = Device.screen\getHeight!
    @_etats_initial!
    @charger_config!
    @_creer_fond!
    @def.charger_sauvegarde! if @def.charger_sauvegarde
    @marge = Size.padding.fullscreen
    @taille_min_icone = @def.taille_min_icone or (Device.screen.scaleBySize and Device.screen\scaleBySize(40)) or 40
    @_recalculer!
    @init_gestes!
    @redessiner!
    @demarrer_ouverture!
    @def.attacher @ if @def.attacher
    @

  -- -- Changement de taille d'écran (orientation) ---------------------------
  -- KOReader notifie le changement d'orientation au widget du dessus via
  -- `onSetRotationMode` (ex. InputDialog:onSetRotationMode -> reinit,
  -- Menu:onSetRotationMode -> rouvre). Le plateau est une fenêtre modale qui
  -- occupe tout l'écran : on relit la nouvelle taille, on recalcule la
  -- disposition et on redessine. Le widget du dessus stoppe la propagation de
  -- l'événement (valeur de retour vraie).
  .onSetRotationMode = (mode) =>
    return false if not mode
    @width = Device.screen\getWidth!
    @height = Device.screen\getHeight!
    @_recalculer!
    @init_gestes!
    @_maj_barre!
    @redessiner!
    true

  -- Echelle dp -> px (independante de la densite) ; identite si l'ecran ne
  -- l'expose pas (tests purs).
  ._scale = (dp) =>
    if Device.screen.scaleBySize then Device.screen\scaleBySize dp else dp

  -- Plafond de taille d'icone effectif : reglage utilisateur memorise, sinon
  -- surcharge du jeu (def.taille_max_icone), sinon defaut de bg_barre
  -- (Screen:scaleBySize(64)).
  ._taille_max = =>
    s = Reglages.ouvrir @def.nom
    v = s\readSetting "icones"
    if v
      @_scale v
    else
      @def.taille_max_icone or Barre.taille_max_icone!

  -- Place MINIMALE du texte d'etat, en pixels : def.texte_lignes lignes pleines
  -- de la police 20 (interligne 1,3) et def.texte_min_car caracteres de large
  -- (chasse estimee, cf. TEXTE_CHASSE_DP / TEXTE_LIGNE_DP). 0 quand le jeu ne
  -- declare rien : aucune exigence, donc aucun changement de disposition. Le
  -- resultat est expose (@texte_min_h / @texte_min_w, pour les traces et les
  -- tests) ET rendu en DEUX VALEURS (hauteur, largeur) a `_recalculer` —
  -- `h_min, w_min = @_minima_texte!` est un multi-retour Lua, PAS un
  -- depaquetage de table : rendre `{h, w}` donnerait la table entiere a h_min.
  ._minima_texte = =>
    lignes = @def.texte_lignes or 0
    car = @def.texte_min_car or 0
    @texte_min_h = max 0, floor(lignes * @_scale TEXTE_LIGNE_DP)
    @texte_min_w = max 0, floor(car * @_scale TEXTE_CHASSE_DP)
    return @texte_min_h, @texte_min_w

  -- Libere le tampon de l'apercu de marge (def.apercu) s'il existe : appele
  -- avant d'en recreer un (chaque redessin) et avant de reconstruire la
  -- disposition. Le doublon de test peut ne pas exposer `free` : on ne libere
  -- que ce qui le peut (jamais d'erreur pour un tampon sans `free`).
  ._liberer_apercu = =>
    if @apercu_bb and @apercu_bb.free
      @apercu_bb\free!
    @apercu_bb = nil
    true

  -- (Re)peint l'apercu de marge : le tampon est RECREE a chaque redessin et
  -- l'ancien LIBERE (un apercu peut changer d'aspect d'un coup a l'autre :
  -- aucun reste du dessin precedent), puis `def.apercu.dessiner` le remplit, en
  -- coordonnees LOCALES. Sans def.apercu ou sans bande disponible : rien.
  ._dessiner_apercu = =>
    return false unless @apercu_rect and @def.apercu and @def.apercu.dessiner
    @_liberer_apercu!
    @apercu_bb = Blitbuffer.new @apercu_rect.w, @apercu_rect.h
    @apercu_bb\fill @_couleur_opposee!
    if @apercu_img
      @apercu_img.image = @apercu_bb
      @apercu_img.overlap_offset = {@apercu_rect.x, @apercu_rect.y}
    @def.apercu.dessiner @apercu_bb, @apercu_rect
    true

  -- (Re)calcule disposition, tampon, barre, texte et widgets. Reutilise par init
  -- et par le changement de taille d'icones (reglage utilisateur).
  ._recalculer = =>
    @taille_max_icone = @_taille_max!
    nb = #Barre.standard + #@_extras!
    h_min, w_min = @_minima_texte!
    @disposition = Disposition.calculer {
      ecran_w: @width
      ecran_h: @height
      colonnes: @def.colonnes
      lignes: @def.lignes
      nb_boutons: nb
      taille_min_icone: @taille_min_icone
      taille_max_icone: @taille_max_icone
      texte_min_h: h_min
      texte_min_w: w_min
      marge: @marge
    }
    trace "texte minima h=#{h_min} w=#{w_min}"
    @u = @disposition.plateau.u
    @bb = Blitbuffer.new @disposition.plateau.w, @disposition.plateau.h
    @bb\fill @_couleur_opposee!
    @barre = Barre.construire {disposition: @disposition, peut_annuler: @peut_annuler!, extras: @_extras!}
    ic = @barre.boutons[1] and @barre.boutons[1].rect.w or 0
    trace "barre icone=#{ic} max=#{@taille_max_icone}"
    @plateau_img = ImageWidget\new image: @bb
    @plateau_img.overlap_offset = {@disposition.plateau.x, @disposition.plateau.y}
    -- Texte d'etat : largeur EXACTE du rect calcule (repli a la ligne sur
    -- cette largeur) et hauteur bornee a texte.h. Police normale (20) ; si la
    -- hauteur manque (moins de deux lignes), on essaie une police plus petite
    -- (16). texte.h = 0 (colonne d'icones saturee) : pas de hauteur, la base
    -- le signale (le statut reste lisible comme ligne unique tronquee).
    tx, ty = @disposition.texte.x, @disposition.texte.y
    tw, th = @disposition.texte.w, @disposition.texte.h
    -- APERCU DE MARGE (def.apercu) : une BANDE EN HAUT de la zone de texte
    -- d'etat, jamais ailleurs (bg_disposition n'est pas modifiee : plateau et
    -- boutons ne bougent pas). Hauteur = min(hauteur(largeur), texte.h - deux
    -- lignes de texte) : le statut garde TOUJOURS au moins deux lignes sous
    -- l'apercu. <= 0 (pas de def.apercu, hauteur nulle, zone trop courte) :
    -- aucun apercu, comportement historique STRICTEMENT inchange.
    @_liberer_apercu!
    @apercu_rect = nil
    @apercu_img = nil
    if @def.apercu and @def.apercu.hauteur
      souhaitee = @def.apercu.hauteur tw
      souhaitee = (type(souhaitee) == "number" and souhaitee or 0)
      reserve = max 0, th - 2 * @_scale TEXTE_LIGNE_DP
      h_apercu = min max(0, floor(souhaitee)), reserve
      if h_apercu > 0
        @apercu_rect = {x: tx, y: ty, w: tw, h: h_apercu}
        ty += h_apercu
        th -= h_apercu
    trace @def.nom, ": apercu h=#{@apercu_rect and @apercu_rect.h or 0}" if @def.apercu
    taille_police = 20
    if th > 0 and th < 2 * (1.3 * 20)
      taille_police = 16
    @texte = TextBoxWidget\new {
      width: tw
      height: th > 0 and th or nil
      face: Font\getFace("scfont", taille_police)
      text: ""
    }
    trace "texte x=#{tx} y=#{ty} w=#{tw} h=#{th} police=#{taille_police}"
    trace @def.nom, ": texte h=0 (bande saturee) : statut en ligne courte" if th == 0
    @texte.overlap_offset = {tx, ty}
    -- Widget de l'apercu : tampon de la taille EXACTE du rect, peint par
    -- `_dessiner_apercu` a chaque redessin du plateau.
    if @apercu_rect
      @apercu_bb = Blitbuffer.new @apercu_rect.w, @apercu_rect.h
      @apercu_bb\fill @_couleur_opposee!
      @apercu_img = ImageWidget\new image: @apercu_bb
    groupe = OverlapGroup\new {}
    groupe[#groupe + 1] = @plateau_img
    groupe[#groupe + 1] = @apercu_img if @apercu_img
    groupe[#groupe + 1] = @texte
    groupe[#groupe + 1] = Barre.widget @barre
    @groupe = groupe
    @[1] = FrameContainer\new {
      background: @_couleur_opposee!
      -- Aucun décalage de dessin : les coordonnées de la disposition sont celles des taps.
      bordersize: 0
      padding: 0
      margin: 0
      WidgetContainer\new {
        dimen: Geom\new w: @width, h: @height
        groupe
      }
    }
    true

  -- Applique le reglage utilisateur « Taille des icones » (dp : 48/64/88) :
  -- memorise dans les reglages du jeu et redessine immediatement.
  .appliquer_taille_icone = (dp) =>
    @config.icones = dp
    Reglages.sauver @def.nom, {niveau: @config.niveau, joueur: @config.joueur, delai: @config.delai, icones: dp}
    @_recalculer!
    @init_gestes!
    @_maj_barre!
    @redessiner!
    true

  -- Liste des boutons extra : d'abord le bouton « Parties » de la BASE
  -- (présent dans la barre de TOUS les jeux), puis les extras propres au jeu,
  -- reévalués si def.boutons_extra est une fonction de l'instance (bouton à
  -- bascule).
  ._extras = =>
    e = @def.boutons_extra
    e = e @ if type(e) == "function"
    e or= {}
    liste = {{icone: Barre.icone_parties, nom: Barre.PARTIES, rappel: -> @ouvrir_parties!}}
    for x in *e
      liste[#liste + 1] = x
    liste

  -- Zones tactiles : le plateau + un range tap/hold par bouton de la barre.
  -- Ranges tous sous les clefs Tap / Hold : onTap/onHold routent le point
  -- vers le plateau ou le bouton concerne. Le PLATEAU a lui aussi sa range
  -- hold (def.appui_long, spec Traversal §10.3 point 3) : elle couvre le meme
  -- rectangle que sa range tap.
  .init_gestes = =>
    @ges_events = {}
    p = @disposition.plateau
    @ges_events.Tap = {GestureRange\new ges: "tap", range: Geom\new x: p.x, y: p.y, w: p.w, h: p.h}
    @ges_events.Hold = {GestureRange\new ges: "hold", range: Geom\new x: p.x, y: p.y, w: p.w, h: p.h}
    for b in *@barre.boutons
      r = b.rect
      @ges_events.Tap[#@ges_events.Tap + 1] = GestureRange\new ges: "tap", range: Geom\new x: r.x, y: r.y, w: r.w, h: r.h
      @ges_events.Hold[#@ges_events.Hold + 1] = GestureRange\new ges: "hold", range: Geom\new x: r.x, y: r.y, w: r.w, h: r.h
    true

  -- -- Configuration -------------------------------------------------------
  -- Lit la config. Crochets, par ordre de specificite : def.config_lire (le jeu
  -- lit base.config lui-meme), sinon le format generique qui accepte la ligne
  -- unique "machine joueur niveau delai" ET l'ancien format multi-lignes
  -- "machine 1\njoueur 2\nniveau 5\n" (sauvegardes d'avant la base).
  .charger_config = =>
    -- `aide` n'est PAS pose ici : elle est chargee depuis les reglages par
    -- `appliquer_config` (qui la preserve ensuite d'un appel a l'autre).
    @config = {machine: false, joueur: 1, niveau: @niveau_defaut!, delai: 0.3}
    if @def.config_lire
      @def.config_lire @
    elseif f = io.open @config_sav, "r"
      contenu = f\read "*a"
      f\close!
      machine, joueur, niveau, delai = nil, nil, nil, nil
      if contenu
        machine, joueur, niveau, delai = contenu\match "^%s*(%d+)%s+(%d+)%s+(%d+)%s*([%d%.]*)"
      unless machine
        if contenu
          machine = contenu\match "machine%s+(%d+)"
          joueur = contenu\match "joueur%s+(%d+)"
          niveau = contenu\match "niveau%s+(%d+)"
          delai = contenu\match "delai%s+([%d%.]+)"
      if machine
        @config.machine = machine == "1"
        @config.joueur = tonumber(joueur) or 1
        @config.niveau = @niveau_propre tonumber(niveau)
        @config.delai = tonumber(delai) if delai and delai != ""
    true

  .sauver_config = =>
    if @def.config_ecrire
      @def.config_ecrire @
    elseif @def.ecrire_config
      @def.ecrire_config @config_sav, @config
    elseif f = io.open @config_sav, "w"
      f\write "#{@config.machine and 1 or 0} #{@config.joueur} #{@config.niveau or @niveau_defaut!} #{@config.delai or 0.3}\n"
      f\close!
    true

  .sauver = =>
    @def.sauver_sauvegarde! if @def.sauver_sauvegarde
    @sauver_config!
    -- La position obtenue est confiée à l'analyse en arrière-plan. `.sauver` est
    -- appelée après chaque changement d'état de la partie (coup humain, coup
    -- machine, annulation, nouvelle partie, reprise — donc aussi à l'OUVERTURE
    -- d'une partie reprise, après def.charger_sauvegarde). `enregistrer!` est
    -- idempotent et peu coûteux ; il est de toute façon protégé : aucune
    -- exception de l'analyse ne doit remonter au jeu.
    if @fond
      pcall (-> @fond\enregistrer!)
    true

  -- -- Ouverture -----------------------------------------------------------
  -- Decide du mode d'ouverture (reprendre / nouvelle humaine) sans dialogue.
  .demarrer_ouverture = =>
    existe = false
    if f = io.open @partie_sav, "r"
      existe = true
      f\close!
    fini = @def.est_finie!
    defauts = Reglages.charger @def.nom, @def.echelle_niveau
    -- Compatibilite des anciennes sauvegardes : un jeu dont la config
    -- (adversaire/couleur/niveau) etait stockee DANS le fichier de partie peut
    -- l'exposer via def.config_partie (lue par def.charger_sauvegarde). Elle
    -- prime alors sur <nom>_config.sav pour le mode « reprendre ».
    config = @config
    if existe and @def.config_partie
      pc = @def.config_partie!
      if pc
        config = {
          machine: pc.machine and true or false
          joueur: pc.joueur or config.joueur
          niveau: pc.niveau or config.niveau
          delai: config.delai
        }
    choix = Ouverture.choisir {existe: existe, finie: fini, config: config, defauts: defauts}
    trace @def.nom, ": ouverture", choix.mode
    if choix.mode == "reprendre"
      -- Une partie EN COURS fait foi : les réglages « Un joueur » et
      -- « Couleur » sont synchronisés sur elle, pour que les cases du menu
      -- Réglages reflètent la partie reprise.
      Reglages.sauver @def.nom, {
        un_joueur: choix.config.machine and true or false
        couleur: @couleur_de_camp choix.config.joueur
      }
      @appliquer_config choix.config, false
    else
      -- Pas de partie sauvegardée (ou partie finie) : on démarre à deux
      -- joueurs. L'option « Un joueur » est décochée SILENCIEUSEMENT (aucun
      -- message, aucun dialogue) et persistée, faute de partie contre la
      -- machine à laquelle elle pourrait se rapporter.
      if defauts.un_joueur
        Reglages.sauver @def.nom, {un_joueur: false}
        trace @def.nom, ": un joueur décoché (aucune partie en cours)"
      @appliquer_config choix.config, true

  .appliquer_config = (cfg, reset=false) =>
    cfg or= {}
    reglages = Reglages.charger @def.nom, @def.echelle_niveau
    -- Option commune « afficher les mouvements possibles », definie par joueur :
    -- on PRESERVE la valeur courante si elle existe deja (nouvelle partie ou
    -- reprise : le reglage est memorize par jeu, il ne depend pas de la partie).
    aide = if @config and @config.aide then @config.aide else Reglages.aide_propre(reglages.aide)
    @config = {
      machine: cfg.machine and true or false
      joueur: cfg.joueur or 1
      niveau: @niveau_propre(cfg.niveau or reglages.niveau)
      delai: reglages.delai or 0.3
      aide: aide
    }
    @orien = @def.orientation and @def.orientation(@config) or false
    if reset
      @historique = Historique.nouveau!
      -- Nouvelle partie : l'archivage automatique repart à zéro.
      @_archive_faite = false
      @def.nouvelle_partie_humaine @config
    @sauver!
    @_maj_barre!
    @redessiner!
    @tour!

  .demarrer_partie = (cfg) =>
    Reglages.sauver @def.nom, {niveau: cfg.niveau, joueur: cfg.joueur, delai: @config.delai or 0.3}
    @appliquer_config cfg, true
    trace @def.nom, ": nouvelle partie"

  -- -- Parties archivées ----------------------------------------------------
  -- Horodatage AAAAMMJJ-HHMMSS : même format que le nom d'une archive
  -- (bg_archive). L'horloge de test est celle de bg_archive.
  ._horodatage = =>
    t = (Archive.maintenant or os.date) "*t"
    deux = (champ) ->
      s = tostring(t[champ])
      if #s < 2 then "0#{s}" else s
    "#{deux "year"}#{deux "month"}#{deux "day"}-#{deux "hour"}#{deux "min"}#{deux "sec"}"

  -- En-têtes d'archive : ceux du jeu s'il en fournit
  -- (def.entetes_partie), sinon « Humain » et « Machine (niveau N) » d'après la
  -- configuration en cours.
  .entetes_partie = =>
    e = if type(@def.entetes_partie) == "function" then @def.entetes_partie! else nil
    -- (entetes du jeu : voir `def.entetes_partie` ; la base ne les renomme pas)
    if e
      return e
    cfg = @config or {}
    e = @echelle!
    machine = "Machine (#{e.libelle} #{@niveau_propre cfg.niveau})"
    -- Les en-têtes sont INDEXÉS PAR LE NOM AFFICHÉ du camp (`def.noms_camps`) :
    -- la clé « blancs » emporte donc le camp reellement blanc. Sans le crochet,
    -- c'est exactement le comportement historique.
    t = {}
    for camp = 1, 2
      est_machine = cfg.machine and camp == (3 - (cfg.joueur or 1))
      t[@nom_camp camp] = if est_machine then machine else "Humain"
    t

  -- La partie en cours, sous la forme d'une table `bg_partie` (format brut
  -- d'archive) : jeu, date, en-têtes, résultat et journal des coups bruts
  -- (def.coups).
  .partie_courante = =>
    cfg = @config or {}
    resultat = "*"
    if @def.est_finie!
      -- def.resultat_partie, si le jeu publie le vainqueur. Sans elle, on ne
      -- SAURAIT pas qui a gagne : "*" vaut mieux qu'une nulle inventee.
      r = if type(@def.resultat_partie) == "function" then @def.resultat_partie! else nil
      resultat = r or "*"
    -- Les en-tetes du jeu sont indexes par le NOM AFFICHE du camp : on les
    -- relit par ces memes noms, pour que `blancs` porte bien le camp blanc
    -- (Go : le camp 2).
    entetes = @entetes_partie! or {}
    config = {machine: cfg.machine and true or false, joueur: cfg.joueur, niveau: cfg.niveau}
    -- Le jeu peutpublier une config propre : sans elle, une partie archivee
    -- du Go ne porterait pas sa taille et serait rejouee a la taille courante.
    propres = if type(@def.config_archive) == "function" then @def.config_archive! or {} else {}
    for cle, valeur in pairs propres
      config[cle] = valeur
    Partie.nouvelle {
      jeu: @def.nom
      date: @_horodatage!
      blancs: entetes.blancs
      noirs: entetes.noirs
      resultat: resultat
      config: config
      coups: @def.coups! or {}
    }

  -- Archive la partie en cours (bouton « Archiver la partie en cours » de la
  -- liste) : chemin | nil, erreur.
  .archiver = =>
    chemin, err = Archive.sauver @partie_courante!
    if chemin
      trace @def.nom, ": partie archivée", chemin
    else
      trace @def.nom, ": archivage impossible", tostring err
    chemin, err

  -- Archivage AUTOMATIQUE : dès qu'une partie est finie, une fois par partie.
  ._archiver_si_finie = =>
    return false if @_archive_faite
    return false unless @config
    return false unless @def.est_finie!
    @_archive_faite = true
    @archiver! ~= nil

  -- Config à appliquer pour retrouver une partie archivée (machine, camp de
  -- l'humain, niveau) ; le délai reste celui des réglages.
  .config_de_partie = (partie) =>
    cfg = (partie and partie.config) or {}
    courant = @config or {}
    {
      machine: cfg.machine and true or false
      joueur: cfg.joueur or courant.joueur or 1
      niveau: @niveau_propre(cfg.niveau or courant.niveau)
    }

  -- Reprend une partie archivée : `def.rejouer` rejoue ses coups bruts depuis
  -- la position initiale, puis la config de la partie est appliquée (sans
  -- reset : la position rejouée EST la nouvelle position de départ). Après
  -- cela l'annulation et la sauvegarde repartent de la position rejouée.
  -- vrai | faux, erreur.
  .reprendre = (partie) =>
    return false, "partie illisible" unless type(partie) == "table" and type(partie.coups) == "table"
    unless @def.rejouer
      return false, "ce jeu ne sait pas rejouer une partie archivée"
    -- La config de la partie est passee au jeu : c'est lui qui sait la remettre
    -- dans les etats qu'il archive (taille du goban, par exemple).
    avant = {@def.colonnes, @def.lignes}
    ok, err = @def.rejouer partie.coups, partie.config
    unless ok
      return false, err or "coup illégal dans la partie archivée"
    -- Geometrie changee par le rejeu (plateau a taille variable) : le jeu
    -- reconstruit tampon, gestes et barre AVANT l'application de la config.
    if type(@def.apres_reprise) == "function" and
       (avant[1] ~= @def.colonnes or avant[2] ~= @def.lignes)
      @def.apres_reprise @
    @historique = Historique.nouveau!
    @machine_reflechit = false
    cfg = @config_de_partie partie
    -- Une partie reprise DÉJÀ finie n'est pas réarchivée aussitôt : le drapeau
    -- est posé AVANT l'application de la config, qui redessine (et donc
    -- contrôle la fin).
    fini = @def.est_finie!
    @_archive_faite = fini
    -- Les réglages suivent la partie reprise (comme à l'ouverture d'une
    -- partie sauvegardée).
    Reglages.sauver @def.nom, {
      un_joueur: cfg.machine and true or false
      couleur: @couleur_de_camp cfg.joueur
    }
    @appliquer_config cfg, false
    true

  -- Bouton « Parties » : la liste des archives et leurs actions. Le module
  -- d'interface est optionnel (require protégé) : sans lui, un message.
  .ouvrir_parties = =>
    ok, Parties = pcall require, "bg_parties_ui"
    if ok and Parties and Parties.ouvrir
      Parties.ouvrir @
      return true
    InfoMessage = require "ui/widget/infomessage"
    UIManager\show InfoMessage\new text: "Parties indisponibles", modal: true
    false

  -- -- Nouvelle partie -----------------------------------------------------
  -- Le bouton « Nouvelle partie » ne demande RIEN : la partie démarre
  -- immédiatement avec les options mémorisées (Réglages). Seule la
  -- confirmation d'ABANDON d'une partie en cours subsiste (garde-fou contre
  -- les appuis involontaires).
  .ouvrir_nouvelle_partie = =>
    unless @def.est_finie!
      if Ouverture.doit_confirmer {coups_joues: @coups_joues!, finie: false}
        trace @def.nom, ": confirmation abandon"
        UIManager\show ConfirmBox\new {
          text: "Abandonner la partie en cours ?"
          ok_text: "Abandonner"
          cancel_text: "Continuer"
          modal: true
          ok_callback: -> @demarrer_nouvelle_partie!
        }
        return true
    @demarrer_nouvelle_partie!
    true

  -- -- Noms des camps -----------------------------------------------------
  -- La base suppose PARTOUT que le camp 1 s'appelle « blancs » et le camp 2
  -- « noirs » : c'est la convention de tous les jeux sauf le Go, où le camp 1
  -- est le camp des NOIRS. Un jeu peut donc fournir
  --   def.noms_camps = {"noirs", "blancs"}   -- camp 1, puis camp 2
  -- qui n'a effet QUE sur l'AFFICHAGE : boutons du choix de couleur, libellé
  -- « Couleur : », libellés de l'aide « mouvements possibles » et en-têtes
  -- d'archive. Sans ce crochet : {"blancs", "noirs"}, c'est-à-dire exactement
  -- le comportement historique (AUCUN changement pour les autres jeux).
  --
  -- Les valeurs MÉMORISÉES ne changent pas : la couleur mémorisée reste
  -- "blancs" = camp 1, "noirs" = camp 2 (clé interne, cf. `.cle_camp`), et la
  -- config et le .sav stockent toujours des numéros de camp.
  .noms_camps = =>
    n = @def and @def.noms_camps
    return {"blancs", "noirs"} unless type(n) == "table" and type(n[1]) == "string" and type(n[2]) == "string"
    n

  -- Nom AFFICHÉ du camp 1|2.
  .nom_camp = (n) => @noms_camps![n] or "blancs"

  -- Clé INTERNE d'un camp : "blancs" pour le camp 1, "noirs" pour le camp 2,
  -- quelle que soit leur appellation à l'écran (Go : les noirs sont le camp 1).
  .cle_camp = (n) => (n == 2) and "noirs" or "blancs"

  -- Camp correspondant à une couleur mémorisée, et couleur mémorisée d'un
  -- camp (la clé interne ci-dessus).
  .camp_de_couleur = (couleur) => (couleur == "noirs") and 2 or 1
  .couleur_de_camp = (n) => @cle_camp n

  -- Nom affiché d'une couleur MÉMORISÉE (« blancs » du Go = les noirs, à
  -- l'écran).
  .couleur_affichee = (couleur) =>
    return "hasard" if couleur == "hasard"
    @nom_camp @camp_de_couleur couleur

  .machine_possible = =>
    mp = @def.machine_possible
    mp = mp! if type(mp) == "function"
    mp = true if mp == nil
    mp

  -- Config d'une nouvelle partie, entièrement dérivée des réglages
  -- mémorisés : « Un joueur » (si le jeu accepte la machine), camp de
  -- l'humain (« hasard » est tiré à CHAQUE nouvelle partie) et niveau.
  .config_nouvelle_partie = =>
    defauts = Reglages.charger @def.nom, @def.echelle_niveau
    machine = defauts.un_joueur and @machine_possible! or false
    machine = false unless machine
    {
      machine: machine
      joueur: Ouverture.camp_depuis_couleur defauts.couleur
      niveau: defauts.niveau
    }

  -- Démarre la nouvelle partie avec les options configurées. Le hook
  -- optionnel def.avant_dialogue (utilisé par la rithmomachie pour l'écran des
  -- conditions de victoire) précède le démarrage : il reçoit la fonction de
  -- démarrage et ne lance rien lui-même. Son contrat est inchangé.
  .demarrer_nouvelle_partie = =>
    cfg = @config_nouvelle_partie!
    trace @def.nom, ": nouvelle partie", (cfg.machine and "machine") or "deux joueurs", cfg.joueur, cfg.niveau
    if @def.avant_dialogue
      @def.avant_dialogue -> @demarrer_partie cfg
    else
      @demarrer_partie cfg
    true

  -- -- Tour de la machine --------------------------------------------------
  .tour = =>
    @redessiner!
    return unless @config.machine
    return if @machine_reflechit
    return unless @def.a_la_machine @config
    @jouer_coup_machine!

  .nouvel_adversaire = =>
    niveau = @niveau_propre @config.niveau
    delai_ms = floor((@config.delai or 0.3) * 1000)
    if @def.controleur
      @def.controleur niveau, delai_ms
    else
      Adversaire.nouveau {niveau: niveau, delai_min: delai_ms}

  .jouer_coup_machine = =>
    @machine_reflechit = true
    @_t0_reflexion = os.clock!
    @position_ai = @def.position_ia!
    @adversaire = @nouvel_adversaire!
    @adversaire\reflechir @position_ai, (coup) -> @appliquer_coup_machine coup
    @redessiner!

  .appliquer_coup_machine = (coup) =>
    if @_t0_reflexion
      -- Trace au niveau warn (visible dans le journal de l'emulateur, le
      -- niveau dbg par defaut etant masque) : prouve qu'un coup machine a bien
      -- ete rendu, avec la duree ecoulee.
      ms = floor((os.clock! - @_t0_reflexion) * 1000)
      trace "adversaire : coup rendu en #{ms} ms"
      @_t0_reflexion = nil
    @machine_reflechit = false
    if @adversaire
      @adversaire\fermer!
      @adversaire = nil
    if coup == nil
      -- Machine sans coup : la position n'a pas change. On appelle quand meme
      -- `def.appliquer_coup_machine` (c'est lui qui pose le message « La
      -- machine n'a pas trouve de coup. », qui doit rester affiche), mais on
      -- n'empile RIEN dans l'historique (aucun coup joue) et surtout on ne
      -- rappelle PAS `tour` : la machine etant toujours au trait, elle serait
      -- relancee indefiniment toutes les 150 ms, en faisant grossir
      -- l'historique d'annulation.
      if @def.a_la_machine @config
        @def.appliquer_coup_machine coup, @position_ai
      @position_ai = nil
      @sauver!
      @_maj_barre!
      @redessiner!
      return true
    if @def.a_la_machine @config
      @historique\pousser @def.exporter!
      @def.appliquer_coup_machine coup, @position_ai
    @position_ai = nil
    @sauver!
    @_maj_barre!
    @redessiner!
    -- Rappel systematique, y compris pour un coup « retrait » qui ne change
    -- pas le trait : la machine doit alors rejouer jusqu'a son coup normal.
    @tour!
    true

  ._annuler_reflexion = =>
    if @adversaire
      @adversaire\annuler! if @adversaire.annuler
      @adversaire\fermer!
      @adversaire = nil
    @machine_reflechit = false
    @position_ai = nil
    true

  -- -- Annulation ----------------------------------------------------------
  ._restaurer_dernier = =>
    s = @historique\annuler!
    if s then @def.importer s else false

  .peut_annuler = => @historique\peut_annuler!

  .coups_joues = => @def.coups_joues!

  .annuler = =>
    if @config.machine and @machine_reflechit
      @_annuler_reflexion!
      @_restaurer_dernier!
    elseif @config.machine
      @_restaurer_dernier!
      @_restaurer_dernier!
    else
      @_restaurer_dernier!
    trace @def.nom, ": annuler"
    @sauver!
    @_maj_barre!
    @redessiner!
    true

  -- -- Regles --------------------------------------------------------------
  -- Ouvre les regles du jeu dans une fenetre deroulante (TextViewer). Le
  -- module de textes `bg_regles` est optionnel : sans lui (ou sans texte pour
  -- ce jeu), une InfoMessage « Règles indisponibles » est affichee. Le
  -- TextViewer recoit modal: true pour passer AU-DESSUS du plateau modal
  -- (un dialogue non modal serait masque par la pile de UIManager).
  .ouvrir_regles = =>
    ok, Regles = pcall require, "bg_regles"
    -- Cle du texte : `def.regles_nom` pour une variante (Chess 960), sinon le
    -- nom du jeu (comportement historique).
    cle = @def.regles_nom or @def.nom
    texte = ok and Regles and Regles.texte and Regles.texte cle
    unless texte
      InfoMessage = require "ui/widget/infomessage"
      UIManager\show InfoMessage\new text: "Règles indisponibles", modal: true
      return true
    titre = (ok and Regles and Regles.titre and Regles.titre cle) or @def.titre
    TextViewer = require "ui/widget/textviewer"
    UIManager\show TextViewer\new {title: titre, text: texte, modal: true}
    trace @def.nom, ": règles ouvertes"
    true

  -- -- Reglages ------------------------------------------------------------
  -- Dialogue modal, une ligne par reglage, l'etat courant dans le libelle :
  --   [ ]/[x] Un joueur        (seulement si def.machine_possible) ; effet
  --                             IMMEDIAT sur la partie en cours
  --   Couleur : …              (seulement si « Un joueur » est coche) ; ne
  --                             change PAS les camps en cours
  --   Niveau : N               (idem) ; SpinWidget KOReader 1..10
  --   Mouvements possibles…
  --   [x]/[ ] Analyse en arrière-plan  (seulement si def.coups) ; bascule le
  --                             reglage Reglages.analyse_fond (DEF AUT VRAI)
  --   [x]/[ ] Évaluer chaque coup    (idem) ; qualification du dernier coup
  --                             dans le texte d'etat (Reglages.eval_coup, DEF
  --                             AUT FAUX)
  --   [x]/[ ] Montrer le meilleur coup (idem) ; « meilleur : <coup> » quand le
  --                             coup joue differe du meilleur (Reglages.meilleur_coup,
  --                             DEF AUT FAUX)
  --   Delai de la machine : …  (immediate / 0,3 s / 1 s)
  --   Taille des icones
  --   … lignes de def.reglages_extra (facultatif, defaut : aucune)
  -- Apres chaque bascule, l'etape est rouverte (le libelle montre l'etat).
  -- Case a cocher : la police d'interface de KOReader (DroidSansMono, scfont)
  -- ne contient ni U+2611 ni U+2610 : on ecrit donc « [x] » / « [ ] ».
  .ouvrir_reglages = =>
    local basculer_aide, choisir_aide, choisir_taille, choisir_couleur, choisir_delai, choisir_niveau, poser_niveau, poser_delai, principal, basculer_unjoueur, sauver_unjoueur, texte_delai, texte_couleur, basculer_analyse_fond, texte_analyse_fond, texte_eval_coup, texte_meilleur_coup, basculer_option, basculer_eval_coup, basculer_meilleur_coup
    ButtonDialog = require "ui/widget/buttondialog"
    etape = nil
    -- Ferme l'etape courante et OUBLIE ce dialogue : sans cet oubli, un
    -- reglage propre au jeu qui rouvre les reglages (Go : « Komi », « Pierres
    -- mortes ») empile deux dialogues — il faut alors deux Escape.
    fermer = ->
      if etape
        UIManager\close etape
        etape = nil
      true
    -- Persistance du mode « Un joueur ». `un_joueur` EST l'etat
    -- « contre la machine » : la partie en cours fait foi.
    sauver_unjoueur = ->
      Reglages.sauver @def.nom, {un_joueur: @config.machine and true or false}
    texte_delai = ->
      d = @config.delai or 0.3
      libelle = if d <= 0.001 then "reponse immediate" else if d < 0.6 then "0,3 s" else "1 s"
      "Délai de la machine : #{libelle}"
    -- Libelle de la couleur MEMORISEE, traduit dans le nom AFFICHE du camp
    -- (Go : la cle interne « blancs » = le camp 1, affiche « noirs »).
    texte_couleur = ->
      "Couleur : " .. @couleur_affichee(Reglages.charger(@def.nom).couleur or "blancs")
    -- Cocher « Un joueur » : l'humain prend le camp memorise (hasard ->
    -- on garde le camp courant), la machine prend l'autre et joue si c'est son
    -- tour. Decocher : retour a deux joueurs, reflexion en cours annulee.
    basculer_unjoueur = ->
      if @config.machine
        @config.machine = false
        @_annuler_reflexion!
      else
        @config.machine = true
        -- La couleur memorisee est une CLE INTERNE ("noirs" = camp 2,
        -- whatever le nom affiche) : le camp en decoule par inversion.
        @config.joueur = @camp_de_couleur(Reglages.charger(@def.nom).couleur)
      @orien = @def.orientation and @def.orientation(@config) or false
      @sauver_config!
      sauver_unjoueur!
      trace @def.nom, ": un joueur", @config.machine
      @redessiner!
      @tour! if @config.machine
      principal!
      true
    choisir_couleur = ->
      fermer!
      poser = (c) ->
        Reglages.sauver @def.nom, {couleur: c}
        trace @def.nom, ": couleur", c
        principal!
      -- Libelles = noms AFFICHES des camps ; la valeur memorisee reste la
      -- cle interne du camp (« blancs » = camp 1, meme si affiche « noirs »).
      noms = @noms_camps!
      n1, n2 = noms[1], noms[2]
      lignes = {
        {{text: (majuscule n1), callback: -> poser "blancs"}}
        {{text: (majuscule n2), callback: -> poser "noirs"}}
        {{text: "Hasard", callback: -> poser "hasard"}}
      }
      etape = ButtonDialog\new {title: @def.titre, modal: true, buttons: lignes}
      UIManager\show etape
    poser_niveau = (n) ->
      n = @niveau_borne n
      @config.niveau = n
      Reglages.sauver @def.nom, {niveau: n}
      @sauver_config!
      trace @def.nom, ": niveau", n
      principal!
    -- Saisie du niveau : SpinWidget KOReader, dont la plage et le pas sont
    -- ceux de l'échelle du jeu (1..10 partout, 1350..2850 par 50 aux échecs).
    choisir_niveau = ->
      e = @echelle!
      SpinWidget = require "ui/widget/spinwidget"
      fermer!
      etape = SpinWidget\new {
        title_text: "Niveau de difficulté"
        value: @niveau_propre @config.niveau
        value_min: e.min
        value_max: e.max
        value_step: e.pas
        value_hold_step: e.pas * 2
        modal: true
        callback: (w) -> poser_niveau w.value
      }
      UIManager\show etape
    poser_delai = (d) ->
      @config.delai = d
      Reglages.sauver @def.nom, {delai: d}
      @sauver_config!
      trace @def.nom, ": delai", d
      principal!
    -- Delai de la machine : son propre bouton (les trois choix historiques).
    choisir_delai = ->
      fermer!
      lignes = {
        {{text: "Reponse immediate", callback: -> poser_delai 0}}
        {{text: "Reponse apres 0,3 s", callback: -> poser_delai 0.3}}
        {{text: "Reponse apres 1 s", callback: -> poser_delai 1}}
      }
      etape = ButtonDialog\new {title: @def.titre, modal: true, buttons: lignes}
      UIManager\show etape
    choisir_taille = ->
      fermer!
      lignes = {
        {{text: "Taille des icônes : petite", callback: -> @appliquer_taille_icone 48}}
        {{text: "Taille des icônes : moyenne", callback: -> @appliquer_taille_icone 64}}
        {{text: "Taille des icônes : grande", callback: -> @appliquer_taille_icone 88}}
      }
      etape = ButtonDialog\new {title: @def.titre, modal: true, buttons: lignes}
      UIManager\show etape
    -- Option commune « afficher les mouvements possibles », definie PAR
    -- JOUEUR : contre la machine un seul bouton (l'humain), a deux joueurs un
    -- bouton par camp. Le clic bascule la valeur, la persiste, met a jour
    -- @config.aide, redessine et rouvre l'etape (etat affiche).
    basculer_aide = (num) ->
      aide = @config.aide or {j1: false, j2: false}
      aide = {j1: aide.j1 and true or false, j2: aide.j2 and true or false}
      aide["j#{num}"] = not aide["j#{num}"]
      @config.aide = aide
      Reglages.sauver @def.nom, {aide: aide}
      trace @def.nom, ": mouvements possibles joueur #{num}", (aide["j#{num}"] and "oui") or "non"
      @redessiner!
      choisir_aide!
    choisir_aide = ->
      fermer!
      aide = @config.aide or {j1: false, j2: false}
      etat = (v) -> v and "oui" or "non"
      noms = @noms_camps!
      n1, n2 = noms[1], noms[2]
      lignes = nil
      if @config.machine
        moi = @config.joueur or 1
        lignes = {
          {{text: "Afficher mes mouvements possibles : #{etat aide["j#{moi}"]}", callback: -> basculer_aide moi}}
        }
      else
        lignes = {
          {{text: "#{majuscule n1} : #{etat aide.j1}", callback: -> basculer_aide 1}}
          {{text: "#{majuscule n2} : #{etat aide.j2}", callback: -> basculer_aide 2}}
        }
      etape = ButtonDialog\new {title: @def.titre, modal: true, buttons: lignes}
      UIManager\show etape
    -- Option « analyse en arrière-plan » : réglage commun à tous les jeux qui
    -- tiennent un journal, DÉFAUT VRAI (seule la valeur fausse explicite le
    -- désactive). Le clic bascule la valeur, la persiste et rouvre l'étape.
    texte_analyse_fond = ->
      actif = (Reglages.charger @def.nom).analyse_fond
      "#{actif and "[x]" or "[ ]"} Analyse en arrière-plan"
    basculer_analyse_fond = ->
      actif = (Reglages.charger @def.nom).analyse_fond
      actif = not actif
      Reglages.sauver @def.nom, {analyse_fond: actif}
      trace @def.nom, ": analyse en arrière-plan", actif
      principal!
      true
    -- Options d'ENTRAINEMENT, INDEPENDANTES et désactivées par défaut (seule la
    -- valeur VRAIE les active), pour les jeux qui tiennent un journal :
    --   « Évaluer chaque coup »  : qualification du dernier coup dans la zone de
    --                             texte d'état (« bon coup (−0,03) »)
    --   « Montrer le meilleur coup » : « meilleur : <coup> » quand le meilleur
    --                             coup du moteur diffère du coup joué
    -- Elles n'ont d'effet que si l'analyse en arrière-plan est active : le
    -- libellé le rappelle quand elle est désactivée.
    texte_eval_coup = ->
      r = Reglages.charger @def.nom
      "#{r.eval_coup and "[x]" or "[ ]"} Évaluer chaque coup" .. (r.analyse_fond and "" or " (nécessite l'analyse en arrière-plan)")
    texte_meilleur_coup = ->
      r = Reglages.charger @def.nom
      "#{r.meilleur_coup and "[x]" or "[ ]"} Montrer le meilleur coup" .. (r.analyse_fond and "" or " (nécessite l'analyse en arrière-plan)")
    basculer_option = (cle) ->
      r = Reglages.charger @def.nom
      r[cle] = not r[cle]
      Reglages.sauver @def.nom, {[cle]: r[cle]}
      trace @def.nom, ": #{cle}", r[cle]
      principal!
      true
    basculer_eval_coup = -> basculer_option "eval_coup"
    basculer_meilleur_coup = -> basculer_option "meilleur_coup"
    principal = ->
      fermer!
      lignes = {}
      if @machine_possible!
        etat = if @config.machine then "[x]" else "[ ]"
        lignes[#lignes + 1] = {{text: "#{etat} Un joueur", callback: basculer_unjoueur}}
      if @config.machine
        lignes[#lignes + 1] = {{text: texte_couleur!, callback: choisir_couleur}}
        lignes[#lignes + 1] = {{text: @texte_niveau!, callback: choisir_niveau}}
      lignes[#lignes + 1] = {{text: "Mouvements possibles…", callback: choisir_aide}}
      lignes[#lignes + 1] = {{text: texte_analyse_fond!, callback: basculer_analyse_fond}} if @def.coups
      lignes[#lignes + 1] = {{text: texte_eval_coup!, callback: basculer_eval_coup}} if @def.coups
      lignes[#lignes + 1] = {{text: texte_meilleur_coup!, callback: basculer_meilleur_coup}} if @def.coups
      lignes[#lignes + 1] = {{text: texte_delai!, callback: choisir_delai}}
      lignes[#lignes + 1] = {{text: "Taille des icônes", callback: choisir_taille}}
      -- Reglages PROPRES AU JEU (facultatifs) : `def.reglages_extra (base)`
      -- rend une liste de lignes {text, callback} ajoutees APRES les reglages
      -- communs. La fonction est appelee en FONCTION SIMPLE (fleche fine chez
      -- le jeu, argument `base` explicite) : le jeu y lit et ecrit ses reglages
      -- comme les communs (Reglages.ouvrir / Reglages.sauver). Aucun jeu n'en
      -- fournit tant qu'il n'a pas de reglage propre.
      if @def.reglages_extra
        for l in *@def.reglages_extra @
          lignes[#lignes + 1] = l
      etape = ButtonDialog\new {title: @def.titre, modal: true, buttons: lignes}
      UIManager\show etape
    -- Rappel du dialogue des reglages courant, pour qu'un reglage PROPRE au jeu
    -- (Go : « Komi », « Pierres mortes ») puisse le fermer avant de le rouvrir
    -- au lieu de l'empiler.
    @_fermer_reglages = fermer
    principal!
    true

  -- Ferme le dialogue des reglages s'il est ouvert (idempotent). A appeler par
  -- un reglage propre au jeu AVANT `ouvrir_reglages`, comme les choix de la
  -- base (`choisir_couleur`, `choisir_delai`…) qui font tous `fermer!`.
  .fermer_reglages = =>
    @_fermer_reglages! if @_fermer_reglages
    true

  -- -- Affichage -----------------------------------------------------------
  -- Joueur dont on affiche l'aide : contre la machine, le joueur humain
  -- (config.joueur) ; a deux joueurs, celui AU TRAIT, fourni par la fonction
  -- optionnelle def.joueur_au_trait (defaut : config.joueur).
  .joueur_aide = =>
    jaf = @def.joueur_au_trait
    j = if @config.machine then @config.joueur else (jaf and jaf() or @config.joueur)
    j = @config.joueur or 1 unless j == 1 or j == 2
    j

  .ctx = =>
    aide = @config.aide or {j1: false, j2: false}
    j = @joueur_aide!
    -- pieces_tournees : a deux humains, pieces tournees de 180 deg. pour le
    -- joueur assis en haut (lecture de la position). Voir en-tete.
    pt = false
    if not @config.machine
      trait = (@def.joueur_au_trait and @def.joueur_au_trait! or @config.joueur) or 1
      -- Joueur EN HAUT du plateau non retourne : def.joueur_haut (defaut 2) ;
      -- le retournement echange les places.
      haut = @def.joueur_haut or 2
      haut = 3 - haut if @orien
      pt = trait == haut
    {nuit: Device.screen.night_mode, orientation: @orien, u: @u, aide: aide["j#{j}"] and true or false, pieces_tournees: pt}

  -- Lignes d'analyse du DERNIER coup, dues aux deux options d'ENTRAINEMENT
  -- « Évaluer chaque coup » (qualification « classe (perte) ») et « Montrer le
  -- meilleur coup » (« meilleur : <coup> », seulement s'il diffère du coup
  -- joué), INDEPENDANTES et désactivées par défaut (Reglages.eval_coup /
  -- Reglages.meilleur_coup).
  --
  -- Elles ne s'affichent qu'APRÈS le coup, jamais avant, et avec RETARD : les
  -- deux positions nécessaires (avant et après le coup) sont fournies par le
  -- Fond d'analyse en arrière-plan, qui les calcule plus tard, par tranches.
  -- Tant qu'elles manquent, la liste est VIDE — le jeu n'est jamais bloqué, et
  -- la ligne apparaît d'elle-même quand l'évaluation arrive (voir
  -- `.apres_eval_fond`, branché sur l'option `apres_eval` du Fond).
  --
  -- Rien ne s'affiche non plus si l'analyse en arrière-plan est désactivée
  -- (Reglages.analyse_fond), les deux options n'ayant alors aucun effet.
  --
  -- UNE SEULE LIGNE, même quand les deux options s'appliquent : « bon coup
  -- (−0,03) — meilleur : d4 », le séparateur « — » étant celui de la
  -- visionneuse (`bg_visionneuse.libelle_annotation`). La zone de texte d'état
  -- est de HAUTEUR FIXE (bg_disposition) et ne tient que deux ou trois lignes :
  -- chaque ligne prise est une ligne de moins pour l'état de la partie.
  .lignes_analyse = =>
    lignes = {}
    return lignes unless @fond and @def and @def.coups
    r = Reglages.charger @def.nom
    eval_coup = r.eval_coup
    meilleur = r.meilleur_coup
    return lignes unless eval_coup or meilleur
    return lignes unless r.analyse_fond
    ok_c, coups = pcall (-> @def.coups!)
    return lignes unless ok_c and type(coups) == "table"
    n = #coups
    return lignes if n < 1
    ok_e, res = pcall (-> @fond\evals_pour coups)
    return lignes unless ok_e and type(res) == "table"
    evals = res.evals or {}
    -- Position AVANT le coup n et position APRÈS : il faut les deux.
    ev_avant = evals[n]
    ev_apres = evals[n + 1]
    return lignes unless ev_avant and ev_apres
    traits = res.traits or {}
    -- `matériel` n'est PAS fourni : la classe « brillant » n'est donc pas
    -- calculée (elle exige deux demi-coups et le matériel des deux camps).
    trait_avant = traits[n]
    ok_a, annotations = pcall Analyse.classer, {ev_avant, ev_apres}, {coups[n]}, {trait: (k) -> trait_avant or 1}
    a = ok_a and type(annotations) == "table" and annotations[1] or nil
    return lignes unless a
    -- Qualification (« classe (perte) ») si l'option est active…
    qualification = if eval_coup then Annotations.libelle_classe a else nil
    -- …et meilleur coup du moteur dans la position D'AVANT (ev_avant), UNIQUEMENT
    -- s'il diffère du coup joué (rien à dire sinon).
    coup = if meilleur and a.meilleur and a.coup and a.meilleur ~= a.coup
      "meilleur : #{a.meilleur}"
    -- UNE seule ligne : les deux infos, séparées par « — » (format visionneuse).
    if qualification and coup
      lignes[#lignes + 1] = "#{qualification} — #{coup}"
    else if qualification
      lignes[#lignes + 1] = qualification
    else if coup
      lignes[#lignes + 1] = coup
    lignes

  -- ORDRE D'AFFICHAGE (la zone de texte est de hauteur fixe : ce qui déborde
  -- est COUPÉ) : l'état de la partie d'abord, l'analyse du dernier coup ensuite,
  -- puis le dernier coup noté, puis la réflexion de la machine.
  .statut = =>
    lignes = @def.texte_statut! or {}
    for l in *@lignes_analyse!
      lignes[#lignes + 1] = l
    if @def.noter_dernier
      texte = @def.noter_dernier!
      lignes[#lignes + 1] = texte if texte and texte != ""
    lignes[#lignes + 1] = "La machine réfléchit…" if @machine_reflechit
    table.concat lignes, "\n"

  -- Une évaluation du Fond vient d'arriver : on ne rafraichit que le TEXTE
  -- d'état (le plateau n'a pas bougé). Sans effet si la fenêtre est fermée ou
  -- si le texte est déjà celui affiché — donc aucun refresh e-ink inutile.
  .apres_eval_fond = =>
    return false if @_fenetre_fermee
    t = @statut!
    return false unless @texte and t != @_statut_affiche
    @_statut_affiche = t
    @texte\setText t
    -- `setDirty` vise une FENÊTRE : le texte d'état n'en est pas une (c'est un
    -- enfant de l'OverlapGroup du plateau), si bien que `setDirty @texte` ne
    -- repeignait rien — la ligne d'analyse n'apparaissait qu'au redessin
    -- suivant (vu dans l'émulateur). On marque la fenêtre du plateau, limitée
    -- au cadre du texte quand il est connu.
    UIManager\setDirty @, -> "ui", (@texte.dimen or (@[1] and @[1][1] and @[1][1].dimen))
    true

  .redessiner = =>
    @def.dessiner @bb, @u, @ctx!
    -- L'apercu de marge (def.apercu) suit le MEME point de redessin que le
    -- plateau : coup, annulation, reprise, nouvelle partie, orientation.
    @_dessiner_apercu!
    -- Le TEXTE D'ETAT est une fenetre distincte du plateau, et son refresh est
    -- lui aussi distinct : `UIManager\setDirty @texte` (fait par KOReader quand
    -- le TEXTE change) etait absent — un changement de TEXTE SEUL (la ligne
    -- « La machine reflechit… » au demarrage d'une reflexion, un message de
    -- refus) n'atteignait donc jamais l'ecran, meme plateau redessine. On ne
    -- marque que ce qui change vraiment, pour ne pas payer un refresh e-ink a
    -- chaque redessin.
    @apres_eval_fond!
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    -- Une partie finie est archivée une fois pour toutes, dès qu'elle s'affiche.
    @_archiver_si_finie!
    true

  ._maj_barre = =>
    return unless @barre
    return unless @barre
    annuler = @barre.boutons[2]
    if annuler
      annuler.actif = @peut_annuler!
      annuler.dim = not annuler.actif
      annuler.icone_widget.dim = annuler.dim if annuler.icone_widget
    if @def.extra_actif
      for b in *@barre.boutons
        if b.action == "extra"
          b.actif = @def.extra_actif b.nom
          b.dim = not b.actif
          b.icone_widget.dim = b.dim if b.icone_widget
    true

  -- Reconstruit la barre d'icones (utile a un bouton extra a bascule dont
  -- l'icone depend de l'etat) : nouvelles icones, nouvelles zones tactiles,
  -- redessin. La disposition ne change pas (meme nombre de boutons).
  .rafraichir_barre = =>
    return false unless @barre and @groupe
    @barre = Barre.construire {disposition: @disposition, peut_annuler: @peut_annuler!, extras: @_extras!}
    @groupe[#@groupe] = Barre.widget @barre
    @init_gestes!
    @_maj_barre!
    @redessiner!
    true

  -- -- Interaction ---------------------------------------------------------
  .vers_case = (x, y) =>
    p = @disposition.plateau
    c = 1 + floor (x - p.x) / @u
    r = 1 + floor (y - p.y) / @u
    c = max 1, min(@def.colonnes, c)
    r = max 1, min(@def.lignes, r)
    c, r = Notation.pivoter c, r, @def.colonnes, @def.lignes if @orien
    {c, r}

  ._dans_plateau = (x, y) =>
    p = @disposition.plateau
    x >= p.x and x < p.x + p.w and y >= p.y and y < p.y + p.h

  .taps_bloques = =>
    @config.machine and (@machine_reflechit or not @def.cote_humain(@config))

  -- Enveloppe une mutation humaine (un tap ou un bouton extra) : empile
  -- l'instantane AVANT si l'etat a change, sauve, redessine et relance le tour
  -- de machine. Utilisee par `_coup_humain` et par `def.action_extra`.
  .jouer_humain = (fn) =>
    avant = @def.exporter!
    change = fn!
    if change
      @historique\pousser avant
      trace @def.nom, ": coup joué"
      @sauver!
    @_maj_barre!
    @redessiner!
    @tour! if change
    true

  ._coup_humain = (x, y) =>
    {c, r} = @vers_case x, y
    @jouer_humain -> @def.tap c, r

  .action_bouton = (action) =>
    switch action
      when "nouvelle_partie" then @ouvrir_nouvelle_partie!
      when "annuler" then @annuler! if @peut_annuler!
      when "reglages" then @ouvrir_reglages!
      when "regles" then @ouvrir_regles!
      when "parties" then @ouvrir_parties!
      when "quitter" then UIManager\close @
    true

  .onTap = (_, g) =>
    pos = g.pos
    x = pos.x or pos[1]
    y = pos.y or pos[2]
    trace @def.nom, ": tap", math.floor(x), math.floor(y)
    b = Barre.trouver @barre, x, y
    if b
      trace @def.nom, ": bouton", b.nom
      if b.action == "extra"
        if @def.action_extra
          @def.action_extra b.nom, @
        elseif Barre.declencher b
          @_maj_barre!
          @sauver!
          @redessiner!
      else
        @action_bouton b.action
      return true
    if @_dans_plateau x, y
      return true if @taps_bloques!
      @_coup_humain x, y
    true

  .onHold = (_, g) =>
    pos = g.pos
    x = pos.x or pos[1]
    y = pos.y or pos[2]
    b = Barre.trouver @barre, x, y
    if b
      trace @def.nom, ": appui long", b.nom
      Barre.afficher_nom b.nom
      return true
    -- Plateau : inspecteur PROPRE au jeu (def.appui_long, case MOTEUR comme
    -- def.tap). Sans ce crochet, rien ne se passe : comportement inchange.
    if @def.appui_long and @_dans_plateau x, y
      {c, r} = @vers_case x, y
      trace @def.nom, ": appui long plateau", c, r
      @def.appui_long c, r
      @redessiner!
    true

  -- -- Affichage / fermeture ----------------------------------------------
  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1] and @[1][1] and @[1][1].dimen
    if @barre
      for b in *@barre.boutons
        trace @def.nom, ": bouton", b.nom, b.rect.x, b.rect.y, b.rect.w, b.rect.h
    true

  .onCloseWidget = =>
    @def.avant_fermeture @ if @def.avant_fermeture
    @_annuler_reflexion!
    -- La fenêtre est fermée : plus aucun rafraîchissement de texte d'état — le
    -- Fond peut encore rendre une évaluation après la fermeture du plateau.
    @_fenetre_fermee = true
    -- L'analyse en arrière-plan s'arrête avec le plateau (évaluation annulée,
    -- boucle déprogrammée, évaluateur refermé).
    @fond\fermer! if @fond
    @ges_events = {}
    UIManager\setDirty nil, "full"
    true

-- `etendre def` renvoie la classe du jeu : BasePlateau + champ def.
BasePlateau.etendre = (def) ->
  assert def and def.nom, "bg_plateau : def.nom requis"
  assert def.colonnes and def.lignes, "bg_plateau : def.colonnes/lignes requis"
  BasePlateau\extend {def: def}

{
  :BasePlateau
}

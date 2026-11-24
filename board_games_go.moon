-- board_games_go.moon
-- Go, adopte de la base factorisee bg_plateau (lot 4 : contre la MACHINE,
-- moteur MCTS `ai_go` ; le mode a deux joueurs reste disponible).
--
-- Ce module ne contient QUE ce qui est propre au goban : le dessin du
-- goban et des pierres, l'interaction (toucher une intersection), la taille
-- variable du plateau, le komi de la PARTIE (lu dans KM d'un SGF, conserve
-- avec elle, jamais pris dans le reglage en cours), le texte d'etat, le
-- resultat en regle chinoise et le contrat commun (journal, export/import,
-- sauvegarde). Tout le cycle de vie
-- commun (ouverture, disposition, barre d'icones, annulation, reglages,
-- sauvegarde/reprise, fermeture) vient de `bg_plateau.BasePlateau.etendre
-- def`.
--
-- Representation : le moteur (bg_go) indexe le plateau en plateau[y][x],
-- x et y = 1..taille ; les NOIRS (camp 1) commencent et le camp 2 est le
-- blanc. A l'ecran, ce sont les CENTRES des cases qui portent les
-- intersections du goban : la ligne x du goban passe donc par le pixel
-- (x - 0.5) * u, et un tap sur la case (x, y) joue l'intersection (x, y).
-- Notation (celle du camp des noirs, comme dans bg_go) : colonnes a..t SANS
-- le 'i', rangee 1 EN BAS. Pas d'orientation : le plateau n'est jamais
-- retourne.
--
-- Taille variable : `def.colonnes` / `def.lignes` sont des CHAMPS NUMERIQUES
-- (la base les lit a chaque `_recalculer`, dans `vers_case` et dans
-- bg_visionneuse). Ils sont fixes AVANT la creation du widget, dans
-- `charger_sauvegarde` (appele par la base avant `_recalculer`) : d'apres la
-- partie reprise (go.sav, dont la premiere ligne est la taille) si elle
-- existe, sinon d'apres le reglage memorise. Le bouton extra « Taille »
-- cycle 9 -> 13 -> 19 et redemarre une partie neuve de la taille choisie.

Blitbuffer = require"ffi/blitbuffer"
Dispatcher = require"dispatcher"
UIManager = require"ui/uimanager"
WidgetContainer = require"ui/widget/container/widgetcontainer"
ConfirmBox = require"ui/widget/confirmbox"
DataStorage = require"datastorage"
import floor, max from math
_ = require"gettext"
jeu = require"bg_go"
Score = require"bg_go_score"
AiGo = require"ai_go"
EvalGo = require "bg_eval_go"
Adversaire = require"adversaire"
BasePlateau = require("bg_plateau").BasePlateau
Ouverture = require("bg_ouverture").Ouverture
Reglages = require("bg_ouverture").Reglages
Sgf = require "bg_sgf"
Partie = require "bg_partie"
Notation = require "bg_notation"
ui_common = require"ui_common"

-- Tailles propostees, dans l'ordre du cycle du bouton « Taille ».
TAILLES = {9, 13, 19}
TAILLE_DEFAUT = 9
-- Komi : valeur par DEFAUT du REGLAGE « Komi » (cf. `komi_courant`), lue a sa
-- source `ai_go.KOMI`. Le reglage ne fixe que le komi des NOUVELLES parties :
-- une partie en cours, importee ou reprise, garde le sien (`komi_partie`).
KOMI = AiGo.KOMI
-- Komi proposés par le reglage, dans l'ordre du menu ; KOMI est le défaut.
KOMIS = {0, 5.5, 6.5, 7.5}
-- Noms des camps, dans l'ordre du moteur : 1 = noirs, 2 = blancs.
joueurs = {"noirs", "blancs"}
-- Couture de TEST du moteur : nil en usage normal (le `def.controleur` passe
-- alors `AiGo.moteur`). Les tests y injectent une fabrique de meme contrat
-- bornee en iterations — le test ecrit
--   Mo.MOD.MOTEUR_TEST = (position, niveau, horloge) ->
--     AiGo.moteur position, niveau, {iterations_max: 200}
-- (`Mo` = le module retourne par `require "board_games_go"`) — pour que la
-- reflexion soit immediate et deterministe tout en passant par le VRAI MCTS.
-- Le module exporte cette table : la couture est lisible et modifiable depuis
-- l'exterieur, sans jamais toucher a `def.controleur`.
MOD = {MOTEUR_TEST: nil}
-- Motifs de refus d'un coup, tels que rendus par `bg_go.verifier_coup`
-- ("occupée", "suicide", "ko", "hors plateau").
messages = {
  ["occupée"]: "Case occupée : pierre déjà posée."
  ["suicide"]: "Suicide interdit : ce groupe n'aurait aucune liberté."
  ["ko"]: "Ko : cette position a déjà été vue."
  ["hors plateau"]: "Coup hors du goban."
}
-- Points « hoshi » (étoiles) aux positions standard, en {x, y} moteur.
HOSHI = {
  [9]: {{3, 3}, {3, 7}, {7, 3}, {7, 7}, {5, 5}}
  [13]: {{4, 4}, {4, 10}, {10, 4}, {10, 10}, {7, 7}}
  [19]: {{4, 4}, {4, 10}, {4, 16}, {10, 4}, {10, 10}, {10, 16}, {16, 4}, {16, 10}, {16, 16}}
}

-- Message de refus court, affiche dans le texte d'etat jusqu'au coup suivant.
message = nil
-- Taille courante du goban (memorisee, et rechargee a chaque ouverture).
taille_courante = TAILLE_DEFAUT
-- `def` est construit plus bas : declare ici pour que les fonctions qui le
-- referment (fixer_taille...) le voient comme un local et non comme un global.
local def

-- Journalisation facultative (fabrique commune `ui_common.traceur`, variante
-- a prefixe PAR APPEL : les appels passent deja « go : ... » en premier
-- argument). Sans `logger` de KOReader, silencieuse.
trace = ui_common.traceur!

-- Un nombre en notation francaise (38.5 -> "38,5").
fr = (v) ->
  tostring(v)\gsub "%.", ","

-- Komi MEMORISE (reglage « Komi »), ou KOMI si rien n'est memorise, si la
-- valeur lue n'est pas un nombre, ou si elle n'est pas un des komis proposes.
-- Ce n'est QU'une valeur de depart : elle n'est appliquee qu'a une partie
-- NEUVE, jamais a une partie deja en cours (importee, reprise ou sauvegardee).
komi_courant = ->
  v = nil
  ok, err = pcall ->
    v = tonumber (Reglages.ouvrir "go")\readSetting "komi"
  return KOMI unless ok and v
  for k in *KOMIS
    return v if k == v
  KOMI

-- Komi de la PARTIE courante : porte par `jeu.komi` (SGF `KM`, archive
-- `[Komi]`, go.sav, instantane d'annulation). `nil` seulement pour une partie
-- creee directement par le moteur sans komi (tests, ancienne sauvegarde) :
-- on retombe alors sur le reglage pour rester compatible.
komi_partie = -> jeu.komi or komi_courant!

-- ===========================================================================
-- Pierres mortes (marquage facultatif)
-- ===========================================================================
-- Reglage « Pierres mortes » : OUI ou NON, NON par defaut (comportement
-- d'origine : decompte chinois sur le plateau BRUT, sans marquage). Quand le
-- reglage est actif et que la partie est finie (deux passages), le joueur
-- marque les groupes morts : un tap bascule le GROULE entier, et le decompte
-- les retire (`Score.score plateau, komi, morts`). Le marquage est
-- TRANSITOIRE : il est efface par l'annulation, par une nouvelle partie et
-- par tout nouveau coup (cf. `def.importer`, `nouvelle_partie_humaine`,
-- `appliquer_taille`) ; il ne va donc jamais dans une sauvegarde.

-- Marquage courant : table "x,y" -> vrai (une entree = une pierre morte).
marquage = {}
-- Reglage « Pierres mortes » : seul un booleen VRAI l'active (une valeur
-- absente vaut NON, comme le reste des reglages du jeu).
mortes_memorisees = ->
  v = nil
  ok, err = pcall ->
    v = (Reglages.ouvrir "go")\readSetting "mortes"
  return false unless ok
  v == true or v == 1 or v == "1"

mortes_autorisees = -> mortes_memorisees! == true

-- Phase de marquage : reglage actif ET partie finie (deux passages).
phase_marquage = -> mortes_autorisees! and jeu\deux_passes!

-- Nombre de pierres marquees (le marquage est une table indexee par cle, son
-- `#` est donc toujours 0 : on compte les entrees).
compte_mortes = ->
  n = 0
  for _ in pairs marquage
    n += 1
  n

-- La pierre (x, y) est-elle marquee morte ?
est_morte = (x, y) -> marquage["#{x},#{y}"] == true

-- Liste {x, y} attendue par `Score.score` (liste de {x, y}).
liste_morts = ->
  liste = {}
  for cle in pairs marquage
    x, y = cle\match "^(%d+),(%d+)$"
    liste[#liste + 1] = {tonumber(x), tonumber(y)} if x
  liste

-- Vide le marquage (nouvelle partie, annulation, nouveau coup, changement de
-- taille) : le decompte redevient celui du plateau BRUT.
vider_marquage = ->
  marquage = {}
  true

-- Bascule le GROUPE entier de la pierre touchee (mort <-> vivant). Renvoie
-- faux si la case touchee est vide (l'affichage ne changerait pas).
basculer_morte = (x, y) ->
  return false unless jeu\dans_plateau x, y
  return false if jeu.plateau[y][x] == 0
  cases = jeu\groupe x, y
  mort = est_morte x, y
  for {cx, cy} in *cases
    cle = "#{cx},#{cy}"
    if mort
      marquage[cle] = nil
    else
      marquage[cle] = true
  true

-- Libelle du reglage « Pierres mortes » dans le menu des reglages.
texte_mortes = -> "[#{mortes_autorisees! and "x" or " "}] Pierres mortes"

-- Bascule le reglage : le marquage courant est sans objet, on le vide, on
-- redessine et on rouvre l'etape (comme « analyse en arriere-plan » dans la
-- base, qui appelle `principal` — donc `fermer` — avant de rouvrir). Sans le
-- `fermer_reglages` ci-dessous, les DEUX dialogues resteraient empiles (il
-- faudrait deux Escape pour revenir au plateau).
basculer_mortes = (base) ->
  Reglages.sauver "go", {mortes: not mortes_autorisees!}
  vider_marquage!
  trace "go : pierres mortes", mortes_autorisees!
  base\redessiner!
  base\fermer_reglages!
  base\ouvrir_reglages!
  true

-- Bouton « Estimer » : pre-remplit le marquage par SIMULATION de fins de
-- partie (`ai_go.AiGo.mortes`), le joueur corrige ensuite a la main. Le
-- bouton n'existe qu'en phase de marquage (cf. `boutons_extra`), qui suppose
-- deja deux passages : aucun coup machine n'est possible a ce stade.
estimer = ->
  return false unless phase_marquage!
  position = AiGo.nouveau {
    taille: jeu.taille
    plateau: jeu.plateau
    joueur: jeu.joueur
    vues: jeu.vues
    komi: komi_partie!
  }
  vider_marquage!
  n = 0
  for {x, y} in *AiGo.mortes position
    marquage["#{x},#{y}"] = true
    n += 1
  message = if n == 0
    "Estimation : aucune pierre morte."
  else
    "Estimation : #{n} pierre(s) morte(s), à corriger au toucher."
  true

-- Decompte chinois de la position courante : decompte sur le plateau BRUT,
-- moins les pierres MARQUEES mortes si le reglage « Pierres morts » est actif et
-- que le joueur en a marque (sinon la liste est vide). Le komi est CELUI DE LA
-- PARTIE (`komi_partie`), pas le reglage en cours ; il est ajoute au blanc par
-- bg_go_score.
score_courant = -> Score\score jeu.plateau, komi_partie!, liste_morts!

-- Libelle du reglage « Komi » dans le menu des reglages.
texte_komi = -> "Komi : #{fr komi_courant!}"

-- Pose le komi du REGLAGE : il ne s'applique qu'a la PROCHAINE partie neuve.
-- La partie en cours garde le sien (`komi_partie`), donc ni le decompte, ni
-- l'export SGF, ni la position de recherche ne changent en la modifiant.
poser_komi = (k) ->
  Reglages.sauver "go", {komi: k}
  trace "go : komi", k
  k

-- Choix du komi : dialogue modal, comme les choix de couleur / delai /
-- taille d'icones de la base commune. Meme contrat : `buttons` est une liste
-- de LIGNES de boutons (ButtonDialog rejette un bouton pose a plat), et le
-- dialogue du choix est FERME avant que les reglages ne soient rouvres.
choisir_komi = (base) ->
  ButtonDialog = require "ui/widget/buttondialog"
  -- Les reglages s'effacent d'abord, le dialogue du choix prend la place ; a la
  -- pose d'un komi, c'est le dialogue du CHOIX qui s'efface, puis les reglages
  -- se rouvrent : jamais deux dialogues empiles.
  base\fermer_reglages!
  choix = nil
  poser = (k) ->
    UIManager\close choix if choix
    choix = nil
    poser_komi k
    base\redessiner!
    base\ouvrir_reglages!
  lignes = {}
  for k in *KOMIS
    lignes[#lignes + 1] = {{text: "Komi : #{fr k}", callback: -> poser k}}
  choix = ButtonDialog\new {title: def.titre, modal: true, buttons: lignes}
  UIManager\show choix
  true

-- Taille memorisee dans les reglages du jeu ; 9 par defaut.
taille_memorise = ->
  v = nil
  ok, err = pcall ->
    v = tonumber (Reglages.ouvrir "go")\readSetting "taille"
  return TAILLE_DEFAUT unless ok and v
  return v if v == 9 or v == 13 or v == 19
  TAILLE_DEFAUT

-- Recale `def.colonnes` / `def.lignes` ET la taille du moteur sur `t`.
fixer_taille = (t) ->
  taille_courante = t
  def.colonnes = t
  def.lignes = t
  t

-- Taille suivante dans le cycle 9 -> 13 -> 19 (9 apres 19).
taille_suivante = ->
  i = 1
  for k, t in ipairs TAILLES
    if t == taille_courante
      i = k + 1
  TAILLES[(i - 1) % #TAILLES + 1]

-- Applique une nouvelle taille : partie neuve de cette taille, dimension du
-- plateau recalculee, tampon et barre reconstruits, annulation repartie a
-- zero, reglage memorise. `base` est l'instance du plateau (la base expose
-- `_recalculer`, `init_gestes`, `_maj_barre`, `redessiner` et `sauver`).
appliquer_taille = (base, t) ->
  fixer_taille t
  vider_marquage!
  jeu\commencer t, komi_courant!
  message = nil
  base.historique\vider! if base.historique
  Reglages.sauver "go", {taille: t}
  base\_recalculer!
  base\init_gestes!
  base\_maj_barre!
  base\sauver!
  base\redessiner!
  t

-- Bouton « Taille » : confirme l'abandon d'une partie en cours (comme
-- « Nouvelle partie »), puis change la taille.
demander_taille = (base) ->
  t = taille_suivante!
  if Ouverture.doit_confirmer {coups_joues: def.coups_joues!, finie: false}
    UIManager\show ConfirmBox\new {
      text: "Partie en cours : passer le goban en #{t}×#{t} ?"
      ok_text: "Changer"
      cancel_text: "Annuler"
      modal: true
      ok_callback: -> appliquer_taille base, t
    }
    return true
  appliquer_taille base, t
  true

-- Controleur : le controleur d'adversaire COMMUN, branche sur le moteur du
-- Go (fabrique `moteur` injectable d'adversaire.moon). Le niveau est un
-- indice 1..10 : `AiGo.moteur` le convertit en budget de temps.
--
-- -- `AiGo.moteur` accepte l'horloge soit seule, soit dans une table d'options
-- {horloge, iterations_max} : on la met TOUJOURS dans la table (un seul
-- chemin de code, et la borne d'iterations des tests). `horloge` vient ici
-- du controleur (fonction murale) ; a defaut on retombe sur la meme horloge
-- MURALE, jamais sur le `os.clock` (temps CPU) d'`ai_go.maintenant` : le
-- budget d'iterations compte ici le temps reel, pauses de l'interface
-- comprises.
moteur_go = (position, niveau, horloge) ->
  opts = if type(horloge) == "table"
    horloge
  else
    {horloge: horloge}
  AiGo.moteur position, niveau, opts

def = {
  nom: "go"
  titre: "Go"
  -- Champs NUMERIQUES : la base les relit a chaque `_recalculer` (disposition,
  -- tampon) et dans `vers_case`. `charger_sauvegarde` les fixe sur la taille
  -- reellement jouee AVANT le premier `_recalculer`.
  colonnes: TAILLE_DEFAUT
  lignes: TAILLE_DEFAUT
  -- Contre la machine : le MCTS de ai_go, plus le mode a deux joueurs.
  machine_possible: true
  -- AFFICHAGE seulement : les valeurs memorisees et les numeros de camp ne
  -- changent pas (« blancs » = camp 1 = les NOIRS au Go).
  noms_camps: joueurs

  -- Partie neuve a la taille courante.
  nouvelle_partie_humaine: ->
    message = nil
    vider_marquage!
    fixer_taille def.colonnes
    -- Le reglage ne s'applique QU'ICI : une partie neuve prend le komi
    -- mémorisé, une partie importee/reprise garde le sien.
    jeu\commencer def.colonnes, komi_courant!

  -- A l'ouverture : la taille de la partie reprise (go.sav, dont la premiere
  -- ligne est la taille) fait foi ; a defaut, la taille memorisee. La partie
  -- est ensuite chargee par la base elle-meme, qui ne lance une nouvelle
  -- partie que si elle est finie ou absente. Ce crochet est appele par la base
  -- AVANT son premier `_recalculer` : c'est ici que les dimensions du plateau
  -- deviennent justes.
  charger_sauvegarde: ->
    vider_marquage!
    fixer_taille taille_memorise!
    if f = io.open "#{DataStorage\getDataDir!}/go.sav", "r"
      f\close!
      jeu\charger!
      fixer_taille jeu.taille
    else
      jeu\commencer taille_courante, komi_courant!
    -- Ancien go.sav sans ligne « komi » : le komi courant sert de valeur de
    -- depart, comme pour une partie neuve.
    jeu.komi = komi_courant! if jeu.komi == nil
    jeu.taille

  sauver_sauvegarde: -> jeu\sauver!

  -- Instantane complet pour l'annulation (le journal en fait partie).
  exporter: -> jeu\exporter!
  -- Le marquage n'est PAS dans l'instantane : l'annulation (qui repasse par
  -- ici) l'efface, comme le fait toute nouvelle partie.
  importer: (s) ->
    vider_marquage!
    jeu\importer s

  -- Contrat commun du journal : noms de cases ("d4") et "pass".
  coups: -> jeu\coups!
  -- Rejeu d'une partie ARCHIVEE : `config` est celle de l'archive, qui porte
  -- `taille` (`[Taille]` du .bgp) ET `komi` (`[Komi]` : le komi de la partie,
  -- sinon le reglage courant par compatibilite avec les vieilles archives).
  -- Le goban est recale sur elle avant le rejeu ; en cas d'echec, l'instantane
  -- pris avant est restaure (partie en cours, taille et komi intactes).
  rejouer: (liste, config) ->
    cfg = config or {}
    v = cfg.taille
    taille = tonumber v
    connue = false
    for t in *TAILLES
      connue = true if t == taille
    if v ~= nil and not connue
      return false, "taille de goban inconnue dans cette archive"
    kv = cfg.komi
    komi = tonumber kv
    return false, "komi illisible dans cette archive" if kv ~= nil and not komi
    avant = taille_courante
    taille = nil if taille == avant
    if taille
      fixer_taille taille
      vider_marquage!
    aide = jeu\exporter!
    jeu.taille = taille if taille
    ok, erreur = jeu\rejouer liste
    unless ok
      fixer_taille avant
      jeu\importer aide
      return false, erreur
    -- `jeu\rejouer` repart d'une partie neuve (komi nil) : la partie reprise
    -- reprend SON komi, ou le komi courant pour une archive sans [Komi].
    jeu.komi = komi or komi_courant!
    if taille
      Reglages.sauver "go", {taille: taille}
    true

  -- La base appelle ce crochet quand `rejouer` a change la taille du goban :
  -- meme reconstruction que `appliquer_taille` (tampon, gestes, barre) ; le
  -- redessin et la sauvegarde suivent, via `appliquer_config`.
  apres_reprise: (base) ->
    base\_recalculer!
    base\init_gestes!
    base\_maj_barre!
    true

  -- La taille reellement jouee ET le komi de la partie font partie de la
  -- config de la partie archivee (`[Taille]` / `[Komi]` du .bgp) : sans le
  -- komi, la reprise recalculerait le resultat avec le reglage en cours.
  -- `charger_sauvegarde` (le .sav) reste le fait foi a l'ouverture.
  config_archive: -> {taille: jeu.taille, komi: jeu.komi}
  noter_dernier: ->
    n = #jeu.journal
    return nil if n == 0
    camp = joueurs[jeu.camps[n]]
    nom = jeu.journal[n]
    if nom == "pass"
      Notation.ligne_dernier_coup "#{camp} passe"
    else
      Notation.ligne_dernier_coup "#{camp} #{nom}"

  -- Format d'echange : SGF (FF[4]) via `bg_sgf`, module PUR qui ne manipule
  -- que des NOMS de cases, des en-tetes (dont KM) et la taille — jamais le
  -- moteur. La partie en cours n'est donc pas touchee par l'export ; l'import,
  -- lui, REJOUE la suite (sur une copie restauree apres coup) pour verifier
  -- la legalite.
  --
  --   def.convertir_export format, partie -> texte
  --   def.convertir_import format, texte   -> table partie (bg_partie), ou
  --                                           nil + message
  --
  -- Les en-tetes de la partie sont indexes par le nom AFFICHE du camp : chez
  -- nous (`def.noms_camps = {"noirs", "blancs"}`) `partie.blancs` est bien le
  -- camp reellement blanc (le camp 2) et `partie.noirs` le camp 1 — ils sont
  -- donc repris tels quels pour `PW` / `PB` (cf. `BasePlateau.partie_courante`,
  -- qui relit les entetes par ces memes noms).
  formats_echange: ->
    {{id: "sgf", extension: "sgf", libelle: "SGF"}}

  convertir_export: (format, partie) ->
    return nil, "format d'echange inconnu : #{tostring format}" unless format == "sgf"
    return nil, "partie inexportable" unless type(partie) == "table"
    cfg = partie.config or {}
    -- Taille : `config.taille` d'une partie importee prime, sinon la taille
    -- REELLEMENT jouee (le goban courant).
    taille = tonumber(cfg.taille) or jeu.taille
    -- Komi : CELUI DE LA PARTIE (config de l'archive / du SGF importe, puis
    -- `jeu.komi` pour la partie en cours). Le reglage ne sert que de repli
    -- pour une partie construite sans komi ; changer le reglage n'ecrit donc
    -- jamais un KM different pour une partie deja engagee.
    komi = tonumber(cfg.komi) or komi_partie!
    Sgf.exporter {
      coups: partie.coups or {}
      taille: taille
      komi: komi
      resultat: partie.resultat
      noir: partie.noirs
      blanc: partie.blancs
    }

  -- Import : lecture SGF, rejeu de la suite sur une COPIE (l'instantane pris
  -- avant est toujours restaure, la partie en cours ne change donc jamais),
  -- puis restitution d'une table `bg_partie` qui porte la TAILLE et le KOMI du
  -- fichier dans `config` (`KM[6.5]` -> `config.komi = 6.5`).
  convertir_import: (format, texte) ->
    return nil, "format d'echange inconnu : #{tostring format}" unless format == "sgf"
    r, err = Sgf.importer texte
    return nil, err unless r
    -- `jeu\rejouer` rejoue a la taille COURANTE : on la force le temps du
    -- controle, et `importer aide` (dont la premiere ligne est la taille)
    -- restaure integralement l'etat precedent — y compris en cas d'echec.
    aide = jeu\exporter!
    jeu.taille = r.taille
    ok, erreur = jeu\rejouer r.coups
    jeu\importer aide
    return nil, (erreur or "partie SGF illegale") unless ok
    Partie.nouvelle {
      jeu: "go"
      coups: r.coups
      resultat: r.resultat
      blancs: r.blanc
      noirs: r.noir
      config: {taille: r.taille, komi: r.komi}
    }

  -- Fin de partie : deux passages consecutifs. Le resultat est calcule en
  -- regle chinoise sur le plateau TEL QUEL (pas de marquage des pierres
  -- mortes dans ce lot).
  est_finie: -> jeu\deux_passes!
  resultat_partie: ->
    return nil unless jeu\deux_passes!
    v = score_courant!.vainqueur
    if v == 1 then "1-0" else if v == 2 then "0-1" else "1/2-1/2"
  coups_joues: ->
    n = 0
    for nom in *jeu.journal
      n += 1 if nom ~= "pass"
    n

  -- Dessin du goban : grille passant par le CENTRE des cases, hoshi, pierres
  -- (noir PLEIN de la couleur du trait, blanc fond clair + anneau de trait),
  -- marque de la derniere pierre (de la couleur opposee a celle de la pierre,
  -- donc toujours visible), aide (un point par coup legal, un petit carre sur
  -- l'intersection interdite pour cause de repetition — le superko).
  dessiner: (bb, u, ctx) ->
    n = jeu.taille
    trait = ctx.nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    clair = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    bb\fill clair
    centre = (x, y) -> floor((x - .5) * u), floor((y - .5) * u)
    -- Les n lignes du goban vont du CENTRE de la premiere intersection au
    -- CENTRE de la derniere : la ligne i est au pixel floor((i - .5) * u), et
    -- rien ne deborde au-dela de `bord`. Les pierres sont posees a ces memes
    -- centres, et sont donc reellement SUR les intersections.
    premier = floor(.5 * u)
    bord = floor((n - .5) * u)
    longueur = bord - premier + 1
    for i = 1, n
      p = floor((i - .5) * u)
      bb\paintRect p, premier, 1, longueur, trait
      bb\paintRect premier, p, longueur, 1, trait
    rayon_pierre = floor(.45 * u)
    for etoile in *(HOSHI[n] or {})
      cx, cy = centre(etoile[1], etoile[2])
      bb\paintCircle cx, cy, max(1, floor(u / 12)), trait, 1
    -- Pierres. `trait` et `clair` s'inversent en mode nuit : les CAMPES ne
    -- changent pas, aucune condition sur `ctx.nuit` ici.
    for y = 1, n
      for x = 1, n
        couleur = jeu.plateau[y][x]
        continue unless couleur ~= 0
        cx, cy = centre(x, y)
        if couleur == 1
          -- NOIR : un disque PLEIN de la couleur du trait (pas de 5e
          -- argument : `paintCircle(cx, cy, r, couleur)` = disque plein).
          bb\paintCircle cx, cy, rayon_pierre, trait
        else
          -- BLANC : un disque PLEIN de la couleur claire, qui masque la
          -- grille sous la pierre, puis l'anneau de contour de la couleur du
          -- trait par-dessus (5e argument = 1).
          bb\paintCircle cx, cy, rayon_pierre, clair
          bb\paintCircle cx, cy, rayon_pierre, trait, 1
        -- Pierre MARQUEE MORTE : meme dessin, plus un petit disque PLEIN de
        -- la couleur opposee a celle de la pierre (clair sur une pierre noire,
        -- trait sur une pierre blanche) — donc toujours visible, et lisible
        -- sur e-ink (aucune couleur, seulement trait / clair).
        if phase_marquage! and est_morte x, y
          bb\paintCircle cx, cy, max(1, floor(u / 6)),
            couleur == 1 and clair or trait
    -- Derniere pierre jouee : un petit anneau de la couleur OPPOSEE a celle de
    -- la pierre (clair sur une pierre noire, trait sur une pierre blanche),
    -- donc visible dans les deux cas.
    if #jeu.journal > 0 and jeu.journal[#jeu.journal] ~= "pass"
      x, y = jeu\case jeu.journal[#jeu.journal]
      if x
        cx, cy = centre(x, y)
        marque = jeu.plateau[y][x] == 1 and clair or trait
        bb\paintCircle cx, cy, floor(u / 8), marque, 1
    if ctx.aide
      for y = 1, n
        for x = 1, n
          continue unless jeu.plateau[y][x] == 0
          legal, raison = jeu\verifier_coup x, y
          cx, cy = centre(x, y)
          if legal
            bb\paintCircle cx, cy, floor(u / 8), trait, 1
          else if raison == "ko"
            c = max(2, floor(u / 6))
            bb\paintRect cx - c, cy - c, 2 * c, 2 * c, trait
    true

  -- Interaction : une pierre sur l'intersection (case) touchee. Un coup
  -- refuse ne change rien et laisse un message de raison dans l'etat.
  tap: (x, y) ->
    -- Phase de marquage (reglage « Pierres mortes » actif, deux passages) :
    -- plus aucune pierre ne se pose ; un tap sur une pierre bascule son
    -- GROUPE entier entre mort et vivant.
    if phase_marquage!
      if basculer_morte x, y
        message = nil
        return true
      message = "Touchez une pierre pour la marquer morte ou vivante."
      return false
    if jeu\deux_passes!
      message = "La partie est finie (deux passages)."
      return false
    legal, raison = jeu\verifier_coup x, y
    if legal
      jeu\placer x, y
      message = nil
      true
    else
      message = messages[raison] or "Coup refusé."
      false

  -- Reglages PROPRES au Go, ajoutes par la base APRES les reglages communs
  -- (`def.reglages_extra`, cf. bg_plateau) : le komi, puis (lot 5) le marquage
  -- des pierres mortes.
  reglages_extra: (base) ->
    lignes = {}
    lignes[#lignes + 1] = {{text: texte_komi!, callback: -> choisir_komi base}}
    lignes[#lignes + 1] = {{text: texte_mortes!, callback: -> basculer_mortes base}
    }
    lignes

  -- Boutons extra : « Passer » (par la machinerie commune : historique,
  -- sauvegarde, redessin) et « Taille » du goban (9 -> 13 -> 19).
  -- Liste d'extras dependent de l'etat : le bouton « Estimer » (marquage
  -- estime par simulation) n'existe qu'en phase de marquage — la base
  -- relit `boutons_extra` a chaque `_maj_barre`.
  -- Reconstruction demandee de la barre : « Estimer » apparait/disparait avec
  -- la phase de marquage (cf. `maj_barre`).
  boutons_extra: (base) ->
    liste = {
      {icone: "chevron.right", nom: "Passer"}
      {icone: "appbar.crop", nom: "Taille du goban"}
    }
    liste[#liste + 1] = {icone: "appbar.search", nom: "Estimer"}
    liste
  action_extra: (nom, base) ->
    if nom == "Passer"
      -- Appel de METHODE de la base : il faut `base\jouer_humain` (fleche
      -- epaisse), sinon la fonction de rappel est passee en `self` et KOReader
      -- plante (piege AGENTS.md, « Rappels et flèches »).
      base\jouer_humain ->
        if jeu\deux_passes!
          message = "La partie est finie (deux passages)."
          return false
        message = nil
        jeu\passer!
        true
    else if nom == "Taille du goban"
      demander_taille base
    else if nom == "Estimer"
      -- Comme « Passer » : la machinerie commune (historique, sauvegarde,
      -- redessin) passe par `base\jouer_humain`.
      base\jouer_humain estimer
    else
      false
  extra_actif: (nom) ->
    return phase_marquage! if nom == "Estimer"
    nom != "Passer" or not jeu\deux_passes!

  -- Texte d'etat : refus en cours, trait, goban, captures, passages et, en
  -- fin de partie, le decompte chinois detaille.
  texte_statut: ->
    lignes = {}
    lignes[#lignes + 1] = message if message
    fini = jeu\deux_passes!
    if fini
      s = score_courant!
      verdict = if s.vainqueur == 1
        "Noirs gagnent"
      else if s.vainqueur == 2
        "Blancs gagnent"
      else
        "Match nul"
      lignes[#lignes + 1] = "Noirs #{fr s.noir}, Blancs #{fr s.blanc} (komi #{fr komi_partie!}) — #{verdict}"
      -- Phase de marquage : le decompte ci-dessus retire les pierres marquees
      -- mortes. UNE SEULE ligne de verdict (les deux lignes ci-dessous n'en
      -- sont pas une : elles rappellent le verdict et la marche a suivre).
      if phase_marquage!
        nb = compte_mortes!
        lignes[#lignes + 1] = if nb == 0
          "Marquez les pierres mortes (touchez un groupe) — verdict provisoire."
        else
          "Marquez les pierres mortes (touchez un groupe) — #{nb} pierre(s) morte(s)."
    else
      lignes[#lignes + 1] = "Les #{joueurs[jeu.joueur]} jouent."
    lignes[#lignes + 1] = "Goban #{jeu.taille}×#{jeu.taille}, komi #{fr komi_partie!}"
    lignes[#lignes + 1] = "Captures : noirs #{jeu.captures[1]}, blancs #{jeu.captures[2]}"
    -- Un seul passage : le nom du camp qui vient de passer (c'est le
    -- joueur précédent). Deux passages : les DEUX camps ont passé.
    if jeu.passes == 1
      lignes[#lignes + 1] = "Passage : #{joueurs[3 - jeu.joueur]} a passé"
    else if jeu.passes >= 2
      lignes[#lignes + 1] = "Passages : noirs et blancs ont passé"
    lignes

  -- Contre la machine. Les crochets sont appeles par la base en FONCTION
  -- SIMPLE (argument explicite, jamais de self) : fleches fines partout.
  --
  -- Au trait ? Le camp 1 joue les NOIRS : la config ne stocke que des numeros
  -- de camp. Deux passages terminent la partie : plus aucun coup, humain ou
  -- machine.
  cote_humain: (cfg) -> not jeu\deux_passes! and jeu.joueur == cfg.joueur
  a_la_machine: (cfg) ->
    cfg.machine and not jeu\deux_passes! and jeu.joueur == (3 - cfg.joueur)

  -- Position de recherche : copie du plateau et des positions vues (le moteur
  -- ne touche jamais a la partie). `adversaire_a_passe` : le dernier element
  -- du journal est une passe — le MCTS passe alors s'il mene.
  position_ia: ->
    AiGo.nouveau {
      taille: jeu.taille
      plateau: jeu.plateau
      joueur: jeu.joueur
      vues: jeu.vues
      komi: komi_partie!
      adversaire_a_passe: jeu.journal[#jeu.journal] == "pass"
    }

  -- Coup rendu par le moteur : 0 = passe, sinon le codage public (1..n²),
  -- converti par `position\vers_xy` (appel de METHODE : antislash, jamais un point).
  appliquer_coup_machine: (coup, position) ->
    if coup == 0
      jeu\passer!
      return true
    x, y = position\vers_xy coup
    return jeu\passer! unless x
    return true if jeu\placer x, y
    -- `placer` refuse le coup (il ne devrait jamais le faire : le moteur ne
    -- propose que des coups legaux, superko compris) : on passe plutot que de
    -- planter, et on le trace.
    ok, logger = pcall require, "logger"
    logger.warn "go : coup machine refuse, passage a la place" if ok and logger
    jeu\passer!
    true

  joueur_au_trait: -> jeu.joueur

  -- Crochets d'analyse. Le journal du Go est en NOMS de cases ("d4"), avec le
  -- passage ecrit "pass" (contrairement a l'Othello, ou un passage ne laisse
  -- rien au journal) : le crochet rend donc la chaine telle qu'elle est
  -- enregistree, ce qui permet a `bg_analyse` de comparer le coup joue au
  -- meilleur coup rendu par l'evaluateur.
  coup_vers_brut: (coup, position) ->
    return "pass" if coup == 0
    x, y = position\vers_xy coup
    return nil unless x
    -- Notation Go : colonnes a..t SANS le 'i', rangee 1 EN BAS — c'est
    -- exactement `jeu\nom_case`, dont la table de jeu fait foi pendant le
    -- rejeu de la session d'analyse.
    jeu\nom_case x, y

  -- Echelle logistique K de l'analyse (wp = 1/(1 + exp(-score/K))) : CALIBREE
  -- par mesure (test/echelle_go.moon), pas inventee.
  --
  -- UNITE : le decompte chinois de l'unique juge disponible — notre propre
  -- moteur `ai_go`, qui evalue chaque position par la MARGE DE POINTS, komi
  -- compris (`ai_go.score_surface` : points[noir] - (points[blanc] + komi)).
  -- Aucun autre evaluateur n'existe pour le Go (ni Stockfish, ni recherche
  -- alpha-beta : `AiGo` ne parle pas le contrat de jeu de `bg_search`, cf.
  -- rapport du lot 5).
  --
  -- MESURE : 3 parties MCTS contre MCTS en 9x9, komi 7,5, 400 simulations par
  -- demi-coup, 60 demi-coups par partie, graines 20261016 / 20261017 / 20261018
  -- (graine d'une position = graine de la partie + 100 x numero du demi-coup ;
  -- aucune dependance a `math.random`). 180 positions : on releve, pour le
  -- meilleur coup rendu par le moteur, la marge chinoise en points du joueur au
  -- trait apres ce coup ; mediane des |score| = 6,5 points (moyenne 7,8 ;
  -- min 0,5, max 73,5 ; duree 38 s). K vaut cette mediane, de sorte que la
  -- position mediane vaille wp ~ 0,73 (le seuil « position nettement
  -- favorable » de bg_analyse), comme pour l'Othello (K = 31).
  echelle_analyse: 6.5

  -- Evaluateur d'analyse PROPRE au Go : le MCTS `ai_go`, qui n'est pas un
  -- moteur `bg_search` (une position `AiGo` n'a ni `fin!`, ni `jouer`, ni
  -- `evaluer!`, ni `hachage!`). `bg_analyse_ui.creer_evaluateur` appelle ce
  -- crochet en FONCTION SIMPLE avant de retomber sur `bg_eval_search`, qui
  -- planterait sur une position du Go.
  evaluateur_analyse: (opts) ->
    EvalGo.nouveau {
      uimanager: opts.uimanager
      echelle: def.echelle_analyse
      coup_vers_brut: def.coup_vers_brut
    }

  -- Controleur : `moteur_go` plus haut, avec la couture de test
  -- `MOD.MOTEUR_TEST` prioritaire.
  controleur: (niveau, delai_ms) ->
    Adversaire.nouveau {
      niveau: niveau
      delai_min: delai_ms
      moteur: MOD.MOTEUR_TEST or moteur_go
    }
}

Plateau = BasePlateau.etendre def

Go = with WidgetContainer\extend
  name: "go"
  is_doc_only: false

  .init = =>
    @ui.menu\registerToMainMenu @ if @ui and @ui.menu
    Dispatcher\registerAction("go_show", {
        category: "none",
        event: "GoShow",
        title: _("Show Go"),
        device: true,
    }) if @ui and @ui.menu

  .addToMainMenu = (menu_items) =>
    menu_items.go = text: _"Go", sorting_hint: "more_tools", callback: -> @newGo!

  .newGo = => UIManager\show Plateau\new parent: @

  .onGoShow = => @newGo!

-- Export Plateau + le `def` lui-meme (tests : dessin, taille, contrat) et la
-- table des options de module (test : `MOTEUR_TEST`).
{
  :Plateau
  :def
  :appliquer_taille
  :TAILLES
  :KOMI
  :KOMIS
  :komi_courant
  :komi_partie
  :poser_komi
  :choisir_komi
  :estimer
  :basculer_morte
  :compte_mortes
  :vider_marquage
  :liste_morts
  :phase_marquage
  :marquage
  :MOD
}

# AGENTS.md

This document guides AI agents working on the boardgames.koplugin repository by describing the project structure, organization, and MoonScript coding standards.

## Project Overview

This is a KOReader plugin that implements board games for e-reader devices. The plugin provides a collection of classic board games:

- Chess
- Chess 960
- Checkers
- Dames
- Othello
- Rithmomachia
- Latrunculorum
- Go
- Traversal

The plugin integrates with KOReader's UI system and provides touch-based gameplay on e-ink displays.

## Project Organization

### Main Entry Point

- `main.moon` - Plugin entry point that registers the "Board Games" menu in KOReader and handles game launching
- Uses KOReader's Dispatcher to register actions for each game
- Extends `WidgetContainer` to integrate with KOReader's plugin system
- **Chess 960** n'est pas un jeu séparé : même module
  (`board_games_chess.moon`) ouvert avec l'option de widget
  `Plateau\new chess960: true` (entrées de menu « Chess 960 », action
  Dispatcher `chess960_show`). Le mode a ses **propres fichiers**
  (`chess960.sav`, `chess960_machine.sav`, `chess_chrono960_1.sav` /
  `chess_chrono960_2.sav`) et son **propre texte de règles** (`bg_regles`
  « chess960 », choisi par `def.regles_nom` du plateau) ; sans l'option, le
  mode classique est strictement inchangé.

### Game Modules

Each game has two layers:

1. **UI Layer** (`board_games_[game].moon`):
   - Extends KOReader's `InputContainer` or `WidgetContainer`
   - Handles touch gestures, rendering, and UI interaction
   - Manages game state persistence via `DataStorage`
   - Example: `board_games_chess.moon`

2. **Game Logic** (`[game].moon`):
   - Pure game logic separated from UI concerns
   - Implements rules, move validation, and game state
   - Example: `echecs.moon` (chess logic)

### Data Files

- CSV files contain game configurations (board layouts, piece values)
- `rithmomachia.csv` : **seule autorité de la disposition initiale** de la
  Rithmomachie ; `ai_rithmomachia.moon` le lit au chargement du module (chemin
  résolu par `debug.getinfo`, idiome de `bg_uci`), donc aucune copie en dur ne
  peut diverger. `tools/package-plugin.sh` le copie (glob `*.csv`).

### Test Directory

- `test/` contains unit tests
- `test/helpers.moon` provides test utilities
- Tests follow MoonScript conventions
- `bash test/run.sh <noms>` compile et lance les suites nommées (sans le
  préfixe `test_`) ; sans argument, il lance toute la suite.
- **Réserver `test_arene` pour la fin.** C'est de loin le test le plus long
  (une dizaine de minutes : il oppose deux moteurs avec un budget de temps par
  coup). Pendant le développement, ne lancer que les suites ciblées par la
  modification (p. ex. `bash test/run.sh bg_plateau analyse_fond visionneuse`) ;
  ne lancer la suite complète, `test_arene` compris, qu'une seule fois, en
  dernière vérification avant de fusionner. Ne jamais la relancer à chaque
  retouche, ni la lancer deux fois de suite.

### Dual File Structure

The project maintains both `.moon` (source) and `.lua` (compiled) files:
- `.moon` files are the source of truth
- `.lua` files are generated from MoonScript compilation
- Always edit `.moon` files, never `.lua` files directly
- Compile using `moonc` if `.lua` needs updating

## Game Architecture

### Journal, notation et formats

Chaque jeu tient un **journal de ses coups** (coordonnées brutes), affiché
en « Dernier coup : … » dans la zone d'état ; le journal fait partie de
l'état (annulation, sauvegarde, rechargement). Le module pur `bg_notation`
fournit les noms de cases (`Notation.nom` / `Notation.case`), la rotation de
180° d'affichage (`Notation.pivoter`) et la sérialisation d'une liste
(`Notation.joindre` / `Notation.separer`). La ligne d'état « Dernier coup :
… » est assemblée par `Notation.ligne_dernier_coup texte_du_coup` (nil si
le coup est absent) ; chaque jeu ne fournit que le texte propre au coup
(« blancs e2e4 », « noirs passe »…).

**Le détail exact (nommage des cases et exceptions, format brut d'un coup
pour chaque jeu — échecs, dames/checkers, Othello, Latrunculorum,
rithmomachie, Go, Traversal —, ligne du journal dans chaque `.sav`, contrat
`def.coups!` / `def.rejouer!` / `def.noter_dernier!`) est dans
[`docs/formats.md`](docs/formats.md) — le lire avant de modifier un coup,
un `.sav` ou une ligne de statut.** La notation est toujours celle du camp
des blancs, jamais dépendante de l'orientation d'affichage ; l'Othello est
la seule exception (`rangée 1` en haut).

### UI Layer

Games extend KOReader's widget system:

```moonscript
Plateau = with InputContainer\extend
  modal: true
  parent: nil
  width: Screen\getWidth!
  height: Screen\getHeight!

  .init = =>
    -- Initialize game state
    -- Setup gesture handlers
    -- Create UI widgets
```

### Go (bg_go, bg_go_score, board_games_go)

Le Go est coupe en trois modules : `bg_go` (logique pure : plateau, journal avec
les passages, `verifier_coup` / `placer` / `passer`, superko positionnel,
sauvegarde `go.sav` dont la premiere ligne est la TAILLE), `bg_go_score`
(decompte chinois par surface, komi, retrait eventuel des pierres mortes) et
`board_games_go` (un `def` branche sur `BasePlateau.etendre`, exactement comme
l'Othello). Regle chinoise : suicides interdits, fin sur deux passages. Le reglage
« Komi » (0 / 5,5 / 6,5 / 7,5, defaut 7,5) ne fixe que le komi des NOUVELLES
parties : une partie en cours/importee porte SON komi (SGF `KM`, archive
`[Komi]`, go.sav, instantane d'annulation), seul utilise pour le score et
l'export. Le marquage des pierres mortes est un autre reglage (oui / non,
defaut NON : decompte sur le plateau brut) ; quand il est actif, un tap
bascule le GROUPE entier et le bouton
extra « Estimer » le pre-remplit par simulation (`AiGo.mortes`). Ces reglages
propres passent par le crochet `def.reglages_extra (base)` de la base
(lignes ajoutees apres les reglages communs). Le `def` publie le format
d'echange **SGF** (`bg_sgf`, cf. docs/formats.md §6) et les crochets
d'analyse `coup_vers_brut` / `echelle_analyse` (K = 6,5 points, mesure par
`test/echelle_go.moon`) / `evaluateur_analyse` : l'analyse des parties du Go
passe par `bg_eval_go.moon` (MCTS `ai_go`, score = marge chinoise du joueur au
trait, budget borne), et NON par `bg_eval_search`, qui exige le contrat de jeu
de `bg_search`. Reprise d'une partie ARCHIVEE : l'archive porte la taille
(`[Taille]` du `.bgp`, publie par `def.config_archive`), la base la passe a
`def.rejouer liste, config`, qui recale le goban (9/13/19) et fait reconstruire
l'interface via `def.apres_reprise base` ; cf. `test/test_go_reprise_taille.moon`.

Points d'attention :

- **Taille variable** : `def.colonnes` / `def.lignes` sont des CHAMPS
  NUMERIQUES (la base les relit a chaque `_recalculer` et dans `vers_case`).
  Ils sont fixes dans `def.charger_sauvegarde`, appele par la base AVANT son
  premier `_recalculer` ; le bouton extra « Taille » cycle 9 / 13 / 19, puis
  appelle `appliquer_taille` (partie neuve, `_recalculer`, redessin).
- **Geometrie** : a l'ecran, les intersections sont les CENTRES des cases
  (ligne `i` au pixel `i * u`), le tap sur une case joue l'intersection.
- **Notation** : colonnes a..t SANS la lettre `i`, rangee 1 EN BAS
  (`bg_go.lettre` / `nom_case`), et un passage s'ecrit `"pass"` dans le
  journal — contrairement a l'Othello.
- Les fonctions de `def` sont appelees en FONCTION SIMPLE par la base :
  ne jamais les ecrire en flèche epaisse, ni les appeler avec `\` depuis un
  test (utiliser `def.tap x, y`, pas `def\tap x, y`).
- Le Go se joue **contre la machine** (lot 4) : `machine_possible: true`,
  `controleur` = `Adversaire.nouveau` branche sur le moteur `ai_go` (fabrique
  `moteur`), `position_ia` / `appliquer_coup_machine` fournis, `noms_camps`
  = `{"noirs", "blancs"}` (le camp 1 est le NOIR). Couture de test : la table
  `MOD.MOTEUR_TEST` exportee par le module (nil en usage normal) permet
  d'injecter une fabrique de MCTS a budget borne — jamais de double de
  moteur.

## Game Logic Separation

Game rules are separated into pure logic modules:

```moonscript
class Piece
  new: (x, y, @plateau, @couleur) =>
    @position = Position{x, y}

  autorise: (arrivee, prise=false) =>
    -- Validate move rules
```

### State Persistence

Games save state using KOReader's DataStorage:

```moonscript
.sauver = =>
  if f = open SAV, "w"
    f\write "#{@joueur}\n"
    f\write concat([concat h, ' ' for h in *@historique], ',').."\n"
    f\write @afficher!
    f\close!
```

### Touch Gesture Handling

UI widgets register gesture ranges for tap, hold, and swipe events:

```moonscript
@ges_events.Tap = {GestureRange\new ges: "tap", range: Geom\new x: padding, y: padding, w: size, h: size}
```

## MoonScript-First Policy

**MoonScript is the source of truth.** All code should be written in MoonScript first. Lua files are generated artifacts and should never be edited directly.

When working on this project:
- Always edit `.moon` files
- Compile to `.lua` using `moonc` if needed
- Never write Lua code directly
- Reference `MOONSCRIPT.md` for detailed syntax guidance

## Anti-Patterns (Lua-isms to Avoid)

Never use these Lua patterns in MoonScript code:

- **Never use `local` keyword** (except for forward declarations with `local *` or `local ^`)
- **Never use `end` keyword**
- **Never use `then` keyword**
- **Never use `function` keyword** (use `->` or `=>`)
- **Never use `:` for method calls** (use `\`)
- **Never use verbose table syntax with `=`** (use `:` for key-value pairs)
- **Never use `class` keyword** in KOReader modules (use KOReader's object model with `WidgetContainer\extend` and `with` blocks); but it's allowed in library files.

## Idiomatic MoonScript Patterns

### Function Definitions

Prefer fat-arrow `=>` over regular arrow `->`, even outside object methods. This enables `@` usage for implicit context:

```moonscript
read = => if @
  ret = @read"*a"
  @close! and ret
```

### Object Construction

Use KOReader's object model instead of `class` keyword:

```moonscript
BoardGames = with WidgetContainer\extend{
    name: "board_games"
    is_doc_only: false
  }

  .init = =>
    @ui.menu\registerToMainMenu @
    @onDispatcherRegisterActions!
```

### Method Definitions

Define methods using `.method = =>` syntax within a `with` block:

```moonscript
.playChess = =>
  ChessModule = require"board_games_chess"
  chess_widget = ChessModule.Plateau\new parent: @
  UIManager\show chess_widget
```

**Note:** The `.method =>` syntax is only valid inside a `with` block. Outside of `with` blocks, use regular table assignment.

### Instance Variables

Use `@` for instance variables:

```moonscript
.init = (@en_pause) =>
  @reset! if not @[0]
  @
```

### Comprehensions

Use comprehensions for transformations:

```moonscript
squares = [x * x for x = 1, 10]
pieces = [p for l in *@plateau for p in *l when p]
```

### Module Imports

Use `import from` syntax:

```moonscript
import open from io
import abs, max, min from math
import char from string
import concat, insert from table
```

### Table Literals

Use `:` syntax for key-value pairs:

```moonscript
menu_items.board_games = {
  text: _"Board Games"
  sorting_hint: "tools"
  sub_item_table: {
    {text: _"Chess", callback: -> @playChess!}
  }
}
```

### Method Calls

Use `\` for method calls with implicit self:

```moonscript
@ui.menu\registerToMainMenu @
Dispatcher\registerAction("chess_show", {...})
ChessModule.Plateau\new parent: @
```

## Rappels et flèches

Un rappel (callback) passé à **un autre module** comme **fonction simple** ne
doit **jamais** être une flèche épaisse `=>`. La flèche épaisse injecte `self`
(via `@`) comme **premier argument** : si l'appelant invoque le rappel comme
une fonction simple `rappel(cfg)`, alors `self` reçoit `cfg` et le vrai
argument est perdu/décalé. C'est exactement pourquoi `rappel: (cfg) => ...`
faisait arriver `cfg` dans `self` et `nil` dans `cfg`.

Pour un rappel appelé comme fonction, écrire une **flèche fine `->`** et
capturer l'objet voulu dans une **fermeture** (plutôt qu'avec `@`), ou
recevoir l'argument explicitement :

```moonscript
rocksolid
  rappel: (cfg) ->
    plateau\appliquer_config cfg, true     -- `->` : self non injecté, cfg reçu
```

Ces rappels sont appelés par le module consommateur, pas en méthode, donc ils
ne doivent rien attendre de `self`. Avant de définir un rappel, demander :
*qui* l'appelle et *comment* (fonction simple vs méthode). Si l'appelant fait
`rappel x`, l'argument vaudra `self` avec `=>` — bug silencieux.

## Dialogues sur un plateau modal

Les plateaux (`Plateau = InputContainer\extend modal: true`) sont des fenêtres
modales. `UIManager.show` place toute fenêtre **non modale sous la première
fenêtre modale** de la pile (`frontend/ui/uimanager.lua` : `elseif
widget.modal or not top_window or not top_window.widget.modal then insert`).
Une boîte de dialogue non modale est donc invisible (cachée sous le plateau).

Règles :

1. **`modal: true` obligatoire** sur toute fenêtre ouverte depuis un plateau :
   `ButtonDialog`, `InputDialog`, `MultiInputDialog`, `ConfirmBox`,
   `InfoMessage`, `Menu`. Un `ButtonDialog`/`InputDialog` récent sans
   `modal` non plus : ne pas supposer qu'ils sont modaux par défaut,
   mettre le champ explicitement.
2. **Ouvrir depuis `onShow`**, pas depuis le constructeur/`init` : le dialogue
   doit arriver **après** que le plateau est empilé pour se placer au-dessus.
   `onShow` est notifié par le `UIManager:show` du plateau (voir
   `board_games_checkers.moon`/`board_games_othello.moon`).
3. Un client réclame « au-dessus du plateau » en vérifiant que chaque ouverture
   porte le champ `modal` à la construction (voir `test/test_ui_modal.moon`).

## Code Examples

### Bad (Lua-ism)

```lua
local function playChess(self)
  local ChessModule = require("board_games_chess")
  local chess_widget = ChessModule.Plateau:new({parent = self})
  return UIManager:show(chess_widget)
end
```

### Good (MoonScript)

```moonscript
playChess = =>
  ChessModule = require"board_games_chess"
  chess_widget = ChessModule.Plateau\new parent: @
  UIManager\show chess_widget
```

### Bad (Lua-ism)

```lua
local squares = {}
for x = 1, 10 do
  table.insert(squares, x * x)
end
```

### Good (MoonScript)

```moonscript
squares = [x * x for x = 1, 10]
```

### Bad (Lua-ism)

```lua
local profile = {
  name = "Bill",
  age = 200
}
```

### Good (MoonScript)

```moonscript
profile = {
  name: "Bill"
  age: 200
}
```

## Workflow

1. **Edit `.moon` files** - Make changes to MoonScript source files
2. **Test changes** - Verify functionality in KOReader
3. **Compile if needed** - Use `moonc file.moon` to generate `.lua` if required
4. **Never edit `.lua` directly** - Lua files are generated artifacts

## Lua Compatibility Hacks

### unpack Compatibility

The code uses `unpack or= table.unpack` to ensure compatibility with Lua 5.1+:

```moonscript
unpack or= table.unpack
```

- Lua 5.1: `unpack` is a global function
- Lua 5.2+: `table.unpack` replaces `unpack` (removed from global namespace)
- This hack ensures the code works on both Lua versions

**Do not remove this line** - it is necessary for compatibility.

## References

- **MOONSCRIPT.md** - Detailed MoonScript syntax reference and AI assistant prompt
- **KOReader Documentation** - Widget system and plugin integration
- **MoonScript Official Docs** - https://moonscript.org

## Interface commune (barre à icônes) et base factorisée bg_plateau

Tous les jeux (échecs, dames/checkers, Othello, Latrunculorum, rithmomachie,
Go, Traversal) partagent une **interface commune** : une barre d'icônes
(*Nouvelle partie*, *Annuler*, *Réglages*, *Quitter* + extras du jeu) et un
texte d'état, dans l'espace libre calculé d'après l'écran et le plateau. Le
plateau n'est jamais réduit (sauf cas limite, `disposition.reduit`).

Modules « fondation » (préfixe `bg_`, voir chacune de leurs en-têtes) :
- `bg_disposition` : `Disposition.calculer {ecran_w, ecran_h, colonnes,
  lignes, nb_boutons, taille_min_icone, taille_max_icone, marge}` → rects du
  plateau, de la barre (orientation ligne/colonne) et du texte ; la taille
  d'icône vaut clamp(min, naturelle, max) (le min l'emporte si max < min), la
  barre est alignée à gauche/en haut et le texte d'état prend le reste ;
  `Disposition.bouton_rect d, i`. Pur.
- `bg_historique` : pile d'instantanés bornée (300) pour l'annulation
  (`pousser` / `annuler!` / `peut_annuler!` / `vider!`). Pur.
- `bg_barre` : `Barre.construire {disposition, peut_annuler, extras}` décrit
  la barre (boutons standard dans l'ordre fixe + extras, rects) ; `Barre.widget`
  construit les icônes ; `Barre.afficher_nom` (appui long). Icônes stock.
- `bg_plateau` : **base du cycle de vie**. `BasePlateau.etendre def` renvoie
  le widget InputContainer d'un jeu ; le plafond d'icône par défaut vient de
  `bg_barre` (`Screen:scaleBySize(64)`), surchargeable par `def.taille_max_icone`
  et par le réglage utilisateur « Taille des icônes » (petite/moyenne/grande).

### Comment un jeu adopte la base

Chaque jeu (ex. `board_games_othello.moon`) fournit un `def` et rien de plus :

```moonscript
BasePlateau = require("bg_plateau").BasePlateau
def = {
  nom: "othello"          -- clé des sauvegardes <nom>.sav / <nom>_config.sav et des réglages
  titre: "Othello"
  colonnes: 8             -- dimensions du plateau en cases (8x8, 8x16…)
  lignes: 8
  nouvelle_partie_humaine: -> jeu\commencer!
  charger_sauvegarde: -> jeu\charger!      -- (option)
  sauver_sauvegarde: -> jeu\sauver!        -- (option)
  exporter: -> ...        -- chaîne complète (tour + plateau), pour l'annulation
  importer: (s) -> ...    -- restaure un instantané
  est_finie: -> ...       -- vrai|faux
  coups_joues: -> ...     -- entier
  dessiner: (bb, u, ctx) -> ...            -- ctx : {nuit, orientation, u}
  tap: (x, y) -> ...      -- vrai si l'état a changé (x, y = case)
  texte_statut: -> {...}  -- lignes d'état
  cote_humain: (cfg) -> ...     -- au tour de l'humain ?
  a_la_machine: (cfg) -> ...    -- au tour de la machine ?
  position_ia: -> ...           -- objet pour le contrôleur
  appliquer_coup_machine: (coup, position) -> ...
  machine_possible: true        -- (option ; défaut vrai)
  echelle_niveau: {min: 1350, max: 2850, pas: 50, defaut: 1800, libelle: "Elo"}
                                 -- (option ; échelle de difficulté :
                                 -- 1..10 par défaut, Elo du moteur aux échecs)
  controleur: (niveau, delai) -> ...   -- (option ; défaut Adversaire)
  boutons_extra: { {icone, nom, rappel, actif} }  -- (option)
  avant_dialogue: (demarrer) -> ...    -- (option, ex. rithmomachie)
}
Plateau = BasePlateau.etendre def
```

La base écrit tout le cycle de vie commun : `init` (disposition, tampon,
zones tactiles, barre), `onShow`, routage des taps (plateau / boutons, appui
long = nom), tour de la machine (réflexion non bloquante, blocage des taps,
application du coup), nouvelle partie (lancement **direct** avec les options
mémorisées ; seule la confirmation d'abandon d'une partie en cours subsiste),
**annulation** (instantanés `bg_historique` poussés avant chaque coup ; contre
la machine on retire la paire, on annule une réflexion en cours), réglages
(un joueur / couleur / niveau / délai), sauvegarde/reprise, et
`onCloseWidget` propre (réflexion annulée, `ges_events` vidé).

À l'inverse : les fonctions du `def` reçoivent leurs arguments explicitement,
PAS de `self` (la base les appelle en fonction simple). Ne pas y écrire de
flèche épaisse `=>` (le premier argument serait injecté).

### Règle de lancement

- Le bouton **Nouvelle partie** ne demande rien : il démarre immédiatement avec
  la configuration mémorisée par jeu — `machine = un_joueur and
  machine_possible!`, `joueur` déduit de `couleur` (« hasard » tiré à chaque
  partie), `niveau`. Seule la confirmation d'abandon (« Abandonner la partie en
  cours ? ») subsiste, s'il y a au moins un coup joué et que la partie n'est pas
  finie.
- À l'**ouverture** d'un jeu : s'il n'y a pas de partie sauvegardée ou si elle
  est finie, `un_joueur` est décochée silencieusement (aucun message) et
  persistée, puis une partie à deux joueurs démarre. Si une partie **en cours**
  est reprise, `un_joueur` et `couleur` sont resynchronisés sur elle.

### Règles partagées

- Chaque fenêtre ouverte depuis le plateau (`ButtonDialog`, `ConfirmBox`,
  `InfoMessage`) est `modal: true` (plateau = `InputContainer`
  modal : sans ça, la fenêtre passe sous lui).
- Icônes : uniquement les icônes stock `resources/icons/mdlight` (jamais de
  nouvelle ressource).
- Sauvegardes : restent `<nom>.sav` + `<nom>_config.sav` pour que les
  anciennes parties restent lisibles.

### Options d'entraînement (« Évaluer chaque coup » / « Montrer le meilleur coup »)

Deux options **indépendantes**, **désactivées par défaut** (seule la valeur
vraie les active ; absente ou non booléenne = faux :
`Reglages.bouton_propre`), offered dans les réglages de tout jeu qui tient un
journal (`def.coups`) :

- `eval_coup` : après chaque coup, la zone de texte d'état affiche la
  qualification du **dernier** coup, au format de la visionneuse
  (`bg_annotations.libelle_classe`, ex. « bon coup (−0,03) ») ;
- `meilleur_coup` : affiche « meilleur : `<coup>` », le meilleur coup du
  moteur dans la position **d'avant** le coup, seulement s'il diffère du coup
  joué.

Les deux sont calculées par le Fond d'analyse en arrière-plan
(`BasePlateau.lignes_analyse` : `evals[n]` et `evals[n+1]` de
`Fond\evals_pour`, `Analyse.classer` sur le seul coup joué, **sans**
`materiel` — donc pas de classe « brillant »). Rien ne s'affiche avant que
l'évaluation soit arrivée : le Fond prévient la base via son option
`apres_eval`, qui ne rafraîchit que le TEXTE d'état
(`BasePlateau.apres_eval_fond`). Si l'analyse en arrière-plan est désactivée,
ces options n'ont aucun effet et leur libellé le rappelle.

### Analyse déportée dans un processus fils (bg_eval_fork)

Toute l'analyse de partie — Fond d'arrière-plan (`bg_analyse_fond`) pendant une
partie, session `bg_analyse_ui` sur une ancienne partie — évalue chaque position
dans un **processus fils** (`bg_eval_fork.moon`). Les tranches des évaluateurs
réels (MCTS `ai_go`, `bg_search`, Stockfish UCI) ne tournent donc plus dans la
boucle de l'UIManager : l'interface reste réactive même sur les positions lentes.

- Le père `fork` une fois PAR POSITION : le fils construit l'évaluateur réel
  (`AnalyseUi.fabrique_directe`, appelée avec l'ordonnanceur local du fils),
  l'avance d'un trait jusqu'à son rappel, puis écrit
  `{meilleur, wp, second_wp, terminale}` dans un tube et sort par `_exit`.
- Le père ne fait que sonder ce tube (`poll` non bloquant, replanifié par
  `scheduleIn`) et rendre le résultat par le rappel. `annuler!` tue le fils
  (SIGKILL sur son groupe) et le récolte : aucun zombie, aucun calcul orphelin.
- La position n'est jamais sérialisée : `fork` en donne une copie privée au fils
  (copie sur écriture), qui peut la faire évoluer sans toucher la partie en
  cours. Rejeu, classification, cache, courbe et dialogue restent dans le père.
- Replis : `ffi/util.runInSubProcess` (crochets SDL d'avant/après fork), puis
  `fork` FFI direct, puis évaluation EN MÉMOIRE par tranches (comportement
  d'avant ce module). Coutures : `opts.deporte: false` (mémoire, pour les
  tests), `opts.limite_ms` (borne d'une position, 5 min par défaut),
  `opts.forker` / `opts.horloge` (tests de `bg_eval_fork`).
- `Fond.lancer` traite un démarrage REFUSÉ (`nil` + message) comme un échec de
  la position : sans cela `en_cours` resterait armé et la file ne repartirait
  jamais. Couvert par `test/test_analyse_fond` et `test/test_eval_fork`.

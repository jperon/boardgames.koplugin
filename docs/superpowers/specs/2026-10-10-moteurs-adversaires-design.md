# Adversaires informatiques pour boardgames.koplugin — design

Date : 2026-10-10

## Objectif

Rendre `boardgames.koplugin` autosuffisant : y jouer contre la machine, à
niveau réglable, à tous ses jeux (échecs, dames 8×8 et 10×10, othello,
latrunculorum, rithmomachie). Il remplace ainsi `kochess.koplugin` (interface
mal finie : pas de vue du joueur noir, zones tactiles qui restent actives après
la sortie) ; `chess.koplugin` est obsolète (déjà intégré). **`kochess` et
`chess` ne sont ni modifiés ni supprimés** ; seul `boardgames` est touché
(plus, pour le build de Stockfish, `base/thirdparty`).

## Décisions validées

- Échecs : Stockfish 11 (tag officiel `sf_11`, évaluation classique, sans
  NNUE, ~1 Mo) au lieu du Stockfish récent (>100 Mo).
- Autres jeux : moteur MoonScript commun (alpha-bêta), un adaptateur par jeu.
  Moteurs natifs (Scan, Edax) non retenus maintenant ; l'interface
  d'adaptateur ne les exclut pas pour plus tard.
- Moteurs « raisonnablement forts », niveau de difficulté réglable.
- Plateformes : toutes les cibles de KOReader ; l'installation manuelle du
  binaire est admise là où elle réduit notablement la complexité (précédent :
  Kobo mini).
- Code en MoonScript (sources `.moon` = vérité ; `.lua` compilés commités
  comme aujourd'hui).

## 1. Stockfish 11 (échecs)

- **Build** : projet `base/thirdparty/stockfish` (sous-module `base`, commit
  séparé) compilant `sf_11` sans NNUE pour chaque cible, installé dans
  `koreader/`. Android : empaqueté comme `libstockfish.so` (seules les
  bibliothèques natives de l'APK sont exécutables). Points de départ à
  examiner : `/tmp/opencode/build-stockfish.sh`,
  `platform/android/fetch-stockfish.sh` (qui télécharge le Stockfish récent
  et doit cesser de le faire).
- **Localisation du binaire**, dans l'ordre : `android.nativeLibraryDir ..
  "/libstockfish.so"`, `koreader/stockfish`, `boardgames.koplugin/bin/stockfish`
  (installation manuelle). Absent partout : message clair, partie à deux
  joueurs possible.
- **Client UCI** (`uci.moon`) : processus lancé par `fork/exec` via FFI
  (idée reprise de `kochess/utils.lua`, sans dépendance à ce plugin),
  poignée de main `uci`/`isready`, lecture non bloquante pilotée par
  `UIManager`.
- **Niveau** : `Skill Level` (0–20) et temps de réflexion borné ; option
  `UCI_LimitStrength`/`UCI_Elo` si SF11 l'expose.
- **Cycle de vie** : démarré avec la partie, arrêté à sa fermeture
  (`quit`, puis `waitpid`, puis `kill` en dernier recours). Aucun processus
  orphelin.

## 2. Moteur MoonScript commun

- `search.moon` : alpha-bêta avec approfondissement itératif, limite de temps,
  table de transposition (Zobrist), ordonnancement des coups.
- Adaptateur par jeu (`ai_<jeu>.moon`) : `coups`, `jouer`, `annuler`,
  `evaluer`, `hachage`, `fini`. Il travaille sur une représentation compacte
  propre au moteur, convertie depuis l'état du jeu ; la logique existante
  (pensée pour l'UI) n'est pas utilisée dans la recherche.
- Évaluations : dames (matériel, avancement, centre, mobilité) ; othello
  (mobilité, coins, stabilité) ; latrunculorum et rithmomachie (matériel puis
  mobilité). Rithmomachie : le tour est multi-étapes ; alpha-bêta d'abord,
  MCTS si le résultat est faible.
- Niveau 1–10 : profondeur/temps maximal, plus léger bruit sur l'évaluation
  aux niveaux bas.
- Exécution par tranches (~50 ms, `UIManager:scheduleIn`) : interface réactive,
  réflexion annulable.

## 3. Interface

- Dialogue de nouvelle partie commun : adversaire (humain/machine), couleur
  (blancs/noirs/aléatoire), niveau.
- Plateau retourné quand le joueur a les noirs.
- Fermeture d'un jeu : désinscription des zones tactiles, arrêt du moteur.
- Parité avec `kochess` : pas de reprise exhaustive ; les fonctions à
  conserver seront demandées à l'utilisateur en temps voulu.

## 4. Tests

- Perft sur chaque générateur de coups (références connues pour dames et
  othello).
- Client UCI testé contre un faux moteur.
- Test de force : un niveau élevé bat un niveau bas sur N parties.
- Les tests existants (`test/test_chess.moon`) continuent de passer.

## 5. Ordre de réalisation

1. `search.moon` + othello (valide le moteur).
2. Dames 8×8 et 10×10.
3. Client UCI + Stockfish + interface des échecs (vue noire).
4. Projet de build `thirdparty` sur toutes les cibles (indépendant de 3).
5. Latrunculorum.
6. Rithmomachie.

Délégation à des agents, un worktree chacun ; relecture des diffs et
exécution des tests par l'orchestrateur.

## Questions ouvertes

- Fonctions de `kochess` à conserver (PGN, minuteur, etc.).
- Valeurs de perft de référence pour latrunculorum et rithmomachie : à
  établir par les règles du plugin, faute de référence externe.

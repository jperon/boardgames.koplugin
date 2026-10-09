# Moteur commun et règles des jeux — plan d'implémentation

> **Pour les agents :** exécuter tâche par tâche (superpowers:subagent-driven-development ou executing-plans). Cases `- [ ]` à cocher. **Tu es l'exécutant : fais le travail toi-même, sans déléguer à un sous-agent ni via ACP.**

**But :** fournir un moteur de recherche commun (MoonScript, alpha-bêta, réglable par niveau, exécutable par tranches) et, pour chaque jeu, un adaptateur de règles exploitable par ce moteur (othello, dames, latrunculorum, rithmomachie), plus le client UCI pour Stockfish 11 (échecs).

**Architecture :** `search.moon` ne connaît aucun jeu : il manipule un objet « jeu » respectant l'interface ci-dessous. Chaque jeu a un fichier `ai_<jeu>.moon` qui réimplémente les règles sur une représentation compacte (plateau à plat), indépendante des modules d'interface existants ; sa justesse est établie par **test différentiel** contre le module de règles existant (`othello.moon`, `checkers.moon`, `latrunculorum.moon`, `rithmomachia.moon`). Les échecs passent par `uci.moon` (client UCI, transport injectable).

**Stack :** MoonScript (sources de vérité) compilé en Lua par `moonc` ; exécution des tests sous **LuaJIT** (même sémantique que KOReader, module `bit` disponible).

**Spec :** `docs/superpowers/specs/2026-10-10-moteurs-adversaires-design.md`

**Hors périmètre de ce plan (plans suivants) :** intégration dans l'interface (dialogue de nouvelle partie, retournement du plateau, fermeture propre), projet de build `base/thirdparty/stockfish`.

## Contraintes globales

- Code en `.moon` ; les `.lua` compilés sont commités à côté (comme l'existant). Ne jamais éditer un `.lua` à la main.
- **Pas de mot-clé `end`, `then`, `function`, `local` ; pas de `class`** (style de l'utilisateur) : modules en `with {}` / tables, flèche épaisse `=>` pour les méthodes, `\` pour les appels de méthode. Jamais un corps de branche réduit à `nil` ; parenthéser `a\match "x" or b\match "y"`. Ne jamais changer l'indentation d'une ligne sans que `if/for/while/->/=>` l'ouvre au-dessus.
- Utiliser l'exécutable du projet : `moonc` pour compiler, `luajit` pour exécuter. **Exécuter réellement** les tests avant de conclure.
- MoonScript 0.8 n'a **pas** de `repeat…until` (utiliser `while`), et `@rng(...)` appelle une *méthode* : écrire `(@rng)(...)` pour une fonction stockée dans un champ.
- `test/run.sh` recompile tout `.moon` plus récent que son `.lua` (dates arbitraires après un checkout) : avant chaque commit, `git status` et `git checkout -- <fichier>` pour tout `.lua` modifié hors périmètre de la tâche.
- Aucune dépendance à `kochess.koplugin` ni à `chess.koplugin` (non modifiés).
- Périmètre de fichiers : uniquement ceux nommés par la tâche. `git add` fichier par fichier, jamais `git add -A` (le dépôt a des changements en attente non liés, p. ex. `board_games_latrunculorum.lua`).
- Commits **intermédiaires** (un par étape de commit du plan), fin de message : `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
- Aucune règle inventée : toute règle d'un adaptateur cite le fichier et les lignes du module existant (ou du `.md` de règles) dont elle est tirée ; si la preuve manque, ne pas coder, le signaler.

## Interface « jeu » (contrat entre `search.moon` et les adaptateurs)

Un *coup* est un **tour complet** (une séquence de sauts en un seul coup, un placement, un passage) : valeur opaque, **unique dans la liste** (nombre, chaîne ou table utilisée comme clé).

| Méthode | Rôle |
|---|---|
| `jeu\coups!` | liste des coups légaux du joueur au trait (vide si partie finie) |
| `jeu\jouer coup` | applique le coup, change le trait |
| `jeu\annuler!` | annule le dernier coup joué (pile) |
| `jeu\fin!` | `nil` si la partie continue, sinon score **du point de vue du joueur au trait** : `MAT` (gagné), `-MAT` (perdu), `0` (nul) |
| `jeu\evaluer!` | score statique **du point de vue du joueur au trait** (~100 = un pion) |
| `jeu\hachage!` | deux entiers 32 bits `h1, h2` (Zobrist incrémental) |
| `jeu.ordre` (optionnel) | `jeu\ordre coup` → nombre, plus grand = à essayer d'abord |

`MAT = 1000000`.

## Fichiers

| Fichier | Rôle |
|---|---|
| `test/run.sh` (créer) | compile les `.moon` modifiés puis exécute `test/test_<nom>.lua` sous LuaJIT |
| `search.moon` (créer) | recherche commune |
| `test/test_search.moon`, `test/jeu_morpion.moon` (créer) | test du moteur sur un jeu jouet |
| `zobrist.moon` (créer) | tables de hachage déterministes |
| `ai_othello.moon`, `test/test_ai_othello.moon` | adaptateur othello |
| `ai_checkers.moon`, `test/test_ai_checkers.moon` | adaptateur dames 8×8 et 10×10 |
| `ai_latrunculorum.moon`, `test/test_ai_latrunculorum.moon` | adaptateur latrunculorum |
| `ai_rithmomachia.moon`, `test/test_ai_rithmomachia.moon` | adaptateur rithmomachie |
| `uci.moon`, `test/test_uci.moon` | client UCI, transport injectable |

## Revue : cas à ne pas oublier

- Aucun coup légal pour le joueur au trait (othello : passe ; dames : défaite) — `coups!` vide ou coup de passe, jamais de plantage.
- Partie déjà terminée à la racine : `meilleur_coup` renvoie `nil` sans erreur.
- Temps épuisé avant la fin d'une itération : on garde le meilleur coup de l'itération complète précédente (au moins la profondeur 1).
- Annulation (`annuler!`) exacte après `jouer` pour chaque coup, y compris prises multiples et promotions : l'état doit être identique (test d'aller-retour).
- Niveau le plus bas : le moteur joue des coups légaux (jamais un coup hors liste) malgré le bruit.

---

### Task 0 : exécuteur de tests

**Files :** Create `test/run.sh`

- [ ] **Step 1 : créer `test/run.sh`**

```sh
#!/bin/sh
# Usage : test/run.sh [nom ...]   (sans argument : tous les test/test_*.moon sauf test_chess)
# Compile les .moon (racine + test/) puis exécute les tests sous LuaJIT.
set -e
cd "$(dirname "$0")/.."
for f in *.moon test/*.moon; do
  [ -e "$f" ] || continue
  l="${f%.moon}.lua"
  if [ ! -e "$l" ] || [ "$f" -nt "$l" ]; then moonc "$f" >/dev/null; fi
done
if [ $# -gt 0 ]; then tests="$*"; else
  tests=$(ls test/test_*.moon | sed 's|test/test_||;s|\.moon||' | grep -v '^chess$')
fi
rc=0
for t in $tests; do
  echo "== $t"
  LUA_PATH='./?.lua;;' luajit "test/test_$t.lua" || rc=1
done
exit $rc
```

- [ ] **Step 2 :** `chmod +x test/run.sh && test/run.sh` — attendu : aucun test pour l'instant (liste éventuellement vide) sans erreur du script. (`test_chess` est périmé — il fait `require 'chess'` — et reste exclu.)
- [ ] **Step 3 : commit** `git add test/run.sh && git commit -m "test: exécuteur LuaJIT"`.

---

### Task 1 : `search.moon` et `zobrist.moon`

**Files :** Create `search.moon`, `zobrist.moon`, `test/jeu_morpion.moon`, `test/test_search.moon`

**Produces :**
- `Recherche = require "search"`
- `Recherche.MAT`, `Recherche.NIVEAUX` (10 entrées `{profondeur, temps (ms), bruit}`)
- `Recherche.nouveau jeu, {niveau:, profondeur:, temps:, bruit:, rng:}` → objet `r`
- `r\avancer ms` → `fini, coup` : travaille au plus `ms` ms CPU puis rend la main ; `fini` vaut `true` quand le coup est définitif (`coup` peut être `nil` si aucun coup légal)
- `Recherche.meilleur_coup jeu, opts` → coup (synchrone, boucle sur `avancer`)
- `r.score`, `r.noeuds`, `r.profondeur_atteinte`
- `Zobrist = require "zobrist"` ; `Zobrist.table n_cases, n_etats` → tableau `t[case][etat] = {h1, h2}`, déterministe (générateur congruentiel fixe)

- [ ] **Step 1 : jeu jouet `test/jeu_morpion.moon`** (morpion, implémente le contrat)

```moonscript
import bxor from require "bit"
Zobrist = require "zobrist"
MAT = 1000000
LIGNES = {{1,2,3},{4,5,6},{7,8,9},{1,4,7},{2,5,8},{3,6,9},{1,5,9},{3,5,7}}
Z = Zobrist.table 9, 2

with {}
  .nouveau = (cases) ->
    -- cases : chaîne de 9 caractères parmi "X", "O", "." ; X joue en premier si égalité de pièces
    j = {c: {}, trait: 1, pile: {}, h1: 0, h2: 0}
    nx, no = 0, 0
    for i = 1, 9
      ch = cases\sub i, i
      v = (ch == "X" and 1) or (ch == "O" and 2) or 0
      j.c[i] = v
      nx += 1 if v == 1
      no += 1 if v == 2
      if v > 0
        j.h1 = bxor j.h1, Z[i][v][1]
        j.h2 = bxor j.h2, Z[i][v][2]
    j.trait = nx > no and 2 or 1
    setmetatable j, __index: .methodes
    j
  .methodes =
    gagnant: =>
      for l in *LIGNES
        v = @c[l[1]]
        return v if v > 0 and v == @c[l[2]] and v == @c[l[3]]
    coups: =>
      return {} if @gagnant!
      [i for i = 1, 9 when @c[i] == 0]
    jouer: (i) =>
      @c[i] = @trait
      @h1 = bxor @h1, Z[i][@trait][1]
      @h2 = bxor @h2, Z[i][@trait][2]
      @pile[#@pile + 1] = i
      @trait = 3 - @trait
    annuler: =>
      i = table.remove @pile
      @trait = 3 - @trait
      @h1 = bxor @h1, Z[i][@trait][1]
      @h2 = bxor @h2, Z[i][@trait][2]
      @c[i] = 0
    fin: =>
      if g = @gagnant!
        return g == @trait and MAT or -MAT
      for i = 1, 9
        return nil if @c[i] == 0
      0
    evaluer: => 0
    hachage: => @h1, @h2
```

- [ ] **Step 2 : test qui échoue `test/test_search.moon`**

```moonscript
helpers = require "test.helpers"
Recherche = require "search"
Morpion = require "test.jeu_morpion"
results = {}
push = (v) -> results[#results + 1] = v

push helpers.runTest "morpion : prend la victoire en un coup", ->
  j = Morpion.nouveau "XX.OO...."   -- X au trait, gagne en 3
  helpers.assertEqual Recherche.meilleur_coup(j, profondeur: 4, temps: 5000), 3

push helpers.runTest "morpion : bloque la menace adverse", ->
  j = Morpion.nouveau "OO.X..X.."   -- X au trait ; O menace 3 ; X ne gagne pas en un coup
  helpers.assertEqual Recherche.meilleur_coup(j, profondeur: 4, temps: 5000), 3

push helpers.runTest "morpion : partie vide = nulle (score 0 à pleine profondeur)", ->
  j = Morpion.nouveau "........."
  r = Recherche.nouveau j, profondeur: 9, temps: 60000
  fini = false
  while not fini
    fini = r\avancer 50
  helpers.assertEqual r.score, 0

push helpers.runTest "partie terminée : aucun coup, pas d'erreur", ->
  j = Morpion.nouveau "XXXOO...."
  helpers.assertEqual Recherche.meilleur_coup(j, profondeur: 4, temps: 1000), nil

push helpers.runTest "tranches : avancer rend la main avant la fin puis termine", ->
  j = Morpion.nouveau "........."
  r = Recherche.nouveau j, profondeur: 9, temps: 60000
  fini = r\avancer 1
  helpers.assertFalse fini, "doit rendre la main après 1 ms"
  while not fini
    fini = r\avancer 50

push helpers.runTest "niveau 1 : coup toujours légal malgré le bruit", ->
  math.randomseed 7
  for _ = 1, 50
    j = Morpion.nouveau "X...O...."
    c = Recherche.meilleur_coup j, niveau: 1
    helpers.assertEqual j.c[c], 0, "coup illégal #{c}"

os.exit 1 if not helpers.report results
print "All tests passed"
```

Pour `test.helpers` et `test.jeu_morpion` sous LuaJIT : `LUA_PATH='./?.lua;;'` (déjà fait par `run.sh`). Le champ `score` du test 3 doit refléter le dernier résultat de l'itération complète.

- [ ] **Step 3 :** `test/run.sh search` — attendu : échec (`module 'search' not found`).
- [ ] **Step 4 : `zobrist.moon`**

```moonscript
import bxor, band, tobit from require "bit"

-- Générateur congruentiel fixe : mêmes clés à chaque exécution (hachages reproductibles).
generateur = (graine) ->
  etat = graine
  ->
    etat = (etat * 1664525 + 1013904223) % 4294967296
    tobit etat

with {}
  .table = (n_cases, n_etats) ->
    g = generateur 20261010
    [[{g!, g!} for _ = 1, n_etats] for _ = 1, n_cases]
```

- [ ] **Step 5 : `search.moon`**

```moonscript
-- Recherche commune : negamax alpha-bêta, approfondissement itératif,
-- table de transposition, limite de temps, exécution par tranches.
import abs, huge, max, min from math
import clock from os
import create, resume, yield, status from coroutine
import sort, insert from table

MAT = 1000000
TT_MAX = 200000

NIVEAUX = {
  {profondeur: 1, temps: 100, bruit: 150}
  {profondeur: 2, temps: 150, bruit: 100}
  {profondeur: 2, temps: 200, bruit: 60}
  {profondeur: 3, temps: 300, bruit: 30}
  {profondeur: 4, temps: 500, bruit: 10}
  {profondeur: 5, temps: 800, bruit: 0}
  {profondeur: 6, temps: 1200, bruit: 0}
  {profondeur: 8, temps: 2000, bruit: 0}
  {profondeur: 12, temps: 3000, bruit: 0}
  {profondeur: 64, temps: 5000, bruit: 0}
}

maintenant = -> clock! * 1000

Recherche = {:MAT, :NIVEAUX}
Recherche.__index = Recherche

Recherche.nouveau = (jeu, opts={}) ->
  cfg = NIVEAUX[opts.niveau or 5]
  r = setmetatable {
    :jeu
    profondeur_max: opts.profondeur or cfg.profondeur
    temps: opts.temps or cfg.temps
    bruit: opts.bruit or cfg.bruit
    rng: opts.rng or math.random
    tt: {}
    tt_n: 0
    noeuds: 0
    profondeur_atteinte: 0
    fini: false
  }, Recherche
  r.co = create -> r\_iterer!
  r

Recherche.avancer = (ms) =>
  return true, @meilleur if @fini
  @debut or= maintenant!
  @echeance or= @debut + @temps
  @fin_tranche = maintenant! + ms
  ok, err = resume @co
  error err if not ok
  @fini = status(@co) == "dead"
  if @fini then true, @meilleur else false

Recherche.meilleur_coup = (jeu, opts) ->
  r = Recherche.nouveau jeu, opts
  while true
    fini, coup = r\avancer 1e9
    return coup if fini

Recherche.verifier = =>
  t = maintenant!
  if @meilleur != nil and t >= @echeance
    @stop = true
  elseif t >= @fin_tranche
    yield!

Recherche.ordonner = (coups, coup_tt) =>
  return unless @jeu.ordre or coup_tt != nil
  cles = {}
  for c in *coups
    cles[c] = (c == coup_tt) and huge or (@jeu.ordre and @jeu\ordre(c) or 0)
  sort coups, (a, b) -> cles[a] > cles[b]

Recherche._iterer = =>
  coups = @jeu\coups!
  return if #coups == 0
  for prof = 1, @profondeur_max
    coup, score = @racine prof, coups
    break if @stop or coup == nil
    @meilleur, @score, @profondeur_atteinte = coup, score, prof
    break if abs(score) > MAT - 1000
    -- meilleur coup en tête pour l'itération suivante
    for i, c in ipairs coups
      if c == coup
        table.remove coups, i
        insert coups, 1, c
        break

Recherche.racine = (prof, coups) =>
  alpha = -huge
  meilleur, meilleur_s = nil, -huge
  for coup in *coups
    @jeu\jouer coup
    s = -@negamax prof - 1, -huge, -alpha, 1
    @jeu\annuler!
    return nil if @stop
    s += @rng(-@bruit, @bruit) if @bruit > 0
    if s > meilleur_s
      meilleur, meilleur_s = coup, s
    alpha = s if @bruit == 0 and s > alpha
  meilleur, meilleur_s

Recherche.negamax = (prof, alpha, beta, ply) =>
  @noeuds += 1
  @verifier! if @noeuds % 256 == 0
  return 0 if @stop
  if f = @jeu\fin!
    if f > 0 then return f - ply
    elseif f < 0 then return f + ply
    else return 0
  return @jeu\evaluer! if prof <= 0
  h1, h2 = @jeu\hachage!
  e = @tt[h1]
  coup_tt = nil
  if e and e.h2 == h2
    coup_tt = e.coup
    if e.prof >= prof
      if e.drap == 0
        return e.score
      elseif e.drap == 1
        alpha = max alpha, e.score
      else
        beta = min beta, e.score
      return e.score if alpha >= beta
  coups = @jeu\coups!
  return @jeu\evaluer! if #coups == 0
  @ordonner coups, coup_tt
  alpha0 = alpha
  meilleur_s, meilleur_c = -huge, nil
  for coup in *coups
    @jeu\jouer coup
    s = -@negamax prof - 1, -beta, -alpha, ply + 1
    @jeu\annuler!
    return 0 if @stop
    if s > meilleur_s
      meilleur_s, meilleur_c = s, coup
    alpha = s if s > alpha
    break if alpha >= beta
  drap = (meilleur_s <= alpha0 and 2) or (meilleur_s >= beta and 1) or 0
  if @tt_n >= TT_MAX
    @tt, @tt_n = {}, 0
  @tt_n += 1 if not @tt[h1]
  @tt[h1] = {:h2, :prof, :drap, score: meilleur_s, coup: meilleur_c}
  meilleur_s

Recherche
```

- [ ] **Step 6 :** `test/run.sh search` — attendu : `All tests passed`. Corriger `search.moon` (jamais les tests) jusqu'au vert. Vérifier que les `.lua` générés existent.
- [ ] **Step 7 : commit** des `.moon` et `.lua` : `git add search.moon search.lua zobrist.moon zobrist.lua test/jeu_morpion.moon test/jeu_morpion.lua test/test_search.moon test/test_search.lua && git commit -m "search: recherche alpha-bêta commune par tranches"`.

---

### Task 2 : adaptateur Othello

**Files :** Create `ai_othello.moon`, `test/test_ai_othello.moon`. Source de vérité des règles : `othello.moon` (`verifier_coup` l.60–90, `placer`, `coup_possible`, `passer`, `scores`).

**Consumes :** `Recherche`, `Zobrist.table`.
**Produces :** `AiOthello = require "ai_othello"` ; `AiOthello.depuis_plateau plateau, joueur` (plateau 8×8 de `othello.moon` : `plateau[y][x]` ∈ {0,1,2}, `joueur` ∈ {1,2}) → jeu respectant le contrat ; coups = entier `(y-1)*8 + x` (1..64), **passe = `0`** (seul coup quand le joueur au trait n'a aucun coup mais l'adversaire en a un) ; `jeu\vers_xy coup` → `x, y` ; `fin!` : les deux sans coup → `MAT`/`-MAT`/`0` selon l'écart de pions.

- [ ] **Step 1 : tests (échouent)** : (a) *perft* depuis la position initiale (`othello.commencer!`, `joueur` = 2) : nombres de feuilles aux profondeurs 1..5 = **4, 12, 56, 244, 1396** ; (b) **test différentiel** : 200 parties aléatoires (graine fixe), à chaque trait, l'ensemble des coups de l'adaptateur égale celui de `othello.verifier_coup` sur les 64 cases (en tenant compte de la passe : `othello\coup_possible`/`passer`), puis on joue le même coup des deux côtés et on compare les plateaux et le trait ; (c) aller-retour `jouer`/`annuler` sur chaque coup d'une partie aléatoire : plateau et `hachage!` identiques ; (d) force : niveau 6 bat le niveau 1 (au moins 4 parties sur 6, couleurs alternées, graine fixe).
- [ ] **Step 2 :** `test/run.sh ai_othello` — attendu : échec (module absent).
- [ ] **Step 3 : implémenter `ai_othello.moon`.** Plateau à plat de 64 cases, pile d'annulation (case posée, liste des cases retournées, trait précédent, passe), Zobrist incrémental (`Zobrist.table 64, 2`). Évaluation (point de vue du trait) : somme de poids positionnels (`COINS=100, X=-25, C=-10, bords=+10, centre=±1…` à régler par test de force, tableau 8×8 symétrique), + mobilité (`10 × (mes coups − coups adverses)`), + `500 × (mes coins − coins adverses)` ; en fin de partie (≥ 56 pions) évaluer l'écart de pions brut ×100. `ordre coup` : poids positionnel de la case (coins d'abord).
- [ ] **Step 4 :** `test/run.sh ai_othello` jusqu'au vert (corriger l'implémentation, pas les valeurs de perft).
- [ ] **Step 5 : commit** (`.moon` + `.lua`) : `ai_othello: règles et évaluation othello`.

---

### Task 3 : adaptateur Dames (8×8 américaines et 10×10 internationales)

**Files :** Create `ai_checkers.moon`, `test/test_ai_checkers.moon`. Source de vérité : `checkers.moon` (options l.150–155 : `board_size`, `pawn_captures_backward`, `king_flying` ; `find_moves`/`find_captures` des classes `Pion` l.67 et `Dame` l.87 ; `calculate_valid_moves` l.210–240 ; capture obligatoire ; promotion « s'il ne fait qu'y passer, il reste homme » l.316 ; défaite sans coup l.239).

**Produces :** `AiCheckers.nouveau {taille: 8|10}` et `AiCheckers.depuis_jeu checkers` (convertit un objet `Checkers` : `board[y][x]` pièces avec `type!` 1..4, `turn`) ; coup = **tour complet** : table `{depart: {x,y}, chemin: {{x,y},…}, prises: {{x,y},…}}` utilisée comme identité (une table par coup) ; `jeu\vers_clics coup` → liste de `{x,y}` à cliquer dans l'ordre pour que l'interface rejoue le coup. Règle de la **capture maximale** : ne retenir que ce qu'impose `checkers.moon` (ne pas ajouter la règle de majorité si l'existant ne l'impose pas — le constater dans le code).

- [ ] **Step 1 : tests (échouent)** : (a) test différentiel : 100 parties aléatoires par taille (graine fixe), à chaque trait l'ensemble des tours complets (ensemble de chaînes `départ→…→arrivée/prises`) de l'adaptateur égale celui qu'on déduit de `Checkers` (parcourir `calculate_valid_moves` / `select_piece` / `move` sur une copie via `serialize`/`deserialize`, y compris les prises multiples) ; mêmes états finaux (plateau + gagnant) ; (b) aller-retour `jouer`/`annuler` identique (plateau, hachage) y compris prise multiple et promotion ; (c) positions construites à la main : prise obligatoire, prise arrière du pion en 10×10 seulement, dame volante en 10×10 seulement, pion qui traverse la ligne de promotion sans s'arrêter reste pion ; (d) fin : joueur sans coup = `-MAT` ; (e) force : niveau 6 bat le niveau 1 (≥ 4/6, couleurs alternées, graine fixe, 8×8).
- [ ] **Step 2 :** échec attendu.
- [ ] **Step 3 : implémenter.** Plateau à plat, pile d'annulation (cases touchées, pièces prises, promotion), Zobrist. Évaluation : pion = 100 (+ avancement ×2/rang), dame = 300 (8×8) / 320 (10×10), bonus centre, bonus dernière rangée défendue, mobilité ×2 ; `fin!` = `-MAT` sans coup.
- [ ] **Step 4 :** vert. **Step 5 : commit** `ai_checkers: règles et évaluation des dames`.

---

### Task 4 : adaptateur Latrunculorum

**Files :** Create `ai_latrunculorum.moon`, `test/test_ai_latrunculorum.moon`. Source de vérité : `latrunculorum.moon` (phase 1 de placement l.81–105 ; mouvements simples l.128, sauts l.139–170 avec **captures forcées** ; captures par encadrement l.172–245 ; `placer` l.248 ; fin de partie `game_over` l.330 ; `scores` l.358) et `Latrunculorum.md`, `board_games_latrunculorum.moon` pour l'enchaînement des sauts et le retrait différé des pièces (`captured_to_remove`).

**Produces :** `AiLatrunculorum.depuis_jeu latr` (convertit l'objet de `latrunculorum.moon` : `plateau`, `joueur`, `phase`, `pieces_placed`, `captures`) ; coup = placement `{x,y}` (phase 1) ou tour complet `{depart, chemin, prises}` (phase 2, sauts enchaînés inclus) ; `jeu\vers_clics coup`.

- [ ] **Step 1 : lire** `latrunculorum.moon` en entier et noter dans un commentaire d'en-tête de `ai_latrunculorum.moon` les règles reprises (fichier:lignes). Toute ambiguïté (retrait différé, qui capture, condition de fin) : ne pas deviner, consigner la décision et la preuve.
- [ ] **Step 2 : tests (échouent)** : test différentiel sur 100 parties aléatoires (placement puis déplacement) comme Task 3 (ensemble des coups, plateaux et trait identiques, y compris fin de partie) ; aller-retour `jouer`/`annuler` ; positions construites : saut obligatoire, enchaînement de sauts, capture par encadrement ; force : niveau 5 bat le niveau 1 (≥ 4/6).
- [ ] **Step 3 : implémenter** (phase de placement : peu d'évaluation, privilégier le centre ; phase 2 : matériel ×100 + mobilité ×3 ; `fin!` selon `game_over`). **Step 4 :** vert. **Step 5 : commit** `ai_latrunculorum: règles et évaluation`.

---

### Task 5 : adaptateur Rithmomachie

**Files :** Create `ai_rithmomachia.moon`, `test/test_ai_rithmomachia.moon`. Source de vérité : `rithmomachia.moon` (917 lignes : `DISPOSITION_INITIALE` l.351, mouvements l.205 `Pyramide`, captures temporaires et validation de fin de tour l.339–340 et l.879–908, victoires), `Rithmomachia.md`, `rithmomachia.csv`, `board_games_rithmomachia.moon`.

**Produces :** `AiRithmomachia.depuis_jeu rith` ; coup = tour complet (déplacement + captures validées + déclaration éventuelle de victoire) ; `jeu\vers_actions coup` → suite d'actions à rejouer sur le module de règles/l'interface.

- [ ] **Step 1 : étude préalable écrite** dans l'en-tête du fichier : liste exacte des pièces, mouvements, types de capture (rencontre, assaut, embuscade, siège…), conditions de victoire, avec fichier:lignes. **Si une règle ne peut pas être établie depuis le code ou le `.md`, ne pas l'inventer : la signaler à l'orchestrateur.**
- [ ] **Step 2 : tests (échouent)** : différentiel sur 50 parties aléatoires (ensemble des coups, plateau, victoire), aller-retour `jouer`/`annuler` (les pyramides à plusieurs étages doivent être restaurées), positions construites pour chaque type de capture ; force : niveau 5 bat le niveau 1 (≥ 4/6) — si l'alpha-bêta est trop faible ou trop lent (plus de 3 s au niveau 5), le consigner avec des mesures (une alternative MCTS fera l'objet d'une tâche séparée).
- [ ] **Step 3 : implémenter.** Évaluation : valeur des pièces (valeurs du jeu) + mobilité + avancement vers le camp adverse. **Step 4 :** vert. **Step 5 : commit** `ai_rithmomachia: règles et évaluation`.

---

### Task 6 : client UCI (échecs / Stockfish 11)

**Files :** Create `uci.moon`, `test/test_uci.moon`, `test/faux_moteur.moon`. Référence d'idée (ne pas dépendre) : `../kochess.koplugin/uci.lua` et `utils.lua` (`fork/exec/pipe/poll` en FFI).

**Produces :** `Uci = require "uci"` ; `Uci.nouveau transport` où `transport` fournit `transport\ecrire ligne` et `transport\lire!` (renvoie les lignes disponibles **sans bloquer**, `{}` sinon) et `transport\fermer!` ; `u\demarrer!` (envoie `uci`, attend `uciok` via `u\sonder!`) ; `u\niveau n` (n=1..10 → `setoption name Skill Level value ⌊(n-1)*20/9⌋`, et `movetime` = `100*n` ms) ; `u\position coups_uci, fen` ; `u\chercher!` (envoie `go movetime …`) ; `u\sonder!` → `coup_uci` (ex. `"e2e4"`) ou `nil` tant que `bestmove` n'est pas arrivé ; `u\arreter!` (`quit`, puis `fermer`). Transport réel `Uci.transport_processus chemin` (fork/exec/pipe/poll, FFI) et `Uci.localiser_binaire!` (ordre : `android.nativeLibraryDir/libstockfish.so`, `koreader/stockfish`, `boardgames.koplugin/bin/stockfish`, sinon `nil`).

- [ ] **Step 1 : tests (échouent)** avec un faux transport scripté (`faux_moteur`) répondant `id name…`, `uciok`, `readyok`, `bestmove e2e4 ponder e7e5` : poignée de main, `niveau 1` → `Skill Level 0`, `niveau 10` → `Skill Level 20`, `position startpos moves e2e4 e7e5` bien formée, `sonder!` rend `nil` puis `"e2e4"` ; `bestmove (none)` rend `nil` sans erreur ; lignes coupées/inconnues ignorées ; `arreter!` envoie `quit` et ferme.
- [ ] **Step 2 :** échec. **Step 3 : implémenter** `uci.moon` (+ transport réel en FFI, testé manuellement si un binaire `stockfish` est disponible sur la machine, sinon consigner « non testé en réel »). **Step 4 :** vert. **Step 5 : commit** `uci: client UCI pour Stockfish`.

---

## Auto-revue du plan

- Couverture du spec : §1 client UCI (Task 6 ; build et intégration UI : plans suivants), §2 moteur commun et adaptateurs (Tasks 1–5), §3 interface (hors périmètre), §4 tests (perft, faux moteur UCI, test de force, tests existants : exécuteur Task 0). Lacune assumée : build `thirdparty` et UI.
- Cohérence des noms : `Recherche.nouveau/avancer/meilleur_coup`, `jeu\coups!/jouer/annuler/fin!/evaluer!/hachage!`, `depuis_plateau`/`depuis_jeu`, `vers_clics` — identiques dans toutes les tâches.
- Dépendances : Task 1 d'abord ; 2, 3, 4, 5, 6 indépendantes entre elles ensuite (parallélisables, un worktree chacune).

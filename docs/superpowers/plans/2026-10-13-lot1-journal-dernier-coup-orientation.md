# Lot 1 — Journal des coups, dernier coup, orientation : plan d'implémentation

> **Pour les exécutants :** une tâche à la fois, dans l'ordre. Les cases `- [ ]`
> suivent l'avancement. Le plan est commité tâche par tâche.

**Objectif :** chaque jeu tient un journal de ses coups (coordonnées brutes),
l'affiche en « Dernier coup : … » dans la zone d'état, et les Dames /
Checkers / rithmomachie se retournent (rotation de 180°) quand l'humain joue
le second camp, sans changer la notation.

**Architecture :** un module pur `bg_notation` (noms de cases, rotation,
sérialisation d'un journal). Chaque jeu enregistre un coup **à son
achèvement**, dans la couche interface (jamais dans les moteurs de recherche :
`jouer`/`annuler` y sont des chemins chauds). Le journal est sérialisé avec
l'état (`exporter`/`importer`, `.sav`). Le contrat `def` gagne `coups!`,
`rejouer!`, `noter_dernier!` ; la base affiche la ligne de dernier coup.

**Stack :** MoonScript (`.moon` source de vérité, `.lua` compilé par
`test/run.sh`), LuaJIT, KOReader. Tests : `test/test_*.moon`, helpers dans
`test/helpers.moon`. Lancer : `test/run.sh <nom>` (sans argument : tout).

**Spec :** `docs/superpowers/specs/2026-10-13-parties-et-analyse-design.md`
(Lot 1).

## Contraintes globales
- Aucune compatibilité avec d'anciennes sauvegardes : supprimer le code
  « legacy / migration / compat » rencontré dans les fichiers touchés (par
  ex. `migrer_ancienne` et le champ `affiche_coups` de
  `board_games_checkers.moon`). Une sauvegarde illisible = nouvelle partie.
- MoonScript : jamais de mot-clé `end` ; ne jamais changer l'indentation sans
  bloc ouvrant ; parenthéser `a\match "x" or b\match "y"` ; jamais `class`
  nouveau (idiomes MoonScript, voir `MOONSCRIPT.md`). Utiliser `moonc` via
  `test/run.sh`, jamais seulement relire.
- Commentaires et identifiants en français, sobres, dans le style des fichiers
  voisins. Éditer les `.moon`, jamais les `.lua`.
- Cases nommées **depuis le camp des blancs** : `a` = colonne de gauche,
  rangée 1 = bas du plateau non retourné côté blanc. **Exception Othello** :
  notation standard, rangée 1 en haut (`depuis_haut`). La notation ne dépend
  jamais de l'orientation d'affichage.
- Un coup est enregistré à son achèvement ; un passage (Othello) n'est pas un
  coup ; le journal fait partie de l'état (annuler le raccourcit).
- Ne pas modifier `bg_search.moon`, `ai_*.moon` (sauf lecture).
- Ne `git add` que les fichiers de la tâche.

## Revue ciblée (cas que les spécifications ne testent pas d'elles-mêmes)
- Annulation après un coup machine (deux instantanés) : le journal revient
  exactement à l'état avant.
- Rafle aux Dames interrompue (pièce active) puis sauvegarde/rechargement :
  le parcours en cours est conservé, le coup n'est pas dupliqué.
- Échecs : promotion (`e7e8q`) et rechargement du `.sav` : `coups_uci` est
  aujourd'hui perdu au rechargement.
- Latrunculorum : un « retrait » ne change pas le trait ; il est un coup du
  journal à part entière.
- Rotation 180° sur plateau 10×10 : la parité des cases sombres est conservée
  (une symétrie par les seules rangées la casserait).

## Carte des fichiers
- Créer : `bg_notation.moon`, `test/test_bg_notation.moon`
- Modifier : `bg_plateau.moon`, `bg_checkers.moon`, `board_games_checkers.moon`,
  `bg_othello.moon`, `board_games_othello.moon`, `board_games_chess.moon`,
  `board_games_latrunculorum.moon`, `board_games_rithmomachia.moon`,
  `test/test_bg_plateau.moon`, `test/test_bg_checkers_sauvegarde.moon`,
  `test/test_chess_def.moon`, `test/test_ui_latrunculorum.moon`,
  `test/test_ui_rithmomachia.moon`
- Créer des tests : `test/test_journal_<jeu>.moon` par jeu

---

### Tâche 1 : module pur `bg_notation`

**Fichiers :** créer `bg_notation.moon`, `test/test_bg_notation.moon`.

**Interfaces — produit (tout le plan s'appuie dessus) :**
```
Notation.nom x, y, lignes, depuis_haut    -> "e4"  (x colonne 1.., y ligne moteur 1..lignes)
Notation.case nom, colonnes, lignes, depuis_haut -> x, y  ou nil si mal formé / hors plateau
Notation.pivoter c, r, colonnes, lignes   -> colonnes+1-c, lignes+1-r   (rotation 180°)
Notation.joindre liste                    -> "a|b|c"
Notation.separer texte                    -> {"a","b","c"}  (texte nil ou "" -> {})
```
`depuis_haut` faux : rangée = `lignes + 1 - y` (blancs en bas, y moteur = 1 en
haut). Vrai : rangée = `y`.

- [ ] **Étape 1 : test d'abord** (`test/test_bg_notation.moon`)
```moon
helpers = require "test.helpers"
Notation = require "bg_notation"
results = {}
push = (v) -> results[#results + 1] = v

push helpers.runTest "nom : blancs en bas (rangée = lignes+1-y)", ->
  helpers.assertEqual Notation.nom(1, 8, 8, false), "a1"
  helpers.assertEqual Notation.nom(8, 1, 8, false), "h8"
  helpers.assertEqual Notation.nom(5, 7, 8, false), "e2"
  helpers.assertEqual Notation.nom(10, 1, 10, false), "j10"

push helpers.runTest "nom : depuis_haut (Othello, rangée = y)", ->
  helpers.assertEqual Notation.nom(6, 5, 8, true), "f5"
  helpers.assertEqual Notation.nom(1, 1, 8, true), "a1"

push helpers.runTest "case est l'inverse de nom, sur les deux modes", ->
  for _, haut in ipairs {false, true}
    for y = 1, 8
      for x = 1, 8
        cx, cy = Notation.case Notation.nom(x, y, 8, haut), 8, 8, haut
        helpers.assertEqual cx, x
        helpers.assertEqual cy, y

push helpers.runTest "case : nom invalide ou hors plateau -> nil", ->
  helpers.assertEqual Notation.case("z9", 8, 8, false), nil
  helpers.assertEqual Notation.case("a0", 8, 8, false), nil
  helpers.assertEqual Notation.case("i1", 8, 8, false), nil
  helpers.assertEqual Notation.case("", 8, 8, false), nil
  helpers.assertEqual Notation.case("e", 8, 8, false), nil

push helpers.runTest "pivoter : rotation 180°, involutive, parité conservée (10x10)", ->
  c, r = Notation.pivoter 1, 1, 10, 10
  helpers.assertEqual c, 10
  helpers.assertEqual r, 10
  for y = 1, 10
    for x = 1, 10
      c2, r2 = Notation.pivoter x, y, 10, 10
      helpers.assertEqual (x + y) % 2, (c2 + r2) % 2
      c3, r3 = Notation.pivoter c2, r2, 10, 10
      helpers.assertEqual c3, x
      helpers.assertEqual r3, y

push helpers.runTest "joindre / separer : aller-retour, vide", ->
  helpers.assertEqual Notation.joindre({"e2e4", "e7e5"}), "e2e4|e7e5"
  l = Notation.separer "c3 e5 g7|d6 f4"
  helpers.assertEqual #l, 2
  helpers.assertEqual l[1], "c3 e5 g7"
  helpers.assertEqual #Notation.separer(""), 0
  helpers.assertEqual #Notation.separer(nil), 0

helpers.finish results
```
(Si `helpers.finish` n'existe pas, copier la dernière ligne de
`test/test_bg_historique.moon`.)

- [ ] **Étape 2 :** `test/run.sh bg_notation` → doit échouer (module absent).
- [ ] **Étape 3 :** écrire `bg_notation.moon` :
```moon
-- bg_notation.moon
-- Noms de cases, rotation d'affichage et sérialisation d'un journal de coups.
-- Module PUR (aucun require de KOReader). Les noms sont toujours ceux du camp
-- des blancs : la notation ne dépend jamais de l'orientation d'affichage.
import char, byte from string
import concat from table

Notation = {}

-- (x, y) moteur -> "e4". `depuis_haut` : rangée = y (Othello) ; sinon les
-- blancs sont en bas et la rangée vaut lignes + 1 - y.
Notation.nom = (x, y, lignes, depuis_haut) ->
  rang = depuis_haut and y or lignes + 1 - y
  "#{char 96 + x}#{rang}"

-- "e4" -> x, y moteur ; nil si mal formé ou hors plateau.
Notation.case = (nom, colonnes, lignes, depuis_haut) ->
  lettre, chiffres = (nom or "")\match "^(%l)(%d+)$"
  return nil unless lettre
  x = byte(lettre) - 96
  rang = tonumber chiffres
  return nil if x < 1 or x > colonnes or rang < 1 or rang > lignes
  x, depuis_haut and rang or lignes + 1 - rang

-- Rotation de 180° d'une case d'écran/moteur (vue du second joueur).
Notation.pivoter = (c, r, colonnes, lignes) -> colonnes + 1 - c, lignes + 1 - r

Notation.joindre = (liste) -> concat liste, "|"

Notation.separer = (texte) -> [c for c in (texte or "")\gmatch "[^|]+"]

Notation
```
- [ ] **Étape 4 :** `test/run.sh bg_notation` → PASS.
- [ ] **Étape 5 :** commit `bg_notation.moon test/test_bg_notation.moon` — « notation: module pur noms de cases, rotation, journal ».

---

### Tâche 2 : base `bg_plateau` — dernier coup, rotation 180°, contrat

**Fichiers :** modifier `bg_plateau.moon` (en-tête ~l.60-90, `.statut` ~l.738,
`.vers_case` ~l.777), `test/test_bg_plateau.moon` (test « orientation » ~l.716).

**Interfaces — consomme :** `Notation.pivoter`. **Produit :** contrat `def`
documenté ; la base affiche `def.noter_dernier!` ; `vers_case` en rotation.

- [ ] **Étape 1 : tests.** Remplacer le test « orientation » : cliquer au
  coin haut-gauche d'un plateau retourné doit donner
  `{def.colonnes, def.lignes}` (et non `{1, def.lignes}`). Ajouter :
  « statut : ajoute la ligne de def.noter_dernier! quand elle est fournie » (le
  faux jeu de `test_bg_plateau` définit `noter_dernier: -> "Dernier coup : e2e4"`
  et `o\statut!` doit contenir cette ligne en dernier, avant « La machine
  réfléchit… » s'il y a lieu) ; « statut : sans noter_dernier, inchangé ».
- [ ] **Étape 2 :** lancer `test/run.sh bg_plateau` → échecs attendus.
- [ ] **Étape 3 : implémenter.**
  - `vers_case` : après le calcul de `c`, `r` bornés, si `@orien` :
    `c, r = Notation.pivoter c, r, @def.colonnes, @def.lignes` (remplace
    `r = @def.lignes + 1 - r if @orien`). `Notation = require "bg_notation"` en tête.
  - `.statut` : après `@def.texte_statut!`, si `@def.noter_dernier` et le
    texte renvoyé est non vide, l'ajouter comme ligne.
  - En-tête : documenter `def.coups!`, `def.rejouer! liste`, `def.noter_dernier!`
    (« texte du dernier coup ou nil ») et préciser que `def.orientation` signifie
    **rotation de 180°** et que `ctx.orientation` est le même booléen pour
    `dessiner`.
- [ ] **Étape 4 :** `test/run.sh bg_plateau` → PASS ; puis `test/run.sh` complet : seuls les échecs liés à l'orientation du latrunculorum/rithmomachie (corrigés aux tâches 6 et 7) sont tolérés, à noter dans le message de commit.
- [ ] **Étape 5 :** commit — « bg_plateau: rotation 180°, ligne de dernier coup, contrat du journal ».

---

### Tâche 3 : Dames et Checkers (journal, dernier coup, orientation, sans legacy)

**Fichiers :** modifier `bg_checkers.moon` (`reset`, `select_piece`, `move`,
`serialize`, `deserialize`, ~l.157-370), `board_games_checkers.moon`
(`exporter`/`importer`/`charger_sauvegarde`/`def`), `test/test_bg_checkers_sauvegarde.moon` ;
créer `test/test_journal_dames.moon`.

**Interfaces — consomme :** `Notation.nom x, y, taille, false`, `.case`,
`.pivoter`, `.joindre`, `.separer`. **Produit :** `jeu.journal` (liste de
chaînes `"c3 e5 g7"` = cases visitées par le coup, départ compris),
`jeu.parcours` (cases du coup en cours, vide hors rafle),
`def.coups!`, `def.rejouer! liste`, `def.noter_dernier!`.

Règles de conception :
- `bg_checkers` est le moteur de l'interface seulement (la recherche utilise
  `ai_checkers`) : on peut y journaliser.
- Dans `move` : au premier `move` d'un tour, `parcours = {nom de @selected}` ;
  chaque `move` ajoute la case d'arrivée ; quand `turn_ended` est vrai, le coup
  `concat(parcours, " ")` est ajouté à `journal` et `parcours` est vidé. Une
  sélection sans `move` n'écrit rien.
- `reset` vide `journal` et `parcours`. `serialize` écrit le journal
  (`Notation.joindre`) et le parcours en deux lignes finales ; `deserialize` les
  relit. Supprimer le champ « affiche_coups » (`"0"`), `migrer_ancienne` et
  `checkers_game.sav` : le nouveau format est : taille, `taille` rangées, trait,
  sélection, vainqueur, pièce active, parcours, journal.
- `def.orientation = (cfg) -> cfg.machine and cfg.joueur == 2`. `dessiner` :
  chaque case/pièce/point de coup (écran) s'obtient par
  `Notation.pivoter x, y, taille, taille` quand `ctx.orientation` ; le damier
  `(x+y)%2` se calcule sur les coordonnées moteur avant pivot.
- `noter_dernier!` : « Dernier coup : blancs c3-e5-g7 » (camp = trait inverse
  du trait courant quand la partie continue, ou parité de `#journal` : coup n°
  impair = blancs ; **attention** : aux Dames le camp qui joue peut ne pas
  alterner à la parité si un camp passe — ici il alterne toujours, donc parité
  correcte).
- `rejouer!` : `reset`, puis pour chaque coup : `select_piece` sur la première
  case, `move` sur chacune des suivantes ; renvoie faux au premier refus.

- [ ] **Étape 1 : tests** (`test/test_journal_dames.moon`), au minimum :
  1. un pas simple blanc puis un noir : `coups!` = deux entrées à deux cases
     (`"c3 d4"`-style, valeurs vérifiées avec `Notation.nom`) ;
  2. une rafle de deux prises est UN seul coup à trois cases ;
  3. `exporter`/`importer` en pleine rafle (pièce active) : le coup n'est ni
     perdu ni dupliqué après `importer`, puis achevé ;
  4. annulation via `importer(ancien exporter!)` : journal identique à avant ;
  5. `rejouer!(coups!())` redonne exactement `serialize` (partie aléatoire de
     40 coups légaux, graine fixe, 8×8 et 10×10) ;
  6. `rejouer!` renvoie faux sur `{"a1 b2"}` (coup illégal) ;
  7. `def.orientation({machine:true, joueur:2})` vrai, `({machine:false, joueur:2})` faux ;
  8. `dessiner` retourné : le pion de la case moteur (1,1) apparaît à la case
     écran (taille, taille) — vérifier un pixel du tampon ;
  9. le plus ancien fichier `checkers_game.sav` n'est plus lu (aucune migration).
- [ ] **Étape 2 :** `test/run.sh journal_dames bg_checkers_sauvegarde` → échecs attendus.
- [ ] **Étape 3 :** implémenter selon les règles ci-dessus ; adapter
  `test_bg_checkers_sauvegarde` au nouveau format.
- [ ] **Étape 4 :** `test/run.sh journal_dames bg_checkers_sauvegarde aide_dessin ai_checkers` → PASS.
- [ ] **Étape 5 :** commit — « dames/checkers: journal des coups, dernier coup, plateau retourné, sans migration ».

---

### Tâche 4 : Othello

**Fichiers :** modifier `bg_othello.moon` (`placer`, `charger`, `sauver`,
`commencer`), `board_games_othello.moon` (`exporter`, `importer`, `def`) ;
créer `test/test_journal_othello.moon`.

**Interfaces — consomme :** `Notation.nom x, y, 8, true`, `.case`, `.joindre`,
`.separer`. **Produit :** `jeu.journal` (liste de `"f5"`), `def.coups!`,
`def.rejouer!`, `def.noter_dernier!`.

Règles :
- `placer` : quand le coup est valide, ajouter `Notation.nom x, y, 8, true` à
  `journal` (avant le changement de joueur). Les passages (`passer`) n'écrivent
  rien. `commencer` vide le journal.
- `exporter` = `"#{joueur}\n#{journal joint}\n#{plateau}"`, `importer` et
  `charger`/`sauver` suivent (le journal est la ligne 2). Pas de lecture de
  l'ancien format.
- `rejouer!` : `commencer`, puis pour chaque coup : si `not jeu\coup_possible!`
  alors `jeu\passer!` ; vérifier `verifier_coup` puis `placer` ; faux sinon.
- `noter_dernier!` : « Dernier coup : noirs f5 » (le camp qui vient de jouer
  est `joueurs[jeu.joueur]` si pas de passage ; utiliser plutôt le **joueur
  enregistré** : stocker dans `journal` des entrées `"f5"` et dans une table
  parallèle `jeu.camps` le joueur correspondant, sérialisée dans la même
  ligne sous la forme `f5:2|d6:1`; `coups!` renvoie les noms seuls).
- Pas d'orientation (Othello ne se retourne pas).

- [ ] **Étape 1 : tests** : première ouverture noire `f5` valide ; `coups!` après
  trois coups ; un passage (position construite à la main où le trait n'a pas de
  coup) n'ajoute pas d'entrée mais `rejouer!` reconstitue la partie ;
  `exporter`/`importer` aller-retour ; annulation ; partie complète aléatoire
  64 cases : `rejouer!(coups!())` redonne le même `afficher!` ; coup illégal → faux.
- [ ] **Étape 2-4 :** rouge, implémenter, `test/run.sh journal_othello ai_othello aide_dessin` PASS.
- [ ] **Étape 5 :** commit — « othello: journal des coups et dernier coup ».

---

### Tâche 5 : Échecs

**Fichiers :** modifier `board_games_chess.moon` (`def`, ~l.193-520),
éventuellement `bg_echecs.moon` (`sauver`/`charger`) ; créer
`test/test_journal_chess.moon` (+ adapter `test/test_chess_def.moon`).

**Interfaces :** `coups_uci` existe déjà (module-local). **Produit :**
`def.coups!` = copie de `coups_uci` ; `def.rejouer! liste` ; `def.noter_dernier!`.

Règles :
- `rejouer!` : `jeu\commencer!`, vider `coups_uci`, `CoupsUci.appliquer jeu, c`
  pour chaque coup puis l'ajouter à `coups_uci` ; faux au premier échec. Remet
  `promotion_en_attente`, `machine_bloquee` à neuf et réinitialise les chronos
  comme `nouvelle_partie_humaine`.
- `noter_dernier!` : « Dernier coup : blancs e2e4 » (camp : parité de
  `#coups_uci`, impair = blancs) ; nil si journal vide.
- **Persistance (défaut découvert)** : aujourd'hui `charger_sauvegarde`
  (`jeu\charger!`) ne restaure pas `coups_uci`. Faire écrire/relire `coups_uci`
  avec la sauvegarde (même fichier, ligne dédiée, ou fichier voisin
  `chess_coups.sav`, au choix de l'exécutant tant qu'un test de
  rechargement le prouve). Pas de lecture d'ancien format.
- `texte_statut` : le dernier coup est ajouté par la base (tâche 2) ; ne pas
  le dupliquer.

- [ ] **Étape 1 : tests** : après `e2e4 e7e5`, `coups!` identique ; `noter_dernier!`
  = « Dernier coup : noirs e7e5 » ; promotion `a7a8q` journalisée ;
  `rejouer!` aller-retour sur la partie du berger (`e2e4 e7e5 f1c4 b8c6 d1h5
  g8f6 h5f7`) donne la même position (`jeu\afficher!`) ; coup illégal → faux ;
  sauvegarde puis rechargement conserve `coups!`.
- [ ] **Étape 2-4 :** rouge, implémenter, `test/run.sh journal_chess chess_def coups_uci` PASS (noter que `test/run.sh` exclut `chess` : lancer aussi `test/run.sh chess` si possible).
- [ ] **Étape 5 :** commit — « échecs: journal exposé au contrat, rejouer, persistance des coups ».

---

### Tâche 6 : Latrunculorum (journal, dernier coup, retrait de l'orientation)

**Fichiers :** modifier `board_games_latrunculorum.moon` (`Logique.nouvelle`,
`Logique.tap`, `def`) ; créer `test/test_journal_latrunculorum.moon` ; adapter
`test/test_ui_latrunculorum.moon`.

**Interfaces — consomme :** `Notation`. **Produit :** `etat.journal` (liste),
`Logique.jouer etat, coup` (enregistre puis `etat.jeu\jouer coup`),
`def.coups!`, `def.rejouer!`, `def.noter_dernier!`.

Codage d'un coup (case = `Notation.nom x, y, 8, false`) :
- placement : `"d4"` ; tour (pas simple ou saut) : `"a2a3"` (départ+arrivée,
  le saut est déterminé par la géométrie) ; retrait : `"xd4"`.

Règles :
- Toute exécution de coup passe par `Logique.jouer` (taps humains et
  `appliquer_coup_machine`) ; le moteur de recherche (`ai_latrunculorum`) n'est
  **pas** touché.
- Le journal est sérialisé par le `def` : `exporter` = `jeu\exporter!` suivi de
  la ligne `\njournal=<joint>` ; `importer` coupe cette ligne avant
  `Latrunculorum.importer` ; idem `sauver_sauvegarde`/`charger_sauvegarde`.
- `rejouer!` : `Logique.nouvelle`, puis pour chaque coup chercher dans
  `jeu\coups!` celui qui a le même codage, le jouer via `Logique.jouer` ; faux
  si introuvable.
- **Supprimer** `orientation` du `def`, `Logique.vers_jeu`/`vers_ecran` avec
  leur argument `retourne`, et `retourne` dans `dessiner` (le plateau n'est
  jamais retourné). Mettre à jour les tests qui visaient la vue retournée.
- `noter_dernier!` : « Dernier coup : blancs d4 » (camp = joueur qui a joué,
  consigné avec le coup : stocker `camp` dans une liste parallèle sérialisée
  `d4:1|xe5:2`).

- [ ] **Étape 1 : tests** : phase de placement (`d4`), phase 2 (`a2a3`), saut,
  retrait (`xd4`, le trait ne change pas), `rejouer!` ∘ `coups!` = identité sur
  une partie machine contre machine de 60 coups (`test/arene` ou boucle
  directe), annulation, rechargement, `def.orientation == nil`.
- [ ] **Étape 2-4 :** rouge, implémenter, `test/run.sh journal_latrunculorum ui_latrunculorum ai_latrunculorum` PASS.
- [ ] **Étape 5 :** commit — « latrunculorum: journal, dernier coup ; plus de retournement ».

---

### Tâche 7 : Rithmomachie (journal, dernier coup, orientation)

**Fichiers :** modifier `board_games_rithmomachia.moon` (`def`, `exporter`,
`importer`, `jouer_coup`, `tenter_retour`, `appliquer_coup_machine`,
`dessiner`), créer `test/test_journal_rithmomachia.moon` ; adapter
`test/test_ui_rithmomachia.moon`, `test/test_aide_dessin.moon`.

**Interfaces — consomme :** `Notation`. **Produit :** `S.journal`,
`def.coups!`, `def.rejouer!`, `def.noter_dernier!`.

Règles :
- Plateau `COLS × ROWS` (8×16). Repérer dans `DISPOSITION` (`ai_rithmomachia`)
  de quel côté (y petit ou grand) sont les blancs : la rangée 1 est le fond de
  camp blanc, `Notation.nom x, y, ROWS, false` si les blancs sont en bas
  (grand y), sinon utiliser `depuis_haut = true`. Documenter le choix dans un
  commentaire.
- Codage : mouvement = `"d1e3"` ; avec captures `"d1e3xe4,f5"` (cases des
  victimes, `:2` pour l'étage s'il y en a) ; retour = `"+e3=<clé>"` où `<clé>`
  est `cle_piece entry` (valeur de pièce de la réserve). Le critère de
  conception : `rejouer!` doit retrouver le coup dans `S.jeu\coups_complets!` en
  comparant ce codage, donc le codage doit être **injectif** sur les coups
  légaux d'une même position (vérifié par test : pour 200 positions
  aléatoires, tous les coups légaux ont des codages distincts).
- Enregistrer dans `jouer_coup` (humain), `tenter_retour` (réintroduction) et
  `appliquer_coup_machine` ; sérialiser `journal=` dans `exporter` (l'import lit
  la ligne par clé) ; `S.coups_joues` reste inchangé.
- `def.orientation = (cfg) -> S.cfg_actuel = cfg; cfg.machine and cfg.joueur == 2`
  (garder l'effet de bord `S.cfg_actuel`). `dessiner` : cases, pièces,
  sélection, destinations, points d'aide passent par
  `Notation.pivoter x, y, COLS, ROWS` quand `ctx.orientation` ; **le texte des
  pièces (valeurs numériques) reste à l'endroit** (jamais de rotation du
  glyphe).
- `noter_dernier!` : « Dernier coup : noirs d1e3 ».

- [ ] **Étape 1 : tests** : codage injectif ; `rejouer!` ∘ `coups!` identité sur
  partie machine contre machine (80 coups, y compris au moins une prise et un
  retour si l'arène en produit ; sinon position construite) ; sauvegarde/rechargement ;
  annulation ; orientation vraie/fausse ; `dessiner` retourné place la pièce
  de la case moteur (1,1) à la case écran (COLS, ROWS) (pixel) ; `tap` retourné :
  clic en haut à gauche = case moteur (COLS, ROWS) via la base.
- [ ] **Étape 2-4 :** rouge, implémenter, `test/run.sh journal_rithmomachia ui_rithmomachia aide_dessin ai_rithmomachia` PASS.
- [ ] **Étape 5 :** commit — « rithmomachie: journal, dernier coup, plateau retourné ».

---

### Tâche 8 : intégration, documentation, émulateur

**Fichiers :** `docs/formats.md` (créer : format brut de chaque jeu,
règles de nommage des cases, exception Othello), mise à jour de l'en-tête de
`AGENTS.md` (contrat `def`) ; aucun code.

- [ ] **Étape 1 :** `test/run.sh` complet : tout PASS (hors `chess` : lancer
  `test/run.sh chess` séparément si l'environnement le permet).
- [ ] **Étape 2 : émulateur** (écran virtuel Xvfb, jamais sur la liseuse
  réelle) : pour chaque jeu, `test/smoke_emulateur.sh <jeu> …` :
  1. nouvelle partie à deux joueurs, jouer 3 coups : la zone d'état affiche
     « Dernier coup : … » et la capture le montre ;
  2. fermer et rouvrir : la partie reprend et la ligne de dernier coup est
     conservée ;
  3. annuler un coup : la ligne revient au coup précédent ;
  4. Dames et rithmomachie en « Un joueur », couleur noirs : plateau retourné,
     le coup de la machine s'affiche avec la bonne notation ; un tap sur une
     pièce visible sélectionne bien cette pièce ;
  5. latrunculorum « Un joueur » noirs : plateau **non** retourné.
  Aucune ligne `Traceback` / `attempt to` dans `emulateur.log`. Joindre les
  chemins des captures au compte rendu.
- [ ] **Étape 3 :** commit — « docs: formats bruts, contrat du journal ».

## Auto-relecture (spec → tâches)
- Journal par jeu : T3–T7. Contrat `def` : T2 (doc) + T3–T7. Dernier coup en
  texte : T2 (affichage) + `noter_dernier!` T3–T7. Orientation Dames /
  rithmomachie / retrait latrunculorum : T2 (rotation), T3, T7, T6.
- Notation fixe quel que soit l'affichage : T1 (`nom`) + tests de rotation
  T3/T7 ; Othello standard : T4.
- Sans code legacy : T3 (migration, `affiche_coups`), toutes tâches (aucune
  lecture d'ancien format).
- Hors Lot 1 (autres plans) : archive, convertisseurs PGN/PDN/f5, analyse.

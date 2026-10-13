# Formats — notation des cases, coups bruts et journal

Ce document décrit ce qui est **stable** dans le plugin : le nommage des
cases, le format brut d'un coup dans le journal de chaque jeu, la
sérialisation de ce journal dans les `.sav`, et le contrat `def` exposé à
`bg_plateau`.

Aucun de ces formats n'a de compatibilité ascendante : une sauvegarde
illisible ou d'un ancien format vaut **partie neuve** (pas de migration,
pas de lecture d'un format précédent).

## 1. Nommage des cases

Le module pur `bg_notation.moon` porte le nommage :

```
Notation.nom x, y, lignes, depuis_haut  -> "e4"
Notation.case nom, colonnes, lignes, depuis_haut -> x, y   (nil si invalide)
Notation.pivoter c, r, colonnes, lignes   -> colonnes + 1 - c, lignes + 1 - r
Notation.joindre liste  -> "a|b|c"     Notation.separer texte -> {"a","b","c"}
```

`x` est la colonne moteur (1 = gauche), `y` la ligne moteur.

- **Règle générale (échecs, dames/checkers, latrunculorum,
  rithmomachie)** : la notation est celle du **camp des blancs**, les
  blancs sont **en bas**. `a1` est donc la case en bas à gauche de la vue
  des blancs. Le nom ne dépend **jamais** de l'orientation d'affichage :
  un plateau retourné (Dames/Checkers quand l'humain joue les noirs,
  rithmomachie quand l'humain joue les blancs)
  garde les mêmes noms, seule la position à l'écran change
  (`Notation.pivoter`, rotation de 180°).
- **Exception Othello** : notation standard, `depuis_haut = true`, donc la
  rangée 1 est **en haut** : `a1` est le coin haut-gauche, et l'ouverture
  noire est `f5`.
- **Rithmomachie** : plateau 8×16, `case_nom x, y` =
  `Notation.nom COLS + 1 - x, y, ROWS, true`, c'est-à-dire la **colonne est
  inversée** (la colonne moteur 1 se nomme `h`) et la rangée vaut `y`.
  `case_nom(COLS, 1)` vaut donc `a1` (coin bas-gauche des Blancs),
  `case_nom(1, 1)` vaut `h1`, `case_nom(1, ROWS)` vaut `h16`.

## 2. Coups bruts du journal

Une entrée de journal est la forme **minimale et injective** permettant de
rejouer le coup. Un coup n'est enregistré qu'à son **achèvement** : une rafle
de Dames compte pour un seul coup, un passage à l'Othello n'écrit rien.

### Échecs — UCI (`board_games_chess.moon`)

`départ` + `arrivée` + promotion éventuelle ; voir `coups_uci`.

```
e2e4
e7e5
a7a8q
```

### Dames / Checkers (`board_games_checkers.moon`)

Les cases visitées par le coup, départ compris, séparées par une espace. Une
rafle de deux prises est **un seul** coup à trois cases.

```
a3 b4        (pas simple)
b4 d6 f8     (rafle de deux prises)
```

### Othello (`board_games_othello.moon`)

La case jouée seule (`depuis_haut`) :

```
f5
d6
c5
```

### Latrunculorum (`board_games_latrunculorum.moon`)

`Logique.codage` : pose = la case ; tour = départ + arrivée (le saut est
déduit de la géométrie) ; retrait = `x` + la case visée (le retrait ne change
pas le trait, mais reste un coup du journal).

```
d4           (pose)
a2a3         (tour)
b1c3         (saut)
xd4          (retrait)
```

### Rithmomachie (`board_games_rithmomachia.moon`)

`codage_coup` : mouvement = départ + arrivée ; avec captures, `x` puis les
cases des victimes séparées par des virgules, `:étage` si la capture porte un
étage ; réintroduction (retour d'une pièce à la réserve) = `+` + case + `=` +
la clé de la pièce de réserve.

```
d1e3               (mouvement)
d1e3xe4,f5         (prise)
d1e3xe4:2,f5       (prise d'un étage précis)
+e3=<clé>          (réintroduction)
```

## 3. Où le journal est sérialisé

Le journal fait partie de l'état : `def.exporter!` / `def.importer!` le
comprennent (l'annulation le raccourcit donc d'elle-même), et le `.sav` le
contient.

| Jeu | Fichier | Ligne portant le journal |
| --- | --- | --- |
| Échecs | `<datadir>/chess.sav` | ligne 2, `coups=e2e4 e7e5 …` (écrite par `bg_echecs.moon` `sauver`) ; l'instantané d'annulation le porte en ligne 4 (`board_games_chess.moon` `exporter`) |
| Othello | `<datadir>/othello.sav` | ligne 2, journal **avec le camp** : `f5:2|d6:1|c5:1` (`bg_othello.moon` `texte_journal`) ; c'est aussi la ligne 2 de `exporter` |
| Dames | `<datadir>/dames.sav` | dernière ligne, entrées séparées par `|` ; la ligne juste avant porte le parcours de rafle en cours |
| Checkers 8×8 | `<datadir>/checkers.sav` | idem Dames |
| Latrunculorum | `<datadir>/latrunculorum_machine.sav` | dernière ligne, `\njournal=` + codages **avec le camp** : `d4:1|a2a3:2` (`board_games_latrunculorum.moon` `exporter` / `separer_instantane`) |
| Rithmomachie | `<datadir>/rithmomachia_partie.sav` | dernière ligne, `\njournal=` + codages (le camp n'y est pas : il est déduit par parité) |

`def.coups!` renvoie en revanche **les noms seuls**, sans le camp.

## 4. Contrat `def` du journal

Voir l'en-tête de `bg_plateau.moon`. Les trois entrées ajoutées par le
journal :

```
def.coups!          -> liste des coups bruts joués depuis le début de la partie
def.rejouer! liste  -> repart de la position initiale et rejoue la liste ;
                       vrai, ou faux au premier coup illégal
def.noter_dernier!  -> texte du dernier coup (« Dernier coup : blancs e2e4 »)
                       ou nil ; la base l'ajoute comme DERNIÈRE ligne d'état
```

La base n'invente aucun coup : seul le moteur sait quand un coup est
achevé. Le camp est celui qui a joué le coup (`camps` en parallèle pour
l'Othello et le latrunculorum, parité du journal ailleurs).

Le plan de référence est
`docs/superpowers/plans/2026-10-13-lot1-journal-dernier-coup-orientation.md`
et la spec `docs/superpowers/specs/2026-10-13-parties-et-analyse-design.md`
(Lot 1).
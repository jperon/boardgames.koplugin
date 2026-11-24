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
- **Exception Go** : goban 9×9, 13×13 ou 19×19, notation **du camp des
  noirs** (les noirs jouent en premier et les noirs sont « en bas »), donc
  rangée 1 **en bas** et colonnes `a`..`t` **sans la lettre `i`**
  (`bg_go.lettre` / `bg_go.nom_case` : la colonne 9 se nomme `j`). Le plateau
  n'est jamais retourné. À l'inverse de l'Othello, un **passage s'écrit**
  (`"pass"`).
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
b1b3         (saut orthogonal par-dessus b2)
xd4          (retrait)
```

### Rithmomachie (`board_games_rithmomachia.moon`)

`codage_coup` : mouvement = départ + arrivée ; avec captures, `x` puis les
cases des victimes séparées par des virgules, `:étage` si la capture porte un
étage ; réintroduction (retour d'une pièce à la réserve) = `+` + case + `=` +
la clé de la pièce de réserve. Quand il y a des **captures avant** (§3.1 de
`docs/regles/rithmomachia-reference.md`), elles s'insèrent juste après le
départ (précédées de `x`) ; le **relais** — case libérée par l'une d'elles, où
la pièce passe avant de poursuivre par un mouvement régulier — est donné après
un `>` ; l'arrivée et les captures après suivent comme ci-dessus. Chaque
victime, avant comme après, peut porter le suffixe `:étage`.

```
d1e3               (mouvement)
d1e3xe4,f5         (prise)
d1e3xe4:2,f5       (prise d'un étage précis)
d1xe5,f7>e5h1xf5   (captures avant en e5,f7, relais e5, arrivée h1, prise après en f5)
+e3=<clé>          (réintroduction)
```

Pyramides et compatibilité des sauvegardes : le `.sav`
(`rithmomachia_partie.sav`) encode les étages **restants** de chaque pyramide
(`1PR1+R4+T9+…` pour le camp B, `2PR16+T25+…` pour le camp N), jamais son camp
d'origine ; le `:N` du journal est un **index** d'étage, pas une valeur. Ni
l'un ni l'autre ne dépend de l'attribution initiale : une sauvegarde écrite avec
l'ancienne attribution (camp B = 190, camp N = 91) se recharge donc à
l'identique et ses coups restent rejouables. Seules les **nouvelles** parties
prennent la disposition corrigée de `rithmomachia.csv` (camp B = 91, camp N =
190).

**Origine des pyramides (aperçu de marge).** L'aperçu décrit toujours
l'origine **de la partie en cours**, et non la disposition courante du CSV :
l'état de la partie porte les étages d'origine des deux pyramides, copiés à la
création et conservés par annulation/rejeu. Le `.sav` les écrit en deux lignes
supplémentaires, `origine1=R1+R4+T9+T16+C25+C36` (camp B) et
`origine2=R16+T25+T36+C49+C64` (camp N), dans le même format d'étages que
l'export du moteur (`R`/`T`/`C` + valeur, joints par `+`) ; les instantanés
d'annulation (`def.exporter` / `def.importer`) et l'archive (`[Origine1]` /
`[Origine2]`, §5) les transportent aussi. Un `.sav` ou une archive ancien, sans
ces lignes, reste lisible : l'origine est alors **déduite** — pour chaque camp,
parmi les deux listes du CSV, on prend celle qui contient tous les étages
restants de sa pyramide (forme **et** valeur, sur le plateau comme en réserve).
Une pyramide entièrement prise n'étant déterminable par aucun étage, on prend
alors la liste de l'autre camp déduite par exclusion ; si les deux camps sont
indéterminables, on retombe sur la disposition courante. L'origine déduite est
réécrite à la prochaine sauvegarde. Ainsi, sur une ancienne partie rechargée,
l'aperçu affiche bien les étages 190 du camp B et 91 du camp N, et marque comme
capturés les étages réellement perdus — même si le CSV entre-temps corrigé dit
l'inverse.

### Go (`board_games_go.moon`)

La case jouée seule, en notation locale (§1), ou la chaîne `pass` pour un
passage (qui **est** un coup du journal : il est joué, écrit, sauvegardé et
annulable). Les coups d'index impair sont **noirs**.

```
e5                (les noirs jouent)
pass              (passage du camp au trait)
j1                (colonne 9 : le « i » n'existe pas chez nous)
```

### Traversal (`board_games_traversal.moon`)

`départ` + `arrivée` (jetons du §8.1 de la spec
`2026-10-20-traversal-design.md`), sans le camp : les actions alternent
strictement, le camp se déduit de la **parité** du journal (comme la
rithmomachie). Une attaque porte un `x` décoratif (une attaque perdante n'est
jamais proposée) ; une sortie vise la **rangée virtuelle** hors plateau
(`y = 0` pour le camp 1, `y = 11` pour le camp 2).

```
e2e4              (déplacement, case d'arrivée vide)
e2xf4             (attaque, case d'arrivée ennemie)
e10e11            (sortie tout droit, camp 1)
e10f11            (sortie en diagonale d'Explorateur, camp 1)
e9e11             (sortie par saut d'Explorateur, camp 1)
e1e0              (sortie, camp 2)
```

## 3. Où le journal est sérialisé

Le journal fait partie de l'état : `def.exporter!` / `def.importer!` le
comprennent (l'annulation le raccourcit donc d'elle-même), et le `.sav` le
contient.

| Jeu | Fichier | Ligne portant le journal |
| --- | --- | --- |
| Échecs | `<datadir>/chess.sav` | ligne 2, `coups=e2e4 e7e5 …` (écrite par `bg_echecs.moon` `sauver`) ; l'instantané d'annulation le porte en ligne 4 (`board_games_chess.moon` `exporter`) |
| Othello | `<datadir>/othello.sav` | ligne 2, journal **avec le camp** : `f5:2|d6:1|c5:1` (`bg_othello.moon` `texte_journal`) ; c'est aussi la ligne 2 de `exporter` |
| Dames | `<datadir>/dames.sav` | dernière ligne, entrées séparées par `|` ; les deux lignes avant portent, dans l'ordre, le parcours de rafle en cours puis les **cases prises** (`x,y` séparées par des espaces, `""` hors rafle) |
| Checkers 8×8 | `<datadir>/checkers.sav` | idem Dames |
| Latrunculorum | `<datadir>/latrunculorum_machine.sav` | dernière ligne, `\njournal=` + codages **avec le camp** : `d4:1|a2a3:2` (`board_games_latrunculorum.moon` `exporter` / `separer_instantane`) |
| Rithmomachie | `<datadir>/rithmomachia_partie.sav` | dernière ligne, `\njournal=` + codages (le camp n'y est pas : il est déduit par parité) ; l'origine des pyramides est portée par les lignes `origine1=` / `origine2=` (§2, absentes des anciens `.sav`) |
| Traversal | `<datadir>/traversal.sav` | ligne 2, journal (jetons du §2) joint par `|` ; ligne 1 = en-tête « joueur mode graine », puis les **10 lignes de hauteurs** en base 17 (`0-9` puis `a-g`, rangée moteur `y = 1` en premier, sans séparateur) |

`def.coups!` renvoie en revanche **les noms seuls**, sans le camp.

### Chess 960 — fichiers et formats propres

Le Chess 960 (`Plateau\new chess960: true`) n'utilise **aucun** fichier des
échecs classiques : une partie 960 ne doit jamais écraser une partie classique
en cours (`board_games_chess.moon`, `def_pour` / `def.fichier_partie`).

| Fichier | Contenu |
| --- | --- |
| `<datadir>/chess960.sav` | 3 lignes de tête puis le plateau (informatif, 8 lignes) : `v960 <numéro> <chaîne>` (numéro 0..959, `-1` si inconnu ; chaîne = rangée 1, p. ex. `RKBBNNQR`), le camp au trait, `coups=<journal UCI>`. La **reprise** ne relit pas le plateau : elle remet la position de départ de la chaîne puis rejoue le journal UCI, ce qui reconstruit exactement les droits de roque 960 (mémorisés par colonne d'origine de la tour). Fichier absent ou coup refusé = nouvelle position 960, jamais une partie classique |
| `<datadir>/chess960_machine.sav` | config de l'adversaire, format `dump` identique à `chess_machine.sav` |
| `<datadir>/chess_chrono960_1.sav`, `chess_chrono960_2.sav` | chronomètres (format inchangé, préfixe `960_` du nom de `Chrono`) |

L'instantané d'annulation (`def.exporter`) garde sa classe `v1` en partie
classique ; en 960, sa **première** ligne devient
`v960|<chaîne>|<numéro>|<droits blancs>|<droits noirs>` où les droits sont les
colonnes d'origine des tours (p. ex. `1,8`, vide s'il n'y en a aucune) — sans
quoi un roque annulé ne rendrait pas ses droits. `def.config_archive!`
transporte `{chess960: true, chaine: <chaîne>, numero: <n>}` : c'est ce que
`def.rejouer liste, config` utilise pour repartir de la bonne position, et ce
que `def.convertir_export "pgn"` passe à `bg_pgn` (en-têtes `[Variant
"Chess960"]`, `[SetUp "1"]`, `[FEN]`). Les réglages, eux, restent ceux de la
clé `chess` : passer d'un mode à l'autre ne perd aucune préférence.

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

### Difficulté : l'échelle du niveau

Le niveau de difficulté d'un jeu est normalisé par une **échelle**
`{min, max, pas, defaut, libelle}`, fournie par le jeu au travers de
`def.echelle_niveau` (crochet de `bg_plateau.moon` ; normalisation dans
`bg_ouverture.Ouverture.niveau_propre` / `niveau_borne`) :

- **échelle par défaut, tous les jeux sauf les échecs** : `min: 1, max: 10,
  pas: 1, defaut: 5, libelle: "niveau"` → libellé « Niveau : 5 » ;
- **échecs** : le niveau est l'**Elo du moteur**,
  `{min: 1350, max: 2850, pas: 50, defaut: 1800, libelle: "Elo"}`
  (`Ouverture.echelle_elo`) → libellé « Elo : 1800 », en-tête d'archive
  « Machine (Elo 1800) ». Il est traduit pour Stockfish 11 par `bg_uci.moon`
  `niveau` : `setoption name UCI_LimitStrength value true` puis
  `setoption name UCI_Elo value <Elo>` (jamais de `Skill Level` dans ce mode,
  et `movetime` linéaire de 100 ms à 1350 Elo à 1000 ms à 2850). Il n'y a pas
  de cran « Maximum ».

Aucune compatibilité ascendante d'échelle : une valeur mémorisée **hors** de
l'échelle du jeu (un « 5 » aux échecs, dans les réglages comme dans
`<datadir>/chess_machine.sav`) retombe sur le **défaut de l'échelle du jeu**
(1800), et une valeur intermédiaire (1823) est arrondie au pas (1800). Le
fichier des réglages (`bg_reglages_<jeu>.lua` de `bg_ouverture.moon`) et
`<datadir>/chess_machine.sav` gardent leur format.

Le plan de référence est
`docs/superpowers/plans/2026-10-13-lot1-journal-dernier-coup-orientation.md`
et la spec `docs/superpowers/specs/2026-10-13-parties-et-analyse-design.md`
(Lot 1).

## 5. Archive — format `.bgp`

Une partie archivée est une table `bg_partie` sérialisée par `Partie.serialiser`
dans `bg_partie.moon` : des en-têtes `[Cle "valeur"]` (chaque champ sur sa
ligne), puis une ligne `Coups a|b|c` (séparateur `Notation.joindre`). Les
en-têtes reconnus sont `[Jeu "…"]`, `[Date "AAAAMMJJ-HHMMSS"]`, `[Blancs]`,
`[Noirs]`, `[Resultat]`, `[Machine]`, `[Joueur]`, `[Niveau]`, `[Taille]`,
`[Komi]`, `[Terrain]`, `[Graine]`, `[Relief]`, `[Origine1]`, `[Origine2]` ;
les autres en-têtes sont ignorés à la lecture. Un fichier sans en-tête
`[Jeu]` est refusé. Les valeurs de configuration (Machine, Joueur,
Niveau, Taille, Komi) sont optionnelles : présentes seulement si `config` les
définit. `[Taille]` (taille du plateau, pour le **Go** : 9, 13 ou 19) est
absente des archives antérieures et des jeux à taille fixe ; sa lecture se fait
par `tonumber`, une valeur illisible reste donc `nil`. `[Komi]` (komi de la
**partie** de Go, p. ex. `6.5`) suit le même schéma : absent des archives
antérieures, écrit seulement s'il existe, relu par `tonumber`. Le komi importé
d'un SGF est donc conservé dans l'archive et réutilisé au rejeu, sans recours
au réglage courant (qui ne fixe que le komi des parties neuves).

`[Terrain]`, `[Graine]` et `[Relief]` sont les **en-têtes de config propres à un
jeu** (ils n'existent que pour les jeux qui les publient, via
`def.config_archive`) : `[Terrain]` est le mode de terrain, `[Graine]` la graine
du générateur, `[Relief]` les 100 caractères de hauteur en clair (base 17, pour
le **Traversal**). Comme `[Taille]`, ils sont écrits **seulement s'ils
existent** et **ignorés à la lecture s'ils sont absents** : une archive sans
eux est donc byte pour byte identique à ce qu'elle était avant. `[Relief]` est
toujours relu comme une **chaîne** (ses 100 caractères en base 17 peuvent
avoir l'apparence d'un nombre) ; `[Terrain]` et `[Graine]` sont relus comme des
nombres quand ils le sont, comme des textes sinon. Seul le **Traversal** les
publie aujourd'hui (`board_games_traversal.moon` `config_archive` renvoie
`{terrain, graine, relief}`) ; au rejeu d'une partie archivée, `relief` est le
champ **autoritaire** (la carte est recalée dessus), `terrain` et `graine` ne
servant qu'à l'affichage et à la régénération quand `relief` manque.

`[Origine1]` et `[Origine2]` sont les **en-têtes de config propres à la
Rithmomachie** (`def.config_archive` renvoie `{origine1, origine2}`) : les étages
d'origine des pyramides des camps B et N, au même format que les lignes
`origine1=` / `origine2=` du `.sav` (§2). Comme les en-têtes du Traversal, ils
sont écrits **seulement s'ils existent** et ignorés s'ils sont absents : une
archive ancienne reste inchangée. Au rejeu (`def.rejouer liste, config`), ils
restaurent l'origine de la partie, donc l'aperçu de marge ; sans eux, l'origine
déjà connue de la partie en cours est préservée (et, à défaut, c'est la
disposition courante du CSV qui sert d'origine).

```
[Jeu "chess"]
[Date "20261013-145201"]
[Blancs "Humain"]
[Noirs "Machine"]
[Resultat "1-0"]
[Niveau "5"]
Coups e2e4 e7e5 g1f3 b8c6
```

**Dossier** : `<datadir>/bg_parties/<jeu>/` (`Archive.dossier` dans
`bg_archive.moon`, où `<datadir>` vient de KOReader `DataStorage`). **Nom de
fichier** : `AAAAMMJJ-HHMMSS.bgp` (`Archive.nom_fichier`) ; le suffixe `-2`,
`-3`… est ajouté en cas de collision (deux parties archivées dans la même
seconde). La liste des archives (du plus récent au plus ancien) est fournie par
`Archive.lister`, qui trie par horodatage puis rang.

**Archivage automatique** : `bg_plateau.moon` `_archiver_si_finie` (appelé par
`redessiner` à chaque affichage) archive la partie en cours une seule fois,
dès que `def.est_finie!` devient vrai. L'archivage manuel (bouton « Archiver la
partie en cours ») passe par `bg_parties_ui.moon` `archiver`, qui appelle
`Archive.sauver`.

## 6. Formats d'échange

Les conversions passent par le contrat du `def` de chaque jeu :
`def.formats_echange!` (liste `{{id, extension, libelle}}`),
`def.convertir_export format, partie` (→ texte) et
`def.convertir_import format, texte` (→ table `bg_partie`). Les modules purs
`bg_pgn`, `bg_pdn` et `bg_f5` rejouent la partie sur une instance neuve du
moteur : la partie en cours n'est jamais modifiée.

**PGN (échecs)** — `bg_pgn.moon` : notation SAN complète (pièce,
désambiguïsation minimale, prise, promotion `=Q`, roque `O-O`/`O-O-O`,
suffixes `+` et `#`). Export depuis `board_games_chess.moon`. Exemple réel
extrait de `test/test_pgn.moon` :

```
[Event "Partie"]
[White "Humain"]
[Black "Machine"]
[Result "1-0"]

1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf7# 1-0
```

**PDN (Dames 10×10 et Checkers 8×8)** — `bg_pdn.moon` : numérotation des
cases sombres (`x + y` impair, `y = 1` en haut), `n = (y - 1) * (taille/2) +
ceil(x/2)`. Les blancs portent les numéros 31–50 (10×10) ou 21–32 (8×8). Le
`GameType` vaut `"20"` pour les dames 10×10, `"21"` pour les checkers 8×8.
Un coup s'écrit `32-28` (déplacement) ou `23x32` (prise, chaîne complète des
cases). Import accepte la forme abrégée (`20x38`). Module pur
(`bg_pdn`), le format `def` vit dans `board_games_checkers.moon`. Exemple réel
extrait de `test/test_pdn.moon` :

```
[Event "Dames 10×10"]
[White "Humain"]
[Black "Machine"]
[Result "*"]
[GameType "20"]

1. 32-28 18-23 2. 34-30 23x32 3. 37x28 12-18
```

**Suite `f5d6…` (Othello)** — `bg_f5.moon` : concaténation sans séparateur
des noms de cases (`Notation.nom` avec `depuis_haut = true`). L'import ignore
les espaces/retours à la ligne et la casse, refuse les noms hors plateau (`z9`,
`a9`, `i1`). La légalité n'est pas vérifiée par `bg_f5` : c'est le `def` qui
rejoue avant d'accepter. Exemple réel extrait de `test/test_f5.moon` :

```
f5d6c5
```

**SGF (Go)** — `bg_sgf.moon`, format `def` dans `board_games_go.moon`
(`{id: "sgf", extension: "sgf", libelle: "SGF"}`). Format FF[4] :

```
(;GM[1]FF[4]CA[UTF-8]SZ[9]KM[7.5]RU[Chinese]PB[Humain]PW[Machine];B[ee];W[fe];B[])
```

- **Coordonnées** — deux lettres minuscules, sans séparation. Notre colonne `x`
  (colonnes sans `i`) vaut l'index SGF de rang `x`, écrit en lettres
  **contiguës** : notre `j` (colonne 9) s'écrit donc `i` en SGF. Nos rangées
  sont inversées : la rangée SGF vaut `taille + 1 - rang`, la rangée `a` est
  **en haut** (FF[4), chez nous la rangée 1 est **en bas**. Le coup `B[ee]`
  d'un 9×9 est donc notre `e5`.
- **Passages** — `B[]` / `W[]`, valeur vide (FF[4]). On tolère aussi `tt`
  comme passe (cf. `Sgf.depuis_sgf`), comme le veut FF[3].
- **Taille** — `SZ[9]`, `SZ[13]`, `SZ[19]` : ce sont les seules tailles
  acceptées à l'import ; `SZ` absent vaut 19 (comme le suppose le standard).
  Export : `config.taille` de la partie si elle en a une (partie importée),
  sinon la taille réellement jouée.
- **Komi** — `KM[6.5]` : le komi **de la partie**. À l'import il est lu dans
  `config.komi` de la partie rendue, conservé dans l'archive (`[Komi]`) et
  dans `go.sav`, utilisé pour le décompte, et réécrit tel quel à l'export.
  Le réglage « Komi » (0 / 5,5 / 6,5 / 7,5 ; défaut 7,5, constante `KOMI`
  de `board_games_go.moon`, lue par `komi_courant`) ne fixe que le komi des
  **parties neuves** : le modifier en cours de partie ne change ni l'export,
  ni le résultat. Une partie sans komi (SGF sans `KM`, ancienne sauvegarde)
  prend le réglage courant.
- **Résultat** — `RE[B+]` (les noirs gagnent), `RE[W+]` (les blancs) — le
  suffixe est la méthode (`B+R`, `W+Resign`, `W+3.5`, `B+T`…) et seul le
  préfixe compte à l'import —, `RE[0]` / `Draw` / `Jigo` (nulle), `RE[?]` /
  `Void` / absent (inconnu, `"*"`). Les joueurs viennent des en-têtes de
  l'archive : `PB` = `partie.noirs` (camp 1), `PW` = `partie.blancs`
  (camp 2) — les en-têtes étant indexés par le nom **affiché** du camp, ce
  sont bien les noirs et les blancs réels.
- **Tolérances à l'import** — espaces et retours à la ligne entre nœuds,
  casse indifférente sur les coordonnées, propriétés inconnues et
  commentaires `C[…]` ignorés (échappements compris), **variations
  `( … )` ignorées en entier** (seule la ligne principale est suivie).
  **Refus** : `GM` ≠ 1, `SZ` hors {9, 13, 19}, position initiale (`AB`, `AW`,
  `AE`) ou `HA` > 1 (handicap non pris en charge), coordonnée hors goban.
  `bg_sgf` ne vérifie pas la **légalité** des coups : c'est
  `def.convertir_import` qui rejoue la suite sur une copie de la partie (la
  partie en cours est restaurée intégralement, succès comme échec) et refuse
  un coup illégal. Deux coups de la même couleur d'affilée sont donc acceptés
  tels quels, le rejeu ne jouant qu'au trait du camp.

**Latrunculorum et Rithmomachie** : aucun format d'échange standard connu,
aucune conversion connue.

Les fichiers d'échange sont écrits dans `<datadir>/bg_export/`
(`Parties.dossier_export` dans `bg_parties_ui.moon`), nommés
`<jeu>-<horodatage>.<ext>` (`Parties.nom_export`).

## 7. Évaluation et classes de coups

Chaque position `k` de la partie est évaluée par un évaluateur respectant le
contrat de `bg_analyse.moon` : `wp` (probabilité de gain du joueur au trait,
`[0,1]`), `meilleur` (meilleur coup brut, nil si terminal), `second_wp`
(wp du second meilleur coup, nil s'il n'existe pas).

**Conversion score → wp** — `Analyse.wp_depuis_cp` / `Analyse.wp_depuis_score`
dans `bg_analyse.moon` :

- `wp_depuis_cp(cp) = 1 / (1 + exp(-0.00368208 * cp))` — formule Lichess, pour
  Stockfish UCI aux échecs (`bg_eval_uci.moon`).
- `wp_depuis_score(score, K) = 1 / (1 + exp(-score / K))` — logistique, pour
  le moteur de recherche (`bg_eval_search.moon` + `bg_search.moon`). L'échelle
  `K` (`def.echelle_analyse`, calibrée) vaut : Dames 10×10 = 12, Checkers 8×8 =
  110, Othello = 31, Latrunculorum = 9, Rithmomachie = 267, **Go = 6,5**.
  Aux échecs, l'échelle n'est pas utilisée : Stockfish fournit `cp` ou `mate`
  directement.

**Choix de l'évaluateur** (`AnalyseUi.creer_evaluateur`) : `opts.evaluateur`
injecté, sinon le crochet **du jeu** `def.evaluateur_analyse (opts) ->
evaluateur` (fonction simple), sinon Stockfish aux échecs, sinon
`bg_eval_search` partout ailleurs. Le Go fournit ce crochet : son juge est le
MCTS `ai_go`, qui ne parle pas le contrat de jeu de `bg_search` (une position
`AiGo` n'a ni `fin!`, ni `jouer`, ni `evaluer!`, ni `hachage!`).

**Déport dans un processus fils** (`bg_eval_fork.moon`) : l'évaluateur choisi
n'est PAS conduit dans le processus de l'interface. `creer_evaluateur` rend un
évaluateur DÉPORTÉ qui, pour CHAQUE position, `fork` un processus fils : le
fils construit l'évaluateur réel (`AnalyseUi.fabrique_directe` — crochet du
jeu, Stockfish, `bg_eval_search`) plus un ordonnanceur local qui fait avancer
ses tranches, puis écrit son résultat (`{meilleur, wp, second_wp, terminale}`)
dans un tube ; le père ne fait que sonder ce tube (`poll` non bloquant,
replanifié dans l'UIManager) et rendre le résultat par le rappel. Cela vaut
pour les deux analyses : le **Fond** d'arrière-plan pendant une partie comme
la **session** d'analyse d'une ancienne partie (`AnalyseUi.lancer`). Le rejeu
de la partie, la classification, le cache, la courbe et le dialogue de
progression restent dans le père.

- La position (`demande.position`) n'est jamais sérialisée : le `fork` en donne
  une copie privée au fils (copie sur écriture), qui peut la faire évoluer
  sans rien changer à la partie en cours.
- `annuler!` (bouton « Annuler » du dialogue de progression, annulation d'un
  coup, fermeture du plateau) tue le fils (SIGKILL sur son groupe de
  processus) et le récolte : aucun calcul orphelin, aucun zombie.
- Replis, dans l'ordre : `ffi/util.runInSubProcess` de KOReader (crochets
  d'avant/après fork du backend SDL), puis un `fork` FFI direct, puis
  l'évaluation EN MÉMOIRE par tranches (comportement d'avant ce module) si la
  plateforme ne peut pas forker. `opts.deporte: false` force ce dernier mode
  (tests, diagnostic) ; `opts.limite_ms` borne le calcul d'une position dans le
  fils (5 min par défaut).
- Un démarrage refusé par l'évaluateur (`nil` + message) est un ÉCHEC de la
  position : `Fond.lancer` ne doit jamais armer `en_cours` dans ce cas, sinon
  plus aucune position ne serait évaluée.

**Go** (`bg_eval_go.moon`) : le score est la **marge de points chinois** du
joueur au trait après le meilleur coup (`Moteur.classement`, komi compris,
comme `ai_go.score_surface`) — donc la même unité que `K = 6,5`, mesurée par
`test/echelle_go.moon`. `meilleur` est le coup le plus visité à la racine,
rendu par `def.coup_vers_brut` ("pass" pour le coup 0). Fin de partie (les
deux camps ont passé et plus aucun coup de pierre n'est légal) : aucun moteur,
`meilleur` nil, `wp` = logistique de la marge du plateau. Budget BORNÉ par
position, conduit par tranches DANS LE PROCESSUS FILS (`EvalGo.BUDGETS` :
300 ms en 9×9, 500 ms en 13×13, 800 ms en 19×19, soit ~1 700 simulations en
9×9 — mesuré : ~0,17 ms par itération), donc 60 coups s'analysent en une
vingtaine de secondes.

**Perte** — `Analyse.classer` (`bg_analyse.moon` ligne 109) :

```
perte_k = max(0, wp_k + wp_{k+1} - 1)
```

où `wp_k` est la probabilité de gain du joueur au trait dans la position
avant son coup, `wp_{k+1}` celle de son adversaire dans la position d'après.
Un coup qui donne mat a une perte nulle (`wp_{k+1} = 0`).

**Seuils** (`Analyse.SEUILS`, `bg_analyse.moon`) :

| Clé | Valeur |
| --- | --- |
| excellent | 0.02 |
| bon | 0.05 |
| imprecision | 0.10 |
| erreur | 0.20 |
| grand_ecart | 0.15 |

**Classes** (`Analyse.CLASSES`, 9 classes) et règles (`Analyse.classer`,
`bg_analyse.moon`) :

1. **brillant** — sacrifice net : le matériel du joueur baisse d'au moins 2 points entre
   la position `k` et `k+2` (deux demi-coups plus tard), `wp_avant < 0.90`, et
   `1 - wp_apres ≥ 0.45` (position non perdante). Nécessite `def.materiel`.
2. **grand_coup** — le meilleur coup, avec un écart (`wp_avant - second_wp`)
   ≥ 0.15 par rapport au second.
3. **meilleur** — le meilleur coup, sans grand écart.
4. **excellent** — perte < 0.02.
5. **bon** — 0.02 ≤ perte < 0.05.
6. **imprécision** — 0.05 ≤ perte < 0.10.
7. **erreur** — 0.10 ≤ perte < 0.20.
8. **gaffe** — perte ≥ 0.20.
9. **occasion manquée** — le coup précédent de l'adversaire était une erreur ou
   gaffe (classe de base), et ce coup est une imprécision/erreur/gaffe avec
   `wp_avant ≥ 0.75` et `perte ≥ 0.10`.

Les coups critiques (écran « Critiques ») sont les classes `Analyse.CRITIQUES` :
brillant, grand_coup, occasion_manquee, erreur, gaffe.

**Profondeur d'analyse** (`bg_analyse_ui.moon` ligne 158) : 4 demi-coups par
défaut (`def.profondeur_analyse or 4`). La rithmomachie impose
`profondeur_analyse: 2`. Aux échecs, Stockfish 11, profondeur 16 (PROFONDEUR_DEFAUT
= 16 dans `bg_eval_uci.moon`) ou, si `opts.temps` est fourni, `go movetime` en
millisecondes.

## 8. Cache d'analyse

Le résultat d'analyse est mis en cache pour éviter de le recalculer. Deux
fichiers sont écrits à côté de l'archive analysée (`bg_analyse_ui.moon`) :

- `<archive>.analyse` — résultat sérialisé par `Analyse.serialiser` dans
  `bg_analyse.moon` : ligne 1 = `bg-analyse 1`, ligne `domination v|v|…` (valeurs
  à 4 décimales, séparées par `|`), ligne(s) `coup k|classe|perte|wp_avant|
  wp_apres|coup|meilleur` (7 champs, champs `coup` et `meilleur` vides si nil).
- `<archive>.analyse.sig` — signature `bg-analyse-sig 1 <nb_coups> <hash>`
  (en-tête fixe, nombre de coups, puis un hash 31-itératif modulo 2 147 483 647
  de la liste des coups joints par `|`).

Pour une **partie en cours** (sans archive), le cache est
`<datadir>/bg_parties/<jeu>/en_cours.analyse` +
`en_cours.analyse.sig` (`AnalyseUi.chemin_cache` dans `bg_analyse_ui.moon`).

Le cache n'est relu que si **les deux fichiers** (`.analyse` et `.analyse.sig`)
sont présents et lisibles, **et** que la signature correspond exactement à la
liste des coups. Un journal modifié, un cache tronqué ou dans un autre format
invalide la reprise : l'analyse est refaite. `Analyse.parser` rend `nil` (cache
absent) pour tout fichier illisible, jamais une erreur fatale.
## 9. Nulles automatiques (échecs)

Trois règles terminent la partie sur un résultat `1/2-1/2`, dans cet ordre de priorité après le mat et le pat : **matériel insuffisant** (roi seul, roi + fou ou cavalier contre roi, fous de même couleur de case), **triple répétition** (même placement, même trait, mêmes droits de roque, même case de prise en passant), **règle des 50 coups** (100 demi-coups sans prise ni coup de pion).

Rien n'est stocké en plus du journal UCI : `bg_nulles_historique` le rejoue sur un moteur de travail isolé, de façon incrémentale (un journal qui prolonge le précédent n'applique que les nouveaux coups ; sinon on repart de zéro), et alimente le suivi pur de `bg_nulles`. Le statut affiche en première ligne « Nulle : matériel insuffisant. », « Nulle : triple répétition de la position. » ou « Nulle : règle des 50 coups. » ; `est_finie` est vrai, la machine ne joue plus, les chronomètres s'arrêtent. Rien n'est détecté avec les vérifications désactivées. Écart avec la FIDE : la case de prise en passant compte dès un double pas de pion, même si aucun pion adverse ne peut prendre.

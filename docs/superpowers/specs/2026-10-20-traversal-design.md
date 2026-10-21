# Traversal dans boardgames.koplugin — conception

Date : 2026-10-20. Statut : **définitif** — règles tranchées par le moteur de
référence officiel (2026-10-20) ; une seule décision d'auteur (D5, déduite du
jeu en ligne). Aucun point ouvert hors réglage visuel (D12) et poids de
l'évaluation de l'IA (§9), qui se règlent par mesure.

## But

Ajouter *Traversal* (jeu de stratégie 3D à deux joueurs, 10×10 cases de
hauteurs variables) au plugin, en MoonScript, en réutilisant la base commune
(`bg_plateau`, `bg_disposition`, `bg_notation`, `bg_regles`, `bg_partie`,
`bg_archive`, `bg_search`, `adversaire`), avec la même parité de fonctions que
les autres jeux : règles consultables, aide « coups possibles », deux joueurs
ou seul contre la machine, annulation, sauvegarde, journal, archive, et
éventuellement analyse.

Le point dur n'est pas la mécanique — elle est remarquablement propre — mais
**la représentation de l'altitude sur un écran e-ink en 2D**. Les ambiguïtés
du texte des règles sont levées par le moteur de référence officiel (§11).

## Sources

- Texte des règles : <https://www.traversalgame.com/rules> (application
  monopage ; le texte anglais est dans le module
  <https://www.traversalgame.com/assets/rules-BlAmtSDC.js>, relevé le
  2026-10-20).
- **Moteur de référence** : <https://www.traversalgame.com/assets/localGameEngine-BFjBcWGd.js>
  — moteur du mode « partie locale » du site (relevé le 2026-10-20). Règle de
  priorité : **le moteur fait foi** quand le texte est ambigu ou le contredit
  (cas de l'attaque, §1).
- Liste des 16 modes de terrain :
  <https://www.traversalgame.com/assets/index-Bw5FEmi7.js>.
- API du générateur : `POST https://api.traversalgame.com/api/boards/generate`
  avec `{"terrain": "<mode>"}` →
  `{board, rows, columns, terrain, terrain_selected}` ; 48 cartes échantillonnées
  le 2026-10-20 (3 par mode).
- Jeu en ligne (serveur, code non public) : la liste complète des raisons de
  fin affichées par le site est `natural`, `resign`, `timeout`, `abandoned`,
  `draw_accepted`, `threefold_repetition`, `move_limit`, `move_limit_score`,
  `move_limit_advancement`, `no_show`, `insufficient_moves`, `inactive` (même
  module `index-*.js`) ; elle est cohérente avec le moteur local, et ne
  contient **ni passe, ni fin par blocage**.
- Note : les noms de fichiers contiennent un hachage de déploiement et changeront ;
  rechercher `localGameEngine` dans la page d'accueil.
- Règles internes du dépôt : `AGENTS.md`, `docs/formats.md`,
  `MOONSCRIPT.md`, en-tête de `bg_plateau.moon` (API du `def`).
- Précédents à imiter : `board_games_othello.moon` (contrat `def` minimal),
  `board_games_rithmomachia.moon` (sélection en deux taps, sprites,
  `RenderText`), `board_games_go.moon` (géométrie variable, `reglages_extra`,
  `boutons_extra`, `controleur`), `bg_disposition.moon` (calcul de `u`).

## Contraintes

- **MoonScript uniquement** : `.moon` source, `.lua` généré par `moonc` ;
  jamais de `local`, `end`, `then`, `function`, `:` d'appel de méthode.
- **Ne pas modifier la base** si un crochet du `def` existe. Les deux seules
  modifications partagées envisagées sont listées en §10.3 (prérequis du
  lot 0, adoptées) et doivent rester **strictement additives**.
- Les fonctions du `def` sont appelées en **fonction simple** par la base :
  jamais de flèche épaisse `=>` dans le `def`, jamais d'appel `\`.
- Tests : `bash test/run.sh <suites>` (MoonScript compilé puis LuaJIT), avec
  `test/faux_koreader.moon` (doubles KOReader, faux Blitbuffer) et
  `test/helpers.moon`. Ne pas lancer `test_arene` pendant le développement.
- Rendu non bloquant : la liseuse vise ~1 s de rafraîchissement maximum.

## 1. Ce que les règles imposent (résumé de référence)

**Plateau** : grille 10×10 ; chaque case a une hauteur entière ; deux cases
**orthogonalement** adjacentes diffèrent d'au plus 2 (aucune falaise
infranchissable) ; en diagonale l'écart observé va jusqu'à 4. Hauteurs
officielles observées : le minimum est toujours 0 ; le maximum atteint 16
(cartes fixes Everest / Mariana), et va de 2 à 11 pour les modes aléatoires.

**Pièces** : 6 par joueur, 2 de chaque type. Mouvement + force = 6.

| Type | Forme | Mouvement | Force | Spécial |
| --- | --- | --- | --- | --- |
| Explorateur | cône à base pentagonale | 5 | 1 | Au lieu du déplacement normal : 1 pas **diagonal** ou saut orthogonal de **2** cases, en ignorant la hauteur. |
| Avant-garde | coin losangique | 4 | 2 | +1 en attaque si le coût **minimal** du trajet jusqu'à la case cible (entrée dans la cible comprise) vaut exactement 4. |
| Sentinelle | prisme triangulaire | 3 | 3 | Si la Sentinelle est la **toute première** pièce (des deux camps) à sortir, son camp gagne immédiatement. |

**Coups spéciaux de l'Explorateur** : au lieu du déplacement normal, depuis la
case qu'il occupe **en début de tour**, l'Explorateur peut faire 1 pas
diagonal **ou** un saut orthogonal de 2 cases, en ignorant la hauteur. Le saut
exige que la case intermédiaire soit **sur le plateau et vide** (on ne saute
pas par-dessus une pièce). Arrivée sur une case vide → déplacement ; arrivée
sur une case ennemie → **attaque** (calcul de combat normal) ; arrivée sur une
case amie → impossible. Ces coups spéciaux ne sont proposés que pour des
cases non déjà atteignables par le déplacement normal (pas de doublon). Ils
peuvent aussi faire **sortir** la pièce : diagonale ou saut dirigés vers le
bord de sortie et aboutissant hors du plateau → sortie par la colonne
d'arrivée (diagonale depuis la rangée de sortie : colonne ±1 ; saut :
seulement depuis l'avant-dernière rangée, la case de la rangée de sortie
devant être vide).

**Disposition de départ** : colonnes moteur `x = 3..8` (la légende officielle
« colonnes 2-7 » compte à partir de 0), ordre **S V E E V S** (Sentinelles aux
extrémités, Explorateurs au centre), mêmes colonnes pour les deux camps. Le
camp 1 (bas) joue en premier.

**Déplacement** : orthogonal, on peut changer de direction ; coût d'un pas =
`|Δhauteur| + 1` (plat = 1, monter de 2 = 3, descendre de 2 = 3) ; on ne
traverse aucune pièce (amie ou ennemie) ; la case de départ n'est jamais une
destination ; une action par tour ; **pas de passe** (le passage de tour n'existe
pas).

**Combat** (moteur ; le texte « adjacent » est trompeur) : attaquer = entrer
sur la case ennemie par un chemin orthogonal de cases vides dont le coût total
(entrée dans la cible comprise) est ≤ le mouvement ; **aucune adjacence n'est
requise en début de tour**. Force attaquante = force de base + modificateur de
hauteur (hauteur de la case de **départ du tour** comparée à celle de la **case
cible** : plus haute +1, plus basse −1, égale 0 — pas la hauteur du dernier
pas) + somme des forces de base des autres pièces amies orthogonalement
adjacentes à la case cible (l'attaquant lui-même est exclu) + 1 Avant-garde le
cas échéant. Force défense = force de base + 1 par pièce amie orthogonalement
adjacente au défenseur. L'attaque est légale ssi attaque ≥ défense ; le
défenseur est retiré, l'attaquant occupe la case ; une attaque perdante n'est
jamais proposée ; l'attaque termine le tour (pas de sortie le même tour).

**Sortie et score** : une pièce sur la rangée de sortie à qui il reste ≥ 1
point de mouvement (y compris si elle y commence son tour) peut sortir ;
l'arrivée et la sortie **dans le même tour** sont permises (condition
`coût(chemin) ≤ mouvement − 1`). Une pièce peut donc sortir par plusieurs
colonnes (chaque case de la rangée de sortie atteignable avec ≥ 1 point
restant, plus les sorties spéciales de l'Explorateur). Score = force de la
pièce sortie.

**Fin de partie**, évaluée après chaque action, dans cet ordre :

1. **Sentinelle** sortie en premier → victoire immédiate (raison `sentinelle`).
2. **Deux pièces sorties** au total (tous camps) → plus haut score, égalité =
   nulle (raison `deux_pieces`).
3. **Élimination** (règle absente du texte, présente dans le moteur) : si un
   camp n'a plus aucune pièce sur le plateau (prises ou sorties), la partie
   s'arrête ; chaque camp ajoute à son score la force de sa plus forte pièce
   restante sur le plateau (0 s'il n'en a pas) ; plus haut score gagne, égalité
   = nulle (raison `elimination`).
4. Le compteur d'actions (plis) augmente ; à **200 plis** : départage — score ;
   sinon, pour chaque camp, sa pièce la plus proche de la sortie (rangées
   restant à franchir, 0 sur la rangée de sortie), à distance égale la plus
   forte d'entre elles ; le camp dont la pièce est la plus proche gagne, à
   distance égale la plus forte ; sinon nulle (raison `limite`).
5. **Répétition** (absente du texte, présente dans le moteur) : clé de
   position = trait + pièces sur le plateau (camp, type, case, triées) + pièces
   sorties. Après chaque action, pour f pair de 2 à ⌊n/3⌋ (n = longueur de
   l'historique), si les trois derniers blocs de f positions sont identiques →
   nulle (raison `repetition`).
6. **Blocage** (décision d'auteur, D5) : si le camp désormais au trait n'a
   **aucun coup légal**, il **perd** (raison `blocage`).

**Terrain** : 16 modes officiels (random, mountains, valleys, highlands,
woodlands, desert, dunes, jungle, meadows, canyons, rivers, ridges, petrified,
everest, mariana, hell) ; « random » tire un des modes concrets. Hell = plateau
entièrement plat (0) ; Everest `h = 2·(min(r, 9−r) + min(c, 9−c))` (r, c de 0
à 9), maximum 16 ; Mariana = 16 − Everest. L'équité officielle n'est **pas**
obtenue par symétrie : aucune des 39 cartes aléatoires échantillonnées n'est
symétrique. Elle porte, d'après la mesure de l'échantillon, sur le **coût de
traversée** : la somme des coûts minimaux de sortie des 6 cases de départ
diffère d'au plus 7 % entre les deux camps, et le meilleur coût de sortie d'une
Sentinelle d'au plus 2 ; la hauteur moyenne des cases de départ, elle, n'est
pas égalisée (écarts jusqu'à 2 observés).

## 2. Modèle de données (conventions exactes)

Coordonnées **moteur** comme partout dans le dépôt : `x` 1..10 de gauche à
droite, `y` 1..10 **de haut en bas à l'écran** ; la case `(x, y)` est dessinée
en `((x-1)·u, (y-1)·u, u, u)`. La notation (`Notation.nom x, y, 10, false`) met
les blancs en bas : `y = 10` ↔ rangée 1, `y = 1` ↔ rangée 10.

- **Camp 1** (affiché « blancs », écran **bas**) : départ rangée moteur `y = 10`,
  colonnes moteur `x = 3..8`, sortie par `y = 1`.
- **Camp 2** (affiché « noirs », écran **haut**) : départ `y = 1`, colonnes
  moteur `x = 3..8`, sortie par `y = 10`.

Disposition de départ (symétrique) : colonnes moteur `3..8` de la rangée de
départ, ordre `S V E E V S` (Sentinelle, Avant-garde, Explorateur, Explorateur,
Avant-garde, Sentinelle).

État du moteur (`bg_traversal`) :

```moonscript
etat = {
  joueur: 1                  -- camp au trait
  mode: "montagnes"          -- mode de terrain
  graine: n                  -- graine du générateur
  hauteur: [[...]]           -- hauteur[y][x] entiers 0..16
  piece: [[...]]             -- piece[y][x] = nil | {type: "explorateur"|"avant_garde"|"sentinelle", camp: 1|2, id: n}
  sorties: {{camp: 1, type: "sentinelle"}, ...}   -- pièces sorties, dans l'ordre
  score: {0, 0}              -- points des pièces sorties, par camp
  coups: 0                   -- nombre d'ACTIONS jouées (plis), pour la limite 200
  historique: {}             -- clés de position, pour la règle de répétition
  journal: {}                -- coups bruts (§8.1)
  fini: nil | {vainqueur: 1|2|"nulle", raison: "sentinelle"|"deux_pieces"|"elimination"|"limite"|"repetition"|"blocage"}
}
```

Hauteurs : **0..16** comme l'officiel (le minimum est ramené à 0), avec
`|Δh| ≤ 2` entre cases orthogonalement adjacentes.

## 3. `bg_traversal.moon` — logique pure (contrat)

Module pur (aucun `require` KOReader), testable sans émulateur. Doit
implémenter **à la fois** l'API de jeu et le **contrat de recherche de
`bg_search`** (`coups!`, `jouer`, `annuler`, `fin!`, `evaluer!`, `hachage!`)
pour que l'IA réutilise le moteur commun.

Génération et cycle de vie :

```
.commencer opts -> état        -- opts : {mode: "aleatoire"|"montagnes"|"vallees"|"plaines"|"plat"|"everest"|"mariana", graine: n}
.depuis_hauteurs hauteurs, joueur
.exporter! -> chaîne           -- §8.2
.importer chaîne -> vrai|nil,err
.sauver! / .charger!           -- <datadir>/traversal.sav (§8.2)
```

Requêtes (sans effet de bord) :

```
.hauteur x, y -> 0..16
.piece x, y -> pièce|nil
.cout x1, y1, x2, y2 -> entier   -- |Δh| + 1
.atteignables x, y -> { {x, y, cout, special: nil|"diagonale"|"saut"}, ... }
   -- cases VIDES atteignables (coût ≤ mouvement), plus les cases
   -- "sortie" virtuelles (cf. .sorties)
.attaques x, y -> { {x, y, cout, force_att, force_def, capture: vrai}, ... }
   -- cases ENNEMIES dont l'attaque réussirait (une attaque perdante n'est
   -- jamais proposée) ; force_att/force_def déjà calculées pour l'affichage
.sorties x, y -> {colonne, ...}   -- colonnes de sortie possibles pour
   -- la pièce en (x, y), sorties spéciales de l'Explorateur comprises
.coups! -> liste de coups pour bg_search  -- {x1, y1, x2, y2, genre: "pas"|"attaque"|"sortie", special: nil|"diagonale"|"saut"}
.verifier_coup coup -> vrai|nil, raison
.evaluer! -> nombre (du point de vue du camp au trait)
.hachage! -> entier (zobrist, pièces + hauteurs stables)
```

Mutations (avec pile d'annulation) :

```
.jouer coup                    -- applique et empile (y compris sortie/score/fin)
.annuler!                      -- dépile et restaure TOUT (pièce, prise, score, sorties, coups, historique, fini)
.fin! -> vrai|faux
.resultat! -> "1-0"|"0-1"|"1/2-1/2"|nil
```

Détails d'implémentation attendus :

- **Un seul parcours de graphe** par pièce : Dijkstra (ou correction
  d'étiquettes, le budget ≤ 5) sur 100 cases, arêtes orthogonales de coût
  `|Δh|+1` ; les cases occupées sont **terminales** (on peut y entrer si c'est
  une attaque légale, jamais les traverser). On obtient d'un coup les cases
  vides, les cases attaquables et le coût minimal de chacune — donc le bonus
  Avant-garde (`cout == 4`).
- **Sorties** : cases de la rangée de sortie atteignables avec ≥ 1 point de
  mouvement restant, plus la case de départ de la pièce si elle est déjà sur la
  rangée de sortie ; les sorties spéciales de l'Explorateur sont calculées à
  part et ajoutées.
- **Spéciaux de l'Explorateur** : calculés séparément du déplacement normal ;
  pour le saut, la case intermédiaire doit être vide **et** sur le plateau ;
  aucune destination doublon avec le déplacement normal ; ces coups peuvent
  **attaquer** et **sortir**.
- **Undo** : enregistrement compact `{piece, de, vers, prise, score_avant,
  sorties_n, coups_avant, historique_n, fini_avant}` ; `annuler!` doit être
  exact, car `bg_search` joue/annule des milliers de fois.
- `coups!` doit être **déterministe et stable** (ordre de parcours fixe) :
  l'analyse et les tests en dépendent. Pour une sortie, `y2` est la rangée
  virtuelle hors plateau (0 pour le camp 1, 11 pour le camp 2) et `x2` la
  colonne.
- La fin de partie est évaluée **après chaque action**, dans l'ordre du §1
  (sentinelle, deux_pieces, elimination, limite, repetition, blocage) ;
  le blocage se constate par `coups!` vide pour le camp au trait.

## 4. Générateur de terrain

Un seul générateur paramétré, pas sept générateurs :

1. bruit de valeur sur grille grossière (graine → `math.randomseed` local via
   un générateur congruentiel comme `zobrist.moon`, pas le RNG global) ;
2. amplitude et rugosité par mode : `plat` (0), `plaines` (woodlands, meadows),
   `vallees` (creux central), `montagnes` (crêtes), `aleatoire` (tire un mode
   concret ; affiché « Aléatoire : Montagnes ») ;
3. **aucune symétrie imposée**, comme l'officiel (§1, D7) ;
4. **lissage** jusqu'à `|Δh| ≤ 2` sur toute arête orthogonale (relaxation :
   descendre la case la plus haute) ;
5. décalage pour que le **minimum soit 0** (comme l'officiel) ;
6. **contrôle d'équité** par rejet, sur le critère mesuré chez l'officiel :
   pour chaque camp, `C(camp)` = somme, sur ses 6 cases de départ, du coût
   minimal de sortie (plus court chemin orthogonal de coût `|Δh|+1` jusqu'à la
   rangée de sortie, **+1** pour sortir, plateau vide) et `S(camp)` = minimum
   de ce coût sur ses deux cases de Sentinelle. La carte est acceptée si
   `|C(1) − C(2)| ≤ 0,07 · max(C(1), C(2))` **et** `|S(1) − S(2)| ≤ 2` (bornes
   = maxima observés sur l'échantillon officiel). Sinon on régénère avec la
   sous-graine `(graine, essai)` — déterministe —, au plus 50 essais, puis on
   garde la carte la plus équilibrée rencontrée. La hauteur des cases de
   départ n'entre pas dans le critère (l'officiel ne l'égalise pas).

**Cibles par mode** (mesurées sur 70 cartes officielles du 2026-10-20 ; 10
par mode de référence). Les paramètres du bruit (taille de la grille
grossière, amplitude, forme radiale) sont laissés libres : **ce sont ces
cibles, vérifiées par test, qui définissent chaque mode**. Notations : `max` =
hauteur maximale d'une carte ; `plat` et `pente 2` = part des arêtes
orthogonales avec `|Δh| = 0` et `|Δh| = 2` ; `centre − bord` = hauteur moyenne
des 16 cases centrales moins celle des 36 cases du pourtour.

| Mode | Référence officielle | `max` par carte | `plat` (moyenne) | `pente 2` (moyenne) | `centre − bord` par carte |
| --- | --- | --- | --- | --- | --- |
| `plat` | hell | 0 | 1 | 0 | 0 |
| `plaines` | woodlands | 4..8 | 0,40..0,60 | 0,05..0,20 | −1,5..+0,5 |
| `vallees` | valleys | 7..11 | 0,15..0,35 | 0,25..0,45 | −3,5..−0,5 |
| `montagnes` | mountains | 7..10 | 0,12..0,30 | 0,28..0,48 | +1,5..+4,5 |
| `everest`, `mariana` | idem | formules exactes (§1), sans graine | | | |

Valeurs officielles mesurées (moyennes) : woodlands plat 0,50 / pente 2
0,12 ; valleys 0,24 / 0,36, centre − bord de −3,4 à −0,9 ; mountains 0,21 /
0,38, centre − bord de +1,9 à +4,4. `aleatoire` tire uniformément l'un de
`plaines`, `vallees`, `montagnes` (comme l'officiel, qui résout « random » en
un mode concret), et le statut l'affiche (« Aléatoire : Montagnes »).

**Graine** : à chaque nouvelle partie, `os.time!` (secondes), sauf si
`opts.graine` est fourni (tests, reprise d'archive). La graine est mémorisée
dans l'état et dans la sauvegarde. Le générateur doit
être **déterministe** (même graine = même carte) et testable : un test vérifie
le critère d'équité (étape 6) sur 200 graines, les cibles par mode (200
graines par mode : bornes par carte pour `max` et `centre − bord`, bornes sur
la moyenne pour `plat` et `pente 2`), la contrainte `|Δh| ≤ 2` entre cases orthogonalement
adjacentes, le minimum 0, le maximum ≤ 16, la reproductibilité, et les
formules Everest / Mariana.

## 5. `board_games_traversal.moon` — `def` et interaction

`def` branché sur `BasePlateau.etendre`, `colonnes: 10`, `lignes: 10`,
`nom: "traversal"`, `titre: "Traversal"`, `noms_camps: {"blancs", "noirs"}`,
`echelle_niveau` par défaut (1..10), `machine_possible: true`,
`texte_lignes: 3` (le statut porte beaucoup d'information).

### 5.1 Interaction (deux taps, précédent rithmomachie)

1. **Tap sur une pièce à soi** → sélection ; calcul `atteignables` + `attaques`
   + `sorties` ; la surcouche d'aide s'affiche (si `ctx.aide`).
   Statut : `« Avant-garde (force 2, mouvement 4) en d4 »`.
2. **Tap sur une case vide atteignable** → déplacement joué immédiatement
   (annulable par le bouton ↶).
3. **Tap sur une case ennemie attaquable** → `ButtonDialog` **modal**
   (`modal: true` explicite, cf. AGENTS.md « Dialogues sur un plateau modal »)
   affichant le calcul détaillé, puis boutons `Attaquer` / `Annuler` :
   `« Votre Avant-garde : 2 +1 (hauteur) +2 (allié en e5) = 5 — Sentinelle : 3
   +1 (renfort) = 4 → la Sentinelle est prise. »` Le message peut mentionner
   « +1 (charge) » pour l'Avant-garde.
4. **Sortie** : la sortie se déclenche en tapant la **case de la rangée de
   sortie de la colonne voulue** (la pièce sélectionnée elle-même si elle s'y
   trouve déjà). Cette case peut porter une autre action : destination
   ordinaire, attaque, ou pièce amie à sélectionner (une sortie diagonale
   d'Explorateur passe au-dessus d'une case occupée). Règle unique : si la
   case porte **au moins deux** actions, `ButtonDialog` modal listant les
   actions possibles dans l'ordre fixe « Aller en c10 » / « Attaquer en c10 »
   / « Sélectionner la pièce en c10 » / « Sortir par c10 », puis « Annuler » ;
   si la sortie est la seule action, `ConfirmBox` modal. Texte spécial pour
   une Sentinelle qui sortirait en premier (« sortir la Sentinelle en premier
   gagne la partie »). L'attaque garde son dialogue de calcul (étape 3),
   ouvert après le choix « Attaquer ».
5. **Tap ailleurs** → désélection.

Les destinations spéciales de l'Explorateur (diagonale, saut) sont marquées
différemment (losange creux) pour qu'on ne les confonde pas avec un pas normal.

### 5.2 Réglages du jeu

- `mode de terrain` (Aléatoire / Montagnes / Vallées / Plaines / Plat /
  Everest / Mariana) dans le dialogue de nouvelle partie (`avant_dialogue` ou
  `reglages_extra`) ;
- `relief` (affichage) : `Chiffres` / `Chiffres + relief` (défaut) /
  `Relief seul` — `reglages_extra` + `boutons_extra` (« Relief ») ;
- `aide` (coups possibles) : option commune de la base, ne rien réinventer.

### 5.3 Prix de la sélection

Le calcul `atteignables` + `attaques` est refait à chaque sélection, pas à
chaque dessin : mettre le résultat en cache dans l'état partagé `S` du module
(`S.selection`, `S.dests`, `S.attaques`, `S.sortie`), vidé après chaque coup —
exactement le schéma de la rithmomachie.

### 5.4 Textes d'état

`texte_lignes: 3`. La base ajoute elle-même la dernière ligne « Dernier
coup : … » (`Notation.ligne_dernier_coup`, docs/formats.md §4) ; le jeu
fournit :

- **ligne 1, trait et compteurs** : `Aux blancs — score 3 à 0 — coup 37/200`
  (le numéro est celui du pli à jouer) ;
- **ligne 2, contexte** : sans sélection `Touchez une de vos pièces.` ; avec
  sélection le texte du §5.1 (`Avant-garde (force 2, mouvement 4) en d4`) ;
  après un refus, la raison (`Case hors de portée.`) ;
- **`noter_dernier!`** : camp + jeton brut du §8.1, comme les autres jeux
  (`blancs e2xf4`, `noirs e1e0`) ;
- **fin de partie** (ligne 1) : `Partie finie : <issue> (<raison>, <score>)`,
  avec `<issue>` = `les blancs gagnent` / `les noirs gagnent` / `partie
  nulle` et `<raison>` selon `fini.raison` : `sentinelle` → « Sentinelle
  sortie la première », `deux_pieces` → « deux pièces sorties »,
  `elimination` → « plus aucune pièce adverse », `limite` → « limite de 200
  coups » (suivi de « aux points » ou « à l'avancée »), `repetition` →
  « répétition de position », `blocage` → « aucun coup possible ».

## 6. Représentation de l'altitude en 2D (cœur du sujet)

### 6.1 Dimensionnement réel

`Disposition.calculer` donne, pour 10×10 et une marge de 8 px :

| Écran | `u` | plateau | bande restante |
| --- | --- | --- | --- |
| 1072 × 1448 (Clara/Kobo récent) | 105 | 1050 × 1050 | ~382 px |
| 1264 × 1680 (Sage) | 124 | 1240 × 1240 | ~424 px |
| 758 × 1024 (vieille Touch) | 74 | 740 × 740 | ~272 px |

Soit **7 à 12 mm par case** : c'est large. Une case doit donc porter, sans
collision : le **chiffre d'altitude**, la **trame de fond**, les **courbes de
niveau**, une **pièce** (rayon ≈ 0,30·u) et un **marqueur d'aide** (coût).

### 6.2 Décision : carte topographique (vue en plan), pas d'isométrie

- On garde la grille carrée : **aucune modification de géométrie de la base**,
  `vers_case` reste valide, pas d'occlusion, `u` maximal.
- L'isométrie est **écartée comme mode de jeu** : tampon plus grand que
  `colonnes·u × lignes·u` (crochet de base à créer), mapping tactile ambigu
  entre cellules superposées, faces extrudées illisibles à 7 mm, et ~100
  polygones par rafraîchissement. Elle pourra revenir plus tard comme **écran
  d'aperçu** (bouton « Aperçu relief »), jamais comme plateau jouable.
- Argument décisif : **le coût ne dépend que des différences de hauteur
  locales**, et la surcouche d'aide (§7) donne directement le mouvement
  restant. Le relief graphique sert à *lire* le terrain (crêtes, cols), pas à
  faire de l'arithmétique. Un plan annoté est donc **meilleur** qu'une vue 3D
  pour jouer.

### 6.3 Encodage d'une case (mode par défaut « Chiffres + relief »)

```
┌──────────────────────────────┐  u px
│ 3            ··              │  chiffre d'altitude en haut-gauche (≈0,26·u)
│                              │  trame de fond = palier de gris de la hauteur
│           ╭────╮             │  pièce centrée, rayon 0,30·u
│           │ ▲  │             │
│           ╰────╯             │
│                        (4)   │  aide : mouvement restant, bas-droite (≈0,20·u)
└──────────────────────────────┘
```

- **Chiffre** : toujours présent (c'est le seul porteur **non ambigu** de la
  valeur : il survit à la nuit, au 1 bit, à la lumière rasante et au
  vieillissement de la dalle). Il est affiché sur 1 ou 2 chiffres (jusqu'à 16).
  Construit **une fois par `u`** dans un petit Blitbuffer (cache
  `chiffres[u][n]`, `RenderText\renderUtf8Text`), puis `blitFrom` — jamais de
  rendu de texte à chaque rafraîchissement.
- **Trame** : 5 paliers seulement, largement espacés pour survivre au dithering
  et aux contrastes : `0xEE`, `0xBB`, `0x88`, `0x55`, `0x33`, attribués
  **relativement à la carte** : palier `p = floor(5·h / (hmax + 1))` (hmax =
  maximum de la carte, palier 0 si hmax = 0). Définie en **densité d'encre**,
  pas en couleur absolue, et inversée quand `ctx.nuit` (même principe que
  `_couleur_opposee` de la base).
- **Courbes de niveau** : une arête entre deux cases est une courbe si
  `bande(a) ≠ bande(b)`, avec `bande(h) = floor h / 2` ; trait de 2 px, **4 px**
  pour les courbes maîtresses (quand la bande supérieure de l'arête est
  paire), bordures du plateau incluses (`bande > 0` = littoral). Calculées en
  coordonnées **moteur** (donc la rotation d'affichage à 180° est
  automatique) ; dessin sur les arêtes haute et gauche de chaque case, plus
  bas/droite au bord du plateau.
- **Contraste du chiffre** : noir si le palier `p ≤ 2`, blanc si `p ≥ 3` ;
  inversé en nuit. Aucun chiffre ne doit se retrouver noir sur `0x55`.
- **Cache de fond** : le relief + les courbes ne changent qu'à la nouvelle
  partie ou au changement de `u`/nuit/mode → construire **un Blitbuffer de fond
  unique** (`S.fond_bb`) et le `blitFrom` à chaque rafraîchissement. Coût d'un
  redessin = 1 blit + 6 sprites de pièces + ≤ 100 marqueurs d'aide.

### 6.4 Mode « Chiffres » (repli universel)

Chiffres seuls, grille fine, aucune trame, aucune courbe. C'est le mode
**garanti lisible** sur dalle 1 bit, en plein soleil, et pour un débutant qui
veut comparer des nombres. Il sert aussi de **référence de test** : le rendu y
est entièrement déterministe et vérifiable au pixel.

### 6.5 Mode « Relief seul »

Trame + courbes, sans chiffres (l'esthétique du jeu). Le chiffre reste
accessible par **appui long** : `InfoMessage` modal donnant la fenêtre 3×3
autour de la case, hauteurs et coûts :

```
Autour de e4 (hauteur 4, mouvement restant 3)
  5  6
4 ●  3   · coûts : haut 3, gauche 1, droite 2, bas 1
  2  3
```

C'est aussi l'« inspecteur » des deux autres modes (utile pour comprendre un
calcul de combat avant de le tenter).

### 6.6 Rotation d'affichage (`def.orientation`)

Quand le camp 2 joue, la base applique une rotation de 180° : le plateau, les
pièces et l'aide passent par `Notation.pivoter`. Le **chiffre reste droit** et à
sa place relative dans la case d'écran (il ne tourne jamais) ; les courbes sont
recalculées par arête moteur, donc elles suivent le terrain sans code spécial.

### 6.7 Vérification

Le rendu est **testable sans émulateur** : `test/faux_koreader.moon` fournit un
faux Blitbuffer ; un test installe un faux **comptabilisant** `paintRect` et
`blitFrom` et vérifie, sur 2–3 cartes fixes :

- une case de hauteur `h` émet bien le rect de palier attendu (`0xEE`…`0x33`) ;
- une arête entre bandes différentes émet un trait (et pas entre bandes égales) ;
- une courbe maîtresse fait 4 px ;
- en mode `Chiffres`, aucun rect de trame n'est émis ;
- la rotation décale les cases mais pas les glyphes.

Le rendu final (contraste réel, ghosting) se valide à l'œil dans l'émulateur,
puis sur la liseuse, avec les trois modes.

## 7. Surcouche d'aide (accessibilité)

Si `ctx.aide` (option commune par joueur), après sélection :

- case vide atteignable : point plein (rayon `u/8`, comme les autres jeux) **et**
  chiffre du **mouvement restant** en bas-droite ;
- case ennemie attaquable : anneau (rayon `u/8` évidé) + mouvement restant ;
- destination spéciale d'Explorateur : losange creux ;
- sortie possible : petit chevron vers le bord de sortie, dessiné sur la case
  de la rangée de sortie de chaque colonne de sortie.

Sans aide, seuls la sélection (cadre) et, si l'utilisateur l'a activé, le
dernier coup (cadre gris) sont dessinés — comme ailleurs.

## 8. Journal, coups bruts, sauvegarde, archive

### 8.1 Coups bruts (journal)

Formes, séparées par `|` (`Notation.joindre`) : `origine` + destination. La
notation place le camp 1 en rangée 1 ; la légende officielle numérote ses
rangées autrement (sans incidence).

```
e2e4      déplacement (la case d'arrivée est vide)
e2xf4     attaque : la case d'arrivée est occupée par l'ennemi ; le `x` est
          décoratif mais documenté (une attaque perdante n'existe pas)
e10e11    sortie tout droit (camp 1) : destination sur la rangée virtuelle
          hors plateau
e10f11    sortie en diagonale d'Explorateur (camp 1)
e9e11     sortie par saut d'Explorateur (camp 1)
e1e0      sortie (camp 2) : rangée virtuelle 0
```

Le camp n'est pas encodé : les actions alternent strictement, il se déduit de
la parité (comme la rithmomachie). `def.coups!` renvoie **ces jetons seuls**.

### 8.2 `<datadir>/traversal.sav` et instantané d'annulation

Trois parties, dans cet ordre, séparées par `\n` :

```
1 montagnes 20261020         -- joueur au trait, mode, graine
e2e4|e9e7|...                -- journal (jetons §8.1), ligne 2
0123456789                   -- 10 lignes de 10 caractères en base 17
...                          --   (0-9 puis a-g), rangée moteur y = 1 en premier
```

Les pièces **ne sont pas** stockées : elles se reconstruisent en rejouant le
journal depuis la position initiale (source unique de vérité, pas de
divergence possible entre état et journal). L'historique de répétition se
reconstruit de la même façon, en rejouant le journal. `def.exporter!` produit
exactement ce texte ; `def.importer` remet les hauteurs puis rejoue.

### 8.3 Archive `.bgp`

`def.config_archive` publie `{terrain, graine, relief}` ; `bg_partie` doit
savoir les écrire (voir §10.3). Pour rester **rejouable après une évolution du
générateur**, le champ autoritaire est `relief` (les 100 caractères de hauteur
en base 17, en clair) ; `terrain` et `graine` ne servent qu'à l'affichage et à
la régénération. `def.rejouer liste, config` recale la carte depuis
`config.relief`, puis rejoue ; sans `relief`, il régénère depuis
`config.graine` et `config.terrain`.

`docs/formats.md` doit gagner une section « Traversal » (coups bruts, ligne du
journal dans le `.sav`, en-têtes d'archive).

## 9. IA (`ai_traversal.moon`)

Aucune recherche nouvelle à écrire : `bg_search` fournit négamax alpha-bêta,
approfondissement itératif, table de transposition, limite de temps, exécution
par tranches. Il suffit que `bg_traversal` respecte son contrat (§3) et
fournisse une **évaluation** :

```
eval = 120·(sorties marquantes) + 40·(progression : rangées restantes, pondérée
     par la force) + 15·(pièces survivantes pondérées) + 6·(hauteur relative
     contre les voisins) + 25·(menaces de prise immédiates)
```

Ordre de grandeur : ~60–90 coups à la racine (6 pièces × ≤ 15 destinations), ce
qui autorise la profondeur 4–6 sans douleur — très en dessous du coût du Go.
`def.controleur` réutilise `Adversaire.nouveau` avec une fabrique `moteur` (le
schéma du Go, `MOD.MOTEUR_TEST` inclus comme couture de test).

Niveaux (échelle par défaut 1..10) : **rien à écrire**, la table commune
`Recherche.NIVEAUX` de `bg_search` traduit déjà le niveau en profondeur, temps
et bruit (même usage que la rithmomachie, via `Adversaire.nouveau
{niveau: n}`). Seuls les poids de l'évaluation ci-dessus sont à ajuster par
parties machine contre machine.

Optionnel (lot 5) : `def.position_copie`, `coup_vers_brut`, `echelle_analyse`
(à **calibrer par mesure**, jamais au jugé : médiane de |score| des meilleurs
coups sur 40–90 positions de parties machine contre machine, comme le font les
autres jeux) et `profondeur_analyse`.

## 10. Intégration et prérequis partagés

### 10.1 Enregistrement

`main.moon` : action `traversal_show` (`general: true`), entrée de menu
`Traversal` après le Go, `@playTraversal` → `UIManager\show Plateau\new
parent: @`. `_meta.moon` : ajouter Traversal à la description.
`bg_regles.moon` : clé `"traversal"`, texte français simple, source citée en
commentaire, chaque affirmation adossée aux règles officielles ou à
`docs/regles/traversal-reference.md`.

### 10.2 `docs/regles/traversal-reference.md`

Nouveau document : il reprend le §1 et le §11 de ce spec, en citant le moteur
de référence officiel, plus les décisions prises sur les doutes. C'est le
contrat de vérité du moteur ; les tests s'y réfèrent.

### 10.3 Modifications partagées (additives) — adoptées

Toutes deux sont nécessaires : sans elles, une partie archivée perd sa carte.
Elles sont additives et sans effet sur les autres jeux.

1. **`bg_partie.moon`** : accepter trois en-têtes optionnels de plus
   (`Terrain`, `Graine`, `Relief`), écrits seulement s'ils existent, ignorés à
   la lecture sinon — exactement le schéma déjà utilisé pour `[Taille]` du Go.
   Sans cela, une archive de Traversal perd sa carte.
2. **`bg_visionneuse.moon`** : `_allouer` appelle aujourd'hui
   `def.rejouer liste` **sans** la config de la partie
   (`bg_visionneuse.moon`, ~l.396). Passer `@partie.config` en second argument
   (ignoré par les jeux qui n'en ont pas besoin, signature déjà documentée dans
   l'en-tête de `bg_plateau.moon`). Sans cela, la visionneuse rejoue une partie
   de Traversal sur la carte courante : coups illégaux.

3. **`bg_plateau.moon`** (ajoutée le 2026-10-21, pour l'inspecteur du §6.5) :
   la base ne route l'appui long que vers les boutons de la barre. Ajouter une
   zone `hold` couvrant le plateau et, si le jeu fournit `def.appui_long c, r`
   (case MOTEUR, comme `def.tap`), l'appeler ; sans ce crochet, comportement
   inchangé. Additive : aucun autre jeu ne le définit.

4. **`bg_eval_search.moon`** (correctif, 2026-10-21, trouvé en branchant
   l'analyse de Traversal) : le résultat d'une position TERMINALE, déjà
   construit par `evaluer`, était repassé à `rendre`, qui attend une liste de
   scores : tous les jeux recevaient wp 0,5 pour une partie gagnée ou perdue.
   Il est désormais rendu tel quel ; `test_eval_search` attendait la valeur
   fausse et a été corrigé.

5. **`bg_plateau.moon`** (correctif, 2026-10-21, vu dans l'émulateur) :
   `apres_eval_fond` marquait `@texte` par `setDirty`, or le texte d'état n'est
   pas une fenêtre KOReader : la ligne « Évaluer chaque coup » n'apparaissait
   qu'au redessin suivant, pour tous les jeux. La fenêtre du plateau est
   désormais marquée, limitée au cadre du texte.

6. **`bg_analyse_ui.moon` / `bg_parties_ui.moon`** (correctifs, 2026-10-21,
   vus dans l'émulateur) : l'analyse d'une partie archivée rejouait le
   préfixe par `def.rejouer prefixe` SANS la config de l'archive (même défaut
   que la visionneuse au point 2) : une partie de Traversal était rejouée sur
   la carte courante, le premier coup devenait illégal, et l'abandon n'était
   signalé à personne. `rejouer` reçoit désormais `partie.config`, et l'écran
   des parties affiche l'erreur d'une session abandonnée.

Aucune autre modification de la base n'est prévue. Si une septième devenait
nécessaire, la documenter ici **avant** de la coder.

## 11. Résolution des doutes

Chaque point ci-dessous a été vérifié dans le moteur de référence officiel
(§Sources) ; le moteur fait foi. Une seule décision reste propre à ce projet
(D5).

| # | Question | Résolution | Source |
| --- | --- | --- | --- |
| **D1** | **Sortie** : peut-on sortir **dans le même tour** que l'arrivée sur la rangée finale ? | OUI, s'il reste ≥ 1 point de mouvement après le trajet (`coût(chemin) ≤ mouvement − 1`) ; plusieurs colonnes de sortie sont alors possibles. | Moteur |
| **D2** | **Attaque** : est-ce un déplacement sur la case ennemie ou une action séparée nécessitant l'adjacence ? | Déplacement sur la case ennemie : le coût total du chemin orthogonal (entrée dans la cible comprise) doit être ≤ le mouvement ; **aucune adjacence n'est requise** en début de tour. Le texte « adjacent » est contredit par le moteur et par le conseil de stratégie officiel « place tes Avant-gardes à exactement 4 de mouvement ». | Moteur |
| **D3** | **Saut de l'Explorateur** : franchit-il une pièce sur la case intermédiaire ? | NON : la case intermédiaire doit être **vide et sur le plateau**. | Moteur |
| **D4** | **Spéciaux de l'Explorateur** : permettent-ils d'**attaquer** et de **sortir** ? | OUI pour les deux ; les deux coups peuvent mener hors du plateau (sortie). | Moteur |
| **D5** | **Aucun coup légal** (toutes les pièces bloquées) : les règles ne disent rien. | Le cas « plus aucune pièce sur le plateau » est couvert par l'élimination (D14). Pour un camp dont toutes les pièces sont bloquées : **le camp bloqué perd** (raison `blocage`), sans passe. Raisons : jouer est obligatoire (« After moving (or choosing to attack), your turn ends »), le passage de tour n'existe pas ; le jeu en ligne n'a aucune raison de fin « passe » ni « blocage », donc un joueur bloqué n'y peut que perdre au temps (`timeout`) ou par inactivité ; c'est aussi la règle des dames, déjà dans le plugin. Aucune discussion publique trouvée (Reddit, Hacker News, GitHub, DuckDuckGo ; BoardGameGeek inaccessible). | Décision d'auteur, déduite du jeu en ligne |
| **D6** | **Plage de hauteurs** : les règles ne donnent pas le maximum. | 0..16, minimum ramené à 0 ; `|Δh| ≤ 2` entre cases orthogonalement adjacentes. | API du générateur + moteur |
| **D7** | **Équité du terrain** : comment la garantir ? | Pas de symétrie, comme l'officiel (aucune des 39 cartes aléatoires échantillonnées n'est symétrique). L'équité est contrôlée par rejet sur le coût de traversée (§4, étape 6) : écart des sommes de coûts de sortie ≤ 7 %, écart du meilleur coût de Sentinelle ≤ 2 — bornes mesurées sur l'échantillon officiel. | Échantillon API |
| **D8** | **Limite de 200** : plis ou tours complets ? | 200 **actions** (plis) : le compteur `moveCount` du moteur est incrémenté à chaque action, constante 200. | Moteur |
| **D9** | **Départage** : « la pièce la plus proche » — et si deux pièces sont à égalité ? | Algorithme exact du §1 : score, puis pièce la plus proche de la sortie (rangées restant à franchir, 0 sur la rangée de sortie), à distance égale la plus forte ; sinon nulle. | Moteur |
| **D10** | **Bonus Avant-garde** : coût du **plus court** chemin exactement 4, ou « a dépensé 4 » ? | Coût **minimal** = 4 exactement (entrée dans la cible comprise). | Moteur et texte |
| **D11** | **Renforts** : les pièces amies adjacentes à la cible **après** le déplacement de l'attaquant ou au moment du tap ? | Adjacentes à la **case de la cible**, attaquant exclu, force de base ; côté défense, +1 par pièce amie orthogonalement adjacente au défenseur. | Moteur |
| **D12** | **Relief et mode nuit** : une inversion naïve des gris peut rendre deux paliers identiques après tramage. | Paliers espacés (≥ 0x33 d'écart) + chiffre toujours lisible + mode `Chiffres` comme repli. | Émulateur (nuit), puis liseuse — point de réglage visuel, inchangé |
| **D13** | **Répétition** : le texte ne dit rien. | Nulle par triple répétition de cycle (bloc de f positions identiques, f pair de 2 à ⌊n/3⌋) ; clé de position = trait + pièces sur le plateau + pièces sorties. Règle **ajoutée** à la suite du moteur. | Moteur |
| **D14** | **Élimination** : le texte ne dit rien. | Si un camp n'a plus de pièce sur le plateau, la partie s'arrête ; chaque camp ajoute la force de sa plus forte pièce restante ; plus haut score gagne. Règle **ajoutée** à la suite du moteur. | Moteur |
| **D15** | **Modificateur de hauteur** : quelle hauteur est comparée ? | La case de **départ du tour** comparée à la **case cible** (pas la hauteur du dernier pas) : plus haute +1, plus basse −1, égale 0. | Moteur et texte |

## 12. Plan de livraison (un lot à la fois, un agent par lot, un worktree par lot)

0. **Prérequis partagés** (§10.3) + tests : `bg_partie` (3 en-têtes),
   `bg_visionneuse` (config passée à `rejouer`). Rien d'autre.
1. **`bg_traversal` + tests** : génération (équité, `|Δh| ≤ 2`, minimum 0,
   maximum ≤ 16, graine), coûts, `atteignables`/`attaques`/`sorties` (dont D1–D4,
   D10–D11), combat, sortie/score, élimination, répétition, sorties multiples,
   spéciaux qui attaquent et sortent, formats base 17, fin de partie (limite de
   200 plis), journal, `.sav`, `annuler!` exact.
2. **`board_games_traversal`** : `dessiner` (relief §6 + pièces + aide §7),
   sélection deux taps, dialogue d'attaque, sortie, statut, réglages, aide,
   rotation. **MVP jouable à deux humains ici.** Tests de pixels (§6.7).
3. **`ai_traversal`** : éval + `bg_search` + `Adversaire` + niveaux + couture
   `MOTEUR_TEST`.
4. **Archive et documentation** : `config_archive`, `rejouer liste, config`,
   entrée `main.moon`, `bg_regles`, `docs/formats.md`, `docs/regles/traversal-reference.md`,
   fumée émulateur.
5. **Optionnel** : analyse de partie (`position_copie`, `coup_vers_brut`,
   `echelle_analyse` calibrée, `profondeur_analyse`) ; écran « Aperçu relief »
   isométrique.

Après chaque lot : relecture du diff, `bash test/run.sh` sur les suites
ciblées, puis une seule fois la suite complète avant fusion.

## 13. Hors périmètre

Multijoueur réseau / en ligne, import du format du site officiel (une API du
générateur existe — cf. Sources — mais l'import réseau reste hors périmètre :
liseuse hors ligne, conditions d'utilisation), éditeur de carte manuel, des
modes de terrain autres que les 7 retenus, vue 3D jouable, variantes de règles
maison (sauf D5, qui est un trou à combler, pas une variante).

## 14. Consignes d'exécution pour l'agent implémenteur

1. Lire d'abord : `AGENTS.md`, `docs/formats.md`, l'en-tête de
   `bg_plateau.moon` (API du `def`), puis `board_games_othello.moon` et
   `board_games_rithmomachia.moon` en entier.
2. Ne modifier **aucun** `.lua` à la main ; compiler avec `moonc`.
3. Ne pas toucher aux autres jeux ; les seules modifications partagées sont
   celles du lot 0.
4. Les doutes sont tranchés (§11). Toute nouvelle ambiguïté se règle d'abord
   en lisant le moteur de référence, puis avec l'utilisateur ; consigner chaque
   décision dans `docs/regles/traversal-reference.md` au moment où elle est
   prise.
5. Chaque affirmation de règle dans le code ou les tests doit citer sa source
   (commentaire), comme le fait `bg_regles.moon`.

# Traversal — règles de référence du moteur

Date : 2026-10-20. Statut : **définitif** — règles tranchées par le **moteur de
référence officiel** ; une seule décision reste propre à ce projet (D5, déduite
du jeu en ligne).

Source d'autorité : la spec
`docs/superpowers/specs/2026-10-20-traversal-design.md` (§1 règles, §11
résolutions), elle-même adossée à :

- <https://www.traversalgame.com/rules> — texte des règles (le texte anglais
  est dans <https://www.traversalgame.com/assets/rules-BlAmtSDC.js>, relevé le
  2026-10-20) ;
- <https://www.traversalgame.com/assets/localGameEngine-BFjBcWGd.js> — **moteur
  de référence** du mode « partie locale » (relevé le 2026-10-20). Règle de
  priorité : **le moteur fait foi** quand le texte est ambigu ou le contredit
  (cas de l'attaque, D2) ;
- <https://www.traversalgame.com/assets/index-Bw5FEmi7.js> — liste des 16 modes
  de terrain ;
- `POST https://api.traversalgame.com/api/boards/generate` avec
  `{"terrain": "<mode>"}` — API du générateur (48 cartes échantillonnées, 3 par
  mode, le 2026-10-20).

Conventions du dépôt : plateau 10×10, `x` de 1 à 10 de gauche à droite et `y` de
1 à 10 **de haut en bas** ; la notation met le camp 1 en rangée 1 (« blancs »,
en bas de l'écran), donc `y = 10` ↔ rangée 1 et `y = 1` ↔ rangée 10. Le camp 1
joue en premier.

## 1. Plateau et terrain

- Grille **10×10** ; chaque case a une hauteur entière.
- Hauteurs **0..16** (le minimum est ramené à 0), et **`|Δh| ≤ 2`** entre deux
  cases **orthogonalement** adjacentes (aucune falaise infranchissable). En
  diagonale l'écart observé monte jusqu'à 4.
- 16 modes officiels (`random`, `mountains`, `valleys`, `highlands`,
  `woodlands`, `desert`, `dunes`, `jungle`, `meadows`, `canyons`, `rivers`,
  `ridges`, `petrified`, `everest`, `mariana`, `hell`). `hell` est entièrement
  plat ; `everest` vaut `h = 2·(min(r, 9−r) + min(c, 9−c))` (r, c de 0 à 9,
  maximum 16) et `mariana` vaut `16 − everest`.
- L'équité officielle n'est **pas** obtenue par symétrie (aucune des 39 cartes
  aléatoires échantillonnées n'est symétrique) : elle porte sur le **coût de
  traversée** (D7).

## 2. Pièces

Six pièces par camp, deux de chaque type ; **mouvement + force = 6**.

| Type | Mouvement | Force | Spécial |
| --- | --- | --- | --- |
| Explorateur | 5 | 1 | Au lieu du déplacement normal : 1 pas **diagonal** ou saut orthogonal de **2** cases, **en ignorant la hauteur** (D3, D4). |
| Avant-garde | 4 | 2 | +1 en attaque si le coût **minimal** du trajet jusqu'à la case cible (entrée dans la cible comprise) vaut **exactement 4** (D10). |
| Sentinelle | 3 | 3 | Si elle est la **toute première** pièce (des deux camps) à sortir, son camp gagne immédiatement (D5 non concerné : voir §7). |

**Disposition de départ** : colonnes moteur `x = 3..8` (la légende officielle
« colonnes 2-7 » compte à partir de 0), ordre **S V E E V S** (Sentinelles aux
extrémités, Explorateurs au centre), mêmes colonnes pour les deux camps.

**Coups spéciaux de l'Explorateur** :

- calculés depuis la case occupée **en début de tour**, en ignorant la hauteur ;
- le saut exige que la case intermédiaire soit **sur le plateau et vide** (D3) ;
- arrivée sur une case vide → déplacement ; sur une case ennemie → **attaque**
  (calcul de combat normal) ; sur une case amie → impossible (D4) ;
- ils ne sont proposés que pour des cases non déjà atteignables par le
  déplacement normal (pas de doublon) ;
- ils peuvent faire **sortir** la pièce : diagonale ou saut dirigés vers le bord
  de sortie et aboutissant hors du plateau (D4). Une sortie diagonale depuis la
  rangée de sortie change la colonne de ±1 ; un saut ne sort que depuis
  l'avant-dernière rangée, la case de la rangée de sortie devant être vide.

## 3. Déplacement

- Orthogonal (haut, bas, gauche, droite), on peut changer de direction.
- Coût d'un pas = **`|Δhauteur| + 1`** : plat = 1, monter ou descendre de 2 = 3.
- On ne **traverse aucune pièce** (amie ou ennemie) : une case occupée est
  terminale.
- La case de départ n'est jamais une destination.
- **Une seule action par tour**, et **pas de passe** : le passage de tour
  n'existe pas.

## 4. Combat

- Attaquer = **entrer sur la case ennemie** par un chemin orthogonal de cases
  vides dont le coût total (entrée dans la cible comprise) est **≤ le
  mouvement** ; **aucune adjacence n'est requise** en début de tour (D2).
- **Force attaquante** = force de base + modificateur de hauteur + somme des
  forces de base des autres pièces amies orthogonalement adjacentes à la case
  cible (l'attaquant exclu) + 1 Avant-garde le cas échéant.
  - modificateur de hauteur : hauteur de la case de **départ du tour** comparée
    à celle de la **case cible** — plus haute +1, plus basse −1, égale 0 (pas la
    hauteur du dernier pas, D15) ;
  - bonus Avant-garde : coût **minimal** = 4 exactement, entrée comprise (D10).
- **Force de défense** = force de base du défenseur + 1 par pièce amie
  orthogonalement adjacente au défenseur (D11).
- L'attaque est légale **si et seulement si attaque ≥ défense** : le défenseur
  est retiré, l'attaquant occupe la case ; une attaque perdante n'est jamais
  proposée. L'attaque termine le tour (aucune sortie le même tour).

## 5. Sortie et score

- Une pièce sur la **rangée de sortie** à qui il reste **≥ 1 point de
  mouvement** (y compris si elle y commence son tour) peut sortir.
- L'arrivée et la sortie **dans le même tour** sont permises (condition
  `coût(chemin) ≤ mouvement − 1`, D1).
- Une pièce peut donc sortir par **plusieurs colonnes** : chaque case de la
  rangée de sortie atteignable avec ≥ 1 point restant, plus les sorties
  spéciales de l'Explorateur.
- **Score = force de la pièce sortie** (Explorateur 1, Avant-garde 2,
  Sentinelle 3).

## 6. Fin de partie

Évaluée après chaque action, **dans cet ordre** :

1. **Sentinelle** sortie en premier → victoire immédiate (raison
   `sentinelle`).
2. **Deux pièces sorties** au total (tous camps) → plus haut score, égalité =
   nulle (raison `deux_pieces`).
3. **Élimination** (absente du texte, présente dans le moteur, D14) : si un camp
   n'a plus aucune pièce sur le plateau (prises ou sorties), la partie s'arrête ;
   chaque camp ajoute à son score la force de sa plus forte pièce restante
   (0 s'il n'en a pas) ; plus haut score gagne, égalité = nulle (raison
   `elimination`).
4. **Limite** : le compteur d'actions (plis) augmente ; à **200 plis** (D8),
   départage — score ; sinon, pour chaque camp, sa pièce la plus proche de la
   sortie (rangées restant à franchir, 0 sur la rangée de sortie), à distance
   égale la plus forte ; le camp dont la pièce est la plus proche gagne, à
   distance égale la plus forte ; sinon nulle (raison `limite`, D9).
5. **Répétition** (absente du texte, D13) : clé de position = trait + pièces sur
   le plateau (camp, type, case, triées) + pièces sorties. Après chaque action,
   pour f pair de 2 à ⌊n/3⌋ (n = longueur de l'historique), si les trois
   derniers blocs de f positions sont identiques → nulle (raison `repetition`).
6. **Blocage** (décision d'auteur, D5) : si le camp désormais au trait n'a
   **aucun coup légal**, il **perd** (raison `blocage`).

## 7. Résolutions des doutes

Chaque point a été vérifié dans le moteur de référence officiel ; **le moteur
fait foi**. Seule D5 est une décision propre à ce projet.

| # | Question | Résolution | Source |
| --- | --- | --- | --- |
| **D1** | Sortie : peut-on sortir **dans le même tour** que l'arrivée sur la rangée finale ? | OUI, s'il reste ≥ 1 point de mouvement après le trajet (`coût(chemin) ≤ mouvement − 1`) ; plusieurs colonnes de sortie sont alors possibles. | Moteur |
| **D2** | Attaque : déplacement sur la case ennemie ou action séparée exigeant l'adjacence ? | Déplacement sur la case ennemie : le coût total du chemin orthogonal (entrée dans la cible comprise) doit être ≤ le mouvement ; **aucune adjacence** n'est requise en début de tour. Le texte « adjacent » est contredit par le moteur et par le conseil officiel « place tes Avant-gardes à exactement 4 de mouvement ». | Moteur |
| **D3** | Saut de l'Explorateur : franchit-il une pièce sur la case intermédiaire ? | NON : la case intermédiaire doit être **vide et sur le plateau**. | Moteur |
| **D4** | Spéciaux de l'Explorateur : permettent-ils d'**attaquer** et de **sortir** ? | OUI pour les deux ; les deux coups peuvent mener hors du plateau (sortie). | Moteur |
| **D5** | **Aucun coup légal** (toutes les pièces bloquées) : les règles ne disent rien. | Le cas « plus aucune pièce sur le plateau » est couvert par l'élimination (D14). Pour un camp dont toutes les pièces sont bloquées : **le camp bloqué perd** (raison `blocage`), sans passe. Jouer est obligatoire, le passage de tour n'existe pas ; le jeu en ligne n'a aucune raison de fin « passe » ni « blocage » ; c'est aussi la règle des dames du plugin. Aucune discussion publique trouvée (Reddit, Hacker News, GitHub, DuckDuckGo ; BoardGameGeek inaccessible). | Décision d'auteur, déduite du jeu en ligne |
| **D6** | Plage de hauteurs : les règles ne donnent pas le maximum. | 0..16, minimum ramené à 0 ; `|Δh| ≤ 2` entre cases orthogonalement adjacentes. | API du générateur + moteur |
| **D7** | Équité du terrain : comment la garantir ? | Pas de symétrie, comme l'officiel (aucune des 39 cartes aléatoires échantillonnées n'est symétrique). L'équité est contrôlée par rejet sur le coût de traversée (spec §4) : écart des sommes de coûts de sortie ≤ 7 %, écart du meilleur coût de Sentinelle ≤ 2 — bornes mesurées sur l'échantillon officiel. | Échantillon API |
| **D8** | Limite de 200 : plis ou tours complets ? | 200 **actions** (plis) : le compteur `moveCount` du moteur est incrémenté à chaque action, constante 200. | Moteur |
| **D9** | Départage : « la pièce la plus proche » — et si deux pièces sont à égalité ? | Algorithme exact du §6 : score, puis pièce la plus proche de la sortie (rangées restant à franchir, 0 sur la rangée de sortie), à distance égale la plus forte ; sinon nulle. | Moteur |
| **D10** | Bonus Avant-garde : coût du **plus court** chemin exactement 4, ou « a dépensé 4 » ? | Coût **minimal** = 4 exactement (entrée dans la cible comprise). | Moteur et texte |
| **D11** | Renforts : les pièces amies adjacentes à la cible **après** le déplacement de l'attaquant ou au moment du tap ? | Adjacentes à la **case de la cible**, attaquant exclu, force de base ; côté défense, +1 par pièce amie orthogonalement adjacente au défenseur. | Moteur |
| **D12** | Relief et mode nuit : une inversion naïve des gris peut rendre deux paliers identiques après tramage. | Paliers espacés (≥ 0x33 d'écart) + chiffre toujours lisible + mode `Chiffres` comme repli. Point de réglage visuel, sans effet sur les règles. | Émulateur (nuit), puis liseuse |
| **D13** | Répétition : le texte ne dit rien. | Nulle par triple répétition de cycle (bloc de f positions identiques, f pair de 2 à ⌊n/3⌋) ; clé de position = trait + pièces sur le plateau + pièces sorties. Règle **ajoutée** à la suite du moteur. | Moteur |
| **D14** | Élimination : le texte ne dit rien. | Si un camp n'a plus de pièce sur le plateau, la partie s'arrête ; chaque camp ajoute la force de sa plus forte pièce restante ; plus haut score gagne. Règle **ajoutée** à la suite du moteur. | Moteur |
| **D15** | Modificateur de hauteur : quelle hauteur est comparée ? | La case de **départ du tour** comparée à la **case cible** (pas la hauteur du dernier pas) : plus haute +1, plus basse −1, égale 0. | Moteur et texte |

## 8. Ce que le module implémente

`bg_traversal.moon` (logique pure) et `bg_traversal_terrain.moon` (générateur)
portent ces règles ; `bg_regles.moon` en donne le texte en français simple
(clé `"traversal"`), et `docs/formats.md` fixe les formats (coups bruts, `.sav`,
archive). Toute nouvelle ambiguïté se règle d'abord dans le moteur de référence
officiel, puis avec l'utilisateur, et se consigne ici.

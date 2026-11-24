# Latrunculorum — règles de référence du moteur

> **Décision utilisateur 2026-10-11 : pas de capture par saut ni de capture forcée (le saut simple par-dessus une pièce amie existe) ; `Latrunculorum.md` ne fait plus autorité pour les déplacements et les captures.**

Source d'autorité : la décision de l'utilisateur ci-dessus, et le moteur réel `ai_latrunculorum.moon` (fonctions `coups!`, `jouer`, `marques_valides`, `liberer`, `fin`). `Latrunculorum.md` (latin) du plugin n'est plus suivi que pour la mise en forme ; il ne décrit plus le jeu. `latrunculorum.moon` et `board_games_latrunculorum.moon` ne font pas autorité non plus.

Conventions conservées : plateau 8×8, x = colonne et y = ligne, 1-indexées, les Blancs commencent, 20 pièces par joueur.

## 1. Phases

1. **Pose** : les joueurs posent à tour de rôle une pièce sur une case vide, Blancs d'abord, jusqu'à ce que chacun ait posé ses 20 pièces. Aucune capture en phase 1. `coups!` renvoie alors uniquement des coups `{type: "placement", x, y}`.
2. Quand les deux camps ont leurs 20 pièces, la phase 2 démarre **aux Blancs**, et les coups deviennent des déplacements.

## 2. Mouvements

Un coup en phase 2 est **soit un pas simple, soit un saut simple** — jamais les deux, jamais une suite de plusieurs sauts. Une seule pièce bouge par coup.

- **Pas simple** : une seule case orthogonalement (haut, bas, gauche, droite), vers une case **vide**. Le code interne l'exige par la distance : `pas == 1`.
- **Saut simple** : par-dessus **UNE seule pièce de la même couleur**, orthogonalement adjacente, vers la case **vide** juste derrière (`pas == 2`, la case du milieu doit contenir exactement le code de son camp).

Ce qui est **interdit** :

- sauter par-dessus un adversaire ;
- sauter par-dessus deux pièces à la suite ;
- sauter une pièce marquée (une marquée occupe sa case et n'est jamais une case d'arrivée) ;
- enchaîner deux sauts : le coup s'arrête à la case d'arrivée (`@b[depart] = 0`, `@b[arrivee] = t`, pas de continuité).

Aucune capture n'est **forcée** : `coups!` renvoie tous les pas et tous les sauts possibles, sans jamais restreindre aux sauts.

## 3. Captures

La seule prise possible est le **sandwich (encerclement)**, déclenché par le coup de celui qui capture :

- **Sur un axe** : une pièce adverse active prise entre deux pièces actives du joueur qui vient de jouer, sur deux côtés opposés (`encercle_dans`, sur x ou sur y).
- **En coin** : dans un coin du plateau, deux pièces du joueur sur les deux cases voisines du coin suffisent.

Précisions importantes :

- Une pièce qui **se déplace entre deux ennemis** n'est **pas** capturée : seul le coup adverse compte.
- Les pièces **marquées** n'encerclent pas (`encercle_dans` compare le code exact) : une capture par une pièce déjà marquée n'existe pas.
- Après le coup, `encerclements` ne regarde que la case d'arrivée et ses quatre voisines ; toutes les pièces qui y sont sandwichnées sont marquées d'un coup.
- Chaque pièce ne peut être marquée qu'une fois ; un marquage antérieur non levé n'est pas rejoué.

## 4. Pièces marquées et retrait différé

**Séquence exacte** (décision de l'utilisateur) : Blanc capture → le noir est marqué → **Noir joue** (c'est son unique occasion d'annuler la prise par contre-sandwich, §5) → **Blanc joue** → au début de son **deuxième** tour, **Noir enlève** la pièce (retrait automatique s'il n'y en a qu'une, choix par `retrait` s'il y en a deux) **puis** joue normalement.

Autrement dit, le retrait a lieu au tour **suivant** du propriétaire de la pièce, pas à son tour actuel : la marque fraîche attend un tour entier, pendant lequel le joueur peut encore la sauver.

### Les trois âges de `@src[i]`

| valeur | sens | encerclement exigé | retirable |
|---|---|---|---|
| `"e"` | marque **fraîche**, créée par le dernier coup de l'adversaire | oui | **non** |
| `"m"` | marque **mûre** | oui | oui |
| `"j"` | héritage ancien (ancien régime de capture par saut) | non (toujours valide) | oui |

Dans `jouer`, pour un coup `{type: "tour"}` du joueur `t`, **avant** de calculer `encerclements`, toutes les marques **adverses** (code `opp + 2`) qui étaient présentes avant ce coup et dont `src` vaut `"e"` passent à `"m"`. Les marques créées par ce même coup restent `"e"`. Le drapeau `retire` et la règle « une seule pièce retirée par tour » sont inchangés. Le retrait automatique est appliqué **à la fin de ce coup**, après le changement de trait (`@trait = opp`) : dès que le trait revient au propriétaire de la marque, celui-ci enlève sa pièce avant de jouer.

1. Une pièce marquée reste **sur le plateau** : elle n'est pas encore retirée.
2. Tant qu'elle est marquée : **immobile** (elle ne figure pas parmi les pièces de son camp dans `coups!`), elle **ne capture pas**, elle **n'encercle pas** (§3), elle **ne peut pas être sautée** (`sauts_depuis` exige `w[...] == t`, un code marqué valant `t + 2`) et on **ne peut pas se poser dessus** (une case marquée n'est pas vide). Une marque fraîche est en outre **ni retirable ni proposée dans `coups!`**.
3. Elle est retirée **au début du tour suivant de son propriétaire, avant son coup** — concrètement à la fin du coup de l'adversaire, dès que le trait revient au propriétaire ; la pièce est d'abord mûre (`"m"` ou `"j"`), une marque fraîche (`"e"`) est ignorée. Le hachage est recalculé après ce retrait.
4. `marques_valides!` renvoie les cases du joueur au trait dont la marque est **mûre** (`"m"` encore réellement encerclée, ou `"j"`) ; `pieces_a_retirer!` renvoie les mêmes cases sous forme `{x, y}`, pour l'interface. Une marque fraîche n'y figure pas.
5. `liberer!` (§5) s'applique aux marques fraîches **et** mûres : la libération par contre-sandwich reste possible dès le tour suivant la prise.
6. **Une seule pièce retirée par tour** : le drapeau interne `retire` le garantit. Avec trois marques mûres, le retrait est donc choisi aux deux premiers tours du propriétaire (suivi de son coup normal) et automatique au troisième, soit une pièce enlevée par tour.
   - S'il y a **une seule** marque valide, le retrait est automatique **au début du tour du propriétaire, avant son coup** (appliqué à la fin du coup de l'adversaire, après le changement de trait) : la case est déjà vide quand le joueur reçoit la main.
   - S'il y en a **deux ou plus**, `coups!` ne propose **que** des coups `{type: "retrait", x, y}` — un par pièce éligible. Jouer un tel coup retire la pièce **sans changer le trait** (c'est la suite du tour du joueur) et positionne `retire`. Les marques restantes attendront le tour suivant du joueur.
   - Dans les deux cas, `jouer` remet `retire` à faux au moment du changement de trait, puis le lève si le retrait automatique a eu lieu : le joueur joue alors son coup normal, et la pièce suivante ne partira qu'à son prochain tour.
7. Un retrait est un coup à part entière : il est poussé sur la pile d'annulation et annulable par `annuler!`.
8. Le compteur de nul `demi_sans_capture` n'est remis à zéro que par le coup de jeu qui déclenche une capture (retrait automatique compris) ; un coup `{type: "retrait", ...}` rend plus tôt et ne touche pas au compteur.

## 5. Libération (« annulation » d'une capture)

`liberer!` est appelé au début de `jouer` (avant tout coup) et après chaque coup : toute pièce encore marquée dont l'encerclement **n'est plus réellement formé** redevient active (code `t + 2` → `t`, `@src[i]` vidé).

Concrètement : si le propriétaire de la pièce marquée arrive, à son tour, à prendre en sandwich l'un des deux encercleurs — avec d'autres pièces que la pièce marquée elle-même, qui n'encercle pas — l'encerclement est brisé et la pièce redevient jouable.

Les marques « héritées » (`@src[i] == "j"`, issues de l'ancien régime de capture par saut dans une sauvegarde `LATRUN 1` antérieure) ne sont **jamais** libérées.

## 6. Fin de partie

`fin!` ne s'applique qu'en phase 2 (renvoie `nil` en phase 1). La partie est finie quand :

1. un joueur est réduit à **une seule pièce ou moins** (`raison_fin` = `"une seule piece"`) ;
2. le joueur au trait n'a **aucun coup légal** (`raison_fin` = `"aucun coup"`) ;
3. **60 demi-coups consécutifs sans capture** en phase 2 (`raison_fin` = `"nul"`) ; le seuil est le paramètre `nul_apres` de `Latrunculorum.nouveau {nul_apres: n}`, défaut 60.

Le gagnant est celui qui a **le plus de pièces** ; égalité = nul. Les pièces **marquées encore sur le plateau comptent pour leur camp** dans ce décompte (codes 3 et 4), tandis que la condition « une seule pièce ou moins » du point 1 s'apprécie sur les seules pièces actives. `fin!` renvoie `MAT` / `-MAT` / `0` du point de vue du joueur au trait, `vainqueur!` donne `nil | 1 | 2 | "nul"`, et `raison_fin!` donne la raison ci-dessus. L'abandon est une action d'interface, pas du moteur.

## 7. Interface attendue (`ai_latrunculorum.moon`)

Coup :

- `{type: "placement", x, y}` — phase 1 ;
- `{type: "tour", depart: {x, y}, chemin: {{x, y}}, saute: {x, y}?}` — phase 2 ; `chemin` ne contient qu'une case (pas d'enchaînement) et `saute` n'est présent que pour un saut ;
- `{type: "retrait", x, y}` — retrait différé d'une pièce marquée de son propriétaire.

API : `Latrunculorum.nouveau {nul_apres: n}`, `jeu\coups!`, `jeu\coups_tactiques!`, `jeu\jouer coup`, `jeu\annuler!`, `jeu\pieces_a_retirer!`, `jeu\marques_valides!`, `jeu\vainqueur!`, `jeu\raison_fin!`, `jeu\vers_clics coup`, `jeu\exporter!` / `Latrunculorum.importer chaine`.

Représentation interne : tableau `b[64]` indexé `(y - 1) * 8 + x`, codes `0` vide, `1` blanc actif, `2` noir actif, `3` blanc marqué, `4` noir marqué ; `@src[i]` vaut `"e"` (marque fraîche), `"m"` (marque mûre) ou `"j"` (héritage d'un ancien saut).

## 8. Format de sauvegarde `LATRUN 1`

Texte produit par `exporter!`, relu par `Latrunculorum.importer`, une ligne par champ :

```
LATRUN 1
trait <1|2>
phase <1|2>
pp <pièces posées blancs> <pièces posées noirs>
demi <demi-coups consécutifs sans capture>
nul_apres <seuil de nul>
retire <0|1>
raison <raison de fin, ou ->
b <64 cases, séparées par des espaces>
src <64 caractères, un par case>
pile <nombre d'instantanés d'annulation>
```

- La ligne **`retire`** est le drapeau « une pièce déjà retirée pendant ce tour » (§4.5) ; elle est aussi présente dans chaque instantané `s …`, juste avant `raison`.
- `src` code l'origine et l'âge des marques : `-` vide, `e` marque fraîche, `m` marque mûre, `j` héritage de l'ancien saut. Une sauvegarde antérieure ne contient que `-`, `e` et `j` ; son `e` se relit comme une marque fraîche (retrait repoussé d'un tour), ce qui est acceptable.
- Les instantanés d'annulation suivent, chacun sur une ligne `s <64 cases> <trait> <phase> <pp1> <pp2> <demi> <h1> <h2> <src64> <retire> <raison>`. Une ligne `s` plus ancienne, sans le champ `retire`, se relit avec `retire` à faux.
- Une sauvegarde écrite avant l'ajout de `retire` reste lisible : le champ manquant est interprété à `0`, et la raison est décalée d'un mot.

### Hachage

`recalculer_hachage!` fait le XOR de `ZB[i][v]` (les deux premières valeurs) pour chaque case non vide, plus `ZS[2][1]` quand les Noirs sont au trait. Il **XOR en plus `ZB[i][5]`** (la 5ᵉ valeur de la case, libre) pour toute marque **mûre** (`"m"` ou `"j"`) : deux positions au même plateau mais dont une marque est fraîche et l'autre mûre — donc avec des règles de retrait différentes — doivent avoir des hachages différents, sinon la recherche (`bg_search`) les confondrait et prendrait la immature pour une répétition. L'aller-retour `jouer` / `annuler` restitue les deux : l'instantané mémorise `h1`, `h2`, `src` et `retire`.

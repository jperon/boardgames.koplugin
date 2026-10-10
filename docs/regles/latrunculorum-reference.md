# Latrunculorum — règles de référence du moteur

Source d'autorité : `Latrunculorum.md` (latin) du plugin, sections citées entre crochets. Le module `latrunculorum.moon` et `board_games_latrunculorum.moon` ne font **pas** autorité : le premier ne déclenche jamais le retrait différé (aucun appel à `remove_captured_piece`), compte les pièces marquées de façon asymétrique (11/12 contre 22) et laisse les pièces prises bloquer indéfiniment. Il sert seulement à connaître la disposition de départ, le nombre de pièces et les conventions de coordonnées (x = colonne, y = ligne, 1-indexées, plateau 8×8, les Blancs commencent).

## 1. Phases [Phases Ludi]

1. **Placement** : les joueurs posent à tour de rôle une pièce, Blancs d'abord, jusqu'à ce que chacun ait posé toutes ses pièces (nombre et zone de pose : ceux de `latrunculorum.moon` `commencer`/`placer_piece_phase1`, l.42-105). Aucune capture en phase 1.
2. **Déplacements et captures** ensuite.

## 2. Mouvements [Regulae Motionum]

- Simple : une case orthogonale vers une case vide.
- Saut : par-dessus une pièce (alliée ou adverse) orthogonalement adjacente vers la case vide juste derrière ; sauter une pièce adverse la **capture** ; sauter une alliée ne capture pas. Les sauts s'enchaînent (multi-sauts, avec ou sans capture) depuis la case d'arrivée ; l'enchaînement peut s'arrêter n'importe où (DÉCISION : le md n'impose pas la capture maximale).
- Une seule pièce est déplacée par tour (« Una sola figura per turnum moveri potest »).
- **Capture forcée** : si au moins un saut capturant existe pour le joueur, seuls les sauts sont jouables (comportement de `latrunculorum.moon:163-170`, conservé car le md ne le contredit pas).

## 3. Captures [Regulae Capturae]

- **Par encerclement** : une pièce adverse est capturée quand deux pièces du capteur l'encadrent orthogonalement, sur deux côtés opposés.
- **En coin** : une pièce dans un coin du plateau est capturée par deux pièces orthogonalement adjacentes à elle (les deux cases voisines du coin).
- **Par saut** : la pièce sautée est capturée même si elle n'est pas encerclée.
- **Entre deux ennemis** : une pièce qui *se déplace* (sans sauter) entre deux pièces adverses n'est **pas** capturée [Impedimentum].
- **Libération** : si une des pièces qui encerclaient est elle-même capturée, la pièce encerclée est libre (l'encerclement est réévalué : une pièce marquée capturée n'encercle plus).
- Un encerclement ne se déclenche que pour le joueur qui vient de jouer (c'est lui qui capture).

## 4. Pièces capturées : marquage puis retrait différé [Figurinae Captae Immobiles, Remotio Figurinarum Captarum]

C'est le cœur de la demande : le moteur **représente fidèlement le retrait différé**.

1. À la fin du tour de A, les pièces de B capturées sont **marquées** (`capturee = vrai`) mais restent sur le plateau.
2. Pendant la fin du tour de A (dont les sauts enchaînés) : une pièce marquée **n'est plus mobile**, **ne peut ni capturer, ni encercler, ni être sautée de nouveau** ; elle occupe encore sa case (on ne peut pas y atterrir) jusqu'à son retrait.
3. Au début du tour de B, **avant tout coup**, B retire ses pièces marquées. Dans le moteur : les pièces marquées du joueur au trait sont traitées comme des cases **vides** pour générer ses coups, évaluer la fin de partie et compter ses pièces ; l'état conserve les marques jusqu'à ce que B joue, puis le coup de B les retire (opération annulable par `annuler!`).
4. `jeu\pieces_a_retirer!` renvoie les cases marquées du joueur au trait (pour que l'interface les affiche puis les retire).
5. Les marques font partie du hachage.

## 5. Fin de partie [Finis Ludi, Victoria]

Après le retrait différé, au début du tour d'un joueur, la partie est finie si :
1. il est réduit à **une seule pièce** (ou moins) ;
2. il n'a **aucun coup légal** (déplacement, saut) — en phase 2 ;
3. il **abandonne** (action de l'interface, pas du moteur).

Le gagnant est celui qui a **le plus de pièces** (égalité = nul). `fin!` renvoie `MAT`/`-MAT`/`0` du point de vue du joueur au trait ; `jeu\vainqueur!` donne `nil | 1 | 2 | "nul"` et `raison_fin!`.
DÉCISION (nul) : sans règle dans le md, nul après 60 demi-coups consécutifs sans capture en phase 2 (paramètre `nul_apres`).

## 6. Interface exigée (`ai_latrunculorum.moon`)

Contrat de recherche (voir le plan) plus `Latrunculorum.nouveau {nul_apres: n}`, `jeu\pieces_a_retirer!`, `jeu\vainqueur!`, `jeu\raison_fin!`, `jeu\vers_clics coup`. Coup : placement `{type:"placement", x, y}` ou tour `{type:"tour", depart, chemin, prises}`.

Chaque règle a un test nommé d'après son titre latin, construit à la main, avec la phrase du md en commentaire (notamment : pièce marquée immobile et non sautable dans l'enchaînement, retrait au tour suivant, libération par capture d'un encercleur, capture en coin, pas de capture entre deux ennemis par simple mouvement).

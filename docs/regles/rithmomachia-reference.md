# Rithmomachie — règles de référence du moteur

Sources (dans l'ordre d'autorité) :

1. **[D&G]** Durnil & Guardia, *Rithmomachia: An Academic Proposal of Rules*, Espacio Matemático 2(2), 2021, pp. 130-143 (d'après Lever & Fulke 1563, appendice de Moyer, *The Philosophers' Game*, 2001). Texte intégral extrait du PDF ; les numéros de section ci-dessous sont les siens.
2. **[MD]** `Rithmomachia.md` du plugin (traité de Boissière, 1556, résumé).
3. **[CSV]** `rithmomachia.csv`, lu au chargement par `ai_rithmomachia.moon` (l'ancien moteur `rithmomachia.moon` a été supprimé ; le CSV est la seule copie de la disposition) : **seule autorité pour la disposition initiale et les étages des pyramides**. Le plateau a 8 colonnes × 16 lignes ; les cellules des pyramides portent elles-mêmes leurs étages, dans l'ordre du jeu : `BP(R1 R4 T9 T16 C25 C36)` pour le camp B du CSV (somme 91) et `NP(R16 T25 T36 C49 C64)` pour le camp N (somme 190). **Attention aux noms** : [MD] appelle « Noirs » le camp B et « Blancs » le camp N, alors que le moteur numérote B = BLANC = 1 et N = NOIR = 2 ; le code identifie donc les camps par la lettre du CSV (et le numéro du moteur), jamais par le nom du traité. Le trait initial est NOIR (2), conformément à §3.

Le moteur implémente **tout ce qui suit**. Là où les sources divergent, la décision est notée « DÉCISION » ; elle est reprise en commentaire dans le code avec sa justification.

## 1. Pièces et mouvements [D&G §4]

- Mouvement **régulier** = en ligne droite, sans sauter. Seuls les mouvements réguliers capturent.
- Mouvement **irrégulier** = régulier + un décalage perpendiculaire ; il peut sauter ; il ne capture jamais (il sert à fuir).
- Rond : exactement 1 case en diagonale (régulier) ; pas d'irrégulier. Triangle : exactement 2 cases orthogonales ; irrégulier = saut de cavalier (2+1). Carré : exactement 3 cases orthogonales ; irrégulier = 3+1.
- Pyramide : se déplace et capture comme un carré, un triangle ou un rond (union des mouvements de ses étages restants). Pyramides initiales [CSV] : camp B (appelé « Noirs » par [MD]) = R1, R4, T9, T16, C25, C36 (91, 6 étages) ; camp N (« Blancs » par [MD]) = R16, T25, T36, C49, C64 (190, 5 étages). Ces listes sont lues dans le CSV, jamais codées en dur.
- DÉCISION : « exactement n cases » (aucun saut pour un mouvement régulier) ; une case d'arrivée doit être libre.

## 2. Captures [D&G §5] — une capture n'est faite que par la pièce sélectionnée, **avant** son déplacement (depuis sa case actuelle) ou **après** un déplacement **régulier** (voir §3)

**Captures FACULTATIVES.** DÉCISION (comportement de l'ancien plugin `rithmomachie.koplugin`, aucune obligation dans les sources) : le joueur prend **n'importe quel sous-ensemble** des victimes légales, y compris aucune ; pour une pyramide : rien, en bloc, ou un étage (au plus une option par case de victime). Aucune capture n'est jamais faite automatiquement par l'interface.

Notation : pour une pièce `P` posée sur une case, « à un mouvement régulier de `V` » signifie : `V` se trouve à exactement la portée régulière de `P` (1 en diagonale pour un rond, 2/3 orthogonalement pour triangle/carré), cases intermédiaires **vides** ; une pyramide utilise la portée de n'importe lequel de ses étages.

1. **Rencontre** (§5.1) : après le mouvement, `P` est à un mouvement régulier de `V` et `valeur(P) == valeur(V)`.
2. **Embûche** (§5.2) : deux pièces alliées `P1`, `P2` (dont celle qui vient de bouger) sont chacune à un mouvement régulier de `V`, et `valeur(V)` = `P1+P2`, `|P1-P2|`, `P1*P2` ou `P1/P2` (ou `P2/P1`, quotient entier).
3. **Assaut** (§5.3) : `P` et `V` sont alignées (ligne, colonne ou diagonale), `d` = nombre de cases **vides** entre elles (`d >= 1`, toutes vides) ; capture si `valeur(P)*d == valeur(V)` ou `valeur(V)*d == valeur(P)`. Seuls produit et quotient.
4. **Puissance / racine** (§5.4) : même alignement, `d` cases vides entre elles ; capture si `valeur(P)^d == valeur(V)` ou `valeur(V)^d == valeur(P)`. DÉCISION : la valeur 1 est exclue de la puissance (1^d = 1 serait vrai pour tout `d`) — c'est un défaut du code existant (`log(x,1)`), pas une règle.
5. **Progression** (§5.5) : deux pièces alliées `P1`, `P2`, chacune à un mouvement régulier de `V`, et les trois valeurs forment, dans un ordre quelconque, une progression arithmétique, géométrique ou harmonique (`b = 2ac/(a+c)` pour les termes extrêmes `a`,`c` et le milieu `b`).
6. **Encerclement** (§5.6) : une pièce adverse qui ne peut effectuer **aucun** mouvement, régulier ou irrégulier, dans aucune direction **du fait des pièces du capteur** (« due to the placement of the capturing pieces » ; le bord du plateau peut compléter) est capturée. Évalué pour les pièces adverses après chaque tour du joueur. DÉCISION : une pièce bloquée (même en partie) par ses **propres alliées** n'est **pas** encerclée — sinon la position initiale, serrée, perdait des pièces dès le premier coup (bug corrigé).
7. **Captures multiples** (§5.8) : tout ce qui est capturable l'est dans le même tour (au choix du joueur, cf. captures facultatives).
8. Une pièce capturée est **retirée** du plateau (§5) et rejoint la réserve du capteur (voir §4 retour de pièce).
9. **Pyramide victime** [MD §4] : capturée **en bloc** (valeur = somme de ses étages restants) ou **étage par étage** (la valeur de l'étage est utilisée, l'étage est retiré). Si plusieurs lectures sont possibles pour la même victime, chaque choix est un **coup distinct** (le moteur de recherche choisit ; l'interface propose un dialogue « toute la pyramide » / « étage X »). Un étage capturé rejoint la réserve comme pièce individuelle.
10. **Livraison innocente** (§5.7) : **non implémentée** (sert à rattraper un oubli humain ; hors périmètre, à documenter en tête du fichier).

## 3. Tour de jeu

Un tour = **soit** (a) un mouvement avec captures facultatives, **soit** (b) un retour de pièce (§4).

Déroulé de (a) (DÉCISION, d'après l'ancien plugin `rithmomachie.koplugin`, désormais **vérifié**) :
1. **Captures avant** (facultatives) : la pièce sélectionnée capture, **depuis sa case actuelle**, des pièces qu'elle menace selon §2 (rencontre, embûche, assaut, puissance, progression).
2. S'il y a eu au moins une capture avant : la pièce passe sur une case **relais** libérée par l'une de ces captures (choix du joueur s'il y en a plusieurs), puis fait un mouvement **régulier uniquement** du relais vers l'arrivée.
   Sans capture avant : mouvement régulier ou irrégulier depuis la case de départ.
3. **Captures après** (facultatives) depuis l'arrivée, seulement si le mouvement est régulier.
4. Encerclement (§2.6) évalué en fin de tour.

Interface : toucher une victime proposée la sélectionne, la retoucher l'annule ; toucher sa propre pièce valide la phase.

## 3 bis. Vérifications désactivables

Comme aux échecs (`board_games_chess.moon`), une bascule « Sans vérification » (`jeu.sans_verification`, **faux par défaut**, remis à faux à chaque nouvelle partie, mémorisé dans les réglages KOReader, ligne d'état « Vérifications activées / désactivées ») permet aux joueurs expérimentés de contourner un éventuel bug des règles : toute pièce adverse peut être capturée (avant/après), toute case libre est une destination, et `coup_legal` accepte tout coup bien formé. La machine et les conditions de victoire doivent continuer de fonctionner.

## 4. Retour de pièce / réversibilité [D&G §5.9, MD §4]

Un joueur peut, à la place d'un mouvement, prendre une pièce qu'il a capturée (de sa réserve), la retourner à sa couleur et la poser sur **n'importe quelle case libre de sa moitié de plateau** (y de 1 à 8 pour les Blancs, 9 à 16 pour les Noirs). Ce coup prend le tour. Le retour **ne peut provoquer aucune capture** (même si la pièce posée est en position de capturer au tour suivant). Les pièces retournées participent ensuite normalement (y compris comme victimes et comme cibles de victoires). Un étage de pyramide retourné redevient une pièce simple de la nouvelle couleur.

## 5. Victoires — **au choix des joueurs, avant la partie** [D&G §6, MD §5]

La configuration est une table `victoires`. La partie s'arrête dès qu'une condition **activée** est remplie par un joueur (ou les deux : priorité au joueur qui vient de jouer).

| Clé | Condition [source] | Paramètres (défaut) |
|---|---|---|
| `bonis` | somme des valeurs des pièces **capturées** ≥ seuil [D&G §6 de bonis] | `seuil` (100) |
| `corpore` | nombre de pièces capturées ≥ seuil [de corpore] | `seuil` (8) |
| `lite` | somme des valeurs capturées ≥ `seuil` **avec au plus** `chiffres` chiffres (total des chiffres décimaux des valeurs des pièces capturées retenues) [de lite] | `seuil` (150), `chiffres` (4) |
| `honore` | somme ≥ `seuil` avec au plus `pieces` pièces [de honore] | `seuil` (100), `pieces` (2) |
| `honore_lite` | combinaison de `lite` et `honore` [de honore litique] | `seuil`, `chiffres`, `pieces` |
| `proces` | alias de `lite` (le MD l'appelle « de procès ») | idem |
| `pyramide` | capture de la pyramide adverse (en bloc ou dernier étage) [MD §5 propres] | — |
| `magna` | 3 pièces à soi dans la moitié adverse, valeurs en progression (arithmétique, géométrique ou harmonique, ordre indifférent), disposées selon la géométrie ci-dessous [D&G §6] | `geometrie` (vrai) |
| `superieure` | 4 pièces dans la moitié adverse, dont un sous-ensemble de 3 forme une progression et un autre sous-ensemble de 3 en forme une **autre** (type différent) | idem |
| `excellentissima` | 4 pièces dans la moitié adverse formant les **trois** types de progressions avec des sous-ensembles de 3 différents | idem |

- **Géométrie des pièces en progression** [D&G §6] : 3 pièces : alignées sur une ligne/colonne/diagonale, ou formant un triangle rectangle (côtés axiaux) ; 4 pièces : alignées, ou rectangle/parallélogramme. DÉCISION : alignement sans contrainte de contiguïté (la source n'en impose pas) ; `geometrie=false` désactive la contrainte de forme (seule la moitié adverse reste exigée).
- **« Capturées »** compte les pièces capturées **par le joueur** (y compris les étages), même si elles ont ensuite été retournées et réintroduites.
- DÉCISION (nul) : sans règle dans les sources, la partie est **nulle** après `nul_apres` demi-coups consécutifs sans capture ni retour de pièce (défaut 100), ou si le joueur au trait n'a aucun coup (match nul, pas défaite).
- Au moins une condition doit être activée ; défaut si aucune n'est donnée : `{bonis: {seuil: 100}}`, le choix le plus courant [D&G §7].

## 6. Interface exigée du moteur (`ai_rithmomachia.moon`)

Contrat de recherche (voir le plan) **plus** :
`Rithmomachia.nouveau {victoires: {...}, nul_apres: n}` ; `jeu.reserve` (pièces capturées par joueur) ; `jeu\vainqueur!` → `nil | 1 | 2 | "nul"` avec `jeu\raison_fin!` (clé de victoire) ; `jeu\coups_reguliers_depuis case` (pour que l'interface montre les cases) ; chaque coup est une table immuable `{type: "mouvement"|"retour", depart, arrivee, victimes: {{pos: {x, y}, etage: nil|k}...}, victimes_avant: {...même forme...}, relais: {x, y}|nil, choix: {...}}` (`victimes_avant` vide et `relais` nil par défaut).

API utilisée par l'interface (tout ce qui suit respecte `jeu.sans_verification`) :
- `jeu\captures_avant(case)` → options `{pos, etage}` capturables depuis la case actuelle (pyramide : `etage=nil` en bloc + une option par étage) ;
- `jeu\destinations(case, relais, victimes_avant)` → `{x, y, regulier}` ; avec `relais`, mouvements réguliers seulement depuis le relais, les cases des `victimes_avant` étant considérées vides ;
- `jeu\captures_apres(depart, arrivee, victimes_avant, relais)` → options légales après le mouvement (vide si irrégulier) ;
- `jeu\coup_legal(coup)` → booléen ; `jeu\jouer(coup)`, `jeu\annuler!`.
`coups!` (recherche) génère le coup sans victime, les combinaisons maximales, et les captures avant (relais sur la case d'une victime avant, puis mouvement régulier), hors mode sans vérification.

Chaque règle ci-dessus a **au moins un test** nommé d'après sa section (`§5.3 assaut : …`), construit à la main sur un plateau minimal, et cite la phrase de la source.

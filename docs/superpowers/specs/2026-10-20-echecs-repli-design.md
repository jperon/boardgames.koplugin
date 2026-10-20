# Échecs : moteur de repli sans Stockfish — conception

Date : 2026-10-20. Statut : **proposé** — les décisions de recherche et de
représentation sont tranchées ; les chiffres de force et de vitesse restent à
MESURER (§6).

Toutes les références `fichier:ligne` sont relatives à
`/home/jp/programmes/liseuse/koreader/custom_plugins/boardgames.koplugin/`.

## 1. Contexte et objectif

Les échecs sont le seul jeu du plugin dont l'adversaire est un binaire externe :
Stockfish 11, piloté en UCI par `bg_uci.moon`, `adversaire_uci.moon` et
`bg_eval_uci.moon`. Le `def` de `board_games_chess.moon` ne propose « un
joueur » que si le binaire est trouvé (`board_games_chess.moon:501`,
`machine_possible: -> Uci.localiser_binaire! != nil`, cf.
`bg_uci.moon:470`), et le contrôleur retombe sur un **stub inerte** quand le
moteur ne démarre pas (`board_games_chess.moon:810-820` : « Controleur UCI
(Stockfish) ; repli inerte si le moteur ne demarre pas », `stub.reflechir =
(position, rappel) => rappel nil`).

Conséquence actuelle : sans Stockfish (installation ratée, architecture non
couverte, binaire supprimé après une mise à jour), il n'y a **aucun
adversaire** ; le texte d'état dit seulement « Moteur Stockfish introuvable :
partie à deux joueurs possible. » (`board_games_chess.moon:759`).

Objectif : un moteur d'échecs **de repli**, en MoonScript pur, qui joue un coup
légal et raisonnablement fort (cible ~1600-1900 Elo sur Kobo, ~2000 sur
Android — ordre de grandeur à mesurer), réglé par la **même échelle Elo** que
Stockfish dans l'interface : `Ouverture.echelle_elo`, 1350..2850 par pas de 50,
défaut 1800 (`bg_ouverture.moon:38`), que `bg_uci.niveau` traduit en
`UCI_LimitStrength` + `UCI_Elo` (`bg_uci.moon:249`). L'utilisateur ne doit pas
voir deux échelles de difficulté selon le moteur réellement présent.

Non-objectifs :

- **Pas de NNUE, pas de réseau, pas de table de hachage persistante** : le
  moteur doit rester quelques centaines de lignes de MoonScript, charger
  instantanément sur une liseuse et ne rien écrire sur la carte SD.
- **Pas de livre d'ouverture propre.** Vérifié : il n'existe aucun livre
  d'ouvertures dans le dépôt (`grep -rn 'livre\|Livre\|book' *.moon` ne rend
  qu'un commentaire sans rapport dans `bg_eval_fork.moon:10`) ; `bg_ouverture.moon`
  est le module de *configuration et de reprise* des parties, pas un livre. Un
  livre minimal (les 6-10 premiers coups) est donc **hors périmètre** ; le
  bruit d'évaluation (§6) suffit à varier les débuts.
- Pas de remplacement de Stockfish quand il est présent : le repli ne sert que
  de secours (et, éventuellement, de moteur « interne » choisi à la main).
- Pas de nouvelle ressource graphique, pas d'écran nouveau.
- Pas d'analyse de partie dans un premier temps (§7.4).

## 2. Options considérées et décision

### 2.1 Adaptateur `bg_search` (retenu)

`bg_search.moon` est déjà le moteur commun de la rithmomachie, des dames, de
l'Othello, du Go et du latrunculorum : negamax alpha-bêta,
approfondissement itératif, table de transposition, PVS, fenêtres
d'aspiration, coups tueurs + historique, quiétude (≤ 6 plis, `QMAX`),
exécution par tranches et limites de temps (`bg_search.moon:1-31`,
`:327` `negamax`, `:412` `quiescence`). Le contrat est documenté en tête
(`bg_search.moon:12-21`) : `coups`, `jouer`, `annuler`, `fin`, `evaluer`,
`hachage` obligatoires ; `ordre`, `calme`, `coups_tactiques` optionnels
(`bg_search.moon:16-21`). `adversaire.moon` fait le lien avec l'UI par
tranches (`adversaire.moon:39` `nouveau`, `:76` `reflechir`, `:100`
`avancer_tranche`).

Il suffit donc d'écrire **un adaptateur** `ai_echecs.moon`, sur le modèle
d'`ai_checkers.moon` (représentation compacte + `evaluer`/`ordre`/`hachage`,
`ai_checkers.moon:170` `nouveau`, `:219` `depuis_jeu`, `:493` `fin`, `:519`
`evaluer`, `:544` `hachage`, `:546` `ordre`). Coût : ~700-900 lignes, aucun
changement de `bg_search` pour démarrer.

Point de vigilance déjà visible dans `ai_checkers.fin` (`ai_checkers.moon:493`) :
`fin` est appelé à **chaque** nœud de `negamax` (`bg_search.moon:331`) et de
`quiescence` (`bg_search.moon:417`), donc il doit être bon marché — voir §3.5.

### 2.2 Portage de sunfish.lua (écarté, mais réutilisé comme référence)

<https://github.com/soumith/sunfish.lua> — **faits vérifiés le 2026-10-20**
(API GitHub + fichier brut) : 599 lignes, **1 seul commit**
(2015-09-11, « works »), dépôt réduit à `README.md` + `sunfish.lua`,
**aucun fichier de licence** (l'API GitHub rend `license: null`), mais
l'en-tête du fichier déclare « Code License: BSD » (`sunfish.lua:3`). C'est un portage de Sunfish Python.
Raisons du rejet :

- **Pas d'UCI** : le programme lit ses coups sur la console (`io.read`,
  `sunfish.lua:553`, dans `main`) ; il faudrait réécrire toute l'entrée/sortie.
- **Plateau en CHAÎNE de 120 caractères**, réécrit par `put`, et position
  **retournée** à chaque changement de camp (`swapcase(self.board:reverse())`,
  `sunfish.lua:233` ; `swapcase` défini `sunfish.lua:147`) : deux allocations
  de 120 octets par pli, plus le retournement complet. Sous LuaJIT sur ARM
  c'est exactement ce que la recherche ne peut pas se permettre.
- **Promotion en dame seulement** (`board = put(board, j, 'Q')`,
  `sunfish.lua:266-267` : aucune autre pièce, aucun choix) ; **coups
  pseudo-légaux** (rien n'interdit de prendre le roi) ; **pas de règle des
  50 coups ni de répétition** ; recherche « Iterative deepening MTD-bi »
  (`sunfish.lua:438`) **sans quiétude** ; budget `NODES_SEARCHED = 1e4`
  (`sunfish.lua:9`) ; **bloquant** (boucle `while true` de `main`).
- Un « drop-in » UCI en processus fils serait possible sur Kobo (KOReader y est
  lancé par un exécutable `luajit`) mais **pas sur Android** (LuaJIT embarqué
  via `luajit-launcher`, pas d'exécutable à lancer) : deux comportements pour
  un même jeu, refusé.

**Licences (correction importante)** : le Sunfish Python actuel
(<https://github.com/thomasahle/sunfish>) est sous **GPL-3.0**
(`LICENSE.md` : « GNU GENERAL PUBLIC LICENSE Version 3 »), **pas BSD**. Comme
le plugin est un dérivé de KOReader (AGPL-3.0), la compatibilité ne pose pas
de problème *à condition* de le dire : en-tête de `ai_echecs.moon` mentionnant
Sunfish (GPL-3.0, Thomas Ahle) et redistribution sous la même licence que le
reste du plugin. Le portage `sunfish.lua`, lui, ne se déclare BSD que par son en-tête
(`sunfish.lua:3`), sans fichier de licence : on n'en copie pas le code, seulement des **constantes
numériques** (tables pièce-case, valeurs de pièces) et l'idée de la
génération 10×12, réécrite sur tableaux (§3, §4).

### 2.3 Moteur UCI en processus fils (écarté)

Lancer un interpréteur Lua en sous-processus pour parler UCI au portage serait
possible sur Kobo, impossible sur Android (cf. 2.2), et coûterait un fork par
coup. Écarté. À noter : `bg_eval_fork.moon` sait déjà forker un calcul, mais
pour *isoler* un calcul, pas pour héberger un moteur qui devrait garder son
état entre les coups.

## 3. Architecture

Nouveau module **`ai_echecs.moon`** (pur, aucun `require` de KOReader, comme
`ai_checkers.moon`). Un seul fichier, sans dépendance nouvelle hors `bit` et
`zobrist` (déjà utilisés : `ai_checkers.moon:38-39`, `zobrist.moon:1-13`).

| Élément | Décision |
|---|---|
| Représentation | **tableau plat 10×12** (`board[0..119]`), cases utiles 21..98, sentinelle `bord = -1` |
| Codage des pièces | entiers : 1..6 = P C F T D R blancs, 9..14 = mêmes pièces noires (bit 8 = noir), 0 = vide |
| Codage d'un coup | entier `from * 1024 + to * 8 + code` (§3.3) |
| Trait | `@trait` = 1 (blancs) / 2 (noirs) ; `couleur(p) = p > 8 and 2 or 1` |
| État | `@trait`, `@roques` (4 bits KQkq), `@ep` (case 0x… ou nil), `@demi_coups` (compteur 50 coups), `@plein_coups`, `@h1 @h2` (Zobrist), `@histo_h` (pile des hachages) |
| Annulation | pile plate `@pile` d'instantanés d'arêtes (coup, pièce prise, roques, ep, demi_coups, h1, h2) ; `jouer`/`annuler` équilibrés, obligatoire pour `bg_search` |
| Génération | pseudo-légale par offsets, puis **filtre de légalité** : on joue, on teste `roi_attaque!`, on annule |
| Hachage | Zobrist incrémental, **deux mots 32 bits** (`h1, h2`) comme l'exige `bg_search.moon:340` |

**10×12 plutôt que 0x88** : les tables pièce-case de Sunfish font exactement
120 entrées, indexées avec `a1 = 91` (vérifié : `sunfish.py`, ligne
`A1, H1, A8, H8 = 91, 98, 21, 28`), et `Zobrist.table(120, n_etats)`
(`zobrist.moon:11`) accepte directement l'index de case. L'avantage de 0x88 (un seul `band(case, 0x88)`
pour détecter la sortie) serait réel, mais imposerait de remapper les deux
tables et les clés Zobrist ; en 10×12 la détection est un simple test de
sentinelle (`board[c] < 0`), aussi rapide, et les rangées restent contiguës
(`band(c - from, …)` inutile). Décision : **10×12**, cohérente avec la
référence dont on reprend les tables.

### 3.1 Correspondance avec les repères existants

`bg_echecs.moon` utilise `{x, y}` avec `x = 1..8` pour `a..h` et `y = 1` pour
la rangée 8 (`bg_echecs.moon:35-45` ; voir la description de `coups_uci.moon`
en tête). Le journal de la partie est une liste de coups **UCI**
(`board_games_chess.moon:198`, `:626`). Conversions (arithmétique vérifiée
sur les quatre coins ; à revalider au codage par un test) :

- `bg_echecs` → 10×12 : `case = 10 * (y + 1) + x` (`a8 = 21`, `a1 = 91`,
  `h8 = 28`, `h1 = 98`).
- 10×12 → UCI : `fichier = case % 10`, `rangee = 10 - case // 10`, d'où
  `"#{char(96 + fichier)}#{rangee}"`.
- On réutilise `CoupsUci.case_depuis_uci` (`coups_uci.moon:31`) et
  `CoupsUci.uci_depuis_case` (`coups_uci.moon:39`) pour ne pas dupliquer la
  validation de chaîne ; `CoupsUci.vers_uci` (`:48`) et `CoupsUci.appliquer`
  (`:99`) restent la voie d'entrée de l'UI.

### 3.2 API publique du module

```moonscript
AiEchecs.MAT = 1000000

-- opts : {fen: "..."} ou {uci: {"e2e4", ...}} (rejoués depuis la position
-- initiale) ou {historique: ...} ; défaut : position initiale.
AiEchecs.nouveau = (opts) ->
AiEchecs.depuis_uci = (liste_uci) ->         -- rejoue un journal UCI
AiEchecs.depuis_jeu = (jeu) ->               -- depuis bg_echecs (oracle/test)

-- Contrat bg_search (appelées en méthode : jeu\coups!, jeu\jouer c, ...)
AiEchecs.coups = =>                          -- coups LÉGAUX (entiers)
AiEchecs.coups_tactiques = =>                -- captures + promotions (légaux)
AiEchecs.jouer = (coup) =>
AiEchecs.annuler = =>
AiEchecs.evaluer = =>                        -- score du camp AU TRAIT, centipions
AiEchecs.hachage = => @h1, @h2               -- deux mots 32 bits
AiEchecs.fin = =>                            -- nil | ±MAT | 0 (cf. §3.5)
AiEchecs.ordre = (coup) =>                   -- MVV-LVA, plus grand = d'abord

-- Aides internes rendues publiques (tests, spéciaux, `fin` bon marché)
AiEchecs.existe_coup_legal = =>              -- arrêt au PREMIER coup légal
AiEchecs.en_echec = =>                       -- le camp au trait est-il en échec ?

-- Hors contrat (UI, tests, calibration)
AiEchecs.fen = =>                            -- FEN complet de la position
AiEchecs.coups_uci = =>                      -- liste UCI des coups légaux
AiEchecs.uci = (coup) ->                     -- coup entier -> "e2e4" / "e7e8q"
AiEchecs.coup_depuis_uci = (s) ->            -- "e2e4" -> coup entier de CETTE position
AiEchecs.materiel = =>                       -- {1: valeur, 2: valeur} (analyse)
AiEchecs.pour_elo = (elo) ->                 -- table §6.1 : {profondeur, temps, bruit}
```

`depuis_jeu` sert aux tests et à la visionneuse ; l'UI, elle, part du journal
UCI (`def.position_ia` rend `{coups_uci: coups_uci, fen: nil}`,
`board_games_chess.moon:772`) — le contrôleur de repli rejoue donc ce journal
sur une instance neuve, ce qui coûte O(n) coups par réflexion, négligeable.

### 3.3 Codage d'un coup

```moonscript
coup = from * 1024 + to * 8 + code   -- from, to dans 21..98
-- code : 0 calme | 1 double pas | 2 prise en passant | 3 roque
--        4 dame | 5 tour | 6 fou | 7 cavalier (promotion)
from  = coup // 1024
to    = (coup // 8) % 128
code  = coup % 8
```

Pas de table de coup allouée dans la recherche : un entier est une clé
valable pour `@histe` et `@killers` de `bg_search` (`bg_search.moon:380-390`),
comme les entiers de `ai_checkers`/`ai_othello`. La pièce prise n'est pas
codée : elle se lit sur le plateau (`board[to]`, ou `board[to ± 10]` pour une
prise en passant), ce qui suffit à `ordre` et à `evaluer`.

### 3.4 Génération et légalité

1. Pions : poussée simple/double (code 1), captures diagonales, prise en
   passant (code 2) si `@ep`, promotions (codes 4..7) sur la dernière rangée.
2. Cavaliers, roi : offsets fixes ; roi interdit les cases attaquées
   (test direct, sans jouer) pour éviter les auto-mats évidents.
3. Fous/tours/dames : offsets glissants jusqu'à la sentinelle ou une pièce.
4. Roques (code 3) : droits `@roques`, cases vides, roi non en échec et ne
   traversant aucune case attaquée, tour présente.
5. **Filtre** : pour chaque coup pseudo-légal restant, `jouer`, si
   `roi_attaque!(couleur)` alors `annuler` et rejeter, sinon `annuler` et
   garder. `coups` et `coups_tactiques` ne rendent donc que des coups légaux,
   ce qui évite à `bg_search` de « jouer » un coup illégal (il ne le teste
   jamais : `bg_search.moon:331-337`, `:363-375`).

`roi_attaque!(couleur)` : parcours inverse (depuis le roi) — pions, sauts de
cavalier, rayons de tour/dame et de fou/dame — pour ne pas balayer tout le
plateau. C'est la seule routine chaude avec la génération ; à écrire d'emblée
sous cette forme.

### 3.5 `fin` : mat, pat, nulles

`bg_search` attend `nil` (partie non finie), un score positif = le camp **au
trait** gagne, négatif = il perd, `0` = nulle (`bg_search.moon:331-337`
ajoute/retire `ply` pour préférer le mat le plus court). Donc :

```moonscript
AiEchecs.fin = =>
  return 0 if @demi_coups >= 100                  -- règle des 50 coups
  return 0 if repetition!(@h1, @h2) >= 3          -- triple répétition
  return 0 if materiel_insuffisant!(@board)
  return nil if @existe_coup_legal!               -- SORTIE RAPIDE, cf. ci-dessous
  return @en_echec! and -MAT or 0                 -- mat / pat
```

**Coût** : `fin` est appelé à chaque nœud (`bg_search.moon:331`, `:417`), donc
il ne doit **jamais** appeler `coups!` en entier. Il faut une variante
`existe_coup_legal!` qui génère les coups un par un et s'arrête au **premier**
légal (même modèle qu'`ai_checkers.fin`, qui teste
`@captures_existent! or @mobilite(@trait) > 0`, `ai_checkers.moon:493-495`).
La répétition se lit dans `@histo_h` sans génération ; les deux premiers tests
sont O(1) et tombent en premier, ce qui rend le cas courant (partie non finie,
pas de nulle) bon marché.

- Répétition : `@histo_h` reçoit `{h1, h2}` à chaque `jouer`, est dépilé par
  `annuler` ; on compte les occurrences depuis la dernière capture/poussée de
  pion (`@demi_coups` borne la fenêtre). Pendant la recherche, seule la
  répétition **dans la ligne courante** compte : c'est le comportement
  attendu par une recherche alpha-bêta (une nulle par répétition n'est pas un
  score exact, mais c'est ce que font tous les moteurs simples).
- `materiel_insuffisant!` : réutiliser la définition de `bg_nulles.moon`
  (`Nulles.materiel_insuffisant`, `bg_nulles.moon:36`), qui prend une liste
  `{type, couleur, case_couleur}` — coût d'adaptation ~15 lignes ; c'est la
  même règle que celle déjà appliquée à la partie (`board_games_chess.moon:347-352`,
  `bg_nulles_historique.moon:9`). **Vérifié** : la fonction attend les lettres
  documentées en `bg_nulles.moon:10` (`"K"|"Q"|"R"|"B"|"N"|"P"`, testées en
  `:43-47`), alors que `bg_echecs` utilise `R D T F C P` (`bg_echecs.moon:91` P,
  `:109` R, `:124` D, `:132` F, `:140` T, `:148` C) — table de correspondance à
  écrire.

### 3.6 FEN

Nécessaire pour les tests de perft (§8) et pour rejouer une position connue :
`AiEchecs.nouveau {fen: "r3k2r/…"}`. Analyse des 6 champs : plateau (chiffres =
cases vides, `/` = rangée suivante, majuscules = blancs), trait (`w`/`b`),
droits de roque (`KQkq` ou `-`), case de prise en passant (ou `-`), compteur
des 50 coups, numéro de coup. `AiEchecs.fen` fait l'inverse. Aucun analyseur
FEN n'existe dans le dépôt (`grep -rn 'fen\b\|FEN' *.moon` : seuls
`bg_uci.moon:277` et `adversaire_uci.moon:96` **transmettent** une chaîne FEN
à Stockfish, sans la lire) : c'est du code neuf, sans risque.

## 4. Évaluation

`evaluer` rend un score du point de vue du **camp au trait** (negamax),
en centipions, et doit tenir dans `±INF = 1e9` (`bg_search.moon:31`).

1. **Matériel** : valeurs de Sunfish, **vérifiées** dans `sunfish.py`
   (`piece = {"P": 100, "N": 280, "B": 320, "R": 479, "Q": 929,
   "K": 60000}`) — P 100, C 280, F 320, T 479, D 929, Roi hors barème (on
   utilisera `MAT` pour le mat, pas 60000). Ces valeurs sont volontairement
   « non rondes » (ajustement automatique) et sont un bon point de départ.
2. **Tables pièce-case** : Sunfish n'a **qu'une seule** table par pièce
   (`pst`, un dictionnaire indexé par lettre, complété à 120 entrées par
   `padrow`), **plus une paire pour le roi** (`K_MID, K_END`). Il n'existe
   **pas** de `pst_end` général : la spec d'origine parlait de deux tables
   pour toutes les pièces, c'était une erreur — corrigé ici. On reprend donc
   `pst` (120 entrées, convention `a1 = 91`) et la paire de tables de roi,
   précalculées une fois au chargement :
   `pst_cumul[piece][case] = valeur + pst[piece][case]` (pas d'addition par
   nœud).
3. **Phase, appliquée aux termes qui en dépendent** (pas d'interpolation
   inventée sur toutes les pièces) :
   `phase = min(1, matériel_non_pion_total / 6174)`, où 6174 = 2×929 + 4×479
   + 4×320 + 4×280 (total de départ, rois exclus). On l'utilise pour :
   - **roi** : `score_roi = phase * K_MID + (1 - phase) * K_END` (Sunfish ne
     change de table de roi que quand les dames ont disparu ;
     l'interpolation est une amélioration continue du même principe) ;
   - **pions passés / roi actif** (§4.4), qui n'ont de sens qu'en finale.
   La phase est mise à jour **incrémentalement** dans `jouer`/`annuler`
   (elle ne dépend que du matériel).
4. **Petits termes**, tous facultatifs mais peu coûteux :
   - paire de fous : +30 ;
   - pions passés : bonus par rangée (10, 20, 35, 60, 100, 150) après un test
     « aucun pion adverse devant sur les colonnes voisines » ;
   - pions doublés : −10 ; pions isolés : −12.
   Les pions passés se calculent en balayant les 8 pions du camp, pas le
   plateau entier.
5. **Bruit** : aucun bruit dans `evaluer`. La faiblesse des bas niveaux vient
   de `bg_search` lui-même : `bruit` ajoute `±bruit` centipions au score de la
   RACINE seulement (`bg_search.moon:312`), ce qui suffit à varier les coups
   sans dégrader la recherche.
6. **Échec/mat** : jamais renvoyé par `evaluer` (c'est le rôle de `fin`),
   mais `evaluer` renvoie 0 si la position est terminale, par prudence.

## 5. Ordre des coups et élagages

### 5.1 `ordre` (MVV-LVA)

```moonscript
AiEchecs.ordre = (coup) =>
  to   = (coup // 8) % 128
  from = coup // 1024
  victime = @board[to]
  victime = @board[to + (couleur and 10 or -10)] if code == 2   -- en passant
  attaquant = @board[from]
  score = 10 * VALEUR[victime] - VALEUR[attaquant]
  score += 800 if code >= 4                                     -- promotion
  score
```

`bg_search` trie par cette valeur quand la méthode existe, et n'utilise ses
tueurs/historique que sinon (`bg_search.moon:244-262` : `ordonner`, `:260`
`v = @jeu\ordre c` ; empilement des tueurs et de l'historique en `:383-390`).
Comme `ai_checkers.moon:546`, on garde les deux : `ordre` donne le tri initial,
`bg_search` empile les coupes et les rejoue en tête (`coup_tt`, tueurs).

### 5.2 `coups_tactiques`

Rend les captures (y compris en passant) et les promotions **légales**. Fournir
cette méthode active la quiétude de `bg_search` (`bg_search.moon:16-21`,
`:412-430`) ; sans elle, les feuilles sont évaluées « à froid » et le moteur
laisse des pièces en prise. On ne fournit **pas** `calme` (`ai_checkers` ne le
fournit pas non plus) : la quiétude se fait sur la liste des coups tactiques,
ce qui est plus simple et suffisant.

### 5.3 Ajouts proposés à `bg_search`, DERRIÈRE DES OPTIONS (désactivées par défaut)

Aucun de ces ajouts n'est nécessaire pour livrer le repli. Ils sont listés
pour être faits **après**, un par un, avec `Recherche.nouveau` acceptant des
options `null_move`, `lmr`, `extension_echec` **fausses par défaut**, de sorte
que le comportement des cinq autres jeux soit strictement inchangé
(`bg_search.moon:53-76` : les options passent par `opts`).

| Ajout | Effet attendu | Risque |
|---|---|---|
| Null-move (R=2, interdit en échec et en finale de pions) | −20 à −35 % de nœuds | zugzwang (finales de pions) ; d'où l'interdiction en finale |
| LMR (réduction 1 aux coups tardifs calmes, profondeur ≥ 3) | −20 % de nœuds | perte tactique faible si la réduction n'est pas annulée sur `s > alpha` |
| Extension d'échec (+1 si le coup donne échec) | meilleure vision des mats | explosion en lignes d'échecs |

Suite de tests à relancer après **chaque** modification de `bg_search` (les
fichiers existent ; vérifier la liste avec `ls test/ai_*.moon` avant de
lancer) :

```
bash test/run.sh ai_checkers ai_checkers_diff ai_othello ai_othello_diff \
                  ai_go ai_latrunculorum ai_rithmomachia adversaire \
                  analyse_fond eval_fork bg_analyse
```

`test_arene` est réservé à la fin (AGENTS.md) : c'est une dizaine de minutes,
une seule fois, avant fusion.

## 6. Réglage de force et calibration

### 6.1 Table Elo → paramètres

Même échelle que Stockfish : `Ouverture.echelle_elo` (1350..2850, pas 50,
défaut 1800, `bg_ouverture.moon:38`). La table ci-dessous est un **point de
départ**, pas une promesse : elle sera ajustée par la calibration de §6.2.
`niveau` reçu par le contrôleur est déjà normalisé (`bg_ouverture.moon:55`,
`:71`).

| Elo | profondeur | temps (ms) | bruit (cp) |
|---:|---:|---:|---:|
| 1350 | 2 | 250 | 120 |
| 1400 | 2 | 300 | 100 |
| 1450 | 3 | 350 | 80 |
| 1500 | 3 | 400 | 60 |
| 1550 | 3 | 500 | 50 |
| 1600 | 4 | 600 | 40 |
| 1650 | 4 | 700 | 30 |
| 1700 | 4 | 800 | 25 |
| 1750 | 5 | 900 | 20 |
| 1800 | 5 | 1000 | 15 |
| 1850 | 5 | 1200 | 10 |
| 1900 | 6 | 1400 | 8 |
| 1950 | 6 | 1600 | 5 |
| 2000 | 6 | 1800 | 0 |
| 2050 | 7 | 2000 | 0 |
| 2100 | 7 | 2200 | 0 |
| 2150 | 7 | 2400 | 0 |
| 2200 | 8 | 2600 | 0 |
| 2250 | 8 | 2800 | 0 |
| 2300 | 8 | 3000 | 0 |
| 2350-2850 | 8 | 3000 | 0 (plafond) |

Deux points à assumer explicitement dans l'interface : au-delà de ~2200 Elo le
repli **plafonne** (il ne suit plus l'échelle), et sous ~1500 il joue surtout
mal par bruit, ce qui est le comportement voulu.

### 6.2 Calibration contre Stockfish bridé (sur ordinateur)

Principe : Stockfish 11 bridé par `UCI_LimitStrength true` +
`UCI_Elo <valeur>` (`bg_uci.moon:249-260`) est l'étalon ; on mesure le score du
repli contre lui, puis on ajuste la table §6.1.

Outillage : `test/arene.moon` oppose deux modules de recherche sur un jeu
partagé, couleurs alternées, graine fixe, même budget (`test/arene.moon:11`
`_partie`, `:52` `jouer`). Le protocole exact qu'il impose à un « module » :
`mod.nouveau jeu, {temps:, profondeur:}` (`test/arene.moon:32`), puis
`rech\avancer 1e9` jusqu'à `fini, coup` (`:35`), plus `noeuds` et
`profondeur_atteinte` pour les statistiques. Le jeu doit répondre à `fin`,
`coups`, `jouer` (`test/arene.moon:18` `jeu\fin!`, `:32`, `:44`
`jeu\jouer coup`).

Il faut donc un **adaptateur Stockfish** `test/arene_stockfish.moon` (~60
lignes) : `nouveau (jeu, opts)` calcule la FEN par `jeu\fen!`, lance Stockfish
en synchrone (`position fen …` puis `go movetime <opts.temps>`), convertit le
`bestmove` en coup par `jeu\coup_depuis_uci`, et rend un objet dont
`avancer(ms)` est immédiatement `fini, coup` (avec `noeuds` = 0). Le
`test/faux_moteur.moon` existant permet de tester cet adaptateur sans binaire.

Calibration proprement dite : gauntlet Stockfish(1400), (1600), (1800),
(2000), (2200), 20 parties par point, score → Elo estimé par la logistique
`élo_repli = élo_sf + 400 * log10(s / (1 - s))`, puis décalage de la table pour
que le Elo demandé corresponde au Elo mesuré. C'est un script jetable (à ranger
dans `tools/calibrer-echecs.moon` ou un test gardé par variable
d'environnement), pas un test de la suite. La convention des variables
d'environnement existe déjà : `ARENE_PARTIES`, `ARENE_TEMPS`, `ARENE_PROF`,
`ARENE_SEUIL` (`test/test_arene.moon:18-20`, `:54`) et `BENCH_PROF`
(`test/bench_checkers.moon:19`). Pour l'arène, il suffit de passer un module
« Stockfish » à la place de `mod_r` — `Arene` ne suppose rien d'autre du
module que le protocole ci-dessus.

### 6.3 Mesure des nœuds/s

`Arene` affiche déjà `n/s` et la profondeur moyenne (`test/test_arene.moon:35-36`
via `Arene.ns`/`Arene.prof_moy`) : on réutilise ce format.

- Ordinateur (LuaJIT) : un petit banc de 6 positions fixes × 1 s, résultat
  consigné dans la spec ou dans un commentaire d'en-tête de `ai_echecs.moon`.
- Kobo : `tools/deploy-kobo.sh` (bloc « Usage », `tools/deploy-kobo.sh:21`) puis, par
  SSH, un script LuaJIT qui charge le module et compte les nœuds en 2 s.
- Android : `tools/deploy-android.sh` (`tools/deploy-android.sh:16`), mêmes
  mesures ; l'écart attendu (plus rapide) vient du CPU, pas du runtime.

**Aucun chiffre de nœuds/s n'est promis ici** : l'estimation de la mission
(quelques dizaines de milliers de nœuds/s → profondeur 5-7 en 2-3 s → ~1600-1900
Elo sur Kobo) est une hypothèse à vérifier par ces mesures.

## 7. Intégration UI

### 7.1 Sélection du moteur

Dans `board_games_chess.moon`, `def.machine_possible` devient une fonction qui
teste Stockfish **ou** le repli (le repli est toujours disponible) :

```moonscript
machine_possible: -> true
```

`def.controleur` (crochet prévu par la base : `bg_plateau.moon:170`,
appelé en `bg_plateau.moon:890-891`) choisit alors :

1. si `Uci.localiser_binaire!` rend un chemin **et** que `adv\demarrer!`
   réussit (`adversaire_uci.moon:61`) : contrôleur Stockfish, comme aujourd'hui ;
2. sinon : `Adversaire.nouveau {niveau: niveau, delai_min: delai_ms,
   moteur: fabrique_repli}`. **API vérifiée** : la clé d'injection de
   l'UIManager s'appelle `uim` (pas `uimanager`) et **n'est pas nécessaire**
   — `Adversaire._uim` charge `ui/uimanager` paresseusement
   (`adversaire.moon:39-60`, `:58`). `def.controleur` ne reçoit que
   `(niveau, delai_ms)` (`bg_plateau.moon:889-892`). Le modèle exact à copier
   est le Go : `board_games_go.moon:779-786` (`Adversaire.nouveau {niveau,
   delai_min, moteur: …}`), et la couture de test `MOD.MOTEUR_TEST`
   (`board_games_go.moon:70`) est un bon précédent pour nos tests.

La fabrique a la signature `(position, niveau, horloge) -> recherche`
(`adversaire.moon:20-24`), et `position` est **ce que rend `def.position_ia`**
(`bg_plateau.moon:897` : `@position_ai = @def.position_ia!`, puis `:899`
`@adversaire\reflechir @position_ai, (coup) -> @appliquer_coup_machine coup`).
Chez les échecs `position_ia` rend `{coups_uci: coups_uci, fen: nil}`
(`board_games_chess.moon:772`), donc :

```moonscript
fabrique_repli = (position, niveau, horloge) ->
  jeu = AiEchecs.depuis_uci position.coups_uci        -- rejeu O(n) du journal
  reglage = AiEchecs.pour_elo niveau                   -- §6.1 : {profondeur, temps, bruit}
  Recherche.nouveau jeu, {
    profondeur: reglage.profondeur
    temps: reglage.temps
    bruit: reglage.bruit
    horloge: horloge
  }
```

Deux pièges à ne pas rater :

- **Ne jamais passer l'Elo comme `niveau`** à `Recherche.nouveau` : ce champ
  indexe `NIVEAUX` (`bg_search.moon:33`, `:55-57`) et un Elo de 1800 donnerait
  `cfg = nil` puis une erreur. C'est la table §6.1 qui traduit.
- **Le coup rendu doit être une chaîne UCI** : `appliquer_coup_machine`
  l'applique par `CoupsUci.appliquer jeu, coup` (`board_games_chess.moon:797`)
  et le journalise tel quel. `Recherche` rend l'entier interne du jeu ; il faut
  donc envelopper la recherche pour convertir `jeu\uci coup` à la sortie de
  `avancer` (même coup, autre représentation), ou exposer un champ
  `meilleur_uci` mis à jour quand `fini` devient vrai.

Le stub inerte (`board_games_chess.moon:817-819`) disparaît.

Réglage utilisateur « Moteur : Stockfish / interne » (facultatif, proposé) :
une entrée de plus dans les réglages du jeu. `bg_plateau` n'offre pas de
crochet de réglages propre aux échecs aujourd'hui (`def.reglages_extra`
existe, `bg_plateau.moon:1215`, mais les échecs ne l'utilisent pas) : la voie
la plus simple est de l'ajouter et de mémoriser `moteur` dans
`chess_machine.sav`. **À vérifier** : la liste des clés mémorisées par
`Reglages` est fermée (`bg_ouverture.moon:199`), il faut donc soit l'étendre,
soit passer par `config_archive`/un fichier dédié.

### 7.2 Ligne d'état

`def.texte_statut` ajoute une ligne, par exemple
`"Moteur : interne (Stockfish introuvable)"` ou `"Moteur : Stockfish 11"`.
La ligne existante « Moteur Stockfish introuvable… »
(`board_games_chess.moon:759`) devient inutile et est remplacée : cette ligne
ne doit plus annoncer une partie à deux joueurs alors que la machine joue.

### 7.3 Réactivité

Rien à faire côté UI : `Adversaire` exécute la recherche par tranches de
100 ms par défaut, sans pause, et rend le coup dans la boucle UIManager
(`adversaire.moon:100-139`) ; `bg_search` coopère via `yield` sur une horloge
MURALE passée par le contrôleur (`adversaire.moon:64-74`), donc le budget
`temps` de la table §6.1 est un temps réel, pauses comprises. Les taps sont
déjà bloqués pendant la réflexion par la base.

### 7.4 Analyse de partie : hors périmètre (proposition)

`bg_analyse_ui.moon` traite les échecs à part : `def.nom == "chess"` sans
`def.evaluateur_analyse` retombe sur l'évaluateur UCI
(`bg_analyse_ui.moon:192-252`). Le repli **pourrait** servir d'évaluateur
(`bg_eval_search.moon:1-40` décrit le contrat, et `bg_search.scores_nouveau`
donne les scores de tous les coups de la racine, `bg_search.moon:122-226`),
mais l'échelle logistique (`def.echelle_analyse`) devrait être recalibrée
contre Stockfish, et la qualité d'analyse d'un moteur à ~1800 Elo est
franchement inférieure à celle de Stockfish même bridé. Décision : **hors
périmètre du repli** ; si Stockfish est absent, l'analyse de partie reste
indisponible (comportement actuel), avec un message clair. À rouvrir plus tard
comme lot séparé.

## 8. Plan de tests

Nouveaux fichiers : `test/test_ai_echecs.moon` (rapide, < 20 s) et
`test/test_ai_echecs_perft.moon` (perft moyen). `test/run.sh` lance tout
`test/test_*.moon` sans distinction (`test/run.sh:3-14`) : les perft profonds
sont donc **gardés par variable d'environnement** (`PERFT_LENT=1`), comme le
font déjà `ARENE_PARTIES`/`ARENE_PROF` (`test/test_arene.moon:18-20`) et
`BENCH_PROF` (`test/bench_checkers.moon:19`) ; la convention existe donc, il
suffit de la suivre.

### 8.1 Perft (vérité externe)

Comptes vérifiés sur <https://www.chessprogramming.org/Perft_Results> :

| Position | FEN | d=1 | d=2 | d=3 | d=4 |
|---|---|---:|---:|---:|---:|
| initiale | `rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1` | 20 | 400 | 8 902 | 197 281 |
| Kiwipete | `r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1` | 48 | 2 039 | 97 862 | (4 085 603) |
| 3 | `8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1` | 14 | 191 | 2 812 | 43 238 |
| 4 | `r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1` | 6 | 264 | 9 467 | 422 333 |
| 5 | `rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8` | 44 | 1 486 | 62 379 | 2 103 487 |

Rapides (suite normale) : initiale d=1..3, Kiwipete d=1..2, positions 3 et 4
d=1..3, position 5 d=1..2. Lents (`PERFT_LENT=1`) : initiale d=4, Kiwipete
d=3, position 5 d=3. Kiwipete d=4 (4 millions de nœuds, plusieurs minutes sur
liseuse) n'est pas un test : c'est une mesure manuelle.

### 8.2 Cohérence avec `bg_echecs` (oracle)

Oracle disponible sans écrire de générateur : `bg_pgn.moon` expose
`Pgn.nouveau_moteur` (`bg_pgn.moon:80`), `Pgn.appliquer` (`:98`) et
`Pgn.coups_legaux` (`:177`) qui énumère les coups **légaux** en UCI via
`bg_echecs` (filtre de légalité par instantané, `bg_pgn.moon:142-179`).
Protocole :

1. Partie pseudo-aléatoire depuis la position initiale (graine fixe), 120
   demi-coups, jouée **en parallèle** sur `ai_echecs` et sur le moteur
   `bg_pgn`/`bg_echecs`.
2. À chaque position : comparer l'ensemble des coups UCI. Normaliser les
   promotions (`bg_pgn.moon:150-175` ne produit que « q ») en ramenant les
   quatre promotions du repli à « q ».

**Roque : vérifié, il n'y a rien à contourner.** `coups_pseudo` appelle
`verifier_coup {x2, y2}, p, false, false, sans` (`bg_pgn.moon:163`), donc avec
`roque = false` ; mais `Roi.autorise` rend la tour dès que le roi fait deux
cases et que ni lui ni la tour n'ont bougé (`bg_echecs.moon:112-120`, sans
regarder le drapeau `roque`), si bien que `e1g1` **est** généré comme coup
pseudo-légal dès que le chemin est libre. Les cases traversées ne sont pas
testées à ce stade, mais `legal` (`bg_pgn.moon:142-148`) rejoue le coup par
`Pgn.appliquer` → `deplacer`, qui rappelle `verifier_coup` avec `roque = true`
(`bg_echecs.moon:313`) et refuse alors le roque en échec ou à travers une case
attaquée. Contrôle empirique effectué pour cette spec :
`Pgn.coups_legaux (m\commencer!)` rend 20 coups (aucun roque, normal au
départ) ; après `e2e4 e7e5 g1f3 b8c6 f1c4 f8c5` il rend 33 coups dont
**`e1g1`** ; avec le fou encore en `f1` (chemin obstrué), `e1g1` est absent.
Le test de cohérence peut donc comparer **toutes** les positions, roques
comprises.
3. Vérifier aussi, sur chaque position, l'accord sur « en échec / mat / pat ».
4. Coût : `bg_echecs` est lent (~ms par position ; `coups_legaux` joue et
   annule **chaque** coup pseudo-légal). 120 positions restent sous les 20 s.
   Ce test est le filet de sécurité contre les erreurs de génération subtiles
   (en passant, clouage, roque). Noter au passage que `Pgn.appliquer` peut
   refuser un coup si sa propre génération ne le retrouve pas : c'est un
   oracle, pas une bibliothèque de coups.

### 8.3 Mats, nulles, cas limites

- Mat en 1 (par exemple `6k1/5ppp/8/8/8/8/5PPP/4R1K1 w - - 0 1` → `e1e8#`)
  et mat en 2 connus : le meilleur coup doit être un mat (score `MAT - ply`).
- Mat du berger (`1.e4 e5 2.Dh5 Cc6 3.Fc4 Cf6 4.Dxf7#`) : `fin` rend
  `-MAT` au camp au trait (les noirs, matés) et `+MAT` à l'autre.
- Pat : `7k/5Q2/6K1/8/8/8/8/8 b - - 0 1` → `fin` = 0, `coups` vide.
- Nulles : 50 coups (`demi_coups >= 100`), triple répétition (trois fois la
  même position après va-et-vient de cavaliers), matériel insuffisant
  (R vs R, R+F vs R, R+C vs R).
- Annulation : 40 `jouer`/`annuler` alternés rendent exactement la FEN, les
  deux mots de hachage et `demi_coups` de départ.
- FEN aller-retour : `fen` → `nouveau {fen: …}` → `fen` identique, sur les 5
  positions de perft.
- Non-régression : les perft ci-dessus passent après chaque étape du §9.

## 9. Découpage en étapes livrables

Chaque étape est calibrée pour un agent à qui l'on donne ~10 minutes par
appel : petit diff, `moonc`, test ciblé, commit. Ne jamais lancer `test_arene`
avant l'étape (f).

| # | Livrable | Fichiers | Critère de fin | Taille |
|---|---|---|---|---|
| a | Représentation 10×12, FEN, génération pseudo-légale, perft d=1-2 | `ai_echecs.moon` (partiel), `test/test_ai_echecs_perft.moon` | initiale d=1 = 20, d=2 = 400 ; Kiwipete d=1 = 48 (sans filtre de légalité, donc provisoire : 48 exactement, roques comprises) | ~250 l. |
| b | Légalité (roi attaqué), roque, en passant, promotion ; perft complet | `ai_echecs.moon`, `test/test_ai_echecs_perft.moon` | les 5 perft du §8.1 aux profondeurs rapides | ~200 l. |
| c | `fin` (mat/pat/nulles), Zobrist incrémental, `hachage`, `jouer`/`annuler` équilibrés | `ai_echecs.moon`, `test/test_ai_echecs.moon` | §8.3 (nulles, annulation, FEN aller-retour) | ~150 l. |
| d | `evaluer` (matériel + table `pst`, roi par phase), `ordre`, `coups_tactiques`, contrat complet ; premiers matchs | `ai_echecs.moon`, `test/test_ai_echecs.moon` | `bg_search\meilleur_coup` rend un coup légal sur 20 positions ; mat en 1 trouvé ; auto-match `ai_echecs` vs lui-même sans coup illégal | ~200 l. |
| e | Élagages `bg_search` optionnels (null-move, LMR, extension d'échec), désactivés par défaut | `bg_search.moon`, `test/test_search_options.moon` (nouveau) | options fausses = résultats identiques (même meilleur coup, mêmes nœuds) ; options vraies = moins de nœuds ; suites du §5.3 vertes | ~120 l. |
| f | Calibration : table Elo → paramètres, adaptateur Stockfish d'arène, mesures nœuds/s | `ai_echecs.moon` (table), `test/arene_stockfish.moon`, `tools/calibrer-echecs.moon` | table §6.1 ajustée par ≥ 100 parties ; nœuds/s consignés (PC, Kobo) | ~150 l. |
| g | Intégration UI : `machine_possible`, `controleur`, ligne d'état, réglage « Moteur » | `board_games_chess.moon` (+ éventuellement `bg_ouverture.moon` pour la clé de réglage), `test/test_board_games_chess_repli.moon` | sans Stockfish, une partie seul contre la machine se joue et se termine ; avec Stockfish, rien ne change ; déploiement Kobo + Android | ~120 l. |

Après chaque étape : relecture du diff, `bash test/run.sh <suite ciblée>`,
commit. `test_arene` une seule fois avant fusion.

## 10. Risques et questions ouvertes

1. **Vitesse réelle sous LuaJIT/ARM** : toute la cible de force en dépend.
   À mesurer dès l'étape (b) (perft d=3 donne déjà un ordre de grandeur des
   nœuds/s), puis à confirmer sur Kobo (§6.3). Si l'on est 5× plus lent que
   prévu, la cible descend à ~1400-1500 Elo et la table §6.1 doit être
   compressée.
2. **Le roque dans l'oracle** : **vérifié, ce n'est pas un problème.**
   `Pgn.coups_legaux` génère bien `e1g1` quand le roque est légal (mécanisme
   détaillé en §8.2 : `Roi.autorise` rend la tour, `bg_echecs.moon:112-120`,
   et `legal` rejoue le coup avec `roque = true`, `:313`). Contrôle empirique
   consigné en §8.2. Reste à surveiller : l'oracle et le repli doivent
   s'accorder sur le **roque illégal par case attaquée**, cas que
   `coups_pseudo` ne filtre pas lui-même.
3. **`bruit` de `bg_search` est global au nœud racine** (`bg_search.moon:312`) :
   à faible profondeur, le bruit peut faire choisir un coup perdant de pièce.
   C'est acceptable (c'est le but : jouer moins bien) mais il faudra vérifier
   qu'aucun niveau ne « donne » la dame systématiquement. Sinon, plafonner le
   bruit et/ou tirer parmi les k meilleurs coups.
4. **Plafond de force** : au-delà de ~2200 Elo demandés, le repli ne suit pas.
   Décision d'interface à prendre : plafonner silencieusement (et l'indiquer
   dans la ligne d'état) ou laisser l'échelle afficher une force qu'on
   n'atteint pas. Proposition : afficher « interne » sans promettre l'Elo.
5. **Réglage « Moteur » et persistance** : la liste des clés mémorisées par
   `bg_ouverture.Reglages` semble fermée (`bg_ouverture.moon:199`) ; ajouter
   une clé touche un module partagé par les cinq jeux. À trancher à l'étape
   (g) : clé dans `chess_machine.sav` (préférable, local au jeu) ou extension
   de `Reglages`.
6. **Numéros de ligne de `bg_plateau.moon`** : ce fichier est en cours de
   modification par une autre session (comme `bg_disposition.moon` et
   `board_games_rithmomachia.moon`). Les références `bg_plateau.moon:170`,
   `:890-891`, `:1215` sont exactes à la date de cette spec mais **à
   revérifier** avant l'étape (g).
7. **Chiffres et licence de Sunfish** : **vérifiés le 2026-10-20** —
   `sunfish.lua` fait 599 lignes et 1 commit (2015-09-11) ; `sunfish.py` donne
   `piece = {P:100, N:280, B:320, R:479, Q:929, K:60000}` et **une seule**
   table `pst` par pièce plus la paire `K_MID`/`K_END` (pas de `pst_end`
   général). **Licence : GPL-3.0** pour Sunfish Python (le portage Lua se dit BSD
   dans son seul en-tête). Conséquence : l'en-tête de `ai_echecs.moon`
   doit citer Sunfish (GPL-3.0, Thomas Ahle) ; comme le plugin est déjà un
   dérivé AGPL-3.0 de KOReader, c'est compatible, mais cela doit être écrit
   noir sur blanc avant de recopier les tables. À trancher par l'utilisateur
   si une table maison est préférée (aucune obligation technique : les tables
   ne sont que des constantes numériques).
8. **Quiétude sur les promotions** : inclure les promotions dans
   `coups_tactiques` peut faire exploser la quiétude dans les finales de
   pions. À surveiller (compter les nœuds de quiétude) ; si besoin, ne garder
   que les promotions en dame.
9. **Répétition dans la recherche** : compter les répétitions de la ligne
   courante peut produire des scores 0 « optimistes » (le moteur croit annuler
   alors que l'adversaire évite). C'est le compromis habituel ; ne pas essayer
   de faire mieux avant d'avoir mesuré (auto-match avec et sans).
10. **`test_arene` et Stockfish** : l'adaptateur d'arène bloque (il attend
    `bestmove`). Il ne doit servir qu'à la calibration hors liseuse, jamais
    dans la suite de tests lancée par `test/run.sh`.

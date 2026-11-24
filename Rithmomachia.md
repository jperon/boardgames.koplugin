# La Rithmomachie : Règles Complètes

## Introduction

La *Rithmomachie* (« bataille des nombres ») est un jeu de stratégie du XVIe siècle combinant un système de positionnement spatial (type échecs) et des règles arithmétiques complexes. Le traité de référence est celui de *Claude de Boissière* (1556).

---

## 1. Matériel et Mise en Place

### Le Plateau

- **Dimensions** : 16 colonnes × 8 lignes (deux échiquiers accolés)
- **Zones** : Noirs aux colonnes 1-4 (gauche), Blancs aux colonnes 13-16 (droite), centre vide (colonnes 5-12)

### Les Pièces (48 au total)

Chaque camp dispose de **24 pièces** marquées d'un numéro. La **forme** indique le mode de déplacement :

| Forme | Caractéristique | Déplacement régulier | Déplacement irrégulier |
|-------|-----------------|----------------------|------------------------|
| **Rond** (●) | Pièce simple | 1 case | Pas de saut |
| **Triangle** (△) | Pièce simple | 2 cases | Saut de cavalier |
| **Carré** (■) | Pièce simple | 3 cases | Saut de chameau (3+1) |
| **Pyramide** (⬱) | Empilement | Variable selon composants | Variable |

### Composition des Camps

#### Noirs (Colonnes 1-4)

| Type | Valeurs |
|------|---------|
| Ronds | 2, 4, 6, 8, 4, 16, 36, 64 |
| Triangles | 6, 9, 20, 25, 42, 49, 72, 81 |
| Carrés | 15, 25, 45, 81, 153, 169, 289 |
| Pyramide (91) | Étages : R1, R4, T9, T16, C25, C36 (6 niveaux) |

#### Blancs (Colonnes 13-16)

| Type | Valeurs |
|------|---------|
| Ronds | 3, 5, 7, 9, 9, 25, 49, 81 |
| Triangles | 12, 16, 30, 36, 56, 64, 90, 100 |
| Carrés | 28, 49, 66, 120, 121, 225, 361 |
| Pyramide (190) | Étages : R16, T25, T36, C49, C64 (5 niveaux) |

### Configuration Initiale

```csv
BC25, BC81, , , , , BC169, BC289
BC15, BC45, BT25, BT20, BT42, BT49, BP(R1 R4 T9 T16 C25 C36), BC153
BT9, BT6, BR4, BR16, BR36, BR64, BT72, BT81
, BR2, BR4, BR6, BR8, , 
, , , , , , 
, , , , , , 
, , , , , , 
, , , , , , 
, , , , , , 
, , , , , , 
, , , , , , 
, , , , , , 
, NR9, NR7, NR5, NR3, , 
NT100, NT90, NR81, NR49, NR25, NR9, NT12, NT16
NP(R16 T25 T36 C49 C64), NC120, NT64, NT56, NT30, NT36, NC66, NC28
NC361, NC225, , , , , NC121, NC49
```

**Légende** : C = Carré, T = Triangle, R = Rond, P = Pyramide. Les cellules
`BP(...)` / `NP(...)` portent les étages de la pyramide du camp B / du camp N
(ordre du jeu, de la base vers le sommet) : le camp B (celui des ronds 2, 4, 6,
8…) a la pyramide de **91**, le camp N celle de **190**. Ces lettres B/N sont
celles du CSV ; le code du moteur nomme B « BLANC » (1) et N « NOIR » (2), tandis
que le traité ci-dessus nomme B « Noirs » et N « Blancs ». Seul
`rithmomachia.csv` fait foi pour la disposition et les étages.

---

## 2. Mouvements

### A. Déplacements Réguliers (Glissement)

Les pièces se déplacent en **ligne droite**. Les cases intermédiaires **doivent être libres**.

### B. Déplacements Irréguliers (Sauts)

Les pièces **sautent par-dessus** les obstacles (amies ou ennemies) pour atteindre directement leur case d'arrivée.

### Diagrammes de Mouvements

Les diagrammes suivants montrent les mouvements possibles depuis une position centrale :

- **r** = mouvement régulier (glissement)
- **i** = mouvement irrégulier (saut)
- **·** = case non accessible directement

#### Rond (●)

```
r  ·  r
·  ●  ·
r  ·  r
```

- **Mouvements réguliers** : 4 directions **diagonales** à 1 case
- **Mouvements irréguliers** : Aucun

**Caractéristique** : Le rond se déplace uniquement en diagonale, jamais orthogonalement.

#### Triangle (△)

```
·  i  r  i  ·
i  ·  ·  ·  i
r  ·  △  ·  r
i  ·  ·  ·  i
·  i  r  i  ·
```

- **Mouvements réguliers** : 4 directions **orthogonales** à 2 cases (haut, bas, gauche, droite)
- **Mouvements irréguliers** : 8 positions de **saut de cavalier** (2 cases + 1 sur le côté)

**Caractéristique** : Le triangle ne se déplace jamais en diagonale pour les mouvements réguliers.

#### Carré (■)

```
·  ·  i  r  i  ·  ·
·  ·  ·  ·  ·  ·  ·
i  ·  ·  ·  ·  ·  i
r  ·  ·  ■  ·  ·  r
i  ·  ·  ·  ·  ·  i
·  ·  ·  ·  ·  ·  ·
·  ·  i  r  i  ·  ·
```

- **Mouvements réguliers** : 4 directions **orthogonales** à 3 cases
- **Mouvements irréguliers** : 8 positions de **saut de chameau** (3 cases + 1 sur le côté)

**Caractéristique** : Le carré ne se déplace jamais en diagonale pour les mouvements réguliers.

#### Pyramide (⬱)

La pyramide combine les mouvements de **toutes les pièces qui la composent** :

```
r  ·  i  r  i  ·  r
·  ·  ·  r  ·  ·  ·
i  ·  r  ·  r  ·  i
r  r  ·  ⬱  ·  r  r
i  ·  r  ·  r  ·  i
·  ·  ·  r  ·  ·  ·
r  ·  i  r  i  ·  r
```

- **Mouvements réguliers** :
  - 4 diagonales à 1 case (comme le rond)
  - 4 orthogonales à 2 cases (comme le triangle)
  - 4 orthogonales à 3 cases (comme le carré)
- **Mouvements irréguliers** :
  - 8 sauts de cavalier (comme le triangle)
  - 8 sauts de chameau (comme le carré)

**Caractéristique** : La pyramide est la pièce la plus mobile du jeu. Si elle perd des étages, elle perd les mouvements correspondants.

### Résumé des Portées

| Pièce | Régulier | Irrégulier | Particularité |
|-------|----------|------------|---------------|
| **Rond** | 1 case diagonale | - | Diagonales uniquement |
| **Triangle** | 2 cases orthogonales | Cavalier (2+1) | Orthogonales uniquement |
| **Carré** | 3 cases orthogonales | Chameau (3+1) | Orthogonales uniquement |
| **Pyramide** | 1-3 cases (tous types) | Cavalier + Chameau | Combinaison de tout |

---

## 3. Les Prises (Captures)

**Règle fondamentale** : Une capture ne se fait que lors d'un **déplacement régulier** (sauf cas exceptionnels).

Il existe **6 manières** de capturer une pièce adverse :

### 1. La Rencontre

Une pièce prend un pion adverse de **même valeur** en se plaçant **à 1 case** de celui-ci.

- **Condition** : Même valeur numérique
- **Exemple** : Un Blanc 25 prend un Noir 25 en s'en rapprochant à 1 case

### 2. L'Embûche

**Deux pièces encerclent** une pièce adverse. Si la **somme, différence, produit ou quotient** des deux attaquants égale la valeur de la victime, elle est prise.

- **Conditions** :
  - 2 pièces alliées entourant 1 pièce ennemie
  - Calcul : Somme, différence, produit, ou quotient = valeur de la victime
- **Exemple** : Un 8 et un 4 encerclent un 12 → (8 + 4 = 12) → Prise valide

### 3. L'Assaut

Le **quotient ou produit** de l'attaquant et la victime égale le **nombre de cases vides** les séparant.

- **Conditions** :
  - Les pièces ne sont pas adjacentes
  - (Attaquant ÷ Victime) ou (Victime ÷ Attaquant) = nombre de cases vides
- **Exemple** : Un 36 attaque un 12 → Séparation : 3 cases vides → 36 ÷ 12 = 3 → Prise valide

### 4. La Puissance

L'attaquant est la **racine ou la puissance** du défenseur, et se place **à côté** de lui.

- **Conditions** :
  - Victime^n = Attaquant ou Attaquant^n = Victime
  - Les pièces sont adjacentes
- **Exemples** :
  - 3 prend 81 (car 3⁴ = 81)
  - 2 prend 8 (car 2³ = 8)
  - 4 prend 16 (car 4² = 16)

### 5. La Progression

Une pièce **complète une suite mathématique** avec deux pièces adverses :

#### 5.1 Progression Arithmétique

**Raison constante** : La différence entre deux termes consécutifs est toujours la même.

- **Formule** : a, a+r, a+2r (où r = raison)
- **Exemples** :
  - 2, 5, 8 (raison = 3)
  - 10, 15, 20 (raison = 5)
  - 4, 8, 12 (raison = 4)
- **En jeu** : Si vous avez une pièce 2 et une pièce 5, une pièce 8 ennemie peut être capturée (complète la suite 2, 5, 8)

#### 5.2 Progression Géométrique

**Ratio constant** : Le quotient entre deux termes consécutifs est toujours le même.

- **Formule** : a, a×q, a×q² (où q = ratio)
- **Exemples** :
  - 2, 4, 8 (ratio = 2)
  - 3, 9, 27 (ratio = 3)
  - 1, 5, 25 (ratio = 5)
- **En jeu** : Si vous avez une pièce 2 et une pièce 8, une pièce 4 ennemie peut être capturée (complète la suite 2, 4, 8)

#### 5.3 Progression Harmonique

**Inverse arithmétique** : Les inverses des termes forment une progression arithmétique.

- **Formule** : Si 1/a, 1/b, 1/c forment une progression arithmétique, alors a, b, c forment une progression harmonique
- **Calcul** : Pour vérifier : 2/b = 1/a + 1/c, ce qui donne **b = 2ac/(a+c)**
- **Exemples** :
  - 3, 4, 6 : Vérification → 1/3, 1/4, 1/6 ont raison -1/12 (progression arithmétique) ✓
    - Calcul : 2 × 4 × 6 / (4 + 6) = 48/10 = 4.8... Non, recalcul → b = 2×3×6/(3+6) = 36/9 = 4 ✓
  - 2, 3, 6 : b = 2×2×6/(2+6) = 24/8 = 3 ✓
  - 4, 6, 12 : b = 2×4×12/(4+12) = 96/16 = 6 ✓
- **En jeu** : Si vous avez une pièce 3 et une pièce 6, une pièce 4 ennemie peut être capturée (forme la suite harmonique 3, 4, 6)

**Cas particulier** : Quand les trois pièces sont disposées verticalement ou horizontalement, c'est une capture par progression.

### 6. L'Emprisonnement

Une pièce **bloquée** qui ne peut plus effectuer de mouvement régulier est capturée.

---

## 4. Règles Spéciales

### Réversibilité

- Les pièces ont une **face noire et une face blanche**
- Quand vous capturez une pièce adverse, vous pouvez la **retourner** et la **réintroduire en jeu** comme votre propre pièce
- Elle est placée sur votre **première ligne** (ligne d'arrivée)

### La Pyramide

- Peut être prise **en bloc** (comme une unité unique d'une valeur donnée)
- Peut être **disloquée étage par étage** (chaque étage capturé séparément)
- Sa **valeur totale** est la **somme de ses composants**
- Elle se déplace selon les pièces qui la composent

**Pyramide Noire (91)** : 1 + 4 + 9 + 16 + 25 + 36 = 91

**Pyramide Blanche (190)** : 16 + 25 + 36 + 49 + 64 = 190

---

## 5. Conditions de Victoire

Contrairement aux échecs, **la victoire est définie par accord** entre les joueurs au début de la partie.

### Victoires Communes

| Type | Objectif |
|------|----------|
| **Victoire de Corps** | Capturer un nombre défini de pièces (ex. : 5 pièces) |
| **Victoire de Bien** | Capturer des pièces dont la **somme des valeurs** atteint un montant défini (ex. : 200 points) |
| **Victoire de Procès** | Capturer un nombre déterminé de **chiffres** (valeurs numériques, ex. : 15 chiffres) |

### Victoires Propres (Excellentes)

**Conditions** :

1. Capturer la **Pyramide adverse**
2. Aligner **3 ou 4 pions** dans le camp adverse formant une **progression mathématique** (arithmétique, géométrique ou harmonique)

---

## 6. Résumé Tactique

| Aspect | Point Clé |
|--------|-----------|
| **Mobilité** | Les carrés (3 cases) sont les plus mobiles, les ronds (1 case) les plus lents |
| **Sauts** | Triangles et carrés peuvent sauter ; utiles pour contourner les blocages |
| **Arithmétique** | Connaître les relations numériques (divisibilité, progressions) est crucial |
| **Réversibilité** | Chaque capture peut renforcer votre armée ; la stratégie est dynamique |
| **Pyramides** | Elles sont des objectifs majeurs et peuvent être fractionnées |

---

## 7. Exemple de Jeu

**Situation** :

- Blanc a un 36 en ligne dégagée
- Noir a un 12 à 3 cases de distance
- Entre eux : 3 cases vides

**Mouvement possible** :

- Le 36 blanc se déplace de 3 cases via glissement régulier
- Calcul : 36 ÷ 12 = 3 (nombre de cases vides)
- **Résultat** : Le 12 noir est capturé par Assaut ✓

---

*Règles compilées d'après le traité de Claude de Boissière (1556)*

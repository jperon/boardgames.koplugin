# Journal des coups, archive de parties et analyse — design

Date : 2026-10-13. Plugin : `boardgames.koplugin`. Trois lots livrables
séparément, dans cet ordre.

## Intention

Pouvoir conserver, rejouer, échanger et analyser des parties des cinq jeux
(échecs, Dames/Checkers, Othello, latrunculorum, rithmomachie), sur liseuse
e-ink tactile, sans bloquer l'interface. L'analyse indique, coup par coup, sa
qualité (très bon coup … gaffe) et le taux de domination (courbe d'avantage),
avec Stockfish pour les échecs et nos moteurs `bg_search` pour les autres.

Décisions de l'utilisateur : coordonnées brutes en interne, conversion vers
les formats standard seulement où cela a un sens ; aucune compatibilité avec
les anciennes sauvegardes (pas de code legacy) ; dernier coup affiché en texte
dans la zone d'état (pas de surlignage) ; retournement du plateau pour Dames
et rithmomachie, jamais pour le latrunculorum, sans jamais changer la
notation des cases.

## Lot 1 — Journal, dernier coup, orientation

### Journal
- Chaque moteur de jeu ajoute **un coup à son achèvement** : une rafle ou un
  enchaînement de prises compte pour un seul coup ; un passage (Othello) n'est
  pas un coup.
- Le journal fait partie de l'état : il est sérialisé dans `def.exporter` /
  `def.importer` (donc l'annulation le raccourcit d'elle-même) et dans le
  `.sav`. Le format de `.sav` change sans migration.
- Contrat ajouté au `def` (documenté dans l'en-tête de `bg_plateau`) :
  - `def.coups!` → liste de chaînes (coups bruts, voir ci-dessous) ;
  - `def.rejouer! liste` → repart de la position initiale et rejoue
    (renvoie vrai/faux, faux au premier coup illégal) ;
  - `def.noter_dernier!` → texte du dernier coup pour `texte_statut`.
- La base (`bg_plateau`) n'ajoute rien elle-même : seul le moteur sait quand
  un coup est achevé.

### Coups bruts
Cases nommées **depuis le camp des blancs**, colonnes `a…` de gauche à droite,
rangée 1 en bas pour les blancs, indépendamment de l'orientation d'affichage
(comme aux échecs aujourd'hui). La conversion écran↔jeu absorbe le
retournement.

| Jeu | Coup brut |
|---|---|
| Échecs | UCI : `e2e4`, `e7e8q` (déjà produit par `coups_uci`) |
| Dames, Checkers | cases visitées, séparées par un espace : `c3 e5 g7` |
| Othello | la case jouée : `f5` |
| Latrunculorum, Rithmomachie | `départ arrivée` + le complément strictement nécessaire pour rejouer sans ambiguïté (type de capture, pièce choisie…) — **défini au plan après lecture des moteurs** ; critère : `rejouer!` reconstruit exactement la partie. |

### Dernier coup
`texte_statut` des cinq jeux ajoute une ligne « Dernier coup : … » (camp
compris), sur le modèle des échecs.

### Orientation
`def.orientation` : retourné si `cfg.machine and cfg.joueur == 2` pour
Dames/Checkers et rithmomachie ; le latrunculorum ne définit plus
d'orientation (suppression de `board_games_latrunculorum.moon:251` et de la
conversion `vers_jeu`/`vers_ecran` retournée devenue inutile). La rithmomachie
cesse de forcer l'absence de retournement
(`board_games_rithmomachia.moon:413`). Vérifier : zones tactiles, aides de
coups, étiquettes de coordonnées.

## Lot 2 — Archive et conversions

### Format brut d'archive (commun aux cinq jeux)
Fichier texte UTF-8, une partie par fichier :

    [Jeu "dames"]
    [Date "2026-10-13T14:02:11"]
    [Blancs "Humain"]
    [Noirs "Machine (niveau 5)"]
    [Resultat "1-0"]          (ou "0-1", "1/2-1/2", "*" si en cours)
    [Config "..."]            (variantes/victoires, selon le jeu)

    c3 e5 g7|d6 f4|...        (un coup par segment, séparés par « | »)

Écrit par un module pur `bg_partie` (sérialiser/parser, testable sans
KOReader). Rangement : `<datadir>/bg_parties/<jeu>/<horodatage>.bgp`.

### Conversions (fonction par jeu, là où un standard existe)
- Échecs : export/import **PGN** (SAN avec désambiguïsation, roque,
  promotion, échec/mat ; l'import résout le SAN contre les coups légaux).
- Dames (10×10 FMJD) et Checkers (8×8, numérotation anglaise) : export/import
  **PDN** (`32-28`, `24x33`). PDN ne note que départ et arrivée d'une rafle :
  à l'import, on prend le premier coup légal correspondant, et l'on accepte
  aussi les cases intermédiaires (`24x33x42`).
- Othello : export/import de la suite `f5d6c3…` (en-têtes optionnels).
- Latrunculorum, rithmomachie : aucun standard, donc aucune conversion ; le
  format brut est documenté dans `docs/`.
- Contrat : `def.convertir_export format` / `def.convertir_import texte` ;
  fichiers dans `<datadir>/bg_export/`.

### Interface
- Bouton « Parties » de la barre (`bg_barre`) → liste (date, adversaire,
  résultat) ; par entrée : reprendre, rejouer, analyser, exporter,
  supprimer. « Importer » liste les fichiers de `bg_export` du bon format.
- Une partie terminée est archivée automatiquement ; une partie en cours
  s'archive sur demande.
- « Reprendre » = `rejouer!` puis poursuite normale (journal et annulation
  repartent de la position rejouée).

## Lot 3 — Analyse

### Module pur `bg_analyse`
Entrée : un journal, un évaluateur injecté. Sortie : pour chaque coup, le
coup joué, le meilleur coup, l'évaluation avant/après, la classe, et la
courbe de domination.

- **Évaluateur échecs** : Stockfish via `bg_uci`, `MultiPV 2`, profondeur ou
  durée fixe. Binaire absent → l'analyse des échecs n'est pas proposée
  (message clair).
- **Évaluateur autres jeux** : `bg_search` à profondeur fixe. L'« écart au
  deuxième coup » (condition de « très bon coup ») n'existe que si la
  recherche expose le score de plusieurs coups à la racine : à vérifier dans
  `bg_search` au plan ; à défaut ces jeux n'ont pas la classe « très bon ».
- **Domination** ∈ [-1, 1], du point de vue des blancs/premier joueur :
  sigmoïde sur les centipions (échecs), normalisation bornée du score moteur
  (autres jeux).
- **Classes**, calquées sur l'échelle de Chess.com. La mesure est la
  **perte de points attendus** (probabilité de gain + ½ nulle, entre 0 et 1)
  du joueur ayant joué, entre le meilleur coup et le coup joué :

  | Classe | Critère |
  |---|---|
  | Meilleur coup | égal au premier choix du moteur |
  | Excellent | perte 0 – 0,02 |
  | Bon coup | perte 0,02 – 0,05 |
  | Imprécision | perte 0,05 – 0,10 |
  | Erreur | perte 0,10 – 0,20 |
  | Gaffe | perte 0,20 – 1,00 |
  | Grand coup | meilleur coup **et** coup unique : le deuxième meilleur perd ≥ 0,15 (seuil à calibrer) |
  | Occasion manquée | le coup précédent de l'adversaire était une erreur ou une gaffe, et le joueur n'en a pas profité (perte ≥ 0,10 par rapport au meilleur coup) |
  | Brillant | échecs seulement : meilleur coup ou excellent, qui **sacrifie du matériel** (solde matériel après la ligne principale inférieur d'au moins 2 points à l'avant-coup) sans que la position fût déjà gagnée avec une marge confortable |

  Les seuils de perte sont ceux de Chess.com ; ceux de « Grand coup »,
  d'« Occasion manquée » et de « Brillant » sont à calibrer sur de vraies
  parties au plan. « Grand coup » et « Occasion manquée » ne dépendent que des
  scores à la racine : hors échecs, ils n'existent que si `bg_search` expose le
  score de plusieurs coups racine. « Brillant » exige un décompte du matériel
  propre au jeu : réservé aux échecs.

- Exécution par **tranches** (coroutine, comme `bg_search`), barre de
  progression, annulable ; jamais de blocage de l'interface.
- Résultat mis en cache dans `<horodatage>.analyse` à côté de la partie ;
  invalidé si le journal change.

### Interface
Écran d'analyse : courbe de domination (dessinée au tampon, même chaîne que
`dessiner`), liste des coups critiques (très bons coups, erreurs, gaffes),
navigation coup par coup montrant le plateau, la classe, l'évaluation et le
meilleur coup alternatif.

## Tests et vérification
- Modules purs (`bg_partie`, `bg_analyse`, convertisseurs) : tests unitaires
  avec les faux de `test/` ; allers-retours export→import identiques ;
  parties de référence réelles (PGN, PDN) pour les convertisseurs.
- Moteurs : `rejouer!` ∘ `coups!` = identité sur des parties jouées par les
  moteurs entre eux (`test/arene`).
- Orientation : tests de conversion écran↔jeu retournée et normale.
- Chaque lot : suite `test/run.sh` complète, puis parcours dans l'émulateur
  (`nix run .#run-custom-plugins`, script de fumée existant).

## Hors périmètre
Compatibilité avec les anciennes sauvegardes ; PDN pour d'autres variantes ;
surlignage du dernier coup ; classe « coup théorique » (il faudrait un
livre d'ouvertures) ; modèle de Chess.com dépendant du classement du joueur
(nos seuils sont fixes) ; cloud ou
partage réseau.

# Lot 3 — Analyse de parties : plan d'implémentation

> **Pour les exécutants :** une tâche à la fois. Chaque tâche : tests d'abord
> (les voir échouer), implémentation, tests verts, commit. Lire
> `docs/formats.md` et les en-têtes de `bg_plateau.moon` (contrat `def`),
> `bg_uci.moon`, `bg_search.moon`, `adversaire.moon`, `adversaire_uci.moon`.

**Objectif :** analyser une partie (en cours ou archivée) : évaluer chaque
position, classer chaque coup (meilleur coup … gaffe), tracer la courbe du
taux de domination, lister les coups critiques et montrer le meilleur coup.
Stockfish pour les échecs, nos moteurs `bg_search` pour les autres jeux.

**Architecture :** `bg_analyse` (pur : conversion en probabilité de gain,
classification, sérialisation du résultat), deux évaluateurs asynchrones
(`bg_eval_uci`, `bg_eval_search`) qui rendent la même structure, une session
d'analyse (`bg_analyse_ui`) qui rejoue la partie position par position **sur le
moteur en cours sous instantané** (restitué à la fin), et une courbe
(`bg_courbe`) intégrés à la visionneuse du Lot 2.

**Spec :** `docs/superpowers/specs/2026-10-13-parties-et-analyse-design.md`
(Lot 3). **Prérequis :** Lot 2 fusionné pour la tâche 21 (visionneuse, liste de
parties) ; les tâches 18-20 n'en dépendent pas.

## Contraintes globales
- Mêmes règles MoonScript / tests / commits que les plans précédents (pas de
  `end`, `.moon` édités, `.lua` régénérés par `test/run.sh` et commités, aucun
  code legacy, `git add` ciblé, ne pas lancer la suite complète : `test_arene`
  dure plus de 10 minutes — lancer les tests nommés).
- **Aucun blocage de l'interface** : toute analyse tourne par tranches (≤ 100 ms
  de calcul entre deux rendus de la boucle `UIManager`), avec progression et
  annulation. Les évaluateurs sont non bloquants (rappel dans la boucle).
- **La partie en cours est restituée exactement** à la fin de l'analyse
  (annulée, terminée ou en erreur) : `def.exporter!` identique avant/après.
- Le moteur de partie est un singleton partagé (échecs, dames) : l'analyse ne
  doit jamais créer de second moteur de jeu ; elle rejoue par
  `def.rejouer prefixe` sous instantané (cf. visionneuse).
- Convention d'évaluation : pour chaque position `k` (k coups joués, k = 0..N),
  l'évaluateur rend la **probabilité de gain `wp` ∈ [0,1] du joueur au trait**,
  à meilleur jeu. Une position terminale vaut : joueur au trait vaincu → 0,
  nulle → 0,5, joueur au trait vainqueur → 1.
- Perte du coup `k` (joué à la position `k`, `0 ≤ k < N`) :
  `perte_k = max(0, wp_k − (1 − wp_{k+1}))`.

### Structure rendue par un évaluateur (contrat commun)
```
resultat = {
  meilleur  = <coup brut du journal> | nil,   -- meilleur coup de la position (nil si terminale)
  wp        = nombre [0,1],                   -- probabilité de gain du joueur au trait
  second_wp = nombre [0,1] | nil,             -- wp du deuxième meilleur coup (nil s'il n'y en a pas)
  terminale = vrai | faux,
}
evaluateur\evaluer demande, rappel     -- non bloquant ; rappel(resultat) une fois
   demande = {k, coups_uci = liste, position = objet position_ia}   -- champs selon l'évaluateur
evaluateur\annuler!                    -- abandonne l'évaluation en cours, sans rappel
evaluateur\fermer!                     -- idempotent
```

## Revue ciblée
- Position terminale (mat, pat, victoire, fin de partie) : pas de recherche,
  `wp` selon le résultat, jamais d'exception ni de `bestmove (none)` mal lu.
- Score de mat Stockfish (`score mate N` positif/négatif) → `wp` 1 / 0.
- Une seule réponse légale (pas de deuxième coup) : `second_wp = nil`, pas de
  « grand coup » abusif.
- Partie vide (0 coup) : analyse vide, pas d'erreur ; partie de 1 coup.
- Annulation en plein calcul : évaluateur et processus Stockfish fermés, partie
  restituée.
- Reprise d'une analyse déjà en cache : aucune réévaluation ; cache invalidé si
  le journal change.
- Orientation des courbes : toujours du point de vue du joueur 1 (blancs) quel
  que soit le joueur au trait ; passages (Othello) sans décalage de camp.

---

### Tâche 18 : `bg_analyse` (module pur)

**Fichiers :** créer `bg_analyse.moon`, `test/test_bg_analyse.moon`.

**Interfaces — produit :**
```
Analyse.wp_depuis_cp cp -> [0,1]             -- 1 / (1 + exp(-0.00368208 * cp)) (formule Lichess)
Analyse.wp_depuis_score score, echelle -> [0,1]   -- 1 / (1 + exp(-score / echelle)), pour bg_search
Analyse.SEUILS = {excellent: 0.02, bon: 0.05, imprecision: 0.10, erreur: 0.20, grand_ecart: 0.15}
Analyse.classer evals, coups, opts -> liste d'annotations {k, coup, meilleur, perte, classe, wp_avant, wp_apres}
   -- evals[k+1] = résultat d'évaluateur de la position k (k = 0..N), coups[k+1] = coup joué à la position k
   -- opts.materiel (option) : fonction(k, joueur) -> total matériel du joueur à la position k ; pour « brillant »
   -- opts.trait (option) : fonction(k) -> 1|2 joueur au trait à la position k
Analyse.domination evals, trait -> liste de nombres [-1,1] du point de vue du joueur 1 (blancs)
Analyse.serialiser resultat -> texte ; Analyse.parser texte -> resultat | nil
Analyse.critiques annotations -> liste des annotations de classe brillant, grand_coup, occasion_manquee, erreur, gaffe
```
**Classes** (ordre d'évaluation) : `brillant`, `grand_coup`, `meilleur`,
`excellent`, `bon`, `imprecision`, `erreur`, `gaffe`, `occasion_manquee`.
Règles exactes :
1. Si `coup == meilleur` de la position : classe `meilleur` ; devient
   `grand_coup` si `second_wp` existe et `wp_k − second_wp ≥ SEUILS.grand_ecart`.
2. Sinon, d'après `perte` : `< 0,02` excellent ; `< 0,05` bon ; `< 0,10`
   imprécision ; `< 0,20` erreur ; sinon gaffe.
3. `occasion_manquee` remplace `imprecision`/`erreur`/`gaffe` quand le coup
   précédent de l'adversaire était `erreur` ou `gaffe`, que `wp_k ≥ 0,75` (la
   position était nettement bonne grâce à cette faute) et que `perte ≥ 0,10`.
4. `brillant` (seulement si `opts.materiel` fourni) : classe `meilleur`,
   `excellent` ou `grand_coup`, `materiel(k+2, joueur) − materiel(k, joueur) ≤ −2`
   (sacrifice net sur deux demi-coups ; ne pas évaluer si `k+2 > N`), `wp_k < 0,90`
   (position pas déjà écrasante) et `1 − wp_{k+1} ≥ 0,45` (le coup n'est pas perdant).
5. Les positions terminales : `wp_{k+1}` selon le contrat ; un coup qui donne
   mat (`wp_{k+1} = 0` pour le joueur au trait suivant) a une perte 0.

- [ ] Étape 1 : tests (valeurs vérifiées à la main dans le test) : `wp_depuis_cp`
  (0 → 0,5 ; cp grand → ≈1), chaque seuil aux bornes (0,019 / 0,02 / 0,049 /
  0,05…), meilleur vs grand coup, occasion manquée (cas positif et négatifs),
  brillant (cas positif, sacrifice sans position gagnante requise, cas négatif
  position déjà gagnée), domination : alternance du trait, passage (même joueur
  deux fois de suite), sérialisation aller-retour, partie vide et partie à un coup.
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh bg_analyse` vert.
- [ ] Étape 5 : commit « analyse: classification des coups et domination (module pur) ».

---

### Tâche 19 : évaluateur Stockfish (`bg_eval_uci`) et matériel des échecs

**Fichiers :** créer `bg_eval_uci.moon`, `test/test_eval_uci.moon` ; modifier
`bg_uci.moon` (additif : analyse des lignes `info`), `board_games_chess.moon`
(`def.materiel`, `def.coup_vers_brut` identité), `test/test_bg_uci.moon`.

**Interfaces — consomme :** `Uci` (`demarrer`, `position`, `transport`),
`Analyse.wp_depuis_cp` (tâche 18). **Produit :**
```
Uci.methodes.multipv n          -- envoie « setoption name MultiPV value n »
Uci.methodes.chercher_profondeur d     -- « go depth d » ou chercher_temps ms ; ne change pas `chercher`
Uci.methodes.infos -> {[1] = {cp|mat, pv = {...}}, [2] = ...}   -- dernière info de chaque multipv
EvalUci.nouveau {chemin, uimanager, profondeur|temps} -> évaluateur (contrat commun)
def.materiel k_joueur -> total matériel du joueur au trait courant : P1 N3 B3 R5 Q9 (échecs seulement)
```
- Analyse des lignes `info … multipv M score cp X | mate Y … pv …` (M absent =
  1) ; `bestmove (none)` = position terminale (mat ou pat) → `terminale = true`
  (et `wp` 0 si le joueur au trait est mat, 0,5 si pat — déterminé par le dernier
  `score mate 0`/absence de coup : voir bg_uci et la sortie réelle de Stockfish).
- L'évaluateur est asynchrone : même mécanisme de sondage non bloquant que
  `adversaire_uci.moon`. `second_wp` vient de `multipv 2` si présent.
- Les tests unitaires utilisent un **transport factice** (comme
  `test/test_bg_uci.moon`) qui rejoue des lignes `info` réelles (copier ces
  lignes depuis une exécution réelle de `…/koreader-emulator…/koreader/stockfish`
  avec `MultiPV 2`, voir ci-dessous) ; **en plus**, un test d'intégration
  réel exécute le vrai binaire si présent (sinon `skip`) sur la position après
  `e2e4 e7e5` à profondeur 8 et vérifie `meilleur` légal et `wp` ∈ ]0,1[.
  Exemple de sortie réelle : `info depth 10 seldepth 14 multipv 1 score cp 123 … pv b1c3 g8f6 …` puis `multipv 2 score cp 112 … pv g1f3 …`, `bestmove b1c3 ponder g8f6`.
- [ ] Étape 1 : tests (factice + réel + matériel : position initiale = 39 par camp,
  après une prise, etc.) ; cas : mat (pas de coup), pat, un seul coup légal
  (pas de multipv 2), `score mate -3`.
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh eval_uci bg_uci adversaire_uci chess_def` vert.
- [ ] Étape 5 : commit « analyse: évaluateur Stockfish MultiPV et matériel des échecs ».

---

### Tâche 20 : évaluateur `bg_search` (dames, othello, latrunculorum, rithmomachie)

**Fichiers :** créer `bg_eval_search.moon`, `test/test_eval_search.moon` ;
modifier `bg_search.moon` (**additif** : `Recherche.scores_racine`), les `def`
de `board_games_checkers.moon`, `board_games_othello.moon`,
`board_games_latrunculorum.moon`, `board_games_rithmomachia.moon` (crochets
`def.coup_vers_brut`, `def.echelle_analyse`).

**Interfaces — consomme :** `Recherche` (`bg_search`), `def.position_ia!`,
tâche 18. **Produit :**
```
Recherche.scores_racine jeu, opts -> liste de {coup, score}   -- score de chaque coup à la racine, du point de vue du joueur au trait, recherche à profondeur fixe (opts.niveau | opts.profondeur), SANS élagage à la racine
EvalSearch.nouveau {uimanager, tranche, profondeur|niveau, echelle, coup_vers_brut} -> évaluateur (contrat commun)
def.coup_vers_brut coup, position -> chaîne du journal   -- inverse de la saisie : pour les dames via position\vers_clics + Notation ; othello index -> nom ; latrunculorum Logique.codage ; rithmomachie codage_coup
def.echelle_analyse -> nombre   -- échelle `K` de la logistique : wp = 1/(1+exp(-score/K))
```
- `Recherche.scores_racine` ne modifie ni la recherche normale ni ses tests ;
  elle réutilise `negamax` avec fenêtre pleine pour chaque coup de la racine
  (`jouer`, `-negamax(prof-1,-INF,INF)`, `annuler`).
- `meilleur` = coup de plus haut score (converti en brut par
  `def.coup_vers_brut`) ; `second_wp` = wp du 2ᵉ plus haut score (nil s'il y a
  un seul coup) ; position terminale (`jeu\fin! != nil`) → `terminale = true`
  sans recherche, `wp` selon le résultat.
- **Calibrage de l'échelle `K` par jeu** (obligatoire, documenté en commentaire
  du `def`) : mesurer, sur 30 positions issues de parties machine contre machine
  (graine fixe, `test/arene.moon` ou boucle directe), la valeur médiane de
  `|score|` à profondeur de l'analyse, et poser `K` tel que cette médiane
  corresponde à `wp ≈ 0,73` (K = médiane / 1). Écrire dans le commentaire les
  valeurs mesurées.
- Asynchrone : recherche par tranches via `coroutine` + `UIManager:scheduleIn`
  comme `adversaire.moon` (réutiliser son mécanisme de tranche/horloge).
- [ ] Étape 1 : tests : `scores_racine` (nombre de coups = nombre de coups légaux,
  le meilleur égale `Recherche.meilleur_coup` à profondeur identique sur 5
  positions), `coup_vers_brut` ∘ saisie = identité sur 20 coups de chaque jeu
  (`rejouer` d'une partie de la machine redonne le même journal), terminale,
  un seul coup légal, K calibré présent, non-blocage (tranche respectée avec un
  faux gestionnaire).
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh eval_search bg_search journal_dames journal_othello journal_latrunculorum journal_rithmomachia` vert (lancer **les tests `bg_search` et `ai_*` modifiés ou voisins**, pas la suite complète).
- [ ] Étape 5 : commit « analyse: évaluateur bg_search, scores à la racine, crochets des jeux ».

---

### Tâche 21 : session d'analyse, courbe, écran de résultats

**Fichiers :** créer `bg_courbe.moon`, `bg_analyse_ui.moon`,
`test/test_courbe.moon`, `test/test_analyse_ui.moon` ; modifier
`bg_visionneuse.moon` (boutons « Courbe » et « Critiques » si
`opts.annotations`), `bg_parties_ui.moon` (action « Analyser »), `bg_plateau.moon`
(« Analyser la partie en cours » dans le menu Parties).

**Interfaces — consomme :** tâches 11-20. **Produit :**
```
Courbe.dessiner bb, largeur, hauteur, domination, annotations, k_courant   -- ligne de domination [-1,1], axe 0, marqueurs des coups critiques, curseur
Courbe.case_depuis_x x, largeur, n -> k                                     -- pour le toucher
AnalyseUi.lancer base, partie                                               -- session complète
```
- Session : `snap = def.exporter!` ; pour `k = 0..N` : `def.rejouer prefixe`,
  `trait = def.joueur_au_trait!`, `position = def.position_ia!` (jeux de
  recherche), appel `evaluateur\evaluer`, attente du rappel (jamais bloquante),
  mise à jour d'un message de progression « Analyse… k / N » avec bouton
  Annuler ; à la fin : `Analyse.classer`, `Analyse.domination`, cache
  `<archive>.analyse` (`Analyse.serialiser`) à côté de la partie archivée (ou
  `<datadir>/bg_parties/<jeu>/en_cours.analyse` pour la partie en cours,
  invalidé quand le journal change) ; `def.importer snap` dans **tous** les cas
  de sortie.
- Écran de résultats : visionneuse avec `annotations(k)` = « <Classe> (−0,12) —
  meilleur : <coup> » ; bouton « Courbe » (plein écran, toucher pour sauter au
  coup) ; bouton « Critiques » (liste des coups critiques ; toucher = saut).
  Libellés français : meilleur coup, excellent, bon coup, imprécision, erreur,
  gaffe, grand coup, occasion manquée, brillant.
- Échecs sans binaire Stockfish : l'action « Analyser » affiche « Stockfish
  introuvable » et n'ouvre rien.
- [ ] Étape 1 : tests (faux évaluateur déterministe + faux UIManager) : session
  complète sur 6 coups ; annulation en cours (partie restituée,
  évaluateur fermé) ; cache relu sans réévaluation ; cache invalidé après un
  coup ; partie vide ; `Courbe.dessiner` : pixels attendus (axe, point, curseur)
  sur un tampon réel ou factice de `test/` ; `case_depuis_x` aller-retour ; échecs
  sans binaire.
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh courbe analyse_ui visionneuse parties_ui bg_plateau` vert.
- [ ] Étape 5 : commit « analyse: session, courbe, écran de résultats ».

---

### Tâche 22 : intégration, documentation, émulateur

- [ ] Tests : tous les fichiers de test (`ls test/test_*.moon`), **sauf `chess`
  et `arene`** : tout vert ; puis `test_arene` seul en arrière-plan avec un
  délai de 25 minutes.
- [ ] `docs/formats.md` : sections « Évaluation et classes » (formule, seuils,
  classes, définitions de grand coup / occasion manquée / brillant) et
  « Cache d'analyse » (format `.analyse`) ; `AGENTS.md` : renvoi.
- [ ] Émulateur (`test/smoke_emulateur.sh`, Xvfb, jamais la liseuse réelle) :
  **échecs** : jouer (ou importer un PGN réel) une partie d'environ 20 coups
  contenant une gaffe, ouvrir Parties → Analyser : voir la progression, puis
  les annotations coup par coup, la courbe (toucher pour sauter), les coups
  critiques ; vérifier à la main 3 évaluations/classes plausibles (gaffe
  évidente classée gaffe, mat annoncé) ; **dames, othello, latrunculorum,
  rithmomachie** : même parcours sur une partie courte ; annulation en cours ;
  rouvrir l'analyse (cache) ; la partie en cours est intacte après chaque
  fermeture. Aucune ligne `Traceback` / `attempt to` dans `emulateur.log`.
  Lire chaque capture.
- [ ] Commit « docs: analyse et classes de coups ».

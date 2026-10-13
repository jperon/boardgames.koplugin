# Lot 2 — Archive de parties, convertisseurs PGN / PDN / f5, visionneuse : plan

> **Pour les exécutants :** une tâche à la fois. Chaque tâche : tests d'abord
> (les voir échouer), implémentation, tests verts, commit. Le Lot 1 (journal,
> `def.coups` / `def.rejouer` / `def.noter_dernier`, `bg_notation`) est fait :
> lire `docs/formats.md` avant toute chose.

**Objectif :** conserver plusieurs parties archivées par jeu (fichier brut
commun), les reprendre, les rejouer coup par coup, les exporter / importer au
format standard (PGN échecs, PDN dames et checkers, suite `f5d6…` othello).

**Architecture :** deux modules purs (`bg_partie` : format brut ; `bg_archive` :
dossier, noms, lister/lire/écrire/supprimer), trois convertisseurs purs
(`bg_pgn`, `bg_pdn`, `bg_f5`), un module d'interface (`bg_parties_ui`) et une
visionneuse (`bg_visionneuse`) branchés sur la base `bg_plateau` par un bouton
« Parties ». Tout passe par le contrat `def` ; les moteurs de jeu ne changent
que par des crochets ajoutés au `def` de chaque jeu.

**Spec :** `docs/superpowers/specs/2026-10-13-parties-et-analyse-design.md`
(Lot 2).

## Contraintes globales
- Mêmes règles MoonScript et mêmes interdits que le plan du Lot 1 (pas de
  `end`, édition des `.moon`, `.lua` versionnés régénérés par `test/run.sh`,
  aucun code legacy, commentaires français sobres, `git add` ciblé).
- Les moteurs `bg_echecs` (singleton, état dans l'objet) et `bg_checkers` ne
  sont pas faits pour être instanciés plusieurs fois : **aucun convertisseur,
  export ou aperçu ne doit modifier la partie en cours.** Test obligatoire :
  `def.exporter!` avant == après chaque export/import.
- Les convertisseurs sont **purs** (aucun require KOReader) ; ils reçoivent un
  adaptateur de règles construit par le `def` du jeu.
- Format brut des coups : celui de `docs/formats.md` (aucun changement).
- Fichiers d'archive : `<datadir>/bg_parties/<jeu>/<AAAAMMJJ-HHMMSS>.bgp` ;
  fichiers d'échange : `<datadir>/bg_export/` (extensions `.pgn`, `.pdn`,
  `.txt` pour f5). `datadir` injectable pour les tests (comme
  `Reglages.data_dir` dans `bg_ouverture.moon`).
- Le résultat s'écrit `1-0`, `0-1`, `1/2-1/2` ou `*` (en cours).

## Revue ciblée
- Export puis import PGN/PDN/f5 : aller-retour identique des coups bruts sur
  des parties jouées par les moteurs entre eux (graine fixe) — y compris roque,
  prise en passant, promotion (échecs) ; rafle et dame volante (dames 10×10) ;
  passage (othello).
- Un fichier PGN/PDN réel, avec commentaires `{…}`, variantes `( … )`, numéros
  de coup, NAG `$1`, en-têtes inconnus, fins de ligne CRLF : l'import les
  ignore proprement ou refuse avec une erreur lisible, jamais d'exception.
- Archive : nom de fichier unique si deux parties sont archivées dans la même
  seconde ; fichier corrompu/illisible dans la liste → ignoré avec indication,
  jamais de plantage de la liste.
- Reprendre une partie archivée ne perd pas la partie en cours sans
  confirmation ; la visionneuse restitue exactement la partie en cours à la
  fermeture (`def.exporter!` identique avant/après).
- PDN : ambiguïté d'une rafle (deux chemins avec mêmes départ et arrivée) →
  premier coup légal, sans exception.

---

### Tâche 11 : `bg_partie` et `bg_archive` (modules purs)

**Fichiers :** créer `bg_partie.moon`, `bg_archive.moon`,
`test/test_bg_partie.moon`, `test/test_bg_archive.moon`.

**Interfaces — produit :**
```
Partie.nouvelle {jeu, coups, blancs, noirs, resultat, date, config} -> table partie
Partie.serialiser partie -> texte     -- en-têtes [Cle "valeur"] puis ligne de coups « a|b|c »
Partie.parser texte -> partie | nil, erreur
   -- ignore les en-têtes inconnus ; refuse un fichier sans [Jeu] ; coups = Notation.separer
   -- champs : jeu, date, blancs, noirs, resultat ("1-0"|"0-1"|"1/2-1/2"|"*"),
   --          config (table : machine, joueur, niveau), coups (liste)
Archive.dossier jeu -> chemin               -- <Archive.data_dir>/bg_parties/<jeu>
Archive.sauver partie -> chemin | nil, err  -- nom <AAAAMMJJ-HHMMSS>.bgp, suffixe -2, -3 si collision
Archive.lister jeu -> liste {chemin, partie|nil, erreur|nil} triée du plus récent au plus ancien
Archive.lire chemin -> partie | nil, err
Archive.supprimer chemin -> vrai | nil, err
Archive.data_dir = nil                       -- injection de test ; défaut : DataStorage:getDataDir() paresseux
Archive.maintenant = nil                     -- injection : fonction -> table os.date("*t")
```
- [ ] Étape 1 : tests : aller-retour `serialiser`/`parser` (config comprise,
  caractères `"` et `]` dans un nom de joueur échappés), fichier sans `[Jeu]`
  refusé, en-tête inconnu ignoré, ligne de coups vide = partie vide ;
  `Archive.sauver` deux fois dans la même seconde → deux fichiers ;
  `lister` trié ; un fichier corrompu → entrée avec `erreur` ; `supprimer`.
  Utiliser un dossier temporaire sous `./tests/tmp/` (voir comment les autres
  tests s'y prennent).
- [ ] Étape 2-4 : rouge, implémenter, `test/run.sh bg_partie bg_archive` vert.
- [ ] Étape 5 : commit « archive: format brut de partie et dossier d'archives ».

---

### Tâche 12 : PGN (échecs)

**Fichiers :** créer `bg_pgn.moon`, `test/test_pgn.moon` ; modifier
`board_games_chess.moon` (crochets du `def`), éventuellement `bg_echecs.moon`.

**Interfaces — consomme :** `CoupsUci` (`coups_uci.moon`), moteur `bg_echecs`
(`toucher`, `verifier_coup`, `case_menacee`, `creer_plateau`, `commencer`).
**Produit :**
```
Pgn.exporter coups_uci, entetes -> texte PGN     -- entetes : {Event, Site, Date, White, Black, Result, …}
Pgn.importer texte -> {entetes = {...}, coups = {coups UCI}} | nil, erreur
def.convertir_export format, partie -> texte     -- format "pgn" ; partie = table de bg_partie
def.convertir_import format, texte -> partie | nil, erreur
def.formats_echange -> {{id: "pgn", extension: "pgn", libelle: "PGN"}}
```
- SAN complet : pièce (`N B R Q K`, rien pour le pion), désambiguïsation
  minimale (colonne, puis rangée, puis les deux), `x`, case d'arrivée,
  promotion `=Q`, roque `O-O` / `O-O-O`, suffixes `+` et `#`, prise en passant
  comme une prise. L'export utilise une copie de travail du moteur, jamais le
  moteur de la partie en cours (voir contraintes).
- Import : lecture des en-têtes `[Clé "valeur"]`, texte des coups sans
  commentaires `{…}` ni `;…`, sans variantes `(…)`, sans NAG `$n`, sans
  numéros de coup, résultat final reconnu ; chaque SAN est résolu contre les
  coups légaux ; erreur lisible (« coup illégal n°N : Cxd5 ») sinon.
- [ ] Étape 1 : tests avec de **vraies parties** en fixtures dans le test :
  le mat du berger (`1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf7#`), une partie avec
  roque, prise en passant, promotion et désambiguïsation (à écrire à la main,
  sortie vérifiée à la main dans le test) ; aller-retour sur 20 parties
  aléatoires légales ; fichier CRLF avec commentaires et variantes ; coup
  illégal → erreur ; invariance de `def.exporter!`.
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh pgn chess_def journal_chess` vert.
- [ ] Étape 5 : commit « échecs: export et import PGN ».

---

### Tâche 13 : PDN (dames 10×10 et checkers 8×8)

**Fichiers :** créer `bg_pdn.moon`, `test/test_pdn.moon` ; modifier
`board_games_checkers.moon` (crochets du `def`).

**Interfaces — consomme :** `Notation`, `AiCheckers` / moteur `bg_checkers`
(générateur de coups complets : `AiCheckers.depuis_jeu`, `coups`,
`vers_clics`). **Produit :**
```
Pdn.numero x, y, taille -> n         -- numérotation des cases sombres 1..N depuis le haut, vue des blancs
Pdn.case n, taille -> x, y
Pdn.exporter coups_bruts, taille, entetes -> texte PDN
Pdn.importer texte, taille -> {entetes, coups = {coups bruts « c3 e5 g7 »}} | nil, erreur
def.convertir_export / def.convertir_import / def.formats_echange   -- id "pdn", extension "pdn"
```
- Numérotation : `n = (y-1) * (taille/2) + ceil(x/2)` pour une rangée dont la
  première case sombre est en colonne paire… à **déterminer en lisant le
  moteur** (cases sombres = `(x+y)` impair, `y = 1` en haut) puis à vérifier :
  sur 10×10 la case moteur (2,1) = 1 (b10), (1,2) = 6 ; sur 8×8 (2,1) = 1.
- En-têtes : `[GameType "20"]` (10×10) ou `"21"` (8×8 anglais), `[Event]`,
  `[Date]`, `[White]`, `[Black]`, `[Result]` ; coups `32-28`, `24x33` ;
  numérotation `1.`. Export : `x` quand il y a prise (à déterminer par rejeu :
  nombre de pièces avant/après), arrivée finale seulement pour une rafle.
  Import : accepte aussi `24x33x42` ; résout contre les coups légaux complets
  de la position (premier coup légal correspondant) ; ignore les commentaires
  `{…}`.
- [ ] Étape 1 : tests : numérotation (10×10 et 8×8, tous les 50 / 32 numéros,
  aller-retour), partie d'ouverture connue en fixture (écrire à la main 6 coups
  d'une partie réelle, résultat attendu vérifié), rafle exportée `AxC` et
  réimportée à l'identique, dame volante 10×10, 20 parties aléatoires légales
  aller-retour sur les deux tailles, CRLF + commentaires, coup illégal →
  erreur, invariance de `def.exporter!`.
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh pdn journal_dames ai_checkers` vert.
- [ ] Étape 5 : commit « dames: export et import PDN ».

---

### Tâche 14 : suite `f5d6…` (othello)

**Fichiers :** créer `bg_f5.moon`, `test/test_f5.moon` ; modifier
`board_games_othello.moon`.

**Produit :**
```
F5.exporter coups -> "f5d6c3…"                 -- coups = liste de noms de cases (journal othello)
F5.importer texte -> coups | nil, erreur       -- ignore espaces, retours, majuscules ; refuse un nom hors plateau
def.convertir_export format, partie -> texte   -- format "f5", extension "txt", libellé « Suite de coups (f5d6…) »
def.convertir_import format, texte -> partie | nil, erreur   -- vérifie la légalité par rejouer sur une copie ; passages automatiques
def.formats_echange
```
- [ ] Étape 1 : tests : aller-retour, `F5D6C3` majuscules, espaces/retours,
  nom invalide (`z9`), coup illégal → erreur lisible, partie avec passage
  rejouable, invariance de `def.exporter!`.
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh f5 journal_othello` vert.
- [ ] Étape 5 : commit « othello: export et import de la suite de coups ».

---

### Tâche 15 : bouton « Parties », archivage automatique, liste, reprise

**Fichiers :** créer `bg_parties_ui.moon`, `test/test_parties_ui.moon` ;
modifier `bg_plateau.moon`, `bg_barre.moon` si nécessaire, et les `def` des cinq
jeux uniquement pour ajouter `def.entetes_partie` (voir ci-dessous).

**Interfaces — consomme :** tâches 11-14 ; contrat `def` du Lot 1.
**Produit :**
```
def.entetes_partie! -> {blancs, noirs, resultat}      -- option ; défaut : "Humain"/"Machine (niveau N)" d'après config
BasePlateau.partie_courante -> partie (bg_partie)      -- jeu, coups = def.coups!, résultat = f(est_finie, vainqueur), config
BasePlateau.archiver -> chemin                         -- Archive.sauver partie_courante
BasePlateau.reprendre partie -> vrai | faux, err       -- def.rejouer partie.coups puis appliquer_config partie.config
Parties.ouvrir base                                    -- dialogue/liste (voir ci-dessous)
```
- Bouton « Parties » dans la barre (icône stock KOReader, mécanisme `bg_barre`
  des boutons extras) ; ouvre une liste (widget `Menu` de KOReader ou
  `ButtonDialog` paginé) : une ligne par partie archivée (date, adversaire,
  résultat, nombre de coups) ; fichiers illisibles signalés « illisible ».
  Touche sur une ligne → actions : **Reprendre**, **Rejouer** (tâche 16),
  **Exporter** (si `def.formats_echange`, écrit dans `<datadir>/bg_export/`
  avec message du chemin), **Supprimer** (confirmation). Entrée de liste
  « Archiver la partie en cours » et « Importer… » (liste des fichiers
  de `bg_export` dont l'extension correspond à un format du jeu ; import →
  `convertir_import` → `Archive.sauver`).
- Archivage **automatique** quand une partie se termine (une seule fois par
  partie : mémoriser un drapeau, remis à zéro par une nouvelle partie).
- « Reprendre » : si la partie en cours a au moins un coup et n'est pas finie,
  demander confirmation (réutiliser le garde-fou de `ouvrir_nouvelle_partie`).
  Après `rejouer`, la partie continue normalement (annulation et sauvegarde
  repartent de la position rejouée).
- [ ] Étape 1 : tests (avec les faux de `test/faux_koreader`, `faux_uimanager`) :
  `partie_courante` complète ; archivage auto une seule fois ; liste avec une
  entrée corrompue ; `reprendre` restitue exactement `def.coups!` ; confirmation
  quand une partie est en cours ; export écrit le bon fichier ; import crée une
  archive ; suppression avec confirmation.
- [ ] Étapes 2-4 : rouge, implémenter, `test/run.sh parties_ui bg_plateau bg_barre` + tests des jeux verts.
- [ ] Étape 5 : commit « parties: bouton, liste, archivage automatique, reprise, import/export ».

---

### Tâche 16 : visionneuse (rejouer coup par coup)

**Fichiers :** créer `bg_visionneuse.moon`, `test/test_visionneuse.moon` ;
brancher l'action « Rejouer » de `bg_parties_ui`.

**Interfaces — produit :**
```
Visionneuse.ouvrir base, partie, opts      -- widget plein écran modal
   opts.annotations -> fonction (k) -> {texte, classe}   -- option, utilisée au Lot 3
```
- Au `ouvrir` : `snap = base.def.exporter!` (état de la partie en cours).
  Affiche la position après `k` coups de `partie.coups` (`def.rejouer` de la
  tête de liste), avec `def.dessiner` et la même disposition que le plateau
  (réutiliser `bg_disposition`, la même taille de case), sans interaction sur
  le plateau. Barre : ⏮ début, ◀ précédent, ▶ suivant, ⏭ fin, ✕ fermer.
  Ligne d'état : « Coup k / N : blancs e2e4 » + `opts.annotations(k)` si fournie.
- Au `fermer` (et en cas d'erreur) : `base.def.importer snap` puis redessin :
  la partie en cours est **exactement** restituée.
- [ ] Étape 1 : tests : navigation (début/fin/bornes), état de la partie en
  cours identique après fermeture (`def.exporter!`), annotation affichée, coup
  illégal dans l'archive → message et arrêt propre sans casser la partie en
  cours, ouverture sur une partie vide.
- [ ] Étapes 2-4 : rouge, implémenter, tests verts.
- [ ] Étape 5 : commit « parties: visionneuse coup par coup ».

---

### Tâche 17 : intégration, documentation, émulateur

- [ ] Suite complète sans l'arène : `test/run.sh $(ls test/test_*.moon | sed 's|test/test_||;s|\.moon||' | grep -v -E '^(chess|arene)$')` → tout vert.
- [ ] `docs/formats.md` : sections « Archive » (format `.bgp`, dossier), « Formats d'échange » (PGN, PDN, f5, avec un exemple de chaque) ; `AGENTS.md` : renvoi.
- [ ] Émulateur (`test/smoke_emulateur.sh`, jamais sur la liseuse réelle), par jeu :
  jouer quelques coups, ouvrir « Parties », archiver, voir la ligne dans la
  liste, **Rejouer** (navigation ◀ ▶, plateau correct, fermeture = partie en
  cours intacte), **Exporter** (échecs/dames/othello : fichier présent,
  contenu lu), **Importer** ce fichier (nouvelle ligne), **Reprendre** une
  archive, **Supprimer**. Importer en plus un vrai PGN et un vrai PDN fournis
  par un humain ou récupérés dans les tests. Aucune ligne `Traceback` / `attempt
  to` dans `emulateur.log`. Captures lues une par une.
- [ ] Commit « docs: archive et formats d'échange ».

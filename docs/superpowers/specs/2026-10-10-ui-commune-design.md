# Interface commune des jeux — design

Date : 2026-10-10. Statut : validé par l'utilisateur (barre unifiée à icônes, plateau jamais réduit, factorisation).

## Objectifs

1. **Une seule interface** pour les cinq jeux : mêmes boutons (icônes, pas de texte), mêmes emplacements, mêmes comportements : *Nouvelle partie…*, *Annuler*, *Réglages*, *Quitter*, plus des boutons propres à un jeu.
2. **Le plateau n'est jamais réduit** pour faire de la place : il prend la plus grande taille possible ; la barre et le texte d'état occupent l'espace libre, calculé à partir des dimensions de l'écran et du plateau.
3. **Factorisation** : le cycle de vie commun (ouverture directe sur la partie en cours, dialogue de nouvelle partie, contrôleur de machine, sauvegarde/reprise, annulation, fermeture propre) est écrit **une fois** dans une base ; chaque jeu ne contient plus que ce qui lui est propre (règles d'affichage, interaction, extras). Cible : supprimer au moins 800 des ~2 800 lignes des cinq `board_games_*.moon`.
4. Corriger par construction les défauts de cette session : rappel en `=>`, dialogue masqué (modalité), fuite de zones tactiles à la fermeture, collisions de noms de modules.

## Modules (tous préfixés `bg_`, MoonScript, un fichier = une responsabilité)

| Module | Rôle | Pur ? |
|---|---|---|
| `bg_disposition` | calcul de la disposition : plateau maximal, bande libre, orientation et grille de la barre, taille des icônes | oui |
| `bg_historique` | pile d'instantanés de la partie (borne 300), `pousser`, `annuler`, `peut_annuler` | oui |
| `bg_ouverture` (existe) | choix reprise / nouvelle partie humaine, réglages mémorisés, confirmation | oui |
| `bg_barre` | construit la barre d'icônes (widget) selon la disposition ; appui long = nom du bouton | non |
| `bg_plateau` | **base** des plateaux : `BasePlateau.etendre def` renvoie le widget d'un jeu | non |

### `bg_disposition.calculer {ecran_w, ecran_h, colonnes, lignes, nb_boutons, taille_min_icone, taille_max_icone, texte_min_h, texte_min_w, marge}`
Renvoie `{plateau: {x, y, w, h, u}, barre: {x, y, w, h, orientation: "ligne"|"colonne", cols, lignes, icone, mode: "cote"|"superpose"}, texte: {x, y, w, h}, reduit: faux|vrai}`.
- `u` = côté d'une case (entier) ; le plateau (colonnes×lignes cases, carré ou rectangulaire, p. ex. 8×16) est le **plus grand** possible : `u = floor(min((ecran_w - 2 marge)/colonnes, (ecran_h - 2 marge)/lignes))`, aligné en haut à gauche avec la marge.
- L'espace libre est la plus grande bande restante (sous le plateau si elle est plus grande que celle de droite, sinon à droite). La barre y est placée : en ligne si la bande est horizontale, en colonne si elle est verticale ; icônes de côté `icone = clamp(taille_min_icone, bande/..., plafond)` en grille (plusieurs lignes ou colonnes si besoin) ; le texte d'état prend le reste de la bande.
- **Place minimale du texte** : `texte_min_h` (défaut 0) et `texte_min_w` (défaut 0) donnent la place *nécessaire* au texte d'état (le jeu la déduit de sa police et de ses lignes de statut). Quand l'un des deux est > 0, plusieurs **candidats** sont évalués dans la bande retenue :
  - `mode = "cote"` : la disposition historique (bande verticale : texte à gauche, colonne(s) d'icônes à droite ; bande horizontale : texte en haut, rangée(s) en bas) ;
  - `mode = "superpose"` : bande verticale — texte **en haut** sur toute la largeur de la bande, icônes en **grille** en bas sur toute la largeur, avec k = 1..nb_boutons colonnes (`icone = min(floor(bande.w/k), floor(hauteur dispo/ceil(n/k)), taille_max_icone)`), remplissage par **rangées** (`orientation = "ligne"`, pour que `bouton_rect` reste cohérent) ; symétriquement en bande horizontale — texte à **gauche** (pleine hauteur), icônes en grille à droite.
  On retient le candidat qui donne la **plus grande icône** tout en garantissant `texte.w ≥ texte_min_w` et `texte.h ≥ texte_min_h` ; à icône égale, `"cote"` l'emporte. `barre.mode` publie le candidat retenu (diagnostic/tests). Avec les défauts (0/0) seul `"cote"` est évalué : comportement historique **strictement inchangé**.
- Cas limite : si la bande ne permet pas `taille_min_icone` (ou les minima de texte), le plateau est réduit **du strict nécessaire** et `reduit = vrai`. Si même au plateau minimal les minima de texte sont inatteignables (valeurs démesurées par rapport à l'écran), repli sur la disposition historique `"cote"` au plateau **maximal**, sans mentir sur le diagnostic : `reduit = faux`.
- Tests : portrait 800×1100, paysage 1918×1165, presque carré 1000×1000, très étroit, plateaux 8×8, 10×10, 8×16, nombre de boutons de 4 à 10 ; invariants : rien ne déborde de l'écran, rien ne se chevauche, plateau non réduit quand l'espace suffit ; plus un cas figé « 8×8 sur 1072×1448 sans minima » (disposition historique) et un cas « 8×16 + texte_min 200/250 » (superposé, icône > 44 px, ≥ 2 colonnes).

### `bg_historique`
`H = Historique.nouveau borne` ; `H\pousser instantane` (chaîne) ; `H\annuler!` → instantané précédent ou nil ; `H\peut_annuler!` ; `H\vider!`. Un instantané = l'export texte de la partie (`jeu\exporter!` pour les moteurs, la sérialisation existante ailleurs).

### Annuler
Contre la machine : retire la paire (coup de la machine puis dernier coup humain) ; si la machine réfléchit, annule la réflexion puis retire le dernier coup humain ; à deux joueurs : retire un coup. Bouton grisé quand rien à annuler. Après annulation, l'état est sauvegardé et la machine **ne rejoue pas** tant que ce n'est pas son tour.

### `bg_plateau` : base avec méthodes à fournir par chaque jeu (`def`)
Données : `nom` (clé de sauvegarde et des réglages), `titre`, `colonnes`, `lignes`, `taille_min_icone` (défaut).
Cycle de vie fourni par la base (le jeu ne le réécrit pas) : `init` (disposition, tampon, zones tactiles), `onShow` (décision d'ouverture via `bg_ouverture` ; dialogue modal une seule fois), routage des taps (case selon l'orientation), tour de la machine (réflexion, blocage des taps, application du coup, sauvegarde), nouvelle partie (confirmation, dialogue, mémorisation des réglages), annulation, réglages, sauvegarde/reprise (config + partie), `onCloseWidget` (annule la réflexion, ferme le contrôleur, vide `ges_events`, déplanifie).
À fournir par le jeu :
- `def.nouvelle_partie_humaine!`, `def.exporter!` → chaîne, `def.importer chaine` ;
- `def.est_finie!`, `def.coups_joues!` → entier ;
- `def.dessiner bb, u, ctx` (dessine plateau et pièces ; `ctx` : orientation, sélection, marques, nuit) ;
- `def.tap cx, cy` → vrai si l'état a changé (interaction humaine propre au jeu : sélection, destinations, enchaînements…) ;
- `def.texte_statut!` → lignes de texte ;
- `def.cote_humain cfg` / `def.a_la_machine!` → au tour de la machine ? ;
- `def.position_ia!` (objet pour le contrôleur) et `def.appliquer_coup_machine coup` ;
- `def.controleur niveau` (par défaut `Adversaire`; `AdversaireUci` pour les échecs), `def.machine_possible!` (échecs : binaire trouvé) ;
- `def.boutons_extra` : liste de `{icone, nom, rappel, actif}` (Terminer, Réintroduire…) ;
- `def.avant_dialogue rappel` (optionnel : rithmomachie → écran des victoires avant le dialogue) ;
- `def.orientation cfg` (retourné si l'humain joue les noirs/le second joueur).

### `bg_barre`
Construit les icônes avec les icônes stock de KOReader (vérifier leur présence dans `resources/icons`, ne pas créer de ressources) ; boutons standard dans cet ordre : *Nouvelle partie…*, *Annuler*, *Réglages*, *Quitter* ; puis les extras. Appui long : affiche le nom. Mode nuit respecté.

## Plan de migration
1. Fondation : `bg_disposition`, `bg_historique`, `bg_barre`, `bg_plateau` avec **l'Othello** comme premier adoptant (le plus simple) ; tests purs + smoke émulateur à plusieurs tailles d'écran.
2. Les quatre autres jeux (dames, échecs, latrunculorum, rithmomachie) en parallèle, chacun supprimant son code dupliqué.
3. Mesures finales : lignes des cinq `board_games_*.moon` avant/après ; test de non-régression : toutes les suites existantes vertes ; smoke de chaque jeu (ouverture, coup, annulation, nouvelle partie, reprise, fermeture) à 800×1100 et en paysage.

## Contraintes
MoonScript idiomatique (pas de `class` pour les modules KOReader, rappels en `->`), modules `bg_`, dialogues `modal: true`, aucun `=>` passé comme rappel, `AGENTS.md` à jour.

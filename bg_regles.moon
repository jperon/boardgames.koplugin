-- bg_regles.moon
-- Textes de regles en francais simple, pour humains et enfants.
-- Module PUR : aucun require, aucune entree/sortie, aucun appel a KOReader.
--
-- Interface (contrat respecte a la lettre) :
--   Regles = require "bg_regles"
--   Regles.texte nom  -> chaine (paragraphes separes par "\n\n"), ou nil
--   Regles.titre nom  -> chaine, ou nil
-- Cles `nom` : "othello", "checkers", "dames", "chess", "chess960",
-- "latrunculorum", "rithmomachia", "go", "traversal". "chess960" est la
-- variante 960 des echecs (def.regles_nom du plateau, cf. bg_plateau).
--
-- Toute affirmation vient des sources citees en commentaire avant chaque
-- texte. En cas de doute, le texte reste general.
-- Les chaines sont assemblees avec table.concat (paragraphes separes par une
-- ligne vide -> "\n\n") pour garder des lignes courtes et lisibles.

-- Source : bg_othello.moon (plateau 8x8, verifier_coup, passer, scores,
-- coup_possible) et board_games_othello.moon (texte_statut : passe, gagnants,
-- "Match nul"). Les noirs commencent (bg_othello.moon : @joueur = 2).
texte_othello = table.concat {
  "But du jeu"
  ""
  "L'Othello se joue à deux sur un plateau de huit cases sur huit. Chaque joueur a des pions d'une couleur : les blancs ou les noirs."
  ""
  "Au départ, quatre pions sont posés au centre du plateau, et les noirs commencent."
  ""
  "Comment on joue"
  ""
  "À ton tour, tu poses un pion sur une case vide. Ton pion doit coller à une ligne de pions adverses, avec un de tes pions au bout de cette ligne."
  ""
  "Alors les pions adverses de la ligne se retournent et deviennent des pions à toi. Une seule pose peut retourner des pions dans plusieurs directions."
  ""
  "Si tu ne peux pas poser de pion, tu passes ton tour. Pour jouer, touche simplement la case vide où tu veux poser ton pion."
  ""
  "Comment on gagne"
  ""
  "La partie s'arrête quand le plateau est plein, ou quand un joueur n'a plus de pions du tout."
  ""
  "Celui qui a le plus de pions sur le plateau gagne. Si les deux joueurs ont le même nombre de pions, c'est un match nul."
  ""
  "Remarque sur l'écran"
  ""
  "L'écran montre à tout moment le nombre de pions blancs et de pions noirs. Il indique aussi à qui c'est le tour, et annonce quand un joueur doit passer."
}, "\n"

-- Source : bg_checkers.moon (board_size 8, pawn_captures_backward = false,
-- king_flying = false, capture obligatoire, enchainement force, promotion en
-- fin de tour ; test/ai_checkers_ref.moon l.16-23 : AUCUNE regle de prise
-- majoritaire) et board_games_checkers.moon (def_dames 8 : variante "checkers",
-- 12 pions, bouton "Coups", texte d'etat "Prise obligatoire").
texte_checkers = table.concat {
  "But du jeu"
  ""
  "Le Checkers est un jeu de dames américaines sur un plateau de huit cases sur huit. Les blancs et les noirs ont chacun douze pions, posés sur les cases sombres."
  ""
  "Les blancs commencent. Le but est de capturer les pions adverses et d'empêcher l'autre de jouer."
  ""
  "Comment on joue"
  ""
  "Un pion avance d'une case en diagonale, vers l'avant, sur une case vide."
  ""
  "Pour prendre un pion adverse, tu sautes par-dessus lui et tu te poses sur la case vide juste derrière. La prise est obligatoire : si tu peux prendre, tu dois prendre."
  ""
  "Après une prise, si le même pion peut encore prendre, il continue sa série."
  ""
  "Quand un pion atteint la dernière rangée, il devient une dame. Sur ce plateau, la dame se déplace d'une case en diagonale, en avant comme en arrière."
  ""
  "Pour jouer, touche une de tes pièces pour la sélectionner, puis touche la case d'arrivée. Le bouton Coups affiche des points sur les cases possibles."
  ""
  "Le texte d'état, sous le plateau, rappelle quand la prise est obligatoire."
  ""
  "Comment on gagne"
  ""
  "Tu gagnes si ton adversaire n'a plus de pions, ou s'il ne peut plus jouer aucun coup."
}, "\n"

-- Source : bg_checkers.moon (board_size 10, pawn_captures_backward = true,
-- king_flying = true, dame "volante", capture obligatoire, enchainement force,
-- regle de la quantite — seules les rafles qui prennent le plus de pieces sont
-- legales, retrait differe des pieces prises en fin de rafle, promotion en fin
-- de tour) et board_games_checkers.moon (def_dames 10 : variante "dames",
-- 20 pions, bouton "Capture"). Nulles FFJD dans bg_nulles_dames.moon.
texte_dames = table.concat {
  "But du jeu"
  ""
  "Les Dames internationales se jouent sur un plateau de dix cases sur dix. Les blancs et les noirs ont chacun vingt pions, posés sur les cases sombres."
  ""
  "Les blancs commencent. Le but est de capturer les pions adverses et d'empêcher l'autre de jouer."
  ""
  "Comment on joue"
  ""
  "Un pion avance d'une case en diagonale, vers l'avant. Pour prendre, il saute par-dessus un pion adverse et se pose juste derrière."
  ""
  "Ici, un pion peut aussi prendre en arrière. La prise est obligatoire : si tu peux prendre, tu dois prendre."
  ""
  "La prise du plus grand nombre de pièces est obligatoire. Si deux façons de prendre prennent le même nombre de pièces, tu choisis librement ; une dame compte pour une pièce, comme un pion."
  ""
  "Après une prise, si le même pion peut encore prendre, il continue sa série. Les pièces prises restent sur le plateau jusqu'à la fin de la série, puis sont retirées."
  ""
  "Quand un pion termine son tour sur la dernière rangée, il devient une dame. La dame est dite « volante » : elle glisse en diagonale aussi loin qu'elle veut."
  ""
  "Elle peut aussi prendre un pion adverse à distance, si la case derrière lui est libre."
  ""
  "Toucher une de tes pièces t'oblige à la jouer."
  ""
  "Pour jouer, touche une de tes pièces pour la sélectionner, puis touche la case d'arrivée."
  ""
  "Le bouton Coups affiche les cases possibles, et le texte d'état signale la prise obligatoire."
  ""
  "Comment on gagne"
  ""
  "Tu gagnes si ton adversaire n'a plus de pions, ou s'il ne peut plus jouer aucun coup."
  ""
  "Match nul"
  ""
  "La partie est nulle si la même position apparaît trois fois, ou si vingt-cinq coups passent sans déplacer de pion ni prendre."
  ""
  "Deux dames contre une dame sont nulles tout de suite. Trois dames, deux dames et un pion, ou une dame et deux pions contre une dame sont nulles après seize coups de chaque côté."
}, "\n"

-- Source : bg_echecs.moon (deplacement de chaque piece : Pion l.89-105, Roi et
-- roque l.107-121, Dame/Fou/Tour/Cavalier l.122-152, prise en passant l.290-295,
-- promotion l.296-298, refus d'un coup laissant le roi en echec l.280-289) et
-- board_games_chess.moon (est_finie : plus aucun coup legal, dialogue de
-- promotion). Aucune nulle par repetition ni regle des 50 coups : le texte
-- reste vague sur la nulle.
texte_chess = table.concat {
  "But du jeu"
  ""
  "Aux échecs, les blancs et les noirs déplacent leurs pièces sur un échiquier de huit cases sur huit. Le but est de faire échec et mat : le roi adverse est attaqué et ne peut plus s'échapper."
  ""
  "Les blancs commencent."
  ""
  "Comment on joue"
  ""
  "Chaque pièce a sa façon de se déplacer. Le pion avance d'une case, ou de deux au premier coup, et prend en diagonale."
  ""
  "La tour va tout droit. Le fou va en diagonale. La dame va tout droit et en diagonale."
  ""
  "Le cavalier fait un saut en L et peut passer par-dessus les pièces. Le roi avance d'une case dans toutes les directions."
  ""
  "On ne peut pas laisser son roi en danger : un coup qui met ton roi en échec est refusé. Deux coups spéciaux existent, le roque avec une tour, et la prise en passant."
  ""
  "Un pion qui atteint la dernière rangée est promu : tu choisis alors une dame, une tour, un fou ou un cavalier."
  ""
  "Touche une de tes pièces pour la sélectionner, puis touche la case d'arrivée."
  ""
  "Comment on gagne"
  ""
  "Tu gagnes par échec et mat. La partie peut aussi se terminer par un match nul."
}, "\n"

-- Source : la decision de l'utilisateur (2026-10-11) et le moteur reel
-- ai_latrunculorum.moon (phases §1, pas ou saut simple §2, capture par
-- sandwich et en coin §3, marquage puis retrait differe §4 avec choix de la
-- piece a retirer, liberation §5, fin §6), decrits dans
-- docs/regles/latrunculorum-reference.md. Latrunculorum.md du plugin ne fait
-- plus autorite pour les deplacements et les captures. Les blancs commencent.
texte_latrunculorum = table.concat {
  "But du jeu"
  ""
  "Le Latrunculorum est un ancien jeu de guerre, sur un grand plateau de huit cases sur huit. Chaque joueur a vingt petites pièces : les blanches et les noires. Les blancs commencent."
  ""
  "Le but est d'enfermer les pièces de l'adversaire pour les prendre une à une. À la fin, celui qui a le plus de pièces gagne."
  ""
  "Comment on joue"
  ""
  "D'abord, on pose. Chacun pose une pièce à tour de rôle, sur une case vide, jusqu'à en avoir vingt. Pendant la pose, on ne prend rien."
  ""
  "Ensuite, on bouge. À chaque tour, tu choisis UNE de tes pièces et tu la déplaces d'une seule case, tout droit (haut, bas, gauche ou droite), vers une case vide."
  ""
  "Tu peux aussi faire sauter ta pièce par-dessus UNE seule de tes propres pièces, si la case juste derrière est vide."
  ""
  "Ce saut ne prend jamais personne, et un coup ne contient qu'un seul saut. On ne saute jamais un adversaire, ni deux pièces à la suite, ni une pièce déjà marquée."
  ""
  "La prise, c'est le sandwich : une pièce adverse coincée entre deux de tes pièces, sur une même ligne ou une même colonne, est prise."
  ""
  "Dans un coin, tes deux pièces sur les deux cases voisines suffisent."
  ""
  "Attention : c'est ton coup qui prend, pas la pièce qui se glisse entre deux ennemis. Et tu n'es jamais obligé de prendre."
  ""
  "Une pièce prise reste sur le plateau, mais elle est marquée : elle ne bouge plus, elle ne prend rien, et on ne peut pas la sauter."
  ""
  "La pièce reste marquée un tour de plus. C'est l'adversaire qui joue d'abord, puis c'est ton tour à toi."
  ""
  "Ce n'est qu'au tour suivant que son maître enlève la pièce. Il a donc tout un tour pour tenter de la sauver."
  ""
  "Si tu as plusieurs pièces marquées, tu les retires une par une, à ton rythme : à chaque tour, le jeu te demande laquelle enlever, tu touches celle-là."
  ""
  "Dernier truc : si, à ton tour, tu arrives à enfermer l'une des deux pièces qui bloquent une pièce marquée, cette pièce est sauvée et redevient active."
  ""
  "Au toucher : touche une de tes pièces, puis la case d'arrivée. Quand on te le demande, touche la pièce marquée à retirer."
  ""
  "Comment on gagne"
  ""
  "Tu gagnes si tu as le plus de pièces à la fin."
  ""
  "La partie s'arrête aussi quand un joueur n'a presque plus de pièces, ou quand il ne peut plus bouger."
  ""
  "Si rien n'est pris pendant soixante demi-coups, la partie est nulle."
}, "\n"

-- Source : docs/regles/rithmomachia-reference.md (pièces et mouvements §1,
-- captures §2 : rencontre, embûche, assaut, puissance/racine, progression,
-- encercllement, captures multiples ; tour §3 ; retour de pièce §4 ; victoires
-- au choix avant la partie §5, passées par l'ecran) et
-- board_games_rithmomachia.moon (ecran "Conditions de victoire", bouton
-- "Réintroduire"). Les noirs commencent (rithmomachia.moon l.329). Le détail
-- est dans le dossier docs du plugin.
texte_rithmomachia = table.concat {
  "But du jeu"
  ""
  "La Rithmomachie est un jeu très ancien, à mi-chemin entre les échecs et les mathématiques. Il se joue sur un plateau de huit colonnes sur seize lignes."
  ""
  "Chaque camp, les blancs et les noirs, a des pièces en forme de rond, de triangle ou de carré. Chaque pièce porte un nombre."
  ""
  "Comment on joue"
  ""
  "Les pièces se déplacent en ligne droite, sans sauter, ou avec un petit décalage sur le côté. Un mouvement qui saute ne prend jamais de pièce : il sert à fuir."
  ""
  "Le rond avance d'une case en diagonale, le triangle de deux cases et le carré de trois, en ligne droite."
  ""
  "On capture une pièce adverse par une relation entre les nombres : par exemple deux pièces de même valeur qui se rencontrent."
  ""
  "Une pièce peut aussi être capturée si elle est la somme, la différence, le produit ou le quotient de deux autres."
  ""
  "Il existe encore la capture par encerclement : elle a lieu quand une pièce ne peut plus bouger du tout."
  ""
  "Quand tu captures une pièce, elle rejoint ta réserve. À la place d'un déplacement, tu peux réintroduire une de ces pièces dans ta moitié du plateau."
  ""
  "Le bouton Réintroduire sert à cela."
  ""
  "Comment on gagne"
  ""
  "Au début de la partie, l'écran te propose des conditions de victoire. Tu choisis celles qui comptent, par exemple capturer assez de pièces ou un certain total de valeurs."
  ""
  "La partie s'arrête quand une condition choisie est remplie. Le détail complet des règles se trouve dans le dossier docs du plugin."
}, "\n"

-- Source : bg_go.moon (plateau taille x taille, verifier_coup : « occupée »,
-- « suicide » (absence de liberte et aucune capture) et « ko » (superko
-- POSITIONNEL : la position resultante a deja ete vue) ; passer / deux_passes :
-- deux passages consecutifs terminent la partie ; camps 1 = noirs, 2 = blancs,
-- les noirs commencent), bg_go_score.moon (decompte chinois par surface :
-- pierres + region vide bordee par une seule couleur ; komi ajoute au blanc)
-- et board_games_go.moon (bouton « Passer », bouton « Taille » 9/13/19,
-- aide : un point sur chaque coup legal). Regle chinoise, sans marquage des
-- pierres mortes (lot 5) : le texte le dit.
texte_go = table.concat {
  "But du jeu"
  ""
  "Le Go se joue à deux sur un goban, c'est-à-dire une grille de lignes qui se croisent. Sur chaque croisement, on pose une pierre : noire pour un joueur, blanche pour l'autre. Les noirs commencent."
  ""
  "Le but est de contrôler le plus d'espace : on appelle territoire un espace vide entouré par tes pierres. Le joueur qui contrôle le plus de territoire à la fin gagne."
  ""
  "Comment on joue"
  ""
  "Chaque fois qu'un joueur pose une pierre, il regarde ses voisines : celles qui touchent la sienne en haut, en bas, à gauche ou à droite."
  ""
  "On compte les croisements libres qui entourent la pierre : ce sont ses libertés."
  ""
  "Si un joueur adverse est entièrement entouré et n'a plus aucune liberté, toutes ses pierres sont prises et disparaissent du goban."
  ""
  "Une pierre ne peut pas se suicider : poser une pierre qui n'aurait aucune liberté est refusé."
  ""
  "Une position déjà jouée ne peut pas être rejouée : reprendre immédiatement la pierre adverse après une prise est refusé. C'est la règle du ko."
  ""
  "Si tu n'as rien à poser, ou si tu veux le faire exprès, tu passes ton tour avec le bouton Passer. Deux passages de suite terminent la partie."
  ""
  "Comment on gagne"
  ""
  "À la fin, on compte à la chinoise : chaque camp additionne ses pierres posées et les points vides qu'il contrôle."
  ""
  "Un espace vide entouré par les deux couleurs, ou par aucune pierre, ne compte pour personne."
  ""
  "Le blanc reçoit en plus un komi de 7,5 points, pour équilibrer la partie. Le camp qui a le plus de points gagne."
  ""
  "Dans ce jeu, aucune pierre n'est retirée avant le décompte : les pierres qui restent sur le goban comptent pour leur camp."
  ""
  "Les boutons de l'écran"
  ""
  "Le bouton Passer laisse passer le tour. Le bouton Taille change la taille du goban, entre 9 sur 9, 13 sur 13 et 19 sur 19, et relance une partie neuve."
  ""
  "L'option « Afficher mes mouvements possibles » ajoute un petit point sur chaque croisement où tu peux poser, et un petit carré sur celui que le ko interdit."
}, "\n"

-- Source : spec docs/superpowers/specs/2026-10-20-traversal-design.md §1
-- (plateau, pièces, déplacement, combat, sortie et score, fin de partie) et
-- §11 (résolutions D1 à D15), adossés au moteur de référence officiel
-- <https://www.traversalgame.com> (module localGameEngine, relevé le
-- 2026-10-20) ; résumé dans docs/regles/traversal-reference.md. Chaque
-- paragraphe ci-dessous reprend une affirmation de ce résumé :
--   - plateau 10x10, hauteurs 0..16, |Δh| <= 2 entre cases orthogonales (§1
--     « Plateau », D6) ;
--   - pièces : mouvement + force = 6 ; Explorateur 5/1 avec pas diagonal ou
--     saut orthogonal de 2 cases en ignorant la hauteur, saut par-dessus une
--     case vide seulement (§1 tableau, D3, D4) ; Avant-garde 4/2, +1 si le
--     coût MINIMAL jusqu'à la cible vaut exactement 4 (§1, D10) ;
--     Sentinelle 3/3, victoire immédiate si elle est la première sortie (§1) ;
--   - déplacement orthogonal, un pas coûte |Δh| + 1, aucune traversée de
--     pièce, la case de départ n'est jamais une destination, pas de passe
--     (§1 « Déplacement ») ;
--   - attaque = entrée sur la case ennemie, sans adjacence exigée au départ
--     (§1 « Combat », D2) ; modificateur de hauteur entre la case de DÉPART
--     DU TOUR et la cible (D15), renforts des amis adjacents à la cible (D11),
--     défense +1 par ami adjacent au défenseur, attaque légale si attaque >=
--     défense (§1) ;
--   - sortie depuis la rangée de sortie avec >= 1 point de mouvement restant,
--     score = force de la pièce (§1 « Sortie et score », D1) ;
--   - fin : Sentinelle sortie la première, deux pièces sorties, élimination
--     (D14), limite de 200 plis avec départage (D8, D9), répétition (D13),
--     camp bloqué perd (D5) ; ordre d'évaluation du §1.
texte_traversal = table.concat {
  "But du jeu"
  ""
  "Traversal est un jeu de stratégie à deux, sur un terrain en relief. Chaque camp a six pièces, deux de chaque type."
  ""
  "Le but est de sortir tes pièces : chacune rapporte des points égaux à sa force. Les blancs commencent."
  ""
  "Le plateau"
  ""
  "Le plateau fait dix cases sur dix. Chaque case a une hauteur de 0 à 16 ; deux cases voisines diffèrent d'au plus deux."
  ""
  "Les pièces"
  ""
  "L'Explorateur a un mouvement de 5 et une force de 1."
  ""
  "Au lieu du déplacement normal, l'Explorateur peut faire un pas en diagonale, ou sauter deux cases tout droit, sans tenir compte de la hauteur. Le saut ne passe jamais par-dessus une pièce."
  ""
  "L'Avant-garde a un mouvement de 4 et une force de 2. Elle gagne 1 en attaque si le plus court chemin jusqu'à la cible coûte exactement 4."
  ""
  "La Sentinelle a un mouvement de 3 et une force de 3. Si elle sort la première, son camp gagne tout de suite."
  ""
  "Se déplacer"
  ""
  "Une pièce avance case par case, sans diagonale, et peut tourner en chemin."
  ""
  "Un pas coûte la différence de hauteur plus 1 : à plat, 1 point ; monter ou descendre de 2 coûte 3."
  ""
  "On ne traverse jamais une pièce, amie ou ennemie, et on ne revient pas sur sa case de départ. Chaque tour, une seule pièce joue ; on ne passe pas."
  ""
  "Attaquer"
  ""
  "Pour attaquer, tu entres sur la case ennemie, si le chemin tient dans ton mouvement, même si elle est loin."
  ""
  "Ta force d'attaque est la force de ta pièce, plus 1 si tu pars d'une case plus haute que la cible, moins 1 si tu pars plus bas, plus la force des autres pièces amies collées à la cible."
  ""
  "La défense est la force de la cible, plus 1 par pièce amie collée à elle. Tu ne peux attaquer que si l'attaque gagne ou fait égalité : l'ennemi est pris et ta pièce prend sa place."
  ""
  "Sortir et marquer"
  ""
  "Depuis la dernière rangée, avec au moins 1 point de mouvement restant, une pièce peut sortir. On marque sa force."
  ""
  "Fin de la partie"
  ""
  "Si une Sentinelle sort la première, son camp gagne tout de suite. La partie s'arrête aussi après deux pièces sorties : le plus haut score gagne, une égalité est une nulle."
  ""
  "Si un camp n'a plus aucune pièce sur le plateau, la partie s'arrête : chaque camp ajoute à son score la force de sa plus forte pièce encore sur le plateau, et le plus haut score gagne."
  ""
  "Après 200 coups, on départage au score, puis par la pièce la plus proche de la sortie, la plus forte à distance égale."
  ""
  "Si la même suite de positions revient trois fois de suite, c'est une nulle. Un camp qui n'a aucun coup possible perd."
}, "\n"

-- Source : bg_echecs.moon (chaine_960_valide, lignes_960, generer_position_960 :
-- fous de couleurs opposees, roi entre les deux tours, noirs en miroir ;
-- ROI_FINAL_960 / TOUR_FINALE_960, roque_960_valide : roi en g/c et tour en
-- f ou d, cases de parcours libres, roi pas en echec et ne traversant aucune
-- case menacee ; viser_tour_960 / toucher : le roi vise sa tour ou sa case
-- d'arrivee) et board_games_chess.moon (def_pour mode_960 : regles_nom =
-- "chess960" ; texte_statut « Chess 960 — n° N »). Le reste des regles est
-- celui des echecs : le texte le renvoie a `texte_chess` sans le recopier.
texte_chess960 = table.concat {
  "But du jeu"
  ""
  "Le Chess 960, aussi appelé échecs aléatoires Fischer, se joue comme les échecs, sur un échiquier de huit cases sur huit. Le but est le même : faire échec et mat."
  ""
  "La position de départ"
  ""
  "Au lieu de la position classique, les pièces de la dernière rangée sont tirées au sort parmi 960 positions."
  ""
  "Les deux fous sont toujours sur des couleurs opposées, le roi est toujours entre les deux tours, et les noirs ont la même position que les blancs, en miroir."
  ""
  "Le numéro de la position tirée est affiché sous le plateau. Le bouton Nouvelle partie en tire une autre."
  ""
  "Pour tout le reste, les règles sont celles des échecs : les mêmes pièces, les mêmes déplacements, la prise en passant et la promotion."
  ""
  "Le roque"
  ""
  "Après le roque, le roi arrive en g pour le petit roque et en c pour le grand roque. La tour arrive en f ou en d."
  ""
  "Les cases entre le roi, la tour et leurs cases d'arrivée doivent être libres."
  ""
  "Le roi ne doit pas être en échec, et il ne traverse aucune case attaquée."
  ""
  "Comment on joue"
  ""
  "Touche ton roi, puis touche la case d'arrivée : g pour le petit roque, c pour le grand roque. Tu peux aussi toucher ta propre tour."
  ""
  "Touche une de tes pièces pour la sélectionner, puis touche la case d'arrivée."
}, "\n"

textes = {
  othello: texte_othello
  checkers: texte_checkers
  dames: texte_dames
  chess: texte_chess
  chess960: texte_chess960
  latrunculorum: texte_latrunculorum
  rithmomachia: texte_rithmomachia
  go: texte_go
  traversal: texte_traversal
}

titres = {
  othello: "Règles de l'Othello"
  checkers: "Règles du Checkers"
  dames: "Règles des Dames"
  chess: "Règles des Échecs"
  chess960: "Règles du Chess 960"
  latrunculorum: "Règles du Latrunculorum"
  rithmomachia: "Règles de la Rithmomachie"
  go: "Règles du Go"
  traversal: "Règles de Traversal"
}

Regles = {
  texte: (nom) -> textes[nom]
  titre: (nom) -> titres[nom]
}

return Regles

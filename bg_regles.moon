-- bg_regles.moon
-- Textes de regles en francais simple, pour humains et enfants.
-- Module PUR : aucun require, aucune entree/sortie, aucun appel a KOReader.
--
-- Interface (contrat respecte a la lettre) :
--   Regles = require "bg_regles"
--   Regles.texte nom  -> chaine (paragraphes separes par "\n\n"), ou nil
--   Regles.titre nom  -> chaine, ou nil
-- Cles `nom` : "othello", "checkers", "dames", "chess", "latrunculorum",
-- "rithmomachia".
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
-- promotion en fin de tour ; test/ai_checkers_ref.moon l.16-23 : prise
-- majoritaire NON imposee) et board_games_checkers.moon (def_dames 10 :
-- variante "dames", 20 pions, bouton "Coups", "Prise obligatoire").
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
  "Ici, un pion peut aussi prendre en arrière. La prise est obligatoire, et après une prise, si le même pion peut encore prendre, il continue."
  ""
  "Quand un pion termine son tour sur la dernière rangée, il devient une dame. La dame est dite « volante » : elle glisse en diagonale aussi loin qu'elle veut."
  ""
  "Elle peut aussi prendre un pion adverse à distance, si la case derrière lui est libre."
  ""
  "Pour jouer, touche une de tes pièces pour la sélectionner, puis touche la case d'arrivée. Le bouton Coups affiche les cases possibles, et le texte d'état signale la prise obligatoire."
  ""
  "Comment on gagne"
  ""
  "Tu gagnes si ton adversaire n'a plus de pions, ou s'il ne peut plus jouer aucun coup."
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

-- Source : docs/regles/latrunculorum-reference.md (phases §1, mouvements et
-- sauts §2, capture forcee §2, captures par encerclement et en coin §3, retrait
-- differe §4, fin de partie §5) et board_games_latrunculorum.moon (phase 1 de
-- pose, selection, enchainement, bouton "Terminer", retrait des pieces
-- capturees, texte d'etat). Les blancs commencent.
texte_latrunculorum = table.concat {
  "But du jeu"
  ""
  "Le Latrunculorum est un ancien jeu de stratégie, sur un plateau de huit cases sur huit. Les blancs et les noirs ont chacun vingt pièces."
  ""
  "Le but est de capturer le plus de pièces adverses possible. Les blancs commencent."
  ""
  "Comment on joue"
  ""
  "La partie commence par une pose : chacun pose ses pièces à tour de rôle. Aucune capture pendant cette première phase."
  ""
  "Ensuite, une pièce se déplace d'une case, tout droit, sur une case vide. Elle peut aussi sauter par-dessus une pièce voisine et se poser juste derrière."
  ""
  "Sauter une pièce adverse la capture, et les sauts peuvent s'enchaîner. Si un saut qui capture est possible, seuls les sauts sont permis."
  ""
  "Une pièce est aussi capturée quand elle est coincée entre deux pièces adverses, sur deux côtés opposés. Dans un coin, deux pièces voisines suffisent."
  ""
  "Les pièces prises sont d'abord marquées sur le plateau, puis retirées au début du tour suivant."
  ""
  "Touche une de tes pièces, puis la case d'arrivée. Le bouton Terminer clôt un enchaînement de sauts."
  ""
  "Comment on gagne"
  ""
  "Tu gagnes si tu as le plus de pièces à la fin. La partie s'arrête aussi quand il ne reste presque plus de pièces à un joueur, ou qu'il ne peut plus jouer. Elle peut être nulle."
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

textes = {
  othello: texte_othello
  checkers: texte_checkers
  dames: texte_dames
  chess: texte_chess
  latrunculorum: texte_latrunculorum
  rithmomachia: texte_rithmomachia
}

titres = {
  othello: "Règles de l'Othello"
  checkers: "Règles du Checkers"
  dames: "Règles des Dames"
  chess: "Règles des Échecs"
  latrunculorum: "Règles du Latrunculorum"
  rithmomachia: "Règles de la Rithmomachie"
}

Regles = {
  texte: (nom) -> textes[nom]
  titre: (nom) -> titres[nom]
}

return Regles

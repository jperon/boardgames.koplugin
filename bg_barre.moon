-- bg_barre.moon
-- Fondation partagee : construction de la barre d'icones commune aux jeux.
--
-- La barre est decrite par une liste de boutons : 5 boutons STANDARD dans
-- l'ordre fixe, puis les extras propres au jeu. Chaque bouton recoit son
-- rectangle depuis bg_disposition.bouton_rect ; le plateau s'en sert a la fois
-- pour l'affichage et pour le routage des taps/appuis longs.
--
-- La BASE (bg_plateau) ajoute a ces extras le bouton « Parties », present dans
-- la barre de tous les jeux : il porte l'action « parties » (pas « extra »),
-- donc def.action_extra — qui ne concerne que les extras du jeu — ne le capte
-- jamais.
--
--   b = Barre.construire {disposition, peut_annuler, extras}
--   b.boutons -> [
--     {icone, nom, action, actif, rect, dim}
--     ...
--   ]
--   Barre.trouver b, x, y           -- bouton dont le rect contient (x, y), ou nil
--   Barre.declencher bouton         -- false si inactif ; sinon appelle rappel
--   Barre.widget b                  -- groupe d'IconWidget (affichage)
--   Barre.afficher_nom nom          -- appui long : bulle non bloquante
--
-- ICONES STOCK choisies (resources/icons/mdlight, aucune ressource creee) :
--   * Nouvelle partie : "cre.render.reload" — deux fleches circulaires, le
--     sens « recommencer » le plus proche d'une nouvelle partie ;
--   * Annuler           : "chevron.left"     — fleche vers la gauche = retour
--     en arriere (undo) ;
--   * Reglages          : "appbar.settings"   — engrenage ;
--   * Règles            : "notice-question"   — point d'interrogation (aide),
--     meme icone que la ConfirmBox de KOReader ;
--   * Quitter           : "exit"              — porte de sortie ;
--   * extras            : icone fournie par le jeu (doit etre une icone stock ;
--     aucune ressource graphique n'est creee).
--
-- L'appui long affiche le nom via InfoMessage (modal: true pour passer au-dessus
-- du plateau, mais non bloquant : un tap le referme).
Disposition = require("bg_disposition").Disposition

Barre = {}

-- Icônes stock : nom, libellé et action symbolique des boutons standard.
Barre.standard = {
  {icone: "cre.render.reload", nom: "Nouvelle partie", action: "nouvelle_partie"}
  {icone: "chevron.left", nom: "Annuler", action: "annuler"}
  {icone: "appbar.settings", nom: "Réglages", action: "reglages"}
  {icone: "notice-question", nom: "Règles", action: "regles"}
  {icone: "exit", nom: "Quitter", action: "quitter"}
}

-- Bouton « Parties », ajouté par la BASE (bg_plateau) à la barre de tous les
-- jeux : c'est une entrée de la barre comme une autre, mais son action est la
-- sienne (« parties ») et non celle d'un extra du jeu. Son icône est un
-- hamburger stock (resources/icons/mdlight/appbar.menu.svg).
Barre.PARTIES = "Parties"
Barre.icone_parties = "appbar.menu"

-- Fabrique d'icône (injectable en test).
Barre.new_icon = (nom, taille) ->
  (require "ui/widget/iconwidget")\new icon: nom, width: taille, height: taille

-- Taille maximale par defaut d'une icone, en pixels : Screen:scaleBySize(64),
-- soit environ 64 dp (unite independante de la densite ; a 160 dpi, ~64 px).
-- La base (bg_plateau) l'utilise sauf si le jeu fournit def.taille_max_icone ;
-- le reglage utilisateur « Taille des icones » peut la remplacer.
Barre.taille_max_icone = ->
  Device = require "device"
  if Device.screen.scaleBySize
    Device.screen\scaleBySize 64
  else
    64

-- Construit la description de la barre. Pur (seul bg_disposition est requis).
--   opts.disposition : résultat de Disposition.calculer
--   opts.peut_annuler : Annuler actif ? (défaut vrai)
--   opts.extras : [{icone, nom, rappel, actif}]
Barre.construire = (opts={}) ->
  d = assert opts.disposition, "disposition manquante"
  boutons = {}
  for s in *Barre.standard
    b = {icone: s.icone, nom: s.nom, action: s.action, actif: true}
    b.actif = opts.peut_annuler != false if s.action == "annuler"
    boutons[#boutons + 1] = b
  for e in *(opts.extras or {})
    -- Le bouton « Parties » de la BASE porte sa PROPRE action : il ne doit
    -- jamais être capté par def.action_extra (réservé aux extras du jeu).
    action = if e.nom == Barre.PARTIES then "parties" else "extra"
    boutons[#boutons + 1] = {
      icone: e.icone
      nom: e.nom
      action: action
      rappel: e.rappel
      actif: e.actif != false
    }
  for i, b in ipairs boutons
    b.rect = Disposition.bouton_rect d, i
    b.dim = not b.actif
  {boutons: boutons, disposition: d}

-- Bouton dont le rectangle contient le point (x, y).
Barre.trouver = (barre, x, y) ->
  for b in *barre.boutons
    r = b.rect
    if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h
      return b
  nil

-- Déclenche un bouton : inactif -> rien (faux) ; sinon appelle son rappel
-- éventuel et renvoie vrai.
Barre.declencher = (b) ->
  return false unless b and b.actif
  b.rappel! if b.rappel
  true

-- Groupe d'icônes positionnées par leur rect absolu (le plateau est en 0,0).
Barre.widget = (barre) ->
  Group = require "ui/widget/overlapgroup"
  g = Group\new {}
  for b in *barre.boutons
    ic = Barre.new_icon b.icone, b.rect.w
    ic.dim = true unless b.actif
    ic.overlap_offset = {b.rect.x, b.rect.y}
    b.icone_widget = ic
    g[#g + 1] = ic
  g

-- Appui long : affiche le nom du bouton sans bloquer.
Barre.afficher_nom = (nom) ->
  InfoMessage = require "ui/widget/infomessage"
  UIManager = require "ui/uimanager"
  UIManager\show InfoMessage\new text: nom, modal: true
  true

{
  :Barre
}
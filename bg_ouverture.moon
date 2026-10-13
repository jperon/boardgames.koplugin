-- bg_ouverture.moon
-- Module partagé « fondation » : logique d'ouverture d'un jeu et réglages
-- mémorisés. Le préfixe bg_ est obligatoire (des plugins voisins portent des
-- noms génériques : ouverture.lua, reglages.lua…).
--
-- Logique PURE : aucun require de KOReader au chargement. Les modules KOReader
-- (ui/widget/button, datastorage, luasettings) ne sont chargés qu'à l'appel,
-- paresseusement, ce qui permet de tester le module sans KOReader.
--
-- Les API sont appelées avec un point (pas de self implicite) :
--   Ouverture.choisir {existe, finie, config, defauts}
--     -> {mode: "reprendre", config: cfg}
--     -> {mode: "nouvelle_humaine", config: {machine: false, joueur: 1, niveau: …}}
--   Ouverture.camp_depuis_couleur couleur [, tirage] -> 1|2
--   Ouverture.doit_confirmer {coups_joues, finie} -> vrai si >0 coups et non finie
--   Reglages.charger nom_jeu -> {niveau, joueur, victoires?, analyse_fond}
--   Reglages.sauver nom_jeu, table
--   Ouverture.bouton_nouvelle_partie {texte, rappel} -> Button KOReader

Ouverture = {}

-- Valeurs par défaut d'une ouverture « nouvelle partie humaine ».
Ouverture.defauts = {niveau: 5, joueur: 1}

-- Décide du mode d'ouverture.
--
--   existe : une sauvegarde de partie existe-t-elle ?
--   finie  : cette sauvegarde est-elle terminée ?
--   config : configuration de la partie sauvegardée (adversaire, couleur,
--            niveau) ; rendue telle quelle en mode « reprendre ».
--   defauts: réglages mémorisés (niveau, couleur) servant de valeurs par
--            défaut au lancement d'une partie à deux joueurs.
Ouverture.choisir = (opts) ->
  opts or= {}
  defauts = opts.defauts or {}
  if opts.existe and not opts.finie
    {mode: "reprendre", config: opts.config}
  else
    {mode: "nouvelle_humaine", config: {machine: false, joueur: Ouverture.camp_depuis_couleur(defauts.couleur), niveau: defauts.niveau or 5}}

-- Camp de l'humain (1 = blancs, 2 = noirs) pour une couleur mémorisée :
-- "noirs" -> 2, sinon 1. « hasard » est TIRÉ à chaque nouvelle partie ;
-- `tirage` est injectable (un simple tirage -> 1|2) pour les tests.
Ouverture.camp_depuis_couleur = (couleur, tirage) ->
  if couleur == "noirs"
    return 2
  if couleur == "hasard"
    return (tirage or math.random) 1, 2
  1

-- Faut-il demander confirmation avant d'abandonner la partie en cours ?
-- (au moins un coup joué et partie non terminée)
Ouverture.doit_confirmer = (opts) ->
  opts or= {}
  n = opts.coups_joues or 0
  n > 0 and not opts.finie

-- Construit le bouton KOReader « Nouvelle partie ». Le rappel est appelé par
-- KOReader comme une fonction simple, sans argument : le fournir en `->`.
Ouverture.bouton_nouvelle_partie = (opts) ->
  opts or= {}
  Button = require "ui/widget/button"
  Button\new {
    text: opts.texte or "Nouvelle partie"
    callback: opts.rappel
    bordersize: opts.bordersize or 1
    padding: opts.padding or 5
  }

-- =========================================================================
-- Réglages mémorisés (par jeu) : derniers niveau / couleur / victoires.
-- Stockage par LuaSettings de KOReader, dans
-- <datadir>/bg_reglages_<jeu>.lua. Les entrées de stockage sont injectables
-- pour les tests (Reglages.data_dir, Reglages.new_settings).
-- =========================================================================

Reglages = {}
-- `aide` : option commune a tous les jeux, « afficher les mouvements
-- possibles », desactivee par defaut et definissable PAR JOUEUR
-- ({j1, j2} : joueur 1 = blancs/premier, joueur 2 = noirs/second).
-- `un_joueur` : vrai si l'humain joue contre la machine (par defaut NON :
-- ces jeux sont sociaux, on joue a deux). `couleur` : camp de l'humain
-- ("blancs" | "noirs" | "hasard", tire au debut de chaque nouvelle partie).
-- `analyse_fond` : vrai si l'analyse en arrière-plan de la partie en cours est
-- active (par defaut OUI, contrairement a `un_joueur` : seule une valeur FAUSSE
-- explicite la desactive, une valeur absente ou non booleenne valant vrai).
Reglages.defauts = {
  niveau: 5
  joueur: 1
  aide: {j1: false, j2: false}
  un_joueur: false
  couleur: "blancs"
  analyse_fond: true
}

-- Normalise la couleur memorisee : "noirs" | "hasard" | sinon "blancs".
Reglages.couleur_propre = (c) ->
  if c == "noirs" or c == "hasard" then c else "blancs"

-- Injection de test : répertoire de données et fabrique de LuaSettings.
Reglages.data_dir = nil
Reglages.new_settings = nil

Reglages.nom_fichier = (nom_jeu) -> "bg_reglages_#{nom_jeu}.lua"

Reglages.repertoire = ->
  Reglages.data_dir or (require "datastorage")\getDataDir!

Reglages.chemin = (nom_jeu) ->
  "#{Reglages.repertoire!}/#{Reglages.nom_fichier nom_jeu}"

-- Ouvre (ou crée) le fichier de réglages du jeu. `new_settings` permet
-- d'injecter un double en test ; sinon on utilise LuaSettings de KOReader.
Reglages.ouvrir = (nom_jeu) ->
  chemin = Reglages.chemin nom_jeu
  if Reglages.new_settings
    Reglages.new_settings chemin
  else
    (require "luasettings")\open chemin

Reglages.charger = (nom_jeu) ->
  s = Reglages.ouvrir nom_jeu
  r = {}
  for cle in *{"niveau", "joueur", "victoires", "delai", "aide", "un_joueur", "couleur", "analyse_fond"}
    v = s\readSetting cle
    r[cle] = v if v != nil
  r.niveau = Reglages.defauts.niveau if r.niveau == nil
  r.joueur = Reglages.defauts.joueur if r.joueur == nil
  r.aide = Reglages.aide_propre r.aide
  r.un_joueur = false unless r.un_joueur == true
  r.couleur = Reglages.couleur_propre r.couleur
  r.analyse_fond = Reglages.analyse_fond_propre r.analyse_fond
  r

-- Normalise l'option « mouvements possibles » en {j1, j2} booleens : copie
-- neuve a chaque appel (jamais de partage avec Reglages.defauts), faux/faux
-- si rien de memorise ou si la valeur n'est pas une table.
Reglages.aide_propre = (a) ->
  if a and type(a) == "table"
    {j1: a.j1 and true or false, j2: a.j2 and true or false}
  else
    {j1: false, j2: false}

-- Normalise l'option « analyse en arrière-plan » : DÉFAUT VRAI. Seule une
-- valeur FAUSSE explicite la désactive ; une valeur absente, ou qui n'est pas
-- le booléen faux (chaîne, nombre, table…), vaut vrai.
Reglages.analyse_fond_propre = (a) ->
  if a == false then false else true

Reglages.sauver = (nom_jeu, valeurs) ->
  s = Reglages.ouvrir nom_jeu
  for cle, v in pairs (valeurs or {})
    s\saveSetting cle, v
  s\flush! if s.flush
  s\close! if s.close
  true

{
  :Ouverture
  :Reglages
}

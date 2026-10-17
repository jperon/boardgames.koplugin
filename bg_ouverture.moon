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
--   Ouverture.choisir {existe, finie, config, defauts, echelle}
--     -> {mode: "reprendre", config: cfg}
--     -> {mode: "nouvelle_humaine", config: {machine: false, joueur: 1, niveau: …}}
--   Ouverture.camp_depuis_couleur couleur [, tirage] -> 1|2
--   Ouverture.doit_confirmer {coups_joues, finie} -> vrai si >0 coups et non finie
--   Reglages.charger nom_jeu [, echelle] -> {niveau, joueur, victoires?, analyse_fond,
--                                            eval_coup, meilleur_coup}
--   Reglages.sauver nom_jeu, table
--   Ouverture.bouton_nouvelle_partie {texte, rappel} -> Button KOReader
--
-- Échelles de difficulté : le niveau d'un jeu est normalisé par une ÉCHELLE
-- {min, max, pas, defaut, libelle} (cf. `Ouverture.echelle_propre`, plus bas).

import floor, max from math

Ouverture = {}

-- Valeurs par défaut d'une ouverture « nouvelle partie humaine ».
Ouverture.defauts = {niveau: 5, joueur: 1}

-- Échelle de difficulté par défaut, commune aux jeux qui n'en surchargent
-- aucune : un niveau 1..10.
Ouverture.echelle_defaut = {min: 1, max: 10, pas: 1, defaut: 5, libelle: "niveau"}

-- Échelle des échecs : la difficulté est le NIVEAU ELO du moteur
-- (UCI_LimitStrength + UCI_Elo, spin 1350..2850 de Stockfish 11), par pas de
-- 50, 1800 par défaut. Aucun cran « Maximum ».
Ouverture.echelle_elo = {min: 1350, max: 2850, pas: 50, defaut: 1800, libelle: "Elo"}

-- Complète une échelle (éventuellement partielle ou absente) : chaque champ
-- manquant reprend celui de `Ouverture.echelle_defaut`. Renvoie une table
-- NEUVE : la modifier n'altère jamais l'échelle d'origine (partagée).
Ouverture.echelle_propre = (e) ->
  e or= Ouverture.echelle_defaut
  {
    min: e.min or Ouverture.echelle_defaut.min
    max: e.max or Ouverture.echelle_defaut.max
    pas: e.pas or Ouverture.echelle_defaut.pas
    defaut: e.defaut or Ouverture.echelle_defaut.defaut
    libelle: e.libelle or Ouverture.echelle_defaut.libelle
  }

-- Ramène un niveau SUR les crans d'une échelle (minimum + pas * k), borné au
-- maximum. `nil` ou valeur non numérique -> le DÉFAUT de l'échelle.
Ouverture.niveau_borne = (echelle, n) ->
  e = Ouverture.echelle_propre echelle
  n = tonumber n
  if n == nil
    e.defaut
  else
    n = floor n
    n = max e.min, n
    k = floor((n - e.min) / e.pas + 0.5)
    v = e.min + k * e.pas
    if v > e.max then e.max else v

-- Normalise un niveau MÉMORISÉ (réglages, config de partie) : hors de
-- l'échelle du jeu -> le défaut de CETTE échelle, jamais la valeur conservée.
-- Aucune compatibilité avec une ancienne échelle : un « 5 » laissé par une
-- version où les échecs jouaient en 1..10 vaut 1800.
Ouverture.niveau_propre = (echelle, n) ->
  e = Ouverture.echelle_propre echelle
  n = tonumber n
  if n == nil or floor(n) < e.min or floor(n) > e.max
    e.defaut
  else
    Ouverture.niveau_borne e, n

-- Libellé du niveau dans l'interface : première lettre du libellé en capitale
-- (« Niveau : 5 », « Elo : 1800 »).
Ouverture.libelle_niveau = (echelle, n) ->
  e = Ouverture.echelle_propre echelle
  debut = e.libelle\sub 1, 1
  debut = debut\upper! if debut\match "%l"
  "#{debut}#{e.libelle\sub 2} : #{Ouverture.niveau_propre e, n}"

-- Décide du mode d'ouverture.
--
--   existe : une sauvegarde de partie existe-t-elle ?
--   finie  : cette sauvegarde est-elle terminée ?
--   config : configuration de la partie sauvegardée (adversaire, couleur,
--            niveau) ; rendue telle quelle en mode « reprendre ».
--   defauts: réglages mémorisés (niveau, couleur) servant de valeurs par
--            défaut au lancement d'une partie à deux joueurs.
--   echelle: (option) échelle de difficulté du jeu ; un niveau mémorisé hors
--            de cette échelle retombe sur son défaut (cf. niveau_propre).
Ouverture.choisir = (opts) ->
  opts or= {}
  defauts = opts.defauts or {}
  if opts.existe and not opts.finie
    {mode: "reprendre", config: opts.config}
  else
    {mode: "nouvelle_humaine", config: {machine: false, joueur: Ouverture.camp_depuis_couleur(defauts.couleur), niveau: Ouverture.niveau_propre(opts.echelle, defauts.niveau)}}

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
-- `eval_coup` / `meilleur_coup` : options d'ENTRAINEMENT, INDEPENDANTES et
-- DESACTIVEES par defaut (contrairement a `analyse_fond` : seule une valeur
-- VRAIE explicite les active, une valeur absente ou non booleenne valant
-- faux). Elles n'ont d'effet QUE si `analyse_fond` est actif, et seulement
-- pour un jeu qui tient un journal (def.coups).
Reglages.defauts = {
  niveau: 5
  joueur: 1
  aide: {j1: false, j2: false}
  un_joueur: false
  couleur: "blancs"
  analyse_fond: true
  eval_coup: false
  meilleur_coup: false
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

-- `echelle` (option) : échelle de difficulté du jeu, passée par le plateau
-- (def.echelle_niveau). Sans elle, le niveau est rendu tel qu'il est mémorisé
-- (réservé aux appels qui ne connaissent pas le jeu) ; avec elle, une valeur
-- hors échelle devient le défaut de l'échelle.
Reglages.charger = (nom_jeu, echelle) ->
  s = Reglages.ouvrir nom_jeu
  r = {}
  for cle in *{"niveau", "joueur", "victoires", "delai", "aide", "un_joueur", "couleur", "analyse_fond", "eval_coup", "meilleur_coup"}
    v = s\readSetting cle
    r[cle] = v if v != nil
  r.niveau = Ouverture.niveau_propre(echelle, r.niveau) if echelle
  r.niveau = Reglages.defauts.niveau if r.niveau == nil
  r.joueur = Reglages.defauts.joueur if r.joueur == nil
  r.aide = Reglages.aide_propre r.aide
  r.un_joueur = false unless r.un_joueur == true
  r.couleur = Reglages.couleur_propre r.couleur
  r.analyse_fond = Reglages.analyse_fond_propre r.analyse_fond
  r.eval_coup = Reglages.bouton_propre r.eval_coup
  r.meilleur_coup = Reglages.bouton_propre r.meilleur_coup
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

-- Normalise une option booleenne DESACTIVEE par defaut (`eval_coup`,
-- `meilleur_coup`) : seule la valeur VRAIE explicite l'active ; une valeur
-- absente, ou qui n'est pas le booleen vrai (chaine, nombre, table…), vaut
-- faux.
Reglages.bouton_propre = (a) ->
  if a == true then true else false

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

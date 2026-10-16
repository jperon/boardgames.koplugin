-- bg_partie.moon
-- Format brut d'une partie archivée (extension `.bgp`) : une table simple,
-- sérialisable en texte, et son aller-retour. Module PUR (aucun require de
-- KOReader) : `bg_archive` ne fait que la lire et l'écrire sur disque.
--
--   Partie.nouvelle {jeu, date, blancs, noirs, resultat, config, coups}
--     -> table partie ; `resultat` vaut "1-0" | "0-1" | "1/2-1/2" | "*"
--        (partie en cours), `config` = {machine, joueur, niveau} et, pour les
--        jeux à taille variable (Go), `taille`, `coups` = liste des coups BRUTS
--        du jeu (voir docs/formats.md).
--   Partie.serialiser partie -> texte
--   Partie.parser texte -> partie | nil, erreur
--   Partie.resultat_connu resultat -> vrai | faux
--
-- Texte produit : des en-têtes `[Cle "valeur"]` (un champ chacun), puis une
-- ligne `Coups a|b|c` (séparateur de `Notation.joindre`), les coups étant
-- ceux du journal brut du jeu. Les en-têtes inconnus sont ignorés à la
-- lecture ; un fichier sans en-tête `[Jeu]` est refusé. Aucun format
-- antérieur n'est lu : une archive illisible vaut « illisible ».

import concat from table

Partie = {}
Notation = require "bg_notation"

RESULTATS = {"1-0", "0-1", "1/2-1/2", "*"}

Partie.RESULTATS = RESULTATS

Partie.resultat_connu = (r) ->
  for v in *RESULTATS
    return true if v == r
  false

-- Échappe une valeur d'en-tête : antislash, puis guillemet et crochet droit,
-- les seuls caractères qui peuvent perturber la lecture d'une ligne
-- `[Cle "valeur"]`.
echapper = (s) ->
  s = tostring s
  s = s\gsub "\\", "\\\\"
  s = s\gsub '"', '\\"'
  s = s\gsub "]", "\\]"
  s

-- Symétrique de `echapper`. Une suite d'échappement inconnue est rendue par
-- le seul caractère qui la suit.
defaire = (s) ->
  sortie, i, n = {}, 1, #s
  while i <= n
    c = s\sub i, i
    if c == "\\" and i < n
      i += 1
      sortie[#sortie + 1] = s\sub i, i
    else
      sortie[#sortie + 1] = c
    i += 1
  concat sortie

-- Table partie complète. `coups` est recopié (l'appelant garde la main sur sa
-- liste) et vaut {} par défaut ; `config` est une table libre, entièrement
-- recopiée, {} par défaut.
Partie.nouvelle = (champs) ->
  champs or= {}
  p = {coups: {}, config: {}}
  for cle, valeur in pairs champs
    continue if cle == "coups" or cle == "config"
    p[cle] = valeur
  p.coups = [v for v in *champs.coups] if champs.coups
  for cle, valeur in pairs champs.config or {}
    p.config[cle] = valeur
  p.resultat = "*" unless p.resultat and Partie.resultat_connu p.resultat
  p

Partie.serialiser = (partie) ->
  p = Partie.nouvelle partie
  lignes = {}
  entete = (cle, valeur) ->
    lignes[#lignes + 1] = "[#{cle} \"#{echapper valeur}\"]"
  entete "Jeu", p.jeu
  entete "Date", p.date if p.date
  entete "Blancs", p.blancs if p.blancs
  entete "Noirs", p.noirs if p.noirs
  entete "Resultat", p.resultat
  entete "Machine", p.config.machine and "1" or "0" if p.config.machine ~= nil
  entete "Joueur", p.config.joueur if p.config.joueur ~= nil
  entete "Niveau", p.config.niveau if p.config.niveau ~= nil
  -- Taille du plateau (Go) : ABSENTE tant que le jeu ne la publie pas, ce qui
  -- laisse le texte d'une partie sans taille inchange.
  entete "Taille", p.config.taille if p.config.taille ~= nil
  lignes[#lignes + 1] = "Coups #{Notation.joindre p.coups}"
  concat lignes, "\n"

-- Texte -> partie | nil, erreur. L'erreur est une chaîne lisible, jamais une
-- exception.
Partie.parser = (texte) ->
  p = {resultat: "*", config: {}, coups: {}}
  a_jeu = false
  for brute in tostring(texte or "")\gmatch "[^\n]+"
    ligne = brute\gsub "\r+$", ""
    if ligne\match "^%s*%["
      cle, valeur = ligne\match "^%s*%[([^%s]+)%s+\"(.*)\"%]%s*$"
      if cle
        valeur = defaire valeur
        if cle == "Jeu"
          a_jeu = true
          p.jeu = valeur
        else if cle == "Date"
          p.date = valeur
        else if cle == "Blancs"
          p.blancs = valeur
        else if cle == "Noirs"
          p.noirs = valeur
        else if cle == "Resultat"
          p.resultat = valeur
        else if cle == "Machine"
          p.config.machine = valeur == "1"
        else if cle == "Joueur"
          p.config.joueur = tonumber valeur
        else if cle == "Niveau"
          p.config.niveau = tonumber valeur
        else if cle == "Taille"
          p.config.taille = tonumber valeur
        -- tout autre en-tête est ignoré
    else if reste = ligne\match "^%s*Coups%s*(.*)$"
      p.coups = Notation.separer reste
  return nil, "en-tête [Jeu] absent" unless a_jeu and p.jeu and #p.jeu > 0
  p.resultat = "*" unless Partie.resultat_connu p.resultat
  p

Partie
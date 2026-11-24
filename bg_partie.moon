-- bg_partie.moon
-- Format brut d'une partie archivée (extension `.bgp`) : une table simple,
-- sérialisable en texte, et son aller-retour. Module PUR (aucun require de
-- KOReader) : `bg_archive` ne fait que la lire et l'écrire sur disque.
--
--   Partie.nouvelle {jeu, date, blancs, noirs, resultat, config, coups}
--     -> table partie ; `resultat` vaut "1-0" | "0-1" | "1/2-1/2" | "*"
--        (partie en cours), `config` = {machine, joueur, niveau} et, pour les
--        jeux à taille variable (Go), `taille` et `komi` (le komi appartient à
--        la partie, pas au réglage courant), `coups` = liste des coups BRUTS
--        du jeu (voir docs/formats.md). D'autres entrees de config peuvent
--        etre publiees par le jeu : `terrain`, `graine`, `relief` (Traversal),
--        `origine1`, `origine2` (Rithmomachie : étages d'origine des pyramides),
--        ecrites seulement si elles existent, ignorees a la lecture sinon.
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
  -- Komi de la partie (Go) : ABSENT tant que le jeu ne le publie pas. Une
  -- archive ancienne sans komi reste donc byte pour byte identique.
  entete "Komi", p.config.komi if p.config.komi ~= nil
  -- Config propre d'un jeu (Traversal) : ABSENTE tant que le jeu ne la
  -- publie pas, ce qui laisse le texte d'une partie sans terrain inchange.
  -- `relief` est une CHAINE (les 100 caracteres de hauteur en base 17) :
  -- elle n'est jamais lue comme un nombre.
  entete "Terrain", p.config.terrain if p.config.terrain ~= nil
  entete "Graine", p.config.graine if p.config.graine ~= nil
  entete "Relief", p.config.relief if p.config.relief ~= nil
  -- Rithmomachie : étages d'ORIGINE des deux pyramides de la partie (le `.sav`
  -- porte les mêmes listes en lignes `origineN=`). Absents tant que le jeu ne
  -- les publie pas, donc une archive ancienne reste byte pour byte identique.
  entete "Origine1", p.config.origine1 if p.config.origine1 ~= nil
  entete "Origine2", p.config.origine2 if p.config.origine2 ~= nil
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
        else if cle == "Komi"
          -- Le komi est un NOMBRE (0, 5.5, 6.5, 7.5) : il est relu tel quel
          -- pour etre rejoue avec la partie archivee, sans consulter le reglage.
          p.config.komi = tonumber valeur
        else if cle == "Terrain"
          -- Un mode de terrain peut etre un NOM (texte) ou un indice : la
          -- valeur est rendue telle qu'elle a ete ecrite (nombre si possible).
          p.config.terrain = tonumber(valeur) or valeur
        else if cle == "Graine"
          p.config.graine = tonumber(valeur) or valeur
        else if cle == "Relief"
          -- TOUJOURS une chaine : les 100 caracteres de hauteur en base 17
          -- peuvent avoir l'apparence d'un nombre (« 000012… »).
          p.config.relief = valeur
        else if cle == "Origine1"
          -- Rithmomachie : listes d'etages d'origine (« R16+T25+... »), lues
          -- comme des chaines et ignorees si absentes (archives anciennes).
          p.config.origine1 = valeur
        else if cle == "Origine2"
          p.config.origine2 = valeur
        -- tout autre en-tête est ignoré
    else if reste = ligne\match "^%s*Coups%s*(.*)$"
      p.coups = Notation.separer reste
  return nil, "en-tête [Jeu] absent" unless a_jeu and p.jeu and #p.jeu > 0
  p.resultat = "*" unless Partie.resultat_connu p.resultat
  p

Partie
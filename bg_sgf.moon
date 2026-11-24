-- bg_sgf.moon
-- Format d'echange SGF (FF[4]) du Go : `exporter` / `importer`, sur le meme
-- modele pur que `bg_f5` et `bg_pgn` (aucun require de KOReader, aucune
-- dependance a `bg_go` : le module ne manipule que des NOMS de cases et la
-- taille du goban).
--
--   Sgf.exporter partie -> texte SGF | nil, erreur
--   Sgf.importer texte  -> partie | nil, erreur
--
-- `partie` = {coups = {"d4","pass",…}, taille = 9|13|19, komi = 7.5,
-- resultat = "1-0"|"0-1"|"1/2-1/2"|"*", noir = "Humain", blanc = "…"} ; seuls
-- `coups` et `taille` sont obligatoires.
--
-- Notation : chez nous les colonnes vont de « a » a « t » SANS la lettre « i »
-- et la rangee 1 est EN BAS (cote des noirs). En SGF (FF[4]), la rangee « a »
-- est en HAUT et les coordonnees sont deux lettres minuscules ; comme chez
-- nous, la lettre « i » est sautee, mais PAS en SGF : notre colonne 9 (« j »)
-- vaut l'index SGF 9, ecrit « i ». D'ou les deux conversions :
--   notre colonne x  -> lettre SGF de rang x (lettres contigues a..s)
--   notre rangee r   -> lettre SGF de rang taille + 1 - r
--
-- Les NOIRS jouent en premier : les coups d'index impair sont noirs, une passe
-- s'ecrit `B[]` / `W[]` (valeur vide, comme le veut FF[4]). Le resultat est
-- porte par `RE` : un PREFIXE « B+ » / « W+ » suffit (le suffixe precise la
-- methode : `B+R`, `W+Resign`, `W+3.5`, `B+T`…), « 0 » / « Draw » / « Jigo »
-- vaut une nulle, et `?` / `Void` / une propriete absente un resultat INCONNU
-- (`"*"`), pas une nulle. Les valeurs textuelles sont echappees (antislash,
-- puis crochet fermant).
--
-- L'IMPORT est tolerant : espaces et retours a la ligne entre les noeuds, casse
-- indifférente sur les coordonnees, proprietes inconnues et commentaires
-- `C[…]` ignores (echappements compris), et surtout variations `( … )` : on ne
-- suit que la LIGNE PRINCIPALE (une variation qui suit un noeud est sautee
-- en entier). Il est strict sur : jeu `GM` autre que 1, taille `SZ` absente de
-- {9, 13, 19} — 19 par defaut quand `SZ` manque, comme le standard, qui
-- suppose un goban 19 —, presence d'une position initiale (`AB`, `AW`, `AE`)
-- ou d'un `HA` superieur a 1 (parties a handicap non prises en charge), et
-- coordonnee hors goban. En revanche la LEGALITE des coups n'est pas verifiee
-- (deux coups de la meme couleur d'affilee sont acceptes tels quels) : c'est
-- l'appelant qui rejoue la suite sur une copie.

import char, byte, lower from string
import concat, insert from table

Sgf = {}
TAILLES = {["9"]: true, ["13"]: true, ["19"]: true}

-- --------------------------------------------------------------------------
-- Conversions de coordonnées
-- --------------------------------------------------------------------------

-- x = 1..taille -> lettre de colonne SGF (« a », « b », …, sans saut de
-- lettre côté SGF : notre colonne 9 (« j », le « i » étant sauté chez nous)
-- vaut l'index SGF 9, écrit « i »).
Sgf.lettre = (x) -> char(96 + x)

-- x = 1..19 -> lettre de colonne LOCALE (« a »..« h », « j »..« t » : la
-- lettre « i » n'existe pas chez nous, cf. `bg_go.lettre`).
Sgf.lettre_locale = (x) -> char(96 + (x > 8 and x + 1 or x))

-- Notre rangee (1 en bas) -> lettre de rangee SGF (1 en haut).
Sgf.rang_sgf = (rang, taille) ->
  index = taille + 1 - rang
  return nil if not (index >= 1 and index <= taille)
  char(96 + index)

-- Nom de case « d4 » -> coordonnee SGF « ff » ; « pass » -> « » ; nil si le
-- nom est mal forme ou hors goban.
Sgf.vers_sgf = (nom, taille) ->
  nom = tostring nom or ""
  return "" if nom == "pass"
  lettre, chiffres = nom\lower!\match "^(%a)(%d+)$"
  return nil unless lettre and #chiffres >= 1
  index = byte(lettre) - 96
  -- La lettre « i » n'existe pas chez nous : c'est bien le cas invalide.
  return nil if index == 9
  x = index > 9 and index - 1 or index
  rang = tonumber chiffres
  return nil unless x and rang and x >= 1 and x <= taille and rang >= 1 and rang <= taille
  lettre_sgf = Sgf.lettre x
  ligne_sgf = Sgf.rang_sgf rang, taille
  "#{lettre_sgf}#{ligne_sgf}"

-- Coordonnee SGF « ff » -> nom « d4 » ; « » -> « pass » ; nil si la coordonnee
-- est mal formee ou hors goban. Tolerance FF[3] : « tt » vaut une passe sur un
-- goban de 19 au plus (sur 19, « tt » est la derniere case, sur un goban plus
-- grand ce n'est pas une case possible). Tolerance supplementaire : la lettre
-- « i », interdite par FF[4], est lue comme l'index 9.
Sgf.depuis_sgf = (coord, taille) ->
  coord = tostring coord or ""
  return "pass" if coord == ""
  return "pass" if (coord == "tt") and taille <= 19
  return nil unless #coord == 2
  c1 = coord\sub 1, 1
  c2 = coord\sub 2, 2
  return nil unless (c1 >= "a" and c1 <= "z") and (c2 >= "a" and c2 <= "z")
  x = byte(c1) - 96
  ligne = byte(c2) - 96
  return nil if x < 1 or x > taille or ligne < 1 or ligne > taille
  lettre_locale = Sgf.lettre_locale x
  rang_local = taille + 1 - ligne
  "#{lettre_locale}#{rang_local}"

-- Nom de case « d4 » a partir de (colonne x, rangee r, rangee 1 en bas).
Sgf.nom_case = (x, r, taille) ->
  lettre_locale = Sgf.lettre_locale x
  "#{lettre_locale}#{taille + 1 - r}"

-- --------------------------------------------------------------------------
-- Export
-- --------------------------------------------------------------------------

-- Valeur d'en-tete : antislash puis crochet fermant.
echapper = (valeur) ->
  valeur = tostring valeur or ""
  valeur = valeur\gsub "\\", "\\\\"
  valeur\gsub "]", "\\]"

komi_texte = (komi) ->
  return nil if komi == nil
  if type(komi) == "number"
    string.format "%g", komi
  else
    tostring komi

resultat_sgf = (resultat) ->
  return nil unless type(resultat) == "string"
  return nil if resultat == "" or resultat == "*"
  return "B+" if resultat == "1-0"
  return "W+" if resultat == "0-1"
  return "0" if resultat == "1/2-1/2"
  "0"

-- Partie -> texte SGF. Les coups d'index impair sont noirs (les noirs jouent
-- en premier) ; un nom invalide ou hors goban fait echouer l'export.
Sgf.exporter = (partie) ->
  return nil, "partie SGF invalide" unless type(partie) == "table"
  coups = partie.coups or {}
  return nil, "partie SGF invalide : liste de coups" unless type(coups) == "table"
  taille = tonumber partie.taille
  unless taille and TAILLES["#{taille}"]
    return nil, "taille de goban non prise en charge : #{tostring partie.taille}"
  morceaux = {"(;GM[1]FF[4]CA[UTF-8]SZ[#{taille}]"}
  komi = komi_texte partie.komi
  morceaux[#morceaux + 1] = "KM[#{komi}]" if komi
  morceaux[#morceaux + 1] = "RU[Chinese]"
  morceaux[#morceaux + 1] = "PB[#{echapper partie.noir}]" if partie.noir and "#{partie.noir}" ~= ""
  morceaux[#morceaux + 1] = "PW[#{echapper partie.blanc}]" if partie.blanc and "#{partie.blanc}" ~= ""
  re = resultat_sgf partie.resultat
  morceaux[#morceaux + 1] = "RE[#{re}]" if re
  for i, nom in ipairs coups
    couleur = i % 2 == 1 and "B" or "W"
    coord = Sgf.vers_sgf nom, taille
    return nil, "case invalide : #{tostring nom}" if coord == nil
    morceaux[#morceaux + 1] = ";#{couleur}[#{coord}]"
  -- La collection de noeuds se referme (« ) ») : FF[4] l'exige, meme sans
  -- variation.
  morceaux[#morceaux + 1] = ")"
  concat morceaux

-- --------------------------------------------------------------------------
-- Import
-- --------------------------------------------------------------------------

-- Analyseur : un curseur sur le texte, un noeud a la fois.
--
-- `noeud` lit un `;` suivi de proprietes. Renvoie le noeud (liste de couples
-- {cle, valeur}) ou nil, erreur. Les valeurs sont de-echappees ; une
-- propriete sans valeur (`B` seul) vaut « ».
Sgf.importer = (texte) ->
  return nil, "texte SGF vide" unless type(texte) == "string"
  return nil, "texte SGF vide" unless texte\match "%S"
  -- Retours a la ligne de continuation (« \ » en fin de ligne) : supprimes.
  t = texte\gsub "\\\r?\n", ""
  n = #t
  p = 1

  sauter_blancs = ->
    while p <= n and t\sub(p, p)\match "%s"
      p += 1

  valeur = ->
    return "" unless t\sub(p, p) == "["
    p += 1
    morceaux = {}
    while true
      return nil, "valeur SGF non fermee" if p > n
      c = t\sub p, p
      p += 1
      if c == "\\"
        return nil, "echappement SGF incomplet" if p > n
        morceaux[#morceaux + 1] = t\sub p, p
        p += 1
      elseif c == "]"
        break
      else
        morceaux[#morceaux + 1] = c
    concat morceaux

  noeud = ->
    return nil, "noeud SGF attendu (position #{p})" unless t\sub(p, p) == ";"
    p += 1
    props = {}
    while true
      sauter_blancs!
      c = t\sub p, p
      break unless c and c\match "[%a]"
      debut = p
      while p <= n and t\sub(p, p)\match "[%a%d]"
        p += 1
      cle = t\sub debut, p - 1
      sauter_blancs!
      v, err = valeur!
      return nil, err if err
      insert props, {cle: cle, valeur: v}
    props

  -- Index du caractere suivant le groupe parenthese commencant a l'index
  -- `p` (« ( »). Un groupe est ignore en entier : c'est ainsi qu'on saute les
  -- variations pour ne suivre que la ligne principale. Les crochets sont
  -- comptes aussi (une propriete peut contenir un « ( » sans ouvrir de groupe).
  sauter_groupe = (p) ->
    profondeur, crochets = 0, 0
    while p <= n
      c = t\sub p, p
      if c == "\\"
        p += 2
      elseif crochets > 0
        crochets += 1 if c == "["
        crochets -= 1 if c == "]"
        p += 1
      elseif c == "("
        profondeur += 1
        p += 1
      elseif c == ")"
        profondeur -= 1
        p += 1
        break if profondeur == 0
      else
        p += 1
    p

  return nil, "texte SGF illisible : aucune collection de noeuds" unless t\match "^%s*%("
  sauter_blancs!
  p += 1 if t\sub(p, p) == "("

  coups = {}
  taille, komi, resultat, noir, blanc = nil, nil, "*", nil, nil
  nb_noeuds = 0
  refuse = nil

  while true
    sauter_blancs!
    c = t\sub p, p
    break if c == "" or c == ")"
    p += 1 if c == ")"
    props, err = noeud!
    if err
      refuse = err
      break
    nb_noeuds += 1
    for pr in *props
      cle = pr.cle
      v = pr.valeur
      switch cle
        when "SZ"
          if taille == nil
            taille = v
            if not TAILLES[v]
              refuse = "taille de goban non prise en charge : SZ[#{v}]"
        when "KM"
          komi = komi or tonumber v
        when "GM"
          if v ~= "1" and refuse == nil
            refuse = "jeu SGF non pris en charge : GM[#{v}] (go attendu)"
        when "PB"
          noir = noir or v
        when "PW"
          blanc = blanc or v
        when "AB", "AW", "AE"
          if refuse == nil
            refuse = "parties à handicap non prises en charge (#{cle})"
        when "HA"
          if refuse == nil and (tonumber v or 0) > 1
            refuse = "parties à handicap non prises en charge (HA[#{v}])"
        when "RE"
          -- RE[B+…] / RE[W+…] : le suffixe est la METHODE de victoire
          -- (R, Resign, T, un nombre de points…) et ne change pas le vainqueur.
          -- RE[0] / Draw / Jigo = nulle ; RE[?] / Void = inconnu (« * »),
          -- tout comme une propriete absente.
          re = v\lower!
          if re\match "^b%+"
            resultat = "1-0"
          elseif re\match "^w%+"
            resultat = "0-1"
          elseif re == "0" or re == "draw" or re == "jigo"
            resultat = "1/2-1/2"
          else
            resultat = "*"
        when "B", "W"
          if refuse == nil
            nom = Sgf.depuis_sgf((v\lower!), tonumber(taille) or 19)
            if nom == nil
              refuse = "coordonnée hors goban : #{v}"
            else
              insert coups, nom
    break if refuse
    -- Variante : tout le groupe qui suit ce noeud est ignore (seule la ligne
    -- principale est suivie).
    sauter_blancs!
    while t\sub(p, p) == "("
      p = sauter_groupe p

  return nil, refuse if refuse
  return nil, "texte SGF illisible : aucun noeud" if nb_noeuds == 0
  if taille ~= nil and not TAILLES["#{taille}"]
    return nil, "taille de goban non prise en charge : SZ[#{taille}]"
  -- SZ absent : 19 par defaut, comme le suppose le standard FF[4].
  {coups: coups, taille: tonumber(taille) or 19, komi: komi, resultat: resultat,
   noir: noir, blanc: blanc}

-- Le module expose `Sgf` (comme `bg_f5`) : la derniere expression du fichier
-- est ce qui vaut pour `require`.
Sgf
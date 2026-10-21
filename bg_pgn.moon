-- bg_pgn.moon
-- Conversion PGN des echecs : export (SAN complet) et import.
--
-- Module pur : aucune dependance a KOReader. Il utilise le moteur pur
-- `bg_echecs` a travers une INSTANCE NEUVE (`nouveau_moteur`, une table dont
-- l'index herite du module), jamais du singleton de la partie en cours :
-- `require "bg_echecs"` est paresseux et ne touche que la partie de jeu (son
-- unique dependance, `datastorage`, est.optionnelle et protegee par pcall).
-- Les essais de coups (legitimite d'un coup, detection du mat) sont faits sur
-- un instantane du moteur de travail, restaure apres coup.
--
-- Le contrat du `def` cote echecs (cf. board_games_chess) est :
--   def.formats_echange!   -> {{id: "pgn", extension: "pgn", libelle: "PGN"}}
--   def.convertir_export format, partie -> texte   (format "pgn")
--   def.convertir_import format, texte   -> partie | nil, erreur
--
-- Notation : SAN complet — piece (`N B R Q K`, rien pour le pion),
-- desambiguïsation minimale (colonne, puis rangee, puis les deux), `x`,
-- case d'arrivee, promotion `=Q`, roques `O-O` / `O-O-O`, suffixes `+` et `#`.
-- La prise en passant est une prise. L'import ignore commentaires `{...}`,
-- commentaires de ligne `;...`, variantes `(...)`, NAG `$n`, numeros de coup
-- et annotations `!`/`?`, et reconnait le resultat final.
--
-- CHESS960 — `Pgn.exporter coups, entetes, {chaine: "BBQNNRKR"}` (ou
-- `{fen: …}`) exporte une partie dont la position de depart n'est pas la
-- classique : les en-tetes [Variant "Chess960"], [SetUp "1"] et
-- [FEN "<position initiale>"] sont ajoutes, et les roques restent notes
-- O-O / O-O-O quelle que soit leur geometrie (le roi peut ne pas bouger ou
-- rejoindre sa propre tour). `Pgn.importer` rejoue une telle partie DEPUIS
-- la position du [FEN] et rend sa `chaine_960`. Une partie classique produit
-- et relit exactement le meme texte qu'avant.
import floor from math
import char from string
import concat, insert, sort from table
CoupsUci = require "coups_uci"
Fen = require "bg_fen"
bg_echecs = require "bg_echecs"

Pgn = {}

blanc = 1

-- Lettres SAN d'une piece (lettres internes de bg_echecs : C, T, F, D, R, P —
-- R est le Roi, dont la notation est K).
lettres = {C: "N", T: "R", F: "B", D: "Q", R: "K", P: ""}
lettres_inverses = {N: "C", R: "T", B: "F", Q: "D", K: "R"}
promotions = {q: "Q", r: "R", b: "B", n: "N"}
-- Variant/SetUp/FEN sont les en-tetes d'une partie dont la position de
-- depart n'est pas la classique (Chess960, cf. `Pgn.exporter`).
ordre_entetes = {"Event", "Site", "Date", "Round", "Variant", "SetUp", "FEN", "White", "Black", "Result"}
largeur = 80

-- --------------------------------------------------------------------------
-- Moteur de travail
-- --------------------------------------------------------------------------

-- Champs d'etat du moteur : tous ceux que bg_echecs lit ou ecrit par `self`
-- (`@plateau`, `@joueur`, `@piece`, `@depart`, `@a_promouvoir`, `@clics_piece`,
-- `@prise_en_passant`, `@message`, `@sans_verification`, `@roi`,
-- `@historique`, `@coups_uci`). Ils n'ont rien a voir avec le singleton de la
-- partie en cours : voir `index_moteur`.
champs_etat = {
  "plateau": true
  "joueur": true
  "piece": true
  "depart": true
  "a_promouvoir": true
  "clics_piece": true
  "prise_en_passant": true
  "message": true
  "sans_verification": true
  "roi": true
  "historique": true
  "coups_uci": true
}

-- Recherche d'un champ absent de l'instance de travail. Un simple
-- `{__index: bg_echecs}` laisserait retomber sur le singleton : comme le moteur
-- ecrit `@piece = nil` (ou `@piece = false`) en cours de partie, le champ
-- propre disparait et la lecture suivante renverrait l'etat de la partie en
-- cours (piece selectionnee, promotion, prise en passant). Un champ d'etat
-- manquant vaut donc `false` ici ; tout le reste (methodes, constantes) est
-- pris dans le module.
index_moteur = (instance, cle) ->
  return false if champs_etat[cle]
  bg_echecs[cle]

-- Instance neuve du moteur : les ecritures restent sur l'instance, le module
-- et la partie en cours sont intouches. Les champs d'etat sont initialises
-- explicitement (faux compris : seul compte le `rawget`), pour que l'instance
-- soit autonome meme si elle est employee hors de `index_moteur`.
Pgn.nouveau_moteur = =>
  setmetatable {
    joueur: false
    historique: {}
    coups_uci: {}
    piece: false
    depart: false
    a_promouvoir: false
    clics_piece: 0
    prise_en_passant: false
    message: ""
    sans_verification: false
    roi: {}
    plateau: false
  }, {__index: index_moteur}

-- Applique un coup UCI en verifiant qu'il a bien change le trait (le moteur
-- peut « selectionner » une autre piece au lieu de jouer).
Pgn.appliquer = (m, uci) ->
  joueur_avant = m.joueur
  ok, err = CoupsUci.appliquer m, uci
  return false, err unless ok
  return false, "coup sans effet : #{uci}" if m.joueur == joueur_avant
  true, nil

-- Instantane complet du moteur de travail (le plateau est rejoue depuis son
-- affichage ; l'historique est recopie).
instantane = (m) ->
  hist = m.historique or {}
  pep = nil
  if m.prise_en_passant and m.prise_en_passant.position
    pep = {m.prise_en_passant.position[1], m.prise_en_passant.position[2]}
  {
    joueur: m.joueur
    historique: [[c for c in *coup] for coup in *hist]
    coups_uci: [c for c in *(m.coups_uci or {})]
    a_promouvoir: m.a_promouvoir
    pep: pep
    plateau: [l for l in m\afficher!\gmatch "[^\n]+"]
  }

restaurer = (m, s) ->
  m.historique = [[c for c in *coup] for coup in *s.historique]
  m.coups_uci = [c for c in *s.coups_uci]
  m\creer_plateau [l for l in *s.plateau]
  m.joueur = s.joueur
  -- `false`, jamais `nil` : un `= nil` ne « cree » pas le champ sur
  -- l'instance (memo si `index_moteur` le rend deja sans effet, l'instance
  -- reste ainsi autonome par elle-meme).
  m.piece = false
  m.depart = false
  m.clics_piece = 0
  m.a_promouvoir = s.a_promouvoir or false
  m.prise_en_passant = false
  m.sans_verification = false
  if s.pep
    {x, y} = s.pep
    m.prise_en_passant = m.plateau[y] and m.plateau[y][x]
  m.message = ""
  true

-- Le coup UCI est-il legal ? (essai puis restauration de l'instantane)
legal = (m, uci) ->
  s = instantane m
  ok = Pgn.appliquer m, uci
  restaurer m, s
  ok and true or false

-- Coups pseudo-legaux du camp au trait : {uci, x, y, x2, y2}. La promotion
-- est notee « q » lorsqu'un pion atteint la premiere ou la derniere rangee.
coups_pseudo = (m) ->
  liste = {}
  return liste unless m.plateau
  sans = m.sans_verification
  for y = 1, #m.plateau
    ligne = m.plateau[y]
    continue unless ligne
    for x = 1, #ligne
      p = ligne[x]
      continue unless p and p.couleur == m.joueur
      for y2 = 1, #m.plateau
        continue unless m.plateau[y2]
        for x2 = 1, #m.plateau[y2]
          continue unless m\verifier_coup {x2, y2}, p, false, false, sans
          suffixe = ""
          suffixe = "q" if p._let == "P" and (y2 == 1 or y2 == 8)
          insert liste, {
            uci: "#{CoupsUci.uci_depuis_case {x, y}}#{CoupsUci.uci_depuis_case {x2, y2}}#{suffixe}"
            x: x
            y: y
            x2: x2
            y2: y2
          }
  liste

-- Couts legaux du camp au trait, en UCI (utilise pour la generation de coups
-- et pour distinguer un echec d'un mat).
Pgn.coups_legaux = (m) ->
  [c.uci for c in *coups_pseudo m when legal m, c.uci]

-- La case d'arrivee est-elle une prise ? (pion : prise en passant comprise)
est_prise = (m, piece, arrivee) ->
  return true if m.plateau[arrivee[2]][arrivee[1]]
  return false unless piece._let == "P" and m.prise_en_passant and m.prise_en_passant ~= piece
  -- La case d'arrivee est celle traversee par le pion ; la victime est le pion
  -- immobile juste a cote (voir `Mouvement(...).couleur` dans bg_echecs).
  {x, y} = m.prise_en_passant.position
  pas = piece.couleur == blanc and -1 or 1
  arrivee[1] == x and arrivee[2] == y + pas

-- Suffixe d'echec (« + ») ou de mat (« # ») du camp au trait apres un coup.
suffixe_echec = (m) ->
  roi = m.roi and m.roi[m.joueur]
  return "" unless roi
  return "" unless m\case_menacee roi.position
  legaux = Pgn.coups_legaux m
  return "+" if #legaux > 0
  "#"

-- --------------------------------------------------------------------------
-- Export
-- --------------------------------------------------------------------------

-- Cote d'un roque joue par `piece` vers `arrivee` : "h" (petit roque) ou
-- "a" (grand roque), nil si ce n'est pas un roque. En partie classique le
-- roi avance de deux colonnes ; en Chess960 il peut aussi rester sur place
-- (roi deja en g ou en c) ou rejoindre sa propre tour, si bien que la regle
-- est demandee au moteur (`verifier_coup` rend la tour visee pour un roque).
cote_roque = (m, piece, arrivee) ->
  return nil unless piece and piece.roi and piece.position
  ok, prise, roque = m\verifier_coup arrivee, piece, true, false, m.sans_verification
  return nil unless ok and type(roque) == "table" and roque._let == "T"
  arrivee[1] > piece.position[1] and "h" or "a"

-- Decrit un coup UCI en SAN sur le moteur de travail et l'APPLIQUE.
-- Renvoie le SAN, ou nil et un message « coup illegal n°N : … ».
decrire = (m, uci, numero) ->
  unless type uci == "string" and #uci >= 4
    return nil, "coup UCI invalide n°#{numero} : #{tostring uci}"
  depart_nom, arrivee_nom = uci\sub(1, 2), uci\sub(3, 4)
  promo = uci\sub(5, 5)
  depart = CoupsUci.case_depuis_uci depart_nom
  arrivee = CoupsUci.case_depuis_uci arrivee_nom
  return nil, "coup UCI invalide n°#{numero} : #{uci}" unless depart and arrivee
  piece = m.plateau and m.plateau[depart[2]] and m.plateau[depart[2]][depart[1]]
  return nil, "aucune pièce en #{depart_nom} n°#{numero} : #{uci}" unless piece
  nom = nil
  cote = cote_roque m, piece, arrivee
  if cote
    -- Chess960 compris : le roque reste note O-O / O-O-O, quelle que soit la
    -- geometrie du deplacement (roi qui ne bouge pas, qui rejoint sa tour…).
    nom = cote == "h" and "O-O" or "O-O-O"
  else
    milieu = ""
    lettre = lettres[piece._let]
    if lettre != ""
      -- Desambiguïsation minimale : les autres pieces du meme type, de la
      -- meme couleur et legales vers la MEME case d'arrivee.
      rivaux = {}
      for c in *coups_pseudo m
        continue unless c.uci\sub(3, 4) == arrivee_nom
        p2 = m.plateau[c.y][c.x]
        continue unless p2 and p2._let == piece._let and p2.couleur == piece.couleur
        continue if c.x == depart[1] and c.y == depart[2]
        continue unless legal m, c.uci
        insert rivaux, c
      if #rivaux > 0
        -- Colonne d'abord si elle suffit (elle est unique parmi les rivaux),
        -- sinon la rangee, sinon les deux.
        colonne_unique, rangee_unique = true, true
        for c in *rivaux
          colonne_unique = false if c.x == depart[1]
          rangee_unique = false if c.y == depart[2]
        if colonne_unique
          milieu = "#{char depart[1] + 96}"
        elseif rangee_unique
          milieu = "#{9 - depart[2]}"
        else
          milieu = "#{char depart[1] + 96}#{9 - depart[2]}"
    prise = est_prise m, piece, arrivee
    -- Un pion qui prend porte toujours la colonne de depart (« exd6 »).
    milieu = "#{char depart[1] + 96}" if prise and piece._let == "P"
    nom = "#{lettre}#{milieu}#{prise and 'x' or ''}#{arrivee_nom}"
    nom ..= "=#{promotions[promo]}" if promo ~= ""
  unless Pgn.appliquer m, uci
    return nil, "coup illégal n°#{numero} : #{uci}"
  nom ..= suffixe_echec m
  nom

connue = (cle) ->
  for c in *ordre_entetes
    return true if c == cle
  false

echapper = (valeur) ->
  valeur = valeur\gsub "\\", "\\\\"
  valeur\gsub "\"", "\\\""

-- Corps du texte : un coup par jeton (« 12. » devant les blancs), repli a
-- `largeur` colonnes.
corps = (sans, resultat) ->
  lignes = {}
  courante, longueur = "", 0
  for i, san in ipairs sans
    prefixe = i % 2 == 1 and "#{floor((i + 1) / 2)}. " or ""
    jeton = "#{prefixe}#{san}"
    espacement = ""
    if #courante > 0
      espacement = " "
    if #courante > 0 and longueur + 1 + #jeton > largeur - 1
      insert lignes, courante
      courante, longueur, espacement = "", 0, ""
    courante ..= espacement .. jeton
    longueur += #espacement + #jeton
  courante ..= " " if #courante > 0
  courante ..= resultat
  insert lignes, courante
  lignes

-- Liste de coups UCI -> texte PGN. `entetes` : {Event, Site, Date, White,
-- Black, Result, …} ; Result vaut « * » par defaut.
--
-- `opts` (facultatif) decrit une partie dont la position de depart n'est pas
-- la classique : `opts.chaine` est la chaine Chess960 de depart (« BBQNNRKR »)
-- et `opts.fen` une position de depart quelconque (relue par `bg_fen`, avec
-- `opts.chess960` / `opts.chaine` au besoin). Les en-tetes [Variant
-- "Chess960"], [SetUp "1"] et [FEN "<position initiale>"] sont alors ajoutes
-- d'eux-memes, et les roques sont notes O-O / O-O-O (`Pgn.importer` sait les
-- relire). Une partie classique produit exactement le meme texte qu'avant.
Pgn.exporter = (coups, entetes={}, opts) ->
  return nil, "liste de coups invalide" unless type coups == "table"
  opts or= {}
  m = Pgn.nouveau_moteur!
  if opts.fen
    ok, err = Fen.charger m, opts.fen, opts
    return nil, err unless ok
  elseif opts.chaine
    ok, err = m\commencer opts.chaine
    return nil, err unless ok
  else
    m\commencer!
  valeurs = {}
  source = entetes or {}
  for cle, valeur in pairs source
    valeurs[cle] = tostring valeur
  -- Position de depart non classique : [Variant]/[SetUp]/[FEN] la rendent
  -- relisible telle quelle. La FEN est celle d'AVANT le premier coup.
  if m.chess960
    valeurs.Variant = valeurs.Variant or "Chess960"
    valeurs.SetUp = valeurs.SetUp or "1"
    valeurs.FEN = valeurs.FEN or Fen.exporter m
  sans = {}
  for uci in *coups
    texte, err = decrire m, uci, #sans + 1
    return nil, err unless texte
    insert sans, texte
  ordre = {}
  for cle in *ordre_entetes
    insert ordre, cle if valeurs[cle] ~= nil
  noms = [cle for cle in pairs valeurs]
  sort noms
  for cle in *noms
    insert ordre, cle unless connue cle
  resultat = valeurs.Result or "*"
  entete = {}
  for cle in *ordre
    insert entete, "[#{cle} \"#{echapper valeurs[cle]}\"]"
  entete_texte = ""
  entete_texte = (concat entete, "\n") .. "\n\n" if #entete > 0
  lignes = corps sans, resultat
  texte = entete_texte .. concat(lignes, "\n") .. "\n"
  texte

-- --------------------------------------------------------------------------
-- Import
-- --------------------------------------------------------------------------

-- « Qh5+ », « exd6 », « N3a4 », « O-O-O », « d8=Q# » -> descripteur, ou
-- nil et un message.
analyser = (san) ->
  return nil, "coup SAN vide" if san == ""
  echec = ""
  if san\match "%+$"
    echec = "+"
  elseif san\match "#+$"
    echec = "#"
  corps_san = if echec == "" then san else san\sub(1, #san - 1)
  if corps_san == "O-O" or corps_san == "0-0"
    return {roque: 1, echec: echec, prise: false, promo: ""}
  if corps_san == "O-O-O" or corps_san == "0-0-0"
    return {roque: -1, echec: echec, prise: false, promo: ""}
  promo = ""
  if corps_san\match "=%a$"
    promo = corps_san\match "(%a)$"
    corps_san = corps_san\sub(1, #corps_san - 2)
  return nil, "coup SAN trop court : #{san}" if #corps_san < 2
  arrivee = corps_san\sub(-2)
  return nil, "case d'arrivée illisible : #{san}" unless arrivee\match "^[a-h][1-8]$"
  tete = corps_san\sub(1, #corps_san - 2)
  -- Desambiguïsation : le nom de la case de depart d'un pion precede le « x ».
  prise = false
  if #tete > 0 and (tete\sub(-1) == "x" or tete\sub(-1) == "X")
    prise = true
    tete = tete\sub(1, #tete - 1)
  -- La lettre de piece est MAJUSCULE dans le SAN (« Bc4 ») : la minuscule d'un
  -- pion (« bxc5 ») appartient a la colonne de depart, jamais a une piece.
  piece = nil
  if #tete > 0
    c = tete\sub(1, 1)
    if lettres_inverses[c]
      piece = c
      tete = tete\sub(2)
  fichier, rangee = nil, nil
  if #tete > 0
    c = tete\sub(#tete)
    if c >= "a" and c <= "h"
      fichier = c
      tete = tete\sub(1, #tete - 1)
  if #tete > 0
    c = tete\sub(#tete)
    if c >= "1" and c <= "8"
      rangee = c
      tete = tete\sub(1, #tete - 1)
  return nil, "coup SAN illisible : #{san}" if #tete > 0
  {
    piece: piece
    fichier: fichier
    rangee: rangee
    prise: prise
    arrivee: arrivee
    promo: promo
    roque: nil
    echec: echec
  }

-- Resout un roque (« O-O » : `sens` = 1, « O-O-O » : `sens` = -1). Le roi
-- du camp au trait est cherche sur sa rangee, et la case d'arrivee est
-- trouvee en demandant au moteur : en partie classique c'est g ou c, en
-- Chess960 le roi peut aussi ne pas bouger ou rejoindre sa tour. Renvoie
-- l'UCI du coup, ou nil et un message.
roque_uci = (m, sens, numero) ->
  roi = m.roi and m.roi[m.joueur]
  return nil, "coup illegal n°#{numero} : roque sans roi" unless roi and roi.position
  {kx, ky} = roi.position
  sans = m.sans_verification
  for ax = 1, 8
    continue if ax == kx
    -- Cote demande : h (petit roque) = a droite du roi, a (grand roque) = a
    -- gauche, comme en notation classique.
    continue unless (ax > kx) == (sens > 0)
    ok, prise, roque = m\verifier_coup {ax, ky}, roi, true, false, sans
    if ok and type(roque) == "table" and roque._let == "T" and roque.couleur == roi.couleur
      return "#{CoupsUci.uci_depuis_case roi.position}#{CoupsUci.uci_depuis_case {ax, ky}}"
  nil, "coup illegal n°#{numero} : roque impossible"

-- Resout un SAN contre les coups du moteur de travail. Renvoie l'UCI du coup,
-- ou nil et un message « coup illegal n°N : … ».
resoudre = (m, san, numero) ->
  d, err = analyser san
  return nil, err if err
  return roque_uci m, d.roque, numero if d.roque
  trouves = {}
  for c in *coups_pseudo m
    depart_nom = c.uci\sub(1, 2)
    p = m.plateau[c.y][c.x]
    continue unless p
    continue unless c.uci\sub(3, 4) == d.arrivee
    if d.piece
      continue unless lettres[p._let] == d.piece
    else
      continue unless p._let == "P"
    if d.fichier
      continue unless depart_nom\sub(1, 1) == d.fichier
    if d.rangee
      continue unless depart_nom\sub(2, 2) == d.rangee
    continue unless d.prise == est_prise m, p, {c.x2, c.y2}
    continue unless (c.uci\sub(5, 5) == "") == (d.promo == "")
    if d.promo
      continue unless c.uci\sub(5, 5) == d.promo\lower!
    insert trouves, c.uci if legal m, c.uci
  return nil, "coup illégal n°#{numero} : #{san}" if #trouves == 0
  return nil, "coup ambigu n°#{numero} : #{san}" if #trouves > 1
  trouves[1]

-- Entetes « [Cle "valeur"] » en tete de texte ; renvoie la table des entetes
-- et le reste (le texte des coups).
lire_entetes = (texte) ->
  entetes = {}
  lignes = [l for l in texte\gmatch "([^\n]*)\n"]
  i = 1
  while i <= #lignes
    cle, valeur = lignes[i]\match "^%s*%[([^%s]+)%s+\"(.-)\"%s*%]%s*$"
    break unless cle
    valeur = valeur\gsub "\\\\\"", "\""
    valeur = valeur\gsub "\\\\\\\\", "\\"
    entetes[cle] = valeur
    i += 1
  reste = concat [lignes[k] for k = i, #lignes], "\n"
  entetes, reste

-- Nettoyage du texte des coups : commentaires, variantes, NAG, numeros de
-- coup, annotations.
nettoyer = (texte) ->
  texte = texte\gsub "%b{}", " "
  texte = texte\gsub ";[^\n]*", " "
  texte = texte\gsub "%b()", " "
  texte = texte\gsub "%s*[eE]%.%s*[pP]%.?", " "
  texte = texte\gsub "%$%d+", " "
  texte = texte\gsub "%d+%.%.%.", " "
  texte = texte\gsub "%d+%.", " "
  texte\gsub "[!?]+", ""

resultat_fini = (jeton) ->
  return true if jeton == "*"
  motif = jeton\match "^%d+%-%d+$"
  return true if motif
  return (jeton\match "^%d+/%d+%-%d+/%d+$") ~= nil

-- Texte PGN -> {entetes, coups, fen_depart, chaine_960, chess960} ; nil et
-- un message lisible si le texte est vide, illisible ou contient un coup
-- illegal. Une partie dont les en-tetes portent une position de depart
-- ([FEN], avec ou sans [SetUp "1"], et [Variant "Chess960"]) est rejouee
-- DEPUIS cette position : `chaine_960` porte alors la chaine de depart
-- (nil si la position initiale n'est pas une disposition de Chess960).
Pgn.importer = (texte) ->
  return nil, "texte PGN vide" unless type texte == "string"
  return nil, "texte PGN vide" unless texte\match "%S"
  t = texte\gsub "\r\n", "\n"
  t = t\gsub "\r", "\n"
  t ..= "\n" unless t\match "\n$"
  entetes, reste = lire_entetes t
  reste = nettoyer reste
  jetons = [j for j in reste\gmatch "%S+"]
  retenus = {}
  for i, j in ipairs jetons
    dernier = i == #jetons
    est_resultat = dernier and (resultat_fini j)
    insert retenus, j unless est_resultat
  jetons = retenus
  m = Pgn.nouveau_moteur!
  fen = entetes.FEN
  -- « Chess960 » (ou son ancien nom « Fischer Random ») leve l'ambiguite
  -- quand la position initiale est la disposition classique.
  variante = entetes.Variant and entetes.Variant\lower! or ""
  chess960 = nil
  chess960 = true if variante\match "960" or variante\match "fischer"
  if type(fen) == "string" and fen\match "%S"
    ok, err = Fen.charger m, fen, {chess960: chess960}
    return nil, "position de départ illisible : #{err}" unless ok
  else
    m\commencer!
  coups = {}
  for san in *jetons
    uci, err = resoudre m, san, #coups + 1
    return nil, err unless uci
    unless Pgn.appliquer m, uci
      return nil, "coup illégal n°#{#coups + 1} : #{san}"
    coups[#coups + 1] = uci
  {
    entetes: entetes
    coups: coups
    fen_depart: (if type(fen) == "string" and fen\match "%S" then fen else nil)
    chaine_960: m.chaine_960
    chess960: m.chess960 and true or false
  }

Pgn
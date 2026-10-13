-- bg_pdn.moon
-- Export / import PDN (Portable Draughts Notation) des Dames 10×10 et des
-- Checkers 8×8. Module PUR : il ne requiert que `bg_notation`, le moteur
-- `bg_checkers` (une instance neuve par conversion) et l'adaptateur
-- `ai_checkers` (générateur des coups complets, rafles comprises). Aucun
-- require de KOReader : la partie en cours n'est jamais touchée, l'export et
-- l'import rejouent tout sur un moteur de travail.
--
-- Numérotation PDN : les cases sombres (x + y impair, y = 1 en haut) sont
-- numérotées de 1 à N par rangée, de gauche à droite, dans la numérotation
-- officielle (la case 1 est « b10 », c'est-à-dire la case sombre voisine de
-- a1 du côté des noirs) :
--     n = (y - 1) * (taille / 2) + ceil(x / 2)
-- Réciproquement, y = (n - 1) / (taille / 2) + 1 et, dans cette rangée,
-- x = 2 * i sur une rangée impaire, 2 * i - 1 sur une rangée paire
-- (i = position dans la rangée, 1..taille / 2). En 10×10 les blancs
-- occupent donc les cases 31 à 50 ; en 8×8, les cases 21 à 32.
--
-- Un coup s'écrit « 32-28 » (déplacement simple) ou « 24x33x42 » (prise,
-- avec la chaîne complète des cases d'arrivée). L'import accepte aussi la
-- forme abrégée « 24x42 » : le chemin légal est alors déduit, et si deux
-- rafles partagent le départ et l'arrivée, le premier coup légal l'emporte.
import concat from table
import ceil, floor from math
Notation = require "bg_notation"
Checkers = require "bg_checkers"
AiCheckers = require "ai_checkers"

Pdn = {}

-- Numéro PDN d'une case moteur ; nil si la case est claire ou hors plateau.
Pdn.numero = (x, y, taille) ->
  return nil unless x and y and taille and taille % 2 == 0
  return nil if x < 1 or x > taille or y < 1 or y > taille
  return nil unless (x + y) % 2 == 1
  (y - 1) * floor(taille / 2) + ceil(x / 2)

-- Case moteur d'un numéro PDN ; nil si le numéro est hors plateau.
Pdn.case = (n, taille) ->
  return nil unless type(n) == "number" and taille and taille % 2 == 0
  par_ligne = floor(taille / 2)
  return nil if n < 1 or n > par_ligne * taille
  y = floor((n - 1) / par_ligne) + 1
  i = (n - 1) % par_ligne + 1
  (if y % 2 == 1 then 2 * i else 2 * i - 1), y

-- Moteur de travail : règles de la taille demandée (les dames internationales
-- capturent en arrière et la dame vole ; les checkers américains non).
moteur = (taille) ->
  Checkers {
    board_size: taille
    king_flying: taille == 10
    pawn_captures_backward: taille == 10
  }

compter = (m) ->
  n = 0
  for y = 1, m.board_size
    for x = 1, m.board_size
      n += 1 if m\get_piece x, y
  n

resultats = {["1-0"]: true, ["0-1"]: true, ["1/2-1/2"]: true}

echapper = (v) ->
  s = tostring v or ""
  s = s\gsub("\\", "\\\\")
  s\gsub('"', '\\"')

ORDRE_ENTETES = {"Event", "Site", "Date", "Round", "White", "Black", "Result"}

-- ---------------------------------------------------------------------------
-- Export
-- ---------------------------------------------------------------------------

-- coups : liste des coups bruts du journal (« b4 d6 f8 »), taille : 8 ou 10,
-- entetes : table facultative (Event, Site, Date, Round, White, Black,
-- Result). Rend le texte PDN, ou nil et un message d'erreur.
Pdn.exporter = (coups, taille, entetes) ->
  unless taille == 8 or taille == 10
    return nil, "taille de plateau inconnue : #{taille}"
  m = moteur taille
  m\reset!
  lignes = {}
  courant = ""
  liste = coups or {}
  for i, coup in ipairs liste
    cases = [c for c in (coup or "")\gmatch "%S+"]
    return nil, "coup illisible : « #{coup} »" if #cases < 2
    coords = {}
    for c in *cases
      x, y = Notation.case c, taille, taille, false
      return nil, "case hors plateau : « #{c} »" unless x
      coords[#coords + 1] = {x, y}
    avant = compter m
    {sx, sy} = coords[1]
    return nil, "coup illégal : « #{coup} »" unless m\select_piece sx, sy
    for k = 2, #coords
      {mx, my} = coords[k]
      return nil, "coup illégal : « #{coup} »" unless m\move mx, my
    -- Le caractère de prise se déduit du nombre de pièces avant et après.
    prise = compter(m) < avant
    s = tostring Pdn.numero(sx, sy, taille)
    sep = if prise then "x" else "-"
    for k = 2, #coords
      {cx, cy} = coords[k]
      s ..= sep .. tostring(Pdn.numero cx, cy, taille)
    courant ..= (if courant == "" then "" else " ") .. s
    -- Une paire de coups par ligne ; un coup isolé est numéroté lui aussi.
    if i % 2 == 0 or i == #liste
      lignes[#lignes + 1] = "#{floor((i + 1) / 2)}. #{courant}"
      courant = ""
  entetes = entetes or {}
  entete_lignes = {}
  for cle in *ORDRE_ENTETES
    v = entetes[cle]
    entete_lignes[#entete_lignes + 1] = "[#{cle} \"#{echapper v}\"]" if v
  entete_lignes[#entete_lignes + 1] = "[GameType \"#{if taille == 10 then "20" else "21"}\"]"
  -- Le résultat clôt le texte des coups quand la partie est terminée.
  if resultats[entetes.Result] and #lignes > 0
    lignes[#lignes] ..= " #{entetes.Result}"
  saut = "\n"
  texte = ""
  if #lignes == 0
    texte = concat entete_lignes, saut
  else
    tete = concat entete_lignes, saut
    tete ..= saut .. saut
    corps = concat lignes, saut
    corps ..= saut
    texte = tete .. corps
  texte

-- ---------------------------------------------------------------------------
-- Import
-- ---------------------------------------------------------------------------

-- Texte des coups d'un fichier : retire les commentaires {…} (imbriqués),
-- les commentaires de ligne ;…, le contenu des variantes (…) et les fins de
-- ligne CRLF. Les lignes d'en-têtes sont rendues à part.
texte_coups = (lignes) ->
  sortie = {}
  prof = 0
  for l in *lignes
    l ..= "\n"
    i = 1
    while i <= #l
      c = l\sub i, i
      if c == "{" or c == "("
        prof += 1
      elseif c == "}" or c == ")"
        prof -= 1 if prof > 0
      elseif c == ";" and prof == 0
        break
      elseif prof == 0
        sortie[#sortie + 1] = c
      i += 1
  concat sortie

-- Premier coup légal correspondant à une liste de numéros PDN.
resoudre = (m, nums, est_prise) ->
  position = AiCheckers.depuis_jeu m
  for c in *position\coups!
    n0 = Pdn.numero c.depart[1], c.depart[2], m.board_size
    continue unless n0 == nums[1]
    nb = #c.chemin + 1
    if #c.prises == 0
      continue if est_prise
      {xf, yf} = c.chemin[1]
      return c if #nums == 2 and Pdn.numero(xf, yf, m.board_size) == nums[2]
    else
      continue unless est_prise
      {xf, yf} = c.chemin[#c.chemin]
      continue unless Pdn.numero(xf, yf, m.board_size) == nums[#nums]
      if #nums > 2
        bon = true
        for k = 2, math.min(#nums, nb)
          {xx, yy} = c.chemin[k - 1]
          bon = false unless Pdn.numero(xx, yy, m.board_size) == nums[k]
        continue unless bon
      return c
  nil

-- texte : contenu d'un fichier PDN ; taille : 8 ou 10. Rend
-- {entetes = {...}, coups = {coups bruts}} ou nil et un message d'erreur.
Pdn.importer = (texte, taille) ->
  unless taille == 8 or taille == 10
    return nil, "taille de plateau inconnue : #{taille}"
  return nil, "fichier vide" unless texte and texte\find "%S"
  entetes = {}
  lignes = {}
  for ligne in (texte .. "\n")\gmatch "([^\n]*)\n"
    cle, valeur = ligne\match '^%s*%[([^%s%]]+)%s+"(.-)"%]%s*$'
    unless cle
      cle, valeur = ligne\match "^%s*%[([^%]]*)%]%s*$"
    if cle
      entetes[cle] = valeur or ""
    else
      lignes[#lignes + 1] = ligne
  m = moteur taille
  m\reset!
  coups = {}
  for mot in texte_coups(lignes)\gmatch "%S+"
    mot = mot\gsub("%$%d+", "")
    continue if mot == ""
    break if resultats[mot] or mot == "*"
    n = #coups + 1
    -- Numérotation de coup, aussi bien « 4. » que « 4-5. » ou « 4... ».
    net = mot\gsub("^%d+%.%.%.", "")
    net = net\gsub("^%d+%s*[%-%.]%s*%d+%s*%.", "")
    net = net\gsub("^%d+%.", "")
    net = net\gsub("%.$", "")
    if net == ""
      continue
    nums = [tonumber v for v in net\gmatch "%d+"]
    seps = net\gsub("%d", "")
    if #nums < 2 or #seps != #nums - 1
      return nil, "coup illisible n°#{n} : « #{mot} »"
    est_prise = seps\find "x", 1, true
    if est_prise
      return nil, "coup illisible n°#{n} : « #{mot} »" if seps\gsub("x", "") != ""
    else
      return nil, "coup illisible n°#{n} : « #{mot} »" unless seps\gsub("-", "") == ""
    coup = resoudre m, nums, est_prise
    return nil, "coup illégal n°#{n} : « #{mot} »" unless coup
    clics = AiCheckers.depuis_jeu(m)\vers_clics coup
    {sx, sy} = clics[1]
    return nil, "coup illégal n°#{n} : « #{mot} »" unless m\select_piece sx, sy
    noms = {Notation.nom sx, sy, taille, false}
    for k = 2, #clics
      {mx, my} = clics[k]
      return nil, "coup illégal n°#{n} : « #{mot} »" unless m\move mx, my
      noms[#noms + 1] = Notation.nom mx, my, taille, false
    coups[#coups + 1] = concat noms, " "
  {entetes: entetes, coups: coups}

Pdn
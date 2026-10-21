import open from io
import abs, max, min from math
import char from string
import concat, insert from table
import char, len, sub, unicode from require".bg_utf8"
-- Compatibility hack for Lua 5.1+: unpack is global in 5.1, table.unpack in 5.2+
unpack or= table.unpack
SAV = do
  ok, DataStorage = pcall require, "datastorage"
  ok and "#{DataStorage\getDataDir!}/chess.sav"
rpairs = =>
  l = #@ + 1
  i = 0
  ->
    i += 1
    if i < l
      i, @[l-i]

-- Mouvement, pieces are now implicitly managed

blanc, blanche, noir, noire = 1, 1, 2, 2
local Mouvement

plateau = [l for l in [[
♜♞♝♛♚♝♞♜
♟♟♟♟♟♟♟♟
□□□□□□□□
□□□□□□□□
□□□□□□□□
□□□□□□□□
♙♙♙♙♙♙♙♙
♖♘♗♕♔♗♘♖
]]\gmatch"[^\n]+"]

class Position
  new: (coords) =>
    if coords.sub
      @[2] = #plateau + 1 - tonumber coords\sub(2, 2)
      @[1] = coords\sub(1, 1)\byte! % 32
    else
      @[1], @[2] = coords[1], coords[2]
  __add: (m) => Position{@[1] + m[1], @[2] + m[2]}
  __sub: (p) => Mouvement p, @
  __eq: (o) => @[1] == o[1] and @[2] == o[2]
  __tostring: => "#{char @[1]+96}#{#plateau + 1 - @[2]}"

class Mouvement
  new: (depart, arrivee, couleur) =>
    if tonumber depart
      @[1], @[2] = depart, arrivee
    else
      @[1], @[2] = arrivee[1] - depart[1], arrivee[2] - depart[2]
    @[2] = -@[2] if couleur == blanche
  abs: =>
    _a = [abs n for n in *@]
    min(unpack _a), max(unpack _a)
  coef: =>
    if @statique!
      return -1
    a, b = @abs!
    a / b
  droit: => @coef! == 0
  oblique: => @coef! == 1
  statique: => @[0] == 0 and @[1] == 0
  symetrique: => setmetatable {@[1], -@[2]}, Mouvement.__base
  __unm: => setmetatable {-@[1], -@[2]}, Mouvement.__base

class Piece
  new: (x, y, @plateau, @couleur) =>
    @position = Position{x, y}
    @sym = char(unicode(@@_sym) + 6*(@couleur-1))
    getmetatable(@).__tostring = @__tostring
  sym: ""        -- symbole de la pièce.
  autorise: nil  -- fonction permettant ou non un déplacement.
  bouge: =>
    for coup in *@plateau.historique
      cs = concat [c for c in *coup], "__"
      if c = coup[@couleur]
        -- Accept both captures 'x' and quiet moves '-' in history when detecting if the piece moved
        return true if c\match("(#{@_let}.*[-x]#{@position})")
  deplacer: (pos) =>
    {x1, y1}, {x2, y2} = @position, pos
    @plateau[y2][x2] = @
    @plateau[y1][x1] = false
    @position = pos
  mouvement: (depart, arrivee) => Mouvement depart, arrivee, @couleur
  __tostring: => "#{@sym}"

class Pion extends Piece
  _sym: "♙"
  _let: "P"
  _nom: "Pion"
  autorise: (arrivee, prise=false) =>
    mv = @mouvement @position, arrivee
    if prise
      mv\oblique! and mv[2] == 1
    else
      if mv\droit!
        mv[2] == 1 or (@position[2] == ({#plateau-1, 2})[@couleur] and mv[2] == 2)
  deplacer: (pos) =>
    @vulnerable_en_passant = select(2, (pos - @position)\abs!) == 2
    super pos
  promouvoir: (p) =>
    {x, y} = @position
    @plateau[y][x] = p x, y, @plateau, @couleur

-- Chess960, lot B (roque) : les Blancs occupent la rangée 8 du repère
-- interne (y=8), les Noirs la rangée 1 (y=1). Le roque 960 amène le roi en g
-- (côté h) ou en c (côté a), et la tour en f ou en d. Les droits sont
-- mémorisés par colonne d'origine de chaque tour (@droits_roque) : tout est
-- inactif en partie classique (@chess960 faux), dont le comportement est
-- inchangé.
ROI_FINAL_960 = {h: 7, a: 3}
TOUR_FINALE_960 = {h: 6, a: 4}
GLYPHE_960_BLANC = {K: "♔", Q: "♕", R: "♖", B: "♗", N: "♘"}
GLYPHE_960_NOIR = {K: "♚", Q: "♛", R: "♜", B: "♝", N: "♞"}

-- Chaîne 960 valide : 8 lettres anglaises (K = roi, Q = dame, R = tour,
-- B = fou, N = cavalier), avec exactement 1 roi, 1 dame, 2 tours, 2 fous
-- et 2 cavaliers.
chaine_960_valide = (chaine) ->
  return false unless type(chaine) == "string" and #chaine == 8
  comptes = {}
  for i = 1, 8
    c = chaine\sub i, i
    return false unless GLYPHE_960_BLANC[c]
    comptes[c] = (comptes[c] or 0) + 1
  comptes.K == 1 and comptes.Q == 1 and comptes.R == 2 and comptes.B == 2 and comptes.N == 2

-- Huit lignes d'échiquier (format de `creer_plateau` : lignes[1] = dos
-- blanc) pour une chaîne 960 ; les Noirs sont symétriques des Blancs.
lignes_960 = (chaine) ->
  dos_blanc = [GLYPHE_960_BLANC[chaine\sub i, i] for i = 1, 8]
  dos_noir = [GLYPHE_960_NOIR[chaine\sub i, i] for i = 1, 8]
  {
    concat dos_blanc
    "♙♙♙♙♙♙♙♙"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "□□□□□□□□"
    "♟♟♟♟♟♟♟♟"
    concat dos_noir
  }

-- Entiers de a à b inclus, dans l'ordre de parcours.
entre_960 = (a, b) ->
  pas = a <= b and 1 or -1
  r = {}
  x = a
  while true
    r[#r + 1] = x
    break if x == b
    x += pas
  r

-- Pose un roque 960 : libere d'abord les cases de depart du roi et de la
-- tour, puis les pose sur leurs cases finales (roi d'abord). Indispensable
-- quand les deux pieces se croisent ou s'echangent (roi en f, tour en g) :
-- enchainer deux `deplacer` effacerait l'une des deux, la case de depart de
-- la seconde etant devenue celle de la premiere.
placer_roque_960 = (plateau, roi, tour, pos_roi, pos_tour) ->
  {kx, ky} = roi.position
  {tx, ty} = tour.position
  plateau[ky][kx] = false
  plateau[ty][tx] = false
  roi.position = Position pos_roi
  plateau[pos_roi[2]][pos_roi[1]] = roi
  tour.position = Position pos_tour
  plateau[pos_tour[2]][pos_tour[1]] = tour
  true

-- Intention de roque 960 : le roi vise sa propre tour (même rangée,
-- notation 960 usuelle) ou sa case de destination (g/c) quand une tour du
-- même camp attend du côté correspondant. Renvoie la tour visée, ou nil.
-- La validation complète (droits, dégagement, échecs) a lieu dans
-- `verifier_coup`, qui dispose du contexte de la partie.
viser_tour_960 = (roi, arrivee) ->
  {x, y} = roi.position
  {ax, ay} = arrivee
  return nil unless ay == y
  echiquier = roi.plateau
  cible = echiquier[ay] and echiquier[ay][ax]
  if cible and cible._let == "T" and cible.couleur == roi.couleur
    return cible
  if ax == 7 or ax == 3
    for tx = 1, 8
      t = echiquier[y][tx]
      if t and t._let == "T" and t.couleur == roi.couleur and (tx > x) == (ax == 7)
        return t
  nil

class Roi extends Piece
  _sym: "♔"
  _let: "R"
  _nom: "Roi"
  roi: true
  autorise: (arrivee) =>
    {x, y} = @position
    if @plateau.chess960
      if tour = viser_tour_960 @, arrivee
        return tour
      mv = @mouvement @position, arrivee
      if select(2, mv\abs!) == 1
        return true
      return false
    mv = @mouvement @position, arrivee
    if select(2, mv\abs!) == 1
      return true
    elseif mv[2] == 0 and abs(mv[1]) == 2
      tour = @plateau[y][ ({[-2]:1, [2]:8})[mv[1]] ]
      if tour and not (@bouge! or tour\bouge!)
        return tour

class Dame extends Piece
  _sym: "♕"
  _let: "D"
  _nom: "Dame"
  autorise: (arrivee) =>
    mv = @mouvement @position, arrivee
    mv\droit! or mv\oblique!

class Fou extends Piece
  _sym: "♗"
  _let: "F"
  _nom: "Fou"
  autorise: (arrivee) =>
    mv = @mouvement @position, arrivee
    mv\oblique!

class Tour extends Piece
  _sym: "♖"
  _let: "T"
  _nom: "Tour"
  autorise: (arrivee) =>
    mv = @mouvement @position, arrivee
    mv\droit!

class Cavalier extends Piece
  _sym: "♘"
  _let: "C"
  _nom: "Cavalier"
  autorise: (arrivee) =>
    mv = @mouvement @position, arrivee
    mv\abs! == 1 and mv\coef! == .5

creer = (couleur) => (x, y, plateau) ->
  @ x, y, plateau, couleur

pieces = {char(9811+i), creer(p, couleur) for i, {p, couleur} in ipairs {
  {Roi, blanc},
  {Dame, blanche},
  {Tour, blanche},
  {Fou, blanc},
  {Cavalier, blanc},
  {Pion, blanc},
  {Roi, noir},
  {Dame, noire},
  {Tour, noire},
  {Fou, noir},
  {Cavalier, noir},
  {Pion, noir},
}}
pieces["□"] = -> false
pieces[" "] = -> false

-- Prise en passant : `cible` n'est capturable par `piece` (un pion) allant de
-- `depart` vers `arrivee` que si les trois cases sont alignees au sens strict :
-- la cible et la case d'arrivee sur la MEME COLONNE (l'arrivee est la case
-- « derriere » le pion pris), la cible et le pion qui prend sur la MEME RANGEE,
-- et les deux pions ADJACENTS en colonne. L'ecart de rangee (l'arrivee est une
-- rangee plus loin dans le sens de marche du pion qui prend) complete le tout.
-- Sans la verification de colonne, un pion blanc en d5 « prend en passant » un
-- pion noir en a5 en jouant simplement d5-c6 (position du plantage signale
-- depuis la liseuse) : une seule fonction partagee evite d'avoir deux copies
-- de cette regle (`verifier_coup` et la capture effective de `deplacer`).
passage_valide = (cible, piece, depart, arrivee) ->
  return false unless cible and piece and piece._let == "P"
  return false unless cible ~= piece and cible.position and depart and arrivee
  {xc, yc} = cible.position
  {xd, yd} = depart
  {xa, ya} = arrivee
  return false unless xc == xa and yc == yd and abs(xd - xc) == 1
  Mouvement(cible.position, arrivee, piece.couleur)[2] == 1


-- Lecture de chess.sav : joueur, « coups=… », historique, plateau. Renvoie
-- faux (sans lever) des que le contenu est illisible ; `plateau` du jeu n'est
-- alors pas touche, si bien que `.charger` retombe sur une partie neuve.
lire_charge = (jeu, f) ->
  joueur = tonumber f\read!
  restants = (f\read! or "")\match"^coups=(.*)$"
  ligne_histo = f\read!
  data = f\read"*a"\gsub "\n+$", ""
  return false unless joueur and restants and ligne_histo
  lignes = [l for l in data\gmatch"[^\n]+"]
  return false unless #lignes == #plateau
  jeu.joueur = joueur
  jeu.coups_uci = [c for c in restants\gmatch"%S+"]
  jeu.historique = [ [c for c in coup\gmatch"%S+"] for coup in ligne_histo\gmatch"[^,]+"]
  jeu\creer_plateau lignes
  true

with :pieces, :Roi, :Dame, :Tour, :Fou, :Cavalier, :Pion
  joueurs = {noir, blanc}
  -- drapeau de contournement des vérifications (case à cocher de l'interface)
  .sans_verification = false

  .autre_joueur = => joueurs[@joueur % 2 + 1]
  .afficher = =>
    concat([ concat(["#{x or ' '}" for x in *ligne]) for _, ligne in rpairs @plateau ], "\n")

  -- `coups_uci` : journal des coups en notation UCI. Il est écrit par
  -- l'interface (board_games_chess) qui le tient a jour ; le moteur ne fait
  -- que le conserver dans la sauvegarde. Ligne dediee « coups=… » : aucun
  -- ancien format n'est lu. Toute lecture invalide (fichier tronque, ligne
  -- « coups= » absente, historique illisible, plateau incomplet) vaut
  -- « nouvelle partie » : jamais d'exception.
  .charger = =>
    -- Le format de sauvegarde ne connait pas le Chess960 : une partie
    -- reprise est toujours classique (droits de roque 960 desarmes).
    @chess960 = false
    @chaine_960 = nil
    @droits_roque = nil
    @origines_tours = nil
    @plateau = nil
    if f = open SAV
      valide = pcall lire_charge, @, f
      f\close!
      @plateau = nil unless valide
    @commencer! if not @plateau

  .sauver = =>
    if f = open SAV, "w"
      f\write "#{@joueur}\n"
      f\write "coups=#{concat(@coups_uci or {}, ' ')}\n"
      f\write concat([concat h, ' ' for h in *@historique], ',').."\n"
      f\write @afficher!
      f\close!

  .pieces = => [p for l in *@plateau for p in *l when p]

  .creer_plateau = (lignes) =>
    @plateau = {}
    @plateau[y] = [pieces[sub(l, x, x)](x, y, @plateau) for x = 1, len l] for y, l in rpairs lignes
    @plateau.pieces = pieces
    @plateau.historique = @historique
    @plateau.chess960 = @chess960
    @roi = {}
    for p in *@pieces!
      if p.roi
        @roi[p.couleur] = p

  .commencer = (chaine) =>
    if chaine != nil
      return @disposer_960 chaine
    @chess960 = false
    @chaine_960 = nil
    @origines_tours = nil
    @droits_roque = nil
    @joueur = blanc
    @historique = {}
    @coups_uci = {}
    @piece = nil
    @message = ""
    @clics_piece = 0
    @creer_plateau [l for _, l in rpairs plateau]

  .choisir = (pos) =>
    {x1, y1} = pos
    return unless @plateau
    return unless @plateau[y1]
    return unless x1 >= 1 and x1 <= #@plateau[y1]
    piece = @plateau[y1][x1]

    -- Si on clique sur la pièce déjà sélectionnée
    if @piece and piece == @piece and @depart == pos
      @clics_piece += 1
      if @clics_piece >= 2
        @message = "#{piece._nom} désélectionné#{piece._nom == 'Dame' and 'e' or ''}"
        @piece = nil
        @clics_piece = 0
        return nil
      else
        @message = "#{piece._nom} toujours sélectionné#{piece._nom == 'Dame' and 'e' or ''} (cliquer encore une fois pour désélectionner)"
        return @piece

    @depart = pos
    @clics_piece = 0
    @message = ""
    if not piece
      @message = "Case vide"
      return nil
    if piece.couleur ~= @joueur
      couleur_adverse = piece.couleur == blanc and "blanche" or "noire"
      joueur_actuel = @joueur == blanc and "blancs" or "noirs"
      @message = "C'est aux #{joueur_actuel} de jouer (pièce #{couleur_adverse} sélectionnée)"
      return nil
    if piece and piece.couleur == @joueur
      @piece = piece
      for x2 = 1, #@plateau[1]
        for y2 = 1, #@plateau
          but = Position{x2, y2}
          if @verifier_coup but, nil, false, false, @sans_verification
            @message = "#{piece._nom} sélectionné#{piece._nom == 'Dame' and 'e' or ''} en #{@depart}"
            return piece
      if @sans_verification
        @message = "#{piece._nom} sélectionné#{piece._nom == 'Dame' and 'e' or ''} en #{@depart} (vérifications désactivées)"
        return piece
      @piece = nil
      en_echec = @case_menacee @roi[@joueur].position, (@joueur == blanc) and noir or blanc
      if en_echec
        @message = "#{piece._nom} : aucun coup possible, le roi est en échec"
      else
        @message = "#{piece._nom} : aucun coup possible"
      return nil

  .deplacer = (pos) =>
    valide, prise, roque = @verifier_coup pos, @piece, true, false, @sans_verification
    if not valide
      @message = "Coup illégal (#{@piece._nom} reste sélectionné#{@piece._nom == 'Dame' and 'e' or ''})"
      return nil
    if valide
      {x, y} = pos
      roi_avant = nil
      tour_avant = nil
      -- Case notée dans l'historique. En roque 960, la notation usuelle est
      -- « roi prend sa tour » (même convention qu'UCI_Chess960) : la case
      -- d'arrivée du roi (g/c) ne permet pas de retrouver la tour d'origine.
      cible_notation = pos
      if @chess960 and roque
        roi_avant = @piece.position
        tour_avant = roque.position
        cote = tour_avant[1] > roi_avant[1] and "h" or "a"
        -- Notation 960 (roi vers sa tour) : le roi rejoint sa case finale
        -- (g/c), la tour la sienne (f/d) ; chacun reste sur place s'il y est
        -- deja (roi en g/c, tour en f/d).
        cible_roi = Position{ROI_FINAL_960[cote], y}
        cible_tour = Position{TOUR_FINALE_960[cote], y}
        cible_notation = tour_avant
        placer_roque_960 @plateau, @piece, roque, cible_roi, cible_tour
      else
        @piece\deplacer pos
        if roque
          roque.position_initiale = roque.position
          roque\deplacer Position{(x + @depart[1])/2, y}
      roi_menace, cause = @case_menacee @roi[@joueur].position
      if roi_menace and not @sans_verification
        @message = "Il faut sortir de l'échec : " .. cause
        if @chess960 and roque
          -- Roque 960 : aucune prise possible, et les deux pieces peuvent
          -- s'etre croisees ; on les replace d'un seul geste.
          placer_roque_960 @plateau, @piece, roque, roi_avant, tour_avant
        else
          @piece\deplacer @depart
          @plateau[y][x] = prise or false
          if roque
            roque\deplacer roque.position_initiale
        @piece = nil
        @clics_piece = 0
        return
      if prise and @prise_en_passant and
         passage_valide(@prise_en_passant, @piece, @depart, pos)
        {xp, yp} = @prise_en_passant.position
        @plateau[yp][xp] = false
        @prise_en_passant = nil
      @prise_en_passant = nil
      if @piece._let == "P"
        if (y == 1 or y == #@plateau)
          @a_promouvoir = @piece
        if @piece.vulnerable_en_passant
          @prise_en_passant = @piece
      @maj_droits_960 prise if @chess960
      coup = "#{@piece._let}#{@depart}#{prise and 'x' or '-'}#{cible_notation}"
      prochain_joueur = (@joueur == blanc) and "noirs" or "blancs"
      @message = "#{coup} — Au tour des #{prochain_joueur}"
      @clics_piece = 0
      if @joueur == blanc
        @historique[#@historique+1] = {coup}
        @joueur = noir
      else
        insert @historique[#@historique], coup
        @joueur = blanc
      @piece = nil
      pos

  .toucher = (pos) =>
    pos = Position pos
    -- Si on clique sur la pièce déjà sélectionnée, gérer le compteur de clics
    if @piece
      {x, y} = pos
      return unless @plateau
      return unless @plateau[y]
      return unless x >= 1 and x <= #@plateau[y]
      piece_cliquee = @plateau[y][x]
      if piece_cliquee == @piece and @depart == pos
        @choisir pos
      else
        @deplacer pos
    else
      @choisir pos

  .chemin_libre = (depart, arrivee) =>
    {x1, y1} = depart
    {dx, dy} = Mouvement depart, arrivee
    n = max abs(dx), abs(dy)
    dx, dy = dx/n, dy/n
    for i = 1, n-1
      return false if @plateau[y1 + i*dy] and @plateau[y1 + i*dy][x1 + i*dx]
    true

  .verifier_coup = (arrivee, piece=@piece, roque=false, check_attack=false, ignorer_passage=false) =>
    {x2, y2} = arrivee
    prise = @plateau[y2][x2] or (
      not ignorer_passage and
      passage_valide(@prise_en_passant, piece, piece.position, arrivee) and
      @prise_en_passant
    )
    if @chess960 and piece and piece.roi and prise and prise._let == "T" and
       prise.couleur == piece.couleur and y2 == piece.position[2]
      -- Notation 960 : le roi rejoint sa propre tour ; ce n'est pas une prise.
      prise = false
    return nil, "Couleur identique : #{piece.couleur}, #{prise.couleur}" if prise and prise.couleur == piece.couleur
    legal = piece\autorise(arrivee, prise or check_attack)
    if @chess960 and roque and piece and piece.roi and type(legal) == "table" and legal._let == "T"
      if @roque_960_valide piece, legal, arrivee
        return true, false, legal
      -- Repli : un pas ordinaire du roi (ex. f→g) reste autorisé ; rejoindre
      -- sa tour sans droit de roque n'est jamais un coup normal.
      {tx, ty} = legal.position
      unless x2 == tx and y2 == ty
        mv = Mouvement piece.position, arrivee
        if select(2, mv\abs!) == 1 and @chemin_libre(piece.position, arrivee)
          return true, prise, false
      return false
    if roque and type(legal) == "table" and legal._let == "T"
      -- Do not allow castling if the king is already in check
      if @case_menacee(piece.position)
        legal = false
      else
        d = piece.position[1]
        delta = (x2 - d) / abs(x2 - d)
        for x = d + delta, x2 - delta, delta
          if @case_menacee(Position{x, y2})
            legal = false
            break
    if legal and @chemin_libre(piece.position, arrivee)
      return true, prise, type(legal) == "table" and legal
    false

  .case_menacee = (case) =>
    -- Check if a square is threatened by opponent piece (used for check detection)
    {x, y} = case
    menacee = @plateau[y][x]
    -- if we check an empty square, we want to know if an opponent can move there
    target_color = menacee and menacee.couleur or @joueur
    for piece in *@pieces!
      continue if piece.position == case
      -- only consider attackers from the other side
      if piece.couleur ~= target_color and @verifier_coup(case, piece, false, true)
        if menacee
          return true, "#{menacee} #{menacee.position} menacée par #{piece} #{piece.position}"
        else
          return true, "case #{case} menacée par #{piece} #{piece.position}"

  -- Mise en place d'une position Chess960 depuis sa chaîne (ex. "RNBQKBNR",
  -- lettres anglaises ; les Noirs sont symétriques). Réinitialise la partie
  -- (trait aux Blancs, journaux vides) et arme les droits de roque : une
  -- entrée par colonne d'origine de chaque tour. Renvoie vrai, ou nil et un
  -- message si la chaîne est invalide (la partie en cours est inchangée).
  .disposer_960 = (chaine) =>
    unless chaine_960_valide chaine
      return nil, "chaîne 960 invalide : #{tostring chaine}"
    @chess960 = true
    @chaine_960 = chaine
    @joueur = blanc
    @historique = {}
    @coups_uci = {}
    @piece = nil
    @depart = nil
    @message = ""
    @clics_piece = 0
    @prise_en_passant = nil
    @a_promouvoir = nil
    @origines_tours = {[blanc]: {}, [noir]: {}}
    @droits_roque = {[blanc]: {}, [noir]: {}}
    @creer_plateau lignes_960 chaine
    for couleur in *{blanc, noir}
      dos = couleur == blanc and 8 or 1
      for x = 1, 8
        p = @plateau[dos][x]
        if p and p._let == "T"
          @origines_tours[couleur][#@origines_tours[couleur] + 1] = x
          @droits_roque[couleur][x] = true
    true

  -- Droits de roque 960 du camp demandé (le trait par défaut) : copie de la
  -- table {[colonne_d_origine]: true}. En partie classique, table vide.
  .droits_960 = (couleur) =>
    couleur or= @joueur
    droits = @droits_roque and @droits_roque[couleur]
    {col, true for col, _ in pairs droits or {}}

  -- Mise à jour des droits après le coup qui vient d'être joué (positions
  -- déjà à jour) : le roi fait perdre les deux côtés ; une tour qui quitte
  -- sa rangée d'origine, ou une tour prise sur sa case d'origine, fait
  -- perdre son côté. Ne fait rien en partie classique.
  .maj_droits_960 = (prise) =>
    return unless @chess960 and @droits_roque
    if @piece and @piece.roi
      @droits_roque[@piece.couleur] = {}
    elseif @piece and @piece._let == "T" and @depart
      dos = @piece.couleur == blanc and 8 or 1
      if @depart[2] == dos
        @droits_roque[@piece.couleur][@depart[1]] = nil
    if prise and prise._let == "T" and prise.position
      dos = prise.couleur == blanc and 8 or 1
      if prise.position[2] == dos
        dr = @droits_roque[prise.couleur]
        dr[prise.position[1]] = nil if dr
    true

  -- Roque 960 complet : le roi `roi` roque avec la tour `tour`, l'arrivée
  -- jouée désignant la tour elle-même ou la case de destination du roi.
  -- Le roi finit en g (côté h) ou en c (côté a), la tour en f ou en d ;
  -- tout le parcours du roi ET de la tour doit être libre (sauf eux deux) ;
  -- le roi ne doit ni être en échec, ni traverser une case attaquée, ni
  -- arriver en échec. Les droits (colonne d'origine) doivent être intacts.
  .roque_960_valide = (roi, tour, arrivee) =>
    return false unless roi and tour and arrivee
    return false unless tour._let == "T" and tour.couleur == roi.couleur
    {kx, ky} = roi.position
    {tx, ty} = tour.position
    {ax, ay} = arrivee
    dos = roi.couleur == blanc and 8 or 1
    return false unless ky == dos and ty == dos and ay == dos
    cote = tx > kx and "h" or (tx < kx and "a" or nil)
    return false unless cote
    dest_roi = ROI_FINAL_960[cote]
    dest_tour = TOUR_FINALE_960[cote]
    return false unless (ax == tx and ay == ty) or (ax == dest_roi and ay == dos)
    droits = @droits_roque and @droits_roque[roi.couleur]
    return false unless droits and droits[tx]
    for x in *entre_960 kx, dest_roi
      p = @plateau[dos][x]
      return false if p and p ~= roi and p ~= tour
    for x in *entre_960 tx, dest_tour
      p = @plateau[dos][x]
      return false if p and p ~= roi and p ~= tour
    for x in *entre_960 kx, dest_roi
      return false if @case_menacee Position{x, dos}
    true

  .generer_position_960 = (n) =>
    -- `rangs` et non `pieces` : `pieces` est la table de fabrique des pièces
    -- du module, qu'une affectation directe écraserait (toute création de
    -- plateau échouait ensuite, y compris `disposer_960`).
    rangs = {nil, nil, nil, nil, nil, nil, nil, nil}
    -- light-squared bishop first
    lb = n % 4
    n = math.floor(n / 4)
    rangs[lb*2 + 2] = "B"
    db = n % 4
    n = math.floor(n / 4)
    rangs[db*2 + 1] = "B"
    -- queen
    empties = [i for i=1,8 when rangs[i] == nil]
    q = n % 6
    n = math.floor(n / 6)
    rangs[empties[q+1]] = "Q"
    -- knights
    empties = [i for i=1,8 when rangs[i] == nil]
    combos = {}
    for a=1,#empties
      for b=a+1,#empties
        combos[#combos+1] = {a, b}
    k = n % 10
    n = math.floor(n / 10)
    a, b = combos[k+1][1], combos[k+1][2]
    rangs[empties[a]] = "N"
    rangs[empties[b]] = "N"
    -- rooks and king
    empties = [i for i=1,8 when rangs[i] == nil]
    rangs[empties[1]] = "R"
    rangs[empties[2]] = "K"
    rangs[empties[3]] = "R"
    concat rangs

  .tirer_position_960 = =>
    @generer_position_960 math.random(0, 959)

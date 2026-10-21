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

class Roi extends Piece
  _sym: "♔"
  _let: "R"
  _nom: "Roi"
  roi: true
  autorise: (arrivee) =>
    {x, y} = @position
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
    @roi = {}
    for p in *@pieces!
      if p.roi
        @roi[p.couleur] = p

  .commencer = =>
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
      @piece\deplacer pos
      if roque
        roque.position_initiale = roque.position
        roque\deplacer Position{(x + @depart[1])/2, y}
      roi_menace, cause = @case_menacee @roi[@joueur].position
      if roi_menace and not @sans_verification
        @message = "Il faut sortir de l'échec : " .. cause
        @piece\deplacer @depart
        @plateau[y][x] = prise or false
        @piece = nil
        @clics_piece = 0
        if roque
          roque\deplacer roque.position_initiale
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
      coup = "#{@piece._let}#{@depart}#{prise and 'x' or '-'}#{pos}"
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
    return nil, "Couleur identique : #{piece.couleur}, #{prise.couleur}" if prise and prise.couleur == piece.couleur
    legal = piece\autorise(arrivee, prise or check_attack)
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

  .generer_position_960 = (n) =>
    pieces = {nil, nil, nil, nil, nil, nil, nil, nil}
    -- light-squared bishop first
    lb = n % 4
    n = math.floor(n / 4)
    pieces[lb*2 + 2] = "B"
    db = n % 4
    n = math.floor(n / 4)
    pieces[db*2 + 1] = "B"
    -- queen
    empties = [i for i=1,8 when pieces[i] == nil]
    q = n % 6
    n = math.floor(n / 6)
    pieces[empties[q+1]] = "Q"
    -- knights
    empties = [i for i=1,8 when pieces[i] == nil]
    combos = {}
    for a=1,#empties
      for b=a+1,#empties
        combos[#combos+1] = {a, b}
    k = n % 10
    n = math.floor(n / 10)
    a, b = combos[k+1][1], combos[k+1][2]
    pieces[empties[a]] = "N"
    pieces[empties[b]] = "N"
    -- rooks and king
    empties = [i for i=1,8 when pieces[i] == nil]
    pieces[empties[1]] = "R"
    pieces[empties[2]] = "K"
    pieces[empties[3]] = "R"
    table.concat pieces

  .tirer_position_960 = =>
    @generer_position_960 math.random(0, 959)

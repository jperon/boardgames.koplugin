-- ai_latrunculorum.moon
-- Adaptateur Latrunculorum (Ludus Latrunculorum) pour le moteur commun search.moon.
--
-- Source d'autorite : docs/regles/latrunculorum-reference.md (seul document
-- faisant foi ; latrunculorum.moon ne sert qu'a la disposition de depart, au
-- nombre de pieces et aux coordonnees). Sections reprises :
--   * §1 Phases : placement a tour de role, Blancs d'abord, 20 pieces chacun ;
--     aucune capture en phase 1 ; phase 2 = deplacements et captures.
--   * §2 Regulae Motionum : simple = case orthogonale vide ; saut = par-dessus
--     une piece (alliee ou adverse) vers la case vide juste derriere ; sauter
--     un adversaire capture, sauter un allie ne capture pas ; les sauts
--     s'enchainent depuis la case d'arrivee et l'enchainement peut s'arreter
--     n'importe ou. Capture forcee : si au moins un saut capturant existe,
--     seuls les sauts sont jouables (reference §2, dernier point).
--   * §3 Regulae Capturae : encerclement (deux pieces opposees sur un axe) ;
--     coin (deux cases voisines du coin) ; par saut ; un simple deplacement
--     entre deux ennemis ne capture PAS ; liberation si un encercleur est
--     capture ; l'encerclement ne se declenche que pour le joueur venant de
--     jouer.
--   * §4 Figurinae Captae Immobiles / Remotio : les pieces capturees sont
--     marquees (1 -> 3 blanc marque, 2 -> 4 noir marque) et restent sur le
--     plateau ; une piece marquee n'est plus mobile, ne peut ni capturer, ni
--     encercler, ni etre sautee de nouveau ; au debut du tour du joueur au
--     trait, ses propres marques sont retirees (le coup du trait les retire,
--     annulable). Les marques du joueur au trait sont traitees comme des
--     cases vides pour generer ses coups, evaluer la fin et compter.
--   * §5 Finis Ludi : fin quand le joueur au trait a <= 1 piece, ou aucun coup
--     legal, ou abandon ; gagnant = le plus de pieces (egalite = nul) ; nul
--     apres `nul_apres` demi-coups sans capture (parametre, defaut 60).
--   * §6 Interface : coup placement {type:"placement", x, y} ou tour
--     {type:"tour", depart, chemin, prises} ; `pieces_a_retirer`, `vainqueur`,
--     `raison_fin`, `vers_clics`.
--
-- Decisions (ambiguites de la reference) :
--   * Liberation (§3) : a la retraite de ses marques, un joueur libere une
--     piece capturee par ENCERCLEMENT dont les encercleurs actifs ont disparu
--     (re-evaluation de l'encerclement). Une piece capturee par SAUT reste
--     capturee (raison "j" conservee dans @src). Les marques injectees sans
--     raison connue (tests) sont traitees comme encerclement.
--   * Capture forcee : « seuls les sauts sont jouables » est pris au sens
--     litteral (tous les sauts, capturants ou non) des qu'un saut capturant
--     existe pour le joueur.
--   * Encerclement : seule la case d'arrivee de chaque saut et ses quatre
--     voisines sont examinees (comportement conserve de latrunculorum.moon,
--     non contredit par la reference).
import bxor from require "bit"
import abs, floor from math
import concat from table
Zobrist = require "zobrist"

MAT = 1000000
ZB = Zobrist.table 64, 5
ZS = Zobrist.table 2, 1
DIRS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

XI, YI = {}, {}
for i = 1, 64
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1

idx = (x, y) -> (y - 1) * 8 + x
dans = (x, y) -> x >= 1 and x <= 8 and y >= 1 and y <= 8

-- Bonus de centralite (phase 1 et ordonnancement des coups).
bonus_centre = (i) ->
  d = abs(XI[i] - 4.5) + abs(YI[i] - 4.5)
  floor 7 - d

-- §3 : la piece en pos (couleur `cap` adverse) est-elle encerclee par deux
-- pieces ACTIVES de couleur cap, sur deux cotes opposes (ou deux voisines du
-- coin) ? Les pieces marquees n'encerclent pas.
encercle_dans = (w, pos, cap) ->
  x, y = XI[pos], YI[pos]
  if x > 1 and x < 8 and w[idx(x - 1, y)] == cap and w[idx(x + 1, y)] == cap
    return true
  if y > 1 and y < 8 and w[idx(x, y - 1)] == cap and w[idx(x, y + 1)] == cap
    return true
  if x == 1 and y == 1
    return w[idx(2, 1)] == cap and w[idx(1, 2)] == cap
  if x == 8 and y == 1
    return w[idx(8, 2)] == cap and w[idx(7, 1)] == cap
  if x == 1 and y == 8
    return w[idx(1, 7)] == cap and w[idx(2, 8)] == cap
  if x == 8 and y == 8
    return w[idx(8, 7)] == cap and w[idx(7, 8)] == cap
  false

-- Marque (opp+2) les pieces adverses actives encerclees dans le voisinage de
-- la case pos ; renvoie la liste des cases nouvellement marquees.
encerclements = (w, pos, t) ->
  opp = 3 - t
  x, y = XI[pos], YI[pos]
  cands = {pos}
  for d in *DIRS
    nx, ny = x + d[1], y + d[2]
    cands[#cands + 1] = idx(nx, ny) if dans(nx, ny)
  res = {}
  for c in *cands
    if w[c] == opp and encercle_dans(w, c, t)
      w[c] = opp + 2
      res[#res + 1] = c
  res

-- Sauts disponibles depuis la case i sur le plateau de travail w (les marques
-- du joueur au trait y sont deja des cases vides). Saut par-dessus un pion
-- allie actif (sans prise) ou adverse actif (prise) vers une case vide.
saut_depuis = (w, i, t) ->
  x, y = XI[i], YI[i]
  opp = 3 - t
  res = {}
  for d in *DIRS
    nx, ny = x + d[1], y + d[2]
    if dans(nx, ny)
      j = idx(nx, ny)
      vj = w[j]
      if vj == t or vj == opp
        lx, ly = nx + d[1], ny + d[2]
        if dans(lx, ly) and w[idx(lx, ly)] == 0
          res[#res + 1] = {dest: idx(lx, ly), saute: j, prise: vj == opp}
  res

-- Enchaine les sauts depuis i ; chaque prefixe est un tour legal (§2).
enum_chaines = (w, i, t, depart, chemin, prises, visites, out) ->
  opp = 3 - t
  for h in *saut_depuis(w, i, t)
    continue if visites[h.dest]
    w[i] = 0
    if h.prise
      w[h.saute] = opp + 2
    w[h.dest] = t
    nouveaux = encerclements w, h.dest, t
    chemin[#chemin + 1] = {XI[h.dest], YI[h.dest]}
    prises[#prises + 1] = {XI[h.saute], YI[h.saute]} if h.prise
    visites[h.dest] = true
    out[#out + 1] = {
      type: "tour"
      depart: {depart[1], depart[2]}
      chemin: [v for v in *chemin]
      prises: [v for v in *prises]
    }
    enum_chaines w, h.dest, t, depart, chemin, prises, visites, out
    visites[h.dest] = nil
    prises[#prises] = nil if h.prise
    chemin[#chemin] = nil
    for c in *nouveaux
      w[c] = opp
    w[h.dest] = 0
    w[h.saute] = opp if h.prise
    w[i] = t

-- Deplacements simples depuis i (case orthogonale vide).
enum_simples = (w, i, depart, out) ->
  x, y = XI[i], YI[i]
  for d in *DIRS
    nx, ny = x + d[1], y + d[2]
    if dans(nx, ny) and w[idx(nx, ny)] == 0
      out[#out + 1] = {
        type: "tour"
        depart: {depart[1], depart[2]}
        chemin: {{nx, ny}}
        prises: {}
      }

-- Serialisation texte (exporter!/importer) : src encode sur 64 caracteres
-- ("-" vide, "j" capture par saut, "e" capture par encerclement).
src_chars = (src) ->
  concat [(src[i] or "-") for i = 1, 64]

parse_src = (s) ->
  res = {}
  for i = 1, #s
    c = s\sub i, i
    res[i] = c if c == "j" or c == "e"
  res

-- Un instantane de pile (`_instantane`) : b (64), trait, phase, pp,
-- demi, h1, h2, src, raison (raison en dernier car elle peut contenir des
-- espaces).
parse_snapshot = (ligne) ->
  mots = [m for m in ligne\gmatch "%S+"]
  return nil unless mots[1] == "s"
  b = [tonumber(mots[i + 1]) for i = 1, 64]
  j = 66
  o = {
    b: b
    trait: tonumber mots[j]
    phase: tonumber mots[j + 1]
    pp: {tonumber(mots[j + 2]), tonumber(mots[j + 3])}
    demi: tonumber mots[j + 4]
    h1: tonumber mots[j + 5]
    h2: tonumber mots[j + 6]
    src: parse_src mots[j + 7]
  }
  raison = concat [mots[k] for k = j + 8, #mots], " "
  o.raison = (raison != "" and raison != "-") and raison or nil
  o

with {}
  .MAT = MAT

  .nouveau = (opts) ->
    o = {
      b: [0 for _ = 1, 64]
      src: {}
      trait: 1
      phase: 1
      pp: {0, 0}
      pile: {}
      h1: 0
      h2: 0
      nul_apres: (opts and opts.nul_apres) or 60
      demi_sans_capture: 0
      raison: nil
    }
    setmetatable o, __index: .methodes
    o\recalculer_hachage!
    o

  -- Conversion depuis l'objet de latrunculorum.moon (plateau codes 1/2/11/22).
  .depuis_jeu = (latr) ->
    o = .nouveau!
    for y = 1, 8
      for x = 1, 8
        v = latr.plateau[y][x]
        o.b[idx(x, y)] = (v == 11 and 3) or (v == 22 and 4) or v
    o.trait = latr.joueur
    o.phase = latr.phase
    o.pp = {latr.pieces_placed[1], latr.pieces_placed[2]}
    o\recalculer_hachage!
    o

  -- Reconstruction depuis une chaine produite par `exporter` : etat complet
  -- (plateau, marques, trait, phase, reserve, compteur de nul, raison) et
  -- historique d'annulation (pile d'instantanes) pour retrouver annuler!.
  .importer = (chaine) ->
    o = .nouveau!
    o.b = [0 for _ = 1, 64]
    o.src = {}
    o.pile = {}
    for ligne in chaine\gmatch "[^\n]+"
      cle = ligne\match "^%S+"
      if cle == "trait"
        o.trait = tonumber ligne\match "(%d+)"
      elseif cle == "phase"
        o.phase = tonumber ligne\match "(%d+)"
      elseif cle == "pp"
        a, b = ligne\match "(%d+)%s+(%d+)"
        o.pp = {tonumber(a), tonumber(b)}
      elseif cle == "demi"
        o.demi_sans_capture = tonumber ligne\match "(%-?%d+)"
      elseif cle == "nul_apres"
        o.nul_apres = tonumber ligne\match "(%d+)"
      elseif cle == "raison"
        r = ligne\match "^raison%s+(.*)$"
        o.raison = (r != "-") and r or nil
      elseif cle == "b"
        mots = [m for m in ligne\gmatch "%S+"]
        for i = 1, 64
          o.b[i] = tonumber mots[i + 1]
      elseif cle == "src"
        o.src = parse_src ligne\match "src%s+(%S+)"
      elseif cle == "s"
        s = parse_snapshot ligne
        o.pile[#o.pile + 1] = s if s
    o\recalculer_hachage!
    o

  .methodes =
    recalculer_hachage: =>
      h1, h2 = 0, 0
      for i = 1, 64
        v = @b[i]
        if v ~= 0
          h1 = bxor h1, ZB[i][v][1]
          h2 = bxor h2, ZB[i][v][2]
      if @trait == 2
        h1 = bxor h1, ZS[2][1][1]
        h2 = bxor h2, ZS[2][1][2]
      @h1, @h2 = h1, h2

    hachage: => @h1, @h2

    -- Sauvegarde texte de l'etat complet (voir `.importer`).
    exporter: =>
      lignes = {
        "LATRUN 1"
        "trait #{@trait}"
        "phase #{@phase}"
        "pp #{@pp[1]} #{@pp[2]}"
        "demi #{@demi_sans_capture}"
        "nul_apres #{@nul_apres}"
        "raison #{@raison or '-'}"
        "b #{concat @b, ' '}"
        "src #{src_chars @src}"
        "pile #{#@pile}"
      }
      for s in *@pile
        lignes[#lignes + 1] = "s #{concat s.b, ' '} #{s.trait} #{s.phase} #{s.pp[1]} #{s.pp[2]} #{s.demi} #{s.h1} #{s.h2} #{src_chars s.src} #{s.raison or '-'}"
      concat lignes, "\n"

    -- Cases marquees du joueur au trait (§4.4), a retirer par son prochain coup.
    pieces_a_retirer: =>
      code = @trait + 2
      res = {}
      for i = 1, 64
        if @b[i] == code
          res[#res + 1] = {XI[i], YI[i]}
      res

    -- §1 : en phase 1, tout case vide est une pose possible.
    coups: =>
      out = {}
      if @phase == 1
        for y = 1, 8
          for x = 1, 8
            if @b[idx(x, y)] == 0
              out[#out + 1] = {type: "placement", x: x, y: y}
        return out
      t = @trait
      -- Plateau de travail : les marques du joueur au trait sont des cases vides.
      w = {}
      for i = 1, 64
        v = @b[i]
        w[i] = (v == t + 2 and 0) or v
      -- §2 : capture forcee des qu'un saut capturant existe.
      force = false
      for i = 1, 64
        if w[i] == t
          for h in *saut_depuis(w, i, t)
            if h.prise
              force = true
              break
        break if force
      for i = 1, 64
        if w[i] == t
          depart = {XI[i], YI[i]}
          if force
            enum_chaines w, i, t, depart, {}, {}, {}, out
          else
            enum_simples w, i, depart, out
            enum_chaines w, i, t, depart, {}, {}, {}, out
      out

    _instantane: =>
      src2 = {}
      for i, v in pairs @src
        src2[i] = v
      {
        b: [v for v in *@b]
        src: src2
        trait: @trait
        phase: @phase
        pp: {@pp[1], @pp[2]}
        h1: @h1
        h2: @h2
        demi: @demi_sans_capture
        raison: @raison
      }

    jouer: (coup) =>
      @pile[#@pile + 1] = @_instantane!
      if @phase == 1
        i = idx(coup.x, coup.y)
        error "pose occupee" if @b[i] ~= 0
        @b[i] = @trait
        @pp[@trait] += 1
        if @pp[1] == 20 and @pp[2] == 20
          @phase = 2
          @trait = 1
        else
          @trait = 3 - @trait
        @recalculer_hachage!
        return
      t = @trait
      opp = 3 - t
      capture = false
      x, y = coup.depart[1], coup.depart[2]
      for step in *coup.chemin
        nx, ny = step[1], step[2]
        dx, dy = nx - x, ny - y
        if abs(dx) + abs(dy) == 2
          mi = idx(x + dx / 2, y + dy / 2)
          if @b[mi] == opp
            @b[mi] = opp + 2
            @src[mi] = "j"
            capture = true
        @b[idx(x, y)] = 0
        @src[idx(x, y)] = nil
        @b[idx(nx, ny)] = t
        @src[idx(nx, ny)] = nil
        for c in *encerclements(@b, idx(nx, ny), t)
          @src[c] = "e"
          capture = true
        x, y = nx, ny
      -- §4.3 : le coup du trait retire ses propres marques ; §3 : une piece
      -- marquee par encerclement dont les encercleurs ont disparu est liberee.
      code_marque = t + 2
      for i = 1, 64
        if @b[i] == code_marque
          if @src[i] == "j"
            @b[i] = 0
          elseif encercle_dans(@b, i, opp)
            @b[i] = 0
          else
            @b[i] = t
          @src[i] = nil
      @demi_sans_capture = capture and 0 or (@demi_sans_capture + 1)
      @trait = opp
      @recalculer_hachage!

    annuler: =>
      s = table.remove @pile
      error "annuler! sans coup" if not s
      @b = s.b
      @src = s.src
      @trait = s.trait
      @phase = s.phase
      @pp = s.pp
      @h1 = s.h1
      @h2 = s.h2
      @demi_sans_capture = s.demi
      @raison = s.raison

    fin: =>
      @raison = nil
      return nil if @phase ~= 2
      t = @trait
      opp = 3 - t
      nt, no = 0, 0
      for i = 1, 64
        v = @b[i]
        if v == t
          nt += 1
        elseif v == opp
          no += 1
      if nt <= 1 or no <= 1
        @raison = "une seule piece"
        return @_resultat nt, no
      if #@coups! == 0
        @raison = "aucun coup"
        return @_resultat nt, no
      if @demi_sans_capture >= @nul_apres
        @raison = "nul"
        return 0
      nil

    _resultat: (nt, no) =>
      if nt > no
        MAT
      elseif nt < no
        -MAT
      else
        0

    vainqueur: =>
      f = @fin!
      return nil if f == nil
      if f == 0
        "nul"
      elseif f > 0
        @trait
      else
        3 - @trait

    raison_fin: =>
      @fin!
      @raison

    evaluer: =>
      t = @trait
      opp = 3 - t
      if @phase == 1
        s = 0
        for i = 1, 64
          v = @b[i]
          if v == t
            s += 10 + bonus_centre i
          elseif v == opp
            s -= 10 + bonus_centre i
        return s
      nt, no = 0, 0
      for i = 1, 64
        v = @b[i]
        if v == t
          nt += 1
        elseif v == opp
          no += 1
      s = (nt - no) * 100
      s + 3 * (@mobilite(t) - @mobilite(opp))

    mobilite: (couleur) =>
      n = 0
      for i = 1, 64
        if @b[i] == couleur
          x, y = XI[i], YI[i]
          for d in *DIRS
            nx, ny = x + d[1], y + d[2]
            if dans(nx, ny)
              v = @b[idx(nx, ny)]
              if v == 0 or v == couleur + 2
                n += 1
              elseif v == couleur or v == 3 - couleur
                lx, ly = nx + d[1], ny + d[2]
                if dans(lx, ly)
                  lv = @b[idx(lx, ly)]
                  n += 1 if lv == 0 or lv == couleur + 2
      n

    ordre: (coup) =>
      if coup.type == "placement"
        return bonus_centre idx(coup.x, coup.y)
      n = 100 * #coup.prises
      last = coup.chemin[#coup.chemin]
      n + bonus_centre idx(last[1], last[2])

    vers_clics: (coup) =>
      if coup.type == "placement"
        return {{coup.x, coup.y}}
      r = {{coup.depart[1], coup.depart[2]}}
      for s in *coup.chemin
        r[#r + 1] = {s[1], s[2]}
      r

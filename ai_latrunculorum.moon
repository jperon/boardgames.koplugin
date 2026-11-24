-- ai_latrunculorum.moon
-- Adaptateur Latrunculorum (Ludus Latrunculorum) pour le moteur commun
-- bg_search.moon.
--
-- Source d'autorite : la decision de l'utilisateur (regle reelle du jeu), plus
-- docs/regles/latrunculorum-reference.md pour ce qui n'est pas touche (phase de
-- pose, retrait differe, fin de partie). Le fichier Latrunculorum.md du plugin
-- (section « Saltationes et Capturae ») NE DECRIT PAS le jeu et n'est pas
-- suivi pour les deplacements et les captures.
--
-- Representation : b[64], index (y - 1) * 8 + x. codes : 0 vide, 1 blanc
-- actif, 2 noir actif, 3 blanc marque, 4 noir marque. `@src[i]` porte l'AGE de
-- la marque : "e" = marque FRAICHE,posee par le dernier coup de l'adversaire,
-- pas encore retirable ; "m" = marque MURE, que son proprietaire peut retirer
-- a son prochain tour ; "j" = heritage ancien (saut d'avant), toujours
-- mature et toujours valide. Une marque "j" n'est jamais LIBEREE (§5 ne s'y
-- applique pas, la regle du saut n'existe plus).
--
-- AGE DES MARQUES (retrait au tour SUIVANT du proprietaire, decision de
-- l'utilisateur) : la capture de Blanc marque le noir, mais le noir n'enleve
-- sa piece qu'a SON tour suivant. Il dispose donc d'un tour entier pour
-- reagir (annulation par contre-sandwich, §5). Concretement, avant les
-- captures d'un coup de jeu, toute marque ADVERSE encore fraiche ("e") passe
-- a "m" ; les marques creees par ce meme coup restent "e". Une marque fraiche
-- est immobile, n'encercle pas et ne se saute pas comme les autres, mais elle
-- n'est ni retirable ni proposee dans `coups!`. La marque devenue mure est
-- enlevee a la fin du coup de l'adversaire, c'est-a-dire des le debut du tour
-- de son proprietaire et avant le coup de celui-ci. Le drapeau `retire` et la
-- regle « une seule piece retiree par tour » sont inchanges.
--
-- Regles implantees :
--   * §1 Phases : pose a tour de role, Blancs d'abord, 20 pieces chacun ;
--     aucune capture en phase 1 ; la phase 2 demarre quand les 40 pieces sont
--     posees, aux Blancs.
--   * §2 Regulae Motionum (REECRITE) : une piece se deplace en ligne droite
--     orthogonale d'UNE SEULE case vers une case VIDE. Exception unique, le
--     SAUT : sauter par-dessus UNE SEULE piece de la MEME COULEUR active,
--     orthogonale, vers la case libre de l'autre cote ; ce saut ne capture
--     JAMAIS, il est unique (un coup = un pas simple OU un saut simple, pas
--     d'enchainement), on ne saute jamais un adversaire, ni deux pieces a la
--     suite, ni une piece marquee. Aucune capture forcee.
--   * §3 Regulae Capturae : capture par SANDWICH uniquement. Apres le coup de
--     A, toute piece adverse ACTIVE prise entre deux pieces actives de A, sur
--     un meme axe, est capturee ; en COIN, deux pieces de A sur les deux
--     cases voisines suffisent. La capture n'est declenchee que par le coup de
--     A : une piece qui se deplace entre deux ennemis n'est pas capturee.
--   * §4 Figurinae Captae Immobiles / Remotio : les pieces capturees sont
--     MARQUEES (immobiles, elles ne capturent pas, n'encerclent pas et ne
--     peuvent pas etre sautees) et retirees plus tard au debut du tour de leur
--     PROPRIETAIRE (B), une par tour, AVANT son coup. Une marque fraiche ("e")
--     n'est donc pas retirable ; seule une marque mature ("m") l'est, et elle
--     le devient au coup de l'adversaire qui suit la prise, retrait applique
--     des la fin de ce coup (voir « AGE DES MARQUES » plus haut).
--   * §4bis Captures simultanees : si A capture plusieurs pieces de B d'un
--     meme coup, UNE SEULE est retiree au retrait suivant, AU CHOIX de B, le
--     proprietaire des pieces marquees (donc celui dont les pieces ont ete
--     encerclees) ; les autres restent marquees et partiront aux retraits
--     suivants. Modelisation : quand B a au moins deux pieces marquees encore
--     valides, `coups!` ne propose QUE des coups {type:"retrait", x, y}, un
--     par piece eligible ; jouer un tel coup retire la piece et NE change pas
--     le trait (c'est la suite du tour de B). S'il n'y a qu'une seule marque
--     valide, le retrait est automatique au debut du tour suivant de B, avant
--     son coup (applique a la fin du coup de l'adversaire). LE DRAPEAU `retire`
--     garantit UNE SEULE piece retiree par tour : apres un retrait explicite,
--     B joue son coup normalement et les marques restantes attendent le tour
--     suivant de B.
--   * §5 Liberatio : une piece de B encore marquee dont l'encerclement n'est
--     plus reellement forme (l'un des deux encercleurs de A a lui-meme ete
--     capture par d'autres pieces de B) redevient active.
--   * §6 Finis Ludi : fin quand l'un des deux camps a <= 1 piece ACTIVE, ou
--     quand le joueur au trait n'a aucun coup legal ; gagnant = le plus de
--     pieces, ACTIVES ET MARQUEES encore sur le plateau (egalite = nul) ; nul
--     apres `nul_apres` demi-coups sans capture (parametre, defaut 60).
--   * §7 Interface : coup {type:"placement", x, y}, {type:"tour", depart,
--     chemin, saute} ou {type:"retrait", x, y} ; `pieces_a_retirer`,
--     `vainqueur`, `raison_fin`, `vers_clics`.
--
-- Le format de sauvegarde texte (`LATRUN 1 …`) est inchange : une sauvegarde
-- ecrite par une version anterieure reste lisible (les marques "j" sont
-- conservees telles quelles).
import bxor from require "bit"
import abs, floor from math
import concat from table
unpack or= table.unpack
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

-- §3 : la piece en pos (couleur `cap` adverse) est-elle encercelee par deux
-- pieces ACTIVES de couleur cap, sur deux cotes opposes (ou deux voisines du
-- coin) ? Les pieces marquees n'encerclent pas (`== cap` exact).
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

-- Serialisation texte (exporter!/importer) : src encode sur 64 caracteres
-- ("-" vide, "j" heritage ancien, "e" marque fraiche, "m" marque mature).
src_chars = (src) ->
  concat [(src[i] or "-") for i = 1, 64]

parse_src = (s) ->
  res = {}
  for i = 1, #s
    c = s\sub i, i
    res[i] = c if c == "j" or c == "e" or c == "m"
  res

-- Un instantane de pile (`_instantane`) : b (64), trait, phase, pp,
-- demi, h1, h2, src, raison (raison en dernier car elle peut contenir des
-- espaces).
parse_snapshot = (ligne) ->
  mots = [m for m in ligne\gmatch "%S+"]
  return nil unless mots[1] == "s"
  b = [tonumber(mots[i + 1]) for i = 1, 64]
  j = 66
  -- champ `retire` insere avant `raison` ; une sauvegarde anterieure, qui ne
  -- l'a pas, se lit comme `retire` faux (mots[j + 8] vaut la raison).
  r = tonumber mots[j + 8] or 0
  r = 0 unless r == 1
  o = {
    b: b
    trait: tonumber mots[j]
    phase: tonumber mots[j + 1]
    pp: {tonumber(mots[j + 2]), tonumber(mots[j + 3])}
    demi: tonumber mots[j + 4]
    h1: tonumber mots[j + 5]
    h2: tonumber mots[j + 6]
    src: parse_src mots[j + 7]
    retire: r == 1
  }
  raison = concat [mots[k] for k = j + 9, #mots], " "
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
      retire: false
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
      elseif cle == "retire"
        o.retire = (tonumber ligne\match "(%d+)") == 1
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
    -- Recalcul COMPLET, from scratch. Reference conservee pour les tests
    -- d'equivalentite du hachage incremental (voir hachage_complet).
    calcul_hachage: =>
      h1, h2 = 0, 0
      for i = 1, 64
        v = @b[i]
        if v ~= 0
          h1 = bxor h1, ZB[i][v][1]
          h2 = bxor h2, ZB[i][v][2]
          -- Une marque MATURE ("m" ou "j") se retire a son prochain tour, une
          -- marque FRAICHE ("e") non : meme plateau, regle de retrait differente.
          -- Sans cette cle, les deux positions hacheraient pareil et la
          -- recherche croirait a une repetition. 5e valeur de ZB[i], libre.
          a = @src[i]
          if (v == 3 or v == 4) and (a == "m" or a == "j")
            h1 = bxor h1, ZB[i][5][1]
            h2 = bxor h2, ZB[i][5][2]
      if @trait == 2
        h1 = bxor h1, ZS[2][1][1]
        h2 = bxor h2, ZS[2][1][2]
      h1, h2

    recalculer_hachage: =>
      @h1, @h2 = @calcul_hachage!

    -- Hachage recalcule a partir de zero, SANS modifier l'etat : oppose au
    -- hachage incremental pendant la recherche (hachage!) dans les tests.
    hachage_complet: => @calcul_hachage!

    hachage: => @h1, @h2

    -- Hachage INCREMENTAL : on retire la cle de l'ancienne valeur d'une case,
    -- on ecrit, puis on ajoute la cle de la nouvelle. Les trois helpers ci-
    -- dessous sont les SEULS endroits ou une case change pendant une partie ;
    -- tous les appelants (liberer, jouer) passent par la. Le trait n'a qu'une
    -- cle (ZS[2][1], present quand les Noirs jouent) : un simple XOR suffit a
    -- le basculer. `calcul_hachage` reste la reference from scratch.
    _xor_cle: (i, v, a) =>
      return if v == 0
      h1 = bxor @h1, ZB[i][v][1]
      h2 = bxor @h2, ZB[i][v][2]
      if (v == 3 or v == 4) and (a == "m" or a == "j")
        h1 = bxor h1, ZB[i][5][1]
        h2 = bxor h2, ZB[i][5][2]
      @h1, @h2 = h1, h2

    _placer: (i, v, a) =>
      @_xor_cle i, @b[i], @src[i]
      @b[i] = v
      @src[i] = a
      @_xor_cle i, @b[i], @src[i]

    _changer_trait: (n) =>
      h1, h2 = @h1, @h2
      if @trait == 2
        h1 = bxor h1, ZS[2][1][1]
        h2 = bxor h2, ZS[2][1][2]
      if n == 2
        h1 = bxor h1, ZS[2][1][1]
        h2 = bxor h2, ZS[2][1][2]
      @h1, @h2 = h1, h2
      @trait = n

    -- Sauvegarde texte de l'etat complet (voir `.importer`).
    exporter: =>
      lignes = {
        "LATRUN 1"
        "trait #{@trait}"
        "phase #{@phase}"
        "pp #{@pp[1]} #{@pp[2]}"
        "demi #{@demi_sans_capture}"
        "nul_apres #{@nul_apres}"
        "retire #{@retire and 1 or 0}"
        "raison #{@raison or '-'}"
        "b #{concat @b, ' '}"
        "src #{src_chars @src}"
        "pile #{#@pile}"
      }
      for s in *@pile
        lignes[#lignes + 1] = "s #{concat s.b, ' '} #{s.trait} #{s.phase} #{s.pp[1]} #{s.pp[2]} #{s.demi} #{s.h1} #{s.h2} #{src_chars s.src} #{s.retire and 1 or 0} #{s.raison or '-'}"
      concat lignes, "\n"

    -- §5 : un marquage d'encerclement dont l'encerclement n'est plus reel est
    -- annule : la piece redevient active. Appele apres chaque coup (le coup
    -- adverse peut avoir capture l'un des deux encercleurs) et avant tout
    -- choix de retrait. Les marques "j" (heritage) ne sont jamais liberees.
    liberer: =>
      n = 0
      for i = 1, 64
        v = @b[i]
        continue unless v == 3 or v == 4
        continue if @src[i] == "j"
        couleur = v - 2
        if not encercle_dans(@b, i, 3 - couleur)
          @_placer i, couleur, nil
          n += 1
      n

    -- §4.4 / §4bis : cases des pieces de CE joueur capturees par l'adversaire
    -- et RETIRABLES a ce tour, c'est-a-dire les marques MURES ("m") encore
    -- reellement encerclees. Une marque fraiche ("e", creee par le dernier
    -- coup de l'adversaire) n'est PAS retirable : son proprietaire doit encore
    -- jouer un tour avant de l'enlever (il peut au passage annuler la capture).
    -- Liste ordonnee par position pour rester deterministe.
    marques_valides: =>
      code = @trait + 2
      opp = 3 - @trait
      res = {}
      for i = 1, 64
        continue unless @b[i] == code
        s = @src[i]
        -- Une marque "j" vient d'une sauvegarde anterieure (marquage par saut).
        -- L'encerclement qui la justifiait n'existe plus dans les regles
        -- actuelles : exiger `encercle_dans` la rendait a jamais invalide, donc
        -- ni retiree ni liberee — la piece restait immobile et morte pour toute
        -- la partie, et l'interface affichait « Retirez vos pieces capturees. »
        -- en vain. Une telle marque est donc TOUJOURS valide : elle est retiree
        -- normalement, au tour de son proprietaire. Elle est aussi toujours
        -- mature (jamais fraiche).
        continue if s == "e"
        if s == "j" or encercle_dans(@b, i, opp)
          res[#res + 1] = i
      res

    -- Cases a retirer au debut du tour du joueur au trait (§4).
    pieces_a_retirer: =>
      res = {}
      for i in *@marques_valides!
        res[#res + 1] = {XI[i], YI[i]}
      res

    -- §1 : en phase 1, toute case vide est une pose possible.
    -- §4bis : au tour du joueur, s'il a >= 2 marques valides ET qu'il n'a pas
    -- deja retire une piece pendant ce tour, il doit d'abord en retirer une
    -- (un coup par marque eligible) ; sinon ses coups de jeu sont les
    -- deplacements simples et les sauts simples.
    -- Existe-t-il au moins un coup legal ? Meme logique que `coups`, mais SANS
    -- construire les coups : `fin` n'a besoin que du resultat vrai/faux et
    -- allouait a chaque noeud des dizaines de tables jetees aussitot.
    coups_existe: =>
      if @phase == 1
        for i = 1, 64
          return true if @b[i] == 0
        return false
      t = @trait
      code = t + 2
      opp = 3 - t
      nm = 0
      for i = 1, 64
        continue unless @b[i] == code
        s = @src[i]
        continue if s == "e"
        if s == "j" or encercle_dans(@b, i, opp)
          nm += 1
          return true if nm >= 2 and not @retire
      return true if nm >= 2 and not @retire
      for i = 1, 64
        continue unless @b[i] == t
        x, y = XI[i], YI[i]
        for d in *DIRS
          nx, ny = x + d[1], y + d[2]
          continue unless dans nx, ny
          j = idx nx, ny
          return true if @b[j] == 0
          if @b[j] == t
            lx, ly = nx + d[1], ny + d[2]
            return true if dans(lx, ly) and @b[idx(lx, ly)] == 0
      false

    coups: =>
      out = {}
      if @phase == 1
        for y = 1, 8
          for x = 1, 8
            if @b[idx(x, y)] == 0
              out[#out + 1] = {type: "placement", x: x, y: y}
        return out
      t = @trait
      marques = @marques_valides!
      if #marques >= 2 and not @retire
        for i in *marques
          out[#out + 1] = {type: "retrait", x: XI[i], y: YI[i]}
        return out
      -- Generation directe : les anciennes fonctions auxiliaires allouaient
      -- une liste intermediaire par piece (et par type de coup), a chaque noeud.
      -- Ordre strictement identique : pour chaque piece, les 4 simples puis
      -- les 4 sauts, dans l'ordre de DIRS.
      for i = 1, 64
        continue unless @b[i] == t
        x, y = XI[i], YI[i]
        depart = {x, y}
        for d in *DIRS
          nx, ny = x + d[1], y + d[2]
          if dans(nx, ny)
            dest = idx nx, ny
            if @b[dest] == 0
              out[#out + 1] = {
                type: "tour"
                depart: {depart[1], depart[2]}
                chemin: {{XI[dest], YI[dest]}}
              }
        for d in *DIRS
          nx, ny = x + d[1], y + d[2]
          if dans(nx, ny) and @b[idx(nx, ny)] == t
            lx, ly = nx + d[1], ny + d[2]
            if dans(lx, ly)
              dest = idx lx, ly
              if @b[dest] == 0
                saute = idx nx, ny
                out[#out + 1] = {
                  type: "tour"
                  depart: {depart[1], depart[2]}
                  chemin: {{XI[dest], YI[dest]}}
                  saute: {XI[saute], YI[saute]}
                }
      out

    -- Coups qui creent au moins une nouvelle marque (sandwich) : ils font
    -- vibrer la position, la recherche doit les prolonger au-dela de la
    -- profondeur nominale. Les retraits y figurent aussi (ils changent le
    -- materiel).
    coups_tactiques: =>
      res = {}
      return res if @phase == 1
      for c in *@coups!
        if c.type == "retrait"
          res[#res + 1] = c
          continue
        i = idx(c.depart[1], c.depart[2])
        d = idx(c.chemin[#c.chemin][1], c.chemin[#c.chemin][2])
        -- Deplacement temporaire en place, comme dans `valeur` : une copie
        -- complete des 64 cases pour CHAQUE coup coutait beaucoup plus cher
        -- que le test lui-meme. Les deux cases sont restorees avant de rendre
        -- la main (y compris en cas d'erreur d'encerclement).
        vi, vd = @b[i], @b[d]
        @b[i] = 0
        @b[d] = @trait
        marques = false
        x, y = XI[d], YI[d]
        opp = 3 - @trait
        for e in *DIRS
          nx, ny = x + e[1], y + e[2]
          continue unless dans(nx, ny)
          -- Seules les pieces ADVERSES ACTIVES peuvent etre capturees par le
          -- coup : sans ce test, une case vide ou une piece amie entre deux
          -- pieces de @trait comptait « marquee », presque tout coup devenait
          -- tactique et la quiescence (QMAX=6) explosait.
          v = idx(nx, ny)
          marques = true if @b[v] == opp and encercle_dans(@b, v, @trait)
        @b[i], @b[d] = vi, vd
        -- Pas de test sur la case d'arrivee d : elle vient d'etre occupee par
        -- @trait, `encercle_dans(@b, d, @trait)` y chercherait deux pieces de
        -- @trait, ce qui n'est pas une capture (§3 : la capture n'est declenchee
        -- que pour une piece ADVERSE ; une piece qui arrive entre deux
        -- ennemis n'est pas capturee).
        res[#res + 1] = c if marques
      res

    _instantane: =>
      src2 = {}
      for i, v in pairs @src
        src2[i] = v
      {
        b: {unpack @b}
        src: src2
        trait: @trait
        phase: @phase
        pp: {@pp[1], @pp[2]}
        h1: @h1
        h2: @h2
        demi: @demi_sans_capture
        retire: @retire
        raison: @raison
      }

    jouer: (coup) =>
      @pile[#@pile + 1] = @_instantane!
      if @phase == 1
        i = idx(coup.x, coup.y)
        error "pose occupee" if @b[i] ~= 0
        @_placer i, @trait, nil
        @pp[@trait] += 1
        if @pp[1] == 20 and @pp[2] == 20
          @phase = 2
          @_changer_trait 1
        else
          @_changer_trait 3 - @trait
        return
      -- §5 : le coup adverse vient peut-etre de briser un encerclement.
      @liberer!
      if coup.type == "retrait"
        -- §4bis : une seule piece, choix du joueur au trait ; le tour continue.
        i = idx(coup.x, coup.y)
        if @b[i] ~= @trait + 2
          error "retrait impossible en #{coup.x},#{coup.y}"
        @_placer i, 0, nil
        @retire = true
        return
      t = @trait
      opp = 3 - t
      -- AGE : les marques ADVERSES encore fraiches deviennent MURES. Elles ne
      -- le sont donc qu'a partir du prochain tour de leur proprietaire, qui
      -- dispose entre-temps d'un tour entier pour reagir (contre-sandwich).
      -- Les marques creees par ce coup (plus bas) restent fraiches.
      for i = 1, 64
        if @b[i] == opp + 2 and @src[i] == "e"
          @_placer i, @b[i], "m"
      capture = false
      i = idx(coup.depart[1], coup.depart[2])
      d = idx(coup.chemin[#coup.chemin][1], coup.chemin[#coup.chemin][2])
      if @b[i] ~= t
        error "depart #{coup.depart[1]},#{coup.depart[2]} invalide"
      -- un coup = un pas simple OU un saut simple (jamais les deux enchaines)
      if d == i
        error "coup nul"
      x, y = XI[i], YI[i]
      nx, ny = XI[d], YI[d]
      pas = abs(nx - x) + abs(ny - y)
      if pas == 1
        error "case d'arrivee occupee" unless @b[d] == 0
      elseif pas == 2
        mi = idx((x + nx) / 2, (y + ny) / 2)
        error "saut par-dessus #{@b[mi]} illegal" unless @b[mi] == t
        error "case d'arrivee occupee" unless @b[d] == 0
      else
        error "deplacement de #{pas} cases illegal"
      @_placer i, 0, nil
      @_placer d, t, nil
      -- §3 : captures par sandwich autour de la case d'arrivee. Meme liste de
      -- cases que `encerclements` (la case d'arrivee et ses 4 voisines), mais
      -- ecrite via `_placer` pour tenir le hachage a jour sans le recalculer.
      cands = {d}
      for e in *DIRS
        nx, ny = XI[d] + e[1], YI[d] + e[2]
        cands[#cands + 1] = idx(nx, ny) if dans(nx, ny)
      for c in *cands
        if @b[c] == opp and encercle_dans(@b, c, t)
          @_placer c, opp + 2, "e"
          capture = true
      @liberer!
      -- §4.3 : le retrait automatique a lieu au DEBUT du tour du proprietaire,
      -- AVANT son coup. On change donc le trait AVANT de chercher la marque a
      -- retirer : c'est le NOUVEAU joueur au trait qui enleve sa piece, ici a
      -- la fin du coup de l'adversaire. `retire` retombe a faux a ce meme
      -- changement de trait, puis est leve si le retrait a eu lieu (une seule
      -- piece retiree par tour). Avec deux marques ou plus, coups! ne propose
      -- que des coups `retrait` et rien n'est retire ici.
      @_changer_trait opp
      @retire = false
      marques = @marques_valides!
      if #marques == 1
        c = marques[1]
        @_placer c, 0, nil
        capture = true
        @retire = true
      @demi_sans_capture = capture and 0 or (@demi_sans_capture + 1)
      -- Le hachage a ete mis a jour a chaque case modifiee, y compris le
      -- retrait automatique ci-dessus et le vieillissement des marques.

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
      @retire = s.retire or false
      @raison = s.raison

    fin: =>
      @raison = nil
      return nil if @phase ~= 2
      t = @trait
      opp = 3 - t
      -- Deux comptes distincts (§6) : `nt`/`no` ne retiennent que les pieces
      -- ACTIVES, pour la condition « une seule piece ou moins » ; `ct`/`co`
      -- ajoutent les pieces MARQUEES encore sur le plateau (codes t+2/opp+2),
      -- car elles comptent pour leur camp dans le RESULTAT.
      nt, no = 0, 0
      ct, co = 0, 0
      for i = 1, 64
        v = @b[i]
        if v == t
          nt += 1
          ct += 1
        elseif v == opp
          no += 1
          co += 1
        elseif v == t + 2
          ct += 1
        elseif v == opp + 2
          co += 1
      if nt <= 1 or no <= 1
        @raison = "une seule piece"
        return @_resultat ct, co
      if not @coups_existe!
        @raison = "aucun coup"
        return @_resultat ct, co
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
      -- materiel : une piece de plus vaut 100. Une piece MARQUEE encore sur
      -- le plateau compte AUSSI 100 pour son camp dans le resultat (§6) ; la
      -- vieille pondération 30/130 laissait une position finale gagnee (apres
      -- decompte des marquees) evaluee comme perdue. On garde le leger bonus
      -- de 30 quand la marque est encore reellement encerclée, mais jamais au
      -- detriment de la valeur pleine de la piece.
      s = 0
      for i = 1, 64
        v = @b[i]
        if v == t
          s += 100
        elseif v == opp
          s -= 100
        elseif v == t + 2
          s += encercle_dans(@b, i, opp) and 130 or 100
        elseif v == opp + 2
          s -= encercle_dans(@b, i, t) and 130 or 100
      -- un peu de mobilite (simples + sauts)
      s + 3 * (@mobilite(t) - @mobilite(opp))

    -- Nombre de deplacements elementaires (pas simples + sauts simples) du
    -- joueur `couleur`. Les anciennes fonctions auxiliaires allouaient deux
    -- listes par case pour etre aussitot comptees : on compte en place, sans
    -- aucune allocation.
    mobilite: (couleur) =>
      n = 0
      w = @b
      for i = 1, 64
        continue unless w[i] == couleur
        x, y = XI[i], YI[i]
        for d in *DIRS
          nx, ny = x + d[1], y + d[2]
          continue unless dans nx, ny
          j = idx nx, ny
          if w[j] == 0
            n += 1
          elseif w[j] == couleur
            lx, ly = nx + d[1], ny + d[2]
            n += 1 if dans(lx, ly) and w[idx(lx, ly)] == 0
      n

    -- Valeurs de tri des coups pour bg_search : un coup de tour qui cree un
    -- SANDWICH (encerclement) passe EN PREMIER. `coup.prises` n'existe pas : le
    -- saut ne capture jamais et ne doit pas recevoir de bonus. On teste les 4
    -- voisins de la case d'arrivee directement sur @b, en deplacant la piece
    -- puis en restaurant les DEUX cases, sans copier le plateau.
    valeur: (coup) =>
      if coup.type == "placement"
        return bonus_centre idx(coup.x, coup.y)
      if coup.type == "retrait"
        return 50 + bonus_centre idx(coup.x, coup.y)
      i = idx(coup.depart[1], coup.depart[2])
      d = idx(coup.chemin[#coup.chemin][1], coup.chemin[#coup.chemin][2])
      t = @trait
      opp = 3 - t
      vi, vd = @b[i], @b[d]
      -- deplacement temporaire, sans copie ni changement de hachage
      @b[i] = 0
      @b[d] = t
      n = 0
      x, y = XI[d], YI[d]
      for e in *DIRS
        nx, ny = x + e[1], y + e[2]
        continue unless dans(nx, ny)
        v = idx(nx, ny)
        n += 1 if @b[v] == opp and encercle_dans(@b, v, t)
      @b[i], @b[d] = vi, vd
      100 * n + bonus_centre d

    ordre: (coup) =>
      @valeur coup

    vers_clics: (coup) =>
      if coup.type == "placement" or coup.type == "retrait"
        return {{coup.x, coup.y}}
      r = {{coup.depart[1], coup.depart[2]}}
      for s in *coup.chemin
        r[#r + 1] = {s[1], s[2]}
      r

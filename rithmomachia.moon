-- module koplugin.Rithmomachia
-- Moteur de jeu pour la Rithmomachia avec classes de pièces

import abs, floor, log, max, min from math
import insert, remove from table

split = (str, div) ->
  return {} unless str
  [p for p in (str .. div)\gmatch "(.-)" .. div]

BLANC, NOIR = "blanc", "noir"

-- Composants des pyramides (étages de bas en haut)
-- Format avec couleur pour parse_piece
PYRAMIDE_NOIRE_COMPOSANTS = {"NR1", "NR4", "NT9", "NT16", "NC25", "NC36"}  -- Somme: 91
PYRAMIDE_BLANCHE_COMPOSANTS = {"BR16", "BT25", "BT36", "BC49", "BC64"}  -- Somme: 190

-- Configuration de la disposition initiale (modifiable pour les variantes)
-- Format compact: "XFV" où X=couleur (B/N), F=forme (C/T/R/P), V=valeur
-- B=Blanc, N=Noir, C=Carré, T=Triangle, R=Rond (rond), P=Pyramide
-- "" = case vide
-- Basé sur le CSV rithmomachia.csv
row = =>
  l = [ c\match"^%s*(%S*)%s*%s?" for c in @gmatch"([^,]*),?" ]
  remove l
  l
csv = => [ row l for l in @gmatch "([^\n]+)" ]
read = => if @
  r = @read"*a"
  @close! and r
path = debug.getinfo(1, "S").source\match"^@?(.*)/"
DISPOSITION_INITIALE = csv read io.open "#{path}/rithmomachia.csv"

formes = {"carre", "triangle", "rond", "pyramide"}

-- Conversion entre coordonnées plateau (1-8, 1-16) et notation échecs (A-H, 1-16)
-- A1 est en bas à gauche pour les Noirs (x=1, y=1)
-- H16 est en haut à droite pour les Noirs (x=8, y=16)
pos_to_notation = (x, y) ->
  col = string.char(64 + x)  -- A-H
  "#{col}#{17-y}"

notation_to_pos = (notation) ->
  col_char = notation\sub(1, 1)
  row_str = notation\sub(2)
  x = string.byte(col_char) - 64
  y = 17 - tonumber(row_str)
  {x, y}

piece_notation = (piece) ->
  return "?" unless piece
  forme_abbr = {
    "carre": "C"
    "triangle": "T"
    "rond": "R"
    "pyramide": "P"
  }
  abbr = piece.forme and forme_abbr[piece.forme] or "?"
  "#{abbr}#{piece\get_valeur!}"

diff = (a, v) ->
  assert a and v, "diff: a et v doivent être définis: #{a}, #{v}"
  abs(a[1] - v[1]), abs(a[2] - v[2])

get_forme_code = =>
  return f\sub(1, 1)\upper! for f in *formes when f == @
  error "Forme inconnue: #{@}"

parse_piece = (code) ->
  return nil if not code or code == "" or code == "."
  code = code\upper!

  if code\find "|"
    couleur = code\find"B" and BLANC or NOIR
    return "pyramide", couleur, nil, code

  valeur = code\match "%d+"
  couleur = code\find"B" and BLANC or NOIR

  for f in *formes
    if code\find f\sub(1, 1)\upper!
      return f, couleur, valeur, code

  error "Pièce inconnue: #{code}"


-- Classe de base pour toutes les pièces
class Piece
  new: (@valeur, @couleur, x, y, @jeu) =>
    @forme = @@_forme
    -- Initialiser comme array pour cohérence
    @[1], @[2] = x, y

  -- Méthodes à surcharger dans les sous-classes
  _mouvements_reguliers: {}
  _mouvements_irreguliers: {}

  -- Méthode commune pour obtenir tous les coups possibles
  coups_possibles: =>
    if @jeu.mode_libre
      coups = {}
      for y = 1, @jeu.rows
        for x = 1, @jeu.cols
          insert coups, {x, y} unless @jeu\get_piece {x, y}
      return coups

    coups = {}
    for coup in *@mouvements_reguliers!
      insert coups, coup if @case_valide(coup[1], coup[2]) and not @jeu\get_piece(coup)
    for coup in *@mouvements_irreguliers!
      insert coups, coup if @case_valide(coup[1], coup[2]) and not @jeu\get_piece(coup)
    coups

  -- Mouvements réguliers accessibles (y compris les pièces)
  coups_possibles_reguliers: =>
    coups = {}
    for coup in *@mouvements_reguliers!
      insert coups, coup if @case_valide(coup[1], coup[2])
    coups

  case_valide: (x, y) => x >= 1 and x <= @jeu.cols and y >= 1 and y <= @jeu.rows

  get_code: =>
    couleur_code = @couleur == BLANC and "B" or "N"
    forme_code = get_forme_code @forme
    "#{couleur_code}#{forme_code}#{@valeur}"

  get_valeur: => @valeur

  to_s: =>
    couleur_str = @couleur == BLANC and "Blanc" or "Noir"
    notation = piece_notation @
    pos_notation = pos_to_notation @[1], @[2]
    "#{notation}(#{pos_notation})"

  chemin_libre: (depart, arrivee) =>
    return true if not depart[1]
    dx = depart[1] > arrivee[1] and -1 or (depart[1] < arrivee[1] and 1 or 0)
    dy = depart[2] > arrivee[2] and -1 or (depart[2] < arrivee[2] and 1 or 0)
    x, y = depart[1] + dx, depart[2] + dy
    while x != arrivee[1] or y != arrivee[2]
      return false if @jeu\get_piece({x, y})
      x, y = x + dx, y + dy
    true

  mouvements_reguliers: =>
    coups = {}
    {x, y} = @
    for {dx, dy} in *@_mouvements_reguliers
      dest = {x + dx, y + dy}
      insert coups, dest if @chemin_libre({x, y}, dest)
    coups

  mouvements_irreguliers: =>
    {x, y} = @
    [ {x + dx, y + dy} for {dx, dy} in *@_mouvements_irreguliers ]

  peut_atteindre: (dest) =>
    {x, y} = dest
    for coup in *@mouvements_reguliers!
      return "regulier" if coup[1] == x and coup[2] == y
    for coup in *@mouvements_irreguliers!
      return "irregulier" if coup[1] == x and coup[2] == y
    nil

  peut_theoriquement_atteindre: (dest) =>
    {_x, _y} = @
    {x, y} = dest

    -- Vérifier mouvements réguliers
    if @_mouvements_reguliers
      for {dx, dy} in *@_mouvements_reguliers
        nx, ny = _x + dx, _y + dy
        return "regulier" if nx == x and ny == y

    -- Vérifier mouvements irréguliers
    if @_mouvements_irreguliers
      for {dx, dy} in *@_mouvements_irreguliers
        nx, ny = _x + dx, _y + dy
        return "irregulier" if nx == x and ny == y

    nil


-- Rond : Diagonales uniquement, 1 case
class Rond extends Piece
  _forme: "rond"
  _mouvements_reguliers: {{-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
  _mouvements_irreguliers: {}


-- Triangle : Orthogonales 2 cases + sauts cavalier
class Triangle extends Piece
  _forme: "triangle"
  _mouvements_reguliers: {{0, -2}, {0, 2}, {-2, 0}, {2, 0}}
  _mouvements_irreguliers: {{-1, -2}, {1, -2}, {-2, -1}, {2, -1}, {-2, 1}, {2, 1}, {-1, 2}, {1, 2}}

-- Carré : Orthogonales 3 cases + sauts chameau
class Carre extends Piece
  _forme: "carre"
  _mouvements_reguliers: {{0, -3}, {0, 3}, {-3, 0}, {3, 0}}
  _mouvements_irreguliers: {{-1, -3}, {1, -3}, {-3, -1}, {3, -1}, {-3, 1}, {3, 1}, {-1, 3}, {1, 3}}


-- Pyramide : Combinaison de tous les mouvements
mouvements_ = (typ) ->
  fn = "mouvements_#{typ}"
  (plateau) =>
    coups_set = {}
    for etage in *@etages
      if etage
        etage[1], etage[2] = @[1], @[2]
        for coup in *etage[fn] etage, plateau
          coups_set["#{coup[1]},#{coup[2]}"] = coup
    [ coup for _, coup in pairs coups_set ]

class Pyramide extends Piece
  _forme: "pyramide"

  new: (@couleur, x, y, composants_codes, @jeu) =>
    @forme = @@_forme
    @[1], @[2] = x, y
    @etages = {}

    for code in *composants_codes
      if type(code) == "string" and code != ""
        forme, couleur, valeur = parse_piece code
        if forme
          etage = @jeu\creer_piece valeur, forme, couleur, x, y, nil
          insert @etages, etage if etage

  -- Retourne les étages actuels (pièces)
  get_etages: => @etages

  get_composants: =>
    codes = {}
    for etage in *@etages
      if etage
        couleur_code = etage.couleur == BLANC and "B" or "N"
        forme_code = get_forme_code etage.forme
        insert codes, "#{couleur_code}#{forme_code}#{etage\get_valeur!}"
    codes

  get_code: =>
    couleur_code = @couleur == BLANC and "B" or "N"
    composants_str = table.concat @get_composants!, "|"
    "#{couleur_code}P|#{composants_str}"

  get_valeur: =>
    total = 0
    for etage in *@etages
      if etage
        total += tonumber(etage\get_valeur!) or 0
    total

  retirer_etage: (index) =>
    if index < 1 or index > #@etages
      return nil
    etage = table.remove @etages, index
    etage

  mouvements_reguliers: mouvements_"reguliers"

  mouvements_irreguliers: mouvements_"irreguliers"

  peut_theoriquement_atteindre: (dest) =>
    for etage in *@etages
      if etage
        return true if etage\peut_theoriquement_atteindre dest


-- Fonction helper pour créer une pièce selon sa forme
-- Classe principale du jeu
class Rithmomachia
  -- Méthodes statiques pour la notation
  @pos_to_notation: (x, y) ->
    "#{string.char(64 + x)}#{17-y}"

  @notation_to_pos: (notation) ->
    col_char = notation\sub(1, 1)
    row_str = notation\sub(2)
    x = string.byte(col_char) - 64
    y = 17 - tonumber(row_str)
    {x, y}

  @piece_notation: (piece) ->
    return "?" unless piece
    forme_abbr = {
      "carre": "C"
      "triangle": "T"
      "rond": "R"
      "pyramide": "P"
    }
    abbr = piece.forme and forme_abbr[piece.forme] or "?"
    "#{abbr}#{piece\get_valeur!}"

  new: =>
    @initialiser!

  creer_piece: (valeur, forme, couleur, x, y, composants) =>
    switch forme
      when "rond"
        Rond valeur, couleur, x, y, @
      when "triangle"
        Triangle valeur, couleur, x, y, @
      when "carre"
        Carre valeur, couleur, x, y, @
      when "pyramide"
        -- Pour les pyramides, utiliser les composants
        if composants
          Pyramide couleur, x, y, composants, @
        else
          -- Fallback si pas de composants fournis
          Pyramide couleur, x, y, {valeur}, @
      else
        error "Forme de pièce inconnue: #{forme}"

  initialiser: =>
    -- Dimensions du plateau basées sur la disposition initiale
    @rows = #DISPOSITION_INITIALE
    @cols = #DISPOSITION_INITIALE[1]

    @plateau = {}
    for y = 1, @rows
      @plateau[y] = {}
      for x = 1, @cols
        @plateau[y][x] = nil

    @joueur_actuel = NOIR  -- Les Noirs commencent
    @historique = {}  -- Liste des états précédents
    @index_historique = 0  -- Index de l'état actuel dans l'historique (0 = état initial)
    @max_historique = 1000  -- Nombre maximum de coups à conserver
    @piece_selectionnee = nil
    @piece_en_reserve = false  -- Flag pour les réintroductions
    @etat = "selection"  -- selection, capture_avant, choix_depart, mouvement_regulier, capture_apres
    @victimes_selectionnees = {}  -- Victimes à enlever avant mouvement
    @cases_liberees = {}  -- Cases grisées après enlèvement
    @reserve = {[BLANC]: {}, [NOIR]: {}}
    @captures_temporaires = {}  -- Captures en attente de validation {pos, piece, etage_pris}
    @a_fait_capture_avant = false  -- Flag pour savoir si des captures avant ont été effectuées
    @mode_libre = false  -- Mode déplacement libre (sans vérification)

    @placer_pieces!

    -- Sauvegarder l'état initial dans l'historique
    insert @historique, @serialiser_etat!
    @index_historique = 1

  placer_pieces: =>
    -- Placer toutes les pièces selon DISPOSITION_INITIALE
    for y, ligne in ipairs DISPOSITION_INITIALE
      for x, code in ipairs ligne
        if code and code != ""
          forme, couleur, valeur = parse_piece code
          if forme
            -- Déterminer les composants pour les pyramides
            composants = nil
            if forme == "pyramide"
              -- Développer les pyramides courtes en pyramides complètes
              if not code\find "|"
                -- Code court (NP ou BP) : développer
                if couleur == NOIR
                  code = "NP|" .. table.concat(PYRAMIDE_NOIRE_COMPOSANTS, "|")
                else
                  code = "BP|" .. table.concat(PYRAMIDE_BLANCHE_COMPOSANTS, "|")
              -- Extraire les étages du code pyramide
              parties = [p for p in code\gmatch "[^|]+"]
              composants = [parties[i] for i = 2, #parties]
            @plateau[y][x] = @creer_piece valeur, forme, couleur, x, y, composants

  serialiser_etat: =>
    -- Créer une représentation sérialisable de l'état du jeu
    -- Format sparse: cases vides = "" (pas de ".")
    plateau_codes = {}
    for y = 1, @rows
      ligne = {}
      for x = 1, @cols
        piece = @plateau[y][x]
        if piece
          insert ligne, piece\get_code!
        else
          insert ligne, ""
      insert plateau_codes, table.concat(ligne, ",")

    reserve_blanc_codes = {}
    for piece in *@reserve[BLANC]
      insert reserve_blanc_codes, piece\get_code!

    reserve_noir_codes = {}
    for piece in *@reserve[NOIR]
      insert reserve_noir_codes, piece\get_code!

    {
      joueur_actuel: @joueur_actuel
      plateau_codes: plateau_codes
      reserve_blanc_codes: reserve_blanc_codes
      reserve_noir_codes: reserve_noir_codes
    }

  deserialiser_etat: (etat) =>
    -- Restaurer l'état du jeu à partir d'une représentation sérialisée
    @joueur_actuel = etat.joueur_actuel

    -- Restaurer le plateau
    @plateau = {}

    -- Reconstruire le plateau à partir des codes
    -- Les lignes de plateau sont de l'index 2 à #parties - 2
    num_lignes_plateau = #etat.plateau_codes
    @rows = num_lignes_plateau
    @cols = 0 -- Sera mis à jour avec la largeur max trouvée

    for y = 1, num_lignes_plateau
      @plateau[y] = {}
      ligne_str = etat.plateau_codes[y]
      if ligne_str
        x = 1
        -- Utiliser split pour gérer correctement les champs vides
        codes = split(ligne_str, ",")
        @cols = max(@cols, #codes)

        for code in *codes
          if code and code != ""
            forme, couleur, valeur = parse_piece code
            if forme
              composants = nil
              if forme == "pyramide"
                parties = [p for p in code\gmatch "[^|]+"]
                composants = [parties[i] for i = 2, #parties]
              @plateau[y][x] = @creer_piece valeur, forme, couleur, x, y, composants
          x += 1

    -- Restaurer les réserves
    @reserve = {[BLANC]: {}, [NOIR]: {}}

    for code in *etat.reserve_blanc_codes
      if code and code != ""
        forme, couleur, valeur = parse_piece code
        if forme
          composants = nil
          if forme == "pyramide"
            parties = [p for p in code\gmatch "[^|]+"]
            composants = [parties[i] for i = 2, #parties]
          piece = @creer_piece valeur, forme, couleur, 0, 0, composants
          insert @reserve[couleur], piece

    for code in *etat.reserve_noir_codes
      if code and code != ""
        forme, couleur, valeur = parse_piece code
        if forme
          composants = nil
          if forme == "pyramide"
            parties = [p for p in code\gmatch "[^|]+"]
            composants = [parties[i] for i = 2, #parties]
          piece = @creer_piece valeur, forme, couleur, 0, 0, composants
          insert @reserve[couleur], piece

  sauvegarder_etat_historique: =>
    -- Sauvegarder l'état actuel dans l'historique (max 10 coups)
    -- Si on est à un index < nombre de coups, supprimer les coups après (branche depuis un état précédent)
    if @index_historique < #@historique
      -- Tronquer l'historique au-delà de l'index actuel
      for i = #@historique, @index_historique + 1, -1
        table.remove @historique, i

    -- Ajouter le nouvel état
    insert @historique, @serialiser_etat!
    @index_historique = #@historique

    -- Limiter à 10 coups
    if @index_historique > @max_historique
      table.remove @historique, 1  -- Supprimer le plus ancien
      @index_historique = @max_historique

  aller_coup_arriere: =>
    -- Aller au coup précédent
    return false if @index_historique <= 1  -- 1 est l'état initial
    @index_historique -= 1
    @deserialiser_etat @historique[@index_historique]
    @etat = "selection"
    @piece_selectionnee = nil
    @cases_liberees = {}
    @captures_temporaires = {}
    @a_fait_capture_avant = false
    true

  aller_coup_avant: =>
    -- Aller au coup suivant
    return false if @index_historique >= #@historique
    @index_historique += 1
    @deserialiser_etat @historique[@index_historique]
    @etat = "selection"
    @piece_selectionnee = nil
    @cases_liberees = {}
    @captures_temporaires = {}
    @a_fait_capture_avant = false
    true

  get_info_historique: =>
    -- Retourner l'état de navigation (coup actuel / total)
    -- Note: index 1 = état initial (coup 0), index 2 = après coup 1, etc.
    {
      coup_actuel: @index_historique - 1  -- 0 pour état initial, 1 pour premier coup, etc.
      total_coups: #@historique - 1  -- Total des coups joués (pas l'état initial)
      peut_aller_arriere: @index_historique > 1
      peut_aller_avant: @index_historique < #@historique
    }

  sauvegarder: =>
    -- Chemin du fichier de sauvegarde (compressé zstd)
    DataStorage = require "datastorage"
    sav_path = "#{DataStorage\getDataDir!}/rithmomachie.sav.zst"

    -- Construire le contenu en mémoire
    lignes = {}

    -- Ligne 1: Joueur actuel
    insert lignes, @joueur_actuel

    -- Ligne 2: Index historique et nombre de coups
    insert lignes, "#{@index_historique},#{#@historique}"

    -- Lignes 3+: Historique des états
    -- NOTE: On utilise ";" comme séparateur car "|" est utilisé dans les codes pyramide
    for i, etat in ipairs @historique
      parties = {etat.joueur_actuel}
      for plateau_code in *etat.plateau_codes
        insert parties, plateau_code
      insert parties, table.concat(etat.reserve_blanc_codes, ",")
      insert parties, table.concat(etat.reserve_noir_codes, ",")
      insert lignes, table.concat(parties, ";")

    -- Joindre et compresser
    contenu = table.concat(lignes, "\n")
    ffi = require "ffi"
    zstd = require "ffi/zstd"
    cbuff, clen = zstd.zstd_compress(contenu, #contenu)

    -- Écrire le fichier compressé
    f = io.open sav_path, "wb"
    if f
      f\write ffi.string(cbuff, clen)
      f\close!
    ffi.C.free cbuff

  charger: =>
    -- Chemin du fichier de sauvegarde (compressé zstd)
    DataStorage = require "datastorage"
    sav_path = "#{DataStorage\getDataDir!}/rithmomachie.sav.zst"

    f = io.open sav_path, "rb"
    return @initialiser! unless f

    -- Lire et décompresser
    compressed = f\read "*a"
    f\close!
    return @initialiser! if not compressed or #compressed == 0

    ffi = require "ffi"
    zstd = require "ffi/zstd"
    buff, ulen = zstd.zstd_uncompress(compressed, #compressed)
    contenu = ffi.string(buff, ulen)
    ffi.C.free buff

    -- Parser ligne par ligne
    lignes = [l for l in contenu\gmatch "[^\n]+"]
    return @initialiser! if #lignes < 2

    -- Ligne 1: Joueur actuel
    joueur_str = lignes[1]
    @joueur_actuel = (joueur_str == NOIR and NOIR) or (joueur_str == BLANC and BLANC) or NOIR

    -- Ligne 2: Index historique et nombre de coups
    historique_info = lignes[2]
    num_historique = if historique_info and historique_info != ""
      parts = [p for p in historique_info\gmatch "[^,]+"]
      @index_historique = tonumber(parts[1]) or 0
      tonumber(parts[2]) or 0
    else
      @index_historique = 0
      0

    -- Lignes 3+: Historique des états
    -- NOTE: On utilise ";" comme séparateur car "|" est utilisé dans les codes pyramide
    @historique = {}
    for i = 1, num_historique
      ligne = lignes[2 + i]
      if ligne
        parties = split(ligne, ";")
        if #parties >= 3  -- Au moins joueur + 2 reserves (plateau peut être vide théoriquement)
          reserve_noir_str = parties[#parties]
          reserve_blanc_str = parties[#parties - 1]

          -- Le reste au milieu, c'est le plateau
          plateau_codes = {}
          for j = 2, #parties - 2
            insert plateau_codes, parties[j]

          etat = {
            joueur_actuel: parties[1]
            plateau_codes: plateau_codes
            reserve_blanc_codes: reserve_blanc_str != "" and split(reserve_blanc_str, ",") or {}
            reserve_noir_codes: reserve_noir_str != "" and split(reserve_noir_str, ",") or {}
          }
          insert @historique, etat

    -- Restaurer l'état actuel à partir de l'historique
    if #@historique > 0 and @index_historique >= 1 and @index_historique <= #@historique
      @deserialiser_etat @historique[@index_historique]
    else
      -- Fallback : initialiser si historique invalide
      return @initialiser!

    @piece_selectionnee = nil
    @etat = "selection"
    @victimes_selectionnees = {}
    @cases_liberees = {}

  get_piece: (pos) =>
    {x, y} = pos
    return nil if x < 1 or x > @cols or y < 1 or y > @rows
    @plateau[y][x]

  selectionner: (pos) =>
    piece = @get_piece pos

    if piece and piece.couleur == @joueur_actuel
      if @piece_selectionnee and @piece_selectionnee[1] == pos[1] and @piece_selectionnee[2] == pos[2]
        @piece_selectionnee = nil
      else
        @piece_selectionnee = piece
      return @piece_selectionnee

    @piece_selectionnee = nil
    nil

  est_selectionnee: (pos) =>
    return false unless @piece_selectionnee
    @piece_selectionnee[1] == pos[1] and @piece_selectionnee[2] == pos[2]

  est_a: (pos, x, y) =>
    -- Vérifie si un coup correspond aux coordonnées (x, y)
    {px, py} = pos
    (px == x and py == y), px - x, py - y

  coups_possibles: (pos) =>
    piece = @get_piece pos
    return {} unless piece
    piece\coups_possibles @

  capture_rencontre: (a, v) =>
    reach = a\peut_theoriquement_atteindre(v)
    a_val = a\get_valeur!
    v_val = v\get_valeur!
    a_notation = piece_notation a
    v_notation = piece_notation v
    result = reach == "regulier" and a_val == v_val
    if reach and a_val and v_val
      print "    [RENCONTRE] #{a_notation}(#{a_val}) vs #{v_notation}(#{v_val}): reach=#{reach}, égal=#{a_val==v_val} → #{result}"
    result

  capture_assaut: (a, v) =>
    dx, dy = diff a, v
    print "    [ASSAUT] Différence dx=#{dx}, dy=#{dy}, #{a[1]}, #{a[2]}, #{v[1]}, #{v[2]}"
    if distance = dx and (dx == 0 and dy-1 or (dy == 0 or dy == dx) and dx-1)
      _a, _v = a\get_valeur!, v\get_valeur!
      print distance, min(_a, _v), max(_a, _v)
      distance * min(_a, _v) == max(_a, _v)

  capture_puissance: (a, v) => if a\peut_theoriquement_atteindre(v) == "regulier"
    _a, _v = a\get_valeur!, v\get_valeur!
    puissance = log max(_a, _v), min(_a, _v)
    puissance == floor puissance

  capture: (attaquant, victime) =>
    -- Vérifier tous les types de capture
    return false if attaquant.couleur == victime.couleur

    attaquant_notation = piece_notation attaquant
    victime_notation = piece_notation victime

    -- Pour les pyramides, tester chaque étage
    if attaquant.forme == "pyramide"
      print "[CAPTURE DEBUG] Pyramide #{attaquant_notation} attaque #{victime_notation}"
      for i, etage in ipairs attaquant\get_etages!
        if etage
          etage_notation = piece_notation etage
          print "  [ETAGE #{i}] #{etage_notation} teste capture..."
          if @capture(etage, victime)
            print "    ✓ #{etage_notation} peut capturer #{victime_notation}"
            return true
      print "  ✗ Aucun étage de #{attaquant_notation} ne peut capturer #{victime_notation}"
      return false
    if victime.forme == "pyramide"
      print "[CAPTURE DEBUG] #{attaquant_notation} attaque Pyramide #{victime_notation}"
      for i, etage in ipairs victime\get_etages!
        if etage
          etage_notation = piece_notation etage
          print "  [ETAGE #{i}] teste si #{attaquant_notation} peut capturer #{etage_notation}..."
          if @capture(attaquant, etage)
            print "    ✓ #{attaquant_notation} capture étage #{etage_notation}"
            return etage
      print "  ✗ #{attaquant_notation} ne peut capturer aucun étage de #{victime_notation}"
      return false
    -- Pour les pièces simples
    print "[CAPTURE DEBUG] #{attaquant_notation} vs #{victime_notation}"
    if @capture_rencontre attaquant, victime
      print "  ✓ Capture par rencontre"
      return true
    if @capture_assaut attaquant, victime
      print "  ✓ Capture par assaut"
      return true
    if @capture_puissance attaquant, victime
      print "  ✓ Capture par puissance"
      return true
    print "  ✗ Aucune capture possible"
    false

  get_victimes_adjacentes: (pos) =>
    -- Retourne liste de victimes capturables par la pièce en pos
    -- Cherche dans TOUS les mouvements réguliers de l'attaquant (pas juste adjacents)
    attaquant = @get_piece pos
    return {} unless attaquant

    victimes = {}
    {x, y} = pos

    -- Orthogonales et diagonales
    for {dx, dy} in *{{0, -1}, {0, 1}, {-1, 0}, {1, 0}, {-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
      nx, ny = x, y
      while nx >= 1 and nx <= @cols and ny >= 1 and ny <= @rows
        nx, ny = nx + dx, ny + dy
        victime = @get_piece {nx, ny}
        if victime
          resultat_capture = @capture attaquant, victime
          if resultat_capture
            insert victimes, {pos: {nx, ny}, piece: victime, etage_pris: resultat_capture != true and resultat_capture or nil}
        break if dx != 0 and dy != 0  -- Une seule case sur les diagonales

    victimes

  enlever_piece: (pos, etage_specifique) =>
    -- Retirer une pièce du plateau et la mettre en réserve (capture)
    -- etage_specifique: si la victime est une pyramide, l'étage spécifique à retirer (optionnel)
    {x, y} = pos
    victime = @get_piece pos
    return false unless victime

    -- Déterminer la couleur du capteur
    capteur_couleur = @joueur_actuel
    pieces_a_retourner = {}

    -- Cas 1: Retirer un étage spécifique d'une pyramide
    if etage_specifique
      -- Trouver et retirer cet étage
      if victime.forme == "pyramide"
        for i, etage in ipairs victime.etages
          if etage == etage_specifique
            removed = table.remove victime.etages, i
            if removed
              removed.couleur = capteur_couleur
              insert pieces_a_retourner, removed
            break
        -- Si plus d'étages, retirer la pyramide du plateau
        if #victime.etages == 0
          @plateau[y][x] = nil
      return pieces_a_retourner[1] or false

    -- Cas 2: Retirer toute une pièce (simple ou pyramide)
    if victime.forme == "pyramide"
      -- Disloquer complètement la pyramide et ajouter chaque étage à la réserve
      for etage in *victime.etages
        if etage
          etage.couleur = capteur_couleur
          insert pieces_a_retourner, etage
      @plateau[y][x] = nil
    else
      -- Pièce simple
      victime.couleur = capteur_couleur
      insert pieces_a_retourner, victime
      @plateau[y][x] = nil

    -- Ajouter les pièces capturées à la réserve (avec nouvelle couleur)
    for piece in *pieces_a_retourner
      insert @reserve[capteur_couleur], piece

    -- Marquer la case comme libérée (grisée)
    insert @cases_liberees, pos

    pieces_a_retourner[1] or true

  enlever_victimes_apres_mouvement: (pos) =>
    -- Après un mouvement, enlever TOUTES les victimes adjacentes si le joueur choisit
    victimes = @get_victimes_adjacentes pos
    for victime_info in *victimes
      @enlever_piece victime_info.pos
    @etat = "selection"

  capture_piece: (victime, pos) =>
    -- Retirer une pièce du plateau
    {x, y} = pos
    if victime.forme == "pyramide"
      -- Pour les pyramides, retirer le dernier étage
      victime\retirer_etage #victime.etages
      if #victime.etages == 0
        @plateau[y][x] = nil
    else
      @plateau[y][x] = nil

  check_and_execute_captures: (pos) =>
    attaquant = @get_piece pos
    return unless attaquant
    {x, y} = pos

    -- Vérifier toutes les cases adjacentes et alignées
    for {dx, dy} in *{{0, -1}, {0, 1}, {-1, 0}, {1, 0}, {-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
      nx, ny = x + dx, y + dy
      if nx >= 1 and nx <= @cols and ny >= 1 and ny <= @rows
        victime = @get_piece {nx, ny}
        if victime and @capture attaquant, victime
          @capture_piece victime, {nx, ny}

  deplacer: (start, dest) =>
    {x1, y1} = start
    {x2, y2} = dest
    piece = @plateau[y1][x1]
    return false unless piece

    -- Mettre à jour la position de la pièce
    piece[1], piece[2] = x2, y2

    @plateau[y2][x2], @plateau[y1][x1] = piece, nil

    -- Passer à l'état de capture après mouvement
    @etat = "capture_apres"
    @piece_selectionnee = piece

    -- Sauvegarder après chaque coup
    @sauvegarder!
    true

  introduire_piece_reserve: (piece, dest) =>
    -- Introduire une pièce depuis la réserve sur le plateau
    -- piece: la pièce de réserve à introduire
    -- dest: position de destination {x, y} (doit être sur la première ligne)
    {x, y} = dest

    -- Vérifier que dest est une première ligne
    couleur = piece.couleur
    if couleur == BLANC and y != 1
      return false  -- Les blancs introduisent sur la ligne 1
    if couleur == NOIR and y != 16
      return false  -- Les noirs introduisent sur la ligne 16

    -- Vérifier que la case est vide
    if @get_piece dest
      return false

    -- Ajouter la pièce sur le plateau
    piece[1], piece[2] = x, y
    @plateau[y][x] = piece

    -- Retirer de la réserve
    reserve = @reserve[couleur]
    for i, p in ipairs reserve
      if p == piece
        remove reserve, i
        break

    -- Passer à l'état de capture après mouvement (gestion normale)
    @etat = "capture_apres"
    @piece_selectionnee = piece

    -- Sauvegarder après chaque coup
    @sauvegarder!
    true

  finir_tour: =>
    -- Finaliser le tour : valider les captures temporaires
    -- Changez les couleurs et ajouter à la réserve
    capteur_couleur = @joueur_actuel
    for capture_info in *@captures_temporaires
      piece = capture_info.piece
      etage_pris = capture_info.etage_pris

      if etage_pris
        -- Cas 1: Capture d'un étage spécifique
        etage_pris.couleur = capteur_couleur
        insert @reserve[capteur_couleur], etage_pris
      elseif piece.forme == "pyramide"
        -- Cas 2: Capture complète d'une pyramide -> décomposition
        for etage in *piece.etages
          if etage
            etage.couleur = capteur_couleur
            insert @reserve[capteur_couleur], etage
      else
        -- Cas 3: Capture normale d'une pièce
        piece.couleur = capteur_couleur
        insert @reserve[capteur_couleur], piece

    -- Réinitialiser pour le prochain tour
    @etat = "selection"
    @piece_selectionnee = nil
    @piece_en_reserve = false
    @victimes_selectionnees = {}
    @cases_liberees = {}
    @captures_temporaires = {}
    @a_fait_capture_avant = false

    @joueur_actuel = @joueur_actuel == BLANC and NOIR or BLANC

    -- Sauvegarder l'état dans l'historique AVANT de sauvegarder le fichier
    @sauvegarder_etat_historique!
    @sauvegarder!
    true

Rithmomachia

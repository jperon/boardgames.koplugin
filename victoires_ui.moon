-- victoires_ui.moon
-- Module PUR (aucune dépendance KOReader) regroupant la logique d'interface de
-- la Rithmomachie, testable sous LuaJIT :
--   * §5 victoires : description, valeurs par défaut, validation et
--     construction de la config {victoires, nul_apres} donnée au moteur ;
--   * interaction plateau : conversion d'un tap en case, destinations d'une
--     pièce (régulières/irrégulières, avec ou sans capture), gestion des
--     réintroductions depuis la réserve, résolution d'une destination
--     ambiguë (plusieurs coups vers la même case), texte d'état.
-- Le fichier d'interface (board_games_rithmomachia.moon) ne fait que le rendu et
-- le câblage KOReader ; toute la décision est ici, donc testable.

BLANC = 1
NOIR = 2
COLS = 8
ROWS = 16

-- ===========================================================================
-- §5 Victoires : conditions, défauts, construction de la configuration
-- ===========================================================================

-- Valeurs par défaut de la référence (docs/regles/rithmomachia-reference.md §5).
DEFAUTS = {
  bonis: {seuil: 100}
  corpore: {seuil: 8}
  lite: {seuil: 150, chiffres: 4}
  honore: {seuil: 100, pieces: 2}
  honore_lite: {seuil: 100, chiffres: 4, pieces: 2}
  proces: {seuil: 150, chiffres: 4}
  pyramide: {}
  magna: {geometrie: true}
  superieure: {geometrie: true}
  excellentissima: {geometrie: true}
}

-- Ordre d'affichage (celui du tableau de la référence).
ORDRE = {
  "bonis", "corpore", "lite", "honore", "honore_lite", "proces",
  "pyramide", "magna", "superieure", "excellentissima"
}

LIBELLES = {
  bonis: "De bonis : somme des captures"
  corpore: "De corpore : nombre de pièces"
  lite: "De lite : somme avec limite de chiffres"
  honore: "De honore : somme avec limite de pièces"
  honore_lite: "De honore lite : chiffres et pièces"
  proces: "De procès : alias de lite"
  pyramide: "Capture de la pyramide adverse"
  magna: "Magna : 3 pièces en progression"
  superieure: "Superieure : deux progressions"
  excellentissima: "Excellentissima : trois progressions"
}

-- Paramètre numérique -> {libelle, min}. `geometrie` est un booléen.
PARAMS = {
  seuil: {libelle: "Seuil", min: 1}
  chiffres: {libelle: "Chiffres max", min: 1}
  pieces: {libelle: "Pièces max", min: 1}
}

-- Une sélection d'interface est {cle: params} ; la présence d'une clé = coché.
-- Fusionne une condition avec ses défauts (les paramètres fournis écrasent).
fusion = (cle, params) ->
  conf = {}
  for k, v in pairs DEFAUTS[cle] or {}
    conf[k] = v
  if params
    for k, v in pairs params
      conf[k] = v
  conf

-- Copie d'une config en sélection d'interface (tout est activé).
selection_depuis_config = (config) ->
  sel = {}
  for cle in *ORDRE
    conf = config and config[cle]
    sel[cle] = fusion cle, conf if conf
  sel

-- Nombre de conditions activées dans une sélection.
compter = (selection) ->
  n = 0
  for _ in pairs selection or {}
    n += 1
  n

-- Valide une sélection et renvoie (ok, config_ou_message). Au moins une
-- condition ; chaque paramètre numérique doit être un entier ≥ sa borne ;
-- geometrie doit être booléen.
valider = (selection) ->
  selection or= {}
  return false, "Choisissez au moins une condition de victoire." if compter(selection) == 0
  config = {}
  for cle in *ORDRE
    params = selection[cle]
    continue unless params
    conf = fusion cle, params
    for k, v in pairs conf
      if k == "geometrie"
        return false, "Géométrie invalide pour « #{cle} »." unless type(v) == "boolean"
      else
        meta = PARAMS[k]
        return false, "Paramètre inconnu « #{k} » (#{cle})." unless meta
        if type(v) != "number" or v != math.floor(v) or v < meta.min
          return false, "#{meta.libelle} invalide pour « #{cle} » (entier ≥ #{meta.min})."
    config[cle] = conf
  true, config

-- Construit la config en supposant la sélection valide (les valeurs par défaut
-- comblent les paramètres absents). Lève une erreur si la sélection est vide.
construire = (selection) ->
  ok, res = valider selection
  error res unless ok
  res

-- Lignes lisibles décrivant une config (écran de rappel / ligne d'état).
decrire = (config) ->
  res = {}
  config or= {}
  for cle in *ORDRE
    conf = config[cle]
    continue unless conf
    det = {}
    for k in *{"seuil", "chiffres", "pieces"}
      det[#det + 1] = "#{PARAMS[k].libelle} #{conf[k]}" if conf[k]
    if cle == "magna" or cle == "superieure" or cle == "excellentissima"
      det[#det + 1] = conf.geometrie == false and "sans géométrie" or "avec géométrie"
    suffixe = #det > 0 and " (" .. table.concat(det, ", ") .. ")" or ""
    res[#res + 1] = (LIBELLES[cle] or cle) .. suffixe
  res

-- Configuration par défaut (choix le plus courant) si aucune n'est fournie.
defaut = -> {bonis: {seuil: 100}}

-- ===========================================================================
-- Interaction plateau (pure) : tap -> case, destinations, état
-- ===========================================================================

-- Case du plateau sous un point écran, connaissant la taille de case u.
-- Retourne nil si hors plateau.
case_depuis_tap = (px, py, u) ->
  return nil if u <= 0
  x = math.floor(px / u) + 1
  y = math.floor(py / u) + 1
  return {x, y} if x >= 1 and x <= COLS and y >= 1 and y <= ROWS
  nil

-- Destinations d'un mouvement depuis (x,y) : une entrée par case d'arrivée,
-- {x, y, capture, sans_capture, coups}. Trié par (y, x) pour un affichage
-- stable.
--
-- Les captures sont FACULTATIVES (docs/regles/rithmomachia-reference.md §2 :
-- « le joueur prend n'importe quel sous-ensemble des victimes légales, y
-- compris aucune ») : pour une même case d'arrivée, `coups_complets!` rend
-- DONC le coup sans victime EN PLUS des coups qui capturent. Conséquences :
--   * `capture` est vrai dès qu'AU MOINS UN coup vers la case a des victimes
--     (c'est une possibilité, plus une obligation : à mettre en évidence) ;
--   * `sans_capture` est vrai quand l'arrivée pacifique est proposée, ce qui
--     est le cas de TOUTE case d'arrivée (le coup sans victime existe
--     toujours) — le champ reste utile car il documente l'ambiguïté.
destinations = (jeu, x, y) ->
  res = {}
  index = {}
  for c in *jeu\coups_complets!
    continue unless c.type == "mouvement"
    continue unless c.depart[1] == x and c.depart[2] == y
    -- Les coups à capture AVANT déplacement (`victimes_avant` non vide,
    -- avec relais) ne partent pas directement de (x,y) : leurs victimes ne
    -- sont pas des captures « après le mouvement » décrites ici, on les
    -- ignore donc (ils passent par la phase de capture avant).
    continue if c.victimes_avant and #c.victimes_avant > 0
    k = c.arrivee[1] .. "," .. c.arrivee[2]
    e = index[k]
    unless e
      e = {x: c.arrivee[1], y: c.arrivee[2], capture: false, sans_capture: false, coups: {}}
      index[k] = e
      res[#res + 1] = e
    table.insert e.coups, c
    if #c.victimes > 0
      e.capture = true
    else
      e.sans_capture = true
  -- Ordre de proposition des lectures d'une même case : d'abord « ne rien
  -- capturer » (toujours légal), puis les captures dans l'ordre du moteur
  -- (bloc avant étage, puis par case de victime). Tri stable.
  for e in *res
    rang = {}
    for i, c in ipairs e.coups
      rang[c] = i
    table.sort e.coups, (a, b) ->
      -- 0 = coup sans victime (proposé d'abord), 1 = coup qui capture.
      pa = #a.victimes > 0 and 1 or 0
      pb = #b.victimes > 0 and 1 or 0
      return pa < pb if pa != pb
      rang[a] < rang[b]
  table.sort res, (a, b) -> a.y != b.y and a.y < b.y or (a.y == b.y and a.x < b.x)
  res

-- La pièce en (x,y) appartient-elle au joueur au trait ?
piece_du_trait = (jeu, x, y) ->
  p = jeu\piece x, y
  p and p.couleur == jeu.trait or false

-- Réintroductions possibles pour chaque pièce de la réserve du joueur au trait.
-- Retourne {entry -> { {x, y, coup}, … }} (clé = objet pièce de la réserve).
retours_par_piece = (jeu) ->
  map = {}
  for c in *jeu\coups_complets!
    continue unless c.type == "retour"
    entry = c.choix.entry
    lst = map[entry]
    unless lst
      lst = {}
      map[entry] = lst
    lst[#lst + 1] = {x: c.arrivee[1], y: c.arrivee[2], coup: c}
  map

-- Réserve du joueur au trait, sous forme de liste (ordre stable).
reserve_du_trait = (jeu) ->
  jeu.reserve[jeu.trait] or {}

-- Conseil à jouer pour une destination donnée : nil (case sans coup), un coup
-- unique, ou {choix: coups, capture: bool} si plusieurs lectures partagent la
-- case. Les captures étant facultatives, une case où une capture est possible
-- porte TOUJOURS au moins deux lectures (capturer / ne rien capturer) : elle
-- rend donc un CHOIX, jamais un coup automatique. `d.coups` est déjà trié par
-- `destinations` (sans victime d'abord, puis bloc/étage et les autres
-- victimes) : c'est l'ordre de proposition.
conseil_destination = (dests, x, y) ->
  for d in *dests
    if d.x == x and d.y == y
      coups = d.coups or {}
      return nil if #coups == 0
      return coups[1] if #coups == 1
      return {choix: coups, capture: d.capture}
  nil

-- Résumé du matériel capturé, {blanc, noir} (nombre de pièces en réserve).
compte_reserves = (jeu) ->
  {#(jeu.reserve[BLANC] or {}), #(jeu.reserve[NOIR] or {})}

noms_couleur = {[BLANC]: "Blancs", [NOIR]: "Noirs"}

-- Texte d'état d'une partie. `opts` : {victoires, machine, couleur_humain,
-- niveau, message}. Renvoie une chaîne multi-ligne.
texte_etat = (jeu, opts) ->
  opts or= {}
  lignes = {}
  g = jeu\vainqueur!
  if g != nil
    if g == "nul"
      lignes[#lignes + 1] = "Partie nulle#{jeu\raison_fin! == "nul" and "" or ""}."
    else
      raison = jeu\raison_fin! or "?"
      lignes[#lignes + 1] = "Victoire des #{noms_couleur[g]} (#{raison})."
  else
    trait = "aux #{noms_couleur[jeu.trait]}"
    if opts.machine and opts.couleur_humain and jeu.trait != opts.couleur_humain
      lignes[#lignes + 1] = "Trait #{trait} — la machine réfléchit…"
    else
      lignes[#lignes + 1] = "Trait #{trait}."
  -- PIEGE : compte_reserves renvoie UNE table {blanc, noir} ; l'ecrire
  -- `b, n = compte_reserves jeu` affecterait la table entiere a `b` et nil a
  -- `n` (une fonction ne rend qu'une valeur ici). On indexe explicitement.
  reserves = compte_reserves jeu
  b, n = reserves[1], reserves[2]
  lignes[#lignes + 1] = "Réserve : #{b} blanc(s), #{n} noir(s)."
  for l in *decrire opts.victoires
    lignes[#lignes + 1] = l
  lignes[#lignes + 1] = opts.message if opts.message and opts.message != ""
  table.concat lignes, "\n"

-- Étiquette courte d'une pièce pour l'affichage (forme + valeur).
LETTRE = {rond: "R", triangle: "T", carre: "C", pyramide: "P"}
etiquette_piece = (p) ->
  return "" unless p
  if p.forme == "pyramide"
    vals = ["#{LETTRE[e.forme]}#{e.valeur}" for e in *p.etages]
    "P{" .. table.concat(vals, "+") .. "}"
  else
    "#{LETTRE[p.forme]}#{p.valeur}"

{
  :BLANC, :NOIR, :COLS, :ROWS
  :DEFAUTS, :ORDRE, :LIBELLES, :PARAMS
  :selection_depuis_config, :valider, :construire, :decrire, :defaut, :compter, :fusion
  :case_depuis_tap, :destinations, :piece_du_trait, :retours_par_piece
  :reserve_du_trait, :conseil_destination, :compte_reserves, :texte_etat
  :etiquette_piece, :noms_couleur
}

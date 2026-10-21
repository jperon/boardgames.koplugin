-- bg_fen.moon
-- Notation FEN des echecs, Chess960 compris. Module PUR (aucun require de
-- KOReader) : il ne connait d'une partie `bg_echecs` que ses champs publics
-- (`plateau`, `joueur`, `roi`, `prise_en_passant`, `chess960`,
-- `droits_roque`, `chaine_960`) et lui rend la main par `creer_plateau`.
--
--   Fen.exporter jeu [, opts]         -> texte FEN
--   Fen.exporter_depart_960 chaine    -> FEN de depart Shredder (moteur UCI)
--   Fen.analyser texte                -> description | nil, erreur
--   Fen.charger jeu, texte [, opts]   -> vrai | nil, erreur (pose la position)
--   Fen.chaine_960 analyse            -> chaine 960 de la position, ou nil
--   Fen.champ_droits jeu              -> champ de roque (« KQkq », « HFhf », « - »)
--   Fen.lire_droits champ, plateau    -> {[camp] = {[colonne] = vrai}}, fichiers
--
-- CHESS960 — les droits de roque sont alors ecrits en **Shredder-FEN** : la
-- lettre de la COLONNE D'ORIGINE de la tour qui a encore son droit, en
-- majuscules pour les Blancs, en minuscules pour les Noirs, cote h d'abord
-- (ex. « HFhf » pour la disposition « BBQNNRKR », ou les tours sont en f et
-- en h). La lecture accepte les deux notations :
--   * Shredder-FEN (lettres de colonnes, « HAha ») : la tour doit etre sur sa
--     colonne, sur la rangee de fond du camp ;
--   * X-FEN (« KQkq ») : le droit designe la tour la plus EXTERIEURE du cote
--     concerne, la plus proche de la colonne h pour K, de la colonne a pour Q
--     (en partie classique, ce sont bien les tours a et h).
-- En partie classique (`chess960` faux), l'ecriture reste « KQkq », deduite de
-- la position ET de l'historique (`Piece.bouge!`), comme le fait le moteur :
-- le format des parties classiques ne change donc pas.
--
-- Repere interne de `bg_echecs` (cf. `Position`) : `plateau[y][x]`, y = 1 pour
-- la rangee 8 (cote noir) et y = 8 pour la rangee 1 (cote blanc), x = 1 pour
-- la colonne a. La case « e2 » est donc {5, 7}.

import char from string
import concat, insert, sort from table

Fen = {}

blanc, noir = 1, 2

-- Lettre FEN d'apres la lettre interne de `bg_echecs` (C = cavalier -> N,
-- T = tour -> R, F = fou -> B, D = dame -> Q, R = roi -> K).
lettres = {P: "P", C: "N", T: "R", F: "B", D: "Q", R: "K"}
-- L'inverse (lettre FEN -> lettre interne).
inverses = {P: "P", N: "C", R: "T", B: "F", Q: "D", K: "R"}

-- Glyphes du moteur, par lettre FEN : sert a reconstruire les huit lignes
-- attendues par `jeu\creer_plateau` (lignes[1] = rangee 1 blanche).
glyphes_blancs = {K: "♔", Q: "♕", R: "♖", B: "♗", N: "♘", P: "♙"}
glyphes_noirs = {K: "♚", Q: "♛", R: "♜", B: "♝", N: "♞", P: "♟"}
VIDE = "□"

glyphe = (lettre, couleur) ->
  table = couleur == noir and glyphes_noirs or glyphes_blancs
  table[lettre] or VIDE

-- « a1 » -> {1, 8} (repere interne), ou nil.
case_depuis_nom = (nom) ->
  return nil unless type(nom) == "string"
  f, r = nom\match "^([a-h])([1-8])$"
  return nil unless f and r
  {f\byte! - 96, 9 - tonumber r}

-- --------------------------------------------------------------------------
-- Ecriture
-- --------------------------------------------------------------------------

-- Champ de roque Shredder-FEN : une lettre par droit encore ouvert, cote h
-- d'abord dans chaque camp (ordre KQ), majuscules pour les Blancs.
droits_shredder = (jeu) ->
  texte = ""
  for couleur in *{blanc, noir}
    cols = {}
    droits = jeu.droits_roque and jeu.droits_roque[couleur]
    for col in pairs (droits or {})
      insert cols, col
    sort cols, (a, b) -> a > b
    for col in *cols
      lettre = char col + 96
      lettre = lettre\upper! if couleur == blanc
      texte ..= lettre
  texte

-- Champ de roque CLASSIQUE (« KQkq » et ses formes partielles), deduit de la
-- position et de l'historique (meme regle que `Piece.bouge!` du moteur : une
-- piece est « bougee » si un coup de l'historique l'a amenez sur sa case).
droits_classiques = (jeu) ->
  texte = ""
  for couleur in *{blanc, noir}
    dos = couleur == blanc and 8 or 1
    roi = jeu.roi and jeu.roi[couleur]
    continue unless roi and roi.position
    continue unless roi.position[1] == 5 and roi.position[2] == dos
    continue if roi\bouge!
    -- Roi en e : la tour du cote h donne « K », celle du cote a « Q ».
    for paire in *{{8, "K"}, {1, "Q"}}
      col, lettre = paire[1], paire[2]
      tour = jeu.plateau and jeu.plateau[dos] and jeu.plateau[dos][col]
      continue unless tour and tour._let == "T" and tour.couleur == couleur
      continue if tour\bouge!
      lettre = lettre\lower! if couleur == noir
      texte ..= lettre
  texte

-- Case de prise en passant (« - » si aucune) : la case TRAVERSEE par le pion
-- qui vient de jouer deux pas, donc une rangee devant lui.
case_ep = (jeu) ->
  pion = jeu.prise_en_passant
  return "-" unless pion and pion._let == "P" and pion.position
  {x, y} = pion.position
  cible = pion.couleur == blanc and y + 1 or y - 1
  return "-" if cible < 1 or cible > 8
  "#{char x + 96}#{9 - cible}"

-- Champ de roque d'une partie, Shredder-FEN en 960 (cf. en-tete) et « KQkq »
-- en classique ; « - » quand aucun droit ne subsiste.
Fen.champ_droits = (jeu) ->
  texte = if jeu and jeu.chess960 then droits_shredder(jeu) else droits_classiques(jeu or {})
  if texte == "" then "-" else texte

-- Texte FEN de la position de `jeu`. `opts.demi_coups` (compteur de la regle
-- des 50 coups) et `opts.numero` (numero du coup) ne sont PAS tenus par le
-- moteur : ils valent 0 et 1 par defaut, ce qui est exact pour une position
-- de depart.
Fen.exporter = (jeu, opts) ->
  opts or= {}
  return nil unless jeu and jeu.plateau
  rangs = {}
  for rang = 8, 1, -1
    ligne = jeu.plateau[9 - rang] or {}
    texte, vides = "", 0
    for x = 1, 8
      p = ligne[x]
      unless p and p._let and lettres[p._let]
        vides += 1
        continue
      if vides > 0
        texte ..= "#{vides}"
        vides = 0
      lettre = lettres[p._let]
      lettre = lettre\lower! if p.couleur == noir
      texte ..= lettre
    texte ..= "#{vides}" if vides > 0
    rangs[#rangs + 1] = texte
  trait = jeu.joueur == noir and "b" or "w"
  demi = tonumber(opts.demi_coups) or 0
  numero = tonumber(opts.numero) or 1
  "#{concat rangs, '/'} #{trait} #{Fen.champ_droits jeu} #{case_ep jeu} #{demi} #{numero}"

-- FEN de la position de DÉPART d'une partie Chess960, à partir de sa chaîne
-- (« BBQNNRKR »). Les droits sont écrits en Shredder-FEN (colonnes d'origine
-- des tours), c'est la forme attendue par un moteur UCI_Chess960 pour
-- « position fen … moves … ». nil si la chaîne n'a pas huit lettres de pièces.
Fen.exporter_depart_960 = (chaine) ->
  return nil unless type(chaine) == "string" and #chaine == 8
  blancs, noirs = "", ""
  for i = 1, 8
    c = chaine\sub i, i
    return nil unless glyphes_blancs[c]
    blancs ..= c
    noirs ..= c\lower!
  colonnes = ""
  for i = 8, 1, -1
    colonnes ..= char i + 96 if chaine\sub(i, i) == "R"
  droits = if colonnes == "" then "-" else "#{colonnes\upper!}#{colonnes}"
  "#{noirs}/pppppppp/8/8/8/8/PPPPPPPP/#{blancs} w #{droits} - 0 1"

-- --------------------------------------------------------------------------
-- Lecture
-- --------------------------------------------------------------------------

-- Cases en LETTRES FEN a partir d'une rangee parsee : {[y] = {[x] =
-- {lettre, couleur}}}, meme repere que le plateau du moteur.
cases_plateau = (plateau) ->
  cases = {}
  for y = 1, 8
    ligne = plateau and plateau[y]
    rangee = {}
    for x = 1, 8
      p = ligne and ligne[x]
      if p and p._let and lettres[p._let]
        rangee[x] = {lettre: lettres[p._let], couleur: p.couleur}
    cases[y] = rangee
  cases

-- Champ de roque -> {[camp] = {[colonne d'origine] = vrai}}, et « fichiers »
-- (vrai des qu'un jeton est une lettre de colonne, c'est-a-dire la notation
-- Shredder du Chess960). Un droit sans tour correspondante est ignore :
-- l'import d'un FEN d'une autre source reste tolerant.
lire_droits = (champ, cases) ->
  droits = {[blanc]: {}, [noir]: {}}
  fichiers = false
  for i = 1, #champ
    c = champ\sub i, i
    continue if c == "-"
    couleur = c == c\upper! and blanc or noir
    dos = couleur == blanc and 8 or 1
    col = nil
    if c == "K" or c == "k" or c == "Q" or c == "q"
      -- X-FEN : tour la plus exterieure du cote demande, sur la rangee de fond.
      roi_x = nil
      for x = 1, 8
        p = cases[dos] and cases[dos][x]
        roi_x = x if p and p.lettre == "K" and p.couleur == couleur
      continue unless roi_x
      cote_h = c == "K" or c == "k"
      for x = 1, 8
        p = cases[dos] and cases[dos][x]
        continue unless p and p.lettre == "R" and p.couleur == couleur
        if cote_h
          col = x if x > roi_x and (col == nil or x > col)
        else
          col = x if x < roi_x and (col == nil or x < col)
    else
      -- Shredder-FEN : lettre de la colonne de la tour.
      fichiers = true
      f = c\lower!\byte! - 96
      continue unless f >= 1 and f <= 8
      p = cases[dos] and cases[dos][f]
      continue unless p and p.lettre == "R" and p.couleur == couleur
      col = f
    droits[couleur][col] = true if col
  droits, fichiers

-- Champ de roque relu contre le plateau d'une partie (reprise d'une
-- sauvegarde 960) : meme interpretation que dans une FEN.
Fen.lire_droits = (champ, plateau) ->
  lire_droits (champ or ""), cases_plateau plateau

-- Description d'un texte FEN :
--   {cases, lignes, joueur, droits, fichiers, pep, demi_coups, numero}
-- `lignes` sont les huit lignes de GLYPHES attendues par `creer_plateau`
-- (lignes[1] = rangee 1), `droits` est indexe par camp puis par colonne
-- d'origine de la tour, `pep` vaut nil ou {x, y}.
Fen.analyser = (texte) ->
  return nil, "FEN vide" unless type(texte) == "string" and texte\match "%S"
  champs = [c for c in texte\gmatch "%S+"]
  return nil, "FEN incomplet : plateau et trait attendus" if #champs < 2
  rangs = [r for r in champs[1]\gmatch "[^/]+"]
  return nil, "FEN : huit rangees attendues, #{#rangs} lues" if #rangs != 8
  cases = {}
  for i, rang in ipairs rangs
    -- rangs[1] est la rangee 8, soit y = 1 dans le repere interne.
    x = 0
    ligne = {}
    for j = 1, #rang
      c = rang\sub j, j
      if c\match "%d"
        n = tonumber c
        return nil, "FEN : chiffre invalide « #{c} »" if n < 1 or n > 8
        x += n
      else
        lettre = inverses[c\upper!]
        return nil, "FEN : piece inconnue « #{c} »" unless lettre
        x += 1
        return nil, "FEN : rangee #{9 - i} trop longue" if x > 8
        ligne[x] = {lettre: c\upper!, couleur: c == c\upper! and blanc or noir}
    return nil, "FEN : rangee #{9 - i} de longueur #{x}" if x != 8
    cases[i] = ligne
  trait = champs[2]\lower!
  return nil, "FEN : trait illisible « #{champs[2]} »" unless trait == "w" or trait == "b"
  droits, fichiers = lire_droits (champs[3] or "-"), cases
  pep = nil
  if champs[4] and champs[4] != "-"
    pep = case_depuis_nom champs[4]
    return nil, "FEN : case en passant illisible « #{champs[4]} »" unless pep
  lignes = {}
  for k = 1, 8
    ligne = cases[9 - k] or {}
    texte_ligne = ""
    for x = 1, 8
      p = ligne[x]
      texte_ligne ..= if p then glyphe(p.lettre, p.couleur) else VIDE
    lignes[k] = texte_ligne
  {
    cases: cases
    lignes: lignes
    joueur: trait == "b" and noir or blanc
    droits: droits
    fichiers: fichiers
    pep: pep
    demi_coups: tonumber(champs[5]) or 0
    numero: tonumber(champs[6]) or 1
  }

-- Chaine 960 (« BBQNNRKR », lettres anglaises du dos blanc) si les DEUX
-- rangees de fond forment une disposition de depart du Chess960 (roi entre
-- les deux tours, fous de couleurs opposees, etc. — la validite exacte est
-- celle de `chaine_960_valide` dans bg_echecs) ; nil sinon.
Fen.chaine_960 = (analyse) ->
  return nil unless analyse and analyse.cases
  return nil unless analyse.cases[8] and analyse.cases[1]
  compte = {}
  chaine = ""
  for x = 1, 8
    p = analyse.cases[8][x]
    n = analyse.cases[1][x]
    return nil unless p and n and p.couleur == blanc and n.couleur == noir
    return nil unless p.lettre == n.lettre
    chaine ..= p.lettre
    compte[p.lettre] = (compte[p.lettre] or 0) + 1
  return nil unless compte.K == 1 and compte.Q == 1 and compte.R == 2
  return nil unless compte.B == 2 and compte.N == 2
  chaine

-- Chaine 960 de la disposition classique : une partie CLASSIQUE a cette
-- rangee de fond, mais une partie 960 peut aussi l'avoir (cf. `Fen.charger`).
CLASSIQUE_960 = "RNBQKBNR"

-- Pose la position decrite par `texte` sur l'instance `jeu` (bg_echecs) :
-- plateau, trait, droits de roque, prise en passant, et journal vide.
--
-- Chess960 : `opts.chess960` tranche s'il est fourni (repris d'une sauvegarde
-- ou d'une archive, seul moyen de le savoir quand la rangee de fond a ete
-- abimee). A defaut, le FEN est reconnu comme 960 s'il porte des droits en
-- Shredder-FEN (lettres de colonnes) ou une rangee de fond 960 AUTRE que la
-- classique ; la disposition classique ecrite « KQkq » reste classique (les
-- deux modes y jouent le roque de la meme facon), tandis qu'une partie 960 a
-- cette disposition s'ecrit « HAha » et se relit donc sans ambiguite.
-- `opts.chaine` fixe la chaine de depart quand le plateau ne la montre plus.
-- Renvoie vrai, ou nil et un message.
Fen.charger = (jeu, texte, opts) ->
  opts or= {}
  analyse, err = Fen.analyser texte
  return nil, err unless analyse
  chaine = Fen.chaine_960 analyse
  chess960 = opts.chess960
  if chess960 == nil
    chess960 = analyse.fichiers or (chaine != nil and chaine != CLASSIQUE_960)
  jeu.chess960 = chess960 and true or false
  jeu.chaine_960 = opts.chaine or chaine
  jeu.historique = {}
  jeu.coups_uci = {}
  jeu.joueur = analyse.joueur
  jeu.piece = nil
  jeu.depart = nil
  jeu.a_promouvoir = nil
  jeu.clics_piece = 0
  jeu.message = ""
  jeu.prise_en_passant = nil
  jeu\creer_plateau analyse.lignes
  if jeu.chess960
    jeu.droits_roque = analyse.droits
    jeu.origines_tours = {[blanc]: {}, [noir]: {}}
    for couleur in *{blanc, noir}
      dos = couleur == blanc and 8 or 1
      for x = 1, 8
        p = jeu.plateau[dos] and jeu.plateau[dos][x]
        if p and p._let == "T" and p.couleur == couleur
          insert jeu.origines_tours[couleur], x
  else
    jeu.droits_roque = nil
    jeu.origines_tours = nil
  if analyse.pep
    -- La case de la FEN est celle TRAVERSEE par le pion ; le pion vulnerable
    -- est une rangee en arriere, du cote du camp qui vient de jouer (donc de
    -- l'adversaire du trait).
    {px, py} = analyse.pep
    y_pion = analyse.joueur == noir and py - 1 or py + 1
    pion = jeu.plateau[y_pion] and jeu.plateau[y_pion][px]
    jeu.prise_en_passant = pion if pion and pion._let == "P"
  true

Fen

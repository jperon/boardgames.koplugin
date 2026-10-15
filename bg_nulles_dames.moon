-- bg_nulles_dames.moon
-- Règles de NULLE propres aux dames (internationales 10x10 et américaines 8x8),
-- indépendantes des joueurs. Module PUR (aucun require de KOReader) : testable
-- sans émulateur.
--
-- Conforme à la page FFJD « Règles du Jeu de Dames International »
-- (https://www.ffjd.fr/Web/index.php?page=reglesdujeu), section
-- « La fin de partie égale » :
--
--   1. « La fin de partie est considérée comme égale lorsque la même position
--       se représente pour la troisième fois, le même joueur ayant le trait. »
--   2. « Si, durant 25 coups, il n'y a ni déplacement de pion ni prise, la fin
--       de partie est considérée comme égale. »
--   3. « S'il n'y a plus que trois dames, deux dames et un pion, ou une dame et
--       deux pions contre une dame, la fin de partie sera considérée comme
--       égale lorsque les deux joueurs auront encore joué chacun 16 coups au
--       maximum. »
--   4. « Pour autant qu'il n'y ait pas de phase de jeu en cours, la fin de
--       partie de deux dames contre une dame, et a fortiori, de une dame contre
--       une dame, sera considérée égale. »
--
-- Interprétation des unités :
--   * « 25 coups » se comptent en DEMI-coups (un demi-coup = un coup d'un
--     joueur). Le moteur expose déjà `compteur_nulle` (demi-coups depuis la
--     dernière prise ou le dernier coup de pion) : il suffit de comparer à la
--     constante ci-dessous.
--   * « chacun 16 coups » se comptent en demi-coups de CHAQUE côté ; le suivi
--     en accumule 16 pour le camp qui a le trait, soit 32 demi-coups au total.
--
-- Contrat :
-- (initialiser le suivi par `ajouter` AVANT le premier appel — pas de
--  position de départ implicite, contrairement à bg_nulles)
--   N = NullesDames.nouveau_suivi!
--   N\ajouter cle, remet_a_zero, finale   -- `finale` : verdict de
--                                            NullesDames.finale_de_dames! à jour
--   N\nb_repetitions!
--   N\demi_coups_sans_prise!
--   N\demi_coups_finale!
--   N\raison!            -- nil | "triple" | "25coups" | "finale"
NullesDames = {}

-- Seuil de la règle des 25 coups (demi-coups sans prise ni coup de pion).
NullesDames.COUPS_SANS_PION_NI_PRISE = 25

-- Seuil des finales de dames (demi-coups de chaque camp).
NullesDames.COUPS_FINALE_DAMES = 16

-- `materiel` : {blancs: {dames: n, pions: m}, noirs: {...}}.
-- Retourne "immediate" (nulle tout de suite), "compte" (nulle après 16 coups
-- par camp) ou nil (aucune règle de finale applicable).
NullesDames.finale_de_dames = (materiel) ->
  b = materiel.blancs
  n = materiel.noirs
  total = (c) -> c.dames * 100 + c.pions
  -- Une dame contre une dame : nulle immédiate.
  if b.dames == 1 and n.dames == 1 and b.pions == 0 and n.pions == 0
    return "immediate"
  -- Deux dames contre une dame : nulle immédiate.
  if total(b) == 200 and total(n) == 100
    return "immediate"
  if total(b) == 100 and total(n) == 200
    return "immediate"
  -- Trois dames, ou deux dames et un pion, ou une dame et deux pions,
  -- contre une dame : nulle après 16 coups par camp.
  if total(n) == 100
    if total(b) == 300 or total(b) == 201 or total(b) == 102
      return "compte"
  if total(b) == 100
    if total(n) == 300 or total(n) == 201 or total(n) == 102
      return "compte"
  nil

-- Compte le matériel d'un tableau de codes (0 vide, 1/2 pions, 3/4 dames).
NullesDames.materiel = (codes, taille) ->
  blancs = {dames: 0, pions: 0}
  noirs = {dames: 0, pions: 0}
  for y = 1, taille
    row = codes[y]
    if row
      for x = 1, taille
        code = row[x]
        if code == 1
          blancs.pions += 1
        elseif code == 2
          noirs.pions += 1
        elseif code == 3
          blancs.dames += 1
        elseif code == 4
          noirs.dames += 1
  {blancs: blancs, noirs: noirs}

Suivi = {}
Suivi.__index = Suivi

-- `remet_a_zero` : le demi-coup est une prise ou un coup de pion ; il remet à
-- zéro la règle des 25 coups (et vide l'historique des clés : une position
-- antérieure à une prise ne peut plus se répéter).
-- `finale` : verdict de finale_de_dames pour la position APRÈS le demi-coup.
-- Chaque appel enregistre UN demi-coup ; `compteur` suit donc exactement les
-- demi-coups depuis la dernière prise ou le dernier coup de pion, comme le
-- `compteur_nulle` du moteur.
Suivi.ajouter = (cle, remet_a_zero, finale) =>
  if remet_a_zero
    @cles = {}
    @compteur = 0
  else
    @compteur += 1
  @cles[#@cles + 1] = cle
  if finale == "immediate"
    @finale = "immediate"
    @coups_finale = 0
  elseif finale == "compte"
    if @finale != "compte"
      @finale = "compte"
      @coups_finale = 0
    @coups_finale += 1
  else
    @finale = nil
    @coups_finale = 0
  cle

Suivi.nb_repetitions = =>
  n = #@cles
  return 0 if n == 0
  derniere = @cles[n]
  compte = 0
  for c in *@cles
    compte += 1 if c == derniere
  compte

Suivi.demi_coups_sans_prise = => @compteur

Suivi.demi_coups_finale = => @coups_finale or 0

Suivi.triple_repetition = => @nb_repetitions! >= 3

Suivi.regle_des_25_coups = => @compteur >= NullesDames.COUPS_SANS_PION_NI_PRISE

Suivi.nulle_finale = =>
  return true if @finale == "immediate"
  if @finale == "compte" and @coups_finale >= 2 * NullesDames.COUPS_FINALE_DAMES
    return true
  false

-- Verdict priorisé, le premier qui s'applique. Le moteur peut déjà avoir posé
-- un `winner` (perte) : il faut donc ne consulter le verdict que lorsque la
-- partie n'est PAS déjà finie par un gain.
Suivi.raison = =>
  return "triple" if @triple_repetition!
  return "25coups" if @regle_des_25_coups!
  return "finale" if @nulle_finale!
  nil

NullesDames.nouveau_suivi = ->
  setmetatable {cles: {}, compteur: 0, finale: nil, coups_finale: 0}, Suivi

{
  :NullesDames
}

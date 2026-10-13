-- bg_nulles.moon
-- Règles de NULLE qui ne dépendent pas des joueurs : matériel insuffisant,
-- triple répétition, règle des cinquante coups. Module PUR (aucun require
-- de KOReader), testable sans émulateur.
--
-- =========================================================================
-- Matériel insuffisant
-- =========================================================================
--   Nulles.materiel_insuffisant pieces
--     pieces = liste de {type: "K"|"Q"|"R"|"B"|"N"|"P", couleur: 1|2,
--                        case_couleur: 0|1}  -- (x+y) % 2 de la case
--   Vrai pour : roi seul contre roi ; roi + fou contre roi ; roi + cavalier
--   contre roi ; roi (+ fou(s)) contre roi (+ fou(s)) avec TOUS les fous sur
--   des cases de même couleur. Faux pour tout le reste (roi + tour, roi +
--   pion, deux cavaliers, fous de couleurs de case opposées, dame, fou +
--   cavalier…).
--
-- =========================================================================
-- Suivi des répétitions et des cinquante coups
-- =========================================================================
--   S = Nulles.nouveau_suivi!
--   S\ajouter cle, remet_a_zero   -- cle = position après le demi-coup ;
--                                   -- remet_a_zero = vrai si le demi-coup est
--                                   -- une prise ou un coup de pion
--   S\nb_repetitions!             -- occurrences de la clé la plus récente
--   S\demi_coups_sans_prise!      -- depuis la dernière prise / coup de pion
--   S\triple_repetition!          -- nb_repetitions! >= 3
--   S\cinquante_coups!            -- demi_coups_sans_prise! >= 100
--
-- Usage : initialiser le suivi par `ajouter cle_depart, faux` AVANT le premier
-- demi-coup (compteur à 0). Un demi-coup qui remet à zéro vide l'historique
-- des clés — une position antérieure à une prise ne peut plus se répéter —
-- puis y ajoute la clé courante.
Nulles = {}

Nulles.materiel_insuffisant = (pieces) ->
  return false unless pieces
  cavaliers = 0
  fous = 0
  couleur_fou = nil
  for p in *pieces
    t = p.type
    if t == "P" or t == "R" or t == "Q"
      return false
    elseif t == "N"
      cavaliers += 1
    elseif t == "B"
      fous += 1
      if couleur_fou == nil
        couleur_fou = p.case_couleur
      elseif couleur_fou != p.case_couleur
        return false
  if fous > 0
    cavaliers == 0
  else
    cavaliers <= 1

Suivi = {}
Suivi.__index = Suivi

Suivi.ajouter = (cle, remet_a_zero) =>
  if remet_a_zero
    @cles = {}
    @compteur = 0
  elseif #@cles > 0
    @compteur += 1
  @cles[#@cles + 1] = cle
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

Suivi.triple_repetition = => @nb_repetitions! >= 3

Suivi.cinquante_coups = => @compteur >= 100

Nulles.nouveau_suivi = ->
  setmetatable {cles: {}, compteur: 0}, Suivi

{
  :Nulles
}

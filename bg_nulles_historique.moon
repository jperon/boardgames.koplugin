-- bg_nulles_historique.moon
-- Verdict de NULLE (matériel insuffisant, triple répétition, règle des
-- cinquante coups) d'une partie d'échecs, calculé à partir du seul journal
-- UCI : on le rejoue sur un moteur de travail isolé (Pgn.nouveau_moteur) et on
-- alimente le suivi pur de bg_nulles. Rien d'autre n'est stocké : le journal
-- est déjà sérialisé, annulé et rechargé avec la partie.
--
--   h = Historique.nouveau!
--   Historique.verdict h, coups_uci   -- "materiel" | "triple" | "cinquante" | nil
--
-- Le rejeu est INCRÉMENTAL : si `coups_uci` prolonge exactement le journal déjà
-- traité, seuls les nouveaux coups sont appliqués ; sinon (annulation,
-- nouvelle partie, reprise, import) on repart de zéro.
--
-- Clé de position : placement des pièces, trait, droits de roque, case de
-- prise en passant. Écart assumé avec la FIDE : la case de prise en passant
-- compte dès qu'un pion vient d'avancer de deux cases, même si aucun pion
-- adverse ne peut prendre.
Pgn = require "bg_pgn"
CoupsUci = require "coups_uci"
{:Nulles} = require "bg_nulles"

-- Lettres de bg_echecs -> types de bg_nulles.
TYPES = {R: "K", D: "Q", T: "R", F: "B", C: "N", P: "P"}

-- Cases d'origine des rois et des tours {x, y} (y = 8 : rangée des blancs).
ORIGINES = {{5, 8}, {1, 8}, {8, 8}, {5, 1}, {1, 1}, {8, 1}}

Historique = {}

-- Pièces du plateau au format de Nulles.materiel_insuffisant.
Historique.pieces = (m) ->
  [{type: TYPES[p._let], couleur: p.couleur, case_couleur: (p.position[1] + p.position[2]) % 2} for p in *m\pieces!]

Historique.materiel_insuffisant = (m) ->
  Nulles.materiel_insuffisant Historique.pieces m

-- Droits de roque : roi et tours encore sur leur case d'origine et jamais
-- déplacés.
droits = (m) ->
  r = {}
  for {x, y} in *ORIGINES
    piece = m.plateau[y][x]
    libre = piece and (piece._let == "R" or piece._let == "T") and not piece\bouge!
    r[#r + 1] = libre and "1" or "0"
  table.concat r

cle = (m) ->
  pep = m.prise_en_passant
  pep = pep and pep.position and "#{pep.position[1]},#{pep.position[2]}" or "-"
  "#{m\afficher!}|#{m.joueur}|#{droits m}|#{pep}"

repartir = (h) ->
  m = Pgn.nouveau_moteur!
  m\commencer!
  suivi = Nulles.nouveau_suivi!
  suivi\ajouter cle(m), false
  h.moteur = m
  h.suivi = suivi
  h.coups = {}
  h.refuse = false

Historique.nouveau = ->
  h = {}
  repartir h
  h

prolonge = (h, coups) ->
  return false if #coups < #h.coups
  for i, c in ipairs h.coups
    return false if coups[i] != c
  true

calculer = (h, coups) ->
  repartir h unless prolonge h, coups
  return nil if h.refuse
  m = h.moteur
  for i = #h.coups + 1, #coups
    uci = coups[i]
    depart = CoupsUci.case_depuis_uci uci\sub 1, 2
    piece = depart and m.plateau[depart[2]][depart[1]]
    etait_pion = piece and piece._let == "P"
    avant = #m\pieces!
    unless Pgn.appliquer m, uci
      h.refuse = true
      return nil
    h.coups[i] = uci
    h.suivi\ajouter cle(m), (etait_pion or #m\pieces! < avant) and true or false
  if Historique.materiel_insuffisant m
    "materiel"
  elseif h.suivi\triple_repetition!
    "triple"
  elseif h.suivi\cinquante_coups!
    "cinquante"

-- Jamais d'erreur levée : un journal illisible ou refusé vaut « pas de nulle ».
Historique.verdict = (h, coups) ->
  ok, res = pcall calculer, h, coups
  ok and res or nil

{
  :Historique
}

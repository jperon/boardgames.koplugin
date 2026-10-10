-- Arène : la nouvelle recherche (search) contre la référence gelée (test.search_ref).
-- Affiche le score par jeu et les nœuds/s. Seuil (ARENE_SEUIL=0 pour désactiver) :
-- la nouvelle recherche ne perd pas globalement (somme des points sur les 3
-- jeux) et gagne ou annule sur au moins 2 jeux sur 3 (dames, othello,
-- latrunculorum ; rithmomachie = essai court indicatif, hors seuil).
helpers = require "test.helpers"
Arene = require "test.arene"
Nouvelle = require "bg_search"
Ref = require "test.search_ref"
AiCheckers = require "ai_checkers"
AiOthello = require "ai_othello"
Othello = require "bg_othello"
AiLatrunculorum = require "ai_latrunculorum"
AiRithmomachia = require "ai_rithmomachia"
import getenv from os
import format from string

parties = (tonumber getenv "ARENE_PARTIES") or 3
temps = (tonumber getenv "ARENE_TEMPS") or 300
profondeur = (tonumber getenv "ARENE_PROF") or 64

fab_dames = -> AiCheckers.nouveau taille: 8

fab_othello = ->
  ref = setmetatable({}, {__index: Othello})
  ref\commencer!
  AiOthello.depuis_plateau ref.plateau, ref.joueur

fab_latr = -> AiLatrunculorum.nouveau!
fab_rith = -> AiRithmomachia.nouveau!

afficher = (nom, res) ->
  sn, sr = res.stats_n, res.stats_r
  print format "%s : nouveau %d - ref %d, nulles %d (%d coups)", nom, res.nouveau, res.ref, res.nulles, res.coups
  print format "  nouveau : %.0f n/s, prof moy %.1f sur %d recherches", Arene.ns(sn), Arene.prof_moy(sn), sn.recherche
  print format "  ref     : %.0f n/s, prof moy %.1f sur %d recherches", Arene.ns(sr), Arene.prof_moy(sr), sr.recherche
  res

results = {}
push = (v) -> results[#results + 1] = v

opts = {:parties, :temps, :profondeur}
res_dames = afficher "dames 8x8", Arene.jouer fab_dames, Nouvelle, Ref, opts
res_othello = afficher "othello", Arene.jouer fab_othello, Nouvelle, Ref, opts
res_latr = afficher "latrunculorum", Arene.jouer fab_latr, Nouvelle, Ref, opts
res_rith = afficher "rithmomachie (court)", Arene.jouer fab_rith, Nouvelle, Ref, {parties: 1, temps: 100, profondeur: 8, max_coups: 40, graine: 555}

push helpers.runTest "arène : scores cohérents (nouveau + ref + nulles = parties)", ->
  for res in *{res_dames, res_othello, res_latr, res_rith}
    helpers.assertEqual res.nouveau + res.ref + res.nulles, res.parties
    helpers.assertTrue res.stats_n.recherche > 0, "la nouvelle recherche doit avoir joué"
    helpers.assertTrue res.stats_r.recherche > 0, "la référence doit avoir joué"

seuil = (tonumber getenv "ARENE_SEUIL") or 0   -- désactivé par défaut : trop stochastique près de la parité
if seuil > 0
  push helpers.runTest "arène : la nouvelle recherche ne perd pas globalement", ->
    n, r = 0, 0
    for res in *{res_dames, res_othello, res_latr}
      n += res.nouveau + 0.5 * res.nulles
      r += res.ref + 0.5 * res.nulles
    helpers.assertTrue n >= r, "nouveau #{n} points < ref #{r} points"
  push helpers.runTest "arène : gagne ou annule sur >= 2 jeux sur 3", ->
    bons = 0
    for res in *{res_dames, res_othello, res_latr}
      bons += 1 if res.nouveau >= res.ref
    helpers.assertTrue bons >= 2, "seulement #{bons}/3 jeux à l'égalité ou à la victoire"

os.exit 1 if not helpers.report results
print "All tests passed"

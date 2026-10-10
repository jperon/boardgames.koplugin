-- test/bench_checkers.moon
-- Banc d'essai des adaptateurs dames 8x8 : nœuds/s de bg_search à
-- profondeur fixe sur 6 positions de milieu de partie à graines fixes,
-- ancien adaptateur (oracle test.ai_checkers_ref) vs bitboards (ai_checkers).
-- Contrôle d'équivalence intégré : mêmes positions reconstruites sur les
-- deux adaptateurs, évaluation identique (tolérance zéro), hachages identiques.
--
-- Usage : moonc test/bench_checkers.moon && LUA_PATH='./?.lua;./test/?.lua;;' luajit test/bench_checkers.lua
-- BENCH_PROF=7 pour réduire la durée. GC collecté avant chaque mesure,
-- meilleure de 3 exécutions par position, échauffement des traces bg_search
-- pour chaque adaptateur avant la boucle.
import clock, getenv from os
import format from string
import concat from table
Nouveau = require "ai_checkers"
Ref = require "test.ai_checkers_ref"
Recherche = require "bg_search"

PROF = (tonumber getenv "BENCH_PROF") or 8
POSITIONS = {
  {1, 12}
  {3, 16}
  {7, 12}
  {9, 12}
  {13, 14}
  {15, 16}
}

canon = (coup) ->
  parts = {}
  parts[1] = "#{coup.depart[1]},#{coup.depart[2]}"
  for p in *coup.chemin
    parts[#parts + 1] = "[#{p[1]},#{p[2]}]"
  s = concat parts, ">"
  if #coup.prises > 0
    ps = {}
    for q in *coup.prises
      ps[#ps + 1] = "x#{q[1]},#{q[2]}"
    s ..= "/" .. concat ps, ","
  s

position = (seed, plies) ->
  math.randomseed seed
  r = Ref.nouveau taille: 8
  j = Nouveau.nouveau taille: 8
  for p = 1, plies
    cr = r\coups!
    break if #cr == 0
    coup = cr[math.random #cr]
    cs = canon coup
    em = nil
    for m in *j\coups!
      em = m if canon(m) == cs
    error "coup ref introuvable #{cs}" unless em
    r\jouer coup
    j\jouer em
  for i = 1, 64
    error "position #{seed} : case #{i} divergente" if j.c[i] != r.c[i]
  error "position #{seed} : eval divergente #{j\evaluer!} vs #{r\evaluer!}" if j\evaluer! != r\evaluer!
  error "position #{seed} : hash divergent" if j.h1 != r.h1 or j.h2 != r.h2
  {nouveau: j, ref: r}

mesure = (jeu) ->
  meilleur = nil
  for essai = 1, 3
    collectgarbage "collect"
    r = Recherche.nouveau jeu, {profondeur: PROF, temps: 1e9}
    t0 = clock!
    while true
      fini = r\avancer 1e9
      break if fini
    dt = clock! - t0
    m = {nps: r.noeuds / (dt + 1e-9), noeuds: r.noeuds, dt: dt, prof: r.profondeur_atteinte}
    meilleur = m if not meilleur or m.nps > meilleur.nps
  meilleur

echauffer = (jeu) ->
  r = Recherche.nouveau jeu, {profondeur: 4, temps: 1e9}
  while true
    fini = r\avancer 1e9
    break if fini
  nil

debit_coups = (jeu, n=20000) ->
  coups = jeu\coups!
  mv = coups[1]
  collectgarbage "collect"
  t0 = clock!
  for i = 1, n
    jeu\jouer mv
    jeu\coups!
    jeu\annuler!
  n / (clock! - t0 + 1e-9)

debit_eval = (jeu, n=100000) ->
  collectgarbage "collect"
  t0 = clock!
  for i = 1, n
    jeu\evaluer!
  n / (clock! - t0 + 1e-9)

debit_jouer = (jeu, n=200000) ->
  coups = jeu\coups!
  mv = coups[math.random #coups]
  collectgarbage "collect"
  t0 = clock!
  for i = 1, n
    jeu\jouer mv
    jeu\annuler!
  n / (clock! - t0 + 1e-9)

positions = [position(spec[1], spec[2]) for spec in *POSITIONS]
echauffer positions[1].ref
echauffer positions[1].nouveau

print format "profondeur\t%d", PROF
print "position\tgraine\tplies\tcoups\tdep\toracle_nps\tnouveau_nps\tratio"
tot_o, tot_n, tot_no, tot_nn = 0, 0, 0, 0
for i, p in ipairs positions
  m_r = mesure p.ref
  m_n = mesure p.nouveau
  nc = #(p.nouveau\coups!)
  tot_o += m_r.dt
  tot_n += m_n.dt
  tot_no += m_r.noeuds
  tot_nn += m_n.noeuds
  print format "milieu%d\t%d\t%d\t%d\t%d\t%.0f\t%.0f\t%.2fx", i, POSITIONS[i][1], POSITIONS[i][2], nc, m_r.prof, m_r.nps, m_n.nps, m_n.nps / m_r.nps
print format "TOTAL\t\t\t\t\t%.0f\t%.0f\t%.2fx", tot_no / (tot_o + 1e-9), tot_nn / (tot_n + 1e-9), (tot_nn / (tot_n + 1e-9)) / (tot_no / (tot_o + 1e-9))

p1 = positions[1].nouveau
r1 = positions[1].ref
print "\nmicro (position 1) : coups/s (pattern recherche), eval/s, jouer+annuler/s"
print format "ancien (oracle)\t%.0f\t%.0f\t%.0f", debit_coups(r1), debit_eval(r1), debit_jouer(r1)
print format "bitboards\t%.0f\t%.0f\t%.0f", debit_coups(p1), debit_eval(p1), debit_jouer(p1)

print "\nevaluation identique sur les 6 positions (tolerance zero) : OK"

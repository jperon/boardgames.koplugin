-- bench_a_un_coup.moon — micro-mesure (pas une suite de tests, pas lancée par
-- test/run.sh sans argument). Chronomètre 2000 appels de `a_un_coup!` sur une
-- position de milieu de partie, avec l'ancienne implémentation recopiée ici
-- comme référence, puis la nouvelle. Cinq tours entrelacés, médiane retenue.
Traversal = require "bg_traversal"
import floor from math
import sort from table

-- Ancienne fonction : parcours + allocation de la liste complète pour la
-- première pièce du camp au trait. Les coordonnées sont retrouvées depuis
-- l'index PLAT (XS / YS ne sont pas exportés).
ancien_a_un_coup = =>
  pp = @p_plat
  for i = 1, 100
    p = pp[i]
    if p and p.camp == @trait
      x = (i - 1) % 10 + 1
      y = floor((i - 1) / 10) + 1
      return true if #(@\coups_piece x, y) > 0
  false

alea = (graine) ->
  etat = graine
  (n) ->
    etat = (etat * 1103515245 + 12345) % 2147483648
    etat % n + 1

-- Milieu de partie : 25 coups pseudo-aléatoires sur un terrain montagneux.
jeu = Traversal.commencer {mode: "montagnes", graine: 20261124}
r = alea 99
coups_joues = 0
for i = 1, 25
  break if jeu\fin!
  cs = jeu\coups!
  break if #cs == 0
  jeu\jouer cs[r #cs]
  coups_joues += 1

ancien = ancien_a_un_coup jeu
nouveau = jeu\a_un_coup!
print "position : mode=#{jeu.mode}, graine=#{jeu.graine}, #{coups_joues} plis, trait=#{jeu\joueur!}, #{#jeu\calculer_coups!} coups"
print "resultats : ancien=#{ancien}, nouveau=#{nouveau}"

nb = 2000
-- Échauffement JIT, pour ne pas mesurer la compilation des deux chemins.
for k = 1, 200
  ancien_a_un_coup jeu
  jeu\a_un_coup!

temps_avant = {}
temps_apres = {}
for tour = 1, 5
  t0 = os.clock!
  for k = 1, nb
    ancien_a_un_coup jeu
  temps_avant[tour] = os.clock! - t0
  t0 = os.clock!
  for k = 1, nb
    jeu\a_un_coup!
  temps_apres[tour] = os.clock! - t0

sort temps_avant
sort temps_apres
avant = temps_avant[3]
apres = temps_apres[3]
print "avant (ancienne fonction) : #{string.format("%.4f", avant)} s pour #{nb} appels (medianne de 5 tours)"
print "apres (chemin rapide)     : #{string.format("%.4f", apres)} s pour #{nb} appels (medianne de 5 tours)"
print "acceleration              : x#{string.format("%.1f", avant / apres)}"

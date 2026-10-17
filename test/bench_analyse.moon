-- test/bench_analyse.moon
import clock, getenv from os
import format from string
import concat from table

faux = require "test.faux_koreader"
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: (l, h) -> {fill: (->), getWidth: -> (l or 0), getHeight: -> (h or 0), paintCircle: (->), paintRect: (->), setRotation: (->)}
}

Notation = require "bg_notation"
CheckersEngine = require "bg_checkers"
Nouveau = require "ai_checkers"
Recherche = require "bg_search"

N_LIST = {20, 40, 60}
TAILLES = {8, 10}

gen_partie = (taille, n) ->
  math.randomseed 42
  j = Nouveau.nouveau taille: taille
  journal = {}
  for p = 1, n
    liste = j\coups!
    break if #liste == 0
    coup = liste[math.random #liste]
    -- convertir en notation brute
    bruts = [Notation.nom c[1], c[2], taille, false for c in *j\vers_clics coup]
    journal[#journal + 1] = concat bruts, " "
    j\jouer coup
  {taille: taille, journal: journal}

rejeu_quadratique = (taille, journal, n) ->
  collectgarbage "collect"
  t0 = clock!
  for k = 0, math.min(n, #journal)
    jeu = CheckersEngine {board_size: taille, king_flying: (taille == 10), pawn_captures_backward: (taille == 10)}
    jeu\reset!
    for i = 1, k
      cases = {}
      for w in journal[i]\gmatch "%S+"
        cases[#cases + 1] = w
      for c in *cases
        x, y = Notation.case c, taille, taille, false
        jeu\select_piece x, y
        jeu\move x, y
  clock! - t0

rejeu_un = (taille, journal, n) ->
  collectgarbage "collect"
  jeu = CheckersEngine {board_size: taille, king_flying: (taille == 10), pawn_captures_backward: (taille == 10)}
  jeu\reset!
  t0 = clock!
  for i = 1, math.min(n, #journal)
    cases = {}
    for w in journal[i]\gmatch "%S+"
      cases[#cases + 1] = w
    for c in *cases
      x, y = Notation.case c, taille, taille, false
      jeu\select_piece x, y
      jeu\move x, y
  clock! - t0

mesure_search = (taille, journal, n, prof) ->
  collectgarbage "collect"
  -- reconstruire position courante par position en rejouant
  j = Nouveau.nouveau taille: taille
  t0 = clock!
  meilleurs = 0
  for k = 0, math.min(n, #journal)
    -- rejouer depuis debut pour position k
    j2 = Nouveau.nouveau taille: taille
    for i = 1, k
      -- trouver coup correspondant
      -- on rejoue via adapter : on a besoin du coup objet ; regenere
      nil
    -- mesure search sur position courante = position initiale (approx)
    r = Recherche.nouveau j, {profondeur: prof, temps: 1e9}
    while true
      fini, c = r\avancer 1e9
      break if fini
  dt = clock! - t0
  {dt: dt, meilleurs: meilleurs}

for taille in *TAILLES
  partie = gen_partie taille, 60
  journal = partie.journal
  for n in *N_LIST
    rq = rejeu_quadratique taille, journal, n
    ru = rejeu_un taille, journal, n
    print format "taille=%d n=%d rejeu_quad=%.4f rejeu_un=%.4f", taille, n, rq, ru
print "DONE"

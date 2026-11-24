-- test/mesure_rejouer_rithmomachia.moon
-- Script de mesure HORS suite de tests : compare `def.rejouer` (decodeur
-- direct) avec l'ancienne implementation (enumeration de `coups_complets!`
-- pour CHAQUE coup du journal), sur une partie deterministe de 65+ coups avec
-- captures, rejouee trois fois de suite.
--
-- Compilation et execution :
--   moonc test/mesure_rejouer_rithmomachia.moon
--   LUA_PATH='./?.lua;;' luajit test/mesure_rejouer_rithmomachia.lua
require "test.helpers"
faux = require "test.faux_koreader"

package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ffi/blitbuffer"] = {COLOR_WHITE: 0, COLOR_BLACK: 1, COLOR_GRAY_E: 2}

Rithmo = require "board_games_rithmomachia"
Moteur = require "ai_rithmomachia"
V = require "victoires_ui"
S = Rithmo.S
def = Rithmo.def
import floor, random from math

partie_neuve = ->
  S.victoires = {bonis: {seuil: 1000000}}
  S.nul_apres = 10000
  S.jeu = Moteur.nouveau {victoires: S.victoires, nul_apres: S.nul_apres}
  S.journal = {}
  S.coups_joues = 0
  S.sauvegarde_finie = false

-- Ancienne implementation, recopiee telle quelle (hors `vider_selection!`,
-- simple remise a zero de l'interface, sans effet sur la position). Le codage
-- local du module a ete remplace par son equivalent du moteur.
rejouer_avant = (liste) ->
  v = S.victoires or V.defaut!
  S.jeu = Moteur.nouveau {victoires: v, nul_apres: S.nul_apres or 100}
  S.victoires = v
  S.journal = {}
  S.coups_joues = 0
  S.sauvegarde_finie = false
  S.jeu.sans_verification = false
  for codage in *(liste or {})
    trouve = nil
    for c in *S.jeu\coups_complets!
      if (Moteur.codage_coup c) == codage
        trouve = c
        break
    if not trouve and codage\find(">", 1, true)
      c = Moteur.decodage_coup codage
      trouve = c if c and S.jeu\coup_legal c
    return false unless trouve
    S.jeu\jouer trouve
    S.journal[#S.journal + 1] = codage
    S.coups_joues += 1
  true

-- Partie de reference : 65 coups, prises preferées, graine fixe.
partie_neuve!
random 20261124
prises = 0
for tour = 1, 200
  break if #S.journal >= 65 and prises >= 5
  l = S.jeu\coups_complets!
  break if #l == 0 or S.jeu\vainqueur! != nil
  avec_prise = [c for c in *l when #c.victimes > 0 or #c.victimes_avant > 0]
  c = if #avec_prise > 0
    avec_prise[floor(random! * #avec_prise) + 1]
  else
    l[floor(random! * #l) + 1]
  prises += 1 if #c.victimes > 0 or #c.victimes_avant > 0
  def.appliquer_coup_machine c, nil
journal = [k for k in *S.journal]
attendu = S.jeu\exporter!
devant = [k for k in *journal when k\find(">", 1, true)]

-- Trois essais alternes (echauffement + mediane), avec verification que les
-- deux versions redonnent la position de depart.
mesurer = (fonction) ->
  debut = os.clock!
  for _ = 1, 3
    error "rejouer a refuse la partie" unless fonction journal
    error "position differente apres rejouer" unless S.jeu\exporter! == attendu
  (os.clock! - debut) / 3

rejouer_avant journal
temps_avant = {}
temps_apres = {}
for essai = 1, 3
  if essai % 2 == 1
    temps_avant[#temps_avant + 1] = mesurer rejouer_avant
    temps_apres[#temps_apres + 1] = mesurer def.rejouer
  else
    temps_apres[#temps_apres + 1] = mesurer def.rejouer
    temps_avant[#temps_avant + 1] = mesurer rejouer_avant

table.sort temps_avant
table.sort temps_apres
avant = temps_avant[2]
apres = temps_apres[2]
print "Partie de #{#journal} coups, #{prises} prises, #{#devant} captures AVANT (relais)"
print "Ancien rejouer (enumeration) : #{string.format "%.3f", avant} s (mediane de 3)"
print "Nouveau rejouer (decodage)   : #{string.format "%.3f", apres} s (mediane de 3)"
print "Acceleration : #{string.format "%.1f", avant / apres} x"

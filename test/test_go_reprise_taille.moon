-- test/test_go_reprise_taille.moon
-- Reprise d'une partie de Go ARCHIVEE dont la taille differe du goban courant
-- (lot 6) : `Taille` survit a `bg_partie.serialiser`, la base passe la config
-- a `def.rejouer`, le Go recale le goban sur la taille de l'archive et fait
-- reconstruire l'interface ; taille absente (archives anciennes) = comportement
-- historique, taille invalide = refus propre sans toucher a la partie en
-- cours.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

results = {}
push = (v) -> results[#results + 1] = v

package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/spinwidget"] = faux.widget!
package.loaded["ui/widget/textviewer"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  new: (l, h) -> {
    fill: (->)
    getWidth: -> (l or 0)
    getHeight: -> (h or 0)
    paintCircle: (->)
    paintRect: (->)
    setRotation: (->)
  }
}

Reglages = require("bg_ouverture").Reglages
store = {}
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"

Notation = require "bg_notation"
Plateau = require("bg_plateau").BasePlateau
Historique = require("bg_historique").Historique
Partie = require "bg_partie"
jeu = require "bg_go"
Go = require "board_games_go"
def = Go.def

-- Base factice STRICTE : methodsappelees avec `\`, premier argument `soi`.
base_factice = ->
  base = {}
  base.appels = {}
  compter = (cle) -> base.appels[cle] = (base.appels[cle] or 0) + 1
  methode = (cle) ->
    (soi, ...) ->
      assert soi == base, "#{cle} appelé sans self (appel écrit avec un point ?)"
      compter cle
      true
  base._recalculer = methode "recalculer"
  base.init_gestes = methode "gestes"
  base._maj_barre = methode "barre"
  base.sauver = methode "sauver"
  base.redessiner = methode "redessiner"
  base

-- Base reelle pour `reprendre` : seule `appliquer_config` est doublee (elle
-- redessine, sauvegarde et relance un eventuel tour de machine : hors sujet).
base_avec_reprise = ->
  base = base_factice!
  base = setmetatable base, {__index: Plateau}
  base.def = def
  base.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  base.historique = Historique.nouveau!
  base.machine_reflechit = false
  base._recu = nil
  base.appliquer_config = (soi, cfg, reset) ->
    assert soi == base, "appliquer_config appelé sans self"
    base._recu = {cfg: cfg, reset: reset}
    true
  base

-- Joue quelques coups legaux sur un goban de la taille demandee.
jouer = (n, taille) ->
  -- Le komi fait partie de la partie : l'instantane de reference porte le
  -- meme komi que celui que `def.rejouer` remettra depuis l'archive.
  jeu\commencer taille, Go.komi_courant!
  cases = {{5, 5}, {5, 6}, {6, 6}, {6, 5}, {7, 5}, {7, 6}}
  for i = 1, n
    def.tap cases[i][1], cases[i][2]
  jeu\exporter!

-- ===========================================================================
-- 1) bg_partie : l'en-tete Taille survit a l'aller-retour
-- ===========================================================================

push helpers.runTest "archive : Taille survit a serialiser/parser", ->
  p = Partie.nouvelle {
    jeu: "go"
    resultat: "*"
    config: {machine: false, joueur: 1, niveau: 5, taille: 13}
    coups: {"ee", "fe"}
  }
  texte = Partie.serialiser p
  r = Partie.parser texte
  helpers.assertTrue type(r) == "table", "l'archive se relit"
  helpers.assertEqual r.config.taille, 13, "la taille est conservee"
  helpers.assertEqual r.config.joueur, 1, "les autres config restent lues"
  helpers.assertEqual #r.coups, 2, "les coups sont relus"

push helpers.runTest "archive : une partie SANS taille sérialise octet pour octet", ->
  p = Partie.nouvelle {
    jeu: "go"
    date: "20261013-145201"
    blancs: "Humain"
    noirs: "Machine"
    resultat: "1-0"
    config: {machine: true, joueur: 2, niveau: 5}
    coups: {"ee", "fe"}
  }
  attendu = table.concat {
    "[Jeu \"go\"]"
    "[Date \"20261013-145201\"]"
    "[Blancs \"Humain\"]"
    "[Noirs \"Machine\"]"
    "[Resultat \"1-0\"]"
    "[Machine \"1\"]"
    "[Joueur \"2\"]"
    "[Niveau \"5\"]"
    "Coups ee|fe"
  }, "\n"
  helpers.assertEqual Partie.serialiser(p), attendu, "texte inchange"
  -- Et l'archive relue NE porte aucune taille.
  helpers.assertEqual Partie.parser(attendu).config.taille, nil, "pas de taille"

push helpers.runTest "archive : un fichier ancien sans en-tête Taille se relit", ->
  ancien = "[Jeu \"go\"]\n[Resultat \"*\"]\nCoups ee"
  r = Partie.parser ancien
  helpers.assertTrue type(r) == "table", "l'archive ancienne se lit toujours"
  helpers.assertEqual r.config.taille, nil, "taille absente"

-- ===========================================================================
-- 2) Reprise avec changement de taille
-- ===========================================================================

push helpers.runTest "reprise : un 13x13 archivé se rejoue sur un goban 9x9", ->
  Go.appliquer_taille base_factice!, 9
  etat = jouer 4, 13
  taille_avant = def.colonnes
  helpers.assertEqual taille_avant, 9, "le goban courant est 9x9"
  p = Partie.nouvelle {jeu: "go", config: {taille: 13}, coups: jeu\coups!}
  base = base_avec_reprise!
  ok, err = base\reprendre p
  helpers.assertTrue ok, "reprise acceptee (#{tostring err})"
  helpers.assertEqual def.colonnes, 13, "goban 13x13"
  helpers.assertEqual def.lignes, 13, "goban 13x13"
  helpers.assertEqual jeu.taille, 13, "moteur en 13x13"
  helpers.assertEqual #jeu.journal, 4, "journal repris"
  helpers.assertEqual jeu\exporter!, etat, "plateau et journal de la partie"
  helpers.assertEqual base.appels.recalculer, 1, "tampon/disposition recalcules"
  helpers.assertEqual base.appels.gestes, 1, "gestes reconstruits"
  helpers.assertTrue base.appels.barre >= 1, "barre reconstruite"

push helpers.runTest "reprise : un 9x9 archivé se rejoue sur un goban 19x19", ->
  etat = jouer 3, 9
  base = base_avec_reprise!
  p = Partie.nouvelle {jeu: "go", config: {taille: 9}, coups: jeu\coups!}
  -- Le goban courant est 13 apres le test precedent : on repart de 19.
  Go.appliquer_taille base_factice!, 19
  helpers.assertEqual def.colonnes, 19, "goban courant 19x19"
  ok, err = base\reprendre p
  helpers.assertTrue ok, "reprise acceptee (#{tostring err})"
  helpers.assertEqual def.colonnes, 9, "goban 9x9"
  helpers.assertEqual jeu\exporter!, etat, "plateau et journal de la partie"

push helpers.runTest "reprise : archive SANS taille -> goban courant, rien de neuf", ->
  Go.appliquer_taille base_factice!, 13
  etat = jouer 2, 13
  base = base_avec_reprise!
  p = Partie.nouvelle {jeu: "go", config: {machine: false}, coups: jeu\coups!}
  ok, err = base\reprendre p
  helpers.assertTrue ok, "reprise acceptee (#{tostring err})"
  helpers.assertEqual def.colonnes, 13, "la taille courante est conservee"
  helpers.assertEqual base.appels.recalculer, nil, "aucune reconstruction"
  helpers.assertEqual jeu\exporter!, etat, "partie rejouee"

push helpers.runTest "reprise : taille INVALIDE -> refus propre, partie en cours intacte", ->
  Go.appliquer_taille base_factice!, 9
  etat = jouer 3, 9
  for _, taille in ipairs {7, "x"}
    base = base_avec_reprise!
    p = Partie.nouvelle {jeu: "go", config: {taille: taille}, coups: jeu\coups!}
    ok, err = base\reprendre p
    helpers.assertFalse ok, "reprise refusee (taille #{tostring taille})"
    helpers.assertTrue type(err) == "string" and #err > 0, "message d'erreur"
    helpers.assertEqual def.colonnes, 9, "goban inchange"
    helpers.assertEqual jeu\exporter!, etat, "partie en cours intacte"
    helpers.assertEqual base.appels.recalculer, nil, "aucune reconstruction"

push helpers.runTest "reprise : taille invalide en texte ('x13') -> refus", ->
  Go.appliquer_taille base_factice!, 9
  etat = jouer 2, 9
  base = base_avec_reprise!
  p = Partie.nouvelle {jeu: "go", config: {taille: "x13"}, coups: jeu\coups!}
  ok, err = base\reprendre p
  helpers.assertFalse ok, "reprise refusee"
  helpers.assertEqual def.colonnes, 9, "goban inchange"
  helpers.assertEqual jeu\exporter!, etat, "partie en cours intacte"

push helpers.runTest "reprise : coup illegal sur la taille de l'archive -> goban restaure", ->
  Go.appliquer_taille base_factice!, 9
  etat = jouer 3, 9
  base = base_avec_reprise!
  -- Coups illegaux a cette taille (intersections hors goban 13).
  p = Partie.nouvelle {jeu: "go", config: {taille: 13}, coups: {"tt", "tt"}}
  ok, err = base\reprendre p
  helpers.assertFalse ok, "reprise refusee"
  helpers.assertEqual def.colonnes, 9, "goban restaure"
  helpers.assertEqual jeu\exporter!, etat, "partie en cours intacte"

push helpers.runTest "archive : une partie du jeu Go porte sa taille", ->
  base = base_avec_reprise!
  Go.appliquer_taille base_factice!, 13
  etat = jouer 2, 13
  p = base\partie_courante!
  helpers.assertEqual p.config.taille, 13, "la taille est archivee"
  r = Partie.parser Partie.serialiser(p)
  helpers.assertEqual r.config.taille, 13, "et elle survit au fichier"
  helpers.assertEqual Notation.joindre(r.coups), Notation.joindre(jeu\coups!), "coups archives"
  Go.appliquer_taille base_factice!, 9

helpers.report results

os.exit 1 if not helpers.report results
print "All tests passed"

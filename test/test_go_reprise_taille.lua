local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/widget/textboxwidget"].setText = function() end
package.loaded["ui/widget/overlapgroup"] = faux.widget()
package.loaded["ui/widget/spinwidget"] = faux.widget()
package.loaded["ui/widget/textviewer"] = faux.widget()
package.loaded["ui/geometry"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/gesturerange"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  new = function(l, h)
    return {
      fill = (function() end),
      getWidth = function()
        return (l or 0)
      end,
      getHeight = function()
        return (h or 0)
      end,
      paintCircle = (function() end),
      paintRect = (function() end),
      setRotation = (function() end)
    }
  end
}
local Reglages = require("bg_ouverture").Reglages
local store = { }
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = function(chemin)
  local _update_0 = chemin
  store[_update_0] = store[_update_0] or { }
  local d = store[chemin]
  return {
    readSetting = function(_, cle)
      return d[cle]
    end,
    saveSetting = function(_, cle, v)
      d[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
os.execute("mkdir -p tests/tmp")
local Notation = require("bg_notation")
local Plateau = require("bg_plateau").BasePlateau
local Historique = require("bg_historique").Historique
local Partie = require("bg_partie")
local jeu = require("bg_go")
local Go = require("board_games_go")
local def = Go.def
local base_factice
base_factice = function()
  local base = { }
  base.appels = { }
  local compter
  compter = function(cle)
    base.appels[cle] = (base.appels[cle] or 0) + 1
  end
  local methode
  methode = function(cle)
    return function(soi, ...)
      assert(soi == base, tostring(cle) .. " appelé sans self (appel écrit avec un point ?)")
      compter(cle)
      return true
    end
  end
  base._recalculer = methode("recalculer")
  base.init_gestes = methode("gestes")
  base._maj_barre = methode("barre")
  base.sauver = methode("sauver")
  base.redessiner = methode("redessiner")
  return base
end
local base_avec_reprise
base_avec_reprise = function()
  local base = base_factice()
  base = setmetatable(base, {
    __index = Plateau
  })
  base.def = def
  base.config = {
    machine = false,
    joueur = 1,
    niveau = 5,
    delai = 0.3
  }
  base.historique = Historique.nouveau()
  base.machine_reflechit = false
  base._recu = nil
  base.appliquer_config = function(soi, cfg, reset)
    assert(soi == base, "appliquer_config appelé sans self")
    base._recu = {
      cfg = cfg,
      reset = reset
    }
    return true
  end
  return base
end
local jouer
jouer = function(n, taille)
  jeu:commencer(taille, Go.komi_courant())
  local cases = {
    {
      5,
      5
    },
    {
      5,
      6
    },
    {
      6,
      6
    },
    {
      6,
      5
    },
    {
      7,
      5
    },
    {
      7,
      6
    }
  }
  for i = 1, n do
    def.tap(cases[i][1], cases[i][2])
  end
  return jeu:exporter()
end
push(helpers.runTest("archive : Taille survit a serialiser/parser", function()
  local p = Partie.nouvelle({
    jeu = "go",
    resultat = "*",
    config = {
      machine = false,
      joueur = 1,
      niveau = 5,
      taille = 13
    },
    coups = {
      "ee",
      "fe"
    }
  })
  local texte = Partie.serialiser(p)
  local r = Partie.parser(texte)
  helpers.assertTrue(type(r) == "table", "l'archive se relit")
  helpers.assertEqual(r.config.taille, 13, "la taille est conservee")
  helpers.assertEqual(r.config.joueur, 1, "les autres config restent lues")
  return helpers.assertEqual(#r.coups, 2, "les coups sont relus")
end))
push(helpers.runTest("archive : une partie SANS taille sérialise octet pour octet", function()
  local p = Partie.nouvelle({
    jeu = "go",
    date = "20261013-145201",
    blancs = "Humain",
    noirs = "Machine",
    resultat = "1-0",
    config = {
      machine = true,
      joueur = 2,
      niveau = 5
    },
    coups = {
      "ee",
      "fe"
    }
  })
  local attendu = table.concat({
    "[Jeu \"go\"]",
    "[Date \"20261013-145201\"]",
    "[Blancs \"Humain\"]",
    "[Noirs \"Machine\"]",
    "[Resultat \"1-0\"]",
    "[Machine \"1\"]",
    "[Joueur \"2\"]",
    "[Niveau \"5\"]",
    "Coups ee|fe"
  }, "\n")
  helpers.assertEqual(Partie.serialiser(p), attendu, "texte inchange")
  return helpers.assertEqual(Partie.parser(attendu).config.taille, nil, "pas de taille")
end))
push(helpers.runTest("archive : un fichier ancien sans en-tête Taille se relit", function()
  local ancien = "[Jeu \"go\"]\n[Resultat \"*\"]\nCoups ee"
  local r = Partie.parser(ancien)
  helpers.assertTrue(type(r) == "table", "l'archive ancienne se lit toujours")
  return helpers.assertEqual(r.config.taille, nil, "taille absente")
end))
push(helpers.runTest("reprise : un 13x13 archivé se rejoue sur un goban 9x9", function()
  Go.appliquer_taille(base_factice(), 9)
  local etat = jouer(4, 13)
  local taille_avant = def.colonnes
  helpers.assertEqual(taille_avant, 9, "le goban courant est 9x9")
  local p = Partie.nouvelle({
    jeu = "go",
    config = {
      taille = 13
    },
    coups = jeu:coups()
  })
  local base = base_avec_reprise()
  local ok, err = base:reprendre(p)
  helpers.assertTrue(ok, "reprise acceptee (" .. tostring(tostring(err)) .. ")")
  helpers.assertEqual(def.colonnes, 13, "goban 13x13")
  helpers.assertEqual(def.lignes, 13, "goban 13x13")
  helpers.assertEqual(jeu.taille, 13, "moteur en 13x13")
  helpers.assertEqual(#jeu.journal, 4, "journal repris")
  helpers.assertEqual(jeu:exporter(), etat, "plateau et journal de la partie")
  helpers.assertEqual(base.appels.recalculer, 1, "tampon/disposition recalcules")
  helpers.assertEqual(base.appels.gestes, 1, "gestes reconstruits")
  return helpers.assertTrue(base.appels.barre >= 1, "barre reconstruite")
end))
push(helpers.runTest("reprise : un 9x9 archivé se rejoue sur un goban 19x19", function()
  local etat = jouer(3, 9)
  local base = base_avec_reprise()
  local p = Partie.nouvelle({
    jeu = "go",
    config = {
      taille = 9
    },
    coups = jeu:coups()
  })
  Go.appliquer_taille(base_factice(), 19)
  helpers.assertEqual(def.colonnes, 19, "goban courant 19x19")
  local ok, err = base:reprendre(p)
  helpers.assertTrue(ok, "reprise acceptee (" .. tostring(tostring(err)) .. ")")
  helpers.assertEqual(def.colonnes, 9, "goban 9x9")
  return helpers.assertEqual(jeu:exporter(), etat, "plateau et journal de la partie")
end))
push(helpers.runTest("reprise : archive SANS taille -> goban courant, rien de neuf", function()
  Go.appliquer_taille(base_factice(), 13)
  local etat = jouer(2, 13)
  local base = base_avec_reprise()
  local p = Partie.nouvelle({
    jeu = "go",
    config = {
      machine = false
    },
    coups = jeu:coups()
  })
  local ok, err = base:reprendre(p)
  helpers.assertTrue(ok, "reprise acceptee (" .. tostring(tostring(err)) .. ")")
  helpers.assertEqual(def.colonnes, 13, "la taille courante est conservee")
  helpers.assertEqual(base.appels.recalculer, nil, "aucune reconstruction")
  return helpers.assertEqual(jeu:exporter(), etat, "partie rejouee")
end))
push(helpers.runTest("reprise : taille INVALIDE -> refus propre, partie en cours intacte", function()
  Go.appliquer_taille(base_factice(), 9)
  local etat = jouer(3, 9)
  for _, taille in ipairs({
    7,
    "x"
  }) do
    local base = base_avec_reprise()
    local p = Partie.nouvelle({
      jeu = "go",
      config = {
        taille = taille
      },
      coups = jeu:coups()
    })
    local ok, err = base:reprendre(p)
    helpers.assertFalse(ok, "reprise refusee (taille " .. tostring(tostring(taille)) .. ")")
    helpers.assertTrue(type(err) == "string" and #err > 0, "message d'erreur")
    helpers.assertEqual(def.colonnes, 9, "goban inchange")
    helpers.assertEqual(jeu:exporter(), etat, "partie en cours intacte")
    helpers.assertEqual(base.appels.recalculer, nil, "aucune reconstruction")
  end
end))
push(helpers.runTest("reprise : taille invalide en texte ('x13') -> refus", function()
  Go.appliquer_taille(base_factice(), 9)
  local etat = jouer(2, 9)
  local base = base_avec_reprise()
  local p = Partie.nouvelle({
    jeu = "go",
    config = {
      taille = "x13"
    },
    coups = jeu:coups()
  })
  local ok, err = base:reprendre(p)
  helpers.assertFalse(ok, "reprise refusee")
  helpers.assertEqual(def.colonnes, 9, "goban inchange")
  return helpers.assertEqual(jeu:exporter(), etat, "partie en cours intacte")
end))
push(helpers.runTest("reprise : coup illegal sur la taille de l'archive -> goban restaure", function()
  Go.appliquer_taille(base_factice(), 9)
  local etat = jouer(3, 9)
  local base = base_avec_reprise()
  local p = Partie.nouvelle({
    jeu = "go",
    config = {
      taille = 13
    },
    coups = {
      "tt",
      "tt"
    }
  })
  local ok, err = base:reprendre(p)
  helpers.assertFalse(ok, "reprise refusee")
  helpers.assertEqual(def.colonnes, 9, "goban restaure")
  return helpers.assertEqual(jeu:exporter(), etat, "partie en cours intacte")
end))
push(helpers.runTest("archive : une partie du jeu Go porte sa taille", function()
  local base = base_avec_reprise()
  Go.appliquer_taille(base_factice(), 13)
  local etat = jouer(2, 13)
  local p = base:partie_courante()
  helpers.assertEqual(p.config.taille, 13, "la taille est archivee")
  local r = Partie.parser(Partie.serialiser(p))
  helpers.assertEqual(r.config.taille, 13, "et elle survit au fichier")
  helpers.assertEqual(Notation.joindre(r.coups), Notation.joindre(jeu:coups()), "coups archives")
  return Go.appliquer_taille(base_factice(), 9)
end))
helpers.report(results)
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

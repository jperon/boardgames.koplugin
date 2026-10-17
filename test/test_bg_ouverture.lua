local helpers = require("test.helpers")
local B = require("bg_ouverture")
local Ouverture = B.Ouverture
local Reglages = B.Reglages
local ELO = Ouverture.echelle_elo
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("choisir : sauvegarde absente -> nouvelle humaine", function()
  local r = Ouverture.choisir({
    existe = false,
    finie = false,
    config = nil,
    defauts = {
      niveau = 7
    }
  })
  helpers.assertEqual(r.mode, "nouvelle_humaine", "mode")
  helpers.assertEqual(r.config.machine, false, "humain contre humain")
  helpers.assertEqual(r.config.joueur, 1, "joueur premier")
  return helpers.assertEqual(r.config.niveau, 7, "niveau repris des défauts")
end))
push(helpers.runTest("choisir : sauvegarde absente sans défauts -> niveau 5", function()
  local r = Ouverture.choisir({
    existe = false
  })
  helpers.assertEqual(r.mode, "nouvelle_humaine")
  return helpers.assertEqual(r.config.niveau, 5)
end))
push(helpers.runTest("choisir : présente non finie (deux joueurs) -> reprendre, config identique", function()
  local cfg = {
    machine = false,
    joueur = 2,
    niveau = 3
  }
  local r = Ouverture.choisir({
    existe = true,
    finie = false,
    config = cfg,
    defauts = {
      niveau = 9
    }
  })
  helpers.assertEqual(r.mode, "reprendre")
  return helpers.assertTrue(r.config == cfg, "la config rendue est celle fournie")
end))
push(helpers.runTest("choisir : présente non finie contre machine avec config -> reprendre", function()
  local cfg = {
    machine = true,
    joueur = 2,
    niveau = 9
  }
  local r = Ouverture.choisir({
    existe = true,
    finie = false,
    config = cfg,
    defauts = { }
  })
  helpers.assertEqual(r.mode, "reprendre")
  helpers.assertEqual(r.config.machine, true)
  helpers.assertEqual(r.config.joueur, 2)
  return helpers.assertEqual(r.config.niveau, 9)
end))
push(helpers.runTest("choisir : présente finie -> nouvelle humaine", function()
  local cfg = {
    machine = true,
    joueur = 2,
    niveau = 9
  }
  local r = Ouverture.choisir({
    existe = true,
    finie = true,
    config = cfg,
    defauts = {
      niveau = 4
    }
  })
  helpers.assertEqual(r.mode, "nouvelle_humaine")
  helpers.assertEqual(r.config.machine, false)
  helpers.assertEqual(r.config.joueur, 1)
  return helpers.assertEqual(r.config.niveau, 4)
end))
push(helpers.runTest("doit_confirmer : aucun coup joué -> faux", function()
  helpers.assertFalse(Ouverture.doit_confirmer({
    coups_joues = 0,
    finie = false
  }))
  return helpers.assertFalse(Ouverture.doit_confirmer({
    finie = false
  }))
end))
push(helpers.runTest("doit_confirmer : coups joués et non finie -> vrai", function()
  return helpers.assertTrue(Ouverture.doit_confirmer({
    coups_joues = 1,
    finie = false
  }))
end))
push(helpers.runTest("doit_confirmer : coups joués mais finie -> faux", function()
  return helpers.assertFalse(Ouverture.doit_confirmer({
    coups_joues = 12,
    finie = true
  }))
end))
local faux_stores = { }
local faux_open
faux_open = function(chemin)
  local _update_0 = chemin
  faux_stores[_update_0] = faux_stores[_update_0] or { }
  local data = faux_stores[chemin]
  return {
    readSetting = function(_, cle)
      return data[cle]
    end,
    saveSetting = function(_, cle, v)
      data[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
Reglages.data_dir = "/tmp/bg_test_reglages"
Reglages.new_settings = faux_open
push(helpers.runTest("Reglages.chemin : <datadir>/bg_reglages_<jeu>.lua", function()
  helpers.assertEqual(Reglages.chemin("othello"), "/tmp/bg_test_reglages/bg_reglages_othello.lua")
  return helpers.assertEqual(Reglages.chemin("checkers"), "/tmp/bg_test_reglages/bg_reglages_checkers.lua")
end))
push(helpers.runTest("Reglages.charger : défauts si aucun réglage mémorisé", function()
  local r = Reglages.charger("jeu_sans_reglages")
  helpers.assertEqual(r.niveau, 5)
  helpers.assertEqual(r.joueur, 1)
  return helpers.assertEqual(r.victoires, nil)
end))
push(helpers.runTest("Reglages.sauver puis charger : niveau et couleur mémorisés", function()
  Reglages.sauver("othello", {
    niveau = 8,
    joueur = 2
  })
  local r = Reglages.charger("othello")
  helpers.assertEqual(r.niveau, 8)
  return helpers.assertEqual(r.joueur, 2)
end))
push(helpers.runTest("Reglages.sauver puis charger : victoires optionnelles mémorisées", function()
  Reglages.sauver("checkers", {
    niveau = 6,
    joueur = 1,
    victoires = 3
  })
  local r = Reglages.charger("checkers")
  helpers.assertEqual(r.niveau, 6)
  helpers.assertEqual(r.joueur, 1)
  return helpers.assertEqual(r.victoires, 3)
end))
push(helpers.runTest("un_joueur : défaut à deux joueurs", function()
  local r = Reglages.charger("jeu_sans_unjoueur")
  helpers.assertEqual(r.un_joueur, false)
  return helpers.assertEqual(Reglages.defauts.un_joueur, false)
end))
push(helpers.runTest("couleur : défaut « blancs », valeursmallocées", function()
  local r = Reglages.charger("jeu_sans_couleur")
  helpers.assertEqual(r.couleur, "blancs")
  helpers.assertEqual(Reglages.defauts.couleur, "blancs")
  faux_stores[Reglages.chemin("jeu_couleur_bidon")] = {
    couleur = "violet"
  }
  return helpers.assertEqual(Reglages.charger("jeu_couleur_bidon").couleur, "blancs", "valeur inconnue -> blancs")
end))
push(helpers.runTest("un_joueur / couleur : sauver puis recharger", function()
  Reglages.sauver("dames_uj", {
    un_joueur = true,
    couleur = "hasard"
  })
  local r = Reglages.charger("dames_uj")
  helpers.assertEqual(r.un_joueur, true)
  helpers.assertEqual(r.couleur, "hasard")
  Reglages.sauver("dames_uj", {
    un_joueur = false
  })
  helpers.assertEqual(Reglages.charger("dames_uj").un_joueur, false, "décoché mémorisé")
  return helpers.assertEqual(Reglages.charger("dames_uj").couleur, "hasard", "la couleur est préservée")
end))
push(helpers.runTest("aide : défaut désactivé pour les deux joueurs", function()
  local r = Reglages.charger("jeu_sans_aide")
  helpers.assertEqual(r.aide.j1, false)
  return helpers.assertEqual(r.aide.j2, false)
end))
push(helpers.runTest("aide : défaut de Reglages.defauts documented", function()
  helpers.assertEqual(Reglages.defauts.aide.j1, false)
  return helpers.assertEqual(Reglages.defauts.aide.j2, false)
end))
push(helpers.runTest("aide : valeur non-table mémorisée -> faux/faux", function()
  faux_stores[Reglages.chemin("jeu_aide_bidon")] = {
    aide = 7
  }
  local r = Reglages.charger("jeu_aide_bidon")
  helpers.assertEqual(r.aide.j1, false)
  return helpers.assertEqual(r.aide.j2, false)
end))
push(helpers.runTest("aide : sauver puis recharger -> valeurs conservées par joueur", function()
  Reglages.sauver("dames", {
    aide = {
      j1 = true,
      j2 = false
    }
  })
  local r = Reglages.charger("dames")
  helpers.assertEqual(r.aide.j1, true)
  helpers.assertEqual(r.aide.j2, false)
  Reglages.sauver("dames", {
    aide = {
      j1 = false,
      j2 = true
    }
  })
  r = Reglages.charger("dames")
  helpers.assertEqual(r.aide.j1, false)
  return helpers.assertEqual(r.aide.j2, true)
end))
push(helpers.runTest("aide : sauver le niveau seul ne perd pas l'option", function()
  Reglages.sauver("echecs", {
    aide = {
      j1 = true,
      j2 = true
    }
  })
  Reglages.sauver("echecs", {
    niveau = 7,
    joueur = 2
  })
  local r = Reglages.charger("echecs")
  helpers.assertEqual(r.niveau, 7)
  helpers.assertEqual(r.joueur, 2)
  helpers.assertEqual(r.aide.j1, true)
  return helpers.assertEqual(r.aide.j2, true)
end))
push(helpers.runTest("aide : la table retournée est neuve (pas de partage)", function()
  Reglages.sauver("latrunculorum", {
    aide = {
      j1 = false,
      j2 = false
    }
  })
  local a = Reglages.charger("latrunculorum")
  a.aide.j1 = true
  local b = Reglages.charger("latrunculorum")
  return helpers.assertEqual(b.aide.j1, false, "la modification ne s'écrit pas dans le défaut")
end))
push(helpers.runTest("réglements : Reglages.charger avec échelle normalise le niveau", function()
  Reglages.sauver("elo_a", {
    niveau = 5
  })
  helpers.assertEqual(Reglages.charger("elo_a").niveau, 5, "sans échelle : valeur conservée telle quelle")
  helpers.assertEqual(Reglages.charger("elo_a", ELO).niveau, 1800, "5 hors échelle -> défaut de l'échelle")
  Reglages.sauver("elo_a", {
    niveau = 1823
  })
  helpers.assertEqual(Reglages.charger("elo_a", ELO).niveau, 1800, "arrondi au pas")
  Reglages.sauver("elo_a", {
    niveau = 2850
  })
  helpers.assertEqual(Reglages.charger("elo_a", ELO).niveau, 2850, "maximum conservé")
  return helpers.assertEqual(Reglages.charger("elo_a", {
    max = 10,
    pas = 1,
    defaut = 5
  }).niveau, 5, "2850 hors échelle 1..10 -> 5")
end))
push(helpers.runTest("réglements : aucun réglage, échelle fournie -> défaut de l'échelle", function()
  local r = Reglages.charger("elo_sans_reglages", ELO)
  helpers.assertEqual(r.niveau, 1800)
  return helpers.assertEqual(r.niveau, 1800, "deux appels identiques (aucune mutation)")
end))
push(helpers.runTest("choisir : l'échelle fournie neutralise un niveau mémorisé hors échelle", function()
  local r = Ouverture.choisir({
    existe = false,
    echelle = ELO,
    defauts = {
      niveau = 5
    }
  })
  helpers.assertEqual(r.config.niveau, 1800, "niveau 5 des échecs -> défaut Elo")
  r = Ouverture.choisir({
    existe = false,
    echelle = ELO,
    defauts = {
      niveau = 2400
    }
  })
  helpers.assertEqual(r.config.niveau, 2400, "niveau dans l'échelle conservé")
  r = Ouverture.choisir({
    existe = false,
    defauts = {
      niveau = 7
    }
  })
  return helpers.assertEqual(r.config.niveau, 7, "sans échelle : comportement inchangé")
end))
push(helpers.runTest("analyse_fond : défaut VRAI (contrairement à un_joueur)", function()
  local r = Reglages.charger("jeu_sans_analyse_fond")
  helpers.assertEqual(r.analyse_fond, true, "activée par défaut")
  return helpers.assertEqual(Reglages.defauts.analyse_fond, true, "défaut du module")
end))
push(helpers.runTest("analyse_fond : sauver faux puis charger -> faux", function()
  Reglages.sauver("dames_af", {
    analyse_fond = false
  })
  helpers.assertEqual(Reglages.charger("dames_af").analyse_fond, false, "désactivée mémorisée")
  Reglages.sauver("dames_af", {
    analyse_fond = true
  })
  return helpers.assertEqual(Reglages.charger("dames_af").analyse_fond, true, "réactivée mémorisée")
end))
push(helpers.runTest("analyse_fond : valeur absente ou non booléenne -> vrai", function()
  faux_stores[Reglages.chemin("jeu_af_absent")] = {
    niveau = 3
  }
  helpers.assertEqual(Reglages.charger("jeu_af_absent").analyse_fond, true, "absente -> vrai")
  faux_stores[Reglages.chemin("jeu_af_chaine")] = {
    analyse_fond = "bof"
  }
  helpers.assertEqual(Reglages.charger("jeu_af_chaine").analyse_fond, true, "chaîne -> vrai")
  faux_stores[Reglages.chemin("jeu_af_zero")] = {
    analyse_fond = 0
  }
  helpers.assertEqual(Reglages.charger("jeu_af_zero").analyse_fond, true, "0 -> vrai")
  faux_stores[Reglages.chemin("jeu_af_table")] = {
    analyse_fond = { }
  }
  return helpers.assertEqual(Reglages.charger("jeu_af_table").analyse_fond, true, "table -> vrai")
end))
push(helpers.runTest("eval_coup / meilleur_coup : défaut FAUX", function()
  local r = Reglages.charger("jeu_sans_options")
  helpers.assertEqual(r.eval_coup, false, "évaluer chaque coup désactivé par défaut")
  helpers.assertEqual(r.meilleur_coup, false, "meilleur coup désactivé par défaut")
  helpers.assertEqual(Reglages.defauts.eval_coup, false, "défaut du module")
  return helpers.assertEqual(Reglages.defauts.meilleur_coup, false, "défaut du module")
end))
push(helpers.runTest("eval_coup / meilleur_coup : sauvegarde puis rechargement", function()
  Reglages.sauver("dames_opts", {
    eval_coup = true
  })
  local r = Reglages.charger("dames_opts")
  helpers.assertEqual(r.eval_coup, true, "option activée mémorisée")
  helpers.assertEqual(r.meilleur_coup, false, "l'autre option reste désactivée (indépendantes)")
  Reglages.sauver("dames_opts", {
    meilleur_coup = true
  })
  r = Reglages.charger("dames_opts")
  helpers.assertEqual(r.eval_coup, true, "la première option n'est pas écrasée")
  helpers.assertEqual(r.meilleur_coup, true, "seconde option activée mémorisée")
  Reglages.sauver("dames_opts", {
    eval_coup = false,
    meilleur_coup = false
  })
  r = Reglages.charger("dames_opts")
  helpers.assertEqual(r.eval_coup, false, "désactivation mémorisée")
  return helpers.assertEqual(r.meilleur_coup, false, "désactivation mémorisée")
end))
push(helpers.runTest("eval_coup / meilleur_coup : valeur absente ou non booléenne -> faux", function()
  helpers.assertEqual(Reglages.charger("jeu_opts_absent").eval_coup, false, "absente -> faux")
  helpers.assertEqual(Reglages.charger("jeu_opts_absent").meilleur_coup, false, "absente -> faux")
  faux_stores[Reglages.chemin("jeu_opts_chaine")] = {
    eval_coup = "oui",
    meilleur_coup = "non"
  }
  helpers.assertEqual(Reglages.charger("jeu_opts_chaine").eval_coup, false, "chaîne -> faux")
  helpers.assertEqual(Reglages.charger("jeu_opts_chaine").meilleur_coup, false, "chaîne -> faux")
  faux_stores[Reglages.chemin("jeu_opts_zero")] = {
    eval_coup = 0,
    meilleur_coup = 1
  }
  helpers.assertEqual(Reglages.charger("jeu_opts_zero").eval_coup, false, "0 -> faux")
  helpers.assertEqual(Reglages.charger("jeu_opts_zero").meilleur_coup, false, "1 -> faux")
  faux_stores[Reglages.chemin("jeu_opts_table")] = {
    eval_coup = { }
  }
  return helpers.assertEqual(Reglages.charger("jeu_opts_table").eval_coup, false, "table -> faux")
end))
require("test.faux_koreader")
push(helpers.runTest("bouton_nouvelle_partie : texte et rappel transmis", function()
  local appele = false
  local rappel
  rappel = function()
    appele = true
  end
  local btn = Ouverture.bouton_nouvelle_partie({
    rappel = rappel
  })
  helpers.assertEqual(btn.text, "Nouvelle partie")
  helpers.assertEqual(btn.callback, rappel)
  btn.callback()
  return helpers.assertTrue(appele, "le rappel est appelé par le bouton")
end))
push(helpers.runTest("bouton_nouvelle_partie : texte personnalisable", function()
  local btn = Ouverture.bouton_nouvelle_partie({
    texte = "Autre",
    rappel = (function() end)
  })
  return helpers.assertEqual(btn.text, "Autre")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

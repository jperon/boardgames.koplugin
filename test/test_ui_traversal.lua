local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local Reglages = require("bg_ouverture").Reglages
local magasin = { }
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = function(chemin)
  local _update_0 = chemin
  magasin[_update_0] = magasin[_update_0] or { }
  local d = magasin[chemin]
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
local Traversal = require("bg_traversal")
local Terrain = require("bg_traversal_terrain")
local Notation = require("bg_notation")
local rendus = { }
package.loaded["bg_traversal_rendu"] = {
  dessiner = function(bb, u, ctx, jeu, opts)
    rendus[#rendus + 1] = {
      bb = bb,
      u = u,
      ctx = ctx,
      jeu = jeu,
      opts = opts
    }
    return true
  end
}
local UI = faux.UIManager
local module = require("board_games_traversal")
local def, S = module.def, module.S
local Rendu = require("bg_traversal_rendu")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local base_factice = { }
base_factice.appels = 0
base_factice.jouer_humain = function(_, fn)
  base_factice.appels = base_factice.appels + 1
  return fn()
end
def._base = base_factice
local plat
plat = function(h)
  if h == nil then
    h = 0
  end
  local _accum_0 = { }
  local _len_0 = 1
  for y = 1, 10 do
    do
      local _accum_1 = { }
      local _len_1 = 1
      for x = 1, 10 do
        _accum_1[_len_1] = h
        _len_1 = _len_1 + 1
      end
      _accum_0[_len_0] = _accum_1
    end
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local vide
vide = function(joueur)
  if joueur == nil then
    joueur = 1
  end
  return Traversal.vide(plat(), joueur)
end
local vider_aide
vider_aide = function()
  S.selection, S.coups_sel = nil, nil
  S.dests, S.attaques, S.sorties = nil, nil, nil
end
local preparer
preparer = function(jeu)
  S.jeu = jeu
  vider_aide()
  return jeu
end
local pieces
pieces = function()
  local n = 0
  for y = 1, 10 do
    for x = 1, 10 do
      if S.jeu:piece(x, y) then
        n = n + 1
      end
    end
  end
  return n
end
local affiche
affiche = function()
  return UI.affichages[#UI.affichages]
end
local reinit_affichages
reinit_affichages = function()
  UI.affichages = { }
  UI.fermetures = { }
end
local bouton_de
bouton_de = function(d, texte)
  local _list_0 = (d.buttons or { })
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == texte then
        return b
      end
    end
  end
  return nil
end
push(helpers.runTest("def : dimensions, camps, texte et machine possible", function()
  helpers.assertEqual(def.nom, "traversal", "nom du jeu")
  helpers.assertEqual(def.titre, "Traversal", "titre")
  helpers.assertEqual(def.colonnes, 10, "10 colonnes")
  helpers.assertEqual(def.lignes, 10, "10 lignes")
  helpers.assertEqual(def.texte_lignes, 3, "trois lignes d'etat garanties")
  helpers.assertEqual(def.noms_camps[1], "blancs", "camp 1 = blancs")
  helpers.assertEqual(def.noms_camps[2], "noirs", "camp 2 = noirs")
  helpers.assertTrue(def.machine_possible, "la machine est possible")
  helpers.assertTrue(module.Plateau ~= nil, "Plateau exporte")
  helpers.assertTrue(S ~= nil, "etat partage exporte")
  helpers.assertTrue(def.cote_humain({
    machine = false,
    joueur = 1
  }, "deux humains"))
  helpers.assertFalse(def.a_la_machine({
    machine = false,
    joueur = 1
  }, "pas de machine"))
  helpers.assertFalse(def.orientation({
    machine = false,
    joueur = 1
  }, "deux humains"))
  helpers.assertFalse(def.orientation({
    machine = false,
    joueur = 2
  }, "deux humains, camp 2"))
  return helpers.assertFalse(def.orientation(nil), "config absente")
end))
push(helpers.runTest("def : contrat du journal (coups / rejouer / noter_dernier)", function()
  local _list_0 = {
    "coups",
    "coups_joues",
    "rejouer",
    "noter_dernier",
    "importer",
    "exporter",
    "config_archive",
    "resultat_partie"
  }
  for _index_0 = 1, #_list_0 do
    local nom = _list_0[_index_0]
    helpers.assertEqual(type(def[nom]), "function", "def." .. tostring(nom) .. " présent")
  end
end))
push(helpers.runTest("source : appels en flèche fine, dialogues modaux, adapte la base", function()
  local f = io.open("board_games_traversal.moon", "r")
  helpers.assertTrue(f, "fichier d'interface présent")
  local src = f:read("*a")
  f:close()
  helpers.assertFalse(src:find("callback: =>", 1, true), "callback: => interdit")
  helpers.assertTrue(src:find("callback: ->", 1, true), "callbacks en fermeture ->")
  helpers.assertTrue(src:find("modal: true", 1, true), "dialogues modaux (AGENTS.md)")
  helpers.assertTrue(src:find("BasePlateau.etendre def", 1, true), "adopte bg_plateau")
  return helpers.assertEqual(src:find("class ", 1, true), nil, "aucun mot-cle class")
end))
push(helpers.runTest("nouvelle partie : 12 pièces et statut initial", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  helpers.assertEqual(pieces(), 12, "six pièces par camp")
  local lignes = def.texte_statut()
  helpers.assertEqual(#lignes, 2, "deux lignes de texte (la base ajoute le dernier coup)")
  helpers.assertEqual(lignes[1], "Aux blancs — score 0 à 0 — coup 1/200", "ligne de trait")
  helpers.assertEqual(lignes[2], "Touchez une de vos pièces.", "invite")
  helpers.assertEqual(def.coups_joues(), 0, "aucun coup")
  helpers.assertEqual(#def.coups(), 0, "journal vide")
  helpers.assertEqual(def.noter_dernier(), nil, "aucun dernier coup")
  helpers.assertFalse(def.est_finie(), "partie en cours")
  helpers.assertEqual(def.resultat_partie(), nil, "aucun resultat")
  return helpers.assertEqual(def.joueur_au_trait(), 1, "les blancs commencent")
end))
push(helpers.runTest("tap sur une pièce blanche : sélection et texte de contexte", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  helpers.assertEqual(def.tap(5, 10), false, "une sélection n'est pas un coup (pas d'instantané d'annulation)")
  helpers.assertEqual(S.selection.x, 5, "colonne de la sélection")
  helpers.assertEqual(S.selection.y, 10, "rangée de la sélection")
  helpers.assertTrue(#S.coups_sel > 0, "les coups de la pièce sont calculés")
  helpers.assertEqual((def.texte_statut())[2], "Explorateur (force 1, mouvement 5) en e1", "texte de sélection (§5.1)")
  helpers.assertEqual(def.tap(3, 10), false, "changement de sélection")
  helpers.assertEqual((def.texte_statut())[2], "Sentinelle (force 3, mouvement 3) en c1", "texte de la Sentinelle")
  helpers.assertEqual(def.tap(1, 5), false, "la désélection n'est pas un coup")
  helpers.assertEqual(S.selection, nil, "plus de sélection")
  return helpers.assertEqual((def.texte_statut())[2], "Touchez une de vos pièces.", "invite revenue")
end))
push(helpers.runTest("tap sur une destination : coup joué, trait aux noirs", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  def.tap(5, 10)
  helpers.assertEqual(def.tap(5, 9), true, "un pas est joué")
  helpers.assertEqual(def.coups_joues(), 1, "un coup au compteur")
  helpers.assertEqual(def.joueur_au_trait(), 2, "le trait passe aux noirs")
  helpers.assertEqual(def.coups()[1], "e1e2", "jeton brut du journal (§8.1)")
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs e1e2", "ligne de dernier coup")
  helpers.assertEqual((def.texte_statut())[1], "Aux noirs — score 0 à 0 — coup 2/200", "ligne de trait après le coup")
  helpers.assertEqual(S.selection, nil, "sélection vidée")
  helpers.assertTrue(S.jeu:piece(5, 9) ~= nil, "la pièce est sur l'arrivée")
  helpers.assertEqual(S.jeu:piece(5, 9).type, "explorateur", "c'est le même explorateur")
  helpers.assertEqual(S.jeu:piece(5, 10), nil, "la case de départ est vide")
  helpers.assertTrue(def.exporter():find("e1e2", 1, true) ~= nil, "le journal entre dans l'instantané")
  def.tap(5, 1)
  def.tap(5, 2)
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs e10e9", "coup des noirs")
end))
push(helpers.runTest("tap sur une pièce adverse : aucune sélection", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  helpers.assertEqual(def.tap(5, 1), false, "rien ne change")
  helpers.assertEqual(S.selection, nil, "aucune sélection")
  return helpers.assertEqual(def.coups_joues(), 0, "aucun coup joué")
end))
push(helpers.runTest("attaque : dialogue modal de calcul, « Attaquer » joue la prise", function()
  local jeu = vide()
  jeu:poser(5, 5, "avant_garde", 1)
  jeu:poser(5, 6, "explorateur", 2)
  preparer(jeu)
  helpers.assertEqual(def.tap(5, 5), false, "sélection de l'Avant-garde")
  reinit_affichages()
  base_factice.appels = 0
  helpers.assertEqual(def.tap(5, 6), false, "une attaque ouvre un dialogue, elle ne joue pas")
  helpers.assertEqual(#UI.affichages, 1, "un seul dialogue")
  local d = affiche()
  helpers.assertTrue(d.modal, "dialogue modal (plateau modal)")
  helpers.assertEqual(d.title, "Votre Avant-garde : 2 = 2 — Explorateur : 1 = 1 → Explorateur prise.", "le calcul est le titre du dialogue")
  helpers.assertEqual(def.coups_joues(), 0, "rien n'est joué avant le choix")
  helpers.assertEqual(base_factice.appels, 0, "la base n'est pas encore sollicitée")
  local attaquer = bouton_de(d, "Attaquer")
  helpers.assertTrue(attaquer ~= nil, "bouton « Attaquer »")
  helpers.assertTrue(bouton_de(d, "Annuler") ~= nil, "bouton « Annuler »")
  attaquer.callback()
  helpers.assertEqual(base_factice.appels, 1, "coup joué par la base (historique + sauvegarde)")
  helpers.assertEqual(#UI.fermetures, 1, "le dialogue est refermé")
  helpers.assertEqual(def.coups_joues(), 1, "la prise est jouée")
  local p = S.jeu:piece(5, 6)
  helpers.assertTrue(p ~= nil, "l'attaquant occupe la case")
  helpers.assertEqual(p.type, "avant_garde", "c'est l'Avant-garde")
  helpers.assertEqual(p.camp, 1, "du camp des blancs")
  helpers.assertEqual(S.jeu:piece(5, 5), nil, "la case de départ est vide")
  helpers.assertEqual(def.coups()[1], "e6xe5", "jeton d'attaque (le « x » est décoratif)")
  return helpers.assertEqual(S.selection, nil, "sélection vidée")
end))
push(helpers.runTest("attaque : « Annuler » referme sans jouer", function()
  local jeu = vide()
  jeu:poser(5, 5, "avant_garde", 1)
  jeu:poser(5, 6, "explorateur", 2)
  preparer(jeu)
  def.tap(5, 5)
  reinit_affichages()
  def.tap(5, 6)
  local d = affiche()
  local annuler = bouton_de(d, "Annuler")
  helpers.assertTrue(annuler ~= nil, "bouton « Annuler »")
  annuler.callback()
  helpers.assertEqual(def.coups_joues(), 0, "aucun coup joué")
  helpers.assertEqual(#UI.fermetures, 1, "dialogue refermé")
  helpers.assertTrue(S.jeu:piece(5, 6) ~= nil, "la cible est toujours là")
  helpers.assertEqual(S.selection.x, 5, "la sélection est conservée")
  return helpers.assertEqual(S.selection.y, 5, "la sélection est conservée")
end))
push(helpers.runTest("sortie seule : ConfirmBox modale, puis la pièce sort", function()
  local jeu = vide()
  jeu:poser(5, 1, "explorateur", 1)
  preparer(jeu)
  helpers.assertEqual(def.tap(5, 1), false, "premier tap : sélection")
  reinit_affichages()
  base_factice.appels = 0
  helpers.assertEqual(def.tap(5, 1), false, "second tap : sortie seule -> confirmation")
  helpers.assertEqual(#UI.affichages, 1, "un ConfirmBox")
  local c = affiche()
  helpers.assertTrue(c.modal, "ConfirmBox modal")
  helpers.assertEqual(c.text, "Sortir par e10 ?", "case de la rangée de sortie (notation du camp 1)")
  helpers.assertEqual(def.coups_joues(), 0, "rien n'est joué avant confirmation")
  c.ok_callback()
  helpers.assertEqual(base_factice.appels, 1, "sortie jouée par la base")
  helpers.assertEqual(def.coups_joues(), 1, "un coup au compteur")
  helpers.assertEqual(def.coups()[1], "e10e11", "jeton de sortie (§8.1)")
  helpers.assertEqual(S.jeu:piece(5, 1), nil, "la pièce a quitté le plateau")
  helpers.assertEqual(S.jeu:score(1), 1, "score = force de la pièce sortie")
  rendus = { }
  def.dessiner({ }, 40, {
    nuit = false,
    orientation = false,
    aide = false
  })
  local dernier = rendus[1].opts.dernier
  helpers.assertTrue(dernier ~= nil, "dernier coup transmis")
  return helpers.assertEqual(dernier.y2, 1, "rangée virtuelle ramenée sur la dernière case")
end))
push(helpers.runTest("sortie de la Sentinelle en premier : texte spécial et victoire", function()
  local jeu = vide()
  jeu:poser(5, 1, "sentinelle", 1)
  preparer(jeu)
  def.tap(5, 1)
  reinit_affichages()
  helpers.assertEqual(def.tap(5, 1), false, "confirmation avant de sortir")
  local c = affiche()
  helpers.assertEqual(c.text, "Sortir la Sentinelle en premier gagne la partie. Sortir ?", "texte spécial de la Sentinelle (§5.1 point 4)")
  c.ok_callback()
  helpers.assertTrue(def.est_finie(), "la sortie de la Sentinelle termine la partie")
  helpers.assertEqual(S.jeu:fini().raison, "sentinelle", "raison du moteur")
  helpers.assertEqual(def.resultat_partie(), "1-0", "résultat PGN")
  local lignes = def.texte_statut()
  helpers.assertEqual(#lignes, 1, "plus rien à toucher : une seule ligne")
  helpers.assertEqual(lignes[1], "Partie finie : les blancs gagnent (Sentinelle sortie la première, 3 à 0)", "texte de fin (§5.4)")
  return helpers.assertEqual(def.tap(3, 5), false, "tap ignoré après la fin")
end))
push(helpers.runTest("case à deux actions : ButtonDialog modal, « Aller » joue le pas", function()
  local jeu = vide()
  jeu:poser(5, 3, "avant_garde", 1)
  preparer(jeu)
  def.tap(5, 3)
  reinit_affichages()
  helpers.assertEqual(def.tap(5, 1), false, "deux actions : dialogue, aucun coup joué")
  local d = affiche()
  helpers.assertTrue(d.modal, "dialogue modal")
  helpers.assertEqual(d.title, "Plusieurs actions possibles ici", "titre du dialogue")
  helpers.assertEqual(#d.buttons, 3, "aller + sortir + annuler")
  helpers.assertEqual(d.buttons[1][1].text, "Aller en e10", "ordre fixe : aller d'abord")
  helpers.assertEqual(d.buttons[2][1].text, "Sortir par e10", "puis sortir")
  helpers.assertEqual(d.buttons[3][1].text, "Annuler", "et annuler");
  (bouton_de(d, "Aller en e10")).callback()
  helpers.assertEqual(def.coups_joues(), 1, "le pas est joué")
  helpers.assertEqual(def.coups()[1], "e8e10", "jeton du pas")
  local p = S.jeu:piece(5, 1)
  helpers.assertTrue(p ~= nil, "la pièce est sur la case de la rangée de sortie")
  return helpers.assertEqual(p.type, "avant_garde", "c'est l'Avant-garde")
end))
push(helpers.runTest("case à deux actions : « Sortir » ouvre la confirmation", function()
  local jeu = vide()
  jeu:poser(5, 3, "avant_garde", 1)
  preparer(jeu)
  def.tap(5, 3)
  reinit_affichages()
  def.tap(5, 1)
  local d = affiche();
  (bouton_de(d, "Sortir par e10")).callback()
  local c = affiche()
  helpers.assertTrue(c.modal, "ConfirmBox modal")
  helpers.assertEqual(c.text, "Sortir par e10 ?", "confirmation de sortie")
  c.ok_callback()
  helpers.assertEqual(def.coups_joues(), 1, "la sortie est jouée")
  helpers.assertEqual(def.coups()[1], "e8e11", "jeton de sortie")
  return helpers.assertEqual(S.jeu:score(1), 2, "score = force de l'Avant-garde")
end))
push(helpers.runTest("case à deux actions : « Sélectionner » choisit la pièce amie", function()
  local jeu = vide()
  jeu:poser(4, 1, "explorateur", 1)
  jeu:poser(5, 1, "sentinelle", 1)
  preparer(jeu)
  def.tap(4, 1)
  reinit_affichages()
  def.tap(5, 1)
  local d = affiche()
  helpers.assertTrue(d.modal, "deux actions : dialogue modal")
  helpers.assertEqual(d.buttons[1][1].text, "Sélectionner la pièce en e10", "ordre fixe : sélection avant sortie")
  helpers.assertEqual(d.buttons[2][1].text, "Sortir par e10", "puis sortie");
  (bouton_de(d, "Sélectionner la pièce en e10")).callback()
  helpers.assertEqual(def.coups_joues(), 0, "sélectionner ne joue rien")
  helpers.assertEqual(S.selection.x, 5, "la Sentinelle est sélectionnée")
  helpers.assertEqual(S.selection.y, 1, "la Sentinelle est sélectionnée")
  reinit_affichages()
  def.tap(5, 1)
  local c = affiche()
  return helpers.assertEqual(c.text, "Sortir la Sentinelle en premier gagne la partie. Sortir ?", "sortie de la Sentinelle")
end))
push(helpers.runTest("exporter / importer : aller-retour complet", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  def.tap(5, 10)
  def.tap(5, 9)
  local carte = S.jeu.hauteurs
  local snap = def.exporter()
  S.jeu = vide()
  vider_aide()
  helpers.assertEqual(def.importer(snap), true, "instantané relu")
  helpers.assertEqual(def.coups_joues(), 1, "un coup rejoué")
  helpers.assertEqual(#def.coups(), 1, "journal reconstruit")
  helpers.assertEqual(def.coups()[1], "e1e2", "même jeton")
  helpers.assertEqual(def.joueur_au_trait(), 2, "même trait")
  helpers.assertTrue(S.jeu:piece(5, 9) ~= nil, "même position")
  helpers.assertEqual(S.jeu:hauteur(1, 1), carte[1][1], "mêmes hauteurs")
  helpers.assertEqual(S.selection, nil, "sélection vidée à l'import")
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs e1e2", "dernier coup conservé")
  helpers.assertEqual(def.importer("n'importe quoi"), false, "instantané refusé")
  return helpers.assertEqual(def.coups_joues(), 1, "état intact")
end))
push(helpers.runTest("sauvegarde : traversal.sav relit la partie (mode et graine compris)", function()
  os.execute("mkdir -p tests/tmp")
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  def.tap(5, 10)
  def.tap(5, 9)
  local mode, graine = S.jeu.mode, S.jeu.graine
  local h11 = S.jeu:hauteur(1, 1)
  helpers.assertTrue(def.sauver_sauvegarde(), "fichier écrit")
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  helpers.assertEqual(def.coups_joues(), 0, "partie neuve")
  helpers.assertTrue(def.charger_sauvegarde(), "fichier relu")
  helpers.assertEqual(def.coups_joues(), 1, "le coup est revenu")
  helpers.assertEqual(def.coups()[1], "e1e2", "même journal")
  helpers.assertEqual(S.jeu.mode, mode, "mode de terrain conservé")
  helpers.assertEqual(S.jeu.graine, graine, "graine conservée")
  helpers.assertEqual(S.jeu:hauteur(1, 1), h11, "mêmes hauteurs")
  return helpers.assertEqual(S.selection, nil, "sélection vidée")
end))
push(helpers.runTest("rejouer : une archive recale la carte depuis son relief", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  def.tap(5, 10)
  def.tap(5, 9)
  local liste = def.coups()
  local carte
  do
    local _accum_0 = { }
    local _len_0 = 1
    for y = 1, 10 do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for x = 1, 10 do
          _accum_1[_len_1] = (x + y) % 3
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    carte = _accum_0
  end
  local relief = (Terrain.vers_texte(carte)):gsub("%s", "")
  helpers.assertEqual(#relief, 100, "relief de 100 caractères")
  helpers.assertTrue(def.rejouer(liste, {
    terrain = "montagnes",
    graine = 42,
    relief = relief
  }), "rejeu accepté")
  helpers.assertEqual(S.jeu:hauteur(1, 1), 2, "carte recalée (1,1)")
  helpers.assertEqual(S.jeu:hauteur(1, 2), 0, "carte recalée (1,2)")
  helpers.assertEqual(S.jeu:hauteur(10, 10), 2, "carte recalée (10,10)")
  helpers.assertEqual(def.coups_joues(), 1, "coup rejoué")
  helpers.assertEqual(def.coups()[1], "e1e2", "même jeton")
  helpers.assertEqual(S.jeu.mode, "montagnes", "mode de l'archive")
  helpers.assertEqual(S.jeu.graine, 42, "graine de l'archive")
  helpers.assertEqual(S.selection, nil, "sélection vidée")
  local ok, err = def.rejouer({
    "zz"
  }, {
    relief = relief
  })
  helpers.assertFalse(ok, "journal illégal refusé")
  helpers.assertTrue(type(err) == "string", "message d'erreur lisible")
  return helpers.assertEqual(def.coups_joues(), 1, "partie en cours intacte")
end))
push(helpers.runTest("rejouer : sans relief, la carte est régénérée depuis terrain/graine", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  local mode = S.jeu.mode
  local graine = S.jeu.graine
  helpers.assertTrue(def.rejouer({ }, {
    terrain = "everest",
    graine = 7
  }), "rejeu accepté")
  helpers.assertEqual(def.coups_joues(), 0, "aucun coup")
  helpers.assertEqual(S.jeu:hauteur(5, 5), 16, "sommet de l'Everest")
  helpers.assertEqual(S.jeu:hauteur(1, 1), 0, "coin de l'Everest")
  helpers.assertEqual(S.jeu.mode, "everest", "mode fourni par la config")
  helpers.assertEqual(S.jeu.graine, 7, "graine fournie par la config")
  helpers.assertTrue(def.rejouer({ }, nil), "rejeu sans config accepté")
  helpers.assertEqual(S.jeu.mode, "everest", "mode conservé")
  helpers.assertEqual(S.jeu.graine, 7, "graine conservée")
  helpers.assertEqual(def.coups_joues(), 0, "aucun coup")
  helpers.assertTrue(mode ~= nil, "la partie avait un mode résolu")
  return helpers.assertTrue(graine ~= nil, "la partie avait une graine")
end))
push(helpers.runTest("config_archive : relief de 100 caractères, terrain et graine", function()
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  local c = def.config_archive()
  helpers.assertEqual(#c.relief, 100, "100 caractères de hauteurs")
  helpers.assertEqual(c.relief:find("\n", 1, true), nil, "aucun saut de ligne")
  helpers.assertEqual(c.relief, (Terrain.vers_texte(S.jeu.hauteurs)):gsub("%s", ""), "relief = carte courante")
  helpers.assertEqual(c.terrain, S.jeu.mode, "terrain publié")
  helpers.assertEqual(c.graine, S.jeu.graine, "graine publiée")
  local h = Terrain.depuis_texte(c.relief)
  helpers.assertTrue(h ~= nil, "le relief publié se relit")
  return helpers.assertEqual(h[1][1], S.jeu.hauteurs[1][1], "mêmes hauteurs")
end))
push(helpers.runTest("texte de fin : un libellé de raison par cas du §5.4", function()
  local jeu = vide()
  jeu:poser(5, 5, "explorateur", 1)
  jeu:poser(3, 3, "sentinelle", 2)
  preparer(jeu)
  jeu.fin_partie = {
    vainqueur = "nulle",
    raison = "limite",
    detail = "avancee"
  }
  helpers.assertTrue(def.est_finie(), "partie finie")
  helpers.assertEqual(def.resultat_partie(), "1/2-1/2", "nulle")
  helpers.assertEqual((def.texte_statut())[1], "Partie finie : partie nulle (limite de 200 coups à l'avancée, 0 à 0)", "limite à l'avancée")
  jeu.fin_partie = {
    vainqueur = 1,
    raison = "limite",
    detail = "points"
  }
  helpers.assertEqual((def.texte_statut())[1], "Partie finie : les blancs gagnent (limite de 200 coups aux points, 0 à 0)", "limite aux points")
  jeu.fin_partie = {
    vainqueur = 2,
    raison = "blocage"
  }
  helpers.assertEqual((def.texte_statut())[1], "Partie finie : les noirs gagnent (aucun coup possible, 0 à 0)", "blocage")
  helpers.assertEqual(def.resultat_partie(), "0-1", "victoire des noirs")
  jeu.fin_partie = {
    vainqueur = 1,
    raison = "repetition"
  }
  helpers.assertEqual((def.texte_statut())[1], "Partie finie : les blancs gagnent (répétition de position, 0 à 0)", "répétition")
  jeu.fin_partie = {
    vainqueur = 2,
    raison = "deux_pieces"
  }
  helpers.assertEqual((def.texte_statut())[1], "Partie finie : les noirs gagnent (deux pièces sorties, 0 à 0)", "deux pièces")
  jeu.fin_partie = {
    vainqueur = 2,
    raison = "elimination"
  }
  helpers.assertEqual((def.texte_statut())[1], "Partie finie : les noirs gagnent (plus aucune pièce adverse, 0 à 0)", "élimination")
  return helpers.assertEqual(def.tap(5, 5), false, "aucun tap après la fin")
end))
push(helpers.runTest("dessiner : sélection seule sans aide, surcouche complète avec aide", function()
  local jeu = vide()
  jeu:poser(5, 3, "explorateur", 1)
  jeu:poser(5, 4, "explorateur", 2)
  preparer(jeu)
  def.tap(5, 3)
  rendus = { }
  def.dessiner({ }, 40, {
    nuit = false,
    orientation = false,
    aide = false
  })
  helpers.assertEqual(#rendus, 1, "un appel au rendu")
  local r = rendus[1]
  helpers.assertEqual(r.jeu, S.jeu, "le moteur courant est transmis")
  helpers.assertEqual(r.u, 40, "la taille de case est transmise")
  helpers.assertEqual(r.opts.selection.x, 5, "sélection transmise")
  helpers.assertEqual(r.opts.selection.y, 3, "sélection transmise")
  helpers.assertEqual(r.opts.dests, nil, "sans aide : aucune destination")
  helpers.assertEqual(r.opts.attaques, nil, "sans aide : aucune attaque")
  helpers.assertEqual(r.opts.sorties, nil, "sans aide : aucune sortie")
  def.dessiner({ }, 40, {
    nuit = false,
    orientation = false,
    aide = true
  })
  local o = rendus[2].opts
  helpers.assertTrue(#o.dests > 0, "des destinations")
  helpers.assertEqual(#o.attaques, 1, "une cible d'attaque")
  helpers.assertEqual(o.attaques[1].x, 5, "colonne de la cible")
  helpers.assertEqual(o.attaques[1].y, 4, "rangée de la cible")
  helpers.assertEqual(o.attaques[1].reste, 4, "mouvement restant après l'attaque")
  helpers.assertEqual(o.camp_sortie, 1, "le camp 1 sort par le haut")
  helpers.assertTrue(#o.sorties > 0, "des colonnes de sortie")
  local reste_de
  reste_de = function(x, y)
    local _list_0 = o.dests
    for _index_0 = 1, #_list_0 do
      local d = _list_0[_index_0]
      if d.x == x and d.y == y then
        return d.reste
      end
    end
    return nil
  end
  helpers.assertEqual(reste_de(6, 3), 4, "un pas : 5 − 1")
  helpers.assertEqual(reste_de(5, 1), 3, "deux pas : 5 − 2")
  def.tap(6, 3)
  rendus = { }
  def.dessiner({ }, 40, {
    nuit = false,
    orientation = false,
    aide = false
  })
  local dernier = rendus[1].opts.dernier
  helpers.assertTrue(dernier ~= nil, "dernier coup transmis")
  helpers.assertEqual(dernier.x1, 5, "origine du dernier coup")
  helpers.assertEqual(dernier.y1, 3, "origine du dernier coup")
  helpers.assertEqual(dernier.x2, 6, "arrivée du dernier coup")
  return helpers.assertEqual(dernier.y2, 3, "arrivée du dernier coup")
end))
push(helpers.runTest("position_ia : copie independante, le jeu vivant ne bouge pas", function()
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 1
  })
  local avant = def.exporter()
  local n_coups = #(S.jeu:coups())
  local n_journal = def.coups_joues()
  local p = def.position_ia()
  helpers.assertTrue(p ~= nil, "une position pour le controleur")
  helpers.assertTrue(p ~= S.jeu, "ce n'est pas le jeu vivant")
  helpers.assertEqual(p:joueur(), 1, "meme camp au trait")
  helpers.assertEqual(#(p:coups()), n_coups, "meme liste de coups que le vivant")
  p:jouer((p:coups())[1])
  helpers.assertEqual(p:joueur(), 2, "la copie a bien avance")
  helpers.assertEqual(def.coups_joues(), n_journal, "aucun coup joue sur le vivant")
  helpers.assertEqual(def.exporter(), avant, "instantane du vivant inchange")
  helpers.assertEqual(#(S.jeu:coups()), n_coups, "coups du vivant intacts")
  return helpers.assertEqual(S.jeu:joueur(), 1, "le trait du vivant n'a pas change")
end))
push(helpers.runTest("appliquer_coup_machine : joue le coup du controleur sur S.jeu", function()
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 1
  })
  def.tap(5, 10)
  helpers.assertTrue(S.selection ~= nil, "une piece est selectionnee")
  local p = def.position_ia()
  local coup = (p:coups())[1]
  local jeton = p:jeton(coup)
  helpers.assertTrue(def.appliquer_coup_machine(coup, p), "le coup est joue")
  helpers.assertEqual(S.selection, nil, "selection videe")
  helpers.assertEqual(def.coups_joues(), 1, "un coup au compteur")
  helpers.assertEqual((def.coups())[1], jeton, "le meme jeton entre au journal")
  helpers.assertEqual(S.jeu:joueur(), 2, "le trait a change")
  helpers.assertFalse(def.appliquer_coup_machine(nil, p), "aucun coup : rien")
  helpers.assertFalse(def.appliquer_coup_machine({
    x1 = 1,
    y1 = 1,
    x2 = 1,
    y2 = 1
  }, p), "coup etranger : rien")
  return helpers.assertEqual(def.coups_joues(), 1, "compteur inchange")
end))
push(helpers.runTest("tour de la machine : a_la_machine et cote_humain", function()
  local cfg = {
    machine = true,
    joueur = 1
  }
  local jeu = vide(1)
  jeu:poser(5, 5, "explorateur", 1)
  jeu:poser(5, 6, "explorateur", 2)
  preparer(jeu)
  helpers.assertTrue(def.cote_humain(cfg), "l'humain est au trait")
  helpers.assertFalse(def.a_la_machine(cfg), "pas encore a la machine")
  local jeu2 = vide(2)
  jeu2:poser(5, 5, "explorateur", 1)
  jeu2:poser(5, 6, "explorateur", 2)
  preparer(jeu2)
  helpers.assertFalse(def.cote_humain(cfg), "l'humain n'est pas au trait")
  helpers.assertTrue(def.a_la_machine(cfg), "c'est a la machine")
  local cfg2 = {
    machine = true,
    joueur = 2
  }
  helpers.assertTrue(def.cote_humain(cfg2), "l'humain (camp 2) est au trait")
  helpers.assertFalse(def.a_la_machine(cfg2), "ce n'est pas a la machine")
  jeu2.fin_partie = {
    vainqueur = 1,
    raison = "blocage"
  }
  helpers.assertFalse(def.a_la_machine(cfg), "partie finie : aucune reflection")
  preparer((vide(1)))
  local cfg3 = {
    machine = false,
    joueur = 2
  }
  helpers.assertTrue(def.cote_humain(cfg3), "deux humains, camp 1 au trait")
  return helpers.assertFalse(def.a_la_machine(cfg3), "deux humains : jamais la machine")
end))
push(helpers.runTest("machine : bg_search fournit un coup que appliquer_coup_machine joue", function()
  def.nouvelle_partie_humaine({
    machine = true,
    joueur = 1
  })
  def.tap(5, 10)
  def.tap(5, 9)
  helpers.assertEqual(def.joueur_au_trait(), 2, "aux noirs : a la machine")
  local Recherche = require("bg_search")
  local p = def.position_ia()
  local coup = Recherche.meilleur_coup(p, {
    niveau = 1
  })
  helpers.assertTrue(coup ~= nil, "un coup du moteur")
  local jeton = p:jeton(coup)
  helpers.assertTrue(def.appliquer_coup_machine(coup, p), "le coup est joue")
  helpers.assertEqual(def.coups_joues(), 2, "un coup de plus au compteur")
  helpers.assertEqual((def.coups())[2], jeton, "le jeton du moteur entre au journal")
  helpers.assertEqual(S.jeu:joueur(), 1, "le trait repasse au camp 1")
  return helpers.assertEqual(#p:coups_joues(), 1, "la copie du controleur reste intacte")
end))
local depot
depot = function()
  return magasin[Reglages.chemin("traversal")]
end
local base_reglages
base_reglages = function()
  local b = { }
  b.fermer_reglages = function()
    b.ferme = true
  end
  b.ouvrir_reglages = function()
    b.rouvert = true
  end
  b.redessiner = function()
    b.redessine = true
  end
  return b
end
local texte_des_lignes
texte_des_lignes = function(d)
  local textes = { }
  local _list_0 = d.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    textes[#textes + 1] = ligne[1].text
  end
  return table.concat(textes, "/")
end
push(helpers.runTest("réglage Terrain : le choix vaut pour la PROCHAINE nouvelle partie", function()
  local d = depot()
  d.terrain = nil
  S.mode = nil
  local base = base_reglages()
  local lignes = def.reglages_extra(base)
  helpers.assertEqual(type(lignes), "table", "reglages propres au jeu")
  helpers.assertEqual(#lignes, 2, "une ligne terrain + une ligne relief")
  helpers.assertEqual(lignes[1][1].text, "Terrain : Aléatoire", "libelle du terrain memorise")
  reinit_affichages()
  lignes[1][1].callback()
  helpers.assertTrue(base.ferme, "les reglages sont refermes avant le choix")
  local dlg = affiche()
  helpers.assertTrue(dlg.modal, "dialogue Terrain modal (plateau modal)")
  helpers.assertEqual(texte_des_lignes(dlg), "Aléatoire/Montagnes/Vallées/Plaines/Plat/Everest/Mariana", "les sept terrains du §5.2, dans l'ordre");
  (bouton_de(dlg, "Vallées")).callback()
  helpers.assertEqual(#UI.fermetures, 1, "le dialogue de choix est referme")
  helpers.assertEqual(S.mode, "vallees", "terrain memorise en memoire")
  helpers.assertEqual((Reglages.ouvrir("traversal")):readSetting("terrain"), "vallees", "reglage persistant (meme mecanisme que le komi du Go)")
  helpers.assertTrue(base.rouvert, "les reglages se rouvrent apres le choix")
  helpers.assertTrue(base.redessine, "le plateau est redessine")
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  helpers.assertEqual(S.jeu.mode, "vallees", "terrain de la prochaine partie")
  S.mode = nil
  helpers.assertEqual((def.reglages_extra(base))[1][1].text, "Terrain : Vallées", "libelle relu depuis le reglage")
  def.nouvelle_partie_humaine({
    machine = false,
    joueur = 1
  })
  helpers.assertEqual(S.jeu.mode, "vallees", "reglage relu comme le komi du Go")
  S.mode = nil
  d.terrain = nil
end))
push(helpers.runTest("réglage Relief : trois modes, transmis au rendu, hors historique d'annulation", function()
  local d = depot()
  d.relief = nil
  S.relief = nil
  local base = base_reglages()
  local modes = { }
  local vrai_dessiner = Rendu.dessiner
  Rendu.dessiner = function(bb, u, ctx, jeu, opts)
    modes[#modes + 1] = opts.mode
    return true
  end
  local ctx = {
    nuit = false,
    orientation = false,
    aide = false
  }
  local dessiner
  dessiner = function()
    return def.dessiner({ }, 40, ctx)
  end
  local ok, err = pcall(function()
    local lignes = def.reglages_extra(base)
    helpers.assertEqual(lignes[2][1].text, "Relief : Chiffres + relief", "libelle du relief")
    dessiner()
    helpers.assertEqual(modes[1], "chiffres_relief", "defaut : Chiffres + relief")
    local extra = def.boutons_extra[1]
    helpers.assertEqual(extra.nom, "Relief", "bouton extra « Relief »")
    helpers.assertEqual(extra.icone, "texture-box", "icone stock (resources/icons/mdlight)")
    local n_coups = def.coups_joues()
    local n_pile = #(S.jeu.pile or { })
    base_factice.appels = 0
    extra.rappel()
    helpers.assertEqual(S.relief, "relief", "mode suivant : Relief seul")
    dessiner()
    helpers.assertEqual(modes[2], "relief", "Relief seul transmis au rendu")
    extra.rappel()
    dessiner()
    helpers.assertEqual(modes[3], "chiffres", "Chiffres transmis au rendu")
    extra.rappel()
    dessiner()
    helpers.assertEqual(modes[4], "chiffres_relief", "retour au debut du cycle")
    helpers.assertEqual(base_factice.appels, 0, "aucun passage par la machinerie commune")
    helpers.assertEqual(def.coups_joues(), n_coups, "aucun coup joue")
    helpers.assertEqual(#(S.jeu.pile or { }), n_pile, "aucune annulation empilee par le jeu")
    helpers.assertEqual((Reglages.ouvrir("traversal")):readSetting("relief"), "chiffres_relief", "mode persistant (meme mecanisme que le komi du Go)")
    reinit_affichages()
    lignes[2][1].callback()
    local dlg = affiche()
    helpers.assertTrue(dlg.modal, "dialogue Relief modal")
    helpers.assertEqual(texte_des_lignes(dlg), "Chiffres/Chiffres + relief/Relief seul", "les trois modes du §5.2");
    (bouton_de(dlg, "Relief seul")).callback()
    return helpers.assertEqual(S.relief, "relief", "choix direct depuis les reglages")
  end)
  Rendu.dessiner = vrai_dessiner
  if not (ok) then
    error(err)
  end
  S.relief = nil
  d.relief = nil
end))
push(helpers.runTest("appui long : InfoMessage modale (hauteurs, couts, pièce)", function()
  local carte
  do
    local _accum_0 = { }
    local _len_0 = 1
    for y = 1, 10 do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for x = 1, 10 do
          _accum_1[_len_1] = 4
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    carte = _accum_0
  end
  carte[4][5] = 2
  carte[5][4] = 4
  carte[5][6] = 3
  carte[6][5] = 4
  preparer(Traversal.vide(carte, 1))
  reinit_affichages()
  helpers.assertEqual(def.appui_long(5, 5), false, "un inspecteur ne change pas l'etat")
  local info = affiche()
  helpers.assertTrue(info.modal, "InfoMessage modale (plateau modal)")
  local t = info.text
  helpers.assertTrue(t:find("Autour de e6 (hauteur 4)", 1, true) ~= nil, "case et hauteur dans le titre (§6.5)")
  local lignes = { }
  for l in t:gmatch("[^\n]+") do
    lignes[#lignes + 1] = l
  end
  helpers.assertEqual(lignes[1], "Autour de e6 (hauteur 4)", "premiere ligne")
  helpers.assertEqual(lignes[2], " 4  2  4", "fenetre 3x3 : rangee du haut")
  helpers.assertEqual(lignes[3], " 4  ●  3", "fenetre 3x3 : rangee de la case (centre marque)")
  helpers.assertEqual(lignes[4], " 4  4  4", "fenetre 3x3 : rangee du bas")
  helpers.assertEqual(lignes[5], "Coûts : haut 3, gauche 1, droite 2, bas 1", "couts vers les quatre voisins (§6.5)")
  helpers.assertEqual(lignes[6], nil, "aucune pièce : aucune ligne de pièce")
  S.jeu:poser(5, 5, "avant_garde", 1)
  reinit_affichages()
  def.appui_long(5, 5)
  local t2 = affiche().text
  helpers.assertTrue(t2:find("Pièce : Avant-garde (force 2, mouvement 4)", 1, true) ~= nil, "pièce de la case decrite")
  reinit_affichages()
  def.appui_long(1, 1)
  local t3 = affiche().text
  local lignes3 = { }
  for l in t3:gmatch("[^\n]+") do
    lignes3[#lignes3 + 1] = l
  end
  helpers.assertEqual(lignes3[1], "Autour de a10 (hauteur 4)", "coin du plateau")
  helpers.assertEqual(lignes3[2]:find("%S"), nil, "rangee hors plateau : blanche")
  return helpers.assertEqual(lignes3[5], "Coûts : droite 1, bas 1", "voisins hors plateau omis")
end))
push(helpers.runTest("module charge : une partie existe avant toute nouvelle partie", function()
  package.loaded["board_games_traversal"] = nil
  local M = require("board_games_traversal")
  helpers.assertTrue(M.S.jeu ~= nil, "S.jeu cree au chargement")
  helpers.assertEqual(M.def.joueur_au_trait(), 1, "joueur_au_trait sans nouvelle partie")
  return helpers.assertTrue(#M.def.texte_statut() >= 1, "texte_statut sans nouvelle partie")
end))
push(helpers.runTest("analyse : coup_vers_brut et evaluation par bg_search", function()
  def.nouvelle_partie_humaine({ })
  local pos = def.position_ia()
  local c = pos:coups()[1]
  helpers.assertEqual(def.coup_vers_brut(c), pos:jeton(c), "coup brut = jeton")
  helpers.assertEqual(def.echelle_analyse, 40, "echelle calibree")
  local R = require("bg_search")
  local sc = R.scores_racine(pos, {
    profondeur = 2,
    elaguer = true
  })
  return helpers.assertTrue(#sc > 0, "scores de la racine")
end))
push(helpers.runTest("analyse : bg_eval_search sur une position de Traversal", function()
  local FauxUIM = require("test.faux_uimanager")
  local EvalSearch = require("bg_eval_search")
  local evaluer
  evaluer = function(position)
    local uim = FauxUIM.nouveau()
    local ev = EvalSearch.nouveau({
      uimanager = uim,
      tranche = 50,
      profondeur = 2,
      echelle = def.echelle_analyse,
      coup_vers_brut = def.coup_vers_brut
    })
    local rendu = nil
    ev:evaluer({
      k = 0,
      position = position
    }, function(r)
      rendu = r
    end)
    uim:avancer(100000)
    return rendu
  end
  def.nouvelle_partie_humaine({ })
  local pos = def.position_ia()
  local r = evaluer(pos)
  helpers.assertTrue(r ~= nil, "un resultat")
  helpers.assertFalse(r.terminale, "position non terminale")
  helpers.assertTrue(r.wp > 0 and r.wp < 1, "wp dans ]0,1[ (" .. tostring(r.wp) .. ")")
  helpers.assertTrue(pos:coup_depuis_jeton(r.meilleur) ~= nil, "meilleur coup brut legal (" .. tostring(r.meilleur) .. ")")
  local hs
  do
    local _accum_0 = { }
    local _len_0 = 1
    for y = 1, 10 do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for x = 1, 10 do
          _accum_1[_len_1] = 0
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    hs = _accum_0
  end
  local fin = Traversal.vide(hs, 1)
  fin:poser(5, 1, "sentinelle", 1)
  fin:poser(1, 5, "explorateur", 2)
  local _list_0 = fin:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.genre == "sortie" then
      fin:jouer(c)
      break
    end
  end
  local r2 = evaluer(fin)
  helpers.assertTrue(r2.terminale, "fin de partie terminale")
  return helpers.assertEqual(r2.wp, 0, "le camp au trait (noirs) a perdu")
end))
push(helpers.runTest("attaque : le dialogue detaille le calcul de combat", function()
  local M = require("board_games_traversal")
  local hs
  do
    local _accum_0 = { }
    local _len_0 = 1
    for y = 1, 10 do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for x = 1, 10 do
          _accum_1[_len_1] = 0
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    hs = _accum_0
  end
  hs[10][1] = 1
  local jeu = Traversal.vide(hs, 1)
  jeu:poser(1, 10, "avant_garde", 1)
  jeu:poser(2, 7, "explorateur", 1)
  jeu:poser(1, 7, "sentinelle", 2)
  jeu:poser(1, 6, "explorateur", 2)
  M.S.jeu = jeu
  local coup = nil
  local _list_0 = jeu:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.genre == "attaque" and c.x1 == 1 and c.y1 == 10 and c.x2 == 1 and c.y2 == 7 then
      coup = c
    end
  end
  helpers.assertTrue(coup ~= nil, "attaque a1xa4 proposee")
  helpers.assertEqual(coup.force_att, 5, "2 + 1 hauteur + 1 allie + 1 charge")
  helpers.assertEqual(coup.force_def, 4, "3 + 1 renfort")
  return helpers.assertEqual(M.detail_combat(coup), "Votre Avant-garde : 2 +1 (hauteur) +1 (allié en b4) +1 (charge) = 5 — Sentinelle : 3 +1 (renfort en a5) = 4 → Sentinelle prise.", "texte du calcul")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")

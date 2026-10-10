-- test/test_bg_barre.moon
-- Tests de bg_barre : ordre des boutons standard, extras, rects depuis la
-- disposition, bouton inactif grisé et inerte, appui long (nom).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
D = require("bg_disposition").Disposition
Barre = require("bg_barre").Barre

results = {}
push = (v) -> results[#results + 1] = v

portrait = -> D.calculer {ecran_w: 800, ecran_h: 1100, colonnes: 8, lignes: 8, nb_boutons: 6, taille_min_icone: 40, marge: 10}

push helpers.runTest "ordre standard puis extras, icônes stock non vides", ->
  d = portrait!
  extras = {
    {icone: "check", nom: "Terminer", rappel: (->), actif: true}
    {icone: "plus", nom: "Réintroduire", rappel: (->), actif: false}
  }
  b = Barre.construire {disposition: d, extras: extras}
  helpers.assertEqual #b.boutons, 7
  helpers.assertEqual b.boutons[1].nom, "Nouvelle partie…"
  helpers.assertEqual b.boutons[2].nom, "Annuler"
  helpers.assertEqual b.boutons[3].nom, "Réglages"
  helpers.assertEqual b.boutons[4].nom, "Règles"
  helpers.assertEqual b.boutons[5].nom, "Quitter"
  helpers.assertEqual b.boutons[6].nom, "Terminer"
  helpers.assertEqual b.boutons[7].nom, "Réintroduire"
  helpers.assertEqual b.boutons[1].icone, "cre.render.reload"
  helpers.assertEqual b.boutons[2].icone, "chevron.left"
  helpers.assertEqual b.boutons[3].icone, "appbar.settings"
  helpers.assertEqual b.boutons[4].icone, "notice-question"
  helpers.assertEqual b.boutons[5].icone, "exit"
  for x in *b.boutons
    helpers.assertTrue x.icone and #x.icone > 0, "icône non vide"

push helpers.runTest "barre standard : « Règles » avant « Quitter », action regles", ->
  noms = [s.nom for s in *Barre.standard]
  helpers.assertEqual table.concat(noms, "|"),
    "Nouvelle partie…|Annuler|Réglages|Règles|Quitter"
  i_regles = nil
  i_quitter = nil
  for i, s in ipairs Barre.standard
    i_regles = i if s.nom == "Règles"
    i_quitter = i if s.nom == "Quitter"
  helpers.assertTrue i_regles and i_regles < i_quitter, "Règles avant Quitter"
  helpers.assertEqual Barre.standard[i_regles].action, "regles"
  helpers.assertEqual Barre.standard[i_regles].icone, "notice-question"

push helpers.runTest "peut_annuler faux -> Annuler inactif (grisé)", ->
  b = Barre.construire {disposition: portrait!, peut_annuler: false}
  annuler = b.boutons[2]
  helpers.assertFalse annuler.actif
  helpers.assertTrue annuler.dim, "grisé"
  b2 = Barre.construire {disposition: portrait!, peut_annuler: true}
  helpers.assertTrue b2.boutons[2].actif

push helpers.runTest "bouton inactif : ne réagit pas (rappel non appelé)", ->
  appele = false
  b = Barre.construire {disposition: portrait!, extras: {
    {icone: "plus", nom: "Réservé", rappel: (-> appele = true), actif: false}
  }}
  extra = b.boutons[6]
  helpers.assertTrue extra.dim
  recu = Barre.declencher extra
  helpers.assertFalse recu, "inactif -> faux"
  helpers.assertFalse appele, "rappel non appelé"

push helpers.runTest "bouton actif : déclenche son rappel", ->
  appele = false
  b = Barre.construire {disposition: portrait!, extras: {
    {icone: "check", nom: "Terminer", rappel: (-> appele = true), actif: true}
  }}
  helpers.assertTrue Barre.declencher b.boutons[6]
  helpers.assertTrue appele

push helpers.runTest "rects depuis la disposition, distincts et dans la barre", ->
  d = portrait!
  b = Barre.construire {disposition: d, extras: {
    {icone: "check", nom: "A", rappel: (->)}
    {icone: "plus", nom: "B", rappel: (->)}
  }}
  positions = {}
  for i, x in ipairs b.boutons
    r = x.rect
    expected = D.bouton_rect d, i
    helpers.assertEqual r.x, expected.x
    helpers.assertEqual r.y, expected.y
    cle = "#{r.x},#{r.y}"
    helpers.assertFalse positions[cle], "deux boutons au même endroit"
    positions[cle] = true

push helpers.runTest "trouver : renvoie le bouton sous le point, nil ailleurs", ->
  b = Barre.construire {disposition: portrait!}
  r2 = b.boutons[2].rect
  trouve = Barre.trouver b, r2.x + 1, r2.y + 1
  helpers.assertEqual trouve.nom, "Annuler"
  helpers.assertEqual Barre.trouver(b, 1, 1), nil

push helpers.runTest "widget : une icône par bouton, positionnée par overlap_offset", ->
  vus = {}
  Barre.new_icon = (nom, taille) ->
    ic = {icon: nom, width: taille, height: taille}
    vus[#vus + 1] = ic
    ic
  b = Barre.construire {disposition: portrait!, extras: {
    {icone: "check", nom: "Terminer", rappel: (->)}
  }}
  g = Barre.widget b
  helpers.assertEqual #vus, 6, "une icône par bouton"
  for i, ic in ipairs vus
    r = b.boutons[i].rect
    helpers.assertEqual ic.overlap_offset[1], r.x
    helpers.assertEqual ic.overlap_offset[2], r.y

push helpers.runTest "appui long : InfoMessage modale avec le nom", ->
  faux.UIManager.affichages = {}
  Barre.afficher_nom "Quitter"
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertEqual d.text, "Quitter"
  helpers.assertTrue d.modal, "au-dessus du plateau"

push helpers.runTest "taille_max_icone : defaut Screen:scaleBySize(64)", ->
  Device = require "device"
  scale = Device.screen.scaleBySize
  Device.screen.scaleBySize = nil
  helpers.assertEqual Barre.taille_max_icone!, 64, "sans scaleBySize -> 64 px"
  Device.screen.scaleBySize = (_, dp) -> dp * 2
  helpers.assertEqual Barre.taille_max_icone!, 128, "scaleBySize appliqué (64 dp -> 128 px)"
  Device.screen.scaleBySize = scale

os.exit 1 if not helpers.report results
print "All tests passed"
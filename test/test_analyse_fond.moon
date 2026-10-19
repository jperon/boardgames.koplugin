-- test/test_analyse_fond.moon
-- Tâche « analyse en arrière-plan » : le module bg_analyse_fond évalue la
-- partie en cours pendant qu'on joue, par tranches, sans jamais toucher à la
-- partie (ni `def.rejouer`, ni `def.importer`).
--
-- Contenu :
--   * 5 coups enregistrés -> 6 évaluations reçues dans l'ordre, demandes
--     conformes au contrat de l'évaluateur ({k, coups_uci, position}) ;
--   * réglage inactif (`actif()` faux) puis actif : rien puis tout ;
--   * machine qui réfléchit (`occupe()` vrai) : aucune évaluation ;
--   * `evals_pour` : liste complète (complet = vrai), liste divergente au
--     coup 3 (complet faux, positions 0..2 réutilisées), préfixe plus court ;
--   * annulation (journal raccourci) : entrées invalidées, évaluation en
--     cours annulée, AUCUN résultat périmé enregistré (garde de génération) ;
--   * nouvelle partie : entrées de l'ancienne parties invalidées ;
--   * reprise d'une partie de 40 coups : seule la position courante est
--     mise en file, `evals_pour` incomplet ;
--   * évaluateur muet (résultat nil) : une seule nouvelle tentative ;
--   * `fermer!` : idempotent, annule et déprogramme ;
--   * `position_copie` préféré à `position_ia` ;
--   * matériel et trait capturés au bon k ;
--   * fabrique d'évaluateur appelée paresseusement ;
--   * robustesse : aucun crochet du def ni aucun appel à l'évaluateur ne fait
--     sortir d'exception.
--
-- Tests purs : faux UIManager (test/faux_uimanager) + faux évaluateur
-- déterministe + faux `def` (comme test/test_analyse_ui.moon).
helpers = require "test.helpers"
FauxUIM = require "test.faux_uimanager"
Fond = require "bg_analyse_fond"
import remove from table

results = {}
push = (v) -> results[#results + 1] = v

-- ==========================================================================
-- Faux jeu : journal de coups bruts « c<i> ». La légalité des coups n'a
-- aucune importance ici : le module d'analyse EN FOND ne rejoue jamais la
-- partie (il interdit même de le faire).
-- ==========================================================================
grille = {}
for i = 1, 64
  grille[i] = 0
trait = 1
journal = {}
VALEUR = 3
releve = {materiel: {}, rejouer: 0, importer: 0}

raz_jeu = ->
  for i = 1, 64
    grille[i] = 0
  trait = 1
  journal = {}

jouer = (brut) ->
  journal[#journal + 1] = brut
  trait = 3 - trait
  true

annuler_coup = ->
  return false unless #journal > 0
  remove journal
  trait = 3 - trait
  true

def = {
  nom: "fauxjeu"
  coups: -> [c for c in *journal]
  joueur_au_trait: -> trait
  -- Matériel de la position k (k coups joués) : le joueur 1 joue les coups
  -- impairs, le joueur 2 les pairs. Déterministe et vérifiable à la main.
  materiel: (k, joueur) ->
    releve.materiel[k] = (releve.materiel[k] or 0) + 1
    total = 0
    for i = 1, k
      camp = if i % 2 == 1 then 1 else 2
      total += VALEUR if camp == joueur
    total
  position_ia: -> {ia: true, trait: trait, k: #journal}
  rejouer: (liste) ->
    releve.rejouer += 1
    true
  importer: (s) ->
    releve.importer += 1
    true
}

-- def dont tous les crochets d'analyse lèvent (sauf `coups`).
def_partiel = {
  nom: "partiel"
  coups: -> [c for c in *journal]
  joueur_au_trait: -> error "trait en panne"
  materiel: (k, joueur) -> error "matériel en panne"
  position_ia: -> error "position en panne"
}

-- def dont même `coups` lève.
def_casse = {
  nom: "casse"
  coups: -> error "journal en panne"
}

-- ==========================================================================
-- Faux évaluateur (contrat commun de bg_analyse) : déterministe, il répond
-- dans la boucle du faux UIManager. `appel` porte le rang de l'appel, ce qui
-- permet de distinguer un résultat frais d'un résultat périmé.
-- ==========================================================================
FauxEval = {}
FauxEval.__index = FauxEval

FauxEval.nouveau = ->
  setmetatable {
    appels: 0
    demandes: {}
    annules: 0
    fermes: 0
    attente: {}
    auto: true
    limite: math.huge
    muet: false
    planter: false
    -- Démarrage refusé : `evaluer` rend nil + message, sans jamais rappeler.
    refus: false
    uim: nil
  }, FauxEval

FauxEval.evaluer = (demande, rappel) =>
  @appels += 1
  @demandes[#@demandes + 1] = demande
  error "évaluateur en panne" if @planter
  return nil, "moteur refusé" if @refus
  resultat = if @muet
    nil
  else
    {meilleur: "c1", wp: 0.5, second_wp: nil, terminale: false, appel: @appels}
  if @auto and @appels <= @limite
    @uim\scheduleIn 0, -> rappel resultat
  else
    @attente[#@attente + 1] = {rappel: rappel, resultat: resultat}
  true

-- `annuler` ne vide PAS `attente` : comme un vrai moteur asynchrone, le
-- double peut très bien rappeler APRÈS l'annulation — c'est justement ce que
-- le module doit savoir ignorer.
FauxEval.annuler = =>
  @annules += 1
  true

FauxEval.fermer = =>
  @fermes += 1
  true

-- ==========================================================================
-- État des réglages injectés, et fabrique d'instances.
-- ==========================================================================
etat = {actif: true, occupe: false}

nouveau_fond = (opts={}) ->
  etat.actif = true
  etat.occupe = false
  uim = FauxUIM.nouveau!
  ev = FauxEval.nouveau!
  ev.uim = uim
  source_def = opts.def
  source_def = def if source_def == nil
  f = Fond.nouveau {
    def: source_def
    evaluateur: opts.source or ev
    uimanager: uim
    actif: -> etat.actif
    occupe: -> etat.occupe
    apres_eval: opts.apres_eval
    intervalle: 0.5
  }
  f, uim, ev

-- Vide la boucle du faux UIManager (tolérant : jamais de boucle infinie).
vider = (uim, tours_max=500) ->
  tours = 0
  while uim\pending! > 0 and tours < tours_max
    uim\avancer!
    tours += 1
  tours

-- Nombre de clés d'une table (les positions évaluées ne sont pas toujours
-- contiguës : `#` ne veut rien dire sur un trou, et une clé 0 fausse `#`).
nb_cles = (t) ->
  n = 0
  for _ in pairs t
    n += 1
  n

-- Nombre de positions évaluées dans un résultat de `evals_pour`.
nb_evals = (evals) -> nb_cles evals

-- Enregistre la position courante, comme la base le fait à l'ouverture.
ouvrir = (f) ->
  f\enregistrer!
  f

-- ==========================================================================
push helpers.runTest "5 coups enregistrés -> 6 évaluations reçues dans l'ordre", ->
  raz_jeu!
  releve.materiel = {}
  releve.rejouer = 0
  releve.importer = 0
  f, uim, ev = nouveau_fond!
  f\enregistrer! -- ouverture de la partie : position initiale (k = 0)
  for i = 1, 5
    jouer "c#{i}"
    f\enregistrer!
  helpers.assertEqual f\en_attente!, 6, "les 6 positions sont en file"
  helpers.assertEqual ev.appels, 0, "rien n'est évalué avant la boucle"
  helpers.assertEqual uim\pending!, 1, "une seule tâche planifiée (pas d'accumulation)"
  vider uim
  helpers.assertEqual ev.appels, 6, "6 positions évaluées (initiale comprise)"
  for i = 1, 6
    helpers.assertEqual ev.demandes[i].k, i - 1, "demande #{i} : position k"
    helpers.assertEqual #ev.demandes[i].coups_uci, i - 1, "demande #{i} : préfixe de k coups"
    helpers.assertEqual ev.demandes[i].position.ia, true, "demande #{i} : position_ia"
  helpers.assertEqual ev.demandes[1].position.trait, 1, "position initiale : trait 1"
  helpers.assertEqual ev.demandes[6].position.k, 5, "position après 5 coups"
  helpers.assertEqual f\en_attente!, 0, "plus rien en file"
  helpers.assertEqual uim\pending!, 0, "la boucle s'arrête quand tout est fait"
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet, "les 6 positions ont toutes une évaluation"
  helpers.assertEqual #r.evals, 6, "6 évaluations"
  helpers.assertEqual r.evals[6].wp, 0.5
  helpers.assertEqual r.traits[6], 2, "après 5 coups : trait 2"
  helpers.assertTrue r.materiaux[6] ~= nil, "matériel capturé"
  helpers.assertEqual r.traits[1], 1, "position initiale : trait 1"
  -- La partie en cours n'est JAMAIS touchée : ni rejeu, ni import.
  helpers.assertEqual releve.rejouer, 0, "def.rejouer n'est jamais appelé"
  helpers.assertEqual releve.importer, 0, "def.importer n'est jamais appelé"

push helpers.runTest "actif() faux : rien n'est évalué, puis tout quand le réglage s'active", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  etat.actif = false
  f\enregistrer! -- position initiale
  jouer "c1"
  f\enregistrer!
  vider uim
  helpers.assertEqual ev.appels, 0, "réglage inactif : aucune évaluation"
  helpers.assertEqual uim\pending!, 1, "la boucle attend le réglage (replanifiée)"
  etat.actif = true
  vider uim
  helpers.assertEqual ev.appels, 2, "réglage actif : les 2 positions sont évaluées"
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet, "les positions sont évaluées"

push helpers.runTest "occupe() vrai : aucune évaluation pendant que la machine réfléchit", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  etat.occupe = true
  f\enregistrer! -- position initiale
  jouer "c1"
  f\enregistrer!
  jouer "c2"
  f\enregistrer!
  helpers.assertEqual uim\pending!, 1, "la boucle est planifiée"
  -- On exécute la tâche une fois à la main : elle doit se replanifier sans
  -- rien évaluer.
  tache = uim.planifies[1].fn
  uim\unschedule tache
  tache!
  helpers.assertEqual ev.appels, 0, "la machine réfléchit : aucune évaluation"
  helpers.assertEqual uim\pending!, 1, "replanifiée à l'intervalle"
  etat.occupe = false
  vider uim
  helpers.assertEqual ev.appels, 3, "machine libre : les 3 positions sont évaluées"
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet

push helpers.runTest "evals_pour : liste complète, liste divergente au coup 3, préfixe court", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  f\enregistrer!
  for i = 1, 5
    jouer "c#{i}"
    f\enregistrer!
  vider uim
  complete = f\evals_pour def.coups!
  helpers.assertTrue complete.complet, "liste complète : complet"
  helpers.assertEqual #complete.evals, 6
  -- Le coup 3 diffère : les positions 0, 1 et 2 sont de vraies positions de
  -- la liste donnée, donc réutilisables ; les suivantes non.
  autre = {"c1", "c2", "c9", "c4", "c5"}
  r = f\evals_pour autre
  helpers.assertFalse r.complet, "coup 3 différent : incomplet"
  for k = 0, 2
    helpers.assertTrue r.evals[k + 1] ~= nil, "position #{k} réutilisée"
    helpers.assertTrue r.traits[k + 1] ~= nil, "trait de la position #{k}"
    helpers.assertTrue r.materiaux[k + 1] ~= nil, "matériel de la position #{k}"
  for k = 3, 4
    helpers.assertEqual r.evals[k + 1], nil, "position #{k} absente"
  helpers.assertEqual r.traits[1], 1, "position 0 : trait 1"
  helpers.assertEqual r.traits[3], 1, "position 2 : trait 1"
  -- Un préfixe plus court de la même partie est complet.
  prefixe = f\evals_pour {"c1", "c2", "c3"}
  helpers.assertTrue prefixe.complet, "préfixe déjà évalué"
  helpers.assertEqual #prefixe.evals, 4

push helpers.runTest "annulation : entrées invalidées, évaluation annulée, aucun résultat périmé", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  ev.limite = 3 -- trois réponses automatiques, puis l'évaluateur se taît
  f\enregistrer!
  for i = 1, 5
    jouer "c#{i}"
    f\enregistrer!
  vider uim
  helpers.assertEqual ev.appels, 4, "quatre positions demandées (la quatrième attend)"
  helpers.assertEqual #ev.attente, 1, "une évaluation en attente"
  helpers.assertEqual f\en_attente!, 2, "deux positions encore en file (k = 4, k = 5)"
  -- L'humain annule trois coups : le journal repasse à 2 coups.
  for i = 1, 3
    annuler_coup!
  f\enregistrer!
  helpers.assertEqual ev.annules, 1, "l'évaluation en cours (k = 3, périmée) est annulée"
  helpers.assertEqual f\en_attente!, 0, "plus rien en file"
  r = f\evals_pour def.coups!
  helpers.assertEqual nb_evals(r.evals), 3, "les 3 positions de la partie raccourcie gardent leur évaluation"
  helpers.assertTrue r.complet, "les deux positions de la partie raccourcie sont évaluées"
  -- Deux coups recréent la position k = 3 (même préfixe, entrée NEUVE) : le
  -- résultat de l'ancienne évaluation de k = 3 ne doit JAMAIS l'alimenter.
  jouer "c3"
  f\enregistrer!
  jouer "c4"
  f\enregistrer!
  vider uim
  helpers.assertEqual #ev.attente, 2, "l'ancienne évaluation attend toujours, la nouvelle aussi"
  -- Rappel de l'ANCIENNE évaluation : périmé, donc ignoré.
  ev.attente[1].rappel ev.attente[1].resultat
  r = f\evals_pour def.coups!
  helpers.assertEqual r.evals[4], nil, "aucun résultat périmé enregistré"
  helpers.assertFalse r.complet, "la position k = 3 n'est toujours pas évaluée"
  helpers.assertEqual f\en_attente!, 1, "la position k = 4 attend son tour"
  -- Rappel de la NOUVELLE évaluation : enregistré (le rang d'appel le prouve).
  ev.attente[2].rappel ev.attente[2].resultat
  r = f\evals_pour def.coups!
  helpers.assertTrue r.evals[4] ~= nil, "la position k = 3 est enfin évaluée"
  helpers.assertEqual r.evals[4].appel, 5, "c'est bien la NOUVELLE évaluation, pas la périmée"
  helpers.assertFalse r.complet, "la position k = 4 attend encore"
  ev.limite = math.huge
  vider uim
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet, "la position k = 4 est évaluée à son tour"
  helpers.assertEqual nb_evals(r.evals), 5, "5 évaluations pour 5 positions"

push helpers.runTest "nouvelle partie : les entrées de l'ancienne partie sont invalidées", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  f\enregistrer!
  for i = 1, 3
    jouer "c#{i}"
    f\enregistrer!
  vider uim
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet
  -- Nouvelle partie, premier coup DIFFÉRENT : les positions k >= 1 de
  -- l'ancienne partie ne sont plus des préfixes du nouveau journal.
  dernier_appel = ev.appels
  raz_jeu!
  jouer "c5"
  f\enregistrer!
  helpers.assertEqual f\en_attente!, 1, "seule la position courante est mise en file"
  r2 = f\evals_pour def.coups!
  helpers.assertEqual #r2.evals, 1, "la position initiale (préfixe vide) est conservée"
  vider uim
  r3 = f\evals_pour def.coups!
  helpers.assertTrue r3.complet, "les 2 positions de la nouvelle partie sont évaluées"
  helpers.assertEqual #r3.evals, 2
  helpers.assertEqual r3.evals[2].appel, dernier_appel + 1, "l'évaluation de k = 1 est neuve"

push helpers.runTest "reprise d'une partie de 40 coups : seule la position courante est mise en file", ->
  raz_jeu!
  for i = 1, 40
    journal[#journal + 1] = "c#{i}"
    trait = 3 - trait
  f, uim, ev = nouveau_fond!
  f\enregistrer!
  helpers.assertEqual f\en_attente!, 1, "une seule position en file (la courante)"
  vider uim
  helpers.assertEqual ev.appels, 1, "une seule évaluation"
  helpers.assertEqual ev.demandes[1].k, 40
  helpers.assertEqual #ev.demandes[1].coups_uci, 40, "préfixe de 40 coups"
  r = f\evals_pour def.coups!
  helpers.assertFalse r.complet, "les positions antérieures ne sont PAS évaluées"
  helpers.assertEqual nb_evals(r.evals), 1, "seule la position 40 est évaluée"
  helpers.assertEqual r.evals[41].wp, 0.5

push helpers.runTest "évaluateur muet : un résultat nil ne boucle pas", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  ev.muet = true
  jouer "c1"
  f\enregistrer!
  vider uim
  helpers.assertEqual ev.appels, 2, "une seconde tentative, jamais une boucle"
  helpers.assertEqual f\en_attente!, 0, "plus rien en file"
  r = f\evals_pour def.coups!
  helpers.assertFalse r.complet, "aucune évaluation : le moteur est muet"
  helpers.assertEqual uim\pending!, 0, "la boucle s'arrête"

push helpers.runTest "évaluateur qui refuse de démarrer : la file ne se bloque pas", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  ev.refus = true
  f\enregistrer! -- position initiale
  jouer "c1"
  f\enregistrer!
  -- La boucle ne doit PAS s'arrêter sur un démarrage refusé : sans cela,
  -- `en_cours` resterait armé et plus aucune position ne serait évaluée.
  vider uim
  helpers.assertEqual ev.appels, 2, "les deux positions sont tentées (aucun blocage)"
  helpers.assertEqual f\en_attente!, 0, "plus rien en file (positions en échec)"
  helpers.assertEqual uim\pending!, 0, "la boucle s'arrête"
  r = f\evals_pour def.coups!
  helpers.assertFalse r.complet, "aucune position n'a d'évaluation"
  f\fermer!

push helpers.runTest "fermer! : annule l'évaluation en cours, déprogramme, idempotent", ->
  raz_jeu!
  f, uim, ev = nouveau_fond!
  ev.limite = 0 -- aucune réponse automatique : l'évaluation reste en cours
  jouer "c1"
  f\enregistrer!
  vider uim
  helpers.assertEqual ev.appels, 1, "une évaluation lancée"
  f\fermer!
  helpers.assertEqual ev.annules, 1, "l'évaluation en cours est annulée"
  helpers.assertEqual ev.fermes, 1, "l'évaluateur est fermé"
  helpers.assertEqual uim\pending!, 0, "la boucle est déprogrammée"
  helpers.assertEqual f\en_attente!, 0, "plus aucune position en file"
  -- Le rappel tardif de l'évaluateur ne doit rien déclencher.
  ev.attente[1].rappel ev.attente[1].resultat
  helpers.assertEqual uim\pending!, 0, "rien n'est replanifié après la fermeture"
  -- Idempotent.
  f\fermer!
  f\fermer!
  helpers.assertEqual ev.fermes, 1, "fermer! est idempotent"
  helpers.assertEqual ev.annules, 1, "l'annulation n'est pas répétée"
  r = f\evals_pour def.coups!
  helpers.assertFalse r.complet, "aucun résultat après fermeture"

push helpers.runTest "position_copie est préférée à position_ia", ->
  raz_jeu!
  def.position_copie = -> {copie: true, trait: trait, k: #journal}
  f, uim, ev = nouveau_fond!
  jouer "c1"
  f\enregistrer!
  vider uim
  helpers.assertEqual ev.appels, 1
  helpers.assertEqual ev.demandes[1].position.copie, true, "position_copie utilisée"
  helpers.assertEqual ev.demandes[1].position.ia, nil, "position_ia PAS utilisée"
  def.position_copie = nil
  raz_jeu!
  f2, uim2, ev2 = nouveau_fond!
  jouer "c1"
  f2\enregistrer!
  vider uim2
  helpers.assertEqual ev2.demandes[1].position.ia, true, "sans position_copie : position_ia"

push helpers.runTest "matériel et trait capturés au bon k", ->
  raz_jeu!
  releve.materiel = {}
  f, uim, ev = nouveau_fond!
  f\enregistrer!
  for i = 1, 4
    jouer "c#{i}"
    f\enregistrer!
  vider uim
  -- k = 2 : joueur 1 a posé au coup 1, joueur 2 au coup 2.
  r = f\evals_pour def.coups!
  helpers.assertEqual r.materiaux[3][1], VALEUR, "matériel du joueur 1 à k = 2"
  helpers.assertEqual r.materiaux[3][2], VALEUR, "matériel du joueur 2 à k = 2"
  -- k = 4 : deux poses chacun.
  helpers.assertEqual r.materiaux[5][1], 2 * VALEUR, "matériel du joueur 1 à k = 4"
  helpers.assertEqual r.materiaux[5][2], 2 * VALEUR, "matériel du joueur 2 à k = 4"
  helpers.assertEqual r.traits[1], 1, "position initiale : joueur 1"
  helpers.assertEqual r.traits[2], 2, "après 1 coup : joueur 2"
  helpers.assertEqual r.traits[5], 1, "après 4 coups : joueur 1"
  -- Le crochet est appelé avec le k de la position capturée, pas un autre.
  for k = 0, 4
    helpers.assertTrue releve.materiel[k] ~= nil, "matériel relevé à k = #{k}"
  helpers.assertEqual nb_cles(releve.materiel), 5, "5 positions capturées (k = 0..4)"

push helpers.runTest "fabrique d'évaluateur : appelée paressement, au premier besoin", ->
  raz_jeu!
  etat.actif = true
  etat.occupe = false
  uim = FauxUIM.nouveau!
  cree = 0
  interne = nil
  f = Fond.nouveau {
    def: def
    evaluateur: ->
      cree += 1
      interne = FauxEval.nouveau!
      interne.uim = uim
      interne
    uimanager: uim
    actif: -> etat.actif
    occupe: -> etat.occupe
    intervalle: 0.5
  }
  helpers.assertEqual cree, 0, "la fabrique n'est pas appelée à la construction"
  jouer "c1"
  f\enregistrer!
  helpers.assertEqual cree, 0, "ni à l'enregistrement"
  vider uim
  helpers.assertEqual cree, 1, "appelée au premier besoin"
  helpers.assertEqual interne.appels, 1, "l'évaluateur créé a servi"
  helpers.assertEqual interne.demandes[1].k, 1

push helpers.runTest "robustesse : aucun crochet cassé ni évaluateur en panne ne fait sortir d'exception", ->
  raz_jeu!
  f, uim, ev = nouveau_fond {def: def_partiel}
  f\enregistrer!
  for i = 1, 2
    jouer "c#{i}"
    f\enregistrer!
  vider uim
  helpers.assertEqual ev.appels, 3, "les 3 positions sont évaluées malgré les crochets cassés"
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet, "évaluations reçues"
  helpers.assertEqual r.traits[3], 1, "trait indisponible : alternance par défaut, pas une erreur"
  helpers.assertEqual r.materiaux[3], nil, "matériel indisponible : nil, pas une erreur"
  helpers.assertEqual ev.demandes[3].position, nil, "position indisponible : nil, pas une erreur"
  -- `coups` lui-même en panne : rien n'est capturé, rien n'est planifié.
  f2, uim2, ev2 = nouveau_fond {def: def_casse}
  f2\enregistrer!
  helpers.assertEqual ev2.appels, 0, "aucune évaluation"
  helpers.assertEqual uim2\pending!, 0, "rien n'est planifié"
  helpers.assertEqual f2\en_attente!, 0
  r2 = f2\evals_pour {"c1"}
  helpers.assertFalse r2.complet
  -- L'évaluateur lève pendant `evaluer` : une seule tentative, pas de boucle.
  raz_jeu!
  f3, uim3, ev3 = nouveau_fond!
  ev3.planter = true
  jouer "c1"
  f3\enregistrer!
  vider uim3
  helpers.assertEqual ev3.appels, 1, "une seule tentative"
  helpers.assertEqual f3\en_attente!, 0, "plus rien en file"
  helpers.assertEqual uim3\pending!, 0, "la boucle s'arrête"
  r3 = f3\evals_pour def.coups!
  helpers.assertFalse r3.complet, "aucune évaluation"

push helpers.runTest "apres_eval : appelé à chaque évaluation enregistrée", ->
  raz_jeu!
  appels = 0
  f, uim = nouveau_fond {apres_eval: -> appels += 1}
  ouvrir f
  helpers.assertEqual appels, 0, "rien avant la première évaluation"
  vider uim
  helpers.assertEqual appels, 1, "un appel pour la position initiale"
  jouer "c1"
  f\enregistrer!
  vider uim
  helpers.assertEqual appels, 2, "un appel par évaluation reçue"
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet, "les deux positions sont évaluées"
  -- Rejouer la boucle NE rappelle pas `apres_eval` : seules les NOUVELLES
  -- évaluations le déclenchent.
  vider uim
  helpers.assertEqual appels, 2, "aucun appel supplémentaire"
  f\fermer!

push helpers.runTest "apres_eval : une exception ne sort pas, rien après fermeture", ->
  raz_jeu!
  appels = 0
  -- Rappel qui LÈVE : le Fond doit l'absorber (pcall) et continuer.
  f, uim = nouveau_fond {apres_eval: -> error "rappel en panne"}
  ouvrir f
  vider uim
  r = f\evals_pour def.coups!
  helpers.assertTrue r.complet, "l'évaluation est bien enregistrée malgré le rappel en panne"
  f\fermer!
  -- Après fermeture, plus aucun appel (une évaluation tardive est ignorée).
  appels_fonds = 0
  raz_jeu!
  f2, uim2 = nouveau_fond {apres_eval: -> appels_fonds += 1}
  ouvrir f2
  vider uim2
  helpers.assertEqual appels_fonds, 1, "une évaluation avant fermeture"
  f2\fermer!
  f2\enregistrer!
  vider uim2
  helpers.assertEqual appels_fonds, 1, "aucun appel après fermeture"

push helpers.runTest "def absent : rien à faire, aucune exception", ->
  raz_jeu!
  f, uim, ev = nouveau_fond {def: false}
  f\enregistrer!
  f\enregistrer!
  helpers.assertEqual uim\pending!, 0, "rien n'est planifié"
  helpers.assertEqual ev.appels, 0
  helpers.assertEqual f\en_attente!, 0
  helpers.assertEqual f\evals_pour(def.coups!).complet, false
  f\fermer!
  helpers.assertTrue true, "fermer! sur un def absent ne lève pas"

os.exit 1 if not helpers.report results
print "All tests passed"

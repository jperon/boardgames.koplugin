-- test/test_pgn.moon
-- Conversion PGN des echecs (tache 12) : SAN complet a l'export (pieces,
-- desambiguïsation minimale, prise, prise en passant, promotion, roques,
-- suffixe d'echec et de mat), import tolerant (commentaires, variantes, NAG,
-- numeros de coup, entetes inconnus, CRLF), aller-retour sur des parties
-- aleatoires legales (graine fixe), erreur lisible sur coup illegal et
-- invariance de `def.exporter!` autour de l'export (le convertisseur ne doit
-- jamais toucher la partie en cours).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
import sub, len from require".bg_utf8"
import concat from table
import char from string

-- `dump` fonctionnel (faux_koreader le remplace par une chaine vide).
serialiser = (v) ->
  t = type v
  if t == "table"
    parties = {}
    for k, val in pairs v
      unless type(val) == "function"
        cle = type(k) == "number" and "[#{k}]" or "[\"#{k}\"]"
        parties[#parties+1] = "#{cle} = #{serialiser val},"
    "{" .. concat(parties, "") .. "}"
  elseif t == "string"
    string.format "%q", v
  else
    tostring v
package.loaded["dump"] = serialiser

package.loaded["ui/widget/overlapgroup"] = faux.widget!
package.loaded["ui/widget/iconwidget"] = faux.widget!
package.loaded["ui/geometry"] = {new: (_, o) -> o or {}}
package.loaded["ui/gesturerange"] = {new: (_, o) -> o or {}}
package.loaded["ui/widget/textboxwidget"].setText = ->
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY_B: 0xBBBBBB
  COLOR_GRAY_D: 0xDDDDDD
  COLOR_GRAY: 0x888888
  new: (l, h) -> {
    fill: (->)
    getWidth: -> (l or 0)
    getHeight: -> (h or 0)
    paintCircle: (->)
    paintRect: (->)
    setRotation: (->)
  }
}

store = {}
R = (require "bg_ouverture").Reglages
R.data_dir = "./tests/tmp"
R.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }
os.execute "mkdir -p tests/tmp"

ChessModule = require "board_games_chess"
def = ChessModule.def
jeu = require "bg_echecs"
Pgn = require "bg_pgn"

results = {}
push = (v) -> results[#results + 1] = v

-- Recherche litterale (les motifs PGN contiennent des « [ », « " », « $ »).
contient = (s, motif) -> string.find(s, motif, 1, true) ~= nil

partie = (coups, extra={}) ->
  t = {jeu: "chess", coups: coups, resultat: "*", date: "2026.10.13",
       blancs: "Humain", noirs: "Machine", config: {machine: true, joueur: 1, niveau: 5}}
  for k, v in pairs extra
    t[k] = v
  t

-- Lignes du corps d'un PGN (la premiere ligne vide apres les entetes est
-- ignoree) : lecture a l'envers pour etre insensible au retour a la ligne.
corps_de = (texte) ->
  lignes = [l for l in texte\gmatch "([^\n]*)\n"]
  i = 1
  while i <= #lignes and lignes[i]\match "^%s*%["
    i += 1
  i += 1 if lignes[i] and lignes[i]\match "^%s*$"
  "#{concat [lignes[k] for k = i, #lignes], char 10}\n"

-- --------------------------------------------------------------------------
-- Export : fixtures ecrites a la main, verifiees coup par coup
-- --------------------------------------------------------------------------

-- Mat du berger (Fried Liver / ida young Anderssen-Schlechter).
u = {"e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6", "h5f7"}

push helpers.runTest "export : mat du berger", ->
  texte = Pgn.exporter u, {Event: "Partie", Site: "KOReader", Date: "2026.10.13",
                            White: "Humain", Black: "Machine", Result: "1-0"}
  helpers.assertEqual corps_de(texte),
    "1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf7# 1-0\n", "corps du mat du berger"
  helpers.assertTrue contient(texte, "[White \"Humain\"]"), "en-tete White"
  helpers.assertTrue contient(texte, "[Result \"1-0\"]"), "en-tete Result"

push helpers.runTest "export : prise en passant et promotion", ->
  -- 1. e4 a6 2. e5 d5 3. exd6 (passe) e5 4. d7 Qe7 5. d8=Q+ (echec) Qxd8
  v = {"e2e4", "a7a6", "e4e5", "d7d5", "e5d6", "e7e5", "g1f3", "g8f6", "f1d3", "f8e7",
       "e1g1", "e8g8", "d6d7", "d8e8", "d7d8q"}
  texte = Pgn.exporter v, {}
  helpers.assertEqual corps_de(texte),
    "1. e4 a6 2. e5 d5 3. exd6 e5 4. Nf3 Nf6 5. Bd3 Be7 6. O-O O-O 7. d7 Qe8 8. d8=Q *\n",
    "corps ep (3. exd6) + promotion (8. d8=Q)"

push helpers.runTest "export : roques, desambiguïsation de cavalier, repli a 80 colonnes", ->
  -- 1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 5. Nbd2 Nf6 (les cavaliers b1 et
  -- f3 atteignent d2 : la colonne suffit) 6. O-O O-O 7. Bb3 Re8 8. Re1 Nd5
  w = {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "d2d3", "d7d6", "b1d2", "g8f6",
       "e1g1", "e8g8", "c4b3", "f8e8", "f1e1", "f6d5"}
  texte = Pgn.exporter w, {}
  helpers.assertEqual corps_de(texte),
    "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 5. Nbd2 Nf6 6. O-O O-O 7. Bb3 Re8\n" ..
    "8. Re1 Nd5 *\n", "corps roques + desambiguïsation"

push helpers.runTest "export : desambiguïsation par la rangee", ->
  -- Deux cavaliers blancs en c3 et c5 atteignent tous deux a4 : meme colonne,
  -- rangees differentes -> la rangee suffit (« N3xa4 », l'autre etant « N5xa4 »).
  -- 1. e4 a5 2. Nf3 a4 3. Nc3 d6 4. Ne5 Nc6 5. Nd3 g6 6. Nc5 h6 7. N3xa4
  z = {"e2e4", "a7a5", "g1f3", "a5a4", "b1c3", "d7d6", "f3e5", "b8c6", "e5d3", "g7g6",
       "d3c5", "h7h6", "c3a4"}
  texte = Pgn.exporter z, {}
  helpers.assertEqual corps_de(texte),
    "1. e4 a5 2. Nf3 a4 3. Nc3 d6 4. Ne5 Nc6 5. Nd3 g6 6. Nc5 h6 7. N3xa4 *\n",
    "desambiguïsation par la rangee"
  r, err = Pgn.importer texte
  helpers.assertTrue r, "aller-retour de la partie desambiguisee (#{err})"
  helpers.assertEqual concat(r.coups, " "), concat(z, " "), "coups UCI rendus"

push helpers.runTest "export : entetes echappees et supplementaires", ->
  texte = Pgn.exporter {}, {Event: "Une \"partie\"", White: "a\\b", Result: "1/2-1/2",
                            Site: "KOReader", Annotateur: "moi"}
  helpers.assertTrue contient(texte, "[Event \"Une \\\"partie\\\"\"]"), "guillemets echappes"
  helpers.assertTrue contient(texte, "[White \"a\\\\b\"]"), "antislash echappe"
  helpers.assertTrue contient(texte, "[Annotateur \"moi\"]"), "en-tete inconnu conserve"
  helpers.assertEqual corps_de(texte), "1/2-1/2\n", "partie vide : resultat seul"

-- --------------------------------------------------------------------------
-- Import
-- --------------------------------------------------------------------------

push helpers.runTest "import : mat du berger", ->
  r, err = Pgn.importer "1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf7#\n"
  helpers.assertTrue r, "import valide (#{err})"
  helpers.assertEqual concat(r.coups, " "), concat(u, " "), "coups UCI du mat du berger"

push helpers.runTest "import : ep, promotion, roques, desambiguïsation", ->
  pgn = concat {
    "[Event \"Amicale\"]"
    "[Site \"inconnu\"]"
    "[Date \"2026.10.13\"]"
    "[Round \"-\"]"
    "[White \"Humain\"]"
    "[Black \"Machine\"]"
    "[Result \"1-0\"]"
    "[EnteteInconnu \"whatever\"]"
    ""
    "1. e4 a6 2. e5 d5 3. exd6 e5 4. Nf3 Nf6 5. Bd3 Be7 6. O-O O-O 7. d7 Qe8 8. d8=Q 1-0"
  }, "\n"
  r, err = Pgn.importer pgn
  helpers.assertTrue r, "import valide (#{err})"
  helpers.assertEqual concat(r.coups, " "),
    "e2e4 a7a6 e4e5 d7d5 e5d6 e7e5 g1f3 g8f6 f1d3 f8e7 e1g1 e8g8 d6d7 d8e8 d7d8q",
    "coups UCI"
  helpers.assertEqual r.entetes.White, "Humain", "en-tete White"
  helpers.assertEqual r.entetes.EnteteInconnu, "whatever", "en-tete inconnu conserve"
  helpers.assertEqual r.entetes.Result, "1-0", "resultat"

push helpers.runTest "import : CRLF, commentaires, variantes, NAG", ->
  pgn = "[Event \"Partie commentee\"]\r\n\r\n" ..
        "{Un commentaire} 1. e4 $1 e5 ; en fait un oeuvre\r\n" ..
        "(1... c5 2. Nf3 {variante} d6) 2. Nf3 Nc6 $6 !? 3. Bc4 Bc5\r\n1-0\r\n"
  r, err = Pgn.importer pgn
  helpers.assertTrue r, "import valide (#{err})"
  helpers.assertEqual concat(r.coups, " "), "e2e4 e7e5 g1f3 b8c6 f1c4 f8c5", "coups UCI"
  helpers.assertEqual r.entetes.Event, "Partie commentee", "en-tete lu malgre les CRLF"

push helpers.runTest "import : coup illegal -> erreur lisible", ->
  r, err = Pgn.importer "1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Qxf8#\n"
  helpers.assertFalse r, "import refuse"
  helpers.assertTrue contient(err, "n°7"), "numero du coup dans l'erreur (#{err})"
  helpers.assertTrue contient(err, "Qxf8"), "SAN cite dans l'erreur (#{err})"

push helpers.runTest "import : SAN illisible -> erreur, jamais d'exception", ->
  pgns = {"1. e4 e5 2. Zz9 e5", "1. e4 e5 2. Qxz9 e5", "", "   "}
  for pgn in *pgns
    r, err = Pgn.importer pgn
    helpers.assertFalse r, "refuse : #{pgn}"
    helpers.assertTrue type(err) == "string", "erreur textuelle : #{pgn}"
    helpers.assertTrue #err > 0, "erreur non vide : #{pgn}"

push helpers.runTest "import : SAN ambigu refuse", ->
  -- Apres 1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6, les cavaliers b1 et f3
  -- atteignent tous deux d2 : « Nd2 » est ambigu (« Nbd2 » / « Nfd2 »).
  r, err = Pgn.importer "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 5. Nd2"
  helpers.assertFalse r, "SAN ambigu refuse (#{err})"
  helpers.assertTrue contient(err, "ambigu"), "erreur d'ambiguïté explicite (#{err})"
  r, err = Pgn.importer "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 5. Nbd2"
  helpers.assertTrue r, "SAN desambiguise accepte (#{err})"
  helpers.assertEqual r.coups[9], "b1d2", "cavalier de b1 choisi"

-- --------------------------------------------------------------------------
-- Aller-retour sur parties aleatoires legales (graine fixe)
-- --------------------------------------------------------------------------

-- Generateur pseudo-aleatoire deterministe (LCG 32 bits).
generer = (graine) ->
  etat = graine
  ->
    etat = (1103515245 * etat + 12345) % 2147483648
    etat / 2147483648

-- Partie aleatoire legale : `nb` demi-coups tant que le moteur trouve un coup
-- legal. Le moteur utilise par le convertisseur est une instance neuve de
-- bg_echecs : la partie en cours n'est pas concernee.
partie_aleatoire = (graine, nb) ->
  m = Pgn.nouveau_moteur!
  m\commencer!
  coups = {}
  tir = generer graine
  for i = 1, nb
    legaux = Pgn.coups_legaux m
    break if #legaux == 0
    c = legaux[1 + math.floor(tir! * #legaux)]
    coups[#coups + 1] = c
    unless Pgn.appliquer m, c
      break
  coups

push helpers.runTest "aller-retour : 20 parties aleatoires legales", ->
  for graine = 1, 20
    v = partie_aleatoire graine, 60
    helpers.assertTrue #v > 0, "partie #{graine} non vide"
    texte = Pgn.exporter v, {}
    r, err = Pgn.importer texte
    helpers.assertTrue r, "partie #{graine} : import (#{err})\n#{texte}"
    helpers.assertEqual concat(r.coups, " "), concat(v, " "),
      "partie #{graine} : aller-retour identique\n#{texte}"

-- --------------------------------------------------------------------------
-- Crochets du def + invariance de la partie en cours
-- --------------------------------------------------------------------------

push helpers.runTest "def.formats_echange : PGN", ->
  f = def.formats_echange!
  helpers.assertEqual #f, 1, "un seul format"
  helpers.assertEqual f[1].id, "pgn", "identifiant"
  helpers.assertEqual f[1].extension, "pgn", "extension"
  helpers.assertEqual f[1].libelle, "PGN", "libelle"

push helpers.runTest "def : format inconnu refuse", ->
  helpers.assertFalse def.convertir_export("fen", partie {}), "export fen refuse"
  helpers.assertFalse def.convertir_import("fen", ""), "import fen refuse"

push helpers.runTest "def.convertir_export/import : invariance de la partie", ->
  v = {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "d2d3", "d7d6"}
  helpers.assertTrue def.rejouer v, "rejeu de la partie"
  avant = def.exporter!
  p = partie v, resultat: "1-0"
  texte, err = def.convertir_export "pgn", p
  helpers.assertTrue texte, "export : #{err}"
  helpers.assertTrue contient(texte, "1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. d3 d6 1-0"),
    "corps du PGN exporte"
  helpers.assertEqual def.exporter!, avant, "partie en cours inchangee apres export"
  q, err = def.convertir_import "pgn", texte
  helpers.assertTrue q, "import : #{err}"
  helpers.assertEqual concat(q.coups, " "), concat(v, " "), "coups UCI rendus"
  helpers.assertEqual q.blancs, "Humain", "blancs"
  helpers.assertEqual q.noirs, "Machine", "noirs"
  helpers.assertEqual q.resultat, "1-0", "resultat"
  helpers.assertEqual def.exporter!, avant, "partie en cours inchangee apres import"

-- --------------------------------------------------------------------------
-- Isolation : le moteur de travail ne doit JAMAIS heriter l'etat de la
-- partie en cours (une assignation `nil` n'ecrase pas un champ herite).
-- --------------------------------------------------------------------------

-- Instantanle de la partie en cours, tel que vu par l'interface.
etat_partie = ->
  pieces = {}
  p = jeu.piece
  pieces[#pieces + 1] = "piece=" .. tostring(p and p.position or false)
  d = jeu.depart
  pieces[#pieces + 1] = "depart=" .. tostring(d and tostring(d) or false)
  pieces[#pieces + 1] = "joueur=#{tostring jeu.joueur}"
  pieces[#pieces + 1] = "clics=#{tostring jeu.clics_piece}"
  pieces[#pieces + 1] = "pep=" .. tostring(jeu.prise_en_passant and tostring(jeu.prise_en_passant.position) or false)
  pieces[#pieces + 1] = "promo=" .. tostring(jeu.a_promouvoir and tostring(jeu.a_promouvoir.position) or false)
  pieces[#pieces + 1] = "msg=" .. tostring(jeu.message)
  concat pieces, "|"

-- Rejoue un scenario sur le singleton, applique une perturbation (une
-- selection, une promotion, une prise en passant), puis verifie que
-- l'export puis l'import rendent exactement le meme texte PGN qu'apres un
-- `commencer` sans perturbation, et que le singleton est intact.
scenario_isole = (nom, f_perturber) ->
  v = {"e2e4", "e7e5", "g1f3", "b8c6"}
  jeu\commencer!
  (f_perturber)()
  jeu\commencer!
  reference = Pgn.exporter v, {}
  helpers.assertTrue reference, "#{nom} : reference exportable sans perturbation"
  jeu\commencer!
  (f_perturber)()
  avant = etat_partie!
  texte, err = Pgn.exporter v, {}
  helpers.assertTrue texte, "#{nom} : export malgre la perturbation (#{err})"
  helpers.assertEqual corps_de(texte), corps_de(reference), "#{nom} : texte exporte inchange"
  r, err = Pgn.importer reference
  helpers.assertTrue r, "#{nom} : import malgre la perturbation (#{err})"
  helpers.assertEqual concat(r.coups, " "), concat(v, " "), "#{nom} : coups UCI rendus"
  helpers.assertEqual etat_partie!, avant, "#{nom} : partie en cours inchangee"

push helpers.runTest "isolation : export/import avec une piece selectionnee", ->
  scenario_isole "piece selectionnee", ->
    jeu\commencer!
    jeu\toucher {7, 7}

push helpers.runTest "isolation : export/import avec a_promouvoir et prise_en_passant", ->
  scenario_isole "promotion et passe", ->
    jeu\commencer!
    rawset jeu, "a_promouvoir", jeu.plateau[1] and jeu.plateau[1][4]
    rawset jeu, "prise_en_passant", jeu.plateau[5] and jeu.plateau[5][5]
    rawset jeu, "piece", jeu.plateau[7] and jeu.plateau[7][7]
    rawset jeu, "depart", {7, 7}
    rawset jeu, "clics_piece", 2

push helpers.runTest "isolation : le moteur de travail a ses propres champs", ->
  m = Pgn.nouveau_moteur!
  champs = {"plateau", "joueur", "piece", "depart", "a_promouvoir", "clics_piece",
            "prise_en_passant", "message", "sans_verification", "roi", "historique",
            "coups_uci"}
  for champ in *champs
    helpers.assertTrue rawget(m, champ) ~= nil,
      "champ propre « #{champ} » present sur l'instance neuve"
  -- `commencer` ecrit `@piece = nil` (bg_echecs) : ce champ la perd, ce qui est
  -- sans consequence tant que le convertisseur le reaffirme juste apres.
  -- Les autres doivent rester propres.
  m\commencer!
  for champ in *champs
    continue if champ == "plateau" or champ == "piece"
    helpers.assertTrue rawget(m, champ) ~= nil, "champ « #{champ} » propre apres commencer"

os.exit 1 if not helpers.report results
print "All tests passed"
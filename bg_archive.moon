-- bg_archive.moon
-- Dossier d'archives de parties : un dossier par jeu, un fichier `.bgp` par
-- partie (format de `bg_partie`). AUCUNE interface : ce module fait le
-- disque, `bg_partie` fait le texte.
--
--   Archive.dossier jeu  -> <Archive.data_dir>/bg_parties/<jeu>
--   Archive.sauver partie -> chemin | nil, erreur
--   Archive.lister jeu   -> liste {chemin, partie|nil, erreur|nil}, du plus
--                           récent au plus ancien
--   Archive.lire chemin  -> partie | nil, erreur
--   Archive.supprimer chemin -> vrai | nil, erreur
--   Archive.data_dir     -> injection de test (défaut : datastorage KOReader)
--   Archive.maintenant   -> injection de test (-> os.date "*t")
--
-- Les erreurs sont des chaînes lisibles, jamais des exceptions : une archive
-- corrompue apparaît dans la liste avec son `erreur`, sans faire échouer la
-- liste entière.

Archive = {}
Partie = require "bg_partie"

-- Injection de test : répertoire de données et horloge.
Archive.data_dir = nil
Archive.maintenant = nil

Archive.repertoire = ->
  Archive.data_dir or (require "datastorage")\getDataDir!

Archive.dossier = (jeu) ->
  "#{Archive.repertoire!}/bg_parties/#{jeu}"

-- AAAAMMJJ-HHMMSS (champs sur deux chiffres, comme os.date), suffixe -2,
-- -3… en cas de collision (deux parties archivées dans la même seconde).
deux_chiffres = (n) ->
  s = tostring n
  s = "0#{s}" if #s < 2
  s

Archive.nom_fichier = (jeu, t) ->
  base = "#{deux_chiffres t.year}#{deux_chiffres t.month}#{deux_chiffres t.day}-#{deux_chiffres t.hour}#{deux_chiffres t.min}#{deux_chiffres t.sec}"
  suffixe = 1
  while true
    nom = suffixe == 1 and base or "#{base}-#{suffixe}"
    chemin = "#{Archive.dossier jeu}/#{nom}.bgp"
    return chemin if io.open(chemin, "r") == nil
    suffixe += 1

Archive.sauver = (partie) ->
  p = Partie.nouvelle partie
  return nil, "partie sans nom de jeu" unless p.jeu and #tostring(p.jeu) > 0
  -- le nom de jeu devient un dossier : aucun séparateur de chemin
  return nil, "nom de jeu invalide : #{tostring p.jeu}" if tostring(p.jeu)\match "[/%s]"
  dossier = Archive.dossier p.jeu
  os.execute "mkdir -p \"#{dossier}\""
  chemin = Archive.nom_fichier p.jeu, (Archive.maintenant or os.date) "*t"
  texte = Partie.serialiser p
  f, err = io.open chemin, "w"
  return nil, "écriture impossible : #{tostring err}" unless f
  f\write texte
  f\close!
  chemin

-- Nom de fichier -> nil, ou (horodatage, rang) pour le tri.
Archive.decomposer = (nom) ->
  base, suffixe = nom\match "^(%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d)%-(%d+)%.bgp$"
  if base
    return base, tonumber suffixe
  base = nom\match "^(%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d)%.bgp$"
  return base, 1 if base
  nil

-- Liste les archives d'un jeu. Un fichier illisible donne une entrée
-- {chemin, partie: nil, erreur: "…"} ; un dossier absent donne une liste vide.
Archive.lister = (jeu) ->
  dossier = Archive.dossier jeu
  brut = ""
  p = io.popen "ls -1 \"#{dossier}\" 2>/dev/null"
  if p
    brut = p\read "*a"
    p\close!
  noms = {}
  for nom in brut\gmatch "[^\n]+"
    noms[#noms + 1] = nom if nom\match "%.bgp$"
  table.sort noms, (a, b) ->
    ha, ra = Archive.decomposer a
    hb, rb = Archive.decomposer b
    if ha and hb
      return true if ha > hb
      return false if ha < hb
      return ra > rb
    -- nom non horodaté : en dernier, par ordre décroissant
    return true if not ha and hb
    return false if ha and not hb
    a > b
  liste = {}
  for nom in *noms
    chemin = "#{dossier}/#{nom}"
    p, err = Archive.lire chemin
    liste[#liste + 1] = {chemin: chemin, partie: p, erreur: err}
  liste

Archive.lire = (chemin) ->
  f = io.open chemin, "r"
  return nil, "fichier illisible : #{tostring chemin}" unless f
  texte = f\read "*a"
  f\close!
  p, err = Partie.parser texte
  return nil, err or "partie illisible : #{tostring chemin}" unless p
  p

Archive.supprimer = (chemin) ->
  return true if os.remove chemin
  nil, "suppression impossible : #{tostring chemin}"

Archive
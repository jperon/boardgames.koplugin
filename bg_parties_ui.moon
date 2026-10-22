-- bg_parties_ui.moon
-- Interface « Parties » : la liste des parties archivées d'un jeu, et les
-- actions par partie (reprendre, rejouer, exporter, supprimer), plus
-- l'archivage manuel et l'import d'un fichier d'échange. Ce module ne fait que
-- l'interface : il appelle les méthodes de la base (`partie_courante`,
-- `archiver`, `reprendre`) et les modules purs `bg_archive` / `bg_partie`.
--
--   Parties.ouvrir base          -- liste (modal), une ligne par archive
--
-- L'interface est entièrement faite de `ButtonDialog` / `ConfirmBox` /
-- `InfoMessage` MODAUX (le plateau est lui-même modal : une fenêtre non modale
-- passerait dessous) ; chaque nouvelle fenêtre est ouverte depuis un rappel,
-- jamais depuis le constructeur d'un dialogue.
--
-- L'action « Rejouer » appelle `Visionneuse.ouvrir base, partie` si le module
-- `bg_visionneuse` existe (tâche suivante), et affiche sinon « Bientôt
-- disponible ».
--
-- Les conversions passent par le contrat du `def` du jeu :
-- `def.formats_echange` -> {{id, extension, libelle}},
-- `def.convertir_export format, partie` -> texte | nil, erreur,
-- `def.convertir_import format, texte`  -> partie | nil, erreur.
Archive = require "bg_archive"
Ouverture = require("bg_ouverture").Ouverture

Parties = {}

-- Nombre de parties passées listées au maximum (les plus récentes) : au-delà,
-- la liste le dit plutôt que d'ouvrir un long dialogue.
Parties.max_lignes = 10

-- AAAAMMJJ-HHMMSS : même horodatage que le nom d'une archive (bg_archive).
deux_chiffres = (n) ->
  s = tostring n
  s = "0#{s}" if #s < 2
  s

Parties.horodatage = (t) ->
  "#{deux_chiffres t.year}#{deux_chiffres t.month}#{deux_chiffres t.day}-#{deux_chiffres t.hour}#{deux_chiffres t.min}#{deux_chiffres t.sec}"

maintenant = -> (Archive.maintenant or os.date) "*t"

-- Dossier des fichiers d'échange : <datadir>/bg_export (même racine que
-- bg_archive, dont le répertoire est exposé).
Parties.dossier_export = -> "#{Archive.repertoire!}/bg_export"

Parties.nom_export = (jeu, horodatage, extension) ->
  "#{jeu}-#{horodatage}.#{extension}"

-- Formats d'échange du jeu (liste vide si le jeu n'en a pas). Le contrat de
-- `bg_plateau` est une FONCTION (`def.formats_echange!`) ; une table déjà
-- construite est aussi acceptee (les jeux l'ecrivent ainsi).
formats_de = (base) ->
  f = base.def.formats_echange
  if type(f) == "function"
    f() or {}
  elseif type(f) == "table"
    f
  else
    {}

-- Formate une date interne AAAAMMJJ-HHMMSS en « AAAA-MM-JJ HH:MM » (les
-- secondes sont supprimées). Une valeur absente ou non conforme est renvoyée
-- telle quelle (? pour nil).
formater_date = (date) ->
  if date
    y, m, j, h, mi = date\match "^(%d%d%d%d)(%d%d)(%d%d)%-(%d%d)(%d%d)%d%d$"
    if y
      "#{y}-#{m}-#{j} #{h}:#{mi}"
    else
      date
  else
    "?"

-- Vrai si le nom est « Humain » ou commence par « Machine » (machine de
-- l'adversaire). Tout autre nom (ex. « Paul Morphy ») est un joueur nommé.
machine_ou_humain = (nom) ->
  nom != nil and (nom == "Humain" or nom\match("^Machine") != nil)

-- Libellé « adversaire » d'une partie archivée : la machine quand la partie
-- en était une, sinon « Humain » (deux joueurs). Quand les noms des joueurs
-- ne sont ni « Humain » ni « Machine… », on montre « Blancs – Noirs ».
adversaire = (partie) ->
  cfg = partie.config or {}
  if partie.blancs and partie.noirs and not (machine_ou_humain(partie.blancs) and machine_ou_humain(partie.noirs))
    "#{partie.blancs} – #{partie.noirs}"
  elseif cfg.machine
    "Machine (niveau #{cfg.niveau or 5})"
  else
    "Humain"

-- Une ligne de la liste : date lisible, adversaire, résultat, nombre de coups.
Parties.libelle = (entree) ->
  p = entree.partie
  unless p
    nom = (entree.chemin or "")\match "([^/]*)$" or tostring(entree.chemin)
    nom = nom\gsub "%.bgp$", ""
    return "#{formater_date nom} · illisible"
  n = #p.coups
  pluriel = if n > 1 then "coups" else "coup"
  "#{formater_date p.date} · #{adversaire p} · #{p.resultat} · #{n} #{pluriel}"

-- Liste des fichiers d'échange du dossier bg_export dont l'extension
-- correspond à un format du jeu : [{nom, chemin, format}].
Parties.lister_echanges = (base) ->
  formats = formats_de base
  dossier = Parties.dossier_export!
  brut = ""
  p = io.popen "ls -1 \"#{dossier}\" 2>/dev/null"
  if p
    brut = p\read "*a"
    p\close!
  liste = {}
  for nom in brut\gmatch "[^\n]+"
    ext = nom\match "%.([%w]+)$"
    -- `continue` et non `next` : en MoonScript, `next` est la fonction GLOBALE
    -- de Lua (appelée sans argument), pas le mot-clé de saut de boucle.
    continue unless ext
    for f in *formats
      if f.extension == ext
        liste[#liste + 1] = {nom: nom, chemin: "#{dossier}/#{nom}", format: f}
  liste

Parties.ouvrir = (base) ->
  UIManager = require "ui/uimanager"
  ButtonDialog = require "ui/widget/buttondialog"
  ConfirmBox = require "ui/widget/confirmbox"
  InfoMessage = require "ui/widget/infomessage"
  -- Ces rappels s'appellent entre eux (liste <-> actions d'une partie) : ils
  -- sont déclarés ici pour que ce soient des LOCAUX (sinon MoonScript en fait
  -- des globales, car certains sont référencés avant leur définition).
  local archiver, confirmer_reprise, reprendre, rejouer, analyser, analyser_courante, exporter, choisir_format, importer_fichier, importer, confirmer_suppression, actions
  dialog = nil
  -- Ferme la fenêtre courante (c'est elle qui est refermée, jamais le plateau).
  fermer = ->
    if dialog
      UIManager\close dialog
      dialog = nil
    true
  message = (t) ->
    UIManager\show InfoMessage\new text: t, modal: true
  liste = nil
  rafraichir = ->
    fermer!
    -- En tête, la partie en cours ; puis les archives, de la plus récente à
    -- la plus ancienne (ordre de Archive.lister).
    lignes = {
      {{text: "Analyser la partie en cours", callback: -> analyser_courante!}}
      {{text: "Archiver la partie en cours", callback: -> archiver!}}
    }
    liste = Archive.lister base.def.nom
    nb = #liste - Parties.max_lignes
    liste = [e for i, e in ipairs liste when i <= Parties.max_lignes] if nb > 0
    for e in *liste
      lignes[#lignes + 1] = {{text: (Parties.libelle e), callback: -> actions e}}
    if nb > 0
      -- Les plus anciennes ne sont pas montrées : on l'annonce en fin de liste.
      s = nb > 1 and "s" or ""
      lignes[#lignes + 1] = {{text: "… #{nb} partie#{s} plus ancienne#{s} non affichée#{s}", callback: ->}}
    if #formats_de(base) > 0
      lignes[#lignes + 1] = {{text: "Importer…", callback: -> importer!}}
    dialog = ButtonDialog\new {title: "Parties — #{base.def.titre}", modal: true, buttons: lignes}
    UIManager\show dialog
    dialog

  -- -- Archiver la partie en cours -----------------------------------------
  archiver = ->
    fermer!
    chemin, err = base\archiver!
    if chemin
      message "Partie archivée :\n#{chemin}"
      rafraichir!
    else
      message "Archivage impossible : #{err or "erreur inconnue"}"
    true

  -- -- Reprendre ------------------------------------------------------------
  confirmer_reprise = (partie) ->
    fermer!
    ok, err = base\reprendre partie
    if ok
      message "Partie reprise."
    else
      message "Reprise impossible : #{err or "partie illisible"}"
    rafraichir!
    true

  reprendre = (partie) ->
    fermer!
    -- Une partie EN COURS ne disparaît jamais sans confirmation (même garde-fou
    -- que le bouton « Nouvelle partie »).
    finie = (base.def).est_finie
    if Ouverture.doit_confirmer {coups_joues: base\coups_joues!, finie: finie!}
      UIManager\show ConfirmBox\new {
        text: "Abandonner la partie en cours ?"
        ok_text: "Reprendre"
        cancel_text: "Annuler"
        modal: true
        ok_callback: -> confirmer_reprise partie
      }
    else
      confirmer_reprise partie
    true

  -- -- Rejouer (visionneuse, tâche suivante) --------------------------------
  rejouer = (partie) ->
    fermer!
    ok, Visionneuse = pcall require, "bg_visionneuse"
    if ok and Visionneuse and Visionneuse.ouvrir
      Visionneuse.ouvrir base, partie
    else
      message "Visionneuse : bientôt disponible."
    true

  -- -- Analyser (session d'analyse, tâche 21) ---------------------------------
  analyser = (partie) ->
    fermer!
    ok, AnalyseUi = pcall require, "bg_analyse_ui"
    if ok and AnalyseUi and AnalyseUi.lancer
      -- Un abandon EN COURS de session (coup illégal au rejeu, évaluateur
      -- muet) n'était signalé à personne : on l'affiche aussi. Une
      -- annulation par l'utilisateur rend (nil, nil) : rien à dire.
      session, err = AnalyseUi.lancer base, partie, {
        fin: (resultat, erreur) -> message erreur if erreur
      }
      -- Un refus IMMÉDIAT (évaluateur indisponible, UIManager absent,
      -- Stockfish introuvable) était totalement SILENCIEUX : l'utilisateur
      -- croyait que le bouton ne répondait pas. On le dit.
      message "Analyse impossible : #{err or "erreur inconnue"}" unless session
      session
    else
      message "Analyse indisponible"
    true

  analyser_courante = ->
    analyser base\partie_courante!

  -- -- Exporter -------------------------------------------------------------
  exporter = (partie, format) ->
    fermer!
    texte, err = base.def.convertir_export format.id, partie
    unless texte
      message "Export impossible : #{err or "format inconnu"}"
      return true
    dossier = Parties.dossier_export!
    os.execute "mkdir -p \"#{dossier}\""
    chemin = "#{dossier}/#{Parties.nom_export base.def.nom, Parties.horodatage(maintenant!), format.extension}"
    f, erreur = io.open chemin, "w"
    unless f
      message "Écriture impossible : #{tostring erreur}"
      return true
    f\write texte
    f\close!
    message "Partie exportée :\n#{chemin}"
    true

  choisir_format = (partie) ->
    fermer!
    lignes = {}
    for f in *formats_de base
      lignes[#lignes + 1] = {{text: f.libelle or f.id, callback: -> exporter partie, f}}
    dialog = ButtonDialog\new {title: "Exporter", modal: true, buttons: lignes}
    UIManager\show dialog
    true

  -- -- Importer -------------------------------------------------------------
  importer_fichier = (e) ->
    fermer!
    f = io.open e.chemin, "r"
    unless f
      message "Fichier illisible : #{e.nom}"
      return true
    contenu = f\read "*a"
    f\close!
    partie, err = base.def.convertir_import e.format.id, contenu
    unless partie
      message "Import impossible : #{err or "fichier illisible"}"
      return true
    -- La partie importée est archivée telle quelle (jeu et date complétés si le
    -- convertisseur ne les fournit pas).
    partie.jeu or= base.def.nom
    partie.date or= Parties.horodatage maintenant!
    chemin, erreur = Archive.sauver partie
    unless chemin
      message "Archive impossible : #{tostring erreur}"
      return true
    message "Partie importée :\n#{chemin}"
    rafraichir!
    true

  importer = ->
    fermer!
    if #formats_de(base) == 0
      message "Aucun format d'échange pour ce jeu."
      return true
    echange = Parties.lister_echanges base
    if #echange == 0
      message "Aucun fichier à importer (dossier bg_export vide ou aucun fichier au bon format)."
      return true
    lignes = {}
    for e in *echange
      lignes[#lignes + 1] = {{text: e.nom, callback: -> importer_fichier e}}
    dialog = ButtonDialog\new {title: "Importer", modal: true, buttons: lignes}
    UIManager\show dialog
    true

  -- -- Supprimer ------------------------------------------------------------
  confirmer_suppression = (e) ->
    fermer!
    UIManager\show ConfirmBox\new {
      text: "Supprimer cette partie archivée ?"
      ok_text: "Supprimer"
      cancel_text: "Annuler"
      modal: true
      ok_callback: ->
        chemin, err = Archive.supprimer e.chemin
        if chemin
          message "Partie supprimée."
          rafraichir!
        else
          message "Suppression impossible : #{tostring err}"
        true
    }
    true

  -- -- Actions d'une partie -------------------------------------------------
  actions = (e) ->
    fermer!
    lignes = {}
    if e.partie
      lignes[#lignes + 1] = {{text: "Reprendre", callback: -> reprendre e.partie}}
      lignes[#lignes + 1] = {{text: "Rejouer", callback: -> rejouer e.partie}}
      lignes[#lignes + 1] = {{text: "Analyser", callback: ->
        copie = {k, v for k, v in pairs e.partie}
        copie.chemin = e.chemin
        analyser copie}}
      if #formats_de(base) > 0
        lignes[#lignes + 1] = {{text: "Exporter", callback: -> choisir_format e.partie}}
    lignes[#lignes + 1] = {{text: "Supprimer", callback: -> confirmer_suppression e}}
    dialog = ButtonDialog\new {title: (Parties.libelle e), modal: true, buttons: lignes}
    UIManager\show dialog
    dialog

  rafraichir!

Parties
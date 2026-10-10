-- test/audit_methodes.moon
-- Audit hors-ligne : pour chaque fichier board_games_*.moon, extrait tous les
-- identifiants accédés sur `@` (@nom!, @nom args, @\nom…) et signale ceux dont
-- le nom n'est défini nulle part dans le fichier (.nom = / @nom = ) ni dans une
-- liste blanche de méthodes héritées de KOReader. L'objectif : détecter les
-- appels à des méthodes inexistantes (ex. `@demander_victoires!` sans
-- définition), que des tests avec stubs ne voient pas car ils n'exécutent pas
-- le chemin.
--
-- Usage :  luajit test/audit_methodes.lua [fichiers...]
-- Sans argument : tous les board_games_*.moon du dossier courant.
-- Code de sortie 0 si aucune anomalie, 1 sinon.
import io from _G

-- Méthodes et champs fournis par KOReader (InputContainer / WidgetContainer) qui
-- peuvent être appelés/accédés sans être définis dans le fichier. Ensemble (set).
HERITAGE = {
  init: true
  handleEvent: true
  handleInput: true
  onShow: true
  onCloseWidget: true
  onInput: true
  onTap: true
  onTapClose: true
  onHold: true
  onSwipe: true
  onTwoFingerTap: true
  onMenuHold: true
  onHelp: true
  paintTo: true
  free: true
  close: true
  getGes: true
  registerTouchZones: true
  unregisterTouchZones: true
  setTouchZones: true
  multiForward: true
  forwardEvent: true
  getInnerContainer: true
  getSize: true
  addWidget: true
  setModal: true
  getModal: true
  isModal: true
  hasFocus: true
  resetLayout: true
  onFocus: true
  onSetDimensions: true
  onResize: true
  onBackground: true
  onForeground: true
  onDispatcherRefresh: true
  -- champs injectés par KOReader (WidgetContainer / InputContainer)
  ui: true
  parent: true
  ges_events: true
  screen: true
  dimen: true
  board: true
}

-- Extrait les identifiants définis : .nom = , @nom =, nom: (champ de classe ou
-- clé d'option), affectations multiples @a, @b = …, et paramètres de
-- constructeur/arrow décorés (@piece, @u…).
------- lignes : itère exactement chaque ligne du texte ----------
lignes_de = (texte) -> (texte .. "\n")\gmatch "(.-)\n"

collecter_definitions = (texte) ->
  defs = {}
  for ligne in lignes_de texte
    if ligne\match "^%s*%-%-"
      continue
    nom = ligne\match "^%s*%.([%w_]+)%s*="
    if not nom
      nom = ligne\match "^%s*@([%w_]+)%s*="
    if not nom
      nom = ligne\match "^%s*([%w_]+)%s*:"
    defs[nom] = true if nom
    -- affectation multiple : @a, @b = … (ligne commençant par @ et contenant =)
    if ligne\match "^%s*@.*="
      for p in ligne\gmatch "@([%w_]+)"
        defs[p] = true
    -- paramètres @ décorés dans (… , @nom, …)
    for params in ligne\gmatch "%(([^()]-@[%w_]+[^()]-)%)"
      for p in params\gmatch "@([%w_]+)"
        defs[p] = true
  defs

-- Extrait tous les identifiants accédés sur @ avec leur numéro de ligne.
collecter_acces = (texte) ->
  acces = {}
  num = 0
  for ligne in lignes_de texte
    num += 1
    continue if ligne\match "^%s*%-%-"
    for nom in ligne\gmatch "@([%w_]+)"
      unless acces[nom]
        acces[nom] = {lignes: {}}
      acces[nom].lignes[#acces[nom].lignes + 1] = num
  acces

-- Vérifie un fichier : renvoie la liste des anomalies {{nom, lignes}}.
auditer = (chemin) ->
  f = io.open chemin, "r"
  return {} unless f
  texte = f\read "*a"
  f\close!
  defs = collecter_definitions texte
  acces = collecter_acces texte
  anomalies = {}
  for nom, info in pairs acces
    continue if defs[nom]
    continue if HERITAGE[nom]
    anomalies[#anomalies + 1] = {nom, info.lignes}
  table.sort anomalies, (a, b) -> a[1] < b[1]
  anomalies

-- literie : fichiers à auditer.
fichiers = {...}
if #fichiers == 0
  for nom in io.popen("ls board_games_*.moon")\lines!
    fichiers[#fichiers + 1] = nom

total = 0
for chemin in *fichiers
  anomalies = auditer chemin
  if #anomalies == 0
    print "OK  #{chemin}"
  else
    print "!!  #{chemin}"
    for {nom, lignes} in *anomalies
      total += 1
      num_p = table.concat [tostring l for l in *lignes], ","
      print "      appels sur @#{nom} sans définition (lignes #{num_p})"
print "Anomalies : #{total}"
os.exit(total > 0 and 1 or 0)